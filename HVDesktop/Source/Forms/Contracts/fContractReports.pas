unit fContractReports;

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Grids,
  uContractTexts,
  uRecordGrid;

type
  /// Kontrat raporları (Sql\117 GetContractReportsList): kontratlar, aksiyonlar, opsiyon günleri ve çakışan aksiyonlar.
  /// Süzgeçler Show ile uygulanır; sonuç tabloda görünür, Excel düğmesi aynı satırları dosyaya yazar. Satırlar
  /// C_PAGE_SIZE'lık sayfalarla okunur ve en çok C_MAX_PAGES sayfadır; fazlası için süzgeç daraltılır. Durum süzgeci
  /// aksiyon raporlarında aksiyonun, diğerlerinde fiyatın durumudur; tür süzgeci yalnızca aksiyon raporlarındadır.
  TfrmContractReports = class(TForm)
    pnlFilter: TPanel;
    cmbReport: TComboBox;
    edtSearch: TEdit;
    cmbSeason: TComboBox;
    cmbOperator: TComboBox;
    cmbGroup: TComboBox;
    cmbRegion: TComboBox;
    cmbUsage: TComboBox;
    cmbStatus: TComboBox;
    cmbBoard: TComboBox;
    cmbCurrency: TComboBox;
    cmbMarket: TComboBox;
    cmbCategory: TComboBox;
    cmbSort: TComboBox;
    lblStay: TLabel;
    dtpStayFrom: TDateTimePicker;
    dtpStayTo: TDateTimePicker;
    lblSale: TLabel;
    dtpSaleFrom: TDateTimePicker;
    dtpSaleTo: TDateTimePicker;
    lblSigned: TLabel;
    dtpSignedFrom: TDateTimePicker;
    btnShow: TButton;
    btnExcel: TButton;
    grdList: TDrawGrid;
    pnlButtons: TPanel;
    lblInfo: TLabel;
    btnOpen: TButton;
    btnCancel: TButton;
    procedure btnExcelClick(Sender: TObject);
    procedure btnOpenClick(Sender: TObject);
    procedure btnShowClick(Sender: TObject);
    procedure cmbReportChange(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormResize(Sender: TObject);
  strict private
    FBusy: Boolean;
    FResultID: Integer;
    FChoices: TArray<TContractChoice>;
    /// Tablodaki rapor: 1'den başlar (Sql\117 @Report). Seçim kutusu Show'a kadar farklı olabilir.
    FReport: Integer;
    /// Tablonun satırları ve başlıkları; satırın numarası sırasıdır (1'den başlar), ilk hücresi kontrat numarasıdır.
    FRows: TArray<TRecordRow>;
    FTitles: TArray<string>;
    FReportGrid: TRecordGrid;
    procedure ChoicesLoaded(const AJson: string; const AError: string);
    procedure FillBox(ABox: TComboBox; const ATitle: string; const AKind: string);
    function FilterJson(APage: Integer): string;
    function IsActionReport(AReport: Integer): Boolean;
    procedure LoadChoices;
    procedure ReportLoaded(const APages: TArray<string>; const AError: string);
    procedure ReportSelected(Sender: TObject);
    function RowCells(AItem: TJSONObject): TArray<string>;
    function SelectedReport: Integer;
    procedure Setup(const AChoices: TArray<TContractChoice>);
    procedure SetReportColumns;
    procedure StartReport;
    procedure UpdateState;
  public
    destructor Destroy; override;
    /// AChoices: kontrat ekranının seçim listeleri. Kullanıcı bir satırın kontratını açmak isterse numarasını,
    /// istemezse 0 döndürür.
    class function Execute(const AChoices: TArray<TContractChoice>): Integer; static;
  end;

implementation

{$R *.dfm}

uses
  System.Generics.Collections,
  System.Math,
  System.Threading,
  uApiClient,
  uAppContext,
  uAppTheme,
  uClientLog,
  uJsonHelper,
  uListExport,
  uLocalizer,
  uNavPane;

const
  C_ENTITY_REPORTS   = 'contractreports';
  C_FIELD_ITEMS      = 'items';
  C_FIELD_TOTAL      = 'total';     // yanıtın satır sayısı; TotalCount kolonu satırlara yazılmaz (sunucu)
  C_FLAG_ON          = 1;
  C_NO_ID            = 0;
  C_PAGE_SIZE        = 5000;    // sunucunun üst sınırı
  C_MAX_PAGES        = 4;
  C_FORMAT_JSON      = 'yyyy"-"mm"-"dd';
  C_SORT_OPERATOR    = 'OPERATOR';
  C_PREFIX_OTHER     = 'Other';
  C_STATUS_PUBLISHED = 1;       // fiyatta yayında, aksiyonda onaylı
  // Sql\117 @Report
  C_REPORT_CHOICES   = 0;
  C_REPORT_CONTRACTS = 1;
  C_REPORT_ACTIONS   = 2;
  C_REPORT_RELEASES  = 3;
  C_REPORT_CONFLICTS = 4;
  // Seçim listelerinin türleri
  C_KIND_SEASON          = 'Season';
  C_KIND_OPERATOR        = 'Operator';
  C_KIND_GROUP           = 'HotelGroup';
  C_KIND_REGION          = 'Region';
  C_KIND_USAGE           = 'Usage';
  C_KIND_BOARD           = 'Board';
  C_KIND_CURRENCY        = 'Currency';
  C_KIND_MARKET          = 'Market';
  C_KIND_STATUS          = 'Status';
  C_KIND_HOTEL_STATUS    = 'HotelStatus';
  C_KIND_APPLICATION     = 'Application';
  C_KIND_PAYMENT         = 'Payment';
  C_KIND_PERIOD_CHANGE   = 'PeriodChange';
  C_KIND_CATEGORY        = 'ActionCategory';
  C_KIND_ACTION_STATUS   = 'ActionStatus';
  C_KIND_ACTION_APPLIED  = 'ActionApplication';
  C_KIND_ACTION_AFFECT   = 'ActionAffecting';

  C_CAP_TITLE            = 19384;   // Contract Reports (Kontrat Raporları)
  C_CAP_CONTRACTS        = 13811;   // Contracts (Kontratlar)
  C_CAP_ACTIONS          = 14330;   // Actions (Aksiyonlar)
  C_CAP_RELEASE_DAYS     = 14382;   // Release Days (Opsiyon Günleri)
  C_CAP_CONFLICTS        = 23352;   // Conflicting Promos (Çakışan İndirimler)
  C_CAP_SHOW             = 13012;   // Show (Göster)
  C_CAP_EXCEL            = 12974;   // Excel
  C_CAP_ALL              = 10155;   // All (Hepsi)
  C_CAP_YES              = 10002;   // Yes (Evet)
  C_CAP_NO               = 10003;   // No (Hayır)
  C_CAP_SEARCH           = 10193;   // Search (Bul)
  C_CAP_LOADING          = 23713;   // Loading...
  C_CAP_CONTRACT_NO      = 11898;   // Contract # (Kontrat No)
  C_CAP_REVISION_NO      = 23076;   // Revision No (Revizyon No)
  C_CAP_HOTEL_CODE       = 16353;   // Hotel Code (Otel Kodu)
  C_CAP_HOTEL            = 10740;   // Hotel (Otel)
  C_CAP_HOTEL_GROUP      = 22206;   // Hotel Group (Otel Grubu)
  C_CAP_REGION           = 10538;   // Region (Bölge)
  C_CAP_OPERATOR         = 10035;   // Tour Operator (Tur Operatörü)
  C_CAP_SEASON           = 11934;   // Season (Sezon)
  C_CAP_BOARD            = 10672;   // Board (Pansiyon Tipi)
  C_CAP_CURRENCY         = 11890;   // Currency (Döviz)
  C_CAP_MARKET           = 10549;   // Market (Pazar)
  C_CAP_USAGE            = 11352;   // Usage (Kullanım)
  C_CAP_DATE_FROM        = 10747;   // Date From (Başlama Tarihi)
  C_CAP_DATE_TO          = 10748;   // Date To (Bitiş Tarihi)
  C_CAP_SALES_FROM       = 22320;   // Sales Start Date (Satış Başlama)
  C_CAP_SALES_TO         = 22321;   // Sales End Date (Satış Bitiş)
  C_CAP_SIGNED_DATE      = 22224;   // Signed Date (İmzalanma Tarihi)
  C_CAP_STATUS           = 10306;   // Status (Durum)
  C_CAP_HOTEL_STATUS     = 21930;   // Contract Hotel Status (Kontrat Otel Durumu)
  C_CAP_APPLICATION      = 12054;   // Application (Uygulama)
  C_CAP_PAYMENT          = 12397;   // Payment (Ödeme)
  C_CAP_DIRECT_PAYMENT   = 12713;   // Direct Payment (Direkt Ödeme)
  C_CAP_BUYING_CONTRACT  = 13716;   // Buying Contract (Alış Kontratı)
  C_CAP_SHARED_OPERATORS = 22231;   // Shared Operators (Paylaşılan Operatörler)
  C_CAP_COUNTRIES        = 20518;   // Countries (Ülkeler)
  C_CAP_CATEGORY         = 11923;   // Category (Kategori)
  C_CAP_AFFECT           = 14557;   // Affect to Rate (Fiyat Etkileme)
  C_CAP_AMOUNT           = 12105;   // Amount (Tutar)
  C_CAP_CONDITION        = 23925;   // Condition (Koşul)
  C_CAP_CALC_ORDER       = 14007;   // Calculation Order (Hesaplama Sırası)
  C_CAP_PAYMENT_RATE     = 10939;   // Payment Rate (Ödeme Oranı)
  C_CAP_PAYMENT_DATE     = 12077;   // Payment Date (Ödeme Tarihi)
  C_CAP_BUYING           = 12386;   // Buying (Alış)
  C_CAP_SELLING          = 12387;   // Selling (Satış)
  C_CAP_NOTES            = 10243;   // Notes (Notlar)
  C_CAP_CODE             = 10615;   // Code (Kodu)
  C_CAP_DAYS             = 15014;   // Days (Gün Sayısı)
  C_CAP_MIN_STAY         = 14207;   // Minimum Stay (Minimum Konaklama)
  C_CAP_PERIOD_CHANGE    = 14311;   // Pricing on Season Change (Sezon Değişiminde Fiyatlandırma)
  C_CAP_OVERLAPPING      = 23333;   // Overlapping (Çakıştırılabilir)

type
  /// Raporun bir kolonu: başlığı, genişliği (0: kalan yer) ve sağa yaslı olup olmadığı.
  TReportColumn = record
    Title: string;
    Width: Integer;
    IsRight: Boolean;
    constructor Create(ACaptionID: Integer; const AText: string; AWidth: Integer; AIsRight: Boolean = False);
  end;

constructor TReportColumn.Create(ACaptionID: Integer; const AText: string; AWidth: Integer; AIsRight: Boolean);
begin
  Title   := TLocalizer.Caption(ACaptionID, AText);
  Width   := AWidth;
  IsRight := AIsRight;
end;

function YesNo(AItem: TJSONObject; const AField: string): string;
begin
  if TJsonHelper.Int(AItem, AField) = C_FLAG_ON then
    Result := TLocalizer.Caption(C_CAP_YES, 'Yes')
  else
    Result := TLocalizer.Caption(C_CAP_NO, 'No');
end;

// Kontratın ve satırın tarihleri; APrefix çakışma raporunda ikinci aksiyonun alanlarıdır.
function DateCells(AItem: TJSONObject; const APrefix: string = ''): TArray<string>;
begin
  Result := [TJsonHelper.Str(AItem, APrefix + 'DateFrom'), TJsonHelper.Str(AItem, APrefix + 'DateTo'),
    TJsonHelper.Str(AItem, APrefix + 'SalesFrom'), TJsonHelper.Str(AItem, APrefix + 'SalesTo')];
end;

function DateColumns: TArray<TReportColumn>;
begin
  Result := [TReportColumn.Create(C_CAP_DATE_FROM, 'Date From', 90),
    TReportColumn.Create(C_CAP_DATE_TO, 'Date To', 90),
    TReportColumn.Create(C_CAP_SALES_FROM, 'Sales Start Date', 95),
    TReportColumn.Create(C_CAP_SALES_TO, 'Sales End Date', 95)];
end;

// Her raporun başındaki kontrat kolonları; sırası RowCells ile aynıdır.
function ContractColumns: TArray<TReportColumn>;
begin
  Result := [TReportColumn.Create(C_CAP_CONTRACT_NO, 'Contract #', 80, True),
    TReportColumn.Create(C_CAP_HOTEL_CODE, 'Hotel Code', 85),
    TReportColumn.Create(C_CAP_HOTEL, 'Hotel', 240),
    TReportColumn.Create(C_CAP_HOTEL_GROUP, 'Hotel Group', 170),
    TReportColumn.Create(C_CAP_REGION, 'Region', 90),
    TReportColumn.Create(C_CAP_OPERATOR, 'Tour Operator', 100),
    TReportColumn.Create(C_CAP_SEASON, 'Season', 65),
    TReportColumn.Create(C_CAP_BOARD, 'Board', 80),
    TReportColumn.Create(C_CAP_CURRENCY, 'Currency', 60),
    TReportColumn.Create(C_CAP_MARKET, 'Market', 60),
    TReportColumn.Create(C_CAP_USAGE, 'Usage', 70)];
end;

function ReportColumns(AReport: Integer): TArray<TReportColumn>;
begin
  Result := ContractColumns;
  case AReport of
    C_REPORT_CONTRACTS:
      Result := Result + [TReportColumn.Create(C_CAP_REVISION_NO, 'Revision No', 90, True)] + DateColumns +
        [TReportColumn.Create(C_CAP_SIGNED_DATE, 'Signed Date', 105),
        TReportColumn.Create(C_CAP_STATUS, 'Status', 90),
        TReportColumn.Create(C_CAP_HOTEL_STATUS, 'Contract Hotel Status', 140),
        TReportColumn.Create(C_CAP_APPLICATION, 'Application', 130),
        TReportColumn.Create(C_CAP_PAYMENT, 'Payment', 130),
        TReportColumn.Create(C_CAP_DIRECT_PAYMENT, 'Direct Payment', 100),
        TReportColumn.Create(C_CAP_BUYING_CONTRACT, 'Buying Contract', 105, True),
        TReportColumn.Create(C_CAP_SHARED_OPERATORS, 'Shared Operators', 220),
        TReportColumn.Create(C_CAP_COUNTRIES, 'Countries', 220)];
    C_REPORT_ACTIONS:
      Result := Result + [TReportColumn.Create(C_CAP_CATEGORY, 'Category', 130),
        TReportColumn.Create(C_CAP_STATUS, 'Status', 90)] + DateColumns +
        [TReportColumn.Create(C_CAP_APPLICATION, 'Application', 130),
        TReportColumn.Create(C_CAP_AFFECT, 'Affect to Rate', 170),
        TReportColumn.Create(C_CAP_AMOUNT, 'Amount', 100, True),
        TReportColumn.Create(C_CAP_CONDITION, 'Condition', 190),
        TReportColumn.Create(C_CAP_CALC_ORDER, 'Calculation Order', 110, True),
        TReportColumn.Create(C_CAP_SIGNED_DATE, 'Signed Date', 105),
        TReportColumn.Create(C_CAP_PAYMENT_RATE, 'Payment Rate', 95, True),
        TReportColumn.Create(C_CAP_PAYMENT_DATE, 'Payment Date', 95),
        TReportColumn.Create(C_CAP_BUYING, 'Buying', 200),
        TReportColumn.Create(C_CAP_SELLING, 'Selling', 200),
        TReportColumn.Create(C_CAP_NOTES, 'Notes', 240)];
    C_REPORT_RELEASES:
      Result := Result + [TReportColumn.Create(C_CAP_REVISION_NO, 'Revision No', 90, True),
        TReportColumn.Create(C_CAP_STATUS, 'Status', 90),
        TReportColumn.Create(C_CAP_CODE, 'Code', 55)] + DateColumns +
        [TReportColumn.Create(C_CAP_DAYS, 'Days', 85, True),
        TReportColumn.Create(C_CAP_RELEASE_DAYS, 'Release Days', 105, True),
        TReportColumn.Create(C_CAP_MIN_STAY, 'Minimum Stay', 130, True),
        TReportColumn.Create(C_CAP_PERIOD_CHANGE, 'Pricing on Season Change', 200),
        TReportColumn.Create(C_CAP_SIGNED_DATE, 'Signed Date', 105)];
    C_REPORT_CONFLICTS:
      begin
        Result := Result + [TReportColumn.Create(C_CAP_CATEGORY, 'Category', 130),
          TReportColumn.Create(C_CAP_AMOUNT, 'Amount', 100, True),
          TReportColumn.Create(C_CAP_STATUS, 'Status', 90)] + DateColumns +
          [TReportColumn.Create(C_CAP_CATEGORY, 'Category', 130),
          TReportColumn.Create(C_CAP_AMOUNT, 'Amount', 100, True),
          TReportColumn.Create(C_CAP_STATUS, 'Status', 90)] + DateColumns +
          [TReportColumn.Create(C_CAP_BUYING, 'Buying', 60),
          TReportColumn.Create(C_CAP_SELLING, 'Selling', 60),
          TReportColumn.Create(C_CAP_OVERLAPPING, 'Overlapping', 110)];
        // İkinci aksiyonun türü, çiftin diğer ucu olduğunu söyler.
        Result[Length(ContractColumns) + 3 + Length(DateColumns)].Title :=
          TLocalizer.Text('Contracts.ConflictsWith', 'Conflicts With');
      end;
  end;
end;

{ TfrmContractReports }

class function TfrmContractReports.Execute(const AChoices: TArray<TContractChoice>): Integer;
var
  LForm: TfrmContractReports;
begin
  LForm := TfrmContractReports.Create(Application);
  try
    LForm.Setup(AChoices);
    if LForm.ShowModal = mrOk then
      Result := LForm.FResultID
    else
      Result := C_NO_ID;
  finally
    LForm.Free;
  end;
end;

destructor TfrmContractReports.Destroy;
begin
  OnResize := nil;
  inherited;
end;

procedure TfrmContractReports.Setup(const AChoices: TArray<TContractChoice>);
begin
  FChoices := AChoices;
  FReport  := C_REPORT_CONTRACTS;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlFilter, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlButtons, C_NAV_COLOR_CONTENT);
  Caption            := TLocalizer.Caption(C_CAP_TITLE, 'Contract Reports');
  lblStay.Caption    := TLocalizer.Text('Contracts.StayBetween', 'Stay Between');
  lblSale.Caption    := TLocalizer.Text('Contracts.SaleBetween', 'Sale Between');
  lblSigned.Caption  := TLocalizer.Text('Contracts.SignedSince', 'Signed Since');
  btnShow.Caption    := TLocalizer.Caption(C_CAP_SHOW, 'Show');
  btnExcel.Caption   := TLocalizer.Caption(C_CAP_EXCEL, 'Excel');
  btnOpen.Caption    := TLocalizer.Text('Contracts.OpenContract', 'Open Contract');
  edtSearch.TextHint := TLocalizer.Caption(C_CAP_SEARCH, 'Search');
  lblInfo.Font.Color := C_NAV_COLOR_SUBTLE;
  // Kutunun sırası Sql\117 @Report numarasıdır (1'den başlar).
  cmbReport.Items.Add(TLocalizer.Caption(C_CAP_CONTRACTS, 'Contracts'));
  cmbReport.Items.Add(TLocalizer.Caption(C_CAP_ACTIONS, 'Actions'));
  cmbReport.Items.Add(TLocalizer.Caption(C_CAP_RELEASE_DAYS, 'Release Days'));
  cmbReport.Items.Add(TLocalizer.Caption(C_CAP_CONFLICTS, 'Conflicting Promos'));
  cmbReport.ItemIndex := 0;
  cmbSort.Items.Add(TLocalizer.Text('Contracts.SortBy', 'Sort By') + ': ' + TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'));
  cmbSort.Items.Add(TLocalizer.Text('Contracts.SortBy', 'Sort By') + ': ' +
    TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'));
  cmbSort.ItemIndex     := 0;
  dtpStayFrom.Date      := Date;
  dtpStayTo.Date        := Date;
  dtpSaleFrom.Date      := Date;
  dtpSaleTo.Date        := Date;
  dtpSignedFrom.Date    := Date;
  dtpStayFrom.Checked   := True;
  dtpStayTo.Checked     := False;
  dtpSaleFrom.Checked   := False;
  dtpSaleTo.Checked     := False;
  dtpSignedFrom.Checked := False;
  FReportGrid := TRecordGrid.CreateFor(grdList, [TLocalizer.Caption(C_CAP_CONTRACT_NO, 'Contract #')], [0], []);
  FReportGrid.OnSelect := ReportSelected;
  SetReportColumns;
  FillBox(cmbSeason, TLocalizer.Caption(C_CAP_SEASON, 'Season'), C_KIND_SEASON);
  FillBox(cmbOperator, TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'), C_KIND_OPERATOR);
  FillBox(cmbUsage, TLocalizer.Caption(C_CAP_USAGE, 'Usage'), C_KIND_USAGE);
  FillBox(cmbBoard, TLocalizer.Caption(C_CAP_BOARD, 'Board'), C_KIND_BOARD);
  FillBox(cmbCurrency, TLocalizer.Caption(C_CAP_CURRENCY, 'Currency'), C_KIND_CURRENCY);
  FillBox(cmbMarket, TLocalizer.Caption(C_CAP_MARKET, 'Market'), C_KIND_MARKET);
  FillBox(cmbCategory, TLocalizer.Caption(C_CAP_CATEGORY, 'Category'), C_KIND_CATEGORY);
  FillBox(cmbGroup, TLocalizer.Caption(C_CAP_HOTEL_GROUP, 'Hotel Group'), C_KIND_GROUP);
  FillBox(cmbRegion, TLocalizer.Caption(C_CAP_REGION, 'Region'), C_KIND_REGION);
  cmbReportChange(cmbReport);
  LoadChoices;
end;

function TfrmContractReports.IsActionReport(AReport: Integer): Boolean;
begin
  Result := AReport in [C_REPORT_ACTIONS, C_REPORT_CONFLICTS];
end;

function TfrmContractReports.SelectedReport: Integer;
begin
  Result := Max(0, cmbReport.ItemIndex) + 1;
end;

procedure TfrmContractReports.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Yanıt pencereye döneceği için istek sürerken pencere kapatılmaz.
  CanClose := not FBusy;
end;

procedure TfrmContractReports.FormResize(Sender: TObject);
begin
  if FReportGrid <> nil then
    FReportGrid.SizeColumns;
end;

procedure TfrmContractReports.UpdateState;
begin
  btnShow.Enabled     := not FBusy;
  btnExcel.Enabled    := not FBusy and (Length(FRows) > 0);
  btnOpen.Enabled     := not FBusy and (FReportGrid.CurrentID <> C_NO_ID);
  btnCancel.Enabled   := not FBusy;
  cmbCategory.Enabled := IsActionReport(SelectedReport);
end;

procedure TfrmContractReports.ReportSelected(Sender: TObject);
begin
  UpdateState;
end;

{ Süzgeçler }

// İlk satır "Season: All" gibi süzgecin adını da söyler; satırın nesnesi numarasıdır.
procedure TfrmContractReports.FillBox(ABox: TComboBox; const ATitle: string; const AKind: string);
var
  LChoice: TContractChoice;
begin
  ABox.Items.BeginUpdate;
  try
    ABox.Items.Clear;
    ABox.Items.AddObject(ATitle + ': ' + TLocalizer.Caption(C_CAP_ALL, 'All'), nil);
    for LChoice in FChoices do
    begin
      if LChoice.Kind = AKind then
        ABox.Items.AddObject(LChoice.Name, TObject(NativeInt(LChoice.ID)));
    end;
  finally
    ABox.Items.EndUpdate;
  end;
  ABox.ItemIndex := 0;
end;

function SelectedID(ABox: TComboBox): Integer;
begin
  Result := C_NO_ID;
  if ABox.ItemIndex > 0 then
    Result := Integer(NativeInt(ABox.Items.Objects[ABox.ItemIndex]));
end;

procedure TfrmContractReports.cmbReportChange(Sender: TObject);
var
  LKind: string;
begin
  LKind := C_KIND_STATUS;
  if IsActionReport(SelectedReport) then
    LKind := C_KIND_ACTION_STATUS
  else
    cmbCategory.ItemIndex := 0;
  FillBox(cmbStatus, TLocalizer.Caption(C_CAP_STATUS, 'Status'), LKind);
  // Yayındaki fiyatlar ve onaylı aksiyonlar önerilir.
  cmbStatus.ItemIndex := Max(0, cmbStatus.Items.IndexOfObject(TObject(NativeInt(C_STATUS_PUBLISHED))));
  UpdateState;
end;

function TfrmContractReports.FilterJson(APage: Integer): string;
var
  LFilter: TJSONObject;

  procedure AddID(const AName: string; ABox: TComboBox);
  begin
    LFilter.AddPair(AName, TJSONNumber.Create(SelectedID(ABox)));
  end;

  procedure AddDate(const AName: string; APicker: TDateTimePicker);
  begin
    if APicker.Checked then
      LFilter.AddPair(AName, FormatDateTime(C_FORMAT_JSON, APicker.Date));
  end;

begin
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair('Language', TLocalizer.Language);
    LFilter.AddPair('Report', TJSONNumber.Create(SelectedReport));
    LFilter.AddPair('Search', Trim(edtSearch.Text));
    AddID('SeasonID', cmbSeason);
    AddID('OperatorID', cmbOperator);
    AddID('HotelGroupID', cmbGroup);
    AddID('RegionID', cmbRegion);
    AddID('UsageID', cmbUsage);
    AddID('Status', cmbStatus);
    AddID('BoardID', cmbBoard);
    AddID('CurrencyID', cmbCurrency);
    AddID('MarketID', cmbMarket);
    AddID('CategoryID', cmbCategory);
    AddDate('StayFrom', dtpStayFrom);
    AddDate('StayTo', dtpStayTo);
    AddDate('SaleFrom', dtpSaleFrom);
    AddDate('SaleTo', dtpSaleTo);
    AddDate('SignedFrom', dtpSignedFrom);
    if cmbSort.ItemIndex = 1 then
      LFilter.AddPair('SortBy', C_SORT_OPERATOR);
    LFilter.AddPair('Page', TJSONNumber.Create(APage));
    LFilter.AddPair('PageSize', TJSONNumber.Create(C_PAGE_SIZE));
    Result := LFilter.ToJSON;
  finally
    LFilter.Free;
  end;
end;

procedure TfrmContractReports.LoadChoices;
var
  LClient: THVApiClient;
  LFilterJson: string;
  LSelf: TfrmContractReports;
begin
  LFilterJson := Format('{"Language":"%s","Report":%d}', [TLocalizer.Language, C_REPORT_CHOICES]);
  LClient     := TAppContext.Client;
  LSelf       := Self;
  FBusy       := True;
  lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  UpdateState;
  TTask.Run(
    procedure
    var
      LError: string;
      LResult: string;
    begin
      LError  := '';
      LResult := '';
      try
        LResult := LClient.EntityList(C_ENTITY_REPORTS, LFilterJson);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          LSelf.ChoicesLoaded(LResult, LError);
        end);
    end);
end;

// Otel grupları ve bölgeler kontrat ekranının seçim listelerine eklenir.
procedure TfrmContractReports.ChoicesLoaded(const AJson: string; const AError: string);
var
  LChoice: TContractChoice;
  LItem: TJSONValue;
  LItems: TJSONValue;
  LRoot: TJSONValue;
begin
  FBusy           := False;
  lblInfo.Caption := AError;
  if AError = '' then
  begin
    LRoot := TJSONObject.ParseJSONValue(AJson);
    try
      LItems := nil;
      if LRoot is TJSONObject then
        LItems := TJsonHelper.Find(TJSONObject(LRoot), C_FIELD_ITEMS);
      if LItems is TJSONArray then
      begin
        for LItem in TJSONArray(LItems) do
        begin
          LChoice.Kind := TJsonHelper.Str(TJSONObject(LItem), 'Kind');
          LChoice.ID   := TJsonHelper.Int(TJSONObject(LItem), 'ID');
          LChoice.Name := TJsonHelper.Str(TJSONObject(LItem), 'Name');
          FChoices     := FChoices + [LChoice];
        end;
      end;
    finally
      LRoot.Free;
    end;
    FillBox(cmbGroup, TLocalizer.Caption(C_CAP_HOTEL_GROUP, 'Hotel Group'), C_KIND_GROUP);
    FillBox(cmbRegion, TLocalizer.Caption(C_CAP_REGION, 'Region'), C_KIND_REGION);
  end;
  UpdateState;
end;

{ Rapor }

// Sayfa dolu değilse son sayfadır; sayfanın satır sayısı.
function PageRows(const AJson: string): Integer;
var
  LItems: TJSONValue;
  LRoot: TJSONValue;
begin
  Result := 0;
  LRoot  := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := nil;
    if LRoot is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LRoot), C_FIELD_ITEMS);
    if LItems is TJSONArray then
      Result := TJSONArray(LItems).Count;
  finally
    LRoot.Free;
  end;
end;

procedure TfrmContractReports.btnShowClick(Sender: TObject);
begin
  if not FBusy then
    StartReport;
end;

procedure TfrmContractReports.StartReport;
var
  LClient: THVApiClient;
  LFilters: TArray<string>;
  LPage: Integer;
  LSelf: TfrmContractReports;
begin
  SetLength(LFilters, C_MAX_PAGES);
  for LPage := 0 to High(LFilters) do
    LFilters[LPage] := FilterJson(LPage + 1);
  LClient := TAppContext.Client;
  LSelf   := Self;
  FReport := SelectedReport;
  FBusy   := True;
  FRows   := nil;
  SetReportColumns;
  lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  UpdateState;
  TTask.Run(
    procedure
    var
      LError: string;
      LIndex: Integer;
      LPages: TArray<string>;
    begin
      LError := '';
      LPages := nil;
      LIndex := 0;
      try
        repeat
          LPages := LPages + [LClient.EntityList(C_ENTITY_REPORTS, LFilters[LIndex])];
          Inc(LIndex);
        until (LIndex > High(LFilters)) or (PageRows(LPages[LIndex - 1]) < C_PAGE_SIZE);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          LSelf.ReportLoaded(LPages, LError);
        end);
    end);
end;

procedure TfrmContractReports.SetReportColumns;
var
  LColumns: TArray<TReportColumn>;
  LIndex: Integer;
  LRight: TRecordColumns;
  LWidths: TArray<Integer>;
begin
  LColumns := ReportColumns(FReport);
  LRight   := [];
  SetLength(FTitles, Length(LColumns));
  SetLength(LWidths, Length(LColumns));
  for LIndex := 0 to High(LColumns) do
  begin
    FTitles[LIndex] := LColumns[LIndex].Title;
    LWidths[LIndex] := LColumns[LIndex].Width;
    if LColumns[LIndex].IsRight then
      Include(LRight, LIndex);
  end;
  FReportGrid.SetColumns(FTitles, LWidths, LRight);
end;

// Satırın hücreleri; sırası ReportColumns ile aynıdır.
function TfrmContractReports.RowCells(AItem: TJSONObject): TArray<string>;

  function Choice(const AKind: string; const AField: string): string;
  begin
    Result := ChoiceText(FChoices, AKind, TJsonHelper.Int(AItem, AField));
  end;

  function Text(const AField: string): string;
  begin
    Result := TJsonHelper.Str(AItem, AField);
  end;

begin
  Result := [Text('ContractID'), Text('HotelCode'), Text('HotelName'), Text('GroupName'), Text('RegionName'),
    Text('OperatorCode'), Text('SeasonCode'), Text('BoardCode'), Text('CurrencyCode'), Text('MarketCode'),
    Choice(C_KIND_USAGE, 'UsageID')];
  case FReport of
    C_REPORT_CONTRACTS:
      Result := Result + [Text('RevisionNo')] + DateCells(AItem) + [Text('Signed'), Choice(C_KIND_STATUS, 'Status'),
        Choice(C_KIND_HOTEL_STATUS, 'HotelStatus'), Choice(C_KIND_APPLICATION, 'ApplicationID'),
        Choice(C_KIND_PAYMENT, 'PaymentID'), YesNo(AItem, 'IsDirectPayment'), NumberText(AItem, 'BuyingContractID'),
        Text('Shares'), Text('Countries')];
    C_REPORT_ACTIONS:
      Result := Result + [Choice(C_KIND_CATEGORY, 'CategoryID'), Choice(C_KIND_ACTION_STATUS, 'Status')] +
        DateCells(AItem) + [Choice(C_KIND_ACTION_APPLIED, 'ApplicationID'),
        Choice(C_KIND_ACTION_AFFECT, 'AffectingID'), ActionAmountText(AItem), ActionRuleText(AItem, FChoices),
        Text('Calculation'), Text('Signed'), NumberText(AItem, 'PaymentRate'), Text('PaymentDate'),
        Text('BuyingOperators'), Text('SellingOperators'), Text('Notes')];
    C_REPORT_RELEASES:
      Result := Result + [Text('RevisionNo'), Choice(C_KIND_STATUS, 'Status'), Text('PeriodCode')] +
        DateCells(AItem) + [Text('Days'), Text('ReleaseDays'), NumberText(AItem, 'MinStay'),
        Choice(C_KIND_PERIOD_CHANGE, 'ChangeID'), Text('Signed')];
    C_REPORT_CONFLICTS:
      Result := Result + [Choice(C_KIND_CATEGORY, 'CategoryID'), ActionAmountText(AItem),
        Choice(C_KIND_ACTION_STATUS, 'Status')] + DateCells(AItem) +
        [Choice(C_KIND_CATEGORY, 'OtherCategoryID'), ActionAmountText(AItem, C_PREFIX_OTHER),
        Choice(C_KIND_ACTION_STATUS, 'OtherStatus')] + DateCells(AItem, C_PREFIX_OTHER) +
        [YesNo(AItem, 'OnBuying'), YesNo(AItem, 'OnSelling'), YesNo(AItem, 'IsAllowed')];
  end;
end;

procedure TfrmContractReports.ReportLoaded(const APages: TArray<string>; const AError: string);
var
  LItem: TJSONValue;
  LItems: TJSONValue;
  LPage: string;
  LRoot: TJSONValue;
  LRows: TList<TRecordRow>;
  LTotal: Integer;
begin
  FBusy  := False;
  LTotal := 0;
  LRows  := TList<TRecordRow>.Create;
  try
    if AError = '' then
    begin
      for LPage in APages do
      begin
        LRoot := TJSONObject.ParseJSONValue(LPage);
        try
          LItems := nil;
          if LRoot is TJSONObject then
          begin
            LItems := TJsonHelper.Find(TJSONObject(LRoot), C_FIELD_ITEMS);
            LTotal := Max(LTotal, TJsonHelper.Int(TJSONObject(LRoot), C_FIELD_TOTAL));
          end;
          if LItems is TJSONArray then
          begin
            for LItem in TJSONArray(LItems) do
              LRows.Add(TRecordRow.Create(LRows.Count + 1, RowCells(TJSONObject(LItem))));
          end;
        finally
          LRoot.Free;
        end;
      end;
    end;
    FRows := LRows.ToArray;
  finally
    LRows.Free;
  end;
  FReportGrid.SetRows(FRows, C_NO_ID);
  if AError <> '' then
    lblInfo.Caption := AError
  else if Length(FRows) < LTotal then
    lblInfo.Caption := Format(TLocalizer.Text('Contracts.ReportCut',
      'The first %d of %d rows are shown. Narrow the filters to see the rest.'), [Length(FRows), LTotal])
  else
    lblInfo.Caption := Format(TLocalizer.Text('Contracts.ReportRows', '%d row(s)'), [LTotal]);
  UpdateState;
end;

procedure TfrmContractReports.btnExcelClick(Sender: TObject);
var
  LCells: TArray<TArray<string>>;
  LFileName: string;
  LIndex: Integer;
begin
  if FBusy or (Length(FRows) = 0) then
    Exit;
  LFileName := TListExport.AskFileName(Caption + ' - ' + cmbReport.Items[FReport - 1]);
  if LFileName <> '' then
  begin
    SetLength(LCells, Length(FRows));
    for LIndex := 0 to High(FRows) do
      LCells[LIndex] := FRows[LIndex].Cells;
    try
      TListExport.ToXlsx(LFileName, FTitles, LCells);
      lblInfo.Caption := Format(TLocalizer.Text('EntityList.Exported', '%d record(s) exported'), [Length(FRows)]);
    except
      on E: Exception do
      begin
        TClientLog.Error('Contract report export failed: ' + E.Message);
        lblInfo.Caption := E.Message;
      end;
    end;
  end;
end;

procedure TfrmContractReports.btnOpenClick(Sender: TObject);
begin
  if FBusy or (FReportGrid.CurrentID = C_NO_ID) then
    Exit;
  FResultID   := StrToIntDef(FRows[FReportGrid.CurrentID - 1].Cells[0], C_NO_ID);
  ModalResult := mrOk;
end;

end.
