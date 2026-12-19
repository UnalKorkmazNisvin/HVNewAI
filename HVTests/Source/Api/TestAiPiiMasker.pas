unit TestAiPiiMasker;

interface

uses
  DUnitX.TestFramework;

type
  /// uAiPiiMasker (İ13): kişisel verinin yapay zekâ modeline gitmeden maskelenmesi ve yanıtta geri açılması.
  /// Test verileri gerçek kişilere ait değildir (10000000146 bilinen geçerli test T.C. kimlik numarası,
  /// TR33 0006 1005 1978 6457 8413 26 IBAN örneği, 4111 1111 1111 1111 test kartı).
  [TestFixture]
  TAiPiiMaskerTests = class
  public
    [Test]
    procedure EmailAndPhones_AreMasked;
    [Test]
    procedure IbanCardAndTckn_AreMasked;
    [Test]
    procedure Passport_IsMaskedOnlyAfterKeyword;
    [Test]
    procedure BusinessNumbers_AreNotMasked;
    [Test]
    procedure InvalidChecksums_AreNotMasked;
    [Test]
    procedure SameValue_GetsSameToken_AndUnmaskRestores;
    [Test]
    procedure Json_SensitiveFieldsMaskedByName_OthersByPattern;
    [Test]
    procedure Json_InvalidText_IsMaskedAsText;
    [Test]
    [TestCase('Valid', '10000000146,True')]
    [TestCase('BadChecksum', '12345678901,False')]
    [TestCase('LeadingZero', '01234567890,False')]
    procedure Tckn_Checksum(const AValue: string; AExpected: Boolean);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  uAiPiiMasker;

procedure TAiPiiMaskerTests.EmailAndPhones_AreMasked;
var
  LMasker: TAiPiiMasker;
begin
  LMasker := TAiPiiMasker.Create;
  try
    Assert.AreEqual('E-posta [EMAIL_1], telefon [PHONE_1], yedek [PHONE_2].',
      LMasker.Mask('E-posta ali.veli@example.com, telefon +90 532 123 45 67, yedek 0532 123 45 67.'));
  finally
    LMasker.Free;
  end;
end;

procedure TAiPiiMaskerTests.IbanCardAndTckn_AreMasked;
var
  LMasker: TAiPiiMasker;
begin
  LMasker := TAiPiiMasker.Create;
  try
    Assert.AreEqual('IBAN [IBAN_1], kart [CARD_1], TCKN [ID_1].',
      LMasker.Mask('IBAN TR33 0006 1005 1978 6457 8413 26, kart 4111 1111 1111 1111, TCKN 10000000146.'));
  finally
    LMasker.Free;
  end;
end;

procedure TAiPiiMaskerTests.Passport_IsMaskedOnlyAfterKeyword;
var
  LMasker: TAiPiiMasker;
begin
  LMasker := TAiPiiMasker.Create;
  try
    Assert.AreEqual('Pasaport no: [PASSPORT_1], passport number [PASSPORT_2]; passport numbers; kod U12345678.',
      LMasker.Mask('Pasaport no: U12345678, passport number AB1234567; passport numbers; kod U12345678.'));
  finally
    LMasker.Free;
  end;
end;

procedure TAiPiiMaskerTests.BusinessNumbers_AreNotMasked;
const
  C_TEXT = 'Giriş 2026-12-19, otel 12345, kod 12345678901, tutar 1500.50 EUR, oda 101, saat 08:30.';
var
  LMasker: TAiPiiMasker;
begin
  LMasker := TAiPiiMasker.Create;
  try
    Assert.AreEqual(C_TEXT, LMasker.Mask(C_TEXT));
    Assert.AreEqual(0, LMasker.Count);
  finally
    LMasker.Free;
  end;
end;

procedure TAiPiiMaskerTests.InvalidChecksums_AreNotMasked;
const
  C_TEXT = 'Kart 4111 1111 1111 1112, IBAN TR330006100519786457841327.';
var
  LMasker: TAiPiiMasker;
begin
  LMasker := TAiPiiMasker.Create;
  try
    Assert.AreEqual(C_TEXT, LMasker.Mask(C_TEXT));
  finally
    LMasker.Free;
  end;
end;

procedure TAiPiiMaskerTests.SameValue_GetsSameToken_AndUnmaskRestores;
const
  C_TEXT = 'ali.veli@example.com ve yine ali.veli@example.com, +90 532 123 45 67';
var
  LMasked: string;
  LMasker: TAiPiiMasker;
begin
  LMasker := TAiPiiMasker.Create;
  try
    LMasked := LMasker.Mask(C_TEXT);
    Assert.AreEqual('[EMAIL_1] ve yine [EMAIL_1], [PHONE_1]', LMasked);
    Assert.AreEqual(2, LMasker.Count);
    Assert.AreEqual(C_TEXT, LMasker.Unmask(LMasked));
    Assert.AreEqual('Yanıt: ali.veli@example.com', LMasker.Unmask('Yanıt: [EMAIL_1]'));
    Assert.AreEqual('[EMAIL_9] bilinmiyor', LMasker.Unmask('[EMAIL_9] bilinmiyor'));
  finally
    LMasker.Free;
  end;
end;

procedure TAiPiiMaskerTests.Json_SensitiveFieldsMaskedByName_OthersByPattern;
var
  LMasker: TAiPiiMasker;
  LResult: TJSONValue;
  LRow: TJSONObject;
begin
  LMasker := TAiPiiMasker.Create;
  try
    LResult := TJSONObject.ParseJSONValue(LMasker.MaskJson(
      '{"rows":[{"HotelID":7,"HotelName":"Lara Beach","GuestName":"Ali Veli","Email":"ali@example.com",' +
      '"Notes":"Arayın: 0532 123 45 67","PostalAddress":"Lara Mah. 1","Status":1}],"total_count":1}'));
    try
      LRow := TJSONObject(TJSONObject(LResult).GetValue<TJSONArray>('rows').Items[0]);
      Assert.AreEqual(7, LRow.GetValue<Integer>('HotelID'));
      Assert.AreEqual('Lara Beach', LRow.GetValue<string>('HotelName'));
      Assert.AreEqual('[NAME_1]', LRow.GetValue<string>('GuestName'));
      Assert.AreEqual('[EMAIL_1]', LRow.GetValue<string>('Email'));
      Assert.AreEqual('Arayın: [PHONE_1]', LRow.GetValue<string>('Notes'));
      Assert.AreEqual('[ADDRESS_1]', LRow.GetValue<string>('PostalAddress'));
      Assert.AreEqual(1, TJSONObject(LResult).GetValue<Integer>('total_count'));
    finally
      LResult.Free;
    end;
    Assert.AreEqual('Ali Veli', LMasker.Unmask('[NAME_1]'));
  finally
    LMasker.Free;
  end;
end;

procedure TAiPiiMaskerTests.Json_InvalidText_IsMaskedAsText;
var
  LMasker: TAiPiiMasker;
begin
  LMasker := TAiPiiMasker.Create;
  try
    Assert.AreEqual('Name is too long: [EMAIL_1]', LMasker.MaskJson('Name is too long: ali@example.com'));
  finally
    LMasker.Free;
  end;
end;

procedure TAiPiiMaskerTests.Tckn_Checksum(const AValue: string; AExpected: Boolean);
begin
  Assert.AreEqual<Boolean>(AExpected, TAiPiiMasker.IsValidTckn(AValue));
end;

initialization
  TDUnitX.RegisterTestFixture(TAiPiiMaskerTests);

end.
