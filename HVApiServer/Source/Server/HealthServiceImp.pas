unit HealthServiceImp;

interface

uses
  XData.Server.Module,
  XData.Service.Common,
  HealthService;

type
  [ServiceImplementation]
  THealthService = class(TInterfacedObject, IHealthService)
  public
    function GetHealth: THealthInfo;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  uApiDatabase,
  uApiLog;

function THealthService.GetHealth: THealthInfo;
begin
  Result               := THealthInfo.Create;
  Result.ServerTimeUtc := TTimeZone.Local.ToUniversalTime(Now);
  Result.Database      := 'ok';
  try
    TApiDatabase.TestConnection;
  except
    on E: Exception do
    begin
      Result.Database := 'error';
      TApiLog.Error('Health: database unreachable: ' + E.ClassName + ': ' + E.Message);
    end;
  end;
  if Result.Database = 'ok' then
    Result.Status := 'ok'
  else
    Result.Status := 'degraded';
end;

initialization
  RegisterServiceType(THealthService);

end.
