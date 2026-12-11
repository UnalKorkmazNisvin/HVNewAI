unit uTokenStore;

interface

type
  /// "Oturumu açık tut" için refresh token'ı saklar. Değer Windows DPAPI ile geçerli kullanıcıya
  /// özel şifrelenir; dosyayı başka bir Windows kullanıcısı ya da başka bir makine çözemez.
  TTokenStore = class
  strict private
    class function FileName: string; static;
  public
    class procedure Save(const ARefreshToken: string); static;
    class function Load: string; static;
    class procedure Clear; static;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  uClientLog,
  uClientPaths;

const
  C_CRYPT32_LIB               = 'crypt32.dll';
  C_CRYPTPROTECT_UI_FORBIDDEN = $1;
  C_FILE_NAME                 = 'session.dat';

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

function Transform(const AInput: TBytes; AProtect: Boolean): TBytes;
var
  LInBlob: TDpapiBlob;
  LOk: BOOL;
  LOutBlob: TDpapiBlob;
begin
  LInBlob.Size := Length(AInput);
  LInBlob.Data := PByte(AInput);
  if AProtect then
    LOk := CryptProtectData(@LInBlob, nil, nil, nil, nil, C_CRYPTPROTECT_UI_FORBIDDEN, @LOutBlob)
  else
    LOk := CryptUnprotectData(@LInBlob, nil, nil, nil, nil, C_CRYPTPROTECT_UI_FORBIDDEN, @LOutBlob);
  if not LOk then
    RaiseLastOSError;
  try
    SetLength(Result, LOutBlob.Size);
    if LOutBlob.Size > 0 then
      Move(LOutBlob.Data^, Result[0], LOutBlob.Size);
  finally
    LocalFree(HLOCAL(LOutBlob.Data));
  end;
end;

class function TTokenStore.FileName: string;
begin
  Result := ClientDataFolder + C_FILE_NAME;
end;

class procedure TTokenStore.Save(const ARefreshToken: string);
begin
  if ARefreshToken = '' then
  begin
    Clear;
    Exit;
  end;
  TFile.WriteAllBytes(FileName, Transform(TEncoding.UTF8.GetBytes(ARefreshToken), True));
end;

class function TTokenStore.Load: string;
begin
  Result := '';
  if not FileExists(FileName) then
    Exit;
  try
    Result := TEncoding.UTF8.GetString(Transform(TFile.ReadAllBytes(FileName), False));
  except
    on E: Exception do
    begin
      // Bozuk ya da başka kullanıcıya ait dosya: oturum yok sayılır.
      TClientLog.Error('Stored session could not be read: ' + E.Message);
      Clear;
    end;
  end;
end;

class procedure TTokenStore.Clear;
begin
  if FileExists(FileName) then
    System.SysUtils.DeleteFile(FileName);
end;

end.
