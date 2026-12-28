unit uBookingDocument;

interface

uses
  System.Generics.Collections,
  System.JSON,
  uBookingTexts;

type
  TBookingItems = TObjectList<TJSONObject>;

  /// Giriş penceresindeki rezervasyon: kapak, odalar, misafirler ve uçuşlar SaveBooking belgesinin alan adlarıyla
  /// (Sql\130) durur. Karttan yüklenir ve kaydedilirken yalnızca değişen alanlar gönderilir: verilmeyen alanı sunucu
  /// değiştirmez, oda da değişmemişse yeniden fiyatlanmaz. Seçimi kaldırılan numara alanı 0 gider: sunucu boşaltır.
  ///   - Yeni kayıt, belge açılırken üretilen RequestID ile gider: yanıt gelmeyip yeniden kaydedilirse sunucu ikinci
  ///     kez açmaz.
  ///   - Kartta misafirlerin yalnızca adı vardır. Kayıtlı rezervasyonun misafirleri LoadGuests ile (GET guests)
  ///     okunmadan değiştirilemez; okunmadıysa belgeye hiç yazılmaz.
  ///   - Misafir ve uçuş listesi değişmişse tamamı gider (sunucu listede olmayanı siler).
  ///   - İptal edilmiş oda ve uçuş yüklenmez.
  TBookingDocument = class
  strict private
    FBookingID: Integer;
    FFlights: TBookingItems;
    FGuests: TBookingItems;
    FGuestsLoaded: Boolean;
    FHeader: TJSONObject;
    FOldFlights: string;
    FOldGuests: string;
    FOldHeader: string;
    FOldRooms: string;
    FRequestID: string;
    FRooms: TBookingItems;
    FRowVersion: Int64;
    class procedure CopyFields(ASource: TJSONObject; const AFields: TArray<string>; ATarget: TJSONObject); static;
    class procedure CopyItems(ASource: TJSONValue; const AFields: TArray<string>; AItems: TBookingItems); static;
    class function ItemsJson(AItems: TBookingItems): string; static;
    class function ItemsText(AItems: TBookingItems; const AFields: TArray<string>): string; static;
    class function IsCleared(AItem: TJSONObject; AOld: TJSONObject; const AFields: TArray<string>): Boolean; static;
    /// AOld'daki (FOldRooms) aynı numaralı oda; yeni odada nil.
    class function OldRoomOf(AOld: TJSONValue; ARoom: TJSONObject): TJSONObject; static;
    class function PlainText(AObject: TJSONObject; const AField: string): string; static;
    procedure ClearItems;
    procedure KeepOld;
    function ChangedHeader: TJSONObject;
    function ChangedRooms: TJSONArray;
  public
    constructor Create;
    destructor Destroy; override;
    /// Boş yeni kayıt; satış tarihi bugün, durum kesin.
    procedure StartNew(const AToday: string);
    /// ACopy: yeni kayıt olarak yüklenir; numaralar, voucher, satış tarihi, durum ve elle fiyat taşınmaz, fiyat
    /// yeniden hesaplanır. AGuestsJson, GET guests yanıtıdır; boşsa kopyada kartın adları kullanılır.
    procedure LoadCard(const ACardJson: string; const AGuestsJson: string; ACopy: Boolean; const AToday: string);
    function HasChanges: Boolean;
    /// Kayıtlı rezervasyonun bir tarihi silinmiş mi? Sunucu verilmeyen alanı değiştirmediği için kayıt değişmezdi.
    function HasClearedDate: Boolean;
    /// Kaydetme belgesi; yeni kayıtta bütün dolu alanlar, değişiklikte yalnızca değişenler.
    function SaveJson(AReasonID: Integer; const ANotes: string; const AOverrideReason: string): string;
    /// '1, 2' -> [1,2]; sayı olmayan parça varsa nil.
    class function NumberList(const AText: string): TJSONArray; static;
    /// [1,2] -> '1, 2'
    class function NumberText(AValue: TJSONValue): string; static;
    /// AObject'in alanını değiştirir; AValue'nun sahibi olur. nil ya da null: alan kaldırılır.
    class procedure SetField(AObject: TJSONObject; const AField: string; AValue: TJSONValue); static;
    property BookingID: Integer read FBookingID;
    property Flights: TBookingItems read FFlights;
    property Guests: TBookingItems read FGuests;
    /// Misafir listesi değiştirilebilir mi (yeni kayıt ya da GET guests okundu)?
    property GuestsLoaded: Boolean read FGuestsLoaded;
    property Header: TJSONObject read FHeader;
    property Rooms: TBookingItems read FRooms;
  end;

  TBookingActionKind = (baConfirm, baRecalculate, baCancel, baReopen, baNoShow, baLock, baUnlock);

  /// Üzerinde işlem yapılacak rezervasyon ve seçilen odaları.
  TBookingTarget = record
    BookingID: Integer;
    RowVersion: Int64;
    /// Boşsa bütün odalar.
    RoomIDs: TArray<Integer>;
    Title: string;
  end;

  /// İşlem penceresinde yazılanlar; sayı alanlarında C_NOT_GIVEN "yazılmadı" demektir.
  TBookingActionInput = record
    ReasonID: Integer;
    Notes: string;
    OverrideReason: string;
    PenaltyNights: Integer;
    BuyingNights: Integer;
    SellingNights: Integer;
    DateFrom: string;
    IsOneWayTransfer: Boolean;
  end;

  /// İşlemin ucu ve gövdesi (HVApiServer BookingService.pas).
  TBookingActions = class
  public
    /// bookings/{Id}/... yolunun son parçası; PUT bookings/{Id} ile yapılanlarda boş.
    class function PathOf(AKind: TBookingActionKind): string; static;
    class function BodyJson(AKind: TBookingActionKind; const ATarget: TBookingTarget;
      const AInput: TBookingActionInput): string; static;
  end;

const
  C_NOT_GIVEN = -1;

implementation

uses
  System.SysUtils,
  uJsonHelper;

const
  C_NO_ID              = 0;
  C_FIELD_BOOKING_ID   = 'bookingID';
  C_FIELD_ROW_VERSION  = 'rowVersion';
  C_FIELD_ROOM_ID      = 'bookingRoomID';
  C_FIELD_ROOM_IDS     = 'bookingRoomIDs';
  C_FIELD_FLIGHT_ID    = 'bookingFlightID';
  C_FIELD_GUEST_NOS    = 'guestNos';
  C_FIELD_STATUS       = 'status';
  C_FIELD_SOLD_DATE    = 'soldDate';
  C_FIELD_REASON       = 'reasonID';
  C_FIELD_NOTES        = 'notes';
  C_FIELD_OVERRIDE     = 'overrideReason';
  C_FIELD_GUESTS       = 'guests';
  C_FIELD_ROOMS        = 'rooms';
  C_FIELD_FLIGHTS      = 'flights';
  C_FIELD_OPTION_UNTIL = 'optionUntil';
  C_FIELD_ARRIVAL      = 'arrivalDate';
  C_FIELD_DEPARTURE    = 'departureDate';
  C_FIELD_REQUEST_ID   = 'requestID';
  C_GUID_LENGTH        = 36;

// Kartın, SaveBooking belgesinde de olan alanları.
function HeaderFields: TArray<string>;
begin
  Result := ['operatorID', 'companyID', 'agentID', 'voucher', C_FIELD_SOLD_DATE, 'marketID', 'countryID', 'serviceID',
    C_FIELD_STATUS, C_FIELD_OPTION_UNTIL];
end;

function RoomFields: TArray<string>;
begin
  Result := [C_FIELD_ROOM_ID, 'hotelID', 'roomID', 'boardID', C_FIELD_SOLD_DATE, C_FIELD_ARRIVAL,
    C_FIELD_DEPARTURE, C_FIELD_GUEST_NOS, 'adult', 'adultAges', 'childAges', 'isHoneymoon', 'isCompanyCard',
    'isExpedient', 'isDirectPayment', 'specialID', 'invoicingID'];
end;

// Kartta başka adla duran ya da hiç olmayan alanlar: yalnızca kullanıcı yazınca gider.
function RoomEntryFields: TArray<string>;
begin
  Result := ['contractID', 'sellingAmount', 'sellingCurrencyID', 'buyingAmount', 'buyingCurrencyID', 'operatorAmount',
    'operatorCurrencyID', 'recalculate'];
end;

function GuestFields: TArray<string>;
begin
  Result := ['guestNo', 'guestType', 'titleID', 'nationalityID', 'firstName', 'lastName', 'birthDate', 'age',
    'passport', 'email', 'phone'];
end;

function FlightFields: TArray<string>;
begin
  Result := [C_FIELD_FLIGHT_ID, 'direction', 'flightDate', 'flightCode', 'portFrom', 'portTo', 'takeOff', 'landing',
    'isNextDay', C_FIELD_GUEST_NOS];
end;

{ TBookingDocument }

constructor TBookingDocument.Create;
begin
  inherited;
  FHeader  := TJSONObject.Create;
  FRooms   := TBookingItems.Create(True);
  FGuests  := TBookingItems.Create(True);
  FFlights := TBookingItems.Create(True);
end;

destructor TBookingDocument.Destroy;
begin
  FHeader.Free;
  FRooms.Free;
  FGuests.Free;
  FFlights.Free;
  inherited;
end;

class procedure TBookingDocument.SetField(AObject: TJSONObject; const AField: string; AValue: TJSONValue);
begin
  AObject.RemovePair(AField).Free;
  if (AValue = nil) or (AValue is TJSONNull) then
    AValue.Free
  else
    AObject.AddPair(AField, AValue);
end;

class procedure TBookingDocument.CopyFields(ASource: TJSONObject; const AFields: TArray<string>;
  ATarget: TJSONObject);
var
  LField: string;
  LValue: TJSONValue;
begin
  for LField in AFields do
  begin
    LValue := TJsonHelper.Find(ASource, LField);
    // Bit kolonu kartta true / false gelir; SaveBooking bu alanları sayı olarak okur.
    if LValue is TJSONBool then
      SetField(ATarget, LField, TJSONNumber.Create(Ord(TJSONBool(LValue).AsBoolean)))
    else if LValue <> nil then
      SetField(ATarget, LField, LValue.Clone as TJSONValue);
  end;
end;

class procedure TBookingDocument.CopyItems(ASource: TJSONValue; const AFields: TArray<string>;
  AItems: TBookingItems);
var
  LItem: TJSONObject;
  LValue: TJSONValue;
begin
  if not (ASource is TJSONArray) then
    Exit;
  for LValue in TJSONArray(ASource) do
  begin
    if (LValue is TJSONObject) and
      (TJsonHelper.Int(TJSONObject(LValue), C_FIELD_STATUS) <> C_STATUS_CANCELLED) then
    begin
      LItem := TJSONObject.Create;
      AItems.Add(LItem);
      CopyFields(TJSONObject(LValue), AFields, LItem);
    end;
  end;
end;

// Numara alanında 0 "seçilmedi" demektir ve yazılmaz: sunucu varsayılanını yalnızca alan yoksa koyar.
class function TBookingDocument.ItemsJson(AItems: TBookingItems): string;
var
  LItem: TJSONObject;
  LList: TJSONArray;
  LPair: TJSONPair;
  LRow: TJSONObject;
begin
  LList := TJSONArray.Create;
  try
    for LItem in AItems do
    begin
      LRow := TJSONObject.Create;
      LList.AddElement(LRow);
      for LPair in LItem do
      begin
        if not (LPair.JsonString.Value.EndsWith('ID') and (LPair.JsonValue.Value = '0')) then
          LRow.AddPair(LPair.JsonString.Value, LPair.JsonValue.Clone as TJSONValue);
      end;
    end;
    Result := LList.ToJSON;
  finally
    LList.Free;
  end;
end;

// Karşılaştırma metni: olmayan, null, boş ve 0 aynıdır; dizi JSON metniyle karşılaştırılır.
class function TBookingDocument.PlainText(AObject: TJSONObject; const AField: string): string;
var
  LValue: TJSONValue;
begin
  Result := '';
  if AObject = nil then
    Exit;
  LValue := TJsonHelper.Find(AObject, AField);
  if LValue is TJSONArray then
    Result := LValue.ToJSON
  else
    Result := TJsonHelper.Str(AObject, AField);
  if (Result = '0') or (Result = '[]') then
    Result := '';
end;

// Karşılaştırma metni: alanlar hep aynı sırayla yazılır, belgede hangi sırada durdukları önemli değildir.
class function TBookingDocument.ItemsText(AItems: TBookingItems; const AFields: TArray<string>): string;
var
  LField: string;
  LItem: TJSONObject;
begin
  Result := '';
  for LItem in AItems do
  begin
    for LField in AFields do
    begin
      // Yaşta 0 (bebek) ile boş aynı değildir.
      if LField = 'age' then
        Result := Result + TJsonHelper.Str(LItem, LField) + #9
      else
        Result := Result + PlainText(LItem, LField) + #9;
    end;
    Result := Result + #10;
  end;
end;

procedure TBookingDocument.ClearItems;
begin
  FreeAndNil(FHeader);
  FHeader := TJSONObject.Create;
  FRooms.Clear;
  FGuests.Clear;
  FFlights.Clear;
  FBookingID    := C_NO_ID;
  FRowVersion   := 0;
  FGuestsLoaded := True;
  // Süslü ayraçsız GUID
  FRequestID    := Copy(TGUID.NewGuid.ToString, 2, C_GUID_LENGTH);
end;

procedure TBookingDocument.KeepOld;
begin
  FOldHeader  := FHeader.ToJSON;
  FOldRooms   := ItemsJson(FRooms);
  FOldGuests  := ItemsText(FGuests, GuestFields);
  FOldFlights := ItemsText(FFlights, FlightFields);
end;

procedure TBookingDocument.StartNew(const AToday: string);
begin
  ClearItems;
  SetField(FHeader, C_FIELD_SOLD_DATE, TJSONString.Create(AToday));
  SetField(FHeader, C_FIELD_STATUS, TJSONNumber.Create(C_STATUS_CONFIRMED));
  KeepOld;
end;

procedure TBookingDocument.LoadCard(const ACardJson: string; const AGuestsJson: string; ACopy: Boolean;
  const AToday: string);
var
  LCard: TJSONValue;
  LGuests: TJSONValue;
  LItem: TJSONObject;
begin
  ClearItems;
  LCard := TJSONObject.ParseJSONValue(ACardJson);
  try
    if not (LCard is TJSONObject) then
      raise EArgumentException.Create('The booking card is not valid.');
    CopyFields(TJSONObject(LCard), HeaderFields, FHeader);
    CopyItems(TJsonHelper.Find(TJSONObject(LCard), C_FIELD_ROOMS), RoomFields, FRooms);
    CopyItems(TJsonHelper.Find(TJSONObject(LCard), C_FIELD_FLIGHTS), FlightFields, FFlights);
    LGuests := TJSONObject.ParseJSONValue(AGuestsJson);
    try
      if LGuests is TJSONObject then
        CopyItems(TJsonHelper.Find(TJSONObject(LGuests), C_FIELD_GUESTS), GuestFields, FGuests)
      else
      begin
        CopyItems(TJsonHelper.Find(TJSONObject(LCard), 'guestNames'), GuestFields, FGuests);
        FGuestsLoaded := ACopy;
      end;
    finally
      LGuests.Free;
    end;
    if not ACopy then
    begin
      FBookingID  := TJsonHelper.Int(TJSONObject(LCard), C_FIELD_BOOKING_ID);
      FRowVersion := StrToInt64Def(TJsonHelper.Str(TJSONObject(LCard), C_FIELD_ROW_VERSION), 0);
    end;
  finally
    LCard.Free;
  end;
  if ACopy then
  begin
    SetField(FHeader, 'voucher', nil);
    SetField(FHeader, C_FIELD_OPTION_UNTIL, nil);
    SetField(FHeader, C_FIELD_SOLD_DATE, TJSONString.Create(AToday));
    SetField(FHeader, C_FIELD_STATUS, TJSONNumber.Create(C_STATUS_CONFIRMED));
    for LItem in FRooms do
    begin
      SetField(LItem, C_FIELD_ROOM_ID, nil);
      SetField(LItem, C_FIELD_SOLD_DATE, nil);
      SetField(LItem, 'invoicingID', nil);
    end;
    for LItem in FFlights do
      SetField(LItem, C_FIELD_FLIGHT_ID, nil);
  end;
  KeepOld;
end;

function TBookingDocument.HasChanges: Boolean;
var
  LField: string;
  LOld: TJSONValue;
  LRooms: TJSONArray;
begin
  Result := (ItemsText(FGuests, GuestFields) <> FOldGuests) or
    (ItemsText(FFlights, FlightFields) <> FOldFlights);
  LOld := TJSONObject.ParseJSONValue(FOldHeader);
  try
    for LField in HeaderFields do
      Result := Result or (PlainText(FHeader, LField) <> PlainText(LOld as TJSONObject, LField));
  finally
    LOld.Free;
  end;
  // Kopyanın odaları da yenidir: numarasız oda her zaman değişiklik sayılır.
  LRooms := ChangedRooms;
  try
    Result := Result or (LRooms.Count > 0);
  finally
    LRooms.Free;
  end;
end;

class function TBookingDocument.IsCleared(AItem: TJSONObject; AOld: TJSONObject;
  const AFields: TArray<string>): Boolean;
var
  LField: string;
begin
  Result := False;
  for LField in AFields do
    Result := Result or ((PlainText(AItem, LField) = '') and (PlainText(AOld, LField) <> ''));
end;

class function TBookingDocument.OldRoomOf(AOld: TJSONValue; ARoom: TJSONObject): TJSONObject;
var
  LRoom: TJSONValue;
begin
  Result := nil;
  if (TJsonHelper.Int(ARoom, C_FIELD_ROOM_ID) = C_NO_ID) or not (AOld is TJSONArray) then
    Exit;
  for LRoom in TJSONArray(AOld) do
  begin
    if TJsonHelper.Int(LRoom as TJSONObject, C_FIELD_ROOM_ID) = TJsonHelper.Int(ARoom, C_FIELD_ROOM_ID) then
      Result := TJSONObject(LRoom);
  end;
end;

function TBookingDocument.HasClearedDate: Boolean;
var
  LOld: TJSONValue;
  LRoom: TJSONObject;
begin
  Result := False;
  if FBookingID = C_NO_ID then
    Exit;
  LOld := TJSONObject.ParseJSONValue(FOldHeader);
  try
    Result := IsCleared(FHeader, LOld as TJSONObject, [C_FIELD_SOLD_DATE]) or
      ((TJsonHelper.Int(FHeader, C_FIELD_STATUS) = C_STATUS_OPTION) and
      IsCleared(FHeader, LOld as TJSONObject, [C_FIELD_OPTION_UNTIL]));
  finally
    LOld.Free;
  end;
  LOld := TJSONObject.ParseJSONValue(FOldRooms);
  try
    for LRoom in FRooms do
      Result := Result or IsCleared(LRoom, OldRoomOf(LOld, LRoom),
        [C_FIELD_ARRIVAL, C_FIELD_DEPARTURE, C_FIELD_SOLD_DATE]);
  finally
    LOld.Free;
  end;
end;

function TBookingDocument.ChangedHeader: TJSONObject;
var
  LField: string;
  LIsSent: Boolean;
  LOld: TJSONValue;
  LValue: TJSONValue;
begin
  Result := TJSONObject.Create;
  LOld   := TJSONObject.ParseJSONValue(FOldHeader);
  try
    for LField in HeaderFields do
    begin
      LValue := TJsonHelper.Find(FHeader, LField);
      // Yeni kayıtta seçilmemiş numara (0) yazılmaz; değişiklikte 0, kayıttaki seçimi kaldırır.
      if FBookingID = C_NO_ID then
        LIsSent := not (LField.EndsWith('ID') and (PlainText(FHeader, LField) = ''))
      else
        LIsSent := PlainText(FHeader, LField) <> PlainText(LOld as TJSONObject, LField);
      if (LValue <> nil) and LIsSent then
        Result.AddPair(LField, LValue.Clone as TJSONValue);
    end;
  finally
    LOld.Free;
  end;
end;

// Kayıtlı oda, eski hâliyle numarasından eşlenir; hiçbir alanı değişmemişse yazılmaz.
function TBookingDocument.ChangedRooms: TJSONArray;
var
  LChanged: TJSONObject;
  LField: string;
  LMatch: TJSONObject;
  LOld: TJSONValue;
  LRoom: TJSONObject;
  LValue: TJSONValue;
begin
  Result := TJSONArray.Create;
  LOld   := TJSONObject.ParseJSONValue(FOldRooms);
  try
    for LRoom in FRooms do
    begin
      LMatch := OldRoomOf(LOld, LRoom);
      LChanged := TJSONObject.Create;
      // Yeni odada boş alan yazılmaz: boş misafir listesi, "bütün misafirler o odada" kuralını kapatır (Sql\130).
      for LField in RoomFields do
      begin
        LValue := TJsonHelper.Find(LRoom, LField);
        if (LValue <> nil) and (PlainText(LRoom, LField) <> PlainText(LMatch, LField)) then
          LChanged.AddPair(LField, LValue.Clone as TJSONValue);
      end;
      // Elle yazılan tutar 0 da olabilir (ücretsiz oda).
      for LField in RoomEntryFields do
      begin
        LValue := TJsonHelper.Find(LRoom, LField);
        if (LValue <> nil) and not (LField.EndsWith('ID') and (PlainText(LRoom, LField) = '')) then
          LChanged.AddPair(LField, LValue.Clone as TJSONValue);
      end;
      if LChanged.Count = 0 then
        LChanged.Free
      else
      begin
        if LMatch <> nil then
          LChanged.AddPair(C_FIELD_ROOM_ID, TJSONNumber.Create(TJsonHelper.Int(LRoom, C_FIELD_ROOM_ID)));
        Result.AddElement(LChanged);
      end;
    end;
  finally
    LOld.Free;
  end;
end;

function TBookingDocument.SaveJson(AReasonID: Integer; const ANotes: string; const AOverrideReason: string): string;
var
  LBody: TJSONObject;
  LRooms: TJSONArray;
begin
  LBody := ChangedHeader;
  try
    if FBookingID <> C_NO_ID then
      LBody.AddPair(C_FIELD_ROW_VERSION, TJSONNumber.Create(FRowVersion))
    else
      LBody.AddPair(C_FIELD_REQUEST_ID, FRequestID);
    LRooms := ChangedRooms;
    if LRooms.Count = 0 then
      LRooms.Free
    else
      LBody.AddPair(C_FIELD_ROOMS, LRooms);
    if FGuestsLoaded and (ItemsText(FGuests, GuestFields) <> FOldGuests) or
      (FBookingID = C_NO_ID) and (FGuests.Count > 0) then
      LBody.AddPair(C_FIELD_GUESTS, TJSONObject.ParseJSONValue(ItemsJson(FGuests)));
    if (ItemsText(FFlights, FlightFields) <> FOldFlights) or (FBookingID = C_NO_ID) and (FFlights.Count > 0) then
      LBody.AddPair(C_FIELD_FLIGHTS, TJSONObject.ParseJSONValue(ItemsJson(FFlights)));
    if AReasonID <> C_NO_ID then
      LBody.AddPair(C_FIELD_REASON, TJSONNumber.Create(AReasonID));
    if Trim(ANotes) <> '' then
      LBody.AddPair(C_FIELD_NOTES, Trim(ANotes));
    if Trim(AOverrideReason) <> '' then
      LBody.AddPair(C_FIELD_OVERRIDE, Trim(AOverrideReason));
    Result := LBody.ToJSON;
  finally
    LBody.Free;
  end;
end;

class function TBookingDocument.NumberList(const AText: string): TJSONArray;
var
  LIsValid: Boolean;
  LNumber: Integer;
  LPart: string;
begin
  Result   := TJSONArray.Create;
  LIsValid := True;
  for LPart in AText.Split([',', ' ', ';'], TStringSplitOptions.ExcludeEmpty) do
  begin
    if TryStrToInt(LPart, LNumber) and (LNumber > 0) then
      Result.Add(LNumber)
    else
      LIsValid := False;
  end;
  if not LIsValid then
    FreeAndNil(Result);
end;

class function TBookingDocument.NumberText(AValue: TJSONValue): string;
var
  LItem: TJSONValue;
begin
  Result := '';
  if not (AValue is TJSONArray) then
    Exit;
  for LItem in TJSONArray(AValue) do
  begin
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + LItem.Value;
  end;
end;

{ TBookingActions }

class function TBookingActions.PathOf(AKind: TBookingActionKind): string;
begin
  case AKind of
    baCancel: Result := 'cancel';
    baReopen: Result := 'reopen';
    baNoShow: Result := 'no-show';
    baLock:   Result := 'lock';
    baUnlock: Result := 'unlock';
  else
    Result := '';
  end;
end;

// Sunucu tanımadığı alanı reddeder: her uca yalnızca kendi alanları yazılır.
class function TBookingActions.BodyJson(AKind: TBookingActionKind; const ATarget: TBookingTarget;
  const AInput: TBookingActionInput): string;
var
  LBody: TJSONObject;
  LRoom: TJSONObject;
  LRoomID: Integer;
  LRooms: TJSONArray;
begin
  LBody := TJSONObject.Create;
  try
    LBody.AddPair(C_FIELD_ROW_VERSION, TJSONNumber.Create(ATarget.RowVersion));
    LBody.AddPair(C_FIELD_NOTES, Trim(AInput.Notes));
    if (AKind in [baRecalculate, baCancel, baReopen]) and (AInput.ReasonID <> C_NO_ID) then
      LBody.AddPair(C_FIELD_REASON, TJSONNumber.Create(AInput.ReasonID));
    if (AKind in [baConfirm, baRecalculate, baReopen]) and (Trim(AInput.OverrideReason) <> '') then
      LBody.AddPair(C_FIELD_OVERRIDE, Trim(AInput.OverrideReason));
    if (AKind = baCancel) and (AInput.PenaltyNights <> C_NOT_GIVEN) then
      LBody.AddPair('penaltyNights', TJSONNumber.Create(AInput.PenaltyNights));
    if AKind = baConfirm then
      LBody.AddPair(C_FIELD_STATUS, TJSONNumber.Create(C_STATUS_CONFIRMED))
    else if AKind = baRecalculate then
    begin
      LRooms := TJSONArray.Create;
      LBody.AddPair(C_FIELD_ROOMS, LRooms);
      for LRoomID in ATarget.RoomIDs do
      begin
        LRoom := TJSONObject.Create;
        LRooms.AddElement(LRoom);
        LRoom.AddPair(C_FIELD_ROOM_ID, TJSONNumber.Create(LRoomID));
        LRoom.AddPair('recalculate', TJSONNumber.Create(1));
      end;
    end
    else if AKind = baNoShow then
    begin
      if Length(ATarget.RoomIDs) > 0 then
        LBody.AddPair(C_FIELD_ROOM_ID, TJSONNumber.Create(ATarget.RoomIDs[0]));
      LBody.AddPair('buyingNights', TJSONNumber.Create(AInput.BuyingNights));
      LBody.AddPair('sellingNights', TJSONNumber.Create(AInput.SellingNights));
      if AInput.DateFrom <> '' then
        LBody.AddPair('dateFrom', AInput.DateFrom);
      LBody.AddPair('isOneWayTransfer', TJSONNumber.Create(Ord(AInput.IsOneWayTransfer)));
    end
    else if Length(ATarget.RoomIDs) > 0 then
    begin
      LRooms := TJSONArray.Create;
      LBody.AddPair(C_FIELD_ROOM_IDS, LRooms);
      for LRoomID in ATarget.RoomIDs do
        LRooms.Add(LRoomID);
    end;
    Result := LBody.ToJSON;
  finally
    LBody.Free;
  end;
end;

end.
