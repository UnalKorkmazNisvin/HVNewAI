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
  Sparkle.HttpServer.Module,
  Sparkle.Middleware.Compress,
  Sparkle.Middleware.Cors,
  Sparkle.Middleware.Jwt,
  XData.Server.Module,
  XData.Module.Events,
  XData.OpenAPI.Service,
  XData.SwaggerUI.Service,
  uApiConsts,
  uApiDatabase,
  uApiErrorMapper,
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
    if LSettings.CorsEnabled then
      LModule.AddMiddleware(TCorsMiddleware.Create);
    LModule.AddMiddleware(TCompressMiddleware.Create);
    // İmzası ya da süresi geçersiz token'ı reddeder; token taşımayan istek anonim sayılır
    // ve [Authorize] işaretli uçlara erişemez.
    LModule.AddMiddleware(TJwtMiddleware.Create(TApiRuntime.JwtSecret));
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
  TApiLog.SetMinLevel(LSettings.LogLevel);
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
  // Anlık bildirimler (WebSocket) ayrı portta dinlenir. Başlatılamazsa REST servisi çalışmaya devam eder;
  // istemciler olay alamaz ama veriyi yine REST'ten okur.
  try
    TRealtimeHub.Start(LSettings.RealtimePort);
    if TRealtimeHub.IsRunning then
      TApiLog.Info(Format('Realtime (WebSocket) started on port %d', [LSettings.RealtimePort]))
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
