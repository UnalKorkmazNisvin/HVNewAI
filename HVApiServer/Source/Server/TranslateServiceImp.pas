unit TranslateServiceImp;

interface

uses
  System.SysUtils,
  XData.Server.Module,
  XData.Service.Common,
  TranslateService;

type
  [ServiceImplementation]
  TTranslateService = class(TInterfacedObject, ITranslateService)
  public
    function Translate(ARequest: TTranslateRequest): string;
  end;

implementation

uses
  XData.Sys.Exceptions,
  uApiLog,
  uApiRuntime,
  uTranslation;

const
  C_HTTP_BAD_REQUEST     = 400;
  C_HTTP_NOT_IMPLEMENTED = 501;
  C_HTTP_BAD_GATEWAY     = 502;
  C_MAX_TEXT_LENGTH      = 4000;

function TTranslateService.Translate(ARequest: TTranslateRequest): string;
begin
  if (ARequest = nil) or (Trim(ARequest.Text) = '') then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'Text is required');
  if Length(ARequest.Text) > C_MAX_TEXT_LENGTH then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'Text is too long');
  if (Trim(ARequest.FromLanguage) = '') or (Trim(ARequest.ToLanguage) = '') then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'FromLanguage and ToLanguage are required');
  try
    Result := TTranslator.Translate(TApiRuntime.Settings, Trim(ARequest.Text),
      UpperCase(Trim(ARequest.FromLanguage)), UpperCase(Trim(ARequest.ToLanguage)));
  except
    on E: ETranslationNotConfigured do
      raise EXDataHttpException.Create(C_HTTP_NOT_IMPLEMENTED, E.Message);
    on E: ETranslationLanguage do
      raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, E.Message);
    on E: EXDataHttpException do
      raise;
    on E: Exception do
    begin
      // Sağlayıcı hatasının ayrıntısı loga yazılır; istemciye genel bir mesaj döner.
      TApiLog.Error('Translation failed: ' + E.ClassName + ': ' + E.Message);
      raise EXDataHttpException.Create(C_HTTP_BAD_GATEWAY, 'Translation service failed');
    end;
  end;
end;

initialization
  RegisterServiceType(TTranslateService);

end.
