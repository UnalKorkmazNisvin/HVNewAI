unit fUserEdit;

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
  uEntityLookups,
  fBaseEdit,
  fEntityEdit;

type
  /// [system].[Users] giriş formu. Formun Tag değeri FormID'dir (10475): başlık ve yetki ondan gelir.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, chkStatus -> Status). Yeni bir alan eklemek için forma
  /// aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Parola: edtPassword doluysa sunucu parolayı hash'ler ve kullanıcı ilk girişinde değiştirmek zorunda
  /// kalır; boş bırakılırsa parolaya dokunulmaz. Kayıt açıldığında parola alanı her zaman boştur.
  TfrmUserEdit = class(TfrmEntityEdit)
    lblFieldFirstName: TLabel;
    lblFieldLastName: TLabel;
    lblFieldFullName: TLabel;
    lblFieldLoginName: TLabel;
    lblFieldPassword: TLabel;
    lblFieldEmailAddress: TLabel;
    lblFieldUserType: TLabel;
    lblFieldLevelID: TLabel;
    lblFieldProfileID: TLabel;
    lblFieldManagerID: TLabel;
    lblFieldDepartmentID: TLabel;
    lblFieldLanguageID: TLabel;
    lblFieldTruvaID: TLabel;
    lblFieldEmployeeID: TLabel;
    lblFieldHireDate: TLabel;
    lblFieldBirthDate: TLabel;
    lblFieldGender: TLabel;
    lblFieldMaritalStatus: TLabel;
    lblFieldLanguageCode: TLabel;
    lblFieldPhoneNumber: TLabel;
    lblFieldTitle: TLabel;
    lblFieldPersonIdCode: TLabel;
    lblFieldUserIDCode: TLabel;
    lblFieldTerminalName: TLabel;
    lblFieldContactName: TLabel;
    lblFieldContactPhone: TLabel;
    lblFieldLanguages: TLabel;
    lblFieldTheme: TLabel;
    lblFieldCategory: TLabel;
    lblFieldLevel: TLabel;
    lblFieldNotes: TLabel;
    lblFieldDetails: TLabel;
    lblFieldGrants: TLabel;
    lblFieldIconID: TLabel;
    edtFirstName: TEdit;
    edtLastName: TEdit;
    edtFullName: TEdit;
    edtLoginName: TEdit;
    edtPassword: TEdit;
    edtEmailAddress: TEdit;
    spnUserType: TRzSpinEdit;
    spnLevelID: TRzSpinEdit;
    lkpProfileID: TButtonedEdit;
    lkpManagerID: TButtonedEdit;
    lkpDepartmentID: TButtonedEdit;
    lkpLanguageID: TButtonedEdit;
    spnTruvaID: TRzSpinEdit;
    spnEmployeeID: TRzSpinEdit;
    dtpHireDate: TDateTimePicker;
    dtpBirthDate: TDateTimePicker;
    edtGender: TEdit;
    edtMaritalStatus: TEdit;
    edtLanguageCode: TEdit;
    edtPhoneNumber: TEdit;
    edtTitle: TEdit;
    edtPersonIdCode: TEdit;
    edtUserIDCode: TEdit;
    edtTerminalName: TEdit;
    edtContactName: TEdit;
    edtContactPhone: TEdit;
    edtLanguages: TEdit;
    edtTheme: TEdit;
    spnCategory: TRzSpinEdit;
    spnLevel: TRzSpinEdit;
    edtNotes: TEdit;
    edtDetails: TEdit;
    edtGrants: TEdit;
    lkpIconID: TButtonedEdit;
    chkStatus: TCheckBox;
    chkIsBlackList: TCheckBox;
    chkIsExternal: TCheckBox;
    chkIsSpecial: TCheckBox;
    chkIsDefault: TCheckBox;
  protected
    function EntityName: string; override;
    procedure LookupSelected(const AField: string; const ARow: TEntityLookupRow); override;
  end;

implementation

{$R *.dfm}

const
  C_ENTITY_NAME    = 'users';  // sunucudaki ad (entities uçları)
  C_FIELD_LANGUAGE = 'LanguageID';

function TfrmUserEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

// Dil seçilince dil kodu kutusu seçilen dilin kodunu gösterir. Kutu salt okunurdur: kodu sunucu da
// dil kaydından alır ([system].[CrudUsers]); buradaki değer yalnızca gösterim içindir.
procedure TfrmUserEdit.LookupSelected(const AField: string; const ARow: TEntityLookupRow);
begin
  if SameText(AField, C_FIELD_LANGUAGE) and (ARow.ID > 0) then
    edtLanguageCode.Text := UpperCase(ARow.Code);
end;

end.
