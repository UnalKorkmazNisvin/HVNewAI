unit uServiceControl;

interface

uses
  Winapi.Windows,
  System.SysUtils;

const
  C_SERVICE_NOT_INSTALLED = 0;

type
  /// Windows Service Control Manager üzerinden servis durumu ve başlat/durdur işlemleri.
  /// Başlat/durdur varsayılan olarak yönetici yetkisi ister.
  TServiceControl = class
  public
    /// Servis kurulu değilse C_SERVICE_NOT_INSTALLED, aksi halde SERVICE_* durum kodu döner.
    class function TryQueryState(const AServiceName: string): DWORD; static;
    class function StateText(AState: DWORD): string; static;
    class procedure Start(const AServiceName: string; ATimeoutMs: Cardinal = 30000); static;
    class procedure Stop(const AServiceName: string; ATimeoutMs: Cardinal = 30000); static;
    class procedure Restart(const AServiceName: string); static;
  end;

implementation

uses
  Winapi.WinSvc;

const
  C_POLL_INTERVAL_MS = 250;

function OpenServiceHandle(const AServiceName: string; AAccess: DWORD; out AManager: SC_HANDLE): SC_HANDLE;
var
  LError: DWORD;
begin
  AManager := OpenSCManager(nil, nil, SC_MANAGER_CONNECT);
  if AManager = 0 then
    RaiseLastOSError;
  Result := OpenService(AManager, PChar(AServiceName), AAccess);
  if Result = 0 then
  begin
    LError := GetLastError;
    CloseServiceHandle(AManager);
    AManager := 0;
    RaiseLastOSError(LError);
  end;
end;

procedure WaitForState(AService: SC_HANDLE; ATarget: DWORD; ATimeoutMs: Cardinal);
var
  LDeadline: UInt64;
  LReached: Boolean;
  LStatus: TServiceStatus;
begin
  LDeadline := GetTickCount64 + ATimeoutMs;
  repeat
    if not QueryServiceStatus(AService, LStatus) then
      RaiseLastOSError;
    LReached := LStatus.dwCurrentState = ATarget;
    if not LReached then
      Sleep(C_POLL_INTERVAL_MS);
  until LReached or (GetTickCount64 > LDeadline);
  if not LReached then
    raise Exception.CreateFmt('The service did not reach the expected state within %d ms (state code: %d)',
      [ATimeoutMs, LStatus.dwCurrentState]);
end;

class function TServiceControl.TryQueryState(const AServiceName: string): DWORD;
var
  LError: DWORD;
  LManager: SC_HANDLE;
  LService: SC_HANDLE;
  LStatus: TServiceStatus;
begin
  LManager := OpenSCManager(nil, nil, SC_MANAGER_CONNECT);
  if LManager = 0 then
    RaiseLastOSError;
  try
    LService := OpenService(LManager, PChar(AServiceName), SERVICE_QUERY_STATUS);
    if LService = 0 then
    begin
      // Servisin kurulu olmaması beklenen bir durumdur; exception fırlatılmaz.
      LError := GetLastError;
      if LError = ERROR_SERVICE_DOES_NOT_EXIST then
        Exit(C_SERVICE_NOT_INSTALLED);
      RaiseLastOSError(LError);
    end;
    try
      if not QueryServiceStatus(LService, LStatus) then
        RaiseLastOSError;
      Result := LStatus.dwCurrentState;
    finally
      CloseServiceHandle(LService);
    end;
  finally
    CloseServiceHandle(LManager);
  end;
end;

class function TServiceControl.StateText(AState: DWORD): string;
begin
  case AState of
    C_SERVICE_NOT_INSTALLED:
      Result := 'Not installed';
    SERVICE_RUNNING:
      Result := 'Running';
    SERVICE_STOPPED:
      Result := 'Stopped';
    SERVICE_START_PENDING:
      Result := 'Starting';
    SERVICE_STOP_PENDING:
      Result := 'Stopping';
  else
    Result := Format('State code %d', [AState]);
  end;
end;

class procedure TServiceControl.Start(const AServiceName: string; ATimeoutMs: Cardinal);
var
  LArgs: PChar;
  LManager: SC_HANDLE;
  LService: SC_HANDLE;
begin
  LService := OpenServiceHandle(AServiceName, SERVICE_START or SERVICE_QUERY_STATUS, LManager);
  try
    LArgs := nil;
    if not StartService(LService, 0, LArgs) then
    begin
      if GetLastError <> ERROR_SERVICE_ALREADY_RUNNING then
        RaiseLastOSError;
    end;
    WaitForState(LService, SERVICE_RUNNING, ATimeoutMs);
  finally
    CloseServiceHandle(LService);
    CloseServiceHandle(LManager);
  end;
end;

class procedure TServiceControl.Stop(const AServiceName: string; ATimeoutMs: Cardinal);
var
  LManager: SC_HANDLE;
  LService: SC_HANDLE;
  LStatus: TServiceStatus;
begin
  LService := OpenServiceHandle(AServiceName, SERVICE_STOP or SERVICE_QUERY_STATUS, LManager);
  try
    if not ControlService(LService, SERVICE_CONTROL_STOP, LStatus) then
    begin
      if GetLastError <> ERROR_SERVICE_NOT_ACTIVE then
        RaiseLastOSError;
    end;
    WaitForState(LService, SERVICE_STOPPED, ATimeoutMs);
  finally
    CloseServiceHandle(LService);
    CloseServiceHandle(LManager);
  end;
end;

class procedure TServiceControl.Restart(const AServiceName: string);
begin
  Stop(AServiceName);
  Start(AServiceName);
end;

end.
