unit uBookingConfirmations;

interface

uses
  System.JSON;

const
  /// Otel teyidi isteğinin durumu (Sql\134 RoomConfirmations.Status)
  C_CONFIRM_WAITING  = 0;
  C_CONFIRM_SENT     = 1;
  C_CONFIRM_ACCEPTED = 2;
  C_CONFIRM_REJECTED = 3;
  C_CONFIRM_OUTDATED = 4;

  C_CONFIRM_BY_MAIL   = 1;
  C_CONFIRM_BY_PORTAL = 2;
  C_CONFIRM_BY_HAND   = 3;

  /// İsteğin mail durumu (Sql\134 GetConfirmationsList MailState); boşsa sırada ya da mail kapalı.
  C_MAIL_NO_ADDRESS = 'NoAddress';
  C_MAIL_SENDING    = 'Sending';
  C_MAIL_FAILED     = 'Failed';
  C_MAIL_UNKNOWN    = 'Unknown';
  /// Bildirildi, ama karttaki adreslerden birini mail servisi almadı.
  C_MAIL_PARTIAL    = 'Partial';

type
  /// İş listesinin süzgeci (Sql\134 GetConfirmationsList @WorkType); bwToDo ilk üç türün hepsidir.
  TBookingWork = (bwToDo, bwRejected, bwOverdue, bwNotSent, bwWaiting, bwLater);

  /// Kartın otel teyidi satırları (v1/entities/bookingroomconfirmations/list) ve teyit uçlarının gövdeleri. Odanın
  /// oteldeki yalnızca son isteği (IsCurrent) değiştirilebilir; eskiler geçmiştir.
  TBookingConfirmations = class
  public
    class function RequestText(ARequestType: Integer): string; static;
    class function StatusText(AStatus: Integer): string; static;
    class function ChannelText(AChannelID: Integer): string; static;
    /// Türün sunucudaki adı; bwToDo boştur.
    class function WorkName(AWork: TBookingWork): string; static;
    class function WorkText(AWork: TBookingWork): string; overload; static;
    /// Sunucunun adından; bilinmeyen ad olduğu gibi kalır.
    class function WorkText(const AName: string): string; overload; static;
    /// Gönderilme zamanı ve yolu; sırada bekleyip günü gelmemişse hangi günden sonra gönderileceği.
    class function SentText(ARow: TJSONObject; const AToday: string): string; static;
    /// Sırada bekliyor ama gönderme günü gelmemiş.
    class function IsLater(ARow: TJSONObject; const AToday: string): Boolean; static;
    class function IsCurrent(ARow: TJSONObject): Boolean; static;
    /// Mailin neden gitmediği ve ne yapılacağı; AError sunucunun ya da mail servisinin metnidir.
    class function MailText(const AMailState: string; const AError: string): string; static;
    /// Kişi yeniden gönderebilir.
    class function CanMailAgain(const AMailState: string): Boolean; static;
    /// ConfirmationID'li satır; yoksa nil.
    class function Find(const ARows: TArray<TJSONObject>; AConfirmationID: Integer): TJSONObject; static;
    /// "Gönderildi" yapılabilecek istekler: seçili satır, AWholeHotel ise aynı otelin sırada bekleyen istekleri de.
    /// Günü gelmemiş istek yalnızca seçili satırsa alınır.
    class function WaitingIDs(const ARows: TArray<TJSONObject>; AConfirmationID: Integer; AWholeHotel: Boolean;
      const AToday: string): TArray<Integer>; static;
    /// POST bookings/confirmations/sent
    class function SentBody(const AConfirmationIDs: TArray<Integer>; AChannelID: Integer): string; static;
    /// POST bookings/confirmations/mail-again
    class function MailAgainBody(const AConfirmationIDs: TArray<Integer>): string; static;
    /// POST bookings/confirmations/{Id}/answer
    class function AnswerBody(ARowVersion: Int64; AIsConfirmed: Boolean; const AConfirmationNo: string;
      const AReason: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  uDateText,
  uJsonHelper,
  uLocalizer;

const
  C_CAP_NEW          = 14904;   // New
  C_CAP_MODIFICATION = 14905;   // Modification
  C_CAP_NOT_SENT     = 14895;   // Not sent
  C_CAP_SENT         = 14896;   // Sent
  C_CAP_CONFIRMED    = 14897;   // Confirmed
  C_CAP_REJECTED     = 14869;   // Rejected
  C_CAP_MAIL         = 10660;   // E-Mail
  C_CAP_MANUAL       = 10018;   // Manual
  C_CAP_WAITING      = 14866;   // Waiting
  C_REQUEST_NEW      = 1;
  C_REQUEST_CHANGE   = 2;
  C_REQUEST_CANCEL   = 3;
  C_FLAG_ON          = 1;
  C_ISO_LENGTH       = 10;
  C_BODY_IDS         = 'confirmationIDs';
  C_FIELD_ID         = 'ConfirmationID';
  C_FIELD_HOTEL_ID   = 'HotelID';
  C_FIELD_STATUS     = 'Status';

class function TBookingConfirmations.RequestText(ARequestType: Integer): string;
begin
  case ARequestType of
    C_REQUEST_NEW:    Result := TLocalizer.Caption(C_CAP_NEW, 'New');
    C_REQUEST_CHANGE: Result := TLocalizer.Caption(C_CAP_MODIFICATION, 'Modification');
    C_REQUEST_CANCEL: Result := TLocalizer.Text('Bookings.RequestCancel', 'Cancellation');
  else
    Result := '';
  end;
end;

class function TBookingConfirmations.StatusText(AStatus: Integer): string;
begin
  case AStatus of
    C_CONFIRM_WAITING:  Result := TLocalizer.Caption(C_CAP_NOT_SENT, 'Not sent');
    C_CONFIRM_SENT:     Result := TLocalizer.Caption(C_CAP_SENT, 'Sent');
    C_CONFIRM_ACCEPTED: Result := TLocalizer.Caption(C_CAP_CONFIRMED, 'Confirmed');
    C_CONFIRM_REJECTED: Result := TLocalizer.Caption(C_CAP_REJECTED, 'Rejected');
    C_CONFIRM_OUTDATED: Result := TLocalizer.Text('Bookings.Outdated', 'Outdated');
  else
    Result := '';
  end;
end;

class function TBookingConfirmations.ChannelText(AChannelID: Integer): string;
begin
  case AChannelID of
    C_CONFIRM_BY_MAIL:   Result := TLocalizer.Caption(C_CAP_MAIL, 'E-Mail');
    C_CONFIRM_BY_PORTAL: Result := TLocalizer.Text('Bookings.Portal', 'Portal');
    C_CONFIRM_BY_HAND:   Result := TLocalizer.Caption(C_CAP_MANUAL, 'Manual');
  else
    Result := '';
  end;
end;

class function TBookingConfirmations.WorkName(AWork: TBookingWork): string;
begin
  case AWork of
    bwRejected: Result := 'Rejected';
    bwOverdue:  Result := 'Overdue';
    bwNotSent:  Result := 'NotSent';
    bwWaiting:  Result := 'Waiting';
    bwLater:    Result := 'Later';
  else
    Result := '';
  end;
end;

class function TBookingConfirmations.WorkText(AWork: TBookingWork): string;
begin
  case AWork of
    bwRejected: Result := TLocalizer.Caption(C_CAP_REJECTED, 'Rejected');
    bwOverdue:  Result := TLocalizer.Text('Bookings.Overdue', 'Overdue');
    bwNotSent:  Result := TLocalizer.Caption(C_CAP_NOT_SENT, 'Not sent');
    bwWaiting:  Result := TLocalizer.Caption(C_CAP_WAITING, 'Waiting');
    bwLater:    Result := TLocalizer.Text('Bookings.SendLater', 'To Send Later');
  else
    Result := TLocalizer.Text('Bookings.ToDo', 'To Do');
  end;
end;

class function TBookingConfirmations.WorkText(const AName: string): string;
var
  LWork: TBookingWork;
begin
  Result := AName;
  for LWork := bwRejected to High(TBookingWork) do
  begin
    if WorkName(LWork) = AName then
      Result := WorkText(LWork);
  end;
end;

function SendFromDate(ARow: TJSONObject): string;
begin
  Result := TJsonHelper.Str(ARow, 'SendFrom').Substring(0, C_ISO_LENGTH);
end;

class function TBookingConfirmations.IsLater(ARow: TJSONObject; const AToday: string): Boolean;
begin
  Result := (TJsonHelper.Int(ARow, C_FIELD_STATUS) = C_CONFIRM_WAITING) and (SendFromDate(ARow) > AToday);
end;

class function TBookingConfirmations.SentText(ARow: TJSONObject; const AToday: string): string;
begin
  Result := '';
  if TJsonHelper.Str(ARow, 'SentAt') <> '' then
    Result := Trim(TDateText.Show(TJsonHelper.LocalTimeText(TJsonHelper.Str(ARow, 'SentAt'))) + '  ' +
      ChannelText(TJsonHelper.Int(ARow, 'SentChannelID')))
  else if IsLater(ARow, AToday) then
    Result := Format(TLocalizer.Text('Bookings.SendFrom', 'From %s'), [TDateText.Show(SendFromDate(ARow))]);
end;

class function TBookingConfirmations.IsCurrent(ARow: TJSONObject): Boolean;
begin
  Result := (TJsonHelper.Int(ARow, 'IsCurrent') = C_FLAG_ON) or TJsonHelper.Bool(ARow, 'IsCurrent');
end;

class function TBookingConfirmations.MailText(const AMailState: string; const AError: string): string;
begin
  if AMailState = C_MAIL_NO_ADDRESS then
    Result := TLocalizer.Text('Bookings.MailNoAddress', 'The hotel card has no reservation e-mail address.')
  else if AMailState = C_MAIL_SENDING then
    Result := TLocalizer.Text('Bookings.MailSending', 'The mail is being sent.')
  else if AMailState = C_MAIL_FAILED then
    Result := TLocalizer.Text('Bookings.MailFailed', 'The mail could not be sent; it is tried again by itself.')
  else if AMailState = C_MAIL_UNKNOWN then
    Result := TLocalizer.Text('Bookings.MailUnknown',
      'It is not known if the mail reached the hotel. Ask the hotel, then mark it as sent or mail again.')
  else if AMailState = C_MAIL_PARTIAL then
    Result := TLocalizer.Text('Bookings.MailPartial',
      'The hotel was mailed, but an address on the hotel card was refused. Correct the card. This mail is not ' +
      'sent again: tell the corrected address yourself.')
  else
    Result := '';
  if (CanMailAgain(AMailState) or (AMailState = C_MAIL_PARTIAL)) and (AError <> '') then
    Result := Result + ' ' + AError;
end;

class function TBookingConfirmations.CanMailAgain(const AMailState: string): Boolean;
begin
  Result := (AMailState = C_MAIL_FAILED) or (AMailState = C_MAIL_UNKNOWN);
end;

class function TBookingConfirmations.Find(const ARows: TArray<TJSONObject>; AConfirmationID: Integer): TJSONObject;
var
  LRow: TJSONObject;
begin
  Result := nil;
  for LRow in ARows do
  begin
    if TJsonHelper.Int(LRow, C_FIELD_ID) = AConfirmationID then
      Result := LRow;
  end;
end;

class function TBookingConfirmations.WaitingIDs(const ARows: TArray<TJSONObject>; AConfirmationID: Integer;
  AWholeHotel: Boolean; const AToday: string): TArray<Integer>;
var
  LIsAsked: Boolean;
  LRow: TJSONObject;
  LSelected: TJSONObject;
begin
  Result    := nil;
  LSelected := Find(ARows, AConfirmationID);
  if LSelected = nil then
    Exit;
  for LRow in ARows do
  begin
    LIsAsked := (LRow = LSelected) or (AWholeHotel and not IsLater(LRow, AToday) and
      (TJsonHelper.Int(LRow, C_FIELD_HOTEL_ID) = TJsonHelper.Int(LSelected, C_FIELD_HOTEL_ID)));
    if LIsAsked and IsCurrent(LRow) and (TJsonHelper.Int(LRow, C_FIELD_STATUS) = C_CONFIRM_WAITING) then
      Result := Result + [TJsonHelper.Int(LRow, C_FIELD_ID)];
  end;
end;

function IdArray(const AConfirmationIDs: TArray<Integer>): TJSONArray;
var
  LID: Integer;
begin
  Result := TJSONArray.Create;
  for LID in AConfirmationIDs do
    Result.Add(LID);
end;

class function TBookingConfirmations.MailAgainBody(const AConfirmationIDs: TArray<Integer>): string;
var
  LBody: TJSONObject;
begin
  LBody := TJSONObject.Create;
  try
    LBody.AddPair(C_BODY_IDS, IdArray(AConfirmationIDs));
    Result := LBody.ToJSON;
  finally
    LBody.Free;
  end;
end;

class function TBookingConfirmations.SentBody(const AConfirmationIDs: TArray<Integer>; AChannelID: Integer): string;
var
  LBody: TJSONObject;
begin
  LBody := TJSONObject.Create;
  try
    LBody.AddPair(C_BODY_IDS, IdArray(AConfirmationIDs));
    LBody.AddPair('channelID', TJSONNumber.Create(AChannelID));
    Result := LBody.ToJSON;
  finally
    LBody.Free;
  end;
end;

class function TBookingConfirmations.AnswerBody(ARowVersion: Int64; AIsConfirmed: Boolean;
  const AConfirmationNo: string; const AReason: string): string;
var
  LBody: TJSONObject;
begin
  LBody := TJSONObject.Create;
  try
    LBody.AddPair('rowVersion', TJSONNumber.Create(ARowVersion));
    LBody.AddPair('isConfirmed', TJSONBool.Create(AIsConfirmed));
    LBody.AddPair('confirmationNo', AConfirmationNo);
    LBody.AddPair('reason', AReason);
    Result := LBody.ToJSON;
  finally
    LBody.Free;
  end;
end;

end.
