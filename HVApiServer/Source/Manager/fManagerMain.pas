unit fManagerMain;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Menus,
  Vcl.ExtCtrls;

type
  /// Görünmeyen ana form: bildirim alanı simgesi ve menüsü. Servisin kendisi Session 0'da
  /// çalıştığı için simge gösteremez; bu uygulama kullanıcı oturumunda ayrı çalışır.
  TfrmManagerMain = class(TForm)
    trayMain: TTrayIcon;
    pmTray: TPopupMenu;
    miStatus: TMenuItem;
    miSep1: TMenuItem;
    miStart: TMenuItem;
    miStop: TMenuItem;
    miRestart: TMenuItem;
    miInstall: TMenuItem;
    miSep2: TMenuItem;
    miSettings: TMenuItem;
    miApiKeys: TMenuItem;
    miImportLegacy: TMenuItem;
    miOpenLogs: TMenuItem;
    miSep3: TMenuItem;
    miExit: TMenuItem;
    tmrStatus: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure tmrStatusTimer(Sender: TObject);
    procedure miStartClick(Sender: TObject);
    procedure miStopClick(Sender: TObject);
    procedure miRestartClick(Sender: TObject);
    procedure miInstallClick(Sender: TObject);
    procedure miSettingsClick(Sender: TObject);
    procedure miApiKeysClick(Sender: TObject);
    procedure miImportLegacyClick(Sender: TObject);
    procedure miOpenLogsClick(Sender: TObject);
    procedure miExitClick(Sender: TObject);
  strict private
    function ShouldAutoStart: Boolean;
    procedure RefreshStatus;
    procedure RunAction(const ASwitch: string);
  end;

var
  // VCL ana formu Application.CreateForm ile bu değişkene atanır (framework gereği).
  frmManagerMain: TfrmManagerMain;

implementation

{$R *.dfm}

uses
  Winapi.ShellAPI,
  Winapi.WinSvc,
  System.UITypes,
  Vcl.Dialogs,
  uApiConsts,
  uManagerActions,
  uServiceControl;

procedure TfrmManagerMain.FormCreate(Sender: TObject);
begin
  trayMain.Icon.Assign(Application.Icon);
  RefreshStatus;
  if ShouldAutoStart then
    RunAction(C_SWITCH_START);
end;

// Yönetim uygulaması açıldığında servis kurulu ve durmuşsa kendiliğinden başlatılır.
// Debug çalışmasında başlatılmaz: uygulama DEBUG yapılandırmasıyla derlendiyse, IDE'de
// hata ayıklayıcı altında çalışıyorsa ya da HVApiService.exe /debug açıksa.
function TfrmManagerMain.ShouldAutoStart: Boolean;
{$IFNDEF DEBUG}
var
  LMutex: THandle;
{$ENDIF}
begin
{$IFDEF DEBUG}
  Result := False;
{$ELSE}
  Result := False;
  if DebugHook <> 0 then
    Exit;
  LMutex := OpenMutex(SYNCHRONIZE, False, C_DEBUG_MUTEX_NAME);
  if LMutex <> 0 then
  begin
    CloseHandle(LMutex);
    Exit;
  end;
  try
    Result := TServiceControl.TryQueryState(C_SERVICE_NAME) = SERVICE_STOPPED;
  except
    on E: Exception do
      // Durum okunamıyorsa başlatma denenmez; hata durum satırında zaten görünür.
      Result := False;
  end;
{$ENDIF}
end;

procedure TfrmManagerMain.RefreshStatus;
var
  LState: DWORD;
  LText: string;
begin
  try
    LState := TServiceControl.TryQueryState(C_SERVICE_NAME);
    LText  := TServiceControl.StateText(LState);
  except
    on E: Exception do
    begin
      LState := C_SERVICE_NOT_INSTALLED;
      LText  := 'Status could not be read: ' + E.Message;
    end;
  end;
  miStatus.Caption  := 'Status: ' + LText;
  trayMain.Hint     := C_SERVICE_DISPLAY_NAME + ' - ' + LText;
  miStart.Enabled   := LState = SERVICE_STOPPED;
  miStop.Enabled    := LState = SERVICE_RUNNING;
  miRestart.Enabled := LState = SERVICE_RUNNING;
  miInstall.Visible := LState = C_SERVICE_NOT_INSTALLED;
end;

procedure TfrmManagerMain.RunAction(const ASwitch: string);
begin
  try
    TManagerActions.RunElevated(ASwitch);
  except
    on E: Exception do
      MessageDlg(E.Message, mtError, [mbOK], 0);
  end;
end;

procedure TfrmManagerMain.tmrStatusTimer(Sender: TObject);
begin
  RefreshStatus;
end;

procedure TfrmManagerMain.miStartClick(Sender: TObject);
begin
  RunAction(C_SWITCH_START);
end;

procedure TfrmManagerMain.miStopClick(Sender: TObject);
begin
  RunAction(C_SWITCH_STOP);
end;

procedure TfrmManagerMain.miRestartClick(Sender: TObject);
begin
  RunAction(C_SWITCH_RESTART);
end;

procedure TfrmManagerMain.miInstallClick(Sender: TObject);
begin
  RunAction(C_SWITCH_INSTALL);
end;

procedure TfrmManagerMain.miSettingsClick(Sender: TObject);
begin
  RunAction(C_SWITCH_SETTINGS);
end;

procedure TfrmManagerMain.miApiKeysClick(Sender: TObject);
begin
  RunAction(C_SWITCH_APIKEYS);
end;

procedure TfrmManagerMain.miImportLegacyClick(Sender: TObject);
begin
  RunAction(C_SWITCH_IMPORT);
end;

procedure TfrmManagerMain.miOpenLogsClick(Sender: TObject);
begin
  if not DirectoryExists(ApiLogFolder) then
  begin
    MessageDlg('Log folder has not been created yet: ' + ApiLogFolder, mtInformation, [mbOK], 0);
    Exit;
  end;
  ShellExecute(0, 'open', PChar(ApiLogFolder), nil, nil, SW_SHOWNORMAL);
end;

// Çıkışta çalışan servis de durdurulur. Durdurma yönetici yetkisi ister; kullanıcı UAC penceresinde
// vazgeçerse ya da durdurma başlatılamazsa uygulama açık kalır. Windows oturumu kapatılırken bu
// işleyici çalışmaz, yani oturum kapatmak servisi durdurmaz.
procedure TfrmManagerMain.miExitClick(Sender: TObject);
var
  LState: DWORD;
begin
  try
    LState := TServiceControl.TryQueryState(C_SERVICE_NAME);
    if (LState = SERVICE_RUNNING) or (LState = SERVICE_START_PENDING) then
    begin
      if not TManagerActions.RunElevated(C_SWITCH_STOP) then
        Exit;
    end;
  except
    on E: Exception do
    begin
      MessageDlg(E.Message, mtError, [mbOK], 0);
      Exit;
    end;
  end;
  Application.Terminate;
end;

end.
