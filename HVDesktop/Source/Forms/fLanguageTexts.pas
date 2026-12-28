unit fLanguageTexts;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Grids,
  uApiClient,
  uLanguageTexts;

type
  /// Dil detayları: bir kaydın adını ve ipucunu, sistemde kullanımına izin verilen bütün dillerde girmek
  /// için. Giriş formlarındaki "Languages Details" düğmesinden açılır (TfrmBaseEdit).
  ///   if TfrmLanguageTexts.Execute(LTexts, 'Board Types') then ...   // OK: LTexts girilen değerlerle döner
  /// Form yalnızca metinleri toplar, sunucuya yazmaz; kayıt ana formdaki Save ile birlikte yapılır.
  /// Sol sütun dili gösterir ve değiştirilemez; Name ve Hint sütunları yerinde düzenlenir.
  /// Translate düğmesi BOŞ hücreleri otomatik çevirir (sunucudaki translate ucu). Kaynak dil: yalnızca
  /// İngilizce doluysa İngilizce, yalnızca Türkçe doluysa Türkçe; ikisi de doluysa sorulur (varsayılan
  /// Türkçe). Dolu hücrelerin üzerine yazılmaz. Çeviri arka planda yapılır; sürerken form kapatılamaz.
  TfrmLanguageTexts = class(TForm)
    lblSubtitle: TLabel;
    grdTexts: TStringGrid;
    pnlFooter: TPanel;
    btnTranslate: TButton;
    btnOk: TButton;
    btnCancel: TButton;
    procedure btnTranslateClick(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
  strict private
    FBusy: Boolean;
    FClient: THVApiClient;
    /// Grid satırlarının dil kodları (satır sırasıyla).
    FCodes: TArray<string>;
    /// Gömülü kullanım: LoadTexts hücreleri doldururken True (değişiklik bildirilmez) ve değişiklik olayı.
    FLoading: Boolean;
    FOnChange: TNotifyEvent;
    procedure EmbeddedResize(Sender: TObject);
    procedure GridSetEditText(Sender: TObject; ACol: LongInt; ARow: LongInt; const Value: string);
    procedure NotifyChange;
    function ChooseSource(out ASourceRow: Integer): Boolean;
    function RowOf(const ACode: string): Integer;
    procedure QueueCell(ATicket: Integer; ACol: Integer; ARow: Integer; const AText: string);
    procedure SetBusy(ABusy: Boolean);
    procedure SetCell(ACol: Integer; ARow: Integer; const AText: string);
    procedure TranslationFinished(AFailed: Integer; const AError: string);
    procedure Fill(const ATexts: TLanguageTexts);
    procedure Read(var ATexts: TLanguageTexts);
  public
    /// ATexts formda gösterilir; OK ile kapatılırsa girilen değerlerle güncellenir ve True döner.
    /// ASubtitle: hangi kaydın metinleri olduğu (ana formun başlığı).
    class function Execute(AClient: THVApiClient; var ATexts: TLanguageTexts; const ASubtitle: string): Boolean;
      static;
    /// Formu AParent içine (giriş formunun "Languages Details" sayfasına) gömer: OK / Cancel ve alt başlık
    /// gizlenir, Translate kalır. Bir hücre değişince ya da çeviri bitince AOnChange çağrılır.
    class function CreateEmbedded(AParent: TWinControl; AClient: THVApiClient;
      AOnChange: TNotifyEvent): TfrmLanguageTexts; static;
    /// Gömülü kullanım: metinleri gösterir (değişiklik bildirilmez) / girilen değerleri ATexts'e yazar.
    procedure LoadTexts(const ATexts: TLanguageTexts);
    procedure ReadTexts(var ATexts: TLanguageTexts);
    /// True: çeviri sürüyor; bu sırada sayfa değiştirilmez ve ana form kapatılmaz.
    function Busy: Boolean;
  end;

implementation

{$R *.dfm}

uses
  System.UITypes,
  uAppTheme,
  System.Threading,
  uCaptionIds,
  uLiveForms,
  uLocalizer,
  fMessage;

const
  C_COL_LANGUAGE = 0;
  C_COL_NAME     = 1;
  C_COL_HINT     = 2;
  C_FIXED_ROWS   = 1;
  C_GRID_SPARE   = 28;   // gömülü kullanımda çizgiler ve dikey kaydırma çubuğu için ayrılan genişlik
  C_GRID_GAP_DIVISOR = 3;  // liste ile alt şerit arasındaki boşluk: sol kenar boşluğunun üçte biri
  C_TITLE_LANGUAGE = 'Language';
  C_TITLE_NAME     = 'Name';
  C_TITLE_HINT     = 'Hint';
  // Sütun başlıklarının caption kayıtları
  C_CAP_LANGUAGE   = 11981;  // Language / Dil
  C_CAP_NAME       = 10587;  // Name / İsim
  C_CAP_HINT       = 23676;  // Hint / İpucu
  // Mesaj kayıtları; sabit metinler yalnızca kayıt bulunamazsa gösterilir.
  C_MESSAGE_ASK_SOURCE = 23678;  // Both English and Turkish are filled. Translate from English? (ipucu kayıtta)
  C_MESSAGE_NO_SOURCE  = 23679;  // Enter the English or the Turkish name first.
  C_MESSAGE_NOTHING    = 23680;  // There is nothing to translate: all languages are already filled.
  C_MESSAGE_FAILED     = 23681;  // %d text(s) could not be translated.

  C_LANGUAGE_EN    = 'EN';
  C_LANGUAGE_TR    = 'TR';
  C_NO_ROW         = -1;
  C_FOCUS_NO       = 2;   // kaynak sorusunda odak No'da: varsayılan kaynak Türkçe

  C_TEXT_NO_SOURCE   = 'Enter the English or the Turkish name first.';
  C_TEXT_ASK_SOURCE  = 'Both English and Turkish are filled. Translate from English?';
  C_TEXT_NOTHING     = 'There is nothing to translate: all languages are already filled.';
  C_TEXT_FAILED      = '%d text(s) could not be translated.';

type
  /// Çevrilecek tek hücre.
  TTranslateJob = record
    Col: Integer;
    Row: Integer;
    Text: string;
    ToLanguage: string;
  end;

class function TfrmLanguageTexts.Execute(AClient: THVApiClient; var ATexts: TLanguageTexts;
  const ASubtitle: string): Boolean;
var
  LForm: TfrmLanguageTexts;
begin
  LForm := TfrmLanguageTexts.Create(nil);
  try
    LForm.FClient := AClient;
    TAppTheme.ApplyTo(LForm);
    TLocalizer.Apply(LForm);
    // Formun Tag değeri FormID'dir (bu formun form kaydı yok); başlık caption kaydından alınır.
    LForm.Caption                := TLocalizer.Caption(C_CAP_LANGUAGE_DETAILS, LForm.Caption);
    LForm.lblSubtitle.Caption    := ASubtitle;
    LForm.lblSubtitle.Font.Color := C_COLOR_TEXT_SECONDARY;
    LForm.Fill(ATexts);
    Result := LForm.ShowModal = mrOk;
    if Result then
      LForm.Read(ATexts);
  finally
    LForm.Free;
  end;
end;

class function TfrmLanguageTexts.CreateEmbedded(AParent: TWinControl; AClient: THVApiClient;
  AOnChange: TNotifyEvent): TfrmLanguageTexts;
begin
  Result := TfrmLanguageTexts.Create(AParent);
  try
    Result.FClient     := AClient;
    Result.BorderStyle := bsNone;
    // Liste, gizlenen alt başlığın yerinden başlar; boyutu sayfaya göre EmbeddedResize içinde verilir.
    // (Çapa kullanılmaz: form henüz penceresizken çapanın hesabı başlık çubuklu boyuta göre yapılır ve liste
    // sayfadan kısa kalır.)
    Result.lblSubtitle.Visible := False;
    Result.grdTexts.Top        := Result.lblSubtitle.Top;
    Result.OnResize            := Result.EmbeddedResize;
    Result.btnOk.Visible     := False;
    Result.btnCancel.Visible := False;
    Result.Parent := AParent;
    Result.Align  := alClient;
    TAppTheme.ApplyTo(Result);
    TLocalizer.Apply(Result);
    Result.FOnChange              := AOnChange;
    Result.grdTexts.OnSetEditText := Result.GridSetEditText;
    Result.Visible := True;
    Result.EmbeddedResize(nil);
  except
    Result.Free;
    raise;
  end;
end;

// Gömülü kullanım: liste sayfayı doldurur (altta Translate şeridine kadar); ad ve ipucu sütunları kalan
// genişliği paylaşır. Sayfa her boyut değiştirdiğinde çağrılır.
procedure TfrmLanguageTexts.EmbeddedResize(Sender: TObject);
var
  LGap: Integer;
  LWidth: Integer;
begin
  LGap := grdTexts.Left div C_GRID_GAP_DIVISOR;
  grdTexts.SetBounds(grdTexts.Left, grdTexts.Top, ClientWidth - 2 * grdTexts.Left,
    ClientHeight - pnlFooter.Height - grdTexts.Top - LGap);
  LWidth := (grdTexts.Width - grdTexts.ColWidths[C_COL_LANGUAGE] - C_GRID_SPARE) div 2;
  if LWidth > grdTexts.DefaultColWidth then
  begin
    grdTexts.ColWidths[C_COL_NAME] := LWidth;
    grdTexts.ColWidths[C_COL_HINT] := LWidth;
  end;
end;

procedure TfrmLanguageTexts.NotifyChange;
begin
  if not FLoading and Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TfrmLanguageTexts.GridSetEditText(Sender: TObject; ACol: LongInt; ARow: LongInt; const Value: string);
begin
  NotifyChange;
end;

procedure TfrmLanguageTexts.LoadTexts(const ATexts: TLanguageTexts);
begin
  FLoading := True;
  try
    Fill(ATexts);
  finally
    FLoading := False;
  end;
end;

procedure TfrmLanguageTexts.ReadTexts(var ATexts: TLanguageTexts);
begin
  Read(ATexts);
end;

function TfrmLanguageTexts.Busy: Boolean;
begin
  Result := FBusy;
end;

procedure TfrmLanguageTexts.Fill(const ATexts: TLanguageTexts);
var
  LIndex: Integer;
begin
  grdTexts.RowCount := C_FIXED_ROWS + Length(ATexts.Items);
  SetLength(FCodes, Length(ATexts.Items));
  grdTexts.Cells[C_COL_LANGUAGE, 0] := TLocalizer.Caption(C_CAP_LANGUAGE, C_TITLE_LANGUAGE);
  grdTexts.Cells[C_COL_NAME, 0]     := TLocalizer.Caption(C_CAP_NAME, C_TITLE_NAME);
  grdTexts.Cells[C_COL_HINT, 0]     := TLocalizer.Caption(C_CAP_HINT, C_TITLE_HINT);
  for LIndex := 0 to High(ATexts.Items) do
  begin
    FCodes[LIndex] := ATexts.Items[LIndex].Code;
    grdTexts.Cells[C_COL_LANGUAGE, LIndex + C_FIXED_ROWS] :=
      Format('%s (%s)', [ATexts.Items[LIndex].LanguageName, ATexts.Items[LIndex].Code]);
    grdTexts.Cells[C_COL_NAME, LIndex + C_FIXED_ROWS] := ATexts.Items[LIndex].Name;
    grdTexts.Cells[C_COL_HINT, LIndex + C_FIXED_ROWS] := ATexts.Items[LIndex].Hint;
  end;
end;

// ACode dilinin grid satırı; dil listede yoksa C_NO_ROW.
function TfrmLanguageTexts.RowOf(const ACode: string): Integer;
var
  LIndex: Integer;
begin
  Result := C_NO_ROW;
  for LIndex := 0 to High(FCodes) do
  begin
    if (Result = C_NO_ROW) and SameText(FCodes[LIndex], ACode) then
      Result := LIndex + C_FIXED_ROWS;
  end;
end;

// Kaynak dilin satırını belirler: adı dolu olan dil (İngilizce ya da Türkçe); ikisi de doluysa sorulur
// ve varsayılan Türkçedir. İkisi de boşsa False döner.
function TfrmLanguageTexts.ChooseSource(out ASourceRow: Integer): Boolean;
var
  LHasEN: Boolean;
  LHasTR: Boolean;
  LRowEN: Integer;
  LRowTR: Integer;
begin
  LRowEN := RowOf(C_LANGUAGE_EN);
  LRowTR := RowOf(C_LANGUAGE_TR);
  LHasEN := (LRowEN <> C_NO_ROW) and (Trim(grdTexts.Cells[C_COL_NAME, LRowEN]) <> '');
  LHasTR := (LRowTR <> C_NO_ROW) and (Trim(grdTexts.Cells[C_COL_NAME, LRowTR]) <> '');
  ASourceRow := C_NO_ROW;
  if LHasEN and LHasTR then
  begin
    if TfrmMessage.Confirm(C_MESSAGE_ASK_SOURCE, C_FOCUS_NO,
      TLocalizer.Message(C_MESSAGE_ASK_SOURCE, C_TEXT_ASK_SOURCE)) then
      ASourceRow := LRowEN
    else
      ASourceRow := LRowTR;
  end
  else if LHasEN then
    ASourceRow := LRowEN
  else if LHasTR then
    ASourceRow := LRowTR;
  Result := ASourceRow <> C_NO_ROW;
end;

procedure TfrmLanguageTexts.SetBusy(ABusy: Boolean);
begin
  FBusy                := ABusy;
  btnTranslate.Enabled := not ABusy;
  btnOk.Enabled        := not ABusy;
  btnCancel.Enabled    := not ABusy;
  grdTexts.Enabled     := not ABusy;
  if ABusy then
    Screen.Cursor := crAppStart
  else
    Screen.Cursor := crDefault;
end;

procedure TfrmLanguageTexts.SetCell(ACol: Integer; ARow: Integer; const AText: string);
begin
  grdTexts.Cells[ACol, ARow] := AText;
end;

// Arka plan thread'inden çağrılır: hücreye yazmayı ana thread'e bırakır. Ayrı yordam olduğu için her
// çağrı kendi değerlerini yakalar.
procedure TfrmLanguageTexts.QueueCell(ATicket: Integer; ACol: Integer; ARow: Integer; const AText: string);
begin
  TThread.Queue(nil,
    procedure
    begin
      if TLiveForms.IsLive(ATicket) then
        SetCell(ACol, ARow, AText);
    end);
end;

procedure TfrmLanguageTexts.TranslationFinished(AFailed: Integer; const AError: string);
begin
  SetBusy(False);
  // Gömülü kullanım: çevrilen hücreler formu değişmiş sayar.
  NotifyChange;
  if AFailed > 0 then
    TfrmMessage.Execute(C_MESSAGE_FAILED, 1,
      Format(TLocalizer.Message(C_MESSAGE_FAILED, C_TEXT_FAILED), [AFailed]), AError);
end;

// Çeviri sürerken form kapatılmaz: arka plandaki işin sonucu forma döner.
procedure TfrmLanguageTexts.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := not FBusy;
end;

// Otomatik çeviri: kaynak dildeki ad ve ipucu, boş olan diğer dillere çevrilir. Dolu hücrelere dokunulmaz.
// Çağrılar arka planda sırayla yapılır; her sonuç geldikçe hücresine yazılır. Çevrilemeyen metin olursa
// diğerlerine devam edilir ve sonunda kaç metnin çevrilemediği bildirilir.
procedure TfrmLanguageTexts.btnTranslateClick(Sender: TObject);
var
  LClient: THVApiClient;
  LCol: Integer;
  LFrom: string;
  LJob: TTranslateJob;
  LJobs: TArray<TTranslateJob>;
  LRow: Integer;
  LSourceRow: Integer;
  LText: string;
  LTicket: Integer;
begin
  if FBusy then
    Exit;
  // Düzenlenmekte olan hücrenin değeri grid'e yazılsın.
  grdTexts.EditorMode := False;
  if not ChooseSource(LSourceRow) then
  begin
    TfrmMessage.Execute(C_MESSAGE_NO_SOURCE, 1, TLocalizer.Message(C_MESSAGE_NO_SOURCE, C_TEXT_NO_SOURCE));
    Exit;
  end;
  LFrom := FCodes[LSourceRow - C_FIXED_ROWS];
  LJobs := nil;
  for LCol := C_COL_NAME to C_COL_HINT do
  begin
    LText := Trim(grdTexts.Cells[LCol, LSourceRow]);
    for LRow := C_FIXED_ROWS to grdTexts.RowCount - 1 do
    begin
      if (LText <> '') and (LRow <> LSourceRow) and (Trim(grdTexts.Cells[LCol, LRow]) = '') then
      begin
        LJob.Col        := LCol;
        LJob.Row        := LRow;
        LJob.Text       := LText;
        LJob.ToLanguage := FCodes[LRow - C_FIXED_ROWS];
        LJobs           := LJobs + [LJob];
      end;
    end;
  end;
  if Length(LJobs) = 0 then
  begin
    TfrmMessage.Execute(C_MESSAGE_NOTHING, 1, TLocalizer.Message(C_MESSAGE_NOTHING, C_TEXT_NOTHING));
    Exit;
  end;
  LClient := FClient;
  SetBusy(True);
  LTicket := TLiveForms.Ticket(Self);
  TTask.Run(
    procedure
    var
      LError: string;
      LFailed: Integer;
      LIndex: Integer;
    begin
      LError  := '';
      LFailed := 0;
      for LIndex := 0 to High(LJobs) do
      begin
        try
          QueueCell(LTicket, LJobs[LIndex].Col, LJobs[LIndex].Row,
            LClient.Translate(LJobs[LIndex].Text, LFrom, LJobs[LIndex].ToLanguage));
        except
          on E: Exception do
          begin
            Inc(LFailed);
            LError := E.Message;
          end;
        end;
      end;
      TThread.Queue(nil,
        procedure
        begin
          // Form yanıt beklenirken serbest kaldıysa sonuç atılır.
          if TLiveForms.IsLive(LTicket) then
            TranslationFinished(LFailed, LError)
          else
            Screen.Cursor := crDefault;
        end);
    end);
end;

procedure TfrmLanguageTexts.Read(var ATexts: TLanguageTexts);
var
  LIndex: Integer;
begin
  // Düzenlenmekte olan hücrenin değeri grid'e yazılsın.
  grdTexts.EditorMode := False;
  for LIndex := 0 to High(ATexts.Items) do
  begin
    ATexts.Items[LIndex].Name := Trim(grdTexts.Cells[C_COL_NAME, LIndex + C_FIXED_ROWS]);
    ATexts.Items[LIndex].Hint := Trim(grdTexts.Cells[C_COL_HINT, LIndex + C_FIXED_ROWS]);
  end;
end;

end.
