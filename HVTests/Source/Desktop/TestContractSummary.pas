unit TestContractSummary;

interface

uses
  DUnitX.TestFramework;

type
  /// Kontrat dashboard'unun özeti (uContractSummary; Sql\149): satırların ayrılması ve grafiğin ekseni.
  [TestFixture]
  TContractSummaryTests = class
  public
    [Test]
    procedure AxisLimit_IsRoundAndCoversTheValue;
    [Test]
    procedure Create_SplitsTheRows;
    [Test]
    procedure Create_UnreadableJson_IsEmpty;
  end;

implementation

uses
  System.DateUtils,
  System.SysUtils,
  uContractSummary;

const
  C_ROWS =
    '{"items":[{"Kind":"Text","Code":"Today","Name":"bugün"},' +
    '{"Kind":"Total","Code":"Today","Date":"2026-12-24","ContractNew":9,"ContractChanged":72,"ActionNew":160,' +
    '"ActionChanged":399},' +
    '{"Kind":"Day","Code":"","Date":"2026-12-23","ContractNew":2},' +
    '{"Kind":"Day","Code":"","Date":"2026-12-24","ContractNew":9},' +
    '{"Kind":"Week","Code":"","Date":"2026-12-21","ContractNew":26},' +
    '{"Kind":"ActionStatus","Code":"","ID":1,"Name":"Approved","Count":40},' +
    '{"Kind":"Imported","Code":"","Date":"2026-12-25"}],"total":7}';

procedure TContractSummaryTests.AxisLimit_IsRoundAndCoversTheValue;
begin
  Assert.AreEqual(4, AxisLimit(0));
  Assert.AreEqual(4, AxisLimit(4));
  Assert.AreEqual(8, AxisLimit(5));
  Assert.AreEqual(20, AxisLimit(9));
  Assert.AreEqual(80, AxisLimit(72));
  Assert.AreEqual(800, AxisLimit(457));
end;

procedure TContractSummaryTests.Create_SplitsTheRows;
var
  LSummary: TContractSummary;
begin
  LSummary := TContractSummary.Create(C_ROWS);
  try
    Assert.AreEqual('bugün', LSummary.Text('Today'));
    Assert.AreEqual('Missing', LSummary.Text('Missing'));
    Assert.AreEqual(399, LSummary.Total('Today').Changed(True));
    Assert.AreEqual(72, LSummary.Total('Today').Changed(False));
    Assert.AreEqual(0, LSummary.Total('LastWeek').Entered(True));
    Assert.AreEqual(2, Integer(Length(LSummary.Days)));
    Assert.AreEqual(1, Integer(Length(LSummary.Weeks)));
    Assert.IsTrue(SameDate(EncodeDate(2026, 12, 23), LSummary.Days[0].DateFrom));
    Assert.AreEqual(1, Integer(Length(LSummary.SharesOf('ActionStatus'))));
    Assert.AreEqual(40, LSummary.SharesOf('ActionStatus')[0].Count);
    Assert.IsTrue(SameDate(EncodeDate(2026, 12, 25), LSummary.Imported));
  finally
    LSummary.Free;
  end;
end;

procedure TContractSummaryTests.Create_UnreadableJson_IsEmpty;
var
  LSummary: TContractSummary;
begin
  LSummary := TContractSummary.Create('');
  try
    Assert.AreEqual(0, Integer(Length(LSummary.Days)));
    Assert.IsTrue(LSummary.Imported = 0);
  finally
    LSummary.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TContractSummaryTests);

end.
