unit TestSystemCatalog;

interface

uses
  DUnitX.TestFramework;

type
  /// uSystemCatalog (istemci): modül açılınca doğrudan gösterilecek izleme formunun (Monitor / Dashboard) adından
  /// tanınması. Web'deki karşılığı catalog.ts isOverviewName ile aynı sonucu vermelidir (catalog.test.ts).
  [TestFixture]
  TSystemCatalogTests = class
  public
    [TestCase('Contract Monitor', 'Contract Monitor,True')]
    [TestCase('Reservations Monitor', 'Reservations Monitor,True')]
    [TestCase('Upper case', 'SALES DASHBOARD,True')]
    [TestCase('Other form', 'Contract Entry,False')]
    [TestCase('Part of a word', 'Monitoring Rules,False')]
    [TestCase('Empty', ',False')]
    procedure IsOverviewName_WholeWordAnyCase(const ANameEN: string; AExpected: Boolean);
    [TestCase('Exact', 'Dashboard,True')]
    [TestCase('Other dashboard', 'Sales Dashboard,False')]
    [TestCase('Monitor', 'Contract Monitor,False')]
    procedure IsDashboardName_ExactName(const ANameEN: string; AExpected: Boolean);
    /// Kontratlar (10135): Dashboard kaydı ekransız ve menüde Monitor'dan önce; kartlı Dashboard açılır.
    [Test]
    procedure StartForm_DashboardWithoutScreen_OpensCards;
    [Test]
    procedure StartForm_DashboardWithScreen_OpensIt;
    [Test]
    procedure StartForm_DashboardNotPermitted_OpensNextOverview;
    [Test]
    procedure StartForm_MonitorBeforeDashboard_OpensMonitor;
    [Test]
    procedure StartForm_NoDashboard_OpensFirstReadyMonitor;
    [Test]
    procedure StartForm_NoOverview_OpensCardsOrOnlyForm;
    [Test]
    procedure MainModuleName_SubModuleOnly;
    /// Numara, İngilizce ad, varsayılan sırası; web'de aynı kural formCards.test.ts ile denetlenir.
    [Test]
    procedure FormGlyph_IdThenNameThenDefault;
    [Test]
    procedure CardPlaces_Hotel_FiveCards;
    [Test]
    procedure CardPlaces_Hotel_TabCardWithoutMainGrant;
    [Test]
    procedure CardPlaces_NoneOrSingleHeader_KeepsOrder;
    [Test]
    procedure CardPlaces_ManyHeaders_GroupsByHeader;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  uSystemCatalog;

procedure TSystemCatalogTests.IsOverviewName_WholeWordAnyCase(const ANameEN: string; AExpected: Boolean);
begin
  Assert.AreEqual(AExpected, TSystemCatalog.IsOverviewName(ANameEN));
end;

procedure TSystemCatalogTests.IsDashboardName_ExactName(const ANameEN: string; AExpected: Boolean);
begin
  Assert.AreEqual(AExpected, TSystemCatalog.IsDashboardName(ANameEN));
end;

procedure TSystemCatalogTests.StartForm_DashboardWithoutScreen_OpensCards;
begin
  Assert.AreEqual(C_START_DASHBOARD, TSystemCatalog.StartForm([TStartForm.Create('Dashboard', False, True),
    TStartForm.Create('Contract Monitor', True, True), TStartForm.Create('Contract Entry', True, True)]));
end;

procedure TSystemCatalogTests.StartForm_DashboardWithScreen_OpensIt;
begin
  Assert.AreEqual(1, TSystemCatalog.StartForm([TStartForm.Create('Contract Entry', True, True),
    TStartForm.Create('Dashboard', True, True), TStartForm.Create('Contract Monitor', True, True)]));
end;

procedure TSystemCatalogTests.StartForm_DashboardNotPermitted_OpensNextOverview;
begin
  Assert.AreEqual(1, TSystemCatalog.StartForm([TStartForm.Create('Dashboard', False, False),
    TStartForm.Create('Contract Monitor', True, True)]));
  Assert.AreEqual(1, TSystemCatalog.StartForm([TStartForm.Create('Dashboard', True, False),
    TStartForm.Create('Contract Monitor', True, True)]));
end;

procedure TSystemCatalogTests.StartForm_MonitorBeforeDashboard_OpensMonitor;
begin
  Assert.AreEqual(0, TSystemCatalog.StartForm([TStartForm.Create('Contract Monitor', True, True),
    TStartForm.Create('Dashboard', False, True)]));
end;

procedure TSystemCatalogTests.StartForm_NoDashboard_OpensFirstReadyMonitor;
begin
  // Ekranı olmayan ve yetkisiz Monitor atlanır.
  Assert.AreEqual(3, TSystemCatalog.StartForm([TStartForm.Create('Contract Entry', True, True),
    TStartForm.Create('Sales Monitor', False, True), TStartForm.Create('Rate Monitor', True, False),
    TStartForm.Create('Contract Monitor', True, True)]));
end;

procedure TSystemCatalogTests.StartForm_NoOverview_OpensCardsOrOnlyForm;
begin
  Assert.AreEqual(C_START_DASHBOARD, TSystemCatalog.StartForm(nil));
  Assert.AreEqual(C_START_DASHBOARD, TSystemCatalog.StartForm([TStartForm.Create('Hotels', True, True),
    TStartForm.Create('Rooms', True, True)]));
  Assert.AreEqual(0, TSystemCatalog.StartForm([TStartForm.Create('Hotels', True, True)]));
  Assert.AreEqual(C_START_DASHBOARD, TSystemCatalog.StartForm([TStartForm.Create('Hotels', True, False)]));
  Assert.AreEqual(C_START_DASHBOARD, TSystemCatalog.StartForm([TStartForm.Create('Dashboard', False, True)]));
end;

procedure TSystemCatalogTests.MainModuleName_SubModuleOnly;

  function Module(AID: Integer; AMainID: Integer; const AName: string): TSystemRow;
  begin
    Result          := Default(TSystemRow);
    Result.SystemID := AID;
    Result.ModuleID := AMainID;
    Result.Name     := AName;
  end;

var
  LModules: TArray<TSystemRow>;
begin
  LModules := [Module(10134, 10134, 'Kontratlar'), Module(10135, 10134, 'Otel'), Module(10160, 0, 'Adres Defteri'),
    Module(10170, 999, 'Pasif ana modül')];
  Assert.AreEqual('Kontratlar', TSystemCatalog.MainModuleName(LModules, 10135));
  // Ana modülün kendisi, bilinmeyen modül ve listede olmayan ana modül: yolun başında ürün adı kalır.
  Assert.AreEqual('', TSystemCatalog.MainModuleName(LModules, 10134));
  Assert.AreEqual('', TSystemCatalog.MainModuleName(LModules, 10160));
  Assert.AreEqual('', TSystemCatalog.MainModuleName(LModules, 10170));
  Assert.AreEqual('', TSystemCatalog.MainModuleName(LModules, 1));
end;

procedure TSystemCatalogTests.FormGlyph_IdThenNameThenDefault;
begin
  Assert.AreEqual<string>(#$E70F, TSystemCatalog.FormGlyph(10240, 'Contract Monitor', 'x'));
  Assert.AreEqual<string>(#$E7B3, TSystemCatalog.FormGlyph(1, 'Reservations Monitor', 'x'));
  Assert.AreEqual<string>(#$E71B, TSystemCatalog.FormGlyph(1, 'hotel mappings', 'x'));
  Assert.AreEqual<string>(#$E821, TSystemCatalog.FormGlyph(1, 'Flight Companies', 'x'));
  Assert.AreEqual<string>('x', TSystemCatalog.FormGlyph(1, 'Monitoring', 'x'));
end;

const
  C_HOTEL_FORMS: array[0..15] of Integer = (99999, 10239, 10240, 10241, 10242, 10243, 10244, 10245, 10246, 10247, 10248,
    10249, 12107, 12208, 12209, 12269);

// Otel modülünün (10135) istenen görünürlükteki kartları, sırayla. AClosed: yetkisi olmayan formlar.
function HotelCards(AShow: TCardShow; const AClosed: TArray<Integer>): string;
var
  LCanOpen: TArray<Boolean>;
  LFormID: Integer;
  LForms: TArray<Integer>;
  LGroups: TArray<string>;
  LPlace: TCardPlace;
begin
  LCanOpen := nil;
  LForms   := nil;
  LGroups  := nil;
  for LFormID in C_HOTEL_FORMS do
  begin
    LForms   := LForms + [LFormID];
    LGroups  := LGroups + [IntToStr(LFormID mod 2)];   // kayıtlardaki başlıklar kullanılmaz
    LCanOpen := LCanOpen + [TArray.IndexOf<Integer>(AClosed, LFormID) < 0];
  end;
  Result := '';
  for LPlace in TSystemCatalog.CardPlaces(10135, LForms, LGroups, LCanOpen) do
  begin
    Assert.AreEqual('', LPlace.Title);
    if LPlace.Show = AShow then
      Result := Result + ' ' + IntToStr(LForms[LPlace.Index]);
  end;
end;

procedure TSystemCatalogTests.CardPlaces_Hotel_FiveCards;
begin
  // Listede olmayan form (99999) sonda görünür; kartı olmayan formlar da listededir (Ctrl+K).
  Assert.AreEqual(' 10240 10239 10247 10248 10249 99999', HotelCards(csAlways, nil));
  Assert.AreEqual(' 10241 10242 10243 10244 10245', HotelCards(csSearch, nil));
  Assert.AreEqual(' 10246 12269 12208 12209 12107', HotelCards(csNever, nil));
end;

procedure TSystemCatalogTests.CardPlaces_Hotel_TabCardWithoutMainGrant;
begin
  Assert.AreEqual(' 10240 10239 10243 10247 10248 10249 99999',
    HotelCards(csAlways, [10239, 10240, 10241, 10242, 10244, 10245]));
  // Ana ekranlardan birinin açılması yeter: sekmenin kartı görünmez.
  Assert.AreEqual(' 10240 10239 10247 10248 10249 99999', HotelCards(csAlways, [10240]));
  Assert.AreEqual(' 10240 10239 10247 10248 10249 99999', HotelCards(csAlways, [10239]));
end;

procedure TSystemCatalogTests.CardPlaces_NoneOrSingleHeader_KeepsOrder;

  procedure CheckFlat(const AGroups: TArray<string>);
  var
    LIndex: Integer;
    LPlaces: TArray<TCardPlace>;
  begin
    LPlaces := TSystemCatalog.CardPlaces(10133, [30, 10240, 20], AGroups, [True, False, True]);
    Assert.AreEqual<Integer>(3, Length(LPlaces));
    for LIndex := 0 to High(LPlaces) do
    begin
      Assert.AreEqual(LIndex, LPlaces[LIndex].Index);
      Assert.AreEqual('', LPlaces[LIndex].Title);
      Assert.IsTrue(LPlaces[LIndex].Show = csAlways);
    end;
  end;

begin
  CheckFlat(['', '', '']);
  CheckFlat(['Tek', 'Tek', 'Tek']);
  CheckFlat(['', 'Tek', 'Tek']);
  Assert.AreEqual<Integer>(0, Length(TSystemCatalog.CardPlaces(10133, nil, nil, nil)));
  Assert.AreEqual<Integer>(0, Length(TSystemCatalog.CardPlaces(10135, nil, nil, nil)));
end;

procedure TSystemCatalogTests.CardPlaces_ManyHeaders_GroupsByHeader;
const
  C_EXPECTED: array[0..4] of Integer = (0, 4, 1, 2, 3);
var
  LIndex: Integer;
  LPlaces: TArray<TCardPlace>;
begin
  // Başlıksız formlar (ilk başlıktan önceki 1 ve grubu kapatan 5) kaybolmaz, grupların önünde durur.
  LPlaces := TSystemCatalog.CardPlaces(10133, [1, 2, 3, 4, 5], ['', 'Coğrafi', 'Coğrafi', 'Finansal', ''],
    [True, True, True, True, True]);
  Assert.AreEqual<Integer>(5, Length(LPlaces));
  for LIndex := 0 to High(LPlaces) do
    Assert.AreEqual(C_EXPECTED[LIndex], LPlaces[LIndex].Index);
  Assert.AreEqual('', LPlaces[1].Title);
  Assert.AreEqual('Coğrafi', LPlaces[2].Title);
  Assert.AreEqual('Coğrafi', LPlaces[3].Title);
  Assert.AreEqual('Finansal', LPlaces[4].Title);
end;

initialization
  TDUnitX.RegisterTestFixture(TSystemCatalogTests);

end.
