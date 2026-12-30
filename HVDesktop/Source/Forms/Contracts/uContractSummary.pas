unit uContractSummary;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.Types,
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Graphics;

type
  /// Bir dönemin (gün, hafta ya da toplam) dört sayısı.
  ///   Code      yalnızca toplamlarda: Today, ThisWeek, LastWeek
  ///   DateFrom  gün ya da haftanın pazartesisi
  TSummaryPeriod = record
    Code: string;
    DateFrom: TDate;
    ContractNew: Integer;
    ContractChanged: Integer;
    ActionNew: Integer;
    ActionChanged: Integer;
    /// Grafiğin iki serisi: girilen ve değiştirilen.
    function Entered(AActions: Boolean): Integer;
    function Changed(AActions: Boolean): Integer;
  end;

  /// Dağılımın bir satırı. Kind: ContractStatus, HotelStatus, ActionStatus ya da ActionCategory.
  TSummaryShare = record
    Kind: string;
    Name: string;
    Count: Integer;
  end;

  /// Kontrat dashboard'unun özeti (sunucu: contractsummary; Sql\149). Başlıkları da sunucu verir.
  TContractSummary = class
  strict private
    FDays: TArray<TSummaryPeriod>;
    FImported: TDate;
    FShares: TArray<TSummaryShare>;
    FTexts: TDictionary<string, string>;
    FTotals: TArray<TSummaryPeriod>;
    FWeeks: TArray<TSummaryPeriod>;
  public
    constructor Create(const AJson: string);
    destructor Destroy; override;
    function SharesOf(const AKind: string): TArray<TSummaryShare>;
    /// Başlık; sunucu göndermediyse ACode'un kendisi.
    function Text(const ACode: string): string;
    /// Toplamın dönemi; yoksa sayıları 0 olan kayıt.
    function Total(const ACode: string): TSummaryPeriod;
    property Days: TArray<TSummaryPeriod> read FDays;
    /// Eski sistemden aktarılan son hareketin günü; kontratlar bu sistemde giriliyorsa 0.
    property Imported: TDate read FImported;
    property Weeks: TArray<TSummaryPeriod> read FWeeks;
  end;

  /// Özetin çizimi: dört sayı kutusu (bugün, bu hafta, geçen hafta), kontrat ve aksiyon hareketlerinin sütun
  /// grafikleri (günlük / haftalık) ve duruma, türe göre dağılımlar. Fare sütunun üzerindeyken dönemin sayıları
  /// kutuda gösterilir. Alan yetmezse tekerlekle kayar.
  ///   FSummary.ShowSummary(TContractSummary.Create(LJson));   // özet artık denetimindir
  ///   FSummary.ShowMessage(LError);
  TContractSummaryView = class(TCustomControl)
  strict private
    FContentHeight: Integer;
    /// Son çizimdeki yerler (fare için): iki grafiğin çizim alanı ve iki dönem düğmesi.
    FButtons: array[Boolean] of TRect;
    FPlots: array[Boolean] of TRect;
    /// Fare altındaki sütun; C_NO_SLOT: yok. FHotActions: aksiyon grafiği mi.
    FHotActions: Boolean;
    FHotSlot: Integer;
    FMessage: string;
    FScroll: Integer;
    FSummary: TContractSummary;
    FWeekly: Boolean;
    procedure DrawColumn(const ABounds: TRect; AColor: TColor);
    procedure DrawLabel(const AText: string; const ABounds: TRect; ASize: Integer; AColor: TColor; AFlags: Cardinal;
      ABold: Boolean = False);
    procedure DrawPanel(const ABounds: TRect);
    procedure PaintButton(AWeekly: Boolean; const ABounds: TRect);
    procedure PaintChart(AActions: Boolean; const ABounds: TRect);
    procedure PaintCharts(var ATop: Integer);
    procedure PaintHeading(var ATop: Integer);
    procedure PaintLegend(const ABounds: TRect);
    procedure PaintShare(const AKind: string; const ABounds: TRect);
    procedure PaintShares(var ATop: Integer);
    procedure PaintTile(const ACode: string; const ABounds: TRect);
    procedure PaintTiles(var ATop: Integer);
    procedure PaintTooltip;
    function Periods: TArray<TSummaryPeriod>;
    function ScalePx(AValue: Integer): Integer;
    procedure SetHot(AActions: Boolean; ASlot: Integer);
    function ShareHeight(const AKind: string): Integer;
    function SlotAt(AX: Integer; AY: Integer; out AActions: Boolean): Integer;
    procedure CMMouseLeave(var AMessage: TMessage); message CM_MOUSELEAVE;
    procedure WMEraseBkgnd(var AMessage: TWMEraseBkgnd); message WM_ERASEBKGND;
  protected
    procedure Paint; override;
    procedure MouseMove(Shift: TShiftState; X: Integer; Y: Integer); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X: Integer; Y: Integer); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Resize; override;
    /// Özet yerine bilgi ya da hata metni; eldeki özet varsa o kalır.
    procedure ShowMessage(const AText: string);
    procedure ShowSummary(ASummary: TContractSummary);
    /// Sütunlar haftalık mı (son 12 hafta), günlük mü (son 14 gün).
    property Weekly: Boolean read FWeekly write FWeekly;
  end;

  /// Sayı ekseninin üst sınırı: AMax'ı aşan, dört eşit tam sayı aralığına bölünen yuvarlak sayı (en az 4).
  function AxisLimit(AMax: Integer): Integer;

implementation

uses
  System.JSON,
  System.Math,
  System.SysUtils,
  System.DateUtils,
  uDesignTokens,
  uJsonHelper,
  uNavPane;

const
  C_BASE_PPI       = 96;
  C_NO_SLOT        = -1;
  C_WIDE           = 900;     // bundan dar alanda paneller alt alta
  C_GAP            = 12;
  C_PADDING        = 16;
  C_RADIUS         = 8;
  C_HEADING_HEIGHT = 32;
  C_HEADING_SIZE   = 14;
  C_TILE_HEIGHT    = 92;
  C_BUTTON_WIDTH   = 84;
  C_BUTTON_HEIGHT  = 28;
  C_CHART_HEIGHT   = 230;
  C_TITLE_HEIGHT   = 40;
  C_AXIS_WIDTH     = 40;
  C_AXIS_HEIGHT    = 24;
  C_AXIS_PARTS     = 4;
  C_BAR_MAX        = 18;
  C_BAR_GAP        = 2;
  C_LABEL_WIDTH    = 38;      // sütun altındaki tarihin yeri
  C_ROW_HEIGHT     = 26;
  C_ROW_BAR        = 12;
  C_COUNT_WIDTH    = 56;
  C_TEXT_SIZE      = 13;
  C_SMALL_SIZE     = 12;
  C_NUMBER_SIZE    = 28;
  C_TIP_WIDTH      = 170;
  C_TIP_HEIGHT     = 74;
  C_WHEEL_STEP     = 60;
  C_COLOR_ENTERED  = C_TOKEN_COLOR_CHART_SERIES1;
  C_COLOR_CHANGED  = C_TOKEN_COLOR_CHART_SERIES2;

  C_KIND_DAY       = 'Day';
  C_KIND_WEEK      = 'Week';
  C_KIND_TOTAL     = 'Total';
  C_KIND_TEXT      = 'Text';
  C_KIND_IMPORTED  = 'Imported';
  C_TODAY          = 'Today';
  C_THIS_WEEK      = 'ThisWeek';
  C_LAST_WEEK      = 'LastWeek';
  C_CONTRACT_NEW   = 'ContractNew';
  C_CONTRACT_CHANGED = 'ContractChanged';
  C_ACTION_NEW     = 'ActionNew';
  C_ACTION_CHANGED = 'ActionChanged';
  C_CONTRACT_STATUS = 'ContractStatus';
  C_HOTEL_STATUS   = 'HotelStatus';
  C_ACTION_STATUS  = 'ActionStatus';
  C_ACTION_CATEGORY = 'ActionCategory';
  C_FORMAT_DAY     = 'dd.mm';
  C_FORMAT_DATE    = 'dd.mm.yyyy';

function AxisLimit(AMax: Integer): Integer;
var
  LFactor: Integer;
  LPower: Integer;
  LStep: Integer;
begin
  // Aralık 1, 2, 5, 10, 20, 50 ... dizisinin yeten ilk sayısıdır.
  LStep   := 0;
  LPower  := 1;
  while LStep = 0 do
  begin
    for LFactor in [1, 2, 5] do
    begin
      if (LStep = 0) and (Int64(LFactor) * LPower * C_AXIS_PARTS >= AMax) then
        LStep := LFactor * LPower;
    end;
    LPower := LPower * 10;
  end;
  Result := LStep * C_AXIS_PARTS;
end;

function NumberText(AValue: Integer): string;
begin
  Result := FormatFloat('#,##0', AValue);
end;

{ TSummaryPeriod }

function TSummaryPeriod.Entered(AActions: Boolean): Integer;
begin
  if AActions then
    Result := ActionNew
  else
    Result := ContractNew;
end;

function TSummaryPeriod.Changed(AActions: Boolean): Integer;
begin
  if AActions then
    Result := ActionChanged
  else
    Result := ContractChanged;
end;

{ TContractSummary }

constructor TContractSummary.Create(const AJson: string);
var
  LIndex: Integer;
  LItems: TJSONValue;
  LJson: TJSONValue;
  LKind: string;
  LPeriod: TSummaryPeriod;
  LRow: TJSONObject;
  LShare: TSummaryShare;
begin
  inherited Create;
  FTexts := TDictionary<string, string>.Create;
  LJson  := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := nil;
    if LJson is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LJson), 'items');
    if not (LItems is TJSONArray) then
      Exit;
    for LIndex := 0 to TJSONArray(LItems).Count - 1 do
    begin
      LRow  := TJSONArray(LItems).Items[LIndex] as TJSONObject;
      LKind := TJsonHelper.Str(LRow, 'Kind');
      LPeriod.Code            := TJsonHelper.Str(LRow, 'Code');
      LPeriod.DateFrom        := 0;
      LPeriod.ContractNew     := TJsonHelper.Int(LRow, C_CONTRACT_NEW);
      LPeriod.ContractChanged := TJsonHelper.Int(LRow, C_CONTRACT_CHANGED);
      LPeriod.ActionNew       := TJsonHelper.Int(LRow, C_ACTION_NEW);
      LPeriod.ActionChanged   := TJsonHelper.Int(LRow, C_ACTION_CHANGED);
      if TJsonHelper.Str(LRow, 'Date') <> '' then
        LPeriod.DateFrom := DateOf(ISO8601ToDate(TJsonHelper.Str(LRow, 'Date'), True));
      if LKind = C_KIND_DAY then
        FDays := FDays + [LPeriod]
      else if LKind = C_KIND_WEEK then
        FWeeks := FWeeks + [LPeriod]
      else if LKind = C_KIND_TOTAL then
        FTotals := FTotals + [LPeriod]
      else if LKind = C_KIND_IMPORTED then
        FImported := LPeriod.DateFrom
      else if LKind = C_KIND_TEXT then
        FTexts.AddOrSetValue(LPeriod.Code, TJsonHelper.Str(LRow, 'Name'))
      else
      begin
        LShare.Kind  := LKind;
        LShare.Name  := TJsonHelper.Str(LRow, 'Name');
        LShare.Count := TJsonHelper.Int(LRow, 'Count');
        FShares      := FShares + [LShare];
      end;
    end;
  finally
    LJson.Free;
  end;
end;

destructor TContractSummary.Destroy;
begin
  FTexts.Free;
  inherited;
end;

function TContractSummary.SharesOf(const AKind: string): TArray<TSummaryShare>;
var
  LShare: TSummaryShare;
begin
  Result := nil;
  for LShare in FShares do
  begin
    if LShare.Kind = AKind then
      Result := Result + [LShare];
  end;
end;

function TContractSummary.Text(const ACode: string): string;
begin
  if not FTexts.TryGetValue(ACode, Result) then
    Result := ACode;
end;

function TContractSummary.Total(const ACode: string): TSummaryPeriod;
var
  LTotal: TSummaryPeriod;
begin
  Result := Default(TSummaryPeriod);
  for LTotal in FTotals do
  begin
    if LTotal.Code = ACode then
      Result := LTotal;
  end;
end;

{ TContractSummaryView }

constructor TContractSummaryView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle   := ControlStyle + [csOpaque];
  DoubleBuffered := True;
  FHotSlot       := C_NO_SLOT;
  Color          := C_NAV_COLOR_CONTENT;
end;

destructor TContractSummaryView.Destroy;
begin
  FSummary.Free;
  inherited;
end;

function TContractSummaryView.ScalePx(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, C_BASE_PPI);
end;

procedure TContractSummaryView.ShowMessage(const AText: string);
begin
  FMessage := AText;
  Invalidate;
end;

procedure TContractSummaryView.ShowSummary(ASummary: TContractSummary);
begin
  FSummary.Free;
  FSummary := ASummary;
  FMessage := '';
  FHotSlot := C_NO_SLOT;
  Invalidate;
end;

function TContractSummaryView.Periods: TArray<TSummaryPeriod>;
begin
  if FWeekly then
    Result := FSummary.Weeks
  else
    Result := FSummary.Days;
end;

procedure TContractSummaryView.Resize;
begin
  inherited;
  FScroll := 0;
  Invalidate;
end;

procedure TContractSummaryView.DrawLabel(const AText: string; const ABounds: TRect; ASize: Integer; AColor: TColor;
  AFlags: Cardinal; ABold: Boolean);
var
  LBounds: TRect;
begin
  LBounds := ABounds;
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Name   := Font.Name;
  Canvas.Font.Height := -ScalePx(ASize);
  Canvas.Font.Color  := AColor;
  if ABold then
    Canvas.Font.Style := [fsBold]
  else
    Canvas.Font.Style := [];
  DrawText(Canvas.Handle, PChar(AText), Length(AText), LBounds,
    DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX or AFlags);
end;

procedure TContractSummaryView.DrawPanel(const ABounds: TRect);
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := C_NAV_COLOR_CARD;
  Canvas.Pen.Color   := C_NAV_COLOR_BORDER;
  Canvas.RoundRect(ABounds.Left, ABounds.Top, ABounds.Right, ABounds.Bottom, ScalePx(C_RADIUS), ScalePx(C_RADIUS));
end;

// Başlık, sağında eski sistemden aktarılan son hareketin günü (kontratlar orada giriliyorsa), arada ince çizgi.
procedure TContractSummaryView.PaintHeading(var ATop: Integer);
var
  LBounds: TRect;
  LLine: TPoint;
  LNote: string;
begin
  LBounds := Rect(0, ATop, ClientWidth, ATop + ScalePx(C_HEADING_HEIGHT));
  LNote   := '';
  if FSummary.Imported > 0 then
    LNote := FSummary.Text(C_KIND_IMPORTED) + ' ' + FormatDateTime(C_FORMAT_DATE, FSummary.Imported);
  DrawLabel(LNote, LBounds, C_SMALL_SIZE, C_NAV_COLOR_SUBTLE, DT_RIGHT);
  LLine.Y := LBounds.Right - Canvas.TextWidth(LNote) - ScalePx(C_GAP);
  if LNote = '' then
    LLine.Y := LBounds.Right;
  DrawLabel(FSummary.Text('Summary'), LBounds, C_HEADING_SIZE, C_NAV_COLOR_TEXT, DT_LEFT, True);
  LLine.X := Canvas.TextWidth(FSummary.Text('Summary')) + ScalePx(C_GAP);
  Canvas.Pen.Color := C_NAV_COLOR_BORDER;
  if LLine.X < LLine.Y then
  begin
    Canvas.MoveTo(LLine.X, LBounds.CenterPoint.Y);
    Canvas.LineTo(LLine.Y, LBounds.CenterPoint.Y);
  end;
  ATop := LBounds.Bottom + ScalePx(C_GAP) div 2;
end;

// Sayı kutusu: başlık, bugünün sayısı, altında bu hafta ve geçen hafta.
procedure TContractSummaryView.PaintTile(const ACode: string; const ABounds: TRect);

  function ValueOf(const APeriod: string): string;
  var
    LTotal: TSummaryPeriod;
  begin
    LTotal := FSummary.Total(APeriod);
    if ACode = C_CONTRACT_NEW then
      Result := NumberText(LTotal.ContractNew)
    else if ACode = C_CONTRACT_CHANGED then
      Result := NumberText(LTotal.ContractChanged)
    else if ACode = C_ACTION_NEW then
      Result := NumberText(LTotal.ActionNew)
    else
      Result := NumberText(LTotal.ActionChanged);
  end;

var
  LBottom: TRect;
  LMiddle: TRect;
  LTop: TRect;
begin
  DrawPanel(ABounds);
  LTop        := ABounds;
  LTop.Inflate(-ScalePx(C_PADDING), -ScalePx(8));
  LBottom     := LTop;
  LMiddle     := LTop;
  LTop.Bottom := LTop.Top + ScalePx(18);
  LBottom.Top := LBottom.Bottom - ScalePx(18);
  LMiddle.Top    := LTop.Bottom;
  LMiddle.Bottom := LBottom.Top;
  DrawLabel(FSummary.Text(ACode), LTop, C_TEXT_SIZE, C_NAV_COLOR_SUBTLE, DT_LEFT);
  DrawLabel(ValueOf(C_TODAY), LMiddle, C_NUMBER_SIZE, C_NAV_COLOR_TEXT, DT_LEFT, True);
  LMiddle.Left := LMiddle.Left + Canvas.TextWidth(ValueOf(C_TODAY)) + ScalePx(6);
  LMiddle.Top  := LMiddle.Top + ScalePx(8);
  DrawLabel(FSummary.Text(C_TODAY), LMiddle, C_SMALL_SIZE, C_NAV_COLOR_SUBTLE, DT_LEFT);
  DrawLabel(Format('%s: %s   %s: %s', [FSummary.Text(C_THIS_WEEK), ValueOf(C_THIS_WEEK), FSummary.Text(C_LAST_WEEK),
    ValueOf(C_LAST_WEEK)]), LBottom, C_SMALL_SIZE, C_NAV_COLOR_TEXT, DT_LEFT);
end;

procedure TContractSummaryView.PaintTiles(var ATop: Integer);
const
  C_CODES: array[0..3] of string = (C_CONTRACT_NEW, C_CONTRACT_CHANGED, C_ACTION_NEW, C_ACTION_CHANGED);
var
  LColumns: Integer;
  LGap: Integer;
  LIndex: Integer;
  LWidth: Integer;
begin
  LGap     := ScalePx(C_GAP);
  LColumns := IfThen(ClientWidth >= ScalePx(C_WIDE), Length(C_CODES), Length(C_CODES) div 2);
  LWidth   := (ClientWidth - (LColumns - 1) * LGap) div LColumns;
  for LIndex := 0 to High(C_CODES) do
    PaintTile(C_CODES[LIndex], Bounds((LIndex mod LColumns) * (LWidth + LGap),
      ATop + (LIndex div LColumns) * (ScalePx(C_TILE_HEIGHT) + LGap), LWidth, ScalePx(C_TILE_HEIGHT)));
  ATop := ATop + (Length(C_CODES) div LColumns) * (ScalePx(C_TILE_HEIGHT) + LGap);
end;

procedure TContractSummaryView.PaintButton(AWeekly: Boolean; const ABounds: TRect);
var
  LCode: string;
begin
  FButtons[AWeekly]  := ABounds;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := C_NAV_COLOR_CARD;
  Canvas.Pen.Color   := C_NAV_COLOR_BORDER;
  if AWeekly = FWeekly then
  begin
    Canvas.Brush.Color := C_NAV_COLOR_SELECTED;
    Canvas.Pen.Color   := C_NAV_COLOR_ACCENT;
  end;
  Canvas.RoundRect(ABounds.Left, ABounds.Top, ABounds.Right, ABounds.Bottom, ScalePx(C_RADIUS), ScalePx(C_RADIUS));
  LCode := 'Daily';
  if AWeekly then
    LCode := 'Weekly';
  DrawLabel(FSummary.Text(LCode), ABounds, C_TEXT_SIZE, C_NAV_COLOR_TEXT, DT_CENTER, AWeekly = FWeekly);
end;

procedure TContractSummaryView.PaintLegend(const ABounds: TRect);

  // Sağdan sola: metin ve önünde renk kutusu; sonraki öğenin sağ sınırı döner.
  function DrawItem(const AText: string; AColor: TColor; ARight: Integer): Integer;
  var
    LBox: TRect;
    LText: TRect;
  begin
    LText       := ABounds;
    LText.Right := ARight;
    DrawLabel(AText, LText, C_SMALL_SIZE, C_NAV_COLOR_SUBTLE, DT_RIGHT);
    LBox := Bounds(ARight - Canvas.TextWidth(AText) - ScalePx(16), ABounds.CenterPoint.Y - ScalePx(5), ScalePx(10),
      ScalePx(10));
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := AColor;
    Canvas.FillRect(LBox);
    Result := LBox.Left - ScalePx(C_GAP);
  end;

begin
  DrawItem(FSummary.Text('Entered'), C_COLOR_ENTERED,
    DrawItem(FSummary.Text('Changed'), C_COLOR_CHANGED, ABounds.Right));
end;

// Üst köşeleri yuvarlak, tabanı düz sütun. Yüksekliği 0 olan sütun çizilmez.
procedure TContractSummaryView.DrawColumn(const ABounds: TRect; AColor: TColor);
var
  LRadius: Integer;
begin
  if ABounds.Height <= 0 then
    Exit;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := AColor;
  Canvas.Pen.Color   := AColor;
  LRadius := ScalePx(4);
  if ABounds.Height <= LRadius then
    Canvas.FillRect(ABounds)
  else
  begin
    Canvas.RoundRect(ABounds.Left, ABounds.Top, ABounds.Right, ABounds.Bottom, LRadius, LRadius);
    Canvas.FillRect(Rect(ABounds.Left, ABounds.Bottom - LRadius, ABounds.Right, ABounds.Bottom));
  end;
end;

// Dönemlerin girilen ve değiştirilen sayıları yan yana sütunlar; iki seri tek eksendedir.
procedure TContractSummaryView.PaintChart(AActions: Boolean; const ABounds: TRect);
var
  LBand: TRect;
  LBar: Integer;
  LCenter: Integer;
  LIndex: Integer;
  LLimit: Integer;
  LMax: Integer;
  LPeriods: TArray<TSummaryPeriod>;
  LPlot: TRect;
  LSlot: Integer;
  LStep: Integer;
  LTitle: TRect;
  LY: Integer;

  function HeightOf(AValue: Integer): Integer;
  begin
    Result := MulDiv(AValue, LPlot.Height, LLimit);
    // Sıfırdan büyük sayı en az ince bir çizgi olarak görünür.
    if AValue > 0 then
      Result := Max(Result, ScalePx(2));
  end;

begin
  DrawPanel(ABounds);
  LTitle        := ABounds;
  LTitle.Inflate(-ScalePx(C_PADDING), 0);
  LTitle.Bottom := LTitle.Top + ScalePx(C_TITLE_HEIGHT);
  if AActions then
    DrawLabel(FSummary.Text('Actions'), LTitle, C_HEADING_SIZE, C_NAV_COLOR_TEXT, DT_LEFT, True)
  else
    DrawLabel(FSummary.Text('Contracts'), LTitle, C_HEADING_SIZE, C_NAV_COLOR_TEXT, DT_LEFT, True);
  PaintLegend(LTitle);
  LPlot := Rect(ABounds.Left + ScalePx(C_PADDING) + ScalePx(C_AXIS_WIDTH), LTitle.Bottom + ScalePx(6),
    ABounds.Right - ScalePx(C_PADDING), ABounds.Bottom - ScalePx(C_AXIS_HEIGHT) - ScalePx(8));
  FPlots[AActions] := LPlot;
  LPeriods := Periods;
  if (Length(LPeriods) = 0) or (LPlot.Width <= 0) then
    Exit;
  LMax := 0;
  for LIndex := 0 to High(LPeriods) do
    LMax := Max(LMax, Max(LPeriods[LIndex].Entered(AActions), LPeriods[LIndex].Changed(AActions)));
  LLimit := AxisLimit(LMax);
  for LIndex := 0 to C_AXIS_PARTS do
  begin
    LY := LPlot.Bottom - MulDiv(LPlot.Height, LIndex, C_AXIS_PARTS);
    Canvas.Pen.Color := C_NAV_COLOR_BORDER;
    Canvas.MoveTo(LPlot.Left, LY);
    Canvas.LineTo(LPlot.Right, LY);
    DrawLabel(NumberText(LLimit div C_AXIS_PARTS * LIndex), Rect(ABounds.Left, LY - ScalePx(8),
      LPlot.Left - ScalePx(8), LY + ScalePx(8)), C_SMALL_SIZE, C_NAV_COLOR_SUBTLE, DT_RIGHT);
  end;
  LSlot := LPlot.Width div Length(LPeriods);
  LBar  := EnsureRange((LSlot * 7 div 10 - ScalePx(C_BAR_GAP)) div 2, 2, ScalePx(C_BAR_MAX));
  // Tarihler sığmıyorsa sondan başlayarak atlanır; son dönem her zaman yazılır.
  LStep := (ScalePx(C_LABEL_WIDTH) + LSlot - 1) div Max(1, LSlot);
  for LIndex := 0 to High(LPeriods) do
  begin
    LBand   := Rect(LPlot.Left + MulDiv(LPlot.Width, LIndex, Length(LPeriods)), LPlot.Top,
      LPlot.Left + MulDiv(LPlot.Width, LIndex + 1, Length(LPeriods)), LPlot.Bottom);
    LCenter := LBand.CenterPoint.X;
    if (LIndex = FHotSlot) and (AActions = FHotActions) then
    begin
      Canvas.Brush.Style := bsSolid;
      Canvas.Brush.Color := C_NAV_COLOR_HOT;
      Canvas.FillRect(LBand);
    end;
    DrawColumn(Rect(LCenter - ScalePx(C_BAR_GAP) div 2 - LBar,
      LPlot.Bottom - HeightOf(LPeriods[LIndex].Entered(AActions)), LCenter - ScalePx(C_BAR_GAP) div 2, LPlot.Bottom),
      C_COLOR_ENTERED);
    DrawColumn(Rect(LCenter + ScalePx(C_BAR_GAP) div 2,
      LPlot.Bottom - HeightOf(LPeriods[LIndex].Changed(AActions)), LCenter + ScalePx(C_BAR_GAP) div 2 + LBar,
      LPlot.Bottom), C_COLOR_CHANGED);
    if (High(LPeriods) - LIndex) mod Max(1, LStep) = 0 then
      DrawLabel(FormatDateTime(C_FORMAT_DAY, LPeriods[LIndex].DateFrom), Rect(LCenter - ScalePx(C_LABEL_WIDTH),
        LPlot.Bottom + ScalePx(4), LCenter + ScalePx(C_LABEL_WIDTH), LPlot.Bottom + ScalePx(C_AXIS_HEIGHT)),
        C_SMALL_SIZE, C_NAV_COLOR_SUBTLE, DT_CENTER);
  end;
end;

procedure TContractSummaryView.PaintCharts(var ATop: Integer);
var
  LGap: Integer;
  LWidth: Integer;
begin
  LGap := ScalePx(C_GAP);
  PaintButton(False, Bounds(0, ATop, ScalePx(C_BUTTON_WIDTH), ScalePx(C_BUTTON_HEIGHT)));
  PaintButton(True, Bounds(ScalePx(C_BUTTON_WIDTH) + LGap div 2, ATop, ScalePx(C_BUTTON_WIDTH),
    ScalePx(C_BUTTON_HEIGHT)));
  ATop := ATop + ScalePx(C_BUTTON_HEIGHT) + LGap;
  if ClientWidth >= ScalePx(C_WIDE) then
  begin
    LWidth := (ClientWidth - LGap) div 2;
    PaintChart(False, Bounds(0, ATop, LWidth, ScalePx(C_CHART_HEIGHT)));
    PaintChart(True, Bounds(ClientWidth - LWidth, ATop, LWidth, ScalePx(C_CHART_HEIGHT)));
  end
  else
  begin
    PaintChart(False, Bounds(0, ATop, ClientWidth, ScalePx(C_CHART_HEIGHT)));
    ATop := ATop + ScalePx(C_CHART_HEIGHT) + LGap;
    PaintChart(True, Bounds(0, ATop, ClientWidth, ScalePx(C_CHART_HEIGHT)));
  end;
  ATop := ATop + ScalePx(C_CHART_HEIGHT) + LGap;
end;

function TContractSummaryView.ShareHeight(const AKind: string): Integer;
begin
  Result := ScalePx(C_TITLE_HEIGHT) + Length(FSummary.SharesOf(AKind)) * ScalePx(C_ROW_HEIGHT) + ScalePx(C_GAP);
end;

// Dağılım: her satırda ad, en büyüğe oranlı çubuk ve sayı. Tek seri olduğundan tek renktir.
procedure TContractSummaryView.PaintShare(const AKind: string; const ABounds: TRect);
var
  LBar: TRect;
  LMax: Integer;
  LNameWidth: Integer;
  LRow: TRect;
  LShare: TSummaryShare;
begin
  DrawPanel(ABounds);
  LRow        := ABounds;
  LRow.Inflate(-ScalePx(C_PADDING), 0);
  LRow.Bottom := LRow.Top + ScalePx(C_TITLE_HEIGHT);
  DrawLabel(FSummary.Text(AKind), LRow, C_HEADING_SIZE, C_NAV_COLOR_TEXT, DT_LEFT, True);
  LMax := 1;
  for LShare in FSummary.SharesOf(AKind) do
    LMax := Max(LMax, LShare.Count);
  LNameWidth := LRow.Width * 2 div 5;
  for LShare in FSummary.SharesOf(AKind) do
  begin
    LRow := Rect(LRow.Left, LRow.Bottom, LRow.Right, LRow.Bottom + ScalePx(C_ROW_HEIGHT));
    DrawLabel(LShare.Name, Rect(LRow.Left, LRow.Top, LRow.Left + LNameWidth - ScalePx(8), LRow.Bottom), C_TEXT_SIZE,
      C_NAV_COLOR_TEXT, DT_LEFT);
    DrawLabel(NumberText(LShare.Count), LRow, C_TEXT_SIZE, C_NAV_COLOR_TEXT, DT_RIGHT);
    LBar := Rect(LRow.Left + LNameWidth, LRow.CenterPoint.Y - ScalePx(C_ROW_BAR) div 2,
      LRow.Right - ScalePx(C_COUNT_WIDTH), LRow.CenterPoint.Y + ScalePx(C_ROW_BAR) div 2);
    if LShare.Count > 0 then
      LBar.Right := LBar.Left + Max(ScalePx(2), MulDiv(LBar.Width, LShare.Count, LMax));
    if LShare.Count > 0 then
    begin
      Canvas.Brush.Style := bsSolid;
      Canvas.Brush.Color := C_COLOR_ENTERED;
      Canvas.FillRect(LBar);
    end;
  end;
end;

// Geniş alanda üç sütun: kontrat ve aksiyon durumu alt alta, otelle durum, aksiyon türleri.
procedure TContractSummaryView.PaintShares(var ATop: Integer);
const
  C_KINDS: array[0..3] of string = (C_CONTRACT_STATUS, C_ACTION_STATUS, C_HOTEL_STATUS, C_ACTION_CATEGORY);
var
  LGap: Integer;
  LHeight: Integer;
  LKind: string;
  LLeft: Integer;
  LWidth: Integer;
begin
  LGap := ScalePx(C_GAP);
  if ClientWidth < ScalePx(C_WIDE) then
  begin
    for LKind in C_KINDS do
    begin
      PaintShare(LKind, Bounds(0, ATop, ClientWidth, ShareHeight(LKind)));
      ATop := ATop + ShareHeight(LKind) + LGap;
    end;
    Exit;
  end;
  LWidth  := (ClientWidth - 2 * LGap) div 3;
  LHeight := Max(ShareHeight(C_CONTRACT_STATUS) + LGap + ShareHeight(C_ACTION_STATUS),
    Max(ShareHeight(C_HOTEL_STATUS), ShareHeight(C_ACTION_CATEGORY)));
  PaintShare(C_CONTRACT_STATUS, Bounds(0, ATop, LWidth, ShareHeight(C_CONTRACT_STATUS)));
  PaintShare(C_ACTION_STATUS, Rect(0, ATop + ShareHeight(C_CONTRACT_STATUS) + LGap, LWidth, ATop + LHeight));
  LLeft := LWidth + LGap;
  PaintShare(C_HOTEL_STATUS, Bounds(LLeft, ATop, LWidth, LHeight));
  LLeft := LLeft + LWidth + LGap;
  PaintShare(C_ACTION_CATEGORY, Rect(LLeft, ATop, ClientWidth, ATop + LHeight));
  ATop := ATop + LHeight + LGap;
end;

// Fare altındaki dönemin tarihi ve iki sayısı; kutu grafiğin dışına taşmaz.
procedure TContractSummaryView.PaintTooltip;
var
  LBox: TRect;
  LPeriod: TSummaryPeriod;
  LPlot: TRect;
  LRow: TRect;
  LTitle: string;

  procedure DrawValue(const AText: string; AColor: TColor; AValue: Integer);
  var
    LText: TRect;
  begin
    LRow.Offset(0, ScalePx(20));
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := AColor;
    Canvas.FillRect(Bounds(LRow.Left, LRow.CenterPoint.Y - ScalePx(5), ScalePx(10), ScalePx(10)));
    LText      := LRow;
    LText.Left := LText.Left + ScalePx(16);
    DrawLabel(AText, LText, C_SMALL_SIZE, C_NAV_COLOR_SUBTLE, DT_LEFT);
    DrawLabel(NumberText(AValue), LText, C_SMALL_SIZE, C_NAV_COLOR_TEXT, DT_RIGHT, True);
  end;

begin
  if (FHotSlot = C_NO_SLOT) or (FHotSlot > High(Periods)) then
    Exit;
  LPeriod := Periods[FHotSlot];
  LPlot   := FPlots[FHotActions];
  LBox    := Bounds(LPlot.Left + MulDiv(LPlot.Width, FHotSlot + 1, Length(Periods)) + ScalePx(4), LPlot.Top,
    ScalePx(C_TIP_WIDTH), ScalePx(C_TIP_HEIGHT));
  if LBox.Right > LPlot.Right then
    LBox.Offset(-LBox.Width - LPlot.Width div Length(Periods) - ScalePx(8), 0);
  DrawPanel(LBox);
  LTitle := FormatDateTime(C_FORMAT_DATE, LPeriod.DateFrom);
  if FWeekly then
    LTitle := FormatDateTime(C_FORMAT_DAY, LPeriod.DateFrom) + ' - ' +
      FormatDateTime(C_FORMAT_DATE, IncDay(LPeriod.DateFrom, 6));
  LRow := Rect(LBox.Left + ScalePx(10), LBox.Top + ScalePx(6), LBox.Right - ScalePx(10), LBox.Top + ScalePx(24));
  DrawLabel(LTitle, LRow, C_SMALL_SIZE, C_NAV_COLOR_TEXT, DT_LEFT, True);
  DrawValue(FSummary.Text('Entered'), C_COLOR_ENTERED, LPeriod.Entered(FHotActions));
  DrawValue(FSummary.Text('Changed'), C_COLOR_CHANGED, LPeriod.Changed(FHotActions));
end;

procedure TContractSummaryView.Paint;
var
  LTop: Integer;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := C_NAV_COLOR_CONTENT;
  Canvas.FillRect(ClientRect);
  if FSummary = nil then
  begin
    DrawLabel(FMessage, Rect(0, 0, ClientWidth, ScalePx(C_HEADING_HEIGHT)), C_TEXT_SIZE, C_NAV_COLOR_SUBTLE, DT_LEFT);
    Exit;
  end;
  LTop := -FScroll;
  PaintHeading(LTop);
  PaintTiles(LTop);
  PaintCharts(LTop);
  PaintShares(LTop);
  FContentHeight := LTop + FScroll;
  PaintTooltip;
end;

function TContractSummaryView.SlotAt(AX: Integer; AY: Integer; out AActions: Boolean): Integer;
var
  LActions: Boolean;
  LPlot: TRect;
begin
  Result   := C_NO_SLOT;
  AActions := False;
  if (FSummary = nil) or (Length(Periods) = 0) then
    Exit;
  for LActions := False to True do
  begin
    LPlot := FPlots[LActions];
    if LPlot.Contains(Point(AX, AY)) then
    begin
      Result   := (AX - LPlot.Left) * Length(Periods) div LPlot.Width;
      AActions := LActions;
    end;
  end;
end;

procedure TContractSummaryView.SetHot(AActions: Boolean; ASlot: Integer);
begin
  if (ASlot = FHotSlot) and (AActions = FHotActions) then
    Exit;
  FHotSlot    := ASlot;
  FHotActions := AActions;
  Invalidate;
end;

procedure TContractSummaryView.MouseMove(Shift: TShiftState; X: Integer; Y: Integer);
var
  LActions: Boolean;
  LSlot: Integer;
begin
  inherited;
  LSlot := SlotAt(X, Y, LActions);
  SetHot(LActions, LSlot);
  if (FSummary <> nil) and (FButtons[False].Contains(Point(X, Y)) or FButtons[True].Contains(Point(X, Y))) then
    Cursor := crHandPoint
  else
    Cursor := crDefault;
end;

procedure TContractSummaryView.MouseDown(Button: TMouseButton; Shift: TShiftState; X: Integer; Y: Integer);
begin
  inherited;
  if (Button <> mbLeft) or (FSummary = nil) or not FButtons[not FWeekly].Contains(Point(X, Y)) then
    Exit;
  FWeekly  := not FWeekly;
  FHotSlot := C_NO_SLOT;
  Invalidate;
end;

procedure TContractSummaryView.CMMouseLeave(var AMessage: TMessage);
begin
  inherited;
  SetHot(False, C_NO_SLOT);
end;

procedure TContractSummaryView.WMEraseBkgnd(var AMessage: TWMEraseBkgnd);
begin
  AMessage.Result := 1;
end;

function TContractSummaryView.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  if WheelDelta > 0 then
    FScroll := Max(0, FScroll - ScalePx(C_WHEEL_STEP))
  else
    FScroll := Min(Max(0, FContentHeight - ClientHeight), FScroll + ScalePx(C_WHEEL_STEP));
  FHotSlot := C_NO_SLOT;
  Invalidate;
  Result := True;
end;

end.
