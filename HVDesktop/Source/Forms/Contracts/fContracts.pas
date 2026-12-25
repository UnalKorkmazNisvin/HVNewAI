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
  uRecordGrid,
  uStatePanel,
  uViewState;

type
  /// Sunucunun verdiği seçim listesi satırı (Sql\093 GetContractsList @View 1).
  TContractChoice = record
    Kind: string;
    ID: Integer;
    Name: string;
  end;

  TContractItems = TObjectList<TJSONObject>;

  /// Otel kontratları (form 10239 Contract Monitor ve 10240 Contract Entry; Sql\093). Üstte kontrat listesi: arama,
  /// sezon, operatör, kullanım ve durum süzgeçleri, sunucuda sayfalama. Altta seçili kontratın bilgileri: General,
  /// Revisions, Contract Sharing ve Cancellation Terms sekmeleri. Ekran yalnızca görüntüler: kontrat girişi
  /// 5. aşamaya kadar eski sistemdedir (karar 25.12.2026); sunucu da girişi 'ContractEntryOpen' ile kapalı tutar.
  /// Web karşılığı: HVWeb\src\screens\contracts. Tag = FormID.
  TfrmContracts = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    btnRefresh: TButton;
    pnlFilter: TPanel;
    edtSearch: TEdit;
    cmbSeason: TComboBox;
    cmbOperator: TComboBox;
    cmbUsage: TComboBox;
    cmbStatus: TComboBox;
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
    grdRevisions: TDrawGrid;
    mmoRemarks: TMemo;
    tabShares: TTabSheet;
    grdShares: TDrawGrid;
    tabCancellations: TTabSheet;
    grdCancellations: TDrawGrid;
    lblViewOnly: TLabel;
    tmrSearch: TTimer;
    procedure btnNextClick(Sender: TObject);
    procedure btnPreviousClick(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure edtSearchChange(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure pgcDetailsChange(Sender: TObject);
    procedure tmrSearchTimer(Sender: TObject);
  strict private
    /// Sunucudan yanıtı beklenen istek sayısı.
    FPending: Integer;
    /// Son hatalı isteğin durum paneli karşılığı.
    FErrorState: TViewState;
    FChoices: TArray<TContractChoice>;
    /// Süzgeç kutularının satırlarındaki numaralar (ilk satır 0 = hepsi).
    FSeasonIDs: TArray<Integer>;
    FOperatorIDs: TArray<Integer>;
    FUsageIDs: TArray<Integer>;
    FStatusIDs: TArray<Integer>;
    FPage: Integer;
    FTotal: Integer;
    FRecordID: Integer;
    FRevisions: TContractItems;
    FListGrid: TRecordGrid;
    FGeneralGrid: TRecordGrid;
    FRevisionGrid: TRecordGrid;
    FShareGrid: TRecordGrid;
    FCancellationGrid: TRecordGrid;
    FListState: TStatePanel;
    procedure ApplyRecord(const AJson: string);
    procedure BuildGrids;
    function CanLeave: Boolean;
    function ChoiceName(const AKind: string; AID: Integer): string;
    procedure ChoicesLoaded(const AJson: string; const AError: string);
    procedure ClearRecord;
    procedure FillFilter(ABox: TComboBox; const ATitle: string; const AKind: string; var AIDs: TArray<Integer>);
    function FilterJson: string;
    function HasFilter: Boolean;
    procedure ListLoaded(const AJson: string; const AError: string);
    procedure ListSelected(Sender: TObject);
    procedure LoadChoices;
    procedure LoadList;
    procedure LoadRecord(AID: Integer);
    function ReadItems(ARoot: TJSONValue; const AName: string): TContractItems;
    procedure RetryList(Sender: TObject);
    procedure RevisionSelected(Sender: TObject);
    procedure RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
    function SelectedID(ABox: TComboBox; const AIDs: TArray<Integer>): Integer;
    procedure SetPending(ADelta: Integer);
    procedure Setup(AFormID: Integer; const ATitle: string);
    procedure ShowCancellations(ARoot: TJSONValue);
    procedure ShowGeneral(ARecord: TJSONObject);
    procedure ShowInfo(const AText: string);
    procedure ShowRemarks;
    procedure ShowRevisions(ARoot: TJSONValue);
    procedure ShowShares(ARoot: TJSONValue);
    procedure SizeGrids;
    procedure UpdateButtons;
  strict private
    // Açık formlar: arka plandaki isteğin sonucu, form bu arada serbest kaldıysa uygulanmaz.
    class var FLive: TList<TfrmContracts>;
    class constructor CreateLive;
    class destructor DestroyLive;
    class function IsLive(AForm: TfrmContracts): Boolean; static;
  public
    /// Sayfa bu ekranda açılıyor mu: contracts tablosunun sayfaları (10239 ve 10240).
    class function Supports(const AEntity: string): Boolean; static;
    /// Ekranı AParent içine gömülü açar. Dönen formun sahibi AParent'tır; çağıran, Busy True iken formu serbest
    /// bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; AFormID: Integer; const ATitle: string): TfrmContracts; static;
    procedure AfterConstruction; override;
    destructor Destroy; override;
    /// Sunucudan yanıt bekleniyor.
    function Busy: Boolean;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows,
  System.Math,
  System.Threading,
  uApiClient,
  uAppContext,
  uAppTheme,
  uJsonHelper,
  uLocalizer,
  uNavPane,
  uShortcuts;

const
  C_ENTITY_CONTRACTS     = 'contracts';
  C_ENTITY_REVISIONS     = 'contractrevisions';
  C_ENTITY_SHARES        = 'contractshares';
  C_ENTITY_CANCELLATIONS = 'contractcancellations';
  C_KEY_CONTRACT         = 'ContractID';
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
  C_FIELD_ITEMS          = 'items';
  C_FIELD_ITEM           = 'item';
  C_FIELD_TOTAL          = 'TotalCount';
  C_FIELD_DATE_FROM      = 'DateFrom';
  C_FIELD_DATE_TO        = 'DateTo';
  C_FIELD_SALES_FROM     = 'SalesFrom';
  C_FIELD_SALES_TO       = 'SalesTo';
  C_FIELD_REVISION_NO    = 'RevisionNo';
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

function FlagText(ARow: TJSONObject; const AField: string): string;
begin
  if TJsonHelper.Int(ARow, AField) = C_FLAG_ON then
    Result := TLocalizer.Caption(C_CAP_YES, 'Yes')
  else
    Result := TLocalizer.Caption(C_CAP_NO, 'No');
end;

// 0 "belirtilmedi" demektir ve boş gösterilir.
function NumberText(ARow: TJSONObject; const AField: string): string;
begin
  Result := TJsonHelper.Str(ARow, AField);
  if Result = '0' then
    Result := '';
end;

function JoinText(const ALeft: string; const ASeparator: string; const ARight: string): string;
begin
  Result := ALeft;
  if (ALeft <> '') and (ARight <> '') then
    Result := Result + ASeparator;
  Result := Result + ARight;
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
  FRevisions.Free;
  inherited;
end;

class function TfrmContracts.Supports(const AEntity: string): Boolean;
begin
  Result := SameText(AEntity, C_ENTITY_CONTRACTS);
end;

class function TfrmContracts.CreateEmbedded(AParent: TWinControl; AFormID: Integer;
  const ATitle: string): TfrmContracts;
begin
  Result := TfrmContracts.Create(AParent);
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

function TfrmContracts.Busy: Boolean;
begin
  Result := FPending > 0;
end;

procedure TfrmContracts.Setup(AFormID: Integer; const ATitle: string);
begin
  // Tag = FormID (10239 ya da 10240): başlık bu numaradan gelir.
  Tag   := AFormID;
  FPage := C_FIRST_PAGE;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlFilter, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlDetail, C_NAV_COLOR_CONTENT);
  lblTitle.Caption         := ATitle;
  lblInfo.Font.Color       := C_NAV_COLOR_SUBTLE;
  lblCount.Font.Color      := C_NAV_COLOR_SUBTLE;
  lblViewOnly.Font.Color   := C_NAV_COLOR_SUBTLE;
  lblViewOnly.Caption      := TLocalizer.Text('Contracts.ViewOnly',
    'Contracts are still entered in the old system. This screen is view only.');
  tabRevisions.Caption     := TLocalizer.Text('Contracts.Revisions', 'Revisions');
  tabCancellations.Caption := TLocalizer.Text('Contracts.CancellationTerms', 'Cancellation Terms');
  btnPrevious.Hint         := TLocalizer.Caption(C_CAP_PREVIOUS, 'Previous');
  btnNext.Hint             := TLocalizer.Caption(C_CAP_NEXT, 'Next');
  FRevisions := TContractItems.Create(True);
  BuildGrids;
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
  FListState := TStatePanel.CreateOver(grdList, RetryList);
end;

procedure TfrmContracts.SizeGrids;
begin
  if FListGrid = nil then
    Exit;
  FListGrid.SizeColumns;
  FGeneralGrid.SizeColumns;
  FRevisionGrid.SizeColumns;
  FShareGrid.SizeColumns;
  FCancellationGrid.SizeColumns;
  if (FListState <> nil) and FListState.Visible then
    FListState.FitToHost;
end;

procedure TfrmContracts.FormResize(Sender: TObject);
begin
  SizeGrids;
end;

procedure TfrmContracts.pgcDetailsChange(Sender: TObject);
begin
  SizeGrids;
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
  LIdle: Boolean;
begin
  LIdle := not Busy;
  btnRefresh.Enabled  := LIdle;
  btnPrevious.Enabled := LIdle and (FPage > C_FIRST_PAGE);
  btnNext.Enabled     := LIdle and (FPage * C_PAGE_SIZE < FTotal);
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
        FChoices[LIndex].Kind := TJsonHelper.Str(LItems[LIndex], 'Kind');
        FChoices[LIndex].ID   := TJsonHelper.Int(LItems[LIndex], 'ID');
        FChoices[LIndex].Name := TJsonHelper.Str(LItems[LIndex], 'Name');
      end;
    finally
      LItems.Free;
    end;
  finally
    LRoot.Free;
  end;
  FillFilter(cmbSeason, TLocalizer.Caption(C_CAP_SEASON, 'Season'), C_KIND_SEASON, FSeasonIDs);
  FillFilter(cmbOperator, TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'), C_KIND_OPERATOR, FOperatorIDs);
  FillFilter(cmbUsage, TLocalizer.Caption(C_CAP_USAGE, 'Usage'), C_KIND_USAGE, FUsageIDs);
  FillFilter(cmbStatus, TLocalizer.Caption(C_CAP_STATUS, 'Status'), C_KIND_STATUS, FStatusIDs);
  LoadList;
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

// Seçim listesinde olmayan (ör. pasif) kayıt numarasıyla gösterilir.
function TfrmContracts.ChoiceName(const AKind: string; AID: Integer): string;
var
  LChoice: TContractChoice;
begin
  Result := '';
  if AID = C_NO_ID then
    Exit;
  for LChoice in FChoices do
  begin
    if (LChoice.ID = AID) and (LChoice.Kind = AKind) then
      Result := LChoice.Name;
  end;
  if Result = '' then
    Result := '#' + IntToStr(AID);
end;

{ Liste }

function TfrmContracts.HasFilter: Boolean;
begin
  Result := (Trim(edtSearch.Text) <> '') or (cmbSeason.ItemIndex > 0) or (cmbOperator.ItemIndex > 0) or
    (cmbUsage.ItemIndex > 0) or (cmbStatus.ItemIndex > 0);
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
    LItems := ReadItems(LRoot, '');
    try
      for LItem in LItems do
      begin
        FTotal := TJsonHelper.Int(LItem, C_FIELD_TOTAL);
        LRows  := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, C_KEY_CONTRACT),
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
  FListGrid.SetRows(LRows, FRecordID);
  if FListGrid.CurrentID = C_NO_ID then
    ClearRecord;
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
  FRevisions.Clear;
  lblContract.Caption  := TLocalizer.Text('Contracts.Select', 'Select a contract.');
  lblViewOnly.Visible  := False;
  pgcDetails.Visible   := False;
  mmoCountries.Text    := '';
  mmoRemarks.Text      := '';
  FGeneralGrid.SetRows(nil, C_NO_ID);
  FRevisionGrid.SetRows(nil, C_NO_ID);
  FShareGrid.SetRows(nil, C_NO_ID);
  FCancellationGrid.SetRows(nil, C_NO_ID);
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
        ',"' + C_PART_CANCELLATIONS + '":' + LClient.EntityList(C_ENTITY_CANCELLATIONS, LChildFilter) + '}';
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
      ShowRevisions(LRoot);
      ShowShares(LRoot);
      ShowCancellations(LRoot);
      pgcDetails.Visible := True;
      SizeGrids;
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
    TContractField.Create(TLocalizer.Text('Contracts.Shareable', 'Shareable'), FlagText(ARecord, 'IsShareable'))];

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
  FreeAndNil(FRevisions);
  FRevisions := ReadItems(ARoot, C_PART_REVISIONS);
  LRows := nil;
  for LItem in FRevisions do
    LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, 'RevisionID'),
      [RevisionText(TJsonHelper.Int(LItem, C_FIELD_REVISION_NO)), TJsonHelper.Str(LItem, C_FIELD_DATE_FROM),
      TJsonHelper.Str(LItem, C_FIELD_DATE_TO), TJsonHelper.Str(LItem, C_FIELD_SALES_FROM),
      TJsonHelper.Str(LItem, C_FIELD_SALES_TO), TJsonHelper.Str(LItem, C_FIELD_SIGNED),
      ChoiceName(C_KIND_STATUS, TJsonHelper.Int(LItem, 'Status')),
      ChoiceName(C_KIND_HOTEL_STATUS, TJsonHelper.Int(LItem, 'HotelStatus')), TJsonHelper.Str(LItem, 'Notes')])];
  if (LSelectID = C_NO_ID) and (Length(LRows) > 0) then
    LSelectID := LRows[0].ID;
  FRevisionGrid.SetRows(LRows, LSelectID);
  ShowRemarks;
end;

procedure TfrmContracts.RevisionSelected(Sender: TObject);
begin
  ShowRemarks;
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
    if (FRevisionGrid.CurrentID <> C_NO_ID) and (TJsonHelper.Int(LItem, 'RevisionID') = FRevisionGrid.CurrentID) then
      LText := TJsonHelper.Str(LItem, C_FIELD_REMARKS);
  end;
  mmoRemarks.Text := AdjustLineBreaks(LText);
end;

procedure TfrmContracts.ShowShares(ARoot: TJSONValue);
var
  LItem: TJSONObject;
  LItems: TContractItems;
  LRows: TArray<TRecordRow>;
begin
  LRows  := nil;
  LItems := ReadItems(ARoot, C_PART_SHARES);
  try
    for LItem in LItems do
      LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, 'ShareID'),
        [TJsonHelper.Str(LItem, C_FIELD_OPERATOR_NAME),
        ChoiceName(C_KIND_SHARING, TJsonHelper.Int(LItem, 'SharingID')), FlagText(LItem, 'IsExporting'),
        TJsonHelper.Str(LItem, C_FIELD_DATE_FROM), TJsonHelper.Str(LItem, C_FIELD_DATE_TO),
        TJsonHelper.Str(LItem, C_FIELD_SALES_FROM), TJsonHelper.Str(LItem, C_FIELD_SALES_TO),
        TJsonHelper.Str(LItem, C_FIELD_REMARKS)])];
  finally
    LItems.Free;
  end;
  FShareGrid.SetRows(LRows, C_NO_ID);
end;

procedure TfrmContracts.ShowCancellations(ARoot: TJSONValue);
var
  LItem: TJSONObject;
  LItems: TContractItems;
  LRows: TArray<TRecordRow>;
begin
  LRows  := nil;
  LItems := ReadItems(ARoot, C_PART_CANCELLATIONS);
  try
    for LItem in LItems do
      LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, 'CancellationID'),
        [TJsonHelper.Str(LItem, 'LineNo'), TJsonHelper.Str(LItem, 'DaysBefore'), TJsonHelper.Str(LItem, 'Nights')])];
  finally
    LItems.Free;
  end;
  FCancellationGrid.SetRows(LRows, C_NO_ID);
end;

end.
