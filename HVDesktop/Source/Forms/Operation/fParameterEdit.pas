unit fParameterEdit;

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
  /// [operation].[Parameters] giriş formu: havalimanı / transfer şirketi bazında operasyon ayarları.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmParameterEdit = class(TfrmEntityEdit)
    lblFieldAirportID: TLabel;
    lblFieldCompanyID: TLabel;
    lblFieldMeetMinuteArrival: TLabel;
    lblFieldMeetMinuteDeparture: TLabel;
    lblFieldDayChangeMinuteArrival: TLabel;
    lblFieldDayChangeMinuteDeparture: TLabel;
    lblFieldFlightMinuteArrival: TLabel;
    lblFieldFlightMinuteDeparture: TLabel;
    lblFieldHotelMinuteArrival: TLabel;
    lblFieldHotelMinuteDeparture: TLabel;
    lblFieldHotelCountArrival: TLabel;
    lblFieldHotelCountDeparture: TLabel;
    lblFieldFlightCountArrival: TLabel;
    lblFieldFlightCountDeparture: TLabel;
    lblFieldCategory: TLabel;
    lblFieldLevel: TLabel;
    lblFieldNotes: TLabel;
    lkpAirportID: TButtonedEdit;
    lkpCompanyID: TButtonedEdit;
    spnMeetMinuteArrival: TRzSpinEdit;
    spnMeetMinuteDeparture: TRzSpinEdit;
    spnDayChangeMinuteArrival: TRzSpinEdit;
    spnDayChangeMinuteDeparture: TRzSpinEdit;
    spnFlightMinuteArrival: TRzSpinEdit;
    spnFlightMinuteDeparture: TRzSpinEdit;
    spnHotelMinuteArrival: TRzSpinEdit;
    spnHotelMinuteDeparture: TRzSpinEdit;
    spnHotelCountArrival: TRzSpinEdit;
    spnHotelCountDeparture: TRzSpinEdit;
    spnFlightCountArrival: TRzSpinEdit;
    spnFlightCountDeparture: TRzSpinEdit;
    spnCategory: TRzSpinEdit;
    spnLevel: TRzSpinEdit;
    edtDetails: TEdit;
    txtNotes: TMemo;
    chkStatus: TCheckBox;
  protected
    function EntityName: string; override;
  end;

implementation

{$R *.dfm}

const
  C_ENTITY_NAME = 'parameters';  // sunucudaki ad (entities uçları)

function TfrmParameterEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

end.
