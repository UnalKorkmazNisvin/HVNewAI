program HVDesktop;

uses
  Vcl.Forms,
  uClientPaths in 'Source\Core\uClientPaths.pas',
  uClientLog in 'Source\Core\uClientLog.pas',
  uTokenStore in 'Source\Core\uTokenStore.pas',
  uClientSettings in 'Source\Core\uClientSettings.pas',
  uApiClient in 'Source\Core\uApiClient.pas',
  uAppContext in 'Source\Core\uAppContext.pas',
  uDesignTokens in 'Source\Core\uDesignTokens.pas',
  uAppTheme in 'Source\Core\uAppTheme.pas',
  uLocalizer in 'Source\Core\uLocalizer.pas',
  uEditGrid in 'Source\Core\uEditGrid.pas',
  uJsonHelper in 'Source\Core\uJsonHelper.pas',
  uCaptionIds in 'Source\Core\uCaptionIds.pas',
  uUserGrants in 'Source\Core\uUserGrants.pas',
  uLabelSets in 'Source\Core\uLabelSets.pas',
  uAppBanner in 'Source\Core\uAppBanner.pas',
  uAppVersion in 'Source\Core\uAppVersion.pas',
  uEntityDefs in 'Source\Core\uEntityDefs.pas',
  uNavPane in 'Source\Core\uNavPane.pas',
  uRealtimeClient in 'Source\Core\uRealtimeClient.pas',
  uNotificationSettings in 'Source\Core\uNotificationSettings.pas',
  uLanguageTexts in 'Source\Core\uLanguageTexts.pas',
  uCaptionSync in 'Source\Core\uCaptionSync.pas',
  uIconLibrary in 'Source\Core\uIconLibrary.pas',
  fBaseEdit in 'Source\Forms\fBaseEdit.pas' {frmBaseEdit},
  fCaptionEdit in 'Source\Forms\fCaptionEdit.pas' {frmCaptionEdit},
  fCaptionList in 'Source\Forms\fCaptionList.pas' {frmCaptionList},
  fMessage in 'Source\Forms\fMessage.pas' {frmMessage},
  fIconPicker in 'Source\Forms\fIconPicker.pas' {frmIconPicker},
  uEntityLookups in 'Source\Core\uEntityLookups.pas',
  uListFilters in 'Source\Core\uListFilters.pas',
  uListExport in 'Source\Core\uListExport.pas',
  uListLayouts in 'Source\Core\uListLayouts.pas',
  uShortcuts in 'Source\Core\uShortcuts.pas',
  uViewState in 'Source\Core\uViewState.pas',
  uRouteTree in 'Source\Core\uRouteTree.pas',
  uStatePanel in 'Source\Core\uStatePanel.pas',
  uFieldPanel in 'Source\Core\uFieldPanel.pas',
  uGridCellEdit in 'Source\Core\uGridCellEdit.pas',
  uRecordGrid in 'Source\Core\uRecordGrid.pas',
  fCommandPalette in 'Source\Forms\fCommandPalette.pas' {frmCommandPalette},
  uSystemCatalog in 'Source\Core\uSystemCatalog.pas',
  uFormPages in 'Source\Core\uFormPages.pas',
  uScreenDefs in 'Source\Core\uScreenDefs.pas',
  uFontIconPage in 'Source\Core\uFontIconPage.pas',
  uAiAssistantPage in 'Source\Core\uAiAssistantPage.pas',
  fRecordHistory in 'Source\Forms\fRecordHistory.pas',
  fEntityPicker in 'Source\Forms\fEntityPicker.pas' {frmEntityPicker},
  fLanguageTexts in 'Source\Forms\fLanguageTexts.pas' {frmLanguageTexts},
  fUserProfile in 'Source\Forms\fUserProfile.pas' {frmUserProfile},
  fEntityEdit in 'Source\Forms\fEntityEdit.pas' {frmEntityEdit},
  fEntityList in 'Source\Forms\fEntityList.pas' {frmEntityList},
  fSystemEdit in 'Source\Forms\fSystemEdit.pas' {frmSystemEdit},
  fCommonEdit in 'Source\Forms\fCommonEdit.pas' {frmCommonEdit},
  fGeographicEdit in 'Source\Forms\fGeographicEdit.pas' {frmGeographicEdit},
  fFinancialEdit in 'Source\Forms\fFinancialEdit.pas' {frmFinancialEdit},
  fCompanyEdit in 'Source\Forms\Common\fCompanyEdit.pas' {frmCompanyEdit},
  fContactDetails in 'Source\Forms\Common\fContactDetails.pas' {frmContactDetails},
  uContactDetails in 'Source\Forms\Common\uContactDetails.pas',
  fCompaniaEdit in 'Source\Forms\Common\fCompaniaEdit.pas' {frmCompaniaEdit},
  fJsonDetails in 'Source\Forms\Common\fJsonDetails.pas',
  fOperatorDetails in 'Source\Forms\Common\fOperatorDetails.pas' {frmOperatorDetails},
  fOperatorEdit in 'Source\Forms\Common\fOperatorEdit.pas' {frmOperatorEdit},
  fHotelDetails in 'Source\Forms\Common\fHotelDetails.pas' {frmHotelDetails},
  fHotelEdit in 'Source\Forms\Common\fHotelEdit.pas' {frmHotelEdit},
  fRoomEdit in 'Source\Forms\Common\fRoomEdit.pas' {frmRoomEdit},
  fMappingMatrix in 'Source\Forms\Common\fMappingMatrix.pas' {frmMappingMatrix},
  fRecordNotes in 'Source\Forms\Common\fRecordNotes.pas' {frmRecordNotes},
  fHotelFiles in 'Source\Forms\Common\fHotelFiles.pas' {frmHotelFiles},
  fExcursionEdit in 'Source\Forms\Common\fExcursionEdit.pas' {frmExcursionEdit},
  fContactEdit in 'Source\Forms\Workspace\fContactEdit.pas' {frmContactEdit},
  fTaskEdit in 'Source\Forms\Workspace\fTaskEdit.pas' {frmTaskEdit},
  fEventEdit in 'Source\Forms\Workspace\fEventEdit.pas' {frmEventEdit},
  fNoteEdit in 'Source\Forms\Workspace\fNoteEdit.pas' {frmNoteEdit},
  fListEdit in 'Source\Forms\Workspace\fListEdit.pas' {frmListEdit},
  fPersonEdit in 'Source\Forms\Operation\fPersonEdit.pas' {frmPersonEdit},
  fOperationEdit in 'Source\Forms\Operation\fOperationEdit.pas' {frmOperationEdit},
  fVehicleEdit in 'Source\Forms\Operation\fVehicleEdit.pas' {frmVehicleEdit},
  fRegionEdit in 'Source\Forms\Operation\fRegionEdit.pas' {frmRegionEdit},
  fFlightEdit in 'Source\Forms\Operation\fFlightEdit.pas' {frmFlightEdit},
  fParameterEdit in 'Source\Forms\Operation\fParameterEdit.pas' {frmParameterEdit},
  fSubRegionEdit in 'Source\Forms\Operation\fSubRegionEdit.pas' {frmSubRegionEdit},
  fAirportRegionEdit in 'Source\Forms\Operation\fAirportRegionEdit.pas' {frmAirportRegionEdit},
  fRouteRegionEdit in 'Source\Forms\Operation\fRouteRegionEdit.pas' {frmRouteRegionEdit},
  fRouteSubRegionEdit in 'Source\Forms\Operation\fRouteSubRegionEdit.pas' {frmRouteSubRegionEdit},
  fRouteHotelEdit in 'Source\Forms\Operation\fRouteHotelEdit.pas' {frmRouteHotelEdit},
  fDefaultEdit in 'Source\Forms\Operation\fDefaultEdit.pas' {frmDefaultEdit},
  fRouteSettings in 'Source\Forms\Operation\fRouteSettings.pas' {frmRouteSettings},
  fRouteTree in 'Source\Forms\Operation\fRouteTree.pas' {frmRouteTree},
  fRegionCombinations in 'Source\Forms\Operation\fRegionCombinations.pas' {frmRegionCombinations},
  fTourDetails in 'Source\Forms\Excursion\fTourDetails.pas' {frmTourDetails},
  fPickUpTimes in 'Source\Forms\Excursion\fPickUpTimes.pas' {frmPickUpTimes},
  fGuideHotels in 'Source\Forms\Excursion\fGuideHotels.pas' {frmGuideHotels},
  fSalesParameters in 'Source\Forms\Excursion\fSalesParameters.pas' {frmSalesParameters},
  fCocktails in 'Source\Forms\Excursion\fCocktails.pas' {frmCocktails},
  fHotelFactsheets in 'Source\Forms\Common\fHotelFactsheets.pas' {frmHotelFactsheets},
  fContracts in 'Source\Forms\Contracts\fContracts.pas' {frmContracts},
  fContractYield in 'Source\Forms\Contracts\fContractYield.pas' {frmContractYield},
  fContractCopy in 'Source\Forms\Contracts\fContractCopy.pas' {frmContractCopy},
  fContractRevision in 'Source\Forms\Contracts\fContractRevision.pas' {frmContractRevision},
  fDeletedContracts in 'Source\Forms\Contracts\fDeletedContracts.pas' {frmDeletedContracts},
  uContractTexts in 'Source\Forms\Contracts\uContractTexts.pas',
  uContractMarkets in 'Source\Forms\Contracts\uContractMarkets.pas',
  uContractPrint in 'Source\Forms\Contracts\uContractPrint.pas',
  fContractPrint in 'Source\Forms\Contracts\fContractPrint.pas' {frmContractPrint},
  fContractReports in 'Source\Forms\Contracts\fContractReports.pas' {frmContractReports},
  fContractPriceQuery in 'Source\Forms\Contracts\fContractPriceQuery.pas' {frmContractPriceQuery},
  fContractRow in 'Source\Forms\Contracts\fContractRow.pas' {frmContractRow},
  fContractRoom in 'Source\Forms\Contracts\fContractRoom.pas' {frmContractRoom},
  uContractRows in 'Source\Forms\Contracts\uContractRows.pas',
  fContractAverageRates in 'Source\Forms\Contracts\fContractAverageRates.pas' {frmContractAverageRates},
  fContractFile in 'Source\Forms\Contracts\fContractFile.pas' {frmContractFile},
  uContractFileLayout in 'Source\Forms\Contracts\uContractFileLayout.pas',
  uContractFileReader in 'Source\Forms\Contracts\uContractFileReader.pas',
  uContractFileXls in 'Source\Forms\Contracts\uContractFileXls.pas',
  fContractRateHistory in 'Source\Forms\Contracts\fContractRateHistory.pas' {frmContractRateHistory},
  uContractPrices in 'Source\Forms\Contracts\uContractPrices.pas',
  uContractTickPanel in 'Source\Forms\Contracts\uContractTickPanel.pas',
  fContractAction in 'Source\Forms\Contracts\fContractAction.pas' {frmContractAction},
  uContractSharePanel in 'Source\Forms\Contracts\uContractSharePanel.pas',
  fContractEdit in 'Source\Forms\Contracts\fContractEdit.pas' {frmContractEdit},
  fChannelEdit in 'Source\Forms\Workspace\fChannelEdit.pas' {frmChannelEdit},
  fChat in 'Source\Forms\Workspace\fChat.pas' {frmChat},
  fNotifications in 'Source\Forms\Workspace\fNotifications.pas' {frmNotifications},
  fNotificationSettings in 'Source\Forms\Workspace\fNotificationSettings.pas' {frmNotificationSettings},
  fCalendar in 'Source\Forms\Workspace\fCalendar.pas' {frmCalendar},
  fUserEdit in 'Source\Forms\fUserEdit.pas' {frmUserEdit},
  fEntityFormEdit in 'Source\Forms\fEntityFormEdit.pas' {frmEntityFormEdit},
  fScreenDefEdit in 'Source\Forms\System\fScreenDefEdit.pas' {frmScreenDefEdit},
  fScreenLookupEdit in 'Source\Forms\System\fScreenLookupEdit.pas' {frmScreenLookupEdit},
  fFormEdit in 'Source\Forms\System\fFormEdit.pas' {frmFormEdit},
  fPermissions in 'Source\Forms\fPermissions.pas' {frmPermissions},
  fModuleMain in 'Source\Forms\fModuleMain.pas' {frmModuleMain},
  fLogin in 'Source\Forms\fLogin.pas' {frmLogin},
  fMain in 'Source\Forms\fMain.pas' {frmMain},
  Vcl.Themes,
  Vcl.Styles;

{$R *.res}
// Sıkıştırılmış SVG ikon paketi (RCDATA HV_ICONS); bkz. uIconLibrary.pas
{$R 'Assets\HVIcons.res'}
// Giriş formu banner'ı (RCDATA HV_LOGIN_BANNER)
{$R 'Assets\HVImages.res'}
// Arayüz sözlükleri (RCDATA HV_I18N_<DİL>); bkz. uLocalizer.pas
{$R 'Assets\HVLang.res'}
// Belge şablonları (RCDATA HV_CONTRACT_PRINT); bkz. uContractPrint.pas
{$R 'Assets\HVReports.res'}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  TStyleManager.TrySetStyle('Windows11 Modern Light');
  Application.Title := 'HappyVerse';
  TAppTheme.Apply;
  TAppContext.Initialize;
  try
    // "Oturumu açık tut" seçildiyse saklanan oturum sürdürülür; yoksa giriş formu açılır.
    if TAppContext.Client.ResumeSession or TfrmLogin.Execute(TAppContext.Client) then
    begin
      Application.CreateForm(TfrmMain, frmMain);
  Application.Run;
    end;
  finally
    TAppContext.Finalize;
  end;
end.
