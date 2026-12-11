unit TestApiJwt;

interface

uses
  DUnitX.TestFramework;

type
  /// uApiJwt: token üretme ve WebSocket tarafında kullanılan TryReadToken doğrulaması.
  [TestFixture]
  TApiJwtTests = class
  public
    [Test]
    procedure CreateToken_ThenRead_ReturnsUser;
    [Test]
    procedure CreateToken_ShortSecret_Raises;
    [Test]
    procedure Read_WrongSecret_Fails;
    [Test]
    procedure Read_ShortSecret_Fails;
    [Test]
    procedure Read_Expired_Fails;
    [Test]
    procedure Read_TamperedPayload_Fails;
    [Test]
    procedure Read_AlgNone_Fails;
    [Test]
    procedure Read_WrongIssuer_Fails;
    [Test]
    procedure Read_Garbage_Fails;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  uApiConsts,
  uApiCrypto,
  uApiJwt;

const
  C_SECRET_TEXT = 'unit-test-secret-0123456789abcdef-0123456789';
  C_USERS_ID    = 4711;

function Secret: TBytes;
begin
  Result := TEncoding.UTF8.GetBytes(C_SECRET_TEXT);
end;

function Claims(ALifetimeSeconds: Integer = 900): TApiJwtClaims;
begin
  Result                 := Default(TApiJwtClaims);
  Result.UsersID         := C_USERS_ID;
  Result.LoginName       := 'test.user';
  Result.FullName        := 'Test User';
  Result.UserType        := 1;
  Result.LevelID         := 1;
  Result.SessionId       := 'session-1';
  Result.LifetimeSeconds := ALifetimeSeconds;
end;

// Elle imzalanmış token: başlık ve gövde istenen gibi, imza doğru anahtarla.
function SignedToken(const AHeader: string; const APayload: string): string;
var
  LInput: string;
begin
  LInput := TApiCrypto.Base64UrlEncode(TEncoding.UTF8.GetBytes(AHeader)) + '.' +
    TApiCrypto.Base64UrlEncode(TEncoding.UTF8.GetBytes(APayload));
  Result := LInput + '.' + TApiCrypto.Base64UrlEncode(TApiCrypto.HmacSha256(TEncoding.ASCII.GetBytes(LInput), Secret));
end;

function Payload(const AIssuer: string): string;
var
  LJson: TJSONObject;
begin
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('iss', AIssuer);
    LJson.AddPair('sub', IntToStr(C_USERS_ID));
    LJson.AddPair('exp', TJSONNumber.Create(TApiJwt.UnixNow + 600));
    Result := LJson.ToJSON;
  finally
    LJson.Free;
  end;
end;

procedure TApiJwtTests.CreateToken_ThenRead_ReturnsUser;
var
  LExpiresAt: Int64;
  LUsersID: Integer;
begin
  Assert.IsTrue(TApiJwt.TryReadToken(TApiJwt.CreateToken(Claims, Secret), Secret, LUsersID, LExpiresAt));
  Assert.AreEqual<Integer>(C_USERS_ID, LUsersID);
  Assert.IsTrue(LExpiresAt > TApiJwt.UnixNow);
  Assert.IsTrue(LExpiresAt <= TApiJwt.UnixNow + 900);
end;

procedure TApiJwtTests.CreateToken_ShortSecret_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      TApiJwt.CreateToken(Claims, TEncoding.UTF8.GetBytes('short'));
    end, EArgumentException);
end;

procedure TApiJwtTests.Read_WrongSecret_Fails;
var
  LExpiresAt: Int64;
  LUsersID: Integer;
begin
  Assert.IsFalse(TApiJwt.TryReadToken(TApiJwt.CreateToken(Claims, Secret),
    TEncoding.UTF8.GetBytes(C_SECRET_TEXT + '-other'), LUsersID, LExpiresAt));
  Assert.AreEqual<Integer>(0, LUsersID);
  Assert.AreEqual<Int64>(0, LExpiresAt);
end;

procedure TApiJwtTests.Read_ShortSecret_Fails;
var
  LExpiresAt: Int64;
  LUsersID: Integer;
begin
  Assert.IsFalse(TApiJwt.TryReadToken(TApiJwt.CreateToken(Claims, Secret), TEncoding.UTF8.GetBytes('short'),
    LUsersID, LExpiresAt));
end;

procedure TApiJwtTests.Read_Expired_Fails;
var
  LExpiresAt: Int64;
  LUsersID: Integer;
begin
  Assert.IsFalse(TApiJwt.TryReadToken(TApiJwt.CreateToken(Claims(-10), Secret), Secret, LUsersID, LExpiresAt));
  Assert.AreEqual<Integer>(0, LUsersID);
end;

procedure TApiJwtTests.Read_TamperedPayload_Fails;
var
  LExpiresAt: Int64;
  LParts: TArray<string>;
  LUsersID: Integer;
begin
  // Gövde başka kullanıcıyla değiştirilir, imza eski kalır.
  LParts    := TApiJwt.CreateToken(Claims, Secret).Split(['.']);
  LParts[1] := TApiCrypto.Base64UrlEncode(TEncoding.UTF8.GetBytes(
    '{"iss":"' + C_JWT_ISSUER + '","sub":"1","exp":' + IntToStr(TApiJwt.UnixNow + 600) + '}'));
  Assert.IsFalse(TApiJwt.TryReadToken(string.Join('.', LParts), Secret, LUsersID, LExpiresAt));
end;

procedure TApiJwtTests.Read_AlgNone_Fails;
var
  LExpiresAt: Int64;
  LUsersID: Integer;
begin
  Assert.IsFalse(TApiJwt.TryReadToken(SignedToken('{"alg":"none","typ":"JWT"}', Payload(C_JWT_ISSUER)), Secret,
    LUsersID, LExpiresAt));
  // Kontrol: aynı gövde HS256 başlığıyla geçerlidir.
  Assert.IsTrue(TApiJwt.TryReadToken(SignedToken('{"alg":"HS256","typ":"JWT"}', Payload(C_JWT_ISSUER)), Secret,
    LUsersID, LExpiresAt));
end;

procedure TApiJwtTests.Read_WrongIssuer_Fails;
var
  LExpiresAt: Int64;
  LUsersID: Integer;
begin
  Assert.IsFalse(TApiJwt.TryReadToken(SignedToken('{"alg":"HS256","typ":"JWT"}', Payload('other-issuer')), Secret,
    LUsersID, LExpiresAt));
end;

procedure TApiJwtTests.Read_Garbage_Fails;
var
  LExpiresAt: Int64;
  LUsersID: Integer;
begin
  Assert.IsFalse(TApiJwt.TryReadToken('', Secret, LUsersID, LExpiresAt));
  Assert.IsFalse(TApiJwt.TryReadToken('a.b', Secret, LUsersID, LExpiresAt));
  Assert.IsFalse(TApiJwt.TryReadToken('a.b.c.d', Secret, LUsersID, LExpiresAt));
  Assert.IsFalse(TApiJwt.TryReadToken('***.***.***', Secret, LUsersID, LExpiresAt));
end;

initialization
  TDUnitX.RegisterTestFixture(TApiJwtTests);

end.
