unit SaleServiceImp;

interface

uses
  System.Classes,
  XData.Service.Common,
  SaleService;

type
  [ServiceImplementation]
  TSaleService = class(TInterfacedObject, ISaleService)
  public
    function Search(Body: TStream): TStream;
    function GetStatus: TStream;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.JSON,
  System.Generics.Collections,
  FireDAC.Stan.Param,
  FireDAC.Comp.Client,
  uApiDatabase,
  uApiRequestInfo,
  uApiStoredProc,
  uSaleMemory,
  uSaleSearch;

const
  C_ACCESS_MS = 60000;
  C_PROC_ACCESS = 'CheckSaleAccess';
  C_SCHEMA = 'contract';

type
  /// Aramalar yetki için veritabanına gitmesin diye başarılı denetim C_ACCESS_MS geçerlidir; yetkisi alınan
  /// kullanıcı en geç bu süre sonunda durur.
  TSaleAccess = class
  strict private
    /// UsersID -> yetkinin denetlendiği an
    class var FChecked: TDictionary<Integer, UInt64>;
    class var FLock: TObject;
    class procedure Check(AUsersID: Integer); static;
  public
    class constructor Create;
    class destructor Destroy;
    class procedure Require; static;
  end;

{ TSaleAccess }

class constructor TSaleAccess.Create;
begin
  FLock := TObject.Create;
  FChecked := TDictionary<Integer, UInt64>.Create;
end;

class destructor TSaleAccess.Destroy;
begin
  FChecked.Free;
  FLock.Free;
end;

/// Yetki yoksa yordam hata verir; HTTP karşılığını uApiErrorMapper üretir.
class procedure TSaleAccess.Check(AUsersID: Integer);
var
  LConnection: TFDConnection;
  LProc: TFDStoredProc;
begin
  LConnection := TApiDatabase.NewConnection;
  try
    LProc := TApiStoredProc.New(LConnection, C_SCHEMA, C_PROC_ACCESS);
    try
      TApiStoredProc.Param(LProc, 'UsersID').AsInteger := AUsersID;
      LProc.ExecProc;
    finally
      LProc.Free;
    end;
  finally
    LConnection.Free;
  end;
end;

class procedure TSaleAccess.Require;
var
  LCheckedAt: UInt64;
  LIsKnown: Boolean;
  LUsersID: Integer;
begin
  LUsersID := TApiRequestInfo.UsersID;
  TMonitor.Enter(FLock);
  try
    LIsKnown := FChecked.TryGetValue(LUsersID, LCheckedAt)
      and (TThread.GetTickCount64 - LCheckedAt < C_ACCESS_MS);
  finally
    TMonitor.Exit(FLock);
  end;
  if not LIsKnown then
  begin
    Check(LUsersID);
    TMonitor.Enter(FLock);
    try
      FChecked.AddOrSetValue(LUsersID, TThread.GetTickCount64);
    finally
      TMonitor.Exit(FLock);
    end;
  end;
end;

function TSaleService.Search(Body: TStream): TStream;
begin
  TSaleAccess.Require;
  Result := TSaleSearch.Execute(Body, 0);
end;

function TSaleService.GetStatus: TStream;
var
  LJson: TJSONObject;
  LStatus: TSaleMemoryStatus;
begin
  TSaleAccess.Require;
  LStatus := TSaleMemory.CurrentStatus;
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('IsEnabled', TJSONBool.Create(TSaleMemory.IsEnabled));
    LJson.AddPair('IsReady', TJSONBool.Create(LStatus.IsReady));
    LJson.AddPair('Hotels', TJSONNumber.Create(LStatus.Hotels));
    LJson.AddPair('Contracts', TJSONNumber.Create(LStatus.Contracts));
    if LStatus.IsReady then
    begin
      LJson.AddPair('LoadedAt', DateToISO8601(LStatus.LoadedAt, True));
      LJson.AddPair('RefreshedAt', DateToISO8601(LStatus.RefreshedAt, True));
    end;
    Result := TSaleSearch.ToStream(TEncoding.UTF8.GetBytes(LJson.ToJSON));
  finally
    LJson.Free;
  end;
end;

initialization
  RegisterServiceType(TSaleService);

end.
