unit fNotificationSettings;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Mask,
  RzEdit,
  RzSpnEdt,
  uNotificationSettings;

type
  /// Bildirim ayarları ekranı (Workspace > Notification Settings, form 10170). Modülün sağ tarafına gömülür.
  /// Kullanıcı yalnızca kendi ayarlarını görür ve değiştirir: hangi bildirimleri alacağı (iş ataması, açtığı
  /// işin tamamlanması, ajanda hatırlatmaları) ve yeni ajanda kaydındaki varsayılan hatırlatma süresi.
  /// Veri REST'ten okunur ve yazılır (entity "notificationsettings"); Save, formun Update yetkisine bağlıdır.
  /// Kayıttan sonra bellekteki kopya (TNotificationSettings) güncellenir. Formun Tag değeri FormID'dir.
  TfrmNotificationSettings = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    pnlBody: TPanel;
    chkTaskAssigned: TCheckBox;
    chkTaskCompleted: TCheckBox;
    chkReminders: TCheckBox;
    lblReminder: TLabel;
    spnReminder: TRzSpinEdit;
    btnSave: TButton;
    procedure btnSaveClick(Sender: TObject);
  strict private
    FBusy: Boolean;
    procedure LoadSettings;
    procedure RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
    procedure SetBusy(ABusy: Boolean);
    procedure SettingsLoaded(const AJson: string; const AError: string);
    procedure SettingsSaved(const AData: TNotificationSettingsData; const AError: string);
    procedure Setup(AFormID: Integer; const ATitle: string);
    procedure ShowSettings(const AData: TNotificationSettingsData);
  public
    /// Ekranı AParent içine gömülü açar. Dönen formun sahibi AParent'tır; çağıran, Busy True iken formu
    /// serbest bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; AFormID: Integer;
      const ATitle: string): TfrmNotificationSettings; static;
    /// Sunucudan yanıt bekleniyor.
    property Busy: Boolean read FBusy;
  end;

implementation

{$R *.dfm}

uses
  System.Threading,
  uApiClient,
  uAppContext,
  uAppTheme,
  uLiveForms,
  uLocalizer,
  uNavPane,
  uUserGrants;

const
  C_ENTITY_SETTINGS = 'notificationsettings';
  C_CAP_LOADING     = 23713;   // Loading... (035)

{ TfrmNotificationSettings }

class function TfrmNotificationSettings.CreateEmbedded(AParent: TWinControl; AFormID: Integer;
  const ATitle: string): TfrmNotificationSettings;
begin
  Result := TfrmNotificationSettings.Create(AParent);
  try
    Result.BorderStyle := bsNone;
    Result.Parent      := AParent;
    Result.Align       := alClient;
    Result.Setup(AFormID, ATitle);
    Result.Visible := True;
  except
    Result.Free;
    raise;
  end;
end;

procedure TfrmNotificationSettings.Setup(AFormID: Integer; const ATitle: string);
begin
  // Tag = FormID: başlık ve yetki bu numaradan gelir.
  Tag := AFormID;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlBody, C_NAV_COLOR_CONTENT);
  lblTitle.Caption   := ATitle;
  lblInfo.Font.Color := C_NAV_COLOR_SUBTLE;
  ShowSettings(TNotificationSettings.Defaults);
  LoadSettings;
end;

procedure TfrmNotificationSettings.SetBusy(ABusy: Boolean);
var
  LCanSave: Boolean;
begin
  FBusy    := ABusy;
  LCanSave := not ABusy and TUserGrants.Can(Integer(Tag), gaUpdate);
  btnSave.Enabled          := LCanSave;
  chkTaskAssigned.Enabled  := LCanSave;
  chkTaskCompleted.Enabled := LCanSave;
  chkReminders.Enabled     := LCanSave;
  spnReminder.Enabled      := LCanSave;
end;

// İş arka planda yapılır; sonuç (metin, hata) ana thread'de ADone'a verilir.
procedure TfrmNotificationSettings.RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
var
  LSelf: TfrmNotificationSettings;
  LTicket: Integer;
begin
  LSelf := Self;
  SetBusy(True);
  LTicket := TLiveForms.Ticket(Self);
  TTask.Run(
    procedure
    var
      LError: string;
      LResult: string;
    begin
      LError  := '';
      LResult := '';
      try
        LResult := AWork();
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          // Form yanıt beklenirken serbest kaldıysa sonuç atılır.
          if TLiveForms.IsLive(LTicket) then
          begin
            LSelf.SetBusy(False);
            ADone(LResult, LError);
          end;
        end);
    end);
end;

procedure TfrmNotificationSettings.ShowSettings(const AData: TNotificationSettingsData);
begin
  chkTaskAssigned.Checked  := AData.NotifyTaskAssigned;
  chkTaskCompleted.Checked := AData.NotifyTaskCompleted;
  chkReminders.Checked     := AData.NotifyReminders;
  spnReminder.Value        := AData.DefaultReminderMinutes;
end;

procedure TfrmNotificationSettings.LoadSettings;
var
  LClient: THVApiClient;
  LSelf: TfrmNotificationSettings;
begin
  LClient := TAppContext.Client;
  LSelf   := Self;
  lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_SETTINGS, '{}');
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.SettingsLoaded(AJson, AError);
    end);
end;

procedure TfrmNotificationSettings.SettingsLoaded(const AJson: string; const AError: string);
var
  LData: TNotificationSettingsData;
begin
  if AError <> '' then
    lblInfo.Caption := AError
  else
  begin
    lblInfo.Caption := '';
    LData := TNotificationSettings.Parse(AJson);
    TNotificationSettings.Update(LData);
    ShowSettings(LData);
  end;
end;

// Kayıt: CREATE ve UPDATE sunucuda aynıdır (kullanıcının kendi satırı); anahtar gönderilmez (Id 0).
procedure TfrmNotificationSettings.btnSaveClick(Sender: TObject);
var
  LClient: THVApiClient;
  LData: TNotificationSettingsData;
  LJson: string;
  LSelf: TfrmNotificationSettings;
begin
  if FBusy then
    Exit;
  LData.NotifyTaskAssigned     := chkTaskAssigned.Checked;
  LData.NotifyTaskCompleted    := chkTaskCompleted.Checked;
  LData.NotifyReminders        := chkReminders.Checked;
  LData.DefaultReminderMinutes := Round(spnReminder.Value);
  LJson := Format('{"NotifyTaskAssigned":%d,"NotifyTaskCompleted":%d,"NotifyReminders":%d,' +
    '"DefaultReminderMinutes":%d}', [Ord(LData.NotifyTaskAssigned), Ord(LData.NotifyTaskCompleted),
    Ord(LData.NotifyReminders), LData.DefaultReminderMinutes]);
  LClient := TAppContext.Client;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(C_ENTITY_SETTINGS, 0, LJson));
    end,
    procedure(AResult: string; AError: string)
    begin
      LSelf.SettingsSaved(LData, AError);
    end);
end;

procedure TfrmNotificationSettings.SettingsSaved(const AData: TNotificationSettingsData; const AError: string);
begin
  if AError <> '' then
    lblInfo.Caption := AError
  else
  begin
    TNotificationSettings.Update(AData);
    lblInfo.Caption := TLocalizer.Text('Common.Saved', 'Saved.');
  end;
end;

end.
