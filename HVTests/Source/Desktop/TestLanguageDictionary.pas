unit TestLanguageDictionary;

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// Masaüstü Türkçe sözlüğü (HVDesktop\Assets\Lang\tr.json). Veritabanı gerekmez; dosyalar okunur.
  ///  - Kodda TLocalizer.Text('Anahtar', ...) ile kullanılan her anahtarın sözlükte karşılığı olmalı.
  ///  - Sözlükteki her anahtar kodda geçmeli (form bileşeni anahtarları "frm..." TLocalizer.Apply ile
  ///    bileşen adından üretildiği için bu kontrolün dışındadır).
  ///  - Exe'ye gömülen HVLang.res, tr.json'un güncel hâlini taşımalı (sözlük değişince: brcc32 HVLang.rc).
  [TestFixture]
  TLanguageDictionaryTests = class
  strict private
    var
      FKeys: TDictionary<string, string>;
      FSource: string;
      FUsedKeys: TList<string>;
    class function AssetsFolder: string; static;
    class function ResourcePayload(const ABytes: TBytes; const AName: string): TBytes; static;
  public
    [SetupFixture]
    procedure LoadFiles;
    [TearDownFixture]
    procedure FreeFiles;
    [Test]
    procedure UsedKeys_HaveTranslation;
    [Test]
    procedure DictionaryKeys_AreUsed;
    [Test]
    procedure EmbeddedResource_MatchesJson;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  uTestPaths;

const
  C_DESKTOP_FOLDER   = 'HVDesktop';
  C_ASSETS_FOLDER    = 'Assets';
  C_SOURCE_FOLDER    = 'Source';
  C_DICTIONARY_FILE  = 'Lang\tr.json';
  C_RESOURCE_FILE    = 'HVLang.res';
  C_RESOURCE_NAME    = 'HV_I18N_TR';
  C_TEXT_KEY_PATTERN = 'Localizer\.Text\(\s*''([A-Za-z0-9_.]+)''';
  C_COMPONENT_PREFIX = 'frm';
  C_RT_RCDATA        = 10;
  C_NAME_ORDINAL     = $FFFF;

class function TLanguageDictionaryTests.AssetsFolder: string;
begin
  Result := IncludeTrailingPathDelimiter(TTestPaths.RepoRoot + C_DESKTOP_FOLDER + PathDelim + C_ASSETS_FOLDER);
end;

// .res dosyası art arda kayıtlardan oluşur: DataSize, HeaderSize, Type, Name, ... ve 4 bayta hizalı veri.
// Type ve Name ya 0xFFFF + sıra no ya da sıfırla biten UTF-16 metindir.
class function TLanguageDictionaryTests.ResourcePayload(const ABytes: TBytes; const AName: string): TBytes;
var
  LDataSize: Cardinal;
  LHeaderSize: Cardinal;
  LName: string;
  LNameAt: Integer;
  LOffset: Integer;
  LType: Word;
  LWord: Word;
begin
  Result := nil;
  LOffset := 0;
  while (Result = nil) and (LOffset + 16 <= Length(ABytes)) do
  begin
    Move(ABytes[LOffset], LDataSize, SizeOf(LDataSize));
    Move(ABytes[LOffset + 4], LHeaderSize, SizeOf(LHeaderSize));
    Move(ABytes[LOffset + 8], LWord, SizeOf(LWord));
    LType := 0;
    LNameAt := LOffset + 8;
    if LWord = C_NAME_ORDINAL then
    begin
      Move(ABytes[LOffset + 10], LType, SizeOf(LType));
      LNameAt := LOffset + 12;
    end;
    LName := '';
    Move(ABytes[LNameAt], LWord, SizeOf(LWord));
    while (LWord <> 0) and (LWord <> C_NAME_ORDINAL) do
    begin
      LName := LName + Char(LWord);
      Inc(LNameAt, SizeOf(LWord));
      Move(ABytes[LNameAt], LWord, SizeOf(LWord));
    end;
    if (LType = C_RT_RCDATA) and SameText(LName, AName) then
      Result := Copy(ABytes, LOffset + Integer(LHeaderSize), Integer(LDataSize))
    else
      LOffset := (LOffset + Integer(LHeaderSize) + Integer(LDataSize) + 3) and not 3;
  end;
end;

procedure TLanguageDictionaryTests.LoadFiles;
var
  LBuilder: TStringBuilder;
  LFile: string;
  LJson: TJSONValue;
  LMatch: TMatch;
  LPair: TJSONPair;
begin
  FKeys := TDictionary<string, string>.Create;
  FUsedKeys := TList<string>.Create;
  LJson := TJSONObject.ParseJSONValue(TFile.ReadAllText(AssetsFolder + C_DICTIONARY_FILE));
  try
    Assert.IsTrue(LJson is TJSONObject, 'tr.json is not a JSON object');
    for LPair in TJSONObject(LJson) do
      FKeys.AddOrSetValue(LPair.JsonString.Value, LPair.JsonValue.Value);
  finally
    LJson.Free;
  end;
  LBuilder := TStringBuilder.Create;
  try
    for LFile in TDirectory.GetFiles(TTestPaths.RepoRoot + C_DESKTOP_FOLDER + PathDelim + C_SOURCE_FOLDER, '*.pas',
      TSearchOption.soAllDirectories) do
      LBuilder.AppendLine(TFile.ReadAllText(LFile, TEncoding.UTF8));
    FSource := LBuilder.ToString;
  finally
    LBuilder.Free;
  end;
  for LMatch in TRegEx.Matches(FSource, C_TEXT_KEY_PATTERN) do
    if not FUsedKeys.Contains(LMatch.Groups[1].Value) then
      FUsedKeys.Add(LMatch.Groups[1].Value);
end;

procedure TLanguageDictionaryTests.FreeFiles;
begin
  FUsedKeys.Free;
  FKeys.Free;
end;

procedure TLanguageDictionaryTests.UsedKeys_HaveTranslation;
var
  LKey: string;
  LMissing: TStringBuilder;
begin
  Assert.IsTrue(FUsedKeys.Count > 0, 'No TLocalizer.Text keys found in HVDesktop\Source');
  LMissing := TStringBuilder.Create;
  try
    for LKey in FUsedKeys do
      if not FKeys.ContainsKey(LKey) then
        LMissing.Append(' ').Append(LKey);
    Assert.AreEqual('', LMissing.ToString.Trim, 'Keys missing in tr.json');
  finally
    LMissing.Free;
  end;
end;

procedure TLanguageDictionaryTests.DictionaryKeys_AreUsed;
var
  LKey: string;
  LUnused: TStringBuilder;
begin
  LUnused := TStringBuilder.Create;
  try
    for LKey in FKeys.Keys do
      if not LKey.StartsWith(C_COMPONENT_PREFIX) and not FSource.Contains('''' + LKey + '''') then
        LUnused.Append(' ').Append(LKey);
    Assert.AreEqual('', LUnused.ToString.Trim, 'Keys in tr.json that no source file uses');
  finally
    LUnused.Free;
  end;
end;

procedure TLanguageDictionaryTests.EmbeddedResource_MatchesJson;
var
  LExpected: TBytes;
  LPayload: TBytes;
begin
  LExpected := TFile.ReadAllBytes(AssetsFolder + C_DICTIONARY_FILE);
  LPayload := ResourcePayload(TFile.ReadAllBytes(AssetsFolder + C_RESOURCE_FILE), C_RESOURCE_NAME);
  Assert.IsTrue(Length(LPayload) > 0, C_RESOURCE_NAME + ' not found in ' + C_RESOURCE_FILE);
  Assert.IsTrue((Length(LPayload) = Length(LExpected)) and CompareMem(@LPayload[0], @LExpected[0], Length(LExpected)),
    C_RESOURCE_FILE + ' is out of date; run "brcc32 HVLang.rc" in HVDesktop\Assets');
end;

initialization
  TDUnitX.RegisterTestFixture(TLanguageDictionaryTests);

end.
