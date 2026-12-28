unit TestApiLoginThrottle;

interface

uses
  DUnitX.TestFramework;

type
  /// uApiLoginThrottle: tek parolanın çok hesapta, tek adresten çok hesapta denenmesi yavaşlatılır.
  [TestFixture]
  TApiLoginThrottleTests = class
  public
    [Test]
    procedure OnePassword_FromManyAddresses_IsStopped;
    [Test]
    procedure OneAddress_WithManyPasswords_IsStopped;
    [Test]
    procedure SuccessfulSignIns_AreNotCounted;
    [Test]
    procedure Links_PerAddress;
  end;

implementation

uses
  System.SysUtils,
  uApiLoginThrottle;

const
  C_NOW: UInt64 = 90000000;

procedure TApiLoginThrottleTests.OnePassword_FromManyAddresses_IsStopped;
var
  LIndex: Integer;
  LThrottle: TApiLoginThrottle;
begin
  LThrottle := TApiLoginThrottle.Create;
  try
    for LIndex := 1 to TApiLoginThrottle.C_FAILURES_PER_PASSWORD do
      Assert.IsTrue(LThrottle.TryLogin(Format('10.0.0.%d', [LIndex]), 'one', C_NOW));
    Assert.IsFalse(LThrottle.TryLogin('10.0.1.1', 'one', C_NOW));
    Assert.IsTrue(LThrottle.TryLogin('10.0.1.1', 'two', C_NOW));
    Assert.IsTrue(LThrottle.TryLogin('10.0.1.1', 'one', C_NOW + 2 * TApiLoginThrottle.C_WINDOW_MS));
  finally
    LThrottle.Free;
  end;
end;

procedure TApiLoginThrottleTests.OneAddress_WithManyPasswords_IsStopped;
var
  LIndex: Integer;
  LThrottle: TApiLoginThrottle;
begin
  LThrottle := TApiLoginThrottle.Create;
  try
    for LIndex := 1 to TApiLoginThrottle.C_FAILURES_PER_IP do
      Assert.IsTrue(LThrottle.TryLogin('10.0.0.1', IntToStr(LIndex), C_NOW));
    Assert.IsFalse(LThrottle.TryLogin('10.0.0.1', 'new', C_NOW));
    Assert.IsTrue(LThrottle.TryLogin('10.0.0.2', 'new', C_NOW));
  finally
    LThrottle.Free;
  end;
end;

procedure TApiLoginThrottleTests.SuccessfulSignIns_AreNotCounted;
var
  LIndex: Integer;
  LThrottle: TApiLoginThrottle;
begin
  LThrottle := TApiLoginThrottle.Create;
  try
    for LIndex := 1 to 3 * TApiLoginThrottle.C_FAILURES_PER_IP do
    begin
      Assert.IsTrue(LThrottle.TryLogin('10.0.0.1', 'one', C_NOW));
      LThrottle.Forget('10.0.0.1', 'one');
    end;
  finally
    LThrottle.Free;
  end;
end;

procedure TApiLoginThrottleTests.Links_PerAddress;
var
  LIndex: Integer;
  LThrottle: TApiLoginThrottle;
begin
  LThrottle := TApiLoginThrottle.Create;
  try
    for LIndex := 1 to TApiLoginThrottle.C_LINKS_PER_IP do
      Assert.IsTrue(LThrottle.TryLink('10.0.0.1', C_NOW));
    Assert.IsFalse(LThrottle.TryLink('10.0.0.1', C_NOW));
    Assert.IsTrue(LThrottle.TryLink('10.0.0.2', C_NOW));
  finally
    LThrottle.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TApiLoginThrottleTests);

end.
