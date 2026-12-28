unit BookingServiceImp;

interface

uses
  System.Classes,
  XData.Service.Common,
  BookingService;

type
  [ServiceImplementation]
  TBookingService = class(TInterfacedObject, IBookingService)
  public
    function GetBooking(Id: Integer; Language: string): TStream;
    function GetGuests(Id: Integer): TStream;
    function GetCancelPreview(Id: Integer): TStream;
    function CreateBooking(Body: TStream): TStream;
    function UpdateBooking(Id: Integer; Body: TStream): TStream;
    function CancelBooking(Id: Integer; Body: TStream): TStream;
    function ReopenBooking(Id: Integer; Body: TStream): TStream;
    function SetNoShow(Id: Integer; Body: TStream): TStream;
    function LockRooms(Id: Integer; Body: TStream): TStream;
    function UnlockRooms(Id: Integer; Body: TStream): TStream;
    function SetConfirmationsSent(Body: TStream): TStream;
    function MailConfirmationsAgain(Body: TStream): TStream;
    function SetConfirmationAnswer(Id: Integer; Body: TStream): TStream;
  end;

implementation

uses
  uBookingRepository;

function TBookingService.GetBooking(Id: Integer; Language: string): TStream;
begin
  Result := TBookingRepository.ReadDocument(C_PROC_BOOKING, TBookingCaller.FromToken, Id, Language);
end;

function TBookingService.GetGuests(Id: Integer): TStream;
begin
  Result := TBookingRepository.ReadDocument(C_PROC_GUESTS, TBookingCaller.FromToken, Id, '');
end;

function TBookingService.GetCancelPreview(Id: Integer): TStream;
begin
  Result := TBookingRepository.CancelPreview(TBookingCaller.FromToken, Id);
end;

function TBookingService.CreateBooking(Body: TStream): TStream;
begin
  Result := TBookingRepository.Save(TBookingCaller.FromToken, 0, Body);
end;

function TBookingService.UpdateBooking(Id: Integer; Body: TStream): TStream;
begin
  TBookingRepository.RequireId(Id);
  Result := TBookingRepository.Save(TBookingCaller.FromToken, Id, Body);
end;

function TBookingService.CancelBooking(Id: Integer; Body: TStream): TStream;
begin
  Result := TBookingRepository.Cancel(TBookingCaller.FromToken, Id, Body);
end;

function TBookingService.ReopenBooking(Id: Integer; Body: TStream): TStream;
begin
  Result := TBookingRepository.Reopen(TBookingCaller.FromToken, Id, Body);
end;

function TBookingService.SetNoShow(Id: Integer; Body: TStream): TStream;
begin
  Result := TBookingRepository.NoShow(TBookingCaller.FromToken, Id, Body);
end;

function TBookingService.LockRooms(Id: Integer; Body: TStream): TStream;
begin
  Result := TBookingRepository.SetLock(TBookingCaller.FromToken, Id, Body, True);
end;

function TBookingService.UnlockRooms(Id: Integer; Body: TStream): TStream;
begin
  Result := TBookingRepository.SetLock(TBookingCaller.FromToken, Id, Body, False);
end;

function TBookingService.SetConfirmationsSent(Body: TStream): TStream;
begin
  Result := TBookingRepository.ConfirmationsSent(TBookingCaller.FromToken, Body);
end;

function TBookingService.MailConfirmationsAgain(Body: TStream): TStream;
begin
  Result := TBookingRepository.ConfirmationsMailAgain(TBookingCaller.FromToken, Body);
end;

function TBookingService.SetConfirmationAnswer(Id: Integer; Body: TStream): TStream;
begin
  Result := TBookingRepository.ConfirmationAnswer(TBookingCaller.FromToken, Id, Body);
end;

initialization
  RegisterServiceType(TBookingService);

end.
