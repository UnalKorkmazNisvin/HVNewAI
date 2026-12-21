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

end.
