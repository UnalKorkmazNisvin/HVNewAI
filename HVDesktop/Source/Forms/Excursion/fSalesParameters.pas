unit fSalesParameters;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Grids;

type
  /// Tablonun bir satırı: tur ve başlama tarihinden itibaren gün başına durum ('3' durdurulmuş, '1' turun çalıştığı
  /// gün, '0' çalışmadığı gün; Sql\068 GetStopsList).
  TSalesTourRow = record
    ExcursionID: Integer;
    Code: string;
    Name: string;
    /// Kartın çalıştığı günler: 7 karakter 0 / 1, Pazartesi ilk.
    WeekDays: string;
    Cells: string;
  end;

  /// Satış Parametreleri (10208; Sql\068): eski ekranın düzeni (ekran görüntüsü 06.12.2026). Başlama tarihinden
  /// itibaren 21 günlük tur x gün tablosu; gün hücresine tıklamak (ya da boşluk tuşu) o günün satışını durdurur /
  /// açar. Soldaki "Haftanın günleri" seçili turun çalıştığı günleridir; Güncelle kartın WeekDays alanına yazar.
  /// Tag = FormID.
  TfrmSalesParameters = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    btnRefresh: TButton;
    pnlLeft: TPanel;
    lblDateFrom: TLabel;
    dtpDateFrom: TDateTimePicker;
    grpWeekDays: TGroupBox;
    chkDay1: TCheckBox;
    chkDay2: TCheckBox;
    chkDay3: TCheckBox;
    chkDay4: TCheckBox;
    chkDay5: TCheckBox;
    chkDay6: TCheckBox;
    chkDay7: TCheckBox;
    btnWeekDaysUpdate: TButton;
    grdStops: TStringGrid;
    procedure btnRefreshClick(Sender: TObject);
    procedure btnWeekDaysUpdateClick(Sender: TObject);
    procedure dtpDateFromChange(Sender: TObject);
    procedure grdStopsDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure grdStopsKeyPress(Sender: TObject; var Key: Char);
    procedure grdStopsMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure grdStopsSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
  strict private
    /// Sunucudan yanıtı beklenen istek sayısı.
    FPending: Integer;
    FRows: TArray<TSalesTourRow>;
    /// Tablonun ilk günü (sunucunun döndürdüğü).
    FDateFrom: TDate;
    function CanChange(AAction: Integer): Boolean;
    function DayCheck(AIndex: Integer): TCheckBox;
    function DayOfColumn(ACol: Integer): Integer;
    procedure FillGrid;
    procedure FillWeekDays;
    function FilterJson(AExcursionID: Integer): string;
    procedure LoadRows(AExcursionID: Integer);
    procedure ReadRows(const AJson: string; out ARows: TArray<TSalesTourRow>; out ADateFrom: TDate);
    procedure RowsLoaded(AExcursionID: Integer; const AJson: string; const AError: string);
    function RowIndex(AGridRow: Integer): Integer;
    procedure RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
    procedure SaveStop(const ADataJson: string; AExcursionID: Integer);
    procedure SetPending(ADelta: Integer);
    procedure Setup(AFormID: Integer; const ATitle: string);
    procedure ToggleCell(ACol: Integer; ARow: Integer);
    procedure UpdateButtons;
  strict private
    // Açık formlar: arka plandaki isteğin sonucu, form bu arada serbest kaldıysa uygulanmaz.
    class var FLive: TList<TfrmSalesParameters>;
    class constructor CreateLive;
    class destructor DestroyLive;
    class function IsLive(AForm: TfrmSalesParameters): Boolean; static;
  public
    /// Sayfa bu ekranda açılıyor mu: stops tablosunun sayfası (10208).
    class function Supports(const AEntity: string): Boolean; static;
    /// Ekranı AParent içine gömülü açar. Dönen formun sahibi AParent'tır; çağıran, Busy True iken formu serbest
    /// bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; AFormID: Integer;
      const ATitle: string): TfrmSalesParameters; static;
    procedure AfterConstruction; override;
    destructor Destroy; override;
    /// Sunucudan yanıt bekleniyor.
    function Busy: Boolean;
  end;

implementation

{$R *.dfm}

uses
  System.DateUtils,
  System.JSON,
  System.Math,
  System.Threading,
  Winapi.Windows,
  Vcl.Graphics,
  uApiClient,
  uAppContext,
  uAppTheme,
  uDesignTokens,
  uJsonHelper,
  uLocalizer,
  uNavPane,
  uUserGrants;

const
  C_ENTITY_STOPS       = 'stops';
  C_FIELD_ITEMS        = 'items';
  C_FIELD_LANGUAGE     = 'Language';
  C_FIELD_VIEW         = 'View';
  C_FIELD_DATE_FROM    = 'DateFrom';
  C_FIELD_DAYS         = 'Days';
  C_FIELD_EXCURSION    = 'ExcursionID';
  C_FIELD_DATE         = 'Date';
  C_FIELD_WEEK_DAYS    = 'WeekDays';
  C_FIELD_OWNER_ID     = 'OwnerID';
  C_FIELD_OWNER_CODE   = 'OwnerCode';
  C_FIELD_OWNER_NAME   = 'OwnerName';
  C_FIELD_CELLS        = 'Cells';
  C_VIEW_MATRIX        = 0;
  C_DAY_COUNT          = 21;
  C_WEEK_LENGTH        = 7;
  C_NO_ID              = 0;
  C_NO_ENTRY           = -1;
  C_FIXED_ROWS         = 2;    // gün ve haftanın günü
  C_FIXED_COLUMNS      = 2;    // tur adı ve kayıt numarası (sabit değil, ilk iki sütun)
  C_COL_NAME           = 0;
  C_COL_ID             = 1;
  C_STATE_STOPPED      = '3';
  C_STATE_OPEN         = '1';
  C_ISO_DATE           = 'yyyy-mm-dd';
  C_HEADER_DATE        = 'dd-mm';
  C_TRUE_FLAG          = '1';
  C_FALSE_FLAG         = '0';
  C_CAP_TOUR_NAME      = 12227;   // Name of Tour
  C_CAP_RECORD_ID      = 10832;   // Record Id
  C_CAP_BEGIN_DATE     = 11935;   // Begin Date
  C_CAP_WEEK_DAYS      = 14121;   // Weekdays (Haftanın günleri)
  C_CAP_MONDAY         = 13018;   // Monday; 13019 Tuesday ... 13024 Sunday
  C_CAP_LOADING        = 23713;   // Loading... (035)
  C_CAP_SAVED          = 23727;   // Saved. (064)
  C_ACTION_CREATE      = 0;
  C_ACTION_UPDATE      = 1;
  C_BASE_PPI           = 96;
  C_TEXT_MARGIN        = 6;
  C_WIDTH_NAME         = 230;
  C_WIDTH_ID           = 55;
  C_WIDTH_DAY          = 66;
  // Gün hücresinin renkleri: turun çalıştığı gün (yeşil), satışı durdurulmuş gün (kırmızı).
  C_COLOR_OPEN         = C_TOKEN_COLOR_STATUS_AVAILABLE;   // Design\tokens.json
  C_COLOR_STOPPED      = C_TOKEN_COLOR_STATUS_STOPPED;
  C_KEY_TOGGLE         = ' ';

// 'yyyy-mm-dd' metni tarihe çevrilir; değilse False.
function TryIsoDate(const AText: string; out ADate: TDate): Boolean;
var
  LDay: Integer;
  LMonth: Integer;
  LValue: TDateTime;
  LYear: Integer;
begin
  ADate  := 0;
  Result := (Length(AText) >= Length(C_ISO_DATE)) and TryStrToInt(Copy(AText, 1, 4), LYear) and
    TryStrToInt(Copy(AText, 6, 2), LMonth) and TryStrToInt(Copy(AText, 9, 2), LDay) and
    TryEncodeDate(LYear, LMonth, LDay, LValue);
  if Result then
    ADate := DateOf(LValue);
end;

{ TfrmSalesParameters }

class constructor TfrmSalesParameters.CreateLive;
begin
  FLive := TList<TfrmSalesParameters>.Create;
end;

class destructor TfrmSalesParameters.DestroyLive;
begin
  FreeAndNil(FLive);
end;

class function TfrmSalesParameters.IsLive(AForm: TfrmSalesParameters): Boolean;
begin
  Result := (FLive <> nil) and FLive.Contains(AForm);
end;

procedure TfrmSalesParameters.AfterConstruction;
begin
  inherited;
  if FLive <> nil then
    FLive.Add(Self);
end;

destructor TfrmSalesParameters.Destroy;
begin
  if FLive <> nil then
    FLive.Remove(Self);
  // DFM okunamadan çıkılmışsa kontroller nil olabilir.
  if grdStops <> nil then
  begin
    grdStops.OnSelectCell := nil;
    grdStops.OnDrawCell   := nil;
    grdStops.OnMouseUp    := nil;
    grdStops.OnKeyPress   := nil;
  end;
  if dtpDateFrom <> nil then
    dtpDateFrom.OnChange := nil;
  inherited;
end;

class function TfrmSalesParameters.Supports(const AEntity: string): Boolean;
begin
  Result := SameText(AEntity, C_ENTITY_STOPS);
end;

class function TfrmSalesParameters.CreateEmbedded(AParent: TWinControl; AFormID: Integer;
  const ATitle: string): TfrmSalesParameters;
begin
  Result := TfrmSalesParameters.Create(AParent);
  try
    Result.BorderStyle := bsNone;
    Result.Parent      := AParent;
    Result.Align       := alClient;
    Result.Setup(AFormID, ATitle);
    Result.Visible := True;
  except
    Result.Free;
    raise;
  end;
end;

function TfrmSalesParameters.Busy: Boolean;
begin
  Result := FPending > 0;
end;

procedure TfrmSalesParameters.Setup(AFormID: Integer; const ATitle: string);
var
  LIndex: Integer;
begin
  // Tag = FormID: başlık ve yetki bu numaradan gelir.
  Tag := AFormID;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlLeft, C_NAV_COLOR_CONTENT);
  lblTitle.Caption    := ATitle;
  lblInfo.Font.Color  := C_NAV_COLOR_SUBTLE;
  lblDateFrom.Caption := TLocalizer.Caption(C_CAP_BEGIN_DATE, 'Begin Date');
  grpWeekDays.Caption := TLocalizer.Caption(C_CAP_WEEK_DAYS, 'Weekdays');
  for LIndex := 0 to C_WEEK_LENGTH - 1 do
    DayCheck(LIndex).Caption := TLocalizer.Caption(C_CAP_MONDAY + LIndex, FormatSettings.LongDayNames[(LIndex + 1) mod
      C_WEEK_LENGTH + 1]);
  FDateFrom := Date;
  dtpDateFrom.Date := FDateFrom;
  FillGrid;
  LoadRows(C_NO_ID);
end;

// Haftanın günü kutusu: 0 Pazartesi ... 6 Pazar.
function TfrmSalesParameters.DayCheck(AIndex: Integer): TCheckBox;
begin
  case AIndex of
    0: Result := chkDay1;
    1: Result := chkDay2;
    2: Result := chkDay3;
    3: Result := chkDay4;
    4: Result := chkDay5;
    5: Result := chkDay6;
  else
    Result := chkDay7;
  end;
end;

// Grid sütununun gün sırası (0 = başlama tarihi); tur sütunlarında C_NO_ENTRY.
function TfrmSalesParameters.DayOfColumn(ACol: Integer): Integer;
begin
  Result := C_NO_ENTRY;
  if (ACol >= C_FIXED_COLUMNS) and (ACol < C_FIXED_COLUMNS + C_DAY_COUNT) then
    Result := ACol - C_FIXED_COLUMNS;
end;

// Grid satırının kayıt sırası; boş ya da başlık satırında C_NO_ENTRY.
function TfrmSalesParameters.RowIndex(AGridRow: Integer): Integer;
begin
  Result := C_NO_ENTRY;
  if (AGridRow >= C_FIXED_ROWS) and (AGridRow - C_FIXED_ROWS <= High(FRows)) then
    Result := AGridRow - C_FIXED_ROWS;
end;

// Kayıt eklemek ya da değiştirmek için yetki (C_ACTION_...).
function TfrmSalesParameters.CanChange(AAction: Integer): Boolean;
begin
  if AAction = C_ACTION_CREATE then
    Result := TUserGrants.Can(Integer(Tag), gaCreate)
  else
    Result := TUserGrants.Can(Integer(Tag), gaUpdate);
end;

procedure TfrmSalesParameters.UpdateButtons;
var
  LIdle: Boolean;
begin
  LIdle := not Busy;
  btnRefresh.Enabled        := LIdle;
  dtpDateFrom.Enabled       := LIdle;
  btnWeekDaysUpdate.Enabled := LIdle and (RowIndex(grdStops.Row) >= 0) and CanChange(C_ACTION_CREATE);
end;

procedure TfrmSalesParameters.SetPending(ADelta: Integer);
begin
  FPending := Max(0, FPending + ADelta);
  UpdateButtons;
end;

// İş arka planda yapılır; sonuç (metin, hata) ana thread'de ADone'a verilir.
procedure TfrmSalesParameters.RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
var
  LSelf: TfrmSalesParameters;
begin
  LSelf := Self;
  SetPending(1);
  TTask.Run(
    procedure
    var
      LError: string;
      LResult: string;
    begin
      LError  := '';
      LResult := '';
      try
        LResult := AWork();
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          // Form yanıt beklenirken serbest kaldıysa sonuç atılır.
          if IsLive(LSelf) then
          begin
            LSelf.SetPending(-1);
            ADone(LResult, LError);
          end;
        end);
    end);
end;

// Süzgeç: dil, tur x gün görünümü, başlama tarihi, gün sayısı ve (yalnızca bir tur okunacaksa) tur.
function TfrmSalesParameters.FilterJson(AExcursionID: Integer): string;
var
  LFilter: TJSONObject;
begin
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair(C_FIELD_LANGUAGE, TLocalizer.Language);
    LFilter.AddPair(C_FIELD_VIEW, TJSONNumber.Create(C_VIEW_MATRIX));
    LFilter.AddPair(C_FIELD_DATE_FROM, FormatDateTime(C_ISO_DATE, dtpDateFrom.Date));
    LFilter.AddPair(C_FIELD_DAYS, TJSONNumber.Create(C_DAY_COUNT));
    if AExcursionID <> C_NO_ID then
      LFilter.AddPair(C_FIELD_EXCURSION, TJSONNumber.Create(AExcursionID));
    Result := LFilter.ToJSON;
  finally
    LFilter.Free;
  end;
end;

// AExcursionID = 0: bütün tablo okunur; değilse yalnızca o turun satırı yenilenir.
procedure TfrmSalesParameters.LoadRows(AExcursionID: Integer);
var
  LClient: THVApiClient;
  LExcursionID: Integer;
  LFilterJson: string;
  LSelf: TfrmSalesParameters;
begin
  LFilterJson  := FilterJson(AExcursionID);
  LClient      := TAppContext.Client;
  LExcursionID := AExcursionID;
  LSelf        := Self;
  if AExcursionID = C_NO_ID then
    lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_STOPS, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.RowsLoaded(LExcursionID, AJson, AError);
    end);
end;

procedure TfrmSalesParameters.ReadRows(const AJson: string; out ARows: TArray<TSalesTourRow>; out ADateFrom: TDate);
var
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LRoot: TJSONValue;
  LRow: TSalesTourRow;
begin
  ARows     := nil;
  ADateFrom := 0;
  LRoot     := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := nil;
    if LRoot is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LRoot), C_FIELD_ITEMS);
    if LItems is TJSONArray then
    begin
      for LIndex := 0 to TJSONArray(LItems).Count - 1 do
      begin
        if TJSONArray(LItems).Items[LIndex] is TJSONObject then
        begin
          LItem := TJSONObject(TJSONArray(LItems).Items[LIndex]);
          LRow  := Default(TSalesTourRow);
          LRow.ExcursionID := TJsonHelper.Int(LItem, C_FIELD_OWNER_ID);
          LRow.Code        := TJsonHelper.Str(LItem, C_FIELD_OWNER_CODE);
          LRow.Name        := TJsonHelper.Str(LItem, C_FIELD_OWNER_NAME);
          LRow.WeekDays    := TJsonHelper.Str(LItem, C_FIELD_WEEK_DAYS);
          LRow.Cells       := TJsonHelper.Str(LItem, C_FIELD_CELLS);
          if ADateFrom = 0 then
            TryIsoDate(TJsonHelper.Str(LItem, C_FIELD_DATE_FROM), ADateFrom);
          ARows := ARows + [LRow];
        end;
      end;
    end;
  finally
    LRoot.Free;
  end;
end;

// Bütün tablo okunduysa satırlar değiştirilir ve seçili tur korunur; tek tur okunduysa yalnızca onun satırı.
procedure TfrmSalesParameters.RowsLoaded(AExcursionID: Integer; const AJson: string; const AError: string);
var
  LDateFrom: TDate;
  LEntry: Integer;
  LIndex: Integer;
  LRows: TArray<TSalesTourRow>;
  LSelectedID: Integer;
begin
  if AError <> '' then
  begin
    lblInfo.Caption := AError;
    Exit;
  end;
  ReadRows(AJson, LRows, LDateFrom);
  if AExcursionID <> C_NO_ID then
  begin
    for LIndex := 0 to High(FRows) do
    begin
      if (FRows[LIndex].ExcursionID = AExcursionID) and (Length(LRows) > 0) then
        FRows[LIndex] := LRows[0];
    end;
    grdStops.Invalidate;
    FillWeekDays;
    Exit;
  end;
  if not Busy then
    lblInfo.Caption := '';
  LSelectedID := C_NO_ID;
  LEntry      := RowIndex(grdStops.Row);
  if LEntry <> C_NO_ENTRY then
    LSelectedID := FRows[LEntry].ExcursionID;
  FRows := LRows;
  if LDateFrom > 0 then
    FDateFrom := LDateFrom
  else
    FDateFrom := DateOf(dtpDateFrom.Date);
  FillGrid;
  for LIndex := 0 to High(FRows) do
  begin
    if FRows[LIndex].ExcursionID = LSelectedID then
      grdStops.Row := C_FIXED_ROWS + LIndex;
  end;
  FillWeekDays;
  UpdateButtons;
end;

procedure TfrmSalesParameters.FillGrid;
var
  LCol: Integer;
begin
  grdStops.ColCount := C_FIXED_COLUMNS + C_DAY_COUNT;
  grdStops.RowCount := C_FIXED_ROWS + Max(1, Length(FRows));
  grdStops.FixedRows := C_FIXED_ROWS;
  grdStops.ColWidths[C_COL_NAME] := MulDiv(C_WIDTH_NAME, CurrentPPI, C_BASE_PPI);
  grdStops.ColWidths[C_COL_ID]   := MulDiv(C_WIDTH_ID, CurrentPPI, C_BASE_PPI);
  for LCol := C_FIXED_COLUMNS to grdStops.ColCount - 1 do
    grdStops.ColWidths[LCol] := MulDiv(C_WIDTH_DAY, CurrentPPI, C_BASE_PPI);
  grdStops.Invalidate;
end;

// Seçili turun çalıştığı günler kutulara yazılır.
procedure TfrmSalesParameters.FillWeekDays;
var
  LEntry: Integer;
  LIndex: Integer;
  LWeekDays: string;
begin
  LWeekDays := '';
  LEntry    := RowIndex(grdStops.Row);
  if LEntry <> C_NO_ENTRY then
    LWeekDays := FRows[LEntry].WeekDays;
  for LIndex := 0 to C_WEEK_LENGTH - 1 do
    DayCheck(LIndex).Checked := (Length(LWeekDays) > LIndex) and (LWeekDays[LIndex + 1] = C_TRUE_FLAG);
end;

// Turun gün hücresi: o günün satışı durdurulur ya da açılır (sunucu durumu tersine çevirir); satır yenilenir.
procedure TfrmSalesParameters.ToggleCell(ACol: Integer; ARow: Integer);
var
  LData: TJSONObject;
  LDay: Integer;
  LEntry: Integer;
begin
  LDay   := DayOfColumn(ACol);
  LEntry := RowIndex(ARow);
  if Busy or (LDay = C_NO_ENTRY) or (LEntry = C_NO_ENTRY) or not CanChange(C_ACTION_CREATE) then
    Exit;
  LData := TJSONObject.Create;
  try
    LData.AddPair(C_FIELD_EXCURSION, TJSONNumber.Create(FRows[LEntry].ExcursionID));
    LData.AddPair(C_FIELD_DATE, FormatDateTime(C_ISO_DATE, IncDay(FDateFrom, LDay)));
    SaveStop(LData.ToJSON, FRows[LEntry].ExcursionID);
  finally
    LData.Free;
  end;
end;

procedure TfrmSalesParameters.SaveStop(const ADataJson: string; AExcursionID: Integer);
var
  LClient: THVApiClient;
  LDataJson: string;
  LExcursionID: Integer;
  LSelf: TfrmSalesParameters;
begin
  LClient      := TAppContext.Client;
  LDataJson    := ADataJson;
  LExcursionID := AExcursionID;
  LSelf        := Self;
  RunRequest(
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(C_ENTITY_STOPS, C_NO_ID, LDataJson));
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.lblInfo.Caption := AError
      else
      begin
        LSelf.lblInfo.Caption := TLocalizer.Caption(C_CAP_SAVED, 'Saved.');
        LSelf.LoadRows(LExcursionID);
      end;
    end);
end;

procedure TfrmSalesParameters.btnRefreshClick(Sender: TObject);
begin
  if not Busy then
    LoadRows(C_NO_ID);
end;

procedure TfrmSalesParameters.dtpDateFromChange(Sender: TObject);
begin
  if not Busy and (DateOf(dtpDateFrom.Date) <> FDateFrom) then
    LoadRows(C_NO_ID);
end;

// Seçili turun çalıştığı günler kartın WeekDays alanına yazılır.
procedure TfrmSalesParameters.btnWeekDaysUpdateClick(Sender: TObject);
var
  LData: TJSONObject;
  LEntry: Integer;
  LIndex: Integer;
  LWeekDays: string;
begin
  LEntry := RowIndex(grdStops.Row);
  if Busy or (LEntry = C_NO_ENTRY) or not CanChange(C_ACTION_CREATE) then
    Exit;
  LWeekDays := '';
  for LIndex := 0 to C_WEEK_LENGTH - 1 do
  begin
    if DayCheck(LIndex).Checked then
      LWeekDays := LWeekDays + C_TRUE_FLAG
    else
      LWeekDays := LWeekDays + C_FALSE_FLAG;
  end;
  LData := TJSONObject.Create;
  try
    LData.AddPair(C_FIELD_EXCURSION, TJSONNumber.Create(FRows[LEntry].ExcursionID));
    LData.AddPair(C_FIELD_WEEK_DAYS, LWeekDays);
    SaveStop(LData.ToJSON, FRows[LEntry].ExcursionID);
  finally
    LData.Free;
  end;
end;

procedure TfrmSalesParameters.grdStopsMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
var
  LCol: Integer;
  LRow: Integer;
begin
  if Button <> mbLeft then
    Exit;
  grdStops.MouseToCell(X, Y, LCol, LRow);
  if (LCol >= 0) and (LRow >= 0) then
    ToggleCell(LCol, LRow);
end;

procedure TfrmSalesParameters.grdStopsKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = C_KEY_TOGGLE then
  begin
    ToggleCell(grdStops.Col, grdStops.Row);
    Key := #0;
  end;
end;

// Satır değişince haftanın günleri seçili tura göre doldurulur; sunucu beklenirken satır değiştirilemez.
procedure TfrmSalesParameters.grdStopsSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
var
  LRowChanged: Boolean;
begin
  LRowChanged := ARow <> grdStops.Row;
  if LRowChanged and Busy then
  begin
    CanSelect := False;
    Exit;
  end;
  if LRowChanged then
    TThread.ForceQueue(nil,
      procedure
      begin
        if IsLive(Self) then
        begin
          FillWeekDays;
          UpdateButtons;
        end;
      end);
  grdStops.Invalidate;
end;

procedure TfrmSalesParameters.grdStopsDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect;
  AState: TGridDrawState);
var
  LAlign: Cardinal;
  LDay: Integer;
  LEntry: Integer;
  LState: Char;
  LText: string;
  LTextRect: TRect;
begin
  LDay   := DayOfColumn(ACol);
  LEntry := RowIndex(ARow);
  LText  := '';
  LAlign := DT_LEFT;
  LState := #0;
  grdStops.Canvas.Brush.Style := bsSolid;
  if ARow < C_FIXED_ROWS then
    grdStops.Canvas.Brush.Color := C_NAV_COLOR_PANE
  else if (LEntry <> C_NO_ENTRY) and (ARow = grdStops.Row) and (LDay = C_NO_ENTRY) then
    grdStops.Canvas.Brush.Color := C_NAV_COLOR_SELECTED
  else
    grdStops.Canvas.Brush.Color := C_NAV_COLOR_CARD;
  if (LEntry <> C_NO_ENTRY) and (LDay <> C_NO_ENTRY) and (LDay < Length(FRows[LEntry].Cells)) then
  begin
    LState := FRows[LEntry].Cells[LDay + 1];
    if LState = C_STATE_STOPPED then
      grdStops.Canvas.Brush.Color := C_COLOR_STOPPED
    else if LState = C_STATE_OPEN then
      grdStops.Canvas.Brush.Color := C_COLOR_OPEN;
  end;
  grdStops.Canvas.FillRect(ARect);
  // Seçili satırın gün hücreleri çerçeveyle gösterilir (renk durumu gösterir).
  if (LEntry <> C_NO_ENTRY) and (ARow = grdStops.Row) and (LDay <> C_NO_ENTRY) then
  begin
    grdStops.Canvas.Pen.Color := C_NAV_COLOR_SELECTED;
    grdStops.Canvas.Brush.Style := bsClear;
    grdStops.Canvas.Rectangle(ARect);
  end;
  // DefaultDrawing kapalıyken tuval tablonun yazı tipini kendiliğinden almaz.
  grdStops.Canvas.Font.Assign(grdStops.Font);
  grdStops.Canvas.Font.Color := C_NAV_COLOR_TEXT;
  if ARow = 0 then
  begin
    if ACol = C_COL_NAME then
      LText := TLocalizer.Caption(C_CAP_TOUR_NAME, 'Name of Tour')
    else if ACol = C_COL_ID then
      LText := TLocalizer.Caption(C_CAP_RECORD_ID, 'Record Id')
    else if LDay <> C_NO_ENTRY then
      LText := FormatDateTime(C_HEADER_DATE, IncDay(FDateFrom, LDay));
  end
  else if (ARow = 1) and (LDay <> C_NO_ENTRY) then
    // DayOfTheWeek: 1 Pazartesi ... 7 Pazar.
    LText := TLocalizer.Caption(C_CAP_MONDAY + DayOfTheWeek(IncDay(FDateFrom, LDay)) - 1, '')
  else if LEntry <> C_NO_ENTRY then
  begin
    if ACol = C_COL_NAME then
      LText := FRows[LEntry].Name
    else if ACol = C_COL_ID then
    begin
      LText  := IntToStr(FRows[LEntry].ExcursionID);
      LAlign := DT_RIGHT;
    end;
  end;
  if LDay <> C_NO_ENTRY then
    LAlign := DT_CENTER;
  if LText = '' then
    Exit;
  grdStops.Canvas.Brush.Style := bsClear;
  LTextRect := ARect;
  InflateRect(LTextRect, -MulDiv(C_TEXT_MARGIN, CurrentPPI, C_BASE_PPI), 0);
  DrawText(grdStops.Canvas.Handle, PChar(LText), Length(LText), LTextRect,
    DT_SINGLELINE or DT_VCENTER or LAlign or DT_END_ELLIPSIS or DT_NOPREFIX);
end;

end.
