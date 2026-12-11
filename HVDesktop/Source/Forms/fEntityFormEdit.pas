unit fEntityFormEdit;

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
  /// [system].[EntityForms] giriş formu. Formun Tag değeri FormID'dir (11302): başlık ve yetki ondan gelir.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, chkStatus -> Status). Yeni bir alan eklemek için forma
  /// aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Satır: tablo + tür -> form numarası (yetki ve başlık), menüdeki yeri (Parent) ve menü grubu
  /// (SubGroup). Type = 0 tablonun genel satırıdır. Form numarası 0 ise tablonun genel numarası geçerlidir.
  TfrmEntityFormEdit = class(TfrmEntityEdit)
    lblFieldEntity: TLabel;
    lblFieldTitle: TLabel;
    lblFieldType: TLabel;
    lblFieldFormID: TLabel;
    lblFieldOrder: TLabel;
    lblFieldParent: TLabel;
    lblFieldSubGroup: TLabel;
    edtEntity: TEdit;
    edtTitle: TEdit;
    spnType: TRzSpinEdit;
    spnFormID: TRzSpinEdit;
    spnOrder: TRzSpinEdit;
    edtParent: TEdit;
    edtSubGroup: TEdit;
  protected
    function EntityName: string; override;
  end;

implementation

{$R *.dfm}

const
  C_ENTITY_NAME = 'entityforms';  // sunucudaki ad (entities uçları)

function TfrmEntityFormEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

end.
