unit fMessage;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls;

type
  /// Mesaj diyaloğunda basılan düğme.
  TButtonType = (btOk, btYes, btNo, btCancel);

  /// Sisteme özel mesaj diyaloğu. Üstte uygulamanın banner'ı, altında solda mesaj türünün ikonu,
  /// yanında 12 punto mesaj metni ve onun altında mesajın ipucu; en altta mesaj türüne göre düğmeler.
  ///
  ///   if TfrmMessage.Execute(12345, 2) = btYes then ...                 // Yes / No, odak No'da
  ///   TfrmMessage.Execute(12346, 1, '', '', 'R-1024|Antalya');           // %s yerlerine değerler
  ///   TfrmMessage.Execute(0, 1, 'Connection lost.', 'Check the network.'); // kaydı olmayan mesaj
  ///
  /// Mesaj kaydı [system].[Captions] (CaptionType 1005) tablosundadır ve girişte yüklenen caption
  /// setinden okunur (TLocalizer):
  ///   metin  = kaydın adı (kullanıcının dilinde; yoksa İngilizce), ipucu = kaydın ipucu
  ///   tür    = kaydın Level değeri = "MessageTypes" seçim listesindeki türün [Order] değeri
  ///   ikon   = kaydın ikonu; yoksa türün ikonu
  /// Düğmeler: tür onay (confirmation) ise Yes ve No; diğer türlerde OK.
  /// Yanıtına göre iş yapılan sorularda (silme onayı gibi) Confirm kullanılır: mesaj kaydının türü ne
  /// olursa olsun Yes / No gösterir; böylece türü girilmemiş bir kayıt yüzünden soru yanıtsız kalmaz.
  ///   if TfrmMessage.Confirm(20882) then ...                             // Yes'e basıldıysa True
  /// Diyalog başlıktaki X ya da Esc ile kapatılırsa: Cancel düğmesi görünüyorsa btCancel, yoksa No
  /// görünüyorsa btNo, o da yoksa btOk döner.
  TfrmMessage = class(TForm)
    imgBanner: TImage;
    pbIcon: TPaintBox;
    lblMessage: TLabel;
    lblHint: TLabel;
    pnlButtons: TPanel;
    btnOk: TButton;
    btnYes: TButton;
    btnNo: TButton;
    btnCancel: TButton;
    procedure pbIconPaint(Sender: TObject);
  strict private
    /// True: türe bakılmadan Yes / No gösterilir (Confirm).
    FForceConfirm: Boolean;
    FIconID: Integer;
    procedure ArrangeButtons(ADefault: Integer);
    procedure ArrangeTexts;
    procedure FitLabel(ALabel: TLabel);
    function FallbackButton: TButton;
    procedure Setup(AMessageID: Integer; AMessagePos: Integer; const AMessageText: string;
      const AMessageHint: string; const AMessageFormat: string);
  public
    /// Mesajı gösterir ve basılan düğmeyi döndürür.
    ///   AMessageID      mesaj kaydının numarası (CaptionID). 0 ya da bilinmeyen numara: tür yoktur, OK çıkar.
    ///   AMessagePos     odakta açılacak (varsayılan) düğmenin sırası: 1 = ilk görünen düğme, 2 = ikinci ...
    ///   AMessageText    doluysa kayıttaki metin yerine bu gösterilir.
    ///   AMessageHint    doluysa kayıttaki ipucu yerine bu gösterilir.
    ///   AMessageFormat  metindeki ve ipucundaki %s yerlerine sırayla konacak değerler, '|' ile ayrılmış.
    class function Execute(AMessageID: Integer; AMessagePos: Smallint; AMessageText: string = '';
      AMessageHint: string = ''; AMessageFormat: string = ''): TButtonType; static;
    /// Mesajı her zaman Yes / No düğmeleriyle sorar; Yes'e basıldıysa True döner (X ya da Esc = No).
    /// AMessagePos varsayılanı 2'dir: odak No düğmesinde açılır.
    class function Confirm(AMessageID: Integer; AMessagePos: Smallint = 2; AMessageText: string = '';
      AMessageHint: string = ''; AMessageFormat: string = ''): Boolean; static;
  end;

implementation

{$R *.dfm}

uses
  System.Math,
  System.StrUtils,
  System.Types,
  System.UITypes,
  uAppBanner,
  uAppTheme,
  uIconLibrary,
  uLabelSets,
  uLocalizer;

const
  C_SET_MESSAGE_TYPES  = 'MessageTypes';
  C_PLACEHOLDER        = '%s';
  C_VALUE_SEPARATOR    = '|';
  // MessageTypes setindeki onay (confirmation) türünün CaptionID değeri.
  C_CAPTION_TYPE_CONFIRMATION = 21858;
  C_NO_TYPE            = -1;

  // Yerleşim (96 dpi)
  C_BASE_PPI      = 96;
  C_TEXT_GAP      = 8;
  C_TEXT_MARGIN   = 24;
  C_BOTTOM_MARGIN = 20;
  C_BUTTON_GAP    = 8;
  C_BUTTON_MARGIN = 16;

// AText içindeki %s yerlerine AValues ('|' ile ayrılmış) değerlerini sırayla koyar. Değer sayısı
// yer tutuculardan azsa kalan %s'ler olduğu gibi kalır; fazlaysa fazlası kullanılmaz.
function ApplyValues(const AText: string; const AValues: string): string;
var
  LFrom: Integer;
  LPos: Integer;
  LValue: string;
begin
  Result := AText;
  if AValues <> '' then
  begin
    LFrom := 1;
    for LValue in AValues.Split([C_VALUE_SEPARATOR]) do
    begin
      LPos := PosEx(C_PLACEHOLDER, Result, LFrom);
      if LPos > 0 then
      begin
        Result := Copy(Result, 1, LPos - 1) + LValue + Copy(Result, LPos + Length(C_PLACEHOLDER), MaxInt);
        // Konan değerin içinde %s geçse de yeniden yer tutucu sayılmaz.
        LFrom := LPos + Length(LValue);
      end;
    end;
  end;
end;

// Mesajın türü: MessageTypes setinde [Order] değeri ALevel olan öğe.
function FindMessageType(ALevel: Integer; out AType: TLabelItem): Boolean;
var
  LItem: TLabelItem;
begin
  Result := False;
  AType  := Default(TLabelItem);
  for LItem in TLabelSets.Items(C_SET_MESSAGE_TYPES) do
  begin
    if not Result and (LItem.Order = ALevel) then
    begin
      AType  := LItem;
      Result := True;
    end;
  end;
end;

function IsConfirmation(const AType: TLabelItem): Boolean;
begin
  Result := AType.CaptionID = C_CAPTION_TYPE_CONFIRMATION;
end;

class function TfrmMessage.Execute(AMessageID: Integer; AMessagePos: Smallint; AMessageText: string;
  AMessageHint: string; AMessageFormat: string): TButtonType;
var
  LForm: TfrmMessage;
  LResult: TModalResult;
begin
  LForm := TfrmMessage.Create(nil);
  try
    LForm.Setup(AMessageID, AMessagePos, AMessageText, AMessageHint, AMessageFormat);
    LResult := LForm.ShowModal;
    // Başlıktaki X ile kapatma (ya da görünmeyen bir düğmenin sonucu) yedek düğmeye çevrilir.
    if ((LResult = mrOk) and not LForm.btnOk.Visible) or ((LResult = mrYes) and not LForm.btnYes.Visible) or
      ((LResult = mrNo) and not LForm.btnNo.Visible) or ((LResult = mrCancel) and not LForm.btnCancel.Visible) or
      not (LResult in [mrOk, mrYes, mrNo, mrCancel]) then
      LResult := LForm.FallbackButton.ModalResult;
    case LResult of
      mrYes:    Result := btYes;
      mrNo:     Result := btNo;
      mrCancel: Result := btCancel;
    else
      Result := btOk;
    end;
  finally
    LForm.Free;
  end;
end;

class function TfrmMessage.Confirm(AMessageID: Integer; AMessagePos: Smallint; AMessageText: string;
  AMessageHint: string; AMessageFormat: string): Boolean;
var
  LForm: TfrmMessage;
begin
  LForm := TfrmMessage.Create(nil);
  try
    LForm.FForceConfirm := True;
    LForm.Setup(AMessageID, AMessagePos, AMessageText, AMessageHint, AMessageFormat);
    Result := LForm.ShowModal = mrYes;
  finally
    LForm.Free;
  end;
end;

// X ya da Esc ile kapatmada sayılacak düğme: Cancel, yoksa No, o da yoksa OK.
function TfrmMessage.FallbackButton: TButton;
begin
  if btnCancel.Visible then
    Result := btnCancel
  else if btnNo.Visible then
    Result := btnNo
  else
    Result := btnOk;
end;

procedure TfrmMessage.Setup(AMessageID: Integer; AMessagePos: Integer; const AMessageText: string;
  const AMessageHint: string; const AMessageFormat: string);
var
  LConfirmation: Boolean;
  LHasType: Boolean;
  LHint: string;
  LLevel: Integer;
  LText: string;
  LType: TLabelItem;
begin
  TAppTheme.ApplyTo(Self);
  // Düğme metinleri Tag değerlerindeki caption kayıtlarından gelir (OK 10217, Yes 10219, No 10220, Cancel 10236).
  TLocalizer.Apply(Self);
  TAppBanner.Render(imgBanner);
  LText := AMessageText;
  if LText = '' then
    LText := TLocalizer.Message(AMessageID, '');
  if LText = '' then
    LText := Format('Message %d', [AMessageID]);
  LHint := AMessageHint;
  if LHint = '' then
    LHint := TLocalizer.Hint(AMessageID);
  LLevel        := TLocalizer.Level(AMessageID, C_NO_TYPE);
  LHasType      := (LLevel <> C_NO_TYPE) and FindMessageType(LLevel, LType);
  LConfirmation := FForceConfirm or (LHasType and IsConfirmation(LType));
  // İkon: mesaj kaydınınki; yoksa türününki.
  FIconID := TLocalizer.IconID(AMessageID, 0);
  if (FIconID <= 0) and LHasType then
    FIconID := LType.IconID;
  if LHasType then
    Caption := LType.Name
  else
    Caption := Application.Title;
  lblMessage.Caption    := ApplyValues(LText, AMessageFormat);
  lblHint.Caption       := ApplyValues(LHint, AMessageFormat);
  lblHint.Font.Color    := C_COLOR_TEXT_SECONDARY;
  lblHint.Visible       := lblHint.Caption <> '';
  // Onay türünde Yes / No; diğer türlerde (ve türü bilinmeyen mesajda) OK.
  btnYes.Visible    := LConfirmation;
  btnNo.Visible     := LConfirmation;
  btnOk.Visible     := not LConfirmation;
  btnCancel.Visible := False;
  try
    TIconLibrary.Load;
  except
    // İkon paketi yüklenemezse diyalog ikonsuz açılır.
    on E: Exception do
      FIconID := 0;
  end;
  ArrangeTexts;
  ArrangeButtons(AMessagePos);
end;

// Etiket diyaloğun sağ kenarına kadar genişletilir; yüksekliği, bu genişlikte satırlara bölünen
// metnine göre hesaplanır. (AutoSize açıkken etiket tasarımdaki kısa metnin genişliğine daralıyordu.)
procedure TfrmMessage.FitLabel(ALabel: TLabel);
var
  LRect: TRect;
  LText: string;
begin
  ALabel.Width := ClientWidth - ALabel.Left - MulDiv(C_TEXT_MARGIN, CurrentPPI, C_BASE_PPI);
  LRect        := Rect(0, 0, ALabel.Width, 0);
  LText        := ALabel.Caption;
  Canvas.Font  := ALabel.Font;
  DrawText(Canvas.Handle, PChar(LText), Length(LText), LRect, DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
  ALabel.Height := LRect.Bottom;
end;

// Metinlerin yüksekliğine göre ipucunun yeri ve diyaloğun yüksekliği ayarlanır.
procedure TfrmMessage.ArrangeTexts;
var
  LBottom: Integer;
begin
  FitLabel(lblMessage);
  FitLabel(lblHint);
  LBottom := lblMessage.Top + lblMessage.Height;
  if lblHint.Visible then
  begin
    lblHint.Top := LBottom + MulDiv(C_TEXT_GAP, CurrentPPI, C_BASE_PPI);
    LBottom     := lblHint.Top + lblHint.Height;
  end;
  LBottom      := Max(LBottom, pbIcon.Top + pbIcon.Height);
  ClientHeight := LBottom + MulDiv(C_BOTTOM_MARGIN, CurrentPPI, C_BASE_PPI) + pnlButtons.Height;
end;

// Görünen düğmeler sağa yaslanır (OK, Yes, No, Cancel sırasıyla). ADefault: odakta açılacak düğmenin
// sırası (1 = ilk görünen); geçersizse ilk düğme. Esc, yedek düğmeye basılmış sayılır.
procedure TfrmMessage.ArrangeButtons(ADefault: Integer);
var
  LButton: TButton;
  LButtons: TArray<TButton>;
  LFallback: TButton;
  LIndex: Integer;
  LLeft: Integer;
  LVisible: TArray<TButton>;
begin
  LButtons := TArray<TButton>.Create(btnOk, btnYes, btnNo, btnCancel);
  LVisible := nil;
  for LButton in LButtons do
  begin
    LButton.Default := False;
    LButton.Cancel  := False;
    if LButton.Visible then
      LVisible := LVisible + [LButton];
  end;
  LLeft := pnlButtons.ClientWidth - MulDiv(C_BUTTON_MARGIN, CurrentPPI, C_BASE_PPI);
  for LIndex := High(LVisible) downto 0 do
  begin
    Dec(LLeft, LVisible[LIndex].Width);
    LVisible[LIndex].Left     := LLeft;
    LVisible[LIndex].TabOrder := LIndex;
    Dec(LLeft, MulDiv(C_BUTTON_GAP, CurrentPPI, C_BASE_PPI));
  end;
  LFallback        := FallbackButton;
  LFallback.Cancel := True;
  if Length(LVisible) > 0 then
  begin
    LIndex := ADefault - 1;
    if (LIndex < 0) or (LIndex > High(LVisible)) then
      LIndex := 0;
    LVisible[LIndex].Default := True;
    ActiveControl            := LVisible[LIndex];
  end;
end;

procedure TfrmMessage.pbIconPaint(Sender: TObject);
begin
  if TIconLibrary.IsLoaded and (FIconID > 0) and (FIconID < TIconLibrary.Count) then
    TIconLibrary.Collection.Draw(pbIcon.Canvas, pbIcon.ClientRect, FIconID, True);
end;

end.
