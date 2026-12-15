unit TestFormPagesContract;

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// Ekran listesi (form kayıtlarının Details.screen'i, Sql\075; masaüstü TFormPages ile okur) ile sunucunun yetki eşlemesi
  /// ([system].[EntityFormID] içindeki VALUES listesi) tutarlı mı? Kural (HV-Gelistirme-Kurallari.md):
  /// yeni ekran iki listeye birlikte eklenir; biri unutulursa ekran açılır ama kaydetmez (ya da tersi).
  /// Sunucu listesi, fonksiyonu tanımlayan tek script'ten okunur (Sql\R001_system_entityformid.sql). Veritabanı
  /// gerekmez; script çalıştırılmadıysa SQL kabul testi (HVTests\Sql) farkı yakalar.
  [TestFixture]
  TFormPagesContractTests = class
  strict private
    type
      TServerRow = record
        Entity: string;
        RecordType: Integer;
        FormID: Integer;
      end;
    var
      FRows: TList<TServerRow>;
      FScriptName: string;
    function Resolve(const AEntity: string; ARecordType: Integer): Integer;
    /// Ekran listesi veritabanından gelir (uTestScreenDefs); HV_TEST_DB yoksa test atlanır.
    function SkipIfNoPages: Boolean;
  public
    [SetupFixture]
    procedure LoadServerMapping;
    [TearDownFixture]
    procedure FreeServerMapping;
    [Test]
    procedure ServerScript_IsFoundAndParsed;
    [Test]
    procedure ServerRows_AreUnique;
    [Test]
    procedure ClientPages_HaveUniqueFormIDs;
    [Test]
    procedure EveryClientPage_HasSameFormOnServer;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  uFormPages,
  uTestPaths,
  uTestScreenDefs;

const
  C_FUNCTION_MARKER = 'AS V ([Entity], [Type], [FormID])';
  C_ROW_PATTERN     = '\(\s*''(\w+)''\s*,\s*(-?\d+)\s*,\s*(-?\d+)\s*\)';
  C_VALUES_MARKER   = '(VALUES';
  C_ENTITY_PERSONS  = 'persons';
  /// Yazması yalnızca tam yetkili profile açık ekranlar (yordamlar RequireGrant @UserId, 0, ... çağırır;
  /// Sql\073): [system].[EntityFormID] satırları yoktur, form numarası yalnızca menü ve başlık içindir.
  C_FULL_AUTHORITY_ENTITIES: array[0..1] of string = ('screendefs', 'screenlookups');

type
  /// İstemcideki kişi ekranları (fPersonEdit C_VIEW_*) görünüm numarasıyla açılır; sunucu yetkiyi kişinin
  /// türüyle (OperationPersons seti) arar. Görünüm -> türler eşlemesi burada sabittir.
  TPersonView = record
    View: Integer;
    Types: TArray<Integer>;
  end;

function PersonViews: TArray<TPersonView>;
begin
  SetLength(Result, 3);
  Result[0].View  := 1;   // Guides: Tour Guide, Hotel Guide
  Result[0].Types := [10345, 10346];
  Result[1].View  := 2;   // Transferists
  Result[1].Types := [10347];
  Result[2].View  := 3;   // Drivers
  Result[2].Types := [10348];
end;

procedure TFormPagesContractTests.LoadServerMapping;
var
  LFile: string;
  LFiles: TArray<string>;
  LMatch: TMatch;
  LRow: TServerRow;
  LStart: Integer;
  LStop: Integer;
  LText: string;
begin
  FRows       := TList<TServerRow>.Create;
  FScriptName := '';
  LFiles      := TDirectory.GetFiles(TTestPaths.SqlFolder, '*.sql');
  TArray.Sort<string>(LFiles);
  // En yüksek numaralı tanım geçerlidir (script'ler numara sırasıyla çalışır).
  for LFile in LFiles do
  begin
    if TFile.ReadAllText(LFile, TEncoding.UTF8).Contains(C_FUNCTION_MARKER) then
      FScriptName := LFile;
  end;
  if FScriptName = '' then
    Exit;
  LText  := TFile.ReadAllText(FScriptName, TEncoding.UTF8);
  LStart := LText.IndexOf(C_VALUES_MARKER);
  LStop  := LText.IndexOf(C_FUNCTION_MARKER);
  if (LStart < 0) or (LStop < LStart) then
    Exit;
  for LMatch in TRegEx.Matches(LText.Substring(LStart, LStop - LStart), C_ROW_PATTERN) do
  begin
    LRow.Entity     := LMatch.Groups[1].Value;
    LRow.RecordType := StrToInt(LMatch.Groups[2].Value);
    LRow.FormID     := StrToInt(LMatch.Groups[3].Value);
    FRows.Add(LRow);
  end;
end;

procedure TFormPagesContractTests.FreeServerMapping;
begin
  FreeAndNil(FRows);
end;

// [system].[EntityFormID] kuralı: türün kendi satırı, yoksa tablonun Type = 0 satırı, o da yoksa 0.
function TFormPagesContractTests.Resolve(const AEntity: string; ARecordType: Integer): Integer;
var
  LGeneral: Integer;
  LRow: TServerRow;
begin
  Result   := 0;
  LGeneral := 0;
  for LRow in FRows do
  begin
    if SameText(LRow.Entity, AEntity) and (LRow.RecordType = ARecordType) then
      Result := LRow.FormID
    else if SameText(LRow.Entity, AEntity) and (LRow.RecordType = 0) then
      LGeneral := LRow.FormID;
  end;
  if Result = 0 then
    Result := LGeneral;
end;

function TFormPagesContractTests.SkipIfNoPages: Boolean;
var
  LReason: string;
begin
  Result := not TTestScreenDefs.TryLoad(LReason);
  if Result then
    Assert.Pass(LReason);
end;

procedure TFormPagesContractTests.ServerScript_IsFoundAndParsed;
begin
  Assert.IsTrue(FScriptName <> '', 'No script defines [system].[EntityFormID] with a VALUES list.');
  Assert.IsTrue(FRows.Count > 50, Format('Only %d rows parsed from %s', [FRows.Count, FScriptName]));
end;

procedure TFormPagesContractTests.ServerRows_AreUnique;
var
  LErrors: TStringBuilder;
  LKeys: TDictionary<string, Integer>;
  LKey: string;
  LRow: TServerRow;
begin
  LErrors := TStringBuilder.Create;
  try
    LKeys := TDictionary<string, Integer>.Create;
    try
      for LRow in FRows do
      begin
        LKey := LowerCase(LRow.Entity) + '/' + IntToStr(LRow.RecordType);
        if LKeys.ContainsKey(LKey) then
          LErrors.AppendFormat('(%s, %d) appears twice; ', [LRow.Entity, LRow.RecordType])
        else
          LKeys.Add(LKey, LRow.FormID);
      end;
    finally
      LKeys.Free;
    end;
    Assert.AreEqual<string>('', LErrors.ToString);
  finally
    LErrors.Free;
  end;
end;

procedure TFormPagesContractTests.ClientPages_HaveUniqueFormIDs;
var
  LErrors: TStringBuilder;
  LPage: TFormPage;
  LSeen: TDictionary<Integer, string>;
begin
  if SkipIfNoPages then
    Exit;
  LErrors := TStringBuilder.Create;
  try
    LSeen := TDictionary<Integer, string>.Create;
    try
      for LPage in TFormPages.Pages do
      begin
        if LSeen.ContainsKey(LPage.FormID) then
          LErrors.AppendFormat('FormID %d used by %s and %s/%d; ',
            [LPage.FormID, LSeen[LPage.FormID], LPage.Entity, LPage.RecordType])
        else
          LSeen.Add(LPage.FormID, LPage.Entity + '/' + IntToStr(LPage.RecordType));
      end;
    finally
      LSeen.Free;
    end;
    Assert.AreEqual<string>('', LErrors.ToString);
  finally
    LErrors.Free;
  end;
end;

procedure TFormPagesContractTests.EveryClientPage_HasSameFormOnServer;
var
  LErrors: TStringBuilder;
  LFound: Boolean;
  LPage: TFormPage;
  LServerForm: Integer;
  LType: Integer;
  LView: TPersonView;
begin
  if SkipIfNoPages then
    Exit;
  LErrors := TStringBuilder.Create;
  try
    for LPage in TFormPages.Pages do
    begin
      if SameText(LPage.Entity, C_ENTITY_PERSONS) then
      begin
        LFound := False;
        for LView in PersonViews do
        begin
          if LView.View = LPage.RecordType then
          begin
            LFound := True;
            for LType in LView.Types do
            begin
              LServerForm := Resolve(LPage.Entity, LType);
              if LServerForm <> LPage.FormID then
                LErrors.AppendFormat('persons view %d type %d: client %d, server %d; ',
                  [LPage.RecordType, LType, LPage.FormID, LServerForm]);
            end;
          end;
        end;
        if not LFound then
          LErrors.AppendFormat('persons view %d has no type mapping in the test; ', [LPage.RecordType]);
      end
      else if MatchText(LPage.Entity, C_FULL_AUTHORITY_ENTITIES) then
        Continue
      else
      begin
        LServerForm := Resolve(LPage.Entity, LPage.RecordType);
        if LServerForm <> LPage.FormID then
          LErrors.AppendFormat('%s/%d: client %d, server %d; ',
            [LPage.Entity, LPage.RecordType, LPage.FormID, LServerForm]);
      end;
    end;
    Assert.AreEqual<string>('', LErrors.ToString, 'Script: ' + FScriptName);
  finally
    LErrors.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TFormPagesContractTests);

end.
