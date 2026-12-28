unit uApiRequestLog;

interface

uses
  System.Generics.Collections,
  Sparkle.HttpServer.Module,
  Sparkle.HttpServer.Context;

type
  /// Satış aramaları günde milyonlarca olabilir; başarılı arama tek tek değil, çağıran başına dakikada bir satır
  /// yazılır (karar 26.12.2026): "Search summary: key=3 count=5400 avg=1 ms max=18 ms". Dakika dolunca satırı
  /// sıradaki arama yazar. Yavaş ve hatalı istekler tek tek yazılmaya devam eder.
  TApiSearchSummary = class
  strict private type
    TTotal = record
      Count: Integer;
      MaxMs: Int64;
      TotalMs: Int64;
    end;
  strict private
    class var FLock: TObject;
    class var FNextAt: UInt64;
    class var FTotals: TDictionary<string, TTotal>;
    class function TakeLines: TArray<string>; static;
  public
    class constructor Create;
    class destructor Destroy;
    class procedure Add(const ACaller: string; AElapsedMs: Int64; ANowMs: UInt64); static;
    class function IsSearchPath(const APath: string): Boolean; static;
  end;

  /// Her isteğe bir kimlik verir ve isteği loglar (Ö6, 19.12.2026). Modülün İLK middleware'idir: süre CORS,
  /// sıkıştırma, JWT ve servisi kapsar.
  ///   - İstek kimliği: istemci "X-Request-ID" gönderdiyse ve değer güvenliyse (1-64 karakter; harf, rakam, '-',
  ///     '_', '.') o kullanılır, değilse yeni üretilir. Yanıtta aynı başlıkla geri döner; istek boyunca yazılan
  ///     her log satırında [rid:...] olarak görünür (TApiLog.SetRequestID). Veritabanı hatasının istemciye giden
  ///     referans numarası da budur (uApiErrorMapper).
  ///   - Log satırı: "Request POST /hv/api/entities/list 200 35 ms user=10001 ip=10.0.0.5". Sorgu metni
  ///     (query string) ve gövde yazılmaz. Eşiği (slowRequestMs) aşan istek WARN "Slow request", sağlık
  ///     denetimi (…/health) DEBUG seviyesindedir. requestLog = false ise yalnızca yavaş istekler yazılır.
  TApiRequestLogMiddleware = class(THttpServerMiddleware, IHttpServerMiddleware)
  strict private
    FLogAll: Boolean;
    FSlowMs: Integer;
  protected
    procedure ProcessRequest(Context: THttpServerContext; Next: THttpServerProc); override;
  public
    constructor Create(ALogAll: Boolean; ASlowMs: Integer);
    /// İstemcinin gönderdiği kimlik güvenliyse aynen, değilse boş döner.
    class function CleanRequestID(const AValue: string): string; static;
    /// 16 karakterlik yeni kimlik (küçük harf onaltılık).
    class function NewRequestID: string; static;
    /// Token'daki kullanıcı ("sub"); anonim istekte ya da JWT middleware'i çalışmadan önce boş.
    class function RequestUser(AContext: THttpServerContext): string; static;
    /// İstek dış firmadan mı: integration/... yolu ya da API anahtarı.
    class function IsExternal(const APath: string; const AApiKey: string): Boolean; static;
    /// Geçerli thread'in isteği dış firmadan mı (uApiErrorMapper)?
    class function IsExternalRequest: Boolean; static;
  end;

const
  C_HEADER_REQUEST_ID = 'X-Request-ID';

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Diagnostics,
  Sparkle.Security,
  uApiClientAddress,
  uApiKeys,
  uApiLog;

const
  C_REQUEST_ID_MAX    = 64;
  C_REQUEST_ID_LENGTH = 16;
  C_HEALTH_SUFFIX     = '/health';
  C_CLAIM_SUBJECT     = 'sub';
  C_HTTP_SERVER_ERROR = 500;
  C_HEADER_UPGRADE    = 'Upgrade';
  C_UPGRADE_WEBSOCKET = 'websocket';
  C_HTTP_OK           = 200;
  C_HTTP_TOO_MANY     = 429;
  C_SUMMARY_MS        = 60000;
  C_INTEGRATION_PATH  = '/integration/';
  C_SEARCH_SUFFIXES: array [0 .. 1] of string = ('/sales/search', '/integration/search');

threadvar
  GIsExternal: Boolean;

{ TApiSearchSummary }

class constructor TApiSearchSummary.Create;
begin
  FLock := TObject.Create;
  FTotals := TDictionary<string, TTotal>.Create;
end;

class destructor TApiSearchSummary.Destroy;
begin
  FTotals.Free;
  FLock.Free;
end;

class function TApiSearchSummary.IsSearchPath(const APath: string): Boolean;
var
  LSuffix: string;
begin
  Result := False;
  for LSuffix in C_SEARCH_SUFFIXES do
    Result := Result or APath.EndsWith(LSuffix, True);
end;

/// Kilit altında çağrılır.
class function TApiSearchSummary.TakeLines: TArray<string>;
var
  LCount: Integer;
  LPair: TPair<string, TTotal>;
begin
  SetLength(Result, FTotals.Count);
  LCount := 0;
  for LPair in FTotals do
  begin
    Result[LCount] := Format('Search summary: %s count=%d avg=%d ms max=%d ms',
      [LPair.Key, LPair.Value.Count, LPair.Value.TotalMs div LPair.Value.Count, LPair.Value.MaxMs]);
    Inc(LCount);
  end;
  FTotals.Clear;
end;

class procedure TApiSearchSummary.Add(const ACaller: string; AElapsedMs: Int64; ANowMs: UInt64);
var
  LLine: string;
  LLines: TArray<string>;
  LTotal: TTotal;
begin
  LLines := nil;
  TMonitor.Enter(FLock);
  try
    if FNextAt = 0 then
      FNextAt := ANowMs + C_SUMMARY_MS;
    if ANowMs >= FNextAt then
    begin
      LLines := TakeLines;
      FNextAt := ANowMs + C_SUMMARY_MS;
    end;
    if not FTotals.TryGetValue(ACaller, LTotal) then
      LTotal := Default(TTotal);
    Inc(LTotal.Count);
    Inc(LTotal.TotalMs, AElapsedMs);
    if AElapsedMs > LTotal.MaxMs then
      LTotal.MaxMs := AElapsedMs;
    FTotals.AddOrSetValue(ACaller, LTotal);
  finally
    TMonitor.Exit(FLock);
  end;
  for LLine in LLines do
    TApiLog.Info(LLine);
end;

{ TApiRequestLogMiddleware }

constructor TApiRequestLogMiddleware.Create(ALogAll: Boolean; ASlowMs: Integer);
begin
  inherited Create;
  FLogAll := ALogAll;
  FSlowMs := ASlowMs;
end;

class function TApiRequestLogMiddleware.CleanRequestID(const AValue: string): string;
var
  LChar: Char;
begin
  Result := '';
  if (AValue = '') or (Length(AValue) > C_REQUEST_ID_MAX) then
    Exit;
  for LChar in AValue do
  begin
    if not CharInSet(LChar, ['A'..'Z', 'a'..'z', '0'..'9', '-', '_', '.']) then
      Exit;
  end;
  Result := AValue;
end;

class function TApiRequestLogMiddleware.NewRequestID: string;
begin
  Result := LowerCase(Copy(StringReplace(TGUID.NewGuid.ToString, '-', '', [rfReplaceAll]), 2,
    C_REQUEST_ID_LENGTH));
end;

// JWT middleware'i Next içinde çalıştığı için istek logunda istek bittikten sonra okunur.
class function TApiRequestLogMiddleware.RequestUser(AContext: THttpServerContext): string;
var
  LClaim: TUserClaim;
  LUser: IUserIdentity;
begin
  Result := '';
  LUser  := AContext.Request.User;
  if LUser = nil then
    Exit;
  LClaim := LUser.Claims.Find(C_CLAIM_SUBJECT);
  if LClaim <> nil then
    Result := LClaim.AsString;
end;

class function TApiRequestLogMiddleware.IsExternal(const APath: string; const AApiKey: string): Boolean;
begin
  Result := (AApiKey <> '') or APath.ToLower.Contains(C_INTEGRATION_PATH);
end;

class function TApiRequestLogMiddleware.IsExternalRequest: Boolean;
begin
  Result := GIsExternal;
end;

procedure TApiRequestLogMiddleware.ProcessRequest(Context: THttpServerContext; Next: THttpServerProc);
var
  LCaller: string;
  LElapsed: Int64;
  LFailed: Boolean;
  LInfo: TApiKeyInfo;
  LLine: string;
  LPath: string;
  LRequestID: string;
  LStatus: Integer;
  LWatch: TStopwatch;
begin
  LRequestID := CleanRequestID(Context.Request.Headers.Get(C_HEADER_REQUEST_ID));
  if LRequestID = '' then
    LRequestID := NewRequestID;
  Context.Response.Headers.SetValue(C_HEADER_REQUEST_ID, LRequestID);
  TApiLog.SetRequestID(LRequestID);
  GIsExternal := IsExternal(Context.Request.Uri.Path, Context.Request.Headers.Get(C_HEADER_API_KEY));
  LFailed := False;
  LWatch  := TStopwatch.StartNew;
  try
    try
      Next(Context);
    except
      LFailed := True;
      raise;
    end;
  finally
    LElapsed := LWatch.ElapsedMilliseconds;
    if LFailed then
      LStatus := C_HTTP_SERVER_ERROR
    else
      LStatus := Context.Response.StatusCode;
    LPath := Context.Request.Uri.Path;
    LCaller := 'user=' + RequestUser(Context);
    if (TApiSearchSummary.IsSearchPath(LPath) or LPath.ToLower.Contains(C_INTEGRATION_PATH))
      and TApiKeys.Find(Context.Request.Headers.Get(C_HEADER_API_KEY), LInfo) then
      LCaller := 'key=' + LInfo.ApiKeyID.ToString;
    LLine := Format('Request %s %s %d %d ms %s ip=%s',
      [Context.Request.Method, LPath, LStatus, LElapsed, LCaller,
      TApiClientAddress.ClientIp(Context.Request.RemoteIp, Context.Request.Headers.Get(C_HEADER_FORWARDED))]);
    // WebSocket bağlantısı (realtime/ws) kapanana kadar sürer: süresi yavaş istek sayılmaz.
    if SameText(Context.Request.Headers.Get(C_HEADER_UPGRADE), C_UPGRADE_WEBSOCKET) then
      TApiLog.Info('WebSocket closed: ' + LLine)
    else if (FSlowMs > 0) and (LElapsed >= FSlowMs) then
      TApiLog.Warn('Slow request: ' + LLine)
    else if TApiSearchSummary.IsSearchPath(LPath) and (LStatus = C_HTTP_OK) then
      TApiSearchSummary.Add(LCaller, LElapsed, TThread.GetTickCount64)
    // Aşılan sınırı uApiRateLimit dakikada bir yazar.
    else if FLogAll and not (TApiSearchSummary.IsSearchPath(LPath) and (LStatus = C_HTTP_TOO_MANY)) then
    begin
      if LPath.EndsWith(C_HEALTH_SUFFIX, True) then
        TApiLog.Debug(LLine)
      else
        TApiLog.Info(LLine);
    end;
    TApiLog.SetRequestID('');
    GIsExternal := False;
  end;
end;

end.
