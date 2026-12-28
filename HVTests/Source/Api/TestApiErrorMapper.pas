unit TestApiErrorMapper;

interface

uses
  DUnitX.TestFramework;

type
  /// uApiErrorMapper.SplitMessage: [system].[RaiseError] mesajının ('<CaptionID>|<metin>') sürücü önekiyle
  /// birlikte ayrıştırılması. Veritabanından gelen gerçek mesajla deneme TestEntityDbContract içindedir.
  [TestFixture]
  TApiErrorMapperTests = class
  strict private
    procedure Check(const AMessage: string; const AExpectedCaption: string; const AExpectedText: string);
  public
    [Test]
    procedure FireDacPrefix_IsRemoved;
    [Test]
    procedure PlainMessage_WithCaption;
    [Test]
    procedure ZeroCaption;
    [Test]
    procedure NoSeparator_TakesTextAfterLastBracket;
    [Test]
    procedure SeparatorWithoutNumber_GivesCaptionZero;
    [Test]
    procedure TextMayContainSeparator;
    [Test]
    procedure TextIsTrimmed;
    [Test]
    procedure EmptyMessage;
    [Test]
    [TestCase('No procedure', '2812,False,DatabaseOutdated')]
    [TestCase('No table', '208,False,DatabaseOutdated')]
    [TestCase('Deadlock', '1205,False,DatabaseError')]
    [TestCase('No procedure, other company', '2812,True,DatabaseError')]
    [TestCase('No table, other company', '208,True,DatabaseError')]
    procedure Describe_TellsMissingScriptOnlyInside(ASqlError: Integer; AIsExternal: Boolean;
      const AExpectedCode: string);
  end;

implementation

uses
  System.SysUtils,
  uApiErrorMapper;

procedure TApiErrorMapperTests.Check(const AMessage: string; const AExpectedCaption: string;
  const AExpectedText: string);
var
  LCaptionID: string;
  LText: string;
begin
  TApiErrorMapper.SplitMessage(AMessage, LCaptionID, LText);
  Assert.AreEqual<string>(AExpectedCaption, LCaptionID, 'CaptionID');
  Assert.AreEqual<string>(AExpectedText, LText, 'Text');
end;

procedure TApiErrorMapperTests.FireDacPrefix_IsRemoved;
begin
  Check('[FireDAC][Phys][ODBC][Microsoft][ODBC Driver 18 for SQL Server][SQL Server]21017|Hotel not found.',
    '21017', 'Hotel not found.');
end;

procedure TApiErrorMapperTests.PlainMessage_WithCaption;
begin
  Check('20882|Record is in use.', '20882', 'Record is in use.');
end;

procedure TApiErrorMapperTests.ZeroCaption;
begin
  Check('0|You are not authorized for this operation.', '0', 'You are not authorized for this operation.');
end;

procedure TApiErrorMapperTests.NoSeparator_TakesTextAfterLastBracket;
begin
  Check('[FireDAC][Phys][ODBC][SQL Server]Allotment exceeded', '0', 'Allotment exceeded');
end;

procedure TApiErrorMapperTests.SeparatorWithoutNumber_GivesCaptionZero;
begin
  Check('[SQL Server]|Release date passed', '0', 'Release date passed');
end;

procedure TApiErrorMapperTests.TextMayContainSeparator;
begin
  // Kural metinde '|' kullanılmamasıdır; yine de ilk ayırıcıdan sonrası olduğu gibi alınır.
  Check('12|Room A|Room B', '12', 'Room A|Room B');
end;

procedure TApiErrorMapperTests.TextIsTrimmed;
begin
  Check('12|  Check-in date is after check-out date.  ', '12', 'Check-in date is after check-out date.');
end;

procedure TApiErrorMapperTests.EmptyMessage;
begin
  Check('', '0', '');
end;

procedure TApiErrorMapperTests.Describe_TellsMissingScriptOnlyInside(ASqlError: Integer; AIsExternal: Boolean;
  const AExpectedCode: string);
var
  LCode: string;
  LMessage: string;
begin
  TApiErrorMapper.Describe(ASqlError, AIsExternal, 'ref-1', LCode, LMessage);
  Assert.AreEqual<string>(AExpectedCode, LCode);
  Assert.IsTrue(LMessage.EndsWith('Reference: ref-1'), LMessage);
  Assert.AreEqual<Boolean>(AExpectedCode = 'DatabaseOutdated', LMessage.Contains('script'));
end;

initialization
  TDUnitX.RegisterTestFixture(TApiErrorMapperTests);

end.
