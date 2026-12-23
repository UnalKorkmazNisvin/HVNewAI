unit fOperatorEdit;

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
  fJsonDetails,
  fOperatorDetails,
  fRecordNotes;

type
  /// [common].[Operators] giriş formu: tur operatörü kartı.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  /// Alanlar tek sayfada bölümlere ayrılmıştır (General, Other Codes, Invoicing, Permissions, Other); sığmayan
  /// kısım kaydırılır. Modülde kayıt, listenin sağında açılır (OpensBesideList).
  /// Location şimdilik kapalıdır (23.12.2026): kutusu gizlidir, kayıttaki değer korunur.
  TfrmOperatorEdit = class(TfrmEntityEdit)
    pgcMain: TPageControl;
    tabGeneral: TTabSheet;
    tabDetails: TTabSheet;
    tabContact: TTabSheet;
    tabNotes: TTabSheet;
    sbxGeneral: TScrollBox;
    lblSectionGeneral: TLabel;
    bvlSectionGeneral: TBevel;
    lblSectionCodes: TLabel;
    bvlSectionCodes: TBevel;
    lblSectionInvoicing: TLabel;
    bvlSectionInvoicing: TBevel;
    lblSectionPermissions: TLabel;
    bvlSectionPermissions: TBevel;
    lblSectionOther: TLabel;
    bvlSectionOther: TBevel;
    lblFieldNameEN: TLabel;
    lblFieldNameTR: TLabel;
    lblFieldHintEN: TLabel;
    lblFieldHintTR: TLabel;
    lblFieldNameUser: TLabel;
    lblFieldHintUser: TLabel;
    lblFieldOperatorCode: TLabel;
    lblFieldCategoryID: TLabel;
    lblFieldCountryID: TLabel;
    lblFieldMarketID: TLabel;
    lblFieldMainOperatorID: TLabel;
    lblFieldInvoicingID: TLabel;
    lblFieldPaymentID: TLabel;
    lblFieldGroupID: TLabel;
    lblFieldOperationID: TLabel;
    lblFieldAccountingID: TLabel;
    lblFieldLocationID: TLabel;
    lblFieldOrder: TLabel;
    lblFieldGiataCode: TLabel;
    lblFieldAlterCode: TLabel;
    lblFieldGroupCode: TLabel;
    lblFieldAcctCode: TLabel;
    lblFieldRateMin: TLabel;
    lblFieldRateMax: TLabel;
    lblFieldStayMin: TLabel;
    lblFieldStayMax: TLabel;
    lblFieldDateFrom: TLabel;
    lblFieldDateTo: TLabel;
    lblFieldEInvoice: TLabel;
    lblFieldTruvaID: TLabel;
    lblFieldReferenceID: TLabel;
    lblFieldCategory: TLabel;
    lblFieldLevel: TLabel;
    lblFieldIconID: TLabel;
    edtCommons: TEdit;
    edtNameEN: TEdit;
    edtNameTR: TEdit;
    edtHintEN: TEdit;
    edtHintTR: TEdit;
    edtNameUser: TEdit;
    edtHintUser: TEdit;
    edtOperatorCode: TEdit;
    lkpCategoryID: TButtonedEdit;
    lkpCountryID: TButtonedEdit;
    lkpMarketID: TButtonedEdit;
    lkpMainOperatorID: TButtonedEdit;
    lkpInvoicingID: TButtonedEdit;
    lkpPaymentID: TButtonedEdit;
    lkpGroupID: TButtonedEdit;
    lkpOperationID: TButtonedEdit;
    lkpAccountingID: TButtonedEdit;
    lkpLocationID: TButtonedEdit;
    spnOrder: TRzSpinEdit;
    edtGiataCode: TEdit;
    edtAlterCode: TEdit;
    edtGroupCode: TEdit;
    edtAcctCode: TEdit;
    numRateMin: TEdit;
    numRateMax: TEdit;
    spnStayMin: TRzSpinEdit;
    spnStayMax: TRzSpinEdit;
    dtpDateFrom: TDateTimePicker;
    dtpDateTo: TDateTimePicker;
    spnEInvoice: TRzSpinEdit;
    spnTruvaID: TRzSpinEdit;
    lkpReferenceID: TButtonedEdit;
    spnCategory: TRzSpinEdit;
    spnLevel: TRzSpinEdit;
    lkpIconID: TButtonedEdit;
    edtDetails: TEdit;
    chkStatus: TCheckBox;
    chkIsDefault: TCheckBox;
    chkIsSpecial: TCheckBox;
    chkIsCommon: TCheckBox;
    chkIsUnderMain: TCheckBox;
    chkIsVisibleToWeb: TCheckBox;
    chkIsContracting: TCheckBox;
    chkIsPermitable: TCheckBox;
    chkIsBuyingtoMain: TCheckBox;
    chkIsSellingtoMain: TCheckBox;
    chkIsOperational: TCheckBox;
    chkIsIntegrated: TCheckBox;
  strict private
    /// İletişim detayları sayfasına gömülü form (ilk yüklemede oluşturulur; sayfaya aittir).
    FContact: TfrmContactDetails;
    /// Operational sayfasına gömülü form: Details kolonundaki JSON (gizli edtDetails kutusu).
    FDetails: TfrmJsonDetails;
    /// Notlar sayfasına gömülü form (kayda bağlı notlar; ilk yüklemede oluşturulur, sayfaya aittir) ve
    /// FetchData'da okunan notlar.
    FNotes: TfrmRecordNotes;
    FNotesJson: string;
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
  uClientLog;

const
  C_ENTITY_NAME = 'operators';  // sunucudaki ad (entities uçları)

function TfrmOperatorEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

class function TfrmOperatorEdit.OpensBesideList: Boolean;
begin
  Result := True;
end;

// Operatör tipi süzgeci ekran tanımındadır (TEntityDef.ListFilter).
class function TfrmOperatorEdit.ListFilters: TArray<TListFilterField>;
begin
  Result := [TListFilterField.Create('CountryID', 10664, 'Country')];
end;

// Kayıtla birlikte (arka planda) iletişim detaylarının ünvan listeleri de okunur.
procedure TfrmOperatorEdit.FetchData;
begin
  inherited;
  TContactDetails.Preload;
  // Notlar okunamazsa form yine açılır, Notes sayfası boş kalır.
  try
    FNotesJson := TfrmRecordNotes.FetchJson(TfrmRecordNotes.C_OWNER_OPERATOR, RecordID);
  except
    on E: Exception do
    begin
      FNotesJson := '';
      TClientLog.Error('Record notes could not be loaded: ' + E.Message);
    end;
  end;
end;

// İletişim detayları sayfası ilk yüklemede oluşturulur; her yüklemede kayıttaki JSON'la (gizli edtCommons
// kutusu) doldurulur. Sayfadaki değişiklikler ControlChanged ile forma bildirilir.
procedure TfrmOperatorEdit.LoadData;
begin
  inherited;
  if FContact = nil then
    FContact := TContactDetails.CreateTab(tabContact, ControlChanged);
  TContactDetails.LoadTab(FContact, edtCommons.Text);
  if FDetails = nil then
    FDetails := TfrmOperatorDetails.CreateEmbedded(tabDetails, ControlChanged);
  FDetails.LoadJson(edtDetails.Text);
  if FNotes = nil then
    FNotes := TfrmRecordNotes.CreateEmbedded(tabNotes, TfrmRecordNotes.C_OWNER_OPERATOR, Integer(Tag));
  FNotes.LoadNotes(RecordID, FNotesJson);
  FNotesJson := '';
end;

// İletişim detayları ya da operasyonel bilgiler kolona sığmıyorsa kayıt yapılmaz.
function TfrmOperatorEdit.ValidateData(out AMessage: string): Boolean;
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
procedure TfrmOperatorEdit.CollectData;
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
