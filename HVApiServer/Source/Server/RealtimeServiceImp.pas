unit RealtimeServiceImp;

interface

uses
  XData.Server.Module,
  XData.Service.Common,
  RealtimeService;

type
  [ServiceImplementation]
  TRealtimeService = class(TInterfacedObject, IRealtimeService)
  public
    function CreateTicket: TRealtimeTicket;
  end;

implementation

uses
  System.SysUtils,
  XData.Sys.Exceptions,
  uApiJwt,
  uApiLog,
  uApiRequestInfo,
  uApiRuntime,
  uRealtimeHub,
  uRealtimeTickets;

const
  C_HTTP_SERVICE_UNAVAILABLE = 503;

function TRealtimeService.CreateTicket: TRealtimeTicket;
var
  LTicket: string;
  LTokenExpiresAt: Int64;
  LUsersID: Integer;
begin
  LUsersID        := TApiRequestInfo.UsersID;
  LTokenExpiresAt := TApiRequestInfo.TokenExpiresAt;
  // "exp" claim'i okunamazsa oturum, access token ömrü kadar açılır (0 olursa bağlantı ilk olayda kapanırdı).
  if LTokenExpiresAt <= 0 then
    LTokenExpiresAt := TApiJwt.UnixNow + Int64(TApiRuntime.Settings.AccessTokenMinutes) * 60;
  if not TRealtimeHub.IsRunning then
    raise EXDataHttpException.Create(C_HTTP_SERVICE_UNAVAILABLE, 'Realtime notifications are not available');
  try
    LTicket := TRealtimeHub.IssueTicket(LUsersID, LTokenExpiresAt);
  except
    on E: ERealtimeTicket do
    begin
      TApiLog.Warn(Format('Realtime: ticket refused. UsersID=%d %s', [LUsersID, E.Message]));
      raise EXDataHttpException.Create(C_HTTP_SERVICE_UNAVAILABLE, 'Realtime notifications are busy; try again');
    end;
  end;
  Result := TRealtimeTicket.Create;
  try
    Result.Ticket    := LTicket;
    Result.ExpiresIn := TRealtimeHub.TicketLifetimeSeconds;
    Result.Port      := TRealtimeHub.Port;
    Result.Path      := TRealtimeHub.PathName;
  except
    Result.Free;
    raise;
  end;
end;

initialization
  RegisterServiceType(TRealtimeService);

end.
