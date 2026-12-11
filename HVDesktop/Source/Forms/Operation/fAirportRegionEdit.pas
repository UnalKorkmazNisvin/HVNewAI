unit fAirportRegionEdit;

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
  /// [operation].[AirportRegions] giriş formu: havalimanından bölgeye süre, mesafe, sıra ve zon.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmAirportRegionEdit = class(TfrmEntityEdit)
    lblFieldAirportID: TLabel;
    lblFieldRegionID: TLabel;
    lblFieldCityID: TLabel;
    lblFieldZoneID: TLabel;
    lblFieldZone: TLabel;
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
    lblFieldNotes: TLabel;
    lkpAirportID: TButtonedEdit;
    lkpRegionID: TButtonedEdit;
    lkpCityID: TButtonedEdit;
    spnZoneID: TRzSpinEdit;
    spnZone: TRzSpinEdit;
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
    edtDetails: TEdit;
    txtNotes: TMemo;
    chkStatus: TCheckBox;
  strict private
    procedure ApplyAirportRegionRules;
  protected
    function EntityName: string; override;
    procedure LoadData; override;
  end;

implementation

{$R *.dfm}

const
  C_ENTITY_NAME = 'airportregions';  // sunucudaki ad (entities uçları)

function TfrmAirportRegionEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

// Havalimanı ve bölge yalnızca yeni kayıtta seçilir (sunucu 422); şehri sunucu bölgeden yazar.
procedure TfrmAirportRegionEdit.ApplyAirportRegionRules;
var
  LIsNew: Boolean;
begin
  LIsNew := RecordID = 0;
  lkpAirportID.Enabled := LIsNew;
  lkpRegionID.Enabled  := LIsNew;
  lkpCityID.Enabled    := False;
end;

procedure TfrmAirportRegionEdit.LoadData;
begin
  inherited;
  ApplyAirportRegionRules;
end;

end.
