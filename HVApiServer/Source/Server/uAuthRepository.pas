unit uAuthRepository;

interface

uses
  System.SysUtils,
  FireDAC.Comp.Client;

const
  C_SCHEME_LEGACY_MD5 = 1;  // PBKDF2(eski istemcinin MD5 metni)
  C_SCHEME_PASSWORD   = 2;  // PBKDF2(parola)

  C_ATTEMPT_SUCCESS       = 1;
  C_ATTEMPT_BAD_PASSWORD  = 2;
  C_ATTEMPT_LOCKED        = 3;
  C_ATTEMPT_UNKNOWN_USER  = 4;
  C_ATTEMPT_NO_CREDENTIAL = 5;

type
  TAuthUser = record
    Found: Boolean;
    UsersID: Integer;
    LoginName: string;
    FullName: string;
    LanguageCode: string;
    UserType: Integer;
    LevelID: Integer;
    HasCredential: Boolean;
    PasswordHash: string;
    HashScheme: Integer;
    MustChange: Boolean;
    IsLocked: Boolean;
  end;

  TAuthRefreshToken = record
    Found: Boolean;
    RefreshTokenID: Int64;
    UsersID: Integer;
    FamilyID: string;
    ClientType: Integer;
    DeviceName: string;
    IsUsed: Boolean;
    IsRevoked: Boolean;
    IsExpired: Boolean;
  end;

  TAuthNewRefreshToken = record
    UsersID: Integer;
    TokenHash: string;
    FamilyID: string;
    ClientType: Integer;
    DeviceName: string;
    IpAddress: string;
    LifetimeMinutes: Integer;
  end;

  TAuthAttempt = record
    LoginName: string;
    UsersID: Integer;
    ClientType: Integer;
    IpAddress: string;
    Outcome: Integer;
  end;

  TAuthLegacyUser = record
    UsersID: Integer;
    LegacyPassword: string;
  end;

  /// Kimlik doğrulama verisine erişim. Burada SQL metni yoktur; tüm sorgular
  /// Sql\004_auth_procedures.sql dosyasındaki auth şeması yordamlarındadır (portal: Sql\136). Bağlantının sahibi
  /// çağırandır.
  /// Zaman karşılaştırmaları sunucu saatine bağımlı kalmasın diye SQL Server'da SYSUTCDATETIME() ile yapılır.
  TAuthRepository = class
  strict private
    FConnection: TFDConnection;
    function NewProc(const AName: string): TFDStoredProc;
    function ReadUser(AProc: TFDStoredProc): TAuthUser;
    /// Tek parametresi @UsersID olan ve sonuç döndürmeyen yordamlar.
    procedure ExecuteForUser(const AName: string; AUsersID: Integer);
  public
    constructor Create(AConnection: TFDConnection);
    function FindUserByLogin(const ALoginName: string): TAuthUser;
    function FindUserById(AUsersID: Integer): TAuthUser;
    /// Bu e-posta adresindeki otel kullanıcıları; adres birden çok kullanıcıda olabilir. Personel dönmez.
    function ListPortalUsers(const AEmail: string): TArray<TAuthUser>;
    /// [system].[UserGroupOf]: 1031 personel, 1032 otel, 1033 API kullanıcısı
    function UserGroup(AUsersID: Integer): Integer;
    procedure SaveCredential(AUsersID: Integer; const APasswordHash: string; AHashScheme: Integer);
    procedure RegisterFailure(AUsersID: Integer; AThreshold: Integer; ALockMinutes: Integer);
    procedure ResetFailures(AUsersID: Integer);
    procedure InsertRefreshToken(const AToken: TAuthNewRefreshToken);
    function FindRefreshToken(const ATokenHash: string): TAuthRefreshToken;
    /// Token'ı kullanılmış işaretler. False dönerse token daha önce kullanılmış ya da iptal edilmiştir.
    function MarkRefreshTokenUsed(ARefreshTokenID: Int64): Boolean;
    procedure RevokeFamily(const AFamilyID: string);
    procedure RevokeAllForUser(AUsersID: Integer);
    procedure LogAttempt(const AAttempt: TAuthAttempt);
    function ListLegacyUsers: TArray<TAuthLegacyUser>;
  end;

implementation

uses
  Data.DB,
  FireDAC.Stan.Param,
  uApiStoredProc;

const
  C_SCHEMA = 'auth';

  C_PROC_USER_BY_LOGIN    = 'GetUserByLogin';
  C_PROC_USER_BY_ID       = 'GetUserByID';
  C_PROC_PORTAL_USERS     = 'GetPortalUsers';
  C_PROC_USER_GROUP       = 'GetUserGroup';
  C_PROC_SAVE_CREDENTIAL  = 'SaveCredential';
  C_PROC_REGISTER_FAILURE = 'RegisterLoginFailure';
  C_PROC_RESET_FAILURES   = 'ResetLoginFailures';
  C_PROC_ADD_TOKEN        = 'AddRefreshToken';
  C_PROC_GET_TOKEN        = 'GetRefreshToken';
  C_PROC_USE_TOKEN        = 'UseRefreshToken';
  C_PROC_REVOKE_FAMILY    = 'RevokeTokenFamily';
  C_PROC_REVOKE_USER      = 'RevokeUserTokens';
  C_PROC_LOG_ATTEMPT      = 'LogLoginAttempt';
  C_PROC_LEGACY_USERS     = 'GetLegacyUsers';

  C_MAX_LOGIN_NAME = 240;

constructor TAuthRepository.Create(AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

function TAuthRepository.NewProc(const AName: string): TFDStoredProc;
begin
  Result := TApiStoredProc.New(FConnection, C_SCHEMA, AName);
end;

procedure TAuthRepository.ExecuteForUser(const AName: string; AUsersID: Integer);
var
  LProc: TFDStoredProc;
begin
  LProc := NewProc(AName);
  try
    TApiStoredProc.Param(LProc, 'UsersID').Value := AUsersID;
    LProc.ExecProc;
  finally
    LProc.Free;
  end;
end;

function TAuthRepository.ReadUser(AProc: TFDStoredProc): TAuthUser;
begin
  Result       := Default(TAuthUser);
  Result.Found := not AProc.Eof;
  if not Result.Found then
    Exit;
  Result.UsersID       := AProc.FieldByName('UsersID').AsInteger;
  Result.LoginName     := AProc.FieldByName('LoginName').AsString;
  Result.FullName      := AProc.FieldByName('FullName').AsString;
  Result.LanguageCode  := AProc.FieldByName('LanguageCode').AsString;
  Result.UserType      := AProc.FieldByName('UserType').AsInteger;
  Result.LevelID       := AProc.FieldByName('LevelID').AsInteger;
  Result.HasCredential := not AProc.FieldByName('PasswordHash').IsNull;
  Result.PasswordHash  := AProc.FieldByName('PasswordHash').AsString;
  Result.HashScheme    := AProc.FieldByName('HashScheme').AsInteger;
  Result.MustChange    := AProc.FieldByName('MustChange').AsBoolean;
  Result.IsLocked      := AProc.FieldByName('IsLocked').AsInteger = 1;
end;

function TAuthRepository.FindUserByLogin(const ALoginName: string): TAuthUser;
var
  LProc: TFDStoredProc;
begin
  LProc := NewProc(C_PROC_USER_BY_LOGIN);
  try
    TApiStoredProc.Param(LProc, 'LoginName').Value := Copy(ALoginName, 1, C_MAX_LOGIN_NAME);
    LProc.Open;
    Result := ReadUser(LProc);
  finally
    LProc.Free;
  end;
end;

function TAuthRepository.FindUserById(AUsersID: Integer): TAuthUser;
var
  LProc: TFDStoredProc;
begin
  LProc := NewProc(C_PROC_USER_BY_ID);
  try
    TApiStoredProc.Param(LProc, 'UsersID').Value := AUsersID;
    LProc.Open;
    Result := ReadUser(LProc);
  finally
    LProc.Free;
  end;
end;

function TAuthRepository.ListPortalUsers(const AEmail: string): TArray<TAuthUser>;
var
  LProc: TFDStoredProc;
begin
  Result := nil;
  LProc  := NewProc(C_PROC_PORTAL_USERS);
  try
    TApiStoredProc.Param(LProc, 'Email').Value := Copy(AEmail, 1, C_MAX_LOGIN_NAME);
    LProc.Open;
    while not LProc.Eof do
    begin
      Result := Result + [ReadUser(LProc)];
      LProc.Next;
    end;
  finally
    LProc.Free;
  end;
end;

function TAuthRepository.UserGroup(AUsersID: Integer): Integer;
var
  LProc: TFDStoredProc;
begin
  Result := 0;
  LProc  := NewProc(C_PROC_USER_GROUP);
  try
    TApiStoredProc.Param(LProc, 'UsersID').Value := AUsersID;
    LProc.Open;
    if not LProc.Eof then
      Result := LProc.FieldByName('UserGroup').AsInteger;
  finally
    LProc.Free;
  end;
end;

procedure TAuthRepository.SaveCredential(AUsersID: Integer; const APasswordHash: string; AHashScheme: Integer);
var
  LProc: TFDStoredProc;
begin
  LProc := NewProc(C_PROC_SAVE_CREDENTIAL);
  try
    TApiStoredProc.Param(LProc, 'UsersID').Value      := AUsersID;
    TApiStoredProc.Param(LProc, 'PasswordHash').Value := APasswordHash;
    TApiStoredProc.Param(LProc, 'HashScheme').Value   := AHashScheme;
    LProc.ExecProc;
  finally
    LProc.Free;
  end;
end;

procedure TAuthRepository.RegisterFailure(AUsersID: Integer; AThreshold: Integer; ALockMinutes: Integer);
var
  LProc: TFDStoredProc;
begin
  LProc := NewProc(C_PROC_REGISTER_FAILURE);
  try
    TApiStoredProc.Param(LProc, 'UsersID').Value     := AUsersID;
    TApiStoredProc.Param(LProc, 'Threshold').Value   := AThreshold;
    TApiStoredProc.Param(LProc, 'LockMinutes').Value := ALockMinutes;
    LProc.ExecProc;
  finally
    LProc.Free;
  end;
end;

procedure TAuthRepository.ResetFailures(AUsersID: Integer);
begin
  ExecuteForUser(C_PROC_RESET_FAILURES, AUsersID);
end;

procedure TAuthRepository.InsertRefreshToken(const AToken: TAuthNewRefreshToken);
var
  LProc: TFDStoredProc;
begin
  LProc := NewProc(C_PROC_ADD_TOKEN);
  try
    TApiStoredProc.Param(LProc, 'UsersID').Value         := AToken.UsersID;
    TApiStoredProc.Param(LProc, 'TokenHash').Value       := AToken.TokenHash;
    TApiStoredProc.Param(LProc, 'FamilyID').Value        := AToken.FamilyID;
    TApiStoredProc.Param(LProc, 'ClientType').Value      := AToken.ClientType;
    TApiStoredProc.Param(LProc, 'DeviceName').Value      := AToken.DeviceName;
    TApiStoredProc.Param(LProc, 'IpAddress').Value       := AToken.IpAddress;
    TApiStoredProc.Param(LProc, 'LifetimeMinutes').Value := AToken.LifetimeMinutes;
    LProc.ExecProc;
  finally
    LProc.Free;
  end;
end;

function TAuthRepository.FindRefreshToken(const ATokenHash: string): TAuthRefreshToken;
var
  LProc: TFDStoredProc;
begin
  Result := Default(TAuthRefreshToken);
  LProc  := NewProc(C_PROC_GET_TOKEN);
  try
    TApiStoredProc.Param(LProc, 'TokenHash').Value := ATokenHash;
    LProc.Open;
    Result.Found := not LProc.Eof;
    if Result.Found then
    begin
      Result.RefreshTokenID := LProc.FieldByName('RefreshTokenID').AsLargeInt;
      Result.UsersID        := LProc.FieldByName('UsersID').AsInteger;
      Result.FamilyID       := LProc.FieldByName('FamilyID').AsString;
      Result.ClientType     := LProc.FieldByName('ClientType').AsInteger;
      Result.DeviceName     := LProc.FieldByName('DeviceName').AsString;
      Result.IsUsed         := LProc.FieldByName('IsUsed').AsInteger = 1;
      Result.IsRevoked      := LProc.FieldByName('IsRevoked').AsInteger = 1;
      Result.IsExpired      := LProc.FieldByName('IsExpired').AsInteger = 1;
    end;
  finally
    LProc.Free;
  end;
end;

function TAuthRepository.MarkRefreshTokenUsed(ARefreshTokenID: Int64): Boolean;
var
  LProc: TFDStoredProc;
begin
  LProc := NewProc(C_PROC_USE_TOKEN);
  try
    TApiStoredProc.Param(LProc, 'RefreshTokenID').Value := ARefreshTokenID;
    LProc.Open;
    Result := not LProc.Eof and (LProc.FieldByName('AffectedRows').AsInteger = 1);
  finally
    LProc.Free;
  end;
end;

procedure TAuthRepository.RevokeFamily(const AFamilyID: string);
var
  LProc: TFDStoredProc;
begin
  LProc := NewProc(C_PROC_REVOKE_FAMILY);
  try
    TApiStoredProc.Param(LProc, 'FamilyID').Value := AFamilyID;
    LProc.ExecProc;
  finally
    LProc.Free;
  end;
end;

procedure TAuthRepository.RevokeAllForUser(AUsersID: Integer);
begin
  ExecuteForUser(C_PROC_REVOKE_USER, AUsersID);
end;

procedure TAuthRepository.LogAttempt(const AAttempt: TAuthAttempt);
var
  LProc: TFDStoredProc;
begin
  LProc := NewProc(C_PROC_LOG_ATTEMPT);
  try
    TApiStoredProc.Param(LProc, 'LoginName').Value := Copy(AAttempt.LoginName, 1, C_MAX_LOGIN_NAME);
    if AAttempt.UsersID > 0 then
      TApiStoredProc.Param(LProc, 'UsersID').Value := AAttempt.UsersID
    else
      TApiStoredProc.Param(LProc, 'UsersID').Clear;
    TApiStoredProc.Param(LProc, 'ClientType').Value := AAttempt.ClientType;
    TApiStoredProc.Param(LProc, 'IpAddress').Value  := AAttempt.IpAddress;
    TApiStoredProc.Param(LProc, 'Outcome').Value    := AAttempt.Outcome;
    LProc.ExecProc;
  finally
    LProc.Free;
  end;
end;

function TAuthRepository.ListLegacyUsers: TArray<TAuthLegacyUser>;
var
  LCount: Integer;
  LProc: TFDStoredProc;
begin
  LProc := NewProc(C_PROC_LEGACY_USERS);
  try
    LProc.Open;
    LCount := 0;
    SetLength(Result, LProc.RecordCount);
    while not LProc.Eof do
    begin
      if LCount >= Length(Result) then
        SetLength(Result, LCount + 16);
      Result[LCount].UsersID        := LProc.FieldByName('UsersID').AsInteger;
      Result[LCount].LegacyPassword := LProc.FieldByName('Password').AsString;
      Inc(LCount);
      LProc.Next;
    end;
    SetLength(Result, LCount);
  finally
    LProc.Free;
  end;
end;

end.
