unit TestMcpSqlGuard;

interface

uses
  DUnitX.TestFramework;

type
  /// uMcpSqlGuard: MCP sunucusunun salt okunur SQL denetimi (ikinci savunma hattı).
  [TestFixture]
  TMcpSqlGuardTests = class
  strict private
    procedure Allowed(const ASql: string);
    procedure Rejected(const ASql: string; const AReasonPart: string);
  public
    [Test]
    procedure Select_IsAllowed;
    [Test]
    procedure With_IsAllowed;
    [Test]
    procedure TrailingSemicolon_IsAllowed;
    [Test]
    procedure KeywordInsideLiteralOrQuotedName_IsAllowed;
    [Test]
    procedure KeywordAsPartOfName_IsAllowed;
    [Test]
    procedure Empty_IsRejected;
    [Test]
    procedure MultipleStatements_AreRejected;
    [Test]
    procedure Comments_AreRejected;
    [Test]
    procedure DataChange_IsRejected;
    [Test]
    procedure SelectInto_IsRejected;
    [Test]
    procedure ProcedureCalls_AreRejected;
    [Test]
    procedure ServerEscape_IsRejected;
    [Test]
    procedure OtherFirstWord_IsRejected;
    [Test]
    procedure UnterminatedLiteral_IsRejected;
  end;

implementation

uses
  System.SysUtils,
  uMcpSqlGuard;

procedure TMcpSqlGuardTests.Allowed(const ASql: string);
var
  LReason: string;
begin
  Assert.IsTrue(TSqlGuard.IsReadOnly(ASql, LReason), ASql + ' -> ' + LReason);
  Assert.AreEqual<string>('', LReason);
end;

procedure TMcpSqlGuardTests.Rejected(const ASql: string; const AReasonPart: string);
var
  LReason: string;
begin
  Assert.IsFalse(TSqlGuard.IsReadOnly(ASql, LReason), ASql);
  Assert.IsTrue(LReason.Contains(AReasonPart), Format('"%s": reason "%s" does not contain "%s"',
    [ASql, LReason, AReasonPart]));
end;

procedure TMcpSqlGuardTests.Select_IsAllowed;
begin
  Allowed('SELECT TOP (10) HotelID, HotelName FROM common.Hotels WHERE Active = 1');
  Allowed('select count(*) from [system].[Captions]');
end;

procedure TMcpSqlGuardTests.With_IsAllowed;
begin
  Allowed('WITH R AS (SELECT RoomID FROM common.Rooms) SELECT COUNT(*) FROM R');
end;

procedure TMcpSqlGuardTests.TrailingSemicolon_IsAllowed;
begin
  Allowed('SELECT 1;');
  Allowed('  SELECT 1 ;  ');
end;

procedure TMcpSqlGuardTests.KeywordInsideLiteralOrQuotedName_IsAllowed;
begin
  Allowed('SELECT * FROM T WHERE [Request] = ''CREATE''');
  Allowed('SELECT [Delete], "Update" FROM [system].[UsersGrants]');
  Allowed('SELECT ''a;b'' AS X');
  Allowed('SELECT ''it''''s'' AS X');
end;

procedure TMcpSqlGuardTests.KeywordAsPartOfName_IsAllowed;
begin
  Allowed('SELECT UpdatedAt, CreatedBy, Settings FROM common.Hotels');
end;

procedure TMcpSqlGuardTests.Empty_IsRejected;
begin
  Rejected('', 'empty');
  Rejected('   ;  ', 'empty');
end;

procedure TMcpSqlGuardTests.MultipleStatements_AreRejected;
begin
  Rejected('SELECT 1; SELECT 2', 'single statement');
  Rejected('SELECT 1; DROP TABLE X', 'single statement');
end;

procedure TMcpSqlGuardTests.Comments_AreRejected;
begin
  Rejected('SELECT 1 -- x', 'Comments');
  Rejected('SELECT /* x */ 1', 'Comments');
end;

procedure TMcpSqlGuardTests.DataChange_IsRejected;
begin
  Rejected('UPDATE common.Hotels SET Active = 9', 'UPDATE');
  Rejected('delete from common.Rooms', 'DELETE');
  Rejected('WITH X AS (SELECT 1 AS A) DELETE FROM X', 'DELETE');
  Rejected('SELECT 1 MERGE', 'MERGE');
  Rejected('TRUNCATE TABLE X', 'TRUNCATE');
end;

procedure TMcpSqlGuardTests.SelectInto_IsRejected;
begin
  Rejected('SELECT * INTO #Copy FROM common.Hotels', 'INTO');
end;

procedure TMcpSqlGuardTests.ProcedureCalls_AreRejected;
begin
  Rejected('EXEC sp_who', 'EXEC');
  Rejected('SELECT * FROM sp_helpdb', 'SP_HELPDB');
  Rejected('SELECT xp_cmdshell', 'XP_CMDSHELL');
end;

procedure TMcpSqlGuardTests.ServerEscape_IsRejected;
begin
  Rejected('SELECT * FROM OPENROWSET(''SQLNCLI'', ''x'', ''SELECT 1'')', 'OPENROWSET');
  Rejected('SELECT 1 WAITFOR DELAY ''00:00:10''', 'WAITFOR');
end;

procedure TMcpSqlGuardTests.OtherFirstWord_IsRejected;
begin
  Rejected('DECLARE @A int', 'must start with SELECT');
end;

procedure TMcpSqlGuardTests.UnterminatedLiteral_IsRejected;
begin
  Rejected('SELECT ''abc', 'unterminated');
  Rejected('SELECT [abc', 'unterminated');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpSqlGuardTests);

end.
