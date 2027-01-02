unit fTicketEdit;

interface

uses
  System.SysUtils,
  System.JSON,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  uFieldPanel,
  uTicketChoices;

type
  /// Oteldeki misafirler listesinin bir odası: seçilince bilete rezervasyonun misafirleri kopyalanır.
  TTicketRoom = record
    RoomID: Integer;
    OperatorID: Integer;
    Voucher: string;
    ClientName: string;
    Name: string;
    Adult: Integer;
    Child: Integer;
    Infant: Integer;
  end;

  /// Tur bileti giriş penceresi (Sql\152 CrudTicketSales). Rehber seçilince boş biletleri ve o gün misafiri olan
  /// otelleri, otel seçilince oteldeki misafirleri okunur; tur, otel, operatör ya da tarih değişince fiyat ve alış
  /// saati yeniden sorulur. Fiyatı kaydederken sunucu yazar, penceredeki tutar bilgidir.
  TfrmTicketEdit = class(TForm)
    pnlFooter: TPanel;
    lblPrice: TLabel;
    lblInfo: TLabel;
    btnSave: TButton;
    btnCancel: TButton;
    procedure btnSaveClick(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
  strict private
    FChoices: TTicketChoices;
    FFields: TFieldPanel;
    FID: Integer;
    FPending: Integer;
    FPriceGen: Integer;
    FResultID: Integer;
    FRooms: TArray<TTicketRoom>;
    FRoomsGen: Integer;
    FRowVersion: string;
    FSaving: Boolean;
    FSourceID: Integer;
    FTicketsGen: Integer;
    FTicketCode: string;
    FTicketID: Integer;
    procedure AddFields;
    procedure ApplyRoom;
    function ConfirmEmpty: Boolean;
    function DataJson: string;
    function DateValue(const AName: string): string;
    procedure FieldChanged(Sender: TObject);
    procedure LoadGuide;
    procedure LoadPrice(ASetPickup: Boolean);
    procedure LoadRooms;
    procedure PriceLoaded(const AJson: string; const AError: string; ASetPickup: Boolean);
    function PriceFilter: string;
    procedure Request(const AFilterJson: string; const ADone: TProc<string, string>);
    procedure RoomsLoaded(const AJson: string);
    procedure SaveFinished(const AResult: string; const AError: string);
    procedure SetHotels(const AGuideHotels: TArray<TFieldChoice>);
    procedure SetValues(const ANames: TArray<string>; const AValues: TArray<string>);
    procedure Setup(AChoices: TTicketChoices; AItem: TJSONObject; ASourceID: Integer);
    procedure TicketsLoaded(const AJson: string);
    procedure UpdateState;
  public
    /// Bileti açar ve kaydedilen satışın numarasını döndürür (vazgeçilirse 0). AItem listenin satırıdır; nil ise yeni
    /// bilet. ASourceID verilirse AItem'in misafirlerine yeni bilet yazılır.
    class function Execute(AChoices: TTicketChoices; AItem: TJSONObject; ASourceID: Integer = 0): Integer; static;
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
  uContractTexts,
  uFormRequest,
  uJsonHelper,
  uLocalizer,
  uNavPane,
  fMessage;

const
  C_ENTITY          = 'ticketsales';
  // GetTicketSalesList @View: 2 rehberin otelleri, 3 oteldeki misafirler, 4 boş biletler, 5 fiyat ve alış saati.
  C_VIEW_HOTELS     = 2;
  C_VIEW_ROOMS      = 3;
  C_VIEW_TICKETS    = 4;
  C_VIEW_PRICE      = 5;
  C_FIELD_GUIDE     = 'GuideID';
  C_FIELD_TICKET    = 'TicketID';
  C_FIELD_CODE      = 'TicketCode';
  C_FIELD_TOUR      = 'ExcursionID';
  C_FIELD_HOTEL     = 'HotelID';
  C_FIELD_OPERATOR  = 'OperatorID';
  C_FIELD_ROOM      = 'BookingRoomID';
  C_FIELD_CLIENT    = 'ClientName';
  C_FIELD_VOUCHER   = 'Voucher';
  C_FIELD_ROOM_NO   = 'RoomNumber';
  C_FIELD_PICKUP    = 'PickupTime';
  C_FIELD_SOLD      = 'SoldDate';
  C_FIELD_TOUR_DATE = 'TourDate';
  C_FIELD_SELLING   = 'SellingID';
  C_FIELD_AMOUNT    = 'SellingAmount';
  C_FIELD_CURRENCY  = 'CurrencyID';
  C_FIELD_PAYMENT   = 'PaymentID';
  C_FIELD_PROVISION = 'Provision';
  C_FIELD_ADULT     = 'Adult';
  C_FIELD_CHILD     = 'Child';
  C_FIELD_INFANT    = 'Infant';
  C_FIELD_NOTES     = 'Notes';
  C_FIELD_VERSION   = 'RowVersion';
  C_CAP_GUIDE       = 12287;   // Guide (Rehber)
  C_CAP_TICKET      = 15721;   // Ticket No
  C_CAP_TOUR        = 11092;   // Tour (Tur)
  C_CAP_HOTEL       = 10097;   // Hotel (Otel)
  C_CAP_OPERATOR    = 11047;   // Operator
  C_CAP_CLIENT      = 10528;   // Client Name
  C_CAP_VOUCHER     = 10096;   // Voucher
  C_CAP_ROOM_NO     = 12509;   // Room Nr
  C_CAP_PICKUP      = 10955;   // Pick up time
  C_CAP_SOLD        = 11081;   // Sales Date
  C_CAP_TOUR_DATE   = 15782;   // Tour Date
  C_CAP_SELLING     = 12043;   // Selling Type
  C_CAP_PRICE       = 12067;   // Price
  C_CAP_CURRENCY    = 11890;   // Currency
  C_CAP_PAYMENT     = 12074;   // Type of Payment
  C_CAP_PROVISION   = 10970;   // Provision number
  C_CAP_ADULT       = 12275;   // Adult
  C_CAP_CHILD       = 10675;   // Child
  C_CAP_INFANT      = 10676;   // Infant
  C_CAP_NOTES       = 10243;   // Notes
  C_CAP_AMOUNT      = 12105;   // Amount
  C_CAP_LOADING     = 23713;   // Loading...
  C_MESSAGE_ROOM    = 21314;   // oda numarası boş
  C_MESSAGE_PICKUP  = 23318;   // alış saati boş
  C_CONFIRM_NO      = 2;
  C_SELLING_NORMAL  = 14184;
  C_SELLING_MANUAL  = 14185;
  C_SELLING_FREE    = 14186;
  C_PAYMENT_CASH    = 16418;
  C_DEFAULT_ADULT   = 2;
  C_NO_ID           = 0;
  C_WIDTH_CHOICE    = 240;
  C_WIDTH_ROOMS     = 494;
  C_WIDTH_DATE      = 110;
  C_WIDTH_SHORT     = 100;
  C_WIDTH_COUNT     = 60;
  C_WIDTH_NOTES     = 748;
  C_MAX_CLIENT      = 180;
  C_MAX_VOUCHER     = 40;
  C_MAX_ROOM        = 12;
  C_MAX_PROVISION   = 20;
  C_MAX_NOTES       = 1000;

class function TfrmTicketEdit.Execute(AChoices: TTicketChoices; AItem: TJSONObject; ASourceID: Integer): Integer;
var
  LForm: TfrmTicketEdit;
begin
  LForm := TfrmTicketEdit.Create(Application);
  try
    LForm.Setup(AChoices, AItem, ASourceID);
    if LForm.ShowModal = mrOk then
      Result := LForm.FResultID
    else
      Result := C_NO_ID;
  finally
    LForm.Free;
  end;
end;

procedure TfrmTicketEdit.Setup(AChoices: TTicketChoices; AItem: TJSONObject; ASourceID: Integer);
var
  LName: string;
  LToday: string;
  LValues: TJSONObject;
begin
  FChoices  := AChoices;
  FSourceID := ASourceID;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlFooter, C_NAV_COLOR_CONTENT);
  Color              := C_NAV_COLOR_CONTENT;
  lblInfo.Font.Color := C_NAV_COLOR_SUBTLE;
  LToday             := FormatDateTime('yyyy-mm-dd', Date);
  if (AItem <> nil) and (ASourceID = C_NO_ID) then
  begin
    FID         := TJsonHelper.Int(AItem, 'TicketSaleID');
    FTicketID   := TJsonHelper.Int(AItem, C_FIELD_TICKET);
    FTicketCode := TJsonHelper.Str(AItem, C_FIELD_CODE);
    FRowVersion := TJsonHelper.Str(AItem, C_FIELD_VERSION);
    Caption     := TLocalizer.Caption(C_CAP_TICKET, 'Ticket No') + ' | ' + FTicketCode;
  end
  else if ASourceID <> C_NO_ID then
    Caption := TLocalizer.Text('TicketSales.SameClients', 'Same Clients') + ' | ' +
      TJsonHelper.Str(AItem, C_FIELD_CLIENT)
  else
    Caption := TLocalizer.Text('TicketSales.NewTicket', 'New Ticket');
  // Alanların dizilişi pencerenin genişliğine bağlıdır.
  HandleNeeded;
  AddFields;
  LValues := TJSONObject.Create;
  try
    if AItem <> nil then
    begin
      for LName in [C_FIELD_GUIDE, C_FIELD_HOTEL, C_FIELD_OPERATOR, C_FIELD_CLIENT, C_FIELD_VOUCHER, C_FIELD_ROOM_NO,
        C_FIELD_ADULT, C_FIELD_CHILD, C_FIELD_INFANT, C_FIELD_PAYMENT, C_FIELD_PROVISION] do
        LValues.AddPair(LName, TJsonHelper.Str(AItem, LName));
    end;
    if FID <> C_NO_ID then
    begin
      for LName in [C_FIELD_TICKET, C_FIELD_TOUR, C_FIELD_PICKUP, C_FIELD_SOLD, C_FIELD_TOUR_DATE, C_FIELD_SELLING,
        C_FIELD_NOTES] do
        LValues.AddPair(LName, TJsonHelper.Str(AItem, LName));
      if TJsonHelper.Int(AItem, C_FIELD_SELLING) = C_SELLING_MANUAL then
      begin
        LValues.AddPair(C_FIELD_AMOUNT, TJsonHelper.Str(AItem, C_FIELD_AMOUNT));
        LValues.AddPair(C_FIELD_CURRENCY, TJsonHelper.Str(AItem, C_FIELD_CURRENCY));
      end;
    end
    else
    begin
      LValues.AddPair(C_FIELD_SOLD, LToday);
      LValues.AddPair(C_FIELD_TOUR_DATE, FormatDateTime('yyyy-mm-dd', IncDay(Date)));
      LValues.AddPair(C_FIELD_SELLING, IntToStr(C_SELLING_NORMAL));
      if AItem = nil then
      begin
        LValues.AddPair(C_FIELD_PAYMENT, IntToStr(C_PAYMENT_CASH));
        LValues.AddPair(C_FIELD_ADULT, IntToStr(C_DEFAULT_ADULT));
        LValues.AddPair(C_FIELD_CHILD, '0');
        LValues.AddPair(C_FIELD_INFANT, '0');
      end;
    end;
    SetHotels(nil);
    if FTicketID <> C_NO_ID then
      FFields.SetChoices(C_FIELD_TICKET, [TFieldChoice.Create(FTicketID, FTicketCode)]);
    FFields.LoadRow(LValues);
  finally
    LValues.Free;
  end;
  ClientHeight := FFields.Height + pnlFooter.Height;
  UpdateState;
  LoadGuide;
  LoadPrice(False);
end;

procedure TfrmTicketEdit.AddFields;

  procedure AddChoice(const AName: string; const ACaption: string; AWidth: Integer;
    const AItems: TArray<TFieldChoice>);
  begin
    FFields.Add(AName, ACaption, fkChoice, AWidth);
    FFields.SetChoices(AName, AItems);
  end;

begin
  FFields          := TFieldPanel.CreateIn(Self, Self, alTop, FieldChanged);
  FFields.TabOrder := 0;
  AddChoice(C_FIELD_GUIDE, TLocalizer.Caption(C_CAP_GUIDE, 'Guide'), C_WIDTH_CHOICE, FChoices.Choices('Guide'));
  AddChoice(C_FIELD_TICKET, TLocalizer.Caption(C_CAP_TICKET, 'Ticket No'), C_WIDTH_DATE, nil);
  FFields.Add(C_FIELD_SOLD, TLocalizer.Caption(C_CAP_SOLD, 'Sales Date'), fkDate, C_WIDTH_DATE);
  FFields.Add(C_FIELD_TOUR_DATE, TLocalizer.Caption(C_CAP_TOUR_DATE, 'Tour Date'), fkDate, C_WIDTH_DATE);
  AddChoice(C_FIELD_TOUR, TLocalizer.Caption(C_CAP_TOUR, 'Tour'), C_WIDTH_CHOICE, FChoices.Choices('Tour'));
  AddChoice(C_FIELD_HOTEL, TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'), C_WIDTH_CHOICE, nil);
  // Rezervasyonun misafirleri yalnızca yeni bilete kopyalanır.
  if (FID = C_NO_ID) and (FSourceID = C_NO_ID) then
    AddChoice(C_FIELD_ROOM, TLocalizer.Text('TicketSales.GuestsInHouse', 'Guests in House'), C_WIDTH_ROOMS, nil);
  FFields.Add(C_FIELD_CLIENT, TLocalizer.Caption(C_CAP_CLIENT, 'Client Name'), fkText, C_WIDTH_CHOICE, C_MAX_CLIENT);
  AddChoice(C_FIELD_OPERATOR, TLocalizer.Caption(C_CAP_OPERATOR, 'Operator'), C_WIDTH_CHOICE,
    FChoices.Choices('Operator'));
  FFields.Add(C_FIELD_VOUCHER, TLocalizer.Caption(C_CAP_VOUCHER, 'Voucher'), fkText, C_WIDTH_CHOICE, C_MAX_VOUCHER);
  FFields.Add(C_FIELD_ROOM_NO, TLocalizer.Caption(C_CAP_ROOM_NO, 'Room Nr'), fkText, C_WIDTH_SHORT, C_MAX_ROOM);
  FFields.Add(C_FIELD_PICKUP, TLocalizer.Caption(C_CAP_PICKUP, 'Pick up time'), fkTime, C_WIDTH_SHORT);
  FFields.Add(C_FIELD_ADULT, TLocalizer.Caption(C_CAP_ADULT, 'Adult'), fkInteger, C_WIDTH_COUNT);
  FFields.Add(C_FIELD_CHILD, TLocalizer.Caption(C_CAP_CHILD, 'Child'), fkInteger, C_WIDTH_COUNT);
  FFields.Add(C_FIELD_INFANT, TLocalizer.Caption(C_CAP_INFANT, 'Infant'), fkInteger, C_WIDTH_COUNT);
  AddChoice(C_FIELD_SELLING, TLocalizer.Caption(C_CAP_SELLING, 'Selling Type'), C_WIDTH_CHOICE,
    FChoices.Choices('Selling'));
  FFields.Add(C_FIELD_AMOUNT, TLocalizer.Caption(C_CAP_PRICE, 'Price'), fkDecimal, C_WIDTH_SHORT);
  AddChoice(C_FIELD_CURRENCY, TLocalizer.Caption(C_CAP_CURRENCY, 'Currency'), C_WIDTH_SHORT,
    FChoices.Choices('Currency', '-'));
  AddChoice(C_FIELD_PAYMENT, TLocalizer.Caption(C_CAP_PAYMENT, 'Type of Payment'), C_WIDTH_SHORT,
    FChoices.Choices('Payment'));
  FFields.Add(C_FIELD_PROVISION, TLocalizer.Caption(C_CAP_PROVISION, 'Provision number'), fkText, C_WIDTH_DATE,
    C_MAX_PROVISION);
  FFields.Add(C_FIELD_NOTES, TLocalizer.Caption(C_CAP_NOTES, 'Notes'), fkText, C_WIDTH_NOTES, C_MAX_NOTES);
  FFields.Arrange;
end;

// Rehberin o gün misafiri olan otelleri başta, bütün oteller arkasındadır.
procedure TfrmTicketEdit.SetHotels(const AGuideHotels: TArray<TFieldChoice>);
var
  LChoice: TFieldChoice;
  LChoices: TArray<TFieldChoice>;
  LGuide: TFieldChoice;
  LIsFirst: Boolean;
begin
  LChoices := AGuideHotels;
  for LChoice in FChoices.Choices('Hotel') do
  begin
    LIsFirst := False;
    for LGuide in AGuideHotels do
      LIsFirst := LIsFirst or (LGuide.ID = LChoice.ID);
    if not LIsFirst then
      LChoices := LChoices + [LChoice];
  end;
  FFields.SetChoices(C_FIELD_HOTEL, LChoices);
end;

// Yalnızca verilen alanlar değişir; diğerleri kutudaki halleriyle kalır.
procedure TfrmTicketEdit.SetValues(const ANames: TArray<string>; const AValues: TArray<string>);
var
  LIndex: Integer;
  LValues: TJSONObject;
begin
  LValues := TJSONObject.Create;
  try
    FFields.WriteTo(LValues);
    for LIndex := 0 to High(ANames) do
    begin
      LValues.RemovePair(ANames[LIndex]).Free;
      LValues.AddPair(ANames[LIndex], AValues[LIndex]);
    end;
    FFields.LoadRow(LValues);
  finally
    LValues.Free;
  end;
end;

function TfrmTicketEdit.DateValue(const AName: string): string;
var
  LDate: TDateTime;
begin
  Result := FFields.Value(AName);
  if not TryISO8601ToDate(Result, LDate) then
    Result := '';
end;

procedure TfrmTicketEdit.UpdateState;
begin
  btnSave.Enabled   := FPending = 0;
  btnCancel.Enabled := not FSaving;
end;

procedure TfrmTicketEdit.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Kayıt sürerken pencere kapatılmaz; okunan listeler atılabilir.
  CanClose := not FSaving;
end;

procedure TfrmTicketEdit.FieldChanged(Sender: TObject);
begin
  if FFields.LastField = C_FIELD_GUIDE then
  begin
    FFields.SetChoiceID(C_FIELD_TICKET, C_NO_ID);
    LoadGuide;
  end
  else if FFields.LastField = C_FIELD_HOTEL then
  begin
    LoadRooms;
    LoadPrice(True);
  end
  else if FFields.LastField = C_FIELD_ROOM then
    ApplyRoom
  else if FFields.LastField = C_FIELD_SOLD then
  begin
    LoadGuide;
    LoadPrice(False);
  end
  else if FFields.LastField = C_FIELD_TOUR then
    LoadPrice(True)
  else if (FFields.LastField = C_FIELD_OPERATOR) or (FFields.LastField = C_FIELD_TOUR_DATE) or
    (FFields.LastField = C_FIELD_SELLING) or (FFields.LastField = C_FIELD_ADULT) or
    (FFields.LastField = C_FIELD_CHILD) then
    LoadPrice(False);
end;

procedure TfrmTicketEdit.Request(const AFilterJson: string; const ADone: TProc<string, string>);
var
  LClient: THVApiClient;
  LDone: TProc<string, string>;
  LFilterJson: string;
  LSelf: TfrmTicketEdit;
begin
  LClient     := TAppContext.Client;
  LDone       := ADone;
  LFilterJson := AFilterJson;
  LSelf       := Self;
  Inc(FPending);
  UpdateState;
  TFormRequest.Run(Self,
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      Dec(LSelf.FPending);
      LSelf.UpdateState;
      LSelf.lblInfo.Caption := AError;
      LDone(AJson, AError);
    end);
end;

{ ---------- Rehber: boş biletler ve oteller ---------- }

procedure TfrmTicketEdit.LoadGuide;
var
  LGen: Integer;
  LGuide: Integer;
  LSelf: TfrmTicketEdit;
begin
  LGuide := FFields.ChoiceID(C_FIELD_GUIDE);
  Inc(FTicketsGen);
  if LGuide = C_NO_ID then
    Exit;
  LGen  := FTicketsGen;
  LSelf := Self;
  Request(Format('{"View":%d,"GuideID":%d}', [C_VIEW_TICKETS, LGuide]),
    procedure(AJson: string; AError: string)
    begin
      if (LGen = LSelf.FTicketsGen) and (AError = '') then
        LSelf.TicketsLoaded(AJson);
    end);
  if DateValue(C_FIELD_SOLD) = '' then
    Exit;
  Request(Format('{"Language":"%s","View":%d,"GuideID":%d,"DateFrom":"%s"}', [TLocalizer.Language, C_VIEW_HOTELS,
    LGuide, DateValue(C_FIELD_SOLD)]),
    procedure(AJson: string; AError: string)
    var
      LChoices: TArray<TFieldChoice>;
    begin
      if (LGen <> LSelf.FTicketsGen) or (AError <> '') then
        Exit;
      LChoices := nil;
      ReadItems(AJson,
        procedure(ARow: TJSONObject)
        begin
          LChoices := LChoices + [TFieldChoice.Create(TJsonHelper.Int(ARow, C_FIELD_HOTEL),
            Format('%s (%s)', [TJsonHelper.Str(ARow, 'HotelName'), TJsonHelper.Str(ARow, 'Guests')]))];
        end);
      LSelf.SetHotels(LChoices);
      LSelf.LoadRooms;
    end);
end;

// Rehberin ilk boş bileti önerilir; değiştirilen biletin kendi numarası da listededir.
procedure TfrmTicketEdit.TicketsLoaded(const AJson: string);
var
  LChoices: TArray<TFieldChoice>;
  LSelected: Integer;
begin
  LSelected := FFields.ChoiceID(C_FIELD_TICKET);
  LChoices  := nil;
  if (FTicketID <> C_NO_ID) and (LSelected = FTicketID) then
    LChoices := [TFieldChoice.Create(FTicketID, FTicketCode)];
  ReadItems(AJson,
    procedure(ARow: TJSONObject)
    begin
      LChoices := LChoices + [TFieldChoice.Create(TJsonHelper.Int(ARow, C_FIELD_TICKET),
        TJsonHelper.Str(ARow, C_FIELD_CODE))];
    end);
  FFields.SetChoices(C_FIELD_TICKET, LChoices);
  if (LSelected = C_NO_ID) and (Length(LChoices) > 0) then
    FFields.SetChoiceID(C_FIELD_TICKET, LChoices[0].ID);
  if Length(LChoices) = 0 then
    lblInfo.Caption := TLocalizer.Text('TicketSales.NoFreeTicket', 'The guide has no unused ticket.');
end;

{ ---------- Oteldeki misafirler ---------- }

procedure TfrmTicketEdit.LoadRooms;
var
  LGen: Integer;
  LHotel: Integer;
  LSelf: TfrmTicketEdit;
begin
  if (FID <> C_NO_ID) or (FSourceID <> C_NO_ID) then
    Exit;
  Inc(FRoomsGen);
  FRooms := nil;
  FFields.SetChoiceID(C_FIELD_ROOM, C_NO_ID);
  FFields.SetChoices(C_FIELD_ROOM, nil);
  LHotel := FFields.ChoiceID(C_FIELD_HOTEL);
  if (LHotel = C_NO_ID) or (DateValue(C_FIELD_SOLD) = '') then
    Exit;
  LGen  := FRoomsGen;
  LSelf := Self;
  Request(Format('{"View":%d,"HotelID":%d,"GuideID":%d,"DateFrom":"%s"}', [C_VIEW_ROOMS, LHotel,
    FFields.ChoiceID(C_FIELD_GUIDE), DateValue(C_FIELD_SOLD)]),
    procedure(AJson: string; AError: string)
    begin
      if (LGen = LSelf.FRoomsGen) and (AError = '') then
        LSelf.RoomsLoaded(AJson);
    end);
end;

// Misafirler odalarıyla ardışık gelir; ilk misafir odanın adıdır.
procedure TfrmTicketEdit.RoomsLoaded(const AJson: string);
var
  LChoices: TArray<TFieldChoice>;
  LRoom: TTicketRoom;
  LRooms: TArray<TTicketRoom>;
begin
  LRooms := nil;
  ReadItems(AJson,
    procedure(ARow: TJSONObject)
    var
      LItem: TTicketRoom;
    begin
      LItem.RoomID := TJsonHelper.Int(ARow, C_FIELD_ROOM);
      if (Length(LRooms) > 0) and (LRooms[High(LRooms)].RoomID = LItem.RoomID) then
        Exit;
      LItem.OperatorID := TJsonHelper.Int(ARow, C_FIELD_OPERATOR);
      LItem.Voucher    := TJsonHelper.Str(ARow, C_FIELD_VOUCHER);
      LItem.ClientName := TJsonHelper.Str(ARow, 'FullName');
      LItem.Adult      := TJsonHelper.Int(ARow, C_FIELD_ADULT);
      LItem.Child      := TJsonHelper.Int(ARow, C_FIELD_CHILD);
      LItem.Infant     := TJsonHelper.Int(ARow, C_FIELD_INFANT);
      LItem.Name       := Format('%s | %s | %s | %d+%d+%d | %s - %s', [LItem.ClientName,
        TJsonHelper.Str(ARow, 'OperatorCode'), LItem.Voucher, LItem.Adult, LItem.Child, LItem.Infant,
        LocalDateText(TJsonHelper.Str(ARow, 'ArrivalDate')), LocalDateText(TJsonHelper.Str(ARow, 'DepartureDate'))]);
      LRooms := LRooms + [LItem];
    end);
  FRooms   := LRooms;
  LChoices := [TFieldChoice.Create(C_NO_ID, '-')];
  for LRoom in FRooms do
    LChoices := LChoices + [TFieldChoice.Create(LRoom.RoomID, LRoom.Name)];
  FFields.SetChoices(C_FIELD_ROOM, LChoices);
end;

procedure TfrmTicketEdit.ApplyRoom;
var
  LRoom: TTicketRoom;
begin
  for LRoom in FRooms do
  begin
    if LRoom.RoomID = FFields.ChoiceID(C_FIELD_ROOM) then
      SetValues([C_FIELD_CLIENT, C_FIELD_OPERATOR, C_FIELD_VOUCHER, C_FIELD_ADULT, C_FIELD_CHILD, C_FIELD_INFANT],
        [LRoom.ClientName, IntToStr(LRoom.OperatorID), LRoom.Voucher, IntToStr(LRoom.Adult), IntToStr(LRoom.Child),
        IntToStr(LRoom.Infant)]);
  end;
  LoadPrice(False);
end;

{ ---------- Fiyat ve alış saati ---------- }

function TfrmTicketEdit.PriceFilter: string;
var
  LFilter: TJSONObject;
  LName: string;
begin
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair('View', TJSONNumber.Create(C_VIEW_PRICE));
    for LName in [C_FIELD_TOUR, C_FIELD_HOTEL, C_FIELD_OPERATOR, C_FIELD_SELLING] do
      LFilter.AddPair(LName, TJSONNumber.Create(FFields.ChoiceID(LName)));
    for LName in [C_FIELD_ADULT, C_FIELD_CHILD] do
      LFilter.AddPair(LName, TJSONNumber.Create(StrToIntDef(FFields.Value(LName), 0)));
    if DateValue(C_FIELD_SOLD) <> '' then
      LFilter.AddPair('DateFrom', DateValue(C_FIELD_SOLD));
    if DateValue(C_FIELD_TOUR_DATE) <> '' then
      LFilter.AddPair('DateTo', DateValue(C_FIELD_TOUR_DATE));
    Result := LFilter.ToJSON;
  finally
    LFilter.Free;
  end;
end;

procedure TfrmTicketEdit.LoadPrice(ASetPickup: Boolean);
var
  LGen: Integer;
  LSelf: TfrmTicketEdit;
  LSetPickup: Boolean;
begin
  Inc(FPriceGen);
  lblPrice.Caption := '';
  if (FFields.ChoiceID(C_FIELD_TOUR) = C_NO_ID) or (FFields.ChoiceID(C_FIELD_HOTEL) = C_NO_ID) then
    Exit;
  LGen       := FPriceGen;
  LSelf      := Self;
  LSetPickup := ASetPickup;
  Request(PriceFilter,
    procedure(AJson: string; AError: string)
    begin
      if LGen = LSelf.FPriceGen then
        LSelf.PriceLoaded(AJson, AError, LSetPickup);
    end);
end;

procedure TfrmTicketEdit.PriceLoaded(const AJson: string; const AError: string; ASetPickup: Boolean);
var
  LContract: Integer;
  LPickup: string;
  LPrice: string;
begin
  if AError <> '' then
    Exit;
  LContract := C_NO_ID;
  LPickup   := '';
  LPrice    := '';
  ReadItems(AJson,
    procedure(ARow: TJSONObject)
    begin
      LContract := TJsonHelper.Int(ARow, 'ContractID');
      LPickup   := TJsonHelper.Str(ARow, C_FIELD_PICKUP);
      LPrice    := AmountText(ARow, 'Amount') + ' ' + TJsonHelper.Str(ARow, 'CurrencyCode');
    end);
  if ASetPickup and (LPickup <> '') then
    SetValues([C_FIELD_PICKUP], [LPickup]);
  // Elle ve ücretsiz satışta tutar kontrattan gelmez.
  if (FFields.ChoiceID(C_FIELD_SELLING) <> C_SELLING_MANUAL) and
    (FFields.ChoiceID(C_FIELD_SELLING) <> C_SELLING_FREE) and (FFields.ChoiceID(C_FIELD_OPERATOR) <> C_NO_ID) then
  begin
    if LContract = C_NO_ID then
      lblPrice.Caption := TLocalizer.Text('TicketSales.NoPrice', 'No price was found for this tour on these dates.')
    else
      lblPrice.Caption := TLocalizer.Caption(C_CAP_AMOUNT, 'Amount') + ': ' + LPrice;
  end;
end;

{ ---------- Kayıt ---------- }

function TfrmTicketEdit.ConfirmEmpty: Boolean;
begin
  Result := (Trim(FFields.Value(C_FIELD_ROOM_NO)) <> '') or TfrmMessage.Confirm(C_MESSAGE_ROOM, C_CONFIRM_NO,
    TLocalizer.Message(C_MESSAGE_ROOM, 'The room number is empty. Do you want to continue?'));
  Result := Result and ((Trim(FFields.Value(C_FIELD_PICKUP)) <> '') or TfrmMessage.Confirm(C_MESSAGE_PICKUP,
    C_CONFIRM_NO, TLocalizer.Message(C_MESSAGE_PICKUP, 'The pick up time is empty. Do you want to continue?')));
end;

function TfrmTicketEdit.DataJson: string;
var
  LJson: TJSONObject;
  LName: string;
  LVersion: Int64;
begin
  LJson := TJSONObject.Create;
  try
    FFields.WriteTo(LJson);
    // Seçilmemiş liste gönderilmez; tutar ve döviz yalnızca elle fiyatlı satıştadır.
    for LName in [C_FIELD_GUIDE, C_FIELD_TICKET, C_FIELD_TOUR, C_FIELD_HOTEL, C_FIELD_OPERATOR, C_FIELD_ROOM,
      C_FIELD_SELLING, C_FIELD_PAYMENT, C_FIELD_CURRENCY] do
    begin
      if (LJson.GetValue(LName) <> nil) and (FFields.ChoiceID(LName) = C_NO_ID) then
        LJson.RemovePair(LName).Free;
    end;
    if FFields.ChoiceID(C_FIELD_SELLING) <> C_SELLING_MANUAL then
    begin
      LJson.RemovePair(C_FIELD_AMOUNT).Free;
      LJson.RemovePair(C_FIELD_CURRENCY).Free;
    end;
    // Boş saat '' gider: null, kayıtlı saati korumak demektir.
    if FFields.Value(C_FIELD_PICKUP) = '' then
    begin
      LJson.RemovePair(C_FIELD_PICKUP).Free;
      LJson.AddPair(C_FIELD_PICKUP, '');
    end;
    if FSourceID <> C_NO_ID then
      LJson.AddPair('SourceID', TJSONNumber.Create(FSourceID));
    if (FID <> C_NO_ID) and TryStrToInt64(FRowVersion, LVersion) then
      LJson.AddPair(C_FIELD_VERSION, TJSONNumber.Create(LVersion));
    Result := LJson.ToJSON;
  finally
    LJson.Free;
  end;
end;

procedure TfrmTicketEdit.btnSaveClick(Sender: TObject);
var
  LClient: THVApiClient;
  LDataJson: string;
  LID: Integer;
  LMessage: string;
  LSelf: TfrmTicketEdit;
begin
  if FPending > 0 then
    Exit;
  if not FFields.TryValidate(LMessage) then
  begin
    lblInfo.Caption := LMessage;
    Exit;
  end;
  if not ConfirmEmpty then
    Exit;
  LClient   := TAppContext.Client;
  LDataJson := DataJson;
  LID       := FID;
  LSelf     := Self;
  FSaving   := True;
  Inc(FPending);
  UpdateState;
  lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  TFormRequest.Run(Self,
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(C_ENTITY, LID, LDataJson));
    end,
    procedure(AResult: string; AError: string)
    begin
      LSelf.SaveFinished(AResult, AError);
    end);
end;

procedure TfrmTicketEdit.SaveFinished(const AResult: string; const AError: string);
begin
  Dec(FPending);
  FSaving         := False;
  lblInfo.Caption := AError;
  lblInfo.Hint    := AError;
  UpdateState;
  if AError = '' then
  begin
    FResultID   := StrToIntDef(AResult, C_NO_ID);
    ModalResult := mrOk;
  end;
end;

end.
