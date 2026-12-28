unit fChangePassword;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.WinXCtrls,
  uApiClient;

type
  /// Girişten hemen sonra açılan zorunlu parola değiştirme penceresi. Sunucu "parolasını değiştirmeli" dediyse ana
  /// form açılmadan önce gösterilir. Giriş formu gibi her zaman İngilizcedir. Parolalar saklanmaz.
  TfrmChangePassword = class(TForm)
    lblTitle: TLabel;
    lblSubtitle: TLabel;
    lblCurrentPassword: TLabel;
    edtCurrentPassword: TEdit;
    lblNewPassword: TLabel;
    edtNewPassword: TEdit;
    lblConfirmPassword: TLabel;
    edtConfirmPassword: TEdit;
    pnlInfo: TPanel;
    lblInfo: TLabel;
    btnSave: TButton;
    btnCancel: TButton;
    aiBusy: TActivityIndicator;
    procedure FormCreate(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure btnSaveClick(Sender: TObject);
    procedure InputChange(Sender: TObject);
  strict private
    FBusy: Boolean;
    FClient: THVApiClient;
    FNotice: string;
    procedure ChangeFinished(AChanged: Boolean; const AError: string);
    procedure SetBusy(ABusy: Boolean);
    procedure ShowError(const AMessage: string; AControl: TWinControl);
    function ValidateInput: Boolean;
  public
    /// Parola değiştirmesi gerekmeyen oturumda hemen True döner. Gerekiyorsa pencereyi açar; kullanıcı vazgeçerse ya
    /// da yeni parolayla oturum açılamazsa oturumu kapatır ve False döner. ANotice giriş formunda gösterilir.
    class function Ensure(AClient: THVApiClient; out ANotice: string): Boolean; static;
  end;

implementation

{$R *.dfm}

uses
  System.Threading,
  uAppContext,
  uAppTheme,
  uLocalizer;

class function TfrmChangePassword.Ensure(AClient: THVApiClient; out ANotice: string): Boolean;
var
  LForm: TfrmChangePassword;
begin
  ANotice := '';
  Result  := not AClient.Session.MustChangePassword;
  if Result then
    Exit;
  LForm := TfrmChangePassword.Create(nil);
  try
    LForm.FClient := AClient;
    Result        := LForm.ShowModal = mrOk;
    ANotice       := LForm.FNotice;
  finally
    LForm.Free;
  end;
  if not Result then
    AClient.Logout;
end;

procedure TfrmChangePassword.FormCreate(Sender: TObject);
begin
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  pnlInfo.Color          := C_COLOR_CRITICAL_BACKGROUND;
  lblInfo.Font.Color     := C_COLOR_TEXT_PRIMARY;
  lblSubtitle.Font.Color := C_COLOR_TEXT_SECONDARY;
  // TActivityIndicator.Visible published değildir; .dfm içinde yazılamaz.
  aiBusy.Visible         := False;
end;

procedure TfrmChangePassword.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Arka plandaki istek sonucu forma döneceği için istek sürerken form kapatılmaz.
  CanClose := not FBusy;
end;

procedure TfrmChangePassword.InputChange(Sender: TObject);
begin
  pnlInfo.Visible := False;
end;

procedure TfrmChangePassword.ShowError(const AMessage: string; AControl: TWinControl);
begin
  lblInfo.Caption := AMessage;
  pnlInfo.Visible := True;
  AControl.SetFocus;
end;

procedure TfrmChangePassword.SetBusy(ABusy: Boolean);
begin
  FBusy                      := ABusy;
  edtCurrentPassword.Enabled := not ABusy;
  edtNewPassword.Enabled     := not ABusy;
  edtConfirmPassword.Enabled := not ABusy;
  btnSave.Enabled            := not ABusy;
  btnCancel.Enabled          := not ABusy;
  aiBusy.Animate             := ABusy;
  aiBusy.Visible             := ABusy;
end;

// Uzunluk ve içerik kurallarını sunucu denetler; mesajı pencerede gösterilir.
function TfrmChangePassword.ValidateInput: Boolean;
begin
  Result := False;
  if edtCurrentPassword.Text = '' then
    ShowError(TLocalizer.Text('ChangePassword.ErrCurrent', 'Enter your current password.'), edtCurrentPassword)
  else if edtNewPassword.Text = '' then
    ShowError(TLocalizer.Text('ChangePassword.ErrNew', 'Enter a new password.'), edtNewPassword)
  else if edtNewPassword.Text <> edtConfirmPassword.Text then
    ShowError(TLocalizer.Text('ChangePassword.ErrMismatch',
      'The new password and its confirmation are not the same.'), edtConfirmPassword)
  else
    Result := True;
end;

// Parola değişince sunucu bütün oturumları kapatır; bu yüzden ardından yeni parolayla yeniden oturum açılır.
procedure TfrmChangePassword.btnSaveClick(Sender: TObject);
var
  LClient: THVApiClient;
  LCurrent: string;
  LLoginName: string;
  LNew: string;
  LRemember: Boolean;
begin
  if FBusy or not ValidateInput then
    Exit;
  pnlInfo.Visible := False;
  LClient         := FClient;
  LLoginName      := FClient.Session.LoginName;
  LCurrent        := edtCurrentPassword.Text;
  LNew            := edtNewPassword.Text;
  LRemember       := TAppContext.Settings.Remember;
  SetBusy(True);
  TTask.Run(
    procedure
    var
      LChanged: Boolean;
      LError: string;
    begin
      LChanged := False;
      LError   := '';
      try
        LClient.ChangePassword(LCurrent, LNew);
        LChanged := True;
        LClient.Login(LLoginName, LNew, LRemember);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          ChangeFinished(LChanged, LError);
        end);
    end);
end;

procedure TfrmChangePassword.ChangeFinished(AChanged: Boolean; const AError: string);
begin
  SetBusy(False);
  if AError = '' then
    ModalResult := mrOk
  else if AChanged then
  begin
    // Parola değişti ama yeni oturum açılamadı: kullanıcı giriş formunda yeni parolasını yazar.
    FNotice     := TLocalizer.Text('ChangePassword.SignInAgain',
      'Your password was changed. Sign in with the new password.');
    ModalResult := mrCancel;
  end
  else if not FClient.Session.IsAuthenticated then
  begin
    FNotice     := AError;
    ModalResult := mrCancel;
  end
  else
  begin
    edtCurrentPassword.Clear;
    ShowError(AError, edtCurrentPassword);
  end;
end;

end.
