unit uApiCors;

interface

uses
  Sparkle.HttpServer.Module,
  Sparkle.HttpServer.Context;

type
  /// CORS: yalnızca beyaz listedeki kaynaklara (Origin) izin verir. Liste ayardan gelir (settings.json:
  /// "corsOrigins", virgül ya da noktalı virgülle ayrılmış; ör. "https://web.happyverse.com,https://localhost:5173").
  /// "*" tüm kaynaklara izin verir (yalnızca geliştirme için). Liste boşsa hiçbir kaynağa izin verilmez.
  ///
  /// Origin başlığı olmayan istek (masaüstü, mobil, sunucudan sunucuya) CORS isteği değildir; dokunulmadan
  /// geçer. İzinli kaynağa gelen yanıtta Origin aynen geri yazılır ve "Vary: Origin" eklenir (önbellek
  /// kaynaklar arasında karışmasın diye). İzinsiz kaynağın ön uçuş (OPTIONS) isteği 403 alır; diğer isteği
  /// CORS başlığı olmadan işlenir (tarayıcı yanıtı sayfaya vermez). Kimlik Bearer token ile taşındığı için
  /// Access-Control-Allow-Credentials gönderilmez.
  TApiCorsMiddleware = class(THttpServerMiddleware, IHttpServerMiddleware)
  strict private
    FOrigins: TArray<string>;
  protected
    procedure ProcessRequest(Context: THttpServerContext; Next: THttpServerProc); override;
  public
    constructor Create(const AOrigins: TArray<string>);
    /// Ayar metnini kaynak listesine çevirir: ',' ve ';' ayırıcıdır, boşluklar ve sondaki '/' atılır.
    class function SplitOrigins(const AText: string): TArray<string>; static;
    /// AOrigin listede mi? Karşılaştırma büyük/küçük harf duyarsızdır; listede '*' varsa her kaynak geçer.
    /// Boş Origin hiçbir zaman izinli sayılmaz.
    class function OriginAllowed(const AOrigin: string; const AOrigins: TArray<string>): Boolean; static;
  end;

implementation

uses
  System.SysUtils;

const
  C_HEADER_ORIGIN          = 'Origin';
  C_HEADER_REQUEST_METHOD  = 'Access-Control-Request-Method';
  C_HEADER_REQUEST_HEADERS = 'Access-Control-Request-Headers';
  C_HEADER_ALLOW_ORIGIN    = 'Access-Control-Allow-Origin';
  C_HEADER_ALLOW_METHODS   = 'Access-Control-Allow-Methods';
  C_HEADER_ALLOW_HEADERS   = 'Access-Control-Allow-Headers';
  C_HEADER_MAX_AGE         = 'Access-Control-Max-Age';
  C_HEADER_VARY            = 'Vary';
  C_ALLOWED_METHODS        = 'GET, POST, PUT, PATCH, DELETE, OPTIONS';
  C_ANY_ORIGIN             = '*';
  C_PREFLIGHT_MAX_AGE      = '600';
  C_HTTP_OK                = 200;
  C_HTTP_FORBIDDEN         = 403;

function NormalizeOrigin(const AValue: string): string;
begin
  Result := Trim(AValue);
  while Result.EndsWith('/') do
    Result := Copy(Result, 1, Length(Result) - 1);
end;

{ TApiCorsMiddleware }

constructor TApiCorsMiddleware.Create(const AOrigins: TArray<string>);
begin
  inherited Create;
  FOrigins := Copy(AOrigins);
end;

class function TApiCorsMiddleware.SplitOrigins(const AText: string): TArray<string>;
var
  LItem: string;
  LValue: string;
begin
  Result := nil;
  for LItem in AText.Split([',', ';']) do
  begin
    LValue := NormalizeOrigin(LItem);
    if LValue <> '' then
      Result := Result + [LValue];
  end;
end;

class function TApiCorsMiddleware.OriginAllowed(const AOrigin: string; const AOrigins: TArray<string>): Boolean;
var
  LItem: string;
  LOrigin: string;
begin
  Result  := False;
  LOrigin := NormalizeOrigin(AOrigin);
  if LOrigin = '' then
    Exit;
  for LItem in AOrigins do
  begin
    if (LItem = C_ANY_ORIGIN) or SameText(LItem, LOrigin) then
      Exit(True);
  end;
end;

procedure TApiCorsMiddleware.ProcessRequest(Context: THttpServerContext; Next: THttpServerProc);
var
  LIsPreflight: Boolean;
  LOrigin: string;
  LRequestHeaders: string;
begin
  LOrigin := Context.Request.Headers.Get(C_HEADER_ORIGIN);
  if LOrigin = '' then
  begin
    Next(Context);
    Exit;
  end;
  LIsPreflight := (Context.Request.MethodType = THttpMethod.Options) and
    (Context.Request.Headers.Get(C_HEADER_REQUEST_METHOD) <> '');
  Context.Response.Headers.AddValue(C_HEADER_VARY, C_HEADER_ORIGIN);
  if not OriginAllowed(LOrigin, FOrigins) then
  begin
    if LIsPreflight then
      Context.Response.StatusCode := C_HTTP_FORBIDDEN
    else
      Next(Context);
    Exit;
  end;
  Context.Response.Headers.SetValue(C_HEADER_ALLOW_ORIGIN, LOrigin);
  if not LIsPreflight then
  begin
    Next(Context);
    Exit;
  end;
  Context.Response.Headers.SetValue(C_HEADER_ALLOW_METHODS, C_ALLOWED_METHODS);
  LRequestHeaders := Context.Request.Headers.Get(C_HEADER_REQUEST_HEADERS);
  if LRequestHeaders <> '' then
  begin
    Context.Response.Headers.SetValue(C_HEADER_ALLOW_HEADERS, LRequestHeaders);
    Context.Response.Headers.AddValue(C_HEADER_VARY, C_HEADER_REQUEST_HEADERS);
  end;
  Context.Response.Headers.SetValue(C_HEADER_MAX_AGE, C_PREFLIGHT_MAX_AGE);
  Context.Response.StatusCode := C_HTTP_OK;
end;

end.
