unit fScreenLookupEdit;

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
  /// [system].[ScreenLookups] giriş formu: numara alanının seçileceği tablo / tür ya da seçim listeleri.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmScreenLookupEdit = class(TfrmEntityEdit)
    lblFieldEntity: TLabel;
    lblFieldField: TLabel;
    lblFieldRecordType: TLabel;
    lblFieldTargetEntity: TLabel;
    lblFieldTargetType: TLabel;
    lblFieldFilterField: TLabel;
    lblFieldFilterValue: TLabel;
    lblFieldLabelSets: TLabel;
    lblFieldFormID: TLabel;
    edtEntity: TEdit;
    edtField: TEdit;
    spnRecordType: TRzSpinEdit;
    edtTargetEntity: TEdit;
    spnTargetType: TRzSpinEdit;
    edtFilterField: TEdit;
    spnFilterValue: TRzSpinEdit;
    edtLabelSets: TEdit;
    lkpFormID: TButtonedEdit;
  protected
    function EntityName: string; override;
  end;

implementation

{$R *.dfm}

const
  C_ENTITY_NAME = 'screenlookups';  // sunucudaki ad (entities uçları)

function TfrmScreenLookupEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

end.
