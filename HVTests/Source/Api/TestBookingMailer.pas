unit TestBookingMailer;

interface

uses
  DUnitX.TestFramework;

type
  /// Otele giden rezervasyon maili (uBookingMailer). Ağ ve veritabanı kullanılmaz: gönderici sahtedir,
  /// TBookingMailer.Post ve Probe çağrılmaz, adresler test.invalid'dir.
  [TestFixture]
  TBookingMailerTests = class
  public
    [Test]
    procedure RequestBody_NewBookings;
    [Test]
    procedure RequestBody_Cancellations;
    [Test]
    procedure Send_Accepted;
    [Test]
    procedure Send_AcceptedForSomeRecipients;
    [Test]
    [TestCase('no recipient accepted', '200|{"data":{"succeeded":0,"failed":1,"failures":["x"]}}|2|False', '|')]
    [TestCase('not json', '200|<html>|3|False', '|')]
    [TestCase('empty answer', '200||3|False', '|')]
    [TestCase('bad request', '400|{"data":{"error":"x","error_code":"E1"}}|2|False', '|')]
    [TestCase('wrong key', '401|{"data":{"error":"x","error_code":"E2"}}|2|True', '|')]
    [TestCase('redirect', '302||2|True', '|')]
    [TestCase('too many requests', '429||2|True', '|')]
    [TestCase('server error', '500||3|True', '|')]
    [TestCase('gateway timeout', '504||3|True', '|')]
    [TestCase('unavailable', '503||2|True', '|')]
    procedure ReadOutcome_ByAnswer(ACode: Integer; const AContent: string; AStatus: Integer; AIsDown: Boolean);
    [Test]
    procedure Send_WithoutConnectionIsNotPosted;
    [Test]
    procedure Send_ClosedGateIsNotPosted;
    [Test]
    procedure Send_WithoutAnswerIsUnknown;
    [Test]
    procedure Send_HidesKeyInErrorText;
    [Test]
    procedure SendBody_PostsTheGivenBody;
    [Test]
    procedure Send_TestAddressReplacesTheHotel;
    [Test]
    procedure SendBody_TestAddressRemovesEveryRecipient;
    [Test]
    [TestCase('first try', '0,False,1,False')]
    [TestCase('second try', '1,False,2,False')]
    [TestCase('third try', '2,False,3,False')]
    [TestCase('never', '9,False,3,True')]
    [TestCase('answer was lost', '9,True,2,False')]
    procedure WriteResult_TriesAgain(AFailures: Integer; AIsWritten: Boolean; ATries: Integer; AIsRaised: Boolean);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  uBookingMailer;

const
  C_TEST_KEY    = 'test-key';
  C_TEST_SENDER = 'sender@test.invalid';

function TestMail(AMailType: Integer): TBookingMail;
begin
  Result            := Default(TBookingMail);
  Result.MailID     := 1;
  Result.HotelID    := 2;
  Result.MailType   := AMailType;
  Result.Requests   := 3;
  Result.HotelName  := 'Işık "Beach" Otel';
  Result.Recipients := 'a@test.invalid;b@test.invalid';
  Result.TemplateID  := ' 1234567 ';
  Result.CompanyName := 'Test Travel';
  Result.PortalUrl   := 'https://portal.test.invalid/';
end;

/// Verilen cevabı döndüren sahte gönderici
function FakePost(ACode: Integer; const AContent: string): TMailPost;
begin
  Result :=
    function(const ABody: string; out AAnswer: string): Integer
    begin
      AAnswer := AContent;
      Result  := ACode;
    end;
end;

/// Bağlantı var ve gönderim açık
function SendTo(const APost: TMailPost): TMailOutcome;
begin
  Result := TBookingMailer.Send(TestMail(1), C_TEST_KEY, C_TEST_SENDER, '',
    procedure
    begin
      // Bağlantı kuruldu
    end,
    function: Boolean
    begin
      Result := True;
    end, APost);
end;

procedure CheckBody(AMailType: Integer; const ASubject: string);
var
  LBody: TJSONValue;
begin
  LBody := TJSONObject.ParseJSONValue(TBookingMailer.RequestBody(TestMail(AMailType), C_TEST_KEY, C_TEST_SENDER));
  try
    Assert.AreEqual('1234567', LBody.GetValue<string>('template_id'));
    Assert.AreEqual(ASubject, LBody.GetValue<string>('subject'));
    Assert.AreEqual(C_TEST_KEY, LBody.GetValue<string>('api_key'));
    Assert.AreEqual(C_TEST_SENDER, LBody.GetValue<string>('sender'));
    Assert.AreEqual(2, LBody.GetValue<TJSONArray>('to').Count);
    Assert.AreEqual('b@test.invalid', LBody.GetValue<TJSONArray>('to').Items[1].Value);
    Assert.AreEqual('Işık "Beach" Otel yetkilisi', LBody.GetValue<string>('template_data.PartnerName'));
    Assert.AreEqual('3', LBody.GetValue<string>('template_data.NewCount'));
    Assert.AreEqual('Test Travel', LBody.GetValue<string>('template_data.CompanyName'));
    Assert.AreEqual('https://portal.test.invalid/', LBody.GetValue<string>('template_data.PortalUrl'));
  finally
    LBody.Free;
  end;
end;

procedure TBookingMailerTests.RequestBody_NewBookings;
begin
  CheckBody(1, 'Yeni Rezervasyon Bildirimi');
end;

procedure TBookingMailerTests.RequestBody_Cancellations;
begin
  CheckBody(C_MAIL_CANCELLED, 'Rezervasyon İptal Bildirimi');
end;

procedure TBookingMailerTests.Send_Accepted;
var
  LOutcome: TMailOutcome;
begin
  LOutcome := SendTo(FakePost(200, '{"data":{"succeeded":2,"failed":0,"failures":[],"email_id":"id-1"}}'));
  Assert.AreEqual(C_MAIL_SENT, LOutcome.Status);
  Assert.AreEqual('id-1', LOutcome.ProviderID);
  Assert.AreEqual('', LOutcome.ErrorText);
  Assert.IsFalse(LOutcome.IsServiceDown);
end;

/// Bir alıcı aldıysa otel haberdardır; mail yinelenmez, alınmayan adres kayıtta kalır.
procedure TBookingMailerTests.Send_AcceptedForSomeRecipients;
var
  LOutcome: TMailOutcome;
begin
  LOutcome := SendTo(FakePost(200, '{"data":{"succeeded":1,"failed":1,"failures":["b@test.invalid"]}}'));
  Assert.AreEqual(C_MAIL_SENT, LOutcome.Status);
  Assert.IsTrue(LOutcome.ErrorText.Contains('b@test.invalid'));
end;

procedure TBookingMailerTests.ReadOutcome_ByAnswer(ACode: Integer; const AContent: string; AStatus: Integer;
  AIsDown: Boolean);
var
  LOutcome: TMailOutcome;
begin
  LOutcome := TBookingMailer.ReadOutcome(ACode, AContent);
  Assert.AreEqual(AStatus, LOutcome.Status);
  Assert.AreEqual(AIsDown, LOutcome.IsServiceDown);
  Assert.AreNotEqual('', LOutcome.ErrorText);
end;

/// Zaman aşımı bağlanırken de olsa mail gitmemiştir; elle işlem gerekmez.
procedure TBookingMailerTests.Send_WithoutConnectionIsNotPosted;
var
  LIsPosted: Boolean;
  LOutcome: TMailOutcome;
begin
  LIsPosted := False;
  LOutcome  := TBookingMailer.Send(TestMail(1), C_TEST_KEY, C_TEST_SENDER, '',
    procedure
    begin
      raise Exception.Create('Error sending data: (12002) x');
    end,
    function: Boolean
    begin
      Result := True;
    end,
    function(const ABody: string; out AContent: string): Integer
    begin
      LIsPosted := True;
      Result    := 200;
    end);
  Assert.AreEqual(C_MAIL_FAILED, LOutcome.Status);
  Assert.IsTrue(LOutcome.IsServiceDown);
  Assert.IsFalse(LIsPosted);
end;

procedure TBookingMailerTests.Send_ClosedGateIsNotPosted;
var
  LIsPosted: Boolean;
  LOutcome: TMailOutcome;
begin
  LIsPosted := False;
  LOutcome  := TBookingMailer.Send(TestMail(1), C_TEST_KEY, C_TEST_SENDER, '',
    procedure
    begin
      // Bağlantı kuruldu
    end,
    function: Boolean
    begin
      Result := False;
    end,
    function(const ABody: string; out AContent: string): Integer
    begin
      LIsPosted := True;
      Result    := 200;
    end);
  Assert.AreEqual(C_MAIL_NOT_TRIED, LOutcome.Status);
  Assert.IsFalse(LOutcome.IsServiceDown);
  Assert.IsFalse(LIsPosted);
end;

procedure TBookingMailerTests.Send_WithoutAnswerIsUnknown;
var
  LOutcome: TMailOutcome;
begin
  LOutcome := SendTo(
    function(const ABody: string; out AContent: string): Integer
    begin
      raise Exception.Create('Error receiving data: (12002) x');
    end);
  Assert.AreEqual(C_MAIL_UNKNOWN, LOutcome.Status);
  Assert.IsTrue(LOutcome.IsServiceDown);
end;

procedure TBookingMailerTests.Send_HidesKeyInErrorText;
var
  LOutcome: TMailOutcome;
begin
  LOutcome := SendTo(FakePost(400, '{"data":{"error":"Key test-key is not valid","error_code":"E1"}}'));
  Assert.AreEqual(C_MAIL_FAILED, LOutcome.Status);
  Assert.AreEqual('HTTP 400 E1 Key *** is not valid', LOutcome.ErrorText);
end;

procedure TBookingMailerTests.SendBody_PostsTheGivenBody;
var
  LOutcome: TMailOutcome;
  LPosted: string;
begin
  LPosted  := '';
  LOutcome := TBookingMailer.SendBody('{"to":["a@test.invalid"]}', C_TEST_KEY, '',
    procedure
    begin
      // Bağlantı kuruldu
    end,
    function: Boolean
    begin
      Result := True;
    end,
    function(const ABody: string; out AAnswer: string): Integer
    begin
      LPosted := ABody;
      AAnswer := '{"data":{"succeeded":1,"failed":0,"failures":[]}}';
      Result  := 200;
    end);
  Assert.AreEqual('{"to":["a@test.invalid"]}', LPosted);
  Assert.AreEqual(C_MAIL_SENT, LOutcome.Status);
end;

/// Deneme modunda gönderilen gövdeyi yakalar
function PostedInTestMode(const ASend: TFunc<TMailProbe, TMailGate, TMailPost, TMailOutcome>): string;
var
  LPosted: string;
begin
  LPosted := '';
  ASend(
    procedure
    begin
      // Bağlantı kuruldu
    end,
    function: Boolean
    begin
      Result := True;
    end,
    function(const ABody: string; out AAnswer: string): Integer
    begin
      LPosted := ABody;
      AAnswer := '{"data":{"succeeded":1,"failed":0,"failures":[]}}';
      Result  := 200;
    end);
  Result := LPosted;
end;

/// Otelin adresi gövdenin hiçbir yerinde kalmaz.
procedure TBookingMailerTests.Send_TestAddressReplacesTheHotel;
var
  LBody: TJSONValue;
  LPosted: string;
begin
  LPosted := PostedInTestMode(
    function(AProbe: TMailProbe; AGate: TMailGate; APost: TMailPost): TMailOutcome
    begin
      Result := TBookingMailer.Send(TestMail(1), C_TEST_KEY, C_TEST_SENDER, ' tester@test.invalid ', AProbe, AGate,
        APost);
    end);
  Assert.IsFalse(LPosted.Contains('a@test.invalid'));
  Assert.IsFalse(LPosted.Contains('b@test.invalid'));
  LBody := TJSONObject.ParseJSONValue(LPosted);
  try
    Assert.AreEqual<Integer>(1, LBody.GetValue<TJSONArray>('to').Count);
    Assert.AreEqual<string>('tester@test.invalid', LBody.GetValue<TJSONArray>('to').Items[0].Value);
    Assert.AreEqual<string>('[TEST] Yeni Rezervasyon Bildirimi', LBody.GetValue<string>('subject'));
    Assert.AreEqual<string>('1234567', LBody.GetValue<string>('template_id'));
    Assert.AreEqual<string>('3', LBody.GetValue<string>('template_data.NewCount'));
  finally
    LBody.Free;
  end;
end;

procedure TBookingMailerTests.SendBody_TestAddressRemovesEveryRecipient;
var
  LPosted: string;
begin
  LPosted := PostedInTestMode(
    function(AProbe: TMailProbe; AGate: TMailGate; APost: TMailPost): TMailOutcome
    begin
      Result := TBookingMailer.SendBody('{"to":["a@test.invalid"],"cc":["c@test.invalid"],"bcc":["d@test.invalid"],'
        + '"text_body":"x"}', C_TEST_KEY, 'tester@test.invalid', AProbe, AGate, APost);
    end);
  Assert.AreEqual<string>('{"text_body":"x","to":["tester@test.invalid"],"subject":"[TEST] "}', LPosted);
end;

procedure TBookingMailerTests.WriteResult_TriesAgain(AFailures: Integer; AIsWritten: Boolean; ATries: Integer;
  AIsRaised: Boolean);
var
  LIsRaised: Boolean;
  LTries: Integer;
  LWaits: Integer;
begin
  LIsRaised := False;
  LTries    := 0;
  LWaits    := 0;
  try
    TBookingMailer.WriteResult(
      procedure(ATry: Integer)
      begin
        Inc(LTries);
        if ATry < AFailures then
          raise EInvalidOpException.Create('deadlock');
      end,
      procedure(ATry: Integer)
      begin
        Inc(LWaits);
      end,
      function(AError: Exception): Boolean
      begin
        Result := AIsWritten;
      end);
  except
    on EInvalidOpException do
      LIsRaised := True;
  end;
  Assert.AreEqual(ATries, LTries);
  Assert.AreEqual(ATries - 1, LWaits);
  Assert.AreEqual(AIsRaised, LIsRaised);
end;

initialization
  TDUnitX.RegisterTestFixture(TBookingMailerTests);

end.
