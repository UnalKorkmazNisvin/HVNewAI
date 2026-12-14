unit fScreenPageEdit;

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
  /// [system].[ScreenPages] giriş formu: form numarası -> ekran (tablo + kayıt türü).
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmScreenPageEdit = class(TfrmEntityEdit)
    lblFieldFormID: TLabel;
    lblFieldEntity: TLabel;
    lblFieldRecordType: TLabel;
    lkpFormID: TButtonedEdit;
    edtEntity: TEdit;
    spnRecordType: TRzSpinEdit;
  protected
    function EntityName: string; override;
  end;

implementation

{$R *.dfm}

const
  C_ENTITY_NAME = 'screenpages';  // sunucudaki ad (entities uçları)

function TfrmScreenPageEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

end.
