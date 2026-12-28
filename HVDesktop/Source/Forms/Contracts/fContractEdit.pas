unit fContractEdit;

interface

uses
  System.JSON,
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.CheckLst,
  Vcl.ExtCtrls,
  Vcl.Grids,
  uContractSharePanel,
  uContractTexts,
  uFieldPanel;

type
  /// Kontratın kartı (form 10240 Contract Entry; Sql\093 CrudContracts): yeni kontrat ya da kayıtlı kontratın genel
  /// bilgileri. Yeni kontratta sezon, operatör, otel ve pazar seçildikçe tarihler, ödeme koşulları, imzalayanlar,
  /// döviz ve ülkeler onların kartından önerilir (Sql\120 GetContractDefaultsList; eski sistemin kuralları).
  /// Pazar aranabilir listeden seçilir; ülkeleri yanındadır (uContractMarkets).
  /// Kontratı paylaşan operatörler (uContractSharePanel) ve iptal kuralları da buradadır, kontratla tek işlemde
  /// kaydedilir (Sql\093 SetContractShares, SetContractCancellations).
  /// Kayıtlı kontratın tarihleri, durumu ve notları revizyondadır: tarihler burada gösterilmez, notlar yalnızca
  /// okunur; oteli değişmez.
  /// Yeni kontrat, listede seçili kontratın otel, operatör, pazar, ülke, döviz, pansiyon, kullanım ve şirketiyle;
  /// ödeme, fiyatlandırma ve iptal koşulları ve imzalayanlarıyla dolu açılır (eski ekranın F4'ü; NewCard). Bitmiş
  /// sezonun yerine aynı türün (yaz ya da kış) sıradaki sezonu gelir.
  /// Alanlar altı eş kolonludur: genişlikler C_UNIT_1 ve katlarıdır, her satır altı birimdir.
  /// Kontrat girişi eski sistemdeyken ('ContractEntryOpen' = 0) pencere açılır, kayıt kapalıdır.
  TfrmContractEdit = class(TForm)
    sbxBody: TScrollBox;
    pnlMarket: TPanel;
    lblHotel: TLabel;
    lblHotelInfo: TLabel;
    edtHotel: TEdit;
    btnHotel: TButton;
    lblMarket: TLabel;
    edtMarket: TEdit;
    btnMarket: TButton;
    lblCountries: TLabel;
    clbCountries: TCheckListBox;
    pnlFlags: TPanel;
    chkExporting: TCheckBox;
    chkDirectPayment: TCheckBox;
    chkShareable: TCheckBox;
    chkSharing: TCheckBox;
    chkFreeSale: TCheckBox;
    pnlTerms: TPanel;
    pnlRemarks: TPanel;
    lblRemarks: TLabel;
    mmoRemarks: TMemo;
    pnlCancellations: TPanel;
    lblCancellations: TLabel;
    grdCancellations: TStringGrid;
    pnlFooter: TPanel;
    lblInfo: TLabel;
    btnSave: TButton;
    btnCancel: TButton;
    procedure btnHotelClick(Sender: TObject);
    procedure btnMarketClick(Sender: TObject);
    procedure btnSaveClick(Sender: TObject);
    procedure clbCountriesClickCheck(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure grdCancellationsSetEditText(Sender: TObject; ACol, ARow: LongInt; const Value: string);
    procedure sbxBodyResize(Sender: TObject);
  strict private
    FBusy: Boolean;
    FCancellationsDirty: Boolean;
    FChoices: TArray<TContractChoice>;
    FContractID: Integer;
    /// Yeni kontratın tarihleri, durumu ve notu
    FDates: TFieldPanel;
    FDirty: Boolean;
    FEntryOpen: Boolean;
    FHotelID: Integer;
    FMain: TFieldPanel;
    FMarketID: Integer;
    /// Fiyatlandırma, konaklama koşulları ve imzalayanlar
    FTermFields: TFieldPanel;
    FResultID: Integer;
    FRowVersion: string;
    /// Düzenlenen kontratın kaydı (çağıranındır): listede artık olmayan sezonu ve dövizi de seçili kalır.
    FSaved: TJSONObject;
    FShares: TContractSharePanel;
    procedure AddChoice(APanel: TFieldPanel; const AKind: string; ACaptionID: Integer; const ACaption: string;
      AWidth: Integer);
    procedure ApplyDefaults(ARow: TJSONObject; const ASource: string);
    procedure BuildPanels;
    procedure FillCancellations(ACancellations: TObjectList<TJSONObject>);
    function TryReadCancellations(out AJson: string; out AMessage: string): Boolean;
    procedure ShowHotelInfo(ARow: TJSONObject);
    procedure SharesChanged(Sender: TObject);
    function DataJson: string;
    function HasChoice(const AKind: string; AID: Integer): Boolean;
    procedure LoadCard(ACard: TJSONObject);
    function NewCard(ASource: TJSONObject): TJSONObject;
    function NewSeasonID(ASeasonID: Integer): Integer;
    procedure DatesChanged(Sender: TObject);
    procedure DefaultsLoaded(const AJson: string; const AError: string; const ASource: string);
    procedure LoadRecord(ASource: TJSONObject);
    procedure MainChanged(Sender: TObject);
    procedure TermsChanged(Sender: TObject);
    procedure SaveFinished(AID: Integer; const AError: string);
    procedure Setup(ASource: TJSONObject; AIsNew: Boolean; const AChoices: TArray<TContractChoice>;
      AShares: TObjectList<TJSONObject>; ACancellations: TObjectList<TJSONObject>; const ARemarks: string);
    /// Pazarı ve ülke listesini gösterir; ACountryIDs (virgüllü numaralar) işaretli gelir.
    procedure ShowMarket(AMarketID: Integer; const ACountryIDs: string);
    procedure ShowState;
    procedure SuggestCompany;
    procedure StartDefaults(const ASource: string);
    procedure StartSave(const ADataJson: string);
    function TryValidate(out AMessage: string): Boolean;
    procedure UpdateState;
  public
    /// ASource: kontratın GetContractsItem kaydı. AIsNew: yeni kontrat açılır, ASource bilgileri önerilen kontrattır
    /// (nil olabilir). AChoices: kontrat ekranının seçim listeleri. AShares ve ACancellations: kontratın paylaşım ve
    /// iptal koşulu satırları; yeni kontratta AShares nil'dir, iptal koşulları önerilir.
    /// ARemarks: seçili revizyonun kontrat notları.
    /// Kaydedilen kontratın numarasını döndürür; vazgeçilirse 0.
    class function Execute(ASource: TJSONObject; AIsNew: Boolean; const AChoices: TArray<TContractChoice>;
      AShares: TObjectList<TJSONObject>; ACancellations: TObjectList<TJSONObject>;
      const ARemarks: string): Integer; static;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows,
  System.DateUtils,
  System.Math,
  System.SysUtils,
  System.Threading,
  uApiClient,
  uAppContext,
  uAppTheme,
  uContractMarkets,
  uEntityLookups,
  uJsonHelper,
  uLocalizer,
  uNavPane,
  fEntityPicker,
  fMessage;

const
  C_CAP_NEW              = 10612;   // New (Yeni)
  C_CAP_CONTRACT_ENTRY   = 14580;   // Contract Entry (Kontrat Girişi)
  C_CAP_HOTEL            = 10740;   // Hotel (Otel)
  C_CAP_OPERATOR         = 10035;   // Tour Operator (Tur Operatörü)
  C_CAP_SEASON           = 11934;   // Season (Sezon)
  C_CAP_BOARD            = 10672;   // Board (Pansiyon Tipi)
  C_CAP_CURRENCY         = 11890;   // Currency (Döviz)
  C_CAP_USAGE            = 11352;   // Usage (Kullanım)
  C_CAP_COMPANY          = 10766;   // Company (Şirket)
  C_CAP_BUYING_CONTRACT  = 13716;   // Buying Contract (Alış Kontratı)
  C_CAP_DATE_FROM        = 10747;   // Date From (Başlama Tarihi)
  C_CAP_DATE_TO          = 10748;   // Date To (Bitiş Tarihi)
  C_CAP_SALES_FROM       = 22320;   // Sales Start Date (Satış Başlama)
  C_CAP_SALES_TO         = 22321;   // Sales End Date (Satış Bitiş)
  C_CAP_SIGNED_DATE      = 22224;   // Signed Date (İmzalanma Tarihi)
  C_CAP_STATUS           = 10306;   // Status (Durum)
  C_CAP_HOTEL_STATUS     = 21930;   // Contract Hotel Status (Kontrat Otel Durumu)
  C_CAP_NOTES            = 22327;   // Internal Notes (Dahili Notlar)
  C_CAP_PAYMENT          = 12397;   // Payment (Ödeme)
  C_CAP_PAYMENT_DAY      = 10778;   // Payment Day (Ödeme Günü)
  C_CAP_PAYMENT_DAY_TYPE = 13921;   // Payment Day Type (Ödeme Gün Tipi)
  C_CAP_TOTAL_ROOMS      = 12698;   // Total Rooms (Toplam Oda)
  C_CAP_SELLING_CONTRACT = 13717;   // Selling Contract (Satış Kontratı)
  C_CAP_DAYS_BEFORE      = 22977;   // Day(s) To CheckIn (Giriş Gün)
  C_CAP_NO_SHOW          = 22978;   // NoShow Night(s) (NoShow Gece)
  C_CAP_APPLICATION      = 12054;   // Application (Uygulama)
  C_CAP_PRICING          = 12092;   // Pricing (Fiyatlandırma)
  C_CAP_DURATION         = 11928;   // Duration (Süre)
  C_CAP_CHILDREN         = 13313;   // Children (Çocuk)
  C_CAP_INFANT_AGE       = 10679;   // Age of Infant (Bebek Yaşı)
  C_CAP_MIN_ROOMS        = 22040;   // Min Rooms (Min Oda)
  C_CAP_MIN_STAY         = 14207;   // Minimum Stay (Minimum Konaklama)
  C_CAP_LOADING          = 23713;   // Loading...
  C_ENTITY_CONTRACTS     = 'contracts';
  C_ENTITY_DEFAULTS      = 'contractdefaults';
  C_ENTITY_HOTELS        = 'hotels';
  C_FIELD_CONTRACT       = 'ContractID';
  C_FIELD_COUNTRIES      = 'CountryIDs';
  C_FIELD_CURRENCY       = 'CurrencyID';
  C_FIELD_DATE_FROM      = 'DateFrom';
  C_FIELD_DATE_TO        = 'DateTo';
  C_FIELD_ENTRY_OPEN     = 'EntryOpen';
  C_FIELD_HOTEL          = 'HotelID';
  C_FIELD_HOTEL_SIGNER   = 'HotelSignedBy';
  C_FIELD_HOTEL_SIGNER_2 = 'HotelSignedByEx';
  C_FIELD_INFANT_AGE     = 'InfantAge';
  C_FIELD_ITEMS          = 'items';
  C_FIELD_MARKET         = 'MarketID';
  C_FIELD_OPERATOR       = 'OperatorID';
  C_FIELD_PAYMENT_DAY    = 'PaymentDay';
  C_FIELD_ROW_VERSION    = 'RowVersion';
  C_FIELD_SALES_FROM     = 'SalesFrom';
  C_FIELD_SALES_TO       = 'SalesTo';
  C_FIELD_SEASON         = 'SeasonID';
  C_FIELD_SIGNED         = 'Signed';
  C_FIELD_SIGNED_BY      = 'SignedBy';
  C_KIND_COMPANY         = 'Company';
  C_KIND_NEW_COMPANY     = 'ContractCompany';   // yeni kontratta önerilen şirket ('ContractCompanyID', Sql\093)
  C_KIND_CURRENCY        = 'Currency';
  C_KIND_SEASON          = 'Season';
  C_SOURCE_SELECTED      = 'Selected';   // StartDefaults: kart seçili kontrattan geldi
  // Yeni kontratın başlangıç değerleri: CrudContracts'ın varsayılanları (Sql\093). İki durum da Waiting'dir.
  C_NEW_MAIN             = '{"UsageID":13806,"PaymentID":13914,"PaymentDayID":13919,"PaymentDay":0}';
  C_NEW_DATES            = '{"Status":3,"HotelStatus":3}';
  C_NEW_TERMS            = '{"PricingID":13950,' +
    '"ApplicationID":14129,"DurationID":14170,"ChildrenID":21922,"InfantAge":0,"MinRooms":0,"MinStay":0}';
  C_MESSAGE_DISCARD      = 21600;   // kaydetmeden çıkış
  C_CONFIRM_FOCUS_NO     = 2;
  C_FLAG_ON              = 1;
  C_NO_ID                = 0;
  C_FORMAT_JSON          = 'yyyy-mm-dd';
  C_LAST_TOP             = 20000;   // alTop paneller Top sırasıyla dizilir: alan panellerinin altında kalır
  C_CHOICE_FIELDS: array[0..13] of string = ('SeasonID', 'OperatorID', 'CurrencyID', 'BoardID',
    'UsageID', 'CompanyID', 'PaymentID', 'PaymentDayID', 'PricingID', 'ApplicationID', 'DurationID', 'ChildrenID',
    'Status', 'HotelStatus');
  C_CARD_KINDS: array[0..3] of string = ('Operator', C_KIND_CURRENCY, 'Board', C_KIND_COMPANY);
  C_CANCELLATION_ROWS    = 5;       // eski ekrandaki satır sayısı
  C_MAX_SIGNER           = 80;
  C_LINE_HEIGHT          = 2;
  C_BASE_PPI             = 96;
  C_SHARES_HEIGHT        = 230;     // operatör tablosunun dört satırı ve altındaki alanlar
  // Altı kolonun genişlikleri (96 DPI); alanların arası 8'dir (uFieldPanel).
  C_UNIT_1               = 196;
  C_UNIT_2               = 400;
  C_UNIT_5               = 1012;
  C_MAX_NOTES            = 400;

// Alanın değerini değiştirir ya da ekler. AValue'nun sahibi AJson olur.
procedure SetPair(AJson: TJSONObject; const AName: string; AValue: TJSONValue);
var
  LPair: TJSONPair;
begin
  LPair := AJson.RemovePair(AName);
  LPair.Free;
  AJson.AddPair(AName, AValue);
end;

// Panelin alanlarını JSON nesnesiyle doldurur.
procedure LoadPanel(APanel: TFieldPanel; const AJson: string);
var
  LRoot: TJSONValue;
begin
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    if LRoot is TJSONObject then
      APanel.LoadRow(TJSONObject(LRoot));
  finally
    LRoot.Free;
  end;
end;

{ TfrmContractEdit }

class function TfrmContractEdit.Execute(ASource: TJSONObject; AIsNew: Boolean;
  const AChoices: TArray<TContractChoice>; AShares: TObjectList<TJSONObject>;
  ACancellations: TObjectList<TJSONObject>; const ARemarks: string): Integer;
var
  LForm: TfrmContractEdit;
begin
  LForm := TfrmContractEdit.Create(Application);
  try
    LForm.Setup(ASource, AIsNew, AChoices, AShares, ACancellations, ARemarks);
    if LForm.ShowModal = mrOk then
      Result := LForm.FResultID
    else
      Result := C_NO_ID;
  finally
    LForm.Free;
  end;
end;

procedure TfrmContractEdit.Setup(ASource: TJSONObject; AIsNew: Boolean; const AChoices: TArray<TContractChoice>;
  AShares: TObjectList<TJSONObject>; ACancellations: TObjectList<TJSONObject>; const ARemarks: string);
begin
  FChoices := AChoices;
  if not AIsNew then
  begin
    FSaved      := ASource;
    FContractID := TJsonHelper.Int(ASource, C_FIELD_CONTRACT);
    FEntryOpen  := TJsonHelper.Int(ASource, C_FIELD_ENTRY_OPEN) = C_FLAG_ON;
  end;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  Color := C_NAV_COLOR_CONTENT;
  sbxBody.StyleElements        := sbxBody.StyleElements - [seClient];
  sbxBody.Color                := C_NAV_COLOR_CONTENT;
  sbxBody.UseWheelForScrolling := True;
  TNavPane.ColorPanel(pnlTerms, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlCancellations, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlMarket, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlFlags, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlRemarks, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlFooter, C_NAV_COLOR_CONTENT);
  lblHotel.Font.Color         := C_NAV_COLOR_SUBTLE;
  lblHotelInfo.Font.Color     := C_NAV_COLOR_SUBTLE;
  lblCancellations.Font.Color := C_NAV_COLOR_SUBTLE;
  lblMarket.Font.Color        := C_NAV_COLOR_SUBTLE;
  lblCountries.Font.Color     := C_NAV_COLOR_SUBTLE;
  lblRemarks.Font.Color       := C_NAV_COLOR_SUBTLE;
  lblInfo.Font.Color          := C_NAV_COLOR_SUBTLE;
  chkShareable.Caption    := TLocalizer.Text('Contracts.Shareable', 'Shareable');
  chkSharing.Caption      := TLocalizer.Text('Contracts.SharedAllotment', 'Shared Allotment');
  chkFreeSale.Caption     := TLocalizer.Text('Contracts.TypeFreeSale', 'Free Sale');
  Caption                 := TLocalizer.Caption(C_CAP_CONTRACT_ENTRY, 'Contract Entry') + ' | ';
  if FContractID = C_NO_ID then
    Caption := Caption + TLocalizer.Caption(C_CAP_NEW, 'New')
  else
    Caption := Caption + IntToStr(FContractID);
  // Küçük ekranda pencere görünür alana sığar: önce operatör tablosu kısalır, sonra içerik kaydırılır.
  Width  := Min(Width, Screen.WorkAreaWidth);
  Height := Min(Height, Screen.WorkAreaHeight);
  BuildPanels;
  LoadRecord(ASource);
  FShares.Load(FChoices, AShares);
  FShares.SetOperator(FMain.ChoiceID(C_FIELD_OPERATOR));
  FillCancellations(ACancellations);
  if not AIsNew then
  begin
    mmoRemarks.Text     := ARemarks;
    mmoRemarks.ReadOnly := True;
    mmoRemarks.Color    := C_NAV_COLOR_CONTENT;
  end;
  FDirty := False;
  ShowState;
  // Yeni kontratta girişin açık olup olmadığı önerilerle birlikte okunur.
  if AIsNew and (ASource <> nil) then
    StartDefaults(C_SOURCE_SELECTED)
  else if AIsNew then
    StartDefaults('');
end;

procedure TfrmContractEdit.AddChoice(APanel: TFieldPanel; const AKind: string; ACaptionID: Integer;
  const ACaption: string; AWidth: Integer);
var
  LChoice: TContractChoice;
  LChoices: TArray<TFieldChoice>;
  LName: string;
  LSelectedID: Integer;
begin
  // Durumların alanı türün adıyla aynıdır, diğerlerinin "ID" eki vardır.
  LName := AKind;
  if not AKind.EndsWith('Status') then
    LName := AKind + 'ID';
  LSelectedID := C_NO_ID;
  if FSaved <> nil then
    LSelectedID := TJsonHelper.Int(FSaved, LName);
  LChoices := nil;
  for LChoice in FChoices do
  begin
    if (LChoice.Kind = AKind) and IsEntryChoice(LChoice, LSelectedID) then
      LChoices := LChoices + [TFieldChoice.Create(LChoice.ID, LChoice.Name)];
  end;
  APanel.Add(LName, TLocalizer.Caption(ACaptionID, ACaption), fkChoice, AWidth);
  APanel.SetChoices(LName, LChoices);
end;

procedure TfrmContractEdit.BuildPanels;
var
  LOrder: Integer;

  // Paneller çağrıldıkları sırayla alt alta dizilir; sekme sırası da aynıdır.
  procedure Place(APanel: TPanel);
  begin
    Inc(LOrder);
    APanel.TabOrder := LOrder;
    APanel.Top      := C_LAST_TOP + LOrder;
  end;

  // Bölümler arasındaki ince çizgi
  procedure PlaceLine;
  var
    LLine: TBevel;
  begin
    Inc(LOrder);
    LLine        := TBevel.Create(Self);
    LLine.Shape  := bsTopLine;
    LLine.Height := C_LINE_HEIGHT;
    LLine.Parent := sbxBody;
    LLine.Top    := C_LAST_TOP + LOrder;
    LLine.Align  := alTop;
  end;

  // Pencere büyütülünce satırlar altı birimde kalır, kolonlar bozulmaz.
  function NewFields(AOnChange: TNotifyEvent): TFieldPanel;
  begin
    Result := TFieldPanel.CreateIn(Self, sbxBody, alTop, AOnChange);
    Result.Constraints.MaxWidth := ClientWidth;
  end;

begin
  LOrder := 0;
  // Alanların dizilişi pencerenin genişliğine bağlıdır.
  HandleNeeded;
  sbxBody.HandleNeeded;
  FMain := NewFields(MainChanged);
  AddChoice(FMain, 'Operator', C_CAP_OPERATOR, 'Tour Operator', C_UNIT_2);
  AddChoice(FMain, C_KIND_SEASON, C_CAP_SEASON, 'Season', C_UNIT_1);
  AddChoice(FMain, 'Board', C_CAP_BOARD, 'Board', C_UNIT_1);
  AddChoice(FMain, C_KIND_CURRENCY, C_CAP_CURRENCY, 'Currency', C_UNIT_1);
  AddChoice(FMain, 'Usage', C_CAP_USAGE, 'Usage', C_UNIT_1);
  AddChoice(FMain, C_KIND_COMPANY, C_CAP_COMPANY, 'Company', C_UNIT_2);
  FMain.Add('BuyingContractID', TLocalizer.Caption(C_CAP_BUYING_CONTRACT, 'Buying Contract'), fkInteger, C_UNIT_1);
  AddChoice(FMain, 'Payment', C_CAP_PAYMENT, 'Payment', C_UNIT_1);
  AddChoice(FMain, 'PaymentDay', C_CAP_PAYMENT_DAY_TYPE, 'Payment Day Type', C_UNIT_1);
  FMain.Add(C_FIELD_PAYMENT_DAY, TLocalizer.Caption(C_CAP_PAYMENT_DAY, 'Payment Day'), fkInteger, C_UNIT_1);
  FMain.Arrange;
  // Kayıtlı kontratta bu alanlar revizyondadır.
  if FContractID = C_NO_ID then
  begin
    FDates := NewFields(DatesChanged);
    FDates.Add(C_FIELD_DATE_FROM, TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'), fkDate, C_UNIT_1);
    FDates.Add(C_FIELD_DATE_TO, TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'), fkDate, C_UNIT_1);
    FDates.Add(C_FIELD_SALES_FROM, TLocalizer.Caption(C_CAP_SALES_FROM, 'Sales Start Date'), fkDate, C_UNIT_1);
    FDates.Add(C_FIELD_SALES_TO, TLocalizer.Caption(C_CAP_SALES_TO, 'Sales End Date'), fkDate, C_UNIT_1);
    FDates.Add(C_FIELD_SIGNED, TLocalizer.Caption(C_CAP_SIGNED_DATE, 'Signed Date'), fkDate, C_UNIT_1);
    AddChoice(FDates, 'Status', C_CAP_STATUS, 'Status', C_UNIT_1);
    AddChoice(FDates, 'HotelStatus', C_CAP_HOTEL_STATUS, 'Contract Hotel Status', C_UNIT_1);
    FDates.Add('Notes', TLocalizer.Caption(C_CAP_NOTES, 'Internal Notes'), fkText, C_UNIT_5, C_MAX_NOTES);
    FDates.Arrange;
  end;
  FTermFields := NewFields(TermsChanged);
  AddChoice(FTermFields, 'Pricing', C_CAP_PRICING, 'Pricing', C_UNIT_1);
  AddChoice(FTermFields, 'Application', C_CAP_APPLICATION, 'Application', C_UNIT_1);
  AddChoice(FTermFields, 'Duration', C_CAP_DURATION, 'Duration', C_UNIT_1);
  AddChoice(FTermFields, 'Children', C_CAP_CHILDREN, 'Children', C_UNIT_1);
  FTermFields.Add(C_FIELD_INFANT_AGE, TLocalizer.Caption(C_CAP_INFANT_AGE, 'Age of Infant'), fkDecimal, C_UNIT_1);
  FTermFields.Add('MinStay', TLocalizer.Caption(C_CAP_MIN_STAY, 'Minimum Stay'), fkInteger, C_UNIT_1);
  FTermFields.Add('MinRooms', TLocalizer.Caption(C_CAP_MIN_ROOMS, 'Min Rooms'), fkInteger, C_UNIT_1);
  FTermFields.Add(C_FIELD_SIGNED_BY, TLocalizer.Text('Contracts.SignedBy', 'Signed By'), fkText, C_UNIT_1,
    C_MAX_SIGNER);
  FTermFields.Add(C_FIELD_HOTEL_SIGNER, TLocalizer.Text('Contracts.HotelSignedBy', 'Signed for the Hotel By'),
    fkText, C_UNIT_2, C_MAX_SIGNER);
  FTermFields.Add(C_FIELD_HOTEL_SIGNER_2, TLocalizer.Text('Contracts.HotelSignedByEx', 'Second Signer or E-mail'),
    fkText, C_UNIT_2, C_MAX_SIGNER);
  FTermFields.Arrange;
  Place(pnlMarket);
  PlaceLine;
  Place(FMain);
  PlaceLine;
  if FDates <> nil then
  begin
    Place(FDates);
    PlaceLine;
  end;
  Place(FTermFields);
  Place(pnlFlags);
  PlaceLine;
  Place(pnlTerms);
  FShares := TContractSharePanel.CreateIn(Self, sbxBody, SharesChanged);
  FShares.Align := alTop;
  Place(FShares);
  sbxBodyResize(nil);
end;

// Paylaşan operatörler kalan yeri doldurur; en küçük boyunun altına inmez, o zaman içerik kaydırılır.
procedure TfrmContractEdit.sbxBodyResize(Sender: TObject);
var
  LIndex: Integer;
  LUsed: Integer;
begin
  if FShares = nil then
    Exit;
  LUsed := 0;
  for LIndex := 0 to sbxBody.ControlCount - 1 do
  begin
    if (sbxBody.Controls[LIndex] <> FShares) and sbxBody.Controls[LIndex].Visible then
      Inc(LUsed, sbxBody.Controls[LIndex].Height);
  end;
  FShares.Height := Max(sbxBody.ClientHeight - LUsed, MulDiv(C_SHARES_HEIGHT, CurrentPPI, C_BASE_PPI));
end;

function TfrmContractEdit.HasChoice(const AKind: string; AID: Integer): Boolean;
var
  LChoice: TContractChoice;
begin
  Result := False;
  for LChoice in FChoices do
  begin
    if (LChoice.Kind = AKind) and (LChoice.ID = AID) and IsEntryChoice(LChoice, C_NO_ID) then
      Result := True;
  end;
end;

// Süren ya da gelecek sezon olduğu gibi kalır. Bitmiş sezonun yerine aynı türün (kodun ilk harfi: S yaz, W kış)
// ondan sonra başlayan ve bitmemiş ilk sezonu gelir; yoksa sezon boş kalır.
function TfrmContractEdit.NewSeasonID(ASeasonID: Integer): Integer;
var
  LChoice: TContractChoice;
  LCode: string;
  LEnd: string;
  LFrom: string;
begin
  Result := ASeasonID;
  if HasChoice(C_KIND_SEASON, ASeasonID) then
    Exit;
  Result := C_NO_ID;
  LCode  := '';
  LEnd   := '';
  LFrom  := '';
  for LChoice in FChoices do
  begin
    if (LChoice.Kind = C_KIND_SEASON) and (LChoice.ID = ASeasonID) then
    begin
      LCode := Copy(LChoice.Code, 1, 1);
      LEnd  := LChoice.DateTo;
    end;
  end;
  if LCode = '' then
    Exit;
  for LChoice in FChoices do
  begin
    if (LChoice.Kind = C_KIND_SEASON) and IsEntryChoice(LChoice, C_NO_ID) and LChoice.Code.StartsWith(LCode) and
      (LChoice.DateFrom > LEnd) and ((LFrom = '') or (LChoice.DateFrom < LFrom)) then
    begin
      LFrom  := LChoice.DateFrom;
      Result := LChoice.ID;
    end;
  end;
end;

// Seçili kontrattan yeni kontratın kartı; çağıran serbest bırakır. Alış kontratı bağı taşınmaz, listede olmayan
// (ör. pasif) değer boş kalır.
function TfrmContractEdit.NewCard(ASource: TJSONObject): TJSONObject;
var
  LKind: string;
begin
  Result := ASource.Clone as TJSONObject;
  SetPair(Result, C_FIELD_SEASON, TJSONNumber.Create(NewSeasonID(TJsonHelper.Int(ASource, C_FIELD_SEASON))));
  SetPair(Result, 'BuyingContractID', TJSONNull.Create);
  SetPair(Result, 'SellingContractID', TJSONNumber.Create(C_NO_ID));
  for LKind in C_CARD_KINDS do
  begin
    if not HasChoice(LKind, TJsonHelper.Int(ASource, LKind + 'ID')) then
      SetPair(Result, LKind + 'ID', TJSONNumber.Create(C_NO_ID));
  end;
end;

procedure TfrmContractEdit.LoadCard(ACard: TJSONObject);
begin
  FHotelID      := TJsonHelper.Int(ACard, C_FIELD_HOTEL);
  FRowVersion   := TJsonHelper.Str(ACard, C_FIELD_ROW_VERSION);
  edtHotel.Text := TJsonHelper.Str(ACard, 'HotelName');
  ShowHotelInfo(ACard);
  FMain.LoadRow(ACard);
  FTermFields.LoadRow(ACard);
  chkExporting.Checked     := TJsonHelper.Int(ACard, 'IsExporting') = C_FLAG_ON;
  chkDirectPayment.Checked := TJsonHelper.Int(ACard, 'IsDirectPayment') = C_FLAG_ON;
  chkShareable.Checked     := TJsonHelper.Int(ACard, 'IsShareable') = C_FLAG_ON;
  chkSharing.Checked       := TJsonHelper.Int(ACard, 'IsSharing') = C_FLAG_ON;
  chkFreeSale.Checked      := TJsonHelper.Int(ACard, 'IsFreeSale') = C_FLAG_ON;
  ShowMarket(TJsonHelper.Int(ACard, C_FIELD_MARKET), TJsonHelper.Str(ACard, C_FIELD_COUNTRIES));
end;

// Kurulumun önerdiği şirket (093'ün 'ContractCompany' satırı); satır yoksa ya da şirket pasifse kutu boş kalır.
procedure TfrmContractEdit.SuggestCompany;
var
  LChoice: TContractChoice;
begin
  for LChoice in FChoices do
  begin
    if (LChoice.Kind = C_KIND_NEW_COMPANY) and HasChoice(C_KIND_COMPANY, LChoice.ID) then
      FMain.SetChoiceID(C_KIND_COMPANY + 'ID', LChoice.ID);
  end;
end;

procedure TfrmContractEdit.LoadRecord(ASource: TJSONObject);
var
  LCard: TJSONObject;
begin
  btnHotel.Visible := FSaved = nil;
  if FDates <> nil then
    LoadPanel(FDates, C_NEW_DATES);
  if FSaved <> nil then
    LoadCard(FSaved)
  else if ASource <> nil then
  begin
    LCard := NewCard(ASource);
    try
      LoadCard(LCard);
    finally
      LCard.Free;
    end;
  end
  else
  begin
    LoadPanel(FMain, C_NEW_MAIN);
    LoadPanel(FTermFields, C_NEW_TERMS);
    SuggestCompany;
    ShowMarket(C_NO_ID, '');
  end;
end;

// Bilgi satırı: otelin toplam odası ve bu alış kontratına bağlı satış kontratı. ARow nil ise boşalır.
procedure TfrmContractEdit.ShowHotelInfo(ARow: TJSONObject);
var
  LText: string;
begin
  LText := '';
  if (ARow <> nil) and (TJsonHelper.Int(ARow, 'TotalRooms') > 0) then
    LText := Format('%s: %s', [TLocalizer.Caption(C_CAP_TOTAL_ROOMS, 'Total Rooms'),
      TJsonHelper.Str(ARow, 'TotalRooms')]);
  if (ARow <> nil) and (TJsonHelper.Int(ARow, 'SellingContractID') > 0) then
  begin
    if LText <> '' then
      LText := LText + ' | ';
    LText := LText + Format('%s: %s', [TLocalizer.Caption(C_CAP_SELLING_CONTRACT, 'Selling Contract'),
      TJsonHelper.Str(ARow, 'SellingContractID')]);
  end;
  lblHotelInfo.Caption := LText;
end;

{ İptal kuralları ve paylaşımlar }

procedure TfrmContractEdit.FillCancellations(ACancellations: TObjectList<TJSONObject>);
var
  LIndex: Integer;
  LCount: Integer;
begin
  LCount := 0;
  if ACancellations <> nil then
    LCount := ACancellations.Count;
  grdCancellations.RowCount    := Max(LCount, C_CANCELLATION_ROWS) + 1;
  grdCancellations.Cells[0, 0] := TLocalizer.Caption(C_CAP_DAYS_BEFORE, 'Day(s) To CheckIn');
  grdCancellations.Cells[1, 0] := TLocalizer.Caption(C_CAP_NO_SHOW, 'NoShow Night(s)');
  for LIndex := 0 to LCount - 1 do
  begin
    grdCancellations.Cells[0, LIndex + 1] := TJsonHelper.Str(ACancellations[LIndex], 'DaysBefore');
    grdCancellations.Cells[1, LIndex + 1] := TJsonHelper.Str(ACancellations[LIndex], 'Nights');
  end;
end;

procedure TfrmContractEdit.grdCancellationsSetEditText(Sender: TObject; ACol, ARow: LongInt; const Value: string);
begin
  FCancellationsDirty := True;
  FDirty              := True;
end;

procedure TfrmContractEdit.SharesChanged(Sender: TObject);
begin
  FDirty := True;
end;

// Boş hücre 0'dır; iki hücresi de boş ya da 0 olan satır atlanır. Değişmemişse AJson boştur.
function TfrmContractEdit.TryReadCancellations(out AJson: string; out AMessage: string): Boolean;
var
  LDays: Integer;
  LItem: TJSONObject;
  LItems: TJSONArray;
  LNights: Integer;
  LRow: Integer;

  function TryCell(ACol: Integer; ALine: Integer; out AValue: Integer): Boolean;
  var
    LText: string;
  begin
    AValue := 0;
    LText  := Trim(grdCancellations.Cells[ACol, ALine]);
    Result := (LText = '') or (TryStrToInt(LText, AValue) and (AValue >= 0) and (AValue <= High(SmallInt)));
  end;

begin
  AJson    := '';
  AMessage := '';
  Result   := True;
  if not FCancellationsDirty and (FContractID <> C_NO_ID) then
    Exit;
  LItems := TJSONArray.Create;
  try
    for LRow := 1 to grdCancellations.RowCount - 1 do
    begin
      if not TryCell(0, LRow, LDays) or not TryCell(1, LRow, LNights) then
        AMessage := Format(TLocalizer.Text('Fields.Invalid', 'Check the value of "%s".'),
          [lblCancellations.Caption])
      else if (LDays > 0) or (LNights > 0) then
      begin
        LItem := TJSONObject.Create;
        LItems.AddElement(LItem);
        LItem.AddPair('DaysBefore', TJSONNumber.Create(LDays));
        LItem.AddPair('Nights', TJSONNumber.Create(LNights));
      end;
    end;
    Result := AMessage = '';
    if Result then
      AJson := LItems.ToJSON;
  finally
    LItems.Free;
  end;
end;

{ Pazar ve ülkeler }

procedure TfrmContractEdit.ShowMarket(AMarketID: Integer; const ACountryIDs: string);
begin
  FMarketID      := AMarketID;
  edtMarket.Text := TContractMarkets.MarketName(FChoices, AMarketID);
  TContractMarkets.Fill(clbCountries, FChoices, AMarketID, ACountryIDs);
end;

// Eski sistemdeki gibi seçilen pazarın bütün ülkeleri işaretlenir; yeni kontratta dövizi de önerilir.
procedure TfrmContractEdit.btnMarketClick(Sender: TObject);
var
  LMarketID: Integer;
begin
  if FBusy then
    Exit;
  LMarketID := FMarketID;
  if TContractMarkets.Pick(FChoices, LMarketID) then
  begin
    FDirty := True;
    ShowMarket(LMarketID, TContractMarkets.CountryIDs(FChoices, LMarketID));
    if FContractID = C_NO_ID then
      StartDefaults(C_FIELD_MARKET);
  end;
end;

procedure TfrmContractEdit.clbCountriesClickCheck(Sender: TObject);
begin
  FDirty := True;
end;

{ Öneriler }

procedure TfrmContractEdit.DatesChanged(Sender: TObject);
begin
  FDirty := True;
  // Eski sistemdeki gibi satış, konaklama ile birlikte biter.
  if SameText(FDates.LastField, C_FIELD_DATE_TO) then
    FDates.SetDate(C_FIELD_SALES_TO, FDates.Value(C_FIELD_DATE_TO));
end;

procedure TfrmContractEdit.TermsChanged(Sender: TObject);
begin
  FDirty := True;
end;

procedure TfrmContractEdit.MainChanged(Sender: TObject);
var
  LField: string;
begin
  FDirty := True;
  LField := FMain.LastField;
  if SameText(LField, C_FIELD_OPERATOR) then
    FShares.SetOperator(FMain.ChoiceID(C_FIELD_OPERATOR));
  if (FContractID = C_NO_ID) and (SameText(LField, C_FIELD_SEASON) or SameText(LField, C_FIELD_OPERATOR)) then
    StartDefaults(LField);
end;

procedure TfrmContractEdit.btnHotelClick(Sender: TObject);
var
  LHotelID: Integer;
  LLookup: TEntityLookup;
  LRow: TEntityLookupRow;
begin
  if FBusy then
    Exit;
  LLookup              := Default(TEntityLookup);
  LLookup.TargetEntity := C_ENTITY_HOTELS;
  LHotelID             := FHotelID;
  if TfrmEntityPicker.Execute(LLookup, TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'), LHotelID) then
  begin
    FHotelID := LHotelID;
    FDirty   := True;
    if FHotelID = C_NO_ID then
      edtHotel.Text := ''
    else if TEntityLookups.TryRow(LLookup, FHotelID, LRow) then
      edtHotel.Text := LRow.Name
    else
      edtHotel.Text := Format('#%d', [FHotelID]);
    ShowHotelInfo(nil);
    if FHotelID <> C_NO_ID then
      StartDefaults(C_FIELD_HOTEL);
  end;
end;

// ASource: değişen alan; yalnızca onun önerileri uygulanır.
procedure TfrmContractEdit.StartDefaults(const ASource: string);
var
  LClient: THVApiClient;
  LFilterJson: string;
  LMarketID: Integer;
  LSelf: TfrmContractEdit;
  LSource: string;
begin
  if FBusy then
    Exit;
  LMarketID := C_NO_ID;
  if SameText(ASource, C_FIELD_MARKET) then
    LMarketID := FMarketID;
  LFilterJson := Format('{"Language":"%s","SeasonID":%d,"OperatorID":%d,"HotelID":%d,"MarketID":%d}',
    [TLocalizer.Language, FMain.ChoiceID(C_FIELD_SEASON), FMain.ChoiceID(C_FIELD_OPERATOR), FHotelID, LMarketID]);
  LClient := TAppContext.Client;
  LSelf   := Self;
  LSource := ASource;
  FBusy   := True;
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
        LResult := LClient.EntityList(C_ENTITY_DEFAULTS, LFilterJson);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          LSelf.DefaultsLoaded(LResult, LError, LSource);
        end);
    end);
end;

procedure TfrmContractEdit.DefaultsLoaded(const AJson: string; const AError: string; const ASource: string);
var
  LItems: TJSONValue;
  LRoot: TJSONValue;
begin
  FBusy := False;
  if AError = '' then
  begin
    LRoot := TJSONObject.ParseJSONValue(AJson);
    try
      LItems := nil;
      if LRoot is TJSONObject then
        LItems := TJsonHelper.Find(TJSONObject(LRoot), C_FIELD_ITEMS);
      if (LItems is TJSONArray) and (TJSONArray(LItems).Count > 0) and
        (TJSONArray(LItems).Items[0] is TJSONObject) then
        ApplyDefaults(TJSONObject(TJSONArray(LItems).Items[0]), ASource)
      else
        ShowState;
    finally
      LRoot.Free;
    end;
  end
  else
  begin
    ShowState;
    lblInfo.Caption := AError;
  end;
end;

// Kartta boş olan değer kutudakini silmez.
procedure TfrmContractEdit.ApplyDefaults(ARow: TJSONObject; const ASource: string);

  procedure ApplyChoice(APanel: TFieldPanel; const AField: string);
  var
    LID: Integer;
  begin
    LID := TJsonHelper.Int(ARow, AField);
    if LID <> C_NO_ID then
      APanel.SetChoiceID(AField, LID);
  end;

  // Metin ve sayı kutuları panelin kendi kaydı üzerinden değişir.
  procedure ApplyTexts(APanel: TFieldPanel; const AFields: TArray<string>);
  var
    LField: string;
    LJson: TJSONObject;
  begin
    LJson := TJSONObject.Create;
    try
      APanel.WriteTo(LJson);
      for LField in AFields do
      begin
        if TJsonHelper.Str(ARow, LField) <> '' then
          SetPair(LJson, LField, TJSONString.Create(TJsonHelper.Str(ARow, LField)));
      end;
      APanel.LoadRow(LJson);
    finally
      LJson.Free;
    end;
  end;

  procedure ApplySeason;
  var
    LFrom: TDateTime;
    LToday: string;
  begin
    // Kartında tarihi olmayan sezonda kutular olduğu gibi kalır.
    if not TryISO8601ToDate(TJsonHelper.Str(ARow, C_FIELD_DATE_FROM), LFrom) then
      Exit;
    // Satış ve imza bugündür; konaklamadan sonra olamaz (sunucu 21507 ve 22328).
    LToday := FormatDateTime(C_FORMAT_JSON, Min(Date, LFrom));
    FDates.SetDate(C_FIELD_DATE_FROM, TJsonHelper.Str(ARow, C_FIELD_DATE_FROM));
    FDates.SetDate(C_FIELD_DATE_TO, TJsonHelper.Str(ARow, C_FIELD_DATE_TO));
    FDates.SetDate(C_FIELD_SALES_FROM, LToday);
    FDates.SetDate(C_FIELD_SALES_TO, TJsonHelper.Str(ARow, C_FIELD_DATE_TO));
    FDates.SetDate(C_FIELD_SIGNED, LToday);
  end;

  procedure ShowHotel;
  begin
    ShowHotelInfo(ARow);
    if TJsonHelper.Int(ARow, 'RoomCount') = 0 then
      lblInfo.Caption := TLocalizer.Text('Contracts.HotelWithoutRooms',
        'The hotel has no active room; a contract cannot be saved for it.');
  end;

  // Seçili kontrattan açılan yeni kontratın tarihleri ve paylaşan operatörleri; kullanıcının değişikliği sayılmaz.
  procedure ApplySelected;
  var
    LDirty: Boolean;
  begin
    LDirty := FDirty;
    ApplySeason;
    ShowHotel;
    FShares.CheckOperators(TJsonHelper.Str(ARow, 'ShareOperatorIDs'));
    FDirty := LDirty;
  end;

var
  LMarketID: Integer;
begin
  FEntryOpen := TJsonHelper.Int(ARow, C_FIELD_ENTRY_OPEN) = C_FLAG_ON;
  ShowState;
  if SameText(ASource, C_SOURCE_SELECTED) then
    ApplySelected
  else if SameText(ASource, C_FIELD_SEASON) then
    ApplySeason
  else if SameText(ASource, C_FIELD_HOTEL) then
  begin
    ApplyTexts(FTermFields, [C_FIELD_HOTEL_SIGNER, C_FIELD_HOTEL_SIGNER_2, C_FIELD_INFANT_AGE]);
    ShowHotel;
  end
  else if ASource <> '' then
  begin
    if SameText(ASource, C_FIELD_OPERATOR) then
    begin
      ApplyTexts(FTermFields, [C_FIELD_SIGNED_BY]);
      ApplyTexts(FMain, [C_FIELD_PAYMENT_DAY]);
      FShares.CheckOperators(TJsonHelper.Str(ARow, 'ShareOperatorIDs'));
      LMarketID := TJsonHelper.Int(ARow, C_FIELD_MARKET);
      if LMarketID <> C_NO_ID then
        ShowMarket(LMarketID, TJsonHelper.Str(ARow, C_FIELD_COUNTRIES));
      ApplyChoice(FMain, 'UsageID');
      ApplyChoice(FTermFields, 'ApplicationID');
      ApplyChoice(FMain, 'PaymentID');
      ApplyChoice(FMain, 'PaymentDayID');
    end;
    // Pazarın dövizi operasyonel değilse önerilmez, kutudaki kalır.
    if HasChoice(C_KIND_CURRENCY, TJsonHelper.Int(ARow, C_FIELD_CURRENCY)) then
      ApplyChoice(FMain, C_FIELD_CURRENCY);
  end;
end;

{ Kayıt }

procedure TfrmContractEdit.ShowState;
begin
  lblInfo.Caption := '';
  if not FEntryOpen then
    lblInfo.Caption := TLocalizer.Text('Contracts.EntryClosed',
      'Contracts are still entered in the old system. The record cannot be saved yet.')
  else if FContractID <> C_NO_ID then
    lblInfo.Caption := TLocalizer.Text('Contracts.DatesOnRevision',
      'Dates, status and notes are changed on the Revisions tab.');
  UpdateState;
end;

procedure TfrmContractEdit.UpdateState;
begin
  btnSave.Enabled   := FEntryOpen and not FBusy;
  btnCancel.Enabled := not FBusy;
  btnHotel.Enabled  := not FBusy;
  btnMarket.Enabled := not FBusy;
  // Öneriler beklenirken başka alan değişirse onun önerisi atlanırdı.
  FMain.Editable := not FBusy;
end;

procedure TfrmContractEdit.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Yanıt pencereye döneceği için istek sürerken pencere kapatılmaz.
  CanClose := not FBusy;
  if CanClose and FEntryOpen and FDirty and (ModalResult <> mrOk) then
    CanClose := TfrmMessage.Confirm(C_MESSAGE_DISCARD, C_CONFIRM_FOCUS_NO,
      TLocalizer.Message(C_MESSAGE_DISCARD, 'There are unsaved changes. Discard them?'));
end;

function TfrmContractEdit.TryValidate(out AMessage: string): Boolean;
var
  LJson: string;
begin
  AMessage := '';
  if FHotelID = C_NO_ID then
    AMessage := TLocalizer.Text('Contracts.HotelRequired', 'Select the hotel.')
  else if TContractMarkets.CheckedIDs(clbCountries) = '' then
    AMessage := TLocalizer.Text('Contracts.CountryRequired', 'Select at least one country.');
  Result := (AMessage = '') and FMain.TryValidate(AMessage) and
    ((FDates = nil) or FDates.TryValidate(AMessage)) and FTermFields.TryValidate(AMessage) and
    FShares.TryValidate(AMessage) and TryReadCancellations(LJson, AMessage);
end;

function TfrmContractEdit.DataJson: string;
var
  LField: string;
  LJson: TJSONObject;
  LMessage: string;
  LText: string;
  LVersion: Int64;
begin
  LJson := TJSONObject.Create;
  try
    FMain.WriteTo(LJson);
    FTermFields.WriteTo(LJson);
    if FDates <> nil then
    begin
      FDates.WriteTo(LJson);
      LJson.AddPair('Remarks', TrimRight(mmoRemarks.Text));
    end;
    // Seçilmemiş liste gönderilmez: zorunluysa sunucu eksik alanı söyler, değilse varsayılanını kullanır.
    for LField in C_CHOICE_FIELDS do
    begin
      if TJsonHelper.Int(LJson, LField) = C_NO_ID then
        LJson.RemovePair(LField).Free;
    end;
    if FMarketID <> C_NO_ID then
      LJson.AddPair(C_FIELD_MARKET, TJSONNumber.Create(FMarketID));
    // Boş kutu alış kontratı bağını kaldırır.
    if FMain.Value('BuyingContractID') = '' then
      SetPair(LJson, 'BuyingContractID', TJSONNumber.Create(C_NO_ID));
    LJson.AddPair(C_FIELD_HOTEL, TJSONNumber.Create(FHotelID));
    LJson.AddPair('IsExporting', TJSONNumber.Create(Ord(chkExporting.Checked)));
    LJson.AddPair('IsDirectPayment', TJSONNumber.Create(Ord(chkDirectPayment.Checked)));
    LJson.AddPair('IsShareable', TJSONNumber.Create(Ord(chkShareable.Checked)));
    LJson.AddPair('IsSharing', TJSONNumber.Create(Ord(chkSharing.Checked)));
    LJson.AddPair('IsFreeSale', TJSONNumber.Create(Ord(chkFreeSale.Checked)));
    LJson.AddPair(C_FIELD_COUNTRIES, TContractMarkets.CheckedIDs(clbCountries));
    // Değişmeyen bölüm gönderilmez, sunucuda olduğu gibi kalır.
    LText := FShares.ChangesJson(FContractID = C_NO_ID);
    if LText <> '' then
      LJson.AddPair('Shares', LText);
    if TryReadCancellations(LText, LMessage) and (LText <> '') then
      LJson.AddPair('Cancellations', LText);
    if (FContractID <> C_NO_ID) and TryStrToInt64(FRowVersion, LVersion) then
      LJson.AddPair(C_FIELD_ROW_VERSION, TJSONNumber.Create(LVersion));
    Result := LJson.ToJSON;
  finally
    LJson.Free;
  end;
end;

procedure TfrmContractEdit.btnSaveClick(Sender: TObject);
var
  LMessage: string;
begin
  if FBusy or not FEntryOpen then
    Exit;
  if TryValidate(LMessage) then
    StartSave(DataJson)
  else
    lblInfo.Caption := LMessage;
end;

procedure TfrmContractEdit.StartSave(const ADataJson: string);
var
  LClient: THVApiClient;
  LContractID: Integer;
  LDataJson: string;
  LSelf: TfrmContractEdit;
begin
  LClient     := TAppContext.Client;
  LContractID := FContractID;
  LDataJson   := ADataJson;
  LSelf       := Self;
  FBusy       := True;
  lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  UpdateState;
  TTask.Run(
    procedure
    var
      LError: string;
      LSavedID: Integer;
    begin
      LError   := '';
      LSavedID := C_NO_ID;
      try
        LSavedID := LClient.EntitySave(C_ENTITY_CONTRACTS, LContractID, LDataJson);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          LSelf.SaveFinished(LSavedID, LError);
        end);
    end);
end;

procedure TfrmContractEdit.SaveFinished(AID: Integer; const AError: string);
begin
  FBusy           := False;
  lblInfo.Caption := AError;
  lblInfo.Hint    := AError;
  UpdateState;
  if AError = '' then
  begin
    FResultID   := AID;
    ModalResult := mrOk;
  end;
end;

end.
