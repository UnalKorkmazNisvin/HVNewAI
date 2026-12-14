unit TestScreenDefsContract;

interface

uses
  FireDAC.Comp.Client,
  DUnitX.TestFramework;

type
  /// Ö3: ekran tanımlarının tek kaynağı veritabanıdır ([system].[Screen*], Sql\072). Masaüstü 2. aşamaya kadar
  /// kendi Delphi sabitlerini (uFormPages.C_PAGES, uEntityDefs, uEntityLookups) kullandığı için bu testler ikisinin
  /// aynı kaldığını denetler: birinde yapılan değişiklik diğerine de yapılmalıdır. Veritabanı [system].[GetScreenDefs]
  /// ile okunur (yalnızca okur). Bağlantı HV_TEST_DB ortam değişkeninden gelir (bkz. TestEntityDbContract).
  [TestFixture]
  [Category('Integration')]
  TScreenDefsContractTests = class
  strict private
    FConnection: TFDConnection;
    FSkipReason: string;
    function SkipIfNoDatabase: Boolean;
  public
    [SetupFixture]
    procedure Connect;
    [TearDownFixture]
    procedure Disconnect;
    /// C_PAGES = [system].[ScreenPages]
    [Test]
    procedure Pages_MatchDatabase;
    /// Temel tanımlar (TryTableDef) ve ekranların alt tanımları (ApplyTypeRules sonrası) = [system].[ScreenDefs]
    /// + ScreenColumns + ScreenFilterOptions
    [Test]
    procedure ListScreens_MatchDatabase;
    /// TEntityLookups = [system].[ScreenLookups]
    [Test]
    procedure Lookups_MatchDatabase;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Data.DB,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  FireDAC.Phys,
  FireDAC.Phys.MSSQL,
  FireDAC.ConsoleUI.Wait,
  uApiStoredProc,
  uEntityDefs,
  uEntityLookups,
  uFormPages,
  uLocalizer;

const
  C_ENV_TEST_DB   = 'HV_TEST_DB';
  C_DRIVER_ID     = 'MSSQL';
  C_SCHEMA        = 'system';
  C_PROC          = 'GetScreenDefs';
  C_PARAM_USER_ID = 'UserId';
  C_TEST_USER     = 1;   // yordam yalnızca > 0 olmasını ister; kullanıcı kaydı aranmaz
  C_SEP           = '|';
  C_KEY_FORMAT    = '%s|%d';

type
  /// Yordamın sonuç kümeleri metin olarak: ekran listesi, tanımlar (anahtar -> metin), bağlantılar.
  TDbScreens = record
    Pages: TStringList;
    Defs: TDictionary<string, string>;
    Lookups: TStringList;
  end;

function NewSortedList: TStringList;
begin
  Result               := TStringList.Create;
  Result.CaseSensitive := False;
  Result.UseLocale     := False;
  Result.Sorted        := True;
  Result.Duplicates    := dupAccept;
end;

function B(AValue: Boolean): string;
begin
  Result := IntToStr(Ord(AValue));
end;

function PageText(AFormID: Integer; const AEntity: string; ARecordType: Integer): string;
begin
  Result := Format('%d|%s|%d', [AFormID, LowerCase(AEntity), ARecordType]);
end;

function LookupText(const AEntity, AField: string; ARecordType: Integer; const ATargetEntity: string;
  ATargetType: Integer; const AFilterField: string; AFilterValue: Integer; const ALabelSets: string): string;
begin
  Result := Format('%s|%s|%d|%s|%d|%s|%d|%s', [LowerCase(AEntity), AField, ARecordType, LowerCase(ATargetEntity),
    ATargetType, AFilterField, AFilterValue, ALabelSets]);
end;

// Tanımın karşılaştırılan bütün alanları tek satırda. Yan liste başlığı ekranda çevrilmiş metindir; veritabanı
// tarafı aynı çeviriyi (TLocalizer.Caption(SideCaptionID, SideTitle)) kullanır.
function DefText(const ADef: TEntityDef): string;
var
  LColumn: TEntityColumn;
  LIndex: Integer;
  LText: TStringBuilder;
begin
  LText := TStringBuilder.Create;
  try
    LText.Append(ADef.Title).Append(C_SEP).Append(ADef.FormID).Append(C_SEP).Append(ADef.KeyField).Append(C_SEP)
      .Append(ADef.TypeFilter).Append(C_SEP).Append(B(ADef.HasLanguage)).Append(B(ADef.HasSubTypes))
      .Append(B(ADef.ServerOrder));
    LText.Append('|side=').Append(LowerCase(ADef.Side.Entity)).Append(',').Append(ADef.Side.Title).Append(',')
      .Append(ADef.Side.TypeField).Append(',').Append(ADef.Side.TypeValue).Append(',').Append(ADef.Side.KeyField)
      .Append(',').Append(ADef.Side.FilterField).Append(',').Append(B(ADef.Side.Flat));
    LText.Append('|filter=').Append(ADef.ListFilter.Field).Append(',').Append(ADef.ListFilter.CaptionID).Append(',')
      .Append(ADef.ListFilter.Title).Append(',').Append(ADef.ListFilter.LabelSet).Append(',')
      .Append(LowerCase(ADef.ListFilter.Entity)).Append(',').Append(ADef.ListFilter.EntityType).Append(',')
      .Append(ADef.ListFilter.DefaultValue).Append(',').Append(B(ADef.ListFilter.ApplyToSide));
    LText.Append('|columns=');
    for LColumn in ADef.Columns do
      LText.AppendFormat('%s:%s:%d:%d;', [LColumn.FieldName, LColumn.Title, LColumn.Width, LColumn.CaptionID]);
    LText.Append('|options=');
    for LIndex := 0 to High(ADef.ListFilter.Values) do
      LText.AppendFormat('%d:%d:%s;', [ADef.ListFilter.Values[LIndex], ADef.ListFilter.Captions[LIndex],
        ADef.ListFilter.Texts[LIndex]]);
    Result := LText.ToString;
  finally
    LText.Free;
  end;
end;

function ReadDatabase(AConnection: TFDConnection): TDbScreens;
var
  LColumns: TDictionary<string, string>;
  LDef: TEntityDef;
  LKey: string;
  LOptions: TDictionary<string, string>;
  LProc: TFDStoredProc;
  LText: string;

  function RowKey: string;
  begin
    Result := Format(C_KEY_FORMAT, [LowerCase(LProc.FieldByName('Entity').AsString),
      LProc.FieldByName('TypeValue').AsInteger]);
  end;

  procedure AddText(ATarget: TDictionary<string, string>; const AValue: string);
  var
    LOld: string;
  begin
    if not ATarget.TryGetValue(RowKey, LOld) then
      LOld := '';
    ATarget.AddOrSetValue(RowKey, LOld + AValue);
  end;

  function Str(const AName: string): string;
  begin
    Result := LProc.FieldByName(AName).AsString;
  end;

  function Int(const AName: string): Integer;
  begin
    Result := LProc.FieldByName(AName).AsInteger;
  end;

begin
  Result.Pages   := NewSortedList;
  Result.Defs    := TDictionary<string, string>.Create;
  Result.Lookups := NewSortedList;
  LColumns := TDictionary<string, string>.Create;
  LOptions := TDictionary<string, string>.Create;
  try
    LProc := TApiStoredProc.New(AConnection, C_SCHEMA, C_PROC);
    try
      TApiStoredProc.Param(LProc, C_PARAM_USER_ID).Value := C_TEST_USER;
      LProc.Open;
      while not LProc.Eof do
      begin
        Result.Pages.Add(PageText(Int('FormID'), Str('Entity'), Int('RecordType')));
        LProc.Next;
      end;
      // Tanımlar: DefText ile aynı biçim; sütun ve seçenekler sonraki kümelerden eklenir.
      LProc.NextRecordSet;
      while not LProc.Eof do
      begin
        LDef                         := Default(TEntityDef);
        LDef.Title                   := Str('Title');
        LDef.FormID                  := Int('FormID');
        LDef.KeyField                := Str('KeyField');
        LDef.TypeFilter              := Str('TypeFilter');
        LDef.HasLanguage             := Int('HasLanguage') <> 0;
        LDef.HasSubTypes             := Int('HasSubTypes') <> 0;
        LDef.ServerOrder             := Int('ServerOrder') <> 0;
        LDef.Side.Entity             := Str('SideEntity');
        if LDef.Side.Entity <> '' then
          LDef.Side.Title            := TLocalizer.Caption(Int('SideCaptionID'), Str('SideTitle'));
        LDef.Side.TypeField          := Str('SideTypeField');
        LDef.Side.TypeValue          := Int('SideTypeValue');
        LDef.Side.KeyField           := Str('SideKeyField');
        LDef.Side.FilterField        := Str('SideFilterField');
        LDef.Side.Flat               := Int('SideFlat') <> 0;
        LDef.ListFilter.Field        := Str('FilterField');
        LDef.ListFilter.CaptionID    := Int('FilterCaptionID');
        LDef.ListFilter.Title        := Str('FilterTitle');
        LDef.ListFilter.LabelSet     := Str('FilterLabelSet');
        LDef.ListFilter.Entity       := Str('FilterEntity');
        LDef.ListFilter.EntityType   := Int('FilterEntityType');
        LDef.ListFilter.DefaultValue := Int('FilterDefault');
        LDef.ListFilter.ApplyToSide  := Int('FilterApplyToSide') <> 0;
        LText := DefText(LDef);
        // Sütun ve seçenek bölümleri boş yazıldı; sonda doldurulur.
        Result.Defs.AddOrSetValue(RowKey, Copy(LText, 1, Pos('|columns=', LText) - 1));
        LProc.Next;
      end;
      LProc.NextRecordSet;
      while not LProc.Eof do
      begin
        AddText(LColumns, Format('%s:%s:%d:%d;', [Str('FieldName'), Str('Title'), Int('Width'), Int('CaptionID')]));
        LProc.Next;
      end;
      LProc.NextRecordSet;
      while not LProc.Eof do
      begin
        AddText(LOptions, Format('%d:%d:%s;', [Int('Value'), Int('CaptionID'), Str('Text')]));
        LProc.Next;
      end;
      LProc.NextRecordSet;
      while LProc.Active and not LProc.Eof do
      begin
        Result.Lookups.Add(LookupText(Str('Entity'), Str('Field'), Int('RecordType'), Str('TargetEntity'),
          Int('TargetType'), Str('FilterField'), Int('FilterValue'), Str('LabelSets')));
        LProc.Next;
      end;
    finally
      LProc.Free;
    end;
    for LKey in Result.Defs.Keys.ToArray do
    begin
      if not LColumns.TryGetValue(LKey, LText) then
        LText := '';
      Result.Defs[LKey] := Result.Defs[LKey] + '|columns=' + LText;
      if not LOptions.TryGetValue(LKey, LText) then
        LText := '';
      Result.Defs[LKey] := Result.Defs[LKey] + '|options=' + LText;
    end;
  finally
    LOptions.Free;
    LColumns.Free;
  end;
end;

procedure FreeDatabase(var AScreens: TDbScreens);
begin
  FreeAndNil(AScreens.Pages);
  FreeAndNil(AScreens.Defs);
  FreeAndNil(AScreens.Lookups);
end;

// İki sıralı listenin farkı: '+' yalnızca ADelphi'de, '-' yalnızca ADatabase'de.
function ListDiff(ADelphi: TStringList; ADatabase: TStringList): string;
var
  LLine: string;
  LText: TStringBuilder;
begin
  LText := TStringBuilder.Create;
  try
    for LLine in ADelphi do
      if ADatabase.IndexOf(LLine) < 0 then
        LText.Append(' +').Append(LLine);
    for LLine in ADatabase do
      if ADelphi.IndexOf(LLine) < 0 then
        LText.Append(' -').Append(LLine);
    Result := LText.ToString;
  finally
    LText.Free;
  end;
end;

procedure TScreenDefsContractTests.Connect;
var
  LPart: string;
  LSettings: string;
begin
  FConnection := nil;
  LSettings   := GetEnvironmentVariable(C_ENV_TEST_DB);
  if LSettings = '' then
  begin
    FSkipReason := C_ENV_TEST_DB + ' is not set; database tests skipped.';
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

procedure TScreenDefsContractTests.Disconnect;
begin
  FreeAndNil(FConnection);
end;

function TScreenDefsContractTests.SkipIfNoDatabase: Boolean;
begin
  Result := FConnection = nil;
  if Result then
    Assert.Pass(FSkipReason);
end;

procedure TScreenDefsContractTests.Pages_MatchDatabase;
var
  LDb: TDbScreens;
  LDelphi: TStringList;
  LPage: TFormPage;
begin
  if SkipIfNoDatabase then
    Exit;
  LDb     := ReadDatabase(FConnection);
  LDelphi := NewSortedList;
  try
    for LPage in TFormPages.Pages do
      LDelphi.Add(PageText(LPage.FormID, LPage.Entity, LPage.RecordType));
    Assert.AreEqual<string>('', ListDiff(LDelphi, LDb.Pages),
      'uFormPages.C_PAGES (+) and [system].[ScreenPages] (-) differ; update both.');
  finally
    LDelphi.Free;
    FreeDatabase(LDb);
  end;
end;

procedure TScreenDefsContractTests.ListScreens_MatchDatabase;
var
  LChecked: TStringList;
  LDb: TDbScreens;
  LDbText: string;
  LDef: TEntityDef;
  LErrors: TStringBuilder;
  LKey: string;
  LPage: TFormPage;

  procedure Compare(const AKey: string; const ADelphiText: string; const ADbText: string);
  begin
    if ADelphiText <> ADbText then
      LErrors.AppendFormat('%s: Delphi=[%s] Database=[%s]; ', [AKey, ADelphiText, ADbText]);
  end;

begin
  if SkipIfNoDatabase then
    Exit;
  LDb      := ReadDatabase(FConnection);
  LErrors  := TStringBuilder.Create;
  LChecked := NewSortedList;
  try
    // Temel tanımlar: veritabanındaki her (tablo, 0) satırı TryTableDef ile aynı olmalı.
    for LKey in LDb.Defs.Keys do
    begin
      if not LKey.EndsWith(C_SEP + '0') then
        Continue;
      if TEntityDefs.TryTableDef(Copy(LKey, 1, Length(LKey) - 2), LDef) then
        Compare(LKey, DefText(LDef), LDb.Defs[LKey])
      else
        LErrors.AppendFormat('%s: not in uEntityDefs; ', [LKey]);
    end;
    // Ekranlar: masaüstünün açtığı biçimde (TypeValue + ApplyTypeRules); veritabanında alt tanım satırı yoksa
    // temel satır geçerlidir.
    for LPage in TFormPages.Pages do
    begin
      if not TEntityDefs.TryTableDef(LPage.Entity, LDef) then
        Continue;
      LKey := Format(C_KEY_FORMAT, [LowerCase(LPage.Entity), 0]);
      if not LDb.Defs.ContainsKey(LKey) then
      begin
        LErrors.AppendFormat('%s: missing in [system].[ScreenDefs]; ', [LKey]);
        Continue;
      end;
      if LPage.RecordType <= 0 then
        Continue;
      LDef.TypeValue := LPage.RecordType;
      TEntityDefs.ApplyTypeRules(LDef);
      LKey := Format(C_KEY_FORMAT, [LowerCase(LPage.Entity), LPage.RecordType]);
      LChecked.Add(LKey);
      if not LDb.Defs.TryGetValue(LKey, LDbText) then
        LDbText := LDb.Defs[Format(C_KEY_FORMAT, [LowerCase(LPage.Entity), 0])];
      Compare(LKey, DefText(LDef), LDbText);
    end;
    // Hiçbir ekranın kullanmadığı alt tanım satırı
    for LKey in LDb.Defs.Keys do
    begin
      if not LKey.EndsWith(C_SEP + '0') and (LChecked.IndexOf(LKey) < 0) then
        LErrors.AppendFormat('%s: no page in uFormPages.C_PAGES; ', [LKey]);
    end;
    Assert.AreEqual<string>('', LErrors.ToString,
      'uEntityDefs and [system].[ScreenDefs] / [ScreenColumns] / [ScreenFilterOptions] differ; update both.');
  finally
    LChecked.Free;
    LErrors.Free;
    FreeDatabase(LDb);
  end;
end;

procedure TScreenDefsContractTests.Lookups_MatchDatabase;
var
  LDb: TDbScreens;
  LDelphi: TStringList;
  LLookup: TEntityLookup;
begin
  if SkipIfNoDatabase then
    Exit;
  LDb     := ReadDatabase(FConnection);
  LDelphi := NewSortedList;
  try
    for LLookup in TEntityLookups.All do
      LDelphi.Add(LookupText(LLookup.Entity, LLookup.Field, LLookup.RecordType, LLookup.TargetEntity,
        LLookup.TargetType, LLookup.FilterField, LLookup.FilterValue, LLookup.LabelSets));
    Assert.AreEqual<string>('', ListDiff(LDelphi, LDb.Lookups),
      'uEntityLookups (+) and [system].[ScreenLookups] (-) differ; update both.');
  finally
    LDelphi.Free;
    FreeDatabase(LDb);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TScreenDefsContractTests);

end.
