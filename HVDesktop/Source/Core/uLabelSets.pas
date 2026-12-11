unit uLabelSets;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  uApiClient;

type
  /// Bir seçim listesinin bir öğesi ([system].[Captions] kaydı).
  TLabelItem = record
    CaptionID: Integer;
    Code: string;
    NameEN: string;
    /// Kullanıcının dilindeki ad; çevirisi yoksa boştur.
    NameUser: string;
    Hint: string;
    /// Caption'ın [Order] değeri (set içindeki yeri).
    Order: Integer;
    TruvaID: Integer;
    IconID: Integer;
    Level: Integer;
    /// Gösterilecek ad: kullanıcının dilindeki ad, o yoksa İngilizcesi.
    function Name: string;
  end;

  /// Seçim listeleri (label set'leri): Days, Months, Gender, PaxTypes, ReservationStatus ...
  /// Bir set, [system].[Captions].[LabelSets] kolonunda o setin adı yazılı olan caption'lardır; setlerin
  /// tamamı girişten sonra sunucudan bir kez alınır ([system].[GetLabelSetList]) ve bellekte tutulur.
  /// Programın her yerinden set adıyla okunur:
  ///
  ///   TLabelSets.Fill(cbxGender.Items, 'Gender');                    // açılır listeyi doldur
  ///   cbxGender.ItemIndex := TLabelSets.IndexOfID(cbxGender.Items, LGenderID);
  ///   LGenderID := TLabelSets.IDAt(cbxGender.Items, cbxGender.ItemIndex);
  ///   lblStatus.Caption := TLabelSets.NameOf('ReservationStatus', LStatusID);
  ///   for LItem in TLabelSets.Items('PaxTypes') do ...
  ///
  /// Öğeler set içinde sunucunun verdiği sıradadır ([Group], [Lines], [Order]). Set adında büyük/küçük
  /// harfe bakılmaz. Tanınmayan set boş liste verir (hata vermez).
  /// Yalnızca ana thread'den kullanılır.
  TLabelSets = class
  strict private
    class var FItemCount: Integer;
    class var FSets: TDictionary<string, TArray<TLabelItem>>;
    class function Key(const ASetName: string): string; static;
  public
    class constructor Create;
    class destructor Destroy;
    /// Setleri sunucudan alır ve yükler; log için kısa bir özet döndürür. Hata çağırana iletilir
    /// (eldeki setler o durumda değişmez).
    class function Load(AClient: THVApiClient; const ALanguage: string): string; static;
    /// Sunucu yanıtını yükler: {"items":[{"GroupName":"Days","CaptionID":..., ...}, ...]}
    class procedure LoadFromJson(const AJson: string); static;
    class procedure Clear; static;
    class function SetCount: Integer; static;
    class function ItemCount: Integer; static;
    class function Exists(const ASetName: string): Boolean; static;
    /// Yüklenmiş setlerin adları (sıralı).
    class function SetNames: TArray<string>; static;
    class function Items(const ASetName: string): TArray<TLabelItem>; static;
    class function TryGetItem(const ASetName: string; ACaptionID: Integer; out AItem: TLabelItem): Boolean; static;
    /// Öğenin gösterilecek adı; set ya da öğe yoksa ADefault.
    class function NameOf(const ASetName: string; ACaptionID: Integer; const ADefault: string = ''): string; static;
    /// AStrings'i setin adlarıyla doldurur (ör. TComboBox.Items); her satırın Objects alanına
    /// öğenin CaptionID değeri yazılır.
    class procedure Fill(AStrings: TStrings; const ASetName: string); static;
    /// Fill ile doldurulmuş listede AIndex satırının CaptionID değeri; satır yoksa 0.
    class function IDAt(AStrings: TStrings; AIndex: Integer): Integer; static;
    /// Fill ile doldurulmuş listede ACaptionID değerinin satırı; yoksa -1.
    class function IndexOfID(AStrings: TStrings; ACaptionID: Integer): Integer; static;
  end;

implementation

uses
  System.JSON,
  System.Generics.Defaults,
  uJsonHelper;

const
  C_ENTITY_LABEL_SETS = 'labelsets';   // sunucu: [system].[GetLabelSetList]
  C_FIELD_ITEMS       = 'items';
  C_FIELD_SET_NAME    = 'GroupName';
  C_NOT_FOUND         = -1;

{ TLabelItem }

function TLabelItem.Name: string;
begin
  if NameUser <> '' then
    Result := NameUser
  else
    Result := NameEN;
end;

{ TLabelSets }

class constructor TLabelSets.Create;
begin
  FSets := TDictionary<string, TArray<TLabelItem>>.Create;
end;

class destructor TLabelSets.Destroy;
begin
  FSets.Free;
end;

// Set adında büyük/küçük harfe ve baştaki / sondaki boşluğa bakılmaz.
class function TLabelSets.Key(const ASetName: string): string;
begin
  Result := LowerCase(Trim(ASetName));
end;

class procedure TLabelSets.Clear;
begin
  FSets.Clear;
  FItemCount := 0;
end;

class function TLabelSets.SetCount: Integer;
begin
  Result := FSets.Count;
end;

class function TLabelSets.ItemCount: Integer;
begin
  Result := FItemCount;
end;

class function TLabelSets.Exists(const ASetName: string): Boolean;
begin
  Result := FSets.ContainsKey(Key(ASetName));
end;

class function TLabelSets.SetNames: TArray<string>;
begin
  Result := FSets.Keys.ToArray;
  TArray.Sort<string>(Result, TComparer<string>.Default);
end;

class function TLabelSets.Load(AClient: THVApiClient; const ALanguage: string): string;
var
  LFilter: string;
  LJson: TJSONObject;
begin
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('Language', ALanguage);
    LFilter := LJson.ToJSON;
  finally
    LJson.Free;
  end;
  LoadFromJson(AClient.EntityList(C_ENTITY_LABEL_SETS, LFilter));
  Result := Format('Label sets: %d set(s), %d item(s)', [SetCount, ItemCount]);
end;

// Satırlar set adına göre gruplanır; set içindeki sıra sunucunun sırasıdır. Yanıt geçersizse
// eldeki setler korunur ve hata verilir.
class procedure TLabelSets.LoadFromJson(const AJson: string);
var
  LCount: Integer;
  LIndex: Integer;
  LItem: TLabelItem;
  LItems: TJSONValue;
  LList: TArray<TLabelItem>;
  LRoot: TJSONValue;
  LRow: TJSONObject;
  LSetKey: string;
  LSets: TDictionary<string, TArray<TLabelItem>>;
  LSwap: TDictionary<string, TArray<TLabelItem>>;
begin
  LCount := 0;
  LSets  := TDictionary<string, TArray<TLabelItem>>.Create;
  try
    LRoot := TJSONObject.ParseJSONValue(AJson);
    try
      LItems := nil;
      if LRoot is TJSONObject then
        LItems := TJsonHelper.Find(TJSONObject(LRoot), C_FIELD_ITEMS);
      if not (LItems is TJSONArray) then
        raise EArgumentException.Create('Label sets: unexpected response from the server');
      for LIndex := 0 to TJSONArray(LItems).Count - 1 do
      begin
        if TJSONArray(LItems).Items[LIndex] is TJSONObject then
        begin
          LRow            := TJSONObject(TJSONArray(LItems).Items[LIndex]);
          LSetKey         := Key(TJsonHelper.Str(LRow, C_FIELD_SET_NAME));
          LItem.CaptionID := TJsonHelper.Int(LRow, 'CaptionID');
          LItem.Code      := TJsonHelper.Str(LRow, 'CaptionCode');
          LItem.NameEN    := TJsonHelper.Str(LRow, 'CaptionName');
          LItem.NameUser  := TJsonHelper.Str(LRow, 'CaptionUser');
          LItem.Hint      := TJsonHelper.Str(LRow, 'CaptionHint');
          LItem.Order     := TJsonHelper.Int(LRow, 'Order');
          LItem.TruvaID   := TJsonHelper.Int(LRow, 'TruvaID');
          LItem.IconID    := TJsonHelper.Int(LRow, 'IconID');
          LItem.Level     := TJsonHelper.Int(LRow, 'Level');
          if LSetKey <> '' then
          begin
            if not LSets.TryGetValue(LSetKey, LList) then
              LList := nil;
            LSets.AddOrSetValue(LSetKey, LList + [LItem]);
            Inc(LCount);
          end;
        end;
      end;
    finally
      LRoot.Free;
    end;
    // Yeni setler eksiksiz kurulduktan sonra eskisinin yerine geçer.
    LSwap      := FSets;
    FSets      := LSets;
    LSets      := LSwap;
    FItemCount := LCount;
  finally
    LSets.Free;
  end;
end;

class function TLabelSets.Items(const ASetName: string): TArray<TLabelItem>;
begin
  if not FSets.TryGetValue(Key(ASetName), Result) then
    Result := nil;
end;

class function TLabelSets.TryGetItem(const ASetName: string; ACaptionID: Integer; out AItem: TLabelItem): Boolean;
var
  LItem: TLabelItem;
begin
  Result := False;
  AItem  := Default(TLabelItem);
  for LItem in Items(ASetName) do
  begin
    if not Result and (LItem.CaptionID = ACaptionID) then
    begin
      AItem  := LItem;
      Result := True;
    end;
  end;
end;

class function TLabelSets.NameOf(const ASetName: string; ACaptionID: Integer; const ADefault: string): string;
var
  LItem: TLabelItem;
begin
  if TryGetItem(ASetName, ACaptionID, LItem) then
    Result := LItem.Name
  else
    Result := ADefault;
end;

class procedure TLabelSets.Fill(AStrings: TStrings; const ASetName: string);
var
  LItem: TLabelItem;
begin
  AStrings.BeginUpdate;
  try
    AStrings.Clear;
    for LItem in Items(ASetName) do
      AStrings.AddObject(LItem.Name, TObject(NativeInt(LItem.CaptionID)));
  finally
    AStrings.EndUpdate;
  end;
end;

class function TLabelSets.IDAt(AStrings: TStrings; AIndex: Integer): Integer;
begin
  if (AIndex >= 0) and (AIndex < AStrings.Count) then
    Result := Integer(NativeInt(AStrings.Objects[AIndex]))
  else
    Result := 0;
end;

class function TLabelSets.IndexOfID(AStrings: TStrings; ACaptionID: Integer): Integer;
var
  LIndex: Integer;
begin
  Result := C_NOT_FOUND;
  for LIndex := 0 to AStrings.Count - 1 do
  begin
    if (Result = C_NOT_FOUND) and (Integer(NativeInt(AStrings.Objects[LIndex])) = ACaptionID) then
      Result := LIndex;
  end;
end;

end.
