unit TestApiCors;

interface

uses
  DUnitX.TestFramework;

type
  /// uApiCors: CORS beyaz listesinin ayrıştırılması ve kaynak eşleştirmesi.
  [TestFixture]
  TApiCorsTests = class
  public
    [Test]
    procedure SplitOrigins_TrimsAndDropsEmpty;
    [Test]
    procedure SplitOrigins_RemovesTrailingSlash;
    [Test]
    procedure OriginAllowed_ExactMatchIgnoringCase;
    [Test]
    procedure OriginAllowed_RejectsUnlisted;
    [Test]
    procedure OriginAllowed_EmptyListRejectsAll;
    [Test]
    procedure OriginAllowed_StarAllowsAll;
    [Test]
    procedure OriginAllowed_EmptyOriginNeverAllowed;
  end;

implementation

uses
  uApiCors;

procedure TApiCorsTests.SplitOrigins_TrimsAndDropsEmpty;
var
  LList: TArray<string>;
begin
  LList := TApiCorsMiddleware.SplitOrigins(' https://a.example.com , ;https://b.example.com:8443;; ');
  Assert.AreEqual(2, Integer(Length(LList)));
  Assert.AreEqual('https://a.example.com', LList[0]);
  Assert.AreEqual('https://b.example.com:8443', LList[1]);
end;

procedure TApiCorsTests.SplitOrigins_RemovesTrailingSlash;
var
  LList: TArray<string>;
begin
  LList := TApiCorsMiddleware.SplitOrigins('https://a.example.com/');
  Assert.AreEqual(1, Integer(Length(LList)));
  Assert.AreEqual('https://a.example.com', LList[0]);
end;

procedure TApiCorsTests.OriginAllowed_ExactMatchIgnoringCase;
begin
  Assert.IsTrue(TApiCorsMiddleware.OriginAllowed('HTTPS://A.example.com',
    TApiCorsMiddleware.SplitOrigins('https://a.example.com')));
end;

procedure TApiCorsTests.OriginAllowed_RejectsUnlisted;
var
  LList: TArray<string>;
begin
  LList := TApiCorsMiddleware.SplitOrigins('https://a.example.com');
  Assert.IsFalse(TApiCorsMiddleware.OriginAllowed('https://evil.example.com', LList));
  // Alt alan adı ya da farklı port ayrı kaynaktır.
  Assert.IsFalse(TApiCorsMiddleware.OriginAllowed('https://x.a.example.com', LList));
  Assert.IsFalse(TApiCorsMiddleware.OriginAllowed('https://a.example.com:8443', LList));
  Assert.IsFalse(TApiCorsMiddleware.OriginAllowed('http://a.example.com', LList));
end;

procedure TApiCorsTests.OriginAllowed_EmptyListRejectsAll;
begin
  Assert.IsFalse(TApiCorsMiddleware.OriginAllowed('https://a.example.com', nil));
end;

procedure TApiCorsTests.OriginAllowed_StarAllowsAll;
begin
  Assert.IsTrue(TApiCorsMiddleware.OriginAllowed('https://any.example.com',
    TApiCorsMiddleware.SplitOrigins('*')));
end;

procedure TApiCorsTests.OriginAllowed_EmptyOriginNeverAllowed;
begin
  Assert.IsFalse(TApiCorsMiddleware.OriginAllowed('', TApiCorsMiddleware.SplitOrigins('*')));
end;

initialization
  TDUnitX.RegisterTestFixture(TApiCorsTests);

end.
