unit fMobileMain;

// Mobil ana form: tek form, sekmeler arasında ileri / geri gezinme (web'deki menü, liste ve kayıt yapısı):
//   giriş -> ana menü (modüller) -> modül menüsü (formlar) -> genel liste -> kayıt formu; ayrıca sunucu ayarı.
// Sekme başlıkları gizli; geçişler koddan. Ağ çağrıları arka plan görevinde (TTask) yapılır, sonuç TThread.Queue
// ile ana thread'e döner. Kullanıcı başka ekrana geçtiyse eski isteğin sonucu ekrana yazılmaz (FViewGen).

interface

uses
  System.SysUtils,
  System.Types,
  System.UITypes,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  FMX.Types,
  FMX.Controls,
  FMX.Forms,
  FMX.Graphics,
  FMX.StdCtrls,
  FMX.Controls.Presentation,
  FMX.Edit,
  FMX.Layouts,
  FMX.Objects,
  FMX.ListBox,
  FMX.TabControl,
  FMX.ListView.Types,
  FMX.ListView.Appearances,
  FMX.ListView.Adapters.Base,
  FMX.ListView,
  uMobileApiJson,
  uMobileApiClient,
  uMobileSettings,
  uMobileCatalog,
  uMobileRecordForm,
  uMobileFieldEditors,
  uMobileIcons,
  uMobileTiles;

type
  /// Formdaki sabit metnin İngilizcesi ve ekrandaki çevirisi (ApplyUiTexts).
  TUiOriginal = record
    English: string;
    Translated: string;
  end;

  TfrmMobileMain = class(TForm)
    tbcMain: TTabControl;
    tabLogin: TTabItem;
    recLoginStrip: TRectangle;
    vsbLogin: TVertScrollBox;
    lytLoginBrand: TLayout;
    imgLoginMark: TImage;
    lblLoginHappy: TLabel;
    lblLoginVerse: TLabel;
    recLoginCard: TRectangle;
    lblTitle: TLabel;
    lblSubtitle: TLabel;
    edtUserName: TEdit;
    edtPassword: TEdit;
    chkRemember: TCheckBox;
    lblLoginError: TLabel;
    btnLogin: TRectangle;
    lblLoginButton: TLabel;
    aniLogin: TAniIndicator;
    lytLoginFooter: TLayout;
    lblServerAddress: TLabel;
    btnServer: TButton;
    lblCopyright: TLabel;
    tabHome: TTabItem;
    recHomeBar: TRectangle;
    imgHomeMark: TImage;
    lblHomeHappy: TLabel;
    lblHomeVerse: TLabel;
    btnLogout: TSpeedButton;
    btnHomeRefresh: TSpeedButton;
    recHomeStrip: TRectangle;
    vsbHome: TVertScrollBox;
    recWelcome: TRectangle;
    lblHomeWelcome: TLabel;
    lblHomeInfo: TLabel;
    lytHomeTiles: TLayout;
    imgHomeBanner: TImage;
    lytHomeBottom: TLayout;
    aniHome: TAniIndicator;
    tabModule: TTabItem;
    recModuleBar: TRectangle;
    btnModuleBack: TSpeedButton;
    lblModuleTitle: TLabel;
    recModuleStrip: TRectangle;
    vsbModule: TVertScrollBox;
    lblModuleInfo: TLabel;
    lytModuleTiles: TLayout;
    lytModuleBottom: TLayout;
    tabList: TTabItem;
    recListBar: TRectangle;
    btnListBack: TSpeedButton;
    btnListNew: TSpeedButton;
    lblListTitle: TLabel;
    recListStrip: TRectangle;
    lytListTools: TLayout;
    edtSearch: TEdit;
    cbxListFilter: TComboBox;
    lblListInfo: TLabel;
    lvRecords: TListView;
    aniList: TAniIndicator;
    tmrSearch: TTimer;
    tabRecord: TTabItem;
    recRecordBar: TRectangle;
    btnRecordBack: TSpeedButton;
    btnRecordSave: TSpeedButton;
    lblRecordTitle: TLabel;
    recRecordStrip: TRectangle;
    vsbRecord: TVertScrollBox;
    lblRecordError: TLabel;
    lytFields: TLayout;
    btnRecordDelete: TRectangle;
    lblRecordDelete: TLabel;
    lblRecordInfo: TLabel;
    lytRecordBottom: TLayout;
    aniRecord: TAniIndicator;
    tabServer: TTabItem;
    tlbServer: TToolBar;
    lblServerTitle: TLabel;
    btnServerBack: TButton;
    lytServer: TLayout;
    lblServerUrl: TLabel;
    edtServerUrl: TEdit;
    lblServerHint: TLabel;
    btnServerSave: TButton;
    btnServerDefault: TButton;
    tabIcon: TTabItem;
    recIconBar: TRectangle;
    btnIconBack: TSpeedButton;
    lblIconTitle: TLabel;
    recIconStrip: TRectangle;
    lytIconTools: TLayout;
    edtIconSearch: TEdit;
    lblIconInfo: TLabel;
    lvIcons: TListView;
    tmrIconSearch: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure AppException(Sender: TObject; E: Exception);
    procedure RealignScrollBoxes(ATab: TTabItem);
    procedure RestyleControls;
    procedure FormKeyUp(Sender: TObject; var Key: Word; var KeyChar: WideChar; Shift: TShiftState);
    procedure btnLoginClick(Sender: TObject);
    procedure edtPasswordKeyDown(Sender: TObject; var Key: Word; var KeyChar: WideChar; Shift: TShiftState);
    procedure btnServerClick(Sender: TObject);
    procedure btnServerBackClick(Sender: TObject);
    procedure btnServerSaveClick(Sender: TObject);
    procedure btnServerDefaultClick(Sender: TObject);
    procedure btnLogoutClick(Sender: TObject);
    procedure btnBackClick(Sender: TObject);
    procedure btnHomeRefreshClick(Sender: TObject);
    procedure btnListNewClick(Sender: TObject);
    procedure edtSearchChangeTracking(Sender: TObject);
    procedure tmrSearchTimer(Sender: TObject);
    procedure cbxListFilterChange(Sender: TObject);
    procedure lvRecordsItemClick(const Sender: TObject; const AItem: TListViewItem);
    procedure lvRecordsPullRefresh(Sender: TObject);
    procedure btnRecordSaveClick(Sender: TObject);
    procedure btnRecordDeleteClick(Sender: TObject);
    procedure edtIconSearchChangeTracking(Sender: TObject);
    procedure tmrIconSearchTimer(Sender: TObject);
    procedure lvIconsItemClick(const Sender: TObject; const AItem: TListViewItem);
  strict private
    FApi: THVMobileApiClient;
    FBusyCount: Integer;
    FCatalog: TMobileCatalog;
    FClosing: Boolean;
    FEditors: TMobileFieldEditors;
    FFillingFilter: Boolean;
    FHomeEntries: TArray<TModuleEntry>;
    FHomeGrid: TMobileTileGrid;
    FIconBitmaps: TObjectList<TBitmap>;
    FIconField: Integer;
    FIconCurrent: Integer;
    FIcons: TMobileIconPack;
    FIconPackTried: Boolean;
    FErrorLogCount: Integer;
    FLabelSets: TMobileLabelSets;
    FUiTexts: TMobileUiTexts;
    FUiOriginals: TDictionary<string, TUiOriginal>;
    FListDef: TScreenDef;
    FListFilterIDs: TArray<Integer>;
    FListFilterValue: Integer;
    FListItem: TModuleItem;
    FListPage: Integer;
    FListPages: TObjectList<TJSONValue>;
    FListRows: TList<TJSONObject>;
    FListServerPaging: Boolean;
    FListTotal: Integer;
    FMetaCache: TDictionary<string, TEntityMeta>;
    FModuleGrid: TMobileTileGrid;
    FModuleID: Integer;
    FModuleItems: TArray<TModuleItem>;
    FRecordDefaults: TJSONObject;
    FRecordFields: TArray<TFieldSpec>;
    FRecordID: Integer;
    FRecordItem: TJSONObject;
    FRecordMeta: TEntityMeta;
    FSettings: TMobileSettings;
    FViewGen: Integer;
    function UserLanguage: string;
    function ListLanguage: string;
    /// İngilizce arayüz metninin kullanıcı dilindeki karşılığı (caption seti); yoksa metnin kendisi.
    function UiText(const AEnglish: string): string;
    /// Formdaki sabit metinleri (etiket, buton, sekme, giriş ipucu) kullanıcının diline çevirir; dil değişince
    /// (giriş / çıkış) yeniden çağrılır ve önceki çeviriyi İngilizcesinden yeniler.
    procedure ApplyUiTexts;
    procedure ApplyTheme;
    procedure StyleBar(ABar: TRectangle; AStrip: TRectangle; ATitle: TLabel; ABack: TSpeedButton);
    procedure StyleWordmark(AHappy: TLabel; AVerse: TLabel; ASize: Single);
    procedure FitToContent(AContainer: TControl);
    procedure RunAsync(const AWork: TProc; const ADone: TProc; const AFailed: TProc<string, Integer>);
    procedure UpdateBusy;
    procedure Navigate(ATab: TTabItem; ABackwards: Boolean);
    function GoBack: Boolean;
    procedure HandleFailure(const AMessage: string; AStatus: Integer; AInfo: TLabel);
    procedure ShowLogin(const AError: string = '');
    procedure TryResumeSession;
    procedure UpdateServerLabel;
    procedure ClearSessionData;
    procedure ShowHome;
    procedure LoadCatalog;
    procedure FillHome;
    procedure HomeTileClick(Sender: TObject);
    procedure ModuleTileClick(Sender: TObject);
    procedure TilesResize(Sender: TObject);
    procedure OpenModule(AModuleID: Integer);
    procedure FillModule;
    procedure OpenForm(const AItem: TModuleItem);
    procedure SetupListFilter;
    procedure LoadFilterOptions(const AFilter: TScreenFilter);
    procedure FillListFilter(const AOptions: TArray<TLookupOption>);
    procedure LoadList(AReset: Boolean);
    procedure ClearListRows;
    procedure FillRecords;
    procedure OpenRecord(ARecordID: Integer);
    procedure ShowRecordError(const AMessage: string);
    procedure ClearRecord;
    procedure SaveRecord;
    procedure DeleteRecord;
    procedure EditorPickIcon(AFieldIndex: Integer; ACurrent: Integer);
    procedure EnsureIconPack;
    procedure ShowServerError(const AMessage: string);
    procedure FillIcons;
  end;

var
  frmMobileMain: TfrmMobileMain;

implementation

{$R *.fmx}

uses
  System.Threading,
  System.DateUtils,
  FMX.DialogService,
  FMX.ActnList,
  uDesignTokens,
  uUserGrants,
  uMobileLog,
  uMobilePaths,
  uMobileTheme,
  uMobileBrand;

const
  C_HTTP_UNAUTHORIZED  = 401;
  C_HTTP_CONFLICT      = 409;
  C_DEFAULT_LANGUAGE   = 'EN';
  // ApplyUiTexts: giriş kutusunun ipucu, bileşen adına eklenen bu sonekle saklanır.
  C_UI_KEY_PROMPT      = '.TextPrompt';
  C_SECOND_LANGUAGE    = 'TR';
  C_ENTITY_SYSTEM      = 'system';
  C_ENTITY_LABEL_SETS  = 'labelsets';
  C_PATH_GRANTS        = 'grants';
  C_PATH_SCREENS       = 'v1/meta/screens';
  C_PAGE_SIZE          = 50;
  C_TAG_LOAD_MORE      = -1;
  C_BAR_TITLE_SIZE     = 18;
  C_BRAND_SIZE_LOGIN   = 30;
  C_BRAND_SIZE_BAR     = 20;
  C_BACK_GLYPH_SIZE    = 26;
  C_BANNER_MARGIN      = 12;
  C_WELCOME_RADIUS     = 12;
  C_REFRESH_GLYPH      = '↻';
  C_MSG_LOADING        = 'Loading...';
  C_ICON_LIST_MAX      = 150;
  C_FILE_ICON_PACK     = 'hv-mobile-icons.hvpng';
  C_ERROR_LOG_MAX      = 20;
  C_MSG_STARTUP_FAILED = 'The app could not start correctly: %s';
  C_MSG_SERVER_UNREACHABLE = 'The server at %s could not be reached (%s). Check the address and save, or go back '
    + 'to try again.';
  C_MSG_SERVER_HINT    = 'Use the network address of the server running HVApiService, not localhost.';
  // Kaydırılan içeriğin sonunda bırakılan boşluk (son düğme ekranın kenarına yapışmasın).
  C_CONTENT_BOTTOM     = 24;
  C_ICON_ROW_HEIGHT    = 56;
  C_ICON_LIST_SIZE     = 40;
  C_TEXT_NO_ICON       = 'No icon';
  C_TEXT_NO_ICON_HINT  = 'Remove the icon of this record';
  C_ICON_INFO_ALL      = '%d icon(s)';
  C_ICON_INFO_SOME     = 'Showing %d of %d icons. Type to narrow the list.';
  C_ICON_INFO_NONE     = 'Icons could not be loaded.';
  C_MSG_NO_PERMISSION  = 'No permission';
  C_MSG_NOT_ON_MOBILE  = 'Not available on mobile yet';
  C_MSG_MENU_FAILED    = 'The menu could not be loaded. Pull down to try again.';
  C_MSG_CONFLICT_HINT  = ' Go back, reload the record and try again.';
  C_MSG_READ_ONLY      = 'You can view this record but not change it.';
  C_MSG_NOT_EDITABLE   = 'This record cannot be edited on mobile yet.';
  C_COPYRIGHT_OWNER    = 'Nisvin Software Technology';
  C_BACK_GLYPH         = '‹';
  C_MENU_TYPES: array[0..2] of Integer = (C_SYSTEM_TYPE_MODULES, C_SYSTEM_TYPE_FORMS, C_SYSTEM_TYPE_REPORTS);

{ Kurulum }

procedure TfrmMobileMain.FormCreate(Sender: TObject);
var
  LStartupError: string;
begin
  LStartupError := '';
  TMobileLog.Info('Startup');
  FSettings := TMobileSettings.Create;
  try
    FSettings.Load;
  except
    on E: Exception do
      TMobileLog.Warn('Settings could not be loaded: ' + E.Message);
  end;
  FApi       := THVMobileApiClient.Create(FSettings.BaseUrl);
  FCatalog   := TMobileCatalog.Create;
  FLabelSets := TMobileLabelSets.Create;
  FUiTexts   := TMobileUiTexts.Create;
  FUiOriginals := TDictionary<string, TUiOriginal>.Create;
  FMetaCache := TDictionary<string, TEntityMeta>.Create;
  FListPages := TObjectList<TJSONValue>.Create(True);
  FListRows  := TList<TJSONObject>.Create;
  // İkon paketi ilk ikon alanında yüklenir (EnsureIconPack); açılışı yavaşlatmaz.
  FIcons       := TMobileIconPack.Create;
  FIconBitmaps := TObjectList<TBitmap>.Create(True);
  FEditors   := TMobileFieldEditors.Create(lytFields);
  FEditors.Icons      := FIcons;
  FEditors.OnPickIcon := EditorPickIcon;
  FEditors.UiTexts    := FUiTexts;
  FHomeGrid  := TMobileTileGrid.Create(lytHomeTiles, HomeTileClick);
  FModuleGrid := TMobileTileGrid.Create(lytModuleTiles, ModuleTileClick);
  Application.OnException := AppException;
  lytHomeTiles.OnResize   := TilesResize;
  lytModuleTiles.OnResize := TilesResize;
  tbcMain.TabPosition := TTabPosition.None;
  tbcMain.ActiveTab   := tabLogin;
  TMobileLog.Info('Startup: objects created, applying theme');
  // Görünüm hatası uygulamayı boş ekranda bırakmasın: hata giriş ekranında gösterilir ve loglanır.
  try
    ApplyTheme;
    edtUserName.Text      := FSettings.LastUserName;
    chkRemember.IsChecked := FSettings.LastUserName <> '';
    lblCopyright.Text     := Format('© %d %s', [YearOf(Now), C_COPYRIGHT_OWNER]);
    UpdateServerLabel;
    TMobileLog.Info('Startup: theme applied, server ' + FSettings.BaseUrl);
  except
    on E: Exception do
    begin
      TMobileLog.Error('Startup failed: ' + E.ClassName + ': ' + E.Message);
      LStartupError := Format(C_MSG_STARTUP_FAILED, [E.Message]);
    end;
  end;
  if LStartupError <> '' then
    ShowLogin(LStartupError)
  else
    // Oturum, giriş ekranı çizildikten sonra arka planda denenir.
    TThread.ForceQueue(nil,
      procedure
      begin
        RestyleControls;
        if not FClosing then
          TryResumeSession;
      end);
end;

// İkon paketi (2,5 MB) yalnızca ikon alanı olan bir form ilk açıldığında okunur.
procedure TfrmMobileMain.EnsureIconPack;
var
  LIconError: string;
begin
  if FIconPackTried then
    Exit;
  FIconPackTried := True;
  if not FIcons.LoadFromFile(TMobilePaths.AssetFile(C_FILE_ICON_PACK), LIconError) then
    TMobileLog.Warn('Icon pack could not be loaded: ' + LIconError);
end;

procedure TfrmMobileMain.FormDestroy(Sender: TObject);
begin
  // Süren görevin sonucu artık ekrana yazılmaz (RunAsync FClosing'e bakar).
  FClosing := True;
  ClearRecord;
  FEditors.Free;
  lvIcons.Items.Clear;
  FIconBitmaps.Free;
  FIcons.Free;
  FModuleGrid.Free;
  FHomeGrid.Free;
  FListRows.Free;
  FListPages.Free;
  FMetaCache.Free;
  FLabelSets.Free;
  FUiOriginals.Free;
  FUiTexts.Free;
  FCatalog.Free;
  FApi.Free;
  FSettings.Free;
end;

type
  // TStyledControl.ResourceLink korumalı; stili uygulanmış mı diye bakmak için (RestyleControls).
  TStyledControlAccess = class(TStyledControl);

// Android'de kaydırma kutusunun içerik alanı (stildeki 'content') boyutsuz kalıp içeriği kırpabiliyor
// (ContentBounds 0x0, ekran boş). Gösterilen sekmedeki kaydırma kutularının içerik hesabı yenilenir.
procedure TfrmMobileMain.RealignScrollBoxes(ATab: TTabItem);
var
  LChild: TControl;
begin
  for LChild in ATab.Controls do
  begin
    if LChild is TCustomScrollBox then
    begin
      // Stil henüz uygulanmadıysa (ContentLayout yok) önce uygulanır; içerik hesabı stile bağlı.
      TCustomScrollBox(LChild).ApplyStyleLookup;
      TCustomScrollBox(LChild).RealignContent;
    end;
  end;
end;

// Android'de FormCreate sırasında (boyut / AutoSize değişikliği) stil, platform stili hazır olmadan aranıyor;
// bulunamayınca FMX bir daha denemiyor (FIsNeedStyleLookup) ve kontrol çizilmiyor. Stili olmayan kontrollerde
// arama yeniden açılır ve uygulanır.
procedure TfrmMobileMain.RestyleControls;
var
  LIndex: Integer;
  LControl: TStyledControl;
  LCount: Integer;
begin
  LCount := 0;
  for LIndex := 0 to ComponentCount - 1 do
  begin
    if Components[LIndex] is TStyledControl then
    begin
      LControl := TStyledControl(Components[LIndex]);
      if TStyledControlAccess(LControl).ResourceLink = nil then
      begin
        LControl.NeedStyleLookup;
        LControl.ApplyStyleLookup;
        Inc(LCount);
      end;
    end;
  end;
  if LCount > 0 then
    TMobileLog.Info(Format('RestyleControls: %d controls looked up again', [LCount]));
end;

// Yakalanmamış hatalar (ör. bir kontrolün çiziminde) loga yazılır; ilk C_ERROR_LOG_MAX tanesi.
procedure TfrmMobileMain.AppException(Sender: TObject; E: Exception);
var
  LSender: string;
begin
  if FErrorLogCount >= C_ERROR_LOG_MAX then
    Exit;
  Inc(FErrorLogCount);
  LSender := '';
  if Sender is TComponent then
    LSender := TComponent(Sender).Name;
  TMobileLog.Error(Format('Unhandled #%d (%s): %s: %s', [FErrorLogCount, LSender, E.ClassName, E.Message]));
end;

procedure TfrmMobileMain.FormResize(Sender: TObject);
begin
  imgHomeBanner.Height := (ClientWidth - 2 * C_BANNER_MARGIN) / C_BANNER_RATIO;
  FitToContent(recLoginCard);
  if tbcMain.ActiveTab <> nil then
    RealignScrollBoxes(tbcMain.ActiveTab);
end;

procedure TfrmMobileMain.StyleBar(ABar: TRectangle; AStrip: TRectangle; ATitle: TLabel; ABack: TSpeedButton);
begin
  TMobileBrand.SolidFill(ABar.Fill, TMobileTheme.SurfaceCard);
  ABar.Stroke.Kind := TBrushKind.None;
  TMobileBrand.ApplyGradient(AStrip.Fill);
  AStrip.Stroke.Kind := TBrushKind.None;
  if ATitle <> nil then
    TMobileBrand.StyleLabel(ATitle, C_BAR_TITLE_SIZE, True, TMobileTheme.TextPrimary);
  if ABack <> nil then
  begin
    ABack.Text := C_BACK_GLYPH;
    TMobileBrand.StyleBarButton(ABack, C_BACK_GLYPH_SIZE);
  end;
end;

// "HappyVerse" iki etiketle yazılır ("Verse" marka mavisi). Satır kaydırma kapalı; genişlik yeni yazı boyutuna göre
// yeniden hesaplansın diye AutoSize kapatılıp açılır (tasarımdaki genişlik varsayılan yazı tipine göreydi).
procedure TfrmMobileMain.StyleWordmark(AHappy: TLabel; AVerse: TLabel; ASize: Single);
begin
  TMobileBrand.StyleLabel(AHappy, ASize, True, TMobileTheme.TextPrimary);
  TMobileBrand.StyleLabel(AVerse, ASize, True, TMobileTheme.BrandPrimary);
  AHappy.TextSettings.WordWrap := False;
  AVerse.TextSettings.WordWrap := False;
  AHappy.AutoSize := False;
  AHappy.AutoSize := True;
  AVerse.AutoSize := False;
  AVerse.AutoSize := True;
  // "Verse" her zaman "Happy"nin hemen sağında kalsın.
  AVerse.Position.X := AHappy.Position.X + AHappy.Width + 1;
end;

procedure TfrmMobileMain.ApplyTheme;
begin
  Fill.Kind  := TBrushKind.Solid;
  Fill.Color := TMobileTheme.BrandSurface;
  // SystemStatusBar.BackgroundColor bilerek atanmıyor: Android'de (S26) pencere arka planını değiştiriyor;
  // açılıştaki boş ekranın şüphelisi.

  // Giriş: üstte marka şeridi, logo + "HappyVerse" (Verse marka mavisi), beyaz kart, birincil düğme.
  TMobileBrand.ApplyGradient(recLoginStrip.Fill);
  recLoginStrip.Stroke.Kind := TBrushKind.None;
  TMobileBrand.LoadImage(imgLoginMark, C_RES_BRAND_MARK);
  StyleWordmark(lblLoginHappy, lblLoginVerse, C_BRAND_SIZE_LOGIN);
  TMobileBrand.SolidFill(recLoginCard.Fill, TMobileTheme.SurfaceCard);
  recLoginCard.Stroke.Color := TMobileTheme.Border;
  recLoginCard.XRadius      := C_TOKEN_RADIUS_OVERLAY;
  recLoginCard.YRadius      := C_TOKEN_RADIUS_OVERLAY;
  TMobileBrand.StyleLabel(lblTitle, C_TOKEN_FONT_SIZE_SUBTITLE + 2, True, TMobileTheme.TextPrimary);
  TMobileBrand.StyleLabel(lblSubtitle, C_TOKEN_FONT_SIZE_BODY, False, TMobileTheme.TextSecondary);
  TMobileBrand.StyleLabel(lblLoginError, C_TOKEN_FONT_SIZE_BODY, False, TMobileTheme.Critical);
  TMobileBrand.StylePrimaryButton(btnLogin, lblLoginButton);
  TMobileBrand.StyleLabel(lblServerAddress, C_TOKEN_FONT_SIZE_CAPTION, False, TMobileTheme.TextSecondary);
  TMobileBrand.StyleLabel(lblCopyright, C_TOKEN_FONT_SIZE_CAPTION, False, TMobileTheme.TextSecondary);

  // Ana menü çubuğu: işaret + "HappyVerse"; diğer çubuklarda geri düğmesi ve başlık.
  StyleBar(recHomeBar, recHomeStrip, nil, nil);
  TMobileBrand.LoadImage(imgHomeMark, C_RES_BRAND_MARK);
  StyleWordmark(lblHomeHappy, lblHomeVerse, C_BRAND_SIZE_BAR);
  TMobileBrand.StyleBarButton(btnLogout, C_TOKEN_FONT_SIZE_BODY);
  btnHomeRefresh.Text := C_REFRESH_GLYPH;
  TMobileBrand.StyleBarButton(btnHomeRefresh, C_BAR_TITLE_SIZE + 2);
  TMobileBrand.LoadImage(imgHomeBanner, C_RES_BRAND_BANNER);
  // Karşılama kartı: marka geçişi üzerinde beyaz yazı.
  TMobileBrand.ApplyGradient(recWelcome.Fill);
  recWelcome.Stroke.Kind := TBrushKind.None;
  recWelcome.XRadius     := C_WELCOME_RADIUS;
  recWelcome.YRadius     := C_WELCOME_RADIUS;
  TMobileBrand.StyleLabel(lblHomeWelcome, C_TOKEN_FONT_SIZE_SUBTITLE, True, TMobileTheme.TextOnAccent);
  TMobileBrand.StyleLabel(lblHomeInfo, C_TOKEN_FONT_SIZE_BODY - 1, False, TMobileTheme.TextOnAccent);
  StyleBar(recModuleBar, recModuleStrip, lblModuleTitle, btnModuleBack);
  TMobileBrand.StyleLabel(lblModuleInfo, C_TOKEN_FONT_SIZE_CAPTION, False, TMobileTheme.TextSecondary);
  StyleBar(recListBar, recListStrip, lblListTitle, btnListBack);
  TMobileBrand.StyleBarButton(btnListNew, C_TOKEN_FONT_SIZE_BODY);
  TMobileBrand.StyleLabel(lblListInfo, C_TOKEN_FONT_SIZE_CAPTION, False, TMobileTheme.TextSecondary);
  StyleBar(recRecordBar, recRecordStrip, lblRecordTitle, btnRecordBack);
  StyleBar(recIconBar, recIconStrip, lblIconTitle, btnIconBack);
  TMobileBrand.StyleLabel(lblIconInfo, C_TOKEN_FONT_SIZE_CAPTION, False, TMobileTheme.TextSecondary);
  TMobileBrand.StyleBarButton(btnRecordSave, C_TOKEN_FONT_SIZE_BODY);
  TMobileBrand.StyleLabel(lblRecordError, C_TOKEN_FONT_SIZE_BODY, False, TMobileTheme.Critical);
  TMobileBrand.StyleLabel(lblRecordInfo, C_TOKEN_FONT_SIZE_CAPTION, False, TMobileTheme.TextSecondary);
  // Silme düğmesi: kırmızı dolgulu, beyaz yazı (soluk görünmesin).
  TMobileBrand.StylePrimaryButton(btnRecordDelete, lblRecordDelete);
  TMobileBrand.SolidFill(btnRecordDelete.Fill, TMobileTheme.Critical);
  lblServerHint.StyledSettings := lblServerHint.StyledSettings - [TStyledSetting.FontColor];
  lblServerHint.TextSettings.FontColor := TMobileTheme.TextSecondary;

  // Kaydırılan içeriğin sonunda boşluk. Sekmelere Padding verilmez ve liste görünümleri burada (FormCreate)
  // değiştirilmez: Android'de ikisi de giriş ekranını boş bırakıyordu. Gezinme çubuğu FMX yüzeyinin dışında kalıyor.
  lytHomeBottom.Height   := C_CONTENT_BOTTOM;
  lytModuleBottom.Height := C_CONTENT_BOTTOM;
  lytRecordBottom.Height := C_CONTENT_BOTTOM;
end;

// Kartın yüksekliği görünen Top hizalı içeriğine göre (TRectangle kendiliğinden büyümez).
procedure TfrmMobileMain.FitToContent(AContainer: TControl);
var
  LChild: TControl;
  LHeight: Single;
begin
  LHeight := AContainer.Padding.Top + AContainer.Padding.Bottom;
  for LChild in AContainer.Controls do
  begin
    if LChild.Visible and (LChild.Align = TAlignLayout.Top) then
      LHeight := LHeight + LChild.Height + LChild.Margins.Top + LChild.Margins.Bottom;
  end;
  AContainer.Height := LHeight;
end;

function TfrmMobileMain.UiText(const AEnglish: string): string;
begin
  Result := FUiTexts.Translate(AEnglish);
end;

procedure TfrmMobileMain.ApplyUiTexts;

  // Kayıtlı çeviri hâlâ ekrandaysa İngilizcesinden yeniden çevrilir; kod metni değiştirdiyse yeni metin İngilizce
  // kabul edilir. Sonuç AKey altında saklanır.
  function NextText(const AKey: string; const ACurrent: string): string;
  var
    LOriginal: TUiOriginal;
  begin
    if not (FUiOriginals.TryGetValue(AKey, LOriginal) and (LOriginal.Translated = ACurrent)) then
      LOriginal.English := ACurrent;
    LOriginal.Translated := FUiTexts.Translate(LOriginal.English);
    FUiOriginals.AddOrSetValue(AKey, LOriginal);
    Result := LOriginal.Translated;
  end;

var
  LCaption: ICaption;
  LComponent: TComponent;
  LIndex: Integer;
begin
  // Yalnızca formun tasarımda konan denetimleri; kodla kurulan kutucuk ve alan denetimlerinin sahibi form değildir.
  for LIndex := 0 to ComponentCount - 1 do
  begin
    LComponent := Components[LIndex];
    if (LComponent.Name <> '') and (LComponent is TCustomEdit) then
      TCustomEdit(LComponent).TextPrompt := NextText(LComponent.Name + C_UI_KEY_PROMPT,
        TCustomEdit(LComponent).TextPrompt)
    else if (LComponent.Name <> '') and Supports(LComponent, ICaption, LCaption) and (LCaption.Text <> '') then
      LCaption.Text := NextText(LComponent.Name, LCaption.Text);
  end;
end;

function TfrmMobileMain.UserLanguage: string;
begin
  Result := FApi.Session.LanguageCode;
  if Result = '' then
    Result := C_DEFAULT_LANGUAGE;
end;

// İkinci ad sütununun dili: kullanıcının dili; kullanıcı İngilizce kullanıyorsa Türkçe (masaüstü ListLanguage).
function TfrmMobileMain.ListLanguage: string;
begin
  Result := UserLanguage;
  if SameText(Result, C_DEFAULT_LANGUAGE) then
    Result := C_SECOND_LANGUAGE;
end;

{ Arka plan işleri ve gezinme }

// AWork arka planda çalışır; ADone ya da AFailed(mesaj, HTTP durum kodu) ana thread'de. Bu arada kullanıcı başka
// ekrana geçtiyse (FViewGen değişti) sonuç yok sayılır.
procedure TfrmMobileMain.RunAsync(const AWork: TProc; const ADone: TProc; const AFailed: TProc<string, Integer>);
var
  LGen: Integer;
begin
  LGen := FViewGen;
  Inc(FBusyCount);
  UpdateBusy;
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
            Dec(FBusyCount);
            UpdateBusy;
            if LGen <> FViewGen then
              TMobileLog.Info('Result of a previous screen ignored.')
            else if LMessage = '' then
              ADone
            else
              AFailed(LMessage, LStatus);
          end;
        end);
    end);
end;

procedure TfrmMobileMain.UpdateBusy;
var
  LBusy: Boolean;
begin
  LBusy := FBusyCount > 0;
  aniLogin.Visible  := LBusy and (tbcMain.ActiveTab = tabLogin);
  aniLogin.Enabled  := aniLogin.Visible;
  aniHome.Visible   := LBusy and ((tbcMain.ActiveTab = tabHome) or (tbcMain.ActiveTab = tabModule));
  aniHome.Enabled   := aniHome.Visible;
  aniList.Visible   := LBusy and (tbcMain.ActiveTab = tabList);
  aniList.Enabled   := aniList.Visible;
  aniRecord.Visible := LBusy and (tbcMain.ActiveTab = tabRecord);
  aniRecord.Enabled := aniRecord.Visible;
  btnLogin.Enabled        := not LBusy;
  btnServer.Enabled       := not LBusy;
  btnLogout.Enabled       := not LBusy;
  btnRecordSave.Enabled   := not LBusy;
  btnRecordDelete.Enabled := not LBusy;
  FitToContent(recLoginCard);
end;

procedure TfrmMobileMain.Navigate(ATab: TTabItem; ABackwards: Boolean);
begin
  Inc(FViewGen);
  if ABackwards then
    tbcMain.SetActiveTabWithTransition(ATab, TTabTransition.Slide, TTabTransitionDirection.Reversed)
  else if tbcMain.ActiveTab = tabLogin then
    tbcMain.SetActiveTabWithTransition(ATab, TTabTransition.None)
  else
    tbcMain.SetActiveTabWithTransition(ATab, TTabTransition.Slide);
  // aniHome ana menü ve modül sekmelerinde ortak kullanılır.
  if ((ATab = tabHome) or (ATab = tabModule)) and (aniHome.Parent <> ATab) then
    aniHome.Parent := ATab;
  RealignScrollBoxes(ATab);
  UpdateBusy;
end;

// Geri: ikon arama -> kayıt -> liste -> modül -> ana menü; sunucu ayarı -> giriş.
// Ana menüde ve girişte False (sistem kapatır).
function TfrmMobileMain.GoBack: Boolean;
begin
  Result := True;
  if tbcMain.ActiveTab = tabIcon then
  begin
    // İkon seçilmeden dönülür; kayıt formu olduğu gibi kalır.
    tmrIconSearch.Enabled := False;
    Navigate(tabRecord, True);
  end
  else if tbcMain.ActiveTab = tabRecord then
  begin
    ClearRecord;
    Navigate(tabList, True);
  end
  else if tbcMain.ActiveTab = tabList then
  begin
    tmrSearch.Enabled := False;
    ClearListRows;
    lvRecords.Items.Clear;
    Navigate(tabModule, True);
  end
  else if tbcMain.ActiveTab = tabModule then
    Navigate(tabHome, True)
  else if tbcMain.ActiveTab = tabServer then
    Navigate(tabLogin, True)
  else
    Result := False;
end;

procedure TfrmMobileMain.btnBackClick(Sender: TObject);
begin
  GoBack;
end;

procedure TfrmMobileMain.FormKeyUp(Sender: TObject; var Key: Word; var KeyChar: WideChar; Shift: TShiftState);
begin
  // Android geri tuşu: bir önceki ekrana döner; ana menüde ve girişte sistem davranışı.
  if (Key = vkHardwareBack) and GoBack then
    Key := 0;
end;

// Sunucunun 401'i oturumun bittiğini söyler: giriş ekranı. Diğer hatalar ekrandaki bilgi satırına yazılır.
procedure TfrmMobileMain.HandleFailure(const AMessage: string; AStatus: Integer; AInfo: TLabel);
begin
  if AStatus = C_HTTP_UNAUTHORIZED then
  begin
    ClearSessionData;
    ShowLogin(AMessage);
  end
  else if AInfo <> nil then
  begin
    AInfo.Text    := AMessage;
    AInfo.Visible := True;
  end;
end;

{ Giriş ve sunucu ayarı }

procedure TfrmMobileMain.UpdateServerLabel;
begin
  lblServerAddress.Text := UiText('Server') + ': ' + FSettings.BaseUrl;
end;

procedure TfrmMobileMain.ShowLogin(const AError: string);
begin
  lblLoginError.Text    := AError;
  lblLoginError.Visible := AError <> '';
  edtPassword.Text      := '';
  Inc(FViewGen);
  tbcMain.SetActiveTabWithTransition(tabLogin, TTabTransition.None);
  UpdateBusy;
  FitToContent(recLoginCard);
  RestyleControls;
  RealignScrollBoxes(tabLogin);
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
      TMobileLog.Info(Format('Startup: session resumed = %s', [BoolToStr(LResumed, True)]));
      if LResumed then
        ShowHome
      else
        ShowLogin;
    end,
    procedure(AMessage: string; AStatus: Integer)
    begin
      // Sunucuya ulaşılamadı (durum 0): saklı oturum silinmez; sunucu ayarı açılır, adres düzeltilir ya da
      // geri dönülüp tekrar denenir. Diğer hatalar giriş ekranında.
      if AStatus = 0 then
        ShowServerError(AMessage)
      else
        ShowLogin(AMessage);
    end);
end;

procedure TfrmMobileMain.ShowServerError(const AMessage: string);
begin
  ShowLogin(AMessage);
  edtServerUrl.Text  := FSettings.BaseUrl;
  lblServerHint.Text := Format(C_MSG_SERVER_UNREACHABLE, [FSettings.BaseUrl, AMessage]);
  lblServerHint.TextSettings.FontColor := TMobileTheme.Critical;
  Navigate(tabServer, False);
end;

procedure TfrmMobileMain.btnLoginClick(Sender: TObject);
var
  LPassword: string;
  LRemember: Boolean;
  LUserName: string;
begin
  if FBusyCount > 0 then
    Exit;
  LUserName := Trim(edtUserName.Text);
  LPassword := edtPassword.Text;
  LRemember := chkRemember.IsChecked;
  if (LUserName = '') or (LPassword = '') then
    ShowLogin('Enter your user name and password.')
  else
  begin
    lblLoginError.Visible := False;
    FitToContent(recLoginCard);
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
          ShowHome;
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

procedure TfrmMobileMain.ClearSessionData;
begin
  TUserGrants.Clear;
  FCatalog.Clear;
  FLabelSets.Clear;
  FUiTexts.Clear;
  ApplyUiTexts;
  FMetaCache.Clear;
  FHomeEntries  := nil;
  FModuleItems  := nil;
  ClearListRows;
  ClearRecord;
  FHomeGrid.Clear;
  FModuleGrid.Clear;
  lvRecords.Items.Clear;
  edtSearch.Text := '';
end;

procedure TfrmMobileMain.btnLogoutClick(Sender: TObject);
begin
  if FBusyCount > 0 then
    Exit;
  RunAsync(
    procedure
    begin
      FApi.Logout;
    end,
    procedure
    begin
      ClearSessionData;
      ShowLogin;
    end,
    procedure(AMessage: string; AStatus: Integer)
    begin
      ClearSessionData;
      ShowLogin;
    end);
end;

procedure TfrmMobileMain.btnServerClick(Sender: TObject);
begin
  edtServerUrl.Text  := FSettings.BaseUrl;
  lblServerHint.Text := UiText(C_MSG_SERVER_HINT);
  lblServerHint.TextSettings.FontColor := TMobileTheme.TextSecondary;
  Navigate(tabServer, False);
end;

procedure TfrmMobileMain.btnServerBackClick(Sender: TObject);
begin
  Navigate(tabLogin, True);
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
    lblServerHint.Text := UiText('The address must start with http:// or https://')
  else
  begin
    FSettings.BaseUrl := LUrl;
    FSettings.Save;
    FApi.BaseUrl := FSettings.BaseUrl;
    UpdateServerLabel;
    btnServerBackClick(Sender);
    // Saklı oturum varsa yeni adresle hemen denenir.
    TryResumeSession;
  end;
end;

{ Ana menü: modüller (web buildModuleNav; alt modüllü ana modül başlık olur) }

procedure TfrmMobileMain.ShowHome;
begin
  lblHomeWelcome.Text := UiText('Welcome') + ', ' + FApi.Session.FullName;
  Navigate(tabHome, False);
  LoadCatalog;
end;

// Menü verisi girişten sonra bir kez okunur (masaüstü TfrmMain.LoadCatalog): modül / form / rapor kayıtları,
// kullanıcının yetkileri ve ekran tanımları. Ekran tanımları alınamazsa menü yine kurulur.
procedure TfrmMobileMain.LoadCatalog;
var
  LCaptions: string;
  LGrants: string;
  LLanguage: string;
  LLists: TArray<string>;
  LScreens: string;
begin
  LLanguage := UserLanguage;
  lblHomeInfo.Text := UiText(C_MSG_LOADING);
  FHomeGrid.Clear;
  RunAsync(
    procedure
    var
      LBody: TJSONObject;
      LType: Integer;
    begin
      LLists := nil;
      for LType in C_MENU_TYPES do
      begin
        LBody := TJSONObject.Create;
        try
          LBody.AddPair('Language', LLanguage);
          LBody.AddPair('Type', TJSONNumber.Create(LType));
          LBody.AddPair('Product', TJSONNumber.Create(C_SYSTEM_PRODUCT_TRAVEL));
          LLists := LLists + [FApi.EntityList(C_ENTITY_SYSTEM, LBody.ToJSON)];
        finally
          LBody.Free;
        end;
      end;
      LGrants := FApi.GetJson(C_PATH_GRANTS);
      try
        LScreens := FApi.GetJson(C_PATH_SCREENS);
      except
        on E: EMobileApiError do
        begin
          if E.StatusCode = C_HTTP_UNAUTHORIZED then
            raise;
          TMobileLog.Warn('Screen definitions could not be loaded: ' + E.Message);
          LScreens := '';
        end;
      end;
      // Arayüz metinleri kullanıcının dilinde; alınamazsa İngilizce kalır, menü yine kurulur.
      LCaptions := '';
      if not SameText(LLanguage, C_DEFAULT_LANGUAGE) then
      begin
        try
          LCaptions := FApi.GetCaptions(LLanguage);
        except
          on E: EMobileApiError do
          begin
            if E.StatusCode = C_HTTP_UNAUTHORIZED then
              raise;
            TMobileLog.Warn('Captions could not be loaded: ' + E.Message);
          end;
        end;
      end;
    end,
    procedure
    var
      LContent: string;
    begin
      try
        FCatalog.Clear;
        for LContent in LLists do
          FCatalog.AddSystemRows(LContent);
        TUserGrants.LoadFromJson(LGrants);
        if LScreens <> '' then
          FCatalog.LoadScreens(LScreens);
        FUiTexts.Clear;
        if LCaptions <> '' then
          FUiTexts.Load(LCaptions);
        ApplyUiTexts;
        FillHome;
      except
        on E: Exception do
        begin
          TMobileLog.Error('Menu could not be read: ' + E.ClassName + ': ' + E.Message);
          lblHomeInfo.Text := UiText(C_MSG_MENU_FAILED);
        end;
      end;
    end,
    procedure(AMessage: string; AStatus: Integer)
    begin
      HandleFailure(AMessage, AStatus, lblHomeInfo);
    end);
end;

procedure TfrmMobileMain.FillHome;
var
  LIndex: Integer;
  LTiles: TArray<TMobileTile>;
begin
  FHomeEntries := FCatalog.ModuleEntries;
  SetLength(LTiles, Length(FHomeEntries));
  for LIndex := 0 to High(FHomeEntries) do
  begin
    LTiles[LIndex].Title   := FHomeEntries[LIndex].Name;
    LTiles[LIndex].Group   := FHomeEntries[LIndex].Group;
    LTiles[LIndex].Enabled := FHomeEntries[LIndex].Enabled;
    LTiles[LIndex].Tag     := LIndex;
    if not FHomeEntries[LIndex].Enabled then
      LTiles[LIndex].Detail := UiText(C_MSG_NO_PERMISSION)
    else
      LTiles[LIndex].Detail := '';
  end;
  FHomeGrid.SetTiles(LTiles);
  if Length(FHomeEntries) = 0 then
    lblHomeInfo.Text := UiText('No modules are available for your account.')
  else
    lblHomeInfo.Text := UiText('Select a module to start.');
end;

procedure TfrmMobileMain.HomeTileClick(Sender: TObject);
var
  LIndex: Integer;
begin
  LIndex := TControl(Sender).Tag;
  if (LIndex >= 0) and (LIndex <= High(FHomeEntries)) then
  begin
    if FHomeEntries[LIndex].Enabled then
      OpenModule(FHomeEntries[LIndex].ModuleID)
    else
      lblHomeInfo.Text := UiText('You do not have permission to open this module.');
  end;
end;

procedure TfrmMobileMain.btnHomeRefreshClick(Sender: TObject);
begin
  if FBusyCount = 0 then
    LoadCatalog;
end;

// Kutucuk kabının genişliği değişince (döndürme, pencere boyutu) ızgara yeniden dizilir.
procedure TfrmMobileMain.TilesResize(Sender: TObject);
begin
  if Sender = lytHomeTiles then
    FHomeGrid.ContainerResized
  else if Sender = lytModuleTiles then
    FModuleGrid.ContainerResized;
end;

{ Modül menüsü: formlar (web buildModuleItems; başlık formların altında gruplu) }

procedure TfrmMobileMain.OpenModule(AModuleID: Integer);
begin
  FModuleID := AModuleID;
  lblModuleTitle.Text := FCatalog.ModuleName(AModuleID);
  FillModule;
  Navigate(tabModule, False);
end;

procedure TfrmMobileMain.FillModule;
var
  LIndex: Integer;
  LTiles: TArray<TMobileTile>;
begin
  FModuleItems := FCatalog.ModuleItems(FModuleID);
  SetLength(LTiles, Length(FModuleItems));
  for LIndex := 0 to High(FModuleItems) do
  begin
    LTiles[LIndex].Title   := FModuleItems[LIndex].Title;
    LTiles[LIndex].Group   := FModuleItems[LIndex].Group;
    LTiles[LIndex].Tag     := LIndex;
    LTiles[LIndex].Enabled := FModuleItems[LIndex].Enabled and (FModuleItems[LIndex].Screen.Kind = fskList);
    if not FModuleItems[LIndex].Enabled then
      LTiles[LIndex].Detail := UiText(C_MSG_NO_PERMISSION)
    else if FModuleItems[LIndex].Screen.Kind <> fskList then
      LTiles[LIndex].Detail := UiText(C_MSG_NOT_ON_MOBILE)
    else
      LTiles[LIndex].Detail := '';
  end;
  FModuleGrid.SetTiles(LTiles);
  vsbModule.ViewportPosition := PointF(0, 0);
  if Length(FModuleItems) = 0 then
    lblModuleInfo.Text := UiText('This module has no forms yet.')
  else if not FCatalog.ScreensLoaded then
    lblModuleInfo.Text := UiText('Screen definitions could not be loaded. Forms cannot be opened right now.')
  else
    lblModuleInfo.Text := UiText('Select a form.');
end;

procedure TfrmMobileMain.ModuleTileClick(Sender: TObject);
var
  LIndex: Integer;
begin
  LIndex := TControl(Sender).Tag;
  if (LIndex >= 0) and (LIndex <= High(FModuleItems)) then
  begin
    if not FModuleItems[LIndex].Enabled then
      lblModuleInfo.Text := UiText('You do not have permission to open this form.')
    else if FModuleItems[LIndex].Screen.Kind <> fskList then
      lblModuleInfo.Text := UiText('This screen is not available on mobile yet. Use HappyVerse Web or Desktop.')
    else
      OpenForm(FModuleItems[LIndex]);
  end;
end;

{ Genel liste (web ScreenList / EntityTable) }

procedure TfrmMobileMain.OpenForm(const AItem: TModuleItem);
begin
  FListItem := AItem;
  FListDef  := AItem.Screen.Def;
  lblListTitle.Text  := AItem.Title;
  btnListNew.Visible := (FListDef.KeyField <> '') and TUserGrants.Can(AItem.FormID, gaCreate);
  tmrSearch.Enabled  := False;
  edtSearch.Text     := '';
  ClearListRows;
  lvRecords.Items.Clear;
  Navigate(tabList, False);
  SetupListFilter;
  LoadList(True);
end;

// Seçim kutusu (ör. Modules ekranında ürün): ilk satır "All"; seçenekler sabit listeden, seçim listesinden ya da
// bir tablonun aktif kayıtlarından. Ekran tanımındaki varsayılan seçili gelir.
procedure TfrmMobileMain.SetupListFilter;
var
  LOption: TScreenFilterOption;
  LStatic: TArray<TLookupOption>;
  LStaticItem: TLookupOption;
begin
  FListFilterValue      := FListDef.Filter.InitialValue;
  cbxListFilter.Visible := not FListDef.Filter.IsEmpty;
  if not FListDef.Filter.IsEmpty then
  begin
    LStatic := nil;
    for LOption in FListDef.Filter.Options do
    begin
      LStaticItem.ID   := LOption.Value;
      LStaticItem.Name := LOption.Text;
      LStatic := LStatic + [LStaticItem];
    end;
    FillListFilter(LStatic);
    if FListDef.Filter.HasDynamicOptions then
      LoadFilterOptions(FListDef.Filter);
  end;
end;

// Seçenekler bir tablonun aktif kayıtlarından (Entity + EntityType, ör. ürünler) ya da seçim listesinden gelir.
procedure TfrmMobileMain.LoadFilterOptions(const AFilter: TScreenFilter);
var
  LBody: TJSONObject;
  LContent: string;
  LFilter: TScreenFilter;
  LKeyField: string;
  LLanguage: string;
  LListBody: string;
  LTarget: TScreenDef;
  LUseLabels: Boolean;
begin
  LFilter    := AFilter;
  LLanguage  := UserLanguage;
  LUseLabels := LFilter.Entity = '';
  LKeyField  := '';
  LListBody  := '';
  if not LUseLabels then
  begin
    LBody := TJSONObject.Create;
    try
      LBody.AddPair('Language', ListLanguage);
      if FCatalog.TryGetBaseDef(LFilter.Entity, LFilter.EntityType, LTarget) then
      begin
        LKeyField := LTarget.KeyField;
        if (LTarget.TypeFilter <> '') and (LFilter.EntityType > 0) then
          LBody.AddPair(LTarget.TypeFilter, TJSONNumber.Create(LFilter.EntityType));
      end;
      LListBody := LBody.ToJSON;
    finally
      LBody.Free;
    end;
  end;
  RunAsync(
    procedure
    begin
      if LUseLabels then
      begin
        if not FLabelSets.Loaded then
          LContent := FApi.EntityList(C_ENTITY_LABEL_SETS, Format('{"Language":"%s"}', [LLanguage]));
      end
      else
        LContent := FApi.EntityList(LFilter.Entity, LListBody);
    end,
    procedure
    begin
      if LUseLabels then
      begin
        if not FLabelSets.Loaded then
          FLabelSets.Load(LContent);
        FillListFilter(FLabelSets.Items(LFilter.LabelSet));
      end
      else
        FillListFilter(TMobileRecordForm.LookupOptions(LContent, LKeyField));
    end,
    procedure(AMessage: string; AStatus: Integer)
    begin
      // Seçenekler okunamazsa liste yine açılır; seçili değer numarasıyla durur.
      TMobileLog.Warn('Filter options could not be loaded: ' + AMessage);
      if AStatus = C_HTTP_UNAUTHORIZED then
        HandleFailure(AMessage, AStatus, lblListInfo);
    end);
end;

procedure TfrmMobileMain.FillListFilter(const AOptions: TArray<TLookupOption>);
var
  LIndex: Integer;
  LKnown: Boolean;
  LOption: TLookupOption;
begin
  FFillingFilter := True;
  try
    cbxListFilter.Items.Clear;
    FListFilterIDs := [0];
    cbxListFilter.Items.Add('All');
    LKnown := FListFilterValue = 0;
    for LOption in AOptions do
      LKnown := LKnown or (LOption.ID = FListFilterValue);
    // Seçili değer henüz yüklenmediyse kaybolmasın diye numarasıyla gösterilir.
    if not LKnown then
    begin
      cbxListFilter.Items.Add('#' + IntToStr(FListFilterValue));
      FListFilterIDs := FListFilterIDs + [FListFilterValue];
    end;
    for LOption in AOptions do
    begin
      cbxListFilter.Items.Add(LOption.Name);
      FListFilterIDs := FListFilterIDs + [LOption.ID];
    end;
    cbxListFilter.ItemIndex := 0;
    for LIndex := 0 to High(FListFilterIDs) do
    begin
      if (FListFilterValue <> 0) and (FListFilterIDs[LIndex] = FListFilterValue) then
        cbxListFilter.ItemIndex := LIndex;
    end;
  finally
    FFillingFilter := False;
  end;
end;

procedure TfrmMobileMain.cbxListFilterChange(Sender: TObject);
begin
  if FFillingFilter or (cbxListFilter.ItemIndex < 0) or (cbxListFilter.ItemIndex > High(FListFilterIDs)) then
    Exit;
  FListFilterValue := FListFilterIDs[cbxListFilter.ItemIndex];
  LoadList(True);
end;

procedure TfrmMobileMain.ClearListRows;
begin
  FListRows.Clear;
  FListPages.Clear;
  FListTotal := 0;
  FListPage  := 0;
end;

// Liste yordamı Page / PageSize alıyorsa sayfalama ve arama sunucuda yapılır ("Load more"); almıyorsa satırlar
// bir kez çekilir ve cihazda süzülür. Yordama dil (tablo çok dilliyse liste dili), tür ve seçim kutusu gider.
procedure TfrmMobileMain.LoadList(AReset: Boolean);
var
  LCached: Boolean;
  LContent: string;
  LDef: TScreenDef;
  LFilterValue: Integer;
  LLanguage: string;
  LMeta: TEntityMeta;
  LMetaContent: string;
  LPage: Integer;
  LSearch: string;
begin
  if AReset then
  begin
    ClearListRows;
    lvRecords.Items.Clear;
    LPage := 1;
  end
  else
    LPage := FListPage + 1;
  LDef         := FListDef;
  LFilterValue := FListFilterValue;
  LSearch      := Trim(edtSearch.Text);
  if LDef.HasLanguage then
    LLanguage := ListLanguage
  else
    LLanguage := UserLanguage;
  LCached := FMetaCache.TryGetValue(LDef.Entity.ToLower, LMeta);
  lblListInfo.Text := UiText(C_MSG_LOADING);
  RunAsync(
    procedure
    var
      LBody: TJSONObject;
    begin
      if not LCached then
      begin
        try
          LMetaContent := FApi.EntityMetadata(LDef.Entity);
          LMeta := TMobileRecordForm.ParseMeta(LMetaContent);
        except
          on E: EMobileApiError do
          begin
            // Metadata alınamazsa cihazda süzmeyle devam edilir.
            if E.StatusCode = C_HTTP_UNAUTHORIZED then
              raise;
            TMobileLog.Warn('Metadata could not be loaded: ' + E.Message);
            LMeta := Default(TEntityMeta);
          end;
        end;
      end;
      LBody := TJSONObject.Create;
      try
        LBody.AddPair('Language', LLanguage);
        if (LDef.TypeFilter <> '') and (LDef.TypeValue > 0) then
          LBody.AddPair(LDef.TypeFilter, TJSONNumber.Create(LDef.TypeValue));
        if not LDef.Filter.IsEmpty and (LFilterValue > 0) then
          LBody.AddPair(LDef.Filter.Field, TJSONNumber.Create(LFilterValue));
        if LMeta.SupportsServerPaging then
        begin
          LBody.AddPair('Search', LSearch);
          LBody.AddPair('Page', TJSONNumber.Create(LPage));
          LBody.AddPair('PageSize', TJSONNumber.Create(C_PAGE_SIZE));
          LBody.AddPair('SortBy', '');
        end;
        LContent := FApi.EntityList(LDef.Entity, LBody.ToJSON);
      finally
        LBody.Free;
      end;
    end,
    procedure
    var
      LItem: TJSONValue;
      LItems: TJSONArray;
      LRoot: TJSONValue;
      LTotal: Integer;
    begin
      if not LCached and (LMeta.Entity <> '') then
        FMetaCache.AddOrSetValue(LDef.Entity.ToLower, LMeta);
      FListServerPaging := LMeta.SupportsServerPaging;
      LRoot := TJSONObject.ParseJSONValue(LContent);
      LItems := TMobileRecordForm.ListItems(LRoot, LTotal);
      if LItems = nil then
      begin
        LRoot.Free;
        lblListInfo.Text := UiText('Unexpected response from the server.');
      end
      else
      begin
        FListPages.Add(LRoot);
        for LItem in LItems do
        begin
          if LItem is TJSONObject then
            FListRows.Add(TJSONObject(LItem));
        end;
        FListPage  := LPage;
        FListTotal := LTotal;
        FillRecords;
      end;
    end,
    procedure(AMessage: string; AStatus: Integer)
    begin
      HandleFailure(AMessage, AStatus, lblListInfo);
    end);
end;

procedure TfrmMobileMain.FillRecords;
var
  LItem: TListViewItem;
  LRow: TJSONObject;
  LShown: Integer;
begin
  LShown := 0;
  // Kayıt listesinde görsel yok: başlık ve altında ayrıntı satırı (liste ilk dolarken ayarlanır, bkz. ApplyTheme).
  if lvRecords.ItemAppearanceObjects.ItemObjects.Image.Visible then
    lvRecords.ItemAppearanceObjects.ItemObjects.Image.Visible := False;
  lvRecords.BeginUpdate;
  try
    lvRecords.Items.Clear;
    for LRow in FListRows do
    begin
      if FListServerPaging or TMobileRecordForm.RowMatches(LRow, FListDef, edtSearch.Text) then
      begin
        LItem        := lvRecords.Items.Add;
        LItem.Text   := TMobileRecordForm.RowTitle(LRow, FListDef);
        LItem.Detail := TMobileRecordForm.RowDetail(LRow, FListDef, FUiTexts);
        LItem.Tag    := TMobileRecordForm.RowKey(LRow, FListDef);
        Inc(LShown);
      end;
    end;
    if FListServerPaging and (FListRows.Count < FListTotal) then
    begin
      LItem      := lvRecords.Items.Add;
      LItem.Text := Format('Load more (%d of %d)', [FListRows.Count, FListTotal]);
      LItem.Tag  := C_TAG_LOAD_MORE;
    end;
  finally
    lvRecords.EndUpdate;
  end;
  if FListRows.Count = 0 then
    lblListInfo.Text := UiText('No records.')
  else if LShown = 0 then
    lblListInfo.Text := UiText('No records match your search.')
  else if FListServerPaging then
    lblListInfo.Text := Format('%d records', [FListTotal])
  else
    lblListInfo.Text := Format('%d of %d records', [LShown, FListRows.Count]);
end;

procedure TfrmMobileMain.edtSearchChangeTracking(Sender: TObject);
begin
  // Sunucu sayfalamasında her tuşta istek atılmaz; kısa bir beklemeden sonra ilk sayfa yeniden okunur.
  if FListServerPaging then
  begin
    tmrSearch.Enabled := False;
    tmrSearch.Enabled := True;
  end
  else
    FillRecords;
end;

procedure TfrmMobileMain.tmrSearchTimer(Sender: TObject);
begin
  tmrSearch.Enabled := False;
  if tbcMain.ActiveTab = tabList then
    LoadList(True);
end;

procedure TfrmMobileMain.lvRecordsItemClick(const Sender: TObject; const AItem: TListViewItem);
begin
  if AItem.Tag = C_TAG_LOAD_MORE then
  begin
    if FBusyCount = 0 then
      LoadList(False);
  end
  else if (AItem.Tag > 0) and (FListDef.KeyField <> '') then
    OpenRecord(AItem.Tag);
end;

procedure TfrmMobileMain.lvRecordsPullRefresh(Sender: TObject);
begin
  if FBusyCount = 0 then
    LoadList(True);
end;

procedure TfrmMobileMain.btnListNewClick(Sender: TObject);
begin
  OpenRecord(0);
end;

{ Kayıt formu (web RecordPanel): alanlar Crud yordamının parametrelerinden }

procedure TfrmMobileMain.ClearRecord;
begin
  FEditors.Clear;
  FreeAndNil(FRecordItem);
  FreeAndNil(FRecordDefaults);
  FRecordFields := nil;
  FRecordMeta   := Default(TEntityMeta);
  FRecordID     := 0;
end;

procedure TfrmMobileMain.ShowRecordError(const AMessage: string);
begin
  lblRecordError.Text    := AMessage;
  lblRecordError.Visible := AMessage <> '';
  if AMessage <> '' then
    vsbRecord.ViewportPosition := PointF(0, 0);
end;

procedure TfrmMobileMain.OpenRecord(ARecordID: Integer);
var
  LCached: Boolean;
  LDef: TScreenDef;
  LFields: TArray<TFieldSpec>;
  LItemContent: string;
  LLabelContent: string;
  LLanguage: string;
  LListLanguage: string;
  LMeta: TEntityMeta;
  LNeedLabels: Boolean;
  LOptions: TArray<TArray<TLookupOption>>;
begin
  ClearRecord;
  FRecordID := ARecordID;
  LDef      := FListDef;
  if ARecordID > 0 then
    lblRecordTitle.Text := FListItem.Title
  else
    lblRecordTitle.Text := UiText('New') + ' ' + FListItem.Title;
  ShowRecordError('');
  lblRecordInfo.Visible   := False;
  btnRecordSave.Visible   := False;
  btnRecordDelete.Visible := False;
  Navigate(tabRecord, False);
  LLanguage     := UserLanguage;
  LListLanguage := ListLanguage;
  LCached       := FMetaCache.TryGetValue(LDef.Entity.ToLower, LMeta);
  LNeedLabels   := not FLabelSets.Loaded;
  RunAsync(
    procedure
    var
      LBody: TJSONObject;
      LIndex: Integer;
      LLabels: TMobileLabelSets;
      LTarget: TScreenDef;
    begin
      if not LCached then
        LMeta := TMobileRecordForm.ParseMeta(FApi.EntityMetadata(LDef.Entity));
      if ARecordID > 0 then
        LItemContent := FApi.EntityItem(LDef.Entity, ARecordID, LLanguage);
      LFields := TMobileRecordForm.BuildFields(LMeta, LDef, LLanguage, FCatalog);
      SetLength(LOptions, Length(LFields));
      LLabels := TMobileLabelSets.Create;
      try
        for LIndex := 0 to High(LFields) do
        begin
          if LFields[LIndex].Kind = fkLookup then
          begin
            try
              if LFields[LIndex].Lookup.LabelSets <> '' then
              begin
                // Seçim listeleri oturumda bir kez okunur; ana thread FLabelSets'e yükler.
                if LNeedLabels and (LLabelContent = '') then
                begin
                  LLabelContent := FApi.EntityList(C_ENTITY_LABEL_SETS, Format('{"Language":"%s"}', [LLanguage]));
                  LLabels.Load(LLabelContent);
                end;
                if LNeedLabels then
                  LOptions[LIndex] := LLabels.Items(LFields[LIndex].Lookup.LabelSets)
                else
                  LOptions[LIndex] := FLabelSets.Items(LFields[LIndex].Lookup.LabelSets);
              end
              else if FCatalog.TryGetBaseDef(LFields[LIndex].Lookup.TargetEntity, LFields[LIndex].Lookup.TargetType,
                LTarget) then
              begin
                LBody := TJSONObject.Create;
                try
                  LBody.AddPair('Language', LListLanguage);
                  if (LTarget.TypeFilter <> '') and (LFields[LIndex].Lookup.TargetType > 0) then
                    LBody.AddPair(LTarget.TypeFilter, TJSONNumber.Create(LFields[LIndex].Lookup.TargetType));
                  if LFields[LIndex].Lookup.FilterField <> '' then
                    LBody.AddPair(LFields[LIndex].Lookup.FilterField,
                      TJSONNumber.Create(LFields[LIndex].Lookup.FilterValue));
                  LOptions[LIndex] := TMobileRecordForm.LookupOptions(
                    FApi.EntityList(LFields[LIndex].Lookup.TargetEntity, LBody.ToJSON), LTarget.KeyField);
                finally
                  LBody.Free;
                end;
              end;
            except
              on E: EMobileApiError do
              begin
                // Seçenekler okunamazsa alan yine açılır; kayıttaki değer numarasıyla görünür.
                if E.StatusCode = C_HTTP_UNAUTHORIZED then
                  raise;
                TMobileLog.Warn(Format('Lookup %s could not be loaded: %s', [LFields[LIndex].Name, E.Message]));
              end;
            end;
          end;
        end;
      finally
        LLabels.Free;
      end;
    end,
    procedure
    var
      LCanSave: Boolean;
      LIndex: Integer;
      LValues: TArray<string>;
    begin
      if not LCached and (LMeta.Entity <> '') then
        FMetaCache.AddOrSetValue(LDef.Entity.ToLower, LMeta);
      if LNeedLabels and (LLabelContent <> '') and not FLabelSets.Loaded then
        FLabelSets.Load(LLabelContent);
      // Alan başlıkları kullanıcının dilinde (caption setinde İngilizce metniyle eşleşen label kaydı).
      for LIndex := 0 to High(LFields) do
        LFields[LIndex].LabelText := FUiTexts.Translate(LFields[LIndex].LabelText);
      FRecordMeta   := LMeta;
      FRecordFields := LFields;
      if ARecordID > 0 then
        FRecordItem := TMobileRecordForm.ParseItem(LItemContent);
      // Yeni kayıt listedeki seçimlerle açılır (masaüstü NewRecord ADefaultsJson): tür ve seçim kutusu.
      FRecordDefaults := TJSONObject.Create;
      if (LDef.TypeFilter <> '') and (LDef.TypeValue > 0) then
        FRecordDefaults.AddPair(LDef.TypeFilter, TJSONNumber.Create(LDef.TypeValue));
      if not LDef.Filter.IsEmpty and (FListFilterValue > 0) then
        FRecordDefaults.AddPair(LDef.Filter.Field, TJSONNumber.Create(FListFilterValue));
      if ARecordID > 0 then
        LCanSave := TUserGrants.Can(FListItem.FormID, gaUpdate)
      else
        LCanSave := TUserGrants.Can(FListItem.FormID, gaCreate);
      LCanSave := LCanSave and (Length(LFields) > 0);
      LValues  := TMobileRecordForm.InitialValues(LFields, FRecordItem, FRecordDefaults);
      EnsureIconPack;
      FEditors.Build(LFields, LValues, LOptions, not LCanSave);
      btnRecordSave.Visible   := LCanSave;
      btnRecordDelete.Visible := (ARecordID > 0) and TUserGrants.Can(FListItem.FormID, gaDelete);
      if Length(LFields) = 0 then
        lblRecordInfo.Text := UiText(C_MSG_NOT_EDITABLE)
      else if not LCanSave then
        lblRecordInfo.Text := UiText(C_MSG_READ_ONLY);
      lblRecordInfo.Visible := (Length(LFields) = 0) or not LCanSave;
    end,
    procedure(AMessage: string; AStatus: Integer)
    begin
      if AStatus = C_HTTP_UNAUTHORIZED then
        HandleFailure(AMessage, AStatus, nil)
      else
        ShowRecordError(AMessage);
    end);
end;

procedure TfrmMobileMain.btnRecordSaveClick(Sender: TObject);
begin
  if FBusyCount = 0 then
    SaveRecord;
end;

procedure TfrmMobileMain.SaveRecord;
var
  LBody: string;
  LEntity: string;
  LError: string;
  LRecordID: Integer;
  LValues: TArray<string>;
begin
  LValues := FEditors.Values;
  LError  := TMobileRecordForm.Validate(FRecordFields, LValues);
  ShowRecordError(LError);
  if LError = '' then
  begin
    LBody := TMobileRecordForm.BuildSaveBody(FRecordMeta, FRecordFields, LValues, FRecordItem, FRecordDefaults,
      UserLanguage);
    LEntity   := FListDef.Entity;
    LRecordID := FRecordID;
    RunAsync(
      procedure
      begin
        FApi.EntitySave(LEntity, LRecordID, LBody);
      end,
      procedure
      begin
        GoBack;
        LoadList(True);
      end,
      procedure(AMessage: string; AStatus: Integer)
      begin
        if AStatus = C_HTTP_UNAUTHORIZED then
          HandleFailure(AMessage, AStatus, nil)
        else if AStatus = C_HTTP_CONFLICT then
          ShowRecordError(AMessage + C_MSG_CONFLICT_HINT)
        else
          ShowRecordError(AMessage);
      end);
  end;
end;

procedure TfrmMobileMain.btnRecordDeleteClick(Sender: TObject);
begin
  if (FBusyCount > 0) or (FRecordID <= 0) then
    Exit;
  TDialogService.MessageDialog(UiText('Delete this record?'), TMsgDlgType.mtConfirmation,
    [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], TMsgDlgBtn.mbNo, 0,
    procedure(const AResult: TModalResult)
    begin
      if AResult = mrYes then
        DeleteRecord;
    end);
end;

procedure TfrmMobileMain.DeleteRecord;
var
  LEntity: string;
  LRecordID: Integer;
begin
  LEntity   := FListDef.Entity;
  LRecordID := FRecordID;
  RunAsync(
    procedure
    begin
      FApi.EntityDelete(LEntity, LRecordID);
    end,
    procedure
    begin
      GoBack;
      LoadList(True);
    end,
    procedure(AMessage: string; AStatus: Integer)
    begin
      if AStatus = C_HTTP_UNAUTHORIZED then
        HandleFailure(AMessage, AStatus, nil)
      else
        ShowRecordError(AMessage);
    end);
end;


{ İkon arama (masaüstü TfrmIconPicker): kayıt formundaki ikon alanından açılır }

procedure TfrmMobileMain.EditorPickIcon(AFieldIndex: Integer; ACurrent: Integer);
begin
  EnsureIconPack;
  FIconField   := AFieldIndex;
  FIconCurrent := ACurrent;
  tmrIconSearch.Enabled := False;
  edtIconSearch.Text    := '';
  FillIcons;
  Navigate(tabIcon, False);
end;

// Liste, arama metnine uyan ilk C_ICON_LIST_MAX ikonla doldurulur (her ikon bir bitmap; hepsi birden yüklenmez).
// Arama boşken en üstte "ikon yok" satırı durur; seçili ikon başka renkte değil, ayrıntı satırında işaretlenir.
procedure TfrmMobileMain.FillIcons;
var
  LBitmap: TBitmap;
  LIconID: Integer;
  LIDs: TArray<Integer>;
  LItem: TListViewItem;
  LTotal: Integer;
begin
  LIDs := FIcons.Filter(edtIconSearch.Text, C_ICON_LIST_MAX, LTotal);
  // İkon listesi: solda ikon (40 px), yanında adı, altında numarası (ilk dolarken ayarlanır, bkz. ApplyTheme).
  if lvIcons.ItemAppearance.ItemHeight <> C_ICON_ROW_HEIGHT then
  begin
    lvIcons.ItemAppearance.ItemHeight := C_ICON_ROW_HEIGHT;
    lvIcons.ItemAppearanceObjects.ItemObjects.Image.Width  := C_ICON_LIST_SIZE;
    lvIcons.ItemAppearanceObjects.ItemObjects.Image.Height := C_ICON_LIST_SIZE;
  end;
  lvIcons.BeginUpdate;
  try
    lvIcons.Items.Clear;
    FIconBitmaps.Clear;
    if edtIconSearch.Text.Trim = '' then
    begin
      LItem := lvIcons.Items.Add;
      LItem.Text   := UiText(C_TEXT_NO_ICON);
      LItem.Detail := UiText(C_TEXT_NO_ICON_HINT);
      LItem.Tag    := C_NO_ICON;
    end;
    for LIconID in LIDs do
    begin
      LItem := lvIcons.Items.Add;
      LItem.Text := FIcons.TitleOf(LIconID);
      if LIconID = FIconCurrent then
        LItem.Detail := Format('%d · selected', [LIconID])
      else
        LItem.Detail := IntToStr(LIconID);
      LItem.Tag := LIconID;
      // Liste öğesi bitmap'i sahiplenmeyebilir; bitmap'ler FIconBitmaps'te yaşar, yeniden doldurulunca silinir.
      LBitmap := TBitmap.Create;
      FIconBitmaps.Add(LBitmap);
      if TMobileFieldEditors.LoadPng(LBitmap, FIcons.PngBytes(LIconID)) then
        LItem.Bitmap := LBitmap;
    end;
  finally
    lvIcons.EndUpdate;
  end;
  if not FIcons.Loaded then
    lblIconInfo.Text := C_ICON_INFO_NONE
  else if LTotal > Length(LIDs) then
    lblIconInfo.Text := Format(C_ICON_INFO_SOME, [Length(LIDs), LTotal])
  else
    lblIconInfo.Text := Format(C_ICON_INFO_ALL, [LTotal]);
end;

procedure TfrmMobileMain.edtIconSearchChangeTracking(Sender: TObject);
begin
  tmrIconSearch.Enabled := False;
  tmrIconSearch.Enabled := True;
end;

procedure TfrmMobileMain.tmrIconSearchTimer(Sender: TObject);
begin
  tmrIconSearch.Enabled := False;
  FillIcons;
end;

procedure TfrmMobileMain.lvIconsItemClick(const Sender: TObject; const AItem: TListViewItem);
begin
  if AItem = nil then
    Exit;
  FEditors.SetIconValue(FIconField, AItem.Tag);
  tmrIconSearch.Enabled := False;
  Navigate(tabRecord, True);
end;

end.
