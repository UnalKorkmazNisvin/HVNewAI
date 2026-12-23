unit fOperatorDetails;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Mask,
  RzEdit,
  RzSpnEdt,
  fJsonDetails;

type
  /// Operatör kartının "Operational" sayfası: [common].[Operators].[Details] kolonundaki JSON'ın "operationals"
  /// nesnesi (eski programın Operatör Detayları ekranı). Okuma, yazma ve seçim TfrmJsonDetails'tedir; burada
  /// denetimler ile alan tablosu (C_FIELDS) durur. Seçim listeleri: Sql 086.
  TfrmOperatorDetails = class(TfrmJsonDetails)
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
  protected
    function EntityName: string; override;
    function RootKey: string; override;
    function DetailFields: TArray<TDetailField>; override;
    function DetailsBox: TScrollBox; override;
  end;

implementation

{$R *.dfm}

const
  C_ENTITY_NAME = 'operators';
  C_ROOT_KEY    = 'operationals';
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

function TfrmOperatorDetails.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

function TfrmOperatorDetails.RootKey: string;
begin
  Result := C_ROOT_KEY;
end;

function TfrmOperatorDetails.DetailFields: TArray<TDetailField>;
var
  LField: TDetailField;
begin
  Result := nil;
  for LField in C_FIELDS do
    Result := Result + [LField];
end;

function TfrmOperatorDetails.DetailsBox: TScrollBox;
begin
  Result := sbxDetails;
end;

end.
