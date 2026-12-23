unit fHotelEdit;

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
  fContactDetails,
  fHotelDetails,
  fJsonDetails,
  fRecordNotes,
  fHotelFiles;

type
  /// [common].[Hotels] giriş formu: otel / otel grubu kartı.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  /// Alanlar tek sayfada bölümlere ayrılmıştır (General, Other Codes, Invoicing, Reservation And Contract Parameters,
  /// Capacity, Other); sığmayan kısım kaydırılır. Details kolonundaki JSON, Operational sayfasında düzenlenir
  /// (TfrmHotelDetails). Modülde kayıt, listenin sağında açılır (OpensBesideList).
  TfrmHotelEdit = class(TfrmEntityEdit)
    pgcMain: TPageControl;
    tabGeneral: TTabSheet;
    tabDetails: TTabSheet;
    tabContact: TTabSheet;
    tabNotes: TTabSheet;
    tabFiles: TTabSheet;
    sbxGeneral: TScrollBox;
    lblSectionGeneral: TLabel;
    bvlSectionGeneral: TBevel;
    lblSectionCodes: TLabel;
    bvlSectionCodes: TBevel;
    lblSectionInvoicing: TLabel;
    bvlSectionInvoicing: TBevel;
    lblSectionContract: TLabel;
    bvlSectionContract: TBevel;
    lblSectionCapacity: TLabel;
    bvlSectionCapacity: TBevel;
    lblSectionOther: TLabel;
    bvlSectionOther: TBevel;
    lblFieldNameEN: TLabel;
    lblFieldNameTR: TLabel;
    lblFieldHintEN: TLabel;
    lblFieldHintTR: TLabel;
    lblFieldNameUser: TLabel;
    lblFieldHintUser: TLabel;
    lblFieldHotelCode: TLabel;
    lblFieldCategoryID: TLabel;
    lblFieldClassID: TLabel;
    lblFieldSubRegionID: TLabel;
    lblFieldGroupID: TLabel;
    lblFieldBranchID: TLabel;
    lblFieldLocationID: TLabel;
    lblFieldOrder: TLabel;
    lblFieldInvoicingID: TLabel;
    lblFieldPaymentID: TLabel;
    lblFieldPricingID: TLabel;
    lblFieldDurationID: TLabel;
    lblFieldChildrenID: TLabel;
    lblFieldGiataCode: TLabel;
    lblFieldAlterCode: TLabel;
    lblFieldAcctCode: TLabel;
    lblFieldRateMin: TLabel;
    lblFieldRateMax: TLabel;
    lblFieldStayMin: TLabel;
    lblFieldStayMax: TLabel;
    lblFieldTotalRooms: TLabel;
    lblFieldTotalFloors: TLabel;
    lblFieldTotalBlocks: TLabel;
    lblFieldPoints: TLabel;
    lblFieldDistanceToCity: TLabel;
    lblFieldMinutesToCity: TLabel;
    lblFieldDistanceToAirport: TLabel;
    lblFieldMinutesToAirport: TLabel;
    lblFieldDateFrom: TLabel;
    lblFieldDateTo: TLabel;
    lblFieldDateRenovated: TLabel;
    lblFieldEInvoice: TLabel;
    lblFieldTruvaID: TLabel;
    lblFieldReferenceID: TLabel;
    lblFieldCategory: TLabel;
    lblFieldLevel: TLabel;
    lblFieldIconID: TLabel;
    lblFieldFactsheet: TLabel;
    edtCommons: TEdit;
    edtNameEN: TEdit;
    edtNameTR: TEdit;
    edtHintEN: TEdit;
    edtHintTR: TEdit;
    edtNameUser: TEdit;
    edtHintUser: TEdit;
    edtHotelCode: TEdit;
    lkpCategoryID: TButtonedEdit;
    lkpClassID: TButtonedEdit;
    lkpSubRegionID: TButtonedEdit;
    lkpGroupID: TButtonedEdit;
    lkpBranchID: TButtonedEdit;
    lkpLocationID: TButtonedEdit;
    spnOrder: TRzSpinEdit;
    lkpInvoicingID: TButtonedEdit;
    lkpPaymentID: TButtonedEdit;
    lkpPricingID: TButtonedEdit;
    lkpDurationID: TButtonedEdit;
    lkpChildrenID: TButtonedEdit;
    edtGiataCode: TEdit;
    edtAlterCode: TEdit;
    edtAcctCode: TEdit;
    numRateMin: TEdit;
    numRateMax: TEdit;
    spnStayMin: TRzSpinEdit;
    spnStayMax: TRzSpinEdit;
    spnTotalRooms: TRzSpinEdit;
    spnTotalFloors: TRzSpinEdit;
    spnTotalBlocks: TRzSpinEdit;
    numPoints: TEdit;
    spnDistanceToCity: TRzSpinEdit;
    spnMinutesToCity: TRzSpinEdit;
    spnDistanceToAirport: TRzSpinEdit;
    spnMinutesToAirport: TRzSpinEdit;
    dtpDateFrom: TDateTimePicker;
    dtpDateTo: TDateTimePicker;
    dtpDateRenovated: TDateTimePicker;
    edtEInvoice: TEdit;
    spnTruvaID: TRzSpinEdit;
    lkpReferenceID: TButtonedEdit;
    cmbCategory: TComboBox;
    spnCategory: TRzSpinEdit;
    spnLevel: TRzSpinEdit;
    lkpIconID: TButtonedEdit;
    edtDetails: TEdit;
    edtFactsheet: TEdit;
    chkStatus: TCheckBox;
    chkIsDefault: TCheckBox;
    chkIsSpecial: TCheckBox;
    chkIsCommon: TCheckBox;
    procedure cmbCategoryChange(Sender: TObject);
  strict private
    /// İletişim detayları sayfasına gömülü form (ilk yüklemede oluşturulur; sayfaya aittir).
    FContact: TfrmContactDetails;
    /// Operational sayfasına gömülü form: Details kolonundaki JSON (gizli edtDetails kutusu).
    FDetails: TfrmJsonDetails;
    /// Notlar sayfasına gömülü form (kayda bağlı notlar; ilk yüklemede oluşturulur, sayfaya aittir) ve
    /// FetchData'da okunan notlar.
    FNotes: TfrmRecordNotes;
    FNotesJson: string;
    /// Dosyalar sayfasına gömülü form (otel dosyaları; ilk yüklemede oluşturulur) ve FetchData'da okunan liste.
    FFiles: TfrmHotelFiles;
    FFilesJson: string;
    /// cmbCategory satırlarının Category değerleri (liste ekranındaki seçim kutusuyla aynı tanım).
    FCategories: TArray<Integer>;
    procedure ShowCategory;
  protected
    function EntityName: string; override;
    procedure FetchData; override;
    procedure LoadData; override;
    function ValidateData(out AMessage: string): Boolean; override;
    procedure CollectData; override;
  public
    class function OpensBesideList: Boolean; override;
    class function ListFilters: TArray<TListFilterField>; override;
  end;

implementation

{$R *.dfm}

uses
  uContactDetails,
  uClientLog,
  uEntityDefs,
  uLocalizer;

const
  C_ENTITY_NAME = 'hotels';  // sunucudaki ad (entities uçları)

function TfrmHotelEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

class function TfrmHotelEdit.OpensBesideList: Boolean;
begin
  Result := True;
end;

class function TfrmHotelEdit.ListFilters: TArray<TListFilterField>;
begin
  Result := [TListFilterField.Create('ClassID', 10916, 'Class'),
    TListFilterField.Create('SubRegionID', 10539, 'Sub Region')];
end;

// Kayıtla birlikte (arka planda) iletişim detaylarının ünvan listeleri de okunur.
procedure TfrmHotelEdit.FetchData;
begin
  inherited;
  TContactDetails.Preload;
  // Notlar okunamazsa form yine açılır, Notes sayfası boş kalır.
  try
    FNotesJson := TfrmRecordNotes.FetchJson(TfrmRecordNotes.C_OWNER_HOTEL, RecordID);
  except
    on E: Exception do
    begin
      FNotesJson := '';
      TClientLog.Error('Record notes could not be loaded: ' + E.Message);
    end;
  end;
  try
    FFilesJson := TfrmHotelFiles.FetchJson(RecordID);
  except
    on E: Exception do
    begin
      FFilesJson := '';
      TClientLog.Error('Hotel files could not be loaded: ' + E.Message);
    end;
  end;
end;

// Seçenekler hotels ekran tanımındaki sabit seçeneklerdir ([system].[ScreenFilterOptions]). Kayda giden değer gizli
// spnCategory'dedir; tanımda karşılığı olmayan değer kutuda boş görünür, seçim yapılmadıkça değişmez.
procedure TfrmHotelEdit.ShowCategory;
var
  LDef: TEntityDef;
  LIndex: Integer;
begin
  cmbCategory.Items.Clear;
  FCategories := nil;
  if TEntityDefs.TryTableDef(C_ENTITY_NAME, LDef) then
    FCategories := LDef.ListFilter.Values;
  for LIndex := 0 to High(FCategories) do
  begin
    cmbCategory.Items.Add(TLocalizer.Caption(LDef.ListFilter.Captions[LIndex], LDef.ListFilter.Texts[LIndex]));
    if FCategories[LIndex] = Round(spnCategory.Value) then
      cmbCategory.ItemIndex := LIndex;
  end;
end;

procedure TfrmHotelEdit.cmbCategoryChange(Sender: TObject);
begin
  if (cmbCategory.ItemIndex < 0) or (cmbCategory.ItemIndex > High(FCategories)) then
    Exit;
  spnCategory.Value := FCategories[cmbCategory.ItemIndex];
  ControlChanged(Sender);
end;

// İletişim detayları sayfası ilk yüklemede oluşturulur; her yüklemede kayıttaki JSON'la (gizli edtCommons
// kutusu) doldurulur. Sayfadaki değişiklikler ControlChanged ile forma bildirilir.
procedure TfrmHotelEdit.LoadData;
begin
  inherited;
  ShowCategory;
  if FContact = nil then
    FContact := TContactDetails.CreateTab(tabContact, ControlChanged);
  TContactDetails.LoadTab(FContact, edtCommons.Text);
  if FDetails = nil then
    FDetails := TfrmHotelDetails.CreateEmbedded(tabDetails, ControlChanged);
  FDetails.LoadJson(edtDetails.Text);
  if FNotes = nil then
    FNotes := TfrmRecordNotes.CreateEmbedded(tabNotes, TfrmRecordNotes.C_OWNER_HOTEL, Integer(Tag));
  FNotes.LoadNotes(RecordID, FNotesJson);
  FNotesJson := '';
  if FFiles = nil then
    FFiles := TfrmHotelFiles.CreateEmbedded(tabFiles, Integer(Tag));
  FFiles.LoadFiles(RecordID, FFilesJson);
  FFilesJson := '';
end;

// İletişim detayları ya da operasyonel bilgiler kolona sığmıyorsa kayıt yapılmaz.
function TfrmHotelEdit.ValidateData(out AMessage: string): Boolean;
var
  LJson: string;
begin
  Result := inherited ValidateData(AMessage);
  if Result and (FContact <> nil) and not FContact.TryGetJson(LJson) then
  begin
    AMessage := TfrmContactDetails.TooLongMessage;
    Result   := False;
  end;
  if Result and (FDetails <> nil) then
    Result := FDetails.TryGetJson(LJson, AMessage);
end;

// Kaydetmeden önce sayfadaki değerler JSON olarak gizli kutuya yazılır; kayıtla birlikte gider.
procedure TfrmHotelEdit.CollectData;
var
  LJson: string;
  LMessage: string;
begin
  if (FContact <> nil) and FContact.TryGetJson(LJson) then
    edtCommons.Text := LJson;
  if (FDetails <> nil) and FDetails.TryGetJson(LJson, LMessage) then
    edtDetails.Text := LJson;
  inherited;
end;

end.
