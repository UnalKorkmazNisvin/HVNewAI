unit uApiSettings;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON;

type
  EApiSettings = class(Exception);

  /// Servis ayarları. Dosya: %ProgramData%\HappyVerse\ApiServer\settings.json
  /// DbPassword, JwtSecret, Pepper ve servis anahtarları dosyada DPAPI ile şifreli tutulur.
  TApiSettings = class
  strict private
    FBaseUrl: string;
    FCorsEnabled: Boolean;
    FCorsOrigins: string;
    FSwaggerEnabled: Boolean;
    FLogLevel: string;
    FDbServer: string;
    FDbName: string;
    FDbOsAuth: Boolean;
    FDbTrustServerCertificate: Boolean;
    FDbUser: string;
    FDbPassword: string;
    FDbPoolMax: Integer;
    FJwtSecret: string;
    FPepper: string;
    FAccessTokenMinutes: Integer;
    FRefreshDesktopDays: Integer;
    FRefreshWebHours: Integer;
    FRefreshMobileDays: Integer;
    FLockThreshold: Integer;
    FLockMinutes: Integer;
    FPbkdf2Iterations: Integer;
    FMinPasswordLength: Integer;
    FLegacyMd5Format: string;
    FTranslateEndpoint: string;
    FTranslateRegion: string;
    FTranslateKey: string;
    FTrustedProxies: string;
    FTranslateTimeoutSeconds: Integer;
    FRealtimeEnabled: Boolean;
    FRealtimeMaxConnections: Integer;
    FAiApiKey: string;
    FAiModel: string;
    FAiFactsheetModel: string;
    FAiEffort: string;
    FAiTimeoutSeconds: Integer;
    FAiMaxToolRounds: Integer;
    FAiRequestsPerMinute: Integer;
    FAiKnowledgeFolder: string;
    FAiServerFallback: Boolean;
    FMailApiKey: string;
    FCompanyName: string;
    FMailSender: string;
    FMailTemplateCancelled: string;
    FMailTemplateNew: string;
    FMailTestAddress: string;
    FMailToHotels: Boolean;
    FPortalProxies: string;
    FPortalUrl: string;
    FRequireDesktopPasswordChange: Boolean;
    FRequestLog: Boolean;
    FSlowRequestMs: Integer;
    FLogRetentionDays: Integer;
    FRateLimitPerMinute: Integer;
    FAuthRateLimitPerMinute: Integer;
    FSaleMemoryEnabled: Boolean;
    function IsLocalTestPortal: Boolean;
    procedure ReadFrom(AJson: TJSONObject);
    function ToJson: TJSONObject;
  public
    constructor Create;
    class function Load(const AFileName: string): TApiSettings; static;
    procedure Save(const AFileName: string);
    /// Servisin başlayabilmesi için zorunlu alanları denetler; eksikse EApiSettings fırlatır.
    procedure Validate;
    /// Çeviri ayarlarını denetler; anahtar girilmemişse (çeviri kapalı) denetim yapılmaz.
    procedure ValidateTranslation;
    /// Yapay zekâ ayarlarını denetler; anahtar girilmemişse (asistan kapalı) denetim yapılmaz.
    procedure ValidateAi;
    /// Otel maili ayarlarını denetler; anahtar girilmemişse (mail çıkmaz) denetim yapılmaz.
    procedure ValidateMail;
    /// Otel portalı ayarlarını denetler; boşsa denetim yapılmaz.
    procedure ValidatePortal;
    /// Anlık bildirim TLS ayarlarını denetler: sertifika ve anahtar birlikte verilmeli, dosyalar bulunmalı.
    procedure ValidateRealtime;
    procedure ValidateLogging;
    procedure GenerateJwtSecret;
    function JwtSecretBytes: TBytes;
    function PepperBytes: TBytes;
    /// İstemci türüne göre refresh token ömrü (dakika). 1 desktop, 2 web, 3 mobil.
    function RefreshLifetimeMinutes(AClientType: Integer): Integer;
    /// Otel maillerinin göndereni: MailSender yalnızca adresse başına firma adı eklenir ("Firma" <adres>).
    function MailFrom: string;
    /// Mailin gideceği yer seçilmiş mi: deneme adresi ya da MailToHotels. Seçilmemişse hiçbir mail çıkmaz.
    function HasMailTarget: Boolean;
    /// Teyit maili çıkabilir mi: anahtar, gönderen, iki şablon ve gideceği yer tanımlı.
    function HasBookingMail: Boolean;

    property BaseUrl: string read FBaseUrl write FBaseUrl;
    property CorsEnabled: Boolean read FCorsEnabled write FCorsEnabled;
    /// CORS beyaz listesi: izin verilen kaynaklar, virgül ya da noktalı virgülle ayrılır
    /// (ör. "https://web.happyverse.com,https://localhost:5173"). Boşsa hiçbir kaynağa izin verilmez; "*" tümüne
    /// izin verir (yalnızca geliştirme). WebSocket bilet bağlantısında da Origin bu listeyle denetlenir.
    /// settings.json: "corsOrigins".
    property CorsOrigins: string read FCorsOrigins write FCorsOrigins;
    property SwaggerEnabled: Boolean read FSwaggerEnabled write FSwaggerEnabled;
    property LogLevel: string read FLogLevel write FLogLevel;
    property DbServer: string read FDbServer write FDbServer;
    property DbName: string read FDbName write FDbName;
    property DbOsAuth: Boolean read FDbOsAuth write FDbOsAuth;
    /// True ise sunucu sertifikası doğrulanmaz (kendinden imzalı sertifika). Bağlantı yine şifrelidir.
    property DbTrustServerCertificate: Boolean read FDbTrustServerCertificate write FDbTrustServerCertificate;
    property DbUser: string read FDbUser write FDbUser;
    property DbPassword: string read FDbPassword write FDbPassword;
    property DbPoolMax: Integer read FDbPoolMax write FDbPoolMax;
    property JwtSecret: string read FJwtSecret write FJwtSecret;
    property Pepper: string read FPepper write FPepper;
    property AccessTokenMinutes: Integer read FAccessTokenMinutes write FAccessTokenMinutes;
    property RefreshDesktopDays: Integer read FRefreshDesktopDays write FRefreshDesktopDays;
    property RefreshWebHours: Integer read FRefreshWebHours write FRefreshWebHours;
    property RefreshMobileDays: Integer read FRefreshMobileDays write FRefreshMobileDays;
    property LockThreshold: Integer read FLockThreshold write FLockThreshold;
    property LockMinutes: Integer read FLockMinutes write FLockMinutes;
    property Pbkdf2Iterations: Integer read FPbkdf2Iterations write FPbkdf2Iterations;
    property MinPasswordLength: Integer read FMinPasswordLength write FMinPasswordLength;
    property LegacyMd5Format: string read FLegacyMd5Format write FLegacyMd5Format;
    /// Azure Translator uç adresi (https). Anahtar boşsa çeviri kapalıdır (translate ucu 501 döner).
    property TranslateEndpoint: string read FTranslateEndpoint write FTranslateEndpoint;
    /// Azure kaynağının bölgesi (ör. westeurope). Global kaynakta boş bırakılır.
    property TranslateRegion: string read FTranslateRegion write FTranslateRegion;
    /// Azure Translator anahtarı; dosyada DPAPI ile şifreli tutulur, loga yazılmaz.
    property TranslateKey: string read FTranslateKey write FTranslateKey;
    property TranslateTimeoutSeconds: Integer read FTranslateTimeoutSeconds write FTranslateTimeoutSeconds;
    /// Anlık bildirimler (WebSocket, İ3): REST ile aynı http.sys adresinde, <BaseUrl>realtime/ws yolunda. TLS REST'in
    /// sertifikasından gelir (https -> wss). settings.json: "realtimeEnabled".
    property RealtimeEnabled: Boolean read FRealtimeEnabled write FRealtimeEnabled;
    /// Aynı anda açık WebSocket bağlantısı sınırı. Her bağlantı bir sunucu thread'ini tutar; sınır dolunca yeni
    /// bağlantı 503 alır (REST etkilenmez). settings.json: "realtimeMaxConnections".
    property RealtimeMaxConnections: Integer read FRealtimeMaxConnections write FRealtimeMaxConnections;
    /// Claude API anahtarı; dosyada DPAPI ile şifreli tutulur, loga ve istemciye gitmez. Boşsa asistan kapalıdır
    /// (ai/ask ucu 501 döner). settings.json: "aiApiKey".
    property AiApiKey: string read FAiApiKey write FAiApiKey;
    /// Model adı (ör. claude-opus-5-5). settings.json: "aiModel".
    property AiModel: string read FAiModel write FAiModel;
    /// FactSheet belgelerini okuyan model; uzun çıktı ücreti belirlediği için asistanınkinden ayrıdır.
    /// settings.json: "aiFactsheetModel".
    property AiFactsheetModel: string read FAiFactsheetModel write FAiFactsheetModel;
    /// Düşünme derinliği: low, medium, high, xhigh, max. settings.json: "aiEffort".
    property AiEffort: string read FAiEffort write FAiEffort;
    /// Tek model çağrısının zaman aşımı. settings.json: "aiTimeoutSeconds".
    property AiTimeoutSeconds: Integer read FAiTimeoutSeconds write FAiTimeoutSeconds;
    /// Bir soruda en çok kaç araç turu yapılır. settings.json: "aiMaxToolRounds".
    property AiMaxToolRounds: Integer read FAiMaxToolRounds write FAiMaxToolRounds;
    /// Kullanıcı başına dakikalık soru sınırı. settings.json: "aiRequestsPerMinute".
    property AiRequestsPerMinute: Integer read FAiRequestsPerMinute write FAiRequestsPerMinute;
    /// Bilgi tabanı klasörü (.md / .txt); boşsa %ProgramData%\HappyVerse\ApiServer\ai\knowledge\.
    /// settings.json: "aiKnowledgeFolder".
    property AiKnowledgeFolder: string read FAiKnowledgeFolder write FAiKnowledgeFolder;
    /// True: model isteği reddederse Anthropic sunucusu önerilen yedek modelle yineler (fallbacks: "default").
    /// settings.json: "aiServerFallback".
    property AiServerFallback: Boolean read FAiServerFallback write FAiServerFallback;
    /// SMTP2GO anahtarı (otele giden rezervasyon mailleri, uBookingMailer); dosyada DPAPI ile şifreli tutulur, loga ve
    /// istemciye gitmez. Boşsa hiçbir mail çıkmaz. settings.json: "mailApiKey".
    property MailApiKey: string read FMailApiKey write FMailApiKey;
    /// Otel maillerinin gönderen adresi; SMTP2GO'da doğrulanmış olmalıdır. Varsayılanı yoktur: her müşteri kendi
    /// adresinden gönderir. settings.json: "mailSender".
    property MailSender: string read FMailSender write FMailSender;
    /// SMTP2GO'daki teyit maili şablonlarının numaraları. Şablonlar müşterinin SMTP2GO hesabındadır; biri boşsa teyit
    /// maili çıkmaz. settings.json: "mailTemplateNew", "mailTemplateCancelled".
    property MailTemplateNew: string read FMailTemplateNew write FMailTemplateNew;
    property MailTemplateCancelled: string read FMailTemplateCancelled write FMailTemplateCancelled;
    /// Deneme adresi: doluysa bütün mailler (teyit ve portal parolası) otelin adresine değil yalnızca buraya gider.
    /// settings.json: "mailTestAddress".
    property MailTestAddress: string read FMailTestAddress write FMailTestAddress;
    /// True: mailler otellerin gerçek adreslerine gider; deneme adresiyle birlikte açılamaz. Varsayılan False.
    /// settings.json: "mailToHotels".
    property MailToHotels: Boolean read FMailToHotels write FMailToHotels;
    /// Kurulumun sahibi olan firma; otellere giden maillerde görünür. Boşsa ad yazılmaz. settings.json: "companyName".
    property CompanyName: string read FCompanyName write FCompanyName;
    /// Portalı internete açan vekil sunucuların IP adresleri (virgül ya da noktalı virgülle). Buradan gelen istek
    /// dışarıdan sayılır: yalnızca auth/... ve hotel/... yolları ve yalnızca otel girişi geçer; X-Forwarded-For'a
    /// yalnızca burada güvenilir. Personelin kullandığı bir vekil buraya yazılmaz. settings.json: "portalProxies".
    property PortalProxies: string read FPortalProxies write FPortalProxies;
    /// Personelin kullandığı vekil sunucuların IP adresleri (HVWeb'in API'yi ileten IIS sitesi). X-Forwarded-For'a
    /// buradan gelince de güvenilir ama istek dışarıdan sayılmaz; yazılmazsa HVWeb'deki herkes tek IP görünür ve giriş
    /// sınırlarını birlikte tüketir. PortalProxies ile ortak adres olamaz. settings.json: "trustedProxies".
    property TrustedProxies: string read FTrustedProxies write FTrustedProxies;
    /// Portalın dışarıdan adresi (https); parola bağlantısı maili buna göre yazılır. Boşsa mail çıkmaz. Deneme adresi
    /// doluyken bu bilgisayarın adresi de (http://localhost:...) olabilir.
    /// settings.json: "portalUrl".
    property PortalUrl: string read FPortalUrl write FPortalUrl;
    /// True: parolasını değiştirmesi gereken kullanıcının masaüstü token'ı da yalnızca parola değiştirme ve çıkış
    /// yollarında geçer. Girişte parola değiştirme penceresi olmayan eski HVDesktop'lar kalmayınca açılır; önce
    /// açılırsa o kullanıcı eski sürümde hiçbir ekranı açamaz. settings.json: "requireDesktopPasswordChange".
    property RequireDesktopPasswordChange: Boolean read FRequireDesktopPasswordChange
      write FRequireDesktopPasswordChange;
    /// True: her istek için bir log satırı (yöntem, yol, durum, süre, kullanıcı, IP, istek kimliği; uApiRequestLog).
    /// settings.json: "requestLog".
    property RequestLog: Boolean read FRequestLog write FRequestLog;
    /// Bu süreyi (ms) aşan istek WARN olarak yazılır ("Slow request"); 0 = eşik yok. settings.json: "slowRequestMs".
    property SlowRequestMs: Integer read FSlowRequestMs write FSlowRequestMs;
    /// Log dosyalarının saklama süresi (gün); daha eskiler günde bir silinir, 0 = silinmez.
    /// settings.json: "logRetentionDays".
    property LogRetentionDays: Integer read FLogRetentionDays write FLogRetentionDays;
    /// Dakikalık istek sınırı: token taşıyan istekte kullanıcı, anonim istekte IP başına (uApiRateLimit, Ö7);
    /// 0 = kapalı. settings.json: "rateLimitPerMinute".
    property RateLimitPerMinute: Integer read FRateLimitPerMinute write FRateLimitPerMinute;
    /// auth/login, auth/refresh, auth/change-password için IP başına dakikalık sınır; 0 = kapalı.
    /// settings.json: "authRateLimitPerMinute".
    property AuthRateLimitPerMinute: Integer read FAuthRateLimitPerMinute write FAuthRateLimitPerMinute;
    /// Satış sorgusunun belleği (sales/search) açık mı (varsayılan False). Script 113 çalışmış olmalıdır.
    /// settings.json: "saleMemoryEnabled".
    property SaleMemoryEnabled: Boolean read FSaleMemoryEnabled write FSaleMemoryEnabled;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  uApiClientAddress,
  uApiCrypto,
  uApiDpapi;

const
  C_TRANSLATE_ENDPOINT        = 'https://api.cognitive.microsofttranslator.com';
  C_TRANSLATE_TIMEOUT_SECONDS = 15;
  C_TRANSLATE_TIMEOUT_MAX     = 120;
  C_REALTIME_MAX_CONNECTIONS  = 200;
  // http.sys sunucusu Windows iş parçacığı havuzunu kullanır (işlem başına en çok ~512 thread); REST'e yer kalsın.
  C_REALTIME_MAX_CONNECTIONS_LIMIT = 400;
  C_AI_MODEL                  = 'claude-opus-5-5';
  C_AI_FACTSHEET_MODEL        = 'claude-haiku-5-5';
  C_AI_EFFORT                 = 'low';
  C_AI_TIMEOUT_SECONDS        = 90;
  C_AI_TIMEOUT_MIN            = 10;
  C_AI_TIMEOUT_MAX            = 600;
  C_AI_MAX_TOOL_ROUNDS        = 6;
  C_AI_TOOL_ROUNDS_MAX        = 12;
  C_AI_REQUESTS_PER_MINUTE    = 10;
  C_AI_REQUESTS_PER_MINUTE_MAX = 120;
  C_SLOW_REQUEST_MS           = 1000;
  C_LOG_RETENTION_DAYS        = 30;
  C_LOG_RETENTION_DAYS_MAX    = 3650;
  C_RATE_LIMIT_PER_MINUTE     = 600;
  C_AUTH_RATE_LIMIT_PER_MINUTE = 30;
  C_RATE_LIMIT_MAX            = 100000;
  C_HTTPS_PREFIX              = 'https://';
  C_LOCALHOST_PREFIX          = 'http://localhost';
  C_CLIENT_WEB    = 2;
  C_CLIENT_MOBILE = 3;

constructor TApiSettings.Create;
begin
  inherited Create;
  FBaseUrl            := 'http://+:2301/hv/api/';
  FLogLevel           := 'INFO';
  FDbName             := 'HAPPYCORES';
  FDbPoolMax          := 100;
  FAccessTokenMinutes := 15;
  FRefreshDesktopDays := 30;
  FRefreshWebHours    := 12;
  FRefreshMobileDays  := 60;
  FLockThreshold      := 10;
  FLockMinutes        := 15;
  FPbkdf2Iterations   := 600000;
  FMinPasswordLength  := 10;
  FLegacyMd5Format    := 'utf8-lower';
  FTranslateEndpoint       := C_TRANSLATE_ENDPOINT;
  FTranslateTimeoutSeconds := C_TRANSLATE_TIMEOUT_SECONDS;
  FRealtimeEnabled         := True;
  FRealtimeMaxConnections  := C_REALTIME_MAX_CONNECTIONS;
  FAiModel                 := C_AI_MODEL;
  FAiFactsheetModel        := C_AI_FACTSHEET_MODEL;
  FAiEffort                := C_AI_EFFORT;
  FAiTimeoutSeconds        := C_AI_TIMEOUT_SECONDS;
  FAiMaxToolRounds         := C_AI_MAX_TOOL_ROUNDS;
  FAiRequestsPerMinute     := C_AI_REQUESTS_PER_MINUTE;
  FAiServerFallback        := True;
  FRequireDesktopPasswordChange := False;
  FRequestLog              := True;
  FSlowRequestMs           := C_SLOW_REQUEST_MS;
  FLogRetentionDays        := C_LOG_RETENTION_DAYS;
  FRateLimitPerMinute      := C_RATE_LIMIT_PER_MINUTE;
  FAuthRateLimitPerMinute  := C_AUTH_RATE_LIMIT_PER_MINUTE;
  FSaleMemoryEnabled       := False;
end;

procedure TApiSettings.ReadFrom(AJson: TJSONObject);
begin
  FBaseUrl            := AJson.GetValue<string>('baseUrl', FBaseUrl);
  FCorsEnabled        := AJson.GetValue<Boolean>('corsEnabled', FCorsEnabled);
  FCorsOrigins        := AJson.GetValue<string>('corsOrigins', FCorsOrigins);
  FSwaggerEnabled     := AJson.GetValue<Boolean>('swaggerEnabled', FSwaggerEnabled);
  FLogLevel           := AJson.GetValue<string>('logLevel', FLogLevel);
  FDbServer           := AJson.GetValue<string>('dbServer', FDbServer);
  FDbName             := AJson.GetValue<string>('dbName', FDbName);
  FDbOsAuth           := AJson.GetValue<Boolean>('dbOsAuth', FDbOsAuth);
  FDbTrustServerCertificate := AJson.GetValue<Boolean>('dbTrustServerCertificate', FDbTrustServerCertificate);
  FDbUser             := AJson.GetValue<string>('dbUser', FDbUser);
  FDbPassword         := TApiDpapi.Unprotect(AJson.GetValue<string>('dbPassword', ''));
  FDbPoolMax          := AJson.GetValue<Integer>('dbPoolMax', FDbPoolMax);
  FJwtSecret          := TApiDpapi.Unprotect(AJson.GetValue<string>('jwtSecret', ''));
  FPepper             := TApiDpapi.Unprotect(AJson.GetValue<string>('pepper', ''));
  FAccessTokenMinutes := AJson.GetValue<Integer>('accessTokenMinutes', FAccessTokenMinutes);
  FRefreshDesktopDays := AJson.GetValue<Integer>('refreshDesktopDays', FRefreshDesktopDays);
  FRefreshWebHours    := AJson.GetValue<Integer>('refreshWebHours', FRefreshWebHours);
  FRefreshMobileDays  := AJson.GetValue<Integer>('refreshMobileDays', FRefreshMobileDays);
  FLockThreshold      := AJson.GetValue<Integer>('lockThreshold', FLockThreshold);
  FLockMinutes        := AJson.GetValue<Integer>('lockMinutes', FLockMinutes);
  FPbkdf2Iterations   := AJson.GetValue<Integer>('pbkdf2Iterations', FPbkdf2Iterations);
  FMinPasswordLength  := AJson.GetValue<Integer>('minPasswordLength', FMinPasswordLength);
  FLegacyMd5Format    := AJson.GetValue<string>('legacyMd5Format', FLegacyMd5Format);
  FTranslateEndpoint  := AJson.GetValue<string>('translateEndpoint', FTranslateEndpoint);
  FTranslateRegion    := AJson.GetValue<string>('translateRegion', FTranslateRegion);
  FTranslateKey       := TApiDpapi.Unprotect(AJson.GetValue<string>('translateKey', ''));
  FTranslateTimeoutSeconds := AJson.GetValue<Integer>('translateTimeoutSeconds', FTranslateTimeoutSeconds);
  FRealtimeEnabled         := AJson.GetValue<Boolean>('realtimeEnabled', FRealtimeEnabled);
  FRealtimeMaxConnections  := AJson.GetValue<Integer>('realtimeMaxConnections', FRealtimeMaxConnections);
  FAiApiKey                := TApiDpapi.Unprotect(AJson.GetValue<string>('aiApiKey', ''));
  FAiModel                 := AJson.GetValue<string>('aiModel', FAiModel);
  FAiFactsheetModel        := AJson.GetValue<string>('aiFactsheetModel', FAiFactsheetModel);
  FAiEffort                := AJson.GetValue<string>('aiEffort', FAiEffort);
  FAiTimeoutSeconds        := AJson.GetValue<Integer>('aiTimeoutSeconds', FAiTimeoutSeconds);
  FAiMaxToolRounds         := AJson.GetValue<Integer>('aiMaxToolRounds', FAiMaxToolRounds);
  FAiRequestsPerMinute     := AJson.GetValue<Integer>('aiRequestsPerMinute', FAiRequestsPerMinute);
  FAiKnowledgeFolder       := AJson.GetValue<string>('aiKnowledgeFolder', FAiKnowledgeFolder);
  FAiServerFallback        := AJson.GetValue<Boolean>('aiServerFallback', FAiServerFallback);
  FMailApiKey              := TApiDpapi.Unprotect(AJson.GetValue<string>('mailApiKey', ''));
  FMailSender              := AJson.GetValue<string>('mailSender', FMailSender);
  FMailTemplateNew         := AJson.GetValue<string>('mailTemplateNew', FMailTemplateNew);
  FMailTemplateCancelled   := AJson.GetValue<string>('mailTemplateCancelled', FMailTemplateCancelled);
  FMailTestAddress         := AJson.GetValue<string>('mailTestAddress', FMailTestAddress);
  FMailToHotels            := AJson.GetValue<Boolean>('mailToHotels', FMailToHotels);
  FCompanyName             := AJson.GetValue<string>('companyName', FCompanyName);
  FPortalProxies           := AJson.GetValue<string>('portalProxies', FPortalProxies);
  FPortalUrl               := AJson.GetValue<string>('portalUrl', FPortalUrl);
  FTrustedProxies          := AJson.GetValue<string>('trustedProxies', FTrustedProxies);
  FRequireDesktopPasswordChange := AJson.GetValue<Boolean>('requireDesktopPasswordChange',
    FRequireDesktopPasswordChange);
  FRequestLog              := AJson.GetValue<Boolean>('requestLog', FRequestLog);
  FSlowRequestMs           := AJson.GetValue<Integer>('slowRequestMs', FSlowRequestMs);
  FLogRetentionDays        := AJson.GetValue<Integer>('logRetentionDays', FLogRetentionDays);
  FRateLimitPerMinute      := AJson.GetValue<Integer>('rateLimitPerMinute', FRateLimitPerMinute);
  FAuthRateLimitPerMinute  := AJson.GetValue<Integer>('authRateLimitPerMinute', FAuthRateLimitPerMinute);
  FSaleMemoryEnabled       := AJson.GetValue<Boolean>('saleMemoryEnabled', FSaleMemoryEnabled);
end;

function TApiSettings.ToJson: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('baseUrl', FBaseUrl);
  Result.AddPair('corsEnabled', TJSONBool.Create(FCorsEnabled));
  Result.AddPair('corsOrigins', FCorsOrigins);
  Result.AddPair('swaggerEnabled', TJSONBool.Create(FSwaggerEnabled));
  Result.AddPair('logLevel', FLogLevel);
  Result.AddPair('dbServer', FDbServer);
  Result.AddPair('dbName', FDbName);
  Result.AddPair('dbOsAuth', TJSONBool.Create(FDbOsAuth));
  Result.AddPair('dbTrustServerCertificate', TJSONBool.Create(FDbTrustServerCertificate));
  Result.AddPair('dbUser', FDbUser);
  Result.AddPair('dbPassword', TApiDpapi.Protect(FDbPassword));
  Result.AddPair('dbPoolMax', TJSONNumber.Create(FDbPoolMax));
  Result.AddPair('jwtSecret', TApiDpapi.Protect(FJwtSecret));
  Result.AddPair('pepper', TApiDpapi.Protect(FPepper));
  Result.AddPair('accessTokenMinutes', TJSONNumber.Create(FAccessTokenMinutes));
  Result.AddPair('refreshDesktopDays', TJSONNumber.Create(FRefreshDesktopDays));
  Result.AddPair('refreshWebHours', TJSONNumber.Create(FRefreshWebHours));
  Result.AddPair('refreshMobileDays', TJSONNumber.Create(FRefreshMobileDays));
  Result.AddPair('lockThreshold', TJSONNumber.Create(FLockThreshold));
  Result.AddPair('lockMinutes', TJSONNumber.Create(FLockMinutes));
  Result.AddPair('pbkdf2Iterations', TJSONNumber.Create(FPbkdf2Iterations));
  Result.AddPair('minPasswordLength', TJSONNumber.Create(FMinPasswordLength));
  Result.AddPair('legacyMd5Format', FLegacyMd5Format);
  Result.AddPair('translateEndpoint', FTranslateEndpoint);
  Result.AddPair('translateRegion', FTranslateRegion);
  Result.AddPair('translateKey', TApiDpapi.Protect(FTranslateKey));
  Result.AddPair('translateTimeoutSeconds', TJSONNumber.Create(FTranslateTimeoutSeconds));
  Result.AddPair('realtimeEnabled', TJSONBool.Create(FRealtimeEnabled));
  Result.AddPair('realtimeMaxConnections', TJSONNumber.Create(FRealtimeMaxConnections));
  Result.AddPair('aiApiKey', TApiDpapi.Protect(FAiApiKey));
  Result.AddPair('aiModel', FAiModel);
  Result.AddPair('aiFactsheetModel', FAiFactsheetModel);
  Result.AddPair('aiEffort', FAiEffort);
  Result.AddPair('aiTimeoutSeconds', TJSONNumber.Create(FAiTimeoutSeconds));
  Result.AddPair('aiMaxToolRounds', TJSONNumber.Create(FAiMaxToolRounds));
  Result.AddPair('aiRequestsPerMinute', TJSONNumber.Create(FAiRequestsPerMinute));
  Result.AddPair('aiKnowledgeFolder', FAiKnowledgeFolder);
  Result.AddPair('aiServerFallback', TJSONBool.Create(FAiServerFallback));
  Result.AddPair('mailApiKey', TApiDpapi.Protect(FMailApiKey));
  Result.AddPair('mailSender', FMailSender);
  Result.AddPair('mailTemplateNew', FMailTemplateNew);
  Result.AddPair('mailTemplateCancelled', FMailTemplateCancelled);
  Result.AddPair('mailTestAddress', FMailTestAddress);
  Result.AddPair('mailToHotels', TJSONBool.Create(FMailToHotels));
  Result.AddPair('companyName', FCompanyName);
  Result.AddPair('portalProxies', FPortalProxies);
  Result.AddPair('portalUrl', FPortalUrl);
  Result.AddPair('trustedProxies', FTrustedProxies);
  Result.AddPair('requireDesktopPasswordChange', TJSONBool.Create(FRequireDesktopPasswordChange));
  Result.AddPair('requestLog', TJSONBool.Create(FRequestLog));
  Result.AddPair('slowRequestMs', TJSONNumber.Create(FSlowRequestMs));
  Result.AddPair('logRetentionDays', TJSONNumber.Create(FLogRetentionDays));
  Result.AddPair('rateLimitPerMinute', TJSONNumber.Create(FRateLimitPerMinute));
  Result.AddPair('authRateLimitPerMinute', TJSONNumber.Create(FAuthRateLimitPerMinute));
  Result.AddPair('saleMemoryEnabled', TJSONBool.Create(FSaleMemoryEnabled));
end;

class function TApiSettings.Load(const AFileName: string): TApiSettings;
var
  LJson: TJSONValue;
begin
  if not FileExists(AFileName) then
    raise EApiSettings.CreateFmt('Settings file not found: %s', [AFileName]);
  LJson := TJSONObject.ParseJSONValue(TFile.ReadAllText(AFileName, TEncoding.UTF8));
  try
    if not (LJson is TJSONObject) then
      raise EApiSettings.CreateFmt('Settings file is not a valid JSON object: %s', [AFileName]);
    Result := TApiSettings.Create;
    try
      Result.ReadFrom(TJSONObject(LJson));
    except
      Result.Free;
      raise;
    end;
  finally
    LJson.Free;
  end;
end;

procedure TApiSettings.Save(const AFileName: string);
var
  LJson: TJSONObject;
  LTempFile: string;
begin
  ForceDirectories(ExtractFilePath(AFileName));
  LTempFile := AFileName + '.tmp';
  LJson     := ToJson;
  try
    TFile.WriteAllText(LTempFile, LJson.Format(2), TEncoding.UTF8);
  finally
    LJson.Free;
  end;
  // Yarım yazılmış dosya servisi açılışta düşürmesin diye geçici dosya üzerinden değiştirilir.
  if not MoveFileEx(PChar(LTempFile), PChar(AFileName), MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
    RaiseLastOSError;
end;

procedure TApiSettings.Validate;
begin
  if Trim(FBaseUrl) = '' then
    raise EApiSettings.Create('Base URL is empty');
  if (Trim(FDbServer) = '') or (Trim(FDbName) = '') then
    raise EApiSettings.Create('Database server or database name is empty');
  if not FDbOsAuth and (Trim(FDbUser) = '') then
    raise EApiSettings.Create('Database user is empty');
  if Length(JwtSecretBytes) < 32 then
    raise EApiSettings.Create('JWT key is not set; generate it in the manager application');
  if (FAccessTokenMinutes < 1) or (FPbkdf2Iterations < 100000) or (FLockThreshold < 1) then
    raise EApiSettings.Create('Authentication settings are invalid');
  ValidateTranslation;
  ValidateAi;
  ValidateMail;
  ValidatePortal;
  ValidateRealtime;
  ValidateLogging;
end;

procedure TApiSettings.ValidateLogging;
begin
  if FSlowRequestMs < 0 then
    raise EApiSettings.Create('slowRequestMs cannot be negative');
  if (FLogRetentionDays < 0) or (FLogRetentionDays > C_LOG_RETENTION_DAYS_MAX) then
    raise EApiSettings.CreateFmt('logRetentionDays must be between 0 and %d', [C_LOG_RETENTION_DAYS_MAX]);
  if (FRateLimitPerMinute < 0) or (FRateLimitPerMinute > C_RATE_LIMIT_MAX) then
    raise EApiSettings.CreateFmt('rateLimitPerMinute must be between 0 and %d', [C_RATE_LIMIT_MAX]);
  if (FAuthRateLimitPerMinute < 0) or (FAuthRateLimitPerMinute > C_RATE_LIMIT_MAX) then
    raise EApiSettings.CreateFmt('authRateLimitPerMinute must be between 0 and %d', [C_RATE_LIMIT_MAX]);
end;

procedure TApiSettings.ValidateRealtime;
begin
  if (FRealtimeMaxConnections < 1) or (FRealtimeMaxConnections > C_REALTIME_MAX_CONNECTIONS_LIMIT) then
    raise EApiSettings.CreateFmt('realtimeMaxConnections must be between 1 and %d', [C_REALTIME_MAX_CONNECTIONS_LIMIT]);
end;

procedure TApiSettings.ValidateAi;
begin
  if Trim(FAiApiKey) = '' then
    Exit;
  if Trim(FAiModel) = '' then
    raise EApiSettings.Create('AI model is empty');
  if Trim(FAiFactsheetModel) = '' then
    raise EApiSettings.Create('AI FactSheet model is empty');
  if IndexText(Trim(FAiEffort), ['low', 'medium', 'high', 'xhigh', 'max']) < 0 then
    raise EApiSettings.Create('AI effort must be one of: low, medium, high, xhigh, max');
  if (FAiTimeoutSeconds < C_AI_TIMEOUT_MIN) or (FAiTimeoutSeconds > C_AI_TIMEOUT_MAX) then
    raise EApiSettings.CreateFmt('AI timeout must be between %d and %d seconds',
      [C_AI_TIMEOUT_MIN, C_AI_TIMEOUT_MAX]);
  if (FAiMaxToolRounds < 1) or (FAiMaxToolRounds > C_AI_TOOL_ROUNDS_MAX) then
    raise EApiSettings.CreateFmt('AI tool rounds must be between 1 and %d', [C_AI_TOOL_ROUNDS_MAX]);
  if (FAiRequestsPerMinute < 1) or (FAiRequestsPerMinute > C_AI_REQUESTS_PER_MINUTE_MAX) then
    raise EApiSettings.CreateFmt('AI questions per minute must be between 1 and %d',
      [C_AI_REQUESTS_PER_MINUTE_MAX]);
end;

procedure TApiSettings.ValidateMail;
var
  LTest: string;
begin
  LTest := Trim(FMailTestAddress);
  if (LTest <> '') and ((Pos('@', LTest) < 2) or (LTest.CountChar('@') <> 1)
    or (LTest.IndexOfAny([' ', ',', ';', '<', '>', '"']) >= 0)) then
    raise EApiSettings.Create('mailTestAddress must be a single e-mail address');
  if (LTest <> '') and FMailToHotels then
    raise EApiSettings.Create('mailToHotels cannot be on while a test address is set; clear one of them');
  if Trim(FMailApiKey) = '' then
    Exit;
  if Pos('@', Trim(FMailSender)) < 2 then
    raise EApiSettings.Create('The sender address of the hotel mails is not valid');
end;

procedure TApiSettings.ValidatePortal;
var
  LProxy: string;
begin
  for LProxy in TApiClientAddress.Split(FPortalProxies) do
  begin
    if not TApiClientAddress.IsAddress(LProxy) then
      raise EApiSettings.CreateFmt('portalProxies: "%s" is not an IP address', [LProxy]);
  end;
  for LProxy in TApiClientAddress.Split(FTrustedProxies) do
  begin
    if not TApiClientAddress.IsAddress(LProxy) then
      raise EApiSettings.CreateFmt('trustedProxies: "%s" is not an IP address', [LProxy]);
    if MatchStr(LProxy, TApiClientAddress.Split(FPortalProxies)) then
      raise EApiSettings.CreateFmt('trustedProxies: "%s" is also in portalProxies; use separate addresses', [LProxy]);
  end;
  // Bağlantıdaki parça tek kullanımlık anahtarı taşır; şifresiz adresten verilmez. '#' ve '?' portalın kendisinindir.
  if (Trim(FPortalUrl) <> '') and (not (Trim(FPortalUrl).StartsWith(C_HTTPS_PREFIX, True) or IsLocalTestPortal)
    or (Trim(FPortalUrl).IndexOfAny(['#', '?', ' ', '"', '<', '>']) >= 0)) then
    raise EApiSettings.Create('portalUrl must be a plain https:// address');
end;

/// Deneme sırasında portal geliştirme sunucusundan açılır; mail yalnızca deneme adresine gittiği için http yeterlidir.
function TApiSettings.IsLocalTestPortal: Boolean;
var
  LUrl: string;
begin
  LUrl   := Trim(FPortalUrl);
  Result := (Trim(FMailTestAddress) <> '') and (SameText(LUrl, C_LOCALHOST_PREFIX)
    or LUrl.StartsWith(C_LOCALHOST_PREFIX + ':', True) or LUrl.StartsWith(C_LOCALHOST_PREFIX + '/', True));
end;

procedure TApiSettings.ValidateTranslation;
begin
  if Trim(FTranslateKey) = '' then
    Exit;
  // Anahtar şifresiz bağlantıdan gönderilmesin diye yalnızca https kabul edilir.
  if not Trim(FTranslateEndpoint).StartsWith(C_HTTPS_PREFIX, True) then
    raise EApiSettings.Create('Translation endpoint must start with https://');
  if (FTranslateTimeoutSeconds < 1) or (FTranslateTimeoutSeconds > C_TRANSLATE_TIMEOUT_MAX) then
    raise EApiSettings.CreateFmt('Translation timeout must be between 1 and %d seconds', [C_TRANSLATE_TIMEOUT_MAX]);
end;

procedure TApiSettings.GenerateJwtSecret;
begin
  FJwtSecret := TApiCrypto.Base64Encode(TApiCrypto.RandomBytes(64));
end;

function TApiSettings.JwtSecretBytes: TBytes;
begin
  if FJwtSecret = '' then
    Exit(nil);
  Result := TApiCrypto.Base64Decode(FJwtSecret);
end;

function TApiSettings.PepperBytes: TBytes;
begin
  if FPepper = '' then
    Exit(nil);
  Result := TEncoding.UTF8.GetBytes(FPepper);
end;

function TApiSettings.MailFrom: string;
var
  LChar: Char;
  LName: string;
begin
  Result := Trim(FMailSender);
  LName  := '';
  for LChar in Trim(FCompanyName) do
  begin
    // Başlığı bozabilecek karakterler ada girmez.
    if not CharInSet(LChar, ['"', '<', '>', '\', #0..#31]) then
      LName := LName + LChar;
  end;
  if (LName <> '') and (Result <> '') and not Result.Contains('<') then
    Result := Format('"%s" <%s>', [LName, Result]);
end;

function TApiSettings.HasMailTarget: Boolean;
begin
  Result := FMailToHotels or (Trim(FMailTestAddress) <> '');
end;

function TApiSettings.HasBookingMail: Boolean;
begin
  Result := (Trim(FMailApiKey) <> '') and (Trim(FMailSender) <> '') and (Trim(FMailTemplateNew) <> '')
    and (Trim(FMailTemplateCancelled) <> '') and HasMailTarget;
end;

function TApiSettings.RefreshLifetimeMinutes(AClientType: Integer): Integer;
begin
  case AClientType of
    C_CLIENT_WEB:
      Result := FRefreshWebHours * 60;
    C_CLIENT_MOBILE:
      Result := FRefreshMobileDays * 24 * 60;
  else
    Result := FRefreshDesktopDays * 24 * 60;
  end;
end;

end.
