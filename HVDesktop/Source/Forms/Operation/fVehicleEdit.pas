unit fVehicleEdit;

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
  fEntityEdit;

type
  /// [operation].[Vehicles] giriş formu: araç kartı.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmVehicleEdit = class(TfrmEntityEdit)
    pgcMain: TPageControl;
    tabGeneral: TTabSheet;
    tabDetails: TTabSheet;
    lblFieldCode: TLabel;
    lblFieldPlate: TLabel;
    lblFieldNames: TLabel;
    lblFieldTypeID: TLabel;
    lblFieldModelID: TLabel;
    lblFieldBrandID: TLabel;
    lblFieldFuelID: TLabel;
    lblFieldProviderID: TLabel;
    lblFieldDriverID: TLabel;
    lblFieldOperationID: TLabel;
    lblFieldSeats: TLabel;
    lblFieldSeatsMin: TLabel;
    lblFieldSeatsMax: TLabel;
    lblFieldPhone: TLabel;
    lblFieldDateFrom: TLabel;
    lblFieldDateTo: TLabel;
    lblFieldCategory: TLabel;
    lblFieldLevel: TLabel;
    lblFieldNumberTag: TLabel;
    lblFieldOrder: TLabel;
    lblFieldIconID: TLabel;
    lblFieldNotes: TLabel;
    lblFieldDateTraffic: TLabel;
    lblFieldDateInsurance: TLabel;
    lblFieldDateInspection: TLabel;
    lblFieldInspection: TLabel;
    lblFieldKilometer: TLabel;
    lblFieldKilometerFrom: TLabel;
    lblFieldKilometerTo: TLabel;
    lblFieldInspected: TLabel;
    lblFieldConsumption: TLabel;
    lblFieldTankTotal: TLabel;
    lblFieldTotal: TLabel;
    lblFieldDate: TLabel;
    lblFieldRFID: TLabel;
    lblFieldNetID: TLabel;
    lblFieldTagID: TLabel;
    lblFieldBarcode: TLabel;
    lblFieldGroupCode: TLabel;
    lblFieldAlterCode: TLabel;
    lblFieldTruvaID: TLabel;
    lblFieldReferenceID: TLabel;
    lblFieldOptionsID: TLabel;
    lblFieldGroup: TLabel;
    lblFieldLines: TLabel;
    edtCode: TEdit;
    edtPlate: TEdit;
    edtNames: TEdit;
    lkpTypeID: TButtonedEdit;
    lkpModelID: TButtonedEdit;
    lkpBrandID: TButtonedEdit;
    lkpFuelID: TButtonedEdit;
    lkpProviderID: TButtonedEdit;
    lkpDriverID: TButtonedEdit;
    lkpOperationID: TButtonedEdit;
    spnSeats: TRzSpinEdit;
    spnSeatsMin: TRzSpinEdit;
    spnSeatsMax: TRzSpinEdit;
    edtPhone: TEdit;
    dtpDateFrom: TDateTimePicker;
    dtpDateTo: TDateTimePicker;
    spnCategory: TRzSpinEdit;
    spnLevel: TRzSpinEdit;
    edtNumberTag: TEdit;
    spnOrder: TRzSpinEdit;
    lkpIconID: TButtonedEdit;
    edtDetails: TEdit;
    txtNotes: TMemo;
    dtpDateTraffic: TDateTimePicker;
    dtpDateInsurance: TDateTimePicker;
    dtpDateInspection: TDateTimePicker;
    spnInspection: TRzSpinEdit;
    spnKilometer: TRzSpinEdit;
    spnKilometerFrom: TRzSpinEdit;
    spnKilometerTo: TRzSpinEdit;
    spnInspected: TRzSpinEdit;
    numConsumption: TEdit;
    numTankTotal: TEdit;
    numTotal: TEdit;
    dtpDate: TDateTimePicker;
    edtRFID: TEdit;
    edtNetID: TEdit;
    edtTagID: TEdit;
    edtBarcode: TEdit;
    edtGroupCode: TEdit;
    edtAlterCode: TEdit;
    spnTruvaID: TRzSpinEdit;
    spnReferenceID: TRzSpinEdit;
    spnOptionsID: TRzSpinEdit;
    spnGroup: TRzSpinEdit;
    spnLines: TRzSpinEdit;
    chkStatus: TCheckBox;
  protected
    function EntityName: string; override;
  end;

implementation

{$R *.dfm}

const
  C_ENTITY_NAME = 'vehicles';  // sunucudaki ad (entities uçları)

function TfrmVehicleEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

end.
