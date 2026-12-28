unit fBookings;

interface

uses
  System.Classes,
  System.Generics.Collections,
  System.JSON,
  System.SysUtils,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.Graphics,
  Vcl.Grids,
  Vcl.StdCtrls,
  uBookingDocument,
  uBookingTexts,
  uFieldPanel,
  uRecordGrid,
  uStatePanel,
  uViewState;

type
  /// Rezervasyonlar (form 10292 Reservations, 10293 Reservation Monitor, 10294 Reservation Entry; Sql\131, 132). Satır
  /// başına bir oda. Süzgeçte en az biri olmalıdır: iki ucu verilmiş tarih aralığı, voucher'ın ilk üç harfi, misafir
  /// adının ilk iki harfi ya da rezervasyon numarası; yoksa sunucuya gidilmez. Voucher ya da numara yazılınca tarihe
  /// bakılmaz. Satıra çift tıklamak (Enter) kartı, New yeni kayıt penceresini açar (fBooking, fBookingEdit).
  ///   - Reservations bugünün girişleriyle, Reservation Entry bugünün satışlarıyla açılır.
  ///   - Reservation Monitor önümüzdeki bir haftanın girişleriyle açılır; satırlar ilk kolondan (ya da boşluk
  ///     tuşuyla) işaretlenir, başlığa tıklamak hepsini seçer. İşlem seçilen odalara uygulanır (fBookingAction).
  ///     Kesinleştirme rezervasyonun bütün odalarınadır. İşleme uymayan satır (ör. kilitlenecek iptal oda) atlanır.
  /// Hotel Confirmation, otel teyitlerinin iş listesini açar (fBookingConfirmations).
  /// Kayıt girişi geçişe kadar eski sistemdedir ('BookingEntryOpen'): o zamana kadar bütün işlemler kapalıdır.
  /// Tag = FormID.
  TfrmBookings = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    btnConfirmations: TButton;
    btnNew: TButton;
    btnOpen: TButton;
    btnRefresh: TButton;
    pnlActions: TPanel;
    lblSelected: TLabel;
    btnConfirm: TButton;
    btnCancelBooking: TButton;
    btnReopen: TButton;
    btnRecalculate: TButton;
    btnLock: TButton;
    btnUnlock: TButton;
    grdList: TDrawGrid;
    pnlPager: TPanel;
    lblCount: TLabel;
    btnPrevious: TButton;
    btnNext: TButton;
    tmrSearch: TTimer;
    procedure btnActionClick(Sender: TObject);
    procedure btnConfirmationsClick(Sender: TObject);
    procedure btnNewClick(Sender: TObject);
    procedure btnNextClick(Sender: TObject);
    procedure btnOpenClick(Sender: TObject);
    procedure btnPreviousClick(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure grdListDblClick(Sender: TObject);
    procedure grdListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure grdListMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure tmrSearchTimer(Sender: TObject);
  strict private
    type
      TListRow = record
        BookingID: Integer;
        BookingRoomID: Integer;
        RowVersion: Int64;
        Status: Integer;
        BookingStatus: Integer;
        IsLocked: Boolean;
        IsChecked: Boolean;
        Title: string;
        Cells: TArray<string>;
      end;
    var
      FChoices: TBookingChoices;
      FFilter: TFieldPanel;
      FIsMonitor: Boolean;
      FListGrid: TRecordGrid;
      FListState: TStatePanel;
      FPage: Integer;
      FPending: Integer;
      FRecordType: Integer;
      FRows: TArray<TListRow>;
      FTotal: Integer;
    procedure BuildFilter;
    procedure BuildGrid;
    function CanChange: Boolean;
    procedure CellColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
    procedure ChoicesLoaded(const AJson: string; const AError: string; AState: TViewState);
    procedure FillChoices;
    procedure FilterChanged(Sender: TObject);
    function FilterJson: string;
    function FitsAction(const ARow: TListRow; AKind: TBookingActionKind): Boolean;
    function HasSelector: Boolean;
    procedure ListLoaded(const AJson: string; const AError: string; AState: TViewState);
    procedure LoadChoices;
    procedure LoadList;
    procedure OpenCurrent;
    procedure ReadRows(ARoot: TJSONValue);
    procedure RetryList(Sender: TObject);
    procedure RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string, TViewState>);
    procedure SetDefaultDates;
    procedure SetPending(ADelta: Integer);
    procedure Setup(AFormID: Integer; ARecordType: Integer; const ATitle: string);
    procedure ShowRows;
    procedure SizeHeader;
    function Targets(AKind: TBookingActionKind): TArray<TBookingTarget>;
    procedure ToggleAll;
    procedure ToggleRow(AIndex: Integer);
    procedure UpdateButtons;
  strict private
    // Açık formlar: arka plandaki isteğin sonucu, form bu arada serbest kaldıysa uygulanmaz.
    class var FLive: TList<TfrmBookings>;
    class constructor CreateLive;
    class destructor DestroyLive;
    class function IsLive(AForm: TfrmBookings): Boolean; static;
  public
    /// Sayfa bu ekranda açılıyor mu: bookings tablosunun sayfaları (10292, 10293, 10294).
    class function Supports(const AEntity: string): Boolean; static;
    /// Ekranı AParent içine gömülü açar; ARecordType sayfanın türüdür (0 liste, 1 izleme, 2 giriş). Dönen formun
    /// sahibi AParent'tır; çağıran, Busy True iken formu serbest bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; AFormID: Integer; ARecordType: Integer;
      const ATitle: string): TfrmBookings; static;
    procedure AfterConstruction; override;
    destructor Destroy; override;
    /// Sunucudan yanıt bekleniyor.
    function Busy: Boolean;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows,
  System.Math,
  System.Types,
  fBooking,
  fBookingAction,
  fBookingConfirmations,
  fBookingEdit,
  uApiClient,
  uAppContext,
  uAppTheme,
  uBookingUi,
  uJsonHelper,
  uLocalizer,
  uNavPane,
  uShortcuts,
  uUserGrants;

const
  // Sayfa türleri ([system].[EntityFormID])
  C_TYPE_MONITOR       = 1;
  C_TYPE_ENTRY         = 2;
  C_MONITOR_DAYS       = 7;
  C_NO_ID              = 0;
  C_FLAG_ON            = 1;
  C_FIRST_PAGE         = 1;
  C_PAGE_SIZE          = 100;
  C_FIXED_ROWS         = 1;
  C_MIN_VOUCHER        = 3;    // Sql\131 GetBookingsList
  C_MIN_GUEST          = 2;
  C_VOUCHER_LENGTH     = 40;
  C_GUEST_LENGTH       = 80;
  C_ISO_DATE           = 'yyyy-mm-dd';
  C_MARK_ON            = #$2611;
  C_MARK_OFF           = #$2610;
  C_MARK_WIDTH         = 32;
  C_BASE_PPI           = 96;
  C_TITLE_WIDTH        = 300;
  C_HEADER_GAP         = 10;
  // Tarih süzgecinin türü; sunucunun süzgeç adlarının başı DateName'dedir.
  C_DATE_ARRIVAL       = 1;
  C_DATE_DEPARTURE     = 2;
  C_DATE_STAY          = 3;
  C_DATE_SOLD          = 4;
  C_FILTER_DATE_KIND   = 'DateKind';
  C_FILTER_DATE_FROM   = 'DateFrom';
  C_FILTER_DATE_TO     = 'DateTo';
  C_FILTER_VOUCHER     = 'Voucher';
  C_FILTER_GUEST       = 'GuestName';
  C_FILTER_BOOKING     = 'BookingID';
  C_FILTER_OPERATOR    = 'OperatorID';
  C_FILTER_HOTEL       = 'HotelID';
  C_FILTER_STATUS      = 'Status';
  C_FILTER_LOCKED      = 'IsLocked';

  C_CAP_ALL            = 10155;   // All (Hepsi)
  C_CAP_ARRIVAL_DATE   = 10147;   // Arrival Date
  C_CAP_BOARD          = 10672;   // Board
  C_CAP_BUYING         = 11857;   // Buying Price
  C_CAP_DATE           = 10741;   // Date
  C_CAP_DEPARTURE_DATE = 10148;   // Departure Date
  C_CAP_GUEST_NAME     = 12468;   // Guest Name
  C_CAP_HOTEL          = 10740;   // Hotel
  C_CAP_LOCKED         = 18219;   // Locked
  C_CAP_MARKET         = 10549;   // Market
  C_CAP_NEXT           = 10189;   // Next
  C_CAP_NIGHTS         = 24014;   // Nights
  C_CAP_OPERATOR       = 10035;   // Tour Operator
  C_CAP_PREVIOUS       = 10191;   // Previous
  C_CAP_RESERVATION    = 10129;   // Reservation
  C_CAP_ROOM           = 10691;   // Room
  C_CAP_SALES_DATE     = 11081;   // Sales Date
  C_CAP_SELECTED       = 11791;   // Selected
  C_CAP_SELLING        = 11856;   // Selling Price
  C_CAP_SHOW           = 13012;   // Show
  C_CAP_STATUS         = 10306;   // Status
  C_CAP_VOUCHER        = 10096;   // Voucher

function DateName(AKind: Integer): string;
begin
  case AKind of
    C_DATE_DEPARTURE: Result := 'Departure';
    C_DATE_STAY:      Result := 'Stay';
    C_DATE_SOLD:      Result := 'Sold';
  else
    Result := 'Arrival';
  end;
end;

{ TfrmBookings }

class constructor TfrmBookings.CreateLive;
begin
  FLive := TList<TfrmBookings>.Create;
end;

class destructor TfrmBookings.DestroyLive;
begin
  FreeAndNil(FLive);
end;

class function TfrmBookings.IsLive(AForm: TfrmBookings): Boolean;
begin
  Result := (FLive <> nil) and FLive.Contains(AForm);
end;

procedure TfrmBookings.AfterConstruction;
begin
  inherited;
  if FLive <> nil then
    FLive.Add(Self);
end;

destructor TfrmBookings.Destroy;
begin
  if FLive <> nil then
    FLive.Remove(Self);
  OnResize := nil;
  // DFM okunamadan çıkılmışsa kontroller nil olabilir.
  if tmrSearch <> nil then
    tmrSearch.Enabled := False;
  inherited;
end;

class function TfrmBookings.Supports(const AEntity: string): Boolean;
begin
  Result := SameText(AEntity, C_ENTITY_BOOKINGS);
end;

class function TfrmBookings.CreateEmbedded(AParent: TWinControl; AFormID: Integer; ARecordType: Integer;
  const ATitle: string): TfrmBookings;
begin
  Result := TfrmBookings.Create(AParent);
  try
    Result.BorderStyle := bsNone;
    Result.Parent      := AParent;
    Result.Align       := alClient;
    Result.Setup(AFormID, ARecordType, ATitle);
    Result.Visible := True;
  except
    Result.Free;
    raise;
  end;
end;

function TfrmBookings.Busy: Boolean;
begin
  Result := FPending > 0;
end;

procedure TfrmBookings.Setup(AFormID: Integer; ARecordType: Integer; const ATitle: string);
begin
  Tag         := AFormID;
  FRecordType := ARecordType;
  FIsMonitor  := ARecordType = C_TYPE_MONITOR;
  FPage       := C_FIRST_PAGE;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlActions, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlPager, C_NAV_COLOR_CONTENT);
  lblTitle.Caption         := ATitle;
  lblInfo.Font.Color       := C_NAV_COLOR_SUBTLE;
  lblCount.Font.Color      := C_NAV_COLOR_SUBTLE;
  lblSelected.Font.Color   := C_NAV_COLOR_SUBTLE;
  btnOpen.Caption          := TLocalizer.Caption(C_CAP_SHOW, 'Show');
  btnPrevious.Hint         := TLocalizer.Caption(C_CAP_PREVIOUS, 'Previous');
  btnNext.Hint             := TLocalizer.Caption(C_CAP_NEXT, 'Next');
  btnConfirm.Tag           := Ord(baConfirm);
  btnCancelBooking.Tag     := Ord(baCancel);
  btnReopen.Tag            := Ord(baReopen);
  btnRecalculate.Tag       := Ord(baRecalculate);
  btnLock.Tag              := Ord(baLock);
  btnUnlock.Tag            := Ord(baUnlock);
  btnConfirm.Caption       := TfrmBookingAction.TitleOf(baConfirm);
  btnCancelBooking.Caption := TfrmBookingAction.TitleOf(baCancel);
  btnReopen.Caption        := TfrmBookingAction.TitleOf(baReopen);
  btnRecalculate.Caption   := TfrmBookingAction.TitleOf(baRecalculate);
  btnLock.Caption          := TfrmBookingAction.TitleOf(baLock);
  btnUnlock.Caption        := TfrmBookingAction.TitleOf(baUnlock);
  pnlActions.Visible       := FIsMonitor and TUserGrants.Can(C_FORM_BOOKING_ENTRY, gaUpdate);
  btnConfirmations.Visible := TUserGrants.Can(C_FORM_BOOKINGS, gaRead);
  btnNew.Visible           := TUserGrants.Can(C_FORM_BOOKING_ENTRY, gaCreate);
  btnOpen.Visible          := TUserGrants.Can(C_FORM_BOOKING_ENTRY, gaRead);
  BuildFilter;
  BuildGrid;
  FListState := TStatePanel.CreateOver(grdList, RetryList);
  TShortcuts.Bind(Self, scRefresh, btnRefresh);
  TShortcuts.Bind(Self, scNew, btnNew);
  UpdateButtons;
  LoadChoices;
end;

procedure TfrmBookings.BuildFilter;
begin
  HandleNeeded;
  FFilter          := TFieldPanel.CreateIn(Self, Self, alTop, FilterChanged);
  FFilter.TabOrder := 1;
  FFilter.Add(C_FILTER_DATE_KIND, TLocalizer.Caption(C_CAP_DATE, 'Date'), fkChoice, 120);
  FFilter.Add(C_FILTER_DATE_FROM, TLocalizer.Text('Bookings.DateFrom', 'From'), fkDate, 96);
  FFilter.Add(C_FILTER_DATE_TO, TLocalizer.Text('Bookings.DateTo', 'To'), fkDate, 96);
  FFilter.Add(C_FILTER_VOUCHER, TLocalizer.Caption(C_CAP_VOUCHER, 'Voucher'), fkText, 130, C_VOUCHER_LENGTH);
  FFilter.Add(C_FILTER_GUEST, TLocalizer.Caption(C_CAP_GUEST_NAME, 'Guest Name'), fkText, 150, C_GUEST_LENGTH);
  FFilter.Add(C_FILTER_BOOKING, TLocalizer.Caption(C_CAP_RESERVATION, 'Reservation'), fkInteger, 96);
  FFilter.Add(C_FILTER_OPERATOR, TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'), fkChoice, 170);
  FFilter.Add(C_FILTER_HOTEL, TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'), fkChoice, 220);
  FFilter.Add(C_FILTER_STATUS, TLocalizer.Caption(C_CAP_STATUS, 'Status'), fkChoice, 110);
  FFilter.Add(C_FILTER_LOCKED, TLocalizer.Caption(C_CAP_LOCKED, 'Locked'), fkChoice, 90);
  FFilter.SetChoices(C_FILTER_DATE_KIND, [
    TFieldChoice.Create(C_DATE_ARRIVAL, TLocalizer.Caption(C_CAP_ARRIVAL_DATE, 'Arrival Date')),
    TFieldChoice.Create(C_DATE_DEPARTURE, TLocalizer.Caption(C_CAP_DEPARTURE_DATE, 'Departure Date')),
    TFieldChoice.Create(C_DATE_STAY, TLocalizer.Text('Bookings.InHouse', 'In House')),
    TFieldChoice.Create(C_DATE_SOLD, TLocalizer.Caption(C_CAP_SALES_DATE, 'Sales Date'))]);
  FFilter.SetChoices(C_FILTER_STATUS, TBookingUi.StatusChoices([C_STATUS_CONFIRMED, C_STATUS_REQUEST,
    C_STATUS_OPTION, C_STATUS_CANCELLED, C_STATUS_TEST], TLocalizer.Caption(C_CAP_ALL, 'All')));
  FFilter.SetChoices(C_FILTER_LOCKED, [TFieldChoice.Create(C_NO_ID, TLocalizer.Caption(C_CAP_ALL, 'All')),
    TFieldChoice.Create(C_FLAG_ON, TLocalizer.Caption(C_CAP_LOCKED, 'Locked'))]);
  FFilter.SetChoiceID(C_FILTER_STATUS, C_NO_ID);
  FFilter.SetChoiceID(C_FILTER_LOCKED, C_NO_ID);
  SetDefaultDates;
  FFilter.Arrange;
end;

procedure TfrmBookings.SetDefaultDates;
var
  LTo: TDate;
begin
  LTo := Date;
  if FIsMonitor then
    LTo := Date + C_MONITOR_DAYS;
  if FRecordType = C_TYPE_ENTRY then
    FFilter.SetChoiceID(C_FILTER_DATE_KIND, C_DATE_SOLD)
  else
    FFilter.SetChoiceID(C_FILTER_DATE_KIND, C_DATE_ARRIVAL);
  FFilter.SetDate(C_FILTER_DATE_FROM, FormatDateTime(C_ISO_DATE, Date));
  FFilter.SetDate(C_FILTER_DATE_TO, FormatDateTime(C_ISO_DATE, LTo));
end;

procedure TfrmBookings.BuildGrid;
var
  LTitles: TArray<string>;
  LWidths: TArray<Integer>;
begin
  LTitles := [TLocalizer.Caption(C_CAP_RESERVATION, 'Reservation'), TLocalizer.Caption(C_CAP_VOUCHER, 'Voucher'),
    TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'), TLocalizer.Caption(C_CAP_SALES_DATE, 'Sales Date'),
    TLocalizer.Caption(C_CAP_ARRIVAL_DATE, 'Arrival Date'),
    TLocalizer.Caption(C_CAP_DEPARTURE_DATE, 'Departure Date'), TLocalizer.Caption(C_CAP_NIGHTS, 'Nights'),
    TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'), TLocalizer.Caption(C_CAP_ROOM, 'Room'),
    TLocalizer.Caption(C_CAP_BOARD, 'Board'), TLocalizer.Text('Bookings.Pax', 'Pax'),
    TLocalizer.Caption(C_CAP_GUEST_NAME, 'Guest Name'), TLocalizer.Caption(C_CAP_MARKET, 'Market'),
    TLocalizer.Caption(C_CAP_STATUS, 'Status'), TLocalizer.Caption(C_CAP_SELLING, 'Selling Price'),
    TLocalizer.Caption(C_CAP_BUYING, 'Buying Price'), TLocalizer.Caption(C_CAP_LOCKED, 'Locked')];
  LWidths := [84, 110, 80, 84, 84, 84, 48, 0, 130, 56, 52, 160, 60, 80, 112, 112, 60];
  if FIsMonitor then
    FListGrid := TRecordGrid.CreateFor(grdList, TArray<string>.Create(C_MARK_OFF) + LTitles,
      TArray<Integer>.Create(C_MARK_WIDTH) + LWidths, [1, 7, 15, 16])
  else
    FListGrid := TRecordGrid.CreateFor(grdList, LTitles, LWidths, [0, 6, 14, 15]);
  FListGrid.OnCellColor := CellColor;
end;

// İptal edilmiş oda soluk yazılır.
procedure TfrmBookings.CellColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
begin
  if (AID > C_NO_ID) and (AID <= Length(FRows)) and (FRows[AID - 1].Status = C_STATUS_CANCELLED) then
    AText := C_NAV_COLOR_SUBTLE;
end;

// Başlık, ilk düğmeye kadar olan yere sığar; dar pencerede önce açıklama, sonra başlık kısalır.
procedure TfrmBookings.SizeHeader;
var
  LGap: Integer;
  LRight: Integer;
begin
  LGap           := MulDiv(C_HEADER_GAP, CurrentPPI, C_BASE_PPI);
  LRight         := btnConfirmations.Left - LGap;
  lblTitle.Width := Max(0, Min(MulDiv(C_TITLE_WIDTH, CurrentPPI, C_BASE_PPI), LRight - lblTitle.Left));
  lblInfo.Left   := lblTitle.Left + lblTitle.Width + LGap;
  lblInfo.Width  := Max(0, LRight - lblInfo.Left);
end;

procedure TfrmBookings.FormResize(Sender: TObject);
begin
  SizeHeader;
  TBookingUi.WrapRow(pnlActions, [btnConfirm, btnCancelBooking, btnReopen, btnRecalculate, btnLock, btnUnlock,
    lblSelected]);
  if FListGrid <> nil then
    FListGrid.SizeColumns;
  if FListState <> nil then
    FListState.FitToHost;
end;

procedure TfrmBookings.SetPending(ADelta: Integer);
begin
  FPending := Max(0, FPending + ADelta);
  UpdateButtons;
end;

procedure TfrmBookings.RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string, TViewState>);
var
  LSelf: TfrmBookings;
begin
  LSelf := Self;
  SetPending(1);
  TBookingUi.Run(AWork,
    procedure(const AResult: string; const AError: string; AState: TViewState)
    begin
      // Form yanıt beklenirken serbest kaldıysa sonuç atılır.
      if IsLive(LSelf) then
      begin
        LSelf.SetPending(-1);
        ADone(AResult, AError, AState);
      end;
    end);
end;

procedure TfrmBookings.LoadChoices;
var
  LClient: THVApiClient;
  LFilterJson: string;
  LSelf: TfrmBookings;
begin
  LFilterJson := TBookingUi.ChoicesFilter(C_NO_ID);
  LClient     := TAppContext.Client;
  LSelf       := Self;
  FListState.ShowState(vsLoading);
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_BOOKING_CHOICES, LFilterJson);
    end,
    procedure(AJson: string; AError: string; AState: TViewState)
    begin
      LSelf.ChoicesLoaded(AJson, AError, AState);
    end);
end;

procedure TfrmBookings.ChoicesLoaded(const AJson: string; const AError: string; AState: TViewState);
begin
  if AError <> '' then
    FListState.ShowError(AState, AError)
  else
  begin
    FChoices := TBookingChoices.FromJson(AJson);
    FillChoices;
    if not FChoices.IsEntryOpen then
      lblInfo.Caption := TLocalizer.Text('Bookings.ViewOnly',
        'Reservations are still entered in the old system. This screen is view only.');
    lblInfo.Hint := lblInfo.Caption;
    UpdateButtons;
    LoadList;
  end;
end;

procedure TfrmBookings.FillChoices;
var
  LAll: string;
begin
  LAll := TLocalizer.Caption(C_CAP_ALL, 'All');
  FFilter.SetChoices(C_FILTER_OPERATOR, TBookingUi.FieldChoices(FChoices, C_KIND_OPERATOR, True, LAll));
  FFilter.SetChoices(C_FILTER_HOTEL, TBookingUi.FieldChoices(FChoices, C_KIND_HOTEL, False, LAll));
end;

procedure TfrmBookings.FilterChanged(Sender: TObject);
begin
  // Yazılırken her tuşta istek gitmesin: kısa bir beklemeden sonra okunur.
  tmrSearch.Enabled := False;
  tmrSearch.Enabled := True;
end;

procedure TfrmBookings.tmrSearchTimer(Sender: TObject);
begin
  if Busy then
    Exit;   // sunucu beklenirken zamanlayıcı açık kalır, sonra yeniden dener
  tmrSearch.Enabled := False;
  FPage := C_FIRST_PAGE;
  RetryList(Sender);
end;

procedure TfrmBookings.RetryList(Sender: TObject);
begin
  if Length(FChoices.Items) = 0 then
    LoadChoices
  else
    LoadList;
end;

// Sunucunun aradığı süzgeçlerden biri verildi mi (Sql\131)?
function TfrmBookings.HasSelector: Boolean;
begin
  Result := (StrToIntDef(FFilter.Value(C_FILTER_BOOKING), C_NO_ID) > C_NO_ID) or
    (Length(FFilter.Value(C_FILTER_VOUCHER)) >= C_MIN_VOUCHER) or
    (Length(FFilter.Value(C_FILTER_GUEST)) >= C_MIN_GUEST) or
    TBookingTexts.IsRange(FFilter.Value(C_FILTER_DATE_FROM), FFilter.Value(C_FILTER_DATE_TO));
end;

function TfrmBookings.FilterJson: string;
var
  LBookingID: Integer;
  LDateName: string;
  LFilter: TJSONObject;
  LVoucher: string;
begin
  LBookingID := StrToIntDef(FFilter.Value(C_FILTER_BOOKING), C_NO_ID);
  LVoucher   := FFilter.Value(C_FILTER_VOUCHER);
  LFilter    := TJSONObject.Create;
  try
    LFilter.AddPair('Language', TLocalizer.Language);
    LFilter.AddPair(C_FILTER_BOOKING, TJSONNumber.Create(LBookingID));
    LFilter.AddPair(C_FILTER_VOUCHER, LVoucher);
    LFilter.AddPair(C_FILTER_GUEST, FFilter.Value(C_FILTER_GUEST));
    LFilter.AddPair(C_FILTER_OPERATOR, TJSONNumber.Create(FFilter.ChoiceID(C_FILTER_OPERATOR)));
    LFilter.AddPair(C_FILTER_HOTEL, TJSONNumber.Create(FFilter.ChoiceID(C_FILTER_HOTEL)));
    LFilter.AddPair(C_FILTER_STATUS, TJSONNumber.Create(FFilter.ChoiceID(C_FILTER_STATUS)));
    LFilter.AddPair(C_FILTER_LOCKED, TJSONNumber.Create(FFilter.ChoiceID(C_FILTER_LOCKED)));
    if (LBookingID = C_NO_ID) and (Length(LVoucher) < C_MIN_VOUCHER) and
      TBookingTexts.IsRange(FFilter.Value(C_FILTER_DATE_FROM), FFilter.Value(C_FILTER_DATE_TO)) then
    begin
      LDateName := DateName(FFilter.ChoiceID(C_FILTER_DATE_KIND));
      LFilter.AddPair(LDateName + 'From', FFilter.Value(C_FILTER_DATE_FROM));
      LFilter.AddPair(LDateName + 'To', FFilter.Value(C_FILTER_DATE_TO));
    end;
    LFilter.AddPair('Page', TJSONNumber.Create(FPage));
    LFilter.AddPair('PageSize', TJSONNumber.Create(C_PAGE_SIZE));
    Result := LFilter.ToJSON;
  finally
    LFilter.Free;
  end;
end;

procedure TfrmBookings.LoadList;
var
  LClient: THVApiClient;
  LFilterJson: string;
  LSelf: TfrmBookings;
begin
  if not HasSelector then
  begin
    FTotal := 0;
    FRows  := nil;
    ShowRows;
    FListState.ShowState(vsNoMatch, TLocalizer.Text('Bookings.FilterHint',
      'Give a date range (400 days at most), 3 letters of the voucher, 2 of the guest or the reservation number.'));
    Exit;
  end;
  LFilterJson := FilterJson;
  if FTotal = 0 then
    FListState.ShowState(vsLoading);
  LClient := TAppContext.Client;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_BOOKINGS, LFilterJson);
    end,
    procedure(AJson: string; AError: string; AState: TViewState)
    begin
      LSelf.ListLoaded(AJson, AError, AState);
    end);
end;

procedure TfrmBookings.ListLoaded(const AJson: string; const AError: string; AState: TViewState);
var
  LRoot: TJSONValue;
begin
  FTotal := 0;
  if AError <> '' then
  begin
    FRows := nil;
    ShowRows;
    FListState.ShowError(AState, AError);
    Exit;
  end;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    ReadRows(LRoot);
  finally
    LRoot.Free;
  end;
  ShowRows;
  if Length(FRows) > 0 then
    FListState.ShowState(vsData)
  else
    FListState.ShowState(vsNoMatch);
end;

procedure TfrmBookings.ReadRows(ARoot: TJSONValue);
var
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TArray<TJSONObject>;
begin
  FRows := nil;
  if not (ARoot is TJSONObject) then
    Exit;
  FTotal := TJsonHelper.Int(TJSONObject(ARoot), 'total');
  LItems := TBookingUi.Items(TJSONObject(ARoot), 'items');
  SetLength(FRows, Length(LItems));
  for LIndex := 0 to High(LItems) do
  begin
    LItem := LItems[LIndex];
    FRows[LIndex].BookingID     := TJsonHelper.Int(LItem, 'BookingID');
    FRows[LIndex].BookingRoomID := TJsonHelper.Int(LItem, 'BookingRoomID');
    FRows[LIndex].RowVersion    := StrToInt64Def(TJsonHelper.Str(LItem, 'RowVersion'), 0);
    FRows[LIndex].Status        := TJsonHelper.Int(LItem, 'Status');
    FRows[LIndex].BookingStatus := TJsonHelper.Int(LItem, 'BookingStatus');
    FRows[LIndex].IsLocked      := TBookingUi.Flag(LItem, 'IsLocked');
    FRows[LIndex].IsChecked     := False;
    FRows[LIndex].Title         := Format('%d  %s  %s', [FRows[LIndex].BookingID, TJsonHelper.Str(LItem, 'Voucher'),
      TJsonHelper.Str(LItem, 'OperatorCode')]);
    FRows[LIndex].Cells         := [TJsonHelper.Str(LItem, 'BookingID'), TJsonHelper.Str(LItem, 'Voucher'),
      TJsonHelper.Str(LItem, 'OperatorCode'), TJsonHelper.Str(LItem, 'SoldDate'),
      TJsonHelper.Str(LItem, 'ArrivalDate'), TJsonHelper.Str(LItem, 'DepartureDate'),
      TJsonHelper.Str(LItem, 'Nights'), TJsonHelper.Str(LItem, 'HotelName'), TJsonHelper.Str(LItem, 'RoomName'),
      TJsonHelper.Str(LItem, 'BoardCode'), TBookingTexts.PaxText(TJsonHelper.Int(LItem, 'Adult'),
      TJsonHelper.Int(LItem, 'Child'), TJsonHelper.Int(LItem, 'Infant')), TJsonHelper.Str(LItem, 'GuestName'),
      TJsonHelper.Str(LItem, 'MarketCode'), TBookingTexts.StatusText(FRows[LIndex].Status),
      TBookingUi.Money(LItem, 'SellingAmount', FChoices, 'SellingCurrencyID'),
      TBookingUi.Money(LItem, 'BuyingAmount', FChoices, 'BuyingCurrencyID'), TBookingUi.YesNo(LItem, 'IsLocked')];
  end;
end;

procedure TfrmBookings.ShowRows;
var
  LCells: TArray<string>;
  LChecked: Integer;
  LCount: string;
  LFirst: Integer;
  LIndex: Integer;
  LRows: TArray<TRecordRow>;
begin
  LChecked := 0;
  SetLength(LRows, Length(FRows));
  for LIndex := 0 to High(FRows) do
  begin
    LCells := FRows[LIndex].Cells;
    if FIsMonitor and FRows[LIndex].IsChecked then
    begin
      LCells := TArray<string>.Create(C_MARK_ON) + LCells;
      Inc(LChecked);
    end
    else if FIsMonitor then
      LCells := TArray<string>.Create(C_MARK_OFF) + LCells;
    LRows[LIndex] := TRecordRow.Create(LIndex + 1, LCells);
  end;
  FListGrid.SetRows(LRows, FListGrid.CurrentID);
  LCount := '0';
  if Length(FRows) > 0 then
  begin
    LFirst := (FPage - 1) * C_PAGE_SIZE;
    LCount := Format('%d - %d / %d', [LFirst + 1, LFirst + Length(FRows), FTotal]);
  end;
  lblCount.Caption    := LCount;
  lblSelected.Caption := Format('%s: %d', [TLocalizer.Caption(C_CAP_SELECTED, 'Selected'), LChecked]);
  UpdateButtons;
end;

function TfrmBookings.CanChange: Boolean;
begin
  Result := FChoices.IsEntryOpen and TUserGrants.Can(C_FORM_BOOKING_ENTRY, gaUpdate);
end;

procedure TfrmBookings.UpdateButtons;
begin
  btnRefresh.Enabled  := not Busy;
  btnConfirmations.Enabled := not Busy and (Length(FChoices.Items) > 0);
  btnNew.Enabled      := not Busy and FChoices.IsEntryOpen;
  btnOpen.Enabled     := not Busy and (Length(FRows) > 0);
  btnPrevious.Enabled := not Busy and (FPage > C_FIRST_PAGE);
  btnNext.Enabled     := not Busy and (FPage * C_PAGE_SIZE < FTotal);
  btnConfirm.Enabled       := not Busy and CanChange and (Length(Targets(baConfirm)) > 0);
  btnCancelBooking.Enabled := not Busy and CanChange and (Length(Targets(baCancel)) > 0);
  btnReopen.Enabled        := not Busy and CanChange and (Length(Targets(baReopen)) > 0);
  btnRecalculate.Enabled   := not Busy and CanChange and (Length(Targets(baRecalculate)) > 0);
  btnLock.Enabled          := not Busy and CanChange and (Length(Targets(baLock)) > 0);
  btnUnlock.Enabled        := not Busy and CanChange and (Length(Targets(baUnlock)) > 0);
end;

// Seçili satır bu işleme uyuyor mu? Odasız rezervasyonun (yalnızca transfer) kilidi ve fiyatı yoktur.
function TfrmBookings.FitsAction(const ARow: TListRow; AKind: TBookingActionKind): Boolean;
begin
  case AKind of
    baConfirm: Result := (ARow.Status <> C_STATUS_CANCELLED) and (ARow.BookingStatus <> C_STATUS_CONFIRMED);
    baReopen: Result := ARow.Status = C_STATUS_CANCELLED;
    baCancel: Result := ARow.Status <> C_STATUS_CANCELLED;
    baUnlock: Result := ARow.IsLocked;
    baLock: Result := (ARow.BookingRoomID <> C_NO_ID) and (ARow.Status <> C_STATUS_CANCELLED) and not ARow.IsLocked;
  else
    Result := (ARow.BookingRoomID <> C_NO_ID) and (ARow.Status <> C_STATUS_CANCELLED);
  end;
end;

// İşaretli odalar rezervasyonlarına toplanır.
function TfrmBookings.Targets(AKind: TBookingActionKind): TArray<TBookingTarget>;
var
  LFound: Integer;
  LIndex: Integer;
  LRow: TListRow;
begin
  Result := nil;
  for LRow in FRows do
  begin
    if LRow.IsChecked and FitsAction(LRow, AKind) then
    begin
      LFound := Length(Result);
      for LIndex := 0 to High(Result) do
      begin
        if Result[LIndex].BookingID = LRow.BookingID then
          LFound := LIndex;
      end;
      if LFound = Length(Result) then
      begin
        SetLength(Result, LFound + 1);
        Result[LFound].BookingID  := LRow.BookingID;
        Result[LFound].RowVersion := LRow.RowVersion;
        Result[LFound].Title      := LRow.Title;
      end;
      if LRow.BookingRoomID <> C_NO_ID then
        Result[LFound].RoomIDs := Result[LFound].RoomIDs + [LRow.BookingRoomID];
    end;
  end;
end;

procedure TfrmBookings.ToggleRow(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex > High(FRows)) then
    Exit;
  FRows[AIndex].IsChecked := not FRows[AIndex].IsChecked;
  ShowRows;
end;

// Hepsi işaretliyse kaldırır, değilse hepsini işaretler.
procedure TfrmBookings.ToggleAll;
var
  LIndex: Integer;
  LIsAll: Boolean;
begin
  LIsAll := True;
  for LIndex := 0 to High(FRows) do
    LIsAll := LIsAll and FRows[LIndex].IsChecked;
  for LIndex := 0 to High(FRows) do
    FRows[LIndex].IsChecked := not LIsAll;
  ShowRows;
end;

procedure TfrmBookings.grdListMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  LCol: Integer;
  LRow: Integer;
begin
  if not FIsMonitor or Busy or (Button <> TMouseButton.mbLeft) then
    Exit;
  grdList.MouseToCell(X, Y, LCol, LRow);
  if (LCol = 0) and (LRow = 0) then
    ToggleAll
  else if LCol = 0 then
    ToggleRow(LRow - C_FIXED_ROWS);
end;

procedure TfrmBookings.grdListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_SPACE) and FIsMonitor and not Busy then
  begin
    Key := 0;
    ToggleRow(FListGrid.CurrentID - 1);
  end
  else if Key = VK_RETURN then
  begin
    Key := 0;
    OpenCurrent;
  end;
end;

procedure TfrmBookings.grdListDblClick(Sender: TObject);
var
  LCol: Integer;
  LPoint: TPoint;
  LRow: Integer;
begin
  // Başlığa ve izlemenin onay kolonuna çift tıklamak kartı açmaz.
  LPoint := grdList.ScreenToClient(Mouse.CursorPos);
  grdList.MouseToCell(LPoint.X, LPoint.Y, LCol, LRow);
  if (LRow >= C_FIXED_ROWS) and not (FIsMonitor and (LCol = 0)) then
    OpenCurrent;
end;

procedure TfrmBookings.btnOpenClick(Sender: TObject);
begin
  OpenCurrent;
end;

procedure TfrmBookings.OpenCurrent;
var
  LIndex: Integer;
begin
  LIndex := FListGrid.CurrentID - 1;
  if Busy or (LIndex < 0) or (LIndex > High(FRows)) or not TUserGrants.Can(C_FORM_BOOKING_ENTRY, gaRead) then
    Exit;
  if TfrmBooking.Execute(FRows[LIndex].BookingID, FChoices) then
    LoadList;
end;

procedure TfrmBookings.btnActionClick(Sender: TObject);
var
  LKind: TBookingActionKind;
begin
  LKind := TBookingActionKind(TButton(Sender).Tag);
  if not Busy and TfrmBookingAction.Execute(LKind, Targets(LKind), FChoices) then
    LoadList;
end;

// Listeden açılan kartta rezervasyon da değişebilir.
procedure TfrmBookings.btnConfirmationsClick(Sender: TObject);
begin
  if Busy then
    Exit;
  TfrmBookingConfirmations.Execute(FChoices);
  LoadList;
end;

// Kaydedilen rezervasyonun kartı açılır; uyarıları ve fiyatı orada görülür.
procedure TfrmBookings.btnNewClick(Sender: TObject);
var
  LBookingID: Integer;
begin
  if Busy then
    Exit;
  LBookingID := TfrmBookingEdit.Execute(C_NO_ID, False, FChoices);
  if LBookingID <> C_NO_ID then
  begin
    TfrmBooking.Execute(LBookingID, FChoices);
    LoadList;
  end;
end;

procedure TfrmBookings.btnPreviousClick(Sender: TObject);
begin
  if Busy or (FPage <= C_FIRST_PAGE) then
    Exit;
  Dec(FPage);
  LoadList;
end;

procedure TfrmBookings.btnNextClick(Sender: TObject);
begin
  if Busy or (FPage * C_PAGE_SIZE >= FTotal) then
    Exit;
  Inc(FPage);
  LoadList;
end;

procedure TfrmBookings.btnRefreshClick(Sender: TObject);
begin
  if not Busy then
    RetryList(Sender);
end;

end.
