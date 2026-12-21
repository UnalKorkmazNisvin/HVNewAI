unit uMobileTokenStore;

// "Beni hatırla" için refresh token'ın saklanması. Değer TMobileSecureStore ile korunur (Android Keystore,
// iOS Keychain, Windows DPAPI). Güvenli depo olmayan platformda token saklanmaz; uygulama her açılışta giriş ister.
// Access token saklanmaz, yalnızca bellektedir.
// Geçiş: ilk sürüm token'ı düz metin "session.dat" dosyasına yazıyordu; varsa bir kez güvenli depoya taşınır ve
// dosya silinir.

interface

type
  TMobileTokenStore = class
  strict private
    class procedure MigrateLegacyFile; static;
  public
    class function Load: string; static;
    class procedure Save(const ARefreshToken: string); static;
    class procedure Clear; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  uMobileLog,
  uMobilePaths,
  uMobileSecureStore;

const
  C_SECRET_NAME = 'session';

class procedure TMobileTokenStore.MigrateLegacyFile;
var
  LFile: string;
  LToken: string;
begin
  LFile := TMobilePaths.TokenFile;
  if TFile.Exists(LFile) then
  begin
    try
      LToken := Trim(TFile.ReadAllText(LFile, TEncoding.UTF8));
      if (LToken <> '') and TMobileSecureStore.IsSupported then
        TMobileSecureStore.Save(C_SECRET_NAME, LToken);
      TMobileLog.Info('Legacy session file moved to secure storage.');
    except
      on E: Exception do
        TMobileLog.Warn('Legacy session file could not be migrated: ' + E.ClassName);
    end;
    // Düz metin dosya her durumda silinir; taşınamadıysa kullanıcı yeniden giriş yapar.
    TFile.Delete(LFile);
  end;
end;

class function TMobileTokenStore.Load: string;
begin
  MigrateLegacyFile;
  if TMobileSecureStore.IsSupported then
    Result := TMobileSecureStore.Load(C_SECRET_NAME)
  else
    Result := '';
end;

class procedure TMobileTokenStore.Save(const ARefreshToken: string);
begin
  if not TMobileSecureStore.IsSupported then
    Exit;
  try
    TMobileSecureStore.Save(C_SECRET_NAME, ARefreshToken);
  except
    // Saklanamazsa oturum yalnızca bu çalıştırmada sürer; giriş başarısız sayılmaz.
    on E: Exception do
    begin
      TMobileLog.Error('Session could not be stored securely: ' + E.ClassName + ': ' + E.Message);
      TMobileSecureStore.Delete(C_SECRET_NAME);
    end;
  end;
end;

class procedure TMobileTokenStore.Clear;
begin
  TMobileSecureStore.Delete(C_SECRET_NAME);
  if TFile.Exists(TMobilePaths.TokenFile) then
    TFile.Delete(TMobilePaths.TokenFile);
end;

end.
