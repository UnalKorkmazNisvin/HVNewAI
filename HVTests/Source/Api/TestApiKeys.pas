unit TestApiKeys;

interface

uses
  DUnitX.TestFramework,
  uApiKeys;

type
  /// uApiKeys: entegratör anahtarının üretimi, bulunması ve iptali.
  [TestFixture]
  TApiKeysTests = class
  strict private
    function InfoOf(const AKey: string; AApiKeyID, AOperatorID: Integer): TApiKeyInfo;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Generate_IsUniqueAndSafe;
    [Test]
    procedure HashOf_IsSha256Hex;
    [Test]
    procedure Find_ReturnsOperatorOfKey;
    [Test]
    procedure Find_RejectsUnknownAndRevoked;
    [Test]
    procedure TakeUsed_ReturnsKeyOnce;
  end;

implementation

uses
  System.SysUtils;

function TApiKeysTests.InfoOf(const AKey: string; AApiKeyID, AOperatorID: Integer): TApiKeyInfo;
begin
  Result.ApiKeyID := AApiKeyID;
  Result.OperatorID := AOperatorID;
  Result.PerMinute := 100;
  Result.KeyHash := TApiKeys.HashOf(AKey);
end;

procedure TApiKeysTests.TearDown;
begin
  TApiKeys.Replace(nil);
  TApiKeys.TakeUsed;
end;

procedure TApiKeysTests.Generate_IsUniqueAndSafe;
var
  LChar: Char;
  LKey: string;
begin
  LKey := TApiKeys.Generate;
  Assert.AreEqual(46, Length(LKey));
  Assert.IsTrue(LKey.StartsWith('hv_'));
  for LChar in LKey do
    Assert.IsTrue(CharInSet(LChar, ['0'..'9', 'a'..'z', 'A'..'Z', '-', '_']), LChar);
  Assert.AreNotEqual(LKey, TApiKeys.Generate);
end;

procedure TApiKeysTests.HashOf_IsSha256Hex;
begin
  Assert.AreEqual('ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad', TApiKeys.HashOf('abc'));
end;

procedure TApiKeysTests.Find_ReturnsOperatorOfKey;
var
  LFirst: string;
  LInfo: TApiKeyInfo;
  LSecond: string;
begin
  LFirst := TApiKeys.Generate;
  LSecond := TApiKeys.Generate;
  TApiKeys.Replace([InfoOf(LFirst, 1, 1125), InfoOf(LSecond, 2, 1098)]);
  Assert.IsTrue(TApiKeys.Find(LSecond, LInfo));
  Assert.AreEqual(1098, LInfo.OperatorID);
  Assert.IsTrue(TApiKeys.Find(LFirst, LInfo));
  Assert.AreEqual(1125, LInfo.OperatorID);
end;

procedure TApiKeysTests.Find_RejectsUnknownAndRevoked;
var
  LInfo: TApiKeyInfo;
  LKey: string;
begin
  LKey := TApiKeys.Generate;
  TApiKeys.Replace([InfoOf(LKey, 1, 1125)]);
  Assert.IsFalse(TApiKeys.Find('', LInfo));
  Assert.IsFalse(TApiKeys.Find(TApiKeys.Generate, LInfo));
  // Özetin kendisi anahtar yerine geçmez.
  Assert.IsFalse(TApiKeys.Find(TApiKeys.HashOf(LKey), LInfo));
  TApiKeys.Replace(nil);
  Assert.IsFalse(TApiKeys.Find(LKey, LInfo));
end;

procedure TApiKeysTests.TakeUsed_ReturnsKeyOnce;
var
  LInfo: TApiKeyInfo;
  LKey: string;
begin
  LKey := TApiKeys.Generate;
  TApiKeys.Replace([InfoOf(LKey, 7, 1125)]);
  Assert.IsTrue(TApiKeys.Find(LKey, LInfo));
  Assert.IsTrue(TApiKeys.Find(LKey, LInfo));
  Assert.AreEqual(1, Integer(Length(TApiKeys.TakeUsed)));
  Assert.AreEqual(0, Integer(Length(TApiKeys.TakeUsed)));
end;

initialization
  TDUnitX.RegisterTestFixture(TApiKeysTests);

end.
