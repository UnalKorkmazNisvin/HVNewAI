unit fContractAllotment;

interface

uses
  System.Classes,
  System.SysUtils,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.StdCtrls,
  uApiClient,
  uContractTickPanel;

type
  /// Kontratın odası ya da operatörü.
  TAllotmentChoice = record
    ID: Integer;
    Code: string;
    Name: string;
    /// Operatörde birlikte işaretlenenlerin ortak kodu (uContractTexts OperatorGroup), odada boş.
    GroupCode: string;
    constructor Create(AID: Integer; const ACode: string; const AName: string; const AGroupCode: string = '');
  end;

  /// İşlemin girileceği kontrat ve pencerenin açılış değerleri.
  TAllotmentStart = record
    HotelID: Integer;
    ContractID: Integer;
    Title: string;
    /// Kontratın dönemi.
    DateFrom: TDate;
    DateTo: TDate;
    IsEntryOpen: Boolean;
    Rooms: TArray<TAllotmentChoice>;
    Operators: TArray<TAllotmentChoice>;
    /// Yield tablosunda seçili olanlar; 0 seçim yok demektir.
    RoomID: Integer;
    OperatorID: Integer;
    Day: TDate;
  end;

  /// Yeni kontenjan işlemi (Sql\107 CrudAllotmentActions; form 10247): kontenjan, stop / open / free sale, release ve
  /// minimum konaklama. İşlem işaretli her oda ile işaretli her operatöre yazılır. Eski ekranlardaki gibi kontratın
  /// bütünü (operatör 0) de işaretli gelir, aynı gruptaki operatörler birlikte işaretlenir;
  /// stop sale yalnızca operatörlere girilir ve otelin onayını bekler. "Add on Sales" işleminden sonra bu günlerde
  /// stop sale varsa satışın da açılması sorulur. Kontrat girişi eski sistemdeyken
  /// ('ContractEntryOpen' = 0) pencere açılır, kayıt kapalıdır.
  TfrmContractAllotment = class(TForm)
    lblContract: TLabel;
    lblType: TLabel;
    cmbType: TComboBox;
    lblDateFrom: TLabel;
    dtpDateFrom: TDateTimePicker;
    lblDateTo: TLabel;
    dtpDateTo: TDateTimePicker;
    lblQuantity: TLabel;
    edtQuantity: TEdit;
    lblNotes: TLabel;
    edtNotes: TEdit;
    pnlRooms: TPanel;
    pnlOperators: TPanel;
    lblInfo: TLabel;
    btnSave: TButton;
    btnCancel: TButton;
    procedure btnSaveClick(Sender: TObject);
    procedure cmbTypeChange(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
  strict private
    FBusy: Boolean;
    /// Kaydedilen işlemden sonraki adım tamamlanamadıysa nedeni; pencere kapanınca ekranda gösterilir.
    FNotice: string;
    FOperators: TContractTickPanel;
    FRooms: TContractTickPanel;
    FStart: TAllotmentStart;
    function CheckInputs: string;
    function DataJson(ATypeID: Integer): string;
    procedure FillPanels;
    class function HasStops(AClient: THVApiClient; const AStart: TAllotmentStart; const AOperatorIDs: TArray<Integer>;
      const ARoomIDs: TArray<Integer>; ADateFrom: TDate; ADateTo: TDate): Boolean; static;
    function HasQuantity: Boolean;
    function IsDayCount: Boolean;
    procedure SaveFinished(const AError: string; const ANotice: string; AHasStops: Boolean);
    procedure SetBusy(ABusy: Boolean);
    procedure Setup(const AStart: TAllotmentStart);
    procedure ShowType;
    procedure StartOpenSale;
    procedure StartSave;
    class function TickedIDs(APanel: TContractTickPanel): TArray<Integer>; static;
    function TypeID: Integer;
  public
    /// İşlem kaydedildiyse True. ANotice doluysa işlem kaydedildi, ancak ardından gelen adım tamamlanamadı.
    class function Execute(const AStart: TAllotmentStart; out ANotice: string): Boolean; static;
  end;

implementation

{$R *.dfm}

uses
  System.DateUtils,
  System.Generics.Collections,
  System.JSON,
  System.Math,
  System.Threading,
  uAppContext,
  uAppTheme,
  uJsonHelper,
  uLocalizer,
  uNavPane,
  fMessage;

const
  C_ENTITY_ALLOTMENTS   = 'allotments';
  C_ENTITY_ACTIONS      = 'allotmentactions';
  // İşlem türleri (Sql\107 AllotmentTypes); cmbType bu sıradadır.
  C_TYPE_MIN_STAY       = 14207;
  C_TYPE_FIXED          = 14209;
  C_TYPE_ADD_ON_SALES   = 14210;
  C_TYPE_ADD            = 14211;
  C_TYPE_REDUCE         = 14212;
  C_TYPE_RELEASE        = 14213;
  C_TYPE_STOP_SALE      = 14214;
  C_TYPE_OPEN_SALE      = 14215;
  C_TYPE_FREE_SALE      = 14216;
  C_TYPES: array[0..8] of Integer = (C_TYPE_ADD, C_TYPE_REDUCE, C_TYPE_FIXED, C_TYPE_ADD_ON_SALES, C_TYPE_STOP_SALE,
    C_TYPE_OPEN_SALE, C_TYPE_FREE_SALE, C_TYPE_RELEASE, C_TYPE_MIN_STAY);

  C_CAP_CODE            = 10615;   // Code (Kodu)
  C_CAP_LOADING         = 23713;   // Loading...
  C_CAP_OPERATOR        = 10035;   // Tour Operator (Tur Operatörü)
  C_CAP_ROOM            = 10691;   // Room (Oda)
  C_CAP_ALLOTMENT       = 13934;   // Allotment (Kontenjan)
  C_MSG_OPEN_SALE       = 20923;   // Do you want to save on open sale with the specified properties?
  C_MSG_LONG_RANGE      = 22784;   // The number of Days to be processed is greater than 14, will you continue?

  C_NO_ID               = 0;
  /// Kontratın bütününün satırı. Tabloda 0 grup başlığı demek olduğu için ayrı numara taşır; sunucuya 0 gider.
  C_WHOLE_ROW           = -1;
  C_FLAG_ON             = 1;
  C_CONFIRM_FOCUS_NO    = 2;
  C_LONG_RANGE          = 14;
  C_MAX_ROOMS           = 999;     // sunucudaki sınırlar
  C_MAX_DAYS            = 255;
  /// Kontenjan listesinin bir istekte verdiği en çok gün sayısı.
  C_LIST_DAYS           = 62;
  C_WIDTH_CODE          = 90;
  C_FORMAT_JSON         = 'yyyy"-"mm"-"dd';

function IsoDate(ADate: TDate): string;
begin
  Result := FormatDateTime(C_FORMAT_JSON, ADate);
end;

function TypeText(ATypeID: Integer): string;
begin
  case ATypeID of
    C_TYPE_FIXED:        Result := TLocalizer.Text('Contracts.TypeFixed', 'Allotment - Fixed');
    C_TYPE_ADD_ON_SALES: Result := TLocalizer.Text('Contracts.TypeAddOnSales', 'Allotment - Add on Sales (+)');
    C_TYPE_ADD:          Result := TLocalizer.Text('Contracts.TypeAdd', 'Allotment - Add (+)');
    C_TYPE_REDUCE:       Result := TLocalizer.Text('Contracts.TypeReduce', 'Allotment - Reduce (-)');
    C_TYPE_RELEASE:      Result := TLocalizer.Text('Contracts.TypeRelease', 'Release Days');
    C_TYPE_STOP_SALE:    Result := TLocalizer.Text('Contracts.TypeStopSale', 'Stop Sale');
    C_TYPE_OPEN_SALE:    Result := TLocalizer.Text('Contracts.TypeOpenSale', 'Open Sale');
    C_TYPE_FREE_SALE:    Result := TLocalizer.Text('Contracts.TypeFreeSale', 'Free Sale');
  else
    Result := TLocalizer.Text('Contracts.TypeMinStay', 'Minimum Stay');
  end;
end;

{ TAllotmentChoice }

constructor TAllotmentChoice.Create(AID: Integer; const ACode: string; const AName: string;
  const AGroupCode: string);
begin
  ID        := AID;
  Code      := ACode;
  Name      := AName;
  GroupCode := AGroupCode;
end;

{ TfrmContractAllotment }

class function TfrmContractAllotment.Execute(const AStart: TAllotmentStart; out ANotice: string): Boolean;
var
  LForm: TfrmContractAllotment;
begin
  LForm := TfrmContractAllotment.Create(Application);
  try
    LForm.Setup(AStart);
    Result  := LForm.ShowModal = mrOk;
    ANotice := LForm.FNotice;
  finally
    LForm.Free;
  end;
end;

procedure TfrmContractAllotment.Setup(const AStart: TAllotmentStart);
var
  LDay: TDate;
  LTypeID: Integer;
begin
  FStart := AStart;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  Caption             := TLocalizer.Text('Contracts.NewAllotmentAction', 'New Allotment Action');
  lblContract.Caption := AStart.Title;
  lblInfo.Font.Color  := C_NAV_COLOR_SUBTLE;
  for LTypeID in C_TYPES do
    cmbType.Items.Add(TypeText(LTypeID));
  cmbType.ItemIndex := 0;
  // Gün seçilmediyse bugün; kontratın dönemi dışında kalıyorsa dönemin ilk günü.
  LDay := AStart.Day;
  if LDay = 0 then
    LDay := Date;
  if (LDay < AStart.DateFrom) or (LDay > AStart.DateTo) then
    LDay := AStart.DateFrom;
  dtpDateFrom.Date := LDay;
  dtpDateTo.Date   := LDay;
  FillPanels;
  ShowType;
  SetBusy(False);
end;

procedure TfrmContractAllotment.FillPanels;
var
  LChoice: TAllotmentChoice;
  LGroupCode: string;
  LTick: string;
begin
  LTick  := TLocalizer.Text('Contracts.Include', 'Include');
  FRooms := TContractTickPanel.CreateIn(Self, pnlRooms, [TLocalizer.Caption(C_CAP_CODE, 'Code'),
    TLocalizer.Caption(C_CAP_ROOM, 'Room')], [C_WIDTH_CODE, 0], [LTick], [],
    TLocalizer.Text('Contracts.IncludeHint', 'Click the column title to select all.'), nil);
  for LChoice in FStart.Rooms do
    FRooms.AddRow(LChoice.ID, [LChoice.Code, LChoice.Name],
      [(LChoice.ID = FStart.RoomID) or (Length(FStart.Rooms) = 1)]);
  FRooms.ShowRows;

  FOperators := TContractTickPanel.CreateIn(Self, pnlOperators, [TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator')],
    [0], [LTick], [], '', nil);
  FOperators.AddRow(C_WHOLE_ROW, [TLocalizer.Text('Contracts.WholeContract', 'Whole Contract')], [True]);
  FOperators.ClearsGroup := True;
  LGroupCode := '';
  for LChoice in FStart.Operators do
  begin
    if LChoice.ID = FStart.OperatorID then
      LGroupCode := LChoice.GroupCode;
  end;
  for LChoice in FStart.Operators do
    FOperators.AddRow(LChoice.ID, [LChoice.Name], [(LChoice.ID = FStart.OperatorID) or ((LGroupCode <> '') and
      (LChoice.GroupCode = LGroupCode))]).GroupCode := LChoice.GroupCode;
  FOperators.ShowRows;
  FRooms.FitForm(Self);
end;

procedure TfrmContractAllotment.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Yanıt pencereye döneceği için istek sürerken pencere kapatılmaz.
  CanClose := not FBusy;
end;

function TfrmContractAllotment.TypeID: Integer;
begin
  Result := C_TYPES[Max(0, cmbType.ItemIndex)];
end;

function TfrmContractAllotment.HasQuantity: Boolean;
begin
  Result := (TypeID <> C_TYPE_STOP_SALE) and (TypeID <> C_TYPE_OPEN_SALE) and (TypeID <> C_TYPE_FREE_SALE);
end;

function TfrmContractAllotment.IsDayCount: Boolean;
begin
  Result := (TypeID = C_TYPE_RELEASE) or (TypeID = C_TYPE_MIN_STAY);
end;

procedure TfrmContractAllotment.cmbTypeChange(Sender: TObject);
begin
  ShowType;
end;

// Türün alanları. Stop sale'de kontratın bütünü satırı yoktur: yalnızca seçilen operatörlere gönderilir.
procedure TfrmContractAllotment.ShowType;
var
  LRow: TTickRow;
begin
  if IsDayCount then
    lblQuantity.Caption := TLocalizer.Text('Contracts.NumberOfDays', 'Number of Days')
  else
    lblQuantity.Caption := TLocalizer.Caption(C_CAP_ALLOTMENT, 'Allotment');
  lblQuantity.Visible := HasQuantity;
  edtQuantity.Visible := HasQuantity;
  for LRow in FOperators.Rows do
  begin
    if LRow.ID = C_WHOLE_ROW then
      LRow.IsHidden := TypeID = C_TYPE_STOP_SALE;
  end;
  FOperators.ShowRows;
  if not FStart.IsEntryOpen then
    lblInfo.Caption := TLocalizer.Text('Contracts.AllotmentClosed',
      'Allotments are still entered in the old system. The action cannot be saved yet.')
  else if TypeID = C_TYPE_STOP_SALE then
    lblInfo.Caption := TLocalizer.Text('Contracts.StopSaleHint',
      'The days are closed when the stop sale is confirmed.')
  else
    lblInfo.Caption := '';
end;

class function TfrmContractAllotment.TickedIDs(APanel: TContractTickPanel): TArray<Integer>;
var
  LRow: TTickRow;
begin
  Result := nil;
  for LRow in APanel.Rows do
  begin
    if LRow.HasTick and not LRow.IsHidden then
      Result := Result + [Max(C_NO_ID, LRow.ID)];
  end;
end;

// Eksik ya da hatalı girişin metni; giriş tamamsa boş.
function TfrmContractAllotment.CheckInputs: string;
var
  LMax: Integer;
  LQuantity: Integer;
begin
  Result := '';
  LMax   := C_MAX_ROOMS;
  if IsDayCount then
    LMax := C_MAX_DAYS;
  if DateOf(dtpDateFrom.Date) > DateOf(dtpDateTo.Date) then
    Result := TLocalizer.Text('Contracts.DatesReversed', 'The start date cannot be after the end date.')
  else if (DateOf(dtpDateFrom.Date) < FStart.DateFrom) or (DateOf(dtpDateTo.Date) > FStart.DateTo) then
    Result := Format(TLocalizer.Text('Contracts.DatesOutside', 'The dates must be within the contract: %s - %s'),
      [DateToStr(FStart.DateFrom), DateToStr(FStart.DateTo)])
  else if HasQuantity and (not TryStrToInt(Trim(edtQuantity.Text), LQuantity) or (LQuantity < 0) or
    (LQuantity > LMax)) then
    Result := Format(TLocalizer.Text('Contracts.NumberRange', 'Enter a number between 0 and %d.'), [LMax])
  else if Length(TickedIDs(FRooms)) = 0 then
    Result := TLocalizer.Text('Contracts.SelectRoom', 'Select at least one room.')
  else if Length(TickedIDs(FOperators)) = 0 then
    Result := TLocalizer.Text('Contracts.SelectOperator', 'Select at least one tour operator.');
end;

function TfrmContractAllotment.DataJson(ATypeID: Integer): string;
var
  LItem: TJSONObject;
  LItems: TJSONArray;
  LJson: TJSONObject;
  LOperatorID: Integer;
  LRoomID: Integer;
begin
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('HotelID', TJSONNumber.Create(FStart.HotelID));
    LJson.AddPair('TypeID', TJSONNumber.Create(ATypeID));
    LJson.AddPair('DateFrom', IsoDate(dtpDateFrom.Date));
    LJson.AddPair('DateTo', IsoDate(dtpDateTo.Date));
    // "Add on Sales"in ardından satış açılırken sayı gitmez.
    if HasQuantity and (ATypeID = TypeID) then
      LJson.AddPair('Quantity', TJSONNumber.Create(StrToInt(Trim(edtQuantity.Text))));
    LJson.AddPair('Notes', Trim(edtNotes.Text));
    LItems := TJSONArray.Create;
    try
      for LRoomID in TickedIDs(FRooms) do
      begin
        for LOperatorID in TickedIDs(FOperators) do
        begin
          LItem := TJSONObject.Create;
          LItems.AddElement(LItem);
          LItem.AddPair('contractID', TJSONNumber.Create(FStart.ContractID));
          LItem.AddPair('roomID', TJSONNumber.Create(LRoomID));
          LItem.AddPair('operatorID', TJSONNumber.Create(LOperatorID));
        end;
      end;
      LJson.AddPair('ItemsJson', LItems.ToJSON);
    finally
      LItems.Free;
    end;
    Result := LJson.ToJSON;
  finally
    LJson.Free;
  end;
end;

{ Kayıt }

procedure TfrmContractAllotment.SetBusy(ABusy: Boolean);
begin
  FBusy := ABusy;
  if ABusy then
    lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  btnSave.Enabled      := FStart.IsEntryOpen and not ABusy;
  btnCancel.Enabled    := not ABusy;
  cmbType.Enabled      := not ABusy;
  dtpDateFrom.Enabled  := not ABusy;
  dtpDateTo.Enabled    := not ABusy;
  edtQuantity.Enabled  := not ABusy;
  edtNotes.Enabled     := not ABusy;
  pnlRooms.Enabled     := not ABusy;
  pnlOperators.Enabled := not ABusy;
end;

procedure TfrmContractAllotment.btnSaveClick(Sender: TObject);
var
  LError: string;
begin
  if FBusy or not FStart.IsEntryOpen then
    Exit;
  LError := CheckInputs;
  if LError <> '' then
    lblInfo.Caption := LError
  else if (DaysBetween(DateOf(dtpDateFrom.Date), DateOf(dtpDateTo.Date)) <= C_LONG_RANGE) or
    TfrmMessage.Confirm(C_MSG_LONG_RANGE, C_CONFIRM_FOCUS_NO, TLocalizer.Message(C_MSG_LONG_RANGE,
    'The number of Days to be processed is greater than 14, will you continue?')) then
    StartSave;
end;

// Seçilen oda ve operatörlerden birinin bu tarihlerde satışa kapalı günü var mı (eski 'CheckForStopSales').
class function TfrmContractAllotment.HasStops(AClient: THVApiClient; const AStart: TAllotmentStart;
  const AOperatorIDs: TArray<Integer>; const ARoomIDs: TArray<Integer>; ADateFrom: TDate; ADateTo: TDate): Boolean;
var
  LFrom: TDate;
  LIndex: Integer;
  LItem: TJSONValue;
  LItems: TJSONValue;
  LOperator: Integer;
  LRoot: TJSONValue;

  function IsStoppedRoom(AItem: TJSONObject): Boolean;
  var
    LRoomID: Integer;
  begin
    Result := False;
    for LRoomID in ARoomIDs do
      Result := Result or (LRoomID = TJsonHelper.Int(AItem, 'RoomID'));
    Result := Result and (TJsonHelper.Int(AItem, 'IsStopped') = C_FLAG_ON);
  end;

begin
  Result := False;
  LFrom  := ADateFrom;
  while (LFrom <= ADateTo) and not Result do
  begin
    LOperator := 0;
    while (LOperator <= High(AOperatorIDs)) and not Result do
    begin
      LRoot := TJSONObject.ParseJSONValue(AClient.EntityList(C_ENTITY_ALLOTMENTS,
        Format('{"Language":"EN","ContractID":%d,"OperatorID":%d,"DateFrom":"%s","DateTo":"%s"}',
        [AStart.ContractID, AOperatorIDs[LOperator], IsoDate(LFrom),
        IsoDate(Min(ADateTo, IncDay(LFrom, C_LIST_DAYS - 1)))])));
      try
        LItems := nil;
        if LRoot is TJSONObject then
          LItems := TJsonHelper.Find(TJSONObject(LRoot), 'items');
        if LItems is TJSONArray then
        begin
          for LIndex := 0 to TJSONArray(LItems).Count - 1 do
          begin
            LItem := TJSONArray(LItems).Items[LIndex];
            if (LItem is TJSONObject) and IsStoppedRoom(TJSONObject(LItem)) then
              Result := True;
          end;
        end;
      finally
        LRoot.Free;
      end;
      Inc(LOperator);
    end;
    LFrom := IncDay(LFrom, C_LIST_DAYS);
  end;
end;

procedure TfrmContractAllotment.StartSave;
var
  LCheckStops: Boolean;
  LClient: THVApiClient;
  LDataJson: string;
  LFrom: TDate;
  LOperatorIDs: TArray<Integer>;
  LRoomIDs: TArray<Integer>;
  LSelf: TfrmContractAllotment;
  LStart: TAllotmentStart;
  LTo: TDate;
begin
  LClient      := TAppContext.Client;
  LDataJson    := DataJson(TypeID);
  LCheckStops  := TypeID = C_TYPE_ADD_ON_SALES;
  LOperatorIDs := TickedIDs(FOperators);
  LRoomIDs     := TickedIDs(FRooms);
  LFrom        := DateOf(dtpDateFrom.Date);
  LTo          := DateOf(dtpDateTo.Date);
  LStart       := FStart;
  LSelf        := Self;
  SetBusy(True);
  TTask.Run(
    procedure
    var
      LError: string;
      LHasStops: Boolean;
      LNotice: string;
    begin
      LError    := '';
      LNotice   := '';
      LHasStops := False;
      try
        LClient.EntitySave(C_ENTITY_ACTIONS, C_NO_ID, LDataJson);
      except
        on E: Exception do
          LError := E.Message;
      end;
      // İşlem kaydedildi: denetimin hatası kaydı başarısız göstermez.
      if LCheckStops and (LError = '') then
      begin
        try
          LHasStops := HasStops(LClient, LStart, LOperatorIDs, LRoomIDs, LFrom, LTo);
        except
          on E: Exception do
            LNotice := E.Message;
        end;
      end;
      TThread.Queue(nil,
        procedure
        begin
          LSelf.SaveFinished(LError, LNotice, LHasStops);
        end);
    end);
end;

procedure TfrmContractAllotment.SaveFinished(const AError: string; const ANotice: string; AHasStops: Boolean);
begin
  SetBusy(False);
  lblInfo.Caption := AError;
  if AError <> '' then
    Exit;
  FNotice := ANotice;
  if AHasStops and TfrmMessage.Confirm(C_MSG_OPEN_SALE, C_CONFIRM_FOCUS_NO, TLocalizer.Message(C_MSG_OPEN_SALE,
    'Do you want to save on open sale with the specified properties?')) then
    StartOpenSale
  else
    ModalResult := mrOk;
end;

// Kontenjanı artan günlerin satışı, aynı oda ve operatörler için ayrı bir işlemle açılır.
procedure TfrmContractAllotment.StartOpenSale;
var
  LClient: THVApiClient;
  LDataJson: string;
  LSelf: TfrmContractAllotment;
begin
  LClient   := TAppContext.Client;
  LDataJson := DataJson(C_TYPE_OPEN_SALE);
  LSelf     := Self;
  SetBusy(True);
  TTask.Run(
    procedure
    var
      LError: string;
    begin
      LError := '';
      try
        LClient.EntitySave(C_ENTITY_ACTIONS, C_NO_ID, LDataJson);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          // İlk işlem kaydedildiği için pencere yine kapanır: yeniden Save, kontenjanı ikinci kez eklerdi.
          LSelf.SetBusy(False);
          LSelf.FNotice     := LError;
          LSelf.ModalResult := mrOk;
        end);
    end);
end;

end.
