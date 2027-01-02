unit fTourPrices;

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Grids,
  fContractRow,
  uFieldPanel,
  uGridCellEdit,
  uRecordGrid;

type
  /// Ekranın altı tablosu: solda kontratlar ve seçili kontratın promosyonları, ortada ikisinin fiyatları, sağda
  /// (yalnızca satışta) ikisini kullanabilen diğer operatörler.
  TTourPane = (tpContracts, tpPromotions, tpPrices, tpPromoPrices, tpShares, tpPromoShares);

  /// Tablonun sütunu: satırın alanı, başlığı, 96 DPI genişliği (0: kalan yer) ve hücresi değiştirilebilir mi.
  TTourColumn = record
    Field: string;
    Title: string;
    Width: Integer;
    IsNumber: Boolean;
    IsEditable: Boolean;
    constructor Create(const AField: string; const ATitle: string; AWidth: Integer);
    /// Fiyat, yaş ya da KDV hücresi
    constructor CreatePrice(const AField: string; const ATitle: string);
  end;

  /// Sırada bekleyen hücre kaydı.
  TTourChange = record
    Pane: TTourPane;
    ID: Integer;
    Json: string;
  end;

  /// Tur kontratları ve fiyatları (Sql\150): 10254 Costs (tür 1, tedarikçi kontratları ve hizmet fiyatları) ve 10257
  /// Selling Rates (tür 2, operatör kontratları, tur x bölge fiyatları ve paylaşımlar). Kontrat seçilince
  /// promosyonları, fiyatları ve paylaşımları okunur. Fiyat hücrede değiştirilir ve sırayla kaydedilir; yetişkin
  /// fiyatından türeyen değerleri sunucu yazdığı için tablo kayıttan sonra yeniden okunur. 'TourContractEntryOpen'
  /// kapalıyken ekran salt okunurdur. Tag = FormID.
  TfrmTourPrices = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    btnRefresh: TButton;
    pnlLeft: TPanel;
    pnlCenter: TPanel;
    pnlRight: TPanel;
    pnlContracts: TPanel;
    pnlContractsTools: TPanel;
    lblContracts: TLabel;
    btnContractsNew: TButton;
    btnContractsEdit: TButton;
    btnContractsDelete: TButton;
    grdContracts: TDrawGrid;
    pnlPromotions: TPanel;
    pnlPromotionsTools: TPanel;
    lblPromotions: TLabel;
    btnPromotionsNew: TButton;
    btnPromotionsEdit: TButton;
    btnPromotionsDelete: TButton;
    grdPromotions: TDrawGrid;
    pnlPrices: TPanel;
    pnlPricesTools: TPanel;
    lblPrices: TLabel;
    btnPricesAdd: TButton;
    btnPricesRegion: TButton;
    btnPricesAll: TButton;
    btnPricesDelete: TButton;
    grdPrices: TDrawGrid;
    pnlPromoPrices: TPanel;
    pnlPromoPricesTools: TPanel;
    lblPromoPrices: TLabel;
    btnPromoPricesAdd: TButton;
    btnPromoPricesRegion: TButton;
    btnPromoPricesAll: TButton;
    btnPromoPricesDelete: TButton;
    grdPromoPrices: TDrawGrid;
    pnlShares: TPanel;
    pnlSharesTools: TPanel;
    lblShares: TLabel;
    btnSharesAdd: TButton;
    btnSharesDelete: TButton;
    grdShares: TDrawGrid;
    pnlPromoShares: TPanel;
    pnlPromoSharesTools: TPanel;
    lblPromoShares: TLabel;
    btnPromoSharesAdd: TButton;
    btnPromoSharesDelete: TButton;
    grdPromoShares: TDrawGrid;
    procedure FormResize(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnRecordClick(Sender: TObject);
    procedure btnDeleteClick(Sender: TObject);
    procedure btnAddClick(Sender: TObject);
    procedure btnAddAllClick(Sender: TObject);
  strict private
    FChanges: TQueue<TTourChange>;
    FChoices: TJSONObject;
    FColumns: array[TTourPane] of TArray<TTourColumn>;
    FEdits: array[TTourPane] of TGridCellEdit;
    FEntryOpen: Boolean;
    FGens: array[TTourPane] of Integer;
    FGrids: array[TTourPane] of TRecordGrid;
    FPending: Integer;
    FRows: array[TTourPane] of TJSONObject;
    FSaving: Boolean;
    FSavingPane: TTourPane;
    FType: Integer;
    procedure AddRows(APane: TTourPane; const AField: string; AValue: Integer);
    function CanWrite(AAction: Integer): Boolean;
    function CellOpen(APane: TTourPane; ACol: Integer; ARow: Integer; out AText: string): Boolean;
    function CellSave(APane: TTourPane; ACol: Integer; ARow: Integer; const AText: string): Boolean;
    procedure ChoicesLoaded(const AJson: string; const AError: string);
    function Choices(const AKind: string): TArray<TFieldChoice>;
    procedure ClearPane(APane: TTourPane);
    procedure ContractColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
    function ContractSetup(AItem: TJSONObject): TContractRowSetup;
    function CurrentItem(APane: TTourPane): TJSONObject;
    procedure GridSelect(Sender: TObject);
    /// Tablonun gönderilen ya da sırada bekleyen hücre kaydı var mı.
    function HasChanges(APane: TTourPane): Boolean;
    function Items(APane: TTourPane): TArray<TJSONObject>;
    procedure LoadChoices;
    procedure LoadPane(APane: TTourPane; ASelectID: Integer);
    function NewValues(APane: TTourPane): string;
    function PaneCaption(APane: TTourPane): string;
    function PaneOf(ASender: TObject): TTourPane;
    procedure PaneLoaded(APane: TTourPane; AGen: Integer; const AJson: string; const AError: string;
      ASelectID: Integer);
    procedure PickRow(APane: TTourPane; const AField: string; const ATitle: string; const AJson: string);
    function ListFilter(APane: TTourPane; AView: Integer): string;
    procedure ChangeSaved(const AChange: TTourChange; const AError: string);
    procedure ReloadCells(APane: TTourPane);
    function PriceOpen(ACol: Integer; ARow: Integer; out AText: string): Boolean;
    function PriceSave(ACol: Integer; ARow: Integer; const AText: string): Boolean;
    function PromoOpen(ACol: Integer; ARow: Integer; out AText: string): Boolean;
    function PromoSave(ACol: Integer; ARow: Integer; const AText: string): Boolean;
    function PromotionSetup(AItem: TJSONObject): TContractRowSetup;
    procedure RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
    procedure SelectionChanged(APane: TTourPane);
    procedure SendNext;
    procedure SetPending(ADelta: Integer);
    procedure Setup(AFormID: Integer; AType: Integer; const ATitle: string);
    procedure SetupColumns;
    procedure ShowInfo(const AText: string);
    procedure ShowRows(APane: TTourPane; ASelectID: Integer);
    function SourceChoices(APane: TTourPane): TArray<TFieldChoice>;
    procedure UpdateButtons;
  public
    /// Sayfa bu ekranda açılıyor mu: tourcontracts tablosunun sayfaları (10254, 10257).
    class function Supports(const AEntity: string): Boolean; static;
    /// Ekranı AParent içine gömülü açar; AType 1 alış, 2 satış. Dönen formun sahibi AParent'tır; çağıran,
    /// Busy True iken formu serbest bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; AFormID: Integer; AType: Integer;
      const ATitle: string): TfrmTourPrices; static;
    destructor Destroy; override;
    /// Sunucudan yanıt bekleniyor.
    function Busy: Boolean;
  end;

implementation

{$R *.dfm}

uses
  System.Math,
  System.Threading,
  Winapi.Windows,
  uApiClient,
  uAppContext,
  uAppTheme,
  uContractTexts,
  uEntityDefs,
  uEntityLookups,
  uJsonHelper,
  uLiveForms,
  uLocalizer,
  uNavPane,
  uNumberText,
  uUserGrants,
  fEntityPicker,
  fMessage;

const
  C_ENTITY_CONTRACTS  = 'tourcontracts';
  C_ENTITY_COSTS      = 'tourcosts';
  C_ENTITY_SALES      = 'toursales';
  C_ENTITY_SHARES     = 'tourshares';
  C_TYPE_COSTS        = 1;
  C_TYPE_SALES        = 2;
  C_PRICE_PANES       = [tpPrices, tpPromoPrices];
  C_SHARE_PANES       = [tpShares, tpPromoShares];
  // GetTourContractsList @View: 0 kontratlar, 1 promosyonlar, 2 seçim listeleri.
  C_VIEW_ROWS         = 0;
  C_VIEW_PROMOTIONS   = 1;
  C_VIEW_CHOICES      = 2;
  // Fiyat ve paylaşım listeleri @View: 1 eklenebilecek kayıtlar, 2 (satış) turun eklenebilecek bölgeleri.
  C_VIEW_ADD          = 1;
  C_VIEW_REGIONS      = 2;
  C_FIELD_ITEMS       = 'items';
  C_FIELD_KIND        = 'Kind';
  C_FIELD_ID          = 'ID';
  C_FIELD_NAME        = 'Name';
  C_FIELD_CODE        = 'Code';
  C_FIELD_CONTRACT    = 'ContractID';
  C_FIELD_MAIN        = 'MainID';
  C_FIELD_TYPE        = 'Type';
  C_FIELD_SOURCE      = 'SourceID';
  C_FIELD_PRODUCT     = 'ProductID';
  C_FIELD_TOUR        = 'ExcursionID';
  C_FIELD_REGION      = 'RegionID';
  C_FIELD_OPERATOR    = 'OperatorID';
  C_FIELD_PROVIDER    = 'ProviderID';
  C_FIELD_AGE_FROM    = 'AgeFrom';
  C_FIELD_AGE_TO      = 'AgeTo';
  C_KIND_ENTRY        = 'EntryOpen';
  C_CAP_SUPPLIER      = 23100;   // Supplier (Tedarikçi)
  C_CAP_OPERATOR      = 10035;   // Tour Operator (Tur Operatörü)
  C_CAP_OPERATORS     = 15378;   // Operators (Operatörler)
  C_CAP_COMPANY       = 21926;   // Operation Company (Operasyon Şirketi)
  C_CAP_CURRENCY      = 10667;   // Currency Unit (Döviz)
  C_CAP_METHOD        = 13808;   // Calculation Method (Hesaplama Yöntemi)
  C_CAP_AREA          = 11073;   // Operation Region (Operasyon Bölge)
  C_CAP_DATE_FROM     = 10747;   // Date From
  C_CAP_DATE_TO       = 10748;   // Date To
  C_CAP_SALES_FROM    = 22320;   // Sales Start Date
  C_CAP_SALES_TO      = 22321;   // Sales End Date
  C_CAP_SIGNED        = 22224;   // Signed Date
  C_CAP_NOTES         = 10243;   // Notes
  C_CAP_AGE_FROM      = 23139;   // Age From (Yaşından)
  C_CAP_AGE_TO        = 23140;   // Age To (Yaşına Kadar)
  C_CAP_ADULT         = 13083;   // Adult
  C_CAP_CHILD         = 13084;   // Child
  C_CAP_SINGLE        = 13317;   // Single
  C_CAP_EXTRA         = 12473;   // Extra
  C_CAP_VAT           = 10737;   // VAT (KDV)
  C_CAP_REGION        = 10538;   // Region (Bölge)
  C_CAP_TOUR          = 11092;   // Tour (Tur)
  C_CAP_SERVICE       = 11979;   // Service (Servis)
  C_CAP_CONTRACTS     = 13811;   // Contracts (Kontratlar)
  C_CAP_PROMOTIONS    = 13769;   // Promotions (Promosyonlar)
  C_CAP_PRICES        = 14548;   // Prices (Fiyatlar)
  C_CAP_RECORD_ID     = 10832;   // Record Id
  C_CAP_NEW           = 10612;   // New (Yeni)
  C_CAP_RECORD_NAME   = 11195;   // Record Name (Kayıt İsmi)
  C_CAP_RECORD_NO     = 10616;   // Record # (Kayıt No)
  C_CAP_RECORD_CODE   = 11196;   // Record Code (Kayıt Kodu)
  C_CAP_ADD_REGION    = 10223;   // Add Region (Bölge Ekle)
  C_CAP_LOADING       = 23713;   // Loading...
  C_CAP_SAVED         = 23727;   // Saved.
  C_MESSAGE_CONFIRM_DELETE = 20882;   // silme onayı (fBaseEdit ile aynı)
  C_CONFIRM_FOCUS_NO  = 2;
  C_ACTION_CREATE     = 0;
  C_ACTION_UPDATE     = 1;
  C_ACTION_DELETE     = 2;
  C_NO_ID             = 0;
  C_FIXED_ROWS        = 1;
  C_PERCENT           = 100;
  C_LEFT_COSTS        = 38;   // sol sütunun genişliği (%): alışta sağ sütun yoktur
  C_LEFT_SALES        = 32;
  C_RIGHT_SALES       = 22;
  C_BOTTOM_SHARE      = 38;   // alttaki promosyon tablolarının yüksekliği (%)
  C_WIDTH_DATE        = 84;
  C_WIDTH_PRICE       = 66;
  C_WIDTH_SHORT       = 60;
  C_WIDTH_NAME        = 160;
  C_WIDTH_REGION      = 110;
  C_WIDTH_ID          = 70;
  C_WIDTH_FIELD       = 260;  // penceredeki seçim listesi
  C_WIDTH_FIELD_DATE  = 120;
  C_WIDTH_FIELD_NUM   = 100;
  C_WIDTH_NOTES       = 540;
  C_WIDTH_SOURCE      = 400;
  C_MAX_NOTES         = 180;
  C_WIDTH_PICK_NAME   = 400;
  C_WIDTH_PICK_CODE   = 120;
  C_DEFAULT_RATE_BASE = 14181;   // Per Person
  C_DEFAULT_CHILD     = 50;      // çocuk fiyatının yetişkine oranı (%)

// Kontratın ya da promosyonun numarası üst tablodan gelir.
function ParentPane(APane: TTourPane): TTourPane;
begin
  if APane in [tpPromoPrices, tpPromoShares] then
    Result := tpPromotions
  else
    Result := tpContracts;
end;

function KeyField(APane: TTourPane; AType: Integer): string;
begin
  if APane in C_SHARE_PANES then
    Result := 'ShareID'
  else if not (APane in C_PRICE_PANES) then
    Result := C_FIELD_CONTRACT
  else if AType = C_TYPE_SALES then
    Result := 'SaleID'
  else
    Result := 'CostID';
end;

function EntityOf(APane: TTourPane; AType: Integer): string;
begin
  if APane in C_SHARE_PANES then
    Result := C_ENTITY_SHARES
  else if not (APane in C_PRICE_PANES) then
    Result := C_ENTITY_CONTRACTS
  else if AType = C_TYPE_SALES then
    Result := C_ENTITY_SALES
  else
    Result := C_ENTITY_COSTS;
end;

// Sunucunun tarihi (yyyy-mm-dd) kullanıcının kısa biçiminde gösterilir.
function CellText(AItem: TJSONObject; const AField: string): string;
begin
  Result := TJsonHelper.Str(AItem, AField);
  if AField.StartsWith('Date') or AField.StartsWith('Sales') then
    Result := LocalDateText(Result);
end;

{ TTourColumn }

constructor TTourColumn.Create(const AField: string; const ATitle: string; AWidth: Integer);
begin
  Field      := AField;
  Title      := ATitle;
  Width      := AWidth;
  IsNumber   := False;
  IsEditable := False;
end;

constructor TTourColumn.CreatePrice(const AField: string; const ATitle: string);
begin
  Create(AField, ATitle, C_WIDTH_PRICE);
  IsNumber   := True;
  IsEditable := True;
end;

{ TfrmTourPrices }

class function TfrmTourPrices.Supports(const AEntity: string): Boolean;
begin
  Result := SameText(AEntity, C_ENTITY_CONTRACTS);
end;

class function TfrmTourPrices.CreateEmbedded(AParent: TWinControl; AFormID: Integer; AType: Integer;
  const ATitle: string): TfrmTourPrices;
begin
  Result := TfrmTourPrices.Create(AParent);
  try
    Result.BorderStyle := bsNone;
    Result.Parent      := AParent;
    Result.Align       := alClient;
    Result.Setup(AFormID, AType, ATitle);
    Result.Visible := True;
  except
    Result.Free;
    raise;
  end;
end;

destructor TfrmTourPrices.Destroy;
var
  LPane: TTourPane;
begin
  OnResize := nil;
  for LPane := Low(TTourPane) to High(TTourPane) do
    FreeAndNil(FRows[LPane]);
  FChoices.Free;
  FChanges.Free;
  inherited;
end;

function TfrmTourPrices.Busy: Boolean;
begin
  Result := FPending > 0;
end;

procedure TfrmTourPrices.Setup(AFormID: Integer; AType: Integer; const ATitle: string);
var
  LColumn: TTourColumn;
  LNumbers: TRecordColumns;
  LPane: TTourPane;
  LTitles: TArray<string>;
  LWidths: TArray<Integer>;
begin
  // Tag = FormID: başlık ve yetki bu numaradan gelir.
  Tag      := AFormID;
  FType    := AType;
  FChanges := TQueue<TTourChange>.Create;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  lblTitle.Caption       := ATitle;
  lblInfo.Font.Color     := C_NAV_COLOR_SUBTLE;
  pnlRight.Visible       := FType = C_TYPE_SALES;
  btnPricesRegion.Visible      := FType = C_TYPE_SALES;
  btnPromoPricesRegion.Visible := FType = C_TYPE_SALES;
  btnContractsEdit.Caption     := TLocalizer.Text('TourPrices.Edit', 'Edit');
  btnPromotionsEdit.Caption    := btnContractsEdit.Caption;
  // Alışta bölge düğmesi yoktur: ekleme düğmesi onun yerine geçer.
  if FType = C_TYPE_COSTS then
  begin
    btnPricesAdd.Left      := btnPricesRegion.Left;
    btnPromoPricesAdd.Left := btnPromoPricesRegion.Left;
  end;
  if FType = C_TYPE_SALES then
    btnPricesAdd.Caption := TLocalizer.Text('TourPrices.AddTour', 'Add Tour')
  else
    btnPricesAdd.Caption := TLocalizer.Text('TourPrices.AddService', 'Add Service');
  btnPromoPricesAdd.Caption := btnPricesAdd.Caption;
  btnSharesAdd.Caption      := TLocalizer.Text('TourPrices.AddOperator', 'Add Operator');
  btnPromoSharesAdd.Caption := btnSharesAdd.Caption;
  SetupColumns;
  FGrids[tpContracts]   := TRecordGrid.CreateFor(grdContracts, [''], [0], []);
  FGrids[tpPromotions]  := TRecordGrid.CreateFor(grdPromotions, [''], [0], []);
  FGrids[tpPrices]      := TRecordGrid.CreateFor(grdPrices, [''], [0], []);
  FGrids[tpPromoPrices] := TRecordGrid.CreateFor(grdPromoPrices, [''], [0], []);
  FGrids[tpShares]      := TRecordGrid.CreateFor(grdShares, [''], [0], []);
  FGrids[tpPromoShares] := TRecordGrid.CreateFor(grdPromoShares, [''], [0], []);
  for LPane := Low(TTourPane) to High(TTourPane) do
  begin
    LTitles  := nil;
    LWidths  := nil;
    LNumbers := [];
    for LColumn in FColumns[LPane] do
    begin
      if LColumn.IsNumber then
        Include(LNumbers, Length(LTitles));
      LTitles := LTitles + [LColumn.Title];
      LWidths := LWidths + [LColumn.Width];
    end;
    FGrids[LPane].SetColumns(LTitles, LWidths, LNumbers);
    FGrids[LPane].OnSelect := GridSelect;
  end;
  FGrids[tpContracts].OnCellColor := ContractColor;
  TNavPane.ColorPanel(pnlContractsTools, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlPromotionsTools, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlPricesTools, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlPromoPricesTools, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlSharesTools, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlPromoSharesTools, C_NAV_COLOR_CONTENT);
  lblContracts.Caption   := PaneCaption(tpContracts);
  lblPromotions.Caption  := PaneCaption(tpPromotions);
  lblPrices.Caption      := PaneCaption(tpPrices);
  lblPromoPrices.Caption := PaneCaption(tpPromoPrices);
  lblShares.Caption      := PaneCaption(tpShares);
  lblPromoShares.Caption := PaneCaption(tpPromoShares);
  // Enter alttaki satırın aynı sütununa geçer: fiyatlar yukarıdan aşağı yazılır.
  FEdits[tpPrices]      := TGridCellEdit.CreateFor(grdPrices, True);
  FEdits[tpPrices].OnOpen      := PriceOpen;
  FEdits[tpPrices].OnSave      := PriceSave;
  FEdits[tpPromoPrices] := TGridCellEdit.CreateFor(grdPromoPrices, True);
  FEdits[tpPromoPrices].OnOpen := PromoOpen;
  FEdits[tpPromoPrices].OnSave := PromoSave;
  FormResize(Self);
  UpdateButtons;
  LoadChoices;
end;

function TfrmTourPrices.PaneCaption(APane: TTourPane): string;
begin
  case APane of
    tpContracts:   Result := TLocalizer.Caption(C_CAP_CONTRACTS, 'Contracts');
    tpPromotions:  Result := TLocalizer.Caption(C_CAP_PROMOTIONS, 'Promotions');
    tpPrices:      Result := TLocalizer.Caption(C_CAP_PRICES, 'Prices');
    tpPromoPrices: Result := TLocalizer.Text('TourPrices.PromotionPrices', 'Promotion Prices');
    tpShares:      Result := TLocalizer.Caption(C_CAP_OPERATORS, 'Operators');
  else
    Result := TLocalizer.Text('TourPrices.PromotionOperators', 'Promotion Operators');
  end;
end;

procedure TfrmTourPrices.SetupColumns;
var
  LDates: TArray<TTourColumn>;
  LPrices: TArray<TTourColumn>;
  LShares: TArray<TTourColumn>;
begin
  LDates := [
    TTourColumn.Create('DateFrom', TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'), C_WIDTH_DATE),
    TTourColumn.Create('DateTo', TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'), C_WIDTH_DATE),
    TTourColumn.Create('SalesFrom', TLocalizer.Caption(C_CAP_SALES_FROM, 'Sales Start Date'), C_WIDTH_DATE),
    TTourColumn.Create('SalesTo', TLocalizer.Caption(C_CAP_SALES_TO, 'Sales End Date'), C_WIDTH_DATE)];
  if FType = C_TYPE_SALES then
    FColumns[tpContracts] := [TTourColumn.Create('PartyName', TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'),
      C_WIDTH_NAME)]
  else
    FColumns[tpContracts] := [TTourColumn.Create('PartyName', TLocalizer.Caption(C_CAP_SUPPLIER, 'Supplier'),
      C_WIDTH_NAME)];
  FColumns[tpContracts] := FColumns[tpContracts] + LDates + [
    TTourColumn.Create('CurrencyCode', TLocalizer.Caption(C_CAP_CURRENCY, 'Currency Unit'), C_WIDTH_SHORT),
    TTourColumn.Create('ChildRate', TLocalizer.Text('TourPrices.ChildPercent', 'Child %'), C_WIDTH_SHORT),
    TTourColumn.Create(C_FIELD_AGE_FROM, TLocalizer.Caption(C_CAP_AGE_FROM, 'Age From'), C_WIDTH_SHORT),
    TTourColumn.Create(C_FIELD_AGE_TO, TLocalizer.Caption(C_CAP_AGE_TO, 'Age To'), C_WIDTH_SHORT),
    TTourColumn.Create('RateBaseName', TLocalizer.Caption(C_CAP_METHOD, 'Calculation Method'), C_WIDTH_NAME),
    TTourColumn.Create('AreaName', TLocalizer.Caption(C_CAP_AREA, 'Operation Region'), C_WIDTH_REGION),
    TTourColumn.Create(C_FIELD_CONTRACT, TLocalizer.Caption(C_CAP_RECORD_ID, 'Record Id'), C_WIDTH_ID)];
  FColumns[tpPromotions] := [TTourColumn.Create('RateBaseName', TLocalizer.Caption(C_CAP_METHOD, 'Calculation Method'),
    C_WIDTH_NAME)] + LDates + [
    TTourColumn.Create('AdultRate', TLocalizer.Text('TourPrices.AdultDiscount', 'Adult Discount'), C_WIDTH_DATE),
    TTourColumn.Create('ChildRate', TLocalizer.Text('TourPrices.ChildDiscount', 'Child Discount'), C_WIDTH_DATE),
    TTourColumn.Create(C_FIELD_CONTRACT, TLocalizer.Caption(C_CAP_RECORD_ID, 'Record Id'), C_WIDTH_ID)];

  if FType = C_TYPE_SALES then
    LPrices := [TTourColumn.Create('ExcursionName', TLocalizer.Caption(C_CAP_TOUR, 'Tour'), 0),
      TTourColumn.Create('RegionName', TLocalizer.Caption(C_CAP_REGION, 'Region'), C_WIDTH_REGION)]
  else
    LPrices := [TTourColumn.Create('ProductName', TLocalizer.Caption(C_CAP_SERVICE, 'Service'), 0)];
  LPrices := LPrices + [
    TTourColumn.CreatePrice('Adult', TLocalizer.Caption(C_CAP_ADULT, 'Adult')),
    TTourColumn.CreatePrice('Single', TLocalizer.Caption(C_CAP_SINGLE, 'Single')),
    TTourColumn.CreatePrice('Extra', TLocalizer.Caption(C_CAP_EXTRA, 'Extra')),
    TTourColumn.CreatePrice(C_FIELD_AGE_FROM, TLocalizer.Caption(C_CAP_AGE_FROM, 'Age From')),
    TTourColumn.CreatePrice(C_FIELD_AGE_TO, TLocalizer.Caption(C_CAP_AGE_TO, 'Age To')),
    TTourColumn.CreatePrice('Child', TLocalizer.Caption(C_CAP_CHILD, 'Child'))];
  if FType = C_TYPE_COSTS then
    LPrices := LPrices + [TTourColumn.CreatePrice('Vat', TLocalizer.Caption(C_CAP_VAT, 'VAT'))];
  FColumns[tpPrices]      := LPrices;
  FColumns[tpPromoPrices] := LPrices;

  LShares := [TTourColumn.Create('OperatorName', TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'), C_WIDTH_NAME)] +
    LDates;
  FColumns[tpShares]      := LShares;
  FColumns[tpPromoShares] := LShares;
end;

procedure TfrmTourPrices.FormResize(Sender: TObject);
var
  LPane: TTourPane;
begin
  // DFM okunurken (kontroller henüz yokken) gelebilir.
  if (pnlLeft = nil) or (pnlRight = nil) or (pnlPromoShares = nil) or (FGrids[High(TTourPane)] = nil) then
    Exit;
  if FType = C_TYPE_SALES then
    pnlLeft.Width := MulDiv(ClientWidth, C_LEFT_SALES, C_PERCENT)
  else
    pnlLeft.Width := MulDiv(ClientWidth, C_LEFT_COSTS, C_PERCENT);
  pnlRight.Width        := MulDiv(ClientWidth, C_RIGHT_SALES, C_PERCENT);
  pnlPromotions.Height  := MulDiv(pnlLeft.ClientHeight, C_BOTTOM_SHARE, C_PERCENT);
  pnlPromoPrices.Height := pnlPromotions.Height;
  pnlPromoShares.Height := pnlPromotions.Height;
  // Başlık, düğmelerin altında kalmaz.
  lblContracts.Width   := btnContractsNew.Left - lblContracts.Left;
  lblPromotions.Width  := btnPromotionsNew.Left - lblPromotions.Left;
  lblPrices.Width      := btnPricesAdd.Left - lblPrices.Left;
  lblPromoPrices.Width := btnPromoPricesAdd.Left - lblPromoPrices.Left;
  lblShares.Width      := btnSharesAdd.Left - lblShares.Left;
  lblPromoShares.Width := btnPromoSharesAdd.Left - lblPromoShares.Left;
  for LPane := Low(TTourPane) to High(TTourPane) do
    FGrids[LPane].SizeColumns;
end;

function TfrmTourPrices.PaneOf(ASender: TObject): TTourPane;
begin
  if (ASender = FGrids[tpPromotions]) or (ASender = btnPromotionsNew) or (ASender = btnPromotionsEdit) or
    (ASender = btnPromotionsDelete) then
    Result := tpPromotions
  else if (ASender = FGrids[tpPrices]) or (ASender = btnPricesAdd) or (ASender = btnPricesRegion) or
    (ASender = btnPricesAll) or (ASender = btnPricesDelete) then
    Result := tpPrices
  else if (ASender = FGrids[tpPromoPrices]) or (ASender = btnPromoPricesAdd) or (ASender = btnPromoPricesRegion) or
    (ASender = btnPromoPricesAll) or (ASender = btnPromoPricesDelete) then
    Result := tpPromoPrices
  else if (ASender = FGrids[tpShares]) or (ASender = btnSharesAdd) or (ASender = btnSharesDelete) then
    Result := tpShares
  else if (ASender = FGrids[tpPromoShares]) or (ASender = btnPromoSharesAdd) or (ASender = btnPromoSharesDelete) then
    Result := tpPromoShares
  else
    Result := tpContracts;
end;

// Yetki ve girişin bu sistemde açık olması; son denetim sunucudadır.
function TfrmTourPrices.CanWrite(AAction: Integer): Boolean;
begin
  case AAction of
    C_ACTION_CREATE: Result := TUserGrants.Can(Integer(Tag), gaCreate);
    C_ACTION_DELETE: Result := TUserGrants.Can(Integer(Tag), gaDelete);
  else
    Result := TUserGrants.Can(Integer(Tag), gaUpdate);
  end;
  Result := Result and FEntryOpen;
end;

procedure TfrmTourPrices.UpdateButtons;
var
  LContract: Boolean;
  LCreate: Boolean;
  LDelete: Boolean;
  LIdle: Boolean;
  LPromotion: Boolean;
begin
  LIdle      := not Busy;
  LContract  := FGrids[tpContracts].CurrentID <> C_NO_ID;
  LPromotion := FGrids[tpPromotions].CurrentID <> C_NO_ID;
  LCreate    := LIdle and CanWrite(C_ACTION_CREATE);
  LDelete    := LIdle and CanWrite(C_ACTION_DELETE);
  btnRefresh.Enabled           := LIdle;
  btnContractsNew.Enabled      := LCreate;
  btnPromotionsNew.Enabled     := LCreate and LContract;
  // Giriş kapalıyken pencere bilgileri görmek için açılır.
  btnContractsEdit.Enabled     := LIdle and LContract;
  btnPromotionsEdit.Enabled    := LIdle and LPromotion;
  btnContractsDelete.Enabled   := LDelete and LContract;
  btnPromotionsDelete.Enabled  := LDelete and LPromotion;
  btnPricesAdd.Enabled         := LCreate and LContract;
  btnPricesAll.Enabled         := LCreate and LContract;
  btnPricesRegion.Enabled      := LCreate and (FGrids[tpPrices].CurrentID <> C_NO_ID);
  btnPricesDelete.Enabled      := LDelete and (FGrids[tpPrices].CurrentID <> C_NO_ID);
  btnPromoPricesAdd.Enabled    := LCreate and LPromotion;
  btnPromoPricesAll.Enabled    := LCreate and LPromotion;
  btnPromoPricesRegion.Enabled := LCreate and (FGrids[tpPromoPrices].CurrentID <> C_NO_ID);
  btnPromoPricesDelete.Enabled := LDelete and (FGrids[tpPromoPrices].CurrentID <> C_NO_ID);
  btnSharesAdd.Enabled         := LCreate and LContract;
  btnSharesDelete.Enabled      := LDelete and (FGrids[tpShares].CurrentID <> C_NO_ID);
  btnPromoSharesAdd.Enabled    := LCreate and LPromotion;
  btnPromoSharesDelete.Enabled := LDelete and (FGrids[tpPromoShares].CurrentID <> C_NO_ID);
end;

procedure TfrmTourPrices.SetPending(ADelta: Integer);
begin
  FPending := Max(0, FPending + ADelta);
  UpdateButtons;
end;

// Gösterilecek bir şey yoksa ve giriş kapalıysa bunu söyler.
procedure TfrmTourPrices.ShowInfo(const AText: string);
begin
  lblInfo.Caption := AText;
  if (AText = '') and (FChoices <> nil) and not FEntryOpen then
    lblInfo.Caption := TLocalizer.Text('TourPrices.EntryClosed',
      'Tour contracts are still entered in the old system. This screen is view only.');
  lblInfo.Hint     := lblInfo.Caption;
  lblInfo.ShowHint := True;
end;

// İş arka planda yapılır; sonuç (metin, hata) ana thread'de ADone'a verilir.
procedure TfrmTourPrices.RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
var
  LDone: TProc<string, string>;
  LSelf: TfrmTourPrices;
  LTicket: Integer;
  LWork: TFunc<string>;
begin
  LDone   := ADone;
  LSelf   := Self;
  LTicket := TLiveForms.Ticket(Self);
  LWork   := AWork;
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
        LResult := LWork();
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          // Form yanıt beklenirken serbest kaldıysa sonuç atılır.
          if TLiveForms.IsLive(LTicket) then
          begin
            LSelf.SetPending(-1);
            LDone(LResult, LError);
          end;
        end);
    end);
end;

{ ---------- Seçim listeleri ---------- }

procedure TfrmTourPrices.LoadChoices;
var
  LClient: THVApiClient;
  LFilterJson: string;
  LSelf: TfrmTourPrices;
begin
  LClient     := TAppContext.Client;
  LFilterJson := Format('{"Language":"%s","Type":%d,"View":%d}', [TLocalizer.Language, FType, C_VIEW_CHOICES]);
  LSelf       := Self;
  ShowInfo(TLocalizer.Caption(C_CAP_LOADING, 'Loading...'));
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_CONTRACTS, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.ChoicesLoaded(AJson, AError);
    end);
end;

procedure TfrmTourPrices.ChoicesLoaded(const AJson: string; const AError: string);
var
  LChoice: TFieldChoice;
  LRoot: TJSONValue;
begin
  if AError <> '' then
  begin
    ShowInfo(AError);
    Exit;
  end;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  if LRoot is TJSONObject then
  begin
    FChoices.Free;
    FChoices := TJSONObject(LRoot);
  end
  else
    LRoot.Free;
  FEntryOpen := False;
  for LChoice in Choices(C_KIND_ENTRY) do
    FEntryOpen := LChoice.ID = 1;
  LoadPane(tpContracts, FGrids[tpContracts].CurrentID);
end;

function TfrmTourPrices.Choices(const AKind: string): TArray<TFieldChoice>;
var
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
begin
  Result := nil;
  LItems := nil;
  if FChoices <> nil then
    LItems := TJsonHelper.Find(FChoices, C_FIELD_ITEMS);
  if not (LItems is TJSONArray) then
    Exit;
  for LIndex := 0 to TJSONArray(LItems).Count - 1 do
  begin
    if TJSONArray(LItems).Items[LIndex] is TJSONObject then
    begin
      LItem := TJSONObject(TJSONArray(LItems).Items[LIndex]);
      if SameText(TJsonHelper.Str(LItem, C_FIELD_KIND), AKind) then
        Result := Result + [TFieldChoice.Create(TJsonHelper.Int(LItem, C_FIELD_ID),
          TJsonHelper.Str(LItem, C_FIELD_NAME))];
    end;
  end;
end;

{ ---------- Tablolar ---------- }

function TfrmTourPrices.Items(APane: TTourPane): TArray<TJSONObject>;
var
  LIndex: Integer;
  LItems: TJSONValue;
begin
  Result := nil;
  LItems := nil;
  if FRows[APane] <> nil then
    LItems := TJsonHelper.Find(FRows[APane], C_FIELD_ITEMS);
  if not (LItems is TJSONArray) then
    Exit;
  for LIndex := 0 to TJSONArray(LItems).Count - 1 do
  begin
    if TJSONArray(LItems).Items[LIndex] is TJSONObject then
      Result := Result + [TJSONObject(TJSONArray(LItems).Items[LIndex])];
  end;
end;

function TfrmTourPrices.CurrentItem(APane: TTourPane): TJSONObject;
var
  LItem: TJSONObject;
begin
  Result := nil;
  for LItem in Items(APane) do
  begin
    if TJsonHelper.Int(LItem, KeyField(APane, FType)) = FGrids[APane].CurrentID then
      Result := LItem;
  end;
end;

procedure TfrmTourPrices.ShowRows(APane: TTourPane; ASelectID: Integer);
var
  LCells: TArray<string>;
  LColumn: TTourColumn;
  LItem: TJSONObject;
  LRows: TArray<TRecordRow>;
begin
  LRows := nil;
  for LItem in Items(APane) do
  begin
    LCells := nil;
    for LColumn in FColumns[APane] do
      LCells := LCells + [CellText(LItem, LColumn.Field)];
    LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, KeyField(APane, FType)), LCells)];
  end;
  FGrids[APane].SetRows(LRows, ASelectID);
  // Seçilecek kayıt yoksa ilk satır seçilir.
  if (FGrids[APane].CurrentID = C_NO_ID) and (Length(LRows) > 0) then
    FGrids[APane].SelectID(LRows[0].ID);
end;

// Süresi geçen kontrat soluk yazılır.
procedure TfrmTourPrices.ContractColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
var
  LItem: TJSONObject;
begin
  for LItem in Items(tpContracts) do
  begin
    if (TJsonHelper.Int(LItem, C_FIELD_CONTRACT) = AID) and (TJsonHelper.Int(LItem, 'IsCurrent') = 0) then
      AText := C_NAV_COLOR_SUBTLE;
  end;
end;

procedure TfrmTourPrices.ClearPane(APane: TTourPane);
begin
  Inc(FGens[APane]);
  if FEdits[APane] <> nil then
    FEdits[APane].Cancel;
  FreeAndNil(FRows[APane]);
  FGrids[APane].SetRows(nil, C_NO_ID);
  if APane = tpContracts then
  begin
    ClearPane(tpPromotions);
    ClearPane(tpPrices);
    ClearPane(tpShares);
  end
  else if APane = tpPromotions then
  begin
    ClearPane(tpPromoPrices);
    ClearPane(tpPromoShares);
  end;
end;

// Listenin süzgeci: fiyat ve paylaşımda üst tablonun kontratı, promosyonda ana kontrat.
function TfrmTourPrices.ListFilter(APane: TTourPane; AView: Integer): string;
var
  LFilter: TJSONObject;
begin
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair('Language', TLocalizer.Language);
    LFilter.AddPair('View', TJSONNumber.Create(AView));
    if APane in [tpContracts, tpPromotions] then
      LFilter.AddPair(C_FIELD_TYPE, TJSONNumber.Create(FType))
    else
      LFilter.AddPair(C_FIELD_CONTRACT, TJSONNumber.Create(FGrids[ParentPane(APane)].CurrentID));
    if APane = tpPromotions then
      LFilter.AddPair(C_FIELD_MAIN, TJSONNumber.Create(FGrids[tpContracts].CurrentID));
    if AView = C_VIEW_REGIONS then
      LFilter.AddPair(C_FIELD_TOUR, TJSONNumber.Create(TJsonHelper.Int(CurrentItem(APane), C_FIELD_TOUR)));
    Result := LFilter.ToJSON;
  finally
    LFilter.Free;
  end;
end;

// Tablo ve ona bağlı tablolar boşaltılıp yeniden okunur; ASelectID (yoksa ilk satır) seçilir.
procedure TfrmTourPrices.LoadPane(APane: TTourPane; ASelectID: Integer);
var
  LClient: THVApiClient;
  LEntity: string;
  LFilterJson: string;
  LGen: Integer;
  LPane: TTourPane;
  LSelectID: Integer;
  LSelf: TfrmTourPrices;
  LView: Integer;
begin
  ClearPane(APane);
  UpdateButtons;
  if (APane in C_SHARE_PANES) and (FType <> C_TYPE_SALES) then
    Exit;
  if (APane <> tpContracts) and (FGrids[ParentPane(APane)].CurrentID = C_NO_ID) then
    Exit;
  LView := C_VIEW_ROWS;
  if APane = tpPromotions then
    LView := C_VIEW_PROMOTIONS;
  LClient     := TAppContext.Client;
  LEntity     := EntityOf(APane, FType);
  LFilterJson := ListFilter(APane, LView);
  LGen        := FGens[APane];
  LPane       := APane;
  LSelectID   := ASelectID;
  LSelf       := Self;
  ShowInfo(TLocalizer.Caption(C_CAP_LOADING, 'Loading...'));
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(LEntity, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.PaneLoaded(LPane, LGen, AJson, AError, LSelectID);
    end);
end;

procedure TfrmTourPrices.PaneLoaded(APane: TTourPane; AGen: Integer; const AJson: string; const AError: string;
  ASelectID: Integer);
var
  LRoot: TJSONValue;
begin
  // Bu arada başka bir kontrat seçildiyse yanıt atılır.
  if AGen <> FGens[APane] then
    Exit;
  if AError <> '' then
  begin
    ShowInfo(AError);
    Exit;
  end;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  if LRoot is TJSONObject then
  begin
    FreeAndNil(FRows[APane]);
    FRows[APane] := TJSONObject(LRoot);
  end
  else
    LRoot.Free;
  ShowRows(APane, ASelectID);
  if not Busy then
    ShowInfo('');
  SelectionChanged(APane);
end;

// Kontratın promosyonları, fiyatları ve operatörleri; promosyonun fiyatları ve operatörleri okunur.
procedure TfrmTourPrices.SelectionChanged(APane: TTourPane);
begin
  if APane = tpContracts then
  begin
    LoadPane(tpPromotions, C_NO_ID);
    LoadPane(tpPrices, C_NO_ID);
    LoadPane(tpShares, C_NO_ID);
  end
  else if APane = tpPromotions then
  begin
    LoadPane(tpPromoPrices, C_NO_ID);
    LoadPane(tpPromoShares, C_NO_ID);
  end;
  UpdateButtons;
end;

procedure TfrmTourPrices.GridSelect(Sender: TObject);
begin
  SelectionChanged(PaneOf(Sender));
end;

procedure TfrmTourPrices.btnRefreshClick(Sender: TObject);
begin
  if not Busy then
    LoadChoices;
end;

{ ---------- Kontrat ve promosyon penceresi ---------- }

// Fiyatları alınabilecek kayıtlar: alışta ve satışta bütün kontratlar, promosyonda kontratın öteki promosyonları.
function TfrmTourPrices.SourceChoices(APane: TTourPane): TArray<TFieldChoice>;
var
  LItem: TJSONObject;
  LName: string;
begin
  Result := nil;
  for LItem in Items(APane) do
  begin
    if APane = tpContracts then
      LName := TJsonHelper.Str(LItem, 'PartyName')
    else
      LName := TJsonHelper.Str(LItem, 'RateBaseName');
    LName  := Format('%s | %s - %s | %s', [LName, CellText(LItem, 'DateFrom'), CellText(LItem, 'DateTo'),
      TJsonHelper.Str(LItem, C_FIELD_CONTRACT)]);
    Result := Result + [TFieldChoice.Create(TJsonHelper.Int(LItem, C_FIELD_CONTRACT), LName)];
  end;
end;

// Yeni kontratın önerileri seçili kontrattan, promosyonun tarihleri kontratındandır.
function TfrmTourPrices.NewValues(APane: TTourPane): string;
var
  LField: string;
  LFields: TArray<string>;
  LItem: TJSONObject;
  LValues: TJSONObject;
begin
  LValues := TJSONObject.Create;
  try
    LItem := CurrentItem(tpContracts);
    if APane = tpPromotions then
      LFields := ['DateFrom', 'DateTo', 'SalesFrom', 'SalesTo']
    else
    begin
      LFields := ['CompanyID', 'CurrencyID', 'AreaID'];
      LValues.AddPair('RateBaseID', TJSONNumber.Create(C_DEFAULT_RATE_BASE));
      LValues.AddPair('ChildRate', TJSONNumber.Create(C_DEFAULT_CHILD));
    end;
    if LItem <> nil then
    begin
      for LField in LFields do
        LValues.AddPair(LField, TJsonHelper.Str(LItem, LField));
    end;
    Result := LValues.ToJSON;
  finally
    LValues.Free;
  end;
end;

function DateFields: TArray<TContractRowField>;
begin
  Result := [
    TContractRowField.Create('DateFrom', TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'), fkDate, C_WIDTH_FIELD_DATE),
    TContractRowField.Create('DateTo', TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'), fkDate, C_WIDTH_FIELD_DATE),
    TContractRowField.Create('SalesFrom', TLocalizer.Caption(C_CAP_SALES_FROM, 'Sales Start Date'), fkDate,
      C_WIDTH_FIELD_DATE),
    TContractRowField.Create('SalesTo', TLocalizer.Caption(C_CAP_SALES_TO, 'Sales End Date'), fkDate,
      C_WIDTH_FIELD_DATE)];
end;

function TfrmTourPrices.ContractSetup(AItem: TJSONObject): TContractRowSetup;
var
  LParty: TContractRowField;
begin
  if FType = C_TYPE_SALES then
    LParty := TContractRowField.CreateChoice(C_FIELD_OPERATOR, TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'),
      C_WIDTH_FIELD, Choices('Party'))
  else
    LParty := TContractRowField.CreateChoice(C_FIELD_PROVIDER, TLocalizer.Caption(C_CAP_SUPPLIER, 'Supplier'),
      C_WIDTH_FIELD, Choices('Party'));
  Result             := Default(TContractRowSetup);
  Result.Title       := TLocalizer.Text('TourPrices.Contract', 'Tour Contract');
  Result.Entity      := C_ENTITY_CONTRACTS;
  Result.EntryOpen   := FEntryOpen;
  Result.ParentField := C_FIELD_TYPE;
  Result.ParentID    := FType;
  Result.Fields := [LParty,
    TContractRowField.CreateChoice('CompanyID', TLocalizer.Caption(C_CAP_COMPANY, 'Operation Company'), C_WIDTH_FIELD,
      Choices('Company')),
    TContractRowField.CreateChoice('AreaID', TLocalizer.Caption(C_CAP_AREA, 'Operation Region'), C_WIDTH_FIELD,
      Choices('Area')),
    TContractRowField.CreateChoice('RateBaseID', TLocalizer.Caption(C_CAP_METHOD, 'Calculation Method'), C_WIDTH_FIELD,
      Choices('RateBase')),
    TContractRowField.CreateChoice('CurrencyID', TLocalizer.Caption(C_CAP_CURRENCY, 'Currency Unit'), C_WIDTH_FIELD_NUM,
      Choices('Currency'))] + DateFields + [
    TContractRowField.Create('Signed', TLocalizer.Caption(C_CAP_SIGNED, 'Signed Date'), fkDate, C_WIDTH_FIELD_DATE),
    TContractRowField.Create('ChildRate', TLocalizer.Text('TourPrices.ChildPercent', 'Child %'), fkDecimal,
      C_WIDTH_FIELD_NUM),
    TContractRowField.Create(C_FIELD_AGE_FROM, TLocalizer.Caption(C_CAP_AGE_FROM, 'Age From'), fkDecimal,
      C_WIDTH_FIELD_NUM),
    TContractRowField.Create(C_FIELD_AGE_TO, TLocalizer.Caption(C_CAP_AGE_TO, 'Age To'), fkDecimal, C_WIDTH_FIELD_NUM),
    TContractRowField.Create('Notes', TLocalizer.Caption(C_CAP_NOTES, 'Notes'), fkText, C_WIDTH_NOTES, C_MAX_NOTES)];
  if AItem = nil then
  begin
    Result.Title  := Result.Title + ' | ' + TLocalizer.Caption(C_CAP_NEW, 'New');
    Result.Values := NewValues(tpContracts);
    Result.Fields := Result.Fields + [TContractRowField.CreateChoice(C_FIELD_SOURCE,
      TLocalizer.Text('TourPrices.CopyFrom', 'Copy Prices From'), C_WIDTH_SOURCE, SourceChoices(tpContracts))];
  end;
end;

function TfrmTourPrices.PromotionSetup(AItem: TJSONObject): TContractRowSetup;
begin
  Result             := Default(TContractRowSetup);
  Result.Title       := TLocalizer.Text('TourPrices.Promotion', 'Promotion') + ' | ' +
    TJsonHelper.Str(CurrentItem(tpContracts), 'PartyName');
  Result.Entity      := C_ENTITY_CONTRACTS;
  Result.EntryOpen   := FEntryOpen;
  Result.ParentField := C_FIELD_MAIN;
  Result.ParentID    := FGrids[tpContracts].CurrentID;
  Result.Fields := [
    TContractRowField.CreateChoice('RateBaseID', TLocalizer.Caption(C_CAP_METHOD, 'Calculation Method'), C_WIDTH_FIELD,
      Choices('Discount')),
    TContractRowField.Create('AdultRate', TLocalizer.Text('TourPrices.AdultDiscount', 'Adult Discount'), fkDecimal,
      C_WIDTH_FIELD_NUM),
    TContractRowField.Create('ChildRate', TLocalizer.Text('TourPrices.ChildDiscount', 'Child Discount'), fkDecimal,
      C_WIDTH_FIELD_NUM)] + DateFields + [
    TContractRowField.Create('Notes', TLocalizer.Caption(C_CAP_NOTES, 'Notes'), fkText, C_WIDTH_NOTES, C_MAX_NOTES)];
  if AItem = nil then
  begin
    Result.Title  := Result.Title + ' | ' + TLocalizer.Caption(C_CAP_NEW, 'New');
    Result.Values := NewValues(tpPromotions);
    if Length(Items(tpPromotions)) > 0 then
      Result.Fields := Result.Fields + [TContractRowField.CreateChoice(C_FIELD_SOURCE,
        TLocalizer.Text('TourPrices.CopyFrom', 'Copy Prices From'), C_WIDTH_SOURCE, SourceChoices(tpPromotions))];
  end;
end;

// Yeni ya da seçili kontrat / promosyon; kaydedilince tablo yeniden okunur ve kayıt seçilir.
procedure TfrmTourPrices.btnRecordClick(Sender: TObject);
var
  LID: Integer;
  LItem: TJSONObject;
  LPane: TTourPane;
  LSetup: TContractRowSetup;
begin
  if Busy then
    Exit;
  LPane := PaneOf(Sender);
  LItem := nil;
  if (Sender = btnContractsEdit) or (Sender = btnPromotionsEdit) then
    LItem := CurrentItem(LPane);
  if LPane = tpPromotions then
    LSetup := PromotionSetup(LItem)
  else
    LSetup := ContractSetup(LItem);
  if LItem <> nil then
  begin
    LSetup.ID     := TJsonHelper.Int(LItem, C_FIELD_CONTRACT);
    LSetup.Values := LItem.ToJSON;
    LSetup.Title  := LSetup.Title + ' | ' + IntToStr(LSetup.ID);
  end;
  LID := TfrmContractRow.Execute(LSetup);
  if LID <> C_NO_ID then
    LoadPane(LPane, LID);
end;

{ ---------- Satır ekleme ve silme ---------- }

procedure TfrmTourPrices.btnDeleteClick(Sender: TObject);
var
  LClient: THVApiClient;
  LEntity: string;
  LID: Integer;
  LPane: TTourPane;
  LSelf: TfrmTourPrices;
begin
  LPane := PaneOf(Sender);
  LID   := FGrids[LPane].CurrentID;
  if Busy or (LID = C_NO_ID) or not CanWrite(C_ACTION_DELETE) then
    Exit;
  if not TfrmMessage.Confirm(C_MESSAGE_CONFIRM_DELETE, C_CONFIRM_FOCUS_NO,
    TLocalizer.Message(C_MESSAGE_CONFIRM_DELETE, 'Delete this record?')) then
    Exit;
  LClient := TAppContext.Client;
  LEntity := EntityOf(LPane, FType);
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
        LSelf.ShowInfo(AError)
      else
        LSelf.LoadPane(LPane, C_NO_ID);
    end);
end;

// Eklenebilecek kayıtlar sunucudan okunur ve seçim listesi açılır.
procedure TfrmTourPrices.btnAddClick(Sender: TObject);
var
  LClient: THVApiClient;
  LEntity: string;
  LField: string;
  LFilterJson: string;
  LPane: TTourPane;
  LSelf: TfrmTourPrices;
  LTitle: string;
  LView: Integer;
begin
  if Busy or not CanWrite(C_ACTION_CREATE) then
    Exit;
  LPane  := PaneOf(Sender);
  LView  := C_VIEW_ADD;
  LTitle := TButton(Sender).Caption;
  if (Sender = btnPricesRegion) or (Sender = btnPromoPricesRegion) then
  begin
    LView  := C_VIEW_REGIONS;
    LField := C_FIELD_REGION;
    LTitle := TLocalizer.Caption(C_CAP_ADD_REGION, 'Add Region') + ' | ' +
      TJsonHelper.Str(CurrentItem(LPane), 'ExcursionName');
  end
  else if LPane in C_SHARE_PANES then
    LField := C_FIELD_OPERATOR
  else if FType = C_TYPE_SALES then
    LField := C_FIELD_TOUR
  else
    LField := C_FIELD_PRODUCT;
  LClient     := TAppContext.Client;
  LEntity     := EntityOf(LPane, FType);
  LFilterJson := ListFilter(LPane, LView);
  LSelf       := Self;
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(LEntity, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      if AError <> '' then
        LSelf.ShowInfo(AError)
      else
        LSelf.PickRow(LPane, LField, LTitle, AJson);
    end);
end;

procedure TfrmTourPrices.PickRow(APane: TTourPane; const AField: string; const ATitle: string; const AJson: string);
var
  LColumns: TArray<TEntityColumn>;
  LID: Integer;
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LRoot: TJSONValue;
  LRow: TEntityLookupRow;
  LRows: TArray<TEntityLookupRow>;
begin
  SetLength(LColumns, 3);
  LColumns[0].FieldName := C_FIELD_NAME;
  LColumns[0].Title     := TLocalizer.Caption(C_CAP_RECORD_NAME, 'Record Name');
  LColumns[0].Width     := C_WIDTH_PICK_NAME;
  LColumns[1].FieldName := C_FIELD_ID;
  LColumns[1].Title     := TLocalizer.Caption(C_CAP_RECORD_NO, 'Record #');
  LColumns[1].Width     := C_WIDTH_PICK_CODE;
  LColumns[2].FieldName := C_FIELD_CODE;
  LColumns[2].Title     := TLocalizer.Caption(C_CAP_RECORD_CODE, 'Record Code');
  LColumns[2].Width     := C_WIDTH_PICK_CODE;
  LRows := nil;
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
          LItem      := TJSONObject(TJSONArray(LItems).Items[LIndex]);
          LRow       := Default(TEntityLookupRow);
          LRow.ID    := TJsonHelper.Int(LItem, C_FIELD_ID);
          LRow.Code  := TJsonHelper.Str(LItem, C_FIELD_CODE);
          LRow.Name  := TJsonHelper.Str(LItem, C_FIELD_NAME);
          LRow.Cells := [LRow.Name, IntToStr(LRow.ID), LRow.Code];
          LRows      := LRows + [LRow];
        end;
      end;
    end;
  finally
    LRoot.Free;
  end;
  LID := C_NO_ID;
  if TfrmEntityPicker.ExecuteRows(LColumns, LRows, ATitle, LID) and (LID <> C_NO_ID) then
    AddRows(APane, AField, LID);
end;

// AField boşsa bütün eksik satırlar eklenir.
procedure TfrmTourPrices.AddRows(APane: TTourPane; const AField: string; AValue: Integer);
var
  LBody: TJSONObject;
  LClient: THVApiClient;
  LDataJson: string;
  LEntity: string;
  LPane: TTourPane;
  LSelf: TfrmTourPrices;
begin
  LBody := TJSONObject.Create;
  try
    LBody.AddPair(C_FIELD_CONTRACT, TJSONNumber.Create(FGrids[ParentPane(APane)].CurrentID));
    if AField <> '' then
      LBody.AddPair(AField, TJSONNumber.Create(AValue));
    if AField = C_FIELD_REGION then
      LBody.AddPair(C_FIELD_TOUR, TJSONNumber.Create(TJsonHelper.Int(CurrentItem(APane), C_FIELD_TOUR)));
    LDataJson := LBody.ToJSON;
  finally
    LBody.Free;
  end;
  LClient := TAppContext.Client;
  LEntity := EntityOf(APane, FType);
  LPane   := APane;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(LEntity, C_NO_ID, LDataJson));
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.ShowInfo(AError)
      else
        LSelf.LoadPane(LPane, StrToIntDef(AResult, C_NO_ID));
    end);
end;

procedure TfrmTourPrices.btnAddAllClick(Sender: TObject);
begin
  if not Busy and CanWrite(C_ACTION_CREATE) then
    AddRows(PaneOf(Sender), '', C_NO_ID);
end;

{ ---------- Fiyat hücreleri ---------- }

function TfrmTourPrices.PriceOpen(ACol: Integer; ARow: Integer; out AText: string): Boolean;
begin
  Result := CellOpen(tpPrices, ACol, ARow, AText);
end;

function TfrmTourPrices.PriceSave(ACol: Integer; ARow: Integer; const AText: string): Boolean;
begin
  Result := CellSave(tpPrices, ACol, ARow, AText);
end;

function TfrmTourPrices.PromoOpen(ACol: Integer; ARow: Integer; out AText: string): Boolean;
begin
  Result := CellOpen(tpPromoPrices, ACol, ARow, AText);
end;

function TfrmTourPrices.PromoSave(ACol: Integer; ARow: Integer; const AText: string): Boolean;
begin
  Result := CellSave(tpPromoPrices, ACol, ARow, AText);
end;

function TfrmTourPrices.CellOpen(APane: TTourPane; ACol: Integer; ARow: Integer; out AText: string): Boolean;
var
  LItems: TArray<TJSONObject>;
  LRow: Integer;
begin
  AText  := '';
  LItems := Items(APane);
  LRow   := ARow - C_FIXED_ROWS;
  Result := (LRow >= 0) and (LRow <= High(LItems)) and (ACol <= High(FColumns[APane])) and
    FColumns[APane][ACol].IsEditable and CanWrite(C_ACTION_UPDATE);
  if Result then
    AText := TNumberText.EntryText(TJsonHelper.Str(LItems[LRow], FColumns[APane][ACol].Field));
end;

// Değer hemen tabloya yazılır ve sıraya girer; aynı satırın kayıtları yazıldıkları sırayla gider.
function TfrmTourPrices.CellSave(APane: TTourPane; ACol: Integer; ARow: Integer; const AText: string): Boolean;
var
  LBody: TJSONObject;
  LChange: TTourChange;
  LField: string;
  LItems: TArray<TJSONObject>;
  LRow: Integer;
  LValue: Double;
begin
  LItems := Items(APane);
  LRow   := ARow - C_FIXED_ROWS;
  if (LRow < 0) or (LRow > High(LItems)) then
    Exit(True);
  Result := TNumberText.TryParse(AText, LValue) and (LValue >= 0);
  if not Result then
  begin
    ShowInfo(TNumberText.ErrorText(AText, TLocalizer.Text('TourPrices.EnterNumber', 'Enter a number (0 or more).')));
    Exit;
  end;
  LField       := FColumns[APane][ACol].Field;
  LChange.Pane := APane;
  LChange.ID   := TJsonHelper.Int(LItems[LRow], KeyField(APane, FType));
  LBody := TJSONObject.Create;
  try
    LBody.AddPair(LField, TJSONNumber.Create(LValue));
    LChange.Json := LBody.ToJSON;
  finally
    LBody.Free;
  end;
  LItems[LRow].RemovePair(LField).Free;
  LItems[LRow].AddPair(LField, TJSONNumber.Create(LValue));
  ShowRows(APane, FGrids[APane].CurrentID);
  FChanges.Enqueue(LChange);
  SendNext;
end;

function TfrmTourPrices.HasChanges(APane: TTourPane): Boolean;
var
  LChange: TTourChange;
begin
  Result := FSaving and (FSavingPane = APane);
  for LChange in FChanges do
    Result := Result or (LChange.Pane = APane);
end;

procedure TfrmTourPrices.SendNext;
var
  LChange: TTourChange;
  LClient: THVApiClient;
  LEntity: string;
  LSelf: TfrmTourPrices;
begin
  if FSaving or (FChanges.Count = 0) then
    Exit;
  FSaving     := True;
  LChange     := FChanges.Dequeue;
  FSavingPane := LChange.Pane;
  LClient     := TAppContext.Client;
  LEntity     := EntityOf(LChange.Pane, FType);
  LSelf       := Self;
  RunRequest(
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(LEntity, LChange.ID, LChange.Json));
    end,
    procedure(AResult: string; AError: string)
    begin
      LSelf.ChangeSaved(LChange, AError);
    end);
end;

procedure TfrmTourPrices.ChangeSaved(const AChange: TTourChange; const AError: string);
begin
  FSaving := False;
  if AError <> '' then
    ShowInfo(AError)
  else
    ShowInfo(TLocalizer.Caption(C_CAP_SAVED, 'Saved.'));
  // Sırada aynı tablonun başka kaydı yoksa türeyen değerler okunur; varsa onun ardından okunacaktır.
  if not HasChanges(AChange.Pane) then
    ReloadCells(AChange.Pane);
  SendNext;
end;

// Satırlar tablo boşaltılmadan yenilenir: kullanıcı sıradaki hücreye yazıyor olabilir.
procedure TfrmTourPrices.ReloadCells(APane: TTourPane);
var
  LClient: THVApiClient;
  LEntity: string;
  LFilterJson: string;
  LGen: Integer;
  LPane: TTourPane;
  LSelf: TfrmTourPrices;
begin
  if FGrids[ParentPane(APane)].CurrentID = C_NO_ID then
    Exit;
  LClient     := TAppContext.Client;
  LEntity     := EntityOf(APane, FType);
  LFilterJson := ListFilter(APane, C_VIEW_ROWS);
  LGen        := FGens[APane];
  LPane       := APane;
  LSelf       := Self;
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(LEntity, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    var
      LInfo: string;
    begin
      // Yanıt beklenirken yeni bir hücre kaydı başladıysa onun okuması geçerlidir.
      if not LSelf.HasChanges(LPane) then
      begin
        LInfo := LSelf.lblInfo.Caption;
        LSelf.PaneLoaded(LPane, LGen, AJson, AError, LSelf.FGrids[LPane].CurrentID);
        if AError = '' then
          LSelf.ShowInfo(LInfo);
      end;
    end);
end;

end.
