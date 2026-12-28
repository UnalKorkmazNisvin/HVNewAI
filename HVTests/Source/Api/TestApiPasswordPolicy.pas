unit TestApiPasswordPolicy;

interface

uses
  DUnitX.TestFramework;

type
  /// uApiPasswordPolicy: otelin adı, sık kullanılan sözcükler ve sayı dizileri parola olmaz.
  [TestFixture]
  TApiPasswordPolicyTests = class
  public
    [Test]
    [TestCase('phrase', 'mavi-tekne-42-liman')]
    [TestCase('random', 'Kx9#mP2vQz')]
    [TestCase('word and more', 'Otelin7Deresi&Tepe')]
    procedure Accepted(const APassword: string);
    [Test]
    [TestCase('hotel and year', 'Otel2026!!')]
    [TestCase('place and year', 'Antalya2026*')]
    [TestCase('leet', 'P@ssw0rd2026')]
    [TestCase('turkish letters', 'ŞİFRE.şifre.1')]
    [TestCase('sequence', '1234567890')]
    [TestCase('repeated', 'aaaaaaaaaaaa')]
    [TestCase('own name', 'GrandDeniz2026')]
    [TestCase('company', 'OrnekTurizm2026')]
    [TestCase('own address', 'reservasyon.grand1')]
    [TestCase('few characters', 'ab!ab!ab!ab!')]
    procedure TooEasy(const APassword: string);
    [Test]
    procedure TooShort_GivesTheLength;
    [Test]
    procedure TooLong;
  end;

implementation

uses
  System.SysUtils,
  uApiPasswordPolicy;

const
  C_MIN = 10;
  C_MAX = 1024;

function Problem(const APassword: string): string;
begin
  Result := TApiPasswordPolicy.Problem(APassword, C_MIN, C_MAX,
    ['Grand Deniz Hotel', 'reservasyon@granddeniz.test.invalid', 'Örnek Turizm A.Ş.']);
end;

procedure TApiPasswordPolicyTests.Accepted(const APassword: string);
begin
  Assert.AreEqual<string>('', Problem(APassword));
end;

// Portal kısa parolayı metindeki sayıdan tanır (HVWeb/portal/src/texts.ts); öteki metinde sayı bulunmaz.
procedure TApiPasswordPolicyTests.TooEasy(const APassword: string);
var
  LChar: Char;
  LProblem: string;
begin
  LProblem := Problem(APassword);
  Assert.AreNotEqual<string>('', LProblem);
  for LChar in LProblem do
    Assert.IsFalse(CharInSet(LChar, ['0'..'9']), LProblem);
end;

procedure TApiPasswordPolicyTests.TooShort_GivesTheLength;
begin
  Assert.IsTrue(Problem('Kx9#mP2vQ').Contains('10'));
end;

procedure TApiPasswordPolicyTests.TooLong;
begin
  Assert.AreNotEqual<string>('', Problem(StringOfChar('x', C_MAX + 1)));
end;

initialization
  TDUnitX.RegisterTestFixture(TApiPasswordPolicyTests);

end.
