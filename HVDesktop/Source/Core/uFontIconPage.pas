unit uFontIconPage;

interface

uses
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.StdCtrls,
  Vcl.Grids;

type
  /// Yan menünün simge yazı tipindeki (Segoe Fluent Icons; yoksa Segoe MDL2 Assets) simgeleri kodlarıyla
  /// gösteren sayfa: menü öğelerine simge seçmek içindir. Yazı tipinde karşılığı olan kodlar ($E700-$F8FF)
  /// ızgarada simge + onaltılık kod olarak listelenir. Bir simgeye tıklanınca kodu Delphi sabiti biçiminde
  /// (ör. #$E80F) panoya kopyalanır ve üstteki bilgi satırında gösterilir.
  /// Kullanım (ana formun içerik alanına gömülür):
  ///   FFontIcons        := TFontIconPage.Create(Self);
  ///   FFontIcons.Parent := FFrame;
  ///   FFontIcons.Align  := alClient;
  TFontIconPage = class(TPanel)
  strict private
    FCodes: TArray<Integer>;
    FGrid: TDrawGrid;
    FInfo: TLabel;
    function CodeAt(ACol: Integer; ARow: Integer): Integer;
    procedure GridDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure GridSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
    procedure LoadCodes;
    procedure PageResize(Sender: TObject);
    function ScalePx(AValue: Integer): Integer;
  public
    constructor Create(AOwner: TComponent); override;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.UITypes,
  Winapi.Windows,
  Vcl.Forms,
  Vcl.Graphics,
  Vcl.Clipbrd,
  uNavPane;

const
  C_CODE_FIRST     = $E700;   // simge yazı tipinin özel kullanım alanı
  C_CODE_LAST      = $F8FF;
  C_NO_CODE        = 0;
  C_NO_GLYPH       = $FFFF;   // GetGlyphIndices: yazı tipinde karşılığı olmayan karakter
  C_MARK_MISSING   = 1;       // GGI_MARK_NONEXISTING_GLYPHS
  C_BASE_PPI       = 96;
  C_CELL_SIZE      = 76;
  C_GLYPH_HEIGHT   = 26;
  C_CODE_HEIGHT    = 12;
  C_CODE_AREA      = 26;      // hücrenin altında kod metnine ayrılan yükseklik
  C_INFO_HEIGHT    = 44;
  C_PAGE_MARGIN    = 24;

constructor TFontIconPage.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter  := bvNone;
  ShowCaption := False;
  FInfo                  := TLabel.Create(Self);
  FInfo.Parent           := Self;
  FInfo.AutoSize         := False;
  FInfo.Align            := alTop;
  FInfo.Layout           := tlCenter;
  FInfo.AlignWithMargins := True;
  FInfo.Font.Color       := C_NAV_COLOR_SUBTLE;
  FGrid                  := TDrawGrid.Create(Self);
  FGrid.Parent           := Self;
  FGrid.Align            := alClient;
  FGrid.AlignWithMargins := True;
  FGrid.BorderStyle      := bsNone;
  FGrid.FixedCols        := 0;
  FGrid.FixedRows        := 0;
  FGrid.DefaultDrawing   := False;
  FGrid.GridLineWidth    := 0;
  FGrid.Options          := [];
  FGrid.ScrollBars       := ssVertical;
  FGrid.Color            := C_NAV_COLOR_CONTENT;
  FGrid.OnDrawCell       := GridDrawCell;
  FGrid.OnSelectCell     := GridSelectCell;
  LoadCodes;
  FInfo.Caption := Format('%d icons in %s. Click an icon to copy its code.', [Length(FCodes), TNavPane.IconFontName]);
  OnResize := PageResize;
end;

function TFontIconPage.ScalePx(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, C_BASE_PPI);
end;

// Yazı tipinde karşılığı olan kodları toplar: aralıktaki tüm karakterler tek çağrıyla sorulur.
procedure TFontIconPage.LoadCodes;
var
  LBitmap: TBitmap;
  LCode: Integer;
  LCount: Integer;
  LGlyphs: TArray<Word>;
  LText: string;
begin
  FCodes := nil;
  LCount := C_CODE_LAST - C_CODE_FIRST + 1;
  SetLength(LText, LCount);
  for LCode := C_CODE_FIRST to C_CODE_LAST do
    LText[LCode - C_CODE_FIRST + 1] := Char(LCode);
  SetLength(LGlyphs, LCount);
  LBitmap := TBitmap.Create;
  try
    LBitmap.Canvas.Font.Name := TNavPane.IconFontName;
    if GetGlyphIndices(LBitmap.Canvas.Handle, PChar(LText), LCount, PWORD(@LGlyphs[0]),
      C_MARK_MISSING) <> GDI_ERROR then
    begin
      for LCode := C_CODE_FIRST to C_CODE_LAST do
      begin
        if LGlyphs[LCode - C_CODE_FIRST] <> C_NO_GLYPH then
          FCodes := FCodes + [LCode];
      end;
    end;
  finally
    LBitmap.Free;
  end;
end;

// Hücredeki simgenin kodu; hücre boşsa (son satırın artan hücreleri) C_NO_CODE.
function TFontIconPage.CodeAt(ACol: Integer; ARow: Integer): Integer;
var
  LIndex: Integer;
begin
  Result := C_NO_CODE;
  LIndex := ARow * FGrid.ColCount + ACol;
  if (LIndex >= 0) and (LIndex <= High(FCodes)) then
    Result := FCodes[LIndex];
end;

// Sütun sayısı genişliğe göre ayarlanır; ölçüler ekranın DPI değerine göre hesaplanır.
procedure TFontIconPage.PageResize(Sender: TObject);
var
  LCell: Integer;
  LCols: Integer;
  LMargin: Integer;
begin
  LCell   := ScalePx(C_CELL_SIZE);
  LMargin := ScalePx(C_PAGE_MARGIN);
  FInfo.Height := ScalePx(C_INFO_HEIGHT);
  FInfo.Margins.SetBounds(LMargin, 0, LMargin, 0);
  FGrid.Margins.SetBounds(LMargin, 0, 0, LMargin);
  FGrid.DefaultColWidth  := LCell;
  FGrid.DefaultRowHeight := LCell;
  LCols := Max(1, FGrid.ClientWidth div LCell);
  FGrid.ColCount := LCols;
  FGrid.RowCount := Max(1, (Length(FCodes) + LCols - 1) div LCols);
  FGrid.Invalidate;
end;

procedure TFontIconPage.GridDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
var
  LCanvas: TCanvas;
  LCode: Integer;
  LGlyph: string;
  LRect: TRect;
  LText: string;
begin
  LCanvas := FGrid.Canvas;
  LCode   := CodeAt(ACol, ARow);
  LCanvas.Brush.Style := bsSolid;
  if (gdSelected in AState) and (LCode <> C_NO_CODE) then
    LCanvas.Brush.Color := C_NAV_COLOR_SELECTED
  else
    LCanvas.Brush.Color := C_NAV_COLOR_CONTENT;
  LCanvas.FillRect(ARect);
  if LCode <> C_NO_CODE then
  begin
    LCanvas.Brush.Style := bsClear;
    LGlyph := Char(LCode);
    LCanvas.Font.Name   := TNavPane.IconFontName;
    LCanvas.Font.Height := -ScalePx(C_GLYPH_HEIGHT);
    LCanvas.Font.Color  := C_NAV_COLOR_TEXT;
    LRect := Rect(ARect.Left, ARect.Top, ARect.Right, ARect.Bottom - ScalePx(C_CODE_AREA));
    DrawText(LCanvas.Handle, PChar(LGlyph), Length(LGlyph), LRect,
      DT_SINGLELINE or DT_CENTER or DT_VCENTER or DT_NOPREFIX);
    LText := IntToHex(LCode, 4);
    LCanvas.Font.Name   := Font.Name;
    LCanvas.Font.Height := -ScalePx(C_CODE_HEIGHT);
    LCanvas.Font.Color  := C_NAV_COLOR_SUBTLE;
    LRect := Rect(ARect.Left, ARect.Bottom - ScalePx(C_CODE_AREA), ARect.Right, ARect.Bottom);
    DrawText(LCanvas.Handle, PChar(LText), Length(LText), LRect,
      DT_SINGLELINE or DT_CENTER or DT_VCENTER or DT_NOPREFIX);
  end;
end;

// Seçilen simgenin kodu Delphi sabiti biçiminde panoya kopyalanır (ör. #$E80F).
procedure TFontIconPage.GridSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
var
  LCode: Integer;
  LText: string;
begin
  LCode     := CodeAt(ACol, ARow);
  CanSelect := LCode <> C_NO_CODE;
  if CanSelect then
  begin
    LText := '#$' + IntToHex(LCode, 4);
    Clipboard.AsText := LText;
    FInfo.Caption    := Format('Icon %s - copied to clipboard: %s', [IntToHex(LCode, 4), LText]);
  end;
end;

end.
