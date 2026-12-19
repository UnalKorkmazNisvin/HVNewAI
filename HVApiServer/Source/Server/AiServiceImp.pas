unit AiServiceImp;

interface

uses
  System.Classes,
  System.SysUtils,
  XData.Server.Module,
  XData.Service.Common,
  AiService;

type
  [ServiceImplementation]
  TAiService = class(TInterfacedObject, IAiService)
  public
    function Ask(ARequest: TAiAskRequest): TStream;
  end;

implementation

uses
  System.Diagnostics,
  System.Generics.Collections,
  System.JSON,
  XData.Sys.Exceptions,
  uApiLog,
  uApiRequestInfo,
  uApiRuntime,
  uAiAssistant,
  uAiClaude;

const
  C_HTTP_BAD_REQUEST     = 400;
  C_HTTP_TOO_MANY        = 429;
  C_HTTP_NOT_IMPLEMENTED = 501;
  C_HTTP_BAD_GATEWAY     = 502;
  C_HTTP_UNAVAILABLE     = 503;
  C_BASE_LANGUAGE        = 'EN';
  C_CONTENT_TYPE         = 'application/json; charset=utf-8';

// Dil kodu 2 ya da 3 harf değilse İngilizce kabul edilir (yordamlara ve isteme bu değer gider).
function NormalizeLanguage(const ALanguage: string): string;
var
  LChar: Char;
  LValid: Boolean;
begin
  Result := UpperCase(Trim(ALanguage));
  LValid := (Length(Result) >= 2) and (Length(Result) <= 3);
  for LChar in Result do
    LValid := LValid and CharInSet(LChar, ['A'..'Z']);
  if not LValid then
    Result := C_BASE_LANGUAGE;
end;

function AnswerToJson(const AAnswer: TAiAnswer; ADurationMs: Int64): string;
var
  LJson: TJSONObject;
  LTool: string;
  LTools: TJSONArray;
  LUsage: TJSONObject;
begin
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('answer', AAnswer.Answer);
    LJson.AddPair('refused', TJSONBool.Create(AAnswer.Refused));
    LJson.AddPair('truncated', TJSONBool.Create(AAnswer.Truncated));
    LJson.AddPair('model', AAnswer.Model);
    LTools := TJSONArray.Create;
    LJson.AddPair('tools', LTools);
    for LTool in AAnswer.Tools do
      LTools.Add(LTool);
    LUsage := TJSONObject.Create;
    LJson.AddPair('usage', LUsage);
    LUsage.AddPair('inputTokens', TJSONNumber.Create(AAnswer.InputTokens));
    LUsage.AddPair('outputTokens', TJSONNumber.Create(AAnswer.OutputTokens));
    LUsage.AddPair('cacheReadTokens', TJSONNumber.Create(AAnswer.CacheReadTokens));
    LJson.AddPair('durationMs', TJSONNumber.Create(ADurationMs));
    Result := LJson.ToJSON;
  finally
    LJson.Free;
  end;
end;

function TAiService.Ask(ARequest: TAiAskRequest): TStream;
var
  LAnswer: TAiAnswer;
  LLanguage: string;
  LQuestion: string;
  LUsersID: Integer;
  LWatch: TStopwatch;
begin
  LUsersID := TApiRequestInfo.UsersID;
  if ARequest = nil then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'Question is required');
  LQuestion := Trim(ARequest.Question);
  if LQuestion = '' then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'Question is required');
  if Length(LQuestion) > C_AI_MAX_QUESTION_LENGTH then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST,
      Format('Question must be at most %d characters', [C_AI_MAX_QUESTION_LENGTH]));
  LLanguage := NormalizeLanguage(ARequest.Language);
  LWatch    := TStopwatch.StartNew;
  try
    LAnswer := TAiAssistant.Ask(TApiRuntime.Settings, LUsersID, LLanguage, LQuestion);
  except
    on E: EAiNotConfigured do
      raise EXDataHttpException.Create(C_HTTP_NOT_IMPLEMENTED, 'AI assistant is not configured');
    on E: EAiRateLimited do
      raise EXDataHttpException.Create(C_HTTP_TOO_MANY, E.Message);
    on E: EAiProviderBusy do
    begin
      TApiLog.Warn(Format('AI ask (user %d) failed: %s', [LUsersID, E.Message]));
      raise EXDataHttpException.Create(C_HTTP_UNAVAILABLE, 'AI service is busy; please try again shortly');
    end;
    on E: EAiProviderFailed do
    begin
      // Sağlayıcı hatasının ayrıntısı loga yazılır; istemciye genel bir mesaj döner.
      TApiLog.Error(Format('AI ask (user %d) failed: %s', [LUsersID, E.Message]));
      raise EXDataHttpException.Create(C_HTTP_BAD_GATEWAY, 'AI service failed');
    end;
  end;
  // Soru ve yanıt metni loga yazılmaz (kişisel / ticari veri içerebilir); yalnızca ölçümler yazılır.
  TApiLog.Info(Format('AI ask: user %d, lang %s, model %s, rounds %d, tools [%s], tokens in %d / out %d / ' +
    'cache %d+%d, refused %s, truncated %s, masked %d, %d ms',
    [LUsersID, LLanguage, LAnswer.Model, LAnswer.Rounds, string.Join(',', LAnswer.Tools), LAnswer.InputTokens,
    LAnswer.OutputTokens, LAnswer.CacheReadTokens, LAnswer.CacheWriteTokens, BoolToStr(LAnswer.Refused, True),
    BoolToStr(LAnswer.Truncated, True), LAnswer.Masked, LWatch.ElapsedMilliseconds]));
  Result          := TStringStream.Create(AnswerToJson(LAnswer, LWatch.ElapsedMilliseconds), TEncoding.UTF8);
  Result.Position := 0;
  TXDataOperationContext.Current.Response.Headers.SetValue('content-type', C_CONTENT_TYPE);
end;

initialization
  RegisterServiceType(TAiService);

end.
