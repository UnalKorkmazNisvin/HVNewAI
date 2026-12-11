unit uLocalizer;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.JSON,
  Vcl.Forms;

const
  C_CAPTION_TYPE_LABEL   = 1003;  // caption, label ve benzeri arayüz metinleri
  C_CAPTION_TYPE_MESSAGE = 1005;  // sistem mesajları
  C_SYSTEM_TYPE_FORM     = 1013;  // [system].[System]: form
  C_SYSTEM_TYPE_REPORT   = 1014;  // [system].[System]: rapor

type
  /// tssystem.Captions kaydının istemcideki karşılığı. İngilizce metin her zaman doludur;
  /// kullanıcı dilindeki metin İngilizcesiyle aynıysa ya da yoksa boştur.
  TCaptionEntry = record
    CaptionType: Integer;
    IconID: Integer;
    Level: Integer;
    NameEN: string;
    NameUser: string;
    HintEN: string;
    HintUser: string;
    function Name(AEnglish: Boolean): string;
    function Hint(AEnglish: Boolean): string;
  end;

  /// Arayüz metinleri. Programın ana dili İngilizce'dir: DFM'lerdeki ve koddaki metinler İngilizce
  /// yazılır. İngilizce metinler kullanıcının dilinden bağımsız olarak her zaman bellektedir;
  /// bir ekran ya da rapor çıktısı İngilizce istendiğinde AEnglish = True verilir.
  ///
  /// Metnin kaynağı, öncelik sırasıyla:
  ///   1. Sunucu (system.Captions): bileşenin Tag değeri CaptionID'dir. Tag > 0 ve kayıt varsa
  ///      Caption (yoksa TextHint) ve Hint oradan gelir; kaydın IconID değeri de bileşenin
  ///      ImageIndex (ya da IconIndex) özelliğine yazılır. Bkz. LoadCaptionSet, uCaptionSync.
  ///      İstisna: adı lkp ile başlayan arama ve seçme alanları; Tag değerleri kayıt numarasıdır.
  ///   2. Exe içindeki HV_I18N_<DİL> sözlüğü: Tag verilmemiş bileşenler ve koddaki metinler.
  ///      Anahtarlar: <FormAdı>.<BileşenAdı>.<Özellik> ya da serbest ad (ör. Main.Welcome).
  ///   3. DFM'deki ya da koddaki İngilizce metin.
  /// SetLanguage, LoadCaptionSet ve Apply ana thread'den çağrılır.
  TLocalizer = class
  strict private
    class var FLanguage: string;
    class var FOriginals: TDictionary<string, string>;
    class var FTexts: TDictionary<string, string>;
    class var FEntries: TDictionary<Integer, TCaptionEntry>;
    class var FForms: TDictionary<Integer, TCaptionEntry>;
    class var FCaptionVersion: string;
    class var FCaptionCount: Integer;
    class var FMessageCount: Integer;
    class function ReadResource(const ALanguage: string): string; static;
    class function ReadEntry(ARow: TJSONArray; out ACaptionID: Integer; out AEntry: TCaptionEntry): Boolean; static;
    class function ApplyProperty(AComponent: TComponent; const AKey: string; const AOverride: string;
      AEnglish: Boolean): Boolean; static;
    class procedure ApplyComponent(AComponent: TComponent; const AKeyPrefix: string; AEnglish: Boolean); static;
    class procedure ApplyForm(AForm: TForm; AEnglish: Boolean); static;
    class procedure ApplyIconIndex(AComponent: TComponent; AIconID: Integer); static;
    class procedure ClearCaptionSet; static;
  public
    class constructor Create;
    class destructor Destroy;
    /// Dili değiştirir ve gömülü sözlüğünü yükler. Boş ya da 'EN' ise İngilizce'ye döner.
    class procedure SetLanguage(const ALanguageCode: string); static;
    /// {"anahtar": "metin", ...} biçimindeki sözlüğü mevcut sözlüğün üzerine yükler.
    class procedure LoadFromJson(const AJson: string); static;
    /// Sunucudan gelen caption setini yükler:
    /// {"version":"...","format":2,"items":[[CaptionID, CaptionType, IconID, Level, NameEN, NameUser, HintEN, HintUser], ...]}
    class procedure LoadCaptionSet(const AJson: string); static;
    /// Sunucudan gelen form ve rapor listesini yükler ([system].[System], Type 1013 ve 1014).
    /// Kaydın türü TCaptionEntry.CaptionType alanındadır (C_SYSTEM_TYPE_...). Formun Tag değeri
    /// FormID'dir (SystemID); Apply formun başlığını ve ipucunu bu listeden alır. Aynı numara yetki
    /// kontrolünde de kullanılır (bkz. uUserGrants).
    /// {"items":[[SystemID, Type, IconID, Level, NameEN, NameUser, HintEN, HintUser], ...]}
    class procedure LoadFormSet(const AJson: string); static;
    class procedure ClearFormSet; static;
    class function FormCount: Integer; static;
    /// FormID ile form ya da rapor başlığı. Kayıt yoksa ADefault döner.
    class function FormTitle(AFormID: Integer; const ADefault: string; AEnglish: Boolean = False): string; static;
    /// Form kaydının IconID değeri (TIconLibrary sıra numarası); kayıt yoksa ADefault.
    class function FormIconID(AFormID: Integer; ADefault: Integer = -1): Integer; static;
    /// Form ya da rapor kaydının tüm alanları (tür, IconID, iki dildeki başlık ve ipucu).
    class function TryGetForm(AFormID: Integer; out AEntry: TCaptionEntry): Boolean; static;

    /// Koddaki metinler için. ADefault İngilizce metindir; AEnglish = True ise her zaman o döner.
    class function Text(const AKey: string; const ADefault: string; AEnglish: Boolean = False): string; static;
    /// CaptionID ile metin (genellikle CaptionType 1003). Kayıt yoksa ADefault döner.
    class function Caption(ACaptionID: Integer; const ADefault: string; AEnglish: Boolean = False): string; static;
    /// CaptionID ile sistem mesajı (CaptionType 1005). Kayıt yoksa ADefault döner.
    class function Message(ACaptionID: Integer; const ADefault: string; AEnglish: Boolean = False): string; static;
    class function Hint(ACaptionID: Integer; AEnglish: Boolean = False): string; static;
    /// Kaydın tüm alanları (CaptionType, IconID, Level, iki dildeki metinler).
    class function TryGetEntry(ACaptionID: Integer; out AEntry: TCaptionEntry): Boolean; static;
    /// Yüklü tüm kayıtların CaptionID değerleri, küçükten büyüğe sıralı.
    class function EntryIds: TArray<Integer>; static;
    /// Bellekteki kaydı değiştirir (sunucuya kaydedildikten sonra çağrılır).
    class procedure UpdateEntry(ACaptionID: Integer; const AEntry: TCaptionEntry); static;
    /// Bellekteki kaydı kaldırır (sunucuda silindikten sonra çağrılır).
    class procedure RemoveEntry(ACaptionID: Integer); static;
    /// Kaydın IconID değeri (TIconLibrary sıra numarası); kayıt yoksa ADefault.
    class function IconID(ACaptionID: Integer; ADefault: Integer = -1): Integer; static;
    class function Level(ACaptionID: Integer; ADefault: Integer = 0): Integer; static;

    /// Formun ve üzerindeki bileşenlerin Caption, TextHint ve Hint değerlerini çevirir.
    /// AEnglish = True ise kullanıcının dili ne olursa olsun İngilizce uygulanır.
    /// FormCreate içinde, metinler kodla değiştirilmeden önce çağrılmalıdır; tekrar çağrılabilir.
    class procedure Apply(AForm: TForm; AEnglish: Boolean = False); static;

    /// Listelerde İngilizce sütunun yanındaki ikinci dil sütununun dili: kullanıcının dili; kullanıcının
    /// dili İngilizce ise (iki sütun aynı metni göstermesin diye) Türkçe.
    class function ListLanguage: string; static;
    class property Language: string read FLanguage;
    class property CaptionVersion: string read FCaptionVersion;
    class property CaptionCount: Integer read FCaptionCount;
    class property MessageCount: Integer read FMessageCount;
  end;

implementation

uses
  Winapi.Windows,
  System.TypInfo,
  uClientLog;

const
  C_BASE_LANGUAGE   = 'EN';
  C_LIST_SECOND_LANGUAGE = 'TR';
  C_RESOURCE_PREFIX = 'HV_I18N_';
  C_PROP_CAPTION    = 'Caption';
  C_PROP_TEXT_HINT  = 'TextHint';
  C_PROP_HINT       = 'Hint';
  C_SET_FORMAT      = 2;
  C_ROW_FIELD_COUNT = 8;
  C_ICON_PROPERTIES: array [0 .. 1] of string = ('ImageIndex', 'IconIndex');
  // Arama ve seçme alanları (lkp<Alan>, TButtonedEdit): Tag değerleri CaptionID değil seçili kaydın
  // numarasıdır; metinleri ve ipuçları TfrmEntityEdit tarafından yazılır.
  C_PREFIX_LOOKUP   = 'lkp';

{ TCaptionEntry }

function TCaptionEntry.Name(AEnglish: Boolean): string;
begin
  if AEnglish or (NameUser = '') then
    Result := NameEN
  else
    Result := NameUser;
end;

function TCaptionEntry.Hint(AEnglish: Boolean): string;
begin
  if AEnglish or (HintUser = '') then
    Result := HintEN
  else
    Result := HintUser;
end;

{ TLocalizer }

class function TLocalizer.ListLanguage: string;
begin
  if FLanguage = C_BASE_LANGUAGE then
    Result := C_LIST_SECOND_LANGUAGE
  else
    Result := FLanguage;
end;

class constructor TLocalizer.Create;
begin
  FLanguage  := C_BASE_LANGUAGE;
  FOriginals := TDictionary<string, string>.Create;
  FTexts     := TDictionary<string, string>.Create;
  FEntries   := TDictionary<Integer, TCaptionEntry>.Create;
  FForms     := TDictionary<Integer, TCaptionEntry>.Create;
end;

class destructor TLocalizer.Destroy;
begin
  FForms.Free;
  FEntries.Free;
  FTexts.Free;
  FOriginals.Free;
end;

class procedure TLocalizer.ClearCaptionSet;
begin
  FEntries.Clear;
  FCaptionVersion := '';
  FCaptionCount   := 0;
  FMessageCount   := 0;
end;

class function TLocalizer.ReadResource(const ALanguage: string): string;
var
  LName: string;
  LStream: TResourceStream;
  LText: TStringStream;
begin
  Result := '';
  LName  := C_RESOURCE_PREFIX + ALanguage;
  if FindResource(HInstance, PChar(LName), RT_RCDATA) = 0 then
    Exit;
  LStream := TResourceStream.Create(HInstance, LName, RT_RCDATA);
  try
    LText := TStringStream.Create('', TEncoding.UTF8);
    try
      LText.CopyFrom(LStream, 0);
      Result := LText.DataString;
    finally
      LText.Free;
    end;
  finally
    LStream.Free;
  end;
end;

class procedure TLocalizer.LoadFromJson(const AJson: string);
var
  LIndex: Integer;
  LJson: TJSONValue;
  LPair: TJSONPair;
begin
  LJson := TJSONObject.ParseJSONValue(AJson);
  try
    if not (LJson is TJSONObject) then
      raise EArgumentException.Create('Translation dictionary is not a JSON object');
    for LIndex := 0 to TJSONObject(LJson).Count - 1 do
    begin
      LPair := TJSONObject(LJson).Pairs[LIndex];
      FTexts.AddOrSetValue(LPair.JsonString.Value, LPair.JsonValue.Value);
    end;
  finally
    LJson.Free;
  end;
end;

class procedure TLocalizer.SetLanguage(const ALanguageCode: string);
var
  LJson: string;
begin
  FLanguage := UpperCase(Trim(ALanguageCode));
  if FLanguage = '' then
    FLanguage := C_BASE_LANGUAGE;
  FTexts.Clear;
  ClearCaptionSet;
  if FLanguage = C_BASE_LANGUAGE then
    Exit;
  try
    LJson := ReadResource(FLanguage);
    if LJson = '' then
      TClientLog.Info('No dictionary for language ' + FLanguage + '; using English')
    else
      LoadFromJson(LJson);
  except
    on E: Exception do
    begin
      // Bozuk sözlük uygulamayı durdurmaz; İngilizce ile devam edilir.
      TClientLog.Error('Dictionary for ' + FLanguage + ' could not be loaded: ' + E.Message);
      FTexts.Clear;
    end;
  end;
end;

// Satır: [CaptionID, CaptionType, IconID, Level, NameEN, NameUser, HintEN, HintUser]
class function TLocalizer.ReadEntry(ARow: TJSONArray; out ACaptionID: Integer; out AEntry: TCaptionEntry): Boolean;
begin
  ACaptionID := 0;
  AEntry     := Default(TCaptionEntry);
  Result     := ARow.Count >= C_ROW_FIELD_COUNT;
  if not Result then
    Exit;
  ACaptionID         := StrToIntDef(ARow.Items[0].Value, 0);
  AEntry.CaptionType := StrToIntDef(ARow.Items[1].Value, 0);
  AEntry.IconID      := StrToIntDef(ARow.Items[2].Value, 0);
  AEntry.Level       := StrToIntDef(ARow.Items[3].Value, 0);
  AEntry.NameEN      := ARow.Items[4].Value;
  AEntry.NameUser    := ARow.Items[5].Value;
  AEntry.HintEN      := ARow.Items[6].Value;
  AEntry.HintUser    := ARow.Items[7].Value;
  Result             := ACaptionID > 0;
end;

class procedure TLocalizer.LoadCaptionSet(const AJson: string);
var
  LEntry: TCaptionEntry;
  LId: Integer;
  LIndex: Integer;
  LItems: TJSONValue;
  LJson: TJSONValue;
begin
  LJson := TJSONObject.ParseJSONValue(AJson);
  try
    if not (LJson is TJSONObject) or (LJson.GetValue<Integer>('format', 0) <> C_SET_FORMAT) then
      raise EArgumentException.Create('Caption set has an unknown format');
    ClearCaptionSet;
    LItems := TJSONObject(LJson).FindValue('items');
    if LItems is TJSONArray then
    begin
      for LIndex := 0 to TJSONArray(LItems).Count - 1 do
      begin
        if (TJSONArray(LItems).Items[LIndex] is TJSONArray) and
          ReadEntry(TJSONArray(TJSONArray(LItems).Items[LIndex]), LId, LEntry) then
        begin
          FEntries.AddOrSetValue(LId, LEntry);
          if LEntry.CaptionType = C_CAPTION_TYPE_MESSAGE then
            Inc(FMessageCount)
          else
            Inc(FCaptionCount);
        end;
      end;
    end;
    FCaptionVersion := LJson.GetValue<string>('version', '');
  finally
    LJson.Free;
  end;
end;

class procedure TLocalizer.ClearFormSet;
begin
  FForms.Clear;
end;

class function TLocalizer.FormCount: Integer;
begin
  Result := FForms.Count;
end;

class procedure TLocalizer.LoadFormSet(const AJson: string);
var
  LEntry: TCaptionEntry;
  LId: Integer;
  LIndex: Integer;
  LItems: TJSONValue;
  LJson: TJSONValue;
begin
  LJson := TJSONObject.ParseJSONValue(AJson);
  try
    if not (LJson is TJSONObject) then
      raise EArgumentException.Create('Form list has an unknown format');
    LItems := TJSONObject(LJson).FindValue('items');
    if not (LItems is TJSONArray) then
      raise EArgumentException.Create('Form list has an unknown format');
    FForms.Clear;
    for LIndex := 0 to TJSONArray(LItems).Count - 1 do
    begin
      if (TJSONArray(LItems).Items[LIndex] is TJSONArray) and
        ReadEntry(TJSONArray(TJSONArray(LItems).Items[LIndex]), LId, LEntry) then
        FForms.AddOrSetValue(LId, LEntry);
    end;
  finally
    LJson.Free;
  end;
end;

class function TLocalizer.FormTitle(AFormID: Integer; const ADefault: string; AEnglish: Boolean): string;
var
  LEntry: TCaptionEntry;
begin
  Result := '';
  if FForms.TryGetValue(AFormID, LEntry) then
    Result := LEntry.Name(AEnglish);
  if Result = '' then
    Result := ADefault;
end;

class function TLocalizer.TryGetForm(AFormID: Integer; out AEntry: TCaptionEntry): Boolean;
begin
  Result := FForms.TryGetValue(AFormID, AEntry);
end;

class function TLocalizer.FormIconID(AFormID: Integer; ADefault: Integer): Integer;
var
  LEntry: TCaptionEntry;
begin
  if FForms.TryGetValue(AFormID, LEntry) then
    Result := LEntry.IconID
  else
    Result := ADefault;
end;

class function TLocalizer.Text(const AKey: string; const ADefault: string; AEnglish: Boolean): string;
begin
  if AEnglish or not FTexts.TryGetValue(AKey, Result) or (Result = '') then
    Result := ADefault;
end;

class function TLocalizer.TryGetEntry(ACaptionID: Integer; out AEntry: TCaptionEntry): Boolean;
begin
  Result := FEntries.TryGetValue(ACaptionID, AEntry);
end;

class procedure TLocalizer.UpdateEntry(ACaptionID: Integer; const AEntry: TCaptionEntry);
begin
  FEntries.AddOrSetValue(ACaptionID, AEntry);
end;

class procedure TLocalizer.RemoveEntry(ACaptionID: Integer);
begin
  FEntries.Remove(ACaptionID);
end;

class function TLocalizer.EntryIds: TArray<Integer>;
begin
  Result := FEntries.Keys.ToArray;
  TArray.Sort<Integer>(Result);
end;

class function TLocalizer.Caption(ACaptionID: Integer; const ADefault: string; AEnglish: Boolean): string;
var
  LEntry: TCaptionEntry;
begin
  Result := '';
  if FEntries.TryGetValue(ACaptionID, LEntry) then
    Result := LEntry.Name(AEnglish);
  if Result = '' then
    Result := ADefault;
end;

class function TLocalizer.Message(ACaptionID: Integer; const ADefault: string; AEnglish: Boolean): string;
begin
  Result := Caption(ACaptionID, ADefault, AEnglish);
end;

class function TLocalizer.Hint(ACaptionID: Integer; AEnglish: Boolean): string;
var
  LEntry: TCaptionEntry;
begin
  Result := '';
  if FEntries.TryGetValue(ACaptionID, LEntry) then
    Result := LEntry.Hint(AEnglish);
end;

class function TLocalizer.IconID(ACaptionID: Integer; ADefault: Integer): Integer;
var
  LEntry: TCaptionEntry;
begin
  Result := ADefault;
  if FEntries.TryGetValue(ACaptionID, LEntry) then
    Result := LEntry.IconID;
end;

class function TLocalizer.Level(ACaptionID: Integer; ADefault: Integer): Integer;
var
  LEntry: TCaptionEntry;
begin
  Result := ADefault;
  if FEntries.TryGetValue(ACaptionID, LEntry) then
    Result := LEntry.Level;
end;

// AKey "<Form>.<Bileşen>.<Özellik>" biçimindedir; özellik adı son parçadır.
// Bileşende bu özellik yoksa False döner. AOverride doluysa (sunucudan gelen metin) o yazılır.
class function TLocalizer.ApplyProperty(AComponent: TComponent; const AKey: string; const AOverride: string;
  AEnglish: Boolean): Boolean;
var
  LInfo: PPropInfo;
  LOriginal: string;
begin
  LInfo  := GetPropInfo(AComponent, AKey.Substring(AKey.LastIndexOf('.') + 1));
  Result := (LInfo <> nil) and (LInfo.PropType^.Kind in [tkUString, tkLString, tkWString, tkString]);
  if not Result then
    Exit;
  // İlk çağrıda DFM'deki İngilizce metin saklanır; dil değişince çeviri hep ondan üretilir.
  if not FOriginals.TryGetValue(AKey, LOriginal) then
  begin
    LOriginal := GetStrProp(AComponent, LInfo);
    FOriginals.Add(AKey, LOriginal);
  end;
  if AOverride <> '' then
    SetStrProp(AComponent, LInfo, AOverride)
  // Tasarımda boş bırakılan metinler kodla doldurulur; onlara dokunulmaz.
  else if LOriginal <> '' then
    SetStrProp(AComponent, LInfo, Text(AKey, LOriginal, AEnglish));
end;

// Kaydın IconID değeri, ikon indeksi özelliği olan her bileşene yazılır (TIconLibrary sıra numarası).
// IconID 0 "ikon yok" sayılır ve bileşenin tasarımdaki değeri korunur.
class procedure TLocalizer.ApplyIconIndex(AComponent: TComponent; AIconID: Integer);
var
  LInfo: PPropInfo;
  LName: string;
begin
  if AIconID <= 0 then
    Exit;
  for LName in C_ICON_PROPERTIES do
  begin
    LInfo := GetPropInfo(AComponent, LName);
    if (LInfo <> nil) and (LInfo.PropType^.Kind = tkInteger) then
      SetOrdProp(AComponent, LInfo, AIconID);
  end;
end;

class procedure TLocalizer.ApplyComponent(AComponent: TComponent; const AKeyPrefix: string; AEnglish: Boolean);
var
  LCaption: string;
  LEntry: TCaptionEntry;
  LHint: string;
begin
  // Arama ve seçme alanlarına dokunulmaz: Tag değerleri kayıt numarasıdır.
  if string(AComponent.Name).StartsWith(C_PREFIX_LOOKUP) then
    Exit;
  LCaption := '';
  LHint    := '';
  // Tag = CaptionID ([system].[Captions])
  if (AComponent.Tag > 0) and FEntries.TryGetValue(Integer(AComponent.Tag), LEntry) then
  begin
    LCaption := LEntry.Name(AEnglish);
    LHint    := LEntry.Hint(AEnglish);
    ApplyIconIndex(AComponent, LEntry.IconID);
  end;
  // Caption özelliği olmayan bileşenlerde (ör. TEdit) sunucudaki metin TextHint'e yazılır.
  if ApplyProperty(AComponent, AKeyPrefix + '.' + C_PROP_CAPTION, LCaption, AEnglish) then
    ApplyProperty(AComponent, AKeyPrefix + '.' + C_PROP_TEXT_HINT, '', AEnglish)
  else
    ApplyProperty(AComponent, AKeyPrefix + '.' + C_PROP_TEXT_HINT, LCaption, AEnglish);
  ApplyProperty(AComponent, AKeyPrefix + '.' + C_PROP_HINT, LHint, AEnglish);
end;

// Formun kendi Tag değeri CaptionID değil FormID'dir ([system].[System].[SystemID], form ya da rapor):
// başlık ve ipucu form listesinden gelir. Listede yoksa gömülü sözlük ya da DFM'deki metin kalır.
class procedure TLocalizer.ApplyForm(AForm: TForm; AEnglish: Boolean);
var
  LCaption: string;
  LEntry: TCaptionEntry;
  LHint: string;
begin
  LCaption := '';
  LHint    := '';
  if (AForm.Tag > 0) and FForms.TryGetValue(Integer(AForm.Tag), LEntry) then
  begin
    LCaption := LEntry.Name(AEnglish);
    LHint    := LEntry.Hint(AEnglish);
  end;
  ApplyProperty(AForm, AForm.Name + '.' + C_PROP_CAPTION, LCaption, AEnglish);
  ApplyProperty(AForm, AForm.Name + '.' + C_PROP_HINT, LHint, AEnglish);
end;

class procedure TLocalizer.Apply(AForm: TForm; AEnglish: Boolean);
var
  LComponent: TComponent;
  LIndex: Integer;
begin
  ApplyForm(AForm, AEnglish);
  for LIndex := 0 to AForm.ComponentCount - 1 do
  begin
    LComponent := AForm.Components[LIndex];
    if LComponent.Name <> '' then
      ApplyComponent(LComponent, AForm.Name + '.' + LComponent.Name, AEnglish);
  end;
end;

end.
