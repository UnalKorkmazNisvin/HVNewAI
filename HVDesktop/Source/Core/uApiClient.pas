unit uApiClient;

interface

uses
  System.NetConsts,
  System.SysUtils,
  System.Generics.Collections,
  System.JSON;

type
  /// API'den dönen hata. StatusCode 0 ise sunucuya ulaşılamamıştır.
  EApiError = class(Exception)
  strict private
    FStatusCode: Integer;
  public
    constructor Create(AStatusCode: Integer; const AMessage: string);
    property StatusCode: Integer read FStatusCode;
  end;

  TApiSession = record
    AccessToken: string;
    RefreshToken: string;
    ExpiresAt: TDateTime;
    UsersID: Integer;
    LoginName: string;
    FullName: string;
    UserType: Integer;
    LevelID: Integer;
    LanguageCode: string;
    MustChangePassword: Boolean;
    function IsAuthenticated: Boolean;
  end;

  TApiRequest = record
    Method: string;
    Path: string;
    Body: string;
    Token: string;
    /// Yanıt zaman aşımı (ms); 0 = varsayılan (C_RESPONSE_TIMEOUT_MS).
    TimeoutMs: Integer;
    /// İkili gövde (ör. dosya yükleme). Doluysa Body yerine application/octet-stream olarak gönderilir.
    Data: TBytes;
  end;

  /// HVApiServer istemcisi. Parola yalnızca Login çağrısında, hash'lenmeden ve yalnızca
  /// istek gövdesinde gönderilir; bellekte ya da diskte tutulmaz.
  /// Aynı anda tek çağrı yapılmalıdır (formlar meşgulken düğmeleri kapatır).
  /// İstisna: token yenilemesi kilitlidir (FRefreshLock). Birden çok arka plan isteği (ör. sohbet ekranı ve
  /// okunmamış sayacı) aynı anda yenileme isterse sunucuya tek yenileme gider; refresh token her yenilemede
  /// değiştiği için ikinci yenileme 401 alır ve oturumu kapatırdı.
  THVApiClient = class
  strict private
    FBaseUrl: string;
    FRefreshLock: TObject;
    FRemember: Boolean;
    FSession: TApiSession;
    FTerminalName: string;
    function BuildUrl(const APath: string): string;
    function Execute(const ARequest: TApiRequest): string;
    function ExecuteBytes(const ARequest: TApiRequest): TBytes;
    function ExtractError(const AContent: string; AStatusCode: Integer): string;
    function SendAuthorized(const AMethod: string; const APath: string; const ABody: string = '';
      ATimeoutMs: Integer = 0): string;
    function SendAuthorizedBytes(const ARequest: TApiRequest): TBytes;
    procedure ApplyLoginResponse(const AContent: string);
    procedure ClearSession;
    procedure SetBaseUrl(const AValue: string);
  public
    constructor Create(const ABaseUrl: string);
    destructor Destroy; override;
    /// Sunucunun parola kuralı iletisini (uApiPasswordPolicy) kullanıcının diline çevirir; başka metin olduğu gibi
    /// döner.
    class function PasswordRuleText(const AMessage: string): string; static;
    /// Access token'ın süresi dolmak üzereyse (C_REFRESH_MARGIN_SEC) yeniler; başka bir thread aynı anda
    /// yenilediyse ikinci kez yenilemez. Anlık bağlantı (uRealtimeClient) token'ı tazelemek için çağırır.
    procedure EnsureFreshToken(AMarginSeconds: Integer = 0);
    procedure Login(const AUserName: string; const APassword: string; ARemember: Boolean);
    /// Saklanan refresh token ile oturumu sürdürür. Token yoksa ya da geçersizse False döner.
    function ResumeSession: Boolean;
    procedure Refresh;
    procedure Logout;
    procedure LogoutAll;
    /// Oturum açan kullanıcının parolasını değiştirir. Sunucu kullanıcının tüm oturumlarını kapatır;
    /// çağıran ardından Logout ile yerel oturumu kapatıp yeniden giriş ister.
    procedure ChangePassword(const ACurrentPassword: string; const ANewPassword: string);
    /// Kullanıcı profilinden dilini değiştirdiğinde oturumdaki dil kodunu günceller.
    procedure SetSessionLanguage(const ALanguageCode: string);
    function Me: string;
    function Health: string;
    /// Kullanıcının dili için caption setini (ham JSON) döndürür. AKnownVersion eldeki setin sürümüdür;
    /// sunucudaki sürüm aynıysa içerik yerine "unchanged" yanıtı gelir. Bkz. uCaptionSync.
    function GetCaptions(const ALanguage: string; const AKnownVersion: string): string;
    /// Bir caption kaydını günceller. ABodyJson: {CaptionID, Language, NameEN, NameUser, HintEN, HintUser, IconID, Level}
    /// Tek caption kaydını tüm alanlarıyla (ham JSON) döndürür; giriş formu kullanır.
    function GetCaption(ACaptionID: Integer; const ALanguage: string): string;
    /// Oturum açan kullanıcının yetkilerini (ham JSON) döndürür. Bkz. uUserGrants.
    function GetGrants: string;
    /// Ekran tanımları (GET v1/meta/screens; ham JSON). Bkz. TScreenDefs.LoadFromJson.
    function GetScreenDefs: string;
    /// Tanım tablolarının ortak uçları (sunucuda entities/...). AEntity: 'system', 'commons', ...
    /// AFilterJson liste yordamının süzgeçleridir, ör. {"Language":"TR","Type":1013}. Yanıt ham JSON'dur.
    function EntityList(const AEntity: string; const AFilterJson: string): string;
    function EntityItem(const AEntity: string; AId: Integer; const ALanguage: string): string;
    /// AId = 0 ise yeni kayıt ekler; kaydın numarasını döndürür. ADataJson kaydın alanlarıdır.
    function EntitySave(const AEntity: string; AId: Integer; const ADataJson: string): Integer;
    procedure EntityDelete(const AEntity: string; AId: Integer);
    /// Seçilen kayıtların durumunu tek istekte değiştirir (POST entities/status; en çok 500 kayıt, AStatus 0 / 1).
    /// Ham JSON {"updated":n,"skipped":m} döner; yetkisi olmayan kayıt varsa hiçbiri değişmez (EApiError 403).
    function EntitySetStatus(const AEntity: string; const AIds: TArray<Integer>; AStatus: Integer): string;
    /// Otel dosyası yükler (POST hotelfiles/upload; gövde dosyanın kendisi, Base64 yok). FileID döner.
    function UploadHotelFile(AHotelID: Integer; const AFileName: string; const AFileDetail: string;
      AFileOrder: Integer; const AData: TBytes): Integer;
    /// Otel dosyasını indirir (GET hotelfiles/{FileID}/content).
    function DownloadHotelFile(AFileID: Integer): TBytes;
    /// Factsheet'e bağlı PDF'i yapay zekâya okutmaya başlar (POST factsheets/{FactsheetID}/extract); öneri kaydının
    /// numarasını döndürür. Okuma sunucuda sürer: durum hotelfactsheetproposals listesinden izlenir.
    function ExtractFactsheet(AFactsheetID: Integer; AFileID: Integer): Integer;
    /// Kaydın değişiklik geçmişi (POST entities/history; ham JSON {"items":[...],"total":n}). Kayıt okunamıyorsa
    /// (yetki ya da silinmiş) EApiError 404.
    function EntityHistory(const AEntity: string; AId: Integer; const ALanguage: string): string;
    /// Rezervasyon kartı (GET bookings/{Id}; ham JSON). Pasaport, telefon ve doğum tarihi kartta yoktur.
    function GetBooking(ABookingID: Integer; const ALanguage: string): string;
    /// Misafirlerin bütün bilgileri; Update yetkisi ister ve okuyan sunucuda kaydedilir.
    function GetBookingGuests(ABookingID: Integer): string;
    /// Bugün iptal edilse kesilecek ceza: {"penalties":[...]}.
    function GetBookingCancelPreview(ABookingID: Integer): string;
    /// ABookingID = 0 ise yeni kayıt (POST), değilse değişiklik (PUT). ADocument: SaveBooking belgesi (Sql\130).
    /// Yanıt ham JSON'dur: numara, sürüm ve odaların uyarıları.
    function SaveBooking(ABookingID: Integer; const ADocument: string): string;
    /// İptal, geri açma, no-show ve kilit: POST bookings/{Id}/{AAction}.
    function BookingAction(ABookingID: Integer; const AAction: string; const ABody: string): string;
    /// Otel teyidi (Sql\134); ikisi de yalnızca kaydeder, otele bir şey göndermez. Gövdeler: uBookingConfirmations.
    function MarkBookingConfirmationsSent(const ABody: string): string;
    /// Maili gönderilemeyen ya da sonucu bilinmeyen istekleri yeniden sıraya koyar (bookings/confirmations/mail-again).
    function MailBookingConfirmationsAgain(const ABody: string): string;
    function AnswerBookingConfirmation(AConfirmationID: Integer; const ABody: string): string;
    /// Form listesini (başlık, ipucu, ikon; ham JSON) döndürür. Bkz. TLocalizer.LoadFormSet.
    function GetForms(const ALanguage: string): string;
    procedure UpdateCaption(const ABodyJson: string);
    /// Yeni caption kaydı ekler ve CaptionID değerini döndürür. Gövde UpdateCaption ile aynıdır; CaptionType zorunludur.
    function CreateCaption(const ABodyJson: string): Integer;
    /// Caption kaydını siler (sunucuda pasife alınır).
    procedure DeleteCaption(ACaptionID: Integer);
    /// Metni sunucudaki çeviri servisiyle çevirir. Servis yapılandırılmamışsa EApiError (StatusCode 501).
    function Translate(const AText: string; const AFromLanguage: string; const AToLanguage: string): string;
    /// Yapay zekâ asistanına soru sorar (POST ai/ask). Dönen değer yanıtın JSON metnidir:
    /// {"answer":"..","refused":false,"truncated":false,"model":"..","tools":[..],"usage":{..},"durationMs":n}.
    /// Yanıt birkaç model çağrısı sürebildiği için zaman aşımı uzundur; arka plan thread'inden çağrılır.
    function AskAssistant(const AQuestion: string; const ALanguage: string): string;
    property BaseUrl: string read FBaseUrl write SetBaseUrl;
    property Session: TApiSession read FSession;
    /// Bu makinenin adı. Oturum açılırken (Login / ResumeSession) bir kez okunur ve her istekte
    /// sunucuya gönderilir; sunucu kayıtların CreatedTerminal / UpdatedTerminal alanına yazar.
    /// Uygulama içinden TAppContext.TerminalName ile okunur.
    property TerminalName: string read FTerminalName;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.DateUtils,
  System.Diagnostics,
  System.Net.HttpClient,
  System.NetEncoding,
  System.Net.URLClient,
  uClientLog,
  uLocalizer,
  uTokenStore;

const
  C_CLIENT_TYPE_DESKTOP  = 1;
  C_CODE_DB_OUTDATED     = 'DatabaseOutdated';   // uApiErrorMapper
  C_REFERENCE            = 'Reference: ';
  C_PASSWORD_LENGTH      = 'The new password must be at least ';
  C_PASSWORD_WEAK        = 'The new password is too easy to guess';
  C_HEADER_CLIENT_TERMINAL = 'X-Client-Terminal';
  C_CONNECT_TIMEOUT_MS   = 8000;
  C_RESPONSE_TIMEOUT_MS  = 30000;
  C_AI_TIMEOUT_MS        = 300000;
  // Dosya yükleme / indirme (30 MB'a kadar) yavaş bağlantıda 30 sn'yi aşabilir.
  C_FILE_TIMEOUT_MS      = 120000;
  C_HTTP_UNAUTHORIZED    = 401;
  C_REFRESH_MARGIN_SEC   = 30;
  C_METHOD_GET           = 'GET';
  C_METHOD_POST          = 'POST';
  C_METHOD_PUT           = 'PUT';

function ReadTerminalName: string;
var
  LBuffer: array[0..MAX_COMPUTERNAME_LENGTH] of Char;
  LSize: DWORD;
begin
  LSize := Length(LBuffer);
  if GetComputerName(LBuffer, LSize) then
    SetString(Result, LBuffer, LSize)
  else
    Result := System.SysUtils.GetEnvironmentVariable('COMPUTERNAME');
end;

// XData üye adlarını Delphi'deki yazımıyla döndürür; istemci büyük/küçük harfe bağlı kalmaz.
function FindValue(AObject: TJSONObject; const AName: string): TJSONValue;
var
  LIndex: Integer;
begin
  Result := nil;
  for LIndex := 0 to AObject.Count - 1 do
  begin
    if (Result = nil) and SameText(AObject.Pairs[LIndex].JsonString.Value, AName) then
      Result := AObject.Pairs[LIndex].JsonValue;
  end;
end;

function ReadStr(AObject: TJSONObject; const AName: string): string;
var
  LValue: TJSONValue;
begin
  LValue := FindValue(AObject, AName);
  if (LValue = nil) or (LValue is TJSONNull) then
    Exit('');
  Result := LValue.Value;
end;

function ReadInt(AObject: TJSONObject; const AName: string): Integer;
begin
  Result := StrToIntDef(ReadStr(AObject, AName), 0);
end;

function PrettyJson(const AContent: string): string;
var
  LJson: TJSONValue;
begin
  LJson := TJSONObject.ParseJSONValue(AContent);
  if LJson = nil then
    Exit(AContent);
  try
    Result := LJson.Format(2);
  finally
    LJson.Free;
  end;
end;

{ EApiError }

constructor EApiError.Create(AStatusCode: Integer; const AMessage: string);
begin
  inherited Create(AMessage);
  FStatusCode := AStatusCode;
end;

{ TApiSession }

function TApiSession.IsAuthenticated: Boolean;
begin
  Result := (AccessToken <> '') and (RefreshToken <> '');
end;

{ THVApiClient }

constructor THVApiClient.Create(const ABaseUrl: string);
begin
  inherited Create;
  FRefreshLock := TObject.Create;
  SetBaseUrl(ABaseUrl);
end;

destructor THVApiClient.Destroy;
begin
  FRefreshLock.Free;
  inherited;
end;

procedure THVApiClient.EnsureFreshToken(AMarginSeconds: Integer);
begin
  if not FSession.IsAuthenticated then
    raise EApiError.Create(C_HTTP_UNAUTHORIZED, TLocalizer.Text('Api.NoSession', 'No session; please sign in again'));
  if AMarginSeconds < C_REFRESH_MARGIN_SEC then
    AMarginSeconds := C_REFRESH_MARGIN_SEC;
  TMonitor.Enter(FRefreshLock);
  try
    if Now > IncSecond(FSession.ExpiresAt, -AMarginSeconds) then
      Refresh;
  finally
    TMonitor.Exit(FRefreshLock);
  end;
end;

procedure THVApiClient.SetBaseUrl(const AValue: string);
begin
  FBaseUrl := Trim(AValue);
  if (FBaseUrl <> '') and not FBaseUrl.EndsWith('/') then
    FBaseUrl := FBaseUrl + '/';
end;

function THVApiClient.BuildUrl(const APath: string): string;
begin
  if FBaseUrl = '' then
    raise EApiError.Create(0, TLocalizer.Text('Api.NoServer', 'Server address is not set'));
  Result := FBaseUrl + APath;
end;

procedure THVApiClient.ClearSession;
begin
  FSession := Default(TApiSession);
  TTokenStore.Clear;
end;

class function THVApiClient.PasswordRuleText(const AMessage: string): string;
begin
  Result := AMessage;
  if AMessage.StartsWith(C_PASSWORD_LENGTH) then
    Result := Format(TLocalizer.Text('Api.PasswordLength', 'The new password must have at least %s characters.'),
      [AMessage.Substring(Length(C_PASSWORD_LENGTH)).Split([' '])[0]])
  else if AMessage.StartsWith(C_PASSWORD_WEAK) then
    Result := TLocalizer.Text('Api.PasswordWeak',
      'The new password is too easy to guess. Do not use names, the company name, common words or number sequences.');
end;

function THVApiClient.ExtractError(const AContent: string; AStatusCode: Integer): string;
var
  LCaptionID: Integer;
  LError: TJSONValue;
  LJson: TJSONValue;
begin
  Result := '';
  LJson  := TJSONObject.ParseJSONValue(AContent);
  try
    if LJson is TJSONObject then
    begin
      LError := FindValue(TJSONObject(LJson), 'error');
      if LError is TJSONObject then
      begin
        Result := ReadStr(TJSONObject(LError), 'message');
        // Sunucu iş hatalarında "code" alanında mesajın CaptionID değerini gönderir (CaptionType 1005);
        // mesaj kullanıcının dilinde gösterilir. Karşılığı yoksa sunucunun İngilizce metni kalır.
        LCaptionID := StrToIntDef(ReadStr(TJSONObject(LError), 'code'), 0);
        if LCaptionID > 0 then
          Result := TLocalizer.Message(LCaptionID, Result)
        else if ReadStr(TJSONObject(LError), 'code') = C_CODE_DB_OUTDATED then
          Result := Format(TLocalizer.Text('Api.DatabaseOutdated',
            'The server database is not up to date: an SQL script may not have been run. Reference: %s'),
            [Copy(Result, Pos(C_REFERENCE, Result) + Length(C_REFERENCE), MaxInt)])
        else
          Result := PasswordRuleText(Result);
      end;
    end;
  finally
    LJson.Free;
  end;
  if Result = '' then
    Result := Format(TLocalizer.Text('Api.Rejected', 'The server rejected the request (HTTP %d)'), [AStatusCode]);
end;

function THVApiClient.Execute(const ARequest: TApiRequest): string;
begin
  Result := TEncoding.UTF8.GetString(ExecuteBytes(ARequest));
end;

// İstek gövdesi Body (JSON metni) ya da Data (ikili); yanıt ham baytlar. 2xx dışı yanıt EApiError olur.
function THVApiClient.ExecuteBytes(const ARequest: TApiRequest): TBytes;
var
  LBody: TStream;
  LHttp: THTTPClient;
  LResponse: IHTTPResponse;
  LWatch: TStopwatch;
begin
  LWatch := TStopwatch.StartNew;
  LHttp  := THTTPClient.Create;
  try
    LHttp.ConnectionTimeout := C_CONNECT_TIMEOUT_MS;
    if ARequest.TimeoutMs > 0 then
      LHttp.ResponseTimeout := ARequest.TimeoutMs
    else
      LHttp.ResponseTimeout := C_RESPONSE_TIMEOUT_MS;
    LHttp.Accept            := 'application/json';
    LHttp.ContentType       := 'application/json';
    if Length(ARequest.Data) > 0 then
      LHttp.ContentType := 'application/octet-stream';
    if FTerminalName <> '' then
      LHttp.CustomHeaders[C_HEADER_CLIENT_TERMINAL] := FTerminalName;
    if ARequest.Token <> '' then
      LHttp.CustomHeaders['Authorization'] := 'Bearer ' + ARequest.Token;
    if Length(ARequest.Data) > 0 then
      LBody := TBytesStream.Create(ARequest.Data)
    else
      LBody := TStringStream.Create(ARequest.Body, TEncoding.UTF8);
    try
      try
        if ARequest.Method = C_METHOD_GET then
          LResponse := LHttp.Get(BuildUrl(ARequest.Path))
        else if ARequest.Method = C_METHOD_PUT then
          LResponse := LHttp.Put(BuildUrl(ARequest.Path), LBody)
        else
          LResponse := LHttp.Post(BuildUrl(ARequest.Path), LBody);
      except
        on E: EApiError do
          raise;
        on E: Exception do
        begin
          TClientLog.Error(Format('%s %s connection error: %s', [ARequest.Method, ARequest.Path, E.Message]));
          raise EApiError.Create(0,
            TLocalizer.Text('Api.Unreachable', 'Cannot reach the server. Check the address and your network connection.'));
        end;
      end;
    finally
      LBody.Free;
    end;
    // Yanıt akışı LResponse'undur; serbest bırakılmaz.
    SetLength(Result, LResponse.ContentStream.Size);
    if Length(Result) > 0 then
    begin
      LResponse.ContentStream.Position := 0;
      LResponse.ContentStream.ReadBuffer(Result[0], Length(Result));
    end;
    TClientLog.Info(Format('%s %s -> %d (%d ms)',
      [ARequest.Method, ARequest.Path, LResponse.StatusCode, LWatch.ElapsedMilliseconds]));
    if (LResponse.StatusCode div 100) <> 2 then
      raise EApiError.Create(LResponse.StatusCode,
        ExtractError(TEncoding.UTF8.GetString(Result), LResponse.StatusCode));
  finally
    LHttp.Free;
  end;
end;

procedure THVApiClient.ApplyLoginResponse(const AContent: string);
var
  LJson: TJSONValue;
  LRoot: TJSONObject;
begin
  LJson := TJSONObject.ParseJSONValue(AContent);
  try
    if not (LJson is TJSONObject) then
      raise EApiError.Create(0, TLocalizer.Text('Api.BadResponse', 'Unexpected response from the server'));
    LRoot := TJSONObject(LJson);
    // Bazı XData sürümleri sonucu {"value": {...}} içinde döndürür.
    if FindValue(LRoot, 'value') is TJSONObject then
      LRoot := TJSONObject(FindValue(LRoot, 'value'));
    FSession.AccessToken        := ReadStr(LRoot, 'AccessToken');
    FSession.RefreshToken       := ReadStr(LRoot, 'RefreshToken');
    FSession.ExpiresAt          := IncSecond(Now, ReadInt(LRoot, 'ExpiresIn'));
    FSession.UsersID            := ReadInt(LRoot, 'UsersID');
    FSession.LoginName          := ReadStr(LRoot, 'LoginName');
    FSession.FullName           := ReadStr(LRoot, 'FullName');
    FSession.UserType           := ReadInt(LRoot, 'UserType');
    FSession.LevelID            := ReadInt(LRoot, 'LevelID');
    FSession.LanguageCode       := ReadStr(LRoot, 'LanguageCode');
    FSession.MustChangePassword := SameText(ReadStr(LRoot, 'MustChangePassword'), 'true');
  finally
    LJson.Free;
  end;
  if not FSession.IsAuthenticated then
    raise EApiError.Create(0, TLocalizer.Text('Api.NoToken', 'No token found in the server response'));
  // Refresh token her yenilemede değişir; saklanan değer de güncellenmelidir.
  if FRemember then
    TTokenStore.Save(FSession.RefreshToken)
  else
    TTokenStore.Clear;
end;

procedure THVApiClient.Login(const AUserName: string; const APassword: string; ARemember: Boolean);
var
  LBody: TJSONObject;
  LRequest: TApiRequest;
begin
  FTerminalName   := ReadTerminalName;
  LRequest        := Default(TApiRequest);
  LRequest.Method := C_METHOD_POST;
  LRequest.Path   := 'auth/login';
  LBody           := TJSONObject.Create;
  try
    LBody.AddPair('UserName', AUserName);
    LBody.AddPair('Password', APassword);
    LBody.AddPair('ClientType', TJSONNumber.Create(C_CLIENT_TYPE_DESKTOP));
    LBody.AddPair('DeviceName', FTerminalName);
    LRequest.Body := LBody.ToJSON;
  finally
    LBody.Free;
  end;
  FRemember := ARemember;
  ApplyLoginResponse(Execute(LRequest));
end;

procedure THVApiClient.Refresh;
var
  LBody: TJSONObject;
  LRequest: TApiRequest;
begin
  if FSession.RefreshToken = '' then
    raise EApiError.Create(C_HTTP_UNAUTHORIZED, TLocalizer.Text('Api.NoSession', 'No session; please sign in again'));
  LRequest        := Default(TApiRequest);
  LRequest.Method := C_METHOD_POST;
  LRequest.Path   := 'auth/refresh';
  LBody           := TJSONObject.Create;
  try
    LBody.AddPair('RefreshToken', FSession.RefreshToken);
    LRequest.Body := LBody.ToJSON;
  finally
    LBody.Free;
  end;
  try
    ApplyLoginResponse(Execute(LRequest));
  except
    on E: EApiError do
    begin
      // Sunucu oturumu reddettiyse yerel oturum da silinir; bağlantı hatasında korunur.
      if E.StatusCode = C_HTTP_UNAUTHORIZED then
        ClearSession;
      raise;
    end;
  end;
end;

function THVApiClient.ResumeSession: Boolean;
begin
  Result                := False;
  FTerminalName         := ReadTerminalName;
  FSession              := Default(TApiSession);
  FSession.RefreshToken := TTokenStore.Load;
  if FSession.RefreshToken = '' then
    Exit;
  FRemember := True;
  try
    Refresh;
    Result := True;
  except
    on E: EApiError do
      TClientLog.Info('Stored session could not be resumed: ' + E.Message);
  end;
  if not Result then
    FSession := Default(TApiSession);
end;

function THVApiClient.SendAuthorized(const AMethod: string; const APath: string; const ABody: string;
  ATimeoutMs: Integer): string;
var
  LRequest: TApiRequest;
begin
  LRequest           := Default(TApiRequest);
  LRequest.Method    := AMethod;
  LRequest.Path      := APath;
  LRequest.Body      := ABody;
  LRequest.TimeoutMs := ATimeoutMs;
  Result := TEncoding.UTF8.GetString(SendAuthorizedBytes(LRequest));
end;

// Token'ı ekler; 401 alınırsa token bir kez yenilenip istek tekrarlanır.
function THVApiClient.SendAuthorizedBytes(const ARequest: TApiRequest): TBytes;
var
  LRequest: TApiRequest;
  LRetry: Boolean;
begin
  if not FSession.IsAuthenticated then
    raise EApiError.Create(C_HTTP_UNAUTHORIZED, TLocalizer.Text('Api.NoSession', 'No session; please sign in again'));
  // Süresi dolmak üzere olan access token istek öncesinde yenilenir.
  EnsureFreshToken;
  LRequest       := ARequest;
  LRequest.Token := FSession.AccessToken;
  LRetry         := False;
  try
    Result := ExecuteBytes(LRequest);
  except
    on E: EApiError do
    begin
      if E.StatusCode <> C_HTTP_UNAUTHORIZED then
        raise;
      LRetry := True;
    end;
  end;
  if LRetry then
  begin
    // Bu arada başka bir thread token'ı yenilediyse yeniden yenilenmez; yeni token ile denenir.
    TMonitor.Enter(FRefreshLock);
    try
      if FSession.AccessToken = LRequest.Token then
        Refresh;
    finally
      TMonitor.Exit(FRefreshLock);
    end;
    LRequest.Token := FSession.AccessToken;
    Result         := ExecuteBytes(LRequest);
  end;
end;

procedure THVApiClient.Logout;
var
  LBody: TJSONObject;
  LRequest: TApiRequest;
begin
  if FSession.RefreshToken = '' then
  begin
    ClearSession;
    Exit;
  end;
  LRequest        := Default(TApiRequest);
  LRequest.Method := C_METHOD_POST;
  LRequest.Path   := 'auth/logout';
  LBody           := TJSONObject.Create;
  try
    LBody.AddPair('RefreshToken', FSession.RefreshToken);
    LRequest.Body := LBody.ToJSON;
  finally
    LBody.Free;
  end;
  try
    try
      Execute(LRequest);
    except
      on E: EApiError do
        // Sunucuya ulaşılamasa da yerel oturum kapatılır; sunucudaki token süresi dolunca geçersiz olur.
        TClientLog.Error('Session could not be closed on the server: ' + E.Message);
    end;
  finally
    ClearSession;
  end;
end;

procedure THVApiClient.LogoutAll;
begin
  try
    SendAuthorized(C_METHOD_POST, 'auth/logout-all');
  finally
    ClearSession;
  end;
end;

// Yanlış parolada sunucu 401 döndürür. SendAuthorized 401'i "token süresi doldu" sayıp isteği
// yineleyeceği (ve hatalı deneme iki kez sayılacağı) için istek burada tek kez gönderilir.
procedure THVApiClient.ChangePassword(const ACurrentPassword: string; const ANewPassword: string);
var
  LBody: TJSONObject;
  LRequest: TApiRequest;
begin
  if not FSession.IsAuthenticated then
    raise EApiError.Create(C_HTTP_UNAUTHORIZED, TLocalizer.Text('Api.NoSession', 'No session; please sign in again'));
  if Now > IncSecond(FSession.ExpiresAt, -C_REFRESH_MARGIN_SEC) then
    Refresh;
  LRequest        := Default(TApiRequest);
  LRequest.Method := C_METHOD_POST;
  LRequest.Path   := 'auth/change-password';
  LRequest.Token  := FSession.AccessToken;
  LBody           := TJSONObject.Create;
  try
    LBody.AddPair('CurrentPassword', ACurrentPassword);
    LBody.AddPair('NewPassword', ANewPassword);
    LRequest.Body := LBody.ToJSON;
  finally
    LBody.Free;
  end;
  Execute(LRequest);
end;

procedure THVApiClient.SetSessionLanguage(const ALanguageCode: string);
begin
  FSession.LanguageCode := ALanguageCode;
end;

function THVApiClient.Me: string;
begin
  Result := PrettyJson(SendAuthorized(C_METHOD_GET, 'auth/me'));
end;

function THVApiClient.Health: string;
var
  LRequest: TApiRequest;
begin
  LRequest        := Default(TApiRequest);
  LRequest.Method := C_METHOD_GET;
  LRequest.Path   := 'health';
  Result          := PrettyJson(Execute(LRequest));
end;

function THVApiClient.GetCaptions(const ALanguage: string; const AKnownVersion: string): string;
begin
  Result := SendAuthorized(C_METHOD_GET, 'captions?Language=' + TNetEncoding.URL.Encode(ALanguage) +
    '&Version=' + TNetEncoding.URL.Encode(AKnownVersion));
end;

function THVApiClient.GetForms(const ALanguage: string): string;
begin
  Result := SendAuthorized(C_METHOD_GET, 'grants/forms?Language=' + TNetEncoding.URL.Encode(ALanguage));
end;

// entities uçlarının gövdesi: {"Entity": ..., "Id": ..., "Data": "<JSON metni>"}
function EntityBody(const AEntity: string; AId: Integer; const ADataJson: string): string;
var
  LBody: TJSONObject;
begin
  LBody := TJSONObject.Create;
  try
    LBody.AddPair('Entity', AEntity);
    LBody.AddPair('Id', TJSONNumber.Create(AId));
    LBody.AddPair('Data', ADataJson);
    Result := LBody.ToJSON;
  finally
    LBody.Free;
  end;
end;

function THVApiClient.EntityList(const AEntity: string; const AFilterJson: string): string;
begin
  Result := SendAuthorized(C_METHOD_POST, 'entities/list', EntityBody(AEntity, 0, AFilterJson));
end;

function THVApiClient.EntityItem(const AEntity: string; AId: Integer; const ALanguage: string): string;
var
  LData: TJSONObject;
begin
  LData := TJSONObject.Create;
  try
    LData.AddPair('Language', ALanguage);
    Result := SendAuthorized(C_METHOD_POST, 'entities/item', EntityBody(AEntity, AId, LData.ToJSON));
  finally
    LData.Free;
  end;
end;

function THVApiClient.EntityHistory(const AEntity: string; AId: Integer; const ALanguage: string): string;
var
  LData: TJSONObject;
begin
  LData := TJSONObject.Create;
  try
    LData.AddPair('Language', ALanguage);
    Result := SendAuthorized(C_METHOD_POST, 'entities/history', EntityBody(AEntity, AId, LData.ToJSON));
  finally
    LData.Free;
  end;
end;

function THVApiClient.GetBooking(ABookingID: Integer; const ALanguage: string): string;
begin
  Result := SendAuthorized(C_METHOD_GET, Format('bookings/%d?Language=%s', [ABookingID, ALanguage]));
end;

function THVApiClient.GetBookingGuests(ABookingID: Integer): string;
begin
  Result := SendAuthorized(C_METHOD_GET, Format('bookings/%d/guests', [ABookingID]));
end;

function THVApiClient.GetBookingCancelPreview(ABookingID: Integer): string;
begin
  Result := SendAuthorized(C_METHOD_GET, Format('bookings/%d/cancel-preview', [ABookingID]));
end;

function THVApiClient.SaveBooking(ABookingID: Integer; const ADocument: string): string;
begin
  if ABookingID = 0 then
    Result := SendAuthorized(C_METHOD_POST, 'bookings', ADocument)
  else
    Result := SendAuthorized(C_METHOD_PUT, Format('bookings/%d', [ABookingID]), ADocument);
end;

function THVApiClient.BookingAction(ABookingID: Integer; const AAction: string; const ABody: string): string;
begin
  Result := SendAuthorized(C_METHOD_POST, Format('bookings/%d/%s', [ABookingID, AAction]), ABody);
end;

function THVApiClient.MarkBookingConfirmationsSent(const ABody: string): string;
begin
  Result := SendAuthorized(C_METHOD_POST, 'bookings/confirmations/sent', ABody);
end;

function THVApiClient.MailBookingConfirmationsAgain(const ABody: string): string;
begin
  Result := SendAuthorized(C_METHOD_POST, 'bookings/confirmations/mail-again', ABody);
end;

function THVApiClient.AnswerBookingConfirmation(AConfirmationID: Integer; const ABody: string): string;
begin
  Result := SendAuthorized(C_METHOD_POST, Format('bookings/confirmations/%d/answer', [AConfirmationID]), ABody);
end;

function THVApiClient.EntitySave(const AEntity: string; AId: Integer; const ADataJson: string): Integer;
var
  LJson: TJSONValue;
  LResponse: string;
begin
  LResponse := SendAuthorized(C_METHOD_POST, 'entities/save', EntityBody(AEntity, AId, ADataJson));
  // XData basit değerleri {"value": ...} içinde döndürür.
  LJson := TJSONObject.ParseJSONValue(LResponse);
  try
    if LJson is TJSONObject then
      Result := ReadInt(TJSONObject(LJson), 'value')
    else
      Result := StrToIntDef(Trim(LResponse), 0);
  finally
    LJson.Free;
  end;
  if Result <= 0 then
    raise EApiError.Create(0, TLocalizer.Text('Api.BadResponse', 'Unexpected response from the server'));
end;

procedure THVApiClient.EntityDelete(const AEntity: string; AId: Integer);
begin
  SendAuthorized(C_METHOD_POST, 'entities/delete', EntityBody(AEntity, AId, ''));
end;

function THVApiClient.EntitySetStatus(const AEntity: string; const AIds: TArray<Integer>; AStatus: Integer): string;
var
  LData: TJSONObject;
  LId: Integer;
  LIds: TJSONArray;
begin
  LData := TJSONObject.Create;
  try
    LIds := TJSONArray.Create;
    LData.AddPair('Ids', LIds);
    for LId in AIds do
      LIds.Add(LId);
    LData.AddPair('Status', TJSONNumber.Create(AStatus));
    Result := SendAuthorized(C_METHOD_POST, 'entities/status', EntityBody(AEntity, 0, LData.ToJSON));
  finally
    LData.Free;
  end;
end;

// Tek sayı dönen uçların yanıtı. XData basit değerleri {"value": ...} içinde döndürür.
function ReadIdResponse(const AResponse: string): Integer;
var
  LJson: TJSONValue;
begin
  LJson := TJSONObject.ParseJSONValue(AResponse);
  try
    if LJson is TJSONObject then
      Result := ReadInt(TJSONObject(LJson), 'value')
    else
      Result := StrToIntDef(Trim(AResponse), 0);
  finally
    LJson.Free;
  end;
  if Result <= 0 then
    raise EApiError.Create(0, TLocalizer.Text('Api.BadResponse', 'Unexpected response from the server'));
end;

function THVApiClient.ExtractFactsheet(AFactsheetID: Integer; AFileID: Integer): Integer;
begin
  // Sunucu belgeyi veritabanından okuyup hemen döner; büyük dosyada yine de dosya süresi verilir.
  Result := ReadIdResponse(SendAuthorized(C_METHOD_POST, Format('factsheets/%d/extract?FileID=%d',
    [AFactsheetID, AFileID]), '', C_FILE_TIMEOUT_MS));
end;

function THVApiClient.UploadHotelFile(AHotelID: Integer; const AFileName: string; const AFileDetail: string;
  AFileOrder: Integer; const AData: TBytes): Integer;
var
  LRequest: TApiRequest;
begin
  LRequest           := Default(TApiRequest);
  LRequest.Method    := C_METHOD_POST;
  LRequest.Path      := Format('hotelfiles/upload?HotelID=%d&FileName=%s&FileDetail=%s&FileOrder=%d',
    [AHotelID, TNetEncoding.URL.EncodeQuery(AFileName), TNetEncoding.URL.EncodeQuery(AFileDetail), AFileOrder]);
  LRequest.Data      := AData;
  LRequest.TimeoutMs := C_FILE_TIMEOUT_MS;
  Result := ReadIdResponse(TEncoding.UTF8.GetString(SendAuthorizedBytes(LRequest)));
end;

function THVApiClient.DownloadHotelFile(AFileID: Integer): TBytes;
var
  LRequest: TApiRequest;
begin
  LRequest           := Default(TApiRequest);
  LRequest.Method    := C_METHOD_GET;
  LRequest.Path      := Format('hotelfiles/%d/content', [AFileID]);
  LRequest.TimeoutMs := C_FILE_TIMEOUT_MS;
  Result := SendAuthorizedBytes(LRequest);
end;

function THVApiClient.GetGrants: string;
begin
  Result := SendAuthorized(C_METHOD_GET, 'grants');
end;

function THVApiClient.GetScreenDefs: string;
begin
  Result := SendAuthorized(C_METHOD_GET, 'v1/meta/screens');
end;

function THVApiClient.GetCaption(ACaptionID: Integer; const ALanguage: string): string;
begin
  Result := SendAuthorized(C_METHOD_GET, Format('captions/item?CaptionID=%d&Language=%s',
    [ACaptionID, TNetEncoding.URL.Encode(ALanguage)]));
end;

procedure THVApiClient.UpdateCaption(const ABodyJson: string);
begin
  SendAuthorized(C_METHOD_POST, 'captions/update', ABodyJson);
end;

function THVApiClient.CreateCaption(const ABodyJson: string): Integer;
var
  LJson: TJSONValue;
  LResponse: string;
begin
  LResponse := SendAuthorized(C_METHOD_POST, 'captions/create', ABodyJson);
  // XData basit değerleri {"value": ...} içinde döndürür.
  LJson := TJSONObject.ParseJSONValue(LResponse);
  try
    if LJson is TJSONObject then
      Result := ReadInt(TJSONObject(LJson), 'value')
    else
      Result := StrToIntDef(Trim(LResponse), 0);
  finally
    LJson.Free;
  end;
  if Result <= 0 then
    raise EApiError.Create(0, TLocalizer.Text('Api.BadResponse', 'Unexpected response from the server'));
end;

procedure THVApiClient.DeleteCaption(ACaptionID: Integer);
begin
  SendAuthorized(C_METHOD_POST, 'captions/delete', Format('{"CaptionID":%d}', [ACaptionID]));
end;

function THVApiClient.Translate(const AText: string; const AFromLanguage: string;
  const AToLanguage: string): string;
var
  LBody: TJSONObject;
  LJson: TJSONValue;
  LResponse: string;
begin
  LBody := TJSONObject.Create;
  try
    LBody.AddPair('Text', AText);
    LBody.AddPair('FromLanguage', AFromLanguage);
    LBody.AddPair('ToLanguage', AToLanguage);
    LResponse := SendAuthorized(C_METHOD_POST, 'translate', LBody.ToJSON);
  finally
    LBody.Free;
  end;
  Result := '';
  LJson  := TJSONObject.ParseJSONValue(LResponse);
  try
    if LJson is TJSONObject then
      Result := ReadStr(TJSONObject(LJson), 'value');
  finally
    LJson.Free;
  end;
end;

function THVApiClient.AskAssistant(const AQuestion: string; const ALanguage: string): string;
var
  LBody: TJSONObject;
begin
  LBody := TJSONObject.Create;
  try
    LBody.AddPair('Question', AQuestion);
    LBody.AddPair('Language', ALanguage);
    Result := SendAuthorized(C_METHOD_POST, 'ai/ask', LBody.ToJSON, C_AI_TIMEOUT_MS);
  finally
    LBody.Free;
  end;
end;

end.
