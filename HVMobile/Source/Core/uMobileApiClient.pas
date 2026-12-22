unit uMobileApiClient;

// HVApiServer'ın mobil istemcisi (ClientType 3). Masaüstü uApiClient ile aynı kurallar, platformdan bağımsız:
//  - Parola yalnızca Login gövdesinde gider; saklanmaz.
//  - Access token bellekte; süresi dolmak üzereyse istekten önce, 401 gelirse bir kez yenilenir.
//  - Refresh token tek kullanımlıktır: yenileme FRefreshLock ile tek thread'e indirilir.
//  - Yalnızca sunucunun 401'i yerel oturumu siler; bağlantı hatası silmez.
// Çağrılar bloklayıcıdır; formlar arka plan görevinden (TTask) çağırır.

interface

uses
  System.SysUtils,
  uMobileApiJson;

type
  /// StatusCode 0: sunucuya ulaşılamadı (ağ, zaman aşımı, adres).
  EMobileApiError = class(Exception)
  strict private
    FStatusCode: Integer;
  public
    constructor Create(AStatusCode: Integer; const AMessage: string);
    property StatusCode: Integer read FStatusCode;
  end;

  THVMobileApiClient = class
  strict private
    FBaseUrl: string;
    FDeviceName: string;
    FExpiresAt: TDateTime;
    FRefreshLock: TObject;
    FRemember: Boolean;
    FSession: TMobileSession;
    function Execute(const AMethod: string; const APath: string; const ABody: string; const AToken: string): string;
    function SendAuthorized(const AMethod: string; const APath: string; const ABody: string): string;
    procedure ApplySession(const AContent: string);
    procedure ClearSession;
    procedure EnsureFreshToken;
    procedure Refresh;
    procedure SetBaseUrl(const AValue: string);
  public
    constructor Create(const ABaseUrl: string);
    destructor Destroy; override;
    class function ReadDeviceName: string; static;
    procedure Login(const AUserName: string; const APassword: string; ARemember: Boolean);
    /// Saklı refresh token ile oturumu sürdürür. Token yoksa ya da sunucu reddederse False.
    /// Bağlantı hatasında EMobileApiError (StatusCode 0) yükselir; token silinmez.
    function ResumeSession: Boolean;
    procedure Logout;
    /// POST v1/entities/{AEntity}/list; ABodyJson süzgeçlerdir. Ham JSON {"items":[...],"total":n} döner.
    function EntityList(const AEntity: string; const ABodyJson: string): string;
    /// Yetkili GET (ör. 'grants', 'v1/meta/screens'); ham JSON döner.
    function GetJson(const APath: string): string;
    /// GET captions?Language=..: arayüz metinleri (caption seti). Sürüm gönderilmez; set her açılışta okunur.
    function GetCaptions(const ALanguage: string): string;
    /// GET v1/meta/entities/{AEntity}: liste ve kayıt yordamlarının parametreleri.
    function EntityMetadata(const AEntity: string): string;
    /// GET v1/entities/{AEntity}/{AID}?Language=..: {"item":{...}}; kayıt yoksa 404.
    function EntityItem(const AEntity: string; AID: Integer; const ALanguage: string): string;
    /// AID = 0 ise POST (yeni), değilse PUT (değişiklik). Sunucunun döndürdüğü kayıt numarası.
    function EntitySave(const AEntity: string; AID: Integer; const ABodyJson: string): Integer;
    /// DELETE v1/entities/{AEntity}/{AID}: kaydı silinmiş işaretler.
    procedure EntityDelete(const AEntity: string; AID: Integer);
    property BaseUrl: string read FBaseUrl write SetBaseUrl;
    property Session: TMobileSession read FSession;
  end;

implementation

uses
  System.Classes,
  System.DateUtils,
  System.Diagnostics,
  System.Net.HttpClient,
  System.NetEncoding,
  System.JSON,
  uJsonHelper,
  uMobileLog,
  uMobileTokenStore;

const
  C_CLIENT_TYPE_MOBILE  = 3;
  C_CONNECT_TIMEOUT_MS  = 8000;
  C_RESPONSE_TIMEOUT_MS = 30000;
  C_HTTP_UNAUTHORIZED   = 401;
  C_REFRESH_MARGIN_SEC  = 30;
  C_METHOD_GET          = 'GET';
  C_METHOD_POST         = 'POST';
  C_METHOD_PUT          = 'PUT';
  C_METHOD_DELETE       = 'DELETE';
  C_PATH_ENTITIES       = 'v1/entities/';
  C_MSG_UNREACHABLE     = 'Cannot reach the server. Check the server address and your connection.';
  C_MSG_NO_SESSION      = 'Your session has ended. Please sign in again.';
  C_MSG_BAD_RESPONSE    = 'Unexpected response from the server.';
  C_MSG_REJECTED        = 'The server rejected the request (HTTP %d).';

{ EMobileApiError }

constructor EMobileApiError.Create(AStatusCode: Integer; const AMessage: string);
begin
  inherited Create(AMessage);
  FStatusCode := AStatusCode;
end;

{ THVMobileApiClient }

constructor THVMobileApiClient.Create(const ABaseUrl: string);
begin
  inherited Create;
  FRefreshLock := TObject.Create;
  FDeviceName  := ReadDeviceName;
  SetBaseUrl(ABaseUrl);
end;

destructor THVMobileApiClient.Destroy;
begin
  FRefreshLock.Free;
  inherited;
end;

class function THVMobileApiClient.ReadDeviceName: string;
begin
  // Oturum listesinde cihazı ayırt etmek için, ör. "Mobile - Android 14.0".
  case TOSVersion.Platform of
    TOSVersion.TPlatform.pfAndroid:
      Result := 'Android';
    TOSVersion.TPlatform.pfiOS:
      Result := 'iOS';
    TOSVersion.TPlatform.pfWindows:
      Result := 'Windows';
    TOSVersion.TPlatform.pfMacOS:
      Result := 'macOS';
  else
    Result := 'Device';
  end;
  Result := Format('Mobile - %s %d.%d', [Result, TOSVersion.Major, TOSVersion.Minor]);
end;

procedure THVMobileApiClient.SetBaseUrl(const AValue: string);
begin
  FBaseUrl := Trim(AValue);
  if (FBaseUrl <> '') and not FBaseUrl.EndsWith('/') then
    FBaseUrl := FBaseUrl + '/';
end;

procedure THVMobileApiClient.ClearSession;
begin
  FSession   := Default(TMobileSession);
  FExpiresAt := 0;
  TMobileTokenStore.Clear;
end;

function THVMobileApiClient.Execute(const AMethod: string; const APath: string; const ABody: string;
  const AToken: string): string;
var
  LBody: TStringStream;
  LHttp: THTTPClient;
  LResponse: IHTTPResponse;
  LWatch: TStopwatch;
begin
  if FBaseUrl = '' then
    raise EMobileApiError.Create(0, C_MSG_UNREACHABLE);
  LWatch := TStopwatch.StartNew;
  LHttp  := THTTPClient.Create;
  try
    LHttp.ConnectionTimeout := C_CONNECT_TIMEOUT_MS;
    LHttp.ResponseTimeout   := C_RESPONSE_TIMEOUT_MS;
    LHttp.Accept            := 'application/json';
    LHttp.ContentType       := 'application/json';
    if AToken <> '' then
      LHttp.CustomHeaders['Authorization'] := 'Bearer ' + AToken;
    LBody := TStringStream.Create(ABody, TEncoding.UTF8);
    try
      try
        if AMethod = C_METHOD_GET then
          LResponse := LHttp.Get(FBaseUrl + APath)
        else if AMethod = C_METHOD_PUT then
          LResponse := LHttp.Put(FBaseUrl + APath, LBody)
        else if AMethod = C_METHOD_DELETE then
          LResponse := LHttp.Delete(FBaseUrl + APath)
        else
          LResponse := LHttp.Post(FBaseUrl + APath, LBody);
      except
        on E: Exception do
        begin
          // Adres, ağ ya da zaman aşımı; ayrıntı yalnızca loga.
          TMobileLog.Error(Format('%s %s connection error: %s: %s', [AMethod, APath, E.ClassName, E.Message]));
          raise EMobileApiError.Create(0, C_MSG_UNREACHABLE);
        end;
      end;
    finally
      LBody.Free;
    end;
    Result := LResponse.ContentAsString(TEncoding.UTF8);
    // Gövde ve token loglanmaz.
    TMobileLog.Info(Format('%s %s -> %d (%d ms)',
      [AMethod, APath, LResponse.StatusCode, LWatch.ElapsedMilliseconds]));
    if (LResponse.StatusCode div 100) <> 2 then
      raise EMobileApiError.Create(LResponse.StatusCode,
        TMobileApiJson.ErrorMessage(Result, Format(C_MSG_REJECTED, [LResponse.StatusCode])));
  finally
    LHttp.Free;
  end;
end;

procedure THVMobileApiClient.ApplySession(const AContent: string);
var
  LSession: TMobileSession;
begin
  if not TMobileApiJson.TryParseSession(AContent, LSession) then
    raise EMobileApiError.Create(0, C_MSG_BAD_RESPONSE);
  FSession   := LSession;
  FExpiresAt := IncSecond(Now, LSession.ExpiresIn);
  // Refresh token her yenilemede değişir; saklanan değer de güncellenir.
  if FRemember then
    TMobileTokenStore.Save(FSession.RefreshToken)
  else
    TMobileTokenStore.Clear;
end;

procedure THVMobileApiClient.Login(const AUserName: string; const APassword: string; ARemember: Boolean);
begin
  FRemember := ARemember;
  ApplySession(Execute(C_METHOD_POST, 'auth/login',
    TMobileApiJson.LoginBody(AUserName, APassword, C_CLIENT_TYPE_MOBILE, FDeviceName), ''));
  TMobileLog.Info(Format('Signed in. UsersID=%d', [FSession.UsersID]));
end;

procedure THVMobileApiClient.Refresh;
begin
  if FSession.RefreshToken = '' then
    raise EMobileApiError.Create(C_HTTP_UNAUTHORIZED, C_MSG_NO_SESSION);
  try
    ApplySession(Execute(C_METHOD_POST, 'auth/refresh', TMobileApiJson.RefreshBody(FSession.RefreshToken), ''));
  except
    on E: EMobileApiError do
    begin
      if E.StatusCode = C_HTTP_UNAUTHORIZED then
        ClearSession;
      raise;
    end;
  end;
end;

procedure THVMobileApiClient.EnsureFreshToken;
begin
  TMonitor.Enter(FRefreshLock);
  try
    if Now > IncSecond(FExpiresAt, -C_REFRESH_MARGIN_SEC) then
      Refresh;
  finally
    TMonitor.Exit(FRefreshLock);
  end;
end;

function THVMobileApiClient.ResumeSession: Boolean;
begin
  FSession              := Default(TMobileSession);
  FSession.RefreshToken := TMobileTokenStore.Load;
  Result                := False;
  if FSession.RefreshToken <> '' then
  begin
    FRemember := True;
    try
      Refresh;
      Result := True;
    except
      on E: EMobileApiError do
      begin
        if E.StatusCode = 0 then
          raise;
        TMobileLog.Info('Stored session could not be resumed: ' + E.Message);
      end;
    end;
  end;
end;

function THVMobileApiClient.SendAuthorized(const AMethod: string; const APath: string; const ABody: string): string;
var
  LToken: string;
begin
  if not FSession.IsAuthenticated then
    raise EMobileApiError.Create(C_HTTP_UNAUTHORIZED, C_MSG_NO_SESSION);
  EnsureFreshToken;
  LToken := FSession.AccessToken;
  try
    Result := Execute(AMethod, APath, ABody, LToken);
  except
    on E: EMobileApiError do
    begin
      if E.StatusCode <> C_HTTP_UNAUTHORIZED then
        raise;
      // Token sunucuda geçersiz sayıldı (ör. saat farkı): bir kez yenile ve tekrarla.
      // Başka thread bu arada yenilediyse yeni token'la yalnızca tekrarlanır.
      TMonitor.Enter(FRefreshLock);
      try
        if FSession.AccessToken = LToken then
          Refresh;
      finally
        TMonitor.Exit(FRefreshLock);
      end;
      Result := Execute(AMethod, APath, ABody, FSession.AccessToken);
    end;
  end;
end;

procedure THVMobileApiClient.Logout;
var
  LRefresh: string;
begin
  LRefresh := FSession.RefreshToken;
  ClearSession;
  if LRefresh <> '' then
  begin
    try
      Execute(C_METHOD_POST, 'auth/logout', TMobileApiJson.RefreshBody(LRefresh), '');
    except
      // Yerel oturum kapandı; sunucudaki kayıt süresi dolunca düşer.
      on E: EMobileApiError do
        TMobileLog.Warn('Logout request failed: ' + E.Message);
    end;
  end;
end;

function THVMobileApiClient.EntityList(const AEntity: string; const ABodyJson: string): string;
begin
  Result := SendAuthorized(C_METHOD_POST, 'v1/entities/' + TNetEncoding.URL.Encode(AEntity) + '/list', ABodyJson);
end;

function THVMobileApiClient.GetJson(const APath: string): string;
begin
  Result := SendAuthorized(C_METHOD_GET, APath, '');
end;

function THVMobileApiClient.GetCaptions(const ALanguage: string): string;
begin
  Result := SendAuthorized(C_METHOD_GET, 'captions?Language=' + TNetEncoding.URL.Encode(ALanguage) + '&Version=', '');
end;

function THVMobileApiClient.EntityMetadata(const AEntity: string): string;
begin
  Result := SendAuthorized(C_METHOD_GET, 'v1/meta/entities/' + TNetEncoding.URL.Encode(AEntity), '');
end;

function THVMobileApiClient.EntityItem(const AEntity: string; AID: Integer; const ALanguage: string): string;
begin
  Result := SendAuthorized(C_METHOD_GET, Format('%s%s/%d?Language=%s',
    [C_PATH_ENTITIES, TNetEncoding.URL.Encode(AEntity), AID, TNetEncoding.URL.Encode(ALanguage)]), '');
end;

function THVMobileApiClient.EntitySave(const AEntity: string; AID: Integer; const ABodyJson: string): Integer;
var
  LContent: string;
  LRoot: TJSONValue;
begin
  if AID > 0 then
    LContent := SendAuthorized(C_METHOD_PUT, Format('%s%s/%d', [C_PATH_ENTITIES, TNetEncoding.URL.Encode(AEntity),
      AID]), ABodyJson)
  else
    LContent := SendAuthorized(C_METHOD_POST, C_PATH_ENTITIES + TNetEncoding.URL.Encode(AEntity), ABodyJson);
  // Yanıt {"value": kayıt no} ya da yalnızca sayı; okunamazsa değişiklikte mevcut numara kalır.
  Result := AID;
  LRoot  := TJSONObject.ParseJSONValue(LContent);
  try
    if LRoot is TJSONNumber then
      Result := TJSONNumber(LRoot).AsInt
    else if LRoot is TJSONObject then
      Result := TJsonHelper.Int(TJSONObject(LRoot), 'value', AID);
  finally
    LRoot.Free;
  end;
end;

procedure THVMobileApiClient.EntityDelete(const AEntity: string; AID: Integer);
begin
  SendAuthorized(C_METHOD_DELETE, Format('%s%s/%d', [C_PATH_ENTITIES, TNetEncoding.URL.Encode(AEntity), AID]), '');
end;

end.
