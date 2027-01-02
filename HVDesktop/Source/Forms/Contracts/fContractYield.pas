unit fContractYield;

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
  Vcl.ComCtrls,
  Vcl.Grids,
  uContractTexts,
  uRecordGrid,
  uUserGrants,
  fContractAllotment;

type
  TYieldItems = TObjectList<TJSONObject>;

  TYieldErrorEvent = procedure(const AText: string) of object;

  /// Kontratın günlük kontenjanı ve satış durumu: fContracts'ın Yield Management sekmesi (form 10247; Sql\107). Üstte
  /// seçilen ayın oda x gün tablosu: bütün kontrat ya da bir operatör; gösterilen değer seçilir (kalan, kontenjan,
  /// satılan, release, minimum konaklama). Satışı kapalı gün kırmızı, odası kalmayan gün sarıdır. Altta kontratın
  /// kontenjan işlemleri satırlarıyla, yield notları (Sql\124; fContractYieldNote) ve tıklanan günün değişiklik
  /// geçmişi. İşlem buradan girilir (fContractAllotment),
  /// süresi içinde silinir; bekleyen stop sale'e otelin yanıtı da buradan yazılır. Kontrat girişi eski sistemde olduğu
  /// sürece ('ContractEntryOpen' = 0) kayıt kapalıdır. Web karşılığı: HVWeb\src\screens\contracts\ContractYield.tsx.
  TfrmContractYield = class(TForm)
    pnlTool: TPanel;
    lblOperator: TLabel;
    cmbOperator: TComboBox;
    lblShow: TLabel;
    cmbShow: TComboBox;
    btnPrevious: TButton;
    lblMonth: TLabel;
    btnNext: TButton;
    lblLegend: TLabel;
    grdDays: TDrawGrid;
    splMain: TSplitter;
    pgcBottom: TPageControl;
    tabActions: TTabSheet;
    pnlActions: TPanel;
    btnNewAction: TButton;
    btnDeleteAction: TButton;
    lblReply: TLabel;
    edtReply: TEdit;
    chkAllRows: TCheckBox;
    btnConfirm: TButton;
    btnReject: TButton;
    grdActions: TDrawGrid;
    splItems: TSplitter;
    grdItems: TDrawGrid;
    tabNotes: TTabSheet;
    pnlNotes: TPanel;
    btnNewNote: TButton;
    btnEditNote: TButton;
    btnDeleteNote: TButton;
    grdNotes: TDrawGrid;
    splNotes: TSplitter;
    mmoNote: TMemo;
    tabHistory: TTabSheet;
    lblHistory: TLabel;
    grdHistory: TDrawGrid;
    procedure btnAnswerClick(Sender: TObject);
    procedure btnDeleteActionClick(Sender: TObject);
    procedure btnDeleteNoteClick(Sender: TObject);
    procedure btnEditNoteClick(Sender: TObject);
    procedure btnNewActionClick(Sender: TObject);
    procedure btnNewNoteClick(Sender: TObject);
    procedure btnNextClick(Sender: TObject);
    procedure btnPreviousClick(Sender: TObject);
    procedure chkAllRowsClick(Sender: TObject);
    procedure cmbOperatorChange(Sender: TObject);
    procedure cmbShowChange(Sender: TObject);
    procedure FormResize(Sender: TObject);
  strict private
    FPending: Integer;
    FOnBusy: TNotifyEvent;
    FOnError: TYieldErrorEvent;
    FContractID: Integer;
    /// Ayın ilk günü.
    FMonth: TDateTime;
    /// cmbOperator satırlarındaki numaralar; ilki 0 = bütün kontrat.
    FOperatorIDs: TArray<Integer>;
    FItems: TYieldItems;
    /// Okunan işlemler ve seçili işlemin satırları.
    FActions: TYieldItems;
    FActionItems: TYieldItems;
    /// Kontratın yield notları.
    FNotes: TYieldItems;
    /// Yeni işlem penceresinin kontrata bağlı değerleri.
    FStart: TAllotmentStart;
    /// (oda, ayın günü) -> FItems'taki satır.
    FCells: TDictionary<Int64, TJSONObject>;
    /// Son istenen sorgular: yanıt geldiğinde aynı değilse atılır.
    FDaysJson: string;
    FActionsJson: string;
    FItemsJson: string;
    FNotesJson: string;
    FHistoryJson: string;
    FDayGrid: TRecordGrid;
    FActionGrid: TRecordGrid;
    FItemGrid: TRecordGrid;
    FNoteGrid: TRecordGrid;
    FHistoryGrid: TRecordGrid;
    function ActionOf(AItems: TYieldItems; const AField: string; AID: Integer): TJSONObject;
    procedure ActionSelected(Sender: TObject);
    procedure ApplyActions(const AJson: string);
    procedure ApplyDays(const AJson: string);
    procedure ApplyHistory(const AJson: string);
    procedure ApplyItems(const AJson: string);
    procedure ApplyNotes(const AJson: string);
    procedure BuildGrids;
    function CellOf(ARoomID: Integer; ADay: Integer): TJSONObject;
    function CanChange(AAction: TGrantAction): Boolean;
    procedure DayClicked(Sender: TObject);
    procedure DayColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
    procedure ItemSelected(Sender: TObject);
    procedure LoadActions;
    procedure LoadDays;
    procedure LoadItems;
    procedure LoadNotes;
    procedure MoveMonth(AStep: Integer);
    function NoteRooms(ANote: TJSONObject): string;
    procedure NoteSelected(Sender: TObject);
    class function ReadItems(const AJson: string): TYieldItems; static;
    procedure ReloadContract;
    procedure RunList(const AEntity: string; const AFilterJson: string; const ADone: TProc<string, string>);
    procedure RunSave(const AWork: TProc);
    procedure RunWork(const AWork: TFunc<string>; const ADone: TProc<string, string>);
    function SelectedNote: TJSONObject;
    function SelectedOperatorID: Integer;
    procedure SetPending(ADelta: Integer);
    procedure Setup;
    procedure ShowDays;
    procedure ShowError(const AText: string);
    procedure ShowNote;
    procedure SizeGrids;
    function StartFromSelection: TAllotmentStart;
    procedure UpdateButtons;
    function WaitingItemID: Integer;
  strict private
    // Açık formlar: arka plandaki isteğin sonucu, form bu arada serbest kaldıysa uygulanmaz.
    class var FLive: TList<TfrmContractYield>;
    class constructor CreateLive;
    class destructor DestroyLive;
    class function IsLive(AForm: TfrmContractYield): Boolean; static;
  public
    class function CreateEmbedded(AParent: TWinControl): TfrmContractYield; static;
    procedure AfterConstruction; override;
    destructor Destroy; override;
    procedure Clear;
    /// Gösterilecek kontrat (GetContractsItem kaydı); AShares kontratı kullanan operatörler (contractshares), ARooms
    /// bütün revizyonlarının odalarıdır (contractrooms). Kontratın tarihleri kayıtta yoktur, ARevisions'tan
    /// (contractrevisions) gelir. Load çağrılınca okunur.
    /// AChoices kontrat ekranının seçim listeleridir: operatörlerin grubu oradan okunur.
    procedure SetContract(ARecord: TJSONObject; ARevisions: TYieldItems; AShares: TYieldItems; ARooms: TYieldItems;
      const AChoices: TArray<TContractChoice>);
    /// Sekme açıksa (AIsVisible) ve kontrat henüz okunmadıysa okur.
    procedure Load(AIsVisible: Boolean);
    function Busy: Boolean;
    /// Bir istek başladı ya da bitti.
    property OnBusy: TNotifyEvent read FOnBusy write FOnBusy;
    property OnError: TYieldErrorEvent read FOnError write FOnError;
  end;

implementation

{$R *.dfm}

uses
  System.DateUtils,
  System.Math,
  System.Threading,
  uApiClient,
  uAppContext,
  uAppTheme,
  uDateText,
  uDesignTokens,
  uJsonHelper,
  uLocalizer,
  uNavPane,
  fContractYieldNote,
  fMessage;

const
  C_ENTITY_ALLOTMENTS   = 'allotments';
  C_ENTITY_ACTIONS      = 'allotmentactions';
  C_ENTITY_ACTION_ITEMS = 'allotmentactionitems';
  C_ENTITY_HISTORY      = 'allotmenthistory';
  C_ENTITY_NOTES        = 'yieldnotes';
  C_FORM_YIELD          = 10247;   // Yield Management
  C_NO_ID               = 0;
  C_FLAG_ON             = 1;
  // Kontenjan işlemlerinin en yenileri; sunucunun sayfa sınırı.
  C_ACTION_ROWS         = 500;
  C_CELL_FACTOR         = 100;
  C_STATUS_PUBLISHED    = 1;       // revizyonun durumu: yayında
  C_DATE_LENGTH         = 10;
  C_TIME_LENGTH         = 16;
  C_WIDTH_ROOM          = 220;
  C_WIDTH_DAY           = 34;
  C_WAITING             = 0;
  C_CONFIRMED           = 1;
  C_REJECTED            = 3;
  C_MONTH_FORMAT        = 'yyyy-mm';
  C_FIELD_ITEMS         = 'items';
  C_FIELD_ROOM_ID       = 'RoomID';
  C_FIELD_STAY_DATE     = 'StayDate';
  C_FIELD_FREE          = 'Free';
  C_FIELD_CONTRACT_FREE = 'ContractFree';
  C_FIELD_ALLOTMENT     = 'Allotment';
  C_FIELD_SOLD          = 'Sold';
  C_FIELD_RELEASE       = 'ReleaseDays';
  C_FIELD_MIN_STAY      = 'MinStay';
  C_FIELD_STOPPED       = 'IsStopped';
  C_FIELD_ACTION_ID     = 'AllotmentActionID';
  C_FIELD_QUANTITY      = 'Quantity';
  C_FIELD_OPERATOR_ID   = 'OperatorID';
  C_FIELD_ITEM_ID       = 'AllotmentActionItemID';
  C_FIELD_CONFIRMATION  = 'Confirmation';
  C_FIELD_NOTE_ID       = 'YieldNoteID';
  C_FIELD_NOTES         = 'Notes';
  C_FIELD_SOLD_DATE     = 'NewSoldDate';
  // cmbShow'un satır sırası.
  C_SHOW_FIELDS: array[0..4] of string = (C_FIELD_FREE, C_FIELD_ALLOTMENT, C_FIELD_SOLD, C_FIELD_RELEASE,
    C_FIELD_MIN_STAY);

  C_MESSAGE_CONFIRM_DELETE = 20882;   // silme onayı (fContracts ile aynı)
  C_CONFIRM_FOCUS_NO       = 2;

  C_CAP_YES          = 10002;   // Yes (Evet)
  C_CAP_NO           = 10003;   // No (Hayır)
  C_CAP_OPERATOR     = 10035;   // Tour Operator (Tur Operatörü)
  C_CAP_PREVIOUS     = 10191;   // Previous (Önceki)
  C_CAP_NEXT         = 10189;   // Next (Sonraki)
  C_CAP_NOTES        = 10243;   // Notes (Notlar)
  C_CAP_USER         = 10344;   // User (Kullanıcı)
  C_CAP_NEW          = 10612;   // New (Yeni)
  C_CAP_ROOM         = 10691;   // Room (Oda)
  C_CAP_DATE         = 10741;   // Date (Tarih)
  C_CAP_DATE_FROM    = 10747;   // Date From (Başlama Tarihi)
  C_CAP_DATE_TO      = 10748;   // Date To (Bitiş Tarihi)
  C_CAP_ACTION       = 11019;   // Action (Aksiyon)
  C_CAP_APPLICATION  = 11827;   // Application Type (Uygulama Şekli)
  C_CAP_ISSUE_DATE   = 12543;   // Issue Date (Yayın Tarihi)
  C_CAP_SHOW         = 13012;   // Show (Göster)
  C_CAP_WAITING      = 13712;   // Waiting (Beklemede)
  C_CAP_ALLOTMENT    = 13934;   // Allotment (Kontenjan)
  C_CAP_MIN_STAY     = 14207;   // Minimum Stay (Minimum Konaklama)
  C_CAP_FREE         = 14228;   // Free (Kalan)
  C_CAP_STOP_SALE    = 14229;   // Stop Sale (Satışı Durdur)
  C_CAP_RELEASE_DAYS = 14382;   // Release Days (Opsiyon Günleri)
  C_CAP_YIELD_NOTES  = 14480;   // Yield Notes (Yield Notları)
  C_CAP_REJECTED     = 14869;   // Rejected (Reddedildi)
  C_CAP_OPERATORS    = 15378;   // Operators (Operatörler)
  C_CAP_SOLD         = 15430;   // Sold (Satılan)
  C_CAP_HISTORY      = 19073;   // History (Kayıt Geçmişi)
  C_CAP_ROOMS        = 19238;   // Rooms (Odalar)
  C_CAP_CONFIRMATION = 21858;   // Confirmation (Onay)
  C_CAP_CONFIRMED    = 21931;   // Confirmed (Onaylandı)
  C_CAP_SALES_FROM   = 22339;   // Sales Starts (Satış Başlama)
  C_CAP_SALES_TO     = 22340;   // Sales Ends (Satış Bitiş)
  C_CAP_APPROVED     = 22512;   // Approved (Onaylandı)
  C_CAP_WITH_PRICES  = 22863;   // Send With Prices (Fiyatlı Gönder)
  C_CAP_SOLD_DATE    = 22923;   // New Sold Date (Yeni Satış Tarihi)
  C_CAP_CHANGED_AT   = 23742;   // Changed at (Değişiklik zamanı)

function CellKey(ARoomID: Integer; ADay: Integer): Int64;
begin
  Result := Int64(ARoomID) * C_CELL_FACTOR + ADay;
end;

// Kontratın dönemi: satıştaki revizyonların, satışta revizyon yoksa hepsinin ilk ve son günü. Tarih yoksa 0.
procedure ReadStayDates(ARevisions: TYieldItems; out AFrom: TDate; out ATo: TDate);
var
  LFrom: TDateTime;
  LHasPublished: Boolean;
  LItem: TJSONObject;
  LTo: TDateTime;
begin
  AFrom         := 0;
  ATo           := 0;
  LHasPublished := False;
  for LItem in ARevisions do
    LHasPublished := LHasPublished or (TJsonHelper.Int(LItem, 'Status') = C_STATUS_PUBLISHED);
  for LItem in ARevisions do
  begin
    if (not LHasPublished or (TJsonHelper.Int(LItem, 'Status') = C_STATUS_PUBLISHED)) and
      TryISO8601ToDate(Copy(TJsonHelper.Str(LItem, 'DateFrom'), 1, C_DATE_LENGTH), LFrom) and
      TryISO8601ToDate(Copy(TJsonHelper.Str(LItem, 'DateTo'), 1, C_DATE_LENGTH), LTo) then
    begin
      if (AFrom = 0) or (DateOf(LFrom) < AFrom) then
        AFrom := DateOf(LFrom);
      if DateOf(LTo) > ATo then
        ATo := DateOf(LTo);
    end;
  end;
end;

function DateText(AValue: TDateTime): string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd', AValue);
end;

// "2026-12-26T10:59:00" -> "2026-12-26 10:59".
function TimeText(const AText: string): string;
begin
  Result := StringReplace(Copy(AText, 1, C_TIME_LENGTH), 'T', ' ', []);
end;

// Sıfır boş gösterilir.
function CountText(ARow: TJSONObject; const AField: string): string;
begin
  Result := '';
  if TJsonHelper.Int(ARow, AField) <> 0 then
    Result := TJsonHelper.Str(ARow, AField);
end;

function ConfirmationText(AValue: Integer): string;
begin
  case AValue of
    C_WAITING:   Result := TLocalizer.Caption(C_CAP_WAITING, 'Waiting');
    C_CONFIRMED: Result := TLocalizer.Caption(C_CAP_CONFIRMED, 'Confirmed');
    C_REJECTED:  Result := TLocalizer.Caption(C_CAP_REJECTED, 'Rejected');
  else
    Result := '';
  end;
end;

function YesNo(AValue: Integer): string;
begin
  Result := TLocalizer.Caption(C_CAP_NO, 'No');
  if AValue = C_FLAG_ON then
    Result := TLocalizer.Caption(C_CAP_YES, 'Yes');
end;

function WholeContract: string;
begin
  Result := TLocalizer.Text('Contracts.WholeContract', 'Whole Contract');
end;

{ TfrmContractYield }

class constructor TfrmContractYield.CreateLive;
begin
  FLive := TList<TfrmContractYield>.Create;
end;

class destructor TfrmContractYield.DestroyLive;
begin
  FreeAndNil(FLive);
end;

class function TfrmContractYield.IsLive(AForm: TfrmContractYield): Boolean;
begin
  Result := (FLive <> nil) and FLive.Contains(AForm);
end;

procedure TfrmContractYield.AfterConstruction;
begin
  inherited;
  if FLive <> nil then
    FLive.Add(Self);
end;

destructor TfrmContractYield.Destroy;
begin
  if FLive <> nil then
    FLive.Remove(Self);
  OnResize := nil;
  FCells.Free;
  FItems.Free;
  FActions.Free;
  FActionItems.Free;
  FNotes.Free;
  inherited;
end;

class function TfrmContractYield.CreateEmbedded(AParent: TWinControl): TfrmContractYield;
begin
  Result := TfrmContractYield.Create(AParent);
  try
    Result.BorderStyle := bsNone;
    Result.Parent      := AParent;
    Result.Align       := alClient;
    Result.Setup;
    Result.Visible := True;
  except
    Result.Free;
    raise;
  end;
end;

function TfrmContractYield.Busy: Boolean;
begin
  Result := FPending > 0;
end;

procedure TfrmContractYield.Setup;
begin
  FItems       := TYieldItems.Create(True);
  FActions     := TYieldItems.Create(True);
  FActionItems := TYieldItems.Create(True);
  FNotes       := TYieldItems.Create(True);
  FCells := TDictionary<Int64, TJSONObject>.Create;
  FMonth := StartOfTheMonth(Date);
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlTool, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlActions, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlNotes, C_NAV_COLOR_CONTENT);
  btnNewAction.Caption := TLocalizer.Caption(C_CAP_NEW, 'New');
  btnNewNote.Caption   := btnNewAction.Caption;
  lblReply.Caption     := TLocalizer.Text('Contracts.HotelReply', 'Reply of the Hotel');
  chkAllRows.Caption   := TLocalizer.Text('Contracts.AllWaitingRows', 'All Waiting Rows');
  btnConfirm.Caption   := TLocalizer.Text('Contracts.ConfirmStopSale', 'Confirm');
  btnReject.Caption    := TLocalizer.Text('Contracts.RejectStopSale', 'Reject');
  btnPrevious.Hint     := TLocalizer.Caption(C_CAP_PREVIOUS, 'Previous');
  btnNext.Hint         := TLocalizer.Caption(C_CAP_NEXT, 'Next');
  lblLegend.Font.Color := C_NAV_COLOR_SUBTLE;
  lblLegend.Caption    := TLocalizer.Text('Contracts.YieldLegend',
    'red: stop sale, yellow: no rooms left, 99: free sale. Click a day for its history.');
  tabActions.Caption   := TLocalizer.Text('Contracts.AllotmentActions', 'Allotment Actions');
  tabNotes.Caption     := TLocalizer.Caption(C_CAP_YIELD_NOTES, 'Yield Notes');
  tabHistory.Caption   := TLocalizer.Caption(C_CAP_HISTORY, 'History');
  pgcBottom.ActivePage := tabActions;
  cmbShow.Items.Clear;
  cmbShow.Items.Add(TLocalizer.Caption(C_CAP_FREE, 'Free'));
  cmbShow.Items.Add(TLocalizer.Caption(C_CAP_ALLOTMENT, 'Allotment'));
  cmbShow.Items.Add(TLocalizer.Caption(C_CAP_SOLD, 'Sold'));
  cmbShow.Items.Add(TLocalizer.Caption(C_CAP_RELEASE_DAYS, 'Release Days'));
  cmbShow.Items.Add(TLocalizer.Caption(C_CAP_MIN_STAY, 'Minimum Stay'));
  cmbShow.ItemIndex := 0;
  BuildGrids;
  Clear;
end;

procedure TfrmContractYield.BuildGrids;
begin
  // Gün kolonları ShowDays'te seçilen aya göre kurulur.
  FDayGrid := TRecordGrid.CreateFor(grdDays, [TLocalizer.Caption(C_CAP_ROOM, 'Room'), ''],
    [C_WIDTH_ROOM, C_WIDTH_DAY], []);
  FDayGrid.OnCellClick := DayClicked;
  FDayGrid.OnCellColor := DayColor;
  FActionGrid := TRecordGrid.CreateFor(grdActions, [TLocalizer.Caption(C_CAP_ACTION, 'Action'),
    TLocalizer.Caption(C_CAP_DATE, 'Date'), TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'),
    TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'), TLocalizer.Caption(C_CAP_ALLOTMENT, 'Allotment'),
    TLocalizer.Caption(C_CAP_ROOMS, 'Rooms'), TLocalizer.Caption(C_CAP_OPERATORS, 'Operators'),
    TLocalizer.Caption(C_CAP_WAITING, 'Waiting'), TLocalizer.Caption(C_CAP_CONFIRMED, 'Confirmed'),
    TLocalizer.Caption(C_CAP_REJECTED, 'Rejected'), TLocalizer.Caption(C_CAP_USER, 'User'),
    TLocalizer.Caption(C_CAP_NOTES, 'Notes')], [120, 80, 85, 85, 70, 55, 75, 75, 75, 75, 110, 0], [4, 5, 6, 7, 8, 9]);
  FActionGrid.OnSelect := ActionSelected;
  FItemGrid := TRecordGrid.CreateFor(grdItems, [TLocalizer.Caption(C_CAP_ROOM, 'Room'),
    TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'), TLocalizer.Caption(C_CAP_ALLOTMENT, 'Allotment'),
    TLocalizer.Caption(C_CAP_CONFIRMATION, 'Confirmation')], [0, 100, 70, 90], [2]);
  FItemGrid.OnSelect := ItemSelected;
  FNoteGrid := TRecordGrid.CreateFor(grdNotes, [TLocalizer.Caption(C_CAP_ISSUE_DATE, 'Issue Date'),
    TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'), TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'),
    TLocalizer.Caption(C_CAP_SALES_FROM, 'Sales Starts'), TLocalizer.Caption(C_CAP_SALES_TO, 'Sales Ends'),
    TLocalizer.Caption(C_CAP_APPLICATION, 'Application Type'), TLocalizer.Caption(C_CAP_APPROVED, 'Approved'),
    TLocalizer.Caption(C_CAP_NOTES, 'Notes')], [85, 95, 85, 95, 85, 105, 80, 0], []);
  FNoteGrid.OnSelect := NoteSelected;
  FHistoryGrid := TRecordGrid.CreateFor(grdHistory, [TLocalizer.Caption(C_CAP_CHANGED_AT, 'Changed at') + ' (UTC)',
    TLocalizer.Caption(C_CAP_ACTION, 'Action'), TLocalizer.Caption(C_CAP_ALLOTMENT, 'Allotment'),
    TLocalizer.Caption(C_CAP_SOLD, 'Sold'), TLocalizer.Caption(C_CAP_RELEASE_DAYS, 'Release Days'),
    TLocalizer.Caption(C_CAP_MIN_STAY, 'Minimum Stay'), TLocalizer.Caption(C_CAP_STOP_SALE, 'Stop Sale'),
    TLocalizer.Caption(C_CAP_USER, 'User')], [170, 160, 80, 70, 110, 120, 100, 0], [2, 3, 4, 5]);
end;

procedure TfrmContractYield.SizeGrids;
begin
  if FHistoryGrid = nil then
    Exit;
  FDayGrid.SizeColumns;
  FActionGrid.SizeColumns;
  FItemGrid.SizeColumns;
  FNoteGrid.SizeColumns;
  FHistoryGrid.SizeColumns;
end;

procedure TfrmContractYield.FormResize(Sender: TObject);
begin
  SizeGrids;
end;

{ İstekler }

procedure TfrmContractYield.SetPending(ADelta: Integer);
begin
  FPending := Max(0, FPending + ADelta);
  UpdateButtons;
  if Assigned(FOnBusy) then
    FOnBusy(Self);
end;

procedure TfrmContractYield.ShowError(const AText: string);
begin
  if Assigned(FOnError) then
    FOnError(AText);
end;

// Liste arka planda okunur; sonuç (metin, hata) ana thread'de ADone'a verilir.
procedure TfrmContractYield.RunList(const AEntity: string; const AFilterJson: string;
  const ADone: TProc<string, string>);
var
  LClient: THVApiClient;
begin
  LClient := TAppContext.Client;
  RunWork(
    function: string
    begin
      Result := LClient.EntityList(AEntity, AFilterJson);
    end, ADone);
end;

procedure TfrmContractYield.RunWork(const AWork: TFunc<string>; const ADone: TProc<string, string>);
var
  LSelf: TfrmContractYield;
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
          if IsLive(LSelf) then
          begin
            LSelf.SetPending(-1);
            ADone(LResult, LError);
          end;
        end);
    end);
end;

// Yanıtın items dizisindeki nesneler. Liste kopyaların sahibidir; çağıran serbest bırakır.
class function TfrmContractYield.ReadItems(const AJson: string): TYieldItems;
var
  LIndex: Integer;
  LItems: TJSONValue;
  LRoot: TJSONValue;
begin
  Result := TYieldItems.Create(True);
  try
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
            Result.Add(TJSONObject(TJSONArray(LItems).Items[LIndex].Clone));
        end;
      end;
    finally
      LRoot.Free;
    end;
  except
    Result.Free;
    raise;
  end;
end;

{ Kontrat }

procedure TfrmContractYield.Clear;
begin
  FContractID  := C_NO_ID;
  FDaysJson    := '';
  FActionsJson := '';
  FItemsJson   := '';
  FNotesJson   := '';
  FHistoryJson := '';
  FCells.Clear;
  FItems.Clear;
  FActions.Clear;
  FActionItems.Clear;
  FNotes.Clear;
  FStart := Default(TAllotmentStart);
  ShowDays;
  FActionGrid.SetRows(nil, C_NO_ID);
  FItemGrid.SetRows(nil, C_NO_ID);
  FNoteGrid.SetRows(nil, C_NO_ID);
  FHistoryGrid.SetRows(nil, C_NO_ID);
  ShowNote;
  lblHistory.Caption := '';
  edtReply.Text      := '';
  UpdateButtons;
end;

procedure TfrmContractYield.SetContract(ARecord: TJSONObject; ARevisions: TYieldItems; AShares: TYieldItems;
  ARooms: TYieldItems; const AChoices: TArray<TContractChoice>);
var
  LContractID: Integer;
  LDateFrom: TDate;
  LDateTo: TDate;
  LItem: TJSONObject;
  LMonth: TDateTime;
  LOperatorID: Integer;
  LRoomID: Integer;
  LRoomIDs: TList<Integer>;
begin
  LContractID := TJsonHelper.Int(ARecord, 'ContractID');
  LOperatorID := C_NO_ID;
  ReadStayDates(ARevisions, LDateFrom, LDateTo);
  // Yenilemede (aynı kontrat) seçilen ay ve operatör kalır.
  LMonth := FMonth;
  if LContractID = FContractID then
    LOperatorID := SelectedOperatorID
  else
  begin
    LMonth := StartOfTheMonth(Date);
    if (LDateFrom <> 0) and (LMonth < StartOfTheMonth(LDateFrom)) then
      LMonth := StartOfTheMonth(LDateFrom)
    else if (LDateTo <> 0) and (LMonth > LDateTo) then
      LMonth := StartOfTheMonth(LDateTo);
  end;
  Clear;
  FContractID  := LContractID;
  FMonth       := LMonth;
  FStart.HotelID     := TJsonHelper.Int(ARecord, 'HotelID');
  FStart.ContractID  := LContractID;
  FStart.Title       := Format('%d | %s | %s', [LContractID, TJsonHelper.Str(ARecord, 'HotelName'),
    TJsonHelper.Str(ARecord, 'OperatorName')]);
  FStart.IsEntryOpen := TJsonHelper.Int(ARecord, 'EntryOpen') = C_FLAG_ON;
  FStart.DateFrom    := LDateFrom;
  FStart.DateTo      := LDateTo;
  // Aynı oda her revizyonda bir satırdır; kontenjan revizyona bağlı değildir.
  LRoomIDs := TList<Integer>.Create;
  try
    for LItem in ARooms do
    begin
      LRoomID := TJsonHelper.Int(LItem, C_FIELD_ROOM_ID);
      if not LRoomIDs.Contains(LRoomID) then
      begin
        LRoomIDs.Add(LRoomID);
        FStart.Rooms := FStart.Rooms + [TAllotmentChoice.Create(LRoomID, TJsonHelper.Str(LItem, 'ContractCode'),
          TJsonHelper.Str(LItem, 'RoomName'))];
      end;
    end;
  finally
    LRoomIDs.Free;
  end;
  FOperatorIDs := [C_NO_ID];
  cmbOperator.Items.BeginUpdate;
  try
    cmbOperator.Items.Clear;
    cmbOperator.Items.Add(WholeContract);
    cmbOperator.ItemIndex := 0;
    for LItem in AShares do
    begin
      FOperatorIDs := FOperatorIDs + [TJsonHelper.Int(LItem, C_FIELD_OPERATOR_ID)];
      cmbOperator.Items.Add(TJsonHelper.Str(LItem, 'OperatorName'));
      FStart.Operators := FStart.Operators + [TAllotmentChoice.Create(FOperatorIDs[High(FOperatorIDs)], '',
        TJsonHelper.Str(LItem, 'OperatorName'), OperatorGroup(AChoices, FOperatorIDs[High(FOperatorIDs)]))];
      if (LOperatorID <> C_NO_ID) and (FOperatorIDs[High(FOperatorIDs)] = LOperatorID) then
        cmbOperator.ItemIndex := High(FOperatorIDs);
    end;
  finally
    cmbOperator.Items.EndUpdate;
  end;
  ShowDays;
  UpdateButtons;
end;

procedure TfrmContractYield.Load(AIsVisible: Boolean);
begin
  if not AIsVisible then
    Exit;
  SizeGrids;
  if FContractID = C_NO_ID then
    Exit;
  if FDaysJson = '' then
    LoadDays;
  if FActionsJson = '' then
    LoadActions;
  if FNotesJson = '' then
    LoadNotes;
end;

function TfrmContractYield.SelectedOperatorID: Integer;
begin
  Result := C_NO_ID;
  if (cmbOperator.ItemIndex >= 0) and (cmbOperator.ItemIndex <= High(FOperatorIDs)) then
    Result := FOperatorIDs[cmbOperator.ItemIndex];
end;

procedure TfrmContractYield.cmbOperatorChange(Sender: TObject);
begin
  LoadDays;
end;

procedure TfrmContractYield.cmbShowChange(Sender: TObject);
begin
  ShowDays;
end;

procedure TfrmContractYield.btnPreviousClick(Sender: TObject);
begin
  MoveMonth(-1);
end;

procedure TfrmContractYield.btnNextClick(Sender: TObject);
begin
  MoveMonth(1);
end;

procedure TfrmContractYield.MoveMonth(AStep: Integer);
begin
  FMonth := IncMonth(FMonth, AStep);
  LoadDays;
end;

{ Günler }

procedure TfrmContractYield.LoadDays;
var
  LFilterJson: string;
  LSelf: TfrmContractYield;
begin
  FCells.Clear;
  FItems.Clear;
  FHistoryJson       := '';
  lblHistory.Caption := '';
  FHistoryGrid.SetRows(nil, C_NO_ID);
  ShowDays;
  if FContractID = C_NO_ID then
    Exit;
  LFilterJson := Format('{"Language":"%s","ContractID":%d,"OperatorID":%d,"DateFrom":"%s","DateTo":"%s"}',
    [TLocalizer.Language, FContractID, SelectedOperatorID, DateText(FMonth), DateText(EndOfTheMonth(FMonth))]);
  FDaysJson := LFilterJson;
  LSelf     := Self;
  RunList(C_ENTITY_ALLOTMENTS, LFilterJson,
    procedure(AJson: string; AError: string)
    begin
      // Beklerken başka ay, operatör ya da kontrat seçildiyse yanıt atılır.
      if LSelf.FDaysJson = LFilterJson then
      begin
        if AError <> '' then
          LSelf.ShowError(AError)
        else
          LSelf.ApplyDays(AJson);
      end;
    end);
end;

procedure TfrmContractYield.ApplyDays(const AJson: string);
var
  LDay: TDateTime;
  LItem: TJSONObject;
begin
  FCells.Clear;
  FreeAndNil(FItems);
  FItems := ReadItems(AJson);
  for LItem in FItems do
  begin
    if TryISO8601ToDate(Copy(TJsonHelper.Str(LItem, C_FIELD_STAY_DATE), 1, C_DATE_LENGTH), LDay) then
      FCells.AddOrSetValue(CellKey(TJsonHelper.Int(LItem, C_FIELD_ROOM_ID), DayOf(LDay)), LItem);
  end;
  ShowDays;
end;

function TfrmContractYield.CellOf(ARoomID: Integer; ADay: Integer): TJSONObject;
begin
  if not FCells.TryGetValue(CellKey(ARoomID, ADay), Result) then
    Result := nil;
end;

// Okunmuş satırları seçilen değerle oda x gün tablosuna yazar. Kolon 0 odadır, kolon N ayın N. günüdür.
procedure TfrmContractYield.ShowDays;
var
  LCell: TJSONObject;
  LCells: TArray<string>;
  LDay: Integer;
  LDayCount: Integer;
  LItem: TJSONObject;
  LRight: TRecordColumns;
  LRoomID: Integer;
  LRoomIDs: TList<Integer>;
  LRows: TArray<TRecordRow>;
  LTitles: TArray<string>;
  LWidths: TArray<Integer>;
begin
  lblMonth.Caption := FormatDateTime(C_MONTH_FORMAT, FMonth);
  LDayCount := DaysInMonth(FMonth);
  LTitles   := [TLocalizer.Caption(C_CAP_ROOM, 'Room')];
  LWidths   := [C_WIDTH_ROOM];
  LRight    := [];
  LRows     := nil;
  for LDay := 1 to LDayCount do
  begin
    LTitles := LTitles + [IntToStr(LDay)];
    LWidths := LWidths + [C_WIDTH_DAY];
    Include(LRight, LDay);
  end;
  LRoomIDs := TList<Integer>.Create;
  try
    for LItem in FItems do
    begin
      LRoomID := TJsonHelper.Int(LItem, C_FIELD_ROOM_ID);
      if not LRoomIDs.Contains(LRoomID) then
      begin
        LRoomIDs.Add(LRoomID);
        LCells := [TJsonHelper.Str(LItem, 'ContractCode') + ' | ' + TJsonHelper.Str(LItem, 'RoomName')];
        SetLength(LCells, LDayCount + 1);
        for LDay := 1 to LDayCount do
        begin
          LCell := CellOf(LRoomID, LDay);
          if LCell <> nil then
            LCells[LDay] := TJsonHelper.Str(LCell, C_SHOW_FIELDS[Max(0, cmbShow.ItemIndex)]);
        end;
        LRows := LRows + [TRecordRow.Create(LRoomID, LCells)];
      end;
    end;
  finally
    LRoomIDs.Free;
  end;
  FDayGrid.SetColumns(LTitles, LWidths, LRight);
  FDayGrid.SetRows(LRows, C_NO_ID);
end;

// Satışı kapalı gün kırmızı, kontratta ya da operatörde odası kalmayan gün sarı; tıklanan gün seçim rengindedir.
procedure TfrmContractYield.DayColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
var
  LCell: TJSONObject;
begin
  if ACol = 0 then
    Exit;
  ABack := C_NAV_COLOR_CARD;
  LCell := CellOf(AID, ACol);
  if LCell = nil then
    Exit;
  if TJsonHelper.Int(LCell, C_FIELD_STOPPED) = C_FLAG_ON then
  begin
    ABack := C_TOKEN_COLOR_STATUS_CRITICAL_BACKGROUND;
    AText := C_TOKEN_COLOR_STATUS_CRITICAL;
  end
  else if Min(TJsonHelper.Int(LCell, C_FIELD_FREE), TJsonHelper.Int(LCell, C_FIELD_CONTRACT_FREE)) <= 0 then
  begin
    ABack := C_TOKEN_COLOR_STATUS_CAUTION_BACKGROUND;
    AText := C_TOKEN_COLOR_STATUS_CAUTION;
  end;
  if (AID = FDayGrid.CurrentID) and (ACol = grdDays.Col) and (FHistoryJson <> '') then
    ABack := C_NAV_COLOR_SELECTED;
end;

{ Geçmiş }

// Tıklanan günün değişiklikleri; Geçmiş sekmesi öne gelir.
procedure TfrmContractYield.DayClicked(Sender: TObject);
var
  LCell: TJSONObject;
  LFilterJson: string;
  LSelf: TfrmContractYield;
begin
  LCell := CellOf(FDayGrid.CurrentID, grdDays.Col);
  if LCell = nil then
    Exit;
  LFilterJson := Format('{"Language":"%s","ContractID":%d,"RoomID":%d,"OperatorID":%d,"StayDate":"%s"}',
    [TLocalizer.Language, FContractID, FDayGrid.CurrentID, SelectedOperatorID,
    DateText(FMonth + grdDays.Col - 1)]);
  if LFilterJson = FHistoryJson then
    Exit;
  FHistoryJson         := LFilterJson;
  lblHistory.Caption   := DateToStr(FMonth + grdDays.Col - 1) + ' | ' + TJsonHelper.Str(LCell, 'RoomName') + ' | ' +
    cmbOperator.Text;
  pgcBottom.ActivePage := tabHistory;
  FHistoryGrid.SetRows(nil, C_NO_ID);
  grdDays.Invalidate;
  LSelf := Self;
  RunList(C_ENTITY_HISTORY, LFilterJson,
    procedure(AJson: string; AError: string)
    begin
      if LSelf.FHistoryJson = LFilterJson then
      begin
        if AError <> '' then
          LSelf.ShowError(AError)
        else
          LSelf.ApplyHistory(AJson);
      end;
    end);
end;

procedure TfrmContractYield.ApplyHistory(const AJson: string);
var
  LAction: string;
  LItem: TJSONObject;
  LItems: TYieldItems;
  LRows: TArray<TRecordRow>;
  LStopped: string;
begin
  LRows  := nil;
  LItems := ReadItems(AJson);
  try
    for LItem in LItems do
    begin
      LAction := TJsonHelper.Str(LItem, 'TypeName');
      if LAction = '' then
        LAction := CountText(LItem, C_FIELD_ACTION_ID);
      if TJsonHelper.Int(LItem, 'IsRevert') = C_FLAG_ON then
        LAction := LAction + ' (' + TLocalizer.Text('Contracts.Undone', 'undone') + ')';
      LStopped := YesNo(TJsonHelper.Int(LItem, C_FIELD_STOPPED));
      // Satırların kendi numarası yoktur; sıra numarası yeter (0 grup başlığı demektir).
      LRows := LRows + [TRecordRow.Create(Length(LRows) + 1, [TimeText(TJsonHelper.Str(LItem, 'ChangedAt')), LAction,
        TJsonHelper.Str(LItem, C_FIELD_ALLOTMENT), TJsonHelper.Str(LItem, C_FIELD_SOLD),
        TJsonHelper.Str(LItem, C_FIELD_RELEASE), TJsonHelper.Str(LItem, C_FIELD_MIN_STAY), LStopped,
        TJsonHelper.Str(LItem, 'ChangedByName')])];
    end;
  finally
    LItems.Free;
  end;
  FHistoryGrid.SetRows(LRows, C_NO_ID);
end;

{ Kontenjan işlemleri }

procedure TfrmContractYield.LoadActions;
var
  LFilterJson: string;
  LSelf: TfrmContractYield;
begin
  LFilterJson := Format('{"Language":"%s","ContractID":%d,"Page":1,"PageSize":%d}', [TLocalizer.Language, FContractID,
    C_ACTION_ROWS]);
  FActionsJson := LFilterJson;
  LSelf        := Self;
  RunList(C_ENTITY_ACTIONS, LFilterJson,
    procedure(AJson: string; AError: string)
    begin
      if LSelf.FActionsJson = LFilterJson then
      begin
        if AError <> '' then
          LSelf.ShowError(AError)
        else
          LSelf.ApplyActions(AJson);
      end;
    end);
end;

procedure TfrmContractYield.ApplyActions(const AJson: string);
var
  LFirstID: Integer;
  LID: Integer;
  LItem: TJSONObject;
  LRows: TArray<TRecordRow>;
begin
  LFirstID := C_NO_ID;
  LRows    := nil;
  FreeAndNil(FActions);
  FActions := ReadItems(AJson);
  for LItem in FActions do
  begin
    LID := TJsonHelper.Int(LItem, C_FIELD_ACTION_ID);
    if LFirstID = C_NO_ID then
      LFirstID := LID;
    LRows := LRows + [TRecordRow.Create(LID, [TJsonHelper.Str(LItem, 'TypeName'),
      TJsonHelper.Str(LItem, 'ActionDate'), TJsonHelper.Str(LItem, 'DateFrom'), TJsonHelper.Str(LItem, 'DateTo'),
      TJsonHelper.Str(LItem, C_FIELD_QUANTITY), TJsonHelper.Str(LItem, 'Rooms'), TJsonHelper.Str(LItem, 'Operators'),
      CountText(LItem, 'Waiting'), CountText(LItem, 'Confirmed'), CountText(LItem, 'Rejected'),
      TJsonHelper.Str(LItem, 'CreatedByName'), TJsonHelper.Str(LItem, 'Notes')])];
  end;
  FActionGrid.SetRows(LRows, LFirstID);
  LoadItems;
end;

procedure TfrmContractYield.ActionSelected(Sender: TObject);
begin
  LoadItems;
end;

// Seçili işlemin bu kontrattaki satırları ve otelin yanıtı.
procedure TfrmContractYield.LoadItems;
var
  LFilterJson: string;
  LSelf: TfrmContractYield;
begin
  FItemsJson := '';
  FActionItems.Clear;
  FItemGrid.SetRows(nil, C_NO_ID);
  UpdateButtons;
  if FActionGrid.CurrentID = C_NO_ID then
    Exit;
  LFilterJson := Format('{"Language":"%s","AllotmentActionID":%d,"ContractID":%d}', [TLocalizer.Language,
    FActionGrid.CurrentID, FContractID]);
  FItemsJson := LFilterJson;
  LSelf      := Self;
  RunList(C_ENTITY_ACTION_ITEMS, LFilterJson,
    procedure(AJson: string; AError: string)
    begin
      if LSelf.FItemsJson = LFilterJson then
      begin
        if AError <> '' then
          LSelf.ShowError(AError)
        else
          LSelf.ApplyItems(AJson);
      end;
    end);
end;

procedure TfrmContractYield.ApplyItems(const AJson: string);
var
  LItem: TJSONObject;
  LOperator: string;
  LRows: TArray<TRecordRow>;
begin
  LRows := nil;
  FreeAndNil(FActionItems);
  FActionItems := ReadItems(AJson);
  for LItem in FActionItems do
  begin
    LOperator := TJsonHelper.Str(LItem, 'OperatorCode');
    if TJsonHelper.Int(LItem, C_FIELD_OPERATOR_ID) = C_NO_ID then
      LOperator := WholeContract;
    LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, C_FIELD_ITEM_ID),
      [TJsonHelper.Str(LItem, 'RoomCode') + ' | ' + TJsonHelper.Str(LItem, 'RoomName'), LOperator,
      TJsonHelper.Str(LItem, C_FIELD_QUANTITY), ConfirmationText(TJsonHelper.Int(LItem, C_FIELD_CONFIRMATION))])];
  end;
  FItemGrid.SetRows(LRows, C_NO_ID);
  UpdateButtons;
end;

procedure TfrmContractYield.ItemSelected(Sender: TObject);
begin
  UpdateButtons;
end;

{ İşlem girişi }

function TfrmContractYield.ActionOf(AItems: TYieldItems; const AField: string; AID: Integer): TJSONObject;
var
  LItem: TJSONObject;
begin
  Result := nil;
  for LItem in AItems do
  begin
    if (AID <> C_NO_ID) and (TJsonHelper.Int(LItem, AField) = AID) then
      Result := LItem;
  end;
end;

function TfrmContractYield.CanChange(AAction: TGrantAction): Boolean;
begin
  Result := (FContractID <> C_NO_ID) and FStart.IsEntryOpen and not Busy and TUserGrants.Can(C_FORM_YIELD, AAction);
end;

// Yanıtlanacak satır: seçili bekleyen satır ya da "bütün bekleyenler" işaretliyse bekleyenlerin ilki; yoksa 0.
function TfrmContractYield.WaitingItemID: Integer;
var
  LID: Integer;
  LItem: TJSONObject;
begin
  Result := C_NO_ID;
  for LItem in FActionItems do
  begin
    LID := TJsonHelper.Int(LItem, C_FIELD_ITEM_ID);
    if (Result = C_NO_ID) and (TJsonHelper.Int(LItem, C_FIELD_CONFIRMATION) = C_WAITING) and
      (chkAllRows.Checked or (LID = FItemGrid.CurrentID)) then
      Result := LID;
  end;
end;

// Pencere, kontrat girişi kapalıyken de açılır (kayıt orada kapalıdır). Silme süresini sunucu söyler (CanDelete).
procedure TfrmContractYield.UpdateButtons;
var
  LAction: TJSONObject;
begin
  // Kurulum bitmeden (Setup) çağrılır.
  if FHistoryGrid = nil then
    Exit;
  LAction := ActionOf(FActions, C_FIELD_ACTION_ID, FActionGrid.CurrentID);
  btnNewAction.Enabled    := (FStart.DateFrom <> 0) and not Busy and TUserGrants.Can(C_FORM_YIELD, gaCreate);
  btnDeleteAction.Enabled := CanChange(gaDelete) and (LAction <> nil) and
    (TJsonHelper.Int(LAction, 'CanDelete') = C_FLAG_ON);
  btnConfirm.Enabled      := CanChange(gaUpdate) and (WaitingItemID <> C_NO_ID);
  btnReject.Enabled       := btnConfirm.Enabled;
  btnNewNote.Enabled      := btnNewAction.Enabled;
  btnEditNote.Enabled     := (FStart.DateFrom <> 0) and not Busy and (SelectedNote <> nil);
  btnDeleteNote.Enabled   := CanChange(gaDelete) and (SelectedNote <> nil);
end;

procedure TfrmContractYield.chkAllRowsClick(Sender: TObject);
begin
  UpdateButtons;
end;

procedure TfrmContractYield.ReloadContract;
begin
  if FContractID = C_NO_ID then
    Exit;
  LoadDays;
  LoadActions;
  LoadNotes;
end;

procedure TfrmContractYield.RunSave(const AWork: TProc);
var
  LSelf: TfrmContractYield;
begin
  LSelf := Self;
  ShowError('');
  RunWork(
    function: string
    begin
      AWork();
      Result := '';
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.ShowError(AError);
      if AError = '' then
        LSelf.edtReply.Text := '';
      // Hatada da okunur: kayıt başka bir kullanıcının işlemiyle değişmiş olabilir.
      LSelf.ReloadContract;
    end);
end;

// Yeni kayıt pencerelerinin açılış değerleri: tabloda seçili gün, oda ve operatör.
function TfrmContractYield.StartFromSelection: TAllotmentStart;
begin
  Result := FStart;
  Result.OperatorID := SelectedOperatorID;
  if (FHistoryJson <> '') and (CellOf(FDayGrid.CurrentID, grdDays.Col) <> nil) then
  begin
    Result.RoomID := FDayGrid.CurrentID;
    Result.Day    := DateOf(FMonth + grdDays.Col - 1);
  end;
end;

procedure TfrmContractYield.btnNewActionClick(Sender: TObject);
var
  LNotice: string;
begin
  if (FStart.DateFrom = 0) or Busy then
    Exit;
  if TfrmContractAllotment.Execute(StartFromSelection, LNotice) then
  begin
    ShowError(LNotice);
    pgcBottom.ActivePage := tabActions;
    ReloadContract;
  end;
end;

procedure TfrmContractYield.btnDeleteActionClick(Sender: TObject);
var
  LClient: THVApiClient;
  LID: Integer;
begin
  LID := FActionGrid.CurrentID;
  if not CanChange(gaDelete) or (LID = C_NO_ID) or not TfrmMessage.Confirm(C_MESSAGE_CONFIRM_DELETE,
    C_CONFIRM_FOCUS_NO, TLocalizer.Text('Contracts.DeleteAllotmentAction',
    'The action is deleted and its effect on the days is undone. Delete it?')) then
    Exit;
  LClient := TAppContext.Client;
  RunSave(
    procedure
    begin
      LClient.EntityDelete(C_ENTITY_ACTIONS, LID);
    end);
end;

// Otelin stop sale yanıtı. Seçili satır, ana kodu aynı operatörlerin aynı oda satırlarıyla birlikte yanıtlanır.
procedure TfrmContractYield.btnAnswerClick(Sender: TObject);
var
  LClient: THVApiClient;
  LDataJson: string;
  LID: Integer;
  LJson: TJSONObject;
  LState: Integer;
begin
  LID := WaitingItemID;
  if not CanChange(gaUpdate) or (LID = C_NO_ID) then
    Exit;
  LState := C_REJECTED;
  if Sender = btnConfirm then
    LState := C_CONFIRMED;
  LJson := TJSONObject.Create;
  try
    LJson.AddPair(C_FIELD_CONFIRMATION, TJSONNumber.Create(LState));
    LJson.AddPair('Reply', Trim(edtReply.Text));
    if chkAllRows.Checked then
    begin
      LJson.AddPair('AllItems', TJSONNumber.Create(C_FLAG_ON));
      LJson.AddPair(C_FIELD_ACTION_ID, TJSONNumber.Create(FActionGrid.CurrentID));
    end;
    LDataJson := LJson.ToJSON;
  finally
    LJson.Free;
  end;
  LClient := TAppContext.Client;
  RunSave(
    procedure
    begin
      LClient.EntitySave(C_ENTITY_ACTION_ITEMS, LID, LDataJson);
    end);
end;

{ Yield notları }

procedure TfrmContractYield.LoadNotes;
var
  LFilterJson: string;
  LSelf: TfrmContractYield;
begin
  LFilterJson := Format('{"Language":"%s","ContractID":%d}', [TLocalizer.Language, FContractID]);
  FNotesJson  := LFilterJson;
  LSelf       := Self;
  RunList(C_ENTITY_NOTES, LFilterJson,
    procedure(AJson: string; AError: string)
    begin
      if LSelf.FNotesJson = LFilterJson then
      begin
        if AError <> '' then
          LSelf.ShowError(AError)
        else
          LSelf.ApplyNotes(AJson);
      end;
    end);
end;

procedure TfrmContractYield.ApplyNotes(const AJson: string);
var
  LID: Integer;
  LItem: TJSONObject;
  LRows: TArray<TRecordRow>;
  LSelectID: Integer;
  LText: string;
begin
  LRows     := nil;
  LSelectID := C_NO_ID;
  FreeAndNil(FNotes);
  FNotes := ReadItems(AJson);
  for LItem in FNotes do
  begin
    LID := TJsonHelper.Int(LItem, C_FIELD_NOTE_ID);
    // Yenilemede seçili not kalır; yoksa ilk (en yeni) not seçilir.
    if (LSelectID = C_NO_ID) or (LID = FNoteGrid.CurrentID) then
      LSelectID := LID;
    // Metni olmayan notun konusu: yeni satış tarihi ya da fiyatlı gönderim.
    LText := StringReplace(TJsonHelper.Str(LItem, C_FIELD_NOTES), #13, '', [rfReplaceAll]);
    LText := Trim(StringReplace(LText, #10, ' ', [rfReplaceAll]));
    if (LText = '') and (TJsonHelper.Str(LItem, C_FIELD_SOLD_DATE) <> '') then
      LText := TLocalizer.Caption(C_CAP_SOLD_DATE, 'New Sold Date') + ': ' + TJsonHelper.Str(LItem, C_FIELD_SOLD_DATE)
    else if (LText = '') and (TJsonHelper.Int(LItem, 'IsPriced') = C_FLAG_ON) then
      LText := TLocalizer.Caption(C_CAP_WITH_PRICES, 'Send With Prices');
    LRows := LRows + [TRecordRow.Create(LID, [TJsonHelper.Str(LItem, 'NoteDate'), TJsonHelper.Str(LItem, 'DateFrom'),
      TJsonHelper.Str(LItem, 'DateTo'), TJsonHelper.Str(LItem, 'SalesFrom'), TJsonHelper.Str(LItem, 'SalesTo'),
      TJsonHelper.Str(LItem, 'ApplicationName'), YesNo(TJsonHelper.Int(LItem, 'Status')), LText])];
  end;
  FNoteGrid.SetRows(LRows, LSelectID);
  ShowNote;
  UpdateButtons;
end;

function TfrmContractYield.SelectedNote: TJSONObject;
begin
  Result := ActionOf(FNotes, C_FIELD_NOTE_ID, FNoteGrid.CurrentID);
end;

procedure TfrmContractYield.NoteSelected(Sender: TObject);
begin
  ShowNote;
  UpdateButtons;
end;

// Notun odaları alt alta, kodu ve adıyla. Kontrattan sonradan çıkmış odanın yalnızca kodu görünür.
function TfrmContractYield.NoteRooms(ANote: TJSONObject): string;
var
  LChoice: TAllotmentChoice;
  LCodes: TArray<string>;
  LIDs: TArray<string>;
  LIndex: Integer;
  LName: string;
begin
  // Sunucu numaraları ve kodları aynı sırada verir (Sql\124).
  LIDs   := TJsonHelper.Str(ANote, 'RoomIDs').Split([',']);
  LCodes := TJsonHelper.Str(ANote, 'Rooms').Split([', ']);
  if Length(LIDs) <> Length(LCodes) then
    Exit(TJsonHelper.Str(ANote, 'Rooms'));
  Result := '';
  for LIndex := 0 to High(LIDs) do
  begin
    LName := '';
    for LChoice in FStart.Rooms do
    begin
      if IntToStr(LChoice.ID) = LIDs[LIndex] then
        LName := ' | ' + LChoice.Name;
    end;
    Result := Result + sLineBreak + '  ' + LCodes[LIndex] + LName;
  end;
end;

// Seçili notun metni, odaları, operatörleri ve kaydedeni.
procedure TfrmContractYield.ShowNote;
var
  LNote: TJSONObject;

  procedure AddLine(ACaptionID: Integer; const ACaption: string; const AText: string);
  begin
    if AText <> '' then
      mmoNote.Lines.Add(TLocalizer.Caption(ACaptionID, ACaption) + ': ' + AText);
  end;

begin
  LNote := SelectedNote;
  mmoNote.Lines.BeginUpdate;
  try
    mmoNote.Clear;
    if LNote <> nil then
    begin
      if TJsonHelper.Str(LNote, C_FIELD_NOTES) <> '' then
        mmoNote.Lines.Add(TJsonHelper.Str(LNote, C_FIELD_NOTES) + sLineBreak);
      AddLine(C_CAP_SOLD_DATE, 'New Sold Date', TDateText.Show(TJsonHelper.Str(LNote, C_FIELD_SOLD_DATE)));
      AddLine(C_CAP_WITH_PRICES, 'Send With Prices', YesNo(TJsonHelper.Int(LNote, 'IsPriced')));
      AddLine(C_CAP_ROOMS, 'Rooms', NoteRooms(LNote));
      AddLine(C_CAP_OPERATORS, 'Operators', TJsonHelper.Str(LNote, 'Operators'));
      AddLine(C_CAP_USER, 'User', TJsonHelper.Str(LNote, 'UpdatedByName'));
      AddLine(C_CAP_CHANGED_AT, 'Changed at', TDateText.Show(TimeText(TJsonHelper.Str(LNote, 'UpdatedAt'))) +
        ' (UTC)');
      // Metnin başı görünür.
      mmoNote.SelStart := 0;
    end;
  finally
    mmoNote.Lines.EndUpdate;
  end;
end;

procedure TfrmContractYield.btnNewNoteClick(Sender: TObject);
begin
  if (FStart.DateFrom = 0) or Busy then
    Exit;
  if TfrmContractYieldNote.Execute(StartFromSelection, nil, CanChange(gaCreate)) then
  begin
    ShowError('');
    LoadNotes;
  end;
end;

// Çift tıklamada da çağrılır. Yetki yoksa ya da giriş kapalıysa pencere notu gösterir, kaydı kapalıdır.
procedure TfrmContractYield.btnEditNoteClick(Sender: TObject);
begin
  if not btnEditNote.Enabled or (SelectedNote = nil) then
    Exit;
  if TfrmContractYieldNote.Execute(FStart, SelectedNote, CanChange(gaUpdate)) then
  begin
    ShowError('');
    LoadNotes;
  end;
end;

procedure TfrmContractYield.btnDeleteNoteClick(Sender: TObject);
var
  LClient: THVApiClient;
  LID: Integer;
  LText: string;
begin
  if not CanChange(gaDelete) or (SelectedNote = nil) then
    Exit;
  LID   := FNoteGrid.CurrentID;
  LText := TLocalizer.Text('Contracts.DeleteYieldNote', 'The note is deleted. Delete it?');
  // Eskiden aktarılan bir not birden çok kontratta geçerli olabilir.
  if TJsonHelper.Int(SelectedNote, 'Contracts') > 1 then
    LText := TLocalizer.Text('Contracts.DeleteSharedYieldNote',
      'The note is also valid in other contracts and is deleted there too. Delete it?');
  if not TfrmMessage.Confirm(C_MESSAGE_CONFIRM_DELETE, C_CONFIRM_FOCUS_NO, LText) then
    Exit;
  LClient := TAppContext.Client;
  RunSave(
    procedure
    begin
      LClient.EntityDelete(C_ENTITY_NOTES, LID);
    end);
end;

end.
