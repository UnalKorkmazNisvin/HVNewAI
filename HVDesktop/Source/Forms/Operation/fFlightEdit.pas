unit fFlightEdit;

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
  /// [operation].[Flights] giriş formu: uçuş kodu, rota ve saatler.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmFlightEdit = class(TfrmEntityEdit)
    lblFieldCode: TLabel;
    lblFieldName: TLabel;
    lblFieldTypes: TLabel;
    lblFieldCarrierID: TLabel;
    lblFieldAircraftID: TLabel;
    lblFieldTakeOffID: TLabel;
    lblFieldTakeOff: TLabel;
    lblFieldPortFrom: TLabel;
    lblFieldLandingID: TLabel;
    lblFieldLanding: TLabel;
    lblFieldPortTo: TLabel;
    lblFieldTransferID: TLabel;
    lblFieldTransferLanding: TLabel;
    lblFieldTransferTakeOff: TLabel;
    lblFieldConnectionID: TLabel;
    lblFieldReturnID: TLabel;
    lblFieldSeats: TLabel;
    lblFieldSeatsMax: TLabel;
    lblFieldCount: TLabel;
    lblFieldOrder: TLabel;
    lblFieldDateFrom: TLabel;
    lblFieldDateTo: TLabel;
    lblFieldCategory: TLabel;
    lblFieldLevel: TLabel;
    lblFieldConnection: TLabel;
    lblFieldAlterCode: TLabel;
    lblFieldIATACode: TLabel;
    lblFieldIconID: TLabel;
    lblFieldTruvaID: TLabel;
    lblFieldReferenceID: TLabel;
    lblFieldOptionsID: TLabel;
    lblFieldNotes: TLabel;
    edtCode: TEdit;
    edtName: TEdit;
    spnTypes: TRzSpinEdit;
    lkpCarrierID: TButtonedEdit;
    lkpAircraftID: TButtonedEdit;
    lkpTakeOffID: TButtonedEdit;
    edtTakeOff: TEdit;
    edtPortFrom: TEdit;
    lkpLandingID: TButtonedEdit;
    edtLanding: TEdit;
    edtPortTo: TEdit;
    lkpTransferID: TButtonedEdit;
    edtTransferLanding: TEdit;
    edtTransferTakeOff: TEdit;
    lkpConnectionID: TButtonedEdit;
    lkpReturnID: TButtonedEdit;
    spnSeats: TRzSpinEdit;
    spnSeatsMax: TRzSpinEdit;
    spnCount: TRzSpinEdit;
    spnOrder: TRzSpinEdit;
    dtpDateFrom: TDateTimePicker;
    dtpDateTo: TDateTimePicker;
    spnCategory: TRzSpinEdit;
    spnLevel: TRzSpinEdit;
    edtConnection: TEdit;
    edtAlterCode: TEdit;
    edtIATACode: TEdit;
    lkpIconID: TButtonedEdit;
    spnTruvaID: TRzSpinEdit;
    spnReferenceID: TRzSpinEdit;
    spnOptionsID: TRzSpinEdit;
    edtPortTransfer: TEdit;
    edtDetails: TEdit;
    txtNotes: TMemo;
    chkStatus: TCheckBox;
  protected
    function EntityName: string; override;
  end;

implementation

{$R *.dfm}

const
  C_ENTITY_NAME = 'flights';  // sunucudaki ad (entities uçları)

function TfrmFlightEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

end.
