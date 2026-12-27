unit uApiConsts;

interface

const
  C_SERVICE_NAME         = 'HVApiService';
  C_SERVICE_DISPLAY_NAME = 'HappyVerse API Server';
  C_SERVICE_DESCRIPTION  = 'HappyVerse REST API (TMS XData): authentication and business services';
  C_SERVICE_EXE_NAME     = 'HVApiService.exe';
  C_DATA_FOLDER          = 'HappyVerse\ApiServer';
  C_SETTINGS_FILE        = 'settings.json';
  C_LOG_FOLDER           = 'Logs';
  C_CONNECTION_DEF       = 'HV-API-CORES';
  C_CONNECTION_DEF_JOBS  = 'HV-API-CORES-JOBS';   // havuzsuz; zamanlanmış görevler
  C_APPLICATION_NAME     = 'HappyVerse API Server';
  C_JWT_ISSUER           = 'hv-api';
  // HVApiService.exe /debug çalışırken açık tutulan mutex; yönetim uygulaması bununla debug
  // oturumunu fark eder ve aynı adresi dinleyecek olan servisi kendiliğinden başlatmaz.
  C_DEBUG_MUTEX_NAME     = 'Local\HVApiService.Debug';

/// %ProgramData%\HappyVerse\ApiServer\ ; servis ve yönetim uygulaması aynı klasörü kullanır.
function ApiDataFolder: string;
function ApiSettingsFileName: string;
function ApiLogFolder: string;

implementation

uses
  System.SysUtils;

function ApiDataFolder: string;
begin
  Result := IncludeTrailingPathDelimiter(GetEnvironmentVariable('ProgramData')) + C_DATA_FOLDER + PathDelim;
end;

function ApiSettingsFileName: string;
begin
  Result := ApiDataFolder + C_SETTINGS_FILE;
end;

function ApiLogFolder: string;
begin
  Result := ApiDataFolder + C_LOG_FOLDER + PathDelim;
end;

end.
