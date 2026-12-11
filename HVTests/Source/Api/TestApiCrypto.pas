unit TestApiCrypto;

interface

uses
  DUnitX.TestFramework;

type
  /// uApiCrypto: bilinen test vektörleri (FIPS 180-2, RFC 4231, RFC 7914) ve Base64Url.
  [TestFixture]
  TApiCryptoTests = class
  public
    [Test]
    procedure Sha256_KnownVector;
    [Test]
    procedure HmacSha256_Rfc4231Case2;
    [Test]
    procedure Pbkdf2Sha256_OneIteration;
    [Test]
    procedure Pbkdf2Sha256_4096Iterations;
    [Test]
    procedure Pbkdf2Sha256_EmptyPassword_Raises;
    [Test]
    procedure Pbkdf2Sha256_ZeroIterations_Raises;
    [Test]
    procedure ConstantTimeEquals_SameAndDifferent;
    [Test]
    procedure Base64Url_UsesUrlAlphabetWithoutPadding;
    [Test]
    procedure Base64Url_RoundTrip;
    [Test]
    procedure RandomBytes_LengthAndInvalid;
  end;

implementation

uses
  System.SysUtils,
  uApiCrypto;

function Bytes(const AText: string): TBytes;
begin
  Result := TEncoding.UTF8.GetBytes(AText);
end;

procedure TApiCryptoTests.Sha256_KnownVector;
begin
  Assert.AreEqual<string>('ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    TApiCrypto.BytesToHex(TApiCrypto.Sha256(Bytes('abc'))));
end;

procedure TApiCryptoTests.HmacSha256_Rfc4231Case2;
begin
  Assert.AreEqual<string>('5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843',
    TApiCrypto.BytesToHex(TApiCrypto.HmacSha256(Bytes('what do ya want for nothing?'), Bytes('Jefe'))));
end;

procedure TApiCryptoTests.Pbkdf2Sha256_OneIteration;
begin
  // RFC 7914 bölüm 11, ilk 32 bayt.
  Assert.AreEqual<string>('55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc',
    TApiCrypto.BytesToHex(TApiCrypto.Pbkdf2Sha256(Bytes('passwd'), Bytes('salt'), 1)));
end;

procedure TApiCryptoTests.Pbkdf2Sha256_4096Iterations;
begin
  Assert.AreEqual<string>('c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a',
    TApiCrypto.BytesToHex(TApiCrypto.Pbkdf2Sha256(Bytes('password'), Bytes('salt'), 4096)));
end;

procedure TApiCryptoTests.Pbkdf2Sha256_EmptyPassword_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      TApiCrypto.Pbkdf2Sha256(nil, Bytes('salt'), 1);
    end, EApiCrypto);
end;

procedure TApiCryptoTests.Pbkdf2Sha256_ZeroIterations_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      TApiCrypto.Pbkdf2Sha256(Bytes('passwd'), Bytes('salt'), 0);
    end, EApiCrypto);
end;

procedure TApiCryptoTests.ConstantTimeEquals_SameAndDifferent;
begin
  Assert.IsTrue(TApiCrypto.ConstantTimeEquals(Bytes('abc'), Bytes('abc')));
  Assert.IsFalse(TApiCrypto.ConstantTimeEquals(Bytes('abc'), Bytes('abd')));
  Assert.IsFalse(TApiCrypto.ConstantTimeEquals(Bytes('abc'), Bytes('abcd')));
  Assert.IsTrue(TApiCrypto.ConstantTimeEquals(nil, nil));
end;

procedure TApiCryptoTests.Base64Url_UsesUrlAlphabetWithoutPadding;
begin
  Assert.AreEqual<string>('-_8', TApiCrypto.Base64UrlEncode(TBytes.Create($FB, $FF)));
  Assert.AreEqual<string>('YW55IGNhcm5hbCBwbGVhcw', TApiCrypto.Base64UrlEncode(Bytes('any carnal pleas')));
end;

procedure TApiCryptoTests.Base64Url_RoundTrip;
var
  LData: TBytes;
begin
  LData := TApiCrypto.RandomBytes(257);
  Assert.IsTrue(TApiCrypto.ConstantTimeEquals(LData,
    TApiCrypto.Base64UrlDecode(TApiCrypto.Base64UrlEncode(LData))));
end;

procedure TApiCryptoTests.RandomBytes_LengthAndInvalid;
begin
  Assert.AreEqual<Integer>(16, Length(TApiCrypto.RandomBytes(16)));
  Assert.IsFalse(TApiCrypto.ConstantTimeEquals(TApiCrypto.RandomBytes(16), TApiCrypto.RandomBytes(16)));
  Assert.WillRaise(
    procedure
    begin
      TApiCrypto.RandomBytes(0);
    end, EApiCrypto);
end;

initialization
  TDUnitX.RegisterTestFixture(TApiCryptoTests);

end.
