unit TestListLayouts;

interface

uses
  DUnitX.TestFramework;

type
  /// İ7: liste sütun düzeni (gizli sütunlar) kullanıcı ve liste anahtarına göre ayrı saklanır.
  [TestFixture]
  TListLayoutsTests = class
  public
    [Test]
    procedure WriteThenRead_KeepsUsersAndKeysApart;
    [Test]
    procedure EmptyFields_RemovesEntry;
    [Test]
    procedure BrokenJson_StartsOver;
  end;

implementation

uses
  System.SysUtils,
  uListLayouts;

const
  C_KEY_A  = '10461.hotels.0';
  C_KEY_B  = '10461.hotels.2';
  C_USER_A = 'Unal';
  C_USER_B = 'other';

procedure TListLayoutsTests.WriteThenRead_KeepsUsersAndKeysApart;
var
  LJson: string;
  LFields: TArray<string>;
begin
  LJson := TListLayouts.WriteHidden('', C_USER_A, C_KEY_A, ['Code', 'Status']);
  LJson := TListLayouts.WriteHidden(LJson, C_USER_B, C_KEY_A, ['NameUser']);
  LJson := TListLayouts.WriteHidden(LJson, C_USER_A, C_KEY_B, ['Order']);
  // Kullanıcı adı büyük/küçük harfe duyarsız eşleşir.
  LFields := TListLayouts.ReadHidden(LJson, 'UNAL', C_KEY_A);
  Assert.AreEqual<Integer>(2, Integer(Length(LFields)));
  Assert.AreEqual('Code', LFields[0]);
  Assert.AreEqual('Status', LFields[1]);
  LFields := TListLayouts.ReadHidden(LJson, C_USER_B, C_KEY_A);
  Assert.AreEqual<Integer>(1, Integer(Length(LFields)));
  Assert.AreEqual('NameUser', LFields[0]);
  LFields := TListLayouts.ReadHidden(LJson, C_USER_A, C_KEY_B);
  Assert.AreEqual<Integer>(1, Integer(Length(LFields)));
  Assert.AreEqual<Integer>(0, Integer(Length(TListLayouts.ReadHidden(LJson, C_USER_B, C_KEY_B))));
end;

procedure TListLayoutsTests.EmptyFields_RemovesEntry;
var
  LJson: string;
begin
  LJson := TListLayouts.WriteHidden('', C_USER_A, C_KEY_A, ['Code']);
  LJson := TListLayouts.WriteHidden(LJson, C_USER_A, C_KEY_A, []);
  Assert.AreEqual<Integer>(0, Integer(Length(TListLayouts.ReadHidden(LJson, C_USER_A, C_KEY_A))));
  Assert.IsFalse(LJson.Contains(C_KEY_A), LJson);
end;

procedure TListLayoutsTests.BrokenJson_StartsOver;
var
  LJson: string;
begin
  Assert.AreEqual<Integer>(0, Integer(Length(TListLayouts.ReadHidden('{broken', C_USER_A, C_KEY_A))));
  LJson := TListLayouts.WriteHidden('[1,2]', C_USER_A, C_KEY_A, ['Code']);
  Assert.AreEqual<Integer>(1, Integer(Length(TListLayouts.ReadHidden(LJson, C_USER_A, C_KEY_A))));
end;

initialization
  TDUnitX.RegisterTestFixture(TListLayoutsTests);

end.
