unit TestSaleEngine;

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  uSaleEngine;

type
  /// Satış sorgusunun bellekteki hesabı (uSaleEngine), değişikliklerin uygulanması (uSaleStore) ve JSON biçimi
  /// (uSaleJson). SQL ile eşitlik burada değil, [contract].[GetStayOffers] karşılaştırmasındadır.
  [TestFixture]
  TSaleEngineTests = class
  strict private
    FOffers: TList<TSaleOffer>;
    FQuery: TSaleQuery;
    /// 1 oda, 2 yetişkin: gecesi 100.00; 2 yetişkin + 1 çocuk (0 - 11.99): 100.00 + 50.00
    function BuildContract: TSaleContract;
    procedure Search(AContract: TSaleContract);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Search_SumsNights;
    [Test]
    procedure Search_AppliesPercentAction;
    [Test]
    procedure Search_CountsChildByAge;
    [Test]
    procedure Search_IgnoresDepartureDay;
    [Test]
    procedure Search_SkipsStoppedNight;
    [Test]
    procedure Search_RequiresOpenRoom;
    [Test]
    procedure Store_KeepsDaysOfReplacedContract;
    [Test]
    procedure Json_ReadsRequest;
    [Test]
    procedure Json_RejectsMissingArrival;
    [Test]
    procedure Json_WritesAmounts;
    [Test]
    procedure Json_IntegratorIsBoundToKey;
    [Test]
    procedure Json_IntegratorSeesNoBuyingPrice;
  end;

implementation

uses
  System.SysUtils,
  uSaleJson,
  uSaleStore;

const
  C_ARRIVAL = 46600;
  C_HOTEL = 10;
  C_OPERATOR = 1;
  C_ROOM = 7;

procedure TSaleEngineTests.Setup;
begin
  FOffers := TList<TSaleOffer>.Create;
  FQuery := Default(TSaleQuery);
  FQuery.OperatorID := C_OPERATOR;
  FQuery.Today := C_ARRIVAL - 30;
  FQuery.SoldDay := C_ARRIVAL - 30;
  FQuery.ArrivalDay := C_ARRIVAL;
  FQuery.Nights := 3;
  FQuery.Rooms := 1;
  FQuery.Adult := 2;
end;

procedure TSaleEngineTests.TearDown;
begin
  FOffers.Free;
end;

function TSaleEngineTests.BuildContract: TSaleContract;
var
  LIndex: Integer;
  LShare: Integer;
begin
  Result := TSaleContract.Create;
  Result.ContractID := 5;
  Result.HotelID := C_HOTEL;
  Result.OperatorID := C_OPERATOR;
  Result.UsageID := 13806;
  Result.BoardID := 100497;
  Result.ChildrenID := 21922;
  Result.InfantAge := 1990;

  SetLength(Result.Revisions, 1);
  Result.Revisions[0].RevisionID := 5;
  Result.Revisions[0].DateFrom := C_ARRIVAL - 10;
  Result.Revisions[0].DateTo := C_ARRIVAL + 10;
  Result.Revisions[0].SalesFrom := C_ARRIVAL - 100;
  Result.Revisions[0].SalesTo := C_ARRIVAL + 10;
  SetLength(Result.Revisions[0].Periods, 1);
  Result.Revisions[0].Periods[0].DateFrom := C_ARRIVAL - 10;
  Result.Revisions[0].Periods[0].DateTo := C_ARRIVAL + 10;
  SetLength(Result.Revisions[0].Rooms, 1);
  Result.Revisions[0].Rooms[0].RoomID := C_ROOM;
  Result.Revisions[0].Rooms[0].MaxAge := 11990;
  SetLength(Result.Revisions[0].Rooms[0].Paxes, 2);
  Result.Revisions[0].Rooms[0].Paxes[0].ContractPaxID := 1;
  Result.Revisions[0].Rooms[0].Paxes[0].Adult := 2;
  Result.Revisions[0].Rooms[0].Paxes[1].ContractPaxID := 2;
  Result.Revisions[0].Rooms[0].Paxes[1].Adult := 2;
  Result.Revisions[0].Rooms[0].Paxes[1].Child := 1;
  Result.Revisions[0].Rooms[0].Paxes[1].AgeTo[0] := 11990;
  SetLength(Result.Revisions[0].Rooms[0].Rates, 2);
  Result.Revisions[0].Rooms[0].Rates[0].Adult := 10000;
  Result.Revisions[0].Rooms[0].Rates[0].Total := 10000;
  Result.Revisions[0].Rooms[0].Rates[1].Adult := 10000;
  Result.Revisions[0].Rooms[0].Rates[1].Child := 5000;
  Result.Revisions[0].Rooms[0].Rates[1].Total := 15000;

  SetLength(Result.Days, 2);
  for LShare := 0 to 1 do
  begin
    Result.Days[LShare].RoomID := C_ROOM;
    Result.Days[LShare].OperatorID := LShare * C_OPERATOR;
    Result.Days[LShare].FirstDay := C_ARRIVAL;
    SetLength(Result.Days[LShare].Values, 3);
    for LIndex := 0 to 2 do
      Result.Days[LShare].Values[LIndex] := PackDay(4, 7, 2, False);
  end;
end;

procedure TSaleEngineTests.Search(AContract: TSaleContract);
var
  LContracts: TArray<ISaleContract>;
  LSnapshot: ISaleSnapshot;
begin
  SetLength(LContracts, 1);
  LContracts[0] := TSaleContractHolder.Create(AContract);
  LSnapshot := TSaleSnapshot.Create(LContracts);
  TSaleEngine.SearchHotel(LSnapshot.Hotels[LSnapshot.HotelIndex(C_HOTEL)], FQuery, FOffers);
end;

procedure TSaleEngineTests.Search_SumsNights;
begin
  Search(BuildContract);
  Assert.AreEqual(1, Integer(FOffers.Count));
  Assert.AreEqual(Int64(300000), FOffers[0].SellingTotal);
  Assert.AreEqual(Int64(300000), FOffers[0].BuyingTotal);
  Assert.AreEqual(4, FOffers[0].FreeRooms);
end;

procedure TSaleEngineTests.Search_AppliesPercentAction;
var
  LContract: TSaleContract;
begin
  LContract := BuildContract;
  SetLength(LContract.Actions, 1);
  LContract.Actions[0].ActionID := 1;
  LContract.Actions[0].CategoryID := 14107;
  LContract.Actions[0].IsPercent := True;
  LContract.Actions[0].ApplicationID := 14129;
  LContract.Actions[0].AffectingID := 13964;
  LContract.Actions[0].DateFrom := C_ARRIVAL;
  LContract.Actions[0].DateTo := C_ARRIVAL + 1;
  LContract.Actions[0].SalesFrom := C_ARRIVAL - 100;
  LContract.Actions[0].SalesTo := C_ARRIVAL;
  LContract.Actions[0].Amount := 10000;
  LContract.Actions[0].Rooms := [C_ROOM];
  SetLength(LContract.Actions[0].Operators, 1);
  LContract.Actions[0].Operators[0].OperatorID := C_OPERATOR;
  LContract.Actions[0].Operators[0].IsSelling := True;
  LContract.Actions[0].Operators[0].Calculation := -1;
  LContract.Actions[0].Operators[0].DateFrom := -1;
  LContract.Actions[0].Operators[0].DateTo := -1;
  LContract.Actions[0].Operators[0].SalesFrom := -1;
  LContract.Actions[0].Operators[0].SalesTo := -1;
  Search(LContract);
  // %10 indirim ilk iki gecede ve yalnızca satışta: 90 + 90 + 100
  Assert.AreEqual(Int64(280000), FOffers[0].SellingTotal);
  Assert.AreEqual(Int64(300000), FOffers[0].BuyingTotal);
end;

procedure TSaleEngineTests.Search_CountsChildByAge;
begin
  FQuery.ChildAges := [11];
  Search(BuildContract);
  Assert.AreEqual(Int64(450000), FOffers[0].SellingTotal);
  FOffers.Clear;
  // 12 yaş yetişkindir: 3 yetişkinlik kombinasyon yoktur.
  FQuery.ChildAges := [12];
  FQuery.AllStates := True;
  Search(BuildContract);
  Assert.AreEqual(C_SaleNoCombination, FOffers[0].State);
end;

procedure TSaleEngineTests.Search_IgnoresDepartureDay;
begin
  // Günler yalnızca üç gece için vardır; çıkış gününün satırı yoktur.
  Search(BuildContract);
  Assert.AreEqual(1, Integer(FOffers.Count));
  FOffers.Clear;
  FQuery.Nights := 4;
  FQuery.AllStates := True;
  Search(BuildContract);
  Assert.AreEqual(C_SaleNoAllotment, FOffers[0].State);
end;

procedure TSaleEngineTests.Search_SkipsStoppedNight;
var
  LContract: TSaleContract;
begin
  LContract := BuildContract;
  LContract.Days[1].Values[2] := PackDay(4, 7, 2, True);
  Search(LContract);
  Assert.AreEqual(0, Integer(FOffers.Count));
end;

procedure TSaleEngineTests.Search_RequiresOpenRoom;
var
  LContract: TSaleContract;
begin
  FQuery.AllStates := True;
  LContract := BuildContract;
  LContract.OperatorID := 99;
  LContract.ShareOperators := [C_OPERATOR];
  Search(LContract);
  Assert.AreEqual(C_SaleRoomClosed, FOffers[0].State);
  FOffers.Clear;
  LContract := BuildContract;
  LContract.OperatorID := 99;
  LContract.ShareOperators := [C_OPERATOR];
  LContract.OpenRooms := [PairKey(C_ROOM, C_OPERATOR)];
  Search(LContract);
  Assert.AreEqual(C_SaleSellable, FOffers[0].State);
end;

procedure TSaleEngineTests.Store_KeepsDaysOfReplacedContract;
var
  LContract: TSaleContract;
  LStore: TSaleStore;
begin
  LStore := TSaleStore.Create;
  try
    LStore.Reset([BuildContract]);
    LContract := BuildContract;
    LContract.Days := nil;
    LStore.ReplaceContracts([5], [LContract]);
    Assert.AreEqual(2, Integer(Length(LStore.Snapshot.Hotels[0].Contracts[0].Data.Days)));
    LStore.ReplaceContracts([5], nil);
    Assert.AreEqual(0, Integer(Length(LStore.Snapshot.Hotels)));
  finally
    LStore.Free;
  end;
end;

procedure TSaleEngineTests.Json_ReadsRequest;
var
  LRequest: TSaleRequest;
begin
  LRequest := TSaleJson.Parse('{"OperatorID":1125,"HotelIDs":[3,4],"ArrivalDate":"2027-06-19","Nights":7,'
    + '"Adult":2,"ChildAges":[7],"AllStates":true}', 46382);
  Assert.AreEqual(1125, LRequest.Query.OperatorID);
  Assert.AreEqual(2, Integer(Length(LRequest.HotelIDs)));
  Assert.AreEqual(Trunc(EncodeDate(2027, 6, 19)), Int64(LRequest.Query.ArrivalDay));
  Assert.AreEqual(46382, LRequest.Query.SoldDay);
  Assert.AreEqual(1, LRequest.Query.Rooms);
  Assert.AreEqual(7, LRequest.Query.ChildAges[0]);
  Assert.IsTrue(LRequest.Query.AllStates);
end;

procedure TSaleEngineTests.Json_RejectsMissingArrival;
begin
  Assert.WillRaise(
    procedure
    begin
      TSaleJson.Parse('{"OperatorID":1125,"Nights":7,"Adult":2}', 46382);
    end, ESaleRequest);
end;

procedure TSaleEngineTests.Json_WritesAmounts;
var
  LOffer: TSaleOffer;
  LText: string;
begin
  LOffer := Default(TSaleOffer);
  LOffer.HasSelling := True;
  LOffer.SellingTotal := 1234056;
  FOffers.Add(LOffer);
  LText := TEncoding.UTF8.GetString(TSaleJson.Write(FOffers));
  Assert.Contains(LText, '"SellingTotal":1234.056');
  Assert.Contains(LText, '"BuyingTotal":null');
end;

/// Entegratör: operatör ve satış günü istekten alınmaz, iç kullanım alanları okunmaz.
procedure TSaleEngineTests.Json_IntegratorIsBoundToKey;
var
  LRequest: TSaleRequest;
begin
  LRequest := TSaleJson.Parse('{"ArrivalDate":"2027-06-19","SoldDate":"2026-01-01","Nights":7,"Adult":2,'
    + '"AllStates":true,"IsCompanyCard":true,"IsExpedient":true}', 46382, 1125);
  Assert.AreEqual(1125, LRequest.Query.OperatorID);
  Assert.AreEqual(46382, LRequest.Query.SoldDay);
  Assert.IsFalse(LRequest.Query.AllStates or LRequest.Query.IsCompanyCard or LRequest.Query.IsExpedient);
  Assert.WillRaise(
    procedure
    begin
      TSaleJson.Parse('{"OperatorID":1126,"ArrivalDate":"2027-06-19","Nights":7,"Adult":2}', 46382, 1125);
    end, ESaleRequest);
end;

procedure TSaleEngineTests.Json_IntegratorSeesNoBuyingPrice;
var
  LOffer: TSaleOffer;
  LText: string;
begin
  LOffer := Default(TSaleOffer);
  LOffer.HasSelling := True;
  LOffer.SellingTotal := 1234056;
  LOffer.HasBuying := True;
  LOffer.BuyingTotal := 1000000;
  FOffers.Add(LOffer);
  LText := TEncoding.UTF8.GetString(TSaleJson.Write(FOffers, False));
  Assert.Contains(LText, '"SellingTotal":1234.056');
  Assert.IsFalse(LText.Contains('Buying'));
  Assert.IsFalse(LText.Contains('State'));
end;

initialization
  TDUnitX.RegisterTestFixture(TSaleEngineTests);

end.
