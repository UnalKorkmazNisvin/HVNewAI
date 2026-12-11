unit uLanguageTexts;

interface

uses
  uApiClient;

type
  /// Bir kaydın tek bir dildeki adı ve ipucu.
  TLanguageText = record
    Code: string;
    /// Dilin adı (kullanıcının dilinde), ör. "German".
    LanguageName: string;
    Name: string;
    Hint: string;
  end;

  /// Bir kaydın, sistemde kullanımına izin verilen bütün dillerdeki adı ve ipucu (dil detayları formu).
  ///   LTexts := TLanguageTexts.Load(AClient, LNamesJson, LHintsJson);   // kayıttaki JSON'lardan
  ///   LTexts.SetText('DE', 'Frühstück', '');
  ///   LBody.AddPair('NamesJson', LTexts.NamesJson);                     // sunucuya gidecek biçim
  /// Okunan biçim (kayıttaki metin JSON'u): {"names":[{"code":"EN","name":".."}, ...]}
  /// Yazılan biçim: [{"code":"EN","name":".."}, {"code":"DE","name":""}, ...]  (boş metin o dili siler)
  TLanguageTexts = record
    /// Her izinli dil için bir satır; sıra TActiveLanguages sırasıdır (dil kaydının [TransferOrder] değeri).
    Items: TArray<TLanguageText>;
    class function Load(AClient: THVApiClient; const ANamesJson: string; const AHintsJson: string): TLanguageTexts;
      static;
    /// Kayıt yanıtından (düz nesne ya da {"item":{..}}) NamesJson / HintsJson alanlarını okur.
    class procedure ReadSource(const AItemJson: string; out ANamesJson: string; out AHintsJson: string); static;
    function Clone: TLanguageTexts;
    function IndexOf(const ACode: string): Integer;
    function NameOf(const ACode: string): string;
    function HintOf(const ACode: string): string;
    /// Dil listede yoksa (izinli değilse) bir şey yapmaz.
    procedure SetText(const ACode: string; const AName: string; const AHint: string);
    function NamesJson: string;
    function HintsJson: string;
  end;

  /// Sistemde kullanımına izin verilen diller: [system].[Geographics] Languages (1118), [Level] = 1;
  /// [TransferOrder] sırasıyla.
  /// İlk istekte sunucudan okunur ve oturum boyunca saklanır; kullanıcı ya da dil değişince Clear çağrılır.
  /// Yalnızca ana thread'den kullanılır.
  TActiveLanguages = class
  strict private
    class var FCodes: TArray<string>;
    class var FLoaded: Boolean;
    class var FNames: TArray<string>;
    class procedure Add(const ACode: string; const AName: string); static;
  public
    class procedure Ensure(AClient: THVApiClient); static;
    class procedure Clear; static;
    class function Count: Integer; static;
    class function CodeAt(AIndex: Integer): string; static;
    class function NameAt(AIndex: Integer): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  uJsonHelper,
  uLocalizer;

const
  C_ENTITY_GEOGRAPHICS = 'geographics';
  C_TYPE_LANGUAGES     = 1118;
  C_LEVEL_ALLOWED      = 1;
  C_FIELD_ITEMS        = 'items';
  C_FIELD_ITEM         = 'item';
  C_FIELD_VALUE        = 'value';
  C_FIELD_NAMES        = 'names';
  C_FIELD_CODE         = 'code';
  C_FIELD_NAME         = 'name';
  C_FIELD_NAMES_JSON   = 'NamesJson';
  C_FIELD_HINTS_JSON   = 'HintsJson';
  C_FIELD_ORDER        = 'TransferOrder';  // dil kaydında dillerin gösterim sırası
  C_NOT_FOUND          = -1;

{ TActiveLanguages }

class procedure TActiveLanguages.Clear;
begin
  FCodes  := nil;
  FNames  := nil;
  FLoaded := False;
end;

class procedure TActiveLanguages.Add(const ACode: string; const AName: string);
begin
  FCodes := FCodes + [ACode];
  FNames := FNames + [AName];
end;

class procedure TActiveLanguages.Ensure(AClient: THVApiClient);
var
  LCode: string;
  LCodes: TArray<string>;
  LFilter: TJSONObject;
  LIndex: Integer;
  LItem: TJSONValue;
  LItems: TJSONValue;
  LJson: TJSONValue;
  LName: string;
  LNames: TArray<string>;
  LOrder: Integer;
  LOrders: TArray<Integer>;
  LPos: Integer;
  LText: string;
begin
  if FLoaded then
    Exit;
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair('GeographicType', TJSONNumber.Create(C_TYPE_LANGUAGES));
    LFilter.AddPair('Language', TLocalizer.Language);
    LText := LFilter.ToJSON;
  finally
    LFilter.Free;
  end;
  LCodes  := nil;
  LNames  := nil;
  LOrders := nil;
  LJson   := TJSONObject.ParseJSONValue(AClient.EntityList(C_ENTITY_GEOGRAPHICS, LText));
  try
    LItems := nil;
    if LJson is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LJson), C_FIELD_ITEMS);
    if LItems is TJSONArray then
    begin
      for LItem in TJSONArray(LItems) do
      begin
        if (LItem is TJSONObject) and (TJsonHelper.Int(TJSONObject(LItem), 'Level') = C_LEVEL_ALLOWED) then
        begin
          // UpperCase yalnızca ASCII harfleri büyütür; Türkçe yerel ayarda 'it' -> 'İT' olmaz.
          LCode  := UpperCase(Trim(TJsonHelper.Str(TJSONObject(LItem), 'GeographicCode')));
          LName  := TJsonHelper.Str(TJSONObject(LItem), 'NameUser');
          if LName = '' then
            LName := TJsonHelper.Str(TJSONObject(LItem), 'NameEN');
          LOrder := TJsonHelper.Int(TJSONObject(LItem), C_FIELD_ORDER);
          if Length(LCode) in [2, 3] then
          begin
            // Diller dil kaydının [TransferOrder] değerine göre sıralanır; eşit değerlerde sunucudan
            // geldikleri sıra korunur. Kayıt, sırası kendisinden büyük olan ilk kaydın önüne eklenir.
            LPos := Length(LOrders);
            for LIndex := High(LOrders) downto 0 do
            begin
              if LOrders[LIndex] > LOrder then
                LPos := LIndex;
            end;
            Insert(LCode, LCodes, LPos);
            Insert(LName, LNames, LPos);
            Insert(LOrder, LOrders, LPos);
          end;
        end;
      end;
    end;
  finally
    LJson.Free;
  end;
  Clear;
  for LIndex := 0 to High(LCodes) do
    Add(LCodes[LIndex], LNames[LIndex]);
  FLoaded := True;
end;

class function TActiveLanguages.Count: Integer;
begin
  Result := Length(FCodes);
end;

class function TActiveLanguages.CodeAt(AIndex: Integer): string;
begin
  Result := FCodes[AIndex];
end;

class function TActiveLanguages.NameAt(AIndex: Integer): string;
begin
  Result := FNames[AIndex];
end;

{ TLanguageTexts }

// {"names":[{"code":"EN","name":".."}]} içindeki AName dilinin metni; yoksa boş.
function TextOf(const AJson: string; const ACode: string): string;
var
  LItem: TJSONValue;
  LJson: TJSONValue;
  LNames: TJSONValue;
begin
  Result := '';
  if Trim(AJson) = '' then
    Exit;
  LJson := TJSONObject.ParseJSONValue(AJson);
  try
    LNames := nil;
    if LJson is TJSONObject then
      LNames := TJsonHelper.Find(TJSONObject(LJson), C_FIELD_NAMES);
    if LNames is TJSONArray then
    begin
      for LItem in TJSONArray(LNames) do
      begin
        if (LItem is TJSONObject) and SameText(TJsonHelper.Str(TJSONObject(LItem), C_FIELD_CODE), ACode) then
          Result := TJsonHelper.Str(TJSONObject(LItem), C_FIELD_NAME);
      end;
    end;
  finally
    LJson.Free;
  end;
end;

class function TLanguageTexts.Load(AClient: THVApiClient; const ANamesJson: string;
  const AHintsJson: string): TLanguageTexts;
var
  LIndex: Integer;
begin
  TActiveLanguages.Ensure(AClient);
  SetLength(Result.Items, TActiveLanguages.Count);
  for LIndex := 0 to High(Result.Items) do
  begin
    Result.Items[LIndex].Code         := TActiveLanguages.CodeAt(LIndex);
    Result.Items[LIndex].LanguageName := TActiveLanguages.NameAt(LIndex);
    Result.Items[LIndex].Name         := TextOf(ANamesJson, Result.Items[LIndex].Code);
    Result.Items[LIndex].Hint         := TextOf(AHintsJson, Result.Items[LIndex].Code);
  end;
end;

class procedure TLanguageTexts.ReadSource(const AItemJson: string; out ANamesJson: string;
  out AHintsJson: string);
var
  LJson: TJSONValue;
  LRoot: TJSONObject;
begin
  ANamesJson := '';
  AHintsJson := '';
  if Trim(AItemJson) = '' then
    Exit;
  LJson := TJSONObject.ParseJSONValue(AItemJson);
  try
    if LJson is TJSONObject then
    begin
      LRoot := TJSONObject(LJson);
      if TJsonHelper.Find(LRoot, C_FIELD_ITEM) is TJSONObject then
        LRoot := TJSONObject(TJsonHelper.Find(LRoot, C_FIELD_ITEM))
      // Bazı XData sürümleri sonucu {"value": {...}} içinde döndürür.
      else if TJsonHelper.Find(LRoot, C_FIELD_VALUE) is TJSONObject then
        LRoot := TJSONObject(TJsonHelper.Find(LRoot, C_FIELD_VALUE));
      ANamesJson := TJsonHelper.Str(LRoot, C_FIELD_NAMES_JSON);
      AHintsJson := TJsonHelper.Str(LRoot, C_FIELD_HINTS_JSON);
    end;
  finally
    LJson.Free;
  end;
end;

function TLanguageTexts.Clone: TLanguageTexts;
begin
  Result.Items := Copy(Items);
end;

function TLanguageTexts.IndexOf(const ACode: string): Integer;
var
  LIndex: Integer;
begin
  Result := C_NOT_FOUND;
  for LIndex := 0 to High(Items) do
  begin
    if (Result = C_NOT_FOUND) and SameText(Items[LIndex].Code, ACode) then
      Result := LIndex;
  end;
end;

function TLanguageTexts.NameOf(const ACode: string): string;
var
  LIndex: Integer;
begin
  LIndex := IndexOf(ACode);
  if LIndex = C_NOT_FOUND then
    Result := ''
  else
    Result := Items[LIndex].Name;
end;

function TLanguageTexts.HintOf(const ACode: string): string;
var
  LIndex: Integer;
begin
  LIndex := IndexOf(ACode);
  if LIndex = C_NOT_FOUND then
    Result := ''
  else
    Result := Items[LIndex].Hint;
end;

procedure TLanguageTexts.SetText(const ACode: string; const AName: string; const AHint: string);
var
  LIndex: Integer;
begin
  LIndex := IndexOf(ACode);
  if LIndex <> C_NOT_FOUND then
  begin
    Items[LIndex].Name := AName;
    Items[LIndex].Hint := AHint;
  end;
end;

// [{"code":"EN","name":".."}, ...]; AHints = True ise ipuçları.
function TextsToJson(const AItems: TArray<TLanguageText>; AHints: Boolean): string;
var
  LArray: TJSONArray;
  LItem: TLanguageText;
  LObject: TJSONObject;
begin
  LArray := TJSONArray.Create;
  try
    for LItem in AItems do
    begin
      LObject := TJSONObject.Create;
      LArray.AddElement(LObject);
      LObject.AddPair(C_FIELD_CODE, LItem.Code);
      if AHints then
        LObject.AddPair(C_FIELD_NAME, Trim(LItem.Hint))
      else
        LObject.AddPair(C_FIELD_NAME, Trim(LItem.Name));
    end;
    Result := LArray.ToJSON;
  finally
    LArray.Free;
  end;
end;

function TLanguageTexts.NamesJson: string;
begin
  Result := TextsToJson(Items, False);
end;

function TLanguageTexts.HintsJson: string;
begin
  Result := TextsToJson(Items, True);
end;

end.
