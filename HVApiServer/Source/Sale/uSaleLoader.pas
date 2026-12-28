unit uSaleLoader;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  uSaleEngine;

type
  /// Sonuç kümelerinin satırları. Bütün kolonlar tam sayıdır (Sql\113).
  TSaleReader = class abstract
  public
    /// Sonraki satır; False: küme bitti
    function Next: Boolean; virtual; abstract;
    /// Sonraki sonuç kümesi
    procedure NextSet; virtual; abstract;
    function Value(AColumn: Integer): Int64; virtual; abstract;
  end;

  /// [contract].[GetSaleCatalog] sonuçlarından kontratları kurar. Kolon sırası Sql\113 ile aynı olmalıdır.
  TSaleCatalogLoader = class
  strict private type
    TPlace = record
      Contract: TSaleContract;
      Revision: Integer;
      Room: Integer;
    end;
  strict private
    /// ActionID -> sıra (TPlace.Revision); RevisionID, ContractRoomID -> yer
    FActions: TDictionary<Integer, TPlace>;
    FContracts: TObjectDictionary<Integer, TSaleContract>;
    FPaxes: TDictionary<Integer, Integer>;
    FPeriods: TDictionary<Integer, Integer>;
    FReader: TSaleReader;
    FRevisions: TDictionary<Integer, TPlace>;
    FRooms: TDictionary<Integer, TPlace>;
    FVersion: Int64;
    procedure FinishRoom(const APlace: TPlace; APaxes: TList<TSalePax>);
    procedure ReadActionOperators;
    procedure ReadActionRooms;
    procedure ReadActions;
    procedure ReadCombos;
    procedure ReadContracts;
    procedure ReadOpenRooms;
    procedure ReadPaxes;
    procedure ReadPeriods;
    procedure ReadRates;
    procedure ReadRevisions;
    procedure ReadRooms;
    procedure ReadStayPays;
    procedure ReadValues;
    function Value(AColumn: Integer): Integer;
  public
    constructor Create(AReader: TSaleReader);
    destructor Destroy; override;
    /// ContractID sırasıyla; nesneler çağırana geçer.
    function Load: TArray<TSaleContract>;
    property Version: Int64 read FVersion;
  end;

  /// [contract].[GetSaleAllotments] satırlarını kontratların günlerine yazar. Kontratı bellekte olmayan satır atlanır.
  /// AContracts ContractID sırasında olmalıdır.
  TSaleAllotmentLoader = class
  public
    class function Load(AReader: TSaleReader; const AContracts: TArray<TSaleContract>): Integer; static;
  end;

function FindContract(const AContracts: TArray<TSaleContract>; AContractID: Integer): Integer;

implementation

function FindContract(const AContracts: TArray<TSaleContract>; AContractID: Integer): Integer;
var
  LHigh: Integer;
  LLow: Integer;
  LMiddle: Integer;
begin
  LLow := 0;
  LHigh := High(AContracts);
  while LLow <= LHigh do
  begin
    LMiddle := (LLow + LHigh) div 2;
    if AContracts[LMiddle].ContractID < AContractID then
      LLow := LMiddle + 1
    else
      LHigh := LMiddle - 1;
  end;
  Result := -1;
  if (LLow <= High(AContracts)) and (AContracts[LLow].ContractID = AContractID) then
    Result := LLow;
end;

{ TSaleCatalogLoader }

constructor TSaleCatalogLoader.Create(AReader: TSaleReader);
begin
  inherited Create;
  FReader := AReader;
  FActions := TDictionary<Integer, TPlace>.Create;
  FContracts := TObjectDictionary<Integer, TSaleContract>.Create([doOwnsValues]);
  FPaxes := TDictionary<Integer, Integer>.Create;
  FPeriods := TDictionary<Integer, Integer>.Create;
  FRevisions := TDictionary<Integer, TPlace>.Create;
  FRooms := TDictionary<Integer, TPlace>.Create;
end;

destructor TSaleCatalogLoader.Destroy;
begin
  FRooms.Free;
  FRevisions.Free;
  FPeriods.Free;
  FPaxes.Free;
  FContracts.Free;
  FActions.Free;
  inherited Destroy;
end;

function TSaleCatalogLoader.Value(AColumn: Integer): Integer;
begin
  Result := Integer(FReader.Value(AColumn));
end;

function TSaleCatalogLoader.Load: TArray<TSaleContract>;
var
  LIndex: Integer;
  LKeys: TArray<Integer>;
  LPair: TPair<Integer, TSaleContract>;
begin
  if FReader.Next then
    FVersion := FReader.Value(0);
  ReadContracts;
  ReadRevisions;
  ReadValues;
  ReadOpenRooms;
  ReadRooms;
  ReadPaxes;
  ReadPeriods;
  ReadRates;
  ReadActions;
  ReadActionOperators;
  ReadActionRooms;
  ReadCombos;
  ReadStayPays;

  LKeys := FContracts.Keys.ToArray;
  TArray.Sort<Integer>(LKeys);
  SetLength(Result, Length(LKeys));
  for LIndex := 0 to High(LKeys) do
  begin
    LPair := FContracts.ExtractPair(LKeys[LIndex]);
    Result[LIndex] := LPair.Value;
  end;
end;

procedure TSaleCatalogLoader.ReadContracts;
var
  LContract: TSaleContract;
begin
  FReader.NextSet;
  while FReader.Next do
  begin
    LContract := TSaleContract.Create;
    FContracts.Add(Value(0), LContract);
    LContract.ContractID := Value(0);
    LContract.HotelID := Value(1);
    LContract.OperatorID := Value(2);
    LContract.UsageID := Value(3);
    LContract.BuyingContractID := Value(4);
    LContract.BoardID := Value(5);
    LContract.CurrencyID := Value(6);
    LContract.ChildrenID := Value(7);
    LContract.InfantAge := Value(8);
    LContract.IsFreeSale := Value(9) = 1;
  end;
end;

procedure TSaleCatalogLoader.ReadRevisions;
var
  LPlace: TPlace;
  LRevision: TSaleRevision;
begin
  FReader.NextSet;
  while FReader.Next do
    if FContracts.TryGetValue(Value(0), LPlace.Contract) then
    begin
      LRevision := Default(TSaleRevision);
      LRevision.RevisionID := Value(1);
      LRevision.DateFrom := Value(2);
      LRevision.DateTo := Value(3);
      LRevision.SalesFrom := Value(4);
      LRevision.SalesTo := Value(5);
      LPlace.Revision := Length(LPlace.Contract.Revisions);
      LPlace.Room := -1;
      SetLength(LPlace.Contract.Revisions, LPlace.Revision + 1);
      LPlace.Contract.Revisions[LPlace.Revision] := LRevision;
      FRevisions.Add(LRevision.RevisionID, LPlace);
    end;
end;

/// Paylaşılan operatörler (1) ve ülkeler (2)
procedure TSaleCatalogLoader.ReadValues;
var
  LContract: TSaleContract;
  LCount: Integer;
begin
  FReader.NextSet;
  while FReader.Next do
    if FContracts.TryGetValue(Value(0), LContract) then
      if Value(1) = 1 then
      begin
        LCount := Length(LContract.ShareOperators);
        SetLength(LContract.ShareOperators, LCount + 1);
        LContract.ShareOperators[LCount] := Value(2);
      end
      else
      begin
        LCount := Length(LContract.Countries);
        SetLength(LContract.Countries, LCount + 1);
        LContract.Countries[LCount] := Value(2);
      end;
end;

procedure TSaleCatalogLoader.ReadOpenRooms;
var
  LContract: TSaleContract;
  LCount: Integer;
begin
  FReader.NextSet;
  while FReader.Next do
    if FContracts.TryGetValue(Value(0), LContract) then
    begin
      LCount := Length(LContract.OpenRooms);
      SetLength(LContract.OpenRooms, LCount + 1);
      LContract.OpenRooms[LCount] := PairKey(Value(1), Value(2));
    end;
end;

procedure TSaleCatalogLoader.ReadRooms;
var
  LPlace: TPlace;
  LRevision: ^TSaleRevision;
  LRoom: TSaleRoom;
begin
  FReader.NextSet;
  while FReader.Next do
    if FRevisions.TryGetValue(Value(1), LPlace) then
    begin
      LRoom := Default(TSaleRoom);
      LRoom.ContractRoomID := Value(2);
      LRoom.RoomID := Value(3);
      LRoom.ExtraInfant := Value(4) = 1;
      LRoom.InfantMax := Value(5);
      // Çocuk kombinasyonu olmayan oda için; kombinasyonlar okununca FinishRoom'da düzeltilir.
      LRoom.MaxAge := C_DefaultMaxAge;
      LRoom.ChildrenAsAdult := Value(6) > 0;
      LRevision := @LPlace.Contract.Revisions[LPlace.Revision];
      LPlace.Room := Length(LRevision.Rooms);
      SetLength(LRevision.Rooms, LPlace.Room + 1);
      LRevision.Rooms[LPlace.Room] := LRoom;
      FRooms.Add(LRoom.ContractRoomID, LPlace);
    end;
end;

procedure TSaleCatalogLoader.FinishRoom(const APlace: TPlace; APaxes: TList<TSalePax>);
var
  LAge: Integer;
  LIndex: Integer;
  LMaxAge: Integer;
  LPax: TSalePax;
  LRoom: ^TSaleRoom;
begin
  LRoom := @APlace.Contract.Revisions[APlace.Revision].Rooms[APlace.Room];
  LRoom.Paxes := APaxes.ToArray;
  LMaxAge := -1;
  for LIndex := 0 to APaxes.Count - 1 do
  begin
    LPax := APaxes[LIndex];
    FPaxes.Add(LPax.ContractPaxID, LIndex);
    if LPax.Child >= 1 then
      for LAge in LPax.AgeTo do
        if LAge > LMaxAge then
          LMaxAge := LAge;
  end;
  if LMaxAge >= 0 then
  begin
    LRoom.MaxAge := LMaxAge;
    LRoom.ChildrenAsAdult := False;
  end;
  APaxes.Clear;
end;

procedure TSaleCatalogLoader.ReadPaxes;
var
  LIndex: Integer;
  LIsKnown: Boolean;
  LPax: TSalePax;
  LPaxes: TList<TSalePax>;
  LPlace: TPlace;
  LRoomID: Integer;
begin
  FReader.NextSet;
  LRoomID := -1;
  LIsKnown := False;
  LPaxes := TList<TSalePax>.Create;
  try
    while FReader.Next do
    begin
      if Value(0) <> LRoomID then
      begin
        if LIsKnown then
          FinishRoom(LPlace, LPaxes);
        LRoomID := Value(0);
        LIsKnown := FRooms.TryGetValue(LRoomID, LPlace);
      end;
      if LIsKnown then
      begin
        LPax.ContractPaxID := Value(1);
        LPax.Adult := Value(2);
        LPax.Child := Value(3);
        for LIndex := 0 to 4 do
        begin
          LPax.AgeFrom[LIndex] := Value(4 + LIndex * 2);
          LPax.AgeTo[LIndex] := Value(5 + LIndex * 2);
        end;
        LPaxes.Add(LPax);
      end;
    end;
    if LIsKnown then
      FinishRoom(LPlace, LPaxes);
  finally
    LPaxes.Free;
  end;
end;

procedure TSaleCatalogLoader.ReadPeriods;
var
  LPeriod: TSalePeriod;
  LPlace: TPlace;
  LRevision: ^TSaleRevision;
begin
  FReader.NextSet;
  while FReader.Next do
    if FRevisions.TryGetValue(Value(0), LPlace) then
    begin
      LPeriod.PeriodID := Value(1);
      LPeriod.DateFrom := Value(2);
      LPeriod.DateTo := Value(3);
      LRevision := @LPlace.Contract.Revisions[LPlace.Revision];
      FPeriods.Add(LPeriod.PeriodID, Length(LRevision.Periods));
      SetLength(LRevision.Periods, Length(LRevision.Periods) + 1);
      LRevision.Periods[High(LRevision.Periods)] := LPeriod;
    end;
end;

procedure TSaleCatalogLoader.ReadRates;
var
  LCount: Integer;
  LIsKnown: Boolean;
  LPax: Integer;
  LPeriod: Integer;
  LPlace: TPlace;
  LRate: TSaleRate;
  LRoom: ^TSaleRoom;
  LRoomID: Integer;
begin
  FReader.NextSet;
  LRoomID := -1;
  LRoom := nil;
  LCount := 0;
  LIsKnown := False;
  while FReader.Next do
  begin
    if Value(0) <> LRoomID then
    begin
      LRoomID := Value(0);
      LIsKnown := FRooms.TryGetValue(LRoomID, LPlace);
      if LIsKnown then
      begin
        LRoom := @LPlace.Contract.Revisions[LPlace.Revision].Rooms[LPlace.Room];
        LCount := Length(LPlace.Contract.Revisions[LPlace.Revision].Periods);
        SetLength(LRoom.Rates, Length(LRoom.Paxes) * LCount);
      end;
    end;
    if LIsKnown and FPaxes.TryGetValue(Value(1), LPax) and FPeriods.TryGetValue(Value(2), LPeriod) then
    begin
      LRate.Adult := Value(3);
      LRate.Child := Value(4);
      LRate.Total := Value(5);
      LRoom.Rates[LPax * LCount + LPeriod] := LRate;
    end;
  end;
end;

procedure TSaleCatalogLoader.ReadActions;
var
  LAction: TSaleAction;
  LPlace: TPlace;
begin
  FReader.NextSet;
  while FReader.Next do
    if FContracts.TryGetValue(Value(0), LPlace.Contract) then
    begin
      LAction := Default(TSaleAction);
      LAction.ActionID := Value(1);
      LAction.CategoryID := Value(2);
      LAction.IsPercent := Value(3) = 1;
      LAction.IsAmount := Value(4) = 1;
      LAction.ApplicationID := Value(5);
      LAction.AffectingID := Value(6);
      LAction.RelationID := Value(7);
      LAction.OptionID := Value(8);
      LAction.BoardID := Value(9);
      LAction.Calculation := Value(10);
      LAction.DateFrom := Value(11);
      LAction.DateTo := Value(12);
      LAction.SalesFrom := Value(13);
      LAction.SalesTo := Value(14);
      LAction.Signed := Value(15);
      LAction.Amount := FReader.Value(16);
      LAction.ChildAmount := FReader.Value(17);
      LAction.ChildAgeFrom := Value(18);
      LAction.ChildAgeTo := Value(19);
      LAction.DayAgeMin := Value(20);
      LAction.DayAgeMax := Value(21);
      LPlace.Revision := Length(LPlace.Contract.Actions);
      LPlace.Room := -1;
      SetLength(LPlace.Contract.Actions, LPlace.Revision + 1);
      LPlace.Contract.Actions[LPlace.Revision] := LAction;
      FActions.Add(LAction.ActionID, LPlace);
    end;
end;

procedure TSaleCatalogLoader.ReadActionOperators;
var
  LAction: ^TSaleAction;
  LOperator: TSaleActionOperator;
  LPlace: TPlace;
begin
  FReader.NextSet;
  while FReader.Next do
    if FActions.TryGetValue(Value(0), LPlace) then
    begin
      LOperator.OperatorID := Value(1);
      LOperator.IsBuying := Value(2) = 1;
      LOperator.IsSelling := Value(3) = 1;
      LOperator.HasAmount := Value(4) = 1;
      LOperator.Amount := FReader.Value(5);
      LOperator.Calculation := Value(6);
      LOperator.DateFrom := Value(7);
      LOperator.DateTo := Value(8);
      LOperator.SalesFrom := Value(9);
      LOperator.SalesTo := Value(10);
      LAction := @LPlace.Contract.Actions[LPlace.Revision];
      SetLength(LAction.Operators, Length(LAction.Operators) + 1);
      LAction.Operators[High(LAction.Operators)] := LOperator;
    end;
end;

procedure TSaleCatalogLoader.ReadActionRooms;
var
  LAction: ^TSaleAction;
  LPlace: TPlace;
begin
  FReader.NextSet;
  while FReader.Next do
    if FActions.TryGetValue(Value(0), LPlace) then
    begin
      LAction := @LPlace.Contract.Actions[LPlace.Revision];
      SetLength(LAction.Rooms, Length(LAction.Rooms) + 1);
      LAction.Rooms[High(LAction.Rooms)] := Value(1);
    end;
end;

procedure TSaleCatalogLoader.ReadCombos;
var
  LAction: ^TSaleAction;
  LPlace: TPlace;
begin
  FReader.NextSet;
  while FReader.Next do
    if FActions.TryGetValue(Value(0), LPlace) then
    begin
      LAction := @LPlace.Contract.Actions[LPlace.Revision];
      SetLength(LAction.Others, Length(LAction.Others) + 1);
      LAction.Others[High(LAction.Others)] := Value(1);
    end;
end;

procedure TSaleCatalogLoader.ReadStayPays;
var
  LAction: ^TSaleAction;
  LPlace: TPlace;
  LStayPay: TSaleStayPay;
begin
  FReader.NextSet;
  while FReader.Next do
    if FActions.TryGetValue(Value(0), LPlace) then
    begin
      LStayPay.Stay := Value(1);
      LStayPay.Pay := Value(2);
      LAction := @LPlace.Contract.Actions[LPlace.Revision];
      SetLength(LAction.StayPays, Length(LAction.StayPays) + 1);
      LAction.StayPays[High(LAction.StayPays)] := LStayPay;
    end;
end;

{ TSaleAllotmentLoader }

/// Satırlar kontrat, oda, operatör sırasındadır; aynı üçlünün aralıkları tek diziye yazılır.
class function TSaleAllotmentLoader.Load(AReader: TSaleReader; const AContracts: TArray<TSaleContract>): Integer;
var
  LContract: TSaleContract;
  LContractID: Integer;
  LDays: TSaleDays;
  LFirst: Integer;
  LIndex: Integer;
  LIsOpen: Boolean;
  LList: TList<TSaleDays>;
  LOffset: Integer;
  LOperatorID: Integer;
  LPacked: Cardinal;
  LRoomID: Integer;

  procedure CloseDays;
  begin
    if LIsOpen then
      LList.Add(LDays);
    LIsOpen := False;
  end;

  procedure CloseContract;
  begin
    CloseDays;
    if (LContract <> nil) and (LList.Count > 0) then
      LContract.Days := LList.ToArray;
    LList.Clear;
  end;

  /// Diziyi [AFrom, ATo] günlerini kapsayacak kadar büyütür; araya giren günler "satır yok" kalır.
  procedure Extend(AFrom, ATo: Integer);
  var
    LOld: TArray<Cardinal>;
  begin
    if AFrom < LDays.FirstDay then
    begin
      LOld := LDays.Values;
      LDays.Values := nil;
      SetLength(LDays.Values, Length(LOld) + LDays.FirstDay - AFrom);
      if LOld <> nil then
        Move(LOld[0], LDays.Values[LDays.FirstDay - AFrom], Length(LOld) * SizeOf(Cardinal));
      LDays.FirstDay := AFrom;
    end;
    if ATo - LDays.FirstDay > High(LDays.Values) then
      SetLength(LDays.Values, ATo - LDays.FirstDay + 1);
  end;

begin
  Result := 0;
  LContract := nil;
  LContractID := -1;
  LIsOpen := False;
  LList := TList<TSaleDays>.Create;
  try
    while AReader.Next do
    begin
      if Integer(AReader.Value(0)) <> LContractID then
      begin
        CloseContract;
        LContractID := Integer(AReader.Value(0));
        LContract := nil;
        LIndex := FindContract(AContracts, LContractID);
        if LIndex >= 0 then
          LContract := AContracts[LIndex];
      end;
      if LContract <> nil then
      begin
        LRoomID := Integer(AReader.Value(1));
        LOperatorID := Integer(AReader.Value(2));
        LFirst := Integer(AReader.Value(3));
        if LIsOpen and ((LDays.RoomID <> LRoomID) or (LDays.OperatorID <> LOperatorID)) then
          CloseDays;
        if not LIsOpen then
        begin
          LDays := Default(TSaleDays);
          LDays.RoomID := LRoomID;
          LDays.OperatorID := LOperatorID;
          LDays.FirstDay := LFirst;
          LIsOpen := True;
        end;
        Extend(LFirst, LFirst + Integer(AReader.Value(4)) - 1);
        LPacked := PackDay(Integer(AReader.Value(5)), Integer(AReader.Value(6)), Integer(AReader.Value(7)),
          AReader.Value(8) = 1);
        for LOffset := 0 to Integer(AReader.Value(4)) - 1 do
          LDays.Values[LFirst - LDays.FirstDay + LOffset] := LPacked;
        Inc(Result, Integer(AReader.Value(4)));
      end;
    end;
    CloseContract;
  finally
    LList.Free;
  end;
end;

end.
