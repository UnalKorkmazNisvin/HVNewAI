unit TestApiSettings;

interface

uses
  DUnitX.TestFramework;

type
  /// Mailin nereye gideceğini seçen ayarlar (uApiSettings): seçim yoksa hiçbir mail çıkmaz. Dosya okunmaz.
  [TestFixture]
  TApiSettingsTests = class
  public
    [Test]
    [TestCase('nothing chosen', ',False,False')]
    [TestCase('test address', 'tester@test.invalid,False,True')]
    [TestCase('real hotels', ',True,True')]
    procedure HasBookingMail_NeedsATarget(const ATestAddress: string; AToHotels: Boolean; AExpected: Boolean);
    [Test]
    [TestCase('nothing', ',False,True')]
    [TestCase('test address', 'tester@test.invalid,False,True')]
    [TestCase('real hotels', ',True,True')]
    [TestCase('both', 'tester@test.invalid,True,False')]
    [TestCase('two addresses', 'a@test.invalid;b@test.invalid,False,False')]
    [TestCase('no address', 'tester,False,False')]
    procedure ValidateMail_ByTarget(const ATestAddress: string; AToHotels: Boolean; AIsValid: Boolean);
    [Test]
    [TestCase('https', 'https://portal.test.invalid/,,True')]
    [TestCase('http', 'http://portal.test.invalid/,tester@test.invalid,False')]
    [TestCase('localhost in a test', 'http://localhost:5174/,tester@test.invalid,True')]
    [TestCase('localhost without a test', 'http://localhost:5174/,,False')]
    [TestCase('name like localhost', 'http://localhost.test.invalid/,tester@test.invalid,False')]
    procedure ValidatePortal_LocalhostOnlyInATest(const APortalUrl: string; const ATestAddress: string;
      AIsValid: Boolean);
  end;

implementation

uses
  System.SysUtils,
  uApiSettings;

/// Yordam EApiSettings fırlatmazsa True
function IsAccepted(const AValidate: TProc): Boolean;
begin
  Result := True;
  try
    AValidate();
  except
    on EApiSettings do
      Result := False;
  end;
end;

procedure TApiSettingsTests.HasBookingMail_NeedsATarget(const ATestAddress: string; AToHotels: Boolean;
  AExpected: Boolean);
var
  LSettings: TApiSettings;
begin
  LSettings := TApiSettings.Create;
  try
    LSettings.MailApiKey            := 'test-key';
    LSettings.MailSender            := 'sender@test.invalid';
    LSettings.MailTemplateNew       := '1';
    LSettings.MailTemplateCancelled := '2';
    LSettings.MailTestAddress       := ATestAddress;
    LSettings.MailToHotels          := AToHotels;
    Assert.AreEqual<Boolean>(AExpected, LSettings.HasBookingMail);
  finally
    LSettings.Free;
  end;
end;

procedure TApiSettingsTests.ValidateMail_ByTarget(const ATestAddress: string; AToHotels: Boolean; AIsValid: Boolean);
var
  LSettings: TApiSettings;
begin
  LSettings := TApiSettings.Create;
  try
    LSettings.MailTestAddress := ATestAddress;
    LSettings.MailToHotels    := AToHotels;
    Assert.AreEqual<Boolean>(AIsValid, IsAccepted(
      procedure
      begin
        LSettings.ValidateMail;
      end));
  finally
    LSettings.Free;
  end;
end;

procedure TApiSettingsTests.ValidatePortal_LocalhostOnlyInATest(const APortalUrl: string; const ATestAddress: string;
  AIsValid: Boolean);
var
  LSettings: TApiSettings;
begin
  LSettings := TApiSettings.Create;
  try
    LSettings.PortalUrl       := APortalUrl;
    LSettings.MailTestAddress := ATestAddress;
    Assert.AreEqual<Boolean>(AIsValid, IsAccepted(
      procedure
      begin
        LSettings.ValidatePortal;
      end));
  finally
    LSettings.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TApiSettingsTests);

end.
