unit uScreenDefsRepository;

interface

uses
  System.SysUtils,
  System.JSON,
  Data.DB,
  FireDAC.Comp.Client;

type
  /// Ekran tanımları ([system].[Screen*] tabloları, Sql\072): masaüstü, web ve mobil istemcinin liste ekranları,
  /// arama bağlantıları ve form numarası -> ekran eşlemesi. GET v1/meta/screens bu sınıfın JSON'unu döndürür.
  ///   {"pages":[{"formId","entity","recordType"}],
  ///    "screens":[{"entity","typeValue","title","formId","keyField","typeFilter","hasLanguage","hasSubTypes",
  ///               "serverOrder","side":{...},"filter":{...,"options":[...]},"columns":[...]}],
  ///    "lookups":[{"entity","field","recordType","targetEntity","targetType","filterField","filterValue",
  ///               "labelSets"}]}
  /// "side" ve "filter" yalnızca tanımlıysa yazılır. typeValue = 0 tablonun temel tanımıdır; typeValue > 0 satırı
  /// o alt tanımın tam tanımıdır (istemci önce (entity, typeValue), yoksa (entity, 0) satırını kullanır).
  TScreenDefsRepository = class
  strict private
    FConnection: TFDConnection;
    class function JsonName(const AFieldName: string): string; static;
    class function FieldValue(AField: TField): TJSONValue; static;
    class function RowObject(ADataSet: TDataSet; const APrefix: string;
      const AExclude: array of string): TJSONObject; static;
  public
    constructor Create(AConnection: TFDConnection);
    /// AUsersID: oturumdaki kullanıcı ([system].[GetScreenDefs] @UserId; 0 ise yordam 401 fırlatır).
    function ScreensJson(AUsersID: Integer): string;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Collections,
  FireDAC.Stan.Param,
  uApiStoredProc;

const
  C_SCHEMA         = 'system';
  C_PROC           = 'GetScreenDefs';
  C_PARAM_USER_ID  = 'UserId';
  C_FIELD_ENTITY   = 'Entity';
  C_FIELD_TYPE     = 'TypeValue';
  C_FIELD_SIDE     = 'SideEntity';
  C_FIELD_FILTER   = 'FilterField';
  C_PREFIX_SIDE    = 'Side';
  C_PREFIX_FILTER  = 'Filter';
  C_SUFFIX_ID      = 'ID';
  C_KEY_SEPARATOR  = '|';
  // tinyint işaret kolonları JSON'da true / false yazılır.
  C_FLAG_FIELDS: array[0..4] of string = ('HasLanguage', 'HasSubTypes', 'ServerOrder', 'SideFlat', 'FilterApplyToSide');

constructor TScreenDefsRepository.Create(AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

// FormID -> formId, SideCaptionID -> sideCaptionId; önek (Side / Filter) çağıranda atılır.
class function TScreenDefsRepository.JsonName(const AFieldName: string): string;
begin
  Result := AFieldName;
  if EndsStr(C_SUFFIX_ID, Result) then
    Result := Copy(Result, 1, Length(Result) - Length(C_SUFFIX_ID)) + 'Id';
  if Result <> '' then
    Result[1] := LowerCase(Result[1])[1];
end;

class function TScreenDefsRepository.FieldValue(AField: TField): TJSONValue;
begin
  if MatchText(AField.FieldName, C_FLAG_FIELDS) then
    Result := TJSONBool.Create(AField.AsInteger <> 0)
  else if AField.DataType in [ftSmallint, ftInteger, ftWord, ftShortint, ftByte, ftLargeint, ftLongWord] then
    Result := TJSONNumber.Create(AField.AsInteger)
  else
    Result := TJSONString.Create(AField.AsString);
end;

// Satırın APrefix ile başlayan kolonlarını (APrefix boşsa AExclude dışındaki bütün kolonları) nesneye yazar.
class function TScreenDefsRepository.RowObject(ADataSet: TDataSet; const APrefix: string;
  const AExclude: array of string): TJSONObject;
var
  LField: TField;
  LName: string;
begin
  Result := TJSONObject.Create;
  for LField in ADataSet.Fields do
  begin
    LName := LField.FieldName;
    if MatchText(LName, AExclude) then
      Continue;
    if APrefix <> '' then
    begin
      if not StartsText(APrefix, LName) then
        Continue;
      LName := Copy(LName, Length(APrefix) + 1, MaxInt);
    end;
    Result.AddPair(JsonName(LName), FieldValue(LField));
  end;
end;

function TScreenDefsRepository.ScreensJson(AUsersID: Integer): string;
var
  LArray: TJSONArray;
  LExclude: TArray<string>;
  LField: TField;
  LFilter: TJSONObject;
  LKey: string;
  LProc: TFDStoredProc;
  LResult: TJSONObject;
  LScreen: TJSONObject;
  LScreens: TDictionary<string, TJSONObject>;

  function RowKey: string;
  begin
    Result := LProc.FieldByName(C_FIELD_ENTITY).AsString + C_KEY_SEPARATOR + LProc.FieldByName(C_FIELD_TYPE).AsString;
  end;

  // Sütun ve seçenek satırları ekranın dizisine eklenir; ekranı pasif olan satır atlanır (yordam zaten süzer).
  procedure AddChildren(const AArrayName: string; AToFilter: Boolean);
  var
    LParent: TJSONObject;
    LTarget: TJSONArray;
  begin
    while not LProc.Eof do
    begin
      if LScreens.TryGetValue(RowKey, LParent) then
      begin
        if AToFilter then
          LParent := LParent.GetValue(C_PREFIX_FILTER.ToLower) as TJSONObject;
        if LParent <> nil then
        begin
          LTarget := LParent.GetValue(AArrayName) as TJSONArray;
          if LTarget = nil then
          begin
            LTarget := TJSONArray.Create;
            LParent.AddPair(AArrayName, LTarget);
          end;
          LTarget.AddElement(RowObject(LProc, '', [C_FIELD_ENTITY, C_FIELD_TYPE]));
        end;
      end;
      LProc.Next;
    end;
  end;

begin
  LResult  := TJSONObject.Create;
  LScreens := TDictionary<string, TJSONObject>.Create;
  try
    LProc := TApiStoredProc.New(FConnection, C_SCHEMA, C_PROC);
    try
      TApiStoredProc.Param(LProc, C_PARAM_USER_ID).Value := AUsersID;
      // Yordam 5 sonuç kümesi döndürür. AutoClose açıkken FireDAC ilk kümenin son satırında komutu kapatır ve
      // NextRecordSet sonraki kümeleri bulamaz (ekran listesi gelir, tanımlar boş kalır).
      LProc.FetchOptions.AutoClose := False;
      LProc.Open;
      // 1. Ekran listesi
      LArray := TJSONArray.Create;
      LResult.AddPair('pages', LArray);
      while not LProc.Eof do
      begin
        LArray.AddElement(RowObject(LProc, '', []));
        LProc.Next;
      end;
      // 2. Liste ekranları: Side* ve Filter* kolonları alt nesnelere ayrılır.
      LProc.NextRecordSet;
      LArray := TJSONArray.Create;
      LResult.AddPair('screens', LArray);
      LExclude := [];
      for LField in LProc.Fields do
      begin
        if StartsText(C_PREFIX_SIDE, LField.FieldName) or StartsText(C_PREFIX_FILTER, LField.FieldName) then
          LExclude := LExclude + [LField.FieldName];
      end;
      while not LProc.Eof do
      begin
        LScreen := RowObject(LProc, '', LExclude);
        LArray.AddElement(LScreen);
        if LProc.FieldByName(C_FIELD_SIDE).AsString <> '' then
          LScreen.AddPair(C_PREFIX_SIDE.ToLower, RowObject(LProc, C_PREFIX_SIDE, []));
        if LProc.FieldByName(C_FIELD_FILTER).AsString <> '' then
        begin
          LFilter := RowObject(LProc, C_PREFIX_FILTER, []);
          LScreen.AddPair(C_PREFIX_FILTER.ToLower, LFilter);
        end;
        LKey := RowKey;
        LScreens.AddOrSetValue(LKey, LScreen);
        LProc.Next;
      end;
      // 3. Sütunlar, 4. seçim kutusu seçenekleri
      LProc.NextRecordSet;
      AddChildren('columns', False);
      LProc.NextRecordSet;
      AddChildren('options', True);
      // 5. Arama bağlantıları
      LProc.NextRecordSet;
      LArray := TJSONArray.Create;
      LResult.AddPair('lookups', LArray);
      while LProc.Active and not LProc.Eof do
      begin
        LArray.AddElement(RowObject(LProc, '', []));
        LProc.Next;
      end;
    finally
      LProc.Free;
    end;
    Result := LResult.ToJSON;
  finally
    LScreens.Free;
    LResult.Free;
  end;
end;

end.
