unit uApiDpapi;

interface

type
  /// Ayar dosyasındaki gizli değerler için Windows DPAPI (makine kapsamı).
  /// Makine kapsamı gerekir: değeri yönetim uygulaması yazar, servis hesabı okur.
  /// Asıl koruma ayar klasörünün NTFS izinleridir.
  TApiDpapi = class
  public
    class function Protect(const APlain: string): string; static;
    class function Unprotect(const ACipher: string): string; static;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  uApiCrypto;

const
  C_CRYPT32_LIB                = 'crypt32.dll';
  C_CRYPTPROTECT_UI_FORBIDDEN  = $1;
  C_CRYPTPROTECT_LOCAL_MACHINE = $4;

type
  TDpapiBlob = record
    Size: DWORD;
    Data: PByte;
  end;
  PDpapiBlob = ^TDpapiBlob;

function CryptProtectData(ADataIn: PDpapiBlob; ADescription: PWideChar; AEntropy: PDpapiBlob;
  AReserved: Pointer; APrompt: Pointer; AFlags: DWORD; ADataOut: PDpapiBlob): BOOL; stdcall;
  external C_CRYPT32_LIB;
function CryptUnprotectData(ADataIn: PDpapiBlob; ADescription: Pointer; AEntropy: PDpapiBlob;
  AReserved: Pointer; APrompt: Pointer; AFlags: DWORD; ADataOut: PDpapiBlob): BOOL; stdcall;
  external C_CRYPT32_LIB;

function BlobToBytes(const ABlob: TDpapiBlob): TBytes;
begin
  SetLength(Result, ABlob.Size);
  if ABlob.Size > 0 then
    Move(ABlob.Data^, Result[0], ABlob.Size);
end;

class function TApiDpapi.Protect(const APlain: string): string;
var
  LInput: TBytes;
  LInBlob: TDpapiBlob;
  LOutBlob: TDpapiBlob;
begin
  if APlain = '' then
    Exit('');
  LInput       := TEncoding.UTF8.GetBytes(APlain);
  LInBlob.Size := Length(LInput);
  LInBlob.Data := PByte(LInput);
  if not CryptProtectData(@LInBlob, nil, nil, nil, nil,
    C_CRYPTPROTECT_UI_FORBIDDEN or C_CRYPTPROTECT_LOCAL_MACHINE, @LOutBlob) then
    RaiseLastOSError;
  try
    Result := TApiCrypto.Base64Encode(BlobToBytes(LOutBlob));
  finally
    LocalFree(HLOCAL(LOutBlob.Data));
  end;
end;

class function TApiDpapi.Unprotect(const ACipher: string): string;
var
  LInput: TBytes;
  LInBlob: TDpapiBlob;
  LOutBlob: TDpapiBlob;
begin
  if ACipher = '' then
    Exit('');
  LInput       := TApiCrypto.Base64Decode(ACipher);
  LInBlob.Size := Length(LInput);
  LInBlob.Data := PByte(LInput);
  if not CryptUnprotectData(@LInBlob, nil, nil, nil, nil, C_CRYPTPROTECT_UI_FORBIDDEN, @LOutBlob) then
    RaiseLastOSError;
  try
    Result := TEncoding.UTF8.GetString(BlobToBytes(LOutBlob));
  finally
    LocalFree(HLOCAL(LOutBlob.Data));
  end;
end;

end.
