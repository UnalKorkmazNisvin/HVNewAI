unit uApiPortalGuard;

interface

uses
  Sparkle.HttpServer.Module,
  Sparkle.HttpServer.Context;

const
  /// Otel portalı kullanıcısı ([system].[UserGroupOf], Sql\079)
  C_USER_GROUP_PORTAL = 1032;
  C_USER_GROUP_STAFF  = 1031;
  C_USER_GROUP_API    = 1033;

type
  TApiGuardRequest = record
    Path: string;
    /// Portalın dış adresinden mi geliyor (uApiClientAddress)
    IsExternal: Boolean;
    /// Geçerli access token taşıyor mu
    IsSignedIn: Boolean;
    /// Token'daki kullanıcı grubu; yoksa 0
    UserGroup: Integer;
    /// Token parolasını değiştirmesi gereken kullanıcınındır
    MustChange: Boolean;
  end;

  TApiGuardDecision = (gdPass, gdUnauthorized, gdPortalOnly, gdChangePassword);

  /// Token'ın ve bağlantının geçerli olduğu yollar. Kurallar sırayla:
  ///   - Portalın dış adresinden yalnızca auth/... ve hotel/... yolları açıktır; anonim isteklere de.
  ///   - Token'da bilinen bir kullanıcı grubu yoksa (eski sürümün token'ı) 401; istemci token'ını yeniler.
  ///   - Dış adresten yalnızca otel kullanıcısının token'ı geçer.
  ///   - Otel kullanıcısının token'ı yalnızca auth/... ve hotel/... yollarında geçer. İç uçların bir bölümü (seçim
  ///     listeleri, ekran tanımları, bildirimler) yalnızca oturum ister; yoksa otel kullanıcısı onları okuyabilirdi.
  ///   - Parolasını değiştirmesi gereken kullanıcı yalnızca parolasını değiştirebilir ve oturumunu kapatabilir.
  /// Grup ve işaret token'dadır (uApiJwt), istemci değiştiremez. JWT middleware'inden SONRA eklenir.
  TApiPortalGuardMiddleware = class(THttpServerMiddleware, IHttpServerMiddleware)
  strict private
    FBasePath: string;
    function ReadRequest(AContext: THttpServerContext): TApiGuardRequest;
    class function RelativePath(const APath: string; const ABasePath: string): string; static;
    procedure Reject(AContext: THttpServerContext; ADecision: TApiGuardDecision);
  protected
    procedure ProcessRequest(Context: THttpServerContext; Next: THttpServerProc); override;
  public
    /// ABaseUrl: servis ayarındaki taban adres (http.sys biçimi: http://+:2301/hv/api/)
    constructor Create(const ABaseUrl: string);
    /// 'http://+:2301/hv/api/' -> '/hv/api/' (küçük harf, sonda '/')
    class function BasePathOf(const ABaseUrl: string): string; static;
    /// Yol otel kullanıcısına açık mı? Taban adresin altında olmayan ya da '..' içeren yol kapalıdır.
    class function IsPortalPath(const APath: string; const ABasePath: string): Boolean; static;
    class function IsKnownGroup(AUserGroup: Integer): Boolean; static;
    class function Decide(const ARequest: TApiGuardRequest; const ABasePath: string): TApiGuardDecision; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Sparkle.Security,
  uApiClientAddress,
  uApiJwt,
  uApiLog,
  uApiRequestLog;

const
  C_HTTP_UNAUTHORIZED = 401;
  C_HTTP_FORBIDDEN    = 403;
  C_CONTENT_TYPE      = 'application/json; charset=utf-8';
  C_BODY_SESSION      =
    '{"error":{"code":"Unauthorized","message":"The session is invalid; please sign in again"}}';
  C_BODY_PORTAL       = '{"error":{"code":"Forbidden","message":"Only the hotel portal can be used here"}}';
  C_BODY_PASSWORD     =
    '{"error":{"code":"PasswordChangeRequired","message":"You must change your password to continue"}}';
  C_SCHEME_MARK       = '://';
  C_PORTAL_ROOTS: array[0..1] of string = ('auth/', 'hotel/');
  C_PASSWORD_PATHS: array[0..4] of string = ('auth/change-password', 'auth/logout', 'auth/logout-all', 'auth/login',
    'auth/refresh');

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

/// Taban adresten sonrası, küçük harf. Taban adresin altında olmayan ya da '..', '%', '\' içeren yolda boştur.
class function TApiPortalGuardMiddleware.RelativePath(const APath: string; const ABasePath: string): string;
begin
  Result := LowerCase(APath);
  if not Result.StartsWith(ABasePath) or Result.Contains('..') or Result.Contains('%') or Result.Contains('\') then
    Exit('');
  Result := Copy(Result, Length(ABasePath) + 1, MaxInt);
end;

class function TApiPortalGuardMiddleware.IsPortalPath(const APath: string; const ABasePath: string): Boolean;
var
  LPath: string;
  LRoot: string;
begin
  Result := False;
  LPath  := RelativePath(APath, ABasePath);
  for LRoot in C_PORTAL_ROOTS do
  begin
    if LPath.StartsWith(LRoot) then
      Result := True;
  end;
end;

class function TApiPortalGuardMiddleware.IsKnownGroup(AUserGroup: Integer): Boolean;
begin
  Result := (AUserGroup = C_USER_GROUP_STAFF) or (AUserGroup = C_USER_GROUP_PORTAL)
    or (AUserGroup = C_USER_GROUP_API);
end;

class function TApiPortalGuardMiddleware.Decide(const ARequest: TApiGuardRequest;
  const ABasePath: string): TApiGuardDecision;
begin
  Result := gdPass;
  if ARequest.IsExternal and not IsPortalPath(ARequest.Path, ABasePath) then
    Result := gdPortalOnly
  else if ARequest.IsSignedIn then
  begin
    if not IsKnownGroup(ARequest.UserGroup) then
      Result := gdUnauthorized
    else if ARequest.IsExternal and (ARequest.UserGroup <> C_USER_GROUP_PORTAL) then
      Result := gdPortalOnly
    else if (ARequest.UserGroup = C_USER_GROUP_PORTAL) and not IsPortalPath(ARequest.Path, ABasePath) then
      Result := gdPortalOnly
    else if ARequest.MustChange and not MatchStr(RelativePath(ARequest.Path, ABasePath), C_PASSWORD_PATHS) then
      Result := gdChangePassword;
  end;
end;

function TApiPortalGuardMiddleware.ReadRequest(AContext: THttpServerContext): TApiGuardRequest;
var
  LClaim: TUserClaim;
  LUser: IUserIdentity;
begin
  Result            := Default(TApiGuardRequest);
  Result.Path       := AContext.Request.Uri.Path;
  Result.IsExternal := TApiClientAddress.IsExternal(AContext.Request.RemoteIp);
  LUser             := AContext.Request.User;
  Result.IsSignedIn := LUser <> nil;
  if not Result.IsSignedIn then
    Exit;
  LClaim := LUser.Claims.Find(C_CLAIM_USER_GROUP);
  if LClaim <> nil then
    Result.UserGroup := Integer(LClaim.AsInt64);
  Result.MustChange := LUser.Claims.Find(C_CLAIM_MUST_CHANGE) <> nil;
end;

procedure TApiPortalGuardMiddleware.Reject(AContext: THttpServerContext; ADecision: TApiGuardDecision);
var
  LBody: string;
begin
  AContext.Response.StatusCode := C_HTTP_FORBIDDEN;
  case ADecision of
    gdUnauthorized:
      begin
        AContext.Response.StatusCode := C_HTTP_UNAUTHORIZED;
        LBody := C_BODY_SESSION;
      end;
    gdChangePassword:
      LBody := C_BODY_PASSWORD;
  else
    LBody := C_BODY_PORTAL;
    // Dışarıdan tarama log'u doldurmasın; istek logunda zaten bir satırı vardır.
    if AContext.Request.User <> nil then
      TApiLog.Warn(Format('Portal guard refused: UsersID=%s path=%s',
        [TApiRequestLogMiddleware.RequestUser(AContext), AContext.Request.Uri.Path]));
  end;
  AContext.Response.ContentType := C_CONTENT_TYPE;
  AContext.Response.Close(TEncoding.UTF8.GetBytes(LBody));
end;

procedure TApiPortalGuardMiddleware.ProcessRequest(Context: THttpServerContext; Next: THttpServerProc);
var
  LDecision: TApiGuardDecision;
begin
  LDecision := Decide(ReadRequest(Context), FBasePath);
  if LDecision = gdPass then
    Next(Context)
  else
    Reject(Context, LDecision);
end;

end.
