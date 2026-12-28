unit fCalendar;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  uEntityDefs,
  fEntityEdit,
  fEntityList;

type
  /// Takvimde bir kayıt ([workspace].[GetEventsList]).
  TCalendarEvent = record
    EventID: Integer;
    View: Integer;
    IsAllDay: Boolean;
    IsPrivate: Boolean;
    StartAt: TDateTime;
    EndAt: TDateTime;
    Title: string;
    WhenText: string;
  end;

  /// Çizimde tıklanabilir alan: kayıt (EventIndex >= 0), "+n" satırı (C_HIT_MORE) ya da günün boş yeri
  /// (C_HIT_DAY).
  TCalendarHit = record
    Rect: TRect;
    EventIndex: Integer;
    Day: TDate;
  end;

  TCalendarMode = (cmMonth, cmWeek, cmList);

  /// Ajanda ekranları (Workspace: My Calendar, Team Calendar, Reminders, Duty Roster) için takvim. Modülün sağ
  /// tarafına gömülür; dört form aynı ekranı açar, ekran yalnızca kendi türündeki (View) kayıtları gösterir.
  ///   - Ay: 6 haftalık ızgara (pazartesi başlar); günde sığdığı kadar kayıt, sığmayanlar "+n" (çift tıkla
  ///     o günün haftası açılır).
  ///   - Hafta: 7 sütun; her günün kayıtları saat sırasıyla (saat ve başlık).
  ///   - Liste: genel liste ekranı (TfrmEntityList) gömülür; arama, silme ve sütunlar oradadır.
  /// Kayda çift tık giriş formunu (TfrmEventEdit) açar; günün boş yerine çift tık ya da New o güne yeni kayıt
  /// açar. Veri görünen aralık için REST'ten okunur (entities/list: events, DateFrom / DateTo). Tekrarlayan
  /// kayıt yalnızca ilk tarihinde görünür (liste gibi). Formun Tag değeri FormID'dir.
  TfrmCalendar = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    pnlTools: TPanel;
    btnPrev: TButton;
    btnToday: TButton;
    btnNext: TButton;
    lblPeriod: TLabel;
    btnMonth: TButton;
    btnWeek: TButton;
    btnList: TButton;
    btnNew: TButton;
    btnRefresh: TButton;
    pnlCalendar: TPanel;
    pbCalendar: TPaintBox;
    pnlList: TPanel;
    procedure btnListClick(Sender: TObject);
    procedure btnMonthClick(Sender: TObject);
    procedure btnNewClick(Sender: TObject);
    procedure btnNextClick(Sender: TObject);
    procedure btnPrevClick(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnTodayClick(Sender: TObject);
    procedure btnWeekClick(Sender: TObject);
    procedure pbCalendarDblClick(Sender: TObject);
    procedure pbCalendarMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure pbCalendarPaint(Sender: TObject);
    procedure pnlCalendarResize(Sender: TObject);
  strict private
    /// Seçili gün: dönem (ay / hafta) bu günden bulunur; New bu güne kayıt açar.
    FAnchor: TDate;
    FBusy: Boolean;
    FDef: TEntityDef;
    FDownHit: TCalendarHit;
    FEditClass: TfrmEntityEditClass;
    FEvents: TArray<TCalendarEvent>;
    FHits: TArray<TCalendarHit>;
    FList: TfrmEntityList;
    FMode: TCalendarMode;
    FPendingLoad: Boolean;
    FSelectedID: Integer;
    procedure AddHit(const ARect: TRect; AEventIndex: Integer; ADay: TDate);
    procedure DrawChip(ACanvas: TCanvas; const ARect: TRect; const AEvent: TCalendarEvent; ATwoLines: Boolean);
    procedure DrawMonth(ACanvas: TCanvas);
    procedure DrawWeek(ACanvas: TCanvas);
    procedure EventsLoaded(const AJson: string; const AError: string);
    function EventsOn(ADay: TDate): TArray<Integer>;
    function HitAt(X, Y: Integer): TCalendarHit;
    procedure LoadEvents;
    procedure NewOn(ADay: TDate);
    procedure OpenEvent(AEventIndex: Integer);
    procedure RangeOf(out AFrom: TDate; out ATo: TDate);
    function ScalePx(AValue: Integer): Integer;
    procedure SetBusy(ABusy: Boolean);
    procedure SetMode(AMode: TCalendarMode);
    procedure Setup(const ADef: TEntityDef; AEditClass: TfrmEntityEditClass);
    procedure ShowPeriod;
    procedure UpdateButtons;
  public
    /// Ekranı AParent içine gömülü açar. ADef ajanda ekranının tanımıdır (FormID, TypeValue = View, başlık);
    /// AEditClass giriş formudur. Dönen formun sahibi AParent'tır; çağıran, Busy True iken formu serbest
    /// bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; const ADef: TEntityDef;
      AEditClass: TfrmEntityEditClass): TfrmCalendar; static;
    /// Sunucudan yanıt bekleniyor (liste görünümündeki liste dahil).
    function Busy: Boolean;
  end;

implementation

{$R *.dfm}

uses
  System.JSON,
  System.Math,
  System.DateUtils,
  System.Threading,
  System.Generics.Collections,
  uApiClient,
  uAppContext,
  uAppTheme,
  uDesignTokens,
  uFormPages,
  uJsonHelper,
  uLiveForms,
  uLocalizer,
  uNavPane,
  uUserGrants;

const
  C_ENTITY_EVENTS = 'events';
  C_FIELD_ITEMS   = 'items';
  C_HIT_DAY       = -1;
  C_HIT_MORE      = -2;
  C_DAYS_IN_WEEK  = 7;
  C_MONTH_WEEKS   = 6;
  C_CAP_LOADING   = 23713;   // Loading... (035)

  C_GLYPH_CHEVRON_LEFT = #$E76B;

  // Ölçüler 96 DPI içindir.
  C_HEADER_HEIGHT = 28;
  C_DAY_NUMBER    = 24;
  C_CHIP_HEIGHT   = 20;
  C_CHIP_HEIGHT_2 = 38;
  C_CHIP_GAP      = 2;
  C_CELL_PAD      = 4;
  C_CHIP_BAR      = 3;
  C_SMALL_FONT    = 11;

  C_COLOR_GRID      = C_NAV_COLOR_BORDER;
  C_COLOR_OTHER_DAY = C_TOKEN_COLOR_SURFACE_MUTED;   // ayın dışındaki günler (Design\tokens.json)
  C_COLOR_CHIP      = C_TOKEN_COLOR_ACCENT_SUBTLE;
  C_COLOR_TODAY_TXT = C_TOKEN_COLOR_TEXT_ON_ACCENT;

  C_FORMAT_TIME   = 'hh:nn';
  C_FORMAT_DATE   = 'dd.mm.yyyy';
  C_FORMAT_JSON   = 'yyyy-mm-dd';
  C_FORMAT_MONTH  = 'mmmm yyyy';

function ParseDate(const AText: string): TDateTime;
begin
  if not TryISO8601ToDate(AText, Result, False) then
    Result := 0;
end;

// Pazartesi = 0 ... pazar = 6 sırasındaki günün kısa adı (FormatSettings.ShortDayNames pazardan başlar).
function WeekDayName(AIndex: Integer): string;
begin
  Result := FormatSettings.ShortDayNames[(AIndex + 1) mod C_DAYS_IN_WEEK + 1];
end;

{ TfrmCalendar }

class function TfrmCalendar.CreateEmbedded(AParent: TWinControl; const ADef: TEntityDef;
  AEditClass: TfrmEntityEditClass): TfrmCalendar;
begin
  Result := TfrmCalendar.Create(AParent);
  try
    Result.BorderStyle := bsNone;
    Result.Parent      := AParent;
    Result.Align       := alClient;
    Result.Setup(ADef, AEditClass);
    Result.Visible := True;
  except
    Result.Free;
    raise;
  end;
end;

procedure TfrmCalendar.Setup(const ADef: TEntityDef; AEditClass: TfrmEntityEditClass);
begin
  FDef       := ADef;
  FEditClass := AEditClass;
  FAnchor    := Date;
  // Tag = FormID: başlık ve yetki bu numaradan gelir.
  Tag := ADef.FormID;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.GlyphButton(btnPrev, C_GLYPH_CHEVRON_LEFT);
  TNavPane.GlyphButton(btnNext, C_GLYPH_CHEVRON_RIGHT);
  TNavPane.GlyphButton(btnRefresh, C_GLYPH_REFRESH);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlTools, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlCalendar, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlList, C_NAV_COLOR_CONTENT);
  lblTitle.Caption   := ADef.Title;
  lblInfo.Font.Color := C_NAV_COLOR_SUBTLE;
  SetMode(cmMonth);
end;

function TfrmCalendar.Busy: Boolean;
begin
  Result := FBusy or ((FList <> nil) and FList.Busy);
end;

function TfrmCalendar.ScalePx(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, 96);
end;

procedure TfrmCalendar.SetBusy(ABusy: Boolean);
begin
  FBusy := ABusy;
  UpdateButtons;
end;

procedure TfrmCalendar.UpdateButtons;
var
  LCalendar: Boolean;
begin
  LCalendar := FMode <> cmList;
  btnPrev.Visible    := LCalendar;
  btnToday.Visible   := LCalendar;
  btnNext.Visible    := LCalendar;
  lblPeriod.Visible  := LCalendar;
  btnNew.Visible     := LCalendar;
  btnRefresh.Visible := LCalendar;
  btnPrev.Enabled    := not FBusy;
  btnToday.Enabled   := not FBusy;
  btnNext.Enabled    := not FBusy;
  btnRefresh.Enabled := not FBusy;
  btnNew.Enabled     := not FBusy and TUserGrants.Can(Integer(Tag), gaCreate);
  // Açık görünümün düğmesi pasiftir.
  btnMonth.Enabled   := not Busy and (FMode <> cmMonth);
  btnWeek.Enabled    := not Busy and (FMode <> cmWeek);
  btnList.Enabled    := not Busy and (FMode <> cmList);
end;

// Görünüm değişir. Liste ilk istendiğinde oluşturulur; listeden takvime dönülünce kayıtlar yeniden okunur
// (listede değişmiş olabilir).
procedure TfrmCalendar.SetMode(AMode: TCalendarMode);
begin
  FMode := AMode;
  pnlHeader.Visible   := AMode <> cmList;
  pnlCalendar.Visible := AMode <> cmList;
  pnlList.Visible     := AMode = cmList;
  if (AMode = cmList) and (FList = nil) then
    FList := TfrmEntityList.CreateEmbedded(pnlList, FDef, FEditClass);
  UpdateButtons;
  if AMode <> cmList then
  begin
    ShowPeriod;
    LoadEvents;
  end;
end;

procedure TfrmCalendar.btnMonthClick(Sender: TObject);
begin
  if not Busy then
    SetMode(cmMonth);
end;

procedure TfrmCalendar.btnWeekClick(Sender: TObject);
begin
  if not Busy then
    SetMode(cmWeek);
end;

procedure TfrmCalendar.btnListClick(Sender: TObject);
begin
  if not Busy then
    SetMode(cmList);
end;

procedure TfrmCalendar.btnPrevClick(Sender: TObject);
begin
  if FMode = cmMonth then
    FAnchor := IncMonth(FAnchor, -1)
  else
    FAnchor := IncDay(FAnchor, -C_DAYS_IN_WEEK);
  ShowPeriod;
  LoadEvents;
end;

procedure TfrmCalendar.btnNextClick(Sender: TObject);
begin
  if FMode = cmMonth then
    FAnchor := IncMonth(FAnchor, 1)
  else
    FAnchor := IncDay(FAnchor, C_DAYS_IN_WEEK);
  ShowPeriod;
  LoadEvents;
end;

procedure TfrmCalendar.btnTodayClick(Sender: TObject);
begin
  FAnchor := Date;
  ShowPeriod;
  LoadEvents;
end;

procedure TfrmCalendar.btnRefreshClick(Sender: TObject);
begin
  LoadEvents;
end;

procedure TfrmCalendar.btnNewClick(Sender: TObject);
begin
  NewOn(FAnchor);
end;

// Görünen aralık: ayda ayın ilk gününün haftasından başlayan 6 hafta, haftada seçili günün haftası.
procedure TfrmCalendar.RangeOf(out AFrom: TDate; out ATo: TDate);
begin
  if FMode = cmMonth then
    AFrom := StartOfTheWeek(StartOfTheMonth(FAnchor))
  else
    AFrom := StartOfTheWeek(FAnchor);
  AFrom := Trunc(AFrom);
  if FMode = cmMonth then
    ATo := IncDay(AFrom, C_MONTH_WEEKS * C_DAYS_IN_WEEK - 1)
  else
    ATo := IncDay(AFrom, C_DAYS_IN_WEEK - 1);
end;

procedure TfrmCalendar.ShowPeriod;
var
  LFrom: TDate;
  LTo: TDate;
begin
  RangeOf(LFrom, LTo);
  if FMode = cmMonth then
    lblPeriod.Caption := FormatDateTime(C_FORMAT_MONTH, FAnchor)
  else
    lblPeriod.Caption := FormatDateTime(C_FORMAT_DATE, LFrom) + ' - ' + FormatDateTime(C_FORMAT_DATE, LTo);
end;

procedure TfrmCalendar.pnlCalendarResize(Sender: TObject);
begin
  pbCalendar.Invalidate;
end;

{ Veri }

procedure TfrmCalendar.LoadEvents;
var
  LClient: THVApiClient;
  LFilter: string;
  LFrom: TDate;
  LSelf: TfrmCalendar;
  LTicket: Integer;
  LTo: TDate;
begin
  if FBusy then
  begin
    FPendingLoad := True;
    Exit;
  end;
  RangeOf(LFrom, LTo);
  LClient := TAppContext.Client;
  LSelf   := Self;
  LFilter := Format('{"Language":"%s","View":%d,"DateFrom":"%s","DateTo":"%s"}',
    [TLocalizer.Language, FDef.TypeValue, FormatDateTime(C_FORMAT_JSON, LFrom), FormatDateTime(C_FORMAT_JSON, LTo)]);
  lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  SetBusy(True);
  LTicket := TLiveForms.Ticket(Self);
  TTask.Run(
    procedure
    var
      LError: string;
      LJson: string;
    begin
      LError := '';
      LJson  := '';
      try
        LJson := LClient.EntityList(C_ENTITY_EVENTS, LFilter);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          // Form yanıt beklenirken serbest kaldıysa sonuç atılır.
          if TLiveForms.IsLive(LTicket) then
          begin
            LSelf.SetBusy(False);
            LSelf.EventsLoaded(LJson, LError);
            if LSelf.FPendingLoad then
            begin
              LSelf.FPendingLoad := False;
              LSelf.LoadEvents;
            end;
          end;
        end);
    end);
end;

procedure TfrmCalendar.EventsLoaded(const AJson: string; const AError: string);
var
  LEvent: TCalendarEvent;
  LIndex: Integer;
  LItems: TJSONValue;
  LJson: TJSONValue;
  LRow: TJSONObject;
begin
  if AError <> '' then
  begin
    lblInfo.Caption := AError;
    Exit;
  end;
  lblInfo.Caption := '';
  FEvents := nil;
  LJson := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := nil;
    if LJson is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LJson), C_FIELD_ITEMS);
    if LItems is TJSONArray then
    begin
      for LIndex := 0 to TJSONArray(LItems).Count - 1 do
      begin
        if TJSONArray(LItems).Items[LIndex] is TJSONObject then
        begin
          LRow := TJSONObject(TJSONArray(LItems).Items[LIndex]);
          LEvent := Default(TCalendarEvent);
          LEvent.EventID   := TJsonHelper.Int(LRow, 'EventID');
          LEvent.View      := TJsonHelper.Int(LRow, 'View');
          LEvent.IsAllDay  := TJsonHelper.Bool(LRow, 'IsAllDay');
          LEvent.IsPrivate := TJsonHelper.Bool(LRow, 'IsPrivate');
          LEvent.StartAt   := ParseDate(TJsonHelper.Str(LRow, 'StartAt'));
          LEvent.EndAt     := ParseDate(TJsonHelper.Str(LRow, 'EndAt'));
          LEvent.Title     := TJsonHelper.Str(LRow, 'Title');
          LEvent.WhenText  := TJsonHelper.Str(LRow, 'WhenText');
          if LEvent.EndAt < LEvent.StartAt then
            LEvent.EndAt := LEvent.StartAt;
          FEvents := FEvents + [LEvent];
        end;
      end;
    end;
  finally
    LJson.Free;
  end;
  pbCalendar.Invalidate;
end;

// Günle kesişen kayıtlar ([gün, ertesi gün) aralığı; süresiz kayıt başlangıç anıyla), sunucunun sırasıyla
// (başlangıç zamanı). Tüm gün süren kayıtlar önce gelir.
function TfrmCalendar.EventsOn(ADay: TDate): TArray<Integer>;
var
  LAllDay: TArray<Integer>;
  LDayEnd: TDateTime;
  LEvent: TCalendarEvent;
  LIndex: Integer;
  LOthers: TArray<Integer>;
begin
  LAllDay := nil;
  LOthers := nil;
  LDayEnd := IncDay(ADay, 1);
  for LIndex := 0 to High(FEvents) do
  begin
    LEvent := FEvents[LIndex];
    if (LEvent.StartAt < LDayEnd) and
      ((LEvent.EndAt > ADay) or ((LEvent.EndAt = LEvent.StartAt) and (LEvent.StartAt >= ADay))) then
    begin
      if LEvent.IsAllDay then
        LAllDay := LAllDay + [LIndex]
      else
        LOthers := LOthers + [LIndex];
    end;
  end;
  Result := LAllDay + LOthers;
end;

{ Çizim }

procedure TfrmCalendar.AddHit(const ARect: TRect; AEventIndex: Integer; ADay: TDate);
var
  LHit: TCalendarHit;
begin
  LHit.Rect       := ARect;
  LHit.EventIndex := AEventIndex;
  LHit.Day        := ADay;
  FHits := FHits + [LHit];
end;

// Kayıt kutusu: solda renk çubuğu, saat ve başlık. Seçili kayıt çerçevelidir. ATwoLines: saat üstte, başlık
// altta (hafta görünümü).
procedure TfrmCalendar.DrawChip(ACanvas: TCanvas; const ARect: TRect; const AEvent: TCalendarEvent;
  ATwoLines: Boolean);
var
  LBar: TRect;
  LLine: TRect;
  LText: string;
  LTime: string;
begin
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := C_COLOR_CHIP;
  if AEvent.EventID = FSelectedID then
    ACanvas.Pen.Color := C_NAV_COLOR_ACCENT
  else
    ACanvas.Pen.Color := C_COLOR_CHIP;
  ACanvas.RoundRect(ARect.Left, ARect.Top, ARect.Right, ARect.Bottom, ScalePx(4), ScalePx(4));
  LBar := Rect(ARect.Left, ARect.Top, ARect.Left + ScalePx(C_CHIP_BAR), ARect.Bottom);
  ACanvas.Brush.Color := C_NAV_COLOR_ACCENT;
  ACanvas.FillRect(LBar);
  ACanvas.Brush.Style := bsClear;
  ACanvas.Font.Assign(Font);
  ACanvas.Font.Height := -ScalePx(C_SMALL_FONT + 1);
  ACanvas.Font.Color  := C_NAV_COLOR_TEXT;
  if AEvent.IsAllDay then
    LTime := ''
  else
    LTime := FormatDateTime(C_FORMAT_TIME, AEvent.StartAt);
  LLine := Rect(LBar.Right + ScalePx(C_CELL_PAD), ARect.Top, ARect.Right - ScalePx(C_CELL_PAD), ARect.Bottom);
  if ATwoLines then
  begin
    if not AEvent.IsAllDay and (AEvent.EndAt > AEvent.StartAt) and IsSameDay(AEvent.EndAt, AEvent.StartAt) then
      LTime := LTime + ' - ' + FormatDateTime(C_FORMAT_TIME, AEvent.EndAt);
    LLine.Bottom := LLine.Top + LLine.Height div 2;
    ACanvas.Font.Color := C_NAV_COLOR_SUBTLE;
    DrawText(ACanvas.Handle, PChar(LTime), Length(LTime), LLine,
      DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
    LLine := Rect(LLine.Left, LLine.Bottom, LLine.Right, ARect.Bottom);
    LText := AEvent.Title;
    ACanvas.Font.Color := C_NAV_COLOR_TEXT;
  end
  else if LTime <> '' then
    LText := LTime + ' ' + AEvent.Title
  else
    LText := AEvent.Title;
  DrawText(ACanvas.Handle, PChar(LText), Length(LText), LLine,
    DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
end;

procedure TfrmCalendar.pbCalendarPaint(Sender: TObject);
var
  LCanvas: TCanvas;
begin
  LCanvas := pbCalendar.Canvas;
  FHits := nil;
  LCanvas.Brush.Style := bsSolid;
  LCanvas.Brush.Color := C_NAV_COLOR_CONTENT;
  LCanvas.FillRect(pbCalendar.ClientRect);
  if FMode = cmMonth then
    DrawMonth(LCanvas)
  else if FMode = cmWeek then
    DrawWeek(LCanvas);
end;

// Ay: üstte gün adları, altında 6 x 7 gün. Günün numarası sol üstte (bugün vurgulu); altında sığdığı kadar
// kayıt, sığmayanlar için "+n".
procedure TfrmCalendar.DrawMonth(ACanvas: TCanvas);
var
  LCell: TRect;
  LCellHeight: Integer;
  LCellWidth: Integer;
  LChip: TRect;
  LCol: Integer;
  LDay: TDate;
  LDayEvents: TArray<Integer>;
  LFits: Integer;
  LFrom: TDate;
  LHeader: Integer;
  LIndex: Integer;
  LMore: string;
  LNumber: TRect;
  LRow: Integer;
  LText: string;
  LTo: TDate;
begin
  RangeOf(LFrom, LTo);
  LHeader     := ScalePx(C_HEADER_HEIGHT);
  LCellWidth  := pbCalendar.Width div C_DAYS_IN_WEEK;
  LCellHeight := (pbCalendar.Height - LHeader) div C_MONTH_WEEKS;
  if (LCellWidth <= 0) or (LCellHeight <= 0) then
    Exit;
  ACanvas.Font.Assign(Font);
  ACanvas.Font.Color := C_NAV_COLOR_SUBTLE;
  ACanvas.Brush.Style := bsClear;
  for LCol := 0 to C_DAYS_IN_WEEK - 1 do
  begin
    LCell := Rect(LCol * LCellWidth, 0, (LCol + 1) * LCellWidth, LHeader);
    LText := WeekDayName(LCol);
    DrawText(ACanvas.Handle, PChar(LText), Length(LText), LCell,
      DT_SINGLELINE or DT_VCENTER or DT_CENTER or DT_NOPREFIX);
  end;
  for LRow := 0 to C_MONTH_WEEKS - 1 do
  begin
    for LCol := 0 to C_DAYS_IN_WEEK - 1 do
    begin
      LDay  := IncDay(LFrom, LRow * C_DAYS_IN_WEEK + LCol);
      LCell := Rect(LCol * LCellWidth, LHeader + LRow * LCellHeight, (LCol + 1) * LCellWidth,
        LHeader + (LRow + 1) * LCellHeight);
      ACanvas.Brush.Style := bsSolid;
      if MonthOf(LDay) <> MonthOf(FAnchor) then
        ACanvas.Brush.Color := C_COLOR_OTHER_DAY
      else if SameDate(LDay, FAnchor) then
        ACanvas.Brush.Color := C_NAV_COLOR_HOT
      else
        ACanvas.Brush.Color := C_NAV_COLOR_CARD;
      ACanvas.Pen.Color := C_COLOR_GRID;
      ACanvas.Rectangle(LCell);
      AddHit(LCell, C_HIT_DAY, LDay);
      // Günün numarası; bugün dolu daire içinde.
      LNumber := Rect(0, 0, ScalePx(C_DAY_NUMBER - C_CELL_PAD), ScalePx(C_DAY_NUMBER - C_CELL_PAD));
      LNumber.Offset(LCell.Left + ScalePx(C_CELL_PAD), LCell.Top + ScalePx(C_CELL_PAD));
      LText := IntToStr(DayOf(LDay));
      ACanvas.Font.Assign(Font);
      if SameDate(LDay, Date) then
      begin
        ACanvas.Brush.Color := C_NAV_COLOR_ACCENT;
        ACanvas.Pen.Color   := C_NAV_COLOR_ACCENT;
        ACanvas.Ellipse(LNumber);
        ACanvas.Font.Color := C_COLOR_TODAY_TXT;
        ACanvas.Font.Style := [fsBold];
      end
      else if MonthOf(LDay) <> MonthOf(FAnchor) then
        ACanvas.Font.Color := C_NAV_COLOR_DISABLED
      else
        ACanvas.Font.Color := C_NAV_COLOR_TEXT;
      ACanvas.Brush.Style := bsClear;
      DrawText(ACanvas.Handle, PChar(LText), Length(LText), LNumber,
        DT_SINGLELINE or DT_VCENTER or DT_CENTER or DT_NOPREFIX);
      // Kayıtlar
      LDayEvents := EventsOn(LDay);
      LFits := (LCell.Height - ScalePx(C_DAY_NUMBER + C_CELL_PAD)) div ScalePx(C_CHIP_HEIGHT + C_CHIP_GAP);
      if Length(LDayEvents) > LFits then
        LFits := Max(0, LFits - 1);
      LChip := Rect(LCell.Left + ScalePx(C_CELL_PAD), LCell.Top + ScalePx(C_DAY_NUMBER + C_CELL_PAD),
        LCell.Right - ScalePx(C_CELL_PAD), LCell.Top + ScalePx(C_DAY_NUMBER + C_CELL_PAD + C_CHIP_HEIGHT));
      for LIndex := 0 to Min(LFits, Length(LDayEvents)) - 1 do
      begin
        DrawChip(ACanvas, LChip, FEvents[LDayEvents[LIndex]], False);
        AddHit(LChip, LDayEvents[LIndex], LDay);
        LChip.Offset(0, ScalePx(C_CHIP_HEIGHT + C_CHIP_GAP));
      end;
      if Length(LDayEvents) > LFits then
      begin
        LMore := Format('+%d', [Length(LDayEvents) - LFits]);
        ACanvas.Font.Assign(Font);
        ACanvas.Font.Height := -ScalePx(C_SMALL_FONT + 1);
        ACanvas.Font.Style  := [fsBold];
        ACanvas.Font.Color  := C_NAV_COLOR_ACCENT;
        ACanvas.Brush.Style := bsClear;
        DrawText(ACanvas.Handle, PChar(LMore), Length(LMore), LChip,
          DT_SINGLELINE or DT_VCENTER or DT_LEFT or DT_NOPREFIX);
        AddHit(LChip, C_HIT_MORE, LDay);
      end;
    end;
  end;
end;

// Hafta: 7 sütun; başlıkta gün adı ve tarih, altında günün kayıtları (saat ve başlık).
procedure TfrmCalendar.DrawWeek(ACanvas: TCanvas);
var
  LCell: TRect;
  LCellWidth: Integer;
  LChip: TRect;
  LCol: Integer;
  LDay: TDate;
  LDayEvents: TArray<Integer>;
  LFits: Integer;
  LFrom: TDate;
  LHeader: Integer;
  LHeaderRect: TRect;
  LIndex: Integer;
  LMore: string;
  LText: string;
  LTo: TDate;
begin
  RangeOf(LFrom, LTo);
  LHeader    := ScalePx(C_HEADER_HEIGHT * 2);
  LCellWidth := pbCalendar.Width div C_DAYS_IN_WEEK;
  if (LCellWidth <= 0) or (pbCalendar.Height <= LHeader) then
    Exit;
  for LCol := 0 to C_DAYS_IN_WEEK - 1 do
  begin
    LDay := IncDay(LFrom, LCol);
    LHeaderRect := Rect(LCol * LCellWidth, 0, (LCol + 1) * LCellWidth, LHeader);
    LCell := Rect(LHeaderRect.Left, LHeader, LHeaderRect.Right, pbCalendar.Height);
    ACanvas.Brush.Style := bsSolid;
    if SameDate(LDay, FAnchor) then
      ACanvas.Brush.Color := C_NAV_COLOR_HOT
    else
      ACanvas.Brush.Color := C_NAV_COLOR_CARD;
    ACanvas.Pen.Color := C_COLOR_GRID;
    ACanvas.Rectangle(LCell);
    AddHit(LCell, C_HIT_DAY, LDay);
    // Başlık: gün adı ve tarih (bugün vurgulu)
    ACanvas.Brush.Style := bsClear;
    ACanvas.Font.Assign(Font);
    if SameDate(LDay, Date) then
    begin
      ACanvas.Font.Color := C_NAV_COLOR_ACCENT;
      ACanvas.Font.Style := [fsBold];
    end
    else
      ACanvas.Font.Color := C_NAV_COLOR_SUBTLE;
    LText := WeekDayName(LCol) + ' ' + FormatDateTime('dd.mm', LDay);
    DrawText(ACanvas.Handle, PChar(LText), Length(LText), LHeaderRect,
      DT_SINGLELINE or DT_VCENTER or DT_CENTER or DT_NOPREFIX);
    AddHit(LHeaderRect, C_HIT_DAY, LDay);
    // Kayıtlar
    LDayEvents := EventsOn(LDay);
    LFits := (LCell.Height - ScalePx(C_CELL_PAD)) div ScalePx(C_CHIP_HEIGHT_2 + C_CHIP_GAP);
    if Length(LDayEvents) > LFits then
      LFits := Max(0, LFits - 1);
    LChip := Rect(LCell.Left + ScalePx(C_CELL_PAD), LCell.Top + ScalePx(C_CELL_PAD),
      LCell.Right - ScalePx(C_CELL_PAD), LCell.Top + ScalePx(C_CELL_PAD + C_CHIP_HEIGHT_2));
    for LIndex := 0 to Min(LFits, Length(LDayEvents)) - 1 do
    begin
      DrawChip(ACanvas, LChip, FEvents[LDayEvents[LIndex]], True);
      AddHit(LChip, LDayEvents[LIndex], LDay);
      LChip.Offset(0, ScalePx(C_CHIP_HEIGHT_2 + C_CHIP_GAP));
    end;
    if Length(LDayEvents) > LFits then
    begin
      LMore := Format('+%d', [Length(LDayEvents) - LFits]);
      ACanvas.Font.Assign(Font);
      ACanvas.Font.Style  := [fsBold];
      ACanvas.Font.Color  := C_NAV_COLOR_ACCENT;
      ACanvas.Brush.Style := bsClear;
      LChip.Bottom := LChip.Top + ScalePx(C_CHIP_HEIGHT);
      DrawText(ACanvas.Handle, PChar(LMore), Length(LMore), LChip,
        DT_SINGLELINE or DT_VCENTER or DT_LEFT or DT_NOPREFIX);
    end;
  end;
end;

{ Fare }

// Son çizilen alanlardan noktayı içeren en üstteki (en son eklenen); yoksa EventIndex = C_HIT_DAY, Day = 0.
function TfrmCalendar.HitAt(X, Y: Integer): TCalendarHit;
var
  LIndex: Integer;
  LFound: Boolean;
begin
  Result := Default(TCalendarHit);
  Result.EventIndex := C_HIT_DAY;
  LFound := False;
  for LIndex := High(FHits) downto 0 do
  begin
    if not LFound and FHits[LIndex].Rect.Contains(Point(X, Y)) then
    begin
      Result := FHits[LIndex];
      LFound := True;
    end;
  end;
end;

// Tıklanan kayıt ve gün seçilir. Ay görünümünde ayın dışındaki güne tıklanınca o güne ait ay açılır.
procedure TfrmCalendar.pbCalendarMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
var
  LOtherMonth: Boolean;
begin
  if Button <> mbLeft then
    Exit;
  FDownHit := HitAt(X, Y);
  if FDownHit.Day > 0 then
  begin
    if FDownHit.EventIndex >= 0 then
      FSelectedID := FEvents[FDownHit.EventIndex].EventID
    else
      FSelectedID := 0;
    LOtherMonth := (FMode = cmMonth) and (MonthOf(FDownHit.Day) <> MonthOf(FAnchor));
    FAnchor := FDownHit.Day;
    if LOtherMonth then
    begin
      ShowPeriod;
      LoadEvents;
    end;
    pbCalendar.Invalidate;
  end;
end;

// Çift tık: kayıt açılır; "+n" o günün haftasını açar; günün boş yeri o güne yeni kayıt açar.
procedure TfrmCalendar.pbCalendarDblClick(Sender: TObject);
begin
  if Busy or (FDownHit.Day = 0) then
    Exit;
  if FDownHit.EventIndex >= 0 then
    OpenEvent(FDownHit.EventIndex)
  else if FDownHit.EventIndex = C_HIT_MORE then
  begin
    FAnchor := FDownHit.Day;
    SetMode(cmWeek);
  end
  else if TUserGrants.Can(Integer(Tag), gaCreate) then
    NewOn(FDownHit.Day);
end;

// Kayıt kendi ekranının formuyla açılır: My Calendar kişinin nöbet ve hatırlatmalarını da gösterir; tür
// alanı giriş formunda sabittir, bu ekranın türüyle açılırsa kayıt bu ekrana taşınırdı. Kaydın ekranının
// formu bulunamaz ya da açılamazsa bu ekranın tanımıyla açılır (liste ekranındaki davranış).
procedure TfrmCalendar.OpenEvent(AEventIndex: Integer);
var
  LEvent: TCalendarEvent;
  LFormID: Integer;
  LPage: TFormPage;
  LTitle: string;
  LView: Integer;
begin
  LEvent  := FEvents[AEventIndex];
  LFormID := FDef.FormID;
  LView   := FDef.TypeValue;
  LTitle  := FDef.Title;
  if (LEvent.View <> FDef.TypeValue) and TFormPages.TryFindEntity(C_ENTITY_EVENTS, LEvent.View, LPage) and
    TUserGrants.CanOpen(LPage.FormID) then
  begin
    LFormID := LPage.FormID;
    LView   := LEvent.View;
    LTitle  := TLocalizer.FormTitle(LPage.FormID, FDef.Title);
  end;
  if FEditClass.EditRecord(LEvent.EventID, LFormID, FDef.TypeFilter, LView, LTitle) then
    LoadEvents;
end;

procedure TfrmCalendar.NewOn(ADay: TDate);
var
  LDefaults: string;
begin
  if Busy then
    Exit;
  LDefaults := Format('{"StartDate":"%s"}', [FormatDateTime(C_FORMAT_JSON, ADay)]);
  if FEditClass.NewRecord(FDef.FormID, FDef.TypeFilter, FDef.TypeValue, FDef.Title, LDefaults) then
    LoadEvents;
end;

end.
