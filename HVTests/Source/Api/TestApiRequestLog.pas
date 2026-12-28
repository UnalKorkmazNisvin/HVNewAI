unit TestApiRequestLog;

interface

uses
  DUnitX.TestFramework;

type
  /// uApiRequestLog ve uApiLog (Ö6): istek kimliği doğrulama/üretme, log dosyası saklama süresi.
  [TestFixture]
  TApiRequestLogTests = class
  public
    [Test]
    procedure CleanRequestID_KeepsSafeValue;
    [Test]
    procedure CleanRequestID_RejectsUnsafeCharacters;
    [Test]
    procedure CleanRequestID_RejectsEmptyAndTooLong;
    [Test]
    procedure NewRequestID_Is16LowerHex;
    [Test]
    procedure NewRequestID_IsUnique;
    [Test]
    procedure IsExpired_OlderThanRetention;
    [Test]
    procedure IsExpired_WithinRetention;
    [Test]
    procedure IsExpired_IgnoresUnknownNamesAndZeroRetention;
    [Test]
    procedure RequestID_IsPerThreadValue;
    [Test]
    procedure IsSearchPath_MatchesSaleSearches;
    [Test]
    [TestCase('Integration', '/hv/api/integration/bookings,,True')]
    [TestCase('Key on search', '/hv/api/sales/search,abc,True')]
    [TestCase('Own client', '/hv/api/entities/list,,False')]
    procedure IsExternal_FindsOtherCompanies(const APath: string; const AApiKey: string; AExpected: Boolean);
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  uApiRequestLog,
  uApiLog;

procedure TApiRequestLogTests.CleanRequestID_KeepsSafeValue;
begin
  Assert.AreEqual('abc-DEF_12.3', TApiRequestLogMiddleware.CleanRequestID('abc-DEF_12.3'));
end;

procedure TApiRequestLogTests.CleanRequestID_RejectsUnsafeCharacters;
begin
  Assert.AreEqual('', TApiRequestLogMiddleware.CleanRequestID('abc def'));
  Assert.AreEqual('', TApiRequestLogMiddleware.CleanRequestID('abc'#13#10'[ERROR] fake'));
  Assert.AreEqual('', TApiRequestLogMiddleware.CleanRequestID('<script>'));
  Assert.AreEqual('', TApiRequestLogMiddleware.CleanRequestID('çğü'));
end;

procedure TApiRequestLogTests.CleanRequestID_RejectsEmptyAndTooLong;
begin
  Assert.AreEqual('', TApiRequestLogMiddleware.CleanRequestID(''));
  Assert.AreEqual('', TApiRequestLogMiddleware.CleanRequestID(StringOfChar('a', 65)));
  Assert.AreEqual(StringOfChar('a', 64), TApiRequestLogMiddleware.CleanRequestID(StringOfChar('a', 64)));
end;

procedure TApiRequestLogTests.NewRequestID_Is16LowerHex;
var
  LChar: Char;
  LID: string;
begin
  LID := TApiRequestLogMiddleware.NewRequestID;
  Assert.AreEqual(16, Length(LID));
  for LChar in LID do
    Assert.IsTrue(CharInSet(LChar, ['0'..'9', 'a'..'f']), 'Beklenmeyen karakter: ' + LChar);
end;

procedure TApiRequestLogTests.NewRequestID_IsUnique;
begin
  Assert.AreNotEqual(TApiRequestLogMiddleware.NewRequestID, TApiRequestLogMiddleware.NewRequestID);
end;

procedure TApiRequestLogTests.IsExpired_OlderThanRetention;
begin
  Assert.IsTrue(TApiLog.IsExpired('C:\Logs\HVApiService-20261101.log', EncodeDate(2026, 12, 19), 30));
end;

procedure TApiRequestLogTests.IsExpired_WithinRetention;
begin
  Assert.IsFalse(TApiLog.IsExpired('C:\Logs\HVApiService-20261119.log', EncodeDate(2026, 12, 19), 30));
  Assert.IsFalse(TApiLog.IsExpired('C:\Logs\HVApiService-20261219.log', EncodeDate(2026, 12, 19), 30));
end;

procedure TApiRequestLogTests.IsExpired_IgnoresUnknownNamesAndZeroRetention;
begin
  Assert.IsFalse(TApiLog.IsExpired('C:\Logs\HVApiService-notadate.log', EncodeDate(2026, 12, 19), 30));
  Assert.IsFalse(TApiLog.IsExpired('C:\Logs\a.log', EncodeDate(2026, 12, 19), 30));
  Assert.IsFalse(TApiLog.IsExpired('C:\Logs\HVApiService-20200101.log', EncodeDate(2026, 12, 19), 0));
end;

procedure TApiRequestLogTests.RequestID_IsPerThreadValue;
begin
  TApiLog.SetRequestID('test-rid');
  try
    Assert.AreEqual('test-rid', TApiLog.RequestID);
  finally
    TApiLog.SetRequestID('');
  end;
  Assert.AreEqual('', TApiLog.RequestID);
end;

procedure TApiRequestLogTests.IsExternal_FindsOtherCompanies(const APath: string; const AApiKey: string;
  AExpected: Boolean);
begin
  Assert.AreEqual<Boolean>(AExpected, TApiRequestLogMiddleware.IsExternal(APath, AApiKey));
end;

procedure TApiRequestLogTests.IsSearchPath_MatchesSaleSearches;
begin
  Assert.IsTrue(TApiSearchSummary.IsSearchPath('/hv/api/sales/search'));
  Assert.IsTrue(TApiSearchSummary.IsSearchPath('/hv/api/Integration/Search'));
  Assert.IsFalse(TApiSearchSummary.IsSearchPath('/hv/api/sales/status'));
end;

end.
