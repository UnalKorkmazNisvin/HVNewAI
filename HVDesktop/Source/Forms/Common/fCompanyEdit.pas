unit fCompanyEdit;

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
  fContactDetails;

type
  /// [common].[Company] giriş formu: şirket / cari kartı.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmCompanyEdit = class(TfrmEntityEdit)
    pgcMain: TPageControl;
    tabGeneral: TTabSheet;
    tabContact: TTabSheet;
    lblFieldCompanyName: TLabel;
    lblFieldOfficialName: TLabel;
    lblFieldCompanyCode: TLabel;
    lblFieldCategoryID: TLabel;
    lblFieldMainID: TLabel;
    lblFieldCountryID: TLabel;
    lblFieldDeliveryAddress: TLabel;
    lblFieldEInvoice: TLabel;
    lblFieldIconID: TLabel;
    lblFieldPaymentMethod: TLabel;
    lblFieldPaymentDayType: TLabel;
    lblFieldPaymentDay: TLabel;
    lblFieldPaymentCurrency: TLabel;
    lblFieldCreditLimit: TLabel;
    lblFieldOpenedDate: TLabel;
    lblFieldClosedDate: TLabel;
    lblFieldPoints: TLabel;
    lblFieldReferenceID: TLabel;
    lblFieldNextID: TLabel;
    lblFieldPreviousID: TLabel;
    lblFieldTruvaID: TLabel;
    lblFieldGroupCode: TLabel;
    lblFieldAlterCode: TLabel;
    lblFieldCategory: TLabel;
    lblFieldLevel: TLabel;
    lblFieldComments: TLabel;
    edtCommons: TEdit;
    edtCompanyName: TEdit;
    edtOfficialName: TEdit;
    edtCompanyCode: TEdit;
    lkpCategoryID: TButtonedEdit;
    lkpMainID: TButtonedEdit;
    lkpCountryID: TButtonedEdit;
    edtDeliveryAddress: TEdit;
    spnEInvoice: TRzSpinEdit;
    lkpIconID: TButtonedEdit;
    lkpPaymentMethod: TButtonedEdit;
    lkpPaymentDayType: TButtonedEdit;
    spnPaymentDay: TRzSpinEdit;
    spnPaymentCurrency: TRzSpinEdit;
    numCreditLimit: TEdit;
    dtpOpenedDate: TDateTimePicker;
    dtpClosedDate: TDateTimePicker;
    spnPoints: TRzSpinEdit;
    spnReferenceID: TRzSpinEdit;
    spnNextID: TRzSpinEdit;
    spnPreviousID: TRzSpinEdit;
    spnTruvaID: TRzSpinEdit;
    edtGroupCode: TEdit;
    edtAlterCode: TEdit;
    spnCategory: TRzSpinEdit;
    spnLevel: TRzSpinEdit;
    edtComments: TEdit;
    chkStatus: TCheckBox;
    chkIsCompany: TCheckBox;
    chkIsAccounting: TCheckBox;
    chkIsOperational: TCheckBox;
    chkIsPermitable: TCheckBox;
    chkIsBlacklist: TCheckBox;
    chkIsDefault: TCheckBox;
    chkIsSpecial: TCheckBox;
  strict private
    /// İletişim detayları sayfasına gömülü form (ilk yüklemede oluşturulur; sayfaya aittir).
    FContact: TfrmContactDetails;
  protected
    function EntityName: string; override;
    procedure FetchData; override;
    procedure LoadData; override;
    function ValidateData(out AMessage: string): Boolean; override;
    procedure CollectData; override;
    procedure ApplyNewDefaults; override;
  end;

implementation

{$R *.dfm}

uses
  uContactDetails,
  uLabelSets;

const
  C_ENTITY_NAME = 'company';  // sunucudaki ad (entities uçları)
  C_SET_COMPANY_ROLES = 'CompanyRoles';

function TfrmCompanyEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

// Kayıtla birlikte (arka planda) iletişim detaylarının ünvan listeleri de okunur.
procedure TfrmCompanyEdit.FetchData;
begin
  inherited;
  TContactDetails.Preload;
end;

// İletişim detayları sayfası ilk yüklemede oluşturulur; her yüklemede kayıttaki JSON'la (gizli edtCommons
// kutusu) doldurulur. Sayfadaki değişiklikler ControlChanged ile forma bildirilir.
procedure TfrmCompanyEdit.LoadData;
begin
  inherited;
  // Şirket rolü (CategoryID) kullanıcı tarafından seçilmez: kaydın türünden (Category) gelir; alan kilitlidir.
  lkpCategoryID.Enabled := False;
  if FContact = nil then
    FContact := TContactDetails.CreateTab(tabContact, ControlChanged);
  TContactDetails.LoadTab(FContact, edtCommons.Text);
end;

// İletişim detayları kolona sığmıyorsa kayıt yapılmaz.
function TfrmCompanyEdit.ValidateData(out AMessage: string): Boolean;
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
procedure TfrmCompanyEdit.CollectData;
var
  LJson: string;
begin
  if (FContact <> nil) and FContact.TryGetJson(LJson) then
    edtCommons.Text := LJson;
  inherited;
end;

// Yeni kayıtta rol, CompanyRoles setinde sırası (caption'ın Order değeri) kaydın türüne eşit olan öğedir:
// 5 Transfer Company, 6 Flight Company, 7 Excursion Company. Eşleşen öğe yoksa rol boş kalır.
procedure TfrmCompanyEdit.ApplyNewDefaults;
var
  LItem: TLabelItem;
begin
  inherited;
  lkpCategoryID.Tag := 0;
  for LItem in TLabelSets.Items(C_SET_COMPANY_ROLES) do
  begin
    if LItem.Order = Round(spnCategory.Value) then
      lkpCategoryID.Tag := LItem.CaptionID;
  end;
end;

end.
