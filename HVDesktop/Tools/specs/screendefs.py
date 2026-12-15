# -*- coding: utf-8 -*-
# [system].[ScreenDefs] giriş formu: liste ekranı tanımı (Ö3, Sql\073; 14.12.2026). Yazma yalnızca tam yetkili
# profile açıktır (sunucu 403). Sekmeler: Genel, Sol liste (Side*), Seçim kutusu (Filter*), Sütunlar, Seçenekler.
# Sütunlar ve seçim kutusu seçenekleri düzenlenebilir tablolardır (TEditGrid, uEditGrid; ilk yüklemede oluşturulur). Kayıtla
# gizli edtColumnsJson / edtOptionsJson kutularında JSON olarak gidip gelir (yordam @ColumnsJson / @OptionsJson;
# sıra = tablodaki sıra). Form numarası System > Forms kayıtlarından seçilir (screendefs.FormID -> system 1013).
E, S, L = 'edt', 'spn', 'lkp'
NEG = {'min': -2147483647}
SPEC = {
    'unit': 'fScreenDefEdit', 'form': 'frmScreenDefEdit', 'cls': 'TfrmScreenDefEdit',
    'entity': 'screendefs', 'caption': 'Screen', 'dir': 'Source/Forms/System',
    'doc': '[system].[ScreenDefs] giriş formu: liste ekranı tanımı, sütunları ve seçim kutusu seçenekleri.',
    'iuses': ['uEditGrid'],
    'tabs': [
        {'name': 'General', 'caption': 'General', 'cap': 0, 'rows': [
            [(E, 'Entity', 'Entity', 17364, {'maxlen': 50}),
             (S, 'TypeValue', 'Type', 16988, {}),
             (E, 'Title', 'Title', 18045, {'span': 2, 'maxlen': 100})],
            [(L, 'FormID', 'Form', 12540, {'span': 2}),
             (E, 'KeyField', 'Key field', 0, {'maxlen': 50}),
             (E, 'TypeFilter', 'Type filter field', 0, {'maxlen': 50})],
            [('hid', 'ColumnsJson', '', 0, {}),
             ('hid', 'OptionsJson', '', 0, {})],
        ], 'checks': [
            [('HasLanguage', 'Language texts', 0, False),
             ('HasSubTypes', 'Sub types', 0, False),
             ('ServerOrder', 'Server order', 0, False)],
        ]},
        {'name': 'Side', 'caption': 'Side list', 'cap': 0, 'rows': [
            [(E, 'SideEntity', 'Side entity', 0, {'maxlen': 50}),
             (S, 'SideTypeValue', 'Side type', 0, {}),
             (E, 'SideTypeField', 'Side type field', 0, {'maxlen': 50}),
             (E, 'SideKeyField', 'Side key field', 0, {'maxlen': 50})],
            [(E, 'SideFilterField', 'Side filter field', 0, {'maxlen': 50}),
             (S, 'SideCaptionID', 'Side caption', 0, {}),
             (E, 'SideTitle', 'Side title', 0, {'span': 2, 'maxlen': 100})],
        ], 'checks': [
            [('SideFlat', 'Flat list', 0, False)],
        ]},
        {'name': 'Filter', 'caption': 'Filter', 'cap': 0, 'rows': [
            [(E, 'FilterField', 'Filter field', 0, {'maxlen': 50}),
             (S, 'FilterCaptionID', 'Filter caption', 0, {}),
             (E, 'FilterTitle', 'Filter title', 0, {'span': 2, 'maxlen': 100})],
            [(E, 'FilterLabelSet', 'Label set', 0, {'maxlen': 50}),
             (E, 'FilterEntity', 'Filter entity', 0, {'maxlen': 50}),
             (S, 'FilterEntityType', 'Filter entity type', 0, {}),
             (S, 'FilterDefault', 'Default value', 0, NEG)],
        ], 'checks': [
            [('FilterApplyToSide', 'Apply to side list', 0, False)],
        ]},
        {'name': 'Columns', 'caption': 'Columns', 'cap': 0, 'rows': [], 'checks': []},
        {'name': 'Options', 'caption': 'Filter options', 'cap': 0, 'rows': [], 'checks': []},
    ],
    'private': """  strict private
    /// Sütunlar ve seçim kutusu seçenekleri tabloları (sekmelere gömülü; ilk yüklemede oluşturulur, forma aittir).
    FColumns: TEditGrid;
    FOptions: TEditGrid;
""",
    'extra_decl': """    procedure LoadData; override;
    function ValidateData(out AMessage: string): Boolean; override;
    procedure CollectData; override;
""",
    'extra_uses': """
uses
  uLocalizer;
""",
    'extra_const': """  // Tabloların JSON alanları (yordamdaki @ColumnsJson / @OptionsJson; GetScreenDefItem ColumnsJson / OptionsJson)
  C_COLUMN_FIELDS: array[0..3] of string = ('FieldName', 'Title', 'Width', 'CaptionID');
  C_COLUMN_NUMBERS: array[0..1] of string = ('Width', 'CaptionID');
  C_OPTION_FIELDS: array[0..2] of string = ('Value', 'CaptionID', 'Text');
  C_OPTION_NUMBERS: array[0..1] of string = ('Value', 'CaptionID');
""",
    'extra_impl': """
procedure TfrmScreenDefEdit.LoadData;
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
  end;
  FColumns.LoadJson(edtColumnsJson.Text);
  FOptions.LoadJson(edtOptionsJson.Text);
end;

function TfrmScreenDefEdit.ValidateData(out AMessage: string): Boolean;
var
  LJson: string;
begin
  Result := inherited ValidateData(AMessage);
  if Result and (FColumns <> nil) then
  begin
    Result := FColumns.TryGetJson(LJson, AMessage);
    if Result and FColumns.IsEmpty then
    begin
      AMessage := TLocalizer.Text('ScreenEdit.NoColumns', 'At least one column is required.');
      FColumns.Activate;
      Result := False;
    end;
  end;
  if Result and (FOptions <> nil) then
    Result := FOptions.TryGetJson(LJson, AMessage);
end;

// Kaydetmeden önce tablolar JSON olarak gizli kutulara yazılır; kayıtla birlikte gider.
procedure TfrmScreenDefEdit.CollectData;
var
  LJson: string;
  LMessage: string;
begin
  if (FColumns <> nil) and FColumns.TryGetJson(LJson, LMessage) then
    edtColumnsJson.Text := LJson;
  if (FOptions <> nil) and FOptions.TryGetJson(LJson, LMessage) then
    edtOptionsJson.Text := LJson;
  inherited;
end;
""",
}
