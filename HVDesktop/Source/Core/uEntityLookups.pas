unit uEntityLookups;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  uApiClient,
  uEntityDefs;

type
  /// Bir giriş formundaki numara alanının hangi tanımdan seçileceği (arama ve seçme bağlantısı).
  /// Örnek: geographics / UpperID / 1113 (Cities) -> geographics 1112 (Countries).
  TEntityLookup = record
    /// Alanın bulunduğu tablo (entities uçlarındaki ad) ve alan adı (formdaki denetim: lkp<Field>).
    Entity: string;
    Field: string;
    /// Kaydın türü; 0 = tablonun her türünde geçerli.
    RecordType: Integer;
    /// Seçimin yapılacağı tablo ve tür (0 = tablonun tüm kayıtları).
    TargetEntity: string;
    TargetType: Integer;
    /// Boş değilse yalnızca satırdaki bu alanın değeri FilterValue olan kayıtlar listelenir.
    FilterField: string;
    FilterValue: Integer;
    /// Boş değilse seçim bir tablodan değil seçim listelerinden (TLabelSets) yapılır: virgülle ayrılmış set
    /// adları (ör. 'UserRights,UserLevels'); alanın değeri seçilen öğenin CaptionID'sidir. TargetEntity boştur.
    LabelSets: string;
  end;

  /// Seçme listesindeki bir kayıt.
  TEntityLookupRow = record
    ID: Integer;
    IconID: Integer;
    /// Kaydın kodu (listede adı Code ile biten ilk sütun; yoksa boş).
    Code: string;
    /// Kullanıcının dilindeki ad (yoksa İngilizce); giriş formunda numaranın yanında gösterilir.
    Name: string;
    /// Seçme formunun sütunları (TEntityLookups.Columns sırasıyla).
    Cells: TArray<string>;
    /// True: kayıt pasiftir (Status <> 1). Pasif kayıtlar seçim için açılan listelerde gösterilmez; önbellekte
    /// durmalarının nedeni, bir kayıtta daha önce seçilmiş pasif kaydın adının yine de yazılabilmesidir.
    Passive: Boolean;
  end;

  /// Arama ve seçme bağlantıları ile okunan listelerin önbelleği. Bağlantılar sunucudadır ([system].[ScreenLookups],
  /// Ö3; TScreenDefs.Load ile okunur); yeni bağlantı yeni numaralı bir SQL script'iyle eklenir; giriş formunda alanın denetimi lkp<Alan> adlı bir TButtonedEdit olmalıdır.
  /// Listeler ilk kullanımda sunucudan okunur ve oturum boyunca bellekte kalır; ilgili tabloya kayıt
  /// yazılınca (Invalidate) ya da dil / kullanıcı değişince (Clear) yeniden okunur.
  /// Önbellek kilitlidir: Load ve Ensure arka plan thread'inden çağrılabilir.
  TEntityLookups = class
  strict private
    class var FCache: TDictionary<string, TArray<TEntityLookupRow>>;
    class var FLock: TObject;
    /// Seçme formunun sütunları. ATitles False ise başlıklar çevrilmez: arka plan thread'inde (ParseRows)
    /// yalnızca alan adları gerekir ve TLocalizer'ın sözlüğüne oradan dokunulmaz.
    class function BuildColumns(const ALookup: TEntityLookup; ATitles: Boolean): TArray<TEntityColumn>; static;
    class function CacheKey(const ALookup: TEntityLookup): string; static;
    class function LocalRows(const ALookup: TEntityLookup): TArray<TEntityLookupRow>; static;
    class function FilterJson(const ADef: TEntityDef): string; static;
    class function ParseRows(const ADef: TEntityDef; const ALookup: TEntityLookup;
      const AJson: string): TArray<TEntityLookupRow>; static;
  public
    class constructor Create;
    class destructor Destroy;
    /// AEntity tablosunun AField alanı, ARecordType türündeki kayıtta bir tanıma bağlıysa True döner.
    class function TryFind(const AEntity: string; const AField: string; ARecordType: Integer;
      out ALookup: TEntityLookup): Boolean; static;
    /// AEntity tablosunun ARecordType türündeki kayıtları için geçerli bütün bağlantılar.
    class function ForEntity(const AEntity: string; ARecordType: Integer): TArray<TEntityLookup>; static;
    /// Bütün bağlantılar ([system].[ScreenLookups]).
    class function All: TArray<TEntityLookup>; static;
    /// True: liste sunucudan okunmaz, bellekteki seçim listelerinden (TLabelSets) kurulur. Böyle bağlantılarda
    /// TryRows ve TryRow yalnızca ana thread'den çağrılır; Ensure bir şey yapmaz, Load çağrılmaz.
    class function IsLocal(const ALookup: TEntityLookup): Boolean; static;
    /// Seçme formunun sütunları: numara, kod ve adlar (tablonun liste sütunlarından).
    class function Columns(const ALookup: TEntityLookup): TArray<TEntityColumn>; static;
    /// Listeyi sunucudan okur ve önbelleğe yazar.
    class function Load(AClient: THVApiClient; const ALookup: TEntityLookup): TArray<TEntityLookupRow>; static;
    /// Liste önbellekte yoksa okur.
    class procedure Ensure(AClient: THVApiClient; const ALookup: TEntityLookup); static;
    class function TryRows(const ALookup: TEntityLookup; out ARows: TArray<TEntityLookupRow>): Boolean; static;
    /// Kaydın satırı (ad, ikon); liste önbellekte değilse ya da kayıt listede yoksa False.
    class function TryRow(const ALookup: TEntityLookup; AID: Integer; out ARow: TEntityLookupRow): Boolean; static;
    /// AEntity tablosundan okunan listeleri önbellekten atar (tabloya kayıt yazıldı).
    class procedure Invalidate(const AEntity: string); static;
    class procedure Clear; static;
  end;

implementation

uses
  System.JSON,
  uJsonHelper,
  uLabelSets,
  uLocalizer,
  uScreenDefs;

const
  C_FIELD_ITEMS     = 'items';
  C_FIELD_LANGUAGE  = 'Language';
  C_FIELD_NAME_EN   = 'NameEN';
  C_FIELD_NAME_USER = 'NameUser';
  C_FIELD_ICON_ID   = 'IconID';
  C_FIELD_STATUS    = 'Status';
  C_STATUS_ACTIVE   = 1;
  C_FIELD_CODE_SUFFIX = 'Code';   // GeographicCode, CommonCode, FinancialCode, Code
  C_LANGUAGE_EN     = 'EN';
  C_KEY_SEPARATOR   = '|';
  C_SET_SEPARATOR   = ',';
  // Seçim listesi bağlantısında seçme formunun sütunları
  C_LOCAL_COL_ID    = 0;
  C_LOCAL_COL_NAME  = 1;
  C_LOCAL_COL_USER  = 2;
  C_LOCAL_FIELD_ID  = 'CaptionID';
  C_LOCAL_WIDTH_ID  = 90;
  C_LOCAL_WIDTH_NAME = 300;
  // Çok dilli adı olmayan tabloda (ör. users) gösterilecek sütun sayısı ve adın sütun sırası.
  C_PLAIN_COLUMN_COUNT = 3;
  C_PLAIN_NAME_COLUMN  = 1;

class constructor TEntityLookups.Create;
begin
  FLock  := TObject.Create;
  FCache := TDictionary<string, TArray<TEntityLookupRow>>.Create;
end;

class destructor TEntityLookups.Destroy;
begin
  FCache.Free;
  FLock.Free;
end;

class function TEntityLookups.IsLocal(const ALookup: TEntityLookup): Boolean;
begin
  Result := ALookup.LabelSets <> '';
end;

function LocalColumn(const AFieldName: string; const ATitle: string; AWidth: Integer): TEntityColumn;
begin
  Result           := Default(TEntityColumn);
  Result.FieldName := AFieldName;
  Result.Title     := ATitle;
  Result.Width     := AWidth;
end;

// Seçim listesi bağlantısının satırları: adı geçen setlerin öğeleri, set sırasıyla. Önbelleğe alınmaz
// (TLabelSets zaten bellektedir ve caption değişince yenilenir). Yalnızca ana thread'den çağrılır.
class function TEntityLookups.LocalRows(const ALookup: TEntityLookup): TArray<TEntityLookupRow>;
var
  LColumns: TArray<TEntityColumn>;
  LItem: TLabelItem;
  LRow: TEntityLookupRow;
  LSetName: string;
begin
  Result   := nil;
  LColumns := Columns(ALookup);
  for LSetName in ALookup.LabelSets.Split([C_SET_SEPARATOR]) do
  begin
    for LItem in TLabelSets.Items(Trim(LSetName)) do
    begin
      LRow        := Default(TEntityLookupRow);
      LRow.ID     := LItem.CaptionID;
      LRow.IconID := LItem.IconID;
      LRow.Passive := False;   // seçim listeleri sunucudan yalnızca kullanımdaki öğelerle gelir
      LRow.Code   := LItem.Code;
      LRow.Name   := LItem.Name;
      SetLength(LRow.Cells, Length(LColumns));
      LRow.Cells[C_LOCAL_COL_ID]   := IntToStr(LItem.CaptionID);
      LRow.Cells[C_LOCAL_COL_NAME] := LItem.NameEN;
      if Length(LColumns) > C_LOCAL_COL_USER then
        LRow.Cells[C_LOCAL_COL_USER] := LItem.NameUser;
      Result := Result + [LRow];
    end;
  end;
end;

// Kaydın türüne özgü bağlantı (RecordType = ARecordType), yoksa tablonun her türünde geçerli olan (RecordType = 0).
class function TEntityLookups.TryFind(const AEntity: string; const AField: string; ARecordType: Integer;
  out ALookup: TEntityLookup): Boolean;
var
  LItem: TEntityLookup;
begin
  ALookup := Default(TEntityLookup);
  Result  := False;
  for LItem in TScreenDefs.Lookups do
  begin
    if SameText(LItem.Entity, AEntity) and SameText(LItem.Field, AField) then
    begin
      if LItem.RecordType = ARecordType then
      begin
        ALookup := LItem;
        Exit(True);
      end;
      if (LItem.RecordType = 0) and not Result then
      begin
        ALookup := LItem;
        Result  := True;
      end;
    end;
  end;
end;

class function TEntityLookups.All: TArray<TEntityLookup>;
begin
  Result := Copy(TScreenDefs.Lookups);
end;

class function TEntityLookups.ForEntity(const AEntity: string; ARecordType: Integer): TArray<TEntityLookup>;
var
  LItem: TEntityLookup;
begin
  Result := nil;
  for LItem in TScreenDefs.Lookups do
  begin
    if SameText(LItem.Entity, AEntity) and ((LItem.RecordType = 0) or (LItem.RecordType = ARecordType)) then
      Result := Result + [LItem];
  end;
end;

class function TEntityLookups.CacheKey(const ALookup: TEntityLookup): string;
begin
  Result := LowerCase(ALookup.TargetEntity) + C_KEY_SEPARATOR + IntToStr(ALookup.TargetType) + C_KEY_SEPARATOR +
    ALookup.FilterField + C_KEY_SEPARATOR + IntToStr(ALookup.FilterValue);
end;

class function TEntityLookups.Columns(const ALookup: TEntityLookup): TArray<TEntityColumn>;
begin
  Result := BuildColumns(ALookup, True);
end;

class function TEntityLookups.BuildColumns(const ALookup: TEntityLookup; ATitles: Boolean): TArray<TEntityColumn>;
var
  LColumn: TEntityColumn;
  LDef: TEntityDef;
  LDone: Boolean;
  LIndex: Integer;
begin
  Result := nil;
  if IsLocal(ALookup) then
  begin
    // Seçim listesi: numara, İngilizce ad ve (kullanıcı İngilizce kullanmıyorsa) kullanıcının dilindeki ad.
    Result := [LocalColumn(C_LOCAL_FIELD_ID, 'ID', C_LOCAL_WIDTH_ID),
      LocalColumn(C_COLUMN_NAME, '', C_LOCAL_WIDTH_NAME)];
    if (TLocalizer.Language <> '') and not SameText(TLocalizer.Language, C_LANGUAGE_EN) then
      Result := Result + [LocalColumn(C_COLUMN_NAME_USER, '', C_LOCAL_WIDTH_NAME)];
    if ATitles then
    begin
      Result[C_LOCAL_COL_NAME].Title := TEntityDefs.NameTitle(C_LANGUAGE_EN);
      if Length(Result) > C_LOCAL_COL_USER then
        Result[C_LOCAL_COL_USER].Title := TEntityDefs.NameTitle(UpperCase(TLocalizer.Language));
    end;
    Exit;
  end;
  if not TEntityDefs.TryTableDef(ALookup.TargetEntity, LDef) then
    Exit;
  LDone := False;
  for LIndex := 0 to High(LDef.Columns) do
  begin
    LColumn := LDef.Columns[LIndex];
    // Çok dilli tabloda ikinci ad sütununa kadar, diğerlerinde ilk sütunlar; tür sütunu gösterilmez.
    if not LDone and ((LDef.TypeFilter = '') or not SameText(LColumn.FieldName, LDef.TypeFilter)) then
    begin
      // Başlık caption kaydından gelir (kullanıcının dilinde).
      if ATitles then
        LColumn.Title := TEntityDefs.ColumnTitle(LColumn);
      Result := Result + [LColumn];
      LDone  := (LColumn.FieldName = C_COLUMN_NAME_USER) or
        (not LDef.HasLanguage and (Length(Result) >= C_PLAIN_COLUMN_COUNT));
    end;
  end;
end;

class function TEntityLookups.FilterJson(const ADef: TEntityDef): string;
var
  LJson: TJSONObject;
begin
  LJson := TJSONObject.Create;
  try
    // İkinci ad sütununun dili: kullanıcının dili; kullanıcı İngilizce kullanıyorsa Türkçe.
    if ADef.HasLanguage then
      LJson.AddPair(C_FIELD_LANGUAGE, TLocalizer.ListLanguage);
    if (ADef.TypeFilter <> '') and (ADef.TypeValue > 0) then
      LJson.AddPair(ADef.TypeFilter, TJSONNumber.Create(ADef.TypeValue));
    Result := LJson.ToJSON;
  finally
    LJson.Free;
  end;
end;

// Sunucu yanıtını ({"items":[{...}, ...]}) seçme listesinin satırlarına çevirir.
class function TEntityLookups.ParseRows(const ADef: TEntityDef; const ALookup: TEntityLookup;
  const AJson: string): TArray<TEntityLookupRow>;
var
  LCol: Integer;
  LColumns: TArray<TEntityColumn>;
  LCount: Integer;
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LJson: TJSONValue;
  LRow: TEntityLookupRow;
  LUserIsEnglish: Boolean;
begin
  Result         := nil;
  LColumns       := BuildColumns(ALookup, False);
  LUserIsEnglish := SameText(TLocalizer.Language, C_LANGUAGE_EN) or (TLocalizer.Language = '');
  LJson          := TJSONObject.ParseJSONValue(AJson);
  try
    if not (LJson is TJSONObject) then
      Exit;
    LItems := TJsonHelper.Find(TJSONObject(LJson), C_FIELD_ITEMS);
    if not (LItems is TJSONArray) then
      Exit;
    SetLength(Result, TJSONArray(LItems).Count);
    LCount := 0;
    for LIndex := 0 to TJSONArray(LItems).Count - 1 do
    begin
      if TJSONArray(LItems).Items[LIndex] is TJSONObject then
      begin
        LItem := TJSONObject(TJSONArray(LItems).Items[LIndex]);
        if (ALookup.FilterField = '') or (TJsonHelper.Int(LItem, ALookup.FilterField) = ALookup.FilterValue) then
        begin
          LRow        := Default(TEntityLookupRow);
          LRow.ID     := TJsonHelper.Int(LItem, ADef.KeyField);
          LRow.IconID := TJsonHelper.Int(LItem, C_FIELD_ICON_ID);
          // Status kolonu olmayan tabloda (ör. EntityForms) kayıt pasif sayılmaz.
          LRow.Passive := (TJsonHelper.Find(LItem, C_FIELD_STATUS) <> nil) and
            (TJsonHelper.Int(LItem, C_FIELD_STATUS) <> C_STATUS_ACTIVE);
          SetLength(LRow.Cells, Length(LColumns));
          for LCol := 0 to High(LColumns) do
          begin
            if LColumns[LCol].FieldName = C_COLUMN_NAME then
              LRow.Cells[LCol] := TJsonHelper.Str(LItem, C_FIELD_NAME_EN)
            else
              LRow.Cells[LCol] := TJsonHelper.Str(LItem, LColumns[LCol].FieldName);
            if (LRow.Code = '') and LColumns[LCol].FieldName.EndsWith(C_FIELD_CODE_SUFFIX) then
              LRow.Code := LRow.Cells[LCol];
          end;
          if not ADef.HasLanguage then
          begin
            if Length(LRow.Cells) > C_PLAIN_NAME_COLUMN then
              LRow.Name := LRow.Cells[C_PLAIN_NAME_COLUMN];
          end
          else
          begin
            if not LUserIsEnglish then
              LRow.Name := TJsonHelper.Str(LItem, C_FIELD_NAME_USER);
            if LRow.Name = '' then
              LRow.Name := TJsonHelper.Str(LItem, C_FIELD_NAME_EN);
          end;
          Result[LCount] := LRow;
          Inc(LCount);
        end;
      end;
    end;
    SetLength(Result, LCount);
  finally
    LJson.Free;
  end;
end;

class function TEntityLookups.Load(AClient: THVApiClient; const ALookup: TEntityLookup): TArray<TEntityLookupRow>;
var
  LDef: TEntityDef;
begin
  if IsLocal(ALookup) then
    raise EArgumentException.Create('Label set lookups are not loaded from the server');
  if not TEntityDefs.TryTableDef(ALookup.TargetEntity, LDef) then
    raise EArgumentException.CreateFmt('Unknown lookup table: %s', [ALookup.TargetEntity]);
  LDef.TypeValue := ALookup.TargetType;
  Result := ParseRows(LDef, ALookup, AClient.EntityList(LDef.Name, FilterJson(LDef)));
  TMonitor.Enter(FLock);
  try
    FCache.AddOrSetValue(CacheKey(ALookup), Result);
  finally
    TMonitor.Exit(FLock);
  end;
end;

class function TEntityLookups.TryRows(const ALookup: TEntityLookup; out ARows: TArray<TEntityLookupRow>): Boolean;
begin
  if IsLocal(ALookup) then
  begin
    ARows  := LocalRows(ALookup);
    Result := True;
    Exit;
  end;
  TMonitor.Enter(FLock);
  try
    Result := FCache.TryGetValue(CacheKey(ALookup), ARows);
  finally
    TMonitor.Exit(FLock);
  end;
end;

class procedure TEntityLookups.Ensure(AClient: THVApiClient; const ALookup: TEntityLookup);
var
  LRows: TArray<TEntityLookupRow>;
begin
  // Seçim listeleri bellektedir ve yalnızca ana thread'den okunur; burada (arka planda) dokunulmaz.
  if IsLocal(ALookup) then
    Exit;
  if not TryRows(ALookup, LRows) then
    Load(AClient, ALookup);
end;

class function TEntityLookups.TryRow(const ALookup: TEntityLookup; AID: Integer;
  out ARow: TEntityLookupRow): Boolean;
var
  LIndex: Integer;
  LRows: TArray<TEntityLookupRow>;
begin
  ARow   := Default(TEntityLookupRow);
  Result := False;
  if not TryRows(ALookup, LRows) then
    Exit;
  for LIndex := 0 to High(LRows) do
  begin
    if not Result and (LRows[LIndex].ID = AID) then
    begin
      ARow   := LRows[LIndex];
      Result := True;
    end;
  end;
end;

class procedure TEntityLookups.Invalidate(const AEntity: string);
var
  LKey: string;
  LPrefix: string;
begin
  LPrefix := LowerCase(AEntity) + C_KEY_SEPARATOR;
  TMonitor.Enter(FLock);
  try
    for LKey in FCache.Keys.ToArray do
    begin
      if LKey.StartsWith(LPrefix) then
        FCache.Remove(LKey);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

class procedure TEntityLookups.Clear;
begin
  TMonitor.Enter(FLock);
  try
    FCache.Clear;
  finally
    TMonitor.Exit(FLock);
  end;
end;

end.
