unit fCompaniaEdit;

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
  /// [common].[Compania] giriş formu: işyeri (kendi şirketlerimiz) ve muhasebe ayarları kartı.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmCompaniaEdit = class(TfrmEntityEdit)
    pgcMain: TPageControl;
    tabGeneral: TTabSheet;
    tabAccounting: TTabSheet;
    tabContact: TTabSheet;
    lblFieldCompanyName: TLabel;
    lblFieldOfficialName: TLabel;
    lblFieldCompanyCode: TLabel;
    lblFieldMainID: TLabel;
    lblFieldCountryID: TLabel;
    lblFieldOperationID: TLabel;
    lblFieldDeliveryAddress: TLabel;
    lblFieldRegistrationID: TLabel;
    lblFieldLogoID: TLabel;
    lblFieldPaymentMethod: TLabel;
    lblFieldPaymentDayType: TLabel;
    lblFieldPaymentDay: TLabel;
    lblFieldPaymentCurrency: TLabel;
    lblFieldDateFrom: TLabel;
    lblFieldDateTo: TLabel;
    lblFieldPoints: TLabel;
    lblFieldTruvaID: TLabel;
    lblFieldNextID: TLabel;
    lblFieldPreviousID: TLabel;
    lblFieldReferenceID: TLabel;
    lblFieldCategory: TLabel;
    lblFieldGroupCode: TLabel;
    lblFieldAlterCode: TLabel;
    lblFieldLevel: TLabel;
    lblFieldIconID: TLabel;
    lblFieldLocalCurrency: TLabel;
    lblFieldFirstCurrency: TLabel;
    lblFieldSecondCurrency: TLabel;
    lblFieldThirdCurrency: TLabel;
    lblFieldCurrencyRateBank: TLabel;
    lblFieldCurrencyRateType: TLabel;
    lblFieldReceiptFormat: TLabel;
    lblFieldReceiptOrdering: TLabel;
    lblFieldDateControlMethod: TLabel;
    lblFieldAccountCash: TLabel;
    lblFieldAccountVat: TLabel;
    lblFieldAccountCalculatedVat: TLabel;
    lblFieldAccountsFormat: TLabel;
    lblFieldAccountsSeparator: TLabel;
    lblFieldAccountsCheck: TLabel;
    lblFieldWarningLine: TLabel;
    lblFieldWarningReceipt: TLabel;
    lblFieldDateApproved: TLabel;
    lblFieldDateChecked: TLabel;
    lblFieldDateEBook: TLabel;
    edtCommons: TEdit;
    edtCompanyName: TEdit;
    edtOfficialName: TEdit;
    edtCompanyCode: TEdit;
    lkpMainID: TButtonedEdit;
    lkpCountryID: TButtonedEdit;
    lkpOperationID: TButtonedEdit;
    edtDeliveryAddress: TEdit;
    edtRegistrationID: TEdit;
    edtLogoID: TEdit;
    lkpPaymentMethod: TButtonedEdit;
    lkpPaymentDayType: TButtonedEdit;
    spnPaymentDay: TRzSpinEdit;
    spnPaymentCurrency: TRzSpinEdit;
    dtpDateFrom: TDateTimePicker;
    dtpDateTo: TDateTimePicker;
    spnPoints: TRzSpinEdit;
    spnTruvaID: TRzSpinEdit;
    lkpNextID: TButtonedEdit;
    lkpPreviousID: TButtonedEdit;
    lkpReferenceID: TButtonedEdit;
    spnCategory: TRzSpinEdit;
    edtGroupCode: TEdit;
    edtAlterCode: TEdit;
    spnLevel: TRzSpinEdit;
    lkpIconID: TButtonedEdit;
    lkpLocalCurrency: TButtonedEdit;
    lkpFirstCurrency: TButtonedEdit;
    lkpSecondCurrency: TButtonedEdit;
    lkpThirdCurrency: TButtonedEdit;
    lkpCurrencyRateBank: TButtonedEdit;
    lkpCurrencyRateType: TButtonedEdit;
    lkpReceiptFormat: TButtonedEdit;
    lkpReceiptOrdering: TButtonedEdit;
    lkpDateControlMethod: TButtonedEdit;
    edtAccountCash: TEdit;
    edtAccountVat: TEdit;
    edtAccountCalculatedVat: TEdit;
    edtAccountsFormat: TEdit;
    edtAccountsSeparator: TEdit;
    edtAccountsCheck: TEdit;
    numWarningLine: TEdit;
    numWarningReceipt: TEdit;
    dtpDateApproved: TDateTimePicker;
    dtpDateChecked: TDateTimePicker;
    dtpDateEBook: TDateTimePicker;
    chkStatus: TCheckBox;
    chkIsDefault: TCheckBox;
    chkIsSpecial: TCheckBox;
    chkIsPermitable: TCheckBox;
    chkIsBlacklist: TCheckBox;
    chkIsEInvoice: TCheckBox;
    chkIsReceiptCheck: TCheckBox;
    chkIsReceiptNumbering: TCheckBox;
    chkIsReceiptA4Size: TCheckBox;
    chkIsCashAccountUse: TCheckBox;
    chkIsCashReceipt: TCheckBox;
    chkIsCashAccountSelection: TCheckBox;
    chkIsDateAproved: TCheckBox;
    chkIsEBookAproved: TCheckBox;
  strict private
    /// İletişim detayları sayfasına gömülü form (ilk yüklemede oluşturulur; sayfaya aittir).
    FContact: TfrmContactDetails;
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
  uContactDetails;

const
  C_ENTITY_NAME = 'compania';  // sunucudaki ad (entities uçları)

function TfrmCompaniaEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

// Kayıtla birlikte (arka planda) iletişim detaylarının ünvan listeleri de okunur.
procedure TfrmCompaniaEdit.FetchData;
begin
  inherited;
  TContactDetails.Preload;
end;

// İletişim detayları sayfası ilk yüklemede oluşturulur; her yüklemede kayıttaki JSON'la (gizli edtCommons
// kutusu) doldurulur. Sayfadaki değişiklikler ControlChanged ile forma bildirilir.
procedure TfrmCompaniaEdit.LoadData;
begin
  inherited;
  if FContact = nil then
    FContact := TContactDetails.CreateTab(tabContact, ControlChanged);
  TContactDetails.LoadTab(FContact, edtCommons.Text);
end;

// İletişim detayları kolona sığmıyorsa kayıt yapılmaz.
function TfrmCompaniaEdit.ValidateData(out AMessage: string): Boolean;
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
procedure TfrmCompaniaEdit.CollectData;
var
  LJson: string;
begin
  if (FContact <> nil) and FContact.TryGetJson(LJson) then
    edtCommons.Text := LJson;
  inherited;
end;

end.
