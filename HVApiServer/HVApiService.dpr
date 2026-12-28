program HVApiService;

uses
  // İlk sırada kalmalıdır (bellek yöneticisi).
  uApiHeap in 'Source\Core\uApiHeap.pas',
  Vcl.SvcMgr,
  System.SysUtils,
  uApiConsts in 'Source\Core\uApiConsts.pas',
  uApiLog in 'Source\Core\uApiLog.pas',
  uApiCrypto in 'Source\Core\uApiCrypto.pas',
  uApiDpapi in 'Source\Core\uApiDpapi.pas',
  uApiPassword in 'Source\Core\uApiPassword.pas',
  uApiJwt in 'Source\Core\uApiJwt.pas',
  uApiSettings in 'Source\Core\uApiSettings.pas',
  uApiDatabase in 'Source\Core\uApiDatabase.pas',
  uApiStoredProc in 'Source\Core\uApiStoredProc.pas',
  uApiRuntime in 'Source\Core\uApiRuntime.pas',
  uAuthRepository in 'Source\Server\uAuthRepository.pas',
  AuthService in 'Source\Server\AuthService.pas',
  AuthServiceImp in 'Source\Server\AuthServiceImp.pas',
  HealthService in 'Source\Server\HealthService.pas',
  HealthServiceImp in 'Source\Server\HealthServiceImp.pas',
  uCaptionRepository in 'Source\Server\uCaptionRepository.pas',
  CaptionService in 'Source\Server\CaptionService.pas',
  CaptionServiceImp in 'Source\Server\CaptionServiceImp.pas',
  uGrantRepository in 'Source\Server\uGrantRepository.pas',
  GrantService in 'Source\Server\GrantService.pas',
  GrantServiceImp in 'Source\Server\GrantServiceImp.pas',
  uEntityRepository in 'Source\Server\uEntityRepository.pas',
  uCommonEntities in 'Source\Common\uCommonEntities.pas',
  uWorkspaceEntities in 'Source\Workspace\uWorkspaceEntities.pas',
  uOperationEntities in 'Source\Operation\uOperationEntities.pas',
  uExcursionEntities in 'Source\Excursion\uExcursionEntities.pas',
  uContractEntities in 'Source\Contract\uContractEntities.pas',
  uBookingEntities in 'Source\Booking\uBookingEntities.pas',
  EntityService in 'Source\Server\EntityService.pas',
  EntityServiceImp in 'Source\Server\EntityServiceImp.pas',
  EntityV1Service in 'Source\Server\EntityV1Service.pas',
  EntityV1ServiceImp in 'Source\Server\EntityV1ServiceImp.pas',
  HotelFileService in 'Source\Server\HotelFileService.pas',
  HotelFileServiceImp in 'Source\Server\HotelFileServiceImp.pas',
  uScreenDefsRepository in 'Source\Server\uScreenDefsRepository.pas',
  uTranslation in 'Source\Core\uTranslation.pas',
  TranslateService in 'Source\Server\TranslateService.pas',
  TranslateServiceImp in 'Source\Server\TranslateServiceImp.pas',
  uAiClaude in 'Source\Core\uAiClaude.pas',
  uAiKnowledge in 'Source\Core\uAiKnowledge.pas',
  uAiRateLimiter in 'Source\Core\uAiRateLimiter.pas',
  uAiPiiMasker in 'Source\Core\uAiPiiMasker.pas',
  uAiTools in 'Source\Server\uAiTools.pas',
  uAiAssistant in 'Source\Server\uAiAssistant.pas',
  uFactsheetPrompt in 'Source\Core\uFactsheetPrompt.pas',
  uFactsheetExtractor in 'Source\Server\uFactsheetExtractor.pas',
  FactsheetService in 'Source\Server\FactsheetService.pas',
  FactsheetServiceImp in 'Source\Server\FactsheetServiceImp.pas',
  uSaleEngine in 'Source\Sale\uSaleEngine.pas',
  uSaleLoader in 'Source\Sale\uSaleLoader.pas',
  uSaleStore in 'Source\Sale\uSaleStore.pas',
  uSaleJson in 'Source\Sale\uSaleJson.pas',
  uApiKeys in 'Source\Core\uApiKeys.pas',
  uApiKeyRepository in 'Source\Server\uApiKeyRepository.pas',
  uSaleMemory in 'Source\Sale\uSaleMemory.pas',
  uSaleSearch in 'Source\Server\uSaleSearch.pas',
  SaleService in 'Source\Server\SaleService.pas',
  SaleServiceImp in 'Source\Server\SaleServiceImp.pas',
  uBookingJson in 'Source\Booking\uBookingJson.pas',
  uBookingSchedule in 'Source\Booking\uBookingSchedule.pas',
  uBookingMailer in 'Source\Booking\uBookingMailer.pas',
  uBookingRepository in 'Source\Booking\uBookingRepository.pas',
  uBookingJobs in 'Source\Booking\uBookingJobs.pas',
  BookingService in 'Source\Server\BookingService.pas',
  BookingServiceImp in 'Source\Server\BookingServiceImp.pas',
  uHotelPortalRepository in 'Source\Booking\uHotelPortalRepository.pas',
  HotelPortalService in 'Source\Server\HotelPortalService.pas',
  HotelPortalServiceImp in 'Source\Server\HotelPortalServiceImp.pas',
  IntegrationService in 'Source\Server\IntegrationService.pas',
  IntegrationServiceImp in 'Source\Server\IntegrationServiceImp.pas',
  AiService in 'Source\Server\AiService.pas',
  AiServiceImp in 'Source\Server\AiServiceImp.pas',
  uApiErrorMapper in 'Source\Server\uApiErrorMapper.pas',
  uApiRequestInfo in 'Source\Server\uApiRequestInfo.pas',
  uApiCors in 'Source\Server\uApiCors.pas',
  uApiRequestLog in 'Source\Server\uApiRequestLog.pas',
  uApiRateLimit in 'Source\Server\uApiRateLimit.pas',
  uApiPortalGuard in 'Source\Server\uApiPortalGuard.pas',
  uRealtimeTickets in 'Source\Server\uRealtimeTickets.pas',
  uRealtimeHub in 'Source\Server\uRealtimeHub.pas',
  RealtimeService in 'Source\Server\RealtimeService.pas',
  RealtimeServiceImp in 'Source\Server\RealtimeServiceImp.pas',
  uNotificationDispatcher in 'Source\Server\uNotificationDispatcher.pas',
  uExchangeRateLoader in 'Source\Server\uExchangeRateLoader.pas',
  uApiHost in 'Source\Server\uApiHost.pas',
  sApiService in 'Source\Server\sApiService.pas' {HVApiService: TService};

{$R *.res}

begin
  // /debug: servis kurmadan, aynı başlatma koduyla ön planda çalışır.
  if FindCmdLineSwitch('debug', ['-', '/'], True) then
  begin
    RunInDebugMode;
    Exit;
  end;

  if not Application.DelayInitialize or Application.Installing then
    Application.Initialize;
  Application.CreateForm(THVApiService, sApiService.HVApiService);
  Application.Run;
end.
