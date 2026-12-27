unit TestContractPrint;

interface

uses
  DUnitX.TestFramework,
  uContractPrint;

type
  /// Kontrat çıktısı (uContractPrint): Sql\119'un verdiği satırlar şablona yazılır. Dosyalar geçici klasörde üretilir,
  /// test bitince silinir.
  [TestFixture]
  TContractPrintTests = class
  private
    FFolder: string;
    function PrintLine(const ABlock: string; const ACells: string): TContractPrintLine;
    function SampleLines: TArray<TContractPrintLine>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReadLines_ReadsListResponse;
    [Test]
    procedure SaveToFile_WritesExcel;
    [Test]
    procedure SaveToFile_WritesPdf;
    [Test]
    procedure Template_HasEveryBlock;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  VCL.FlexCel.Core,
  FlexCel.XlsAdapter;

const
  // Sql\119'un kullandığı bütün bloklar
  C_BLOCKS: array[0..34] of string = ('RatesFirst', 'RatesNext', 'RateRoom', 'RateFormula', 'RatePax', 'RatesTotal',
    'RoomsTitle', 'RoomsRow', 'PeriodsTitle', 'PeriodsRow', 'ChildTitle', 'ChildRoom', 'ChildAges', 'ChildGap',
    'SectionTitle', 'EarlyHead', 'EarlyRow', 'EarlyNote', 'DiscountHead', 'DiscountRow', 'GalaHead', 'GalaRow',
    'OfferHead', 'OfferRow', 'BoardHead', 'BoardRow', 'GuideHead', 'GuideRow', 'Gap',
    'RemarksTitle', 'Remarks', 'TermsEN', 'TermsTR', 'FeaturesTitle', 'FeaturesRow');
  C_HEADER       = '{"HotelName":"Lara Resort & Spa","OperatorCode":"ATK","SeasonCode":"W26-27"}';
  C_HEADER_ROWS  = 28;
  C_COL_CODE     = 1;     // RateRoom: A
  C_COL_PRICE    = 19;    // RateRoom: S (ilk dönem)
  C_COL_NO_PRICE = 22;    // RateRoom: V (ikinci dönem)
  C_COL_DATE     = 19;    // PeriodsRow: S
  C_TOLERANCE    = 0.001;

function TContractPrintTests.PrintLine(const ABlock: string; const ACells: string): TContractPrintLine;
begin
  Result.Block     := ABlock;
  Result.Cells     := ACells;
  Result.RowHeight := 0;
end;

function TContractPrintTests.SampleLines: TArray<TContractPrintLine>;
begin
  Result := [PrintLine('Header', C_HEADER), PrintLine('RateRoom', '{"Code":"DZ","P1":"81.50","P2":"-"}'),
    PrintLine('PageBreak', '{}'), PrintLine('PeriodsRow', '{"Code":"A","DateFrom":"2026-11-01"}')];
end;

procedure TContractPrintTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(FFolder);
end;

procedure TContractPrintTests.TearDown;
begin
  TDirectory.Delete(FFolder, True);
end;

procedure TContractPrintTests.ReadLines_ReadsListResponse;
var
  LLines: TArray<TContractPrintLine>;
begin
  LLines := TContractPrint.ReadLines('{"items":[{"LineID":1,"Block":"Gap","Cells":"{\"A\":1}","RowHeight":17.5}]}');
  Assert.AreEqual<Integer>(1, Length(LLines));
  Assert.AreEqual('Gap', LLines[0].Block);
  Assert.AreEqual('{"A":1}', LLines[0].Cells);
  Assert.AreEqual(17.5, LLines[0].RowHeight, C_TOLERANCE);
end;

procedure TContractPrintTests.SaveToFile_WritesExcel;
var
  LFileName: string;
  LRow: Integer;
  LXls: TXlsFile;
begin
  LFileName := TPath.Combine(FFolder, 'print.xlsx');
  TContractPrint.SaveToFile(SampleLines, LFileName);
  LXls := TXlsFile.Create(LFileName);
  try
    Assert.AreEqual(1, LXls.SheetCount, 'Only the contract sheet is left');
    LRow := C_HEADER_ROWS + 1;
    Assert.AreEqual('DZ', string(LXls.GetCellValue(LRow, C_COL_CODE).ToString));
    Assert.IsTrue(LXls.GetCellValue(LRow, C_COL_PRICE).IsNumber, 'A price is a number');
    Assert.AreEqual(81.5, LXls.GetCellValue(LRow, C_COL_PRICE).AsNumber, C_TOLERANCE);
    Assert.AreEqual('-', string(LXls.GetCellValue(LRow, C_COL_NO_PRICE).ToString));
    Assert.IsTrue(LXls.HasHPageBreak(LRow), 'The page ends after the price');
    Assert.AreEqual(Double(EncodeDate(2026, 11, 1)), LXls.GetCellValue(LRow + 1, C_COL_DATE).AsNumber, C_TOLERANCE);
    Assert.Contains(LXls.PageFooter, 'Lara Resort && Spa');
  finally
    LXls.Free;
  end;
end;

procedure TContractPrintTests.SaveToFile_WritesPdf;
var
  LFileName: string;
begin
  LFileName := TPath.Combine(FFolder, 'print.pdf');
  TContractPrint.SaveToFile(SampleLines, LFileName);
  Assert.AreEqual('%PDF', TEncoding.ANSI.GetString(TFile.ReadAllBytes(LFileName), 0, Length('%PDF')));
end;

procedure TContractPrintTests.Template_HasEveryBlock;
var
  LBlock: string;
  LLines: TArray<TContractPrintLine>;
begin
  LLines := [PrintLine('Header', C_HEADER)];
  for LBlock in C_BLOCKS do
    LLines := LLines + [PrintLine(LBlock, '{}')];
  TContractPrint.SaveToFile(LLines, TPath.Combine(FFolder, 'blocks.xlsx'));
  Assert.IsTrue(TFile.Exists(TPath.Combine(FFolder, 'blocks.xlsx')));
end;

initialization
  TDUnitX.RegisterTestFixture(TContractPrintTests);

end.
