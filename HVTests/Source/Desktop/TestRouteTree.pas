unit TestRouteTree;

interface

uses
  DUnitX.TestFramework,
  uRouteTree;

type
  /// Rota Ayarları ağacı (uRouteTree): bölge > alt bölge > otel kuruluşu, kapalı bölgeler, arama ve hücre denetimi.
  /// Web karşılığı: HVWeb/src/screens/routes/routeTree.test.ts.
  [TestFixture]
  TRouteTreeTests = class
  strict private
    FTree: TRouteTree;
    procedure LoadSample;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Load_GroupsSubRegionsWithHotelCounts;
    [Test]
    procedure Load_KeepsSubRegionsWithoutRegionRecord;
    [Test]
    procedure Load_CountsRepeatedSubRegionOnce;
    [Test]
    procedure SetCollapsed_HidesSubRegions;
    [Test]
    procedure HotelsOf_SubRegionAndRegion;
    [Test]
    procedure HotelsOf_SearchesWithTurkishLetters;
    [Test]
    procedure SetCell_ChangesOnlyThatRecord;
    [Test]
    [TestCase('Integer', '0,12,12')]
    [TestCase('Time', '1,1:05,01:05')]
    [TestCase('Decimal', '2,1.50,1.5')]
    procedure ParseCell_Valid(AKind: Integer; const AText: string; const AExpected: string);
    [Test]
    [TestCase('Negative', '0,-1')]
    [TestCase('NotNumber', '0,x')]
    [TestCase('Hour', '1,24:00')]
    [TestCase('Minute', '1,1:5')]
    [TestCase('Decimal', '2,-0.5')]
    [TestCase('Ambiguous', '2,1.500')]
    procedure ParseCell_Invalid(AKind: Integer; const AText: string);
  end;

implementation

const
  C_REGIONS = '{"items":[{"RouteRegionsID":1,"RegionID":10,"RegionName":"Manavgat","Order":3},' +
    '{"RouteRegionsID":2,"RegionID":20,"RegionName":"Side","Order":4}]}';
  C_SUBREGIONS = '{"items":[' +
    '{"RouteSubRegionsID":11,"RegionID":10,"RegionName":"Manavgat","SubRegionID":100,"SubRegionName":"Kızılot"},' +
    '{"RouteSubRegionsID":12,"RegionID":10,"RegionName":"Manavgat","SubRegionID":101,"SubRegionName":"Cenger"},' +
    '{"RouteSubRegionsID":21,"RegionID":20,"RegionName":"Side","SubRegionID":200,"SubRegionName":"Kumköy"}]}';
  C_REPEATED = '{"items":[' +
    '{"RouteSubRegionsID":11,"RegionID":10,"RegionName":"Manavgat","SubRegionID":100,"SubRegionName":"Kızılot"},' +
    '{"RouteSubRegionsID":13,"RegionID":10,"RegionName":"Manavgat","SubRegionID":100,"SubRegionName":"Kızılot"}]}';
  C_HOTELS = '{"items":[{"RouteHotelsID":1,"SubRegionID":100,"HotelID":5,"HotelName":"Adora Calma"},' +
    '{"RouteHotelsID":2,"SubRegionID":100,"HotelID":6,"HotelName":""},' +
    '{"RouteHotelsID":3,"SubRegionID":101,"HotelID":7,"HotelName":"İnci"},' +
    '{"RouteHotelsID":4,"SubRegionID":999,"HotelID":8,"HotelName":"Orphan"}]}';
  C_REGION_MANAVGAT = 10;

procedure TRouteTreeTests.Setup;
begin
  FTree := TRouteTree.Create;
end;

procedure TRouteTreeTests.TearDown;
begin
  FTree.Free;
end;

procedure TRouteTreeTests.LoadSample;
begin
  FTree.Load(rlRegion, C_REGIONS);
  FTree.Load(rlSubRegion, C_SUBREGIONS);
  FTree.Load(rlHotel, C_HOTELS);
end;

procedure TRouteTreeTests.Load_GroupsSubRegionsWithHotelCounts;
begin
  LoadSample;
  Assert.AreEqual<Integer>(5, FTree.NodeCount);
  Assert.AreEqual<string>('Manavgat', FTree.Node(0).Name);
  Assert.AreEqual<Integer>(2, FTree.Node(0).SubRegionCount);
  Assert.AreEqual<Integer>(3, FTree.Node(0).HotelCount);
  Assert.AreEqual<Integer>(2, FTree.Node(1).HotelCount);
  Assert.AreEqual<string>('Side', FTree.Node(3).Name);
end;

procedure TRouteTreeTests.Load_KeepsSubRegionsWithoutRegionRecord;
begin
  FTree.Load(rlSubRegion, C_SUBREGIONS);
  Assert.AreEqual<Integer>(5, FTree.NodeCount);
  Assert.AreEqual<Integer>(C_ROUTE_NO_ENTRY, FTree.Node(0).Entry);
  Assert.AreEqual<string>('Manavgat', FTree.Node(0).Name);
end;

procedure TRouteTreeTests.Load_CountsRepeatedSubRegionOnce;
begin
  FTree.Load(rlRegion, C_REGIONS);
  FTree.Load(rlSubRegion, C_REPEATED);
  FTree.Load(rlHotel, C_HOTELS);
  Assert.AreEqual<Integer>(2, FTree.Node(0).SubRegionCount);
  Assert.AreEqual<Integer>(2, FTree.Node(0).HotelCount);
end;

procedure TRouteTreeTests.SetCollapsed_HidesSubRegions;
begin
  LoadSample;
  FTree.SetCollapsed(C_REGION_MANAVGAT, True);
  Assert.AreEqual<Integer>(3, FTree.NodeCount);
  Assert.AreEqual<Integer>(C_ROUTE_NO_ENTRY, FTree.IndexOf(rlSubRegion, 11));
  Assert.AreEqual<Integer>(2, FTree.IndexOf(rlSubRegion, 21));
  FTree.SetCollapsed(C_REGION_MANAVGAT, False);
  Assert.AreEqual<Integer>(5, FTree.NodeCount);
end;

procedure TRouteTreeTests.HotelsOf_SubRegionAndRegion;
begin
  LoadSample;
  Assert.AreEqual<Integer>(3, Length(FTree.HotelsOf(FTree.Node(0), '')));
  Assert.AreEqual<Integer>(2, Length(FTree.HotelsOf(FTree.Node(1), '')));
  Assert.AreEqual<Integer>(0, Length(FTree.HotelsOf(FTree.Node(3), '')));
  Assert.AreEqual<string>('#6', FTree.RecordOf(rlHotel, 1).Name);
end;

procedure TRouteTreeTests.HotelsOf_SearchesWithTurkishLetters;
begin
  LoadSample;
  Assert.AreEqual<Integer>(1, Length(FTree.HotelsOf(FTree.Node(0), 'inci')));
end;

procedure TRouteTreeTests.SetCell_ChangesOnlyThatRecord;
begin
  LoadSample;
  FTree.SetCell(rlRegion, 1, 0, '9');
  Assert.AreEqual<string>('9', FTree.CellText(rlRegion, 1, 0));
  Assert.AreEqual<string>('4', FTree.CellText(rlRegion, 2, 0));
end;

procedure TRouteTreeTests.ParseCell_Valid(AKind: Integer; const AText: string; const AExpected: string);
var
  LShown: string;
begin
  Assert.IsTrue(TRouteTree.ParseCell(TRouteCellKind(AKind), AText, LShown));
  Assert.AreEqual<string>(AExpected, LShown);
end;

procedure TRouteTreeTests.ParseCell_Invalid(AKind: Integer; const AText: string);
var
  LShown: string;
begin
  Assert.IsFalse(TRouteTree.ParseCell(TRouteCellKind(AKind), AText, LShown));
end;

initialization
  TDUnitX.RegisterTestFixture(TRouteTreeTests);

end.
