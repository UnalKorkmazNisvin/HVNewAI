unit uMobileSecureStore;

// Gizli değerlerin (refresh token) cihazda korunarak saklanması.
//  - Android: Android Keystore'da üretilen, cihazdan çıkarılamayan AES-256 anahtarıyla AES/GCM. Şifreli değer
//    uygulamanın özel klasöründe "<ad>.sec" dosyasıdır: Base64(IV) + ':' + Base64(şifreli metin + etiket).
//    Anahtar silinirse (uygulama verisi temizlenince, cihaz kilidi sıfırlanınca) çözme başarısız olur; değer
//    yok sayılır ve kullanıcı yeniden giriş yapar.
//  - iOS: Keychain, genel parola kaydı (kSecClassGenericPassword), yalnızca bu cihazda ve cihaz kilidi ilk
//    açıldıktan sonra okunur (kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly); yedekle başka cihaza geçmez.
//  - Windows (deneme): DPAPI, geçerli Windows kullanıcısına özel (masaüstü uTokenStore ile aynı).
//  - Diğer platformlar: desteklenmez (IsSupported = False); çağıran değeri saklamaz.
// Java / Objective-C bildirimleri RTL'de olmadığı için burada yapılır.

interface

type
  TMobileSecureStore = class
  public
    class function IsSupported: Boolean; static;
    /// Değeri korunarak yazar; başarısızsa istisna yükselir.
    class procedure Save(const AName: string; const AValue: string); static;
    /// Saklı değer; yoksa ya da çözülemiyorsa '' (çözülemeyen kayıt silinir).
    class function Load(const AName: string): string; static;
    class procedure Delete(const AName: string); static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.NetEncoding,
  {$IFDEF MSWINDOWS}
  Winapi.Windows,
  {$ENDIF}
  {$IFDEF ANDROID}
  Androidapi.JNIBridge,
  Androidapi.JNI.JavaTypes,
  Androidapi.Helpers,
  {$ENDIF}
  {$IFDEF IOS}
  Macapi.ObjectiveC,
  Macapi.Helpers,
  iOSapi.CoreFoundation,
  iOSapi.Foundation,
  {$ENDIF}
  uMobileLog,
  uMobilePaths;

const
  C_FILE_EXT = '.sec';

{$IF defined(MSWINDOWS) or defined(ANDROID)}
function SecretFile(const AName: string): string;
begin
  Result := TPath.Combine(TMobilePaths.DataFolder, AName + C_FILE_EXT);
end;
{$ENDIF}

{$IFDEF MSWINDOWS}
{ ---------------------------------------------------------------- Windows: DPAPI (kullanıcı kapsamı) }

const
  C_CRYPT32_LIB               = 'crypt32.dll';
  C_CRYPTPROTECT_UI_FORBIDDEN = $1;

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

function DpapiTransform(const AInput: TBytes; AProtect: Boolean): TBytes;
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

function PlatformEncrypt(const APlain: TBytes): string;
begin
  Result := TNetEncoding.Base64String.EncodeBytesToString(DpapiTransform(APlain, True));
end;

function PlatformDecrypt(const AStored: string): TBytes;
begin
  Result := DpapiTransform(TNetEncoding.Base64String.DecodeStringToBytes(AStored), False);
end;
{$ENDIF}

{$IFDEF ANDROID}
{ ---------------------------------------------------------------- Android: Keystore + AES/GCM }

type
  JHVKey = interface;
  JHVSecretKey = interface;
  JHVAlgorithmParameterSpec = interface;
  JHVKeyStoreLoadStoreParameter = interface;
  JHVKeyStore = interface;
  JHVKeyGenerator = interface;
  JHVKeyGenParameterSpec = interface;
  JHVKeyGenParameterSpecBuilder = interface;
  JHVCipher = interface;
  JHVGCMParameterSpec = interface;

  JHVKeyClass = interface(IJavaClass)
    ['{2418A914-B11E-40C4-8D50-5378AA67648B}']
  end;
  [JavaSignature('java/security/Key')]
  JHVKey = interface(IJavaInstance)
    ['{B7D0E463-A0CD-4B68-B11A-641D5BB86831}']
  end;
  TJHVKey = class(TJavaGenericImport<JHVKeyClass, JHVKey>) end;

  JHVSecretKeyClass = interface(IJavaClass)
    ['{74B6278E-2681-4936-99B0-BD4049C3CE03}']
  end;
  [JavaSignature('javax/crypto/SecretKey')]
  JHVSecretKey = interface(IJavaInstance)
    ['{F66419AD-295B-4556-84D1-3FF4D513CF91}']
  end;
  TJHVSecretKey = class(TJavaGenericImport<JHVSecretKeyClass, JHVSecretKey>) end;

  JHVAlgorithmParameterSpecClass = interface(IJavaClass)
    ['{E2A04ED2-614B-4BCF-A8BE-8A4AA9A75939}']
  end;
  [JavaSignature('java/security/spec/AlgorithmParameterSpec')]
  JHVAlgorithmParameterSpec = interface(IJavaInstance)
    ['{DC27F68C-C120-4069-B319-CEF8935DA3D6}']
  end;
  TJHVAlgorithmParameterSpec = class(TJavaGenericImport<JHVAlgorithmParameterSpecClass,
    JHVAlgorithmParameterSpec>) end;

  JHVKeyStoreLoadStoreParameterClass = interface(IJavaClass)
    ['{7F322296-39E7-48D8-8F64-38C4F56DEC81}']
  end;
  [JavaSignature('java/security/KeyStore$LoadStoreParameter')]
  JHVKeyStoreLoadStoreParameter = interface(IJavaInstance)
    ['{C2BA23CA-2F13-4FD7-A05B-4E08237AA9C5}']
  end;

  JHVKeyStoreClass = interface(JObjectClass)
    ['{EFC6F96B-9A8D-41F3-947A-B6DEFD626EB1}']
    function getInstance(AType: JString): JHVKeyStore; cdecl;
  end;
  [JavaSignature('java/security/KeyStore')]
  JHVKeyStore = interface(JObject)
    ['{6727856C-C2EA-4836-8010-2290DD2E9D23}']
    procedure load(AParam: JHVKeyStoreLoadStoreParameter); cdecl;
    function containsAlias(AAlias: JString): Boolean; cdecl;
    function getKey(AAlias: JString; APassword: TJavaArray<Char>): JHVKey; cdecl;
    procedure deleteEntry(AAlias: JString); cdecl;
  end;
  TJHVKeyStore = class(TJavaGenericImport<JHVKeyStoreClass, JHVKeyStore>) end;

  JHVKeyGeneratorClass = interface(JObjectClass)
    ['{66F0355E-E24D-40FD-8B8A-A16AAB82BEEF}']
    function getInstance(AAlgorithm: JString; AProvider: JString): JHVKeyGenerator; cdecl;
  end;
  [JavaSignature('javax/crypto/KeyGenerator')]
  JHVKeyGenerator = interface(JObject)
    ['{DBF1123B-A20B-4A11-A2A5-902B204A5AE7}']
    procedure init(AParams: JHVAlgorithmParameterSpec); cdecl;
    function generateKey: JHVSecretKey; cdecl;
  end;
  TJHVKeyGenerator = class(TJavaGenericImport<JHVKeyGeneratorClass, JHVKeyGenerator>) end;

  JHVKeyGenParameterSpecClass = interface(JObjectClass)
    ['{DF473D84-C197-4235-AEBD-C05C0C42BE6F}']
  end;
  [JavaSignature('android/security/keystore/KeyGenParameterSpec')]
  JHVKeyGenParameterSpec = interface(JObject)
    ['{0D3545D1-01B5-4364-A7DD-C8AE01715FE9}']
  end;

  JHVKeyGenParameterSpecBuilderClass = interface(JObjectClass)
    ['{182A8797-B061-4179-B17E-C9E9B837CB9A}']
    function init(AKeystoreAlias: JString; APurposes: Integer): JHVKeyGenParameterSpecBuilder; cdecl;
  end;
  [JavaSignature('android/security/keystore/KeyGenParameterSpec$Builder')]
  JHVKeyGenParameterSpecBuilder = interface(JObject)
    ['{FB1215C0-FD43-4627-A932-74DF33A176D9}']
    function setBlockModes(ABlockModes: TJavaObjectArray<JString>): JHVKeyGenParameterSpecBuilder; cdecl;
    function setEncryptionPaddings(APaddings: TJavaObjectArray<JString>): JHVKeyGenParameterSpecBuilder; cdecl;
    function setKeySize(AKeySize: Integer): JHVKeyGenParameterSpecBuilder; cdecl;
    function build: JHVKeyGenParameterSpec; cdecl;
  end;
  TJHVKeyGenParameterSpecBuilder = class(TJavaGenericImport<JHVKeyGenParameterSpecBuilderClass,
    JHVKeyGenParameterSpecBuilder>) end;

  JHVCipherClass = interface(JObjectClass)
    ['{5C1A0E9B-7E43-4F55-9D7B-2A1C3E8F6B10}']
    function getInstance(ATransformation: JString): JHVCipher; cdecl;
  end;
  [JavaSignature('javax/crypto/Cipher')]
  JHVCipher = interface(JObject)
    ['{8B2F4D61-3C7A-4E19-A5D2-6F0B9C1E7A34}']
    procedure init(AOpMode: Integer; AKey: JHVKey); cdecl; overload;
    procedure init(AOpMode: Integer; AKey: JHVKey; AParams: JHVAlgorithmParameterSpec); cdecl; overload;
    function getIV: TJavaArray<Byte>; cdecl;
    function doFinal(AInput: TJavaArray<Byte>): TJavaArray<Byte>; cdecl;
  end;
  TJHVCipher = class(TJavaGenericImport<JHVCipherClass, JHVCipher>) end;

  JHVGCMParameterSpecClass = interface(JObjectClass)
    ['{A4E7C2D9-1B36-4F8E-9C05-D3B6A8F17E22}']
    function init(ATagLen: Integer; AIv: TJavaArray<Byte>): JHVGCMParameterSpec; cdecl;
  end;
  [JavaSignature('javax/crypto/spec/GCMParameterSpec')]
  JHVGCMParameterSpec = interface(JObject)
    ['{3F9D6B12-8E54-4A7C-B1E0-5C2A9D7F4B68}']
  end;
  TJHVGCMParameterSpec = class(TJavaGenericImport<JHVGCMParameterSpecClass, JHVGCMParameterSpec>) end;

const
  C_KEYSTORE_PROVIDER   = 'AndroidKeyStore';
  C_KEY_ALIAS           = 'hv.mobile.session';
  C_KEY_ALGORITHM_AES   = 'AES';
  C_CIPHER_AES_GCM      = 'AES/GCM/NoPadding';
  C_BLOCK_MODE_GCM      = 'GCM';
  C_PADDING_NONE        = 'NoPadding';
  C_KEY_SIZE_BITS       = 256;
  C_GCM_TAG_BITS        = 128;
  C_PURPOSE_ENCRYPT     = 1;   // KeyProperties.PURPOSE_ENCRYPT
  C_PURPOSE_DECRYPT     = 2;   // KeyProperties.PURPOSE_DECRYPT
  C_CIPHER_ENCRYPT_MODE = 1;   // Cipher.ENCRYPT_MODE
  C_CIPHER_DECRYPT_MODE = 2;   // Cipher.DECRYPT_MODE
  C_PART_SEPARATOR      = ':';

// Java nesnesini aynı nesnenin başka bir Java türündeki arayüzüne çevirir (SecretKey -> Key gibi).
function AsKey(const AObject: IJavaInstance): JHVKey;
begin
  Result := TJHVKey.Wrap((AObject as ILocalObject).GetObjectID);
end;

function AsParameterSpec(const AObject: IJavaInstance): JHVAlgorithmParameterSpec;
begin
  Result := TJHVAlgorithmParameterSpec.Wrap((AObject as ILocalObject).GetObjectID);
end;

function ToJavaBytes(const ABytes: TBytes): TJavaArray<Byte>;
begin
  Result := TJavaArray<Byte>.Create(Length(ABytes));
  if Length(ABytes) > 0 then
    Move(ABytes[0], Result.Data^, Length(ABytes));
end;

function FromJavaBytes(AArray: TJavaArray<Byte>): TBytes;
begin
  SetLength(Result, AArray.Length);
  if AArray.Length > 0 then
    Move(AArray.Data^, Result[0], AArray.Length);
end;

function StringArray(const AValue: string): TJavaObjectArray<JString>;
begin
  Result := TJavaObjectArray<JString>.Create(1);
  Result.Items[0] := StringToJString(AValue);
end;

// Uygulamanın anahtarı: Keystore'da yoksa üretilir. Anahtar baytları uygulamaya hiç gelmez.
function SessionKey: JHVKey;
var
  LBlockModes: TJavaObjectArray<JString>;
  LBuilder: JHVKeyGenParameterSpecBuilder;
  LGenerator: JHVKeyGenerator;
  LKeyStore: JHVKeyStore;
  LPaddings: TJavaObjectArray<JString>;
begin
  LKeyStore := TJHVKeyStore.JavaClass.getInstance(StringToJString(C_KEYSTORE_PROVIDER));
  LKeyStore.load(nil);
  if not LKeyStore.containsAlias(StringToJString(C_KEY_ALIAS)) then
  begin
    LBlockModes := StringArray(C_BLOCK_MODE_GCM);
    LPaddings   := StringArray(C_PADDING_NONE);
    try
      LBuilder := TJHVKeyGenParameterSpecBuilder.JavaClass.init(StringToJString(C_KEY_ALIAS),
        C_PURPOSE_ENCRYPT or C_PURPOSE_DECRYPT);
      LBuilder := LBuilder.setBlockModes(LBlockModes)
                          .setEncryptionPaddings(LPaddings)
                          .setKeySize(C_KEY_SIZE_BITS);
      LGenerator := TJHVKeyGenerator.JavaClass.getInstance(StringToJString(C_KEY_ALGORITHM_AES),
        StringToJString(C_KEYSTORE_PROVIDER));
      LGenerator.init(AsParameterSpec(LBuilder.build));
      LGenerator.generateKey;
      TMobileLog.Info('Keystore key created.');
    finally
      LPaddings.Free;
      LBlockModes.Free;
    end;
  end;
  Result := LKeyStore.getKey(StringToJString(C_KEY_ALIAS), nil);
  if Result = nil then
    raise Exception.Create('Keystore key is not available.');
end;

function PlatformEncrypt(const APlain: TBytes): string;
var
  LCipher: JHVCipher;
  LInput: TJavaArray<Byte>;
  LIv: TJavaArray<Byte>;
  LOutput: TJavaArray<Byte>;
begin
  LCipher := TJHVCipher.JavaClass.getInstance(StringToJString(C_CIPHER_AES_GCM));
  // IV'yi Keystore üretir (her şifrelemede yeni); dışarıdan IV verilmesine Keystore izin vermez.
  LCipher.init(C_CIPHER_ENCRYPT_MODE, SessionKey);
  LInput := ToJavaBytes(APlain);
  try
    LOutput := LCipher.doFinal(LInput);
    try
      LIv := LCipher.getIV;
      try
        Result := TNetEncoding.Base64String.EncodeBytesToString(FromJavaBytes(LIv)) + C_PART_SEPARATOR +
          TNetEncoding.Base64String.EncodeBytesToString(FromJavaBytes(LOutput));
      finally
        LIv.Free;
      end;
    finally
      LOutput.Free;
    end;
  finally
    LInput.Free;
  end;
end;

function PlatformDecrypt(const AStored: string): TBytes;
var
  LCipher: JHVCipher;
  LInput: TJavaArray<Byte>;
  LIv: TJavaArray<Byte>;
  LOutput: TJavaArray<Byte>;
  LParts: TArray<string>;
begin
  LParts := AStored.Split([C_PART_SEPARATOR]);
  if Length(LParts) <> 2 then
    raise Exception.Create('Stored secret has an invalid format.');
  LIv := ToJavaBytes(TNetEncoding.Base64String.DecodeStringToBytes(LParts[0]));
  try
    LInput := ToJavaBytes(TNetEncoding.Base64String.DecodeStringToBytes(LParts[1]));
    try
      LCipher := TJHVCipher.JavaClass.getInstance(StringToJString(C_CIPHER_AES_GCM));
      LCipher.init(C_CIPHER_DECRYPT_MODE, SessionKey,
        AsParameterSpec(TJHVGCMParameterSpec.JavaClass.init(C_GCM_TAG_BITS, LIv)));
      // Etiket tutmazsa (değiştirilmiş dosya, başka anahtar) Java AEADBadTagException fırlatır.
      LOutput := LCipher.doFinal(LInput);
      try
        Result := FromJavaBytes(LOutput);
      finally
        LOutput.Free;
      end;
    finally
      LInput.Free;
    end;
  finally
    LIv.Free;
  end;
end;
{$ENDIF}

{$IFDEF IOS}
{ ---------------------------------------------------------------- iOS: Keychain }

const
  C_LIB_SECURITY      = '/System/Library/Frameworks/Security.framework/Security';
  C_KEYCHAIN_SERVICE  = 'com.happyverse.mobile';
  C_ERR_SEC_SUCCESS   = 0;
  C_ERR_ITEM_NOT_FOUND = -25300;

function SecItemAdd(AAttributes: CFDictionaryRef; AResult: PCFTypeRef): Int32; cdecl;
  external C_LIB_SECURITY name 'SecItemAdd';
function SecItemCopyMatching(AQuery: CFDictionaryRef; AResult: PCFTypeRef): Int32; cdecl;
  external C_LIB_SECURITY name 'SecItemCopyMatching';
function SecItemDelete(AQuery: CFDictionaryRef): Int32; cdecl;
  external C_LIB_SECURITY name 'SecItemDelete';

// Security.framework'ün dışa açtığı CFStringRef sabitleri (kSecClass vb.) adla okunur.
function SecConst(const AName: string): Pointer;
begin
  Result := PPointer(CocoaPointerConst(C_LIB_SECURITY, AName))^;
end;

function NewQuery(const AName: string): NSMutableDictionary;
begin
  Result := TNSMutableDictionary.Create;
  Result.setObject(SecConst('kSecClassGenericPassword'), SecConst('kSecClass'));
  Result.setObject(NSObjectToID(StrToNSStr(C_KEYCHAIN_SERVICE)), SecConst('kSecAttrService'));
  Result.setObject(NSObjectToID(StrToNSStr(AName)), SecConst('kSecAttrAccount'));
end;

procedure KeychainDelete(const AName: string);
var
  LQuery: NSMutableDictionary;
  LStatus: Int32;
begin
  LQuery := NewQuery(AName);
  try
    LStatus := SecItemDelete(CFDictionaryRef(NSObjectToID(LQuery)));
    if (LStatus <> C_ERR_SEC_SUCCESS) and (LStatus <> C_ERR_ITEM_NOT_FOUND) then
      TMobileLog.Warn(Format('Keychain delete failed (OSStatus %d).', [LStatus]));
  finally
    LQuery.release;
  end;
end;

procedure KeychainSave(const AName: string; const AValue: TBytes);
var
  LData: NSData;
  LQuery: NSMutableDictionary;
  LStatus: Int32;
begin
  // Güncelleme yerine sil + ekle: öznitelikler (erişilebilirlik) her yazımda aynı kalır.
  KeychainDelete(AName);
  LQuery := NewQuery(AName);
  try
    LData := TNSData.Wrap(TNSData.OCClass.dataWithBytes(Pointer(AValue), Length(AValue)));
    LQuery.setObject(NSObjectToID(LData), SecConst('kSecValueData'));
    LQuery.setObject(SecConst('kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly'),
      SecConst('kSecAttrAccessible'));
    LStatus := SecItemAdd(CFDictionaryRef(NSObjectToID(LQuery)), nil);
    if LStatus <> C_ERR_SEC_SUCCESS then
      raise Exception.CreateFmt('Keychain write failed (OSStatus %d).', [LStatus]);
  finally
    LQuery.release;
  end;
end;

function KeychainLoad(const AName: string): TBytes;
var
  LData: NSData;
  LQuery: NSMutableDictionary;
  LResult: CFTypeRef;
  LStatus: Int32;
begin
  Result  := nil;
  LResult := nil;
  LQuery  := NewQuery(AName);
  try
    LQuery.setObject(NSObjectToID(TNSNumber.Wrap(TNSNumber.OCClass.numberWithBool(True))), SecConst('kSecReturnData'));
    LQuery.setObject(SecConst('kSecMatchLimitOne'), SecConst('kSecMatchLimit'));
    LStatus := SecItemCopyMatching(CFDictionaryRef(NSObjectToID(LQuery)), @LResult);
    if (LStatus = C_ERR_SEC_SUCCESS) and (LResult <> nil) then
    begin
      try
        LData := TNSData.Wrap(LResult);
        SetLength(Result, LData.length);
        if LData.length > 0 then
          Move(LData.bytes^, Result[0], LData.length);
      finally
        CFRelease(LResult);
      end;
    end
    else if LStatus <> C_ERR_ITEM_NOT_FOUND then
      TMobileLog.Warn(Format('Keychain read failed (OSStatus %d).', [LStatus]));
  finally
    LQuery.release;
  end;
end;
{$ENDIF}

{ TMobileSecureStore }

class function TMobileSecureStore.IsSupported: Boolean;
begin
  {$IF defined(MSWINDOWS) or defined(ANDROID) or defined(IOS)}
  Result := True;
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

class procedure TMobileSecureStore.Save(const AName: string; const AValue: string);
begin
  {$IF defined(MSWINDOWS) or defined(ANDROID)}
  TFile.WriteAllText(SecretFile(AName), PlatformEncrypt(TEncoding.UTF8.GetBytes(AValue)), TEncoding.ASCII);
  {$ELSEIF defined(IOS)}
  KeychainSave(AName, TEncoding.UTF8.GetBytes(AValue));
  {$ELSE}
  raise ENotSupportedException.Create('Secure storage is not supported on this platform.');
  {$ENDIF}
end;

class function TMobileSecureStore.Load(const AName: string): string;
begin
  Result := '';
  {$IF defined(MSWINDOWS) or defined(ANDROID)}
  if TFile.Exists(SecretFile(AName)) then
  begin
    try
      Result := TEncoding.UTF8.GetString(
        PlatformDecrypt(Trim(TFile.ReadAllText(SecretFile(AName), TEncoding.ASCII))));
    except
      on E: Exception do
      begin
        // Bozuk dosya ya da anahtar kaybı: değer yok sayılır, kullanıcı yeniden giriş yapar.
        TMobileLog.Warn('Stored secret could not be decrypted: ' + E.ClassName);
        Delete(AName);
      end;
    end;
  end;
  {$ELSEIF defined(IOS)}
  Result := TEncoding.UTF8.GetString(KeychainLoad(AName));
  {$ENDIF}
end;

class procedure TMobileSecureStore.Delete(const AName: string);
begin
  {$IF defined(MSWINDOWS) or defined(ANDROID)}
  if TFile.Exists(SecretFile(AName)) then
    TFile.Delete(SecretFile(AName));
  {$ELSEIF defined(IOS)}
  KeychainDelete(AName);
  {$ENDIF}
end;

end.
