unit uScreenDefs;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  uApiClient,
  uEntityDefs,
  uEntityLookups,
  uFormPages;

type
  /// Ekran tanımları: sunucudaki [system].[Screen*] tablolarının (GET v1/meta/screens) bellekteki kopyası.
  /// Masaüstü, web ve mobil istemci aynı tanımları okur (Ö3). Oturum açılınca bir kez yüklenir (TfrmMain);
  /// TFormPages, TEntityDefs ve TEntityLookups buradan okur, kendi sabitleri yoktur.
  ///   TScreenDefs.Load(FClient);                       // açılışta
  ///   if TScreenDefs.TryDef('hotels', 0, LDef) then ... // genelde TEntityDefs.TryTableDef kullanılır
  /// Tanımlar kullanıcıya göre değişmez; dil değişince yeniden yüklemek gerekmez (yan liste başlığı her
  /// TryDef çağrısında kullanıcının dilinde üretilir).
  TScreenDefs = class
  strict private
    class var FDefs: TDictionary<string, TEntityDef>;
    class var FSideCaptions: TDictionary<string, Integer>;
    class var FPages: TArray<TFormPage>;
    class var FLookups: TArray<TEntityLookup>;
    class function Key(const AEntity: string; ATypeValue: Integer): string; static;
  public
    class constructor Create;
    class destructor Destroy;
    /// Tanımları sunucudan okur; günlüğe yazılacak özeti döndürür. Hata olursa eldeki tanımlar korunur.
    class function Load(AClient: THVApiClient): string; static;
    /// GET v1/meta/screens yanıtını yükler (test ve Load için). Yanıt geçersizse EScreenDefs fırlatır.
    class procedure LoadFromJson(const AJson: string); static;
    class procedure Clear; static;
    /// (AEntity, ATypeValue) tanımı. ATypeValue = 0 tablonun temel tanımıdır; alt tanım satırı yoksa False.
    class function TryDef(const AEntity: string; ATypeValue: Integer; out ADef: TEntityDef): Boolean; static;
    class function Pages: TArray<TFormPage>; static;
    class function Lookups: TArray<TEntityLookup>; static;
    class function DefCount: Integer; static;
  end;

  EScreenDefs = class(Exception);

implementation

uses
  System.JSON,
  uLocalizer;

const
  C_KEY_FORMAT = '%s|%d';

class constructor TScreenDefs.Create;
begin
  FDefs         := TDictionary<string, TEntityDef>.Create;
  FSideCaptions := TDictionary<string, Integer>.Create;
end;

class destructor TScreenDefs.Destroy;
begin
  FSideCaptions.Free;
  FDefs.Free;
end;

class function TScreenDefs.Key(const AEntity: string; ATypeValue: Integer): string;
begin
  Result := Format(C_KEY_FORMAT, [LowerCase(AEntity), ATypeValue]);
end;

class function TScreenDefs.Load(AClient: THVApiClient): string;
begin
  LoadFromJson(AClient.GetScreenDefs);
  Result := Format('Screens: %d page(s), %d definition(s), %d lookup(s)', [Length(FPages), FDefs.Count,
    Length(FLookups)]);
end;

class procedure TScreenDefs.LoadFromJson(const AJson: string);
var
  LColumn: TEntityColumn;
  LDef: TEntityDef;
  LDefs: TDictionary<string, TEntityDef>;
  LFilter: TJSONObject;
  LItem: TJSONValue;
  LLookup: TEntityLookup;
  LLookups: TArray<TEntityLookup>;
  LObject: TJSONObject;
  LOption: TJSONValue;
  LPage: TFormPage;
  LPages: TArray<TFormPage>;
  LRoot: TJSONValue;
  LSide: TJSONObject;
  LSideCaptions: TDictionary<string, Integer>;
  LValue: TJSONValue;

  function ArrayOf(AParent: TJSONObject; const AName: string): TJSONArray;
  var
    LFound: TJSONValue;
  begin
    LFound := AParent.GetValue(AName);
    if LFound is TJSONArray then
      Result := TJSONArray(LFound)
    else
      Result := nil;
  end;

begin
  LRoot := TJSONObject.ParseJSONValue(AJson);
  if not (LRoot is TJSONObject) or (ArrayOf(TJSONObject(LRoot), 'screens') = nil) then
  begin
    LRoot.Free;
    raise EScreenDefs.Create('Invalid screen definitions response');
  end;
  LDefs         := TDictionary<string, TEntityDef>.Create;
  LSideCaptions := TDictionary<string, Integer>.Create;
  try
    LPages := nil;
    if ArrayOf(TJSONObject(LRoot), 'pages') <> nil then
      for LItem in ArrayOf(TJSONObject(LRoot), 'pages') do
      begin
        LPage.FormID     := LItem.GetValue<Integer>('formId', 0);
        LPage.Entity     := LItem.GetValue<string>('entity', '');
        LPage.RecordType := LItem.GetValue<Integer>('recordType', 0);
        LPages := LPages + [LPage];
      end;
    for LItem in ArrayOf(TJSONObject(LRoot), 'screens') do
    begin
      LObject          := LItem as TJSONObject;
      LDef             := Default(TEntityDef);
      LDef.Name        := LObject.GetValue<string>('entity', '');
      LDef.TypeValue   := LObject.GetValue<Integer>('typeValue', 0);
      LDef.Title       := LObject.GetValue<string>('title', '');
      LDef.FormID      := LObject.GetValue<Integer>('formId', 0);
      LDef.KeyField    := LObject.GetValue<string>('keyField', '');
      LDef.TypeFilter  := LObject.GetValue<string>('typeFilter', '');
      LDef.HasLanguage := LObject.GetValue<Boolean>('hasLanguage', False);
      LDef.HasSubTypes := LObject.GetValue<Boolean>('hasSubTypes', False);
      LDef.ServerOrder := LObject.GetValue<Boolean>('serverOrder', False);
      if ArrayOf(LObject, 'columns') <> nil then
        for LValue in ArrayOf(LObject, 'columns') do
        begin
          LColumn.FieldName := LValue.GetValue<string>('fieldName', '');
          LColumn.Title     := LValue.GetValue<string>('title', '');
          LColumn.Width     := LValue.GetValue<Integer>('width', 0);
          LColumn.CaptionID := LValue.GetValue<Integer>('captionId', 0);
          LDef.Columns := LDef.Columns + [LColumn];
        end;
      LSide := LObject.GetValue('side') as TJSONObject;
      if LSide <> nil then
      begin
        LDef.Side.Entity      := LSide.GetValue<string>('entity', '');
        LDef.Side.Title       := LSide.GetValue<string>('title', '');
        LDef.Side.TypeField   := LSide.GetValue<string>('typeField', '');
        LDef.Side.TypeValue   := LSide.GetValue<Integer>('typeValue', 0);
        LDef.Side.KeyField    := LSide.GetValue<string>('keyField', '');
        LDef.Side.FilterField := LSide.GetValue<string>('filterField', '');
        LDef.Side.Flat        := LSide.GetValue<Boolean>('flat', False);
        LSideCaptions.AddOrSetValue(Key(LDef.Name, LDef.TypeValue), LSide.GetValue<Integer>('captionId', 0));
      end;
      LFilter := LObject.GetValue('filter') as TJSONObject;
      if LFilter <> nil then
      begin
        LDef.ListFilter.Field        := LFilter.GetValue<string>('field', '');
        LDef.ListFilter.CaptionID    := LFilter.GetValue<Integer>('captionId', 0);
        LDef.ListFilter.Title        := LFilter.GetValue<string>('title', '');
        LDef.ListFilter.LabelSet     := LFilter.GetValue<string>('labelSet', '');
        LDef.ListFilter.Entity       := LFilter.GetValue<string>('entity', '');
        LDef.ListFilter.EntityType   := LFilter.GetValue<Integer>('entityType', 0);
        LDef.ListFilter.DefaultValue := LFilter.GetValue<Integer>('default', 0);
        LDef.ListFilter.ApplyToSide  := LFilter.GetValue<Boolean>('applyToSide', False);
        if ArrayOf(LFilter, 'options') <> nil then
          for LOption in ArrayOf(LFilter, 'options') do
          begin
            LDef.ListFilter.Values   := LDef.ListFilter.Values + [LOption.GetValue<Integer>('value', 0)];
            LDef.ListFilter.Captions := LDef.ListFilter.Captions + [LOption.GetValue<Integer>('captionId', 0)];
            LDef.ListFilter.Texts    := LDef.ListFilter.Texts + [LOption.GetValue<string>('text', '')];
          end;
      end;
      LDefs.AddOrSetValue(Key(LDef.Name, LDef.TypeValue), LDef);
    end;
    LLookups := nil;
    if ArrayOf(TJSONObject(LRoot), 'lookups') <> nil then
      for LItem in ArrayOf(TJSONObject(LRoot), 'lookups') do
      begin
        LLookup              := Default(TEntityLookup);
        LLookup.Entity       := LItem.GetValue<string>('entity', '');
        LLookup.Field        := LItem.GetValue<string>('field', '');
        LLookup.RecordType   := LItem.GetValue<Integer>('recordType', 0);
        LLookup.TargetEntity := LItem.GetValue<string>('targetEntity', '');
        LLookup.TargetType   := LItem.GetValue<Integer>('targetType', 0);
        LLookup.FilterField  := LItem.GetValue<string>('filterField', '');
        LLookup.FilterValue  := LItem.GetValue<Integer>('filterValue', 0);
        LLookup.LabelSets    := LItem.GetValue<string>('labelSets', '');
        LLookups := LLookups + [LLookup];
      end;
    // Yanıtın tamamı okunduktan sonra değiştirilir: yarım yanıt eldeki tanımları bozmaz.
    FDefs.Free;
    FDefs := LDefs;
    LDefs := nil;
    FSideCaptions.Free;
    FSideCaptions := LSideCaptions;
    LSideCaptions := nil;
    FPages   := LPages;
    FLookups := LLookups;
  finally
    LSideCaptions.Free;
    LDefs.Free;
    LRoot.Free;
  end;
end;

class procedure TScreenDefs.Clear;
begin
  FDefs.Clear;
  FSideCaptions.Clear;
  FPages   := nil;
  FLookups := nil;
end;

class function TScreenDefs.TryDef(const AEntity: string; ATypeValue: Integer; out ADef: TEntityDef): Boolean;
var
  LCaptionID: Integer;
begin
  Result := FDefs.TryGetValue(Key(AEntity, ATypeValue), ADef);
  if not Result then
    Exit;
  // Kayıttaki diziler paylaşılmasın: çağıran sütunları değiştirebilir.
  ADef.Columns             := Copy(ADef.Columns);
  ADef.ListFilter.Values   := Copy(ADef.ListFilter.Values);
  ADef.ListFilter.Captions := Copy(ADef.ListFilter.Captions);
  ADef.ListFilter.Texts    := Copy(ADef.ListFilter.Texts);
  if FSideCaptions.TryGetValue(Key(AEntity, ATypeValue), LCaptionID) and (LCaptionID > 0) then
    ADef.Side.Title := TLocalizer.Caption(LCaptionID, ADef.Side.Title);
end;

class function TScreenDefs.Pages: TArray<TFormPage>;
begin
  Result := FPages;
end;

class function TScreenDefs.Lookups: TArray<TEntityLookup>;
begin
  Result := FLookups;
end;

class function TScreenDefs.DefCount: Integer;
begin
  Result := FDefs.Count;
end;

end.
