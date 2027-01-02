unit TestJsonHelper;

interface

uses
  DUnitX.TestFramework;

type
  /// uJsonHelper (istemci): sunucu yanıtlarından alan okuma.
  [TestFixture]
  TJsonHelperTests = class
  public
    [Test]
    procedure Find_IsCaseInsensitive;
    [Test]
    procedure MissingOrNull_GivesDefault;
    [Test]
    procedure NoObject_GivesDefault;
    [Test]
    procedure Int_InvalidText_GivesDefault;
    [Test]
    procedure Bool_ReadsTrueOnly;
  end;

implementation

uses
  System.JSON,
  uJsonHelper;

function Parse(const AJson: string): TJSONObject;
begin
  Result := TJSONObject.ParseJSONValue(AJson) as TJSONObject;
end;

procedure TJsonHelperTests.Find_IsCaseInsensitive;
var
  LJson: TJSONObject;
begin
  LJson := Parse('{"HotelID":42,"HotelName":"Lara Beach"}');
  try
    Assert.AreEqual<Integer>(42, TJsonHelper.Int(LJson, 'hotelid'));
    Assert.AreEqual<string>('Lara Beach', TJsonHelper.Str(LJson, 'HOTELNAME'));
  finally
    LJson.Free;
  end;
end;

procedure TJsonHelperTests.MissingOrNull_GivesDefault;
var
  LJson: TJSONObject;
begin
  LJson := Parse('{"RoomID":null}');
  try
    Assert.AreEqual<string>('', TJsonHelper.Str(LJson, 'RoomID'));
    Assert.AreEqual<Integer>(-1, TJsonHelper.Int(LJson, 'RoomID', -1));
    Assert.AreEqual<Integer>(0, TJsonHelper.Int(LJson, 'Missing'));
    Assert.IsNull(TJsonHelper.Find(LJson, 'Missing'));
  finally
    LJson.Free;
  end;
end;

// Boş listede seçili satır yoktur: Turlar Gezgini'nde sekme değiştirmek bu yüzden hata veriyordu.
procedure TJsonHelperTests.NoObject_GivesDefault;
begin
  Assert.AreEqual<Integer>(0, TJsonHelper.Int(nil, 'TicketSaleID'));
  Assert.AreEqual<string>('', TJsonHelper.Str(nil, 'Name'));
  Assert.IsFalse(TJsonHelper.Bool(nil, 'A'));
end;

procedure TJsonHelperTests.Int_InvalidText_GivesDefault;
var
  LJson: TJSONObject;
begin
  LJson := Parse('{"Adult":"two"}');
  try
    Assert.AreEqual<Integer>(7, TJsonHelper.Int(LJson, 'Adult', 7));
  finally
    LJson.Free;
  end;
end;

procedure TJsonHelperTests.Bool_ReadsTrueOnly;
var
  LJson: TJSONObject;
begin
  LJson := Parse('{"A":true,"B":false,"C":1,"D":"TRUE"}');
  try
    Assert.IsTrue(TJsonHelper.Bool(LJson, 'A'));
    Assert.IsFalse(TJsonHelper.Bool(LJson, 'B'));
    Assert.IsFalse(TJsonHelper.Bool(LJson, 'C'));
    Assert.IsTrue(TJsonHelper.Bool(LJson, 'D'));
    Assert.IsFalse(TJsonHelper.Bool(LJson, 'Missing'));
  finally
    LJson.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TJsonHelperTests);

end.
