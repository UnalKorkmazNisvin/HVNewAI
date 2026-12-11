unit uClientPaths;

interface

/// %AppData%\HappyVerse\Desktop\ ; kullanıcıya özel ayar, oturum ve log dosyaları burada durur.
function ClientDataFolder: string;

implementation

uses
  System.SysUtils;

const
  C_DATA_FOLDER = 'HappyVerse\Desktop';

function ClientDataFolder: string;
begin
  Result := IncludeTrailingPathDelimiter(GetEnvironmentVariable('APPDATA')) + C_DATA_FOLDER + PathDelim;
  ForceDirectories(Result);
end;

end.
