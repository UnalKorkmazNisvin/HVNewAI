unit fRouteRegionEdit;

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
  /// [operation].[RouteRegions] giriş formu: güzergahın bölge satırı (süre, mesafe, sıra).
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmRouteRegionEdit = class(TfrmEntityEdit)
    lblFieldType: TLabel;
    lblFieldAirportID: TLabel;
    lblFieldRegionID: TLabel;
    lblFieldRouteID: TLabel;
    lblFieldAirport: TLabel;
    lblFieldCityID: TLabel;
    lblFieldOption: TLabel;
    lblFieldReferenceID: TLabel;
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
    lblFieldNotes: TLabel;
    spnType: TRzSpinEdit;
    lkpAirportID: TButtonedEdit;
    lkpRegionID: TButtonedEdit;
    lkpRouteID: TButtonedEdit;
    edtAirport: TEdit;
    lkpCityID: TButtonedEdit;
    spnOption: TRzSpinEdit;
    spnReferenceID: TRzSpinEdit;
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
  C_ENTITY_NAME = 'routeregions';  // sunucudaki ad (entities uçları)

function TfrmRouteRegionEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

// Tür, havalimanı, güzergah ve bölge yalnızca yeni kayıtta seçilir (sunucu 422). Şehir, bölge ve havalimanı
// kodunu sunucu yazar.
procedure TfrmRouteRegionEdit.ApplyRouteRules;
var
  LIsNew: Boolean;
begin
  LIsNew := RecordID = 0;
  spnType.Enabled      := LIsNew;
  lkpAirportID.Enabled := LIsNew;
  lkpRouteID.Enabled   := LIsNew;
  lkpRegionID.Enabled  := LIsNew;
  lkpCityID.Enabled    := False;
  edtAirport.Enabled   := False;
end;

procedure TfrmRouteRegionEdit.LoadData;
begin
  inherited;
  ApplyRouteRules;
end;

end.
