unit TestAiTools;

interface

uses
  DUnitX.TestFramework;

type
  /// uAiTools: araç tanımları ve modelden gelen girdinin denetimi (veritabanına gitmez).
  [TestFixture]
  TAiToolsTests = class
  public
    [Test]
    procedure Definitions_AreValidJson;
    [Test]
    procedure Definitions_DoNotAllowExtraProperties;
    [Test]
    procedure IsKnown_OnlyDefinedTools;
    [Test]
    procedure Hotel_EmptyInput_Defaults;
    [Test]
    procedure Hotel_AllFields;
    [Test]
    procedure Hotel_NullValues_AreIgnored;
    [Test]
    [TestCase('stars 0', '{"stars":0}')]
    [TestCase('stars 6', '{"stars":6}')]
    [TestCase('stars text', '{"stars":"4"}')]
    [TestCase('stars fraction', '{"stars":4.5}')]
    [TestCase('limit 0', '{"limit":0}')]
    [TestCase('limit 51', '{"limit":51}')]
    [TestCase('region number', '{"region":5}')]
    [TestCase('kind unknown', '{"kind":"villa"}')]
    [TestCase('status unknown', '{"status":"deleted"}')]
    [TestCase('not object', '[1,2]')]
    [TestCase('not json', 'region=Side')]
    procedure Hotel_InvalidInput_Raises(const AJson: string);
    [Test]
    procedure Hotel_TooLongText_Raises;
    [Test]
    procedure Operator_Fields;
    [Test]
    procedure Operator_InvalidStatus_Raises;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  uAiTools;

procedure TAiToolsTests.Definitions_AreValidJson;
var
  LJson: TJSONValue;
  LNames: TList<string>;
  LTool: TJSONValue;
begin
  LJson := TJSONObject.ParseJSONValue(TAiTools.DefinitionsJson);
  try
    Assert.IsTrue(LJson is TJSONArray, 'tools must be a JSON array');
    LNames := TList<string>.Create;
    try
      for LTool in TJSONArray(LJson) do
      begin
        LNames.Add(LTool.GetValue<string>('name'));
        Assert.IsTrue(LTool.GetValue<string>('description').Length > 50, 'description is too short');
        Assert.AreEqual<string>('object', LTool.GetValue<string>('input_schema.type'));
      end;
      Assert.AreEqual<Integer>(2, Integer(LNames.Count));
      Assert.IsTrue(LNames.Contains(C_AI_TOOL_SEARCH_HOTELS));
      Assert.IsTrue(LNames.Contains(C_AI_TOOL_SEARCH_OPERATORS));
    finally
      LNames.Free;
    end;
  finally
    LJson.Free;
  end;
end;

procedure TAiToolsTests.Definitions_DoNotAllowExtraProperties;
var
  LJson: TJSONValue;
  LTool: TJSONValue;
begin
  // Model tanımlı olmayan süzgeç uydurmasın: additionalProperties false.
  LJson := TJSONObject.ParseJSONValue(TAiTools.DefinitionsJson);
  try
    for LTool in TJSONArray(LJson) do
      Assert.IsFalse(LTool.GetValue<Boolean>('input_schema.additionalProperties'));
  finally
    LJson.Free;
  end;
end;

procedure TAiToolsTests.IsKnown_OnlyDefinedTools;
begin
  Assert.IsTrue(TAiTools.IsKnown('search_hotels'));
  Assert.IsTrue(TAiTools.IsKnown('search_operators'));
  Assert.IsFalse(TAiTools.IsKnown('run_sql'));
  Assert.IsFalse(TAiTools.IsKnown('SEARCH_HOTELS'));
end;

procedure TAiToolsTests.Hotel_EmptyInput_Defaults;
var
  LQuery: TAiHotelQuery;
begin
  LQuery := TAiHotelQuery.FromJson('{}');
  Assert.AreEqual<string>('', LQuery.Name);
  Assert.AreEqual<string>('', LQuery.Region);
  Assert.AreEqual<Integer>(0, LQuery.Stars);
  Assert.AreEqual<string>('', LQuery.ClassCode);
  Assert.AreEqual<Integer>(0, LQuery.Category);
  Assert.AreEqual<Integer>(1, LQuery.Status);
  Assert.AreEqual<Integer>(C_AI_TOOL_DEFAULT_LIMIT, LQuery.Limit);
end;

procedure TAiToolsTests.Hotel_AllFields;
var
  LQuery: TAiHotelQuery;
begin
  LQuery := TAiHotelQuery.FromJson('{"name":" Rixos ","region":"Belek","stars":5,"class_code":"5*+",' +
    '"kind":"hotel_group","status":"any","limit":50}');
  Assert.AreEqual<string>('Rixos', LQuery.Name);
  Assert.AreEqual<string>('Belek', LQuery.Region);
  Assert.AreEqual<Integer>(5, LQuery.Stars);
  Assert.AreEqual<string>('5*+', LQuery.ClassCode);
  Assert.AreEqual<Integer>(2, LQuery.Category);
  Assert.AreEqual<Integer>(-1, LQuery.Status);
  Assert.AreEqual<Integer>(50, LQuery.Limit);
  Assert.AreEqual<Integer>(1, TAiHotelQuery.FromJson('{"kind":"HOTEL"}').Category);
  Assert.AreEqual<Integer>(0, TAiHotelQuery.FromJson('{"status":"passive"}').Status);
  Assert.AreEqual<string>('BTQ', TAiHotelQuery.FromJson('{"class_code":"btq"}').ClassCode);
end;

procedure TAiToolsTests.Hotel_NullValues_AreIgnored;
var
  LQuery: TAiHotelQuery;
begin
  LQuery := TAiHotelQuery.FromJson('{"name":null,"stars":null,"limit":null,"kind":null}');
  Assert.AreEqual<string>('', LQuery.Name);
  Assert.AreEqual<Integer>(0, LQuery.Stars);
  Assert.AreEqual<Integer>(C_AI_TOOL_DEFAULT_LIMIT, LQuery.Limit);
  Assert.AreEqual<Integer>(0, LQuery.Category);
end;

procedure TAiToolsTests.Hotel_InvalidInput_Raises(const AJson: string);
begin
  Assert.WillRaise(
    procedure
    begin
      TAiHotelQuery.FromJson(AJson);
    end, EAiToolInput);
end;

procedure TAiToolsTests.Hotel_TooLongText_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      TAiHotelQuery.FromJson('{"name":"' + StringOfChar('a', 101) + '"}');
    end, EAiToolInput);
  Assert.WillRaise(
    procedure
    begin
      TAiHotelQuery.FromJson('{"class_code":"ABCDEFGHIJK"}');
    end, EAiToolInput);
end;

procedure TAiToolsTests.Operator_Fields;
var
  LQuery: TAiOperatorQuery;
begin
  LQuery := TAiOperatorQuery.FromJson('{"name":"TUI","country":"Almanya","market":"DACH","limit":10}');
  Assert.AreEqual<string>('TUI', LQuery.Name);
  Assert.AreEqual<string>('Almanya', LQuery.Country);
  Assert.AreEqual<string>('DACH', LQuery.Market);
  Assert.AreEqual<Integer>(1, LQuery.Status);
  Assert.AreEqual<Integer>(10, LQuery.Limit);
end;

procedure TAiToolsTests.Operator_InvalidStatus_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      TAiOperatorQuery.FromJson('{"status":1}');
    end, EAiToolInput);
end;

initialization
  TDUnitX.RegisterTestFixture(TAiToolsTests);

end.
