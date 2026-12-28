unit uApiRateLimit;

interface

uses
  System.Generics.Collections,
  Sparkle.HttpServer.Module,
  Sparkle.HttpServer.Context;

type
  /// Anahtar başına dakikalık istek sayacı (Ö7, 19.12.2026). Kayan pencere iki sabit pencereyle yaklaşık
  /// hesaplanır: önceki pencerenin sayısı, pencerenin kalan oranıyla ağırlıklanıp şimdiki sayıya eklenir.
  /// Anahtar başına sabit bellek ve O(1) iş; istek thread'lerinden kilitli kullanılır. Süresi geçen anahtarlar
  /// pencere başına bir kez temizlenir; anahtar sayısı C_MAX_KEYS'e ulaşırsa yeni anahtar sayılmadan geçer
  /// (bellek sınırı; sunucu kendi kendini kilitlemez).
  TApiRateCounter = class
  strict private type
    TBucket = record
      WindowStart: UInt64;
      Current: Integer;
      Previous: Integer;
      Rejected: Boolean;
    end;
  strict private
    FBuckets: TDictionary<string, TBucket>;
    FLimit: Integer;
    FLock: TObject;
    FNextPurge: UInt64;
    FWindowMs: UInt64;
    procedure Purge(ANowMs: UInt64);
  public const
    C_MAX_KEYS = 100000;
  public
    constructor Create(ALimitPerWindow: Integer; AWindowMs: UInt64 = 60000);
    destructor Destroy; override;
    /// ANowMs: ms cinsinden monoton zaman (testte verilir). Sınır kapalıysa (Limit <= 0) ya da aşılmamışsa
    /// isteği sayar ve True döner. Aşılmışsa False; ARetryAfterMs yeni isteğin kabul edileceği en erken süre,
    /// AFirstReject bu penceredeki ilk ret mi (log tekrarını önlemek için).
    function TryAcquire(const AKey: string; ANowMs: UInt64; out ARetryAfterMs: UInt64;
      out AFirstReject: Boolean): Boolean;
    /// Sınırı anahtara göre değişen sayaç (API anahtarları); Limit yerine ALimit kullanılır.
    function TryAcquireLimit(const AKey: string; ALimit: Integer; ANowMs: UInt64; out ARetryAfterMs: UInt64;
      out AFirstReject: Boolean): Boolean;
    /// Kabul edilmiş bir isteği geri alır (şimdiki pencerede).
    procedure Release(const AKey: string);
    function KeyCount: Integer;
    property Limit: Integer read FLimit;
  end;

  /// İstek sınırı middleware'i (Ö7). JWT middleware'inden SONRA eklenir:
  ///   - Genel sınır (rateLimitPerMinute): token taşıyan istekte kullanıcı ("sub") başına, anonim istekte IP
  ///     başına. Aynı NAT arkasındaki ofis kullanıcıları birbirinin sınırını tüketmez.
  ///   - Giriş sınırı (authRateLimitPerMinute): C_AUTH_SUFFIXES yolları IP başına
  ///     ayrıca sayılır (parola deneme saldırısı; hesap kilidi kullanıcı başına zaten var).
  ///   - integration/... yollarında geçerli API anahtarı (X-Api-Key) anahtarın kendi sınırıyla sayılır; genel
  ///     sınıra girmez. Anahtar başka bir yolun sınırını değiştirmez.
  ///   - Aşılırsa HTTP 429, Retry-After (saniye) ve {"error":{"code":"TooManyRequests","message":...}}.
  ///   - /health ve OPTIONS sayılmaz. IP, bağlantının uzak adresidir (http.sys); X-Forwarded-For yalnızca
  ///     ayardaki vekilden geliyorsa dikkate alınır (uApiClientAddress).
  TApiRateLimitMiddleware = class(THttpServerMiddleware, IHttpServerMiddleware)
  strict private
    FAuth: TApiRateCounter;
    FGeneral: TApiRateCounter;
    FKeys: TApiRateCounter;
    procedure Reject(AContext: THttpServerContext; ARetryAfterMs: UInt64; AFirstReject: Boolean;
      const AKey: string);
  protected
    procedure ProcessRequest(Context: THttpServerContext; Next: THttpServerProc); override;
  public
    constructor Create(AGeneralPerMinute: Integer; AAuthPerMinute: Integer);
    destructor Destroy; override;
    /// Yol giriş sınırına tabi mi (büyük/küçük harf duyarsız, taban adresten bağımsız).
    class function IsAuthPath(const APath: string): Boolean; static;
    class function IsIntegrationPath(const APath: string): Boolean; static;
    /// Retry-After başlığı: milisaniyeyi yukarı yuvarlanmış saniyeye çevirir, en az 1.
    class function RetryAfterSeconds(AMs: UInt64): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  uApiClientAddress,
  uApiKeys,
  uApiLog,
  uApiRequestLog;

const
  C_HTTP_TOO_MANY     = 429;
  C_HEADER_RETRY      = 'Retry-After';
  C_CONTENT_TYPE      = 'application/json; charset=utf-8';
  C_ERROR_BODY        = '{"error":{"code":"TooManyRequests","message":"Too many requests; please retry after %d seconds"}}';
  C_HEALTH_SUFFIX     = '/health';
  C_METHOD_OPTIONS    = 'OPTIONS';
  C_KEY_USER          = 'u:';
  C_KEY_IP            = 'ip:';
  C_KEY_API           = 'key:';
  C_INTEGRATION_PATH  = '/integration/';
  C_AUTH_SUFFIXES: array[0..4] of string = ('/auth/login', '/auth/refresh', '/auth/change-password',
    '/auth/portal-link', '/auth/portal-password');

{ TApiRateCounter }

constructor TApiRateCounter.Create(ALimitPerWindow: Integer; AWindowMs: UInt64);
begin
  inherited Create;
  FLimit    := ALimitPerWindow;
  FWindowMs := AWindowMs;
  if FWindowMs = 0 then
    FWindowMs := 60000;
  FLock     := TObject.Create;
  FBuckets  := TDictionary<string, TBucket>.Create;
end;

destructor TApiRateCounter.Destroy;
begin
  FBuckets.Free;
  FLock.Free;
  inherited Destroy;
end;

function TApiRateCounter.KeyCount: Integer;
begin
  TMonitor.Enter(FLock);
  try
    Result := FBuckets.Count;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TApiRateCounter.Release(const AKey: string);
var
  LBucket: TBucket;
begin
  TMonitor.Enter(FLock);
  try
    if FBuckets.TryGetValue(AKey, LBucket) and (LBucket.Current > 0) then
    begin
      Dec(LBucket.Current);
      FBuckets.AddOrSetValue(AKey, LBucket);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

// Kilit altında çağrılır. İki pencereden eski anahtarın ağırlığı sıfırdır; silinir.
procedure TApiRateCounter.Purge(ANowMs: UInt64);
var
  LExpired: TList<string>;
  LKey: string;
  LPair: TPair<string, TBucket>;
begin
  LExpired := TList<string>.Create;
  try
    for LPair in FBuckets do
    begin
      if LPair.Value.WindowStart + 2 * FWindowMs <= ANowMs then
        LExpired.Add(LPair.Key);
    end;
    for LKey in LExpired do
      FBuckets.Remove(LKey);
  finally
    LExpired.Free;
  end;
  FNextPurge := ANowMs + FWindowMs;
end;

function TApiRateCounter.TryAcquire(const AKey: string; ANowMs: UInt64; out ARetryAfterMs: UInt64;
  out AFirstReject: Boolean): Boolean;
begin
  Result := TryAcquireLimit(AKey, FLimit, ANowMs, ARetryAfterMs, AFirstReject);
end;

function TApiRateCounter.TryAcquireLimit(const AKey: string; ALimit: Integer; ANowMs: UInt64;
  out ARetryAfterMs: UInt64; out AFirstReject: Boolean): Boolean;
var
  LBucket: TBucket;
  LElapsed: UInt64;
  LEstimate: Double;
  LStart: UInt64;
  LWait: Int64;
begin
  ARetryAfterMs := 0;
  AFirstReject  := False;
  if ALimit <= 0 then
    Exit(True);
  LStart   := ANowMs - (ANowMs mod FWindowMs);
  LElapsed := ANowMs - LStart;
  TMonitor.Enter(FLock);
  try
    if ANowMs >= FNextPurge then
      Purge(ANowMs);
    if not FBuckets.TryGetValue(AKey, LBucket) then
    begin
      if FBuckets.Count >= C_MAX_KEYS then
        Exit(True);
      LBucket := Default(TBucket);
      LBucket.WindowStart := LStart;
    end;
    if LBucket.WindowStart <> LStart then
    begin
      if LStart - LBucket.WindowStart = FWindowMs then
        LBucket.Previous := LBucket.Current
      else
        LBucket.Previous := 0;
      LBucket.Current     := 0;
      LBucket.Rejected    := False;
      LBucket.WindowStart := LStart;
    end;
    LEstimate := LBucket.Previous * ((FWindowMs - LElapsed) / FWindowMs) + LBucket.Current;
    Result    := LEstimate < ALimit;
    if Result then
      Inc(LBucket.Current)
    else
    begin
      // Current en çok Limit olabilir. Current = Limit ise bu pencerenin bitişi yeter (yeni pencerede önceki
      // sayının ağırlığı hemen 1'in altına iner); değilse önceki pencerenin ağırlığının düşmesi beklenir.
      if LBucket.Current >= ALimit then
        LWait := Int64(FWindowMs - LElapsed) + 1
      else
        LWait := Int64(FWindowMs) - Trunc(Int64(ALimit - LBucket.Current) * Int64(FWindowMs) / LBucket.Previous)
          - Int64(LElapsed) + 1;
      if LWait < 1 then
        LWait := 1;
      ARetryAfterMs    := UInt64(LWait);
      AFirstReject     := not LBucket.Rejected;
      LBucket.Rejected := True;
    end;
    FBuckets.AddOrSetValue(AKey, LBucket);
  finally
    TMonitor.Exit(FLock);
  end;
end;

{ TApiRateLimitMiddleware }

constructor TApiRateLimitMiddleware.Create(AGeneralPerMinute: Integer; AAuthPerMinute: Integer);
begin
  inherited Create;
  FGeneral := TApiRateCounter.Create(AGeneralPerMinute);
  FAuth    := TApiRateCounter.Create(AAuthPerMinute);
  FKeys    := TApiRateCounter.Create(0);
end;

destructor TApiRateLimitMiddleware.Destroy;
begin
  FKeys.Free;
  FAuth.Free;
  FGeneral.Free;
  inherited Destroy;
end;

class function TApiRateLimitMiddleware.IsIntegrationPath(const APath: string): Boolean;
begin
  Result := LowerCase(APath).Contains(C_INTEGRATION_PATH);
end;

class function TApiRateLimitMiddleware.IsAuthPath(const APath: string): Boolean;
var
  LPath: string;
  LSuffix: string;
begin
  Result := False;
  LPath  := LowerCase(APath);
  if LPath.EndsWith('/') then
    LPath := Copy(LPath, 1, Length(LPath) - 1);
  for LSuffix in C_AUTH_SUFFIXES do
  begin
    if LPath.EndsWith(LSuffix) then
      Exit(True);
  end;
end;

class function TApiRateLimitMiddleware.RetryAfterSeconds(AMs: UInt64): Integer;
begin
  Result := Integer((AMs + 999) div 1000);
  if Result < 1 then
    Result := 1;
end;

procedure TApiRateLimitMiddleware.Reject(AContext: THttpServerContext; ARetryAfterMs: UInt64;
  AFirstReject: Boolean; const AKey: string);
var
  LSeconds: Integer;
begin
  LSeconds := RetryAfterSeconds(ARetryAfterMs);
  // Saldırı sırasında logu doldurmamak için anahtar başına pencerede bir kez yazılır.
  if AFirstReject then
    TApiLog.Warn(Format('Rate limit exceeded: key=%s path=%s retry=%ds',
      [AKey, AContext.Request.Uri.Path, LSeconds]));
  AContext.Response.StatusCode := C_HTTP_TOO_MANY;
  AContext.Response.Headers.SetValue(C_HEADER_RETRY, IntToStr(LSeconds));
  AContext.Response.ContentType := C_CONTENT_TYPE;
  AContext.Response.Close(TEncoding.UTF8.GetBytes(Format(C_ERROR_BODY, [LSeconds])));
end;

procedure TApiRateLimitMiddleware.ProcessRequest(Context: THttpServerContext; Next: THttpServerProc);
var
  LFirst: Boolean;
  LInfo: TApiKeyInfo;
  LIpKey: string;
  LIsAllowed: Boolean;
  LKey: string;
  LNow: UInt64;
  LPath: string;
  LRetry: UInt64;
  LUser: string;
begin
  LPath := Context.Request.Uri.Path;
  if SameText(Context.Request.Method, C_METHOD_OPTIONS) or LPath.EndsWith(C_HEALTH_SUFFIX, True) then
  begin
    Next(Context);
    Exit;
  end;
  LNow   := TThread.GetTickCount64;
  LIpKey := C_KEY_IP + TApiClientAddress.ClientIp(Context.Request.RemoteIp,
    Context.Request.Headers.Get(C_HEADER_FORWARDED));
  if IsAuthPath(LPath) and not FAuth.TryAcquire(LIpKey, LNow, LRetry, LFirst) then
  begin
    Reject(Context, LRetry, LFirst, 'auth ' + LIpKey);
    Exit;
  end;
  if IsIntegrationPath(Context.Request.Uri.Path)
    and TApiKeys.Find(Context.Request.Headers.Get(C_HEADER_API_KEY), LInfo) then
  begin
    LKey := C_KEY_API + LInfo.ApiKeyID.ToString;
    LIsAllowed := FKeys.TryAcquireLimit(LKey, LInfo.PerMinute, LNow, LRetry, LFirst);
  end
  else
  begin
    LUser := TApiRequestLogMiddleware.RequestUser(Context);
    LKey := LIpKey;
    if LUser <> '' then
      LKey := C_KEY_USER + LUser;
    LIsAllowed := FGeneral.TryAcquire(LKey, LNow, LRetry, LFirst);
  end;
  if not LIsAllowed then
  begin
    Reject(Context, LRetry, LFirst, LKey);
    Exit;
  end;
  Next(Context);
end;

end.
