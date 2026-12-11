unit fRouteSettings;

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
  /// Ekranın dört tablosu: sol üstte havalimanları ya da güzergahlar (sahip), sol altta seçili sahibin bölgeleri,
  /// sağ üstte seçili bölgenin alt bölgeleri, sağ altta seçili alt bölgenin otelleri.
  TRoutePaneKind = (pkOwners, pkRegions, pkSubRegions, pkHotels);

  /// Bir tablonun sunucudan okunan satırları. Cells[satır][sütun] tabloda görünen metindir.
  TRoutePaneData = record
    /// Kayıt numarası (sahip listesinde havalimanının GeographicID'si).
    IDs: TArray<Integer>;
    /// Alt tabloyu süzen ya da yeni kayıtta gönderilen numara: OwnerID / RegionID / SubRegionID / HotelID.
    Keys: TArray<Integer>;
    /// Sahip listesinde havalimanının şehri (CityID; güzergahta güzergahın havalimanının şehri): bölge seçimi bu
    /// şehrin bölgelerinden yapılır.
    Cities: TArray<Integer>;
    Cells: TArray<TArray<string>>;
  end;

  /// Havaalanı Bölge Ayarları (12260, Type 103; Sql\059) ve Rota Ayarları (10224, Type 101; Sql\060): eski ekranın
  /// düzeni (kullanıcı kararı 06.12.2026). Transfer ayarları (RouteRegions / RouteSubRegions / RouteHotels) tek
  /// ekranda, dört tabloda düzenlenir: havalimanı (101'de güzergah) > bölge > alt bölge > otel. Bir tabloda satır
  /// seçilince alttaki tablolar o satıra göre yeniden okunur. Sıra, süre, kilometre, çarpan, ters sıralama ve zone
  /// hücrede değiştirilir; hücreden çıkınca yalnızca o alan kaydedilir (UPDATE gönderilmeyen alanları korur).
  /// "Bölge Ekle" havalimanının (101'de güzergahın havalimanının) şehrindeki
  /// bölgelerden ("Farklı şehir" işaretliyse tüm operasyonel bölgelerden) seçtirir; sunucu bölgenin alt bölgelerini
  /// ve otellerini de ekler. "Alt Bölge Ekle" seçili bölgenin, "Otel Ekle" seçili alt bölgenin kayıtlarından seçtirir.
  /// "Listeden sil" seçili satırı (bölge ve alt bölgede altındaki kayıtlarla birlikte) siler. Tag = FormID.
  TfrmRouteSettings = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    btnRefresh: TButton;
    pnlLeft: TPanel;
    pnlOwners: TPanel;
    grdOwners: TStringGrid;
    pnlRegions: TPanel;
    pnlRegionTools: TPanel;
    btnRegionDelete: TButton;
    chkOtherCity: TCheckBox;
    btnRegionAdd: TButton;
    grdRegions: TStringGrid;
    pnlRight: TPanel;
    pnlSubRegions: TPanel;
    pnlSubRegionTools: TPanel;
    btnSubRegionDelete: TButton;
    btnSubRegionAdd: TButton;
    grdSubRegions: TStringGrid;
    pnlHotels: TPanel;
    pnlHotelTools: TPanel;
    btnHotelDelete: TButton;
    btnHotelAdd: TButton;
    grdHotels: TStringGrid;
    procedure FormResize(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnAddClick(Sender: TObject);
    procedure btnDeleteClick(Sender: TObject);
    procedure grdDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure grdExit(Sender: TObject);
    procedure grdGetEditText(Sender: TObject; ACol, ARow: LongInt; var Value: string);
    procedure grdSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
    procedure grdSetEditText(Sender: TObject; ACol, ARow: LongInt; const Value: string);
  strict private
    /// Sunucudan yanıtı beklenen istek sayısı.
    FPending: Integer;
    FRecordType: Integer;
    FPanes: array[TRoutePaneKind] of TRoutePaneData;
    /// Tabloların sütunları: C_COLUMNS içindeki sıralar.
    FColumns: array[TRoutePaneKind] of TArray<Integer>;
    /// Alt tabloları süzen seçimler (0 = seçim yok).
    /// Sahip: 103'te havalimanı, 101'de güzergah; şehri bölge seçiminin süzgecidir.
    FOwnerID: Integer;
    FOwnerCity: Integer;
    FRegionID: Integer;
    FSubRegionID: Integer;
    /// Düzenlenmekte olan hücre: tablo, grid koordinatı (-1 = yok) ve yazılan metin.
    FEditPane: TRoutePaneKind;
    FEditCol: Integer;
    FEditRow: Integer;
    FEditText: string;
    /// Programın yaptığı satır seçimi alt tabloları yeniden okutmaz.
    FSelecting: Boolean;
    procedure AddRecord(AKind: TRoutePaneKind);
    procedure ApplyEditing(AKind: TRoutePaneKind; ACol: Integer; ARow: Integer);
    function CanChange(AAction: Integer): Boolean;
    procedure ClearPanes(AFrom: TRoutePaneKind);
    procedure CommitEdit;
    procedure DeleteRecord(AKind: TRoutePaneKind);
    procedure FillGrid(AKind: TRoutePaneKind);
    function FilterJson(AKind: TRoutePaneKind): string;
    function GridOf(AKind: TRoutePaneKind): TStringGrid;
    function HeaderText(AColumn: Integer): string;
    function OwnerField: string;
    procedure LoadChildren(AKind: TRoutePaneKind; AEntry: Integer);
    procedure LoadPane(AKind: TRoutePaneKind; ASelectID: Integer);
    function PaneOf(AGrid: TObject): TRoutePaneKind;
    procedure PaneLoaded(AKind: TRoutePaneKind; const AJson: string; const AError: string; ASelectID: Integer);
    procedure ReadPane(AKind: TRoutePaneKind; const AJson: string);
    function RowIndex(AKind: TRoutePaneKind; AGridRow: Integer): Integer;
    procedure RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
    procedure SaveCell(AKind: TRoutePaneKind; AEntry: Integer; ACol: Integer; const AText: string);
    procedure SetPending(ADelta: Integer);
    procedure Setup(AFormID: Integer; const ATitle: string; ARecordType: Integer);
    procedure UpdateButtons;
  strict private
    // Açık formlar: arka plandaki isteğin sonucu, form bu arada serbest kaldıysa uygulanmaz.
    class var FLive: TList<TfrmRouteSettings>;
    class constructor CreateLive;
    class destructor DestroyLive;
    class function IsLive(AForm: TfrmRouteSettings): Boolean; static;
  public
    /// Sayfa bu ekranda açılıyor mu: routeregions tablosunun Type 103 (12260) ve Type 101 (10224) sayfaları.
    class function Supports(const AEntity: string; ARecordType: Integer): Boolean; static;
    /// Ekranı AParent içine gömülü açar. Dönen formun sahibi AParent'tır; çağıran, Busy True iken formu serbest
    /// bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; AFormID: Integer; const ATitle: string;
      ARecordType: Integer): TfrmRouteSettings; static;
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
  fEntityPicker,
  fMessage;

type
  TCellKind = (ckText, ckInteger, ckTime, ckDecimal);

  /// Bir tablonun sunucudaki adı, kayıt numarası ve alt tabloyu süzen (yeni kayıtta gönderilen) alanı.
  TPaneInfo = record
    Entity: string;
    IDField: string;
    KeyField: string;
  end;

  /// Tablo sütunu: liste yordamının kolonu, başlığı (CaptionID), 96 DPI genişliği ve düzenleme biçimi
  /// (ckText düzenlenmez).
  TPaneColumn = record
    Pane: TRoutePaneKind;
    Field: string;
    CaptionID: Integer;
    Caption: string;
    Width: Integer;
    Kind: TCellKind;
  end;

const
  C_ENTITY_ROUTE_SETTINGS = 'routeregions';
  C_TYPE_AIRPORT          = 103;
  C_TYPE_ROUTE            = 101;
  C_PANES: array[TRoutePaneKind] of TPaneInfo = (
    (Entity: 'routeregions'; IDField: 'OwnerID'; KeyField: 'OwnerID'),
    (Entity: 'routeregions'; IDField: 'RouteRegionsID'; KeyField: 'RegionID'),
    (Entity: 'routesubregions'; IDField: 'RouteSubRegionsID'; KeyField: 'SubRegionID'),
    (Entity: 'routehotels'; IDField: 'RouteHotelsID'; KeyField: 'HotelID'));
  C_COLUMNS: array[0..27] of TPaneColumn = (
    (Pane: pkOwners; Field: 'OwnerName'; CaptionID: 10540; Caption: 'Airport'; Width: 220; Kind: ckText),
    (Pane: pkOwners; Field: 'OwnerCode'; CaptionID: 10615; Caption: 'Code'; Width: 70; Kind: ckText),
    (Pane: pkOwners; Field: 'OwnerID'; CaptionID: 10832; Caption: 'Record Id'; Width: 80; Kind: ckText),
    (Pane: pkOwners; Field: 'UpperName'; CaptionID: 10665; Caption: 'City'; Width: 150; Kind: ckText),
    (Pane: pkRegions; Field: 'RegionName'; CaptionID: 10538; Caption: 'Region'; Width: 170; Kind: ckText),
    (Pane: pkRegions; Field: 'RouteRegionsID'; CaptionID: 10832; Caption: 'Record Id'; Width: 70; Kind: ckText),
    (Pane: pkRegions; Field: 'Order'; CaptionID: 18967; Caption: 'Order'; Width: 60; Kind: ckInteger),
    (Pane: pkRegions; Field: 'Time'; CaptionID: 11928; Caption: 'Duration'; Width: 70; Kind: ckTime),
    (Pane: pkRegions; Field: 'Kilometer'; CaptionID: 11926; Caption: 'Kilometer'; Width: 75; Kind: ckInteger),
    (Pane: pkRegions; Field: 'Multiply'; CaptionID: 16413; Caption: 'Multiply'; Width: 70; Kind: ckDecimal),
    (Pane: pkRegions; Field: 'ReturnOrder'; CaptionID: 12796; Caption: 'Reverse Order'; Width: 95; Kind: ckInteger),
    (Pane: pkRegions; Field: 'Option'; CaptionID: 23274; Caption: 'Zone'; Width: 60; Kind: ckInteger),
    (Pane: pkRegions; Field: 'CityName'; CaptionID: 10665; Caption: 'City'; Width: 120; Kind: ckText),
    (Pane: pkSubRegions; Field: 'SubRegionName'; CaptionID: 10539; Caption: 'Sub Region'; Width: 170; Kind: ckText),
    (Pane: pkSubRegions; Field: 'RouteSubRegionsID'; CaptionID: 10832; Caption: 'Record Id'; Width: 70;
     Kind: ckText),
    (Pane: pkSubRegions; Field: 'Order'; CaptionID: 18967; Caption: 'Order'; Width: 60; Kind: ckInteger),
    (Pane: pkSubRegions; Field: 'Time'; CaptionID: 11928; Caption: 'Duration'; Width: 70; Kind: ckTime),
    (Pane: pkSubRegions; Field: 'Kilometer'; CaptionID: 11926; Caption: 'Kilometer'; Width: 75; Kind: ckInteger),
    (Pane: pkSubRegions; Field: 'Multiply'; CaptionID: 16413; Caption: 'Multiply'; Width: 70; Kind: ckDecimal),
    (Pane: pkSubRegions; Field: 'ReturnOrder'; CaptionID: 12796; Caption: 'Reverse Order'; Width: 95;
     Kind: ckInteger),
    (Pane: pkSubRegions; Field: 'Option'; CaptionID: 23274; Caption: 'Zone'; Width: 60; Kind: ckInteger),
    (Pane: pkSubRegions; Field: 'RegionName'; CaptionID: 10538; Caption: 'Region'; Width: 120; Kind: ckText),
    (Pane: pkHotels; Field: 'HotelName'; CaptionID: 10740; Caption: 'Hotel'; Width: 240; Kind: ckText),
    (Pane: pkHotels; Field: 'Order'; CaptionID: 18967; Caption: 'Order'; Width: 60; Kind: ckInteger),
    (Pane: pkHotels; Field: 'Time'; CaptionID: 11928; Caption: 'Duration'; Width: 70; Kind: ckTime),
    (Pane: pkHotels; Field: 'Kilometer'; CaptionID: 11926; Caption: 'Kilometer'; Width: 75; Kind: ckInteger),
    (Pane: pkHotels; Field: 'Multiply'; CaptionID: 16413; Caption: 'Multiply'; Width: 70; Kind: ckDecimal),
    (Pane: pkHotels; Field: 'ReturnOrder'; CaptionID: 12796; Caption: 'Reverse Order'; Width: 95;
     Kind: ckInteger));
  C_FIELD_ITEMS     = 'items';
  C_FIELD_LANGUAGE  = 'Language';
  C_FIELD_TYPE      = 'Type';
  C_FIELD_VIEW      = 'View';
  C_FIELD_AIRPORT   = 'AirportID';
  C_FIELD_ROUTE     = 'RouteID';
  C_FIELD_REGION    = 'RegionID';
  C_FIELD_SUBREGION = 'SubRegionID';
  C_FIELD_UPPER     = 'UpperID';
  C_FIELD_CITY      = 'CityID';
  C_FIELD_OWNER_NAME = 'OwnerName';
  C_FIELD_UPPER_NAME = 'UpperName';
  C_FIELD_LEVEL     = 'Level';
  C_VIEW_OWNERS     = 1;
  C_NO_OWNER        = 0;
  C_NEW_RECORD      = 0;
  C_NO_ID           = 0;
  C_NO_ENTRY        = -1;
  C_NO_CELL         = -1;
  C_FIXED_ROWS      = 1;
  // Seçim listeleri (TfrmEntityPicker): bölge 1114 ve alt bölge 1115 üst kayda (UpperID) göre, "Farklı şehir"
  // işaretliyse operasyonel bölgeler (Level 1); oteller alt bölgeye göre.
  C_ENTITY_GEOGRAPHICS = 'geographics';
  C_ENTITY_HOTELS      = 'hotels';
  C_GEO_REGION         = 1114;
  C_GEO_SUBREGION      = 1115;
  C_LEVEL_OPERATIONAL  = 1;
  C_CAP_ADD_REGION     = 10223;   // Add Region
  C_CAP_ADD_SUBREGION  = 23134;   // Add Sub Region
  C_CAP_ADD_HOTEL      = 10224;   // Add Hotel
  C_CAP_LOADING        = 23713;   // Loading... (035)
  // 064_operation_route_captions.sql ile eklenen caption kayıtları
  C_CAP_OTHER_CITY     = 23723;   // Different city
  C_CAP_INVALID_NUMBER = 23724;   // Enter a whole number (0 or more).
  C_CAP_INVALID_TIME   = 23725;   // Enter the duration as HH:MM.
  C_CAP_INVALID_DECIMAL = 23726;  // Enter a number (0 or more).
  C_CAP_SAVED          = 23727;   // Saved.
  C_CAP_ROUTE          = 10541;   // Route
  C_CAP_AIRPORT        = 10540;   // Airport
  C_MESSAGE_CONFIRM_DELETE = 20882;   // silme onayı (fBaseEdit ile aynı)
  C_CONFIRM_FOCUS_NO       = 2;
  C_ACTION_CREATE   = 0;
  C_ACTION_UPDATE   = 1;
  C_ACTION_DELETE   = 2;
  C_BASE_PPI        = 96;
  C_TEXT_MARGIN     = 6;
  C_OWNERS_SHARE    = 40;   // sol tarafta havalimanı listesinin yüksekliği (%)
  C_PERCENT         = 100;
  C_MAX_HOUR        = 23;
  C_MAX_MINUTE      = 59;
  C_TIME_SEPARATOR  = ':';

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

{ TfrmRouteSettings }

class constructor TfrmRouteSettings.CreateLive;
begin
  FLive := TList<TfrmRouteSettings>.Create;
end;

class destructor TfrmRouteSettings.DestroyLive;
begin
  FreeAndNil(FLive);
end;

class function TfrmRouteSettings.IsLive(AForm: TfrmRouteSettings): Boolean;
begin
  Result := (FLive <> nil) and FLive.Contains(AForm);
end;

procedure TfrmRouteSettings.AfterConstruction;
begin
  inherited;
  if FLive <> nil then
    FLive.Add(Self);
end;

// Kapanış: tablolar yok edilirken düzenleyici kapanır ve OnSetEditText / OnExit gelir; bu sırada kayıt isteği
// başlatılmasın diye olaylar önce ayrılır (TfrmMappingMatrix ile aynı).
destructor TfrmRouteSettings.Destroy;
var
  LKind: TRoutePaneKind;
begin
  if FLive <> nil then
    FLive.Remove(Self);
  for LKind := Low(TRoutePaneKind) to High(TRoutePaneKind) do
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

class function TfrmRouteSettings.Supports(const AEntity: string; ARecordType: Integer): Boolean;
begin
  Result := SameText(AEntity, C_ENTITY_ROUTE_SETTINGS) and
    ((ARecordType = C_TYPE_AIRPORT) or (ARecordType = C_TYPE_ROUTE));
end;

class function TfrmRouteSettings.CreateEmbedded(AParent: TWinControl; AFormID: Integer; const ATitle: string;
  ARecordType: Integer): TfrmRouteSettings;
begin
  Result := TfrmRouteSettings.Create(AParent);
  try
    Result.BorderStyle := bsNone;
    Result.Parent      := AParent;
    Result.Align       := alClient;
    Result.Setup(AFormID, ATitle, ARecordType);
    Result.Visible := True;
  except
    Result.Free;
    raise;
  end;
end;

function TfrmRouteSettings.Busy: Boolean;
begin
  Result := FPending > 0;
end;

procedure TfrmRouteSettings.Setup(AFormID: Integer; const ATitle: string; ARecordType: Integer);
var
  LIndex: Integer;
  LKind: TRoutePaneKind;
begin
  // Tag = FormID: başlık ve yetki bu numaradan gelir.
  Tag         := AFormID;
  FRecordType := ARecordType;
  FEditCol    := C_NO_CELL;
  FEditRow    := C_NO_CELL;
  for LIndex := Low(C_COLUMNS) to High(C_COLUMNS) do
    FColumns[C_COLUMNS[LIndex].Pane] := FColumns[C_COLUMNS[LIndex].Pane] + [LIndex];
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlRegionTools, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlSubRegionTools, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlHotelTools, C_NAV_COLOR_CONTENT);
  lblTitle.Caption     := ATitle;
  lblInfo.Font.Color   := C_NAV_COLOR_SUBTLE;
  chkOtherCity.Caption := TLocalizer.Caption(C_CAP_OTHER_CITY, 'Different city');
  for LKind := Low(TRoutePaneKind) to High(TRoutePaneKind) do
    FillGrid(LKind);
  FormResize(Self);
  LoadPane(pkOwners, C_NO_ID);
end;

function TfrmRouteSettings.GridOf(AKind: TRoutePaneKind): TStringGrid;
begin
  case AKind of
    pkOwners:     Result := grdOwners;
    pkRegions:    Result := grdRegions;
    pkSubRegions: Result := grdSubRegions;
  else
    Result := grdHotels;
  end;
end;

function TfrmRouteSettings.PaneOf(AGrid: TObject): TRoutePaneKind;
var
  LKind: TRoutePaneKind;
begin
  Result := pkOwners;
  for LKind := Low(TRoutePaneKind) to High(TRoutePaneKind) do
  begin
    if GridOf(LKind) = AGrid then
      Result := LKind;
  end;
end;

// Alt tabloları süzen ve yeni kayıtta gönderilen sahip alanı: 101'de güzergah, 103'te havalimanı.
function TfrmRouteSettings.OwnerField: string;
begin
  if FRecordType = C_TYPE_ROUTE then
    Result := C_FIELD_ROUTE
  else
    Result := C_FIELD_AIRPORT;
end;

// C_COLUMNS[AColumn] sütununun başlığı; 101'de sahip listesi güzergahtır ve üst kaydı havalimanıdır.
function TfrmRouteSettings.HeaderText(AColumn: Integer): string;
var
  LColumn: TPaneColumn;
  LRoutes: Boolean;
begin
  LColumn := C_COLUMNS[AColumn];
  LRoutes := (LColumn.Pane = pkOwners) and (FRecordType = C_TYPE_ROUTE);
  if LRoutes and SameText(LColumn.Field, C_FIELD_OWNER_NAME) then
    Result := TLocalizer.Caption(C_CAP_ROUTE, 'Route')
  else if LRoutes and SameText(LColumn.Field, C_FIELD_UPPER_NAME) then
    Result := TLocalizer.Caption(C_CAP_AIRPORT, 'Airport')
  else
    Result := TLocalizer.Caption(LColumn.CaptionID, LColumn.Caption);
end;

// Grid satırının kayıt sırası; boş ya da başlık satırında C_NO_ENTRY.
function TfrmRouteSettings.RowIndex(AKind: TRoutePaneKind; AGridRow: Integer): Integer;
begin
  Result := C_NO_ENTRY;
  if (AGridRow >= C_FIXED_ROWS) and (AGridRow - C_FIXED_ROWS <= High(FPanes[AKind].IDs)) then
    Result := AGridRow - C_FIXED_ROWS;
end;

// Kayıt eklemek, değiştirmek ya da silmek için yetki (C_ACTION_...).
function TfrmRouteSettings.CanChange(AAction: Integer): Boolean;
begin
  case AAction of
    C_ACTION_CREATE: Result := TUserGrants.Can(Integer(Tag), gaCreate);
    C_ACTION_UPDATE: Result := TUserGrants.Can(Integer(Tag), gaUpdate);
  else
    Result := TUserGrants.Can(Integer(Tag), gaDelete);
  end;
end;

procedure TfrmRouteSettings.FormResize(Sender: TObject);
begin
  // DFM okunurken (kontroller henüz yokken) gelebilir.
  if (pnlLeft = nil) or (pnlRight = nil) or (pnlOwners = nil) or (pnlSubRegions = nil) then
    Exit;
  // Sol ve sağ yarı eşit; solda havalimanı listesi üstte, sağda alt bölgeler ve oteller yarı yarıya.
  pnlLeft.Width        := ClientWidth div 2;
  pnlOwners.Height     := MulDiv(pnlLeft.ClientHeight, C_OWNERS_SHARE, C_PERCENT);
  pnlSubRegions.Height := pnlRight.ClientHeight div 2;
end;

procedure TfrmRouteSettings.UpdateButtons;
var
  LIdle: Boolean;
begin
  LIdle := not Busy;
  btnRefresh.Enabled         := LIdle;
  btnRegionAdd.Enabled       := LIdle and (FOwnerID > 0) and CanChange(C_ACTION_CREATE);
  chkOtherCity.Enabled       := btnRegionAdd.Enabled;
  btnSubRegionAdd.Enabled    := LIdle and (FRegionID > 0) and CanChange(C_ACTION_CREATE);
  btnHotelAdd.Enabled        := LIdle and (FSubRegionID > 0) and CanChange(C_ACTION_CREATE);
  btnRegionDelete.Enabled    := LIdle and (RowIndex(pkRegions, grdRegions.Row) >= 0) and
    CanChange(C_ACTION_DELETE);
  btnSubRegionDelete.Enabled := LIdle and (RowIndex(pkSubRegions, grdSubRegions.Row) >= 0) and
    CanChange(C_ACTION_DELETE);
  btnHotelDelete.Enabled     := LIdle and (RowIndex(pkHotels, grdHotels.Row) >= 0) and CanChange(C_ACTION_DELETE);
end;

procedure TfrmRouteSettings.SetPending(ADelta: Integer);
var
  LKind: TRoutePaneKind;
begin
  FPending := Max(0, FPending + ADelta);
  for LKind := Low(TRoutePaneKind) to High(TRoutePaneKind) do
    ApplyEditing(LKind, GridOf(LKind).Col, GridOf(LKind).Row);
  UpdateButtons;
end;

// Yalnızca sayı / süre sütunları, yetki varsa ve sunucu beklenmiyorsa düzenlenir.
procedure TfrmRouteSettings.ApplyEditing(AKind: TRoutePaneKind; ACol: Integer; ARow: Integer);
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
procedure TfrmRouteSettings.RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
var
  LSelf: TfrmRouteSettings;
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

// Süzgeç: dil, tür ve üst tablodaki seçim. Sahip listesi GetRouteRegionsList @View = 1'dir (Sql\059).
function TfrmRouteSettings.FilterJson(AKind: TRoutePaneKind): string;
var
  LFilter: TJSONObject;
begin
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair(C_FIELD_LANGUAGE, TLocalizer.Language);
    LFilter.AddPair(C_FIELD_TYPE, TJSONNumber.Create(FRecordType));
    case AKind of
      pkOwners:
        LFilter.AddPair(C_FIELD_VIEW, TJSONNumber.Create(C_VIEW_OWNERS));
      pkRegions:
        LFilter.AddPair(OwnerField, TJSONNumber.Create(FOwnerID));
      pkSubRegions:
        begin
          LFilter.AddPair(OwnerField, TJSONNumber.Create(FOwnerID));
          LFilter.AddPair(C_FIELD_REGION, TJSONNumber.Create(FRegionID));
        end;
      pkHotels:
        begin
          LFilter.AddPair(OwnerField, TJSONNumber.Create(FOwnerID));
          LFilter.AddPair(C_FIELD_SUBREGION, TJSONNumber.Create(FSubRegionID));
        end;
    end;
    Result := LFilter.ToJSON;
  finally
    LFilter.Free;
  end;
end;

// AFrom ve altındaki tablolar boşaltılır (üst tabloda seçim yok ya da yeniden okunuyor).
procedure TfrmRouteSettings.ClearPanes(AFrom: TRoutePaneKind);
var
  LKind: TRoutePaneKind;
begin
  for LKind := AFrom to High(TRoutePaneKind) do
  begin
    if FEditPane = LKind then
    begin
      FEditCol := C_NO_CELL;
      FEditRow := C_NO_CELL;
    end;
    FPanes[LKind] := Default(TRoutePaneData);
    case LKind of
      pkOwners:
        begin
          FOwnerID   := C_NO_ID;
          FOwnerCity := C_NO_ID;
        end;
      pkRegions:
        FRegionID := C_NO_ID;
      pkSubRegions:
        FSubRegionID := C_NO_ID;
    end;
    FillGrid(LKind);
  end;
  UpdateButtons;
end;

procedure TfrmRouteSettings.LoadPane(AKind: TRoutePaneKind; ASelectID: Integer);
var
  LClient: THVApiClient;
  LEntity: string;
  LFilterJson: string;
  LKind: TRoutePaneKind;
  LSelf: TfrmRouteSettings;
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
procedure TfrmRouteSettings.PaneLoaded(AKind: TRoutePaneKind; const AJson: string; const AError: string;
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
  if AKind < High(TRoutePaneKind) then
    LoadChildren(AKind, LEntry);
  UpdateButtons;
end;

// AKind tablosunda AEntry satırı seçildi: alt tablo bu satıra göre okunur (satır yoksa boşaltılır).
procedure TfrmRouteSettings.LoadChildren(AKind: TRoutePaneKind; AEntry: Integer);
var
  LChild: TRoutePaneKind;
  LKey: Integer;
begin
  if AKind = High(TRoutePaneKind) then
    Exit;
  LChild := Succ(AKind);
  LKey   := C_NO_ID;
  if AEntry <> C_NO_ENTRY then
    LKey := FPanes[AKind].Keys[AEntry];
  case AKind of
    pkOwners:
      begin
        FOwnerID   := LKey;
        FOwnerCity := C_NO_ID;
        if AEntry <> C_NO_ENTRY then
          FOwnerCity := FPanes[AKind].Cities[AEntry];
      end;
    pkRegions:
      FRegionID := LKey;
    pkSubRegions:
      FSubRegionID := LKey;
  end;
  if LKey = C_NO_ID then
    ClearPanes(LChild)
  else
    LoadPane(LChild, C_NO_ID);
end;

procedure TfrmRouteSettings.ReadPane(AKind: TRoutePaneKind; const AJson: string);
var
  LCol: Integer;
  LEntry: Integer;
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LRoot: TJSONValue;
begin
  FPanes[AKind] := Default(TRoutePaneData);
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
          FPanes[AKind].Cities := FPanes[AKind].Cities + [TJsonHelper.Int(LItem, C_FIELD_CITY)];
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
procedure TfrmRouteSettings.FillGrid(AKind: TRoutePaneKind);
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
procedure TfrmRouteSettings.CommitEdit;
var
  LCol: Integer;
  LEntry: Integer;
  LKind: TRoutePaneKind;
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

// Yalnızca değişen alan gönderilir (UPDATE gönderilmeyen alanları korur; Sql\059). Değer geçersizse ya da
// kaydedilemezse hücre eski değeriyle kalır ve hata başlıkta gösterilir.
procedure TfrmRouteSettings.SaveCell(AKind: TRoutePaneKind; AEntry: Integer; ACol: Integer; const AText: string);
var
  LClient: THVApiClient;
  LColumn: TPaneColumn;
  LData: TJSONObject;
  LDataJson: string;
  LDecimal: Double;
  LEntity: string;
  LEntry: Integer;
  LID: Integer;
  LInteger: Integer;
  LKind: TRoutePaneKind;
  LCol: Integer;
  LSelf: TfrmRouteSettings;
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

// Yeni kayıt: seçim listesinden bölge / alt bölge / otel seçilir, tür + havalimanı + seçilen kayıt gönderilir.
// Kayıt eklenince tablo yeniden okunur ve yeni satır seçilir.
procedure TfrmRouteSettings.AddRecord(AKind: TRoutePaneKind);
var
  LClient: THVApiClient;
  LData: TJSONObject;
  LDataJson: string;
  LEntity: string;
  LKind: TRoutePaneKind;
  LLookup: TEntityLookup;
  LPickedID: Integer;
  LSelf: TfrmRouteSettings;
  LTitle: string;
begin
  CommitEdit;
  if Busy or not CanChange(C_ACTION_CREATE) then
    Exit;
  LLookup := Default(TEntityLookup);
  LLookup.Entity     := C_PANES[AKind].Entity;
  LLookup.Field      := C_PANES[AKind].KeyField;
  LLookup.RecordType := FRecordType;
  case AKind of
    pkRegions:
      begin
        if FOwnerID = C_NO_ID then
          Exit;
        LLookup.TargetEntity := C_ENTITY_GEOGRAPHICS;
        LLookup.TargetType   := C_GEO_REGION;
        if chkOtherCity.Checked or (FOwnerCity = C_NO_ID) then
        begin
          LLookup.FilterField := C_FIELD_LEVEL;
          LLookup.FilterValue := C_LEVEL_OPERATIONAL;
        end
        else
        begin
          LLookup.FilterField := C_FIELD_UPPER;
          LLookup.FilterValue := FOwnerCity;
        end;
        LTitle := TLocalizer.Caption(C_CAP_ADD_REGION, 'Add Region');
      end;
    pkSubRegions:
      begin
        if FRegionID = C_NO_ID then
          Exit;
        LLookup.TargetEntity := C_ENTITY_GEOGRAPHICS;
        LLookup.TargetType   := C_GEO_SUBREGION;
        LLookup.FilterField  := C_FIELD_UPPER;
        LLookup.FilterValue  := FRegionID;
        LTitle := TLocalizer.Caption(C_CAP_ADD_SUBREGION, 'Add Sub Region');
      end;
    pkHotels:
      begin
        if FSubRegionID = C_NO_ID then
          Exit;
        LLookup.TargetEntity := C_ENTITY_HOTELS;
        LLookup.TargetType   := 0;
        LLookup.FilterField  := C_FIELD_SUBREGION;
        LLookup.FilterValue  := FSubRegionID;
        LTitle := TLocalizer.Caption(C_CAP_ADD_HOTEL, 'Add Hotel');
      end;
  else
    Exit;
  end;
  LPickedID := C_NO_ID;
  if not TfrmEntityPicker.Execute(LLookup, LTitle, LPickedID) or (LPickedID = C_NO_ID) then
    Exit;
  LData := TJSONObject.Create;
  try
    LData.AddPair(C_FIELD_TYPE, TJSONNumber.Create(FRecordType));
    // 103: havalimanı gönderilir, güzergah 0; 101: güzergah gönderilir, havalimanını sunucu güzergahtan yazar.
    if FRecordType = C_TYPE_ROUTE then
    begin
      LData.AddPair(C_FIELD_AIRPORT, TJSONNumber.Create(C_NO_OWNER));
      LData.AddPair(C_FIELD_ROUTE, TJSONNumber.Create(FOwnerID));
    end
    else
    begin
      LData.AddPair(C_FIELD_AIRPORT, TJSONNumber.Create(FOwnerID));
      LData.AddPair(C_FIELD_ROUTE, TJSONNumber.Create(C_NO_OWNER));
    end;
    LData.AddPair(C_PANES[AKind].KeyField, TJSONNumber.Create(LPickedID));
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

// Seçili satır silinir; sunucu bölgede alt bölge ve otellerini, alt bölgede otellerini de siler (Sql\057, 059).
procedure TfrmRouteSettings.DeleteRecord(AKind: TRoutePaneKind);
var
  LClient: THVApiClient;
  LEntity: string;
  LEntry: Integer;
  LID: Integer;
  LKind: TRoutePaneKind;
  LSelf: TfrmRouteSettings;
begin
  CommitEdit;
  LEntry := RowIndex(AKind, GridOf(AKind).Row);
  if Busy or (LEntry = C_NO_ENTRY) or not CanChange(C_ACTION_DELETE) then
    Exit;
  if not TfrmMessage.Confirm(C_MESSAGE_CONFIRM_DELETE, C_CONFIRM_FOCUS_NO,
    TLocalizer.Message(C_MESSAGE_CONFIRM_DELETE, 'Delete this record?')) then
    Exit;
  LClient := TAppContext.Client;
  LEntity := C_PANES[AKind].Entity;
  LID     := FPanes[AKind].IDs[LEntry];
  LKind   := AKind;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      LClient.EntityDelete(LEntity, LID);
      Result := '';
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.lblInfo.Caption := AError
      else
        LSelf.LoadPane(LKind, C_NO_ID);
    end);
end;

procedure TfrmRouteSettings.btnRefreshClick(Sender: TObject);
begin
  if not Busy then
    LoadPane(pkOwners, FOwnerID);
end;

procedure TfrmRouteSettings.btnAddClick(Sender: TObject);
begin
  if Sender = btnRegionAdd then
    AddRecord(pkRegions)
  else if Sender = btnSubRegionAdd then
    AddRecord(pkSubRegions)
  else if Sender = btnHotelAdd then
    AddRecord(pkHotels);
end;

procedure TfrmRouteSettings.btnDeleteClick(Sender: TObject);
begin
  if Sender = btnRegionDelete then
    DeleteRecord(pkRegions)
  else if Sender = btnSubRegionDelete then
    DeleteRecord(pkSubRegions)
  else if Sender = btnHotelDelete then
    DeleteRecord(pkHotels);
end;

// Satır değişince alt tablolar yeniden okunur; sunucu beklenirken satır değiştirilemez.
procedure TfrmRouteSettings.grdSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
var
  LGrid: TStringGrid;
  LKind: TRoutePaneKind;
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
  if LRowChanged and not FSelecting and (LKind < High(TRoutePaneKind)) then
    LoadChildren(LKind, RowIndex(LKind, ARow));
  ApplyEditing(LKind, ACol, ARow);
  LGrid.Invalidate;
  UpdateButtons;
end;

procedure TfrmRouteSettings.grdGetEditText(Sender: TObject; ACol, ARow: LongInt; var Value: string);
var
  LEntry: Integer;
  LKind: TRoutePaneKind;
begin
  LKind  := PaneOf(Sender);
  LEntry := RowIndex(LKind, ARow);
  Value  := '';
  if (LKind = FEditPane) and (ACol = FEditCol) and (ARow = FEditRow) then
    Value := FEditText
  else if (LEntry <> C_NO_ENTRY) and (ACol >= 0) and (ACol <= High(FColumns[LKind])) then
    Value := FPanes[LKind].Cells[LEntry][ACol];
end;

procedure TfrmRouteSettings.grdSetEditText(Sender: TObject; ACol, ARow: LongInt; const Value: string);
begin
  FEditPane := PaneOf(Sender);
  FEditCol  := ACol;
  FEditRow  := ARow;
  FEditText := Value;
end;

procedure TfrmRouteSettings.grdExit(Sender: TObject);
begin
  CommitEdit;
end;

procedure TfrmRouteSettings.grdDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect;
  AState: TGridDrawState);
var
  LAlign: Cardinal;
  LColumn: TPaneColumn;
  LEntry: Integer;
  LGrid: TStringGrid;
  LKind: TRoutePaneKind;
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
    LText := HeaderText(FColumns[LKind][ACol])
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
