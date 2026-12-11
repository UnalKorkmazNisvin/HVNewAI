unit TestLabelSets;

interface

uses
  DUnitX.TestFramework;

type
  /// uLabelSets (istemci): [system].[GetLabelSetList] yanıtından seçim listelerinin kurulması.
  [TestFixture]
  TLabelSetsTests = class
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Load_GroupsRowsBySet_KeepsServerOrder;
    [Test]
    procedure SetName_IsCaseAndSpaceInsensitive;
    [Test]
    procedure Name_FallsBackToEnglish;
    [Test]
    procedure UnknownSetOrItem_GivesDefault;
    [Test]
    procedure RowsWithoutSetName_AreSkipped;
    [Test]
    procedure Fill_IDAt_IndexOfID;
    [Test]
    procedure InvalidResponse_KeepsPreviousSets;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  uLabelSets;

function Item(const ASet: string; ACaptionID: Integer; const AName: string; const AUser: string;
  AOrder: Integer): string;
begin
  Result := Format('{"GroupName":"%s","CaptionID":%d,"CaptionCode":"C%d","CaptionName":"%s",' +
    '"CaptionUser":"%s","CaptionHint":"","Order":%d,"TruvaID":0,"IconID":0,"Level":0}',
    [ASet, ACaptionID, ACaptionID, AName, AUser, AOrder]);
end;

// PaxTypes ve ReservationStatus örnek setleri (numaralar test verisidir, tablodaki kayıtlar değildir).
function SampleJson: string;
begin
  Result := '{"items":[' +
    Item('PaxTypes', 900003, 'Infant', 'Bebek', 3) + ',' +
    Item('PaxTypes', 900001, 'Adult', 'Yetişkin', 1) + ',' +
    Item('ReservationStatus', 900010, 'Option', '', 1) + ',' +
    Item('PaxTypes', 900002, 'Child', 'Çocuk', 2) + ']}';
end;

procedure TLabelSetsTests.Setup;
begin
  TLabelSets.Clear;
end;

procedure TLabelSetsTests.TearDown;
begin
  TLabelSets.Clear;
end;

procedure TLabelSetsTests.Load_GroupsRowsBySet_KeepsServerOrder;
var
  LItems: TArray<TLabelItem>;
begin
  TLabelSets.LoadFromJson(SampleJson);
  Assert.AreEqual<Integer>(2, TLabelSets.SetCount);
  Assert.AreEqual<Integer>(4, TLabelSets.ItemCount);
  LItems := TLabelSets.Items('PaxTypes');
  Assert.AreEqual<Integer>(3, Length(LItems));
  // Sıra sunucunun verdiği sıradır; istemci yeniden sıralamaz.
  Assert.AreEqual<Integer>(900003, LItems[0].CaptionID);
  Assert.AreEqual<Integer>(900001, LItems[1].CaptionID);
  Assert.AreEqual<Integer>(900002, LItems[2].CaptionID);
end;

procedure TLabelSetsTests.SetName_IsCaseAndSpaceInsensitive;
begin
  TLabelSets.LoadFromJson(SampleJson);
  Assert.IsTrue(TLabelSets.Exists(' paxtypes '));
  Assert.AreEqual<Integer>(3, Length(TLabelSets.Items('PAXTYPES')));
end;

procedure TLabelSetsTests.Name_FallsBackToEnglish;
begin
  TLabelSets.LoadFromJson(SampleJson);
  Assert.AreEqual<string>('Yetişkin', TLabelSets.NameOf('PaxTypes', 900001));
  Assert.AreEqual<string>('Option', TLabelSets.NameOf('ReservationStatus', 900010));
end;

procedure TLabelSetsTests.UnknownSetOrItem_GivesDefault;
begin
  TLabelSets.LoadFromJson(SampleJson);
  Assert.AreEqual<Integer>(0, Length(TLabelSets.Items('Unknown')));
  Assert.AreEqual<string>('?', TLabelSets.NameOf('Unknown', 900001, '?'));
  Assert.AreEqual<string>('?', TLabelSets.NameOf('PaxTypes', 1, '?'));
end;

procedure TLabelSetsTests.RowsWithoutSetName_AreSkipped;
begin
  TLabelSets.LoadFromJson('{"items":[' + Item('', 900001, 'Adult', '', 1) + ',' +
    Item('PaxTypes', 900002, 'Child', '', 2) + ']}');
  Assert.AreEqual<Integer>(1, TLabelSets.SetCount);
  Assert.AreEqual<Integer>(1, TLabelSets.ItemCount);
end;

procedure TLabelSetsTests.Fill_IDAt_IndexOfID;
var
  LList: TStringList;
begin
  TLabelSets.LoadFromJson(SampleJson);
  LList := TStringList.Create;
  try
    TLabelSets.Fill(LList, 'PaxTypes');
    Assert.AreEqual<Integer>(3, LList.Count);
    Assert.AreEqual<string>('Bebek', LList[0]);
    Assert.AreEqual<Integer>(900001, TLabelSets.IDAt(LList, 1));
    Assert.AreEqual<Integer>(2, TLabelSets.IndexOfID(LList, 900002));
    Assert.AreEqual<Integer>(-1, TLabelSets.IndexOfID(LList, 1));
    Assert.AreEqual<Integer>(0, TLabelSets.IDAt(LList, 3));
    Assert.AreEqual<Integer>(0, TLabelSets.IDAt(LList, -1));
  finally
    LList.Free;
  end;
end;

procedure TLabelSetsTests.InvalidResponse_KeepsPreviousSets;
begin
  TLabelSets.LoadFromJson(SampleJson);
  Assert.WillRaise(
    procedure
    begin
      TLabelSets.LoadFromJson('{"rows":[]}');
    end, EArgumentException);
  Assert.AreEqual<Integer>(2, TLabelSets.SetCount);
  Assert.AreEqual<Integer>(4, TLabelSets.ItemCount);
end;

initialization
  TDUnitX.RegisterTestFixture(TLabelSetsTests);

end.
