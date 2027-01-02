unit fTicketSales;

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
  uFieldPanel,
  uRecordGrid,
  uTicketChoices;

type
  /// Ekranın tabloları: turların toplamları (yalnızca Turlar Gezgini), satışlar ya da yolcular, seçili biletin
  /// yolcuları ve aynı misafirlerin öteki biletleri.
  TTicketPane = (kpTours, kpSales, kpPaxes, kpOther);

  /// Turlar Gezgini'nin sekmeleri; Satış ekranında yalnızca ilki vardır.
  TTicketView = (tvTickets, tvAllNames, tvCancelled, tvNoShows);

  TTicketColumn = record
    Field: string;
    Title: string;
    Width: Integer;
    IsNumber: Boolean;
    constructor Create(const AField: string; const ATitle: string; AWidth: Integer; AIsNumber: Boolean = False);
  end;

  /// Tur biletleri (Sql\152): 10318 Satış (tür 0) günün biletlerini gösterir ve bilet girişi buradan yapılır; 10317
  /// Turlar Gezgini (tür 1) aynı biletleri tur tarihine göre toplamları, yolcuları, iptalleri ve gelmeyenleriyle
  /// gösterir. Süzgeçteki liste değişince, tarihte Yenile ile okunur. Kayıt yetkisi iki ekranda da Satış formunundur;
  /// gelmeyen yolcuyu Turlar Gezgini yetkisi de işaretler. 'TicketEntryOpen' kapalıyken ekran salt okunurdur.
  TfrmTicketSales = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    btnRefresh: TButton;
    pnlTours: TPanel;
    grdTours: TDrawGrid;
    pnlSales: TPanel;
    pnlTools: TPanel;
    lblTotals: TLabel;
    btnNew: TButton;
    btnSameClients: TButton;
    btnEdit: TButton;
    btnRecalculate: TButton;
    btnCancelTicket: TButton;
    btnSetActive: TButton;
    btnSetFree: TButton;
    btnExcel: TButton;
    tbcViews: TTabControl;
    grdSales: TDrawGrid;
    pnlBottom: TPanel;
    pnlPaxes: TPanel;
    pnlPaxTools: TPanel;
    lblPaxes: TLabel;
    btnPaxNew: TButton;
    btnPaxEdit: TButton;
    btnPaxDelete: TButton;
    btnNoShow: TButton;
    grdPaxes: TDrawGrid;
    pnlOther: TPanel;
    pnlOtherTools: TPanel;
    lblOther: TLabel;
    grdOther: TDrawGrid;
    procedure FormResize(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnTicketClick(Sender: TObject);
    procedure btnRecalculateClick(Sender: TObject);
    procedure btnCancelTicketClick(Sender: TObject);
    procedure btnSetActiveClick(Sender: TObject);
    procedure btnSetFreeClick(Sender: TObject);
    procedure btnExcelClick(Sender: TObject);
    procedure btnPaxClick(Sender: TObject);
    procedure btnPaxDeleteClick(Sender: TObject);
    procedure btnNoShowClick(Sender: TObject);
    procedure tbcViewsChange(Sender: TObject);
  strict private
    FChoices: TTicketChoices;
    FColumns: array[TTicketPane] of TArray<TTicketColumn>;
    FFilters: TFieldPanel;
    FGens: array[TTicketPane] of Integer;
    FGrids: array[TTicketPane] of TRecordGrid;
    FIsExplorer: Boolean;
    FPending: Integer;
    FRows: array[TTicketPane] of TJSONObject;
    FTourID: Integer;
    procedure AddFilters;
    function CanWrite(AAction: Integer): Boolean;
    procedure CellColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
    function CellText(AItem: TJSONObject; const AColumn: TTicketColumn): string;
    procedure ChoicesLoaded(const AJson: string; const AError: string);
    procedure ClearPane(APane: TTicketPane);
    function CurrentItem(APane: TTicketPane): TJSONObject;
    /// Seçili satırın bileti; yolcu sekmelerinde yolcunun bileti.
    function CurrentSaleID: Integer;
    procedure DeleteRecord(const AEntity: string; AID: Integer);
    procedure FilterChanged(Sender: TObject);
    procedure GridSelect(Sender: TObject);
    function IsPaxView: Boolean;
    function Items(APane: TTicketPane): TArray<TJSONObject>;
    function KeyField(APane: TTicketPane): string;
    procedure LoadChoices;
    procedure LoadDetails;
    procedure LoadPane(APane: TTicketPane; const AEntity: string; const AFilterJson: string; ASelectID: Integer);
    procedure LoadSales(ASelectID: Integer);
    procedure PaneLoaded(APane: TTicketPane; AGen: Integer; const AJson: string; const AError: string;
      ASelectID: Integer);
    procedure RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
    function SalesFilter: string;
    procedure SaveRecord(const AEntity: string; AID: Integer; const ADataJson: string);
    procedure SetColumns(APane: TTicketPane; const AColumns: TArray<TTicketColumn>);
    procedure SetPending(ADelta: Integer);
    procedure Setup(AFormID: Integer; AType: Integer; const ATitle: string);
    procedure SetupColumns;
    procedure ShowInfo(const AText: string);
    procedure ShowRows(APane: TTicketPane; ASelectID: Integer);
    procedure ShowTotals;
    procedure ShowTours;
    /// Satırın geçerli olduğu tur seçimi: soldaki listede seçili tur ya da hepsi.
    function InTour(AItem: TJSONObject): Boolean;
    function StateText(AItem: TJSONObject): string;
    procedure UpdateButtons;
    function View: TTicketView;
  public
    /// Sayfa bu ekranda açılıyor mu: ticketsales tablosunun sayfaları (10317, 10318).
    class function Supports(const AEntity: string): Boolean; static;
    /// Ekranı AParent içine gömülü açar; AType 0 Satış, 1 Turlar Gezgini. Dönen formun sahibi AParent'tır; çağıran,
    /// Busy True iken formu serbest bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; AFormID: Integer; AType: Integer;
      const ATitle: string): TfrmTicketSales; static;
    destructor Destroy; override;
    /// Sunucudan yanıt bekleniyor.
    function Busy: Boolean;
  end;

implementation

{$R *.dfm}

uses
  System.DateUtils,
  System.Generics.Collections,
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
  fContractRow,
  fMessage,
  fTicketEdit;

const
  C_ENTITY_SALES    = 'ticketsales';
  C_ENTITY_PAXES    = 'ticketpaxes';
  C_FORM_SALES      = 10318;   // kayıt yetkisi bu formundur (Sql\152)
  C_TYPE_EXPLORER   = 1;
  // GetTicketSalesList @View: 0 satışlar, 1 seçim listeleri, 6 yolcular, 7 aynı misafirlerin öteki biletleri.
  C_VIEW_CHOICES    = 1;
  C_VIEW_PAXES      = 6;
  C_VIEW_OTHER      = 7;
  C_DATE_TOUR       = 1;
  C_DATE_SOLD       = 2;
  C_STATUS_ACTIVE   = 1;
  C_STATUS_CANCELLED = 3;
  C_FIELD_SALE      = 'TicketSaleID';
  C_FIELD_PAX       = 'TicketPaxID';
  C_FIELD_CODE      = 'TicketCode';
  C_FIELD_TOUR      = 'ExcursionID';
  C_FIELD_TOUR_NAME = 'ExcursionName';
  C_FIELD_HOTEL     = 'HotelID';
  C_FIELD_REGION    = 'RegionID';
  C_FIELD_SUBREGION = 'SubRegionID';
  C_FIELD_STATUS    = 'Status';
  C_FIELD_STATE     = 'State';
  C_FIELD_NO_SHOW   = 'IsNoShow';
  C_FIELD_ALL_PAXES = 'AllPaxes';
  C_FIELD_VERSION   = 'RowVersion';
  C_FIELD_DATE_TYPE = 'DateType';
  C_FIELD_DATE_FROM = 'DateFrom';
  C_FIELD_DATE_TO   = 'DateTo';
  C_CAP_GUIDE       = 12287;   // Guide (Rehber)
  C_CAP_TOUR        = 11092;   // Tour (Tur)
  C_CAP_HOTEL       = 10097;   // Hotel (Otel)
  C_CAP_OPERATOR    = 11047;   // Operator
  C_CAP_REGION      = 10538;   // Region
  C_CAP_SUBREGION   = 10539;   // Sub Region
  C_CAP_TICKET      = 15721;   // Ticket No
  C_CAP_VOUCHER     = 10096;   // Voucher
  C_CAP_ROOM        = 12509;   // Room Nr
  C_CAP_CLIENT      = 10528;   // Client Name
  C_CAP_ADULT       = 12275;   // Adult
  C_CAP_CHILD       = 10675;   // Child
  C_CAP_INFANT      = 10676;   // Infant
  C_CAP_PAX         = 12694;   // Total Pax
  C_CAP_PICKUP      = 10955;   // Pick up time
  C_CAP_SELLING     = 12043;   // Selling Type
  C_CAP_PAYMENT     = 12074;   // Type of Payment
  C_CAP_AMOUNT      = 12105;   // Amount
  C_CAP_CURRENCY    = 11890;   // Currency
  C_CAP_NOTES       = 10243;   // Notes
  C_CAP_CANCEL_NOTE = 10971;   // Cancellation notes
  C_CAP_CANCEL_DATE = 22356;   // Cancellation Date
  C_CAP_SOLD        = 11081;   // Sales Date
  C_CAP_TOUR_DATE   = 15782;   // Tour Date
  C_CAP_DATE_TYPE   = 12138;   // Date Type
  C_CAP_DATE_FROM   = 10747;   // Date From
  C_CAP_DATE_TO     = 10748;   // Date To
  C_CAP_TICKETS     = 20528;   // Tickets
  C_CAP_ALL_NAMES   = 15766;   // All Names
  C_CAP_CANCELLED_TICKETS = 14679;   // Cancelled Tickets
  C_CAP_NO_SHOWS    = 14759;   // No Shows
  C_CAP_NO_SHOW     = 10051;   // No Show
  C_CAP_CHECKED_IN  = 12683;   // Checked In
  C_CAP_CANCELLED   = 10024;   // Cancelled
  C_CAP_LOCKED      = 15143;   // Locked
  C_CAP_STATUS      = 10306;   // Status
  C_CAP_TITLE       = 13077;   // Title
  C_CAP_BIRTH_DATE  = 12783;   // Birth Date
  C_CAP_AGE         = 12111;   // Age
  C_CAP_LANGUAGE    = 10671;   // Language
  C_CAP_NATIONALITY = 19731;   // Nationality
  C_CAP_PHONE       = 10661;   // Phone
  C_CAP_EMAIL       = 10660;   // E-Mail
  C_CAP_NOTE        = 12658;   // Note
  C_CAP_NEW         = 10612;   // New
  C_CAP_TOTAL       = 12330;   // Total
  C_CAP_LOADING     = 23713;   // Loading...
  C_CAP_SAVED       = 23727;   // Saved.
  C_MESSAGE_CONFIRM_DELETE = 20882;   // silme onayı (fBaseEdit ile aynı)
  C_MESSAGE_SET_FREE = 21193;  // bileti boşaltma onayı
  C_CONFIRM_NO      = 2;
  C_ACTION_CREATE   = 0;
  C_ACTION_UPDATE   = 1;
  C_ACTION_DELETE   = 2;
  C_ACTION_NO_SHOW  = 3;
  C_NO_ID           = 0;
  C_ALL_TOURS       = -1;      // turlar listesinin ilk satırı
  C_PERCENT         = 100;
  C_BOTTOM_SHARE    = 32;      // alttaki tabloların yüksekliği (%)
  C_OTHER_SHARE     = 40;      // aynı misafirlerin biletlerinin genişliği (%)
  C_WIDTH_DATE      = 84;
  C_WIDTH_SHORT     = 60;
  C_WIDTH_COUNT     = 48;
  C_WIDTH_MEDIUM    = 100;
  C_WIDTH_NAME      = 160;
  C_WIDTH_FILTER    = 170;
  C_WIDTH_FIELD     = 240;
  C_WIDTH_NOTE      = 494;
  C_MAX_CODE        = 15;
  C_MAX_NAME        = 180;
  C_MAX_VOUCHER     = 40;
  C_MAX_PHONE       = 24;
  C_MAX_EMAIL       = 80;
  C_MAX_NOTE        = 180;
  C_MAX_CANCEL_NOTE = 400;

{ TTicketColumn }

constructor TTicketColumn.Create(const AField: string; const ATitle: string; AWidth: Integer; AIsNumber: Boolean);
begin
  Field    := AField;
  Title    := ATitle;
  Width    := AWidth;
  IsNumber := AIsNumber;
end;

{ TfrmTicketSales }

class function TfrmTicketSales.Supports(const AEntity: string): Boolean;
begin
  Result := SameText(AEntity, C_ENTITY_SALES);
end;

class function TfrmTicketSales.CreateEmbedded(AParent: TWinControl; AFormID: Integer; AType: Integer;
  const ATitle: string): TfrmTicketSales;
begin
  Result := TfrmTicketSales.Create(AParent);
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

destructor TfrmTicketSales.Destroy;
var
  LPane: TTicketPane;
begin
  OnResize := nil;
  for LPane := Low(TTicketPane) to High(TTicketPane) do
    FreeAndNil(FRows[LPane]);
  FChoices.Free;
  inherited;
end;

function TfrmTicketSales.Busy: Boolean;
begin
  Result := FPending > 0;
end;

procedure TfrmTicketSales.Setup(AFormID: Integer; AType: Integer; const ATitle: string);
var
  LPane: TTicketPane;
begin
  // Tag = FormID: başlık ve yetki bu numaradan gelir.
  Tag         := AFormID;
  FIsExplorer := AType = C_TYPE_EXPLORER;
  FTourID     := C_ALL_TOURS;
  FChoices    := TTicketChoices.Create;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlTools, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlPaxTools, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlOtherTools, C_NAV_COLOR_CONTENT);
  lblTitle.Caption        := ATitle;
  lblInfo.Font.Color      := C_NAV_COLOR_SUBTLE;
  btnNew.Caption          := TLocalizer.Text('TicketSales.NewTicket', 'New Ticket');
  btnSameClients.Caption  := TLocalizer.Text('TicketSales.SameClients', 'Same Clients');
  btnEdit.Caption         := TLocalizer.Text('TourPrices.Edit', 'Edit');
  btnPaxEdit.Caption      := btnEdit.Caption;
  btnCancelTicket.Caption := TLocalizer.Text('TicketSales.CancelTicket', 'Cancel Ticket');
  btnSetFree.Caption      := TLocalizer.Text('TicketSales.SetFree', 'Set as Free');
  lblPaxes.Caption        := TLocalizer.Text('TicketSales.Passengers', 'Passengers');
  lblOther.Caption        := TLocalizer.Text('TicketSales.OtherTickets', 'Other Tickets');
  tbcViews.Tabs.Add(TLocalizer.Caption(C_CAP_TICKETS, 'Tickets'));
  tbcViews.Tabs.Add(TLocalizer.Caption(C_CAP_ALL_NAMES, 'All Names'));
  tbcViews.Tabs.Add(TLocalizer.Caption(C_CAP_CANCELLED_TICKETS, 'Cancelled Tickets'));
  tbcViews.Tabs.Add(TLocalizer.Caption(C_CAP_NO_SHOWS, 'No Shows'));
  tbcViews.TabIndex := 0;
  // Bilet girişi Satış ekranındadır; Turlar Gezgini inceler ve gelmeyenleri işaretler.
  tbcViews.Visible        := FIsExplorer;
  pnlTours.Visible        := FIsExplorer;
  btnNew.Visible          := not FIsExplorer;
  btnSameClients.Visible  := not FIsExplorer;
  btnEdit.Visible         := not FIsExplorer;
  btnRecalculate.Visible  := not FIsExplorer;
  btnCancelTicket.Visible := not FIsExplorer;
  btnSetActive.Visible    := not FIsExplorer;
  btnSetFree.Visible      := not FIsExplorer;
  btnPaxNew.Visible       := not FIsExplorer;
  btnPaxEdit.Visible      := not FIsExplorer;
  btnPaxDelete.Visible    := not FIsExplorer;
  FGrids[kpTours] := TRecordGrid.CreateFor(grdTours, [''], [0], []);
  FGrids[kpSales] := TRecordGrid.CreateFor(grdSales, [''], [0], []);
  FGrids[kpPaxes] := TRecordGrid.CreateFor(grdPaxes, [''], [0], []);
  FGrids[kpOther] := TRecordGrid.CreateFor(grdOther, [''], [0], []);
  for LPane := Low(TTicketPane) to High(TTicketPane) do
    FGrids[LPane].OnSelect := GridSelect;
  FGrids[kpSales].OnCellColor := CellColor;
  SetupColumns;
  AddFilters;
  FormResize(Self);
  UpdateButtons;
  LoadChoices;
end;

// Satış ekranı bugün satılanlarla, Turlar Gezgini bugünün turlarıyla açılır.
procedure TfrmTicketSales.AddFilters;
var
  LDateType: Integer;
  LValues: TJSONObject;
begin
  // Süzgeç alanları tabloların üstünde, pencere daralınca alt satıra geçen bir bant olarak durur.
  FFilters := TFieldPanel.CreateIn(Self, Self, alTop, FilterChanged);
  FFilters.Top := pnlHeader.Height;
  FFilters.Add(C_FIELD_DATE_TYPE, TLocalizer.Caption(C_CAP_DATE_TYPE, 'Date Type'), fkChoice, C_WIDTH_MEDIUM);
  FFilters.SetChoices(C_FIELD_DATE_TYPE, [
    TFieldChoice.Create(C_DATE_TOUR, TLocalizer.Caption(C_CAP_TOUR_DATE, 'Tour Date')),
    TFieldChoice.Create(C_DATE_SOLD, TLocalizer.Caption(C_CAP_SOLD, 'Sales Date'))]);
  FFilters.Add(C_FIELD_DATE_FROM, TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'), fkDate, C_WIDTH_MEDIUM);
  FFilters.Add(C_FIELD_DATE_TO, TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'), fkDate, C_WIDTH_MEDIUM);
  FFilters.Add('GuideID', TLocalizer.Caption(C_CAP_GUIDE, 'Guide'), fkChoice, C_WIDTH_FILTER);
  if not FIsExplorer then
    FFilters.Add(C_FIELD_TOUR, TLocalizer.Caption(C_CAP_TOUR, 'Tour'), fkChoice, C_WIDTH_FILTER);
  if FIsExplorer then
  begin
    FFilters.Add(C_FIELD_REGION, TLocalizer.Caption(C_CAP_REGION, 'Region'), fkChoice, C_WIDTH_FILTER);
    FFilters.Add(C_FIELD_SUBREGION, TLocalizer.Caption(C_CAP_SUBREGION, 'Sub Region'), fkChoice, C_WIDTH_FILTER);
  end;
  FFilters.Add(C_FIELD_HOTEL, TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'), fkChoice, C_WIDTH_FILTER);
  FFilters.Add('OperatorID', TLocalizer.Caption(C_CAP_OPERATOR, 'Operator'), fkChoice, C_WIDTH_FILTER);
  FFilters.Add(C_FIELD_CODE, TLocalizer.Caption(C_CAP_TICKET, 'Ticket No'), fkText, C_WIDTH_MEDIUM, C_MAX_CODE);
  FFilters.Arrange;
  LDateType := C_DATE_SOLD;
  if FIsExplorer then
    LDateType := C_DATE_TOUR;
  LValues := TJSONObject.Create;
  try
    LValues.AddPair(C_FIELD_DATE_TYPE, TJSONNumber.Create(LDateType));
    LValues.AddPair(C_FIELD_DATE_FROM, FormatDateTime('yyyy-mm-dd', Date));
    LValues.AddPair(C_FIELD_DATE_TO, FormatDateTime('yyyy-mm-dd', Date));
    FFilters.LoadRow(LValues);
  finally
    LValues.Free;
  end;
end;

procedure TfrmTicketSales.SetupColumns;
var
  LAmounts: TArray<TTicketColumn>;
  LPaxInfo: TArray<TTicketColumn>;
begin
  LAmounts := [
    TTicketColumn.Create('Amount', TLocalizer.Caption(C_CAP_AMOUNT, 'Amount'), C_WIDTH_DATE, True),
    TTicketColumn.Create('CurrencyCode', TLocalizer.Caption(C_CAP_CURRENCY, 'Currency'), C_WIDTH_SHORT)];
  SetColumns(kpTours, [
    TTicketColumn.Create(C_FIELD_TOUR_NAME, TLocalizer.Caption(C_CAP_TOUR, 'Tour'), 0),
    TTicketColumn.Create('Tickets', TLocalizer.Caption(C_CAP_TICKETS, 'Tickets'), C_WIDTH_SHORT, True),
    TTicketColumn.Create('TotalPax', TLocalizer.Caption(C_CAP_PAX, 'Total Pax'), C_WIDTH_SHORT, True)]);
  SetColumns(kpOther, [
    TTicketColumn.Create(C_FIELD_CODE, TLocalizer.Caption(C_CAP_TICKET, 'Ticket No'), C_WIDTH_MEDIUM),
    TTicketColumn.Create(C_FIELD_TOUR_NAME, TLocalizer.Caption(C_CAP_TOUR, 'Tour'), 0),
    TTicketColumn.Create('TourDate', TLocalizer.Caption(C_CAP_TOUR_DATE, 'Tour Date'), C_WIDTH_DATE),
    TTicketColumn.Create('TotalPax', TLocalizer.Caption(C_CAP_PAX, 'Total Pax'), C_WIDTH_SHORT, True)] + LAmounts + [
    TTicketColumn.Create(C_FIELD_STATE, TLocalizer.Caption(C_CAP_STATUS, 'Status'), C_WIDTH_DATE)]);
  LPaxInfo := [
    TTicketColumn.Create('FullName', TLocalizer.Caption(C_CAP_CLIENT, 'Client Name'), C_WIDTH_NAME),
    TTicketColumn.Create('TitleName', TLocalizer.Caption(C_CAP_TITLE, 'Title'), C_WIDTH_SHORT),
    TTicketColumn.Create('Age', TLocalizer.Caption(C_CAP_AGE, 'Age'), C_WIDTH_COUNT, True)];
  SetColumns(kpPaxes, LPaxInfo + [
    TTicketColumn.Create('BirthDate', TLocalizer.Caption(C_CAP_BIRTH_DATE, 'Birth Date'), C_WIDTH_DATE),
    TTicketColumn.Create('LanguageName', TLocalizer.Caption(C_CAP_LANGUAGE, 'Language'), C_WIDTH_DATE),
    TTicketColumn.Create('NationalityName', TLocalizer.Caption(C_CAP_NATIONALITY, 'Nationality'), C_WIDTH_MEDIUM),
    TTicketColumn.Create('Voucher', TLocalizer.Caption(C_CAP_VOUCHER, 'Voucher'), C_WIDTH_MEDIUM),
    TTicketColumn.Create('Phone', TLocalizer.Caption(C_CAP_PHONE, 'Phone'), C_WIDTH_MEDIUM),
    TTicketColumn.Create('Email', TLocalizer.Caption(C_CAP_EMAIL, 'E-Mail'), C_WIDTH_NAME),
    TTicketColumn.Create(C_FIELD_NO_SHOW, TLocalizer.Caption(C_CAP_NO_SHOW, 'No Show'), C_WIDTH_DATE),
    TTicketColumn.Create('NoShowNote', TLocalizer.Caption(C_CAP_NOTE, 'Note'), C_WIDTH_NAME)]);
  if IsPaxView then
  begin
    SetColumns(kpSales, [TTicketColumn.Create(C_FIELD_CODE, TLocalizer.Caption(C_CAP_TICKET, 'Ticket No'),
      C_WIDTH_MEDIUM)] + LPaxInfo + [
      TTicketColumn.Create(C_FIELD_TOUR_NAME, TLocalizer.Caption(C_CAP_TOUR, 'Tour'), C_WIDTH_NAME),
      TTicketColumn.Create('TourDate', TLocalizer.Caption(C_CAP_TOUR_DATE, 'Tour Date'), C_WIDTH_DATE),
      TTicketColumn.Create('HotelName', TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'), C_WIDTH_NAME),
      TTicketColumn.Create('RoomNumber', TLocalizer.Caption(C_CAP_ROOM, 'Room Nr'), C_WIDTH_SHORT),
      TTicketColumn.Create('OperatorCode', TLocalizer.Caption(C_CAP_OPERATOR, 'Operator'), C_WIDTH_DATE),
      TTicketColumn.Create('Voucher', TLocalizer.Caption(C_CAP_VOUCHER, 'Voucher'), C_WIDTH_MEDIUM),
      TTicketColumn.Create('PickupTime', TLocalizer.Caption(C_CAP_PICKUP, 'Pick up time'), C_WIDTH_SHORT),
      TTicketColumn.Create(C_FIELD_NO_SHOW, TLocalizer.Caption(C_CAP_NO_SHOW, 'No Show'), C_WIDTH_DATE),
      TTicketColumn.Create('NoShowNote', TLocalizer.Caption(C_CAP_NOTE, 'Note'), C_WIDTH_NAME)]);
    Exit;
  end;
  SetColumns(kpSales, [
    TTicketColumn.Create(C_FIELD_CODE, TLocalizer.Caption(C_CAP_TICKET, 'Ticket No'), C_WIDTH_MEDIUM),
    TTicketColumn.Create(C_FIELD_TOUR_NAME, TLocalizer.Caption(C_CAP_TOUR, 'Tour'), C_WIDTH_NAME),
    TTicketColumn.Create('TourDate', TLocalizer.Caption(C_CAP_TOUR_DATE, 'Tour Date'), C_WIDTH_DATE),
    TTicketColumn.Create('HotelName', TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'), C_WIDTH_NAME),
    TTicketColumn.Create('OperatorCode', TLocalizer.Caption(C_CAP_OPERATOR, 'Operator'), C_WIDTH_DATE),
    TTicketColumn.Create('ClientName', TLocalizer.Caption(C_CAP_CLIENT, 'Client Name'), C_WIDTH_NAME),
    TTicketColumn.Create('RoomNumber', TLocalizer.Caption(C_CAP_ROOM, 'Room Nr'), C_WIDTH_SHORT),
    TTicketColumn.Create('PickupTime', TLocalizer.Caption(C_CAP_PICKUP, 'Pick up time'), C_WIDTH_SHORT),
    TTicketColumn.Create('Adult', TLocalizer.Caption(C_CAP_ADULT, 'Adult'), C_WIDTH_COUNT, True),
    TTicketColumn.Create('Child', TLocalizer.Caption(C_CAP_CHILD, 'Child'), C_WIDTH_COUNT, True),
    TTicketColumn.Create('Infant', TLocalizer.Caption(C_CAP_INFANT, 'Infant'), C_WIDTH_COUNT, True),
    TTicketColumn.Create('TotalPax', TLocalizer.Caption(C_CAP_PAX, 'Total Pax'), C_WIDTH_SHORT, True)] + LAmounts + [
    TTicketColumn.Create(C_FIELD_STATE, TLocalizer.Caption(C_CAP_STATUS, 'Status'), C_WIDTH_DATE),
    TTicketColumn.Create('SellingName', TLocalizer.Caption(C_CAP_SELLING, 'Selling Type'), C_WIDTH_MEDIUM),
    TTicketColumn.Create('PaymentName', TLocalizer.Caption(C_CAP_PAYMENT, 'Type of Payment'), C_WIDTH_DATE),
    TTicketColumn.Create('SoldDate', TLocalizer.Caption(C_CAP_SOLD, 'Sales Date'), C_WIDTH_DATE),
    TTicketColumn.Create('GuideName', TLocalizer.Caption(C_CAP_GUIDE, 'Guide'), C_WIDTH_NAME),
    TTicketColumn.Create('Voucher', TLocalizer.Caption(C_CAP_VOUCHER, 'Voucher'), C_WIDTH_MEDIUM),
    TTicketColumn.Create('RegionName', TLocalizer.Caption(C_CAP_REGION, 'Region'), C_WIDTH_MEDIUM),
    TTicketColumn.Create('Notes', TLocalizer.Caption(C_CAP_NOTES, 'Notes'), C_WIDTH_NAME),
    TTicketColumn.Create('CancelledOn', TLocalizer.Caption(C_CAP_CANCEL_DATE, 'Cancellation Date'), C_WIDTH_DATE),
    TTicketColumn.Create('CancelNote', TLocalizer.Caption(C_CAP_CANCEL_NOTE, 'Cancellation notes'), C_WIDTH_NAME)]);
end;

procedure TfrmTicketSales.SetColumns(APane: TTicketPane; const AColumns: TArray<TTicketColumn>);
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

procedure TfrmTicketSales.FormResize(Sender: TObject);
var
  LPane: TTicketPane;
begin
  // DFM okunurken (kontroller henüz yokken) gelebilir.
  if (pnlBottom = nil) or (pnlOther = nil) or (FGrids[High(TTicketPane)] = nil) then
    Exit;
  pnlBottom.Height := MulDiv(ClientHeight, C_BOTTOM_SHARE, C_PERCENT);
  pnlOther.Width   := MulDiv(ClientWidth, C_OTHER_SHARE, C_PERCENT);
  // Başlık, düğmelerin altında kalmaz.
  if FIsExplorer then
  begin
    lblTotals.Width := btnExcel.Left - lblTotals.Left;
    lblPaxes.Width  := btnNoShow.Left - lblPaxes.Left;
  end
  else
  begin
    lblTotals.Width := btnNew.Left - lblTotals.Left;
    lblPaxes.Width  := btnPaxNew.Left - lblPaxes.Left;
  end;
  for LPane := Low(TTicketPane) to High(TTicketPane) do
    FGrids[LPane].SizeColumns;
end;

function TfrmTicketSales.View: TTicketView;
begin
  Result := TTicketView(Max(0, tbcViews.TabIndex));
end;

function TfrmTicketSales.IsPaxView: Boolean;
begin
  Result := View in [tvAllNames, tvNoShows];
end;

function TfrmTicketSales.KeyField(APane: TTicketPane): string;
begin
  if (APane = kpPaxes) or ((APane = kpSales) and IsPaxView) then
    Result := C_FIELD_PAX
  else
    Result := C_FIELD_SALE;
end;

// Yetki ve satışın bu sistemde açık olması; son denetim sunucudadır.
function TfrmTicketSales.CanWrite(AAction: Integer): Boolean;
begin
  case AAction of
    C_ACTION_CREATE:  Result := TUserGrants.Can(C_FORM_SALES, gaCreate);
    C_ACTION_DELETE:  Result := TUserGrants.Can(C_FORM_SALES, gaDelete);
    C_ACTION_NO_SHOW: Result := TUserGrants.Can(C_FORM_SALES, gaUpdate) or TUserGrants.Can(Integer(Tag), gaUpdate);
  else
    Result := TUserGrants.Can(C_FORM_SALES, gaUpdate);
  end;
  Result := Result and FChoices.EntryOpen;
end;

procedure TfrmTicketSales.UpdateButtons;
var
  LIdle: Boolean;
  LIsActive: Boolean;
  LIsOpen: Boolean;
  LPax: Boolean;
  LSale: TJSONObject;
begin
  LIdle     := not Busy;
  LSale     := nil;
  if not IsPaxView then
    LSale := CurrentItem(kpSales);
  // Hesaplaşmış bilet ve kilitli günün bileti değiştirilmez.
  LIsOpen   := (LSale <> nil) and (TJsonHelper.Int(LSale, 'IsSettled') = 0) and
    (TJsonHelper.Int(LSale, 'IsDayLocked') = 0);
  LIsActive := LIsOpen and (TJsonHelper.Int(LSale, C_FIELD_STATUS) = C_STATUS_ACTIVE);
  LPax      := FGrids[kpPaxes].CurrentID <> C_NO_ID;
  btnRefresh.Enabled      := LIdle;
  btnNew.Enabled          := LIdle and CanWrite(C_ACTION_CREATE);
  btnSameClients.Enabled  := LIdle and (LSale <> nil) and CanWrite(C_ACTION_CREATE);
  btnEdit.Enabled         := LIdle and LIsActive and CanWrite(C_ACTION_UPDATE);
  btnRecalculate.Enabled  := btnEdit.Enabled;
  btnCancelTicket.Enabled := btnEdit.Enabled;
  btnSetActive.Enabled    := LIdle and LIsOpen and not LIsActive and CanWrite(C_ACTION_UPDATE);
  btnSetFree.Enabled      := LIdle and LIsOpen and CanWrite(C_ACTION_DELETE);
  btnExcel.Enabled        := LIdle and (Length(Items(kpSales)) > 0);
  btnPaxNew.Enabled       := btnEdit.Enabled;
  btnPaxEdit.Enabled      := btnEdit.Enabled and LPax;
  btnPaxDelete.Enabled    := btnEdit.Enabled and LPax;
  btnNoShow.Enabled       := LIdle and LPax and CanWrite(C_ACTION_NO_SHOW) and (View <> tvCancelled) and
    ((LSale = nil) or (TJsonHelper.Int(LSale, C_FIELD_STATUS) = C_STATUS_ACTIVE));
end;

procedure TfrmTicketSales.SetPending(ADelta: Integer);
begin
  FPending := Max(0, FPending + ADelta);
  UpdateButtons;
end;

// Gösterilecek bir şey yoksa ve satış eski sistemdeyse bunu söyler.
procedure TfrmTicketSales.ShowInfo(const AText: string);
begin
  lblInfo.Caption := AText;
  if (AText = '') and not Busy and not FChoices.EntryOpen then
    lblInfo.Caption := TLocalizer.Text('TicketSales.EntryClosed',
      'Tour tickets are still sold in the old system. This screen is view only.');
  lblInfo.Hint     := lblInfo.Caption;
  lblInfo.ShowHint := True;
end;

procedure TfrmTicketSales.RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
var
  LDone: TProc<string, string>;
  LSelf: TfrmTicketSales;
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

{ ---------- Süzgeçler ---------- }

procedure TfrmTicketSales.LoadChoices;
var
  LClient: THVApiClient;
  LFilterJson: string;
  LSelf: TfrmTicketSales;
begin
  LClient     := TAppContext.Client;
  LFilterJson := Format('{"Language":"%s","View":%d}', [TLocalizer.Language, C_VIEW_CHOICES]);
  LSelf       := Self;
  ShowInfo(TLocalizer.Caption(C_CAP_LOADING, 'Loading...'));
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_SALES, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.ChoicesLoaded(AJson, AError);
    end);
end;

procedure TfrmTicketSales.ChoicesLoaded(const AJson: string; const AError: string);
const
  C_ALL = '-';
begin
  if AError <> '' then
  begin
    ShowInfo(AError);
    Exit;
  end;
  FChoices.Load(AJson);
  FFilters.SetChoices('GuideID', FChoices.Choices('Guide', C_ALL));
  FFilters.SetChoices(C_FIELD_HOTEL, FChoices.Choices('Hotel', C_ALL));
  FFilters.SetChoices('OperatorID', FChoices.Choices('Operator', C_ALL));
  if FIsExplorer then
  begin
    FFilters.SetChoices(C_FIELD_REGION, FChoices.Choices('Region', C_ALL));
    FFilters.SetChoices(C_FIELD_SUBREGION, FChoices.Choices('SubRegion', C_ALL,
      FFilters.ChoiceID(C_FIELD_REGION)));
  end
  else
    FFilters.SetChoices(C_FIELD_TOUR, FChoices.Choices('Tour', C_ALL));
  LoadSales(FGrids[kpSales].CurrentID);
end;

// Listeden seçim hemen okunur; yazılan tarih ve bilet numarası Yenile'yi bekler.
procedure TfrmTicketSales.FilterChanged(Sender: TObject);
begin
  if FFilters.LastField = C_FIELD_REGION then
  begin
    FFilters.SetChoiceID(C_FIELD_SUBREGION, C_NO_ID);
    FFilters.SetChoices(C_FIELD_SUBREGION, FChoices.Choices('SubRegion', '-', FFilters.ChoiceID(C_FIELD_REGION)));
  end;
  if (FFilters.LastField <> C_FIELD_DATE_FROM) and (FFilters.LastField <> C_FIELD_DATE_TO) and
    (FFilters.LastField <> C_FIELD_CODE) then
    LoadSales(C_NO_ID);
end;

procedure TfrmTicketSales.btnRefreshClick(Sender: TObject);
begin
  if not Busy then
    LoadSales(FGrids[kpSales].CurrentID);
end;

procedure TfrmTicketSales.tbcViewsChange(Sender: TObject);
begin
  ClearPane(kpSales);
  SetupColumns;
  LoadSales(C_NO_ID);
end;

function TfrmTicketSales.SalesFilter: string;
var
  LFilter: TJSONObject;
begin
  LFilter := TJSONObject.Create;
  try
    FFilters.WriteTo(LFilter);
    LFilter.AddPair('Language', TLocalizer.Language);
    if IsPaxView then
      LFilter.AddPair('View', TJSONNumber.Create(C_VIEW_PAXES));
    if View = tvNoShows then
      LFilter.AddPair('NoShow', TJSONNumber.Create(1));
    if View = tvCancelled then
      LFilter.AddPair(C_FIELD_STATUS, TJSONNumber.Create(C_STATUS_CANCELLED))
    else if FIsExplorer then
      LFilter.AddPair(C_FIELD_STATUS, TJSONNumber.Create(C_STATUS_ACTIVE));
    Result := LFilter.ToJSON;
  finally
    LFilter.Free;
  end;
end;

{ ---------- Tablolar ---------- }

function TfrmTicketSales.Items(APane: TTicketPane): TArray<TJSONObject>;
var
  LIndex: Integer;
  LItems: TJSONValue;
begin
  Result := nil;
  LItems := nil;
  if FRows[APane] <> nil then
    LItems := TJsonHelper.Find(FRows[APane], 'items');
  if not (LItems is TJSONArray) then
    Exit;
  for LIndex := 0 to TJSONArray(LItems).Count - 1 do
  begin
    if TJSONArray(LItems).Items[LIndex] is TJSONObject then
      Result := Result + [TJSONObject(TJSONArray(LItems).Items[LIndex])];
  end;
end;

function TfrmTicketSales.CurrentItem(APane: TTicketPane): TJSONObject;
var
  LItem: TJSONObject;
begin
  Result := nil;
  if FGrids[APane].CurrentID = C_NO_ID then
    Exit;
  for LItem in Items(APane) do
  begin
    if TJsonHelper.Int(LItem, KeyField(APane)) = FGrids[APane].CurrentID then
      Result := LItem;
  end;
end;

function TfrmTicketSales.CurrentSaleID: Integer;
begin
  Result := TJsonHelper.Int(CurrentItem(kpSales), C_FIELD_SALE);
end;

function TfrmTicketSales.InTour(AItem: TJSONObject): Boolean;
begin
  Result := (FTourID = C_ALL_TOURS) or (TJsonHelper.Int(AItem, C_FIELD_TOUR) = FTourID);
end;

function TfrmTicketSales.StateText(AItem: TJSONObject): string;
begin
  if TJsonHelper.Int(AItem, C_FIELD_STATUS) = C_STATUS_CANCELLED then
    Result := TLocalizer.Caption(C_CAP_CANCELLED, 'Cancelled')
  else if TJsonHelper.Int(AItem, 'IsSettled') = 1 then
    Result := TLocalizer.Text('TicketSales.Settled', 'Settled')
  else if TJsonHelper.Int(AItem, 'IsDayLocked') = 1 then
    Result := TLocalizer.Caption(C_CAP_LOCKED, 'Locked')
  else
    Result := '';
end;

function TfrmTicketSales.CellText(AItem: TJSONObject; const AColumn: TTicketColumn): string;
begin
  if AColumn.Field = C_FIELD_STATE then
    Result := StateText(AItem)
  else if AColumn.Field = 'Amount' then
    Result := AmountText(AItem, AColumn.Field)
  else if AColumn.Field = C_FIELD_NO_SHOW then
  begin
    Result := '';
    if TJsonHelper.Int(AItem, AColumn.Field) = 1 then
      Result := TLocalizer.Caption(C_CAP_NO_SHOW, 'No Show');
  end
  else
  begin
    Result := TJsonHelper.Str(AItem, AColumn.Field);
    if AColumn.Field.EndsWith('Date') or AColumn.Field.EndsWith('On') then
      Result := LocalDateText(Result);
  end;
end;

procedure TfrmTicketSales.ShowRows(APane: TTicketPane; ASelectID: Integer);
var
  LCells: TArray<string>;
  LColumn: TTicketColumn;
  LItem: TJSONObject;
  LRows: TArray<TRecordRow>;
begin
  LRows := nil;
  for LItem in Items(APane) do
  begin
    if (APane <> kpSales) or InTour(LItem) then
    begin
      LCells := nil;
      for LColumn in FColumns[APane] do
        LCells := LCells + [CellText(LItem, LColumn)];
      LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, KeyField(APane)), LCells)];
    end;
  end;
  FGrids[APane].SetRows(LRows, ASelectID);
  // Seçilecek kayıt yoksa ilk satır seçilir.
  if (FGrids[APane].CurrentID = C_NO_ID) and (Length(LRows) > 0) then
    FGrids[APane].SelectID(LRows[0].ID);
end;

// Turların bilet ve yolcu sayıları okunan satırlardan toplanır; ilk satır hepsidir.
procedure TfrmTicketSales.ShowTours;
var
  LCount: TPair<Integer, Integer>;
  LCounts: TDictionary<Integer, TPair<Integer, Integer>>;
  LItem: TJSONObject;
  LNames: TArray<TPair<Integer, string>>;
  LPax: Integer;
  LRows: TArray<TRecordRow>;
  LSaleID: Integer;
  LSales: TDictionary<Integer, Boolean>;
  LTotal: TPair<Integer, Integer>;
  LTour: TPair<Integer, string>;
  LTourID: Integer;
begin
  LCounts := nil;
  LSales  := TDictionary<Integer, Boolean>.Create;
  try
    LCounts := TDictionary<Integer, TPair<Integer, Integer>>.Create;
    LNames := nil;
    LTotal := TPair<Integer, Integer>.Create(0, 0);
    for LItem in Items(kpSales) do
    begin
      LTourID := TJsonHelper.Int(LItem, C_FIELD_TOUR);
      LPax    := 1;
      if not IsPaxView then
        LPax := TJsonHelper.Int(LItem, 'TotalPax');
      if not LCounts.TryGetValue(LTourID, LCount) then
      begin
        LCount := TPair<Integer, Integer>.Create(0, 0);
        LNames := LNames + [TPair<Integer, string>.Create(LTourID, TJsonHelper.Str(LItem, C_FIELD_TOUR_NAME))];
      end;
      // Yolcu sekmelerinde bilet bir kez sayılır.
      LSaleID := TJsonHelper.Int(LItem, C_FIELD_SALE);
      if not LSales.ContainsKey(LSaleID) then
      begin
        LSales.Add(LSaleID, True);
        Inc(LCount.Key);
        Inc(LTotal.Key);
      end;
      Inc(LCount.Value, LPax);
      Inc(LTotal.Value, LPax);
      LCounts.AddOrSetValue(LTourID, LCount);
    end;
    LRows := [TRecordRow.Create(C_ALL_TOURS, [TLocalizer.Caption(C_CAP_TOTAL, 'Total'), IntToStr(LTotal.Key),
      IntToStr(LTotal.Value)])];
    for LTour in LNames do
      LRows := LRows + [TRecordRow.Create(LTour.Key, [LTour.Value, IntToStr(LCounts[LTour.Key].Key),
        IntToStr(LCounts[LTour.Key].Value)])];
    if (FTourID <> C_ALL_TOURS) and not LCounts.ContainsKey(FTourID) then
      FTourID := C_ALL_TOURS;
    FGrids[kpTours].SetRows(LRows, FTourID);
  finally
    LCounts.Free;
    LSales.Free;
  end;
end;

// "12 | 24 + 3 + 1 | 1.234,00 EUR": iptaller toplanmaz (iptal sekmesi dışında).
procedure TfrmTicketSales.ShowTotals;
var
  LAdult: Integer;
  LAmount: Double;
  LAmounts: TDictionary<string, Double>;
  LChild: Integer;
  LCode: string;
  LInfant: Integer;
  LItem: TJSONObject;
  LText: string;
  LTickets: Integer;
begin
  LAdult   := 0;
  LChild   := 0;
  LInfant  := 0;
  LTickets := 0;
  LAmounts := TDictionary<string, Double>.Create;
  try
    for LItem in Items(kpSales) do
    begin
      if InTour(LItem) and ((View = tvCancelled) or
        (TJsonHelper.Int(LItem, C_FIELD_STATUS) = C_STATUS_ACTIVE)) then
      begin
        Inc(LTickets);
        Inc(LAdult, TJsonHelper.Int(LItem, 'Adult'));
        Inc(LChild, TJsonHelper.Int(LItem, 'Child'));
        Inc(LInfant, TJsonHelper.Int(LItem, 'Infant'));
        LCode := TJsonHelper.Str(LItem, 'CurrencyCode');
        if not LAmounts.TryGetValue(LCode, LAmount) then
          LAmount := 0;
        LAmounts.AddOrSetValue(LCode, LAmount + StrToFloatDef(TJsonHelper.Str(LItem, 'Amount'), 0,
          TFormatSettings.Invariant));
      end;
    end;
    if IsPaxView then
      LText := Format('%s: %d', [TLocalizer.Text('TicketSales.Passengers', 'Passengers'), LTickets])
    else
    begin
      LText := Format('%s: %d | %d + %d + %d', [TLocalizer.Caption(C_CAP_TICKETS, 'Tickets'), LTickets, LAdult, LChild,
        LInfant]);
      for LCode in LAmounts.Keys do
      begin
        if LAmounts[LCode] <> 0 then
          LText := LText + ' | ' + FormatFloat('#,##0.00', LAmounts[LCode]) + ' ' + LCode;
      end;
    end;
  finally
    LAmounts.Free;
  end;
  lblTotals.Caption  := LText;
  lblTotals.Hint     := LText;
  lblTotals.ShowHint := True;
end;

// İptal bilet soluk yazılır.
procedure TfrmTicketSales.CellColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
var
  LItem: TJSONObject;
begin
  if IsPaxView or (View = tvCancelled) then
    Exit;
  for LItem in Items(kpSales) do
  begin
    if (TJsonHelper.Int(LItem, C_FIELD_SALE) = AID) and
      (TJsonHelper.Int(LItem, C_FIELD_STATUS) = C_STATUS_CANCELLED) then
      AText := C_NAV_COLOR_SUBTLE;
  end;
end;

procedure TfrmTicketSales.ClearPane(APane: TTicketPane);
begin
  Inc(FGens[APane]);
  FreeAndNil(FRows[APane]);
  FGrids[APane].SetRows(nil, C_NO_ID);
  if APane = kpSales then
  begin
    ClearPane(kpPaxes);
    ClearPane(kpOther);
  end;
end;

procedure TfrmTicketSales.LoadSales(ASelectID: Integer);
var
  LMessage: string;
begin
  ClearPane(kpSales);
  if FFilters.TryValidate(LMessage) then
    LoadPane(kpSales, C_ENTITY_SALES, SalesFilter, ASelectID)
  else
    ShowInfo(LMessage);
end;

// Seçili biletin yolcuları ve aynı misafirlerin öteki biletleri.
procedure TfrmTicketSales.LoadDetails;
var
  LPaxID: Integer;
  LSale: Integer;
begin
  LPaxID := FGrids[kpPaxes].CurrentID;
  if IsPaxView then
    LPaxID := FGrids[kpSales].CurrentID;
  ClearPane(kpPaxes);
  ClearPane(kpOther);
  LSale := CurrentSaleID;
  if LSale = C_NO_ID then
    Exit;
  LoadPane(kpPaxes, C_ENTITY_PAXES, Format('{"Language":"%s","TicketSaleID":%d}', [TLocalizer.Language, LSale]),
    LPaxID);
  LoadPane(kpOther, C_ENTITY_SALES, Format('{"Language":"%s","View":%d,"TicketSaleID":%d}', [TLocalizer.Language,
    C_VIEW_OTHER, LSale]), C_NO_ID);
end;

procedure TfrmTicketSales.LoadPane(APane: TTicketPane; const AEntity: string; const AFilterJson: string;
  ASelectID: Integer);
var
  LClient: THVApiClient;
  LEntity: string;
  LFilterJson: string;
  LGen: Integer;
  LPane: TTicketPane;
  LSelectID: Integer;
  LSelf: TfrmTicketSales;
begin
  LClient     := TAppContext.Client;
  LEntity     := AEntity;
  LFilterJson := AFilterJson;
  LGen        := FGens[APane];
  LPane       := APane;
  LSelectID   := ASelectID;
  LSelf       := Self;
  ShowInfo(TLocalizer.Caption(C_CAP_LOADING, 'Loading...'));
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(LEntity, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.PaneLoaded(LPane, LGen, AJson, AError, LSelectID);
    end);
end;

procedure TfrmTicketSales.PaneLoaded(APane: TTicketPane; AGen: Integer; const AJson: string; const AError: string;
  ASelectID: Integer);
var
  LRoot: TJSONValue;
begin
  // Bu arada başka bir bilet ya da süzgeç seçildiyse yanıt atılır.
  if AGen <> FGens[APane] then
    Exit;
  if AError <> '' then
  begin
    ShowInfo(AError);
    Exit;
  end;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  if LRoot is TJSONObject then
  begin
    FreeAndNil(FRows[APane]);
    FRows[APane] := TJSONObject(LRoot);
  end
  else
    LRoot.Free;
  if (APane = kpSales) and FIsExplorer then
    ShowTours;
  ShowRows(APane, ASelectID);
  if not Busy then
    ShowInfo('');
  if APane = kpSales then
  begin
    ShowTotals;
    LoadDetails;
  end;
  UpdateButtons;
end;

procedure TfrmTicketSales.GridSelect(Sender: TObject);
begin
  if Sender = FGrids[kpTours] then
  begin
    FTourID := FGrids[kpTours].CurrentID;
    ShowRows(kpSales, C_NO_ID);
    ShowTotals;
    LoadDetails;
  end
  else if Sender = FGrids[kpSales] then
    LoadDetails;
  UpdateButtons;
end;

{ ---------- Bilet ---------- }

procedure TfrmTicketSales.btnTicketClick(Sender: TObject);
var
  LID: Integer;
  LItem: TJSONObject;
  LSource: Integer;
begin
  if Busy then
    Exit;
  LItem   := nil;
  LSource := C_NO_ID;
  if Sender <> btnNew then
    LItem := CurrentItem(kpSales);
  if Sender = btnSameClients then
    LSource := CurrentSaleID;
  LID := TfrmTicketEdit.Execute(FChoices, LItem, LSource);
  if LID <> C_NO_ID then
    LoadSales(LID);
end;

procedure TfrmTicketSales.SaveRecord(const AEntity: string; AID: Integer; const ADataJson: string);
var
  LClient: THVApiClient;
  LDataJson: string;
  LEntity: string;
  LID: Integer;
  LSelf: TfrmTicketSales;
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
        LSelf.LoadSales(LSelf.FGrids[kpSales].CurrentID);
    end);
end;

procedure TfrmTicketSales.DeleteRecord(const AEntity: string; AID: Integer);
var
  LClient: THVApiClient;
  LEntity: string;
  LID: Integer;
  LSelf: TfrmTicketSales;
begin
  LClient := TAppContext.Client;
  LEntity := AEntity;
  LID     := AID;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      LClient.EntityDelete(LEntity, LID);
      Result := '';
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.ShowInfo(AError)
      else
        LSelf.LoadSales(LSelf.FGrids[kpSales].CurrentID);
    end);
end;

// Yalnızca verilen alan ve okunan sürüm gider.
function FlagJson(AItem: TJSONObject; const AField: string): string;
begin
  Result := Format('{"%s":1,"%s":%s}', [AField, C_FIELD_VERSION, TJsonHelper.Str(AItem, C_FIELD_VERSION)]);
end;

procedure TfrmTicketSales.btnRecalculateClick(Sender: TObject);
begin
  if btnRecalculate.Enabled then
    SaveRecord(C_ENTITY_SALES, CurrentSaleID, FlagJson(CurrentItem(kpSales), 'Recalculate'));
end;

procedure TfrmTicketSales.btnSetActiveClick(Sender: TObject);
begin
  // Status 1: geçerli
  if btnSetActive.Enabled then
    SaveRecord(C_ENTITY_SALES, CurrentSaleID, FlagJson(CurrentItem(kpSales), C_FIELD_STATUS));
end;

// İptal nedeni zorunludur (sunucu denetler).
procedure TfrmTicketSales.btnCancelTicketClick(Sender: TObject);
var
  LItem: TJSONObject;
  LSetup: TContractRowSetup;
begin
  LItem := CurrentItem(kpSales);
  if not btnCancelTicket.Enabled or (LItem = nil) then
    Exit;
  LSetup           := Default(TContractRowSetup);
  LSetup.Title     := btnCancelTicket.Caption + ' | ' + TJsonHelper.Str(LItem, C_FIELD_CODE);
  LSetup.Entity    := C_ENTITY_SALES;
  LSetup.EntryOpen := True;
  LSetup.ID        := CurrentSaleID;
  LSetup.Extra     := Format('{"%s":%d}', [C_FIELD_STATUS, C_STATUS_CANCELLED]);
  LSetup.Values    := Format('{"%s":%s}', [C_FIELD_VERSION, TJsonHelper.Str(LItem, C_FIELD_VERSION)]);
  LSetup.Fields    := [TContractRowField.Create('CancelNote',
    TLocalizer.Text('TicketSales.CancelReason', 'Cancellation Reason'), fkText, C_WIDTH_NOTE, C_MAX_CANCEL_NOTE)];
  if TfrmContractRow.Execute(LSetup) <> C_NO_ID then
    LoadSales(LSetup.ID);
end;

procedure TfrmTicketSales.btnSetFreeClick(Sender: TObject);
begin
  if btnSetFree.Enabled and TfrmMessage.Confirm(C_MESSAGE_SET_FREE, C_CONFIRM_NO,
    TLocalizer.Message(C_MESSAGE_SET_FREE, 'The sale will be deleted and the ticket can be sold again. Continue?')) then
    DeleteRecord(C_ENTITY_SALES, CurrentSaleID);
end;

procedure TfrmTicketSales.btnExcelClick(Sender: TObject);
var
  LCells: TArray<string>;
  LColumn: TTicketColumn;
  LFileName: string;
  LItem: TJSONObject;
  LNumbers: TArray<Integer>;
  LRows: TArray<TArray<string>>;
  LTitles: TArray<string>;
begin
  LFileName := TListExport.AskFileName(lblTitle.Caption);
  if LFileName = '' then
    Exit;
  LNumbers := nil;
  LRows    := nil;
  LTitles  := nil;
  for LColumn in FColumns[kpSales] do
  begin
    if LColumn.IsNumber then
      LNumbers := LNumbers + [Length(LTitles)];
    LTitles := LTitles + [LColumn.Title];
  end;
  for LItem in Items(kpSales) do
  begin
    if InTour(LItem) then
    begin
      LCells := nil;
      for LColumn in FColumns[kpSales] do
      begin
        // Tutar sunucudan geldiği gibi (sayı olarak) yazılır.
        if LColumn.IsNumber then
          LCells := LCells + [TJsonHelper.Str(LItem, LColumn.Field)]
        else
          LCells := LCells + [CellText(LItem, LColumn)];
      end;
      LRows := LRows + [LCells];
    end;
  end;
  try
    TListExport.ToXlsx(LFileName, LTitles, LRows, LNumbers);
    ShowInfo(Format(TLocalizer.Text('EntityList.Exported', '%d record(s) exported'), [Length(LRows)]));
  except
    on E: Exception do
    begin
      TClientLog.Error('Ticket export failed: ' + E.Message);
      ShowInfo(E.Message);
    end;
  end;
end;

{ ---------- Yolcular ---------- }

procedure TfrmTicketSales.btnPaxClick(Sender: TObject);
var
  LItem: TJSONObject;
  LSale: Integer;
  LSetup: TContractRowSetup;
begin
  if Busy then
    Exit;
  LItem := nil;
  LSale := CurrentSaleID;
  if Sender = btnPaxEdit then
    LItem := CurrentItem(kpPaxes);
  LSetup             := Default(TContractRowSetup);
  LSetup.Title       := TLocalizer.Text('TicketSales.Passenger', 'Passenger');
  LSetup.Entity      := C_ENTITY_PAXES;
  LSetup.EntryOpen   := True;
  LSetup.ParentField := C_FIELD_SALE;
  LSetup.ParentID    := LSale;
  LSetup.Values      := '{}';
  LSetup.Fields := [
    TContractRowField.Create('FullName', TLocalizer.Caption(C_CAP_CLIENT, 'Client Name'), fkText, C_WIDTH_FIELD,
      C_MAX_NAME),
    TContractRowField.CreateChoice('TitleID', TLocalizer.Caption(C_CAP_TITLE, 'Title'), C_WIDTH_MEDIUM,
      FChoices.Choices('Title')),
    TContractRowField.Create('BirthDate', TLocalizer.Caption(C_CAP_BIRTH_DATE, 'Birth Date'), fkDate,
      C_WIDTH_MEDIUM),
    TContractRowField.Create('Age', TLocalizer.Caption(C_CAP_AGE, 'Age'), fkInteger, C_WIDTH_SHORT),
    TContractRowField.CreateChoice('LanguageID', TLocalizer.Caption(C_CAP_LANGUAGE, 'Language'), C_WIDTH_FILTER,
      FChoices.Choices('Language', '-')),
    TContractRowField.CreateChoice('NationalityID', TLocalizer.Caption(C_CAP_NATIONALITY, 'Nationality'),
      C_WIDTH_FILTER, FChoices.Choices('Nationality', '-')),
    TContractRowField.Create('Voucher', TLocalizer.Caption(C_CAP_VOUCHER, 'Voucher'), fkText, C_WIDTH_FILTER,
      C_MAX_VOUCHER),
    TContractRowField.Create('Phone', TLocalizer.Caption(C_CAP_PHONE, 'Phone'), fkText, C_WIDTH_FILTER, C_MAX_PHONE),
    TContractRowField.Create('Email', TLocalizer.Caption(C_CAP_EMAIL, 'E-Mail'), fkText, C_WIDTH_FIELD,
      C_MAX_EMAIL)];
  if LItem <> nil then
  begin
    LSetup.ID     := TJsonHelper.Int(LItem, C_FIELD_PAX);
    LSetup.Values := LItem.ToJSON;
  end
  else
    LSetup.Title := LSetup.Title + ' | ' + TLocalizer.Caption(C_CAP_NEW, 'New');
  // Yolcu değişince biletin sayıları ve tutarı da değişebilir.
  if TfrmContractRow.Execute(LSetup) <> C_NO_ID then
    LoadSales(LSale);
end;

procedure TfrmTicketSales.btnPaxDeleteClick(Sender: TObject);
begin
  if btnPaxDelete.Enabled and TfrmMessage.Confirm(C_MESSAGE_CONFIRM_DELETE, C_CONFIRM_NO,
    TLocalizer.Message(C_MESSAGE_CONFIRM_DELETE, 'Delete this record?')) then
    DeleteRecord(C_ENTITY_PAXES, FGrids[kpPaxes].CurrentID);
end;

procedure TfrmTicketSales.btnNoShowClick(Sender: TObject);
var
  LItem: TJSONObject;
  LSetup: TContractRowSetup;
begin
  LItem := CurrentItem(kpPaxes);
  if not btnNoShow.Enabled or (LItem = nil) then
    Exit;
  LSetup           := Default(TContractRowSetup);
  LSetup.Title     := TLocalizer.Caption(C_CAP_NO_SHOW, 'No Show') + ' | ' + TJsonHelper.Str(LItem, 'FullName');
  LSetup.Entity    := C_ENTITY_PAXES;
  LSetup.EntryOpen := True;
  LSetup.ID        := TJsonHelper.Int(LItem, C_FIELD_PAX);
  LSetup.Values    := Format('{"%s":1,"%s":0,"%s":%s}', [C_FIELD_NO_SHOW, C_FIELD_ALL_PAXES, C_FIELD_VERSION,
    TJsonHelper.Str(LItem, C_FIELD_VERSION)]);
  LSetup.Fields := [
    TContractRowField.CreateChoice(C_FIELD_NO_SHOW, TLocalizer.Caption(C_CAP_STATUS, 'Status'), C_WIDTH_FILTER,
      [TFieldChoice.Create(1, TLocalizer.Caption(C_CAP_NO_SHOW, 'No Show')),
      TFieldChoice.Create(0, TLocalizer.Caption(C_CAP_CHECKED_IN, 'Checked In'))]),
    TContractRowField.CreateChoice(C_FIELD_ALL_PAXES, TLocalizer.Text('TicketSales.Passengers', 'Passengers'),
      C_WIDTH_FILTER, [TFieldChoice.Create(0, TLocalizer.Text('TicketSales.Passenger', 'Passenger')),
      TFieldChoice.Create(1, TLocalizer.Text('TicketSales.WholeTicket', 'Whole Ticket'))]),
    TContractRowField.Create('NoShowNote', TLocalizer.Caption(C_CAP_NOTE, 'Note'), fkText, C_WIDTH_NOTE,
      C_MAX_NOTE)];
  if TfrmContractRow.Execute(LSetup) = C_NO_ID then
    Exit;
  // Yolcu sekmelerinde satırın kendisi değişir, bilet listesinde yalnızca yolcular.
  if IsPaxView then
    LoadSales(FGrids[kpSales].CurrentID)
  else
    LoadDetails;
end;

end.
