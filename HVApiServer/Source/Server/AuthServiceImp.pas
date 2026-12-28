unit AuthServiceImp;

interface

uses
  System.SysUtils,
  FireDAC.Comp.Client,
  XData.Server.Module,
  XData.Service.Common,
  AuthService,
  uAuthRepository;

type
  [ServiceImplementation]
  TAuthService = class(TInterfacedObject, IAuthService)
  strict private
    function CurrentUsersID: Integer;
    function VerifyPassword(const AUser: TAuthUser; const APassword: string): Boolean;
    function FailureOf(const AUser: TAuthUser): Integer;
    function FindSessionUser(AConnection: TFDConnection; ARepository: TAuthRepository; AUsersID: Integer;
      out AUserGroup: Integer): TAuthUser;
    function IssueTokens(ARepository: TAuthRepository; const AUser: TAuthUser; AUserGroup: Integer;
      const ASession: TAuthRefreshToken): TLoginResponse;
    function LoginPortal(ARequest: TLoginRequest): TLoginResponse;
    function LoginStaff(ARequest: TLoginRequest): TLoginResponse;
    function NewSession(ARequest: TLoginRequest): TAuthRefreshToken;
    procedure CheckNewPassword(const APassword: string; const ANames: TArray<string>);
    procedure RecordAttempt(ARepository: TAuthRepository; const ARequest: TLoginRequest;
      const AUser: TAuthUser; AOutcome: Integer);
    procedure RejectLogin(ARepository: TAuthRepository; const ARequest: TLoginRequest;
      const AUser: TAuthUser);
    procedure RejectReusedToken(ARepository: TAuthRepository; const ASession: TAuthRefreshToken);
    procedure WaitForRejection(AStartedAt: UInt64);
    procedure ValidateLoginRequest(ARequest: TLoginRequest);
  public
    function Login(ARequest: TLoginRequest): TLoginResponse;
    function Refresh(ARequest: TRefreshRequest): TLoginResponse;
    procedure Logout(ARequest: TRefreshRequest);
    procedure LogoutAll;
    procedure ChangePassword(ARequest: TChangePasswordRequest);
    procedure PortalLink(ARequest: TPortalLinkRequest);
    procedure PortalPassword(ARequest: TPortalPasswordRequest);
    function Me: TUserInfo;
  end;

implementation

uses
  System.Classes,
  Sparkle.Security,
  XData.Sys.Exceptions,
  uApiCrypto,
  uApiDatabase,
  uApiJwt,
  uApiLog,
  uApiLoginThrottle,
  uApiPassword,
  uApiPasswordPolicy,
  uApiPortalGuard,
  uApiRequestInfo,
  uApiRuntime,
  uApiSettings,
  uPortalAccountRepository,
  uPortalPasswordMails;

const
  C_MSG_INVALID_LOGIN   = 'Invalid user name or password';
  C_MSG_LOCKED          = 'The account is temporarily locked; try again later';
  C_MSG_INVALID_SESSION = 'The session is invalid; please sign in again';
  C_MSG_ONLY_PORTAL     = 'Only the hotel portal can be used from this address';
  C_MSG_SLOW_DOWN       = 'Too many attempts; please try again later';
  C_MSG_NO_MAIL         = 'Password links are not sent at the moment; please contact us';
  C_MSG_BAD_LINK        = 'The link has been used or has expired; please ask for a new one';
  C_MSG_SAME_PASSWORD   = 'The new password must be different from the current one';
  C_HTTP_BAD_REQUEST    = 400;
  C_HTTP_FORBIDDEN      = 403;
  C_HTTP_GONE           = 410;
  C_HTTP_UNPROCESSABLE  = 422;
  C_HTTP_LOCKED         = 423;
  C_HTTP_TOO_MANY       = 429;
  C_CLIENT_DESKTOP      = 1;
  // Portalın başarısız girişleri bu sürenin katlarında cevaplanır; veritabanı işinin süresi görünmez.
  C_REJECTION_STEP_MS   = 1000;
  C_MAX_USERNAME_LENGTH = 240;
  C_MAX_PASSWORD_LENGTH = 1024;
  C_MAX_DEVICE_LENGTH   = 120;
  C_REFRESH_TOKEN_BYTES = 32;
  C_FAMILY_ID_BYTES     = 16;

function TAuthService.CurrentUsersID: Integer;
var
  LClaim: TUserClaim;
  LUser: IUserIdentity;
begin
  LUser := TXDataOperationContext.Current.Request.User;
  if LUser = nil then
    raise EXDataHttpUnauthorized.Create(C_MSG_INVALID_SESSION);
  LClaim := LUser.Claims.Find('sub');
  if LClaim = nil then
    raise EXDataHttpUnauthorized.Create(C_MSG_INVALID_SESSION);
  Result := StrToIntDef(LClaim.AsString, 0);
  if Result <= 0 then
    raise EXDataHttpUnauthorized.Create(C_MSG_INVALID_SESSION);
end;

procedure TAuthService.ValidateLoginRequest(ARequest: TLoginRequest);
begin
  if ARequest = nil then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'Request body is empty');
  if (Trim(ARequest.UserName) = '') or (ARequest.Password = '') then
    raise EXDataHttpUnauthorized.Create(C_MSG_INVALID_LOGIN);
  if (Length(ARequest.UserName) > C_MAX_USERNAME_LENGTH) or
    (Length(ARequest.Password) > C_MAX_PASSWORD_LENGTH) then
    raise EXDataHttpUnauthorized.Create(C_MSG_INVALID_LOGIN);
  if (ARequest.ClientType < 1) or (ARequest.ClientType > 3) then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'ClientType must be 1, 2 or 3');
end;

// Her denemede tam bir PBKDF2 hesaplanır: kullanıcı yoksa, parolası yoksa ya da kilitliyse de aynı süre harcanır.
function TAuthService.VerifyPassword(const AUser: TAuthUser; const APassword: string): Boolean;
var
  LCandidate: string;
begin
  if not AUser.Found or not AUser.HasCredential or AUser.IsLocked then
  begin
    TApiRuntime.Hasher.Verify(APassword, TApiRuntime.DummyHash);
    Exit(False);
  end;
  LCandidate := APassword;
  if AUser.HashScheme = C_SCHEME_LEGACY_MD5 then
    LCandidate := TApiPasswordHasher.LegacyDigest(APassword, TApiRuntime.Settings.LegacyMd5Format);
  Result := TApiRuntime.Hasher.Verify(LCandidate, AUser.PasswordHash);
end;

function TAuthService.FailureOf(const AUser: TAuthUser): Integer;
begin
  if not AUser.Found then
    Result := C_ATTEMPT_UNKNOWN_USER
  else if AUser.IsLocked then
    Result := C_ATTEMPT_LOCKED
  else if not AUser.HasCredential then
    Result := C_ATTEMPT_NO_CREDENTIAL
  else
    Result := C_ATTEMPT_BAD_PASSWORD;
end;

procedure TAuthService.RecordAttempt(ARepository: TAuthRepository; const ARequest: TLoginRequest;
  const AUser: TAuthUser; AOutcome: Integer);
var
  LAttempt: TAuthAttempt;
begin
  LAttempt.LoginName  := Trim(ARequest.UserName);
  LAttempt.UsersID    := AUser.UsersID;
  LAttempt.ClientType := ARequest.ClientType;
  LAttempt.IpAddress  := TApiRequestInfo.ClientIp;
  LAttempt.Outcome    := AOutcome;
  ARepository.LogAttempt(LAttempt);
end;

// Personel girişi. Başarısızlığın nedenini kaydeder ve isteği reddeder. Kilit dışındaki tüm nedenler
// istemciye aynı mesajla döner; böylece kullanıcı adının var olup olmadığı anlaşılmaz.
procedure TAuthService.RejectLogin(ARepository: TAuthRepository; const ARequest: TLoginRequest;
  const AUser: TAuthUser);
var
  LOutcome: Integer;
begin
  LOutcome := FailureOf(AUser);
  if LOutcome = C_ATTEMPT_BAD_PASSWORD then
    ARepository.RegisterFailure(AUser.UsersID, TApiRuntime.Settings.LockThreshold,
      TApiRuntime.Settings.LockMinutes);
  RecordAttempt(ARepository, ARequest, AUser, LOutcome);
  if LOutcome = C_ATTEMPT_LOCKED then
    raise EXDataHttpException.Create(C_HTTP_LOCKED, C_MSG_LOCKED);
  raise EXDataHttpUnauthorized.Create(C_MSG_INVALID_LOGIN);
end;

procedure TAuthService.WaitForRejection(AStartedAt: UInt64);
begin
  TThread.Sleep(C_REJECTION_STEP_MS - Integer((TThread.GetTickCount64 - AStartedAt) mod C_REJECTION_STEP_MS));
end;

function TAuthService.NewSession(ARequest: TLoginRequest): TAuthRefreshToken;
begin
  Result            := Default(TAuthRefreshToken);
  Result.ClientType := ARequest.ClientType;
  Result.DeviceName := ARequest.DeviceName;
end;

// Yeni refresh token'ı kaydeder ve access token üretir. ASession.FamilyID boşsa yeni oturum açılır,
// doluysa mevcut oturumun rotasyon zinciri sürer.
function TAuthService.IssueTokens(ARepository: TAuthRepository; const AUser: TAuthUser; AUserGroup: Integer;
  const ASession: TAuthRefreshToken): TLoginResponse;
var
  LClaims: TApiJwtClaims;
  LRawToken: string;
  LSettings: TApiSettings;
  LToken: TAuthNewRefreshToken;
begin
  LSettings              := TApiRuntime.Settings;
  LRawToken              := TApiCrypto.Base64UrlEncode(TApiCrypto.RandomBytes(C_REFRESH_TOKEN_BYTES));
  LToken.UsersID         := AUser.UsersID;
  LToken.TokenHash       := TApiCrypto.Sha256Hex(LRawToken);
  LToken.FamilyID        := ASession.FamilyID;
  if LToken.FamilyID = '' then
    LToken.FamilyID := TApiCrypto.BytesToHex(TApiCrypto.RandomBytes(C_FAMILY_ID_BYTES));
  LToken.ClientType      := ASession.ClientType;
  LToken.DeviceName      := Copy(ASession.DeviceName, 1, C_MAX_DEVICE_LENGTH);
  LToken.IpAddress       := TApiRequestInfo.ClientIp;
  LToken.LifetimeMinutes := LSettings.RefreshLifetimeMinutes(ASession.ClientType);
  ARepository.InsertRefreshToken(LToken);

  LClaims.UsersID         := AUser.UsersID;
  LClaims.LoginName       := AUser.LoginName;
  LClaims.FullName        := AUser.FullName;
  LClaims.UserType        := AUser.UserType;
  LClaims.LevelID         := AUser.LevelID;
  LClaims.UserGroup       := AUserGroup;
  // Eski HVDesktop'ın girişte parola değiştirme adımı yoktur; ayar kapalıyken masaüstü token'ı kısıtlanmaz.
  LClaims.MustChange      := AUser.MustChange and ((ASession.ClientType <> C_CLIENT_DESKTOP)
    or LSettings.RequireDesktopPasswordChange);
  LClaims.SessionId       := LToken.FamilyID;
  LClaims.LifetimeSeconds := LSettings.AccessTokenMinutes * 60;

  Result := TLoginResponse.Create;
  try
    Result.AccessToken        := TApiJwt.CreateToken(LClaims, TApiRuntime.JwtSecret);
    Result.RefreshToken       := LRawToken;
    Result.TokenType          := 'Bearer';
    Result.ExpiresIn          := LClaims.LifetimeSeconds;
    Result.UsersID            := AUser.UsersID;
    Result.LoginName          := AUser.LoginName;
    Result.FullName           := AUser.FullName;
    Result.UserType           := AUser.UserType;
    Result.LevelID            := AUser.LevelID;
    Result.LanguageCode       := AUser.LanguageCode;
    Result.MustChangePassword := AUser.MustChange;
  except
    Result.Free;
    raise;
  end;
end;

// Otel kullanıcısı buradan giremez: parolası doğru olsa da aynı 401 döner. Grup kesin bilinmiyorsa (0) giriş yoktur.
function TAuthService.LoginStaff(ARequest: TLoginRequest): TLoginResponse;
var
  LConnection: TFDConnection;
  LGroup: Integer;
  LRepository: TAuthRepository;
  LUser: TAuthUser;
begin
  LConnection := TApiDatabase.NewConnection;
  try
    LRepository := TAuthRepository.Create(LConnection);
    try
      LUser := LRepository.FindUserByLogin(Trim(ARequest.UserName));
      if not VerifyPassword(LUser, ARequest.Password) then
        RejectLogin(LRepository, ARequest, LUser);
      LGroup := LRepository.UserGroup(LUser.UsersID);
      if (LGroup = C_USER_GROUP_PORTAL) or not TApiPortalGuardMiddleware.IsKnownGroup(LGroup) then
      begin
        RecordAttempt(LRepository, ARequest, LUser, C_ATTEMPT_NOT_ALLOWED);
        raise EXDataHttpUnauthorized.Create(C_MSG_INVALID_LOGIN);
      end;
      LRepository.ResetFailures(LUser.UsersID);
      // Yalnızca özet yenilenir; "parolasını değiştirmeli" işareti kullanıcı değiştirene kadar kalır.
      if (LUser.HashScheme = C_SCHEME_LEGACY_MD5) or TApiRuntime.Hasher.NeedsRehash(LUser.PasswordHash) then
        LRepository.SaveCredential(LUser.UsersID, TApiRuntime.Hasher.Hash(ARequest.Password),
          C_SCHEME_PASSWORD, LUser.MustChange);
      RecordAttempt(LRepository, ARequest, LUser, C_ATTEMPT_SUCCESS);
      if LUser.MustChange and (ARequest.ClientType = C_CLIENT_DESKTOP)
        and not TApiRuntime.Settings.RequireDesktopPasswordChange then
        TApiLog.Warn(Format('User %d signed in on the desktop with a password that has to be changed',
          [LUser.UsersID]));
      Result := IssueTokens(LRepository, LUser, LGroup, NewSession(ARequest));
    finally
      LRepository.Free;
    end;
  finally
    LConnection.Free;
  end;
end;

// Portalın hesabı e-posta adresidir (Sql\137); aynı adresteki kullanıcılar tek parolayla girer. Bütün başarısızlıklar
// (kilit de) aynı 401'dir ve adresin kayıtlı olup olmadığı cevap süresinden anlaşılmaz.
function TAuthService.LoginPortal(ARequest: TLoginRequest): TLoginResponse;
var
  LAccounts: TPortalAccountRepository;
  LConnection: TFDConnection;
  LRepository: TAuthRepository;
  LStartedAt: UInt64;
  LUser: TAuthUser;
begin
  Result      := nil;
  LStartedAt  := TThread.GetTickCount64;
  LConnection := TApiDatabase.NewConnection;
  try
    LRepository := TAuthRepository.Create(LConnection);
    try
      LAccounts := TPortalAccountRepository.Create(LConnection);
      try
        LUser := LAccounts.FindByEmail(Trim(ARequest.UserName));
        if VerifyPassword(LUser, ARequest.Password) then
        begin
          LAccounts.ResetFailures(LUser.UsersID);
          RecordAttempt(LRepository, ARequest, LUser, C_ATTEMPT_SUCCESS);
          Result := IssueTokens(LRepository, LUser, C_USER_GROUP_PORTAL, NewSession(ARequest));
        end
        else
        begin
          if FailureOf(LUser) = C_ATTEMPT_BAD_PASSWORD then
            LAccounts.RegisterFailure(LUser.UsersID, TApiRuntime.Settings.LockThreshold,
              TApiRuntime.Settings.LockMinutes);
          RecordAttempt(LRepository, ARequest, LUser, FailureOf(LUser));
        end;
      finally
        LAccounts.Free;
      end;
    finally
      LRepository.Free;
    end;
  finally
    LConnection.Free;
  end;
  if Result = nil then
  begin
    // Bağlantı havuza döndükten sonra beklenir.
    WaitForRejection(LStartedAt);
    raise EXDataHttpUnauthorized.Create(C_MSG_INVALID_LOGIN);
  end;
end;

function TAuthService.Login(ARequest: TLoginRequest): TLoginResponse;
var
  LIp: string;
begin
  ValidateLoginRequest(ARequest);
  if TApiRequestInfo.IsExternal and not ARequest.Portal then
    raise EXDataHttpException.Create(C_HTTP_FORBIDDEN, C_MSG_ONLY_PORTAL);
  LIp := TApiRequestInfo.ClientIp;
  if not TApiLoginThrottle.Shared.TryLogin(LIp, ARequest.Password, TThread.GetTickCount64) then
    raise EXDataHttpException.Create(C_HTTP_TOO_MANY, C_MSG_SLOW_DOWN);
  try
    if ARequest.Portal then
      Result := LoginPortal(ARequest)
    else
      Result := LoginStaff(ARequest);
    TApiLoginThrottle.Shared.Forget(LIp, ARequest.Password);
  except
    on E: Exception do
    begin
      // Veritabanı ya da sunucu hatası kullanıcının denemesi sayılmaz.
      if not (E is EXDataHttpUnauthorized) and not (E is EXDataHttpException) then
        TApiLoginThrottle.Shared.Forget(LIp, ARequest.Password);
      raise;
    end;
  end;
end;

// Kullanılmış token'ın yeniden gelmesi çalınma işaretidir: oturumun tüm zinciri iptal edilir.
procedure TAuthService.RejectReusedToken(ARepository: TAuthRepository; const ASession: TAuthRefreshToken);
begin
  ARepository.RevokeFamily(ASession.FamilyID);
  TApiLog.Warn(Format('Refresh token reuse detected; session revoked. UsersID=%d IP=%s',
    [ASession.UsersID, TApiRequestInfo.ClientIp]));
  raise EXDataHttpUnauthorized.Create(C_MSG_INVALID_SESSION);
end;

// Süren oturumun kullanıcısı; Found False ise oturum biter. Portal hesabı kilitlenince açık oturum kapanmaz: yanlış
// parola deneyen biri oteli portaldan atamasın.
function TAuthService.FindSessionUser(AConnection: TFDConnection; ARepository: TAuthRepository; AUsersID: Integer;
  out AUserGroup: Integer): TAuthUser;
var
  LAccounts: TPortalAccountRepository;
begin
  AUserGroup := ARepository.UserGroup(AUsersID);
  if AUserGroup = C_USER_GROUP_PORTAL then
  begin
    LAccounts := TPortalAccountRepository.Create(AConnection);
    try
      Result       := LAccounts.FindById(AUsersID);
      Result.Found := Result.Found and Result.HasCredential;
    finally
      LAccounts.Free;
    end;
  end
  else
  begin
    Result       := ARepository.FindUserById(AUsersID);
    Result.Found := Result.Found and not Result.IsLocked and TApiPortalGuardMiddleware.IsKnownGroup(AUserGroup);
  end;
end;

function TAuthService.Refresh(ARequest: TRefreshRequest): TLoginResponse;
var
  LConnection: TFDConnection;
  LGroup: Integer;
  LRepository: TAuthRepository;
  LSession: TAuthRefreshToken;
  LUser: TAuthUser;
begin
  if (ARequest = nil) or (ARequest.RefreshToken = '') then
    raise EXDataHttpUnauthorized.Create(C_MSG_INVALID_SESSION);
  LConnection := TApiDatabase.NewConnection;
  try
    LRepository := TAuthRepository.Create(LConnection);
    try
      LSession := LRepository.FindRefreshToken(TApiCrypto.Sha256Hex(ARequest.RefreshToken));
      if not LSession.Found or LSession.IsRevoked or LSession.IsExpired then
        raise EXDataHttpUnauthorized.Create(C_MSG_INVALID_SESSION);
      if LSession.IsUsed then
        RejectReusedToken(LRepository, LSession);
      // Kullanıcı ve grubu token kullanılmış sayılmadan okunur: okuma hata verirse istemci aynı token'la yineler.
      LUser := FindSessionUser(LConnection, LRepository, LSession.UsersID, LGroup);
      if not LUser.Found then
      begin
        LRepository.RevokeFamily(LSession.FamilyID);
        raise EXDataHttpUnauthorized.Create(C_MSG_INVALID_SESSION);
      end;
      if TApiRequestInfo.IsExternal and (LGroup <> C_USER_GROUP_PORTAL) then
        raise EXDataHttpUnauthorized.Create(C_MSG_INVALID_SESSION);
      if not LRepository.MarkRefreshTokenUsed(LSession.RefreshTokenID) then
        RejectReusedToken(LRepository, LSession);
      Result := IssueTokens(LRepository, LUser, LGroup, LSession);
    finally
      LRepository.Free;
    end;
  finally
    LConnection.Free;
  end;
end;

procedure TAuthService.Logout(ARequest: TRefreshRequest);
var
  LConnection: TFDConnection;
  LRepository: TAuthRepository;
  LSession: TAuthRefreshToken;
begin
  if (ARequest = nil) or (ARequest.RefreshToken = '') then
    Exit;
  LConnection := TApiDatabase.NewConnection;
  try
    LRepository := TAuthRepository.Create(LConnection);
    try
      LSession := LRepository.FindRefreshToken(TApiCrypto.Sha256Hex(ARequest.RefreshToken));
      if LSession.Found then
        LRepository.RevokeFamily(LSession.FamilyID);
    finally
      LRepository.Free;
    end;
  finally
    LConnection.Free;
  end;
end;

procedure TAuthService.LogoutAll;
var
  LConnection: TFDConnection;
  LRepository: TAuthRepository;
  LUsersID: Integer;
begin
  LUsersID    := CurrentUsersID;
  LConnection := TApiDatabase.NewConnection;
  try
    LRepository := TAuthRepository.Create(LConnection);
    try
      LRepository.RevokeAllForUser(LUsersID);
    finally
      LRepository.Free;
    end;
  finally
    LConnection.Free;
  end;
end;

procedure TAuthService.CheckNewPassword(const APassword: string; const ANames: TArray<string>);
var
  LProblem: string;
begin
  LProblem := TApiPasswordPolicy.Problem(APassword, TApiRuntime.Settings.MinPasswordLength, C_MAX_PASSWORD_LENGTH,
    ANames + [TApiRuntime.Settings.CompanyName]);
  if LProblem <> '' then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, LProblem);
end;

// Parola değişince tüm cihazlardaki oturumlar kapanır; istemci yeniden giriş yapar. Verilmiş access token'lar süreleri
// (AccessTokenMinutes) dolana kadar geçerlidir.
procedure TAuthService.ChangePassword(ARequest: TChangePasswordRequest);
var
  LAccounts: TPortalAccountRepository;
  LConnection: TFDConnection;
  LIsPortal: Boolean;
  LRepository: TAuthRepository;
  LUser: TAuthUser;
  LUsersID: Integer;
begin
  LUsersID := CurrentUsersID;
  if (ARequest = nil) or (Length(ARequest.CurrentPassword) > C_MAX_PASSWORD_LENGTH) then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'Request body is not valid');
  LConnection := TApiDatabase.NewConnection;
  try
    LRepository := TAuthRepository.Create(LConnection);
    try
      LAccounts := TPortalAccountRepository.Create(LConnection);
      try
        LIsPortal := LRepository.UserGroup(LUsersID) = C_USER_GROUP_PORTAL;
        if LIsPortal then
          LUser := LAccounts.FindById(LUsersID)
        else
          LUser := LRepository.FindUserById(LUsersID);
        CheckNewPassword(ARequest.NewPassword, [LUser.LoginName, LUser.FullName]);
        if not VerifyPassword(LUser, ARequest.CurrentPassword) then
        begin
          if FailureOf(LUser) = C_ATTEMPT_BAD_PASSWORD then
          begin
            if LIsPortal then
              LAccounts.RegisterFailure(LUsersID, TApiRuntime.Settings.LockThreshold,
                TApiRuntime.Settings.LockMinutes)
            else
              LRepository.RegisterFailure(LUsersID, TApiRuntime.Settings.LockThreshold,
                TApiRuntime.Settings.LockMinutes);
          end;
          raise EXDataHttpUnauthorized.Create('Current password is incorrect');
        end;
        if ARequest.NewPassword = ARequest.CurrentPassword then
          raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, C_MSG_SAME_PASSWORD);
        if LIsPortal then
          LAccounts.SavePassword(LUsersID, TApiRuntime.Hasher.Hash(ARequest.NewPassword))
        else
        begin
          LRepository.SaveCredential(LUsersID, TApiRuntime.Hasher.Hash(ARequest.NewPassword), C_SCHEME_PASSWORD,
            False);
          LRepository.RevokeAllForUser(LUsersID);
        end;
        TApiLog.Info(Format('Password changed. UsersID=%d IP=%s', [LUsersID, TApiRequestInfo.ClientIp]));
      finally
        LAccounts.Free;
      end;
    finally
      LRepository.Free;
    end;
  finally
    LConnection.Free;
  end;
end;

// Adresin kayıtlı olup olmadığına burada bakılmaz: istek sıraya alınır, cevap her adreste aynıdır.
procedure TAuthService.PortalLink(ARequest: TPortalLinkRequest);
var
  LAccounts: TPortalAccountRepository;
  LConnection: TFDConnection;
  LIp: string;
  LIsOpen: Boolean;
begin
  if (ARequest = nil) or (Trim(ARequest.Email) = '') or (Length(ARequest.Email) > C_MAX_USERNAME_LENGTH) then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'The e-mail address is missing or not valid');
  LConnection := TApiDatabase.NewConnection;
  try
    LAccounts := TPortalAccountRepository.Create(LConnection);
    try
      LIsOpen := LAccounts.IsMailOpen;
    finally
      LAccounts.Free;
    end;
  finally
    LConnection.Free;
  end;
  if not LIsOpen or not TPortalPasswordMails.IsConfigured then
    raise EXDataHttpException.Create(C_HTTP_UNPROCESSABLE, C_MSG_NO_MAIL);
  LIp := TApiRequestInfo.ClientIp;
  if not TApiLoginThrottle.Shared.TryLink(LIp, TThread.GetTickCount64) then
    raise EXDataHttpException.Create(C_HTTP_TOO_MANY, C_MSG_SLOW_DOWN);
  TPortalPasswordMails.Enqueue(Trim(ARequest.Email), Copy(ARequest.Language, 1, 2), LIp);
end;

procedure TAuthService.PortalPassword(ARequest: TPortalPasswordRequest);
var
  LAccounts: TPortalAccountRepository;
  LConnection: TFDConnection;
  LEmail: string;
  LTokenHash: string;
begin
  if (ARequest = nil) or (ARequest.Token = '') or (Length(ARequest.Token) > C_MAX_PASSWORD_LENGTH) then
    raise EXDataHttpException.Create(C_HTTP_GONE, C_MSG_BAD_LINK);
  LTokenHash  := TApiCrypto.Sha256Hex(ARequest.Token);
  LConnection := TApiDatabase.NewConnection;
  try
    LAccounts := TPortalAccountRepository.Create(LConnection);
    try
      LEmail := LAccounts.FindLink(LTokenHash);
      if LEmail = '' then
        raise EXDataHttpException.Create(C_HTTP_GONE, C_MSG_BAD_LINK);
      CheckNewPassword(ARequest.NewPassword, [LEmail]);
      if not LAccounts.UseLink(LTokenHash, TApiRuntime.Hasher.Hash(ARequest.NewPassword)) then
        raise EXDataHttpException.Create(C_HTTP_GONE, C_MSG_BAD_LINK);
      TApiLog.Info('Portal password was set with a link. IP=' + TApiRequestInfo.ClientIp);
    finally
      LAccounts.Free;
    end;
  finally
    LConnection.Free;
  end;
end;

function TAuthService.Me: TUserInfo;
var
  LConnection: TFDConnection;
  LRepository: TAuthRepository;
  LUser: TAuthUser;
  LUsersID: Integer;
begin
  LUsersID    := CurrentUsersID;
  LConnection := TApiDatabase.NewConnection;
  try
    LRepository := TAuthRepository.Create(LConnection);
    try
      LUser := LRepository.FindUserById(LUsersID);
    finally
      LRepository.Free;
    end;
  finally
    LConnection.Free;
  end;
  if not LUser.Found then
    raise EXDataHttpUnauthorized.Create(C_MSG_INVALID_SESSION);
  Result              := TUserInfo.Create;
  Result.UsersID      := LUser.UsersID;
  Result.LoginName    := LUser.LoginName;
  Result.FullName     := LUser.FullName;
  Result.UserType     := LUser.UserType;
  Result.LevelID      := LUser.LevelID;
  Result.LanguageCode := LUser.LanguageCode;
end;

initialization
  RegisterServiceType(TAuthService);

end.
