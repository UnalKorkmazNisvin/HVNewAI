unit fContractAction;

interface

uses
  System.Classes,
  System.Generics.Collections,
  System.JSON,
  Vcl.ComCtrls,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.StdCtrls,
  uContractTexts,
  uContractTickPanel,
  uFieldPanel;

type
  /// Kontrat aksiyonunun kayıt penceresi (form 10244, Special Offer için 10245; Sql\102 CrudContractActions). Üstte
  /// aksiyonun kartı, altta geçerli olduğu odalar, operatörler, EB ödemeleri ve birlikte kullanılamayan aksiyonlar;
  /// hepsi tek kayıtta yazılır. Kartın alanları türe göredir; tür yeni aksiyonda önce seçilir, sonradan değişmez.
  /// Bir tarafın ilk ödeme satırında oran ya da ödeme tarihi değiştiyse kayıtta diğer operatörlere de uygulanması
  /// sorulur. Ortak operatörler (C_JOINT_GROUP) birlikte işaretlenir.
  /// Değişmeyen alan ve parça gönderilmez. Varsayılanlar ve kurallar eski aksiyon penceresininkilerdir.
  TfrmContractAction = class(TForm)
    pgcParts: TPageControl;
    tabRooms: TTabSheet;
    tabOperators: TTabSheet;
    tabPayments: TTabSheet;
    tabCombos: TTabSheet;
    pnlFooter: TPanel;
    lblInfo: TLabel;
    btnSave: TButton;
    btnCancel: TButton;
    procedure btnSaveClick(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormShow(Sender: TObject);
  strict private
    FActionID: Integer;
    FBusy: Boolean;
    FCard: TFieldPanel;
    /// Kartın açılıştaki değerleri (CardJson): kaydederken yalnızca değişen alanlar gönderilir.
    FCardBefore: string;
    FCategoryID: Integer;
    FChoices: TArray<TContractChoice>;
    FCombos: TContractTickPanel;
    FContract: TJSONObject;
    FEntryOpen: Boolean;
    /// Alanların başlıkları (alan adıyla); kutusu FocusControl'dür.
    FLabels: TDictionary<string, TLabel>;
    FLoaded: Boolean;
    FOperators: TContractTickPanel;
    FPayments: TContractTickPanel;
    FRooms: TContractTickPanel;
    FRowVersion: string;
    FSavedID: Integer;
    procedure AddChoice(const AName: string; const ACaption: string; AWidth: Integer;
      const AChoices: TArray<TFieldChoice>);
    procedure AddField(const AName: string; const ACaption: string; AKind: TFieldKind; AWidth: Integer;
      AMaxLength: Integer = 0);
    procedure AddFields;
    procedure ApplyLists(const AJson: string);
    procedure BuildParts;
    procedure CardChanged(Sender: TObject);
    function CardJson: TJSONObject;
    function CheckCard: string;
    function CheckDates: string;
    procedure EnableField(const AName: string; AEnabled: Boolean);
    procedure FillAffecting;
    function HasField(const AName: string): Boolean;
    function KindChoices(const AKind: string; AWithNone: Boolean): TArray<TFieldChoice>;
    procedure ListsLoaded(const AJson: string; const AError: string);
    procedure LoadCard(AAction: TJSONObject);
    function NewAction: TJSONObject;
    function NumberOf(const AName: string): Double;
    procedure OperatorsChanged(Sender: TObject);
    procedure OfferPayments;
    function OperatorsJson: string;
    function PaymentsJson: string;
    procedure RelationChanged;
    procedure SaveFinished(AID: Integer; const AError: string);
    procedure SetFieldText(const AName: string; const AText: string);
    procedure Setup(AContract: TJSONObject; const AChoices: TArray<TContractChoice>; AActionID: Integer;
      ACategoryID: Integer; AEntryOpen: Boolean);
    procedure ShowDateTitles;
    procedure ShowPaymentRows;
    procedure StartLoad;
    procedure StartSave(const ADataJson: string);
    function TickedJson(APanel: TContractTickPanel): string;
    function TryBuildData(out ADataJson: string; out AMessage: string): Boolean;
    function TryStayPay(out AJson: string): Boolean;
    procedure UpdateFields;
    procedure UpdateState;
    function SpreadPayments(AApply: Boolean): Boolean;
    class procedure AddOwnValues(AItem: TJSONObject; const AFields: TArray<TTickField>; ARow: TTickRow); static;
    class function CategoryOrder(ACategoryID: Integer): Integer; static;
    class function IsEarlyBooking(ACategoryID: Integer): Boolean; static;
    class function OwnText(const AValue: string; const ACardValue: string): string; static;
    class function PickCategory(const AChoices: TArray<TContractChoice>; out ACategoryID: Integer): Boolean; static;
  public
    destructor Destroy; override;
    /// AContract: kontratın kartı; AActionID 0 ise yeni aksiyon. ACategoryID: aksiyonun türü; yeni aksiyonda 0 ise
    /// önce tür sorulur. Kaydedilen aksiyonun numarasını döndürür; vazgeçildiyse 0.
    class function Execute(AContract: TJSONObject; const AChoices: TArray<TContractChoice>; AActionID: Integer;
      ACategoryID: Integer; AEntryOpen: Boolean): Integer; static;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows,
  System.DateUtils,
  System.Math,
  System.SysUtils,
  System.Threading,
  fEntityPicker,
  fMessage,
  uApiClient,
  uAppContext,
  uAppTheme,
  uEntityDefs,
  uEntityLookups,
  uJsonHelper,
  uLocalizer,
  uNavPane;

const
  C_CAP_YES            = 10002;   // Yes (Evet)
  C_CAP_NO             = 10003;   // No (Hayır)
  C_CAP_NONE           = 15158;   // None (Yok)
  C_CAP_LOADING        = 23713;   // Loading...
  C_CAP_NOTES          = 10243;   // Notes (Notlar)
  C_CAP_STATUS         = 10306;   // Status (Durum)
  C_CAP_BOARD          = 10550;   // Board (Pansiyon)
  C_CAP_SUB_CATEGORY   = 10911;   // Sub Category (Alt Kategori)
  C_CAP_PAYMENT_RATE   = 10939;   // Payment Rate (Ödeme Oranı)
  C_CAP_CATEGORY       = 11923;   // Category (Kategori)
  C_CAP_APPLICATION    = 12054;   // Application (Uygulama)
  C_CAP_OPTIONS        = 12069;   // Options (Opsiyonlar)
  C_CAP_CODE           = 10615;   // Code (Kodu)
  C_CAP_AMOUNT         = 12105;   // Amount (Tutar)
  C_CAP_AGE            = 13314;   // Age (Yaş)
  C_CAP_CHILD          = 12276;   // Child (Çocuk)
  C_CAP_BUYING         = 12386;   // Buying (Alış)
  C_CAP_SELLING        = 12387;   // Selling (Satış)
  C_CAP_EXPORTABLE     = 12714;   // Exportable (Export Edilebilir)
  C_CAP_EXPORT         = 12985;   // Export
  C_CAP_AMOUNT_TYPES   = 13342;   // Amount Types (Tutar Tipi)
  C_CAP_AFFECTING      = 13961;   // Type of Affecting (Etki Tipi)
  C_CAP_CALCULATION    = 14007;   // Calculation Order (Hesaplama Sırası)
  C_CAP_CHILD_FROM     = 14059;   // Child Age From (Çocuk - Yaşından)
  C_CAP_CHILD_TO       = 14061;   // Child Age To (Yaşına kadar)
  C_CAP_COMBINATIONS   = 14075;   // Combinations (Kombinasyonlar)
  C_CAP_STAY_FROM      = 14091;   // Stay Starts (Konaklama Başlama)
  C_CAP_STAY_TO        = 14092;   // Stay Ends (Konaklama Bitiş)
  C_CAP_ARRIVAL_FROM   = 14093;   // Arrival Starts (Giriş Başlama)
  C_CAP_ARRIVAL_TO     = 14094;   // Arrival Ends (Giriş Bitiş)
  C_CAP_STAY           = 14415;   // Stay (Kal)
  C_CAP_PAY            = 14422;   // Pay (Öde)
  C_CAP_PAYMENTS       = 14652;   // Payments (Ödemeler)
  C_CAP_ROOM           = 10691;   // Room (Oda)
  C_CAP_ROOMS          = 19238;   // Rooms (Odalar)
  C_CAP_OPERATOR       = 10035;   // Tour Operator (Tur Operatörü)
  C_CAP_OPERATORS      = 20236;   // Tour Operators (Tur Operatörleri)
  C_CAP_TAKEN          = 22079;   // Taken Method (Alınan Yöntem)
  C_CAP_DAY            = 22223;   // Age/ Day (Yaş/ Gün)
  C_CAP_SIGNED         = 22224;   // Signed Date (İmzalanma Tarihi)
  C_CAP_EXPORT_ORDER   = 22227;   // Export Order (Export Sırası)
  C_CAP_SALES_FROM     = 22320;   // Sales Start Date (Satış Başlama)
  C_CAP_SALES_TO       = 22321;   // Sales End Date (Satış Bitiş)
  C_CAP_DEPARTURE_FROM = 22337;   // Departure Starts (Çıkış Başlama)
  C_CAP_DEPARTURE_TO   = 22338;   // Departure Ends (Çıkış Bitiş)
  C_CAP_PAYMENT_DATE   = 22350;   // Payment Date (Ödeme Tarihi)
  C_CAP_COMBINATION    = 22435;   // Combination Methods (Kombinasyon Yöntemi)
  C_CAP_MAX_DAY        = 22577;   // Max Day (Max Gün)
  C_CAP_MIN_DAY        = 22578;   // Min Day (Min Gün)
  C_CAP_OVERLAPPING    = 23333;   // Overlapping (Çakıştırılabilir)
  C_CAP_CONDITION      = 23925;   // Condition (Koşul)
  // Eski aksiyon penceresinin iletileri
  C_MSG_AGE            = 21010;
  C_MSG_AMOUNT         = 23071;
  C_MSG_CALCULATION    = 23073;
  C_MSG_EXPORT_ORDER   = 23074;
  C_MSG_CHILD_PLACE    = 23269;
  C_MSG_ALL_OPERATORS  = 22479;
  C_MSG_PAYMENT_DATE   = 23432;
  // Aksiyonun türü (Commons)
  C_DURATION           = 14106;
  C_EB_TURBO           = 14107;
  C_EB_NORMAL          = 14108;
  C_BOARD_DIFFERENCE   = 14109;
  C_SENIOR             = 14113;
  C_HONEYMOON          = 14114;
  C_COMPANY_CARD       = 14115;
  C_SPECIAL_OFFER      = 14116;
  C_COMPULSORY         = 14117;
  C_EXPEDIENT          = 14123;
  C_GROUP_REDUCTION    = 22317;
  // Yeni aksiyonda seçilebilen türler. Diğer eski türlerin (manzara ve özellik farkı, haftanın günleri, özel uygulama,
  // detaylı türler) koşulu yeni sistemde tutulmaz.
  C_NEW_CATEGORIES: array[0..10] of Integer = (C_EB_NORMAL, C_EB_TURBO, C_SPECIAL_OFFER, C_DURATION,
    C_BOARD_DIFFERENCE, C_COMPULSORY, C_SENIOR, C_HONEYMOON, C_COMPANY_CARD, C_EXPEDIENT, C_GROUP_REDUCTION);
  C_APPLY_ARRIVAL      = 14128;
  C_APPLY_STAY         = 14129;
  C_APPLY_DEPARTURE    = 14131;
  C_APPLY_FIRST_LAST   = 14132;
  C_AMOUNT_PERCENT     = 14041;
  C_AFFECT_REDUCED     = 13975;   // Will be Reduced (-): yüzdenin ilk etkisi
  C_AFFECT_ADDED       = 13976;   // Will be Added (+)
  C_TAKEN_BEFORE       = 14309;   // Before Season
  C_STAY_PAY           = 13978;   // Days Stay / Pay
  C_BETWEEN_DAYS       = 13982;
  C_CATALOG            = 14050;
  C_GUIDE              = 14051;
  C_CHRISTMAS          = 14052;
  C_NEW_YEAR           = 14053;
  C_NOTE_ALL           = 22313;   // Combined With All Reductions
  C_STATUS_DRAFT       = 3;
  C_CALC_CHRISTMAS     = 24;
  C_CALC_NEW_YEAR      = 25;
  C_CALC_GUIDE         = 98;
  C_CALC_COMPULSORY    = 99;
  C_PAYMENT_DAYS       = 20;      // ödeme günü satışın bitişinden bu kadar gün sonrasıdır
  C_KIND_BOARD         = 'Board';
  C_KIND_CATEGORY      = 'ActionCategory';
  C_KIND_APPLICATION   = 'ActionApplication';
  C_KIND_AMOUNT        = 'ActionAmount';
  C_KIND_AFFECTING     = 'ActionAffecting';
  C_KIND_TAKEN         = 'ActionTaken';
  C_KIND_RELATION      = 'ActionRelation';
  C_KIND_OPTION        = 'ActionOption';
  C_KIND_NOTE          = 'ActionNote';
  C_KIND_PLACE         = 'ActionPlace';
  C_KIND_STATUS        = 'ActionStatus';
  C_ENTITY             = 'contractactions';
  C_PART_ACTIONS       = 'actions';
  C_PART_ROOMS         = 'rooms';
  C_PART_OPERATORS     = 'operators';
  C_PART_PAYMENTS      = 'payments';
  C_PART_COMBOS        = 'combos';
  C_FIELD_ACTION       = 'ActionID';
  C_FIELD_CONTRACT     = 'ContractID';
  C_FIELD_CATEGORY     = 'CategoryID';
  C_FIELD_STATUS       = 'Status';
  C_FIELD_APPLICATION  = 'ApplicationID';
  C_FIELD_FROM         = 'DateFrom';
  C_FIELD_TO           = 'DateTo';
  C_FIELD_SALES_FROM   = 'SalesFrom';
  C_FIELD_SALES_TO     = 'SalesTo';
  C_FIELD_SIGNED       = 'Signed';
  C_FIELD_TAKEN        = 'TakenID';
  C_FIELD_RELATION     = 'RelationID';
  C_FIELD_OPTION       = 'OptionID';
  C_FIELD_BOARD        = 'BoardID';
  C_FIELD_AMOUNT_TYPE  = 'AmountTypeID';
  C_FIELD_AFFECTING    = 'AffectingID';
  C_FIELD_AMOUNT       = 'Amount';
  C_FIELD_CHILD        = 'ChildAmount';
  C_FIELD_CHILD_FROM   = 'ChildAgeFrom';
  C_FIELD_CHILD_TO     = 'ChildAgeTo';
  C_FIELD_DAY_MIN      = 'DayAgeMin';
  C_FIELD_DAY_MAX      = 'DayAgeMax';
  C_FIELD_STAY_PAY     = 'StayPay';
  C_FIELD_PLACE        = 'ChildPlaceID';
  C_FIELD_OBLIGATORY   = 'IsObligatory';
  C_FIELD_PAY_DATE     = 'PaymentDate';
  C_FIELD_PAY_RATE     = 'PaymentRate';
  C_FIELD_REPORT_DATE  = 'ReportDate';
  C_FIELD_STOP_DATE    = 'StopDate';
  C_FIELD_CALCULATION  = 'Calculation';
  C_FIELD_CALC_EXPORT  = 'CalculationEx';
  C_FIELD_EXPORTING    = 'IsExporting';
  C_FIELD_OVERLAP      = 'AllowOverlap';
  C_FIELD_NOTE         = 'NoteID';
  C_FIELD_NOTES        = 'Notes';
  C_FIELD_OPERATOR     = 'OperatorID';
  C_FIELD_ROOM         = 'RoomID';
  C_FIELD_BUYING       = 'IsBuying';
  C_FIELD_SELLING      = 'IsSelling';
  C_FIELD_ROW_VERSION  = 'RowVersion';
  C_FIELD_STAY         = 'Stay';
  C_FIELD_PAY          = 'Pay';
  C_FLAG_ON            = 1;
  C_NO_ID              = 0;
  C_NO_DATE            = '1900-01-01';   // sunucuda tarihi temizler
  C_ISO_DATE           = 'yyyy-mm-dd';
  C_ISO_LENGTH         = 10;
  C_SEPARATOR          = ' | ';
  C_COL_SELLING        = 1;              // operatör listesinin kutuları: Buying, Selling, Export
  C_COL_EXPORT         = 2;
  C_CONFIRM_FOCUS_NO   = 2;
  C_PAYMENT_SHARED     = 1;              // ödeme satırının diğer operatörlere uygulanan alanları: oran (0) ve tarih (1)
  C_MAX_NOTES          = 400;
  C_MAX_STAY_PAY       = 60;
  C_WIDTH_DATE         = 110;
  C_WIDTH_NUMBER       = 90;
  C_WIDTH_PICK_NAME    = 420;

{ Açılış }

class function TfrmContractAction.Execute(AContract: TJSONObject; const AChoices: TArray<TContractChoice>;
  AActionID: Integer; ACategoryID: Integer; AEntryOpen: Boolean): Integer;
var
  LCategoryID: Integer;
  LForm: TfrmContractAction;
begin
  Result      := C_NO_ID;
  LCategoryID := ACategoryID;
  if (LCategoryID = C_NO_ID) and not PickCategory(AChoices, LCategoryID) then
    Exit;
  LForm := TfrmContractAction.Create(Application);
  try
    LForm.Setup(AContract, AChoices, AActionID, LCategoryID, AEntryOpen);
    if LForm.ShowModal = mrOk then
      Result := LForm.FSavedID;
  finally
    LForm.Free;
  end;
end;

destructor TfrmContractAction.Destroy;
begin
  FLabels.Free;
  inherited;
end;

class function TfrmContractAction.PickCategory(const AChoices: TArray<TContractChoice>;
  out ACategoryID: Integer): Boolean;
var
  LColumns: TArray<TEntityColumn>;
  LID: Integer;
  LRow: TEntityLookupRow;
  LRows: TArray<TEntityLookupRow>;
begin
  SetLength(LColumns, 1);
  LColumns[0].FieldName := 'Name';
  LColumns[0].Title     := TLocalizer.Caption(C_CAP_CATEGORY, 'Category');
  LColumns[0].Width     := C_WIDTH_PICK_NAME;
  LRows := nil;
  for LID in C_NEW_CATEGORIES do
  begin
    LRow       := Default(TEntityLookupRow);
    LRow.ID    := LID;
    LRow.Name  := ChoiceText(AChoices, C_KIND_CATEGORY, LID);
    LRow.Cells := [LRow.Name];
    LRows      := LRows + [LRow];
  end;
  ACategoryID := C_EB_NORMAL;
  Result      := TfrmEntityPicker.ExecuteRows(LColumns, LRows, TLocalizer.Caption(C_CAP_CATEGORY, 'Category'),
    ACategoryID);
end;

class function TfrmContractAction.IsEarlyBooking(ACategoryID: Integer): Boolean;
begin
  Result := (ACategoryID = C_EB_TURBO) or (ACategoryID = C_EB_NORMAL);
end;

procedure TfrmContractAction.Setup(AContract: TJSONObject; const AChoices: TArray<TContractChoice>;
  AActionID: Integer; ACategoryID: Integer; AEntryOpen: Boolean);
begin
  FContract   := AContract;
  FChoices    := AChoices;
  FActionID   := AActionID;
  FCategoryID := ACategoryID;
  FEntryOpen  := AEntryOpen;
  FLabels     := TDictionary<string, TLabel>.Create;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlFooter, C_NAV_COLOR_CONTENT);
  Color              := C_NAV_COLOR_CONTENT;
  lblInfo.Font.Color := C_NAV_COLOR_SUBTLE;
  Caption := TJsonHelper.Str(AContract, C_FIELD_CONTRACT) + C_SEPARATOR + TJsonHelper.Str(AContract, 'HotelName') +
    C_SEPARATOR + ChoiceText(AChoices, C_KIND_CATEGORY, ACategoryID);
  // Alanların dizilişi pencerenin genişliğine bağlıdır.
  HandleNeeded;
  FCard          := TFieldPanel.CreateIn(Self, Self, alTop, CardChanged);
  FCard.TabOrder := 0;
  AddFields;
  FCard.Arrange;
  BuildParts;
  tabPayments.TabVisible := IsEarlyBooking(FCategoryID);
  pgcParts.ActivePage    := tabRooms;
  UpdateState;
end;

procedure TfrmContractAction.FormShow(Sender: TObject);
begin
  if not FLoaded and not FBusy then
    StartLoad;
end;

{ Kartın alanları }

procedure TfrmContractAction.AddField(const AName: string; const ACaption: string; AKind: TFieldKind;
  AWidth: Integer; AMaxLength: Integer);
var
  LIndex: Integer;
  LLabel: TLabel;
begin
  FCard.Add(AName, ACaption, AKind, AWidth, AMaxLength);
  // Son eklenen başlık bu alanınkidir.
  LLabel := nil;
  for LIndex := 0 to FCard.ComponentCount - 1 do
  begin
    if FCard.Components[LIndex] is TLabel then
      LLabel := TLabel(FCard.Components[LIndex]);
  end;
  FLabels.Add(AName, LLabel);
end;

procedure TfrmContractAction.AddChoice(const AName: string; const ACaption: string; AWidth: Integer;
  const AChoices: TArray<TFieldChoice>);
begin
  AddField(AName, ACaption, fkChoice, AWidth);
  FCard.SetChoices(AName, AChoices);
end;

function TfrmContractAction.HasField(const AName: string): Boolean;
begin
  Result := FLabels.ContainsKey(AName);
end;

procedure TfrmContractAction.EnableField(const AName: string; AEnabled: Boolean);
begin
  if HasField(AName) then
    FLabels[AName].FocusControl.Enabled := AEnabled;
end;

procedure TfrmContractAction.SetFieldText(const AName: string; const AText: string);
begin
  if HasField(AName) then
    TEdit(FLabels[AName].FocusControl).Text := AText;
end;

// Türün kuralı, seçeneği ve etkisi yalnızca o türde anlamlı olanlardır.
function TfrmContractAction.KindChoices(const AKind: string; AWithNone: Boolean): TArray<TFieldChoice>;
var
  LChoice: TContractChoice;
  LFits: Boolean;
begin
  Result := nil;
  if AWithNone then
    Result := [TFieldChoice.Create(C_NO_ID, TLocalizer.Caption(C_CAP_NONE, 'None'))];
  for LChoice in FChoices do
  begin
    LFits := LChoice.Kind = AKind;
    if LFits and (AKind = C_KIND_RELATION) then
      LFits := InRange(LChoice.ID, C_STAY_PAY, C_BETWEEN_DAYS) = (FCategoryID = C_DURATION)
    // 14034 ve 14035 EB Turbo'nun, 14064 - 14066 "gün kal / öde"nin seçenekleridir.
    else if LFits and (AKind = C_KIND_OPTION) then
      LFits := (LChoice.ID < C_CATALOG) = (FCategoryID = C_EB_TURBO)
    else if LFits and (AKind = C_KIND_AFFECTING) then
      LFits := InRange(LChoice.ID, C_AFFECT_REDUCED, C_AFFECT_ADDED) =
        (FCard.ChoiceID(C_FIELD_AMOUNT_TYPE) = C_AMOUNT_PERCENT);
    if LFits then
      Result := Result + [TFieldChoice.Create(LChoice.ID, LChoice.Name)];
  end;
end;

procedure TfrmContractAction.AddFields;
var
  LDayTitle: string;
  LFlags: TArray<TFieldChoice>;
begin
  LFlags := [TFieldChoice.Create(C_FLAG_ON, TLocalizer.Caption(C_CAP_YES, 'Yes')),
    TFieldChoice.Create(C_NO_ID, TLocalizer.Caption(C_CAP_NO, 'No'))];
  AddChoice(C_FIELD_STATUS, TLocalizer.Caption(C_CAP_STATUS, 'Status'), 120, KindChoices(C_KIND_STATUS, False));
  AddChoice(C_FIELD_APPLICATION, TLocalizer.Caption(C_CAP_APPLICATION, 'Application'), 150,
    KindChoices(C_KIND_APPLICATION, False));
  AddField(C_FIELD_FROM, TLocalizer.Caption(C_CAP_STAY_FROM, 'Stay Starts'), fkDate, C_WIDTH_DATE);
  AddField(C_FIELD_TO, TLocalizer.Caption(C_CAP_STAY_TO, 'Stay Ends'), fkDate, C_WIDTH_DATE);
  AddField(C_FIELD_SALES_FROM, TLocalizer.Caption(C_CAP_SALES_FROM, 'Sales Start Date'), fkDate, C_WIDTH_DATE);
  AddField(C_FIELD_SALES_TO, TLocalizer.Caption(C_CAP_SALES_TO, 'Sales End Date'), fkDate, C_WIDTH_DATE);
  AddField(C_FIELD_SIGNED, TLocalizer.Caption(C_CAP_SIGNED, 'Signed Date'), fkDate, C_WIDTH_DATE);
  AddChoice(C_FIELD_TAKEN, TLocalizer.Caption(C_CAP_TAKEN, 'Taken Method'), 160, KindChoices(C_KIND_TAKEN, False));
  if (FCategoryID = C_DURATION) or (FCategoryID = C_COMPULSORY) then
    AddChoice(C_FIELD_RELATION, TLocalizer.Caption(C_CAP_SUB_CATEGORY, 'Sub Category'), 190,
      KindChoices(C_KIND_RELATION, False));
  if FCategoryID = C_DURATION then
    AddField(C_FIELD_STAY_PAY, TLocalizer.Caption(C_CAP_STAY, 'Stay') + ' / ' + TLocalizer.Caption(C_CAP_PAY, 'Pay'),
      fkText, 150, C_MAX_STAY_PAY);
  if (FCategoryID = C_DURATION) or (FCategoryID = C_EB_TURBO) then
    AddChoice(C_FIELD_OPTION, TLocalizer.Caption(C_CAP_OPTIONS, 'Options'), 190, KindChoices(C_KIND_OPTION, True));
  if (FCategoryID = C_BOARD_DIFFERENCE) or (FCategoryID = C_SPECIAL_OFFER) then
    AddChoice(C_FIELD_BOARD, TLocalizer.Caption(C_CAP_BOARD, 'Board'), 170, KindChoices(C_KIND_BOARD, True));
  AddChoice(C_FIELD_AMOUNT_TYPE, TLocalizer.Caption(C_CAP_AMOUNT_TYPES, 'Amount Types'), 100,
    KindChoices(C_KIND_AMOUNT, False));
  AddChoice(C_FIELD_AFFECTING, TLocalizer.Caption(C_CAP_AFFECTING, 'Type of Affecting'), 190, nil);
  AddField(C_FIELD_AMOUNT, TLocalizer.Caption(C_CAP_AMOUNT, 'Amount'), fkDecimal, C_WIDTH_NUMBER);
  if FCategoryID <> C_SENIOR then
  begin
    AddField(C_FIELD_CHILD, TLocalizer.Caption(C_CAP_CHILD, 'Child'), fkDecimal, C_WIDTH_NUMBER);
    AddField(C_FIELD_CHILD_FROM, TLocalizer.Caption(C_CAP_CHILD_FROM, 'Child Age From'), fkDecimal, 120);
    AddField(C_FIELD_CHILD_TO, TLocalizer.Caption(C_CAP_CHILD_TO, 'Child Age To'), fkDecimal, 100);
  end;
  if FCategoryID = C_DURATION then
    AddField(C_FIELD_DAY_MIN, TLocalizer.Caption(C_CAP_MIN_DAY, 'Min Day'), fkInteger, C_WIDTH_NUMBER);
  LDayTitle := TLocalizer.Caption(C_CAP_DAY, 'Age/ Day');
  if FCategoryID = C_DURATION then
    LDayTitle := TLocalizer.Caption(C_CAP_MAX_DAY, 'Max Day')
  else if FCategoryID = C_SENIOR then
    LDayTitle := TLocalizer.Caption(C_CAP_AGE, 'Age');
  if IsEarlyBooking(FCategoryID) or (FCategoryID = C_DURATION) or (FCategoryID = C_SENIOR) or
    (FCategoryID = C_SPECIAL_OFFER) then
    AddField(C_FIELD_DAY_MAX, LDayTitle, fkInteger, C_WIDTH_NUMBER);
  if FCategoryID = C_COMPULSORY then
  begin
    AddChoice(C_FIELD_PLACE, TLocalizer.Text('Contracts.ChildPlace', 'Place for Children'), 160,
      KindChoices(C_KIND_PLACE, True));
    AddChoice(C_FIELD_OBLIGATORY, TLocalizer.Text('Contracts.Obligatory', 'Obligatory'), C_WIDTH_NUMBER, LFlags);
  end;
  if FCategoryID = C_EB_NORMAL then
  begin
    AddField(C_FIELD_PAY_DATE, TLocalizer.Caption(C_CAP_PAYMENT_DATE, 'Payment Date'), fkDate, C_WIDTH_DATE);
    AddField(C_FIELD_PAY_RATE, TLocalizer.Caption(C_CAP_PAYMENT_RATE, 'Payment Rate'), fkDecimal, C_WIDTH_DATE);
  end;
  AddField(C_FIELD_CALCULATION, TLocalizer.Caption(C_CAP_CALCULATION, 'Calculation Order'), fkInteger, 120);
  AddField(C_FIELD_CALC_EXPORT, TLocalizer.Caption(C_CAP_EXPORT_ORDER, 'Export Order'), fkInteger, C_WIDTH_DATE);
  AddChoice(C_FIELD_EXPORTING, TLocalizer.Caption(C_CAP_EXPORTABLE, 'Exportable'), 120, LFlags);
  AddChoice(C_FIELD_OVERLAP, TLocalizer.Caption(C_CAP_OVERLAPPING, 'Overlapping'), 120, LFlags);
  AddChoice(C_FIELD_NOTE, TLocalizer.Caption(C_CAP_COMBINATION, 'Combination Methods'), 250,
    KindChoices(C_KIND_NOTE, True));
  AddField(C_FIELD_NOTES, TLocalizer.Caption(C_CAP_NOTES, 'Notes'), fkText, 400, C_MAX_NOTES);
end;

procedure TfrmContractAction.FillAffecting;
begin
  FCard.SetChoices(C_FIELD_AFFECTING, KindChoices(C_KIND_AFFECTING, False));
end;

// Tarihlerin ne olduğunu uygulama söyler: konaklama, giriş ya da çıkış günü.
procedure TfrmContractAction.ShowDateTitles;
var
  LFrom: string;
  LTo: string;
begin
  LFrom := TLocalizer.Caption(C_CAP_STAY_FROM, 'Stay Starts');
  LTo   := TLocalizer.Caption(C_CAP_STAY_TO, 'Stay Ends');
  case FCard.ChoiceID(C_FIELD_APPLICATION) of
    C_APPLY_ARRIVAL:
    begin
      LFrom := TLocalizer.Caption(C_CAP_ARRIVAL_FROM, 'Arrival Starts');
      LTo   := TLocalizer.Caption(C_CAP_ARRIVAL_TO, 'Arrival Ends');
    end;
    C_APPLY_DEPARTURE:
    begin
      LFrom := TLocalizer.Caption(C_CAP_DEPARTURE_FROM, 'Departure Starts');
      LTo   := TLocalizer.Caption(C_CAP_DEPARTURE_TO, 'Departure Ends');
    end;
    C_APPLY_FIRST_LAST:
    begin
      LFrom := TLocalizer.Caption(C_CAP_ARRIVAL_FROM, 'Arrival Starts');
      LTo   := TLocalizer.Caption(C_CAP_DEPARTURE_TO, 'Departure Ends');
    end;
  end;
  FLabels[C_FIELD_FROM].Caption := LFrom;
  FLabels[C_FIELD_TO].Caption   := LTo;
end;

// Alt türe bağlı alanlar; kapalı alanın değeri kaydedilmez (CardJson).
procedure TfrmContractAction.UpdateFields;
var
  LRelationID: Integer;
begin
  LRelationID := C_NO_ID;
  if HasField(C_FIELD_RELATION) then
    LRelationID := FCard.ChoiceID(C_FIELD_RELATION);
  if FCategoryID = C_DURATION then
  begin
    EnableField(C_FIELD_STAY_PAY, LRelationID = C_STAY_PAY);
    EnableField(C_FIELD_OPTION, LRelationID = C_STAY_PAY);
    EnableField(C_FIELD_DAY_MIN, LRelationID = C_BETWEEN_DAYS);
    EnableField(C_FIELD_DAY_MAX, LRelationID <> C_STAY_PAY);
  end;
  EnableField(C_FIELD_PLACE, (LRelationID = C_CHRISTMAS) or (LRelationID = C_NEW_YEAR));
  EnableField(C_FIELD_OBLIGATORY, (LRelationID = C_CHRISTMAS) or (LRelationID = C_NEW_YEAR));
end;

// Eski ekranın hesap sıraları. Rehber ve katalog katkısı yalnızca alış tarafındadır (sunucunun da varsayılanı).
procedure TfrmContractAction.RelationChanged;
var
  LOrder: Integer;
  LRelationID: Integer;
  LRow: TTickRow;
begin
  LRelationID := FCard.ChoiceID(C_FIELD_RELATION);
  if FCategoryID = C_COMPULSORY then
  begin
    case LRelationID of
      C_GUIDE:     LOrder := C_CALC_GUIDE;
      C_CHRISTMAS: LOrder := C_CALC_CHRISTMAS;
      C_NEW_YEAR:  LOrder := C_CALC_NEW_YEAR;
    else
      LOrder := C_CALC_COMPULSORY;
    end;
    SetFieldText(C_FIELD_CALCULATION, IntToStr(LOrder));
    SetFieldText(C_FIELD_CALC_EXPORT, IntToStr(LOrder));
    if FActionID = C_NO_ID then
    begin
      for LRow in FOperators.Rows do
      begin
        if LRow.HasTick then
          LRow.Ticks[C_COL_SELLING] := (LRelationID <> C_CATALOG) and (LRelationID <> C_GUIDE);
      end;
      FOperators.ShowRows;
    end;
  end;
  UpdateFields;
end;

procedure TfrmContractAction.CardChanged(Sender: TObject);
var
  LDate: TDateTime;
  LField: string;
begin
  LField := FCard.LastField;
  if SameText(LField, C_FIELD_AMOUNT_TYPE) then
  begin
    FCard.SetChoiceID(C_FIELD_AFFECTING, C_NO_ID);
    FillAffecting;
    if FCard.ChoiceID(C_FIELD_AMOUNT_TYPE) = C_AMOUNT_PERCENT then
      FCard.SetChoiceID(C_FIELD_AFFECTING, C_AFFECT_REDUCED);
  end
  else if SameText(LField, C_FIELD_RELATION) then
    RelationChanged
  else if SameText(LField, C_FIELD_APPLICATION) then
    ShowDateTitles
  else if SameText(LField, C_FIELD_SALES_FROM) then
  begin
    if TryISO8601ToDate(FCard.Value(C_FIELD_SALES_FROM), LDate) then
      FCard.SetDate(C_FIELD_SIGNED, FormatDateTime(C_ISO_DATE, LDate));
  end
  else if SameText(LField, C_FIELD_SALES_TO) and HasField(C_FIELD_PAY_DATE) and
    (FCard.ChoiceID(C_FIELD_TAKEN) <> C_TAKEN_BEFORE) then
  begin
    if TryISO8601ToDate(FCard.Value(C_FIELD_SALES_TO), LDate) then
      FCard.SetDate(C_FIELD_PAY_DATE, FormatDateTime(C_ISO_DATE, IncDay(LDate, C_PAYMENT_DAYS)));
  end;
end;

class function TfrmContractAction.CategoryOrder(ACategoryID: Integer): Integer;
begin
  case ACategoryID of
    C_DURATION:         Result := 7;
    C_BOARD_DIFFERENCE: Result := 2;
    C_EB_TURBO,
    C_EB_NORMAL,
    C_SPECIAL_OFFER:    Result := 5;
    C_COMPULSORY:       Result := C_CALC_GUIDE;
  else
    Result := 9;
  end;
end;

// Eski ekranın yeni kayıt değerleri.
function TfrmContractAction.NewAction: TJSONObject;
var
  LDate: TDateTime;
  LDateTo: string;
  LPayDate: string;
  LToday: string;
begin
  LToday   := FormatDateTime(C_ISO_DATE, Date);
  LDateTo  := Copy(TJsonHelper.Str(FContract, C_FIELD_TO), 1, C_ISO_LENGTH);
  LPayDate := '';
  if TryISO8601ToDate(LDateTo, LDate) then
    LPayDate := FormatDateTime(C_ISO_DATE, IncDay(LDate, C_PAYMENT_DAYS));
  Result := TJSONObject.Create;
  Result.AddPair(C_FIELD_STATUS, TJSONNumber.Create(C_STATUS_DRAFT));
  Result.AddPair(C_FIELD_APPLICATION, TJSONNumber.Create(C_APPLY_STAY));
  Result.AddPair(C_FIELD_FROM, Copy(TJsonHelper.Str(FContract, C_FIELD_FROM), 1, C_ISO_LENGTH));
  Result.AddPair(C_FIELD_TO, LDateTo);
  Result.AddPair(C_FIELD_SALES_FROM, LToday);
  Result.AddPair(C_FIELD_SALES_TO, LDateTo);
  Result.AddPair(C_FIELD_SIGNED, LToday);
  Result.AddPair(C_FIELD_TAKEN, TJSONNumber.Create(C_TAKEN_BEFORE));
  Result.AddPair(C_FIELD_AMOUNT_TYPE, TJSONNumber.Create(C_AMOUNT_PERCENT));
  Result.AddPair(C_FIELD_AFFECTING, TJSONNumber.Create(C_AFFECT_REDUCED));
  Result.AddPair(C_FIELD_BOARD, TJSONNumber.Create(TJsonHelper.Int(FContract, C_FIELD_BOARD)));
  Result.AddPair(C_FIELD_OBLIGATORY, TJSONNumber.Create(C_FLAG_ON));
  Result.AddPair(C_FIELD_PAY_DATE, LPayDate);
  Result.AddPair(C_FIELD_CALCULATION, TJSONNumber.Create(CategoryOrder(FCategoryID)));
  Result.AddPair(C_FIELD_CALC_EXPORT, TJSONNumber.Create(CategoryOrder(FCategoryID)));
  Result.AddPair(C_FIELD_EXPORTING, TJSONNumber.Create(C_FLAG_ON));
  if FCategoryID = C_COMPULSORY then
  begin
    Result.AddPair(C_FIELD_RELATION, TJSONNumber.Create(C_GUIDE));
    Result.AddPair(C_FIELD_NOTE, TJSONNumber.Create(C_NOTE_ALL));
  end;
end;

procedure TfrmContractAction.LoadCard(AAction: TJSONObject);
var
  LJson: TJSONObject;
begin
  FRowVersion := TJsonHelper.Str(AAction, C_FIELD_ROW_VERSION);
  // Etki listesi tutar türüne göredir.
  FCard.LoadRow(AAction);
  FCard.SetChoiceID(C_FIELD_AFFECTING, C_NO_ID);
  FillAffecting;
  FCard.LoadRow(AAction);
  if HasField(C_FIELD_STAY_PAY) then
    SetFieldText(C_FIELD_STAY_PAY, StayPayText(AAction));
  ShowDateTitles;
  UpdateFields;
  LJson := CardJson;
  try
    FCardBefore := LJson.ToJSON;
  finally
    LJson.Free;
  end;
end;

{ Parçalar }

procedure TfrmContractAction.BuildParts;
var
  LFrom: string;
  LPlainHint: string;
  LSalesFrom: string;
  LSalesTo: string;
  LTo: string;
  LValueHint: string;
begin
  LFrom      := TLocalizer.Caption(C_CAP_STAY_FROM, 'Stay Starts');
  LTo        := TLocalizer.Caption(C_CAP_STAY_TO, 'Stay Ends');
  LSalesFrom := TLocalizer.Caption(C_CAP_SALES_FROM, 'Sales Start Date');
  LSalesTo   := TLocalizer.Caption(C_CAP_SALES_TO, 'Sales End Date');
  LPlainHint := TLocalizer.Text('Contracts.TickHint', 'Click the title of a column to mark or clear all rows.');
  LValueHint := TLocalizer.Text('Contracts.CardValueHint', 'An empty value is the value of the action.');
  tabRooms.Caption     := TLocalizer.Caption(C_CAP_ROOMS, 'Rooms');
  tabOperators.Caption := TLocalizer.Caption(C_CAP_OPERATORS, 'Tour Operators');
  tabPayments.Caption  := TLocalizer.Caption(C_CAP_PAYMENTS, 'Payments');
  tabCombos.Caption    := TLocalizer.Caption(C_CAP_COMBINATIONS, 'Combinations');

  FRooms := TContractTickPanel.CreateIn(Self, tabRooms, [TLocalizer.Caption(C_CAP_CODE, 'Code'),
    TLocalizer.Caption(C_CAP_ROOM, 'Room')], [120, 0], [TLocalizer.Caption(C_CAP_STATUS, 'Status')], [], LPlainHint,
    nil);
  FOperators := TContractTickPanel.CreateIn(Self, tabOperators, [TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator')],
    [0], [TLocalizer.Caption(C_CAP_BUYING, 'Buying'), TLocalizer.Caption(C_CAP_SELLING, 'Selling'),
    TLocalizer.Caption(C_CAP_EXPORT, 'Export')],
    [TTickField.Create(C_FIELD_AMOUNT, TLocalizer.Caption(C_CAP_AMOUNT, 'Amount'), fkDecimal, C_WIDTH_NUMBER),
    TTickField.Create(C_FIELD_FROM, LFrom, fkDate, C_WIDTH_DATE), TTickField.Create(C_FIELD_TO, LTo, fkDate,
    C_WIDTH_DATE), TTickField.Create(C_FIELD_SALES_FROM, LSalesFrom, fkDate, C_WIDTH_DATE),
    TTickField.Create(C_FIELD_SALES_TO, LSalesTo, fkDate, C_WIDTH_DATE), TTickField.Create(C_FIELD_CALCULATION,
    TLocalizer.Caption(C_CAP_CALCULATION, 'Calculation Order'), fkInteger, 110),
    TTickField.Create(C_FIELD_CALC_EXPORT, TLocalizer.Caption(C_CAP_EXPORT_ORDER, 'Export Order'), fkInteger, 100)],
    LPlainHint + ' ' + LValueHint, OperatorsChanged);
  FPayments := TContractTickPanel.CreateIn(Self, tabPayments, [TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'),
    TLocalizer.Caption(C_CAP_BUYING, 'Buying') + ' / ' + TLocalizer.Caption(C_CAP_SELLING, 'Selling')], [0, 110], [],
    [TTickField.Create(C_FIELD_PAY_RATE, TLocalizer.Caption(C_CAP_PAYMENT_RATE, 'Payment Rate'), fkDecimal, 120),
    TTickField.Create(C_FIELD_PAY_DATE, TLocalizer.Caption(C_CAP_PAYMENT_DATE, 'Payment Date'), fkDate, 120),
    TTickField.Create(C_FIELD_REPORT_DATE, TLocalizer.Text('Contracts.ReportDate', 'Report Date'), fkDate, 120),
    TTickField.Create(C_FIELD_STOP_DATE, TLocalizer.Text('Contracts.StopDate', 'Stop Date'), fkDate, 120)],
    LValueHint, nil);
  FCombos := TContractTickPanel.CreateIn(Self, tabCombos, [TLocalizer.Caption(C_CAP_CATEGORY, 'Category'),
    TLocalizer.Caption(C_CAP_AMOUNT, 'Amount'), LFrom, LTo, LSalesFrom, LSalesTo,
    TLocalizer.Caption(C_CAP_CONDITION, 'Condition'), TLocalizer.Caption(C_CAP_STATUS, 'Status'),
    TLocalizer.Text('Contracts.Conflict', 'Conflict')], [170, 110, 90, 90, 90, 90, 0, 90, 70],
    [TLocalizer.Text('Contracts.NotCombinable', 'Not Combinable')], [], LPlainHint, nil);
end;

// Listede geçerli değer gelir; karttakiyle aynı olan operatörün kendi değeri değildir.
class function TfrmContractAction.OwnText(const AValue: string; const ACardValue: string): string;
begin
  Result := AValue;
  if AValue = ACardValue then
    Result := '';
end;

procedure TfrmContractAction.ApplyLists(const AJson: string);
var
  LAction: TJSONObject;
  LConflicts: TDictionary<Integer, Boolean>;
  LItem: TJSONObject;
  LRoot: TJSONValue;
  LRow: TTickRow;

  // Parçanın satırları; dönen nesneler LRoot'undur.
  function Items(const APart: string): TArray<TJSONObject>;
  var
    LIndex: Integer;
    LItems: TJSONValue;
    LPart: TJSONValue;
  begin
    Result := nil;
    LItems := nil;
    LPart  := nil;
    if LRoot is TJSONObject then
      LPart := TJsonHelper.Find(TJSONObject(LRoot), APart);
    if LPart is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LPart), 'items');
    if LItems is TJSONArray then
    begin
      for LIndex := 0 to TJSONArray(LItems).Count - 1 do
      begin
        if TJSONArray(LItems).Items[LIndex] is TJSONObject then
          Result := Result + [TJSONObject(TJSONArray(LItems).Items[LIndex])];
      end;
    end;
  end;

  function Flag(const AField: string): Boolean;
  begin
    Result := TJsonHelper.Int(LItem, AField) = C_FLAG_ON;
  end;

  // Yeni aksiyonda karşılaştırılacak kart yoktur, değerler zaten boştur.
  function Own(const AField: string): string;
  begin
    Result := TJsonHelper.Str(LItem, AField);
    if LAction <> nil then
      Result := OwnText(Result, TJsonHelper.Str(LAction, AField));
  end;

  function OwnerRow(APanel: TContractTickPanel; AOwnerID: Integer; AIsBuying: Boolean): TTickRow;
  var
    LFound: TTickRow;
  begin
    Result := nil;
    for LFound in APanel.Rows do
    begin
      if (LFound.OwnerID = AOwnerID) and (LFound.IsBuying = AIsBuying) then
        Result := LFound;
    end;
  end;

  procedure AddPayment(AIsBuying: Boolean; ACaptionID: Integer; const ACaption: string);
  begin
    LRow := FPayments.AddRow(FPayments.Rows.Count + 1, [TJsonHelper.Str(LItem, 'OperatorName'),
      TLocalizer.Caption(ACaptionID, ACaption)], []);
    LRow.OwnerID  := TJsonHelper.Int(LItem, C_FIELD_OPERATOR);
    LRow.IsBuying := AIsBuying;
  end;

  // Rapor günü operatörün satış, stop günü konaklama başlangıcıdır.
  procedure ReadPayment;
  var
    LFrom: string;
    LOperator: TTickRow;
    LSalesFrom: string;
  begin
    LRow := OwnerRow(FPayments, TJsonHelper.Int(LItem, C_FIELD_OPERATOR), Flag(C_FIELD_BUYING));
    if (LRow = nil) or (LAction = nil) then
      Exit;
    LFrom      := TJsonHelper.Str(LAction, C_FIELD_FROM);
    LSalesFrom := TJsonHelper.Str(LAction, C_FIELD_SALES_FROM);
    LOperator  := OwnerRow(FOperators, LRow.OwnerID, False);
    if (LOperator <> nil) and (LOperator.Values[1] <> '') then
      LFrom := LOperator.Values[1];
    if (LOperator <> nil) and (LOperator.Values[3] <> '') then
      LSalesFrom := LOperator.Values[3];
    LRow.Values := [Own(C_FIELD_PAY_RATE), Own(C_FIELD_PAY_DATE),
      OwnText(TJsonHelper.Str(LItem, C_FIELD_REPORT_DATE), LSalesFrom),
      OwnText(TJsonHelper.Str(LItem, C_FIELD_STOP_DATE), LFrom)];
  end;

  procedure AddCombo;
  var
    LID: Integer;
    LMark: string;
    LNotCombinable: Boolean;
  begin
    LID            := TJsonHelper.Int(LItem, C_FIELD_ACTION);
    LMark          := '';
    LNotCombinable := False;
    // Birleşme listesinde yalnızca birleşmeyen ve çakışan aksiyonlar vardır.
    if LConflicts.ContainsKey(LID) then
      LMark := TLocalizer.Caption(C_CAP_YES, 'Yes');
    if LConflicts.ContainsKey(-LID) then
      LNotCombinable := True;
    FCombos.AddRow(LID, [ChoiceText(FChoices, C_KIND_CATEGORY, TJsonHelper.Int(LItem, C_FIELD_CATEGORY)),
      ActionAmountText(LItem), LocalDateText(TJsonHelper.Str(LItem, C_FIELD_FROM)),
      LocalDateText(TJsonHelper.Str(LItem, C_FIELD_TO)), LocalDateText(TJsonHelper.Str(LItem, C_FIELD_SALES_FROM)),
      LocalDateText(TJsonHelper.Str(LItem, C_FIELD_SALES_TO)), ActionRuleText(LItem, FChoices),
      ChoiceText(FChoices, C_KIND_STATUS, TJsonHelper.Int(LItem, C_FIELD_STATUS)), LMark], [LNotCombinable]);
  end;

begin
  LAction := nil;
  LRoot   := TJSONObject.ParseJSONValue(AJson);
  try
    for LItem in Items(C_PART_ACTIONS) do
    begin
      if TJsonHelper.Int(LItem, C_FIELD_ACTION) = FActionID then
        LAction := LItem;
    end;
    if (FActionID <> C_NO_ID) and (LAction = nil) then
      raise Exception.Create(TLocalizer.Text('Contracts.ActionGone', 'The action was deleted by another user.'));
    for LItem in Items(C_PART_ROOMS) do
      FRooms.AddRow(TJsonHelper.Int(LItem, C_FIELD_ROOM), [TJsonHelper.Str(LItem, 'ContractCode'),
        TJsonHelper.Str(LItem, 'RoomName')], [Flag('IsApplied')]);
    for LItem in Items(C_PART_OPERATORS) do
    begin
      LRow := FOperators.AddRow(TJsonHelper.Int(LItem, C_FIELD_OPERATOR), [TJsonHelper.Str(LItem, 'OperatorName')],
        [Flag(C_FIELD_BUYING), Flag(C_FIELD_SELLING), Flag(C_FIELD_EXPORTING)]);
      LRow.OwnerID := LRow.ID;
      if OperatorGroup(FChoices, LRow.ID) = C_JOINT_GROUP then
        LRow.GroupCode := C_JOINT_GROUP;
      LRow.Values  := [Own(C_FIELD_AMOUNT), Own(C_FIELD_FROM), Own(C_FIELD_TO), Own(C_FIELD_SALES_FROM),
        Own(C_FIELD_SALES_TO), Own(C_FIELD_CALCULATION), Own(C_FIELD_CALC_EXPORT)];
      AddPayment(True, C_CAP_BUYING, 'Buying');
      AddPayment(False, C_CAP_SELLING, 'Selling');
    end;
    for LItem in Items(C_PART_PAYMENTS) do
      ReadPayment;
    LConflicts := TDictionary<Integer, Boolean>.Create;
    try
      // Çakışan aksiyon numarasıyla, birleşmeyen eksi numarasıyla tutulur.
      for LItem in Items(C_PART_COMBOS) do
      begin
        if Flag('IsConflict') then
          LConflicts.AddOrSetValue(TJsonHelper.Int(LItem, 'OtherActionID'), True);
        if TJsonHelper.Int(LItem, 'ActionComboID') <> C_NO_ID then
          LConflicts.AddOrSetValue(-TJsonHelper.Int(LItem, 'OtherActionID'), True);
      end;
      for LItem in Items(C_PART_ACTIONS) do
      begin
        if LItem <> LAction then
          AddCombo;
      end;
    finally
      LConflicts.Free;
    end;
    if LAction <> nil then
      LoadCard(LAction)
    else
    begin
      LAction := NewAction;
      try
        LoadCard(LAction);
      finally
        LAction.Free;
      end;
      for LRow in FOperators.Rows do
        LRow.Ticks[C_COL_SELLING] := LRow.Ticks[C_COL_SELLING] and (FCategoryID <> C_COMPULSORY) and
          (FCategoryID <> C_HONEYMOON) and (FCategoryID <> C_COMPANY_CARD) and (FCategoryID <> C_EXPEDIENT) and
          (FCategoryID <> C_GROUP_REDUCTION);
    end;
  finally
    LRoot.Free;
  end;
  for LRow in FPayments.Rows do
    LRow.LoadedValues := Copy(LRow.Values);
  FRooms.ShowRows;
  FOperators.ShowRows;
  FCombos.ShowRows;
  ShowPaymentRows;
end;

// Ödeme satırı, operatörün işaretli olduğu taraf içindir.
procedure TfrmContractAction.ShowPaymentRows;
var
  LOperator: TTickRow;
  LRow: TTickRow;
begin
  for LRow in FPayments.Rows do
  begin
    for LOperator in FOperators.Rows do
    begin
      if LOperator.ID = LRow.OwnerID then
        LRow.IsHidden := not LOperator.Ticks[Ord(not LRow.IsBuying)];
    end;
  end;
  FPayments.ShowRows;
end;

procedure TfrmContractAction.OperatorsChanged(Sender: TObject);
begin
  ShowPaymentRows;
end;

{ Okuma }

procedure TfrmContractAction.StartLoad;
var
  LActions: string;
  LClient: THVApiClient;
  LFilter: string;
  LIsNew: Boolean;
  LSelf: TfrmContractAction;
begin
  LClient  := TAppContext.Client;
  LActions := Format('{"Language":"%s","ContractID":%d}', [TLocalizer.Language,
    TJsonHelper.Int(FContract, C_FIELD_CONTRACT)]);
  LFilter  := Format('{"Language":"%s","ActionID":%d}', [TLocalizer.Language, FActionID]);
  LIsNew   := FActionID = C_NO_ID;
  LSelf    := Self;
  FBusy    := True;
  lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  UpdateState;
  TTask.Run(
    procedure
    var
      LError: string;
      LJson: string;
      LParts: string;
    begin
      LError := '';
      LJson  := '';
      // Yeni aksiyonun odaları ve operatörleri kontratınkilerdir (Sql\102: ActionID 0 ve ContractID).
      LParts := LFilter;
      if LIsNew then
        LParts := LActions;
      try
        LJson := '{"' + C_PART_ACTIONS + '":' + LClient.EntityList(C_ENTITY, LActions) +
          ',"' + C_PART_ROOMS + '":' + LClient.EntityList('contractactionrooms', LParts) +
          ',"' + C_PART_OPERATORS + '":' + LClient.EntityList('contractactionoperators', LParts);
        if not LIsNew then
          LJson := LJson + ',"' + C_PART_PAYMENTS + '":' + LClient.EntityList('contractactionpayments', LFilter) +
            ',"' + C_PART_COMBOS + '":' + LClient.EntityList('contractactioncombos', LFilter);
        LJson := LJson + '}';
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          LSelf.ListsLoaded(LJson, LError);
        end);
    end);
end;

procedure TfrmContractAction.ListsLoaded(const AJson: string; const AError: string);
begin
  FBusy := False;
  lblInfo.Caption := AError;
  if AError = '' then
  begin
    try
      ApplyLists(AJson);
      FLoaded := True;
      if not FEntryOpen then
        lblInfo.Caption := TLocalizer.Text('Contracts.EntryClosed',
          'Contracts are still entered in the old system. The record cannot be saved yet.');
    except
      on E: Exception do
        lblInfo.Caption := E.Message;
    end;
  end;
  lblInfo.Hint := lblInfo.Caption;
  UpdateState;
end;

procedure TfrmContractAction.UpdateState;
begin
  btnSave.Enabled   := FEntryOpen and FLoaded and not FBusy;
  btnCancel.Enabled := not FBusy;
  FCard.Enabled     := FLoaded and not FBusy;
  pgcParts.Enabled  := FCard.Enabled;
end;

procedure TfrmContractAction.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Yanıt pencereye döneceği için istek sürerken pencere kapatılmaz.
  CanClose := not FBusy;
end;

{ Kayıt }

function TfrmContractAction.NumberOf(const AName: string): Double;
begin
  Result := 0;
  if HasField(AName) then
    Result := StrToFloatDef(StringReplace(FCard.Value(AName), ',', '.', []), 0, TFormatSettings.Invariant);
end;

// "7/6, 14/12" metnini [{"Stay":7,"Pay":6},{"Stay":14,"Pay":12}] yapar; boş metin boş döner.
function TfrmContractAction.TryStayPay(out AJson: string): Boolean;
var
  LItem: TJSONObject;
  LItems: TJSONArray;
  LPair: string;
  LParts: TArray<string>;
  LPay: Integer;
  LStay: Integer;
begin
  AJson  := '';
  Result := True;
  LItems := TJSONArray.Create;
  try
    for LPair in FCard.Value(C_FIELD_STAY_PAY).Split([',', ';', ' '], TStringSplitOptions.ExcludeEmpty) do
    begin
      LParts := LPair.Split(['/']);
      LStay  := 0;
      LPay   := 0;
      Result := Result and (Length(LParts) = 2) and TryStrToInt(LParts[0], LStay) and TryStrToInt(LParts[1], LPay) and
        (LPay > 0) and (LStay > LPay);
      if Result then
      begin
        LItem := TJSONObject.Create;
        LItems.AddElement(LItem);
        LItem.AddPair(C_FIELD_STAY, TJSONNumber.Create(LStay));
        LItem.AddPair(C_FIELD_PAY, TJSONNumber.Create(LPay));
      end;
    end;
    if Result and (LItems.Count > 0) then
      AJson := LItems.ToJSON;
  finally
    LItems.Free;
  end;
end;

// Kartın gönderilecek değerleri. Boş sayı 0'dır, boş tarih kayıttaki tarihi temizler; alt türün kapattığı alan boşalır.
function TfrmContractAction.CardJson: TJSONObject;
var
  LName: string;
  LStayPay: string;

  procedure Replace(const AName: string; AValue: TJSONValue);
  begin
    Result.RemovePair(AName).Free;
    Result.AddPair(AName, AValue);
  end;

begin
  Result := TJSONObject.Create;
  FCard.WriteTo(Result);
  for LName in FLabels.Keys do
  begin
    if not FLabels[LName].FocusControl.Enabled then
      Replace(LName, TJSONNumber.Create(0))
    else if TJsonHelper.Find(Result, LName) is TJSONNull then
    begin
      if (LName = C_FIELD_SIGNED) or (LName = C_FIELD_PAY_DATE) then
        Replace(LName, TJSONString.Create(C_NO_DATE))
      else
        Replace(LName, TJSONNumber.Create(0));
    end;
  end;
  if HasField(C_FIELD_STAY_PAY) then
  begin
    LStayPay := '';
    if FLabels[C_FIELD_STAY_PAY].FocusControl.Enabled then
      TryStayPay(LStayPay);
    Replace(C_FIELD_STAY_PAY, TJSONString.Create(LStayPay));
  end;
end;

function TfrmContractAction.CheckDates: string;
var
  LRow: TTickRow;

  function IsReversed(const AFrom: string; const ATo: string): Boolean;
  begin
    Result := (AFrom <> '') and (ATo <> '') and (AFrom > ATo);
  end;

  // Operatörün boş bıraktığı tarih karttakidir.
  function Effective(AIndex: Integer; const AName: string): string;
  begin
    Result := LRow.Values[AIndex];
    if Result = '' then
      Result := FCard.Value(AName);
  end;

begin
  Result := '';
  if (FCard.Value(C_FIELD_FROM) = '') or (FCard.Value(C_FIELD_TO) = '') or
    (FCard.Value(C_FIELD_SALES_FROM) = '') or (FCard.Value(C_FIELD_SALES_TO) = '') then
    Result := TLocalizer.Text('Contracts.ActionDates', 'The stay and sales dates are required.')
  else if IsReversed(FCard.Value(C_FIELD_FROM), FCard.Value(C_FIELD_TO)) or
    IsReversed(FCard.Value(C_FIELD_SALES_FROM), FCard.Value(C_FIELD_SALES_TO)) then
    Result := TLocalizer.Text('Contracts.DatesReversed', 'The start date cannot be after the end date.');
  for LRow in FOperators.Rows do
  begin
    if (Result = '') and LRow.HasTick and (IsReversed(Effective(1, C_FIELD_FROM), Effective(2, C_FIELD_TO)) or
      IsReversed(Effective(3, C_FIELD_SALES_FROM), Effective(4, C_FIELD_SALES_TO))) then
      Result := LRow.Texts[0] + ': ' + TLocalizer.Text('Contracts.DatesReversed',
        'The start date cannot be after the end date.');
  end;
end;

// Eski ekranın zorunlu alanları.
function TfrmContractAction.CheckCard: string;
var
  LRelationID: Integer;
  LStayPay: string;
begin
  LRelationID := C_NO_ID;
  if HasField(C_FIELD_RELATION) then
    LRelationID := FCard.ChoiceID(C_FIELD_RELATION);
  Result := CheckDates;
  if Result <> '' then
    Exit;
  if HasField(C_FIELD_RELATION) and (LRelationID = C_NO_ID) then
    Result := TLocalizer.Text('Contracts.ActionRelation', 'Choose the sub category of the action.')
  else if (FCategoryID = C_EB_NORMAL) and (FCard.Value(C_FIELD_PAY_DATE) <> '') and
    (FCard.Value(C_FIELD_PAY_DATE) < FCard.Value(C_FIELD_SALES_TO)) then
    Result := TLocalizer.Message(C_MSG_PAYMENT_DATE, 'The payment date cannot be before the sales end date!')
  else if (LRelationID = C_STAY_PAY) and (not TryStayPay(LStayPay) or (LStayPay = '')) then
    Result := TLocalizer.Text('Contracts.StayPayInvalid', 'Enter the stay and pay days like this: 7/6, 14/12')
  else if FCard.ChoiceID(C_FIELD_AFFECTING) = C_NO_ID then
    Result := TLocalizer.Text('Contracts.ActionAffecting', 'Choose how the action affects the price.')
  else if IsZero(NumberOf(C_FIELD_AMOUNT)) then
    Result := TLocalizer.Message(C_MSG_AMOUNT, 'The entered discount amount is invalid!')
  else if (FCategoryID = C_SENIOR) and IsZero(NumberOf(C_FIELD_DAY_MAX)) then
    Result := TLocalizer.Message(C_MSG_AGE, '* Age * field must have a value...')
  else if ((LRelationID = C_CHRISTMAS) or (LRelationID = C_NEW_YEAR)) and not IsZero(NumberOf(C_FIELD_CHILD)) and
    (FCard.ChoiceID(C_FIELD_PLACE) = C_NO_ID) then
    Result := TLocalizer.Message(C_MSG_CHILD_PLACE,
      'Filling in the Field for Children option is mandatory at this stage!')
  else if IsZero(NumberOf(C_FIELD_CALCULATION)) then
    Result := TLocalizer.Message(C_MSG_CALCULATION, 'The calculation order must be different from 0!')
  else if IsZero(NumberOf(C_FIELD_CALC_EXPORT)) then
    Result := TLocalizer.Message(C_MSG_EXPORT_ORDER, 'The export order must be different from 0!');
end;

function TfrmContractAction.TickedJson(APanel: TContractTickPanel): string;
var
  LRow: TTickRow;
begin
  Result := '';
  for LRow in APanel.Rows do
  begin
    if LRow.HasTick then
      Result := JoinText(Result, ',', IntToStr(LRow.ID));
  end;
  Result := '[' + Result + ']';
end;

// Boş değer null gider: karttaki değer. Ondalık ayırıcı virgül de olabilir.
class procedure TfrmContractAction.AddOwnValues(AItem: TJSONObject; const AFields: TArray<TTickField>;
  ARow: TTickRow);
var
  LIndex: Integer;
  LValue: string;
begin
  for LIndex := 0 to High(AFields) do
  begin
    LValue := ARow.Values[LIndex];
    if LValue = '' then
      AItem.AddPair(AFields[LIndex].Name, TJSONNull.Create)
    else if AFields[LIndex].Kind = fkDate then
      AItem.AddPair(AFields[LIndex].Name, LValue)
    else
      AItem.AddPair(AFields[LIndex].Name, TJSONNumber.Create(StrToFloatDef(StringReplace(LValue, ',', '.', []), 0,
        TFormatSettings.Invariant)));
  end;
end;

// Yeni aksiyonda işaretlilerin hepsi, kayıtlı aksiyonda değişenler; değişen yoksa boş metin.
function TfrmContractAction.OperatorsJson: string;
var
  LIsNew: Boolean;
  LItem: TJSONObject;
  LItems: TJSONArray;
  LRow: TTickRow;
begin
  Result := '';
  LIsNew := FActionID = C_NO_ID;
  LItems := TJSONArray.Create;
  try
    for LRow in FOperators.Rows do
    begin
      if (LIsNew and LRow.HasTick) or (not LIsNew and LRow.IsChanged) then
      begin
        LItem := TJSONObject.Create;
        LItems.AddElement(LItem);
        LItem.AddPair(C_FIELD_OPERATOR, TJSONNumber.Create(LRow.ID));
        LItem.AddPair(C_FIELD_BUYING, TJSONNumber.Create(Ord(LRow.Ticks[0])));
        LItem.AddPair(C_FIELD_SELLING, TJSONNumber.Create(Ord(LRow.Ticks[C_COL_SELLING])));
        LItem.AddPair(C_FIELD_EXPORTING, TJSONNumber.Create(Ord(LRow.Ticks[C_COL_EXPORT])));
        AddOwnValues(LItem, FOperators.Fields, LRow);
      end;
    end;
    if LIsNew or (LItems.Count > 0) then
      Result := LItems.ToJSON;
  finally
    LItems.Free;
  end;
end;

function TfrmContractAction.PaymentsJson: string;
var
  LItem: TJSONObject;
  LItems: TJSONArray;
  LRow: TTickRow;
begin
  Result := '';
  LItems := TJSONArray.Create;
  try
    for LRow in FPayments.Rows do
    begin
      if LRow.IsChanged and not LRow.IsHidden then
      begin
        LItem := TJSONObject.Create;
        LItems.AddElement(LItem);
        LItem.AddPair(C_FIELD_OPERATOR, TJSONNumber.Create(LRow.OwnerID));
        LItem.AddPair(C_FIELD_BUYING, TJSONNumber.Create(Ord(LRow.IsBuying)));
        AddOwnValues(LItem, FPayments.Fields, LRow);
      end;
    end;
    if LItems.Count > 0 then
      Result := LItems.ToJSON;
  finally
    LItems.Free;
  end;
end;

// Tarafın ilk satırında değişen oranı ve ödeme tarihini aynı taraftaki diğer satırlara yazar. AApply False ise yazmaz,
// yalnızca değişecek satır olup olmadığını söyler.
function TfrmContractAction.SpreadPayments(AApply: Boolean): Boolean;
var
  LField: Integer;
  LFirst: TTickRow;
  LIsBuying: Boolean;
  LRow: TTickRow;
begin
  Result := False;
  for LIsBuying := False to True do
  begin
    LFirst := nil;
    for LRow in FPayments.Rows do
    begin
      if not LRow.IsHidden and (LRow.IsBuying = LIsBuying) then
      begin
        if LFirst = nil then
          LFirst := LRow;
        for LField := 0 to C_PAYMENT_SHARED do
        begin
          if (LFirst.Values[LField] <> LFirst.LoadedValues[LField]) and
            (LRow.Values[LField] <> LFirst.Values[LField]) then
          begin
            Result := True;
            if AApply then
            begin
              LRow.Values[LField] := LFirst.Values[LField];
              LRow.IsChanged      := True;
            end;
          end;
        end;
      end;
    end;
  end;
end;

// Kayıt hata verirse sonraki denemede yeniden sorulmaz.
procedure TfrmContractAction.OfferPayments;
var
  LRow: TTickRow;
begin
  if SpreadPayments(False) and TfrmMessage.Confirm(C_MSG_ALL_OPERATORS, C_CONFIRM_FOCUS_NO,
    TLocalizer.Message(C_MSG_ALL_OPERATORS, 'Should the changes apply to all operators?')) then
  begin
    SpreadPayments(True);
    FPayments.ShowRows;
  end;
  for LRow in FPayments.Rows do
    LRow.LoadedValues := Copy(LRow.Values);
end;

// Değişen bir şey yoksa ADataJson boş döner.
function TfrmContractAction.TryBuildData(out ADataJson: string; out AMessage: string): Boolean;
var
  LBefore: TJSONValue;
  LCard: TJSONObject;
  LIsNew: Boolean;
  LName: string;
  LVersion: Int64;

  function IsSame(const AName: string): Boolean;
  var
    LOld: TJSONValue;
  begin
    LOld   := TJsonHelper.Find(TJSONObject(LBefore), AName);
    Result := (LOld <> nil) and (LOld.ToJSON = TJsonHelper.Find(LCard, AName).ToJSON);
  end;

  procedure AddPart(const AName: string; const AJson: string);
  begin
    if AJson <> '' then
      LCard.AddPair(AName, AJson);
  end;

begin
  ADataJson := '';
  Result    := FCard.TryValidate(AMessage) and FOperators.TryValidate(AMessage) and FPayments.TryValidate(AMessage);
  if Result then
    AMessage := CheckCard;
  Result := AMessage = '';
  if not Result then
    Exit;
  OfferPayments;
  LIsNew := FActionID = C_NO_ID;
  LCard  := CardJson;
  try
    LBefore := TJSONObject.ParseJSONValue(FCardBefore);
    try
      if not LIsNew then
      begin
        for LName in FLabels.Keys do
        begin
          if IsSame(LName) then
            LCard.RemovePair(LName).Free;
        end;
      end;
    finally
      LBefore.Free;
    end;
    if LIsNew or FRooms.HasChanges then
      AddPart('Rooms', TickedJson(FRooms));
    AddPart('Operators', OperatorsJson);
    AddPart('Payments', PaymentsJson);
    if FCombos.HasChanges then
      AddPart('Combos', TickedJson(FCombos));
    if LIsNew then
    begin
      LCard.AddPair(C_FIELD_CONTRACT, TJSONNumber.Create(TJsonHelper.Int(FContract, C_FIELD_CONTRACT)));
      LCard.AddPair(C_FIELD_CATEGORY, TJSONNumber.Create(FCategoryID));
    end;
    if LCard.Count > 0 then
    begin
      if not LIsNew and TryStrToInt64(FRowVersion, LVersion) then
        LCard.AddPair(C_FIELD_ROW_VERSION, TJSONNumber.Create(LVersion));
      ADataJson := LCard.ToJSON;
    end;
  finally
    LCard.Free;
  end;
end;

procedure TfrmContractAction.btnSaveClick(Sender: TObject);
var
  LDataJson: string;
  LMessage: string;
begin
  if FBusy or not FLoaded or not FEntryOpen then
    Exit;
  if not TryBuildData(LDataJson, LMessage) then
    lblInfo.Caption := LMessage
  else if LDataJson = '' then
    ModalResult := mrCancel
  else
    StartSave(LDataJson);
end;

procedure TfrmContractAction.StartSave(const ADataJson: string);
var
  LActionID: Integer;
  LClient: THVApiClient;
  LDataJson: string;
  LSelf: TfrmContractAction;
begin
  LClient   := TAppContext.Client;
  LDataJson := ADataJson;
  LActionID := FActionID;
  LSelf     := Self;
  FBusy     := True;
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
        LSavedID := LClient.EntitySave(C_ENTITY, LActionID, LDataJson);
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

procedure TfrmContractAction.SaveFinished(AID: Integer; const AError: string);
begin
  FBusy           := False;
  FSavedID        := AID;
  lblInfo.Caption := AError;
  lblInfo.Hint    := AError;
  UpdateState;
  if AError = '' then
    ModalResult := mrOk;
end;

end.
