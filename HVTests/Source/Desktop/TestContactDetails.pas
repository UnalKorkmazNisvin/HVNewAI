unit TestContactDetails;

interface

uses
  Vcl.Forms,
  DUnitX.TestFramework,
  fContactDetails;

type
  /// İletişim detayları formunun [Commons] JSON'ını okuyup yazması. Form görünmeyen bir pencereye gömülür; oturum
  /// açılmadığı için sunucuya istek gitmez.
  [TestFixture]
  TContactDetailsTests = class
  strict private
    FForm: TfrmContactDetails;
    FHost: TForm;
    function EmailOf(const AJson: string; const AKey: string): string;
    procedure Load(const AEmail: string);
    function Save: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// Eski kayıtta e-fatura adresi yalnızca 'einvoice' anahtarındadır: gösterilir ve kayıtta silinmez.
    [Test]
    procedure EInvoice_OldKeyOnly_IsShownAndKept;
    [Test]
    procedure EInvoice_KeysDiffer_OldKeyIsNotTouched;
    [Test]
    procedure EInvoice_Changed_UpdatesBothKeys;
    [Test]
    procedure EInvoice_Cleared_ClearsBothKeys;
    [Test]
    procedure EInvoice_NoOldKey_IsNotAdded;
    [Test]
    procedure Reservation_IsWrittenToItsKey;
  end;

implementation

uses
  System.SysUtils,
  uAppContext;

const
  C_JSON          = '{"commonaddress":{"email":%s},"contactnames":[]}';
  C_GROUP_EMAIL   = 'email';
  C_KEY_NEW       = 'eInvoice';
  C_KEY_OLD       = 'einvoice';
  C_KEY_BOOKING   = 'reservation';
  C_ADDRESS_OLD   = 'old@hotel.test';
  C_ADDRESS_NEW   = 'new@hotel.test';
  C_ADDRESS_TYPED = 'typed@hotel.test';
  C_EMAIL_OLD     = '{"eInvoice":"","einvoice":"old@hotel.test"}';
  C_EMAIL_BOTH    = '{"eInvoice":"new@hotel.test","einvoice":"old@hotel.test"}';
  C_EMAIL_NEW     = '{"eInvoice":"new@hotel.test"}';

procedure TContactDetailsTests.Setup;
begin
  TAppContext.Initialize;
  FHost := TForm.CreateNew(nil);
  FForm := TfrmContactDetails.CreateEmbedded(FHost, nil);
end;

procedure TContactDetailsTests.TearDown;
begin
  // FForm'un sahibi FHost'tur.
  FreeAndNil(FHost);
  FForm := nil;
  TAppContext.Finalize;
end;

procedure TContactDetailsTests.Load(const AEmail: string);
begin
  FForm.LoadJson(Format(C_JSON, [AEmail]), nil, nil);
end;

function TContactDetailsTests.Save: string;
begin
  Assert.IsTrue(FForm.TryGetJson(Result));
end;

function TContactDetailsTests.EmailOf(const AJson: string; const AKey: string): string;
begin
  Assert.IsTrue(TfrmContactDetails.TryAddressValue(AJson, C_GROUP_EMAIL, AKey, Result), AKey + ' is missing');
end;

procedure TContactDetailsTests.EInvoice_OldKeyOnly_IsShownAndKept;
var
  LJson: string;
begin
  Load(C_EMAIL_OLD);
  Assert.AreEqual(C_ADDRESS_OLD, FForm.edtEInvoiceEmail.Text);
  LJson := Save;
  Assert.AreEqual(C_ADDRESS_OLD, EmailOf(LJson, C_KEY_NEW));
  Assert.AreEqual(C_ADDRESS_OLD, EmailOf(LJson, C_KEY_OLD));
end;

procedure TContactDetailsTests.EInvoice_KeysDiffer_OldKeyIsNotTouched;
var
  LJson: string;
begin
  Load(C_EMAIL_BOTH);
  Assert.AreEqual(C_ADDRESS_NEW, FForm.edtEInvoiceEmail.Text);
  LJson := Save;
  Assert.AreEqual(C_ADDRESS_NEW, EmailOf(LJson, C_KEY_NEW));
  Assert.AreEqual(C_ADDRESS_OLD, EmailOf(LJson, C_KEY_OLD));
end;

procedure TContactDetailsTests.EInvoice_Changed_UpdatesBothKeys;
var
  LJson: string;
begin
  Load(C_EMAIL_BOTH);
  FForm.edtEInvoiceEmail.Text := C_ADDRESS_TYPED;
  LJson := Save;
  Assert.AreEqual(C_ADDRESS_TYPED, EmailOf(LJson, C_KEY_NEW));
  Assert.AreEqual(C_ADDRESS_TYPED, EmailOf(LJson, C_KEY_OLD));
end;

procedure TContactDetailsTests.EInvoice_Cleared_ClearsBothKeys;
var
  LJson: string;
begin
  Load(C_EMAIL_OLD);
  FForm.edtEInvoiceEmail.Text := '';
  LJson := Save;
  Assert.AreEqual('', EmailOf(LJson, C_KEY_NEW));
  Assert.AreEqual('', EmailOf(LJson, C_KEY_OLD));
end;

procedure TContactDetailsTests.EInvoice_NoOldKey_IsNotAdded;
var
  LJson: string;
  LValue: string;
begin
  Load(C_EMAIL_NEW);
  LJson := Save;
  Assert.AreEqual(C_ADDRESS_NEW, EmailOf(LJson, C_KEY_NEW));
  Assert.IsFalse(TfrmContactDetails.TryAddressValue(LJson, C_GROUP_EMAIL, C_KEY_OLD, LValue));
end;

procedure TContactDetailsTests.Reservation_IsWrittenToItsKey;
begin
  Load(C_EMAIL_NEW);
  FForm.edtReservationEmail.Text := C_ADDRESS_TYPED;
  Assert.AreEqual(C_ADDRESS_TYPED, EmailOf(Save, C_KEY_BOOKING));
end;

initialization
  TDUnitX.RegisterTestFixture(TContactDetailsTests);

end.
