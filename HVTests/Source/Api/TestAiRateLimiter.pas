unit TestAiRateLimiter;

interface

uses
  DUnitX.TestFramework;

type
  /// uAiRateLimiter: kullanıcı başına dakikalık soru sınırı (zaman testte verilir).
  [TestFixture]
  TAiRateLimiterTests = class
  public
    [Test]
    procedure AllowsUpToLimit;
    [Test]
    procedure WindowSlides;
    [Test]
    procedure UsersAreSeparate;
    [Test]
    procedure RejectedRequestIsNotCounted;
    [Test]
    procedure ZeroLimit_RejectsAll;
  end;

implementation

uses
  uAiRateLimiter;

const
  C_WINDOW_MS = 60000;
  C_START_MS  = 1000000;

procedure TAiRateLimiterTests.AllowsUpToLimit;
var
  LLimiter: TAiRateLimiter;
begin
  LLimiter := TAiRateLimiter.Create(3, C_WINDOW_MS);
  try
    Assert.IsTrue(LLimiter.TryAcquire(7, C_START_MS));
    Assert.IsTrue(LLimiter.TryAcquire(7, C_START_MS + 1));
    Assert.IsTrue(LLimiter.TryAcquire(7, C_START_MS + 2));
    Assert.IsFalse(LLimiter.TryAcquire(7, C_START_MS + 3));
  finally
    LLimiter.Free;
  end;
end;

procedure TAiRateLimiterTests.WindowSlides;
var
  LLimiter: TAiRateLimiter;
begin
  LLimiter := TAiRateLimiter.Create(2, C_WINDOW_MS);
  try
    Assert.IsTrue(LLimiter.TryAcquire(7, C_START_MS));
    Assert.IsTrue(LLimiter.TryAcquire(7, C_START_MS + 30000));
    Assert.IsFalse(LLimiter.TryAcquire(7, C_START_MS + 59999));
    // İlk istek pencereden çıktı.
    Assert.IsTrue(LLimiter.TryAcquire(7, C_START_MS + C_WINDOW_MS));
    Assert.IsFalse(LLimiter.TryAcquire(7, C_START_MS + C_WINDOW_MS + 1));
  finally
    LLimiter.Free;
  end;
end;

procedure TAiRateLimiterTests.UsersAreSeparate;
var
  LLimiter: TAiRateLimiter;
begin
  LLimiter := TAiRateLimiter.Create(1, C_WINDOW_MS);
  try
    Assert.IsTrue(LLimiter.TryAcquire(7, C_START_MS));
    Assert.IsFalse(LLimiter.TryAcquire(7, C_START_MS));
    Assert.IsTrue(LLimiter.TryAcquire(8, C_START_MS));
  finally
    LLimiter.Free;
  end;
end;

procedure TAiRateLimiterTests.RejectedRequestIsNotCounted;
var
  LLimiter: TAiRateLimiter;
begin
  LLimiter := TAiRateLimiter.Create(1, C_WINDOW_MS);
  try
    Assert.IsTrue(LLimiter.TryAcquire(7, C_START_MS));
    Assert.IsFalse(LLimiter.TryAcquire(7, C_START_MS + 50000));
    // Reddedilen istek sayılmadığı için pencere ilk istekten başlar.
    Assert.IsTrue(LLimiter.TryAcquire(7, C_START_MS + C_WINDOW_MS));
  finally
    LLimiter.Free;
  end;
end;

procedure TAiRateLimiterTests.ZeroLimit_RejectsAll;
var
  LLimiter: TAiRateLimiter;
begin
  LLimiter := TAiRateLimiter.Create(0, C_WINDOW_MS);
  try
    Assert.IsFalse(LLimiter.TryAcquire(7, C_START_MS));
  finally
    LLimiter.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAiRateLimiterTests);

end.
