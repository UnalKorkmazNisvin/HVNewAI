unit TestBookingJson;

interface

uses
  DUnitX.TestFramework;

type
  /// Rezervasyon uçlarının JSON'u (uBookingJson) ve görevlerin zaman kuralı (uBookingSchedule). Veritabanı gerekmez.
  [TestFixture]
  TBookingJsonTests = class
  public
    [Test]
    procedure JsonName_LowersFirstLetterOnly;
    [Test]
    procedure RowsToArray_UsesDocumentNames;
    [Test]
    procedure ParseBody_EmptyIsEmptyObject;
    [Test]
    procedure ParseBody_RejectsOtherThanObject;
    [Test]
    procedure ParseBody_RejectsUnknownField;
    [Test]
    procedure IdList_JoinsNumbers;
    [Test]
    procedure IdList_RejectsEmptyAndText;
    [Test]
    procedure IsAuditDue_OncePerNight;
    [Test]
    procedure IsNewError_OnlyWhenTextChanges;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.JSON,
  Data.DB,
  FireDAC.Stan.Intf,
  FireDAC.Comp.Client,
  uBookingJson,
  uBookingSchedule;

procedure ParseAndFree(const AText: string; const AFields: array of string);
var
  LBody: TJSONObject;
begin
  LBody := TBookingJson.ParseBody(AText, AFields);
  LBody.Free;
end;

function IdsOf(const AText: string): string;
var
  LBody: TJSONObject;
begin
  LBody := TBookingJson.ParseBody(AText, []);
  try
    Result := TBookingJson.IdList(LBody, 'ids');
  finally
    LBody.Free;
  end;
end;

procedure TBookingJsonTests.JsonName_LowersFirstLetterOnly;
begin
  Assert.AreEqual('bookingRoomID', TBookingJson.JsonName('BookingRoomID'));
  // Türkçe Windows'ta da 'i': "IsLocked" -> "isLocked"
  Assert.AreEqual('isLocked', TBookingJson.JsonName('IsLocked'));
end;

procedure TBookingJsonTests.RowsToArray_UsesDocumentNames;
var
  LRows: TJSONArray;
  LTable: TFDMemTable;
begin
  LTable := TFDMemTable.Create(nil);
  try
    LTable.FieldDefs.Add('BookingRoomID', ftInteger);
    LTable.FieldDefs.Add('Warnings', ftString, 100);
    LTable.FieldDefs.Add('RequestResult', ftInteger);
    LTable.CreateDataSet;
    LTable.AppendRecord([7, 'NoPrice,NotAvailable', 1]);
    LTable.AppendRecord([8, '', 1]);
    LTable.First;
    LRows := TBookingJson.RowsToArray(LTable);
    try
      Assert.AreEqual('[{"bookingRoomID":7,"warnings":["NoPrice","NotAvailable"]},{"bookingRoomID":8,"warnings":[]}]',
        LRows.ToJSON);
    finally
      LRows.Free;
    end;
  finally
    LTable.Free;
  end;
end;

procedure TBookingJsonTests.ParseBody_EmptyIsEmptyObject;
var
  LBody: TJSONObject;
begin
  LBody := TBookingJson.ParseBody('  ', ['notes']);
  try
    Assert.AreEqual(0, LBody.Count);
  finally
    LBody.Free;
  end;
end;

procedure TBookingJsonTests.ParseBody_RejectsOtherThanObject;
begin
  Assert.WillRaise(
    procedure
    begin
      ParseAndFree('[1]', []);
    end, EBookingRequest);
  Assert.WillRaise(
    procedure
    begin
      ParseAndFree('{"notes":', []);
    end, EBookingRequest);
end;

procedure TBookingJsonTests.ParseBody_RejectsUnknownField;
begin
  ParseAndFree('{"rowVersion":5}', ['rowVersion', 'bookingRoomIDs']);
  // Yanlış yazılan oda listesi yok sayılsaydı bütün odalar iptal edilirdi.
  Assert.WillRaise(
    procedure
    begin
      ParseAndFree('{"rowVersion":5,"roomIDs":[1]}', ['rowVersion', 'bookingRoomIDs']);
    end, EBookingRequest);
end;

procedure TBookingJsonTests.IdList_JoinsNumbers;
begin
  Assert.AreEqual('12,34', IdsOf('{"ids":[12,34]}'));
  Assert.AreEqual('', IdsOf('{"ids":null}'));
  Assert.AreEqual('', IdsOf('{}'));
end;

procedure TBookingJsonTests.IdList_RejectsEmptyAndText;
begin
  Assert.WillRaise(
    procedure
    begin
      IdsOf('{"ids":[]}');
    end, EBookingRequest);
  Assert.WillRaise(
    procedure
    begin
      IdsOf('{"ids":["12"]}');
    end, EBookingRequest);
  Assert.WillRaise(
    procedure
    begin
      IdsOf('{"ids":12}');
    end, EBookingRequest);
end;

procedure TBookingJsonTests.IsAuditDue_OncePerNight;
var
  LDay: TDateTime;
begin
  LDay := EncodeDate(2026, 12, 28);
  Assert.IsFalse(TBookingSchedule.IsAuditDue(LDay + EncodeTime(2, 59, 0, 0), 0));
  Assert.IsTrue(TBookingSchedule.IsAuditDue(LDay + EncodeTime(3, 0, 0, 0), 0));
  Assert.IsTrue(TBookingSchedule.IsAuditDue(LDay + EncodeTime(5, 59, 0, 0), IncDay(LDay, -1)));
  Assert.IsFalse(TBookingSchedule.IsAuditDue(LDay + EncodeTime(5, 0, 0, 0), LDay));
  Assert.IsFalse(TBookingSchedule.IsAuditDue(LDay + EncodeTime(6, 0, 0, 0), 0));
end;

procedure TBookingJsonTests.IsNewError_OnlyWhenTextChanges;
var
  LSchedule: TBookingSchedule;
begin
  LSchedule := TBookingSchedule.Create;
  try
    Assert.IsFalse(LSchedule.IsRecovered('job'));
    Assert.IsTrue(LSchedule.IsNewError('job', 'a'));
    Assert.IsFalse(LSchedule.IsNewError('job', 'a'));
    Assert.IsTrue(LSchedule.IsNewError('job', 'b'));
    Assert.IsTrue(LSchedule.IsNewError('other', 'b'));
    Assert.IsTrue(LSchedule.IsRecovered('job'));
    Assert.IsFalse(LSchedule.IsRecovered('job'));
  finally
    LSchedule.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TBookingJsonTests);

end.
