unit fContracts;

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Grids,
  uContractPrices,
  uContractTexts,
  uFieldPanel,
  uRecordGrid,
  uStatePanel,
  uUserGrants,
  uViewState,
  fContractPrint,
  fContractRow,
  fContractYield;

type
  /// Seçim listesi satırı; ayrı birimdedir ki raporlar da kullansın.
  TContractChoice = uContractTexts.TContractChoice;

  TContractItems = TObjectList<TJSONObject>;

const
  /// Kopyalama ve revizyon pencerelerine verilen seçim listesindeki tür: kontratın revizyonları.
  C_KIND_REVISION = 'Revision';

type

  /// Otel kontratları (form 10239 Contract Monitor, 10240 Contract Entry, 10242 Contract Periods, 10241 Contract Rooms,
  /// 10243 Contract Rates, 10244 Actions, 10245 Special Offers ve 10247 Yield; Sql\093, 096, 099, 102, 107). Üstte
  /// kontrat listesi:
  /// arama, sezon, operatör, kullanım, durum ve export süzgeçleri, sunucuda sayfalama. Altta seçili kontratın
  /// bilgileri: General, Revisions, Periods, Rooms, Prices, Actions, Yield Management (fContractYield), Contract
  /// Sharing ve
  /// Cancellation Terms sekmeleri; Periods, Rooms, Rates, Actions ve Yield formları ekranı kendi sekmesiyle açar.
  /// Special Offers da Actions sekmesidir, yalnızca SPO'ları listeler. Dönemler, odalar ve fiyatlar seçili
  /// revizyonun; kişi kombinasyonları ve operatör payları seçili odanındır.
  /// Aksiyonlar revizyona değil kontrata bağlıdır.
  /// Copy Contract seçili kontrattan yeni taslak (fContractCopy; Sql\115), New Revision ona yeni bir fiyat revizyonu
  /// açar (fContractRevision; Sql\093); Deleted Contracts silineni geri alır (fDeletedContracts; Sql\116); Reports
  /// kontrat raporlarını, Price Query fiyat sorgusunu açar (fContractReports, Sql\117; fContractPriceQuery, Sql\118).
  /// Print, seçili revizyonun kontrat belgesini fContractPrint'te seçilen bölümlerle yazar: Excel, PDF ya da yazıcı
  /// (uContractPrint, Sql\119).
  /// Add, Update ve Delete açık sekmenin kaydınadır: kontrat (fContractEdit; Sql\093, 120), revizyon, dönem, paylaşım
  /// ve iptal koşulu (fContractRow, uContractRows; Sql\093, 096), oda (fContractRoom; Sql\096, 121). Kişi kombinasyonu
  /// ve operatör payı kendi tablolarının üstündeki düğmelerle değişir. Fiyat, tablonun hücresine yazılır
  /// (uContractPrices; Sql\099); Price History hücrenin geçmişini (fContractRateHistory), Average Rates revizyonun
  /// ortalamalarını (fContractAverageRates) gösterir (Sql\122). Price Effect (%) fiyatları kaydetmeden, yalnızca
  /// ekranda ve "geçersiz" damgalı çıktıda değiştirir. Aksiyonlar yalnızca görüntülenir.
  /// Kontrat girişi geçişe kadar eski sistemdedir (karar 25.12.2026): sunucu girişi, bu işler dahil,
  /// 'ContractEntryOpen' ile kapalı tutar. Web karşılığı: HVWeb\src\screens\contracts. Tag = FormID.
  TfrmContracts = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    btnPriceQuery: TButton;
    btnReports: TButton;
    btnContractFile: TButton;
    btnDeleted: TButton;
    btnCopy: TButton;
    btnRefresh: TButton;
    pnlFilter: TPanel;
    edtSearch: TEdit;
    cmbSeason: TComboBox;
    cmbOperator: TComboBox;
    cmbUsage: TComboBox;
    cmbStatus: TComboBox;
    chkExported: TCheckBox;
    lblCount: TLabel;
    btnPrevious: TButton;
    btnNext: TButton;
    grdList: TDrawGrid;
    splMain: TSplitter;
    pnlDetail: TPanel;
    lblContract: TLabel;
    pgcDetails: TPageControl;
    tabGeneral: TTabSheet;
    grdGeneral: TDrawGrid;
    mmoCountries: TMemo;
    tabRevisions: TTabSheet;
    pnlRevisions: TPanel;
    btnRevision: TButton;
    grdRevisions: TDrawGrid;
    mmoRemarks: TMemo;
    tabPeriods: TTabSheet;
    pnlPeriodRevision: TPanel;
    lblPeriodRevision: TLabel;
    cmbPeriodRevision: TComboBox;
    grdPeriods: TDrawGrid;
    tabRooms: TTabSheet;
    pnlRoomRevision: TPanel;
    lblRoomRevision: TLabel;
    cmbRoomRevision: TComboBox;
    grdRooms: TDrawGrid;
    splRooms: TSplitter;
    pnlRoom: TPanel;
    pnlRoomRows: TPanel;
    btnPaxOpen: TButton;
    btnPaxVisible: TButton;
    btnRoomShare: TButton;
    grdPaxes: TDrawGrid;
    splRoom: TSplitter;
    grdRoomShares: TDrawGrid;
    tabRates: TTabSheet;
    pnlRateRevision: TPanel;
    lblRateRevision: TLabel;
    cmbRateRevision: TComboBox;
    btnRateHistory: TButton;
    btnAverageRates: TButton;
    btnPaxHistory: TButton;
    lblRateLegend: TLabel;
    grdRates: TDrawGrid;
    splRates: TSplitter;
    lblRateView: TLabel;
    cmbRateView: TComboBox;
    pnlRatePaxes: TPanel;
    pnlPaxView: TPanel;
    lblPaxView: TLabel;
    cmbPaxView: TComboBox;
    chkAllPeriods: TCheckBox;
    lblPriceEffect: TLabel;
    edtPriceEffect: TEdit;
    pnlEffectNote: TPanel;
    lblEffectNote: TLabel;
    grdRatePaxes: TDrawGrid;
    tabActions: TTabSheet;
    grdActions: TDrawGrid;
    splActions: TSplitter;
    pnlAction: TPanel;
    grdActionRooms: TDrawGrid;
    splActionRooms: TSplitter;
    grdActionOperators: TDrawGrid;
    splActionCombos: TSplitter;
    grdActionCombos: TDrawGrid;
    tabYield: TTabSheet;
    tabShares: TTabSheet;
    grdShares: TDrawGrid;
    tabCancellations: TTabSheet;
    grdCancellations: TDrawGrid;
    lblViewOnly: TLabel;
    btnAdd: TButton;
    btnEdit: TButton;
    btnDelete: TButton;
    btnPrint: TButton;
    tmrSearch: TTimer;
    procedure btnAddClick(Sender: TObject);
    procedure btnCopyClick(Sender: TObject);
    procedure btnDeleteClick(Sender: TObject);
    procedure btnDeletedClick(Sender: TObject);
    procedure btnEditClick(Sender: TObject);
    procedure btnNextClick(Sender: TObject);
    procedure btnPaxFlagClick(Sender: TObject);
    procedure btnPreviousClick(Sender: TObject);
    procedure btnAverageRatesClick(Sender: TObject);
    procedure btnContractFileClick(Sender: TObject);
    procedure btnPriceQueryClick(Sender: TObject);
    procedure btnRateHistoryClick(Sender: TObject);
    procedure btnPrintClick(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnReportsClick(Sender: TObject);
    procedure btnRevisionClick(Sender: TObject);
    procedure btnRoomShareClick(Sender: TObject);
    procedure cmbRevisionChange(Sender: TObject);
    procedure edtPriceEffectChange(Sender: TObject);
    procedure edtSearchChange(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure pgcDetailsChange(Sender: TObject);
    procedure tmrSearchTimer(Sender: TObject);
  strict private
    /// Sunucudan yanıtı beklenen istek sayısı.
    FPending: Integer;
    /// Son hatalı isteğin durum paneli karşılığı.
    FErrorState: TViewState;
    FPrices: TContractPrices;
    FChoices: TArray<TContractChoice>;
    /// Süzgeç kutularının satırlarındaki numaralar (ilk satır 0 = hepsi).
    FSeasonIDs: TArray<Integer>;
    FOperatorIDs: TArray<Integer>;
    FUsageIDs: TArray<Integer>;
    FStatusIDs: TArray<Integer>;
    FPage: Integer;
    FTotal: Integer;
    FRecordID: Integer;
    /// Seçili kontratın sunucudan gelen kaydı; kopyalama penceresi alanlarını buradan alır.
    FRecord: TJSONObject;
    /// Liste okununca seçilecek kontrat (yeni açılan kopya).
    FSelectID: Integer;
    /// Kontrat okununca seçilecek revizyon (yeni açılan revizyon).
    FSelectRevisionID: Integer;
    FRevisions: TContractItems;
    FPeriods: TContractItems;
    FShares: TContractItems;
    FCancellations: TContractItems;
    /// Kontrat okununca seçilecek satır (yeni kaydedilen dönem, paylaşım ya da iptal koşulu) ve tablosu.
    FSelectGrid: TRecordGrid;
    FSelectRowID: Integer;
    FRooms: TContractItems;
    /// Seçili odanın kombinasyonları ve operatör payları.
    FPaxes: TContractItems;
    FRoomShares: TContractItems;
    /// Oda yeniden okununca seçilecek kombinasyon ve pay (az önce kaydedilen).
    FSelectPaxID: Integer;
    FSelectRoomShareID: Integer;
    /// Son seçilen oda (RoomID): revizyon değişince aynı oda seçili kalır.
    FRoomID: Integer;
    /// Kombinasyonları ve payları okunan (ya da istenen) kontrat odası (ContractRoomID).
    FLoadedRoomID: Integer;
    /// Birim fiyatları okunan (ya da istenen) revizyon ve kombinasyon fiyatları okunan kontrat odası.
    /// Actions sekmesinin türü: Special Offers formunda 14116, diğerlerinde 0 (hepsi).
    FActionCategoryID: Integer;
    /// Listedeki aksiyonların türleri.
    FActionCategories: TDictionary<Integer, Integer>;
    /// Aksiyonları okunan (ya da istenen) kontrat ve ayrıntısı okunan aksiyon.
    FLoadedActionsID: Integer;
    FLoadedActionID: Integer;
    /// Kaydedilen aksiyon; liste yeniden okununca seçilir.
    FSelectActionID: Integer;
    FListGrid: TRecordGrid;
    FGeneralGrid: TRecordGrid;
    FRevisionGrid: TRecordGrid;
    FPeriodGrid: TRecordGrid;
    FRoomGrid: TRecordGrid;
    FPaxGrid: TRecordGrid;
    FRoomShareGrid: TRecordGrid;
    FActionGrid: TRecordGrid;
    FActionRoomGrid: TRecordGrid;
    FActionOperatorGrid: TRecordGrid;
    FActionComboGrid: TRecordGrid;
    FShareGrid: TRecordGrid;
    /// Yazdırma penceresinin operatörleri: Shares tablosunun satırları, numaraları OperatorID
    FPrintShares: TArray<TRecordRow>;
    FCancellationGrid: TRecordGrid;
    FListState: TStatePanel;
    /// Yield sekmesi: günlük kontenjan, geçmişi ve kontenjan işlemleri.
    FYield: TfrmContractYield;
    procedure ActionSelected(Sender: TObject);
    procedure ApplyAction(const AJson: string);
    procedure ApplyActions(const AJson: string; ASelectID: Integer);
    procedure ApplyRecord(const AJson: string);
    procedure ApplyRoom(const AJson: string);
    procedure ArrangeFilter;
    procedure BuildActionGrids;
    procedure BuildGrids;
    procedure BuildRateGrids;
    procedure BuildRoomGrids;
    function CanEntry(AAction: TGrantAction): Boolean;
    function CanLeave: Boolean;
    function ChoiceName(const AKind: string; AID: Integer): string;
    procedure ChoicesLoaded(const AJson: string; const AError: string);
    procedure ClearRecord;
    function CurrentSeasonID: Integer;
    procedure FillFilter(ABox: TComboBox; const ATitle: string; const AKind: string; var AIDs: TArray<Integer>);
    function FilterJson: string;
    procedure DeleteFinished(const AError: string);
    procedure DetailSelected(Sender: TObject);
    procedure EditAction(AIsNew: Boolean);
    procedure EditRoom;
    procedure EditRow(AIsNew: Boolean);
    procedure FindContract(AID: Integer);
    function HasFilter: Boolean;
    function IsEntryOpen: Boolean;
    function ItemOf(AItems: TContractItems; const AKeyField: string; AID: Integer): TJSONObject;
    procedure ListLoaded(const AJson: string; const AError: string);
    procedure ListSelected(Sender: TObject);
    procedure LoadAction;
    procedure LoadActions;
    procedure LoadChoices;
    procedure LoadList;
    procedure LoadRates;
    procedure LoadRecord(AID: Integer);
    procedure LoadRoom;
    procedure LoadRoomCards;
    procedure PrintContract(const AJson: string; ATarget: TContractPrintTarget; AIsInvalid: Boolean);
    function ReadItems(ARoot: TJSONValue; const AName: string): TContractItems;
    procedure RateSelected(Sender: TObject);
    procedure RetryList(Sender: TObject);
    function RevisionChoices: TArray<TContractChoice>;
    procedure RevisionSelected(Sender: TObject);
    function RoomChoices(AItems: TContractItems; const ACodeField: string): TArray<TFieldChoice>;
    procedure RoomCardsLoaded(const AJson: string; const AError: string);
    procedure RoomSelected(Sender: TObject);
    function RowSetup(AIsNew: Boolean): TContractRowSetup;
    procedure RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
    function SelectedDetail(out AEntity: string; out AGrid: TRecordGrid): Boolean;
    function SelectedID(ABox: TComboBox; const AIDs: TArray<Integer>): Integer;
    procedure SelectRoom(AContractRoomID: Integer);
    procedure SetPending(ADelta: Integer);
    procedure Setup(AFormID: Integer; ARecordType: Integer; const ATitle: string);
    procedure ShowActionOperators(ARoot: TJSONValue);
    procedure ShowCancellations(ARoot: TJSONValue);
    procedure ShowGeneral(ARecord: TJSONObject);
    procedure ShowInfo(const AText: string);
    procedure ShowPeriods;
    procedure ShowRemarks;
    procedure ShowRevision;
    procedure ShowRevisions(ARoot: TJSONValue);
    procedure ShowRooms;
    procedure ShowShares(ARoot: TJSONValue);
    procedure SizeGrids;
    procedure UpdateButtons;
    procedure YieldChanged(Sender: TObject);
    procedure YieldFailed(const AText: string);
  strict private
    // Açık formlar: arka plandaki isteğin sonucu, form bu arada serbest kaldıysa uygulanmaz.
    class var FLive: TList<TfrmContracts>;
    class constructor CreateLive;
    class destructor DestroyLive;
    class function IsLive(AForm: TfrmContracts): Boolean; static;
  public
    /// Sayfa bu ekranda açılıyor mu: contracts tablosunun sayfaları (10239 - 10245 ve 10247).
    class function Supports(const AEntity: string): Boolean; static;
    /// Ekranı AParent içine gömülü açar; ARecordType sayfanın türüdür (2 = Periods, 3 = Rooms, 4 = Prices, 5 ve
    /// 6 = Actions, 7 = Yield sekmesiyle). Dönen formun sahibi AParent'tır; çağıran, Busy True iken formu
    /// serbest bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; AFormID: Integer; ARecordType: Integer;
      const ATitle: string): TfrmContracts; static;
    procedure AfterConstruction; override;
    destructor Destroy; override;
    /// Sunucudan yanıt bekleniyor.
    function Busy: Boolean;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows,
  Winapi.ShellAPI,
  System.Math,
  System.Threading,
  uApiClient,
  uAppContext,
  uAppTheme,
  uContractPrint,
  uDateText,
  uJsonHelper,
  uLocalizer,
  uNumberText,
  uNavPane,
  uShortcuts,
  uContractRows,
  fContractAction,
  fContractAverageRates,
  fContractFile,
  fContractCopy,
  fContractEdit,
  fContractPriceQuery,
  fContractRateHistory,
  fContractReports,
  fContractRevision,
  fContractRoom,
  fDeletedContracts,
  fMessage;

const
  C_ENTITY_CONTRACTS     = 'contracts';
  C_FORMAT_EFFECT        = '0.##';
  C_BASE_PPI             = 96;
  // Süzgeç satırı: soldaki boşluk, aralık ve sayaçla birlikte tam genişlik (96 DPI)
  C_FILTER_LEFT          = 24;
  C_FILTER_GAP           = 8;
  C_FILTER_WIDTH         = 1076;
  C_MIN_EFFECT           = -99.99;
  C_MAX_EFFECT           = 999;
  C_ENTITY_REVISIONS     = 'contractrevisions';
  C_ENTITY_SHARES        = 'contractshares';
  C_ENTITY_CANCELLATIONS = 'contractcancellations';
  C_ENTITY_PRINTS        = 'contractprints';
  C_ENTITY_PERIODS       = 'contractperiods';
  C_ENTITY_ROOMS         = 'contractrooms';
  C_ENTITY_ROOM_CARDS    = 'contractroomcards';
  C_ENTITY_ROOM_PAXES    = 'contractroompaxes';
  C_ENTITY_ROOM_SHARES   = 'contractroomshares';
  C_ENTITY_ACTIONS         = 'contractactions';
  C_ENTITY_ACTION_ROOMS    = 'contractactionrooms';
  C_ENTITY_ACTION_OPERATORS = 'contractactionoperators';
  C_ENTITY_ACTION_PAYMENTS = 'contractactionpayments';
  C_ENTITY_ACTION_COMBOS   = 'contractactioncombos';
  // Sayfa türleri ([system].[EntityFormID]): ekranı bu sekmeyle açar.
  C_TYPE_PERIODS         = 2;
  C_TYPE_ROOMS           = 3;
  C_TYPE_RATES           = 4;
  C_TYPE_ACTIONS         = 5;
  C_TYPE_SPECIAL_OFFERS  = 6;
  C_TYPE_YIELD           = 7;
  // Aksiyonun türü, tutar türü ve uzun konaklama kuralı (Commons numaraları; Sql\102, 104).
  C_ACTION_SPECIAL_OFFER = 14116;
  C_KEY_CONTRACT         = 'ContractID';
  C_FORM_CONTRACT_ENTRY  = 10240;   // Contract Entry: yeni kontratın, revizyonun ve geri almanın yetkisi
  C_FORM_CONTRACT_RATES  = 10243;   // Contract Rates: birim ve kombinasyon fiyatları
  C_FORM_CONTRACT_ROOMS  = 10241;   // Contract Rooms: odalar, kombinasyonlar ve operatör payları
  C_FORM_CONTRACT_PERIODS = 10242;   // Contract Periods
  C_FORM_CONTRACT_ACTIONS = 10244;   // Actions: bütün aksiyonlar
  C_FORM_CONTRACT_OFFERS  = 10245;   // Special Offers: yalnızca Special Offer'lar
  C_MESSAGE_CONFIRM_DELETE = 20882;   // silme onayı (fBaseEdit ile aynı)
  C_CONFIRM_FOCUS_NO     = 2;
  C_VIEW_CHOICES         = 1;
  C_NO_ID                = 0;
  C_FIRST_PAGE           = 1;
  C_PAGE_SIZE            = 100;
  C_FLAG_ON              = 1;
  C_KIND_SEASON          = 'Season';
  C_KIND_BOARD           = 'Board';
  C_KIND_CURRENCY        = 'Currency';
  C_KIND_MARKET          = 'Market';
  C_KIND_OPERATOR        = 'Operator';
  C_KIND_COMPANY         = 'Company';
  C_KIND_USAGE           = 'Usage';
  C_KIND_STATUS          = 'Status';
  C_KIND_HOTEL_STATUS    = 'HotelStatus';
  C_KIND_APPLICATION     = 'Application';
  C_KIND_PRICING         = 'Pricing';
  C_KIND_DURATION        = 'Duration';
  C_KIND_CHILDREN        = 'Children';
  C_KIND_PAYMENT         = 'Payment';
  C_KIND_PAYMENT_DAY     = 'PaymentDay';
  C_KIND_SHARING         = 'Sharing';
  C_KIND_PERIOD_CHANGE   = 'PeriodChange';
  C_KIND_ACTION_CATEGORY    = 'ActionCategory';
  C_KIND_ACTION_APPLICATION = 'ActionApplication';
  C_KIND_ACTION_AFFECTING   = 'ActionAffecting';
  C_KIND_ACTION_STATUS      = 'ActionStatus';
  C_FIELD_ITEMS          = 'items';
  C_FIELD_ITEM           = 'item';
  C_FIELD_TOTAL          = 'total';   // yanıtın satır sayısı; TotalCount kolonu satırlara yazılmaz (sunucu)
  C_FIELD_DATE_FROM      = 'DateFrom';
  C_FIELD_DATE_TO        = 'DateTo';
  C_FIELD_SALES_FROM     = 'SalesFrom';
  C_FIELD_SALES_TO       = 'SalesTo';
  C_FIELD_REVISION_NO    = 'RevisionNo';
  C_FIELD_REVISION_ID    = 'RevisionID';
  C_FIELD_ROOM_ID        = 'RoomID';
  C_FIELD_PERIOD_ID      = 'PeriodID';
  C_FIELD_CONTRACT_PAX   = 'ContractPaxID';
  C_FIELD_CONTRACT_ROOM  = 'ContractRoomID';
  C_FIELD_CONTRACT_CODE  = 'ContractCode';
  C_FIELD_ROOM_SHARE     = 'RoomShareID';
  C_FIELD_AMOUNT         = 'Amount';
  C_FIELD_IS_BUYING      = 'IsBuying';
  C_FIELD_ALLOTMENT      = 'Allotment';
  C_FIELD_GUARANTEED     = 'Guaranteed';
  C_FIELD_SINGLE_USE     = 'SingleUse';
  C_FIELD_HOTEL_NAME     = 'HotelName';
  C_FIELD_OPERATOR_NAME  = 'OperatorName';
  C_FIELD_OPERATOR_CODE  = 'OperatorCode';
  C_FIELD_SIGNED         = 'Signed';
  C_FIELD_REMARKS        = 'Remarks';
  // Kayıt tek istekte okunur; yanıtlar bu adlarla birleştirilir (LoadRecord).
  C_PART_RECORD          = 'record';
  C_PART_REVISIONS       = 'revisions';
  C_PART_SHARES          = 'shares';
  C_PART_CANCELLATIONS   = 'cancellations';
  C_PART_PERIODS         = 'periods';
  C_PART_ROOMS           = 'rooms';
  C_PART_PAXES           = 'paxes';
  C_PART_OPERATORS       = 'operators';
  C_PART_PAYMENTS        = 'payments';
  C_PART_COMBOS          = 'combos';
  // Fiyat tabloları: iki tablonun dönem kolonları alt alta gelsin diye genişlikler ortaktır.

  C_CAP_ALL              = 10155;   // All (Hepsi)
  C_CAP_YES              = 10002;   // Yes (Evet)
  C_CAP_NO               = 10003;   // No (Hayır)
  C_CAP_GENERAL          = 10038;   // General (Genel)
  C_CAP_CONTRACT_NO      = 11898;   // Contract # (Kontrat No)
  C_CAP_HOTEL            = 10740;   // Hotel (Otel)
  C_CAP_OPERATOR         = 10035;   // Tour Operator (Tur Operatörü)
  C_CAP_SEASON           = 11934;   // Season (Sezon)
  C_CAP_BOARD            = 10672;   // Board (Pansiyon Tipi)
  C_CAP_CURRENCY         = 11890;   // Currency (Döviz)
  C_CAP_USAGE            = 11352;   // Usage (Kullanım)
  C_CAP_MARKET           = 10549;   // Market (Pazar)
  C_CAP_COUNTRIES        = 20518;   // Countries (Ülkeler)
  C_CAP_COMPANY          = 10766;   // Company (Şirket)
  C_CAP_BUYING_CONTRACT  = 13716;   // Buying Contract (Alış Kontratı)
  C_CAP_DATE_FROM        = 10747;   // Date From (Başlama Tarihi)
  C_CAP_DATE_TO          = 10748;   // Date To (Bitiş Tarihi)
  C_CAP_SALES_FROM       = 22320;   // Sales Start Date (Satış Başlama)
  C_CAP_SALES_TO         = 22321;   // Sales End Date (Satış Bitiş)
  C_CAP_SIGNED_DATE      = 22224;   // Signed Date (İmzalanma Tarihi)
  C_CAP_STATUS           = 10306;   // Status (Durum)
  C_CAP_HOTEL_STATUS     = 21930;   // Contract Hotel Status (Kontrat Otel Durumu)
  C_CAP_REVISION_NO      = 23076;   // Revision No (Revizyon No)
  C_CAP_NOTES            = 10243;   // Notes (Notlar)
  C_CAP_SHARING          = 14319;   // Sharing (Paylaşım)
  C_CAP_EXPORTABLE       = 12714;   // Exportable (Export Edilebilir)
  C_CAP_PAYMENT          = 12397;   // Payment (Ödeme)
  C_CAP_PAYMENT_DAY      = 10778;   // Payment Day (Ödeme Günü)
  C_CAP_DIRECT_PAYMENT   = 12713;   // Direct Payment (Direkt Ödeme)
  C_CAP_APPLICATION      = 12054;   // Application (Uygulama)
  C_CAP_PRICING          = 12092;   // Pricing (Fiyatlandırma)
  C_CAP_DURATION         = 11928;   // Duration (Süre)
  C_CAP_CHILDREN         = 13313;   // Children (Çocuk)
  C_CAP_INFANT_AGE       = 10679;   // Age of Infant (Bebek Yaşı)
  C_CAP_MIN_ROOMS        = 22040;   // Min Rooms (Min Oda)
  C_CAP_MIN_STAY         = 14207;   // Minimum Stay (Minimum Konaklama)
  C_CAP_LINE             = 12179;   // Line (Satır)
  C_CAP_CODE             = 10615;   // Code (Kodu)
  C_CAP_DAYS             = 15014;   // Days (Gün Sayısı)
  C_CAP_RELEASE_DAYS     = 14382;   // Release Days (Opsiyon Günleri)
  C_CAP_PERIOD_CHANGE    = 14311;   // Pricing on Season Change (Sezon Değişiminde Fiyatlandırma)
  C_CAP_ROOM             = 10691;   // Room (Oda)
  C_CAP_ROOM_CODE        = 12085;   // Room Code (Oda Kodu)
  C_CAP_BASE_ROOM        = 10607;   // Base Room (Baz Oda)
  C_CAP_FORMULA          = 22235;   // Formula (Formül)
  C_CAP_ADULT            = 12275;   // Adult (Yetişkin)
  C_CAP_CHILD            = 10675;   // Child (Çocuk)
  C_CAP_INFANT           = 10676;   // Infant (Bebek)
  C_CAP_EXTRA_INFANT     = 22420;   // Extra Infant (İlave Bebek)
  C_CAP_COMBINATIONS     = 14075;   // Combinations (Kombinasyonlar)
  C_CAP_ALLOTMENT        = 13934;   // Allotment (Kontenjan)
  C_CAP_SINGLE_USE       = 12086;   // Single Use (Single Kullanım)
  C_CAP_AGES             = 12049;   // Child and Infant Ages
  C_CAP_ADULT_MULTIPLY   = 22334;   // Adult Multiply (Yetişkin Çarpan)
  C_CAP_CHILD_MULTIPLY   = 22335;   // Child Multiply (Çocuk Çarpan)
  C_CAP_OPEN             = 12235;   // Open (Açık)
  C_CAP_VISIBLE          = 10651;   // Visible (Kullanılabilir)
  C_CAP_CATEGORY         = 11923;   // Category (Kategori)
  C_CAP_AFFECT           = 14557;   // Affect to Rate (Fiyat Etkileme)
  C_CAP_AMOUNT           = 12105;   // Amount (Tutar)
  C_CAP_CONDITION        = 23925;   // Condition (Koşul)
  C_CAP_CALC_ORDER       = 14007;   // Calculation Order (Hesaplama Sırası)
  C_CAP_ROOMS            = 19238;   // Rooms (Odalar)
  C_CAP_CONFLICTS        = 23352;   // Conflicting Promos (Çakışan İndirimler)
  C_CAP_BUYING           = 12386;   // Buying (Alış)
  C_CAP_SELLING          = 12387;   // Selling (Satış)
  C_CAP_PAYMENTS         = 14652;   // Payments (Ödemeler)
  C_CAP_REPORTS          = 10573;   // Reports (Raporlar)
  C_CAP_PRINT            = 10184;   // Print (Yazdır)
  C_CAP_AVERAGE_RATES    = 22239;   // Average Rates (Ortalama Fiyatlar)
  C_CAP_PREVIOUS         = 10191;   // Previous (Önceki)
  C_CAP_NEXT             = 10189;   // Next (Sonraki)
  C_CAP_LOADING          = 23713;   // Loading... (035)

type
  /// General sekmesinin bir alanı: başlığı ve gösterilen değeri.
  TContractField = record
    Title: string;
    Value: string;
    constructor Create(const ATitle: string; const AValue: string);
  end;

constructor TContractField.Create(const ATitle: string; const AValue: string);
begin
  Title := ATitle;
  Value := AValue;
end;

function YesNo(AValue: Boolean): string;
begin
  if AValue then
    Result := TLocalizer.Caption(C_CAP_YES, 'Yes')
  else
    Result := TLocalizer.Caption(C_CAP_NO, 'No');
end;

function FlagText(ARow: TJSONObject; const AField: string): string;
begin
  Result := YesNo(TJsonHelper.Int(ARow, AField) = C_FLAG_ON);
end;

// Kapasite sınırları: "1 - 3"; ikisi aynıysa tek sayı.
function LimitText(ARow: TJSONObject; const AName: string): string;
begin
  Result := TJsonHelper.Str(ARow, AName + 'Max');
  if TJsonHelper.Str(ARow, AName + 'Min') <> Result then
    Result := TJsonHelper.Str(ARow, AName + 'Min') + ' - ' + Result;
end;

// Operatörün EB ödemesi: "30 % | 31.12.2026". Yanıtta operatörün alış ve satış satırları ayrıdır.
function PaymentText(APayments: TContractItems; AOperatorID: Integer; AIsBuying: Integer): string;
var
  LItem: TJSONObject;
begin
  Result := '';
  for LItem in APayments do
  begin
    if (TJsonHelper.Int(LItem, 'OperatorID') = AOperatorID) and
      (TJsonHelper.Int(LItem, C_FIELD_IS_BUYING) = AIsBuying) then
      Result := JoinText(PriceText(LItem, 'PaymentRate') + ' %', ' | ',
        TDateText.Show(TJsonHelper.Str(LItem, 'PaymentDate')));
  end;
end;

// Revizyon 0 kontratın ilk fiyatıdır.
function RevisionText(ARevisionNo: Integer): string;
begin
  if ARevisionNo = 0 then
    Result := TLocalizer.Text('Contracts.FirstPrice', 'First Price')
  else
    Result := IntToStr(ARevisionNo);
end;

{ TfrmContracts }

class constructor TfrmContracts.CreateLive;
begin
  FLive := TList<TfrmContracts>.Create;
end;

class destructor TfrmContracts.DestroyLive;
begin
  FreeAndNil(FLive);
end;

class function TfrmContracts.IsLive(AForm: TfrmContracts): Boolean;
begin
  Result := (FLive <> nil) and FLive.Contains(AForm);
end;

procedure TfrmContracts.AfterConstruction;
begin
  inherited;
  if FLive <> nil then
    FLive.Add(Self);
end;

destructor TfrmContracts.Destroy;
begin
  if FLive <> nil then
    FLive.Remove(Self);
  OnResize := nil;
  // DFM okunamadan çıkılmışsa kontroller nil olabilir.
  if tmrSearch <> nil then
    tmrSearch.Enabled := False;
  if edtSearch <> nil then
    edtSearch.OnChange := nil;
  if pgcDetails <> nil then
    pgcDetails.OnChange := nil;
  FRecord.Free;
  FActionCategories.Free;
  FRevisions.Free;
  FPeriods.Free;
  FShares.Free;
  FCancellations.Free;
  FRooms.Free;
  FPaxes.Free;
  FRoomShares.Free;
  inherited;
end;

class function TfrmContracts.Supports(const AEntity: string): Boolean;
begin
  Result := SameText(AEntity, C_ENTITY_CONTRACTS);
end;

class function TfrmContracts.CreateEmbedded(AParent: TWinControl; AFormID: Integer; ARecordType: Integer;
  const ATitle: string): TfrmContracts;
begin
  Result := TfrmContracts.Create(AParent);
  try
    Result.BorderStyle := bsNone;
    Result.Parent      := AParent;
    Result.Align       := alClient;
    Result.Setup(AFormID, ARecordType, ATitle);
    Result.Visible := True;
  except
    Result.Free;
    raise;
  end;
end;

function TfrmContracts.Busy: Boolean;
begin
  Result := (FPending > 0) or ((FYield <> nil) and FYield.Busy);
end;

procedure TfrmContracts.Setup(AFormID: Integer; ARecordType: Integer; const ATitle: string);
begin
  // Tag = FormID (10239 - 10245, 10247): başlık bu numaradan gelir.
  Tag   := AFormID;
  FPage := C_FIRST_PAGE;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlFilter, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlDetail, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlRevisions, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlPeriodRevision, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlRoomRevision, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlRoom, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlRoomRows, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlRateRevision, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlRatePaxes, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlPaxView, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlEffectNote, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlAction, C_NAV_COLOR_CONTENT);
  lblTitle.Caption         := ATitle;
  lblInfo.Font.Color       := C_NAV_COLOR_SUBTLE;
  lblCount.Font.Color      := C_NAV_COLOR_SUBTLE;
  lblViewOnly.Font.Color   := C_NAV_COLOR_SUBTLE;
  lblViewOnly.Caption      := TLocalizer.Text('Contracts.ViewOnly',
    'Contracts are still entered in the old system. This screen is view only.');
  tabRevisions.Caption     := TLocalizer.Text('Contracts.Revisions', 'Revisions');
  tabCancellations.Caption := TLocalizer.Text('Contracts.CancellationTerms', 'Cancellation Terms');
  lblPeriodRevision.Caption := TLocalizer.Text('Contracts.Revision', 'Revision');
  lblRoomRevision.Caption   := lblPeriodRevision.Caption;
  lblRateRevision.Caption   := lblPeriodRevision.Caption;
  lblRateView.Caption       := TLocalizer.Text('Contracts.View', 'View');
  lblPaxView.Caption        := lblRateView.Caption;
  btnRateHistory.Caption    := TLocalizer.Text('Contracts.PriceHistory', 'Price History');
  btnPaxHistory.Caption     := btnRateHistory.Caption;
  btnAverageRates.Caption   := TLocalizer.Caption(C_CAP_AVERAGE_RATES, 'Average Rates');
  lblPriceEffect.Caption    := TLocalizer.Text('Contracts.PriceEffect', 'Price Effect (%)');
  lblEffectNote.Font.Color  := C_NAV_COLOR_SUBTLE;
  lblRateLegend.Font.Color  := C_NAV_COLOR_SUBTLE;
  lblRateLegend.Caption     := TLocalizer.Text('Contracts.PriceLegend',
    '* multiplier of the period, ! price typed by hand');
  btnCopy.Caption          := TLocalizer.Text('Contracts.Copy', 'Copy Contract');
  btnCopy.Visible          := TUserGrants.Can(C_FORM_CONTRACT_ENTRY, gaCreate);
  btnRevision.Caption      := TLocalizer.Text('Contracts.NewRevision', 'New Revision');
  pnlRevisions.Visible     := btnCopy.Visible;
  btnPaxOpen.Caption       := TLocalizer.Text('Contracts.OpenClose', 'Open / Close');
  btnRoomShare.Caption     := TLocalizer.Text('Contracts.EditRoomShare', 'Edit Operator Share');
  pnlRoomRows.Visible      := TUserGrants.Can(C_FORM_CONTRACT_ROOMS, gaUpdate);
  btnDeleted.Caption       := TLocalizer.Text('Contracts.Deleted', 'Deleted Contracts');
  btnDeleted.Visible       := TUserGrants.Can(C_FORM_CONTRACT_ENTRY, gaDelete);
  btnReports.Caption       := TLocalizer.Caption(C_CAP_REPORTS, 'Reports');
  btnContractFile.Caption  := TLocalizer.Text('Contracts.File', 'Contract File');
  btnContractFile.Visible  := btnCopy.Visible;
  btnPrint.Caption         := TLocalizer.Caption(C_CAP_PRINT, 'Print');
  btnPriceQuery.Caption    := TLocalizer.Text('Contracts.PriceQuery', 'Price Query');
  btnPrevious.Hint         := TLocalizer.Caption(C_CAP_PREVIOUS, 'Previous');
  btnNext.Hint             := TLocalizer.Caption(C_CAP_NEXT, 'Next');
  FRevisions := TContractItems.Create(True);
  FPeriods   := TContractItems.Create(True);
  FRooms     := TContractItems.Create(True);
  FPaxes      := TContractItems.Create(True);
  FRoomShares := TContractItems.Create(True);
  FShares    := TContractItems.Create(True);
  FCancellations := TContractItems.Create(True);
  if ARecordType = C_TYPE_PERIODS then
    pgcDetails.ActivePage := tabPeriods
  else if ARecordType = C_TYPE_ROOMS then
    pgcDetails.ActivePage := tabRooms
  else if ARecordType = C_TYPE_RATES then
    pgcDetails.ActivePage := tabRates
  else if ARecordType in [C_TYPE_ACTIONS, C_TYPE_SPECIAL_OFFERS] then
    pgcDetails.ActivePage := tabActions
  else if ARecordType = C_TYPE_YIELD then
    pgcDetails.ActivePage := tabYield;
  if ARecordType = C_TYPE_SPECIAL_OFFERS then
    FActionCategoryID := C_ACTION_SPECIAL_OFFER;
  BuildGrids;
  BuildRoomGrids;
  BuildRateGrids;
  FActionCategories := TDictionary<Integer, Integer>.Create;
  BuildActionGrids;
  FYield := TfrmContractYield.CreateEmbedded(tabYield);
  FYield.OnBusy  := YieldChanged;
  FYield.OnError := YieldFailed;
  FillFilter(cmbSeason, TLocalizer.Caption(C_CAP_SEASON, 'Season'), C_KIND_SEASON, FSeasonIDs);
  FillFilter(cmbOperator, TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'), C_KIND_OPERATOR, FOperatorIDs);
  FillFilter(cmbUsage, TLocalizer.Caption(C_CAP_USAGE, 'Usage'), C_KIND_USAGE, FUsageIDs);
  FillFilter(cmbStatus, TLocalizer.Caption(C_CAP_STATUS, 'Status'), C_KIND_STATUS, FStatusIDs);
  TShortcuts.Bind(Self, scSearch, edtSearch);
  TShortcuts.Bind(Self, scRefresh, btnRefresh);
  ClearRecord;
  // Liste, durum ve kullanım adlarını seçim listesinden alır: önce o okunur (ChoicesLoaded).
  LoadChoices;
end;

procedure TfrmContracts.BuildGrids;
begin
  FListGrid := TRecordGrid.CreateFor(grdList, [TLocalizer.Caption(C_CAP_CONTRACT_NO, 'Contract #'),
    TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'), TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'),
    TLocalizer.Caption(C_CAP_SEASON, 'Season'), TLocalizer.Caption(C_CAP_BOARD, 'Board'),
    TLocalizer.Caption(C_CAP_CURRENCY, 'Currency'), TLocalizer.Caption(C_CAP_USAGE, 'Usage'),
    TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'), TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'),
    TLocalizer.Caption(C_CAP_SALES_FROM, 'Sales Start Date'), TLocalizer.Caption(C_CAP_SALES_TO, 'Sales End Date'),
    TLocalizer.Text('Contracts.Revisions', 'Revisions'), TLocalizer.Caption(C_CAP_STATUS, 'Status')],
    [80, 0, 110, 70, 80, 60, 70, 95, 95, 95, 95, 75, 95], [0, 11]);
  FListGrid.OnLeave  := CanLeave;
  FListGrid.OnSelect := ListSelected;
  // Alanlar yan yana iki sütunda: solda kontratın tarafları, sağda ödeme ve uygulama kuralları.
  FGeneralGrid := TRecordGrid.CreateFor(grdGeneral, [TLocalizer.Caption(C_CAP_GENERAL, 'General'), '',
    TLocalizer.Caption(C_CAP_PAYMENT, 'Payment'), ''], [170, 0, 190, 260], []);
  FRevisionGrid := TRecordGrid.CreateFor(grdRevisions, [TLocalizer.Caption(C_CAP_REVISION_NO, 'Revision No'),
    TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'), TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'),
    TLocalizer.Caption(C_CAP_SALES_FROM, 'Sales Start Date'), TLocalizer.Caption(C_CAP_SALES_TO, 'Sales End Date'),
    TLocalizer.Caption(C_CAP_SIGNED_DATE, 'Signed Date'), TLocalizer.Caption(C_CAP_STATUS, 'Status'),
    TLocalizer.Caption(C_CAP_HOTEL_STATUS, 'Contract Hotel Status'), TLocalizer.Caption(C_CAP_NOTES, 'Notes')],
    [90, 95, 95, 95, 95, 110, 95, 150, 0], []);
  FRevisionGrid.OnSelect := RevisionSelected;
  FShareGrid := TRecordGrid.CreateFor(grdShares, [TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'),
    TLocalizer.Caption(C_CAP_SHARING, 'Sharing'), TLocalizer.Caption(C_CAP_EXPORTABLE, 'Exportable'),
    TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'), TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'),
    TLocalizer.Caption(C_CAP_SALES_FROM, 'Sales Start Date'), TLocalizer.Caption(C_CAP_SALES_TO, 'Sales End Date'),
    TLocalizer.Caption(C_CAP_NOTES, 'Notes')], [220, 120, 110, 95, 95, 95, 95, 0], []);
  FCancellationGrid := TRecordGrid.CreateFor(grdCancellations, [TLocalizer.Caption(C_CAP_LINE, 'Line'),
    TLocalizer.Text('Contracts.DaysBefore', 'Days Before Arrival'),
    TLocalizer.Text('Contracts.PenaltyNights', 'Penalty Nights')], [60, 170, 170], [0, 1, 2]);
  FShareGrid.OnSelect        := DetailSelected;
  FCancellationGrid.OnSelect := DetailSelected;
  FListState := TStatePanel.CreateOver(grdList, RetryList);
end;

procedure TfrmContracts.BuildRoomGrids;
begin
  FPeriodGrid := TRecordGrid.CreateFor(grdPeriods, [TLocalizer.Caption(C_CAP_CODE, 'Code'),
    TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'), TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'),
    TLocalizer.Caption(C_CAP_DAYS, 'Days'), TLocalizer.Caption(C_CAP_MIN_STAY, 'Minimum Stay'),
    TLocalizer.Caption(C_CAP_RELEASE_DAYS, 'Release Days'),
    TLocalizer.Caption(C_CAP_PERIOD_CHANGE, 'Pricing on Season Change')], [80, 110, 110, 90, 150, 130, 0], [3, 4, 5]);
  FPeriodGrid.OnSelect := DetailSelected;
  FRoomGrid := TRecordGrid.CreateFor(grdRooms, [TLocalizer.Caption(C_CAP_ROOM, 'Room'),
    TLocalizer.Caption(C_CAP_CODE, 'Code'), TLocalizer.Caption(C_CAP_BASE_ROOM, 'Base Room'),
    TLocalizer.Caption(C_CAP_FORMULA, 'Formula'), TLocalizer.Text('Contracts.SellingRoom', 'Selling Room'),
    TLocalizer.Caption(C_CAP_ADULT, 'Adult'), TLocalizer.Caption(C_CAP_CHILD, 'Child'),
    TLocalizer.Caption(C_CAP_INFANT, 'Infant'), TLocalizer.Text('Contracts.MaxPax', 'Max Pax'),
    TLocalizer.Caption(C_CAP_EXTRA_INFANT, 'Extra Infant'), TLocalizer.Caption(C_CAP_COMBINATIONS, 'Combinations'),
    TLocalizer.Caption(C_CAP_ALLOTMENT, 'Allotment'), TLocalizer.Text('Contracts.Guaranteed', 'Guaranteed'),
    TLocalizer.Caption(C_CAP_SINGLE_USE, 'Single Use')],
    [0, 70, 75, 80, 95, 65, 60, 60, 65, 85, 110, 80, 80, 105], [8, 10, 11, 12, 13]);
  FRoomGrid.OnSelect := RoomSelected;
  FPaxGrid := TRecordGrid.CreateFor(grdPaxes, [TLocalizer.Caption(C_CAP_ADULT, 'Adult'),
    TLocalizer.Caption(C_CAP_CHILD, 'Child'), TLocalizer.Caption(C_CAP_AGES, 'Child and Infant Ages'),
    TLocalizer.Caption(C_CAP_ADULT_MULTIPLY, 'Adult Multiply'),
    TLocalizer.Caption(C_CAP_CHILD_MULTIPLY, 'Child Multiply'), TLocalizer.Caption(C_CAP_OPEN, 'Open'),
    TLocalizer.Caption(C_CAP_VISIBLE, 'Visible')], [60, 55, 0, 105, 100, 50, 90], [0, 1, 3, 4]);
  FRoomShareGrid := TRecordGrid.CreateFor(grdRoomShares, [TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'),
    TLocalizer.Caption(C_CAP_ROOM_CODE, 'Room Code'), TLocalizer.Caption(C_CAP_OPEN, 'Open'),
    TLocalizer.Caption(C_CAP_EXPORTABLE, 'Exportable'), TLocalizer.Caption(C_CAP_ALLOTMENT, 'Allotment'),
    TLocalizer.Text('Contracts.Guaranteed', 'Guaranteed'), TLocalizer.Caption(C_CAP_SINGLE_USE, 'Single Use'),
    TLocalizer.Text('Contracts.AllotmentPool', 'Allotment Pool')], [0, 80, 50, 110, 80, 80, 105, 125], [4, 5, 6]);
  FPaxGrid.OnSelect       := DetailSelected;
  FRoomShareGrid.OnSelect := DetailSelected;
end;

procedure TfrmContracts.BuildRateGrids;
begin
  FPrices := TContractPrices.CreateFor(grdRates, grdRatePaxes, cmbRateView, cmbPaxView, chkAllPeriods, RunRequest);
  FPrices.OnInfo       := ShowInfo;
  FPrices.OnRoomSelect := RateSelected;
  FPrices.PeriodDates  :=
    function(APeriodID: Integer): string
    begin
      Result := PeriodDatesText(FPeriods, APeriodID);
    end;
end;

procedure TfrmContracts.BuildActionGrids;
begin
  FActionGrid := TRecordGrid.CreateFor(grdActions, [TLocalizer.Caption(C_CAP_CATEGORY, 'Category'),
    TLocalizer.Caption(C_CAP_STATUS, 'Status'), TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'),
    TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'), TLocalizer.Caption(C_CAP_SALES_FROM, 'Sales Start Date'),
    TLocalizer.Caption(C_CAP_SALES_TO, 'Sales End Date'), TLocalizer.Caption(C_CAP_APPLICATION, 'Application'),
    TLocalizer.Caption(C_CAP_AFFECT, 'Affect to Rate'), TLocalizer.Caption(C_CAP_AMOUNT, 'Amount'),
    TLocalizer.Caption(C_CAP_CONDITION, 'Condition'), TLocalizer.Caption(C_CAP_CALC_ORDER, 'Calculation Order'),
    TLocalizer.Caption(C_CAP_ROOMS, 'Rooms'), TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'),
    TLocalizer.Caption(C_CAP_CONFLICTS, 'Conflicting Promos'), TLocalizer.Caption(C_CAP_NOTES, 'Notes')],
    [130, 80, 85, 85, 95, 95, 130, 170, 100, 170, 110, 60, 100, 120, 0], [8, 10, 11, 12, 13]);
  FActionGrid.OnSelect := ActionSelected;
  FActionRoomGrid := TRecordGrid.CreateFor(grdActionRooms, [TLocalizer.Caption(C_CAP_ROOM, 'Room'),
    TLocalizer.Caption(C_CAP_CODE, 'Code')], [0, 70], []);
  FActionOperatorGrid := TRecordGrid.CreateFor(grdActionOperators, [TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'),
    TLocalizer.Caption(C_CAP_BUYING, 'Buying'), TLocalizer.Caption(C_CAP_SELLING, 'Selling'),
    TLocalizer.Caption(C_CAP_AMOUNT, 'Amount'), TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'),
    TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'), TLocalizer.Caption(C_CAP_SALES_FROM, 'Sales Start Date'),
    TLocalizer.Caption(C_CAP_SALES_TO, 'Sales End Date'),
    TLocalizer.Caption(C_CAP_PAYMENTS, 'Payments') + ' | ' + TLocalizer.Caption(C_CAP_BUYING, 'Buying'),
    TLocalizer.Caption(C_CAP_PAYMENTS, 'Payments') + ' | ' + TLocalizer.Caption(C_CAP_SELLING, 'Selling')],
    [0, 50, 50, 70, 85, 85, 95, 95, 130, 130], [3]);
  FActionComboGrid := TRecordGrid.CreateFor(grdActionCombos, [TLocalizer.Caption(C_CAP_CATEGORY, 'Category'),
    TLocalizer.Caption(C_CAP_AMOUNT, 'Amount'), TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'),
    TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'), TLocalizer.Text('Contracts.NotCombinable', 'Not Combinable'),
    TLocalizer.Text('Contracts.Conflict', 'Conflict')], [0, 80, 85, 85, 110, 70], [1]);
end;

procedure TfrmContracts.SizeGrids;
begin
  if FActionComboGrid = nil then
    Exit;
  FListGrid.SizeColumns;
  FGeneralGrid.SizeColumns;
  FRevisionGrid.SizeColumns;
  FPeriodGrid.SizeColumns;
  FRoomGrid.SizeColumns;
  FPaxGrid.SizeColumns;
  FRoomShareGrid.SizeColumns;
  FPrices.SizeColumns;
  FActionGrid.SizeColumns;
  FActionRoomGrid.SizeColumns;
  FActionOperatorGrid.SizeColumns;
  FActionComboGrid.SizeColumns;
  FShareGrid.SizeColumns;
  FCancellationGrid.SizeColumns;
  if (FListState <> nil) and FListState.Visible then
    FListState.FitToHost;
end;

// Süzgeçler dar pencerede aynı oranda daralır: sayaçla ve sayfa düğmeleriyle çakışmaz. Artan yer sayacındır.
procedure TfrmContracts.ArrangeFilter;
var
  LFree: Integer;
  LLeft: Integer;

  function Scaled(AValue: Integer): Integer;
  begin
    Result := MulDiv(AValue, CurrentPPI, C_BASE_PPI);
  end;

  function Fitted(AValue: Integer): Integer;
  begin
    Result := MulDiv(Scaled(AValue), Min(LFree, Scaled(C_FILTER_WIDTH)), Scaled(C_FILTER_WIDTH));
  end;

  procedure Place(AControl: TControl; AWidth: Integer);
  begin
    AControl.SetBounds(LLeft, AControl.Top, Fitted(AWidth), AControl.Height);
    LLeft := LLeft + Fitted(AWidth + C_FILTER_GAP);
  end;

begin
  LLeft := Scaled(C_FILTER_LEFT);
  LFree := btnPrevious.Left - Scaled(C_FILTER_GAP) - LLeft;
  if LFree <= 0 then
    Exit;
  Place(edtSearch, 160);
  Place(cmbSeason, 120);
  Place(cmbOperator, 170);
  Place(cmbUsage, 120);
  Place(cmbStatus, 120);
  Place(chkExported, 200);
  lblCount.SetBounds(LLeft, lblCount.Top, Max(0, btnPrevious.Left - Scaled(C_FILTER_GAP) - LLeft), lblCount.Height);
end;

procedure TfrmContracts.FormResize(Sender: TObject);
begin
  ArrangeFilter;
  SizeGrids;
end;

procedure TfrmContracts.pgcDetailsChange(Sender: TObject);
begin
  SizeGrids;
  LoadRoom;
  LoadRates;
  LoadActions;
  FYield.Load(pgcDetails.ActivePage = tabYield);
  UpdateButtons;
end;

procedure TfrmContracts.ShowInfo(const AText: string);
begin
  lblInfo.Caption  := AText;
  lblInfo.Hint     := AText;
  lblInfo.ShowHint := AText <> '';
end;

function TfrmContracts.CanLeave: Boolean;
begin
  Result := not Busy;
end;

procedure TfrmContracts.UpdateButtons;
var
  LEntity: string;
  LGrid: TRecordGrid;
  LHasRow: Boolean;
  LIdle: Boolean;
begin
  LIdle := not Busy;
  btnRefresh.Enabled  := LIdle;
  btnCopy.Enabled     := LIdle and (FRecord <> nil);
  btnRevision.Enabled := btnCopy.Enabled;
  btnPrint.Enabled    := btnCopy.Enabled;
  btnDeleted.Enabled  := LIdle;
  // Revizyonun yenisi sekmenin kendi düğmesiyle açılır (New Revision).
  LHasRow           := SelectedDetail(LEntity, LGrid);
  btnAdd.Visible    := (LEntity <> '') and (LGrid <> FRevisionGrid) and CanEntry(gaCreate);
  btnEdit.Visible   := (LEntity <> '') and CanEntry(gaUpdate);
  btnDelete.Visible := (LEntity <> '') and CanEntry(gaDelete);
  btnAdd.Enabled    := LIdle and (Length(FChoices) > 0) and ((LGrid = nil) or (FRecord <> nil));
  btnEdit.Enabled   := LIdle and LHasRow;
  btnDelete.Enabled := btnEdit.Enabled and IsEntryOpen;
  btnPaxOpen.Enabled    := LIdle and IsEntryOpen and (FPaxGrid.CurrentID <> C_NO_ID);
  btnPaxVisible.Enabled := btnPaxOpen.Enabled;
  btnRoomShare.Enabled  := LIdle and (FRecord <> nil) and (FRoomShareGrid.CurrentID <> C_NO_ID);
  btnAverageRates.Enabled := LIdle and (FRecord <> nil) and (FRevisionGrid.CurrentID <> C_NO_ID);
  btnRateHistory.Enabled  := btnAverageRates.Enabled;
  btnPaxHistory.Enabled   := btnAverageRates.Enabled;
  btnReports.Enabled  := LIdle and (Length(FChoices) > 0);
  btnPriceQuery.Enabled := btnReports.Enabled;
  btnPrevious.Enabled := LIdle and (FPage > C_FIRST_PAGE);
  btnNext.Enabled     := LIdle and (FPage * C_PAGE_SIZE < FTotal);
end;

// Yield sekmesinin isteği başladı ya da bitti.
procedure TfrmContracts.YieldChanged(Sender: TObject);
begin
  UpdateButtons;
end;

procedure TfrmContracts.YieldFailed(const AText: string);
begin
  ShowInfo(AText);
end;

procedure TfrmContracts.SetPending(ADelta: Integer);
begin
  FPending := Max(0, FPending + ADelta);
  UpdateButtons;
end;

// İş arka planda yapılır; sonuç (metin, hata) ana thread'de ADone'a verilir.
procedure TfrmContracts.RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
var
  LSelf: TfrmContracts;
begin
  LSelf := Self;
  SetPending(1);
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
            LSelf.FErrorState := LState;
            LSelf.SetPending(-1);
            ADone(LResult, LError);
          end;
        end);
    end);
end;

// Yanıtın (ya da AName parçasının) items dizisindeki nesneler. Liste kopyaların sahibidir; çağıran serbest bırakır.
function TfrmContracts.ReadItems(ARoot: TJSONValue; const AName: string): TContractItems;
var
  LIndex: Integer;
  LItems: TJSONValue;
  LPart: TJSONValue;
begin
  Result := TContractItems.Create(True);
  try
    LPart := ARoot;
    if (AName <> '') and (ARoot is TJSONObject) then
      LPart := TJsonHelper.Find(TJSONObject(ARoot), AName);
    LItems := nil;
    if LPart is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LPart), C_FIELD_ITEMS);
    if LItems is TJSONArray then
    begin
      for LIndex := 0 to TJSONArray(LItems).Count - 1 do
      begin
        if TJSONArray(LItems).Items[LIndex] is TJSONObject then
          Result.Add(TJSONObject(TJSONArray(LItems).Items[LIndex].Clone));
      end;
    end;
  except
    Result.Free;
    raise;
  end;
end;

{ Seçim listeleri }

procedure TfrmContracts.LoadChoices;
var
  LClient: THVApiClient;
  LFilterJson: string;
  LSelf: TfrmContracts;
begin
  LFilterJson := Format('{"Language":"%s","View":%d}', [TLocalizer.Language, C_VIEW_CHOICES]);
  LClient     := TAppContext.Client;
  LSelf       := Self;
  FListState.ShowState(vsLoading);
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

procedure TfrmContracts.ChoicesLoaded(const AJson: string; const AError: string);
var
  LIndex: Integer;
  LItems: TContractItems;
  LRoot: TJSONValue;
  LSeasonID: Integer;
begin
  if AError <> '' then
  begin
    FListState.ShowError(FErrorState, AError);
    Exit;
  end;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := ReadItems(LRoot, '');
    try
      SetLength(FChoices, LItems.Count);
      for LIndex := 0 to LItems.Count - 1 do
      begin
        FChoices[LIndex].Kind          := TJsonHelper.Str(LItems[LIndex], 'Kind');
        FChoices[LIndex].ID            := TJsonHelper.Int(LItems[LIndex], 'ID');
        FChoices[LIndex].Name          := TJsonHelper.Str(LItems[LIndex], 'Name');
        FChoices[LIndex].Code          := TJsonHelper.Str(LItems[LIndex], 'Code');
        FChoices[LIndex].IconID        := TJsonHelper.Int(LItems[LIndex], 'IconID');
        FChoices[LIndex].IsOperational := TJsonHelper.Int(LItems[LIndex], 'IsOperational') = C_FLAG_ON;
        FChoices[LIndex].CountryIDs    := TJsonHelper.Str(LItems[LIndex], 'CountryIDs');
        FChoices[LIndex].DateFrom      := TJsonHelper.Str(LItems[LIndex], C_FIELD_DATE_FROM);
        FChoices[LIndex].DateTo        := TJsonHelper.Str(LItems[LIndex], C_FIELD_DATE_TO);
        FChoices[LIndex].GroupCode     := TJsonHelper.Str(LItems[LIndex], 'GroupCode');
      end;
    finally
      LItems.Free;
    end;
  finally
    LRoot.Free;
  end;
  FillFilter(cmbSeason, TLocalizer.Caption(C_CAP_SEASON, 'Season'), C_KIND_SEASON, FSeasonIDs);
  // Ekran bugünün sezonuyla açılır; seçim listesi bir kez okunduğu için kullanıcının sonraki seçimi ezilmez.
  LSeasonID := CurrentSeasonID;
  for LIndex := 0 to High(FSeasonIDs) do
  begin
    if FSeasonIDs[LIndex] = LSeasonID then
      cmbSeason.ItemIndex := LIndex;
  end;
  FillFilter(cmbOperator, TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'), C_KIND_OPERATOR, FOperatorIDs);
  FillFilter(cmbUsage, TLocalizer.Caption(C_CAP_USAGE, 'Usage'), C_KIND_USAGE, FUsageIDs);
  FillFilter(cmbStatus, TLocalizer.Caption(C_CAP_STATUS, 'Status'), C_KIND_STATUS, FStatusIDs);
  LoadList;
end;

// Bitmemiş sezonlardan ilk bitecek olanı: bugünün sezonu, iki sezon arasındaki boşlukta sıradaki sezon. Bütün yılları
// kapsayan S9999 en son bittiği için başka sezon varken seçilmez.
function TfrmContracts.CurrentSeasonID: Integer;
var
  LChoice: TContractChoice;
  LDateTo: string;
  LToday: string;
begin
  Result  := C_NO_ID;
  LDateTo := '';
  LToday  := FormatDateTime('yyyy-mm-dd', Date);
  for LChoice in FChoices do
  begin
    if (LChoice.Kind = C_KIND_SEASON) and (LChoice.DateTo >= LToday) and
      ((LDateTo = '') or (LChoice.DateTo < LDateTo)) then
    begin
      LDateTo := LChoice.DateTo;
      Result  := LChoice.ID;
    end;
  end;
end;

// Kutuyu doldurur; ilk satır "Season: All" gibi süzgecin adını da söyler. Seçili değer korunur.
procedure TfrmContracts.FillFilter(ABox: TComboBox; const ATitle: string; const AKind: string;
  var AIDs: TArray<Integer>);
var
  LChoice: TContractChoice;
  LIndex: Integer;
  LSelected: Integer;
begin
  LSelected := SelectedID(ABox, AIDs);
  AIDs      := [C_NO_ID];
  ABox.Items.BeginUpdate;
  try
    ABox.Items.Clear;
    ABox.Items.Add(ATitle + ': ' + TLocalizer.Caption(C_CAP_ALL, 'All'));
    for LChoice in FChoices do
    begin
      if LChoice.Kind = AKind then
      begin
        ABox.Items.Add(LChoice.Name);
        AIDs := AIDs + [LChoice.ID];
      end;
    end;
  finally
    ABox.Items.EndUpdate;
  end;
  ABox.ItemIndex := 0;
  for LIndex := 1 to High(AIDs) do
  begin
    if AIDs[LIndex] = LSelected then
      ABox.ItemIndex := LIndex;
  end;
end;

function TfrmContracts.SelectedID(ABox: TComboBox; const AIDs: TArray<Integer>): Integer;
begin
  Result := C_NO_ID;
  if (ABox.ItemIndex >= 0) and (ABox.ItemIndex <= High(AIDs)) then
    Result := AIDs[ABox.ItemIndex];
end;

function TfrmContracts.ChoiceName(const AKind: string; AID: Integer): string;
begin
  Result := ChoiceText(FChoices, AKind, AID);
end;

{ Liste }

function TfrmContracts.HasFilter: Boolean;
begin
  Result := (Trim(edtSearch.Text) <> '') or (cmbSeason.ItemIndex > 0) or (cmbOperator.ItemIndex > 0) or
    (cmbUsage.ItemIndex > 0) or (cmbStatus.ItemIndex > 0) or chkExported.Checked;
end;

function TfrmContracts.FilterJson: string;
var
  LFilter: TJSONObject;
begin
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair('Language', TLocalizer.Language);
    LFilter.AddPair('SeasonID', TJSONNumber.Create(SelectedID(cmbSeason, FSeasonIDs)));
    LFilter.AddPair('OperatorID', TJSONNumber.Create(SelectedID(cmbOperator, FOperatorIDs)));
    LFilter.AddPair('UsageID', TJSONNumber.Create(SelectedID(cmbUsage, FUsageIDs)));
    LFilter.AddPair('Status', TJSONNumber.Create(SelectedID(cmbStatus, FStatusIDs)));
    if chkExported.Checked then
      LFilter.AddPair('Exported', TJSONNumber.Create(C_FLAG_ON));
    LFilter.AddPair('Search', Trim(edtSearch.Text));
    LFilter.AddPair('Page', TJSONNumber.Create(FPage));
    LFilter.AddPair('PageSize', TJSONNumber.Create(C_PAGE_SIZE));
    Result := LFilter.ToJSON;
  finally
    LFilter.Free;
  end;
end;

procedure TfrmContracts.LoadList;
var
  LClient: THVApiClient;
  LFilterJson: string;
  LSelf: TfrmContracts;
begin
  LFilterJson := FilterJson;
  if FTotal = 0 then
    FListState.ShowState(vsLoading);
  LClient := TAppContext.Client;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_CONTRACTS, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.ListLoaded(AJson, AError);
    end);
end;

procedure TfrmContracts.ListLoaded(const AJson: string; const AError: string);
var
  LFirst: Integer;
  LItem: TJSONObject;
  LItems: TContractItems;
  LRoot: TJSONValue;
  LRows: TArray<TRecordRow>;
begin
  FTotal := 0;
  if AError <> '' then
  begin
    lblCount.Caption := '';
    UpdateButtons;
    FListState.ShowError(FErrorState, AError);
    Exit;
  end;
  LRows := nil;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    if LRoot is TJSONObject then
      FTotal := TJsonHelper.Int(TJSONObject(LRoot), C_FIELD_TOTAL);
    LItems := ReadItems(LRoot, '');
    try
      for LItem in LItems do
      begin
        LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, C_KEY_CONTRACT),
          [TJsonHelper.Str(LItem, C_KEY_CONTRACT), TJsonHelper.Str(LItem, C_FIELD_HOTEL_NAME),
          TJsonHelper.Str(LItem, C_FIELD_OPERATOR_CODE), TJsonHelper.Str(LItem, 'SeasonCode'),
          TJsonHelper.Str(LItem, 'BoardCode'), TJsonHelper.Str(LItem, 'CurrencyCode'),
          ChoiceName(C_KIND_USAGE, TJsonHelper.Int(LItem, 'UsageID')), TJsonHelper.Str(LItem, C_FIELD_DATE_FROM),
          TJsonHelper.Str(LItem, C_FIELD_DATE_TO), TJsonHelper.Str(LItem, C_FIELD_SALES_FROM),
          TJsonHelper.Str(LItem, C_FIELD_SALES_TO), NumberText(LItem, 'RevisionCount'),
          ChoiceName(C_KIND_STATUS, TJsonHelper.Int(LItem, 'Status'))])];
      end;
    finally
      LItems.Free;
    end;
  finally
    LRoot.Free;
  end;
  if FSelectID = C_NO_ID then
    FListGrid.SetRows(LRows, FRecordID)
  else
    FListGrid.SetRows(LRows, FSelectID);
  if FListGrid.CurrentID = C_NO_ID then
    ClearRecord
  else if FSelectID <> C_NO_ID then
    LoadRecord(FSelectID);
  FSelectID := C_NO_ID;
  LFirst := (FPage - 1) * C_PAGE_SIZE;
  if Length(LRows) > 0 then
  begin
    lblCount.Caption := Format('%d - %d / %d', [LFirst + 1, LFirst + Length(LRows), FTotal]);
    FListState.ShowState(vsData);
  end
  else
  begin
    lblCount.Caption := '0';
    if HasFilter then
      FListState.ShowState(vsNoMatch)
    else
      FListState.ShowState(vsEmpty);
  end;
  UpdateButtons;
end;

procedure TfrmContracts.RetryList(Sender: TObject);
begin
  if Length(FChoices) = 0 then
    LoadChoices
  else
    LoadList;
end;

// Geçersiz ya da sınır dışındaki değer etkisizdir; altındaki not nedenini söyler.
procedure TfrmContracts.edtPriceEffectChange(Sender: TObject);
var
  LEffect: Double;
  LNote: string;
  LText: string;
begin
  LEffect := 0;
  LNote   := '';
  LText   := Trim(edtPriceEffect.Text);
  if LText <> '' then
  begin
    if not TNumberText.TryParse(LText, LEffect) or (LEffect < C_MIN_EFFECT) or
      (LEffect > C_MAX_EFFECT) then
    begin
      LEffect := 0;
      LNote   := TNumberText.ErrorText(LText,
        TLocalizer.Text('Contracts.PriceEffectInvalid', 'Enter a number between -99.99 and 999.'));
    end
    else
    begin
      LEffect := RoundTo(LEffect, -2);
      if not IsZero(LEffect) then
        LNote := Format(TLocalizer.Text('Contracts.PriceEffectNote', 'Prices are shown with an effect of %s%%. ' +
          'They are calculated on this screen only and are not saved to the contract.'),
          [FormatFloat('+0.##;-0.##', LEffect)]);
    end;
  end;
  if FPrices <> nil then
    FPrices.PriceEffect := LEffect;
  lblEffectNote.Caption := LNote;
  lblEffectNote.Hint    := LNote;
  // Görünürken seçim satırının altında kalır.
  pnlEffectNote.Top     := pnlPaxView.Height;
  pnlEffectNote.Visible := LNote <> '';
end;

procedure TfrmContracts.edtSearchChange(Sender: TObject);
begin
  // Arama yazılırken her tuşta istek gitmesin: kısa bir beklemeden sonra okunur. Süzgeç kutuları da buradan geçer.
  tmrSearch.Enabled := False;
  tmrSearch.Enabled := True;
end;

procedure TfrmContracts.tmrSearchTimer(Sender: TObject);
begin
  if Busy then
    Exit;   // sunucu beklenirken zamanlayıcı açık kalır, sonra yeniden dener
  tmrSearch.Enabled := False;
  FPage := C_FIRST_PAGE;
  RetryList(Sender);
end;

procedure TfrmContracts.btnPreviousClick(Sender: TObject);
begin
  if Busy or (FPage <= C_FIRST_PAGE) then
    Exit;
  Dec(FPage);
  LoadList;
end;

procedure TfrmContracts.btnNextClick(Sender: TObject);
begin
  if Busy or (FPage * C_PAGE_SIZE >= FTotal) then
    Exit;
  Inc(FPage);
  LoadList;
end;

procedure TfrmContracts.btnRefreshClick(Sender: TObject);
begin
  if Busy then
    Exit;
  ShowInfo('');
  RetryList(Sender);
  if FRecordID <> C_NO_ID then
    LoadRecord(FRecordID);
end;

// Seçili kontratın revizyonları, FRevisions sırasıyla (ilk fiyat başta).
function TfrmContracts.RevisionChoices: TArray<TContractChoice>;
var
  LChoice: TContractChoice;
  LItem: TJSONObject;
begin
  Result := nil;
  for LItem in FRevisions do
  begin
    LChoice.Kind := C_KIND_REVISION;
    LChoice.ID   := TJsonHelper.Int(LItem, C_FIELD_REVISION_ID);
    LChoice.Name := Format('%s | %s - %s', [RevisionText(TJsonHelper.Int(LItem, C_FIELD_REVISION_NO)),
      TJsonHelper.Str(LItem, C_FIELD_DATE_FROM), TJsonHelper.Str(LItem, C_FIELD_DATE_TO)]);
    Result := Result + [LChoice];
  end;
end;

// Seçili kontratın kopyası; kopyalama penceresi kaynağın revizyonlarını da seçim listesi olarak alır.
procedure TfrmContracts.btnCopyClick(Sender: TObject);
var
  LFirstID: Integer;
  LItem: TJSONObject;
  LNewID: Integer;
begin
  if Busy or (FRecord = nil) then
    Exit;
  LFirstID := C_NO_ID;
  for LItem in FRevisions do
  begin
    if TJsonHelper.Int(LItem, C_FIELD_REVISION_NO) = 0 then
      LFirstID := TJsonHelper.Int(LItem, C_FIELD_REVISION_ID);
  end;
  LNewID := TfrmContractCopy.Execute(FRecord, FChoices + RevisionChoices, LFirstID);
  if LNewID <> C_NO_ID then
    FindContract(LNewID);
end;

// Seçili kontrata yeni revizyon; kaynak olarak Revisions sekmesinde seçili revizyon önerilir.
procedure TfrmContracts.btnRevisionClick(Sender: TObject);
var
  LNewID: Integer;
begin
  if Busy or (FRecord = nil) then
    Exit;
  LNewID := TfrmContractRevision.Execute(FRecord, FRevisions, RevisionChoices, FRevisionGrid.CurrentID);
  if LNewID <> C_NO_ID then
  begin
    FSelectRevisionID := LNewID;
    btnRefreshClick(Sender);
  end;
end;

{ Kayıt girişi }

function TfrmContracts.IsEntryOpen: Boolean;
begin
  Result := (FRecord <> nil) and (TJsonHelper.Int(FRecord, 'EntryOpen') = C_FLAG_ON);
end;

// Dönemlerin, odaların ve aksiyonların yetkisi kendi formundadır, diğerleri kontratınkini kullanır (sunucudaki kural).
function TfrmContracts.CanEntry(AAction: TGrantAction): Boolean;
begin
  if pgcDetails.ActivePage = tabPeriods then
    Result := TUserGrants.Can(C_FORM_CONTRACT_PERIODS, AAction)
  else if pgcDetails.ActivePage = tabRooms then
    Result := TUserGrants.Can(C_FORM_CONTRACT_ROOMS, AAction)
  else if pgcDetails.ActivePage = tabActions then
    Result := TUserGrants.Can(C_FORM_CONTRACT_ACTIONS, AAction) or
      ((FActionCategoryID = C_ACTION_SPECIAL_OFFER) and TUserGrants.Can(C_FORM_CONTRACT_OFFERS, AAction))
  else
    Result := TUserGrants.Can(C_FORM_CONTRACT_ENTRY, AAction);
end;

// Açık sekmede girilen kayıt türü ve tablosu; kontratın kendisinde AGrid nil, giriş olmayan sekmede AEntity boştur.
// Seçili kayıt varsa True döner.
function TfrmContracts.SelectedDetail(out AEntity: string; out AGrid: TRecordGrid): Boolean;
begin
  AEntity := '';
  AGrid   := nil;
  if pgcDetails.ActivePage = tabGeneral then
    AEntity := C_ENTITY_CONTRACTS
  else if pgcDetails.ActivePage = tabRevisions then
  begin
    AEntity := C_ENTITY_REVISIONS;
    AGrid   := FRevisionGrid;
  end
  else if pgcDetails.ActivePage = tabPeriods then
  begin
    AEntity := C_ENTITY_PERIODS;
    AGrid   := FPeriodGrid;
  end
  else if pgcDetails.ActivePage = tabRooms then
  begin
    AEntity := C_ENTITY_ROOMS;
    AGrid   := FRoomGrid;
  end
  else if pgcDetails.ActivePage = tabActions then
  begin
    AEntity := C_ENTITY_ACTIONS;
    AGrid   := FActionGrid;
  end
  else if pgcDetails.ActivePage = tabShares then
  begin
    AEntity := C_ENTITY_SHARES;
    AGrid   := FShareGrid;
  end
  else if pgcDetails.ActivePage = tabCancellations then
  begin
    AEntity := C_ENTITY_CANCELLATIONS;
    AGrid   := FCancellationGrid;
  end;
  Result := (AEntity <> '') and (FRecord <> nil) and ((AGrid = nil) or (AGrid.CurrentID <> C_NO_ID));
end;

procedure TfrmContracts.DetailSelected(Sender: TObject);
begin
  UpdateButtons;
end;

function TfrmContracts.ItemOf(AItems: TContractItems; const AKeyField: string; AID: Integer): TJSONObject;
var
  LItem: TJSONObject;
begin
  Result := nil;
  for LItem in AItems do
  begin
    if TJsonHelper.Int(LItem, AKeyField) = AID then
      Result := LItem;
  end;
end;

// Açık sekmenin satırı için kayıt penceresinin tanımı.
function TfrmContracts.RowSetup(AIsNew: Boolean): TContractRowSetup;
var
  LItem: TJSONObject;
  LMains: TArray<TFieldChoice>;
  LPeriod: TJSONObject;
  LPeriodID: Integer;

  // Yeni satırda kayıt yoktur (nil).
  function Current(AItems: TContractItems; const AKeyField: string; AGrid: TRecordGrid): TJSONObject;
  begin
    Result := nil;
    if not AIsNew then
      Result := ItemOf(AItems, AKeyField, AGrid.CurrentID);
  end;

begin
  if pgcDetails.ActivePage = tabRevisions then
    Result := TContractRows.Revision(FChoices, ItemOf(FRevisions, C_FIELD_REVISION_ID, FRevisionGrid.CurrentID))
  else if pgcDetails.ActivePage = tabShares then
    Result := TContractRows.Share(FChoices, Current(FShares, 'ShareID', FShareGrid))
  else if pgcDetails.ActivePage = tabCancellations then
    Result := TContractRows.Cancellation(Current(FCancellations, 'CancellationID', FCancellationGrid))
  else
  begin
    LItem     := Current(FPeriods, C_FIELD_PERIOD_ID, FPeriodGrid);
    LPeriodID := C_NO_ID;
    if LItem <> nil then
      LPeriodID := FPeriodGrid.CurrentID;
    LMains := nil;
    // Fiyatı alınabilecek dönemler: aynı revizyonun kendi fiyatı olan diğer dönemleri.
    for LPeriod in FPeriods do
    begin
      if (TJsonHelper.Int(LPeriod, C_FIELD_REVISION_ID) = FRevisionGrid.CurrentID) and
        (TJsonHelper.Int(LPeriod, 'MainPeriodID') = C_NO_ID) and
        (TJsonHelper.Int(LPeriod, C_FIELD_PERIOD_ID) <> LPeriodID) then
        LMains := LMains + [TFieldChoice.Create(TJsonHelper.Int(LPeriod, C_FIELD_PERIOD_ID),
          Format('%s | %s - %s', [TJsonHelper.Str(LPeriod, 'Code'), TJsonHelper.Str(LPeriod, C_FIELD_DATE_FROM),
          TJsonHelper.Str(LPeriod, C_FIELD_DATE_TO)]))];
    end;
    Result := TContractRows.Period(FChoices, LMains, LItem,
      (LItem = nil) and (ItemOf(FPeriods, C_FIELD_REVISION_ID, FRevisionGrid.CurrentID) = nil));
  end;
  Result.EntryOpen := IsEntryOpen;
  Result.ParentID  := FRecordID;
  if Result.ParentField = C_FIELD_REVISION_ID then
    Result.ParentID := FRevisionGrid.CurrentID;
end;

procedure TfrmContracts.EditRow(AIsNew: Boolean);
var
  LEntity: string;
  LGrid: TRecordGrid;
  LSavedID: Integer;
begin
  if Busy or not (SelectedDetail(LEntity, LGrid) or AIsNew) or (LEntity = '') then
    Exit;
  if LGrid = nil then
  begin
    // Yeni kontrat, listede seçili kontratın bilgileriyle dolu açılır.
    if AIsNew then
      LSavedID := TfrmContractEdit.Execute(FRecord, True, FChoices, nil, FCancellations, '')
    else
      LSavedID := TfrmContractEdit.Execute(FRecord, False, FChoices, FShares, FCancellations, mmoRemarks.Text);
  end
  else
    LSavedID := TfrmContractRow.Execute(RowSetup(AIsNew));
  if (LSavedID <> C_NO_ID) and (LGrid = nil) and AIsNew then
    FindContract(LSavedID)
  else if LSavedID <> C_NO_ID then
  begin
    FSelectGrid  := LGrid;
    FSelectRowID := LSavedID;
    btnRefreshClick(nil);
  end;
end;

procedure TfrmContracts.btnAddClick(Sender: TObject);
begin
  if pgcDetails.ActivePage = tabRooms then
    LoadRoomCards
  else if pgcDetails.ActivePage = tabActions then
    EditAction(True)
  else
    EditRow(True);
end;

procedure TfrmContracts.btnEditClick(Sender: TObject);
begin
  if pgcDetails.ActivePage = tabRooms then
    EditRoom
  else if pgcDetails.ActivePage = tabActions then
    EditAction(False)
  else
    EditRow(False);
end;

// Aksiyonun penceresi güncel kaydı kendisi okur; Special Offers formunda tür sorulmaz.
procedure TfrmContracts.EditAction(AIsNew: Boolean);
var
  LActionID: Integer;
  LCategoryID: Integer;
  LSavedID: Integer;
begin
  if Busy or (FRecord = nil) or (not AIsNew and (FActionGrid.CurrentID = C_NO_ID)) then
    Exit;
  LActionID   := C_NO_ID;
  LCategoryID := FActionCategoryID;
  if not AIsNew then
  begin
    LActionID   := FActionGrid.CurrentID;
    LCategoryID := FActionCategories[LActionID];
  end;
  LSavedID := TfrmContractAction.Execute(FRecord, FChoices, LActionID, LCategoryID, IsEntryOpen);
  if LSavedID <> C_NO_ID then
  begin
    FSelectActionID  := LSavedID;
    FLoadedActionsID := C_NO_ID;
    LoadActions;
  end;
end;

// Seçim listesi: oda kodu ve adı, numarası RoomID.
function TfrmContracts.RoomChoices(AItems: TContractItems; const ACodeField: string): TArray<TFieldChoice>;
var
  LItem: TJSONObject;
begin
  Result := nil;
  for LItem in AItems do
    Result := Result + [TFieldChoice.Create(TJsonHelper.Int(LItem, C_FIELD_ROOM_ID),
      TJsonHelper.Str(LItem, ACodeField) + ' | ' + TJsonHelper.Str(LItem, 'RoomName'))];
end;

// Yeni oda: önce otelin kontratta olmayan odaları okunur.
procedure TfrmContracts.LoadRoomCards;
var
  LClient: THVApiClient;
  LFilter: string;
  LSelf: TfrmContracts;
begin
  if Busy or (FRecord = nil) then
    Exit;
  LClient := TAppContext.Client;
  LFilter := Format('{"Language":"%s","ContractID":%d}', [TLocalizer.Language, FRecordID]);
  LSelf   := Self;
  ShowInfo(TLocalizer.Caption(C_CAP_LOADING, 'Loading...'));
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_ROOM_CARDS, LFilter);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.RoomCardsLoaded(AJson, AError);
    end);
end;

procedure TfrmContracts.RoomCardsLoaded(const AJson: string; const AError: string);
var
  LCards: TArray<TFieldChoice>;
  LItems: TContractItems;
  LRoot: TJSONValue;
  LSavedID: Integer;
  LSetup: TContractRowSetup;
begin
  ShowInfo(AError);
  if AError <> '' then
    Exit;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := ReadItems(LRoot, '');
    try
      LCards := RoomChoices(LItems, 'RoomCode');
    finally
      LItems.Free;
    end;
  finally
    LRoot.Free;
  end;
  if LCards = nil then
    ShowInfo(TLocalizer.Text('Contracts.NoRoomToAdd', 'All rooms of the hotel are in the contract.'))
  else
  begin
    LSetup           := TContractRows.Room(LCards);
    LSetup.ParentID  := FRecordID;
    LSetup.EntryOpen := IsEntryOpen;
    LSavedID         := TfrmContractRow.Execute(LSetup);
    if LSavedID <> C_NO_ID then
    begin
      FSelectGrid  := FRoomGrid;
      FSelectRowID := LSavedID;
      btnRefreshClick(nil);
    end;
  end;
end;

// Baz ve satış odası aynı revizyonun diğer odalarından seçilir.
procedure TfrmContracts.EditRoom;
var
  LChoices: TArray<TFieldChoice>;
  LItem: TJSONObject;
  LOthers: TContractItems;
  LRoom: TJSONObject;
begin
  LRoom := ItemOf(FRooms, C_FIELD_CONTRACT_ROOM, FRoomGrid.CurrentID);
  if Busy or (LRoom = nil) then
    Exit;
  LOthers := TContractItems.Create(False);
  try
    for LItem in FRooms do
    begin
      if (LItem <> LRoom) and (TJsonHelper.Int(LItem, C_FIELD_REVISION_ID) = FRevisionGrid.CurrentID) then
        LOthers.Add(LItem);
    end;
    LChoices := RoomChoices(LOthers, C_FIELD_CONTRACT_CODE);
  finally
    LOthers.Free;
  end;
  if TfrmContractRoom.Execute(LRoom, LChoices, IsEntryOpen) then
    btnRefreshClick(nil);
end;

// Seçili kombinasyonun satışı (Open / Close) ya da görünürlüğü (Show / Hide) tersine döner.
procedure TfrmContracts.btnPaxFlagClick(Sender: TObject);
var
  LClient: THVApiClient;
  LData: string;
  LField: string;
  LID: Integer;
  LItem: TJSONObject;
  LSelf: TfrmContracts;
begin
  LID   := FPaxGrid.CurrentID;
  LItem := ItemOf(FPaxes, C_FIELD_CONTRACT_PAX, LID);
  if Busy or (LItem = nil) or not IsEntryOpen then
    Exit;
  LField := 'IsVisible';
  if Sender = btnPaxOpen then
    LField := 'IsOpen';
  LData   := Format('{"%s":%d,"RowVersion":%s}', [LField, C_FLAG_ON - TJsonHelper.Int(LItem, LField),
    TJsonHelper.Str(LItem, 'RowVersion')]);
  LClient := TAppContext.Client;
  LSelf   := Self;
  ShowInfo(TLocalizer.Caption(C_CAP_LOADING, 'Loading...'));
  RunRequest(
    function: string
    begin
      LClient.EntitySave(C_ENTITY_ROOM_PAXES, LID, LData);
      Result := '';
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.ShowInfo(AError);
      if AError = '' then
      begin
        LSelf.FSelectPaxID := LID;
        LSelf.LoadRecord(LSelf.FRecordID);
      end;
    end);
end;

procedure TfrmContracts.btnRoomShareClick(Sender: TObject);
var
  LItem: TJSONObject;
  LRoom: TJSONObject;
  LSavedID: Integer;
  LSetup: TContractRowSetup;
begin
  LItem := ItemOf(FRoomShares, C_FIELD_ROOM_SHARE, FRoomShareGrid.CurrentID);
  LRoom := ItemOf(FRooms, C_FIELD_CONTRACT_ROOM, FRoomGrid.CurrentID);
  if Busy or (LItem = nil) or (LRoom = nil) then
    Exit;
  LSetup           := TContractRows.RoomShare(FChoices, LItem, TJsonHelper.Str(LRoom, C_FIELD_CONTRACT_CODE));
  LSetup.EntryOpen := IsEntryOpen;
  LSavedID         := TfrmContractRow.Execute(LSetup);
  if LSavedID <> C_NO_ID then
  begin
    FSelectRoomShareID := LSavedID;
    LoadRecord(FRecordID);
  end;
end;

procedure TfrmContracts.btnDeleteClick(Sender: TObject);
var
  LClient: THVApiClient;
  LEntity: string;
  LGrid: TRecordGrid;
  LID: Integer;
  LQuestion: string;
  LSelf: TfrmContracts;
begin
  LQuestion := TLocalizer.Message(C_MESSAGE_CONFIRM_DELETE, 'Delete this record?');
  // Oda yalnızca açık revizyondan değil, kontratın bütününden çıkar.
  if pgcDetails.ActivePage = tabRooms then
    LQuestion := TLocalizer.Text('Contracts.DeleteRoom',
      'The room is removed from all revisions of the contract. Delete it?');
  if Busy or not SelectedDetail(LEntity, LGrid) or not TfrmMessage.Confirm(C_MESSAGE_CONFIRM_DELETE,
    C_CONFIRM_FOCUS_NO, LQuestion) then
    Exit;
  LID := FRecordID;
  if LGrid <> nil then
    LID := LGrid.CurrentID;
  LClient := TAppContext.Client;
  LSelf   := Self;
  ShowInfo(TLocalizer.Caption(C_CAP_LOADING, 'Loading...'));
  RunRequest(
    function: string
    begin
      LClient.EntityDelete(LEntity, LID);
      Result := '';
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.DeleteFinished(AError);
    end);
end;

procedure TfrmContracts.DeleteFinished(const AError: string);
begin
  ShowInfo(AError);
  if AError = '' then
  begin
    // Silinen kontrat yeniden okunmaz.
    if pgcDetails.ActivePage = tabGeneral then
      ClearRecord;
    btnRefreshClick(nil);
  end;
end;

procedure TfrmContracts.btnDeletedClick(Sender: TObject);
var
  LContractID: Integer;
begin
  if Busy then
    Exit;
  LContractID := TfrmDeletedContracts.Execute(FChoices);
  if LContractID <> C_NO_ID then
    FindContract(LContractID);
end;

procedure TfrmContracts.btnReportsClick(Sender: TObject);
var
  LContractID: Integer;
begin
  if Busy then
    Exit;
  LContractID := TfrmContractReports.Execute(FChoices);
  if LContractID <> C_NO_ID then
    FindContract(LContractID);
end;

// Otelden gelen Excel dosyasının önizlemesi; sunucuya gitmez.
procedure TfrmContracts.btnContractFileClick(Sender: TObject);
begin
  TfrmContractFile.Execute;
end;

// Seçili kontratın oteli, operatörü ve fiyatının başladığı gün önerilir; geçmiş gün yerine bugün gelir.
procedure TfrmContracts.btnPriceQueryClick(Sender: TObject);
var
  LContractID: Integer;
  LItem: TJSONObject;
  LStart: TPriceQueryStart;
begin
  if Busy then
    Exit;
  LStart := Default(TPriceQueryStart);
  if FRecord <> nil then
  begin
    LStart.HotelID    := TJsonHelper.Int(FRecord, 'HotelID');
    LStart.OperatorID := TJsonHelper.Int(FRecord, 'OperatorID');
  end;
  for LItem in FRevisions do
  begin
    if TJsonHelper.Int(LItem, C_FIELD_REVISION_ID) = FRevisionGrid.CurrentID then
      LStart.ArrivalDate := TJsonHelper.Str(LItem, C_FIELD_DATE_FROM);
  end;
  LContractID := TfrmContractPriceQuery.Execute(FChoices, LStart);
  if LContractID <> C_NO_ID then
    FindContract(LContractID);
end;

// Seçili revizyonun dönem ve oda ortalamaları.
procedure TfrmContracts.btnAverageRatesClick(Sender: TObject);
begin
  if Busy or (FRecord = nil) or (FRevisionGrid.CurrentID = C_NO_ID) then
    Exit;
  TfrmContractAverageRates.Execute(FRecordID, FRevisionGrid.CurrentID, Format('%d | %s | %s | %s', [FRecordID,
    TJsonHelper.Str(FRecord, C_FIELD_HOTEL_NAME), TJsonHelper.Str(FRecord, C_FIELD_OPERATOR_NAME),
    cmbRateRevision.Text]));
end;

// Düğme, üstünde durduğu tablonun etkin hücresinin geçmişini açar.
procedure TfrmContracts.btnRateHistoryClick(Sender: TObject);
var
  LCell: TPriceCell;
begin
  if Busy then
    Exit;
  if FPrices.TryCell(Sender = btnPaxHistory, LCell) then
    TfrmContractRateHistory.Execute(LCell)
  else
    ShowInfo(TLocalizer.Text('Contracts.SelectPriceCell', 'Select a price in the table first.'));
end;

// Seçili kontratın belgesi: Revisions sekmesinde seçili revizyon yazdırılır (0 kontratın kendisidir).
procedure TfrmContracts.btnPrintClick(Sender: TObject);
var
  LClient: THVApiClient;
  LEffect: string;
  LFilter: string;
  LOptions: TContractPrintOptions;
  LSelf: TfrmContracts;
begin
  if Busy or (FRecord = nil) or not TfrmContractPrint.Execute(FPrintShares, LOptions) then
    Exit;
  LEffect := '';
  if not IsZero(FPrices.PriceEffect) then
    LEffect := ',"PriceEffect":' + FormatFloat(C_FORMAT_EFFECT, FPrices.PriceEffect, TFormatSettings.Invariant);
  LFilter := Format('{"Language":"%s","ContractID":%d,"RevisionID":%d,%s%s}', [TLocalizer.Language, FRecordID,
    FRevisionGrid.CurrentID, LOptions.FilterPairs, LEffect]);
  LClient := TAppContext.Client;
  LSelf   := Self;
  ShowInfo(TLocalizer.Caption(C_CAP_LOADING, 'Loading...'));
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_PRINTS, LFilter);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.ShowInfo(AError);
      if AError = '' then
        LSelf.PrintContract(AJson, LOptions.Target, LEffect <> '');
    end);
end;

// Belgeyi yazar ve bilgisayardaki programıyla açar. Yazıcıya giden belge geçici bir PDF'tir: açılan pencere
// ön izlemedir, yazıcı orada seçilir. Fiyat etkisiyle hazırlanan belge kontrat değildir: her sayfası damgalanır.
procedure TfrmContracts.PrintContract(const AJson: string; ATarget: TContractPrintTarget; AIsInvalid: Boolean);
var
  LFileName: string;
  LLines: TArray<TContractPrintLine>;
  LMark: string;
  LSelf: TfrmContracts;
begin
  LLines := TContractPrint.ReadLines(AJson);
  if ATarget = cptPrinter then
    LFileName := TContractPrint.TempFileName(LLines)
  else
    LFileName := TContractPrint.AskFileName(LLines, ATarget = cptExcel);
  if LFileName = '' then
    Exit;
  LMark := '';
  if AIsInvalid then
    LMark := TLocalizer.Text('Contracts.InvalidMark', 'INVALID');
  LSelf := Self;
  ShowInfo(TLocalizer.Caption(C_CAP_LOADING, 'Loading...'));
  RunRequest(
    function: string
    begin
      TContractPrint.SaveToFile(LLines, LFileName, LMark);
      Result := LFileName;
    end,
    procedure(APath: string; AError: string)
    begin
      LSelf.ShowInfo(AError);
      if AError = '' then
        ShellExecute(LSelf.Handle, 'open', PChar(APath), nil, nil, SW_SHOWNORMAL);
    end);
end;

// Kontratı süzgeçlere takılmadan gösterir: liste onun numarasıyla aranır, okununca seçilir (ListLoaded).
procedure TfrmContracts.FindContract(AID: Integer);
begin
  ShowInfo('');
  ClearRecord;
  cmbSeason.ItemIndex   := 0;
  cmbOperator.ItemIndex := 0;
  cmbUsage.ItemIndex    := 0;
  cmbStatus.ItemIndex   := 0;
  chkExported.Checked   := False;
  edtSearch.Text        := IntToStr(AID);
  tmrSearch.Enabled     := False;
  FPage     := C_FIRST_PAGE;
  FSelectID := AID;
  LoadList;
end;

procedure TfrmContracts.ListSelected(Sender: TObject);
begin
  ShowInfo('');
  ClearRecord;
  LoadRecord(FListGrid.CurrentID);
end;

{ Kontrat }

procedure TfrmContracts.ClearRecord;
begin
  FRecordID := C_NO_ID;
  FreeAndNil(FRecord);
  FRevisions.Clear;
  FPeriods.Clear;
  FRooms.Clear;
  FPaxes.Clear;
  FRoomShares.Clear;
  FShares.Clear;
  FCancellations.Clear;
  FSelectGrid        := nil;
  FLoadedRoomID      := C_NO_ID;
  FLoadedActionsID   := C_NO_ID;
  FLoadedActionID    := C_NO_ID;
  cmbPeriodRevision.Items.Clear;
  cmbRoomRevision.Items.Clear;
  cmbRateRevision.Items.Clear;
  lblContract.Caption  := TLocalizer.Text('Contracts.Select', 'Select a contract.');
  lblViewOnly.Visible  := False;
  pgcDetails.Visible   := False;
  mmoCountries.Text    := '';
  mmoRemarks.Text      := '';
  FGeneralGrid.SetRows(nil, C_NO_ID);
  FRevisionGrid.SetRows(nil, C_NO_ID);
  FPeriodGrid.SetRows(nil, C_NO_ID);
  FRoomGrid.SetRows(nil, C_NO_ID);
  FPaxGrid.SetRows(nil, C_NO_ID);
  FRoomShareGrid.SetRows(nil, C_NO_ID);
  if FPrices <> nil then
    FPrices.Clear;
  // Etki yalnızca bakılan kontrat içindir.
  edtPriceEffect.Text := '';
  FActionGrid.SetRows(nil, C_NO_ID);
  FActionRoomGrid.SetRows(nil, C_NO_ID);
  FActionOperatorGrid.SetRows(nil, C_NO_ID);
  FActionComboGrid.SetRows(nil, C_NO_ID);
  if FYield <> nil then
    FYield.Clear;
  FShareGrid.SetRows(nil, C_NO_ID);
  FCancellationGrid.SetRows(nil, C_NO_ID);
  UpdateButtons;
end;

procedure TfrmContracts.LoadRecord(AID: Integer);
var
  LChildFilter: string;
  LClient: THVApiClient;
  LLanguage: string;
  LSelf: TfrmContracts;
begin
  LLanguage    := TLocalizer.Language;
  LChildFilter := Format('{"Language":"%s","ContractID":%d}', [LLanguage, AID]);
  LClient      := TAppContext.Client;
  LSelf        := Self;
  if FRecordID = C_NO_ID then
    lblContract.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  RunRequest(
    function: string
    begin
      Result := '{"' + C_PART_RECORD + '":' + LClient.EntityItem(C_ENTITY_CONTRACTS, AID, LLanguage) +
        ',"' + C_PART_REVISIONS + '":' + LClient.EntityList(C_ENTITY_REVISIONS, LChildFilter) +
        ',"' + C_PART_SHARES + '":' + LClient.EntityList(C_ENTITY_SHARES, LChildFilter) +
        ',"' + C_PART_CANCELLATIONS + '":' + LClient.EntityList(C_ENTITY_CANCELLATIONS, LChildFilter) +
        ',"' + C_PART_PERIODS + '":' + LClient.EntityList(C_ENTITY_PERIODS, LChildFilter) +
        ',"' + C_PART_ROOMS + '":' + LClient.EntityList(C_ENTITY_ROOMS, LChildFilter) + '}';
    end,
    procedure(AJson: string; AError: string)
    begin
      if AError <> '' then
      begin
        LSelf.ClearRecord;
        LSelf.FListGrid.ClearSelection;
        LSelf.ShowInfo(AError);
      end
      else if LSelf.FListGrid.CurrentID = AID then
        // Yenilenen listede artık olmayan kaydın yanıtı gösterilmez.
        LSelf.ApplyRecord(AJson);
    end);
end;

procedure TfrmContracts.ApplyRecord(const AJson: string);
var
  LItem: TJSONValue;
  LPart: TJSONValue;
  LRoom: TJSONObject;
  LRoot: TJSONValue;
begin
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    LItem := nil;
    LPart := nil;
    if LRoot is TJSONObject then
      LPart := TJsonHelper.Find(TJSONObject(LRoot), C_PART_RECORD);
    if LPart is TJSONObject then
      LItem := TJsonHelper.Find(TJSONObject(LPart), C_FIELD_ITEM);
    if LItem is TJSONObject then
    begin
      ShowGeneral(TJSONObject(LItem));
      FreeAndNil(FPeriods);
      FPeriods := ReadItems(LRoot, C_PART_PERIODS);
      FreeAndNil(FRooms);
      FRooms := ReadItems(LRoot, C_PART_ROOMS);
      FLoadedRoomID      := C_NO_ID;
      FPrices.Invalidate;
      FLoadedActionsID   := C_NO_ID;
      // Yeni oda, hangi revizyon açıksa orada seçilir.
      LRoom := nil;
      if FSelectGrid = FRoomGrid then
        LRoom := ItemOf(FRooms, C_FIELD_CONTRACT_ROOM, FSelectRowID);
      if LRoom <> nil then
        FRoomID := TJsonHelper.Int(LRoom, C_FIELD_ROOM_ID);
      ShowRevisions(LRoot);
      ShowShares(LRoot);
      ShowCancellations(LRoot);
      LoadActions;
      FYield.SetContract(TJSONObject(LItem), FRevisions, FShares, FRooms, FChoices);
      FYield.Load(pgcDetails.ActivePage = tabYield);
      if FSelectGrid <> nil then
        FSelectGrid.SelectID(FSelectRowID);
      FSelectGrid := nil;
      pgcDetails.Visible := True;
      SizeGrids;
      UpdateButtons;
    end;
  finally
    LRoot.Free;
  end;
end;

procedure TfrmContracts.ShowGeneral(ARecord: TJSONObject);
var
  LBuying: string;
  LHotelSigner: string;
  LIndex: Integer;
  LLeft: TArray<TContractField>;
  LLeftField: TContractField;
  LRight: TArray<TContractField>;
  LRightField: TContractField;
  LRows: TArray<TRecordRow>;

  // Seçim listesinden adı gelen alan; eşleme "<Kind>ID" kolonuyladır.
  function Choice(ACaptionID: Integer; const ATitle: string; const AKind: string): TContractField;
  begin
    Result := TContractField.Create(TLocalizer.Caption(ACaptionID, ATitle),
      ChoiceName(AKind, TJsonHelper.Int(ARecord, AKind + 'ID')));
  end;

  function Field(ACaptionID: Integer; const ATitle: string; const AValue: string): TContractField;
  begin
    Result := TContractField.Create(TLocalizer.Caption(ACaptionID, ATitle), AValue);
  end;

  // İki sütunun kısa olanı boş alanla tamamlanır.
  function FieldAt(const AFields: TArray<TContractField>; AIndex: Integer): TContractField;
  begin
    if AIndex <= High(AFields) then
      Result := AFields[AIndex]
    else
      Result := TContractField.Create('', '');
  end;

begin
  FRecordID    := TJsonHelper.Int(ARecord, C_KEY_CONTRACT);
  FreeAndNil(FRecord);
  FRecord      := TJSONObject(ARecord.Clone);
  LBuying      := NumberText(ARecord, 'BuyingContractID');
  LHotelSigner := JoinText(TJsonHelper.Str(ARecord, 'HotelSignedBy'), ' / ',
    TJsonHelper.Str(ARecord, 'HotelSignedByEx'));
  lblContract.Caption := Format('%d | %s | %s', [FRecordID, TJsonHelper.Str(ARecord, C_FIELD_HOTEL_NAME),
    TJsonHelper.Str(ARecord, C_FIELD_OPERATOR_NAME)]);
  lblViewOnly.Visible := TJsonHelper.Int(ARecord, 'EntryOpen') <> C_FLAG_ON;

  LLeft := [
    Field(C_CAP_HOTEL, 'Hotel', TJsonHelper.Str(ARecord, C_FIELD_HOTEL_NAME)),
    Field(C_CAP_OPERATOR, 'Tour Operator', TJsonHelper.Str(ARecord, C_FIELD_OPERATOR_NAME)),
    Choice(C_CAP_COMPANY, 'Company', C_KIND_COMPANY),
    Choice(C_CAP_SEASON, 'Season', C_KIND_SEASON),
    Choice(C_CAP_BOARD, 'Board', C_KIND_BOARD),
    Choice(C_CAP_CURRENCY, 'Currency', C_KIND_CURRENCY),
    Choice(C_CAP_MARKET, 'Market', C_KIND_MARKET),
    Choice(C_CAP_USAGE, 'Usage', C_KIND_USAGE),
    Field(C_CAP_BUYING_CONTRACT, 'Buying Contract', LBuying),
    TContractField.Create(TLocalizer.Text('Contracts.SignedBy', 'Signed By'), TJsonHelper.Str(ARecord, 'SignedBy')),
    TContractField.Create(TLocalizer.Text('Contracts.HotelSignedBy', 'Signed for the Hotel By'), LHotelSigner),
    Field(C_CAP_EXPORTABLE, 'Exportable', FlagText(ARecord, 'IsExporting')),
    TContractField.Create(TLocalizer.Text('Contracts.Shareable', 'Shareable'), FlagText(ARecord, 'IsShareable')),
    TContractField.Create(TLocalizer.Text('Contracts.TypeFreeSale', 'Free Sale'), FlagText(ARecord, 'IsFreeSale'))];

  LRight := [
    Choice(C_CAP_PAYMENT, 'Payment', C_KIND_PAYMENT),
    Field(C_CAP_PAYMENT_DAY, 'Payment Day', JoinText(NumberText(ARecord, 'PaymentDay'), ' | ',
      ChoiceName(C_KIND_PAYMENT_DAY, TJsonHelper.Int(ARecord, 'PaymentDayID')))),
    Field(C_CAP_DIRECT_PAYMENT, 'Direct Payment', FlagText(ARecord, 'IsDirectPayment')),
    Choice(C_CAP_PRICING, 'Pricing', C_KIND_PRICING),
    Choice(C_CAP_APPLICATION, 'Application', C_KIND_APPLICATION),
    Choice(C_CAP_DURATION, 'Duration', C_KIND_DURATION),
    Choice(C_CAP_CHILDREN, 'Children', C_KIND_CHILDREN),
    Field(C_CAP_INFANT_AGE, 'Age of Infant', NumberText(ARecord, 'InfantAge')),
    Field(C_CAP_MIN_ROOMS, 'Min Rooms', NumberText(ARecord, 'MinRooms')),
    Field(C_CAP_MIN_STAY, 'Minimum Stay', NumberText(ARecord, 'MinStay'))];

  LRows := nil;
  for LIndex := 0 to Max(High(LLeft), High(LRight)) do
  begin
    LLeftField  := FieldAt(LLeft, LIndex);
    LRightField := FieldAt(LRight, LIndex);
    LRows := LRows + [TRecordRow.Create(LIndex + 1,
      [LLeftField.Title, LLeftField.Value, LRightField.Title, LRightField.Value])];
  end;
  FGeneralGrid.SetRows(LRows, C_NO_ID);
  // Ülke listesi uzun olabilir: tablo hücresi yerine satır kaydıran kutuda durur.
  mmoCountries.Text := TLocalizer.Caption(C_CAP_COUNTRIES, 'Countries') + ': ' +
    TJsonHelper.Str(ARecord, 'Countries');
end;

procedure TfrmContracts.ShowRevisions(ARoot: TJSONValue);
var
  LItem: TJSONObject;
  LRows: TArray<TRecordRow>;
  LSelectID: Integer;
begin
  LSelectID := FRevisionGrid.CurrentID;
  if FSelectRevisionID <> C_NO_ID then
    LSelectID := FSelectRevisionID;
  FSelectRevisionID := C_NO_ID;
  FreeAndNil(FRevisions);
  FRevisions := ReadItems(ARoot, C_PART_REVISIONS);
  LRows := nil;
  for LItem in FRevisions do
    LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, C_FIELD_REVISION_ID),
      [RevisionText(TJsonHelper.Int(LItem, C_FIELD_REVISION_NO)), TJsonHelper.Str(LItem, C_FIELD_DATE_FROM),
      TJsonHelper.Str(LItem, C_FIELD_DATE_TO), TJsonHelper.Str(LItem, C_FIELD_SALES_FROM),
      TJsonHelper.Str(LItem, C_FIELD_SALES_TO), TJsonHelper.Str(LItem, C_FIELD_SIGNED),
      ChoiceName(C_KIND_STATUS, TJsonHelper.Int(LItem, 'Status')),
      ChoiceName(C_KIND_HOTEL_STATUS, TJsonHelper.Int(LItem, 'HotelStatus')), TJsonHelper.Str(LItem, 'Notes')])];
  if (LSelectID = C_NO_ID) and (Length(LRows) > 0) then
    LSelectID := LRows[0].ID;
  FRevisionGrid.SetRows(LRows, LSelectID);
  cmbPeriodRevision.Items.BeginUpdate;
  try
    cmbPeriodRevision.Items.Clear;
    for LItem in FRevisions do
      cmbPeriodRevision.Items.Add(Format('%s | %s - %s', [RevisionText(TJsonHelper.Int(LItem, C_FIELD_REVISION_NO)),
        TJsonHelper.Str(LItem, C_FIELD_DATE_FROM), TJsonHelper.Str(LItem, C_FIELD_DATE_TO)]));
  finally
    cmbPeriodRevision.Items.EndUpdate;
  end;
  cmbRoomRevision.Items.Assign(cmbPeriodRevision.Items);
  cmbRateRevision.Items.Assign(cmbPeriodRevision.Items);
  ShowRevision;
end;

procedure TfrmContracts.RevisionSelected(Sender: TObject);
begin
  ShowRevision;
end;

// Kutuların satırları FRevisions ile aynı sıradadır. Revizyon seçimi dört sekmede ortaktır (FRevisionGrid.CurrentID).
procedure TfrmContracts.cmbRevisionChange(Sender: TObject);
var
  LIndex: Integer;
begin
  LIndex := TComboBox(Sender).ItemIndex;
  if (LIndex < 0) or (LIndex >= FRevisions.Count) then
    Exit;
  FRevisionGrid.SelectID(TJsonHelper.Int(FRevisions[LIndex], C_FIELD_REVISION_ID));
  ShowRevision;
end;

procedure TfrmContracts.ShowRevision;
var
  LIndex: Integer;
begin
  for LIndex := 0 to FRevisions.Count - 1 do
  begin
    if TJsonHelper.Int(FRevisions[LIndex], C_FIELD_REVISION_ID) = FRevisionGrid.CurrentID then
    begin
      cmbPeriodRevision.ItemIndex := LIndex;
      cmbRoomRevision.ItemIndex   := LIndex;
      cmbRateRevision.ItemIndex   := LIndex;
    end;
  end;
  ShowRemarks;
  ShowPeriods;
  ShowRooms;
  UpdateButtons;
end;

// Seçili revizyonun dönemleri. Aynı kodu taşıyan dönemlerin fiyatı ortaktır.
procedure TfrmContracts.ShowPeriods;
var
  LItem: TJSONObject;
  LRows: TArray<TRecordRow>;
begin
  LRows := nil;
  for LItem in FPeriods do
  begin
    if TJsonHelper.Int(LItem, C_FIELD_REVISION_ID) = FRevisionGrid.CurrentID then
      LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, 'PeriodID'),
        [TJsonHelper.Str(LItem, 'Code'), TJsonHelper.Str(LItem, C_FIELD_DATE_FROM),
        TJsonHelper.Str(LItem, C_FIELD_DATE_TO), TJsonHelper.Str(LItem, 'Days'), NumberText(LItem, 'MinStay'),
        NumberText(LItem, 'ReleaseDays'), ChoiceName(C_KIND_PERIOD_CHANGE, TJsonHelper.Int(LItem, 'ChangeID'))])];
  end;
  FPeriodGrid.SetRows(LRows, FPeriodGrid.CurrentID);
end;

// Seçili revizyonun odaları. Son seçilen oda bu revizyonda da varsa seçili kalır, yoksa ilk oda seçilir.
procedure TfrmContracts.ShowRooms;
var
  LID: Integer;
  LItem: TJSONObject;
  LRows: TArray<TRecordRow>;
  LSelectID: Integer;
begin
  LSelectID := C_NO_ID;
  LRows     := nil;
  for LItem in FRooms do
  begin
    if TJsonHelper.Int(LItem, C_FIELD_REVISION_ID) = FRevisionGrid.CurrentID then
    begin
      LID := TJsonHelper.Int(LItem, C_FIELD_CONTRACT_ROOM);
      if (LSelectID = C_NO_ID) or (TJsonHelper.Int(LItem, C_FIELD_ROOM_ID) = FRoomID) then
        LSelectID := LID;
      LRows := LRows + [TRecordRow.Create(LID, [TJsonHelper.Str(LItem, 'RoomName'),
        TJsonHelper.Str(LItem, 'ContractCode'), TJsonHelper.Str(LItem, 'BaseCode'),
        TJsonHelper.Str(LItem, 'BaseFormula'), TJsonHelper.Str(LItem, 'SellingCode'), LimitText(LItem, 'Adult'),
        LimitText(LItem, 'Child'), LimitText(LItem, 'Infant'), NumberText(LItem, 'MaxPax'),
        FlagText(LItem, 'ExtraInfant'), NumberText(LItem, 'PaxCount'), NumberText(LItem, C_FIELD_ALLOTMENT),
        NumberText(LItem, C_FIELD_GUARANTEED), NumberText(LItem, C_FIELD_SINGLE_USE)])];
    end;
  end;
  FRoomGrid.SetRows(LRows, LSelectID);
  LoadRoom;
  LoadRates;
end;

procedure TfrmContracts.RoomSelected(Sender: TObject);
begin
  SelectRoom(FRoomGrid.CurrentID);
end;

procedure TfrmContracts.RateSelected(Sender: TObject);
begin
  SelectRoom(FPrices.CurrentRoomID);
end;

// Oda seçimi Rooms ve Prices sekmelerinde ortaktır.
procedure TfrmContracts.SelectRoom(AContractRoomID: Integer);
var
  LItem: TJSONObject;
begin
  for LItem in FRooms do
  begin
    if TJsonHelper.Int(LItem, C_FIELD_CONTRACT_ROOM) = AContractRoomID then
      FRoomID := TJsonHelper.Int(LItem, C_FIELD_ROOM_ID);
  end;
  FRoomGrid.SelectID(AContractRoomID);
  FPrices.SelectRoom(AContractRoomID);
  LoadRoom;
  LoadRates;
end;

// Seçili odanın kombinasyonları ve operatör payları; yalnızca Rooms sekmesi açıkken okunur.
procedure TfrmContracts.LoadRoom;
var
  LClient: THVApiClient;
  LID: Integer;
  LItem: TJSONObject;
  LPaxFilter: string;
  LRoomID: Integer;
  LSelf: TfrmContracts;
  LShareFilter: string;
begin
  LID := FRoomGrid.CurrentID;
  if (pgcDetails.ActivePage <> tabRooms) or (LID = FLoadedRoomID) then
    Exit;
  FLoadedRoomID := LID;
  FPaxes.Clear;
  FRoomShares.Clear;
  FPaxGrid.SetRows(nil, C_NO_ID);
  FRoomShareGrid.SetRows(nil, C_NO_ID);
  if LID = C_NO_ID then
    Exit;
  LRoomID := C_NO_ID;
  for LItem in FRooms do
  begin
    if TJsonHelper.Int(LItem, C_FIELD_CONTRACT_ROOM) = LID then
      LRoomID := TJsonHelper.Int(LItem, C_FIELD_ROOM_ID);
  end;
  LPaxFilter   := Format('{"Language":"%s","ContractRoomID":%d}', [TLocalizer.Language, LID]);
  LShareFilter := Format('{"Language":"%s","ContractID":%d,"RoomID":%d}', [TLocalizer.Language, FRecordID, LRoomID]);
  LClient      := TAppContext.Client;
  LSelf        := Self;
  RunRequest(
    function: string
    begin
      Result := '{"' + C_PART_PAXES + '":' + LClient.EntityList(C_ENTITY_ROOM_PAXES, LPaxFilter) +
        ',"' + C_PART_SHARES + '":' + LClient.EntityList(C_ENTITY_ROOM_SHARES, LShareFilter) + '}';
    end,
    procedure(AJson: string; AError: string)
    begin
      // Beklerken başka odaya geçildiyse yanıt atılır.
      if LSelf.FLoadedRoomID = LID then
      begin
        if AError <> '' then
        begin
          LSelf.FLoadedRoomID := C_NO_ID;
          LSelf.ShowInfo(AError);
        end
        else
          LSelf.ApplyRoom(AJson);
      end;
    end);
end;

procedure TfrmContracts.ApplyRoom(const AJson: string);
var
  LItem: TJSONObject;
  LRoot: TJSONValue;
  LRows: TArray<TRecordRow>;
begin
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    FreeAndNil(FPaxes);
    FPaxes := ReadItems(LRoot, C_PART_PAXES);
    FreeAndNil(FRoomShares);
    FRoomShares := ReadItems(LRoot, C_PART_SHARES);
  finally
    LRoot.Free;
  end;
  LRows := nil;
  for LItem in FPaxes do
    LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, C_FIELD_CONTRACT_PAX),
      [TJsonHelper.Str(LItem, 'Adult'), NumberText(LItem, 'Child'), TJsonHelper.Str(LItem, 'ChildText'),
      TJsonHelper.Str(LItem, 'AdultMultiply'), TJsonHelper.Str(LItem, 'ChildMultiply'),
      FlagText(LItem, 'IsOpen'), FlagText(LItem, 'IsVisible')])];
  FPaxGrid.SetRows(LRows, FSelectPaxID);
  LRows := nil;
  for LItem in FRoomShares do
    LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, C_FIELD_ROOM_SHARE),
      [TJsonHelper.Str(LItem, C_FIELD_OPERATOR_NAME), TJsonHelper.Str(LItem, 'RoomCode'),
      FlagText(LItem, 'IsOpen'), FlagText(LItem, 'IsExporting'), NumberText(LItem, C_FIELD_ALLOTMENT),
      NumberText(LItem, C_FIELD_GUARANTEED), NumberText(LItem, C_FIELD_SINGLE_USE),
      TJsonHelper.Str(LItem, 'PoolCode')])];
  FRoomShareGrid.SetRows(LRows, FSelectRoomShareID);
  FSelectPaxID       := C_NO_ID;
  FSelectRoomShareID := C_NO_ID;
  UpdateButtons;
end;

// Seçili revizyonun ve odanın fiyatları; yalnızca Prices sekmesi açıkken okunur (uContractPrices).
procedure TfrmContracts.LoadRates;
begin
  FPrices.CanEdit := IsEntryOpen and TUserGrants.Can(C_FORM_CONTRACT_RATES, gaUpdate);
  if pgcDetails.ActivePage = tabRates then
    FPrices.Load(FRecordID, FRevisionGrid.CurrentID, FRoomGrid.CurrentID);
end;

{ Aksiyonlar }

procedure TfrmContracts.ActionSelected(Sender: TObject);
begin
  LoadAction;
  UpdateButtons;
end;

// Kontratın aksiyonları; yalnızca Actions sekmesi açıkken okunur. Aksiyon revizyona değil kontrata bağlıdır.
procedure TfrmContracts.LoadActions;
var
  LClient: THVApiClient;
  LFilterJson: string;
  LID: Integer;
  LSelectID: Integer;
  LSelf: TfrmContracts;
begin
  LID := FRecordID;
  if (pgcDetails.ActivePage <> tabActions) or (LID = FLoadedActionsID) then
    Exit;
  FLoadedActionsID := LID;
  // Önceki kontratın aksiyonları yeni kontratın altında görünmesin.
  LSelectID := FActionGrid.CurrentID;
  if FSelectActionID <> C_NO_ID then
    LSelectID := FSelectActionID;
  FSelectActionID := C_NO_ID;
  FActionGrid.SetRows(nil, C_NO_ID);
  LoadAction;
  if LID = C_NO_ID then
    Exit;
  LFilterJson := Format('{"Language":"%s","ContractID":%d,"CategoryID":%d}', [TLocalizer.Language, LID,
    FActionCategoryID]);
  LClient     := TAppContext.Client;
  LSelf       := Self;
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_ACTIONS, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      // Beklerken başka kontrata geçildiyse yanıt atılır.
      if LSelf.FLoadedActionsID = LID then
      begin
        if AError <> '' then
        begin
          LSelf.FLoadedActionsID := C_NO_ID;
          LSelf.ShowInfo(AError);
        end
        else
          LSelf.ApplyActions(AJson, LSelectID);
      end;
    end);
end;

// Aksiyonun koşulu: kuralı, pansiyonu, seçeneği, gece (Senior'da yaş) sınırı ve "7/6" satırları.
procedure TfrmContracts.ApplyActions(const AJson: string; ASelectID: Integer);
var
  LItem: TJSONObject;
  LItems: TContractItems;
  LRoot: TJSONValue;
  LRows: TArray<TRecordRow>;
  LSelectID: Integer;
begin
  LSelectID := C_NO_ID;
  LRows     := nil;
  FActionCategories.Clear;
  LRoot     := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := ReadItems(LRoot, '');
    try
      for LItem in LItems do
      begin
        // Yenilemede aynı aksiyon seçili kalır; kontratta yoksa ilk aksiyon seçilir.
        if (LSelectID = C_NO_ID) or (TJsonHelper.Int(LItem, 'ActionID') = ASelectID) then
          LSelectID := TJsonHelper.Int(LItem, 'ActionID');
        FActionCategories.AddOrSetValue(TJsonHelper.Int(LItem, 'ActionID'), TJsonHelper.Int(LItem, 'CategoryID'));
        LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, 'ActionID'),
          [ChoiceName(C_KIND_ACTION_CATEGORY, TJsonHelper.Int(LItem, 'CategoryID')),
          ChoiceName(C_KIND_ACTION_STATUS, TJsonHelper.Int(LItem, 'Status')), TJsonHelper.Str(LItem, C_FIELD_DATE_FROM),
          TJsonHelper.Str(LItem, C_FIELD_DATE_TO), TJsonHelper.Str(LItem, C_FIELD_SALES_FROM),
          TJsonHelper.Str(LItem, C_FIELD_SALES_TO),
          ChoiceName(C_KIND_ACTION_APPLICATION, TJsonHelper.Int(LItem, 'ApplicationID')),
          ChoiceName(C_KIND_ACTION_AFFECTING, TJsonHelper.Int(LItem, 'AffectingID')), ActionAmountText(LItem),
          ActionRuleText(LItem, FChoices), TJsonHelper.Str(LItem, 'Calculation'), TJsonHelper.Str(LItem, 'RoomCount'),
          TJsonHelper.Str(LItem, 'OperatorCount'), NumberText(LItem, 'ConflictCount'),
          TJsonHelper.Str(LItem, 'Notes')])];
      end;
    finally
      LItems.Free;
    end;
  finally
    LRoot.Free;
  end;
  FActionGrid.SetRows(LRows, LSelectID);
  LoadAction;
  UpdateButtons;
end;

// Seçili aksiyonun odaları, operatörleri, EB ödemeleri ve birleşemediği ya da çakıştığı aksiyonlar.
procedure TfrmContracts.LoadAction;
var
  LClient: THVApiClient;
  LFilterJson: string;
  LID: Integer;
  LSelf: TfrmContracts;
begin
  LID := FActionGrid.CurrentID;
  if (LID <> C_NO_ID) and (LID = FLoadedActionID) then
    Exit;
  FLoadedActionID := LID;
  FActionRoomGrid.SetRows(nil, C_NO_ID);
  FActionOperatorGrid.SetRows(nil, C_NO_ID);
  FActionComboGrid.SetRows(nil, C_NO_ID);
  if LID = C_NO_ID then
    Exit;
  LFilterJson := Format('{"Language":"%s","ActionID":%d}', [TLocalizer.Language, LID]);
  LClient     := TAppContext.Client;
  LSelf       := Self;
  RunRequest(
    function: string
    begin
      Result := '{"' + C_PART_ROOMS + '":' + LClient.EntityList(C_ENTITY_ACTION_ROOMS, LFilterJson) +
        ',"' + C_PART_OPERATORS + '":' + LClient.EntityList(C_ENTITY_ACTION_OPERATORS, LFilterJson) +
        ',"' + C_PART_PAYMENTS + '":' + LClient.EntityList(C_ENTITY_ACTION_PAYMENTS, LFilterJson) +
        ',"' + C_PART_COMBOS + '":' + LClient.EntityList(C_ENTITY_ACTION_COMBOS, LFilterJson) + '}';
    end,
    procedure(AJson: string; AError: string)
    begin
      // Beklerken başka aksiyona geçildiyse yanıt atılır.
      if LSelf.FLoadedActionID = LID then
      begin
        if AError <> '' then
        begin
          LSelf.FLoadedActionID := C_NO_ID;
          LSelf.ShowInfo(AError);
        end
        else
          LSelf.ApplyAction(AJson);
      end;
    end);
end;

procedure TfrmContracts.ApplyAction(const AJson: string);
var
  LItem: TJSONObject;
  LItems: TContractItems;
  LRoot: TJSONValue;
  LRows: TArray<TRecordRow>;
begin
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    // Sunucu kontratın bütün odalarını verir; aksiyona dahil olmayanlar listelenmez.
    LRows  := nil;
    LItems := ReadItems(LRoot, C_PART_ROOMS);
    try
      for LItem in LItems do
      begin
        if TJsonHelper.Int(LItem, 'IsApplied') = C_FLAG_ON then
          LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, C_FIELD_ROOM_ID),
            [TJsonHelper.Str(LItem, 'RoomName'), TJsonHelper.Str(LItem, 'ContractCode')])];
      end;
    finally
      LItems.Free;
    end;
    FActionRoomGrid.SetRows(LRows, C_NO_ID);
    ShowActionOperators(LRoot);
    LRows  := nil;
    LItems := ReadItems(LRoot, C_PART_COMBOS);
    try
      for LItem in LItems do
        LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, 'OtherActionID'),
          [ChoiceName(C_KIND_ACTION_CATEGORY, TJsonHelper.Int(LItem, 'CategoryID')), ActionAmountText(LItem),
          TJsonHelper.Str(LItem, C_FIELD_DATE_FROM), TJsonHelper.Str(LItem, C_FIELD_DATE_TO),
          YesNo(TJsonHelper.Int(LItem, 'ActionComboID') <> C_NO_ID), FlagText(LItem, 'IsConflict')])];
    finally
      LItems.Free;
    end;
    FActionComboGrid.SetRows(LRows, C_NO_ID);
  finally
    LRoot.Free;
  end;
end;

// Aksiyona dahil olan operatörler; tutar ve tarihler operatör için geçerli olanlardır.
procedure TfrmContracts.ShowActionOperators(ARoot: TJSONValue);
var
  LItem: TJSONObject;
  LItems: TContractItems;
  LOperatorID: Integer;
  LPayments: TContractItems;
  LRows: TArray<TRecordRow>;
begin
  LRows  := nil;
  LItems := ReadItems(ARoot, C_PART_OPERATORS);
  try
    LPayments := ReadItems(ARoot, C_PART_PAYMENTS);
    try
      for LItem in LItems do
      begin
        LOperatorID := TJsonHelper.Int(LItem, 'OperatorID');
        if TJsonHelper.Int(LItem, 'ActionOperatorID') <> C_NO_ID then
          LRows := LRows + [TRecordRow.Create(LOperatorID, [TJsonHelper.Str(LItem, C_FIELD_OPERATOR_NAME),
            FlagText(LItem, C_FIELD_IS_BUYING), FlagText(LItem, 'IsSelling'), PriceText(LItem, C_FIELD_AMOUNT),
            TJsonHelper.Str(LItem, C_FIELD_DATE_FROM), TJsonHelper.Str(LItem, C_FIELD_DATE_TO),
            TJsonHelper.Str(LItem, C_FIELD_SALES_FROM), TJsonHelper.Str(LItem, C_FIELD_SALES_TO),
            PaymentText(LPayments, LOperatorID, 1), PaymentText(LPayments, LOperatorID, 0)])];
      end;
    finally
      LPayments.Free;
    end;
  finally
    LItems.Free;
  end;
  FActionOperatorGrid.SetRows(LRows, C_NO_ID);
end;

// Seçili revizyonun açıklaması (en çok 3.200 karakter) tablonun altında durur.
procedure TfrmContracts.ShowRemarks;
var
  LItem: TJSONObject;
  LText: string;
begin
  LText := '';
  for LItem in FRevisions do
  begin
    if (FRevisionGrid.CurrentID <> C_NO_ID) and
      (TJsonHelper.Int(LItem, C_FIELD_REVISION_ID) = FRevisionGrid.CurrentID) then
      LText := TJsonHelper.Str(LItem, C_FIELD_REMARKS);
  end;
  mmoRemarks.Text := AdjustLineBreaks(LText);
end;

procedure TfrmContracts.ShowShares(ARoot: TJSONValue);
var
  LItem: TJSONObject;
  LRow: TRecordRow;
  LRows: TArray<TRecordRow>;
begin
  LRows        := nil;
  FPrintShares := nil;
  FreeAndNil(FShares);
  FShares      := ReadItems(ARoot, C_PART_SHARES);
  for LItem in FShares do
  begin
    LRow  := TRecordRow.Create(TJsonHelper.Int(LItem, 'ShareID'),
      [TJsonHelper.Str(LItem, C_FIELD_OPERATOR_NAME),
      ChoiceName(C_KIND_SHARING, TJsonHelper.Int(LItem, 'SharingID')), FlagText(LItem, 'IsExporting'),
      TJsonHelper.Str(LItem, C_FIELD_DATE_FROM), TJsonHelper.Str(LItem, C_FIELD_DATE_TO),
      TJsonHelper.Str(LItem, C_FIELD_SALES_FROM), TJsonHelper.Str(LItem, C_FIELD_SALES_TO),
      TJsonHelper.Str(LItem, C_FIELD_REMARKS)]);
    LRows := LRows + [LRow];
    FPrintShares := FPrintShares + [TRecordRow.Create(TJsonHelper.Int(LItem, 'OperatorID'), LRow.Cells)];
  end;
  FShareGrid.SetRows(LRows, FShareGrid.CurrentID);
end;

procedure TfrmContracts.ShowCancellations(ARoot: TJSONValue);
var
  LItem: TJSONObject;
  LRows: TArray<TRecordRow>;
begin
  LRows := nil;
  FreeAndNil(FCancellations);
  FCancellations := ReadItems(ARoot, C_PART_CANCELLATIONS);
  for LItem in FCancellations do
    LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, 'CancellationID'),
      [TJsonHelper.Str(LItem, 'LineNo'), TJsonHelper.Str(LItem, 'DaysBefore'), TJsonHelper.Str(LItem, 'Nights')])];
  FCancellationGrid.SetRows(LRows, FCancellationGrid.CurrentID);
end;

end.
