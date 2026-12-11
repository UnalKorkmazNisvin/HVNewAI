unit fRegionEdit;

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
  /// [operation].[Regions] giriş formu: bölgeden bölgeye transfer süresi, mesafe ve sıra.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmRegionEdit = class(TfrmEntityEdit)
    lblFieldCityID: TLabel;
    lblFieldCodes: TLabel;
    lblFieldOption: TLabel;
    lblFieldRegionID: TLabel;
    lblFieldRegionToID: TLabel;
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
    lkpCityID: TButtonedEdit;
    edtCodes: TEdit;
    spnOption: TRzSpinEdit;
    lkpRegionID: TButtonedEdit;
    lkpRegionToID: TButtonedEdit;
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
    procedure ApplyRegionRules;
  protected
    function EntityName: string; override;
    procedure LoadData; override;
  end;

implementation

{$R *.dfm}

const
  C_ENTITY_NAME = 'regions';  // sunucudaki ad (entities uçları)

function TfrmRegionEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

// Kombinasyon (şehir, çıkış ve varış bölgesi) yalnızca yeni kayıtta seçilir; kayıtlı kombinasyonda değiştirilemez
// (sunucu 422). Başka bir kombinasyon için yeni kayıt açılır.
procedure TfrmRegionEdit.ApplyRegionRules;
var
  LIsNew: Boolean;
begin
  LIsNew                 := RecordID = 0;
  lkpCityID.Enabled      := LIsNew;
  lkpRegionID.Enabled    := LIsNew;
  lkpRegionToID.Enabled  := LIsNew;
end;

procedure TfrmRegionEdit.LoadData;
begin
  inherited;
  ApplyRegionRules;
end;

end.
