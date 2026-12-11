unit uNotificationDispatcher;

interface

uses
  System.Classes,
  System.SyncObjs;

type
  /// Bildirimlerin arka plan döngüsü (Workspace > Notifications). Servisle birlikte başlar ve durur.
  ///
  /// Her turda [workspace].[DispatchNotifications] çağrılır: yordam zamanı gelen ajanda hatırlatmalarını
  /// bildirim olarak yazar ve henüz duyurulmamış bütün bildirimleri duyuruldu işaretler; dönen kullanıcılara
  /// anlık olay ({"type":"notification"}) gönderilir (uRealtimeHub). İstemci olayı alınca okunmamış sayısını
  /// ve listeyi REST'ten çeker (push / pull kuralı). Anlık bildirim kapalıysa bildirimler yine yazılır;
  /// istemci onları ekran açılınca görür.
  ///
  /// Tur aralığı C_INTERVAL_MS'dir; iş ve ajanda kaydından sonra Wake ile tur hemen başlar (iş bildirimi
  /// beklemeden gider). Veritabanı hatası döngüyü durdurmaz: ilk hata loglanır, düzelince bir kez daha
  /// loglanır (aradaki turlar log dosyasını doldurmaz).
  TNotificationDispatcher = class(TThread)
  strict private
    class var FInstance: TNotificationDispatcher;
    FFailed: Boolean;
    FWakeEvent: TEvent;
    procedure DispatchOnce;
  protected
    procedure Execute; override;
    procedure TerminatedSet; override;
  public
    constructor Create;
    destructor Destroy; override;
    /// Döngüyü başlatır (zaten çalışıyorsa bir şey yapmaz).
    class procedure Launch; static;
    /// Döngüyü durdurur ve sürmekte olan turun bitmesini bekler.
    class procedure Shutdown; static;
    /// Sıradaki turu beklemeden başlatır (REST istek thread'lerinden çağrılabilir; exception fırlatmaz).
    class procedure Wake; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  FireDAC.Comp.Client,
  uApiDatabase,
  uApiLog,
  uApiStoredProc,
  uRealtimeHub;

const
  C_INTERVAL_MS        = 15000;
  C_SCHEMA             = 'workspace';
  C_PROC_DISPATCH      = 'DispatchNotifications';
  C_EVENT_NOTIFICATION = '{"type":"notification"}';

{ TNotificationDispatcher }

constructor TNotificationDispatcher.Create;
begin
  inherited Create(True);
  FreeOnTerminate := False;
  // Otomatik sıfırlanan olay: Wake bir turu tetikler.
  FWakeEvent := TEvent.Create(nil, False, False, '');
end;

destructor TNotificationDispatcher.Destroy;
begin
  // inherited Terminate + WaitFor yapar (TerminatedSet olayı tetikler); olay ondan sonra serbest kalır.
  inherited;
  FWakeEvent.Free;
end;

class procedure TNotificationDispatcher.Launch;
begin
  if FInstance <> nil then
    Exit;
  FInstance := TNotificationDispatcher.Create;
  FInstance.Start;
end;

class procedure TNotificationDispatcher.Shutdown;
begin
  FreeAndNil(FInstance);
end;

class procedure TNotificationDispatcher.Wake;
var
  LInstance: TNotificationDispatcher;
begin
  LInstance := FInstance;
  if LInstance <> nil then
    LInstance.FWakeEvent.SetEvent;
end;

procedure TNotificationDispatcher.TerminatedSet;
begin
  inherited;
  FWakeEvent.SetEvent;
end;

procedure TNotificationDispatcher.Execute;
begin
  NameThreadForDebugging('NotificationDispatcher');
  while not Terminated do
  begin
    DispatchOnce;
    if not Terminated then
      FWakeEvent.WaitFor(C_INTERVAL_MS);
  end;
end;

procedure TNotificationDispatcher.DispatchOnce;
var
  LConnection: TFDConnection;
  LProc: TFDStoredProc;
  LUsers: TList<Integer>;
begin
  LUsers := TList<Integer>.Create;
  try
    try
      LConnection := TApiDatabase.NewConnection;
      try
        LProc := TApiStoredProc.New(LConnection, C_SCHEMA, C_PROC_DISPATCH);
        try
          LProc.Open;
          while not LProc.Eof do
          begin
            LUsers.Add(LProc.Fields[0].AsInteger);
            LProc.Next;
          end;
        finally
          LProc.Free;
        end;
      finally
        LConnection.Free;
      end;
      if FFailed then
      begin
        FFailed := False;
        TApiLog.Info('Notifications: dispatching works again.');
      end;
    except
      on E: Exception do
      begin
        if not FFailed then
          TApiLog.Error('Notifications: dispatching failed: ' + E.ClassName + ': ' + E.Message);
        FFailed := True;
      end;
    end;
    if LUsers.Count > 0 then
    begin
      TApiLog.Debug(Format('Notifications: dispatched. Users=%d', [LUsers.Count]));
      TRealtimeHub.NotifyUsers(LUsers.ToArray, C_EVENT_NOTIFICATION);
    end;
  finally
    LUsers.Free;
  end;
end;

end.
