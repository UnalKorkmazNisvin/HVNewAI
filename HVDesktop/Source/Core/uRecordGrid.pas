unit uRecordGrid;

interface

uses
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Grids;

type
  TRecordColumns = set of Byte;

  /// Tablonun satırı: kaydın numarası ve hücre metinleri. ID 0 ise grup başlığıdır (seçilemez, ilk hücresi kalın).
  TRecordRow = record
    ID: Integer;
    Cells: TArray<string>;
    constructor Create(AID: Integer; const ACells: TArray<string>);
  end;

  /// Seçili kayıttan ayrılmadan önce sorulur; False ise satır değişmez.
  TRecordLeaveEvent = function: Boolean of object;

  /// Kaydın bir hücresinin renkleri; AID kaydın numarası, ACol kolonudur. Gelen değerler tablonun kendi renkleridir.
  TRecordColorEvent = procedure(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor) of object;

  /// Salt okunur kayıt tablosu: TDrawGrid'in çizimini ve satır seçimini üstlenir. Genişliği 0 olan kolon kalan yeri
  /// doldurur. Bileşen tablonun formuna aittir; form boyut değiştirince SizeColumns çağrılır. Sabit kolonlu tabloda
  /// (FixedCols > 0; ör. fiyat tablosu) kayıt, sabit kolona tıklanarak da seçilir. Başlık sLineBreak ile birden çok
  /// satır olabilir; başlık satırının yüksekliği en çok satırlı başlığa göredir. Hücredeki yyyy-mm-dd tarih bilgisayarın
  /// biçimiyle çizilir (uDateText).
  TRecordGrid = class(TComponent)
  strict private
    FCurrentID: Integer;
    FGrid: TDrawGrid;
    FOnCellClick: TNotifyEvent;
    FOnCellColor: TRecordColorEvent;
    FOnLeave: TRecordLeaveEvent;
    FOnSelect: TNotifyEvent;
    FRightColumns: TRecordColumns;
    FRows: TArray<TRecordRow>;
    FTitles: TArray<string>;
    FTallHeader: Boolean;
    FUpdating: Boolean;
    FWidths: TArray<Integer>;
    procedure ChooseRow(ARow: Integer);
    procedure DrawLines(const AText: string; const ARect: TRect; AAlign: Cardinal);
    procedure GridClick(Sender: TObject);
    procedure GridMouseDown(Sender: TObject; AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
    procedure GridDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    function RowOf(AID: Integer): Integer;
    procedure ShowCurrent;
    procedure SizeHeader;
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    constructor CreateFor(AGrid: TDrawGrid; const ATitles: TArray<string>; const AWidths: TArray<Integer>;
      ARightColumns: TRecordColumns);
    destructor Destroy; override;
    /// Kolonları değiştirir ve satırları boşaltır (ör. her dönem için bir kolon). Tablonun sabit kolon sayısından en az
    /// bir fazla başlık verilmelidir.
    procedure SetColumns(const ATitles: TArray<string>; const AWidths: TArray<Integer>; ARightColumns: TRecordColumns);
    /// Satırları gösterir ve ASelectID'li kaydı (yoksa hiçbirini) seçili yapar; OnSelect çağrılmaz.
    procedure SetRows(const ARows: TArray<TRecordRow>; ASelectID: Integer);
    procedure ClearSelection;
    /// Kaydı seçili yapar (tabloda yoksa seçim değişmez); OnLeave ve OnSelect çağrılmaz.
    procedure SelectID(AID: Integer);
    procedure SizeColumns;
    property CurrentID: Integer read FCurrentID;
    /// Kullanıcı bir hücreye tıkladı ya da ok tuşuyla geçti (satır değişmese de; satır seçimi OnSelect'tir).
    property OnCellClick: TNotifyEvent read FOnCellClick write FOnCellClick;
    property OnCellColor: TRecordColorEvent read FOnCellColor write FOnCellColor;
    property OnLeave: TRecordLeaveEvent read FOnLeave write FOnLeave;
    /// Kullanıcı başka bir kayda geçti (fare ya da ok tuşları).
    property OnSelect: TNotifyEvent read FOnSelect write FOnSelect;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.SysUtils,
  uDateText,
  uNavPane;

const
  C_BASE_PPI    = 96;
  C_FIXED_ROWS  = 1;
  C_NO_ID       = 0;
  C_NO_ROW      = -1;
  C_TEXT_PAD    = 6;
  C_MIN_WIDTH   = 80;
  C_TEXT_SAMPLE = 'Wg';

constructor TRecordRow.Create(AID: Integer; const ACells: TArray<string>);
begin
  ID    := AID;
  Cells := ACells;
end;

{ TRecordGrid }

constructor TRecordGrid.CreateFor(AGrid: TDrawGrid; const ATitles: TArray<string>; const AWidths: TArray<Integer>;
  ARightColumns: TRecordColumns);
begin
  inherited Create(AGrid.Owner);
  FGrid            := AGrid;
  FGrid.OnDrawCell := GridDrawCell;
  FGrid.OnClick    := GridClick;
  if FGrid.FixedCols > 0 then
    FGrid.OnMouseDown := GridMouseDown;
  FGrid.FreeNotification(Self);
  SetColumns(ATitles, AWidths, ARightColumns);
end;

procedure TRecordGrid.SetColumns(const ATitles: TArray<string>; const AWidths: TArray<Integer>;
  ARightColumns: TRecordColumns);
begin
  FTitles       := ATitles;
  FWidths       := AWidths;
  FRightColumns := ARightColumns;
  FUpdating     := True;
  try
    FGrid.ColCount := Length(ATitles);
  finally
    FUpdating := False;
  end;
  SetRows(nil, C_NO_ID);
end;

// Tablo bu bileşenden önce yok edilirse bağ bırakılır.
procedure TRecordGrid.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;
  if (AOperation = opRemove) and (AComponent = FGrid) then
    FGrid := nil;
end;

destructor TRecordGrid.Destroy;
begin
  if FGrid <> nil then
  begin
    FGrid.OnDrawCell := nil;
    FGrid.OnClick    := nil;
    if FGrid.FixedCols > 0 then
      FGrid.OnMouseDown := nil;
  end;
  inherited;
end;

procedure TRecordGrid.SizeColumns;
var
  LCol: Integer;
  LFill: Integer;
  LRest: Integer;
begin
  LFill := C_NO_ROW;
  LRest := FGrid.ClientWidth - FGrid.ColCount * FGrid.GridLineWidth;
  for LCol := 0 to High(FWidths) do
  begin
    if FWidths[LCol] = 0 then
      LFill := LCol
    else
    begin
      FGrid.ColWidths[LCol] := MulDiv(FWidths[LCol], FGrid.CurrentPPI, C_BASE_PPI);
      Dec(LRest, FGrid.ColWidths[LCol]);
    end;
  end;
  if LFill <> C_NO_ROW then
    FGrid.ColWidths[LFill] := Max(MulDiv(C_MIN_WIDTH, FGrid.CurrentPPI, C_BASE_PPI), LRest);
  SizeHeader;
end;

// Tek satırlı başlıkta tablonun kendi satır yüksekliğine dokunulmaz.
procedure TRecordGrid.SizeHeader;
var
  LHeight: Integer;
  LLines: Integer;
  LTitle: string;
begin
  LLines := 1;
  for LTitle in FTitles do
    LLines := Max(LLines, Length(LTitle.Split([sLineBreak])));
  if (LLines = 1) and not FTallHeader then
    Exit;
  FTallHeader := LLines > 1;
  LHeight     := FGrid.DefaultRowHeight;
  if FTallHeader then
  begin
    FGrid.Canvas.Font.Assign(FGrid.Font);
    Inc(LHeight, (LLines - 1) * FGrid.Canvas.TextHeight(C_TEXT_SAMPLE));
  end;
  FGrid.RowHeights[0] := LHeight;
end;

function TRecordGrid.RowOf(AID: Integer): Integer;
var
  LIndex: Integer;
begin
  Result := C_NO_ROW;
  for LIndex := 0 to High(FRows) do
  begin
    if (AID <> C_NO_ID) and (FRows[LIndex].ID = AID) then
      Result := LIndex;
  end;
end;

// Odak satırını seçili kayda getirir.
procedure TRecordGrid.ShowCurrent;
var
  LRow: Integer;
begin
  LRow := RowOf(FCurrentID);
  FUpdating := True;
  try
    if LRow <> C_NO_ROW then
      FGrid.Row := LRow + C_FIXED_ROWS;
  finally
    FUpdating := False;
  end;
  FGrid.Invalidate;
end;

procedure TRecordGrid.SetRows(const ARows: TArray<TRecordRow>; ASelectID: Integer);
begin
  FUpdating := True;
  try
    FRows := ARows;
    FGrid.RowCount := C_FIXED_ROWS + Max(1, Length(FRows));
  finally
    FUpdating := False;
  end;
  FCurrentID := C_NO_ID;
  if RowOf(ASelectID) <> C_NO_ROW then
    FCurrentID := ASelectID;
  SizeColumns;
  ShowCurrent;
end;

procedure TRecordGrid.ClearSelection;
begin
  FCurrentID := C_NO_ID;
  FGrid.Invalidate;
end;

procedure TRecordGrid.SelectID(AID: Integer);
begin
  if RowOf(AID) = C_NO_ROW then
    Exit;
  FCurrentID := AID;
  ShowCurrent;
end;

// OnClick fareyle ve ok tuşlarıyla satır değişince gelir.
procedure TRecordGrid.GridClick(Sender: TObject);
begin
  if FUpdating then
    Exit;
  ChooseRow(FGrid.Row - C_FIXED_ROWS);
  if Assigned(FOnCellClick) then
    FOnCellClick(Self);
end;

// Sabit kolona tıklamak tablonun etkin satırını değiştirmez: satır burada seçilir.
procedure TRecordGrid.GridMouseDown(Sender: TObject; AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
var
  LCol: Integer;
  LRow: Integer;
begin
  FGrid.MouseToCell(AX, AY, LCol, LRow);
  if (AButton <> TMouseButton.mbLeft) or (LCol < 0) or (LCol >= FGrid.FixedCols) or (LRow < C_FIXED_ROWS) then
    Exit;
  ChooseRow(LRow - C_FIXED_ROWS);
  ShowCurrent;
end;

// Grup başlığı ve aynı kayıt sonuç doğurmaz.
procedure TRecordGrid.ChooseRow(ARow: Integer);
var
  LID: Integer;
begin
  if (ARow < 0) or (ARow > High(FRows)) then
    Exit;
  LID := FRows[ARow].ID;
  if (LID = C_NO_ID) or (LID = FCurrentID) then
    Exit;
  if Assigned(FOnLeave) and not FOnLeave() then
    ShowCurrent
  else
  begin
    FCurrentID := LID;
    FGrid.Invalidate;
    if Assigned(FOnSelect) then
      FOnSelect(Self);
  end;
end;

procedure TRecordGrid.GridDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
var
  LAlign: Cardinal;
  LBack: TColor;
  LGroup: Boolean;
  LInk: TColor;
  LRow: Integer;
  LText: string;
  LTextRect: TRect;
begin
  LRow   := ARow - C_FIXED_ROWS;
  LGroup := (LRow >= 0) and (LRow <= High(FRows)) and (FRows[LRow].ID = C_NO_ID);
  LInk   := C_NAV_COLOR_TEXT;
  if (LRow < 0) or LGroup then
    LBack := C_NAV_COLOR_PANE
  else if (LRow <= High(FRows)) and (FRows[LRow].ID = FCurrentID) then
    LBack := C_NAV_COLOR_SELECTED
  else
    LBack := C_NAV_COLOR_CARD;
  if Assigned(FOnCellColor) and (LRow >= 0) and (LRow <= High(FRows)) and not LGroup then
    FOnCellColor(FRows[LRow].ID, ACol, LBack, LInk);
  FGrid.Canvas.Brush.Style := bsSolid;
  FGrid.Canvas.Brush.Color := LBack;
  FGrid.Canvas.FillRect(ARect);
  // DefaultDrawing kapalıyken tuval tablonun yazı tipini kendiliğinden almaz.
  FGrid.Canvas.Font.Assign(FGrid.Font);
  FGrid.Canvas.Font.Color := LInk;
  if LGroup then
    FGrid.Canvas.Font.Style := [fsBold];
  LText := '';
  if LRow < 0 then
  begin
    if ACol <= High(FTitles) then
      LText := FTitles[ACol];
  end
  else if (LRow <= High(FRows)) and (ACol <= High(FRows[LRow].Cells)) then
    LText := TDateText.Show(FRows[LRow].Cells[ACol]);
  if LText = '' then
    Exit;
  LAlign := DT_LEFT;
  if ACol in FRightColumns then
    LAlign := DT_RIGHT;
  LTextRect := ARect;
  LTextRect.Inflate(-MulDiv(C_TEXT_PAD, FGrid.CurrentPPI, C_BASE_PPI), 0);
  FGrid.Canvas.Brush.Style := bsClear;
  if LRow < 0 then
    DrawLines(LText, LTextRect, LAlign)
  else
    DrawText(FGrid.Canvas.Handle, PChar(LText), Length(LText), LTextRect,
      DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX or LAlign);
end;

// Başlığın satırları alt alta, hepsi birden hücrenin ortasında; sığmayan satırın sonu "..." olur.
procedure TRecordGrid.DrawLines(const AText: string; const ARect: TRect; AAlign: Cardinal);
var
  LHeight: Integer;
  LLine: string;
  LLines: TArray<string>;
  LRect: TRect;
begin
  LLines  := AText.Split([sLineBreak]);
  LHeight := FGrid.Canvas.TextHeight(C_TEXT_SAMPLE);
  LRect   := ARect;
  LRect.Top := ARect.Top + (ARect.Height - Length(LLines) * LHeight) div 2;
  for LLine in LLines do
  begin
    LRect.Bottom := LRect.Top + LHeight;
    DrawText(FGrid.Canvas.Handle, PChar(LLine), Length(LLine), LRect,
      DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX or AAlign);
    LRect.Top := LRect.Bottom;
  end;
end;

end.
