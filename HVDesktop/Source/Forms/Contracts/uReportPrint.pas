unit uReportPrint;

interface

type
  /// Basılan raporlar (Sql\161 GetTransferPrintRows): A4 dikey PDF. Yerleşimi, satır türlerinin görünüşünü
  /// (TransferReportPrints) ve satırları sunucu verir. Web'deki karşılığı reportPrint.ts'tir. Logolar ve kaşeler
  /// Assets\Reports\Logos içindedir (RCDATA HV_LOGO_...).
  TReportPrint = class
  public
    /// Geçici klasörde her çağrıda başka bir ad: önceki belge hâlâ açık olabilir.
    class function TempFileName(const AName: string): string; static;
    /// APages sunucunun sayfa sayfa yanıtlarıdır. Basılacak satır yoksa dosya yazılmaz, False döner. Arka plan
    /// thread'inden çağrılabilir.
    class function SaveToPdf(const APages: TArray<string>; const AFileName: string;
      const AUserName: string): Boolean; static;
  end;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.StrUtils,
  System.SysUtils,
  System.Types,
  VCL.FlexCel.Core,
  FlexCel.XlsAdapter,
  FlexCel.Render,
  FlexCel.Pdf,
  uContractTexts,
  uDateText,
  uJsonHelper;

const
  C_KIND_LAYOUT    = 'Layout';
  C_KIND_PAGE      = 'Page';
  C_KIND_BREAK     = 'Break';
  C_KIND_HEAD      = 'Head';
  C_LOGO_PREFIX    = 'HV_LOGO_';
  C_ALIGN_CENTER   = 'C';
  C_ALIGN_RIGHT    = 'R';
  C_LINE_TOP       = 'T';
  C_LINE_BOTTOM    = 'B';
  C_LINE_SIDES     = 'S';
  C_LINE_GRID      = 'G';
  // Sayfa (inç) ve kolonların toplam genişliği (piksel; FlexCel kâğıtta yaklaşık yirmide bir geniş çizer)
  C_MARGIN_SIDE    = 0.2;
  C_MARGIN_TOP     = 0.85;
  C_MARGIN_BOTTOM  = 0.6;
  C_MARGIN_EDGE    = 0.3;
  C_PAGE_WIDTH     = 710;
  C_COLUMN_PIXEL   = 256 / 7;   // FlexCel kolon genişliği: karakterin 1/256'sı
  C_POINT_UNIT     = 20;        // satır yüksekliği ve yazı boyu: puntonun 1/20'si
  C_ROW_END        = 250;       // hücrenin alt ve sağ kenarı (FlexCel 255 ve 1024 birim sayar)
  C_COLUMN_END     = 1000;
  C_FONT           = 'Calibri';
  C_TITLE_FACTOR   = 1.45;      // başlık satırının yazı boyuna oranı
  C_LOGO_WIDTH     = 0.19;      // logonun sayfadaki payı
  C_COLUMN_FIELDS  = 5;
  C_HEADER         = '&R%s'#10'&P/&N';
  C_FOOTER         = '&L&9&K808080%s&R&9&K000000%s';
  C_COPYRIGHT      = 'Copyright © 2022, 2029 Nisvin Teknoloji A.Ş.  Antalya, Türkiye';
  C_DATE_TIME      = 'dd.mm.yyyy hh:nn:ss';
  C_SEPARATOR      = ' - ';
  C_TEMP_FOLDER    = 'HappyVerse';
  C_TEMP_STAMP     = 'yyyymmdd-hhnnsszzz';
  C_INVALID_CHARS  = '\/:*?"<>|';
  C_ERROR_LAYOUT   = 'The report layout could not be read.';

type
  TPrintLine = record
    Kind: string;
    Cells: TArray<string>;
  end;

  TPrintColumn = record
    Width: Integer;
    Align: THFlxAlignment;
    IsBold: Boolean;
    /// İki yanında çizgi vardır.
    HasLine: Boolean;
    IsDate: Boolean;
  end;

  /// Satır türünün görünüşü; alanların anlamı Sql\161 TransferReportPrints'tedir.
  TPrintStyle = record
    Height: Double;
    Lines: string;
    Bold: TArray<string>;
    Size: TArray<string>;
    Align: TArray<string>;
    Images: TArray<string>;
    IsPlain: Boolean;
    IsRepeat: Boolean;
    IsWrap: Boolean;
  end;

  /// Bir belge. Her Page satırı yeni bir sayfadır (worksheet): başlık satırları onun bütün kâğıtlarında yinelenir.
  TReportDocument = class
  strict private
    FColumns: TArray<TPrintColumn>;
    FFooter: string;
    /// Hücre biçimleri: tür, kolon ve kenarlar -> FlexCel numarası
    FFormats: TDictionary<string, Integer>;
    FHasBox: Boolean;
    FHead: TArray<string>;
    FHeader: string;
    /// Sayfa başının satırları (Repeat) yazılıyor.
    FIsHeading: Boolean;
    FImages: TObjectDictionary<string, TBytesStream>;
    FIsFirst: Boolean;
    FLogo: string;
    FRow: Integer;
    FSize: Double;
    FSpans: TDictionary<string, TArray<Integer>>;
    FStyles: TDictionary<string, TPrintStyle>;
    FTitles: TArray<string>;
    FXls: TXlsFile;
    procedure AddImage(const AName: string; ATop: Integer; ALeft: Integer; ABottom: Integer; ARight: Integer);
    function CellFormat(const AKind: string; ACell: Integer; AColumn: Integer; AIsFirst: Boolean;
      AIsLast: Boolean): Integer;
    procedure CloseHeading;
    procedure Draw(ALine: TPrintLine);
    procedure ReadLayout(const AText: string);
    procedure StartPage(const ATitles: TArray<string>);
    procedure WriteImages(const ANames: TArray<string>; AFirst: Integer; ALast: Integer);
    procedure WriteLine(const AKind: string; const ACells: TArray<string>);
  public
    constructor Create(const AUserName: string);
    destructor Destroy; override;
    procedure Save(const ALines: TArray<TPrintLine>; const AFileName: string);
  end;

function ReadTexts(AValue: TJSONValue): TArray<string>;
var
  LIndex: Integer;
begin
  Result := nil;
  if AValue is TJSONArray then
  begin
    SetLength(Result, TJSONArray(AValue).Count);
    for LIndex := 0 to High(Result) do
      Result[LIndex] := TJSONArray(AValue).Items[LIndex].Value;
  end;
end;

// Hücre sırasıyla verilen değerlerin sonuncusu sonraki hücrelerde de geçerlidir; hiç yoksa ADefault.
function CellValue(const AValues: TArray<string>; ACell: Integer; const ADefault: string): string;
begin
  Result := ADefault;
  if Length(AValues) > 0 then
    Result := AValues[Min(ACell, High(AValues))];
end;

function ReadNumber(const AText: string): Double;
begin
  if not TryStrToFloat(AText, Result, TFormatSettings.Invariant) then
    raise EArgumentException.Create(C_ERROR_LAYOUT);
end;

function ReadAlign(const AText: string): THFlxAlignment;
begin
  Result := THFlxAlignment.left;
  if AText = C_ALIGN_CENTER then
    Result := THFlxAlignment.center
  else if AText = C_ALIGN_RIGHT then
    Result := THFlxAlignment.right;
end;

function ReadStyle(AValue: TJSONValue): TPrintStyle;
var
  LStyle: TJSONObject;
begin
  if not (AValue is TJSONObject) then
    raise EArgumentException.Create(C_ERROR_LAYOUT);
  LStyle          := TJSONObject(AValue);
  Result.Height   := ReadNumber(TJsonHelper.Str(LStyle, 'Height'));
  Result.Lines    := TJsonHelper.Str(LStyle, 'Lines');
  Result.Bold     := ReadTexts(LStyle.Values['Bold']);
  Result.Size     := ReadTexts(LStyle.Values['Size']);
  Result.Align    := ReadTexts(LStyle.Values['Align']);
  Result.Images   := ReadTexts(LStyle.Values['Images']);
  Result.IsPlain  := TJsonHelper.Int(LStyle, 'Plain') = 1;
  Result.IsRepeat := TJsonHelper.Int(LStyle, 'Repeat') = 1;
  Result.IsWrap   := TJsonHelper.Int(LStyle, 'Wrap') = 1;
end;

function ReadLines(const APages: TArray<string>): TArray<TPrintLine>;
var
  LLines: TList<TPrintLine>;
  LPage: string;
begin
  LLines := TList<TPrintLine>.Create;
  try
    for LPage in APages do
      ReadItems(LPage,
        procedure(ARow: TJSONObject)
        var
          LCells: TJSONValue;
          LLine: TPrintLine;
        begin
          LLine.Kind := TJsonHelper.Str(ARow, 'Kind');
          // Yerleşim bir nesnedir; metin olarak kalır, ReadLayout okur.
          if LLine.Kind = C_KIND_LAYOUT then
            LLine.Cells := [TJsonHelper.Str(ARow, 'Cells')]
          else
          begin
            LCells := TJSONObject.ParseJSONValue(TJsonHelper.Str(ARow, 'Cells'));
            try
              LLine.Cells := ReadTexts(LCells);
            finally
              LCells.Free;
            end;
          end;
          LLines.Add(LLine);
        end);
    Result := LLines.ToArray;
  finally
    LLines.Free;
  end;
end;

// "2026-09-01 - Salı", "2026-09-01 - 2026-09-07": günler bilgisayarın biçimiyle yazılır.
function TitleText(const AText: string): string;
var
  LPart: string;
  LParts: TArray<string>;
begin
  LParts := nil;
  for LPart in AText.Split([C_SEPARATOR]) do
    LParts := LParts + [TDateText.Show(LPart)];
  Result := string.Join(C_SEPARATOR, LParts);
end;

{ TReportDocument }

constructor TReportDocument.Create(const AUserName: string);
var
  LComputer: string;
begin
  inherited Create;
  FFormats  := TDictionary<string, Integer>.Create;
  FSpans    := TDictionary<string, TArray<Integer>>.Create;
  FStyles   := TDictionary<string, TPrintStyle>.Create;
  FImages   := TObjectDictionary<string, TBytesStream>.Create([doOwnsValues]);
  FXls      := TXlsFile.Create(1, TExcelFileFormat.v2019, True);
  LComputer := GetEnvironmentVariable('COMPUTERNAME');
  // Başlık ve altbilgide "&" biçim işaretidir.
  FHeader   := Format(C_HEADER, [FormatDateTime(C_DATE_TIME, Now)]);
  FFooter   := Format(C_FOOTER, [C_COPYRIGHT, string.Join(', ', [AUserName, LComputer]).Replace('&', '&&')]);
  FIsFirst  := True;
end;

destructor TReportDocument.Destroy;
begin
  FXls.Free;
  FImages.Free;
  FStyles.Free;
  FSpans.Free;
  FFormats.Free;
  inherited;
end;

procedure TReportDocument.ReadLayout(const AText: string);
var
  LColumn: TPrintColumn;
  LFields: TArray<string>;
  LItem: TJSONValue;
  LLayout: TJSONObject;
  LPair: TJSONPair;
  LRoot: TJSONValue;
  LSpan: string;
  LSpans: TArray<Integer>;
begin
  LRoot := TJSONObject.ParseJSONValue(AText);
  try
    if not (LRoot is TJSONObject) then
      raise EArgumentException.Create(C_ERROR_LAYOUT);
    LLayout := TJSONObject(LRoot);
    FLogo   := TJsonHelper.Str(LLayout, 'Logo');
    FHasBox := TJsonHelper.Int(LLayout, 'Box') = 1;
    FHead   := ReadTexts(LLayout.Values['Head']);
    FTitles := ReadTexts(LLayout.Values['Titles']);
    FSize   := ReadNumber(TJsonHelper.Str(LLayout, 'Size'));
    if not (LLayout.Values['Columns'] is TJSONArray) or not (LLayout.Values['Spans'] is TJSONObject) or
      not (LLayout.Values['Styles'] is TJSONObject) then
      raise EArgumentException.Create(C_ERROR_LAYOUT);
    for LItem in TJSONArray(LLayout.Values['Columns']) do
    begin
      LFields := ReadTexts(LItem);
      if Length(LFields) <> C_COLUMN_FIELDS then
        raise EArgumentException.Create(C_ERROR_LAYOUT);
      LColumn.Width := StrToInt(LFields[0]);
      LColumn.Align := ReadAlign(LFields[1]);
      LColumn.IsBold  := LFields[2] = '1';
      LColumn.HasLine := LFields[3] = '1';
      LColumn.IsDate  := LFields[4] = '1';
      FColumns := FColumns + [LColumn];
    end;
    for LPair in TJSONObject(LLayout.Values['Spans']) do
    begin
      LSpans := nil;
      for LSpan in ReadTexts(LPair.JsonValue) do
        LSpans := LSpans + [StrToInt(LSpan)];
      FSpans.Add(LPair.JsonString.Value, LSpans);
    end;
    for LPair in TJSONObject(LLayout.Values['Styles']) do
      FStyles.Add(LPair.JsonString.Value, ReadStyle(LPair.JsonValue));
  finally
    LRoot.Free;
  end;
end;

// Resim aralığın ortasında, kendi oranıyladır. Aralığın içinde biter: yandaki kolona değen resim kâğıdı genişletir.
procedure TReportDocument.AddImage(const AName: string; ATop: Integer; ALeft: Integer; ABottom: Integer;
  ARight: Integer);
var
  LImage: TUIImage;
  LResource: TResourceStream;
  LStream: TBytesStream;
begin
  if not FImages.TryGetValue(AName, LStream) then
  begin
    LResource := TResourceStream.Create(HInstance, C_LOGO_PREFIX + AName, RT_RCDATA);
    try
      LStream := TBytesStream.Create;
      FImages.Add(AName, LStream);
      LStream.CopyFrom(LResource, 0);
    finally
      LResource.Free;
    end;
  end;
  LStream.Position := 0;
  LImage := TUIImage.FromStream(LStream);
  try
    LStream.Position := 0;
    FXls.AddImage(LStream, TXlsImgType.Png, TImageProperties_Create(
      TClientAnchor.CreateKeepingAspectRatio(LImage, TFlxAnchorType.MoveAndDontResize, ATop, 0, ALeft, 0,
      ABottom, C_ROW_END, ARight, C_COLUMN_END, TFlexCelImageVertAlign.Center, TFlexCelImageHorizAlign.Center,
      FXls), ''));
  finally
    LImage.Free;
  end;
end;

// ACell hücrenin satırdaki sırası, AColumn kolondur (ikisi de 0'dan); AIsFirst ve AIsLast kolonun hücredeki yeridir.
function TReportDocument.CellFormat(const AKind: string; ACell: Integer; AColumn: Integer; AIsFirst: Boolean;
  AIsLast: Boolean): Integer;
var
  LFormat: TFlxFormat;
  LHasSides: Boolean;
  LIsGrid: Boolean;
  LKey: string;
  LStyle: TPrintStyle;
  LThin: TFlxOneBorder;
begin
  LKey := Format('%s|%d|%d', [AKind, ACell, AColumn]);
  if not FFormats.TryGetValue(LKey, Result) then
  begin
    LStyle              := FStyles[AKind];
    LThin               := TFlxOneBorder.Create(TFlxBorderStyle.Thin, TExcelColor.Automatic);
    LFormat             := FXls.GetDefaultFormat;
    LFormat.Font.Name   := C_FONT;
    LFormat.Font.Size20 := Round(FSize * C_POINT_UNIT);
    if Length(LStyle.Size) > 0 then
      LFormat.Font.Size20 := Round(ReadNumber(CellValue(LStyle.Size, ACell, '')) * C_POINT_UNIT);
    if CellValue(LStyle.Bold, ACell, IfThen(FColumns[AColumn].IsBold, '1', '0')) = '1' then
      LFormat.Font.Style := [TFlxFontStyles.Bold];
    LFormat.HAlignment := FColumns[AColumn].Align;
    if Length(LStyle.Align) > 0 then
      LFormat.HAlignment := ReadAlign(CellValue(LStyle.Align, ACell, ''));
    LFormat.VAlignment := TVFlxAlignment.center;
    if LStyle.IsWrap then
    begin
      LFormat.WrapText   := True;
      LFormat.VAlignment := TVFlxAlignment.top;
    end;
    LIsGrid   := LStyle.Lines.Contains(C_LINE_GRID);
    LHasSides := FColumns[AColumn].HasLine and not LStyle.IsPlain;
    if LIsGrid or LStyle.Lines.Contains(C_LINE_TOP) then
      LFormat.Borders.Top := LThin;
    if LIsGrid or LStyle.Lines.Contains(C_LINE_BOTTOM) then
      LFormat.Borders.Bottom := LThin;
    LIsGrid := LIsGrid or LStyle.Lines.Contains(C_LINE_SIDES);
    if LHasSides or (LIsGrid and AIsFirst) or (FHasBox and (AColumn = 0)) then
      LFormat.Borders.Left := LThin;
    if LHasSides or (LIsGrid and AIsLast) or (FHasBox and (AColumn = High(FColumns))) then
      LFormat.Borders.Right := LThin;
    Result := FXls.AddFormat(LFormat);
    FFormats.Add(LKey, Result);
  end;
end;

// Sola yaslı metin yanındaki boş hücrelerin üstüne taşar; yalnızca ortalanan, sağa yaslı ya da alt satıra geçen metnin
// hücreleri birleştirilir (binlerce birleşim yavaştır).
procedure TReportDocument.WriteLine(const AKind: string; const ACells: TArray<string>);
var
  LCell: Integer;
  LColumn: Integer;
  LFormat: Integer;
  LLast: Integer;
  LSpans: TArray<Integer>;
  LStep: Integer;
  LStyle: TPrintStyle;
  LText: string;
begin
  if not FStyles.TryGetValue(AKind, LStyle) then
    raise EArgumentException.Create(C_ERROR_LAYOUT);
  if not FSpans.TryGetValue(AKind, LSpans) then
    LSpans := nil;
  FXls.SetRowHeight(FRow, Round(LStyle.Height * C_POINT_UNIT));
  LColumn := 0;
  for LCell := 0 to High(ACells) do
  begin
    LLast := LColumn;
    if LCell <= High(LSpans) then
      LLast := LColumn + LSpans[LCell] - 1;
    LLast := Min(LLast, High(FColumns));
    for LStep := LColumn to LLast do
      FXls.SetCellFormat(FRow, LStep + 1, CellFormat(AKind, LCell, LStep, LStep = LColumn, LStep = LLast));
    if (LColumn <= High(FColumns)) and (ACells[LCell] <> '') then
    begin
      LText := ACells[LCell];
      if FColumns[LColumn].IsDate then
        LText := TDateText.Show(LText);
      LFormat := CellFormat(AKind, LCell, LColumn, True, LLast = LColumn);
      FXls.SetCellValue(FRow, LColumn + 1, LText, LFormat);
      if (LLast > LColumn) and (LStyle.IsWrap or (FXls.GetFormat(LFormat).HAlignment <> THFlxAlignment.left)) then
        FXls.MergeCells(FRow, LColumn + 1, FRow, LLast + 1);
    end;
    if (LCell = High(ACells)) and (Length(LStyle.Images) > 0) then
      WriteImages(LStyle.Images, LColumn, LLast);
    LColumn := LLast + 1;
  end;
  Inc(FRow);
end;

// Resimler hücrenin genişliğini eşit paylaşır. Kolonlar 0'dandır.
procedure TReportDocument.WriteImages(const ANames: TArray<string>; AFirst: Integer; ALast: Integer);
var
  LColumn: Integer;
  LEnd: Integer;
  LImage: Integer;
  LStart: Integer;
  LTotal: Integer;
  LWidth: Integer;
begin
  LTotal := 0;
  for LColumn := AFirst to ALast do
    Inc(LTotal, FColumns[LColumn].Width);
  LStart := AFirst;
  LWidth := 0;
  for LImage := 0 to High(ANames) do
  begin
    LEnd := LStart;
    Inc(LWidth, FColumns[LStart].Width);
    while (LEnd < ALast) and ((LImage = High(ANames)) or
      (LWidth + FColumns[LEnd + 1].Width <= LTotal * (LImage + 1) / Length(ANames))) do
    begin
      Inc(LEnd);
      Inc(LWidth, FColumns[LEnd].Width);
    end;
    AddImage(ANames[LImage], FRow, LStart + 1, FRow, LEnd + 1);
    LStart := Min(LEnd + 1, ALast);
  end;
end;

procedure TReportDocument.StartPage(const ATitles: TArray<string>);
var
  LFormat: TFlxFormat;
  LIndex: Integer;
  LLogoColumn: Integer;
  LTitle: Double;
  LTotal: Integer;
  LWidth: Integer;
begin
  if not FIsFirst then
  begin
    FXls.AddSheet;
    FXls.ActiveSheet := FXls.SheetCount;
  end;
  FIsFirst := False;
  LTotal   := 0;
  for LIndex := 0 to High(FColumns) do
    Inc(LTotal, FColumns[LIndex].Width);
  LWidth      := 0;
  LLogoColumn := 1;
  for LIndex := 0 to High(FColumns) do
  begin
    FXls.SetColWidth(LIndex + 1, Round(FColumns[LIndex].Width * C_PAGE_WIDTH / LTotal * C_COLUMN_PIXEL));
    Inc(LWidth, FColumns[LIndex].Width);
    if LWidth <= LTotal * C_LOGO_WIDTH then
      LLogoColumn := LIndex + 1;
  end;
  FXls.PrintPaperSize := TPaperSize.A4;
  FXls.PrintLandscape := False;
  // Kolonlar her koşulda bir kâğıdın genişliğine sığar; aşağı doğru kâğıt sayısı serbesttir (0).
  FXls.PrintToFit                   := True;
  FXls.PrintNumberOfHorizontalPages := 1;
  FXls.PrintNumberOfVerticalPages   := 0;
  FXls.SetPrintMargins(TXlsMargins.Create(C_MARGIN_SIDE, C_MARGIN_TOP, C_MARGIN_SIDE, C_MARGIN_BOTTOM, C_MARGIN_EDGE,
    C_MARGIN_EDGE));
  FXls.PageHeader := FHeader;
  FXls.PageFooter := FFooter;
  for LIndex := 0 to High(FTitles) do
  begin
    LTitle              := ReadNumber(FTitles[LIndex]);
    LFormat             := FXls.GetDefaultFormat;
    LFormat.Font.Name   := C_FONT;
    LFormat.Font.Size20 := Round(LTitle * C_POINT_UNIT);
    LFormat.HAlignment  := THFlxAlignment.center;
    LFormat.VAlignment  := TVFlxAlignment.center;
    FXls.SetRowHeight(LIndex + 1, Round(LTitle * C_TITLE_FACTOR * C_POINT_UNIT));
    FXls.MergeCells(LIndex + 1, 1, LIndex + 1, Length(FColumns));
    if LIndex <= High(ATitles) then
      FXls.SetCellValue(LIndex + 1, 1, TitleText(ATitles[LIndex]), FXls.AddFormat(LFormat));
  end;
  AddImage(FLogo, 1, 1, Length(FTitles), LLogoColumn);
  FRow       := Length(FTitles) + 1;
  FIsHeading := True;
end;

// Kolon başlığı sayfa başının son satırıdır; buraya kadarki satırlar her kâğıtta yinelenir.
procedure TReportDocument.CloseHeading;
begin
  if Length(FHead) > 0 then
    WriteLine(C_KIND_HEAD, FHead);
  FXls.SetNamedRange(TXlsNamedRange.Create(TXlsNamedRange.GetInternalName(TInternalNameRange.Print_Titles),
    FXls.ActiveSheet, 0, Format('=$1:$%d', [FRow - 1])));
  FIsHeading := False;
end;

procedure TReportDocument.Draw(ALine: TPrintLine);
var
  LStyle: TPrintStyle;
begin
  if ALine.Kind = C_KIND_PAGE then
    StartPage(ALine.Cells)
  else if ALine.Kind = C_KIND_BREAK then
    FXls.InsertHPageBreak(FRow - 1, True)
  else
  begin
    if FIsHeading and not (FStyles.TryGetValue(ALine.Kind, LStyle) and LStyle.IsRepeat) then
      CloseHeading;
    WriteLine(ALine.Kind, ALine.Cells);
  end;
end;

procedure TReportDocument.Save(const ALines: TArray<TPrintLine>; const AFileName: string);
var
  LIndex: Integer;
  LPdf: TFlexCelPdfExport;
  LStream: TFileStream;
begin
  ReadLayout(ALines[0].Cells[0]);
  for LIndex := 1 to High(ALines) do
    Draw(ALines[LIndex]);
  LPdf := TFlexCelPdfExport.Create(FXls, True);
  try
    LPdf.FontEmbed := TFontEmbed.Embed;
    LStream := TFileStream.Create(AFileName, fmCreate);
    try
      LPdf.BeginExport(LStream);
      LPdf.ExportAllVisibleSheets(False, '');
      LPdf.EndExport;
    finally
      LStream.Free;
    end;
  finally
    LPdf.Free;
  end;
end;

{ TReportPrint }

class function TReportPrint.TempFileName(const AName: string): string;
var
  LChar: Char;
  LFolder: string;
  LName: string;
begin
  LName := AName;
  for LChar in C_INVALID_CHARS do
    LName := LName.Replace(LChar, '_');
  LFolder := TPath.Combine(TPath.GetTempPath, C_TEMP_FOLDER);
  TDirectory.CreateDirectory(LFolder);
  Result := TPath.Combine(LFolder, Format('%s %s.pdf', [Trim(LName), FormatDateTime(C_TEMP_STAMP, Now)]));
end;

class function TReportPrint.SaveToPdf(const APages: TArray<string>; const AFileName: string;
  const AUserName: string): Boolean;
var
  LDocument: TReportDocument;
  LLines: TArray<TPrintLine>;
begin
  LLines := ReadLines(APages);
  Result := Length(LLines) > 1;
  if Result then
  begin
    LDocument := TReportDocument.Create(AUserName);
    try
      LDocument.Save(LLines, AFileName);
    finally
      LDocument.Free;
    end;
  end;
end;

end.
