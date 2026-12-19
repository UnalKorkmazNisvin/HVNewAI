unit TestEntityBinding;

interface

uses
  System.JSON,
  Data.DB,
  FireDAC.Stan.Param,
  DUnitX.TestFramework,
  uEntityRepository;

type
  /// uEntityRepository.BindParams ve RowToJson (İ12). Veritabanı gerekmez: parametreler TFDParams ile,
  /// satırlar TFDMemTable ile kurulur.
  ///  - İstemci alanları aynı adlı parametreye (büyük/küçük harfe bakılmadan) gider; eksik ya da null alan NULL.
  ///  - Sunucu değerleri (UserId, UserTerminal, Request, PasswordHash, HashScheme, anahtar) istemcininkini ezer.
  ///  - Kayıt izi / durum kolonları ve FileData istemciden doldurulmaz.
  [TestFixture]
  TEntityBindingTests = class
  strict private
    var
      FData: TJSONObject;
      FParams: TFDParams;
    function AddParam(const AName: string; ADataType: TFieldType; AParamType: TParamType = ptInput): TFDParam;
    procedure Bind(const AJson: string; const AValues: TEntityServerValues; const AKeyParam: string = 'HotelID');
    class function Values: TEntityServerValues; static;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ClientField_FillsParam_CaseInsensitive;
    [Test]
    procedure MissingOrNullField_IsNull;
    [Test]
    procedure ServerValues_OverrideClient;
    [Test]
    procedure UserTerminal_IsTruncated;
    [Test]
    procedure ServerOnlyColumns_AndFileData_AreNull;
    [Test]
    procedure KeyParam_FromServerOnlyWhenUseKey;
    [Test]
    procedure PasswordHash_EmptyIsNull_HashSchemeIsServerValue;
    [Test]
    procedure Numbers_AndBooleans_KeepTheirType;
    [Test]
    procedure DateParam_ParsesIsoText;
    [Test]
    procedure DateParam_InvalidText_Raises;
    [Test]
    procedure OutputParam_IsNotTouched;
    [Test]
    procedure RowToJson_WritesEachTypeAndSkipsField;
  end;

implementation

uses
  System.SysUtils,
  System.Variants,
  System.DateUtils,
  FireDAC.Stan.Intf,
  FireDAC.Comp.Client;

const
  C_USER_ID  = 42;
  C_TERMINAL = 'PC-01';
  C_REQUEST  = 'UPDATE';

{ TEntityBindingTests }

procedure TEntityBindingTests.Setup;
begin
  FParams := TFDParams.Create;
  FData   := nil;
end;

procedure TEntityBindingTests.TearDown;
begin
  FData.Free;
  FParams.Free;
end;

function TEntityBindingTests.AddParam(const AName: string; ADataType: TFieldType; AParamType: TParamType): TFDParam;
begin
  Result := FParams.Add;
  Result.Name      := '@' + AName;
  Result.DataType  := ADataType;
  Result.ParamType := AParamType;
end;

class function TEntityBindingTests.Values: TEntityServerValues;
begin
  Result := Default(TEntityServerValues);
  Result.UsersID  := C_USER_ID;
  Result.Terminal := C_TERMINAL;
  Result.Request  := C_REQUEST;
end;

procedure TEntityBindingTests.Bind(const AJson: string; const AValues: TEntityServerValues; const AKeyParam: string);
var
  LInfo: TEntityInfo;
begin
  FreeAndNil(FData);
  FData := TJSONObject.ParseJSONValue(AJson) as TJSONObject;
  LInfo := Default(TEntityInfo);
  LInfo.Name     := 'hotels';
  LInfo.KeyParam := AKeyParam;
  TEntityRepository.BindParams(FParams, LInfo, FData, AValues);
end;

procedure TEntityBindingTests.ClientField_FillsParam_CaseInsensitive;
begin
  AddParam('NameEN', ftWideString);
  Bind('{"nameen":"Antalya"}', Values);
  Assert.AreEqual('Antalya', FParams.ParamByName('@NameEN').AsString);
end;

procedure TEntityBindingTests.MissingOrNullField_IsNull;
begin
  AddParam('Code', ftWideString);
  AddParam('Note', ftWideString);
  Bind('{"Note":null}', Values);
  Assert.IsTrue(FParams.ParamByName('@Code').IsNull, 'missing');
  Assert.IsTrue(FParams.ParamByName('@Note').IsNull, 'null');
end;

procedure TEntityBindingTests.ServerValues_OverrideClient;
begin
  AddParam('UserId', ftInteger);
  AddParam('UserTerminal', ftWideString);
  AddParam('Request', ftWideString);
  Bind('{"UserId":999,"UserTerminal":"FAKE","Request":"DELETE"}', Values);
  Assert.AreEqual(C_USER_ID, FParams.ParamByName('@UserId').AsInteger);
  Assert.AreEqual(C_TERMINAL, FParams.ParamByName('@UserTerminal').AsString);
  Assert.AreEqual(C_REQUEST, FParams.ParamByName('@Request').AsString);
end;

procedure TEntityBindingTests.UserTerminal_IsTruncated;
var
  LValues: TEntityServerValues;
begin
  AddParam('UserTerminal', ftWideString);
  LValues := Values;
  LValues.Terminal := StringOfChar('T', 100);
  Bind('{}', LValues);
  Assert.AreEqual(60, Length(FParams.ParamByName('@UserTerminal').AsString));
end;

procedure TEntityBindingTests.ServerOnlyColumns_AndFileData_AreNull;
const
  C_NAMES: array[0..4] of string = ('Active', 'CreatedBy', 'UpdatedAt', 'ValidFrom', 'FileData');
var
  LName: string;
begin
  for LName in C_NAMES do
    AddParam(LName, ftWideString);
  Bind('{"Active":1,"CreatedBy":5,"UpdatedAt":"2026-01-01","ValidFrom":"2026-01-01","FileData":"QUJD"}', Values);
  for LName in C_NAMES do
    Assert.IsTrue(FParams.ParamByName('@' + LName).IsNull, LName);
end;

procedure TEntityBindingTests.KeyParam_FromServerOnlyWhenUseKey;
var
  LValues: TEntityServerValues;
begin
  AddParam('HotelID', ftInteger);
  LValues := Values;
  LValues.UseKey   := True;
  LValues.KeyValue := 7;
  Bind('{"HotelID":5}', LValues);
  Assert.AreEqual(7, FParams.ParamByName('@HotelID').AsInteger, 'UseKey');
  LValues.UseKey := False;
  Bind('{"HotelID":5}', LValues);
  Assert.AreEqual(5, FParams.ParamByName('@HotelID').AsInteger, 'list filter');
end;

procedure TEntityBindingTests.PasswordHash_EmptyIsNull_HashSchemeIsServerValue;
var
  LValues: TEntityServerValues;
begin
  AddParam('PasswordHash', ftWideString);
  AddParam('HashScheme', ftInteger);
  Bind('{"PasswordHash":"client","HashScheme":1}', Values);
  Assert.IsTrue(FParams.ParamByName('@PasswordHash').IsNull, 'empty hash');
  Assert.AreEqual(2, FParams.ParamByName('@HashScheme').AsInteger, 'scheme');
  LValues := Values;
  LValues.PasswordHash := 'pbkdf2$abc';
  Bind('{"PasswordHash":"client"}', LValues);
  Assert.AreEqual('pbkdf2$abc', FParams.ParamByName('@PasswordHash').AsString);
end;

procedure TEntityBindingTests.Numbers_AndBooleans_KeepTheirType;
begin
  AddParam('Small', ftInteger);
  AddParam('Big', ftLargeint);
  AddParam('Rate', ftFloat);
  AddParam('IsDefault', ftSmallint);
  Bind('{"Small":12,"Big":5000000000,"Rate":12.5,"IsDefault":true}', Values);
  Assert.AreEqual<Integer>(varInteger, VarType(FParams.ParamByName('@Small').Value), 'Small type');
  Assert.AreEqual(12, FParams.ParamByName('@Small').AsInteger);
  Assert.AreEqual<Int64>(5000000000, FParams.ParamByName('@Big').AsLargeInt);
  Assert.AreEqual(12.5, FParams.ParamByName('@Rate').AsFloat, 0.0001);
  Assert.AreEqual(1, FParams.ParamByName('@IsDefault').AsInteger);
end;

procedure TEntityBindingTests.DateParam_ParsesIsoText;
begin
  AddParam('ArrivalDate', ftDate);
  AddParam('DepartureDate', ftDate);
  Bind('{"ArrivalDate":"2026-12-19T00:00:00","DepartureDate":" "}', Values);
  Assert.AreEqual<TDateTime>(EncodeDate(2026, 12, 19), DateOf(FParams.ParamByName('@ArrivalDate').AsDateTime));
  Assert.IsTrue(FParams.ParamByName('@DepartureDate').IsNull, 'blank date');
end;

procedure TEntityBindingTests.DateParam_InvalidText_Raises;
begin
  AddParam('ArrivalDate', ftDate);
  Assert.WillRaise(
    procedure
    begin
      Bind('{"ArrivalDate":"19.12.2026"}', Values);
    end, EEntityData);
end;

procedure TEntityBindingTests.OutputParam_IsNotTouched;
var
  LParam: TFDParam;
begin
  LParam := AddParam('NewID', ftInteger, ptOutput);
  LParam.AsInteger := -1;
  Bind('{"NewID":5}', Values);
  Assert.AreEqual(-1, FParams.ParamByName('@NewID').AsInteger);
end;

procedure TEntityBindingTests.RowToJson_WritesEachTypeAndSkipsField;
var
  LJson: TJSONObject;
  LTable: TFDMemTable;
begin
  LTable := TFDMemTable.Create(nil);
  try
    LTable.FieldDefs.Add('HotelID', ftInteger);
    LTable.FieldDefs.Add('Capacity', ftLargeint);
    LTable.FieldDefs.Add('Rate', ftFloat);
    LTable.FieldDefs.Add('IsDefault', ftBoolean);
    LTable.FieldDefs.Add('ArrivalDate', ftDate);
    LTable.FieldDefs.Add('PickUpTime', ftDateTime);
    LTable.FieldDefs.Add('CreatedAt', ftDateTime);
    LTable.FieldDefs.Add('NameEN', ftWideString, 50);
    LTable.FieldDefs.Add('Note', ftWideString, 50);
    LTable.FieldDefs.Add('TotalCount', ftInteger);
    LTable.CreateDataSet;
    LTable.Append;
    LTable.FieldByName('HotelID').AsInteger      := 7;
    LTable.FieldByName('Capacity').AsLargeInt    := 5000000000;
    LTable.FieldByName('Rate').AsFloat           := 12.5;
    LTable.FieldByName('IsDefault').AsBoolean    := True;
    LTable.FieldByName('ArrivalDate').AsDateTime := EncodeDate(2026, 12, 19);
    LTable.FieldByName('PickUpTime').AsDateTime  := EncodeDateTime(2026, 12, 19, 8, 30, 0, 0);
    LTable.FieldByName('CreatedAt').AsDateTime   := EncodeDateTime(2026, 12, 19, 5, 30, 0, 0);
    LTable.FieldByName('NameEN').AsString        := 'Lara';
    LTable.FieldByName('TotalCount').AsInteger   := 99;
    LTable.Post;
    LJson := TEntityRepository.RowToJson(LTable, LTable.FieldByName('TotalCount'));
    try
      Assert.AreEqual('{"HotelID":7,"Capacity":5000000000,"Rate":12.5,"IsDefault":true,' +
        '"ArrivalDate":"2026-12-19","PickUpTime":"2026-12-19T08:30:00","CreatedAt":"2026-12-19T05:30:00Z",' +
        '"NameEN":"Lara","Note":null}', LJson.ToJSON);
    finally
      LJson.Free;
    end;
  finally
    LTable.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TEntityBindingTests);

end.
