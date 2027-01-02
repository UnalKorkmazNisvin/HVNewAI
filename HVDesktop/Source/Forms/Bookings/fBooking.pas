unit fBooking;

interface

uses
  System.Classes,
  System.JSON,
  System.UITypes,
  Vcl.ComCtrls,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.Grids,
  Vcl.StdCtrls,
  uBookingDocument,
  uBookingTexts,
  uRecordGrid,
  uStatePanel,
  uViewState;

type
  /// Rezervasyon kartı (form 10294; Sql\131 GetBooking, GetBookingChangesList). Üstte rezervasyonun bilgileri, altta
  /// Rooms, Guests, Flights, Hotel Confirmation ve History sekmeleri. Odanın geceleri, tutarları, aksiyonları ve
  /// cezaları seçili odanındır.
  /// Hotel Confirmation (Sql\134): otelden istenen teyitler ve cevapları; soluk satırlar geçmiştir. Buradan otele bir
  /// şey gönderilmez, yalnızca kaydedilir (fBookingConfirm). Teyitler okunamazsa kartın geri kalanı yine açılır.
  /// Kartta pasaport, telefon ve doğum tarihi yoktur.
  /// İşlemler (fBookingAction) seçili odaya, "All Rooms" işaretliyse rezervasyonun bütün odalarına uygulanır;
  /// kesinleştirme her zaman bütün odalarındır, no-show her zaman tek odanındır. İşlemden sonra kart yeniden okunur.
  /// Alçak pencerede bilgiler ve sekmeler birlikte kayar; işlem düğmeleri ve alt düğmeler hep görünür.
  /// Update ve Copy giriş penceresini açar (fBookingEdit); kopyanın kartı bu kartın yerine gösterilir.
  TfrmBooking = class(TForm)
    pnlActions: TPanel;
    btnConfirm: TButton;
    btnCancelBooking: TButton;
    btnReopen: TButton;
    btnNoShow: TButton;
    btnRecalculate: TButton;
    btnLock: TButton;
    btnUnlock: TButton;
    chkAllRooms: TCheckBox;
    sbxBody: TScrollBox;
    pnlBody: TPanel;
    grdGeneral: TDrawGrid;
    pgcDetails: TPageControl;
    tabRooms: TTabSheet;
    grdRooms: TDrawGrid;
    splRooms: TSplitter;
    pnlRoom: TPanel;
    grdNights: TDrawGrid;
    splNights: TSplitter;
    grdExtras: TDrawGrid;
    tabGuests: TTabSheet;
    grdGuests: TDrawGrid;
    tabFlights: TTabSheet;
    grdFlights: TDrawGrid;
    tabConfirmations: TTabSheet;
    pnlConfirm: TPanel;
    lblConfirm: TLabel;
    btnConfirmSent: TButton;
    btnConfirmAnswer: TButton;
    grdConfirmations: TDrawGrid;
    tabHistory: TTabSheet;
    grdHistory: TDrawGrid;
    pnlFooter: TPanel;
    lblInfo: TLabel;
    btnEdit: TButton;
    btnCopy: TButton;
    btnRefresh: TButton;
    btnClose: TButton;
    procedure btnActionClick(Sender: TObject);
    procedure btnConfirmAnswerClick(Sender: TObject);
    procedure btnConfirmSentClick(Sender: TObject);
    procedure btnCopyClick(Sender: TObject);
    procedure btnEditClick(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure chkAllRoomsClick(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormResize(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure pgcDetailsChange(Sender: TObject);
  strict private
    FBookingID: Integer;
    FBusy: Boolean;
    /// Sunucudan gelen kart; okunmadan önce nil.
    FCard: TJSONObject;
    FChanged: Boolean;
    FChoices: TBookingChoices;
    FConfirmGrid: TRecordGrid;
    /// Teyit listesinin yanıtı: "items" ya da okunamadıysa "error"; okunmadan önce nil.
    FConfirmations: TJSONObject;
    FExtrasGrid: TRecordGrid;
    FFlightsGrid: TRecordGrid;
    FGeneralGrid: TRecordGrid;
    FGuestsGrid: TRecordGrid;
    FHistoryGrid: TRecordGrid;
    FNightsGrid: TRecordGrid;
    FRoomsGrid: TRecordGrid;
    FState: TStatePanel;
    procedure AddExtra(var ARows: TArray<TRecordRow>; const ACells: TArray<string>);
    procedure BuildGrids;
    procedure ConfirmColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
    procedure ConfirmSelected(Sender: TObject);
    function ConfirmRoom(ARequest: TJSONObject): string;
    function ConfirmTitle(ARequest: TJSONObject): string;
    function CurrentRequest: TJSONObject;
    function CurrentRoom: TJSONObject;
    function FitsAction(ARoom: TJSONObject; AKind: TBookingActionKind): Boolean;
    procedure LoadCard;
    procedure CardLoaded(const AResult: string; const AError: string; AState: TViewState);
    procedure RetryCard(Sender: TObject);
    procedure RoomSelected(Sender: TObject);
    procedure Setup(ABookingID: Integer; const AChoices: TBookingChoices);
    procedure ShowConfirmations;
    procedure ShowConfirmNote;
    procedure ShowExtras;
    procedure ShowFlights;
    procedure ShowGeneral;
    procedure ShowGuests;
    procedure ShowHistory(ARoot: TJSONObject);
    procedure ShowRoom;
    procedure ShowRooms;
    procedure SizeBody;
    procedure SizeGrids;
    function Target(AKind: TBookingActionKind): TArray<TBookingTarget>;
    function TotalText(AType: Integer): string;
    procedure UpdateButtons;
    function WaitingRequests: TArray<Integer>;
  public
    destructor Destroy; override;
    /// Kart modal açılır; rezervasyon değiştiyse True döner.
    class function Execute(ABookingID: Integer; const AChoices: TBookingChoices): Boolean; static;
  end;

implementation

{$R *.dfm}

uses
  System.Generics.Collections,
  System.SysUtils,
  fBookingAction,
  fBookingConfirm,
  fBookingEdit,
  uApiClient,
  uAppContext,
  uAppTheme,
  uBookingConfirmations,
  uBookingUi,
  uDateText,
  uJsonHelper,
  uLocalizer,
  uNavPane,
  uShortcuts,
  uUserGrants;

const
  C_NO_ID              = 0;
  C_PENALTY_NO_SHOW    = 2;   // Sql\127 BookingPenalties.KindID
  C_DIRECTION_ARRIVAL  = 1;
  C_GUEST_ADULT        = 1;
  C_GUEST_CHILD        = 2;
  C_ISO_DATE           = 'yyyy-mm-dd';
  C_PART_CARD          = 'card';
  C_PART_CHANGES       = 'changes';
  C_PART_CONFIRMATIONS = 'confirmations';
  C_PART_ITEMS         = 'items';
  C_PART_ERROR         = 'error';
  C_FIELD_ROOMS        = 'rooms';
  C_FIELD_ROOM_ID      = 'bookingRoomID';
  C_FIELD_STATUS       = 'status';
  C_FIELD_AMOUNTS      = 'amounts';
  C_FIELD_AMOUNT       = 'amount';
  C_FIELD_CURRENCY_ID  = 'currencyID';
  C_FIELD_TYPE_ID      = 'typeID';
  C_FIELD_NIGHTS       = 'nights';
  C_FIELD_LOCKED_BY    = 'lockedBy';
  C_FIELD_LOCKED_NAME  = 'lockedByName';
  C_FIELD_GUEST_NOS    = 'guestNos';
  C_FIELD_ARRIVAL      = 'arrivalDate';
  C_FIELD_DEPARTURE    = 'departureDate';

  C_CAP_ACTIONS        = 14330;   // Actions
  C_CAP_ADULT          = 12275;   // Adult
  C_CAP_AGE            = 12111;   // Age
  C_CAP_AMOUNT         = 12105;   // Amount
  C_CAP_ANSWER         = 12528;   // Answer
  C_CAP_ARRIVAL        = 10153;   // Arrival
  C_CAP_ARRIVAL_DATE   = 10147;   // Arrival Date
  C_CAP_BOARD          = 10672;   // Board
  C_CAP_BUYING         = 12386;   // Buying
  C_CAP_CHILD          = 12276;   // Child
  C_CAP_COMPANY        = 10766;   // Company
  C_CAP_COMPANY_CARD   = 14115;   // Company Card
  C_CAP_CONTRACT       = 11898;   // Contract #
  C_CAP_COUNTRY        = 10536;   // Country
  C_CAP_DATE           = 10741;   // Date
  C_CAP_DEADLINE       = 11411;   // Deadline
  C_CAP_DEPARTURE      = 10154;   // Departure
  C_CAP_DEPARTURE_DATE = 10148;   // Departure Date
  C_CAP_DIRECT         = 12713;   // Direct Payment
  C_CAP_DIRECTION      = 12310;   // Direction
  C_CAP_EXPEDIENT      = 14123;   // Expedient
  C_CAP_FLIGHT         = 12253;   // Flight
  C_CAP_GENERAL        = 10038;   // General
  C_CAP_GUESTS         = 19184;   // Guests
  C_CAP_HONEYMOONER    = 14114;   // Honeymooner
  C_CAP_HOTEL          = 10740;   // Hotel
  C_CAP_INFANT         = 12295;   // Infant
  C_CAP_INVOICING      = 12141;   // Invoicing
  C_CAP_LANDING        = 12256;   // Landing
  C_CAP_LOCKED         = 18219;   // Locked
  C_CAP_MARKET         = 10549;   // Market
  C_CAP_NAME           = 17622;   // Name
  C_CAP_NIGHT          = 12550;   // Night
  C_CAP_NIGHTS         = 24014;   // Nights
  C_CAP_NO_SHOW        = 10051;   // No Show
  C_CAP_NOTES          = 10243;   // Notes
  C_CAP_OPERATOR       = 10035;   // Tour Operator
  C_CAP_OPTION_DATE    = 14982;   // Option Date
  C_CAP_REASON         = 14951;   // Modification Reason
  C_CAP_RESERVATION    = 10129;   // Reservation
  C_CAP_ROOM           = 10691;   // Room
  C_CAP_SALES_DATE     = 11081;   // Sales Date
  C_CAP_SELLING        = 12387;   // Selling
  C_CAP_SENT           = 14896;   // Sent
  C_CAP_SERVICE        = 10684;   // Service Type
  C_CAP_SPECIAL        = 11107;   // Special
  C_CAP_STATUS         = 10306;   // Status
  C_CAP_SURNAME        = 17623;   // Surname
  C_CAP_TITLE          = 13077;   // Title
  C_CAP_TYPE           = 11901;   // Type
  C_CAP_USER           = 10344;   // User
  C_CAP_VOUCHER        = 10096;   // Voucher

function GuestType(AType: Integer): string;
begin
  case AType of
    C_GUEST_ADULT: Result := TLocalizer.Caption(C_CAP_ADULT, 'Adult');
    C_GUEST_CHILD: Result := TLocalizer.Caption(C_CAP_CHILD, 'Child');
  else
    Result := TLocalizer.Caption(C_CAP_INFANT, 'Infant');
  end;
end;

// "2026-05-01 - 2026-05-08"; bitişi yoksa yalnızca başlangıç.
function RangeText(ARow: TJSONObject; const AFrom: string; const ATo: string): string;
begin
  Result := TDateText.Show(TJsonHelper.Str(ARow, AFrom));
  if TJsonHelper.Str(ARow, ATo) <> '' then
    Result := Result + ' - ' + TDateText.Show(TJsonHelper.Str(ARow, ATo));
end;

// Teyitler kartın kendisi değildir: okunamazlarsa (ör. sunucu daha eski) nedeni sekmede yazar, kart yine açılır.
function ConfirmationsJson(AClient: THVApiClient; const AFilterJson: string): string;
var
  LError: TJSONObject;
begin
  try
    Result := AClient.EntityList(C_ENTITY_BOOKING_CONFIRMATIONS, AFilterJson);
  except
    on E: Exception do
    begin
      LError := TJSONObject.Create;
      try
        LError.AddPair(C_PART_ERROR, E.Message);
        Result := LError.ToJSON;
      finally
        LError.Free;
      end;
    end;
  end;
end;

{ TfrmBooking }

class function TfrmBooking.Execute(ABookingID: Integer; const AChoices: TBookingChoices): Boolean;
var
  LForm: TfrmBooking;
begin
  LForm := TfrmBooking.Create(Application);
  try
    LForm.Setup(ABookingID, AChoices);
    LForm.ShowModal;
    Result := LForm.FChanged;
  finally
    LForm.Free;
  end;
end;

destructor TfrmBooking.Destroy;
begin
  OnResize := nil;
  FConfirmations.Free;
  FCard.Free;
  inherited;
end;

procedure TfrmBooking.Setup(ABookingID: Integer; const AChoices: TBookingChoices);
begin
  FBookingID := ABookingID;
  FChoices   := AChoices;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  sbxBody.StyleElements        := sbxBody.StyleElements - [seClient];
  sbxBody.Color                := C_NAV_COLOR_CONTENT;
  sbxBody.UseWheelForScrolling := True;
  TNavPane.ColorPanel(pnlBody, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlActions, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlRoom, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlConfirm, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlFooter, C_NAV_COLOR_CONTENT);
  Color                    := C_NAV_COLOR_CONTENT;
  Caption                  := Format('%s %d', [TLocalizer.Caption(C_CAP_RESERVATION, 'Reservation'), ABookingID]);
  lblInfo.Font.Color       := C_NAV_COLOR_SUBTLE;
  chkAllRooms.Caption      := TLocalizer.Text('Bookings.AllRooms', 'All Rooms');
  btnConfirm.Tag           := Ord(baConfirm);
  btnCancelBooking.Tag     := Ord(baCancel);
  btnReopen.Tag            := Ord(baReopen);
  btnNoShow.Tag            := Ord(baNoShow);
  btnRecalculate.Tag       := Ord(baRecalculate);
  btnLock.Tag              := Ord(baLock);
  btnUnlock.Tag            := Ord(baUnlock);
  btnConfirm.Caption       := TfrmBookingAction.TitleOf(baConfirm);
  btnCancelBooking.Caption := TfrmBookingAction.TitleOf(baCancel);
  btnReopen.Caption        := TfrmBookingAction.TitleOf(baReopen);
  btnNoShow.Caption        := TfrmBookingAction.TitleOf(baNoShow);
  btnRecalculate.Caption   := TfrmBookingAction.TitleOf(baRecalculate);
  btnLock.Caption          := TfrmBookingAction.TitleOf(baLock);
  btnUnlock.Caption        := TfrmBookingAction.TitleOf(baUnlock);
  btnConfirmSent.Caption   := TfrmBookingConfirm.SentCaption;
  btnConfirmAnswer.Caption := TfrmBookingConfirm.AnswerCaption;
  lblConfirm.Font.Color    := C_NAV_COLOR_SUBTLE;
  pnlActions.Visible       := TUserGrants.Can(C_FORM_BOOKING_ENTRY, gaUpdate);
  btnEdit.Visible          := pnlActions.Visible;
  btnConfirmSent.Visible   := pnlActions.Visible;
  btnConfirmAnswer.Visible := pnlActions.Visible;
  btnCopy.Visible          := TUserGrants.Can(C_FORM_BOOKING_ENTRY, gaCreate);
  pgcDetails.ActivePage    := tabRooms;
  if not FChoices.IsEntryOpen then
    lblInfo.Caption := TLocalizer.Text('Bookings.ViewOnly',
      'Reservations are still entered in the old system. This screen is view only.');
  TBookingUi.FitForm(Self);
  BuildGrids;
  FState := TStatePanel.CreateOver(pgcDetails, RetryCard);
  TShortcuts.Bind(Self, scRefresh, btnRefresh);
  UpdateButtons;
end;

procedure TfrmBooking.BuildGrids;
begin
  FGeneralGrid := TRecordGrid.CreateFor(grdGeneral, [TLocalizer.Caption(C_CAP_GENERAL, 'General'), '', '', ''],
    [150, 0, 170, 320], []);
  FRoomsGrid := TRecordGrid.CreateFor(grdRooms, [TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'),
    TLocalizer.Caption(C_CAP_ROOM, 'Room'), TLocalizer.Caption(C_CAP_BOARD, 'Board'),
    TLocalizer.Caption(C_CAP_ARRIVAL_DATE, 'Arrival Date'),
    TLocalizer.Caption(C_CAP_DEPARTURE_DATE, 'Departure Date'), TLocalizer.Caption(C_CAP_NIGHTS, 'Nights'),
    TLocalizer.Text('Bookings.Pax', 'Pax'), TLocalizer.Caption(C_CAP_GUESTS, 'Guests'),
    TLocalizer.Caption(C_CAP_CONTRACT, 'Contract #'), TLocalizer.Caption(C_CAP_STATUS, 'Status'),
    TLocalizer.Caption(C_CAP_SELLING, 'Selling'), TLocalizer.Caption(C_CAP_BUYING, 'Buying'),
    TLocalizer.Caption(C_CAP_LOCKED, 'Locked')], [0, 150, 56, 84, 84, 48, 56, 70, 80, 80, 112, 112, 120], [5, 10, 11]);
  FRoomsGrid.OnSelect := RoomSelected;
  FNightsGrid := TRecordGrid.CreateFor(grdNights, [TLocalizer.Caption(C_CAP_NIGHT, 'Night'),
    TLocalizer.Caption(C_CAP_SELLING, 'Selling'), TLocalizer.Caption(C_CAP_BUYING, 'Buying')], [100, 0, 130], [1, 2]);
  FExtrasGrid := TRecordGrid.CreateFor(grdExtras, [TLocalizer.Caption(C_CAP_TYPE, 'Type'),
    TLocalizer.Caption(C_CAP_AMOUNT, 'Amount'), TLocalizer.Caption(C_CAP_NOTES, 'Notes')], [170, 130, 0], [1]);
  FGuestsGrid := TRecordGrid.CreateFor(grdGuests, ['#', TLocalizer.Caption(C_CAP_TYPE, 'Type'),
    TLocalizer.Caption(C_CAP_TITLE, 'Title'), TLocalizer.Caption(C_CAP_SURNAME, 'Surname'),
    TLocalizer.Caption(C_CAP_NAME, 'Name'), TLocalizer.Caption(C_CAP_AGE, 'Age'),
    TLocalizer.Caption(C_CAP_NOTES, 'Notes')], [36, 90, 80, 200, 200, 50, 0], [0, 5]);
  FFlightsGrid := TRecordGrid.CreateFor(grdFlights, [TLocalizer.Caption(C_CAP_DIRECTION, 'Direction'),
    TLocalizer.Caption(C_CAP_DATE, 'Date'), TLocalizer.Caption(C_CAP_FLIGHT, 'Flight'),
    TLocalizer.Text('Bookings.PortFrom', 'From Airport'), TLocalizer.Text('Bookings.PortTo', 'To Airport'),
    TLocalizer.Text('Bookings.TakeOff', 'Take Off'), TLocalizer.Caption(C_CAP_LANDING, 'Landing'),
    TLocalizer.Caption(C_CAP_GUESTS, 'Guests'), TLocalizer.Caption(C_CAP_STATUS, 'Status')],
    [100, 96, 100, 110, 110, 80, 80, 0, 90], []);
  FConfirmGrid := TRecordGrid.CreateFor(grdConfirmations, [TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'),
    TLocalizer.Caption(C_CAP_ROOM, 'Room'), TLocalizer.Caption(C_CAP_STATUS, 'Status'),
    TLocalizer.Caption(C_CAP_NOTES, 'Notes'), TLocalizer.Caption(C_CAP_TYPE, 'Type'),
    TLocalizer.Caption(C_CAP_SENT, 'Sent'),
    TLocalizer.Caption(C_CAP_DEADLINE, 'Deadline'), TLocalizer.Caption(C_CAP_ANSWER, 'Answer'),
    TLocalizer.Text('Bookings.ConfirmationNo', 'Confirmation No'),
    TLocalizer.Caption(C_CAP_USER, 'User')], [130, 210, 90, 200, 90, 170, 120, 120, 110, 0], []);
  FConfirmGrid.OnSelect    := ConfirmSelected;
  FConfirmGrid.OnCellColor := ConfirmColor;
  FHistoryGrid := TRecordGrid.CreateFor(grdHistory, [TLocalizer.Caption(C_CAP_DATE, 'Date'),
    TLocalizer.Caption(C_CAP_USER, 'User'), TLocalizer.Caption(C_CAP_TYPE, 'Type'),
    TLocalizer.Text('Bookings.Changes', 'Changes'), TLocalizer.Caption(C_CAP_REASON, 'Modification Reason'),
    TLocalizer.Caption(C_CAP_NOTES, 'Notes')], [140, 150, 150, 0, 170, 220], []);
end;

procedure TfrmBooking.FormShow(Sender: TObject);
begin
  // Pencere başka ölçekteki ekranda açıldıysa boyu değişmiştir.
  TBookingUi.FitForm(Self);
  SizeGrids;
  LoadCard;
end;

procedure TfrmBooking.FormResize(Sender: TObject);
begin
  SizeGrids;
end;

procedure TfrmBooking.pgcDetailsChange(Sender: TObject);
begin
  SizeGrids;
end;

// Odalar sekmesinde seçili odanın geceleri ve tutarları, teyit sekmesinde düğmeler de yer kaplar.
procedure TfrmBooking.SizeBody;
var
  LFixed: Integer;
begin
  LFixed := grdGeneral.Height;
  if pgcDetails.ActivePage = tabRooms then
    Inc(LFixed, pnlRoom.Height + splRooms.Height)
  else if pgcDetails.ActivePage = tabConfirmations then
    Inc(LFixed, pnlConfirm.Height);
  TBookingUi.SizeBody(pnlBody, LFixed);
end;

procedure TfrmBooking.SizeGrids;
var
  LGrid: TRecordGrid;
begin
  TBookingUi.WrapRow(pnlActions, [btnConfirm, btnCancelBooking, btnReopen, btnNoShow, btnRecalculate, btnLock,
    btnUnlock, chkAllRooms]);
  SizeBody;
  for LGrid in TArray<TRecordGrid>.Create(FGeneralGrid, FRoomsGrid, FNightsGrid, FExtrasGrid, FGuestsGrid,
    FFlightsGrid, FConfirmGrid, FHistoryGrid) do
  begin
    if LGrid <> nil then
      LGrid.SizeColumns;
  end;
  if FState <> nil then
    FState.FitToHost;
end;

procedure TfrmBooking.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Yanıt pencereye döneceği için istek sürerken pencere kapatılmaz.
  CanClose := not FBusy;
end;

// Kart, geçmişi ve teyitleri tek seferde okunur.
procedure TfrmBooking.LoadCard;
var
  LBookingID: Integer;
  LClient: THVApiClient;
  LFilterJson: string;
  LLanguage: string;
  LSelf: TfrmBooking;
begin
  LClient     := TAppContext.Client;
  LBookingID  := FBookingID;
  LLanguage   := TLocalizer.Language;
  LFilterJson := Format('{"Language":"%s","BookingID":%d}', [LLanguage, LBookingID]);
  LSelf       := Self;
  FBusy       := True;
  UpdateButtons;
  if FCard = nil then
    FState.ShowState(vsLoading);
  TBookingUi.Run(
    function: string
    begin
      Result := Format('{"%s":%s,"%s":%s,"%s":%s}', [C_PART_CARD, LClient.GetBooking(LBookingID, LLanguage),
        C_PART_CHANGES, LClient.EntityList(C_ENTITY_BOOKING_CHANGES, LFilterJson),
        C_PART_CONFIRMATIONS, ConfirmationsJson(LClient, LFilterJson)]);
    end,
    procedure(const AResult: string; const AError: string; AState: TViewState)
    begin
      LSelf.CardLoaded(AResult, AError, AState);
    end);
end;

procedure TfrmBooking.CardLoaded(const AResult: string; const AError: string; AState: TViewState);
var
  LCard: TJSONValue;
  LChanges: TJSONValue;
  LConfirmations: TJSONValue;
  LRoot: TJSONValue;
begin
  FBusy := False;
  if AError <> '' then
  begin
    FState.ShowError(AState, AError);
    UpdateButtons;
    Exit;
  end;
  LRoot := TJSONObject.ParseJSONValue(AResult);
  try
    LCard          := nil;
    LChanges       := nil;
    LConfirmations := nil;
    if LRoot is TJSONObject then
    begin
      LCard          := TJsonHelper.Find(TJSONObject(LRoot), C_PART_CARD);
      LChanges       := TJsonHelper.Find(TJSONObject(LRoot), C_PART_CHANGES);
      LConfirmations := TJsonHelper.Find(TJSONObject(LRoot), C_PART_CONFIRMATIONS);
    end;
    FreeAndNil(FCard);
    FreeAndNil(FConfirmations);
    if LCard is TJSONObject then
      FCard := TJSONObject(LCard.Clone);
    if LConfirmations is TJSONObject then
      FConfirmations := TJSONObject(LConfirmations.Clone);
    if LChanges is TJSONObject then
      ShowHistory(TJSONObject(LChanges));
  finally
    LRoot.Free;
  end;
  if FCard = nil then
    FState.ShowState(vsEmpty)
  else
  begin
    FState.ShowState(vsData);
    ShowGeneral;
    ShowRooms;
    ShowGuests;
    ShowFlights;
    ShowConfirmations;
  end;
  UpdateButtons;
end;

procedure TfrmBooking.RetryCard(Sender: TObject);
begin
  if not FBusy then
    LoadCard;
end;

procedure TfrmBooking.btnRefreshClick(Sender: TObject);
begin
  RetryCard(Sender);
end;

// Etkin odaların ve rezervasyonun kendi tutarlarının dövize göre toplamı: "1.200,00 EUR + 50,00 USD".
function TfrmBooking.TotalText(AType: Integer): string;
var
  LAmount: TJSONObject;
  LAmounts: TArray<TJSONObject>;
  LCurrency: string;
  LRoom: TJSONObject;
  LSum: Double;
  LTotals: TDictionary<string, Double>;
  LValue: Double;
begin
  Result   := '';
  LAmounts := TBookingUi.Items(FCard, C_FIELD_AMOUNTS);
  for LRoom in TBookingUi.Items(FCard, C_FIELD_ROOMS) do
    LAmounts := LAmounts + TBookingUi.Items(LRoom, C_FIELD_AMOUNTS);
  LTotals := TDictionary<string, Double>.Create;
  try
    for LAmount in LAmounts do
    begin
      LCurrency := TJsonHelper.Str(LAmount, 'currency');
      if (TJsonHelper.Int(LAmount, C_FIELD_TYPE_ID) = AType) and
        TryStrToFloat(TJsonHelper.Str(LAmount, C_FIELD_AMOUNT), LValue, TFormatSettings.Invariant) then
      begin
        if not LTotals.TryGetValue(LCurrency, LSum) then
          LSum := 0;
        LTotals.AddOrSetValue(LCurrency, LSum + LValue);
      end;
    end;
    for LCurrency in LTotals.Keys do
    begin
      if Result <> '' then
        Result := Result + ' + ';
      Result := Result + FormatFloat('#,##0.00', LTotals[LCurrency]) + ' ' + LCurrency;
    end;
  finally
    LTotals.Free;
  end;
end;

procedure TfrmBooking.ShowGeneral;
var
  LRows: TArray<TRecordRow>;

  procedure AddPair(const ALeft: string; const ALeftValue: string; const ARight: string; const ARightValue: string);
  begin
    LRows := LRows + [TRecordRow.Create(Length(LRows) + 1, [ALeft, ALeftValue, ARight, ARightValue])];
  end;

begin
  LRows := nil;
  Caption := Format('%s %d  %s', [TLocalizer.Caption(C_CAP_RESERVATION, 'Reservation'), FBookingID,
    TJsonHelper.Str(FCard, 'voucher')]);
  AddPair(TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'), TJsonHelper.Str(FCard, 'operatorCode'),
    TLocalizer.Caption(C_CAP_STATUS, 'Status'), TBookingTexts.StatusText(TJsonHelper.Int(FCard, C_FIELD_STATUS)));
  AddPair(TLocalizer.Caption(C_CAP_VOUCHER, 'Voucher'), TJsonHelper.Str(FCard, 'voucher'),
    TLocalizer.Caption(C_CAP_OPTION_DATE, 'Option Date'),
    TJsonHelper.LocalTimeText(TJsonHelper.Str(FCard, 'optionUntil')));
  AddPair(TLocalizer.Caption(C_CAP_COMPANY, 'Company'), TJsonHelper.Str(FCard, 'companyName'),
    TLocalizer.Caption(C_CAP_SALES_DATE, 'Sales Date'), TJsonHelper.Str(FCard, 'soldDate'));
  AddPair(TLocalizer.Caption(C_CAP_MARKET, 'Market'), TJsonHelper.Str(FCard, 'marketCode'),
    TLocalizer.Text('Bookings.Period', 'Stay'), RangeText(FCard, C_FIELD_ARRIVAL, C_FIELD_DEPARTURE));
  AddPair(TLocalizer.Caption(C_CAP_COUNTRY, 'Country'), TJsonHelper.Str(FCard, 'countryCode'),
    TLocalizer.Text('Bookings.TotalSelling', 'Total Selling'), TotalText(C_AMOUNT_SELLING));
  AddPair(TLocalizer.Caption(C_CAP_SERVICE, 'Service Type'), TJsonHelper.Str(FCard, 'serviceName'),
    TLocalizer.Text('Bookings.TotalBuying', 'Total Buying'), TotalText(C_AMOUNT_BUYING));
  AddPair(TLocalizer.Text('Bookings.CreatedBy', 'Created'), Trim(TJsonHelper.Str(FCard, 'createdByName') + '  ' +
    TDateText.Show(TJsonHelper.LocalTimeText(TJsonHelper.Str(FCard, 'createdAt')))),
    TLocalizer.Text('Bookings.UpdatedBy', 'Last Change'), Trim(TJsonHelper.Str(FCard, 'updatedByName') + '  ' +
    TDateText.Show(TJsonHelper.LocalTimeText(TJsonHelper.Str(FCard, 'updatedAt')))));
  FGeneralGrid.SetRows(LRows, C_NO_ID);
end;

procedure TfrmBooking.ShowRooms;
var
  LAmount: TJSONObject;
  LBuying: string;
  LLocked: string;
  LRoom: TJSONObject;
  LRows: TArray<TRecordRow>;
  LSelectID: Integer;
  LSelling: string;
begin
  LRows     := nil;
  LSelectID := FRoomsGrid.CurrentID;
  for LRoom in TBookingUi.Items(FCard, C_FIELD_ROOMS) do
  begin
    LSelling := '';
    LBuying  := '';
    for LAmount in TBookingUi.Items(LRoom, C_FIELD_AMOUNTS) do
    begin
      if TJsonHelper.Int(LAmount, C_FIELD_TYPE_ID) = C_AMOUNT_SELLING then
        LSelling := TBookingUi.Money(LAmount, C_FIELD_AMOUNT, FChoices, C_FIELD_CURRENCY_ID)
      else if TJsonHelper.Int(LAmount, C_FIELD_TYPE_ID) = C_AMOUNT_BUYING then
        LBuying := TBookingUi.Money(LAmount, C_FIELD_AMOUNT, FChoices, C_FIELD_CURRENCY_ID);
    end;
    LLocked := '';
    if TJsonHelper.Int(LRoom, C_FIELD_LOCKED_BY) <> C_NO_ID then
      LLocked := TJsonHelper.Str(LRoom, C_FIELD_LOCKED_NAME);
    if (LLocked = '') and (TJsonHelper.Int(LRoom, C_FIELD_LOCKED_BY) <> C_NO_ID) then
      LLocked := TLocalizer.Caption(C_CAP_LOCKED, 'Locked');
    LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(LRoom, C_FIELD_ROOM_ID), [TJsonHelper.Str(LRoom, 'hotelName'),
      TJsonHelper.Str(LRoom, 'roomName'), TJsonHelper.Str(LRoom, 'boardCode'), TJsonHelper.Str(LRoom, C_FIELD_ARRIVAL),
      TJsonHelper.Str(LRoom, C_FIELD_DEPARTURE), TJsonHelper.Str(LRoom, C_FIELD_NIGHTS),
      TBookingTexts.PaxText(TJsonHelper.Int(LRoom, 'adult'), TJsonHelper.Int(LRoom, 'child'),
      TJsonHelper.Int(LRoom, 'infant')), TBookingDocument.NumberText(TJsonHelper.Find(LRoom, C_FIELD_GUEST_NOS)),
      TJsonHelper.Str(LRoom, 'saleContractID'), TBookingTexts.StatusText(TJsonHelper.Int(LRoom, C_FIELD_STATUS)),
      LSelling, LBuying, LLocked])];
  end;
  FRoomsGrid.SetRows(LRows, LSelectID);
  if (FRoomsGrid.CurrentID = C_NO_ID) and (Length(LRows) > 0) then
    FRoomsGrid.SelectID(LRows[0].ID);
  ShowRoom;
end;

function TfrmBooking.CurrentRoom: TJSONObject;
var
  LRoom: TJSONObject;
begin
  Result := nil;
  for LRoom in TBookingUi.Items(FCard, C_FIELD_ROOMS) do
  begin
    if TJsonHelper.Int(LRoom, C_FIELD_ROOM_ID) = FRoomsGrid.CurrentID then
      Result := LRoom;
  end;
end;

procedure TfrmBooking.RoomSelected(Sender: TObject);
begin
  ShowRoom;
  UpdateButtons;
end;

procedure TfrmBooking.ShowRoom;
var
  LNight: TJSONObject;
  LRows: TArray<TRecordRow>;
begin
  LRows := nil;
  for LNight in TBookingUi.Items(CurrentRoom, 'roomNights') do
    LRows := LRows + [TRecordRow.Create(Length(LRows) + 1, [TJsonHelper.Str(LNight, 'stayDate'),
      TBookingUi.Money(LNight, 'sellingAmount', FChoices, 'sellingCurrencyID'),
      TBookingUi.Money(LNight, 'buyingAmount', FChoices, 'buyingCurrencyID')])];
  FNightsGrid.SetRows(LRows, C_NO_ID);
  ShowExtras;
end;

procedure TfrmBooking.AddExtra(var ARows: TArray<TRecordRow>; const ACells: TArray<string>);
begin
  ARows := ARows + [TRecordRow.Create(Length(ARows) + 1, ACells)];
end;

// Seçili odanın özel işaretleri, tutarları, uygulanan aksiyonları ve cezaları; ID 0 satır grup başlığıdır.
procedure TfrmBooking.ShowExtras;
var
  LItem: TJSONObject;
  LItems: TArray<TJSONObject>;
  LRoom: TJSONObject;
  LRows: TArray<TRecordRow>;
  LText: string;

  procedure AddFlag(const AField: string; const ACaption: string);
  begin
    if TBookingUi.Flag(LRoom, AField) then
      AddExtra(LRows, [ACaption, '', TBookingUi.YesNo(LRoom, AField)]);
  end;

begin
  LRows := nil;
  LRoom := CurrentRoom;
  if LRoom <> nil then
  begin
    for LItem in TBookingUi.Items(LRoom, C_FIELD_AMOUNTS) do
      AddExtra(LRows, [TBookingTexts.AmountType(TJsonHelper.Int(LItem, C_FIELD_TYPE_ID)),
        TBookingUi.Money(LItem, C_FIELD_AMOUNT, FChoices, C_FIELD_CURRENCY_ID),
        Trim(TBookingTexts.Amount(LItem, 'amountEUR') + ' EUR  ' +
          TDateText.Show(TJsonHelper.Str(LItem, 'rateDate')))]);
    AddFlag('isSpecialPrice', TLocalizer.Text('Bookings.ManualPrice', 'Manual Price'));
    AddFlag('isHoneymoon', TLocalizer.Caption(C_CAP_HONEYMOONER, 'Honeymooner'));
    AddFlag('isCompanyCard', TLocalizer.Caption(C_CAP_COMPANY_CARD, 'Company Card'));
    AddFlag('isExpedient', TLocalizer.Caption(C_CAP_EXPEDIENT, 'Expedient'));
    AddFlag('isDirectPayment', TLocalizer.Caption(C_CAP_DIRECT, 'Direct Payment'));
    if TJsonHelper.Int(LRoom, 'specialID') <> C_NO_ID then
      AddExtra(LRows, [TLocalizer.Caption(C_CAP_SPECIAL, 'Special'), '',
        FChoices.NameOf(C_KIND_SPECIAL, TJsonHelper.Int(LRoom, 'specialID'))]);
    if TJsonHelper.Int(LRoom, 'invoicingID') <> C_NO_ID then
      AddExtra(LRows, [TLocalizer.Caption(C_CAP_INVOICING, 'Invoicing'), '',
        FChoices.NameOf(C_KIND_INVOICING, TJsonHelper.Int(LRoom, 'invoicingID'))]);
    if TJsonHelper.Str(LRoom, 'lockNotes') <> '' then
      AddExtra(LRows, [TLocalizer.Caption(C_CAP_LOCKED, 'Locked'), '', TJsonHelper.Str(LRoom, 'lockNotes')]);
    LItems := TBookingUi.Items(LRoom, 'actions');
    if Length(LItems) > 0 then
      LRows := LRows + [TRecordRow.Create(C_NO_ID, [TLocalizer.Caption(C_CAP_ACTIONS, 'Actions')])];
    for LItem in LItems do
      AddExtra(LRows, [Format('%s #%s', [TBookingTexts.AmountType(TJsonHelper.Int(LItem, C_FIELD_TYPE_ID)),
        TJsonHelper.Str(LItem, 'actionID')]), TBookingTexts.Amount(LItem, C_FIELD_AMOUNT),
        RangeText(LItem, 'dateFrom', 'dateTo')]);
    LItems := TBookingUi.Items(LRoom, 'penalties');
    if Length(LItems) > 0 then
      LRows := LRows + [TRecordRow.Create(C_NO_ID, [TLocalizer.Text('Bookings.Penalties', 'Penalties')])];
    for LItem in LItems do
    begin
      LText := Format('%s: %s  %s', [TLocalizer.Caption(C_CAP_NIGHTS, 'Nights'),
        TJsonHelper.Str(LItem, C_FIELD_NIGHTS), TJsonHelper.Str(LItem, 'notes')]);
      if TJsonHelper.Int(LItem, 'kindID') = C_PENALTY_NO_SHOW then
        LText := TLocalizer.Caption(C_CAP_NO_SHOW, 'No Show') + '  ' + LText;
      AddExtra(LRows, [TBookingTexts.AmountType(TJsonHelper.Int(LItem, C_FIELD_TYPE_ID)),
        TBookingUi.Money(LItem, C_FIELD_AMOUNT, FChoices, C_FIELD_CURRENCY_ID), Trim(LText)]);
    end;
  end;
  FExtrasGrid.SetRows(LRows, C_NO_ID);
end;

procedure TfrmBooking.ShowGuests;
var
  LDiffers: TList<Integer>;
  LGuest: TJSONObject;
  LNote: string;
  LNumber: TJSONValue;
  LNumbers: TJSONValue;
  LRoom: TJSONObject;
  LRows: TArray<TRecordRow>;
begin
  LRows    := nil;
  LDiffers := TList<Integer>.Create;
  try
    for LRoom in TBookingUi.Items(FCard, C_FIELD_ROOMS) do
    begin
      LNumbers := TJsonHelper.Find(LRoom, 'guestTypeDiffers');
      if LNumbers is TJSONArray then
      begin
        for LNumber in TJSONArray(LNumbers) do
          LDiffers.Add(StrToIntDef(LNumber.Value, C_NO_ID));
      end;
    end;
    for LGuest in TBookingUi.Items(FCard, 'guestNames') do
    begin
      LNote := '';
      if LDiffers.Contains(TJsonHelper.Int(LGuest, 'guestNo')) then
        LNote := TBookingTexts.WarningText('GuestTypeDiffers');
      LRows := LRows + [TRecordRow.Create(Length(LRows) + 1, [TJsonHelper.Str(LGuest, 'guestNo'),
        GuestType(TJsonHelper.Int(LGuest, 'guestType')),
        FChoices.NameOf(C_KIND_TITLE, TJsonHelper.Int(LGuest, 'titleID')), TJsonHelper.Str(LGuest, 'lastName'),
        TJsonHelper.Str(LGuest, 'firstName'), TJsonHelper.Str(LGuest, 'age'), LNote])];
    end;
  finally
    LDiffers.Free;
  end;
  FGuestsGrid.SetRows(LRows, C_NO_ID);
end;

procedure TfrmBooking.ShowFlights;
var
  LDirection: string;
  LFlight: TJSONObject;
  LLanding: string;
  LRows: TArray<TRecordRow>;
begin
  LRows := nil;
  for LFlight in TBookingUi.Items(FCard, 'flights') do
  begin
    if TJsonHelper.Int(LFlight, 'direction') = C_DIRECTION_ARRIVAL then
      LDirection := TLocalizer.Caption(C_CAP_ARRIVAL, 'Arrival')
    else
      LDirection := TLocalizer.Caption(C_CAP_DEPARTURE, 'Departure');
    LLanding := TJsonHelper.Str(LFlight, 'landing');
    if TBookingUi.Flag(LFlight, 'isNextDay') then
      LLanding := LLanding + ' +1';
    LRows := LRows + [TRecordRow.Create(Length(LRows) + 1, [LDirection, TJsonHelper.Str(LFlight, 'flightDate'),
      TJsonHelper.Str(LFlight, 'flightCode'), TJsonHelper.Str(LFlight, 'portFrom'), TJsonHelper.Str(LFlight, 'portTo'),
      TJsonHelper.Str(LFlight, 'takeOff'), LLanding,
      TBookingDocument.NumberText(TJsonHelper.Find(LFlight, C_FIELD_GUEST_NOS)),
      TBookingTexts.StatusText(TJsonHelper.Int(LFlight, C_FIELD_STATUS))])];
  end;
  FFlightsGrid.SetRows(LRows, C_NO_ID);
end;

// İsteğin odası: "Standard Room  2026-05-01"; kartta yoksa numarası.
function TfrmBooking.ConfirmRoom(ARequest: TJSONObject): string;
var
  LRoom: TJSONObject;
begin
  Result := Format('#%d', [TJsonHelper.Int(ARequest, 'BookingRoomID')]);
  for LRoom in TBookingUi.Items(FCard, C_FIELD_ROOMS) do
  begin
    if TJsonHelper.Int(LRoom, C_FIELD_ROOM_ID) = TJsonHelper.Int(ARequest, 'BookingRoomID') then
      Result := Trim(TJsonHelper.Str(LRoom, 'roomName') + '  ' + TJsonHelper.Str(LRoom, C_FIELD_ARRIVAL));
  end;
end;

function TfrmBooking.ConfirmTitle(ARequest: TJSONObject): string;
begin
  Result := Format('%d  %s: %s', [FBookingID, TJsonHelper.Str(ARequest, 'HotelName'), ConfirmRoom(ARequest)]);
end;

procedure TfrmBooking.ShowConfirmations;
var
  LItem: TJSONObject;
  LRows: TArray<TRecordRow>;
  LToday: string;
begin
  LRows  := nil;
  LToday := FormatDateTime(C_ISO_DATE, Date);
  for LItem in TBookingUi.Items(FConfirmations, C_PART_ITEMS) do
    LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, 'ConfirmationID'), [TJsonHelper.Str(LItem, 'HotelName'),
      ConfirmRoom(LItem), TBookingConfirmations.StatusText(TJsonHelper.Int(LItem, 'Status')),
      TJsonHelper.Str(LItem, 'Reason'), TBookingConfirmations.RequestText(TJsonHelper.Int(LItem, 'RequestType')),
      TBookingConfirmations.SentText(LItem, LToday), TJsonHelper.LocalTimeText(TJsonHelper.Str(LItem, 'DueAt')),
      TJsonHelper.LocalTimeText(TJsonHelper.Str(LItem, 'AnsweredAt')), TJsonHelper.Str(LItem, 'ConfirmationNo'),
      TJsonHelper.Str(LItem, 'UpdatedByName')])];
  FConfirmGrid.SetRows(LRows, FConfirmGrid.CurrentID);
  ShowConfirmNote;
end;

// Düğmelerin yanında teyitlerin neden okunamadığı, okunduysa seçili satırın notu yazar; üç satıra
// sığmazsa ipucunda okunur.
procedure TfrmBooking.ShowConfirmNote;
var
  LError: string;
  LRequest: TJSONObject;
  LText: string;
begin
  LError   := '';
  LText    := '';
  LRequest := TBookingConfirmations.Find(TBookingUi.Items(FConfirmations, C_PART_ITEMS), FConfirmGrid.CurrentID);
  if FConfirmations <> nil then
    LError := TJsonHelper.Str(FConfirmations, C_PART_ERROR);
  if LError <> '' then
    LText := Format(TLocalizer.Text('Bookings.ConfirmationsFailed', 'The hotel confirmations could not be read: %s'),
      [LError])
  else if LRequest <> nil then
    LText := TJsonHelper.Str(LRequest, 'Reason');
  lblConfirm.Caption := LText;
  lblConfirm.Hint    := LText;
end;

// Yerine yenisi geçmiş istek soluk yazılır.
procedure TfrmBooking.ConfirmColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
var
  LRequest: TJSONObject;
begin
  LRequest := TBookingConfirmations.Find(TBookingUi.Items(FConfirmations, C_PART_ITEMS), AID);
  if (LRequest <> nil) and not TBookingConfirmations.IsCurrent(LRequest) then
    AText := C_NAV_COLOR_SUBTLE;
end;

procedure TfrmBooking.ConfirmSelected(Sender: TObject);
begin
  UpdateButtons;
  ShowConfirmNote;
end;

// Seçili istek; geçmiş satırıysa nil.
function TfrmBooking.CurrentRequest: TJSONObject;
begin
  Result := TBookingConfirmations.Find(TBookingUi.Items(FConfirmations, C_PART_ITEMS), FConfirmGrid.CurrentID);
  if (Result <> nil) and not TBookingConfirmations.IsCurrent(Result) then
    Result := nil;
end;

// "All Rooms" işaretliyse seçili isteğin otelindeki, gönderme günü gelmiş bütün odalar da.
function TfrmBooking.WaitingRequests: TArray<Integer>;
begin
  Result := TBookingConfirmations.WaitingIDs(TBookingUi.Items(FConfirmations, C_PART_ITEMS), FConfirmGrid.CurrentID,
    chkAllRooms.Checked, FormatDateTime(C_ISO_DATE, Date));
end;

procedure TfrmBooking.btnConfirmSentClick(Sender: TObject);
var
  LRequest: TJSONObject;
  LTitle: string;
  LWaiting: TArray<Integer>;
begin
  LWaiting := WaitingRequests;
  if FBusy or (Length(LWaiting) = 0) then
    Exit;
  // Tek istek seçili satırınki olmayabilir: seçili satır gönderilmişse otelin sırada bekleyen odasınınkidir.
  LRequest := TBookingConfirmations.Find(TBookingUi.Items(FConfirmations, C_PART_ITEMS), LWaiting[0]);
  LTitle   := ConfirmTitle(LRequest);
  if Length(LWaiting) > 1 then
    LTitle := Format('%d  %s', [FBookingID, TJsonHelper.Str(LRequest, 'HotelName')]);
  if TfrmBookingConfirm.ExecuteSent(LWaiting, LTitle) then
    LoadCard;
end;

procedure TfrmBooking.btnConfirmAnswerClick(Sender: TObject);
var
  LRequest: TJSONObject;
begin
  LRequest := CurrentRequest;
  if FBusy or (LRequest = nil) then
    Exit;
  if TfrmBookingConfirm.ExecuteAnswer(TJsonHelper.Int(LRequest, 'ConfirmationID'),
    StrToInt64Def(TJsonHelper.Str(LRequest, 'RowVersion'), 0), ConfirmTitle(LRequest)) then
    LoadCard;
end;

procedure TfrmBooking.ShowHistory(ARoot: TJSONObject);
var
  LItem: TJSONObject;
  LRows: TArray<TRecordRow>;
begin
  LRows := nil;
  for LItem in TBookingUi.Items(ARoot, 'items') do
    LRows := LRows + [TRecordRow.Create(Length(LRows) + 1,
      [TJsonHelper.LocalTimeText(TJsonHelper.Str(LItem, 'ChangedAt')), TJsonHelper.Str(LItem, 'ChangedByName'),
      TBookingTexts.ChangeType(TJsonHelper.Str(LItem, 'ChangeType')),
      TBookingTexts.ChangeDetails(FChoices, TJsonHelper.Str(LItem, 'Details')), TJsonHelper.Str(LItem, 'ReasonName'),
      TJsonHelper.Str(LItem, 'Notes')])];
  FHistoryGrid.SetRows(LRows, C_NO_ID);
end;

function TfrmBooking.FitsAction(ARoom: TJSONObject; AKind: TBookingActionKind): Boolean;
var
  LIsLocked: Boolean;
  LStatus: Integer;
begin
  LStatus   := TJsonHelper.Int(ARoom, C_FIELD_STATUS);
  LIsLocked := TJsonHelper.Int(ARoom, C_FIELD_LOCKED_BY) <> C_NO_ID;
  case AKind of
    baConfirm: Result := (LStatus <> C_STATUS_CANCELLED) and
        (TJsonHelper.Int(FCard, C_FIELD_STATUS) <> C_STATUS_CONFIRMED);
    baReopen: Result := LStatus = C_STATUS_CANCELLED;
    baNoShow: Result := LStatus = C_STATUS_CONFIRMED;
    baLock:   Result := (LStatus <> C_STATUS_CANCELLED) and not LIsLocked;
    baUnlock: Result := LIsLocked;
  else
    Result := LStatus <> C_STATUS_CANCELLED;
  end;
end;

// Odasız rezervasyonda (yalnızca transfer) iptal, geri açma ve kesinleştirme rezervasyonun kendisinedir.
function TfrmBooking.Target(AKind: TBookingActionKind): TArray<TBookingTarget>;
var
  LIsWhole: Boolean;
  LRoom: TJSONObject;
  LRoomIDs: TArray<Integer>;
  LRooms: TArray<TJSONObject>;
begin
  Result := nil;
  if FCard = nil then
    Exit;
  LRooms   := TBookingUi.Items(FCard, C_FIELD_ROOMS);
  LRoomIDs := nil;
  for LRoom in LRooms do
  begin
    if FitsAction(LRoom, AKind) and ((AKind = baConfirm) or (chkAllRooms.Checked and (AKind <> baNoShow)) or
      (TJsonHelper.Int(LRoom, C_FIELD_ROOM_ID) = FRoomsGrid.CurrentID)) then
      LRoomIDs := LRoomIDs + [TJsonHelper.Int(LRoom, C_FIELD_ROOM_ID)];
  end;
  LIsWhole := (Length(LRooms) = 0) and (AKind in [baConfirm, baCancel, baReopen]) and FitsAction(FCard, AKind);
  if LIsWhole or (Length(LRoomIDs) > 0) then
  begin
    SetLength(Result, 1);
    Result[0].BookingID  := FBookingID;
    Result[0].RowVersion := StrToInt64Def(TJsonHelper.Str(FCard, 'rowVersion'), 0);
    Result[0].RoomIDs    := LRoomIDs;
    Result[0].Title      := Format('%d  %s  (%s: %d)', [FBookingID, TJsonHelper.Str(FCard, 'voucher'),
      TLocalizer.Caption(C_CAP_ROOM, 'Room'), Length(LRoomIDs)]);
  end;
end;

procedure TfrmBooking.UpdateButtons;
var
  LButton: TButton;
  LCanChange: Boolean;
begin
  LCanChange := not FBusy and FChoices.IsEntryOpen;
  for LButton in TArray<TButton>.Create(btnConfirm, btnCancelBooking, btnReopen, btnNoShow, btnRecalculate, btnLock,
    btnUnlock) do
    LButton.Enabled := LCanChange and (Length(Target(TBookingActionKind(LButton.Tag))) > 0);
  btnEdit.Enabled    := LCanChange and (FCard <> nil) and
    (TJsonHelper.Int(FCard, C_FIELD_STATUS) <> C_STATUS_CANCELLED);
  btnCopy.Enabled    := LCanChange and (FCard <> nil);
  btnRefresh.Enabled := not FBusy;
  btnClose.Enabled   := not FBusy;
  btnConfirmSent.Enabled   := LCanChange and (Length(WaitingRequests) > 0);
  btnConfirmAnswer.Enabled := LCanChange and (CurrentRequest <> nil);
end;

procedure TfrmBooking.chkAllRoomsClick(Sender: TObject);
begin
  UpdateButtons;
end;

procedure TfrmBooking.btnEditClick(Sender: TObject);
begin
  if not FBusy and (TfrmBookingEdit.Execute(FBookingID, False, FChoices) <> C_NO_ID) then
  begin
    FChanged := True;
    LoadCard;
  end;
end;

procedure TfrmBooking.btnCopyClick(Sender: TObject);
var
  LBookingID: Integer;
begin
  if FBusy then
    Exit;
  LBookingID := TfrmBookingEdit.Execute(FBookingID, True, FChoices);
  if LBookingID <> C_NO_ID then
  begin
    FBookingID := LBookingID;
    FChanged   := True;
    LoadCard;
  end;
end;

procedure TfrmBooking.btnActionClick(Sender: TObject);
var
  LKind: TBookingActionKind;
begin
  LKind := TBookingActionKind(TButton(Sender).Tag);
  if not FBusy and TfrmBookingAction.Execute(LKind, Target(LKind), FChoices) then
  begin
    FChanged := True;
    LoadCard;
  end;
end;

end.
