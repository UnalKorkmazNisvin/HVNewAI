unit uApiRequestLog;

interface

uses
  Sparkle.HttpServer.Module,
  Sparkle.HttpServer.Context;

type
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
  end;

const
  C_HEADER_REQUEST_ID = 'X-Request-ID';

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Sparkle.Security,
  uApiLog;

const
  C_REQUEST_ID_MAX    = 64;
  C_REQUEST_ID_LENGTH = 16;
  C_HEALTH_SUFFIX     = '/health';
  C_CLAIM_SUBJECT     = 'sub';
  C_HTTP_SERVER_ERROR = 500;
  C_HEADER_UPGRADE    = 'Upgrade';
  C_UPGRADE_WEBSOCKET = 'websocket';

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

procedure TApiRequestLogMiddleware.ProcessRequest(Context: THttpServerContext; Next: THttpServerProc);
var
  LElapsed: Int64;
  LFailed: Boolean;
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
    LLine := Format('Request %s %s %d %d ms user=%s ip=%s',
      [Context.Request.Method, LPath, LStatus, LElapsed, RequestUser(Context), Context.Request.RemoteIp]);
    // WebSocket bağlantısı (realtime/ws) kapanana kadar sürer: süresi yavaş istek sayılmaz.
    if SameText(Context.Request.Headers.Get(C_HEADER_UPGRADE), C_UPGRADE_WEBSOCKET) then
      TApiLog.Info('WebSocket closed: ' + LLine)
    else if (FSlowMs > 0) and (LElapsed >= FSlowMs) then
      TApiLog.Warn('Slow request: ' + LLine)
    else if FLogAll then
    begin
      if LPath.EndsWith(C_HEALTH_SUFFIX, True) then
        TApiLog.Debug(LLine)
      else
        TApiLog.Info(LLine);
    end;
    TApiLog.SetRequestID('');
  end;
end;

end.
