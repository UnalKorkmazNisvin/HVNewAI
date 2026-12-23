unit uAiClaude;

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON;

type
  /// Yapay zekâ anahtarı girilmemiş (asistan kapalı).
  EAiNotConfigured = class(Exception);
  /// Sağlayıcıya ulaşılamadı ya da sağlayıcı isteği reddetti. Mesaj loga yazılır, istemciye gösterilmez.
  EAiProviderFailed = class(Exception);
  /// Claude hesabı isteği kabul etmiyor (geçersiz API anahtarı, yetki ya da kredi); yeniden denemek düzeltmez.
  EAiProviderAccount = class(EAiProviderFailed);
  /// Sağlayıcı yoğun (429 / 529) ve yeniden denemeler de başarısız oldu.
  EAiProviderBusy = class(Exception);

  /// Modelin istediği araç çağrısı.
  TAiToolCall = record
    Id: string;
    Name: string;
    /// Girdi nesnesinin JSON metni.
    Input: string;
  end;

  /// Araç çağrısının sonucu; modele tool_result olarak geri gönderilir.
  TAiToolResult = record
    Id: string;
    Content: string;
    IsError: Boolean;
    class function Create(const AId: string; const AContent: string; AIsError: Boolean): TAiToolResult; static;
  end;

  /// Messages API yanıtının asistanın kullandığı kısmı.
  TAiResponse = record
    StopReason: string;
    /// Yanıtı üreten model (sunucu tarafı yedek modele geçtiyse onun adı).
    Model: string;
    /// Metin bloklarının birleşimi.
    Text: string;
    ToolCalls: TArray<TAiToolCall>;
    /// content dizisi olduğu gibi: araç döngüsünde konuşmaya değiştirilmeden eklenir (thinking blokları dahil).
    ContentJson: string;
    InputTokens: Integer;
    OutputTokens: Integer;
    CacheReadTokens: Integer;
    CacheWriteTokens: Integer;
    /// Yanıt beklenen biçimde değilse EAiProviderFailed fırlatır.
    class function Parse(const AJson: string): TAiResponse; static;
    /// Akış olarak istenen ("stream": true) yanıtın tamamı (SSE metni). Metin blokları birleştirilir; ToolCalls ve
    /// ContentJson dolmaz. Akış hata olayıyla ya da message_stop gelmeden biterse exception fırlatır.
    class function ParseStream(const AEvents: string): TAiResponse; static;
  end;

  /// Tek bir sorunun konuşması. tools ve system sabittir (önbelleğe alınır); messages yalnızca sona eklenir,
  /// önceki mesajlar değiştirilmez (modelin thinking blokları bu sayede geçerli kalır).
  TAiConversation = class
  strict private
    FKnowledge: string;
    FMessages: TJSONArray;
    FSystem: string;
    FTools: TJSONArray;
  public
    /// AToolsJson: araç tanımları dizisi. AKnowledge boş olabilir.
    constructor Create(const ASystem: string; const AKnowledge: string; const AToolsJson: string);
    destructor Destroy; override;
    procedure AddUserText(const AText: string);
    /// AContentJson: TAiResponse.ContentJson.
    procedure AddAssistant(const AContentJson: string);
    procedure AddToolResults(const AResults: TArray<TAiToolResult>);
    function MessageCount: Integer;
    /// Messages API istek gövdesi. AServerFallback: reddedilen istek sunucuda önerilen yedek modelle yinelenir.
    function RequestBody(const AModel: string; const AEffort: string; AMaxTokens: Integer;
      AServerFallback: Boolean): string;
  end;

  /// Claude Messages API (POST /v1/messages) çağrısı. Anahtar yalnızca istek başlığında gönderilir;
  /// loga ve hata mesajlarına yazılmaz. Yoğunluk (429, 5xx, 529) ve bağlantı hatalarında en çok iki kez
  /// yeniden dener.
  TClaudeApi = class
  strict private
    class function ReadError(const AContent: string): string; static;
    class function RetryDelayMs(const ARetryAfter: string; AAttempt: Integer): Integer; static;
  public
    class function IsRetryable(AStatusCode: Integer): Boolean; static;
    /// Hata hesapla mı ilgili? Yetersiz kredi HTTP 400 invalid_request_error olarak gelir; mesajından anlaşılır.
    class function IsAccountError(AStatusCode: Integer; const AError: string): Boolean; static;
    class function Send(const AApiKey: string; const ABody: string; ATimeoutSeconds: Integer;
      AServerFallback: Boolean): string; overload; static;
    /// Büyük gövde (ör. Base64 PDF) için: gövde UTF-8 akıştır, string'e çevrilmez. Akışın sahibi çağırandır; her
    /// denemede baştan gönderilir.
    class function Send(const AApiKey: string; ABody: TStream; ATimeoutSeconds: Integer;
      AServerFallback: Boolean): string; overload; static;
  end;

const
  C_AI_STOP_END_TURN   = 'end_turn';
  C_AI_STOP_TOOL_USE   = 'tool_use';
  C_AI_STOP_MAX_TOKENS = 'max_tokens';
  C_AI_STOP_REFUSAL    = 'refusal';

implementation

uses
  System.Diagnostics,
  System.Generics.Collections,
  System.Net.HttpClient,
  System.Net.URLClient,
  System.NetConsts,
  uApiLog;

const
  C_API_URL             = 'https://api.anthropic.com/v1/messages';
  C_API_VERSION         = '2026-10-21';
  C_BETA_FALLBACK       = 'server-side-fallback-2026-07-01';
  C_HEADER_KEY          = 'x-api-key';
  C_HEADER_VERSION      = 'anthropic-version';
  C_HEADER_BETA         = 'anthropic-beta';
  C_HEADER_REQUEST_ID   = 'request-id';
  C_HEADER_RETRY_AFTER  = 'retry-after';
  C_CONTENT_TYPE        = 'application/json';
  C_CONNECT_TIMEOUT_MS  = 10000;
  C_MS_PER_SECOND       = 1000;
  C_HTTP_OK             = 200;
  C_HTTP_TOO_MANY       = 429;
  C_HTTP_SERVER_ERROR   = 500;
  C_HTTP_OVERLOADED     = 529;
  C_MAX_ATTEMPTS        = 3;
  C_RETRY_BASE_MS       = 1000;
  C_RETRY_MAX_MS        = 10000;
  C_ERROR_TEXT_MAX      = 300;
  C_BLOCK_TEXT          = 'text';
  C_BLOCK_TOOL_USE      = 'tool_use';
  C_SSE_DATA            = 'data:';
  C_EVENT_START         = 'message_start';
  C_EVENT_BLOCK_DELTA   = 'content_block_delta';
  C_EVENT_DELTA         = 'message_delta';
  C_EVENT_STOP          = 'message_stop';
  C_EVENT_ERROR         = 'error';
  C_DELTA_TEXT          = 'text_delta';
  C_ERROR_OVERLOADED    = 'overloaded_error';
  C_ERROR_CREDIT        = 'credit balance';
  C_HTTP_BAD_REQUEST    = 400;
  C_HTTP_UNAUTHORIZED   = 401;
  C_HTTP_PAYMENT        = 402;
  C_HTTP_FORBIDDEN      = 403;

{ TAiToolResult }

class function TAiToolResult.Create(const AId: string; const AContent: string; AIsError: Boolean): TAiToolResult;
begin
  Result.Id      := AId;
  Result.Content := AContent;
  Result.IsError := AIsError;
end;

{ TAiResponse }

class function TAiResponse.Parse(const AJson: string): TAiResponse;
var
  LBlock: TJSONObject;
  LCall: TAiToolCall;
  LCalls: TList<TAiToolCall>;
  LContent: TJSONArray;
  LInput: TJSONValue;
  LItem: TJSONValue;
  LJson: TJSONValue;
  LText: TStringBuilder;
  LType: string;
  LUsage: TJSONObject;
begin
  Result := Default(TAiResponse);
  LJson  := TJSONObject.ParseJSONValue(AJson);
  try
    if not (LJson is TJSONObject) then
      raise EAiProviderFailed.Create('Claude returned a response that is not a JSON object');
    if not TJSONObject(LJson).TryGetValue<TJSONArray>('content', LContent) then
      raise EAiProviderFailed.Create('Claude response has no content array');
    Result.StopReason  := TJSONObject(LJson).GetValue<string>('stop_reason', '');
    Result.Model       := TJSONObject(LJson).GetValue<string>('model', '');
    Result.ContentJson := LContent.ToJSON;
    if TJSONObject(LJson).TryGetValue<TJSONObject>('usage', LUsage) then
    begin
      Result.InputTokens      := LUsage.GetValue<Integer>('input_tokens', 0);
      Result.OutputTokens     := LUsage.GetValue<Integer>('output_tokens', 0);
      Result.CacheReadTokens  := LUsage.GetValue<Integer>('cache_read_input_tokens', 0);
      Result.CacheWriteTokens := LUsage.GetValue<Integer>('cache_creation_input_tokens', 0);
    end;
    LText  := TStringBuilder.Create;
    LCalls := TList<TAiToolCall>.Create;
    try
      for LItem in LContent do
      begin
        if LItem is TJSONObject then
        begin
          LBlock := TJSONObject(LItem);
          LType  := LBlock.GetValue<string>('type', '');
          if LType = C_BLOCK_TEXT then
            LText.Append(LBlock.GetValue<string>('text', ''))
          else if LType = C_BLOCK_TOOL_USE then
          begin
            LCall      := Default(TAiToolCall);
            LCall.Id   := LBlock.GetValue<string>('id', '');
            LCall.Name := LBlock.GetValue<string>('name', '');
            LInput     := LBlock.FindValue('input');
            if LInput <> nil then
              LCall.Input := LInput.ToJSON
            else
              LCall.Input := '{}';
            LCalls.Add(LCall);
          end;
        end;
      end;
      Result.Text      := Trim(LText.ToString);
      Result.ToolCalls := LCalls.ToArray;
    finally
      LCalls.Free;
      LText.Free;
    end;
  finally
    LJson.Free;
  end;
end;

// Akış olayları: her olay "event:" ve "data:" satırlarıdır; data satırındaki JSON'un type alanı yeterlidir.
// message_delta'daki usage birikimlidir, bu yüzden son değer geçerlidir.
class function TAiResponse.ParseStream(const AEvents: string): TAiResponse;
var
  LBlock: TJSONObject;
  LComplete: Boolean;
  LError: string;
  LEvent: TJSONObject;
  LJson: TJSONValue;
  LLine: string;
  LLines: TStringList;
  LText: TStringBuilder;
  LType: string;
begin
  Result    := Default(TAiResponse);
  LComplete := False;
  LError    := '';
  LLines    := TStringList.Create;
  LText     := TStringBuilder.Create;
  try
    LLines.Text := AEvents;
    for LLine in LLines do
    begin
      if LLine.StartsWith(C_SSE_DATA) then
      begin
        LJson := TJSONObject.ParseJSONValue(LLine.Substring(Length(C_SSE_DATA)));
        try
          if LJson is TJSONObject then
          begin
            LEvent := TJSONObject(LJson);
            LType  := LEvent.GetValue<string>('type', '');
            if (LType = C_EVENT_START) and LEvent.TryGetValue<TJSONObject>('message', LBlock) then
            begin
              Result.Model            := LBlock.GetValue<string>('model', '');
              Result.InputTokens      := LBlock.GetValue<Integer>('usage.input_tokens', 0);
              Result.CacheReadTokens  := LBlock.GetValue<Integer>('usage.cache_read_input_tokens', 0);
              Result.CacheWriteTokens := LBlock.GetValue<Integer>('usage.cache_creation_input_tokens', 0);
            end
            else if (LType = C_EVENT_BLOCK_DELTA) and LEvent.TryGetValue<TJSONObject>('delta', LBlock) then
            begin
              if LBlock.GetValue<string>('type', '') = C_DELTA_TEXT then
                LText.Append(LBlock.GetValue<string>('text', ''));
            end
            else if LType = C_EVENT_DELTA then
            begin
              Result.StopReason   := LEvent.GetValue<string>('delta.stop_reason', Result.StopReason);
              Result.OutputTokens := LEvent.GetValue<Integer>('usage.output_tokens', Result.OutputTokens);
            end
            else if LType = C_EVENT_STOP then
              LComplete := True
            else if (LType = C_EVENT_ERROR) and (LError = '') then
              LError := LEvent.GetValue<string>('error.type', C_EVENT_ERROR) + ': ' +
                LEvent.GetValue<string>('error.message', '');
          end;
        finally
          LJson.Free;
        end;
      end;
    end;
    Result.Text := Trim(LText.ToString);
  finally
    LText.Free;
    LLines.Free;
  end;
  if LError.StartsWith(C_ERROR_OVERLOADED) then
    raise EAiProviderBusy.Create('Claude stream stopped: ' + LError);
  if LError <> '' then
    raise EAiProviderFailed.Create('Claude stream stopped: ' + LError);
  if not LComplete then
    raise EAiProviderFailed.Create('Claude stream ended before the message was complete');
end;

{ TAiConversation }

constructor TAiConversation.Create(const ASystem: string; const AKnowledge: string; const AToolsJson: string);
var
  LTools: TJSONValue;
begin
  inherited Create;
  FSystem    := ASystem;
  FKnowledge := AKnowledge;
  FMessages  := TJSONArray.Create;
  LTools     := TJSONObject.ParseJSONValue(AToolsJson);
  if LTools is TJSONArray then
    FTools := TJSONArray(LTools)
  else
  begin
    LTools.Free;
    FTools := TJSONArray.Create;
  end;
end;

destructor TAiConversation.Destroy;
begin
  FTools.Free;
  FMessages.Free;
  inherited Destroy;
end;

function TAiConversation.MessageCount: Integer;
begin
  Result := FMessages.Count;
end;

procedure TAiConversation.AddUserText(const AText: string);
var
  LMessage: TJSONObject;
begin
  LMessage := TJSONObject.Create;
  FMessages.AddElement(LMessage);
  LMessage.AddPair('role', 'user');
  LMessage.AddPair('content', AText);
end;

procedure TAiConversation.AddAssistant(const AContentJson: string);
var
  LContent: TJSONValue;
  LMessage: TJSONObject;
begin
  LContent := TJSONObject.ParseJSONValue(AContentJson);
  if not (LContent is TJSONArray) then
  begin
    LContent.Free;
    raise EAiProviderFailed.Create('Assistant content is not a JSON array');
  end;
  LMessage := TJSONObject.Create;
  FMessages.AddElement(LMessage);
  LMessage.AddPair('role', 'assistant');
  LMessage.AddPair('content', LContent);
end;

procedure TAiConversation.AddToolResults(const AResults: TArray<TAiToolResult>);
var
  LBlock: TJSONObject;
  LContent: TJSONArray;
  LMessage: TJSONObject;
  LResult: TAiToolResult;
begin
  // Aynı turdaki bütün araç sonuçları tek kullanıcı mesajında gönderilir.
  LMessage := TJSONObject.Create;
  FMessages.AddElement(LMessage);
  LMessage.AddPair('role', 'user');
  LContent := TJSONArray.Create;
  LMessage.AddPair('content', LContent);
  for LResult in AResults do
  begin
    LBlock := TJSONObject.Create;
    LContent.AddElement(LBlock);
    LBlock.AddPair('type', 'tool_result');
    LBlock.AddPair('tool_use_id', LResult.Id);
    LBlock.AddPair('content', LResult.Content);
    if LResult.IsError then
      LBlock.AddPair('is_error', TJSONBool.Create(True));
  end;
end;

function TAiConversation.RequestBody(const AModel: string; const AEffort: string; AMaxTokens: Integer;
  AServerFallback: Boolean): string;
var
  LBlock: TJSONObject;
  LBody: TJSONObject;
  LCache: TJSONObject;
  LOutput: TJSONObject;
  LSystem: TJSONArray;
begin
  LBody := TJSONObject.Create;
  try
    LBody.AddPair('model', AModel);
    LBody.AddPair('max_tokens', TJSONNumber.Create(AMaxTokens));
    // thinking gönderilmez: güncel modellerde varsayılan uyarlamalı düşünmedir; derinlik effort ile ayarlanır.
    if AEffort <> '' then
    begin
      LOutput := TJSONObject.Create;
      LBody.AddPair('output_config', LOutput);
      LOutput.AddPair('effort', AEffort);
    end;
    if AServerFallback then
      LBody.AddPair('fallbacks', 'default');
    if FTools.Count > 0 then
      LBody.AddPair('tools', TJSONArray(FTools.Clone));
    // system: önce talimatlar, sonra bilgi tabanı. Önbellek işareti son blokta: tools + system her soruda
    // aynı olduğu için önbellekten okunur.
    LSystem := TJSONArray.Create;
    LBody.AddPair('system', LSystem);
    LBlock := TJSONObject.Create;
    LSystem.AddElement(LBlock);
    LBlock.AddPair('type', 'text');
    LBlock.AddPair('text', FSystem);
    if FKnowledge <> '' then
    begin
      LBlock := TJSONObject.Create;
      LSystem.AddElement(LBlock);
      LBlock.AddPair('type', 'text');
      LBlock.AddPair('text', FKnowledge);
    end;
    LCache := TJSONObject.Create;
    LCache.AddPair('type', 'ephemeral');
    LBlock.AddPair('cache_control', LCache);
    LBody.AddPair('messages', TJSONArray(FMessages.Clone));
    Result := LBody.ToJSON;
  finally
    LBody.Free;
  end;
end;

{ TClaudeApi }

class function TClaudeApi.IsRetryable(AStatusCode: Integer): Boolean;
begin
  Result := (AStatusCode = C_HTTP_TOO_MANY) or (AStatusCode = C_HTTP_OVERLOADED) or
    ((AStatusCode >= C_HTTP_SERVER_ERROR) and (AStatusCode < C_HTTP_SERVER_ERROR + 100));
end;

class function TClaudeApi.IsAccountError(AStatusCode: Integer; const AError: string): Boolean;
begin
  Result := (AStatusCode = C_HTTP_UNAUTHORIZED) or (AStatusCode = C_HTTP_PAYMENT) or
    (AStatusCode = C_HTTP_FORBIDDEN) or
    ((AStatusCode = C_HTTP_BAD_REQUEST) and AError.ToLower.Contains(C_ERROR_CREDIT));
end;

class function TClaudeApi.RetryDelayMs(const ARetryAfter: string; AAttempt: Integer): Integer;
begin
  // retry-after saniye olarak gelir; yoksa 1 sn, 3 sn. Üst sınır 10 sn.
  Result := StrToIntDef(Trim(ARetryAfter), 0) * C_MS_PER_SECOND;
  if Result <= 0 then
    Result := C_RETRY_BASE_MS * (2 * AAttempt - 1);
  if Result > C_RETRY_MAX_MS then
    Result := C_RETRY_MAX_MS;
end;

class function TClaudeApi.ReadError(const AContent: string): string;
var
  LError: TJSONObject;
  LJson: TJSONValue;
begin
  // Hata yanıtı: {"type":"error","error":{"type":"invalid_request_error","message":"..."}}
  Result := '';
  LJson  := TJSONObject.ParseJSONValue(AContent);
  try
    if (LJson is TJSONObject) and TJSONObject(LJson).TryGetValue<TJSONObject>('error', LError) then
      Result := Format('%s: %s', [LError.GetValue<string>('type', ''), LError.GetValue<string>('message', '')]);
  finally
    LJson.Free;
  end;
  if Trim(Result) = '' then
    Result := AContent.Substring(0, C_ERROR_TEXT_MAX);
end;

class function TClaudeApi.Send(const AApiKey: string; const ABody: string; ATimeoutSeconds: Integer;
  AServerFallback: Boolean): string;
var
  LBody: TStringStream;
begin
  LBody := TStringStream.Create(ABody, TEncoding.UTF8);
  try
    Result := Send(AApiKey, LBody, ATimeoutSeconds, AServerFallback);
  finally
    LBody.Free;
  end;
end;

class function TClaudeApi.Send(const AApiKey: string; ABody: TStream; ATimeoutSeconds: Integer;
  AServerFallback: Boolean): string;
var
  LAttempt: Integer;
  LClient: THTTPClient;
  LContent: string;
  LDone: Boolean;
  LLastError: string;
  LStop: Boolean;
  LResponse: IHTTPResponse;
  LRetryAfter: string;
  LStatus: Integer;
  LWatch: TStopwatch;
begin
  if Trim(AApiKey) = '' then
    raise EAiNotConfigured.Create('AI assistant is not configured');
  Result     := '';
  LDone      := False;
  LStop      := False;
  LAttempt   := 0;
  LStatus    := 0;
  LLastError := '';
  LWatch     := TStopwatch.StartNew;
  LClient    := THTTPClient.Create;
  try
    LClient.ConnectionTimeout := C_CONNECT_TIMEOUT_MS;
    LClient.ResponseTimeout   := ATimeoutSeconds * C_MS_PER_SECOND;
    LClient.ContentType       := C_CONTENT_TYPE;
    LClient.Accept            := C_CONTENT_TYPE;
    LClient.CustomHeaders[C_HEADER_KEY]     := Trim(AApiKey);
    LClient.CustomHeaders[C_HEADER_VERSION] := C_API_VERSION;
    if AServerFallback then
      LClient.CustomHeaders[C_HEADER_BETA] := C_BETA_FALLBACK;
    while not LDone and not LStop and (LAttempt < C_MAX_ATTEMPTS) do
    begin
      Inc(LAttempt);
      LRetryAfter := '';
      ABody.Position := 0;
      try
        try
          LResponse := LClient.Post(C_API_URL, ABody);
          LStatus   := LResponse.StatusCode;
          LContent  := LResponse.ContentAsString(TEncoding.UTF8);
          if LStatus = C_HTTP_OK then
          begin
            Result := LContent;
            LDone  := True;
          end
          else
          begin
            LLastError  := Format('HTTP %d (request %s): %s',
              [LStatus, LResponse.HeaderValue[C_HEADER_REQUEST_ID], ReadError(LContent)]);
            LRetryAfter := LResponse.HeaderValue[C_HEADER_RETRY_AFTER];
            // Yeniden denemekle düzelmeyecek hata (400, 401, 403, 404, 413 ...): döngü biter.
            if not IsRetryable(LStatus) then
              LStop := True;
          end;
        except
          on E: ENetException do
          begin
            LStatus    := 0;
            LLastError := Format('Connection failed: %s: %s', [E.ClassName, E.Message]);
          end;
        end;
      finally
        LResponse := nil;
      end;
      if not LDone and not LStop and (LAttempt < C_MAX_ATTEMPTS) then
      begin
        TApiLog.Warn(Format('Claude request attempt %d failed, retrying: %s', [LAttempt, LLastError]));
        TThread.Sleep(RetryDelayMs(LRetryAfter, LAttempt));
      end;
    end;
  finally
    LClient.Free;
  end;
  if not LDone then
  begin
    if (LStatus = C_HTTP_TOO_MANY) or (LStatus = C_HTTP_OVERLOADED) then
      raise EAiProviderBusy.CreateFmt('Claude is busy after %d attempts (%d ms): %s',
        [LAttempt, LWatch.ElapsedMilliseconds, LLastError]);
    if IsAccountError(LStatus, LLastError) then
      raise EAiProviderAccount.CreateFmt('Claude account rejected the request (%d ms): %s',
        [LWatch.ElapsedMilliseconds, LLastError]);
    raise EAiProviderFailed.CreateFmt('Claude request failed after %d attempts (%d ms): %s',
      [LAttempt, LWatch.ElapsedMilliseconds, LLastError]);
  end;
end;

end.
