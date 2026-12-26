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
    class function Parse(const AText: string; AToday: Integer): TSaleRequest; static;
    /// {"items":[...],"total":n}
    class function Write(AOffers: TList<TSaleOffer>): string; static;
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

function AmountText(AValue: Int64): string;
begin
  Result := (Abs(AValue) div 1000).ToString + '.' + Format('%.3d', [Abs(AValue) mod 1000]);
  if AValue < 0 then
    Result := '-' + Result;
end;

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

class function TSaleJson.Parse(const AText: string; AToday: Integer): TSaleRequest;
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
    Result.Query.OperatorID := ReadInteger(LData, 'OperatorID', 0, 1, MaxInt);
    Result.Query.RoomID := ReadInteger(LData, 'RoomID', 0, 0, MaxInt);
    Result.Query.BoardID := ReadInteger(LData, 'BoardID', 0, 0, MaxInt);
    Result.Query.CountryID := ReadInteger(LData, 'CountryID', 0, 0, MaxInt);
    Result.Query.Today := AToday;
    Result.Query.SoldDay := ReadDay(LData, 'SoldDate', AToday);
    Result.Query.ArrivalDay := ReadDay(LData, 'ArrivalDate', 0);
    Result.Query.Nights := ReadInteger(LData, 'Nights', 0, 1, C_MaxNights);
    Result.Query.Rooms := ReadInteger(LData, 'Rooms', 1, 1, C_MAX_ROOMS);
    Result.Query.Adult := ReadInteger(LData, 'Adult', 0, 1, C_MAX_ADULTS);
    Result.Query.AdultAges := ReadIntegers(LData, 'AdultAges', C_MAX_ADULTS, C_MAX_AGE);
    Result.Query.ChildAges := ReadIntegers(LData, 'ChildAges', C_MAX_CHILDREN, C_MAX_AGE);
    Result.Query.IsHoneymoon := ReadBoolean(LData, 'IsHoneymoon');
    Result.Query.IsCompanyCard := ReadBoolean(LData, 'IsCompanyCard');
    Result.Query.IsExpedient := ReadBoolean(LData, 'IsExpedient');
    Result.Query.AllStates := ReadBoolean(LData, 'AllStates');
  finally
    LValue.Free;
  end;
end;

/// Nesne ağacı kurulmaz: yüzlerce tekliflik yanıtta süre metin birleştirmededir.
class function TSaleJson.Write(AOffers: TList<TSaleOffer>): string;
var
  LBuilder: TStringBuilder;
  LIndex: Integer;
  LOffer: TSaleOffer;

  procedure Add(const AName: string; AValue: Integer);
  begin
    LBuilder.Append(',"').Append(AName).Append('":').Append(AValue);
  end;

  procedure AddAmount(const AName: string; AHasValue: Boolean; AValue: Int64);
  begin
    LBuilder.Append(',"').Append(AName).Append('":');
    if AHasValue then
      LBuilder.Append(AmountText(AValue))
    else
      LBuilder.Append('null');
  end;

begin
  LBuilder := TStringBuilder.Create(256 + AOffers.Count * 400);
  try
    LBuilder.Append('{"items":[');
    for LIndex := 0 to AOffers.Count - 1 do
    begin
      LOffer := AOffers[LIndex];
      if LIndex > 0 then
        LBuilder.Append(',');
      LBuilder.Append('{"HotelID":').Append(LOffer.HotelID);
      Add('ContractID', LOffer.ContractID);
      Add('RevisionID', LOffer.RevisionID);
      Add('BuyingContractID', LOffer.BuyingContractID);
      Add('BuyingRevisionID', LOffer.BuyingRevisionID);
      Add('RoomID', LOffer.RoomID);
      Add('BoardID', LOffer.BoardID);
      Add('CurrencyID', LOffer.CurrencyID);
      Add('ContractPaxID', LOffer.ContractPaxID);
      Add('BuyingPaxID', LOffer.BuyingPaxID);
      Add('Adult', LOffer.Adult);
      Add('Child', LOffer.Child);
      Add('Infant', LOffer.Infant);
      AddAmount('SellingTotal', LOffer.HasSelling, LOffer.SellingTotal);
      AddAmount('BuyingTotal', LOffer.HasBuying, LOffer.BuyingTotal);
      Add('FreeRooms', LOffer.FreeRooms);
      Add('State', LOffer.State);
      LBuilder.Append('}');
    end;
    LBuilder.Append('],"total":').Append(AOffers.Count).Append('}');
    Result := LBuilder.ToString;
  finally
    LBuilder.Free;
  end;
end;

end.
