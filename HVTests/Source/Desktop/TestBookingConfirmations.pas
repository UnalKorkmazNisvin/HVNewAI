unit TestBookingConfirmations;

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// Otel teyidi satırları ve gövdeleri (uBookingConfirmations).
  [TestFixture]
  TBookingConfirmationsTests = class
  strict private
    FRoot: TJSONObject;
    function Rows: TArray<TJSONObject>;
    class function IdText(const AIDs: TArray<Integer>): string; static;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    [TestCase('Row', '11,False,11')]
    [TestCase('Later row with whole hotel', '11,True,11 12')]
    [TestCase('Whole hotel leaves later rows', '12,True,12')]
    [TestCase('Whole hotel from a sent row', '14,True,12')]
    [TestCase('Sent row', '14,False,')]
    [TestCase('Old row', '10,False,')]
    [TestCase('No row', '0,True,')]
    procedure WaitingIDs_ReturnsUnsentCurrentRequests(AID: Integer; AWholeHotel: Boolean; const AExpected: string);
    [Test]
    procedure WaitingIDs_TakesWholeHotelOnSendDate;
    [Test]
    procedure SentText_ShowsLaterSendDate;
    [Test]
    procedure SentBody_HasIDsAndChannel;
    [Test]
    procedure MailAgainBody_HasOnlyIDs;
    [Test]
    [TestCase('No address', 'NoAddress,False,False')]
    [TestCase('Sending', 'Sending,False,False')]
    [TestCase('Failed', 'Failed,True,True')]
    [TestCase('Unknown', 'Unknown,True,True')]
    [TestCase('One address refused', 'Partial,False,True')]
    procedure MailText_ByState(const AState: string; ACanMail: Boolean; AHasError: Boolean);
    [Test]
    procedure MailText_IsEmptyWithoutState;
    [Test]
    procedure AnswerBody_KeepsRowVersion;
    [Test]
    procedure WorkText_IsReadFromServerName;
  end;

implementation

uses
  System.SysUtils,
  uBookingConfirmations,
  uBookingUi,
  uJsonHelper;

const
  C_ROWS = '{"items":[' +
    '{"ConfirmationID":10,"HotelID":1,"Status":4,"IsCurrent":false,"SendFrom":"2026-01-01"},' +
    '{"ConfirmationID":11,"HotelID":1,"Status":0,"IsCurrent":true,"SendFrom":"2026-01-10"},' +
    '{"ConfirmationID":12,"HotelID":1,"Status":0,"IsCurrent":true,"SendFrom":"2026-01-01"},' +
    '{"ConfirmationID":13,"HotelID":2,"Status":0,"IsCurrent":true,"SendFrom":"2026-01-01"},' +
    '{"ConfirmationID":14,"HotelID":1,"Status":1,"IsCurrent":true,"SendFrom":"2026-01-01"}]}';
  C_BIG_VERSION = 9007199254740993;   // Double'a sığmayan sürüm

procedure TBookingConfirmationsTests.Setup;
begin
  FRoot := TJSONObject.ParseJSONValue(C_ROWS) as TJSONObject;
end;

procedure TBookingConfirmationsTests.TearDown;
begin
  FreeAndNil(FRoot);
end;

function TBookingConfirmationsTests.Rows: TArray<TJSONObject>;
begin
  Result := TBookingUi.Items(FRoot, 'items');
end;

class function TBookingConfirmationsTests.IdText(const AIDs: TArray<Integer>): string;
var
  LID: Integer;
begin
  Result := '';
  for LID in AIDs do
    Result := Trim(Result + ' ' + IntToStr(LID));
end;

procedure TBookingConfirmationsTests.WaitingIDs_ReturnsUnsentCurrentRequests(AID: Integer; AWholeHotel: Boolean;
  const AExpected: string);
begin
  Assert.AreEqual(AExpected, IdText(TBookingConfirmations.WaitingIDs(Rows, AID, AWholeHotel, '2026-01-05')));
end;

procedure TBookingConfirmationsTests.WaitingIDs_TakesWholeHotelOnSendDate;
begin
  Assert.AreEqual('11 12', IdText(TBookingConfirmations.WaitingIDs(Rows, 12, True, '2026-01-10')));
end;

procedure TBookingConfirmationsTests.SentText_ShowsLaterSendDate;
begin
  Assert.Contains(TBookingConfirmations.SentText(TBookingConfirmations.Find(Rows, 11), '2026-01-05'),
    DateToStr(EncodeDate(2026, 1, 10)));
  Assert.AreEqual('', TBookingConfirmations.SentText(TBookingConfirmations.Find(Rows, 11), '2026-01-10'));
  Assert.AreEqual('', TBookingConfirmations.SentText(TBookingConfirmations.Find(Rows, 12), '2026-01-05'));
end;

procedure TBookingConfirmationsTests.SentBody_HasIDsAndChannel;
begin
  Assert.AreEqual('{"confirmationIDs":[11,12],"channelID":2}',
    TBookingConfirmations.SentBody([11, 12], C_CONFIRM_BY_PORTAL));
end;

procedure TBookingConfirmationsTests.MailAgainBody_HasOnlyIDs;
begin
  Assert.AreEqual('{"confirmationIDs":[11,12]}', TBookingConfirmations.MailAgainBody([11, 12]));
end;

procedure TBookingConfirmationsTests.MailText_ByState(const AState: string; ACanMail: Boolean;
  AHasError: Boolean);
var
  LText: string;
begin
  LText := TBookingConfirmations.MailText(AState, 'HTTP 400');
  Assert.AreNotEqual('', LText);
  Assert.AreEqual(ACanMail, TBookingConfirmations.CanMailAgain(AState));
  Assert.AreEqual(AHasError, LText.EndsWith('HTTP 400'));
end;

procedure TBookingConfirmationsTests.MailText_IsEmptyWithoutState;
begin
  Assert.AreEqual('', TBookingConfirmations.MailText('', 'HTTP 400'));
  Assert.IsFalse(TBookingConfirmations.CanMailAgain(''));
end;

procedure TBookingConfirmationsTests.AnswerBody_KeepsRowVersion;
var
  LBody: TJSONObject;
begin
  LBody := TJSONObject.ParseJSONValue(TBookingConfirmations.AnswerBody(C_BIG_VERSION, False, '', 'No "room"')) as
    TJSONObject;
  try
    Assert.AreEqual('9007199254740993', TJsonHelper.Str(LBody, 'rowVersion'));
    Assert.IsFalse(TJsonHelper.Bool(LBody, 'isConfirmed'));
    Assert.AreEqual('No "room"', TJsonHelper.Str(LBody, 'reason'));
  finally
    LBody.Free;
  end;
end;

procedure TBookingConfirmationsTests.WorkText_IsReadFromServerName;
var
  LWork: TBookingWork;
begin
  Assert.AreEqual('', TBookingConfirmations.WorkName(bwToDo));
  for LWork := bwRejected to High(TBookingWork) do
    Assert.AreEqual(TBookingConfirmations.WorkText(LWork),
      TBookingConfirmations.WorkText(TBookingConfirmations.WorkName(LWork)));
  Assert.AreEqual('Other', TBookingConfirmations.WorkText('Other'));
end;

initialization
  TDUnitX.RegisterTestFixture(TBookingConfirmationsTests);

end.
