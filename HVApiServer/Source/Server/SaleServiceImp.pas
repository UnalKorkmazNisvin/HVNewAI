unit SaleServiceImp;

interface

uses
  System.Classes,
  XData.Server.Module,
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
  XData.Sys.Exceptions,
  uApiDatabase,
  uApiRequestInfo,
  uApiStoredProc,
  uSaleEngine,
  uSaleJson,
  uSaleMemory;

const
  C_ACCESS_MS = 60000;
  C_CONTENT_TYPE = 'application/json; charset=utf-8';
  C_HTTP_BAD_REQUEST = 400;
  C_HTTP_NOT_IMPLEMENTED = 501;
  C_HTTP_TOO_LARGE = 413;
  C_HTTP_UNAVAILABLE = 503;
  C_MAX_BODY = 65536;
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

/// Akış XData'nındır; serbest bırakılmaz.
function ReadBody(ABody: TStream): string;
var
  LBytes: TBytes;
  LCount: Integer;
  LRead: Integer;
begin
  LCount := 0;
  SetLength(LBytes, C_MAX_BODY + 1);
  if ABody <> nil then
    repeat
      LRead := ABody.Read(LBytes[LCount], Length(LBytes) - LCount);
      Inc(LCount, LRead);
    until (LRead <= 0) or (LCount > C_MAX_BODY);
  if LCount > C_MAX_BODY then
    raise EXDataHttpException.Create(C_HTTP_TOO_LARGE, 'The request body is larger than 64 KB');
  Result := TEncoding.UTF8.GetString(LBytes, 0, LCount);
end;

/// Akışı XData serbest bırakır.
function ToStream(const ABytes: TBytes): TStream;
begin
  Result := TBytesStream.Create(ABytes);
  TXDataOperationContext.Current.Response.Headers.SetValue('content-type', C_CONTENT_TYPE);
end;

function TSaleService.Search(Body: TStream): TStream;
var
  LHotels: TArray<TSaleHotel>;
  LHotelID: Integer;
  LIndex: Integer;
  LOffers: TList<TSaleOffer>;
  LRequest: TSaleRequest;
  LSnapshot: ISaleSnapshot;
begin
  if not TSaleMemory.IsEnabled then
    raise EXDataHttpException.Create(C_HTTP_NOT_IMPLEMENTED, 'The sale search is not enabled on the server');
  TSaleAccess.Require;
  LSnapshot := TSaleMemory.CurrentSnapshot;
  if LSnapshot = nil then
    raise EXDataHttpException.Create(C_HTTP_UNAVAILABLE, 'The sale data is being loaded; try again shortly');
  try
    LRequest := TSaleJson.Parse(ReadBody(Body), Trunc(Now));
  except
    on E: ESaleRequest do
      raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, E.Message);
  end;

  LHotels := LSnapshot.Hotels;
  LOffers := TList<TSaleOffer>.Create;
  try
    if LRequest.HotelIDs = nil then
      for LIndex := 0 to High(LHotels) do
        TSaleEngine.SearchHotel(LHotels[LIndex], LRequest.Query, LOffers)
    else
      for LHotelID in LRequest.HotelIDs do
      begin
        LIndex := LSnapshot.HotelIndex(LHotelID);
        if LIndex >= 0 then
          TSaleEngine.SearchHotel(LHotels[LIndex], LRequest.Query, LOffers);
      end;
    Result := ToStream(TSaleJson.Write(LOffers));
  finally
    LOffers.Free;
  end;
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
    Result := ToStream(TEncoding.UTF8.GetBytes(LJson.ToJSON));
  finally
    LJson.Free;
  end;
end;

initialization
  RegisterServiceType(TSaleService);

end.
