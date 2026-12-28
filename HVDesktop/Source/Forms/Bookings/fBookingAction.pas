unit fBookingAction;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Grids,
  uBookingDocument,
  uBookingTexts,
  uFieldPanel,
  uRecordGrid,
  uViewState;

type
  /// Rezervasyon işlemleri: kesinleştirme, yeniden hesaplama, iptal, geri açma, no-show, kilit ve kilit kaldırma. Tek
  /// rezervasyonun kartından ve izleme listesindeki toplu seçimden açılır. Kayıtlar sunucuya sırayla gider, her
  /// birinin sonucu tabloda görünür. Biri kalırsa pencere açık durur; yeniden denemede yalnızca kalanlar gider.
  /// İptalde tek kayıt için sunucunun hesapladığı ceza gösterilir.
  TfrmBookingAction = class(TForm)
    pnlHint: TPanel;
    lblHint: TLabel;
    grdTargets: TDrawGrid;
    pnlFooter: TPanel;
    lblInfo: TLabel;
    btnRun: TButton;
    btnClose: TButton;
    procedure btnRunClick(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormResize(Sender: TObject);
  strict private
    type
      TTargetState = (tsWaiting, tsDone, tsFailed);
    var
      FBusy: Boolean;
      FChanged: Boolean;
      FChoices: TBookingChoices;
      FFields: TFieldPanel;
      FGrid: TRecordGrid;
      FInput: TBookingActionInput;
      FKind: TBookingActionKind;
      FStates: TArray<TTargetState>;
      FTargets: TArray<TBookingTarget>;
      FTexts: TArray<string>;
    procedure AddFields;
    procedure ActionDone(AIndex: Integer; const AError: string; AState: TViewState);
    function HasField(const AName: string): Boolean;
    function HintText: string;
    procedure LoadPreview;
    function NextTarget(AAfter: Integer): Integer;
    procedure PreviewDone(const AJson: string; const AError: string);
    procedure ReadInput;
    procedure RunTarget(AIndex: Integer);
    procedure Setup(AKind: TBookingActionKind; const ATargets: TArray<TBookingTarget>;
      const AChoices: TBookingChoices);
    procedure ShowTargets;
    procedure UpdateState;
    function ValidateInput: string;
  public
    class function TitleOf(AKind: TBookingActionKind): string; static;
    /// En az bir rezervasyon değiştiyse True döner (pencere hatayla kapatılmış olsa da).
    class function Execute(AKind: TBookingActionKind; const ATargets: TArray<TBookingTarget>;
      const AChoices: TBookingChoices): Boolean; static;
  end;

implementation

{$R *.dfm}

uses
  System.JSON,
  System.SysUtils,
  uApiClient,
  uAppContext,
  uAppTheme,
  uBookingUi,
  uJsonHelper,
  uLocalizer,
  uNavPane;

const
  C_CAP_LOADING      = 23713;   // Loading...
  C_CAP_NO_SHOW      = 10051;   // No Show
  C_CAP_NOTES        = 10243;   // Notes
  C_CAP_REASON       = 14951;   // Modification Reason (Değişiklik Nedeni)
  C_CAP_RECALCULATE  = 14671;   // Recalculate (Tekrar Hesapla)
  C_CAP_RESERVATION  = 10129;   // Reservation
  C_CAP_STATUS       = 10306;   // Status
  C_CAP_DATE         = 10741;   // Date
  C_FIELD_REASON     = 'reasonID';
  C_FIELD_NOTES      = 'notes';
  C_FIELD_OVERRIDE   = 'overrideReason';
  C_FIELD_PENALTY    = 'penaltyNights';
  C_FIELD_BUYING     = 'buyingNights';
  C_FIELD_SELLING    = 'sellingNights';
  C_FIELD_DATE       = 'dateFrom';
  C_FIELD_ONE_WAY    = 'isOneWayTransfer';
  C_NOTE_LENGTH      = 400;
  C_FLAG_ON          = 1;
  C_NO_ID            = 0;
  C_NO_INDEX         = -1;

class function TfrmBookingAction.TitleOf(AKind: TBookingActionKind): string;
begin
  case AKind of
    baConfirm:     Result := TLocalizer.Text('Bookings.Confirm', 'Confirm');
    baRecalculate: Result := TLocalizer.Caption(C_CAP_RECALCULATE, 'Recalculate');
    baCancel:      Result := TLocalizer.Text('Bookings.CancelBooking', 'Cancel Reservation');
    baReopen:      Result := TLocalizer.Text('Bookings.Reopen', 'Reopen');
    baNoShow:      Result := TLocalizer.Caption(C_CAP_NO_SHOW, 'No Show');
    baLock:        Result := TLocalizer.Text('Bookings.Lock', 'Lock');
  else
    Result := TLocalizer.Text('Bookings.Unlock', 'Unlock');
  end;
end;

class function TfrmBookingAction.Execute(AKind: TBookingActionKind; const ATargets: TArray<TBookingTarget>;
  const AChoices: TBookingChoices): Boolean;
var
  LForm: TfrmBookingAction;
begin
  Result := False;
  if Length(ATargets) = 0 then
    Exit;
  LForm := TfrmBookingAction.Create(Application);
  try
    LForm.Setup(AKind, ATargets, AChoices);
    LForm.ShowModal;
    Result := LForm.FChanged;
  finally
    LForm.Free;
  end;
end;

procedure TfrmBookingAction.Setup(AKind: TBookingActionKind; const ATargets: TArray<TBookingTarget>;
  const AChoices: TBookingChoices);
begin
  FKind    := AKind;
  FTargets := ATargets;
  FChoices := AChoices;
  SetLength(FStates, Length(ATargets));
  SetLength(FTexts, Length(ATargets));
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlFooter, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlHint, C_NAV_COLOR_CONTENT);
  Color              := C_NAV_COLOR_CONTENT;
  Caption            := TitleOf(AKind);
  btnRun.Caption     := Caption;
  lblInfo.Font.Color := C_NAV_COLOR_SUBTLE;
  lblHint.Font.Color := C_NAV_COLOR_SUBTLE;
  lblHint.Caption    := HintText;
  pnlHint.Visible    := lblHint.Caption <> '';
  HandleNeeded;
  FFields          := TFieldPanel.CreateIn(Self, Self, alTop, nil);
  FFields.TabOrder := 0;
  AddFields;
  FFields.Arrange;
  // Açıklama alanların altında durur.
  pnlHint.Top := FFields.Height;
  FGrid := TRecordGrid.CreateFor(grdTargets, [TLocalizer.Caption(C_CAP_RESERVATION, 'Reservation'),
    TLocalizer.Caption(C_CAP_STATUS, 'Status')], [360, 0], []);
  ShowTargets;
  UpdateState;
  if (AKind = baCancel) and (Length(ATargets) = 1) then
    LoadPreview;
end;

procedure TfrmBookingAction.AddFields;
begin
  if FKind = baNoShow then
  begin
    FFields.Add(C_FIELD_BUYING, TLocalizer.Text('Bookings.BuyingNights', 'Buying Nights'), fkInteger, 120);
    FFields.Add(C_FIELD_SELLING, TLocalizer.Text('Bookings.SellingNights', 'Selling Nights'), fkInteger, 120);
    FFields.Add(C_FIELD_DATE, TLocalizer.Caption(C_CAP_DATE, 'Date'), fkDate, 120);
    FFields.Add(C_FIELD_ONE_WAY, TLocalizer.Text('Bookings.OneWayTransfer', 'One Way Transfer'), fkChoice, 150);
    FFields.SetChoices(C_FIELD_ONE_WAY, TBookingUi.YesNoChoices);
    FFields.SetChoiceID(C_FIELD_ONE_WAY, C_NO_ID);
  end;
  if FKind in [baRecalculate, baCancel, baReopen] then
  begin
    FFields.Add(C_FIELD_REASON, TLocalizer.Caption(C_CAP_REASON, 'Modification Reason'), fkChoice, 240);
    FFields.SetChoices(C_FIELD_REASON, TBookingUi.FieldChoices(FChoices, C_KIND_REASON, False));
  end;
  if FKind = baCancel then
    FFields.Add(C_FIELD_PENALTY, TLocalizer.Text('Bookings.PenaltyNights', 'Penalty Nights'), fkInteger, 130);
  FFields.Add(C_FIELD_NOTES, TLocalizer.Caption(C_CAP_NOTES, 'Notes'), fkText, 620, C_NOTE_LENGTH);
  if FKind in [baConfirm, baRecalculate, baReopen] then
    FFields.Add(C_FIELD_OVERRIDE, TLocalizer.Text('Bookings.OverrideReason',
      'Reason to save without allotment (supervisor)'), fkText, 620, C_NOTE_LENGTH);
end;

function TfrmBookingAction.HasField(const AName: string): Boolean;
begin
  Result := ((AName = C_FIELD_REASON) and (FKind in [baRecalculate, baCancel, baReopen])) or
    ((AName = C_FIELD_OVERRIDE) and (FKind in [baConfirm, baRecalculate, baReopen]));
end;

function TfrmBookingAction.HintText: string;
begin
  case FKind of
    baConfirm: Result := TLocalizer.Text('Bookings.HintConfirm',
        'The status belongs to the reservation: all of its rooms are confirmed.');
    baRecalculate: Result := TLocalizer.Text('Bookings.HintRecalculate',
        'The rooms are priced again from the contract. Prices typed by hand are lost.');
    baCancel: Result := TLocalizer.Text('Bookings.HintCancel',
        'Leave the penalty nights empty to use the contract. A manual penalty needs a note; 0 means no penalty.');
  else
    Result := '';
  end;
end;

procedure TfrmBookingAction.LoadPreview;
var
  LBookingID: Integer;
  LClient: THVApiClient;
  LSelf: TfrmBookingAction;
begin
  LClient    := TAppContext.Client;
  LBookingID := FTargets[0].BookingID;
  LSelf      := Self;
  FBusy      := True;
  UpdateState;
  TBookingUi.Run(
    function: string
    begin
      Result := LClient.GetBookingCancelPreview(LBookingID);
    end,
    procedure(const AResult: string; const AError: string; AState: TViewState)
    begin
      LSelf.PreviewDone(AResult, AError);
    end);
end;

// Ceza yalnızca seçilen odalarınkidir; okunamaması iptali engellemez.
procedure TfrmBookingAction.PreviewDone(const AJson: string; const AError: string);
var
  LIsListed: Boolean;
  LPenalty: TJSONObject;
  LRoomID: Integer;
  LRoot: TJSONValue;
  LText: string;
begin
  FBusy := False;
  LText := '';
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    if LRoot is TJSONObject then
    begin
      for LPenalty in TBookingUi.Items(TJSONObject(LRoot), 'penalties') do
      begin
        LIsListed := Length(FTargets[0].RoomIDs) = 0;
        for LRoomID in FTargets[0].RoomIDs do
          LIsListed := LIsListed or (LRoomID = TJsonHelper.Int(LPenalty, 'bookingRoomID'));
        if LIsListed then
          LText := LText + Format('  %s: %s %s (%d);', [TBookingTexts.AmountType(TJsonHelper.Int(LPenalty, 'typeID')),
            TBookingTexts.Amount(LPenalty, 'amount'),
            FChoices.CodeOf(C_KIND_CURRENCY, TJsonHelper.Int(LPenalty, 'currencyID')),
            TJsonHelper.Int(LPenalty, 'nights')]);
      end;
    end;
  finally
    LRoot.Free;
  end;
  if AError <> '' then
    lblInfo.Caption := AError
  else if LText = '' then
    lblInfo.Caption := TLocalizer.Text('Bookings.NoPenalty', 'Cancelling today has no penalty.')
  else
    lblInfo.Caption := TLocalizer.Text('Bookings.Penalty', 'Penalty today (nights):') + LText;
  lblInfo.Hint := lblInfo.Caption;
  UpdateState;
end;

procedure TfrmBookingAction.FormResize(Sender: TObject);
begin
  if FGrid <> nil then
    FGrid.SizeColumns;
end;

procedure TfrmBookingAction.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Yanıt pencereye döneceği için istek sürerken pencere kapatılmaz.
  CanClose := not FBusy;
end;

procedure TfrmBookingAction.ShowTargets;
var
  LIndex: Integer;
  LRows: TArray<TRecordRow>;
begin
  SetLength(LRows, Length(FTargets));
  for LIndex := 0 to High(FTargets) do
    LRows[LIndex] := TRecordRow.Create(LIndex + 1, [FTargets[LIndex].Title, FTexts[LIndex]]);
  FGrid.SetRows(LRows, FGrid.CurrentID);
end;

procedure TfrmBookingAction.UpdateState;
begin
  btnRun.Enabled   := not FBusy and (NextTarget(C_NO_INDEX) <> C_NO_INDEX);
  btnClose.Enabled := not FBusy;
  FFields.Editable := not FBusy;
end;

// AAfter'dan sonraki, henüz başarılı olmamış rezervasyon.
function TfrmBookingAction.NextTarget(AAfter: Integer): Integer;
var
  LIndex: Integer;
begin
  Result := C_NO_INDEX;
  for LIndex := High(FTargets) downto AAfter + 1 do
  begin
    if FStates[LIndex] <> tsDone then
      Result := LIndex;
  end;
end;

procedure TfrmBookingAction.ReadInput;
begin
  FInput               := Default(TBookingActionInput);
  FInput.PenaltyNights := C_NOT_GIVEN;
  FInput.Notes         := FFields.Value(C_FIELD_NOTES);
  if HasField(C_FIELD_REASON) then
    FInput.ReasonID := FFields.ChoiceID(C_FIELD_REASON);
  if HasField(C_FIELD_OVERRIDE) then
    FInput.OverrideReason := FFields.Value(C_FIELD_OVERRIDE);
  if FKind = baCancel then
    FInput.PenaltyNights := StrToIntDef(FFields.Value(C_FIELD_PENALTY), C_NOT_GIVEN)
  else if FKind = baNoShow then
  begin
    FInput.BuyingNights     := StrToIntDef(FFields.Value(C_FIELD_BUYING), 0);
    FInput.SellingNights    := StrToIntDef(FFields.Value(C_FIELD_SELLING), 0);
    FInput.DateFrom         := FFields.Value(C_FIELD_DATE);
    FInput.IsOneWayTransfer := FFields.ChoiceID(C_FIELD_ONE_WAY) = C_FLAG_ON;
  end;
end;

function TfrmBookingAction.ValidateInput: string;
begin
  if FFields.TryValidate(Result) then
  begin
    ReadInput;
    if (FKind in [baCancel, baReopen]) and (FInput.ReasonID = C_NO_ID) then
      Result := TLocalizer.Text('Bookings.ReasonRequired', 'Choose the reason.')
    else if (FInput.PenaltyNights <> C_NOT_GIVEN) and (FInput.Notes = '') then
      Result := TLocalizer.Text('Bookings.PenaltyNote', 'A manual penalty needs a note.');
  end;
end;

procedure TfrmBookingAction.btnRunClick(Sender: TObject);
var
  LMessage: string;
begin
  if FBusy then
    Exit;
  LMessage        := ValidateInput;
  lblInfo.Caption := LMessage;
  if LMessage = '' then
    RunTarget(NextTarget(C_NO_INDEX));
end;

procedure TfrmBookingAction.RunTarget(AIndex: Integer);
var
  LBody: string;
  LBookingID: Integer;
  LClient: THVApiClient;
  LIndex: Integer;
  LPath: string;
  LSelf: TfrmBookingAction;
begin
  LClient    := TAppContext.Client;
  LIndex     := AIndex;
  LBookingID := FTargets[AIndex].BookingID;
  LPath      := TBookingActions.PathOf(FKind);
  LBody      := TBookingActions.BodyJson(FKind, FTargets[AIndex], FInput);
  LSelf      := Self;
  FBusy      := True;
  FTexts[AIndex] := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  ShowTargets;
  UpdateState;
  TBookingUi.Run(
    function: string
    begin
      if LPath = '' then
        Result := LClient.SaveBooking(LBookingID, LBody)
      else
        Result := LClient.BookingAction(LBookingID, LPath, LBody);
    end,
    procedure(const AResult: string; const AError: string; AState: TViewState)
    begin
      LSelf.ActionDone(LIndex, AError, AState);
    end);
end;

procedure TfrmBookingAction.ActionDone(AIndex: Integer; const AError: string; AState: TViewState);
var
  LNext: Integer;
begin
  FBusy := False;
  if AError = '' then
  begin
    FStates[AIndex] := tsDone;
    FTexts[AIndex]  := TLocalizer.Text('Bookings.Done', 'Done');
    FChanged        := True;
  end
  else
  begin
    FStates[AIndex] := tsFailed;
    FTexts[AIndex]  := AError;
  end;
  LNext := NextTarget(AIndex);
  // Sunucuya ulaşılamıyorsa kalanlar denenmez.
  if (LNext <> C_NO_INDEX) and (AState <> vsOffline) then
    RunTarget(LNext)
  else
  begin
    ShowTargets;
    UpdateState;
    if NextTarget(C_NO_INDEX) = C_NO_INDEX then
      ModalResult := mrOk
    else if Length(FTargets) = 1 then
    begin
      lblInfo.Caption := AError;
      lblInfo.Hint    := AError;
    end
    else
      lblInfo.Caption := TLocalizer.Text('Bookings.SomeFailed',
        'Some reservations were not changed. The reasons are in the list.');
  end;
end;

end.
