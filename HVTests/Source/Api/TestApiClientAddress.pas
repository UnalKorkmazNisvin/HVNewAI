unit TestApiClientAddress;

interface

uses
  DUnitX.TestFramework;

type
  /// uApiClientAddress: X-Forwarded-For'a yalnızca tanımlı vekilden gelince güvenilir.
  [TestFixture]
  TApiClientAddressTests = class
  public
    [Test]
    [TestCase('no proxy defined', '10.0.0.9|1.2.3.4||10.0.0.9', '|')]
    [TestCase('from another machine', '10.0.0.9|1.2.3.4|10.0.0.5|10.0.0.9', '|')]
    [TestCase('from the proxy', '10.0.0.5|1.2.3.4|10.0.0.5|1.2.3.4', '|')]
    [TestCase('written by the client', '10.0.0.5|9.9.9.9, 1.2.3.4|10.0.0.5|1.2.3.4', '|')]
    [TestCase('two proxies', '10.0.0.5|9.9.9.9, 1.2.3.4, 10.0.0.6|10.0.0.5; 10.0.0.6|1.2.3.4', '|')]
    [TestCase('with a port', '10.0.0.5|1.2.3.4:4711|10.0.0.5|1.2.3.4', '|')]
    [TestCase('ipv6 with a port', '::1|[2001:db8::7]:4711|::1|2001:db8::7', '|')]
    [TestCase('mapped ipv4', '::ffff:10.0.0.5|1.2.3.4|10.0.0.5|1.2.3.4', '|')]
    [TestCase('no header', '10.0.0.5||10.0.0.5|10.0.0.5', '|')]
    [TestCase('not an address', '10.0.0.5|1.2.3.4, unknown|10.0.0.5|10.0.0.5', '|')]
    procedure Resolve(const ARemoteIp: string; const AForwarded: string; const AProxies: string;
      const AExpected: string);
    [Test]
    [TestCase('ipv4', '10.0.0.5,True')]
    [TestCase('ipv6', '2001:db8::7,True')]
    [TestCase('name', 'localhost,False')]
    [TestCase('range', '10.0.0.0/24,False')]
    [TestCase('too large', '10.0.0.256,False')]
    [TestCase('three parts', '10.0.5,False')]
    procedure IsAddress(const AAddress: string; AExpected: Boolean);
  end;

implementation

uses
  uApiClientAddress;

procedure TApiClientAddressTests.Resolve(const ARemoteIp: string; const AForwarded: string; const AProxies: string;
  const AExpected: string);
begin
  Assert.AreEqual<string>(AExpected,
    TApiClientAddress.Resolve(ARemoteIp, AForwarded, TApiClientAddress.Split(AProxies)));
end;

procedure TApiClientAddressTests.IsAddress(const AAddress: string; AExpected: Boolean);
begin
  Assert.AreEqual<Boolean>(AExpected, TApiClientAddress.IsAddress(AAddress));
end;

initialization
  TDUnitX.RegisterTestFixture(TApiClientAddressTests);

end.
