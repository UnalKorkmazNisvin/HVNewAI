unit uMobileRecordForm;

// Genel liste ve kayıt formu kuralları (web lib/recordForm.ts, lib/screenColumns.ts, lib/referenceData.ts).
// Alanlar tablonun Crud yordamının parametrelerinden (GET v1/meta/entities/{Name}, save) üretilir.
// Crud yordamları gönderilmeyen (NULL) alanı tablonun varsayılanıyla yazar; bu yüzden değişiklikte kaydın okunan
// bütün alanları geri gönderilir, formda gösterilmeyenler de korunur. Ağ ya da FMX kullanmaz; HVTests dener.
//
// Form değerleri metin olarak tutulur: tarih "yyyy-mm-dd", tarih-saat "yyyy-mm-dd hh:nn", evet/hayır "1" / "0".

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  uMobileCatalog;

type
  TEntityParam = record
    Name: string;
    ParamType: string;
    MaxLength: Integer;
    /// key | paging | filter | field
    Role: string;
  end;

  /// GET v1/meta/entities/{Name}: liste ve kayıt yordamlarının parametreleri.
  TEntityMeta = record
    Entity: string;
    Key: string;
    ListParams: TArray<TEntityParam>;
    SaveParams: TArray<TEntityParam>;
    /// Liste yordamı Page ve PageSize alıyor mu (sayfalama ve arama sunucuda)?
    function SupportsServerPaging: Boolean;
    /// Crud yordamının yazılabilir parametreleri (rol 'field').
    function FieldParams: TArray<TEntityParam>;
    function HasFieldParam(const AName: string): Boolean;
  end;

  /// fkIcon: kaydın ikonu (IconID), ikon kütüphanesindeki sıra; ikon arama ekranından seçilir (uMobileIcons).
  TFieldKind = (fkText, fkTextArea, fkInt, fkDecimal, fkDate, fkDateTime, fkBool, fkStatus, fkLookup, fkIcon);

  TFieldSpec = record
    Name: string;
    LabelText: string;
    Kind: TFieldKind;
    ReadOnly: Boolean;
    Required: Boolean;
    Lookup: TScreenLookup;
  end;

  TLookupOption = record
    ID: Integer;
    Name: string;
  end;

  /// Seçim listeleri ([system].[GetLabelSetList]); set adı küçük harfle anahtardır, gönderilen değer CaptionID.
  TMobileLabelSets = class
  strict private
    FLoaded: Boolean;
    FSets: TDictionary<string, TArray<TLookupOption>>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    procedure Load(const AContent: string);
    /// Virgülle ayrılmış setlerin öğeleri ("Set1,Set2").
    function Items(const ASetNames: string): TArray<TLookupOption>;
    property Loaded: Boolean read FLoaded;
  end;

  /// Arayüz metinlerinin kullanıcı dilindeki karşılıkları (GET captions?Language=..; masaüstü TLocalizer).
  /// Metin önce masaüstünün onun için kullandığı CaptionID ile (uMobileCaptionIds), yoksa ya da o kaydın çevirisi
  /// yoksa İngilizcesiyle eşlenir. İngilizcesiyle eşlerken önce label (1003),
  /// sonra mesaj (1005) kayıtları; aynı türde aynı İngilizce metne sahip kayıtlardan numarası en küçüğü geçerlidir.
  TMobileUiTexts = class
  strict private
    FTexts: TDictionary<string, string>;
    class function NormalizeKey(const AText: string): string; static;
    class function CellText(ARow: TJSONArray; AIndex: Integer): string; static;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    /// {"items":[[CaptionID, CaptionType, IconID, Level, NameEN, NameUser, HintEN, HintUser], ...]}
    procedure Load(const AContent: string);
    /// AEnglish'in kullanıcı dilindeki karşılığı; yoksa AEnglish.
    function Translate(const AEnglish: string): string;
  end;

  TMobileRecordForm = class
  public
    class function ParseMeta(const AContent: string): TEntityMeta; static;
    /// "GroupCode" -> "Group code", "ReferenceID" -> "Reference ID", "NameEN" -> "Name (EN)".
    class function FieldLabel(const AName: string; const AUserLanguage: string): string; static;
    /// Formda gösterilecek alanlar: önce ad ve açıklama alanları, sonra yordamın sırası, en sonda Status.
    class function BuildFields(const AMeta: TEntityMeta; const ADef: TScreenDef; const AUserLanguage: string;
      ACatalog: TMobileCatalog): TArray<TFieldSpec>; static;
    /// Kayıttan (AItem) ya da yeni kayıtta varsayılanlardan (ADefaults) form değerleri; ikisi de nil olabilir.
    class function InitialValues(const AFields: TArray<TFieldSpec>; AItem: TJSONObject;
      ADefaults: TJSONObject): TArray<string>; static;
    /// Kaydetmeden önce denetim; hata metni ya da boş. Son denetim sunucudadır.
    class function Validate(const AFields: TArray<TFieldSpec>; const AValues: TArray<string>): string; static;
    class function BuildSaveBody(const AMeta: TEntityMeta; const AFields: TArray<TFieldSpec>;
      const AValues: TArray<string>; AItem: TJSONObject; ADefaults: TJSONObject;
      const AUserLanguage: string): string; static;
    /// GET v1/entities/{Name}/{Id} yanıtının kaydı ({"item":{...}}); çağıran serbest bırakır. Kayıt yoksa boş nesne.
    class function ParseItem(const AContent: string): TJSONObject; static;
    /// Liste yanıtının satırları; kökü çağıran tutar ve serbest bırakır. Biçim bozuksa nil.
    class function ListItems(ARoot: TJSONValue; out ATotal: Integer): TJSONArray; static;
    /// Seçim listesi ve süzgeç seçenekleri: liste yanıtının aktif kayıtları (anahtar alanı + ad).
    class function LookupOptions(const AContent: string; const AKeyField: string): TArray<TLookupOption>; static;
    class function CellText(ARow: TJSONObject; const AFieldName: string): string; static;
    class function RowKey(ARow: TJSONObject; const ADef: TScreenDef): Integer; static;
    /// Satırın başlığı: ad sütunu; yoksa ilk sütun.
    class function RowTitle(ARow: TJSONObject; const ADef: TScreenDef): string; static;
    /// Diğer sütunlardan en çok üç dolu değer, " · " ile; Status "Active" / "Passive".
    /// AUiTexts verilirse programın ürettiği metinler (Status, Yes / No) kullanıcının dilinde; kayıt verisi değişmez.
    class function RowDetail(ARow: TJSONObject; const ADef: TScreenDef; AUiTexts: TMobileUiTexts = nil): string;
      static;
    /// Aranan metin sütunlardan birinde geçiyorsa True (Türkçe küçük harf). Boş arama her satıra uyar.
    class function RowMatches(ARow: TJSONObject; const ADef: TScreenDef; const ASearch: string): Boolean; static;
    class function StatusText(AStatus: Integer): string; static;
  end;

implementation

uses
  System.DateUtils,
  uJsonHelper,
  uMobileCaptionIds,
  uMobileApiJson;

const
  C_FIELD_LANGUAGE    = 'Language';
  C_FIELD_ROW_VERSION = 'RowVersion';
  C_FIELD_STATUS      = 'Status';
  C_FIELD_NAME_EN     = 'NameEN';
  C_FIELD_NAMES_JSON  = 'NamesJson';
  C_FIELD_HINTS_JSON  = 'HintsJson';
  C_FIELD_ICON        = 'IconID';
  C_COLUMN_NAME       = 'Name';
  C_COLUMN_NAME_USER  = 'NameUser';
  C_ROLE_FIELD        = 'field';
  C_ROLE_PAGING       = 'paging';
  C_STATUS_ACTIVE     = 1;
  C_LONG_TEXT         = 500;
  C_DETAIL_COLUMNS    = 3;
  C_DETAIL_SEPARATOR  = ' · ';
  C_DATE_LENGTH       = 10;
  C_DATE_TIME_LENGTH  = 16;
  // Caption seti satırı: [CaptionID, CaptionType, IconID, Level, NameEN, NameUser, HintEN, HintUser].
  C_CAPTION_TYPE_LABEL    = 1003;
  C_CAPTION_TYPE_MESSAGE  = 1005;
  // Sıralama puanı: tür sırası * C_CAPTION_RANK_STEP + CaptionID (label her zaman mesajdan önce gelir).
  C_CAPTION_RANK_STEP     = 100000000;
  C_CAPTION_COL_ID        = 0;
  C_CAPTION_COL_TYPE      = 1;
  C_CAPTION_COL_NAME_EN   = 4;
  C_CAPTION_COL_NAME_USER = 5;
  // Kayıtta taşınan ama formda gösterilmeyen alanlar (JSON gövdeler, eski sistem numarası, dil, iletişim).
  C_HIDDEN_FIELDS: array[0..6] of string = (
    'language', 'namesjson', 'hintsjson', 'rowversion', 'version', 'truvaid', 'commons');
  C_FIRST_FIELDS: array[0..5] of string = ('NameEN', 'NameTR', 'NameUser', 'HintEN', 'HintTR', 'HintUser');
  C_INT_TYPES: array[0..3] of string = ('int', 'smallint', 'bigint', 'tinyint');
  C_DECIMAL_TYPES: array[0..5] of string = ('numeric', 'decimal', 'float', 'real', 'money', 'smallmoney');

function InList(const AValue: string; const AList: array of string): Boolean;
var
  LItem: string;
begin
  Result := False;
  for LItem in AList do
  begin
    if SameText(LItem, AValue) then
      Result := True;
  end;
end;

function IndexInList(const AValue: string; const AList: array of string): Integer;
var
  LIndex: Integer;
begin
  Result := -1;
  for LIndex := Low(AList) to High(AList) do
  begin
    if (Result < 0) and (AList[LIndex] = AValue) then
      Result := LIndex;
  end;
end;

function IsUpperChar(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['A'..'Z']);
end;

function IsLowerOrDigit(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['a'..'z', '0'..'9']);
end;

function IsNameOrHint(const AName: string): Boolean;
begin
  Result := AName.StartsWith('Name') or AName.StartsWith('Hint');
end;

function IsHidden(const AName: string): Boolean;
var
  LLower: string;
begin
  LLower := AName.ToLower;
  Result := InList(LLower, C_HIDDEN_FIELDS) or LLower.EndsWith('details') or LLower.EndsWith('json');
end;

function ArrayOf(AObject: TJSONObject; const AName: string): TJSONArray;
var
  LValue: TJSONValue;
begin
  Result := nil;
  if AObject <> nil then
  begin
    LValue := TJsonHelper.Find(AObject, AName);
    if LValue is TJSONArray then
      Result := TJSONArray(LValue);
  end;
end;

function ValueOf(AObject: TJSONObject; const AName: string): TJSONValue;
begin
  Result := nil;
  if AObject <> nil then
    Result := TJsonHelper.Find(AObject, AName);
end;

function ParseParams(AOperation: TJSONValue): TArray<TEntityParam>;
var
  LItem: TJSONValue;
  LList: TJSONArray;
  LParam: TEntityParam;
begin
  Result := nil;
  if AOperation is TJSONObject then
  begin
    LList := ArrayOf(TJSONObject(AOperation), 'parameters');
    if LList <> nil then
    begin
      for LItem in LList do
      begin
        if LItem is TJSONObject then
        begin
          LParam.Name      := TJsonHelper.Str(TJSONObject(LItem), 'name');
          LParam.ParamType := TJsonHelper.Str(TJSONObject(LItem), 'type');
          LParam.MaxLength := TJsonHelper.Int(TJSONObject(LItem), 'maxLength');
          LParam.Role      := TJsonHelper.Str(TJSONObject(LItem), 'role');
          Result := Result + [LParam];
        end;
      end;
    end;
  end;
end;

function KindOf(const AParam: TEntityParam): TFieldKind;
var
  LType: string;
begin
  LType := AParam.ParamType.ToLower;
  if AParam.Name = C_FIELD_STATUS then
    Result := fkStatus
  else if (AParam.Name = C_FIELD_ICON) and (LType = 'int') then
    Result := fkIcon
  else if (LType = 'bit') or ((LType = 'tinyint') and (Length(AParam.Name) > 2) and AParam.Name.StartsWith('Is') and
    IsUpperChar(AParam.Name.Chars[2])) then
    Result := fkBool
  else if LType = 'date' then
    Result := fkDate
  else if LType.Contains('datetime') then
    Result := fkDateTime
  else if InList(LType, C_INT_TYPES) then
    Result := fkInt
  else if InList(LType, C_DECIMAL_TYPES) then
    Result := fkDecimal
  else if ((AParam.MaxLength < 0) or (AParam.MaxLength > C_LONG_TEXT)) and not IsNameOrHint(AParam.Name) then
    Result := fkTextArea
  else
    Result := fkText;
end;

function TryParseDate(const AText: string; out ADate: TDateTime): Boolean;
var
  LDay: Integer;
  LMonth: Integer;
  LYear: Integer;
begin
  Result := (Length(AText) = C_DATE_LENGTH) and (AText.Chars[4] = '-') and (AText.Chars[7] = '-') and
    TryStrToInt(AText.Substring(0, 4), LYear) and TryStrToInt(AText.Substring(5, 2), LMonth) and
    TryStrToInt(AText.Substring(8, 2), LDay) and TryEncodeDate(LYear, LMonth, LDay, ADate);
end;

function TryParseDateTime(const AText: string): Boolean;
var
  LDate: TDateTime;
  LHour: Integer;
  LMinute: Integer;
  LTime: TDateTime;
begin
  Result := (Length(AText) = C_DATE_TIME_LENGTH) and TryParseDate(AText.Substring(0, C_DATE_LENGTH), LDate) and
    (AText.Chars[13] = ':') and TryStrToInt(AText.Substring(11, 2), LHour) and
    TryStrToInt(AText.Substring(14, 2), LMinute) and TryEncodeTime(LHour, LMinute, 0, 0, LTime);
end;

function TryParseDecimal(const AText: string; out AValue: Double): Boolean;
begin
  Result := TryStrToFloat(AText.Trim.Replace(',', '.'), AValue, TFormatSettings.Invariant);
end;

function ToInputValue(AKind: TFieldKind; AValue: TJSONValue): string;
begin
  if (AValue = nil) or (AValue is TJSONNull) then
    Result := ''
  else if AKind = fkBool then
  begin
    if (AValue is TJSONTrue) or ((AValue is TJSONNumber) and (TJSONNumber(AValue).AsDouble <> 0)) or
      SameText(AValue.Value, 'true') or (AValue.Value = '1') then
      Result := '1'
    else
      Result := '0';
  end
  else if AKind = fkDate then
    Result := AValue.Value.Substring(0, C_DATE_LENGTH)
  else if AKind = fkDateTime then
    Result := AValue.Value.Substring(0, C_DATE_TIME_LENGTH).Replace('T', ' ')
  else
    Result := AValue.Value;
end;

function FromInputValue(AKind: TFieldKind; const AText: string): TJSONValue;
var
  LDecimal: Double;
  LText: string;
begin
  LText := AText.Trim;
  case AKind of
    fkInt, fkLookup, fkStatus:
      if LText = '' then
        Result := TJSONNull.Create
      else
        Result := TJSONNumber.Create(StrToInt(LText));
    fkIcon:
      // İkon yoksa 0 gönderilir (masaüstü TfrmBaseEdit.IconValue).
      Result := TJSONNumber.Create(StrToIntDef(LText, 0));
    fkDecimal:
      if (LText = '') or not TryParseDecimal(LText, LDecimal) then
        Result := TJSONNull.Create
      else
        Result := TJSONNumber.Create(LDecimal);
    fkBool:
      if LText = '1' then
        Result := TJSONNumber.Create(1)
      else
        Result := TJSONNumber.Create(0);
    fkDate:
      if LText = '' then
        Result := TJSONNull.Create
      else
        Result := TJSONString.Create(LText);
    fkDateTime:
      if LText = '' then
        Result := TJSONNull.Create
      else
        Result := TJSONString.Create(LText.Replace(' ', 'T') + ':00');
  else
    Result := TJSONString.Create(AText);
  end;
end;

{ TEntityMeta }

function TEntityMeta.SupportsServerPaging: Boolean;
var
  LHasPage: Boolean;
  LHasSize: Boolean;
  LParam: TEntityParam;
begin
  LHasPage := False;
  LHasSize := False;
  for LParam in ListParams do
  begin
    if SameText(LParam.Role, C_ROLE_PAGING) then
    begin
      LHasPage := LHasPage or SameText(LParam.Name, 'Page');
      LHasSize := LHasSize or SameText(LParam.Name, 'PageSize');
    end;
  end;
  Result := LHasPage and LHasSize;
end;

function TEntityMeta.FieldParams: TArray<TEntityParam>;
var
  LParam: TEntityParam;
begin
  Result := nil;
  for LParam in SaveParams do
  begin
    if SameText(LParam.Role, C_ROLE_FIELD) then
      Result := Result + [LParam];
  end;
end;

function TEntityMeta.HasFieldParam(const AName: string): Boolean;
var
  LParam: TEntityParam;
begin
  Result := False;
  for LParam in FieldParams do
  begin
    if LParam.Name = AName then
      Result := True;
  end;
end;

{ TMobileLabelSets }

constructor TMobileUiTexts.Create;
begin
  inherited Create;
  FTexts := TDictionary<string, string>.Create;
end;

destructor TMobileUiTexts.Destroy;
begin
  FTexts.Free;
  inherited;
end;

procedure TMobileUiTexts.Clear;
begin
  FTexts.Clear;
end;

class function TMobileUiTexts.NormalizeKey(const AText: string): string;
begin
  // Büyük / küçük harf, kısayol işareti (&) ve fazla boşluk eşlemeyi bozmaz. Anahtarlar İngilizcedir; ToLower
  // Türkçe cihazda "Is" -> "ıs" yapar, eşleme bulunmaz.
  Result := string.Join(' ', AText.Replace('&', '').Split([' '], TStringSplitOptions.ExcludeEmpty)).ToLowerInvariant;
end;

class function TMobileUiTexts.CellText(ARow: TJSONArray; AIndex: Integer): string;
begin
  // TJSONNumber da TJSONString'den türer; null ya da eksik hücre boş metin.
  Result := '';
  if (AIndex < ARow.Count) and (ARow.Items[AIndex] is TJSONString) then
    Result := ARow.Items[AIndex].Value;
end;

procedure TMobileUiTexts.Load(const AContent: string);
var
  LAlias: TCaptionAlias;
  LBestRanks: TDictionary<string, Int64>;
  LById: TDictionary<Integer, string>;
  LItem: TJSONValue;
  LItems: TJSONValue;
  LKey: string;
  LKnownRank: Int64;
  LRank: Int64;
  LRoot: TJSONValue;
  LRow: TJSONArray;
  LType: Integer;
  LUser: string;
begin
  FTexts.Clear;
  LRoot := TJSONObject.ParseJSONValue(AContent);
  try
    LItems := nil;
    if LRoot is TJSONObject then
      LItems := TJSONObject(LRoot).GetValue('items');
    if LItems is TJSONArray then
    begin
      LBestRanks := TDictionary<string, Int64>.Create;
      LById      := nil;
      try
        LById := TDictionary<Integer, string>.Create;
        for LItem in TJSONArray(LItems) do
        begin
          if LItem is TJSONArray then
          begin
            LRow  := TJSONArray(LItem);
            LType := StrToIntDef(CellText(LRow, C_CAPTION_COL_TYPE), 0);
            LRank := StrToIntDef(CellText(LRow, C_CAPTION_COL_ID), 0);
            if LType = C_CAPTION_TYPE_MESSAGE then
              LRank := LRank + C_CAPTION_RANK_STEP;
            LKey  := NormalizeKey(CellText(LRow, C_CAPTION_COL_NAME_EN));
            LUser := CellText(LRow, C_CAPTION_COL_NAME_USER).Replace('&', '').Trim;
            if ((LType = C_CAPTION_TYPE_LABEL) or (LType = C_CAPTION_TYPE_MESSAGE)) and (LUser <> '') then
              LById.AddOrSetValue(StrToIntDef(CellText(LRow, C_CAPTION_COL_ID), 0), LUser);
            if ((LType = C_CAPTION_TYPE_LABEL) or (LType = C_CAPTION_TYPE_MESSAGE)) and (LKey <> '') and
              (LUser <> '') and not (LBestRanks.TryGetValue(LKey, LKnownRank) and (LKnownRank < LRank)) then
            begin
              LBestRanks.AddOrSetValue(LKey, LRank);
              FTexts.AddOrSetValue(LKey, LUser);
            end;
          end;
        end;
        // Masaüstünün eşlemesi önceliklidir.
        for LAlias in C_CAPTION_ALIASES do
        begin
          if LById.TryGetValue(LAlias.CaptionID, LUser) then
            FTexts.AddOrSetValue(LAlias.Key, LUser);
        end;
      finally
        LById.Free;
        LBestRanks.Free;
      end;
    end;
  finally
    LRoot.Free;
  end;
end;

function TMobileUiTexts.Translate(const AEnglish: string): string;
var
  LBase: string;
  LOpen: Integer;
begin
  if not FTexts.TryGetValue(NormalizeKey(AEnglish), Result) then
  begin
    Result := AEnglish;
    // Sonda parantez içindeki ek (dil kodu vb.) sözlükte aranmaz: "Name (EN)" -> "İsim (EN)".
    LOpen := AEnglish.LastIndexOf('(');
    if (LOpen > 0) and AEnglish.EndsWith(')') and
      FTexts.TryGetValue(NormalizeKey(AEnglish.Substring(0, LOpen)), LBase) then
      Result := LBase + ' ' + AEnglish.Substring(LOpen);
  end;
end;

constructor TMobileLabelSets.Create;
begin
  inherited Create;
  FSets := TDictionary<string, TArray<TLookupOption>>.Create;
end;

destructor TMobileLabelSets.Destroy;
begin
  FSets.Free;
  inherited;
end;

procedure TMobileLabelSets.Clear;
begin
  FSets.Clear;
  FLoaded := False;
end;

procedure TMobileLabelSets.Load(const AContent: string);
var
  LItem: TJSONValue;
  LItems: TJSONArray;
  LKey: string;
  LList: TArray<TLookupOption>;
  LOption: TLookupOption;
  LRoot: TJSONValue;
  LTotal: Integer;
begin
  FSets.Clear;
  LRoot := TJSONObject.ParseJSONValue(AContent);
  try
    LItems := TMobileRecordForm.ListItems(LRoot, LTotal);
    if LItems = nil then
      raise Exception.Create('Label sets: unexpected response from the server');
    for LItem in LItems do
    begin
      if LItem is TJSONObject then
      begin
        LKey := TJsonHelper.Str(TJSONObject(LItem), 'GroupName').Trim.ToLower;
        if LKey <> '' then
        begin
          LOption.ID   := TJsonHelper.Int(TJSONObject(LItem), 'CaptionID');
          LOption.Name := TJsonHelper.Str(TJSONObject(LItem), 'CaptionUser');
          if LOption.Name = '' then
            LOption.Name := TJsonHelper.Str(TJSONObject(LItem), 'CaptionName');
          if LOption.Name = '' then
            LOption.Name := TJsonHelper.Str(TJSONObject(LItem), 'CaptionCode');
          if not FSets.TryGetValue(LKey, LList) then
            LList := nil;
          FSets.AddOrSetValue(LKey, LList + [LOption]);
        end;
      end;
    end;
    FLoaded := True;
  finally
    LRoot.Free;
  end;
end;

function TMobileLabelSets.Items(const ASetNames: string): TArray<TLookupOption>;
var
  LList: TArray<TLookupOption>;
  LName: string;
begin
  Result := nil;
  for LName in ASetNames.Split([',']) do
  begin
    if (LName.Trim <> '') and FSets.TryGetValue(LName.Trim.ToLower, LList) then
      Result := Result + LList;
  end;
end;

{ TMobileRecordForm }

class function TMobileRecordForm.ParseMeta(const AContent: string): TEntityMeta;
var
  LRoot: TJSONValue;
begin
  Result := Default(TEntityMeta);
  LRoot  := TJSONObject.ParseJSONValue(AContent);
  try
    if LRoot is TJSONObject then
    begin
      Result.Entity     := TJsonHelper.Str(TJSONObject(LRoot), 'entity');
      Result.Key        := TJsonHelper.Str(TJSONObject(LRoot), 'key');
      Result.ListParams := ParseParams(ValueOf(TJSONObject(LRoot), 'list'));
      Result.SaveParams := ParseParams(ValueOf(TJSONObject(LRoot), 'save'));
    end;
  finally
    LRoot.Free;
  end;
end;

class function TMobileRecordForm.FieldLabel(const AName: string; const AUserLanguage: string): string;
var
  LChar: Char;
  LIndex: Integer;
  LNext: Char;
  LPrev: Char;
  LWord: string;
  LWords: TArray<string>;
  LUpperWord: Boolean;
begin
  if ((AName.StartsWith('Name') or AName.StartsWith('Hint')) and (Length(AName) = 6) and
    (AName.EndsWith('EN') or AName.EndsWith('TR'))) then
    Result := AName.Substring(0, 4) + ' (' + AName.Substring(4, 2) + ')'
  else if (AName = 'NameUser') or (AName = 'HintUser') then
    Result := AName.Substring(0, 4) + ' (' + AUserLanguage + ')'
  else
  begin
    // ([a-z0-9])([A-Z]) ve ([A-Z]+)([A-Z][a-z]) sınırlarından kelimelere bölünür.
    LWords := nil;
    LWord  := '';
    for LIndex := 0 to Length(AName) - 1 do
    begin
      LChar := AName.Chars[LIndex];
      if (LIndex > 0) and IsUpperChar(LChar) then
      begin
        LPrev := AName.Chars[LIndex - 1];
        if LIndex < Length(AName) - 1 then
          LNext := AName.Chars[LIndex + 1]
        else
          LNext := #0;
        if IsLowerOrDigit(LPrev) or (IsUpperChar(LPrev) and CharInSet(LNext, ['a'..'z'])) then
        begin
          LWords := LWords + [LWord];
          LWord  := '';
        end;
      end;
      LWord := LWord + LChar;
    end;
    LWords := LWords + [LWord];
    Result := '';
    for LIndex := 0 to High(LWords) do
    begin
      LUpperWord := LWords[LIndex] = LWords[LIndex].ToUpper;
      if (LIndex = 0) or LUpperWord then
        LWord := LWords[LIndex]
      else
        LWord := LWords[LIndex].ToLower;
      if Result = '' then
        Result := LWord
      else
        Result := Result + ' ' + LWord;
    end;
  end;
end;

class function TMobileRecordForm.BuildFields(const AMeta: TEntityMeta; const ADef: TScreenDef;
  const AUserLanguage: string; ACatalog: TMobileCatalog): TArray<TFieldSpec>;
var
  LColumn: TScreenColumn;
  LField: TFieldSpec;
  LIndex: Integer;
  LInner: Integer;
  LKind: TFieldKind;
  LParam: TEntityParam;
  LParams: TArray<TEntityParam>;
  LRanks: TArray<Integer>;
  LShowUser: Boolean;
  LSwapParam: TEntityParam;
  LSwapRank: Integer;
  LTitle: string;
begin
  // İkinci dil alanları (NameUser, HintUser) yalnızca kullanıcının dili İngilizce ya da Türkçe değilse görünür.
  LShowUser := not (SameText(AUserLanguage, 'EN') or SameText(AUserLanguage, 'TR'));
  LParams   := nil;
  LRanks    := nil;
  for LParam in AMeta.FieldParams do
  begin
    if not IsHidden(LParam.Name) and (LShowUser or ((LParam.Name <> 'NameUser') and (LParam.Name <> 'HintUser'))) then
    begin
      LParams := LParams + [LParam];
      if IndexInList(LParam.Name, C_FIRST_FIELDS) >= 0 then
        LRanks := LRanks + [IndexInList(LParam.Name, C_FIRST_FIELDS)]
      else if LParam.Name = C_FIELD_STATUS then
        LRanks := LRanks + [1000]
      else
        LRanks := LRanks + [100];
    end;
  end;
  // Kararlı sıralama (eklemeli): aynı sıradaki alanlar yordamın sırasında kalır.
  for LIndex := 1 to High(LParams) do
  begin
    LInner := LIndex;
    while (LInner > 0) and (LRanks[LInner - 1] > LRanks[LInner]) do
    begin
      LSwapRank            := LRanks[LInner];
      LRanks[LInner]       := LRanks[LInner - 1];
      LRanks[LInner - 1]   := LSwapRank;
      LSwapParam           := LParams[LInner];
      LParams[LInner]      := LParams[LInner - 1];
      LParams[LInner - 1]  := LSwapParam;
      Dec(LInner);
    end;
  end;

  Result := nil;
  for LParam in LParams do
  begin
    LField      := Default(TFieldSpec);
    LField.Name := LParam.Name;
    LKind       := KindOf(LParam);
    if (LKind = fkInt) and (ACatalog <> nil) and
      ACatalog.TryFindLookup(ADef.Entity, ADef.TypeValue, LParam.Name, LField.Lookup) then
      LKind := fkLookup;
    LField.Kind := LKind;
    LTitle := '';
    for LColumn in ADef.Columns do
    begin
      if (LTitle = '') and (LColumn.FieldName = LParam.Name) and (LColumn.Title <> '') and
        (LColumn.FieldName <> C_COLUMN_NAME) then
        LTitle := LColumn.Title;
    end;
    if (ADef.TypeFilter <> '') and (LParam.Name = ADef.TypeFilter) then
      LField.LabelText := 'Type'
    else if (LTitle <> '') and not IsNameOrHint(LParam.Name) then
      LField.LabelText := LTitle
    else
      LField.LabelText := FieldLabel(LParam.Name, AUserLanguage);
    // Alt tanımın tür alanı (TypeFilter, TypeValue > 0) değiştirilemez.
    LField.ReadOnly := (ADef.TypeValue > 0) and (LParam.Name = ADef.TypeFilter);
    LField.Required := LParam.Name = C_FIELD_NAME_EN;
    Result := Result + [LField];
  end;
end;

class function TMobileRecordForm.InitialValues(const AFields: TArray<TFieldSpec>; AItem: TJSONObject;
  ADefaults: TJSONObject): TArray<string>;
var
  LIndex: Integer;
  LValue: TJSONValue;
begin
  SetLength(Result, Length(AFields));
  for LIndex := 0 to High(AFields) do
  begin
    if AItem <> nil then
      LValue := ValueOf(AItem, AFields[LIndex].Name)
    else
      LValue := ValueOf(ADefaults, AFields[LIndex].Name);
    if (AItem = nil) and (LValue = nil) and (AFields[LIndex].Kind = fkStatus) then
      Result[LIndex] := IntToStr(C_STATUS_ACTIVE)
    else if (AItem = nil) and (LValue = nil) and (AFields[LIndex].Kind = fkBool) then
      Result[LIndex] := '0'
    else
      Result[LIndex] := ToInputValue(AFields[LIndex].Kind, LValue);
  end;
end;

class function TMobileRecordForm.Validate(const AFields: TArray<TFieldSpec>; const AValues: TArray<string>): string;
var
  LDate: TDateTime;
  LDecimal: Double;
  LIndex: Integer;
  LNumber: Integer;
  LText: string;
begin
  Result := '';
  for LIndex := 0 to High(AFields) do
  begin
    if (Result = '') and not AFields[LIndex].ReadOnly then
    begin
      LText := '';
      if LIndex <= High(AValues) then
        LText := AValues[LIndex].Trim;
      if AFields[LIndex].Required and (LText = '') then
        Result := AFields[LIndex].LabelText + ' is required.'
      else if LText = '' then
        Result := ''
      else if (AFields[LIndex].Kind in [fkInt, fkLookup, fkStatus, fkIcon]) and not TryStrToInt(LText, LNumber) then
        Result := AFields[LIndex].LabelText + ' must be a whole number.'
      else if (AFields[LIndex].Kind = fkDecimal) and not TryParseDecimal(LText, LDecimal) then
        Result := AFields[LIndex].LabelText + ' must be a number.'
      else if (AFields[LIndex].Kind = fkDate) and not TryParseDate(LText, LDate) then
        Result := AFields[LIndex].LabelText + ' must be a date (YYYY-MM-DD).'
      else if (AFields[LIndex].Kind = fkDateTime) and not TryParseDateTime(LText) then
        Result := AFields[LIndex].LabelText + ' must be a date and time (YYYY-MM-DD HH:MM).';
    end;
  end;
end;

class function TMobileRecordForm.BuildSaveBody(const AMeta: TEntityMeta; const AFields: TArray<TFieldSpec>;
  const AValues: TArray<string>; AItem: TJSONObject; ADefaults: TJSONObject; const AUserLanguage: string): string;
var
  LBody: TJSONObject;
  LFieldIndex: Integer;
  LIndex: Integer;
  LParam: TEntityParam;
  LValue: TJSONValue;
begin
  LBody := TJSONObject.Create;
  try
    for LParam in AMeta.FieldParams do
    begin
      // NamesJson / HintsJson geri gönderilmez: NULL "diğer dillere dokunma" demektir.
      if (LParam.Name <> C_FIELD_NAMES_JSON) and (LParam.Name <> C_FIELD_HINTS_JSON) then
      begin
        LFieldIndex := -1;
        for LIndex := 0 to High(AFields) do
        begin
          if (LFieldIndex < 0) and (AFields[LIndex].Name = LParam.Name) then
            LFieldIndex := LIndex;
        end;
        if (LFieldIndex >= 0) and not AFields[LFieldIndex].ReadOnly and (LFieldIndex <= High(AValues)) then
          LBody.AddPair(LParam.Name, FromInputValue(AFields[LFieldIndex].Kind, AValues[LFieldIndex]))
        else
        begin
          LValue := ValueOf(AItem, LParam.Name);
          if LValue = nil then
            LValue := ValueOf(ADefaults, LParam.Name);
          if LValue <> nil then
            LBody.AddPair(LParam.Name, TJSONValue(LValue.Clone));
        end;
      end;
    end;
    if AMeta.HasFieldParam(C_FIELD_LANGUAGE) then
    begin
      LBody.RemovePair(C_FIELD_LANGUAGE).Free;
      LBody.AddPair(C_FIELD_LANGUAGE, AUserLanguage);
    end;
    LValue := ValueOf(AItem, C_FIELD_ROW_VERSION);
    if (LValue <> nil) and not (LValue is TJSONNull) then
    begin
      LBody.RemovePair(C_FIELD_ROW_VERSION).Free;
      LBody.AddPair(C_FIELD_ROW_VERSION, TJSONValue(LValue.Clone));
    end;
    Result := LBody.ToJSON;
  finally
    LBody.Free;
  end;
end;

class function TMobileRecordForm.ParseItem(const AContent: string): TJSONObject;
var
  LItem: TJSONValue;
  LRoot: TJSONValue;
begin
  Result := nil;
  LRoot  := TJSONObject.ParseJSONValue(AContent);
  try
    if LRoot is TJSONObject then
    begin
      LItem := TJsonHelper.Find(TJSONObject(LRoot), 'item');
      if LItem is TJSONObject then
        Result := TJSONObject(LItem.Clone);
    end;
  finally
    LRoot.Free;
  end;
  if Result = nil then
    Result := TJSONObject.Create;
end;

class function TMobileRecordForm.ListItems(ARoot: TJSONValue; out ATotal: Integer): TJSONArray;
begin
  Result := nil;
  ATotal := 0;
  if ARoot is TJSONObject then
  begin
    Result := ArrayOf(TJSONObject(ARoot), 'items');
    ATotal := TJsonHelper.Int(TJSONObject(ARoot), 'total');
    if (Result <> nil) and (ATotal < Result.Count) then
      ATotal := Result.Count;
  end;
end;

class function TMobileRecordForm.LookupOptions(const AContent: string; const AKeyField: string): TArray<TLookupOption>;
var
  LItem: TJSONValue;
  LItems: TJSONArray;
  LName: string;
  LObject: TJSONObject;
  LOption: TLookupOption;
  LRoot: TJSONValue;
  LStatus: TJSONValue;
  LTotal: Integer;
begin
  Result := nil;
  LRoot  := TJSONObject.ParseJSONValue(AContent);
  try
    LItems := ListItems(LRoot, LTotal);
    if LItems <> nil then
    begin
      for LItem in LItems do
      begin
        if LItem is TJSONObject then
        begin
          LObject := TJSONObject(LItem);
          LStatus := TJsonHelper.Find(LObject, C_FIELD_STATUS);
          if (LStatus = nil) or (TJsonHelper.Int(LObject, C_FIELD_STATUS) = C_STATUS_ACTIVE) then
          begin
            LOption.ID := TJsonHelper.Int(LObject, AKeyField);
            LName      := TJsonHelper.Str(LObject, 'NameUser');
            if LName = '' then
              LName := TJsonHelper.Str(LObject, C_FIELD_NAME_EN);
            if LName = '' then
              LName := TJsonHelper.Str(LObject, C_COLUMN_NAME);
            if LName = '' then
              LName := TJsonHelper.Str(LObject, 'Code');
            LOption.Name := LName;
            if LOption.ID > 0 then
              Result := Result + [LOption];
          end;
        end;
      end;
    end;
  finally
    LRoot.Free;
  end;
end;

class function TMobileRecordForm.CellText(ARow: TJSONObject; const AFieldName: string): string;
var
  LValue: TJSONValue;
begin
  if AFieldName = C_COLUMN_NAME then
  begin
    LValue := ValueOf(ARow, C_FIELD_NAME_EN);
    if (LValue = nil) or (LValue is TJSONNull) then
      LValue := ValueOf(ARow, C_COLUMN_NAME);
  end
  else
    LValue := ValueOf(ARow, AFieldName);
  if (LValue = nil) or (LValue is TJSONNull) then
    Result := ''
  else if LValue is TJSONTrue then
    Result := 'Yes'
  else if LValue is TJSONFalse then
    Result := 'No'
  else if AFieldName = C_FIELD_STATUS then
    Result := StatusText(StrToIntDef(LValue.Value, 0))
  else
    Result := TJsonHelper.LocalTimeText(LValue.Value);
end;

class function TMobileRecordForm.RowKey(ARow: TJSONObject; const ADef: TScreenDef): Integer;
begin
  Result := 0;
  if ADef.KeyField <> '' then
    Result := TJsonHelper.Int(ARow, ADef.KeyField);
end;

function TitleColumn(const ADef: TScreenDef): string;
var
  LColumn: TScreenColumn;
begin
  Result := '';
  for LColumn in ADef.Columns do
  begin
    if (Result = '') and (LColumn.FieldName = C_COLUMN_NAME) then
      Result := LColumn.FieldName;
  end;
  for LColumn in ADef.Columns do
  begin
    if (Result = '') and ((LColumn.FieldName = C_FIELD_NAME_EN) or (LColumn.FieldName = C_COLUMN_NAME_USER)) then
      Result := LColumn.FieldName;
  end;
  if (Result = '') and (Length(ADef.Columns) > 0) then
    Result := ADef.Columns[0].FieldName;
end;

class function TMobileRecordForm.RowTitle(ARow: TJSONObject; const ADef: TScreenDef): string;
begin
  Result := CellText(ARow, TitleColumn(ADef));
  if Result = '' then
    Result := '#' + IntToStr(RowKey(ARow, ADef));
end;

class function TMobileRecordForm.RowDetail(ARow: TJSONObject; const ADef: TScreenDef;
  AUiTexts: TMobileUiTexts): string;
var
  LColumn: TScreenColumn;
  LCount: Integer;
  LText: string;
  LTitleColumn: string;
begin
  Result       := '';
  LCount       := 0;
  LTitleColumn := TitleColumn(ADef);
  for LColumn in ADef.Columns do
  begin
    if (LCount < C_DETAIL_COLUMNS) and (LColumn.FieldName <> LTitleColumn) then
    begin
      LText := CellText(ARow, LColumn.FieldName);
      if (AUiTexts <> nil) and (LText <> '') and
        ((LColumn.FieldName = C_FIELD_STATUS) or (ARow.GetValue(LColumn.FieldName) is TJSONBool)) then
        LText := AUiTexts.Translate(LText);
      if LText <> '' then
      begin
        if Result = '' then
          Result := LText
        else
          Result := Result + C_DETAIL_SEPARATOR + LText;
        Inc(LCount);
      end;
    end;
  end;
end;

class function TMobileRecordForm.RowMatches(ARow: TJSONObject; const ADef: TScreenDef; const ASearch: string): Boolean;
var
  LColumn: TScreenColumn;
  LTerm: string;
begin
  LTerm  := TMobileApiJson.TurkishLower(ASearch.Trim);
  Result := LTerm = '';
  for LColumn in ADef.Columns do
  begin
    if not Result and TMobileApiJson.TurkishLower(CellText(ARow, LColumn.FieldName)).Contains(LTerm) then
      Result := True;
  end;
end;

class function TMobileRecordForm.StatusText(AStatus: Integer): string;
begin
  if AStatus = C_STATUS_ACTIVE then
    Result := 'Active'
  else
    Result := 'Passive';
end;

end.
