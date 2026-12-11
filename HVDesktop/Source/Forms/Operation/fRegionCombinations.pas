unit fRegionCombinations;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Grids;

type
  /// Ekranın üç tablosu: solda şehirler, sağ üstte seçili şehrin bölge kombinasyonları (Regions), sağ altta seçili
  /// kombinasyonun (çıkış ve varış bölgesi) alt bölge kombinasyonları (SubRegions).
  TCombinationPaneKind = (cpCities, cpRegions, cpSubRegions);

  /// Bir tablonun sunucudan okunan satırları. Cells[satır][sütun] tabloda görünen metindir.
  TCombinationPaneData = record
    /// Kayıt numarası (şehir listesinde GeographicID).
    IDs: TArray<Integer>;
    /// Alt tabloyu süzen numaralar: şehirde CityID; bölge kombinasyonunda RegionID ve RegionToID.
    Keys: TArray<Integer>;
    KeysTo: TArray<Integer>;
    Cells: TArray<TArray<string>>;
  end;

  /// Bölge Kombinasyonları (12248; Sql\062): eski ekranın düzeni (kullanıcı kararı 06.12.2026). Şehir seçilince
  /// bölgeden bölgeye kombinasyonlar, kombinasyon seçilince o iki bölgenin alt bölgeleri arasındaki kombinasyonlar
  /// okunur. Sıra, süre, kilometre, çarpan, ters sıralama ve zone hücrede değiştirilir; hücreden çıkınca yalnızca o
  /// alan kaydedilir (UPDATE gönderilmeyen alanları korur). "Bölge Ekle" şehrin bölgelerinden, "Alt Bölge Ekle"
  /// seçili kombinasyonun çıkış bölgesinin alt bölgelerinden seçtirir; sunucu yeni bölge / alt bölge ile şehrin
  /// diğerleri arasındaki eksik kombinasyonları (iki yönde) sıfır değerlerle ekler (Sql\053, 056). Tag = FormID.
  TfrmRegionCombinations = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    btnRefresh: TButton;
    pnlLeft: TPanel;
    grdCities: TStringGrid;
    pnlRight: TPanel;
    pnlRegions: TPanel;
    pnlRegionTools: TPanel;
    btnRegionAdd: TButton;
    grdRegions: TStringGrid;
    pnlSubRegions: TPanel;
    pnlSubRegionTools: TPanel;
    btnSubRegionAdd: TButton;
    grdSubRegions: TStringGrid;
    procedure FormResize(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnAddClick(Sender: TObject);
    procedure grdDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure grdExit(Sender: TObject);
    procedure grdGetEditText(Sender: TObject; ACol, ARow: LongInt; var Value: string);
    procedure grdSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
    procedure grdSetEditText(Sender: TObject; ACol, ARow: LongInt; const Value: string);
  strict private
    /// Sunucudan yanıtı beklenen istek sayısı.
    FPending: Integer;
    FPanes: array[TCombinationPaneKind] of TCombinationPaneData;
    /// Tabloların sütunları: C_COLUMNS içindeki sıralar.
    FColumns: array[TCombinationPaneKind] of TArray<Integer>;
    /// Alt tabloları süzen seçimler (0 = seçim yok).
    FCityID: Integer;
    FRegionID: Integer;
    FRegionToID: Integer;
    /// Düzenlenmekte olan hücre: tablo, grid koordinatı (-1 = yok) ve yazılan metin.
    FEditPane: TCombinationPaneKind;
    FEditCol: Integer;
    FEditRow: Integer;
    FEditText: string;
    /// Programın yaptığı satır seçimi alt tabloları yeniden okutmaz.
    FSelecting: Boolean;
    procedure AddRecord(AKind: TCombinationPaneKind);
    procedure ApplyEditing(AKind: TCombinationPaneKind; ACol: Integer; ARow: Integer);
    function CanChange(AAction: Integer): Boolean;
    procedure ClearPanes(AFrom: TCombinationPaneKind);
    procedure CommitEdit;
    procedure FillGrid(AKind: TCombinationPaneKind);
    function FilterJson(AKind: TCombinationPaneKind): string;
    function GridOf(AKind: TCombinationPaneKind): TStringGrid;
    procedure LoadChildren(AKind: TCombinationPaneKind; AEntry: Integer);
    procedure LoadPane(AKind: TCombinationPaneKind; ASelectID: Integer);
    function PaneOf(AGrid: TObject): TCombinationPaneKind;
    procedure PaneLoaded(AKind: TCombinationPaneKind; const AJson: string; const AError: string; ASelectID: Integer);
    procedure ReadPane(AKind: TCombinationPaneKind; const AJson: string);
    function RowIndex(AKind: TCombinationPaneKind; AGridRow: Integer): Integer;
    procedure RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
    procedure SaveCell(AKind: TCombinationPaneKind; AEntry: Integer; ACol: Integer; const AText: string);
    procedure SetPending(ADelta: Integer);
    procedure Setup(AFormID: Integer; const ATitle: string);
    procedure UpdateButtons;
  strict private
    // Açık formlar: arka plandaki isteğin sonucu, form bu arada serbest kaldıysa uygulanmaz.
    class var FLive: TList<TfrmRegionCombinations>;
    class constructor CreateLive;
    class destructor DestroyLive;
    class function IsLive(AForm: TfrmRegionCombinations): Boolean; static;
  public
    /// Sayfa bu ekranda açılıyor mu: regions tablosunun sayfası (12248).
    class function Supports(const AEntity: string): Boolean; static;
    /// Ekranı AParent içine gömülü açar. Dönen formun sahibi AParent'tır; çağıran, Busy True iken formu serbest
    /// bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; AFormID: Integer;
      const ATitle: string): TfrmRegionCombinations; static;
    procedure AfterConstruction; override;
    destructor Destroy; override;
    /// Sunucudan yanıt bekleniyor.
    function Busy: Boolean;
  end;

implementation

{$R *.dfm}

uses
  System.JSON,
  System.Math,
  System.Threading,
  Winapi.Windows,
  Vcl.Graphics,
  uApiClient,
  uAppContext,
  uAppTheme,
  uEntityLookups,
  uJsonHelper,
  uLocalizer,
  uNavPane,
  uUserGrants,
  fEntityPicker;

type
  TCellKind = (ckText, ckInteger, ckTime, ckDecimal);

  /// Bir tablonun sunucudaki adı, kayıt numarası ve alt tabloyu süzen alanları.
  TPaneInfo = record
    Entity: string;
    IDField: string;
    KeyField: string;
    KeyToField: string;
  end;

  /// Tablo sütunu: liste yordamının kolonu, başlığı (CaptionID), 96 DPI genişliği ve düzenleme biçimi
  /// (ckText düzenlenmez).
  TPaneColumn = record
    Pane: TCombinationPaneKind;
    Field: string;
    CaptionID: Integer;
    Caption: string;
    Width: Integer;
    Kind: TCellKind;
  end;

const
  C_ENTITY_REGIONS = 'regions';
  C_PANES: array[TCombinationPaneKind] of TPaneInfo = (
    (Entity: 'regions'; IDField: 'OwnerID'; KeyField: 'CityID'; KeyToField: 'CityID'),
    (Entity: 'regions'; IDField: 'RegionsID'; KeyField: 'RegionID'; KeyToField: 'RegionToID'),
    (Entity: 'subregions'; IDField: 'SubRegionsID'; KeyField: 'SubRegionFrom'; KeyToField: 'SubRegionTo'));
  C_COLUMNS: array[0..21] of TPaneColumn = (
    (Pane: cpCities; Field: 'OwnerName'; CaptionID: 10665; Caption: 'City'; Width: 200; Kind: ckText),
    (Pane: cpCities; Field: 'OwnerCode'; CaptionID: 10540; Caption: 'Airport'; Width: 70; Kind: ckText),
    (Pane: cpCities; Field: 'OwnerID'; CaptionID: 10832; Caption: 'Record Id'; Width: 80; Kind: ckText),
    (Pane: cpCities; Field: 'UpperName'; CaptionID: 10536; Caption: 'Country'; Width: 120; Kind: ckText),
    (Pane: cpRegions; Field: 'RegionName'; CaptionID: 10538; Caption: 'Region'; Width: 170; Kind: ckText),
    (Pane: cpRegions; Field: 'RegionsID'; CaptionID: 10832; Caption: 'Record Id'; Width: 70; Kind: ckText),
    (Pane: cpRegions; Field: 'Order'; CaptionID: 18967; Caption: 'Order'; Width: 60; Kind: ckInteger),
    (Pane: cpRegions; Field: 'Time'; CaptionID: 11928; Caption: 'Duration'; Width: 70; Kind: ckTime),
    (Pane: cpRegions; Field: 'Kilometer'; CaptionID: 11926; Caption: 'Kilometer'; Width: 75; Kind: ckInteger),
    (Pane: cpRegions; Field: 'Multiply'; CaptionID: 16413; Caption: 'Multiply'; Width: 70; Kind: ckDecimal),
    (Pane: cpRegions; Field: 'ReturnOrder'; CaptionID: 12796; Caption: 'Reverse Order'; Width: 95; Kind: ckInteger),
    (Pane: cpRegions; Field: 'Option'; CaptionID: 23274; Caption: 'Zone'; Width: 60; Kind: ckInteger),
    (Pane: cpRegions; Field: 'RegionToName'; CaptionID: 10963; Caption: 'Target Region'; Width: 170; Kind: ckText),
    (Pane: cpSubRegions; Field: 'SubRegionFromName'; CaptionID: 10539; Caption: 'Sub Region'; Width: 170;
     Kind: ckText),
    (Pane: cpSubRegions; Field: 'SubRegionsID'; CaptionID: 10832; Caption: 'Record Id'; Width: 70; Kind: ckText),
    (Pane: cpSubRegions; Field: 'Order'; CaptionID: 18967; Caption: 'Order'; Width: 60; Kind: ckInteger),
    (Pane: cpSubRegions; Field: 'Time'; CaptionID: 11928; Caption: 'Duration'; Width: 70; Kind: ckTime),
    (Pane: cpSubRegions; Field: 'Kilometer'; CaptionID: 11926; Caption: 'Kilometer'; Width: 75; Kind: ckInteger),
    (Pane: cpSubRegions; Field: 'Multiply'; CaptionID: 16413; Caption: 'Multiply'; Width: 70; Kind: ckDecimal),
    (Pane: cpSubRegions; Field: 'ReturnOrder'; CaptionID: 12796; Caption: 'Reverse Order'; Width: 95;
     Kind: ckInteger),
    (Pane: cpSubRegions; Field: 'Option'; CaptionID: 23274; Caption: 'Zone'; Width: 60; Kind: ckInteger),
    (Pane: cpSubRegions; Field: 'SubRegionToName'; CaptionID: 10963; Caption: 'Target Region'; Width: 170;
     Kind: ckText));
  C_FIELD_ITEMS        = 'items';
  C_FIELD_LANGUAGE     = 'Language';
  C_FIELD_VIEW         = 'View';
  C_FIELD_CITY         = 'CityID';
  C_FIELD_REGION       = 'RegionID';
  C_FIELD_REGION_TO    = 'RegionToID';
  C_FIELD_SUB_FROM     = 'SubRegionFrom';
  C_FIELD_SUB_TO       = 'SubRegionTo';
  C_FIELD_UPPER        = 'UpperID';
  C_VIEW_CITIES        = 1;
  C_NEW_RECORD         = 0;
  C_NO_ID              = 0;
  C_NO_ENTRY           = -1;
  C_NO_CELL            = -1;
  C_FIXED_ROWS         = 1;
  // Seçim listeleri (TfrmEntityPicker): bölge 1114 şehre, alt bölge 1115 bölgeye göre (UpperID).
  C_ENTITY_GEOGRAPHICS = 'geographics';
  C_GEO_REGION         = 1114;
  C_GEO_SUBREGION      = 1115;
  C_CAP_ADD_REGION     = 10223;   // Add Region
  C_CAP_ADD_SUBREGION  = 23134;   // Add Sub Region
  C_CAP_LOADING        = 23713;   // Loading... (035)
  // 064_operation_route_captions.sql ile eklenen caption kayıtları
  C_CAP_OTHER_CITY     = 23723;   // Different city
  C_CAP_INVALID_NUMBER = 23724;   // Enter a whole number (0 or more).
  C_CAP_INVALID_TIME   = 23725;   // Enter the duration as HH:MM.
  C_CAP_INVALID_DECIMAL = 23726;  // Enter a number (0 or more).
  C_CAP_SAVED          = 23727;   // Saved.
  C_ACTION_CREATE      = 0;
  C_ACTION_UPDATE      = 1;
  C_BASE_PPI           = 96;
  C_TEXT_MARGIN        = 6;
  C_CITIES_SHARE       = 35;   // sol taraftaki şehir listesinin genişliği (%)
  C_PERCENT            = 100;
  C_MAX_HOUR           = 23;
  C_MAX_MINUTE         = 59;
  C_TIME_SEPARATOR     = ':';

// Süre metni 'SS:DD' (ya da 'S:DD') ise 'SS:DD' biçiminde döner; değilse False.
function NormalizeTime(const AText: string; out ATime: string): Boolean;
var
  LHour: Integer;
  LMinute: Integer;
  LParts: TArray<string>;
begin
  ATime  := '';
  LParts := AText.Split([C_TIME_SEPARATOR]);
  Result := (Length(LParts) = 2) and (Length(LParts[1]) = 2) and TryStrToInt(LParts[0], LHour) and
    TryStrToInt(LParts[1], LMinute) and (LHour >= 0) and (LHour <= C_MAX_HOUR) and (LMinute >= 0) and
    (LMinute <= C_MAX_MINUTE);
  if Result then
    ATime := Format('%.2d:%.2d', [LHour, LMinute]);
end;

{ TfrmRegionCombinations }

class constructor TfrmRegionCombinations.CreateLive;
begin
  FLive := TList<TfrmRegionCombinations>.Create;
end;

class destructor TfrmRegionCombinations.DestroyLive;
begin
  FreeAndNil(FLive);
end;

class function TfrmRegionCombinations.IsLive(AForm: TfrmRegionCombinations): Boolean;
begin
  Result := (FLive <> nil) and FLive.Contains(AForm);
end;

procedure TfrmRegionCombinations.AfterConstruction;
begin
  inherited;
  if FLive <> nil then
    FLive.Add(Self);
end;

// Kapanış: tablolar yok edilirken düzenleyici kapanır ve OnSetEditText / OnExit gelir; bu sırada kayıt isteği
// başlatılmasın diye olaylar önce ayrılır (TfrmRouteSettings ile aynı).
destructor TfrmRegionCombinations.Destroy;
var
  LKind: TCombinationPaneKind;
begin
  if FLive <> nil then
    FLive.Remove(Self);
  for LKind := Low(TCombinationPaneKind) to High(TCombinationPaneKind) do
  begin
    // DFM okunamadan çıkılmışsa kontroller nil olabilir.
    if GridOf(LKind) <> nil then
    begin
      GridOf(LKind).OnExit        := nil;
      GridOf(LKind).OnSelectCell  := nil;
      GridOf(LKind).OnSetEditText := nil;
      GridOf(LKind).OnGetEditText := nil;
      GridOf(LKind).OnDrawCell    := nil;
    end;
  end;
  OnResize := nil;
  inherited;
end;

class function TfrmRegionCombinations.Supports(const AEntity: string): Boolean;
begin
  Result := SameText(AEntity, C_ENTITY_REGIONS);
end;

class function TfrmRegionCombinations.CreateEmbedded(AParent: TWinControl; AFormID: Integer;
  const ATitle: string): TfrmRegionCombinations;
begin
  Result := TfrmRegionCombinations.Create(AParent);
  try
    Result.BorderStyle := bsNone;
    Result.Parent      := AParent;
    Result.Align       := alClient;
    Result.Setup(AFormID, ATitle);
    Result.Visible := True;
  except
    Result.Free;
    raise;
  end;
end;

function TfrmRegionCombinations.Busy: Boolean;
begin
  Result := FPending > 0;
end;

procedure TfrmRegionCombinations.Setup(AFormID: Integer; const ATitle: string);
var
  LIndex: Integer;
  LKind: TCombinationPaneKind;
begin
  // Tag = FormID: başlık ve yetki bu numaradan gelir.
  Tag      := AFormID;
  FEditCol := C_NO_CELL;
  FEditRow := C_NO_CELL;
  for LIndex := Low(C_COLUMNS) to High(C_COLUMNS) do
    FColumns[C_COLUMNS[LIndex].Pane] := FColumns[C_COLUMNS[LIndex].Pane] + [LIndex];
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlRegionTools, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlSubRegionTools, C_NAV_COLOR_CONTENT);
  lblTitle.Caption   := ATitle;
  lblInfo.Font.Color := C_NAV_COLOR_SUBTLE;
  for LKind := Low(TCombinationPaneKind) to High(TCombinationPaneKind) do
    FillGrid(LKind);
  FormResize(Self);
  LoadPane(cpCities, C_NO_ID);
end;

function TfrmRegionCombinations.GridOf(AKind: TCombinationPaneKind): TStringGrid;
begin
  case AKind of
    cpCities:  Result := grdCities;
    cpRegions: Result := grdRegions;
  else
    Result := grdSubRegions;
  end;
end;

function TfrmRegionCombinations.PaneOf(AGrid: TObject): TCombinationPaneKind;
var
  LKind: TCombinationPaneKind;
begin
  Result := cpCities;
  for LKind := Low(TCombinationPaneKind) to High(TCombinationPaneKind) do
  begin
    if GridOf(LKind) = AGrid then
      Result := LKind;
  end;
end;

// Grid satırının kayıt sırası; boş ya da başlık satırında C_NO_ENTRY.
function TfrmRegionCombinations.RowIndex(AKind: TCombinationPaneKind; AGridRow: Integer): Integer;
begin
  Result := C_NO_ENTRY;
  if (AGridRow >= C_FIXED_ROWS) and (AGridRow - C_FIXED_ROWS <= High(FPanes[AKind].IDs)) then
    Result := AGridRow - C_FIXED_ROWS;
end;

// Kayıt eklemek ya da değiştirmek için yetki (C_ACTION_...).
function TfrmRegionCombinations.CanChange(AAction: Integer): Boolean;
begin
  if AAction = C_ACTION_CREATE then
    Result := TUserGrants.Can(Integer(Tag), gaCreate)
  else
    Result := TUserGrants.Can(Integer(Tag), gaUpdate);
end;

procedure TfrmRegionCombinations.FormResize(Sender: TObject);
begin
  // DFM okunurken (kontroller henüz yokken) gelebilir.
  if (pnlLeft = nil) or (pnlRight = nil) or (pnlRegions = nil) then
    Exit;
  // Solda şehir listesi; sağda bölge ve alt bölge kombinasyonları yarı yarıya.
  pnlLeft.Width     := MulDiv(ClientWidth, C_CITIES_SHARE, C_PERCENT);
  pnlRegions.Height := pnlRight.ClientHeight div 2;
end;

procedure TfrmRegionCombinations.UpdateButtons;
var
  LIdle: Boolean;
begin
  LIdle := not Busy;
  btnRefresh.Enabled      := LIdle;
  btnRegionAdd.Enabled    := LIdle and (FCityID > 0) and CanChange(C_ACTION_CREATE);
  btnSubRegionAdd.Enabled := LIdle and (FRegionID > 0) and CanChange(C_ACTION_CREATE);
end;

procedure TfrmRegionCombinations.SetPending(ADelta: Integer);
var
  LKind: TCombinationPaneKind;
begin
  FPending := Max(0, FPending + ADelta);
  for LKind := Low(TCombinationPaneKind) to High(TCombinationPaneKind) do
    ApplyEditing(LKind, GridOf(LKind).Col, GridOf(LKind).Row);
  UpdateButtons;
end;

// Yalnızca sayı / süre sütunları, yetki varsa ve sunucu beklenmiyorsa düzenlenir.
procedure TfrmRegionCombinations.ApplyEditing(AKind: TCombinationPaneKind; ACol: Integer; ARow: Integer);
var
  LEditable: Boolean;
begin
  LEditable := not Busy and (RowIndex(AKind, ARow) >= 0) and (ACol >= 0) and (ACol <= High(FColumns[AKind])) and
    (C_COLUMNS[FColumns[AKind][ACol]].Kind <> ckText) and CanChange(C_ACTION_UPDATE);
  if LEditable then
    GridOf(AKind).Options := GridOf(AKind).Options + [goEditing]
  else
    GridOf(AKind).Options := GridOf(AKind).Options - [goEditing];
end;

// İş arka planda yapılır; sonuç (metin, hata) ana thread'de ADone'a verilir.
procedure TfrmRegionCombinations.RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
var
  LSelf: TfrmRegionCombinations;
begin
  LSelf := Self;
  SetPending(1);
  TTask.Run(
    procedure
    var
      LError: string;
      LResult: string;
    begin
      LError  := '';
      LResult := '';
      try
        LResult := AWork();
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          // Form yanıt beklenirken serbest kaldıysa sonuç atılır.
          if IsLive(LSelf) then
          begin
            LSelf.SetPending(-1);
            ADone(LResult, LError);
          end;
        end);
    end);
end;

// Süzgeç: dil ve üst tablodaki seçim. Şehir listesi GetRegionsList @View = 1'dir (Sql\062).
function TfrmRegionCombinations.FilterJson(AKind: TCombinationPaneKind): string;
var
  LFilter: TJSONObject;
begin
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair(C_FIELD_LANGUAGE, TLocalizer.Language);
    case AKind of
      cpCities:
        LFilter.AddPair(C_FIELD_VIEW, TJSONNumber.Create(C_VIEW_CITIES));
      cpRegions:
        LFilter.AddPair(C_FIELD_CITY, TJSONNumber.Create(FCityID));
      cpSubRegions:
        begin
          LFilter.AddPair(C_FIELD_CITY, TJSONNumber.Create(FCityID));
          LFilter.AddPair(C_FIELD_REGION, TJSONNumber.Create(FRegionID));
          LFilter.AddPair(C_FIELD_REGION_TO, TJSONNumber.Create(FRegionToID));
        end;
    end;
    Result := LFilter.ToJSON;
  finally
    LFilter.Free;
  end;
end;

// AFrom ve altındaki tablolar boşaltılır (üst tabloda seçim yok ya da yeniden okunuyor).
procedure TfrmRegionCombinations.ClearPanes(AFrom: TCombinationPaneKind);
var
  LKind: TCombinationPaneKind;
begin
  for LKind := AFrom to High(TCombinationPaneKind) do
  begin
    if FEditPane = LKind then
    begin
      FEditCol := C_NO_CELL;
      FEditRow := C_NO_CELL;
    end;
    FPanes[LKind] := Default(TCombinationPaneData);
    case LKind of
      cpCities:
        FCityID := C_NO_ID;
      cpRegions:
        begin
          FRegionID   := C_NO_ID;
          FRegionToID := C_NO_ID;
        end;
    end;
    FillGrid(LKind);
  end;
  UpdateButtons;
end;

procedure TfrmRegionCombinations.LoadPane(AKind: TCombinationPaneKind; ASelectID: Integer);
var
  LClient: THVApiClient;
  LEntity: string;
  LFilterJson: string;
  LKind: TCombinationPaneKind;
  LSelf: TfrmRegionCombinations;
  LSelectID: Integer;
begin
  CommitEdit;
  LFilterJson := FilterJson(AKind);
  ClearPanes(AKind);
  LClient   := TAppContext.Client;
  LEntity   := C_PANES[AKind].Entity;
  LKind     := AKind;
  LSelectID := ASelectID;
  LSelf     := Self;
  lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(LEntity, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.PaneLoaded(LKind, AJson, AError, LSelectID);
    end);
end;

// Okunan satırlar tabloya yazılır; ASelectID numaralı kayıt (yoksa ilk satır) seçilir ve alt tablo okunur.
procedure TfrmRegionCombinations.PaneLoaded(AKind: TCombinationPaneKind; const AJson: string; const AError: string;
  ASelectID: Integer);
var
  LEntry: Integer;
  LIndex: Integer;
begin
  if AError <> '' then
  begin
    lblInfo.Caption := AError;
    Exit;
  end;
  lblInfo.Caption := '';
  ReadPane(AKind, AJson);
  FillGrid(AKind);
  LEntry := C_NO_ENTRY;
  for LIndex := 0 to High(FPanes[AKind].IDs) do
  begin
    if (LEntry = C_NO_ENTRY) and (FPanes[AKind].IDs[LIndex] = ASelectID) then
      LEntry := LIndex;
  end;
  if (LEntry = C_NO_ENTRY) and (Length(FPanes[AKind].IDs) > 0) then
    LEntry := 0;
  if LEntry <> C_NO_ENTRY then
  begin
    FSelecting := True;
    try
      GridOf(AKind).Row := C_FIXED_ROWS + LEntry;
    finally
      FSelecting := False;
    end;
  end;
  if AKind < High(TCombinationPaneKind) then
    LoadChildren(AKind, LEntry);
  UpdateButtons;
end;

// AKind tablosunda AEntry satırı seçildi: alt tablo bu satıra göre okunur (satır yoksa boşaltılır).
procedure TfrmRegionCombinations.LoadChildren(AKind: TCombinationPaneKind; AEntry: Integer);
var
  LChild: TCombinationPaneKind;
  LKey: Integer;
begin
  if AKind = High(TCombinationPaneKind) then
    Exit;
  LChild := Succ(AKind);
  LKey   := C_NO_ID;
  if AEntry <> C_NO_ENTRY then
    LKey := FPanes[AKind].Keys[AEntry];
  if AKind = cpCities then
    FCityID := LKey
  else
  begin
    FRegionID   := LKey;
    FRegionToID := C_NO_ID;
    if AEntry <> C_NO_ENTRY then
      FRegionToID := FPanes[AKind].KeysTo[AEntry];
  end;
  if LKey = C_NO_ID then
    ClearPanes(LChild)
  else
    LoadPane(LChild, C_NO_ID);
end;

procedure TfrmRegionCombinations.ReadPane(AKind: TCombinationPaneKind; const AJson: string);
var
  LCol: Integer;
  LEntry: Integer;
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LRoot: TJSONValue;
begin
  FPanes[AKind] := Default(TCombinationPaneData);
  LRoot := TJSONObject.ParseJSONValue(AJson);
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
          LEntry := Length(FPanes[AKind].IDs);
          FPanes[AKind].IDs    := FPanes[AKind].IDs + [TJsonHelper.Int(LItem, C_PANES[AKind].IDField)];
          FPanes[AKind].Keys   := FPanes[AKind].Keys + [TJsonHelper.Int(LItem, C_PANES[AKind].KeyField)];
          FPanes[AKind].KeysTo := FPanes[AKind].KeysTo + [TJsonHelper.Int(LItem, C_PANES[AKind].KeyToField)];
          SetLength(FPanes[AKind].Cells, LEntry + 1);
          SetLength(FPanes[AKind].Cells[LEntry], Length(FColumns[AKind]));
          for LCol := 0 to High(FColumns[AKind]) do
            FPanes[AKind].Cells[LEntry][LCol] := TJsonHelper.Str(LItem, C_COLUMNS[FColumns[AKind][LCol]].Field);
        end;
      end;
    end;
  finally
    LRoot.Free;
  end;
end;

// Satır / sütun sayısı değişirken grid seçimi kendiliğinden kayabilir: bu seçim alt tabloyu okutmaz.
procedure TfrmRegionCombinations.FillGrid(AKind: TCombinationPaneKind);
var
  LCol: Integer;
  LGrid: TStringGrid;
  LSelecting: Boolean;
begin
  LGrid      := GridOf(AKind);
  LSelecting := FSelecting;
  FSelecting := True;
  try
    LGrid.ColCount := Max(1, Length(FColumns[AKind]));
    LGrid.RowCount := C_FIXED_ROWS + Max(1, Length(FPanes[AKind].IDs));
    LGrid.Row      := C_FIXED_ROWS;
    for LCol := 0 to High(FColumns[AKind]) do
      LGrid.ColWidths[LCol] := MulDiv(C_COLUMNS[FColumns[AKind][LCol]].Width, CurrentPPI, C_BASE_PPI);
  finally
    FSelecting := LSelecting;
  end;
  LGrid.Invalidate;
end;

// Düzenlenen hücre kaydedilir (metin değiştiyse). Başka hücre seçilince, tablodan çıkınca ve tablo yeniden
// okunmadan önce çağrılır.
procedure TfrmRegionCombinations.CommitEdit;
var
  LCol: Integer;
  LEntry: Integer;
  LKind: TCombinationPaneKind;
  LText: string;
begin
  if (FEditCol = C_NO_CELL) or (FEditRow = C_NO_CELL) or (csDestroying in ComponentState) then
    Exit;
  LKind    := FEditPane;
  LEntry   := RowIndex(LKind, FEditRow);
  LCol     := FEditCol;
  LText    := Trim(FEditText);
  FEditCol := C_NO_CELL;
  FEditRow := C_NO_CELL;
  if (LEntry <> C_NO_ENTRY) and (LCol <= High(FColumns[LKind])) and
    (LText <> FPanes[LKind].Cells[LEntry][LCol]) then
    SaveCell(LKind, LEntry, LCol, LText)
  else
    GridOf(LKind).Invalidate;
end;

// Yalnızca değişen alan gönderilir (UPDATE gönderilmeyen alanları korur; Sql\062). Değer geçersizse ya da
// kaydedilemezse hücre eski değeriyle kalır ve hata başlıkta gösterilir.
procedure TfrmRegionCombinations.SaveCell(AKind: TCombinationPaneKind; AEntry: Integer; ACol: Integer;
  const AText: string);
var
  LClient: THVApiClient;
  LCol: Integer;
  LColumn: TPaneColumn;
  LData: TJSONObject;
  LDataJson: string;
  LDecimal: Double;
  LEntity: string;
  LEntry: Integer;
  LID: Integer;
  LInteger: Integer;
  LKind: TCombinationPaneKind;
  LSelf: TfrmRegionCombinations;
  LShown: string;
  LTime: string;
  LValid: Boolean;
begin
  LColumn := C_COLUMNS[FColumns[AKind][ACol]];
  LData   := TJSONObject.Create;
  try
    case LColumn.Kind of
      ckInteger:
        begin
          LValid := TryStrToInt(AText, LInteger) and (LInteger >= 0);
          if LValid then
          begin
            LShown := IntToStr(LInteger);
            LData.AddPair(LColumn.Field, TJSONNumber.Create(LInteger));
          end
          else
            lblInfo.Caption := TLocalizer.Caption(C_CAP_INVALID_NUMBER, 'Enter a whole number (0 or more).');
        end;
      ckTime:
        begin
          LValid := NormalizeTime(AText, LTime);
          LShown := LTime;
          if LValid then
            LData.AddPair(LColumn.Field, LTime)
          else
            lblInfo.Caption := TLocalizer.Caption(C_CAP_INVALID_TIME, 'Enter the duration as HH:MM.');
        end;
      ckDecimal:
        begin
          LValid := TryStrToFloat(StringReplace(AText, ',', '.', []), LDecimal, TFormatSettings.Invariant) and
            (LDecimal >= 0);
          if LValid then
          begin
            LShown := FloatToStr(LDecimal, TFormatSettings.Invariant);
            LData.AddPair(LColumn.Field, TJSONNumber.Create(LDecimal));
          end
          else
            lblInfo.Caption := TLocalizer.Caption(C_CAP_INVALID_DECIMAL, 'Enter a number (0 or more).');
        end;
    else
      LValid := False;
    end;
    LDataJson := LData.ToJSON;
  finally
    LData.Free;
  end;
  GridOf(AKind).Invalidate;
  if not LValid then
    Exit;
  LClient := TAppContext.Client;
  LEntity := C_PANES[AKind].Entity;
  LID     := FPanes[AKind].IDs[AEntry];
  LKind   := AKind;
  LEntry  := AEntry;
  LCol    := ACol;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(LEntity, LID, LDataJson));
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.lblInfo.Caption := AError
      else
      begin
        // Tablo bu arada yeniden okunduysa satır başka kayıt olabilir.
        if (LEntry <= High(LSelf.FPanes[LKind].IDs)) and (LSelf.FPanes[LKind].IDs[LEntry] = LID) then
          LSelf.FPanes[LKind].Cells[LEntry][LCol] := LShown;
        LSelf.lblInfo.Caption := TLocalizer.Caption(C_CAP_SAVED, 'Saved.');
      end;
      LSelf.GridOf(LKind).Invalidate;
    end);
end;

// Yeni bölge / alt bölge: seçim listesinden seçilen kayıt kendisiyle kombinasyon olarak gönderilir (çıkış = varış);
// sunucu şehrin diğer bölge / alt bölgeleriyle eksik kombinasyonları ekler. Tablo yeniden okunur.
procedure TfrmRegionCombinations.AddRecord(AKind: TCombinationPaneKind);
var
  LClient: THVApiClient;
  LData: TJSONObject;
  LDataJson: string;
  LEntity: string;
  LKind: TCombinationPaneKind;
  LLookup: TEntityLookup;
  LPickedID: Integer;
  LSelf: TfrmRegionCombinations;
  LTitle: string;
begin
  CommitEdit;
  if Busy or not CanChange(C_ACTION_CREATE) then
    Exit;
  LLookup := Default(TEntityLookup);
  LLookup.Entity       := C_PANES[AKind].Entity;
  LLookup.Field        := C_PANES[AKind].KeyField;
  LLookup.TargetEntity := C_ENTITY_GEOGRAPHICS;
  LLookup.FilterField  := C_FIELD_UPPER;
  case AKind of
    cpRegions:
      begin
        if FCityID = C_NO_ID then
          Exit;
        LLookup.TargetType  := C_GEO_REGION;
        LLookup.FilterValue := FCityID;
        LTitle := TLocalizer.Caption(C_CAP_ADD_REGION, 'Add Region');
      end;
    cpSubRegions:
      begin
        if FRegionID = C_NO_ID then
          Exit;
        LLookup.TargetType  := C_GEO_SUBREGION;
        LLookup.FilterValue := FRegionID;
        LTitle := TLocalizer.Caption(C_CAP_ADD_SUBREGION, 'Add Sub Region');
      end;
  else
    Exit;
  end;
  LPickedID := C_NO_ID;
  if not TfrmEntityPicker.Execute(LLookup, LTitle, LPickedID) or (LPickedID = C_NO_ID) then
    Exit;
  LData := TJSONObject.Create;
  try
    if AKind = cpRegions then
    begin
      LData.AddPair(C_FIELD_CITY, TJSONNumber.Create(FCityID));
      LData.AddPair(C_FIELD_REGION, TJSONNumber.Create(LPickedID));
      LData.AddPair(C_FIELD_REGION_TO, TJSONNumber.Create(LPickedID));
    end
    else
    begin
      LData.AddPair(C_FIELD_SUB_FROM, TJSONNumber.Create(LPickedID));
      LData.AddPair(C_FIELD_SUB_TO, TJSONNumber.Create(LPickedID));
    end;
    LDataJson := LData.ToJSON;
  finally
    LData.Free;
  end;
  LClient := TAppContext.Client;
  LEntity := C_PANES[AKind].Entity;
  LKind   := AKind;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(LEntity, C_NEW_RECORD, LDataJson));
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.lblInfo.Caption := AError
      else
        LSelf.LoadPane(LKind, StrToIntDef(AResult, C_NO_ID));
    end);
end;

procedure TfrmRegionCombinations.btnRefreshClick(Sender: TObject);
begin
  if not Busy then
    LoadPane(cpCities, FCityID);
end;

procedure TfrmRegionCombinations.btnAddClick(Sender: TObject);
begin
  if Sender = btnRegionAdd then
    AddRecord(cpRegions)
  else if Sender = btnSubRegionAdd then
    AddRecord(cpSubRegions);
end;

// Satır değişince alt tablolar yeniden okunur; sunucu beklenirken satır değiştirilemez.
procedure TfrmRegionCombinations.grdSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
var
  LGrid: TStringGrid;
  LKind: TCombinationPaneKind;
  LRowChanged: Boolean;
begin
  LKind       := PaneOf(Sender);
  LGrid       := GridOf(LKind);
  LRowChanged := ARow <> LGrid.Row;
  if LRowChanged and not FSelecting and Busy then
  begin
    CanSelect := False;
    Exit;
  end;
  if (LKind <> FEditPane) or (ACol <> FEditCol) or (ARow <> FEditRow) then
    CommitEdit;
  if LRowChanged and not FSelecting and (LKind < High(TCombinationPaneKind)) then
    LoadChildren(LKind, RowIndex(LKind, ARow));
  ApplyEditing(LKind, ACol, ARow);
  LGrid.Invalidate;
  UpdateButtons;
end;

procedure TfrmRegionCombinations.grdGetEditText(Sender: TObject; ACol, ARow: LongInt; var Value: string);
var
  LEntry: Integer;
  LKind: TCombinationPaneKind;
begin
  LKind  := PaneOf(Sender);
  LEntry := RowIndex(LKind, ARow);
  Value  := '';
  if (LKind = FEditPane) and (ACol = FEditCol) and (ARow = FEditRow) then
    Value := FEditText
  else if (LEntry <> C_NO_ENTRY) and (ACol >= 0) and (ACol <= High(FColumns[LKind])) then
    Value := FPanes[LKind].Cells[LEntry][ACol];
end;

procedure TfrmRegionCombinations.grdSetEditText(Sender: TObject; ACol, ARow: LongInt; const Value: string);
begin
  FEditPane := PaneOf(Sender);
  FEditCol  := ACol;
  FEditRow  := ARow;
  FEditText := Value;
end;

procedure TfrmRegionCombinations.grdExit(Sender: TObject);
begin
  CommitEdit;
end;

procedure TfrmRegionCombinations.grdDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect;
  AState: TGridDrawState);
var
  LAlign: Cardinal;
  LColumn: TPaneColumn;
  LEntry: Integer;
  LGrid: TStringGrid;
  LKind: TCombinationPaneKind;
  LText: string;
  LTextRect: TRect;
begin
  LKind  := PaneOf(Sender);
  LGrid  := GridOf(LKind);
  LEntry := RowIndex(LKind, ARow);
  LGrid.Canvas.Brush.Style := bsSolid;
  if ARow < C_FIXED_ROWS then
    LGrid.Canvas.Brush.Color := C_NAV_COLOR_PANE
  else if (LEntry <> C_NO_ENTRY) and (ARow = LGrid.Row) then
    LGrid.Canvas.Brush.Color := C_NAV_COLOR_SELECTED
  else
    LGrid.Canvas.Brush.Color := C_NAV_COLOR_CARD;
  LGrid.Canvas.FillRect(ARect);
  // DefaultDrawing kapalıyken tuval tablonun yazı tipini kendiliğinden almaz.
  LGrid.Canvas.Font.Assign(LGrid.Font);
  LGrid.Canvas.Font.Color := C_NAV_COLOR_TEXT;
  if (ACol < 0) or (ACol > High(FColumns[LKind])) then
    Exit;
  LColumn := C_COLUMNS[FColumns[LKind][ACol]];
  LText   := '';
  if ARow < C_FIXED_ROWS then
    LText := TLocalizer.Caption(LColumn.CaptionID, LColumn.Caption)
  else if LEntry <> C_NO_ENTRY then
  begin
    // Kaydedilmeyi bekleyen metin, kayıttaki değerin yerine gösterilir.
    if (LKind = FEditPane) and (ACol = FEditCol) and (ARow = FEditRow) then
      LText := FEditText
    else
      LText := FPanes[LKind].Cells[LEntry][ACol];
  end;
  LAlign := DT_LEFT;
  if (ARow >= C_FIXED_ROWS) and (LColumn.Kind <> ckText) then
    LAlign := DT_RIGHT;
  LTextRect := ARect;
  InflateRect(LTextRect, -MulDiv(C_TEXT_MARGIN, CurrentPPI, C_BASE_PPI), 0);
  DrawText(LGrid.Canvas.Handle, PChar(LText), Length(LText), LTextRect,
    DT_SINGLELINE or DT_VCENTER or LAlign or DT_END_ELLIPSIS or DT_NOPREFIX);
end;

end.
