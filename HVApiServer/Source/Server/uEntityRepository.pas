unit uEntityRepository;

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  Data.DB,
  FireDAC.Comp.Client;

type
  /// İstemciden gelen veri bir parametreye çevrilemedi (ör. geçersiz tarih).
  EEntityData = class(Exception);
  EEntitySaveFailed = class(Exception);

  /// Genel "entity" uçlarıyla yönetilen bir tablonun yordamları.
  TEntityInfo = record
    /// İstemcinin kullandığı ad (küçük harf): 'system', 'commons', ...
    Name: string;
    /// Yordamların şeması: 'system' (tanımlar; liste bu unit'te) ya da 'common' (şirket, operatör, otel ...;
    /// liste Source\Common\uCommonEntities.pas içinde).
    Schema: string;
    /// Boşsa liste yoktur.
    ListProc: string;
    /// Boşsa tek kayıt okuma yoktur.
    ItemProc: string;
    /// Boşsa tablo bu uçlardan yazılamaz (salt okunur).
    CrudProc: string;
    /// Anahtar parametresinin adı ('@' olmadan): 'SystemID', ...
    KeyParam: string;
  end;

  /// Değerini her zaman sunucunun verdiği parametreler. İstemcinin gönderdiği veride aynı adlı
  /// alanlar olsa bile dikkate alınmaz.
  TEntityServerValues = record
    UsersID: Integer;
    Terminal: string;
    /// CREATE | UPDATE | DELETE; okuma yordamlarında boş.
    Request: string;
    /// True ise anahtar parametresi KeyValue'dan gelir (tek kayıt okuma ve yazma).
    UseKey: Boolean;
    KeyValue: Integer;
    /// Yalnızca kullanıcı kaydında: API'nin ürettiği PBKDF2 değeri; boşsa parolaya dokunulmaz.
    PasswordHash: string;
  end;

  /// [system] ve [common] şemalarındaki Get...List / Get...Item / Crud... yordamlarını tablodan bağımsız çağırır.
  /// Burada SQL metni ve tabloya özel kod yoktur: yordamın parametre listesi sunucudan okunur
  /// (TApiStoredProc) ve her parametre, istemcinin gönderdiği JSON'daki aynı adlı alandan doldurulur.
  /// Sonuç kümesi de kolon adlarıyla JSON'a çevrilir. Yeni bir tablo eklemek için yordamlarını yazıp
  /// C_ENTITIES listesine bir satır eklemek yeterlidir.
  /// Yetki ve iş kuralları yordamların içindedir ([system].[RequireGrant], [system].[RaiseError]).
  /// Bağlantının sahibi çağırandır.
  TEntityRepository = class
  strict private
    FConnection: TFDConnection;
    procedure BindParams(AProc: TFDStoredProc; const AInfo: TEntityInfo; AData: TJSONObject;
      const AValues: TEntityServerValues);
  public
    /// Yalnızca listedeki tablolar çağrılabilir; ad büyük/küçük harfe bakılmadan aranır.
    class function TryFind(const AName: string; out AInfo: TEntityInfo): Boolean; static;
    constructor Create(AConnection: TFDConnection);
    /// Liste yordamını çağırır ve yanıt metnini döndürür: {"items":[{"Kolon": değer, ...}, ...],"total":n}.
    /// Satırlar tek tek metne yazılır; tüm liste bellekte JSON ağacı olarak tutulmaz.
    function ListJson(const AInfo: TEntityInfo; AData: TJSONObject; const AValues: TEntityServerValues): string;
    /// Veri kümesinin geçerli konumundan sonuna kadar olan satırları liste yanıtına çevirir. Sonuçta TotalCount
    /// kolonu varsa (sayfalı liste yordamları) satırlara yazılmaz, değeri "total" olur; yoksa "total" satır
    /// sayısıdır.
    class function DataSetToListJson(ADataSet: TDataSet): string; static;
    /// Kaydın alanlarını AJson'a ekler. Kayıt yoksa False döner.
    function FillItem(const AInfo: TEntityInfo; AData: TJSONObject; const AValues: TEntityServerValues;
      AJson: TJSONObject): Boolean;
    /// Crud yordamını çağırır (AValues.Request) ve işlenen kaydın numarasını döndürür.
    function Save(const AInfo: TEntityInfo; AData: TJSONObject; const AValues: TEntityServerValues): Integer;
  end;

implementation

uses
  System.Generics.Collections,
  System.StrUtils,
  FireDAC.Stan.Param,
  uApiStoredProc,
  uCommonEntities,
  uOperationEntities,
  uExcursionEntities,
  uWorkspaceEntities;

const
  C_SCHEMA_SYSTEM = 'system';

  C_ENTITIES: array[0..11] of TEntityInfo = (
    (Name: 'system'; Schema: C_SCHEMA_SYSTEM;
     ListProc: 'GetSystemList'; ItemProc: 'GetSystemItem'; CrudProc: 'CrudSystem';
     KeyParam: 'SystemID'),
    (Name: 'commons'; Schema: C_SCHEMA_SYSTEM;
     ListProc: 'GetCommonList'; ItemProc: 'GetCommonItem'; CrudProc: 'CrudCommons';
     KeyParam: 'CommonID'),
    (Name: 'geographics'; Schema: C_SCHEMA_SYSTEM;
     ListProc: 'GetGeographicList'; ItemProc: 'GetGeographicItem'; CrudProc: 'CrudGeographics';
     KeyParam: 'GeographicID'),
    (Name: 'financials'; Schema: C_SCHEMA_SYSTEM;
     ListProc: 'GetFinancialList'; ItemProc: 'GetFinancialItem'; CrudProc: 'CrudFinancials';
     KeyParam: 'FinancialID'),
    (Name: 'users'; Schema: C_SCHEMA_SYSTEM; ListProc: 'GetUserList'; ItemProc: 'GetUserItem'; CrudProc: 'CrudUsers';
     KeyParam: 'UsersID'),
    (Name: 'usersgrants'; Schema: C_SCHEMA_SYSTEM;
     ListProc: 'GetUsersGrantList'; ItemProc: 'GetUsersGrantItem'; CrudProc: 'CrudUsersGrants';
     KeyParam: 'GrantsID'),
    // Tablo + tür -> form numarası listesi: istemcinin tanım menüsü ve System modülündeki Entities ekranı.
    (Name: 'entityforms'; Schema: C_SCHEMA_SYSTEM; ListProc: 'GetEntityFormList'; ItemProc: 'GetEntityFormItem';
     CrudProc: 'CrudEntityForms'; KeyParam: 'EntityFormsID'),
    // Salt okunur: tablonun türlere göre kayıt sayıları (modül dashboard'u). Data: {"Entity":"commons"}
    (Name: 'entitycounts'; Schema: C_SCHEMA_SYSTEM;
     ListProc: 'GetEntityTypeCounts'; ItemProc: ''; CrudProc: ''; KeyParam: ''),
    // Salt okunur: caption / mesaj ekranı. Ana gruplar ([Order] = 0) ve seçilen grubun kayıtları.
    // Kayıtlar "captions" uçlarıyla (CaptionService) yazılır.
    (Name: 'captiongroups'; Schema: C_SCHEMA_SYSTEM;
     ListProc: 'GetCaptionGroupList'; ItemProc: ''; CrudProc: ''; KeyParam: ''),
    (Name: 'captiondetails'; Schema: C_SCHEMA_SYSTEM;
     ListProc: 'GetCaptionDetailList'; ItemProc: ''; CrudProc: ''; KeyParam: ''),
    // Salt okunur: seçim listeleri (label set'leri); istemci girişten sonra tamamını bir kez alır.
    // Data: {"Language":"TR"} ya da tek set için {"Language":"TR","SetName":"Months"}
    (Name: 'labelsets'; Schema: C_SCHEMA_SYSTEM; ListProc: 'GetLabelSetList'; ItemProc: ''; CrudProc: ''; KeyParam: ''),
    // Oturum açan kullanıcının kendi profili (dil, ikon). Kayıt anahtarı yoktur: yordamlar kaydı her zaman
    // token'daki kullanıcıdan (@UserId) bulur; istemcinin gönderdiği Id dikkate alınmaz. Liste yoktur.
    (Name: 'myprofile'; Schema: C_SCHEMA_SYSTEM; ListProc: ''; ItemProc: 'GetMyProfile';
     CrudProc: 'SaveMyProfile'; KeyParam: ''));
  // [common] şemasındaki tablolar Source\Common\uCommonEntities.pas, [workspace] şemasındakiler
  // Source\Workspace\uWorkspaceEntities.pas içindeki listededir.

  // Değeri sunucunun verdiği parametreler
  C_PARAM_USER_ID       = 'UserId';
  C_PARAM_USER_TERMINAL = 'UserTerminal';
  C_PARAM_REQUEST       = 'Request';
  C_PARAM_PASSWORD_HASH = 'PasswordHash';
  C_PARAM_HASH_SCHEME   = 'HashScheme';
  // Kayıt izi ve durum kolonları: bir yordam bu adla parametre alsa bile istemciden doldurulmaz (NULL gider).
  // Bunları yalnızca yordamın kendisi yazar (Active = 9 silme, Created/Updated izleri, temporal kolonlar).
  C_SERVER_ONLY_PARAMS: array[0..9] of string = ('Active', 'Version', 'CreatedBy', 'CreatedTerminal',
    'CreatedAt', 'UpdatedBy', 'UpdatedTerminal', 'UpdatedAt', 'ValidFrom', 'ValidTo');

  C_SCHEME_PASSWORD   = 2;   // PBKDF2(parola); bkz. uAuthRepository
  C_MAX_USER_TERMINAL = 60;
  C_PARAM_PREFIX      = '@';

  C_FORMAT_DATE      = 'yyyy-mm-dd';
  C_FORMAT_DATE_TIME = 'yyyy-mm-dd"T"hh:nn:ss';
  C_ISO_DATE_LENGTH  = 10;

  C_FIELD_ITEM_ID = 'ItemID';
  C_FIELD_TOTAL_COUNT = 'TotalCount';
  C_FIELD_RESULT  = 'RequestResult';
  C_RESULT_OK     = 1;

class function TEntityRepository.TryFind(const AName: string; out AInfo: TEntityInfo): Boolean;
var
  LIndex: Integer;
begin
  Result := False;
  AInfo  := Default(TEntityInfo);
  for LIndex := Low(C_ENTITIES) to High(C_ENTITIES) do
  begin
    if not Result and SameText(C_ENTITIES[LIndex].Name, Trim(AName)) then
    begin
      AInfo  := C_ENTITIES[LIndex];
      Result := True;
    end;
  end;
  // [system] listesinde yoksa sırasıyla [common], [workspace], [operation] ve [excursion] şemalarının listesine
  // bakılır.
  if not Result then
    Result := TCommonEntities.TryFind(AName, AInfo);
  if not Result then
    Result := TWorkspaceEntities.TryFind(AName, AInfo);
  if not Result then
    Result := TOperationEntities.TryFind(AName, AInfo);
  if not Result then
    Result := TExcursionEntities.TryFind(AName, AInfo);
end;

constructor TEntityRepository.Create(AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

// Üye adı büyük/küçük harfe bakılmadan aranır.
function FindMember(AData: TJSONObject; const AName: string): TJSONValue;
var
  LIndex: Integer;
begin
  Result := nil;
  if AData = nil then
    Exit;
  for LIndex := 0 to AData.Count - 1 do
  begin
    if (Result = nil) and SameText(AData.Pairs[LIndex].JsonString.Value, AName) then
      Result := AData.Pairs[LIndex].JsonValue;
  end;
end;

// 'yyyy-mm-dd' (devamında saat olabilir) biçimindeki metni tarihe çevirir.
function ParseIsoDate(const AText: string; const AParamName: string): TDateTime;
var
  LDay: Integer;
  LMonth: Integer;
  LYear: Integer;
begin
  if (Length(AText) < C_ISO_DATE_LENGTH) or
    not TryStrToInt(Copy(AText, 1, 4), LYear) or
    not TryStrToInt(Copy(AText, 6, 2), LMonth) or
    not TryStrToInt(Copy(AText, 9, 2), LDay) or
    not TryEncodeDate(LYear, LMonth, LDay, Result) then
    raise EEntityData.CreateFmt('%s must be a date in yyyy-mm-dd format', [AParamName]);
end;

// JSON değerini parametreye yazar. Üye yoksa ya da null ise parametre NULL gider.
procedure SetParamFromJson(AParam: TFDParam; const AName: string; AValue: TJSONValue);
var
  LInt: Int64;
  LText: string;
begin
  if (AValue = nil) or (AValue is TJSONNull) then
    AParam.Clear
  else if AValue is TJSONBool then
    // Onay kutuları tinyint / bit kolonlara 0 ya da 1 olarak yazılır.
    AParam.Value := Ord(TJSONBool(AValue).AsBoolean)
  else if AValue is TJSONNumber then
  begin
    if TryStrToInt64(AValue.Value, LInt) then
    begin
      if (LInt >= Low(Integer)) and (LInt <= High(Integer)) then
        AParam.Value := Integer(LInt)
      else
        AParam.Value := LInt;
    end
    else
      AParam.Value := TJSONNumber(AValue).AsDouble;
  end
  else
  begin
    LText := AValue.Value;
    if AParam.DataType in [ftDate, ftDateTime, ftTimeStamp] then
    begin
      if Trim(LText) = '' then
        AParam.Clear
      else
        AParam.Value := ParseIsoDate(Trim(LText), AName);
    end
    else
      AParam.Value := LText;
  end;
end;

procedure TEntityRepository.BindParams(AProc: TFDStoredProc; const AInfo: TEntityInfo; AData: TJSONObject;
  const AValues: TEntityServerValues);
var
  LIndex: Integer;
  LName: string;
  LParam: TFDParam;
begin
  for LIndex := 0 to AProc.Params.Count - 1 do
  begin
    LParam := AProc.Params[LIndex];
    // Dönüş değeri (@RETURN_VALUE) ve çıkış parametreleri doldurulmaz.
    if LParam.ParamType in [ptUnknown, ptInput, ptInputOutput] then
    begin
      LName := LParam.Name;
      if LName.StartsWith(C_PARAM_PREFIX) then
        LName := LName.Substring(1);
      if SameText(LName, C_PARAM_USER_ID) then
        LParam.Value := AValues.UsersID
      else if SameText(LName, C_PARAM_USER_TERMINAL) then
        LParam.Value := Copy(AValues.Terminal, 1, C_MAX_USER_TERMINAL)
      else if SameText(LName, C_PARAM_REQUEST) then
        LParam.Value := AValues.Request
      else if SameText(LName, C_PARAM_PASSWORD_HASH) then
      begin
        if AValues.PasswordHash = '' then
          LParam.Clear
        else
          LParam.Value := AValues.PasswordHash;
      end
      else if SameText(LName, C_PARAM_HASH_SCHEME) then
        LParam.Value := C_SCHEME_PASSWORD
      else if AValues.UseKey and SameText(LName, AInfo.KeyParam) then
        LParam.Value := AValues.KeyValue
      else if MatchText(LName, C_SERVER_ONLY_PARAMS) then
        LParam.Clear
      else
        SetParamFromJson(LParam, LName, FindMember(AData, LName));
    end;
  end;
end;

// Geçerli satırı {"Kolon": değer, ...} nesnesine çevirir. Tarihler yyyy-mm-dd, tarih-saatler
// yyyy-mm-ddThh:nn:ss biçiminde metin olarak gider.
// ASkip verilmişse o kolon yazılmaz (sayfalı listelerdeki TotalCount).
function RowToJson(ADataSet: TDataSet; ASkip: TField = nil): TJSONObject;
var
  LField: TField;
  LIndex: Integer;
begin
  Result := TJSONObject.Create;
  try
    for LIndex := 0 to ADataSet.FieldCount - 1 do
    begin
      LField := ADataSet.Fields[LIndex];
      // TotalCount (ASkip) satıra ait değil; liste yanıtında "total" olarak ayrıca yazılır.
      if LField <> ASkip then
      begin
        if LField.IsNull then
          Result.AddPair(LField.FieldName, TJSONNull.Create)
        else
        begin
          case LField.DataType of
            ftSmallint, ftInteger, ftWord, ftByte, ftShortint, ftLongWord, ftLargeint, ftAutoInc:
              Result.AddPair(LField.FieldName, TJSONNumber.Create(LField.AsLargeInt));
            ftFloat, ftCurrency, ftBCD, ftFMTBcd, ftSingle, ftExtended:
              Result.AddPair(LField.FieldName, TJSONNumber.Create(LField.AsFloat));
            ftBoolean:
              Result.AddPair(LField.FieldName, TJSONBool.Create(LField.AsBoolean));
            ftDate:
              Result.AddPair(LField.FieldName, FormatDateTime(C_FORMAT_DATE, LField.AsDateTime));
            ftDateTime, ftTimeStamp:
              Result.AddPair(LField.FieldName, FormatDateTime(C_FORMAT_DATE_TIME, LField.AsDateTime));
          else
            Result.AddPair(LField.FieldName, LField.AsString);
          end;
        end;
      end;
    end;
  except
    Result.Free;
    raise;
  end;
end;

class function TEntityRepository.DataSetToListJson(ADataSet: TDataSet): string;
var
  LBuilder: TStringBuilder;
  LCount: Int64;
  LRow: TJSONObject;
  LTotal: Int64;
  LTotalField: TField;
begin
  LTotalField := ADataSet.FindField(C_FIELD_TOTAL_COUNT);
  LCount      := 0;
  LTotal      := 0;
  LBuilder    := TStringBuilder.Create;
  try
    LBuilder.Append('{"items":[');
    while not ADataSet.Eof do
    begin
      if (LCount = 0) and (LTotalField <> nil) and not LTotalField.IsNull then
        LTotal := LTotalField.AsLargeInt;
      if LCount > 0 then
        LBuilder.Append(',');
      LRow := RowToJson(ADataSet, LTotalField);
      try
        LBuilder.Append(LRow.ToJSON);
      finally
        LRow.Free;
      end;
      Inc(LCount);
      ADataSet.Next;
    end;
    // Sayfa boşsa (ör. son sayfadan sonrası) toplam bilinmez; sayfasız listede toplam satır sayısıdır.
    if LTotalField = nil then
      LTotal := LCount;
    LBuilder.Append('],"total":');
    LBuilder.Append(LTotal);
    LBuilder.Append('}');
    Result := LBuilder.ToString;
  finally
    LBuilder.Free;
  end;
end;

function TEntityRepository.ListJson(const AInfo: TEntityInfo; AData: TJSONObject;
  const AValues: TEntityServerValues): string;
var
  LProc: TFDStoredProc;
begin
  LProc := TApiStoredProc.New(FConnection, AInfo.Schema, AInfo.ListProc);
  try
    BindParams(LProc, AInfo, AData, AValues);
    LProc.Open;
    Result := DataSetToListJson(LProc);
  finally
    LProc.Free;
  end;
end;

function TEntityRepository.FillItem(const AInfo: TEntityInfo; AData: TJSONObject;
  const AValues: TEntityServerValues; AJson: TJSONObject): Boolean;
var
  LProc: TFDStoredProc;
begin
  LProc := TApiStoredProc.New(FConnection, AInfo.Schema, AInfo.ItemProc);
  try
    BindParams(LProc, AInfo, AData, AValues);
    LProc.Open;
    Result := not LProc.Eof;
    if Result then
      AJson.AddPair('item', RowToJson(LProc));
  finally
    LProc.Free;
  end;
end;

function TEntityRepository.Save(const AInfo: TEntityInfo; AData: TJSONObject;
  const AValues: TEntityServerValues): Integer;
var
  LProc: TFDStoredProc;
  LResult: Integer;
begin
  LProc := TApiStoredProc.New(FConnection, AInfo.Schema, AInfo.CrudProc);
  try
    BindParams(LProc, AInfo, AData, AValues);
    LProc.Open;
    if LProc.Eof then
      raise EEntitySaveFailed.CreateFmt('%s returned no result', [AInfo.CrudProc]);
    LResult := LProc.FieldByName(C_FIELD_RESULT).AsInteger;
    Result  := LProc.FieldByName(C_FIELD_ITEM_ID).AsInteger;
  finally
    LProc.Free;
  end;
  if LResult <> C_RESULT_OK then
    raise EEntitySaveFailed.CreateFmt('%s failed (result %d)', [AInfo.CrudProc, LResult]);
end;

end.
