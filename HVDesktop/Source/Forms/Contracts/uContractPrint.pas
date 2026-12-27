unit uContractPrint;

interface

uses
  System.JSON;

type
  /// Kontrat çıktısı (eski sistemin "Hotel Contract" belgesi): PDF ya da Excel. Satırları sunucu sırasıyla verir
  /// (Sql\119 GetContractPrintsList); yerleşim şablondadır (Assets\Reports\ContractPrint.xlsx, RCDATA
  /// HV_CONTRACT_PRINT; değişirse Assets\HVReports.rc yeniden derlenir). Şablonun "Blocks" sayfasında her satır
  /// türünün Block_... adlı bloğu, "Contract" sayfasında kâğıt ayarları vardır.
  /// Etiketler: <#Ad> metin, <#Ad:n> sayı (sayı değilse metin), <#Ad:d> tarih.
  TContractPrintLine = record
    Block: string;
    /// Bloktaki etiketlerin değerleri (JSON nesnesi)
    Cells: string;
    /// Bloğun ilk satırının yüksekliği (punto); 0 ise şablondaki
    RowHeight: Double;
  end;

  TContractPrint = class
  public
    /// Sunucunun liste yanıtından satırları okur.
    class function ReadLines(const AJson: string): TArray<TContractPrintLine>; static;
    /// Kaydet penceresini açar. Önerilen ad eski çıktınınkidir ("Otel W26-27 ATK"). Kullanıcı vazgeçerse '' döner.
    class function AskFileName(const ALines: TArray<TContractPrintLine>; AExcel: Boolean): string; static;
    /// Yazıcıya gidecek PDF'in geçici klasördeki adı. Her çağrıda başkadır: önceki belge hâlâ açık olabilir.
    class function TempFileName(const ALines: TArray<TContractPrintLine>): string; static;
    /// Belgeyi yazar; türünü dosyanın uzantısı belirler. AMark boş değilse her sayfanın köşegenine filigran olarak
    /// yazılır. Arka plan thread'inden çağrılabilir.
    class procedure SaveToFile(const ALines: TArray<TContractPrintLine>; const AFileName: string;
      const AMark: string = ''); static;
  end;

implementation

uses
  Winapi.GDIPAPI,
  Winapi.GDIPOBJ,
  Winapi.GDIPUTIL,
  Winapi.Windows,
  System.Classes,
  System.DateUtils,
  System.Generics.Collections,
  System.IOUtils,
  System.Math,
  System.SysUtils,
  Vcl.Dialogs,
  VCL.FlexCel.Core,
  FlexCel.XlsAdapter,
  FlexCel.Render,
  FlexCel.Pdf,
  uJsonHelper;

const
  C_RESOURCE_TEMPLATE = 'HV_CONTRACT_PRINT';
  C_SHEET_CONTRACT    = 'Contract';
  C_SHEET_BLOCKS      = 'Blocks';
  C_BLOCK_PREFIX      = 'Block_';
  C_BLOCK_HEADER      = 'Header';
  C_BLOCK_PAGE_BREAK  = 'PageBreak';
  C_ANY_SHEET         = -1;
  C_TAG_START         = '<#';
  C_TAG_END           = '>';
  C_TAG_KIND          = ':';
  // "Geçersiz" damgası: resmin genişliği (piksel), yazının köşegene oranı ve rengi
  C_MARK_WIDTH        = 1600;
  C_MARK_MIN_HEIGHT   = 60;
  C_MARK_SHORT        = 0.6;     // köşegendeki yazı resmin bu payından kısaysa yatay yazılır
  C_MARK_FONT         = 'Arial';
  C_MARK_TRIAL        = 100;
  C_MARK_SHARE        = 0.75;
  C_MARK_ALPHA        = 105;
  C_MARK_GRAY         = 80;
  C_ROW_PIXEL         = 15;
  C_COLUMN_PIXEL      = 256 / 7;
  C_TITLE_ROWS        = 4;       // şablonun her sayfada yinelenen satırları (Print_Titles)
  C_ERROR_MARK        = 'The document could not be marked as invalid.';
  C_KIND_NUMBER       = 'n';
  C_KIND_DATE         = 'd';
  C_ROW_HEIGHT_UNIT   = 20;      // FlexCel satır yüksekliği: puntonun 1/20'si
  C_EXTENSION_PDF     = 'pdf';
  C_EXTENSION_EXCEL   = 'xlsx';
  C_FILTER_PDF        = 'PDF document (*.pdf)|*.pdf';
  C_FILTER_EXCEL      = 'Excel workbook (*.xlsx)|*.xlsx';
  C_TEMP_FOLDER       = 'HappyVerse';
  C_TEMP_STAMP        = 'yyyymmdd-hhnnsszzz';
  C_DATE_LENGTH       = 10;      // yyyy-mm-dd
  C_INVALID_CHARS     = '\/:*?"<>|';
  // Altbilgi: solda operatörün, sağda otelin imza yetkilisi ve adı; sağ altta sayfa numarası
  C_FOOTER            = '&L%s'#10'%s&R%s'#10'%s'#10'&P/&N';

type
  TPrintCell = record
    Row: Integer;
    Col: Integer;
    XF: Integer;
    Value: TCellValue;
    /// Etiketli hücrenin metni; etiketi yoksa boştur
    Tag: string;
  end;

  TPrintMerge = record
    Top: Integer;
    Left: Integer;
    Bottom: Integer;
    Right: Integer;
  end;

  /// Şablon bloğu; satırlar bloğun başından sayılır (ilk satır 0).
  TPrintBlock = record
    Heights: TArray<Integer>;
    Cells: TArray<TPrintCell>;
    Merges: TArray<TPrintMerge>;
  end;

  TPrintBlocks = TDictionary<string, TPrintBlock>;

// Etkin sayfadaki (Blocks) bloğu okur.
function ReadBlock(AXls: TXlsFile; const ARange: TXlsNamedRange): TPrintBlock;
var
  LBounds: TXlsCellRange;
  LCell: TPrintCell;
  LCol: Integer;
  LMerge: TPrintMerge;
  LRow: Integer;
begin
  Result := Default(TPrintBlock);
  SetLength(Result.Heights, ARange.Bottom - ARange.Top + 1);
  for LRow := ARange.Top to ARange.Bottom do
  begin
    Result.Heights[LRow - ARange.Top] := AXls.GetRowHeight(LRow);
    for LCol := ARange.Left to ARange.Right do
    begin
      LCell       := Default(TPrintCell);
      LCell.Row   := LRow - ARange.Top;
      LCell.Col   := LCol;
      LCell.Value := AXls.GetCellValue(LRow, LCol);
      LCell.XF    := AXls.GetCellVisibleFormat(LRow, LCol);
      if LCell.Value.IsString and string(LCell.Value.ToString).Contains(C_TAG_START) then
        LCell.Tag := LCell.Value.ToString;
      Result.Cells := Result.Cells + [LCell];

      LBounds := AXls.CellMergedBounds(LRow, LCol);
      if (LBounds.Top = LRow) and (LBounds.Left = LCol) and not LBounds.IsOneCell then
      begin
        LMerge.Top    := LCell.Row;
        LMerge.Left   := LCol;
        LMerge.Bottom := LBounds.Bottom - ARange.Top;
        LMerge.Right  := LBounds.Right;
        Result.Merges := Result.Merges + [LMerge];
      end;
    end;
  end;
end;

// Çıktıda kullanılan blokları okur, sonra adlarını ve sayfalarını çalışma kitabından kaldırır. Hücre biçimleri kitapta
// kalır. Etkin sayfa Contract olur.
procedure TakeBlocks(AXls: TXlsFile; const ALines: TArray<TContractPrintLine>; ABlocks: TPrintBlocks);
var
  LIndex: Integer;
  LLine: TContractPrintLine;
begin
  AXls.ActiveSheetByName := C_SHEET_BLOCKS;
  for LLine in ALines do
  begin
    if (LLine.Block <> C_BLOCK_PAGE_BREAK) and not ABlocks.ContainsKey(LLine.Block) then
      ABlocks.Add(LLine.Block, ReadBlock(AXls, AXls.GetNamedRange(C_BLOCK_PREFIX + LLine.Block, C_ANY_SHEET)));
  end;
  for LIndex := AXls.NamedRangeCount downto 1 do
  begin
    if AXls.GetNamedRange(LIndex).Name.StartsWith(C_BLOCK_PREFIX) then
      AXls.DeleteNamedRange(LIndex);
  end;
  AXls.DeleteSheet(C_SHEET_BLOCKS);
  AXls.ActiveSheetByName := C_SHEET_CONTRACT;
end;

// "<#Ad:n>" içinden adı ve türü ayırır; AStart etiketin metindeki yeridir. Etiket yoksa False.
function FindTag(const AText: string; out AStart: Integer; out ALength: Integer; out AName: string;
  out AKind: string): Boolean;
var
  LEnd: Integer;
  LParts: TArray<string>;
begin
  AStart  := AText.IndexOf(C_TAG_START);
  ALength := 0;
  AName   := '';
  AKind   := '';
  Result  := False;
  if AStart < 0 then
    Exit;
  LEnd := AText.IndexOf(C_TAG_END, AStart);
  if LEnd > AStart then
  begin
    ALength := LEnd - AStart + 1;
    LParts  := AText.Substring(AStart + Length(C_TAG_START), ALength - Length(C_TAG_START) - Length(C_TAG_END))
      .Split([C_TAG_KIND]);
    AName  := LParts[0];
    if Length(LParts) > 1 then
      AKind := LParts[1];
    Result := True;
  end;
end;

// Etiketli hücreyi yazar. Hücre tek etiketse değer kendi türüyle (sayı, tarih), değilse metnin içine yazılır.
procedure WriteTag(AXls: TXlsFile; ARow: Integer; const ACell: TPrintCell; AValues: TJSONObject);
var
  LDate: TDateTime;
  LKind: string;
  LLength: Integer;
  LName: string;
  LNumber: Double;
  LStart: Integer;
  LText: string;
  LValue: string;
begin
  LText := ACell.Tag;
  LKind := '';
  if FindTag(LText, LStart, LLength, LName, LKind) and (LLength = LText.Length) then
    LText := TJsonHelper.Str(AValues, LName)
  else
  begin
    LKind := '';
    while FindTag(LText, LStart, LLength, LName, LValue) do
      LText := LText.Remove(LStart, LLength).Insert(LStart, TJsonHelper.Str(AValues, LName));
  end;

  if LText = '' then
    AXls.SetCellFormat(ARow, ACell.Col, ACell.XF)
  else if (LKind = C_KIND_NUMBER) and TryStrToFloat(LText, LNumber, TFormatSettings.Invariant) then
    AXls.SetCellValue(ARow, ACell.Col, LNumber, ACell.XF)
  else if (LKind = C_KIND_DATE) and TryISO8601ToDate(Copy(LText, 1, C_DATE_LENGTH), LDate) then
    AXls.SetCellValue(ARow, ACell.Col, LDate, ACell.XF)
  else
    AXls.SetCellValue(ARow, ACell.Col, LText, ACell.XF);
end;

procedure WriteBlock(AXls: TXlsFile; ATop: Integer; const ABlock: TPrintBlock; const ALine: TContractPrintLine);
var
  LCell: TPrintCell;
  LMerge: TPrintMerge;
  LRow: Integer;
  LValues: TJSONValue;
begin
  LValues := TJSONObject.ParseJSONValue(ALine.Cells);
  try
    if not (LValues is TJSONObject) then
      raise EArgumentException.CreateFmt('The print line "%s" has no valid cells.', [ALine.Block]);
    for LRow := 0 to High(ABlock.Heights) do
      AXls.SetRowHeight(ATop + LRow, ABlock.Heights[LRow]);
    if ALine.RowHeight > 0 then
      AXls.SetRowHeight(ATop, Round(ALine.RowHeight * C_ROW_HEIGHT_UNIT));
    for LCell in ABlock.Cells do
    begin
      if LCell.Tag <> '' then
        WriteTag(AXls, ATop + LCell.Row, LCell, TJSONObject(LValues))
      else if LCell.Value.IsEmpty then
        AXls.SetCellFormat(ATop + LCell.Row, LCell.Col, LCell.XF)
      else
        AXls.SetCellValue(ATop + LCell.Row, LCell.Col, LCell.Value, LCell.XF);
    end;
    for LMerge in ABlock.Merges do
      AXls.MergeCells(ATop + LMerge.Top, LMerge.Left, ATop + LMerge.Bottom, LMerge.Right);
  finally
    LValues.Free;
  end;
end;

// Başlık satırının değeri; altbilgi ve dosya adı oradan gelir.
function HeaderValue(const ALines: TArray<TContractPrintLine>; const AName: string): string;
var
  LLine: TContractPrintLine;
  LValues: TJSONValue;
begin
  Result := '';
  for LLine in ALines do
  begin
    if LLine.Block = C_BLOCK_HEADER then
    begin
      LValues := TJSONObject.ParseJSONValue(LLine.Cells);
      try
        if LValues is TJSONObject then
          Result := TJsonHelper.Str(TJSONObject(LValues), AName);
      finally
        LValues.Free;
      end;
    end;
  end;
end;

// Altbilgide "&" biçim işaretidir; metindeki "&&" yazılır (Resort & Spa).
function FooterValue(const ALines: TArray<TContractPrintLine>; const AName: string): string;
begin
  Result := HeaderValue(ALines, AName).Replace('&', '&&');
end;

procedure SavePdf(AXls: TXlsFile; const AFileName: string);
var
  LPdf: TFlexCelPdfExport;
begin
  LPdf := TFlexCelPdfExport.Create(AXls, True);
  try
    // Karşı tarafın bilgisayarında yazı tipi olmayabilir; onay işareti Wingdings 2'dir.
    LPdf.FontEmbed := TFontEmbed.Embed;
    LPdf.Export(AFileName);
  finally
    LPdf.Free;
  end;
end;

class function TContractPrint.ReadLines(const AJson: string): TArray<TContractPrintLine>;
var
  LIndex: Integer;
  LItem: TJSONValue;
  LItems: TJSONValue;
  LLine: TContractPrintLine;
  LRoot: TJSONValue;
begin
  Result := nil;
  LRoot  := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := nil;
    if LRoot is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LRoot), 'items');
    if LItems is TJSONArray then
    begin
      for LIndex := 0 to TJSONArray(LItems).Count - 1 do
      begin
        LItem := TJSONArray(LItems).Items[LIndex];
        if LItem is TJSONObject then
        begin
          LLine.Block     := TJsonHelper.Str(TJSONObject(LItem), 'Block');
          LLine.Cells     := TJsonHelper.Str(TJSONObject(LItem), 'Cells');
          LLine.RowHeight := StrToFloatDef(TJsonHelper.Str(TJSONObject(LItem), 'RowHeight'), 0,
            TFormatSettings.Invariant);
          Result := Result + [LLine];
        end;
      end;
    end;
  finally
    LRoot.Free;
  end;
end;

// Belgenin adı (uzantısız); revizyonda " R2" eklenir.
function DocumentName(const ALines: TArray<TContractPrintLine>): string;
var
  LChar: Char;
  LRevision: string;
begin
  Result    := Format('%s %s %s', [HeaderValue(ALines, 'HotelName'), HeaderValue(ALines, 'SeasonCode'),
    HeaderValue(ALines, 'OperatorCode')]);
  LRevision := HeaderValue(ALines, 'RevisionNo');
  if StrToIntDef(LRevision, 0) > 0 then
    Result := Result + ' R' + LRevision;
  for LChar in C_INVALID_CHARS do
    Result := Result.Replace(LChar, '_');
  Result := Trim(Result);
end;

class function TContractPrint.AskFileName(const ALines: TArray<TContractPrintLine>; AExcel: Boolean): string;
var
  LDialog: TSaveDialog;
begin
  Result  := '';
  LDialog := TSaveDialog.Create(nil);
  try
    if AExcel then
    begin
      LDialog.DefaultExt := C_EXTENSION_EXCEL;
      LDialog.Filter     := C_FILTER_EXCEL;
    end
    else
    begin
      LDialog.DefaultExt := C_EXTENSION_PDF;
      LDialog.Filter     := C_FILTER_PDF;
    end;
    LDialog.FileName := DocumentName(ALines) + '.' + LDialog.DefaultExt;
    LDialog.Options  := LDialog.Options + [ofOverwritePrompt, ofPathMustExist];
    if LDialog.Execute then
    begin
      Result := LDialog.FileName;
      if not SameText(ExtractFileExt(Result), '.' + LDialog.DefaultExt) then
        Result := Result + '.' + LDialog.DefaultExt;
    end;
  finally
    LDialog.Free;
  end;
end;

class function TContractPrint.TempFileName(const ALines: TArray<TContractPrintLine>): string;
var
  LFolder: string;
begin
  LFolder := TPath.Combine(TPath.GetTempPath, C_TEMP_FOLDER);
  TDirectory.CreateDirectory(LFolder);
  Result  := TPath.Combine(LFolder, Format('%s %s.%s', [DocumentName(ALines),
    FormatDateTime(C_TEMP_STAMP, Now), C_EXTENSION_PDF]));
end;

// Saydam zeminli PNG; yazı yarı saydam gridir. Resim sayfanın dolu alanının oranındadır (AHeight): yazı köşegen
// boyunca, sol alttan sağ üstedir; alan basıksa ve köşegende küçük kalıyorsa yataydır.
function DrawMark(const AText: string; AHeight: Integer; AStream: TStream): Boolean;
var
  LAngle: Double;
  LBitmap: TGPBitmap;
  LBounds: TGPRectF;
  LBrush: TGPSolidBrush;
  LEncoder: TGUID;
  LFont: TGPFont;
  LFormat: TGPStringFormat;
  LGraphics: TGPGraphics;
  LOrigin: TGPPointF;
  LScale: Double;

  // Deneme boyundaki yazının, açıyla döndürülünce resme sığacağı en büyük oranı; boyu köşegenin payını aşmaz.
  function FitScale(AAngle: Double): Double;
  begin
    Result := Min(C_MARK_WIDTH / (LBounds.Width * Cos(AAngle) + LBounds.Height * Sin(AAngle)),
      AHeight / (LBounds.Width * Sin(AAngle) + LBounds.Height * Cos(AAngle)));
    Result := Min(Result, C_MARK_SHARE * Hypot(C_MARK_WIDTH, AHeight) / LBounds.Width);
  end;

begin
  LOrigin.X := 0;
  LOrigin.Y := 0;
  LBitmap   := TGPBitmap.Create(C_MARK_WIDTH, AHeight, PixelFormat32bppARGB);
  try
    LGraphics := TGPGraphics.Create(LBitmap);
    try
      LFormat := TGPStringFormat.Create;
      try
        LGraphics.Clear(MakeColor(0, 0, 0, 0));
        LGraphics.SetTextRenderingHint(TextRenderingHintAntiAlias);
        LFormat.SetAlignment(StringAlignmentCenter);
        LFormat.SetLineAlignment(StringAlignmentCenter);
        LFont := TGPFont.Create(C_MARK_FONT, C_MARK_TRIAL, FontStyleBold, UnitPixel);
        try
          Result := (LGraphics.MeasureString(AText, -1, LFont, LOrigin, LFormat, LBounds) = Ok) and
            (LBounds.Width > 0) and (LBounds.Height > 0);
        finally
          LFont.Free;
        end;
        if Result then
        begin
          LAngle := ArcTan2(AHeight, C_MARK_WIDTH);
          LScale := FitScale(LAngle);
          if LScale * LBounds.Width < C_MARK_SHORT * C_MARK_WIDTH then
          begin
            LAngle := 0;
            LScale := FitScale(LAngle);
          end;
          LFont := TGPFont.Create(C_MARK_FONT, C_MARK_TRIAL * LScale, FontStyleBold, UnitPixel);
          try
            LBrush := TGPSolidBrush.Create(MakeColor(C_MARK_ALPHA, C_MARK_GRAY, C_MARK_GRAY, C_MARK_GRAY));
            try
              LGraphics.TranslateTransform(C_MARK_WIDTH / 2, AHeight / 2);
              LGraphics.RotateTransform(-RadToDeg(LAngle));
              Result := LGraphics.DrawString(AText, -1, LFont, LOrigin, LFormat, LBrush) = Ok;
            finally
              LBrush.Free;
            end;
          finally
            LFont.Free;
          end;
        end;
      finally
        LFormat.Free;
      end;
    finally
      LGraphics.Free;
    end;
    Result := Result and (GetEncoderClsid('image/png', LEncoder) >= 0) and
      (LBitmap.Save(TStreamAdapter.Create(AStream), LEncoder) = Ok);
  finally
    LBitmap.Free;
  end;
end;

// Aralığın oranındaki resmin yüksekliği (genişlik C_MARK_WIDTH). Satır 1/20 punto, kolon 1/256 karakterdir.
function MarkHeight(AXls: TXlsFile; const ARange: TXlsCellRange): Integer;
var
  LHeight: Double;
  LIndex: Integer;
  LWidth: Double;
begin
  LHeight := 0;
  LWidth  := 0;
  for LIndex := ARange.Top to ARange.Bottom do
    LHeight := LHeight + AXls.GetRowHeight(LIndex) / C_ROW_PIXEL;
  for LIndex := ARange.Left to ARange.Right do
    LWidth := LWidth + AXls.GetColWidth(LIndex) / C_COLUMN_PIXEL;
  Result := EnsureRange(Round(C_MARK_WIDTH * LHeight / Max(1, LWidth)), C_MARK_MIN_HEIGHT, C_MARK_WIDTH);
end;

// Basılacak sayfaların hücre aralıkları. ExportNext sayfayı işleyince aralığın başını sonraki sayfaya taşır: baş
// çağrıdan önce, son çağrıdan sonra okunur. Her sayfada yinelenen başlık satırları alınmaz: oradaki resim de yinelenir.
function PageRanges(AXls: TXlsFile): TArray<TXlsCellRange>;
var
  LExport: TFlexCelImgExport;
  LInfo: IImgExportInfo;
  LRange: TXlsCellRange;
  LStart: TXlsCellRange;
begin
  Result  := nil;
  LExport := TFlexCelImgExport.Create(AXls, False);
  try
    LInfo  := LExport.GetFirstPageExportInfo;
    LStart := LInfo.ActiveSheet.PagePrintRange;
    while LExport.ExportNext(nil, LInfo) do
    begin
      LRange      := LInfo.ActiveSheet.PagePrintRange;
      LRange.Top  := Max(LStart.Top, C_TITLE_ROWS + 1);
      LRange.Left := LStart.Left;
      if (LRange.Top >= 1) and (LRange.Left >= 1) and (LRange.Bottom >= LRange.Top) and
        (LRange.Right >= LRange.Left) then
        Result := Result + [LRange];
      LStart := LInfo.ActiveSheet.PagePrintRange;
    end;
    LInfo := nil;
  finally
    LExport.Free;
  end;
end;

// Damga hücrelerin üstünde bir resimdir, dolgulu fiyat tablosunda da görünür. Damgalanamayan belge yazılmaz.
procedure ApplyMark(AXls: TXlsFile; const AText: string);
var
  LImage: TUIImage;
  LIndex: Integer;
  LRange: TXlsCellRange;
  LRanges: TArray<TXlsCellRange>;
  LStream: TMemoryStream;
begin
  LRanges := PageRanges(AXls);
  LStream := TMemoryStream.Create;
  try
    if LRanges = nil then
      raise Exception.Create(C_ERROR_MARK);
    for LIndex := 0 to High(LRanges) do
    begin
      LRange := LRanges[LIndex];
      LStream.Clear;
      if not DrawMark(AText, MarkHeight(AXls, LRange), LStream) then
        raise Exception.Create(C_ERROR_MARK);
      LStream.Position := 0;
      LImage := TUIImage.FromStream(LStream);
      try
        LStream.Position := 0;
        AXls.AddImage(LStream, TXlsImgType.Png, TImageProperties_Create(
          TClientAnchor.CreateKeepingAspectRatio(LImage, TFlxAnchorType.DontMoveAndDontResize, LRange.Top, 0,
          LRange.Left, 0, LRange.Bottom + 1, 0, LRange.Right + 1, 0, TFlexCelImageVertAlign.Center,
          TFlexCelImageHorizAlign.Center, AXls), '', 'Mark' + IntToStr(LIndex + 1)));
      finally
        LImage.Free;
      end;
    end;
  finally
    LStream.Free;
  end;
end;

class procedure TContractPrint.SaveToFile(const ALines: TArray<TContractPrintLine>; const AFileName: string;
  const AMark: string);
var
  LBlock: TPrintBlock;
  LBlocks: TPrintBlocks;
  LLine: TContractPrintLine;
  LRow: Integer;
  LTemplate: TResourceStream;
  LXls: TXlsFile;
begin
  LXls := TXlsFile.Create(True);
  try
    LTemplate := TResourceStream.Create(HInstance, C_RESOURCE_TEMPLATE, RT_RCDATA);
    try
      LXls.Open(LTemplate);
    finally
      LTemplate.Free;
    end;
    LBlocks := TPrintBlocks.Create;
    try
      TakeBlocks(LXls, ALines, LBlocks);
      LRow := 1;
      for LLine in ALines do
      begin
        if LLine.Block = C_BLOCK_PAGE_BREAK then
          LXls.InsertHPageBreak(LRow - 1, True)
        else
        begin
          LBlock := LBlocks[LLine.Block];
          WriteBlock(LXls, LRow, LBlock, LLine);
          Inc(LRow, Length(LBlock.Heights));
        end;
      end;
    finally
      LBlocks.Free;
    end;
    LXls.PageFooter := Format(C_FOOTER, [FooterValue(ALines, 'OperatorSigner'), FooterValue(ALines, 'OperatorName'),
      FooterValue(ALines, 'HotelFooter'), FooterValue(ALines, 'HotelName')]);
    if AMark <> '' then
      ApplyMark(LXls, AMark);
    if SameText(ExtractFileExt(AFileName), '.' + C_EXTENSION_EXCEL) then
      LXls.Save(AFileName)
    else
      SavePdf(LXls, AFileName);
  finally
    LXls.Free;
  end;
end;

end.
