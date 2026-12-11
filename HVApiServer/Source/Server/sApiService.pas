{******************************************************************************}
{      HappyVerse API Server - Windows servisi                                 }
{                                                                              }
{      Kurulum      : HVApiService.exe /install     (yönetici olarak)          }
{      Kaldırma     : HVApiService.exe /uninstall                              }
{      Hata ayıklama: HVApiService.exe /debug       (servis kurmadan çalışır)  }
{******************************************************************************}

unit sApiService;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  Vcl.SvcMgr,
  uApiHost;

type
  THVApiService = class(TService)
    procedure ServiceStart(Sender: TService; var Started: Boolean);
    procedure ServiceStop(Sender: TService; var Stopped: Boolean);
    procedure ServiceShutdown(Sender: TService);
    procedure ServiceAfterInstall(Sender: TService);
  strict private
    FHost: TApiHost;
    procedure StopHost;
  public
    function GetServiceController: TServiceController; override;
  end;

var
  // Vcl.SvcMgr servis nesnesini bu değişken üzerinden yönetir (framework gereği).
  HVApiService: THVApiService;

/// Servis olarak kurmadan, aynı başlatma kodunu ön planda çalıştırır.
procedure RunInDebugMode;

implementation

{$R *.dfm}

uses
  System.Win.Registry,
  uApiConsts,
  uApiLog;

procedure ServiceController(CtrlCode: DWORD); stdcall;
begin
  HVApiService.Controller(CtrlCode);
end;

function THVApiService.GetServiceController: TServiceController;
begin
  Result := ServiceController;
end;

procedure THVApiService.ServiceStart(Sender: TService; var Started: Boolean);
begin
  Started := False;
  try
    FHost := TApiHost.Create;
    FHost.Start;
    Started := True;
  except
    on E: Exception do
    begin
      TApiLog.Error('Service could not be started: ' + E.ClassName + ': ' + E.Message);
      LogMessage('Start failed: ' + E.Message, EVENTLOG_ERROR_TYPE);
      FreeAndNil(FHost);
    end;
  end;
end;

procedure THVApiService.StopHost;
begin
  if FHost = nil then
    Exit;
  FHost.Stop;
  FreeAndNil(FHost);
end;

procedure THVApiService.ServiceStop(Sender: TService; var Stopped: Boolean);
begin
  StopHost;
  Stopped := True;
end;

procedure THVApiService.ServiceShutdown(Sender: TService);
begin
  StopHost;
end;

procedure THVApiService.ServiceAfterInstall(Sender: TService);
var
  LRegistry: TRegistry;
begin
  LRegistry := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    LRegistry.RootKey := HKEY_LOCAL_MACHINE;
    if LRegistry.OpenKey('\SYSTEM\CurrentControlSet\Services\' + Name, False) then
    begin
      LRegistry.WriteString('Description', C_SERVICE_DESCRIPTION);
      LRegistry.CloseKey;
    end;
  finally
    LRegistry.Free;
  end;
end;

procedure RunInDebugMode;
var
  LHost: TApiHost;
  LMutex: THandle;
begin
  LMutex := CreateMutex(nil, False, C_DEBUG_MUTEX_NAME);
  LHost  := TApiHost.Create;
  try
    try
      LHost.Start;
      MessageBox(0, 'HVApiService is running in debug mode.'#13#10'Press OK to stop.',
        C_SERVICE_NAME, MB_OK or MB_ICONINFORMATION);
    except
      on E: Exception do
      begin
        TApiLog.Error('Debug run failed: ' + E.ClassName + ': ' + E.Message);
        MessageBox(0, PChar(E.Message), C_SERVICE_NAME, MB_OK or MB_ICONERROR);
      end;
    end;
  finally
    LHost.Free;
    if LMutex <> 0 then
      CloseHandle(LMutex);
  end;
end;

end.
