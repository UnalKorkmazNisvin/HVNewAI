program HVTests;

{$IFNDEF TESTINSIGHT}
{$APPTYPE CONSOLE}
{$ENDIF}
{$STRONGLINKTYPES ON}

uses
  System.SysUtils,
  {$IFDEF TESTINSIGHT}
  TestInsight.DUnitX,
  {$ELSE}
  DUnitX.Loggers.Console,
  DUnitX.Loggers.Xml.NUnit,
  {$ENDIF}
  DUnitX.TestFramework,
  uApiConsts in '..\HVApiServer\Source\Core\uApiConsts.pas',
  uApiClientAddress in '..\HVApiServer\Source\Core\uApiClientAddress.pas',
  uApiCrypto in '..\HVApiServer\Source\Core\uApiCrypto.pas',
  uApiDpapi in '..\HVApiServer\Source\Core\uApiDpapi.pas',
  uApiSettings in '..\HVApiServer\Source\Core\uApiSettings.pas',
  uApiPassword in '..\HVApiServer\Source\Core\uApiPassword.pas',
  uApiPasswordPolicy in '..\HVApiServer\Source\Core\uApiPasswordPolicy.pas',
  uApiJwt in '..\HVApiServer\Source\Core\uApiJwt.pas',
  uApiLog in '..\HVApiServer\Source\Core\uApiLog.pas',
  uApiKeys in '..\HVApiServer\Source\Core\uApiKeys.pas',
  uApiStoredProc in '..\HVApiServer\Source\Core\uApiStoredProc.pas',
  uAiClaude in '..\HVApiServer\Source\Core\uAiClaude.pas',
  uFactsheetPrompt in '..\HVApiServer\Source\Core\uFactsheetPrompt.pas',
  uAiKnowledge in '..\HVApiServer\Source\Core\uAiKnowledge.pas',
  uAiRateLimiter in '..\HVApiServer\Source\Core\uAiRateLimiter.pas',
  uSaleEngine in '..\HVApiServer\Source\Sale\uSaleEngine.pas',
  uSaleLoader in '..\HVApiServer\Source\Sale\uSaleLoader.pas',
  uSaleStore in '..\HVApiServer\Source\Sale\uSaleStore.pas',
  uSaleJson in '..\HVApiServer\Source\Sale\uSaleJson.pas',
  uAiPiiMasker in '..\HVApiServer\Source\Core\uAiPiiMasker.pas',
  uApiErrorMapper in '..\HVApiServer\Source\Server\uApiErrorMapper.pas',
  uAiTools in '..\HVApiServer\Source\Server\uAiTools.pas',
  uApiCors in '..\HVApiServer\Source\Server\uApiCors.pas',
  uApiRequestLog in '..\HVApiServer\Source\Server\uApiRequestLog.pas',
  uApiRateLimit in '..\HVApiServer\Source\Server\uApiRateLimit.pas',
  uApiLoginThrottle in '..\HVApiServer\Source\Server\uApiLoginThrottle.pas',
  uApiPortalGuard in '..\HVApiServer\Source\Server\uApiPortalGuard.pas',
  uPortalMail in '..\HVApiServer\Source\Server\uPortalMail.pas',
  uRealtimeTickets in '..\HVApiServer\Source\Server\uRealtimeTickets.pas',
  uEntityRepository in '..\HVApiServer\Source\Server\uEntityRepository.pas',
  uCommonEntities in '..\HVApiServer\Source\Common\uCommonEntities.pas',
  uWorkspaceEntities in '..\HVApiServer\Source\Workspace\uWorkspaceEntities.pas',
  uOperationEntities in '..\HVApiServer\Source\Operation\uOperationEntities.pas',
  uExcursionEntities in '..\HVApiServer\Source\Excursion\uExcursionEntities.pas',
  uContractEntities in '..\HVApiServer\Source\Contract\uContractEntities.pas',
  uBookingEntities in '..\HVApiServer\Source\Booking\uBookingEntities.pas',
  uBookingJson in '..\HVApiServer\Source\Booking\uBookingJson.pas',
  uBookingSchedule in '..\HVApiServer\Source\Booking\uBookingSchedule.pas',
  uBookingMailer in '..\HVApiServer\Source\Booking\uBookingMailer.pas',
  uMcpSqlGuard in '..\HVMcpServer\Source\uMcpSqlGuard.pas',
  uClientPaths in '..\HVDesktop\Source\Core\uClientPaths.pas',
  uClientLog in '..\HVDesktop\Source\Core\uClientLog.pas',
  uTokenStore in '..\HVDesktop\Source\Core\uTokenStore.pas',
  uLocalizer in '..\HVDesktop\Source\Core\uLocalizer.pas',
  uApiClient in '..\HVDesktop\Source\Core\uApiClient.pas',
  uDesignTokens in '..\HVDesktop\Source\Core\uDesignTokens.pas',
  uListLayouts in '..\HVDesktop\Source\Core\uListLayouts.pas',
  uShortcuts in '..\HVDesktop\Source\Core\uShortcuts.pas',
  uJsonHelper in '..\HVDesktop\Source\Core\uJsonHelper.pas',
  uNumberText in '..\HVDesktop\Source\Core\uNumberText.pas',
  uViewState in '..\HVDesktop\Source\Core\uViewState.pas',
  uRouteTree in '..\HVDesktop\Source\Core\uRouteTree.pas',
  uLabelSets in '..\HVDesktop\Source\Core\uLabelSets.pas',
  uUserGrants in '..\HVDesktop\Source\Core\uUserGrants.pas',
  uSystemCatalog in '..\HVDesktop\Source\Core\uSystemCatalog.pas',
  uFormPages in '..\HVDesktop\Source\Core\uFormPages.pas',
  uEntityDefs in '..\HVDesktop\Source\Core\uEntityDefs.pas',
  uEntityLookups in '..\HVDesktop\Source\Core\uEntityLookups.pas',
  uListFilters in '..\HVDesktop\Source\Core\uListFilters.pas',
  uScreenDefs in '..\HVDesktop\Source\Core\uScreenDefs.pas',
  uBookingTexts in '..\HVDesktop\Source\Forms\Bookings\uBookingTexts.pas',
  uBookingDocument in '..\HVDesktop\Source\Forms\Bookings\uBookingDocument.pas',
  uAppBanner in '..\HVDesktop\Source\Core\uAppBanner.pas',
  uAppContext in '..\HVDesktop\Source\Core\uAppContext.pas',
  uAppTheme in '..\HVDesktop\Source\Core\uAppTheme.pas',
  uClientSettings in '..\HVDesktop\Source\Core\uClientSettings.pas',
  uDateText in '..\HVDesktop\Source\Core\uDateText.pas',
  uDateField in '..\HVDesktop\Source\Core\uDateField.pas',
  uFieldPanel in '..\HVDesktop\Source\Core\uFieldPanel.pas',
  uLiveForms in '..\HVDesktop\Source\Core\uLiveForms.pas',
  uIconLibrary in '..\HVDesktop\Source\Core\uIconLibrary.pas',
  uNavPane in '..\HVDesktop\Source\Core\uNavPane.pas',
  uRecordGrid in '..\HVDesktop\Source\Core\uRecordGrid.pas',
  uStatePanel in '..\HVDesktop\Source\Core\uStatePanel.pas',
  fMessage in '..\HVDesktop\Source\Forms\fMessage.pas' {frmMessage},
  uBookingSection in '..\HVDesktop\Source\Forms\Bookings\uBookingSection.pas',
  uBookingUi in '..\HVDesktop\Source\Forms\Bookings\uBookingUi.pas',
  uBookingConfirmations in '..\HVDesktop\Source\Forms\Bookings\uBookingConfirmations.pas',
  fBookingConfirm in '..\HVDesktop\Source\Forms\Bookings\fBookingConfirm.pas' {frmBookingConfirm},
  fBookingConfirmations in '..\HVDesktop\Source\Forms\Bookings\fBookingConfirmations.pas' {frmBookingConfirmations},
  fBookingAction in '..\HVDesktop\Source\Forms\Bookings\fBookingAction.pas' {frmBookingAction},
  fChangePassword in '..\HVDesktop\Source\Forms\fChangePassword.pas' {frmChangePassword},
  fContactDetails in '..\HVDesktop\Source\Forms\Common\fContactDetails.pas' {frmContactDetails},
  fBookingEdit in '..\HVDesktop\Source\Forms\Bookings\fBookingEdit.pas' {frmBookingEdit},
  fBooking in '..\HVDesktop\Source\Forms\Bookings\fBooking.pas' {frmBooking},
  uContractSummary in '..\HVDesktop\Source\Forms\Contracts\uContractSummary.pas',
  uContractTexts in '..\HVDesktop\Source\Forms\Contracts\uContractTexts.pas',
  uContractPrint in '..\HVDesktop\Source\Forms\Contracts\uContractPrint.pas',
  uReportPrint in '..\HVDesktop\Source\Forms\Contracts\uReportPrint.pas',
  uContractFileLayout in '..\HVDesktop\Source\Forms\Contracts\uContractFileLayout.pas',
  uContractFileReader in '..\HVDesktop\Source\Forms\Contracts\uContractFileReader.pas',
  uContractFileXls in '..\HVDesktop\Source\Forms\Contracts\uContractFileXls.pas',
  uScreenDefsRepository in '..\HVApiServer\Source\Server\uScreenDefsRepository.pas',
  uMobileApiJson in '..\HVMobile\Source\Core\uMobileApiJson.pas',
  uMobileCatalog in '..\HVMobile\Source\Core\uMobileCatalog.pas',
  uMobileRecordForm in '..\HVMobile\Source\Core\uMobileRecordForm.pas',
  uMobileCaptionIds in '..\HVMobile\Source\Core\uMobileCaptionIds.pas',
  uMobileIcons in '..\HVMobile\Source\Core\uMobileIcons.pas',
  uTestPaths in 'Source\uTestPaths.pas',
  TestApiCrypto in 'Source\Api\TestApiCrypto.pas',
  TestApiPassword in 'Source\Api\TestApiPassword.pas',
  TestApiJwt in 'Source\Api\TestApiJwt.pas',
  TestApiErrorMapper in 'Source\Api\TestApiErrorMapper.pas',
  TestMcpSqlGuard in 'Source\Api\TestMcpSqlGuard.pas',
  TestAiClaude in 'Source\Api\TestAiClaude.pas',
  TestFactsheetPrompt in 'Source\Api\TestFactsheetPrompt.pas',
  TestAiTools in 'Source\Api\TestAiTools.pas',
  TestAiRateLimiter in 'Source\Api\TestAiRateLimiter.pas',
  TestSaleEngine in 'Source\Api\TestSaleEngine.pas',
  TestApiKeys in 'Source\Api\TestApiKeys.pas',
  TestBookingJson in 'Source\Api\TestBookingJson.pas',
  TestBookingMailer in 'Source\Api\TestBookingMailer.pas',
  TestAiPiiMasker in 'Source\Api\TestAiPiiMasker.pas',
  TestAiKnowledge in 'Source\Api\TestAiKnowledge.pas',
  TestApiCors in 'Source\Api\TestApiCors.pas',
  TestApiRequestLog in 'Source\Api\TestApiRequestLog.pas',
  TestApiRateLimit in 'Source\Api\TestApiRateLimit.pas',
  TestApiPortalGuard in 'Source\Api\TestApiPortalGuard.pas',
  TestApiClientAddress in 'Source\Api\TestApiClientAddress.pas',
  TestApiPasswordPolicy in 'Source\Api\TestApiPasswordPolicy.pas',
  TestApiLoginThrottle in 'Source\Api\TestApiLoginThrottle.pas',
  TestApiSettings in 'Source\Api\TestApiSettings.pas',
  TestPortalMail in 'Source\Api\TestPortalMail.pas',
  TestRealtimeTickets in 'Source\Api\TestRealtimeTickets.pas',
  TestEntityListJson in 'Source\Api\TestEntityListJson.pas',
  TestEntityBinding in 'Source\Api\TestEntityBinding.pas',
  TestAuthFlow in 'Source\Api\TestAuthFlow.pas',
  TestUserGrants in 'Source\Desktop\TestUserGrants.pas',
  TestSystemCatalog in 'Source\Desktop\TestSystemCatalog.pas',
  TestLabelSets in 'Source\Desktop\TestLabelSets.pas',
  TestJsonHelper in 'Source\Desktop\TestJsonHelper.pas',
  TestDesignTokens in 'Source\Desktop\TestDesignTokens.pas',
  TestContractPrint in 'Source\Desktop\TestContractPrint.pas',
  TestReportPrint in 'Source\Desktop\TestReportPrint.pas',
  TestContractFile in 'Source\Desktop\TestContractFile.pas',
  TestBookingTexts in 'Source\Desktop\TestBookingTexts.pas',
  TestBookingDocument in 'Source\Desktop\TestBookingDocument.pas',
  TestBookingConfirmations in 'Source\Desktop\TestBookingConfirmations.pas',
  TestBookingForms in 'Source\Desktop\TestBookingForms.pas',
  TestChangePasswordForm in 'Source\Desktop\TestChangePasswordForm.pas',
  TestContactDetails in 'Source\Desktop\TestContactDetails.pas',
  TestContractSummary in 'Source\Desktop\TestContractSummary.pas',
  TestContractTexts in 'Source\Desktop\TestContractTexts.pas',
  TestListLayouts in 'Source\Desktop\TestListLayouts.pas',
  TestShortcuts in 'Source\Desktop\TestShortcuts.pas',
  TestViewState in 'Source\Desktop\TestViewState.pas',
  TestRouteTree in 'Source\Desktop\TestRouteTree.pas',
  TestNumberText in 'Source\Desktop\TestNumberText.pas',
  TestFieldPanel in 'Source\Desktop\TestFieldPanel.pas',
  TestLiveForms in 'Source\Desktop\TestLiveForms.pas',
  TestLanguageDictionary in 'Source\Desktop\TestLanguageDictionary.pas',
  TestFormPagesContract in 'Source\Contracts\TestFormPagesContract.pas',
  TestEntityDbContract in 'Source\Contracts\TestEntityDbContract.pas',
  uTestScreenDefs in 'Source\Contracts\uTestScreenDefs.pas',
  TestScreenDefsContract in 'Source\Contracts\TestScreenDefsContract.pas',
  TestSqlScriptsContract in 'Source\Contracts\TestSqlScriptsContract.pas',
  TestMobileApiJson in 'Source\Mobile\TestMobileApiJson.pas',
  TestMobileCatalog in 'Source\Mobile\TestMobileCatalog.pas',
  TestMobileIcons in 'Source\Mobile\TestMobileIcons.pas';

// Kontrat çıktısının şablonu (uContractPrint)
{$R '..\HVDesktop\Assets\HVReports.res'}

const
  C_EXIT_ERRORS = 1;

{$IFNDEF TESTINSIGHT}
// Konsol koşucusu. Parametreler DUnitX'indir: --exclude:Integration, --xml:<dosya>, --exit:Continue ...
// Başarısız test varsa çıkış kodu 1'dir (derleme betiği / CI bununla durur).
procedure RunTests;
var
  LLogger: ITestLogger;
  LNUnitLogger: ITestLogger;
  LResults: IRunResults;
  LRunner: ITestRunner;
begin
  TDUnitX.CheckCommandLine;
  LRunner := TDUnitX.CreateRunner;
  LRunner.UseRTTI := True;
  LRunner.FailsOnNoAsserts := False;
  if TDUnitX.Options.ConsoleMode <> TDunitXConsoleMode.Off then
  begin
    LLogger := TDUnitXConsoleLogger.Create(TDUnitX.Options.ConsoleMode = TDunitXConsoleMode.Quiet);
    LRunner.AddLogger(LLogger);
  end;
  LNUnitLogger := TDUnitXXMLNUnitFileLogger.Create(TDUnitX.Options.XMLOutputFile);
  LRunner.AddLogger(LNUnitLogger);
  LResults := LRunner.Execute;
  if not LResults.AllPassed then
    System.ExitCode := C_EXIT_ERRORS;
  if TDUnitX.Options.ExitBehavior = TDUnitXExitBehavior.Pause then
  begin
    System.Write('Done.. press <Enter> key to quit.');
    System.Readln;
  end;
end;
{$ENDIF}

begin
{$IFDEF TESTINSIGHT}
  TestInsight.DUnitX.RunRegisteredTests;
{$ELSE}
  try
    RunTests;
  except
    on E: Exception do
    begin
      System.Writeln(E.ClassName, ': ', E.Message);
      System.ExitCode := C_EXIT_ERRORS;
    end;
  end;
{$ENDIF}
end.
