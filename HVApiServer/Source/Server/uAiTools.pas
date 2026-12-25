unit uAiTools;

interface

uses
  System.SysUtils,
  System.JSON,
  FireDAC.Comp.Client;

type
  /// Aracın girdisi geçersiz. Mesaj modele is_error sonucu olarak döner; model girdiyi düzeltip yeniden dener.
  EAiToolInput = class(Exception);

  /// search_hotels girdisi ([common].[AiSearchHotels] parametreleri).
  TAiHotelQuery = record
    Name: string;
    Region: string;
    /// 0 = süzgeç yok; 1-5.
    Stars: Integer;
    ClassCode: string;
    /// 0 tümü, 1 otel, 2 otel grubu.
    Category: Integer;
    /// 1 aktif, 0 pasif, -1 tümü.
    Status: Integer;
    Limit: Integer;
    class function FromJson(const AJson: string): TAiHotelQuery; static;
  end;

  /// search_operators girdisi ([common].[AiSearchOperators] parametreleri).
  TAiOperatorQuery = record
    Name: string;
    Country: string;
    Market: string;
    Status: Integer;
    Limit: Integer;
    class function FromJson(const AJson: string): TAiOperatorQuery; static;
  end;

  /// Asistanın veri araçları. Her araç tek bir salt okunur saklı yordamı oturumdaki kullanıcıyla çağırır;
  /// yetki yordamın içindeki [system].[RequireGrant] ile denetlenir (kullanıcının göremediğini asistan da
  /// göremez). Serbest SQL yoktur. Yeni araç = yordam + DefinitionsJson'a tanım + Execute'a bir dal.
  TAiTools = class
  strict private
    class function ReadRows(AProc: TFDStoredProc): string; static;
    class function SearchHotels(AConnection: TFDConnection; AUsersID: Integer; const ALanguage: string;
      const AQuery: TAiHotelQuery): string; static;
    class function SearchOperators(AConnection: TFDConnection; AUsersID: Integer; const ALanguage: string;
      const AQuery: TAiOperatorQuery): string; static;
  public
    /// Messages API "tools" dizisi (JSON metni). Her çağrıda aynı metni döndürür (önbellek bozulmaz).
    class function DefinitionsJson: string; static;
    class function IsKnown(const AName: string): Boolean; static;
    /// Aracı çalıştırır; sonuç modele gidecek JSON metnidir. Geçersiz girdi EAiToolInput, yetki ve iş
    /// hataları yordamdan EFDDBEngineException (50400-50499) olarak gelir.
    class function Execute(AConnection: TFDConnection; AUsersID: Integer; const ALanguage: string;
      const AName: string; const AInputJson: string): string; static;
  end;

const
  C_AI_TOOL_SEARCH_HOTELS    = 'search_hotels';
  C_AI_TOOL_SEARCH_OPERATORS = 'search_operators';
  C_AI_TOOL_DEFAULT_LIMIT    = 25;
  C_AI_TOOL_MAX_LIMIT        = 50;

implementation

uses
  System.Variants,
  System.StrUtils,
  System.Generics.Collections,
  Data.DB,
  FireDAC.Stan.Param,
  uApiStoredProc;

const
  C_SCHEMA          = 'common';
  C_PROC_HOTELS     = 'AiSearchHotels';
  C_PROC_OPERATORS  = 'AiSearchOperators';
  C_COLUMN_TOTAL    = 'TotalCount';
  C_MAX_TEXT        = 100;
  C_MAX_CODE        = 10;
  C_STARS_MIN       = 1;
  C_STARS_MAX       = 5;
  C_STATUS_ACTIVE   = 1;
  C_STATUS_PASSIVE  = 0;
  C_STATUS_ANY      = -1;
  C_CATEGORY_ANY    = 0;
  C_CATEGORY_HOTEL  = 1;
  C_CATEGORY_GROUP  = 2;

  // Araç tanımları. Açıklamalar modele yöneliktir (İngilizce); değiştirmek önbelleği bir kez yeniler.
  C_TOOLS_JSON =
    '[' +
    '{"name":"search_hotels",' +
    '"description":"Search the hotel and hotel group cards that the current user is allowed to see. ' +
      'Use it for every question about hotels: by name or code, by location (city, region or sub-region such as ' +
      'Antalya, Kemer, Belek, Side, Alanya), by star class or by kind. All filters are optional and combined ' +
      'with AND. ' +
      'Returns total_count (number of all matching records), returned, and rows with hotel name, code, kind ' +
      '(1 hotel, 2 hotel group), class code and name, hotel category, sub-region, region, city, total rooms and ' +
      'status (1 active, 0 passive). Contract, price, allotment and reservation data is not available.",' +
    '"input_schema":{"type":"object","additionalProperties":false,"properties":{' +
      '"name":{"type":"string","description":"Text contained in the hotel name or hotel code."},' +
      '"region":{"type":"string","description":"City, region or sub-region name in English or Turkish, ' +
        'e.g. Belek, Side, Antalya. A city or region matches all hotels below it."},' +
      '"stars":{"type":"integer","minimum":1,"maximum":5,"description":"Star class. 4 returns 4* and 4*+ hotels."},' +
      '"class_code":{"type":"string","description":"Exact class code when stars is not enough: 1HV (1st grade ' +
        'holiday village), APT (apartment), BTQ (boutique hotel), TRH (touristy), OTH (other), or a star code such ' +
        'as 5*+."},' +
      '"kind":{"type":"string","enum":["hotel","hotel_group","any"],"description":"Default any."},' +
      '"status":{"type":"string","enum":["active","passive","any"],"description":"Default active."},' +
      '"limit":{"type":"integer","minimum":1,"maximum":50,"description":"Maximum rows to return. Default 25."}' +
    '}}},' +
    '{"name":"search_operators",' +
    '"description":"Search the tour operator cards that the current user is allowed to see, by name or code, ' +
      'country or market. All filters are optional and combined with AND. Returns total_count, returned, and rows ' +
      'with operator name, code, operator type (Tour Operator, Sub Tour Operator, Reseller, Operation Company), ' +
      'country, market and status (1 active, 0 passive).",' +
    '"input_schema":{"type":"object","additionalProperties":false,"properties":{' +
      '"name":{"type":"string","description":"Text contained in the operator name or code."},' +
      '"country":{"type":"string","description":"Country name in English or Turkish, e.g. Germany, Almanya."},' +
      '"market":{"type":"string","description":"Market name."},' +
      '"status":{"type":"string","enum":["active","passive","any"],"description":"Default active."},' +
      '"limit":{"type":"integer","minimum":1,"maximum":50,"description":"Maximum rows to return. Default 25."}' +
    '}}}' +
    ']';

function ParseInput(const AJson: string): TJSONObject;
var
  LJson: TJSONValue;
begin
  LJson := TJSONObject.ParseJSONValue(AJson);
  if not (LJson is TJSONObject) then
  begin
    LJson.Free;
    raise EAiToolInput.Create('Tool input must be a JSON object.');
  end;
  Result := TJSONObject(LJson);
end;

// Girdide yoksa ya da null ise boş metin. Metin değilse ya da AMaxLength'ten uzunsa EAiToolInput.
function ReadText(AInput: TJSONObject; const AName: string; AMaxLength: Integer): string;
var
  LValue: TJSONValue;
begin
  Result := '';
  LValue := AInput.FindValue(AName);
  if (LValue = nil) or (LValue is TJSONNull) then
    Exit;
  // TJSONNumber, TJSONString'den türer; sayı da ayrıca elenir.
  if not (LValue is TJSONString) or (LValue is TJSONNumber) then
    raise EAiToolInput.CreateFmt('"%s" must be a string.', [AName]);
  Result := Trim(TJSONString(LValue).Value);
  if Length(Result) > AMaxLength then
    raise EAiToolInput.CreateFmt('"%s" must be at most %d characters.', [AName, AMaxLength]);
end;

// Girdide yoksa ya da null ise ADefault. Tam sayı değilse ya da aralık dışındaysa EAiToolInput.
function ReadInt(AInput: TJSONObject; const AName: string; AMin: Integer; AMax: Integer;
  ADefault: Integer): Integer;
var
  LValue: TJSONValue;
begin
  Result := ADefault;
  LValue := AInput.FindValue(AName);
  if (LValue = nil) or (LValue is TJSONNull) then
    Exit;
  if not (LValue is TJSONNumber) or (Frac(TJSONNumber(LValue).AsDouble) <> 0) then
    raise EAiToolInput.CreateFmt('"%s" must be an integer.', [AName]);
  if (TJSONNumber(LValue).AsDouble < AMin) or (TJSONNumber(LValue).AsDouble > AMax) then
    raise EAiToolInput.CreateFmt('"%s" must be between %d and %d.', [AName, AMin, AMax]);
  Result := TJSONNumber(LValue).AsInt;
end;

// AChoices içindeki metinlerden biri olmalıdır; dönen değer AValues'taki karşılığıdır.
function ReadChoice(AInput: TJSONObject; const AName: string; const AChoices: array of string;
  const AValues: array of Integer; ADefault: Integer): Integer;
var
  LIndex: Integer;
  LText: string;
begin
  Result := ADefault;
  LText  := LowerCase(ReadText(AInput, AName, C_MAX_TEXT));
  if LText = '' then
    Exit;
  LIndex := IndexStr(LText, AChoices);
  if LIndex < 0 then
    raise EAiToolInput.CreateFmt('"%s" must be one of: %s.', [AName, string.Join(', ', AChoices)]);
  Result := AValues[LIndex];
end;

function ReadStatus(AInput: TJSONObject): Integer;
begin
  Result := ReadChoice(AInput, 'status', ['active', 'passive', 'any'],
    [C_STATUS_ACTIVE, C_STATUS_PASSIVE, C_STATUS_ANY], C_STATUS_ACTIVE);
end;

{ TAiHotelQuery }

class function TAiHotelQuery.FromJson(const AJson: string): TAiHotelQuery;
var
  LInput: TJSONObject;
begin
  Result := Default(TAiHotelQuery);
  LInput := ParseInput(AJson);
  try
    Result.Name      := ReadText(LInput, 'name', C_MAX_TEXT);
    Result.Region    := ReadText(LInput, 'region', C_MAX_TEXT);
    Result.Stars     := ReadInt(LInput, 'stars', C_STARS_MIN, C_STARS_MAX, 0);
    Result.ClassCode := UpperCase(ReadText(LInput, 'class_code', C_MAX_CODE));
    Result.Category  := ReadChoice(LInput, 'kind', ['hotel', 'hotel_group', 'any'],
      [C_CATEGORY_HOTEL, C_CATEGORY_GROUP, C_CATEGORY_ANY], C_CATEGORY_ANY);
    Result.Status    := ReadStatus(LInput);
    Result.Limit     := ReadInt(LInput, 'limit', 1, C_AI_TOOL_MAX_LIMIT, C_AI_TOOL_DEFAULT_LIMIT);
  finally
    LInput.Free;
  end;
end;

{ TAiOperatorQuery }

class function TAiOperatorQuery.FromJson(const AJson: string): TAiOperatorQuery;
var
  LInput: TJSONObject;
begin
  Result := Default(TAiOperatorQuery);
  LInput := ParseInput(AJson);
  try
    Result.Name    := ReadText(LInput, 'name', C_MAX_TEXT);
    Result.Country := ReadText(LInput, 'country', C_MAX_TEXT);
    Result.Market  := ReadText(LInput, 'market', C_MAX_TEXT);
    Result.Status  := ReadStatus(LInput);
    Result.Limit   := ReadInt(LInput, 'limit', 1, C_AI_TOOL_MAX_LIMIT, C_AI_TOOL_DEFAULT_LIMIT);
  finally
    LInput.Free;
  end;
end;

{ TAiTools }

function TextOrNull(const AValue: string): Variant;
begin
  if AValue = '' then
    Result := Null
  else
    Result := AValue;
end;

function IntOrNull(AValue: Integer): Variant;
begin
  if AValue <= 0 then
    Result := Null
  else
    Result := AValue;
end;

class function TAiTools.DefinitionsJson: string;
begin
  Result := C_TOOLS_JSON;
end;

class function TAiTools.IsKnown(const AName: string): Boolean;
begin
  Result := (AName = C_AI_TOOL_SEARCH_HOTELS) or (AName = C_AI_TOOL_SEARCH_OPERATORS);
end;

// Sonuç: {"rows":[{...},...],"total_count":n,"returned":m}. Toplam sayı her satırdaki TotalCount kolonundan
// alınır; satırlarda tekrarlanmaz.
class function TAiTools.ReadRows(AProc: TFDStoredProc): string;
var
  LField: TField;
  LIndex: Integer;
  LResult: TJSONObject;
  LRow: TJSONObject;
  LRows: TJSONArray;
  LTotal: Integer;
begin
  LTotal  := 0;
  LResult := TJSONObject.Create;
  try
    LRows := TJSONArray.Create;
    LResult.AddPair('rows', LRows);
    while not AProc.Eof do
    begin
      LRow := TJSONObject.Create;
      LRows.AddElement(LRow);
      for LIndex := 0 to AProc.FieldCount - 1 do
      begin
        LField := AProc.Fields[LIndex];
        if SameText(LField.FieldName, C_COLUMN_TOTAL) then
          LTotal := LField.AsInteger
        else if LField.IsNull then
          LRow.AddPair(LField.FieldName, TJSONNull.Create)
        else if LField.DataType in [ftSmallint, ftInteger, ftWord, ftShortint, ftByte, ftLargeint, ftAutoInc] then
          LRow.AddPair(LField.FieldName, TJSONNumber.Create(LField.AsLargeInt))
        else
          LRow.AddPair(LField.FieldName, LField.AsString);
      end;
      AProc.Next;
    end;
    LResult.AddPair('total_count', TJSONNumber.Create(LTotal));
    LResult.AddPair('returned', TJSONNumber.Create(LRows.Count));
    Result := LResult.ToJSON;
  finally
    LResult.Free;
  end;
end;

class function TAiTools.SearchHotels(AConnection: TFDConnection; AUsersID: Integer; const ALanguage: string;
  const AQuery: TAiHotelQuery): string;
var
  LProc: TFDStoredProc;
begin
  LProc := TApiStoredProc.New(AConnection, C_SCHEMA, C_PROC_HOTELS);
  try
    TApiStoredProc.Param(LProc, 'UserId').Value    := AUsersID;
    TApiStoredProc.Param(LProc, 'Language').Value  := ALanguage;
    TApiStoredProc.Param(LProc, 'Name').Value      := TextOrNull(AQuery.Name);
    TApiStoredProc.Param(LProc, 'Region').Value    := TextOrNull(AQuery.Region);
    TApiStoredProc.Param(LProc, 'Stars').Value     := IntOrNull(AQuery.Stars);
    TApiStoredProc.Param(LProc, 'ClassCode').Value := TextOrNull(AQuery.ClassCode);
    TApiStoredProc.Param(LProc, 'Category').Value  := IntOrNull(AQuery.Category);
    TApiStoredProc.Param(LProc, 'Status').Value    := AQuery.Status;
    TApiStoredProc.Param(LProc, 'Top').Value       := AQuery.Limit;
    LProc.Open;
    Result := ReadRows(LProc);
  finally
    LProc.Free;
  end;
end;

class function TAiTools.SearchOperators(AConnection: TFDConnection; AUsersID: Integer; const ALanguage: string;
  const AQuery: TAiOperatorQuery): string;
var
  LProc: TFDStoredProc;
begin
  LProc := TApiStoredProc.New(AConnection, C_SCHEMA, C_PROC_OPERATORS);
  try
    TApiStoredProc.Param(LProc, 'UserId').Value   := AUsersID;
    TApiStoredProc.Param(LProc, 'Language').Value := ALanguage;
    TApiStoredProc.Param(LProc, 'Name').Value     := TextOrNull(AQuery.Name);
    TApiStoredProc.Param(LProc, 'Country').Value  := TextOrNull(AQuery.Country);
    TApiStoredProc.Param(LProc, 'Market').Value   := TextOrNull(AQuery.Market);
    TApiStoredProc.Param(LProc, 'Status').Value   := AQuery.Status;
    TApiStoredProc.Param(LProc, 'Top').Value      := AQuery.Limit;
    LProc.Open;
    Result := ReadRows(LProc);
  finally
    LProc.Free;
  end;
end;

class function TAiTools.Execute(AConnection: TFDConnection; AUsersID: Integer; const ALanguage: string;
  const AName: string; const AInputJson: string): string;
begin
  if AName = C_AI_TOOL_SEARCH_HOTELS then
    Result := SearchHotels(AConnection, AUsersID, ALanguage, TAiHotelQuery.FromJson(AInputJson))
  else if AName = C_AI_TOOL_SEARCH_OPERATORS then
    Result := SearchOperators(AConnection, AUsersID, ALanguage, TAiOperatorQuery.FromJson(AInputJson))
  else
    raise EAiToolInput.CreateFmt('Unknown tool: %s', [AName]);
end;

end.
