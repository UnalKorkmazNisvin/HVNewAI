unit fTransferMonitor;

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
  fTicketSales,
  uFieldPanel,
  uRecordGrid;

type
  /// Ekranın tabloları: üstte görevler, uçaklar ya da yolcular; altta seçili görevin ya da uçağın yolcuları.
  TMonitorPane = (mpRows, mpDetails);

  TMonitorView = (mvGuests, mvTasks, mvFlights);

  /// Tablonun okunan satırları.
  TMonitorRows = record
    Root: TJSONObject;
    Items: TArray<TJSONObject>;
  end;

  /// Transfer operasyonunun izleme ekranları (Sql\157). Tür ekranı seçer: 1 Operasyon Monitör (günün yolcuları ve
  /// turlar dahil bütün görevler), 2 Transfer Monitor (günün transfer görevleri), 3 Uçak İşlemleri (tarih aralığının
  /// uçakları), 4 Uçuşlar (günün uçakları), 5 Transfer Detayı (tarih aralığında görev arama). Salt okunurdur.
  /// Süzgeçteki liste değişince, tarih ve arama Yenile ya da Enter ile okunur. Tag = FormID.
  TfrmTransferMonitor = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    btnRefresh: TButton;
    btnExcel: TButton;
    pnlTools: TPanel;
    lblTotals: TLabel;
    tbcViews: TTabControl;
    grdRows: TDrawGrid;
    pnlDetails: TPanel;
    pnlDetailsTools: TPanel;
    lblDetails: TLabel;
    tbcDetails: TTabControl;
    grdDetails: TDrawGrid;
    procedure FormResize(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnExcelClick(Sender: TObject);
    procedure tbcViewsChange(Sender: TObject);
    procedure tbcDetailsChange(Sender: TObject);
  strict private
    FColumns: array[TMonitorPane] of TArray<TTicketColumn>;
    FFilters: TFieldPanel;
    FGens: array[TMonitorPane] of Integer;
    FGrids: array[TMonitorPane] of TRecordGrid;
    /// Üstteki tablonun kayıtları: hücre çizilirken kayıt numarasından bulunur.
    FLookup: TDictionary<Integer, TJSONObject>;
    FPending: Integer;
    FRows: array[TMonitorPane] of TMonitorRows;
    FType: Integer;
    procedure AddFilters;
    procedure CellColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
    function CellText(AItem: TJSONObject; const AColumn: TTicketColumn): string;
    procedure ClearPane(APane: TMonitorPane);
    function CurrentItem: TJSONObject;
    function DetailFilter(AItem: TJSONObject): string;
    procedure FilterChanged(Sender: TObject);
    procedure GridSelect(Sender: TObject);
    function GuestColumns(AIsHotels: Boolean): TArray<TTicketColumn>;
    function HasRange: Boolean;
    procedure LoadDetails;
    procedure LoadPane(APane: TMonitorPane; const AEntity: string; const AFilterJson: string; const AKey: string);
    procedure LoadRows;
    procedure PaneLoaded(APane: TMonitorPane; AGen: Integer; const AJson: string; const AError: string;
      const AKey: string);
    function RowsFilter: string;
    procedure SetColumns(APane: TMonitorPane; const AColumns: TArray<TTicketColumn>);
    procedure SetDirections;
    procedure SetPending(ADelta: Integer);
    procedure Setup(AFormID: Integer; AType: Integer; const ATitle: string);
    procedure SetupColumns;
    procedure ShowInfo(const AText: string);
    procedure ShowRows(APane: TMonitorPane; const AKey: string);
    procedure ShowTotals;
    procedure UpdateButtons;
    function View: TMonitorView;
  public
    class function Supports(const AEntity: string): Boolean; static;
    /// Ekranı AParent içine gömülü açar. Dönen formun sahibi AParent'tır; çağıran, Busy True iken formu serbest
    /// bırakmamalıdır. AType: 1 - 6 (Sql\157).
    class function CreateEmbedded(AParent: TWinControl; AFormID: Integer; AType: Integer;
      const ATitle: string): TfrmTransferMonitor; static;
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
  uTicketChoices;

const
  C_ENTITY_TASKS    = 'operationtasks';
  C_ENTITY_FLIGHTS  = 'operationflights';
  C_ENTITY_GUESTS   = 'operationguests';
  C_TYPE_OPERATIONS = 1;       // Operasyon Monitör
  C_TYPE_AIRCRAFT   = 3;       // Uçak İşlemleri
  C_TYPE_FLIGHTS    = 4;       // Uçuşlar
  C_TYPE_DETAILS    = 5;       // Transfer Detayı
  C_TYPE_OTHERS     = 6;       // Diğer Transferler: aynı ekran, kendi yetkisi
  C_FIELD_DATE      = 'DateFrom';
  C_FIELD_DATE_TO   = 'DateTo';
  C_FIELD_DIRECTION = 'Direction';
  C_FIELD_SEARCH    = 'Search';
  C_FIELD_TASK      = 'TransferTaskID';
  C_FIELD_GUEST     = 'GuestTransferID';
  C_FIELD_FLIGHT    = 'FlightID';
  C_FIELD_KEY       = 'FlightKey';
  C_FIELD_FLIGHT_DATE = 'FlightDate';
  C_FIELD_TASK_DATE = 'TaskDate';
  C_FIELD_APPROVED  = 'IsApproved';
  C_FIELD_FINISHED  = 'IsFinished';
  C_FIELD_UNPLANNED = 'Unplanned';
  C_FIELD_OPEN_INF  = 'UnplannedInfant';
  C_FIELD_STATE     = 'State';
  C_FIELD_SEATS     = 'FreeSeats';
  C_FIELD_PAX       = 'TotalPax';
  C_DIRECTION_ALL   = 0;
  C_DIRECTION_IN    = 1;
  C_DIRECTION_OUT   = 2;
  C_DIRECTION_TOUR  = 4;
  C_DETAIL_GUESTS   = 0;       // alttaki sekmeler; sunucunun @View'ı ile aynı sıradadır
  C_DETAIL_HOTELS   = 1;
  C_CAP_DATE        = 10741;   // Date
  C_CAP_DATE_FROM   = 10747;   // Date From
  C_CAP_DATE_TO     = 10748;   // Date To
  C_CAP_DIRECTION   = 12310;   // Direction
  C_CAP_ARRIVALS    = 10156;   // Arrivals
  C_CAP_DEPARTURES  = 10157;   // Departures
  C_CAP_TOURS       = 10402;   // Tours
  C_CAP_SEARCH      = 10193;   // Search
  C_CAP_FLIGHTS     = 20534;   // Flights
  C_CAP_FLIGHT      = 11082;   // Flight
  C_CAP_ORIGIN      = 12250;   // Origin
  C_CAP_DESTINATION = 12251;   // Destination
  C_CAP_TAKEOFF     = 12255;   // Takeoff
  C_CAP_LANDING     = 12256;   // Landing
  C_CAP_TERMINAL    = 12456;   // Terminal
  C_CAP_AIRPORT     = 10540;   // Airport
  C_CAP_ROUTE       = 10541;   // Route
  C_CAP_CLASS       = 15928;   // Transfer Class
  C_CAP_PASSENGERS  = 24044;   // Passengers
  C_CAP_GUEST       = 11760;   // Guest Name
  C_CAP_KILOMETER   = 11208;   // Kilometer
  C_CAP_TOUR        = 11092;   // Tour
  C_CAP_PAX         = 12694;   // Total Pax
  C_CAP_ADULT       = 12275;   // Adult
  C_CAP_CHILD       = 10675;   // Child
  C_CAP_INFANT      = 10676;   // Infant
  C_CAP_HOTEL       = 10097;   // Hotel
  C_CAP_HOTELS      = 20504;   // Hotels
  C_CAP_TASKS       = 10896;   // Tasks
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
  C_CAP_APPROVED    = 17900;   // Approved
  C_CAP_LOADING     = 23713;   // Loading...
  C_NO_ID           = 0;
  C_PERCENT         = 100;
  C_DETAILS_SHARE   = 42;      // alttaki tablonun yüksekliği (%)
  C_RANGE_DAYS      = 7;       // tarih aralıklı ekranların ilk açılıştaki aralığı
  C_MAX_SEARCH      = 40;
  C_WIDTH_COUNT     = 52;
  C_WIDTH_SHORT     = 66;
  C_WIDTH_DATE      = 84;
  C_WIDTH_MEDIUM    = 104;
  C_WIDTH_NAME      = 170;
  C_WIDTH_GUEST     = 220;

class function TfrmTransferMonitor.Supports(const AEntity: string): Boolean;
begin
  Result := SameText(AEntity, C_ENTITY_TASKS);
end;

class function TfrmTransferMonitor.CreateEmbedded(AParent: TWinControl; AFormID: Integer; AType: Integer;
  const ATitle: string): TfrmTransferMonitor;
begin
  Result := TfrmTransferMonitor.Create(AParent);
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

destructor TfrmTransferMonitor.Destroy;
var
  LPane: TMonitorPane;
begin
  OnResize := nil;
  for LPane := Low(TMonitorPane) to High(TMonitorPane) do
    FreeAndNil(FRows[LPane].Root);
  FLookup.Free;
  inherited;
end;

function TfrmTransferMonitor.Busy: Boolean;
begin
  Result := FPending > 0;
end;

function TfrmTransferMonitor.HasRange: Boolean;
begin
  Result := FType in [C_TYPE_AIRCRAFT, C_TYPE_DETAILS, C_TYPE_OTHERS];
end;

function TfrmTransferMonitor.View: TMonitorView;
begin
  case FType of
    C_TYPE_OPERATIONS: Result := TMonitorView(Max(0, tbcViews.TabIndex));
    C_TYPE_AIRCRAFT, C_TYPE_FLIGHTS: Result := mvFlights;
  else
    Result := mvTasks;
  end;
end;

procedure TfrmTransferMonitor.Setup(AFormID: Integer; AType: Integer; const ATitle: string);
var
  LPane: TMonitorPane;
begin
  // Tag = FormID: başlık ve yetki bu numaradan gelir.
  Tag     := AFormID;
  FType   := AType;
  FLookup := TDictionary<Integer, TJSONObject>.Create;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlTools, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlDetailsTools, C_NAV_COLOR_CONTENT);
  lblTitle.Caption   := ATitle;
  lblInfo.Font.Color := C_NAV_COLOR_SUBTLE;
  // Sekmelerin sırası TMonitorView'ınkidir; yalnızca Operasyon Monitör'de iki görünüm vardır.
  tbcViews.Tabs.Add(TLocalizer.Caption(C_CAP_PASSENGERS, 'Passengers'));
  tbcViews.Tabs.Add(TLocalizer.Caption(C_CAP_TASKS, 'Tasks'));
  tbcViews.TabIndex := 0;
  tbcViews.Visible  := FType = C_TYPE_OPERATIONS;
  tbcDetails.Tabs.Add(TLocalizer.Caption(C_CAP_PASSENGERS, 'Passengers'));
  tbcDetails.Tabs.Add(TLocalizer.Caption(C_CAP_HOTELS, 'Hotels'));
  tbcDetails.TabIndex := C_DETAIL_GUESTS;
  if FType = C_TYPE_AIRCRAFT then
    tbcDetails.TabIndex := C_DETAIL_HOTELS;
  FGrids[mpRows]    := TRecordGrid.CreateFor(grdRows, [''], [0], []);
  FGrids[mpDetails] := TRecordGrid.CreateFor(grdDetails, [''], [0], []);
  for LPane := Low(TMonitorPane) to High(TMonitorPane) do
    FGrids[LPane].OnSelect := GridSelect;
  FGrids[mpRows].OnCellColor := CellColor;
  pnlDetails.Visible := View <> mvGuests;
  AddFilters;
  SetupColumns;
  FormResize(Self);
  LoadRows;
end;

// Ekran bugünle açılır; aralıklı ekranlarda bugünden başlayan hafta.
procedure TfrmTransferMonitor.AddFilters;
begin
  FFilters := TFieldPanel.CreateIn(Self, Self, alTop, FilterChanged);
  FFilters.Top := pnlHeader.Height;
  if HasRange then
  begin
    FFilters.Add(C_FIELD_DATE, TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'), fkDate, C_WIDTH_MEDIUM);
    FFilters.Add(C_FIELD_DATE_TO, TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'), fkDate, C_WIDTH_MEDIUM);
  end
  else
    FFilters.Add(C_FIELD_DATE, TLocalizer.Caption(C_CAP_DATE, 'Date'), fkDate, C_WIDTH_MEDIUM);
  FFilters.Add(C_FIELD_DIRECTION, TLocalizer.Caption(C_CAP_DIRECTION, 'Direction'), fkChoice, C_WIDTH_MEDIUM);
  FFilters.Add(C_FIELD_SEARCH, TLocalizer.Caption(C_CAP_SEARCH, 'Search'), fkText, C_WIDTH_GUEST, C_MAX_SEARCH);
  FFilters.Arrange;
  SetDirections;
  FFilters.SetDate(C_FIELD_DATE, FormatDateTime('yyyy-mm-dd', Date));
  if HasRange then
    FFilters.SetDate(C_FIELD_DATE_TO, FormatDateTime('yyyy-mm-dd', IncDay(Date, C_RANGE_DAYS - 1)));
end;

// Tur görevleri yalnızca Operasyon Monitör'ün görevlerindedir.
procedure TfrmTransferMonitor.SetDirections;
var
  LChoices: TArray<TFieldChoice>;
begin
  LChoices := [
    TFieldChoice.Create(C_DIRECTION_ALL, TLocalizer.Text('TransferMonitor.All', 'All')),
    TFieldChoice.Create(C_DIRECTION_IN, TLocalizer.Caption(C_CAP_ARRIVALS, 'Arrivals')),
    TFieldChoice.Create(C_DIRECTION_OUT, TLocalizer.Caption(C_CAP_DEPARTURES, 'Departures'))];
  if (FType = C_TYPE_OPERATIONS) and (View = mvTasks) then
    LChoices := LChoices + [TFieldChoice.Create(C_DIRECTION_TOUR, TLocalizer.Caption(C_CAP_TOURS, 'Tours'))];
  FFilters.SetChoices(C_FIELD_DIRECTION, LChoices);
end;

{ ---------- Kolonlar ---------- }

function PaxColumns: TArray<TTicketColumn>;
begin
  Result := [
    TTicketColumn.Create('Adult', TLocalizer.Caption(C_CAP_ADULT, 'Adult'), C_WIDTH_COUNT, True),
    TTicketColumn.Create('Child', TLocalizer.Caption(C_CAP_CHILD, 'Child'), C_WIDTH_COUNT, True),
    TTicketColumn.Create('Infant', TLocalizer.Caption(C_CAP_INFANT, 'Infant'), C_WIDTH_COUNT, True),
    TTicketColumn.Create(C_FIELD_PAX, TLocalizer.Caption(C_CAP_PAX, 'Total Pax'), C_WIDTH_SHORT, True)];
end;

function PlaceColumns: TArray<TTicketColumn>;
begin
  Result := [
    TTicketColumn.Create('HotelName', TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'), C_WIDTH_NAME),
    TTicketColumn.Create('RegionName', TLocalizer.Caption(C_CAP_REGION, 'Region'), C_WIDTH_MEDIUM),
    TTicketColumn.Create('SubRegionName', TLocalizer.Caption(C_CAP_SUBREGION, 'Sub Region'), C_WIDTH_MEDIUM)];
end;

function VehicleColumns: TArray<TTicketColumn>;
begin
  Result := [
    TTicketColumn.Create('VehicleTypeName', TLocalizer.Caption(C_CAP_VEHICLE_TYPE, 'Vehicle Type'), C_WIDTH_DATE),
    TTicketColumn.Create('VehicleCode', TLocalizer.Caption(C_CAP_VEHICLE, 'Vehicle'), C_WIDTH_DATE),
    TTicketColumn.Create('Plate', TLocalizer.Caption(C_CAP_PLATE, 'Plate'), C_WIDTH_DATE)];
end;

function FlightColumns: TArray<TTicketColumn>;
begin
  Result := [
    TTicketColumn.Create('DirectionName', TLocalizer.Caption(C_CAP_DIRECTION, 'Direction'), C_WIDTH_DATE),
    TTicketColumn.Create('FlightCode', TLocalizer.Caption(C_CAP_FLIGHT, 'Flight'), C_WIDTH_DATE),
    TTicketColumn.Create('PortFrom', TLocalizer.Caption(C_CAP_ORIGIN, 'Origin'), C_WIDTH_SHORT),
    TTicketColumn.Create('PortTo', TLocalizer.Caption(C_CAP_DESTINATION, 'Destination'), C_WIDTH_DATE)];
end;

function TaskColumns: TArray<TTicketColumn>;
begin
  Result := [
    TTicketColumn.Create('TaskNo', TLocalizer.Caption(C_CAP_TASK_NO, 'Task No'), C_WIDTH_SHORT, True),
    TTicketColumn.Create('PlanCode', TLocalizer.Caption(C_CAP_PLAN_NO, 'Plan No'), C_WIDTH_SHORT),
    TTicketColumn.Create('TypeName', TLocalizer.Caption(C_CAP_TYPE, 'Type of Job'), C_WIDTH_DATE),
    TTicketColumn.Create('StartTime', TLocalizer.Caption(C_CAP_START, 'Start Time'), C_WIDTH_DATE),
    TTicketColumn.Create('EndTime', TLocalizer.Caption(C_CAP_END, 'End Time'), C_WIDTH_DATE)];
end;

// Yolcular sekmesinde satır rezervasyondur; Oteller'de adı, voucher'ı ve notu yoktur.
function TfrmTransferMonitor.GuestColumns(AIsHotels: Boolean): TArray<TTicketColumn>;
var
  LTime: TTicketColumn;
begin
  LTime := TTicketColumn.Create('FlightTime', TLocalizer.Caption(C_CAP_TIME, 'Time'), C_WIDTH_SHORT);
  if AIsHotels then
    Result := PlaceColumns + PaxColumns + FlightColumns + [LTime]
  else
    Result := FlightColumns + [LTime,
      TTicketColumn.Create('OperatorCode', TLocalizer.Caption(C_CAP_OPERATOR, 'Operator'), C_WIDTH_DATE),
      TTicketColumn.Create('Voucher', TLocalizer.Caption(C_CAP_VOUCHER, 'Voucher'), C_WIDTH_MEDIUM),
      TTicketColumn.Create('GuestNames', TLocalizer.Caption(C_CAP_GUEST, 'Guest Name'), C_WIDTH_GUEST)] +
      PaxColumns + PlaceColumns;
  Result := Result + [
    TTicketColumn.Create('ClassName', TLocalizer.Caption(C_CAP_CLASS, 'Transfer Class'), C_WIDTH_MEDIUM),
    TTicketColumn.Create('PlanCode', TLocalizer.Caption(C_CAP_PLAN_NO, 'Plan No'), C_WIDTH_SHORT),
    TTicketColumn.Create('PlanTime', TLocalizer.Caption(C_CAP_PICKUP_TIME, 'Pick up time'), C_WIDTH_DATE)] +
    VehicleColumns;
  if not AIsHotels then
    Result := Result + [TTicketColumn.Create('Notes', TLocalizer.Caption(C_CAP_NOTES, 'Notes'), C_WIDTH_GUEST)];
end;

procedure TfrmTransferMonitor.SetupColumns;
var
  LColumns: TArray<TTicketColumn>;
begin
  LColumns := nil;
  case View of
    mvGuests: LColumns := GuestColumns(False);
    mvFlights:
      begin
        if HasRange then
          LColumns := [TTicketColumn.Create(C_FIELD_FLIGHT_DATE, TLocalizer.Caption(C_CAP_DATE, 'Date'),
            C_WIDTH_DATE)];
        LColumns := LColumns + FlightColumns + [
          TTicketColumn.Create('TakeOff', TLocalizer.Caption(C_CAP_TAKEOFF, 'Takeoff'), C_WIDTH_SHORT),
          TTicketColumn.Create('Landing', TLocalizer.Caption(C_CAP_LANDING, 'Landing'), C_WIDTH_DATE)] +
          PaxColumns + [
          TTicketColumn.Create(C_FIELD_UNPLANNED, TLocalizer.Text('TransferPlans.Unplanned', 'Unplanned'),
            C_WIDTH_DATE, True),
          TTicketColumn.Create('Hotels', TLocalizer.Caption(C_CAP_HOTELS, 'Hotels'), C_WIDTH_SHORT, True),
          TTicketColumn.Create('Tasks', TLocalizer.Caption(C_CAP_TASKS, 'Tasks'), C_WIDTH_SHORT, True)];
      end;
  else
    if HasRange then
      LColumns := [TTicketColumn.Create(C_FIELD_TASK_DATE, TLocalizer.Caption(C_CAP_DATE, 'Date'), C_WIDTH_DATE)];
    LColumns := LColumns + TaskColumns;
    if FType = C_TYPE_OPERATIONS then
      LColumns := LColumns + [
        TTicketColumn.Create('ExcursionName', TLocalizer.Caption(C_CAP_TOUR, 'Tour'), C_WIDTH_NAME)];
    LColumns := LColumns + [
      TTicketColumn.Create('FlightCodes', TLocalizer.Caption(C_CAP_FLIGHTS, 'Flights'), C_WIDTH_NAME)] +
      PaxColumns + [
      TTicketColumn.Create(C_FIELD_SEATS, TLocalizer.Caption(C_CAP_FREE_SEATS, 'Free Seats'), C_WIDTH_DATE, True)] +
      VehicleColumns + [
      TTicketColumn.Create('CarrierName', TLocalizer.Caption(C_CAP_CARRIER, 'Transfer Company'), C_WIDTH_MEDIUM),
      TTicketColumn.Create('DriverName', TLocalizer.Caption(C_CAP_DRIVER, 'Driver'), C_WIDTH_MEDIUM),
      TTicketColumn.Create('TransferistName', TLocalizer.Caption(C_CAP_TRANSFERIST, 'Transferist'), C_WIDTH_MEDIUM),
      TTicketColumn.Create('GuideName', TLocalizer.Caption(C_CAP_GUIDE, 'Tour Guide'), C_WIDTH_MEDIUM),
      TTicketColumn.Create('ClassName', TLocalizer.Caption(C_CAP_CLASS, 'Transfer Class'), C_WIDTH_MEDIUM),
      TTicketColumn.Create('RegionName', TLocalizer.Caption(C_CAP_REGION, 'Region'), C_WIDTH_MEDIUM),
      TTicketColumn.Create('RouteName', TLocalizer.Caption(C_CAP_ROUTE, 'Route'), C_WIDTH_MEDIUM),
      TTicketColumn.Create('AirportCode', TLocalizer.Caption(C_CAP_AIRPORT, 'Airport'), C_WIDTH_DATE),
      TTicketColumn.Create('TerminalName', TLocalizer.Caption(C_CAP_TERMINAL, 'Terminal'), C_WIDTH_MEDIUM),
      TTicketColumn.Create(C_FIELD_STATE, TLocalizer.Caption(C_CAP_STATUS, 'Status'), C_WIDTH_DATE),
      TTicketColumn.Create('TransferNotes', TLocalizer.Caption(C_CAP_TRANSFER_NOTES, 'Transfer Notes'),
        C_WIDTH_NAME)];
    // Görevin geri kalan bilgileri yalnızca Transfer Detayı'ndadır.
    if FType in [C_TYPE_DETAILS, C_TYPE_OTHERS] then
      LColumns := LColumns + [
        TTicketColumn.Create('InternalNotes', TLocalizer.Caption(C_CAP_INTERNAL_NOTES, 'Internal Notes'),
          C_WIDTH_NAME),
        TTicketColumn.Create('MeetingPoint', TLocalizer.Caption(C_CAP_MEETING, 'Meeting Point'), C_WIDTH_NAME),
        TTicketColumn.Create('ReturnPoint', TLocalizer.Caption(C_CAP_RETURN, 'Return Point'), C_WIDTH_NAME),
        TTicketColumn.Create('Kilometer', TLocalizer.Caption(C_CAP_KILOMETER, 'Kilometer'), C_WIDTH_DATE, True),
        TTicketColumn.Create('MainTaskNo', TLocalizer.Caption(C_CAP_MAIN, 'Main Job'), C_WIDTH_SHORT, True)];
  end;
  SetColumns(mpRows, LColumns);
  SetColumns(mpDetails, GuestColumns(tbcDetails.TabIndex = C_DETAIL_HOTELS));
end;

procedure TfrmTransferMonitor.SetColumns(APane: TMonitorPane; const AColumns: TArray<TTicketColumn>);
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

procedure TfrmTransferMonitor.FormResize(Sender: TObject);
var
  LPane: TMonitorPane;
begin
  // DFM okunurken (kontroller henüz yokken) gelebilir.
  if (pnlDetails = nil) or (FGrids[High(TMonitorPane)] = nil) then
    Exit;
  pnlDetails.Height := MulDiv(ClientHeight, C_DETAILS_SHARE, C_PERCENT);
  for LPane := Low(TMonitorPane) to High(TMonitorPane) do
    FGrids[LPane].SizeColumns;
end;

procedure TfrmTransferMonitor.UpdateButtons;
begin
  btnRefresh.Enabled := not Busy;
  btnExcel.Enabled   := not Busy and (Length(FRows[mpRows].Items) > 0);
end;

procedure TfrmTransferMonitor.SetPending(ADelta: Integer);
begin
  FPending := Max(0, FPending + ADelta);
  UpdateButtons;
end;

// Gösterilecek bir şey yoksa planın hâlâ eski sistemde yapıldığını söyler.
procedure TfrmTransferMonitor.ShowInfo(const AText: string);
begin
  lblInfo.Caption := AText;
  if AText = '' then
    lblInfo.Caption := TLocalizer.Text('TransferMonitor.ViewOnly',
      'Transfers are still planned in the old system. This screen is view only.');
  lblInfo.Hint     := lblInfo.Caption;
  lblInfo.ShowHint := True;
end;

{ ---------- Okuma ---------- }

function TfrmTransferMonitor.RowsFilter: string;
var
  LBody: TJSONObject;
  LDateFrom: string;
  LDateTo: string;
begin
  LDateFrom := FFilters.Value(C_FIELD_DATE);
  LDateTo   := LDateFrom;
  if HasRange then
    LDateTo := FFilters.Value(C_FIELD_DATE_TO);
  // ISO tarihler metin olarak karşılaştırılır: bitiş, başlangıçtan önce olamaz.
  if LDateTo < LDateFrom then
  begin
    LDateTo := LDateFrom;
    FFilters.SetDate(C_FIELD_DATE_TO, LDateTo);
  end;
  LBody := TJSONObject.Create;
  try
    LBody.AddPair('Language', TLocalizer.Language);
    LBody.AddPair('Type', TJSONNumber.Create(FType));
    LBody.AddPair(C_FIELD_DATE, LDateFrom);
    LBody.AddPair(C_FIELD_DATE_TO, LDateTo);
    LBody.AddPair(C_FIELD_DIRECTION, TJSONNumber.Create(FFilters.ChoiceID(C_FIELD_DIRECTION)));
    LBody.AddPair(C_FIELD_SEARCH, Trim(FFilters.Value(C_FIELD_SEARCH)));
    Result := LBody.ToJSON;
  finally
    LBody.Free;
  end;
end;

// Seçili görevin ya da uçağın yolcuları.
function TfrmTransferMonitor.DetailFilter(AItem: TJSONObject): string;
var
  LBody: TJSONObject;
  LDate: string;
begin
  LBody := TJSONObject.Create;
  try
    LBody.AddPair('Language', TLocalizer.Language);
    LBody.AddPair('Type', TJSONNumber.Create(FType));
    LBody.AddPair('View', TJSONNumber.Create(Max(0, tbcDetails.TabIndex)));
    if View = mvFlights then
    begin
      LDate := TJsonHelper.Str(AItem, C_FIELD_FLIGHT_DATE);
      LBody.AddPair(C_FIELD_KEY, TJsonHelper.Str(AItem, C_FIELD_KEY));
      LBody.AddPair(C_FIELD_DIRECTION, TJSONNumber.Create(TJsonHelper.Int(AItem, C_FIELD_DIRECTION)));
    end
    else
    begin
      LDate := TJsonHelper.Str(AItem, C_FIELD_TASK_DATE);
      LBody.AddPair(C_FIELD_TASK, TJSONNumber.Create(TJsonHelper.Int(AItem, C_FIELD_TASK)));
    end;
    LBody.AddPair(C_FIELD_DATE, LDate);
    LBody.AddPair(C_FIELD_DATE_TO, LDate);
    Result := LBody.ToJSON;
  finally
    LBody.Free;
  end;
end;

// Kaydın yenilemeden sonra da bulunabildiği anahtarı; uçağın numarası yalnızca satır sırasıdır.
function RowKey(AItem: TJSONObject): string;
begin
  Result := '';
  if AItem = nil then
    Exit;
  Result := TJsonHelper.Str(AItem, C_FIELD_KEY);
  if Result <> '' then
    Result := TJsonHelper.Str(AItem, C_FIELD_FLIGHT_DATE) + TJsonHelper.Str(AItem, C_FIELD_DIRECTION) + Result
  else
    Result := TJsonHelper.Str(AItem, C_FIELD_GUEST) + '/' + TJsonHelper.Str(AItem, C_FIELD_TASK);
end;

procedure TfrmTransferMonitor.LoadRows;
var
  LEntity: string;
  LKey: string;
  LMessage: string;
begin
  if not FFilters.TryValidate(LMessage) then
  begin
    ShowInfo(LMessage);
    Exit;
  end;
  LKey := RowKey(CurrentItem);
  ClearPane(mpDetails);
  ClearPane(mpRows);
  ShowTotals;
  if FFilters.Value(C_FIELD_DATE) = '' then
    Exit;
  case View of
    mvGuests:  LEntity := C_ENTITY_GUESTS;
    mvFlights: LEntity := C_ENTITY_FLIGHTS;
  else
    LEntity := C_ENTITY_TASKS;
  end;
  LoadPane(mpRows, LEntity, RowsFilter, LKey);
end;

procedure TfrmTransferMonitor.LoadDetails;
var
  LItem: TJSONObject;
begin
  ClearPane(mpDetails);
  LItem := CurrentItem;
  if (LItem <> nil) and (View <> mvGuests) then
    LoadPane(mpDetails, C_ENTITY_GUESTS, DetailFilter(LItem), '');
end;

// Yolda olan yanıt da geçersiz kalır.
procedure TfrmTransferMonitor.ClearPane(APane: TMonitorPane);
begin
  Inc(FGens[APane]);
  FGrids[APane].SetRows(nil, C_NO_ID);
  if APane = mpRows then
    FLookup.Clear;
  FRows[APane].Items := nil;
  FreeAndNil(FRows[APane].Root);
  if APane = mpDetails then
    lblDetails.Caption := '';
end;

procedure TfrmTransferMonitor.LoadPane(APane: TMonitorPane; const AEntity: string; const AFilterJson: string;
  const AKey: string);
var
  LClient: THVApiClient;
  LEntity: string;
  LFilterJson: string;
  LGen: Integer;
  LKey: string;
  LPane: TMonitorPane;
  LSelf: TfrmTransferMonitor;
begin
  LClient     := TAppContext.Client;
  LEntity     := AEntity;
  LFilterJson := AFilterJson;
  LGen        := FGens[APane];
  LKey        := AKey;
  LPane       := APane;
  LSelf       := Self;
  ShowInfo(TLocalizer.Caption(C_CAP_LOADING, 'Loading...'));
  SetPending(1);
  TFormRequest.Run(Self,
    function: string
    begin
      Result := LClient.EntityList(LEntity, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.SetPending(-1);
      LSelf.PaneLoaded(LPane, LGen, AJson, AError, LKey);
    end);
end;

procedure TfrmTransferMonitor.PaneLoaded(APane: TMonitorPane; AGen: Integer; const AJson: string;
  const AError: string; const AKey: string);
var
  LArray: TJSONArray;
  LIndex: Integer;
  LItems: TJSONValue;
  LRoot: TJSONValue;
begin
  // Bu arada başka bir kayıt ya da gün okunduysa yanıt atılır.
  if AGen <> FGens[APane] then
    Exit;
  ShowInfo(AError);
  if AError <> '' then
    Exit;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  if not (LRoot is TJSONObject) then
  begin
    LRoot.Free;
    Exit;
  end;
  FRows[APane].Root := TJSONObject(LRoot);
  LItems := TJsonHelper.Find(FRows[APane].Root, 'items');
  if LItems is TJSONArray then
  begin
    LArray := TJSONArray(LItems);
    SetLength(FRows[APane].Items, LArray.Count);
    for LIndex := 0 to LArray.Count - 1 do
      FRows[APane].Items[LIndex] := LArray.Items[LIndex] as TJSONObject;
  end;
  ShowRows(APane, AKey);
  if APane = mpRows then
  begin
    LoadDetails;
    ShowTotals;
  end;
  UpdateButtons;
end;

{ ---------- Tablolar ---------- }

function TfrmTransferMonitor.CurrentItem: TJSONObject;
begin
  if not FLookup.TryGetValue(FGrids[mpRows].CurrentID, Result) then
    Result := nil;
end;

function TfrmTransferMonitor.CellText(AItem: TJSONObject; const AColumn: TTicketColumn): string;
begin
  Result := TJsonHelper.Str(AItem, AColumn.Field);
  if AColumn.Field = C_FIELD_STATE then
  begin
    if TJsonHelper.Int(AItem, C_FIELD_FINISHED) = 1 then
      Result := TLocalizer.Text('TransferPlans.Finished', 'Finished')
    else if TJsonHelper.Int(AItem, C_FIELD_APPROVED) = 1 then
      Result := TLocalizer.Caption(C_CAP_APPROVED, 'Approved');
  end
  // Araç tipi seçilmemişse boş koltuk bilinmez.
  else if (AColumn.Field = C_FIELD_SEATS) and (TJsonHelper.Int(AItem, 'Seats') = 0) then
    Result := ''
  // Plansız yolcu sayısı yalnızca varsa görünür.
  else if AColumn.Field = C_FIELD_UNPLANNED then
    Result := UnplannedText(TJsonHelper.Int(AItem, C_FIELD_UNPLANNED), TJsonHelper.Int(AItem, C_FIELD_OPEN_INF))
  else if AColumn.Field.EndsWith('Date') then
    Result := LocalDateText(Result);
end;

procedure TfrmTransferMonitor.ShowRows(APane: TMonitorPane; const AKey: string);
var
  LCells: TArray<string>;
  LColumn: Integer;
  LField: string;
  LID: Integer;
  LIndex: Integer;
  LItem: TJSONObject;
  LRows: TArray<TRecordRow>;
  LSelectID: Integer;
begin
  LField := C_FIELD_GUEST;
  if APane = mpRows then
  begin
    case View of
      mvTasks:   LField := C_FIELD_TASK;
      mvFlights: LField := C_FIELD_FLIGHT;
    end;
  end;
  LSelectID := C_NO_ID;
  SetLength(LRows, Length(FRows[APane].Items));
  for LIndex := 0 to High(LRows) do
  begin
    LItem := FRows[APane].Items[LIndex];
    LID   := TJsonHelper.Int(LItem, LField);
    SetLength(LCells, 0);
    SetLength(LCells, Length(FColumns[APane]));
    for LColumn := 0 to High(LCells) do
      LCells[LColumn] := CellText(LItem, FColumns[APane][LColumn]);
    LRows[LIndex] := TRecordRow.Create(LID, LCells);
    // Önceki kayıt yoksa ilk satır seçilir.
    if (LIndex = 0) or ((AKey <> '') and (RowKey(LItem) = AKey)) then
      LSelectID := LID;
    if APane = mpRows then
      FLookup.AddOrSetValue(LID, LItem);
  end;
  FGrids[APane].SetRows(LRows, LSelectID);
end;

// Toplama ve dağıtma aynı yolcuyu taşır: görevlerin yolcusu toplanmaz. Alttaki başlık seçili kaydı söyler.
procedure TfrmTransferMonitor.ShowTotals;
var
  LAdult: Integer;
  LChild: Integer;
  LInfant: Integer;
  LItem: TJSONObject;
  LOpenInfant: Integer;
  LUnplanned: Integer;
begin
  LAdult      := 0;
  LChild      := 0;
  LInfant     := 0;
  LOpenInfant := 0;
  LUnplanned  := 0;
  for LItem in FRows[mpRows].Items do
  begin
    Inc(LAdult, TJsonHelper.Int(LItem, 'Adult'));
    Inc(LChild, TJsonHelper.Int(LItem, 'Child'));
    Inc(LInfant, TJsonHelper.Int(LItem, 'Infant'));
    Inc(LOpenInfant, TJsonHelper.Int(LItem, C_FIELD_OPEN_INF));
    Inc(LUnplanned, TJsonHelper.Int(LItem, C_FIELD_UNPLANNED));
  end;
  case View of
    mvGuests:
      lblTotals.Caption := Format('%s: %d + %d + %d', [TLocalizer.Caption(C_CAP_PASSENGERS, 'Passengers'), LAdult,
        LChild, LInfant]);
    mvFlights:
      lblTotals.Caption := Format('%s: %d | %d + %d + %d', [TLocalizer.Caption(C_CAP_FLIGHTS, 'Flights'),
        Length(FRows[mpRows].Items), LAdult, LChild, LInfant]);
  else
    lblTotals.Caption := Format('%s: %d', [TLocalizer.Caption(C_CAP_TASKS, 'Tasks'),
      Length(FRows[mpRows].Items)]);
  end;
  if UnplannedText(LUnplanned, LOpenInfant) <> '' then
    lblTotals.Caption := Format('%s | %s: %s', [lblTotals.Caption,
      TLocalizer.Text('TransferPlans.Unplanned', 'Unplanned'), UnplannedText(LUnplanned, LOpenInfant)]);
  LItem := CurrentItem;
  if (LItem <> nil) and (View = mvFlights) then
    lblDetails.Caption := Format('%s | %s - %s | %s', [TJsonHelper.Str(LItem, 'FlightCode'),
      TJsonHelper.Str(LItem, 'PortFrom'), TJsonHelper.Str(LItem, 'PortTo'),
      LocalDateText(TJsonHelper.Str(LItem, C_FIELD_FLIGHT_DATE))])
  else if (LItem <> nil) and (View = mvTasks) then
    lblDetails.Caption := Format('%s %s | %s | %s', [TJsonHelper.Str(LItem, 'TaskNo'),
      TJsonHelper.Str(LItem, 'PlanCode'), TJsonHelper.Str(LItem, 'TypeName'),
      LocalDateText(TJsonHelper.Str(LItem, C_FIELD_TASK_DATE))]);
end;

// Koltuğu yetmeyen görev ve plansız yolcu sayısı kırmızı, onaylı ya da bitmiş görev soluk yazılır.
procedure TfrmTransferMonitor.CellColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
var
  LItem: TJSONObject;
begin
  if (View = mvGuests) or not FLookup.TryGetValue(AID, LItem) then
    Exit;
  if View = mvFlights then
  begin
    if (ACol < Length(FColumns[mpRows])) and (FColumns[mpRows][ACol].Field = C_FIELD_UNPLANNED) then
      AText := clRed;
  end
  else if TJsonHelper.Int(LItem, C_FIELD_SEATS) < 0 then
    AText := clRed
  else if (TJsonHelper.Int(LItem, C_FIELD_APPROVED) = 1) or (TJsonHelper.Int(LItem, C_FIELD_FINISHED) = 1) then
    AText := C_NAV_COLOR_SUBTLE;
end;

{ ---------- Olaylar ---------- }

// Yön hemen okunur; tarih ve arama Yenile'yi ya da Enter'ı bekler.
procedure TfrmTransferMonitor.FilterChanged(Sender: TObject);
begin
  if FFilters.LastField = C_FIELD_DIRECTION then
    LoadRows;
end;

procedure TfrmTransferMonitor.btnRefreshClick(Sender: TObject);
begin
  if not Busy then
    LoadRows;
end;

procedure TfrmTransferMonitor.GridSelect(Sender: TObject);
begin
  if Sender <> FGrids[mpRows] then
    Exit;
  LoadDetails;
  ShowTotals;
end;

procedure TfrmTransferMonitor.tbcViewsChange(Sender: TObject);
begin
  pnlDetails.Visible := View <> mvGuests;
  ClearPane(mpDetails);
  ClearPane(mpRows);
  SetDirections;
  SetupColumns;
  FormResize(Self);
  LoadRows;
end;

procedure TfrmTransferMonitor.tbcDetailsChange(Sender: TObject);
begin
  ClearPane(mpDetails);
  SetColumns(mpDetails, GuestColumns(tbcDetails.TabIndex = C_DETAIL_HOTELS));
  FGrids[mpDetails].SizeColumns;
  LoadDetails;
  ShowTotals;
end;

procedure TfrmTransferMonitor.btnExcelClick(Sender: TObject);
var
  LColumn: Integer;
  LFileName: string;
  LIndex: Integer;
  LNumbers: TArray<Integer>;
  LRows: TArray<TArray<string>>;
  LTitles: TArray<string>;
begin
  LFileName := TListExport.AskFileName(lblTitle.Caption);
  if LFileName = '' then
    Exit;
  LNumbers := nil;
  LTitles  := nil;
  SetLength(LRows, Length(FRows[mpRows].Items));
  for LIndex := 0 to High(LRows) do
    SetLength(LRows[LIndex], Length(FColumns[mpRows]));
  for LColumn := 0 to High(FColumns[mpRows]) do
  begin
    if FColumns[mpRows][LColumn].IsNumber then
      LNumbers := LNumbers + [LColumn];
    LTitles := LTitles + [FColumns[mpRows][LColumn].Title];
    for LIndex := 0 to High(LRows) do
      LRows[LIndex][LColumn] := CellText(FRows[mpRows].Items[LIndex], FColumns[mpRows][LColumn]);
  end;
  try
    TListExport.ToXlsx(LFileName, LTitles, LRows, LNumbers);
    ShowInfo(Format(TLocalizer.Text('EntityList.Exported', '%d record(s) exported'), [Length(LRows)]));
  except
    on E: Exception do
    begin
      TClientLog.Error('Transfer monitor export failed: ' + E.Message);
      ShowInfo(E.Message);
    end;
  end;
end;

end.
