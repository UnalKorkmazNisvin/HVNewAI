unit fLogin;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Imaging.pngimage,
  uApiClient, Vcl.WinXCtrls;

type
  /// Oturum açma formu. Parola yalnızca API çağrısına aktarılır; saklanmaz.
  TfrmLogin = class(TForm)
    imgBanner: TImage;
    lblTitle: TLabel;
    lblSubtitle: TLabel;
    lblUserName: TLabel;
    edtUserName: TEdit;
    lblPassword: TLabel;
    edtPassword: TEdit;
    chkRemember: TCheckBox;
    pnlInfo: TPanel;
    lblInfo: TLabel;
    btnLogin: TButton;
    aiBusy: TActivityIndicator;
    lblServer: TLabel;
    edtServer: TEdit;
    lblVersion: TLabel;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure btnLoginClick(Sender: TObject);
    procedure InputChange(Sender: TObject);
  strict private
    FBusy: Boolean;
    FClient: THVApiClient;
    procedure FormAfterMonitorDpiChanged(Sender: TObject; AOldDPI: Integer; ANewDPI: Integer);
    function LoadBannerBitmap: TBitmap;
    procedure RenderBanner;
    procedure LoginFinished(const AError: string);
    procedure SetBusy(ABusy: Boolean);
    procedure ShowError(const AMessage: string);
    function ValidateInput: Boolean;
  public
    /// Formu modal açar; oturum açıldıysa True döner. ANotice açılışta uyarı satırında gösterilir.
    class function Execute(AClient: THVApiClient; const ANotice: string = ''): Boolean; static;
    /// Program açılışı: saklanan oturumu sürdürür, olmazsa giriş formunu açar.
    class function Open(AClient: THVApiClient): Boolean; static;
  end;

implementation

{$R *.dfm}

uses
  System.Threading,
  uLocalizer,
  uClientLog,
  System.UITypes,
  uAppContext,
  uAppTheme,
  uAppVersion,
  uClientSettings,
  fChangePassword;

class function TfrmLogin.Execute(AClient: THVApiClient; const ANotice: string): Boolean;
var
  LForm: TfrmLogin;
begin
  LForm := TfrmLogin.Create(nil);
  try
    LForm.FClient := AClient;
    if ANotice <> '' then
      LForm.ShowError(ANotice);
    Result := LForm.ShowModal = mrOk;
  finally
    LForm.Free;
  end;
end;

class function TfrmLogin.Open(AClient: THVApiClient): Boolean;
var
  LNotice: string;
begin
  LNotice := '';
  Result  := AClient.ResumeSession and TfrmChangePassword.Ensure(AClient, LNotice);
  if not Result then
    Result := Execute(AClient, LNotice);
end;

procedure TfrmLogin.FormCreate(Sender: TObject);
var
  LSettings: TClientSettings;
begin
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  LSettings            := TAppContext.Settings;
  edtServer.Text       := LSettings.BaseUrl;
  edtUserName.Text     := LSettings.LastUserName;
  chkRemember.Checked  := LSettings.Remember;
  pnlInfo.Color        := C_COLOR_CRITICAL_BACKGROUND;
  lblInfo.Font.Color   := C_COLOR_TEXT_PRIMARY;
  lblSubtitle.Font.Color := C_COLOR_TEXT_SECONDARY;
  TAppVersion.ApplyTo(lblVersion);
  OnAfterMonitorDpiChanged := FormAfterMonitorDpiChanged;
  RenderBanner;
end;

const
  C_BANNER_RESOURCE = 'HV_LOGIN_BANNER';

// Banner exe içinde 2x çözünürlükte PNG olarak durur (RCDATA).
function TfrmLogin.LoadBannerBitmap: TBitmap;
var
  LPng: TPngImage;
  LStream: TResourceStream;
begin
  LStream := TResourceStream.Create(HInstance, C_BANNER_RESOURCE, RT_RCDATA);
  try
    LPng := TPngImage.Create;
    try
      LPng.LoadFromStream(LStream);
      Result := TBitmap.Create;
      try
        Result.Assign(LPng);
      except
        Result.Free;
        raise;
      end;
    finally
      LPng.Free;
    end;
  finally
    LStream.Free;
  end;
end;

// Görseli kontrolün o anki piksel boyutuna kaliteli (HALFTONE) ölçekler; böylece %100 - %200
// ekran ölçeklerinde yazılar net kalır. Banner yüklenemezse giriş engellenmez.
procedure TfrmLogin.RenderBanner;
var
  LSource: TBitmap;
  LTarget: TBitmap;
begin
  try
    LSource := LoadBannerBitmap;
    try
      LTarget := TBitmap.Create;
      try
        LTarget.PixelFormat := pf24bit;
        LTarget.SetSize(imgBanner.Width, imgBanner.Height);
        SetStretchBltMode(LTarget.Canvas.Handle, HALFTONE);
        SetBrushOrgEx(LTarget.Canvas.Handle, 0, 0, nil);
        StretchBlt(LTarget.Canvas.Handle, 0, 0, LTarget.Width, LTarget.Height,
          LSource.Canvas.Handle, 0, 0, LSource.Width, LSource.Height, SRCCOPY);
        imgBanner.Picture.Assign(LTarget);
      finally
        LTarget.Free;
      end;
    finally
      LSource.Free;
    end;
  except
    on E: Exception do
    begin
      TClientLog.Error('Login banner could not be loaded: ' + E.Message);
      imgBanner.Visible := False;
    end;
  end;
end;

procedure TfrmLogin.FormAfterMonitorDpiChanged(Sender: TObject; AOldDPI: Integer; ANewDPI: Integer);
begin
  RenderBanner;
end;

procedure TfrmLogin.FormShow(Sender: TObject);
begin
  if edtUserName.Text = '' then
    edtUserName.SetFocus
  else
    edtPassword.SetFocus;
end;

procedure TfrmLogin.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Arka plandaki istek sonucu forma döneceği için istek sürerken form kapatılmaz.
  CanClose := not FBusy;
end;

procedure TfrmLogin.InputChange(Sender: TObject);
begin
  pnlInfo.Visible := False;
end;

procedure TfrmLogin.ShowError(const AMessage: string);
begin
  lblInfo.Caption := AMessage;
  pnlInfo.Visible := True;
end;

procedure TfrmLogin.SetBusy(ABusy: Boolean);
begin
  FBusy               := ABusy;
  edtUserName.Enabled := not ABusy;
  edtPassword.Enabled := not ABusy;
  edtServer.Enabled   := not ABusy;
  chkRemember.Enabled := not ABusy;
  btnLogin.Enabled    := not ABusy;
  aiBusy.Animate      := ABusy;
  aiBusy.Visible      := ABusy;
end;

function TfrmLogin.ValidateInput: Boolean;
begin
  Result := False;
  if Trim(edtServer.Text) = '' then
    ShowError(TLocalizer.Text('Login.ErrServer', 'Enter the server address.'))
  else if Trim(edtUserName.Text) = '' then
    ShowError(TLocalizer.Text('Login.ErrUser', 'Enter your user name.'))
  else if edtPassword.Text = '' then
    ShowError(TLocalizer.Text('Login.ErrPassword', 'Enter your password.'))
  else
    Result := True;
end;

procedure TfrmLogin.btnLoginClick(Sender: TObject);
var
  LClient: THVApiClient;
  LPassword: string;
  LRemember: Boolean;
  LUserName: string;
begin
  if FBusy or not ValidateInput then
    Exit;
  pnlInfo.Visible := False;
  LClient         := FClient;
  LClient.BaseUrl := edtServer.Text;
  LUserName       := Trim(edtUserName.Text);
  LPassword       := edtPassword.Text;
  LRemember       := chkRemember.Checked;
  SetBusy(True);
  // İstek arka planda yapılır; arayüz donmaz. Sonuç ana thread'e LoginFinished ile döner.
  TTask.Run(
    procedure
    var
      LError: string;
    begin
      LError := '';
      try
        LClient.Login(LUserName, LPassword, LRemember);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          LoginFinished(LError);
        end);
    end);
end;

procedure TfrmLogin.LoginFinished(const AError: string);
var
  LNotice: string;
  LSettings: TClientSettings;
begin
  SetBusy(False);
  edtPassword.Clear;
  if AError <> '' then
  begin
    ShowError(AError);
    edtPassword.SetFocus;
    Exit;
  end;
  LSettings              := TAppContext.Settings;
  LSettings.BaseUrl      := FClient.BaseUrl;
  LSettings.LastUserName := FClient.Session.LoginName;
  LSettings.Remember     := chkRemember.Checked;
  LSettings.Save;
  // Parolasını değiştirmesi gereken kullanıcı değiştirmeden ana forma geçemez.
  if TfrmChangePassword.Ensure(FClient, LNotice) then
    ModalResult := mrOk
  else
  begin
    if LNotice <> '' then
      ShowError(LNotice);
    edtPassword.SetFocus;
  end;
end;

end.
