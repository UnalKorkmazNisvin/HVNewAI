unit TestEntityListJson;

interface

uses
  DUnitX.TestFramework;

type
  /// uEntityRepository.DataSetToListJson: liste yanıtı ({"items":[...],"total":n}) ve sayfalı yordamların
  /// TotalCount kolonunun ayrılması. Veritabanı gerekmez (TFDMemTable).
  [TestFixture]
  TEntityListJsonTests = class
  public
    [Test]
    procedure WithoutTotalCount_TotalIsRowCount;
    [Test]
    procedure WithTotalCount_ColumnIsRemovedAndBecomesTotal;
    [Test]
    procedure EmptyResult_ProducesEmptyItems;
    /// Ö4 (Sql\076): UTC kayıt anları "Z" ekiyle, yerel tarih-saatler eksiz gider.
    [Test]
    procedure UtcFields_GetZSuffix_LocalTimesDoNot;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Data.DB,
  FireDAC.Stan.Intf,
  FireDAC.Comp.Client,
  uEntityRepository;

function NewTable(AWithTotal: Boolean): TFDMemTable;
begin
  Result := TFDMemTable.Create(nil);
  try
    Result.FieldDefs.Add('HotelID', ftInteger);
    Result.FieldDefs.Add('NameEN', ftWideString, 50);
    if AWithTotal then
      Result.FieldDefs.Add('TotalCount', ftInteger);
    Result.CreateDataSet;
  except
    Result.Free;
    raise;
  end;
end;

procedure AddRow(ATable: TFDMemTable; AId: Integer; const AName: string; ATotal: Integer);
begin
  ATable.Append;
  ATable.FieldByName('HotelID').AsInteger := AId;
  ATable.FieldByName('NameEN').AsString   := AName;
  if ATable.FindField('TotalCount') <> nil then
    ATable.FieldByName('TotalCount').AsInteger := ATotal;
  ATable.Post;
end;

function ParseObject(const AText: string): TJSONObject;
var
  LValue: TJSONValue;
begin
  LValue := TJSONObject.ParseJSONValue(AText);
  if not (LValue is TJSONObject) then
  begin
    LValue.Free;
    raise Exception.Create('Not a JSON object: ' + AText);
  end;
  Result := TJSONObject(LValue);
end;

procedure TEntityListJsonTests.WithoutTotalCount_TotalIsRowCount;
var
  LJson: TJSONObject;
  LTable: TFDMemTable;
begin
  LTable := NewTable(False);
  try
    AddRow(LTable, 1, 'Alpha', 0);
    AddRow(LTable, 2, 'Beta', 0);
    LTable.First;
    LJson := ParseObject(TEntityRepository.DataSetToListJson(LTable));
    try
      Assert.AreEqual(2, LJson.GetValue<TJSONArray>('items').Count);
      Assert.AreEqual(2, LJson.GetValue<Integer>('total'));
      Assert.AreEqual('Beta', LJson.GetValue<TJSONArray>('items').Items[1].GetValue<string>('NameEN'));
    finally
      LJson.Free;
    end;
  finally
    LTable.Free;
  end;
end;

procedure TEntityListJsonTests.WithTotalCount_ColumnIsRemovedAndBecomesTotal;
var
  LItem: TJSONObject;
  LJson: TJSONObject;
  LTable: TFDMemTable;
begin
  LTable := NewTable(True);
  try
    // Sayfa 2 / sayfa boyu 2: 57 kayıttan ikisi.
    AddRow(LTable, 3, 'Gamma', 57);
    AddRow(LTable, 4, 'Delta', 57);
    LTable.First;
    LJson := ParseObject(TEntityRepository.DataSetToListJson(LTable));
    try
      Assert.AreEqual(2, LJson.GetValue<TJSONArray>('items').Count);
      Assert.AreEqual(57, LJson.GetValue<Integer>('total'));
      LItem := LJson.GetValue<TJSONArray>('items').Items[0] as TJSONObject;
      Assert.IsNull(LItem.Values['TotalCount']);
      Assert.AreEqual(3, LItem.GetValue<Integer>('HotelID'));
    finally
      LJson.Free;
    end;
  finally
    LTable.Free;
  end;
end;

procedure TEntityListJsonTests.EmptyResult_ProducesEmptyItems;
var
  LTable: TFDMemTable;
begin
  LTable := NewTable(True);
  try
    Assert.AreEqual('{"items":[],"total":0}', TEntityRepository.DataSetToListJson(LTable));
  finally
    LTable.Free;
  end;
end;

procedure TEntityListJsonTests.UtcFields_GetZSuffix_LocalTimesDoNot;
var
  LItem: TJSONObject;
  LJson: TJSONObject;
  LTable: TFDMemTable;
begin
  LTable := TFDMemTable.Create(nil);
  try
    LTable.FieldDefs.Add('CreatedAt', ftDateTime);
    LTable.FieldDefs.Add('StartAt', ftDateTime);
    LTable.CreateDataSet;
    LTable.Append;
    LTable.FieldByName('CreatedAt').AsDateTime := EncodeDate(2026, 12, 15) + EncodeTime(10, 30, 0, 0);
    LTable.FieldByName('StartAt').AsDateTime   := EncodeDate(2026, 12, 15) + EncodeTime(13, 30, 0, 0);
    LTable.Post;
    LTable.First;
    LJson := ParseObject(TEntityRepository.DataSetToListJson(LTable));
    try
      LItem := LJson.GetValue<TJSONArray>('items').Items[0] as TJSONObject;
      Assert.AreEqual('2026-12-15T10:30:00Z', LItem.GetValue<string>('CreatedAt'));
      Assert.AreEqual('2026-12-15T13:30:00', LItem.GetValue<string>('StartAt'));
    finally
      LJson.Free;
    end;
  finally
    LTable.Free;
  end;
  Assert.IsTrue(TEntityRepository.IsUtcField('updatedat'));
  Assert.IsTrue(TEntityRepository.IsUtcField('ChangedAt'));
  Assert.IsTrue(TEntityRepository.IsUtcField('OptionUntil'));
  Assert.IsFalse(TEntityRepository.IsUtcField('DueAt'));
end;

initialization
  TDUnitX.RegisterTestFixture(TEntityListJsonTests);

end.
