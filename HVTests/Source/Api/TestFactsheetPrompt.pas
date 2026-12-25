unit TestFactsheetPrompt;

interface

uses
  DUnitX.TestFramework;

type
  /// uFactsheetPrompt ve TAiResponse.ParseStream: PDF okuma isteğinin gövdesi, şeması ve akış yanıtı (ağa çıkmaz).
  [TestFixture]
  TFactsheetPromptTests = class
  public
    [Test]
    procedure Body_IsValidJsonWithPdfBeforeText;
    [Test]
    procedure Body_PartsShareTheCachedPrefix;
    [Test]
    procedure Body_WithoutFallback_HasNoFallbacks;
    [Test]
    procedure Schema_ObjectsAreClosedAndRequireAllFields;
    [Test]
    procedure Reading_WithoutItems_IsEmpty;
    [Test]
    procedure Reading_MostPagesWithoutRows_IsPartial;
    [Test]
    procedure Reading_CoveredPages_IsComplete;
    [Test]
    procedure Reading_NoPageForTheSections_IsNothing;
    [Test]
    procedure UserText_NamesTheSectionsOfThePart;
    [Test]
    procedure Merge_KeepsRowsOfOwnSections;
    [Test]
    procedure ParseStream_JoinsTextAndUsage;
    [Test]
    procedure ParseStream_Overloaded_RaisesBusy;
    [Test]
    procedure ParseStream_Incomplete_Raises;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  uAiClaude,
  uFactsheetPrompt;

const
  C_START = 'event: message_start'#10'data: {"type":"message_start","message":{"model":"claude-opus-5-5",' +
    '"content":[],"usage":{"input_tokens":1200,"output_tokens":1}}}'#10#10;
  C_TEXT = 'event: content_block_delta'#10'data: {"type":"content_block_delta","index":1,' +
    '"delta":{"type":"text_delta","text":%s}}'#10#10;
  C_THINKING = 'event: content_block_delta'#10'data: {"type":"content_block_delta","index":0,' +
    '"delta":{"type":"signature_delta","signature":"sig"}}'#10#10;
  C_END = 'event: message_delta'#10'data: {"type":"message_delta","delta":{"stop_reason":"end_turn"},' +
    '"usage":{"output_tokens":42}}'#10#10'event: message_stop'#10'data: {"type":"message_stop"}'#10#10;
  C_OVERLOADED = 'event: error'#10'data: {"type":"error","error":{"type":"overloaded_error",' +
    '"message":"Overloaded"}}'#10#10;

// Yanıtın gövdesi çözülmüş JSON olarak; sahibi çağırandır.
function BuildBody(const APdf: TBytes; AServerFallback: Boolean; APart: Integer = 0): TJSONObject;
var
  LBody: TStream;
  LBytes: TBytes;
  LData: TFactsheetPromptData;
  LPdf: TBytesStream;
begin
  LData           := Default(TFactsheetPromptData);
  LData.HotelName := 'Sea "Hotel" @@PDF@@';
  LData.Features  := [TFactsheetTerm.Create(20, 3, 'A la carte restaurant')];
  LData.Views     := [TFactsheetTerm.Create(8, 0, 'Sea')];
  LPdf := TBytesStream.Create(APdf);
  try
    LBody := TFactsheetPrompt.BuildBody('claude-opus-5-5', AServerFallback, LData, APart, LPdf);
    try
      SetLength(LBytes, LBody.Size);
      LBody.ReadBuffer(LBytes[0], Length(LBytes));
    finally
      LBody.Free;
    end;
  finally
    LPdf.Free;
  end;
  Result := TJSONObject.ParseJSONValue(TEncoding.UTF8.GetString(LBytes)) as TJSONObject;
end;

procedure TFactsheetPromptTests.Body_IsValidJsonWithPdfBeforeText;
var
  LBody: TJSONObject;
  LExpected: string;
  LPdf: TBytes;
begin
  // 76 karakterden uzun Base64: satır sonu eklenmemelidir.
  LPdf      := TEncoding.ASCII.GetBytes('%PDF-1.7 ' + StringOfChar('x', 200));
  LExpected := 'JVBERi0xLjcg';
  LBody     := BuildBody(LPdf, True);
  try
    Assert.IsNotNull(LBody);
    Assert.IsTrue(LBody.GetValue<Boolean>('stream'));
    Assert.AreEqual<string>('default', LBody.GetValue<string>('fallbacks'));
    Assert.AreEqual<string>('json_schema', LBody.GetValue<string>('output_config.format.type'));
    Assert.AreEqual<string>('document', LBody.GetValue<string>('messages[0].content[0].type'));
    Assert.AreEqual<string>('application/pdf', LBody.GetValue<string>('messages[0].content[0].source.media_type'));
    Assert.IsTrue(LBody.GetValue<string>('messages[0].content[0].source.data').StartsWith(LExpected));
    Assert.AreEqual<Integer>(280, Length(LBody.GetValue<string>('messages[0].content[0].source.data')));
    Assert.AreEqual<string>('text', LBody.GetValue<string>('messages[0].content[1].type'));
    Assert.Contains(LBody.GetValue<string>('messages[0].content[1].text'), '20 | 3 | A la carte restaurant');
    Assert.Contains(LBody.GetValue<string>('messages[0].content[1].text'), 'Hotel: Sea "Hotel" @@PDF@@');
  finally
    LBody.Free;
  end;
end;

procedure TFactsheetPromptTests.Body_PartsShareTheCachedPrefix;
const
  C_SHARED: array[0..3] of string = ('model', 'output_config', 'system', 'messages[0].content[0]');
var
  LFirst: TJSONObject;
  LOther: TJSONObject;
  LPath: string;
begin
  // Önbellek ancak belge bloğu ve ondan önceki her şey aynıysa okunur; bölüme göre değişen metin sonda gelir.
  LFirst := BuildBody(TEncoding.ASCII.GetBytes('%PDF'), True, 0);
  try
    LOther := BuildBody(TEncoding.ASCII.GetBytes('%PDF'), True, 1);
    try
      Assert.AreEqual<string>('ephemeral', LFirst.GetValue<string>('messages[0].content[0].cache_control.type'));
      for LPath in C_SHARED do
        Assert.AreEqual<string>(LFirst.FindValue(LPath).ToJSON, LOther.FindValue(LPath).ToJSON, LPath);
      Assert.AreNotEqual<string>(LFirst.GetValue<string>('messages[0].content[1].text'),
        LOther.GetValue<string>('messages[0].content[1].text'));
    finally
      LOther.Free;
    end;
  finally
    LFirst.Free;
  end;
end;

procedure TFactsheetPromptTests.Body_WithoutFallback_HasNoFallbacks;
var
  LBody: TJSONObject;
begin
  LBody := BuildBody(TEncoding.ASCII.GetBytes('%PDF'), False);
  try
    Assert.IsNull(LBody.FindValue('fallbacks'));
  finally
    LBody.Free;
  end;
end;

procedure TFactsheetPromptTests.Schema_ObjectsAreClosedAndRequireAllFields;
const
  C_OBJECTS: array[0..4] of string = ('', 'properties.pages.items.', 'properties.document.',
    'properties.rooms.items.', 'properties.items.items.');
var
  LPath: string;
  LSchema: TJSONObject;
begin
  LSchema := TJSONObject.ParseJSONValue(TFactsheetPrompt.SchemaJson) as TJSONObject;
  try
    for LPath in C_OBJECTS do
    begin
      Assert.IsFalse(LSchema.GetValue<Boolean>(LPath + 'additionalProperties'), LPath);
      Assert.AreEqual<Integer>(Integer(LSchema.GetValue<TJSONObject>(LPath + 'properties').Count),
        Integer(LSchema.GetValue<TJSONArray>(LPath + 'required').Count), LPath);
    end;
    Assert.IsNotNull(LSchema.FindValue('properties.document.properties.SeasonYear'));
  finally
    LSchema.Free;
  end;
end;

procedure TFactsheetPromptTests.Reading_WithoutItems_IsEmpty;
begin
  Assert.AreEqual<TFactsheetReading>(frEmpty,
    TFactsheetPrompt.Reading('{"pages":[],"rooms":[{"PageNo":"13"}],"items":[]}'));
  Assert.AreEqual<TFactsheetReading>(frEmpty, TFactsheetPrompt.Reading('x'));
end;

procedure TFactsheetPromptTests.Reading_MostPagesWithoutRows_IsPartial;
begin
  Assert.AreEqual<TFactsheetReading>(frPartial, TFactsheetPrompt.Reading(
    '{"pages":[{"PageNo":2,"HasRows":true},{"PageNo":3,"HasRows":true},{"PageNo":4,"HasRows":true}],' +
    '"rooms":[],"items":[{"PageNo":"2"},{"PageNo":"2"}]}'));
end;

procedure TFactsheetPromptTests.Reading_CoveredPages_IsComplete;
begin
  // Kapak (HasRows = false) beklenmez; oda satırı da sayfayı karşılar.
  Assert.AreEqual<TFactsheetReading>(frComplete, TFactsheetPrompt.Reading(
    '{"pages":[{"PageNo":1,"HasRows":false},{"PageNo":2,"HasRows":true},{"PageNo":3,"HasRows":true}],' +
    '"rooms":[{"PageNo":"3"}],"items":[{"PageNo":"2"}]}'));
end;

procedure TFactsheetPromptTests.Reading_NoPageForTheSections_IsNothing;
begin
  Assert.AreEqual<TFactsheetReading>(frNothing, TFactsheetPrompt.Reading(
    '{"pages":[{"PageNo":1,"HasRows":false}],"rooms":[],"items":[]}'));
  Assert.AreEqual<TFactsheetReading>(frEmpty, TFactsheetPrompt.Reading(
    '{"pages":[{"PageNo":1,"HasRows":true}],"rooms":[],"items":[]}'));
end;

procedure TFactsheetPromptTests.UserText_NamesTheSectionsOfThePart;
var
  LData: TFactsheetPromptData;
begin
  LData := Default(TFactsheetPromptData);
  Assert.Contains(TFactsheetPrompt.UserText(LData, 0), 'Return document and rooms as well.');
  Assert.Contains(TFactsheetPrompt.UserText(LData, 1), '3 (food and beverage)');
  Assert.Contains(TFactsheetPrompt.UserText(LData, 1), 'rooms an empty array');
end;

procedure TFactsheetPromptTests.Merge_KeepsRowsOfOwnSections;
var
  LJson: TJSONObject;
begin
  // Genel bilgi ve odalar ilk yanıttan; ikinci yanıtın 4. bölüm satırı alınmaz (o bölüm üçüncü istekte okunur).
  LJson := TJSONObject.ParseJSONValue(TFactsheetPrompt.Merge([
    '{"pages":[{"PageNo":1,"HasRows":true}],"document":{"HotelName":"A"},"rooms":[{"PageNo":"1"}],' +
    '"items":[{"Section":1,"PageNo":"1"}]}',
    '{"pages":[],"document":{"HotelName":""},"rooms":[],"items":[{"Section":3,"PageNo":"1"},' +
    '{"Section":4,"PageNo":"1"}]}'])) as TJSONObject;
  try
    Assert.AreEqual<string>('A', LJson.GetValue<string>('document.HotelName'));
    Assert.AreEqual<Integer>(1, Integer(LJson.GetValue<TJSONArray>('rooms').Count));
    Assert.AreEqual<Integer>(2, Integer(LJson.GetValue<TJSONArray>('items').Count));
    Assert.AreEqual<Integer>(3, LJson.GetValue<Integer>('items[1].Section'));
  finally
    LJson.Free;
  end;
end;

procedure TFactsheetPromptTests.ParseStream_JoinsTextAndUsage;
var
  LResponse: TAiResponse;
begin
  LResponse := TAiResponse.ParseStream(C_START + C_THINKING + Format(C_TEXT, ['"{\"a\":"']) +
    Format(C_TEXT, ['"\"\u015f\"}"']) + C_END);
  Assert.AreEqual<string>('{"a":"'#$015F'"}', LResponse.Text);
  Assert.AreEqual<string>(C_AI_STOP_END_TURN, LResponse.StopReason);
  Assert.AreEqual<string>('claude-opus-5-5', LResponse.Model);
  Assert.AreEqual<Integer>(1200, LResponse.InputTokens);
  Assert.AreEqual<Integer>(42, LResponse.OutputTokens);
end;

procedure TFactsheetPromptTests.ParseStream_Overloaded_RaisesBusy;
begin
  Assert.WillRaise(
    procedure
    begin
      TAiResponse.ParseStream(C_START + C_OVERLOADED);
    end, EAiProviderBusy);
end;

procedure TFactsheetPromptTests.ParseStream_Incomplete_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      TAiResponse.ParseStream(C_START + Format(C_TEXT, ['"{"']));
    end, EAiProviderFailed);
end;

initialization
  TDUnitX.RegisterTestFixture(TFactsheetPromptTests);

end.
