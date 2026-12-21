program HVMobile;

uses
  System.StartUpCopy,
  FMX.Forms,
  uJsonHelper in '..\HVDesktop\Source\Core\uJsonHelper.pas',
  uDesignTokens in '..\HVDesktop\Source\Core\uDesignTokens.pas',
  uMobilePaths in 'Source\Core\uMobilePaths.pas',
  uMobileLog in 'Source\Core\uMobileLog.pas',
  uMobileSettings in 'Source\Core\uMobileSettings.pas',
  uMobileSecureStore in 'Source\Core\uMobileSecureStore.pas',
  uMobileTokenStore in 'Source\Core\uMobileTokenStore.pas',
  uMobileApiJson in 'Source\Core\uMobileApiJson.pas',
  uMobileApiClient in 'Source\Core\uMobileApiClient.pas',
  uMobileTheme in 'Source\Core\uMobileTheme.pas',
  fMobileMain in 'Source\Forms\fMobileMain.pas' {frmMobileMain};

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TfrmMobileMain, frmMobileMain);
  Application.Run;
end.
