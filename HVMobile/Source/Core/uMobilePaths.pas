unit uMobilePaths;

// Mobil istemcinin dosya yerleri. Android / iOS'ta TPath.GetDocumentsPath uygulamanın özel (sandbox) klasörüdür;
// başka uygulama okuyamaz. Windows'ta (geliştirme / deneme) %APPDATA%\HappyVerse\Mobile kullanılır.

interface

type
  TMobilePaths = class
  public
    /// Ayar, token ve log klasörünün kökü; yoksa oluşturulur.
    class function DataFolder: string; static;
    class function SettingsFile: string; static;
    class function TokenFile: string; static;
    class function LogFolder: string; static;
    /// Uygulamayla dağıtılan dosya (görseller, ikon paketi). Android / iOS'ta dağıtım bunları
    /// TPath.GetDocumentsPath'e koyar (Deployment: assets\internal). Windows'ta exe'nin yanı, Assets alt klasörü
    /// ya da kaynak ağacındaki Assets (IDE'den çalıştırma) sırayla denenir. Bulunamazsa ilk aday döner.
    class function AssetFile(const AFileName: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

const
  C_FOLDER_COMPANY  = 'HappyVerse';
  C_FOLDER_APP      = 'Mobile';
  C_FOLDER_LOGS     = 'Logs';
  C_FILE_SETTINGS   = 'settings.json';
  C_FILE_TOKEN      = 'session.dat';
  C_FOLDER_ASSETS   = 'Assets';

class function TMobilePaths.DataFolder: string;
begin
  {$IFDEF MSWINDOWS}
  Result := TPath.Combine(TPath.Combine(TPath.GetHomePath, C_FOLDER_COMPANY), C_FOLDER_APP);
  {$ELSE}
  Result := TPath.GetDocumentsPath;
  {$ENDIF}
  ForceDirectories(Result);
end;

class function TMobilePaths.SettingsFile: string;
begin
  Result := TPath.Combine(DataFolder, C_FILE_SETTINGS);
end;

class function TMobilePaths.TokenFile: string;
begin
  Result := TPath.Combine(DataFolder, C_FILE_TOKEN);
end;

class function TMobilePaths.LogFolder: string;
begin
  Result := TPath.Combine(DataFolder, C_FOLDER_LOGS);
  ForceDirectories(Result);
end;

class function TMobilePaths.AssetFile(const AFileName: string): string;
{$IFDEF MSWINDOWS}
var
  LExeFolder: string;
  LCandidate: string;
{$ENDIF}
begin
  {$IFDEF MSWINDOWS}
  LExeFolder := ExtractFilePath(ParamStr(0));
  Result     := TPath.Combine(LExeFolder, AFileName);
  LCandidate := TPath.Combine(TPath.Combine(LExeFolder, C_FOLDER_ASSETS), AFileName);
  if not TFile.Exists(Result) and TFile.Exists(LCandidate) then
    Result := LCandidate;
  // IDE'den çalıştırma: <proje>\Win32\Debug\HVMobile.exe -> <proje>\Assets
  LCandidate := TPath.GetFullPath(TPath.Combine(LExeFolder, '..\..\' + C_FOLDER_ASSETS + '\' + AFileName));
  if not TFile.Exists(Result) and TFile.Exists(LCandidate) then
    Result := LCandidate;
  {$ELSE}
  Result := TPath.Combine(TPath.GetDocumentsPath, AFileName);
  {$ENDIF}
end;

end.
