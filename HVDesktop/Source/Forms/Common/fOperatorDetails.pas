unit fOperatorDetails;

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Mask,
  RzEdit,
  RzSpnEdt,
  uEntityLookups;

type
  /// Denetimin tasarımdaki yatay yeri (Resize'da genişliğe göre orantılanır).
  TDetailLayoutItem = record
    Control: TControl;
    Left: Integer;
    Width: Integer;
  end;

  /// Operatör kartının "Operational" sayfası: [common].[Operators].[Details] kolonundaki JSON'ın "operationals"
  /// nesnesi (eski programın Operatör Detayları ekranı). Form giriş formunun sayfasına gömülür ve yalnızca metni
  /// düzenler; kayıt ana formdaki Save ile yapılır.
  ///   LTab := TfrmOperatorDetails.CreateEmbedded(tabDetails, ControlChanged);
  ///   LTab.LoadJson(edtDetails.Text);
  ///   if LTab.TryGetJson(LJson, LMessage) then edtDetails.Text := LJson;
  /// Denetim ile JSON anahtarının eşleşmesi C_FIELDS tablosundadır; denetimin türü değerin biçimini verir:
  ///   spn (TRzSpinEdit) tam sayı, num (TEdit) ondalıklı sayı, chk (TCheckBox) 0 / 1,
  ///   lkp (TButtonedEdit) kayıt numarası (Tag değerinde), lst (TButtonedEdit) virgülle ayrılmış kodlar (JSON dizisi).
  /// lkp ve lst alanlarının seçim listesi ekran tanımındadır: operators / Details.<anahtar> (Sql 086).
  /// Sayfada bir şey değişmediyse JSON olduğu gibi geri verilir. Değiştiyse yalnızca farklı olan (ya da eksik)
  /// anahtarlar yazılır; formda gösterilmeyen anahtarlar (market, boards, creditCards, Points ...) korunur.
  TfrmOperatorDetails = class(TForm)
    sbxDetails: TScrollBox;
    lblSectionReservation: TLabel;
    bvlSectionReservation: TBevel;
    lblFieldClientCountry: TLabel;
    lblFieldClientLanguage: TLabel;
    lblFieldCurrency: TLabel;
    lblFieldApiLanguage: TLabel;
    lblFieldServiceType: TLabel;
    lblFieldReservationStatus: TLabel;
    lblFieldSalesType: TLabel;
    lblFieldApplicationType: TLabel;
    lblFieldContractUsage: TLabel;
    lblFieldTransferPolicy: TLabel;
    lblFieldTransferHotel: TLabel;
    lblFieldFlightOnly: TLabel;
    lblFieldRoundTrip: TLabel;
    lblFieldMarkets: TLabel;
    lblFieldCurrencies: TLabel;
    lblFieldLanguages: TLabel;
    lblFieldOperators: TLabel;
    lblSectionPayment: TLabel;
    bvlSectionPayment: TBevel;
    lblFieldPaymentMethod: TLabel;
    lblFieldPaymentDayType: TLabel;
    lblFieldPaymentDay: TLabel;
    lblSectionPax: TLabel;
    bvlSectionPax: TBevel;
    lblFieldMale: TLabel;
    lblFieldFemale: TLabel;
    lblFieldChild: TLabel;
    lblFieldInfant: TLabel;
    lblFieldChildAgeMax: TLabel;
    lblFieldInfantAge: TLabel;
    lblSectionOptions: TLabel;
    bvlSectionOptions: TBevel;
    lblFieldStdNights: TLabel;
    lblFieldMinStay: TLabel;
    lblFieldMaxStay: TLabel;
    lblFieldMinRoom: TLabel;
    lblFieldMaxRoom: TLabel;
    lblFieldNameMin: TLabel;
    lblFieldNameMax: TLabel;
    lkpClientCountry: TButtonedEdit;
    lkpClientLanguage: TButtonedEdit;
    lkpCurrency: TButtonedEdit;
    lkpApiLanguage: TButtonedEdit;
    lkpServiceType: TButtonedEdit;
    lkpReservationStatus: TButtonedEdit;
    lkpSalesType: TButtonedEdit;
    lkpApplicationType: TButtonedEdit;
    lkpContractUsage: TButtonedEdit;
    lkpTransferPolicy: TButtonedEdit;
    lkpTransferHotel: TButtonedEdit;
    lkpFlightOnly: TButtonedEdit;
    lkpRoundTrip: TButtonedEdit;
    lstMarkets: TButtonedEdit;
    lstCurrencies: TButtonedEdit;
    lstLanguages: TButtonedEdit;
    lstOperators: TButtonedEdit;
    lkpPaymentMethod: TButtonedEdit;
    lkpPaymentDayType: TButtonedEdit;
    spnPaymentDay: TRzSpinEdit;
    spnMale: TRzSpinEdit;
    spnFemale: TRzSpinEdit;
    spnChild: TRzSpinEdit;
    spnInfant: TRzSpinEdit;
    numChildAgeMax: TEdit;
    numInfantAge: TEdit;
    chkChildAllowed: TCheckBox;
    chkInfantAllowed: TCheckBox;
    spnStdNights: TRzSpinEdit;
    spnMinStay: TRzSpinEdit;
    spnMaxStay: TRzSpinEdit;
    spnMinRoom: TRzSpinEdit;
    spnMaxRoom: TRzSpinEdit;
    spnNameMin: TRzSpinEdit;
    spnNameMax: TRzSpinEdit;
    chkNameCorrection: TCheckBox;
    chkAutoNumbering: TCheckBox;
    chkBookingVoucherNum: TCheckBox;
    chkInvoiceToClient: TCheckBox;
    chkSalesOffices: TCheckBox;
    chkPrintInfo: TCheckBox;
    chkPrintInfoMain: TCheckBox;
  strict private
    FLayout: TArray<TDetailLayoutItem>;
    FLayoutMargin: Integer;
    FLayoutWidth: Integer;
    /// Alanlar kodla doldurulurken True: bu sırada değişiklik bildirilmez.
    FLoading: Boolean;
    FModified: Boolean;
    FOnChange: TNotifyEvent;
    /// Kayıttaki JSON.
    FSource: string;
    procedure AddCode(AEdit: TButtonedEdit; const ACode: string);
    procedure EditChanged(Sender: TObject);
    procedure LookupButtonClick(Sender: TObject);
    procedure LookupKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure PrepareButtonedEdit(AEdit: TButtonedEdit);
    procedure PrepareControls;
    procedure RecordLayout;
    procedure RefreshLookup(AEdit: TButtonedEdit);
    procedure ScrollBoxResize(Sender: TObject);
    procedure SetLookupValue(AEdit: TButtonedEdit; AID: Integer);
    function TryFindLookup(AEdit: TButtonedEdit; out ALookup: TEntityLookup): Boolean;
  public
    destructor Destroy; override;
    /// Formu AParent sayfasına gömer (formun sahibi sayfadır). Alanlardan biri değişince AOnChange çağrılır.
    class function CreateEmbedded(AParent: TWinControl; AOnChange: TNotifyEvent): TfrmOperatorDetails; static;
    /// Kaydın Details metnini gösterir (yeni kayıtta '{}' ya da boş). Değişiklik bildirilmez.
    procedure LoadJson(const AJson: string);
    /// Alanlardaki değerlerle güncellenmiş JSON. Geçersiz sayı varsa ya da metin kolona sığmıyorsa False döner;
    /// uyarı AMessage'dadır.
    function TryGetJson(out AJson: string; out AMessage: string): Boolean;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows,
  System.Math,
  System.TypInfo,
  fEntityPicker,
  uAppTheme,
  uClientLog,
  uIconLibrary,
  uLocalizer;

type
  /// Denetim ve "operationals" nesnesindeki anahtarı.
  TDetailField = record
    Control: string;
    Key: string;
  end;

const
  C_FIELDS: array[0..41] of TDetailField = (
    (Control: 'lkpClientCountry'; Key: 'clientCountry'),
    (Control: 'lkpClientLanguage'; Key: 'clientLanguage'),
    (Control: 'lkpCurrency'; Key: 'currency'),
    (Control: 'lkpApiLanguage'; Key: 'apiLanguage'),
    (Control: 'lkpServiceType'; Key: 'serviceType'),
    (Control: 'lkpReservationStatus'; Key: 'reservationStatus'),
    (Control: 'lkpSalesType'; Key: 'salesType'),
    (Control: 'lkpApplicationType'; Key: 'applicationType'),
    (Control: 'lkpContractUsage'; Key: 'contractUsage'),
    (Control: 'lkpTransferPolicy'; Key: 'transferPolicy'),
    (Control: 'lkpTransferHotel'; Key: 'transferHotel'),
    (Control: 'lkpFlightOnly'; Key: 'flightOnly'),
    (Control: 'lkpRoundTrip'; Key: 'roundTrip'),
    (Control: 'lstMarkets'; Key: 'markets'),
    (Control: 'lstCurrencies'; Key: 'currencies'),
    (Control: 'lstLanguages'; Key: 'languages'),
    (Control: 'lstOperators'; Key: 'operators'),
    (Control: 'lkpPaymentMethod'; Key: 'paymentMethod'),
    (Control: 'lkpPaymentDayType'; Key: 'paymentDayType'),
    (Control: 'spnPaymentDay'; Key: 'paymentDay'),
    (Control: 'spnMale'; Key: 'male'),
    (Control: 'spnFemale'; Key: 'female'),
    (Control: 'spnChild'; Key: 'child'),
    (Control: 'spnInfant'; Key: 'infant'),
    (Control: 'numChildAgeMax'; Key: 'childAgeMax'),
    (Control: 'numInfantAge'; Key: 'infantAge'),
    (Control: 'chkChildAllowed'; Key: 'childAllowed'),
    (Control: 'chkInfantAllowed'; Key: 'infantAllowed'),
    (Control: 'spnStdNights'; Key: 'stdNights'),
    (Control: 'spnMinStay'; Key: 'minStay'),
    (Control: 'spnMaxStay'; Key: 'maxStay'),
    (Control: 'spnMinRoom'; Key: 'minRoom'),
    (Control: 'spnMaxRoom'; Key: 'maxRoom'),
    (Control: 'spnNameMin'; Key: 'nameMin'),
    (Control: 'spnNameMax'; Key: 'nameMax'),
    (Control: 'chkNameCorrection'; Key: 'nameCorrection'),
    (Control: 'chkAutoNumbering'; Key: 'autoNumbering'),
    (Control: 'chkBookingVoucherNum'; Key: 'bookingVoucherNum'),
    (Control: 'chkInvoiceToClient'; Key: 'invoiceToClient'),
    (Control: 'chkSalesOffices'; Key: 'salesOffices'),
    (Control: 'chkPrintInfo'; Key: 'printInfo'),
    (Control: 'chkPrintInfoMain'; Key: 'printInfoMain'));

  C_KEY_OPERATIONALS   = 'operationals';
  C_ENTITY_OPERATORS   = 'operators';
  C_LOOKUP_FIELD_PREFIX = 'Details.';    // [system].[ScreenLookups].[Field]: Details.<anahtar>
  C_PREFIX_LENGTH      = 3;
  C_PREFIX_CODES       = 'lst';
  C_LABEL_PREFIX       = 'lblField';
  C_CODE_SEPARATORS: array[0..2] of Char = (',', ';', ' ');
  C_CODE_JOIN          = ', ';
  C_LOOKUP_ICON_NAME   = 'magnifying_glass';
  C_LOOKUP_ICON_SIZE   = 16;
  C_LOOKUP_MAX_LENGTH  = 9;              // düz numara alanında yazılabilecek basamak sayısı
  C_LOOKUP_HINT_FORMAT = '%d - %s';
  C_FORMAT_DECIMAL     = '0.##';
  C_PROP_USE_WHEEL     = 'UseWheelForScrolling';
  // [common].[Operators].[Details] varchar(4000): daha uzun metin sunucuda kesilir ve JSON bozulur.
  C_MAX_JSON_LENGTH    = 4000;

{ JSON yardımcıları }

// Anahtarın sayı değeri; anahtar yoksa ya da değer sayı değilse 0. Metin olarak duran sayı da okunur.
function NumberOf(AObject: TJSONObject; const AKey: string): Double;
var
  LValue: TJSONValue;
begin
  Result := 0;
  LValue := nil;
  if AObject <> nil then
    LValue := AObject.GetValue(AKey);
  if LValue is TJSONBool then
    Result := Ord(TJSONBool(LValue).AsBoolean)
  else if (LValue is TJSONNumber) or (LValue is TJSONString) then
    Result := StrToFloatDef(LValue.Value, 0, TFormatSettings.Invariant);
end;

// Dizideki kodlar, virgülle ayrılmış; anahtar yoksa ya da değer dizi değilse boş.
function CodesOf(AObject: TJSONObject; const AKey: string): string;
var
  LArray: TJSONArray;
  LIndex: Integer;
  LValue: TJSONValue;
begin
  Result := '';
  LValue := nil;
  if AObject <> nil then
    LValue := AObject.GetValue(AKey);
  if LValue is TJSONArray then
  begin
    LArray := TJSONArray(LValue);
    for LIndex := 0 to LArray.Count - 1 do
    begin
      if Result <> '' then
        Result := Result + C_CODE_JOIN;
      Result := Result + LArray.Items[LIndex].Value;
    end;
  end;
end;

// Metindeki kodlar: ayırıcı virgül, noktalı virgül ya da boşluktur; boşlar ve yinelenenler atılır.
function SplitCodes(const AText: string): TArray<string>;
var
  LCode: string;
  LFound: Boolean;
  LOther: string;
begin
  Result := nil;
  for LCode in AText.Split(C_CODE_SEPARATORS, TStringSplitOptions.ExcludeEmpty) do
  begin
    LFound := False;
    for LOther in Result do
      LFound := LFound or SameText(LOther, LCode);
    if not LFound then
      Result := Result + [LCode];
  end;
end;

// Anahtara değer yazar (AValue'nun sahibi AObject olur); anahtar varsa yerine geçer.
procedure ReplaceValue(AObject: TJSONObject; const AKey: string; AValue: TJSONValue);
var
  LPair: TJSONPair;
begin
  LPair := AObject.RemovePair(AKey);
  LPair.Free;
  AObject.AddPair(AKey, AValue);
end;

// Değer aynıysa dokunulmaz; anahtar yoksa eklenir.
procedure SetNumber(AObject: TJSONObject; const AKey: string; AValue: Double);
begin
  if (AObject.GetValue(AKey) <> nil) and SameValue(NumberOf(AObject, AKey), AValue) then
    Exit;
  if Frac(AValue) = 0 then
    ReplaceValue(AObject, AKey, TJSONNumber.Create(Int64(Round(AValue))))
  else
    ReplaceValue(AObject, AKey, TJSONNumber.Create(AValue));
end;

procedure SetCodes(AObject: TJSONObject; const AKey: string; const AText: string);
var
  LArray: TJSONArray;
  LCode: string;
  LCodes: TArray<string>;
begin
  LCodes := SplitCodes(AText);
  if (AObject.GetValue(AKey) <> nil) and (CodesOf(AObject, AKey) = string.Join(C_CODE_JOIN, LCodes)) then
    Exit;
  LArray := TJSONArray.Create;
  for LCode in LCodes do
    LArray.Add(LCode);
  ReplaceValue(AObject, AKey, LArray);
end;

// Metni JSON nesnesi olarak okur; nesne değilse (boş kolon) boş nesne döner. Dönen nesneyi çağıran serbest bırakır.
function ParseObject(const AJson: string): TJSONObject;
var
  LValue: TJSONValue;
begin
  LValue := TJSONObject.ParseJSONValue(AJson);
  if LValue is TJSONObject then
    Result := TJSONObject(LValue)
  else
  begin
    LValue.Free;
    Result := TJSONObject.Create;
  end;
end;

// Ondalık ayırıcı olarak virgül de nokta da kabul edilir; boş metin 0 sayılır.
function TryParseDecimal(const AText: string; out AValue: Double): Boolean;
var
  LText: string;
begin
  AValue := 0;
  LText  := StringReplace(Trim(AText), ',', '.', [rfReplaceAll]);
  Result := (LText = '') or TryStrToFloat(LText, AValue, TFormatSettings.Invariant);
end;

function IsCodeList(AEdit: TButtonedEdit): Boolean;
begin
  Result := Copy(AEdit.Name, 1, C_PREFIX_LENGTH) = C_PREFIX_CODES;
end;

{ TfrmOperatorDetails }

class function TfrmOperatorDetails.CreateEmbedded(AParent: TWinControl;
  AOnChange: TNotifyEvent): TfrmOperatorDetails;
begin
  Result := TfrmOperatorDetails.Create(AParent);
  try
    Result.BorderStyle := bsNone;
    Result.Parent      := AParent;
    TAppTheme.ApplyTo(Result);
    TLocalizer.Apply(Result);
    Result.PrepareControls;
    Result.RecordLayout;
    Result.FOnChange           := AOnChange;
    Result.sbxDetails.OnResize := Result.ScrollBoxResize;
    Result.Align               := alClient;
    Result.Visible             := True;
    Result.ScrollBoxResize(nil);
  except
    Result.Free;
    raise;
  end;
end;

// Kapanış: denetimler yok edilirken olay tetiklenmesin.
destructor TfrmOperatorDetails.Destroy;
begin
  if sbxDetails <> nil then
    sbxDetails.OnResize := nil;
  inherited;
end;

procedure TfrmOperatorDetails.PrepareControls;
var
  LComponent: TComponent;
  LField: TDetailField;
begin
  for LField in C_FIELDS do
  begin
    LComponent := FindComponent(LField.Control);
    if LComponent is TRzSpinEdit then
    begin
      TRzSpinEdit(LComponent).CheckRange   := True;
      TRzSpinEdit(LComponent).AllowKeyEdit := True;
      TRzSpinEdit(LComponent).OnChange     := EditChanged;
    end
    else if LComponent is TCheckBox then
      TCheckBox(LComponent).OnClick := EditChanged
    else if LComponent is TButtonedEdit then
      PrepareButtonedEdit(TButtonedEdit(LComponent))
    else if LComponent is TEdit then
      TEdit(LComponent).OnChange := EditChanged;
  end;
  // Fare tekerleğiyle kaydırma: özellik bu VCL sürümünde yoksa atlanır.
  if IsPublishedProp(sbxDetails, C_PROP_USE_WHEEL) then
    SetOrdProp(sbxDetails, C_PROP_USE_WHEEL, Ord(True));
end;

// Sağdaki düğme, çift tıklama ya da F4 arama ve seçme formunu açar.
procedure TfrmOperatorDetails.PrepareButtonedEdit(AEdit: TButtonedEdit);
begin
  try
    AEdit.Images := TIconLibrary.ImageList(C_LOOKUP_ICON_SIZE);
    AEdit.RightButton.ImageIndex := TIconLibrary.IndexOf(C_LOOKUP_ICON_NAME);
  except
    // İkon paketi yüklenemezse düğmeler çizilmez; çift tıklama ve F4 yine çalışır.
    on E: Exception do
      TClientLog.Error('Lookup icons could not be loaded: ' + E.Message);
  end;
  AEdit.LeftButton.Visible := False;
  AEdit.OnRightButtonClick := LookupButtonClick;
  AEdit.OnLeftButtonClick  := LookupButtonClick;
  if not IsCodeList(AEdit) then
    AEdit.OnDblClick := LookupButtonClick;
  AEdit.OnKeyDown := LookupKeyDown;
  AEdit.OnChange  := EditChanged;
end;

// Tasarımdaki yatay yerler; genişlik oranı bunlardan hesaplanır.
procedure TfrmOperatorDetails.RecordLayout;
var
  LControl: TControl;
  LIndex: Integer;
  LItem: TDetailLayoutItem;
begin
  FLayout       := nil;
  FLayoutMargin := sbxDetails.Controls[0].Left;
  FLayoutWidth  := 0;
  for LIndex := 0 to sbxDetails.ControlCount - 1 do
  begin
    LControl      := sbxDetails.Controls[LIndex];
    LItem.Control := LControl;
    LItem.Left    := LControl.Left;
    LItem.Width   := LControl.Width;
    FLayout       := FLayout + [LItem];
    FLayoutMargin := Min(FLayoutMargin, LControl.Left);
    FLayoutWidth  := Max(FLayoutWidth, LControl.Left + LControl.Width);
  end;
  FLayoutWidth := FLayoutWidth - FLayoutMargin;
end;

// Alanlar sayfanın genişliğine orantılı yerleşir (TfrmBaseEdit.ApplyLayout ile aynı kural). Kaydırma çubuğunun
// yeri her zaman ayrılır: çubuk belirip kaybolunca alanlar oynamaz.
procedure TfrmOperatorDetails.ScrollBoxResize(Sender: TObject);
var
  LFactor: Double;
  LItem: TDetailLayoutItem;
begin
  if FLayoutWidth <= 0 then
    Exit;
  LFactor := Max(1.0, (sbxDetails.Width - GetSystemMetrics(SM_CXVSCROLL) - 2 * FLayoutMargin) / FLayoutWidth);
  for LItem in FLayout do
    LItem.Control.SetBounds(FLayoutMargin + Round((LItem.Left - FLayoutMargin) * LFactor), LItem.Control.Top,
      Round(LItem.Width * LFactor), LItem.Control.Height);
end;

// Kullanıcı bir alanı değiştirdi. Seçim listesi bulunamayan numara alanında yazılan numara Tag değerine alınır.
procedure TfrmOperatorDetails.EditChanged(Sender: TObject);
begin
  if FLoading then
    Exit;
  if (Sender is TButtonedEdit) and not IsCodeList(TButtonedEdit(Sender)) then
    TButtonedEdit(Sender).Tag := StrToIntDef(Trim(TButtonedEdit(Sender).Text), 0);
  FModified := True;
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

function TfrmOperatorDetails.TryFindLookup(AEdit: TButtonedEdit; out ALookup: TEntityLookup): Boolean;
var
  LField: TDetailField;
  LKey: string;
begin
  LKey := '';
  for LField in C_FIELDS do
  begin
    if LField.Control = AEdit.Name then
      LKey := LField.Key;
  end;
  Result := TEntityLookups.TryFind(C_ENTITY_OPERATORS, C_LOOKUP_FIELD_PREFIX + LKey, 0, ALookup);
end;

// Numara alanını Tag değerine göre yeniden yazar (TfrmEntityEdit.RefreshLookups ile aynı kural): seçim listesi
// tanımlıysa kutu salt okunurdur ve kaydın adını gösterir; kayıt listede yoksa numarası görünür. Kod listesinde
// metne dokunulmaz.
procedure TfrmOperatorDetails.RefreshLookup(AEdit: TButtonedEdit);
var
  LHasLookup: Boolean;
  LIconID: Integer;
  LLookup: TEntityLookup;
  LRow: TEntityLookupRow;
  LText: string;
begin
  LHasLookup := TryFindLookup(AEdit, LLookup);
  AEdit.RightButton.Visible := LHasLookup;
  if IsCodeList(AEdit) then
    Exit;
  LIconID := 0;
  LText   := '';
  if AEdit.Tag > 0 then
    LText := IntToStr(AEdit.Tag);
  if LHasLookup and (AEdit.Tag > 0) and TEntityLookups.TryRow(LLookup, Integer(AEdit.Tag), LRow) then
  begin
    LIconID := LRow.IconID;
    if LRow.Name <> '' then
      LText := LRow.Name;
  end;
  AEdit.NumbersOnly := not LHasLookup;
  AEdit.ReadOnly    := LHasLookup;
  if LHasLookup then
    AEdit.MaxLength := 0
  else
    AEdit.MaxLength := C_LOOKUP_MAX_LENGTH;
  AEdit.LeftButton.ImageIndex := LIconID;
  AEdit.LeftButton.Visible    := LIconID > 0;
  if AEdit.Text <> LText then
    AEdit.Text := LText;
  // Numara kutuda görünmediği için ipucunda gösterilir.
  AEdit.Hint     := Format(C_LOOKUP_HINT_FORMAT, [Integer(AEdit.Tag), LText]);
  AEdit.ShowHint := LHasLookup and (AEdit.Tag > 0);
end;

// Seçme formundan ya da Delete ile gelen numara. Numara değişmese de liste yeni okunmuş olabilir: ad yeniden yazılır.
procedure TfrmOperatorDetails.SetLookupValue(AEdit: TButtonedEdit; AID: Integer);
var
  LChanged: Boolean;
begin
  LChanged := AEdit.Tag <> AID;
  FLoading := True;
  try
    AEdit.Tag := AID;
    RefreshLookup(AEdit);
  finally
    FLoading := False;
  end;
  if LChanged then
  begin
    FModified := True;
    if Assigned(FOnChange) then
      FOnChange(Self);
  end;
end;

procedure TfrmOperatorDetails.AddCode(AEdit: TButtonedEdit; const ACode: string);
begin
  if ACode <> '' then
    AEdit.Text := string.Join(C_CODE_JOIN, SplitCodes(AEdit.Text + C_CODE_JOIN + ACode));
end;

// Numara alanında seçilen kayıt alanın değeri olur; kod listesinde kaydın kodu listeye eklenir (çıkarmak için kod
// kutudan silinir).
procedure TfrmOperatorDetails.LookupButtonClick(Sender: TObject);
var
  LCaption: TComponent;
  LEdit: TButtonedEdit;
  LID: Integer;
  LLookup: TEntityLookup;
  LPicked: Boolean;
  LRow: TEntityLookupRow;
  LTitle: string;
begin
  if not (Sender is TButtonedEdit) or not TryFindLookup(TButtonedEdit(Sender), LLookup) then
    Exit;
  LEdit    := TButtonedEdit(Sender);
  LTitle   := '';
  LCaption := FindComponent(C_LABEL_PREFIX + Copy(LEdit.Name, C_PREFIX_LENGTH + 1, MaxInt));
  if LCaption is TLabel then
    LTitle := TLabel(LCaption).Caption;
  LID := 0;
  if not IsCodeList(LEdit) then
    LID := Integer(LEdit.Tag);
  LPicked := TfrmEntityPicker.Execute(LLookup, LTitle, LID);
  if not IsCodeList(LEdit) then
  begin
    if not LPicked then
      LID := Integer(LEdit.Tag);
    SetLookupValue(LEdit, LID);
  end
  else if LPicked and TEntityLookups.TryRow(LLookup, LID, LRow) then
    AddCode(LEdit, LRow.Code);
end;

// F4 arama formunu açar; Delete, salt okunur numara alanında seçimi kaldırır.
procedure TfrmOperatorDetails.LookupKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if not (Sender is TButtonedEdit) or (Shift <> []) then
    Exit;
  if Key = VK_F4 then
  begin
    Key := 0;
    LookupButtonClick(Sender);
  end
  else if (Key = VK_DELETE) and TButtonedEdit(Sender).ReadOnly then
  begin
    Key := 0;
    SetLookupValue(TButtonedEdit(Sender), 0);
  end;
end;

procedure TfrmOperatorDetails.LoadJson(const AJson: string);
var
  LComponent: TComponent;
  LField: TDetailField;
  LRoot: TJSONObject;
  LValues: TJSONObject;
begin
  FSource   := AJson;
  FModified := False;
  FLoading  := True;
  try
    LRoot := ParseObject(AJson);
    try
      LValues := nil;
      if LRoot.GetValue(C_KEY_OPERATIONALS) is TJSONObject then
        LValues := TJSONObject(LRoot.GetValue(C_KEY_OPERATIONALS));
      for LField in C_FIELDS do
      begin
        LComponent := FindComponent(LField.Control);
        if LComponent is TRzSpinEdit then
          TRzSpinEdit(LComponent).Value := NumberOf(LValues, LField.Key)
        else if LComponent is TCheckBox then
          TCheckBox(LComponent).Checked := NumberOf(LValues, LField.Key) <> 0
        else if LComponent is TButtonedEdit then
        begin
          if IsCodeList(TButtonedEdit(LComponent)) then
            TButtonedEdit(LComponent).Text := CodesOf(LValues, LField.Key)
          else
            TButtonedEdit(LComponent).Tag := Round(NumberOf(LValues, LField.Key));
          RefreshLookup(TButtonedEdit(LComponent));
        end
        else if LComponent is TEdit then
          TEdit(LComponent).Text := FormatFloat(C_FORMAT_DECIMAL, NumberOf(LValues, LField.Key),
            TFormatSettings.Invariant);
      end;
    finally
      LRoot.Free;
    end;
  finally
    FLoading := False;
  end;
end;

function TfrmOperatorDetails.TryGetJson(out AJson: string; out AMessage: string): Boolean;
var
  LComponent: TComponent;
  LField: TDetailField;
  LNumber: Double;
  LRoot: TJSONObject;
  LValues: TJSONObject;
begin
  AJson    := FSource;
  AMessage := '';
  Result   := True;
  if not FModified then
    Exit;
  LRoot := ParseObject(FSource);
  try
    if not (LRoot.GetValue(C_KEY_OPERATIONALS) is TJSONObject) then
      ReplaceValue(LRoot, C_KEY_OPERATIONALS, TJSONObject.Create);
    LValues := TJSONObject(LRoot.GetValue(C_KEY_OPERATIONALS));
    for LField in C_FIELDS do
    begin
      LComponent := FindComponent(LField.Control);
      if LComponent is TRzSpinEdit then
        SetNumber(LValues, LField.Key, TRzSpinEdit(LComponent).Value)
      else if LComponent is TCheckBox then
      begin
        // İşaretin anlamı değişmediyse kayıttaki değere dokunulmaz.
        if (LValues.GetValue(LField.Key) = nil) or
          (TCheckBox(LComponent).Checked <> (NumberOf(LValues, LField.Key) <> 0)) then
          SetNumber(LValues, LField.Key, Ord(TCheckBox(LComponent).Checked));
      end
      else if LComponent is TButtonedEdit then
      begin
        if IsCodeList(TButtonedEdit(LComponent)) then
          SetCodes(LValues, LField.Key, TButtonedEdit(LComponent).Text)
        else
          SetNumber(LValues, LField.Key, Integer(TButtonedEdit(LComponent).Tag));
      end
      else if LComponent is TEdit then
      begin
        if TryParseDecimal(TEdit(LComponent).Text, LNumber) then
          SetNumber(LValues, LField.Key, LNumber)
        else if AMessage = '' then
          AMessage := Format(TLocalizer.Text('EntityEdit.InvalidNumber', '"%s" is not a valid number.'),
            [TEdit(LComponent).Text]);
      end;
    end;
    AJson := LRoot.ToJSON;
  finally
    LRoot.Free;
  end;
  if (AMessage = '') and (Length(AJson) > C_MAX_JSON_LENGTH) then
    AMessage := TLocalizer.Text('OperatorDetails.TooLong',
      'The operational details are too long (4000 characters at most). Please shorten the code lists.');
  Result := AMessage = '';
end;

end.
