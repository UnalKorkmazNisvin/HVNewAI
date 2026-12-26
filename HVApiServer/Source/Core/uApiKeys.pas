unit uApiKeys;

interface

uses
  System.Generics.Collections;

const
  C_HEADER_API_KEY = 'X-Api-Key';

type
  TApiKeyInfo = record
    ApiKeyID: Integer;
    OperatorID: Integer;
    PerMinute: Integer;
    KeyHash: string;
  end;

  /// Entegratör anahtarları (karar 26.12.2026): her anahtar tek operatörün satış sorgusunu açar.
  /// Geçerli anahtarların özetleri bellektedir; istek veritabanına gitmez. Listeyi uSaleMemory 30 saniyede bir
  /// yeniler; iptal edilen anahtar en geç o zaman reddedilir. Biçim: "hv_" + 43 karakter (256 bit, base64url).
  TApiKeys = class
  strict private
    class var FKeys: TDictionary<string, TApiKeyInfo>;
    class var FLock: TObject;
    class var FUsed: TDictionary<Integer, Boolean>;
  public
    class constructor Create;
    class destructor Destroy;
    /// Anahtar geçerliyse True; kullanıldı olarak işaretler.
    class function Find(const AKey: string; out AInfo: TApiKeyInfo): Boolean; static;
    class function Generate: string; static;
    class function HashOf(const AKey: string): string; static;
    /// Listede tanımaya yeten baş kısım
    class function HintOf(const AKey: string): string; static;
    class procedure Replace(const AKeys: TArray<TApiKeyInfo>); static;
    /// Son çağrıdan beri kullanılan anahtarlar; liste boşaltılır.
    class function TakeUsed: TArray<Integer>; static;
  end;

implementation

uses
  System.SysUtils,
  uApiCrypto;

const
  C_KEY_BYTES = 32;
  C_KEY_LENGTH = 46;
  C_KEY_PREFIX = 'hv_';
  C_HINT_LENGTH = 9;

class constructor TApiKeys.Create;
begin
  FLock := TObject.Create;
  FKeys := TDictionary<string, TApiKeyInfo>.Create;
  FUsed := TDictionary<Integer, Boolean>.Create;
end;

class destructor TApiKeys.Destroy;
begin
  FUsed.Free;
  FKeys.Free;
  FLock.Free;
end;

class function TApiKeys.Generate: string;
begin
  Result := C_KEY_PREFIX + TApiCrypto.Base64UrlEncode(TApiCrypto.RandomBytes(C_KEY_BYTES));
end;

class function TApiKeys.HashOf(const AKey: string): string;
begin
  Result := LowerCase(TApiCrypto.BytesToHex(TApiCrypto.Sha256(TEncoding.UTF8.GetBytes(AKey))));
end;

class function TApiKeys.HintOf(const AKey: string): string;
begin
  Result := Copy(AKey, 1, C_HINT_LENGTH);
end;

class function TApiKeys.Find(const AKey: string; out AInfo: TApiKeyInfo): Boolean;
var
  LHash: string;
begin
  AInfo := Default(TApiKeyInfo);
  Result := (Length(AKey) = C_KEY_LENGTH) and AKey.StartsWith(C_KEY_PREFIX);
  if Result then
  begin
    LHash := HashOf(AKey);
    TMonitor.Enter(FLock);
    try
      Result := FKeys.TryGetValue(LHash, AInfo);
      if Result then
        FUsed.AddOrSetValue(AInfo.ApiKeyID, True);
    finally
      TMonitor.Exit(FLock);
    end;
  end;
end;

class procedure TApiKeys.Replace(const AKeys: TArray<TApiKeyInfo>);
var
  LInfo: TApiKeyInfo;
begin
  TMonitor.Enter(FLock);
  try
    FKeys.Clear;
    for LInfo in AKeys do
      FKeys.AddOrSetValue(LowerCase(LInfo.KeyHash), LInfo);
  finally
    TMonitor.Exit(FLock);
  end;
end;

class function TApiKeys.TakeUsed: TArray<Integer>;
begin
  TMonitor.Enter(FLock);
  try
    Result := FUsed.Keys.ToArray;
    FUsed.Clear;
  finally
    TMonitor.Exit(FLock);
  end;
end;

end.
