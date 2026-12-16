unit fGeographicEdit;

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
  /// [system].[Geographics] giriş formu. Formun Tag değeri FormID'dir (11201): başlık ve yetki ondan gelir.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, chkStatus -> Status). Yeni bir alan eklemek için forma
  /// aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Tablo türle alt tanımlara ayrılır; alt tanımdan açıldığında tür alanı sabittir ve form numarası
  /// (Tag) o alt tanımınki olur (bkz. TfrmEntityEdit.EditRecord).
  TfrmGeographicEdit = class(TfrmEntityEdit)
    lblFieldNameEN: TLabel;
    lblFieldNameTR: TLabel;
    lblFieldHintEN: TLabel;
    lblFieldHintTR: TLabel;
    lblFieldNameUser: TLabel;
    lblFieldHintUser: TLabel;
    lblFieldGeographicType: TLabel;
    lblFieldGeographicCode: TLabel;
    lblFieldUpperID: TLabel;
    lblFieldReferID: TLabel;
    lblFieldAlterID: TLabel;
    lblFieldIsoAlpha2Code: TLabel;
    lblFieldIsoAlpha3Code: TLabel;
    lblFieldIsoNumericCode: TLabel;
    lblFieldTruvaID: TLabel;
    lblFieldReferenceID: TLabel;
    lblFieldReferenceCode: TLabel;
    lblFieldGroupCode: TLabel;
    lblFieldAlterCode: TLabel;
    lblFieldLatitude: TLabel;
    lblFieldLongitude: TLabel;
    lblFieldLatestRecordedPopulation: TLabel;
    lblFieldDistanceToCityCenter: TLabel;
    lblFieldDistanceToAirport: TLabel;
    lblFieldMinutesToCityCenter: TLabel;
    lblFieldMinutesToAirport: TLabel;
    lblFieldTransferOrder: TLabel;
    lblFieldReturnTransferOrder: TLabel;
    lblFieldFloatFrom: TLabel;
    lblFieldFloatTo: TLabel;
    lblFieldIntegerFrom: TLabel;
    lblFieldIntegerTo: TLabel;
    lblFieldCategory: TLabel;
    lblFieldLevel: TLabel;
    lblFieldDetails: TLabel;
    lblFieldIconID: TLabel;
    lblFieldTimeZoneID: TLabel;
    edtNameEN: TEdit;
    edtNameTR: TEdit;
    edtHintEN: TEdit;
    edtHintTR: TEdit;
    edtNameUser: TEdit;
    edtHintUser: TEdit;
    spnGeographicType: TRzSpinEdit;
    edtGeographicCode: TEdit;
    lkpUpperID: TButtonedEdit;
    lkpReferID: TButtonedEdit;
    lkpAlterID: TButtonedEdit;
    edtIsoAlpha2Code: TEdit;
    edtIsoAlpha3Code: TEdit;
    spnIsoNumericCode: TRzSpinEdit;
    spnTruvaID: TRzSpinEdit;
    lkpReferenceID: TButtonedEdit;
    edtReferenceCode: TEdit;
    edtGroupCode: TEdit;
    edtAlterCode: TEdit;
    numLatitude: TEdit;
    numLongitude: TEdit;
    numLatestRecordedPopulation: TEdit;
    spnDistanceToCityCenter: TRzSpinEdit;
    spnDistanceToAirport: TRzSpinEdit;
    spnMinutesToCityCenter: TRzSpinEdit;
    spnMinutesToAirport: TRzSpinEdit;
    spnTransferOrder: TRzSpinEdit;
    spnReturnTransferOrder: TRzSpinEdit;
    numFloatFrom: TEdit;
    numFloatTo: TEdit;
    spnIntegerFrom: TRzSpinEdit;
    spnIntegerTo: TRzSpinEdit;
    spnCategory: TRzSpinEdit;
    spnLevel: TRzSpinEdit;
    edtDetails: TEdit;
    lkpIconID: TButtonedEdit;
    /// Windows saat dilimi adı (Sql\077); boş = üst kayıttan alınır. Sunucu adı doğrular.
    edtTimeZoneID: TEdit;
    chkStatus: TCheckBox;
    chkIsCommon: TCheckBox;
    chkIsDefault: TCheckBox;
    chkIsSpecial: TCheckBox;
  protected
    function EntityName: string; override;
  end;

implementation

{$R *.dfm}

const
  C_ENTITY_NAME = 'geographics';  // sunucudaki ad (entities uçları)

function TfrmGeographicEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

end.
