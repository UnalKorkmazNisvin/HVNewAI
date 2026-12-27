unit uBookingJson;

interface

uses
  System.SysUtils,
  System.JSON,
  Data.DB;

type
  /// Gövde anlaşılamadı; servis HTTP 400'e çevirir.
  EBookingRequest = class(Exception);

  /// Rezervasyon uçlarının JSON'u. Alan adları SaveBooking belgesiyle aynı biçimdedir: kolon adının ilk harfi küçük
  /// (BookingRoomID -> bookingRoomID). Veritabanına erişmez.
  TBookingJson = class
  strict private
    class function WarningsToArray(const AText: string): TJSONArray; static;
  public
    class function JsonName(const AFieldName: string): string; static;
    /// Geçerli satırın alanlarını ATarget'a ekler. RequestResult yazılmaz; Warnings metni ("NoPrice,NotAvailable")
    /// diziye çevrilir.
    class procedure AddRow(ATarget: TJSONObject; ADataSet: TDataSet); static;
    /// Geçerli konumdan sona kadar olan satırlar
    class function RowsToArray(ADataSet: TDataSet): TJSONArray; static;
    /// Gövdeyi nesneye çevirir; boş gövde boş nesnedir. AFields verilmişse listede olmayan alan reddedilir: iptalde
    /// yanlış yazılan "bookingRoomIDs" yok sayılsaydı bütün odalar iptal edilirdi.
    class function ParseBody(const AText: string; const AFields: array of string): TJSONObject; static;
    /// [1,2] -> '1,2'. Alan yoksa ya da null ise boş metin; boş dizi ve sayı olmayan eleman hatadır.
    class function IdList(ABody: TJSONObject; const AName: string): string; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.StrUtils,
  uEntityRepository;

const
  C_FIELD_RESULT   = 'RequestResult';
  C_FIELD_WARNINGS = 'Warnings';

class function TBookingJson.JsonName(const AFieldName: string): string;
begin
  Result := LowerCase(Copy(AFieldName, 1, 1)) + Copy(AFieldName, 2, MaxInt);
end;

class function TBookingJson.WarningsToArray(const AText: string): TJSONArray;
var
  LItem: string;
begin
  Result := TJSONArray.Create;
  try
    if AText <> '' then
    begin
      for LItem in SplitString(AText, ',') do
        Result.Add(LItem);
    end;
  except
    Result.Free;
    raise;
  end;
end;

class procedure TBookingJson.AddRow(ATarget: TJSONObject; ADataSet: TDataSet);
var
  LIndex: Integer;
  LPair: TJSONPair;
  LRow: TJSONObject;
begin
  // Tarih, UTC ve null kuralları genel uçlarla aynıdır; yalnızca adlar değişir.
  LRow := TEntityRepository.RowToJson(ADataSet, ADataSet.FindField(C_FIELD_RESULT));
  try
    for LIndex := 0 to LRow.Count - 1 do
    begin
      LPair := LRow.Pairs[LIndex];
      if SameText(LPair.JsonString.Value, C_FIELD_WARNINGS) then
        ATarget.AddPair(JsonName(C_FIELD_WARNINGS), WarningsToArray(ADataSet.FieldByName(C_FIELD_WARNINGS).AsString))
      else
        ATarget.AddPair(JsonName(LPair.JsonString.Value), LPair.JsonValue.Clone as TJSONValue);
    end;
  finally
    LRow.Free;
  end;
end;

class function TBookingJson.RowsToArray(ADataSet: TDataSet): TJSONArray;
var
  LRow: TJSONObject;
begin
  Result := TJSONArray.Create;
  try
    while not ADataSet.Eof do
    begin
      LRow := TJSONObject.Create;
      Result.AddElement(LRow);
      AddRow(LRow, ADataSet);
      ADataSet.Next;
    end;
  except
    Result.Free;
    raise;
  end;
end;

class function TBookingJson.ParseBody(const AText: string; const AFields: array of string): TJSONObject;
var
  LIndex: Integer;
  LValue: TJSONValue;
begin
  if Trim(AText) = '' then
    Exit(TJSONObject.Create);
  LValue := TJSONObject.ParseJSONValue(AText);
  try
    if not (LValue is TJSONObject) then
      raise EBookingRequest.Create('The request body must be a JSON object');
    Result := TJSONObject(LValue);
    if Length(AFields) > 0 then
    begin
      for LIndex := 0 to Result.Count - 1 do
      begin
        if not MatchStr(Result.Pairs[LIndex].JsonString.Value, AFields) then
          raise EBookingRequest.CreateFmt('The field "%s" is not known; expected: %s',
            [Copy(Result.Pairs[LIndex].JsonString.Value, 1, 60), string.Join(', ', AFields)]);
      end;
    end;
  except
    LValue.Free;
    raise;
  end;
end;

class function TBookingJson.IdList(ABody: TJSONObject; const AName: string): string;
var
  LID: Integer;
  LItem: TJSONValue;
  LValue: TJSONValue;
begin
  Result := '';
  LValue := ABody.GetValue(AName);
  if (LValue = nil) or (LValue is TJSONNull) then
    Exit;
  if not (LValue is TJSONArray) or (TJSONArray(LValue).Count = 0) then
    raise EBookingRequest.CreateFmt('"%s" must be a list of numbers with at least one item', [AName]);
  for LItem in TJSONArray(LValue) do
  begin
    if not (LItem is TJSONNumber) or not TryStrToInt(LItem.Value, LID) or (LID <= 0) then
      raise EBookingRequest.CreateFmt('"%s" must be a list of numbers', [AName]);
    if Result <> '' then
      Result := Result + ',';
    Result := Result + LID.ToString;
  end;
end;

end.
