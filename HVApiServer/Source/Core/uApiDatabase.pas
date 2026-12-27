unit uApiDatabase;

interface

uses
  System.SysUtils,
  FireDAC.Comp.Client,
  uApiSettings;

type
  EApiDatabase = class(Exception);

  /// FireDAC bağlantı tanımı ve havuzu. Configure servis başlarken tek thread'de bir kez çağrılır;
  /// istek thread'leri yalnızca NewConnection ile havuzdan bağlantı alır.
  TApiDatabase = class
  strict private
    class function Connect(const ADefName: string; ACommandTimeoutMs: Integer): TFDConnection; static;
  public
    class procedure Configure(ASettings: TApiSettings); static;
    /// Çağıran, dönen bağlantıyı try..finally ile serbest bırakır (havuza geri döner).
    class function NewConnection: TFDConnection; static;
    /// Zamanlanmış görevler için havuz dışı bağlantı: komut süresi uzundur, serbest bırakılınca gerçekten kapanır
    /// (oturum kilidi ya da yarım kalmış transaction havuzdaki başka bir isteğe geçmez).
    class function NewJobConnection: TFDConnection; static;
    class procedure TestConnection; static;
  end;

implementation

uses
  System.Classes,
  FireDAC.Stan.Intf,
  FireDAC.Stan.Option,
  FireDAC.Stan.Def,
  FireDAC.Stan.Pool,
  FireDAC.Stan.Async,
  FireDAC.Stan.Param,
  FireDAC.Stan.Error,
  FireDAC.DApt,
  FireDAC.Phys,
  FireDAC.Phys.MSSQL,
  FireDAC.Phys.MSSQLDef,
  FireDAC.ConsoleUI.Wait,
  uApiConsts;

const
  C_DB_LOGIN_TIMEOUT_S    = 15;
  C_DB_COMMAND_TIMEOUT_MS = 30000;
  C_DB_JOB_TIMEOUT_MS     = 60 * 60 * 1000;

function BoolToYesNo(AValue: Boolean): string;
begin
  if AValue then
    Result := 'Yes'
  else
    Result := 'No';
end;

procedure RemoveConnectionDef(const AName: string);
begin
  if FDManager.IsConnectionDef(AName) then
  begin
    FDManager.CloseConnectionDef(AName);
    FDManager.DeleteConnectionDef(AName);
  end;
end;

class procedure TApiDatabase.Configure(ASettings: TApiSettings);
var
  LParams: TStringList;
begin
  FDManager.SilentMode := True;
  RemoveConnectionDef(C_CONNECTION_DEF);
  RemoveConnectionDef(C_CONNECTION_DEF_JOBS);
  LParams := TStringList.Create;
  try
    LParams.Values['Server']            := ASettings.DbServer;
    LParams.Values['Database']          := ASettings.DbName;
    LParams.Values['OSAuthent']         := BoolToYesNo(ASettings.DbOsAuth);
    LParams.Values['User_Name']         := ASettings.DbUser;
    LParams.Values['Password']          := ASettings.DbPassword;
    LParams.Values['ApplicationName']   := C_APPLICATION_NAME;
    LParams.Values['LoginTimeout']      := IntToStr(C_DB_LOGIN_TIMEOUT_S);
    LParams.Values['Pooled']            := 'True';
    // ODBC Driver 18 varsayılan olarak bağlantıyı şifreler ve sunucu sertifikasını doğrular.
    // Sunucuda güvenilir bir sertifika yoksa doğrulama ayardan kapatılabilir; şifreleme açık kalır.
    if ASettings.DbTrustServerCertificate then
      LParams.Values['ODBCAdvanced'] := 'TrustServerCertificate=yes';
    LParams.Values['POOL_MaximumItems'] := IntToStr(ASettings.DbPoolMax);
    FDManager.AddConnectionDef(C_CONNECTION_DEF, 'MSSQL', LParams);
    LParams.Values['Pooled'] := 'False';
    LParams.Delete(LParams.IndexOfName('POOL_MaximumItems'));
    FDManager.AddConnectionDef(C_CONNECTION_DEF_JOBS, 'MSSQL', LParams);
  finally
    LParams.Free;
  end;
end;

class function TApiDatabase.Connect(const ADefName: string; ACommandTimeoutMs: Integer): TFDConnection;
begin
  Result := TFDConnection.Create(nil);
  try
    Result.ConnectionDefName              := ADefName;
    Result.LoginPrompt                    := False;
    Result.ResourceOptions.CmdExecTimeout := ACommandTimeoutMs;
    Result.Connected                      := True;
  except
    Result.Free;
    raise;
  end;
end;

class function TApiDatabase.NewConnection: TFDConnection;
begin
  Result := Connect(C_CONNECTION_DEF, C_DB_COMMAND_TIMEOUT_MS);
end;

class function TApiDatabase.NewJobConnection: TFDConnection;
begin
  Result := Connect(C_CONNECTION_DEF_JOBS, C_DB_JOB_TIMEOUT_MS);
end;

class procedure TApiDatabase.TestConnection;
var
  LConnection: TFDConnection;
begin
  LConnection := NewConnection;
  try
    // Havuzdan gelen bağlantı bayat olabilir; Ping sunucuya gerçekten ulaşıldığını doğrular.
    if not LConnection.Ping then
      raise EApiDatabase.Create('Database did not respond');
  finally
    LConnection.Free;
  end;
end;

end.
