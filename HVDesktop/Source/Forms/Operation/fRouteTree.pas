unit fRouteTree;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Grids,
  uEntityLookups,
  uRouteTree,
  uStatePanel,
  uUserGrants,
  uViewState;

type
  /// Düzenlenmekte olan hücre. Kayıt numarası da tutulur: ağaç bu arada yeniden kurulsa da doğru kayıt yazılır.
  TRouteCellEdit = record
    Active: Boolean;
    Grid: TStringGrid;
    GridCol: Integer;
    GridRow: Integer;
    Level: TRouteLevel;
    RecordID: Integer;
    Column: Integer;
    Text: string;
  end;

  /// Rota Ayarları (10224; routeregions, Type 101): web ekranının (RouteTreeScreen) düzeni. Solda güzergahlar
  /// (arama kutusuyla), ortada seçili güzergahın bölge > alt bölge ağacı, sağda seçili satırın otelleri. Üç liste
  /// güzergah için bir kez okunur; ağaçta gezinmek sunucuya gitmez. Bölge seçiliyken bütün alt bölgelerinin
  /// otelleri görünür. Sayılar seçili satırda yerinde değiştirilir; Enter, ok tuşları ya da hücreden çıkmak yalnızca
  /// o alanı kaydeder, Esc vazgeçer. Kaydedilemeyen hücre eski değerine döner ve hata başlıkta gösterilir.
  /// Havaalanı Bölge Ayarları (12260, Type 103) dört tablolu TfrmRouteSettings ekranındadır. Tag = FormID.
  TfrmRouteTree = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    btnRefresh: TButton;
    pnlOwners: TPanel;
    pnlOwnerSearch: TPanel;
    edtOwnerSearch: TEdit;
    lstOwners: TListBox;
    splOwners: TSplitter;
    pnlHotels: TPanel;
    pnlHotelTools: TPanel;
    lblNode: TLabel;
    lblNodeInfo: TLabel;
    btnHotelAdd: TButton;
    btnHotelDelete: TButton;
    edtHotelSearch: TEdit;
    grdHotels: TStringGrid;
    splHotels: TSplitter;
    pnlTree: TPanel;
    pnlTreeTools: TPanel;
    lblOwner: TLabel;
    lblOwnerInfo: TLabel;
    btnRegionAdd: TButton;
    chkOtherCity: TCheckBox;
    btnSubRegionAdd: TButton;
    btnNodeDelete: TButton;
    grdTree: TStringGrid;
    procedure FormResize(Sender: TObject);
    procedure splHotelsMoved(Sender: TObject);
    procedure splOwnersMoved(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnRegionAddClick(Sender: TObject);
    procedure btnSubRegionAddClick(Sender: TObject);
    procedure btnHotelAddClick(Sender: TObject);
    procedure btnNodeDeleteClick(Sender: TObject);
    procedure btnHotelDeleteClick(Sender: TObject);
    procedure edtOwnerSearchChange(Sender: TObject);
    procedure edtHotelSearchChange(Sender: TObject);
    procedure lstOwnersClick(Sender: TObject);
    procedure lstOwnersDrawItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
    procedure grdDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure grdExit(Sender: TObject);
    procedure grdGetEditText(Sender: TObject; ACol, ARow: LongInt; var Value: string);
    procedure grdKeyPress(Sender: TObject; var Key: Char);
    procedure grdSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
    procedure grdSetEditText(Sender: TObject; ACol, ARow: LongInt; const Value: string);
    procedure grdTreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure grdTreeMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
  strict private
    FTree: TRouteTree;
    FOwners: TArray<TRouteOwner>;
    /// Sol listede görünen güzergahların FOwners sıraları (aramadan sonra).
    FOwnerView: TArray<Integer>;
    FOwnerID: Integer;
    /// Otel tablosundaki satırların kayıt sıraları.
    FHotelView: TArray<Integer>;
    /// Otelleri gösterilen ağaç satırı.
    FNode: TRouteNode;
    FHasNode: Boolean;
    /// Oteller okundu: okunana kadar otel sayıları '…' görünür.
    FHotelsLoaded: Boolean;
    FEdit: TRouteCellEdit;
    /// Sunucudan yanıtı beklenen istekler; FLocks bunlardan ekranı kilitleyenlerdir (liste okuma, ekleme, silme).
    /// Hücre kaydı ekranı kilitlemez.
    FPending: Integer;
    FLocks: Integer;
    /// Güzergah değişince ya da yeniden okununca önceki okumaların yanıtı uygulanmaz.
    FGeneration: Integer;
    /// Programın yaptığı seçim ve metin değişiklikleri olayları çalıştırmasın.
    FSelecting: Boolean;
    /// Otel panelinin pencereye oranı (binde); ayırıcı çekilince değişir.
    FHotelShare: Integer;
    FTreeState: TStatePanel;
    FHotelState: TStatePanel;
    procedure AddRecord(ALevel: TRouteLevel);
    procedure ApplyEditing(AGrid: TStringGrid; ACol: Integer; ARow: Integer);
    function BuildLookup(ALevel: TRouteLevel; out ALookup: TEntityLookup; out ATitle: string): Boolean;
    function CanChange(AAction: TGrantAction): Boolean;
    function CellColumn(AGrid: TStringGrid; ACol: Integer): Integer;
    procedure CloseEditor;
    procedure CommitEdit;
    procedure DeleteRecord(ALevel: TRouteLevel; ARecordID: Integer; const AText: string);
    function CurrentHotel: Integer;
    procedure FillHotels(ASelectID: Integer);
    procedure FillOwners;
    procedure FillTree(ALevel: TRouteLevel; ANodeID: Integer);
    procedure FitColumns;
    procedure ShowTreeState(AState: TViewState; const AMessage: string);
    function HeaderText(AGrid: TStringGrid; ACol: Integer): string;
    procedure LoadOwners;
    procedure LoadPart(ALevel: TRouteLevel; ASelectLevel: TRouteLevel; ASelectID: Integer);
    procedure LoadRoute(ASelectLevel: TRouteLevel; ASelectID: Integer);
    procedure OwnersLoaded(const AJson: string);
    procedure PartLoaded(ALevel: TRouteLevel; const AJson: string; ASelectLevel: TRouteLevel; ASelectID: Integer);
    function OwnerIndex: Integer;
    function RowRecord(AGrid: TStringGrid; ARow: Integer; out ALevel: TRouteLevel; out ARecord: TRouteRecord): Boolean;
    procedure RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string, TViewState>;
      ALock: Boolean);
    procedure SaveCell(const AEdit: TRouteCellEdit; const AShown: string);
    function ScalePx(AValue: Integer): Integer;
    procedure SelectNode(ARow: Integer);
    procedure SelectOwner(AOwnerID: Integer);
    procedure SetPending(ADelta: Integer; ALock: Boolean);
    procedure Setup(AFormID: Integer; const ATitle: string);
    procedure ShowOwnerTexts;
    procedure ToggleRegion(ARow: Integer);
    procedure UpdateButtons;
  strict private
    // Açık formlar: arka plandaki isteğin sonucu, form bu arada serbest kaldıysa uygulanmaz.
    class var FLive: TList<TfrmRouteTree>;
    class constructor CreateLive;
    class destructor DestroyLive;
    class function IsLive(AForm: TfrmRouteTree): Boolean; static;
  public
    /// Sayfa bu ekranda açılıyor mu: routeregions tablosunun Type 101 (10224) sayfası.
    class function Supports(const AEntity: string; ARecordType: Integer): Boolean; static;
    /// Ekranı AParent içine gömülü açar. Dönen formun sahibi AParent'tır; çağıran, Busy True iken formu serbest
    /// bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; AFormID: Integer;
      const ATitle: string): TfrmRouteTree; static;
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
  System.UITypes,
  Vcl.Graphics,
  uApiClient,
  uAppContext,
  uAppTheme,
  uLocalizer,
  uNumberText,
  uNavPane,
  uShortcuts,
  fEntityPicker,
  fMessage;

const
  C_ENTITY_ROUTE_SETTINGS = 'routeregions';
  C_ENTITIES: array[TRouteLevel] of string = ('routeregions', 'routesubregions', 'routehotels');
  C_KEY_FIELDS: array[TRouteLevel] of string = ('RegionID', 'SubRegionID', 'HotelID');
  C_TYPE_ROUTE         = 101;
  C_VIEW_OWNERS        = 1;
  C_NO_AIRPORT         = 0;
  C_NEW_RECORD         = 0;
  C_NO_ID              = 0;
  C_NO_COLUMN          = -1;
  C_FIELD_LANGUAGE     = 'Language';
  C_FIELD_TYPE         = 'Type';
  C_FIELD_VIEW         = 'View';
  C_FIELD_AIRPORT      = 'AirportID';
  C_FIELD_ROUTE        = 'RouteID';
  C_FIELD_UPPER        = 'UpperID';
  C_FIELD_LEVEL        = 'Level';
  C_FIELD_SUBREGION    = 'SubRegionID';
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
  C_CAP_REGION         = 10538;   // Region
  C_CAP_SUBREGION      = 10539;   // Sub Region
  C_CAP_HOTEL          = 10740;   // Hotel
  C_CAP_REGIONS        = 20515;   // Regions
  C_CAP_LOADING        = 23713;   // Loading...
  C_CAP_OTHER_CITY     = 23723;   // Different city
  C_CAP_INVALID_NUMBER = 23724;   // Enter a whole number (0 or more).
  C_CAP_INVALID_TIME   = 23725;   // Enter the duration as HH:MM.
  C_CAP_INVALID_DECIMAL = 23726;  // Enter a number (0 or more).
  C_CAP_SAVED          = 23727;   // Saved.
  C_MESSAGE_CONFIRM_DELETE = 20882;   // silme onayı (fBaseEdit ile aynı)
  C_CONFIRM_FOCUS_NO   = 2;
  // Tabloların sütunları: ad, sayılar (C_ROUTE_COLUMNS), sonda ağaçta otel sayısı, otellerde alt bölge.
  C_FIXED_ROWS         = 1;
  C_COL_NAME           = 0;
  C_COL_FIRST_NUMBER   = 1;
  C_TREE_COL_HOTELS    = C_COL_FIRST_NUMBER + C_ROUTE_COLUMN_COUNT;
  C_HOTEL_COL_SUBREGION = C_COL_FIRST_NUMBER + C_ROUTE_HOTEL_COLUMNS;
  // 96 DPI ölçüleri
  C_BASE_PPI           = 96;
  C_TEXT_MARGIN        = 6;
  C_INDENT             = 24;      // bölge oku; alt bölge adları bu kadar içeridedir
  C_CHEVRON_SIZE       = 10;
  C_MIN_NAME_WIDTH     = 170;
  C_WIDTH_HOTEL_COUNT  = 60;
  C_WIDTH_SUBREGION    = 130;
  C_OWNER_HEIGHT       = 46;
  C_CELL_PAD           = 3;
  C_SHARE_BASE         = 1000;
  C_DEFAULT_SHARE      = 380;
  C_TEXT_UNKNOWN       = #$2026;  // oteller okunurken otel sayısı yerine
  C_SEPARATOR          = ', ';
  C_LABEL_FORMAT       = '%s: %s';

{ TfrmRouteTree }

class constructor TfrmRouteTree.CreateLive;
begin
  FLive := TList<TfrmRouteTree>.Create;
end;

class destructor TfrmRouteTree.DestroyLive;
begin
  FreeAndNil(FLive);
end;

class function TfrmRouteTree.IsLive(AForm: TfrmRouteTree): Boolean;
begin
  Result := (FLive <> nil) and FLive.Contains(AForm);
end;

procedure TfrmRouteTree.AfterConstruction;
begin
  inherited;
  if FLive <> nil then
    FLive.Add(Self);
end;

// Kapanış: tablolar yok edilirken düzenleyici kapanır ve olaylar gelir; bu sırada kayıt isteği başlatılmasın diye
// olaylar önce ayrılır (TfrmRouteSettings ile aynı).
destructor TfrmRouteTree.Destroy;
var
  LGrid: TStringGrid;
begin
  if FLive <> nil then
    FLive.Remove(Self);
  for LGrid in TArray<TStringGrid>.Create(grdTree, grdHotels) do
  begin
    // DFM okunamadan çıkılmışsa kontroller nil olabilir.
    if LGrid <> nil then
    begin
      LGrid.OnExit        := nil;
      LGrid.OnSelectCell  := nil;
      LGrid.OnSetEditText := nil;
      LGrid.OnGetEditText := nil;
      LGrid.OnDrawCell    := nil;
    end;
  end;
  if lstOwners <> nil then
    lstOwners.OnDrawItem := nil;
  if edtOwnerSearch <> nil then
    edtOwnerSearch.OnChange := nil;
  if edtHotelSearch <> nil then
    edtHotelSearch.OnChange := nil;
  OnResize := nil;
  FTree.Free;
  inherited;
end;

class function TfrmRouteTree.Supports(const AEntity: string; ARecordType: Integer): Boolean;
begin
  Result := SameText(AEntity, C_ENTITY_ROUTE_SETTINGS) and (ARecordType = C_TYPE_ROUTE);
end;

class function TfrmRouteTree.CreateEmbedded(AParent: TWinControl; AFormID: Integer;
  const ATitle: string): TfrmRouteTree;
begin
  Result := TfrmRouteTree.Create(AParent);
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

function TfrmRouteTree.Busy: Boolean;
begin
  Result := FPending > 0;
end;

function TfrmRouteTree.ScalePx(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, C_BASE_PPI);
end;

procedure TfrmRouteTree.Setup(AFormID: Integer; const ATitle: string);
begin
  // Tag = FormID: başlık ve yetki bu numaradan gelir.
  Tag         := AFormID;
  FTree       := TRouteTree.Create;
  FHotelShare := C_DEFAULT_SHARE;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.GlyphButton(btnRefresh, C_GLYPH_REFRESH);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlOwners, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlOwnerSearch, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlTree, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlTreeTools, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlHotels, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlHotelTools, C_NAV_COLOR_CONTENT);
  lblTitle.Caption        := ATitle;
  lblInfo.Font.Color      := C_NAV_COLOR_SUBTLE;
  lblOwnerInfo.Font.Color := C_NAV_COLOR_SUBTLE;
  lblNodeInfo.Font.Color  := C_NAV_COLOR_SUBTLE;
  chkOtherCity.Caption    := TLocalizer.Caption(C_CAP_OTHER_CITY, 'Different city');
  lstOwners.ItemHeight    := ScalePx(C_OWNER_HEIGHT);
  FSelecting := True;
  try
    grdTree.ColCount   := C_TREE_COL_HOTELS + 1;
    grdHotels.ColCount := C_HOTEL_COL_SUBREGION;
  finally
    FSelecting := False;
  end;
  FTreeState  := TStatePanel.CreateOver(grdTree, btnRefreshClick);
  FHotelState := TStatePanel.CreateOver(grdHotels, nil);
  // Ortak kısayollar (İ8): Ctrl+F güzergah araması, F5 yenile.
  TShortcuts.Bind(Self, scSearch, edtOwnerSearch);
  TShortcuts.Bind(Self, scRefresh, btnRefresh);
  FormResize(Self);
  ShowOwnerTexts;
  LoadOwners;
end;

function TfrmRouteTree.CanChange(AAction: TGrantAction): Boolean;
begin
  Result := TUserGrants.Can(Integer(Tag), AAction);
end;

procedure TfrmRouteTree.FormResize(Sender: TObject);
begin
  // DFM okunurken ya da Setup'tan önce gelebilir.
  if (pnlHotels = nil) or (FHotelState = nil) then
    Exit;
  pnlHotels.Width := MulDiv(ClientWidth - pnlOwners.Width, FHotelShare, C_SHARE_BASE);
  FitColumns;
end;

procedure TfrmRouteTree.splHotelsMoved(Sender: TObject);
begin
  FHotelShare := MulDiv(pnlHotels.Width, C_SHARE_BASE, Max(1, ClientWidth - pnlOwners.Width));
  FitColumns;
end;

procedure TfrmRouteTree.splOwnersMoved(Sender: TObject);
begin
  FitColumns;
end;

// Sayı sütunları sabit, ad sütunu kalan yeri doldurur; sığmazsa tablo yatay kayar.
procedure TfrmRouteTree.FitColumns;
var
  LCol: Integer;
  LGrid: TStringGrid;
  LRest: Integer;
begin
  for LGrid in TArray<TStringGrid>.Create(grdTree, grdHotels) do
  begin
    LRest := LGrid.ClientWidth - LGrid.ColCount;
    for LCol := C_COL_FIRST_NUMBER to LGrid.ColCount - 1 do
    begin
      if CellColumn(LGrid, LCol) <> C_NO_COLUMN then
        LGrid.ColWidths[LCol] := ScalePx(C_ROUTE_COLUMNS[CellColumn(LGrid, LCol)].Width)
      else if LGrid = grdTree then
        LGrid.ColWidths[LCol] := ScalePx(C_WIDTH_HOTEL_COUNT)
      else
        LGrid.ColWidths[LCol] := ScalePx(C_WIDTH_SUBREGION);
      Dec(LRest, LGrid.ColWidths[LCol]);
    end;
    LGrid.ColWidths[C_COL_NAME] := Max(ScalePx(C_MIN_NAME_WIDTH), LRest);
  end;
  if FTreeState.Visible then
    FTreeState.FitToHost;
  if FHotelState.Visible then
    FHotelState.FitToHost;
end;

// Grid sütununun C_ROUTE_COLUMNS sırası; sayı sütunu değilse C_NO_COLUMN.
function TfrmRouteTree.CellColumn(AGrid: TStringGrid; ACol: Integer): Integer;
var
  LCount: Integer;
begin
  Result := C_NO_COLUMN;
  LCount := C_ROUTE_HOTEL_COLUMNS;
  if AGrid = grdTree then
    LCount := C_ROUTE_COLUMN_COUNT;
  if (ACol >= C_COL_FIRST_NUMBER) and (ACol < C_COL_FIRST_NUMBER + LCount) then
    Result := ACol - C_COL_FIRST_NUMBER;
end;

function TfrmRouteTree.HeaderText(AGrid: TStringGrid; ACol: Integer): string;
var
  LColumn: Integer;
begin
  LColumn := CellColumn(AGrid, ACol);
  if LColumn <> C_NO_COLUMN then
    Result := TLocalizer.Caption(C_ROUTE_COLUMNS[LColumn].CaptionID, C_ROUTE_COLUMNS[LColumn].Caption)
  else if (AGrid = grdTree) and (ACol = C_COL_NAME) then
    Result := TLocalizer.Caption(C_CAP_REGION, 'Region')
  else if (AGrid = grdHotels) and (ACol = C_HOTEL_COL_SUBREGION) then
    Result := TLocalizer.Caption(C_CAP_SUBREGION, 'Sub Region')
  else
    Result := TLocalizer.Caption(C_CAP_HOTEL, 'Hotel');
end;

// Satırın sunucudaki kaydı; başlık, boş satır ya da kaydı olmayan bölge satırında False.
function TfrmRouteTree.RowRecord(AGrid: TStringGrid; ARow: Integer; out ALevel: TRouteLevel;
  out ARecord: TRouteRecord): Boolean;
var
  LIndex: Integer;
begin
  LIndex  := ARow - C_FIXED_ROWS;
  ALevel  := rlHotel;
  ARecord := Default(TRouteRecord);
  if AGrid = grdTree then
  begin
    Result := (LIndex >= 0) and (LIndex < FTree.NodeCount) and (FTree.Node(LIndex).Entry <> C_ROUTE_NO_ENTRY);
    if Result then
    begin
      ALevel  := FTree.Node(LIndex).Level;
      ARecord := FTree.RecordOf(ALevel, FTree.Node(LIndex).Entry);
    end;
  end
  else
  begin
    // Oteller yeniden okunurken FHotelView bir an eski listeyi gösterir.
    Result := (LIndex >= 0) and (LIndex <= High(FHotelView)) and
      (FHotelView[LIndex] < FTree.RecordCount(rlHotel));
    if Result then
      ARecord := FTree.RecordOf(rlHotel, FHotelView[LIndex]);
  end;
end;

// Otel tablosunda seçili kaydın numarası; yoksa 0.
function TfrmRouteTree.CurrentHotel: Integer;
var
  LLevel: TRouteLevel;
  LRecord: TRouteRecord;
begin
  Result := C_NO_ID;
  if RowRecord(grdHotels, grdHotels.Row, LLevel, LRecord) then
    Result := LRecord.ID;
end;

procedure TfrmRouteTree.UpdateButtons;
var
  LIdle: Boolean;
begin
  LIdle := FLocks = 0;
  btnRefresh.Enabled      := LIdle;
  btnRegionAdd.Enabled    := LIdle and (FOwnerID <> C_NO_ID) and CanChange(gaCreate);
  chkOtherCity.Enabled    := btnRegionAdd.Enabled;
  btnSubRegionAdd.Enabled := LIdle and FHasNode and CanChange(gaCreate);
  btnHotelAdd.Enabled     := LIdle and FHasNode and (FNode.Level = rlSubRegion) and CanChange(gaCreate);
  btnNodeDelete.Enabled   := LIdle and FHasNode and (FNode.Entry <> C_ROUTE_NO_ENTRY) and CanChange(gaDelete);
  btnHotelDelete.Enabled  := LIdle and (CurrentHotel <> C_NO_ID) and CanChange(gaDelete);
end;

procedure TfrmRouteTree.SetPending(ADelta: Integer; ALock: Boolean);
begin
  FPending := Max(0, FPending + ADelta);
  if ALock then
  begin
    FLocks := Max(0, FLocks + ADelta);
    ApplyEditing(grdTree, grdTree.Col, grdTree.Row);
    ApplyEditing(grdHotels, grdHotels.Col, grdHotels.Row);
    UpdateButtons;
  end;
end;

// İş arka planda yapılır; sonuç (metin, hata, hatanın durumu) ana thread'de ADone'a verilir.
procedure TfrmRouteTree.RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string, TViewState>;
  ALock: Boolean);
var
  LLock: Boolean;
  LSelf: TfrmRouteTree;
begin
  LSelf := Self;
  LLock := ALock;
  SetPending(1, LLock);
  TTask.Run(
    procedure
    var
      LError: string;
      LResult: string;
      LState: TViewState;
    begin
      LError  := '';
      LResult := '';
      LState  := vsData;
      try
        LResult := AWork();
      except
        on E: Exception do
        begin
          LError := E.Message;
          LState := TViewStates.OfException(E);
        end;
      end;
      TThread.Queue(nil,
        procedure
        begin
          // Form yanıt beklenirken serbest kaldıysa sonuç atılır.
          if IsLive(LSelf) then
          begin
            LSelf.SetPending(-1, LLock);
            ADone(LResult, LError, LState);
          end;
        end);
    end);
end;

{ Güzergahlar }

procedure TfrmRouteTree.LoadOwners;
var
  LClient: THVApiClient;
  LFilter: TJSONObject;
  LFilterJson: string;
  LSelf: TfrmRouteTree;
begin
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair(C_FIELD_LANGUAGE, TLocalizer.Language);
    LFilter.AddPair(C_FIELD_TYPE, TJSONNumber.Create(C_TYPE_ROUTE));
    LFilter.AddPair(C_FIELD_VIEW, TJSONNumber.Create(C_VIEW_OWNERS));
    LFilterJson := LFilter.ToJSON;
  finally
    LFilter.Free;
  end;
  LClient := TAppContext.Client;
  LSelf   := Self;
  lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  if Length(FOwners) = 0 then
    ShowTreeState(vsLoading, '');
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_ROUTE_SETTINGS, LFilterJson);
    end,
    procedure(AJson: string; AError: string; AState: TViewState)
    begin
      LSelf.lblInfo.Caption := AError;
      if AError = '' then
        LSelf.OwnersLoaded(AJson)
      else if Length(LSelf.FOwners) = 0 then
        LSelf.ShowTreeState(AState, AError);
    end, True);
end;

// Seçili güzergah korunur (yenilemede seçili ağaç satırı da); listede yoksa ilk güzergah açılır.
procedure TfrmRouteTree.OwnersLoaded(const AJson: string);
var
  LLevel: TRouteLevel;
  LNodeID: Integer;
  LOwnerID: Integer;
begin
  FOwners  := TRouteTree.ReadOwners(AJson);
  LOwnerID := FOwnerID;
  if OwnerIndex = C_NO_COLUMN then
  begin
    LOwnerID := C_NO_ID;
    if Length(FOwners) > 0 then
      LOwnerID := FOwners[0].OwnerID;
  end;
  if (LOwnerID = FOwnerID) and (LOwnerID <> C_NO_ID) then
  begin
    FillOwners;
    ShowOwnerTexts;
    LLevel  := rlRegion;
    LNodeID := C_NO_ID;
    if FHasNode then
    begin
      LLevel  := FNode.Level;
      LNodeID := FTree.NodeID(FNode);
    end;
    LoadRoute(LLevel, LNodeID);
  end
  else
    SelectOwner(LOwnerID);
end;

// Seçili güzergahın FOwners sırası; yoksa C_NO_COLUMN (-1).
function TfrmRouteTree.OwnerIndex: Integer;
var
  LIndex: Integer;
begin
  Result := C_NO_COLUMN;
  for LIndex := 0 to High(FOwners) do
  begin
    if FOwners[LIndex].OwnerID = FOwnerID then
      Result := LIndex;
  end;
end;

procedure TfrmRouteTree.FillOwners;
var
  LIndex: Integer;
  LItemIndex: Integer;
begin
  FOwnerView := nil;
  LItemIndex := C_NO_COLUMN;
  lstOwners.Items.BeginUpdate;
  try
    lstOwners.Items.Clear;
    for LIndex := 0 to High(FOwners) do
    begin
      if TRouteTree.Matches(string(edtOwnerSearch.Text), [FOwners[LIndex].Name, FOwners[LIndex].Code]) then
      begin
        if FOwners[LIndex].OwnerID = FOwnerID then
          LItemIndex := Length(FOwnerView);
        FOwnerView := FOwnerView + [LIndex];
        lstOwners.Items.Add(FOwners[LIndex].Name);
      end;
    end;
  finally
    lstOwners.Items.EndUpdate;
  end;
  lstOwners.ItemIndex := LItemIndex;
end;

procedure TfrmRouteTree.ShowOwnerTexts;
var
  LIndex: Integer;
begin
  LIndex := OwnerIndex;
  lblOwner.Caption     := '';
  lblOwnerInfo.Caption := '';
  if LIndex <> C_NO_COLUMN then
  begin
    lblOwner.Caption     := FOwners[LIndex].Name;
    lblOwnerInfo.Caption := FOwners[LIndex].Code;
    if (FOwners[LIndex].Code <> '') and (FOwners[LIndex].UpperName <> '') then
      lblOwnerInfo.Caption := lblOwnerInfo.Caption + C_SEPARATOR;
    lblOwnerInfo.Caption := lblOwnerInfo.Caption + FOwners[LIndex].UpperName;
  end;
end;

procedure TfrmRouteTree.SelectOwner(AOwnerID: Integer);
begin
  CloseEditor;
  CommitEdit;
  FOwnerID      := AOwnerID;
  FHotelsLoaded := False;
  FTree.Clear;
  FillOwners;
  ShowOwnerTexts;
  FillTree(rlRegion, C_NO_ID);
  if AOwnerID <> C_NO_ID then
    LoadRoute(rlRegion, C_NO_ID)
  else
    ShowTreeState(vsEmpty, '');
end;

procedure TfrmRouteTree.lstOwnersClick(Sender: TObject);
var
  LIndex: Integer;
begin
  LIndex := lstOwners.ItemIndex;
  if (LIndex < 0) or (LIndex > High(FOwnerView)) or (FOwners[FOwnerView[LIndex]].OwnerID = FOwnerID) then
    Exit;
  SelectOwner(FOwners[FOwnerView[LIndex]].OwnerID);
end;

procedure TfrmRouteTree.edtOwnerSearchChange(Sender: TObject);
begin
  FillOwners;
end;

procedure TfrmRouteTree.lstOwnersDrawItem(Control: TWinControl; Index: Integer; Rect: TRect;
  State: TOwnerDrawState);
var
  LCanvas: TCanvas;
  LLine: TRect;
  LOwner: TRouteOwner;
  LText: string;
begin
  LCanvas := lstOwners.Canvas;
  LCanvas.Font.Assign(lstOwners.Font);
  LCanvas.Brush.Style := bsSolid;
  if odSelected in State then
    LCanvas.Brush.Color := C_NAV_COLOR_SELECTED
  else
    LCanvas.Brush.Color := C_NAV_COLOR_CARD;
  LCanvas.FillRect(Rect);
  if (Index < 0) or (Index > High(FOwnerView)) then
    Exit;
  LOwner := FOwners[FOwnerView[Index]];
  LCanvas.Font.Color  := C_NAV_COLOR_TEXT;
  LCanvas.Brush.Style := bsClear;
  LLine := Rect;
  InflateRect(LLine, -ScalePx(C_TEXT_MARGIN * 2), -ScalePx(C_CELL_PAD));
  LLine.Bottom := LLine.Top + LLine.Height div 2;
  LText := LOwner.Name;
  DrawText(LCanvas.Handle, PChar(LText), Length(LText), LLine,
    DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
  OffsetRect(LLine, 0, LLine.Height);
  LCanvas.Font.Color := C_NAV_COLOR_SUBTLE;
  LText := LOwner.Code;
  DrawText(LCanvas.Handle, PChar(LText), Length(LText), LLine,
    DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
  LText := Format(C_LABEL_FORMAT, [TLocalizer.Caption(C_CAP_REGIONS, 'Regions'), IntToStr(LOwner.RegionCount)]);
  DrawText(LCanvas.Handle, PChar(LText), Length(LText), LLine,
    DT_SINGLELINE or DT_VCENTER or DT_RIGHT or DT_NOPREFIX);
end;

{ Ağaç ve oteller }

// Güzergahın üç listesi sırayla okunur: bölgeler, alt bölgeler (ağaç görünür), en uzun liste olan oteller.
// Yenilemede eski satırlar yenileri gelene kadar ekranda kalır. ASelectLevel / ASelectID: okuma bitince seçilecek
// satır (bölgede RegionID, alt bölge ve otelde kayıt numarası); 0 ise ilk satır.
procedure TfrmRouteTree.LoadRoute(ASelectLevel: TRouteLevel; ASelectID: Integer);
begin
  CloseEditor;
  CommitEdit;
  Inc(FGeneration);
  lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  if FTree.NodeCount = 0 then
    ShowTreeState(vsLoading, '');
  LoadPart(rlRegion, ASelectLevel, ASelectID);
end;

procedure TfrmRouteTree.LoadPart(ALevel: TRouteLevel; ASelectLevel: TRouteLevel; ASelectID: Integer);
var
  LClient: THVApiClient;
  LEntity: string;
  LFilter: TJSONObject;
  LFilterJson: string;
  LGeneration: Integer;
  LLevel: TRouteLevel;
  LSelectID: Integer;
  LSelectLevel: TRouteLevel;
  LSelf: TfrmRouteTree;
begin
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair(C_FIELD_LANGUAGE, TLocalizer.Language);
    LFilter.AddPair(C_FIELD_TYPE, TJSONNumber.Create(C_TYPE_ROUTE));
    LFilter.AddPair(C_FIELD_ROUTE, TJSONNumber.Create(FOwnerID));
    LFilterJson := LFilter.ToJSON;
  finally
    LFilter.Free;
  end;
  LClient      := TAppContext.Client;
  LEntity      := C_ENTITIES[ALevel];
  LGeneration  := FGeneration;
  LLevel       := ALevel;
  LSelectID    := ASelectID;
  LSelectLevel := ASelectLevel;
  LSelf        := Self;
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(LEntity, LFilterJson);
    end,
    procedure(AJson: string; AError: string; AState: TViewState)
    begin
      if LGeneration = LSelf.FGeneration then
      begin
        LSelf.lblInfo.Caption := AError;
        if AError = '' then
          LSelf.PartLoaded(LLevel, AJson, LSelectLevel, LSelectID)
        else if LSelf.FTree.NodeCount = 0 then
          LSelf.ShowTreeState(AState, AError)
        else if not LSelf.FHotelsLoaded then
          LSelf.FHotelState.ShowError(AState, AError);
      end;
    end, True);
end;

procedure TfrmRouteTree.PartLoaded(ALevel: TRouteLevel; const AJson: string; ASelectLevel: TRouteLevel;
  ASelectID: Integer);
var
  LHotelID: Integer;
  LLevel: TRouteLevel;
  LNodeID: Integer;
begin
  // Oteller okunduğunda kullanıcı ağaçta başka satıra geçmiş olabilir: seçim o andaki satırdır.
  LLevel   := ASelectLevel;
  LNodeID  := ASelectID;
  LHotelID := CurrentHotel;
  if (ALevel = rlHotel) or (ASelectLevel = rlHotel) then
  begin
    LLevel  := rlRegion;
    LNodeID := C_NO_ID;
    if FHasNode then
    begin
      LLevel  := FNode.Level;
      LNodeID := FTree.NodeID(FNode);
    end;
    if ASelectLevel = rlHotel then
      LHotelID := ASelectID;
  end;
  case ALevel of
    rlRegion:
      begin
        FTree.Load(rlRegion, AJson);
        FillTree(LLevel, LNodeID);
        if OwnerIndex <> C_NO_COLUMN then
          FOwners[OwnerIndex].RegionCount := FTree.RecordCount(rlRegion);
        lstOwners.Invalidate;
        lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
        LoadPart(rlSubRegion, ASelectLevel, ASelectID);
      end;
    rlSubRegion:
      begin
        FTree.Load(rlSubRegion, AJson);
        FillTree(LLevel, LNodeID);
        lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
        LoadPart(rlHotel, ASelectLevel, ASelectID);
      end;
  else
    FTree.Load(rlHotel, AJson);
    FHotelsLoaded := True;
    FillTree(LLevel, LNodeID);
    FillHotels(LHotelID);
  end;
end;

// Ağaç ve otel tablosunun ortak durumu (yükleniyor, kayıt yok, hata).
procedure TfrmRouteTree.ShowTreeState(AState: TViewState; const AMessage: string);
begin
  if AMessage <> '' then
    FTreeState.ShowError(AState, AMessage)
  else
    FTreeState.ShowState(AState);
  FHotelState.ShowState(vsData);
end;

// Tabloyu ağacın satır sayısına getirir ve verilen satırı seçer. Satır kapalı bir bölgenin altındaysa ya da artık
// yoksa bölgesi, o da yoksa ilk satır seçilir.
procedure TfrmRouteTree.FillTree(ALevel: TRouteLevel; ANodeID: Integer);
var
  LIndex: Integer;
begin
  LIndex := FTree.IndexOf(ALevel, ANodeID);
  if (LIndex = C_ROUTE_NO_ENTRY) and FHasNode then
    LIndex := FTree.IndexOf(rlRegion, FNode.RegionID);
  if LIndex = C_ROUTE_NO_ENTRY then
    LIndex := 0;
  FSelecting := True;
  try
    grdTree.RowCount := C_FIXED_ROWS + Max(1, FTree.NodeCount);
    grdTree.Row      := C_FIXED_ROWS + LIndex;
  finally
    FSelecting := False;
  end;
  if FTree.NodeCount > 0 then
    FTreeState.ShowState(vsData)
  else if FLocks = 0 then
    FTreeState.ShowRows(0, 0);
  ApplyEditing(grdTree, grdTree.Col, grdTree.Row);
  FitColumns;
  grdTree.Invalidate;
  SelectNode(grdTree.Row);
end;

// Ağaç satırı seçildi: sağda otelleri gösterilir. Başka satıra geçilince otel araması temizlenir.
procedure TfrmRouteTree.SelectNode(ARow: Integer);
var
  LHotelID: Integer;
  LIndex: Integer;
  LNode: TRouteNode;
  LSame: Boolean;
begin
  LIndex := ARow - C_FIXED_ROWS;
  LSame  := False;
  LHotelID := C_NO_ID;
  if (LIndex >= 0) and (LIndex < FTree.NodeCount) then
  begin
    LNode := FTree.Node(LIndex);
    LSame := FHasNode and (LNode.Level = FNode.Level) and (LNode.RegionID = FNode.RegionID) and
      (LNode.SubRegionID = FNode.SubRegionID);
    FNode    := LNode;
    FHasNode := True;
  end
  else
  begin
    FNode    := Default(TRouteNode);
    FHasNode := False;
  end;
  if LSame then
    LHotelID := CurrentHotel
  else
  begin
    FSelecting := True;
    try
      edtHotelSearch.Text := '';
    finally
      FSelecting := False;
    end;
  end;
  FillHotels(LHotelID);
end;

procedure TfrmRouteTree.FillHotels(ASelectID: Integer);
var
  LCount: string;
  LIndex: Integer;
  LRow: Integer;
begin
  FHotelView := nil;
  lblNode.Caption     := '';
  lblNodeInfo.Caption := '';
  if FHasNode then
  begin
    FHotelView := FTree.HotelsOf(FNode, string(edtHotelSearch.Text));
    LCount     := C_TEXT_UNKNOWN;
    if FHotelsLoaded then
      LCount := IntToStr(FNode.HotelCount);
    lblNode.Caption     := FNode.Name;
    lblNodeInfo.Caption := Format(C_LABEL_FORMAT, [TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'), LCount]);
    if FNode.Level = rlSubRegion then
      lblNodeInfo.Caption := FNode.RegionName + C_SEPARATOR + lblNodeInfo.Caption;
  end;
  LRow := 0;
  for LIndex := 0 to High(FHotelView) do
  begin
    if FTree.RecordOf(rlHotel, FHotelView[LIndex]).ID = ASelectID then
      LRow := LIndex;
  end;
  FSelecting := True;
  try
    // Bölge seçiliyken otelin alt bölgesi de görünür.
    if FHasNode and (FNode.Level = rlRegion) then
      grdHotels.ColCount := C_HOTEL_COL_SUBREGION + 1
    else
      grdHotels.ColCount := C_HOTEL_COL_SUBREGION;
    grdHotels.RowCount := C_FIXED_ROWS + Max(1, Length(FHotelView));
    grdHotels.Row      := C_FIXED_ROWS + LRow;
  finally
    FSelecting := False;
  end;
  if not FHasNode then
    FHotelState.ShowState(vsData)
  else if FHotelsLoaded then
    FHotelState.ShowRows(FNode.HotelCount, Length(FHotelView))
  else
    FHotelState.ShowState(vsLoading);
  ApplyEditing(grdHotels, grdHotels.Col, grdHotels.Row);
  FitColumns;
  grdHotels.Invalidate;
  UpdateButtons;
end;

procedure TfrmRouteTree.edtHotelSearchChange(Sender: TObject);
begin
  if not FSelecting then
  begin
    CommitEdit;
    FillHotels(CurrentHotel);
  end;
end;

// Bölgenin alt bölgelerini açar ya da kapatır.
procedure TfrmRouteTree.ToggleRegion(ARow: Integer);
var
  LIndex: Integer;
  LLevel: TRouteLevel;
  LNode: TRouteNode;
  LNodeID: Integer;
begin
  LIndex := ARow - C_FIXED_ROWS;
  if (LIndex < 0) or (LIndex >= FTree.NodeCount) or (FTree.Node(LIndex).Level <> rlRegion) or not FHasNode then
    Exit;
  CloseEditor;
  CommitEdit;
  LNode   := FTree.Node(LIndex);
  LLevel  := FNode.Level;
  LNodeID := FTree.NodeID(FNode);
  FTree.SetCollapsed(LNode.RegionID, not FTree.IsCollapsed(LNode.RegionID));
  FillTree(LLevel, LNodeID);
end;

procedure TfrmRouteTree.grdTreeMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  LCol: Integer;
  LRow: Integer;
begin
  grdTree.MouseToCell(X, Y, LCol, LRow);
  if (Button = mbLeft) and (LCol = C_COL_NAME) and (LRow >= C_FIXED_ROWS) and
    (X < grdTree.CellRect(LCol, LRow).Left + ScalePx(C_INDENT)) then
    ToggleRegion(LRow);
end;

// Ad sütununda sol ok bölgeyi kapatır, sağ ok açar; açık bölgede sağ ok sayılara geçer.
procedure TfrmRouteTree.grdTreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  LToggle: Boolean;
begin
  if (grdTree.Col <> C_COL_NAME) or not FHasNode or (FNode.Level <> rlRegion) then
    Exit;
  LToggle := ((Key = vkLeft) and not FTree.IsCollapsed(FNode.RegionID)) or
    ((Key = vkRight) and FTree.IsCollapsed(FNode.RegionID));
  if LToggle then
  begin
    ToggleRegion(grdTree.Row);
    Key := 0;
  end;
end;

{ Hücre düzenleme }

// Yalnızca sayı sütunları, yetki varsa ve ekran kilitli değilse düzenlenir.
procedure TfrmRouteTree.ApplyEditing(AGrid: TStringGrid; ACol: Integer; ARow: Integer);
var
  LEditable: Boolean;
  LLevel: TRouteLevel;
  LRecord: TRouteRecord;
begin
  LEditable := (FLocks = 0) and (CellColumn(AGrid, ACol) <> C_NO_COLUMN) and
    RowRecord(AGrid, ARow, LLevel, LRecord) and CanChange(gaUpdate);
  if LEditable <> (goEditing in AGrid.Options) then
  begin
    if LEditable then
      AGrid.Options := AGrid.Options + [goEditing]
    else
      AGrid.Options := AGrid.Options - [goEditing];
  end;
end;

// Açık hücre düzenleyicisini kapatır; yazılan metin FEdit'te kalır.
procedure TfrmRouteTree.CloseEditor;
begin
  if FEdit.Active and FEdit.Grid.EditorMode then
    FEdit.Grid.EditorMode := False;
end;

// Yazılan değer denetlenir ve değiştiyse kaydedilir. Geçersizse hücre eski değeriyle kalır, hata başlıkta gösterilir.
procedure TfrmRouteTree.CommitEdit;
var
  LEdit: TRouteCellEdit;
  LOld: string;
  LShown: string;
begin
  if not FEdit.Active or (csDestroying in ComponentState) then
    Exit;
  LEdit := FEdit;
  FEdit := Default(TRouteCellEdit);
  LOld  := FTree.CellText(LEdit.Level, LEdit.RecordID, LEdit.Column);
  if Trim(LEdit.Text) <> LOld then
  begin
    if TRouteTree.ParseCell(C_ROUTE_COLUMNS[LEdit.Column].Kind, LEdit.Text, LShown) then
    begin
      if LShown <> LOld then
        SaveCell(LEdit, LShown);
    end
    else
    begin
      case C_ROUTE_COLUMNS[LEdit.Column].Kind of
        rkInteger:
          lblInfo.Caption := TLocalizer.Caption(C_CAP_INVALID_NUMBER, 'Enter a whole number (0 or more).');
        rkTime:
          lblInfo.Caption := TLocalizer.Caption(C_CAP_INVALID_TIME, 'Enter the duration as HH:MM.');
      else
        lblInfo.Caption := TNumberText.ErrorText(LEdit.Text,
          TLocalizer.Caption(C_CAP_INVALID_DECIMAL, 'Enter a number (0 or more).'));
      end;
    end;
  end;
  LEdit.Grid.Invalidate;
end;

// Yalnızca değişen alan gönderilir (UPDATE gönderilmeyen alanları korur). Yeni değer hemen gösterilir; kayıt
// başarısız olursa eski değer geri yazılır.
procedure TfrmRouteTree.SaveCell(const AEdit: TRouteCellEdit; const AShown: string);
var
  LClient: THVApiClient;
  LData: TJSONObject;
  LDataJson: string;
  LEdit: TRouteCellEdit;
  LEntity: string;
  LField: string;
  LOld: string;
  LSelf: TfrmRouteTree;
  LShown: string;
begin
  LField := C_ROUTE_COLUMNS[AEdit.Column].Field;
  LData  := TJSONObject.Create;
  try
    case C_ROUTE_COLUMNS[AEdit.Column].Kind of
      rkInteger: LData.AddPair(LField, TJSONNumber.Create(StrToInt(AShown)));
      rkTime:    LData.AddPair(LField, AShown);
    else
      LData.AddPair(LField, TJSONNumber.Create(StrToFloat(AShown, TFormatSettings.Invariant)));
    end;
    LDataJson := LData.ToJSON;
  finally
    LData.Free;
  end;
  LClient := TAppContext.Client;
  LEdit   := AEdit;
  LEntity := C_ENTITIES[AEdit.Level];
  LOld    := FTree.CellText(AEdit.Level, AEdit.RecordID, AEdit.Column);
  LSelf   := Self;
  LShown  := AShown;
  FTree.SetCell(AEdit.Level, AEdit.RecordID, AEdit.Column, AShown);
  RunRequest(
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(LEntity, LEdit.RecordID, LDataJson));
    end,
    procedure(AResult: string; AError: string; AState: TViewState)
    begin
      if AError = '' then
        LSelf.lblInfo.Caption := TLocalizer.Caption(C_CAP_SAVED, 'Saved.')
      else
      begin
        LSelf.lblInfo.Caption := AError;
        // Hücre bu arada yeniden değiştirildiyse ona dokunulmaz.
        if LSelf.FTree.CellText(LEdit.Level, LEdit.RecordID, LEdit.Column) = LShown then
          LSelf.FTree.SetCell(LEdit.Level, LEdit.RecordID, LEdit.Column, LOld);
      end;
      LEdit.Grid.Invalidate;
    end, False);
end;

procedure TfrmRouteTree.grdSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
var
  LGrid: TStringGrid;
begin
  if FSelecting then
    Exit;
  LGrid := TStringGrid(Sender);
  if FEdit.Active and ((FEdit.Grid <> LGrid) or (FEdit.GridCol <> ACol) or (FEdit.GridRow <> ARow)) then
    CommitEdit;
  if (LGrid = grdTree) and (ARow <> grdTree.Row) then
    SelectNode(ARow);
  ApplyEditing(LGrid, ACol, ARow);
  LGrid.Invalidate;
  UpdateButtons;
end;

procedure TfrmRouteTree.grdGetEditText(Sender: TObject; ACol, ARow: LongInt; var Value: string);
var
  LGrid: TStringGrid;
  LLevel: TRouteLevel;
  LRecord: TRouteRecord;
begin
  LGrid := TStringGrid(Sender);
  Value := '';
  if FEdit.Active and (FEdit.Grid = LGrid) and (FEdit.GridCol = ACol) and (FEdit.GridRow = ARow) then
    Value := FEdit.Text
  else if (CellColumn(LGrid, ACol) <> C_NO_COLUMN) and RowRecord(LGrid, ARow, LLevel, LRecord) then
    Value := LRecord.Cells[CellColumn(LGrid, ACol)];
end;

// Düzenleyici kapanırken aynı metin bir kez daha gelir (EditorMode False); o çağrı yeni düzenleme başlatmaz.
procedure TfrmRouteTree.grdSetEditText(Sender: TObject; ACol, ARow: LongInt; const Value: string);
var
  LGrid: TStringGrid;
  LLevel: TRouteLevel;
  LRecord: TRouteRecord;
begin
  LGrid := TStringGrid(Sender);
  if not LGrid.EditorMode or (CellColumn(LGrid, ACol) = C_NO_COLUMN) or
    not RowRecord(LGrid, ARow, LLevel, LRecord) then
    Exit;
  FEdit.Active   := True;
  FEdit.Grid     := LGrid;
  FEdit.GridCol  := ACol;
  FEdit.GridRow  := ARow;
  FEdit.Level    := LLevel;
  FEdit.RecordID := LRecord.ID;
  FEdit.Column   := CellColumn(LGrid, ACol);
  FEdit.Text     := Value;
end;

// Düzenleme sırasında Enter kaydeder, Esc vazgeçer (düzenleyici tuşları tabloya iletir).
procedure TfrmRouteTree.grdKeyPress(Sender: TObject; var Key: Char);
begin
  if not TStringGrid(Sender).EditorMode or ((Key <> Char(vkReturn)) and (Key <> Char(vkEscape))) then
    Exit;
  CloseEditor;
  if Key = Char(vkReturn) then
    CommitEdit
  else
    FEdit := Default(TRouteCellEdit);
  TStringGrid(Sender).EditorMode := False;
  TStringGrid(Sender).Invalidate;
  Key := #0;
end;

procedure TfrmRouteTree.grdExit(Sender: TObject);
begin
  CommitEdit;
end;

{ Ekleme ve silme }

// Ekleme düğmesinin seçim listesi; eklenemiyorsa False.
function TfrmRouteTree.BuildLookup(ALevel: TRouteLevel; out ALookup: TEntityLookup; out ATitle: string): Boolean;
var
  LCityID: Integer;
begin
  ALookup := Default(TEntityLookup);
  ALookup.Entity     := C_ENTITIES[ALevel];
  ALookup.Field      := C_KEY_FIELDS[ALevel];
  ALookup.RecordType := C_TYPE_ROUTE;
  case ALevel of
    rlRegion:
      begin
        Result  := OwnerIndex <> C_NO_COLUMN;
        LCityID := C_NO_ID;
        if Result then
          LCityID := FOwners[OwnerIndex].CityID;
        ALookup.TargetEntity := C_ENTITY_GEOGRAPHICS;
        ALookup.TargetType   := C_GEO_REGION;
        if chkOtherCity.Checked or (LCityID = C_NO_ID) then
        begin
          ALookup.FilterField := C_FIELD_LEVEL;
          ALookup.FilterValue := C_LEVEL_OPERATIONAL;
        end
        else
        begin
          ALookup.FilterField := C_FIELD_UPPER;
          ALookup.FilterValue := LCityID;
        end;
        ATitle := TLocalizer.Caption(C_CAP_ADD_REGION, 'Add Region');
      end;
    rlSubRegion:
      begin
        Result := FHasNode;
        ALookup.TargetEntity := C_ENTITY_GEOGRAPHICS;
        ALookup.TargetType   := C_GEO_SUBREGION;
        ALookup.FilterField  := C_FIELD_UPPER;
        ALookup.FilterValue  := FNode.RegionID;
        ATitle := TLocalizer.Caption(C_CAP_ADD_SUBREGION, 'Add Sub Region') + ' - ' + FNode.RegionName;
      end;
  else
    Result := FHasNode and (FNode.Level = rlSubRegion);
    ALookup.TargetEntity := C_ENTITY_HOTELS;
    ALookup.TargetType   := 0;
    ALookup.FilterField  := C_FIELD_SUBREGION;
    ALookup.FilterValue  := FNode.SubRegionID;
    ATitle := TLocalizer.Caption(C_CAP_ADD_HOTEL, 'Add Hotel') + ' - ' + FNode.Name;
  end;
end;

// Yeni kayıt: seçim listesinden bölge / alt bölge / otel seçilir, tür + güzergah + seçilen kayıt gönderilir
// (havalimanını sunucu güzergahtan yazar). Kayıt eklenince güzergah yeniden okunur ve yeni satır seçilir.
// Seçilen kayıt güzergahta zaten varsa eklenmez, mevcut satırı seçilir.
procedure TfrmRouteTree.AddRecord(ALevel: TRouteLevel);
var
  LClient: THVApiClient;
  LData: TJSONObject;
  LDataJson: string;
  LEntity: string;
  LExistingID: Integer;
  LLevel: TRouteLevel;
  LLookup: TEntityLookup;
  LOwnerID: Integer;
  LPickedID: Integer;
  LSelf: TfrmRouteTree;
  LTitle: string;
begin
  CloseEditor;
  CommitEdit;
  if (FLocks > 0) or not CanChange(gaCreate) or not BuildLookup(ALevel, LLookup, LTitle) then
    Exit;
  LPickedID := C_NO_ID;
  if not TfrmEntityPicker.Execute(LLookup, LTitle, LPickedID) or (LPickedID = C_NO_ID) then
    Exit;
  LExistingID := FTree.FindRecordID(ALevel, LPickedID);
  if LExistingID <> C_NO_ID then
  begin
    if ALevel = rlHotel then
    begin
      edtHotelSearch.Text := '';
      FillHotels(LExistingID);
    end
    else if ALevel = rlRegion then
      FillTree(rlRegion, LPickedID)
    else
    begin
      FTree.SetCollapsed(FNode.RegionID, False);
      FillTree(rlSubRegion, LExistingID);
    end;
    Exit;
  end;
  LData := TJSONObject.Create;
  try
    LData.AddPair(C_FIELD_TYPE, TJSONNumber.Create(C_TYPE_ROUTE));
    LData.AddPair(C_FIELD_AIRPORT, TJSONNumber.Create(C_NO_AIRPORT));
    LData.AddPair(C_FIELD_ROUTE, TJSONNumber.Create(FOwnerID));
    LData.AddPair(C_KEY_FIELDS[ALevel], TJSONNumber.Create(LPickedID));
    LDataJson := LData.ToJSON;
  finally
    LData.Free;
  end;
  if ALevel = rlSubRegion then
  begin
    // Yeni alt bölge kapalı bölgede görünmez.
    FTree.SetCollapsed(FNode.RegionID, False);
    FillTree(FNode.Level, FTree.NodeID(FNode));
  end;
  LClient  := TAppContext.Client;
  LEntity  := C_ENTITIES[ALevel];
  LLevel   := ALevel;
  LOwnerID := FOwnerID;
  LSelf    := Self;
  RunRequest(
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(LEntity, C_NEW_RECORD, LDataJson));
    end,
    procedure(AResult: string; AError: string; AState: TViewState)
    begin
      if AError <> '' then
        LSelf.lblInfo.Caption := AError
      else if LOwnerID = LSelf.FOwnerID then
      begin
        // Bölge satırı RegionID ile, alt bölge ve otel kayıt numarasıyla seçilir.
        if LLevel = rlRegion then
          LSelf.LoadRoute(LLevel, LPickedID)
        else
          LSelf.LoadRoute(LLevel, StrToIntDef(AResult, C_NO_ID));
      end;
    end, True);
end;

// AText: silinecek satırın adı ve sunucunun birlikte sileceği alt bölge / otel sayıları.
procedure TfrmRouteTree.DeleteRecord(ALevel: TRouteLevel; ARecordID: Integer; const AText: string);
var
  LClient: THVApiClient;
  LEntity: string;
  LID: Integer;
  LOwnerID: Integer;
  LSelf: TfrmRouteTree;
begin
  if (FLocks > 0) or not CanChange(gaDelete) then
    Exit;
  if not TfrmMessage.Confirm(C_MESSAGE_CONFIRM_DELETE, C_CONFIRM_FOCUS_NO,
    TLocalizer.Message(C_MESSAGE_CONFIRM_DELETE, 'Delete this record?'), AText) then
    Exit;
  LClient  := TAppContext.Client;
  LEntity  := C_ENTITIES[ALevel];
  LID      := ARecordID;
  LOwnerID := FOwnerID;
  LSelf    := Self;
  RunRequest(
    function: string
    begin
      LClient.EntityDelete(LEntity, LID);
      Result := '';
    end,
    procedure(AResult: string; AError: string; AState: TViewState)
    begin
      if AError <> '' then
        LSelf.lblInfo.Caption := AError
      else if (LOwnerID = LSelf.FOwnerID) and LSelf.FHasNode then
        // Silinen alt bölgenin yerine bölgesi seçilir (FillTree).
        LSelf.LoadRoute(LSelf.FNode.Level, LSelf.FTree.NodeID(LSelf.FNode));
    end, True);
end;

procedure TfrmRouteTree.btnRegionAddClick(Sender: TObject);
begin
  AddRecord(rlRegion);
end;

procedure TfrmRouteTree.btnSubRegionAddClick(Sender: TObject);
begin
  AddRecord(rlSubRegion);
end;

procedure TfrmRouteTree.btnHotelAddClick(Sender: TObject);
begin
  AddRecord(rlHotel);
end;

procedure TfrmRouteTree.btnNodeDeleteClick(Sender: TObject);
var
  LCount: string;
  LText: string;
begin
  CloseEditor;
  CommitEdit;
  if not FHasNode or (FNode.Entry = C_ROUTE_NO_ENTRY) then
    Exit;
  LCount := C_TEXT_UNKNOWN;
  if FHotelsLoaded then
    LCount := IntToStr(FNode.HotelCount);
  LText := FNode.Name;
  if FNode.Level = rlRegion then
    LText := LText + C_SEPARATOR + Format(C_LABEL_FORMAT, [TLocalizer.Caption(C_CAP_SUBREGION, 'Sub Region'),
      IntToStr(FNode.SubRegionCount)]);
  LText := LText + C_SEPARATOR + Format(C_LABEL_FORMAT, [TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'), LCount]);
  DeleteRecord(FNode.Level, FTree.RecordOf(FNode.Level, FNode.Entry).ID, LText);
end;

procedure TfrmRouteTree.btnHotelDeleteClick(Sender: TObject);
var
  LLevel: TRouteLevel;
  LRecord: TRouteRecord;
begin
  CloseEditor;
  CommitEdit;
  if RowRecord(grdHotels, grdHotels.Row, LLevel, LRecord) then
    DeleteRecord(LLevel, LRecord.ID, LRecord.Name);
end;

procedure TfrmRouteTree.btnRefreshClick(Sender: TObject);
begin
  CloseEditor;
  CommitEdit;
  if FLocks = 0 then
    LoadOwners;
end;

{ Çizim }

procedure TfrmRouteTree.grdDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect;
  AState: TGridDrawState);
var
  LAlign: Cardinal;
  LCanvas: TCanvas;
  LChevron: string;
  LColumn: Integer;
  LEditable: Boolean;
  LFrame: TRect;
  LGrid: TStringGrid;
  LHasRow: Boolean;
  LIsNode: Boolean;
  LLevel: TRouteLevel;
  LNode: TRouteNode;
  LRecord: TRouteRecord;
  LText: string;
  LTextRect: TRect;
begin
  LGrid   := TStringGrid(Sender);
  LCanvas := LGrid.Canvas;
  LColumn := CellColumn(LGrid, ACol);
  LText   := '';
  LAlign  := DT_LEFT;
  LNode   := Default(TRouteNode);
  // FTree, Setup'tan önce gelen çizimde yoktur.
  LHasRow := (FTree <> nil) and RowRecord(LGrid, ARow, LLevel, LRecord);
  LIsNode := (FTree <> nil) and (LGrid = grdTree) and (ARow >= C_FIXED_ROWS) and
    (ARow - C_FIXED_ROWS < FTree.NodeCount);
  if LIsNode then
    LNode := FTree.Node(ARow - C_FIXED_ROWS);
  LCanvas.Brush.Style := bsSolid;
  if ARow < C_FIXED_ROWS then
    LCanvas.Brush.Color := C_NAV_COLOR_PANE
  else if (LHasRow or LIsNode) and (ARow = LGrid.Row) then
    LCanvas.Brush.Color := C_NAV_COLOR_SELECTED
  else
    LCanvas.Brush.Color := C_NAV_COLOR_CARD;
  LCanvas.FillRect(ARect);
  // DefaultDrawing kapalıyken tuval tablonun yazı tipini kendiliğinden almaz.
  LCanvas.Font.Assign(LGrid.Font);
  LCanvas.Font.Color := C_NAV_COLOR_TEXT;
  LTextRect := ARect;
  InflateRect(LTextRect, -ScalePx(C_TEXT_MARGIN), 0);
  if (LColumn <> C_NO_COLUMN) or ((LGrid = grdTree) and (ACol = C_TREE_COL_HOTELS)) then
    LAlign := DT_RIGHT;
  if ARow < C_FIXED_ROWS then
    LText := HeaderText(LGrid, ACol)
  else if LColumn <> C_NO_COLUMN then
  begin
    if LHasRow then
    begin
      // Seçili satırda değiştirilebilen hücreler kutu olarak görünür.
      LEditable := (ARow = LGrid.Row) and CanChange(gaUpdate);
      if LEditable then
      begin
        LFrame := ARect;
        InflateRect(LFrame, -ScalePx(1), -ScalePx(C_CELL_PAD));
        LCanvas.Brush.Color := C_NAV_COLOR_CARD;
        LCanvas.Pen.Color   := C_NAV_COLOR_BORDER;
        LCanvas.Rectangle(LFrame);
      end;
      // Kaydedilmeyi bekleyen metin, kayıttaki değerin yerine gösterilir.
      if FEdit.Active and (FEdit.Grid = LGrid) and (FEdit.GridCol = ACol) and (FEdit.GridRow = ARow) then
        LText := FEdit.Text
      else
        LText := LRecord.Cells[LColumn];
    end;
  end
  else if LIsNode then
  begin
    if LNode.Level = rlRegion then
      LCanvas.Font.Style := [fsBold];
    if ACol = C_COL_NAME then
    begin
      LText := LNode.Name;
      Inc(LTextRect.Left, ScalePx(C_INDENT) - ScalePx(C_TEXT_MARGIN));
      if (LNode.Level = rlRegion) and (LNode.SubRegionCount > 0) then
      begin
        LChevron := C_GLYPH_CHEVRON_DOWN;
        if FTree.IsCollapsed(LNode.RegionID) then
          LChevron := C_GLYPH_CHEVRON_RIGHT;
        LFrame       := ARect;
        LFrame.Right := LFrame.Left + ScalePx(C_INDENT);
        LCanvas.Font.Name   := TNavPane.IconFontName;
        LCanvas.Font.Height := -ScalePx(C_CHEVRON_SIZE);
        LCanvas.Font.Style  := [];
        LCanvas.Brush.Style := bsClear;
        DrawText(LCanvas.Handle, PChar(LChevron), Length(LChevron), LFrame,
          DT_SINGLELINE or DT_VCENTER or DT_CENTER or DT_NOPREFIX);
        LCanvas.Font.Assign(LGrid.Font);
        LCanvas.Font.Color := C_NAV_COLOR_TEXT;
        LCanvas.Font.Style := [fsBold];
      end
      else if LNode.Level = rlSubRegion then
        Inc(LTextRect.Left, ScalePx(C_TEXT_MARGIN * 2));
    end
    else if FHotelsLoaded then
      LText := IntToStr(LNode.HotelCount)
    else
      LText := C_TEXT_UNKNOWN;
  end
  else if LHasRow then
  begin
    if ACol = C_COL_NAME then
      LText := LRecord.Name
    else
      LText := LRecord.SubRegionName;
  end;
  LCanvas.Brush.Style := bsClear;
  DrawText(LCanvas.Handle, PChar(LText), Length(LText), LTextRect,
    DT_SINGLELINE or DT_VCENTER or LAlign or DT_END_ELLIPSIS or DT_NOPREFIX);
end;

end.
