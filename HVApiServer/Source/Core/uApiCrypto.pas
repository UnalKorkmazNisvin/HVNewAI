unit uApiCrypto;

interface

uses
  System.SysUtils;

type
  EApiCrypto = class(Exception);

  /// Windows CNG (bcrypt.dll) ve System.Hash üzerine ince sarmalayıcı; üçüncü parti kütüphane gerektirmez.
  TApiCrypto = class
  strict private
    class procedure CheckStatus(AStatus: Integer; const AOperation: string); static;
  public
    class function RandomBytes(ACount: Integer): TBytes; static;
    class function Sha256(const AData: TBytes): TBytes; static;
    /// SHA-256 özeti, hex: gizli değerin (token, parola bağlantısı) veritabanındaki karşılığı
    class function Sha256Hex(const AText: string): string; static;
    class function HmacSha256(const AData: TBytes; const AKey: TBytes): TBytes; static;
    class function Pbkdf2Sha256(const APassword: TBytes; const ASalt: TBytes; AIterations: Cardinal): TBytes; static;
    class function ConstantTimeEquals(const ALeft: TBytes; const ARight: TBytes): Boolean; static;
    class function BytesToHex(const AData: TBytes): string; static;
    class function Base64Encode(const AData: TBytes): string; static;
    class function Base64Decode(const AText: string): TBytes; static;
    class function Base64UrlEncode(const AData: TBytes): string; static;
    class function Base64UrlDecode(const AText: string): TBytes; static;
  end;

implementation

uses
  Winapi.Windows,
  System.Hash,
  System.NetEncoding;

const
  C_BCRYPT_LIB                      = 'bcrypt.dll';
  C_BCRYPT_ALG_HANDLE_HMAC_FLAG     = $00000008;
  C_BCRYPT_USE_SYSTEM_PREFERRED_RNG = $00000002;
  C_PBKDF2_KEY_LENGTH               = 32;

function BCryptOpenAlgorithmProvider(out AAlgorithm: Pointer; AAlgId: PWideChar; AImplementation: PWideChar;
  AFlags: ULONG): Integer; stdcall; external C_BCRYPT_LIB;
function BCryptCloseAlgorithmProvider(AAlgorithm: Pointer; AFlags: ULONG): Integer; stdcall; external C_BCRYPT_LIB;
function BCryptDeriveKeyPBKDF2(APrf: Pointer; APassword: PByte; APasswordSize: ULONG; ASalt: PByte;
  ASaltSize: ULONG; AIterations: UInt64; ADerivedKey: PByte; ADerivedKeySize: ULONG;
  AFlags: ULONG): Integer; stdcall; external C_BCRYPT_LIB;
function BCryptGenRandom(AAlgorithm: Pointer; ABuffer: PByte; ABufferSize: ULONG;
  AFlags: ULONG): Integer; stdcall; external C_BCRYPT_LIB;

class procedure TApiCrypto.CheckStatus(AStatus: Integer; const AOperation: string);
begin
  if AStatus < 0 then
    raise EApiCrypto.CreateFmt('%s failed (NTSTATUS 0x%.8x)', [AOperation, Cardinal(AStatus)]);
end;

class function TApiCrypto.RandomBytes(ACount: Integer): TBytes;
begin
  if ACount <= 0 then
    raise EApiCrypto.Create('RandomBytes: invalid length');
  SetLength(Result, ACount);
  CheckStatus(BCryptGenRandom(nil, PByte(Result), ACount, C_BCRYPT_USE_SYSTEM_PREFERRED_RNG), 'BCryptGenRandom');
end;

class function TApiCrypto.Sha256(const AData: TBytes): TBytes;
var
  LHash: THashSHA2;
begin
  LHash := THashSHA2.Create(THashSHA2.TSHA2Version.SHA256);
  LHash.Update(AData, Length(AData));
  Result := LHash.HashAsBytes;
end;

class function TApiCrypto.Sha256Hex(const AText: string): string;
begin
  Result := BytesToHex(Sha256(TEncoding.UTF8.GetBytes(AText)));
end;

class function TApiCrypto.HmacSha256(const AData: TBytes; const AKey: TBytes): TBytes;
begin
  Result := THashSHA2.GetHMACAsBytes(AData, AKey, THashSHA2.TSHA2Version.SHA256);
end;

class function TApiCrypto.Pbkdf2Sha256(const APassword: TBytes; const ASalt: TBytes;
  AIterations: Cardinal): TBytes;
var
  LAlgorithm: Pointer;
  LStatus: Integer;
begin
  if (Length(APassword) = 0) or (Length(ASalt) = 0) or (AIterations = 0) then
    raise EApiCrypto.Create('Pbkdf2Sha256: invalid parameter');
  CheckStatus(BCryptOpenAlgorithmProvider(LAlgorithm, 'SHA256', nil, C_BCRYPT_ALG_HANDLE_HMAC_FLAG),
    'BCryptOpenAlgorithmProvider');
  try
    SetLength(Result, C_PBKDF2_KEY_LENGTH);
    LStatus := BCryptDeriveKeyPBKDF2(LAlgorithm, PByte(APassword), Length(APassword), PByte(ASalt),
      Length(ASalt), AIterations, PByte(Result), C_PBKDF2_KEY_LENGTH, 0);
    CheckStatus(LStatus, 'BCryptDeriveKeyPBKDF2');
  finally
    BCryptCloseAlgorithmProvider(LAlgorithm, 0);
  end;
end;

class function TApiCrypto.ConstantTimeEquals(const ALeft: TBytes; const ARight: TBytes): Boolean;
var
  LDiff: Byte;
  LIndex: Integer;
begin
  if Length(ALeft) <> Length(ARight) then
    Exit(False);
  LDiff := 0;
  for LIndex := 0 to High(ALeft) do
    LDiff := LDiff or (ALeft[LIndex] xor ARight[LIndex]);
  Result := LDiff = 0;
end;

class function TApiCrypto.BytesToHex(const AData: TBytes): string;
var
  LBuilder: TStringBuilder;
  LIndex: Integer;
begin
  LBuilder := TStringBuilder.Create(Length(AData) * 2);
  try
    for LIndex := 0 to High(AData) do
      LBuilder.Append(LowerCase(IntToHex(AData[LIndex], 2)));
    Result := LBuilder.ToString;
  finally
    LBuilder.Free;
  end;
end;

class function TApiCrypto.Base64Encode(const AData: TBytes): string;
var
  LEncoding: TBase64Encoding;
begin
  // Varsayılan TNetEncoding.Base64 76 karakterde satır böler; burada tek satır gerekir.
  LEncoding := TBase64Encoding.Create(0);
  try
    Result := LEncoding.EncodeBytesToString(AData);
  finally
    LEncoding.Free;
  end;
end;

class function TApiCrypto.Base64Decode(const AText: string): TBytes;
begin
  Result := TNetEncoding.Base64.DecodeStringToBytes(AText);
end;

class function TApiCrypto.Base64UrlEncode(const AData: TBytes): string;
begin
  Result := Base64Encode(AData).Replace('+', '-').Replace('/', '_').TrimRight(['=']);
end;

class function TApiCrypto.Base64UrlDecode(const AText: string): TBytes;
var
  LText: string;
begin
  LText := AText.Replace('-', '+').Replace('_', '/');
  while (Length(LText) mod 4) <> 0 do
    LText := LText + '=';
  Result := Base64Decode(LText);
end;

end.
