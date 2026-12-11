unit fExcursionEdit;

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
  Vcl.ComCtrls,
  Vcl.Mask,
  RzEdit,
  RzSpnEdt,
  fBaseEdit,
  fEntityEdit,
  Vcl.CheckLst,
  uEntityLookups;

type
  /// [common].[Excursions] giriş formu: tur / ürün kartı.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmExcursionEdit = class(TfrmEntityEdit)
    pgcMain: TPageControl;
    tabGeneral: TTabSheet;
    tabDetails: TTabSheet;
    tabScope: TTabSheet;
    tabNotes: TTabSheet;
    lblFieldNameEN: TLabel;
    lblFieldNameTR: TLabel;
    lblFieldHintEN: TLabel;
    lblFieldHintTR: TLabel;
    lblFieldNameUser: TLabel;
    lblFieldHintUser: TLabel;
    lblFieldExcursionCode: TLabel;
    lblFieldCategoryID: TLabel;
    lblFieldClassID: TLabel;
    lblFieldGroupID: TLabel;
    lblFieldRegionFromID: TLabel;
    lblFieldRegionToID: TLabel;
    lblFieldRegionID: TLabel;
    lblFieldBranchID: TLabel;
    lblFieldInvoicingID: TLabel;
    lblFieldPaymentID: TLabel;
    lblFieldReferenceID: TLabel;
    lblFieldOrder: TLabel;
    lblFieldGiataCode: TLabel;
    lblFieldAlterCode: TLabel;
    lblFieldGroupCode: TLabel;
    lblFieldIconID: TLabel;
    lblFieldRateMin: TLabel;
    lblFieldRateMax: TLabel;
    lblFieldStayMin: TLabel;
    lblFieldStayMax: TLabel;
    lblFieldTotalRooms: TLabel;
    lblFieldTotalDays: TLabel;
    lblFieldTotalHours: TLabel;
    lblFieldTotalKilometer: TLabel;
    lblFieldDateFrom: TLabel;
    lblFieldDateTo: TLabel;
    lblFieldDateResigned: TLabel;
    lblFieldTruvaID: TLabel;
    lblFieldCategory: TLabel;
    lblFieldLevel: TLabel;
    lblFieldRegions: TLabel;
    lblFieldOperators: TLabel;
    lblFieldDetailsText: TLabel;
    lblFieldDetailsOther: TLabel;
    lblFieldGeneral: TLabel;
    lblFieldOperation: TLabel;
    lblFieldAccounting: TLabel;
    lblFieldHotel: TLabel;
    lblFieldInternal: TLabel;
    lblFieldOther: TLabel;
    edtCommons: TEdit;
    edtNameEN: TEdit;
    edtNameTR: TEdit;
    edtHintEN: TEdit;
    edtHintTR: TEdit;
    edtNameUser: TEdit;
    edtHintUser: TEdit;
    edtExcursionCode: TEdit;
    lkpCategoryID: TButtonedEdit;
    lkpClassID: TButtonedEdit;
    lkpGroupID: TButtonedEdit;
    lkpRegionFromID: TButtonedEdit;
    lkpRegionToID: TButtonedEdit;
    lkpRegionID: TButtonedEdit;
    lkpBranchID: TButtonedEdit;
    lkpInvoicingID: TButtonedEdit;
    lkpPaymentID: TButtonedEdit;
    lkpReferenceID: TButtonedEdit;
    spnOrder: TRzSpinEdit;
    edtGiataCode: TEdit;
    edtAlterCode: TEdit;
    edtGroupCode: TEdit;
    lkpIconID: TButtonedEdit;
    numRateMin: TEdit;
    numRateMax: TEdit;
    spnStayMin: TRzSpinEdit;
    spnStayMax: TRzSpinEdit;
    spnTotalRooms: TRzSpinEdit;
    spnTotalDays: TRzSpinEdit;
    spnTotalHours: TRzSpinEdit;
    spnTotalKilometer: TRzSpinEdit;
    dtpDateFrom: TDateTimePicker;
    dtpDateTo: TDateTimePicker;
    dtpDateResigned: TDateTimePicker;
    spnTruvaID: TRzSpinEdit;
    spnCategory: TRzSpinEdit;
    spnLevel: TRzSpinEdit;
    edtDetails: TEdit;
    clbRegions: TCheckListBox;
    clbOperators: TCheckListBox;
    memDetailsText: TMemo;
    memDetailsOther: TMemo;
    memGeneral: TMemo;
    memOperation: TMemo;
    memAccounting: TMemo;
    memHotel: TMemo;
    memInternal: TMemo;
    memOther: TMemo;
    chkStatus: TCheckBox;
    chkIsDefault: TCheckBox;
    chkIsSpecial: TCheckBox;
    chkIsCommon: TCheckBox;
    chkIsOperational: TCheckBox;
    cbxDay1: TCheckBox;
    cbxDay2: TCheckBox;
    cbxDay3: TCheckBox;
    cbxDay4: TCheckBox;
    cbxDay5: TCheckBox;
    cbxDay6: TCheckBox;
    cbxDay7: TCheckBox;
  protected
    function EntityName: string; override;
    procedure FetchData; override;
    procedure LoadData; override;
    function ValidateData(out AMessage: string): Boolean; override;
    procedure CollectData; override;
    procedure ApplyNewDefaults; override;
    function RecordType: Integer; override;
    procedure LookupSelected(const AField: string; const ARow: TEntityLookupRow); override;
  end;

implementation

{$R *.dfm}

uses
  System.Generics.Collections,
  System.JSON,
  uAppContext,
  uClientLog;

const
  C_ENTITY_NAME = 'excursions';  // sunucudaki ad (entities uçları)
  C_FIELD_CATEGORY_ID = 'CategoryID';
  C_FIELD_REGION_FROM = 'RegionFromID';
  // Ürün tipleri (ProductTypes seti)
  C_PRODUCT_TOURS          = 10402;
  C_PRODUCT_VISITING_PLACE = 10404;
  // Notes sayfası: [Commons] kolonundaki JSON. Yapı (eski sistemle aynı): bölüm başına bir not metni
  // (General, Operation, Accounting, Hotel, Internal, Other) ve WeekDays = turun yapıldığı günler, yedi
  // karakter ('1' = var, '0' = yok; ilk karakter Pazartesi). Diğer anahtarlar korunur.
  C_NOTE_KEYS: array[0..5] of string = ('General', 'Operation', 'Accounting', 'Hotel', 'Internal', 'Other');
  C_NOTE_MEMOS: array[0..5] of string = ('memGeneral', 'memOperation', 'memAccounting', 'memHotel',
    'memInternal', 'memOther');
  C_KEY_WEEK_DAYS  = 'WeekDays';
  C_DAY_COUNT      = 7;
  C_DAY_CONTROL    = 'cbxDay%d';
  C_DAY_ON         = '1';
  C_DAY_OFF        = '0';
  // [Commons] nvarchar(4000): daha uzun metin sunucuda kesilir ve JSON bozulur.
  C_MAX_COMMONS    = 4000;
  C_TEXT_NOTES_TOO_LONG = 'The notes are too long. Please shorten the texts.';
  // Regions / Operators sayfası: [Details] kolonundaki JSON. Yapı (eski sistemle aynı): Regions = turun
  // satıldığı bölgelerin KODLARI (Geographics 1114), Operators = operatörlerin KODLARI ([common].[Operators]),
  // Details ve Other = serbest metin. Diğer anahtarlar korunur.
  C_DETAIL_REGIONS     = 'Regions';
  C_DETAIL_OPERATORS   = 'Operators';
  C_DETAIL_TEXT        = 'Details';
  C_DETAIL_OTHER       = 'Other';
  C_CODE_SEPARATOR     = ' - ';   // listede satır: "KOD - Ad"
  C_ENTITY_GEOGRAPHICS = 'geographics';
  C_TYPE_REGIONS       = 1114;
  C_ENTITY_OPERATORS   = 'operators';
  // [Details] varchar(4000)
  C_MAX_DETAILS        = 4000;
  C_TEXT_DETAILS_TOO_LONG = 'The region and operator selections are too long to save.';
  C_LOG_CODE_LISTS     = 'Region / operator lists could not be loaded: ';
  C_EMPTY_JSON         = '{}';   // kolonun tablodaki varsayılanı (yeni kayıtta, sayfası görünmeyen tiplerde)

function TfrmExcursionEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

// Commons JSON'ındaki notları ve tur günlerini Notes sayfasındaki alanlara yazar (boş / geçersiz metinde hepsi boş).
procedure NotesToControls(AForm: TForm; const AJson: string);
var
  LDays: string;
  LIndex: Integer;
  LRoot: TJSONValue;
  LText: string;
  LValue: TJSONValue;
begin
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    for LIndex := Low(C_NOTE_KEYS) to High(C_NOTE_KEYS) do
    begin
      LText := '';
      if LRoot is TJSONObject then
      begin
        LValue := TJSONObject(LRoot).GetValue(C_NOTE_KEYS[LIndex]);
        if LValue is TJSONString then
          LText := AdjustLineBreaks(LValue.Value);
      end;
      (AForm.FindComponent(C_NOTE_MEMOS[LIndex]) as TMemo).Text := LText;
    end;
    LDays := '';
    if (LRoot is TJSONObject) and (TJSONObject(LRoot).GetValue(C_KEY_WEEK_DAYS) is TJSONString) then
      LDays := TJSONObject(LRoot).GetValue(C_KEY_WEEK_DAYS).Value;
    for LIndex := 1 to C_DAY_COUNT do
      (AForm.FindComponent(Format(C_DAY_CONTROL, [LIndex])) as TCheckBox).Checked :=
        (LIndex <= Length(LDays)) and (LDays[LIndex] = C_DAY_ON);
  finally
    LRoot.Free;
  end;
end;

// Notes sayfasındaki değerlerle güncellenmiş Commons JSON'ı. AJson içindeki diğer anahtarlar korunur.
function ControlsToNotes(AForm: TForm; const AJson: string): string;
var
  LDays: string;
  LIndex: Integer;
  LObject: TJSONObject;
  LPair: TJSONPair;
  LRoot: TJSONValue;
begin
  LRoot := TJSONObject.ParseJSONValue(AJson);
  if LRoot is TJSONObject then
    LObject := TJSONObject(LRoot)
  else
  begin
    LRoot.Free;
    LObject := TJSONObject.Create;
  end;
  try
    for LIndex := Low(C_NOTE_KEYS) to High(C_NOTE_KEYS) do
    begin
      LPair := LObject.RemovePair(C_NOTE_KEYS[LIndex]);
      LPair.Free;
      LObject.AddPair(C_NOTE_KEYS[LIndex], Trim((AForm.FindComponent(C_NOTE_MEMOS[LIndex]) as TMemo).Text));
    end;
    LDays := '';
    for LIndex := 1 to C_DAY_COUNT do
    begin
      if (AForm.FindComponent(Format(C_DAY_CONTROL, [LIndex])) as TCheckBox).Checked then
        LDays := LDays + C_DAY_ON
      else
        LDays := LDays + C_DAY_OFF;
    end;
    LPair := LObject.RemovePair(C_KEY_WEEK_DAYS);
    LPair.Free;
    LObject.AddPair(C_KEY_WEEK_DAYS, LDays);
    Result := LObject.ToJSON;
  finally
    LObject.Free;
  end;
end;
// Kod listelerinin kaynağı: tablonun bütün kayıtları (TEntityLookups önbelleği).
function CodeLookup(const AEntity: string; AType: Integer): TEntityLookup;
begin
  Result              := Default(TEntityLookup);
  Result.TargetEntity := AEntity;
  Result.TargetType   := AType;
end;

// Listeyi "KOD - Ad" satırlarıyla doldurur (bir kez; liste önbellekte değilse boş kalır). Kodu olmayan ve pasif
// kayıtlar alınmaz.
procedure FillCodeList(AList: TCheckListBox; const ALookup: TEntityLookup);
var
  LRow: TEntityLookupRow;
  LRows: TArray<TEntityLookupRow>;
begin
  if (AList.Items.Count > 0) or not TEntityLookups.TryRows(ALookup, LRows) then
    Exit;
  AList.Sorted := True;
  AList.Items.BeginUpdate;
  try
    for LRow in LRows do
    begin
      // Pasif kayıtlar (Status <> 1) seçim listesine alınmaz.
      if (LRow.Code <> '') and not LRow.Passive then
        AList.Items.Add(LRow.Code + C_CODE_SEPARATOR + LRow.Name);
    end;
  finally
    AList.Items.EndUpdate;
  end;
end;

// Liste satırının kodu ("KOD - Ad" -> "KOD").
function ItemCode(const AText: string): string;
var
  LPos: Integer;
begin
  LPos := Pos(C_CODE_SEPARATOR, AText);
  if LPos > 0 then
    Result := Copy(AText, 1, LPos - 1)
  else
    Result := AText;
end;

// JSON dizisindeki kodları listede işaretler. Listede olmayan kod (silinmiş kayıt ya da liste okunamadı)
// yalnızca koduyla satır olarak eklenir: kayıtta kaybolmasın.
procedure CheckCodes(AList: TCheckListBox; AArray: TJSONValue);
var
  LCode: string;
  LFound: Boolean;
  LIndex: Integer;
  LItem: Integer;
begin
  for LItem := 0 to AList.Items.Count - 1 do
    AList.Checked[LItem] := False;
  if AArray is TJSONArray then
  begin
    for LIndex := 0 to TJSONArray(AArray).Count - 1 do
    begin
      LCode  := TJSONArray(AArray).Items[LIndex].Value;
      LFound := False;
      for LItem := 0 to AList.Items.Count - 1 do
      begin
        if ItemCode(AList.Items[LItem]) = LCode then
        begin
          AList.Checked[LItem] := True;
          LFound := True;
        end;
      end;
      if not LFound and (LCode <> '') then
        AList.Checked[AList.Items.Add(LCode)] := True;
    end;
  end;
end;

// Listede işaretli satırların kodları (JSON dizisi; çağıran sahiplenir).
function CheckedCodes(AList: TCheckListBox): TJSONArray;
var
  LItem: Integer;
begin
  Result := TJSONArray.Create;
  for LItem := 0 to AList.Items.Count - 1 do
  begin
    if AList.Checked[LItem] then
      Result.Add(ItemCode(AList.Items[LItem]));
  end;
end;

// Details JSON'ını Regions / Operators sayfasındaki alanlara yazar (boş / geçersiz metinde hepsi boş).
procedure DetailsToControls(AForm: TfrmExcursionEdit; const AJson: string);
var
  LRoot: TJSONValue;
  LValue: TJSONValue;
begin
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    AForm.memDetailsText.Text  := '';
    AForm.memDetailsOther.Text := '';
    if LRoot is TJSONObject then
    begin
      LValue := TJSONObject(LRoot).GetValue(C_DETAIL_TEXT);
      if LValue is TJSONString then
        AForm.memDetailsText.Text := AdjustLineBreaks(LValue.Value);
      LValue := TJSONObject(LRoot).GetValue(C_DETAIL_OTHER);
      if LValue is TJSONString then
        AForm.memDetailsOther.Text := AdjustLineBreaks(LValue.Value);
      CheckCodes(AForm.clbRegions, TJSONObject(LRoot).GetValue(C_DETAIL_REGIONS));
      CheckCodes(AForm.clbOperators, TJSONObject(LRoot).GetValue(C_DETAIL_OPERATORS));
    end
    else
    begin
      CheckCodes(AForm.clbRegions, nil);
      CheckCodes(AForm.clbOperators, nil);
    end;
  finally
    LRoot.Free;
  end;
end;

// Sayfadaki değerlerle güncellenmiş Details JSON'ı. AJson içindeki diğer anahtarlar korunur.
function ControlsToDetails(AForm: TfrmExcursionEdit; const AJson: string): string;
var
  LObject: TJSONObject;
  LPair: TJSONPair;
  LRoot: TJSONValue;
begin
  LRoot := TJSONObject.ParseJSONValue(AJson);
  if LRoot is TJSONObject then
    LObject := TJSONObject(LRoot)
  else
  begin
    LRoot.Free;
    LObject := TJSONObject.Create;
  end;
  try
    LPair := LObject.RemovePair(C_DETAIL_TEXT);
    LPair.Free;
    LObject.AddPair(C_DETAIL_TEXT, Trim(AForm.memDetailsText.Text));
    LPair := LObject.RemovePair(C_DETAIL_OTHER);
    LPair.Free;
    LObject.AddPair(C_DETAIL_OTHER, Trim(AForm.memDetailsOther.Text));
    LPair := LObject.RemovePair(C_DETAIL_REGIONS);
    LPair.Free;
    LObject.AddPair(C_DETAIL_REGIONS, CheckedCodes(AForm.clbRegions));
    LPair := LObject.RemovePair(C_DETAIL_OPERATORS);
    LPair.Free;
    LObject.AddPair(C_DETAIL_OPERATORS, CheckedCodes(AForm.clbOperators));
    Result := LObject.ToJSON;
  finally
    LObject.Free;
  end;
end;

// Ürün tipine göre alanları açar / kapatır (kullanıcı kararları 02.12.2026). Yeni bir kural için buraya satır
// eklenir; alanın bağlandığı liste TEntityLookups.Register içindedir.
//   - Ürün tipi: menüdeki alt tanımdan açılan formda sabittir (kilitli).
//   - Invoicing company: Tours dışındaki tiplerde açık (tur şirketleri seçilir).
//   - Class ve Group: yalnızca Visiting Place'te açık (PlaceCategory, PlaceType).
//   - Branch office, Giata / Alter / Group code, Total days ve Total kilometer: yalnızca Tours'ta açık.
//   - Payment type ve Reference: şimdilik bütün tiplerde kapalı (boş kalır).
//   - Total rooms, Min rate, Max rate: bütün tiplerde kapalı.
//   - Region to ve Region: bütün tiplerde kapalı; değerleri Region from'dan aktarılır (LookupSelected).
//   - Date from, Date to, Min stay ve Max stay: bütün tiplerde açık; Date resigned bütün tiplerde kapalı.
//   - Notes sayfası (Commons: notlar ve tur günleri) ve Regions / Operators sayfası (Details): yalnızca
//     Tours'ta görünür.
procedure ApplyProductRules(AForm: TfrmExcursionEdit; AFixedType: Integer);
var
  LTours: Boolean;
  LType: Integer;
begin
  LType  := Integer(AForm.lkpCategoryID.Tag);
  LTours := LType = C_PRODUCT_TOURS;
  AForm.lkpCategoryID.Enabled  := AFixedType <= 0;
  AForm.lkpInvoicingID.Enabled := not LTours;
  AForm.lkpBranchID.Enabled      := LTours;
  AForm.edtGiataCode.Enabled     := LTours;
  AForm.edtAlterCode.Enabled     := LTours;
  AForm.edtGroupCode.Enabled     := LTours;
  AForm.spnTotalDays.Enabled     := LTours;
  AForm.spnTotalKilometer.Enabled := LTours;
  AForm.lkpClassID.Enabled     := LType = C_PRODUCT_VISITING_PLACE;
  AForm.lkpGroupID.Enabled     := LType = C_PRODUCT_VISITING_PLACE;
  AForm.lkpPaymentID.Enabled   := False;
  AForm.lkpReferenceID.Enabled := False;
  AForm.spnTotalRooms.Enabled  := False;
  AForm.numRateMin.Enabled     := False;
  AForm.numRateMax.Enabled     := False;
  AForm.lkpRegionToID.Enabled  := False;
  AForm.lkpRegionID.Enabled    := False;
  AForm.dtpDateResigned.Enabled := False;
  AForm.tabNotes.TabVisible    := LTours;
  AForm.tabScope.TabVisible    := LTours;
end;

// Kayıtla birlikte (arka planda) bölge ve operatör listeleri de okunur (önbellekteyse sunucuya gidilmez).
procedure TfrmExcursionEdit.FetchData;
begin
  inherited;
  try
    TEntityLookups.Ensure(TAppContext.Client, CodeLookup(C_ENTITY_GEOGRAPHICS, C_TYPE_REGIONS));
    TEntityLookups.Ensure(TAppContext.Client, CodeLookup(C_ENTITY_OPERATORS, 0));
  except
    on E: Exception do
      TClientLog.Error(C_LOG_CODE_LISTS + E.Message);
  end;
end;

// Notes sayfası kayıttaki Commons JSON'ıyla, Regions / Operators sayfası Details JSON'ıyla (gizli edtCommons ve
// edtDetails kutuları) doldurulur.
procedure TfrmExcursionEdit.LoadData;
begin
  inherited;
  NotesToControls(Self, edtCommons.Text);
  FillCodeList(clbRegions, CodeLookup(C_ENTITY_GEOGRAPHICS, C_TYPE_REGIONS));
  FillCodeList(clbOperators, CodeLookup(C_ENTITY_OPERATORS, 0));
  DetailsToControls(Self, edtDetails.Text);
  // İşaret değişikliği formu değişmiş sayar (OnClickCheck taban formun otomatik bağladığı olaylardan değildir).
  clbRegions.OnClickCheck   := ControlChanged;
  clbOperators.OnClickCheck := ControlChanged;
  ApplyProductRules(Self, inherited RecordType);
end;

// Notlar kolona sığmıyorsa kayıt yapılmaz.
function TfrmExcursionEdit.ValidateData(out AMessage: string): Boolean;
begin
  Result := inherited ValidateData(AMessage);
  if Result and (Length(ControlsToNotes(Self, edtCommons.Text)) > C_MAX_COMMONS) then
  begin
    AMessage := C_TEXT_NOTES_TOO_LONG;
    Result   := False;
  end;
  if Result and tabScope.TabVisible and (Length(ControlsToDetails(Self, edtDetails.Text)) > C_MAX_DETAILS) then
  begin
    AMessage := C_TEXT_DETAILS_TOO_LONG;
    Result   := False;
  end;
end;

// Kaydetmeden önce Notes sayfasındaki değerler JSON olarak gizli kutuya yazılır; kayıtla birlikte gider.
procedure TfrmExcursionEdit.CollectData;
begin
  edtCommons.Text := ControlsToNotes(Self, edtCommons.Text);
  // Details JSON'ı yalnızca sayfası görünen tipte (Tours) yeniden yazılır; diğer tiplerde olduğu gibi kalır.
  if tabScope.TabVisible then
    edtDetails.Text := ControlsToDetails(Self, edtDetails.Text)
  else if Trim(edtDetails.Text) = '' then
    edtDetails.Text := C_EMPTY_JSON;
  inherited;
end;

// Alt tanımdan (ör. Restaurants) açılan yeni kayıt o ürün tipiyle başlar. inherited RecordType alt tanımın
// türünü verir (tür alanı spin kutusu olmadığı için taban form onu kendisi yazamaz).
procedure TfrmExcursionEdit.ApplyNewDefaults;
var
  LIndex: Integer;
begin
  inherited;
  if inherited RecordType > 0 then
    lkpCategoryID.Tag := inherited RecordType;
  // Yeni turda bütün günler işaretli başlar (eski kayıtların çoğundaki değer: 1111111).
  for LIndex := 1 to C_DAY_COUNT do
    (FindComponent(Format(C_DAY_CONTROL, [LIndex])) as TCheckBox).Checked := True;
end;

// Bu tabloda kaydın türü ürün tipidir (CategoryID): arama bağlantıları ona göre seçilir.
function TfrmExcursionEdit.RecordType: Integer;
begin
  Result := Integer(lkpCategoryID.Tag);
end;

// Ürün tipi değişince (tablonun tamamı listelenirken açılan formda) alanların durumu ve arama bağlantıları
// yeniden belirlenir. Region from değişince değeri Region to ve Region alanlarına aktarılır.
procedure TfrmExcursionEdit.LookupSelected(const AField: string; const ARow: TEntityLookupRow);
begin
  inherited;
  if SameText(AField, C_FIELD_CATEGORY_ID) then
  begin
    ApplyProductRules(Self, inherited RecordType);
    RefreshLookups;
  end
  else if SameText(AField, C_FIELD_REGION_FROM) then
  begin
    // Region to ve Region kullanıcıya kapalıdır: Region from'da seçilen (ya da kaldırılan) değer ikisine de
    // aktarılır. Alanlar aynı listeye bağlı olduğu için adları da yazılır.
    lkpRegionToID.Tag := lkpRegionFromID.Tag;
    lkpRegionID.Tag   := lkpRegionFromID.Tag;
    RefreshLookups;
  end;
end;

end.
