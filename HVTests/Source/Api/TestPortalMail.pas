unit TestPortalMail;

interface

uses
  DUnitX.TestFramework;

type
  /// Portalın parola bağlantısı maili (uPortalMail). Ağ ve veritabanı kullanılmaz; adres test.invalid'dir.
  [TestFixture]
  TPortalMailTests = class
  public
    [Test]
    [TestCase('folder', 'https://portal.test.invalid/otel/,https://portal.test.invalid/otel/#/password/abc')]
    [TestCase('no slash', 'https://portal.test.invalid,https://portal.test.invalid/#/password/abc')]
    [TestCase('page', 'https://portal.test.invalid/index.html,https://portal.test.invalid/index.html#/password/abc')]
    procedure LinkOf_KeepsTheKeyBehindTheHash(const APortalUrl: string; const AExpected: string);
    [Test]
    [TestCase('turkish', 'TR,Otel portalı parolanızı belirleyin')]
    [TestCase('english', 'EN,Set your hotel portal password')]
    [TestCase('unknown', 'DE,Set your hotel portal password')]
    procedure RequestBody_ByLanguage(const ALanguage: string; const ASubject: string);
    [Test]
    procedure RequestBody_WithCompany;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  uPortalMail;

const
  C_LINK = 'https://portal.test.invalid/#/password/abc';

procedure TPortalMailTests.LinkOf_KeepsTheKeyBehindTheHash(const APortalUrl: string; const AExpected: string);
begin
  Assert.AreEqual<string>(AExpected, TPortalMail.LinkOf(APortalUrl, 'abc'));
end;

procedure TPortalMailTests.RequestBody_ByLanguage(const ALanguage: string; const ASubject: string);
var
  LBody: TJSONValue;
begin
  LBody := TJSONObject.ParseJSONValue(TPortalMail.RequestBody('test-key', 'sender@test.invalid', 'a@test.invalid',
    C_LINK, '', ALanguage, 60));
  try
    Assert.AreEqual<string>(ASubject, LBody.GetValue<string>('subject'));
    Assert.AreEqual<string>('test-key', LBody.GetValue<string>('api_key'));
    Assert.AreEqual<Integer>(1, LBody.GetValue<TJSONArray>('to').Count);
    Assert.AreEqual<string>('a@test.invalid', LBody.GetValue<TJSONArray>('to').Items[0].Value);
    Assert.IsTrue(LBody.GetValue<string>('text_body').Contains(C_LINK));
    Assert.IsTrue(LBody.GetValue<string>('text_body').Contains('60'));
    Assert.IsTrue(LBody.GetValue<string>('html_body').Contains('href="' + C_LINK + '"'));
  finally
    LBody.Free;
  end;
end;

procedure TPortalMailTests.RequestBody_WithCompany;
var
  LBody: TJSONValue;
begin
  LBody := TJSONObject.ParseJSONValue(TPortalMail.RequestBody('test-key', 'sender@test.invalid', 'a@test.invalid',
    C_LINK, 'A & B 100%', 'EN', 60));
  try
    Assert.AreEqual<string>('A & B 100% - Set your hotel portal password', LBody.GetValue<string>('subject'));
    Assert.IsTrue(LBody.GetValue<string>('text_body').Contains('A & B 100%'));
    Assert.IsTrue(LBody.GetValue<string>('html_body').Contains('<p>A &amp; B 100%</p>'));
  finally
    LBody.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TPortalMailTests);

end.
