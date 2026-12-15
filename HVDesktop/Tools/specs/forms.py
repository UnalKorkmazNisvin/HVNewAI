# -*- coding: utf-8 -*-
# System > Forms giriş formu: [system].[System] form kaydı (Type 1013) ve açtığı ekranın bütün tanımı tek yerde
# (kullanıcı kararı 15.12.2026; Sql\075). Sekmeler:
#   General        : form kaydının alanları (fSystemEdit ile aynı; Details gizli: ekran JSON'u sunucuda yazılır).
#   Screen         : ekranın tablosu / kayıt türü (Details.screen) ve liste tanımı (Def*: türün kendi tanımı, yoksa
#                    tablonun temel tanımı; DefTypeValue 0 = tablonun bütün türlerinde ortak tanım).
#   Columns, Filter options, Lookups : liste sütunları, seçim kutusu seçenekleri ve tablonun arama bağlantıları
#                    (TEditGrid tabloları).
# Kayıtta: ScreenEntity / ScreenRecordType -> Details.screen; liste tanımı değiştiyse ScreenDefJson (Def* alanları +
# Columns + Options), bağlantılar değiştiyse LookupsJson gider. Ekranın tablosu değişen kayıtta sunucu tanım ve
# bağlantıları yazmaz (form yeniden açılınca yeni tablonunkiler gelir). Tanım başka formlarca da kullanılıyorsa
# (ScreenSharedBy) form açılırken bilgi gösterilir. Yazma yalnızca tam yetkili profile açıktır (sunucu 403).
E, S, L = 'edt', 'spn', 'lkp'
NEG = {'min': -2147483647}
SMALL = {'max': 32767}
SPEC = {
    'unit': 'fFormEdit', 'form': 'frmFormEdit', 'cls': 'TfrmFormEdit',
    'entity': 'system', 'caption': 'Form', 'dir': 'Source/Forms/System',
    'doc': 'System > Forms giriş formu: form kaydı ve açtığı ekranın liste tanımı, sütunları, seçenekleri, bağlantıları.',
    'iuses': ['uEditGrid'],
    'tabs': [
        {'name': 'General', 'caption': 'General', 'cap': 0, 'rows': [
            [(E, 'NameEN', 'Name (English)', 11865, {'span': 2, 'maxlen': 4000}),
             (E, 'NameTR', 'Name (Turkish)', 11866, {'span': 2, 'maxlen': 4000})],
            [(E, 'HintEN', 'Hint (English)', 11145, {'span': 2, 'maxlen': 4000}),
             (E, 'HintTR', 'Hint (Turkish)', 11146, {'span': 2, 'maxlen': 4000})],
            [(E, 'NameUser', 'Name (user language)', 15192, {'span': 2, 'maxlen': 4000}),
             (E, 'HintUser', 'Hint (user language)', 15725, {'span': 2, 'maxlen': 4000})],
            [(S, 'Type', 'Type', 10783, {}),
             (E, 'Code', 'Code', 10615, {'maxlen': 10}),
             (S, 'Group', 'Group', 10031, SMALL),
             (S, 'Lines', 'Lines', 12179, SMALL)],
            [(S, 'Order', 'Order', 11869, SMALL),
             (L, 'Product', 'Product', 11020, {}),
             (L, 'Module', 'Module', 11872, {}),
             (L, 'Category', 'Category', 10910, {})],
            [(L, 'Grants', 'Grants', 20151, {}),
             (L, 'Delete', 'Delete', 10416, {}),
             (L, 'Method', 'Method', 11040, {}),
             (S, 'Upper', 'Upper', 12152, {})],
            [(S, 'Refer', 'Refer', 11449, {}),
             (S, 'TruvaID', 'Truva ID', 22038, {}),
             (S, 'Level', 'Level', 10782, {'max': 255, 'value': 1}),
             (L, 'IconID', 'Icon', 10835, {'tag': 1722})],
            [(E, 'AlterCode', 'Alter code', 19806, {'span': 2, 'maxlen': 40}),
             ('hid', 'Details', '', 0, {})],
        ], 'checks': [
            [('Status', 'Status', 10306, True),
             ('IsDefault', 'Default', 10652, False),
             ('IsSpecial', 'Special', 15240, False)],
        ]},
        {'name': 'Screen', 'caption': 'Screen', 'cap': 0, 'rows': [
            [(E, 'ScreenEntity', 'Screen entity', 17364, {'maxlen': 50}),
             (S, 'ScreenRecordType', 'Record type', 16988, {}),
             (S, 'DefTypeValue', 'Definition type', 0, {}),
             (E, 'DefKeyField', 'Key field', 0, {'maxlen': 50})],
            [(E, 'DefTitle', 'List title', 18045, {'span': 2, 'maxlen': 100}),
             (E, 'DefTypeFilter', 'Type filter field', 0, {'maxlen': 50})],
            [(E, 'DefSideEntity', 'Side entity', 0, {'maxlen': 50}),
             (S, 'DefSideTypeValue', 'Side type', 0, {}),
             (E, 'DefSideTypeField', 'Side type field', 0, {'maxlen': 50}),
             (E, 'DefSideKeyField', 'Side key field', 0, {'maxlen': 50})],
            [(E, 'DefSideFilterField', 'Side filter field', 0, {'maxlen': 50}),
             (S, 'DefSideCaptionID', 'Side caption', 0, {}),
             (E, 'DefSideTitle', 'Side title', 0, {'span': 2, 'maxlen': 100})],
            [(E, 'DefFilterField', 'Filter field', 0, {'maxlen': 50}),
             (S, 'DefFilterCaptionID', 'Filter caption', 0, {}),
             (E, 'DefFilterTitle', 'Filter title', 0, {'span': 2, 'maxlen': 100})],
            [(E, 'DefFilterLabelSet', 'Label set', 0, {'maxlen': 50}),
             (E, 'DefFilterEntity', 'Filter entity', 0, {'maxlen': 50}),
             (S, 'DefFilterEntityType', 'Filter entity type', 0, {}),
             (S, 'DefFilterDefault', 'Default value', 0, NEG)],
            [('hid', 'ScreenDefJson', '', 0, {}),
             ('hid', 'ColumnsJson', '', 0, {}),
             ('hid', 'OptionsJson', '', 0, {}),
             ('hid', 'LookupsJson', '', 0, {}),
             ('hid', 'ScreenSharedBy', '', 0, {})],
        ], 'checks': [
            [('DefHasLanguage', 'Language texts', 0, False),
             ('DefHasSubTypes', 'Sub types', 0, False),
             ('DefServerOrder', 'Server order', 0, False),
             ('DefSideFlat', 'Flat side list', 0, False)],
            [('DefFilterApplyToSide', 'Filter side list', 0, False)],
        ]},
        {'name': 'Columns', 'caption': 'Columns', 'cap': 0, 'rows': [], 'checks': []},
        {'name': 'Options', 'caption': 'Filter options', 'cap': 0, 'rows': [], 'checks': []},
        {'name': 'Lookups', 'caption': 'Lookups', 'cap': 0, 'rows': [], 'checks': []},
    ],
    'private': """  strict private
    /// Sütunlar, seçim kutusu seçenekleri ve arama bağlantıları tabloları (ilk yüklemede oluşturulur, forma aittir).
    FColumns: TEditGrid;
    FOptions: TEditGrid;
    FLookups: TEditGrid;
    /// Yüklemedeki liste tanımı ve bağlantılar: değişmedilerse kayıtla gönderilmez.
    FLoadedDefJson: string;
    FLoadedLookupsJson: string;
    function BuildDefJson(out AJson: string): Boolean;
""",
    'extra_decl': """    procedure LoadData; override;
    function ValidateData(out AMessage: string): Boolean; override;
    procedure CollectData; override;
    procedure ApplyNewDefaults; override;
""",
    'extra_uses': """
uses
  System.JSON,
  System.StrUtils,
  uLocalizer;
""",
    'extra_const': """  // Yeni form kaydının varsayılan Category değeri: FormTypes setindeki "Module Form" (fSystemEdit ile aynı).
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
""",
    'extra_impl': """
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
""",
}
