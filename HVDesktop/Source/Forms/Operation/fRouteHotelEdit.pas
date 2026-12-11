unit fRouteHotelEdit;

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
  /// [operation].[RouteHotels] giriş formu: güzergahın otel satırı (süre, mesafe, sıra).
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmRouteHotelEdit = class(TfrmEntityEdit)
    lblFieldType: TLabel;
    lblFieldAirportID: TLabel;
    lblFieldHotelID: TLabel;
    lblFieldRouteID: TLabel;
    lblFieldAirport: TLabel;
    lblFieldSubRegionID: TLabel;
    lblFieldRegionID: TLabel;
    lblFieldCityID: TLabel;
    lblFieldOption: TLabel;
    lblFieldTime: TLabel;
    lblFieldMinutes: TLabel;
    lblFieldReturnTime: TLabel;
    lblFieldReturnMinutes: TLabel;
    lblFieldKilometer: TLabel;
    lblFieldReturnKilometer: TLabel;
    lblFieldOrder: TLabel;
    lblFieldReturnOrder: TLabel;
    lblFieldMultiply: TLabel;
    lblFieldAmount: TLabel;
    lblFieldCategory: TLabel;
    lblFieldLevel: TLabel;
    lblFieldReferenceID: TLabel;
    lblFieldCodes: TLabel;
    lblFieldNotes: TLabel;
    spnType: TRzSpinEdit;
    lkpAirportID: TButtonedEdit;
    lkpHotelID: TButtonedEdit;
    lkpRouteID: TButtonedEdit;
    edtAirport: TEdit;
    lkpSubRegionID: TButtonedEdit;
    lkpRegionID: TButtonedEdit;
    lkpCityID: TButtonedEdit;
    spnOption: TRzSpinEdit;
    edtTime: TEdit;
    spnMinutes: TRzSpinEdit;
    edtReturnTime: TEdit;
    spnReturnMinutes: TRzSpinEdit;
    spnKilometer: TRzSpinEdit;
    spnReturnKilometer: TRzSpinEdit;
    spnOrder: TRzSpinEdit;
    spnReturnOrder: TRzSpinEdit;
    numMultiply: TEdit;
    numAmount: TEdit;
    spnCategory: TRzSpinEdit;
    spnLevel: TRzSpinEdit;
    spnReferenceID: TRzSpinEdit;
    edtCodes: TEdit;
    edtDetails: TEdit;
    txtNotes: TMemo;
    chkStatus: TCheckBox;
  strict private
    procedure ApplyRouteRules;
  protected
    function EntityName: string; override;
    procedure LoadData; override;
  end;

implementation

{$R *.dfm}

const
  C_ENTITY_NAME = 'routehotels';  // sunucudaki ad (entities uçları)

function TfrmRouteHotelEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

// Tür, havalimanı, güzergah ve otel yalnızca yeni kayıtta seçilir (sunucu 422). Şehir, bölge ve havalimanı
// kodunu sunucu yazar.
procedure TfrmRouteHotelEdit.ApplyRouteRules;
var
  LIsNew: Boolean;
begin
  LIsNew := RecordID = 0;
  spnType.Enabled        := LIsNew;
  lkpAirportID.Enabled   := LIsNew;
  lkpRouteID.Enabled     := LIsNew;
  lkpHotelID.Enabled     := LIsNew;
  lkpSubRegionID.Enabled := False;
  lkpRegionID.Enabled    := False;
  lkpCityID.Enabled      := False;
  edtAirport.Enabled     := False;
end;

procedure TfrmRouteHotelEdit.LoadData;
begin
  inherited;
  ApplyRouteRules;
end;

end.
