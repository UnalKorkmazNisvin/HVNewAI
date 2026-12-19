unit TestAuthFlow;

interface

uses
  System.JSON,
  System.Net.HttpClient,
  DUnitX.TestFramework;

type
  /// Auth akışı entegrasyon testi (İ12): çalışan HVApiServer'a HTTP ile gider; giriş, korumalı uç, refresh token
  /// dönüşü, kullanılmış token'ın yeniden gelmesi (oturum zinciri iptali) ve çıkış. Ayarlar ortam değişkenlerinden:
  ///   HV_TEST_API=http://localhost:2301/hv/api/   (masaüstünün sunucu adresiyle aynı biçim)
  ///   HV_TEST_USER=<test kullanıcısı>   HV_TEST_PASSWORD=<parolası>
  /// Biri yoksa testler "geçti (atlandı)" olur. Test yalnızca auth kayıtları yazar (token, giriş denemesi); bir kez
  /// yanlış parola dener, ardından doğru girişle sayaç sıfırlanır. Kilitlenmeye yakın bir kullanıcıyla çalıştırılmaz.
  /// Masaüstünün kayıtlı oturumuna (TTokenStore) dokunmamak için THVApiClient kullanılmaz.
  [TestFixture]
  [Category('Integration')]
  TAuthFlowTests = class
  strict private
    var
      FBaseUrl: string;
      FHttp: THTTPClient;
      FPassword: string;
      FSkipReason: string;
      FUserName: string;
    function Send(const AMethod: string; const APath: string; const ABody: string; const AToken: string;
      out AContent: string): Integer;
    function Login(const APassword: string; out AResponse: TJSONObject): Integer;
    function Refresh(const ARefreshToken: string; out AResponse: TJSONObject): Integer;
    function SkipIfNotConfigured: Boolean;
  public
    [SetupFixture]
    procedure Configure;
    [TearDownFixture]
    procedure Release;
    [Test]
    procedure WrongPassword_Is401;
    [Test]
    procedure Login_ReturnsTokens_AndOpensProtectedEndpoint;
    [Test]
    procedure ProtectedEndpoint_WithoutToken_Is401;
    [Test]
    procedure Refresh_RotatesToken_ReuseRevokesWholeSession;
    [Test]
    procedure Logout_RevokesRefreshToken;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Net.URLClient;

const
  C_ENV_API      = 'HV_TEST_API';
  C_ENV_USER     = 'HV_TEST_USER';
  C_ENV_PASSWORD = 'HV_TEST_PASSWORD';
  C_HTTP_OK           = 200;
  C_HTTP_NO_CONTENT   = 204;
  C_HTTP_UNAUTHORIZED = 401;
  C_CLIENT_TYPE_DESKTOP = 1;
  C_TIMEOUT_MS   = 15000;
  C_WRONG_SUFFIX = '#wrong#';

procedure TAuthFlowTests.Configure;
begin
  FBaseUrl  := Trim(GetEnvironmentVariable(C_ENV_API));
  FUserName := GetEnvironmentVariable(C_ENV_USER);
  FPassword := GetEnvironmentVariable(C_ENV_PASSWORD);
  FHttp     := nil;
  if (FBaseUrl = '') or (FUserName = '') or (FPassword = '') then
  begin
    FSkipReason := C_ENV_API + ', ' + C_ENV_USER + ' or ' + C_ENV_PASSWORD + ' is not set; auth flow tests skipped.';
    WriteLn('[Integration] ' + FSkipReason);
    Exit;
  end;
  if not FBaseUrl.EndsWith('/') then
    FBaseUrl := FBaseUrl + '/';
  FHttp := THTTPClient.Create;
  FHttp.ConnectionTimeout := C_TIMEOUT_MS;
  FHttp.ResponseTimeout   := C_TIMEOUT_MS;
end;

procedure TAuthFlowTests.Release;
begin
  FHttp.Free;
end;

function TAuthFlowTests.SkipIfNotConfigured: Boolean;
begin
  Result := FHttp = nil;
  if Result then
    Assert.Pass(FSkipReason);
end;

function TAuthFlowTests.Send(const AMethod: string; const APath: string; const ABody: string; const AToken: string;
  out AContent: string): Integer;
var
  LBody: TStringStream;
  LHeaders: TNetHeaders;
  LResponse: IHTTPResponse;
begin
  LHeaders := [TNetHeader.Create('Content-Type', 'application/json')];
  if AToken <> '' then
    LHeaders := LHeaders + [TNetHeader.Create('Authorization', 'Bearer ' + AToken)];
  LBody := TStringStream.Create(ABody, TEncoding.UTF8);
  try
    if SameText(AMethod, 'GET') then
      LResponse := FHttp.Get(FBaseUrl + APath, nil, LHeaders)
    else
      LResponse := FHttp.Post(FBaseUrl + APath, LBody, nil, LHeaders);
  finally
    LBody.Free;
  end;
  AContent := LResponse.ContentAsString(TEncoding.UTF8);
  Result   := LResponse.StatusCode;
end;

function TAuthFlowTests.Login(const APassword: string; out AResponse: TJSONObject): Integer;
var
  LBody: TJSONObject;
  LContent: string;
begin
  LBody := TJSONObject.Create;
  try
    LBody.AddPair('UserName', FUserName);
    LBody.AddPair('Password', APassword);
    LBody.AddPair('ClientType', TJSONNumber.Create(C_CLIENT_TYPE_DESKTOP));
    LBody.AddPair('DeviceName', 'HVTests');
    Result := Send('POST', 'auth/login', LBody.ToJSON, '', LContent);
  finally
    LBody.Free;
  end;
  AResponse := nil;
  if Result = C_HTTP_OK then
    AResponse := TJSONObject.ParseJSONValue(LContent) as TJSONObject;
end;

function TAuthFlowTests.Refresh(const ARefreshToken: string; out AResponse: TJSONObject): Integer;
var
  LBody: TJSONObject;
  LContent: string;
begin
  LBody := TJSONObject.Create;
  try
    LBody.AddPair('RefreshToken', ARefreshToken);
    Result := Send('POST', 'auth/refresh', LBody.ToJSON, '', LContent);
  finally
    LBody.Free;
  end;
  AResponse := nil;
  if Result = C_HTTP_OK then
    AResponse := TJSONObject.ParseJSONValue(LContent) as TJSONObject;
end;

procedure TAuthFlowTests.WrongPassword_Is401;
var
  LResponse: TJSONObject;
begin
  if SkipIfNotConfigured then
    Exit;
  Assert.AreEqual(C_HTTP_UNAUTHORIZED, Login(FPassword + C_WRONG_SUFFIX, LResponse));
  LResponse.Free;
  // Başarılı giriş hatalı deneme sayacını sıfırlar; sonraki çalıştırmalarda kullanıcı kilitlenmez.
  Assert.AreEqual(C_HTTP_OK, Login(FPassword, LResponse), 'login after wrong password');
  LResponse.Free;
end;

procedure TAuthFlowTests.Login_ReturnsTokens_AndOpensProtectedEndpoint;
var
  LContent: string;
  LMe: TJSONValue;
  LResponse: TJSONObject;
begin
  if SkipIfNotConfigured then
    Exit;
  Assert.AreEqual(C_HTTP_OK, Login(FPassword, LResponse));
  try
    Assert.IsNotEmpty(LResponse.GetValue<string>('AccessToken'), 'AccessToken');
    Assert.IsNotEmpty(LResponse.GetValue<string>('RefreshToken'), 'RefreshToken');
    Assert.IsTrue(LResponse.GetValue<Integer>('ExpiresIn') > 0, 'ExpiresIn');
    Assert.AreEqual(C_HTTP_OK, Send('GET', 'auth/me', '', LResponse.GetValue<string>('AccessToken'), LContent),
      'auth/me');
    LMe := TJSONObject.ParseJSONValue(LContent);
    try
      Assert.AreEqual(LResponse.GetValue<Integer>('UsersID'), LMe.GetValue<Integer>('UsersID'), 'UsersID');
    finally
      LMe.Free;
    end;
  finally
    LResponse.Free;
  end;
end;

procedure TAuthFlowTests.ProtectedEndpoint_WithoutToken_Is401;
var
  LContent: string;
begin
  if SkipIfNotConfigured then
    Exit;
  Assert.AreEqual(C_HTTP_UNAUTHORIZED, Send('GET', 'auth/me', '', '', LContent), 'no token');
  Assert.AreEqual(C_HTTP_UNAUTHORIZED, Send('GET', 'auth/me', '', 'not-a-jwt', LContent), 'bad token');
end;

procedure TAuthFlowTests.Refresh_RotatesToken_ReuseRevokesWholeSession;
var
  LContent: string;
  LFirst: string;
  LLogin: TJSONObject;
  LReuse: TJSONObject;
  LRotated: TJSONObject;
  LSecond: string;
begin
  if SkipIfNotConfigured then
    Exit;
  Assert.AreEqual(C_HTTP_OK, Login(FPassword, LLogin));
  try
    LFirst := LLogin.GetValue<string>('RefreshToken');
  finally
    LLogin.Free;
  end;
  Assert.AreEqual(C_HTTP_OK, Refresh(LFirst, LRotated), 'refresh');
  try
    LSecond := LRotated.GetValue<string>('RefreshToken');
    Assert.AreNotEqual(LFirst, LSecond, 'refresh token must rotate');
    Assert.AreEqual(C_HTTP_OK, Send('GET', 'auth/me', '', LRotated.GetValue<string>('AccessToken'), LContent),
      'new access token');
  finally
    LRotated.Free;
  end;
  // Kullanılmış token'ın yeniden gelmesi: reddedilir ve aynı oturumun yeni token'ı da iptal olur.
  Assert.AreEqual(C_HTTP_UNAUTHORIZED, Refresh(LFirst, LReuse), 'reused token');
  LReuse.Free;
  Assert.AreEqual(C_HTTP_UNAUTHORIZED, Refresh(LSecond, LReuse), 'session revoked after reuse');
  LReuse.Free;
end;

procedure TAuthFlowTests.Logout_RevokesRefreshToken;
var
  LContent: string;
  LLogin: TJSONObject;
  LRefresh: string;
  LResponse: TJSONObject;
  LStatus: Integer;
begin
  if SkipIfNotConfigured then
    Exit;
  Assert.AreEqual(C_HTTP_OK, Login(FPassword, LLogin));
  try
    LRefresh := LLogin.GetValue<string>('RefreshToken');
  finally
    LLogin.Free;
  end;
  LStatus := Send('POST', 'auth/logout', Format('{"RefreshToken":"%s"}', [LRefresh]), '', LContent);
  Assert.IsTrue((LStatus = C_HTTP_OK) or (LStatus = C_HTTP_NO_CONTENT), 'logout status ' + IntToStr(LStatus));
  Assert.AreEqual(C_HTTP_UNAUTHORIZED, Refresh(LRefresh, LResponse), 'refresh after logout');
  LResponse.Free;
end;

initialization
  TDUnitX.RegisterTestFixture(TAuthFlowTests);

end.
