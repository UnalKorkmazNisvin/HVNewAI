unit fManagerSettings;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  uApiSettings, Vcl.Mask;

type
  /// Servis ayarları. Yükseltilmiş (yönetici) süreçte açılır; kaydedince servisi yeniden başlatmayı önerir.
  TfrmManagerSettings = class(TForm)
    pcSettings: TPageControl;
    tsServer: TTabSheet;
    tsDatabase: TTabSheet;
    tsAuth: TTabSheet;
    edtBaseUrl: TLabeledEdit;
    chkCors: TCheckBox;
    chkSwagger: TCheckBox;
    lblLogLevel: TLabel;
    cbxLogLevel: TComboBox;
    chkRequestLog: TCheckBox;
    edtSlowRequestMs: TLabeledEdit;
    edtLogRetentionDays: TLabeledEdit;
    edtRateLimit: TLabeledEdit;
    edtAuthRateLimit: TLabeledEdit;
    edtDbServer: TLabeledEdit;
    edtDbName: TLabeledEdit;
    chkDbOsAuth: TCheckBox;
    chkDbTrustCert: TCheckBox;
    edtDbUser: TLabeledEdit;
    edtDbPassword: TLabeledEdit;
    edtDbPoolMax: TLabeledEdit;
    btnTestDb: TButton;
    edtAccessMinutes: TLabeledEdit;
    edtRefreshDesktopDays: TLabeledEdit;
    edtRefreshWebHours: TLabeledEdit;
    edtRefreshMobileDays: TLabeledEdit;
    edtLockThreshold: TLabeledEdit;
    edtLockMinutes: TLabeledEdit;
    edtPbkdf2Iterations: TLabeledEdit;
    edtMinPasswordLength: TLabeledEdit;
    lblLegacyFormat: TLabel;
    cbxLegacyFormat: TComboBox;
    btnNewJwtSecret: TButton;
    lblJwtState: TLabel;
    tsTranslate: TTabSheet;
    lblTranslateInfo: TLabel;
    lblTranslateState: TLabel;
    edtTranslateEndpoint: TLabeledEdit;
    edtTranslateRegion: TLabeledEdit;
    edtTranslateKey: TLabeledEdit;
    edtTranslateTimeout: TLabeledEdit;
    btnTestTranslate: TButton;
    btnClearTranslateKey: TButton;
    tsAi: TTabSheet;
    lblAiInfo: TLabel;
    lblAiEffort: TLabel;
    lblAiState: TLabel;
    edtAiKey: TLabeledEdit;
    edtAiModel: TLabeledEdit;
    edtAiFactsheetModel: TLabeledEdit;
    cbxAiEffort: TComboBox;
    edtAiTimeout: TLabeledEdit;
    edtAiToolRounds: TLabeledEdit;
    edtAiPerMinute: TLabeledEdit;
    edtAiKnowledgeFolder: TLabeledEdit;
    chkAiFallback: TCheckBox;
    btnTestAi: TButton;
    btnClearAiKey: TButton;
    tsMail: TTabSheet;
    lblMailInfo: TLabel;
    lblMailState: TLabel;
    edtMailKey: TLabeledEdit;
    edtMailSender: TLabeledEdit;
    edtCompanyName: TLabeledEdit;
    edtMailTemplateNew: TLabeledEdit;
    edtMailTemplateCancelled: TLabeledEdit;
    btnClearMailKey: TButton;
    edtMailTestAddress: TLabeledEdit;
    chkMailToHotels: TCheckBox;
    tsPortal: TTabSheet;
    lblPortalInfo: TLabel;
    edtPortalUrl: TLabeledEdit;
    edtPortalProxies: TLabeledEdit;
    edtTrustedProxies: TLabeledEdit;
    btnSave: TButton;
    btnCancel: TButton;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure btnSaveClick(Sender: TObject);
    procedure btnTestDbClick(Sender: TObject);
    procedure btnNewJwtSecretClick(Sender: TObject);
    procedure btnTestTranslateClick(Sender: TObject);
    procedure btnClearTranslateKeyClick(Sender: TObject);
    procedure btnTestAiClick(Sender: TObject);
    procedure btnClearAiKeyClick(Sender: TObject);
    procedure btnClearMailKeyClick(Sender: TObject);
  strict private
    FSettings: TApiSettings;
    function ReadInt(AEdit: TLabeledEdit; AMin: Integer; AMax: Integer): Integer;
    procedure LoadToControls;
    procedure ReadFromControls;
    procedure RestartServiceIfRunning;
    procedure UpdateJwtState;
    procedure UpdateTranslateState;
    procedure UpdateAiState;
    procedure UpdateMailState;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows,
  Winapi.WinSvc,
  System.UITypes,
  Vcl.Dialogs,
  uApiConsts,
  uApiDatabase,
  uServiceControl,
  uTranslation,
  uAiClaude;

const
  C_TRANSLATE_TEST_TEXT = 'Reservation';
  C_TRANSLATE_TEST_FROM = 'EN';
  C_TRANSLATE_TEST_TO   = 'TR';
  C_AI_TEST_SYSTEM      = 'This is a connection test.';
  C_AI_TEST_QUESTION    = 'Reply with the single word OK.';
  C_AI_TEST_MAX_TOKENS  = 1024;

procedure TfrmManagerSettings.FormCreate(Sender: TObject);
begin
  if FileExists(ApiSettingsFileName) then
    FSettings := TApiSettings.Load(ApiSettingsFileName)
  else
  begin
    FSettings := TApiSettings.Create;
    FSettings.GenerateJwtSecret;
  end;
  edtDbPassword.TextHint := 'Type to change';
  edtTranslateKey.TextHint := 'Type to change';
  edtAiKey.TextHint := 'Type to change';
  edtMailKey.TextHint := 'Type to change';
  LoadToControls;
end;

procedure TfrmManagerSettings.FormDestroy(Sender: TObject);
begin
  FSettings.Free;
end;

procedure TfrmManagerSettings.LoadToControls;
begin
  edtBaseUrl.Text            := FSettings.BaseUrl;
  chkCors.Checked            := FSettings.CorsEnabled;
  chkSwagger.Checked         := FSettings.SwaggerEnabled;
  cbxLogLevel.ItemIndex      := cbxLogLevel.Items.IndexOf(UpperCase(FSettings.LogLevel));
  chkRequestLog.Checked      := FSettings.RequestLog;
  edtSlowRequestMs.Text      := IntToStr(FSettings.SlowRequestMs);
  edtLogRetentionDays.Text   := IntToStr(FSettings.LogRetentionDays);
  edtRateLimit.Text          := IntToStr(FSettings.RateLimitPerMinute);
  edtAuthRateLimit.Text      := IntToStr(FSettings.AuthRateLimitPerMinute);
  edtDbServer.Text           := FSettings.DbServer;
  edtDbName.Text             := FSettings.DbName;
  chkDbOsAuth.Checked        := FSettings.DbOsAuth;
  chkDbTrustCert.Checked     := FSettings.DbTrustServerCertificate;
  edtDbUser.Text             := FSettings.DbUser;
  edtDbPassword.Text         := '';
  edtDbPoolMax.Text          := IntToStr(FSettings.DbPoolMax);
  edtAccessMinutes.Text      := IntToStr(FSettings.AccessTokenMinutes);
  edtRefreshDesktopDays.Text := IntToStr(FSettings.RefreshDesktopDays);
  edtRefreshWebHours.Text    := IntToStr(FSettings.RefreshWebHours);
  edtRefreshMobileDays.Text  := IntToStr(FSettings.RefreshMobileDays);
  edtLockThreshold.Text      := IntToStr(FSettings.LockThreshold);
  edtLockMinutes.Text        := IntToStr(FSettings.LockMinutes);
  edtPbkdf2Iterations.Text   := IntToStr(FSettings.Pbkdf2Iterations);
  edtMinPasswordLength.Text  := IntToStr(FSettings.MinPasswordLength);
  cbxLegacyFormat.ItemIndex  := cbxLegacyFormat.Items.IndexOf(LowerCase(FSettings.LegacyMd5Format));
  edtTranslateEndpoint.Text  := FSettings.TranslateEndpoint;
  edtTranslateRegion.Text    := FSettings.TranslateRegion;
  edtTranslateKey.Text       := '';
  edtTranslateTimeout.Text   := IntToStr(FSettings.TranslateTimeoutSeconds);
  edtAiKey.Text              := '';
  edtAiModel.Text            := FSettings.AiModel;
  edtAiFactsheetModel.Text   := FSettings.AiFactsheetModel;
  cbxAiEffort.ItemIndex      := cbxAiEffort.Items.IndexOf(LowerCase(FSettings.AiEffort));
  edtAiTimeout.Text          := IntToStr(FSettings.AiTimeoutSeconds);
  edtAiToolRounds.Text       := IntToStr(FSettings.AiMaxToolRounds);
  edtAiPerMinute.Text        := IntToStr(FSettings.AiRequestsPerMinute);
  edtAiKnowledgeFolder.Text  := FSettings.AiKnowledgeFolder;
  chkAiFallback.Checked      := FSettings.AiServerFallback;
  edtMailKey.Text            := '';
  edtMailSender.Text         := FSettings.MailSender;
  edtCompanyName.Text           := FSettings.CompanyName;
  edtMailTemplateNew.Text       := FSettings.MailTemplateNew;
  edtMailTemplateCancelled.Text := FSettings.MailTemplateCancelled;
  edtMailTestAddress.Text       := FSettings.MailTestAddress;
  chkMailToHotels.Checked       := FSettings.MailToHotels;
  edtPortalUrl.Text             := FSettings.PortalUrl;
  edtPortalProxies.Text         := FSettings.PortalProxies;
  edtTrustedProxies.Text        := FSettings.TrustedProxies;
  UpdateJwtState;
  UpdateTranslateState;
  UpdateAiState;
  UpdateMailState;
end;

function TfrmManagerSettings.ReadInt(AEdit: TLabeledEdit; AMin: Integer; AMax: Integer): Integer;
begin
  Result := StrToIntDef(Trim(AEdit.Text), AMin - 1);
  if (Result < AMin) or (Result > AMax) then
    raise EApiSettings.CreateFmt('"%s" must be a number between %d and %d',
      [AEdit.EditLabel.Caption, AMin, AMax]);
end;

procedure TfrmManagerSettings.ReadFromControls;
begin
  FSettings.BaseUrl            := Trim(edtBaseUrl.Text);
  FSettings.CorsEnabled        := chkCors.Checked;
  FSettings.SwaggerEnabled     := chkSwagger.Checked;
  FSettings.LogLevel           := cbxLogLevel.Text;
  FSettings.RequestLog         := chkRequestLog.Checked;
  FSettings.SlowRequestMs      := ReadInt(edtSlowRequestMs, 0, 600000);
  FSettings.LogRetentionDays   := ReadInt(edtLogRetentionDays, 0, 3650);
  FSettings.RateLimitPerMinute := ReadInt(edtRateLimit, 0, 100000);
  FSettings.AuthRateLimitPerMinute := ReadInt(edtAuthRateLimit, 0, 100000);
  FSettings.DbServer           := Trim(edtDbServer.Text);
  FSettings.DbName             := Trim(edtDbName.Text);
  FSettings.DbOsAuth           := chkDbOsAuth.Checked;
  FSettings.DbTrustServerCertificate := chkDbTrustCert.Checked;
  FSettings.DbUser             := Trim(edtDbUser.Text);
  // Parola kutusu boş bırakılırsa kayıtlı parola korunur.
  if edtDbPassword.Text <> '' then
    FSettings.DbPassword := edtDbPassword.Text;
  FSettings.DbPoolMax          := ReadInt(edtDbPoolMax, 5, 1000);
  FSettings.AccessTokenMinutes := ReadInt(edtAccessMinutes, 1, 120);
  FSettings.RefreshDesktopDays := ReadInt(edtRefreshDesktopDays, 1, 365);
  FSettings.RefreshWebHours    := ReadInt(edtRefreshWebHours, 1, 720);
  FSettings.RefreshMobileDays  := ReadInt(edtRefreshMobileDays, 1, 365);
  FSettings.LockThreshold      := ReadInt(edtLockThreshold, 3, 100);
  FSettings.LockMinutes        := ReadInt(edtLockMinutes, 1, 1440);
  FSettings.Pbkdf2Iterations   := ReadInt(edtPbkdf2Iterations, 100000, 10000000);
  FSettings.MinPasswordLength  := ReadInt(edtMinPasswordLength, 8, 128);
  FSettings.LegacyMd5Format    := cbxLegacyFormat.Text;
  FSettings.TranslateEndpoint  := Trim(edtTranslateEndpoint.Text);
  FSettings.TranslateRegion    := Trim(edtTranslateRegion.Text);
  // Anahtar kutusu boş bırakılırsa kayıtlı anahtar korunur; silmek için "Clear key" kullanılır.
  if Trim(edtTranslateKey.Text) <> '' then
    FSettings.TranslateKey := Trim(edtTranslateKey.Text);
  FSettings.TranslateTimeoutSeconds := ReadInt(edtTranslateTimeout, 1, 120);
  // Yapay zekâ anahtarı da boş bırakılırsa korunur; silmek için "Clear key" kullanılır.
  if Trim(edtAiKey.Text) <> '' then
    FSettings.AiApiKey := Trim(edtAiKey.Text);
  FSettings.AiModel             := Trim(edtAiModel.Text);
  FSettings.AiFactsheetModel    := Trim(edtAiFactsheetModel.Text);
  FSettings.AiEffort            := cbxAiEffort.Text;
  FSettings.AiTimeoutSeconds    := ReadInt(edtAiTimeout, 10, 600);
  FSettings.AiMaxToolRounds     := ReadInt(edtAiToolRounds, 1, 12);
  FSettings.AiRequestsPerMinute := ReadInt(edtAiPerMinute, 1, 120);
  FSettings.AiKnowledgeFolder   := Trim(edtAiKnowledgeFolder.Text);
  FSettings.AiServerFallback    := chkAiFallback.Checked;
  // Mail anahtarı da boş bırakılırsa korunur; silmek için "Clear key" kullanılır.
  if Trim(edtMailKey.Text) <> '' then
    FSettings.MailApiKey := Trim(edtMailKey.Text);
  FSettings.MailSender := Trim(edtMailSender.Text);
  FSettings.CompanyName           := Trim(edtCompanyName.Text);
  FSettings.MailTemplateNew       := Trim(edtMailTemplateNew.Text);
  FSettings.MailTemplateCancelled := Trim(edtMailTemplateCancelled.Text);
  FSettings.MailTestAddress       := Trim(edtMailTestAddress.Text);
  FSettings.MailToHotels          := chkMailToHotels.Checked;
  FSettings.PortalUrl             := Trim(edtPortalUrl.Text);
  FSettings.PortalProxies         := Trim(edtPortalProxies.Text);
  FSettings.TrustedProxies        := Trim(edtTrustedProxies.Text);
end;

procedure TfrmManagerSettings.UpdateJwtState;
begin
  if Length(FSettings.JwtSecretBytes) >= 32 then
    lblJwtState.Caption := 'JWT key: set'
  else
    lblJwtState.Caption := 'JWT key: not set';
end;

procedure TfrmManagerSettings.UpdateTranslateState;
begin
  if Trim(FSettings.TranslateKey) <> '' then
    lblTranslateState.Caption := 'Translation key: set'
  else
    lblTranslateState.Caption := 'Translation key: not set (translation is disabled)';
end;

procedure TfrmManagerSettings.UpdateMailState;
begin
  if Trim(FSettings.MailApiKey) = '' then
    lblMailState.Caption := 'Mail key: not set (no mail is sent)'
  else if Trim(FSettings.MailTestAddress) <> '' then
    lblMailState.Caption := 'Mail key: set. Test mode: every mail goes to the test address'
  else if FSettings.MailToHotels then
    lblMailState.Caption := 'Mail key: set. Mails go to the hotels'
  else
    lblMailState.Caption := 'Mail key: set, but no test address and not open to the hotels (no mail is sent)';
end;

procedure TfrmManagerSettings.UpdateAiState;
begin
  if Trim(FSettings.AiApiKey) <> '' then
    lblAiState.Caption := 'AI key: set'
  else
    lblAiState.Caption := 'AI key: not set (the assistant is disabled)';
end;

procedure TfrmManagerSettings.RestartServiceIfRunning;
begin
  if TServiceControl.TryQueryState(C_SERVICE_NAME) <> SERVICE_RUNNING then
    Exit;
  if MessageDlg('Settings saved. Restart the service to apply them?',
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  Screen.Cursor := crHourGlass;
  try
    TServiceControl.Restart(C_SERVICE_NAME);
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure TfrmManagerSettings.btnSaveClick(Sender: TObject);
begin
  try
    ReadFromControls;
    FSettings.Validate;
    FSettings.Save(ApiSettingsFileName);
    RestartServiceIfRunning;
    ModalResult := mrOk;
  except
    on E: Exception do
      MessageDlg(E.Message, mtError, [mbOK], 0);
  end;
end;

procedure TfrmManagerSettings.btnTestDbClick(Sender: TObject);
begin
  Screen.Cursor := crHourGlass;
  try
    try
      ReadFromControls;
      TApiDatabase.Configure(FSettings);
      TApiDatabase.TestConnection;
      MessageDlg('Database connection succeeded.', mtInformation, [mbOK], 0);
    except
      on E: Exception do
        MessageDlg('Connection failed: ' + E.Message, mtError, [mbOK], 0);
    end;
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure TfrmManagerSettings.btnNewJwtSecretClick(Sender: TObject);
begin
  if MessageDlg('If a new JWT key is generated, the access tokens of all open sessions become invalid ' +
    'once you save and restart the service. Continue?', mtWarning, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  FSettings.GenerateJwtSecret;
  UpdateJwtState;
end;

procedure TfrmManagerSettings.btnTestTranslateClick(Sender: TObject);
var
  LText: string;
begin
  // Kutulardaki (henüz kaydedilmemiş) değerlerle tek bir deneme çevirisi yapar.
  Screen.Cursor := crHourGlass;
  try
    try
      ReadFromControls;
      UpdateTranslateState;
      FSettings.ValidateTranslation;
      LText := TTranslator.Translate(FSettings, C_TRANSLATE_TEST_TEXT, C_TRANSLATE_TEST_FROM,
        C_TRANSLATE_TEST_TO);
      MessageDlg(Format('Translation succeeded: "%s" (%s) -> "%s" (%s)',
        [C_TRANSLATE_TEST_TEXT, C_TRANSLATE_TEST_FROM, LText, C_TRANSLATE_TEST_TO]), mtInformation, [mbOK], 0);
    except
      on E: Exception do
        MessageDlg('Translation failed: ' + E.Message, mtError, [mbOK], 0);
    end;
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure TfrmManagerSettings.btnClearTranslateKeyClick(Sender: TObject);
begin
  if MessageDlg('Remove the stored translation key? Translation is disabled once you save and restart ' +
    'the service.', mtWarning, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  FSettings.TranslateKey := '';
  edtTranslateKey.Text   := '';
  UpdateTranslateState;
end;

procedure TfrmManagerSettings.btnTestAiClick(Sender: TObject);
var
  LConversation: TAiConversation;
  LResponse: TAiResponse;
begin
  // Kutulardaki (henüz kaydedilmemiş) değerlerle tek bir kısa istek gönderir.
  Screen.Cursor := crHourGlass;
  try
    try
      ReadFromControls;
      UpdateAiState;
      FSettings.ValidateAi;
      LConversation := TAiConversation.Create(C_AI_TEST_SYSTEM, '', '[]');
      try
        LConversation.AddUserText(C_AI_TEST_QUESTION);
        LResponse := TAiResponse.Parse(TClaudeApi.Send(FSettings.AiApiKey,
          LConversation.RequestBody(FSettings.AiModel, FSettings.AiEffort, C_AI_TEST_MAX_TOKENS,
          FSettings.AiServerFallback), FSettings.AiTimeoutSeconds, FSettings.AiServerFallback));
      finally
        LConversation.Free;
      end;
      MessageDlg(Format('AI test succeeded. Model: %s, answer: "%s" (%d input / %d output tokens)',
        [LResponse.Model, LResponse.Text, LResponse.InputTokens, LResponse.OutputTokens]), mtInformation, [mbOK], 0);
    except
      on E: Exception do
        MessageDlg('AI test failed: ' + E.Message, mtError, [mbOK], 0);
    end;
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure TfrmManagerSettings.btnClearAiKeyClick(Sender: TObject);
begin
  if MessageDlg('Remove the stored AI key? The assistant is disabled once you save and restart the service.',
    mtWarning, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  FSettings.AiApiKey := '';
  edtAiKey.Text      := '';
  UpdateAiState;
end;

procedure TfrmManagerSettings.btnClearMailKeyClick(Sender: TObject);
begin
  if MessageDlg('Remove the stored mail key? No mail is sent to the hotels once you save and restart the service.',
    mtWarning, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  FSettings.MailApiKey := '';
  edtMailKey.Text      := '';
  UpdateMailState;
end;

end.
