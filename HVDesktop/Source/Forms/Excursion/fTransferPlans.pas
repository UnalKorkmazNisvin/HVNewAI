unit fTransferPlans;

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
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
  /// Günün okunan verileri: turlar, oteller, araç görevleri, biletler; bir de tarih aralığının plansız biletleri.
  TPlanData = (pdTours, pdHotels, pdTasks, pdTickets, pdUnplanned);

  /// Ekranın tabloları: solda turlar, ortada sekmenin satırları, altta seçili satırın biletleri.
  TPlanPane = (npTours, npRows, npTickets);

  TPlanView = (tvHotels, tvTasks, tvUnplanned);

  /// Tur transfer planı (Sql\154; 10319 Transferler). Oteller sekmesinde otele (ya da altta tek bilete) toplama ve
  /// dağıtma kodu verilir; araç görevlerini sunucu açar, saatini ve aracını yolcudan bulur. Görevler sekmesinde
  /// görevin aracı, rehberi ve notları düzenlenir. Günün verisi bir kez okunur; tur ve sekme değişince yeniden
  /// okunmaz. 'TicketEntryOpen' kapalıyken ekran salt okunurdur. Tag = FormID.
  TfrmTransferPlans = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    btnRefresh: TButton;
    pnlTours: TPanel;
    pnlToursTools: TPanel;
    lblTours: TLabel;
    btnLock: TButton;
    grdTours: TDrawGrid;
    pnlRows: TPanel;
    pnlTools: TPanel;
    lblTotals: TLabel;
    btnPlan: TButton;
    btnClear: TButton;
    btnNew: TButton;
    btnEdit: TButton;
    btnApprove: TButton;
    btnFinish: TButton;
    btnDelete: TButton;
    btnExcel: TButton;
    tbcViews: TTabControl;
    grdRows: TDrawGrid;
    pnlTickets: TPanel;
    pnlTicketsTools: TPanel;
    lblTickets: TLabel;
    btnPlanTicket: TButton;
    btnClearTicket: TButton;
    grdTickets: TDrawGrid;
    procedure FormResize(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnLockClick(Sender: TObject);
    procedure btnPlanClick(Sender: TObject);
    procedure btnClearClick(Sender: TObject);
    procedure btnTaskClick(Sender: TObject);
    procedure btnFlagClick(Sender: TObject);
    procedure btnDeleteClick(Sender: TObject);
    procedure btnExcelClick(Sender: TObject);
    procedure tbcViewsChange(Sender: TObject);
  strict private
    FChoices: TTicketChoices;
    FColumns: array[TPlanPane] of TArray<TTicketColumn>;
    FData: array[TPlanData] of TJSONObject;
    FDay: string;
    FFilters: TFieldPanel;
    FGen: Integer;
    FGrids: array[TPlanPane] of TRecordGrid;
    FLoading: Integer;
    FPending: Integer;
    FRange: TFieldPanel;
    FTourID: Integer;
    procedure AddFilters;
    function CanWrite(AAction: Integer): Boolean;
    procedure CellColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
    function CellText(AItem: TJSONObject; const AColumn: TTicketColumn): string;
    procedure ChoicesLoaded(const AJson: string; const AError: string);
    function CurrentItem(APane: TPlanPane): TJSONObject;
    procedure DataLoaded(AData: TPlanData; AGen: Integer; const AJson: string; const AError: string;
      ASelectID: Integer);
    procedure FilterChanged(Sender: TObject);
    procedure GridSelect(Sender: TObject);
    function Items(APane: TPlanPane): TArray<TJSONObject>;
    procedure LoadChoices;
    procedure LoadData(AData: TPlanData; const AEntity: string; const AFilterJson: string; ASelectID: Integer);
    procedure LoadDay(ASelectID: Integer);
    function PlanSetup(AItem: TJSONObject; const AName: string): TContractRowSetup;
    procedure RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
    procedure SaveRecord(const AEntity: string; AID: Integer; const ADataJson: string);
    procedure SetColumns(APane: TPlanPane; const AColumns: TArray<TTicketColumn>);
    procedure SetPending(ADelta: Integer);
    procedure Setup(AFormID: Integer; const ATitle: string);
    procedure SetupColumns;
    procedure ShowInfo(const AText: string);
    procedure ShowRows(APane: TPlanPane; ASelectID: Integer);
    procedure ShowTotals;
    procedure ShowTours;
    procedure ShowView(ASelectID: Integer);
    function TaskSetup(AItem: TJSONObject): TContractRowSetup;
    procedure UpdateButtons;
    function View: TPlanView;
  public
    class function Supports(const AEntity: string): Boolean; static;
    /// Ekranı AParent içine gömülü açar. Dönen formun sahibi AParent'tır; çağıran, Busy True iken formu serbest
    /// bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; AFormID: Integer;
      const ATitle: string): TfrmTransferPlans; static;
    destructor Destroy; override;
    /// Sunucudan yanıt bekleniyor.
    function Busy: Boolean;
  end;

implementation

{$R *.dfm}

uses
  System.DateUtils,
  System.Math,
  Winapi.Windows,
  uApiClient,
  uAppContext,
  uAppTheme,
  uClientLog,
  uContractTexts,
  uFormRequest,
  uJsonHelper,
  uListExport,
  uLocalizer,
  uNavPane,
  uUserGrants,
  fMessage;

const
  C_ENTITY_TASKS    = 'transfertasks';
  C_ENTITY_PLANS    = 'ticketplans';
  C_ENTITY_LOCKS    = 'tourdaylocks';
  C_FIELD_SALE      = 'TicketSaleID';
  C_FIELD_SALES     = 'TicketSaleIDs';
  C_FIELD_TASK      = 'TransferTaskID';
  C_FIELD_TOUR      = 'ExcursionID';
  C_FIELD_TOUR_NAME = 'ExcursionName';
  C_FIELD_DATE      = 'TourDate';
  C_FIELD_DATE_TO   = 'DateTo';
  C_FIELD_PICKUP    = 'PickupCode';
  C_FIELD_DROP      = 'DropCode';
  C_FIELD_LOCK      = 'TourDayLockID';
  C_FIELD_LOCKED    = 'IsLocked';
  C_FIELD_APPROVED  = 'IsApproved';
  C_FIELD_FINISHED  = 'IsFinished';
  C_FIELD_UNPLANNED = 'Unplanned';
  C_FIELD_STATE     = 'State';
  C_FIELD_SEATS     = 'FreeSeats';
  C_FIELD_VERSION   = 'RowVersion';
  C_TYPE_DAILY      = 15804;   // günlük tur görevi
  C_CAP_TOUR        = 11092;   // Tour
  C_CAP_TOURS       = 10402;   // Tours
  C_CAP_TOTAL       = 12330;   // Total
  C_CAP_PAX         = 12694;   // Total Pax
  C_CAP_ADULT       = 12275;   // Adult
  C_CAP_CHILD       = 10675;   // Child
  C_CAP_INFANT      = 10676;   // Infant
  C_CAP_LOCK        = 10302;   // Lock Status
  C_CAP_LOCKED      = 18219;   // Locked
  C_CAP_HOTEL       = 10097;   // Hotel
  C_CAP_HOTELS      = 20504;   // Hotels
  C_CAP_TASKS       = 10896;   // Tasks
  C_CAP_REGION      = 10538;   // Region
  C_CAP_SUBREGION   = 10539;   // Sub Region
  C_CAP_TICKETS     = 20528;   // Tickets
  C_CAP_TICKET      = 15721;   // Ticket No
  C_CAP_CLIENT      = 10528;   // Client Name
  C_CAP_ROOM        = 12509;   // Room Nr
  C_CAP_OPERATOR    = 11047;   // Operator
  C_CAP_VOUCHER     = 10096;   // Voucher
  C_CAP_NOTES       = 10243;   // Notes
  C_CAP_SOLD        = 11081;   // Sales Date
  C_CAP_TOUR_DATE   = 15782;   // Tour Date
  C_CAP_DATE_TO     = 10748;   // Date To
  C_CAP_PICKUP_TIME = 10955;   // Pick up time
  C_CAP_PLAN_TIME   = 11927;   // Time
  C_CAP_PICKUP      = 12326;   // Collection
  C_CAP_DROP        = 12327;   // Distribution
  C_CAP_TASK_NO     = 16045;   // Task No
  C_CAP_PLAN_NO     = 12370;   // Plan No
  C_CAP_TYPE        = 12357;   // Type of Job
  C_CAP_MAIN        = 15889;   // Main Job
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
  C_ACTION_CREATE   = 0;
  C_ACTION_UPDATE   = 1;
  C_ACTION_DELETE   = 2;
  C_NO_ID           = 0;
  C_ALL_TOURS       = -1;      // turlar listesinin ilk satırı
  C_PERCENT         = 100;
  C_TICKETS_SHARE   = 38;      // alttaki tablonun yüksekliği (%)
  C_TOURS_SHARE     = 25;      // soldaki tablonun genişliği (%)
  C_UNPLANNED_DAYS  = 7;       // plansız biletlerin ilk açılıştaki aralığı
  C_MAX_CODE        = 6;
  C_MAX_PLATE       = 16;
  C_MAX_POINT       = 80;
  C_MAX_TRANSFER_NOTE = 540;
  C_MAX_INTERNAL_NOTE = 180;
  C_WIDTH_COUNT     = 48;
  C_WIDTH_SHORT     = 62;
  C_WIDTH_DATE      = 84;
  C_WIDTH_MEDIUM    = 100;
  C_WIDTH_NAME      = 160;
  C_WIDTH_FIELD     = 240;
  C_WIDTH_NOTE      = 494;

class function TfrmTransferPlans.Supports(const AEntity: string): Boolean;
begin
  Result := SameText(AEntity, C_ENTITY_TASKS);
end;

class function TfrmTransferPlans.CreateEmbedded(AParent: TWinControl; AFormID: Integer;
  const ATitle: string): TfrmTransferPlans;
begin
  Result := TfrmTransferPlans.Create(AParent);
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

destructor TfrmTransferPlans.Destroy;
var
  LData: TPlanData;
begin
  OnResize := nil;
  for LData := Low(TPlanData) to High(TPlanData) do
    FreeAndNil(FData[LData]);
  FChoices.Free;
  inherited;
end;

function TfrmTransferPlans.Busy: Boolean;
begin
  Result := FPending > 0;
end;

procedure TfrmTransferPlans.Setup(AFormID: Integer; const ATitle: string);
var
  LPane: TPlanPane;
begin
  // Tag = FormID: başlık ve yetki bu numaradan gelir.
  Tag      := AFormID;
  FTourID  := C_ALL_TOURS;
  FChoices := TTicketChoices.Create;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlToursTools, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlTools, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlTicketsTools, C_NAV_COLOR_CONTENT);
  lblTitle.Caption       := ATitle;
  lblInfo.Font.Color     := C_NAV_COLOR_SUBTLE;
  lblTours.Caption       := TLocalizer.Caption(C_CAP_TOURS, 'Tours');
  btnPlan.Caption        := TLocalizer.Text('TransferPlans.SetPlan', 'Set Plan');
  btnPlanTicket.Caption  := btnPlan.Caption;
  btnClear.Caption       := TLocalizer.Text('TransferPlans.ClearPlan', 'Clear Plan');
  btnClearTicket.Caption := btnClear.Caption;
  btnNew.Caption         := TLocalizer.Text('TransferPlans.NewTask', 'New Task');
  btnEdit.Caption        := TLocalizer.Text('TourPrices.Edit', 'Edit');
  tbcViews.Tabs.Add(TLocalizer.Caption(C_CAP_HOTELS, 'Hotels'));
  tbcViews.Tabs.Add(TLocalizer.Caption(C_CAP_TASKS, 'Tasks'));
  tbcViews.Tabs.Add(TLocalizer.Text('TransferPlans.Unplanned', 'Unplanned'));
  tbcViews.TabIndex := 0;
  FGrids[npTours]   := TRecordGrid.CreateFor(grdTours, [''], [0], []);
  FGrids[npRows]    := TRecordGrid.CreateFor(grdRows, [''], [0], []);
  FGrids[npTickets] := TRecordGrid.CreateFor(grdTickets, [''], [0], []);
  for LPane := Low(TPlanPane) to High(TPlanPane) do
    FGrids[LPane].OnSelect := GridSelect;
  FGrids[npRows].OnCellColor := CellColor;
  AddFilters;
  SetupColumns;
  FormResize(Self);
  UpdateButtons;
  LoadChoices;
end;

// Ekran bugünün turlarıyla açılır; plansız biletlerin aralığı bu günden başlar.
procedure TfrmTransferPlans.AddFilters;
begin
  FFilters := TFieldPanel.CreateIn(Self, Self, alTop, FilterChanged);
  FFilters.Top := pnlHeader.Height;
  FFilters.Add(C_FIELD_DATE, TLocalizer.Caption(C_CAP_TOUR_DATE, 'Tour Date'), fkDate, C_WIDTH_MEDIUM);
  FFilters.Arrange;
  FFilters.SetDate(C_FIELD_DATE, FormatDateTime('yyyy-mm-dd', Date));
  FRange := TFieldPanel.CreateIn(Self, pnlRows, alTop, FilterChanged);
  FRange.Top := tbcViews.Top + tbcViews.Height;
  FRange.Add(C_FIELD_DATE_TO, TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'), fkDate, C_WIDTH_MEDIUM);
  FRange.Arrange;
  FRange.SetDate(C_FIELD_DATE_TO, FormatDateTime('yyyy-mm-dd', IncDay(Date, C_UNPLANNED_DAYS)));
  FRange.Visible := False;
end;

procedure TfrmTransferPlans.SetupColumns;
var
  LCodes: TArray<TTicketColumn>;
  LPax: TArray<TTicketColumn>;
  LTickets: TArray<TTicketColumn>;
begin
  LPax := [
    TTicketColumn.Create('Adult', TLocalizer.Caption(C_CAP_ADULT, 'Adult'), C_WIDTH_COUNT, True),
    TTicketColumn.Create('Child', TLocalizer.Caption(C_CAP_CHILD, 'Child'), C_WIDTH_COUNT, True),
    TTicketColumn.Create('Infant', TLocalizer.Caption(C_CAP_INFANT, 'Infant'), C_WIDTH_COUNT, True),
    TTicketColumn.Create('TotalPax', TLocalizer.Caption(C_CAP_PAX, 'Total Pax'), C_WIDTH_SHORT, True)];
  LCodes := [
    TTicketColumn.Create('PickupTime', TLocalizer.Caption(C_CAP_PICKUP_TIME, 'Pick up time'), C_WIDTH_DATE),
    TTicketColumn.Create('PlanTime', TLocalizer.Caption(C_CAP_PLAN_TIME, 'Time'), C_WIDTH_SHORT),
    TTicketColumn.Create(C_FIELD_PICKUP, TLocalizer.Caption(C_CAP_PICKUP, 'Collection'), C_WIDTH_DATE),
    TTicketColumn.Create(C_FIELD_DROP, TLocalizer.Caption(C_CAP_DROP, 'Distribution'), C_WIDTH_DATE)];
  LTickets := [
    TTicketColumn.Create('TicketCode', TLocalizer.Caption(C_CAP_TICKET, 'Ticket No'), C_WIDTH_MEDIUM),
    TTicketColumn.Create('ClientName', TLocalizer.Caption(C_CAP_CLIENT, 'Client Name'), C_WIDTH_NAME),
    TTicketColumn.Create('HotelName', TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'), C_WIDTH_NAME),
    TTicketColumn.Create('RoomNumber', TLocalizer.Caption(C_CAP_ROOM, 'Room Nr'), C_WIDTH_SHORT)] + LPax + LCodes + [
    TTicketColumn.Create('OperatorCode', TLocalizer.Caption(C_CAP_OPERATOR, 'Operator'), C_WIDTH_DATE),
    TTicketColumn.Create('Voucher', TLocalizer.Caption(C_CAP_VOUCHER, 'Voucher'), C_WIDTH_MEDIUM),
    TTicketColumn.Create('Notes', TLocalizer.Caption(C_CAP_NOTES, 'Notes'), C_WIDTH_NAME)];
  SetColumns(npTours, [
    TTicketColumn.Create(C_FIELD_TOUR_NAME, TLocalizer.Caption(C_CAP_TOUR, 'Tour'), 0),
    TTicketColumn.Create('TotalPax', TLocalizer.Caption(C_CAP_PAX, 'Total Pax'), C_WIDTH_SHORT, True),
    TTicketColumn.Create(C_FIELD_UNPLANNED, TLocalizer.Text('TransferPlans.Unplanned', 'Unplanned'), C_WIDTH_SHORT,
      True),
    TTicketColumn.Create(C_FIELD_LOCKED, TLocalizer.Caption(C_CAP_LOCK, 'Lock Status'), C_WIDTH_SHORT)]);
  SetColumns(npTickets, LTickets);
  case View of
    tvTasks:
      SetColumns(npRows, [
        TTicketColumn.Create('TaskNo', TLocalizer.Caption(C_CAP_TASK_NO, 'Task No'), C_WIDTH_SHORT, True),
        TTicketColumn.Create('PlanCode', TLocalizer.Caption(C_CAP_PLAN_NO, 'Plan No'), C_WIDTH_SHORT),
        TTicketColumn.Create('TypeName', TLocalizer.Caption(C_CAP_TYPE, 'Type of Job'), C_WIDTH_DATE),
        TTicketColumn.Create(C_FIELD_TOUR_NAME, TLocalizer.Caption(C_CAP_TOUR, 'Tour'), C_WIDTH_NAME),
        TTicketColumn.Create('StartTime', TLocalizer.Caption(C_CAP_START, 'Start Time'), C_WIDTH_DATE),
        TTicketColumn.Create('EndTime', TLocalizer.Caption(C_CAP_END, 'End Time'), C_WIDTH_DATE)] + LPax + [
        TTicketColumn.Create(C_FIELD_SEATS, TLocalizer.Caption(C_CAP_FREE_SEATS, 'Free Seats'), C_WIDTH_DATE, True),
        TTicketColumn.Create('VehicleTypeName', TLocalizer.Caption(C_CAP_VEHICLE_TYPE, 'Vehicle Type'),
          C_WIDTH_DATE),
        TTicketColumn.Create('VehicleCode', TLocalizer.Caption(C_CAP_VEHICLE, 'Vehicle'), C_WIDTH_DATE),
        TTicketColumn.Create('Plate', TLocalizer.Caption(C_CAP_PLATE, 'Plate'), C_WIDTH_DATE),
        TTicketColumn.Create('CarrierName', TLocalizer.Caption(C_CAP_CARRIER, 'Transfer Company'), C_WIDTH_MEDIUM),
        TTicketColumn.Create('GuideName', TLocalizer.Caption(C_CAP_GUIDE, 'Tour Guide'), C_WIDTH_NAME),
        TTicketColumn.Create('TransferistName', TLocalizer.Caption(C_CAP_TRANSFERIST, 'Transferist'),
          C_WIDTH_MEDIUM),
        TTicketColumn.Create('DriverName', TLocalizer.Caption(C_CAP_DRIVER, 'Driver'), C_WIDTH_MEDIUM),
        TTicketColumn.Create(C_FIELD_STATE, TLocalizer.Caption(C_CAP_STATUS, 'Status'), C_WIDTH_DATE),
        TTicketColumn.Create('HotelName', TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'), C_WIDTH_NAME),
        TTicketColumn.Create('RegionName', TLocalizer.Caption(C_CAP_REGION, 'Region'), C_WIDTH_MEDIUM),
        TTicketColumn.Create('MainTaskNo', TLocalizer.Caption(C_CAP_MAIN, 'Main Job'), C_WIDTH_SHORT, True),
        TTicketColumn.Create('TransferNotes', TLocalizer.Caption(C_CAP_TRANSFER_NOTES, 'Transfer Notes'),
          C_WIDTH_NAME),
        TTicketColumn.Create('InternalNotes', TLocalizer.Caption(C_CAP_INTERNAL_NOTES, 'Internal Notes'),
          C_WIDTH_NAME)]);
    tvUnplanned:
      SetColumns(npRows, [
        TTicketColumn.Create(C_FIELD_DATE, TLocalizer.Caption(C_CAP_TOUR_DATE, 'Tour Date'), C_WIDTH_DATE),
        TTicketColumn.Create(C_FIELD_TOUR_NAME, TLocalizer.Caption(C_CAP_TOUR, 'Tour'), C_WIDTH_NAME)] + LTickets + [
        TTicketColumn.Create('RegionName', TLocalizer.Caption(C_CAP_REGION, 'Region'), C_WIDTH_MEDIUM),
        TTicketColumn.Create('SoldDate', TLocalizer.Caption(C_CAP_SOLD, 'Sales Date'), C_WIDTH_DATE)]);
  else
    SetColumns(npRows, [
      TTicketColumn.Create('HotelName', TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'), C_WIDTH_FIELD),
      TTicketColumn.Create('RegionName', TLocalizer.Caption(C_CAP_REGION, 'Region'), C_WIDTH_MEDIUM),
      TTicketColumn.Create('SubRegionName', TLocalizer.Caption(C_CAP_SUBREGION, 'Sub Region'), C_WIDTH_MEDIUM)] +
      LCodes + LPax + [
      TTicketColumn.Create('Tickets', TLocalizer.Caption(C_CAP_TICKETS, 'Tickets'), C_WIDTH_SHORT, True),
      TTicketColumn.Create(C_FIELD_TOUR_NAME, TLocalizer.Caption(C_CAP_TOUR, 'Tour'), C_WIDTH_NAME)]);
  end;
end;

procedure TfrmTransferPlans.SetColumns(APane: TPlanPane; const AColumns: TArray<TTicketColumn>);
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

procedure TfrmTransferPlans.FormResize(Sender: TObject);
var
  LPane: TPlanPane;
begin
  // DFM okunurken (kontroller henüz yokken) gelebilir.
  if (pnlTours = nil) or (pnlTickets = nil) or (FGrids[High(TPlanPane)] = nil) then
    Exit;
  pnlTours.Width    := MulDiv(ClientWidth, C_TOURS_SHARE, C_PERCENT);
  pnlTickets.Height := MulDiv(ClientHeight, C_TICKETS_SHARE, C_PERCENT);
  // Başlık, düğmelerin altında kalmaz.
  if View = tvTasks then
    lblTotals.Width := btnNew.Left - lblTotals.Left
  else
    lblTotals.Width := btnPlan.Left - lblTotals.Left;
  for LPane := Low(TPlanPane) to High(TPlanPane) do
    FGrids[LPane].SizeColumns;
end;

function TfrmTransferPlans.View: TPlanView;
begin
  Result := TPlanView(Max(0, tbcViews.TabIndex));
end;

// Yetki ve planın bu sistemde açık olması; son denetim sunucudadır.
function TfrmTransferPlans.CanWrite(AAction: Integer): Boolean;
begin
  case AAction of
    C_ACTION_CREATE: Result := TUserGrants.Can(Integer(Tag), gaCreate);
    C_ACTION_DELETE: Result := TUserGrants.Can(Integer(Tag), gaDelete);
  else
    Result := TUserGrants.Can(Integer(Tag), gaUpdate);
  end;
  Result := Result and FChoices.EntryOpen;
end;

// Seçili satır yoksa alan boş (0) sayılır.
function RowInt(ARow: TJSONObject; const AField: string): Integer;
begin
  Result := 0;
  if ARow <> nil then
    Result := TJsonHelper.Int(ARow, AField);
end;

function RowText(ARow: TJSONObject; const AField: string): string;
begin
  Result := '';
  if ARow <> nil then
    Result := TJsonHelper.Str(ARow, AField);
end;

procedure TfrmTransferPlans.UpdateButtons;
var
  LApproved: Boolean;
  LFinished: Boolean;
  LIdle: Boolean;
  LIsTasks: Boolean;
  LRow: TJSONObject;
  LTicket: TJSONObject;
  LUpdate: Boolean;
begin
  LIdle     := not Busy;
  LIsTasks  := View = tvTasks;
  LRow      := CurrentItem(npRows);
  LTicket   := CurrentItem(npTickets);
  LUpdate   := LIdle and CanWrite(C_ACTION_UPDATE);
  LApproved := LIsTasks and (RowInt(LRow, C_FIELD_APPROVED) = 1);
  LFinished := LIsTasks and (RowInt(LRow, C_FIELD_FINISHED) = 1);
  btnPlan.Visible    := not LIsTasks;
  btnClear.Visible   := View = tvHotels;
  btnNew.Visible     := LIsTasks;
  btnEdit.Visible    := LIsTasks;
  btnApprove.Visible := LIsTasks;
  btnFinish.Visible  := LIsTasks;
  btnDelete.Visible  := LIsTasks;
  if LApproved then
    btnApprove.Caption := TLocalizer.Text('TransferPlans.RemoveApproval', 'Remove Approval')
  else
    btnApprove.Caption := TLocalizer.Caption(C_CAP_APPROVE, 'Approve');
  if LFinished then
    btnFinish.Caption := TLocalizer.Text('TransferPlans.Reopen', 'Reopen Task')
  else
    btnFinish.Caption := TLocalizer.Text('TransferPlans.SetFinished', 'Set as Finished');
  if RowInt(CurrentItem(npTours), C_FIELD_LOCKED) = 1 then
    btnLock.Caption := TLocalizer.Text('TransferPlans.Unlock', 'Unlock Day')
  else
    btnLock.Caption := TLocalizer.Text('TransferPlans.Lock', 'Lock Day');
  btnRefresh.Enabled     := LIdle;
  btnLock.Enabled        := LUpdate and (CurrentItem(npTours) <> nil);
  btnPlan.Enabled        := LUpdate and (LRow <> nil);
  btnClear.Enabled       := btnPlan.Enabled and
    (RowText(LRow, C_FIELD_PICKUP) + RowText(LRow, C_FIELD_DROP) <> '');
  btnNew.Enabled         := LIdle and CanWrite(C_ACTION_CREATE) and (FDay <> '');
  btnEdit.Enabled        := LUpdate and (LRow <> nil) and not LApproved and not LFinished;
  btnApprove.Enabled     := LUpdate and (LRow <> nil);
  btnFinish.Enabled      := btnApprove.Enabled;
  btnDelete.Enabled      := LIdle and CanWrite(C_ACTION_DELETE) and (LRow <> nil) and not LApproved and
    not LFinished;
  btnExcel.Enabled       := LIdle and (LRow <> nil);
  btnPlanTicket.Enabled  := LUpdate and (LTicket <> nil);
  btnClearTicket.Enabled := btnPlanTicket.Enabled and
    (RowText(LTicket, C_FIELD_PICKUP) + RowText(LTicket, C_FIELD_DROP) <> '');
end;

procedure TfrmTransferPlans.SetPending(ADelta: Integer);
begin
  FPending := Max(0, FPending + ADelta);
  UpdateButtons;
end;

// Gösterilecek bir şey yoksa ve plan eski sistemdeyse bunu söyler.
procedure TfrmTransferPlans.ShowInfo(const AText: string);
begin
  lblInfo.Caption := AText;
  if (AText = '') and not Busy and not FChoices.EntryOpen then
    lblInfo.Caption := TLocalizer.Text('TransferPlans.EntryClosed',
      'Tour transfers are still planned in the old system. This screen is view only.');
  lblInfo.Hint     := lblInfo.Caption;
  lblInfo.ShowHint := True;
end;

procedure TfrmTransferPlans.RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
var
  LDone: TProc<string, string>;
  LSelf: TfrmTransferPlans;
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

procedure TfrmTransferPlans.LoadChoices;
var
  LClient: THVApiClient;
  LFilterJson: string;
  LSelf: TfrmTransferPlans;
begin
  LClient     := TAppContext.Client;
  LFilterJson := Format('{"Language":"%s","View":1}', [TLocalizer.Language]);
  LSelf       := Self;
  ShowInfo(TLocalizer.Caption(C_CAP_LOADING, 'Loading...'));
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_TASKS, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.ChoicesLoaded(AJson, AError);
    end);
end;

procedure TfrmTransferPlans.ChoicesLoaded(const AJson: string; const AError: string);
begin
  if AError <> '' then
  begin
    ShowInfo(AError);
    Exit;
  end;
  FChoices.Load(AJson);
  LoadDay(C_NO_ID);
end;

// Günün dört listesi ve plansız biletler birlikte okunur; ASelectID ortadaki tabloda seçilecek satırdır.
procedure TfrmTransferPlans.LoadDay(ASelectID: Integer);
var
  LData: TPlanData;
  LDateTo: string;
  LLanguage: string;
  LMessage: string;
begin
  if not FFilters.TryValidate(LMessage) or not FRange.TryValidate(LMessage) then
  begin
    ShowInfo(LMessage);
    Exit;
  end;
  Inc(FGen);
  FDay := FFilters.Value(C_FIELD_DATE);
  for LData := Low(TPlanData) to High(TPlanData) do
    FreeAndNil(FData[LData]);
  if FDay = '' then
  begin
    ShowTours;
    ShowView(C_NO_ID);
    Exit;
  end;
  // ISO tarihler metin olarak karşılaştırılır: bitiş, günden önce olamaz.
  LDateTo := FRange.Value(C_FIELD_DATE_TO);
  if LDateTo < FDay then
  begin
    LDateTo := FDay;
    FRange.SetDate(C_FIELD_DATE_TO, LDateTo);
  end;
  LLanguage := TLocalizer.Language;
  FLoading  := Length(FData);
  ShowInfo(TLocalizer.Caption(C_CAP_LOADING, 'Loading...'));
  LoadData(pdTours, C_ENTITY_LOCKS, Format('{"Language":"%s","TourDate":"%s"}', [LLanguage, FDay]), ASelectID);
  LoadData(pdHotels, C_ENTITY_PLANS, Format('{"Language":"%s","View":1,"DateFrom":"%s"}', [LLanguage, FDay]),
    ASelectID);
  LoadData(pdTasks, C_ENTITY_TASKS, Format('{"Language":"%s","TourDate":"%s"}', [LLanguage, FDay]), ASelectID);
  LoadData(pdTickets, C_ENTITY_PLANS, Format('{"Language":"%s","DateFrom":"%s"}', [LLanguage, FDay]), ASelectID);
  LoadData(pdUnplanned, C_ENTITY_PLANS, Format('{"Language":"%s","DateFrom":"%s","DateTo":"%s","Unplanned":1}',
    [LLanguage, FDay, LDateTo]), ASelectID);
end;

procedure TfrmTransferPlans.LoadData(AData: TPlanData; const AEntity: string; const AFilterJson: string;
  ASelectID: Integer);
var
  LClient: THVApiClient;
  LData: TPlanData;
  LEntity: string;
  LFilterJson: string;
  LGen: Integer;
  LSelectID: Integer;
  LSelf: TfrmTransferPlans;
begin
  LClient     := TAppContext.Client;
  LData       := AData;
  LEntity     := AEntity;
  LFilterJson := AFilterJson;
  LGen        := FGen;
  LSelectID   := ASelectID;
  LSelf       := Self;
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

procedure TfrmTransferPlans.DataLoaded(AData: TPlanData; AGen: Integer; const AJson: string; const AError: string;
  ASelectID: Integer);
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
  ShowTours;
  ShowView(ASelectID);
end;

// Tarih değişikliği Yenile'yi bekler.
procedure TfrmTransferPlans.FilterChanged(Sender: TObject);
begin
  UpdateButtons;
end;

procedure TfrmTransferPlans.btnRefreshClick(Sender: TObject);
begin
  if not Busy then
    LoadDay(FGrids[npRows].CurrentID);
end;

{ ---------- Tablolar ---------- }

// Tablonun satırları: seçili turun kayıtları, altta seçili otelin ya da görevin biletleri.
function TfrmTransferPlans.Items(APane: TPlanPane): TArray<TJSONObject>;
var
  LData: TPlanData;
  LIndex: Integer;
  LIsShown: Boolean;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LRowID: Integer;
  LSales: string;
begin
  Result := nil;
  LRowID := C_NO_ID;
  LSales := '';
  case APane of
    npTours:   LData := pdTours;
    npTickets: LData := pdTickets;
  else
    case View of
      tvTasks:     LData := pdTasks;
      tvUnplanned: LData := pdUnplanned;
    else
      LData := pdHotels;
    end;
  end;
  if APane = npTickets then
  begin
    LRowID := FGrids[npRows].CurrentID;
    if (LRowID = C_NO_ID) or (View = tvUnplanned) then
      Exit;
    if View = tvHotels then
      LSales := ',' + RowText(CurrentItem(npRows), C_FIELD_SALES) + ',';
  end;
  LItems := nil;
  if FData[LData] <> nil then
    LItems := TJsonHelper.Find(FData[LData], 'items');
  if not (LItems is TJSONArray) then
    Exit;
  for LIndex := 0 to TJSONArray(LItems).Count - 1 do
  begin
    if TJSONArray(LItems).Items[LIndex] is TJSONObject then
    begin
      LItem := TJSONObject(TJSONArray(LItems).Items[LIndex]);
      case LData of
        pdTours, pdUnplanned: LIsShown := True;
        pdTickets:
          if View = tvTasks then
            LIsShown := (TJsonHelper.Int(LItem, 'PickupTaskID') = LRowID) or
              (TJsonHelper.Int(LItem, 'DropTaskID') = LRowID)
          else
            LIsShown := LSales.Contains(',' + TJsonHelper.Str(LItem, C_FIELD_SALE) + ',');
      else
        LIsShown := (FTourID = C_ALL_TOURS) or (TJsonHelper.Int(LItem, C_FIELD_TOUR) = FTourID);
      end;
      if LIsShown then
        Result := Result + [LItem];
    end;
  end;
end;

function RowID(AItem: TJSONObject; APane: TPlanPane; AView: TPlanView): Integer;
begin
  if APane = npTours then
    Result := TJsonHelper.Int(AItem, C_FIELD_TOUR)
  else if (APane = npRows) and (AView = tvTasks) then
    Result := TJsonHelper.Int(AItem, C_FIELD_TASK)
  else
    Result := TJsonHelper.Int(AItem, C_FIELD_SALE);
end;

function TfrmTransferPlans.CurrentItem(APane: TPlanPane): TJSONObject;
var
  LItem: TJSONObject;
begin
  Result := nil;
  if (FGrids[APane] = nil) or (FGrids[APane].CurrentID <= C_NO_ID) then
    Exit;
  for LItem in Items(APane) do
  begin
    if RowID(LItem, APane, View) = FGrids[APane].CurrentID then
      Result := LItem;
  end;
end;

function TfrmTransferPlans.CellText(AItem: TJSONObject; const AColumn: TTicketColumn): string;
begin
  Result := TJsonHelper.Str(AItem, AColumn.Field);
  if AColumn.Field = C_FIELD_LOCKED then
  begin
    Result := '';
    if TJsonHelper.Int(AItem, AColumn.Field) = 1 then
      Result := TLocalizer.Caption(C_CAP_LOCKED, 'Locked');
  end
  else if AColumn.Field = C_FIELD_STATE then
  begin
    Result := '';
    if TJsonHelper.Int(AItem, C_FIELD_FINISHED) = 1 then
      Result := TLocalizer.Text('TransferPlans.Finished', 'Finished')
    else if TJsonHelper.Int(AItem, C_FIELD_APPROVED) = 1 then
      Result := TLocalizer.Caption(C_CAP_APPROVED, 'Approved');
  end
  // Araç tipi seçilmemişse boş koltuk bilinmez.
  else if (AColumn.Field = C_FIELD_SEATS) and (TJsonHelper.Int(AItem, 'Seats') = 0) then
    Result := ''
  // Plansız bilet sayısı yalnızca varsa görünür.
  else if (AColumn.Field = C_FIELD_UNPLANNED) and (Result = '0') then
    Result := ''
  else if AColumn.Field.EndsWith('Date') then
    Result := LocalDateText(Result);
end;

procedure TfrmTransferPlans.ShowRows(APane: TPlanPane; ASelectID: Integer);
var
  LCells: TArray<string>;
  LColumn: TTicketColumn;
  LItem: TJSONObject;
  LRows: TArray<TRecordRow>;
begin
  LRows := nil;
  for LItem in Items(APane) do
  begin
    LCells := nil;
    for LColumn in FColumns[APane] do
      LCells := LCells + [CellText(LItem, LColumn)];
    LRows := LRows + [TRecordRow.Create(RowID(LItem, APane, View), LCells)];
  end;
  FGrids[APane].SetRows(LRows, ASelectID);
  // Seçilecek kayıt yoksa ilk satır seçilir.
  if (FGrids[APane].CurrentID = C_NO_ID) and (Length(LRows) > 0) then
    FGrids[APane].SelectID(LRows[0].ID);
end;

// İlk satır günün toplamıdır; seçili tur o gün yoksa toplam seçilir.
procedure TfrmTransferPlans.ShowTours;
var
  LCells: TArray<string>;
  LColumn: TTicketColumn;
  LHasTour: Boolean;
  LItem: TJSONObject;
  LPax: Integer;
  LRows: TArray<TRecordRow>;
  LUnplanned: Integer;
  LUnplannedText: string;
begin
  LHasTour   := False;
  LPax       := 0;
  LRows      := nil;
  LUnplanned := 0;
  for LItem in Items(npTours) do
  begin
    LCells := nil;
    for LColumn in FColumns[npTours] do
      LCells := LCells + [CellText(LItem, LColumn)];
    LRows    := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, C_FIELD_TOUR), LCells)];
    LHasTour := LHasTour or (TJsonHelper.Int(LItem, C_FIELD_TOUR) = FTourID);
    Inc(LPax, TJsonHelper.Int(LItem, 'TotalPax'));
    Inc(LUnplanned, TJsonHelper.Int(LItem, C_FIELD_UNPLANNED));
  end;
  if not LHasTour then
    FTourID := C_ALL_TOURS;
  LUnplannedText := '';
  if LUnplanned > 0 then
    LUnplannedText := IntToStr(LUnplanned);
  FGrids[npTours].SetRows([TRecordRow.Create(C_ALL_TOURS, [TLocalizer.Caption(C_CAP_TOTAL, 'Total'), IntToStr(LPax),
    LUnplannedText, ''])] + LRows, FTourID);
end;

procedure TfrmTransferPlans.ShowTotals;
var
  LAdult: Integer;
  LChild: Integer;
  LInfant: Integer;
  LItem: TJSONObject;
  LRows: TArray<TJSONObject>;
begin
  LAdult  := 0;
  LChild  := 0;
  LInfant := 0;
  LRows   := Items(npRows);
  for LItem in LRows do
  begin
    Inc(LAdult, TJsonHelper.Int(LItem, 'Adult'));
    Inc(LChild, TJsonHelper.Int(LItem, 'Child'));
    Inc(LInfant, TJsonHelper.Int(LItem, 'Infant'));
  end;
  // Toplama ve dağıtma aynı yolcuyu taşır: görevlerin yolcusu toplanmaz.
  if View = tvTasks then
    lblTotals.Caption := Format('%s: %d', [tbcViews.Tabs[tbcViews.TabIndex], Length(LRows)])
  else
    lblTotals.Caption := Format('%s: %d | %d + %d + %d', [tbcViews.Tabs[tbcViews.TabIndex], Length(LRows), LAdult,
      LChild, LInfant]);
end;

// Sekmenin satırları ve seçili satırın biletleri. Plansız biletlerde satırın kendisi bilettir.
procedure TfrmTransferPlans.ShowView(ASelectID: Integer);
begin
  ShowRows(npRows, ASelectID);
  ShowRows(npTickets, FGrids[npTickets].CurrentID);
  lblTickets.Caption := TLocalizer.Caption(C_CAP_TICKETS, 'Tickets');
  ShowTotals;
  UpdateButtons;
end;

procedure TfrmTransferPlans.tbcViewsChange(Sender: TObject);
begin
  // Plansız biletler tarih aralığınındır; tur listesi yalnızca günündür.
  pnlTours.Visible   := View <> tvUnplanned;
  pnlTickets.Visible := View <> tvUnplanned;
  FRange.Visible     := View = tvUnplanned;
  FGrids[npRows].SetRows(nil, C_NO_ID);
  SetupColumns;
  ShowTours;
  ShowView(C_NO_ID);
  FormResize(Self);
end;

procedure TfrmTransferPlans.GridSelect(Sender: TObject);
begin
  if Sender = FGrids[npTours] then
  begin
    FTourID := FGrids[npTours].CurrentID;
    ShowView(C_NO_ID);
  end
  else if Sender = FGrids[npRows] then
    ShowRows(npTickets, C_NO_ID);
  UpdateButtons;
end;

// Koltuğu yetmeyen görev kırmızı, onaylı ya da bitmiş görev soluk yazılır.
procedure TfrmTransferPlans.CellColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
var
  LItem: TJSONObject;
begin
  if View <> tvTasks then
    Exit;
  for LItem in Items(npRows) do
  begin
    if TJsonHelper.Int(LItem, C_FIELD_TASK) = AID then
    begin
      if TJsonHelper.Int(LItem, C_FIELD_SEATS) < 0 then
        AText := clRed
      else if (TJsonHelper.Int(LItem, C_FIELD_APPROVED) = 1) or (TJsonHelper.Int(LItem, C_FIELD_FINISHED) = 1) then
        AText := C_NAV_COLOR_SUBTLE;
    end;
  end;
end;

{ ---------- Kayıt ---------- }

procedure TfrmTransferPlans.SaveRecord(const AEntity: string; AID: Integer; const ADataJson: string);
var
  LClient: THVApiClient;
  LDataJson: string;
  LEntity: string;
  LID: Integer;
  LSelf: TfrmTransferPlans;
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
        LSelf.LoadDay(LSelf.FGrids[npRows].CurrentID);
    end);
end;

procedure TfrmTransferPlans.btnLockClick(Sender: TObject);
var
  LTour: TJSONObject;
begin
  LTour := CurrentItem(npTours);
  if btnLock.Enabled and (LTour <> nil) then
    SaveRecord(C_ENTITY_LOCKS, TJsonHelper.Int(LTour, C_FIELD_LOCK), Format('{"%s":%d,"%s":"%s","%s":%d}', [
      C_FIELD_TOUR, TJsonHelper.Int(LTour, C_FIELD_TOUR), C_FIELD_DATE, TJsonHelper.Str(LTour, C_FIELD_DATE),
      C_FIELD_LOCKED, 1 - TJsonHelper.Int(LTour, C_FIELD_LOCKED)]));
end;

// Otelde plan, satırdaki bütün biletlere verilir. Plansız bilette tek kod yazmak yeter: araç hem toplar hem dağıtır.
function TfrmTransferPlans.PlanSetup(AItem: TJSONObject; const AName: string): TContractRowSetup;
begin
  Result            := Default(TContractRowSetup);
  Result.Title      := TLocalizer.Text('TransferPlans.SetPlan', 'Set Plan') + ' | ' + AName;
  Result.Entity     := C_ENTITY_PLANS;
  Result.EntryOpen  := True;
  Result.ClearTimes := True;
  Result.ID         := TJsonHelper.Int(AItem, C_FIELD_SALE);
  Result.Values     := AItem.ToJSON;
  Result.Extra      := Format('{"OtherSales":"%s"}', [TJsonHelper.Str(AItem, C_FIELD_SALES)]);
  Result.Fields     := [
    TContractRowField.Create(C_FIELD_PICKUP, TLocalizer.Caption(C_CAP_PICKUP, 'Collection'), fkText, C_WIDTH_MEDIUM,
      C_MAX_CODE),
    TContractRowField.Create(C_FIELD_DROP, TLocalizer.Caption(C_CAP_DROP, 'Distribution'), fkText, C_WIDTH_MEDIUM,
      C_MAX_CODE),
    TContractRowField.Create('PlanTime', TLocalizer.Caption(C_CAP_PICKUP_TIME, 'Pick up time'), fkTime,
      C_WIDTH_MEDIUM)];
end;

procedure TfrmTransferPlans.btnPlanClick(Sender: TObject);
var
  LItem: TJSONObject;
  LName: string;
begin
  if Busy then
    Exit;
  LItem := CurrentItem(npRows);
  LName := RowText(LItem, 'HotelName');
  if Sender = btnPlanTicket then
    LItem := CurrentItem(npTickets);
  if (Sender = btnPlanTicket) or (View = tvUnplanned) then
    LName := RowText(LItem, 'TicketCode');
  if (LItem <> nil) and (TfrmContractRow.Execute(PlanSetup(LItem, LName)) <> C_NO_ID) then
    LoadDay(FGrids[npRows].CurrentID);
end;

procedure TfrmTransferPlans.btnClearClick(Sender: TObject);
var
  LItem: TJSONObject;
begin
  LItem := CurrentItem(npRows);
  if Sender = btnClearTicket then
    LItem := CurrentItem(npTickets);
  if (LItem <> nil) and not Busy then
    SaveRecord(C_ENTITY_PLANS, TJsonHelper.Int(LItem, C_FIELD_SALE), Format(
      '{"%s":"","%s":"","OtherSales":"%s"}', [C_FIELD_PICKUP, C_FIELD_DROP, TJsonHelper.Str(LItem, C_FIELD_SALES)]));
end;

// Araç seçilince tipini, taşıyıcısını, plakasını ve sürücüsünü sunucu doldurur.
function TfrmTransferPlans.TaskSetup(AItem: TJSONObject): TContractRowSetup;
var
  LTourID: Integer;
begin
  Result            := Default(TContractRowSetup);
  Result.Entity     := C_ENTITY_TASKS;
  Result.EntryOpen  := True;
  Result.ClearTimes := True;
  if AItem <> nil then
  begin
    Result.Title  := Format('%s %s | %s | %s', [TJsonHelper.Str(AItem, 'TaskNo'), TJsonHelper.Str(AItem, 'PlanCode'),
      TJsonHelper.Str(AItem, 'TypeName'), TJsonHelper.Str(AItem, C_FIELD_TOUR_NAME)]);
    Result.ID     := TJsonHelper.Int(AItem, C_FIELD_TASK);
    Result.Values := AItem.ToJSON;
  end
  else
  begin
    LTourID       := Max(C_NO_ID, FTourID);
    Result.Title  := TLocalizer.Text('TransferPlans.NewTask', 'New Task') + ' | ' + LocalDateText(FDay);
    Result.Extra  := Format('{"%s":"%s"}', [C_FIELD_DATE, FDay]);
    Result.Values := Format('{"TypeID":%d,"%s":%d}', [C_TYPE_DAILY, C_FIELD_TOUR, LTourID]);
    Result.Fields := [
      TContractRowField.CreateChoice('TypeID', TLocalizer.Caption(C_CAP_TYPE, 'Type of Job'), C_WIDTH_NAME,
        FChoices.Choices('Type')),
      TContractRowField.CreateChoice(C_FIELD_TOUR, TLocalizer.Caption(C_CAP_TOUR, 'Tour'), C_WIDTH_FIELD,
        FChoices.Choices('Tour')),
      TContractRowField.Create('PlanCode', TLocalizer.Caption(C_CAP_PLAN_NO, 'Plan No'), fkText, C_WIDTH_MEDIUM,
        C_MAX_CODE)];
  end;
  Result.Fields := Result.Fields + [
    TContractRowField.Create('StartTime', TLocalizer.Caption(C_CAP_START, 'Start Time'), fkTime, C_WIDTH_MEDIUM),
    TContractRowField.Create('EndTime', TLocalizer.Caption(C_CAP_END, 'End Time'), fkTime, C_WIDTH_MEDIUM),
    TContractRowField.CreateChoice('VehicleID', TLocalizer.Caption(C_CAP_VEHICLE, 'Vehicle'), C_WIDTH_FIELD,
      FChoices.Choices('Vehicle', '-')),
    TContractRowField.CreateChoice('VehicleTypeID', TLocalizer.Caption(C_CAP_VEHICLE_TYPE, 'Vehicle Type'),
      C_WIDTH_NAME, FChoices.Choices('VehicleType', '-')),
    TContractRowField.CreateChoice('CarrierID', TLocalizer.Caption(C_CAP_CARRIER, 'Transfer Company'), C_WIDTH_FIELD,
      FChoices.Choices('Carrier', '-')),
    TContractRowField.Create('Plate', TLocalizer.Caption(C_CAP_PLATE, 'Plate'), fkText, C_WIDTH_MEDIUM, C_MAX_PLATE),
    TContractRowField.CreateChoice('DriverID', TLocalizer.Caption(C_CAP_DRIVER, 'Driver'), C_WIDTH_FIELD,
      FChoices.Choices('Driver', '-')),
    TContractRowField.CreateChoice('GuideID', TLocalizer.Caption(C_CAP_GUIDE, 'Tour Guide'), C_WIDTH_FIELD,
      FChoices.Choices('Guide', '-')),
    TContractRowField.CreateChoice('TransferistID', TLocalizer.Caption(C_CAP_TRANSFERIST, 'Transferist'),
      C_WIDTH_FIELD, FChoices.Choices('Transferist', '-')),
    TContractRowField.Create('MeetingPoint', TLocalizer.Caption(C_CAP_MEETING, 'Meeting Point'), fkText,
      C_WIDTH_FIELD, C_MAX_POINT),
    TContractRowField.Create('ReturnPoint', TLocalizer.Caption(C_CAP_RETURN, 'Return Point'), fkText, C_WIDTH_FIELD,
      C_MAX_POINT),
    TContractRowField.Create('TransferNotes', TLocalizer.Caption(C_CAP_TRANSFER_NOTES, 'Transfer Notes'), fkText,
      C_WIDTH_NOTE, C_MAX_TRANSFER_NOTE),
    TContractRowField.Create('InternalNotes', TLocalizer.Caption(C_CAP_INTERNAL_NOTES, 'Internal Notes'), fkText,
      C_WIDTH_NOTE, C_MAX_INTERNAL_NOTE)];
end;

procedure TfrmTransferPlans.btnTaskClick(Sender: TObject);
var
  LID: Integer;
  LItem: TJSONObject;
begin
  if Busy then
    Exit;
  LItem := nil;
  if Sender = btnEdit then
    LItem := CurrentItem(npRows);
  LID := TfrmContractRow.Execute(TaskSetup(LItem));
  if LID <> C_NO_ID then
    LoadDay(LID);
end;

// Onayla / Onayı Kaldır ve Bitti / Yeniden Aç: yalnızca o işaret ve okunan sürüm gider.
procedure TfrmTransferPlans.btnFlagClick(Sender: TObject);
var
  LField: string;
  LItem: TJSONObject;
begin
  LItem := CurrentItem(npRows);
  if not btnApprove.Enabled or (LItem = nil) then
    Exit;
  LField := C_FIELD_APPROVED;
  if Sender = btnFinish then
    LField := C_FIELD_FINISHED;
  SaveRecord(C_ENTITY_TASKS, TJsonHelper.Int(LItem, C_FIELD_TASK), Format('{"%s":%d,"%s":%s}', [LField,
    1 - TJsonHelper.Int(LItem, LField), C_FIELD_VERSION, TJsonHelper.Str(LItem, C_FIELD_VERSION)]));
end;

procedure TfrmTransferPlans.btnDeleteClick(Sender: TObject);
var
  LClient: THVApiClient;
  LID: Integer;
  LSelf: TfrmTransferPlans;
begin
  LID := FGrids[npRows].CurrentID;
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

procedure TfrmTransferPlans.btnExcelClick(Sender: TObject);
var
  LCells: TArray<string>;
  LColumn: TTicketColumn;
  LFileName: string;
  LItem: TJSONObject;
  LNumbers: TArray<Integer>;
  LRows: TArray<TArray<string>>;
  LTitles: TArray<string>;
begin
  LFileName := TListExport.AskFileName(lblTitle.Caption + ' ' + tbcViews.Tabs[tbcViews.TabIndex]);
  if LFileName = '' then
    Exit;
  LNumbers := nil;
  LRows    := nil;
  LTitles  := nil;
  for LColumn in FColumns[npRows] do
  begin
    if LColumn.IsNumber then
      LNumbers := LNumbers + [Length(LTitles)];
    LTitles := LTitles + [LColumn.Title];
  end;
  for LItem in Items(npRows) do
  begin
    LCells := nil;
    for LColumn in FColumns[npRows] do
      LCells := LCells + [CellText(LItem, LColumn)];
    LRows := LRows + [LCells];
  end;
  try
    TListExport.ToXlsx(LFileName, LTitles, LRows, LNumbers);
    ShowInfo(Format(TLocalizer.Text('EntityList.Exported', '%d record(s) exported'), [Length(LRows)]));
  except
    on E: Exception do
    begin
      TClientLog.Error('Transfer plan export failed: ' + E.Message);
      ShowInfo(E.Message);
    end;
  end;
end;

end.
