unit uNotificationSettings;

interface

type
  /// Kullanıcının bildirim ayarları (Workspace > Notification Settings, form 10170; sunucuda
  /// [workspace].[Settings], entity "notificationsettings").
  TNotificationSettingsData = record
    NotifyTaskAssigned: Boolean;
    NotifyTaskCompleted: Boolean;
    NotifyReminders: Boolean;
    /// Yeni ajanda kaydında hatırlatma: başlangıçtan kaç dakika önce; -1 yok.
    DefaultReminderMinutes: Integer;
  end;

  /// Ayarların bellekteki kopyası. İlk istendiğinde sunucudan okunur (eşzamanlı, oturumda bir kez);
  /// okunamazsa varsayılanlar kullanılır ve sonraki istekte yeniden denenir. Ayar ekranı kaydettikten sonra
  /// Update ile, oturum kapanınca Clear ile güncellenir. Yalnızca ana thread'den kullanılır.
  TNotificationSettings = class
  strict private
    class var FData: TNotificationSettingsData;
    class var FLoaded: Boolean;
    class procedure EnsureLoaded; static;
  public
    /// Sunucunun {"items":[{...}]} yanıtından ayarları okur (ekran da kullanır).
    class function Parse(const AJson: string): TNotificationSettingsData; static;
    class function Defaults: TNotificationSettingsData; static;
    class function DefaultReminderMinutes: Integer; static;
    class procedure Update(const AData: TNotificationSettingsData); static;
    class procedure Clear; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  uAppContext,
  uClientLog,
  uJsonHelper;

const
  C_ENTITY_SETTINGS        = 'notificationsettings';
  C_DEFAULT_REMINDER       = 5;   // dakika (037_workspace_notification_settings.sql ile aynı)

class function TNotificationSettings.Defaults: TNotificationSettingsData;
begin
  Result.NotifyTaskAssigned     := True;
  Result.NotifyTaskCompleted    := True;
  Result.NotifyReminders        := True;
  Result.DefaultReminderMinutes := C_DEFAULT_REMINDER;
end;

class function TNotificationSettings.Parse(const AJson: string): TNotificationSettingsData;
var
  LItems: TJSONValue;
  LJson: TJSONValue;
  LRow: TJSONObject;
begin
  Result := Defaults;
  LJson  := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := nil;
    if LJson is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LJson), 'items');
    if (LItems is TJSONArray) and (TJSONArray(LItems).Count > 0) and
      (TJSONArray(LItems).Items[0] is TJSONObject) then
    begin
      LRow := TJSONObject(TJSONArray(LItems).Items[0]);
      Result.NotifyTaskAssigned     := TJsonHelper.Bool(LRow, 'NotifyTaskAssigned');
      Result.NotifyTaskCompleted    := TJsonHelper.Bool(LRow, 'NotifyTaskCompleted');
      Result.NotifyReminders        := TJsonHelper.Bool(LRow, 'NotifyReminders');
      Result.DefaultReminderMinutes := TJsonHelper.Int(LRow, 'DefaultReminderMinutes', C_DEFAULT_REMINDER);
    end;
  finally
    LJson.Free;
  end;
end;

class procedure TNotificationSettings.EnsureLoaded;
begin
  if FLoaded then
    Exit;
  try
    FData   := Parse(TAppContext.Client.EntityList(C_ENTITY_SETTINGS, '{}'));
    FLoaded := True;
  except
    on E: Exception do
    begin
      FData := Defaults;
      TClientLog.Error('Notification settings could not be loaded: ' + E.Message);
    end;
  end;
end;

class function TNotificationSettings.DefaultReminderMinutes: Integer;
begin
  EnsureLoaded;
  Result := FData.DefaultReminderMinutes;
end;

class procedure TNotificationSettings.Update(const AData: TNotificationSettingsData);
begin
  FData   := AData;
  FLoaded := True;
end;

class procedure TNotificationSettings.Clear;
begin
  FData   := Defaults;
  FLoaded := False;
end;

end.
