unit fCommonEdit;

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
  /// [system].[Commons] giriş formu. Formun Tag değeri FormID'dir (11221): başlık ve yetki ondan gelir.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, chkStatus -> Status). Yeni bir alan eklemek için forma
  /// aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Tablo türle alt tanımlara ayrılır; alt tanımdan açıldığında tür alanı sabittir ve form numarası
  /// (Tag) o alt tanımınki olur (bkz. TfrmEntityEdit.EditRecord).
  TfrmCommonEdit = class(TfrmEntityEdit)
    lblFieldNameEN: TLabel;
    lblFieldNameTR: TLabel;
    lblFieldHintEN: TLabel;
    lblFieldHintTR: TLabel;
    lblFieldNameUser: TLabel;
    lblFieldHintUser: TLabel;
    lblFieldCommonType: TLabel;
    lblFieldCommonCode: TLabel;
    lblFieldGroup: TLabel;
    lblFieldLines: TLabel;
    lblFieldOrder: TLabel;
    lblFieldTruvaID: TLabel;
    lblFieldReferenceID: TLabel;
    lblFieldOptionsID: TLabel;
    lblFieldGroupCode: TLabel;
    lblFieldAlterCode: TLabel;
    lblFieldDateFrom: TLabel;
    lblFieldDateTo: TLabel;
    lblFieldCommonFloat: TLabel;
    lblFieldCommonInt: TLabel;
    lblFieldCategory: TLabel;
    lblFieldLevel: TLabel;
    lblFieldCommonDetails: TLabel;
    lblFieldIconID: TLabel;
    edtNameEN: TEdit;
    edtNameTR: TEdit;
    edtHintEN: TEdit;
    edtHintTR: TEdit;
    edtNameUser: TEdit;
    edtHintUser: TEdit;
    spnCommonType: TRzSpinEdit;
    edtCommonCode: TEdit;
    spnGroup: TRzSpinEdit;
    spnLines: TRzSpinEdit;
    spnOrder: TRzSpinEdit;
    spnTruvaID: TRzSpinEdit;
    spnReferenceID: TRzSpinEdit;
    spnOptionsID: TRzSpinEdit;
    edtGroupCode: TEdit;
    edtAlterCode: TEdit;
    dtpDateFrom: TDateTimePicker;
    dtpDateTo: TDateTimePicker;
    numCommonFloat: TEdit;
    spnCommonInt: TRzSpinEdit;
    spnCategory: TRzSpinEdit;
    spnLevel: TRzSpinEdit;
    edtCommonDetails: TEdit;
    lkpIconID: TButtonedEdit;
    chkStatus: TCheckBox;
    chkIsGroup: TCheckBox;
    chkIsDefault: TCheckBox;
    chkIsSpecial: TCheckBox;
  protected
    function EntityName: string; override;
  end;

implementation

{$R *.dfm}

const
  C_ENTITY_NAME = 'commons';  // sunucudaki ad (entities uçları)

function TfrmCommonEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

end.
