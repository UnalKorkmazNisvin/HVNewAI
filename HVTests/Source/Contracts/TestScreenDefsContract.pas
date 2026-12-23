unit TestScreenDefsContract;

interface

uses
  DUnitX.TestFramework;

type
  /// Ö3: ekran tanımları veritabanındadır ([system].[Screen*], Sql\072) ve masaüstü bunları açılışta
  /// GET v1/meta/screens ile okur (TScreenDefs). Bu testler aynı yolu (yordam -> sunucu JSON'u -> masaüstü
  /// çözümleyicisi) veritabanına karşı çalıştırır ve ekranların beklenen biçimde kurulduğunu denetler.
  /// Bağlantı HV_TEST_DB ortam değişkeninden gelir (bkz. uTestScreenDefs).
  [TestFixture]
  [Category('Integration')]
  TScreenDefsContractTests = class
  strict private
    function SkipIfNotLoaded: Boolean;
  public
    [Test]
    procedure Pages_AreLoadedAndUnique;
    /// Her ekranın tablosunun temel tanımı vardır (özel ekranlar hariç: giriş formu olmayan tablolar).
    [Test]
    procedure EveryPageWithDefinition_HasKeyAndColumns;
    /// Alt tanım satırları (eski ApplyTypeRules): System > Forms solda modüller, ürün seçimi; araç tiplerinde Model.
    [Test]
    procedure TypeRows_ReplaceBaseDefinition;
    [Test]
    procedure FilterOptions_AreLoaded;
    [Test]
    procedure Lookups_PreferRecordTypeAndUseLabelSets;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  uEntityDefs,
  uEntityLookups,
  uFormPages,
  uScreenDefs,
  uTestScreenDefs;

const
  C_FORM_SYSTEM_FORMS: Integer  = 11304;   // System > Forms
  C_TYPE_FORMS: Integer         = 1013;
  C_TYPE_VEHICLE_TYPES: Integer = 1633;    // Operations: Vehicle Types

function TScreenDefsContractTests.SkipIfNotLoaded: Boolean;
var
  LReason: string;
begin
  Result := not TTestScreenDefs.TryLoad(LReason);
  if Result then
    Assert.Pass(LReason);
end;

procedure TScreenDefsContractTests.Pages_AreLoadedAndUnique;
var
  LIDs: TDictionary<Integer, Boolean>;
  LPage: TFormPage;
begin
  if SkipIfNotLoaded then
    Exit;
  Assert.IsTrue(Length(TFormPages.Pages) > 50, 'Too few pages loaded');
  LIDs := TDictionary<Integer, Boolean>.Create;
  try
    for LPage in TFormPages.Pages do
    begin
      Assert.IsFalse(LIDs.ContainsKey(LPage.FormID), Format('FormID %d appears twice', [LPage.FormID]));
      LIDs.Add(LPage.FormID, True);
    end;
  finally
    LIDs.Free;
  end;
  Assert.IsTrue(TFormPages.TryFind(C_FORM_SYSTEM_FORMS, LPage), 'System > Forms page');
  Assert.AreEqual('system', LPage.Entity);
  Assert.AreEqual(C_TYPE_FORMS, LPage.RecordType);
end;

procedure TScreenDefsContractTests.EveryPageWithDefinition_HasKeyAndColumns;
var
  LDef: TEntityDef;
  LErrors: TStringBuilder;
  LPage: TFormPage;
begin
  if SkipIfNotLoaded then
    Exit;
  LErrors := TStringBuilder.Create;
  try
    for LPage in TFormPages.Pages do
    begin
      if not TEntityDefs.TryTableDef(LPage.Entity, LDef) then
        Continue;
      LDef.TypeValue := LPage.RecordType;
      TEntityDefs.ApplyTypeRules(LDef);
      if (LDef.KeyField = '') or (Length(LDef.Columns) = 0) then
        LErrors.AppendFormat('%s/%d: key or columns missing; ', [LPage.Entity, LPage.RecordType]);
    end;
    Assert.AreEqual<string>('', LErrors.ToString);
  finally
    LErrors.Free;
  end;
end;

procedure TScreenDefsContractTests.TypeRows_ReplaceBaseDefinition;
var
  LColumn: TEntityColumn;
  LDef: TEntityDef;
  LFound: Boolean;
begin
  if SkipIfNotLoaded then
    Exit;
  Assert.IsTrue(TEntityDefs.TryTableDef('system', LDef));
  Assert.AreEqual('', LDef.Side.Entity, 'base system definition has no side list');
  LDef.FormID    := C_FORM_SYSTEM_FORMS;
  LDef.Title     := 'Forms (menu title)';
  LDef.TypeValue := C_TYPE_FORMS;
  TEntityDefs.ApplyTypeRules(LDef);
  Assert.AreEqual('system', LDef.Side.Entity);
  Assert.AreEqual('Module', LDef.Side.FilterField);
  Assert.AreEqual('Product', LDef.ListFilter.Field);
  Assert.IsTrue(LDef.ListFilter.ApplyToSide);
  Assert.AreEqual(C_FORM_SYSTEM_FORMS, LDef.FormID, 'FormID comes from the menu');
  Assert.AreEqual('Forms (menu title)', LDef.Title, 'Title comes from the menu');
  Assert.IsTrue(TEntityDefs.TryTableDef('operations', LDef));
  LDef.TypeValue := C_TYPE_VEHICLE_TYPES;
  TEntityDefs.ApplyTypeRules(LDef);
  LFound := False;
  for LColumn in LDef.Columns do
    if (LColumn.FieldName = 'ReferenceName') and (LColumn.Title = 'Model') then
      LFound := True;
  Assert.IsTrue(LFound, 'operations/1633: ReferenceName column titled Model');
end;

procedure TScreenDefsContractTests.FilterOptions_AreLoaded;
var
  LDef: TEntityDef;
begin
  if SkipIfNotLoaded then
    Exit;
  Assert.IsTrue(TEntityDefs.TryTableDef('hotels', LDef));
  Assert.AreEqual('Category', LDef.ListFilter.Field);
  // Hotel, Hotel Group, Other, Round Trips (Sql 088).
  Assert.AreEqual(4, Integer(Length(LDef.ListFilter.Values)));
  Assert.AreEqual(Integer(Length(LDef.ListFilter.Values)), Integer(Length(LDef.ListFilter.Captions)));
  Assert.AreEqual(Integer(Length(LDef.ListFilter.Values)), Integer(Length(LDef.ListFilter.Texts)));
end;

procedure TScreenDefsContractTests.Lookups_PreferRecordTypeAndUseLabelSets;
var
  LLookup: TEntityLookup;
begin
  if SkipIfNotLoaded then
    Exit;
  Assert.IsTrue(Length(TEntityLookups.All) > 100, 'Too few lookups loaded');
  // Geographics: şehrin (1113) üst kaydı ülkedir (1112).
  Assert.IsTrue(TEntityLookups.TryFind('geographics', 'UpperID', 1113, LLookup));
  Assert.AreEqual(1112, LLookup.TargetType);
  Assert.IsTrue(TEntityLookups.TryFind('company', 'CategoryID', 0, LLookup));
  Assert.AreEqual('CompanyRoles', LLookup.LabelSets);
  Assert.IsTrue(TEntityLookups.IsLocal(LLookup));
  // Faturalanacak operatör, operatörlerden seçilir (Sql 084).
  Assert.IsTrue(TEntityLookups.TryFind('operators', 'InvoicingID', 0, LLookup));
  Assert.AreEqual('operators', LLookup.TargetEntity);
  Assert.AreEqual('', LLookup.LabelSets);
  // Grup operatörlerden, operasyon şirketi 21926 tipli operatörlerden, muhasebe şirketi Compania'dan (Sql 086).
  Assert.IsTrue(TEntityLookups.TryFind('operators', 'GroupID', 0, LLookup));
  Assert.AreEqual('operators', LLookup.TargetEntity);
  Assert.IsTrue(TEntityLookups.TryFind('operators', 'OperationID', 0, LLookup));
  Assert.AreEqual('CategoryID', LLookup.FilterField);
  Assert.AreEqual(21926, LLookup.FilterValue);
  Assert.IsTrue(TEntityLookups.TryFind('operators', 'AccountingID', 0, LLookup));
  Assert.AreEqual('compania', LLookup.TargetEntity);
  // Details JSON'ındaki alanlar "Details.<anahtar>" adıyla bağlanır (Sql 086).
  Assert.IsTrue(TEntityLookups.TryFind('operators', 'Details.currency', 0, LLookup));
  Assert.AreEqual(1132, LLookup.TargetType);
  // Faturalanacak otel, otellerden seçilir (Sql 085).
  Assert.IsTrue(TEntityLookups.TryFind('hotels', 'InvoicingID', 0, LLookup));
  Assert.AreEqual('hotels', LLookup.TargetEntity);
  Assert.AreEqual('', LLookup.LabelSets);
  // Otelin konumu HotelPositions listesinden, zinciri otel gruplarından (Category = 2) seçilir (Sql 088).
  Assert.IsTrue(TEntityLookups.TryFind('hotels', 'LocationID', 0, LLookup));
  Assert.AreEqual('HotelPositions', LLookup.LabelSets);
  Assert.IsTrue(TEntityLookups.TryFind('hotels', 'GroupID', 0, LLookup));
  Assert.AreEqual('hotels', LLookup.TargetEntity);
  Assert.AreEqual('Category', LLookup.FilterField);
  Assert.AreEqual(2, LLookup.FilterValue);
  Assert.IsTrue(TEntityLookups.TryFind('hotels', 'Details.groups', 0, LLookup));
  Assert.AreEqual(1153, LLookup.TargetType);
end;

initialization
  TDUnitX.RegisterTestFixture(TScreenDefsContractTests);

end.
