unit TestApiPortalGuard;

interface

uses
  DUnitX.TestFramework;

type
  /// uApiPortalGuard: otel kullanıcısının token'ı hangi yollarda geçerli. Kullanıcı grubunun token'a yazılması da
  /// burada denenir (uApiJwt).
  [TestFixture]
  TApiPortalGuardTests = class
  public
    [Test]
    [TestCase('Production', 'https://+:443/HV/Api/,/hv/api/')]
    [TestCase('NoSlash', 'http://localhost:2301/hv/api,/hv/api/')]
    [TestCase('NoPath', 'http://localhost:2301,/')]
    procedure BasePathOf_TakesThePath(const ABaseUrl: string; const AExpected: string);
    [Test]
    [TestCase('Login', '/hv/api/auth/login')]
    [TestCase('Me', '/hv/api/hotel/me')]
    [TestCase('Case', '/HV/API/Hotel/confirmations/list')]
    [TestCase('Detail', '/hv/api/hotel/confirmations/15')]
    procedure PortalPaths_AreOpen(const APath: string);
    [Test]
    [TestCase('Entities', '/hv/api/v1/entities/bookings/list')]
    [TestCase('Old', '/hv/api/entities/list')]
    [TestCase('Bookings', '/hv/api/bookings/15')]
    [TestCase('Staff answer', '/hv/api/bookings/confirmations/15/answer')]
    [TestCase('Similar', '/hv/api/hotelfiles/15')]
    [TestCase('Realtime', '/hv/api/realtime/ticket')]
    [TestCase('Inside', '/hv/api/v1/hotel/me')]
    [TestCase('Dots', '/hv/api/hotel/../v1/meta/entities')]
    [TestCase('Encoded', '/hv/api/hotel/%2e%2e/v1/meta/entities')]
    [TestCase('Other base', '/other/hotel/me')]
    [TestCase('Root', '/hv/api/')]
    procedure InternalPaths_AreClosed(const APath: string);
    [Test]
    // yol, dış adres, oturum, grup, parola değişmeli, beklenen karar (gdPass, gdUnauthorized, gdPortalOnly, ...)
    [TestCase('staff inside', 'v1/entities/list,False,True,1031,False,0')]
    [TestCase('api user inside', 'v1/entities/list,False,True,1033,False,0')]
    [TestCase('anonymous inside', 'health,False,False,0,False,0')]
    [TestCase('hotel inside', 'v1/entities/list,False,True,1032,False,2')]
    [TestCase('hotel in the portal', 'hotel/me,True,True,1032,False,0')]
    [TestCase('hotel login outside', 'auth/login,True,False,0,False,0')]
    [TestCase('staff outside', 'hotel/me,True,True,1031,False,2')]
    [TestCase('internal path outside', 'swaggerui,True,False,0,False,2')]
    [TestCase('health outside', 'health,True,False,0,False,2')]
    [TestCase('token without group', 'v1/entities/list,False,True,0,False,1')]
    [TestCase('unknown group', 'hotel/me,False,True,1035,False,1')]
    [TestCase('must change, other', 'v1/entities/list,False,True,1031,True,3')]
    [TestCase('must change, hotel', 'hotel/me,False,True,1032,True,3')]
    [TestCase('must change, me', 'auth/me,False,True,1031,True,3')]
    [TestCase('must change, change', 'auth/change-password,False,True,1031,True,0')]
    [TestCase('must change, sign out', 'Auth/Logout-All,False,True,1031,True,0')]
    procedure Decide(const APath: string; AIsExternal: Boolean; AIsSignedIn: Boolean; AUserGroup: Integer;
      AMustChange: Boolean; AExpected: Integer);
    [Test]
    procedure Token_CarriesUserGroup;
    [Test]
    [TestCase('flagged', 'True')]
    [TestCase('not flagged', 'False')]
    procedure Token_CarriesMustChange(AMustChange: Boolean);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  uApiCrypto,
  uApiJwt,
  uApiPortalGuard;

const
  C_BASE_PATH   = '/hv/api/';
  C_SECRET_TEXT = 'unit-test-secret-0123456789abcdef-0123456789';

procedure TApiPortalGuardTests.BasePathOf_TakesThePath(const ABaseUrl: string; const AExpected: string);
begin
  Assert.AreEqual<string>(AExpected, TApiPortalGuardMiddleware.BasePathOf(ABaseUrl));
end;

procedure TApiPortalGuardTests.PortalPaths_AreOpen(const APath: string);
begin
  Assert.IsTrue(TApiPortalGuardMiddleware.IsPortalPath(APath, C_BASE_PATH), APath);
end;

procedure TApiPortalGuardTests.InternalPaths_AreClosed(const APath: string);
begin
  Assert.IsFalse(TApiPortalGuardMiddleware.IsPortalPath(APath, C_BASE_PATH), APath);
end;

procedure TApiPortalGuardTests.Decide(const APath: string; AIsExternal: Boolean; AIsSignedIn: Boolean;
  AUserGroup: Integer; AMustChange: Boolean; AExpected: Integer);
var
  LRequest: TApiGuardRequest;
begin
  LRequest.Path       := C_BASE_PATH + APath;
  LRequest.IsExternal := AIsExternal;
  LRequest.IsSignedIn := AIsSignedIn;
  LRequest.UserGroup  := AUserGroup;
  LRequest.MustChange := AMustChange;
  Assert.AreEqual<Integer>(AExpected, Ord(TApiPortalGuardMiddleware.Decide(LRequest, C_BASE_PATH)));
end;

/// Üretilen token'ın içeriği; çağıran serbest bırakır.
function PayloadOf(AMustChange: Boolean): TJSONValue;
var
  LClaims: TApiJwtClaims;
  LToken: string;
begin
  LClaims                 := Default(TApiJwtClaims);
  LClaims.UsersID         := 4711;
  LClaims.UserGroup       := C_USER_GROUP_PORTAL;
  LClaims.MustChange      := AMustChange;
  LClaims.LifetimeSeconds := 900;
  LToken := TApiJwt.CreateToken(LClaims, TEncoding.UTF8.GetBytes(C_SECRET_TEXT));
  Result := TJSONObject.ParseJSONValue(TEncoding.UTF8.GetString(TApiCrypto.Base64UrlDecode(LToken.Split(['.'])[1])));
end;

procedure TApiPortalGuardTests.Token_CarriesUserGroup;
var
  LPayload: TJSONValue;
begin
  LPayload := PayloadOf(False);
  try
    Assert.AreEqual<Integer>(C_USER_GROUP_PORTAL, LPayload.GetValue<Integer>(C_CLAIM_USER_GROUP));
  finally
    LPayload.Free;
  end;
end;

procedure TApiPortalGuardTests.Token_CarriesMustChange(AMustChange: Boolean);
var
  LPayload: TJSONValue;
begin
  LPayload := PayloadOf(AMustChange);
  try
    Assert.AreEqual<Boolean>(AMustChange, LPayload.FindValue(C_CLAIM_MUST_CHANGE) <> nil);
  finally
    LPayload.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TApiPortalGuardTests);

end.
