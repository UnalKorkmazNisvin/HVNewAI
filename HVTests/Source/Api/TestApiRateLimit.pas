unit TestApiRateLimit;

interface

uses
  DUnitX.TestFramework;

type
  /// uApiRateLimit (Ö7): kayan pencere sayacı, Retry-After hesabı, giriş yolları.
  [TestFixture]
  TApiRateLimitTests = class
  public
    [Test]
    procedure Counter_AllowsUpToLimitThenRejects;
    [Test]
    procedure Counter_KeysAreIndependent;
    [Test]
    procedure Counter_RetryAfterIsWindowEndWhenFull;
    [Test]
    procedure Counter_PreviousWindowIsWeighted;
    [Test]
    procedure Counter_ResetsAfterTwoWindows;
    [Test]
    procedure Counter_ZeroLimitAllowsAll;
    [Test]
    procedure Counter_FirstRejectOnlyOncePerWindow;
    [Test]
    procedure Counter_PurgesExpiredKeys;
    [Test]
    procedure IsAuthPath_MatchesSignInEndpoints;
    [Test]
    procedure IsIntegrationPath_MatchesOnlyIntegration;
    [Test]
    procedure Counter_LimitCanDifferPerKey;
    [Test]
    procedure RetryAfterSeconds_RoundsUp;
  end;

implementation

uses
  System.SysUtils,
  uApiRateLimit;

const
  C_BASE = 600000;  // pencere sınırına hizalı başlangıç (ms)

function Acquire(ACounter: TApiRateCounter; const AKey: string; ANow: UInt64): Boolean;
var
  LFirst: Boolean;
  LRetry: UInt64;
begin
  Result := ACounter.TryAcquire(AKey, ANow, LRetry, LFirst);
end;

procedure TApiRateLimitTests.Counter_AllowsUpToLimitThenRejects;
var
  LCounter: TApiRateCounter;
  LIndex: Integer;
begin
  LCounter := TApiRateCounter.Create(3, 60000);
  try
    for LIndex := 1 to 3 do
      Assert.IsTrue(Acquire(LCounter, 'ip:1', C_BASE + 1000), 'İstek ' + LIndex.ToString);
    Assert.IsFalse(Acquire(LCounter, 'ip:1', C_BASE + 1000));
  finally
    LCounter.Free;
  end;
end;

procedure TApiRateLimitTests.Counter_KeysAreIndependent;
var
  LCounter: TApiRateCounter;
begin
  LCounter := TApiRateCounter.Create(1, 60000);
  try
    Assert.IsTrue(Acquire(LCounter, 'u:10001', C_BASE));
    Assert.IsFalse(Acquire(LCounter, 'u:10001', C_BASE));
    Assert.IsTrue(Acquire(LCounter, 'u:10002', C_BASE));
  finally
    LCounter.Free;
  end;
end;

procedure TApiRateLimitTests.Counter_RetryAfterIsWindowEndWhenFull;
var
  LCounter: TApiRateCounter;
  LFirst: Boolean;
  LRetry: UInt64;
begin
  LCounter := TApiRateCounter.Create(2, 60000);
  try
    Acquire(LCounter, 'k', C_BASE + 1000);
    Acquire(LCounter, 'k', C_BASE + 1000);
    Assert.IsFalse(LCounter.TryAcquire('k', C_BASE + 1000, LRetry, LFirst));
    Assert.AreEqual(UInt64(59001), LRetry);
    // Pencere bitince önceki sayının ağırlığı 1'in altına iner: istek kabul edilir.
    Assert.IsTrue(Acquire(LCounter, 'k', C_BASE + 1000 + LRetry));
  finally
    LCounter.Free;
  end;
end;

procedure TApiRateLimitTests.Counter_PreviousWindowIsWeighted;
var
  LCounter: TApiRateCounter;
  LFirst: Boolean;
  LIndex: Integer;
  LRetry: UInt64;
begin
  LCounter := TApiRateCounter.Create(10, 1000);
  try
    for LIndex := 1 to 10 do
      Acquire(LCounter, 'k', C_BASE);
    // Sonraki pencerenin ortası: önceki 10 isteğin ağırlığı 5; 5 istek daha kabul edilir.
    for LIndex := 1 to 5 do
      Assert.IsTrue(Acquire(LCounter, 'k', C_BASE + 1500), 'İstek ' + LIndex.ToString);
    Assert.IsFalse(LCounter.TryAcquire('k', C_BASE + 1500, LRetry, LFirst));
    Assert.AreEqual(UInt64(1), LRetry);
    Assert.IsTrue(Acquire(LCounter, 'k', C_BASE + 1500 + LRetry));
  finally
    LCounter.Free;
  end;
end;

procedure TApiRateLimitTests.Counter_ResetsAfterTwoWindows;
var
  LCounter: TApiRateCounter;
begin
  LCounter := TApiRateCounter.Create(1, 1000);
  try
    Assert.IsTrue(Acquire(LCounter, 'k', C_BASE));
    Assert.IsFalse(Acquire(LCounter, 'k', C_BASE + 10));
    Assert.IsTrue(Acquire(LCounter, 'k', C_BASE + 2000));
  finally
    LCounter.Free;
  end;
end;

procedure TApiRateLimitTests.Counter_ZeroLimitAllowsAll;
var
  LCounter: TApiRateCounter;
  LIndex: Integer;
begin
  LCounter := TApiRateCounter.Create(0, 1000);
  try
    for LIndex := 1 to 100 do
      Assert.IsTrue(Acquire(LCounter, 'k', C_BASE));
    Assert.AreEqual(0, LCounter.KeyCount);
  finally
    LCounter.Free;
  end;
end;

procedure TApiRateLimitTests.Counter_FirstRejectOnlyOncePerWindow;
var
  LCounter: TApiRateCounter;
  LFirst: Boolean;
  LRetry: UInt64;
begin
  LCounter := TApiRateCounter.Create(1, 1000);
  try
    Acquire(LCounter, 'k', C_BASE);
    Assert.IsFalse(LCounter.TryAcquire('k', C_BASE + 1, LRetry, LFirst));
    Assert.IsTrue(LFirst);
    Assert.IsFalse(LCounter.TryAcquire('k', C_BASE + 2, LRetry, LFirst));
    Assert.IsFalse(LFirst);
  finally
    LCounter.Free;
  end;
end;

procedure TApiRateLimitTests.Counter_PurgesExpiredKeys;
var
  LCounter: TApiRateCounter;
begin
  LCounter := TApiRateCounter.Create(5, 1000);
  try
    Acquire(LCounter, 'a', C_BASE);
    Acquire(LCounter, 'b', C_BASE);
    Assert.AreEqual(2, LCounter.KeyCount);
    Acquire(LCounter, 'c', C_BASE + 3000);
    Assert.AreEqual(1, LCounter.KeyCount);
  finally
    LCounter.Free;
  end;
end;

procedure TApiRateLimitTests.IsAuthPath_MatchesSignInEndpoints;
begin
  Assert.IsTrue(TApiRateLimitMiddleware.IsAuthPath('/hv/api/auth/login'));
  Assert.IsTrue(TApiRateLimitMiddleware.IsAuthPath('/HV/API/Auth/Refresh/'));
  Assert.IsTrue(TApiRateLimitMiddleware.IsAuthPath('/hv/api/auth/change-password'));
  Assert.IsFalse(TApiRateLimitMiddleware.IsAuthPath('/hv/api/auth/me'));
  Assert.IsFalse(TApiRateLimitMiddleware.IsAuthPath('/hv/api/entities/list'));
end;

procedure TApiRateLimitTests.IsIntegrationPath_MatchesOnlyIntegration;
begin
  Assert.IsTrue(TApiRateLimitMiddleware.IsIntegrationPath('/hv/api/Integration/search'));
  Assert.IsFalse(TApiRateLimitMiddleware.IsIntegrationPath('/hv/api/sales/search'));
  Assert.IsFalse(TApiRateLimitMiddleware.IsIntegrationPath('/hv/api/auth/login'));
end;

procedure TApiRateLimitTests.Counter_LimitCanDifferPerKey;
var
  LCounter: TApiRateCounter;
  LFirst: Boolean;
  LRetry: UInt64;
begin
  LCounter := TApiRateCounter.Create(0, 60000);
  try
    Assert.IsTrue(LCounter.TryAcquireLimit('key:1', 1, C_BASE, LRetry, LFirst));
    Assert.IsFalse(LCounter.TryAcquireLimit('key:1', 1, C_BASE, LRetry, LFirst));
    Assert.IsTrue(LCounter.TryAcquireLimit('key:2', 2, C_BASE, LRetry, LFirst));
    Assert.IsTrue(LCounter.TryAcquireLimit('key:2', 2, C_BASE, LRetry, LFirst));
    Assert.IsFalse(LCounter.TryAcquireLimit('key:2', 2, C_BASE, LRetry, LFirst));
  finally
    LCounter.Free;
  end;
end;

procedure TApiRateLimitTests.RetryAfterSeconds_RoundsUp;
begin
  Assert.AreEqual(1, TApiRateLimitMiddleware.RetryAfterSeconds(0));
  Assert.AreEqual(1, TApiRateLimitMiddleware.RetryAfterSeconds(1));
  Assert.AreEqual(1, TApiRateLimitMiddleware.RetryAfterSeconds(1000));
  Assert.AreEqual(2, TApiRateLimitMiddleware.RetryAfterSeconds(1001));
end;

end.
