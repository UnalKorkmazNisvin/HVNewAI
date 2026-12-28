unit HotelPortalServiceImp;

interface

uses
  System.Classes,
  XData.Service.Common,
  HotelPortalService;

type
  [ServiceImplementation]
  THotelPortalService = class(TInterfacedObject, IHotelPortalService)
  public
    function GetCurrentUser(Language: string): TStream;
    function ListRequests(Body: TStream): TStream;
    function GetRequest(Id: Integer; Language: string): TStream;
    function SetAnswers(Body: TStream): TStream;
  end;

implementation

uses
  uHotelPortalRepository;

function THotelPortalService.GetCurrentUser(Language: string): TStream;
begin
  Result := THotelPortalRepository.CurrentUser(Language);
end;

function THotelPortalService.ListRequests(Body: TStream): TStream;
begin
  Result := THotelPortalRepository.List(Body);
end;

function THotelPortalService.GetRequest(Id: Integer; Language: string): TStream;
begin
  Result := THotelPortalRepository.Request(Id, Language);
end;

function THotelPortalService.SetAnswers(Body: TStream): TStream;
begin
  Result := THotelPortalRepository.Answer(Body);
end;

initialization
  RegisterServiceType(THotelPortalService);

end.
