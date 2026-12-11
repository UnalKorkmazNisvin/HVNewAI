program HVMcpServer;

{$APPTYPE CONSOLE}

/// HAPPYCORES veritabanını SALT OKUNUR sorgulatan MCP sunucusu (geliştirme aracı; ürünün parçası değildir).
/// Claude masaüstü uygulaması bu exe'yi alt süreç olarak başlatır ve stdin / stdout üzerinden konuşur
/// (TMS AI Studio: TTMSMCPServer, STDIO transport). stdout yalnızca protokole aittir; tanılama iletileri
/// stderr'e yazılır.
///
/// Kullanım:
///   HVMcpServer -server=localhost -db=HAPPYCORES -user=hv_mcp_reader -trust
///   Parola komut satırından değil HVMCP_PASSWORD ortam değişkeninden okunur.
///   -user verilmezse Windows kimliğiyle bağlanılır (önerilmez: o hesap genellikle yazma yetkilidir).
///   -trust: sunucu sertifikası doğrulanmaz (yerel SQL Server + ODBC Driver 18 için gerekir).
///
/// Güvenlik iki katmandır: (1) veritabanında yalnızca SELECT yetkisi olan login
/// (Sql\create_reader_login.sql), (2) TSqlGuard yalnızca tek bir SELECT ifadesine izin verir ve her
/// sorgu geri alınan bir transaction içinde çalışır.

uses
  System.SysUtils,
  uMcpSqlGuard in 'Source\uMcpSqlGuard.pas',
  uMcpQueryServer in 'Source\uMcpQueryServer.pas';

const
  C_ENV_PASSWORD   = 'HVMCP_PASSWORD';
  C_DEFAULT_SERVER = 'localhost';
  C_EXIT_FAILED    = 1;

// '-ad=değer' biçimindeki parametrenin değeri; yoksa ADefault. Değer çift tırnak içinde olabilir.
function ParamValue(const AName: string; const ADefault: string): string;
var
  LIndex: Integer;
  LParam: string;
  LPrefix: string;
begin
  Result  := ADefault;
  LPrefix := '-' + AName + '=';
  for LIndex := 1 to ParamCount do
  begin
    LParam := ParamStr(LIndex);
    if LParam.StartsWith(LPrefix, True) then
      Result := LParam.Substring(Length(LPrefix)).DeQuotedString('"');
  end;
end;

// '-ad' biçimindeki anahtar verilmiş mi?
function HasSwitch(const AName: string): Boolean;
var
  LIndex: Integer;
begin
  Result := False;
  for LIndex := 1 to ParamCount do
    Result := Result or SameText(ParamStr(LIndex), '-' + AName);
end;

procedure RunServer;
var
  LServer: TMcpQueryServer;
  LSettings: TMcpDbSettings;
begin
  LSettings.Server                 := ParamValue('server', C_DEFAULT_SERVER);
  LSettings.Database               := ParamValue('db', '');
  LSettings.UserName               := ParamValue('user', '');
  LSettings.Password               := GetEnvironmentVariable(C_ENV_PASSWORD);
  LSettings.TrustServerCertificate := HasSwitch('trust');
  if LSettings.Database = '' then
    raise Exception.Create('Missing parameter: -db=<database>');
  LServer := TMcpQueryServer.Create(LSettings);
  try
    LServer.Run;
  finally
    LServer.Free;
  end;
end;

begin
  try
    RunServer;
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, 'HVMcpServer: ' + E.Message);
      ExitCode := C_EXIT_FAILED;
    end;
  end;
end.
