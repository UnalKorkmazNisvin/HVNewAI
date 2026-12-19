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
    procedure Connect;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Sparkle.HttpServer.Context,
  Sparkle.Security,
  Sparkle.WebSocket,
  XData.Sys.Exceptions,
  uApiCors,
  uApiJwt,
  uApiLog,
  uApiRequestInfo,
  uApiRuntime,
  uRealtimeHub,
  uRealtimeTickets;

const
  C_HTTP_BAD_REQUEST         = 400;
  C_HTTP_UNAUTHORIZED        = 401;
  C_HTTP_FORBIDDEN           = 403;
  C_HTTP_SERVICE_UNAVAILABLE = 503;
  C_HEADER_ORIGIN            = 'Origin';
  C_CLAIM_SUBJECT            = 'sub';
  C_ROUTE_WS                 = 'realtime/ws';

// İstemcinin bağlanacağı yol: REST taban adresinin yolu + realtime/ws (ör. /hv/api/realtime/ws).
function RealtimePath: string;
var
  LBase: string;
  LPos: Integer;
begin
  LBase := TApiRuntime.Settings.BaseUrl;
  LPos  := Pos('://', LBase);
  if LPos > 0 then
    LBase := Copy(LBase, LPos + 3, MaxInt);
  LPos := Pos('/', LBase);
  if LPos > 0 then
    LBase := Copy(LBase, LPos, MaxInt)
  else
    LBase := '/';
  if not LBase.EndsWith('/') then
    LBase := LBase + '/';
  Result := LBase + C_ROUTE_WS;
end;

// REST taban adresindeki port (http.sys biçimi: http://+:2301/hv/api/). Yoksa şemanın varsayılanı.
function RealtimePort: Integer;
var
  LBase: string;
  LHost: string;
  LPos: Integer;
begin
  LBase  := TApiRuntime.Settings.BaseUrl;
  if LBase.StartsWith('https://', True) then
    Result := 443
  else
    Result := 80;
  LPos   := Pos('://', LBase);
  if LPos > 0 then
    LBase := Copy(LBase, LPos + 3, MaxInt);
  LPos := Pos('/', LBase);
  if LPos > 0 then
    LHost := Copy(LBase, 1, LPos - 1)
  else
    LHost := LBase;
  LPos := LastDelimiter(':', LHost);
  if LPos > 0 then
    Result := StrToIntDef(Copy(LHost, LPos + 1, MaxInt), Result);
end;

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
    Result.Port      := RealtimePort;
    Result.Path      := RealtimePath;
  except
    Result.Free;
    raise;
  end;
end;

// Kimlik: JWT middleware'inin doğruladığı token (masaüstü) ya da tek kullanımlık bilet (tarayıcı / mobil).
// Token varsa bilete bakılmaz. Geçerli ise bağlantı yükseltilir ve kapanana kadar bu thread'de okunur.
procedure TRealtimeService.Connect;
var
  LClaim: TUserClaim;
  LContext: THttpServerContext;
  LExpiresAt: Int64;
  LOrigin: string;
  LUpgrader: IWebSocketUpgrader;
  LUser: IUserIdentity;
  LUsersID: Integer;
begin
  if not TRealtimeHub.IsRunning then
    raise EXDataHttpException.Create(C_HTTP_SERVICE_UNAVAILABLE, 'Realtime notifications are not available');
  LContext  := THttpServerContext.Current;
  LUpgrader := LContext.Item<IWebSocketUpgrader>;
  if LUpgrader = nil then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'A WebSocket request is expected');
  LUsersID   := 0;
  LExpiresAt := 0;
  LUser      := LContext.Request.User;
  if LUser <> nil then
  begin
    LClaim := LUser.Claims.Find(C_CLAIM_SUBJECT);
    if LClaim <> nil then
      LUsersID := StrToIntDef(LClaim.AsString, 0);
    LExpiresAt := TApiRequestInfo.TokenExpiresAt;
    if LExpiresAt <= 0 then
      LExpiresAt := TApiJwt.UnixNow + Int64(TApiRuntime.Settings.AccessTokenMinutes) * 60;
  end
  else
  begin
    LOrigin := LContext.Request.Headers.Get(C_HEADER_ORIGIN);
    if (LOrigin <> '') and not TApiCorsMiddleware.OriginAllowed(LOrigin,
      TApiCorsMiddleware.SplitOrigins(TApiRuntime.Settings.CorsOrigins)) then
    begin
      TApiLog.Warn('Realtime: connection rejected (origin not allowed). Origin=' + Copy(LOrigin, 1, 200));
      raise EXDataHttpException.Create(C_HTTP_FORBIDDEN, 'Origin is not allowed');
    end;
    if not TRealtimeHub.RedeemTicket(TRealtimeTicketStore.TicketFromQuery(LContext.Request.Uri.Query),
      LUsersID, LExpiresAt) then
      LUsersID := 0;
  end;
  if LUsersID <= 0 then
  begin
    TApiLog.Warn('Realtime: connection rejected (invalid token or ticket). Peer=' + LContext.Request.RemoteIp);
    raise EXDataHttpException.Create(C_HTTP_UNAUTHORIZED, 'The session is invalid; please sign in again');
  end;
  if not TRealtimeHub.HasRoom then
  begin
    TApiLog.Warn(Format('Realtime: connection limit reached; UsersID=%d refused', [LUsersID]));
    raise EXDataHttpException.Create(C_HTTP_SERVICE_UNAVAILABLE, 'Realtime notifications are busy; try again');
  end;
  TRealtimeHub.Serve(LUpgrader.Upgrade, LUsersID, LExpiresAt);
end;

initialization
  RegisterServiceType(TRealtimeService);

end.
