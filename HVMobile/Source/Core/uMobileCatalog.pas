unit uMobileCatalog;

// Menü kataloğu: masaüstündeki TSystemCatalog / TScreenDefs / TFormPages ve web'deki lib/catalog.ts mantığının
// mobil karşılığı. Ağ ya da FMX kullanmaz; veriyi ana form sunucudan okur ve buraya yükler. HVTests dener.
// Yetkiler masaüstüyle ortak uUserGrants'tan okunur (TUserGrants.LoadFromJson girişten sonra çağrılır).

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON;

const
  C_SYSTEM_TYPE_MODULES   = 1012;
  C_SYSTEM_TYPE_FORMS     = 1013;
  C_SYSTEM_TYPE_REPORTS   = 1014;
  /// HappyVerse for Travel ürünü ([system].[System].[Product]); menü bu ürünün kayıtlarından kurulur.
  C_SYSTEM_PRODUCT_TRAVEL = 10118;

type
  /// [system].[System] satırı (entities 'system' listesi).
  TSystemRow = record
    SystemID: Integer;
    SysType: Integer;
    ModuleID: Integer;
    Order: Integer;
    IconID: Integer;
    Name: string;
  end;

  TScreenColumn = record
    FieldName: string;
    Title: string;
    Width: Integer;
    CaptionID: Integer;
  end;

  TScreenFilterOption = record
    Value: Integer;
    Text: string;
  end;

  /// Liste ekranının seçim kutusu (ör. Modules / Forms ekranında ürün).
  TScreenFilter = record
    Field: string;
    Title: string;
    LabelSet: string;
    Entity: string;
    EntityType: Integer;
    DefaultValue: Integer;
    Options: TArray<TScreenFilterOption>;
    function IsEmpty: Boolean;
    /// Seçenekler bir tablodan ya da seçim listesinden gelir (sabit seçenek yok).
    function HasDynamicOptions: Boolean;
    /// Ekran açılırken seçili gelecek değer; 0 "All".
    function InitialValue: Integer;
  end;

  /// Kayıt formundaki bir alanın seçim listesi: hedef tablonun kayıtları ya da seçim listesi (LabelSets).
  TScreenLookup = record
    Entity: string;
    Field: string;
    RecordType: Integer;
    TargetEntity: string;
    TargetType: Integer;
    FilterField: string;
    FilterValue: Integer;
    LabelSets: string;
  end;

  TScreenDef = record
    Entity: string;
    TypeValue: Integer;
    Title: string;
    FormID: Integer;
    KeyField: string;
    TypeFilter: string;
    HasLanguage: Boolean;
    Columns: TArray<TScreenColumn>;
    Filter: TScreenFilter;
  end;

  TFormPage = record
    FormID: Integer;
    Entity: string;
    RecordType: Integer;
  end;

  /// fskNone: ekran tanımı yok; fskCustom: kendi özel ekranı var (mobilde henüz yok); fskList: genel liste.
  TFormScreenKind = (fskNone, fskCustom, fskList);

  TFormScreen = record
    Kind: TFormScreenKind;
    Page: TFormPage;
    Def: TScreenDef;
  end;

  /// Ana menü satırı. Group: alt modüllü ana modülün adı (başlık); boşsa doğrudan menüde.
  TModuleEntry = record
    ModuleID: Integer;
    Name: string;
    Group: string;
    Enabled: Boolean;
  end;

  /// Modül menüsünün satırı (masaüstü TfrmMain.ModuleItems, web buildModuleItems).
  TModuleItem = record
    FormID: Integer;
    Title: string;
    Group: string;
    Enabled: Boolean;
    Screen: TFormScreen;
  end;

  TMobileCatalog = class
  strict private
    FDefs: TDictionary<string, TScreenDef>;
    FLookups: TArray<TScreenLookup>;
    FPages: TArray<TFormPage>;
    FRows: TArray<TSystemRow>;
    FScreensLoaded: Boolean;
    class function ScreenKey(const AEntity: string; ATypeValue: Integer): string; static;
    class function IsCustomEntity(const AEntity: string): Boolean; static;
    function RowsOf(ASysType: Integer; AModuleID: Integer): TArray<TSystemRow>;
    function ModuleEnabled(AModuleID: Integer): Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    /// entities 'system' liste yanıtı ({"items":[...]}); yalnızca aktif kayıtlar alınır, sıra korunur.
    procedure AddSystemRows(const AContent: string);
    /// GET v1/meta/screens yanıtı. Biçim bozuksa EJSONException ya da Exception yükselir.
    procedure LoadScreens(const AContent: string);
    function ModuleEntries: TArray<TModuleEntry>;
    function ModuleItems(AModuleID: Integer): TArray<TModuleItem>;
    function ModuleName(AModuleID: Integer): string;
    function ResolveFormScreen(AFormID: Integer): TFormScreen;
    /// Tablonun (türe özel, yoksa temel) tanımı; seçim listesi hedefinin anahtar ve tür alanı buradan okunur.
    function TryGetBaseDef(const AEntity: string; ATypeValue: Integer; out ADef: TScreenDef): Boolean;
    /// Alanın seçim listesi: önce kaydın türüne özel satır, yoksa türsüz (RecordType = 0) satır.
    function TryFindLookup(const AEntity: string; ARecordType: Integer; const AField: string;
      out ALookup: TScreenLookup): Boolean;
    property ScreensLoaded: Boolean read FScreensLoaded;
    property Rows: TArray<TSystemRow> read FRows;
  end;

implementation

uses
  uJsonHelper,
  uUserGrants;

const
  C_STATUS_ACTIVE = 1;
  // Kendi özel ekranı olan tablolar (masaüstü TfrmMain.FormItem, web C_CUSTOM_SCREEN_ENTITIES).
  C_CUSTOM_SCREEN_ENTITIES: array[0..15] of string = (
    'usersgrants', 'captions', 'channels', 'notifications', 'notificationsettings',
    'mappshotel', 'mappsroom', 'mappsboard', 'routeregions', 'regions', 'excursiondetails',
    'pickuptimes', 'guidehotels', 'stops', 'cocktails', 'contracts');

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

function ObjectOf(AObject: TJSONObject; const AName: string): TJSONObject;
var
  LValue: TJSONValue;
begin
  Result := nil;
  if AObject <> nil then
  begin
    LValue := TJsonHelper.Find(AObject, AName);
    if LValue is TJSONObject then
      Result := TJSONObject(LValue);
  end;
end;

{ TScreenFilter }

function TScreenFilter.IsEmpty: Boolean;
begin
  Result := Field = '';
end;

function TScreenFilter.HasDynamicOptions: Boolean;
begin
  Result := (Length(Options) = 0) and ((Entity <> '') or (LabelSet <> ''));
end;

function TScreenFilter.InitialValue: Integer;
var
  LOption: TScreenFilterOption;
begin
  Result := 0;
  if IsEmpty or (DefaultValue <= 0) then
    Exit;
  if HasDynamicOptions then
    Result := DefaultValue
  else
  begin
    for LOption in Options do
    begin
      if LOption.Value = DefaultValue then
        Result := DefaultValue;
    end;
  end;
end;

{ TMobileCatalog }

constructor TMobileCatalog.Create;
begin
  inherited Create;
  FDefs := TDictionary<string, TScreenDef>.Create;
end;

destructor TMobileCatalog.Destroy;
begin
  FDefs.Free;
  inherited;
end;

procedure TMobileCatalog.Clear;
begin
  FRows    := nil;
  FPages   := nil;
  FLookups := nil;
  FDefs.Clear;
  FScreensLoaded := False;
end;

class function TMobileCatalog.ScreenKey(const AEntity: string; ATypeValue: Integer): string;
begin
  Result := AEntity.ToLower + '|' + IntToStr(ATypeValue);
end;

class function TMobileCatalog.IsCustomEntity(const AEntity: string): Boolean;
var
  LName: string;
begin
  Result := False;
  for LName in C_CUSTOM_SCREEN_ENTITIES do
  begin
    if SameText(LName, AEntity) then
      Result := True;
  end;
end;

procedure TMobileCatalog.AddSystemRows(const AContent: string);
var
  LItem: TJSONValue;
  LItems: TJSONArray;
  LObject: TJSONObject;
  LRoot: TJSONValue;
  LRow: TSystemRow;
begin
  LRoot := TJSONObject.ParseJSONValue(AContent);
  try
    if not (LRoot is TJSONObject) then
      raise Exception.Create('Menu: unexpected response from the server');
    LItems := ArrayOf(TJSONObject(LRoot), 'items');
    if LItems = nil then
      raise Exception.Create('Menu: unexpected response from the server');
    for LItem in LItems do
    begin
      if LItem is TJSONObject then
      begin
        LObject := TJSONObject(LItem);
        if TJsonHelper.Int(LObject, 'Status') = C_STATUS_ACTIVE then
        begin
          LRow.SystemID := TJsonHelper.Int(LObject, 'SystemID');
          LRow.SysType  := TJsonHelper.Int(LObject, 'Type');
          LRow.ModuleID := TJsonHelper.Int(LObject, 'Module');
          LRow.Order    := TJsonHelper.Int(LObject, 'Order');
          LRow.IconID   := TJsonHelper.Int(LObject, 'IconID');
          LRow.Name     := TJsonHelper.Str(LObject, 'NameUser');
          if LRow.Name = '' then
            LRow.Name := TJsonHelper.Str(LObject, 'NameEN');
          FRows := FRows + [LRow];
        end;
      end;
    end;
  finally
    LRoot.Free;
  end;
end;

procedure TMobileCatalog.LoadScreens(const AContent: string);
var
  LColumn: TScreenColumn;
  LDef: TScreenDef;
  LFilter: TJSONObject;
  LItem: TJSONValue;
  LList: TJSONArray;
  LLookup: TScreenLookup;
  LObject: TJSONObject;
  LOption: TScreenFilterOption;
  LPage: TFormPage;
  LRoot: TJSONValue;
  LScreens: TJSONArray;
  LSub: TJSONValue;
begin
  FPages   := nil;
  FLookups := nil;
  FDefs.Clear;
  FScreensLoaded := False;
  LRoot := TJSONObject.ParseJSONValue(AContent);
  try
    if not (LRoot is TJSONObject) then
      raise Exception.Create('Invalid screen definitions response');
    LScreens := ArrayOf(TJSONObject(LRoot), 'screens');
    if LScreens = nil then
      raise Exception.Create('Invalid screen definitions response');

    LList := ArrayOf(TJSONObject(LRoot), 'pages');
    if LList <> nil then
    begin
      for LItem in LList do
      begin
        if LItem is TJSONObject then
        begin
          LObject         := TJSONObject(LItem);
          LPage.FormID    := TJsonHelper.Int(LObject, 'formId');
          LPage.Entity    := TJsonHelper.Str(LObject, 'entity');
          LPage.RecordType := TJsonHelper.Int(LObject, 'recordType');
          FPages := FPages + [LPage];
        end;
      end;
    end;

    for LItem in LScreens do
    begin
      if LItem is TJSONObject then
      begin
        LObject          := TJSONObject(LItem);
        LDef             := Default(TScreenDef);
        LDef.Entity      := TJsonHelper.Str(LObject, 'entity');
        LDef.TypeValue   := TJsonHelper.Int(LObject, 'typeValue');
        LDef.Title       := TJsonHelper.Str(LObject, 'title');
        LDef.FormID      := TJsonHelper.Int(LObject, 'formId');
        LDef.KeyField    := TJsonHelper.Str(LObject, 'keyField');
        LDef.TypeFilter  := TJsonHelper.Str(LObject, 'typeFilter');
        LDef.HasLanguage := TJsonHelper.Bool(LObject, 'hasLanguage');
        LList := ArrayOf(LObject, 'columns');
        if LList <> nil then
        begin
          for LSub in LList do
          begin
            if LSub is TJSONObject then
            begin
              LColumn.FieldName := TJsonHelper.Str(TJSONObject(LSub), 'fieldName');
              LColumn.Title     := TJsonHelper.Str(TJSONObject(LSub), 'title');
              LColumn.Width     := TJsonHelper.Int(TJSONObject(LSub), 'width');
              LColumn.CaptionID := TJsonHelper.Int(TJSONObject(LSub), 'captionId');
              LDef.Columns := LDef.Columns + [LColumn];
            end;
          end;
        end;
        LFilter := ObjectOf(LObject, 'filter');
        if (LFilter <> nil) and (TJsonHelper.Str(LFilter, 'field') <> '') then
        begin
          LDef.Filter.Field        := TJsonHelper.Str(LFilter, 'field');
          LDef.Filter.Title        := TJsonHelper.Str(LFilter, 'title');
          LDef.Filter.LabelSet     := TJsonHelper.Str(LFilter, 'labelSet');
          LDef.Filter.Entity       := TJsonHelper.Str(LFilter, 'entity');
          LDef.Filter.EntityType   := TJsonHelper.Int(LFilter, 'entityType');
          LDef.Filter.DefaultValue := TJsonHelper.Int(LFilter, 'default');
          LList := ArrayOf(LFilter, 'options');
          if LList <> nil then
          begin
            for LSub in LList do
            begin
              if LSub is TJSONObject then
              begin
                LOption.Value := TJsonHelper.Int(TJSONObject(LSub), 'value');
                LOption.Text  := TJsonHelper.Str(TJSONObject(LSub), 'text');
                LDef.Filter.Options := LDef.Filter.Options + [LOption];
              end;
            end;
          end;
        end;
        FDefs.AddOrSetValue(ScreenKey(LDef.Entity, LDef.TypeValue), LDef);
      end;
    end;

    LList := ArrayOf(TJSONObject(LRoot), 'lookups');
    if LList <> nil then
    begin
      for LItem in LList do
      begin
        if LItem is TJSONObject then
        begin
          LObject              := TJSONObject(LItem);
          LLookup.Entity       := TJsonHelper.Str(LObject, 'entity');
          LLookup.Field        := TJsonHelper.Str(LObject, 'field');
          LLookup.RecordType   := TJsonHelper.Int(LObject, 'recordType');
          LLookup.TargetEntity := TJsonHelper.Str(LObject, 'targetEntity');
          LLookup.TargetType   := TJsonHelper.Int(LObject, 'targetType');
          LLookup.FilterField  := TJsonHelper.Str(LObject, 'filterField');
          LLookup.FilterValue  := TJsonHelper.Int(LObject, 'filterValue');
          LLookup.LabelSets    := TJsonHelper.Str(LObject, 'labelSets');
          FLookups := FLookups + [LLookup];
        end;
      end;
    end;
    FScreensLoaded := True;
  finally
    LRoot.Free;
  end;
end;

function TMobileCatalog.RowsOf(ASysType: Integer; AModuleID: Integer): TArray<TSystemRow>;
var
  LRow: TSystemRow;
begin
  Result := nil;
  for LRow in FRows do
  begin
    if (LRow.SysType = ASysType) and ((AModuleID <= 0) or (LRow.ModuleID = AModuleID)) then
      Result := Result + [LRow];
  end;
end;

// Modül açılabilir mi: aktif formlarından biri açılabiliyorsa ya da hiç formu yoksa.
function TMobileCatalog.ModuleEnabled(AModuleID: Integer): Boolean;
var
  LForms: TArray<TSystemRow>;
  LRow: TSystemRow;
begin
  LForms := RowsOf(C_SYSTEM_TYPE_FORMS, AModuleID);
  Result := Length(LForms) = 0;
  for LRow in LForms do
  begin
    if TUserGrants.CanOpen(LRow.SystemID) then
      Result := True;
  end;
end;

// Ana modül: Module = 0 ya da kendi numarası. Alt modül: Module alanı ana modülün numarası olan başka kayıt.
function TMobileCatalog.ModuleEntries: TArray<TModuleEntry>;
var
  LChild: TSystemRow;
  LEntry: TModuleEntry;
  LHasChildren: Boolean;
  LModules: TArray<TSystemRow>;
  LRow: TSystemRow;
begin
  Result   := nil;
  LModules := RowsOf(C_SYSTEM_TYPE_MODULES, 0);
  for LRow in LModules do
  begin
    if (LRow.ModuleID = 0) or (LRow.ModuleID = LRow.SystemID) then
    begin
      LHasChildren := False;
      for LChild in LModules do
      begin
        if (LChild.ModuleID = LRow.SystemID) and (LChild.SystemID <> LRow.SystemID) then
        begin
          LHasChildren   := True;
          LEntry.ModuleID := LChild.SystemID;
          LEntry.Name    := LChild.Name;
          LEntry.Group   := LRow.Name;
          LEntry.Enabled := ModuleEnabled(LChild.SystemID);
          Result := Result + [LEntry];
        end;
      end;
      if not LHasChildren then
      begin
        LEntry.ModuleID := LRow.SystemID;
        LEntry.Name    := LRow.Name;
        LEntry.Group   := '';
        LEntry.Enabled := ModuleEnabled(LRow.SystemID);
        Result := Result + [LEntry];
      end;
    end;
  end;
end;

// Order = 0 olan ve ardından Order > 0 kayıt gelen form başlıktır; sonraki formlar altına girer. Başlığın
// kendi ekranı varsa grubun ilk öğesi olur. Altı boş başlık (Order = 0) kendi başına sayfadır ve grubu kapatır.
function TMobileCatalog.ModuleItems(AModuleID: Integer): TArray<TModuleItem>;
var
  LForms: TArray<TSystemRow>;
  LGroup: string;
  LIndex: Integer;
  LIsHeader: Boolean;
  LItem: TModuleItem;
  LScreen: TFormScreen;
begin
  Result := nil;
  LGroup := '';
  LForms := RowsOf(C_SYSTEM_TYPE_FORMS, AModuleID);
  for LIndex := 0 to High(LForms) do
  begin
    LIsHeader := (LForms[LIndex].Order = 0) and (LIndex < High(LForms)) and (LForms[LIndex + 1].Order > 0);
    LScreen   := ResolveFormScreen(LForms[LIndex].SystemID);
    if LIsHeader then
      LGroup := LForms[LIndex].Name
    else if LForms[LIndex].Order = 0 then
      LGroup := '';
    if not (LIsHeader and (LScreen.Kind = fskNone)) then
    begin
      LItem.FormID  := LForms[LIndex].SystemID;
      LItem.Title   := LForms[LIndex].Name;
      LItem.Group   := LGroup;
      LItem.Enabled := TUserGrants.CanOpen(LForms[LIndex].SystemID);
      LItem.Screen  := LScreen;
      Result := Result + [LItem];
    end;
  end;
end;

function TMobileCatalog.ModuleName(AModuleID: Integer): string;
var
  LRow: TSystemRow;
begin
  Result := '';
  for LRow in FRows do
  begin
    if (Result = '') and (LRow.SysType = C_SYSTEM_TYPE_MODULES) and (LRow.SystemID = AModuleID) then
      Result := LRow.Name;
  end;
end;

function TMobileCatalog.ResolveFormScreen(AFormID: Integer): TFormScreen;
var
  LDef: TScreenDef;
  LFound: Boolean;
  LHasDef: Boolean;
  LPage: TFormPage;
begin
  Result := Default(TFormScreen);
  LFound := False;
  for LPage in FPages do
  begin
    if not LFound and (LPage.FormID = AFormID) then
    begin
      Result.Page := LPage;
      LFound      := True;
    end;
  end;
  // Sayfa eşlemesi var ama genel liste tanımı yoksa (ya da tablo özel ekranlıysa) fskCustom kalır.
  if LFound then
  begin
    Result.Kind := fskCustom;
    if not IsCustomEntity(Result.Page.Entity) then
    begin
      LHasDef := (Result.Page.RecordType > 0) and
        FDefs.TryGetValue(ScreenKey(Result.Page.Entity, Result.Page.RecordType), LDef);
      if not LHasDef then
        LHasDef := FDefs.TryGetValue(ScreenKey(Result.Page.Entity, 0), LDef);
      if LHasDef and (Length(LDef.Columns) > 0) then
      begin
        Result.Def           := LDef;
        Result.Def.TypeValue := Result.Page.RecordType;
        Result.Kind          := fskList;
      end;
    end;
  end;
end;

function TMobileCatalog.TryGetBaseDef(const AEntity: string; ATypeValue: Integer; out ADef: TScreenDef): Boolean;
begin
  Result := (ATypeValue > 0) and FDefs.TryGetValue(ScreenKey(AEntity, ATypeValue), ADef);
  if not Result then
    Result := FDefs.TryGetValue(ScreenKey(AEntity, 0), ADef);
end;

function TMobileCatalog.TryFindLookup(const AEntity: string; ARecordType: Integer; const AField: string;
  out ALookup: TScreenLookup): Boolean;
var
  LCandidate: TScreenLookup;
  LHasGeneral: Boolean;
  LGeneral: TScreenLookup;
begin
  Result      := False;
  LHasGeneral := False;
  for LCandidate in FLookups do
  begin
    if SameText(LCandidate.Entity, AEntity) and SameText(LCandidate.Field, AField) and
      ((LCandidate.TargetEntity <> '') or (LCandidate.LabelSets <> '')) then
    begin
      if not Result and (ARecordType > 0) and (LCandidate.RecordType = ARecordType) then
      begin
        ALookup := LCandidate;
        Result  := True;
      end
      else if not LHasGeneral and (LCandidate.RecordType = 0) then
      begin
        LGeneral    := LCandidate;
        LHasGeneral := True;
      end;
    end;
  end;
  if not Result and LHasGeneral then
  begin
    ALookup := LGeneral;
    Result  := True;
  end;
end;

end.
