unit fHotelFactsheets;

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
  Vcl.CheckLst,
  Vcl.Grids,
  uFieldPanel,
  uRecordGrid,
  uStatePanel,
  uUserGrants,
  uViewState;

type
  /// Sunucunun verdiği seçim listesi satırı (Sql\091 GetHotelFactsheetsList @View 1).
  TFactsheetChoice = record
    Kind: string;
    ID: Integer;
    Name: string;
    /// Olanağın varsayılan bölümü (1..7).
    Section: Integer;
    /// Sezonun dönemi (yyyy-mm-dd).
    DateFrom: string;
    DateTo: string;
  end;

  TFactsheetItems = TObjectList<TJSONObject>;

  /// Otel FactSheet'leri (form 10190; Sql\091). Solda factsheet listesi (arama, durum süzgeci); sağda seçilenin
  /// başlığı (otel, sezon, geçerlilik dönemi, konsept, belgedeki oda sayısı) ve üç sekme: Features (bölümlere
  /// ayrılmış olanaklar), Rooms (belgedeki odalar ve otelin odalarıyla eşleşmesi), Documents (PDF'ler). Her kayıt
  /// kendi Save düğmesiyle hemen yazılır. Documents sekmesindeki PDF yapay zekâya okutulabilir (Sql\092): çıkan
  /// satırlar Suggestions sekmesinde gösterilir, yalnızca seçilenler factsheet'e eklenir. Yalnızca taslak değişir;
  /// onaylanan factsheet önce taslağa alınır. Aynı otelin onaylı iki factsheet'inin dönemi çakışamaz (sunucu 409).
  /// Otel kartına hiçbir şey yazılmaz.
  /// Web karşılığı: HVWeb\src\screens\hotels. Tag = FormID.
  TfrmHotelFactsheets = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    btnRefresh: TButton;
    pnlLeft: TPanel;
    pnlFilter: TPanel;
    edtSearch: TEdit;
    btnNew: TButton;
    cmbStatus: TComboBox;
    lblCount: TLabel;
    grdList: TDrawGrid;
    splMain: TSplitter;
    pnlRight: TPanel;
    pnlActions: TPanel;
    lblStatus: TLabel;
    btnDelete: TButton;
    btnArchive: TButton;
    btnDraft: TButton;
    btnApprove: TButton;
    btnSave: TButton;
    pnlHotel: TPanel;
    lblHotel: TLabel;
    edtHotel: TEdit;
    btnHotel: TButton;
    lblCardRooms: TLabel;
    pgcDetails: TPageControl;
    tabItems: TTabSheet;
    grdItems: TDrawGrid;
    pnlItemButtons: TPanel;
    btnItemNew: TButton;
    btnItemSave: TButton;
    btnItemDelete: TButton;
    tabRooms: TTabSheet;
    grdRooms: TDrawGrid;
    pnlMatch: TPanel;
    lblMatch: TLabel;
    clbRooms: TCheckListBox;
    pnlRoomButtons: TPanel;
    btnRoomNew: TButton;
    btnRoomSave: TButton;
    btnRoomDelete: TButton;
    tabFiles: TTabSheet;
    grdFiles: TDrawGrid;
    pnlFiles: TPanel;
    lblLanguage: TLabel;
    cmbLanguage: TComboBox;
    btnUpload: TButton;
    btnOpen: TButton;
    btnFileSave: TButton;
    btnUnlink: TButton;
    cmbAvailable: TComboBox;
    btnLink: TButton;
    btnExtract: TButton;
    tabProposal: TTabSheet;
    pnlProposal: TPanel;
    lblProposal: TLabel;
    pnlSeason: TPanel;
    lblSeason: TLabel;
    clbProposal: TCheckListBox;
    mmoProposal: TMemo;
    pnlProposalButtons: TPanel;
    btnProposalAdd: TButton;
    btnProposalAll: TButton;
    btnProposalNone: TButton;
    btnProposalDiscard: TButton;
    tmrSearch: TTimer;
    tmrProposal: TTimer;
    procedure btnApproveClick(Sender: TObject);
    procedure btnArchiveClick(Sender: TObject);
    procedure btnDeleteClick(Sender: TObject);
    procedure btnDraftClick(Sender: TObject);
    procedure btnExtractClick(Sender: TObject);
    procedure btnFileSaveClick(Sender: TObject);
    procedure btnHotelClick(Sender: TObject);
    procedure btnItemDeleteClick(Sender: TObject);
    procedure btnItemNewClick(Sender: TObject);
    procedure btnItemSaveClick(Sender: TObject);
    procedure btnLinkClick(Sender: TObject);
    procedure btnNewClick(Sender: TObject);
    procedure btnOpenClick(Sender: TObject);
    procedure btnProposalAddClick(Sender: TObject);
    procedure btnProposalAllClick(Sender: TObject);
    procedure btnProposalDiscardClick(Sender: TObject);
    procedure btnProposalNoneClick(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnRoomDeleteClick(Sender: TObject);
    procedure btnRoomNewClick(Sender: TObject);
    procedure btnRoomSaveClick(Sender: TObject);
    procedure btnSaveClick(Sender: TObject);
    procedure btnUnlinkClick(Sender: TObject);
    procedure btnUploadClick(Sender: TObject);
    procedure clbProposalClick(Sender: TObject);
    procedure clbProposalClickCheck(Sender: TObject);
    procedure clbRoomsClickCheck(Sender: TObject);
    procedure cmbAvailableChange(Sender: TObject);
    procedure cmbStatusChange(Sender: TObject);
    procedure edtSearchChange(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure pgcDetailsChange(Sender: TObject);
    procedure splMainMoved(Sender: TObject);
    procedure tmrProposalTimer(Sender: TObject);
    procedure tmrSearchTimer(Sender: TObject);
  strict private
    /// Sunucudan yanıtı beklenen istek sayısı.
    FPending: Integer;
    /// Son hatalı isteğin durum paneli karşılığı.
    FErrorState: TViewState;
    FChoices: TArray<TFactsheetChoice>;
    /// Açık factsheet (yeni kayıtta 0 ve FNew True).
    FRecordID: Integer;
    FNew: Boolean;
    FHotelID: Integer;
    FStatus: Integer;
    FCardRooms: Integer;
    FRowVersion: Int64;
    FListTotal: Integer;
    FItems: TFactsheetItems;
    FRooms: TFactsheetItems;
    FFiles: TFactsheetItems;
    FHotelRoomIDs: TArray<Integer>;
    FAvailableIDs: TArray<Integer>;
    /// Factsheet'in son okuması (yoksa 0) ve bekleyen önerinin satırları.
    FProposalID: Integer;
    FProposalStatus: Integer;
    FProposalVersion: Int64;
    FProposalRows: TFactsheetItems;
    /// clbProposal satırlarının FProposalRows sırası; bölüm başlığında -1.
    FProposalIndexes: TArray<Integer>;
    /// Durum yoklaması sürüyor (Busy sayılmaz: kullanıcı bu sırada giriş yapabilir).
    FPolling: Boolean;
    FHeaderPanel: TFieldPanel;
    FItemPanel: TFieldPanel;
    FRoomPanel: TFieldPanel;
    FListGrid: TRecordGrid;
    FItemGrid: TRecordGrid;
    FRoomGrid: TRecordGrid;
    FFileGrid: TRecordGrid;
    FListState: TStatePanel;
    procedure ApplyRecord(const AJson: string);
    procedure ApplySeason;
    procedure BuildGrids;
    procedure BuildPanels;
    function CanChange(AAction: TGrantAction): Boolean;
    function CheckedProposals: string;
    function CheckedRooms: string;
    procedure CheckProposals(AChecked: Boolean);
    procedure ChildSaved(const AEntity: string; ASelectID: Integer);
    function ChoicesOf(const AKind: string; AEmpty: Boolean): TArray<TFieldChoice>;
    procedure ChoicesLoaded(const AJson: string; const AError: string);
    procedure ClearDirty;
    procedure ClearProposals;
    procedure ClearRecord;
    function ConfirmDelete: Boolean;
    procedure DeleteChild(const AEntity: string; AID: Integer);
    function FeatureChoices(ASection: Integer): TArray<TFieldChoice>;
    procedure FieldChanged(Sender: TObject);
    procedure FileSelected(Sender: TObject);
    procedure FillFiles(ASelectID: Integer);
    procedure FillItems(ASelectID: Integer);
    procedure FillProposals;
    procedure FillRooms(ASelectID: Integer);
    function HasChanges: Boolean;
    function IsDraft: Boolean;
    function IsPdfSelected: Boolean;
    function ItemLeave: Boolean;
    procedure ItemSelected(Sender: TObject);
    procedure ListLoaded(const AJson: string; const AError: string);
    procedure ListSelected(Sender: TObject);
    procedure LoadChoices;
    procedure LoadList;
    procedure LoadRecord(AID: Integer);
    function ReadItems(ARoot: TJSONValue; const AName: string): TFactsheetItems;
    procedure RetryList(Sender: TObject);
    function RoomLeave: Boolean;
    procedure RoomSelected(Sender: TObject);
    function RowOf(AItems: TFactsheetItems; const AKeyField: string; AID: Integer): TJSONObject;
    /// AQuiet: arka plandaki yoklama; düğmeler ve alanlar kapanmaz.
    procedure RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>; AQuiet: Boolean = False);
    procedure SaveChild(const AEntity: string; const AKeyField: string; ARow: TJSONObject; ABody: TJSONObject);
    procedure SaveHeader;
    procedure SaveStatus(AStatus: Integer);
    procedure SetPending(ADelta: Integer);
    procedure Setup(AFormID: Integer; const ATitle: string);
    procedure ShowInfo(const AText: string);
    procedure ShowItem;
    procedure ShowProposals(ARoot: TJSONValue);
    procedure ShowRecord(ARoot: TJSONValue; ARecord: TJSONObject);
    procedure ShowRoom;
    procedure SizeGrids;
    procedure UpdateButtons;
  strict private
    // Açık formlar: arka plandaki isteğin sonucu, form bu arada serbest kaldıysa uygulanmaz.
    class var FLive: TList<TfrmHotelFactsheets>;
    class constructor CreateLive;
    class destructor DestroyLive;
    class function IsLive(AForm: TfrmHotelFactsheets): Boolean; static;
  public
    /// Sayfa bu ekranda açılıyor mu: hotelfactsheets tablosunun sayfası (10190).
    class function Supports(const AEntity: string): Boolean; static;
    /// Ekranı AParent içine gömülü açar. Dönen formun sahibi AParent'tır; çağıran, Busy True iken formu serbest
    /// bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; AFormID: Integer;
      const ATitle: string): TfrmHotelFactsheets; static;
    procedure AfterConstruction; override;
    destructor Destroy; override;
    /// Sunucudan yanıt bekleniyor.
    function Busy: Boolean;
    /// Ekrandan ya da açık factsheet'ten ayrılmadan önce: değişiklik varsa sorar. False ise ayrılınmaz.
    function ConfirmLeave: Boolean;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows,
  Winapi.ShellAPI,
  System.Math,
  System.StrUtils,
  System.IOUtils,
  System.Threading,
  Vcl.Dialogs,
  uApiClient,
  uAppContext,
  uAppTheme,
  uDateText,
  uDesignTokens,
  uEntityLookups,
  uJsonHelper,
  uLocalizer,
  uNavPane,
  uShortcuts,
  fEntityPicker,
  fMessage;

const
  C_ENTITY_FACTSHEETS = 'hotelfactsheets';
  C_ENTITY_ITEMS      = 'hotelfactsheetitems';
  C_ENTITY_ROOMS      = 'hotelfactsheetrooms';
  C_ENTITY_FILES      = 'hotelfactsheetfiles';
  C_ENTITY_PROPOSALS  = 'hotelfactsheetproposals';
  C_ENTITY_PROP_ROWS  = 'hotelfactsheetproposalrows';
  C_ENTITY_HOTELS     = 'hotels';
  C_KEY_FACTSHEET     = 'FactsheetID';
  C_KEY_ITEM          = 'FactsheetItemID';
  C_KEY_ROOM          = 'FactsheetRoomID';
  C_KEY_FILE          = 'FactsheetFileID';
  C_KEY_PROPOSAL      = 'ProposalID';
  C_VIEW_DATA         = 0;
  C_VIEW_CHOICES      = 1;
  C_STATUS_DRAFT      = 1;
  C_STATUS_APPROVED   = 2;
  C_STATUS_ARCHIVED   = 3;
  // Öneri durumları (Sql\092); 4 eklendi ve 5 vazgeçildi ekranda gösterilmez.
  C_PROPOSAL_NONE     = 0;
  C_PROPOSAL_READING  = 1;
  C_PROPOSAL_READY    = 2;
  C_PROPOSAL_FAILED   = 3;
  C_FIRST_SECTION     = 1;
  C_LAST_SECTION      = 7;
  C_LAST_FEE          = 3;
  C_LAST_RESERVATION  = 2;
  C_NO_ID             = 0;
  C_PAGE_SIZE         = 100;
  C_DATE_LENGTH       = 10;     // yyyy-mm-dd
  C_MAX_BYTES         = 30 * 1024 * 1024;   // 30 MB (sunucu da denetler)
  C_MAX_NAME          = 80;                 // [HotelFiles].[FilePath] varchar(80)
  C_KB                = 1024;
  C_TEMP_FOLDER       = 'HappyVerse';
  C_FILE_DETAIL       = 'FactSheet';
  C_LANGUAGES: array[0..7] of string = ('', 'TR', 'EN', 'DE', 'RU', 'FR', 'NL', 'PL');
  C_KIND_SEASON       = 'Season';
  C_KIND_BOARD        = 'Board';
  C_KIND_VIEW         = 'View';
  C_KIND_FEATURE      = 'Feature';
  C_FIELD_ITEMS       = 'items';
  C_FIELD_ITEM        = 'item';
  C_FIELD_ROW_VERSION = 'RowVersion';
  C_FIELD_STATUS      = 'Status';
  C_FIELD_HOTEL       = 'HotelID';
  C_FIELD_SEASON      = 'SeasonID';
  C_FIELD_DATE_FROM   = 'DateFrom';
  C_FIELD_DATE_TO     = 'DateTo';
  C_FIELD_SECTION     = 'Section';
  C_FIELD_FEATURE     = 'FeatureID';
  C_FIELD_ITEM_NAME   = 'ItemName';
  C_FIELD_ROOM_NAME   = 'RoomName';
  C_FIELD_ROOM_IDS    = 'RoomIDs';
  C_FIELD_ROOM_ID     = 'RoomID';
  C_FIELD_FILE_ID     = 'FileID';
  C_FIELD_FILE_PATH   = 'FilePath';
  C_FIELD_FILE_SIZE   = 'FileSize';
  C_FIELD_LANG_CODE   = 'LanguageCode';
  // Kayıt tek istekte okunur; yanıtlar bu adlarla birleştirilir (LoadRecord).
  C_PART_RECORD       = 'record';
  C_PART_ITEMS        = 'features';
  C_PART_ROOMS        = 'rooms';
  C_PART_HOTEL_ROOMS  = 'hotelRooms';
  C_PART_FILES        = 'files';
  C_PART_AVAILABLE    = 'available';
  C_PART_PROPOSALS    = 'proposals';
  C_PART_PROP_ROWS    = 'proposalRows';
  C_PROP_HEADER       = 'Header';
  C_PROP_ROOM         = 'Room';
  C_PROP_TOTAL_ROOMS  = 'TotalRooms';
  C_PROP_PERIOD       = 'Period';
  C_PDF_EXT           = '.pdf';
  C_LIST_MARGIN       = 40;     // onay kutusu ve kenar boşluğu

  C_CAP_ALL           = 10155;   // All (Hepsi)
  C_CAP_DRAFT         = 21933;   // Draft (Taslak)
  C_CAP_APPROVED      = 17900;   // Approved (Onaylı)
  C_CAP_ARCHIVED      = 16664;   // Archived (Arşivlendi)
  C_CAP_GENERAL       = 10038;   // General (Genel)
  C_CAP_ROOM_FEATURES = 13330;   // Room Features (Oda Özellikleri)
  C_CAP_FOOD          = 14915;   // Food and Beverage (Yiyecek ve İçecek)
  C_CAP_CHILDREN      = 13313;   // Children (Çocuk)
  C_CAP_ACTIVITIES    = 13550;   // Activities (Aktiviteler)
  C_CAP_NOT_SPECIFIED = 13092;   // Not Specified (Belirtilmedi)
  C_CAP_FREE          = 12726;   // Free (Ücretsiz)
  C_CAP_HOTEL         = 10740;   // Hotel (Otel)
  C_CAP_SEASON        = 11934;   // Season (Sezon)
  C_CAP_STATUS        = 10306;   // Status (Durum)
  C_CAP_BOARD         = 10672;   // Board (Pansiyon Tipi)
  C_CAP_DATE_FROM     = 10747;   // Date From (Başlama Tarihi)
  C_CAP_DATE_TO       = 10748;   // Date To (Bitiş Tarihi)
  C_CAP_NOTES         = 10243;   // Notes (Notlar)
  C_CAP_SECTION       = 10626;   // Section (Bölüm)
  C_CAP_QUANTITY      = 11959;   // Quantity (Sayı)
  C_CAP_RESERVATION   = 10129;   // Reservation (Rezervasyon)
  C_CAP_CAPACITY      = 11297;   // Capacity (Kapasite)
  C_CAP_AGE_FROM      = 23139;   // Age From (Yaşından)
  C_CAP_AGE_TO        = 23140;   // Age To (Yaşına Kadar)
  C_CAP_PAGE          = 23734;   // Page (Sayfa)
  C_CAP_ORDER         = 12239;   // Order (Sıra)
  C_CAP_DETAILS       = 19258;   // Details (Detaylar)
  C_CAP_ROOM_NAME     = 11202;   // Room Name (Oda Adı)
  C_CAP_ROOM_COUNT    = 11348;   // Room Count (Oda Sayısı)
  C_CAP_ROOM_VIEW     = 11951;   // Room View (Oda Manzara)
  C_CAP_NAME          = 10587;   // Name (Ad)
  C_CAP_LANGUAGE      = 10671;   // Language (Dil)
  C_CAP_SIZE          = 11296;   // Size (Boyut)
  C_CAP_DATE          = 10741;   // Date (Tarih)
  C_CAP_LOADING       = 23713;   // Loading... (035)
  C_CAP_SAVED         = 23727;   // Saved. (064)
  C_CAP_ROOMS         = 19238;   // Rooms (Odalar)
  C_CAP_CURRENT_VALUE = 12458;   // Current Value (Güncel Değer)
  C_MESSAGE_CONFIRM_DELETE = 20882;   // silme onayı (fBaseEdit ile aynı)
  C_NO_MESSAGE        = 0;
  C_CONFIRM_FOCUS_NO  = 2;

function StatusText(AStatus: Integer): string;
begin
  case AStatus of
    C_STATUS_DRAFT:    Result := TLocalizer.Caption(C_CAP_DRAFT, 'Draft');
    C_STATUS_APPROVED: Result := TLocalizer.Caption(C_CAP_APPROVED, 'Approved');
    C_STATUS_ARCHIVED: Result := TLocalizer.Caption(C_CAP_ARCHIVED, 'Archived');
  else
    Result := '';
  end;
end;

function SectionText(ASection: Integer): string;
begin
  case ASection of
    1: Result := TLocalizer.Caption(C_CAP_GENERAL, 'General');
    2: Result := TLocalizer.Caption(C_CAP_ROOM_FEATURES, 'Room Features');
    3: Result := TLocalizer.Caption(C_CAP_FOOD, 'Food and Beverage');
    4: Result := TLocalizer.Text('Factsheets.Pools', 'Pools and Beach');
    5: Result := TLocalizer.Text('Factsheets.Spa', 'Spa and Wellness');
    6: Result := TLocalizer.Caption(C_CAP_CHILDREN, 'Children');
    7: Result := TLocalizer.Caption(C_CAP_ACTIVITIES, 'Activities');
  else
    Result := '';
  end;
end;

function FeeText(AFee: Integer): string;
begin
  case AFee of
    1: Result := TLocalizer.Caption(C_CAP_FREE, 'Free');
    2: Result := TLocalizer.Text('Factsheets.Paid', 'Paid Service');
    3: Result := TLocalizer.Text('Factsheets.Conditional', 'Conditional');
  else
    Result := TLocalizer.Caption(C_CAP_NOT_SPECIFIED, 'Not Specified');
  end;
end;

function ReservationText(AReservation: Integer): string;
begin
  case AReservation of
    1: Result := TLocalizer.Text('Factsheets.NoReservation', 'No Reservation Needed');
    2: Result := TLocalizer.Text('Factsheets.ReservationRequired', 'Reservation Required');
  else
    Result := TLocalizer.Caption(C_CAP_NOT_SPECIFIED, 'Not Specified');
  end;
end;

// Bayt sayısı okunur biçimde ("38 KB", "2,4 MB").
function SizeText(ABytes: Int64): string;
begin
  if ABytes < C_KB * C_KB then
    Result := Format('%d KB', [Ceil(ABytes / C_KB)])
  else
    Result := FormatFloat('0.0', ABytes / (C_KB * C_KB)) + ' MB';
end;

// Dosya adı kolona (80) sığacak biçimde kısaltılır; uzantı korunur.
function ShortName(const AFileName: string): string;
var
  LExt: string;
begin
  Result := ExtractFileName(AFileName);
  if Length(Result) > C_MAX_NAME then
  begin
    LExt   := ExtractFileExt(Result);
    Result := Copy(ChangeFileExt(Result, ''), 1, C_MAX_NAME - Length(LExt)) + LExt;
  end;
end;

// İki uçlu değer: ikisi de boşsa '', aynıysa tek değer.
function RangeText(const AFrom: string; const ATo: string): string;
begin
  if (AFrom = '') and (ATo = '') then
    Result := ''
  else if AFrom = ATo then
    Result := AFrom
  else
    Result := AFrom + ' - ' + ATo;
end;

// Olanağın listedeki ayrıntısı: adet, saat, dönem, alan, derinlik, kapasite, yaş ve koşul; dolu olanlar.
function ItemSummary(AItem: TJSONObject): string;
var
  LPart: string;

  procedure AddPart(const APrefix: string; const AText: string; const ASuffix: string);
  begin
    if AText <> '' then
    begin
      if Result <> '' then
        Result := Result + '; ';
      Result := Result + APrefix + AText + ASuffix;
    end;
  end;

begin
  Result := '';
  AddPart('x ', TJsonHelper.Str(AItem, 'Quantity'), '');
  AddPart('', RangeText(TJsonHelper.Str(AItem, 'TimeFrom'), TJsonHelper.Str(AItem, 'TimeTo')), '');
  AddPart('', RangeText(TDateText.Show(TJsonHelper.Str(AItem, C_FIELD_DATE_FROM)),
    TDateText.Show(TJsonHelper.Str(AItem, C_FIELD_DATE_TO))), '');
  AddPart('', TJsonHelper.Str(AItem, 'Area'), ' m'#$00B2);
  AddPart('', RangeText(TJsonHelper.Str(AItem, 'DepthFrom'), TJsonHelper.Str(AItem, 'DepthTo')), ' m');
  AddPart('', TJsonHelper.Str(AItem, 'Capacity'), ' pax');
  LPart := RangeText(TJsonHelper.Str(AItem, 'AgeFrom'), TJsonHelper.Str(AItem, 'AgeTo'));
  AddPart('(', LPart, ')');
  AddPart('', TJsonHelper.Str(AItem, 'Condition'), '');
end;

function JoinText(const ALeft: string; const ASeparator: string; const ARight: string): string;
begin
  Result := ALeft;
  if (ALeft <> '') and (ARight <> '') then
    Result := Result + ASeparator;
  Result := Result + ARight;
end;

// Öneri satırının listedeki metni.
function ProposalText(ARow: TJSONObject): string;
var
  LField: string;
begin
  if TJsonHelper.Str(ARow, 'Kind') = C_PROP_HEADER then
  begin
    LField := TJsonHelper.Str(ARow, C_FIELD_ITEM_NAME);
    if LField = C_PROP_TOTAL_ROOMS then
      Result := TLocalizer.Text('Factsheets.DocumentRooms', 'Rooms in Document')
    else if LField = C_PROP_PERIOD then
      Result := TLocalizer.Text('Factsheets.Period', 'Validity Period')
    else
      Result := TLocalizer.Text('Factsheets.Concept', 'Concept');
    Result := Result + ': ' + TJsonHelper.Str(ARow, 'Value');
    if TJsonHelper.Str(ARow, 'CurrentValue') <> '' then
      Result := Format('%s (%s: %s)', [Result, TLocalizer.Caption(C_CAP_CURRENT_VALUE, 'Current Value'),
        TJsonHelper.Str(ARow, 'CurrentValue')]);
  end
  else
  begin
    Result := TJsonHelper.Str(ARow, C_FIELD_ITEM_NAME);
    if not SameText(Result, TJsonHelper.Str(ARow, 'FeatureText')) then
      Result := JoinText(Result, ' | ', TJsonHelper.Str(ARow, 'FeatureText'));
    if TJsonHelper.Int(ARow, 'FeeType') > 0 then
      Result := JoinText(Result, ' | ', FeeText(TJsonHelper.Int(ARow, 'FeeType')));
    if TJsonHelper.Int(ARow, 'Reservation') > 0 then
      Result := JoinText(Result, ' | ', ReservationText(TJsonHelper.Int(ARow, 'Reservation')));
    Result := JoinText(Result, ' | ', TJsonHelper.Str(ARow, 'Beds'));
    Result := JoinText(Result, ' | ', ItemSummary(ARow));
  end;
  if TJsonHelper.Int(ARow, 'Exists') > 0 then
    Result := JoinText(Result, ' | ', TLocalizer.Text('Factsheets.AlreadyAdded', 'Already Added'));
  if TJsonHelper.Str(ARow, 'SimilarName') <> '' then
    Result := JoinText(Result, ' | ', Format('%s: %s',
      [TLocalizer.Text('Factsheets.SimilarExists', 'Similar Row Exists'), TJsonHelper.Str(ARow, 'SimilarName')]));
end;

{ TfrmHotelFactsheets }

class constructor TfrmHotelFactsheets.CreateLive;
begin
  FLive := TList<TfrmHotelFactsheets>.Create;
end;

class destructor TfrmHotelFactsheets.DestroyLive;
begin
  FreeAndNil(FLive);
end;

class function TfrmHotelFactsheets.IsLive(AForm: TfrmHotelFactsheets): Boolean;
begin
  Result := (FLive <> nil) and FLive.Contains(AForm);
end;

procedure TfrmHotelFactsheets.AfterConstruction;
begin
  inherited;
  if FLive <> nil then
    FLive.Add(Self);
end;

destructor TfrmHotelFactsheets.Destroy;
begin
  if FLive <> nil then
    FLive.Remove(Self);
  OnResize := nil;
  // DFM okunamadan çıkılmışsa kontroller nil olabilir.
  if tmrSearch <> nil then
    tmrSearch.Enabled := False;
  if tmrProposal <> nil then
    tmrProposal.Enabled := False;
  if clbProposal <> nil then
  begin
    clbProposal.OnClick      := nil;
    clbProposal.OnClickCheck := nil;
  end;
  if edtSearch <> nil then
    edtSearch.OnChange := nil;
  if cmbStatus <> nil then
    cmbStatus.OnChange := nil;
  if cmbAvailable <> nil then
    cmbAvailable.OnChange := nil;
  if pgcDetails <> nil then
    pgcDetails.OnChange := nil;
  if clbRooms <> nil then
    clbRooms.OnClickCheck := nil;
  FItems.Free;
  FRooms.Free;
  FFiles.Free;
  FProposalRows.Free;
  inherited;
end;

class function TfrmHotelFactsheets.Supports(const AEntity: string): Boolean;
begin
  Result := SameText(AEntity, C_ENTITY_FACTSHEETS);
end;

class function TfrmHotelFactsheets.CreateEmbedded(AParent: TWinControl; AFormID: Integer;
  const ATitle: string): TfrmHotelFactsheets;
begin
  Result := TfrmHotelFactsheets.Create(AParent);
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

function TfrmHotelFactsheets.Busy: Boolean;
begin
  Result := FPending > 0;
end;

procedure TfrmHotelFactsheets.Setup(AFormID: Integer; const ATitle: string);
var
  LLanguage: string;
  LStatus: Integer;
begin
  // Tag = FormID (10190): başlık ve yetki bu numaradan gelir.
  Tag := AFormID;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlLeft, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlFilter, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlRight, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlActions, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlHotel, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlItemButtons, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlMatch, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlRoomButtons, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlFiles, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlProposal, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlSeason, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlProposalButtons, C_NAV_COLOR_CONTENT);
  lblTitle.Caption      := ATitle;
  lblInfo.Font.Color    := C_NAV_COLOR_SUBTLE;
  lblCount.Font.Color   := C_NAV_COLOR_SUBTLE;
  lblHotel.Font.Color   := C_NAV_COLOR_SUBTLE;
  lblSeason.Font.Color  := C_TOKEN_COLOR_STATUS_CRITICAL;
  lblHotel.Caption      := TLocalizer.Caption(C_CAP_HOTEL, 'Hotel');
  lblLanguage.Caption   := TLocalizer.Caption(C_CAP_LANGUAGE, 'Language');
  lblMatch.Caption      := TLocalizer.Text('Factsheets.MatchedRooms', 'Matched Rooms');
  btnArchive.Caption    := TLocalizer.Text('Factsheets.Archive', 'Archive');
  btnDraft.Caption      := TLocalizer.Text('Factsheets.ToDraft', 'Return to Draft');
  btnLink.Caption       := TLocalizer.Text('Factsheets.Link', 'Link File');
  btnUnlink.Caption     := TLocalizer.Text('Factsheets.Unlink', 'Unlink');
  btnExtract.Caption         := TLocalizer.Text('Factsheets.ReadWithAI', 'Read with AI');
  btnProposalAdd.Caption     := TLocalizer.Text('Factsheets.AddSelected', 'Add Selected');
  btnProposalNone.Caption    := TLocalizer.Text('Factsheets.ClearSelection', 'Clear Selection');
  btnProposalDiscard.Caption := TLocalizer.Text('Factsheets.DiscardSuggestions', 'Discard Suggestions');
  cmbStatus.Items.Add(TLocalizer.Caption(C_CAP_ALL, 'All'));
  for LStatus := C_STATUS_DRAFT to C_STATUS_ARCHIVED do
    cmbStatus.Items.Add(StatusText(LStatus));
  cmbStatus.ItemIndex := 0;
  for LLanguage in C_LANGUAGES do
    cmbLanguage.Items.Add(LLanguage);
  cmbLanguage.ItemIndex := 0;
  FItems := TFactsheetItems.Create(True);
  FRooms := TFactsheetItems.Create(True);
  FFiles := TFactsheetItems.Create(True);
  FProposalRows := TFactsheetItems.Create(True);
  BuildGrids;
  BuildPanels;
  TShortcuts.Bind(Self, scNew, btnNew);
  TShortcuts.Bind(Self, scSave, btnSave);
  TShortcuts.Bind(Self, scSearch, edtSearch);
  TShortcuts.Bind(Self, scRefresh, btnRefresh);
  ClearRecord;
  LoadChoices;
  LoadList;
end;

procedure TfrmHotelFactsheets.BuildGrids;
begin
  FListGrid := TRecordGrid.CreateFor(grdList, [TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'),
    TLocalizer.Caption(C_CAP_SEASON, 'Season'), TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'),
    TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'), TLocalizer.Caption(C_CAP_STATUS, 'Status')],
    [0, 60, 80, 80, 80], []);
  FListGrid.OnLeave  := ConfirmLeave;
  FListGrid.OnSelect := ListSelected;
  FItemGrid := TRecordGrid.CreateFor(grdItems, [TLocalizer.Text('Factsheets.Feature', 'Standard Feature'),
    TLocalizer.Text('Factsheets.DocumentName', 'Name in Document'), TLocalizer.Text('Factsheets.Fee', 'Fee'),
    TLocalizer.Caption(C_CAP_RESERVATION, 'Reservation'), TLocalizer.Caption(C_CAP_DETAILS, 'Details'),
    TLocalizer.Caption(C_CAP_PAGE, 'Page')], [190, 200, 90, 140, 0, 50], [5]);
  FItemGrid.OnLeave  := ItemLeave;
  FItemGrid.OnSelect := ItemSelected;
  FRoomGrid := TRecordGrid.CreateFor(grdRooms, [TLocalizer.Caption(C_CAP_ROOM_NAME, 'Room Name'),
    TLocalizer.Caption(C_CAP_ROOM_COUNT, 'Room Count'), 'm'#$00B2,
    TLocalizer.Text('Factsheets.MaxPersons', 'Max. Persons'), TLocalizer.Text('Factsheets.Beds', 'Bed Information'),
    TLocalizer.Caption(C_CAP_ROOM_VIEW, 'Room View'), TLocalizer.Text('Factsheets.MatchedRooms', 'Matched Rooms')],
    [200, 80, 60, 90, 150, 110, 0], [1, 2, 3]);
  FRoomGrid.OnLeave  := RoomLeave;
  FRoomGrid.OnSelect := RoomSelected;
  FFileGrid := TRecordGrid.CreateFor(grdFiles, [TLocalizer.Caption(C_CAP_NAME, 'Name'),
    TLocalizer.Caption(C_CAP_LANGUAGE, 'Language'), TLocalizer.Caption(C_CAP_SIZE, 'Size'),
    TLocalizer.Caption(C_CAP_DATE, 'Date')], [0, 60, 80, 140], [2]);
  FFileGrid.OnSelect := FileSelected;
  FListState := TStatePanel.CreateOver(grdList, RetryList);
end;

procedure TfrmHotelFactsheets.BuildPanels;
var
  LChoices: TArray<TFieldChoice>;
  LIndex: Integer;
begin
  FHeaderPanel := TFieldPanel.CreateIn(Self, pnlRight, alTop, FieldChanged);
  FHeaderPanel.Add(C_FIELD_SEASON, TLocalizer.Caption(C_CAP_SEASON, 'Season'), fkChoice, 150);
  FHeaderPanel.Add(C_FIELD_DATE_FROM, TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'), fkDate, 100);
  FHeaderPanel.Add(C_FIELD_DATE_TO, TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'), fkDate, 100);
  FHeaderPanel.Add('BoardID', TLocalizer.Caption(C_CAP_BOARD, 'Board'), fkChoice, 180);
  FHeaderPanel.Add('Concept', TLocalizer.Text('Factsheets.Concept', 'Concept'), fkText, 180, 100);
  FHeaderPanel.Add('TotalRooms', TLocalizer.Text('Factsheets.DocumentRooms', 'Rooms in Document'), fkInteger, 130, 5);
  FHeaderPanel.Add('Notes', TLocalizer.Caption(C_CAP_NOTES, 'Notes'), fkText, 420, 1000);
  FHeaderPanel.Arrange;

  FItemPanel := TFieldPanel.CreateIn(Self, tabItems, alBottom, FieldChanged);
  FItemPanel.Add(C_FIELD_SECTION, TLocalizer.Caption(C_CAP_SECTION, 'Section'), fkChoice, 150);
  FItemPanel.Add(C_FIELD_FEATURE, TLocalizer.Text('Factsheets.Feature', 'Standard Feature'), fkChoice, 220);
  FItemPanel.Add(C_FIELD_ITEM_NAME, TLocalizer.Text('Factsheets.DocumentName', 'Name in Document'), fkText, 260, 200);
  FItemPanel.Add('FeeType', TLocalizer.Text('Factsheets.Fee', 'Fee'), fkChoice, 120);
  FItemPanel.Add('Reservation', TLocalizer.Caption(C_CAP_RESERVATION, 'Reservation'), fkChoice, 160);
  FItemPanel.Add('TimeFrom', TLocalizer.Text('Factsheets.TimeFrom', 'Time From'), fkTime, 90, 5);
  FItemPanel.Add('TimeTo', TLocalizer.Text('Factsheets.TimeTo', 'Time To'), fkTime, 90, 5);
  FItemPanel.Add(C_FIELD_DATE_FROM, TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'), fkDate, 100);
  FItemPanel.Add(C_FIELD_DATE_TO, TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'), fkDate, 100);
  FItemPanel.Add('Quantity', TLocalizer.Caption(C_CAP_QUANTITY, 'Quantity'), fkInteger, 70, 5);
  FItemPanel.Add('Capacity', TLocalizer.Caption(C_CAP_CAPACITY, 'Capacity'), fkInteger, 80, 5);
  FItemPanel.Add('AgeFrom', TLocalizer.Caption(C_CAP_AGE_FROM, 'Age From'), fkInteger, 80, 3);
  FItemPanel.Add('AgeTo', TLocalizer.Caption(C_CAP_AGE_TO, 'Age To'), fkInteger, 90, 3);
  FItemPanel.Add('Area', TLocalizer.Text('Factsheets.Area', 'Area') + ' (m'#$00B2')', fkDecimal, 80, 10);
  FItemPanel.Add('DepthFrom', TLocalizer.Text('Factsheets.DepthFrom', 'Min. Depth') + ' (m)', fkDecimal, 130, 6);
  FItemPanel.Add('DepthTo', TLocalizer.Text('Factsheets.DepthTo', 'Max. Depth') + ' (m)', fkDecimal, 130, 6);
  FItemPanel.Add('PageNo', TLocalizer.Caption(C_CAP_PAGE, 'Page'), fkInteger, 60, 4);
  FItemPanel.Add('Order', TLocalizer.Caption(C_CAP_ORDER, 'Order'), fkInteger, 60, 4);
  FItemPanel.Add('Condition', TLocalizer.Text('Factsheets.Condition', 'Condition'), fkText, 320, 500);
  FItemPanel.Add('Quote', TLocalizer.Text('Factsheets.Quote', 'Quote from Document'), fkText, 420, 1000);
  LChoices := nil;
  for LIndex := C_FIRST_SECTION to C_LAST_SECTION do
    LChoices := LChoices + [TFieldChoice.Create(LIndex, SectionText(LIndex))];
  FItemPanel.SetChoices(C_FIELD_SECTION, LChoices);
  LChoices := nil;
  for LIndex := 0 to C_LAST_FEE do
    LChoices := LChoices + [TFieldChoice.Create(LIndex, FeeText(LIndex))];
  FItemPanel.SetChoices('FeeType', LChoices);
  LChoices := nil;
  for LIndex := 0 to C_LAST_RESERVATION do
    LChoices := LChoices + [TFieldChoice.Create(LIndex, ReservationText(LIndex))];
  FItemPanel.SetChoices('Reservation', LChoices);
  FItemPanel.Arrange;

  FRoomPanel := TFieldPanel.CreateIn(Self, tabRooms, alBottom, FieldChanged);
  FRoomPanel.Add(C_FIELD_ROOM_NAME, TLocalizer.Caption(C_CAP_ROOM_NAME, 'Room Name'), fkText, 260, 200);
  FRoomPanel.Add('RoomCount', TLocalizer.Caption(C_CAP_ROOM_COUNT, 'Room Count'), fkInteger, 90, 5);
  FRoomPanel.Add('Area', TLocalizer.Text('Factsheets.Area', 'Area') + ' (m'#$00B2')', fkDecimal, 80, 10);
  FRoomPanel.Add('MaxPax', TLocalizer.Text('Factsheets.MaxPersons', 'Max. Persons'), fkInteger, 110, 3);
  FRoomPanel.Add('Beds', TLocalizer.Text('Factsheets.Beds', 'Bed Information'), fkText, 200, 200);
  FRoomPanel.Add('ViewID', TLocalizer.Caption(C_CAP_ROOM_VIEW, 'Room View'), fkChoice, 160);
  FRoomPanel.Add('PageNo', TLocalizer.Caption(C_CAP_PAGE, 'Page'), fkInteger, 60, 4);
  FRoomPanel.Add('Order', TLocalizer.Caption(C_CAP_ORDER, 'Order'), fkInteger, 60, 4);
  FRoomPanel.Add('Notes', TLocalizer.Caption(C_CAP_NOTES, 'Notes'), fkText, 420, 500);
  FRoomPanel.Arrange;
end;

procedure TfrmHotelFactsheets.SizeGrids;
begin
  if FListGrid = nil then
    Exit;
  FListGrid.SizeColumns;
  FItemGrid.SizeColumns;
  FRoomGrid.SizeColumns;
  FFileGrid.SizeColumns;
  if (FListState <> nil) and FListState.Visible then
    FListState.FitToHost;
end;

procedure TfrmHotelFactsheets.FormResize(Sender: TObject);
begin
  SizeGrids;
end;

procedure TfrmHotelFactsheets.splMainMoved(Sender: TObject);
begin
  SizeGrids;
end;

procedure TfrmHotelFactsheets.pgcDetailsChange(Sender: TObject);
begin
  SizeGrids;
end;

procedure TfrmHotelFactsheets.ShowInfo(const AText: string);
begin
  lblInfo.Caption  := AText;
  lblInfo.Hint     := AText;
  lblInfo.ShowHint := AText <> '';
end;

function TfrmHotelFactsheets.CanChange(AAction: TGrantAction): Boolean;
begin
  Result := TUserGrants.Can(Integer(Tag), AAction);
end;

function TfrmHotelFactsheets.IsDraft: Boolean;
begin
  Result := (FRecordID <> C_NO_ID) and (FStatus = C_STATUS_DRAFT);
end;

function TfrmHotelFactsheets.HasChanges: Boolean;
begin
  Result := FHeaderPanel.Dirty or FItemPanel.Dirty or FRoomPanel.Dirty;
end;

procedure TfrmHotelFactsheets.UpdateButtons;
var
  LCreate: Boolean;
  LDelete: Boolean;
  LIdle: Boolean;
  LOpen: Boolean;
  LUpdate: Boolean;
begin
  // Kuruluş sırasında (paneller oluşmadan) çağrılabilir.
  if FRoomPanel = nil then
    Exit;
  LIdle   := not Busy;
  // Kayıt seçilmeden sağ taraf boş alanlar göstermez.
  pnlRight.Visible := FNew or (FRecordID <> C_NO_ID) or (FListGrid.CurrentID <> C_NO_ID);
  LOpen   := LIdle and (FRecordID <> C_NO_ID);
  LCreate := LIdle and IsDraft and CanChange(gaCreate);
  LUpdate := LIdle and IsDraft and CanChange(gaUpdate);
  LDelete := LIdle and IsDraft and CanChange(gaDelete);
  btnRefresh.Enabled := LIdle;
  btnNew.Enabled     := LIdle and CanChange(gaCreate);
  btnHotel.Enabled   := LIdle and FNew;
  btnSave.Enabled    := (LUpdate or (LIdle and FNew)) and FHeaderPanel.Dirty;
  btnApprove.Enabled := LUpdate and not HasChanges;
  btnArchive.Enabled := LOpen and (FStatus <> C_STATUS_ARCHIVED) and CanChange(gaUpdate);
  btnDraft.Enabled   := LOpen and (FStatus <> C_STATUS_DRAFT) and CanChange(gaUpdate);
  btnDelete.Enabled  := LOpen and (FStatus <> C_STATUS_APPROVED) and CanChange(gaDelete);
  FHeaderPanel.Editable := LUpdate or (LIdle and FNew);

  btnItemNew.Enabled    := LCreate and (FItemGrid.CurrentID <> C_NO_ID);
  btnItemDelete.Enabled := LDelete and (FItemGrid.CurrentID <> C_NO_ID);
  FItemPanel.Editable   := (LUpdate and (FItemGrid.CurrentID <> C_NO_ID)) or
    (LCreate and (FItemGrid.CurrentID = C_NO_ID));
  btnItemSave.Enabled   := FItemPanel.Dirty and (LUpdate or LCreate);

  btnRoomNew.Enabled    := LCreate and (FRoomGrid.CurrentID <> C_NO_ID);
  btnRoomDelete.Enabled := LDelete and (FRoomGrid.CurrentID <> C_NO_ID);
  FRoomPanel.Editable   := (LUpdate and (FRoomGrid.CurrentID <> C_NO_ID)) or
    (LCreate and (FRoomGrid.CurrentID = C_NO_ID));
  clbRooms.Enabled      := (LUpdate and (FRoomGrid.CurrentID <> C_NO_ID)) or
    (LCreate and (FRoomGrid.CurrentID = C_NO_ID));
  btnRoomSave.Enabled   := FRoomPanel.Dirty and (LUpdate or LCreate);

  btnUpload.Enabled    := LCreate;
  cmbAvailable.Enabled := LCreate and (Length(FAvailableIDs) > 0);
  btnLink.Enabled      := LCreate and (cmbAvailable.ItemIndex >= 0);
  btnOpen.Enabled      := LIdle and (FFileGrid.CurrentID <> C_NO_ID);
  btnFileSave.Enabled  := LUpdate and (FFileGrid.CurrentID <> C_NO_ID);
  btnUnlink.Enabled    := LDelete and (FFileGrid.CurrentID <> C_NO_ID);

  btnExtract.Enabled := LCreate and IsPdfSelected and
    not (FProposalStatus in [C_PROPOSAL_READING, C_PROPOSAL_READY]);
  // Ekleme başlığı da değiştirebilir: yarım kalan giriş önce kaydedilir ya da bırakılır.
  btnProposalAdd.Enabled     := LCreate and LUpdate and not HasChanges and (CheckedProposals <> '');
  btnProposalAll.Enabled     := FProposalStatus = C_PROPOSAL_READY;
  btnProposalNone.Enabled    := FProposalStatus = C_PROPOSAL_READY;
  btnProposalDiscard.Enabled := LOpen and (FProposalID <> C_NO_ID) and CanChange(gaCreate);
end;

procedure TfrmHotelFactsheets.SetPending(ADelta: Integer);
begin
  FPending := Max(0, FPending + ADelta);
  UpdateButtons;
end;

// İş arka planda yapılır; sonuç (metin, hata) ana thread'de ADone'a verilir.
procedure TfrmHotelFactsheets.RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>;
  AQuiet: Boolean);
var
  LSelf: TfrmHotelFactsheets;
begin
  LSelf := Self;
  if not AQuiet then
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
            if not AQuiet then
            begin
              LSelf.SetPending(-1);
              LSelf.FErrorState := LState;
            end;
            ADone(LResult, LError);
          end;
        end);
    end);
end;

// Yanıtın (ya da AName parçasının) items dizisindeki nesneler. Liste kopyaların sahibidir; çağıran serbest bırakır.
function TfrmHotelFactsheets.ReadItems(ARoot: TJSONValue; const AName: string): TFactsheetItems;
var
  LIndex: Integer;
  LItems: TJSONValue;
  LPart: TJSONValue;
begin
  Result := TFactsheetItems.Create(True);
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

function TfrmHotelFactsheets.RowOf(AItems: TFactsheetItems; const AKeyField: string; AID: Integer): TJSONObject;
var
  LItem: TJSONObject;
begin
  Result := nil;
  for LItem in AItems do
  begin
    if (AID <> C_NO_ID) and (TJsonHelper.Int(LItem, AKeyField) = AID) then
      Result := LItem;
  end;
end;

{ Seçim listeleri }

procedure TfrmHotelFactsheets.LoadChoices;
var
  LClient: THVApiClient;
  LFilterJson: string;
  LSelf: TfrmHotelFactsheets;
begin
  LFilterJson := Format('{"Language":"%s","View":%d}', [TLocalizer.Language, C_VIEW_CHOICES]);
  LClient     := TAppContext.Client;
  LSelf       := Self;
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_FACTSHEETS, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.ChoicesLoaded(AJson, AError);
    end);
end;

procedure TfrmHotelFactsheets.ChoicesLoaded(const AJson: string; const AError: string);
var
  LChoice: TFactsheetChoice;
  LItem: TJSONObject;
  LItems: TFactsheetItems;
  LRoot: TJSONValue;
begin
  if AError <> '' then
  begin
    ShowInfo(AError);
    Exit;
  end;
  FChoices := nil;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := ReadItems(LRoot, '');
    try
      for LItem in LItems do
      begin
        LChoice.Kind     := TJsonHelper.Str(LItem, 'Kind');
        LChoice.ID       := TJsonHelper.Int(LItem, 'ID');
        LChoice.Name     := TJsonHelper.Str(LItem, 'Name');
        LChoice.Section  := TJsonHelper.Int(LItem, C_FIELD_SECTION);
        LChoice.DateFrom := TJsonHelper.Str(LItem, C_FIELD_DATE_FROM);
        LChoice.DateTo   := TJsonHelper.Str(LItem, C_FIELD_DATE_TO);
        FChoices := FChoices + [LChoice];
      end;
    finally
      LItems.Free;
    end;
  finally
    LRoot.Free;
  end;
  FHeaderPanel.SetChoices(C_FIELD_SEASON, ChoicesOf(C_KIND_SEASON, True));
  FHeaderPanel.SetChoices('BoardID', ChoicesOf(C_KIND_BOARD, True));
  FRoomPanel.SetChoices('ViewID', ChoicesOf(C_KIND_VIEW, True));
  FItemPanel.SetChoices(C_FIELD_FEATURE, FeatureChoices(FItemPanel.ChoiceID(C_FIELD_SECTION)));
end;

function TfrmHotelFactsheets.ChoicesOf(const AKind: string; AEmpty: Boolean): TArray<TFieldChoice>;
var
  LChoice: TFactsheetChoice;
begin
  Result := nil;
  if AEmpty then
    Result := [TFieldChoice.Create(C_NO_ID, '')];
  for LChoice in FChoices do
  begin
    if LChoice.Kind = AKind then
      Result := Result + [TFieldChoice.Create(LChoice.ID, LChoice.Name)];
  end;
end;

// Bölümün olanakları önce, diğer bölümlerinkiler (başında bölüm adıyla) sonra.
function TfrmHotelFactsheets.FeatureChoices(ASection: Integer): TArray<TFieldChoice>;
var
  LChoice: TFactsheetChoice;
  LOther: TArray<TFieldChoice>;
begin
  Result := [TFieldChoice.Create(C_NO_ID, '')];
  LOther := nil;
  for LChoice in FChoices do
  begin
    if LChoice.Kind = C_KIND_FEATURE then
    begin
      if LChoice.Section = ASection then
        Result := Result + [TFieldChoice.Create(LChoice.ID, LChoice.Name)]
      else
        LOther := LOther + [TFieldChoice.Create(LChoice.ID, SectionText(LChoice.Section) + ': ' + LChoice.Name)];
    end;
  end;
  Result := Result + LOther;
end;

{ Liste }

procedure TfrmHotelFactsheets.RetryList(Sender: TObject);
begin
  LoadChoices;
  LoadList;
end;

procedure TfrmHotelFactsheets.LoadList;
var
  LClient: THVApiClient;
  LFilter: TJSONObject;
  LFilterJson: string;
  LSelf: TfrmHotelFactsheets;
begin
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair('Language', TLocalizer.Language);
    LFilter.AddPair(C_FIELD_STATUS, TJSONNumber.Create(Max(0, cmbStatus.ItemIndex)));
    LFilter.AddPair('Search', Trim(edtSearch.Text));
    LFilter.AddPair('Page', TJSONNumber.Create(1));
    LFilter.AddPair('PageSize', TJSONNumber.Create(C_PAGE_SIZE));
    LFilterJson := LFilter.ToJSON;
  finally
    LFilter.Free;
  end;
  if FListTotal = 0 then
    FListState.ShowState(vsLoading);
  LClient := TAppContext.Client;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_FACTSHEETS, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.ListLoaded(AJson, AError);
    end);
end;

procedure TfrmHotelFactsheets.ListLoaded(const AJson: string; const AError: string);
var
  LItem: TJSONObject;
  LItems: TFactsheetItems;
  LRoot: TJSONValue;
  LRows: TArray<TRecordRow>;
begin
  if AError <> '' then
  begin
    FListTotal := 0;
    FListState.ShowError(FErrorState, AError);
    Exit;
  end;
  FListTotal := 0;
  LRows      := nil;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := ReadItems(LRoot, '');
    try
      for LItem in LItems do
      begin
        FListTotal := TJsonHelper.Int(LItem, 'TotalCount');
        LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, C_KEY_FACTSHEET),
          [TJsonHelper.Str(LItem, 'HotelName'), TJsonHelper.Str(LItem, 'SeasonCode'),
          Copy(TJsonHelper.Str(LItem, C_FIELD_DATE_FROM), 1, C_DATE_LENGTH),
          Copy(TJsonHelper.Str(LItem, C_FIELD_DATE_TO), 1, C_DATE_LENGTH),
          StatusText(TJsonHelper.Int(LItem, C_FIELD_STATUS))])];
      end;
    finally
      LItems.Free;
    end;
  finally
    LRoot.Free;
  end;
  FListGrid.SetRows(LRows, FRecordID);
  lblCount.Caption := IntToStr(FListTotal);
  if FListTotal > C_PAGE_SIZE then
    lblCount.Caption := Format(TLocalizer.Text('Factsheets.FirstRecords', 'First %d of %d. Use the search.'),
      [C_PAGE_SIZE, FListTotal]);
  if Length(LRows) > 0 then
    FListState.ShowState(vsData)
  else if (Trim(edtSearch.Text) <> '') or (cmbStatus.ItemIndex > 0) then
    FListState.ShowState(vsNoMatch)
  else
    FListState.ShowState(vsEmpty);
end;

// Sunucu beklenirken geçiş yapılmaz; kaydedilmemiş değişiklik varsa bırakılsın mı diye sorulur.
function TfrmHotelFactsheets.ConfirmLeave: Boolean;
begin
  Result := not Busy;
  if Result and HasChanges then
  begin
    Result := TfrmMessage.Confirm(C_NO_MESSAGE, C_CONFIRM_FOCUS_NO,
      TLocalizer.Text('Factsheets.Discard', 'Discard the unsaved changes?'));
    if Result then
      ClearDirty;
  end;
end;

procedure TfrmHotelFactsheets.ClearDirty;
begin
  FHeaderPanel.LoadRow(nil);
  FItemPanel.LoadRow(nil);
  FRoomPanel.LoadRow(nil);
end;

procedure TfrmHotelFactsheets.ListSelected(Sender: TObject);
begin
  ShowInfo('');
  ClearRecord;
  LoadRecord(FListGrid.CurrentID);
end;

procedure TfrmHotelFactsheets.edtSearchChange(Sender: TObject);
begin
  // Arama yazılırken her tuşta istek gitmesin: kısa bir beklemeden sonra okunur.
  tmrSearch.Enabled := False;
  tmrSearch.Enabled := True;
end;

procedure TfrmHotelFactsheets.tmrSearchTimer(Sender: TObject);
begin
  if Busy then
    Exit;   // sunucu beklenirken zamanlayıcı açık kalır, sonra yeniden dener
  tmrSearch.Enabled := False;
  LoadList;
end;

procedure TfrmHotelFactsheets.cmbStatusChange(Sender: TObject);
begin
  edtSearchChange(Sender);
end;

procedure TfrmHotelFactsheets.btnRefreshClick(Sender: TObject);
begin
  if ConfirmLeave then
  begin
    ShowInfo('');
    LoadChoices;
    LoadList;
    if FRecordID <> C_NO_ID then
      LoadRecord(FRecordID);
  end;
end;

{ Factsheet }

procedure TfrmHotelFactsheets.ClearRecord;
begin
  FRecordID   := C_NO_ID;
  FNew        := False;
  FHotelID    := C_NO_ID;
  FStatus     := 0;
  FCardRooms  := 0;
  FRowVersion := 0;
  FItems.Clear;
  FRooms.Clear;
  FFiles.Clear;
  ClearProposals;
  FHotelRoomIDs := nil;
  FAvailableIDs := nil;
  clbRooms.Items.Clear;
  cmbAvailable.Items.Clear;
  edtHotel.Text        := '';
  lblStatus.Caption    := '';
  lblCardRooms.Caption := '';
  ClearDirty;
  FillItems(C_NO_ID);
  FillRooms(C_NO_ID);
  FillFiles(C_NO_ID);
  pgcDetails.Visible := False;
  UpdateButtons;
end;

// Başlık, olanaklar, odalar ve dosyalar tek arka plan işinde okunur; yanıtlar tek JSON nesnesinde birleştirilir.
procedure TfrmHotelFactsheets.LoadRecord(AID: Integer);
var
  LChildFilter: string;
  LChoiceFilter: string;
  LClient: THVApiClient;
  LLanguage: string;
  LProposalFilter: string;
  LSelf: TfrmHotelFactsheets;
begin
  LLanguage     := TLocalizer.Language;
  LChildFilter  := Format('{"Language":"%s","FactsheetID":%d,"View":%d}', [LLanguage, AID, C_VIEW_DATA]);
  LChoiceFilter := Format('{"Language":"%s","FactsheetID":%d,"View":%d}', [LLanguage, AID, C_VIEW_CHOICES]);
  LProposalFilter := Format('{"Language":"%s","FactsheetID":%d}', [LLanguage, AID]);
  LClient       := TAppContext.Client;
  LSelf         := Self;
  RunRequest(
    function: string
    begin
      Result := '{"' + C_PART_RECORD + '":' + LClient.EntityItem(C_ENTITY_FACTSHEETS, AID, LLanguage) +
        ',"' + C_PART_ITEMS + '":' + LClient.EntityList(C_ENTITY_ITEMS,
          Format('{"Language":"%s","FactsheetID":%d}', [LLanguage, AID])) +
        ',"' + C_PART_ROOMS + '":' + LClient.EntityList(C_ENTITY_ROOMS, LChildFilter) +
        ',"' + C_PART_HOTEL_ROOMS + '":' + LClient.EntityList(C_ENTITY_ROOMS, LChoiceFilter) +
        ',"' + C_PART_FILES + '":' + LClient.EntityList(C_ENTITY_FILES, LChildFilter) +
        ',"' + C_PART_AVAILABLE + '":' + LClient.EntityList(C_ENTITY_FILES, LChoiceFilter) +
        ',"' + C_PART_PROPOSALS + '":' + LClient.EntityList(C_ENTITY_PROPOSALS, LProposalFilter) +
        ',"' + C_PART_PROP_ROWS + '":' + LClient.EntityList(C_ENTITY_PROP_ROWS, LProposalFilter) + '}';
    end,
    procedure(AJson: string; AError: string)
    begin
      if AError <> '' then
        LSelf.ShowInfo(AError)
      else
        LSelf.ApplyRecord(AJson);
    end);
end;

procedure TfrmHotelFactsheets.ApplyRecord(const AJson: string);
var
  LPart: TJSONValue;
  LRoot: TJSONValue;
begin
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    LPart := nil;
    if LRoot is TJSONObject then
      LPart := TJsonHelper.Find(TJSONObject(LRoot), C_PART_RECORD);
    if LPart is TJSONObject then
      LPart := TJsonHelper.Find(TJSONObject(LPart), C_FIELD_ITEM);
    if LPart is TJSONObject then
      ShowRecord(LRoot, TJSONObject(LPart))
    else
    begin
      ClearRecord;
      ShowInfo(TLocalizer.Text('Factsheets.NotFound', 'The factsheet was not found.'));
    end;
  finally
    LRoot.Free;
  end;
end;

// Aynı kayıt yeniden okunduysa kaydedilmemiş alanlara (diğer panelin yarım girişi) dokunulmaz.
procedure TfrmHotelFactsheets.ShowRecord(ARoot: TJSONValue; ARecord: TJSONObject);
var
  LItem: TJSONObject;
  LItems: TFactsheetItems;
begin
  FNew        := False;
  FRecordID   := TJsonHelper.Int(ARecord, C_KEY_FACTSHEET);
  FHotelID    := TJsonHelper.Int(ARecord, C_FIELD_HOTEL);
  FStatus     := TJsonHelper.Int(ARecord, C_FIELD_STATUS);
  FCardRooms  := TJsonHelper.Int(ARecord, 'CardTotalRooms');
  FRowVersion := StrToInt64Def(TJsonHelper.Str(ARecord, C_FIELD_ROW_VERSION), 0);
  edtHotel.Text     := TJsonHelper.Str(ARecord, 'HotelName');
  lblStatus.Caption := StatusText(FStatus);
  if FStatus = C_STATUS_APPROVED then
    lblStatus.Caption := Format('%s (%s, %s)', [StatusText(FStatus), TJsonHelper.Str(ARecord, 'ApprovedByName'),
      TDateText.Show(TJsonHelper.LocalTimeText(TJsonHelper.Str(ARecord, 'ApprovedAt')))]);
  if not FHeaderPanel.Dirty then
    FHeaderPanel.LoadRow(ARecord);

  LItems := ReadItems(ARoot, C_PART_HOTEL_ROOMS);
  clbRooms.Items.BeginUpdate;
  try
    if not FRoomPanel.Dirty then
    begin
      FHotelRoomIDs := nil;
      clbRooms.Items.Clear;
      for LItem in LItems do
      begin
        FHotelRoomIDs := FHotelRoomIDs + [TJsonHelper.Int(LItem, C_FIELD_ROOM_ID)];
        clbRooms.Items.Add(Format('%s (%d)', [TJsonHelper.Str(LItem, C_FIELD_ROOM_NAME),
          TJsonHelper.Int(LItem, 'RoomCount')]));
      end;
    end;
  finally
    clbRooms.Items.EndUpdate;
    LItems.Free;
  end;

  LItems := ReadItems(ARoot, C_PART_AVAILABLE);
  try
    FAvailableIDs := nil;
    cmbAvailable.Items.Clear;
    for LItem in LItems do
    begin
      FAvailableIDs := FAvailableIDs + [TJsonHelper.Int(LItem, C_FIELD_FILE_ID)];
      cmbAvailable.Items.Add(TJsonHelper.Str(LItem, C_FIELD_FILE_PATH) + ' - ' + TJsonHelper.Str(LItem, 'HotelName'));
    end;
  finally
    LItems.Free;
  end;

  FreeAndNil(FItems);
  FItems := ReadItems(ARoot, C_PART_ITEMS);
  FreeAndNil(FRooms);
  FRooms := ReadItems(ARoot, C_PART_ROOMS);
  FreeAndNil(FFiles);
  FFiles := ReadItems(ARoot, C_PART_FILES);
  FillItems(FItemGrid.CurrentID);
  FillRooms(FRoomGrid.CurrentID);
  FillFiles(FFileGrid.CurrentID);
  ShowProposals(ARoot);
  pgcDetails.Visible := True;
  FieldChanged(FHeaderPanel);
  SizeGrids;
end;

procedure TfrmHotelFactsheets.btnNewClick(Sender: TObject);
begin
  if ConfirmLeave then
  begin
    ClearRecord;
    FListGrid.ClearSelection;
    FNew    := True;
    FStatus := C_STATUS_DRAFT;
    lblStatus.Caption := StatusText(C_STATUS_DRAFT);
    ShowInfo('');
    UpdateButtons;
    btnHotelClick(btnHotel);
  end;
end;

// Otel yalnızca yeni factsheet'te seçilir; kayıttan sonra değişmez.
procedure TfrmHotelFactsheets.btnHotelClick(Sender: TObject);
var
  LID: Integer;
  LLookup: TEntityLookup;
  LRow: TEntityLookupRow;
begin
  LLookup := Default(TEntityLookup);
  LLookup.Entity       := C_ENTITY_FACTSHEETS;
  LLookup.Field        := C_FIELD_HOTEL;
  LLookup.TargetEntity := C_ENTITY_HOTELS;
  LID := FHotelID;
  if not TfrmEntityPicker.Execute(LLookup, TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'), LID) then
    Exit;
  FHotelID      := LID;
  edtHotel.Text := '';
  if (LID <> C_NO_ID) and TEntityLookups.TryRow(LLookup, LID, LRow) then
    edtHotel.Text := LRow.Name;
  FHeaderPanel.MarkDirty;
  UpdateButtons;
end;

// Sezon seçilince boş ya da eski sezonun tarihleri olan dönem yeni sezonunkiyle dolar; elle girilen dönem korunur.
procedure TfrmHotelFactsheets.ApplySeason;
var
  LChoice: TFactsheetChoice;
  LFrom: string;
  LNew: TFactsheetChoice;
  LSeasonPeriod: Boolean;
  LTo: string;
begin
  LFrom := FHeaderPanel.Value(C_FIELD_DATE_FROM);
  LTo   := FHeaderPanel.Value(C_FIELD_DATE_TO);
  LNew  := Default(TFactsheetChoice);
  LSeasonPeriod := (LFrom = '') and (LTo = '');
  for LChoice in FChoices do
  begin
    if LChoice.Kind = C_KIND_SEASON then
    begin
      if LChoice.ID = FHeaderPanel.ChoiceID(C_FIELD_SEASON) then
        LNew := LChoice;
      if (LChoice.DateFrom = LFrom) and (LChoice.DateTo = LTo) then
        LSeasonPeriod := True;
    end;
  end;
  if LSeasonPeriod and (LNew.DateFrom <> '') then
  begin
    FHeaderPanel.SetDate(C_FIELD_DATE_FROM, LNew.DateFrom);
    FHeaderPanel.SetDate(C_FIELD_DATE_TO, LNew.DateTo);
  end;
end;

// Üç panelin ortak değişiklik olayı: bağlı alanlar ve düğmeler yenilenir.
procedure TfrmHotelFactsheets.FieldChanged(Sender: TObject);
var
  LRooms: Integer;
begin
  if FRoomPanel = nil then
    Exit;
  if (Sender = FHeaderPanel) and FHeaderPanel.Dirty and (FHeaderPanel.LastField = C_FIELD_SEASON) then
    ApplySeason;
  if (Sender = FItemPanel) and (FItemPanel.LastField = C_FIELD_SECTION) then
    FItemPanel.SetChoices(C_FIELD_FEATURE, FeatureChoices(FItemPanel.ChoiceID(C_FIELD_SECTION)));
  LRooms := StrToIntDef(FHeaderPanel.Value('TotalRooms'), 0);
  lblCardRooms.Caption := '';
  if (LRooms > 0) and (FCardRooms > 0) and (LRooms <> FCardRooms) then
    lblCardRooms.Caption := Format('%s: %d', [TLocalizer.Text('Factsheets.CardRooms', 'Rooms on Hotel Card'),
      FCardRooms]);
  UpdateButtons;
end;

procedure TfrmHotelFactsheets.btnSaveClick(Sender: TObject);
begin
  SaveHeader;
end;

procedure TfrmHotelFactsheets.SaveHeader;
var
  LBody: TJSONObject;
  LBodyJson: string;
  LClient: THVApiClient;
  LID: Integer;
  LMessage: string;
  LSelf: TfrmHotelFactsheets;
begin
  if Busy then
    Exit;
  if FHotelID = C_NO_ID then
    LMessage := TLocalizer.Text('Factsheets.SelectHotel', 'Select a hotel.')
  else if (FHeaderPanel.Value(C_FIELD_DATE_FROM) = '') or (FHeaderPanel.Value(C_FIELD_DATE_TO) = '') then
    LMessage := TLocalizer.Text('Factsheets.EnterPeriod', 'Enter the validity period.')
  else
    FHeaderPanel.TryValidate(LMessage);
  if LMessage <> '' then
  begin
    ShowInfo(LMessage);
    Exit;
  end;
  LBody := TJSONObject.Create;
  try
    FHeaderPanel.WriteTo(LBody);
    LBody.AddPair(C_FIELD_HOTEL, TJSONNumber.Create(FHotelID));
    if not FNew then
      LBody.AddPair(C_FIELD_ROW_VERSION, TJSONNumber.Create(FRowVersion));
    LBodyJson := LBody.ToJSON;
  finally
    LBody.Free;
  end;
  LID     := FRecordID;
  LClient := TAppContext.Client;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(C_ENTITY_FACTSHEETS, LID, LBodyJson));
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.ShowInfo(AError)
      else
      begin
        LSelf.ShowInfo(TLocalizer.Caption(C_CAP_SAVED, 'Saved.'));
        LSelf.FHeaderPanel.LoadRow(nil);
        LSelf.FRecordID := StrToIntDef(AResult, C_NO_ID);
        LSelf.LoadRecord(LSelf.FRecordID);
        LSelf.LoadList;
      end;
    end);
end;

procedure TfrmHotelFactsheets.SaveStatus(AStatus: Integer);
var
  LBodyJson: string;
  LClient: THVApiClient;
  LID: Integer;
  LSelf: TfrmHotelFactsheets;
begin
  if (FRecordID = C_NO_ID) or not ConfirmLeave then
    Exit;
  LBodyJson := Format('{"Status":%d,"RowVersion":%d}', [AStatus, FRowVersion]);
  LID       := FRecordID;
  LClient   := TAppContext.Client;
  LSelf     := Self;
  RunRequest(
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(C_ENTITY_FACTSHEETS, LID, LBodyJson));
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.ShowInfo(AError)
      else
      begin
        LSelf.ShowInfo(TLocalizer.Caption(C_CAP_SAVED, 'Saved.'));
        LSelf.LoadList;
      end;
      // Hatada da okunur: ConfirmLeave alanları boşaltmış olabilir.
      LSelf.LoadRecord(LID);
    end);
end;

procedure TfrmHotelFactsheets.btnApproveClick(Sender: TObject);
begin
  SaveStatus(C_STATUS_APPROVED);
end;

procedure TfrmHotelFactsheets.btnArchiveClick(Sender: TObject);
begin
  SaveStatus(C_STATUS_ARCHIVED);
end;

procedure TfrmHotelFactsheets.btnDraftClick(Sender: TObject);
begin
  SaveStatus(C_STATUS_DRAFT);
end;

function TfrmHotelFactsheets.ConfirmDelete: Boolean;
begin
  Result := not Busy and TfrmMessage.Confirm(C_MESSAGE_CONFIRM_DELETE, C_CONFIRM_FOCUS_NO,
    TLocalizer.Message(C_MESSAGE_CONFIRM_DELETE, 'Delete this record?'));
end;

procedure TfrmHotelFactsheets.btnDeleteClick(Sender: TObject);
var
  LClient: THVApiClient;
  LID: Integer;
  LSelf: TfrmHotelFactsheets;
begin
  if (FRecordID = C_NO_ID) or not ConfirmDelete then
    Exit;
  LID     := FRecordID;
  LClient := TAppContext.Client;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      LClient.EntityDelete(C_ENTITY_FACTSHEETS, LID);
      Result := '';
    end,
    procedure(AResult: string; AError: string)
    begin
      LSelf.ShowInfo(AError);
      if AError = '' then
      begin
        LSelf.ClearRecord;
        LSelf.LoadList;
      end;
    end);
end;

{ Olanak, oda ve dosya kayıtları }

// ARow nil ise yeni kayıt; ABody çağıran tarafından doldurulur ve burada serbest bırakılır.
procedure TfrmHotelFactsheets.SaveChild(const AEntity: string; const AKeyField: string; ARow: TJSONObject;
  ABody: TJSONObject);
var
  LBodyJson: string;
  LClient: THVApiClient;
  LEntity: string;
  LID: Integer;
  LSelf: TfrmHotelFactsheets;
begin
  LID := C_NO_ID;
  try
    if ARow = nil then
      ABody.AddPair(C_KEY_FACTSHEET, TJSONNumber.Create(FRecordID))
    else
    begin
      LID := TJsonHelper.Int(ARow, AKeyField);
      ABody.AddPair(C_FIELD_ROW_VERSION,
        TJSONNumber.Create(StrToInt64Def(TJsonHelper.Str(ARow, C_FIELD_ROW_VERSION), 0)));
    end;
    LBodyJson := ABody.ToJSON;
  finally
    ABody.Free;
  end;
  LEntity := AEntity;
  LClient := TAppContext.Client;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(LEntity, LID, LBodyJson));
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.ShowInfo(AError)
      else
        // Yeni kayıttan sonra seçim yapılmaz: belge arka arkaya girilir.
        LSelf.ChildSaved(LEntity, LID);
    end);
end;

// Kaydedilen tablonun alanları temizlenir; kayıt yeniden okunur (diğer sekmenin yarım girişi korunur).
procedure TfrmHotelFactsheets.ChildSaved(const AEntity: string; ASelectID: Integer);
var
  LSection: Integer;
begin
  ShowInfo(TLocalizer.Caption(C_CAP_SAVED, 'Saved.'));
  if AEntity = C_ENTITY_ITEMS then
  begin
    LSection := FItemPanel.ChoiceID(C_FIELD_SECTION);
    FItemPanel.LoadRow(nil);
    FItemPanel.SetChoiceID(C_FIELD_SECTION, LSection);
    if ASelectID = C_NO_ID then
      FItemGrid.ClearSelection;
  end
  else if AEntity = C_ENTITY_ROOMS then
  begin
    FRoomPanel.LoadRow(nil);
    if ASelectID = C_NO_ID then
      FRoomGrid.ClearSelection;
  end;
  LoadRecord(FRecordID);
end;

procedure TfrmHotelFactsheets.DeleteChild(const AEntity: string; AID: Integer);
var
  LClient: THVApiClient;
  LEntity: string;
  LSelf: TfrmHotelFactsheets;
begin
  if (AID = C_NO_ID) or not ConfirmDelete then
    Exit;
  LEntity := AEntity;
  LClient := TAppContext.Client;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      LClient.EntityDelete(LEntity, AID);
      Result := '';
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.ShowInfo(AError)
      else
      begin
        LSelf.ChildSaved(LEntity, C_NO_ID);
        LSelf.ShowInfo('');
      end;
    end);
end;

{ Olanaklar }

procedure TfrmHotelFactsheets.FillItems(ASelectID: Integer);
var
  LItem: TJSONObject;
  LRows: TArray<TRecordRow>;
  LSection: Integer;
  LTitled: Integer;
begin
  LRows   := nil;
  LTitled := 0;
  // Sunucu bölüm ve sıraya göre verir; her bölümün başına başlık satırı konur.
  for LItem in FItems do
  begin
    LSection := TJsonHelper.Int(LItem, C_FIELD_SECTION);
    if LSection <> LTitled then
    begin
      LRows   := LRows + [TRecordRow.Create(C_NO_ID, [SectionText(LSection)])];
      LTitled := LSection;
    end;
    LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, C_KEY_ITEM), [TJsonHelper.Str(LItem, 'FeatureText'),
      TJsonHelper.Str(LItem, C_FIELD_ITEM_NAME), IfThen(TJsonHelper.Int(LItem, 'FeeType') > 0,
      FeeText(TJsonHelper.Int(LItem, 'FeeType'))), IfThen(TJsonHelper.Int(LItem, 'Reservation') > 0,
      ReservationText(TJsonHelper.Int(LItem, 'Reservation'))), ItemSummary(LItem), TJsonHelper.Str(LItem, 'PageNo')])];
  end;
  FItemGrid.SetRows(LRows, ASelectID);
  if not FItemPanel.Dirty then
    ShowItem;
end;

// Seçili olanak ya da (seçim yoksa) aynı bölümde yeni kayıt.
procedure TfrmHotelFactsheets.ShowItem;
var
  LItem: TJSONObject;
  LSection: Integer;
begin
  LItem    := RowOf(FItems, C_KEY_ITEM, FItemGrid.CurrentID);
  LSection := FItemPanel.ChoiceID(C_FIELD_SECTION);
  if LItem <> nil then
    LSection := TJsonHelper.Int(LItem, C_FIELD_SECTION);
  LSection := EnsureRange(LSection, C_FIRST_SECTION, C_LAST_SECTION);
  FItemPanel.LoadRow(nil);
  FItemPanel.SetChoices(C_FIELD_FEATURE, FeatureChoices(LSection));
  FItemPanel.LoadRow(LItem);
  FItemPanel.SetChoiceID(C_FIELD_SECTION, LSection);
  UpdateButtons;
end;

function TfrmHotelFactsheets.ItemLeave: Boolean;
begin
  Result := not Busy and (not FItemPanel.Dirty or TfrmMessage.Confirm(C_NO_MESSAGE, C_CONFIRM_FOCUS_NO,
    TLocalizer.Text('Factsheets.Discard', 'Discard the unsaved changes?')));
end;

procedure TfrmHotelFactsheets.ItemSelected(Sender: TObject);
begin
  ShowItem;
end;

procedure TfrmHotelFactsheets.btnItemNewClick(Sender: TObject);
begin
  if ItemLeave then
  begin
    FItemGrid.ClearSelection;
    ShowItem;
  end;
end;

procedure TfrmHotelFactsheets.btnItemSaveClick(Sender: TObject);
var
  LBody: TJSONObject;
  LMessage: string;
begin
  if Busy then
    Exit;
  if (FItemPanel.ChoiceID(C_FIELD_FEATURE) = C_NO_ID) and (FItemPanel.Value(C_FIELD_ITEM_NAME) = '') then
    ShowInfo(TLocalizer.Text('Factsheets.EnterName', 'Select a standard feature or enter the name in the document.'))
  else if not FItemPanel.TryValidate(LMessage) then
    ShowInfo(LMessage)
  else
  begin
    LBody := TJSONObject.Create;
    FItemPanel.WriteTo(LBody);
    SaveChild(C_ENTITY_ITEMS, C_KEY_ITEM, RowOf(FItems, C_KEY_ITEM, FItemGrid.CurrentID), LBody);
  end;
end;

procedure TfrmHotelFactsheets.btnItemDeleteClick(Sender: TObject);
begin
  DeleteChild(C_ENTITY_ITEMS, FItemGrid.CurrentID);
end;

{ Odalar }

procedure TfrmHotelFactsheets.FillRooms(ASelectID: Integer);
var
  LItem: TJSONObject;
  LRows: TArray<TRecordRow>;
begin
  LRows := nil;
  for LItem in FRooms do
    LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, C_KEY_ROOM), [TJsonHelper.Str(LItem, C_FIELD_ROOM_NAME),
      TJsonHelper.Str(LItem, 'RoomCount'), TJsonHelper.Str(LItem, 'Area'), TJsonHelper.Str(LItem, 'MaxPax'),
      TJsonHelper.Str(LItem, 'Beds'), TJsonHelper.Str(LItem, 'ViewText'), TJsonHelper.Str(LItem, 'RoomsText')])];
  FRoomGrid.SetRows(LRows, ASelectID);
  if not FRoomPanel.Dirty then
    ShowRoom;
end;

procedure TfrmHotelFactsheets.ShowRoom;
var
  LIndex: Integer;
  LItem: TJSONObject;
  LRoomIDs: string;
begin
  LItem    := RowOf(FRooms, C_KEY_ROOM, FRoomGrid.CurrentID);
  LRoomIDs := '';
  if LItem <> nil then
    LRoomIDs := TJsonHelper.Str(LItem, C_FIELD_ROOM_IDS);
  FRoomPanel.LoadRow(LItem);
  for LIndex := 0 to clbRooms.Items.Count - 1 do
    clbRooms.Checked[LIndex] := Pos(Format(',%d,', [FHotelRoomIDs[LIndex]]), ',' + LRoomIDs + ',') > 0;
  UpdateButtons;
end;

function TfrmHotelFactsheets.CheckedRooms: string;
var
  LIndex: Integer;
begin
  Result := '';
  for LIndex := 0 to clbRooms.Items.Count - 1 do
  begin
    if clbRooms.Checked[LIndex] then
    begin
      if Result <> '' then
        Result := Result + ',';
      Result := Result + IntToStr(FHotelRoomIDs[LIndex]);
    end;
  end;
end;

procedure TfrmHotelFactsheets.clbRoomsClickCheck(Sender: TObject);
begin
  FRoomPanel.MarkDirty;
  UpdateButtons;
end;

function TfrmHotelFactsheets.RoomLeave: Boolean;
begin
  Result := not Busy and (not FRoomPanel.Dirty or TfrmMessage.Confirm(C_NO_MESSAGE, C_CONFIRM_FOCUS_NO,
    TLocalizer.Text('Factsheets.Discard', 'Discard the unsaved changes?')));
end;

procedure TfrmHotelFactsheets.RoomSelected(Sender: TObject);
begin
  ShowRoom;
end;

procedure TfrmHotelFactsheets.btnRoomNewClick(Sender: TObject);
begin
  if RoomLeave then
  begin
    FRoomGrid.ClearSelection;
    ShowRoom;
  end;
end;

procedure TfrmHotelFactsheets.btnRoomSaveClick(Sender: TObject);
var
  LBody: TJSONObject;
  LMessage: string;
begin
  if Busy then
    Exit;
  if FRoomPanel.Value(C_FIELD_ROOM_NAME) = '' then
    ShowInfo(TLocalizer.Text('Factsheets.EnterRoomName', 'Enter the room name.'))
  else if not FRoomPanel.TryValidate(LMessage) then
    ShowInfo(LMessage)
  else
  begin
    LBody := TJSONObject.Create;
    FRoomPanel.WriteTo(LBody);
    LBody.AddPair(C_FIELD_ROOM_IDS, CheckedRooms);
    SaveChild(C_ENTITY_ROOMS, C_KEY_ROOM, RowOf(FRooms, C_KEY_ROOM, FRoomGrid.CurrentID), LBody);
  end;
end;

procedure TfrmHotelFactsheets.btnRoomDeleteClick(Sender: TObject);
begin
  DeleteChild(C_ENTITY_ROOMS, FRoomGrid.CurrentID);
end;

{ Dosyalar }

procedure TfrmHotelFactsheets.FillFiles(ASelectID: Integer);
var
  LItem: TJSONObject;
  LRows: TArray<TRecordRow>;
begin
  LRows := nil;
  for LItem in FFiles do
    LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, C_KEY_FILE), [TJsonHelper.Str(LItem, C_FIELD_FILE_PATH),
      TJsonHelper.Str(LItem, C_FIELD_LANG_CODE),
      SizeText(StrToInt64Def(TJsonHelper.Str(LItem, C_FIELD_FILE_SIZE), 0)),
      TJsonHelper.LocalTimeText(TJsonHelper.Str(LItem, 'CreatedAt'))])];
  FFileGrid.SetRows(LRows, ASelectID);
  UpdateButtons;
end;

// Seçilen dosyanın dili kutuya gelir; Save yalnızca dili değiştirir.
procedure TfrmHotelFactsheets.FileSelected(Sender: TObject);
var
  LIndex: Integer;
  LItem: TJSONObject;
  LLanguage: string;
begin
  LItem := RowOf(FFiles, C_KEY_FILE, FFileGrid.CurrentID);
  if LItem <> nil then
  begin
    LLanguage := TJsonHelper.Str(LItem, C_FIELD_LANG_CODE);
    LIndex    := cmbLanguage.Items.IndexOf(LLanguage);
    if LIndex < 0 then
      LIndex := cmbLanguage.Items.Add(LLanguage);
    cmbLanguage.ItemIndex := LIndex;
  end;
  UpdateButtons;
end;

procedure TfrmHotelFactsheets.btnFileSaveClick(Sender: TObject);
var
  LBody: TJSONObject;
  LItem: TJSONObject;
begin
  LItem := RowOf(FFiles, C_KEY_FILE, FFileGrid.CurrentID);
  if Busy or (LItem = nil) then
    Exit;
  LBody := TJSONObject.Create;
  LBody.AddPair(C_FIELD_LANG_CODE, cmbLanguage.Text);
  SaveChild(C_ENTITY_FILES, C_KEY_FILE, LItem, LBody);
end;

procedure TfrmHotelFactsheets.cmbAvailableChange(Sender: TObject);
begin
  UpdateButtons;
end;

// Otelin var olan dosyası ya da başka bir factsheet'in dosyası bağlanır (tek PDF birkaç oteli anlatıyorsa).
procedure TfrmHotelFactsheets.btnLinkClick(Sender: TObject);
var
  LBody: TJSONObject;
begin
  if Busy or (cmbAvailable.ItemIndex < 0) or (cmbAvailable.ItemIndex > High(FAvailableIDs)) then
    Exit;
  LBody := TJSONObject.Create;
  LBody.AddPair(C_FIELD_FILE_ID, TJSONNumber.Create(FAvailableIDs[cmbAvailable.ItemIndex]));
  LBody.AddPair(C_FIELD_LANG_CODE, cmbLanguage.Text);
  SaveChild(C_ENTITY_FILES, C_KEY_FILE, nil, LBody);
end;

// Dosya otelin dosyalarına yüklenir (POST hotelfiles/upload), sonra factsheet'e bağlanır.
procedure TfrmHotelFactsheets.btnUploadClick(Sender: TObject);
var
  LClient: THVApiClient;
  LDialog: TOpenDialog;
  LFactsheetID: Integer;
  LFileName: string;
  LHotelID: Integer;
  LLanguage: string;
  LSelf: TfrmHotelFactsheets;
begin
  LFileName := '';
  LDialog := TOpenDialog.Create(nil);
  try
    LDialog.Filter  := 'PDF (*.pdf)|*.pdf|*.*|*.*';
    LDialog.Options := LDialog.Options + [ofFileMustExist];
    if LDialog.Execute(Handle) then
      LFileName := LDialog.FileName;
  finally
    LDialog.Free;
  end;
  if (LFileName <> '') and (TFile.GetSize(LFileName) > C_MAX_BYTES) then
  begin
    ShowInfo(TLocalizer.Text('HotelFiles.TooLarge', 'The file is larger than 30 MB.'));
    LFileName := '';
  end;
  if (LFileName = '') or Busy then
    Exit;
  LClient      := TAppContext.Client;
  LFactsheetID := FRecordID;
  LHotelID     := FHotelID;
  LLanguage    := cmbLanguage.Text;
  LSelf        := Self;
  ShowInfo(TLocalizer.Caption(C_CAP_LOADING, 'Loading...'));
  RunRequest(
    function: string
    var
      LFileID: Integer;
    begin
      LFileID := LClient.UploadHotelFile(LHotelID, ShortName(LFileName), C_FILE_DETAIL, 0,
        TFile.ReadAllBytes(LFileName));
      Result := IntToStr(LClient.EntitySave(C_ENTITY_FILES, C_NO_ID,
        Format('{"FactsheetID":%d,"FileID":%d,"LanguageCode":"%s"}', [LFactsheetID, LFileID, LLanguage])));
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.ShowInfo(AError)
      else
        LSelf.ChildSaved(C_ENTITY_FILES, C_NO_ID);
    end);
end;

// Dosya geçici klasöre (%TEMP%\HappyVerse) indirilir ve ilişkili programla açılır.
procedure TfrmHotelFactsheets.btnOpenClick(Sender: TObject);
var
  LClient: THVApiClient;
  LFileID: Integer;
  LItem: TJSONObject;
  LName: string;
  LSelf: TfrmHotelFactsheets;
begin
  LItem := RowOf(FFiles, C_KEY_FILE, FFileGrid.CurrentID);
  if Busy or (LItem = nil) then
    Exit;
  LFileID := TJsonHelper.Int(LItem, C_FIELD_FILE_ID);
  LName   := ExtractFileName(TJsonHelper.Str(LItem, C_FIELD_FILE_PATH));
  LClient := TAppContext.Client;
  LSelf   := Self;
  ShowInfo(TLocalizer.Caption(C_CAP_LOADING, 'Loading...'));
  RunRequest(
    function: string
    var
      LFolder: string;
    begin
      LFolder := TPath.Combine(TPath.GetTempPath, C_TEMP_FOLDER);
      TDirectory.CreateDirectory(LFolder);
      // Aynı adlı farklı dosyalar karışmasın diye ada dosya numarası eklenir.
      Result := TPath.Combine(LFolder, Format('%d_%s', [LFileID, LName]));
      TFile.WriteAllBytes(Result, LClient.DownloadHotelFile(LFileID));
    end,
    procedure(APath: string; AError: string)
    begin
      LSelf.ShowInfo(AError);
      if AError = '' then
        ShellExecute(LSelf.Handle, 'open', PChar(APath), nil, nil, SW_SHOWNORMAL);
    end);
end;

procedure TfrmHotelFactsheets.btnUnlinkClick(Sender: TObject);
begin
  DeleteChild(C_ENTITY_FILES, FFileGrid.CurrentID);
end;

{ Yapay zekâ önerileri }

function TfrmHotelFactsheets.IsPdfSelected: Boolean;
var
  LItem: TJSONObject;
begin
  LItem  := RowOf(FFiles, C_KEY_FILE, FFileGrid.CurrentID);
  Result := (LItem <> nil) and SameText(ExtractFileExt(TJsonHelper.Str(LItem, C_FIELD_FILE_PATH)), C_PDF_EXT);
end;

// Belge sunucudan yapay zekâ servisine gider; bu yüzden her seferinde sorulur.
procedure TfrmHotelFactsheets.btnExtractClick(Sender: TObject);
var
  LClient: THVApiClient;
  LFactsheetID: Integer;
  LFileID: Integer;
  LItem: TJSONObject;
  LSelf: TfrmHotelFactsheets;
begin
  LItem := RowOf(FFiles, C_KEY_FILE, FFileGrid.CurrentID);
  if Busy or (LItem = nil) or not TfrmMessage.Confirm(C_NO_MESSAGE, C_CONFIRM_FOCUS_NO,
    TLocalizer.Text('Factsheets.ConfirmRead', 'The document will be sent to the AI service to be read. Continue?')) then
    Exit;
  LFactsheetID := FRecordID;
  LFileID      := TJsonHelper.Int(LItem, C_FIELD_FILE_ID);
  LClient      := TAppContext.Client;
  LSelf        := Self;
  RunRequest(
    function: string
    begin
      Result := IntToStr(LClient.ExtractFactsheet(LFactsheetID, LFileID));
    end,
    procedure(AResult: string; AError: string)
    begin
      LSelf.ShowInfo(AError);
      if AError = '' then
        LSelf.LoadRecord(LFactsheetID);
    end);
end;

// Okuma sürerken durum yoklanır. Yanıt gelene kadar başka factsheet açılmışsa sonuç atılır.
procedure TfrmHotelFactsheets.tmrProposalTimer(Sender: TObject);
var
  LClient: THVApiClient;
  LFactsheetID: Integer;
  LFilterJson: string;
  LSelf: TfrmHotelFactsheets;
begin
  if Busy or FPolling or (FRecordID = C_NO_ID) then
    Exit;
  FPolling     := True;
  LFactsheetID := FRecordID;
  LFilterJson  := Format('{"Language":"%s","FactsheetID":%d}', [TLocalizer.Language, LFactsheetID]);
  LClient      := TAppContext.Client;
  LSelf        := Self;
  RunRequest(
    function: string
    begin
      Result := '{"' + C_PART_PROPOSALS + '":' + LClient.EntityList(C_ENTITY_PROPOSALS, LFilterJson) +
        ',"' + C_PART_PROP_ROWS + '":' + LClient.EntityList(C_ENTITY_PROP_ROWS, LFilterJson) + '}';
    end,
    procedure(AJson: string; AError: string)
    var
      LRoot: TJSONValue;
    begin
      LSelf.FPolling := False;
      // Hata gösterilmez: bir sonraki yoklama yeniden dener.
      if (AError = '') and (LSelf.FRecordID = LFactsheetID) then
      begin
        LRoot := TJSONObject.ParseJSONValue(AJson);
        try
          LSelf.ShowProposals(LRoot);
        finally
          LRoot.Free;
        end;
      end;
    end, True);
end;

procedure TfrmHotelFactsheets.ClearProposals;
begin
  FProposalID      := C_NO_ID;
  FProposalStatus  := C_PROPOSAL_NONE;
  FProposalVersion := 0;
  FProposalRows.Clear;
  FillProposals;
  lblProposal.Caption    := '';
  pnlSeason.Visible      := False;
  tabProposal.TabVisible := False;
  tmrProposal.Enabled    := False;
end;

// En yeni okuma listenin ilk satırıdır. Değişmemişse kullanıcının seçimi korunur.
procedure TfrmHotelFactsheets.ShowProposals(ARoot: TJSONValue);
var
  LError: string;
  LHotel: string;
  LID: Integer;
  LItems: TFactsheetItems;
  LSeason: string;
  LSeasonDiffers: Boolean;
  LStarted: Boolean;
  LStatus: Integer;
  LVersion: Int64;
begin
  LError   := '';
  LHotel   := '';
  LID      := C_NO_ID;
  LSeason  := '';
  LSeasonDiffers := False;
  LStatus  := C_PROPOSAL_NONE;
  LVersion := 0;
  LItems   := ReadItems(ARoot, C_PART_PROPOSALS);
  try
    if (LItems.Count > 0) and (TJsonHelper.Int(LItems[0], C_FIELD_STATUS) <= C_PROPOSAL_FAILED) then
    begin
      LID      := TJsonHelper.Int(LItems[0], C_KEY_PROPOSAL);
      LStatus  := TJsonHelper.Int(LItems[0], C_FIELD_STATUS);
      LVersion := StrToInt64Def(TJsonHelper.Str(LItems[0], C_FIELD_ROW_VERSION), 0);
      LError   := TJsonHelper.Str(LItems[0], 'Error');
      LHotel   := TJsonHelper.Str(LItems[0], 'DocumentHotel');
      LSeason  := TJsonHelper.Str(LItems[0], 'DocumentSeason');
      LSeasonDiffers := TJsonHelper.Int(LItems[0], 'SeasonDiffers') > 0;
    end;
  finally
    LItems.Free;
  end;
  if LID = C_NO_ID then
    ClearProposals
  else if (LID <> FProposalID) or (LStatus <> FProposalStatus) or (LVersion <> FProposalVersion) then
  begin
    LStarted         := (LID <> FProposalID) and (LStatus = C_PROPOSAL_READING);
    FProposalID      := LID;
    FProposalStatus  := LStatus;
    FProposalVersion := LVersion;
    FreeAndNil(FProposalRows);
    FProposalRows := ReadItems(ARoot, C_PART_PROP_ROWS);
    FillProposals;
    case LStatus of
      C_PROPOSAL_READING:
        lblProposal.Caption := TLocalizer.Text('Factsheets.Reading',
          'The document is being read. This can take a few minutes; you can continue working.');
      C_PROPOSAL_READY:
        begin
          lblProposal.Caption := TLocalizer.Text('Factsheets.SuggestionsReady',
            'The suggestions are ready. Check them against the document and add the ones you want.');
          if LHotel <> '' then
            lblProposal.Caption := Format('%s: %s. %s', [TLocalizer.Text('Factsheets.DocumentHotel',
              'Hotel in Document'), LHotel, lblProposal.Caption]);
        end;
    else
      lblProposal.Caption := LError;
    end;
    lblProposal.Hint       := lblProposal.Caption;
    lblProposal.ShowHint   := True;
    tabProposal.TabVisible := True;
    if LStarted then
      pgcDetails.ActivePage := tabProposal;
    ShowInfo(lblProposal.Caption);
  end;
  // Başlıktaki dönem kaydedilince öneri değişmez, uyarı değişir: her okumada yenilenir.
  pnlSeason.Visible := LSeasonDiffers and (FProposalStatus = C_PROPOSAL_READY);
  lblSeason.Caption := Format('%s %s: %s', [TLocalizer.Text('Factsheets.SeasonDiffers',
    'The document is for another season. Check the validity period of the FactSheet before adding the rows.'),
    TLocalizer.Text('Factsheets.DocumentSeason', 'Season in Document'), LSeason]);
  lblSeason.Hint      := lblSeason.Caption;
  tmrProposal.Enabled := FProposalStatus = C_PROPOSAL_READING;
  UpdateButtons;
end;

// Sunucu başlık, oda ve bölüme göre olanak sırasıyla verir; her grubun başına başlık satırı konur.
procedure TfrmHotelFactsheets.FillProposals;
var
  LGroup: string;
  LIndex: Integer;
  LKind: string;
  LLast: string;
  LRow: Integer;
  LWidth: Integer;
begin
  FProposalIndexes := nil;
  LLast  := '';
  LWidth := 0;
  clbProposal.Items.BeginUpdate;
  try
    clbProposal.Items.Clear;
    clbProposal.Canvas.Font.Assign(clbProposal.Font);
    for LIndex := 0 to FProposalRows.Count - 1 do
    begin
      LKind := TJsonHelper.Str(FProposalRows[LIndex], 'Kind');
      if LKind = C_PROP_HEADER then
        LGroup := 'FactSheet'
      else if LKind = C_PROP_ROOM then
        LGroup := TLocalizer.Caption(C_CAP_ROOMS, 'Rooms')
      else
        LGroup := SectionText(TJsonHelper.Int(FProposalRows[LIndex], C_FIELD_SECTION));
      if LGroup <> LLast then
      begin
        LRow := clbProposal.Items.Add(LGroup);
        clbProposal.Header[LRow] := True;
        FProposalIndexes := FProposalIndexes + [-1];
        LLast := LGroup;
      end;
      LRow := clbProposal.Items.Add(ProposalText(FProposalRows[LIndex]));
      clbProposal.Checked[LRow] := TJsonHelper.Int(FProposalRows[LIndex], 'Selected') > 0;
      FProposalIndexes := FProposalIndexes + [LIndex];
      LWidth := Max(LWidth, clbProposal.Canvas.TextWidth(clbProposal.Items[LRow]));
    end;
  finally
    clbProposal.Items.EndUpdate;
  end;
  clbProposal.ScrollWidth := LWidth + C_LIST_MARGIN;
  mmoProposal.Clear;
end;

// Seçili satırların RowKey listesi ("H2,R0,I4").
function TfrmHotelFactsheets.CheckedProposals: string;
var
  LIndex: Integer;
begin
  Result := '';
  for LIndex := 0 to High(FProposalIndexes) do
  begin
    if (FProposalIndexes[LIndex] >= 0) and clbProposal.Checked[LIndex] then
      Result := JoinText(Result, ',', TJsonHelper.Str(FProposalRows[FProposalIndexes[LIndex]], 'RowKey'));
  end;
end;

procedure TfrmHotelFactsheets.CheckProposals(AChecked: Boolean);
var
  LIndex: Integer;
begin
  for LIndex := 0 to High(FProposalIndexes) do
  begin
    if FProposalIndexes[LIndex] >= 0 then
      clbProposal.Checked[LIndex] := AChecked;
  end;
  UpdateButtons;
end;

procedure TfrmHotelFactsheets.btnProposalAllClick(Sender: TObject);
begin
  CheckProposals(True);
end;

procedure TfrmHotelFactsheets.btnProposalNoneClick(Sender: TObject);
begin
  CheckProposals(False);
end;

procedure TfrmHotelFactsheets.clbProposalClickCheck(Sender: TObject);
begin
  UpdateButtons;
end;

// Seçilen satırın tamamı ve belgedeki dayanağı (alıntı, sayfa).
procedure TfrmHotelFactsheets.clbProposalClick(Sender: TObject);
var
  LRow: TJSONObject;
begin
  mmoProposal.Clear;
  if (clbProposal.ItemIndex < 0) or (clbProposal.ItemIndex > High(FProposalIndexes)) or
    (FProposalIndexes[clbProposal.ItemIndex] < 0) then
    Exit;
  LRow := FProposalRows[FProposalIndexes[clbProposal.ItemIndex]];
  mmoProposal.Lines.Add(ProposalText(LRow));
  if TJsonHelper.Str(LRow, 'Quote') <> '' then
    mmoProposal.Lines.Add(TLocalizer.Text('Factsheets.Quote', 'Quote from Document') + ': ' +
      TJsonHelper.Str(LRow, 'Quote'));
  if TJsonHelper.Str(LRow, 'PageNo') <> '' then
    mmoProposal.Lines.Add(TLocalizer.Caption(C_CAP_PAGE, 'Page') + ': ' + TJsonHelper.Str(LRow, 'PageNo'));
end;

procedure TfrmHotelFactsheets.btnProposalAddClick(Sender: TObject);
var
  LBody: TJSONObject;
  LBodyJson: string;
  LClient: THVApiClient;
  LID: Integer;
  LSelf: TfrmHotelFactsheets;
begin
  if Busy or HasChanges or (CheckedProposals = '') then
    Exit;
  LBody := TJSONObject.Create;
  try
    LBody.AddPair('Rows', CheckedProposals);
    LBody.AddPair(C_FIELD_ROW_VERSION, TJSONNumber.Create(FProposalVersion));
    LBodyJson := LBody.ToJSON;
  finally
    LBody.Free;
  end;
  LID     := FProposalID;
  LClient := TAppContext.Client;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(C_ENTITY_PROPOSALS, LID, LBodyJson));
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.ShowInfo(AError)
      else
      begin
        LSelf.pgcDetails.ActivePage := LSelf.tabItems;
        LSelf.ChildSaved(C_ENTITY_PROPOSALS, C_NO_ID);
        LSelf.LoadList;
      end;
    end);
end;

procedure TfrmHotelFactsheets.btnProposalDiscardClick(Sender: TObject);
var
  LClient: THVApiClient;
  LID: Integer;
  LSelf: TfrmHotelFactsheets;
begin
  if Busy or (FProposalID = C_NO_ID) or ((FProposalStatus <> C_PROPOSAL_FAILED) and
    not TfrmMessage.Confirm(C_NO_MESSAGE, C_CONFIRM_FOCUS_NO,
    TLocalizer.Text('Factsheets.ConfirmDiscard', 'Discard the suggestions?'))) then
    Exit;
  LID     := FProposalID;
  LClient := TAppContext.Client;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      LClient.EntityDelete(C_ENTITY_PROPOSALS, LID);
      Result := '';
    end,
    procedure(AResult: string; AError: string)
    begin
      LSelf.ShowInfo(AError);
      LSelf.LoadRecord(LSelf.FRecordID);
    end);
end;

end.
