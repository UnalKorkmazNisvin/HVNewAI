unit fDefaultEdit;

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
  /// [operation].[Defaults] giriş formu: havalimanı / transfer şirketi bazında geliş ve dönüş varsayılanları.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmDefaultEdit = class(TfrmEntityEdit)
    lblFieldAirportID: TLabel;
    lblFieldCompanyID: TLabel;
    lblFieldOrder: TLabel;
    lblFieldParamID: TLabel;
    lblFieldCategory: TLabel;
    lblFieldLevel: TLabel;
    lblFieldTimeArrival: TLabel;
    lblFieldMinuteArrival: TLabel;
    lblFieldCodeArrival: TLabel;
    lblFieldStatusArrival: TLabel;
    lblFieldTimeDeparture: TLabel;
    lblFieldMinuteDeparture: TLabel;
    lblFieldCodeDeparture: TLabel;
    lblFieldStatusDeparture: TLabel;
    lblFieldNotes: TLabel;
    lkpAirportID: TButtonedEdit;
    lkpCompanyID: TButtonedEdit;
    spnOrder: TRzSpinEdit;
    spnParamID: TRzSpinEdit;
    spnCategory: TRzSpinEdit;
    spnLevel: TRzSpinEdit;
    edtTimeArrival: TEdit;
    spnMinuteArrival: TRzSpinEdit;
    edtCodeArrival: TEdit;
    spnStatusArrival: TRzSpinEdit;
    edtTimeDeparture: TEdit;
    spnMinuteDeparture: TRzSpinEdit;
    edtCodeDeparture: TEdit;
    spnStatusDeparture: TRzSpinEdit;
    edtDetails: TEdit;
    txtNotes: TMemo;
    chkStatus: TCheckBox;
  protected
    function EntityName: string; override;
  end;

implementation

{$R *.dfm}

const
  C_ENTITY_NAME = 'defaults';  // sunucudaki ad (entities uçları)

function TfrmDefaultEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

end.
