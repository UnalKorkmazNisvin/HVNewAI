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
  fRecordNotes,
  fHotelFiles;

type
  /// [common].[Hotels] giriş formu: otel / otel grubu kartı.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmHotelEdit = class(TfrmEntityEdit)
    pgcMain: TPageControl;
    tabGeneral: TTabSheet;
    tabDetails: TTabSheet;
    tabContact: TTabSheet;
    tabNotes: TTabSheet;
    tabFiles: TTabSheet;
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
    lblFieldDetails: TLabel;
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
    spnCategory: TRzSpinEdit;
    spnLevel: TRzSpinEdit;
    lkpIconID: TButtonedEdit;
    edtDetails: TEdit;
    edtFactsheet: TEdit;
    chkStatus: TCheckBox;
    chkIsDefault: TCheckBox;
    chkIsSpecial: TCheckBox;
    chkIsCommon: TCheckBox;
  strict private
    /// İletişim detayları sayfasına gömülü form (ilk yüklemede oluşturulur; sayfaya aittir).
    FContact: TfrmContactDetails;
    /// Notlar sayfasına gömülü form (kayda bağlı notlar; ilk yüklemede oluşturulur, sayfaya aittir) ve
    /// FetchData'da okunan notlar.
    FNotes: TfrmRecordNotes;
    FNotesJson: string;
    /// Dosyalar sayfasına gömülü form (otel dosyaları; ilk yüklemede oluşturulur) ve FetchData'da okunan liste.
    FFiles: TfrmHotelFiles;
    FFilesJson: string;
  protected
    function EntityName: string; override;
    procedure FetchData; override;
    procedure LoadData; override;
    function ValidateData(out AMessage: string): Boolean; override;
    procedure CollectData; override;
  end;

implementation

{$R *.dfm}

uses
  uContactDetails,
  uClientLog;

const
  C_ENTITY_NAME = 'hotels';  // sunucudaki ad (entities uçları)

function TfrmHotelEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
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

// İletişim detayları sayfası ilk yüklemede oluşturulur; her yüklemede kayıttaki JSON'la (gizli edtCommons
// kutusu) doldurulur. Sayfadaki değişiklikler ControlChanged ile forma bildirilir.
procedure TfrmHotelEdit.LoadData;
begin
  inherited;
  if FContact = nil then
    FContact := TContactDetails.CreateTab(tabContact, ControlChanged);
  TContactDetails.LoadTab(FContact, edtCommons.Text);
  if FNotes = nil then
    FNotes := TfrmRecordNotes.CreateEmbedded(tabNotes, TfrmRecordNotes.C_OWNER_HOTEL, Integer(Tag));
  FNotes.LoadNotes(RecordID, FNotesJson);
  FNotesJson := '';
  if FFiles = nil then
    FFiles := TfrmHotelFiles.CreateEmbedded(tabFiles, Integer(Tag));
  FFiles.LoadFiles(RecordID, FFilesJson);
  FFilesJson := '';
end;

// İletişim detayları kolona sığmıyorsa kayıt yapılmaz.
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
end;

// Kaydetmeden önce sayfadaki değerler JSON olarak gizli kutuya yazılır; kayıtla birlikte gider.
procedure TfrmHotelEdit.CollectData;
var
  LJson: string;
begin
  if (FContact <> nil) and FContact.TryGetJson(LJson) then
    edtCommons.Text := LJson;
  inherited;
end;

end.
