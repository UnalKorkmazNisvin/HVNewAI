unit fCaptionEdit;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.WinXCtrls,
  Vcl.CheckLst,
  RzSpnEdt,
  fBaseEdit,
  uLocalizer,
  Vcl.Mask, RzEdit;

type
  TTranslateJob = record
    Target: TEdit;
    ToLanguage: string;
    Translated: string;
  end;

  /// Caption / mesaj kaydı giriş formu (tssystem.Captions). Standart işlemler TfrmBaseEdit'tedir.
  ///
  /// Diller: İngilizce ve Türkçe her zaman girilir. Kullanıcının dili bu ikisinden farklıysa
  /// o dilin ad ve ipucu alanları da açılır.
  ///
  /// Çeviri:
  ///   - "Translate automatically" işaretliyse İngilizce alandan çıkıldığında boş olan Türkçe
  ///     (ve varsa kullanıcı dili) alanı sunucudaki çeviri servisiyle doldurulur.
  ///   - Türkçe alandan çıkıldığında İngilizce alan boşsa çeviri yapılsın mı diye sorulur.
  ///   Dolu alanların üzerine yazılmaz.
  ///
  /// Türe göre değişen alanlar (bkz. ApplyType):
  ///   Caption (1003)  ReferenceID "LabelTypes" seçim listesinden seçilir; "Label sets" listesi açıktır:
  ///                   caption'ın gireceği seçim listeleri işaretlenir (birden çok olabilir). Listedeki
  ///                   adlar "LabelSets" setinden gelir (set tanım kayıtlarının İngilizce adları);
  ///                   işaretlenenler [LabelSets] kolonuna virgülle ayrılarak yazılır.
  ///   Mesaj (1005)    ReferenceID "MessageTypes" seçim listesinden seçilir; "Label sets" listesi gösterilmez
  ///                   ve boş kaydedilir (mesajlar hiçbir sete girmez). Listeden bir mesaj türü
  ///                   seçildiğinde türün ikonu kaydın IconID alanına, türün [Order] değeri Level alanına
  ///                   yazılır: Level mesajın türünü (Error, Info vb.) taşır. Bu iki alan mesajda kapalıdır;
  ///                   elle değiştirilemez.
  /// Reference listesi öğeleri ikonlarıyla gösterir (cbxReferenceDrawItem).
  TfrmCaptionEdit = class(TfrmBaseEdit)
    lblNameEN: TLabel;
    edtNameEN: TEdit;
    lblNameTR: TLabel;
    edtNameTR: TEdit;
    lblHintEN: TLabel;
    edtHintEN: TEdit;
    lblHintTR: TLabel;
    edtHintTR: TEdit;
    lblNameUser: TLabel;
    edtNameUser: TEdit;
    lblHintUser: TLabel;
    edtHintUser: TEdit;
    chkAutoTranslate: TCheckBox;
    lblIconId: TLabel;
    lkpIconID: TButtonedEdit;
    lblLevel: TLabel;
    edtLevel: TRzSpinEdit;
    lblType: TLabel;
    cbxType: TComboBox;
    lblGroupCode: TLabel;
    edtGroupCode: TEdit;
    lblGroup: TLabel;
    edtGroup: TRzSpinEdit;
    lblLine: TLabel;
    edtLine: TRzSpinEdit;
    lblOrder: TLabel;
    edtOrder: TRzSpinEdit;
    lblCategory: TLabel;
    edtCategory: TRzSpinEdit;
    lblTruvaId: TLabel;
    edtTruvaId: TRzSpinEdit;
    lblReferenceId: TLabel;
    cbxReference: TComboBox;
    lblLabelSets: TLabel;
    clbLabelSets: TCheckListBox;
    chkStatus: TCheckBox;
    chkIsGroup: TCheckBox;
    chkIsDefault: TCheckBox;
    chkIsSpecial: TCheckBox;
    tmrTranslate: TTimer;
    procedure TextFieldExit(Sender: TObject);
    procedure chkAutoTranslateClick(Sender: TObject);
    procedure tmrTranslateTimer(Sender: TObject);
    procedure cbxTypeChange(Sender: TObject);
    procedure clbLabelSetsClickCheck(Sender: TObject);
    procedure cbxReferenceChange(Sender: TObject);
    procedure cbxReferenceDrawItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
  strict private
    FCaptionID: Integer;
    FDetailJson: string;
    FEntry: TCaptionEntry;
    FJobs: TArray<TTranslateJob>;
    FLayoutAdjusted: Boolean;
    /// True: formda en az bir kez kayıt gösterildi (LoadData çalıştı). Formdaki New düğmesiyle açılan yeni
    /// kayıt, ekrandaki kaydın bazı değerlerini devralır (bkz. LoadData).
    FLoaded: Boolean;
    FNewCaptionID: Integer;
    /// Yeni kayıt için ön değerler: listenin türü (1003 / 1005) ve soldaki seçili grubun Group / Lines değeri.
    FNewGroup: Integer;
    FNewLines: Integer;
    FNewType: Integer;
    /// Listedeki Yeni ile açılan kayıtta, listede seçili olan kaydın numarası (0 = yok) ve FetchData'da okunan
    /// ayrıntısı: yeni kayıt sıra numarasını (bir fazlası), ikonu ve Reference değerini ondan devralır.
    FNewSourceID: Integer;
    FNewSourceJson: string;
    FPendingSource: TEdit;
    /// Kayıttaki ReferenceID; tür değişip liste yeniden dolarken seçim buna göre yapılır.
    FReferenceID: Integer;
    /// Kayıttaki [LabelSets] değeri (virgülle ayrılmış set adları).
    FLabelSets: string;
    /// "Label sets" satırı gizlenirken altındaki alanların yukarı alındığı miktar (geri açarken kullanılır).
    FLabelSetsShift: Integer;
    FRequestBody: string;
    function CheckNumber(AEdit: TRzSpinEdit; ALabel: TLabel; AMax: Integer; var AMessage: string): Boolean;
    function HasUserLanguage: Boolean;
    function IconIndexFromInput: Integer;
    function LabelSetsFromInput: string;
    function ReferenceSetName: string;
    function SelectedType: Integer;
    procedure AddJob(ATarget: TEdit; const AToLanguage: string);
    procedure AdjustLayout;
    procedure ApplyType;
    procedure FillLabelSets;
    procedure ApplyTranslations;
    procedure LoadDetailFields;
    procedure PrepareJobsFromEnglish(ASource: TEdit);
    procedure PrepareJobsFromTurkish(ASource: TEdit);
    procedure SetupSpin(AEdit: TRzSpinEdit; AMax: Integer);
    procedure ShowLabelSets(AVisible: Boolean);
    procedure ShowTitle;
    procedure StartTranslation(ASource: TEdit; const AFromLanguage: string);
  protected
    procedure FetchData; override;
    procedure LoadData; override;
    function ValidateData(out AMessage: string): Boolean; override;
    procedure CollectData; override;
    procedure SaveData; override;
    procedure AfterSave; override;
    procedure DeleteData; override;
    procedure AfterDelete; override;
  public
    /// Kaydı formda açar. Form açıkken bir kayıt eklendi, değişti ya da silindiyse True döner.
    class function EditCaption(ACaptionID: Integer): Boolean; static;
    /// Formu boş bir kayıtla açar. ACaptionType: 1003 caption, 1005 mesaj (Reference listesi ve alanlar buna
    /// göre kurulur). AGroup / ALines: yeni kaydın ön değerleri (listede seçili grup); 0 = yok.
    /// ASourceID: listede seçili kayıt (0 = yok); yeni kayıt Order + 1, ikon ve Reference değerlerini, grup
    /// verilmediyse Group / Line değerlerini de ondan devralır.
    class function NewCaption(ACaptionType: Integer; AGroup: Integer = 0; ALines: Integer = 0;
      ASourceID: Integer = 0): Boolean; static;
  end;

implementation

{$R *.dfm}

uses
  System.Generics.Collections,
  System.JSON,
  System.UITypes,
  Vcl.Dialogs,
  uAppContext,
  uApiClient,
  uAppTheme,
  uIconLibrary,
  System.Math,
  System.Types,
  Vcl.Themes,
  uJsonHelper,
  uLabelSets,
  uLanguageTexts,
  fMessage;

const
  C_LANGUAGE_EN          = 'EN';
  C_LANGUAGE_TR          = 'TR';
  C_MAX_LEVEL            = 255;
  C_MAX_SMALLINT         = 32767;  // Group, Line, Order
  C_MAX_TINYINT          = 255;    // Category
  C_NEW_CATEGORY         = 1;
  C_TYPE_INDEX_LABEL     = 0;
  C_TYPE_INDEX_MESSAGE   = 1;
  C_HTTP_NOT_IMPLEMENTED = 501;
  C_USER_ROW_HEIGHT      = 56;     // kullanıcı dili satırının yüksekliği (96 dpi)
  C_USER_ROW_TOP         = 124;
  // ReferenceID değerlerinin seçildiği seçim listeleri (TLabelSets)
  C_SET_LABEL_TYPES      = 'LabelTypes';
  C_SET_MESSAGE_TYPES    = 'MessageTypes';
  // Set tanım kayıtları: "Label sets" listesindeki adlar bu setin öğelerinin İngilizce adlarıdır.
  C_SET_LABEL_SETS       = 'LabelSets';
  C_MAX_LABEL_SETS       = 400;    // [system].[Captions].[LabelSets]
  C_SET_SEPARATOR        = ',';
  C_NO_REFERENCE         = 0;
  // Reference alanının etiketi: caption'da form tipi (LabelTypes), mesajda mesaj tipi (MessageTypes).
  C_CAP_FORM_TYPE        = 10838;  // Type of Form / Form Tipi (DFM'deki Tag ile aynı)
  C_CAP_MESSAGE_TYPE     = 14937;  // Message Type / Mesaj Tipi
  // Sistem mesajı (CaptionType 1005): İngilizce metin boşken Türkçeden çeviri onayı
  C_MESSAGE_TRANSLATE_EN = 23674;  // English text is empty. Do you want to translate it from Turkish?
  C_CONFIRM_FOCUS_YES    = 1;
  // Reference listesinin satırları (96 dpi)
  C_REFERENCE_ITEM_HEIGHT = 22;
  C_REFERENCE_ICON_SIZE   = 16;
  C_REFERENCE_PAD         = 4;
  C_REFERENCE_GAP         = 6;

class function TfrmCaptionEdit.EditCaption(ACaptionID: Integer): Boolean;
var
  LEntry: TCaptionEntry;
  LForm: TfrmCaptionEdit;
begin
  Result := False;
  if not TLocalizer.TryGetEntry(ACaptionID, LEntry) then
    Exit;
  LForm := TfrmCaptionEdit.Create(nil);
  try
    LForm.FCaptionID := ACaptionID;
    Result           := LForm.Execute(emEdit);
  finally
    LForm.Free;
  end;
end;

class function TfrmCaptionEdit.NewCaption(ACaptionType: Integer; AGroup: Integer; ALines: Integer;
  ASourceID: Integer): Boolean;
var
  LForm: TfrmCaptionEdit;
begin
  LForm := TfrmCaptionEdit.Create(nil);
  try
    LForm.FNewType     := ACaptionType;
    LForm.FNewGroup    := AGroup;
    LForm.FNewLines    := ALines;
    LForm.FNewSourceID := ASourceID;
    Result := LForm.Execute(emNew);
  finally
    LForm.Free;
  end;
end;

// Kullanıcının dili İngilizce ve Türkçe dışında bir dilse o dilin alanları da kullanılır.
function TfrmCaptionEdit.HasUserLanguage: Boolean;
begin
  Result := not SameText(TLocalizer.Language, C_LANGUAGE_EN) and not SameText(TLocalizer.Language, C_LANGUAGE_TR);
end;

function TfrmCaptionEdit.IconIndexFromInput: Integer;
begin
  // İkon numarası lkpIconID kutusunun Tag değerindedir (TfrmBaseEdit.IconValue).
  Result := IconValue;
end;

function TfrmCaptionEdit.SelectedType: Integer;
begin
  if cbxType.ItemIndex = C_TYPE_INDEX_MESSAGE then
    Result := C_CAPTION_TYPE_MESSAGE
  else
    Result := C_CAPTION_TYPE_LABEL;
end;

// "Label sets" listesinde işaretli adlar, virgülle birleştirilmiş.
function TfrmCaptionEdit.LabelSetsFromInput: string;
var
  LIndex: Integer;
begin
  Result := '';
  for LIndex := 0 to clbLabelSets.Items.Count - 1 do
  begin
    if clbLabelSets.Checked[LIndex] then
    begin
      if Result <> '' then
        Result := Result + C_SET_SEPARATOR;
      Result := Result + clbLabelSets.Items[LIndex];
    end;
  end;
end;

// "Label sets" listesini kurar: "LabelSets" setindeki adlar (İngilizce ad setin anahtarıdır; çevirisi
// kullanılmaz) ve kayıtta yazılı olup sette bulunmayan adlar (kaybolmasınlar diye). Kayıttaki adlar
// işaretlenir. Liste alfabetik sıralıdır (Sorted).
procedure TfrmCaptionEdit.FillLabelSets;
var
  LIndex: Integer;
  LItem: TLabelItem;
  LName: string;
begin
  clbLabelSets.Items.BeginUpdate;
  try
    clbLabelSets.Items.Clear;
    for LItem in TLabelSets.Items(C_SET_LABEL_SETS) do
    begin
      if (Trim(LItem.NameEN) <> '') and (clbLabelSets.Items.IndexOf(Trim(LItem.NameEN)) < 0) then
        clbLabelSets.Items.Add(Trim(LItem.NameEN));
    end;
    for LName in FLabelSets.Split([C_SET_SEPARATOR]) do
    begin
      if Trim(LName) <> '' then
      begin
        LIndex := clbLabelSets.Items.IndexOf(Trim(LName));
        if LIndex < 0 then
          clbLabelSets.Items.Add(Trim(LName));
      end;
    end;
  finally
    clbLabelSets.Items.EndUpdate;
  end;
  // İşaretler liste tamamlandıktan sonra verilir (sıralı listede satır numaraları eklemeyle değişir).
  for LName in FLabelSets.Split([C_SET_SEPARATOR]) do
  begin
    LIndex := clbLabelSets.Items.IndexOf(Trim(LName));
    if LIndex >= 0 then
      clbLabelSets.Checked[LIndex] := True;
  end;
end;

procedure TfrmCaptionEdit.clbLabelSetsClickCheck(Sender: TObject);
begin
  ControlChanged(Sender);
end;

// Türe bağlı alanlar: ReferenceID listesi türün setinden dolar (caption: LabelTypes, mesaj:
// MessageTypes) ve kayıttaki değer seçilir; "Label sets" listesi yalnızca caption'da görünür.
// Listenin ilk satırı "(None)" = 0. Kayıttaki değer sette yoksa (eski bir değer) kaybolmasın diye
// numarasıyla listeye eklenir.
procedure TfrmCaptionEdit.ApplyType;
var
  LIndex: Integer;
  LIsMessage: Boolean;
begin
  LIsMessage := SelectedType = C_CAPTION_TYPE_MESSAGE;
  cbxReference.ItemHeight := MulDiv(C_REFERENCE_ITEM_HEIGHT, CurrentPPI, 96);
  cbxReference.Items.BeginUpdate;
  try
    TLabelSets.Fill(cbxReference.Items, ReferenceSetName);
    cbxReference.Items.InsertObject(0, TLocalizer.Text('CaptionEdit.NoReference', '(None)'),
      TObject(NativeInt(C_NO_REFERENCE)));
    LIndex := TLabelSets.IndexOfID(cbxReference.Items, FReferenceID);
    if LIndex < 0 then
      LIndex := cbxReference.Items.AddObject(IntToStr(FReferenceID), TObject(NativeInt(FReferenceID)));
  finally
    cbxReference.Items.EndUpdate;
  end;
  cbxReference.ItemIndex := LIndex;
  if LIsMessage then
    lblReferenceId.Caption := TLocalizer.Caption(C_CAP_MESSAGE_TYPE, 'Message Type')
  else
    lblReferenceId.Caption := TLocalizer.Caption(C_CAP_FORM_TYPE, 'Type of Form');
  // Mesajlar hiçbir sete girmez: "Label sets" listesi mesajda gösterilmez.
  ShowLabelSets(not LIsMessage);
  // Mesajda IconID ve Level elle girilmez: değerleri seçilen mesaj türünden gelir (cbxReferenceChange).
  lkpIconID.Enabled      := not LIsMessage;
  lblIconId.Enabled      := not LIsMessage;
  edtLevel.Enabled       := not LIsMessage;
  lblLevel.Enabled       := not LIsMessage;
end;

// ReferenceID değerlerinin seçildiği set: caption'da LabelTypes, mesajda MessageTypes.
function TfrmCaptionEdit.ReferenceSetName: string;
begin
  if SelectedType = C_CAPTION_TYPE_MESSAGE then
    Result := C_SET_MESSAGE_TYPES
  else
    Result := C_SET_LABEL_TYPES;
end;

// Mesajda bir mesaj türü seçildiğinde türün ikonu IconID alanına, türün [Order] değeri Level alanına
// yazılır (Level mesajın türünü taşır; alanlar mesajda kapalıdır). "(None)" ya da sette olmayan bir
// değer seçilirse alanlara dokunulmaz. Kayıt açılırken çalışmaz: kayıttaki IconID ve Level olduğu gibi gösterilir.
procedure TfrmCaptionEdit.cbxReferenceChange(Sender: TObject);
var
  LItem: TLabelItem;
begin
  ControlChanged(Sender);
  if (SelectedType = C_CAPTION_TYPE_MESSAGE) and TLabelSets.TryGetItem(C_SET_MESSAGE_TYPES,
    TLabelSets.IDAt(cbxReference.Items, cbxReference.ItemIndex), LItem) then
  begin
    SetIconValue(LItem.IconID);
    edtLevel.Value  := Min(LItem.Order, C_MAX_LEVEL);
  end;
end;

// Reference listesinin satırı: (varsa) öğenin ikonu + adı.
procedure TfrmCaptionEdit.cbxReferenceDrawItem(Control: TWinControl; Index: Integer; Rect: TRect;
  State: TOwnerDrawState);
var
  LCanvas: TCanvas;
  LItem: TLabelItem;
  LSize: Integer;
  LText: string;
  LTextRect: TRect;
  LTop: Integer;
begin
  LCanvas := cbxReference.Canvas;
  if odSelected in State then
  begin
    LCanvas.Brush.Color := StyleServices.GetSystemColor(clHighlight);
    LCanvas.Font.Color  := StyleServices.GetSystemColor(clHighlightText);
  end
  else
  begin
    LCanvas.Brush.Color := StyleServices.GetSystemColor(clWindow);
    LCanvas.Font.Color  := StyleServices.GetSystemColor(clWindowText);
  end;
  LCanvas.Brush.Style := bsSolid;
  LCanvas.FillRect(Rect);
  if (Index >= 0) and (Index < cbxReference.Items.Count) then
  begin
    LText     := cbxReference.Items[Index];
    LSize     := MulDiv(C_REFERENCE_ICON_SIZE, CurrentPPI, 96);
    LTextRect := Rect;
    Inc(LTextRect.Left, MulDiv(C_REFERENCE_PAD, CurrentPPI, 96));
    // İkonu olmayan satırlarda da yer ayrılır: adlar alt alta hizalı kalır.
    if TLabelSets.TryGetItem(ReferenceSetName, TLabelSets.IDAt(cbxReference.Items, Index), LItem) and
      TIconLibrary.IsLoaded and (LItem.IconID > 0) and (LItem.IconID < TIconLibrary.Count) then
    begin
      LTop := Rect.Top + (Rect.Height - LSize) div 2;
      TIconLibrary.Collection.Draw(LCanvas, TRect.Create(LTextRect.Left, LTop, LTextRect.Left + LSize, LTop + LSize),
        LItem.IconID, True);
    end;
    Inc(LTextRect.Left, LSize + MulDiv(C_REFERENCE_GAP, CurrentPPI, 96));
    LCanvas.Brush.Style := bsClear;
    DrawText(LCanvas.Handle, PChar(LText), Length(LText), LTextRect,
      DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
  end;
end;

// "Label sets" satırını (etiket + liste) gösterir ya da gizler. Gizlenince altındaki alanlar satırın
// yüksekliği kadar yukarı alınır ve form kısalır; gösterilince eski yerlerine döner.
procedure TfrmCaptionEdit.ShowLabelSets(AVisible: Boolean);
var
  LControl: TControl;
  LDelta: Integer;
  LIndex: Integer;
  LTop: Integer;
begin
  if AVisible = clbLabelSets.Visible then
    Exit;
  // Satırın altındaki ilk alan onay kutularıdır.
  LTop := chkStatus.Top;
  if AVisible then
    LDelta := FLabelSetsShift
  else
  begin
    FLabelSetsShift := chkStatus.Top - lblLabelSets.Top;
    LDelta          := -FLabelSetsShift;
  end;
  lblLabelSets.Visible := AVisible;
  clbLabelSets.Visible := AVisible;
  // Alanlar "General" sayfasında olabilir (TfrmBaseEdit dil detayları için sayfa oluşturur): kap, alanın Parent'ıdır.
  for LIndex := 0 to chkStatus.Parent.ControlCount - 1 do
  begin
    LControl := chkStatus.Parent.Controls[LIndex];
    if (LControl <> lblLabelSets) and (LControl <> clbLabelSets) and (LControl.Top >= LTop) then
      LControl.Top := LControl.Top + LDelta;
  end;
  // Formun yüksekliği değişmez (kullanıcı kararı 02.12.2026): Messages formu da Etiketler ile aynı boydadır;
  // böylece dil detayları sayfasındaki liste kısalmaz. Gizlenen satırın yeri General sayfasının altında boş kalır.
end;

// Yeni kayıtta tür değişince türe bağlı alanlar yeniden kurulur.
procedure TfrmCaptionEdit.cbxTypeChange(Sender: TObject);
begin
  ControlChanged(Sender);
  ApplyType;
end;

procedure TfrmCaptionEdit.SetupSpin(AEdit: TRzSpinEdit; AMax: Integer);
begin
  AEdit.Min          := 0;
  AEdit.Max          := AMax;
  AEdit.CheckRange   := True;
  AEdit.AllowKeyEdit := True;
end;

// İlk yüklemede bir kez çalışır: sayı alanlarının sınırları verilir; kullanıcı dili satırı
// kullanılmıyorsa gizlenir ve altındaki alanlar yukarı alınır.
procedure TfrmCaptionEdit.AdjustLayout;
var
  LControl: TControl;
  LIndex: Integer;
  LShift: Integer;
  LTop: Integer;
begin
  if FLayoutAdjusted then
    Exit;
  FLayoutAdjusted := True;
  SetupSpin(edtLevel, C_MAX_LEVEL);
  SetupSpin(edtGroup, C_MAX_SMALLINT);
  SetupSpin(edtLine, C_MAX_SMALLINT);
  SetupSpin(edtOrder, C_MAX_SMALLINT);
  SetupSpin(edtCategory, C_MAX_TINYINT);
  SetupSpin(edtTruvaId, MaxInt);
  chkAutoTranslate.Checked := TAppContext.Settings.AutoTranslate;
  lblNameUser.Visible := HasUserLanguage;
  edtNameUser.Visible := HasUserLanguage;
  lblHintUser.Visible := HasUserLanguage;
  edtHintUser.Visible := HasUserLanguage;
  if HasUserLanguage then
    Exit;
  LShift := MulDiv(C_USER_ROW_HEIGHT, CurrentPPI, 96);
  LTop   := MulDiv(C_USER_ROW_TOP, CurrentPPI, 96);
  for LIndex := 0 to edtNameUser.Parent.ControlCount - 1 do
  begin
    LControl := edtNameUser.Parent.Controls[LIndex];
    if LControl.Visible and (LControl.Top > LTop) then
      LControl.Top := LControl.Top - LShift;
  end;
  ClientHeight := ClientHeight - LShift;
end;

procedure TfrmCaptionEdit.ShowTitle;
var
  LFormTitle: string;
  LKind: string;
  LSubtitle: string;
  LTitle: string;
begin
  if Mode = emNew then
  begin
    LTitle    := TLocalizer.Text('CaptionEdit.NewTitle', 'New caption');
    LSubtitle := TLocalizer.Text('CaptionEdit.NewSubtitle', 'The number is assigned when the record is saved');
  end
  else
  begin
    if FEntry.CaptionType = C_CAPTION_TYPE_MESSAGE then
      LKind := TLocalizer.Text('CaptionEdit.KindMessage', 'System message')
    else
      LKind := TLocalizer.Text('CaptionEdit.KindCaption', 'Caption');
    LTitle    := Format('%s %d', [LKind, FCaptionID]);
    LSubtitle := Format(TLocalizer.Text('CaptionEdit.Subtitle', 'CaptionType %d'), [FEntry.CaptionType]);
  end;
  // Formun Tag değeri (FormID) form listesinde varsa başlık oradan gelir ([system].[System]);
  // kayda özel bilgi alt başlığa iner. Yoksa eskisi gibi kayıt bilgisi başlık olur.
  LFormTitle := TLocalizer.FormTitle(Integer(Tag), '');
  if LFormTitle <> '' then
    SetTitle(LFormTitle, LTitle + ' - ' + LSubtitle)
  else
    SetTitle(LTitle, LSubtitle);
end;

// Arka plan thread'inde çalışır: düzenlenecek kaydın tüm alanları sunucudan okunur.
procedure TfrmCaptionEdit.FetchData;
begin
  FDetailJson := '';
  if Mode = emEdit then
    FDetailJson := TAppContext.Client.GetCaption(FCaptionID, TLocalizer.Language)
  else if (FNewSourceID > 0) and not FLoaded then
  begin
    // Listeden açılan yeni kayıt: seçili kaydın ayrıntısı ön değerler için okunur. Okunamazsa form yine
    // açılır; yeni kayıt ön değersiz başlar.
    try
      FNewSourceJson := TAppContext.Client.GetCaption(FNewSourceID, TLocalizer.Language);
    except
      on E: Exception do
        FNewSourceJson := '';
    end;
  end;
end;

// Yeni kayıtta varsayılanlar, düzenlemede sunucu yanıtı.
procedure TfrmCaptionEdit.LoadDetailFields;
var
  LJson: TJSONValue;
  LRoot: TJSONObject;
begin
  edtNameEN.Text       := '';
  edtNameTR.Text       := '';
  edtNameUser.Text     := '';
  edtHintEN.Text       := '';
  edtHintTR.Text       := '';
  edtHintUser.Text     := '';
  lkpIconID.Tag        := 0;
  edtLevel.Value       := 0;
  edtGroupCode.Text    := '';
  edtGroup.Value       := 0;
  edtLine.Value        := 0;
  edtOrder.Value       := 0;
  edtCategory.Value    := C_NEW_CATEGORY;
  edtTruvaId.Value     := 0;
  FReferenceID         := C_NO_REFERENCE;
  FLabelSets           := '';
  chkStatus.Checked    := True;
  chkIsGroup.Checked   := False;
  chkIsDefault.Checked := False;
  chkIsSpecial.Checked := False;
  LJson := TJSONObject.ParseJSONValue(FDetailJson);
  try
    if not (LJson is TJSONObject) then
      Exit;
    LRoot                := TJSONObject(LJson);
    FEntry.CaptionType   := TJsonHelper.Int(LRoot, 'CaptionType', FEntry.CaptionType);
    edtNameEN.Text       := TJsonHelper.Str(LRoot, 'NameEN');
    edtNameTR.Text       := TJsonHelper.Str(LRoot, 'NameTR');
    edtNameUser.Text     := TJsonHelper.Str(LRoot, 'NameUser');
    edtHintEN.Text       := TJsonHelper.Str(LRoot, 'HintEN');
    edtHintTR.Text       := TJsonHelper.Str(LRoot, 'HintTR');
    edtHintUser.Text     := TJsonHelper.Str(LRoot, 'HintUser');
    lkpIconID.Tag        := TJsonHelper.Int(LRoot, 'IconID');
    edtLevel.Value       := TJsonHelper.Int(LRoot, 'Level');
    edtGroupCode.Text    := TJsonHelper.Str(LRoot, 'GroupCode');
    edtGroup.Value       := TJsonHelper.Int(LRoot, 'Group');
    edtLine.Value        := TJsonHelper.Int(LRoot, 'Lines');
    edtOrder.Value       := TJsonHelper.Int(LRoot, 'Order');
    edtCategory.Value    := TJsonHelper.Int(LRoot, 'Category');
    edtTruvaId.Value     := TJsonHelper.Int(LRoot, 'TruvaID');
    FReferenceID         := TJsonHelper.Int(LRoot, 'ReferenceID');
    FLabelSets           := TJsonHelper.Str(LRoot, 'LabelSets');
    chkStatus.Checked    := TJsonHelper.Int(LRoot, 'Status') <> 0;
    chkIsGroup.Checked   := TJsonHelper.Bool(LRoot, 'IsGroup');
    chkIsDefault.Checked := TJsonHelper.Bool(LRoot, 'IsDefault');
    chkIsSpecial.Checked := TJsonHelper.Bool(LRoot, 'IsSpecial');
  finally
    LJson.Free;
  end;
end;

// Ana thread'de, FetchData bittikten sonra çalışır. Mode = emNew ise boş kayıt hazırlanır;
// aksi halde alanlar sunucudan okunan güncel değerlerle dolar (Cancel ile geri alma da buradan geçer).
procedure TfrmCaptionEdit.LoadData;
var
  LCarry: Boolean;
  LHints: string;
  LIconID: Integer;
  LLevel: Integer;
  LNames: string;
  LOrder: Integer;
  LReferenceID: Integer;
  LSource: TJSONValue;
begin
  AdjustLayout;
  // Formdaki New düğmesi (kullanıcı kararı 04.12.2026; caption ve mesajda aynı): yeni kayıt ekrandaki kaydın
  // türünde ve grubunda başlar, sıra numarası bir artar, ikon ve Reference (form / mesaj tipi) aynı kalır.
  // Mesajda Level de kalır (mesaj tipinden gelir).
  LCarry       := (Mode = emNew) and FLoaded;
  LIconID      := 0;
  LLevel       := 0;
  LOrder       := 0;
  LReferenceID := C_NO_REFERENCE;
  if LCarry then
  begin
    if FEntry.CaptionType <> 0 then
      FNewType := FEntry.CaptionType;
    FNewGroup    := Round(edtGroup.Value);
    FNewLines    := Round(edtLine.Value);
    LOrder       := Min(Round(edtOrder.Value) + 1, C_MAX_SMALLINT);
    LIconID      := IconValue;
    LLevel       := Round(edtLevel.Value);
    LReferenceID := TLabelSets.IDAt(cbxReference.Items, cbxReference.ItemIndex);
  end
  else if (Mode = emNew) and (FNewSourceJson <> '') then
  begin
    // Listedeki Yeni: aynı değerler listede seçili kayıttan gelir (FetchData okudu). Solda grup seçili
    // değilse ("All") Group / Line da seçili kayıttan alınır.
    LSource := TJSONObject.ParseJSONValue(FNewSourceJson);
    try
      if LSource is TJSONObject then
      begin
        LCarry       := True;
        LOrder       := Min(TJsonHelper.Int(TJSONObject(LSource), 'Order') + 1, C_MAX_SMALLINT);
        LIconID      := TJsonHelper.Int(TJSONObject(LSource), 'IconID');
        LLevel       := TJsonHelper.Int(TJSONObject(LSource), 'Level');
        LReferenceID := TJsonHelper.Int(TJSONObject(LSource), 'ReferenceID');
        if (FNewGroup = 0) and (FNewLines = 0) then
        begin
          FNewGroup := TJsonHelper.Int(TJSONObject(LSource), 'Group');
          FNewLines := TJsonHelper.Int(TJSONObject(LSource), 'Lines');
        end;
      end;
    finally
      LSource.Free;
    end;
    FNewSourceJson := '';
  end;
  if (Mode = emNew) or not TLocalizer.TryGetEntry(FCaptionID, FEntry) then
  begin
    FEntry := Default(TCaptionEntry);
    // Yeni kayıt, açıldığı listenin türünde başlar (Messages ekranından açıldıysa mesaj).
    if FNewType = C_CAPTION_TYPE_MESSAGE then
      FEntry.CaptionType := C_CAPTION_TYPE_MESSAGE
    else
      FEntry.CaptionType := C_CAPTION_TYPE_LABEL;
  end;
  LoadDetailFields;
  if Mode = emNew then
  begin
    edtGroup.Value := FNewGroup;
    edtLine.Value  := FNewLines;
  end;
  if LCarry then
  begin
    edtOrder.Value := LOrder;
    lkpIconID.Tag  := LIconID;
    FReferenceID   := LReferenceID;
    if FEntry.CaptionType = C_CAPTION_TYPE_MESSAGE then
      edtLevel.Value := LLevel;
  end;
  // Dil detayları için kayıttaki tüm dillerin metinleri; yeni kayıtta boş.
  LNames := '';
  LHints := '';
  if Mode = emEdit then
    TLanguageTexts.ReadSource(FDetailJson, LNames, LHints);
  SetLanguageSource(LNames, LHints);
  ShowTitle;
  lblNameUser.Caption := Format(TLocalizer.Text('CaptionEdit.NameUser', 'Name (%s)'), [TLocalizer.Language]);
  lblHintUser.Caption := Format(TLocalizer.Text('CaptionEdit.HintUser', 'Hint (%s)'), [TLocalizer.Language]);
  if FEntry.CaptionType = C_CAPTION_TYPE_MESSAGE then
    cbxType.ItemIndex := C_TYPE_INDEX_MESSAGE
  else
    cbxType.ItemIndex := C_TYPE_INDEX_LABEL;
  cbxType.Enabled        := Mode = emNew;
  FillLabelSets;
  ApplyType;
  FLoaded := True;
  // İkon kutusunun adı ve ikonu yüklemeden sonra TfrmBaseEdit tarafından yazılır (lkpIconID).
end;

{ Çeviri }

procedure TfrmCaptionEdit.chkAutoTranslateClick(Sender: TObject);
begin
  TAppContext.Settings.AutoTranslate := chkAutoTranslate.Checked;
  TAppContext.Settings.Save;
end;

// Metin alanından çıkılınca çeviri gerekip gerekmediğine odak değişimi tamamlandıktan sonra bakılır
// (onay penceresi odak değişiminin ortasında açılmasın diye). Zamanlayıcı formla birlikte yok olur.
procedure TfrmCaptionEdit.TextFieldExit(Sender: TObject);
begin
  if (Sender is TEdit) and (Trim(TEdit(Sender).Text) <> '') then
  begin
    FPendingSource       := TEdit(Sender);
    tmrTranslate.Enabled := True;
  end;
end;

procedure TfrmCaptionEdit.AddJob(ATarget: TEdit; const AToLanguage: string);
begin
  // Dolu alanların üzerine yazılmaz.
  if not ATarget.Visible or (Trim(ATarget.Text) <> '') then
    Exit;
  SetLength(FJobs, Length(FJobs) + 1);
  FJobs[High(FJobs)].Target     := ATarget;
  FJobs[High(FJobs)].ToLanguage := AToLanguage;
  FJobs[High(FJobs)].Translated := '';
end;

// İngilizce alan: işaretliyse Türkçe ve (varsa) kullanıcı dili alanı otomatik çevrilir.
procedure TfrmCaptionEdit.PrepareJobsFromEnglish(ASource: TEdit);
begin
  if not chkAutoTranslate.Checked then
    Exit;
  if ASource = edtNameEN then
  begin
    AddJob(edtNameTR, C_LANGUAGE_TR);
    AddJob(edtNameUser, TLocalizer.Language);
  end
  else
  begin
    AddJob(edtHintTR, C_LANGUAGE_TR);
    AddJob(edtHintUser, TLocalizer.Language);
  end;
end;

// Türkçe alan: İngilizcesi boşsa çeviri için sorulur.
procedure TfrmCaptionEdit.PrepareJobsFromTurkish(ASource: TEdit);
var
  LTarget: TEdit;
begin
  if ASource = edtNameTR then
    LTarget := edtNameEN
  else
    LTarget := edtHintEN;
  if Trim(LTarget.Text) <> '' then
    Exit;
  // Sistemin kendi mesaj diyaloğuyla sorulur; odak Yes'tedir (çeviri dolu alanın üzerine yazmaz).
  // Mesaj kaydı caption setinde yoksa İngilizce metin gösterilir.
  if TfrmMessage.Confirm(C_MESSAGE_TRANSLATE_EN, C_CONFIRM_FOCUS_YES, TLocalizer.Message(C_MESSAGE_TRANSLATE_EN,
    'English text is empty. Do you want to translate it from Turkish?')) then
    AddJob(LTarget, C_LANGUAGE_EN);
end;

procedure TfrmCaptionEdit.tmrTranslateTimer(Sender: TObject);
var
  LSource: TEdit;
begin
  tmrTranslate.Enabled := False;
  LSource              := FPendingSource;
  FPendingSource       := nil;
  // Form kapanıyorsa ya da başka bir işlem sürüyorsa çeviri başlatılmaz.
  if (LSource = nil) or (ModalResult <> mrNone) or not Visible or not pnlContent.Enabled then
    Exit;
  FJobs := nil;
  if (LSource = edtNameEN) or (LSource = edtHintEN) then
  begin
    PrepareJobsFromEnglish(LSource);
    StartTranslation(LSource, C_LANGUAGE_EN);
  end
  else if (LSource = edtNameTR) or (LSource = edtHintTR) then
  begin
    PrepareJobsFromTurkish(LSource);
    StartTranslation(LSource, C_LANGUAGE_TR);
  end;
end;

procedure TfrmCaptionEdit.StartTranslation(ASource: TEdit; const AFromLanguage: string);
var
  LClient: THVApiClient;
  LText: string;
begin
  if Length(FJobs) = 0 then
    Exit;
  LClient := TAppContext.Client;
  LText   := Trim(ASource.Text);
  RunInBackground(
    procedure
    var
      LIndex: Integer;
    begin
      // Arka plan thread'i: yalnızca FJobs içindeki sonuç alanı doldurulur, arayüze dokunulmaz.
      try
        for LIndex := 0 to High(FJobs) do
          FJobs[LIndex].Translated := LClient.Translate(LText, AFromLanguage, FJobs[LIndex].ToLanguage);
      except
        on E: EApiError do
        begin
          if E.StatusCode = C_HTTP_NOT_IMPLEMENTED then
            raise Exception.Create(TLocalizer.Text('CaptionEdit.TranslateNotConfigured',
              'The translation service is not configured on the server yet.'));
          raise;
        end;
      end;
    end,
    ApplyTranslations);
end;

procedure TfrmCaptionEdit.ApplyTranslations;
var
  LJob: TTranslateJob;
begin
  for LJob in FJobs do
  begin
    // Çeviri sürerken kullanıcı alanı doldurduysa üzerine yazılmaz.
    if (LJob.Translated <> '') and (Trim(LJob.Target.Text) = '') then
      LJob.Target.Text := LJob.Translated;
  end;
  FJobs := nil;
end;

{ Doğrulama ve kayıt }

// Alan 0 ile AMax arasında değilse AMessage'ı doldurur ve False döner.
function TfrmCaptionEdit.CheckNumber(AEdit: TRzSpinEdit; ALabel: TLabel; AMax: Integer;
  var AMessage: string): Boolean;
begin
  Result := (AEdit.Value >= 0) and (AEdit.Value <= AMax);
  if not Result then
    AMessage := Format(TLocalizer.Text('CaptionEdit.ErrNumber', '%s must be a number between 0 and %d.'),
      [ALabel.Caption, AMax]);
end;

function TfrmCaptionEdit.ValidateData(out AMessage: string): Boolean;
begin
  AMessage := '';
  if Trim(edtNameEN.Text) = '' then
    AMessage := TLocalizer.Text('CaptionEdit.ErrNameEN', 'The English name is required.');
  // İkon arama formundan seçildiği için ayrıca denetlenmez.
  Result := (AMessage = '') and CheckNumber(edtLevel, lblLevel, C_MAX_LEVEL, AMessage) and
    CheckNumber(edtGroup, lblGroup, C_MAX_SMALLINT, AMessage) and
    CheckNumber(edtLine, lblLine, C_MAX_SMALLINT, AMessage) and
    CheckNumber(edtOrder, lblOrder, C_MAX_SMALLINT, AMessage) and
    CheckNumber(edtCategory, lblCategory, C_MAX_TINYINT, AMessage) and
    CheckNumber(edtTruvaId, lblTruvaId, MaxInt, AMessage);
  if Result and (Length(LabelSetsFromInput) > C_MAX_LABEL_SETS) then
  begin
    Result   := False;
    AMessage := Format(TLocalizer.Text('CaptionEdit.ErrLabelSets',
      'Too many label sets are selected (the names can be at most %d characters in total).'), [C_MAX_LABEL_SETS]);
  end;
end;

procedure TfrmCaptionEdit.CollectData;
var
  LBody: TJSONObject;
  LHintUser: string;
  LNameUser: string;
begin
  if Mode = emNew then
    FEntry.CaptionType := SelectedType;
  FEntry.NameEN := Trim(edtNameEN.Text);
  FEntry.HintEN := Trim(edtHintEN.Text);
  FEntry.IconID := IconIndexFromInput;
  FEntry.Level  := Round(edtLevel.Value);
  LBody := TJSONObject.Create;
  try
    LBody.AddPair('CaptionID', TJSONNumber.Create(FCaptionID));
    LBody.AddPair('CaptionType', TJSONNumber.Create(FEntry.CaptionType));
    LBody.AddPair('Language', TLocalizer.Language);
    LBody.AddPair('NameEN', FEntry.NameEN);
    LBody.AddPair('NameTR', Trim(edtNameTR.Text));
    LBody.AddPair('NameUser', Trim(edtNameUser.Text));
    LBody.AddPair('HintEN', FEntry.HintEN);
    LBody.AddPair('HintTR', Trim(edtHintTR.Text));
    LBody.AddPair('HintUser', Trim(edtHintUser.Text));
    LBody.AddPair('IconID', TJSONNumber.Create(FEntry.IconID));
    LBody.AddPair('Level', TJSONNumber.Create(FEntry.Level));
    LBody.AddPair('GroupCode', Trim(edtGroupCode.Text));
    LBody.AddPair('Group', TJSONNumber.Create(Round(edtGroup.Value)));
    LBody.AddPair('Lines', TJSONNumber.Create(Round(edtLine.Value)));
    LBody.AddPair('Order', TJSONNumber.Create(Round(edtOrder.Value)));
    LBody.AddPair('Category', TJSONNumber.Create(Round(edtCategory.Value)));
    LBody.AddPair('TruvaID', TJSONNumber.Create(Round(edtTruvaId.Value)));
    LBody.AddPair('ReferenceID',
      TJSONNumber.Create(TLabelSets.IDAt(cbxReference.Items, cbxReference.ItemIndex)));
    // Mesajlar hiçbir sete girmez; alan kapalıyken içeriği gönderilmez.
    if FEntry.CaptionType = C_CAPTION_TYPE_MESSAGE then
      LBody.AddPair('LabelSets', '')
    else
      LBody.AddPair('LabelSets', LabelSetsFromInput);
    LBody.AddPair('Status', TJSONNumber.Create(Ord(chkStatus.Checked)));
    LBody.AddPair('IsGroup', TJSONBool.Create(chkIsGroup.Checked));
    LBody.AddPair('IsDefault', TJSONBool.Create(chkIsDefault.Checked));
    LBody.AddPair('IsSpecial', TJSONBool.Create(chkIsSpecial.Checked));
    // Dil detayları formunda değişiklik yapıldıysa bütün dillerin metinleri de gönderilir; yapılmadıysa
    // gönderilmez ve diğer dillere dokunulmaz.
    if LanguageTextsEdited then
    begin
      LBody.AddPair('NamesJson', LanguageNamesJson);
      LBody.AddPair('HintsJson', LanguageHintsJson);
    end;
    LBody.AddPair('UserID',       TJSONNumber.Create(FClient.Session.UsersID));
    LBody.AddPair('UserTerminal', FClient.TerminalName);
    FRequestBody := LBody.ToJSON;
  finally
    LBody.Free;
  end;
  // Bellekteki kayıt: kullanıcının dilindeki metin; İngilizcesiyle aynıysa boş tutulur
  // (sunucunun gönderdiği biçim).
  if HasUserLanguage then
  begin
    LNameUser := Trim(edtNameUser.Text);
    LHintUser := Trim(edtHintUser.Text);
  end
  else if SameText(TLocalizer.Language, C_LANGUAGE_TR) then
  begin
    LNameUser := Trim(edtNameTR.Text);
    LHintUser := Trim(edtHintTR.Text);
  end
  else
  begin
    LNameUser := '';
    LHintUser := '';
  end;
  FEntry.NameUser := '';
  FEntry.HintUser := '';
  if LNameUser <> FEntry.NameEN then
    FEntry.NameUser := LNameUser;
  if LHintUser <> FEntry.HintEN then
    FEntry.HintUser := LHintUser;
end;

// Arka plan thread'inde çalışır: yalnızca CollectData'nın hazırladığı gövdeyi gönderir.
procedure TfrmCaptionEdit.SaveData;
begin
  if Mode = emNew then
    FNewCaptionID := TAppContext.Client.CreateCaption(FRequestBody)
  else
    TAppContext.Client.UpdateCaption(FRequestBody);
end;

procedure TfrmCaptionEdit.AfterSave;
begin
  if Mode = emNew then
    FCaptionID := FNewCaptionID;
  TLocalizer.UpdateEntry(FCaptionID, FEntry);
end;

// Arka plan thread'inde çalışır.
procedure TfrmCaptionEdit.DeleteData;
begin
  TAppContext.Client.DeleteCaption(FCaptionID);
end;

procedure TfrmCaptionEdit.AfterDelete;
begin
  TLocalizer.RemoveEntry(FCaptionID);
end;

end.
