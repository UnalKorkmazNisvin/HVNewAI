unit uApiHost;

interface

uses
  System.SysUtils,
  Sparkle.HttpSys.Server;

type
  /// XData sunucusunun arayüzsüz barındırıcısı. Windows servisi ve /debug modu aynı sınıfı kullanır.
  TApiHost = class
  strict private
    FServer: THttpSysServer;
    procedure StartServer;
  public
    destructor Destroy; override;
    /// Ayarları okur, veritabanı havuzunu hazırlar ve sunucuyu başlatır. Hata durumunda exception fırlatır.
    procedure Start;
    procedure Stop;
    function IsRunning: Boolean;
  end;

implementation

uses
  System.StrUtils,
  Sparkle.HttpServer.Module,
  Sparkle.Middleware.Compress,
  Sparkle.Middleware.Jwt,
  XData.Server.Module,
  XData.Module.Events,
  XData.OpenAPI.Service,
  XData.SwaggerUI.Service,
  uApiConsts,
  uApiCors,
  uApiDatabase,
  uApiErrorMapper,
  uApiRequestLog,
  uApiRateLimit,
  uApiLog,
  uApiRuntime,
  uApiSettings,
  uAiAssistant,
  uNotificationDispatcher,
  uRealtimeHub;

destructor TApiHost.Destroy;
begin
  Stop;
  inherited;
end;

function TApiHost.IsRunning: Boolean;
begin
  Result := FServer <> nil;
end;

procedure TApiHost.StartServer;
var
  LModule: TXDataServerModule;
  LOrigins: TArray<string>;
  LSettings: TApiSettings;
begin
  LSettings := TApiRuntime.Settings;
  FServer   := THttpSysServer.Create;
  try
    LModule := TXDataServerModule.Create(LSettings.BaseUrl);
    // Modülün sahibi sunucudur; FServer.Free modülü de serbest bırakır.
    FServer.AddModule(LModule);
    // Veritabanı hataları tek yerde HTTP yanıtına çevrilir; servis metotlarında ayrıca yakalanmaz.
    LModule.Events.OnModuleException.Subscribe(
      procedure(Args: TModuleExceptionArgs)
      begin
        TApiErrorMapper.Handle(Args);
      end);
    // İlk middleware: istek kimliği ve istek logu (süre diğer middleware'leri ve servisi kapsar).
    LModule.AddMiddleware(TApiRequestLogMiddleware.Create(LSettings.RequestLog, LSettings.SlowRequestMs));
    // CORS yalnızca beyaz listedeki kaynaklara açılır (corsOrigins). Liste boşsa tarayıcıdan gelen başka
    // kaynaklı istekler engellenir; masaüstü ve mobil istemciler (Origin göndermez) etkilenmez.
    if LSettings.CorsEnabled then
    begin
      LOrigins := TApiCorsMiddleware.SplitOrigins(LSettings.CorsOrigins);
      if Length(LOrigins) = 0 then
        TApiLog.Warn('CORS is enabled but corsOrigins is empty; no browser origin is allowed')
      else if MatchStr('*', LOrigins) then
        TApiLog.Warn('CORS allows every origin (corsOrigins = "*"); use it only for development')
      else
        TApiLog.Info('CORS origins: ' + String.Join(', ', LOrigins));
      LModule.AddMiddleware(TApiCorsMiddleware.Create(LOrigins));
    end;
    LModule.AddMiddleware(TCompressMiddleware.Create);
    // İmzası ya da süresi geçersiz token'ı reddeder; token taşımayan istek anonim sayılır
    // ve [Authorize] işaretli uçlara erişemez.
    LModule.AddMiddleware(TJwtMiddleware.Create(TApiRuntime.JwtSecret));
    // İstek sınırı JWT'den sonra: token taşıyan istek kullanıcı, anonim istek IP başına sayılır (429 + Retry-After).
    if (LSettings.RateLimitPerMinute > 0) or (LSettings.AuthRateLimitPerMinute > 0) then
      LModule.AddMiddleware(TApiRateLimitMiddleware.Create(LSettings.RateLimitPerMinute,
        LSettings.AuthRateLimitPerMinute))
    else
      TApiLog.Warn('Rate limiting is disabled (rateLimitPerMinute and authRateLimitPerMinute are 0)');
    if LSettings.SwaggerEnabled then
    begin
      RegisterOpenAPIService;
      RegisterSwaggerUIService;
    end;
    FServer.Start;
  except
    FreeAndNil(FServer);
    raise;
  end;
end;

procedure TApiHost.Start;
var
  LSettings: TApiSettings;
begin
  if IsRunning then
    Exit;
  LSettings := TApiSettings.Load(ApiSettingsFileName);
  try
    LSettings.Validate;
  except
    LSettings.Free;
    raise;
  end;
  TApiLog.Configure(LSettings.LogLevel, LSettings.LogRetentionDays);
  TApiLog.Info('Starting. Settings file: ' + ApiSettingsFileName);
  // Bu noktadan sonra LSettings'in sahibi TApiRuntime'dır.
  TApiRuntime.Initialize(LSettings);
  TApiDatabase.Configure(LSettings);
  // Yapay zekâ asistanı: anahtar yoksa kapalı kalır (ai/ask 501). Bilgi tabanı burada bir kez okunur.
  TAiAssistant.Initialize(LSettings);
  try
    TApiDatabase.TestConnection;
    TApiLog.Info(Format('Database ready: %s / %s', [LSettings.DbServer, LSettings.DbName]));
  except
    on E: Exception do
      // Veritabanı açılışta hazır olmayabilir; havuz ilk istekte yeniden dener.
      TApiLog.Warn('Database is unreachable: ' + E.ClassName + ': ' + E.Message);
  end;
  StartServer;
  TApiLog.Info('Server started: ' + LSettings.BaseUrl);
  // Token'lar ve parolalar şifresiz HTTP üzerinden taşınmasın: üretimde BaseUrl https olmalı
  // (http.sys sertifika bağlaması: netsh http add sslcert ipport=0.0.0.0:<port> certhash=... appid={...}).
  if not LSettings.BaseUrl.StartsWith('https://', True) then
    TApiLog.Warn('Base URL is not HTTPS; tokens and passwords travel unencrypted. Use https in production.');
  // Anlık bildirimler (WebSocket) ayrı portta dinlenir. Başlatılamazsa REST servisi çalışmaya devam eder;
  // istemciler olay alamaz ama veriyi yine REST'ten okur.
  try
    TRealtimeHub.Start(LSettings);
    if TRealtimeHub.IsRunning and TRealtimeHub.IsSecure then
      TApiLog.Info(Format('Realtime (WebSocket, TLS) started on port %d', [LSettings.RealtimePort]))
    else if TRealtimeHub.IsRunning then
    begin
      TApiLog.Info(Format('Realtime (WebSocket) started on port %d', [LSettings.RealtimePort]));
      // Masaüstü istemci REST https ise wss ile bağlanır; sertifika yoksa bağlantı kurulamaz.
      if LSettings.BaseUrl.StartsWith('https://', True) then
        TApiLog.Warn('Base URL is HTTPS but realtime has no certificate (realtimeCertificateFile); ' +
          'clients will fail to connect with wss');
    end
    else
      TApiLog.Info('Realtime (WebSocket) is disabled (realtimePort = 0)');
  except
    on E: Exception do
      TApiLog.Error('Realtime (WebSocket) could not be started: ' + E.ClassName + ': ' + E.Message);
  end;
  // Bildirimler: hatırlatmaları yazar ve yeni bildirimleri kullanıcılara duyurur (anlık bildirim kapalıysa da
  // çalışır; bildirimler listede görünür).
  TNotificationDispatcher.Launch;
  TApiLog.Info('Notifications dispatcher started');
end;

procedure TApiHost.Stop;
begin
  if not IsRunning then
    Exit;
  // Önce bildirim döngüsü, sonra soketler kapatılır: REST istekleri biterken artık olay gönderilmez.
  TNotificationDispatcher.Shutdown;
  TRealtimeHub.Stop;
  try
    FServer.Stop;
  except
    on E: Exception do
      TApiLog.Error('Error while stopping the server: ' + E.ClassName + ': ' + E.Message);
  end;
  FreeAndNil(FServer);
  TAiAssistant.Finalize;
  TApiRuntime.Finalize;
  TApiLog.Info('Server stopped.');
end;

end.
