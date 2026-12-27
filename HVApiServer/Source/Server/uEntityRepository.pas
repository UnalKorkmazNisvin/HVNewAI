unit uEntityRepository;

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  Data.DB,
  FireDAC.Stan.Param,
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
  public
    /// Yordam parametrelerini doldurur: sunucu değerleri (UserId, UserTerminal, Request, PasswordHash, HashScheme,
    /// UseKey ise anahtar) AValues'tan; kayıt izi / durum kolonları ve FileData NULL; diğerleri AData'daki aynı adlı
    /// alandan (ad büyük/küçük harfe bakılmadan). Dönüş ve çıkış parametrelerine dokunulmaz.
    class procedure BindParams(AParams: TFDParams; const AInfo: TEntityInfo; AData: TJSONObject;
      const AValues: TEntityServerValues); static;
    /// Geçerli satırı {"Kolon": değer, ...} nesnesine çevirir; ASkip verilmişse o kolon yazılmaz.
    class function RowToJson(ADataSet: TDataSet; ASkip: TField = nil): TJSONObject; static;
    /// Yalnızca listedeki tablolar çağrılabilir; ad büyük/küçük harfe bakılmadan aranır.
    class function TryFind(const AName: string; out AInfo: TEntityInfo): Boolean; static;
    /// Tüm şemalardaki tablolar ([system], [common], [workspace], [operation], [excursion] sırasıyla).
    class function AllEntities: TArray<TEntityInfo>; static;
    constructor Create(AConnection: TFDConnection);
    /// Tablonun sözleşmesi (GET v1/meta/entities/{name}): her işlemin yordamı, istemcinin gönderebileceği
    /// parametreler (ad, tip, uzunluk, rol) ve okuma yordamlarının sonuç kolonları. Sunucunun verdiği
    /// parametreler (UserId, UserTerminal, Request, PasswordHash, HashScheme) ve sunucu kolonları listelenmez.
    /// Roller: key (kayıt anahtarı; URL'den gelir), paging (Search, SortBy, Page, PageSize), filter (okuma
    /// süzgeci), field (yazılabilir alan).
    function MetadataJson(const AInfo: TEntityInfo; AUsersID: Integer): string;
    /// Liste yordamını çağırır ve yanıt metnini döndürür: {"items":[{"Kolon": değer, ...}, ...],"total":n}.
    /// Satırlar tek tek metne yazılır; tüm liste bellekte JSON ağacı olarak tutulmaz.
    function ListJson(const AInfo: TEntityInfo; AData: TJSONObject; const AValues: TEntityServerValues): string;
    /// Veri kümesinin geçerli konumundan sonuna kadar olan satırları liste yanıtına çevirir. Sonuçta TotalCount
    /// kolonu varsa (sayfalı liste yordamları) satırlara yazılmaz, değeri "total" olur; yoksa "total" satır
    /// sayısıdır.
    class function DataSetToListJson(ADataSet: TDataSet): string; static;
    /// Kolon UTC kayıt anı mı (Sql\076, Ö4: CreatedAt, UpdatedAt, ReadAt ...)? Bu kolonlar JSON'da "Z" ekiyle gider;
    /// istemci yerel saate çevirir. Diğer tarih-saatler (iş saatleri, takvim) yerel saattir, eksiz gider.
    class function IsUtcField(const AFieldName: string): Boolean; static;
    /// Kaydın alanlarını AJson'a ekler. Kayıt yoksa False döner.
    function FillItem(const AInfo: TEntityInfo; AData: TJSONObject; const AValues: TEntityServerValues;
      AJson: TJSONObject): Boolean;
    /// Kaydın değişiklik geçmişi ([system].[GetRecordHistory], temporal tablodan): {"items":[...],"total":n}.
    /// Yetki denetlemez; çağıran önce FillItem ile kaydın okunabildiğini doğrular. Tablosu temporal olmayan ya da
    /// anahtarı tek kolon olmayan tabloda liste boştur.
    function HistoryJson(const AInfo: TEntityInfo; ARecordID: Integer): string;
    /// Crud yordamını çağırır (AValues.Request) ve işlenen kaydın numarasını döndürür.
    function Save(const AInfo: TEntityInfo; AData: TJSONObject; const AValues: TEntityServerValues): Integer;
    /// Seçilen kayıtların Status değerini tek seferde değiştirir ([system].[SetRecordStatus], Sql\082).
    /// AIdsJson: JSON dizi. Yetki ve desteklenen tablolar yordamdadır. Dönen: {"updated":n,"skipped":m}.
    function SetStatusJson(const AInfo: TEntityInfo; const AIdsJson: string; AStatus: Integer;
      const AValues: TEntityServerValues): string;
  end;

implementation

uses
  System.Generics.Collections,
  System.StrUtils,
  uApiStoredProc,
  uCommonEntities,
  uOperationEntities,
  uExcursionEntities,
  uContractEntities,
  uBookingEntities,
  uWorkspaceEntities;

const
  C_SCHEMA_SYSTEM = 'system';

  C_ENTITIES: array[0..13] of TEntityInfo = (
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
     CrudProc: 'SaveMyProfile'; KeyParam: ''),
    // Ekran tanımları (Ö3; Sql\073): System > Screens düzenleme ekranları. Okuma yetki istemez, yazma yalnızca
    // tam yetkili profile açıktır (yordamlarda RequireGrant @UserId, 0, ...). İstemci tanımları v1/meta/screens ile okur.
    // Form -> ekran eşlemesi form kaydının Details.screen JSON'undadır (Sql\075; ScreenPages kaldırıldı).
    (Name: 'screendefs'; Schema: C_SCHEMA_SYSTEM; ListProc: 'GetScreenDefList'; ItemProc: 'GetScreenDefItem';
     CrudProc: 'CrudScreenDefs'; KeyParam: 'ScreenDefID'),
    (Name: 'screenlookups'; Schema: C_SCHEMA_SYSTEM; ListProc: 'GetScreenLookupList'; ItemProc: 'GetScreenLookupItem';
     CrudProc: 'CrudScreenLookups'; KeyParam: 'ScreenLookupID'));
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

  // İkili dosya parametresi (ör. CrudHotelFiles.@FileData): yalnızca kendi akış ucu verir (HotelFileService);
  // genel entity ucunda JSON'dan doldurulmaz, NULL gider.
  C_PARAM_FILE_DATA   = 'FileData';
  C_SCHEME_PASSWORD   = 2;   // PBKDF2(parola); bkz. uAuthRepository
  C_MAX_USER_TERMINAL = 60;
  C_PARAM_PREFIX      = '@';

  C_FORMAT_DATE      = 'yyyy-mm-dd';
  C_FORMAT_DATE_TIME = 'yyyy-mm-dd"T"hh:nn:ss';
  C_UTC_SUFFIX       = 'Z';
  // UTC tutulan kayıt anı kolonları (Sql\076'daki listeyle aynı).
  // ChangedAt: kayıt geçmişindeki sürümün başladığı an (temporal ValidFrom, Sql\078).
  // OptionUntil, LockedAt: opsiyonun bitişi ve elle kilidin anı ([booking], Sql\129).
  C_UTC_FIELDS: array[0..11] of string = ('CreatedAt', 'UpdatedAt', 'DeletedAt', 'ReadAt', 'DispatchedAt',
    'LastMessageAt', 'EditedAt', 'CompletedAt', 'GeneratedAt', 'ChangedAt', 'OptionUntil', 'LockedAt');
  C_ISO_DATE_LENGTH  = 10;

  C_FIELD_ITEM_ID = 'ItemID';
  C_FIELD_TOTAL_COUNT = 'TotalCount';

  // Metadata
  C_META_SCHEMA        = 'system';
  C_META_PROC          = 'GetProcedureMetadata';
  C_META_PARAM_USER    = 'UserId';
  C_META_PARAM_SCHEMA  = 'Schema';
  C_META_PARAM_PROC    = 'Procedure';
  // Kayıt geçmişi (Sql\078)
  C_HISTORY_SCHEMA       = 'system';
  C_HISTORY_PROC         = 'GetRecordHistory';
  C_HISTORY_PARAM_ENTITY = 'Entity';
  C_HISTORY_PARAM_SCHEMA = 'Schema';
  C_HISTORY_PARAM_KEY    = 'KeyColumn';
  C_HISTORY_PARAM_ID     = 'RecordID';
  // Toplu durum (Sql\082). Yordam tabloyu Crud yordamının adıyla tanır: 'CrudCommons' -> 'Commons'.
  C_STATUS_SCHEMA         = 'system';
  C_STATUS_PROC           = 'SetRecordStatus';
  C_STATUS_PARAM_ENTITY   = 'Entity';
  C_STATUS_PARAM_IDS      = 'IdsJson';
  C_STATUS_PARAM_STATUS   = 'Status';
  C_STATUS_PARAM_USER     = 'UserId';
  C_STATUS_PARAM_TERMINAL = 'UserTerminal';
  C_CRUD_PREFIX           = 'Crud';
  C_FIELD_UPDATED_COUNT   = 'UpdatedCount';
  C_FIELD_SKIPPED_COUNT   = 'SkippedCount';
  C_PAGING_PARAMS: array[0..3] of string = ('Search', 'SortBy', 'Page', 'PageSize');
  C_ROLE_KEY    = 'key';
  C_ROLE_PAGING = 'paging';
  C_ROLE_FILTER = 'filter';
  C_ROLE_FIELD  = 'field';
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
  // [system] listesinde yoksa sırasıyla [common], [workspace], [operation], [excursion], [contract] ve [booking]
  // şemalarının listesine bakılır.
  if not Result then
    Result := TCommonEntities.TryFind(AName, AInfo);
  if not Result then
    Result := TWorkspaceEntities.TryFind(AName, AInfo);
  if not Result then
    Result := TOperationEntities.TryFind(AName, AInfo);
  if not Result then
    Result := TExcursionEntities.TryFind(AName, AInfo);
  if not Result then
    Result := TContractEntities.TryFind(AName, AInfo);
  if not Result then
    Result := TBookingEntities.TryFind(AName, AInfo);
end;

class function TEntityRepository.AllEntities: TArray<TEntityInfo>;
var
  LIndex: Integer;
begin
  SetLength(Result, Length(C_ENTITIES));
  for LIndex := Low(C_ENTITIES) to High(C_ENTITIES) do
    Result[LIndex - Low(C_ENTITIES)] := C_ENTITIES[LIndex];
  Result := Result + TCommonEntities.All + TWorkspaceEntities.All + TOperationEntities.All +
    TExcursionEntities.All + TContractEntities.All + TBookingEntities.All;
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

class procedure TEntityRepository.BindParams(AParams: TFDParams; const AInfo: TEntityInfo; AData: TJSONObject;
  const AValues: TEntityServerValues);
var
  LIndex: Integer;
  LName: string;
  LParam: TFDParam;
begin
  for LIndex := 0 to AParams.Count - 1 do
  begin
    LParam := AParams[LIndex];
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
      else if MatchText(LName, C_SERVER_ONLY_PARAMS) or SameText(LName, C_PARAM_FILE_DATA) then
        LParam.Clear
      else
        SetParamFromJson(LParam, LName, FindMember(AData, LName));
    end;
  end;
end;

// Geçerli satırı {"Kolon": değer, ...} nesnesine çevirir. Tarihler yyyy-mm-dd, tarih-saatler
// yyyy-mm-ddThh:nn:ss biçiminde metin olarak gider; UTC kayıt anları (CreatedAt ...) sonuna Z eklenir.
// ASkip verilmişse o kolon yazılmaz (sayfalı listelerdeki TotalCount).
class function TEntityRepository.RowToJson(ADataSet: TDataSet; ASkip: TField): TJSONObject;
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
              if TEntityRepository.IsUtcField(LField.FieldName) then
                Result.AddPair(LField.FieldName, FormatDateTime(C_FORMAT_DATE_TIME, LField.AsDateTime) + C_UTC_SUFFIX)
              else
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

class function TEntityRepository.IsUtcField(const AFieldName: string): Boolean;
begin
  Result := MatchText(AFieldName, C_UTC_FIELDS);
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
    BindParams(LProc.Params, AInfo, AData, AValues);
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
    BindParams(LProc.Params, AInfo, AData, AValues);
    LProc.Open;
    Result := not LProc.Eof;
    if Result then
      AJson.AddPair('item', RowToJson(LProc));
  finally
    LProc.Free;
  end;
end;

function TEntityRepository.HistoryJson(const AInfo: TEntityInfo; ARecordID: Integer): string;
var
  LProc: TFDStoredProc;
begin
  LProc := TApiStoredProc.New(FConnection, C_HISTORY_SCHEMA, C_HISTORY_PROC);
  try
    TApiStoredProc.Param(LProc, C_HISTORY_PARAM_ENTITY).Value := AInfo.Name;
    TApiStoredProc.Param(LProc, C_HISTORY_PARAM_SCHEMA).Value := AInfo.Schema;
    TApiStoredProc.Param(LProc, C_HISTORY_PARAM_KEY).Value    := AInfo.KeyParam;
    TApiStoredProc.Param(LProc, C_HISTORY_PARAM_ID).Value     := ARecordID;
    LProc.Open;
    Result := DataSetToListJson(LProc);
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
    BindParams(LProc.Params, AInfo, AData, AValues);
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

function TEntityRepository.SetStatusJson(const AInfo: TEntityInfo; const AIdsJson: string; AStatus: Integer;
  const AValues: TEntityServerValues): string;
var
  LJson: TJSONObject;
  LProc: TFDStoredProc;
begin
  if not AInfo.CrudProc.StartsWith(C_CRUD_PREFIX) then
    raise EEntityData.Create('Bulk status change is not supported for this list');
  LJson := TJSONObject.Create;
  try
    LProc := TApiStoredProc.New(FConnection, C_STATUS_SCHEMA, C_STATUS_PROC);
    try
      TApiStoredProc.Param(LProc, C_STATUS_PARAM_ENTITY).Value   := AInfo.CrudProc.Substring(Length(C_CRUD_PREFIX));
      TApiStoredProc.Param(LProc, C_STATUS_PARAM_IDS).Value      := AIdsJson;
      TApiStoredProc.Param(LProc, C_STATUS_PARAM_STATUS).Value   := AStatus;
      TApiStoredProc.Param(LProc, C_STATUS_PARAM_USER).Value     := AValues.UsersID;
      TApiStoredProc.Param(LProc, C_STATUS_PARAM_TERMINAL).Value := Copy(AValues.Terminal, 1, C_MAX_USER_TERMINAL);
      LProc.Open;
      if LProc.Eof then
        raise EEntitySaveFailed.CreateFmt('%s returned no result', [C_STATUS_PROC]);
      if LProc.FieldByName(C_FIELD_RESULT).AsInteger <> C_RESULT_OK then
        raise EEntitySaveFailed.CreateFmt('%s failed (result %d)', [C_STATUS_PROC,
          LProc.FieldByName(C_FIELD_RESULT).AsInteger]);
      LJson.AddPair('updated', TJSONNumber.Create(LProc.FieldByName(C_FIELD_UPDATED_COUNT).AsInteger));
      LJson.AddPair('skipped', TJSONNumber.Create(LProc.FieldByName(C_FIELD_SKIPPED_COUNT).AsInteger));
    finally
      LProc.Free;
    end;
    Result := LJson.ToJSON;
  finally
    LJson.Free;
  end;
end;

// Sunucunun verdiği parametre mi (istemciye listelenmez)?
function IsServerParam(const AName: string): Boolean;
begin
  Result := SameText(AName, C_PARAM_USER_ID) or SameText(AName, C_PARAM_USER_TERMINAL) or
    SameText(AName, C_PARAM_REQUEST) or SameText(AName, C_PARAM_PASSWORD_HASH) or
    SameText(AName, C_PARAM_HASH_SCHEME) or MatchText(AName, C_SERVER_ONLY_PARAMS) or
    SameText(AName, C_PARAM_FILE_DATA);
end;

function TEntityRepository.MetadataJson(const AInfo: TEntityInfo; AUsersID: Integer): string;
var
  LResult: TJSONObject;

  // Bir yordamın parametrelerini ve (AWithColumns ise) sonuç kolonlarını AResult'a AName adıyla ekler.
  procedure AddProcedure(const AName: string; const AProc: string; const ADataRole: string; AWithColumns: Boolean);
  var
    LColumn: TJSONObject;
    LColumns: TJSONArray;
    LMeta: TFDStoredProc;
    LName: string;
    LOperation: TJSONObject;
    LParam: TJSONObject;
    LParams: TJSONArray;
    LRole: string;
  begin
    if AProc = '' then
      Exit;
    LOperation := TJSONObject.Create;
    LResult.AddPair(AName, LOperation);
    LOperation.AddPair('procedure', AProc);
    LParams := TJSONArray.Create;
    LOperation.AddPair('parameters', LParams);
    LMeta := TApiStoredProc.New(FConnection, C_META_SCHEMA, C_META_PROC);
    try
      TApiStoredProc.Param(LMeta, C_META_PARAM_USER).Value   := AUsersID;
      TApiStoredProc.Param(LMeta, C_META_PARAM_SCHEMA).Value := AInfo.Schema;
      TApiStoredProc.Param(LMeta, C_META_PARAM_PROC).Value   := AProc;
      // İkinci sonuç kümesi (kolonlar) NextRecordSet ile okunur; AutoClose açıkken komut ilk kümeden sonra kapanır.
      LMeta.FetchOptions.AutoClose := False;
      LMeta.Open;
      while not LMeta.Eof do
      begin
        LName := LMeta.FieldByName('Name').AsString;
        if not IsServerParam(LName) and not LMeta.FieldByName('IsOutput').AsBoolean then
        begin
          if (AInfo.KeyParam <> '') and SameText(LName, AInfo.KeyParam) then
            LRole := C_ROLE_KEY
          else if MatchText(LName, C_PAGING_PARAMS) then
            LRole := C_ROLE_PAGING
          else
            LRole := ADataRole;
          LParam := TJSONObject.Create;
          LParams.AddElement(LParam);
          LParam.AddPair('name', LName);
          LParam.AddPair('type', LMeta.FieldByName('Type').AsString);
          LParam.AddPair('maxLength', TJSONNumber.Create(LMeta.FieldByName('MaxLength').AsInteger));
          if LMeta.FieldByName('Scale').AsInteger > 0 then
          begin
            LParam.AddPair('precision', TJSONNumber.Create(LMeta.FieldByName('Precision').AsInteger));
            LParam.AddPair('scale', TJSONNumber.Create(LMeta.FieldByName('Scale').AsInteger));
          end;
          LParam.AddPair('role', LRole);
        end;
        LMeta.Next;
      end;
      // FireDAC: NextRecordSet bir procedure; sonraki sonuç kümesi yoksa veri kümesi kapanır.
      if AWithColumns then
        LMeta.NextRecordSet;
      if AWithColumns and LMeta.Active then
      begin
        LColumns := TJSONArray.Create;
        LOperation.AddPair('columns', LColumns);
        while not LMeta.Eof do
        begin
          // Sayfalama sayısı satıra ait değil; liste yanıtında "total" olarak gelir.
          if not SameText(LMeta.FieldByName('Name').AsString, C_FIELD_TOTAL_COUNT) then
          begin
            LColumn := TJSONObject.Create;
            LColumns.AddElement(LColumn);
            LColumn.AddPair('name', LMeta.FieldByName('Name').AsString);
            LColumn.AddPair('type', LMeta.FieldByName('Type').AsString);
            LColumn.AddPair('nullable', TJSONBool.Create(LMeta.FieldByName('Nullable').AsBoolean));
          end;
          LMeta.Next;
        end;
      end;
    finally
      LMeta.Free;
    end;
  end;

begin
  LResult := TJSONObject.Create;
  try
    LResult.AddPair('entity', AInfo.Name);
    LResult.AddPair('schema', AInfo.Schema);
    LResult.AddPair('key', AInfo.KeyParam);
    AddProcedure('list', AInfo.ListProc, C_ROLE_FILTER, True);
    AddProcedure('item', AInfo.ItemProc, C_ROLE_FILTER, True);
    AddProcedure('save', AInfo.CrudProc, C_ROLE_FIELD, False);
    Result := LResult.ToJSON;
  finally
    LResult.Free;
  end;
end;

end.
