unit TestEntityDbContract;

interface

uses
  FireDAC.Comp.Client,
  DUnitX.TestFramework;

type
  /// Entegrasyon testleri: HAPPYCORES veritabanına bağlanır, YALNIZCA okur (yordam imzası ve hata
  /// fırlatan yordamlar; hiçbir kayıt yazılmaz). Bağlantı HV_TEST_DB ortam değişkeninden gelir, ör.:
  ///   set HV_TEST_DB=Server=localhost;Database=HAPPYCORES;OSAuthent=Yes
  /// Değişken tanımlı değilse testler "geçti (atlandı)" olarak işaretlenir. Konsolda bu kategoriyi
  /// tümüyle dışarıda bırakmak için: HVTests.exe --exclude:Integration
  [TestFixture]
  [Category('Integration')]
  TEntityDbContractTests = class
  strict private
    FConnection: TFDConnection;
    FSkipReason: string;
    function SkipIfNoDatabase: Boolean;
    function ExpectDbError(const ASchema: string; const AProc: string; const ANames: array of string;
      const AValues: array of Variant; out AMessage: string): Integer;
  public
    [SetupFixture]
    procedure Connect;
    [TearDownFixture]
    procedure Disconnect;
    [Test]
    procedure EveryEntity_HasItsProceduresAndParameters;
    /// K5 (mass assignment): istemcinin entities/save ile yazabildiği alanlar (Crud… giriş parametreleri,
    /// sunucu değerleri hariç) onaylı listeyle (EntityWriteParams.txt) aynı olmalı. Yordama alan eklenince test
    /// düşer; alanın istemciden yazılabilmesi gözden geçirilip liste güncellenir.
    [Test]
    procedure WriteParameters_MatchApprovedList;
    [Test]
    procedure RaiseError_IsMappedToHttpStatusAndCaption;
    [Test]
    procedure RaiseError_OutOfRangeStatus_Becomes400;
    [Test]
    procedure RequireGrant_UnknownUser_Is403;
    [Test]
    procedure RequireGrant_UndefinedForm_Is403;
    [Test]
    procedure RequireGrant_InvalidLevel_Is400;
    /// İ1: önbellekten gelen parametre listesi sunucudan okunanla aynı olmalı ve yordam onunla çalışmalı.
    [Test]
    procedure StoredProcCache_SecondCallMatchesFirst;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  System.Variants,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  Data.DB,
  FireDAC.Stan.Intf,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Stan.Param,
  FireDAC.Stan.Error,
  FireDAC.DApt,
  FireDAC.Phys,
  FireDAC.Phys.MSSQL,
  FireDAC.ConsoleUI.Wait,
  uApiStoredProc,
  uApiErrorMapper,
  uEntityRepository,
  uTestPaths;

const
  C_ENV_TEST_DB      = 'HV_TEST_DB';
  C_DRIVER_ID        = 'MSSQL';
  C_SQL_PROC_ID      = 'SELECT OBJECT_ID(:ProcName, ''P'')';
  C_ENTITY_PATTERN   = '\(Name:\s*''(\w+)'';\s*Schema:';
  C_PARAM_USER_ID    = 'UserId';
  C_PARAM_REQUEST    = 'Request';
  C_APPROVED_FILE    = 'HVTests\Source\Contracts\EntityWriteParams.txt';
  C_COMMENT_PREFIX   = '#';
  // Değerini her zaman sunucunun verdiği parametreler (TEntityRepository.BindParams); onaylı listede yer almaz.
  // FileData: ikili dosya, yalnızca akış ucundan gelir (uEntityRepository.C_PARAM_FILE_DATA).
  C_SERVER_PARAMS: array[0..5] of string = ('UserId', 'UserTerminal', 'Request', 'PasswordHash', 'HashScheme',
    'FileData');
  C_NO_USER          = -1;
  C_FORM_HOTELS      = 10183;
  C_GRANT_READ       = 10444;
  C_TEST_CAPTION     = 99999;   // test verisi; tablodaki bir kayıt değildir
  C_TEST_TEXT        = 'Unit test message';

procedure TEntityDbContractTests.Connect;
var
  LPart: string;
  LSettings: string;
begin
  FConnection := nil;
  LSettings   := GetEnvironmentVariable(C_ENV_TEST_DB);
  if LSettings = '' then
  begin
    FSkipReason := C_ENV_TEST_DB + ' is not set; database tests skipped.';
    // Atlanan testler XML'de "Success" görünür; nedeni konsola da yazılır.
    WriteLn('[Integration] ' + FSkipReason);
    Exit;
  end;
  FConnection := TFDConnection.Create(nil);
  FConnection.LoginPrompt := False;
  FConnection.Params.DriverID := C_DRIVER_ID;
  for LPart in LSettings.Split([';']) do
  begin
    if Trim(LPart) <> '' then
      FConnection.Params.Add(Trim(LPart));
  end;
  FConnection.Params.Values['ApplicationName'] := 'HVTests';
  FConnection.Connected := True;
end;

procedure TEntityDbContractTests.Disconnect;
begin
  FreeAndNil(FConnection);
end;

function TEntityDbContractTests.SkipIfNoDatabase: Boolean;
begin
  Result := FConnection = nil;
  if Result then
    Assert.Pass(FSkipReason);
end;

// Yordamı verilen parametrelerle çalıştırır ve fırlattığı veritabanı hatasının numarasını döndürür;
// hata gelmezse 0.
function TEntityDbContractTests.ExpectDbError(const ASchema: string; const AProc: string;
  const ANames: array of string; const AValues: array of Variant; out AMessage: string): Integer;
var
  LIndex: Integer;
  LProc: TFDStoredProc;
begin
  Result   := 0;
  AMessage := '';
  LProc    := TApiStoredProc.New(FConnection, ASchema, AProc);
  try
    for LIndex := Low(ANames) to High(ANames) do
      TApiStoredProc.Param(LProc, ANames[LIndex]).Value := AValues[LIndex];
    try
      LProc.ExecProc;
    except
      on E: EFDDBEngineException do
      begin
        Result   := E.ErrorCode;
        AMessage := E.Message;
      end;
    end;
  finally
    LProc.Free;
  end;
end;

procedure TEntityDbContractTests.EveryEntity_HasItsProceduresAndParameters;
var
  LErrors: TStringBuilder;
  LFile: string;
  LInfo: TEntityInfo;
  LMatch: TMatch;
  LName: string;
  LNames: TList<string>;

  procedure CheckProc(const AProc: string; const AParams: array of string);
  var
    LParam: string;
    LProc: TFDStoredProc;
  begin
    if AProc = '' then
      Exit;
    // Eksik yordam, parametre istenmedikçe TApiStoredProc'ta hata vermez; varlığı ayrıca sorulur.
    if VarIsNull(FConnection.ExecSQLScalar(C_SQL_PROC_ID, [Format('[%s].[%s]', [LInfo.Schema, AProc])])) then
    begin
      LErrors.AppendFormat('%s: [%s].[%s] does not exist; ', [LName, LInfo.Schema, AProc]);
      Exit;
    end;
    try
      LProc := TApiStoredProc.New(FConnection, LInfo.Schema, AProc);
      try
        for LParam in AParams do
        begin
          if LParam <> '' then
            TApiStoredProc.Param(LProc, LParam);
        end;
      finally
        LProc.Free;
      end;
    except
      on E: Exception do
        LErrors.AppendFormat('%s: [%s].[%s] %s; ', [LName, LInfo.Schema, AProc, E.Message]);
    end;
  end;

begin
  if SkipIfNoDatabase then
    Exit;
  LErrors := TStringBuilder.Create;
  try
    LNames := TList<string>.Create;
    try
      // Tablo listesi (C_ENTITIES) kaynak koddan okunur: yeni eklenen tablo da kendiliğinden denetlenir.
      for LFile in TDirectory.GetFiles(TTestPaths.ApiSourceFolder, '*.pas', TSearchOption.soAllDirectories) do
      begin
        for LMatch in TRegEx.Matches(TFile.ReadAllText(LFile, TEncoding.UTF8), C_ENTITY_PATTERN) do
          LNames.Add(LMatch.Groups[1].Value);
      end;
      Assert.IsTrue(LNames.Count > 20, Format('Only %d entities found in the source.', [LNames.Count]));
      for LName in LNames do
      begin
        if not TEntityRepository.TryFind(LName, LInfo) then
          LErrors.AppendFormat('%s: not found by TEntityRepository.TryFind; ', [LName])
        else
        begin
          CheckProc(LInfo.ListProc, []);
          if LInfo.KeyParam <> '' then
          begin
            CheckProc(LInfo.ItemProc, [LInfo.KeyParam]);
            CheckProc(LInfo.CrudProc, [LInfo.KeyParam, C_PARAM_USER_ID, C_PARAM_REQUEST]);
          end
          else
          begin
            CheckProc(LInfo.ItemProc, []);
            CheckProc(LInfo.CrudProc, [C_PARAM_USER_ID]);
          end;
        end;
      end;
    finally
      LNames.Free;
    end;
    Assert.AreEqual<string>('', LErrors.ToString);
  finally
    LErrors.Free;
  end;
end;

procedure TEntityDbContractTests.RaiseError_IsMappedToHttpStatusAndCaption;
var
  LCaptionID: string;
  LMessage: string;
  LText: string;
begin
  if SkipIfNoDatabase then
    Exit;
  Assert.AreEqual<Integer>(50404, ExpectDbError('system', 'RaiseError', ['HttpStatus', 'CaptionID', 'Message'],
    [404, C_TEST_CAPTION, C_TEST_TEXT], LMessage));
  // Sürücünün gerçek mesaj biçimiyle (öneklerle) API'deki ayrıştırma birlikte denenir.
  TApiErrorMapper.SplitMessage(LMessage, LCaptionID, LText);
  Assert.AreEqual<string>(IntToStr(C_TEST_CAPTION), LCaptionID, LMessage);
  Assert.AreEqual<string>(C_TEST_TEXT, LText, LMessage);
end;

procedure TEntityDbContractTests.RaiseError_OutOfRangeStatus_Becomes400;
var
  LMessage: string;
begin
  if SkipIfNoDatabase then
    Exit;
  Assert.AreEqual<Integer>(50400, ExpectDbError('system', 'RaiseError', ['HttpStatus', 'CaptionID', 'Message'],
    [200, 0, C_TEST_TEXT], LMessage));
end;

procedure TEntityDbContractTests.RequireGrant_UnknownUser_Is403;
var
  LMessage: string;
begin
  if SkipIfNoDatabase then
    Exit;
  Assert.AreEqual<Integer>(50403, ExpectDbError('system', 'RequireGrant', ['UsersID', 'Form', 'Level'],
    [C_NO_USER, C_FORM_HOTELS, C_GRANT_READ], LMessage), LMessage);
end;

procedure TEntityDbContractTests.RequireGrant_UndefinedForm_Is403;
var
  LMessage: string;
begin
  if SkipIfNoDatabase then
    Exit;
  Assert.AreEqual<Integer>(50403, ExpectDbError('system', 'RequireGrant', ['UsersID', 'Form', 'Level'],
    [C_NO_USER, 0, C_GRANT_READ], LMessage), LMessage);
end;

procedure TEntityDbContractTests.RequireGrant_InvalidLevel_Is400;
var
  LMessage: string;
begin
  if SkipIfNoDatabase then
    Exit;
  Assert.AreEqual<Integer>(50400, ExpectDbError('system', 'RequireGrant', ['UsersID', 'Form', 'Level'],
    [C_NO_USER, C_FORM_HOTELS, 10450], LMessage), LMessage);
end;

// Kaynak koddaki C_ENTITIES listelerinden entity adları (EveryEntity_HasItsProceduresAndParameters ile aynı yol).
function SourceEntityNames: TArray<string>;
var
  LFile: string;
  LMatch: TMatch;
  LNames: TList<string>;
begin
  LNames := TList<string>.Create;
  try
    for LFile in TDirectory.GetFiles(TTestPaths.ApiSourceFolder, '*.pas', TSearchOption.soAllDirectories) do
    begin
      for LMatch in TRegEx.Matches(TFile.ReadAllText(LFile, TEncoding.UTF8), C_ENTITY_PATTERN) do
        LNames.Add(LMatch.Groups[1].Value);
    end;
    Result := LNames.ToArray;
  finally
    LNames.Free;
  end;
end;

// Büyük/küçük harf duyarsız, yerel ayardan bağımsız (Türkçe I/i) sıralı liste.
function NewNameList: TStringList;
begin
  Result               := TStringList.Create;
  Result.CaseSensitive := False;
  Result.UseLocale     := False;
  Result.Sorted        := True;
  Result.Duplicates    := dupIgnore;
end;

// AExpected'ta olup AActual'da olmayanları APrefix ile ABuilder'a yazar.
procedure AppendMissing(ABuilder: TStringBuilder; AExpected: TStrings; AActual: TStrings; const APrefix: string);
var
  LName: string;
begin
  for LName in AExpected do
  begin
    if AActual.IndexOf(LName) < 0 then
      ABuilder.Append(' ').Append(APrefix).Append(LName);
  end;
end;

procedure TEntityDbContractTests.WriteParameters_MatchApprovedList;
var
  LActual: TStringList;
  LApproved: TStringList;
  LDiff: TStringBuilder;
  LErrors: TStringBuilder;
  LEntity: string;
  LExpected: TStringList;
  LIndex: Integer;
  LInfo: TEntityInfo;
  LLine: string;
  LName: string;
  LParam: TFDParam;
  LPos: Integer;
  LProc: TFDStoredProc;
begin
  if SkipIfNoDatabase then
    Exit;
  LErrors   := TStringBuilder.Create;
  LApproved := TStringList.Create;
  try
    // Onaylı liste: entity -> virgüllü alanlar
    for LLine in TFile.ReadAllLines(TTestPaths.RepoRoot + C_APPROVED_FILE, TEncoding.UTF8) do
    begin
      LPos := Pos('=', LLine);
      if (Trim(LLine) <> '') and not Trim(LLine).StartsWith(C_COMMENT_PREFIX) and (LPos > 0) then
        // Values[] := '' satırı siler (alanı olmayan entity, ör. notifications=); Add ile eklenir.
        LApproved.Add(LowerCase(Trim(Copy(LLine, 1, LPos - 1))) + '=' + Trim(Copy(LLine, LPos + 1, MaxInt)));
    end;
    for LEntity in SourceEntityNames do
    begin
      if TEntityRepository.TryFind(LEntity, LInfo) and (LInfo.CrudProc <> '') then
      begin
        LActual   := NewNameList;
        LExpected := NewNameList;
        LDiff     := TStringBuilder.Create;
        try
          LProc := TApiStoredProc.New(FConnection, LInfo.Schema, LInfo.CrudProc);
          try
            for LIndex := 0 to LProc.Params.Count - 1 do
            begin
              LParam := LProc.Params[LIndex];
              LName  := LParam.Name;
              if LName.StartsWith('@') then
                LName := LName.Substring(1);
              if (LParam.ParamType in [ptUnknown, ptInput, ptInputOutput]) and
                not MatchText(LName, C_SERVER_PARAMS) and not SameText(LName, LInfo.KeyParam) then
                LActual.Add(LName);
            end;
          finally
            LProc.Free;
          end;
          if LApproved.IndexOfName(LowerCase(LEntity)) < 0 then
            LErrors.AppendFormat('%s: not in %s (add: %s=%s); ', [LEntity, C_APPROVED_FILE, LowerCase(LEntity),
              String.Join(',', LActual.ToStringArray)])
          else
          begin
            LExpected.CommaText := LApproved.Values[LowerCase(LEntity)];
            AppendMissing(LDiff, LActual, LExpected, '+');
            AppendMissing(LDiff, LExpected, LActual, '-');
            if LDiff.Length > 0 then
              LErrors.AppendFormat('%s [%s].[%s]:%s; ', [LEntity, LInfo.Schema, LInfo.CrudProc, LDiff.ToString]);
          end;
        finally
          LDiff.Free;
          LExpected.Free;
          LActual.Free;
        end;
      end;
    end;
    Assert.AreEqual<string>('', LErrors.ToString,
      'Review whether the client may write the new fields, then update ' + C_APPROVED_FILE + '.');
  finally
    LApproved.Free;
    LErrors.Free;
  end;
end;

procedure TEntityDbContractTests.StoredProcCache_SecondCallMatchesFirst;
var
  LCached: TFDStoredProc;
  LFresh: TFDStoredProc;
  LIndex: Integer;
  LMessage: string;
begin
  if SkipIfNoDatabase then
    Exit;
  TApiStoredProc.ClearCache;
  LFresh := TApiStoredProc.New(FConnection, 'system', 'RaiseError');
  try
    Assert.AreEqual(1, TApiStoredProc.CachedCount);
    LCached := TApiStoredProc.New(FConnection, 'system', 'RaiseError');
    try
      Assert.AreEqual(LFresh.Params.Count, LCached.Params.Count);
      for LIndex := 0 to LFresh.Params.Count - 1 do
      begin
        Assert.AreEqual(LFresh.Params[LIndex].Name, LCached.Params[LIndex].Name);
        Assert.AreEqual(Ord(LFresh.Params[LIndex].DataType), Ord(LCached.Params[LIndex].DataType),
          LFresh.Params[LIndex].Name);
        Assert.AreEqual(Ord(LFresh.Params[LIndex].ParamType), Ord(LCached.Params[LIndex].ParamType),
          LFresh.Params[LIndex].Name);
        Assert.AreEqual(LFresh.Params[LIndex].Size, LCached.Params[LIndex].Size, LFresh.Params[LIndex].Name);
      end;
    finally
      LCached.Free;
    end;
  finally
    LFresh.Free;
  end;
  // Önbellekten hazırlanan yordam gerçekten çalışır (ExpectDbError önbellekteki tanımı kullanır).
  Assert.AreEqual<Integer>(50404, ExpectDbError('system', 'RaiseError', ['HttpStatus', 'CaptionID', 'Message'],
    [404, C_TEST_CAPTION, C_TEST_TEXT], LMessage));
end;

initialization
  TDUnitX.RegisterTestFixture(TEntityDbContractTests);

end.
