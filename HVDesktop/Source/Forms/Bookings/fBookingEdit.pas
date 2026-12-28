unit fBookingEdit;

interface

uses
  System.Classes,
  System.Generics.Collections,
  System.JSON,
  System.SysUtils,
  Vcl.ComCtrls,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.Grids,
  Vcl.StdCtrls,
  uBookingDocument,
  uBookingSection,
  uBookingTexts,
  uFieldPanel,
  uStatePanel,
  uViewState;

type
  /// Rezervasyon girişi (form 10294; Sql\130 SaveBooking): yeni kayıt, kopya ve değişiklik. Üstte rezervasyonun
  /// kendisi, altta Rooms, Guests ve Flights sekmeleri. Fiyatı, kontenjanı ve bütün kuralları sunucu uygular;
  /// pencere yalnızca değişen alanları gönderir (uBookingDocument).
  ///   - Değişiklikte misafirlerin bütün bilgileri okunur (GET guests); okuyan sunucuda kaydedilir.
  ///   - Kopya yeni kayıttır: voucher, numaralar ve elle fiyat taşınmaz.
  ///   - Odanın misafirleri numaralarıyla yazılır ("1, 2"). Tek odalı yeni kayıtta boş bırakılırsa bütün misafirler
  ///     o odadadır. Misafir yazılmayacaksa yetişkin sayısı ve yaşlar girilir.
  ///   - Satış tutarı boşsa fiyat kontrattan gelir. Elle fiyatlı oda değişince yeni tutar yazılmalı ya da Recalculate
  ///     seçilmelidir.
  ///   - Kaydedilmiş oda buradan silinmez, kartından iptal edilir.
  ///   - Dar ya da alçak pencerede alanlar alt satıra geçer, sığmayan içerik kayar; Save ve Cancel hep görünür.
  TfrmBookingEdit = class(TForm)
    sbxBody: TScrollBox;
    pnlBody: TPanel;
    pgcItems: TPageControl;
    tabRooms: TTabSheet;
    pnlRoomButtons: TPanel;
    btnAddRoom: TButton;
    btnDeleteRoom: TButton;
    grdRooms: TDrawGrid;
    tabGuests: TTabSheet;
    pnlGuestButtons: TPanel;
    btnAddGuest: TButton;
    btnDeleteGuest: TButton;
    grdGuests: TDrawGrid;
    tabFlights: TTabSheet;
    pnlFlightButtons: TPanel;
    btnAddFlight: TButton;
    btnDeleteFlight: TButton;
    grdFlights: TDrawGrid;
    pnlFooter: TPanel;
    lblInfo: TLabel;
    btnSave: TButton;
    btnCancel: TButton;
    procedure btnAddFlightClick(Sender: TObject);
    procedure btnAddGuestClick(Sender: TObject);
    procedure btnAddRoomClick(Sender: TObject);
    procedure btnDeleteFlightClick(Sender: TObject);
    procedure btnDeleteGuestClick(Sender: TObject);
    procedure btnDeleteRoomClick(Sender: TObject);
    procedure btnSaveClick(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormResize(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure pgcItemsChange(Sender: TObject);
  strict private
    FBookingID: Integer;
    FChoices: TBookingChoices;
    FDocument: TBookingDocument;
    FFlightFields: TFieldPanel;
    FFlights: TBookingSection;
    FGuestFields: TFieldPanel;
    FGuests: TBookingSection;
    FHeaderFields: TFieldPanel;
    /// Otellerin odaları; otel ilk kez seçilince okunur. İstek sürerken boş liste durur.
    FHotelRooms: TDictionary<Integer, TBookingChoices>;
    FIsCopy: Boolean;
    FIsReady: Boolean;
    FPending: Integer;
    FRoomFields: TFieldPanel;
    FRooms: TBookingSection;
    FSaveFields: TFieldPanel;
    FSavedID: Integer;
    FState: TStatePanel;
    procedure BuildFlights;
    procedure BuildGuests;
    procedure BuildHeader;
    procedure BuildRooms;
    procedure BuildSaveFields;
    procedure BookingLoaded(const AResult: string; const AError: string; AState: TViewState);
    procedure LoadBooking;
    procedure LoadRooms(AHotelID: Integer);
    procedure ReadHeader;
    procedure RetryLoad(Sender: TObject);
    procedure RoomChanged(Sender: TObject);
    function RoomName(AItem: TJSONObject): string;
    procedure RoomShown(Sender: TObject);
    procedure RoomsLoaded(AHotelID: Integer; const AResult: string; const AError: string);
    procedure Saved(const AResult: string; const AError: string; AState: TViewState);
    procedure SetPending(ADelta: Integer);
    procedure Setup(ABookingID: Integer; ACopy: Boolean; const AChoices: TBookingChoices);
    procedure ShowDocument;
    procedure ShowInfo(const AText: string);
    procedure SizeBody;
    procedure SizeGrids;
    function TryCommit(out AMessage: string): Boolean;
    procedure UpdateButtons;
    procedure WriteHeader;
  public
    destructor Destroy; override;
    /// ABookingID = 0 yeni kayıt; ACopy: o rezervasyonun kopyası. Kaydedilen numara döner, vazgeçilirse 0.
    class function Execute(ABookingID: Integer; ACopy: Boolean; const AChoices: TBookingChoices): Integer; static;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows,
  System.Math,
  fMessage,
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
  C_MESSAGE_DISCARD    = 21600;   // kaydetmeden çıkış
  C_CONFIRM_FOCUS_NO   = 2;
  C_NO_ID              = 0;
  C_ISO_DATE           = 'yyyy-mm-dd';
  C_ISO_DATE_LENGTH    = 10;
  C_TIME_START         = 12;   // 'yyyy-mm-dd hh:nn'
  C_TIME_LENGTH        = 5;
  C_MINUTE_LENGTH      = 16;
  C_GUEST_ADULT        = 1;
  C_GUEST_CHILD        = 2;
  C_GUEST_INFANT       = 3;
  C_DIRECTION_ARRIVAL  = 1;
  C_DIRECTION_RETURN   = 2;
  C_NOTE_LENGTH        = 400;
  C_BASE_PPI           = 96;
  C_TAB_HEIGHT         = 34;    // sekme başlıkları ve kenarları
  C_MIN_GRID_HEIGHT    = 108;   // başlık ve üç satır
  C_PART_CARD          = 'card';
  C_PART_GUESTS        = 'guests';
  C_FIELD_OPTION_DATE  = 'optionDate';
  C_FIELD_OPTION_TIME  = 'optionTime';
  C_FIELD_OPTION_UNTIL = 'optionUntil';
  C_FIELD_STATUS       = 'status';
  C_FIELD_HOTEL        = 'hotelID';
  C_FIELD_ROOM         = 'roomID';
  C_FIELD_BOARD        = 'boardID';
  C_FIELD_ROOM_ID      = 'bookingRoomID';
  C_FIELD_ARRIVAL      = 'arrivalDate';
  C_FIELD_DEPARTURE    = 'departureDate';
  C_FIELD_GUEST_NO     = 'guestNo';
  C_FIELD_GUEST_TYPE   = 'guestType';
  C_FIELD_DIRECTION    = 'direction';
  C_FIELD_FLIGHT_DATE  = 'flightDate';
  C_FIELD_REASON       = 'reasonID';
  C_FIELD_NOTES        = 'notes';
  C_FIELD_OVERRIDE     = 'overrideReason';

  C_CAP_ADULT          = 12275;   // Adult
  C_CAP_AGE            = 12111;   // Age
  C_CAP_ARRIVAL        = 10153;   // Arrival
  C_CAP_ARRIVAL_DATE   = 10147;   // Arrival Date
  C_CAP_BIRTH_DATE     = 12783;   // Birth Date
  C_CAP_BOARD          = 10672;   // Board
  C_CAP_BUYING         = 11857;   // Buying Price
  C_CAP_COMPANY_CARD   = 14115;   // Company Card
  C_CAP_CONTRACT       = 11898;   // Contract #
  C_CAP_COPY           = 23110;   // Copy
  C_CAP_COUNTRY        = 10536;   // Country
  C_CAP_CURRENCY       = 11890;   // Currency
  C_CAP_DEPARTURE      = 10154;   // Departure
  C_CAP_DEPARTURE_DATE = 10148;   // Departure Date
  C_CAP_DIRECT         = 12713;   // Direct Payment
  C_CAP_DIRECTION      = 12310;   // Direction
  C_CAP_CHILD          = 12276;   // Child
  C_CAP_EMAIL          = 10660;   // E-Mail
  C_CAP_EXPEDIENT      = 14123;   // Expedient
  C_CAP_FLIGHT         = 12253;   // Flight
  C_CAP_FLIGHT_DATE    = 20377;   // Flight Date
  C_CAP_GUESTS         = 19184;   // Guests
  C_CAP_HONEYMOONER    = 14114;   // Honeymooner
  C_CAP_HOTEL          = 10740;   // Hotel
  C_CAP_INFANT         = 12295;   // Infant
  C_CAP_INVOICING      = 12141;   // Invoicing
  C_CAP_LANDING        = 12256;   // Landing
  C_CAP_MARKET         = 10549;   // Market
  C_CAP_NAME           = 17622;   // Name
  C_CAP_NATIONALITY    = 19731;   // Nationality
  C_CAP_NEW            = 10179;   // New
  C_CAP_NOTES          = 10243;   // Notes
  C_CAP_OPERATOR       = 10035;   // Tour Operator
  C_CAP_OPTION_DATE    = 14982;   // Option Date
  C_CAP_PASSPORT       = 18700;   // Passport
  C_CAP_PHONE          = 10661;   // Phone
  C_CAP_REASON         = 14951;   // Modification Reason
  C_CAP_RECALCULATE    = 14671;   // Recalculate
  C_CAP_RESERVATION    = 10129;   // Reservation
  C_CAP_ROOM           = 10691;   // Room
  C_CAP_SALES_DATE     = 11081;   // Sales Date
  C_CAP_SELLING        = 11856;   // Selling Price
  C_CAP_SERVICE        = 10684;   // Service Type
  C_CAP_SPECIAL        = 11107;   // Special
  C_CAP_STATUS         = 10306;   // Status
  C_CAP_SURNAME        = 17623;   // Surname
  C_CAP_TITLE          = 13077;   // Title
  C_CAP_TYPE           = 11901;   // Type
  C_CAP_UPDATE         = 22584;   // Update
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

function DirectionText(ADirection: Integer): string;
begin
  if ADirection = C_DIRECTION_RETURN then
    Result := TLocalizer.Caption(C_CAP_DEPARTURE, 'Departure')
  else
    Result := TLocalizer.Caption(C_CAP_ARRIVAL, 'Arrival');
end;

{ TfrmBookingEdit }

class function TfrmBookingEdit.Execute(ABookingID: Integer; ACopy: Boolean;
  const AChoices: TBookingChoices): Integer;
var
  LForm: TfrmBookingEdit;
begin
  LForm := TfrmBookingEdit.Create(Application);
  try
    LForm.Setup(ABookingID, ACopy, AChoices);
    LForm.ShowModal;
    Result := LForm.FSavedID;
  finally
    LForm.Free;
  end;
end;

destructor TfrmBookingEdit.Destroy;
begin
  OnResize := nil;
  FHotelRooms.Free;
  FDocument.Free;
  inherited;
end;

procedure TfrmBookingEdit.Setup(ABookingID: Integer; ACopy: Boolean; const AChoices: TBookingChoices);
var
  LAction: string;
begin
  FBookingID  := ABookingID;
  FIsCopy     := ACopy;
  FChoices    := AChoices;
  FDocument   := TBookingDocument.Create;
  FHotelRooms := TDictionary<Integer, TBookingChoices>.Create;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  sbxBody.StyleElements        := sbxBody.StyleElements - [seClient];
  sbxBody.Color                := C_NAV_COLOR_CONTENT;
  sbxBody.UseWheelForScrolling := True;
  TNavPane.ColorPanel(pnlBody, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlRoomButtons, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlGuestButtons, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlFlightButtons, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlFooter, C_NAV_COLOR_CONTENT);
  Color              := C_NAV_COLOR_CONTENT;
  lblInfo.Font.Color := C_NAV_COLOR_SUBTLE;
  LAction := TLocalizer.Caption(C_CAP_NEW, 'New');
  if FIsCopy then
    LAction := Format('%s (%d)', [TLocalizer.Caption(C_CAP_COPY, 'Copy'), ABookingID])
  else if ABookingID <> C_NO_ID then
    LAction := Format('%s (%d)', [TLocalizer.Caption(C_CAP_UPDATE, 'Update'), ABookingID]);
  Caption := Format('%s - %s', [TLocalizer.Caption(C_CAP_RESERVATION, 'Reservation'), LAction]);
  TBookingUi.FitForm(Self);
  HandleNeeded;
  BuildHeader;
  BuildSaveFields;
  BuildRooms;
  BuildGuests;
  BuildFlights;
  pgcItems.ActivePage := tabRooms;
  FState              := TStatePanel.CreateOver(pgcItems, RetryLoad);
  TShortcuts.Bind(Self, scSave, btnSave);
  UpdateButtons;
end;

procedure TfrmBookingEdit.BuildHeader;
begin
  FHeaderFields          := TFieldPanel.CreateIn(Self, pnlBody, alTop, nil);
  FHeaderFields.TabOrder := 0;
  FHeaderFields.Add('operatorID', TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'), fkChoice, 230);
  FHeaderFields.Add('voucher', TLocalizer.Caption(C_CAP_VOUCHER, 'Voucher'), fkText, 170, 40);
  FHeaderFields.Add('serviceID', TLocalizer.Caption(C_CAP_SERVICE, 'Service Type'), fkChoice, 170);
  FHeaderFields.Add(C_FIELD_STATUS, TLocalizer.Caption(C_CAP_STATUS, 'Status'), fkChoice, 120);
  FHeaderFields.Add(C_FIELD_OPTION_DATE, TLocalizer.Caption(C_CAP_OPTION_DATE, 'Option Date'), fkDate, 100);
  FHeaderFields.Add(C_FIELD_OPTION_TIME, TLocalizer.Text('Bookings.OptionTime', 'Option Time'), fkTime, 90);
  FHeaderFields.Add('soldDate', TLocalizer.Caption(C_CAP_SALES_DATE, 'Sales Date'), fkDate, 100);
  FHeaderFields.Add('marketID', TLocalizer.Caption(C_CAP_MARKET, 'Market'), fkChoice, 170);
  FHeaderFields.Add('countryID', TLocalizer.Caption(C_CAP_COUNTRY, 'Country'), fkChoice, 190);
  FHeaderFields.Add('companyID', TLocalizer.Text('Bookings.TransferCompany', 'Transfer Company'), fkChoice, 230);
  FHeaderFields.SetChoices('operatorID', TBookingUi.FieldChoices(FChoices, C_KIND_OPERATOR, True, '-'));
  FHeaderFields.SetChoices('serviceID', TBookingUi.FieldChoices(FChoices, C_KIND_SERVICE, False));
  FHeaderFields.SetChoices(C_FIELD_STATUS, TBookingUi.StatusChoices([C_STATUS_CONFIRMED, C_STATUS_REQUEST,
    C_STATUS_OPTION, C_STATUS_TEST]));
  FHeaderFields.SetChoices('marketID', TBookingUi.FieldChoices(FChoices, C_KIND_MARKET, True, '-'));
  FHeaderFields.SetChoices('countryID', TBookingUi.FieldChoices(FChoices, C_KIND_COUNTRY, False, '-'));
  FHeaderFields.SetChoices('companyID', TBookingUi.FieldChoices(FChoices, C_KIND_COMPANY, False, '-'));
  FHeaderFields.Arrange;
end;

procedure TfrmBookingEdit.BuildSaveFields;
begin
  FSaveFields          := TFieldPanel.CreateIn(Self, pnlBody, alBottom, nil);
  FSaveFields.TabOrder := 2;
  if (FBookingID <> C_NO_ID) and not FIsCopy then
  begin
    FSaveFields.Add(C_FIELD_REASON, TLocalizer.Caption(C_CAP_REASON, 'Modification Reason'), fkChoice, 230);
    FSaveFields.SetChoices(C_FIELD_REASON, TBookingUi.FieldChoices(FChoices, C_KIND_REASON, False, '-'));
  end;
  FSaveFields.Add(C_FIELD_NOTES, TLocalizer.Caption(C_CAP_NOTES, 'Notes'), fkText, 420, C_NOTE_LENGTH);
  if TUserGrants.Can(C_FORM_BOOKING_ENTRY, gaSupervise) then
    FSaveFields.Add(C_FIELD_OVERRIDE, TLocalizer.Text('Bookings.OverrideReason',
      'Reason to save without allotment (supervisor)'), fkText, 420, C_NOTE_LENGTH);
  FSaveFields.Arrange;
end;

procedure TfrmBookingEdit.BuildRooms;
var
  LCurrencies: TArray<TFieldChoice>;
begin
  FRoomFields := TFieldPanel.CreateIn(Self, tabRooms, alBottom, RoomChanged);
  FRoomFields.Add(C_FIELD_HOTEL, TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'), fkChoice, 300);
  FRoomFields.Add(C_FIELD_ROOM, TLocalizer.Caption(C_CAP_ROOM, 'Room'), fkChoice, 230);
  FRoomFields.Add(C_FIELD_BOARD, TLocalizer.Caption(C_CAP_BOARD, 'Board'), fkChoice, 190);
  FRoomFields.Add(C_FIELD_ARRIVAL, TLocalizer.Caption(C_CAP_ARRIVAL_DATE, 'Arrival Date'), fkDate, 100);
  FRoomFields.Add(C_FIELD_DEPARTURE, TLocalizer.Caption(C_CAP_DEPARTURE_DATE, 'Departure Date'), fkDate, 100);
  FRoomFields.Add(C_FIELD_GUEST_NOS, TLocalizer.Text('Bookings.GuestNos', 'Guest Numbers'), fkText, 110, 100);
  FRoomFields.Add('adult', TLocalizer.Caption(C_CAP_ADULT, 'Adult'), fkInteger, 70);
  FRoomFields.Add('adultAges', TLocalizer.Text('Bookings.AdultAges', 'Adult Ages'), fkText, 110, 100);
  FRoomFields.Add('childAges', TLocalizer.Text('Bookings.ChildAges', 'Child Ages'), fkText, 110, 100);
  FRoomFields.Add('soldDate', TLocalizer.Caption(C_CAP_SALES_DATE, 'Sales Date'), fkDate, 100);
  FRoomFields.Add('contractID', TLocalizer.Caption(C_CAP_CONTRACT, 'Contract #'), fkInteger, 90);
  FRoomFields.Add('sellingAmount', TLocalizer.Caption(C_CAP_SELLING, 'Selling Price'), fkDecimal, 110);
  FRoomFields.Add('sellingCurrencyID', TLocalizer.Caption(C_CAP_CURRENCY, 'Currency'), fkChoice, 90);
  FRoomFields.Add('buyingAmount', TLocalizer.Caption(C_CAP_BUYING, 'Buying Price'), fkDecimal, 110);
  FRoomFields.Add('buyingCurrencyID', TLocalizer.Caption(C_CAP_CURRENCY, 'Currency'), fkChoice, 90);
  FRoomFields.Add('operatorAmount', TBookingTexts.AmountType(C_AMOUNT_OPERATOR), fkDecimal, 110);
  FRoomFields.Add('operatorCurrencyID', TLocalizer.Caption(C_CAP_CURRENCY, 'Currency'), fkChoice, 90);
  FRoomFields.Add('recalculate', TLocalizer.Caption(C_CAP_RECALCULATE, 'Recalculate'), fkChoice, 130);
  FRoomFields.Add('isHoneymoon', TLocalizer.Caption(C_CAP_HONEYMOONER, 'Honeymooner'), fkChoice, 100);
  FRoomFields.Add('isCompanyCard', TLocalizer.Caption(C_CAP_COMPANY_CARD, 'Company Card'), fkChoice, 110);
  FRoomFields.Add('isExpedient', TLocalizer.Caption(C_CAP_EXPEDIENT, 'Expedient'), fkChoice, 140);
  FRoomFields.Add('isDirectPayment', TLocalizer.Caption(C_CAP_DIRECT, 'Direct Payment'), fkChoice, 120);
  FRoomFields.Add('specialID', TLocalizer.Caption(C_CAP_SPECIAL, 'Special'), fkChoice, 150);
  FRoomFields.Add('invoicingID', TLocalizer.Caption(C_CAP_INVOICING, 'Invoicing'), fkChoice, 150);
  LCurrencies := TBookingUi.CodeChoices(FChoices, C_KIND_CURRENCY, '-');
  FRoomFields.SetChoices(C_FIELD_HOTEL, TBookingUi.FieldChoices(FChoices, C_KIND_HOTEL, False));
  FRoomFields.SetChoices(C_FIELD_BOARD, TBookingUi.FieldChoices(FChoices, C_KIND_BOARD, True));
  FRoomFields.SetChoices('sellingCurrencyID', LCurrencies);
  FRoomFields.SetChoices('buyingCurrencyID', LCurrencies);
  FRoomFields.SetChoices('operatorCurrencyID', LCurrencies);
  FRoomFields.SetChoices('recalculate', TBookingUi.YesNoChoices);
  FRoomFields.SetChoices('isHoneymoon', TBookingUi.YesNoChoices);
  FRoomFields.SetChoices('isCompanyCard', TBookingUi.YesNoChoices);
  FRoomFields.SetChoices('isExpedient', TBookingUi.YesNoChoices);
  FRoomFields.SetChoices('isDirectPayment', TBookingUi.YesNoChoices);
  FRoomFields.SetChoices('specialID', TBookingUi.FieldChoices(FChoices, C_KIND_SPECIAL, False, '-'));
  FRoomFields.SetChoices('invoicingID', TBookingUi.FieldChoices(FChoices, C_KIND_INVOICING, False, '-'));
  FRoomFields.Arrange;
  FRooms := TBookingSection.CreateFor(grdRooms, [TLocalizer.Caption(C_CAP_RESERVATION, 'Reservation'),
    TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'), TLocalizer.Caption(C_CAP_ROOM, 'Room'),
    TLocalizer.Caption(C_CAP_BOARD, 'Board'), TLocalizer.Caption(C_CAP_ARRIVAL_DATE, 'Arrival Date'),
    TLocalizer.Caption(C_CAP_DEPARTURE_DATE, 'Departure Date'), TLocalizer.Caption(C_CAP_GUESTS, 'Guests'),
    TLocalizer.Caption(C_CAP_SELLING, 'Selling Price')], [90, 0, 220, 70, 100, 100, 110, 120], FRoomFields);
  FRooms.OnFailed := ShowInfo;
  FRooms.OnShow   := RoomShown;
  FRooms.OnCells  :=
    function(AItem: TJSONObject): TArray<string>
    var
      LNumber: string;
    begin
      LNumber := TJsonHelper.Str(AItem, C_FIELD_ROOM_ID);
      if LNumber = '' then
        LNumber := TLocalizer.Caption(C_CAP_NEW, 'New');
      Result := [LNumber, FChoices.NameOf(C_KIND_HOTEL, TJsonHelper.Int(AItem, C_FIELD_HOTEL)), RoomName(AItem),
        FChoices.CodeOf(C_KIND_BOARD, TJsonHelper.Int(AItem, C_FIELD_BOARD)), TJsonHelper.Str(AItem, C_FIELD_ARRIVAL),
        TJsonHelper.Str(AItem, C_FIELD_DEPARTURE),
        TBookingDocument.NumberText(TJsonHelper.Find(AItem, C_FIELD_GUEST_NOS)),
        TBookingUi.Money(AItem, 'sellingAmount', FChoices, 'sellingCurrencyID')];
    end;
end;

procedure TfrmBookingEdit.BuildGuests;
begin
  FGuestFields := TFieldPanel.CreateIn(Self, tabGuests, alBottom, nil);
  FGuestFields.Add(C_FIELD_GUEST_NO, '#', fkInteger, 50);
  FGuestFields.Add(C_FIELD_GUEST_TYPE, TLocalizer.Caption(C_CAP_TYPE, 'Type'), fkChoice, 110);
  FGuestFields.Add('titleID', TLocalizer.Caption(C_CAP_TITLE, 'Title'), fkChoice, 110);
  FGuestFields.Add('lastName', TLocalizer.Caption(C_CAP_SURNAME, 'Surname'), fkText, 210, 120);
  FGuestFields.Add('firstName', TLocalizer.Caption(C_CAP_NAME, 'Name'), fkText, 210, 40);
  FGuestFields.Add('nationalityID', TLocalizer.Caption(C_CAP_NATIONALITY, 'Nationality'), fkChoice, 190);
  FGuestFields.Add('birthDate', TLocalizer.Caption(C_CAP_BIRTH_DATE, 'Birth Date'), fkDate, 100);
  FGuestFields.Add('age', TLocalizer.Caption(C_CAP_AGE, 'Age'), fkInteger, 60);
  FGuestFields.Add('passport', TLocalizer.Caption(C_CAP_PASSPORT, 'Passport'), fkText, 150, 20);
  FGuestFields.Add('phone', TLocalizer.Caption(C_CAP_PHONE, 'Phone'), fkText, 150, 20);
  FGuestFields.Add('email', TLocalizer.Caption(C_CAP_EMAIL, 'E-Mail'), fkText, 230, 80);
  FGuestFields.SetChoices(C_FIELD_GUEST_TYPE, [TFieldChoice.Create(C_GUEST_ADULT, GuestType(C_GUEST_ADULT)),
    TFieldChoice.Create(C_GUEST_CHILD, GuestType(C_GUEST_CHILD)),
    TFieldChoice.Create(C_GUEST_INFANT, GuestType(C_GUEST_INFANT))]);
  FGuestFields.SetChoices('titleID', TBookingUi.FieldChoices(FChoices, C_KIND_TITLE, False, '-'));
  FGuestFields.SetChoices('nationalityID', TBookingUi.FieldChoices(FChoices, C_KIND_COUNTRY, False, '-'));
  FGuestFields.Arrange;
  FGuests := TBookingSection.CreateFor(grdGuests, ['#', TLocalizer.Caption(C_CAP_TYPE, 'Type'),
    TLocalizer.Caption(C_CAP_TITLE, 'Title'), TLocalizer.Caption(C_CAP_SURNAME, 'Surname'),
    TLocalizer.Caption(C_CAP_NAME, 'Name'), TLocalizer.Caption(C_CAP_BIRTH_DATE, 'Birth Date'),
    TLocalizer.Caption(C_CAP_AGE, 'Age')], [40, 100, 90, 0, 260, 110, 60], FGuestFields);
  FGuests.OnFailed := ShowInfo;
  FGuests.OnCells  :=
    function(AItem: TJSONObject): TArray<string>
    begin
      Result := [TJsonHelper.Str(AItem, C_FIELD_GUEST_NO), GuestType(TJsonHelper.Int(AItem, C_FIELD_GUEST_TYPE)),
        FChoices.NameOf(C_KIND_TITLE, TJsonHelper.Int(AItem, 'titleID')), TJsonHelper.Str(AItem, 'lastName'),
        TJsonHelper.Str(AItem, 'firstName'), TJsonHelper.Str(AItem, 'birthDate'), TJsonHelper.Str(AItem, 'age')];
    end;
end;

procedure TfrmBookingEdit.BuildFlights;
begin
  FFlightFields := TFieldPanel.CreateIn(Self, tabFlights, alBottom, nil);
  FFlightFields.Add(C_FIELD_DIRECTION, TLocalizer.Caption(C_CAP_DIRECTION, 'Direction'), fkChoice, 120);
  FFlightFields.Add(C_FIELD_FLIGHT_DATE, TLocalizer.Caption(C_CAP_FLIGHT_DATE, 'Flight Date'), fkDate, 100);
  FFlightFields.Add('flightCode', TLocalizer.Caption(C_CAP_FLIGHT, 'Flight'), fkText, 110, 12);
  FFlightFields.Add('portFrom', TLocalizer.Text('Bookings.PortFrom', 'From Airport'), fkText, 110, 4);
  FFlightFields.Add('portTo', TLocalizer.Text('Bookings.PortTo', 'To Airport'), fkText, 110, 4);
  FFlightFields.Add('takeOff', TLocalizer.Text('Bookings.TakeOff', 'Take Off'), fkTime, 80);
  FFlightFields.Add('landing', TLocalizer.Caption(C_CAP_LANDING, 'Landing'), fkTime, 80);
  FFlightFields.Add('isNextDay', TLocalizer.Text('Bookings.NextDay', 'Lands Next Day'), fkChoice, 130);
  FFlightFields.Add(C_FIELD_GUEST_NOS, TLocalizer.Text('Bookings.GuestNos', 'Guest Numbers'), fkText, 160, 100);
  FFlightFields.SetChoices(C_FIELD_DIRECTION, [
    TFieldChoice.Create(C_DIRECTION_ARRIVAL, DirectionText(C_DIRECTION_ARRIVAL)),
    TFieldChoice.Create(C_DIRECTION_RETURN, DirectionText(C_DIRECTION_RETURN))]);
  FFlightFields.SetChoices('isNextDay', TBookingUi.YesNoChoices);
  FFlightFields.Arrange;
  FFlights := TBookingSection.CreateFor(grdFlights, [TLocalizer.Caption(C_CAP_DIRECTION, 'Direction'),
    TLocalizer.Caption(C_CAP_FLIGHT_DATE, 'Flight Date'), TLocalizer.Caption(C_CAP_FLIGHT, 'Flight'),
    TLocalizer.Text('Bookings.PortFrom', 'From Airport'), TLocalizer.Text('Bookings.PortTo', 'To Airport'),
    TLocalizer.Text('Bookings.TakeOff', 'Take Off'), TLocalizer.Caption(C_CAP_LANDING, 'Landing'),
    TLocalizer.Caption(C_CAP_GUESTS, 'Guests')], [110, 110, 110, 120, 120, 90, 90, 0], FFlightFields);
  FFlights.EmptyListIsAll := True;
  FFlights.OnFailed       := ShowInfo;
  FFlights.OnCells        :=
    function(AItem: TJSONObject): TArray<string>
    begin
      Result := [DirectionText(TJsonHelper.Int(AItem, C_FIELD_DIRECTION)), TJsonHelper.Str(AItem, C_FIELD_FLIGHT_DATE),
        TJsonHelper.Str(AItem, 'flightCode'), TJsonHelper.Str(AItem, 'portFrom'), TJsonHelper.Str(AItem, 'portTo'),
        TJsonHelper.Str(AItem, 'takeOff'), TJsonHelper.Str(AItem, 'landing'),
        TBookingDocument.NumberText(TJsonHelper.Find(AItem, C_FIELD_GUEST_NOS))];
    end;
end;

procedure TfrmBookingEdit.FormShow(Sender: TObject);
begin
  // Pencere başka ölçekteki ekranda açıldıysa boyu değişmiştir.
  TBookingUi.FitForm(Self);
  SizeGrids;
  RetryLoad(Sender);
end;

procedure TfrmBookingEdit.FormResize(Sender: TObject);
begin
  SizeGrids;
end;

procedure TfrmBookingEdit.pgcItemsChange(Sender: TObject);
begin
  SizeGrids;
end;

// İçerik alana sığıyorsa tablo kalan yeri alır; sığmıyorsa en küçük tabloyla birlikte kayar.
procedure TfrmBookingEdit.SizeBody;
var
  LFields: TFieldPanel;
  LNeed: Integer;
  LPass: Integer;
begin
  if (FHeaderFields = nil) or (FSaveFields = nil) or (FFlightFields = nil) then
    Exit;
  LFields := FRoomFields;
  if pgcItems.ActivePage = tabGuests then
    LFields := FGuestFields
  else if pgcItems.ActivePage = tabFlights then
    LFields := FFlightFields;
  // İkinci geçiş: kaydırma çubuğu belirince alanlar daralan yere yeniden dizilmiş olur.
  for LPass := 1 to 2 do
  begin
    LNeed := FHeaderFields.Height + FSaveFields.Height + LFields.Height + pnlRoomButtons.Height +
      MulDiv(C_TAB_HEIGHT + C_MIN_GRID_HEIGHT, CurrentPPI, C_BASE_PPI);
    pnlBody.Height := Max(sbxBody.ClientHeight, LNeed);
  end;
end;

procedure TfrmBookingEdit.SizeGrids;
var
  LSection: TBookingSection;
begin
  SizeBody;
  for LSection in TArray<TBookingSection>.Create(FRooms, FGuests, FFlights) do
  begin
    if LSection <> nil then
      LSection.SizeColumns;
  end;
  if FState <> nil then
    FState.FitToHost;
end;

procedure TfrmBookingEdit.SetPending(ADelta: Integer);
begin
  FPending := Max(0, FPending + ADelta);
  UpdateButtons;
end;

procedure TfrmBookingEdit.UpdateButtons;
begin
  btnSave.Enabled         := FIsReady and (FPending = 0);
  btnCancel.Enabled       := FPending = 0;
  btnAddRoom.Enabled      := FIsReady;
  btnAddGuest.Enabled     := FIsReady;
  btnAddFlight.Enabled    := FIsReady;
  // Kaydedilmiş oda silinmez, iptal edilir.
  btnDeleteRoom.Enabled   := FIsReady and (FRooms.Current <> nil) and
    (TJsonHelper.Int(FRooms.Current, C_FIELD_ROOM_ID) = C_NO_ID);
  btnDeleteGuest.Enabled  := FIsReady and (FDocument.Guests.Count > 0);
  btnDeleteFlight.Enabled := FIsReady and (FDocument.Flights.Count > 0);
end;

procedure TfrmBookingEdit.ShowInfo(const AText: string);
begin
  lblInfo.Caption := AText;
  lblInfo.Hint    := AText;
end;

procedure TfrmBookingEdit.RetryLoad(Sender: TObject);
begin
  if FBookingID <> C_NO_ID then
    LoadBooking
  else
  begin
    FDocument.StartNew(FormatDateTime(C_ISO_DATE, Date));
    ShowDocument;
    btnAddRoomClick(Sender);
  end;
end;

procedure TfrmBookingEdit.LoadBooking;
var
  LBookingID: Integer;
  LCanReadGuests: Boolean;
  LClient: THVApiClient;
  LLanguage: string;
  LSelf: TfrmBookingEdit;
begin
  LClient        := TAppContext.Client;
  LBookingID     := FBookingID;
  LLanguage      := TLocalizer.Language;
  // Kopyalayanın misafir bilgisini okuma yetkisi yoksa kopyaya yalnızca kartın adları gelir.
  LCanReadGuests := TUserGrants.Can(C_FORM_BOOKING_ENTRY, gaUpdate);
  LSelf          := Self;
  FState.ShowState(vsLoading);
  SetPending(1);
  TBookingUi.Run(
    function: string
    var
      LCard: string;
      LGuests: string;
    begin
      // Sürüm kartınkidir: arada misafirler değişirse kaydetme 409 ile durur, eski liste yazılmaz.
      LCard   := LClient.GetBooking(LBookingID, LLanguage);
      LGuests := 'null';
      if LCanReadGuests then
        LGuests := LClient.GetBookingGuests(LBookingID);
      Result := Format('{"%s":%s,"%s":%s}', [C_PART_CARD, LCard, C_PART_GUESTS, LGuests]);
    end,
    procedure(const AResult: string; const AError: string; AState: TViewState)
    begin
      LSelf.BookingLoaded(AResult, AError, AState);
    end);
end;

procedure TfrmBookingEdit.BookingLoaded(const AResult: string; const AError: string; AState: TViewState);
var
  LCard: TJSONValue;
  LGuests: TJSONValue;
  LGuestText: string;
  LRoot: TJSONValue;
begin
  SetPending(-1);
  if AError <> '' then
  begin
    FState.ShowError(AState, AError);
    Exit;
  end;
  LRoot := TJSONObject.ParseJSONValue(AResult);
  try
    LCard      := nil;
    LGuestText := '';
    if LRoot is TJSONObject then
    begin
      LCard   := TJsonHelper.Find(TJSONObject(LRoot), C_PART_CARD);
      LGuests := TJsonHelper.Find(TJSONObject(LRoot), C_PART_GUESTS);
      if LGuests is TJSONObject then
        LGuestText := LGuests.ToJSON;
    end;
    if LCard is TJSONObject then
    begin
      FDocument.LoadCard(LCard.ToJSON, LGuestText, FIsCopy, FormatDateTime(C_ISO_DATE, Date));
      ShowDocument;
    end
    else
      FState.ShowState(vsEmpty);
  finally
    LRoot.Free;
  end;
end;

procedure TfrmBookingEdit.ShowDocument;
begin
  FIsReady := True;
  FState.ShowState(vsData);
  ReadHeader;
  FRooms.SetItems(FDocument.Rooms);
  FGuests.SetItems(FDocument.Guests);
  FFlights.SetItems(FDocument.Flights);
  FSaveFields.LoadRow(nil);
  SizeGrids;
  UpdateButtons;
end;

// Opsiyonun bitişi UTC saklanır, bilgisayarın saatiyle tarih ve saat olarak gösterilir.
procedure TfrmBookingEdit.ReadHeader;
var
  LLocal: string;
  LRow: TJSONObject;
begin
  LRow := FDocument.Header.Clone as TJSONObject;
  try
    LLocal := TJsonHelper.LocalTimeText(TJsonHelper.Str(LRow, C_FIELD_OPTION_UNTIL));
    TBookingDocument.SetField(LRow, C_FIELD_OPTION_DATE, TJSONString.Create(Copy(LLocal, 1, C_ISO_DATE_LENGTH)));
    TBookingDocument.SetField(LRow, C_FIELD_OPTION_TIME,
      TJSONString.Create(Copy(LLocal, C_TIME_START, C_TIME_LENGTH)));
    FHeaderFields.LoadRow(LRow);
  finally
    LRow.Free;
  end;
end;

procedure TfrmBookingEdit.WriteHeader;
var
  LBody: TJSONObject;
  LLocal: string;
  LPair: TJSONPair;
  LUntil: string;
begin
  LBody := TJSONObject.Create;
  try
    FHeaderFields.WriteTo(LBody);
    LLocal := TJsonHelper.LocalTimeText(TJsonHelper.Str(FDocument.Header, C_FIELD_OPTION_UNTIL));
    LUntil := TBookingTexts.LocalToUtc(TJsonHelper.Str(LBody, C_FIELD_OPTION_DATE),
      TJsonHelper.Str(LBody, C_FIELD_OPTION_TIME));
    // Ekranda saniye yoktur: dakikası aynıysa kayıttaki bitiş değişmez.
    if Copy(LLocal, 1, C_MINUTE_LENGTH) <> Copy(TJsonHelper.LocalTimeText(LUntil), 1, C_MINUTE_LENGTH) then
    begin
      if LUntil = '' then
        TBookingDocument.SetField(FDocument.Header, C_FIELD_OPTION_UNTIL, nil)
      else
        TBookingDocument.SetField(FDocument.Header, C_FIELD_OPTION_UNTIL, TJSONString.Create(LUntil));
    end;
    LBody.RemovePair(C_FIELD_OPTION_DATE).Free;
    LBody.RemovePair(C_FIELD_OPTION_TIME).Free;
    for LPair in LBody do
      TBookingDocument.SetField(FDocument.Header, LPair.JsonString.Value, LPair.JsonValue.Clone as TJSONValue);
  finally
    LBody.Free;
  end;
end;

function TfrmBookingEdit.TryCommit(out AMessage: string): Boolean;
begin
  Result := FHeaderFields.TryValidate(AMessage);
  if Result then
  begin
    if FHeaderFields.Dirty then
      WriteHeader;
    Result := FRooms.TryCommit(AMessage);
    if not Result then
      pgcItems.ActivePage := tabRooms;
  end;
  if Result then
  begin
    Result := FGuests.TryCommit(AMessage);
    if not Result then
      pgcItems.ActivePage := tabGuests;
  end;
  if Result then
  begin
    Result := FFlights.TryCommit(AMessage);
    if not Result then
      pgcItems.ActivePage := tabFlights;
  end;
end;

procedure TfrmBookingEdit.RoomShown(Sender: TObject);
begin
  LoadRooms(FRoomFields.ChoiceID(C_FIELD_HOTEL));
  UpdateButtons;
end;

// Otel değişince eski otelin odası seçili kalmaz.
procedure TfrmBookingEdit.RoomChanged(Sender: TObject);
begin
  if FRoomFields.LastField = C_FIELD_HOTEL then
  begin
    FRoomFields.SetChoices(C_FIELD_ROOM, nil);
    FRoomFields.SetChoiceID(C_FIELD_ROOM, C_NO_ID);
    LoadRooms(FRoomFields.ChoiceID(C_FIELD_HOTEL));
  end;
end;

procedure TfrmBookingEdit.LoadRooms(AHotelID: Integer);
var
  LClient: THVApiClient;
  LFilterJson: string;
  LHotelID: Integer;
  LRooms: TBookingChoices;
  LSelf: TfrmBookingEdit;
begin
  if AHotelID = C_NO_ID then
    FRoomFields.SetChoices(C_FIELD_ROOM, nil)
  else if FHotelRooms.TryGetValue(AHotelID, LRooms) then
    FRoomFields.SetChoices(C_FIELD_ROOM, TBookingUi.FieldChoices(LRooms, C_KIND_ROOM, True))
  else
  begin
    LRooms.Items := nil;
    FHotelRooms.Add(AHotelID, LRooms);
    LClient     := TAppContext.Client;
    LFilterJson := TBookingUi.ChoicesFilter(AHotelID);
    LHotelID    := AHotelID;
    LSelf       := Self;
    SetPending(1);
    TBookingUi.Run(
      function: string
      begin
        Result := LClient.EntityList(C_ENTITY_BOOKING_CHOICES, LFilterJson);
      end,
      procedure(const AResult: string; const AError: string; AState: TViewState)
      begin
        LSelf.RoomsLoaded(LHotelID, AResult, AError);
      end);
  end;
end;

procedure TfrmBookingEdit.RoomsLoaded(AHotelID: Integer; const AResult: string; const AError: string);
begin
  SetPending(-1);
  if AError <> '' then
  begin
    // Otel yeniden seçilince bir daha denenir.
    FHotelRooms.Remove(AHotelID);
    ShowInfo(AError);
  end
  else
  begin
    FHotelRooms.AddOrSetValue(AHotelID, TBookingChoices.FromJson(AResult));
    if FRoomFields.ChoiceID(C_FIELD_HOTEL) = AHotelID then
      LoadRooms(AHotelID);
    FRooms.RefreshCells;
  end;
end;

function TfrmBookingEdit.RoomName(AItem: TJSONObject): string;
var
  LRooms: TBookingChoices;
begin
  if not FHotelRooms.TryGetValue(TJsonHelper.Int(AItem, C_FIELD_HOTEL), LRooms) then
    LRooms.Items := nil;
  Result := LRooms.NameOf(C_KIND_ROOM, TJsonHelper.Int(AItem, C_FIELD_ROOM));
end;

// Yeni oda, son odanın otelini, pansiyonunu ve tarihlerini alır.
procedure TfrmBookingEdit.btnAddRoomClick(Sender: TObject);
var
  LField: string;
  LItem: TJSONObject;
  LLast: TJSONObject;
  LMessage: string;
begin
  if not FRooms.TryCommit(LMessage) then
  begin
    ShowInfo(LMessage);
    Exit;
  end;
  LItem := TJSONObject.Create;
  if FDocument.Rooms.Count > 0 then
  begin
    LLast := FDocument.Rooms.Last;
    for LField in TArray<string>.Create(C_FIELD_HOTEL, C_FIELD_BOARD, C_FIELD_ARRIVAL, C_FIELD_DEPARTURE) do
    begin
      if TJsonHelper.Find(LLast, LField) <> nil then
        LItem.AddPair(LField, TJsonHelper.Find(LLast, LField).Clone as TJSONValue);
    end;
  end;
  FRooms.Add(LItem);
  UpdateButtons;
end;

procedure TfrmBookingEdit.btnDeleteRoomClick(Sender: TObject);
begin
  FRooms.DeleteCurrent;
  UpdateButtons;
end;

procedure TfrmBookingEdit.btnAddGuestClick(Sender: TObject);
var
  LGuest: TJSONObject;
  LItem: TJSONObject;
  LMessage: string;
  LNumber: Integer;
begin
  // Numara, yazılmakta olan satır da sayılarak verilir.
  if not FGuests.TryCommit(LMessage) then
  begin
    ShowInfo(LMessage);
    Exit;
  end;
  LNumber := 0;
  for LGuest in FDocument.Guests do
    LNumber := Max(LNumber, TJsonHelper.Int(LGuest, C_FIELD_GUEST_NO));
  LItem := TJSONObject.Create;
  LItem.AddPair(C_FIELD_GUEST_NO, TJSONNumber.Create(LNumber + 1));
  LItem.AddPair(C_FIELD_GUEST_TYPE, TJSONNumber.Create(C_GUEST_ADULT));
  FGuests.Add(LItem);
  UpdateButtons;
end;

procedure TfrmBookingEdit.btnDeleteGuestClick(Sender: TObject);
begin
  FGuests.DeleteCurrent;
  UpdateButtons;
end;

// İlk uçuş geliştir ve ilk odanın girişine, ikincisi dönüştür ve çıkışına açılır.
procedure TfrmBookingEdit.btnAddFlightClick(Sender: TObject);
var
  LDirection: Integer;
  LItem: TJSONObject;
  LMessage: string;
  LSource: string;
begin
  if not FRooms.TryCommit(LMessage) or not FFlights.TryCommit(LMessage) then
  begin
    ShowInfo(LMessage);
    Exit;
  end;
  LDirection := C_DIRECTION_ARRIVAL;
  LSource    := C_FIELD_ARRIVAL;
  if FDocument.Flights.Count > 0 then
  begin
    LDirection := C_DIRECTION_RETURN;
    LSource    := C_FIELD_DEPARTURE;
  end;
  LItem := TJSONObject.Create;
  LItem.AddPair(C_FIELD_DIRECTION, TJSONNumber.Create(LDirection));
  if (FDocument.Rooms.Count > 0) and (TJsonHelper.Str(FDocument.Rooms[0], LSource) <> '') then
    LItem.AddPair(C_FIELD_FLIGHT_DATE, TJsonHelper.Str(FDocument.Rooms[0], LSource));
  FFlights.Add(LItem);
  UpdateButtons;
end;

procedure TfrmBookingEdit.btnDeleteFlightClick(Sender: TObject);
begin
  FFlights.DeleteCurrent;
  UpdateButtons;
end;

procedure TfrmBookingEdit.btnSaveClick(Sender: TObject);
var
  LBody: string;
  LBookingID: Integer;
  LClient: THVApiClient;
  LMessage: string;
  LOverride: string;
  LReasonID: Integer;
  LSelf: TfrmBookingEdit;
begin
  if not FIsReady or (FPending > 0) then
    Exit;
  if TryCommit(LMessage) and (FDocument.BookingID <> C_NO_ID) then
  begin
    if FDocument.HasClearedDate then
      LMessage := TLocalizer.Text('Bookings.DateCleared',
        'The sales, arrival and departure dates and the end of an option cannot be left empty.')
    else if not FDocument.HasChanges then
      LMessage := TLocalizer.Text('Bookings.NoChanges', 'Nothing was changed.');
  end;
  ShowInfo(LMessage);
  if LMessage <> '' then
    Exit;
  LReasonID := C_NO_ID;
  if FDocument.BookingID <> C_NO_ID then
    LReasonID := FSaveFields.ChoiceID(C_FIELD_REASON);
  LOverride := '';
  if TUserGrants.Can(C_FORM_BOOKING_ENTRY, gaSupervise) then
    LOverride := FSaveFields.Value(C_FIELD_OVERRIDE);
  LBody      := FDocument.SaveJson(LReasonID, FSaveFields.Value(C_FIELD_NOTES), LOverride);
  LBookingID := FDocument.BookingID;
  LClient    := TAppContext.Client;
  LSelf      := Self;
  SetPending(1);
  TBookingUi.Run(
    function: string
    begin
      Result := LClient.SaveBooking(LBookingID, LBody);
    end,
    procedure(const AResult: string; const AError: string; AState: TViewState)
    begin
      LSelf.Saved(AResult, AError, AState);
    end);
end;

procedure TfrmBookingEdit.Saved(const AResult: string; const AError: string; AState: TViewState);
var
  LIsRepeated: Boolean;
  LRoot: TJSONValue;
  LText: string;
  LWarnings: string;
begin
  SetPending(-1);
  if AError <> '' then
  begin
    LText := AError;
    // Yanıt gelmediyse kayıt yapılmış olabilir; yeni kayıt aynı istek numarasıyla yinelenir (uBookingDocument).
    if (AState = vsOffline) and (FDocument.BookingID = C_NO_ID) then
      LText := Format('%s %s', [AError, TLocalizer.Text('Bookings.SaveAgain',
        'The reservation may have been saved. Save again: it will not be recorded twice.')])
    else if AState = vsOffline then
      LText := Format('%s %s', [AError, TLocalizer.Text('Bookings.CheckSaved',
        'The reservation may have been saved: check the list before you save again.')]);
    ShowInfo(LText);
    Exit;
  end;
  LText       := '';
  LIsRepeated := False;
  LRoot       := TJSONObject.ParseJSONValue(AResult);
  try
    if LRoot is TJSONObject then
    begin
      FSavedID := TJsonHelper.Int(TJSONObject(LRoot), 'bookingID');
      LIsRepeated := TBookingUi.Flag(TJSONObject(LRoot), 'isRepeated');
      if not LIsRepeated and TBookingUi.Flag(TJSONObject(LRoot), 'isExisting') then
        LText := Format(TLocalizer.Text('Bookings.AlreadyExists',
          'The operator already has this voucher in reservation %d. Nothing was saved.'), [FSavedID]);
    end;
  finally
    LRoot.Free;
  end;
  if LText <> '' then
  begin
    // Var olan kayıt açılmaz: girilenler kaybolmasın, voucher düzeltilebilsin.
    FSavedID := C_NO_ID;
    ShowInfo(LText);
    Exit;
  end;
  LWarnings := TBookingTexts.SaveWarnings(AResult);
  if LIsRepeated then
    TfrmMessage.Execute(0, 1, Format(TLocalizer.Text('Bookings.AlreadySaved', 'Your first attempt was already ' +
      'saved as reservation %d. Changes made after it are not in the reservation.'), [FSavedID]), LWarnings)
  else if LWarnings <> '' then
    TfrmMessage.Execute(0, 1, TLocalizer.Text('Bookings.SavedWithWarnings',
      'The reservation was saved. Please check these rooms.'), LWarnings);
  ModalResult := mrOk;
end;

procedure TfrmBookingEdit.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
var
  LIsChanged: Boolean;
begin
  // Yanıt pencereye döneceği için istek sürerken pencere kapatılmaz.
  CanClose := FPending = 0;
  if CanClose and FIsReady and (FSavedID = C_NO_ID) then
  begin
    LIsChanged := FHeaderFields.Dirty or FRooms.IsDirty or FGuests.IsDirty or FFlights.IsDirty or
      FDocument.HasChanges;
    if LIsChanged then
      CanClose := TfrmMessage.Confirm(C_MESSAGE_DISCARD, C_CONFIRM_FOCUS_NO,
        TLocalizer.Message(C_MESSAGE_DISCARD, 'There are unsaved changes. Discard them?'));
  end;
end;

end.
