unit uSaleJson;

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  uSaleEngine;

type
  /// İstek geçersiz; istemciye 400 olarak döner.
  ESaleRequest = class(Exception);

  TSaleRequest = record
    Query: TSaleQuery;
    /// Boş: bütün oteller
    HotelIDs: TArray<Integer>;
  end;

  /// Satış sorgusunun JSON biçimi (sales/search)
  TSaleJson = class
  strict private
    class function ReadBoolean(AData: TJSONObject; const AName: string): Boolean; static;
    class function ReadDay(AData: TJSONObject; const AName: string; ADefault: Integer): Integer; static;
    class function ReadInteger(AData: TJSONObject; const AName: string; ADefault, AMin,
      AMax: Integer): Integer; static;
    class function ReadIntegers(AData: TJSONObject; const AName: string; AMaxCount,
      AMax: Integer): TArray<Integer>; static;
  public
    /// AToday: gün (TDate tam kısmı). Alan adları tabloya uyar: OperatorID, HotelIDs, RoomID, BoardID, CountryID,
    /// SoldDate, ArrivalDate (yyyy-mm-dd), Nights, Rooms, Adult, AdultAges, ChildAges, IsHoneymoon, IsCompanyCard,
    /// IsExpedient, AllStates.
    /// AOperatorID > 0: entegratör araması. Operatör anahtarınkidir, satış günü bugündür; iç kullanım alanları
    /// (IsCompanyCard, IsExpedient, AllStates) okunmaz.
    class function Parse(const AText: string; AToday: Integer; AOperatorID: Integer = 0): TSaleRequest; static;
    /// {"items":[...],"total":n}, UTF-8. AIsInternal False: alış kontratı, alış tutarı ve durum yazılmaz.
    /// Next... alanları yalnızca konaklama iki kontrata yayılıyorsa vardır.
    class function Write(AOffers: TList<TSaleOffer>; AIsInternal: Boolean = True): TBytes; static;
  end;

implementation

uses
  System.DateUtils;

const
  C_DAY_LENGTH = 10;
  C_MAX_ADULTS = 20;
  C_MAX_AGE = 120;
  C_MAX_CHILDREN = 10;
  C_MAX_HOTELS = 2000;
  C_MAX_ROOMS = 99;
  C_TEXT_FIXED = 64;
  C_TEXT_PER_OFFER = 400;

type
  /// Yanıtın baytları. Yalnızca ASCII yazılır; sayı için metin nesnesi oluşturulmaz.
  TSaleText = record
  strict private
    FBytes: TBytes;
    FCount: Integer;
    procedure AddDigits(AValue: Int64; AMinDigits: Integer);
  public
    procedure Add(const AText: string);
    /// AValue binde birdir.
    procedure AddAmount(const AName: string; AHasValue: Boolean; AValue: Int64);
    procedure AddNumber(const AName: string; AValue: Int64);
    procedure Reserve(ACount: Integer);
    function ToBytes: TBytes;
  end;

{ TSaleText }

procedure TSaleText.Reserve(ACount: Integer);
begin
  if FCount + ACount > Length(FBytes) then
    SetLength(FBytes, Length(FBytes) * 2 + ACount);
end;

procedure TSaleText.Add(const AText: string);
var
  LIndex: Integer;
begin
  Reserve(Length(AText));
  for LIndex := 1 to Length(AText) do
    FBytes[FCount + LIndex - 1] := Byte(Ord(AText[LIndex]));
  Inc(FCount, Length(AText));
end;

procedure TSaleText.AddDigits(AValue: Int64; AMinDigits: Integer);
var
  LCount: Integer;
  LDigits: array [0 .. 19] of Byte;
begin
  LCount := 0;
  while (AValue > 0) or (LCount < AMinDigits) do
  begin
    LDigits[LCount] := Ord('0') + AValue mod 10;
    AValue := AValue div 10;
    Inc(LCount);
  end;
  Reserve(LCount);
  while LCount > 0 do
  begin
    Dec(LCount);
    FBytes[FCount] := LDigits[LCount];
    Inc(FCount);
  end;
end;

procedure TSaleText.AddNumber(const AName: string; AValue: Int64);
begin
  Add(AName);
  if AValue < 0 then
    Add('-');
  AddDigits(Abs(AValue), 1);
end;

procedure TSaleText.AddAmount(const AName: string; AHasValue: Boolean; AValue: Int64);
begin
  Add(AName);
  if AHasValue then
  begin
    if AValue < 0 then
      Add('-');
    AddDigits(Abs(AValue) div 1000, 1);
    Add('.');
    AddDigits(Abs(AValue) mod 1000, 3);
  end
  else
    Add('null');
end;

function TSaleText.ToBytes: TBytes;
begin
  SetLength(FBytes, FCount);
  Result := FBytes;
end;

{ TSaleJson }

class function TSaleJson.ReadBoolean(AData: TJSONObject; const AName: string): Boolean;
var
  LValue: TJSONValue;
begin
  LValue := AData.GetValue(AName);
  Result := (LValue <> nil) and ((LValue.Value = '1') or SameText(LValue.Value, 'true'));
end;

class function TSaleJson.ReadInteger(AData: TJSONObject; const AName: string; ADefault, AMin,
  AMax: Integer): Integer;
var
  LValue: TJSONValue;
begin
  Result := ADefault;
  LValue := AData.GetValue(AName);
  if (LValue <> nil) and not (LValue is TJSONNull) then
    if not TryStrToInt(LValue.Value, Result) then
      raise ESaleRequest.CreateFmt('%s is not a number', [AName]);
  if (Result < AMin) or (Result > AMax) then
    raise ESaleRequest.CreateFmt('%s must be between %d and %d', [AName, AMin, AMax]);
end;

class function TSaleJson.ReadDay(AData: TJSONObject; const AName: string; ADefault: Integer): Integer;
var
  LDate: TDateTime;
  LValue: TJSONValue;
begin
  Result := ADefault;
  LValue := AData.GetValue(AName);
  if (LValue <> nil) and not (LValue is TJSONNull) then
  begin
    // Yalnızca gün: saat ve dilim verilirse gün kayabilir.
    if (LValue.Value.Length <> C_DAY_LENGTH) or not TryISO8601ToDate(LValue.Value, LDate, True) then
      raise ESaleRequest.CreateFmt('%s must be a date (yyyy-mm-dd)', [AName]);
    Result := Trunc(LDate);
  end;
  if Result = 0 then
    raise ESaleRequest.CreateFmt('%s is required', [AName]);
end;

class function TSaleJson.ReadIntegers(AData: TJSONObject; const AName: string; AMaxCount,
  AMax: Integer): TArray<Integer>;
var
  LArray: TJSONArray;
  LIndex: Integer;
  LValue: TJSONValue;
begin
  Result := nil;
  LValue := AData.GetValue(AName);
  if (LValue <> nil) and not (LValue is TJSONNull) then
  begin
    if not (LValue is TJSONArray) then
      raise ESaleRequest.CreateFmt('%s must be an array', [AName]);
    LArray := TJSONArray(LValue);
    if LArray.Count > AMaxCount then
      raise ESaleRequest.CreateFmt('%s can have at most %d values', [AName, AMaxCount]);
    SetLength(Result, LArray.Count);
    for LIndex := 0 to LArray.Count - 1 do
      if not TryStrToInt(LArray.Items[LIndex].Value, Result[LIndex]) or (Result[LIndex] < 0)
        or (Result[LIndex] > AMax) then
        raise ESaleRequest.CreateFmt('%s has a value that is not valid', [AName]);
  end;
end;

class function TSaleJson.Parse(const AText: string; AToday, AOperatorID: Integer): TSaleRequest;
var
  LData: TJSONObject;
  LValue: TJSONValue;
begin
  Result := Default(TSaleRequest);
  LValue := TJSONObject.ParseJSONValue(AText);
  try
    if not (LValue is TJSONObject) then
      raise ESaleRequest.Create('The request body must be a JSON object');
    LData := TJSONObject(LValue);
    Result.HotelIDs := ReadIntegers(LData, 'HotelIDs', C_MAX_HOTELS, MaxInt);
    Result.Query.OperatorID := ReadInteger(LData, 'OperatorID', AOperatorID, 1, MaxInt);
    if (AOperatorID > 0) and (Result.Query.OperatorID <> AOperatorID) then
      raise ESaleRequest.Create('The API key does not belong to this operator');
    Result.Query.RoomID := ReadInteger(LData, 'RoomID', 0, 0, MaxInt);
    Result.Query.BoardID := ReadInteger(LData, 'BoardID', 0, 0, MaxInt);
    Result.Query.CountryID := ReadInteger(LData, 'CountryID', 0, 0, MaxInt);
    Result.Query.Today := AToday;
    Result.Query.SoldDay := AToday;
    Result.Query.ArrivalDay := ReadDay(LData, 'ArrivalDate', 0);
    Result.Query.Nights := ReadInteger(LData, 'Nights', 0, 1, C_MaxNights);
    Result.Query.Rooms := ReadInteger(LData, 'Rooms', 1, 1, C_MAX_ROOMS);
    Result.Query.Adult := ReadInteger(LData, 'Adult', 0, 1, C_MAX_ADULTS);
    Result.Query.AdultAges := ReadIntegers(LData, 'AdultAges', C_MAX_ADULTS, C_MAX_AGE);
    Result.Query.ChildAges := ReadIntegers(LData, 'ChildAges', C_MAX_CHILDREN, C_MAX_AGE);
    Result.Query.IsHoneymoon := ReadBoolean(LData, 'IsHoneymoon');
    if AOperatorID <= 0 then
    begin
      Result.Query.SoldDay := ReadDay(LData, 'SoldDate', AToday);
      Result.Query.IsCompanyCard := ReadBoolean(LData, 'IsCompanyCard');
      Result.Query.IsExpedient := ReadBoolean(LData, 'IsExpedient');
      Result.Query.AllStates := ReadBoolean(LData, 'AllStates');
    end;
  finally
    LValue.Free;
  end;
end;

/// Nesne ağacı ve ara metin kurulmaz: yanıt doğrudan bayt olarak yazılır.
class function TSaleJson.Write(AOffers: TList<TSaleOffer>; AIsInternal: Boolean): TBytes;
var
  LIndex: Integer;
  LOffer: TSaleOffer;
  LText: TSaleText;
begin
  LText := Default(TSaleText);
  LText.Reserve(C_TEXT_FIXED + AOffers.Count * C_TEXT_PER_OFFER);
  LText.Add('{"items":[');
  for LIndex := 0 to AOffers.Count - 1 do
  begin
    LOffer := AOffers[LIndex];
    if LIndex > 0 then
      LText.Add(',');
    LText.AddNumber('{"HotelID":', LOffer.HotelID);
    LText.AddNumber(',"ContractID":', LOffer.ContractID);
    LText.AddNumber(',"RevisionID":', LOffer.RevisionID);
    LText.AddNumber(',"RoomID":', LOffer.RoomID);
    LText.AddNumber(',"BoardID":', LOffer.BoardID);
    LText.AddNumber(',"CurrencyID":', LOffer.CurrencyID);
    LText.AddNumber(',"ContractPaxID":', LOffer.ContractPaxID);
    LText.AddNumber(',"Adult":', LOffer.Adult);
    LText.AddNumber(',"Child":', LOffer.Child);
    LText.AddNumber(',"Infant":', LOffer.Infant);
    LText.AddAmount(',"SellingTotal":', LOffer.HasSelling, LOffer.SellingTotal);
    LText.AddNumber(',"FreeRooms":', LOffer.FreeRooms);
    if LOffer.NextContractID > 0 then
    begin
      LText.AddNumber(',"NextContractID":', LOffer.NextContractID);
      LText.AddNumber(',"NextRevisionID":', LOffer.NextRevisionID);
      LText.Add(',"NextDate":"' + FormatDateTime('yyyy-mm-dd', LOffer.NextDay) + '"');
      LText.AddNumber(',"NextBoardID":', LOffer.NextBoardID);
      LText.AddNumber(',"NextPaxID":', LOffer.NextPaxID);
    end;
    if AIsInternal then
    begin
      LText.AddNumber(',"BuyingContractID":', LOffer.BuyingContractID);
      LText.AddNumber(',"BuyingRevisionID":', LOffer.BuyingRevisionID);
      LText.AddNumber(',"BuyingPaxID":', LOffer.BuyingPaxID);
      LText.AddAmount(',"BuyingTotal":', LOffer.HasBuying, LOffer.BuyingTotal);
      LText.AddNumber(',"State":', LOffer.State);
      if LOffer.NextContractID > 0 then
      begin
        LText.AddNumber(',"NextBuyingContractID":', LOffer.NextBuyingContractID);
        LText.AddNumber(',"NextBuyingRevisionID":', LOffer.NextBuyingRevisionID);
        LText.AddNumber(',"NextBuyingPaxID":', LOffer.NextBuyingPaxID);
      end;
    end;
    LText.Add('}');
  end;
  LText.AddNumber('],"total":', AOffers.Count);
  LText.Add('}');
  Result := LText.ToBytes;
end;

end.
