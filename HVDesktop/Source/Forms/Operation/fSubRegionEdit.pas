unit fSubRegionEdit;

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
  /// [operation].[SubRegions] giriş formu: alt bölgeden alt bölgeye transfer süresi, mesafe ve sıra.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmSubRegionEdit = class(TfrmEntityEdit)
    lblFieldSubRegionFrom: TLabel;
    lblFieldSubRegionTo: TLabel;
    lblFieldRegionID: TLabel;
    lblFieldRegionToID: TLabel;
    lblFieldCityID: TLabel;
    lblFieldCodes: TLabel;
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
    lblFieldOption: TLabel;
    lblFieldNotes: TLabel;
    lkpSubRegionFrom: TButtonedEdit;
    lkpSubRegionTo: TButtonedEdit;
    lkpRegionID: TButtonedEdit;
    lkpRegionToID: TButtonedEdit;
    lkpCityID: TButtonedEdit;
    edtCodes: TEdit;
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
    spnOption: TRzSpinEdit;
    edtDetails: TEdit;
    txtNotes: TMemo;
    chkStatus: TCheckBox;
  strict private
    procedure ApplySubRegionRules;
  protected
    function EntityName: string; override;
    procedure LoadData; override;
  end;

implementation

{$R *.dfm}

const
  C_ENTITY_NAME = 'subregions';  // sunucudaki ad (entities uçları)

function TfrmSubRegionEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

// Kombinasyon (çıkış ve varış alt bölgesi) yalnızca yeni kayıtta seçilir (sunucu 422). Şehir ve bölgeleri sunucu
// alt bölgelerden yazar.
procedure TfrmSubRegionEdit.ApplySubRegionRules;
var
  LIsNew: Boolean;
begin
  LIsNew := RecordID = 0;
  lkpSubRegionFrom.Enabled := LIsNew;
  lkpSubRegionTo.Enabled   := LIsNew;
  lkpRegionID.Enabled      := False;
  lkpRegionToID.Enabled    := False;
  lkpCityID.Enabled        := False;
end;

procedure TfrmSubRegionEdit.LoadData;
begin
  inherited;
  ApplySubRegionRules;
end;

end.
