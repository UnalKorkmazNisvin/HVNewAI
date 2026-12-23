unit TestAiClaude;

interface

uses
  DUnitX.TestFramework;

type
  /// uAiClaude: Messages API istek gövdesi, yanıt çözümleme ve yeniden deneme kararı (ağa çıkmaz).
  [TestFixture]
  TAiClaudeTests = class
  public
    [Test]
    procedure Parse_TextAndUsage;
    [Test]
    procedure Parse_ToolUse_ReturnsCalls;
    [Test]
    procedure Parse_Refusal_HasNoText;
    [Test]
    procedure Parse_InvalidJson_Raises;
    [Test]
    procedure RequestBody_HasModelEffortAndFallback;
    [Test]
    procedure RequestBody_WithoutFallback_HasNoFallbacks;
    [Test]
    procedure RequestBody_CacheMarkIsOnLastSystemBlock;
    [Test]
    procedure RequestBody_WithoutKnowledge_HasOneSystemBlock;
    [Test]
    procedure Conversation_IsAppendOnly;
    [Test]
    procedure ToolResults_AreInOneUserMessage;
    [Test]
    procedure IsRetryable_StatusCodes;
    [Test]
    procedure IsAccountError_KeyAndCredit;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  uAiClaude;

const
  C_TOOLS = '[{"name":"search_hotels","description":"d","input_schema":{"type":"object","properties":{}}}]';
  C_TEXT_RESPONSE =
    '{"id":"msg_1","type":"message","role":"assistant","model":"claude-opus-5-5",' +
    '"content":[{"type":"thinking","thinking":"","signature":"sig"},{"type":"text","text":"Hello"},' +
    '{"type":"text","text":" world"}],"stop_reason":"end_turn",' +
    '"usage":{"input_tokens":12,"output_tokens":5,"cache_read_input_tokens":900,' +
    '"cache_creation_input_tokens":30}}';
  C_TOOL_RESPONSE =
    '{"model":"claude-opus-5-5","stop_reason":"tool_use","content":[' +
    '{"type":"text","text":"Searching."},' +
    '{"type":"tool_use","id":"toolu_1","name":"search_hotels","input":{"region":"Side","stars":4}},' +
    '{"type":"tool_use","id":"toolu_2","name":"search_operators","input":{}}],' +
    '"usage":{"input_tokens":1,"output_tokens":2}}';
  C_REFUSAL_RESPONSE = '{"model":"claude-opus-5-5","stop_reason":"refusal","content":[],' +
    '"stop_details":{"type":"refusal","category":null}}';

function ParseObject(const AJson: string): TJSONObject;
begin
  Result := TJSONObject.ParseJSONValue(AJson) as TJSONObject;
end;

procedure TAiClaudeTests.Parse_TextAndUsage;
var
  LResponse: TAiResponse;
begin
  LResponse := TAiResponse.Parse(C_TEXT_RESPONSE);
  Assert.AreEqual<string>('end_turn', LResponse.StopReason);
  Assert.AreEqual<string>('claude-opus-5-5', LResponse.Model);
  Assert.AreEqual<string>('Hello world', LResponse.Text);
  Assert.AreEqual<Integer>(0, Integer(Length(LResponse.ToolCalls)));
  Assert.AreEqual<Integer>(12, LResponse.InputTokens);
  Assert.AreEqual<Integer>(5, LResponse.OutputTokens);
  Assert.AreEqual<Integer>(900, LResponse.CacheReadTokens);
  Assert.AreEqual<Integer>(30, LResponse.CacheWriteTokens);
  // thinking bloğu içerikte korunur (araç döngüsünde geri gönderilir).
  Assert.IsTrue(LResponse.ContentJson.Contains('"signature":"sig"'), LResponse.ContentJson);
end;

procedure TAiClaudeTests.Parse_ToolUse_ReturnsCalls;
var
  LInput: TJSONObject;
  LResponse: TAiResponse;
begin
  LResponse := TAiResponse.Parse(C_TOOL_RESPONSE);
  Assert.AreEqual<string>(C_AI_STOP_TOOL_USE, LResponse.StopReason);
  Assert.AreEqual<Integer>(2, Integer(Length(LResponse.ToolCalls)));
  Assert.AreEqual<string>('toolu_1', LResponse.ToolCalls[0].Id);
  Assert.AreEqual<string>('search_hotels', LResponse.ToolCalls[0].Name);
  LInput := ParseObject(LResponse.ToolCalls[0].Input);
  try
    Assert.AreEqual<string>('Side', LInput.GetValue<string>('region'));
    Assert.AreEqual<Integer>(4, LInput.GetValue<Integer>('stars'));
  finally
    LInput.Free;
  end;
  Assert.AreEqual<string>('{}', LResponse.ToolCalls[1].Input);
  Assert.AreEqual<string>('Searching.', LResponse.Text);
end;

procedure TAiClaudeTests.Parse_Refusal_HasNoText;
var
  LResponse: TAiResponse;
begin
  LResponse := TAiResponse.Parse(C_REFUSAL_RESPONSE);
  Assert.AreEqual<string>(C_AI_STOP_REFUSAL, LResponse.StopReason);
  Assert.AreEqual<string>('', LResponse.Text);
  Assert.AreEqual<Integer>(0, Integer(Length(LResponse.ToolCalls)));
end;

procedure TAiClaudeTests.Parse_InvalidJson_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      TAiResponse.Parse('not json');
    end, EAiProviderFailed);
  Assert.WillRaise(
    procedure
    begin
      TAiResponse.Parse('{"type":"message"}');
    end, EAiProviderFailed);
end;

procedure TAiClaudeTests.RequestBody_HasModelEffortAndFallback;
var
  LBody: TJSONObject;
  LConversation: TAiConversation;
begin
  LConversation := TAiConversation.Create('system text', 'knowledge text', C_TOOLS);
  try
    LConversation.AddUserText('question');
    LBody := ParseObject(LConversation.RequestBody('claude-opus-5-5', 'low', 16000, True));
  finally
    LConversation.Free;
  end;
  try
    Assert.AreEqual<string>('claude-opus-5-5', LBody.GetValue<string>('model'));
    Assert.AreEqual<Integer>(16000, LBody.GetValue<Integer>('max_tokens'));
    Assert.AreEqual<string>('low', LBody.GetValue<string>('output_config.effort'));
    Assert.AreEqual<string>('default', LBody.GetValue<string>('fallbacks'));
    Assert.AreEqual<Integer>(1, Integer(LBody.GetValue<TJSONArray>('tools').Count));
    // thinking gönderilmez (güncel modellerde varsayılan uyarlamalı; "disabled" 400 döner).
    Assert.IsNull(LBody.FindValue('thinking'));
    Assert.AreEqual<string>('question', LBody.GetValue<string>('messages[0].content'));
  finally
    LBody.Free;
  end;
end;

procedure TAiClaudeTests.RequestBody_WithoutFallback_HasNoFallbacks;
var
  LBody: TJSONObject;
  LConversation: TAiConversation;
begin
  LConversation := TAiConversation.Create('system text', '', '[]');
  try
    LConversation.AddUserText('question');
    LBody := ParseObject(LConversation.RequestBody('claude-opus-5-5', '', 1024, False));
  finally
    LConversation.Free;
  end;
  try
    Assert.IsNull(LBody.FindValue('fallbacks'));
    Assert.IsNull(LBody.FindValue('output_config'));
    Assert.IsNull(LBody.FindValue('tools'));
  finally
    LBody.Free;
  end;
end;

procedure TAiClaudeTests.RequestBody_CacheMarkIsOnLastSystemBlock;
var
  LBody: TJSONObject;
  LConversation: TAiConversation;
  LSystem: TJSONArray;
begin
  LConversation := TAiConversation.Create('system text', 'knowledge text', C_TOOLS);
  try
    LConversation.AddUserText('question');
    LBody := ParseObject(LConversation.RequestBody('m', 'low', 1024, False));
  finally
    LConversation.Free;
  end;
  try
    LSystem := LBody.GetValue<TJSONArray>('system');
    Assert.AreEqual<Integer>(2, Integer(LSystem.Count));
    Assert.AreEqual<string>('system text', LSystem.Items[0].GetValue<string>('text'));
    Assert.IsNull(TJSONObject(LSystem.Items[0]).FindValue('cache_control'));
    Assert.AreEqual<string>('knowledge text', LSystem.Items[1].GetValue<string>('text'));
    Assert.AreEqual<string>('ephemeral', LSystem.Items[1].GetValue<string>('cache_control.type'));
  finally
    LBody.Free;
  end;
end;

procedure TAiClaudeTests.RequestBody_WithoutKnowledge_HasOneSystemBlock;
var
  LBody: TJSONObject;
  LConversation: TAiConversation;
  LSystem: TJSONArray;
begin
  LConversation := TAiConversation.Create('system text', '', '[]');
  try
    LConversation.AddUserText('question');
    LBody := ParseObject(LConversation.RequestBody('m', 'low', 1024, False));
  finally
    LConversation.Free;
  end;
  try
    LSystem := LBody.GetValue<TJSONArray>('system');
    Assert.AreEqual<Integer>(1, Integer(LSystem.Count));
    Assert.AreEqual<string>('ephemeral', LSystem.Items[0].GetValue<string>('cache_control.type'));
  finally
    LBody.Free;
  end;
end;

procedure TAiClaudeTests.Conversation_IsAppendOnly;
var
  LBody: TJSONObject;
  LConversation: TAiConversation;
  LFirst: string;
  LMessages: TJSONArray;
  LResponse: TAiResponse;
begin
  LResponse     := TAiResponse.Parse(C_TOOL_RESPONSE);
  LConversation := TAiConversation.Create('s', '', '[]');
  try
    LConversation.AddUserText('question');
    LBody := ParseObject(LConversation.RequestBody('m', 'low', 1024, False));
    try
      LFirst := LBody.GetValue<TJSONArray>('messages').ToJSON;
    finally
      LBody.Free;
    end;
    LConversation.AddAssistant(LResponse.ContentJson);
    LConversation.AddToolResults([TAiToolResult.Create('toolu_1', '{"rows":[]}', False),
      TAiToolResult.Create('toolu_2', 'Permission denied', True)]);
    Assert.AreEqual<Integer>(3, LConversation.MessageCount);
    LBody := ParseObject(LConversation.RequestBody('m', 'low', 1024, False));
    try
      LMessages := LBody.GetValue<TJSONArray>('messages');
      // Önceki mesajlar değişmeden başta kalır; yeniler sona eklenir.
      Assert.IsTrue(LMessages.ToJSON.StartsWith(LFirst.Substring(0, LFirst.Length - 1)), LMessages.ToJSON);
      Assert.AreEqual<string>('assistant', LMessages.Items[1].GetValue<string>('role'));
      Assert.AreEqual<string>(LResponse.ContentJson, LMessages.Items[1].GetValue<TJSONArray>('content').ToJSON);
    finally
      LBody.Free;
    end;
  finally
    LConversation.Free;
  end;
end;

procedure TAiClaudeTests.ToolResults_AreInOneUserMessage;
var
  LBody: TJSONObject;
  LContent: TJSONArray;
  LConversation: TAiConversation;
begin
  LConversation := TAiConversation.Create('s', '', '[]');
  try
    LConversation.AddUserText('question');
    LConversation.AddAssistant(TAiResponse.Parse(C_TOOL_RESPONSE).ContentJson);
    LConversation.AddToolResults([TAiToolResult.Create('toolu_1', 'ok', False),
      TAiToolResult.Create('toolu_2', 'Permission denied', True)]);
    LBody := ParseObject(LConversation.RequestBody('m', 'low', 1024, False));
  finally
    LConversation.Free;
  end;
  try
    Assert.AreEqual<string>('user', LBody.GetValue<string>('messages[2].role'));
    LContent := LBody.GetValue<TJSONArray>('messages[2].content');
    Assert.AreEqual<Integer>(2, Integer(LContent.Count));
    Assert.AreEqual<string>('tool_result', LContent.Items[0].GetValue<string>('type'));
    Assert.AreEqual<string>('toolu_1', LContent.Items[0].GetValue<string>('tool_use_id'));
    Assert.IsNull(TJSONObject(LContent.Items[0]).FindValue('is_error'));
    Assert.AreEqual<string>('toolu_2', LContent.Items[1].GetValue<string>('tool_use_id'));
    Assert.IsTrue(LContent.Items[1].GetValue<Boolean>('is_error'));
  finally
    LBody.Free;
  end;
end;

procedure TAiClaudeTests.IsRetryable_StatusCodes;
begin
  Assert.IsTrue(TClaudeApi.IsRetryable(429));
  Assert.IsTrue(TClaudeApi.IsRetryable(500));
  Assert.IsTrue(TClaudeApi.IsRetryable(503));
  Assert.IsTrue(TClaudeApi.IsRetryable(529));
  Assert.IsFalse(TClaudeApi.IsRetryable(400));
  Assert.IsFalse(TClaudeApi.IsRetryable(401));
  Assert.IsFalse(TClaudeApi.IsRetryable(404));
  Assert.IsFalse(TClaudeApi.IsRetryable(413));
end;

procedure TAiClaudeTests.IsAccountError_KeyAndCredit;
begin
  Assert.IsTrue(TClaudeApi.IsAccountError(400,
    'invalid_request_error: Your credit balance is too low to access the Anthropic API.'));
  Assert.IsTrue(TClaudeApi.IsAccountError(401, 'authentication_error: invalid x-api-key'));
  Assert.IsTrue(TClaudeApi.IsAccountError(402, ''));
  Assert.IsTrue(TClaudeApi.IsAccountError(403, ''));
  Assert.IsFalse(TClaudeApi.IsAccountError(400, 'invalid_request_error: max_tokens: too large'));
  Assert.IsFalse(TClaudeApi.IsAccountError(529, 'overloaded_error: Overloaded'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAiClaudeTests);

end.
