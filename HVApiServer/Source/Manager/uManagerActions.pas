unit uManagerActions;

interface

type
  /// Yönetici yetkisi isteyen işlemler. Tray uygulaması normal kullanıcı olarak çalışır;
  /// bu işlemler için kendini ilgili parametreyle yükseltilmiş (UAC) olarak yeniden başlatır.
  TManagerActions = class
  strict private
    class procedure Execute(const ASwitch: string); static;
    class procedure ImportLegacy; static;
    class procedure InstallService; static;
    class procedure ShowSettings; static;
  public
    /// İşlemi yükseltilmiş (UAC) ayrı bir süreçte başlatır. Kullanıcı UAC penceresinde vazgeçerse False döner.
    class function RunElevated(const ASwitch: string): Boolean; static;
    /// Komut satırında işlem parametresi varsa onu çalıştırır ve True döner (uygulama kapanmalıdır).
    class function HandleCommandLine: Boolean; static;
  end;

const
  C_SWITCH_START    = 'start';
  C_SWITCH_STOP     = 'stop';
  C_SWITCH_RESTART  = 'restart';
  C_SWITCH_SETTINGS = 'settings';
  C_SWITCH_IMPORT   = 'import';
  C_SWITCH_INSTALL  = 'installsvc';

implementation

uses
  Winapi.Windows,
  Winapi.ShellAPI,
  System.SysUtils,
  System.UITypes,
  Vcl.Forms,
  Vcl.Dialogs,
  uApiConsts,
  uApiDatabase,
  uApiRuntime,
  uApiSettings,
  uAuthMigration,
  uServiceControl,
  fManagerSettings;

const
  C_SWITCHES: array [0 .. 5] of string = (C_SWITCH_START, C_SWITCH_STOP, C_SWITCH_RESTART,
    C_SWITCH_SETTINGS, C_SWITCH_IMPORT, C_SWITCH_INSTALL);
  C_SHELL_EXECUTE_MIN_SUCCESS = 32;

class function TManagerActions.RunElevated(const ASwitch: string): Boolean;
var
  LError: DWORD;
  LResult: HINST;
begin
  LResult := ShellExecute(0, 'runas', PChar(ParamStr(0)), PChar('/' + ASwitch), nil, SW_SHOWNORMAL);
  Result  := LResult > C_SHELL_EXECUTE_MIN_SUCCESS;
  if Result then
    Exit;
  LError := GetLastError;
  // Kullanıcı UAC penceresinde vazgeçtiyse hata sayılmaz; False döner.
  if LError <> ERROR_CANCELLED then
    RaiseLastOSError(LError);
end;

class procedure TManagerActions.ShowSettings;
var
  LForm: TfrmManagerSettings;
begin
  LForm := TfrmManagerSettings.Create(nil);
  try
    LForm.ShowModal;
  finally
    LForm.Free;
  end;
end;

class procedure TManagerActions.InstallService;
var
  LExeName: string;
begin
  LExeName := ExtractFilePath(ParamStr(0)) + C_SERVICE_EXE_NAME;
  if not FileExists(LExeName) then
    raise Exception.CreateFmt('Service executable not found: %s', [LExeName]);
  if ShellExecute(0, 'open', PChar(LExeName), '/install', nil, SW_SHOWNORMAL) <= C_SHELL_EXECUTE_MIN_SUCCESS then
    RaiseLastOSError;
end;

class procedure TManagerActions.ImportLegacy;
var
  LCount: Integer;
  LSettings: TApiSettings;
begin
  if MessageDlg('Legacy password values in system.Users will be imported into the new credential table.' + sLineBreak +
    'Only users without a credential record are processed. Continue?', mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  LSettings := TApiSettings.Load(ApiSettingsFileName);
  try
    LSettings.Validate;
  except
    LSettings.Free;
    raise;
  end;
  // Bu noktadan sonra LSettings'in sahibi TApiRuntime'dır.
  TApiRuntime.Initialize(LSettings);
  try
    TApiDatabase.Configure(LSettings);
    LCount := TAuthMigration.ImportLegacyPasswords;
  finally
    TApiRuntime.Finalize;
  end;
  MessageDlg(Format('%d user(s) imported.', [LCount]), mtInformation, [mbOK], 0);
end;

class procedure TManagerActions.Execute(const ASwitch: string);
begin
  if ASwitch = C_SWITCH_START then
    TServiceControl.Start(C_SERVICE_NAME)
  else if ASwitch = C_SWITCH_STOP then
    TServiceControl.Stop(C_SERVICE_NAME)
  else if ASwitch = C_SWITCH_RESTART then
    TServiceControl.Restart(C_SERVICE_NAME)
  else if ASwitch = C_SWITCH_SETTINGS then
    ShowSettings
  else if ASwitch = C_SWITCH_IMPORT then
    ImportLegacy
  else if ASwitch = C_SWITCH_INSTALL then
    InstallService;
end;

class function TManagerActions.HandleCommandLine: Boolean;
var
  LSwitch: string;
begin
  Result := False;
  for LSwitch in C_SWITCHES do
  begin
    if not Result and FindCmdLineSwitch(LSwitch, ['-', '/'], True) then
    begin
      Result := True;
      try
        Execute(LSwitch);
      except
        on E: Exception do
          MessageDlg(E.Message, mtError, [mbOK], 0);
      end;
    end;
  end;
end;

end.
