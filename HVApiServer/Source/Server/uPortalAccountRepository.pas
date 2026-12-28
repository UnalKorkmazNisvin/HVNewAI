unit uPortalAccountRepository;

interface

uses
  FireDAC.Comp.Client,
  uAuthRepository;

type
  /// Otel portalının hesabı ve parola bağlantıları (Sql\137). Hesap e-posta adresidir: aynı adresteki otel
  /// kullanıcıları tek parolayla girer. [auth].[UserCredential] okunmaz ve yazılmaz. Bağlantının sahibi çağırandır.
  TPortalAccountRepository = class
  strict private
    FConnection: TFDConnection;
    function NewProc(const AName: string): TFDStoredProc;
    function FindUser(const AEmail: string; AUsersID: Integer): TAuthUser;
  public
    constructor Create(AConnection: TFDConnection);
    /// HasCredential False: adres kayıtlı ama portal parolası konmamış.
    function FindByEmail(const AEmail: string): TAuthUser;
    function FindById(AUsersID: Integer): TAuthUser;
    procedure RegisterFailure(AUsersID: Integer; AThreshold: Integer; ALockMinutes: Integer);
    procedure ResetFailures(AUsersID: Integer);
    /// Yeni parolayı yazar; adresin bütün oturumlarını ve kullanılmamış bağlantılarını kapatır.
    procedure SavePassword(AUsersID: Integer; const APasswordHash: string);
    /// 'PortalPasswordMail' parametresi 1 mi
    function IsMailOpen: Boolean;
    /// Bağlantıyı yazar. False: adres kayıtlı değil ya da sınır aşıldı; mail gönderilmez.
    function AddLink(const AEmail: string; const ATokenHash: string; const AIpAddress: string;
      ALifetimeMinutes: Integer; out ALinkID: Integer; out AMailTo: string): Boolean;
    procedure FinishLink(ALinkID: Integer; AMailStatus: Integer; const AProviderID: string;
      const AErrorText: string);
    /// Bağlantı geçerliyse adresi, değilse boş
    function FindLink(const ATokenHash: string): string;
    /// Parolayı koyar ve bağlantıyı bitirir. False: bağlantı bu arada kullanılmış ya da süresi dolmuş.
    function UseLink(const ATokenHash: string; const APasswordHash: string): Boolean;
  end;

implementation

uses
  Data.DB,
  FireDAC.Stan.Param,
  uApiStoredProc;

const
  C_SCHEMA         = 'auth';
  C_PROC_LOGIN     = 'GetPortalLogin';
  C_PROC_FAILURE   = 'RegisterPortalFailure';
  C_PROC_RESET     = 'ResetPortalFailures';
  C_PROC_SAVE      = 'SavePortalPassword';
  C_PROC_STATE     = 'GetPortalMailState';
  C_PROC_ADD       = 'AddPortalPasswordLink';
  C_PROC_FINISH    = 'FinishPortalPasswordLink';
  C_PROC_FIND_LINK = 'GetPortalPasswordLink';
  C_PROC_USE_LINK  = 'UsePortalPasswordLink';
  C_MAX_EMAIL      = 240;

constructor TPortalAccountRepository.Create(AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

function TPortalAccountRepository.NewProc(const AName: string): TFDStoredProc;
begin
  Result := TApiStoredProc.New(FConnection, C_SCHEMA, AName);
end;

function TPortalAccountRepository.FindUser(const AEmail: string; AUsersID: Integer): TAuthUser;
var
  LProc: TFDStoredProc;
begin
  LProc := NewProc(C_PROC_LOGIN);
  try
    TApiStoredProc.Param(LProc, 'Email').Value   := Copy(AEmail, 1, C_MAX_EMAIL);
    TApiStoredProc.Param(LProc, 'UsersID').Value := AUsersID;
    LProc.Open;
    Result := TAuthRepository.ReadUser(LProc);
  finally
    LProc.Free;
  end;
end;

function TPortalAccountRepository.FindByEmail(const AEmail: string): TAuthUser;
begin
  Result := FindUser(AEmail, 0);
end;

function TPortalAccountRepository.FindById(AUsersID: Integer): TAuthUser;
begin
  Result := FindUser('', AUsersID);
end;

procedure TPortalAccountRepository.RegisterFailure(AUsersID: Integer; AThreshold: Integer; ALockMinutes: Integer);
var
  LProc: TFDStoredProc;
begin
  LProc := NewProc(C_PROC_FAILURE);
  try
    TApiStoredProc.Param(LProc, 'UsersID').Value     := AUsersID;
    TApiStoredProc.Param(LProc, 'Threshold').Value   := AThreshold;
    TApiStoredProc.Param(LProc, 'LockMinutes').Value := ALockMinutes;
    LProc.ExecProc;
  finally
    LProc.Free;
  end;
end;

procedure TPortalAccountRepository.ResetFailures(AUsersID: Integer);
var
  LProc: TFDStoredProc;
begin
  LProc := NewProc(C_PROC_RESET);
  try
    TApiStoredProc.Param(LProc, 'UsersID').Value := AUsersID;
    LProc.ExecProc;
  finally
    LProc.Free;
  end;
end;

procedure TPortalAccountRepository.SavePassword(AUsersID: Integer; const APasswordHash: string);
var
  LProc: TFDStoredProc;
begin
  LProc := NewProc(C_PROC_SAVE);
  try
    TApiStoredProc.Param(LProc, 'UsersID').Value      := AUsersID;
    TApiStoredProc.Param(LProc, 'PasswordHash').Value := APasswordHash;
    LProc.ExecProc;
  finally
    LProc.Free;
  end;
end;

function TPortalAccountRepository.IsMailOpen: Boolean;
var
  LProc: TFDStoredProc;
begin
  LProc := NewProc(C_PROC_STATE);
  try
    LProc.Open;
    Result := LProc.FieldByName('IsOpen').AsInteger = 1;
  finally
    LProc.Free;
  end;
end;

function TPortalAccountRepository.AddLink(const AEmail: string; const ATokenHash: string; const AIpAddress: string;
  ALifetimeMinutes: Integer; out ALinkID: Integer; out AMailTo: string): Boolean;
var
  LProc: TFDStoredProc;
begin
  ALinkID := 0;
  AMailTo := '';
  LProc   := NewProc(C_PROC_ADD);
  try
    TApiStoredProc.Param(LProc, 'Email').Value           := Copy(AEmail, 1, C_MAX_EMAIL);
    TApiStoredProc.Param(LProc, 'TokenHash').Value       := ATokenHash;
    TApiStoredProc.Param(LProc, 'IpAddress').Value       := AIpAddress;
    TApiStoredProc.Param(LProc, 'LifetimeMinutes').Value := ALifetimeMinutes;
    LProc.Open;
    Result := not LProc.Eof;
    if Result then
    begin
      ALinkID := LProc.FieldByName('LinkID').AsInteger;
      AMailTo := LProc.FieldByName('MailTo').AsString;
    end;
  finally
    LProc.Free;
  end;
end;

procedure TPortalAccountRepository.FinishLink(ALinkID: Integer; AMailStatus: Integer; const AProviderID: string;
  const AErrorText: string);
var
  LProc: TFDStoredProc;
begin
  LProc := NewProc(C_PROC_FINISH);
  try
    TApiStoredProc.Param(LProc, 'LinkID').Value     := ALinkID;
    TApiStoredProc.Param(LProc, 'MailStatus').Value := AMailStatus;
    TApiStoredProc.Param(LProc, 'ProviderID').Value := AProviderID;
    TApiStoredProc.Param(LProc, 'ErrorText').Value  := AErrorText;
    LProc.ExecProc;
  finally
    LProc.Free;
  end;
end;

function TPortalAccountRepository.FindLink(const ATokenHash: string): string;
var
  LProc: TFDStoredProc;
begin
  Result := '';
  LProc  := NewProc(C_PROC_FIND_LINK);
  try
    TApiStoredProc.Param(LProc, 'TokenHash').Value := ATokenHash;
    LProc.Open;
    if not LProc.Eof then
      Result := LProc.FieldByName('EmailKey').AsString;
  finally
    LProc.Free;
  end;
end;

function TPortalAccountRepository.UseLink(const ATokenHash: string; const APasswordHash: string): Boolean;
var
  LProc: TFDStoredProc;
begin
  LProc := NewProc(C_PROC_USE_LINK);
  try
    TApiStoredProc.Param(LProc, 'TokenHash').Value    := ATokenHash;
    TApiStoredProc.Param(LProc, 'PasswordHash').Value := APasswordHash;
    LProc.Open;
    Result := not LProc.Eof and (LProc.FieldByName('AffectedRows').AsInteger = 1);
  finally
    LProc.Free;
  end;
end;

end.
