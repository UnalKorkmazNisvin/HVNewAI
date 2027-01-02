unit fContractPriceQuery;

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Grids,
  uContractTexts,
  uRecordGrid;

type
  /// Pencerenin açılış değerleri: seçili kontratın oteli ve operatörü (yoksa 0) ile fiyatının başladığı gün.
  TPriceQueryStart = record
    HotelID: Integer;
    OperatorID: Integer;
    /// yyyy-mm-dd; boşsa ya da geçmişse bugün önerilir.
    ArrivalDate: string;
  end;

  /// Üst tablonun bir satırı: teklifi sunucuda seçen numaralar.
  TPriceOffer = record
    ContractID: Integer;
    NextContractID: Integer;
    RoomID: Integer;
  end;

  /// Fiyat sorgusu (Sql\118 GetPriceQueriesList): bir operatörün bir oteldeki konaklaması hangi kontrattan, kaça
  /// satılır; satılmıyorsa neden. Üstte otelin odaları ve kontratları, altta seçili satırın geceleri ve uygulanan
  /// aksiyonları görünür. Tutarlar bir oda içindir. Hesap sunucudadır ve rezervasyon denetimiyle aynıdır.
  TfrmContractPriceQuery = class(TForm)
    pnlFilter: TPanel;
    cmbHotel: TComboBox;
    cmbOperator: TComboBox;
    cmbBoard: TComboBox;
    lblArrival: TLabel;
    dtpArrival: TDateTimePicker;
    lblDeparture: TLabel;
    dtpDeparture: TDateTimePicker;
    lblSold: TLabel;
    dtpSold: TDateTimePicker;
    lblRooms: TLabel;
    edtRooms: TEdit;
    lblAdult: TLabel;
    edtAdult: TEdit;
    lblAdultAges: TLabel;
    edtAdultAges: TEdit;
    lblChildAges: TLabel;
    edtChildAges: TEdit;
    chkHoneymoon: TCheckBox;
    chkCompanyCard: TCheckBox;
    chkExpedient: TCheckBox;
    btnShow: TButton;
    grdOffers: TDrawGrid;
    splDetail: TSplitter;
    pnlDetail: TPanel;
    grdNights: TDrawGrid;
    splNights: TSplitter;
    grdActions: TDrawGrid;
    pnlButtons: TPanel;
    lblInfo: TLabel;
    btnOpen: TButton;
    btnCancel: TButton;
    procedure btnOpenClick(Sender: TObject);
    procedure btnShowClick(Sender: TObject);
    procedure dtpArrivalChange(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormResize(Sender: TObject);
  strict private
    FBusy: Boolean;
    FResultID: Integer;
    FChoices: TArray<TContractChoice>;
    FStart: TPriceQueryStart;
    /// Show'a basıldığındaki değerler; alttaki tablolar süzgeç sonradan değişse de bunlarla okunur.
    FQuery: string;
    /// Üst tablonun satırları; satırın numarası sırasıdır (1'den başlar).
    FOffers: TArray<TPriceOffer>;
    FStates: TArray<Integer>;
    FOfferGrid: TRecordGrid;
    FNightGrid: TRecordGrid;
    FActionGrid: TRecordGrid;
    function ActionCells(AItem: TJSONObject): TArray<string>;
    procedure BuildGrids;
    function CanLeave: Boolean;
    procedure ChoicesLoaded(APages: TArray<string>; AError: string);
    procedure DetailLoaded(APages: TArray<string>; AError: string);
    procedure FillBox(ABox: TComboBox; const ATitle: string; const AKind: string; ASelectID: Integer);
    procedure LoadChoices;
    procedure LoadDetail;
    procedure OfferColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
    procedure OfferSelected(Sender: TObject);
    procedure OffersLoaded(APages: TArray<string>; AError: string);
    function QueryJson: string;
    procedure RunQueries(const AFilters: TArray<string>; const ADone: TProc<TArray<string>, string>);
    procedure Setup(const AChoices: TArray<TContractChoice>; const AStart: TPriceQueryStart);
    procedure SizeGrids;
    function StateText(AState: Integer): string;
    procedure UpdateState;
  public
    destructor Destroy; override;
    /// AChoices: kontrat ekranının seçim listeleri. Kullanıcı bir satırın kontratını açmak isterse numarasını,
    /// istemezse 0 döndürür.
    class function Execute(const AChoices: TArray<TContractChoice>; const AStart: TPriceQueryStart): Integer; static;
  end;

implementation

{$R *.dfm}

uses
  System.DateUtils,
  System.Generics.Collections,
  System.Math,
  System.Threading,
  uApiClient,
  uAppContext,
  uAppTheme,
  uDateText,
  uJsonHelper,
  uLocalizer,
  uNavPane;

const
  C_ENTITY_QUERIES = 'pricequeries';
  C_FIELD_ITEMS    = 'items';
  C_FLAG_ON        = 1;
  C_NO_ID          = 0;
  C_DEFAULT_NIGHTS = 7;
  C_FORMAT_JSON    = 'yyyy"-"mm"-"dd';
  C_DATE_LENGTH    = 10;
  // Sql\118 @View
  C_VIEW_CHOICES   = 0;
  C_VIEW_OFFERS    = 1;
  C_VIEW_NIGHTS    = 2;
  C_VIEW_ACTIONS   = 3;
  // Sql\112 [State]
  C_STATE_SELLABLE       = 0;
  C_STATE_NO_COMBINATION = 1;
  C_STATE_NO_PRICE       = 2;
  C_STATE_CLOSED         = 3;
  C_STATE_NO_ALLOTMENT   = 4;
  C_STATE_STOP_SALE      = 5;
  C_STATE_MIN_STAY       = 6;
  C_STATE_RELEASE        = 7;
  C_STATE_FEW_ROOMS      = 8;
  C_STATE_NO_BOARD       = 9;
  // Seçim listelerinin türleri
  C_KIND_SALE_HOTEL    = 'SaleHotel';
  C_KIND_SALE_OPERATOR = 'SaleOperator';
  C_KIND_BOARD         = 'Board';
  C_KIND_CATEGORY      = 'ActionCategory';
  C_KIND_ACTION_AFFECT = 'ActionAffecting';

  C_CAP_SHOW            = 13012;   // Show (Göster)
  C_CAP_ALL             = 10155;   // All (Hepsi)
  C_CAP_LOADING         = 23713;   // Loading...
  C_CAP_HOTEL           = 10740;   // Hotel (Otel)
  C_CAP_OPERATOR        = 10035;   // Tour Operator (Tur Operatörü)
  C_CAP_BOARD           = 10672;   // Board (Pansiyon Tipi)
  C_CAP_ARRIVAL         = 10147;   // Arrival Date (Geliş Tarihi)
  C_CAP_DEPARTURE       = 10148;   // Departure Date (Dönüş Tarihi)
  C_CAP_SALES_DATE      = 11081;   // Sales Date (Satış Tarihi)
  C_CAP_NUMBER_OF_ROOMS = 12001;   // Number of Rooms (Oda Sayısı)
  C_CAP_ADULT           = 12275;   // Adult (Yetişkin)
  C_CAP_CHILD           = 12276;   // Child (Çocuk)
  C_CAP_INFANT          = 12295;   // Infant (Bebek)
  C_CAP_HONEYMOON       = 14114;   // Honeymooner (Balayı)
  C_CAP_COMPANY_CARD    = 14115;   // Company Card
  C_CAP_EXPEDIENT       = 14123;   // Expedient Reduction
  C_CAP_STATUS          = 10306;   // Status (Durum)
  C_CAP_CONTRACT_NO     = 11898;   // Contract # (Kontrat No)
  C_CAP_BUYING_CONTRACT = 13716;   // Buying Contract (Alış Kontratı)
  C_CAP_REVISION_NO     = 23076;   // Revision No (Revizyon No)
  C_CAP_ROOM            = 10691;   // Room (Oda)
  C_CAP_CODE            = 10615;   // Code (Kodu)
  C_CAP_MARKET          = 10549;   // Market (Pazar)
  C_CAP_CURRENCY        = 11890;   // Currency (Döviz)
  C_CAP_SELLING_PRICE   = 11856;   // Selling Price (Satış Fiyatı)
  C_CAP_BUYING_PRICE    = 11857;   // Buying Price (Alış Fiyatı)
  C_CAP_FREE_ROOMS      = 12689;   // Free Rooms (Boş Odalar)
  C_CAP_STOP_SALE       = 14229;   // Stop Sale
  C_CAP_MIN_STAY        = 14207;   // Minimum Stay (Minimum Konaklama)
  C_CAP_RELEASE         = 12081;   // Release
  C_CAP_DATE            = 10741;   // Date (Tarih)
  C_CAP_DATE_FROM       = 10747;   // Date From (Başlama Tarihi)
  C_CAP_DATE_TO         = 10748;   // Date To (Bitiş Tarihi)
  C_CAP_STEP            = 17608;   // Step (Adım)
  C_CAP_CATEGORY        = 11923;   // Category (Kategori)
  C_CAP_AFFECT          = 14557;   // Affect to Rate (Fiyat Etkileme)
  C_CAP_AMOUNT          = 12105;   // Amount (Tutar)
  C_CAP_CONDITION       = 23925;   // Condition (Koşul)
  C_CAP_BUYING          = 12386;   // Buying (Alış)
  C_CAP_SELLING         = 12387;   // Selling (Satış)
  C_CAP_NOTES           = 10243;   // Notes (Notlar)

{ TfrmContractPriceQuery }

class function TfrmContractPriceQuery.Execute(const AChoices: TArray<TContractChoice>;
  const AStart: TPriceQueryStart): Integer;
var
  LForm: TfrmContractPriceQuery;
begin
  LForm := TfrmContractPriceQuery.Create(Application);
  try
    LForm.Setup(AChoices, AStart);
    if LForm.ShowModal = mrOk then
      Result := LForm.FResultID
    else
      Result := C_NO_ID;
  finally
    LForm.Free;
  end;
end;

destructor TfrmContractPriceQuery.Destroy;
begin
  OnResize := nil;
  inherited;
end;

procedure TfrmContractPriceQuery.Setup(const AChoices: TArray<TContractChoice>; const AStart: TPriceQueryStart);
var
  LArrival: TDateTime;
begin
  FChoices := AChoices;
  FStart   := AStart;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlFilter, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlDetail, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlButtons, C_NAV_COLOR_CONTENT);
  Caption                := TLocalizer.Text('Contracts.PriceQuery', 'Price Query');
  lblArrival.Caption     := TLocalizer.Caption(C_CAP_ARRIVAL, 'Arrival Date');
  lblDeparture.Caption   := TLocalizer.Caption(C_CAP_DEPARTURE, 'Departure Date');
  lblSold.Caption        := TLocalizer.Caption(C_CAP_SALES_DATE, 'Sales Date');
  lblRooms.Caption       := TLocalizer.Caption(C_CAP_NUMBER_OF_ROOMS, 'Number of Rooms');
  lblAdult.Caption       := TLocalizer.Caption(C_CAP_ADULT, 'Adult');
  lblAdultAges.Caption   := TLocalizer.Text('Contracts.AdultAges', 'Adult Ages');
  lblChildAges.Caption   := TLocalizer.Text('Contracts.ChildAges', 'Child Ages');
  chkHoneymoon.Caption   := TLocalizer.Caption(C_CAP_HONEYMOON, 'Honeymooner');
  chkCompanyCard.Caption := TLocalizer.Caption(C_CAP_COMPANY_CARD, 'Company Card');
  chkExpedient.Caption   := TLocalizer.Caption(C_CAP_EXPEDIENT, 'Expedient Reduction');
  btnShow.Caption        := TLocalizer.Caption(C_CAP_SHOW, 'Show');
  btnOpen.Caption        := TLocalizer.Text('Contracts.OpenContract', 'Open Contract');
  edtChildAges.TextHint  := '7, 11';
  lblInfo.Font.Color     := C_NAV_COLOR_SUBTLE;
  if not TryISO8601ToDate(Copy(AStart.ArrivalDate, 1, C_DATE_LENGTH), LArrival) or (LArrival < Date) then
    LArrival := Date;
  dtpArrival.Date        := LArrival;
  dtpDeparture.Date      := dtpArrival.Date + C_DEFAULT_NIGHTS;
  dtpSold.Date           := Date;
  BuildGrids;
  FillBox(cmbBoard, TLocalizer.Caption(C_CAP_BOARD, 'Board'), C_KIND_BOARD, C_NO_ID);
  LoadChoices;
end;

procedure TfrmContractPriceQuery.BuildGrids;
begin
  FOfferGrid := TRecordGrid.CreateFor(grdOffers, [TLocalizer.Caption(C_CAP_STATUS, 'Status'),
    TLocalizer.Caption(C_CAP_CONTRACT_NO, 'Contract #'), TLocalizer.Text('Contracts.NextContract', 'Next Contract'),
    TLocalizer.Caption(C_CAP_REVISION_NO, 'Revision No'), TLocalizer.Caption(C_CAP_CODE, 'Code'),
    TLocalizer.Caption(C_CAP_ROOM, 'Room'), TLocalizer.Caption(C_CAP_BOARD, 'Board'),
    TLocalizer.Caption(C_CAP_MARKET, 'Market'), TLocalizer.Caption(C_CAP_ADULT, 'Adult'),
    TLocalizer.Caption(C_CAP_CHILD, 'Child'), TLocalizer.Caption(C_CAP_INFANT, 'Infant'),
    TLocalizer.Caption(C_CAP_BUYING_PRICE, 'Buying Price'), TLocalizer.Caption(C_CAP_SELLING_PRICE, 'Selling Price'),
    TLocalizer.Caption(C_CAP_CURRENCY, 'Currency'), TLocalizer.Caption(C_CAP_FREE_ROOMS, 'Free Rooms'),
    TLocalizer.Caption(C_CAP_BUYING_CONTRACT, 'Buying Contract')],
    [160, 80, 130, 85, 70, 0, 80, 60, 60, 55, 55, 90, 90, 60, 80, 100], [1, 3, 8, 9, 10, 11, 12, 14, 15]);
  FOfferGrid.OnLeave     := CanLeave;
  FOfferGrid.OnSelect    := OfferSelected;
  FOfferGrid.OnCellColor := OfferColor;
  // "Contract Price" aksiyonlardan önceki, solundaki kolon sonraki gecelik fiyattır.
  FNightGrid := TRecordGrid.CreateFor(grdNights, [TLocalizer.Caption(C_CAP_DATE, 'Date'),
    TLocalizer.Caption(C_CAP_CONTRACT_NO, 'Contract #'), TLocalizer.Caption(C_CAP_SELLING_PRICE, 'Selling Price'),
    TLocalizer.Text('Contracts.ContractPrice', 'Contract Price'),
    TLocalizer.Caption(C_CAP_BUYING_PRICE, 'Buying Price'),
    TLocalizer.Text('Contracts.ContractPrice', 'Contract Price')], [90, 80, 95, 105, 95, 0], [1, 2, 3, 4, 5]);
  FActionGrid := TRecordGrid.CreateFor(grdActions, ['', TLocalizer.Caption(C_CAP_STEP, 'Step'),
    TLocalizer.Caption(C_CAP_CATEGORY, 'Category'), TLocalizer.Caption(C_CAP_AFFECT, 'Affect to Rate'),
    TLocalizer.Caption(C_CAP_AMOUNT, 'Amount'), TLocalizer.Text('Contracts.Nights', 'Nights'),
    TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'), TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'),
    TLocalizer.Caption(C_CAP_CONDITION, 'Condition'), TLocalizer.Caption(C_CAP_CONTRACT_NO, 'Contract #'),
    TLocalizer.Caption(C_CAP_NOTES, 'Notes')], [55, 50, 130, 160, 95, 80, 90, 90, 190, 80, 240], [1, 4, 5, 9]);
  SizeGrids;
end;

procedure TfrmContractPriceQuery.SizeGrids;
begin
  if FActionGrid = nil then
    Exit;
  FOfferGrid.SizeColumns;
  FNightGrid.SizeColumns;
  FActionGrid.SizeColumns;
end;

procedure TfrmContractPriceQuery.FormResize(Sender: TObject);
begin
  SizeGrids;
end;

procedure TfrmContractPriceQuery.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Yanıt pencereye döneceği için istek sürerken pencere kapatılmaz.
  CanClose := not FBusy;
end;

function TfrmContractPriceQuery.CanLeave: Boolean;
begin
  Result := not FBusy;
end;

procedure TfrmContractPriceQuery.UpdateState;
begin
  btnShow.Enabled   := not FBusy;
  btnOpen.Enabled   := not FBusy and (FOfferGrid.CurrentID <> C_NO_ID);
  btnCancel.Enabled := not FBusy;
end;

{ Seçim listeleri }

// İlk satır "Hotel: All" gibi süzgecin adını da söyler; satırın nesnesi numarasıdır. Otel ve operatörde seçim
// zorunludur, ilk satırları yalnızca addır.
procedure TfrmContractPriceQuery.FillBox(ABox: TComboBox; const ATitle: string; const AKind: string;
  ASelectID: Integer);
var
  LChoice: TContractChoice;
  LFirst: string;
begin
  LFirst := ATitle;
  if AKind = C_KIND_BOARD then
    LFirst := LFirst + ': ' + TLocalizer.Caption(C_CAP_ALL, 'All');
  ABox.Items.BeginUpdate;
  try
    ABox.Items.Clear;
    ABox.Items.AddObject(LFirst, nil);
    for LChoice in FChoices do
    begin
      if LChoice.Kind = AKind then
        ABox.Items.AddObject(LChoice.Name, TObject(NativeInt(LChoice.ID)));
    end;
  finally
    ABox.Items.EndUpdate;
  end;
  ABox.ItemIndex := Max(0, ABox.Items.IndexOfObject(TObject(NativeInt(ASelectID))));
end;

function SelectedID(ABox: TComboBox): Integer;
begin
  Result := C_NO_ID;
  if ABox.ItemIndex > 0 then
    Result := Integer(NativeInt(ABox.Items.Objects[ABox.ItemIndex]));
end;

procedure TfrmContractPriceQuery.LoadChoices;
begin
  RunQueries([Format('{"Language":"%s","View":%d}', [TLocalizer.Language, C_VIEW_CHOICES])], ChoicesLoaded);
end;

// Yanıtın satırları; ARoot'u çağıran bırakır.
function ReadRows(const AJson: string; out ARoot: TJSONValue): TJSONArray;
var
  LItems: TJSONValue;
begin
  Result := nil;
  LItems := nil;
  ARoot  := TJSONObject.ParseJSONValue(AJson);
  if ARoot is TJSONObject then
    LItems := TJsonHelper.Find(TJSONObject(ARoot), C_FIELD_ITEMS);
  if LItems is TJSONArray then
    Result := TJSONArray(LItems);
end;

// Satışı süren oteller ve onları satabilen operatörler kontrat ekranının seçim listelerine eklenir.
procedure TfrmContractPriceQuery.ChoicesLoaded(APages: TArray<string>; AError: string);
var
  LChoice: TContractChoice;
  LItem: TJSONValue;
  LList: TList<TContractChoice>;
  LRoot: TJSONValue;
  LRows: TJSONArray;
begin
  lblInfo.Caption := AError;
  if AError = '' then
  begin
    LList := TList<TContractChoice>.Create;
    try
      LRows := ReadRows(APages[0], LRoot);
      try
        if LRows <> nil then
        begin
          for LItem in LRows do
          begin
            LChoice.Kind := TJsonHelper.Str(TJSONObject(LItem), 'Kind');
            LChoice.ID   := TJsonHelper.Int(TJSONObject(LItem), 'ID');
            LChoice.Name := TJsonHelper.Str(TJSONObject(LItem), 'Name');
            LList.Add(LChoice);
          end;
        end;
      finally
        LRoot.Free;
      end;
      FChoices := FChoices + LList.ToArray;
    finally
      LList.Free;
    end;
  end;
  FillBox(cmbHotel, TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'), C_KIND_SALE_HOTEL, FStart.HotelID);
  FillBox(cmbOperator, TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'), C_KIND_SALE_OPERATOR,
    FStart.OperatorID);
  UpdateState;
end;

{ Sorgu }

// Sorguları arka planda sırayla çalıştırır; yanıtlar aynı sırayla ADone'a gelir. İlk hatada durur.
procedure TfrmContractPriceQuery.RunQueries(const AFilters: TArray<string>;
  const ADone: TProc<TArray<string>, string>);
var
  LClient: THVApiClient;
  LDone: TProc<TArray<string>, string>;
  LFilters: TArray<string>;
  LSelf: TfrmContractPriceQuery;
begin
  LClient  := TAppContext.Client;
  LDone    := ADone;
  LFilters := AFilters;
  LSelf    := Self;
  FBusy    := True;
  UpdateState;
  TTask.Run(
    procedure
    var
      LError: string;
      LFilter: string;
      LPages: TArray<string>;
    begin
      LError := '';
      LPages := nil;
      try
        for LFilter in LFilters do
          LPages := LPages + [LClient.EntityList(C_ENTITY_QUERIES, LFilter)];
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          LSelf.FBusy := False;
          LDone(LPages, LError);
        end);
    end);
end;

procedure TfrmContractPriceQuery.dtpArrivalChange(Sender: TObject);
begin
  if dtpDeparture.Date <= dtpArrival.Date then
    dtpDeparture.Date := dtpArrival.Date + C_DEFAULT_NIGHTS;
end;

// Süzgecin değerleri; @View ve teklifin numaraları ViewJson'da eklenir.
function TfrmContractPriceQuery.QueryJson: string;
var
  LFilter: TJSONObject;

  procedure AddNumber(const AName: string; AValue: Integer);
  begin
    LFilter.AddPair(AName, TJSONNumber.Create(AValue));
  end;

  procedure AddDate(const AName: string; APicker: TDateTimePicker);
  begin
    LFilter.AddPair(AName, FormatDateTime(C_FORMAT_JSON, APicker.Date));
  end;

begin
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair('Language', TLocalizer.Language);
    AddNumber('OperatorID', SelectedID(cmbOperator));
    AddNumber('HotelID', SelectedID(cmbHotel));
    AddNumber('BoardID', SelectedID(cmbBoard));
    AddDate('SoldDate', dtpSold);
    AddDate('ArrivalDate', dtpArrival);
    AddDate('DepartureDate', dtpDeparture);
    AddNumber('Rooms', StrToIntDef(edtRooms.Text, 0));
    AddNumber('Adult', StrToIntDef(edtAdult.Text, 0));
    LFilter.AddPair('AdultAges', Trim(edtAdultAges.Text));
    LFilter.AddPair('ChildAges', Trim(edtChildAges.Text));
    AddNumber('IsHoneymoon', Ord(chkHoneymoon.Checked));
    AddNumber('IsCompanyCard', Ord(chkCompanyCard.Checked));
    AddNumber('IsExpedient', Ord(chkExpedient.Checked));
    Result := LFilter.ToJSON;
  finally
    LFilter.Free;
  end;
end;

function ViewJson(const AQuery: string; AView: Integer; const AOffer: TPriceOffer): string;
var
  LRoot: TJSONValue;
begin
  Result := AQuery;
  LRoot  := TJSONObject.ParseJSONValue(AQuery);
  try
    if LRoot is TJSONObject then
    begin
      TJSONObject(LRoot).AddPair('View', TJSONNumber.Create(AView));
      TJSONObject(LRoot).AddPair('RoomID', TJSONNumber.Create(AOffer.RoomID));
      TJSONObject(LRoot).AddPair('ContractID', TJSONNumber.Create(AOffer.ContractID));
      TJSONObject(LRoot).AddPair('NextContractID', TJSONNumber.Create(AOffer.NextContractID));
      Result := LRoot.ToJSON;
    end;
  finally
    LRoot.Free;
  end;
end;

procedure TfrmContractPriceQuery.btnShowClick(Sender: TObject);
begin
  if FBusy then
    Exit;
  FOffers := nil;
  FStates := nil;
  FOfferGrid.SetRows(nil, C_NO_ID);
  FNightGrid.SetRows(nil, C_NO_ID);
  FActionGrid.SetRows(nil, C_NO_ID);
  UpdateState;
  if (SelectedID(cmbHotel) = C_NO_ID) or (SelectedID(cmbOperator) = C_NO_ID) then
    lblInfo.Caption := TLocalizer.Text('Contracts.ChooseHotel', 'Choose the hotel and the tour operator.')
  else
  begin
    lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
    FQuery          := QueryJson;
    RunQueries([ViewJson(FQuery, C_VIEW_OFFERS, Default(TPriceOffer))], OffersLoaded);
  end;
end;

function TfrmContractPriceQuery.StateText(AState: Integer): string;
begin
  case AState of
    C_STATE_SELLABLE:
      Result := TLocalizer.Text('Contracts.CanBeSold', 'Can Be Sold');
    C_STATE_NO_COMBINATION:
      Result := TLocalizer.Text('Contracts.NoCombination', 'No Combination');
    C_STATE_NO_PRICE:
      Result := TLocalizer.Text('Contracts.NoPrice', 'No Price');
    C_STATE_CLOSED:
      Result := TLocalizer.Text('Contracts.ClosedToOperator', 'Closed to Operator');
    C_STATE_NO_ALLOTMENT:
      Result := TLocalizer.Text('Contracts.NoAllotment', 'No Allotment');
    C_STATE_STOP_SALE:
      Result := TLocalizer.Caption(C_CAP_STOP_SALE, 'Stop Sale');
    C_STATE_MIN_STAY:
      Result := TLocalizer.Caption(C_CAP_MIN_STAY, 'Minimum Stay');
    C_STATE_RELEASE:
      Result := TLocalizer.Caption(C_CAP_RELEASE, 'Release');
    C_STATE_FEW_ROOMS:
      Result := TLocalizer.Text('Contracts.NotEnoughRooms', 'Not Enough Rooms');
    C_STATE_NO_BOARD:
      Result := TLocalizer.Text('Contracts.BoardNotInContract', 'Board Not in Contract');
  else
    Result := IntToStr(AState);
  end;
end;

// Fiyatı bulunamayan tutar boş gösterilir; 0.00 gerçek bir fiyattır.
function AmountText(AItem: TJSONObject; const AField: string): string;
begin
  Result := '';
  if TJsonHelper.Str(AItem, AField) <> '' then
    Result := PriceText(AItem, AField);
end;

procedure TfrmContractPriceQuery.OffersLoaded(APages: TArray<string>; AError: string);
var
  LCells: TArray<string>;
  LItem: TJSONValue;
  LNext: string;
  LOffer: TPriceOffer;
  LRoot: TJSONValue;
  LRow: TJSONObject;
  LRows: TJSONArray;
  LSellable: Integer;
  LTable: TArray<TRecordRow>;
begin
  LSellable := 0;
  LTable    := nil;
  if AError = '' then
  begin
    LRows := ReadRows(APages[0], LRoot);
    try
      if LRows <> nil then
      begin
        for LItem in LRows do
        begin
          LRow                  := TJSONObject(LItem);
          LOffer.ContractID     := TJsonHelper.Int(LRow, 'ContractID');
          LOffer.NextContractID := TJsonHelper.Int(LRow, 'NextContractID');
          LOffer.RoomID         := TJsonHelper.Int(LRow, 'RoomID');
          FOffers := FOffers + [LOffer];
          FStates := FStates + [TJsonHelper.Int(LRow, 'State')];
          if FStates[High(FStates)] = C_STATE_SELLABLE then
            Inc(LSellable);
          LNext := '';
          if LOffer.NextContractID <> C_NO_ID then
            LNext := Format('%d (%s)', [LOffer.NextContractID, TDateText.Show(TJsonHelper.Str(LRow, 'NextDate'))]);
          LCells := [StateText(FStates[High(FStates)]), IntToStr(LOffer.ContractID), LNext,
            TJsonHelper.Str(LRow, 'RevisionNo'), TJsonHelper.Str(LRow, 'RoomCode'),
            TJsonHelper.Str(LRow, 'RoomName'), TJsonHelper.Str(LRow, 'BoardCode'),
            TJsonHelper.Str(LRow, 'MarketCode'), TJsonHelper.Str(LRow, 'Adult'), NumberText(LRow, 'Child'),
            NumberText(LRow, 'Infant'), AmountText(LRow, 'BuyingTotal'), AmountText(LRow, 'SellingTotal'),
            TJsonHelper.Str(LRow, 'CurrencyCode'), TJsonHelper.Str(LRow, 'FreeRooms'),
            NumberText(LRow, 'BuyingContractID')];
          LTable := LTable + [TRecordRow.Create(Length(FOffers), LCells)];
        end;
      end;
    finally
      LRoot.Free;
    end;
  end;
  FOfferGrid.SetRows(LTable, Min(1, Length(LTable)));
  if AError <> '' then
    lblInfo.Caption := AError
  else if Length(FOffers) = 0 then
    lblInfo.Caption := TLocalizer.Text('Contracts.NoOffers',
      'No contract of this hotel can be sold to the operator on these dates.')
  else
    lblInfo.Caption := Format(TLocalizer.Text('Contracts.OffersFound',
      '%d row(s), %d can be sold. The prices are for one room.'), [Length(FOffers), LSellable]);
  UpdateState;
  if Length(FOffers) > 0 then
    LoadDetail;
end;

procedure TfrmContractPriceQuery.OfferColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
begin
  if (AID < 1) or (AID > Length(FStates)) then
    Exit;
  if FStates[AID - 1] <> C_STATE_SELLABLE then
    AText := C_NAV_COLOR_SUBTLE;
end;

{ Seçili teklifin geceleri ve aksiyonları }

procedure TfrmContractPriceQuery.OfferSelected(Sender: TObject);
begin
  LoadDetail;
end;

procedure TfrmContractPriceQuery.LoadDetail;
var
  LOffer: TPriceOffer;
begin
  if FBusy or (FOfferGrid.CurrentID = C_NO_ID) then
    Exit;
  FNightGrid.SetRows(nil, C_NO_ID);
  FActionGrid.SetRows(nil, C_NO_ID);
  LOffer := FOffers[FOfferGrid.CurrentID - 1];
  RunQueries([ViewJson(FQuery, C_VIEW_NIGHTS, LOffer), ViewJson(FQuery, C_VIEW_ACTIONS, LOffer)], DetailLoaded);
end;

function TfrmContractPriceQuery.ActionCells(AItem: TJSONObject): TArray<string>;
var
  LSide: string;
begin
  LSide := TLocalizer.Caption(C_CAP_SELLING, 'Selling');
  if TJsonHelper.Int(AItem, 'IsBuying') = C_FLAG_ON then
    LSide := TLocalizer.Caption(C_CAP_BUYING, 'Buying');
  Result := [LSide, TJsonHelper.Str(AItem, 'StepNo'),
    ChoiceText(FChoices, C_KIND_CATEGORY, TJsonHelper.Int(AItem, 'CategoryID')),
    ChoiceText(FChoices, C_KIND_ACTION_AFFECT, TJsonHelper.Int(AItem, 'AffectingID')), ActionAmountText(AItem),
    NumberText(AItem, 'Nights'), TJsonHelper.Str(AItem, 'DateFrom'), TJsonHelper.Str(AItem, 'DateTo'),
    ActionRuleText(AItem, FChoices), TJsonHelper.Str(AItem, 'ContractID'), TJsonHelper.Str(AItem, 'Notes')];
end;

procedure TfrmContractPriceQuery.DetailLoaded(APages: TArray<string>; AError: string);
var
  LItem: TJSONValue;
  LRoot: TJSONValue;
  LRow: TJSONObject;
  LRows: TJSONArray;
  LTable: TArray<TRecordRow>;
begin
  if AError <> '' then
    lblInfo.Caption := AError
  else
  begin
    LTable := nil;
    LRows  := ReadRows(APages[0], LRoot);
    try
      if LRows <> nil then
      begin
        for LItem in LRows do
        begin
          LRow   := TJSONObject(LItem);
          LTable := LTable + [TRecordRow.Create(Length(LTable) + 1, [TJsonHelper.Str(LRow, 'StayDate'),
            TJsonHelper.Str(LRow, 'ContractID'), AmountText(LRow, 'SellingFinal'), AmountText(LRow, 'SellingBase'),
            AmountText(LRow, 'BuyingFinal'), AmountText(LRow, 'BuyingBase')])];
        end;
      end;
    finally
      LRoot.Free;
    end;
    FNightGrid.SetRows(LTable, C_NO_ID);
    LTable := nil;
    LRows  := ReadRows(APages[1], LRoot);
    try
      if LRows <> nil then
      begin
        for LItem in LRows do
          LTable := LTable + [TRecordRow.Create(Length(LTable) + 1, ActionCells(TJSONObject(LItem)))];
      end;
    finally
      LRoot.Free;
    end;
    FActionGrid.SetRows(LTable, C_NO_ID);
  end;
  UpdateState;
end;

procedure TfrmContractPriceQuery.btnOpenClick(Sender: TObject);
begin
  if FBusy or (FOfferGrid.CurrentID = C_NO_ID) then
    Exit;
  FResultID   := FOffers[FOfferGrid.CurrentID - 1].ContractID;
  ModalResult := mrOk;
end;

end.
