unit TestChangePasswordForm;

interface

uses
  System.Classes,
  System.SysUtils,
  Vcl.ExtCtrls,
  Vcl.Forms,
  DUnitX.TestFramework;

type
  /// Girişteki parola değiştirme penceresinin gerçekten oluşturulması ve açılışı: .dfm içindeki bilinmeyen özellik
  /// ancak form oluşurken görülür. Oturum açılmadığı için sunucuya istek gitmez. Pencere kısa süre görünür, kendisi
  /// kapanır.
  [TestFixture]
  [Category('Ui')]
  TChangePasswordFormTests = class
  strict private
    FErrors: TStringList;
    FIsBusyHidden: Boolean;
    FIsErrorShown: Boolean;
    FOldException: TExceptionEvent;
    FTicks: Integer;
    FTimer: TTimer;
    procedure HandleException(Sender: TObject; AError: Exception);
    procedure Tick(Sender: TObject);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// Boş alanlarla kaydetmek isteği göndermez, uyarıyı gösterir.
    [Test]
    procedure Opens_AndAsksForPassword;
    [Test]
    procedure Ensure_SkipsWhenNotRequired;
  end;

implementation

uses
  System.UITypes,
  uApiClient,
  uAppContext,
  fChangePassword;

const
  C_INTERVAL_MS = 40;
  C_TICK_SAVE   = 2;
  C_TICK_CLOSE  = 4;

procedure TChangePasswordFormTests.Setup;
begin
  FTicks        := 0;
  FIsBusyHidden := False;
  FIsErrorShown := False;
  FErrors       := TStringList.Create;
  TAppContext.Initialize;
  // OnShow ve düğme olaylarındaki hatayı VCL çağırana iletmez; burada toplanır.
  FOldException           := Application.OnException;
  Application.OnException := HandleException;
  FTimer          := TTimer.Create(nil);
  FTimer.Interval := C_INTERVAL_MS;
end;

procedure TChangePasswordFormTests.TearDown;
begin
  FreeAndNil(FTimer);
  Application.OnException := FOldException;
  TAppContext.Finalize;
  FreeAndNil(FErrors);
end;

procedure TChangePasswordFormTests.HandleException(Sender: TObject; AError: Exception);
begin
  FErrors.Add(Format('%s: %s', [AError.ClassName, AError.Message]));
end;

procedure TChangePasswordFormTests.Tick(Sender: TObject);
var
  LForm: TfrmChangePassword;
begin
  LForm := TfrmChangePassword(FTimer.Tag);
  Inc(FTicks);
  if FTicks = C_TICK_SAVE then
  begin
    FIsBusyHidden := not LForm.aiBusy.Visible;
    LForm.btnSave.Click;
    FIsErrorShown := LForm.pnlInfo.Visible and (LForm.lblInfo.Caption <> '');
  end;
  if FTicks >= C_TICK_CLOSE then
    LForm.ModalResult := mrCancel;
end;

procedure TChangePasswordFormTests.Opens_AndAsksForPassword;
var
  LForm: TfrmChangePassword;
begin
  LForm := TfrmChangePassword.Create(nil);
  try
    FTimer.Tag     := NativeInt(LForm);
    FTimer.OnTimer := Tick;
    Assert.AreEqual<Integer>(mrCancel, LForm.ShowModal);
    FTimer.OnTimer := nil;
  finally
    LForm.Free;
  end;
  Assert.AreEqual('', Trim(FErrors.Text));
  Assert.IsTrue(FIsBusyHidden, 'The busy indicator is visible before a request');
  Assert.IsTrue(FIsErrorShown, 'An empty form does not show a message');
end;

procedure TChangePasswordFormTests.Ensure_SkipsWhenNotRequired;
var
  LNotice: string;
begin
  Assert.IsFalse(TAppContext.Client.Session.MustChangePassword);
  Assert.IsTrue(TfrmChangePassword.Ensure(TAppContext.Client, LNotice));
  Assert.AreEqual('', LNotice);
end;

initialization
  TDUnitX.RegisterTestFixture(TChangePasswordFormTests);

end.
