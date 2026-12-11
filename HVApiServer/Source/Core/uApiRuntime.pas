unit uApiRuntime;

interface

uses
  System.SysUtils,
  uApiSettings,
  uApiPassword;

type
  /// Çalışma zamanı paylaşılan nesneler. Initialize istekler gelmeden önce bir kez çağrılır;
  /// sonrasında yalnızca okunur, bu yüzden istek thread'lerinden kilitsiz erişilir.
  TApiRuntime = class
  strict private
    class var FSettings: TApiSettings;
    class var FHasher: TApiPasswordHasher;
    class var FJwtSecret: TBytes;
    class var FDummyHash: string;
  public
    class procedure Initialize(ASettings: TApiSettings); static;
    class procedure Finalize; static;
    class property Settings: TApiSettings read FSettings;
    class property Hasher: TApiPasswordHasher read FHasher;
    class property JwtSecret: TBytes read FJwtSecret;
    /// Bilinmeyen kullanıcı adında da aynı süre harcansın diye doğrulanan sahte hash.
    class property DummyHash: string read FDummyHash;
  end;

implementation

uses
  uApiCrypto;

class procedure TApiRuntime.Initialize(ASettings: TApiSettings);
begin
  Finalize;
  FSettings  := ASettings;
  FJwtSecret := ASettings.JwtSecretBytes;
  FHasher    := TApiPasswordHasher.Create(Cardinal(ASettings.Pbkdf2Iterations), ASettings.PepperBytes);
  FDummyHash := FHasher.Hash(TApiCrypto.BytesToHex(TApiCrypto.RandomBytes(16)));
end;

class procedure TApiRuntime.Finalize;
begin
  FreeAndNil(FHasher);
  FreeAndNil(FSettings);
  FJwtSecret := nil;
  FDummyHash := '';
end;

end.
