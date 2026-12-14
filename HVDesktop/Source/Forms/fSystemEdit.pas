unit fSystemEdit;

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
  /// [system].[System] giriş formu. Formun Tag değeri FormID'dir (11302): başlık ve yetki ondan gelir.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, chkStatus -> Status). Yeni bir alan eklemek için forma
  /// aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Tablo türle alt tanımlara ayrılır; alt tanımdan açıldığında tür alanı sabittir ve form numarası
  /// (Tag) o alt tanımınki olur (bkz. TfrmEntityEdit.EditRecord).
  TfrmSystemEdit = class(TfrmEntityEdit)
    lblFieldNameEN: TLabel;
    lblFieldNameTR: TLabel;
    lblFieldHintEN: TLabel;
    lblFieldHintTR: TLabel;
    lblFieldNameUser: TLabel;
    lblFieldHintUser: TLabel;
    lblFieldType: TLabel;
    lblFieldCode: TLabel;
    lblFieldGroup: TLabel;
    lblFieldLines: TLabel;
    lblFieldOrder: TLabel;
    lblFieldProduct: TLabel;
    lblFieldModule: TLabel;
    lblFieldCategory: TLabel;
    lblFieldGrants: TLabel;
    lblFieldDelete: TLabel;
    lblFieldMethod: TLabel;
    lblFieldUpper: TLabel;
    lblFieldRefer: TLabel;
    lblFieldTruvaID: TLabel;
    lblFieldLevel: TLabel;
    lblFieldIconID: TLabel;
    lblFieldAlterCode: TLabel;
    lblFieldDetails: TLabel;
    edtNameEN: TEdit;
    edtNameTR: TEdit;
    edtHintEN: TEdit;
    edtHintTR: TEdit;
    edtNameUser: TEdit;
    edtHintUser: TEdit;
    spnType: TRzSpinEdit;
    edtCode: TEdit;
    spnGroup: TRzSpinEdit;
    spnLines: TRzSpinEdit;
    spnOrder: TRzSpinEdit;
    lkpProduct: TButtonedEdit;
    lkpModule: TButtonedEdit;
    lkpCategory: TButtonedEdit;
    lkpGrants: TButtonedEdit;
    lkpDelete: TButtonedEdit;
    lkpMethod: TButtonedEdit;
    spnUpper: TRzSpinEdit;
    spnRefer: TRzSpinEdit;
    spnTruvaID: TRzSpinEdit;
    spnLevel: TRzSpinEdit;
    lkpIconID: TButtonedEdit;
    edtAlterCode: TEdit;
    edtDetails: TEdit;
    chkStatus: TCheckBox;
    chkIsDefault: TCheckBox;
    chkIsSpecial: TCheckBox;
    lblFieldScreenEntity: TLabel;
    lblFieldScreenRecordType: TLabel;
    edtScreenEntity: TEdit;
    spnScreenRecordType: TRzSpinEdit;
  strict private
    /// Ekran satırı gizliyken altındaki onay kutuları satır yüksekliği kadar yukarı alınmıştır.
    FScreenRowHidden: Boolean;
    procedure ShowScreenRow(AVisible: Boolean);
  protected
    function EntityName: string; override;
    procedure ApplyNewDefaults; override;
    procedure LoadData; override;
  end;

implementation

{$R *.dfm}

const
  C_ENTITY_NAME = 'system';  // sunucudaki ad (entities uçları)
  // Kayıt türleri ([system].[System].[Type])
  C_TYPE_MODULE = 1012;
  C_TYPE_FORM   = 1013;
  C_TYPE_REPORT = 1014;
  // Yeni kaydın varsayılan Category değerleri: ModuleTypes setindeki "Main Module", FormTypes setindeki
  // "Module Form".
  C_CATEGORY_MAIN_MODULE = 21870;
  C_CATEGORY_MODULE_FORM = 21865;

function TfrmSystemEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

// Yeni kaydın varsayılan Category değeri türe göre değişir: Modules'ta "Main Module", Forms ve Reports'ta
// "Module Form"; diğer türlerde (Products, Profiles) boş (0), kullanıcı seçer.
procedure TfrmSystemEdit.ApplyNewDefaults;
var
  LType: Integer;
begin
  LType := Round(spnType.Value);
  if LType = C_TYPE_MODULE then
    lkpCategory.Tag := C_CATEGORY_MAIN_MODULE
  else if (LType = C_TYPE_FORM) or (LType = C_TYPE_REPORT) then
    lkpCategory.Tag := C_CATEGORY_MODULE_FORM
  else
    lkpCategory.Tag := 0;
end;

// Ekran alanları (ScreenEntity / ScreenRecordType -> [system].[ScreenPages], Sql\074) yalnızca form kayıtlarında
// görünür. Sunucu diğer türlerde bu alanları dikkate almaz; ekranı değiştirmek tam yetkili profile açıktır.
procedure TfrmSystemEdit.LoadData;
begin
  inherited;
  ShowScreenRow(Round(spnType.Value) = C_TYPE_FORM);
end;

procedure TfrmSystemEdit.ShowScreenRow(AVisible: Boolean);
var
  LShift: Integer;
begin
  if AVisible = not FScreenRowHidden then
    Exit;
  lblFieldScreenEntity.Visible     := AVisible;
  lblFieldScreenRecordType.Visible := AVisible;
  edtScreenEntity.Visible          := AVisible;
  spnScreenRecordType.Visible      := AVisible;
  // Satır yüksekliği: ekran satırı ile bir önceki satırın (AlterCode / Details) etiketleri arası (ölçekli).
  LShift := lblFieldScreenEntity.Top - lblFieldAlterCode.Top;
  if AVisible then
    LShift := -LShift;
  chkStatus.Top    := chkStatus.Top - LShift;
  chkIsDefault.Top := chkIsDefault.Top - LShift;
  chkIsSpecial.Top := chkIsSpecial.Top - LShift;
  FScreenRowHidden := not AVisible;
end;

end.
