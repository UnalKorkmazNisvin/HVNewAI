unit FactsheetServiceImp;

interface

uses
  XData.Server.Module,
  XData.Service.Common,
  FactsheetService;

type
  [ServiceImplementation]
  TFactsheetService = class(TInterfacedObject, IFactsheetService)
  public
    function Extract(FactsheetID: Integer; FileID: Integer): Integer;
  end;

implementation

uses
  XData.Sys.Exceptions,
  uAiClaude,
  uApiRequestInfo,
  uApiRuntime,
  uFactsheetExtractor;

const
  C_HTTP_BAD_REQUEST     = 400;
  C_HTTP_TOO_MANY        = 429;
  C_HTTP_NOT_IMPLEMENTED = 501;

function TFactsheetService.Extract(FactsheetID: Integer; FileID: Integer): Integer;
begin
  if (FactsheetID <= 0) or (FileID <= 0) then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'FactsheetID and FileID are required');
  try
    Result := TFactsheetExtractor.Start(TApiRuntime.Settings, TApiRequestInfo.UsersID,
      TApiRequestInfo.ClientTerminal, FactsheetID, FileID);
  except
    on E: EAiNotConfigured do
      raise EXDataHttpException.Create(C_HTTP_NOT_IMPLEMENTED, 'AI is not configured on the server');
    on E: EFactsheetExtractorBusy do
      raise EXDataHttpException.Create(C_HTTP_TOO_MANY, E.Message);
  end;
end;

initialization
  RegisterServiceType(TFactsheetService);

end.
