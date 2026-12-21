unit TestMobileIcons;

interface

uses
  DUnitX.TestFramework;

type
  /// uMobileIcons (mobil istemci): kayıt ikonlarının PNG paketi ve ikon alanının kayıt formundaki yeri.
  [TestFixture]
  TMobileIconTests = class
  public
    [Test]
    procedure Pack_ReadsNamesAndPngs;
    [Test]
    procedure Pack_RejectsUnknownOrCorruptData;
    [Test]
    procedure Filter_ByNameSpacedNameAndNumber_SkipsNoIcon;
    [Test]
    procedure Filter_MaxLimitsResultButCountsAll;
    [Test]
    procedure RecordForm_IconIDIsIconField_SavedAsNumber;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  uMobileCatalog,
  uMobileRecordForm,
  uMobileIcons;

const
  C_MAGIC   = $50495648;
  C_VERSION = 1;
  C_SIZE    = 96;
  C_NAMES: array[0..4] of string = ('3d_glasses', 'add', 'address_book', 'airplane', 'air_tube_carrier');
  C_META_JSON =
    '{"entity":"commons","key":"CommonID","save":{"procedure":"CrudCommons","parameters":[' +
    '{"name":"CommonID","type":"int","maxLength":4,"role":"key"},' +
    '{"name":"NameEN","type":"nvarchar","maxLength":200,"role":"field"},' +
    '{"name":"IconID","type":"int","maxLength":4,"role":"field"},' +
    '{"name":"Status","type":"tinyint","maxLength":1,"role":"field"}]}}';

procedure AddUInt32(var AData: TBytes; AValue: Cardinal);
var
  LPos: Integer;
begin
  LPos := Length(AData);
  SetLength(AData, LPos + 4);
  AData[LPos]     := Byte(AValue);
  AData[LPos + 1] := Byte(AValue shr 8);
  AData[LPos + 2] := Byte(AValue shr 16);
  AData[LPos + 3] := Byte(AValue shr 24);
end;

procedure AddUInt16(var AData: TBytes; AValue: Word);
var
  LPos: Integer;
begin
  LPos := Length(AData);
  SetLength(AData, LPos + 2);
  AData[LPos]     := Byte(AValue);
  AData[LPos + 1] := Byte(AValue shr 8);
end;

// Sahte paket: her ikonun "PNG"si sıra numarası kadar tekrar eden tek bayttır (ikon 0'ın PNG'si yok).
function SamplePack: TBytes;
var
  LIndex: Integer;
  LName: TBytes;
  LPng: TBytes;
begin
  Result := nil;
  AddUInt32(Result, C_MAGIC);
  AddUInt32(Result, C_VERSION);
  AddUInt32(Result, Length(C_NAMES));
  AddUInt32(Result, C_SIZE);
  for LIndex := 0 to High(C_NAMES) do
  begin
    LName := TEncoding.UTF8.GetBytes(C_NAMES[LIndex]);
    AddUInt16(Result, Length(LName));
    Result := Result + LName;
    SetLength(LPng, LIndex);
    if LIndex > 0 then
      FillChar(LPng[0], LIndex, Byte(LIndex));
    AddUInt32(Result, Length(LPng));
    Result := Result + LPng;
  end;
end;

procedure TMobileIconTests.Pack_ReadsNamesAndPngs;
var
  LPack: TMobileIconPack;
  LPng: TBytes;
begin
  LPack := TMobileIconPack.Create;
  try
    LPack.LoadFromBytes(SamplePack);
    Assert.IsTrue(LPack.Loaded);
    Assert.AreEqual<Integer>(5, LPack.Count);
    Assert.AreEqual<Integer>(C_SIZE, LPack.IconSize);
    Assert.AreEqual<string>('address_book', LPack.NameOf(2));
    Assert.AreEqual<string>('air tube carrier', LPack.TitleOf(4));
    Assert.AreEqual<string>('', LPack.NameOf(C_NO_ICON), 'Icon 0 means no icon');
    Assert.IsFalse(LPack.IsValid(5));
    LPng := LPack.PngBytes(3);
    Assert.AreEqual<Integer>(3, Length(LPng));
    Assert.AreEqual<Integer>(3, LPng[2]);
    Assert.AreEqual<Integer>(0, Length(LPack.PngBytes(99)));
  finally
    LPack.Free;
  end;
end;

procedure TMobileIconTests.Pack_RejectsUnknownOrCorruptData;
var
  LData: TBytes;
  LPack: TMobileIconPack;
begin
  LPack := TMobileIconPack.Create;
  try
    LData := SamplePack;
    LData[0] := 0;
    Assert.WillRaise(
      procedure
      begin
        LPack.LoadFromBytes(LData);
      end, EMobileIconPack);
    LData := Copy(SamplePack, 0, Length(SamplePack) - 2);
    Assert.WillRaise(
      procedure
      begin
        LPack.LoadFromBytes(LData);
      end, EMobileIconPack);
    Assert.IsFalse(LPack.Loaded, 'A failed load leaves the pack empty');
  finally
    LPack.Free;
  end;
end;

procedure TMobileIconTests.Filter_ByNameSpacedNameAndNumber_SkipsNoIcon;
var
  LPack: TMobileIconPack;
  LResult: TArray<Integer>;
  LTotal: Integer;
begin
  LPack := TMobileIconPack.Create;
  try
    LPack.LoadFromBytes(SamplePack);
    LResult := LPack.Filter('', 0, LTotal);
    Assert.AreEqual<Integer>(4, LTotal);
    Assert.AreEqual<Integer>(1, LResult[0], 'Icon 0 is never listed');
    LResult := LPack.Filter('ADD', 0, LTotal);
    Assert.AreEqual<Integer>(2, LTotal);
    LResult := LPack.Filter('tube carrier', 0, LTotal);
    Assert.AreEqual<Integer>(1, LTotal);
    Assert.AreEqual<Integer>(4, LResult[0]);
    LResult := LPack.Filter('3', 0, LTotal);
    Assert.AreEqual<Integer>(1, LTotal);
    Assert.AreEqual<Integer>(3, LResult[0]);
  finally
    LPack.Free;
  end;
end;

procedure TMobileIconTests.Filter_MaxLimitsResultButCountsAll;
var
  LPack: TMobileIconPack;
  LResult: TArray<Integer>;
  LTotal: Integer;
begin
  LPack := TMobileIconPack.Create;
  try
    LPack.LoadFromBytes(SamplePack);
    LResult := LPack.Filter('', 2, LTotal);
    Assert.AreEqual<Integer>(2, Length(LResult));
    Assert.AreEqual<Integer>(4, LTotal);
  finally
    LPack.Free;
  end;
end;

procedure TMobileIconTests.RecordForm_IconIDIsIconField_SavedAsNumber;
var
  LBody: TJSONValue;
  LField: Integer;
  LFields: TArray<TFieldSpec>;
  LIndex: Integer;
  LMeta: TEntityMeta;
  LValues: TArray<string>;
begin
  LMeta   := TMobileRecordForm.ParseMeta(C_META_JSON);
  LFields := TMobileRecordForm.BuildFields(LMeta, Default(TScreenDef), 'EN', nil);
  LIndex  := -1;
  for LField := 0 to High(LFields) do
  begin
    if LFields[LField].Name = 'IconID' then
      LIndex := LField;
  end;
  Assert.IsTrue(LIndex >= 0, 'IconID is shown on the form');
  Assert.IsTrue(LFields[LIndex].Kind = fkIcon);
  LValues := TMobileRecordForm.InitialValues(LFields, nil, nil);
  LValues[0] := 'Bus';
  LValues[LIndex] := '';
  Assert.AreEqual<string>('', TMobileRecordForm.Validate(LFields, LValues));
  LBody := TJSONObject.ParseJSONValue(TMobileRecordForm.BuildSaveBody(LMeta, LFields, LValues, nil, nil, 'EN'));
  try
    Assert.IsTrue(LBody is TJSONObject);
    Assert.AreEqual<Integer>(0, (TJSONObject(LBody).Values['IconID'] as TJSONNumber).AsInt, 'No icon is sent as 0');
  finally
    LBody.Free;
  end;
end;

end.
