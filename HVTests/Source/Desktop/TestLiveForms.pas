unit TestLiveForms;

interface

uses
  DUnitX.TestFramework;

type
  /// uLiveForms: serbest kalan formun numarası geçersizdir ve yeniden kullanılmaz.
  [TestFixture]
  TLiveFormsTests = class
  public
    [Test]
    procedure Ticket_IsLiveUntilFormIsFreed;
    [Test]
    procedure Ticket_StaysTheSameForAForm;
    [Test]
    procedure Ticket_IsNotReused;
    [Test]
    procedure UnknownTicket_IsNotLive;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  uLiveForms;

procedure TLiveFormsTests.Ticket_IsLiveUntilFormIsFreed;
var
  LForm: TComponent;
  LTicket: Integer;
begin
  LForm := TComponent.Create(nil);
  try
    LTicket := TLiveForms.Ticket(LForm);
    Assert.IsTrue(TLiveForms.IsLive(LTicket));
  finally
    LForm.Free;
  end;
  Assert.IsFalse(TLiveForms.IsLive(LTicket));
end;

procedure TLiveFormsTests.Ticket_StaysTheSameForAForm;
var
  LForm: TComponent;
begin
  LForm := TComponent.Create(nil);
  try
    Assert.AreEqual<Integer>(TLiveForms.Ticket(LForm), TLiveForms.Ticket(LForm));
  finally
    LForm.Free;
  end;
end;

// Yeni form eskisinin adresine yerleşse de eski numara geçerli olmaz.
procedure TLiveFormsTests.Ticket_IsNotReused;
var
  LForm: TComponent;
  LOld: Integer;
begin
  LForm := TComponent.Create(nil);
  try
    LOld := TLiveForms.Ticket(LForm);
  finally
    FreeAndNil(LForm);
  end;
  LForm := TComponent.Create(nil);
  try
    Assert.AreNotEqual<Integer>(LOld, TLiveForms.Ticket(LForm));
    Assert.IsFalse(TLiveForms.IsLive(LOld));
  finally
    LForm.Free;
  end;
end;

procedure TLiveFormsTests.UnknownTicket_IsNotLive;
begin
  Assert.IsFalse(TLiveForms.IsLive(0));
end;

initialization
  TDUnitX.RegisterTestFixture(TLiveFormsTests);

end.
