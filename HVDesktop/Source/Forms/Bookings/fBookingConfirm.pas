unit fBookingConfirm;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.StdCtrls,
  uFieldPanel,
  uViewState;

type
  /// Otel teyidinin iki işlemi: isteği telefonla ya da portaldan bildirildi diye işaretlemek ve otelin cevabını yazmak
  /// (Sql\134). İkisi de yalnızca kaydeder; otele bir şey göndermez ve rezervasyonu değiştirmez.
  TfrmBookingConfirm = class(TForm)
    pnlHint: TPanel;
    lblHint: TLabel;
    pnlFooter: TPanel;
    lblInfo: TLabel;
    btnRun: TButton;
    btnClose: TButton;
    procedure btnRunClick(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
  strict private
    FBusy: Boolean;
    FFields: TFieldPanel;
    /// "Gönderildi" yapılacak istekler; boşsa pencere cevap içindir.
    FConfirmationIDs: TArray<Integer>;
    FConfirmationID: Integer;
    FRowVersion: Int64;
    procedure AddAnswerFields;
    procedure AddSentFields;
    function BodyJson: string;
    function IsAnswer: Boolean;
    procedure Setup(const ACaption: string; const ATitle: string; const AHint: string);
    procedure RunDone(const AError: string);
    procedure SetBusy(AValue: Boolean);
    function ValidateInput: string;
  public
    /// Kaydedildiyse True döner. ATitle: hangi istek (otel, oda).
    class function ExecuteSent(const AConfirmationIDs: TArray<Integer>; const ATitle: string): Boolean; static;
    class function ExecuteAnswer(AConfirmationID: Integer; ARowVersion: Int64; const ATitle: string): Boolean; static;
    class function SentCaption: string; static;
    class function AnswerCaption: string; static;
  end;

implementation

{$R *.dfm}

uses
  System.SysUtils,
  uApiClient,
  uAppContext,
  uAppTheme,
  uBookingConfirmations,
  uBookingUi,
  uLocalizer,
  uNavPane;

const
  C_CAP_ANSWER      = 12528;   // Answer
  C_CAP_NOTES       = 10243;   // Notes
  C_FIELD_ANSWER    = 'answer';
  C_FIELD_CHANNEL   = 'channelID';
  C_FIELD_NUMBER    = 'confirmationNo';
  C_FIELD_REASON    = 'reason';
  C_NUMBER_LENGTH   = 40;
  C_REASON_LENGTH   = 400;
  C_NO_ID           = 0;

class function TfrmBookingConfirm.SentCaption: string;
begin
  Result := TLocalizer.Text('Bookings.MarkSent', 'Mark as Sent');
end;

class function TfrmBookingConfirm.AnswerCaption: string;
begin
  Result := TLocalizer.Text('Bookings.HotelAnswer', 'Hotel Answer');
end;

class function TfrmBookingConfirm.ExecuteSent(const AConfirmationIDs: TArray<Integer>; const ATitle: string): Boolean;
var
  LForm: TfrmBookingConfirm;
begin
  Result := False;
  if Length(AConfirmationIDs) = 0 then
    Exit;
  LForm := TfrmBookingConfirm.Create(Application);
  try
    LForm.FConfirmationIDs := AConfirmationIDs;
    LForm.Setup(SentCaption, ATitle + sLineBreak + Format(TLocalizer.Text('Bookings.SentCount',
      'Requests to mark as sent: %d'), [Length(AConfirmationIDs)]), TLocalizer.Text('Bookings.HintSent',
      'Nothing is sent from here. Use it after you told the hotel by phone or on the portal.'));
    Result := LForm.ShowModal = mrOk;
  finally
    LForm.Free;
  end;
end;

class function TfrmBookingConfirm.ExecuteAnswer(AConfirmationID: Integer; ARowVersion: Int64;
  const ATitle: string): Boolean;
var
  LForm: TfrmBookingConfirm;
begin
  LForm := TfrmBookingConfirm.Create(Application);
  try
    LForm.FConfirmationID := AConfirmationID;
    LForm.FRowVersion     := ARowVersion;
    LForm.Setup(AnswerCaption, ATitle, TLocalizer.Text('Bookings.HintAnswer',
      'Only the answer is saved, the reservation does not change. A rejection needs a reason.'));
    Result := LForm.ShowModal = mrOk;
  finally
    LForm.Free;
  end;
end;

function TfrmBookingConfirm.IsAnswer: Boolean;
begin
  Result := Length(FConfirmationIDs) = 0;
end;

procedure TfrmBookingConfirm.Setup(const ACaption: string; const ATitle: string; const AHint: string);
begin
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlFooter, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlHint, C_NAV_COLOR_CONTENT);
  Color              := C_NAV_COLOR_CONTENT;
  Caption            := ACaption;
  btnRun.Caption     := ACaption;
  lblInfo.Font.Color := C_NAV_COLOR_SUBTLE;
  lblHint.Font.Color := C_NAV_COLOR_SUBTLE;
  lblHint.Caption    := ATitle + sLineBreak + AHint;
  HandleNeeded;
  FFields          := TFieldPanel.CreateIn(Self, Self, alTop, nil);
  FFields.TabOrder := 0;
  if IsAnswer then
    AddAnswerFields
  else
    AddSentFields;
  FFields.Arrange;
  // Açıklama alanların üstünde durur.
  FFields.Top := pnlHint.Top + pnlHint.Height;
end;

procedure TfrmBookingConfirm.AddSentFields;
begin
  FFields.Add(C_FIELD_CHANNEL, TLocalizer.Text('Bookings.ToldBy', 'Told By'), fkChoice, 200);
  FFields.SetChoices(C_FIELD_CHANNEL, [
    TFieldChoice.Create(C_CONFIRM_BY_HAND, TBookingConfirmations.ChannelText(C_CONFIRM_BY_HAND)),
    TFieldChoice.Create(C_CONFIRM_BY_PORTAL, TBookingConfirmations.ChannelText(C_CONFIRM_BY_PORTAL))]);
  FFields.SetChoiceID(C_FIELD_CHANNEL, C_CONFIRM_BY_HAND);
end;

// Cevap önceden seçili gelmez: yanlışlıkla teyit yazılmasın.
procedure TfrmBookingConfirm.AddAnswerFields;
begin
  FFields.Add(C_FIELD_ANSWER, TLocalizer.Caption(C_CAP_ANSWER, 'Answer'), fkChoice, 200);
  FFields.SetChoices(C_FIELD_ANSWER, [
    TFieldChoice.Create(C_CONFIRM_ACCEPTED, TBookingConfirmations.StatusText(C_CONFIRM_ACCEPTED)),
    TFieldChoice.Create(C_CONFIRM_REJECTED, TBookingConfirmations.StatusText(C_CONFIRM_REJECTED))]);
  FFields.Add(C_FIELD_NUMBER, TLocalizer.Text('Bookings.ConfirmationNo', 'Confirmation No'), fkText, 240,
    C_NUMBER_LENGTH);
  FFields.Add(C_FIELD_REASON, TLocalizer.Caption(C_CAP_NOTES, 'Notes'), fkText, 600, C_REASON_LENGTH);
end;

function TfrmBookingConfirm.ValidateInput: string;
var
  LAnswer: Integer;
begin
  if FFields.TryValidate(Result) and IsAnswer then
  begin
    LAnswer := FFields.ChoiceID(C_FIELD_ANSWER);
    if LAnswer = C_NO_ID then
      Result := TLocalizer.Text('Bookings.AnswerRequired', 'Choose the answer of the hotel.')
    else if (LAnswer = C_CONFIRM_REJECTED) and (Trim(FFields.Value(C_FIELD_REASON)) = '') then
      Result := TLocalizer.Text('Bookings.RejectReason', 'Write why the hotel rejected the request.');
  end;
end;

function TfrmBookingConfirm.BodyJson: string;
begin
  if IsAnswer then
    Result := TBookingConfirmations.AnswerBody(FRowVersion, FFields.ChoiceID(C_FIELD_ANSWER) = C_CONFIRM_ACCEPTED,
      Trim(FFields.Value(C_FIELD_NUMBER)), Trim(FFields.Value(C_FIELD_REASON)))
  else
    Result := TBookingConfirmations.SentBody(FConfirmationIDs, FFields.ChoiceID(C_FIELD_CHANNEL));
end;

procedure TfrmBookingConfirm.btnRunClick(Sender: TObject);
var
  LBody: string;
  LClient: THVApiClient;
  LConfirmationID: Integer;
  LIsAnswer: Boolean;
  LSelf: TfrmBookingConfirm;
begin
  if FBusy then
    Exit;
  lblInfo.Caption := ValidateInput;
  if lblInfo.Caption = '' then
  begin
    LClient         := TAppContext.Client;
    LBody           := BodyJson;
    LConfirmationID := FConfirmationID;
    LIsAnswer       := IsAnswer;
    LSelf           := Self;
    SetBusy(True);
    TBookingUi.Run(
      function: string
      begin
        if LIsAnswer then
          Result := LClient.AnswerBookingConfirmation(LConfirmationID, LBody)
        else
          Result := LClient.MarkBookingConfirmationsSent(LBody);
      end,
      procedure(const AResult: string; const AError: string; AState: TViewState)
      begin
        LSelf.RunDone(AError);
      end);
  end;
end;

procedure TfrmBookingConfirm.RunDone(const AError: string);
begin
  SetBusy(False);
  lblInfo.Caption := AError;
  lblInfo.Hint    := AError;
  if AError = '' then
    ModalResult := mrOk;
end;

procedure TfrmBookingConfirm.SetBusy(AValue: Boolean);
begin
  FBusy            := AValue;
  btnRun.Enabled   := not AValue;
  btnClose.Enabled := not AValue;
  FFields.Editable := not AValue;
end;

procedure TfrmBookingConfirm.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Yanıt pencereye döneceği için istek sürerken pencere kapatılmaz.
  CanClose := not FBusy;
end;

end.
