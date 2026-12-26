unit uSaleStore;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  System.Generics.Collections,
  uSaleEngine,
  uSaleLoader;

type
  /// Bellekteki satış verisinin sahibi. Yazma metotları tek thread'den çağrılır (uSaleMemory); Snapshot her
  /// thread'den alınabilir. Alınan görüntü, arama bitene kadar kontratları yaşatır.
  TSaleStore = class
  strict private
    FContracts: TArray<TSaleContract>;
    FHolders: TArray<ISaleContract>;
    FLock: TCriticalSection;
    FSnapshot: ISaleSnapshot;
    procedure Publish(const AHolders: TArray<ISaleContract>);
    class procedure WriteDay(AContract: TSaleContract; AReader: TSaleReader); static;
    class function WriteDayInPlace(AContract: TSaleContract; AReader: TSaleReader): Boolean; static;
  public
    constructor Create;
    destructor Destroy; override;
    /// [contract].[GetSaleAllotmentChanges] satırlarını uygular; değişen gün sayısını döndürür.
    function ApplyDays(AReader: TSaleReader): Integer;
    /// AContractIDs yerine ALoaded konur. ALoaded'da olmayan artık satılmıyordur. Bellekte olan kontratın günleri
    /// yenisine geçer.
    procedure ReplaceContracts(const AContractIDs: TArray<Integer>; const ALoaded: TArray<TSaleContract>);
    /// Bütün veriyi değiştirir; ALoaded ContractID sırasında ve günleri yüklenmiş olmalıdır.
    procedure Reset(const ALoaded: TArray<TSaleContract>);
    /// Bellekte günleri olmayan kontratlar
    function WithoutDays(const ALoaded: TArray<TSaleContract>): TArray<TSaleContract>;
    /// Veri henüz yüklenmediyse nil
    function Snapshot: ISaleSnapshot;
  end;

implementation

const
  // [GetSaleAllotmentChanges] kolonları
  C_ContractID = 1;
  C_RoomID = 2;
  C_OperatorID = 3;
  C_StayDay = 4;
  C_FreeRooms = 5;
  C_ReleaseDays = 6;
  C_MinStay = 7;
  C_IsStopped = 8;
  C_IsMissing = 9;

function ReadDay(AReader: TSaleReader): Cardinal;
begin
  Result := 0;
  if AReader.Value(C_IsMissing) = 0 then
    Result := PackDay(Integer(AReader.Value(C_FreeRooms)), Integer(AReader.Value(C_ReleaseDays)),
      Integer(AReader.Value(C_MinStay)), AReader.Value(C_IsStopped) = 1);
end;

constructor TSaleStore.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
end;

destructor TSaleStore.Destroy;
begin
  FSnapshot := nil;
  FHolders := nil;
  FLock.Free;
  inherited Destroy;
end;

function TSaleStore.Snapshot: ISaleSnapshot;
begin
  FLock.Enter;
  try
    Result := FSnapshot;
  finally
    FLock.Leave;
  end;
end;

procedure TSaleStore.Publish(const AHolders: TArray<ISaleContract>);
var
  LIndex: Integer;
  LOld: ISaleSnapshot;
  LSnapshot: ISaleSnapshot;
begin
  LSnapshot := TSaleSnapshot.Create(AHolders);
  FHolders := AHolders;
  SetLength(FContracts, Length(AHolders));
  for LIndex := 0 to High(AHolders) do
    FContracts[LIndex] := AHolders[LIndex].Data;
  FLock.Enter;
  try
    // Eski görüntünün serbest kalması kilit dışında olsun
    LOld := FSnapshot;
    FSnapshot := LSnapshot;
  finally
    FLock.Leave;
  end;
end;

procedure TSaleStore.Reset(const ALoaded: TArray<TSaleContract>);
var
  LHolders: TArray<ISaleContract>;
  LIndex: Integer;
begin
  SetLength(LHolders, Length(ALoaded));
  for LIndex := 0 to High(ALoaded) do
    LHolders[LIndex] := TSaleContractHolder.Create(ALoaded[LIndex]);
  Publish(LHolders);
end;

function TSaleStore.WithoutDays(const ALoaded: TArray<TSaleContract>): TArray<TSaleContract>;
var
  LContract: TSaleContract;
  LList: TList<TSaleContract>;
begin
  LList := TList<TSaleContract>.Create;
  try
    for LContract in ALoaded do
      if FindContract(FContracts, LContract.ContractID) < 0 then
        LList.Add(LContract);
    Result := LList.ToArray;
  finally
    LList.Free;
  end;
end;

procedure TSaleStore.ReplaceContracts(const AContractIDs: TArray<Integer>; const ALoaded: TArray<TSaleContract>);
var
  LChanged: TDictionary<Integer, Boolean>;
  LContract: TSaleContract;
  LContractID: Integer;
  LHolder: ISaleContract;
  LIndex: Integer;
  LMerged: TList<ISaleContract>;
  LNext: Integer;
begin
  LChanged := TDictionary<Integer, Boolean>.Create;
  LMerged := TList<ISaleContract>.Create;
  try
    for LContractID in AContractIDs do
      LChanged.AddOrSetValue(LContractID, True);
    for LContract in ALoaded do
    begin
      LChanged.AddOrSetValue(LContract.ContractID, True);
      LIndex := FindContract(FContracts, LContract.ContractID);
      if LIndex >= 0 then
        LContract.Days := FContracts[LIndex].Days;
    end;
    // İki sıralı liste birleştirilir.
    LNext := 0;
    for LHolder in FHolders do
      if not LChanged.ContainsKey(LHolder.Data.ContractID) then
      begin
        while (LNext <= High(ALoaded)) and (ALoaded[LNext].ContractID < LHolder.Data.ContractID) do
        begin
          LMerged.Add(TSaleContractHolder.Create(ALoaded[LNext]));
          Inc(LNext);
        end;
        LMerged.Add(LHolder);
      end;
    while LNext <= High(ALoaded) do
    begin
      LMerged.Add(TSaleContractHolder.Create(ALoaded[LNext]));
      Inc(LNext);
    end;
    Publish(LMerged.ToArray);
  finally
    LMerged.Free;
    LChanged.Free;
  end;
end;

class function TSaleStore.WriteDayInPlace(AContract: TSaleContract; AReader: TSaleReader): Boolean;
var
  LIndex: Integer;
  LPosition: Integer;
begin
  Result := False;
  LIndex := AContract.FindDays(Integer(AReader.Value(C_RoomID)), Integer(AReader.Value(C_OperatorID)));
  if LIndex >= 0 then
  begin
    LPosition := Integer(AReader.Value(C_StayDay)) - AContract.Days[LIndex].FirstDay;
    Result := (LPosition >= 0) and (LPosition <= High(AContract.Days[LIndex].Values));
    if Result then
      AContract.Days[LIndex].Values[LPosition] := ReadDay(AReader);
  end;
end;

/// Kontratta karşılığı olmayan gün: yeni oda / operatör satırı ya da genişleyen tarih aralığı. AContract henüz
/// yayınlanmamış kopyadır.
class procedure TSaleStore.WriteDay(AContract: TSaleContract; AReader: TSaleReader);
var
  LDays: TSaleDays;
  LIndex: Integer;
  LKey: Int64;
  LOld: TArray<Cardinal>;
  LStayDay: Integer;
begin
  LStayDay := Integer(AReader.Value(C_StayDay));
  LIndex := AContract.FindDays(Integer(AReader.Value(C_RoomID)), Integer(AReader.Value(C_OperatorID)));
  if LIndex < 0 then
  begin
    LDays := Default(TSaleDays);
    LDays.RoomID := Integer(AReader.Value(C_RoomID));
    LDays.OperatorID := Integer(AReader.Value(C_OperatorID));
    LDays.FirstDay := LStayDay;
    LKey := PairKey(LDays.RoomID, LDays.OperatorID);
    LIndex := Length(AContract.Days);
    SetLength(AContract.Days, LIndex + 1);
    while (LIndex > 0)
      and (PairKey(AContract.Days[LIndex - 1].RoomID, AContract.Days[LIndex - 1].OperatorID) > LKey) do
    begin
      AContract.Days[LIndex] := AContract.Days[LIndex - 1];
      Dec(LIndex);
    end;
  end
  else
    LDays := AContract.Days[LIndex];

  LOld := LDays.Values;
  LDays.Values := nil;
  if LStayDay < LDays.FirstDay then
  begin
    SetLength(LDays.Values, Length(LOld) + LDays.FirstDay - LStayDay);
    if LOld <> nil then
      Move(LOld[0], LDays.Values[LDays.FirstDay - LStayDay], Length(LOld) * SizeOf(Cardinal));
    LDays.FirstDay := LStayDay;
  end
  else
  begin
    SetLength(LDays.Values, LStayDay - LDays.FirstDay + 1);
    if LOld <> nil then
      Move(LOld[0], LDays.Values[0], Length(LOld) * SizeOf(Cardinal));
  end;
  LDays.Values[LStayDay - LDays.FirstDay] := ReadDay(AReader);
  AContract.Days[LIndex] := LDays;
end;

function TSaleStore.ApplyDays(AReader: TSaleReader): Integer;
var
  LClone: TSaleContract;
  LContract: TSaleContract;
  LContractID: Integer;
  LHolders: TArray<ISaleContract>;
  LIndex: Integer;
begin
  Result := 0;
  LContractID := -1;
  LContract := nil;
  LIndex := -1;
  LHolders := nil;
  while AReader.Next do
  begin
    // Satırlar kontrat sırasındadır.
    if Integer(AReader.Value(C_ContractID)) <> LContractID then
    begin
      LContractID := Integer(AReader.Value(C_ContractID));
      LContract := nil;
      LIndex := FindContract(FContracts, LContractID);
      if LIndex >= 0 then
        LContract := FContracts[LIndex];
    end;
    if LContract <> nil then
    begin
      Inc(Result);
      if not WriteDayInPlace(LContract, AReader) and (AReader.Value(C_IsMissing) = 0) then
      begin
        if LHolders = nil then
          LHolders := Copy(FHolders);
        if LContract = FContracts[LIndex] then
        begin
          LClone := LContract.Clone;
          LHolders[LIndex] := TSaleContractHolder.Create(LClone);
          LContract := LClone;
        end;
        WriteDay(LContract, AReader);
      end;
    end;
  end;
  if LHolders <> nil then
    Publish(LHolders);
end;

end.
