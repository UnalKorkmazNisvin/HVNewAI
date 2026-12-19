unit TestViewState;

interface

uses
  DUnitX.TestFramework;

type
  /// Ortak durum panelinin (İ11) durum seçimi: hata kodu ve kayıt sayılarından TViewState.
  [TestFixture]
  TViewStateTests = class
  public
    [Test]
    [TestCase('NoResponse', '0,5')]
    [TestCase('Unauthorized', '401,4')]
    [TestCase('Forbidden', '403,4')]
    [TestCase('NotFound', '404,6')]
    [TestCase('ServerError', '500,6')]
    procedure OfStatusCode_MapsToState(AStatusCode: Integer; AExpected: Integer);
    [Test]
    procedure OfException_ApiErrorUsesStatusCode;
    [Test]
    procedure OfException_OtherErrorIsGeneric;
    [Test]
    [TestCase('NoRecords', '0,0,2')]
    [TestCase('NoMatch', '10,0,3')]
    [TestCase('HasRows', '10,4,0')]
    procedure OfRows_MapsToState(ATotal: Integer; AVisible: Integer; AExpected: Integer);
    [Test]
    procedure CanRetry_OnlyConnectionAndServerErrors;
  end;

implementation

uses
  System.SysUtils,
  uApiClient,
  uViewState;

procedure TViewStateTests.OfStatusCode_MapsToState(AStatusCode: Integer; AExpected: Integer);
begin
  Assert.AreEqual<Integer>(AExpected, Ord(TViewStates.OfStatusCode(AStatusCode)));
end;

procedure TViewStateTests.OfException_ApiErrorUsesStatusCode;
var
  LError: EApiError;
begin
  LError := EApiError.Create(0, 'unreachable');
  try
    Assert.AreEqual<Integer>(Ord(vsOffline), Ord(TViewStates.OfException(LError)));
  finally
    LError.Free;
  end;
  LError := EApiError.Create(403, 'forbidden');
  try
    Assert.AreEqual<Integer>(Ord(vsNoAccess), Ord(TViewStates.OfException(LError)));
  finally
    LError.Free;
  end;
end;

procedure TViewStateTests.OfException_OtherErrorIsGeneric;
var
  LError: Exception;
begin
  LError := EConvertError.Create('bad json');
  try
    Assert.AreEqual<Integer>(Ord(vsError), Ord(TViewStates.OfException(LError)));
  finally
    LError.Free;
  end;
end;

procedure TViewStateTests.OfRows_MapsToState(ATotal: Integer; AVisible: Integer; AExpected: Integer);
begin
  Assert.AreEqual<Integer>(AExpected, Ord(TViewStates.OfRows(ATotal, AVisible)));
end;

procedure TViewStateTests.CanRetry_OnlyConnectionAndServerErrors;
var
  LState: TViewState;
begin
  for LState := Low(TViewState) to High(TViewState) do
    Assert.AreEqual<Boolean>(LState in [vsOffline, vsError], TViewStates.CanRetry(LState), 'State ' + IntToStr(Ord(LState)));
end;

initialization
  TDUnitX.RegisterTestFixture(TViewStateTests);

end.
