unit uApiClientAddress;

interface

const
  C_HEADER_FORWARDED = 'X-Forwarded-For';

type
  /// İsteği yapanın adresi. X-Forwarded-For'u herkes yazabilir; yalnızca bağlantı ayardaki "portalProxies" ya da
  /// "trustedProxies" adreslerinden geliyorsa dikkate alınır ve en sağdaki (bizim vekilin eklediği) yabancı adres
  /// kullanılır. "portalProxies" ayrıca isteği dışarıdan sayar, "trustedProxies" (HVWeb'in sitesi) saymaz.
  /// Configure istekler gelmeden önce bir kez çağrılır; sonra yalnızca okunur.
  TApiClientAddress = class
  strict private
    class var FPortalProxies: TArray<string>;
    class var FProxies: TArray<string>;
    class function Clean(const AAddress: string): string; static;
    class function Contains(const AProxies: TArray<string>; const AAddress: string): Boolean; static;
  public
    class procedure Configure(const APortalProxies: string; const ATrustedProxies: string); static;
    /// Virgül ya da noktalı virgülle ayrılmış liste; boşlar atılır.
    class function Split(const AProxies: string): TArray<string>; static;
    /// IPv4 ya da IPv6 adresi mi (kapı numarası olmadan)
    class function IsAddress(const AAddress: string): Boolean; static;
    class function Resolve(const ARemoteIp: string; const AForwarded: string;
      const AProxies: TArray<string>): string; static;
    /// Ayardaki iki listeyle Resolve
    class function ClientIp(const ARemoteIp: string; const AForwarded: string): string; static;
    /// Bağlantı portalın dış adresinden mi geliyor
    class function IsExternal(const ARemoteIp: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils;

const
  C_MAPPED_IPV4 = '::ffff:';
  C_MAX_ADDRESS = 45;

class procedure TApiClientAddress.Configure(const APortalProxies: string; const ATrustedProxies: string);
begin
  FPortalProxies := Split(APortalProxies);
  FProxies       := FPortalProxies + Split(ATrustedProxies);
end;

class function TApiClientAddress.Split(const AProxies: string): TArray<string>;
var
  LPart: string;
begin
  Result := nil;
  for LPart in AProxies.Split([',', ';']) do
  begin
    if Trim(LPart) <> '' then
      Result := Result + [Clean(LPart)];
  end;
end;

/// '10.0.0.5:4711' -> '10.0.0.5', '[::1]:4711' -> '::1', '::ffff:10.0.0.5' -> '10.0.0.5'
class function TApiClientAddress.Clean(const AAddress: string): string;
var
  LEnd: Integer;
begin
  Result := LowerCase(Trim(AAddress));
  LEnd   := Pos(']', Result);
  if Result.StartsWith('[') and (LEnd > 0) then
    Result := Copy(Result, 2, LEnd - 2)
  else if Length(Result.Split([':'])) = 2 then
    Result := Copy(Result, 1, Pos(':', Result) - 1);
  if Result.StartsWith(C_MAPPED_IPV4) and Result.Contains('.') then
    Result := Copy(Result, Length(C_MAPPED_IPV4) + 1, MaxInt);
end;

class function TApiClientAddress.Contains(const AProxies: TArray<string>; const AAddress: string): Boolean;
var
  LProxy: string;
begin
  Result := False;
  for LProxy in AProxies do
  begin
    if LProxy = AAddress then
      Result := True;
  end;
end;

class function TApiClientAddress.IsAddress(const AAddress: string): Boolean;
var
  LChar: Char;
  LPart: string;
  LParts: TArray<string>;
begin
  if (AAddress = '') or (Length(AAddress) > C_MAX_ADDRESS) then
    Exit(False);
  Result := True;
  if AAddress.Contains(':') then
  begin
    for LChar in AAddress do
    begin
      if not CharInSet(LChar, ['0'..'9', 'a'..'f', 'A'..'F', ':', '.']) then
        Result := False;
    end;
    Exit;
  end;
  LParts := AAddress.Split(['.']);
  if Length(LParts) <> 4 then
    Exit(False);
  for LPart in LParts do
  begin
    for LChar in LPart do
    begin
      if not CharInSet(LChar, ['0'..'9']) then
        Result := False;
    end;
    if (LPart = '') or (Length(LPart) > 3) or (StrToIntDef(LPart, 256) > 255) then
      Result := False;
  end;
end;

/// Sağdan sola: vekil olmayan ilk adres istemcidir. Listede geçersiz bir değere rastlanırsa daha soldakilere
/// güvenilmez, bağlantının kendi adresi döner.
class function TApiClientAddress.Resolve(const ARemoteIp: string; const AForwarded: string;
  const AProxies: TArray<string>): string;
var
  LAddress: string;
  LIndex: Integer;
  LIsFound: Boolean;
  LParts: TArray<string>;
begin
  Result := Clean(ARemoteIp);
  if not Contains(AProxies, Result) then
    Exit;
  LParts   := AForwarded.Split([',']);
  LIndex   := High(LParts);
  LIsFound := False;
  while (LIndex >= 0) and not LIsFound do
  begin
    LAddress := Clean(LParts[LIndex]);
    LIsFound := not Contains(AProxies, LAddress);
    if LIsFound and IsAddress(LAddress) then
      Result := LAddress;
    Dec(LIndex);
  end;
end;

class function TApiClientAddress.ClientIp(const ARemoteIp: string; const AForwarded: string): string;
begin
  Result := Resolve(ARemoteIp, AForwarded, FProxies);
end;

class function TApiClientAddress.IsExternal(const ARemoteIp: string): Boolean;
begin
  Result := Contains(FPortalProxies, Clean(ARemoteIp));
end;

end.
