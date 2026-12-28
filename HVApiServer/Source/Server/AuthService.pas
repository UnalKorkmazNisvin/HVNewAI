unit AuthService;

interface

uses
  XData.Service.Common,
  XData.Security.Attributes;

type
  TLoginRequest = class
  strict private
    FUserName: string;
    FPassword: string;
    FClientType: Integer;
    FDeviceName: string;
    FPortal: Boolean;
  public
    property UserName: string read FUserName write FUserName;
    property Password: string read FPassword write FPassword;
    /// 1 desktop, 2 web, 3 mobil
    property ClientType: Integer read FClientType write FClientType;
    property DeviceName: string read FDeviceName write FDeviceName;
    /// True: otel portalı. UserName e-posta adresidir, parola portalın kendi parolasıdır (Sql\137). Otel kullanıcısı
    /// yalnızca böyle girebilir.
    property Portal: Boolean read FPortal write FPortal;
  end;

  TRefreshRequest = class
  strict private
    FRefreshToken: string;
  public
    property RefreshToken: string read FRefreshToken write FRefreshToken;
  end;

  TChangePasswordRequest = class
  strict private
    FCurrentPassword: string;
    FNewPassword: string;
  public
    property CurrentPassword: string read FCurrentPassword write FCurrentPassword;
    property NewPassword: string read FNewPassword write FNewPassword;
  end;

  TPortalLinkRequest = class
  strict private
    FEmail: string;
    FLanguage: string;
  public
    property Email: string read FEmail write FEmail;
    /// Mailin dili: TR ya da EN
    property Language: string read FLanguage write FLanguage;
  end;

  TPortalPasswordRequest = class
  strict private
    FToken: string;
    FNewPassword: string;
  public
    /// Maildeki bağlantının sonundaki tek kullanımlık anahtar
    property Token: string read FToken write FToken;
    property NewPassword: string read FNewPassword write FNewPassword;
  end;

  TLoginResponse = class
  strict private
    FAccessToken: string;
    FRefreshToken: string;
    FTokenType: string;
    FExpiresIn: Integer;
    FUsersID: Integer;
    FLoginName: string;
    FFullName: string;
    FUserType: Integer;
    FLevelID: Integer;
    FLanguageCode: string;
    FMustChangePassword: Boolean;
  public
    property AccessToken: string read FAccessToken write FAccessToken;
    property RefreshToken: string read FRefreshToken write FRefreshToken;
    property TokenType: string read FTokenType write FTokenType;
    /// Access token ömrü (saniye)
    property ExpiresIn: Integer read FExpiresIn write FExpiresIn;
    property UsersID: Integer read FUsersID write FUsersID;
    property LoginName: string read FLoginName write FLoginName;
    property FullName: string read FFullName write FFullName;
    property UserType: Integer read FUserType write FUserType;
    property LevelID: Integer read FLevelID write FLevelID;
    property LanguageCode: string read FLanguageCode write FLanguageCode;
    property MustChangePassword: Boolean read FMustChangePassword write FMustChangePassword;
  end;

  TUserInfo = class
  strict private
    FUsersID: Integer;
    FLoginName: string;
    FFullName: string;
    FUserType: Integer;
    FLevelID: Integer;
    FLanguageCode: string;
  public
    property UsersID: Integer read FUsersID write FUsersID;
    property LoginName: string read FLoginName write FLoginName;
    property FullName: string read FFullName write FFullName;
    property UserType: Integer read FUserType write FUserType;
    property LevelID: Integer read FLevelID write FLevelID;
    property LanguageCode: string read FLanguageCode write FLanguageCode;
  end;

  /// Login, Refresh, PortalLink ve PortalPassword anonimdir; diğerleri geçerli access token ister.
  [ServiceContract]
  [Route('auth')]
  IAuthService = interface(IInvokable)
    ['{6F0C2B6E-2E0B-4E0C-9B55-7B1D1A5E7C31}']
    [HttpPost, Route('login')]
    function Login([FromBody] ARequest: TLoginRequest): TLoginResponse;
    [HttpPost, Route('refresh')]
    function Refresh([FromBody] ARequest: TRefreshRequest): TLoginResponse;
    [HttpPost, Route('logout')]
    procedure Logout([FromBody] ARequest: TRefreshRequest);
    [Authorize]
    [HttpPost, Route('logout-all')]
    procedure LogoutAll;
    [Authorize]
    [HttpPost, Route('change-password')]
    procedure ChangePassword([FromBody] ARequest: TChangePasswordRequest);
    /// Portalın "ilk giriş" ve "parolamı unuttum" isteği: adrese tek kullanımlık bağlantı gönderir. Cevap adresin
    /// kayıtlı olup olmadığını belli etmez. 422: mail kapalı.
    [HttpPost, Route('portal-link')]
    procedure PortalLink([FromBody] ARequest: TPortalLinkRequest);
    /// Bağlantıyla portal parolasını koyar; adresin açık oturumları kapanır. 410: bağlantı kullanılmış ya da eskimiş.
    [HttpPost, Route('portal-password')]
    procedure PortalPassword([FromBody] ARequest: TPortalPasswordRequest);
    [Authorize]
    [HttpGet, Route('me')]
    function Me: TUserInfo;
  end;

implementation

initialization
  RegisterServiceType(TypeInfo(IAuthService));

end.
