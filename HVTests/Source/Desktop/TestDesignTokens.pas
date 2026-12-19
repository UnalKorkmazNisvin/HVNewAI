unit TestDesignTokens;

interface

uses
  DUnitX.TestFramework;

type
  /// İ6: Design\tokens.json tek kaynaktır; HVDesktop\Source\Core\uDesignTokens.pas ondan üretilir
  /// (Design\gen_design_tokens.py). JSON değişip birim yeniden üretilmezse bu test düşer.
  [TestFixture]
  TDesignTokensTests = class
  public
    [Test]
    procedure GeneratedUnit_MatchesJson;
    [Test]
    procedure ColorConstant_IsBgrOfHex;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.UITypes,
  System.Generics.Collections,
  uDesignTokens,
  uTestPaths;

const
  C_TOKENS_FILE  = 'Design\tokens.json';
  C_KEY_VALUE    = 'value';
  C_DESC_PREFIX  = '$';
  C_LIST_SEP     = ',';

// gen_design_tokens.py ile aynı kural: "$" anahtarları atlanır, "value" ada eklenmez, liste virgülle
// birleştirilir, renkler büyük harf.
procedure Flatten(ANode: TJSONObject; const APath: string; AOut: TDictionary<string, string>);
var
  LItem: TJSONValue;
  LName: string;
  LPair: TJSONPair;
  LParts: TStringList;
  LText: string;
begin
  for LPair in ANode do
  begin
    if LPair.JsonString.Value.StartsWith(C_DESC_PREFIX) then
      Continue;
    if LPair.JsonString.Value = C_KEY_VALUE then
      LName := APath
    else if APath = '' then
      LName := LPair.JsonString.Value
    else
      LName := APath + '.' + LPair.JsonString.Value;
    if LPair.JsonValue is TJSONObject then
      Flatten(TJSONObject(LPair.JsonValue), LName, AOut)
    else
    begin
      if LPair.JsonValue is TJSONArray then
      begin
        LParts := TStringList.Create;
        try
          for LItem in TJSONArray(LPair.JsonValue) do
            LParts.Add(LItem.Value);
          LText := String.Join(C_LIST_SEP, LParts.ToStringArray);
        finally
          LParts.Free;
        end;
      end
      else
        LText := LPair.JsonValue.Value;
      if LText.StartsWith('#') then
        LText := UpperCase(LText);
      AOut.Add(LName, LText);
    end;
  end;
end;

procedure TDesignTokensTests.GeneratedUnit_MatchesJson;
var
  LExpected: TDictionary<string, string>;
  LJson: TJSONValue;
  LToken: TDesignToken;
  LValue: string;
begin
  LExpected := TDictionary<string, string>.Create;
  try
    LJson := TJSONObject.ParseJSONValue(TFile.ReadAllText(TTestPaths.RepoRoot + C_TOKENS_FILE, TEncoding.UTF8));
    try
      Assert.IsTrue(LJson is TJSONObject, C_TOKENS_FILE + ' is not a JSON object');
      Flatten(TJSONObject(LJson), '', LExpected);
    finally
      LJson.Free;
    end;
    for LToken in C_TOKEN_TABLE do
    begin
      Assert.IsTrue(LExpected.TryGetValue(LToken.Name, LValue),
        LToken.Name + ' is in uDesignTokens but not in tokens.json; run Design\gen_design_tokens.py');
      Assert.AreEqual(LValue, LToken.Value, LToken.Name + ': run Design\gen_design_tokens.py');
    end;
    Assert.AreEqual<Integer>(Integer(LExpected.Count), Length(C_TOKEN_TABLE),
      'tokens.json and uDesignTokens differ in token count; run Design\gen_design_tokens.py');
  finally
    LExpected.Free;
  end;
end;

// TColor $00BBGGRR'dır: #0067C0 -> $00C06700.
procedure TDesignTokensTests.ColorConstant_IsBgrOfHex;
begin
  Assert.AreEqual<Integer>(Integer($00C06700), Integer(C_TOKEN_COLOR_ACCENT_DEFAULT));
  Assert.AreEqual<Integer>(Integer($003C3CDC), Integer(C_TOKEN_COLOR_STATUS_STOPPED));
end;

initialization
  TDUnitX.RegisterTestFixture(TDesignTokensTests);

end.
