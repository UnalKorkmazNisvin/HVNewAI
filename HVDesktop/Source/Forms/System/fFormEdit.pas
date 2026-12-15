unit fFormEdit;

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
  fEntityEdit,
  uEditGrid;

type
  /// System > Forms giriş formu: form kaydı ve açtığı ekranın liste tanımı, sütunları, seçenekleri, bağlantıları.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmFormEdit = class(TfrmEntityEdit)
    pgcMain: TPageControl;
    tabGeneral: TTabSheet;
    tabScreen: TTabSheet;
    tabColumns: TTabSheet;
    tabOptions: TTabSheet;
    tabLookups: TTabSheet;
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
    lblFieldScreenEntity: TLabel;
    lblFieldScreenRecordType: TLabel;
    lblFieldDefTypeValue: TLabel;
    lblFieldDefKeyField: TLabel;
    lblFieldDefTitle: TLabel;
    lblFieldDefTypeFilter: TLabel;
    lblFieldDefSideEntity: TLabel;
    lblFieldDefSideTypeValue: TLabel;
    lblFieldDefSideTypeField: TLabel;
    lblFieldDefSideKeyField: TLabel;
    lblFieldDefSideFilterField: TLabel;
    lblFieldDefSideCaptionID: TLabel;
    lblFieldDefSideTitle: TLabel;
    lblFieldDefFilterField: TLabel;
    lblFieldDefFilterCaptionID: TLabel;
    lblFieldDefFilterTitle: TLabel;
    lblFieldDefFilterLabelSet: TLabel;
    lblFieldDefFilterEntity: TLabel;
    lblFieldDefFilterEntityType: TLabel;
    lblFieldDefFilterDefault: TLabel;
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
    edtScreenEntity: TEdit;
    spnScreenRecordType: TRzSpinEdit;
    spnDefTypeValue: TRzSpinEdit;
    edtDefKeyField: TEdit;
    edtDefTitle: TEdit;
    edtDefTypeFilter: TEdit;
    edtDefSideEntity: TEdit;
    spnDefSideTypeValue: TRzSpinEdit;
    edtDefSideTypeField: TEdit;
    edtDefSideKeyField: TEdit;
    edtDefSideFilterField: TEdit;
    spnDefSideCaptionID: TRzSpinEdit;
    edtDefSideTitle: TEdit;
    edtDefFilterField: TEdit;
    spnDefFilterCaptionID: TRzSpinEdit;
    edtDefFilterTitle: TEdit;
    edtDefFilterLabelSet: TEdit;
    edtDefFilterEntity: TEdit;
    spnDefFilterEntityType: TRzSpinEdit;
    spnDefFilterDefault: TRzSpinEdit;
    edtScreenDefJson: TEdit;
    edtColumnsJson: TEdit;
    edtOptionsJson: TEdit;
    edtLookupsJson: TEdit;
    edtScreenSharedBy: TEdit;
    chkStatus: TCheckBox;
    chkIsDefault: TCheckBox;
    chkIsSpecial: TCheckBox;
    chkDefHasLanguage: TCheckBox;
    chkDefHasSubTypes: TCheckBox;
    chkDefServerOrder: TCheckBox;
    chkDefSideFlat: TCheckBox;
    chkDefFilterApplyToSide: TCheckBox;
  strict private
    /// Sütunlar, seçim kutusu seçenekleri ve arama bağlantıları tabloları (ilk yüklemede oluşturulur, forma aittir).
    FColumns: TEditGrid;
    FOptions: TEditGrid;
    FLookups: TEditGrid;
    /// Yüklemedeki liste tanımı ve bağlantılar: değişmedilerse kayıtla gönderilmez.
    FLoadedDefJson: string;
    FLoadedLookupsJson: string;
    function BuildDefJson(out AJson: string): Boolean;
  protected
    function EntityName: string; override;
    procedure LoadData; override;
    function ValidateData(out AMessage: string): Boolean; override;
    procedure CollectData; override;
    procedure ApplyNewDefaults; override;
  end;

implementation

{$R *.dfm}

uses
  System.JSON,
  System.StrUtils,
  uLocalizer;

const
  C_ENTITY_NAME = 'system';  // sunucudaki ad (entities uçları)
  // Yeni form kaydının varsayılan Category değeri: FormTypes setindeki "Module Form" (fSystemEdit ile aynı).
  C_CATEGORY_MODULE_FORM = 21865;
  // Liste tanımı alanlarını taşıyan denetimlerin önekleri: edtDefTitle -> "Title", spnDefTypeValue -> "TypeValue".
  C_DEF_PREFIX_LENGTH = 6;
  // Tabloların JSON alanları (GetSystemItem ColumnsJson / OptionsJson / LookupsJson; sunucudaki SaveScreenDef ve
  // SaveScreenLookups aynı adları okur).
  C_COLUMN_FIELDS: array[0..3] of string = ('FieldName', 'Title', 'Width', 'CaptionID');
  C_COLUMN_NUMBERS: array[0..1] of string = ('Width', 'CaptionID');
  C_OPTION_FIELDS: array[0..2] of string = ('Value', 'CaptionID', 'Text');
  C_OPTION_NUMBERS: array[0..1] of string = ('Value', 'CaptionID');
  C_LOOKUP_FIELDS: array[0..6] of string = ('Field', 'RecordType', 'TargetEntity', 'TargetType', 'FilterField',
    'FilterValue', 'LabelSets');
  C_LOOKUP_NUMBERS: array[0..2] of string = ('RecordType', 'TargetType', 'FilterValue');

function TfrmFormEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

procedure TfrmFormEdit.LoadData;
var
  LMessage: string;
begin
  inherited;
  if FColumns = nil then
  begin
    FColumns := TEditGrid.CreateOn(Self, tabColumns, C_COLUMN_FIELDS,
      [TLocalizer.Text('ScreenEdit.FieldName', 'Field name'), TLocalizer.Text('ScreenEdit.Title', 'Title'),
       TLocalizer.Text('ScreenEdit.Width', 'Width'), TLocalizer.Text('ScreenEdit.CaptionID', 'Caption ID')],
      [160, 200, 70, 90], C_COLUMN_NUMBERS, ControlChanged);
    FOptions := TEditGrid.CreateOn(Self, tabOptions, C_OPTION_FIELDS,
      [TLocalizer.Text('ScreenEdit.Value', 'Value'), TLocalizer.Text('ScreenEdit.CaptionID', 'Caption ID'),
       TLocalizer.Text('ScreenEdit.Text', 'Text')], [90, 90, 250], C_OPTION_NUMBERS, ControlChanged);
    FLookups := TEditGrid.CreateOn(Self, tabLookups, C_LOOKUP_FIELDS,
      [TLocalizer.Text('ScreenEdit.Field', 'Field'), TLocalizer.Text('ScreenEdit.RecordType', 'Record type'),
       TLocalizer.Text('ScreenEdit.TargetEntity', 'Target entity'),
       TLocalizer.Text('ScreenEdit.TargetType', 'Target type'),
       TLocalizer.Text('ScreenEdit.FilterField', 'Filter field'),
       TLocalizer.Text('ScreenEdit.FilterValue', 'Filter value'),
       TLocalizer.Text('ScreenEdit.LabelSets', 'Label sets')],
      [120, 80, 120, 80, 110, 80, 160], C_LOOKUP_NUMBERS, ControlChanged);
  end;
  FColumns.LoadJson(edtColumnsJson.Text);
  FOptions.LoadJson(edtOptionsJson.Text);
  FLookups.LoadJson(edtLookupsJson.Text);
  if not BuildDefJson(FLoadedDefJson) then
    FLoadedDefJson := '';
  if not FLookups.TryGetJson(FLoadedLookupsJson, LMessage) then
    FLoadedLookupsJson := '';
  if Trim(edtScreenSharedBy.Text) <> '' then
    ShowInfo(Format(TLocalizer.Text('FormEdit.SharedDefinition',
      'The list definition of this screen is also used by: %s. Changes apply to those forms too.'),
      [edtScreenSharedBy.Text]));
end;

// Liste tanımı JSON'u: Def önekli denetimler (edtDef*, spnDef*, chkDef*) + Columns + Options. Tablolardan biri
// geçersizse False.
function TfrmFormEdit.BuildDefJson(out AJson: string): Boolean;
var
  LComponent: TComponent;
  LDef: TJSONObject;
  LIndex: Integer;
  LKey: string;
  LMessage: string;
  LText: string;
begin
  AJson  := '';
  Result := (FColumns <> nil) and (FOptions <> nil);
  if not Result then
    Exit;
  LDef := TJSONObject.Create;
  try
    for LIndex := 0 to ComponentCount - 1 do
    begin
      LComponent := Components[LIndex];
      LKey := Copy(LComponent.Name, C_DEF_PREFIX_LENGTH + 1, MaxInt);
      if StartsText('edtDef', LComponent.Name) then
        LDef.AddPair(LKey, Trim(TEdit(LComponent).Text))
      else if StartsText('spnDef', LComponent.Name) then
        LDef.AddPair(LKey, TJSONNumber.Create(Round(TRzSpinEdit(LComponent).Value)))
      else if StartsText('chkDef', LComponent.Name) then
        LDef.AddPair(LKey, TJSONBool.Create(TCheckBox(LComponent).Checked));
    end;
    Result := FColumns.TryGetJson(LText, LMessage);
    if Result then
      LDef.AddPair('Columns', TJSONObject.ParseJSONValue(LText));
    Result := Result and FOptions.TryGetJson(LText, LMessage);
    if Result then
    begin
      LDef.AddPair('Options', TJSONObject.ParseJSONValue(LText));
      AJson := LDef.ToJSON;
    end;
  finally
    LDef.Free;
  end;
end;

function TfrmFormEdit.ValidateData(out AMessage: string): Boolean;
var
  LJson: string;
begin
  Result := inherited ValidateData(AMessage);
  if Result and (FColumns <> nil) then
    Result := FColumns.TryGetJson(LJson, AMessage);
  if Result and (FOptions <> nil) then
    Result := FOptions.TryGetJson(LJson, AMessage);
  if Result and (FLookups <> nil) then
    Result := FLookups.TryGetJson(LJson, AMessage);
end;

// Kaydetmeden önce liste tanımı ve bağlantılar gizli kutulara yazılır; değişmedilerse (ya da ekranın tablosu
// boşsa) boş gider ve sunucu onlara dokunmaz.
procedure TfrmFormEdit.CollectData;
var
  LJson: string;
  LMessage: string;
begin
  edtScreenDefJson.Text := '';
  edtLookupsJson.Text   := '';
  if Trim(edtScreenEntity.Text) <> '' then
  begin
    if BuildDefJson(LJson) and (LJson <> FLoadedDefJson) then
      edtScreenDefJson.Text := LJson;
    if (FLookups <> nil) and FLookups.TryGetJson(LJson, LMessage) and (LJson <> FLoadedLookupsJson) then
      edtLookupsJson.Text := LJson;
  end;
  inherited;
end;

procedure TfrmFormEdit.ApplyNewDefaults;
begin
  lkpCategory.Tag := C_CATEGORY_MODULE_FORM;
end;

end.
