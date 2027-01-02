unit uListExport;

interface

uses
  Vcl.Grids;

type
  /// Liste ekranlarının ortak Excel'e aktarımı (FlexCel, xlsx). İlk satır başlıktır: kalın yazılır ve
  /// dondurulur; sütun genişlikleri içeriğe göre ayarlanır. Hücreler metin olarak yazılır, yani "=" ile
  /// başlayan bir değer formül olarak yorumlanmaz. Yalnızca tam sayıya birebir dönen hücreler (ör. "42";
  /// "007" değil) sayı olarak yazılır ki Excel'de toplanabilsin.
  TListExport = class
  public
    /// ANumberColumns: ondalıklı değerleri de sayı olan kolonlar (0'dan); hücreleri "1234.50" biçiminde verilir.
    class procedure ToXlsx(const AFileName: string; const ATitles: TArray<string>;
      const ARows: TArray<TArray<string>>; const ANumberColumns: TArray<Integer> = nil); static;
    /// Grid'in görünen (genişliği > 0) sütunlarını ve sabit olmayan satırlarını yazar; TStringGrid kullanan
    /// diğer listeler için.
    class procedure GridToXlsx(const AFileName: string; AGrid: TStringGrid); static;
    /// Kaydet penceresini açar (varsayılan ad ADefaultName + tarih); kullanıcı vazgeçerse '' döner.
    class function AskFileName(const ADefaultName: string): string; static;
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  Vcl.Dialogs,
  uDateText,
  VCL.FlexCel.Core,
  FlexCel.XlsAdapter,
  // AutofitCol metni ölçmek için çizim motoruna ihtiyaç duyar; bu birim motoru başlatır.
  FlexCel.Render;

const
  C_EXTENSION      = 'xlsx';
  C_FILTER         = 'Excel workbook (*.xlsx)|*.xlsx';
  C_DATE_SUFFIX    = '_yyyymmdd_hhnn';
  C_INVALID_CHARS  = '\/:*?"<>|';
  C_AUTOFIT_FACTOR = 1.1;
  C_HEADER_ROW     = 1;

// Hücreyi yazar: tam sayıya birebir dönen metin ve sayı kolonunun değeri sayı, diğerleri metin olarak; boş
// hücre yazılmaz. Tarih ekrandaki gibi bilgisayarın biçimiyle yazılır.
procedure WriteCell(AXls: TXlsFile; ARow: Integer; ACol: Integer; const AText: string; AIsNumber: Boolean);
var
  LDecimal: Double;
  LNumber: Int64;
begin
  if TryStrToInt64(AText, LNumber) and (IntToStr(LNumber) = AText) then
    AXls.SetCellValue(ARow, ACol, LNumber)
  else if AIsNumber and TryStrToFloat(AText, LDecimal, TFormatSettings.Invariant) then
    AXls.SetCellValue(ARow, ACol, LDecimal)
  else if AText <> '' then
    AXls.SetCellValue(ARow, ACol, TDateText.Show(AText));
end;

class procedure TListExport.ToXlsx(const AFileName: string; const ATitles: TArray<string>;
  const ARows: TArray<TArray<string>>; const ANumberColumns: TArray<Integer>);
var
  LCol: Integer;
  LFormat: TFlxFormat;
  LHeaderXF: Integer;
  LNumber: Integer;
  LNumbers: TArray<Boolean>;
  LRow: Integer;
  LXls: TXlsFile;
begin
  SetLength(LNumbers, Length(ATitles));
  for LNumber in ANumberColumns do
    LNumbers[LNumber] := True;
  LXls := TXlsFile.Create(1, TExcelFileFormat.v2019, True);
  try
    LFormat            := LXls.GetDefaultFormat;
    LFormat.Font.Style := [TFlxFontStyles.Bold];
    LHeaderXF          := LXls.AddFormat(LFormat);
    for LCol := 0 to High(ATitles) do
      LXls.SetCellValue(C_HEADER_ROW, LCol + 1, ATitles[LCol], LHeaderXF);
    for LRow := 0 to High(ARows) do
    begin
      for LCol := 0 to Min(High(ARows[LRow]), High(ATitles)) do
        WriteCell(LXls, LRow + C_HEADER_ROW + 1, LCol + 1, ARows[LRow][LCol], LNumbers[LCol]);
    end;
    if Length(ATitles) > 0 then
      LXls.AutofitCol(1, Length(ATitles), False, C_AUTOFIT_FACTOR);
    LXls.FreezePanes(TCellAddress.Create(C_HEADER_ROW + 1, 1));
    LXls.Save(AFileName);
  finally
    LXls.Free;
  end;
end;

class procedure TListExport.GridToXlsx(const AFileName: string; AGrid: TStringGrid);
var
  LCol: Integer;
  LCols: TArray<Integer>;
  LIndex: Integer;
  LRow: Integer;
  LRows: TArray<TArray<string>>;
  LTitles: TArray<string>;
begin
  LCols := nil;
  for LCol := 0 to AGrid.ColCount - 1 do
  begin
    if AGrid.ColWidths[LCol] > 0 then
      LCols := LCols + [LCol];
  end;
  SetLength(LTitles, Length(LCols));
  for LIndex := 0 to High(LCols) do
    LTitles[LIndex] := AGrid.Cells[LCols[LIndex], 0];
  SetLength(LRows, AGrid.RowCount - AGrid.FixedRows);
  for LRow := 0 to High(LRows) do
  begin
    SetLength(LRows[LRow], Length(LCols));
    for LIndex := 0 to High(LCols) do
      LRows[LRow][LIndex] := AGrid.Cells[LCols[LIndex], LRow + AGrid.FixedRows];
  end;
  ToXlsx(AFileName, LTitles, LRows);
end;

class function TListExport.AskFileName(const ADefaultName: string): string;
var
  LChar: Char;
  LDialog: TSaveDialog;
  LName: string;
begin
  Result := '';
  LName  := ADefaultName;
  // Başlıktaki dosya adına uymayan karakterler "_" olur.
  for LChar in C_INVALID_CHARS do
    LName := LName.Replace(LChar, '_');
  LDialog := TSaveDialog.Create(nil);
  try
    LDialog.DefaultExt := C_EXTENSION;
    LDialog.Filter     := C_FILTER;
    LDialog.FileName   := Trim(LName) + FormatDateTime(C_DATE_SUFFIX, Now) + '.' + C_EXTENSION;
    LDialog.Options    := LDialog.Options + [ofOverwritePrompt, ofPathMustExist];
    if LDialog.Execute then
      Result := LDialog.FileName;
  finally
    LDialog.Free;
  end;
end;

end.
