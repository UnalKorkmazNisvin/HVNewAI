unit fMobileMain;

// Mobil ana form: tek form, üç sekme (giriş, liste, sunucu ayarı). Sekme başlıkları gizli; geçişler koddan.
// Ağ çağrıları arka plan görevinde (TTask) yapılır, sonuç TThread.Queue ile ana thread'e döner.

interface

uses
  System.SysUtils,
  System.Types,
  System.UITypes,
  System.Classes,
  FMX.Types,
  FMX.Controls,
  FMX.Forms,
  FMX.Graphics,
  FMX.StdCtrls,
  FMX.Controls.Presentation,
  FMX.Edit,
  FMX.Layouts,
  FMX.TabControl,
  FMX.ListView.Types,
  FMX.ListView.Appearances,
  FMX.ListView.Adapters.Base,
  FMX.ListView,
  uMobileApiJson,
  uMobileApiClient,
  uMobileSettings;

type
  TfrmMobileMain = class(TForm)
    tbcMain: TTabControl;
    tabLogin: TTabItem;
    tabList: TTabItem;
    tabServer: TTabItem;
    vsbLogin: TVertScrollBox;
    lytLogin: TLayout;
    lblTitle: TLabel;
    lblSubtitle: TLabel;
    edtUserName: TEdit;
    edtPassword: TEdit;
    chkRemember: TCheckBox;
    lblLoginError: TLabel;
    btnLogin: TButton;
    aniLogin: TAniIndicator;
    lblServerAddress: TLabel;
    btnServer: TButton;
    tlbList: TToolBar;
    lblListTitle: TLabel;
    btnLogout: TButton;
    edtSearch: TEdit;
    lblListInfo: TLabel;
    lvOperations: TListView;
    aniList: TAniIndicator;
    tlbServer: TToolBar;
    lblServerTitle: TLabel;
    btnServerBack: TButton;
    lytServer: TLayout;
    lblServerUrl: TLabel;
    edtServerUrl: TEdit;
    lblServerHint: TLabel;
    btnServerSave: TButton;
    btnServerDefault: TButton;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormKeyUp(Sender: TObject; var Key: Word; var KeyChar: WideChar; Shift: TShiftState);
    procedure btnLoginClick(Sender: TObject);
    procedure edtPasswordKeyDown(Sender: TObject; var Key: Word; var KeyChar: WideChar; Shift: TShiftState);
    procedure btnServerClick(Sender: TObject);
    procedure btnServerBackClick(Sender: TObject);
    procedure btnServerSaveClick(Sender: TObject);
    procedure btnServerDefaultClick(Sender: TObject);
    procedure btnLogoutClick(Sender: TObject);
    procedure edtSearchChangeTracking(Sender: TObject);
    procedure lvOperationsPullRefresh(Sender: TObject);
  strict private
    FApi: THVMobileApiClient;
    FBusy: Boolean;
    FClosing: Boolean;
    FRows: TArray<TOperationRow>;
    FSettings: TMobileSettings;
    procedure ApplyTheme;
    procedure FillList;
    procedure LoadOperations;
    procedure RunAsync(const AWork: TProc; const ADone: TProc; const AFailed: TProc<string, Integer>);
    procedure SetBusy(ABusy: Boolean);
    procedure ShowLogin(const AError: string = '');
    procedure ShowList;
    procedure TryResumeSession;
    procedure UpdateServerLabel;
  end;

var
  frmMobileMain: TfrmMobileMain;

implementation

{$R *.fmx}

uses
  System.Threading,
  System.JSON,
  uMobileLog,
  uMobileTheme;

const
  C_ENTITY_OPERATIONS = 'operations';
  C_HTTP_UNAUTHORIZED = 401;
  C_DEFAULT_LANGUAGE  = 'EN';

procedure TfrmMobileMain.FormCreate(Sender: TObject);
begin
  FSettings := TMobileSettings.Create;
  try
    FSettings.Load;
  except
    on E: Exception do
      TMobileLog.Warn('Settings could not be loaded: ' + E.Message);
  end;
  FApi := THVMobileApiClient.Create(FSettings.BaseUrl);
  tbcMain.TabPosition := TTabPosition.None;
  ApplyTheme;
  edtUserName.Text    := FSettings.LastUserName;
  chkRemember.IsChecked := FSettings.LastUserName <> '';
  UpdateServerLabel;
  TryResumeSession;
end;

procedure TfrmMobileMain.FormDestroy(Sender: TObject);
begin
  // Süren görevin sonucu artık ekrana yazılmaz (RunAsync FClosing'e bakar).
  FClosing := True;
  FApi.Free;
  FSettings.Free;
end;

procedure TfrmMobileMain.ApplyTheme;
begin
  Fill.Kind  := TBrushKind.Solid;
  Fill.Color := TMobileTheme.SurfaceContent;
  lblSubtitle.StyledSettings      := lblSubtitle.StyledSettings - [TStyledSetting.FontColor];
  lblSubtitle.TextSettings.FontColor := TMobileTheme.TextSecondary;
  lblLoginError.StyledSettings    := lblLoginError.StyledSettings - [TStyledSetting.FontColor];
  lblLoginError.TextSettings.FontColor := TMobileTheme.Critical;
  lblServerAddress.StyledSettings := lblServerAddress.StyledSettings - [TStyledSetting.FontColor];
  lblServerAddress.TextSettings.FontColor := TMobileTheme.TextSecondary;
  lblListInfo.StyledSettings      := lblListInfo.StyledSettings - [TStyledSetting.FontColor];
  lblListInfo.TextSettings.FontColor := TMobileTheme.TextSecondary;
  lblServerHint.StyledSettings    := lblServerHint.StyledSettings - [TStyledSetting.FontColor];
  lblServerHint.TextSettings.FontColor := TMobileTheme.TextSecondary;
end;

// AWork arka planda çalışır; ADone ya da AFailed(mesaj, HTTP durum kodu) ana thread'de.
procedure TfrmMobileMain.RunAsync(const AWork: TProc; const ADone: TProc; const AFailed: TProc<string, Integer>);
begin
  SetBusy(True);
  TTask.Run(
    procedure
    var
      LMessage: string;
      LStatus: Integer;
    begin
      LMessage := '';
      LStatus  := 0;
      try
        AWork;
      except
        on E: EMobileApiError do
        begin
          LMessage := E.Message;
          LStatus  := E.StatusCode;
        end;
        on E: Exception do
        begin
          TMobileLog.Error('Unexpected error: ' + E.ClassName + ': ' + E.Message);
          LMessage := 'Unexpected error. Please try again.';
        end;
      end;
      TThread.Queue(nil,
        procedure
        begin
          if not FClosing then
          begin
            SetBusy(False);
            if LMessage = '' then
              ADone
            else
              AFailed(LMessage, LStatus);
          end;
        end);
    end);
end;

procedure TfrmMobileMain.SetBusy(ABusy: Boolean);
begin
  FBusy := ABusy;
  aniLogin.Visible  := ABusy and (tbcMain.ActiveTab = tabLogin);
  aniLogin.Enabled  := aniLogin.Visible;
  aniList.Visible   := ABusy and (tbcMain.ActiveTab = tabList);
  aniList.Enabled   := aniList.Visible;
  btnLogin.Enabled  := not ABusy;
  btnServer.Enabled := not ABusy;
  btnLogout.Enabled := not ABusy;
end;

procedure TfrmMobileMain.UpdateServerLabel;
begin
  lblServerAddress.Text := 'Server: ' + FSettings.BaseUrl;
end;

procedure TfrmMobileMain.ShowLogin(const AError: string);
begin
  lblLoginError.Text    := AError;
  lblLoginError.Visible := AError <> '';
  edtPassword.Text      := '';
  tbcMain.SetActiveTabWithTransition(tabLogin, TTabTransition.None);
end;

procedure TfrmMobileMain.ShowList;
begin
  lblListTitle.Text := 'Operations';
  tbcMain.SetActiveTabWithTransition(tabList, TTabTransition.Slide);
  LoadOperations;
end;

procedure TfrmMobileMain.TryResumeSession;
var
  LResumed: Boolean;
begin
  LResumed := False;
  RunAsync(
    procedure
    begin
      LResumed := FApi.ResumeSession;
    end,
    procedure
    begin
      if LResumed then
        ShowList
      else
        ShowLogin;
    end,
    procedure(AMessage: string; AStatus: Integer)
    begin
      // Sunucuya ulaşılamadı: saklı oturum silinmez, kullanıcı tekrar dener ya da adresi düzeltir.
      ShowLogin(AMessage);
    end);
end;

procedure TfrmMobileMain.btnLoginClick(Sender: TObject);
var
  LPassword: string;
  LRemember: Boolean;
  LUserName: string;
begin
  if FBusy then
    Exit;
  LUserName := Trim(edtUserName.Text);
  LPassword := edtPassword.Text;
  LRemember := chkRemember.IsChecked;
  if (LUserName = '') or (LPassword = '') then
    ShowLogin('Enter your user name and password.')
  else
  begin
    lblLoginError.Visible := False;
    RunAsync(
      procedure
      begin
        FApi.Login(LUserName, LPassword, LRemember);
      end,
      procedure
      begin
        edtPassword.Text := '';
        if LRemember then
          FSettings.LastUserName := LUserName
        else
          FSettings.LastUserName := '';
        FSettings.Save;
        if FApi.Session.MustChangePassword then
          // Mobilde parola değiştirme ekranı henüz yok; masaüstü ya da web kullanılır.
          ShowLogin('You must change your password. Please use the desktop or web application.')
        else
          ShowList;
      end,
      procedure(AMessage: string; AStatus: Integer)
      begin
        // Sunucu hatalı parola, kilit ve bilinmeyen kullanıcı için kendi metnini verir.
        ShowLogin(AMessage);
      end);
  end;
end;

procedure TfrmMobileMain.edtPasswordKeyDown(Sender: TObject; var Key: Word; var KeyChar: WideChar;
  Shift: TShiftState);
begin
  if Key = vkReturn then
  begin
    Key := 0;
    btnLoginClick(Sender);
  end;
end;

procedure TfrmMobileMain.LoadOperations;
var
  LBody: string;
  LContent: string;
  LFilter: TJSONObject;
  LLanguage: string;
begin
  LLanguage := FApi.Session.LanguageCode;
  if LLanguage = '' then
    LLanguage := C_DEFAULT_LANGUAGE;
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair('Language', LLanguage);
    LBody := LFilter.ToJSON;
  finally
    LFilter.Free;
  end;
  lblListInfo.Text := 'Loading...';
  RunAsync(
    procedure
    begin
      LContent := FApi.EntityList(C_ENTITY_OPERATIONS, LBody);
    end,
    procedure
    begin
      FRows := TMobileApiJson.ParseOperations(LContent);
      FillList;
    end,
    procedure(AMessage: string; AStatus: Integer)
    begin
      if AStatus = C_HTTP_UNAUTHORIZED then
        ShowLogin(AMessage)
      else
        lblListInfo.Text := AMessage;
    end);
end;

procedure TfrmMobileMain.FillList;
var
  LDetail: string;
  LItem: TListViewItem;
  LRow: TOperationRow;
  LShown: Integer;
begin
  LShown := 0;
  lvOperations.BeginUpdate;
  try
    lvOperations.Items.Clear;
    for LRow in FRows do
    begin
      if TMobileApiJson.Matches(LRow, edtSearch.Text) then
      begin
        LItem        := lvOperations.Items.Add;
        LItem.Text   := LRow.Name;
        // Detay: kod · tür; pasif kayıt ayrıca belirtilir.
        LDetail := LRow.Code;
        if LDetail <> '' then
          LDetail := LDetail + ' · ';
        LDetail := LDetail + TMobileApiJson.OperationTypeName(LRow.Types);
        if LRow.Status <> 1 then
          LDetail := LDetail + ' · ' + TMobileApiJson.StatusText(LRow.Status);
        LItem.Detail := LDetail;
        LItem.Tag    := LRow.OperationID;
        Inc(LShown);
      end;
    end;
  finally
    lvOperations.EndUpdate;
  end;
  if Length(FRows) = 0 then
    lblListInfo.Text := 'No records.'
  else if LShown = 0 then
    lblListInfo.Text := 'No records match your search.'
  else
    lblListInfo.Text := Format('%d of %d records', [LShown, Length(FRows)]);
end;

procedure TfrmMobileMain.edtSearchChangeTracking(Sender: TObject);
begin
  FillList;
end;

procedure TfrmMobileMain.lvOperationsPullRefresh(Sender: TObject);
begin
  if not FBusy then
    LoadOperations;
end;

procedure TfrmMobileMain.btnLogoutClick(Sender: TObject);
begin
  if FBusy then
    Exit;
  RunAsync(
    procedure
    begin
      FApi.Logout;
    end,
    procedure
    begin
      FRows := nil;
      lvOperations.Items.Clear;
      edtSearch.Text := '';
      ShowLogin;
    end,
    procedure(AMessage: string; AStatus: Integer)
    begin
      ShowLogin;
    end);
end;

procedure TfrmMobileMain.btnServerClick(Sender: TObject);
begin
  edtServerUrl.Text := FSettings.BaseUrl;
  tbcMain.SetActiveTabWithTransition(tabServer, TTabTransition.Slide);
end;

procedure TfrmMobileMain.btnServerBackClick(Sender: TObject);
begin
  tbcMain.SetActiveTabWithTransition(tabLogin, TTabTransition.Slide, TTabTransitionDirection.Reversed);
end;

procedure TfrmMobileMain.btnServerDefaultClick(Sender: TObject);
begin
  edtServerUrl.Text := TMobileSettings.DefaultBaseUrl;
end;

procedure TfrmMobileMain.btnServerSaveClick(Sender: TObject);
var
  LUrl: string;
begin
  LUrl := Trim(edtServerUrl.Text);
  if not (LUrl.StartsWith('http://', True) or LUrl.StartsWith('https://', True)) then
    lblServerHint.Text := 'The address must start with http:// or https://'
  else
  begin
    FSettings.BaseUrl := LUrl;
    FSettings.Save;
    FApi.BaseUrl := FSettings.BaseUrl;
    UpdateServerLabel;
    btnServerBackClick(Sender);
  end;
end;

procedure TfrmMobileMain.FormKeyUp(Sender: TObject; var Key: Word; var KeyChar: WideChar; Shift: TShiftState);
begin
  // Android geri tuşu: ayar sekmesinden girişe döner; diğer sekmelerde sistem davranışı.
  if (Key = vkHardwareBack) and (tbcMain.ActiveTab = tabServer) then
  begin
    Key := 0;
    btnServerBackClick(Sender);
  end;
end;

end.
