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
  end;

implementation

uses
  XData.Server.Module,
  XData.Sys.Exceptions,
  uApiKeys,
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

initialization
  RegisterServiceType(TIntegrationService);

end.
