program HVMobile;

uses
  System.StartUpCopy,
  FMX.Forms,
  uJsonHelper in '..\HVDesktop\Source\Core\uJsonHelper.pas',
  uDesignTokens in '..\HVDesktop\Source\Core\uDesignTokens.pas',
  uUserGrants in '..\HVDesktop\Source\Core\uUserGrants.pas',
  uMobilePaths in 'Source\Core\uMobilePaths.pas',
  uMobileLog in 'Source\Core\uMobileLog.pas',
  uMobileSettings in 'Source\Core\uMobileSettings.pas',
  uMobileSecureStore in 'Source\Core\uMobileSecureStore.pas',
  uMobileTokenStore in 'Source\Core\uMobileTokenStore.pas',
  uMobileApiJson in 'Source\Core\uMobileApiJson.pas',
  uMobileApiClient in 'Source\Core\uMobileApiClient.pas',
  uMobileTheme in 'Source\Core\uMobileTheme.pas',
  uMobileBrand in 'Source\Core\uMobileBrand.pas',
  uMobileCatalog in 'Source\Core\uMobileCatalog.pas',
  uMobileRecordForm in 'Source\Core\uMobileRecordForm.pas',
  uMobileCaptionIds in 'Source\Core\uMobileCaptionIds.pas',
  uMobileIcons in 'Source\Core\uMobileIcons.pas',
  uMobileFieldEditors in 'Source\Forms\uMobileFieldEditors.pas',
  uMobileTiles in 'Source\Forms\uMobileTiles.pas',
  fMobileMain in 'Source\Forms\fMobileMain.pas' {frmMobileMain};

{$R *.res}
// Marka görselleri ve ikon paketi .res'e gömülmez, dosya olarak dağıtılır (Deployment, Assets\*):
// Android'de büyük RCDATA kaynağı FMX stilinin (androidstyle) yüklenmesini bozuyordu.

begin
  Application.Initialize;
  // Tanı: açılışta donma olursa logcat / log dosyasında hangi adıma gelindiği görülür.
  TMobileLog.Info('Process start');
  Application.CreateForm(TfrmMobileMain, frmMobileMain);
  TMobileLog.Info('Main form created');
  Application.Run;
end.
