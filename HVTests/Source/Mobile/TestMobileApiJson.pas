unit TestMobileApiJson;

interface

uses
  DUnitX.TestFramework;

type
  /// uMobileApiJson (mobil istemci): oturum yanıtı, hata gövdesi, operasyon listesi ve Türkçe arama.
  [TestFixture]
  TMobileApiJsonTests = class
  public
    [Test]
    procedure Session_ReadsFields;
    [Test]
    procedure Session_ValueWrapper_IsRead;
    [Test]
    procedure Session_WithoutToken_Fails;
    [Test]
    procedure Session_InvalidJson_Fails;
    [Test]
    procedure Error_ReadsMessage_OrDefault;
    [Test]
    procedure LoginBody_HasClientTypeAndDevice;
    [Test]
    procedure Operations_UserNameFallsBackToEnglish;
    [Test]
    procedure Operations_BadContent_GivesEmpty;
    [Test]
    procedure Matches_IsTurkishCaseInsensitive;
    [Test]
    procedure Codes_TypeAndStatusNames;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  uMobileApiJson;

procedure TMobileApiJsonTests.Session_ReadsFields;
var
  LSession: TMobileSession;
begin
  Assert.IsTrue(TMobileApiJson.TryParseSession(
    '{"AccessToken":"a","RefreshToken":"r","ExpiresIn":900,"UsersID":10000,"LoginName":"unal",' +
    '"FullName":"Test User","LanguageCode":"TR","MustChangePassword":true}', LSession));
  Assert.AreEqual<string>('a', LSession.AccessToken);
  Assert.AreEqual<Integer>(900, LSession.ExpiresIn);
  Assert.AreEqual<Integer>(10000, LSession.UsersID);
  Assert.AreEqual<string>('TR', LSession.LanguageCode);
  Assert.IsTrue(LSession.MustChangePassword);
end;

procedure TMobileApiJsonTests.Session_ValueWrapper_IsRead;
var
  LSession: TMobileSession;
begin
  Assert.IsTrue(TMobileApiJson.TryParseSession('{"value":{"accesstoken":"a","refreshtoken":"r"}}', LSession));
  Assert.AreEqual<string>('r', LSession.RefreshToken);
end;

procedure TMobileApiJsonTests.Session_WithoutToken_Fails;
var
  LSession: TMobileSession;
begin
  Assert.IsFalse(TMobileApiJson.TryParseSession('{"AccessToken":"a"}', LSession));
end;

procedure TMobileApiJsonTests.Session_InvalidJson_Fails;
var
  LSession: TMobileSession;
begin
  Assert.IsFalse(TMobileApiJson.TryParseSession('<html>Bad gateway</html>', LSession));
  Assert.IsFalse(TMobileApiJson.TryParseSession('', LSession));
end;

procedure TMobileApiJsonTests.Error_ReadsMessage_OrDefault;
begin
  Assert.AreEqual<string>('Account is locked',
    TMobileApiJson.ErrorMessage('{"error":{"code":"10001","message":"Account is locked"}}', 'x'));
  Assert.AreEqual<string>('x', TMobileApiJson.ErrorMessage('{"error":{"code":"Http500"}}', 'x'));
  Assert.AreEqual<string>('x', TMobileApiJson.ErrorMessage('Service Unavailable', 'x'));
end;

procedure TMobileApiJsonTests.LoginBody_HasClientTypeAndDevice;
var
  LJson: TJSONObject;
begin
  LJson := TJSONObject.ParseJSONValue(TMobileApiJson.LoginBody('u', 'p"w', 3, 'Mobile - Android 14.0')) as TJSONObject;
  try
    Assert.AreEqual<string>('p"w', LJson.GetValue<string>('Password'));
    Assert.AreEqual<Integer>(3, LJson.GetValue<Integer>('ClientType'));
    Assert.AreEqual<string>('Mobile - Android 14.0', LJson.GetValue<string>('DeviceName'));
  finally
    LJson.Free;
  end;
end;

procedure TMobileApiJsonTests.Operations_UserNameFallsBackToEnglish;
var
  LRows: TArray<TOperationRow>;
begin
  LRows := TMobileApiJson.ParseOperations(
    '{"items":[{"OperationID":7,"Types":1633,"Code":"TRF","NameEN":"Transfer","NameUser":"Transfer TR","Status":1},' +
    '{"OperationID":8,"Code":"EXC","NameEN":"Excursion","NameUser":null},"bad"],"total":3}');
  Assert.AreEqual<Integer>(2, Length(LRows));
  Assert.AreEqual<string>('Transfer TR', LRows[0].Name);
  Assert.AreEqual<string>('Excursion', LRows[1].Name);
  Assert.AreEqual<Integer>(8, LRows[1].OperationID);
  Assert.AreEqual<Integer>(1633, LRows[0].Types);
end;

procedure TMobileApiJsonTests.Operations_BadContent_GivesEmpty;
begin
  Assert.AreEqual<Integer>(0, Length(TMobileApiJson.ParseOperations('{"items":{}}')));
  Assert.AreEqual<Integer>(0, Length(TMobileApiJson.ParseOperations('not json')));
end;

procedure TMobileApiJsonTests.Matches_IsTurkishCaseInsensitive;
var
  LRow: TOperationRow;
begin
  LRow := Default(TOperationRow);
  LRow.Code := 'EXC';
  LRow.Name := 'İstanbul Turu';
  LRow.ReferenceName := 'ILICA';
  Assert.IsTrue(TMobileApiJson.Matches(LRow, 'istanbul'));
  Assert.IsTrue(TMobileApiJson.Matches(LRow, 'ılıca'));
  Assert.IsTrue(TMobileApiJson.Matches(LRow, ' exc '));
  Assert.IsTrue(TMobileApiJson.Matches(LRow, ''));
  Assert.IsFalse(TMobileApiJson.Matches(LRow, 'transfer'));
end;

procedure TMobileApiJsonTests.Codes_TypeAndStatusNames;
var
  LRow: TOperationRow;
begin
  Assert.AreEqual<string>('Vehicle Types', TMobileApiJson.OperationTypeName(1633));
  Assert.AreEqual<string>('9999', TMobileApiJson.OperationTypeName(9999));
  Assert.AreEqual<string>('Active', TMobileApiJson.StatusText(1));
  Assert.AreEqual<string>('Passive', TMobileApiJson.StatusText(0));
  LRow := Default(TOperationRow);
  LRow.Types := 1634;
  Assert.IsTrue(TMobileApiJson.Matches(LRow, 'fuel'));
end;

initialization
  TDUnitX.RegisterTestFixture(TMobileApiJsonTests);

end.
