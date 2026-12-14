unit TestRealtimeTickets;

interface

uses
  DUnitX.TestFramework;

type
  /// uRealtimeTickets: tek kullanımlık WebSocket bileti (saat testte verilir).
  [TestFixture]
  TRealtimeTicketTests = class
  public
    [Test]
    procedure Redeem_ReturnsUserAndTokenExpiry;
    [Test]
    procedure Redeem_IsOneTime;
    [Test]
    procedure Redeem_RejectsExpired;
    [Test]
    procedure Redeem_RejectsUnknownAndEmpty;
    [Test]
    procedure Issue_TicketDoesNotOutliveToken;
    [Test]
    procedure Issue_TicketsAreUnique;
    [Test]
    procedure Issue_RespectsLimit;
    [Test]
    procedure TicketFromQuery_ReadsParameter;
  end;

implementation

uses
  System.SysUtils,
  uRealtimeTickets;

const
  C_NOW       = 1800000000;
  C_TOKEN_EXP = C_NOW + 900;
  C_USER      = 42;

procedure TRealtimeTicketTests.Redeem_ReturnsUserAndTokenExpiry;
var
  LExpiresAt: Int64;
  LStore: TRealtimeTicketStore;
  LUsersID: Integer;
begin
  LStore := TRealtimeTicketStore.Create(30);
  try
    Assert.IsTrue(LStore.Redeem(LStore.Issue(C_USER, C_TOKEN_EXP, C_NOW), C_NOW + 5, LUsersID, LExpiresAt));
    Assert.AreEqual(C_USER, LUsersID);
    Assert.AreEqual(Int64(C_TOKEN_EXP), LExpiresAt);
  finally
    LStore.Free;
  end;
end;

procedure TRealtimeTicketTests.Redeem_IsOneTime;
var
  LExpiresAt: Int64;
  LStore: TRealtimeTicketStore;
  LTicket: string;
  LUsersID: Integer;
begin
  LStore := TRealtimeTicketStore.Create(30);
  try
    LTicket := LStore.Issue(C_USER, C_TOKEN_EXP, C_NOW);
    Assert.IsTrue(LStore.Redeem(LTicket, C_NOW, LUsersID, LExpiresAt));
    Assert.IsFalse(LStore.Redeem(LTicket, C_NOW, LUsersID, LExpiresAt));
    Assert.AreEqual(0, LUsersID);
  finally
    LStore.Free;
  end;
end;

procedure TRealtimeTicketTests.Redeem_RejectsExpired;
var
  LExpiresAt: Int64;
  LStore: TRealtimeTicketStore;
  LUsersID: Integer;
begin
  LStore := TRealtimeTicketStore.Create(30);
  try
    Assert.IsFalse(LStore.Redeem(LStore.Issue(C_USER, C_TOKEN_EXP, C_NOW), C_NOW + 31, LUsersID, LExpiresAt));
    Assert.AreEqual(0, LStore.PendingCount(C_NOW + 31));
  finally
    LStore.Free;
  end;
end;

procedure TRealtimeTicketTests.Redeem_RejectsUnknownAndEmpty;
var
  LExpiresAt: Int64;
  LStore: TRealtimeTicketStore;
  LUsersID: Integer;
begin
  LStore := TRealtimeTicketStore.Create(30);
  try
    LStore.Issue(C_USER, C_TOKEN_EXP, C_NOW);
    Assert.IsFalse(LStore.Redeem('', C_NOW, LUsersID, LExpiresAt));
    Assert.IsFalse(LStore.Redeem('0123456789abcdef', C_NOW, LUsersID, LExpiresAt));
    Assert.IsFalse(LStore.Redeem(StringOfChar('a', 500), C_NOW, LUsersID, LExpiresAt));
    Assert.AreEqual(1, LStore.PendingCount(C_NOW));
  finally
    LStore.Free;
  end;
end;

procedure TRealtimeTicketTests.Issue_TicketDoesNotOutliveToken;
var
  LExpiresAt: Int64;
  LStore: TRealtimeTicketStore;
  LUsersID: Integer;
begin
  LStore := TRealtimeTicketStore.Create(30);
  try
    // Token 10 saniye sonra bitiyor: bilet de en geç o zaman biter.
    Assert.IsFalse(LStore.Redeem(LStore.Issue(C_USER, C_NOW + 10, C_NOW), C_NOW + 11, LUsersID, LExpiresAt));
  finally
    LStore.Free;
  end;
end;

procedure TRealtimeTicketTests.Issue_TicketsAreUnique;
var
  LFirst: string;
  LSecond: string;
  LStore: TRealtimeTicketStore;
begin
  LStore := TRealtimeTicketStore.Create(30);
  try
    LFirst  := LStore.Issue(C_USER, C_TOKEN_EXP, C_NOW);
    LSecond := LStore.Issue(C_USER, C_TOKEN_EXP, C_NOW);
    Assert.AreEqual(64, Length(LFirst));
    Assert.AreNotEqual(LFirst, LSecond);
    Assert.AreEqual(2, LStore.PendingCount(C_NOW));
  finally
    LStore.Free;
  end;
end;

procedure TRealtimeTicketTests.Issue_RespectsLimit;
var
  LStore: TRealtimeTicketStore;
begin
  LStore := TRealtimeTicketStore.Create(30, 2);
  try
    LStore.Issue(C_USER, C_TOKEN_EXP, C_NOW);
    LStore.Issue(C_USER, C_TOKEN_EXP, C_NOW);
    Assert.WillRaise(
      procedure
      begin
        LStore.Issue(C_USER, C_TOKEN_EXP, C_NOW);
      end, ERealtimeTicket);
    // Süresi geçenler temizlenince yer açılır.
    LStore.Issue(C_USER, C_TOKEN_EXP, C_NOW + 31);
    Assert.AreEqual(1, LStore.PendingCount(C_NOW + 31));
  finally
    LStore.Free;
  end;
end;

procedure TRealtimeTicketTests.TicketFromQuery_ReadsParameter;
begin
  Assert.AreEqual('abc', TRealtimeTicketStore.TicketFromQuery('ticket=abc'));
  Assert.AreEqual('abc', TRealtimeTicketStore.TicketFromQuery('?x=1&ticket=abc&y=2'));
  Assert.AreEqual('', TRealtimeTicketStore.TicketFromQuery('x=1&tickets=abc'));
  Assert.AreEqual('', TRealtimeTicketStore.TicketFromQuery(''));
end;

initialization
  TDUnitX.RegisterTestFixture(TRealtimeTicketTests);

end.
