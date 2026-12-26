unit uSaleMemory;

interface

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Generics.Collections,
  FireDAC.Comp.Client,
  uSaleEngine,
  uSaleStore;

type
  ESaleMemory = class(Exception);

  TSaleMemoryStatus = record
    IsReady: Boolean;
    Contracts: Integer;
    Hotels: Integer;
    /// UTC; son tam yükleme ve son değişiklik okuması
    LoadedAt: TDateTime;
    RefreshedAt: TDateTime;
  end;

  /// Satış sorgusunun belleği (karar 26.12.2026): kontrat, fiyat, aksiyon ve kontenjan servisin belleğinde tutulur,
  /// aramalar veritabanına gitmez. Rezervasyon anında fiyat ve kontenjan [contract].[GetStayOffers] ile yeniden
  /// denetlenir; bu yüzden birkaç saniyelik gecikme kabul edilir.
  ///
  /// Thread servisle birlikte başlar (saleMemoryEnabled). Önce her şeyi okur, sonra kontenjan değişikliklerini
  /// C_ALLOTMENT_MS'de, kontrat değişikliklerini C_CATALOG_MS'de bir alır. Geçmiş günler birikmesin diye her gece
  /// tam yükleme yapılır; yükleme sürerken aramalar eski veriyi kullanır. Veritabanı hatası döngüyü durdurmaz.
  TSaleMemory = class(TThread)
  strict private
    class var FInstance: TSaleMemory;
  strict private
    FAllotmentVersion: Int64;
    FCatalogAt: UInt64;
    FCatalogVersion: Int64;
    FFailed: Boolean;
    FKeysAt: UInt64;
    FKeysFailed: Boolean;
    FLoadedDay: Integer;
    FStatus: TSaleMemoryStatus;
    FStatusLock: TCriticalSection;
    FStore: TSaleStore;
    FWakeEvent: TEvent;
    function CollectHotels(const AContracts: TArray<TSaleContract>): TArray<Integer>;
    procedure LoadAll;
    procedure LoadDays(const AContracts: TArray<TSaleContract>);
    function OpenDays(AConnection: TFDConnection; AHotelFrom, AHotelTo: Integer): TFDStoredProc;
    procedure ReadAllotmentChanges(AConnection: TFDConnection);
    function ReadCatalog(AConnection: TFDConnection; const AContractIDs: string;
      out AVersion: Int64): TArray<TSaleContract>;
    procedure ReadCatalogChanges(AConnection: TFDConnection);
    function ReadVersion(AConnection: TFDConnection): Int64;
    procedure Refresh;
    procedure RefreshKeys;
    procedure UpdateStatus(AIsLoad: Boolean);
  protected
    procedure Execute; override;
    procedure TerminatedSet; override;
  public
    constructor Create;
    destructor Destroy; override;
    /// Kapalıysa ya da ilk yükleme bitmediyse nil
    class function CurrentSnapshot: ISaleSnapshot; static;
    class function CurrentStatus: TSaleMemoryStatus; static;
    class function IsEnabled: Boolean; static;
    class procedure Launch; static;
    class procedure Shutdown; static;
  end;

implementation

uses
  System.DateUtils,
  System.Math,
  System.Threading,
  Data.DB,
  FireDAC.Stan.Option,
  FireDAC.Stan.Param,
  uApiDatabase,
  uApiKeyRepository,
  uApiKeys,
  uApiLog,
  uApiStoredProc,
  uSaleLoader;

const
  C_SCHEMA = 'contract';
  C_PROC_ALLOTMENTS = 'GetSaleAllotments';
  C_PROC_ALLOTMENT_CHANGES = 'GetSaleAllotmentChanges';
  C_PROC_CATALOG = 'GetSaleCatalog';
  C_PROC_CATALOG_CHANGES = 'GetSaleCatalogChanges';

  C_ALLOTMENT_MS = 2000;
  C_CATALOG_MS = 30000;
  C_RETRY_MS = 15000;
  /// Tam yükleme gece bu saatten sonra yapılır.
  C_RELOAD_HOUR = 4;
  C_COMMAND_TIMEOUT_MS = 600000;
  C_LOAD_THREADS = 4;
  C_HOTELS_PER_READ = 20;
  C_ROWSET_SIZE = 5000;

type
  /// Yordamın sonuç kümeleri. Kolonlara sırayla erişilir.
  TSaleProcReader = class(TSaleReader)
  strict private
    FFields: TArray<TField>;
    FIsStarted: Boolean;
    FProc: TFDStoredProc;
    procedure BindFields;
  public
    constructor Create(AProc: TFDStoredProc);
    function Next: Boolean; override;
    procedure NextSet; override;
    function Value(AColumn: Integer): Int64; override;
  end;

{ TSaleProcReader }

constructor TSaleProcReader.Create(AProc: TFDStoredProc);
begin
  inherited Create;
  FProc := AProc;
  FProc.FetchOptions.AutoClose := False;
  FProc.FetchOptions.Mode := fmOnDemand;
  FProc.FetchOptions.RowsetSize := C_ROWSET_SIZE;
  FProc.FetchOptions.Unidirectional := True;
  FProc.Open;
  BindFields;
end;

procedure TSaleProcReader.BindFields;
var
  LIndex: Integer;
begin
  SetLength(FFields, FProc.FieldCount);
  for LIndex := 0 to High(FFields) do
    FFields[LIndex] := FProc.Fields[LIndex];
  FIsStarted := False;
end;

function TSaleProcReader.Next: Boolean;
begin
  if FIsStarted then
    FProc.Next;
  FIsStarted := True;
  Result := not FProc.Eof;
end;

procedure TSaleProcReader.NextSet;
begin
  FProc.NextRecordSet;
  BindFields;
end;

function TSaleProcReader.Value(AColumn: Integer): Int64;
begin
  Result := FFields[AColumn].AsLargeInt;
end;

{ TSaleMemory }

constructor TSaleMemory.Create;
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FStatusLock := TCriticalSection.Create;
  FStore := TSaleStore.Create;
  FWakeEvent := TEvent.Create(nil, False, False, '');
end;

destructor TSaleMemory.Destroy;
begin
  // inherited Terminate + WaitFor yapar (TerminatedSet olayı tetikler); nesneler ondan sonra serbest kalır.
  inherited;
  FWakeEvent.Free;
  FStore.Free;
  FStatusLock.Free;
end;

class procedure TSaleMemory.Launch;
begin
  if FInstance = nil then
  begin
    FInstance := TSaleMemory.Create;
    FInstance.Start;
  end;
end;

class procedure TSaleMemory.Shutdown;
begin
  FreeAndNil(FInstance);
end;

class function TSaleMemory.IsEnabled: Boolean;
begin
  Result := FInstance <> nil;
end;

class function TSaleMemory.CurrentSnapshot: ISaleSnapshot;
begin
  Result := nil;
  if FInstance <> nil then
    Result := FInstance.FStore.Snapshot;
end;

class function TSaleMemory.CurrentStatus: TSaleMemoryStatus;
begin
  Result := Default(TSaleMemoryStatus);
  if FInstance <> nil then
  begin
    FInstance.FStatusLock.Enter;
    try
      Result := FInstance.FStatus;
    finally
      FInstance.FStatusLock.Leave;
    end;
  end;
end;

procedure TSaleMemory.TerminatedSet;
begin
  inherited;
  FWakeEvent.SetEvent;
end;

procedure TSaleMemory.UpdateStatus(AIsLoad: Boolean);
var
  LContracts: Integer;
  LHotel: TSaleHotel;
  LSnapshot: ISaleSnapshot;
begin
  LContracts := 0;
  LSnapshot := FStore.Snapshot;
  for LHotel in LSnapshot.Hotels do
    Inc(LContracts, Length(LHotel.Contracts));
  FStatusLock.Enter;
  try
    FStatus.IsReady := True;
    FStatus.Contracts := LContracts;
    FStatus.Hotels := Length(LSnapshot.Hotels);
    FStatus.RefreshedAt := TTimeZone.Local.ToUniversalTime(Now);
    if AIsLoad then
      FStatus.LoadedAt := FStatus.RefreshedAt;
  finally
    FStatusLock.Leave;
  end;
end;

procedure TSaleMemory.Execute;
var
  LWait: Cardinal;
begin
  NameThreadForDebugging('SaleMemory');
  while not Terminated do
  begin
    if (FKeysAt = 0) or (GetTickCount64 - FKeysAt >= C_CATALOG_MS) then
      RefreshKeys;
    LWait := C_ALLOTMENT_MS;
    try
      if (FLoadedDay = 0) or ((Trunc(Now) > FLoadedDay) and (HourOf(Now) >= C_RELOAD_HOUR)) then
        LoadAll
      else
        Refresh;
      if FFailed then
      begin
        FFailed := False;
        TApiLog.Info('Sale memory: refreshing works again.');
      end;
    except
      on E: Exception do
      begin
        if not FFailed then
          TApiLog.Error('Sale memory: refreshing failed: ' + E.ClassName + ': ' + E.Message);
        FFailed := True;
        LWait := C_RETRY_MS;
      end;
    end;
    if not Terminated then
      FWakeEvent.WaitFor(LWait);
  end;
end;

/// Entegratör anahtarları. Hatası aramayı durdurmaz; okunamazsa son okunan anahtarlar geçerli kalır.
procedure TSaleMemory.RefreshKeys;
var
  LConnection: TFDConnection;
  LRepository: TApiKeyRepository;
begin
  try
    LConnection := TApiDatabase.NewConnection;
    try
      LRepository := TApiKeyRepository.Create(LConnection);
      try
        TApiKeys.Replace(LRepository.ListActive);
        LRepository.Touch(TApiKeys.TakeUsed);
      finally
        LRepository.Free;
      end;
    finally
      LConnection.Free;
    end;
    FKeysFailed := False;
  except
    on E: Exception do
    begin
      if not FKeysFailed then
        TApiLog.Error('API keys could not be read: ' + E.ClassName + ': ' + E.Message);
      FKeysFailed := True;
    end;
  end;
  FKeysAt := GetTickCount64;
end;

/// Kontenjanın güncel sürümü. Değişiklikler bu sürümden sonra okunur; araya giren değişiklik iki kez uygulanabilir,
/// satırın güncel değeri okunduğu için sonuç aynıdır.
function TSaleMemory.ReadVersion(AConnection: TFDConnection): Int64;
var
  LProc: TFDStoredProc;
  LReader: TSaleProcReader;
begin
  Result := 0;
  LProc := TApiStoredProc.New(AConnection, C_SCHEMA, C_PROC_ALLOTMENT_CHANGES);
  try
    TApiStoredProc.Param(LProc, 'Version').Clear;
    LReader := TSaleProcReader.Create(LProc);
    try
      if LReader.Next then
        Result := LReader.Value(0);
    finally
      LReader.Free;
    end;
  finally
    LProc.Free;
  end;
end;

/// AContractIDs boş: bütün kontratlar
function TSaleMemory.ReadCatalog(AConnection: TFDConnection; const AContractIDs: string;
  out AVersion: Int64): TArray<TSaleContract>;
var
  LLoader: TSaleCatalogLoader;
  LProc: TFDStoredProc;
  LReader: TSaleProcReader;
begin
  LProc := TApiStoredProc.New(AConnection, C_SCHEMA, C_PROC_CATALOG);
  try
    if AContractIDs = '' then
      TApiStoredProc.Param(LProc, 'ContractIDs').Clear
    else
      TApiStoredProc.Param(LProc, 'ContractIDs').Value := AContractIDs;
    LReader := TSaleProcReader.Create(LProc);
    try
      LLoader := TSaleCatalogLoader.Create(LReader);
      try
        Result := LLoader.Load;
        AVersion := LLoader.Version;
      finally
        LLoader.Free;
      end;
    finally
      LReader.Free;
    end;
  finally
    LProc.Free;
  end;
end;

function TSaleMemory.OpenDays(AConnection: TFDConnection; AHotelFrom, AHotelTo: Integer): TFDStoredProc;
begin
  Result := TApiStoredProc.New(AConnection, C_SCHEMA, C_PROC_ALLOTMENTS);
  try
    TApiStoredProc.Param(Result, 'HotelFrom').AsInteger := AHotelFrom;
    TApiStoredProc.Param(Result, 'HotelTo').AsInteger := AHotelTo;
  except
    Result.Free;
    raise;
  end;
end;

function TSaleMemory.CollectHotels(const AContracts: TArray<TSaleContract>): TArray<Integer>;
var
  LContract: TSaleContract;
  LHotels: TDictionary<Integer, Boolean>;
begin
  LHotels := TDictionary<Integer, Boolean>.Create;
  try
    for LContract in AContracts do
      LHotels.AddOrSetValue(LContract.HotelID, True);
    Result := LHotels.Keys.ToArray;
    TArray.Sort<Integer>(Result);
  finally
    LHotels.Free;
  end;
end;

/// Kontenjan otel parçalarıyla ve birkaç bağlantıyla okunur. Her kontrat tek otelindir; iki thread aynı kontrata
/// yazmaz.
procedure TSaleMemory.LoadDays(const AContracts: TArray<TSaleContract>);
var
  LHotels: TArray<Integer>;
  LIndex: Integer;
  LNext: Integer;
  LTasks: TArray<ITask>;
begin
  LHotels := CollectHotels(AContracts);
  LNext := -C_HOTELS_PER_READ;
  SetLength(LTasks, Min(C_LOAD_THREADS, (Length(LHotels) + C_HOTELS_PER_READ - 1) div C_HOTELS_PER_READ));
  for LIndex := 0 to High(LTasks) do
    LTasks[LIndex] := TTask.Run(
      procedure
      var
        LConnection: TFDConnection;
        LFirst: Integer;
        LProc: TFDStoredProc;
        LReader: TSaleProcReader;
      begin
        LConnection := TApiDatabase.NewConnection;
        try
          LConnection.ResourceOptions.CmdExecTimeout := C_COMMAND_TIMEOUT_MS;
          LFirst := TInterlocked.Add(LNext, C_HOTELS_PER_READ);
          while (LFirst <= High(LHotels)) and not Terminated do
          begin
            LProc := OpenDays(LConnection, LHotels[LFirst], LHotels[Min(LFirst + C_HOTELS_PER_READ - 1,
              High(LHotels))]);
            try
              LReader := TSaleProcReader.Create(LProc);
              try
                TSaleAllotmentLoader.Load(LReader, AContracts);
              finally
                LReader.Free;
              end;
            finally
              LProc.Free;
            end;
            LFirst := TInterlocked.Add(LNext, C_HOTELS_PER_READ);
          end;
        finally
          LConnection.Free;
        end;
      end);
  try
    if LTasks <> nil then
      TTask.WaitForAll(LTasks);
  except
    // Toplu hatanın kendi metni boştur; loga ilk asıl hata yazılsın.
    on E: EAggregateException do
      raise ESaleMemory.Create(E.InnerExceptions[0].ClassName + ': ' + E.InnerExceptions[0].Message);
  end;
end;

procedure TSaleMemory.LoadAll;
var
  LAllotmentVersion: Int64;
  LCatalogVersion: Int64;
  LConnection: TFDConnection;
  LContract: TSaleContract;
  LContracts: TArray<TSaleContract>;
  LDay: Integer;
  LIsStored: Boolean;
  LStart: UInt64;
begin
  LStart := GetTickCount64;
  LDay := Trunc(Now);
  LIsStored := False;
  LConnection := TApiDatabase.NewConnection;
  try
    LConnection.ResourceOptions.CmdExecTimeout := C_COMMAND_TIMEOUT_MS;
    LAllotmentVersion := ReadVersion(LConnection);
    LContracts := ReadCatalog(LConnection, '', LCatalogVersion);
  finally
    LConnection.Free;
  end;
  try
    LoadDays(LContracts);
    if not Terminated then
    begin
      LIsStored := True;
      FStore.Reset(LContracts);
      FAllotmentVersion := LAllotmentVersion;
      FCatalogVersion := LCatalogVersion;
      FCatalogAt := GetTickCount64;
      FLoadedDay := LDay;
      UpdateStatus(True);
      TApiLog.Info(Format('Sale memory: loaded. Contracts=%d Duration=%d ms',
        [Length(LContracts), GetTickCount64 - LStart]));
    end;
  finally
    if not LIsStored then
      for LContract in LContracts do
        LContract.Free;
  end;
end;

procedure TSaleMemory.ReadAllotmentChanges(AConnection: TFDConnection);
var
  LIsReset: Boolean;
  LProc: TFDStoredProc;
  LReader: TSaleProcReader;
  LVersion: Int64;
begin
  LProc := TApiStoredProc.New(AConnection, C_SCHEMA, C_PROC_ALLOTMENT_CHANGES);
  try
    TApiStoredProc.Param(LProc, 'Version').AsLargeInt := FAllotmentVersion;
    LReader := TSaleProcReader.Create(LProc);
    try
      LReader.Next;
      LVersion := LReader.Value(0);
      LIsReset := LReader.Value(1) = 1;
      if not LIsReset then
      begin
        LReader.NextSet;
        FStore.ApplyDays(LReader);
        FAllotmentVersion := LVersion;
      end;
    finally
      LReader.Free;
    end;
  finally
    LProc.Free;
  end;
  if LIsReset then
  begin
    // Değişiklik kaydı silinmiş (servis uzun süre okuyamamış): hepsi yeniden okunur.
    TApiLog.Warn('Sale memory: the allotment change history is not valid any more; loading everything again.');
    FLoadedDay := 0;
  end;
end;

procedure TSaleMemory.ReadCatalogChanges(AConnection: TFDConnection);
var
  LContract: TSaleContract;
  LContracts: TArray<TSaleContract>;
  LIDs: TList<Integer>;
  LIgnored: Int64;
  LIndex: Integer;
  LIsStored: Boolean;
  LNames: TArray<string>;
  LProc: TFDStoredProc;
  LReader: TSaleProcReader;
  LVersion: Int64;
begin
  LIDs := TList<Integer>.Create;
  try
    LProc := TApiStoredProc.New(AConnection, C_SCHEMA, C_PROC_CATALOG_CHANGES);
    try
      TApiStoredProc.Param(LProc, 'Version').AsLargeInt := FCatalogVersion;
      LReader := TSaleProcReader.Create(LProc);
      try
        LReader.Next;
        LVersion := LReader.Value(0);
        LReader.NextSet;
        while LReader.Next do
          LIDs.Add(Integer(LReader.Value(0)));
      finally
        LReader.Free;
      end;
    finally
      LProc.Free;
    end;

    if LIDs.Count > 0 then
    begin
      SetLength(LNames, LIDs.Count);
      for LIndex := 0 to LIDs.Count - 1 do
        LNames[LIndex] := LIDs[LIndex].ToString;
      LIsStored := False;
      LContracts := ReadCatalog(AConnection, string.Join(',', LNames), LIgnored);
      try
        LoadDays(FStore.WithoutDays(LContracts));
        LIsStored := not Terminated;
        if LIsStored then
          FStore.ReplaceContracts(LIDs.ToArray, LContracts);
      finally
        if not LIsStored then
          for LContract in LContracts do
            LContract.Free;
      end;
      TApiLog.Debug(Format('Sale memory: contracts changed. Contracts=%d', [LIDs.Count]));
    end;
    FCatalogVersion := LVersion;
  finally
    LIDs.Free;
  end;
end;

procedure TSaleMemory.Refresh;
var
  LConnection: TFDConnection;
begin
  LConnection := TApiDatabase.NewConnection;
  try
    LConnection.ResourceOptions.CmdExecTimeout := C_COMMAND_TIMEOUT_MS;
    if GetTickCount64 - FCatalogAt >= C_CATALOG_MS then
    begin
      ReadCatalogChanges(LConnection);
      FCatalogAt := GetTickCount64;
    end;
    // Kontenjan sonra okunur: yeni yüklenen kontratın günleri de güncellenir.
    if not Terminated then
      ReadAllotmentChanges(LConnection);
  finally
    LConnection.Free;
  end;
  if FLoadedDay > 0 then
    UpdateStatus(False);
end;

end.
