unit uTestPaths;

interface

type
  /// Testlerin okuduğu kaynak dosyalarının yeri. Test exe'si depo içinde (HVTests\Win64\Debug) çalışır;
  /// depo kökü exe'nin klasöründen yukarı doğru "HVApiServer\Sql" klasörü aranarak bulunur.
  /// HV_REPO_ROOT ortam değişkeni doluysa o kullanılır (exe başka yere kopyalandıysa).
  TTestPaths = class
  public
    class function RepoRoot: string; static;
    class function SqlFolder: string; static;
    class function ApiSourceFolder: string; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

const
  C_ENV_REPO_ROOT = 'HV_REPO_ROOT';
  C_SQL_FOLDER    = 'HVApiServer\Sql';
  C_API_SOURCE    = 'HVApiServer\Source';

class function TTestPaths.RepoRoot: string;
var
  LFolder: string;
  LParent: string;
begin
  Result := GetEnvironmentVariable(C_ENV_REPO_ROOT);
  if Result <> '' then
    Exit(IncludeTrailingPathDelimiter(Result));
  LFolder := ExcludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
  while (Result = '') and (LFolder <> '') do
  begin
    if TDirectory.Exists(TPath.Combine(LFolder, C_SQL_FOLDER)) then
      Result := IncludeTrailingPathDelimiter(LFolder)
    else
    begin
      LParent := ExcludeTrailingPathDelimiter(ExtractFilePath(LFolder));
      if SameText(LParent, LFolder) then
        LFolder := ''
      else
        LFolder := LParent;
    end;
  end;
  if Result = '' then
    raise EFileNotFoundException.CreateFmt('Repository root not found above %s (set %s).',
      [ExtractFilePath(ParamStr(0)), C_ENV_REPO_ROOT]);
end;

class function TTestPaths.SqlFolder: string;
begin
  Result := IncludeTrailingPathDelimiter(RepoRoot + C_SQL_FOLDER);
end;

class function TTestPaths.ApiSourceFolder: string;
begin
  Result := IncludeTrailingPathDelimiter(RepoRoot + C_API_SOURCE);
end;

end.
