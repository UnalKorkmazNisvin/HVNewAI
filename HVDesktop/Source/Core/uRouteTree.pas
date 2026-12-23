unit uRouteTree;

interface

uses
  System.Generics.Collections;

type
  /// Rota Ayarları kayıtlarının düzeyi: bölge (RouteRegions), alt bölge (RouteSubRegions), otel (RouteHotels).
  TRouteLevel = (rlRegion, rlSubRegion, rlHotel);

  /// Hücrede düzenlenen değerin biçimi: tam sayı, süre (SS:DD), ondalık sayı.
  TRouteCellKind = (rkInteger, rkTime, rkDecimal);

  /// Sayı sütunu: tablo alanı, başlığı (CaptionID) ve 96 DPI genişliği.
  TRouteColumn = record
    Field: string;
    CaptionID: Integer;
    Caption: string;
    Width: Integer;
    Kind: TRouteCellKind;
  end;

  /// Sol listedeki güzergah (GetRouteRegionsList @View = 1; Sql\060).
  TRouteOwner = record
    OwnerID: Integer;
    /// Güzergahın havalimanının şehri: "Bölge Ekle" bu şehrin bölgelerinden seçtirir.
    CityID: Integer;
    RegionCount: Integer;
    Code: string;
    Name: string;
    /// Güzergahın havalimanı.
    UpperName: string;
  end;

  TRouteRecord = record
    ID: Integer;
    RegionID: Integer;
    SubRegionID: Integer;
    HotelID: Integer;
    /// Kaydın adı; ad yoksa (silinmiş otel, çevirisiz bölge) '#numara'.
    Name: string;
    RegionName: string;
    SubRegionName: string;
    /// C_ROUTE_COLUMNS sırasıyla sayı sütunlarının metinleri.
    Cells: TArray<string>;
  end;

  /// Ağacın satırı: bölge ya da alt bölge.
  TRouteNode = record
    Level: TRouteLevel;
    /// Kaydın sırası; C_ROUTE_NO_ENTRY ise bölgenin kendi kaydı yoktur (yalnızca alt bölgeleri var): sayıları
    /// boş görünür, değiştirilemez ve silinemez.
    Entry: Integer;
    RegionID: Integer;
    SubRegionID: Integer;
    Name: string;
    RegionName: string;
    SubRegionCount: Integer;
    HotelCount: Integer;
  end;

const
  C_ROUTE_NO_ENTRY = -1;
  C_ROUTE_COLUMN_COUNT = 6;
  C_ROUTE_COLUMNS: array[0..C_ROUTE_COLUMN_COUNT - 1] of TRouteColumn = (
    (Field: 'Order'; CaptionID: 18967; Caption: 'Order'; Width: 62; Kind: rkInteger),
    (Field: 'Time'; CaptionID: 11928; Caption: 'Duration'; Width: 66; Kind: rkTime),
    (Field: 'Kilometer'; CaptionID: 11926; Caption: 'Kilometer'; Width: 80; Kind: rkInteger),
    (Field: 'Multiply'; CaptionID: 16413; Caption: 'Multiply'; Width: 66; Kind: rkDecimal),
    (Field: 'ReturnOrder'; CaptionID: 12796; Caption: 'Reverse Order'; Width: 100; Kind: rkInteger),
    (Field: 'Option'; CaptionID: 23274; Caption: 'Zone'; Width: 56; Kind: rkInteger));
  /// Otel tablosunda zone yoktur: ilk beş sütun.
  C_ROUTE_HOTEL_COLUMNS = 5;

type
  /// Bir güzergahın bölge > alt bölge ağacı ve otelleri (web: routeTree.ts). Üç liste (routeregions,
  /// routesubregions, routehotels) güzergah için bir kez okunur; ağaç, otel sayıları ve seçili satırın otelleri
  /// bu kayıtlardan kurulur.
  TRouteTree = class
  strict private
    /// Kapalı bölgelerin RegionID değerleri.
    FCollapsed: TList<Integer>;
    FNodes: TArray<TRouteNode>;
    FRecords: array[TRouteLevel] of TArray<TRouteRecord>;
    /// Ekrandaki satırların FNodes sıraları (kapalı bölgelerin alt bölgeleri yok).
    FVisible: TArray<Integer>;
    procedure AddRegion(AEntry: Integer; const ARecord: TRouteRecord; ACounts: TDictionary<Integer, Integer>;
      AWithSubRegions: Boolean);
    function CountHotels: TDictionary<Integer, Integer>;
    procedure Rebuild;
    procedure RebuildVisible;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    /// Liste yanıtını ({"items": [...]}) okur ve ağacı yeniden kurar.
    procedure Load(ALevel: TRouteLevel; const AJson: string);
    function RecordCount(ALevel: TRouteLevel): Integer;
    function RecordOf(ALevel: TRouteLevel; AEntry: Integer): TRouteRecord;
    /// Ekrandaki satır sayısı ve satırlar.
    function NodeCount: Integer;
    function Node(AIndex: Integer): TRouteNode;
    /// Satırın seçim numarası: bölgede RegionID, alt bölgede RouteSubRegionsID.
    function NodeID(const ANode: TRouteNode): Integer;
    /// Ekrandaki satırın sırası; yoksa C_ROUTE_NO_ENTRY.
    function IndexOf(ALevel: TRouteLevel; ANodeID: Integer): Integer;
    function IsCollapsed(ARegionID: Integer): Boolean;
    procedure SetCollapsed(ARegionID: Integer; ACollapsed: Boolean);
    /// Alt bölgenin, bölge satırında bütün alt bölgelerinin otelleri: rlHotel kayıtlarının sıraları.
    function HotelsOf(const ANode: TRouteNode; const ASearch: string): TArray<Integer>;
    /// Seçilen bölge / alt bölge / otel güzergahta zaten varsa kaydının numarası, yoksa 0.
    function FindRecordID(ALevel: TRouteLevel; AKeyID: Integer): Integer;
    /// Kaydın bir hücresini değiştirir (kaydedilen ya da geri alınan değer).
    procedure SetCell(ALevel: TRouteLevel; ARecordID: Integer; AColumn: Integer; const AText: string);
    function CellText(ALevel: TRouteLevel; ARecordID: Integer; AColumn: Integer): string;
    class function ReadOwners(const AJson: string): TArray<TRouteOwner>; static;
    /// Yazılan metin geçerliyse True; AShown kaydedilecek biçimidir ('1:05' -> '01:05', '1,5' -> '1.5').
    class function ParseCell(AKind: TRouteCellKind; const AText: string; out AShown: string): Boolean; static;
    /// Arama metni verilen metinlerden birinde geçiyor mu (Türkçe büyük / küçük harf); boş arama hepsine uyar.
    class function Matches(const ASearch: string; const ATexts: array of string): Boolean; static;
  end;

implementation

uses
  System.JSON,
  System.SysUtils,
  uJsonHelper;

type
  /// Düzeyin kayıt numarası, seçilen kaydın numarası ve ad alanları.
  TLevelInfo = record
    IDField: string;
    KeyField: string;
    NameField: string;
  end;

const
  C_LEVELS: array[TRouteLevel] of TLevelInfo = (
    (IDField: 'RouteRegionsID'; KeyField: 'RegionID'; NameField: 'RegionName'),
    (IDField: 'RouteSubRegionsID'; KeyField: 'SubRegionID'; NameField: 'SubRegionName'),
    (IDField: 'RouteHotelsID'; KeyField: 'HotelID'; NameField: 'HotelName'));
  C_FIELD_ITEMS        = 'items';
  C_FIELD_REGION       = 'RegionID';
  C_FIELD_REGION_NAME  = 'RegionName';
  C_FIELD_SUBREGION    = 'SubRegionID';
  C_FIELD_SUBREGION_NAME = 'SubRegionName';
  C_FIELD_HOTEL        = 'HotelID';
  C_FIELD_OWNER        = 'OwnerID';
  C_FIELD_OWNER_CODE   = 'OwnerCode';
  C_FIELD_OWNER_NAME   = 'OwnerName';
  C_FIELD_UPPER_NAME   = 'UpperName';
  C_FIELD_CITY         = 'CityID';
  C_FIELD_RECORD_COUNT = 'RecordCount';
  C_NO_ID              = 0;
  C_NAME_PREFIX        = '#';
  C_TIME_SEPARATOR     = ':';
  C_MINUTE_DIGITS      = 2;
  C_MAX_HOUR           = 23;
  C_MAX_MINUTE         = 59;
  C_LOCALE_TURKISH     = $041F;

function NameOrID(AItem: TJSONObject; const ANameField: string; const AIDField: string): string;
begin
  Result := Trim(TJsonHelper.Str(AItem, ANameField));
  if Result = '' then
    Result := C_NAME_PREFIX + IntToStr(TJsonHelper.Int(AItem, AIDField));
end;

// Süre metni 'SS:DD' (ya da 'S:DD') ise 'SS:DD' biçiminde döner; değilse False.
function NormalizeTime(const AText: string; out ATime: string): Boolean;
var
  LHour: Integer;
  LMinute: Integer;
  LParts: TArray<string>;
begin
  ATime  := '';
  LParts := AText.Split([C_TIME_SEPARATOR]);
  Result := (Length(LParts) = 2) and (Length(LParts[1]) = C_MINUTE_DIGITS) and TryStrToInt(LParts[0], LHour) and
    TryStrToInt(LParts[1], LMinute) and (LHour >= 0) and (LHour <= C_MAX_HOUR) and (LMinute >= 0) and
    (LMinute <= C_MAX_MINUTE);
  if Result then
    ATime := Format('%.2d:%.2d', [LHour, LMinute]);
end;

{ TRouteTree }

constructor TRouteTree.Create;
begin
  inherited Create;
  FCollapsed := TList<Integer>.Create;
end;

destructor TRouteTree.Destroy;
begin
  FCollapsed.Free;
  inherited;
end;

procedure TRouteTree.Clear;
var
  LLevel: TRouteLevel;
begin
  for LLevel := Low(TRouteLevel) to High(TRouteLevel) do
    FRecords[LLevel] := nil;
  FNodes   := nil;
  FVisible := nil;
  FCollapsed.Clear;
end;

procedure TRouteTree.Load(ALevel: TRouteLevel; const AJson: string);
var
  LCol: Integer;
  LCount: Integer;
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LRecord: TRouteRecord;
  LRecords: TArray<TRouteRecord>;
  LRoot: TJSONValue;
begin
  LRecords := nil;
  LCount   := 0;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := nil;
    if LRoot is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LRoot), C_FIELD_ITEMS);
    if LItems is TJSONArray then
    begin
      SetLength(LRecords, TJSONArray(LItems).Count);
      for LIndex := 0 to TJSONArray(LItems).Count - 1 do
      begin
        if TJSONArray(LItems).Items[LIndex] is TJSONObject then
        begin
          LItem := TJSONObject(TJSONArray(LItems).Items[LIndex]);
          LRecord := Default(TRouteRecord);
          LRecord.ID            := TJsonHelper.Int(LItem, C_LEVELS[ALevel].IDField);
          LRecord.RegionID      := TJsonHelper.Int(LItem, C_FIELD_REGION);
          LRecord.SubRegionID   := TJsonHelper.Int(LItem, C_FIELD_SUBREGION);
          LRecord.HotelID       := TJsonHelper.Int(LItem, C_FIELD_HOTEL);
          LRecord.Name          := NameOrID(LItem, C_LEVELS[ALevel].NameField, C_LEVELS[ALevel].KeyField);
          LRecord.RegionName    := NameOrID(LItem, C_FIELD_REGION_NAME, C_FIELD_REGION);
          LRecord.SubRegionName := TJsonHelper.Str(LItem, C_FIELD_SUBREGION_NAME);
          SetLength(LRecord.Cells, C_ROUTE_COLUMN_COUNT);
          for LCol := Low(C_ROUTE_COLUMNS) to High(C_ROUTE_COLUMNS) do
            LRecord.Cells[LCol] := TJsonHelper.Str(LItem, C_ROUTE_COLUMNS[LCol].Field);
          LRecords[LCount] := LRecord;
          Inc(LCount);
        end;
      end;
    end;
  finally
    LRoot.Free;
  end;
  SetLength(LRecords, LCount);
  FRecords[ALevel] := LRecords;
  Rebuild;
end;

// Alt bölge başına otel sayısı. Dönen sözlüğü çağıran serbest bırakır.
function TRouteTree.CountHotels: TDictionary<Integer, Integer>;
var
  LCount: Integer;
  LRecord: TRouteRecord;
begin
  Result := TDictionary<Integer, Integer>.Create;
  for LRecord in FRecords[rlHotel] do
  begin
    if not Result.TryGetValue(LRecord.SubRegionID, LCount) then
      LCount := 0;
    Result.AddOrSetValue(LRecord.SubRegionID, LCount + 1);
  end;
end;

// Bölge satırı ve (istenirse) altındaki alt bölgeler. Aynı alt bölge güzergahta iki kez kayıtlıysa otelleri bölge
// toplamında bir kez sayılır.
procedure TRouteTree.AddRegion(AEntry: Integer; const ARecord: TRouteRecord; ACounts: TDictionary<Integer, Integer>;
  AWithSubRegions: Boolean);
var
  LCount: Integer;
  LEntry: Integer;
  LNode: TRouteNode;
  LRegionAt: Integer;
  LSeen: TList<Integer>;
  LSubRegion: TRouteRecord;
begin
  LRegionAt := Length(FNodes);
  LNode := Default(TRouteNode);
  LNode.Level      := rlRegion;
  LNode.Entry      := AEntry;
  LNode.RegionID   := ARecord.RegionID;
  LNode.Name       := ARecord.RegionName;
  LNode.RegionName := ARecord.RegionName;
  FNodes := FNodes + [LNode];
  if AWithSubRegions then
  begin
    LSeen := TList<Integer>.Create;
    try
      for LEntry := 0 to High(FRecords[rlSubRegion]) do
      begin
        LSubRegion := FRecords[rlSubRegion][LEntry];
        if LSubRegion.RegionID = ARecord.RegionID then
        begin
          if not ACounts.TryGetValue(LSubRegion.SubRegionID, LCount) then
            LCount := 0;
          LNode := Default(TRouteNode);
          LNode.Level       := rlSubRegion;
          LNode.Entry       := LEntry;
          LNode.RegionID    := LSubRegion.RegionID;
          LNode.SubRegionID := LSubRegion.SubRegionID;
          LNode.Name        := LSubRegion.Name;
          LNode.RegionName  := ARecord.RegionName;
          LNode.HotelCount  := LCount;
          FNodes := FNodes + [LNode];
          Inc(FNodes[LRegionAt].SubRegionCount);
          if not LSeen.Contains(LSubRegion.SubRegionID) then
          begin
            LSeen.Add(LSubRegion.SubRegionID);
            Inc(FNodes[LRegionAt].HotelCount, LCount);
          end;
        end;
      end;
    finally
      LSeen.Free;
    end;
  end;
end;

procedure TRouteTree.Rebuild;
var
  LCounts: TDictionary<Integer, Integer>;
  LDone: TList<Integer>;
  LEntry: Integer;
  LRecord: TRouteRecord;
begin
  FNodes  := nil;
  LCounts := CountHotels;
  try
    LDone := TList<Integer>.Create;
    try
      for LEntry := 0 to High(FRecords[rlRegion]) do
      begin
        LRecord := FRecords[rlRegion][LEntry];
        // Aynı bölge iki kez kayıtlıysa alt bölgeleri ilk satırın altındadır.
        AddRegion(LEntry, LRecord, LCounts, not LDone.Contains(LRecord.RegionID));
        LDone.Add(LRecord.RegionID);
      end;
      // Bölge kaydı olmayan alt bölgeler gizlenmez: bölge satırı yalnızca adıyla, sayıları olmadan görünür.
      for LRecord in FRecords[rlSubRegion] do
      begin
        if not LDone.Contains(LRecord.RegionID) then
        begin
          AddRegion(C_ROUTE_NO_ENTRY, LRecord, LCounts, True);
          LDone.Add(LRecord.RegionID);
        end;
      end;
    finally
      LDone.Free;
    end;
  finally
    LCounts.Free;
  end;
  RebuildVisible;
end;

procedure TRouteTree.RebuildVisible;
var
  LIndex: Integer;
begin
  FVisible := nil;
  for LIndex := 0 to High(FNodes) do
  begin
    if (FNodes[LIndex].Level = rlRegion) or not FCollapsed.Contains(FNodes[LIndex].RegionID) then
      FVisible := FVisible + [LIndex];
  end;
end;

function TRouteTree.RecordCount(ALevel: TRouteLevel): Integer;
begin
  Result := Length(FRecords[ALevel]);
end;

function TRouteTree.RecordOf(ALevel: TRouteLevel; AEntry: Integer): TRouteRecord;
begin
  Result := FRecords[ALevel][AEntry];
end;

function TRouteTree.NodeCount: Integer;
begin
  Result := Length(FVisible);
end;

function TRouteTree.Node(AIndex: Integer): TRouteNode;
begin
  Result := FNodes[FVisible[AIndex]];
end;

function TRouteTree.NodeID(const ANode: TRouteNode): Integer;
begin
  if ANode.Level = rlRegion then
    Result := ANode.RegionID
  else
    Result := FRecords[rlSubRegion][ANode.Entry].ID;
end;

function TRouteTree.IndexOf(ALevel: TRouteLevel; ANodeID: Integer): Integer;
var
  LIndex: Integer;
  LNode: TRouteNode;
begin
  Result := C_ROUTE_NO_ENTRY;
  for LIndex := 0 to High(FVisible) do
  begin
    LNode := FNodes[FVisible[LIndex]];
    if (Result = C_ROUTE_NO_ENTRY) and (LNode.Level = ALevel) and (NodeID(LNode) = ANodeID) then
      Result := LIndex;
  end;
end;

function TRouteTree.IsCollapsed(ARegionID: Integer): Boolean;
begin
  Result := FCollapsed.Contains(ARegionID);
end;

procedure TRouteTree.SetCollapsed(ARegionID: Integer; ACollapsed: Boolean);
begin
  if ACollapsed = FCollapsed.Contains(ARegionID) then
    Exit;
  if ACollapsed then
    FCollapsed.Add(ARegionID)
  else
    FCollapsed.Remove(ARegionID);
  RebuildVisible;
end;

function TRouteTree.HotelsOf(const ANode: TRouteNode; const ASearch: string): TArray<Integer>;
var
  LCount: Integer;
  LIDs: TList<Integer>;
  LIndex: Integer;
  LRecord: TRouteRecord;
begin
  LIDs := TList<Integer>.Create;
  try
    if ANode.Level = rlSubRegion then
      LIDs.Add(ANode.SubRegionID)
    else
    begin
      for LRecord in FRecords[rlSubRegion] do
      begin
        if LRecord.RegionID = ANode.RegionID then
          LIDs.Add(LRecord.SubRegionID);
      end;
    end;
    LCount := 0;
    SetLength(Result, Length(FRecords[rlHotel]));
    for LIndex := 0 to High(FRecords[rlHotel]) do
    begin
      if LIDs.Contains(FRecords[rlHotel][LIndex].SubRegionID) and
        Matches(ASearch, [FRecords[rlHotel][LIndex].Name]) then
      begin
        Result[LCount] := LIndex;
        Inc(LCount);
      end;
    end;
    SetLength(Result, LCount);
  finally
    LIDs.Free;
  end;
end;

function TRouteTree.FindRecordID(ALevel: TRouteLevel; AKeyID: Integer): Integer;
var
  LKeyID: Integer;
  LRecord: TRouteRecord;
begin
  Result := C_NO_ID;
  for LRecord in FRecords[ALevel] do
  begin
    case ALevel of
      rlRegion:    LKeyID := LRecord.RegionID;
      rlSubRegion: LKeyID := LRecord.SubRegionID;
    else
      LKeyID := LRecord.HotelID;
    end;
    if (Result = C_NO_ID) and (LKeyID = AKeyID) then
      Result := LRecord.ID;
  end;
end;

procedure TRouteTree.SetCell(ALevel: TRouteLevel; ARecordID: Integer; AColumn: Integer; const AText: string);
var
  LIndex: Integer;
begin
  for LIndex := 0 to High(FRecords[ALevel]) do
  begin
    if FRecords[ALevel][LIndex].ID = ARecordID then
      FRecords[ALevel][LIndex].Cells[AColumn] := AText;
  end;
end;

function TRouteTree.CellText(ALevel: TRouteLevel; ARecordID: Integer; AColumn: Integer): string;
var
  LRecord: TRouteRecord;
begin
  Result := '';
  for LRecord in FRecords[ALevel] do
  begin
    if LRecord.ID = ARecordID then
      Result := LRecord.Cells[AColumn];
  end;
end;

class function TRouteTree.ReadOwners(const AJson: string): TArray<TRouteOwner>;
var
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LOwner: TRouteOwner;
  LRoot: TJSONValue;
begin
  Result := nil;
  LRoot  := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := nil;
    if LRoot is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LRoot), C_FIELD_ITEMS);
    if LItems is TJSONArray then
    begin
      for LIndex := 0 to TJSONArray(LItems).Count - 1 do
      begin
        if TJSONArray(LItems).Items[LIndex] is TJSONObject then
        begin
          LItem  := TJSONObject(TJSONArray(LItems).Items[LIndex]);
          LOwner := Default(TRouteOwner);
          LOwner.OwnerID     := TJsonHelper.Int(LItem, C_FIELD_OWNER);
          LOwner.CityID      := TJsonHelper.Int(LItem, C_FIELD_CITY);
          LOwner.RegionCount := TJsonHelper.Int(LItem, C_FIELD_RECORD_COUNT);
          LOwner.Code        := TJsonHelper.Str(LItem, C_FIELD_OWNER_CODE);
          LOwner.Name        := NameOrID(LItem, C_FIELD_OWNER_NAME, C_FIELD_OWNER);
          LOwner.UpperName   := TJsonHelper.Str(LItem, C_FIELD_UPPER_NAME);
          Result := Result + [LOwner];
        end;
      end;
    end;
  finally
    LRoot.Free;
  end;
end;

class function TRouteTree.ParseCell(AKind: TRouteCellKind; const AText: string; out AShown: string): Boolean;
var
  LDecimal: Double;
  LInteger: Integer;
  LText: string;
begin
  AShown := '';
  LText  := Trim(AText);
  case AKind of
    rkInteger:
      begin
        Result := TryStrToInt(LText, LInteger) and (LInteger >= 0);
        if Result then
          AShown := IntToStr(LInteger);
      end;
    rkTime:
      Result := NormalizeTime(LText, AShown);
  else
    Result := TryStrToFloat(StringReplace(LText, ',', '.', []), LDecimal, TFormatSettings.Invariant) and
      (LDecimal >= 0);
    if Result then
      AShown := FloatToStr(LDecimal, TFormatSettings.Invariant);
  end;
end;

class function TRouteTree.Matches(const ASearch: string; const ATexts: array of string): Boolean;
var
  LSearch: string;
  LText: string;
begin
  LSearch := Trim(ASearch).ToLower(C_LOCALE_TURKISH);
  Result  := LSearch = '';
  for LText in ATexts do
    Result := Result or LText.ToLower(C_LOCALE_TURKISH).Contains(LSearch);
end;

end.
