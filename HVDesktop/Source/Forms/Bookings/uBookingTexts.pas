unit uBookingTexts;

interface

uses
  System.JSON;

const
  /// Rezervasyonun ve odanın durumu (Sql\127)
  C_STATUS_CONFIRMED = 1;
  C_STATUS_REQUEST   = 2;
  C_STATUS_CANCELLED = 3;
  C_STATUS_TEST      = 4;
  C_STATUS_OPTION    = 5;

  C_AMOUNT_BUYING   = 101;
  C_AMOUNT_SELLING  = 201;
  C_AMOUNT_OPERATOR = 999;

  /// Seçim listesinin türleri (Sql\132 GetBookingChoicesList)
  C_KIND_OPERATOR   = 'Operator';
  C_KIND_COMPANY    = 'Company';
  C_KIND_HOTEL      = 'Hotel';
  C_KIND_ROOM       = 'Room';
  C_KIND_BOARD      = 'Board';
  C_KIND_CURRENCY   = 'Currency';
  C_KIND_MARKET     = 'Market';
  C_KIND_COUNTRY    = 'Country';
  C_KIND_SERVICE    = 'Service';
  C_KIND_CHANNEL    = 'Channel';
  C_KIND_REASON     = 'Reason';
  C_KIND_TITLE      = 'Title';
  C_KIND_SPECIAL    = 'Special';
  C_KIND_INVOICING  = 'Invoicing';
  C_KIND_ENTRY_OPEN = 'EntryOpen';

type
  TBookingChoice = record
    Kind: string;
    ID: Integer;
    Code: string;
    Name: string;
  end;

  /// Rezervasyon ekranlarının seçim listeleri. Bir kez okunur, pencerelere değer olarak verilir.
  TBookingChoices = record
    Items: TArray<TBookingChoice>;
    /// {"items":[{"Kind":..,"ID":..,"Code":..,"Name":..}]}
    class function FromJson(const AJson: string): TBookingChoices; static;
    function OfKind(const AKind: string): TArray<TBookingChoice>;
    /// Listede olmayan (ör. pasif) kayıt numarasıyla gösterilir; 0 boş metindir.
    function NameOf(const AKind: string; AID: Integer): string;
    function CodeOf(const AKind: string; AID: Integer): string;
    /// 'BookingEntryOpen' = 1: rezervasyon bu sistemde girilir.
    function IsEntryOpen: Boolean;
  end;

  /// Rezervasyon ekranlarının ortak metinleri.
  TBookingTexts = class
  strict private
    class function FieldCaption(const AField: string): string; static;
    class function FieldValue(const AChoices: TBookingChoices; const AField: string;
      const AValue: string): string; static;
  public
    class function StatusText(AStatus: Integer): string; static;
    class function AmountType(ATypeID: Integer): string; static;
    /// "2+1+1": yetişkin, çocuk, bebek; sıfır olan son parçalar yazılmaz.
    class function PaxText(AAdult: Integer; AChild: Integer; AInfant: Integer): string; static;
    /// Sunucunun uyarı adları (NoPrice, NotAvailable, ...); bilinmeyen ad olduğu gibi kalır.
    class function WarningText(const AWarning: string): string; static;
    /// Kaydetme yanıtındaki odaların uyarıları, satır başına bir oda. Uyarı yoksa boş.
    class function SaveWarnings(const AJson: string): string; static;
    /// Geçmiş satırının adı (Created, RoomChanged, ...).
    class function ChangeType(const AType: string): string; static;
    /// Geçmiş satırının [Details]'i: yalnızca değişen alanlar, "Arrival Date: eski -> yeni".
    class function ChangeDetails(const AChoices: TBookingChoices; const ADetails: string): string; static;
    /// Tutar bilgisayarın biçimiyle ("1.234,50"); alan yoksa boş.
    class function Amount(ARow: TJSONObject; const AField: string): string; static;
    /// Yerel tarih (yyyy-mm-dd) ve saat (hh:mm) -> UTC "yyyy-mm-ddThh:nn:ssZ". Saat boşsa günün sonu; tarih boş ya da
    /// geçersizse boş metin.
    class function LocalToUtc(const ADate: string; const ATime: string): string; static;
    /// İki ucu da verilmiş ve sunucunun sınırını (400 gün) aşmayan tarih aralığı mı?
    class function IsRange(const AFrom: string; const ATo: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.Generics.Collections,
  uDateText,
  uJsonHelper,
  uLocalizer;

const
  C_CAP_CONFIRMED  = 10022;   // Confirmed (Kesin)
  C_CAP_REQUEST    = 10023;   // Request (İstek)
  C_CAP_CANCELLED  = 10024;   // Cancelled (İptal)
  C_CAP_NO_SHOW    = 10051;   // No Show
  C_CAP_OPTION     = 12131;   // Option (Opsiyon)
  C_CAP_TEST       = 23122;   // Test
  C_CAP_BUYING     = 12386;   // Buying (Alış)
  C_CAP_SELLING    = 12387;   // Selling (Satış)
  C_CAP_LOCKED     = 18219;   // Locked (Kilitli)
  C_CAP_OPERATOR   = 10035;   // Tour Operator (Tur Operatörü)
  C_CAP_COMPANY    = 10766;   // Company
  C_CAP_VOUCHER    = 10096;   // Voucher
  C_CAP_SALES_DATE = 11081;   // Sales Date
  C_CAP_MARKET     = 10549;   // Market
  C_CAP_COUNTRY    = 10536;   // Country
  C_CAP_SERVICE    = 10684;   // Service Type
  C_CAP_HOTEL      = 10740;   // Hotel
  C_CAP_ROOM       = 10691;   // Room
  C_CAP_BOARD      = 10672;   // Board
  C_CAP_ARRIVAL    = 10147;   // Arrival Date
  C_CAP_DEPARTURE  = 10148;   // Departure Date
  C_CAP_ADULT      = 12275;   // Adult
  C_CAP_CHILD      = 12276;   // Child
  C_CAP_INFANT     = 12295;   // Infant
  C_CAP_STATUS     = 10306;   // Status
  C_CAP_PRICE      = 11856;   // Selling Price
  C_NO_ID          = 0;
  C_ISO_LENGTH     = 10;
  C_MAX_DAYS       = 400;     // Sql\131 GetBookingsList
  C_AMOUNT_FORMAT  = '#,##0.00';

{ TBookingChoices }

class function TBookingChoices.FromJson(const AJson: string): TBookingChoices;
var
  LIndex: Integer;
  LItems: TJSONValue;
  LRoot: TJSONValue;
  LRow: TJSONObject;
begin
  Result.Items := nil;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := nil;
    if LRoot is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LRoot), 'items');
    if LItems is TJSONArray then
    begin
      SetLength(Result.Items, TJSONArray(LItems).Count);
      for LIndex := 0 to High(Result.Items) do
      begin
        LRow := TJSONArray(LItems).Items[LIndex] as TJSONObject;
        Result.Items[LIndex].Kind := TJsonHelper.Str(LRow, 'Kind');
        Result.Items[LIndex].ID   := TJsonHelper.Int(LRow, 'ID');
        Result.Items[LIndex].Code := TJsonHelper.Str(LRow, 'Code');
        Result.Items[LIndex].Name := TJsonHelper.Str(LRow, 'Name');
      end;
    end;
  finally
    LRoot.Free;
  end;
end;

function TBookingChoices.OfKind(const AKind: string): TArray<TBookingChoice>;
var
  LCount: Integer;
  LItem: TBookingChoice;
begin
  SetLength(Result, Length(Items));
  LCount := 0;
  for LItem in Items do
  begin
    if LItem.Kind = AKind then
    begin
      Result[LCount] := LItem;
      Inc(LCount);
    end;
  end;
  SetLength(Result, LCount);
end;

function TBookingChoices.NameOf(const AKind: string; AID: Integer): string;
var
  LItem: TBookingChoice;
begin
  if AID = C_NO_ID then
    Exit('');
  Result := Format('#%d', [AID]);
  for LItem in Items do
  begin
    if (LItem.ID = AID) and (LItem.Kind = AKind) then
      Result := LItem.Name;
  end;
end;

function TBookingChoices.CodeOf(const AKind: string; AID: Integer): string;
var
  LItem: TBookingChoice;
begin
  if AID = C_NO_ID then
    Exit('');
  Result := Format('#%d', [AID]);
  for LItem in Items do
  begin
    if (LItem.ID = AID) and (LItem.Kind = AKind) then
      Result := LItem.Code;
  end;
end;

function TBookingChoices.IsEntryOpen: Boolean;
var
  LItem: TBookingChoice;
begin
  Result := False;
  for LItem in Items do
    Result := Result or ((LItem.Kind = C_KIND_ENTRY_OPEN) and (LItem.ID <> C_NO_ID));
end;

{ TBookingTexts }

class function TBookingTexts.StatusText(AStatus: Integer): string;
begin
  case AStatus of
    C_STATUS_CONFIRMED: Result := TLocalizer.Caption(C_CAP_CONFIRMED, 'Confirmed');
    C_STATUS_REQUEST:   Result := TLocalizer.Caption(C_CAP_REQUEST, 'Request');
    C_STATUS_CANCELLED: Result := TLocalizer.Caption(C_CAP_CANCELLED, 'Cancelled');
    C_STATUS_TEST:      Result := TLocalizer.Caption(C_CAP_TEST, 'Test');
    C_STATUS_OPTION:    Result := TLocalizer.Caption(C_CAP_OPTION, 'Option');
  else
    Result := '';
  end;
end;

class function TBookingTexts.AmountType(ATypeID: Integer): string;
begin
  case ATypeID of
    C_AMOUNT_BUYING:   Result := TLocalizer.Caption(C_CAP_BUYING, 'Buying');
    C_AMOUNT_SELLING:  Result := TLocalizer.Caption(C_CAP_SELLING, 'Selling');
    C_AMOUNT_OPERATOR: Result := TLocalizer.Text('Bookings.OperatorPrice', 'Operator Price');
  else
    Result := Format('#%d', [ATypeID]);
  end;
end;

class function TBookingTexts.PaxText(AAdult: Integer; AChild: Integer; AInfant: Integer): string;
begin
  Result := IntToStr(AAdult);
  if (AChild > 0) or (AInfant > 0) then
    Result := Result + '+' + IntToStr(AChild);
  if AInfant > 0 then
    Result := Result + '+' + IntToStr(AInfant);
end;

class function TBookingTexts.WarningText(const AWarning: string): string;
begin
  Result := AWarning;
  if AWarning = 'NoPrice' then
    Result := TLocalizer.Text('Bookings.WarnNoPrice', 'no contract price')
  else if AWarning = 'NotAvailable' then
    Result := TLocalizer.Text('Bookings.WarnNotAvailable', 'no allotment')
  else if AWarning = 'SellingBelowBuying' then
    Result := TLocalizer.Text('Bookings.WarnLoss', 'selling is below buying')
  else if AWarning = 'OperatorPriceDiffers' then
    Result := TLocalizer.Text('Bookings.WarnOperatorPrice', 'the operator price differs')
  else if AWarning = 'NoExchangeRate' then
    Result := TLocalizer.Text('Bookings.WarnNoRate', 'no exchange rate')
  else if AWarning = 'GuestTypeDiffers' then
    Result := TLocalizer.Text('Bookings.WarnGuestType', 'the guest type does not match the age');
end;

class function TBookingTexts.SaveWarnings(const AJson: string): string;
var
  LLine: string;
  LRoom: TJSONValue;
  LRooms: TJSONValue;
  LRoot: TJSONValue;
  LWarning: TJSONValue;
  LWarnings: TJSONValue;
begin
  Result := '';
  LRoot  := TJSONObject.ParseJSONValue(AJson);
  try
    LRooms := nil;
    if LRoot is TJSONObject then
      LRooms := TJsonHelper.Find(TJSONObject(LRoot), 'rooms');
    if LRooms is TJSONArray then
    begin
      for LRoom in TJSONArray(LRooms) do
      begin
        LLine     := '';
        LWarnings := TJsonHelper.Find(LRoom as TJSONObject, 'warnings');
        if LWarnings is TJSONArray then
        begin
          for LWarning in TJSONArray(LWarnings) do
          begin
            if LLine <> '' then
              LLine := LLine + ', ';
            LLine := LLine + WarningText(LWarning.Value);
          end;
        end;
        if LLine <> '' then
        begin
          if Result <> '' then
            Result := Result + sLineBreak;
          Result := Result + Format('%s - %s: %s', [
            TDateText.Show(TJsonHelper.Str(TJSONObject(LRoom), 'arrivalDate')),
            TDateText.Show(TJsonHelper.Str(TJSONObject(LRoom), 'departureDate')), LLine]);
        end;
      end;
    end;
  finally
    LRoot.Free;
  end;
end;

class function TBookingTexts.ChangeType(const AType: string): string;
begin
  Result := AType;
  if AType = 'Created' then
    Result := TLocalizer.Text('Bookings.ChangeCreated', 'Created')
  else if AType = 'BookingChanged' then
    Result := TLocalizer.Text('Bookings.ChangeBooking', 'Booking changed')
  else if AType = 'RoomAdded' then
    Result := TLocalizer.Text('Bookings.ChangeRoomAdded', 'Room added')
  else if AType = 'RoomChanged' then
    Result := TLocalizer.Text('Bookings.ChangeRoom', 'Room changed')
  else if AType = 'GuestsChanged' then
    Result := TLocalizer.Text('Bookings.ChangeGuests', 'Guests changed')
  else if AType = 'FlightsChanged' then
    Result := TLocalizer.Text('Bookings.ChangeFlights', 'Flights changed')
  else if AType = 'StatusChanged' then
    Result := TLocalizer.Text('Bookings.ChangeStatus', 'Status changed')
  else if AType = 'Overbooked' then
    Result := TLocalizer.Text('Bookings.ChangeOverbooked', 'Saved without allotment')
  else if AType = 'Cancelled' then
    Result := TLocalizer.Caption(C_CAP_CANCELLED, 'Cancelled')
  else if AType = 'Reopened' then
    Result := TLocalizer.Text('Bookings.ChangeReopened', 'Reopened')
  else if AType = 'OptionExpired' then
    Result := TLocalizer.Text('Bookings.ChangeOptionExpired', 'Option expired')
  else if AType = 'NoShow' then
    Result := TLocalizer.Caption(C_CAP_NO_SHOW, 'No Show')
  else if AType = 'Locked' then
    Result := TLocalizer.Caption(C_CAP_LOCKED, 'Locked')
  else if AType = 'Unlocked' then
    Result := TLocalizer.Text('Bookings.ChangeUnlocked', 'Unlocked');
end;

class function TBookingTexts.FieldCaption(const AField: string): string;
begin
  Result := AField;
  if AField = 'operatorID' then
    Result := TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator')
  else if AField = 'companyID' then
    Result := TLocalizer.Caption(C_CAP_COMPANY, 'Company')
  else if AField = 'voucher' then
    Result := TLocalizer.Caption(C_CAP_VOUCHER, 'Voucher')
  else if AField = 'soldDate' then
    Result := TLocalizer.Caption(C_CAP_SALES_DATE, 'Sales Date')
  else if AField = 'marketID' then
    Result := TLocalizer.Caption(C_CAP_MARKET, 'Market')
  else if AField = 'countryID' then
    Result := TLocalizer.Caption(C_CAP_COUNTRY, 'Country')
  else if AField = 'serviceID' then
    Result := TLocalizer.Caption(C_CAP_SERVICE, 'Service Type')
  else if AField = 'hotelID' then
    Result := TLocalizer.Caption(C_CAP_HOTEL, 'Hotel')
  else if AField = 'roomID' then
    Result := TLocalizer.Caption(C_CAP_ROOM, 'Room')
  else if AField = 'boardID' then
    Result := TLocalizer.Caption(C_CAP_BOARD, 'Board')
  else if AField = 'arrivalDate' then
    Result := TLocalizer.Caption(C_CAP_ARRIVAL, 'Arrival Date')
  else if AField = 'departureDate' then
    Result := TLocalizer.Caption(C_CAP_DEPARTURE, 'Departure Date')
  else if AField = 'adult' then
    Result := TLocalizer.Caption(C_CAP_ADULT, 'Adult')
  else if AField = 'child' then
    Result := TLocalizer.Caption(C_CAP_CHILD, 'Child')
  else if AField = 'infant' then
    Result := TLocalizer.Caption(C_CAP_INFANT, 'Infant')
  else if AField = 'status' then
    Result := TLocalizer.Caption(C_CAP_STATUS, 'Status')
  else if AField = 'selling' then
    Result := TLocalizer.Caption(C_CAP_PRICE, 'Selling Price');
end;

class function TBookingTexts.FieldValue(const AChoices: TBookingChoices; const AField: string;
  const AValue: string): string;
var
  LID: Integer;
begin
  Result := AValue;
  LID    := StrToIntDef(AValue, C_NO_ID);
  if AField = 'operatorID' then
    Result := AChoices.CodeOf(C_KIND_OPERATOR, LID)
  else if AField = 'companyID' then
    Result := AChoices.NameOf(C_KIND_COMPANY, LID)
  else if AField = 'marketID' then
    Result := AChoices.CodeOf(C_KIND_MARKET, LID)
  else if AField = 'countryID' then
    Result := AChoices.CodeOf(C_KIND_COUNTRY, LID)
  else if AField = 'serviceID' then
    Result := AChoices.NameOf(C_KIND_SERVICE, LID)
  else if AField = 'hotelID' then
    Result := AChoices.NameOf(C_KIND_HOTEL, LID)
  else if AField = 'boardID' then
    Result := AChoices.CodeOf(C_KIND_BOARD, LID)
  else if AField = 'status' then
    Result := StatusText(LID);
end;

class function TBookingTexts.ChangeDetails(const AChoices: TBookingChoices; const ADetails: string): string;
var
  LNew: TJSONValue;
  LOld: TJSONValue;
  LPair: TJSONPair;
  LPart: string;
  LRoot: TJSONValue;
  LValue: string;
begin
  Result := '';
  LRoot  := TJSONObject.ParseJSONValue(ADetails);
  try
    LOld := nil;
    LNew := nil;
    if LRoot is TJSONObject then
    begin
      LOld := TJsonHelper.Find(TJSONObject(LRoot), 'old');
      LNew := TJsonHelper.Find(TJSONObject(LRoot), 'new');
    end;
    if LNew is TJSONNumber then
      Result := StatusText(StrToIntDef(LNew.Value, C_NO_ID))
    else if LNew is TJSONObject then
    begin
      for LPair in TJSONObject(LNew) do
      begin
        LValue := '';
        if LOld is TJSONObject then
          LValue := TJsonHelper.Str(TJSONObject(LOld), LPair.JsonString.Value);
        LPart := '';
        if (LOld is TJSONObject) and (LValue <> TJsonHelper.Str(TJSONObject(LNew), LPair.JsonString.Value)) then
          LPart := Format('%s: %s -> %s', [FieldCaption(LPair.JsonString.Value),
            FieldValue(AChoices, LPair.JsonString.Value, LValue),
            FieldValue(AChoices, LPair.JsonString.Value, LPair.JsonValue.Value)]);
        if (Result <> '') and (LPart <> '') then
          Result := Result + '; ';
        Result := Result + LPart;
      end;
    end;
  finally
    LRoot.Free;
  end;
end;

class function TBookingTexts.Amount(ARow: TJSONObject; const AField: string): string;
var
  LValue: Double;
begin
  Result := '';
  if TryStrToFloat(TJsonHelper.Str(ARow, AField), LValue, TFormatSettings.Invariant) then
    Result := FormatFloat(C_AMOUNT_FORMAT, LValue);
end;

class function TBookingTexts.LocalToUtc(const ADate: string; const ATime: string): string;
var
  LDate: TDateTime;
  LTime: string;
begin
  Result := '';
  LTime  := ATime;
  if LTime = '' then
    LTime := '23:59';
  if (Length(ADate) = C_ISO_LENGTH) and TryISO8601ToDate(Format('%sT%s:00', [ADate, LTime]), LDate, True) then
    Result := DateToISO8601(TTimeZone.Local.ToUniversalTime(LDate), True).Substring(0, 19) + 'Z';
end;

class function TBookingTexts.IsRange(const AFrom: string; const ATo: string): Boolean;
var
  LFrom: TDateTime;
  LTo: TDateTime;
begin
  Result := (Length(AFrom) = C_ISO_LENGTH) and (Length(ATo) = C_ISO_LENGTH) and
    TryISO8601ToDate(AFrom, LFrom, True) and TryISO8601ToDate(ATo, LTo, True) and (Trunc(LTo - LFrom) <= C_MAX_DAYS);
end;

end.
