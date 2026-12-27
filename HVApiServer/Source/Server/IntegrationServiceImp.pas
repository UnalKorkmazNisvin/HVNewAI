unit IntegrationServiceImp;

interface

uses
  System.Classes,
  XData.Service.Common,
  IntegrationService;

type
  [ServiceImplementation]
  TIntegrationService = class(TInterfacedObject, IIntegrationService)
  public
    function Search(Body: TStream): TStream;
    function CreateBooking(Body: TStream): TStream;
    function GetBooking(Id: Integer; Language: string): TStream;
    function UpdateBooking(Id: Integer; Body: TStream): TStream;
    function GetCancelPreview(Id: Integer): TStream;
    function CancelBooking(Id: Integer; Body: TStream): TStream;
  end;

implementation

uses
  XData.Server.Module,
  XData.Sys.Exceptions,
  uApiKeys,
  uBookingRepository,
  uSaleSearch;

const
  C_HTTP_UNAUTHORIZED = 401;

function TIntegrationService.Search(Body: TStream): TStream;
var
  LInfo: TApiKeyInfo;
begin
  if not TApiKeys.Find(TXDataOperationContext.Current.Request.Headers.Get(C_HEADER_API_KEY), LInfo) then
    raise EXDataHttpException.Create(C_HTTP_UNAUTHORIZED, 'The API key is missing or not valid');
  Result := TSaleSearch.Execute(Body, LInfo.OperatorID);
end;

function TIntegrationService.CreateBooking(Body: TStream): TStream;
begin
  Result := TBookingRepository.Save(TBookingCaller.FromApiKey, 0, Body);
end;

function TIntegrationService.GetBooking(Id: Integer; Language: string): TStream;
begin
  Result := TBookingRepository.ReadDocument(C_PROC_BOOKING, TBookingCaller.FromApiKey, Id, Language);
end;

function TIntegrationService.UpdateBooking(Id: Integer; Body: TStream): TStream;
begin
  TBookingRepository.RequireId(Id);
  Result := TBookingRepository.Save(TBookingCaller.FromApiKey, Id, Body);
end;

function TIntegrationService.GetCancelPreview(Id: Integer): TStream;
begin
  Result := TBookingRepository.CancelPreview(TBookingCaller.FromApiKey, Id);
end;

function TIntegrationService.CancelBooking(Id: Integer; Body: TStream): TStream;
begin
  Result := TBookingRepository.Cancel(TBookingCaller.FromApiKey, Id, Body);
end;

initialization
  RegisterServiceType(TIntegrationService);

end.
