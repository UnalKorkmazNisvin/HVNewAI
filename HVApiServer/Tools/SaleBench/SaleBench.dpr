program SaleBench;

{$APPTYPE CONSOLE}

/// Satış aramasının (JSON okuma, hesap, JSON yazma) eşzamanlı hızını veritabanı ve ağ olmadan ölçer. Veri yapaydır:
/// 700 otel, otel başına 2 kontrat, 6 oda, 3 kombinasyon, 8 dönem, 6 aksiyon.
///
///   SaleBench.exe                 Windows heap'i (uApiHeap)
///   SaleBench.exe /delphiheap     Delphi'nin bellek yöneticisi
///   SaleBench.exe /delphiheap /spin   aynısı, kilit beklerken uyumadan

uses
  uApiHeap in '..\..\Source\Core\uApiHeap.pas',
  System.SysUtils,
  System.Classes,
  System.Math,
  System.Diagnostics,
  System.Generics.Collections,
  uSaleEngine in '..\..\Source\Sale\uSaleEngine.pas',
  uSaleLoader in '..\..\Source\Sale\uSaleLoader.pas',
  uSaleStore in '..\..\Source\Sale\uSaleStore.pas',
  uSaleJson in '..\..\Source\Sale\uSaleJson.pas';

const
  C_ARRIVAL = 46600;
  C_HOTELS = 700;
  C_OPERATOR = 1;
  C_SECONDS = 3;
  C_TODAY = 46382;

type
  TBenchThread = class(TThread)
  strict private
    FHotels: Integer;
    FOffers: Int64;
    FSeed: Integer;
    FSnapshot: ISaleSnapshot;
    FTimes: TList<Double>;
    function BuildBody(AIndex: Integer): string;
    procedure SearchOnce(AIndex: Integer);
  protected
    procedure Execute; override;
  public
    constructor Create(const ASnapshot: ISaleSnapshot; AHotels, ASeed: Integer);
    destructor Destroy; override;
    property Offers: Int64 read FOffers;
    property Times: TList<Double> read FTimes;
  end;

constructor TBenchThread.Create(const ASnapshot: ISaleSnapshot; AHotels, ASeed: Integer);
begin
  inherited Create(True);
  FSnapshot := ASnapshot;
  FHotels := AHotels;
  FSeed := ASeed;
  FTimes := TList<Double>.Create;
  FTimes.Capacity := 1000000;
end;

destructor TBenchThread.Destroy;
begin
  inherited;
  FTimes.Free;
end;

function TBenchThread.BuildBody(AIndex: Integer): string;
var
  LHotel: Integer;
  LText: TStringBuilder;
begin
  LText := TStringBuilder.Create;
  try
    LText.Append('{"OperatorID":1,"ArrivalDate":"2027-07-31","Nights":').Append(3 + AIndex mod 12);
    LText.Append(',"Adult":2,"ChildAges":[7],"HotelIDs":[');
    for LHotel := 0 to FHotels - 1 do
    begin
      if LHotel > 0 then
        LText.Append(',');
      LText.Append((AIndex * 31 + LHotel * 7) mod C_HOTELS + 1);
    end;
    Result := LText.Append(']}').ToString;
  finally
    LText.Free;
  end;
end;

procedure TBenchThread.SearchOnce(AIndex: Integer);
var
  LHotelID: Integer;
  LHotels: TArray<TSaleHotel>;
  LIndex: Integer;
  LOffers: TList<TSaleOffer>;
  LRequest: TSaleRequest;
begin
  LRequest := TSaleJson.Parse(BuildBody(AIndex), C_TODAY);
  LHotels := FSnapshot.Hotels;
  LOffers := TList<TSaleOffer>.Create;
  try
    for LHotelID in LRequest.HotelIDs do
    begin
      LIndex := FSnapshot.HotelIndex(LHotelID);
      if LIndex >= 0 then
        TSaleEngine.SearchHotel(LHotels[LIndex], LRequest.Query, LOffers);
    end;
    Inc(FOffers, LOffers.Count);
    if Length(TSaleJson.Write(LOffers)) = 0 then
      raise Exception.Create('Empty result');
  finally
    LOffers.Free;
  end;
end;

procedure TBenchThread.Execute;
var
  LIndex: Integer;
  LTotal: TStopwatch;
  LWatch: TStopwatch;
begin
  LIndex := FSeed * 7919;
  LTotal := TStopwatch.StartNew;
  while LTotal.ElapsedMilliseconds < C_SECONDS * 1000 do
  begin
    LWatch := TStopwatch.StartNew;
    SearchOnce(LIndex);
    FTimes.Add(LWatch.Elapsed.TotalMilliseconds);
    Inc(LIndex);
  end;
end;

procedure AddRooms(var ARevision: TSaleRevision);
var
  LPax: Integer;
  LPeriod: Integer;
  LRate: Integer;
  LRoom: Integer;
begin
  SetLength(ARevision.Periods, 8);
  for LPeriod := 0 to 7 do
  begin
    ARevision.Periods[LPeriod].PeriodID := LPeriod + 1;
    ARevision.Periods[LPeriod].DateFrom := C_TODAY + LPeriod * 46;
    ARevision.Periods[LPeriod].DateTo := C_TODAY + LPeriod * 46 + 45;
  end;
  SetLength(ARevision.Rooms, 6);
  for LRoom := 0 to 5 do
  begin
    ARevision.Rooms[LRoom].RoomID := LRoom + 1;
    ARevision.Rooms[LRoom].MaxAge := 11990;
    SetLength(ARevision.Rooms[LRoom].Paxes, 3);
    for LPax := 0 to 2 do
    begin
      ARevision.Rooms[LRoom].Paxes[LPax].ContractPaxID := LPax + 1;
      ARevision.Rooms[LRoom].Paxes[LPax].Adult := 2;
      ARevision.Rooms[LRoom].Paxes[LPax].Child := LPax;
      ARevision.Rooms[LRoom].Paxes[LPax].AgeTo[0] := 11990;
      ARevision.Rooms[LRoom].Paxes[LPax].AgeTo[1] := 11990;
    end;
    SetLength(ARevision.Rooms[LRoom].Rates, 24);
    for LRate := 0 to 23 do
    begin
      ARevision.Rooms[LRoom].Rates[LRate].Adult := 10000 + LRate * 100;
      ARevision.Rooms[LRoom].Rates[LRate].Child := 2500;
      ARevision.Rooms[LRoom].Rates[LRate].Total := 12500 + LRate * 100;
    end;
  end;
end;

procedure AddActions(AContract: TSaleContract);
var
  LAction: Integer;
begin
  SetLength(AContract.Actions, 6);
  for LAction := 0 to 5 do
  begin
    AContract.Actions[LAction].ActionID := LAction + 1;
    AContract.Actions[LAction].CategoryID := 14107;
    AContract.Actions[LAction].IsPercent := True;
    AContract.Actions[LAction].ApplicationID := 14129;
    AContract.Actions[LAction].AffectingID := 13964;
    AContract.Actions[LAction].DateFrom := C_TODAY;
    AContract.Actions[LAction].DateTo := C_TODAY + 365;
    AContract.Actions[LAction].SalesFrom := C_TODAY - 100;
    AContract.Actions[LAction].SalesTo := C_TODAY + 365;
    AContract.Actions[LAction].Amount := 5000;
    AContract.Actions[LAction].Rooms := [1, 2, 3, 4, 5, 6];
    SetLength(AContract.Actions[LAction].Operators, 1);
    AContract.Actions[LAction].Operators[0].OperatorID := C_OPERATOR;
    AContract.Actions[LAction].Operators[0].IsSelling := True;
    AContract.Actions[LAction].Operators[0].Calculation := -1;
    AContract.Actions[LAction].Operators[0].DateFrom := -1;
    AContract.Actions[LAction].Operators[0].DateTo := -1;
    AContract.Actions[LAction].Operators[0].SalesFrom := -1;
    AContract.Actions[LAction].Operators[0].SalesTo := -1;
  end;
end;

function BuildContract(AContractID: Integer): TSaleContract;
var
  LDay: Integer;
  LPlace: Integer;
begin
  Result := TSaleContract.Create;
  Result.ContractID := AContractID;
  Result.HotelID := AContractID div 2 + 1;
  Result.OperatorID := C_OPERATOR;
  Result.UsageID := 13806;
  Result.BoardID := 100497;
  Result.ChildrenID := 21922;
  Result.InfantAge := 1990;
  SetLength(Result.Revisions, 1);
  Result.Revisions[0].RevisionID := AContractID;
  Result.Revisions[0].DateFrom := C_TODAY;
  Result.Revisions[0].DateTo := C_TODAY + 365;
  Result.Revisions[0].SalesFrom := C_TODAY - 100;
  Result.Revisions[0].SalesTo := C_TODAY + 365;
  AddRooms(Result.Revisions[0]);
  AddActions(Result);
  SetLength(Result.Days, 12);
  for LPlace := 0 to 11 do
  begin
    Result.Days[LPlace].RoomID := LPlace div 2 + 1;
    Result.Days[LPlace].OperatorID := LPlace mod 2;
    Result.Days[LPlace].FirstDay := C_TODAY;
    SetLength(Result.Days[LPlace].Values, 366);
    for LDay := 0 to 365 do
      Result.Days[LPlace].Values[LDay] := PackDay(5, 0, 1, False);
  end;
end;

procedure Measure(const ASnapshot: ISaleSnapshot; AHotels, AThreads: Integer);
var
  LAll: TList<Double>;
  LIndex: Integer;
  LOffers: Int64;
  LThreads: TObjectList<TBenchThread>;
begin
  LThreads := TObjectList<TBenchThread>.Create;
  try
    for LIndex := 0 to AThreads - 1 do
      LThreads.Add(TBenchThread.Create(ASnapshot, AHotels, LIndex));
    for LIndex := 0 to AThreads - 1 do
      LThreads[LIndex].Start;
    LAll := TList<Double>.Create;
    try
      LOffers := 0;
      for LIndex := 0 to AThreads - 1 do
      begin
        LThreads[LIndex].WaitFor;
        LAll.AddRange(LThreads[LIndex].Times);
        Inc(LOffers, LThreads[LIndex].Offers);
      end;
      LAll.Sort;
      Writeln(Format('%d|%d|%d|%.3f|%.3f|%.3f|%.3f|%.1f', [AHotels, AThreads, LAll.Count div C_SECONDS,
        LAll[(LAll.Count - 1) div 2], LAll[Trunc((LAll.Count - 1) * 0.95)], LAll[Trunc((LAll.Count - 1) * 0.99)],
        LAll.Last, LOffers / LAll.Count], TFormatSettings.Invariant));
    finally
      LAll.Free;
    end;
  finally
    LThreads.Free;
  end;
end;

procedure Run;
var
  LContracts: TArray<TSaleContract>;
  LHotels: Integer;
  LIndex: Integer;
  LStore: TSaleStore;
  LThreads: Integer;
begin
  NeverSleepOnMMThreadContention := FindCmdLineSwitch('spin');
  Writeln(Format('WindowsHeap=%s Spin=%s Processors=%d', [BoolToStr(IsWindowsHeap, True),
    BoolToStr(NeverSleepOnMMThreadContention, True), CPUCount]));
  SetLength(LContracts, C_HOTELS * 2);
  for LIndex := 0 to High(LContracts) do
    LContracts[LIndex] := BuildContract(LIndex);
  LStore := TSaleStore.Create;
  try
    LStore.Reset(LContracts);
    Writeln('Hotels|Threads|PerSecond|P50Ms|P95Ms|P99Ms|MaxMs|OffersPerSearch');
    for LHotels in [1, 50] do
      for LThreads in [1, 8, 32] do
        Measure(LStore.Snapshot, LHotels, LThreads);
  finally
    LStore.Free;
  end;
end;

begin
  try
    Run;
  except
    on E: Exception do
    begin
      Writeln(E.ClassName + ': ' + E.Message);
      ExitCode := 1;
    end;
  end;
end.
