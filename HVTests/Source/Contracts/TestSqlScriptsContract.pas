unit TestSqlScriptsContract;

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// HVApiServer\Sql script düzeni (11.12.2026). Veritabanı gerekmez; dosyalar okunur.
  ///  - Numaralı script'ler (NNN_*.sql) bir kez ve sırayla çalışır (Tools\RunSql.ps1, [system].[SchemaVersions]).
  ///  - Her modülün büyüttüğü ortak nesneler (EntityFormID, dashboard sayıları) yalnızca R script'lerinde
  ///    (R0nn_*.sql) tanımlıdır ve her seferinde en sonda çalışır. Numaralı script'te yeniden tanımlanırsa eski
  ///    bir script tekrar çalıştığında sonraki modüllerin satırları kaybolur.
  ///  - Aynı nesne iki numaralı script'te tanımlanmaz; bilinen eski tekrarlar C_KNOWN_DUPLICATES listesindedir.
  [TestFixture]
  TSqlScriptsContractTests = class
  strict private
    var
      FNumbered: TList<string>;
      FRepeating: TList<string>;
    class function DefinedObjects(const AFile: string): TArray<string>; static;
  public
    [SetupFixture]
    procedure LoadScripts;
    [TearDownFixture]
    procedure FreeScripts;
    [Test]
    procedure ScriptNumbers_AreUnique;
    [Test]
    procedure SharedObjects_AreDefinedOnlyInRepeatableScripts;
    [Test]
    procedure NumberedScripts_DoNotRedefineObjects;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  uTestPaths;

const
  C_NUMBERED_PATTERN   = '^\d{3}_.+\.sql$';
  C_REPEATING_PATTERN  = '^R\d{3}_.+\.sql$';
  C_DEFINITION_PATTERN = '^\s*CREATE\s+OR\s+ALTER\s+(?:PROCEDURE|FUNCTION|VIEW|TRIGGER)\s+(\[\w+\]\.\[\w+\])';
  C_NUMBER_LENGTH      = 3;

  // Yalnızca R script'lerinde tanımlanabilen nesneler (küçük harf).
  C_SHARED_OBJECTS: array[0..3] of string = (
    '[system].[entityformid]',
    '[system].[getentitytypecounts]',
    '[operation].[getentitytypecounts]',
    '[excursion].[getentitytypecounts]');

  // 11.12.2026'da iki numaralı script'te tanımlı olan nesneler (sonraki script önceki tanımı genişletir).
  // Listeye ekleme yapılmaz: yeni bir değişiklik eski script'teki tanımı günceller ya da nesneyi R script'ine taşır.
  C_KNOWN_DUPLICATES: array[0..13] of string = (
    '[operation].[crudregions]',
    '[operation].[crudroutehotels]',
    '[operation].[crudrouteregions]',
    '[operation].[crudroutesubregions]',
    '[operation].[crudsubregions]',
    '[operation].[getregionslist]',
    '[operation].[getroutehotelsitem]',
    '[operation].[getroutehotelslist]',
    '[operation].[getrouteregionsitem]',
    '[operation].[getrouteregionslist]',
    '[operation].[getroutesubregionsitem]',
    '[operation].[getroutesubregionslist]',
    '[operation].[getsubregionslist]',
    '[workspace].[getunreadsummary]');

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

class function TSqlScriptsContractTests.DefinedObjects(const AFile: string): TArray<string>;
var
  LList: TList<string>;
  LMatch: TMatch;
begin
  LList := TList<string>.Create;
  try
    for LMatch in TRegEx.Matches(TFile.ReadAllText(AFile, TEncoding.UTF8), C_DEFINITION_PATTERN,
      [roIgnoreCase, roMultiLine]) do
      LList.Add(LowerCase(LMatch.Groups[1].Value));
    Result := LList.ToArray;
  finally
    LList.Free;
  end;
end;

procedure TSqlScriptsContractTests.LoadScripts;
var
  LFile: string;
  LFiles: TArray<string>;
  LName: string;
begin
  FNumbered  := TList<string>.Create;
  FRepeating := TList<string>.Create;
  LFiles     := TDirectory.GetFiles(TTestPaths.SqlFolder, '*.sql');
  TArray.Sort<string>(LFiles);
  for LFile in LFiles do
  begin
    LName := TPath.GetFileName(LFile);
    if TRegEx.IsMatch(LName, C_NUMBERED_PATTERN) then
      FNumbered.Add(LFile)
    else if TRegEx.IsMatch(LName, C_REPEATING_PATTERN) then
      FRepeating.Add(LFile);
  end;
end;

procedure TSqlScriptsContractTests.FreeScripts;
begin
  FreeAndNil(FNumbered);
  FreeAndNil(FRepeating);
end;

procedure TSqlScriptsContractTests.ScriptNumbers_AreUnique;
var
  LErrors: TStringBuilder;
  LFile: string;
  LNumber: string;
  LSeen: TDictionary<string, string>;
begin
  Assert.IsTrue(FNumbered.Count > 50, Format('Only %d numbered scripts found', [FNumbered.Count]));
  LErrors := TStringBuilder.Create;
  try
    LSeen := TDictionary<string, string>.Create;
    try
      for LFile in FNumbered do
      begin
        LNumber := Copy(TPath.GetFileName(LFile), 1, C_NUMBER_LENGTH);
        if LSeen.ContainsKey(LNumber) then
          LErrors.AppendFormat('%s and %s; ', [LSeen[LNumber], TPath.GetFileName(LFile)])
        else
          LSeen.Add(LNumber, TPath.GetFileName(LFile));
      end;
    finally
      LSeen.Free;
    end;
    Assert.AreEqual<string>('', LErrors.ToString);
  finally
    LErrors.Free;
  end;
end;

procedure TSqlScriptsContractTests.SharedObjects_AreDefinedOnlyInRepeatableScripts;
var
  LCounts: TDictionary<string, Integer>;
  LCount: Integer;
  LErrors: TStringBuilder;
  LFile: string;
  LObject: string;
begin
  LErrors := TStringBuilder.Create;
  try
    for LFile in FNumbered do
    begin
      for LObject in DefinedObjects(LFile) do
      begin
        if InList(LObject, C_SHARED_OBJECTS) then
          LErrors.AppendFormat('%s is defined in %s (only R scripts may define it); ',
            [LObject, TPath.GetFileName(LFile)]);
      end;
    end;
    LCounts := TDictionary<string, Integer>.Create;
    try
      for LFile in FRepeating do
      begin
        for LObject in DefinedObjects(LFile) do
        begin
          if not LCounts.TryGetValue(LObject, LCount) then
            LCount := 0;
          LCounts.AddOrSetValue(LObject, LCount + 1);
        end;
      end;
      for LObject in C_SHARED_OBJECTS do
      begin
        if not LCounts.TryGetValue(LObject, LCount) then
          LCount := 0;
        if LCount <> 1 then
          LErrors.AppendFormat('%s is defined %d times in R scripts (expected 1); ', [LObject, LCount]);
      end;
    finally
      LCounts.Free;
    end;
    Assert.AreEqual<string>('', LErrors.ToString);
  finally
    LErrors.Free;
  end;
end;

procedure TSqlScriptsContractTests.NumberedScripts_DoNotRedefineObjects;
var
  LErrors: TStringBuilder;
  LFile: string;
  LFirst: TDictionary<string, string>;
  LObject: string;
begin
  LErrors := TStringBuilder.Create;
  try
    LFirst := TDictionary<string, string>.Create;
    try
      for LFile in FNumbered do
      begin
        for LObject in DefinedObjects(LFile) do
        begin
          if not LFirst.ContainsKey(LObject) then
            LFirst.Add(LObject, TPath.GetFileName(LFile))
          else if (LFirst[LObject] <> TPath.GetFileName(LFile)) and not InList(LObject, C_KNOWN_DUPLICATES) then
            LErrors.AppendFormat('%s: %s and %s; ', [LObject, LFirst[LObject], TPath.GetFileName(LFile)]);
        end;
      end;
    finally
      LFirst.Free;
    end;
    Assert.AreEqual<string>('', LErrors.ToString);
  finally
    LErrors.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TSqlScriptsContractTests);

end.
