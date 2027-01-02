unit fBookingConfirmations;

interface

uses
  System.Classes,
  System.JSON,
  System.UITypes,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.Grids,
  Vcl.StdCtrls,
  uBookingTexts,
  uFieldPanel,
  uRecordGrid,
  uStatePanel,
  uViewState;

type
  /// Otel teyidinin iş listesi (Reservations ekranından açılır, yetkisi form 10292; Sql\134 GetConfirmationsList):
  /// otelin reddettiği, cevabı geciken ve bildirilmemiş istekler, girişi en yakın olan önce. Satır başına bir oda;
  /// misafir bilgisi yoktur. Satırlar ilk kolondan (ya da boşluk tuşuyla) işaretlenir; başlıktan hepsini işaretlemek
  /// günü gelmemiş istekleri almaz. Seçili satırın notu (otelin nedeni ya da mailin durumu) altta yazar.
  /// "Mark as Sent" işaretli ve bildirilmemiş isteklerin, "Hotel Answer" seçili satırındır (fBookingConfirm). "Mail
  /// Again", maili gönderilemeyen ya da sonucu bilinmeyen işaretli istekleri yeniden sıraya koyar (Sql\135); maili
  /// sunucu gönderir. Çift tıklamak (Enter) kartı açar. Rezervasyon girişi eski sistemdeyken liste boştur.
  TfrmBookingConfirmations = class(TForm)
    pnlActions: TPanel;
    btnSent: TButton;
    btnAnswer: TButton;
    btnMailAgain: TButton;
    btnOpen: TButton;
    lblSelected: TLabel;
    grdList: TDrawGrid;
    pnlFooter: TPanel;
    lblCount: TLabel;
    lblInfo: TLabel;
    btnPrevious: TButton;
    btnNext: TButton;
    btnRefresh: TButton;
    btnClose: TButton;
    tmrSearch: TTimer;
    procedure btnAnswerClick(Sender: TObject);
    procedure btnMailAgainClick(Sender: TObject);
    procedure btnNextClick(Sender: TObject);
    procedure btnOpenClick(Sender: TObject);
    procedure btnPreviousClick(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnSentClick(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormResize(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure grdListDblClick(Sender: TObject);
    procedure grdListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure grdListMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure tmrSearchTimer(Sender: TObject);
  strict private
    type
      TListRow = record
        ConfirmationID: Integer;
        BookingID: Integer;
        RowVersion: Int64;
        Status: Integer;
        IsChecked: Boolean;
        IsLater: Boolean;
        /// Otelin yazdığı neden ya da mailin durumu
        Note: string;
        MailState: string;
        Title: string;
        Cells: TArray<string>;
      end;
    var
      FBusy: Boolean;
      FChoices: TBookingChoices;
      FFilter: TFieldPanel;
      FListGrid: TRecordGrid;
      FListState: TStatePanel;
      FPage: Integer;
      FRows: TArray<TListRow>;
      FTotal: Integer;
    procedure BuildFilter;
    procedure BuildGrid;
    procedure FilterChanged(Sender: TObject);
    function CurrentIndex: Integer;
    function FilterJson: string;
    procedure ListLoaded(const AJson: string; const AError: string; AState: TViewState);
    procedure LoadList;
    procedure MailAgainDone(const AError: string);
    procedure ReadRows(ARoot: TJSONValue);
    procedure RetryList(Sender: TObject);
    procedure RowSelected(Sender: TObject);
    procedure Setup(const AChoices: TBookingChoices);
    procedure ShowNote;
    procedure ShowRows;
    procedure ToggleAll;
    procedure ToggleRow(AIndex: Integer);
    procedure UpdateButtons;
    class function ViewOnlyText: string; static;
    function MailAgainIDs(out AHasUnknown: Boolean): TArray<Integer>;
    function WaitingIDs: TArray<Integer>;
  public
    class procedure Execute(const AChoices: TBookingChoices); static;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows,
  System.SysUtils,
  System.Types,
  fBooking,
  fBookingConfirm,
  fMessage,
  uApiClient,
  uAppContext,
  uAppTheme,
  uBookingConfirmations,
  uBookingUi,
  uDateText,
  uJsonHelper,
  uLocalizer,
  uNavPane,
  uShortcuts,
  uUserGrants;

const
  C_NO_ID              = 0;
  C_FIRST_PAGE         = 1;
  C_PAGE_SIZE          = 100;
  C_NO_MESSAGE         = 0;
  C_FOCUS_OK           = 1;
  C_FOCUS_NO           = 2;
  C_FIXED_ROWS         = 1;
  C_MARK_ON            = #$2611;
  C_MARK_OFF           = #$2610;
  C_ISO_DATE           = 'yyyy-mm-dd';
  C_FILTER_WORK        = 'WorkType';
  C_FILTER_HOTEL       = 'HotelID';
  C_FILTER_OPERATOR    = 'OperatorID';
  C_FILTER_FROM        = 'ArrivalFrom';
  C_FILTER_TO          = 'ArrivalTo';

  C_CAP_ALL            = 10155;   // All
  C_CAP_ARRIVAL_DATE   = 10147;   // Arrival Date
  C_CAP_DEADLINE       = 11411;   // Deadline
  C_CAP_DEPARTURE_DATE = 10148;   // Departure Date
  C_CAP_HOTEL          = 10740;   // Hotel
  C_CAP_NEXT           = 10189;   // Next
  C_CAP_NOTES          = 10243;   // Notes
  C_CAP_OPERATOR       = 10035;   // Tour Operator
  C_CAP_PREVIOUS       = 10191;   // Previous
  C_CAP_RESERVATION    = 10129;   // Reservation
  C_CAP_SELECTED       = 11791;   // Selected
  C_CAP_SENT           = 14896;   // Sent
  C_CAP_SHOW           = 13012;   // Show
  C_CAP_STATUS         = 10306;   // Status
  C_CAP_TYPE           = 11901;   // Type
  C_CAP_VOUCHER        = 10096;   // Voucher

class procedure TfrmBookingConfirmations.Execute(const AChoices: TBookingChoices);
var
  LForm: TfrmBookingConfirmations;
begin
  LForm := TfrmBookingConfirmations.Create(Application);
  try
    LForm.Setup(AChoices);
    LForm.ShowModal;
  finally
    LForm.Free;
  end;
end;

procedure TfrmBookingConfirmations.Setup(const AChoices: TBookingChoices);
begin
  FChoices := AChoices;
  FPage    := C_FIRST_PAGE;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlActions, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlFooter, C_NAV_COLOR_CONTENT);
  Color                  := C_NAV_COLOR_CONTENT;
  lblCount.Font.Color    := C_NAV_COLOR_SUBTLE;
  lblInfo.Font.Color     := C_NAV_COLOR_SUBTLE;
  lblSelected.Font.Color := C_NAV_COLOR_SUBTLE;
  btnSent.Caption        := TfrmBookingConfirm.SentCaption;
  btnAnswer.Caption      := TfrmBookingConfirm.AnswerCaption;
  btnMailAgain.Caption   := TLocalizer.Text('Bookings.MailAgain', 'Mail Again');
  btnOpen.Caption        := TLocalizer.Caption(C_CAP_SHOW, 'Show');
  btnPrevious.Hint       := TLocalizer.Caption(C_CAP_PREVIOUS, 'Previous');
  btnNext.Hint           := TLocalizer.Caption(C_CAP_NEXT, 'Next');
  btnSent.Visible        := TUserGrants.Can(C_FORM_BOOKING_ENTRY, gaUpdate);
  btnAnswer.Visible      := btnSent.Visible;
  btnMailAgain.Visible   := btnSent.Visible;
  btnOpen.Visible        := TUserGrants.Can(C_FORM_BOOKING_ENTRY, gaRead);
  TBookingUi.FitForm(Self);
  BuildFilter;
  BuildGrid;
  FListState := TStatePanel.CreateOver(grdList, RetryList);
  TShortcuts.Bind(Self, scRefresh, btnRefresh);
  UpdateButtons;
  ShowNote;
end;

class function TfrmBookingConfirmations.ViewOnlyText: string;
begin
  Result := TLocalizer.Text('Bookings.ViewOnly',
    'Reservations are still entered in the old system. This screen is view only.');
end;

// Altta seçili satırın notu, yoksa ve giriş kapalıysa bunun nedeni yazar; üç satıra sığmazsa ipucunda okunur.
procedure TfrmBookingConfirmations.ShowNote;
var
  LIndex: Integer;
  LText: string;
begin
  LText  := '';
  LIndex := CurrentIndex;
  if LIndex >= 0 then
    LText := FRows[LIndex].Note;
  if (LText = '') and not FChoices.IsEntryOpen then
    LText := ViewOnlyText;
  lblInfo.Caption := LText;
  lblInfo.Hint    := LText;
end;

procedure TfrmBookingConfirmations.BuildFilter;
var
  LAll: string;
  LWork: TBookingWork;
  LWorks: TArray<TFieldChoice>;
begin
  LAll   := TLocalizer.Caption(C_CAP_ALL, 'All');
  LWorks := nil;
  for LWork := Low(TBookingWork) to High(TBookingWork) do
    LWorks := LWorks + [TFieldChoice.Create(Ord(LWork), TBookingConfirmations.WorkText(LWork))];
  HandleNeeded;
  FFilter          := TFieldPanel.CreateIn(Self, Self, alTop, FilterChanged);
  FFilter.TabOrder := 0;
  FFilter.Add(C_FILTER_WORK, TLocalizer.Caption(C_CAP_STATUS, 'Status'), fkChoice, 170);
  FFilter.Add(C_FILTER_HOTEL, TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'), fkChoice, 220);
  FFilter.Add(C_FILTER_OPERATOR, TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'), fkChoice, 170);
  FFilter.Add(C_FILTER_FROM, TLocalizer.Caption(C_CAP_ARRIVAL_DATE, 'Arrival Date'), fkDate, 110);
  FFilter.Add(C_FILTER_TO, TLocalizer.Text('Bookings.DateTo', 'To'), fkDate, 110);
  FFilter.SetChoices(C_FILTER_WORK, LWorks);
  FFilter.SetChoices(C_FILTER_HOTEL, TBookingUi.FieldChoices(FChoices, C_KIND_HOTEL, False, LAll));
  FFilter.SetChoices(C_FILTER_OPERATOR, TBookingUi.FieldChoices(FChoices, C_KIND_OPERATOR, True, LAll));
  FFilter.SetChoiceID(C_FILTER_WORK, Ord(bwToDo));
  FFilter.SetChoiceID(C_FILTER_HOTEL, C_NO_ID);
  FFilter.SetChoiceID(C_FILTER_OPERATOR, C_NO_ID);
  FFilter.Arrange;
end;

procedure TfrmBookingConfirmations.BuildGrid;
begin
  // Not, dar pencerede de görünsün diye durumun yanındadır.
  FListGrid := TRecordGrid.CreateFor(grdList, [C_MARK_OFF, TLocalizer.Caption(C_CAP_STATUS, 'Status'),
    TLocalizer.Caption(C_CAP_NOTES, 'Notes'), TLocalizer.Caption(C_CAP_TYPE, 'Type'),
    TLocalizer.Caption(C_CAP_ARRIVAL_DATE, 'Arrival Date'),
    TLocalizer.Caption(C_CAP_DEPARTURE_DATE, 'Departure Date'), TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'),
    TLocalizer.Caption(C_CAP_RESERVATION, 'Reservation'), TLocalizer.Caption(C_CAP_VOUCHER, 'Voucher'),
    TLocalizer.Caption(C_CAP_SENT, 'Sent'), TLocalizer.Caption(C_CAP_DEADLINE, 'Deadline'),
    TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator')],
    [32, 110, 200, 90, 84, 84, 170, 84, 110, 170, 120, 0], [7]);
  FListGrid.OnSelect := RowSelected;
end;

procedure TfrmBookingConfirmations.FormShow(Sender: TObject);
begin
  // Pencere başka ölçekteki ekranda açıldıysa boyu değişmiştir.
  TBookingUi.FitForm(Self);
  FormResize(Sender);
  LoadList;
end;

procedure TfrmBookingConfirmations.FormResize(Sender: TObject);
begin
  TBookingUi.WrapRow(pnlActions, [btnSent, btnAnswer, btnMailAgain, btnOpen, lblSelected]);
  if FListGrid <> nil then
    FListGrid.SizeColumns;
  if FListState <> nil then
    FListState.FitToHost;
end;

procedure TfrmBookingConfirmations.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Yanıt pencereye döneceği için istek sürerken pencere kapatılmaz.
  CanClose := not FBusy;
end;

procedure TfrmBookingConfirmations.FilterChanged(Sender: TObject);
begin
  // Yazılırken her tuşta istek gitmesin: kısa bir beklemeden sonra okunur.
  tmrSearch.Enabled := False;
  tmrSearch.Enabled := True;
end;

procedure TfrmBookingConfirmations.tmrSearchTimer(Sender: TObject);
begin
  // Sunucu beklenirken ya da üstte başka pencere açıkken zamanlayıcı açık kalır, sonra yeniden dener.
  if FBusy or (Screen.ActiveCustomForm <> Self) then
    Exit;
  tmrSearch.Enabled := False;
  FPage := C_FIRST_PAGE;
  LoadList;
end;

function TfrmBookingConfirmations.FilterJson: string;
var
  LFilter: TJSONObject;

  // Yarım yazılmış tarih gönderilmez.
  procedure AddDate(const AName: string);
  begin
    if TBookingTexts.IsRange(FFilter.Value(AName), FFilter.Value(AName)) then
      LFilter.AddPair(AName, FFilter.Value(AName));
  end;

begin
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair('Language', TLocalizer.Language);
    LFilter.AddPair(C_FILTER_WORK, TBookingConfirmations.WorkName(TBookingWork(FFilter.ChoiceID(C_FILTER_WORK))));
    LFilter.AddPair(C_FILTER_HOTEL, TJSONNumber.Create(FFilter.ChoiceID(C_FILTER_HOTEL)));
    LFilter.AddPair(C_FILTER_OPERATOR, TJSONNumber.Create(FFilter.ChoiceID(C_FILTER_OPERATOR)));
    AddDate(C_FILTER_FROM);
    AddDate(C_FILTER_TO);
    LFilter.AddPair('Page', TJSONNumber.Create(FPage));
    LFilter.AddPair('PageSize', TJSONNumber.Create(C_PAGE_SIZE));
    Result := LFilter.ToJSON;
  finally
    LFilter.Free;
  end;
end;

procedure TfrmBookingConfirmations.LoadList;
var
  LClient: THVApiClient;
  LFilterJson: string;
  LSelf: TfrmBookingConfirmations;
begin
  LFilterJson := FilterJson;
  LClient     := TAppContext.Client;
  LSelf       := Self;
  FBusy       := True;
  UpdateButtons;
  if FTotal = 0 then
    FListState.ShowState(vsLoading);
  TBookingUi.Run(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_CONFIRMATION_LIST, LFilterJson);
    end,
    procedure(const AResult: string; const AError: string; AState: TViewState)
    begin
      LSelf.ListLoaded(AResult, AError, AState);
    end);
end;

procedure TfrmBookingConfirmations.ListLoaded(const AJson: string; const AError: string; AState: TViewState);
var
  LRoot: TJSONValue;
begin
  FBusy  := False;
  FTotal := 0;
  FRows  := nil;
  if AError <> '' then
  begin
    ShowRows;
    FListState.ShowError(AState, AError);
    Exit;
  end;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    ReadRows(LRoot);
  finally
    LRoot.Free;
  end;
  ShowRows;
  // Son sayfadaki işler bitince sayfa boşalır: başa dönülür.
  if (Length(FRows) = 0) and (FPage > C_FIRST_PAGE) then
  begin
    FPage := C_FIRST_PAGE;
    LoadList;
  end
  else if Length(FRows) > 0 then
    FListState.ShowState(vsData)
  // Giriş eski sistemdeyken teyit isteği hiç oluşmaz: neden süzgeç değildir.
  else if not FChoices.IsEntryOpen then
    FListState.ShowState(vsEmpty, ViewOnlyText)
  else
    FListState.ShowState(vsNoMatch);
end;

procedure TfrmBookingConfirmations.ReadRows(ARoot: TJSONValue);
var
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TArray<TJSONObject>;
  LToday: string;
begin
  if not (ARoot is TJSONObject) then
    Exit;
  LToday := FormatDateTime(C_ISO_DATE, Date);
  FTotal := TJsonHelper.Int(TJSONObject(ARoot), 'total');
  LItems := TBookingUi.Items(TJSONObject(ARoot), 'items');
  SetLength(FRows, Length(LItems));
  for LIndex := 0 to High(LItems) do
  begin
    LItem := LItems[LIndex];
    FRows[LIndex].ConfirmationID := TJsonHelper.Int(LItem, 'ConfirmationID');
    FRows[LIndex].BookingID      := TJsonHelper.Int(LItem, 'BookingID');
    FRows[LIndex].RowVersion     := StrToInt64Def(TJsonHelper.Str(LItem, 'RowVersion'), 0);
    FRows[LIndex].Status         := TJsonHelper.Int(LItem, 'Status');
    FRows[LIndex].IsChecked      := False;
    FRows[LIndex].IsLater        := TBookingConfirmations.IsLater(LItem, LToday);
    FRows[LIndex].MailState      := TJsonHelper.Str(LItem, 'MailState');
    FRows[LIndex].Note           := TJsonHelper.Str(LItem, 'Reason');
    if FRows[LIndex].Note = '' then
      FRows[LIndex].Note := TBookingConfirmations.MailText(FRows[LIndex].MailState,
        TJsonHelper.Str(LItem, 'MailError'));
    FRows[LIndex].Title          := Format('%d  %s  %s  %s', [FRows[LIndex].BookingID,
      TJsonHelper.Str(LItem, 'Voucher'), TJsonHelper.Str(LItem, 'HotelName'),
      TDateText.Show(TJsonHelper.Str(LItem, 'ArrivalDate'))]);
    FRows[LIndex].Cells          := [TBookingConfirmations.WorkText(TJsonHelper.Str(LItem, 'WorkType')),
      FRows[LIndex].Note, TBookingConfirmations.RequestText(TJsonHelper.Int(LItem, 'RequestType')),
      TJsonHelper.Str(LItem, 'ArrivalDate'), TJsonHelper.Str(LItem, 'DepartureDate'),
      TJsonHelper.Str(LItem, 'HotelName'),
      TJsonHelper.Str(LItem, 'BookingID'), TJsonHelper.Str(LItem, 'Voucher'),
      TBookingConfirmations.SentText(LItem, LToday), TJsonHelper.LocalTimeText(TJsonHelper.Str(LItem, 'DueAt')),
      TJsonHelper.Str(LItem, 'OperatorCode')];
  end;
end;

procedure TfrmBookingConfirmations.ShowRows;
var
  LChecked: Integer;
  LCount: string;
  LFirst: Integer;
  LIndex: Integer;
  LMark: string;
  LRows: TArray<TRecordRow>;
begin
  LChecked := 0;
  SetLength(LRows, Length(FRows));
  for LIndex := 0 to High(FRows) do
  begin
    LMark := C_MARK_OFF;
    if FRows[LIndex].IsChecked then
    begin
      LMark := C_MARK_ON;
      Inc(LChecked);
    end;
    LRows[LIndex] := TRecordRow.Create(FRows[LIndex].ConfirmationID, TArray<string>.Create(LMark) +
      FRows[LIndex].Cells);
  end;
  FListGrid.SetRows(LRows, FListGrid.CurrentID);
  LCount := '0';
  if Length(FRows) > 0 then
  begin
    LFirst := (FPage - 1) * C_PAGE_SIZE;
    LCount := Format('%d - %d / %d', [LFirst + 1, LFirst + Length(FRows), FTotal]);
  end;
  lblCount.Caption    := LCount;
  lblSelected.Caption := Format('%s: %d', [TLocalizer.Caption(C_CAP_SELECTED, 'Selected'), LChecked]);
  UpdateButtons;
  ShowNote;
end;

// Seçili satırın FRows'taki yeri; seçim yoksa -1.
function TfrmBookingConfirmations.CurrentIndex: Integer;
var
  LIndex: Integer;
begin
  Result := -1;
  for LIndex := 0 to High(FRows) do
  begin
    if FRows[LIndex].ConfirmationID = FListGrid.CurrentID then
      Result := LIndex;
  end;
end;

// İşaretli satırlardan otele bildirilmemiş olanlar.
function TfrmBookingConfirmations.WaitingIDs: TArray<Integer>;
var
  LRow: TListRow;
begin
  Result := nil;
  for LRow in FRows do
  begin
    if LRow.IsChecked and (LRow.Status = C_CONFIRM_WAITING) then
      Result := Result + [LRow.ConfirmationID];
  end;
end;

// İşaretli satırlardan maili yeniden gönderilebilecekler. AHasUnknown: birinin maili otele ulaşmış olabilir.
function TfrmBookingConfirmations.MailAgainIDs(out AHasUnknown: Boolean): TArray<Integer>;
var
  LRow: TListRow;
begin
  Result      := nil;
  AHasUnknown := False;
  for LRow in FRows do
  begin
    if LRow.IsChecked and TBookingConfirmations.CanMailAgain(LRow.MailState) then
    begin
      Result      := Result + [LRow.ConfirmationID];
      AHasUnknown := AHasUnknown or (LRow.MailState = C_MAIL_UNKNOWN);
    end;
  end;
end;

procedure TfrmBookingConfirmations.UpdateButtons;
var
  LCanChange: Boolean;
  LHasUnknown: Boolean;
begin
  LCanChange          := not FBusy and FChoices.IsEntryOpen;
  btnSent.Enabled     := LCanChange and (Length(WaitingIDs) > 0);
  btnAnswer.Enabled   := LCanChange and (CurrentIndex >= 0);
  btnMailAgain.Enabled := LCanChange and (Length(MailAgainIDs(LHasUnknown)) > 0);
  btnOpen.Enabled     := not FBusy and (CurrentIndex >= 0);
  btnPrevious.Enabled := not FBusy and (FPage > C_FIRST_PAGE);
  btnNext.Enabled     := not FBusy and (FPage * C_PAGE_SIZE < FTotal);
  btnRefresh.Enabled  := not FBusy;
  btnClose.Enabled    := not FBusy;
end;

procedure TfrmBookingConfirmations.RowSelected(Sender: TObject);
begin
  UpdateButtons;
  ShowNote;
end;

procedure TfrmBookingConfirmations.RetryList(Sender: TObject);
begin
  if not FBusy then
    LoadList;
end;

procedure TfrmBookingConfirmations.ToggleRow(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex > High(FRows)) then
    Exit;
  FRows[AIndex].IsChecked := not FRows[AIndex].IsChecked;
  ShowRows;
end;

// Hepsi işaretliyse kaldırır, değilse hepsini işaretler. Günü gelmemiş istek yalnızca satırından işaretlenir.
procedure TfrmBookingConfirmations.ToggleAll;
var
  LIndex: Integer;
  LIsAll: Boolean;
begin
  LIsAll := True;
  for LIndex := 0 to High(FRows) do
    LIsAll := LIsAll and (FRows[LIndex].IsChecked or FRows[LIndex].IsLater);
  for LIndex := 0 to High(FRows) do
    FRows[LIndex].IsChecked := not LIsAll and (FRows[LIndex].IsChecked or not FRows[LIndex].IsLater);
  ShowRows;
end;

procedure TfrmBookingConfirmations.grdListMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
var
  LCol: Integer;
  LRow: Integer;
begin
  if FBusy or (Button <> TMouseButton.mbLeft) then
    Exit;
  grdList.MouseToCell(X, Y, LCol, LRow);
  if (LCol = 0) and (LRow = 0) then
    ToggleAll
  else if LCol = 0 then
    ToggleRow(LRow - C_FIXED_ROWS);
end;

procedure TfrmBookingConfirmations.grdListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_SPACE) and not FBusy then
  begin
    Key := 0;
    ToggleRow(CurrentIndex);
  end
  else if Key = VK_RETURN then
  begin
    Key := 0;
    btnOpenClick(Sender);
  end;
end;

procedure TfrmBookingConfirmations.grdListDblClick(Sender: TObject);
var
  LCol: Integer;
  LPoint: TPoint;
  LRow: Integer;
begin
  // Başlığa ve onay kolonuna çift tıklamak kartı açmaz.
  LPoint := grdList.ScreenToClient(Mouse.CursorPos);
  grdList.MouseToCell(LPoint.X, LPoint.Y, LCol, LRow);
  if (LRow >= C_FIXED_ROWS) and (LCol > 0) then
    btnOpenClick(Sender);
end;

// Kartta teyit de yazılabildiği için liste her zaman yeniden okunur.
procedure TfrmBookingConfirmations.btnOpenClick(Sender: TObject);
var
  LIndex: Integer;
begin
  LIndex := CurrentIndex;
  if FBusy or (LIndex < 0) or not TUserGrants.Can(C_FORM_BOOKING_ENTRY, gaRead) then
    Exit;
  TfrmBooking.Execute(FRows[LIndex].BookingID, FChoices);
  LoadList;
end;

procedure TfrmBookingConfirmations.btnSentClick(Sender: TObject);
begin
  // Başlık işaretli satırların sayısıdır; bildirilmiş olanlar pencerede yazan istek sayısına girmez.
  if not FBusy and TfrmBookingConfirm.ExecuteSent(WaitingIDs, lblSelected.Caption) then
    LoadList;
end;

procedure TfrmBookingConfirmations.btnMailAgainClick(Sender: TObject);
var
  LBody: string;
  LClient: THVApiClient;
  LHasUnknown: Boolean;
  LIDs: TArray<Integer>;
  LSelf: TfrmBookingConfirmations;
begin
  LIDs := MailAgainIDs(LHasUnknown);
  if FBusy or (Length(LIDs) = 0) then
    Exit;
  if LHasUnknown and not TfrmMessage.Confirm(C_NO_MESSAGE, C_FOCUS_NO, TLocalizer.Text('Bookings.MailAgainAsk',
    'The hotel may already have received this mail and can get it twice. Mail again?')) then
    Exit;
  LClient := TAppContext.Client;
  LBody   := TBookingConfirmations.MailAgainBody(LIDs);
  LSelf   := Self;
  FBusy   := True;
  UpdateButtons;
  TBookingUi.Run(
    function: string
    begin
      Result := LClient.MailBookingConfirmationsAgain(LBody);
    end,
    procedure(const AResult: string; const AError: string; AState: TViewState)
    begin
      LSelf.MailAgainDone(AError);
    end);
end;

// Hata, isteklerin bu arada değiştiği anlamına gelebilir; liste her durumda yeniden okunur.
procedure TfrmBookingConfirmations.MailAgainDone(const AError: string);
begin
  FBusy := False;
  if AError <> '' then
    TfrmMessage.Execute(C_NO_MESSAGE, C_FOCUS_OK, AError);
  LoadList;
end;

procedure TfrmBookingConfirmations.btnAnswerClick(Sender: TObject);
var
  LIndex: Integer;
begin
  LIndex := CurrentIndex;
  if FBusy or (LIndex < 0) then
    Exit;
  if TfrmBookingConfirm.ExecuteAnswer(FRows[LIndex].ConfirmationID, FRows[LIndex].RowVersion,
    FRows[LIndex].Title) then
    LoadList;
end;

procedure TfrmBookingConfirmations.btnPreviousClick(Sender: TObject);
begin
  if FBusy or (FPage <= C_FIRST_PAGE) then
    Exit;
  Dec(FPage);
  LoadList;
end;

procedure TfrmBookingConfirmations.btnNextClick(Sender: TObject);
begin
  if FBusy or (FPage * C_PAGE_SIZE >= FTotal) then
    Exit;
  Inc(FPage);
  LoadList;
end;

procedure TfrmBookingConfirmations.btnRefreshClick(Sender: TObject);
begin
  RetryList(Sender);
end;

end.
