unit fTransferPlanning;

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Grids,
  fContractRow,
  fTicketSales,
  uFieldPanel,
  uRecordGrid,
  uTicketChoices;

type
  TPlanningTab = (ptArrivals, ptDepartures, ptPair, ptSub, ptTasks);

  /// Sunucudan okunan listeler: günün plan satırları, araç görevleri ve alttaki yolcular.
  TPlanningData = (pdLines, pdTasks, pdGuests);

  TPlanningPane = (ppRows, ppLeft, ppGuests);

  TPlanningKeys = TDictionary<Integer, Boolean>;

  /// Transfer planlama (Sql\159): 12247 Transfer Planlama (otel x uçak tablosu), 12249 İkili Planlama (dönüşler ve
  /// gelişler yan yana), 12252 Ara Transferler. Seçilen satırlar ya da alttaki tek tek yolcular bir plan koduna
  /// yazılır; görevi sunucu açar, saatlerini ve aracını bulur. Tek tek seçilen yolcuda sınırlar aranmaz. Görevler
  /// sekmesinde görevin aracı, kişileri ve onayı düzenlenir. 'TransferEntryOpen' kapalıyken ekran salt okunurdur. Tag
  /// = FormID.
  TfrmTransferPlanning = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    btnRefresh: TButton;
    pnlTools: TPanel;
    lblTotals: TLabel;
    chkUnplanned: TCheckBox;
    btnAll: TButton;
    btnPlan: TButton;
    btnClear: TButton;
    btnEdit: TButton;
    btnApprove: TButton;
    btnFinish: TButton;
    btnDelete: TButton;
    btnExcel: TButton;
    tbcViews: TTabControl;
    pnlLeft: TPanel;
    lblLeft: TLabel;
    grdLeft: TDrawGrid;
    pnlRows: TPanel;
    lblRight: TLabel;
    grdRows: TDrawGrid;
    pnlGuests: TPanel;
    lblGuests: TLabel;
    grdGuests: TDrawGrid;
    procedure FormResize(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnAllClick(Sender: TObject);
    procedure btnPlanClick(Sender: TObject);
    procedure btnClearClick(Sender: TObject);
    procedure btnEditClick(Sender: TObject);
    procedure btnFlagClick(Sender: TObject);
    procedure btnDeleteClick(Sender: TObject);
    procedure btnExcelClick(Sender: TObject);
    procedure chkUnplannedClick(Sender: TObject);
    procedure tbcViewsChange(Sender: TObject);
    procedure GridKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure GridMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
  strict private
    FCells: TArray<TArray<TArray<TJSONObject>>>;   // [otel][uçak] -> plan satırları
    FChoices: TTicketChoices;
    FColumns: array[TPlanningPane] of TArray<TTicketColumn>;
    FData: array[TPlanningData] of TJSONObject;
    FDay: string;
    FEntry: TFieldPanel;
    FFilters: TFieldPanel;
    FGen: Integer;
    FGrids: array[TPlanningPane] of TRecordGrid;
    FGuestGen: Integer;
    FLoading: Integer;
    FPending: Integer;
    FPicked: TPlanningKeys;      // alttaki seçili yolcular
    FRegions: TArray<string>;
    FSelected: TPlanningKeys;    // seçili plan satırları; hepsi aynı yöndedir
    FShown: TArray<TJSONObject>;
    FSide: Integer;
    FTabs: TArray<TPlanningTab>;
    FType: Integer;
    procedure AddFields;
    procedure AfterSelection;
    procedure BuildMatrix;
    function CanWrite(AIsDelete: Boolean): Boolean;
    function CellLines(ARow: Integer; ACol: Integer): TArray<TJSONObject>;
    function CellText(AItem: TJSONObject; const AColumn: TTicketColumn): string;
    procedure ChoicesLoaded(const AJson: string; const AError: string);
    function ChosenLines: TArray<TJSONObject>;
    procedure ClearData;
    function CurrentTask: TJSONObject;
    procedure DataLoaded(AData: TPlanningData; AGen: Integer; const AJson: string; const AError: string;
      ASelectID: Integer);
    function Direction: Integer;
    procedure FieldChanged(Sender: TObject);
    procedure FillFilters;
    procedure GuestsColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
    procedure GuestsLoaded(AGen: Integer; const AJson: string; const AError: string);
    function IsMatrix: Boolean;
    function Items(AData: TPlanningData): TArray<TJSONObject>;
    procedure LeftColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
    function LineColumns: TArray<TTicketColumn>;
    procedure LoadChoices;
    procedure LoadData(AData: TPlanningData; ASelectID: Integer);
    procedure LoadDay(ASelectID: Integer);
    procedure LoadGuests;
    procedure RowsColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
    procedure RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
    procedure SavePlan(AIsClear: Boolean);
    procedure SaveRecord(const AEntity: string; AID: Integer; const ADataJson: string);
    procedure SetColumns(APane: TPlanningPane; const AColumns: TArray<TTicketColumn>);
    procedure SetPending(ADelta: Integer);
    procedure Setup(AFormID: Integer; AType: Integer; const ATitle: string);
    procedure SetupColumns;
    procedure ShowInfo(const AText: string);
    procedure ShowItems(APane: TPlanningPane; const AItems: TArray<TJSONObject>; const AIDField: string;
      ASelectID: Integer);
    procedure ShowMatrix;
    procedure ShowTotals;
    procedure ShowView(ASelectID: Integer);
    function Tab: TPlanningTab;
    function TargetLines: TArray<TJSONObject>;
    procedure TaskSelect(Sender: TObject);
    function TaskSetup(AItem: TJSONObject): TContractRowSetup;
    procedure ToggleAt(AGrid: TDrawGrid; ACol: Integer; ARow: Integer);
    procedure ToggleLines(const ALines: TArray<TJSONObject>);
    procedure UpdateButtons;
  public
    class function Supports(const AEntity: string): Boolean; static;
    /// Ekranı AParent içine gömülü açar. Dönen formun sahibi AParent'tır; çağıran, Busy True iken formu serbest
    /// bırakmamalıdır. AType: 1 - 3 (Sql\159).
    class function CreateEmbedded(AParent: TWinControl; AFormID: Integer; AType: Integer;
      const ATitle: string): TfrmTransferPlanning; static;
    destructor Destroy; override;
    /// Sunucudan yanıt bekleniyor.
    function Busy: Boolean;
  end;

implementation

{$R *.dfm}

uses
  System.Math,
  Winapi.Windows,
  uApiClient,
  uAppContext,
  uAppTheme,
  uClientLog,
  uFormRequest,
  uJsonHelper,
  uListExport,
  uLocalizer,
  uNavPane,
  uUserGrants,
  fMessage;

const
  C_ENTITY_PLANS    = 'operationplans';
  C_ENTITY_TASKS    = 'operationplantasks';
  C_TYPE_MATRIX     = 1;       // Transfer Planlama
  C_TYPE_DUAL       = 2;       // İkili Planlama
  C_TYPE_SUB        = 3;       // Ara Transferler
  C_DIRECTION_IN    = 1;
  C_DIRECTION_OUT   = 2;
  C_DIRECTION_SUB   = 3;
  C_VIEW_LINES      = 0;       // GetOperationPlansList @View
  C_VIEW_CHOICES    = 1;
  C_VIEW_GUESTS     = 2;
  C_VIEW_TASKS      = 3;
  C_AUTO_CODE       = '0';     // sıradaki kodu sunucu bulur
  C_FIELD_DATE      = 'PlanDate';
  C_FIELD_AIRPORT   = 'AirportID';
  C_FIELD_REGION    = 'RegionName';
  C_FIELD_OPERATOR  = 'OperatorID';
  C_FIELD_OPERATOR_CODE = 'OperatorCode';
  C_FIELD_CODE      = 'PlanCode';
  C_FIELD_TIME      = 'PlanTime';
  C_FIELD_ROUTE     = 'RouteID';
  C_FIELD_TYPE      = 'Type';
  C_FIELD_KEYS      = 'RowKeys';
  C_FIELD_LINE      = 'LineNo';
  C_FIELD_DIRECTION = 'Direction';
  C_FIELD_FLIGHT    = 'FlightKey';
  C_FIELD_HOTEL     = 'HotelID';
  C_FIELD_CLASS     = 'ClassID';
  C_FIELD_TASK      = 'TransferTaskID';
  C_FIELD_INFANT    = 'Infant';
  C_FIELD_PAX       = 'TotalPax';
  C_FIELD_APPROVED  = 'IsApproved';
  C_FIELD_FINISHED  = 'IsFinished';
  C_FIELD_STATE     = 'State';
  C_FIELD_SEATS     = 'FreeSeats';
  C_FIELD_VERSION   = 'RowVersion';
  C_CAP_ARRIVALS    = 10156;   // Arrivals
  C_CAP_DEPARTURES  = 10157;   // Departures
  C_CAP_TASKS       = 10896;   // Tasks
  C_CAP_FLIGHTS     = 20534;   // Flights
  C_CAP_FLIGHT      = 11082;   // Flight
  C_CAP_AIRPORT     = 10540;   // Airport
  C_CAP_ROUTE       = 10541;   // Route
  C_CAP_CLASS       = 15928;   // Transfer Class
  C_CAP_PASSENGERS  = 24044;   // Passengers
  C_CAP_GUEST       = 11760;   // Guest Name
  C_CAP_PAX         = 12694;   // Total Pax
  C_CAP_ADULT       = 12275;   // Adult
  C_CAP_CHILD       = 10675;   // Child
  C_CAP_INFANT      = 10676;   // Infant
  C_CAP_HOTEL       = 10097;   // Hotel
  C_CAP_HOTELS      = 20504;   // Hotels
  C_CAP_REGION      = 10538;   // Region
  C_CAP_SUBREGION   = 10539;   // Sub Region
  C_CAP_OPERATOR    = 11047;   // Operator
  C_CAP_VOUCHER     = 10096;   // Voucher
  C_CAP_NOTES       = 10243;   // Notes
  C_CAP_PICKUP_TIME = 10955;   // Pick up time
  C_CAP_TIME        = 11927;   // Time
  C_CAP_TASK_NO     = 16045;   // Task No
  C_CAP_PLAN_NO     = 12370;   // Plan No
  C_CAP_TYPE        = 12357;   // Type of Job
  C_CAP_START       = 17822;   // Start Time
  C_CAP_END         = 17823;   // End Time
  C_CAP_VEHICLE_TYPE = 15925;  // Vehicle Type
  C_CAP_VEHICLE     = 12291;   // Vehicle
  C_CAP_CARRIER     = 10392;   // Transfer Company
  C_CAP_PLATE       = 16084;   // Plate
  C_CAP_DRIVER      = 10348;   // Driver
  C_CAP_GUIDE       = 10345;   // Tour Guide
  C_CAP_TRANSFERIST = 10347;   // Transferist
  C_CAP_FREE_SEATS  = 12362;   // Free Seats
  C_CAP_MEETING     = 12321;   // Meeting Point
  C_CAP_RETURN      = 12323;   // Return Point
  C_CAP_TRANSFER_NOTES = 22659;   // Transfer Notes
  C_CAP_INTERNAL_NOTES = 22327;   // Internal Notes
  C_CAP_STATUS      = 10306;   // Status
  C_CAP_APPROVE     = 10251;   // Approve
  C_CAP_APPROVED    = 17900;   // Approved
  C_CAP_LOADING     = 23713;   // Loading...
  C_MESSAGE_CONFIRM_DELETE = 20882;   // silme onayı (fBaseEdit ile aynı)
  C_CONFIRM_NO      = 2;
  C_ALL_TEXT        = '-';
  C_NO_ID           = 0;
  C_PERCENT         = 100;
  C_HALF            = 50;
  C_GUESTS_SHARE    = 32;      // alttaki tablonun yüksekliği (%)
  C_MAX_CODE        = 6;
  C_MAX_PLATE       = 16;
  C_MAX_POINT       = 80;
  C_MAX_TRANSFER_NOTE = 540;
  C_MAX_INTERNAL_NOTE = 180;
  C_WIDTH_COUNT     = 48;
  C_WIDTH_SHORT     = 62;
  C_WIDTH_DATE      = 84;
  C_WIDTH_MEDIUM    = 100;
  C_WIDTH_CELL      = 104;
  C_WIDTH_NAME      = 160;
  C_WIDTH_FIELD     = 240;
  C_WIDTH_HOTEL     = 300;
  C_WIDTH_NOTE      = 494;

class function TfrmTransferPlanning.Supports(const AEntity: string): Boolean;
begin
  Result := SameText(AEntity, C_ENTITY_PLANS);
end;

class function TfrmTransferPlanning.CreateEmbedded(AParent: TWinControl; AFormID: Integer; AType: Integer;
  const ATitle: string): TfrmTransferPlanning;
begin
  Result := TfrmTransferPlanning.Create(AParent);
  try
    Result.BorderStyle := bsNone;
    Result.Parent      := AParent;
    Result.Align       := alClient;
    Result.Setup(AFormID, AType, ATitle);
    Result.Visible := True;
  except
    Result.Free;
    raise;
  end;
end;

destructor TfrmTransferPlanning.Destroy;
var
  LData: TPlanningData;
begin
  OnResize := nil;
  for LData := Low(TPlanningData) to High(TPlanningData) do
    FreeAndNil(FData[LData]);
  FPicked.Free;
  FSelected.Free;
  FChoices.Free;
  inherited;
end;

function TfrmTransferPlanning.Busy: Boolean;
begin
  Result := FPending > 0;
end;

procedure TfrmTransferPlanning.Setup(AFormID: Integer; AType: Integer; const ATitle: string);
var
  LTab: TPlanningTab;
begin
  // Tag = FormID: başlık ve yetki bu numaradan gelir.
  Tag       := AFormID;
  FType     := AType;
  FSide     := C_DIRECTION_OUT;
  FChoices  := TTicketChoices.Create;
  FSelected := TPlanningKeys.Create;
  FPicked   := TPlanningKeys.Create;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlTools, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlLeft, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlRows, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlGuests, C_NAV_COLOR_CONTENT);
  lblTitle.Caption     := ATitle;
  lblInfo.Font.Color   := C_NAV_COLOR_SUBTLE;
  lblLeft.Caption      := TLocalizer.Caption(C_CAP_DEPARTURES, 'Departures');
  lblRight.Caption     := TLocalizer.Caption(C_CAP_ARRIVALS, 'Arrivals');
  chkUnplanned.Caption := TLocalizer.Text('TransferPlanning.UnplannedOnly', 'Unplanned Only');
  btnAll.Caption       := TLocalizer.Text('TransferPlanning.SelectAll', 'Select All');
  btnPlan.Caption      := TLocalizer.Text('TransferPlans.SetPlan', 'Set Plan');
  btnClear.Caption     := TLocalizer.Text('TransferPlans.ClearPlan', 'Clear Plan');
  btnEdit.Caption      := TLocalizer.Text('TourPrices.Edit', 'Edit');
  case FType of
    C_TYPE_DUAL: FTabs := [ptPair, ptTasks];
    C_TYPE_SUB:  FTabs := [ptSub, ptTasks];
  else
    FTabs := [ptArrivals, ptDepartures, ptTasks];
  end;
  for LTab in FTabs do
  begin
    case LTab of
      ptArrivals:   tbcViews.Tabs.Add(TLocalizer.Caption(C_CAP_ARRIVALS, 'Arrivals'));
      ptDepartures: tbcViews.Tabs.Add(TLocalizer.Caption(C_CAP_DEPARTURES, 'Departures'));
      ptTasks:      tbcViews.Tabs.Add(TLocalizer.Caption(C_CAP_TASKS, 'Tasks'));
    else
      tbcViews.Tabs.Add(TLocalizer.Text('TransferPlanning.Plan', 'Plan'));
    end;
  end;
  tbcViews.TabIndex := 0;
  FGrids[ppRows]   := TRecordGrid.CreateFor(grdRows, [''], [0], []);
  FGrids[ppLeft]   := TRecordGrid.CreateFor(grdLeft, [''], [0], []);
  FGrids[ppGuests] := TRecordGrid.CreateFor(grdGuests, [''], [0], []);
  FGrids[ppRows].OnSelect      := TaskSelect;
  FGrids[ppRows].OnCellColor   := RowsColor;
  FGrids[ppLeft].OnCellColor   := LeftColor;
  FGrids[ppGuests].OnCellColor := GuestsColor;
  AddFields;
  tbcViewsChange(Self);
  LoadChoices;
end;

// Üstte süzgeç, sekmelerin altında planın kodu, saati ve yeni görevin güzergahı.
procedure TfrmTransferPlanning.AddFields;
begin
  FFilters := TFieldPanel.CreateIn(Self, Self, alTop, FieldChanged);
  FFilters.Top := pnlHeader.Height;
  FFilters.Add(C_FIELD_DATE, TLocalizer.Text('TransferPlanning.PlanDate', 'Plan Date'), fkDate, C_WIDTH_MEDIUM);
  if FType <> C_TYPE_SUB then
    FFilters.Add(C_FIELD_AIRPORT, TLocalizer.Caption(C_CAP_AIRPORT, 'Airport'), fkChoice, C_WIDTH_MEDIUM);
  FFilters.Add(C_FIELD_REGION, TLocalizer.Caption(C_CAP_REGION, 'Region'), fkChoice, C_WIDTH_NAME);
  FFilters.Add(C_FIELD_OPERATOR, TLocalizer.Caption(C_CAP_OPERATOR, 'Operator'), fkChoice, C_WIDTH_NAME);
  FFilters.Arrange;
  FFilters.SetDate(C_FIELD_DATE, FormatDateTime('yyyy-mm-dd', Date));
  FEntry := TFieldPanel.CreateIn(Self, Self, alTop, FieldChanged);
  FEntry.Top := tbcViews.Top + tbcViews.Height;
  FEntry.Add(C_FIELD_CODE, TLocalizer.Caption(C_CAP_PLAN_NO, 'Plan No'), fkText, C_WIDTH_MEDIUM, C_MAX_CODE);
  FEntry.Add(C_FIELD_TIME, TLocalizer.Caption(C_CAP_PICKUP_TIME, 'Pick up time'), fkTime, C_WIDTH_MEDIUM);
  if FType <> C_TYPE_SUB then
    FEntry.Add(C_FIELD_ROUTE, TLocalizer.Caption(C_CAP_ROUTE, 'Route'), fkChoice, C_WIDTH_FIELD);
  FEntry.Arrange;
end;

function TfrmTransferPlanning.Tab: TPlanningTab;
begin
  Result := FTabs[Max(0, tbcViews.TabIndex)];
end;

function TfrmTransferPlanning.IsMatrix: Boolean;
begin
  Result := Tab in [ptArrivals, ptDepartures];
end;

function TfrmTransferPlanning.Direction: Integer;
begin
  case Tab of
    ptDepartures: Result := C_DIRECTION_OUT;
    ptPair:       Result := FSide;
    ptSub:        Result := C_DIRECTION_SUB;
  else
    Result := C_DIRECTION_IN;
  end;
end;

procedure TfrmTransferPlanning.FormResize(Sender: TObject);
var
  LPane: TPlanningPane;
begin
  // DFM okunurken (kontroller henüz yokken) gelebilir.
  if (pnlGuests = nil) or (FGrids[High(TPlanningPane)] = nil) then
    Exit;
  pnlLeft.Width    := MulDiv(ClientWidth, C_HALF, C_PERCENT);
  pnlGuests.Height := MulDiv(ClientHeight, C_GUESTS_SHARE, C_PERCENT);
  for LPane := Low(TPlanningPane) to High(TPlanningPane) do
    FGrids[LPane].SizeColumns;
end;

{ ---------- Kolonlar ---------- }

function PaxColumns: TArray<TTicketColumn>;
begin
  Result := [
    TTicketColumn.Create('Adult', TLocalizer.Caption(C_CAP_ADULT, 'Adult'), C_WIDTH_COUNT, True),
    TTicketColumn.Create('Child', TLocalizer.Caption(C_CAP_CHILD, 'Child'), C_WIDTH_COUNT, True),
    TTicketColumn.Create(C_FIELD_INFANT, TLocalizer.Caption(C_CAP_INFANT, 'Infant'), C_WIDTH_COUNT, True),
    TTicketColumn.Create(C_FIELD_PAX, TLocalizer.Caption(C_CAP_PAX, 'Total Pax'), C_WIDTH_SHORT, True)];
end;

function PlanColumns: TArray<TTicketColumn>;
begin
  Result := [
    TTicketColumn.Create(C_FIELD_CODE, TLocalizer.Caption(C_CAP_PLAN_NO, 'Plan No'), C_WIDTH_SHORT),
    TTicketColumn.Create(C_FIELD_TIME, TLocalizer.Caption(C_CAP_PICKUP_TIME, 'Pick up time'), C_WIDTH_DATE)];
end;

function FlightColumns: TArray<TTicketColumn>;
begin
  Result := [
    TTicketColumn.Create('FlightTime', TLocalizer.Caption(C_CAP_TIME, 'Time'), C_WIDTH_SHORT),
    TTicketColumn.Create('FlightCode', TLocalizer.Caption(C_CAP_FLIGHT, 'Flight'), C_WIDTH_DATE),
    TTicketColumn.Create('Port', TLocalizer.Caption(C_CAP_AIRPORT, 'Airport'), C_WIDTH_SHORT)];
end;

function HotelColumns(AIsSub: Boolean): TArray<TTicketColumn>;
begin
  Result := [TTicketColumn.Create('HotelName', TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'), C_WIDTH_NAME)];
  if AIsSub then
    Result := Result + [TTicketColumn.Create('TargetHotelName',
      TLocalizer.Text('TransferPlanning.TargetHotel', 'Target Hotel'), C_WIDTH_NAME)];
end;

function TfrmTransferPlanning.LineColumns: TArray<TTicketColumn>;
begin
  Result := nil;
  if FType <> C_TYPE_SUB then
    Result := FlightColumns;
  Result := Result + HotelColumns(FType = C_TYPE_SUB) + [
    TTicketColumn.Create(C_FIELD_REGION, TLocalizer.Caption(C_CAP_REGION, 'Region'), C_WIDTH_MEDIUM),
    TTicketColumn.Create('SubRegionName', TLocalizer.Caption(C_CAP_SUBREGION, 'Sub Region'), C_WIDTH_MEDIUM)] +
    PlanColumns + PaxColumns + [
    TTicketColumn.Create(C_FIELD_OPERATOR_CODE, TLocalizer.Caption(C_CAP_OPERATOR, 'Operator'), C_WIDTH_DATE),
    TTicketColumn.Create('ClassName', TLocalizer.Caption(C_CAP_CLASS, 'Transfer Class'), C_WIDTH_DATE),
    TTicketColumn.Create('VehicleTypeName', TLocalizer.Caption(C_CAP_VEHICLE_TYPE, 'Vehicle Type'), C_WIDTH_DATE),
    TTicketColumn.Create(C_FIELD_STATE, TLocalizer.Caption(C_CAP_STATUS, 'Status'), C_WIDTH_DATE)];
end;

procedure TfrmTransferPlanning.SetupColumns;
var
  LGuests: TArray<TTicketColumn>;
begin
  LGuests := [
    TTicketColumn.Create('GuestName', TLocalizer.Caption(C_CAP_GUEST, 'Guest Name'), C_WIDTH_FIELD),
    TTicketColumn.Create('Voucher', TLocalizer.Caption(C_CAP_VOUCHER, 'Voucher'), C_WIDTH_MEDIUM)];
  if FType <> C_TYPE_SUB then
    LGuests := LGuests + FlightColumns;
  SetColumns(ppGuests, LGuests + HotelColumns(FType = C_TYPE_SUB) + PlanColumns + PaxColumns + [
    TTicketColumn.Create(C_FIELD_OPERATOR_CODE, TLocalizer.Caption(C_CAP_OPERATOR, 'Operator'), C_WIDTH_DATE),
    TTicketColumn.Create('ClassName', TLocalizer.Caption(C_CAP_CLASS, 'Transfer Class'), C_WIDTH_DATE),
    TTicketColumn.Create('Notes', TLocalizer.Caption(C_CAP_NOTES, 'Notes'), C_WIDTH_NAME)]);
  SetColumns(ppLeft, LineColumns);
  // Tablonun kolonları uçaklardır (ShowMatrix); sabit kolon yalnızca oradadır.
  if IsMatrix then
    Exit;
  grdRows.FixedCols := 0;
  if Tab <> ptTasks then
    SetColumns(ppRows, LineColumns)
  else
    SetColumns(ppRows, [
      TTicketColumn.Create('TaskNo', TLocalizer.Caption(C_CAP_TASK_NO, 'Task No'), C_WIDTH_SHORT, True),
      TTicketColumn.Create(C_FIELD_CODE, TLocalizer.Caption(C_CAP_PLAN_NO, 'Plan No'), C_WIDTH_SHORT),
      TTicketColumn.Create('DirectionName', TLocalizer.Caption(C_CAP_TYPE, 'Type of Job'), C_WIDTH_DATE),
      TTicketColumn.Create('FlightCodes', TLocalizer.Caption(C_CAP_FLIGHTS, 'Flights'), C_WIDTH_MEDIUM),
      TTicketColumn.Create('StartTime', TLocalizer.Caption(C_CAP_START, 'Start Time'), C_WIDTH_DATE),
      TTicketColumn.Create('EndTime', TLocalizer.Caption(C_CAP_END, 'End Time'), C_WIDTH_DATE)] + PaxColumns + [
      TTicketColumn.Create(C_FIELD_SEATS, TLocalizer.Caption(C_CAP_FREE_SEATS, 'Free Seats'), C_WIDTH_DATE, True),
      TTicketColumn.Create('Hotels', TLocalizer.Caption(C_CAP_HOTELS, 'Hotels'), C_WIDTH_SHORT, True),
      TTicketColumn.Create(C_FIELD_REGION, TLocalizer.Caption(C_CAP_REGION, 'Region'), C_WIDTH_MEDIUM),
      TTicketColumn.Create('ClassName', TLocalizer.Caption(C_CAP_CLASS, 'Transfer Class'), C_WIDTH_DATE),
      TTicketColumn.Create('VehicleTypeName', TLocalizer.Caption(C_CAP_VEHICLE_TYPE, 'Vehicle Type'), C_WIDTH_DATE),
      TTicketColumn.Create('VehicleCode', TLocalizer.Caption(C_CAP_VEHICLE, 'Vehicle'), C_WIDTH_DATE),
      TTicketColumn.Create('Plate', TLocalizer.Caption(C_CAP_PLATE, 'Plate'), C_WIDTH_DATE),
      TTicketColumn.Create('CarrierName', TLocalizer.Caption(C_CAP_CARRIER, 'Transfer Company'), C_WIDTH_MEDIUM),
      TTicketColumn.Create('DriverName', TLocalizer.Caption(C_CAP_DRIVER, 'Driver'), C_WIDTH_MEDIUM),
      TTicketColumn.Create('GuideName', TLocalizer.Caption(C_CAP_GUIDE, 'Tour Guide'), C_WIDTH_MEDIUM),
      TTicketColumn.Create('TransferistName', TLocalizer.Caption(C_CAP_TRANSFERIST, 'Transferist'), C_WIDTH_MEDIUM),
      TTicketColumn.Create(C_FIELD_STATE, TLocalizer.Caption(C_CAP_STATUS, 'Status'), C_WIDTH_DATE),
      TTicketColumn.Create('MeetingPoint', TLocalizer.Caption(C_CAP_MEETING, 'Meeting Point'), C_WIDTH_NAME),
      TTicketColumn.Create('UetdsNo', TLocalizer.Text('TransferPlanning.UetdsNo', 'UETDS No'), C_WIDTH_MEDIUM),
      TTicketColumn.Create('TransferNotes', TLocalizer.Caption(C_CAP_TRANSFER_NOTES, 'Transfer Notes'),
        C_WIDTH_NAME),
      TTicketColumn.Create('InternalNotes', TLocalizer.Caption(C_CAP_INTERNAL_NOTES, 'Internal Notes'),
        C_WIDTH_NAME)]);
end;

procedure TfrmTransferPlanning.SetColumns(APane: TPlanningPane; const AColumns: TArray<TTicketColumn>);
var
  LColumn: TTicketColumn;
  LNumbers: TRecordColumns;
  LTitles: TArray<string>;
  LWidths: TArray<Integer>;
begin
  FColumns[APane] := AColumns;
  LTitles  := nil;
  LWidths  := nil;
  LNumbers := [];
  for LColumn in AColumns do
  begin
    if LColumn.IsNumber then
      Include(LNumbers, Length(LTitles));
    LTitles := LTitles + [LColumn.Title];
    LWidths := LWidths + [LColumn.Width];
  end;
  FGrids[APane].SetColumns(LTitles, LWidths, LNumbers);
end;

{ ---------- Durum ---------- }

// Yetki ve planın bu sistemde açık olması; son denetim sunucudadır.
function TfrmTransferPlanning.CanWrite(AIsDelete: Boolean): Boolean;
begin
  if AIsDelete then
    Result := TUserGrants.Can(Integer(Tag), gaDelete)
  else
    Result := TUserGrants.Can(Integer(Tag), gaUpdate);
  Result := Result and FChoices.EntryOpen;
end;

function IsPlanned(ALine: TJSONObject): Boolean;
begin
  Result := TJsonHelper.Int(ALine, C_FIELD_TASK) <> C_NO_ID;
end;

function IsClosed(ARow: TJSONObject): Boolean;
begin
  Result := (TJsonHelper.Int(ARow, C_FIELD_APPROVED) = 1) or (TJsonHelper.Int(ARow, C_FIELD_FINISHED) = 1);
end;

procedure TfrmTransferPlanning.UpdateButtons;
var
  LHasPlan: Boolean;
  LIdle: Boolean;
  LIsTasks: Boolean;
  LLine: TJSONObject;
  LTarget: TArray<TJSONObject>;
  LTask: TJSONObject;
  LUpdate: Boolean;
begin
  LIdle    := not Busy;
  LIsTasks := Tab = ptTasks;
  LTask    := CurrentTask;
  LTarget  := TargetLines;
  LUpdate  := LIdle and CanWrite(False);
  LHasPlan := False;
  for LLine in LTarget do
    LHasPlan := LHasPlan or IsPlanned(LLine);
  btnEdit.Visible      := LIsTasks;
  btnApprove.Visible   := LIsTasks;
  btnFinish.Visible    := LIsTasks;
  btnDelete.Visible    := LIsTasks;
  btnAll.Visible       := not LIsTasks;
  btnPlan.Visible      := not LIsTasks;
  btnClear.Visible     := not LIsTasks;
  chkUnplanned.Visible := not LIsTasks;
  btnApprove.Caption := TLocalizer.Caption(C_CAP_APPROVE, 'Approve');
  btnFinish.Caption  := TLocalizer.Text('TransferPlans.SetFinished', 'Set as Finished');
  if (LTask <> nil) and (TJsonHelper.Int(LTask, C_FIELD_APPROVED) = 1) then
    btnApprove.Caption := TLocalizer.Text('TransferPlans.RemoveApproval', 'Remove Approval');
  if (LTask <> nil) and (TJsonHelper.Int(LTask, C_FIELD_FINISHED) = 1) then
    btnFinish.Caption := TLocalizer.Text('TransferPlans.Reopen', 'Reopen Task');
  btnRefresh.Enabled := LIdle;
  btnAll.Enabled     := LIdle and (Length(FShown) > 0);
  btnPlan.Enabled    := LUpdate and (Length(LTarget) > 0);
  btnClear.Enabled   := LUpdate and LHasPlan;
  btnApprove.Enabled := LUpdate and (LTask <> nil);
  btnFinish.Enabled  := btnApprove.Enabled;
  btnEdit.Enabled    := btnApprove.Enabled and not IsClosed(LTask);
  btnDelete.Enabled  := LIdle and CanWrite(True) and (LTask <> nil) and not IsClosed(LTask);
  btnExcel.Enabled   := LIdle and ((LIsTasks and (LTask <> nil)) or (not LIsTasks and (Length(FShown) > 0)));
end;

procedure TfrmTransferPlanning.SetPending(ADelta: Integer);
begin
  FPending := Max(0, FPending + ADelta);
  UpdateButtons;
end;

// Gösterilecek bir şey yoksa ve plan eski sistemdeyse bunu söyler.
procedure TfrmTransferPlanning.ShowInfo(const AText: string);
begin
  lblInfo.Caption := AText;
  if (AText = '') and not FChoices.EntryOpen then
    lblInfo.Caption := TLocalizer.Text('TransferMonitor.ViewOnly',
      'Transfers are still planned in the old system. This screen is view only.');
  lblInfo.Hint     := lblInfo.Caption;
  lblInfo.ShowHint := True;
end;

procedure TfrmTransferPlanning.RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
var
  LDone: TProc<string, string>;
  LSelf: TfrmTransferPlanning;
begin
  LDone := ADone;
  LSelf := Self;
  SetPending(1);
  TFormRequest.Run(Self, AWork,
    procedure(AResult: string; AError: string)
    begin
      LSelf.SetPending(-1);
      LDone(AResult, AError);
    end);
end;

{ ---------- Okuma ---------- }

procedure TfrmTransferPlanning.LoadChoices;
var
  LClient: THVApiClient;
  LFilterJson: string;
  LSelf: TfrmTransferPlanning;
begin
  LClient     := TAppContext.Client;
  LFilterJson := Format('{"Language":"%s","Type":%d,"View":%d}', [TLocalizer.Language, FType, C_VIEW_CHOICES]);
  LSelf       := Self;
  ShowInfo(TLocalizer.Caption(C_CAP_LOADING, 'Loading...'));
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_PLANS, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.ChoicesLoaded(AJson, AError);
    end);
end;

procedure TfrmTransferPlanning.ChoicesLoaded(const AJson: string; const AError: string);
begin
  if AError <> '' then
  begin
    ShowInfo(AError);
    Exit;
  end;
  FChoices.Load(AJson);
  if FType <> C_TYPE_SUB then
  begin
    FFilters.SetChoices(C_FIELD_AIRPORT, FChoices.Choices('Airport', C_ALL_TEXT));
    FFilters.SetChoiceID(C_FIELD_AIRPORT, C_NO_ID);
    FEntry.SetChoices(C_FIELD_ROUTE, FChoices.Choices('Route', C_ALL_TEXT));
    FEntry.SetChoiceID(C_FIELD_ROUTE, C_NO_ID);
  end;
  LoadDay(C_NO_ID);
end;

// Ekrandaki satırlar FData'nın nesneleridir: önce ekran boşaltılır, sonra veriler bırakılır.
procedure TfrmTransferPlanning.ClearData;
var
  LData: TPlanningData;
begin
  Inc(FGuestGen);
  FShown := nil;
  FCells := nil;
  FSelected.Clear;
  FPicked.Clear;
  FGrids[ppRows].SetRows(nil, C_NO_ID);
  FGrids[ppLeft].SetRows(nil, C_NO_ID);
  FGrids[ppGuests].SetRows(nil, C_NO_ID);
  for LData := Low(TPlanningData) to High(TPlanningData) do
    FreeAndNil(FData[LData]);
end;

// ASelectID Görevler sekmesinde seçilecek görevdir.
procedure TfrmTransferPlanning.LoadDay(ASelectID: Integer);
var
  LMessage: string;
begin
  if not FFilters.TryValidate(LMessage) then
  begin
    ShowInfo(LMessage);
    Exit;
  end;
  Inc(FGen);
  FDay := FFilters.Value(C_FIELD_DATE);
  ClearData;
  if FDay = '' then
  begin
    ShowView(C_NO_ID);
    Exit;
  end;
  FLoading := Ord(pdGuests);
  ShowInfo(TLocalizer.Caption(C_CAP_LOADING, 'Loading...'));
  LoadData(pdLines, ASelectID);
  LoadData(pdTasks, ASelectID);
end;

procedure TfrmTransferPlanning.LoadData(AData: TPlanningData; ASelectID: Integer);
var
  LClient: THVApiClient;
  LData: TPlanningData;
  LEntity: string;
  LFilterJson: string;
  LGen: Integer;
  LSelectID: Integer;
  LSelf: TfrmTransferPlanning;
  LView: Integer;
begin
  LClient   := TAppContext.Client;
  LData     := AData;
  LGen      := FGen;
  LSelectID := ASelectID;
  LSelf     := Self;
  LEntity   := C_ENTITY_PLANS;
  LView     := C_VIEW_LINES;
  if AData = pdTasks then
  begin
    LEntity := C_ENTITY_TASKS;
    LView   := C_VIEW_TASKS;
  end;
  LFilterJson := Format('{"Language":"%s","Type":%d,"View":%d,"PlanDate":"%s"}', [TLocalizer.Language, FType, LView,
    FDay]);
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(LEntity, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.DataLoaded(LData, LGen, AJson, AError, LSelectID);
    end);
end;

procedure TfrmTransferPlanning.DataLoaded(AData: TPlanningData; AGen: Integer; const AJson: string;
  const AError: string; ASelectID: Integer);
var
  LRoot: TJSONValue;
begin
  // Bu arada başka bir gün okunduysa yanıt atılır.
  if AGen <> FGen then
    Exit;
  if AError <> '' then
  begin
    // Kalan yanıtlar da atılır; eksik veriyle plan gösterilmez.
    Inc(FGen);
    ShowInfo(AError);
    Exit;
  end;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  if LRoot is TJSONObject then
  begin
    FreeAndNil(FData[AData]);
    FData[AData] := TJSONObject(LRoot);
  end
  else
    LRoot.Free;
  Dec(FLoading);
  if FLoading > 0 then
    Exit;
  ShowInfo('');
  FillFilters;
  ShowView(ASelectID);
end;

function TfrmTransferPlanning.Items(AData: TPlanningData): TArray<TJSONObject>;
var
  LIndex: Integer;
  LItems: TJSONValue;
begin
  Result := nil;
  LItems := nil;
  if FData[AData] <> nil then
    LItems := TJsonHelper.Find(FData[AData], 'items');
  if not (LItems is TJSONArray) then
    Exit;
  for LIndex := 0 to TJSONArray(LItems).Count - 1 do
  begin
    if TJSONArray(LItems).Items[LIndex] is TJSONObject then
      Result := Result + [TJSONObject(TJSONArray(LItems).Items[LIndex])];
  end;
end;

// Bölge ve operatör listeleri günün satırlarındandır; seçili bölge o gün varsa korunur.
procedure TfrmTransferPlanning.FillFilters;
var
  LChoices: TArray<TFieldChoice>;
  LID: Integer;
  LIndex: Integer;
  LLine: TJSONObject;
  LNames: TStringList;
  LRegion: string;
begin
  LRegion := '';
  LID     := FFilters.ChoiceID(C_FIELD_REGION);
  if LID <> C_NO_ID then
    LRegion := FRegions[LID - 1];
  LNames := TStringList.Create(dupIgnore, True, False);
  try
    for LLine in Items(pdLines) do
    begin
      if TJsonHelper.Str(LLine, C_FIELD_REGION) <> '' then
        LNames.Add(TJsonHelper.Str(LLine, C_FIELD_REGION));
    end;
    FRegions := LNames.ToStringArray;
    LChoices := [TFieldChoice.Create(C_NO_ID, C_ALL_TEXT)];
    for LIndex := 0 to High(FRegions) do
      LChoices := LChoices + [TFieldChoice.Create(LIndex + 1, FRegions[LIndex])];
    FFilters.SetChoices(C_FIELD_REGION, LChoices);
    FFilters.SetChoiceID(C_FIELD_REGION, LNames.IndexOf(LRegion) + 1);
    LNames.Clear;
    for LLine in Items(pdLines) do
    begin
      LID := TJsonHelper.Int(LLine, C_FIELD_OPERATOR);
      if (LID <> C_NO_ID) and (LNames.IndexOf(TJsonHelper.Str(LLine, C_FIELD_OPERATOR_CODE)) < 0) then
        LNames.AddObject(TJsonHelper.Str(LLine, C_FIELD_OPERATOR_CODE), TObject(NativeInt(LID)));
    end;
    LChoices := [TFieldChoice.Create(C_NO_ID, C_ALL_TEXT)];
    LID      := FFilters.ChoiceID(C_FIELD_OPERATOR);
    for LIndex := 0 to LNames.Count - 1 do
      LChoices := LChoices + [TFieldChoice.Create(Integer(NativeInt(LNames.Objects[LIndex])), LNames[LIndex])];
    FFilters.SetChoices(C_FIELD_OPERATOR, LChoices);
    // Seçili operatör o gün yoksa süzgeç kalkar.
    if (LID = C_NO_ID) or (FFilters.ChoiceID(C_FIELD_OPERATOR) <> LID) then
      FFilters.SetChoiceID(C_FIELD_OPERATOR, C_NO_ID);
  finally
    LNames.Free;
  end;
end;

// Tarih değişikliği Yenile'yi bekler; diğer süzgeçler ekrandaki satırlara uygulanır.
procedure TfrmTransferPlanning.FieldChanged(Sender: TObject);
begin
  if (Sender = FEntry) or (FFilters.LastField = C_FIELD_DATE) then
  begin
    UpdateButtons;
    Exit;
  end;
  if FFilters.LastField = C_FIELD_AIRPORT then
  begin
    FEntry.SetChoices(C_FIELD_ROUTE, FChoices.Choices('Route', C_ALL_TEXT, FFilters.ChoiceID(C_FIELD_AIRPORT)));
    FEntry.SetChoiceID(C_FIELD_ROUTE, C_NO_ID);
  end;
  ShowView(FGrids[ppRows].CurrentID);
end;

procedure TfrmTransferPlanning.chkUnplannedClick(Sender: TObject);
begin
  if FGrids[ppGuests] <> nil then
    ShowView(C_NO_ID);
end;

procedure TfrmTransferPlanning.btnRefreshClick(Sender: TObject);
begin
  if not Busy then
    LoadDay(FGrids[ppRows].CurrentID);
end;

{ ---------- Gösterim ---------- }

function TfrmTransferPlanning.CellText(AItem: TJSONObject; const AColumn: TTicketColumn): string;
begin
  Result := TJsonHelper.Str(AItem, AColumn.Field);
  if AColumn.Field = C_FIELD_STATE then
  begin
    Result := '';
    if TJsonHelper.Int(AItem, C_FIELD_FINISHED) = 1 then
      Result := TLocalizer.Text('TransferPlans.Finished', 'Finished')
    else if TJsonHelper.Int(AItem, C_FIELD_APPROVED) = 1 then
      Result := TLocalizer.Caption(C_CAP_APPROVED, 'Approved');
  end
  // Araç tipi seçilmemişse boş koltuk bilinmez.
  else if (AColumn.Field = C_FIELD_SEATS) and (TJsonHelper.Int(AItem, 'Seats') = 0) then
    Result := '';
end;

procedure TfrmTransferPlanning.ShowItems(APane: TPlanningPane; const AItems: TArray<TJSONObject>;
  const AIDField: string; ASelectID: Integer);
var
  LCells: TArray<string>;
  LColumn: TTicketColumn;
  LItem: TJSONObject;
  LRows: TArray<TRecordRow>;
begin
  LRows := nil;
  for LItem in AItems do
  begin
    LCells := nil;
    for LColumn in FColumns[APane] do
      LCells := LCells + [CellText(LItem, LColumn)];
    LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, AIDField), LCells)];
  end;
  FGrids[APane].SetRows(LRows, ASelectID);
end;

function LinesOf(const ALines: TArray<TJSONObject>; ADirection: Integer): TArray<TJSONObject>;
var
  LLine: TJSONObject;
begin
  Result := nil;
  for LLine in ALines do
  begin
    if TJsonHelper.Int(LLine, C_FIELD_DIRECTION) = ADirection then
      Result := Result + [LLine];
  end;
end;

// Süzgeçten geçen satırlar; sekme ya da süzgeç değişince seçim baştan başlar.
procedure TfrmTransferPlanning.ShowView(ASelectID: Integer);
var
  LAirport: Integer;
  LLine: TJSONObject;
  LOperator: Integer;
  LRegion: string;
  LTasks: TArray<TJSONObject>;
begin
  FShown := nil;
  FSelected.Clear;
  LAirport  := C_NO_ID;
  LRegion   := '';
  LOperator := FFilters.ChoiceID(C_FIELD_OPERATOR);
  if FType <> C_TYPE_SUB then
    LAirport := FFilters.ChoiceID(C_FIELD_AIRPORT);
  if FFilters.ChoiceID(C_FIELD_REGION) <> C_NO_ID then
    LRegion := FRegions[FFilters.ChoiceID(C_FIELD_REGION) - 1];
  for LLine in Items(pdLines) do
  begin
    if ((Tab in [ptPair, ptTasks]) or (TJsonHelper.Int(LLine, C_FIELD_DIRECTION) = Direction)) and
      ((LAirport = C_NO_ID) or (TJsonHelper.Int(LLine, C_FIELD_AIRPORT) = LAirport)) and
      ((LOperator = C_NO_ID) or (TJsonHelper.Int(LLine, C_FIELD_OPERATOR) = LOperator)) and
      ((LRegion = '') or (TJsonHelper.Str(LLine, C_FIELD_REGION) = LRegion)) and
      (not chkUnplanned.Checked or not IsPlanned(LLine)) then
      FShown := FShown + [LLine];
  end;
  case Tab of
    ptArrivals, ptDepartures: ShowMatrix;
    ptTasks:
    begin
      LTasks := Items(pdTasks);
      ShowItems(ppRows, LTasks, C_FIELD_TASK, ASelectID);
      if (FGrids[ppRows].CurrentID = C_NO_ID) and (Length(LTasks) > 0) then
        FGrids[ppRows].SelectID(TJsonHelper.Int(LTasks[0], C_FIELD_TASK));
    end;
    ptPair:
    begin
      ShowItems(ppLeft, LinesOf(FShown, C_DIRECTION_OUT), C_FIELD_LINE, C_NO_ID);
      ShowItems(ppRows, LinesOf(FShown, C_DIRECTION_IN), C_FIELD_LINE, C_NO_ID);
    end;
  else
    ShowItems(ppRows, FShown, C_FIELD_LINE, C_NO_ID);
  end;
  AfterSelection;
end;

// Başka transfer sınıfı ayrı satırdır; anahtar bölgeyle başlar ki tablo bölgeye ve otele göre sıralansın.
function HotelKey(ALine: TJSONObject): string;
begin
  Result := string.Join('|', [TJsonHelper.Str(ALine, C_FIELD_REGION), TJsonHelper.Str(ALine, 'SubRegionName'),
    TJsonHelper.Str(ALine, 'HotelName'), TJsonHelper.Str(ALine, C_FIELD_HOTEL), TJsonHelper.Str(ALine, C_FIELD_CLASS)]);
end;

// Satır otel ve transfer sınıfı, kolon uçaktır; sıra sunucunundur (uçak saati, sonra bölge ve otel).
procedure TfrmTransferPlanning.BuildMatrix;
var
  LFlight: string;
  LFlights: TStringList;
  LHotel: string;
  LHotels: TStringList;
  LLine: TJSONObject;
  LRow: Integer;
begin
  FCells   := nil;
  LFlights := TStringList.Create;
  LHotels  := TStringList.Create(dupIgnore, True, False);
  try
    LFlights.CaseSensitive := True;
    LHotels.CaseSensitive  := True;
    for LLine in FShown do
    begin
      LFlight := TJsonHelper.Str(LLine, C_FIELD_FLIGHT);
      if LFlights.IndexOf(LFlight) < 0 then
        LFlights.Add(LFlight);
      LHotels.Add(HotelKey(LLine));
    end;
    SetLength(FCells, LHotels.Count, LFlights.Count);
    for LLine in FShown do
    begin
      LHotel := HotelKey(LLine);
      LRow   := LHotels.IndexOf(LHotel);
      LFlight := TJsonHelper.Str(LLine, C_FIELD_FLIGHT);
      FCells[LRow][LFlights.IndexOf(LFlight)] := FCells[LRow][LFlights.IndexOf(LFlight)] + [LLine];
    end;
  finally
    LHotels.Free;
    LFlights.Free;
  end;
end;

// ACol 0 otelin, ARow 0 uçağın bütün satırlarıdır.
function TfrmTransferPlanning.CellLines(ARow: Integer; ACol: Integer): TArray<TJSONObject>;
var
  LCol: Integer;
  LRow: Integer;
begin
  Result := nil;
  for LRow := 0 to High(FCells) do
  begin
    for LCol := 0 to High(FCells[LRow]) do
    begin
      if ((ARow = 0) or (ARow = LRow + 1)) and ((ACol = 0) or (ACol = LCol + 1)) then
        Result := Result + FCells[LRow][LCol];
    end;
  end;
end;

function PaxOf(const ALines: TArray<TJSONObject>): Integer;
var
  LLine: TJSONObject;
begin
  Result := 0;
  for LLine in ALines do
    Inc(Result, TJsonHelper.Int(LLine, C_FIELD_PAX));
end;

function OpenText(const ALines: TArray<TJSONObject>): string;
var
  LInfants: Integer;
  LLine: TJSONObject;
  LPax: Integer;
begin
  LInfants := 0;
  LPax     := 0;
  for LLine in ALines do
  begin
    if not IsPlanned(LLine) then
    begin
      Inc(LInfants, TJsonHelper.Int(LLine, C_FIELD_INFANT));
      Inc(LPax, TJsonHelper.Int(LLine, C_FIELD_PAX));
    end;
  end;
  Result := UnplannedText(LPax, LInfants);
end;

// Hücre: "12 A001, A002 + 3" (yolcu, kodlar, plansız kalan).
function MatrixText(const ALines: TArray<TJSONObject>): string;
var
  LCode: string;
  LCodes: TStringList;
  LLine: TJSONObject;
  LOpen: string;
begin
  Result := '';
  if Length(ALines) = 0 then
    Exit;
  LCodes := TStringList.Create(dupIgnore, True, False);
  try
    for LLine in ALines do
    begin
      LCode := TJsonHelper.Str(LLine, C_FIELD_CODE);
      if LCode <> '' then
        LCodes.Add(LCode);
    end;
    Result := Trim(Format('%d  %s', [PaxOf(ALines), string.Join(', ', LCodes.ToStringArray)]));
    LOpen  := OpenText(ALines);
    if (LCodes.Count > 0) and (LOpen <> '') then
      Result := Result + ' + ' + LOpen;
  finally
    LCodes.Free;
  end;
end;

procedure TfrmTransferPlanning.ShowMatrix;
var
  LCells: TArray<string>;
  LCol: Integer;
  LLines: TArray<TJSONObject>;
  LRow: Integer;
  LRows: TArray<TRecordRow>;
  LTitles: TArray<string>;
  LWidths: TArray<Integer>;
begin
  BuildMatrix;
  LTitles := [TLocalizer.Caption(C_CAP_HOTEL, 'Hotel')];
  LWidths := [C_WIDTH_HOTEL];
  if Length(FCells) > 0 then
  begin
    for LCol := 1 to Length(FCells[0]) do
    begin
      LLines  := CellLines(0, LCol);
      LTitles := LTitles + [string.Join(sLineBreak, [TJsonHelper.Str(LLines[0], 'FlightTime'),
        TJsonHelper.Str(LLines[0], 'FlightCode') + ' ' + TJsonHelper.Str(LLines[0], 'Port'),
        IntToStr(PaxOf(LLines))])];
      LWidths := LWidths + [C_WIDTH_CELL];
    end;
  end
  else
  begin
    // Sabit kolonun yanında en az bir kolon bulunmalıdır.
    LTitles := LTitles + [''];
    LWidths := LWidths + [C_WIDTH_CELL];
  end;
  FGrids[ppRows].SetColumns(LTitles, LWidths, []);
  grdRows.FixedCols := 1;
  LRows := nil;
  for LRow := 1 to Length(FCells) do
  begin
    LLines := CellLines(LRow, 0);
    LCells := [Format('%s | %s | %d', [TJsonHelper.Str(LLines[0], 'HotelName'), TJsonHelper.Str(LLines[0], 'ClassName'),
      PaxOf(LLines)])];
    for LCol := 0 to High(FCells[LRow - 1]) do
      LCells := LCells + [MatrixText(FCells[LRow - 1][LCol])];
    LRows := LRows + [TRecordRow.Create(LRow, LCells)];
  end;
  FGrids[ppRows].SetRows(LRows, C_NO_ID);
end;

procedure TfrmTransferPlanning.ShowTotals;
var
  LOpen: string;
  LText: string;
begin
  if Tab = ptTasks then
  begin
    lblTotals.Caption := Format('%s: %d', [TLocalizer.Caption(C_CAP_TASKS, 'Tasks'), Length(Items(pdTasks))]);
    Exit;
  end;
  LText := Format('%s: %d', [TLocalizer.Caption(C_CAP_PAX, 'Total Pax'), PaxOf(FShown)]);
  LOpen := OpenText(FShown);
  // Plansız sayısı yalnızca varsa görünür.
  if LOpen <> '' then
    LText := LText + Format(' | %s: %s', [TLocalizer.Text('TransferPlans.Unplanned', 'Unplanned'), LOpen]);
  if FSelected.Count > 0 then
    LText := LText + Format(' | %s: %d', [TLocalizer.Text('TransferPlanning.Selected', 'Selected'),
      PaxOf(ChosenLines)]);
  lblTotals.Caption := LText;
end;

procedure TfrmTransferPlanning.tbcViewsChange(Sender: TObject);
begin
  pnlLeft.Visible  := Tab = ptPair;
  lblRight.Visible := Tab = ptPair;
  FEntry.Visible   := Tab <> ptTasks;
  // Başlığa tıklamak tabloda uçağı seçer; kolon genişletme onunla karışmasın.
  if IsMatrix then
    grdRows.Options := grdRows.Options - [goColSizing]
  else
    grdRows.Options := grdRows.Options + [goColSizing];
  FGrids[ppRows].SetRows(nil, C_NO_ID);
  SetupColumns;
  ShowView(C_NO_ID);
  FormResize(Self);
end;

{ ---------- Renkler ---------- }

procedure TfrmTransferPlanning.RowsColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
var
  LIsSelected: Boolean;
  LLine: TJSONObject;
  LLines: TArray<TJSONObject>;
  LTask: TJSONObject;
begin
  if Tab = ptTasks then
  begin
    // Koltuğu yetmeyen görev kırmızı, onaylı ya da bitmiş görev soluk yazılır.
    for LTask in Items(pdTasks) do
    begin
      if TJsonHelper.Int(LTask, C_FIELD_TASK) = AID then
      begin
        if TJsonHelper.Int(LTask, C_FIELD_SEATS) < 0 then
          AText := clRed
        else if IsClosed(LTask) then
          AText := C_NAV_COLOR_SUBTLE;
      end;
    end;
  end
  else if not IsMatrix then
    LeftColor(AID, ACol, ABack, AText)
  else
  begin
    ABack := C_NAV_COLOR_CARD;
    if (ACol = 0) or (AID > Length(FCells)) or (ACol > Length(FCells[AID - 1])) then
      Exit;
    LLines      := FCells[AID - 1][ACol - 1];
    LIsSelected := Length(LLines) > 0;
    for LLine in LLines do
    begin
      LIsSelected := LIsSelected and FSelected.ContainsKey(TJsonHelper.Int(LLine, C_FIELD_LINE));
      if IsClosed(LLine) then
        AText := C_NAV_COLOR_SUBTLE;
    end;
    if LIsSelected then
      ABack := C_NAV_COLOR_SELECTED;
  end;
end;

// Çok seçimli tabloda renk odaktaki satırı değil seçili satırları gösterir.
procedure TfrmTransferPlanning.LeftColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
begin
  ABack := C_NAV_COLOR_CARD;
  if FSelected.ContainsKey(AID) then
    ABack := C_NAV_COLOR_SELECTED;
end;

procedure TfrmTransferPlanning.GuestsColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
begin
  ABack := C_NAV_COLOR_CARD;
  if FPicked.ContainsKey(AID) then
    ABack := C_NAV_COLOR_SELECTED;
end;

{ ---------- Seçim ---------- }

procedure ToggleKeys(AKeys: TPlanningKeys; const ALines: TArray<TJSONObject>);
var
  LHasAll: Boolean;
  LLine: TJSONObject;
begin
  LHasAll := True;
  for LLine in ALines do
    LHasAll := LHasAll and AKeys.ContainsKey(TJsonHelper.Int(LLine, C_FIELD_LINE));
  for LLine in ALines do
  begin
    if LHasAll then
      AKeys.Remove(TJsonHelper.Int(LLine, C_FIELD_LINE))
    else
      AKeys.AddOrSetValue(TJsonHelper.Int(LLine, C_FIELD_LINE), True);
  end;
end;

procedure TfrmTransferPlanning.ToggleLines(const ALines: TArray<TJSONObject>);
begin
  if Length(ALines) = 0 then
    Exit;
  ToggleKeys(FSelected, ALines);
  AfterSelection;
end;

procedure TfrmTransferPlanning.AfterSelection;
begin
  grdRows.Invalidate;
  grdLeft.Invalidate;
  ShowTotals;
  LoadGuests;
  UpdateButtons;
end;

function LineByID(const ALines: TArray<TJSONObject>; const AIDField: string; AID: Integer): TArray<TJSONObject>;
var
  LLine: TJSONObject;
begin
  Result := nil;
  for LLine in ALines do
  begin
    if TJsonHelper.Int(LLine, AIDField) = AID then
      Result := [LLine];
  end;
end;

// ARow 0 başlıktır: tabloda uçağı seçer, listelerde sonuç doğurmaz.
procedure TfrmTransferPlanning.ToggleAt(AGrid: TDrawGrid; ACol: Integer; ARow: Integer);
var
  LLines: TArray<TJSONObject>;
  LSide: Integer;
begin
  if (ACol < 0) or (ARow < 0) or ((AGrid = grdRows) and (Tab = ptTasks)) then
    Exit;
  if AGrid = grdGuests then
  begin
    LLines := Items(pdGuests);
    if (ARow = 0) or (ARow > Length(LLines)) then
      Exit;
    ToggleKeys(FPicked, [LLines[ARow - 1]]);
    grdGuests.Invalidate;
    UpdateButtons;
  end
  else if IsMatrix then
  begin
    if (ARow > 0) or (ACol > 0) then
      ToggleLines(CellLines(ARow, ACol));
  end
  else
  begin
    LSide := Direction;
    if Tab = ptPair then
    begin
      LSide := C_DIRECTION_IN;
      if AGrid = grdLeft then
        LSide := C_DIRECTION_OUT;
    end;
    LLines := LinesOf(FShown, LSide);
    if (ARow = 0) or (ARow > Length(LLines)) then
      Exit;
    // Gelen ve dönen yolcu aynı araca yazılmaz: öbür tarafta seçim yeniden başlar.
    if (Tab = ptPair) and (LSide <> FSide) then
    begin
      FSelected.Clear;
      FSide := LSide;
    end;
    ToggleLines([LLines[ARow - 1]]);
  end;
end;

procedure TfrmTransferPlanning.GridMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  LCol: Integer;
  LRow: Integer;
begin
  if Button <> TMouseButton.mbLeft then
    Exit;
  TDrawGrid(Sender).MouseToCell(X, Y, LCol, LRow);
  ToggleAt(TDrawGrid(Sender), LCol, LRow);
end;

procedure TfrmTransferPlanning.GridKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key <> VK_SPACE then
    Exit;
  Key := 0;
  ToggleAt(TDrawGrid(Sender), TDrawGrid(Sender).Col, TDrawGrid(Sender).Row);
end;

procedure TfrmTransferPlanning.btnAllClick(Sender: TObject);
begin
  ToggleLines(LinesOf(FShown, Direction));
end;

function TfrmTransferPlanning.ChosenLines: TArray<TJSONObject>;
var
  LLine: TJSONObject;
begin
  Result := nil;
  for LLine in FShown do
  begin
    if FSelected.ContainsKey(TJsonHelper.Int(LLine, C_FIELD_LINE)) then
      Result := Result + [LLine];
  end;
end;

// Kaydın uygulanacağı satırlar: alttan tek tek yolcu seçildiyse onlar, yoksa seçili plan satırları.
function TfrmTransferPlanning.TargetLines: TArray<TJSONObject>;
var
  LGuest: TJSONObject;
begin
  Result := nil;
  if FPicked.Count > 0 then
  begin
    for LGuest in Items(pdGuests) do
    begin
      if FPicked.ContainsKey(TJsonHelper.Int(LGuest, C_FIELD_LINE)) then
        Result := Result + [LGuest];
    end;
  end
  else if Tab <> ptTasks then
    Result := ChosenLines;
end;

function TfrmTransferPlanning.CurrentTask: TJSONObject;
var
  LTasks: TArray<TJSONObject>;
begin
  Result := nil;
  if (Tab <> ptTasks) or (FGrids[ppRows] = nil) then
    Exit;
  LTasks := LineByID(Items(pdTasks), C_FIELD_TASK, FGrids[ppRows].CurrentID);
  if Length(LTasks) > 0 then
    Result := LTasks[0];
end;

procedure TfrmTransferPlanning.TaskSelect(Sender: TObject);
begin
  if Tab = ptTasks then
    AfterSelection;
end;

{ ---------- Yolcular ---------- }

// Bütün satırlarda aynıysa alanın değeri, yoksa boş.
function SharedText(const ALines: TArray<TJSONObject>; const AField: string): string;
var
  LLine: TJSONObject;
begin
  Result := TJsonHelper.Str(ALines[0], AField);
  for LLine in ALines do
  begin
    if TJsonHelper.Str(LLine, AField) <> Result then
      Result := '';
  end;
end;

// Seçim tek uçak ya da tek otelse yalnızca onun yolcuları okunur; fazlası yanıtta ayıklanır.
procedure TfrmTransferPlanning.LoadGuests;
var
  LBody: TJSONObject;
  LClient: THVApiClient;
  LFilterJson: string;
  LGen: Integer;
  LLines: TArray<TJSONObject>;
  LSelf: TfrmTransferPlanning;
  LTask: TJSONObject;
begin
  Inc(FGuestGen);
  FPicked.Clear;
  FGrids[ppGuests].SetRows(nil, C_NO_ID);
  FreeAndNil(FData[pdGuests]);
  lblGuests.Caption := TLocalizer.Caption(C_CAP_PASSENGERS, 'Passengers');
  LTask  := CurrentTask;
  LLines := nil;
  if Tab <> ptTasks then
    LLines := ChosenLines;
  if (LTask = nil) and (Length(LLines) = 0) then
    Exit;
  LBody := TJSONObject.Create;
  try
    LBody.AddPair('Language', TLocalizer.Language);
    LBody.AddPair(C_FIELD_TYPE, TJSONNumber.Create(FType));
    LBody.AddPair('View', TJSONNumber.Create(C_VIEW_GUESTS));
    LBody.AddPair(C_FIELD_DATE, FDay);
    if LTask <> nil then
      LBody.AddPair(C_FIELD_TASK, TJSONNumber.Create(TJsonHelper.Int(LTask, C_FIELD_TASK)))
    else
    begin
      LBody.AddPair(C_FIELD_DIRECTION, TJSONNumber.Create(Direction));
      LBody.AddPair(C_FIELD_FLIGHT, SharedText(LLines, C_FIELD_FLIGHT));
      LBody.AddPair(C_FIELD_HOTEL, TJSONNumber.Create(StrToIntDef(SharedText(LLines, C_FIELD_HOTEL), C_NO_ID)));
    end;
    LFilterJson := LBody.ToJSON;
  finally
    LBody.Free;
  end;
  LClient := TAppContext.Client;
  LGen    := FGuestGen;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_PLANS, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.GuestsLoaded(LGen, AJson, AError);
    end);
end;

procedure TfrmTransferPlanning.GuestsLoaded(AGen: Integer; const AJson: string; const AError: string);
var
  LArray: TJSONValue;
  LIndex: Integer;
  LKey: string;
  LKeys: TDictionary<string, Boolean>;
  LLine: TJSONObject;
  LRoot: TJSONValue;
begin
  // Bu arada seçim değiştiyse yanıt atılır.
  if AGen <> FGuestGen then
    Exit;
  if AError <> '' then
  begin
    ShowInfo(AError);
    Exit;
  end;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  if not (LRoot is TJSONObject) then
  begin
    LRoot.Free;
    Exit;
  end;
  FData[pdGuests] := TJSONObject(LRoot);
  LArray := TJsonHelper.Find(FData[pdGuests], 'items');
  if (Tab <> ptTasks) and (LArray is TJSONArray) then
  begin
    LKeys := TDictionary<string, Boolean>.Create;
    try
      for LLine in ChosenLines do
      begin
        for LKey in TJsonHelper.Str(LLine, C_FIELD_KEYS).Split([',']) do
          LKeys.AddOrSetValue(LKey, True);
      end;
      for LIndex := TJSONArray(LArray).Count - 1 downto 0 do
      begin
        if not LKeys.ContainsKey(TJsonHelper.Str(TJSONObject(TJSONArray(LArray).Items[LIndex]), C_FIELD_KEYS)) then
          TJSONArray(LArray).Remove(LIndex).Free;
      end;
    finally
      LKeys.Free;
    end;
  end;
  ShowItems(ppGuests, Items(pdGuests), C_FIELD_LINE, C_NO_ID);
  lblGuests.Caption := Format('%s: %d', [TLocalizer.Caption(C_CAP_PASSENGERS, 'Passengers'),
    Length(Items(pdGuests))]);
  UpdateButtons;
end;

{ ---------- Kayıt ---------- }

procedure TfrmTransferPlanning.SaveRecord(const AEntity: string; AID: Integer; const ADataJson: string);
var
  LClient: THVApiClient;
  LDataJson: string;
  LEntity: string;
  LID: Integer;
  LSelf: TfrmTransferPlanning;
begin
  LClient   := TAppContext.Client;
  LDataJson := ADataJson;
  LEntity   := AEntity;
  LID       := AID;
  LSelf     := Self;
  RunRequest(
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(LEntity, LID, LDataJson));
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.ShowInfo(AError)
      else
        LSelf.LoadDay(LSelf.FGrids[ppRows].CurrentID);
    end);
end;

// Kod yazılmamışsa: planlı yolculara yalnızca saat verilir; plansız varsa ya da saat de boşsa sıradaki kod istenir.
procedure TfrmTransferPlanning.SavePlan(AIsClear: Boolean);
var
  LBody: TJSONObject;
  LCode: string;
  LIsPlanned: Boolean;
  LKeys: TArray<string>;
  LLine: TJSONObject;
  LMessage: string;
  LTime: string;
begin
  if not FEntry.TryValidate(LMessage) then
  begin
    ShowInfo(LMessage);
    Exit;
  end;
  LKeys      := nil;
  LIsPlanned := True;
  for LLine in TargetLines do
  begin
    LKeys      := LKeys + [TJsonHelper.Str(LLine, C_FIELD_KEYS)];
    LIsPlanned := LIsPlanned and IsPlanned(LLine);
  end;
  if Length(LKeys) = 0 then
    Exit;
  LCode := FEntry.Value(C_FIELD_CODE);
  LTime := FEntry.Value(C_FIELD_TIME);
  LBody := TJSONObject.Create;
  try
    LBody.AddPair(C_FIELD_TYPE, TJSONNumber.Create(FType));
    LBody.AddPair(C_FIELD_KEYS, string.Join(',', LKeys));
    if AIsClear then
      LBody.AddPair(C_FIELD_CODE, '')
    else
    begin
      if (LCode <> '') or (LTime = '') or not LIsPlanned then
      begin
        if LCode = '' then
          LCode := C_AUTO_CODE;
        LBody.AddPair(C_FIELD_CODE, LCode);
        if FType <> C_TYPE_SUB then
          LBody.AddPair(C_FIELD_ROUTE, TJSONNumber.Create(FEntry.ChoiceID(C_FIELD_ROUTE)));
      end;
      if LTime <> '' then
        LBody.AddPair(C_FIELD_TIME, LTime);
      if FPicked.Count > 0 then
        LBody.AddPair('SkipLimits', TJSONNumber.Create(1));
    end;
    SaveRecord(C_ENTITY_PLANS, StrToIntDef(FDay.Replace('-', ''), C_NO_ID), LBody.ToJSON);
  finally
    LBody.Free;
  end;
end;

procedure TfrmTransferPlanning.btnPlanClick(Sender: TObject);
begin
  if btnPlan.Enabled then
    SavePlan(False);
end;

procedure TfrmTransferPlanning.btnClearClick(Sender: TObject);
begin
  if btnClear.Enabled then
    SavePlan(True);
end;

// Araç seçilince tipini, taşıyıcısını, plakasını ve sürücüsünü sunucu doldurur.
function TfrmTransferPlanning.TaskSetup(AItem: TJSONObject): TContractRowSetup;
begin
  Result            := Default(TContractRowSetup);
  Result.Entity     := C_ENTITY_TASKS;
  Result.EntryOpen  := True;
  Result.ClearTimes := True;
  Result.Title      := Format('%s %s | %s', [TJsonHelper.Str(AItem, 'TaskNo'), TJsonHelper.Str(AItem, C_FIELD_CODE),
    TJsonHelper.Str(AItem, 'DirectionName')]);
  Result.ID         := TJsonHelper.Int(AItem, C_FIELD_TASK);
  Result.Values     := AItem.ToJSON;
  Result.Extra      := Format('{"%s":%d}', [C_FIELD_TYPE, FType]);
  Result.Fields     := [
    TContractRowField.Create('StartTime', TLocalizer.Caption(C_CAP_START, 'Start Time'), fkTime, C_WIDTH_MEDIUM),
    TContractRowField.Create('EndTime', TLocalizer.Caption(C_CAP_END, 'End Time'), fkTime, C_WIDTH_MEDIUM),
    TContractRowField.CreateChoice('VehicleID', TLocalizer.Caption(C_CAP_VEHICLE, 'Vehicle'), C_WIDTH_FIELD,
      FChoices.Choices('Vehicle', C_ALL_TEXT)),
    TContractRowField.CreateChoice('VehicleTypeID', TLocalizer.Caption(C_CAP_VEHICLE_TYPE, 'Vehicle Type'),
      C_WIDTH_NAME, FChoices.Choices('VehicleType', C_ALL_TEXT)),
    TContractRowField.CreateChoice('CarrierID', TLocalizer.Caption(C_CAP_CARRIER, 'Transfer Company'), C_WIDTH_FIELD,
      FChoices.Choices('Carrier', C_ALL_TEXT)),
    TContractRowField.Create('Plate', TLocalizer.Caption(C_CAP_PLATE, 'Plate'), fkText, C_WIDTH_MEDIUM, C_MAX_PLATE),
    TContractRowField.CreateChoice('DriverID', TLocalizer.Caption(C_CAP_DRIVER, 'Driver'), C_WIDTH_FIELD,
      FChoices.Choices('Driver', C_ALL_TEXT)),
    TContractRowField.CreateChoice('GuideID', TLocalizer.Caption(C_CAP_GUIDE, 'Tour Guide'), C_WIDTH_FIELD,
      FChoices.Choices('Guide', C_ALL_TEXT)),
    TContractRowField.CreateChoice('TransferistID', TLocalizer.Caption(C_CAP_TRANSFERIST, 'Transferist'),
      C_WIDTH_FIELD, FChoices.Choices('Transferist', C_ALL_TEXT)),
    TContractRowField.Create('MeetingPoint', TLocalizer.Caption(C_CAP_MEETING, 'Meeting Point'), fkText,
      C_WIDTH_FIELD, C_MAX_POINT),
    TContractRowField.Create('ReturnPoint', TLocalizer.Caption(C_CAP_RETURN, 'Return Point'), fkText, C_WIDTH_FIELD,
      C_MAX_POINT),
    TContractRowField.Create('TransferNotes', TLocalizer.Caption(C_CAP_TRANSFER_NOTES, 'Transfer Notes'), fkText,
      C_WIDTH_NOTE, C_MAX_TRANSFER_NOTE),
    TContractRowField.Create('InternalNotes', TLocalizer.Caption(C_CAP_INTERNAL_NOTES, 'Internal Notes'), fkText,
      C_WIDTH_NOTE, C_MAX_INTERNAL_NOTE)];
end;

procedure TfrmTransferPlanning.btnEditClick(Sender: TObject);
var
  LTask: TJSONObject;
begin
  LTask := CurrentTask;
  if btnEdit.Enabled and (LTask <> nil) and (TfrmContractRow.Execute(TaskSetup(LTask)) <> C_NO_ID) then
    LoadDay(FGrids[ppRows].CurrentID);
end;

// Onayla / Onayı Kaldır ve Bitti / Yeniden Aç: yalnızca o işaret ve okunan sürüm gider.
procedure TfrmTransferPlanning.btnFlagClick(Sender: TObject);
var
  LField: string;
  LTask: TJSONObject;
begin
  LTask := CurrentTask;
  if not btnApprove.Enabled or (LTask = nil) then
    Exit;
  LField := C_FIELD_APPROVED;
  if Sender = btnFinish then
    LField := C_FIELD_FINISHED;
  SaveRecord(C_ENTITY_TASKS, TJsonHelper.Int(LTask, C_FIELD_TASK), Format('{"%s":%d,"%s":%d,"%s":%s}', [
    C_FIELD_TYPE, FType, LField, 1 - TJsonHelper.Int(LTask, LField), C_FIELD_VERSION,
    TJsonHelper.Str(LTask, C_FIELD_VERSION)]));
end;

procedure TfrmTransferPlanning.btnDeleteClick(Sender: TObject);
var
  LClient: THVApiClient;
  LID: Integer;
  LSelf: TfrmTransferPlanning;
begin
  LID := FGrids[ppRows].CurrentID;
  if not btnDelete.Enabled or not TfrmMessage.Confirm(C_MESSAGE_CONFIRM_DELETE, C_CONFIRM_NO,
    TLocalizer.Message(C_MESSAGE_CONFIRM_DELETE, 'Delete this record?')) then
    Exit;
  LClient := TAppContext.Client;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      LClient.EntityDelete(C_ENTITY_TASKS, LID);
      Result := '';
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.ShowInfo(AError)
      else
        LSelf.LoadDay(C_NO_ID);
    end);
end;

// Otel x uçak tablosunda da satırlar liste olarak yazılır: dosyada süzülüp toplanabilir.
procedure TfrmTransferPlanning.btnExcelClick(Sender: TObject);
var
  LCells: TArray<string>;
  LColumn: TTicketColumn;
  LColumns: TArray<TTicketColumn>;
  LFileName: string;
  LItem: TJSONObject;
  LItems: TArray<TJSONObject>;
  LNumbers: TArray<Integer>;
  LRows: TArray<TArray<string>>;
  LTitles: TArray<string>;
begin
  LFileName := TListExport.AskFileName(lblTitle.Caption + ' ' + tbcViews.Tabs[tbcViews.TabIndex]);
  if LFileName = '' then
    Exit;
  LColumns := FColumns[ppLeft];
  LItems   := FShown;
  if Tab = ptTasks then
  begin
    LColumns := FColumns[ppRows];
    LItems   := Items(pdTasks);
  end;
  LNumbers := nil;
  LRows    := nil;
  LTitles  := nil;
  for LColumn in LColumns do
  begin
    if LColumn.IsNumber then
      LNumbers := LNumbers + [Length(LTitles)];
    LTitles := LTitles + [LColumn.Title];
  end;
  for LItem in LItems do
  begin
    LCells := nil;
    for LColumn in LColumns do
      LCells := LCells + [CellText(LItem, LColumn)];
    LRows := LRows + [LCells];
  end;
  try
    TListExport.ToXlsx(LFileName, LTitles, LRows, LNumbers);
    ShowInfo(Format(TLocalizer.Text('EntityList.Exported', '%d record(s) exported'), [Length(LRows)]));
  except
    on E: Exception do
    begin
      TClientLog.Error('Transfer planning export failed: ' + E.Message);
      ShowInfo(E.Message);
    end;
  end;
end;

end.
