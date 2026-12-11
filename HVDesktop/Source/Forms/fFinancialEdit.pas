unit fFinancialEdit;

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
  /// [system].[Financials] giriş formu. Formun Tag değeri FormID'dir (11214): başlık ve yetki ondan gelir.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, chkStatus -> Status). Yeni bir alan eklemek için forma
  /// aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Tablo türle alt tanımlara ayrılır; alt tanımdan açıldığında tür alanı sabittir ve form numarası
  /// (Tag) o alt tanımınki olur (bkz. TfrmEntityEdit.EditRecord).
  TfrmFinancialEdit = class(TfrmEntityEdit)
    lblFieldNameEN: TLabel;
    lblFieldNameTR: TLabel;
    lblFieldHintEN: TLabel;
    lblFieldHintTR: TLabel;
    lblFieldNameUser: TLabel;
    lblFieldHintUser: TLabel;
    lblFieldFinancialType: TLabel;
    lblFieldFinancialCode: TLabel;
    lblFieldGroup: TLabel;
    lblFieldOrder: TLabel;
    lblFieldIsoAlpha2Code: TLabel;
    lblFieldIsoAlpha3Code: TLabel;
    lblFieldIsoNumericCode: TLabel;
    lblFieldDecimals: TLabel;
    lblFieldTruvaID: TLabel;
    lblFieldReferenceID: TLabel;
    lblFieldOptionsID: TLabel;
    lblFieldIconID: TLabel;
    lblFieldGroupCode: TLabel;
    lblFieldAlterCode: TLabel;
    lblFieldFloatFrom: TLabel;
    lblFieldFloatTo: TLabel;
    lblFieldIntegerFrom: TLabel;
    lblFieldIntegerTo: TLabel;
    lblFieldCategory: TLabel;
    lblFieldLevel: TLabel;
    lblFieldDetails: TLabel;
    edtNameEN: TEdit;
    edtNameTR: TEdit;
    edtHintEN: TEdit;
    edtHintTR: TEdit;
    edtNameUser: TEdit;
    edtHintUser: TEdit;
    spnFinancialType: TRzSpinEdit;
    edtFinancialCode: TEdit;
    spnGroup: TRzSpinEdit;
    spnOrder: TRzSpinEdit;
    edtIsoAlpha2Code: TEdit;
    edtIsoAlpha3Code: TEdit;
    spnIsoNumericCode: TRzSpinEdit;
    spnDecimals: TRzSpinEdit;
    spnTruvaID: TRzSpinEdit;
    spnReferenceID: TRzSpinEdit;
    spnOptionsID: TRzSpinEdit;
    lkpIconID: TButtonedEdit;
    edtGroupCode: TEdit;
    edtAlterCode: TEdit;
    numFloatFrom: TEdit;
    numFloatTo: TEdit;
    spnIntegerFrom: TRzSpinEdit;
    spnIntegerTo: TRzSpinEdit;
    spnCategory: TRzSpinEdit;
    spnLevel: TRzSpinEdit;
    edtDetails: TEdit;
    chkStatus: TCheckBox;
    chkIsCommon: TCheckBox;
    chkIsDefault: TCheckBox;
    chkIsSpecial: TCheckBox;
  protected
    function EntityName: string; override;
  end;

implementation

{$R *.dfm}

const
  C_ENTITY_NAME = 'financials';  // sunucudaki ad (entities uçları)

function TfrmFinancialEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

end.
