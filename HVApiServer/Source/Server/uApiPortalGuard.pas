unit uApiPortalGuard;

interface

uses
  Sparkle.HttpServer.Module,
  Sparkle.HttpServer.Context;

const
  /// Otel portalı kullanıcısı ([system].[UserGroupOf], Sql\079)
  C_USER_GROUP_PORTAL = 1032;

type
  /// Otel kullanıcısının token'ı yalnızca auth/... ve hotel/... yollarında geçerlidir; öteki her yol 403'tür.
  /// İç uçların bir bölümü (seçim listeleri, ekran tanımları, bildirimler) yalnızca oturum ister; bu ara katman
  /// olmasa otel kullanıcısı onları okuyabilirdi. Grup token'dadır (uApiJwt "ugroup"), istemci değiştiremez.
  /// JWT middleware'inden SONRA eklenir. Personelin ve anonim isteklerin yolunu değiştirmez.
  TApiPortalGuardMiddleware = class(THttpServerMiddleware, IHttpServerMiddleware)
  strict private
    FBasePath: string;
    function IsPortalUser(AContext: THttpServerContext): Boolean;
    procedure Reject(AContext: THttpServerContext);
  protected
    procedure ProcessRequest(Context: THttpServerContext; Next: THttpServerProc); override;
  public
    /// ABaseUrl: servis ayarındaki taban adres (http.sys biçimi: http://+:2301/hv/api/)
    constructor Create(const ABaseUrl: string);
    /// 'http://+:2301/hv/api/' -> '/hv/api/' (küçük harf, sonda '/')
    class function BasePathOf(const ABaseUrl: string): string; static;
    /// Yol otel kullanıcısına açık mı? Taban adresin altında olmayan ya da '..' içeren yol kapalıdır.
    class function IsPortalPath(const APath: string; const ABasePath: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Sparkle.Security,
  uApiJwt,
  uApiLog,
  uApiRequestLog;

const
  C_HTTP_FORBIDDEN = 403;
  C_CONTENT_TYPE   = 'application/json; charset=utf-8';
  C_ERROR_BODY     = '{"error":{"code":"Forbidden","message":"This account can only be used in the hotel portal"}}';
  C_SCHEME_MARK    = '://';
  C_PORTAL_ROOTS: array[0..1] of string = ('auth/', 'hotel/');

constructor TApiPortalGuardMiddleware.Create(const ABaseUrl: string);
begin
  inherited Create;
  FBasePath := BasePathOf(ABaseUrl);
end;

class function TApiPortalGuardMiddleware.BasePathOf(const ABaseUrl: string): string;
var
  LPos: Integer;
begin
  Result := LowerCase(Trim(ABaseUrl));
  LPos   := Pos(C_SCHEME_MARK, Result);
  if LPos > 0 then
    Result := Copy(Result, LPos + Length(C_SCHEME_MARK), MaxInt);
  LPos := Pos('/', Result);
  if LPos > 0 then
    Result := Copy(Result, LPos, MaxInt)
  else
    Result := '/';
  if not Result.EndsWith('/') then
    Result := Result + '/';
end;

class function TApiPortalGuardMiddleware.IsPortalPath(const APath: string; const ABasePath: string): Boolean;
var
  LPath: string;
  LRoot: string;
begin
  Result := False;
  LPath  := LowerCase(APath);
  if not LPath.StartsWith(ABasePath) or LPath.Contains('..') or LPath.Contains('%') or LPath.Contains('\') then
    Exit;
  LPath := Copy(LPath, Length(ABasePath) + 1, MaxInt);
  for LRoot in C_PORTAL_ROOTS do
  begin
    if LPath.StartsWith(LRoot) then
      Result := True;
  end;
end;

function TApiPortalGuardMiddleware.IsPortalUser(AContext: THttpServerContext): Boolean;
var
  LClaim: TUserClaim;
  LUser: IUserIdentity;
begin
  Result := False;
  LUser  := AContext.Request.User;
  if LUser = nil then
    Exit;
  LClaim := LUser.Claims.Find(C_CLAIM_USER_GROUP);
  if LClaim <> nil then
    Result := LClaim.AsInt64 = C_USER_GROUP_PORTAL;
end;

procedure TApiPortalGuardMiddleware.Reject(AContext: THttpServerContext);
begin
  TApiLog.Warn(Format('Portal user refused: UsersID=%s path=%s',
    [TApiRequestLogMiddleware.RequestUser(AContext), AContext.Request.Uri.Path]));
  AContext.Response.StatusCode  := C_HTTP_FORBIDDEN;
  AContext.Response.ContentType := C_CONTENT_TYPE;
  AContext.Response.Close(TEncoding.UTF8.GetBytes(C_ERROR_BODY));
end;

procedure TApiPortalGuardMiddleware.ProcessRequest(Context: THttpServerContext; Next: THttpServerProc);
begin
  if IsPortalUser(Context) and not IsPortalPath(Context.Request.Uri.Path, FBasePath) then
    Reject(Context)
  else
    Next(Context);
end;

end.
