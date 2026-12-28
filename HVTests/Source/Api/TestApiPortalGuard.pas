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
    procedure Token_CarriesUserGroup;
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

procedure TApiPortalGuardTests.Token_CarriesUserGroup;
var
  LClaims: TApiJwtClaims;
  LPayload: TJSONValue;
  LToken: string;
begin
  LClaims                 := Default(TApiJwtClaims);
  LClaims.UsersID         := 4711;
  LClaims.UserGroup       := C_USER_GROUP_PORTAL;
  LClaims.LifetimeSeconds := 900;
  LToken   := TApiJwt.CreateToken(LClaims, TEncoding.UTF8.GetBytes(C_SECRET_TEXT));
  LPayload := TJSONObject.ParseJSONValue(TEncoding.UTF8.GetString(TApiCrypto.Base64UrlDecode(LToken.Split(['.'])[1])));
  try
    Assert.AreEqual<Integer>(C_USER_GROUP_PORTAL, LPayload.GetValue<Integer>(C_CLAIM_USER_GROUP));
  finally
    LPayload.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TApiPortalGuardTests);

end.
