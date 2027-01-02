unit TestContractFile;

interface

uses
  DUnitX.TestFramework,
  FlexCel.XlsAdapter,
  uContractFileReader;

type
  /// Kontrat dosyası okuyucusu (uContractFileReader, uContractFileXls). Dosyalar gerçek şablonun küçültülmüş
  /// örneğidir, geçici klasörde üretilir ve test bitince silinir.
  [TestFixture]
  TContractFileTests = class
  private
    FFolder: string;
    function HasIssue(const AFile: TContractFile; AKind: TContractFileIssueKind; const ADetails: string): Boolean;
    /// Örnek dosyayı yazar ve okur; ARow verilirse o hücreye AValue yazılır. AShift dönemleri sağa kaydırır.
    function ReadSample(AShift: Integer = 0; ARow: Integer = 0; ACol: Integer = 0; AValue: Double = 0): TContractFile;
    procedure WriteSample(AXls: TXlsFile; AShift: Integer);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure BaseRate_OutOfLine_IsReported;
    [Test]
    procedure Header_IsRead;
    [Test]
    procedure PaxesAndActions_AreRead;
    [Test]
    procedure PeriodGap_IsReported;
    [Test]
    procedure PeriodOverlap_IsReported;
    [Test]
    procedure RoomsAndPeriods_AreRead;
    [Test]
    procedure ShiftedColumns_AreRead;
    [Test]
    procedure UnknownSheet_IsRefused;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  VCL.FlexCel.Core,
  uContractFileLayout,
  uContractFileXls;

const
  C_TOLERANCE  = 0.0001;
  C_COL_A      = 1;
  C_COL_CODE   = 2;
  C_COL_PERIOD = 10;     // ilk dönemin kolonu; her dönem iki kolondur
  C_ROW_HEAD   = 7;
  C_ROW_DATES  = 9;
  C_ROW_ROOMS  = 13;

procedure TContractFileTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(FFolder);
end;

procedure TContractFileTests.TearDown;
begin
  TDirectory.Delete(FFolder, True);
end;

procedure TContractFileTests.WriteSample(AXls: TXlsFile; AShift: Integer);
var
  LCol: Integer;
  LIndex: Integer;
begin
  LCol := C_COL_PERIOD + AShift;
  AXls.SheetName := C_FILE_SHEET;
  AXls.SetCellValue(1, C_COL_A, 'Hotel   :');
  AXls.SetCellValue(1, 4, 'SAMPLE RESORT');
  AXls.SetCellValue(1, LCol, 'Hotel Code     :');
  AXls.SetCellValue(1, LCol + 2, 'AYT');
  AXls.SetCellValue(1, LCol + 3, 7896);
  AXls.SetCellValue(2, C_COL_A, 'CONTRACT PARTIES');
  AXls.SetCellValue(3, C_COL_A, 'SAMPLE AGENCY');
  AXls.SetCellValue(3, LCol, 'Duration of the Contract :');
  AXls.SetCellValue(4, LCol, 'Season');
  AXls.SetCellValue(4, LCol + 1, 'Sommer');
  AXls.SetCellValue(4, LCol + 2, 'Year');
  AXls.SetCellValue(4, LCol + 3, 2022);
  AXls.SetCellValue(5, LCol, 'From');
  AXls.SetCellValue(5, LCol + 1, EncodeDate(2022, 4, 1));
  AXls.SetCellValue(5, LCol + 2, 'to');
  AXls.SetCellValue(5, LCol + 3, EncodeDate(2022, 10, 31));
  AXls.SetCellValue(5, C_COL_A, 'ALL RATES QUOTED ARE NET AND IN EURO');
  AXls.SetCellValue(6, C_COL_A, 'all prices are per person and per night');
  AXls.SetCellValue(6, 3, 'X');
  // Oda ve dönem başlıkları
  AXls.SetCellValue(C_ROW_HEAD, C_COL_A, ' Allotment /'#10'Number of Rooms');
  AXls.SetCellValue(C_ROW_HEAD, C_COL_CODE, 'Type of room');
  AXls.SetCellValue(C_ROW_HEAD, 3, 'Min. Occupancy');
  AXls.SetCellValue(C_ROW_HEAD, 4, 'max.occupancy');
  AXls.SetCellValue(C_ROW_HEAD, 9, 'Boarding -  ');
  for LIndex := 0 to 2 do
  begin
    AXls.SetCellValue(C_ROW_HEAD, LCol + LIndex * 2, 'Season ' + Chr(Ord('A') + LIndex));
    AXls.SetCellValue(C_ROW_HEAD + 1, LCol + LIndex * 2, 'From');
    AXls.SetCellValue(C_ROW_HEAD + 1, LCol + LIndex * 2 + 1, 'To');
    AXls.SetCellValue(C_ROW_ROOMS - 2, LCol + LIndex * 2, LIndex + 1);
    AXls.SetCellValue(C_ROW_ROOMS - 1, LCol + LIndex * 2, 'Release  days ');
  end;
  AXls.SetCellValue(C_ROW_DATES, LCol, EncodeDate(2022, 4, 1));
  AXls.SetCellValue(C_ROW_DATES, LCol + 1, EncodeDate(2022, 5, 31));
  AXls.SetCellValue(C_ROW_DATES + 1, LCol, EncodeDate(2022, 10, 1));
  AXls.SetCellValue(C_ROW_DATES + 1, LCol + 1, EncodeDate(2022, 10, 31));
  AXls.SetCellValue(C_ROW_DATES, LCol + 2, EncodeDate(2022, 6, 1));
  AXls.SetCellValue(C_ROW_DATES, LCol + 3, EncodeDate(2022, 7, 31));
  AXls.SetCellValue(C_ROW_DATES, LCol + 4, EncodeDate(2022, 8, 1));
  AXls.SetCellValue(C_ROW_DATES, LCol + 5, EncodeDate(2022, 9, 30));
  // Odalar: değerler, altında açıklama. MZ, DZ'nin 1.25 katıdır.
  AXls.SetCellValue(C_ROW_ROOMS, C_COL_A, 7);
  AXls.SetCellValue(C_ROW_ROOMS, C_COL_CODE, 'DZ');
  AXls.SetCellValue(C_ROW_ROOMS, 3, 2);
  AXls.SetCellValue(C_ROW_ROOMS, 4, '3+0');
  AXls.SetCellValue(C_ROW_ROOMS, 9, 'AI+');
  AXls.SetCellValue(C_ROW_ROOMS + 1, 4, 'Double room');
  AXls.SetCellValue(C_ROW_ROOMS + 2, C_COL_A, 3);
  AXls.SetCellValue(C_ROW_ROOMS + 2, C_COL_CODE, ' MZ');
  AXls.SetCellValue(C_ROW_ROOMS + 2, 4, '2+2');
  for LIndex := 0 to 2 do
  begin
    AXls.SetCellValue(C_ROW_ROOMS, LCol + LIndex * 2, 100 + LIndex * 20);
    AXls.SetCellValue(C_ROW_ROOMS + 2, LCol + LIndex * 2, (100 + LIndex * 20) * 1.25);
  end;
  AXls.SetCellValue(C_ROW_ROOMS + 2, LCol + 8, ' MZ');
  AXls.SetCellValue(C_ROW_ROOMS + 2, LCol + 9, 'DZ');
  AXls.SetCellValue(17, C_COL_A, '    Total Room');
  AXls.SetCellValue(17, 3, 10);
  // İlave kişi, çocuk ve aksiyonlar
  AXls.SetCellValue(18, C_COL_A, 'Child');
  AXls.SetCellValue(18, C_COL_CODE, '0- ');
  AXls.SetCellValue(18, 3, 1);
  AXls.SetCellValue(18, 4, 'Years : ');
  AXls.SetCellValue(18, 5, '3rd  Person in  DBL');
  AXls.SetCellValue(18, 6, 'X');
  AXls.SetCellValue(18, 7, 'reduction');
  AXls.SetCellValue(18, 9, 'rate');
  AXls.SetCellValue(18, LCol, 0.3);
  AXls.SetCellValue(18, LCol + 2, 'at all periods.');
  AXls.SetCellValue(19, C_COL_A, 'Child Reductions');
  AXls.SetCellValue(20, C_COL_A, 'All Child''s');
  AXls.SetCellValue(20, 3, 2);
  AXls.SetCellValue(20, 4, 'to');
  AXls.SetCellValue(20, 5, 10.99);
  AXls.SetCellValue(20, 6, 'years');
  AXls.SetCellValue(20, 7, 'reduction');
  AXls.SetCellValue(20, 8, 'X');
  AXls.SetCellValue(20, 9, 'rate');
  AXls.SetCellValue(20, LCol, 15);
  AXls.SetCellValue(20, LCol + 2, 20);
  AXls.SetCellValue(20, LCol + 4, 25);
  AXls.SetCellValue(21, C_COL_A, 'Early - Bird Reduction :');
  AXls.SetCellValue(21, 3, 20);
  AXls.SetCellValue(21, 4, '%');
  AXls.SetCellValue(21, 5, EncodeDate(2021, 12, 31));
  AXls.SetCellValue(21, LCol, 0.5);
  AXls.SetCellValue(21, LCol + 2, EncodeDate(2022, 1, 20));
  AXls.SetCellValue(22, C_COL_A, 'Turbo Reduction          : ');
  AXls.SetCellValue(23, C_COL_A, 'Senior Reduction            :');
  AXls.SetCellValue(23, 6, 'Long Stay Reduction :');
  AXls.SetCellValue(23, 7, 5);
  AXls.SetCellValue(23, 8, 21);
  AXls.SetCellValue(24, C_COL_A, 'Group Booking Reduction :');
  AXls.SetCellValue(24, 3, 4);
  AXls.SetCellValue(24, 6, 'Expedient Reduction  : ');
  AXls.SetCellValue(26, C_COL_A, 'Min. Stay 2 Nights');
  AXls.SetCellValue(28, C_COL_A, 'Discount                 :');
  AXls.SetCellValue(29, LCol, EncodeDate(2021, 11, 15));
  AXls.SetCellValue(31, 5, '   Place');
  AXls.SetCellValue(31, LCol, 'Date');
  AXls.SetCellValue(32, C_COL_A, 'Signature / Agency');
end;

function TContractFileTests.ReadSample(AShift: Integer; ARow: Integer; ACol: Integer; AValue: Double): TContractFile;
var
  LFileName: string;
  LSheets: string;
  LXls: TXlsFile;
begin
  LFileName := TPath.Combine(FFolder, 'sample.xlsx');
  LXls      := TXlsFile.Create(1, True);
  try
    WriteSample(LXls, AShift);
    if ARow > 0 then
      LXls.SetCellValue(ARow, ACol, AValue);
    LXls.Save(LFileName);
  finally
    LXls.Free;
  end;
  Assert.IsTrue(TContractFileXls.TryRead(LFileName, Result, LSheets), 'The contract sheet was not found');
end;

function TContractFileTests.HasIssue(const AFile: TContractFile; AKind: TContractFileIssueKind;
  const ADetails: string): Boolean;
var
  LIssue: TContractFileIssue;
begin
  Result := False;
  for LIssue in AFile.Issues do
    Result := Result or ((LIssue.Kind = AKind) and (LIssue.Details = ADetails));
end;

procedure TContractFileTests.Header_IsRead;
var
  LFile: TContractFile;
begin
  LFile := ReadSample;
  Assert.AreEqual('SAMPLE RESORT', LFile.HotelName);
  Assert.AreEqual('AYT7896', LFile.HotelCode);
  Assert.AreEqual('SAMPLE AGENCY', LFile.AgencyName);
  Assert.AreEqual(2022, LFile.SeasonYear);
  Assert.AreEqual(Double(EncodeDate(2022, 4, 1)), Double(LFile.DateFrom), C_TOLERANCE);
  Assert.AreEqual(Double(EncodeDate(2022, 10, 31)), Double(LFile.DateTo), C_TOLERANCE);
  Assert.AreEqual('EURO', LFile.CurrencyName);
  Assert.AreEqual('all prices are per person and per night', LFile.PriceType);
  Assert.AreEqual(1.0, LFile.InfantAge, C_TOLERANCE);
  Assert.AreEqual(Double(EncodeDate(2021, 11, 15)), Double(LFile.SignedAt), C_TOLERANCE);
end;

procedure TContractFileTests.RoomsAndPeriods_AreRead;
var
  LFile: TContractFile;
begin
  LFile := ReadSample;
  Assert.AreEqual(3, Integer(Length(LFile.Periods)));
  Assert.AreEqual('A', LFile.Periods[0].Code);
  Assert.AreEqual(2, Integer(Length(LFile.Periods[0].Ranges)));
  Assert.AreEqual(3, LFile.Periods[2].ReleaseDays);
  Assert.AreEqual(2, Integer(Length(LFile.Rooms)));
  Assert.AreEqual('MZ', LFile.Rooms[1].Code);
  Assert.AreEqual('DZ', LFile.Rooms[1].BaseCode);
  Assert.AreEqual('Double room', LFile.Rooms[0].Details);
  Assert.AreEqual(7, LFile.Rooms[0].Allotment);
  Assert.AreEqual(175.0, LFile.Rooms[1].Rates[2], C_TOLERANCE);
  Assert.AreEqual(10, LFile.TotalAllotment);
  // Yalnızca tutarı olan Group Booking satırı aktarılmayan bölüm olarak yazılır.
  Assert.AreEqual(1, Integer(Length(LFile.Issues)));
  Assert.IsTrue(LFile.Issues[0].Kind = ikNotImported, 'Unexpected check');
end;

procedure TContractFileTests.PaxesAndActions_AreRead;
var
  LFile: TContractFile;
begin
  LFile := ReadSample;
  Assert.AreEqual(2, Integer(Length(LFile.PaxRows)));
  Assert.AreEqual('3rd Person in DBL', LFile.PaxRows[0].Details);
  Assert.IsTrue(LFile.PaxRows[0].Kind = pkReduction, 'The first row is a reduction');
  Assert.AreEqual(0.3, LFile.PaxRows[0].Amounts[2], C_TOLERANCE);
  Assert.IsTrue(LFile.PaxRows[1].Kind = pkRate, 'The child row is an amount');
  Assert.AreEqual(10.99, LFile.PaxRows[1].AgeTo, C_TOLERANCE);
  Assert.AreEqual(25.0, LFile.PaxRows[1].Amounts[2], C_TOLERANCE);
  Assert.AreEqual(3, Integer(Length(LFile.Actions)));
  Assert.AreEqual(20.0, LFile.Actions[0].Percent, C_TOLERANCE);
  Assert.AreEqual(50.0, LFile.Actions[0].PaymentPercent, C_TOLERANCE);
  Assert.AreEqual(Double(EncodeDate(2022, 1, 20)), Double(LFile.Actions[0].PaymentDate), C_TOLERANCE);
  Assert.IsTrue(LFile.Actions[1].Kind = akLongStay, 'The second action is long stay');
  Assert.AreEqual(21, LFile.Actions[1].Nights);
  Assert.AreEqual(1, Integer(Length(LFile.Notes)));
  Assert.AreEqual('Min. Stay 2 Nights', LFile.Notes[0]);
end;

procedure TContractFileTests.ShiftedColumns_AreRead;
var
  LFile: TContractFile;
begin
  LFile := ReadSample(1);
  Assert.AreEqual(2022, LFile.SeasonYear);
  Assert.AreEqual(3, Integer(Length(LFile.Periods)));
  Assert.AreEqual(175.0, LFile.Rooms[1].Rates[2], C_TOLERANCE);
  Assert.AreEqual('DZ', LFile.Rooms[1].BaseCode);
end;

procedure TContractFileTests.PeriodGap_IsReported;
begin
  // B dönemi 5 Haziran'da başlarsa 1-4 Haziran dönemsiz kalır.
  Assert.IsTrue(HasIssue(ReadSample(0, C_ROW_DATES, C_COL_PERIOD + 2, EncodeDate(2022, 6, 5)), ikPeriodGap,
    DateToStr(EncodeDate(2022, 6, 1)) + ' - ' + DateToStr(EncodeDate(2022, 6, 4))));
end;

procedure TContractFileTests.PeriodOverlap_IsReported;
begin
  // B dönemi 30 Mayıs'ta başlarsa iki gece A ile çakışır.
  Assert.IsTrue(HasIssue(ReadSample(0, C_ROW_DATES, C_COL_PERIOD + 2, EncodeDate(2022, 5, 30)), ikPeriodOverlap,
    'A, B: ' + DateToStr(EncodeDate(2022, 5, 30)) + ' - ' + DateToStr(EncodeDate(2022, 5, 31))));
end;

procedure TContractFileTests.BaseRate_OutOfLine_IsReported;
begin
  Assert.IsTrue(HasIssue(ReadSample(0, C_ROW_ROOMS + 2, C_COL_PERIOD + 4, 171), ikBaseRate, 'MZ (DZ): C'));
end;

procedure TContractFileTests.UnknownSheet_IsRefused;
var
  LFile: TContractFile;
  LFileName: string;
  LSheets: string;
  LXls: TXlsFile;
begin
  LFileName := TPath.Combine(FFolder, 'other.xlsx');
  LXls      := TXlsFile.Create(1, True);
  try
    LXls.SheetName := 'Other';
    LXls.Save(LFileName);
  finally
    LXls.Free;
  end;
  Assert.IsFalse(TContractFileXls.TryRead(LFileName, LFile, LSheets));
  Assert.AreEqual('Other', LSheets);
end;

initialization
  TDUnitX.RegisterTestFixture(TContractFileTests);

end.
