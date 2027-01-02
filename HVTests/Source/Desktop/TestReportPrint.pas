unit TestReportPrint;

interface

uses
  DUnitX.TestFramework;

type
  /// Basılan rapor (uReportPrint): Sql\161'in verdiği yerleşim ve satırlar PDF olur. Dosyalar geçici klasörde üretilir,
  /// test bitince silinir.
  [TestFixture]
  TReportPrintTests = class
  private
    FFileName: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SaveToPdf_WritesEveryPage;
    [Test]
    procedure SaveToPdf_NoRows_WritesNothing;
    [Test]
    procedure SaveToPdf_UnknownKind_Raises;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  uReportPrint;

const
  C_LAYOUT = '{"Kind":"Layout","Cells":"{\"Size\":7,\"Box\":1,\"Titles\":[10],\"Columns\":[[40,\"L\",1,0,0],' +
    '[20,\"C\",0,1,1]],\"Spans\":{\"Foot\":[1,1]},\"Styles\":{\"Head\":{\"Height\":11.8,\"Lines\":\"TB\",' +
    '\"Bold\":[1],\"Repeat\":1},\"Row\":{\"Height\":9.8},' +
    '\"Foot\":{\"Height\":46,\"Wrap\":1,\"Images\":[\"Stamp1\",\"Stamp2\"]}},' +
    '\"Head\":[\"Name\",\"Date\"],\"Logo\":\"STC\"}"}';
  C_PAGE   = '{"Kind":"Page","Cells":"[\"2026-09-01 - Salı\"]"}';
  C_ROW    = '{"Kind":"Row","Cells":"[\"Lara\",\"2026-09-01\"]"}';
  C_BREAK  = '{"Kind":"Break","Cells":"[]"}';
  C_OTHER  = '{"Kind":"Other","Cells":"[1]"}';
  C_FOOT   = '{"Kind":"Foot","Cells":"[\"Not\",\"\"]"}';
  C_ITEMS  = '{"items":[%s],"total":1}';

procedure TReportPrintTests.Setup;
begin
  FFileName := TPath.Combine(TPath.GetTempPath, TPath.GetGUIDFileName + '.pdf');
end;

procedure TReportPrintTests.TearDown;
begin
  if TFile.Exists(FFileName) then
    TFile.Delete(FFileName);
end;

// Satırlar sunucunun birkaç yanıtına bölünebilir.
procedure TReportPrintTests.SaveToPdf_WritesEveryPage;
var
  LPages: TArray<string>;
begin
  LPages := [Format(C_ITEMS, [string.Join(',', [C_LAYOUT, C_PAGE, C_ROW, C_BREAK, C_ROW, C_FOOT])]),
    Format(C_ITEMS, [string.Join(',', [C_PAGE, C_ROW])])];
  Assert.IsTrue(TReportPrint.SaveToPdf(LPages, FFileName, 'Test & Test'));
  Assert.Contains(TFile.ReadAllText(FFileName, TEncoding.ANSI), '/Count 3');
end;

procedure TReportPrintTests.SaveToPdf_NoRows_WritesNothing;
begin
  Assert.IsFalse(TReportPrint.SaveToPdf([Format(C_ITEMS, [''])], FFileName, 'Test'));
  Assert.IsFalse(TFile.Exists(FFileName));
end;

procedure TReportPrintTests.SaveToPdf_UnknownKind_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      TReportPrint.SaveToPdf([Format(C_ITEMS, [string.Join(',', [C_LAYOUT, C_PAGE, C_OTHER])])], FFileName, 'Test');
    end, EArgumentException);
end;

initialization
  TDUnitX.RegisterTestFixture(TReportPrintTests);

end.
