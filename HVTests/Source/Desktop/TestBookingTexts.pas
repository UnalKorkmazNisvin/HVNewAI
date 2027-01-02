unit TestBookingTexts;

interface

uses
  DUnitX.TestFramework;

type
  /// Rezervasyon ekranlarının ortak metinleri ve seçim listeleri (uBookingTexts).
  [TestFixture]
  TBookingTextsTests = class
  public
    [Test]
    procedure ChangeDetails_ShowsOnlyChangedFields;
    [Test]
    procedure Choices_AreReadByKind;
    [Test]
    [TestCase('Same day', '2026-05-01,2026-05-01,True')]
    [TestCase('400 days', '2026-01-01,2027-02-05,True')]
    [TestCase('401 days', '2026-01-01,2027-02-06,False')]
    [TestCase('No end', '2026-05-01,,False')]
    [TestCase('Not a date', '2026-05-01,abc,False')]
    procedure IsRange_ChecksLimit(const AFrom: string; const ATo: string; AExpected: Boolean);
    [Test]
    procedure LocalToUtc_ReturnsUtcText;
    [Test]
    [TestCase('Adults', '2,0,0,2')]
    [TestCase('Child', '2,1,0,2+1')]
    [TestCase('Infant', '2,0,1,2+0+1')]
    procedure PaxText_SkipsLastZeros(AAdult: Integer; AChild: Integer; AInfant: Integer; const AExpected: string);
    [Test]
    procedure SaveWarnings_ListsRoomsWithWarnings;
  end;

implementation

uses
  System.DateUtils,
  System.SysUtils,
  uBookingTexts;

procedure TBookingTextsTests.Choices_AreReadByKind;
var
  LChoices: TBookingChoices;
begin
  LChoices := TBookingChoices.FromJson('{"items":[{"Kind":"Operator","ID":5,"Code":"ABC","Name":"Abc Travel"},' +
    '{"Kind":"Hotel","ID":5,"Code":"H5","Name":"Hotel Five"},{"Kind":"EntryOpen","ID":1,"Code":"","Name":""}]}');
  Assert.AreEqual(1, Integer(Length(LChoices.OfKind(C_KIND_OPERATOR))));
  Assert.AreEqual('Hotel Five', LChoices.NameOf(C_KIND_HOTEL, 5));
  Assert.AreEqual('ABC', LChoices.CodeOf(C_KIND_OPERATOR, 5));
  Assert.AreEqual('#7', LChoices.NameOf(C_KIND_HOTEL, 7), 'unknown record is shown by its number');
  Assert.AreEqual('', LChoices.NameOf(C_KIND_HOTEL, 0));
  Assert.IsTrue(LChoices.IsEntryOpen);
  Assert.IsFalse(TBookingChoices.FromJson('{"items":[]}').IsEntryOpen);
end;

procedure TBookingTextsTests.ChangeDetails_ShowsOnlyChangedFields;
var
  LChoices: TBookingChoices;
  LText: string;
begin
  LChoices := TBookingChoices.FromJson('{"items":[]}');
  LText    := TBookingTexts.ChangeDetails(LChoices,
    '{"old":{"arrivalDate":"2026-05-01","voucher":"V1"},"new":{"arrivalDate":"2026-05-02","voucher":"V1"}}');
  Assert.IsTrue(LText.Contains('2026-05-01 -> 2026-05-02'), LText);
  Assert.IsFalse(LText.Contains('V1'), LText);
  Assert.AreEqual('', TBookingTexts.ChangeDetails(LChoices, ''));
end;

procedure TBookingTextsTests.IsRange_ChecksLimit(const AFrom: string; const ATo: string; AExpected: Boolean);
begin
  Assert.AreEqual(AExpected, TBookingTexts.IsRange(AFrom, ATo));
end;

procedure TBookingTextsTests.LocalToUtc_ReturnsUtcText;
var
  LText: string;
begin
  LText := TBookingTexts.LocalToUtc('2026-05-01', '14:30');
  Assert.AreEqual(20, Length(LText), LText);
  // Bilgisayarın saat diliminden bağımsız: geri çevrilen saat yazılanın aynısıdır.
  Assert.AreEqual('2026-05-01 14:30', FormatDateTime('yyyy-mm-dd hh:nn', ISO8601ToDate(LText, False)));
  Assert.AreEqual('', TBookingTexts.LocalToUtc('', '14:30'));
end;

procedure TBookingTextsTests.PaxText_SkipsLastZeros(AAdult: Integer; AChild: Integer; AInfant: Integer;
  const AExpected: string);
begin
  Assert.AreEqual(AExpected, TBookingTexts.PaxText(AAdult, AChild, AInfant));
end;

procedure TBookingTextsTests.SaveWarnings_ListsRoomsWithWarnings;
var
  LText: string;
begin
  LText := TBookingTexts.SaveWarnings('{"rooms":[{"arrivalDate":"2026-05-01","departureDate":"2026-05-08",' +
    '"warnings":["Custom"]},{"arrivalDate":"2026-06-01","departureDate":"2026-06-08","warnings":[]}]}');
  Assert.AreEqual(DateToStr(EncodeDate(2026, 5, 1)) + ' - ' + DateToStr(EncodeDate(2026, 5, 8)) + ': Custom', LText);
  Assert.AreEqual('', TBookingTexts.SaveWarnings('{"rooms":[]}'));
end;

initialization
  TDUnitX.RegisterTestFixture(TBookingTextsTests);

end.
