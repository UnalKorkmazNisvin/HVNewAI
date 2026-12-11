unit uApiPassword;

interface

uses
  System.SysUtils;

type
  /// Parola saklama: PBKDF2-HMAC-SHA256, kullanıcı başına 16 bayt salt.
  /// Saklanan biçim: $pbkdf2-sha256$i=<iterasyon>$<salt b64url>$<hash b64url>
  /// Pepper tanımlıysa parola önce HMAC-SHA256(parola, pepper) ile karıştırılır.
  /// Argon2id'e geçilecekse yalnızca bu sınıf değişir; biçim ön eki algoritmayı ayırt eder.
  TApiPasswordHasher = class
  strict private
    FIterations: Cardinal;
    FPepper: TBytes;
    function PasswordBytes(const APassword: string): TBytes;
    function TryParse(const AStored: string; out AIterations: Cardinal; out ASalt: TBytes;
      out AHash: TBytes): Boolean;
  public
    constructor Create(AIterations: Cardinal; const APepper: TBytes);
    function Hash(const APassword: string): string;
    function Verify(const APassword: string; const AStored: string): Boolean;
    function NeedsRehash(const AStored: string): Boolean;
    /// Eski istemcinin veritabanına yazdığı MD5 metnini yeniden üretir.
    /// AFormat: utf8-lower, utf8-upper, utf16-lower, utf16-upper, ansi-lower, ansi-upper
    class function LegacyDigest(const APassword: string; const AFormat: string): string; static;
  end;

implementation

uses
  System.Hash,
  uApiCrypto;

const
  C_SCHEME_PREFIX = 'pbkdf2-sha256';
  C_SALT_LENGTH   = 16;

constructor TApiPasswordHasher.Create(AIterations: Cardinal; const APepper: TBytes);
begin
  inherited Create;
  FIterations := AIterations;
  FPepper     := APepper;
end;

function TApiPasswordHasher.PasswordBytes(const APassword: string): TBytes;
begin
  Result := TEncoding.UTF8.GetBytes(APassword);
  if Length(FPepper) > 0 then
    Result := TApiCrypto.HmacSha256(Result, FPepper);
end;

function TApiPasswordHasher.Hash(const APassword: string): string;
var
  LKey: TBytes;
  LSalt: TBytes;
begin
  LSalt  := TApiCrypto.RandomBytes(C_SALT_LENGTH);
  LKey   := TApiCrypto.Pbkdf2Sha256(PasswordBytes(APassword), LSalt, FIterations);
  Result := Format('$%s$i=%d$%s$%s', [C_SCHEME_PREFIX, FIterations,
    TApiCrypto.Base64UrlEncode(LSalt), TApiCrypto.Base64UrlEncode(LKey)]);
end;

function TApiPasswordHasher.TryParse(const AStored: string; out AIterations: Cardinal; out ASalt: TBytes;
  out AHash: TBytes): Boolean;
var
  LIterations: Integer;
  LParts: TArray<string>;
begin
  AIterations := 0;
  ASalt       := nil;
  AHash       := nil;
  LParts      := AStored.Split(['$']);
  if (Length(LParts) <> 5) or (LParts[1] <> C_SCHEME_PREFIX) or not LParts[2].StartsWith('i=') then
    Exit(False);
  LIterations := StrToIntDef(LParts[2].Substring(2), 0);
  if LIterations <= 0 then
    Exit(False);
  try
    ASalt := TApiCrypto.Base64UrlDecode(LParts[3]);
    AHash := TApiCrypto.Base64UrlDecode(LParts[4]);
  except
    on E: Exception do
      Exit(False);
  end;
  AIterations := Cardinal(LIterations);
  Result      := (Length(ASalt) > 0) and (Length(AHash) > 0);
end;

function TApiPasswordHasher.Verify(const APassword: string; const AStored: string): Boolean;
var
  LHash: TBytes;
  LIterations: Cardinal;
  LSalt: TBytes;
begin
  if (APassword = '') or not TryParse(AStored, LIterations, LSalt, LHash) then
    Exit(False);
  Result := TApiCrypto.ConstantTimeEquals(
    TApiCrypto.Pbkdf2Sha256(PasswordBytes(APassword), LSalt, LIterations), LHash);
end;

function TApiPasswordHasher.NeedsRehash(const AStored: string): Boolean;
var
  LHash: TBytes;
  LIterations: Cardinal;
  LSalt: TBytes;
begin
  Result := not TryParse(AStored, LIterations, LSalt, LHash) or (LIterations < FIterations);
end;

class function TApiPasswordHasher.LegacyDigest(const APassword: string; const AFormat: string): string;
var
  LBytes: TBytes;
  LFormat: string;
  LHash: THashMD5;
begin
  LFormat := LowerCase(Trim(AFormat));
  if LFormat.StartsWith('utf16') then
    LBytes := TEncoding.Unicode.GetBytes(APassword)
  else if LFormat.StartsWith('ansi') then
    LBytes := TEncoding.ANSI.GetBytes(APassword)
  else
    LBytes := TEncoding.UTF8.GetBytes(APassword);
  LHash := THashMD5.Create;
  LHash.Update(LBytes, Length(LBytes));
  Result := LowerCase(LHash.HashAsString);
  if LFormat.EndsWith('upper') then
    Result := UpperCase(Result);
end;

end.
