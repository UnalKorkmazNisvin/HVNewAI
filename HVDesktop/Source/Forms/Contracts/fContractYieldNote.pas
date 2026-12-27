unit fContractYieldNote;

interface

uses
  System.Classes,
  System.JSON,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.StdCtrls,
  uContractTickPanel,
  fContractAllotment;

type
  /// Yield notu (Sql\124 CrudYieldNotes; form 10247; eski Yield Notes penceresi). Not, işaretli odalar ve operatörler
  /// için konaklama ve satış tarihleriyle yazılır; kontratın kendi operatörünü sunucu ekler. Metin yalnızca "Send With
  /// Prices" işaretliyse boş olabilir. Kontrat girişi eski sistemdeyken ('ContractEntryOpen' = 0) pencere açılır,
  /// kayıt kapalıdır.
  TfrmContractYieldNote = class(TForm)
    lblContract: TLabel;
    lblNoteDate: TLabel;
    dtpNoteDate: TDateTimePicker;
    lblDateFrom: TLabel;
    dtpDateFrom: TDateTimePicker;
    lblDateTo: TLabel;
    dtpDateTo: TDateTimePicker;
    lblSalesFrom: TLabel;
    dtpSalesFrom: TDateTimePicker;
    lblSalesTo: TLabel;
    dtpSalesTo: TDateTimePicker;
    lblApplication: TLabel;
    cmbApplication: TComboBox;
    lblNotes: TLabel;
    mmoNotes: TMemo;
    chkPriced: TCheckBox;
    chkApproved: TCheckBox;
    pnlRooms: TPanel;
    pnlOperators: TPanel;
    lblInfo: TLabel;
    btnSave: TButton;
    btnCancel: TButton;
    procedure btnSaveClick(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
  strict private
    FBusy: Boolean;
    FCanSave: Boolean;
    /// Yeni notta 0.
    FNoteID: Integer;
    FOperators: TContractTickPanel;
    FRooms: TContractTickPanel;
    FRowVersion: Int64;
    FStart: TAllotmentStart;
    /// Metinsiz kaydedilebilen not: eskiden gelen, yeni satış tarihi taşıyan kayıt.
    FHasSoldDate: Boolean;
    function CheckInputs: string;
    function DataJson: string;
    procedure FillPanels(ANote: TJSONObject);
    procedure SaveFinished(const AError: string);
    procedure SetBusy(ABusy: Boolean);
    procedure Setup(const AStart: TAllotmentStart; ANote: TJSONObject; ACanSave: Boolean);
    procedure ShowNote(ANote: TJSONObject);
    procedure StartSave;
    /// İşaretli satırların numaraları, virgülle.
    class function TickedIDs(APanel: TContractTickPanel): string; static;
  public
    /// ANote yieldnotes satırıdır; yeni notta nil. Kaydedildiyse True. ACanSave False ise not yalnızca gösterilir.
    class function Execute(const AStart: TAllotmentStart; ANote: TJSONObject; ACanSave: Boolean): Boolean; static;
  end;

implementation

{$R *.dfm}

uses
  System.DateUtils,
  System.Math,
  System.SysUtils,
  System.Threading,
  uApiClient,
  uAppContext,
  uAppTheme,
  uJsonHelper,
  uLocalizer,
  uNavPane,
  fMessage;

const
  C_ENTITY_NOTES       = 'yieldnotes';
  C_APPLICATION_STAY   = 14129;   // Stay (Konaklama)
  C_APPLICATION_ENTRY  = 14128;   // Arrival (Giriş)
  // cmbApplication'ın satır sırası.
  C_ITEM_STAY          = 0;
  C_ITEM_ENTRY         = 1;
  C_STATUS_APPROVED    = 1;
  C_STATUS_DRAFT       = 3;

  C_CAP_OPERATOR       = 10035;   // Tour Operator (Tur Operatörü)
  C_CAP_CODE           = 10615;   // Code (Kodu)
  C_CAP_ROOM           = 10691;   // Room (Oda)
  C_CAP_YIELD_NOTES    = 14480;   // Yield Notes (Yield Notları)
  C_CAP_LOADING        = 23713;   // Loading...
  C_MSG_SALES_REVERSED = 21085;   // The sales start date cannot be greater than the sales end date...
  C_MSG_LONG_RANGE     = 22784;   // The number of Days to be processed is greater than 14, will you continue?
  C_MSG_NO_NOTES       = 22860;   // Sorry, can't proceed without notes!

  C_NO_ID              = 0;
  C_FLAG_ON            = 1;
  C_CONFIRM_FOCUS_NO   = 2;
  C_LONG_RANGE         = 14;
  C_DATE_LENGTH        = 10;
  C_WIDTH_CODE         = 90;
  C_FORMAT_JSON        = 'yyyy"-"mm"-"dd';

function IsoDate(ADate: TDate): string;
begin
  Result := FormatDateTime(C_FORMAT_JSON, ADate);
end;

// Kaydın tarihi; okunamazsa ADefault (seçici 1900'den önceki tarihi kabul etmez).
function DateOfField(ANote: TJSONObject; const AField: string; ADefault: TDate): TDate;
var
  LDate: TDateTime;
begin
  Result := ADefault;
  if TryISO8601ToDate(Copy(TJsonHelper.Str(ANote, AField), 1, C_DATE_LENGTH), LDate) then
    Result := DateOf(LDate);
end;

// AID, virgülle ayrılmış numaralardan biri mi?
function HasID(const AIDs: string; AID: Integer): Boolean;
begin
  Result := Pos(',' + IntToStr(AID) + ',', ',' + AIDs + ',') > 0;
end;

{ TfrmContractYieldNote }

class function TfrmContractYieldNote.Execute(const AStart: TAllotmentStart; ANote: TJSONObject;
  ACanSave: Boolean): Boolean;
var
  LForm: TfrmContractYieldNote;
begin
  LForm := TfrmContractYieldNote.Create(Application);
  try
    LForm.Setup(AStart, ANote, ACanSave);
    Result := LForm.ShowModal = mrOk;
  finally
    LForm.Free;
  end;
end;

procedure TfrmContractYieldNote.Setup(const AStart: TAllotmentStart; ANote: TJSONObject; ACanSave: Boolean);
begin
  FStart   := AStart;
  FCanSave := ACanSave;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  Caption             := TLocalizer.Caption(C_CAP_YIELD_NOTES, 'Yield Notes');
  lblContract.Caption := AStart.Title;
  lblInfo.Font.Color  := C_NAV_COLOR_SUBTLE;
  cmbApplication.Items.Add(TLocalizer.Caption(C_APPLICATION_STAY, 'Stay'));
  cmbApplication.Items.Add(TLocalizer.Caption(C_APPLICATION_ENTRY, 'Arrival'));
  ShowNote(ANote);
  FillPanels(ANote);
  SetBusy(False);
  if not AStart.IsEntryOpen then
    lblInfo.Caption := TLocalizer.Text('Contracts.YieldNotesClosed',
      'Yield notes are still entered in the old system. The note cannot be saved yet.')
  else
    lblInfo.Caption := TLocalizer.Text('Contracts.YieldNoteHint',
      'The tour operator of the contract is always added to the note.');
end;

// Yeni notta günler Yield tablosunda seçili gün, seçim yoksa bugündür; satış bugünden konaklamanın sonuna kadardır.
procedure TfrmContractYieldNote.ShowNote(ANote: TJSONObject);
var
  LDay: TDate;
begin
  LDay := FStart.Day;
  if LDay = 0 then
    LDay := Date;
  if (LDay < FStart.DateFrom) or (LDay > FStart.DateTo) then
    LDay := FStart.DateFrom;
  dtpNoteDate.Date         := Date;
  dtpDateFrom.Date         := LDay;
  dtpDateTo.Date           := LDay;
  dtpSalesFrom.Date        := Min(Date, LDay);
  dtpSalesTo.Date          := LDay;
  cmbApplication.ItemIndex := C_ITEM_STAY;
  chkApproved.Checked      := True;
  FNoteID                  := C_NO_ID;
  if ANote = nil then
    Exit;
  FNoteID           := TJsonHelper.Int(ANote, 'YieldNoteID');
  FRowVersion       := StrToInt64Def(TJsonHelper.Str(ANote, 'RowVersion'), 0);
  FHasSoldDate      := TJsonHelper.Str(ANote, 'NewSoldDate') <> '';
  dtpNoteDate.Date  := DateOfField(ANote, 'NoteDate', Date);
  dtpDateFrom.Date  := DateOfField(ANote, 'DateFrom', LDay);
  dtpDateTo.Date    := DateOfField(ANote, 'DateTo', LDay);
  dtpSalesFrom.Date := DateOfField(ANote, 'SalesFrom', LDay);
  dtpSalesTo.Date   := DateOfField(ANote, 'SalesTo', LDay);
  if TJsonHelper.Int(ANote, 'ApplicationID') = C_APPLICATION_ENTRY then
    cmbApplication.ItemIndex := C_ITEM_ENTRY;
  chkPriced.Checked   := TJsonHelper.Int(ANote, 'IsPriced') = C_FLAG_ON;
  chkApproved.Checked := TJsonHelper.Int(ANote, 'Status') = C_STATUS_APPROVED;
  mmoNotes.Text       := TJsonHelper.Str(ANote, 'Notes');
end;

procedure TfrmContractYieldNote.FillPanels(ANote: TJSONObject);
var
  LChoice: TAllotmentChoice;
  LOperatorIDs: string;
  LRoomIDs: string;
  LTick: string;
begin
  LRoomIDs     := IntToStr(FStart.RoomID);
  LOperatorIDs := IntToStr(FStart.OperatorID);
  if ANote <> nil then
  begin
    LRoomIDs     := TJsonHelper.Str(ANote, 'RoomIDs');
    LOperatorIDs := TJsonHelper.Str(ANote, 'OperatorIDs');
  end;
  LTick  := TLocalizer.Text('Contracts.Include', 'Include');
  FRooms := TContractTickPanel.CreateIn(Self, pnlRooms, [TLocalizer.Caption(C_CAP_CODE, 'Code'),
    TLocalizer.Caption(C_CAP_ROOM, 'Room')], [C_WIDTH_CODE, 0], [LTick], [],
    TLocalizer.Text('Contracts.IncludeHint', 'Click the column title to select all.'), nil);
  for LChoice in FStart.Rooms do
    FRooms.AddRow(LChoice.ID, [LChoice.Code, LChoice.Name], [HasID(LRoomIDs, LChoice.ID) or
      (Length(FStart.Rooms) = 1)]);
  FRooms.ShowRows;

  FOperators := TContractTickPanel.CreateIn(Self, pnlOperators, [TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator')],
    [0], [LTick], [], '', nil);
  FOperators.ClearsGroup := True;
  for LChoice in FStart.Operators do
    FOperators.AddRow(LChoice.ID, [LChoice.Name], [HasID(LOperatorIDs, LChoice.ID)]).GroupCode := LChoice.GroupCode;
  FOperators.ShowRows;
  FRooms.FitForm(Self);
end;

procedure TfrmContractYieldNote.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Yanıt pencereye döneceği için istek sürerken pencere kapatılmaz.
  CanClose := not FBusy;
end;

class function TfrmContractYieldNote.TickedIDs(APanel: TContractTickPanel): string;
var
  LRow: TTickRow;
begin
  Result := '';
  for LRow in APanel.Rows do
  begin
    if LRow.HasTick then
    begin
      if Result <> '' then
        Result := Result + ',';
      Result := Result + IntToStr(LRow.ID);
    end;
  end;
end;

// Eksik ya da hatalı girişin metni; giriş tamamsa boş.
function TfrmContractYieldNote.CheckInputs: string;
begin
  Result := '';
  if DateOf(dtpDateFrom.Date) > DateOf(dtpDateTo.Date) then
    Result := TLocalizer.Text('Contracts.DatesReversed', 'The start date cannot be after the end date.')
  else if (DateOf(dtpDateFrom.Date) < FStart.DateFrom) or (DateOf(dtpDateTo.Date) > FStart.DateTo) then
    Result := Format(TLocalizer.Text('Contracts.DatesOutside', 'The dates must be within the contract: %s - %s'),
      [DateToStr(FStart.DateFrom), DateToStr(FStart.DateTo)])
  else if DateOf(dtpSalesFrom.Date) > DateOf(dtpSalesTo.Date) then
    Result := TLocalizer.Message(C_MSG_SALES_REVERSED,
      'The sales start date cannot be greater than the sales end date...')
  else if (Trim(mmoNotes.Text) = '') and not chkPriced.Checked and not FHasSoldDate then
    Result := TLocalizer.Message(C_MSG_NO_NOTES, 'Sorry, can''t proceed without notes!')
  else if (TickedIDs(FRooms) = '') and ((FNoteID = C_NO_ID) or FRooms.HasChanges) then
    Result := TLocalizer.Text('Contracts.SelectRoom', 'Select at least one room.');
end;

function TfrmContractYieldNote.DataJson: string;
var
  LApplicationID: Integer;
  LJson: TJSONObject;
  LStatus: Integer;
begin
  LApplicationID := C_APPLICATION_STAY;
  if cmbApplication.ItemIndex = C_ITEM_ENTRY then
    LApplicationID := C_APPLICATION_ENTRY;
  LStatus := C_STATUS_DRAFT;
  if chkApproved.Checked then
    LStatus := C_STATUS_APPROVED;
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('ContractID', TJSONNumber.Create(FStart.ContractID));
    LJson.AddPair('NoteDate', IsoDate(dtpNoteDate.Date));
    LJson.AddPair('DateFrom', IsoDate(dtpDateFrom.Date));
    LJson.AddPair('DateTo', IsoDate(dtpDateTo.Date));
    LJson.AddPair('SalesFrom', IsoDate(dtpSalesFrom.Date));
    LJson.AddPair('SalesTo', IsoDate(dtpSalesTo.Date));
    LJson.AddPair('ApplicationID', TJSONNumber.Create(LApplicationID));
    LJson.AddPair('IsPriced', TJSONNumber.Create(Ord(chkPriced.Checked)));
    LJson.AddPair('Status', TJSONNumber.Create(LStatus));
    LJson.AddPair('Notes', Trim(mmoNotes.Text));
    // Değişmeyen seçim gönderilmez: notun, kontrattan sonradan çıkmış odası ya da operatörü korunur.
    if (FNoteID = C_NO_ID) or FRooms.HasChanges then
      LJson.AddPair('RoomIDs', TickedIDs(FRooms));
    if (FNoteID = C_NO_ID) or FOperators.HasChanges then
      LJson.AddPair('OperatorIDs', TickedIDs(FOperators));
    if FNoteID <> C_NO_ID then
      LJson.AddPair('RowVersion', TJSONNumber.Create(FRowVersion));
    Result := LJson.ToJSON;
  finally
    LJson.Free;
  end;
end;

{ Kayıt }

procedure TfrmContractYieldNote.SetBusy(ABusy: Boolean);
begin
  FBusy := ABusy;
  if ABusy then
    lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  btnSave.Enabled        := FCanSave and not ABusy;
  btnCancel.Enabled      := not ABusy;
  dtpNoteDate.Enabled    := not ABusy;
  dtpDateFrom.Enabled    := not ABusy;
  dtpDateTo.Enabled      := not ABusy;
  dtpSalesFrom.Enabled   := not ABusy;
  dtpSalesTo.Enabled     := not ABusy;
  cmbApplication.Enabled := not ABusy;
  chkPriced.Enabled      := not ABusy;
  chkApproved.Enabled    := not ABusy;
  mmoNotes.Enabled       := not ABusy;
  pnlRooms.Enabled       := not ABusy;
  pnlOperators.Enabled   := not ABusy;
end;

procedure TfrmContractYieldNote.btnSaveClick(Sender: TObject);
var
  LError: string;
begin
  if FBusy or not FCanSave then
    Exit;
  LError := CheckInputs;
  if LError <> '' then
    lblInfo.Caption := LError
  else if (DaysBetween(DateOf(dtpDateFrom.Date), DateOf(dtpDateTo.Date)) <= C_LONG_RANGE) or
    TfrmMessage.Confirm(C_MSG_LONG_RANGE, C_CONFIRM_FOCUS_NO, TLocalizer.Message(C_MSG_LONG_RANGE,
    'The number of Days to be processed is greater than 14, will you continue?')) then
    StartSave;
end;

procedure TfrmContractYieldNote.StartSave;
var
  LClient: THVApiClient;
  LDataJson: string;
  LNoteID: Integer;
  LSelf: TfrmContractYieldNote;
begin
  LClient   := TAppContext.Client;
  LDataJson := DataJson;
  LNoteID   := FNoteID;
  LSelf     := Self;
  SetBusy(True);
  TTask.Run(
    procedure
    var
      LError: string;
    begin
      LError := '';
      try
        LClient.EntitySave(C_ENTITY_NOTES, LNoteID, LDataJson);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          LSelf.SaveFinished(LError);
        end);
    end);
end;

procedure TfrmContractYieldNote.SaveFinished(const AError: string);
begin
  SetBusy(False);
  lblInfo.Caption := AError;
  if AError = '' then
    ModalResult := mrOk;
end;

end.
