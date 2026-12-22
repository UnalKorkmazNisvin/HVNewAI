unit TestMobileCatalog;

interface

uses
  DUnitX.TestFramework;

type
  /// uMobileCatalog ve uMobileRecordForm (mobil istemci): menü kataloğu, genel liste ve kayıt formu kuralları.
  [TestFixture]
  TMobileCatalogTests = class
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Modules_SubModulesAreGroupedUnderMainModule;
    [Test]
    procedure Modules_WithoutOpenableForm_AreDisabled;
    [Test]
    procedure ModuleItems_HeaderFormGroupsFollowingForms;
    [Test]
    procedure ResolveFormScreen_ListCustomAndNone;
    [Test]
    procedure Lookup_TypedRowWinsOverGeneralRow;
    [Test]
    procedure Filter_InitialValue;
    [Test]
    procedure FieldLabel_SplitsWordsAndLanguages;
    [Test]
    procedure Fields_NamesFirst_StatusLast_HiddenSkipped;
    [Test]
    procedure Fields_TypeFieldOfSubDefinition_IsReadOnly;
    [Test]
    procedure Validate_RequiredNumberAndDate;
    [Test]
    procedure SaveBody_KeepsUnshownFieldsAndRowVersion;
    [Test]
    procedure Rows_TitleDetailAndSearch;
    [Test]
    procedure LookupOptions_OnlyActiveRows;
    [Test]
    procedure LabelSets_ItemsOfSeveralSets;
    [Test]
    procedure UiTexts_LabelsBeforeMessages_ByEnglishText;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  uUserGrants,
  uMobileCatalog,
  uMobileRecordForm;

const
  // Ana modül 100 (alt modülleri 101, 102), tek başına modül 200. Formlar: 1001 başlık (Order 0) + 1002, 1003;
  // 1004 tek başına sayfa. 2001 modül 200'ün formu (yetkisiz).
  C_SYSTEM_JSON =
    '{"items":[' +
    '{"SystemID":100,"Type":1012,"Module":0,"Order":1,"NameEN":"Definitions","Status":1},' +
    '{"SystemID":101,"Type":1012,"Module":100,"Order":1,"NameEN":"Hotels","NameUser":"Oteller","Status":1},' +
    '{"SystemID":102,"Type":1012,"Module":100,"Order":2,"NameEN":"Tours","Status":1},' +
    '{"SystemID":103,"Type":1012,"Module":100,"Order":3,"NameEN":"Old","Status":0},' +
    '{"SystemID":200,"Type":1012,"Module":200,"Order":2,"NameEN":"Reports","Status":1},' +
    '{"SystemID":1001,"Type":1013,"Module":101,"Order":0,"NameEN":"Codes","Status":1},' +
    '{"SystemID":1002,"Type":1013,"Module":101,"Order":1,"NameEN":"Boards","Status":1},' +
    '{"SystemID":1003,"Type":1013,"Module":101,"Order":2,"NameEN":"Rooms","Status":1},' +
    '{"SystemID":1004,"Type":1013,"Module":101,"Order":0,"NameEN":"Hotel Files","Status":1},' +
    '{"SystemID":2001,"Type":1013,"Module":200,"Order":0,"NameEN":"Daily","Status":1}]}';
  C_GRANTS_JSON = '{"format":1,"items":[[1002,1013,10118,101,10444,0,0],[1003,1013,10118,101,10442,0,0],' +
    '[1004,1013,10118,101,10439,0,0],[3001,1013,10118,102,10444,0,0]]}';
  C_SCREENS_JSON =
    '{"pages":[{"formId":1002,"entity":"commons","recordType":1203},{"formId":1003,"entity":"captions",' +
    '"recordType":0},{"formId":1004,"entity":"hotelfiles","recordType":0}],' +
    '"screens":[{"entity":"commons","typeValue":0,"title":"Commons","formId":0,"keyField":"CommonID",' +
    '"typeFilter":"CommonType","hasLanguage":true,"columns":[{"fieldName":"Code","title":"Code"},' +
    '{"fieldName":"Name","title":"Name"},{"fieldName":"NameUser","title":"Name"},{"fieldName":"Status",' +
    '"title":"Status"}],"filter":{"field":"Product","title":"Product","entity":"system","entityType":1011,' +
    '"default":10118}}],' +
    '"lookups":[{"entity":"commons","field":"GroupID","recordType":0,"targetEntity":"commons","targetType":1},' +
    '{"entity":"commons","field":"GroupID","recordType":1203,"targetEntity":"commons","targetType":2},' +
    '{"entity":"commons","field":"Gender","recordType":0,"labelSets":"Gender"}]}';
  C_META_JSON =
    '{"entity":"commons","key":"CommonID","list":{"parameters":[{"name":"Page","type":"int","role":"paging"},' +
    '{"name":"PageSize","type":"int","role":"paging"}]},"save":{"parameters":[' +
    '{"name":"CommonID","type":"int","role":"key"},{"name":"CommonType","type":"int","role":"field"},' +
    '{"name":"Code","type":"nvarchar","maxLength":20,"role":"field"},' +
    '{"name":"Status","type":"tinyint","role":"field"},' +
    '{"name":"GroupID","type":"int","role":"field"},' +
    '{"name":"Price","type":"decimal","role":"field"},' +
    '{"name":"ValidFrom","type":"date","role":"field"},' +
    '{"name":"IsDefault","type":"bit","role":"field"},' +
    '{"name":"NameTR","type":"nvarchar","maxLength":100,"role":"field"},' +
    '{"name":"NameEN","type":"nvarchar","maxLength":100,"role":"field"},' +
    '{"name":"Details","type":"nvarchar","maxLength":-1,"role":"field"},' +
    '{"name":"NamesJson","type":"nvarchar","maxLength":-1,"role":"field"},' +
    '{"name":"Language","type":"char","maxLength":2,"role":"field"}]}}';

function NewCatalog: TMobileCatalog;
begin
  Result := TMobileCatalog.Create;
  Result.AddSystemRows(C_SYSTEM_JSON);
  Result.LoadScreens(C_SCREENS_JSON);
  TUserGrants.LoadFromJson(C_GRANTS_JSON);
end;

function CommonsDef(ACatalog: TMobileCatalog): TScreenDef;
begin
  Result := ACatalog.ResolveFormScreen(1002).Def;
end;

function FieldIndex(const AFields: TArray<TFieldSpec>; const AName: string): Integer;
var
  LIndex: Integer;
begin
  Result := -1;
  for LIndex := 0 to High(AFields) do
  begin
    if AFields[LIndex].Name = AName then
      Result := LIndex;
  end;
end;

procedure TMobileCatalogTests.TearDown;
begin
  TUserGrants.Clear;
end;

procedure TMobileCatalogTests.Modules_SubModulesAreGroupedUnderMainModule;
var
  LCatalog: TMobileCatalog;
  LEntries: TArray<TModuleEntry>;
begin
  LCatalog := NewCatalog;
  try
    LEntries := LCatalog.ModuleEntries;
    Assert.AreEqual<Integer>(3, Length(LEntries));
    Assert.AreEqual<string>('Oteller', LEntries[0].Name);
    Assert.AreEqual<string>('Definitions', LEntries[0].Group);
    Assert.AreEqual<string>('Tours', LEntries[1].Name);
    Assert.AreEqual<string>('Reports', LEntries[2].Name);
    Assert.AreEqual<string>('', LEntries[2].Group);
  finally
    LCatalog.Free;
  end;
end;

procedure TMobileCatalogTests.Modules_WithoutOpenableForm_AreDisabled;
var
  LCatalog: TMobileCatalog;
  LEntries: TArray<TModuleEntry>;
begin
  LCatalog := NewCatalog;
  try
    LEntries := LCatalog.ModuleEntries;
    Assert.IsTrue(LEntries[0].Enabled, 'Hotels has readable forms');
    Assert.IsTrue(LEntries[1].Enabled, 'Tours has no forms at all');
    Assert.IsFalse(LEntries[2].Enabled, 'Reports form has no grant');
  finally
    LCatalog.Free;
  end;
end;

procedure TMobileCatalogTests.ModuleItems_HeaderFormGroupsFollowingForms;
var
  LCatalog: TMobileCatalog;
  LItems: TArray<TModuleItem>;
begin
  LCatalog := NewCatalog;
  try
    LItems := LCatalog.ModuleItems(101);
    // 1001 başlıktır ve ekranı yoktur: listede yer almaz, 1002 ve 1003 onun altındadır.
    Assert.AreEqual<Integer>(3, Length(LItems));
    Assert.AreEqual<Integer>(1002, LItems[0].FormID);
    Assert.AreEqual<string>('Codes', LItems[0].Group);
    Assert.AreEqual<string>('Codes', LItems[1].Group);
    Assert.AreEqual<Integer>(1004, LItems[2].FormID);
    Assert.AreEqual<string>('', LItems[2].Group);
    Assert.IsTrue(LItems[0].Enabled);
  finally
    LCatalog.Free;
  end;
end;

procedure TMobileCatalogTests.ResolveFormScreen_ListCustomAndNone;
var
  LCatalog: TMobileCatalog;
  LScreen: TFormScreen;
begin
  LCatalog := NewCatalog;
  try
    LScreen := LCatalog.ResolveFormScreen(1002);
    Assert.IsTrue(LScreen.Kind = fskList);
    Assert.AreEqual<Integer>(1203, LScreen.Def.TypeValue, 'Page record type is the list type');
    Assert.IsTrue(LCatalog.ResolveFormScreen(1003).Kind = fskCustom, 'captions has its own screen');
    Assert.IsTrue(LCatalog.ResolveFormScreen(1004).Kind = fskCustom, 'hotelfiles has no list definition');
    Assert.IsTrue(LCatalog.ResolveFormScreen(9999).Kind = fskNone);
  finally
    LCatalog.Free;
  end;
end;

procedure TMobileCatalogTests.Lookup_TypedRowWinsOverGeneralRow;
var
  LCatalog: TMobileCatalog;
  LLookup: TScreenLookup;
begin
  LCatalog := NewCatalog;
  try
    Assert.IsTrue(LCatalog.TryFindLookup('Commons', 1203, 'GroupID', LLookup));
    Assert.AreEqual<Integer>(2, LLookup.TargetType);
    Assert.IsTrue(LCatalog.TryFindLookup('commons', 1500, 'groupid', LLookup));
    Assert.AreEqual<Integer>(1, LLookup.TargetType);
    Assert.IsFalse(LCatalog.TryFindLookup('commons', 0, 'Code', LLookup));
  finally
    LCatalog.Free;
  end;
end;

procedure TMobileCatalogTests.Filter_InitialValue;
var
  LFilter: TScreenFilter;
begin
  LFilter := Default(TScreenFilter);
  Assert.AreEqual<Integer>(0, LFilter.InitialValue, 'No filter');
  LFilter.Field        := 'Product';
  LFilter.Entity       := 'system';
  LFilter.DefaultValue := 10118;
  Assert.AreEqual<Integer>(10118, LFilter.InitialValue, 'Dynamic options: default as is');
  LFilter.Entity := '';
  SetLength(LFilter.Options, 1);
  LFilter.Options[0].Value := 5;
  Assert.AreEqual<Integer>(0, LFilter.InitialValue, 'Static options without the default');
end;

procedure TMobileCatalogTests.FieldLabel_SplitsWordsAndLanguages;
begin
  Assert.AreEqual<string>('Group code', TMobileRecordForm.FieldLabel('GroupCode', 'EN'));
  Assert.AreEqual<string>('Reference ID', TMobileRecordForm.FieldLabel('ReferenceID', 'EN'));
  Assert.AreEqual<string>('ID card', TMobileRecordForm.FieldLabel('IDCard', 'EN'));
  Assert.AreEqual<string>('Name (EN)', TMobileRecordForm.FieldLabel('NameEN', 'DE'));
  Assert.AreEqual<string>('Hint (DE)', TMobileRecordForm.FieldLabel('HintUser', 'DE'));
end;

procedure TMobileCatalogTests.Fields_NamesFirst_StatusLast_HiddenSkipped;
var
  LCatalog: TMobileCatalog;
  LFields: TArray<TFieldSpec>;
begin
  LCatalog := NewCatalog;
  try
    LFields := TMobileRecordForm.BuildFields(TMobileRecordForm.ParseMeta(C_META_JSON), CommonsDef(LCatalog), 'EN',
      LCatalog);
    Assert.AreEqual<string>('NameEN', LFields[0].Name);
    Assert.AreEqual<string>('NameTR', LFields[1].Name);
    Assert.AreEqual<string>('Status', LFields[High(LFields)].Name);
    Assert.AreEqual<Integer>(-1, FieldIndex(LFields, 'Details'));
    Assert.AreEqual<Integer>(-1, FieldIndex(LFields, 'NamesJson'));
    Assert.AreEqual<Integer>(-1, FieldIndex(LFields, 'Language'));
    Assert.IsTrue(LFields[0].Required);
    Assert.IsTrue(LFields[FieldIndex(LFields, 'GroupID')].Kind = fkLookup);
    Assert.IsTrue(LFields[FieldIndex(LFields, 'IsDefault')].Kind = fkBool);
    Assert.IsTrue(LFields[FieldIndex(LFields, 'ValidFrom')].Kind = fkDate);
    Assert.IsTrue(LFields[FieldIndex(LFields, 'Price')].Kind = fkDecimal);
    Assert.AreEqual<string>('Code', LFields[FieldIndex(LFields, 'Code')].LabelText);
  finally
    LCatalog.Free;
  end;
end;

procedure TMobileCatalogTests.Fields_TypeFieldOfSubDefinition_IsReadOnly;
var
  LCatalog: TMobileCatalog;
  LFields: TArray<TFieldSpec>;
  LIndex: Integer;
begin
  LCatalog := NewCatalog;
  try
    LFields := TMobileRecordForm.BuildFields(TMobileRecordForm.ParseMeta(C_META_JSON), CommonsDef(LCatalog), 'EN',
      LCatalog);
    LIndex := FieldIndex(LFields, 'CommonType');
    Assert.AreEqual<string>('Type', LFields[LIndex].LabelText);
    Assert.IsTrue(LFields[LIndex].ReadOnly);
  finally
    LCatalog.Free;
  end;
end;

procedure TMobileCatalogTests.Validate_RequiredNumberAndDate;
var
  LFields: TArray<TFieldSpec>;
begin
  SetLength(LFields, 3);
  LFields[0].Name := 'NameEN';
  LFields[0].LabelText := 'Name (EN)';
  LFields[0].Kind := fkText;
  LFields[0].Required := True;
  LFields[1].Name := 'Price';
  LFields[1].LabelText := 'Price';
  LFields[1].Kind := fkDecimal;
  LFields[2].Name := 'ValidFrom';
  LFields[2].LabelText := 'Valid from';
  LFields[2].Kind := fkDate;
  Assert.AreEqual<string>('Name (EN) is required.', TMobileRecordForm.Validate(LFields, ['', '1', '']));
  Assert.AreEqual<string>('Price must be a number.', TMobileRecordForm.Validate(LFields, ['A', 'x', '']));
  Assert.AreEqual<string>('Valid from must be a date (YYYY-MM-DD).',
    TMobileRecordForm.Validate(LFields, ['A', '12,5', '2026-02-30']));
  Assert.AreEqual<string>('', TMobileRecordForm.Validate(LFields, ['A', '12,5', '2026-05-01']));
end;

procedure TMobileCatalogTests.SaveBody_KeepsUnshownFieldsAndRowVersion;
var
  LBody: TJSONObject;
  LCatalog: TMobileCatalog;
  LFields: TArray<TFieldSpec>;
  LItem: TJSONObject;
  LMeta: TEntityMeta;
  LValues: TArray<string>;
begin
  LCatalog := NewCatalog;
  LItem    := TJSONObject.ParseJSONValue('{"CommonID":5,"CommonType":1203,"Code":"A","NameEN":"Alpha",' +
    '"Details":"{\"x\":1}","Status":1,"IsDefault":true,"Price":12.5,"ValidFrom":"2026-05-01T00:00:00",' +
    '"RowVersion":"AAAA"}') as TJSONObject;
  try
    LMeta   := TMobileRecordForm.ParseMeta(C_META_JSON);
    LFields := TMobileRecordForm.BuildFields(LMeta, CommonsDef(LCatalog), 'TR', LCatalog);
    LValues := TMobileRecordForm.InitialValues(LFields, LItem, nil);
    Assert.AreEqual<string>('2026-05-01', LValues[FieldIndex(LFields, 'ValidFrom')]);
    Assert.AreEqual<string>('1', LValues[FieldIndex(LFields, 'IsDefault')]);
    LValues[FieldIndex(LFields, 'Code')]  := 'B';
    LValues[FieldIndex(LFields, 'Price')] := '13,75';
    LBody := TJSONObject.ParseJSONValue(TMobileRecordForm.BuildSaveBody(LMeta, LFields, LValues, LItem, nil,
      'TR')) as TJSONObject;
    try
      Assert.AreEqual<string>('B', LBody.GetValue('Code').Value);
      Assert.AreEqual(13.75, (LBody.GetValue('Price') as TJSONNumber).AsDouble, 0.0001);
      Assert.AreEqual<string>('{"x":1}', LBody.GetValue('Details').Value, 'Unshown field is sent back');
      Assert.AreEqual<Integer>(1203, (LBody.GetValue('CommonType') as TJSONNumber).AsInt, 'Read-only from record');
      Assert.AreEqual<string>('TR', LBody.GetValue('Language').Value);
      Assert.AreEqual<string>('AAAA', LBody.GetValue('RowVersion').Value);
      Assert.IsNull(LBody.GetValue('NamesJson'), 'NamesJson is never sent back');
    finally
      LBody.Free;
    end;
  finally
    LItem.Free;
    LCatalog.Free;
  end;
end;

procedure TMobileCatalogTests.Rows_TitleDetailAndSearch;
var
  LCatalog: TMobileCatalog;
  LDef: TScreenDef;
  LRow: TJSONObject;
  LTexts: TMobileUiTexts;
begin
  LCatalog := NewCatalog;
  LRow := TJSONObject.ParseJSONValue('{"CommonID":7,"Code":"IST","NameEN":"Istanbul","NameUser":"İstanbul",' +
    '"Status":0}') as TJSONObject;
  try
    LDef := CommonsDef(LCatalog);
    Assert.AreEqual<string>('Istanbul', TMobileRecordForm.RowTitle(LRow, LDef));
    Assert.AreEqual<string>('IST · İstanbul · Passive', TMobileRecordForm.RowDetail(LRow, LDef));
    // Durum metni kullanıcının dilinde; kayıt verisi ("IST") sözlükte olsa da değişmez.
    LTexts := TMobileUiTexts.Create;
    try
      LTexts.Load('{"items":[[1,1003,0,0,"Passive","Pasif","",""],[2,1003,0,0,"IST","XXX","",""]]}');
      Assert.AreEqual<string>('IST · İstanbul · Pasif', TMobileRecordForm.RowDetail(LRow, LDef, LTexts));
    finally
      LTexts.Free;
    end;
    Assert.AreEqual<Integer>(7, TMobileRecordForm.RowKey(LRow, LDef));
    Assert.IsTrue(TMobileRecordForm.RowMatches(LRow, LDef, 'istanbul'));
    Assert.IsTrue(TMobileRecordForm.RowMatches(LRow, LDef, ''));
    Assert.IsFalse(TMobileRecordForm.RowMatches(LRow, LDef, 'ankara'));
  finally
    LRow.Free;
    LCatalog.Free;
  end;
end;

procedure TMobileCatalogTests.LookupOptions_OnlyActiveRows;
var
  LOptions: TArray<TLookupOption>;
begin
  LOptions := TMobileRecordForm.LookupOptions('{"items":[{"CommonID":1,"NameEN":"A","Status":1},' +
    '{"CommonID":2,"NameEN":"B","Status":0},{"CommonID":3,"Code":"C"}],"total":3}', 'CommonID');
  Assert.AreEqual<Integer>(2, Length(LOptions));
  Assert.AreEqual<string>('A', LOptions[0].Name);
  Assert.AreEqual<string>('C', LOptions[1].Name);
end;

procedure TMobileCatalogTests.LabelSets_ItemsOfSeveralSets;
var
  LOptions: TArray<TLookupOption>;
  LSets: TMobileLabelSets;
begin
  LSets := TMobileLabelSets.Create;
  try
    LSets.Load('{"items":[{"GroupName":"Gender","CaptionID":11,"CaptionName":"Male"},' +
      '{"GroupName":"Gender","CaptionID":12,"CaptionName":"Female","CaptionUser":"Kadın"},' +
      '{"GroupName":"Title","CaptionID":21,"CaptionCode":"MR"}]}');
    Assert.IsTrue(LSets.Loaded);
    LOptions := LSets.Items('gender, Title');
    Assert.AreEqual<Integer>(3, Length(LOptions));
    Assert.AreEqual<string>('Kadın', LOptions[1].Name);
    Assert.AreEqual<string>('MR', LOptions[2].Name);
  finally
    LSets.Free;
  end;
end;

procedure TMobileCatalogTests.UiTexts_LabelsBeforeMessages_ByEnglishText;
var
  LTexts: TMobileUiTexts;
begin
  LTexts := TMobileUiTexts.Create;
  try
    // Aynı İngilizce metinde numarası küçük olan geçerli; mesaj (1005) yalnızca label yoksa, çevirisi boş kayıt
    // sayılmaz.
    LTexts.Load('{"items":[[10914,1003,0,0,"Level","Seviye","",""],[10910,1003,0,0,"Category","Kategori","",""],' +
      '[10782,1003,0,0,"Level","Düzey","",""],[11649,1003,0,0,"&Level","Se&viye","",""],' +
      '[20001,1005,0,0,"Code","Mesaj","",""],[20002,1003,0,0,"Code","","",""],' +
      '[20003,1005,0,0,"Category","Mesaj","",""]]}');
    Assert.AreEqual<string>('Kategori', LTexts.Translate('Category'));
    Assert.AreEqual<string>('Düzey', LTexts.Translate('level'));
    Assert.AreEqual<string>('Mesaj', LTexts.Translate('Code'));
    Assert.AreEqual<string>('Record ID', LTexts.Translate('Record ID'));
    // Dil kodlu ad / ipucu başlıkları: parantez dışındaki kelime çevrilir.
    LTexts.Load('{"items":[[10587,1003,0,0,"Name","İsim","",""],[23676,1003,0,0,"Hint","İpucu","",""]]}');
    Assert.AreEqual<string>('İsim (EN)', LTexts.Translate('Name (EN)'));
    Assert.AreEqual<string>('İpucu (TR)', LTexts.Translate('Hint (TR)'));
    Assert.AreEqual<string>('Code (EN)', LTexts.Translate('Code (EN)'));
    // Masaüstünün kullandığı CaptionID: "Is default" -> 10652 "Default". Çevirisi boş kayıtta metin eşlemesi kalır.
    LTexts.Load('{"items":[[10652,1003,0,0,"Default","Varsayılan","",""],[12130,1003,0,0,"Group","Grup","",""],' +
      '[10884,1003,0,0,"Select","Seç","",""],[10179,1003,0,0,"New","","",""],[12889,1003,0,0,"&New","&Yeni","",""]]}');
    Assert.AreEqual<string>('Varsayılan', LTexts.Translate('Is default'));
    Assert.AreEqual<string>('Grup', LTexts.Translate('Is group'));
    Assert.AreEqual<string>('Seç', LTexts.Translate('Choose'));
    Assert.AreEqual<string>('Yeni', LTexts.Translate('New'));
    LTexts.Load('not json');
    Assert.AreEqual<string>('Category', LTexts.Translate('Category'));
  finally
    LTexts.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TMobileCatalogTests);

end.
