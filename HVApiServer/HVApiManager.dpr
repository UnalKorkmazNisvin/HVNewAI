program HVApiManager;

uses
  Winapi.Windows,
  Vcl.Forms,
  uApiConsts in 'Source\Core\uApiConsts.pas',
  uApiClientAddress in 'Source\Core\uApiClientAddress.pas',
  uApiLog in 'Source\Core\uApiLog.pas',
  uApiCrypto in 'Source\Core\uApiCrypto.pas',
  uApiDpapi in 'Source\Core\uApiDpapi.pas',
  uApiPassword in 'Source\Core\uApiPassword.pas',
  uApiSettings in 'Source\Core\uApiSettings.pas',
  uApiDatabase in 'Source\Core\uApiDatabase.pas',
  uApiStoredProc in 'Source\Core\uApiStoredProc.pas',
  uApiRuntime in 'Source\Core\uApiRuntime.pas',
  uTranslation in 'Source\Core\uTranslation.pas',
  uAiClaude in 'Source\Core\uAiClaude.pas',
  uAuthRepository in 'Source\Server\uAuthRepository.pas',
  uAuthMigration in 'Source\Server\uAuthMigration.pas',
  uApiKeys in 'Source\Core\uApiKeys.pas',
  uApiKeyRepository in 'Source\Server\uApiKeyRepository.pas',
  uServiceControl in 'Source\Manager\uServiceControl.pas',
  uManagerActions in 'Source\Manager\uManagerActions.pas',
  fManagerSettings in 'Source\Manager\fManagerSettings.pas' {frmManagerSettings},
  fManagerApiKeys in 'Source\Manager\fManagerApiKeys.pas' {frmManagerApiKeys},
  fManagerMain in 'Source\Manager\fManagerMain.pas' {frmManagerMain};

{$R *.res}

const
  C_MUTEX_NAME = 'Local\HVApiManager.Tray';

var
  LMutex: THandle;

begin
  Application.Initialize;
  Application.Title := 'HappyVerse API Manager';

  // Yükseltilmiş yardımcı çağrı (/start, /stop, /restart, /settings, /import, /installsvc, /apikeys):
  // işlemi yapar ve kapanır; bildirim alanı simgesi oluşturmaz.
  if TManagerActions.HandleCommandLine then
    Exit;

  // Oturum başına tek bildirim alanı simgesi.
  LMutex := CreateMutex(nil, True, C_MUTEX_NAME);
  if (LMutex = 0) or (GetLastError = ERROR_ALREADY_EXISTS) then
    Exit;
  try
    Application.MainFormOnTaskbar := False;
    Application.ShowMainForm      := False;
    Application.CreateForm(TfrmManagerMain, frmManagerMain);
    Application.Run;
  finally
    CloseHandle(LMutex);
  end;
end.
