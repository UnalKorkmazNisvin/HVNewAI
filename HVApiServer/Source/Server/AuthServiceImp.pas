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
    function ClientIp: string;
    function CurrentUsersID: Integer;
    function HashToken(const AToken: string): string;
    function VerifyPassword(const AUser: TAuthUser; const APassword: string): Boolean;
    function CanVerify(const AUser: TAuthUser): Boolean;
    function FindPortalUser(ARepository: TAuthRepository; const ARequest: TLoginRequest;
      out AIsVerified: Boolean): TAuthUser;
    function IssueTokens(ARepository: TAuthRepository; const AUser: TAuthUser;
      const ASession: TAuthRefreshToken): TLoginResponse;
    procedure RecordAttempt(ARepository: TAuthRepository; const ARequest: TLoginRequest;
      const AUser: TAuthUser; AOutcome: Integer);
    procedure RejectLogin(ARepository: TAuthRepository; const ARequest: TLoginRequest;
      const AUser: TAuthUser);
    procedure ValidateLoginRequest(ARequest: TLoginRequest);
  public
    function Login(ARequest: TLoginRequest): TLoginResponse;
    function Refresh(ARequest: TRefreshRequest): TLoginResponse;
    procedure Logout(ARequest: TRefreshRequest);
    procedure LogoutAll;
    procedure ChangePassword(ARequest: TChangePasswordRequest);
    function Me: TUserInfo;
  end;

implementation

uses
  Sparkle.Security,
  XData.Sys.Exceptions,
  uApiCrypto,
  uApiDatabase,
  uApiJwt,
  uApiLog,
  uApiPassword,
  uApiRuntime,
  uApiSettings;

const
  C_MSG_INVALID_LOGIN   = 'Invalid user name or password';
  C_MSG_LOCKED          = 'The account is temporarily locked; try again later';
  C_MSG_INVALID_SESSION = 'The session is invalid; please sign in again';
  C_HTTP_BAD_REQUEST    = 400;
  C_HTTP_LOCKED         = 423;
  C_MAX_USERNAME_LENGTH = 240;
  C_MAX_PASSWORD_LENGTH = 1024;
  C_MAX_DEVICE_LENGTH   = 120;
  C_REFRESH_TOKEN_BYTES = 32;
  C_FAMILY_ID_BYTES     = 16;

function TAuthService.ClientIp: string;
begin
  Result := Copy(TXDataOperationContext.Current.Request.RemoteIp, 1, 45);
end;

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

function TAuthService.HashToken(const AToken: string): string;
begin
  Result := TApiCrypto.BytesToHex(TApiCrypto.Sha256(TEncoding.UTF8.GetBytes(AToken)));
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

function TAuthService.VerifyPassword(const AUser: TAuthUser; const APassword: string): Boolean;
var
  LCandidate: string;
begin
  LCandidate := APassword;
  if AUser.HashScheme = C_SCHEME_LEGACY_MD5 then
    LCandidate := TApiPasswordHasher.LegacyDigest(APassword, TApiRuntime.Settings.LegacyMd5Format);
  Result := TApiRuntime.Hasher.Verify(LCandidate, AUser.PasswordHash);
end;

function TAuthService.CanVerify(const AUser: TAuthUser): Boolean;
begin
  Result := AUser.Found and AUser.HasCredential and not AUser.IsLocked;
end;

// Portal girişi. Aynı e-posta birden çok otel kullanıcısında olabilir: parolası tutan ilk kullanıcı girer. Hiçbiri
// tutmazsa denenenlerin hepsine başarısız giriş yazılır (dönen kullanıcınınkini RejectLogin yazar).
function TAuthService.FindPortalUser(ARepository: TAuthRepository; const ARequest: TLoginRequest;
  out AIsVerified: Boolean): TAuthUser;
var
  LIsTried: Boolean;
  LUser: TAuthUser;
  LUsers: TArray<TAuthUser>;
begin
  Result      := Default(TAuthUser);
  AIsVerified := False;
  LIsTried    := False;
  LUsers      := ARepository.ListPortalUsers(Trim(ARequest.UserName));
  for LUser in LUsers do
  begin
    if not Result.Found then
      Result := LUser;
    if not AIsVerified and CanVerify(LUser) then
    begin
      AIsVerified := VerifyPassword(LUser, ARequest.Password);
      if AIsVerified or not LIsTried then
        Result := LUser;
      LIsTried := True;
    end;
  end;
  // Adres yoksa ya da kilitliyse de aynı süre harcanır; sonuç kullanılmaz.
  if not LIsTried then
    TApiRuntime.Hasher.Verify(ARequest.Password, TApiRuntime.DummyHash);
  if AIsVerified then
    Exit;
  for LUser in LUsers do
  begin
    if CanVerify(LUser) and (LUser.UsersID <> Result.UsersID) then
      ARepository.RegisterFailure(LUser.UsersID, TApiRuntime.Settings.LockThreshold,
        TApiRuntime.Settings.LockMinutes);
  end;
end;

procedure TAuthService.RecordAttempt(ARepository: TAuthRepository; const ARequest: TLoginRequest;
  const AUser: TAuthUser; AOutcome: Integer);
var
  LAttempt: TAuthAttempt;
begin
  LAttempt.LoginName  := Trim(ARequest.UserName);
  LAttempt.UsersID    := AUser.UsersID;
  LAttempt.ClientType := ARequest.ClientType;
  LAttempt.IpAddress  := ClientIp;
  LAttempt.Outcome    := AOutcome;
  ARepository.LogAttempt(LAttempt);
end;

// Başarısız girişin nedenini kaydeder ve isteği reddeder. Kilit dışındaki tüm nedenler
// istemciye aynı mesajla döner; böylece kullanıcı adının var olup olmadığı anlaşılmaz.
procedure TAuthService.RejectLogin(ARepository: TAuthRepository; const ARequest: TLoginRequest;
  const AUser: TAuthUser);
var
  LSettings: TApiSettings;
begin
  if AUser.Found and AUser.IsLocked then
  begin
    RecordAttempt(ARepository, ARequest, AUser, C_ATTEMPT_LOCKED);
    raise EXDataHttpException.Create(C_HTTP_LOCKED, C_MSG_LOCKED);
  end;
  if not AUser.Found then
    RecordAttempt(ARepository, ARequest, AUser, C_ATTEMPT_UNKNOWN_USER)
  else if not AUser.HasCredential then
    RecordAttempt(ARepository, ARequest, AUser, C_ATTEMPT_NO_CREDENTIAL)
  else
  begin
    LSettings := TApiRuntime.Settings;
    ARepository.RegisterFailure(AUser.UsersID, LSettings.LockThreshold, LSettings.LockMinutes);
    RecordAttempt(ARepository, ARequest, AUser, C_ATTEMPT_BAD_PASSWORD);
  end;
  raise EXDataHttpUnauthorized.Create(C_MSG_INVALID_LOGIN);
end;

// Yeni refresh token'ı kaydeder ve access token üretir. ASession.FamilyID boşsa yeni oturum açılır,
// doluysa mevcut oturumun rotasyon zinciri sürer.
function TAuthService.IssueTokens(ARepository: TAuthRepository; const AUser: TAuthUser;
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
  LToken.TokenHash       := HashToken(LRawToken);
  LToken.FamilyID        := ASession.FamilyID;
  if LToken.FamilyID = '' then
    LToken.FamilyID := TApiCrypto.BytesToHex(TApiCrypto.RandomBytes(C_FAMILY_ID_BYTES));
  LToken.ClientType      := ASession.ClientType;
  LToken.DeviceName      := Copy(ASession.DeviceName, 1, C_MAX_DEVICE_LENGTH);
  LToken.IpAddress       := ClientIp;
  LToken.LifetimeMinutes := LSettings.RefreshLifetimeMinutes(ASession.ClientType);
  ARepository.InsertRefreshToken(LToken);

  LClaims.UsersID         := AUser.UsersID;
  LClaims.LoginName       := AUser.LoginName;
  LClaims.FullName        := AUser.FullName;
  LClaims.UserType        := AUser.UserType;
  LClaims.LevelID         := AUser.LevelID;
  LClaims.UserGroup       := ARepository.UserGroup(AUser.UsersID);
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

function TAuthService.Login(ARequest: TLoginRequest): TLoginResponse;
var
  LConnection: TFDConnection;
  LRepository: TAuthRepository;
  LSession: TAuthRefreshToken;
  LUser: TAuthUser;
  LVerified: Boolean;
begin
  ValidateLoginRequest(ARequest);
  LConnection := TApiDatabase.NewConnection;
  try
    LRepository := TAuthRepository.Create(LConnection);
    try
      if ARequest.Portal then
        LUser := FindPortalUser(LRepository, ARequest, LVerified)
      else
      begin
        LUser := LRepository.FindUserByLogin(Trim(ARequest.UserName));
        if CanVerify(LUser) then
          LVerified := VerifyPassword(LUser, ARequest.Password)
        else
        begin
          // Kullanıcı yoksa ya da kilitliyse de aynı süre harcanır; sonuç kullanılmaz.
          TApiRuntime.Hasher.Verify(ARequest.Password, TApiRuntime.DummyHash);
          LVerified := False;
        end;
      end;
      if not LVerified then
        RejectLogin(LRepository, ARequest, LUser);

      LRepository.ResetFailures(LUser.UsersID);
      if (LUser.HashScheme = C_SCHEME_LEGACY_MD5) or TApiRuntime.Hasher.NeedsRehash(LUser.PasswordHash) then
        LRepository.SaveCredential(LUser.UsersID, TApiRuntime.Hasher.Hash(ARequest.Password),
          C_SCHEME_PASSWORD);
      LSession            := Default(TAuthRefreshToken);
      LSession.ClientType := ARequest.ClientType;
      LSession.DeviceName := ARequest.DeviceName;
      RecordAttempt(LRepository, ARequest, LUser, C_ATTEMPT_SUCCESS);
      Result := IssueTokens(LRepository, LUser, LSession);
    finally
      LRepository.Free;
    end;
  finally
    LConnection.Free;
  end;
end;

function TAuthService.Refresh(ARequest: TRefreshRequest): TLoginResponse;
var
  LConnection: TFDConnection;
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
      LSession := LRepository.FindRefreshToken(HashToken(ARequest.RefreshToken));
      if not LSession.Found or LSession.IsRevoked or LSession.IsExpired then
        raise EXDataHttpUnauthorized.Create(C_MSG_INVALID_SESSION);
      // Kullanılmış token'ın yeniden gelmesi çalınma işaretidir: oturumun tüm zinciri iptal edilir.
      if LSession.IsUsed or not LRepository.MarkRefreshTokenUsed(LSession.RefreshTokenID) then
      begin
        LRepository.RevokeFamily(LSession.FamilyID);
        TApiLog.Warn(Format('Refresh token reuse detected; session revoked. UsersID=%d IP=%s',
          [LSession.UsersID, ClientIp]));
        raise EXDataHttpUnauthorized.Create(C_MSG_INVALID_SESSION);
      end;
      LUser := LRepository.FindUserById(LSession.UsersID);
      if not LUser.Found or LUser.IsLocked then
      begin
        LRepository.RevokeFamily(LSession.FamilyID);
        raise EXDataHttpUnauthorized.Create(C_MSG_INVALID_SESSION);
      end;
      Result := IssueTokens(LRepository, LUser, LSession);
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
      LSession := LRepository.FindRefreshToken(HashToken(ARequest.RefreshToken));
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

procedure TAuthService.ChangePassword(ARequest: TChangePasswordRequest);
var
  LConnection: TFDConnection;
  LRepository: TAuthRepository;
  LUser: TAuthUser;
  LUsersID: Integer;
begin
  LUsersID := CurrentUsersID;
  if (ARequest = nil) or (Length(ARequest.NewPassword) < TApiRuntime.Settings.MinPasswordLength) or
    (Length(ARequest.NewPassword) > C_MAX_PASSWORD_LENGTH) then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST,
      Format('The new password must be at least %d characters long', [TApiRuntime.Settings.MinPasswordLength]));
  LConnection := TApiDatabase.NewConnection;
  try
    LRepository := TAuthRepository.Create(LConnection);
    try
      LUser := LRepository.FindUserById(LUsersID);
      if not LUser.Found or not LUser.HasCredential or LUser.IsLocked or
        not VerifyPassword(LUser, ARequest.CurrentPassword) then
      begin
        if LUser.Found and LUser.HasCredential then
          LRepository.RegisterFailure(LUsersID, TApiRuntime.Settings.LockThreshold,
            TApiRuntime.Settings.LockMinutes);
        raise EXDataHttpUnauthorized.Create('Current password is incorrect');
      end;
      LRepository.SaveCredential(LUsersID, TApiRuntime.Hasher.Hash(ARequest.NewPassword), C_SCHEME_PASSWORD);
      // Parola değişince tüm cihazlardaki oturumlar kapanır; istemci yeniden giriş yapar.
      LRepository.RevokeAllForUser(LUsersID);
      TApiLog.Info(Format('Password changed. UsersID=%d IP=%s', [LUsersID, ClientIp]));
    finally
      LRepository.Free;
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
