unit TestApiPassword;

interface

uses
  DUnitX.TestFramework;

type
  /// uApiPassword: PBKDF2 parola saklama biçimi, doğrulama, yeniden hash ihtiyacı ve eski MD5 özeti.
  /// Testler hızlı çalışsın diye düşük tur sayısı kullanılır; biçim ve kurallar tur sayısından
  /// bağımsızdır.
  [TestFixture]
  TApiPasswordTests = class
  public
    [Test]
    procedure Hash_HasSchemeAndIterations;
    [Test]
    procedure Hash_SamePasswordGivesDifferentSalt;
    [Test]
    procedure Verify_CorrectPassword;
    [Test]
    procedure Verify_WrongPassword;
    [Test]
    procedure Verify_EmptyPassword;
    [Test]
    procedure Verify_IsCaseSensitive;
    [Test]
    procedure Verify_TurkishCharacters;
    [Test]
    procedure Verify_MalformedStoredValue;
    [Test]
    procedure Verify_TamperedHash;
    [Test]
    procedure Verify_DifferentPepper;
    [Test]
    procedure NeedsRehash_LowerIterations;
    [Test]
    procedure NeedsRehash_SameIterations;
    [Test]
    procedure NeedsRehash_LegacyOrGarbage;
    [Test]
    procedure LegacyDigest_Formats;
  end;

implementation

uses
  System.SysUtils,
  uApiPassword;

const
  C_TEST_ITERATIONS = 1000;
  C_PASSWORD        = 'Rezervasyon#2026';

function NewHasher(AIterations: Cardinal = C_TEST_ITERATIONS; const APepper: string = ''): TApiPasswordHasher;
begin
  Result := TApiPasswordHasher.Create(AIterations, TEncoding.UTF8.GetBytes(APepper));
end;

procedure TApiPasswordTests.Hash_HasSchemeAndIterations;
var
  LHasher: TApiPasswordHasher;
  LParts: TArray<string>;
  LStored: string;
begin
  LHasher := NewHasher;
  try
    LStored := LHasher.Hash(C_PASSWORD);
  finally
    LHasher.Free;
  end;
  Assert.IsTrue(LStored.StartsWith('$pbkdf2-sha256$i=1000$'), LStored);
  LParts := LStored.Split(['$']);
  Assert.AreEqual<Integer>(5, Length(LParts));
  // 16 bayt salt -> 22, 32 bayt anahtar -> 43 Base64Url karakteri (dolgusuz).
  Assert.AreEqual<Integer>(22, Length(LParts[3]));
  Assert.AreEqual<Integer>(43, Length(LParts[4]));
end;

procedure TApiPasswordTests.Hash_SamePasswordGivesDifferentSalt;
var
  LHasher: TApiPasswordHasher;
begin
  LHasher := NewHasher;
  try
    Assert.AreNotEqual(LHasher.Hash(C_PASSWORD), LHasher.Hash(C_PASSWORD));
  finally
    LHasher.Free;
  end;
end;

procedure TApiPasswordTests.Verify_CorrectPassword;
var
  LHasher: TApiPasswordHasher;
begin
  LHasher := NewHasher;
  try
    Assert.IsTrue(LHasher.Verify(C_PASSWORD, LHasher.Hash(C_PASSWORD)));
  finally
    LHasher.Free;
  end;
end;

procedure TApiPasswordTests.Verify_WrongPassword;
var
  LHasher: TApiPasswordHasher;
begin
  LHasher := NewHasher;
  try
    Assert.IsFalse(LHasher.Verify(C_PASSWORD + 'x', LHasher.Hash(C_PASSWORD)));
  finally
    LHasher.Free;
  end;
end;

procedure TApiPasswordTests.Verify_EmptyPassword;
var
  LHasher: TApiPasswordHasher;
begin
  LHasher := NewHasher;
  try
    Assert.IsFalse(LHasher.Verify('', LHasher.Hash(C_PASSWORD)));
  finally
    LHasher.Free;
  end;
end;

procedure TApiPasswordTests.Verify_IsCaseSensitive;
var
  LHasher: TApiPasswordHasher;
begin
  LHasher := NewHasher;
  try
    Assert.IsFalse(LHasher.Verify(UpperCase(C_PASSWORD), LHasher.Hash(C_PASSWORD)));
  finally
    LHasher.Free;
  end;
end;

procedure TApiPasswordTests.Verify_TurkishCharacters;
var
  LHasher: TApiPasswordHasher;
  LStored: string;
begin
  LHasher := NewHasher;
  try
    LStored := LHasher.Hash('Şifre-İğüö');
    Assert.IsTrue(LHasher.Verify('Şifre-İğüö', LStored));
    Assert.IsFalse(LHasher.Verify('Sifre-Iguo', LStored));
  finally
    LHasher.Free;
  end;
end;

procedure TApiPasswordTests.Verify_MalformedStoredValue;
var
  LHasher: TApiPasswordHasher;
begin
  LHasher := NewHasher;
  try
    Assert.IsFalse(LHasher.Verify(C_PASSWORD, ''));
    Assert.IsFalse(LHasher.Verify(C_PASSWORD, '$pbkdf2-sha256$i=0$abc$def'));
    Assert.IsFalse(LHasher.Verify(C_PASSWORD, '$pbkdf2-sha256$i=x$abc$def'));
    Assert.IsFalse(LHasher.Verify(C_PASSWORD, '$argon2id$i=1000$abc$def'));
    Assert.IsFalse(LHasher.Verify(C_PASSWORD, '900150983cd24fb0d6963f7d28e17f72'));
  finally
    LHasher.Free;
  end;
end;

procedure TApiPasswordTests.Verify_TamperedHash;
var
  LHasher: TApiPasswordHasher;
  LPos: Integer;
  LStored: string;
begin
  LHasher := NewHasher;
  try
    LStored := LHasher.Hash(C_PASSWORD);
    // Hash kısmının İLK karakteri değiştirilir. Son karakter olmaz: 32 baytlık anahtar 43 Base64Url
    // karakteridir ve sonuncusunun alt 2 biti kullanılmaz; A/B/C/D değişimi aynı baytlara çözülür (rastgele
    // tuza göre ~%6 olasılıkla test yanlışlıkla düşüyordu).
    LPos := LStored.LastDelimiter('$') + 2;  // 0 tabanlı LastDelimiter, 1 tabanlı string indeksi
    if LStored[LPos] = 'A' then
      LStored[LPos] := 'B'
    else
      LStored[LPos] := 'A';
    Assert.IsFalse(LHasher.Verify(C_PASSWORD, LStored));
  finally
    LHasher.Free;
  end;
end;

procedure TApiPasswordTests.Verify_DifferentPepper;
var
  LFirst: TApiPasswordHasher;
  LSecond: TApiPasswordHasher;
  LStored: string;
begin
  LFirst := NewHasher(C_TEST_ITERATIONS, 'pepper-one');
  try
    LStored := LFirst.Hash(C_PASSWORD);
    Assert.IsTrue(LFirst.Verify(C_PASSWORD, LStored));
  finally
    LFirst.Free;
  end;
  LSecond := NewHasher(C_TEST_ITERATIONS, 'pepper-two');
  try
    Assert.IsFalse(LSecond.Verify(C_PASSWORD, LStored));
  finally
    LSecond.Free;
  end;
end;

procedure TApiPasswordTests.NeedsRehash_LowerIterations;
var
  LOld: TApiPasswordHasher;
  LNew: TApiPasswordHasher;
  LStored: string;
begin
  LOld := NewHasher(C_TEST_ITERATIONS);
  try
    LStored := LOld.Hash(C_PASSWORD);
  finally
    LOld.Free;
  end;
  LNew := NewHasher(C_TEST_ITERATIONS * 2);
  try
    Assert.IsTrue(LNew.NeedsRehash(LStored));
    // Tur sayısı saklanan değerden okunur: eski hash yeni ayarla da doğrulanır.
    Assert.IsTrue(LNew.Verify(C_PASSWORD, LStored));
  finally
    LNew.Free;
  end;
end;

procedure TApiPasswordTests.NeedsRehash_SameIterations;
var
  LHasher: TApiPasswordHasher;
begin
  LHasher := NewHasher;
  try
    Assert.IsFalse(LHasher.NeedsRehash(LHasher.Hash(C_PASSWORD)));
  finally
    LHasher.Free;
  end;
end;

procedure TApiPasswordTests.NeedsRehash_LegacyOrGarbage;
var
  LHasher: TApiPasswordHasher;
begin
  LHasher := NewHasher;
  try
    Assert.IsTrue(LHasher.NeedsRehash('900150983cd24fb0d6963f7d28e17f72'));
    Assert.IsTrue(LHasher.NeedsRehash(''));
  finally
    LHasher.Free;
  end;
end;

procedure TApiPasswordTests.LegacyDigest_Formats;
begin
  Assert.AreEqual<string>('900150983cd24fb0d6963f7d28e17f72', TApiPasswordHasher.LegacyDigest('abc', 'utf8-lower'));
  Assert.AreEqual<string>('900150983CD24FB0D6963F7D28E17F72', TApiPasswordHasher.LegacyDigest('abc', 'utf8-upper'));
  Assert.AreEqual<string>('ce1473cf80c6b3fda8e3dfc006adc315', TApiPasswordHasher.LegacyDigest('abc', 'utf16-lower'));
  Assert.AreEqual<string>('aab7ceaf45c0dd8de1e9b60dcd3b41ee',
    TApiPasswordHasher.LegacyDigest('Şifre1!', 'UTF8-Lower'));
  // Tanınmayan biçim UTF-8 küçük harf sayılır.
  Assert.AreEqual<string>('900150983cd24fb0d6963f7d28e17f72', TApiPasswordHasher.LegacyDigest('abc', ''));
end;

initialization
  TDUnitX.RegisterTestFixture(TApiPasswordTests);

end.
