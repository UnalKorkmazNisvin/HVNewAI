unit fMain;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Imaging.pngimage,
  Vcl.Buttons,
  Vcl.Menus,
  Vcl.Grids,
  uApiClient,
  Vcl.WinXCtrls,
  Vcl.TitleBarCtrls,
  uLocalizer,
  uEntityDefs,
  uNavPane,
  uSystemCatalog,
  uFontIconPage,
  uAiAssistantPage,
  uRealtimeClient,
  fEntityEdit,
  fModuleMain;

type
  /// Ana form: solda gezinme, sağda sayfa içeriği. "Oturum" sayfası API uçlarını denemek içindir.
  TfrmMain = class(TForm)
    pnlNav: TPanel;
    imgBrand: TImage;
    lblBrand: TLabel;
    btnLogout: TButton;
    pnlBody: TPanel;
    pnlHome: TPanel;
    lblWelcome: TLabel;
    lblUserDetails: TLabel;
    pnlSession: TPanel;
    lblTokenInfo: TLabel;
    btnMe: TButton;
    btnRefresh: TButton;
    btnHealth: TButton;
    btnLogoutAll: TButton;
    aiBusy: TActivityIndicator;
    memLog: TMemo;
    pnlIcons: TPanel;
    edtIconSearch: TEdit;
    lblIconInfo: TLabel;
    lblIconSelected: TLabel;
    grdIcons: TDrawGrid;
    tmrSession: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure btnNavHomeClick(Sender: TObject);
    procedure btnNavSessionClick(Sender: TObject);
    procedure btnLogoutClick(Sender: TObject);
    procedure btnMeClick(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnHealthClick(Sender: TObject);
    procedure btnLogoutAllClick(Sender: TObject);
    procedure tmrSessionTimer(Sender: TObject);
    procedure btnNavIconsClick(Sender: TObject);
    procedure edtIconSearchChange(Sender: TObject);
    procedure pnlIconsResize(Sender: TObject);
    procedure grdIconsDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure grdIconsSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
  strict private
    FBusy: Boolean;
    FClient: THVApiClient;
    FIconIndexes: TArray<Integer>;
    /// Yan menü (WinUI NavigationView görünümü); çalışma anında pnlNav içine oluşturulur.
    FNav: TNavPane;
    /// Yan menüde seçili sayfanın Tag değeri; sayfa açmayan öğelerden sonra seçim buna döner.
    FNavPage: Integer;
    /// İçerik alanına gömülü modül ana formu (Definitions altındaki gruplar); açık değilse nil.
    FModule: TfrmModuleMain;
    /// Açık modülün yol metnindeki ilk basamak: ana modülün adı; ana modülü yoksa ürün adı.
    FModuleRoot: string;
    /// Üst şerit (menü düğmesi, yol, arama) ve içerik çerçevesi; çalışma anında oluşturulur.
    FHeader: TNavHeader;
    FFrame: TNavContentFrame;
    /// Özel başlık çubuğunun paneli; üst şerit (FHeader) bunun içindedir. Özel başlık kullanılmıyorsa nil.
    FTitleBar: TTitleBarPanel;
    /// Oturum açan kullanıcının ikonu (TIconLibrary sırası); profil okunamadıysa 0.
    FUserIconID: Integer;
    /// Yan menünün geniş hâldeki genişliği (daraltılıp açılırken geri yüklenir).
    FNavWidth: Integer;
    /// Simge yazı tipi sayfası (Other operations > Font icons); ilk açılışta oluşturulur.
    FFontIcons: TFontIconPage;
    /// Yapay zekâ asistanı sayfası (yan menüde Assistant); ilk açılışta oluşturulur, oturum kapanınca ya da
    /// dil değişince serbest bırakılır (önceki kullanıcının soruları ekranda kalmasın).
    FAssistant: TAiAssistantPage;
    /// Anlık bildirim aboneliği (TRealtimeClient) ve başlık çubuğundaki göstergeler: mesajlarda ekran başına
    /// okunmamış sayıları (1 Chat, 2 Channels, 3 Announcements), zilde okunmamış bildirim sayısı (View 4).
    /// Sayılar olaydan kısa süre sonra toplu okunur.
    FRealtimeHandle: Integer;
    FUnread: array[1..3] of Integer;
    FNotifyUnread: Integer;
    FUnreadBusy: Boolean;
    FUnreadPending: Boolean;
    FUnreadTimer: TTimer;
    procedure BadgeClick(Sender: TObject; ABadge: TNavHeaderBadge);
    function CanUseMessaging: Boolean;
    function CanUseNotifications: Boolean;
    procedure LoadUnread;
    procedure OpenFormInModule(AFormID: Integer);
    procedure ShowCommandPalette;
    procedure OpenMessaging;
    procedure UpdateBadges;
    procedure RealtimeEvent(const AEvent: TRealtimeEvent);
    procedure RequestUnread;
    procedure StartRealtime;
    procedure StopRealtime;
    procedure UnreadLoaded(const AJson: string; const AError: string);
    procedure UnreadTimer(Sender: TObject);
    procedure ShowFontIcons;
    procedure ShowAssistant;
    procedure AddNavModules;
    function FormItem(const AForm: TSystemRow): TModuleItem;
    procedure LoadCatalog;
    function ModuleEnabled(AModuleID: Integer): Boolean;
    function ModuleFormID(AModuleID: Integer): Integer;
    function ModuleItems(AModuleID: Integer): TArray<TModuleItem>;
    procedure OpenModule(AModuleID: Integer; const ATitle: string; AStartFormID: Integer = 0);
    procedure BuildNav;
    procedure BuildShell;
    procedure BuildTitleBar;
    procedure FormResize(Sender: TObject);
    procedure HeaderUserClick(Sender: TObject);
    procedure LayoutHeader;
    procedure LoadUserProfile;
    procedure ReloadLanguage;
    procedure ShowHeaderUser;
    procedure CloseModule;
    function CanLeaveModule: Boolean;
    procedure ModuleTitleChange(Sender: TObject);
    procedure RequestExit;
    procedure HeaderMenuClick(Sender: TObject);
    procedure HeaderSearch(Sender: TObject);
    procedure NavRestore(Sender: TObject);
    procedure SetNavCompact(ACompact: Boolean);
    procedure NavSelect(Sender: TObject; AIndex: Integer; ATag: Integer);
    procedure ActionFinished(const ATitle: string; const AOutput: string; const AError: string);
    procedure AppendLog(const AText: string);
    procedure ApplyIconFilter;
    procedure ApplyUserLanguage;
    procedure LoadLabelSets;
    procedure LoadUserGrants;
    procedure LoadScreenDefs;
    procedure EnsureIconsLoaded;
    procedure UpdateIconGrid;
    procedure RunAction(const ATitle: string; const AAction: TFunc<string>);
    procedure SetBusy(ABusy: Boolean);
    procedure ShowLoginAgain;
    procedure ShowPage(APage: TPanel; const ATitle: string);
    procedure ShowSession;
  end;

var
  // VCL ana formu Application.CreateForm ile bu değişkene atanır (framework gereği).
  frmMain: TfrmMain;

implementation

{$R *.dfm}

uses
  System.Threading,
  System.Math,
  Winapi.Windows,
  Vcl.Graphics,
  Vcl.Themes,
  System.JSON,
  System.Generics.Collections,
  Winapi.Messages,
  uCaptionIds,
  uCaptionSync,
  uJsonHelper,
  uUserGrants,
  uLabelSets,
  uEntityLookups,
  uFormPages,
  uScreenDefs,
  uClientLog,
  uLanguageTexts,
  uNotificationSettings,
  uShortcuts,
  fCommandPalette,
  fSystemEdit,
  fCommonEdit,
  fGeographicEdit,
  fFinancialEdit,
  fCompanyEdit,
  fCompaniaEdit,
  fOperatorEdit,
  fHotelEdit,
  fRoomEdit,
  fExcursionEdit,
  fContactEdit,
  fTaskEdit,
  fEventEdit,
  fNoteEdit,
  fListEdit,
  fPersonEdit,
  fOperationEdit,
  fVehicleEdit,
  fRegionEdit,
  fFlightEdit,
  fParameterEdit,
  fSubRegionEdit,
  fAirportRegionEdit,
  fRouteRegionEdit,
  fRouteSubRegionEdit,
  fRouteHotelEdit,
  fDefaultEdit,
  fRouteSettings,
  fRouteTree,
  fRegionCombinations,
  fTourDetails,
  fTourPrices,
  fTicketSales,
  fTicketBooklets,
  fTransferMonitor,
  fTransferPlanning,
  fTransferPlans,
  fPickUpTimes,
  fGuideHotels,
  fSalesParameters,
  fCocktails,
  fHotelFactsheets,
  fBookings,
  fContractReportCenter,
  fContracts,
  fEdfControl,
  fUserEdit,
  fEntityFormEdit,
  fScreenDefEdit,
  fScreenLookupEdit,
  fFormEdit,
  uIconLibrary,
  uAppContext,
  uAppTheme,
  fLogin,
  fMessage,
  fUserProfile;

const
  // True: üst şerit pencerenin başlık çubuğuna yerleşir (CustomTitleBar). Sorun çıkarsa False yapılır;
  // şerit o zaman normal Windows başlığının altında durur.
  C_USE_CUSTOM_TITLE_BAR = True;
  C_MESSAGE_CONFIRM_EXIT = 21067;  // programdan çıkış onayı
  C_CONFIRM_FOCUS_NO     = 2;      // onay sorularında odak No düğmesinde açılır

procedure TfrmMain.FormCreate(Sender: TObject);
begin
  TAppTheme.ApplyTo(Self);
  FClient := TAppContext.Client;
  ApplyUserLanguage;
  LoadUserGrants;
  LoadScreenDefs;
  LoadLabelSets;
  LoadUserProfile;
  BuildNav;
  lblUserDetails.Font.Color := C_COLOR_TEXT_SECONDARY;
  lblTokenInfo.Font.Color   := C_COLOR_TEXT_SECONDARY;
  lblIconInfo.Font.Color    := C_COLOR_TEXT_SECONDARY;
  ShowSession;
  ShowPage(pnlHome, TLocalizer.Text('Main.PageHome', 'Home'));
  StartRealtime;
  // Ortak kısayollar (İ8): Ctrl+F gömülü bir liste dışındayken üst şeritteki aramaya gider; Ctrl+K komut paleti.
  TShortcuts.Install;
  TShortcuts.Bind(Self, scSearch, FHeader.SearchEdit);
  TShortcuts.OnPalette := ShowCommandPalette;
end;

// Ctrl+K: kullanıcının açabildiği formlar listelenir; seçilen form kendi modülünde açılır.
procedure TfrmMain.ShowCommandPalette;
var
  LFormID: Integer;
begin
  if FBusy or ((FModule <> nil) and FModule.Busy) then
    Exit;
  if TfrmCommandPalette.Execute(LFormID) then
    OpenFormInModule(LFormID);
end;

// Oturum açan kullanıcının diline geçer: caption seti sunucudan (ya da yerel kopyadan) yüklenir,
// ardından formdaki bileşenler çevrilir. Set alınamazsa uygulama İngilizce ve gömülü sözlükle çalışır.
procedure TfrmMain.ApplyUserLanguage;
var
  LSummary: string;
begin
  TLocalizer.SetLanguage(FClient.Session.LanguageCode);
  try
    LSummary := TCaptionSync.Run(FClient, TLocalizer.Language);
  except
    on E: Exception do
      LSummary := 'Captions could not be loaded: ' + E.Message;
  end;
  // Form ve rapor başlıkları ([system].[System]); alınamazsa formlar DFM'deki başlıklarıyla açılır.
  try
    TLocalizer.LoadFormSet(FClient.GetForms(TLocalizer.Language));
    LSummary := LSummary + sLineBreak + Format('Forms: %d title(s)', [TLocalizer.FormCount]);
  except
    on E: Exception do
    begin
      TLocalizer.ClearFormSet;
      LSummary := LSummary + sLineBreak + 'Form titles could not be loaded: ' + E.Message;
    end;
  end;
  TLocalizer.Apply(Self);
  AppendLog(LSummary);
end;

// Oturum açan kullanıcının yetkilerini yükler. Yüklenemezse liste boş kalır: FormID tanımlı
// formlarda hiçbir işleme izin verilmez (yetkisiz açık kalmaktansa kapalı kalması tercih edilir).
// Seçim listelerini (label set'leri) kullanıcının diliyle yükler; programın her yerinden
// TLabelSets ile okunur. Yüklenemezse listeler boş kalır (açılır listeler boş görünür).
procedure TfrmMain.LoadLabelSets;
begin
  try
    AppendLog(TLabelSets.Load(FClient, TLocalizer.Language));
  except
    on E: Exception do
    begin
      TLabelSets.Clear;
      AppendLog('Label sets could not be loaded: ' + E.Message);
    end;
  end;
end;

// Ekran tanımları (menüdeki formun açtığı ekran, liste sütunları, arama bağlantıları) sunucudadır
// ([system].[Screen*]). Kullanıcıya göre değişmez; yüklenemezse eldekiler kalır, hiç yüklenmediyse formlar
// "henüz hazır değil" bilgisiyle açılır.
procedure TfrmMain.LoadScreenDefs;
var
  LError: string;
begin
  LError := '';
  try
    AppendLog(TScreenDefs.Load(FClient));
    if TScreenDefs.DefCount = 0 then
      LError := 'The server returned no screen definitions (GET v1/meta/screens).';
  except
    on E: Exception do
      LError := 'Screen definitions could not be loaded (GET v1/meta/screens): ' + E.Message;
  end;
  if LError = '' then
    Exit;
  AppendLog(LError);
  TClientLog.Error(LError);
  // Tanımlar olmadan ekranlar "henüz hazır değil" diye açılır; nedeni kullanıcı doğrudan görsün.
  TfrmMessage.Execute(0, 1, LError);
end;

procedure TfrmMain.LoadUserGrants;
begin
  try
    TUserGrants.LoadFromJson(FClient.GetGrants);
    AppendLog(Format('Grants: %d form(s)', [TUserGrants.Count]));
  except
    on E: Exception do
    begin
      TUserGrants.Clear;
      AppendLog('Grants could not be loaded: ' + E.Message);
    end;
  end;
end;

procedure TfrmMain.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Arka plandaki istek sonucu forma döneceği için istek sürerken form kapatılmaz.
  CanClose := not FBusy and ((FModule = nil) or not FModule.Busy);
  // Program hangi yoldan kapatılırsa kapatılsın (Exit, başlıktaki X, Alt+F4) aynı onay sorulur.
  if CanClose then
    CanClose := TfrmMessage.Confirm(C_MESSAGE_CONFIRM_EXIT, C_CONFIRM_FOCUS_NO,
      TLocalizer.Message(C_MESSAGE_CONFIRM_EXIT, 'Do you want to exit the program?'));
  if CanClose then
    CanClose := CanLeaveModule;
  // Çıkış onaylandı: gömülü modül ve anlık bağlantı burada kapatılır. Bırakılırsa modül formu birimler
  // kapanırken (Application ile) serbest kalır ve yıkıcısı kapanmış birimlere (TRealtimeClient) erişir.
  if CanClose then
  begin
    CloseModule;
    StopRealtime;
  end;
end;

// Gömülü modül formunu kapatır. Çağıran, modül sunucudan yanıt beklemiyorken çağırır (FModule.Busy).
procedure TfrmMain.CloseModule;
begin
  FreeAndNil(FModule);
end;

// Açık modülde kaydedilmemiş değişiklik varsa onay ister. Yalnızca modülden gerçekten çıkılacakken sorulur:
// onay verilince değişiklikler bırakılmış sayılır.
function TfrmMain.CanLeaveModule: Boolean;
begin
  Result := (FModule = nil) or FModule.CanLeave;
end;

// Modülde sayfa değişti: üst şeritteki yol güncellenir. Önceki sayfada yazılan arama temizlenir; aramanın
// genişlettiği yan menü yeniden daralır.
procedure TfrmMain.ModuleTitleChange(Sender: TObject);
begin
  if FModule = nil then
    Exit;
  FHeader.SetPath([FModuleRoot] + FModule.PagePath);
  if FHeader.SearchText <> '' then
  begin
    FHeader.ClearSearch;
    SetNavCompact(True);
  end;
end;

// APage = nil: sayfa panellerinin hepsi gizlenir (içerik alanı gömülü modüle kalır).
procedure TfrmMain.ShowPage(APage: TPanel; const ATitle: string);
begin
  CloseModule;
  pnlHome.Visible      := APage = pnlHome;
  pnlSession.Visible   := APage = pnlSession;
  pnlIcons.Visible     := APage = pnlIcons;
  if FFontIcons <> nil then
    FFontIcons.Visible := APage = FFontIcons;
  if FAssistant <> nil then
    FAssistant.Visible := APage = FAssistant;
  if FHeader <> nil then
    FHeader.SetPath([Caption, ATitle]);
end;

// Simge yazı tipindeki simgeleri kodlarıyla gösteren sayfa: menü öğelerine simge seçmek içindir.
procedure TfrmMain.ShowFontIcons;
begin
  if FFontIcons = nil then
  begin
    FFontIcons        := TFontIconPage.Create(Self);
    FFontIcons.Parent := FFrame;
    FFontIcons.Align  := alClient;
    TNavPane.ColorPanel(FFontIcons, C_NAV_COLOR_CONTENT);
  end;
  ShowPage(FFontIcons, TLocalizer.Text('Main.PageFontIcons', 'Font icons'));
end;

// Yapay zekâ asistanı: genel soru kutusu. Sayfa bir kez oluşturulur; başka sayfaya geçilince gizlenir,
// bekleyen yanıt gelirse ekranda görünür.
procedure TfrmMain.ShowAssistant;
begin
  if FAssistant = nil then
  begin
    FAssistant        := TAiAssistantPage.Create(Self);
    FAssistant.Parent := FFrame;
    FAssistant.Align  := alClient;
    TNavPane.ColorPanel(FAssistant, C_NAV_COLOR_CONTENT);
  end;
  ShowPage(FAssistant, TLocalizer.Text('Main.PageAssistant', 'Assistant'));
  FAssistant.FocusQuestion;
end;

procedure TfrmMain.ShowSession;
var
  LSession: TApiSession;
begin
  LSession               := FClient.Session;
  lblWelcome.Caption     := Format(TLocalizer.Text('Main.Welcome', 'Welcome, %s'), [LSession.FullName]);
  lblUserDetails.Caption := Format(TLocalizer.Text('Main.UserDetails', 'User name: %s' + sLineBreak + 'User ID: %d' + sLineBreak +
    'User type: %d' + sLineBreak + 'Level: %d' + sLineBreak + 'Language: %s' + sLineBreak + 'Server: %s' +
    sLineBreak + 'Terminal: %s'),
    [LSession.LoginName, LSession.UsersID, LSession.UserType, LSession.LevelID,
    LSession.LanguageCode, FClient.BaseUrl, FClient.TerminalName]);
  ShowHeaderUser;
  tmrSessionTimer(nil);
end;

procedure TfrmMain.tmrSessionTimer(Sender: TObject);
var
  LSeconds: Int64;
begin
  if not FClient.Session.IsAuthenticated then
  begin
    lblTokenInfo.Caption := TLocalizer.Text('Main.NoSession', 'No session');
    Exit;
  end;
  LSeconds := Round((FClient.Session.ExpiresAt - Now) * SecsPerDay);
  if LSeconds > 0 then
    lblTokenInfo.Caption := Format(
      TLocalizer.Text('Main.TokenExpires', 'Access token expires in %d s (%s). It is renewed automatically on the next request.'),
      [LSeconds, FormatDateTime('hh:nn:ss', FClient.Session.ExpiresAt)])
  else
    lblTokenInfo.Caption :=
      TLocalizer.Text('Main.TokenExpired', 'Access token has expired. It is renewed automatically on the next request.');
end;

procedure TfrmMain.AppendLog(const AText: string);
begin
  memLog.Lines.Add(FormatDateTime('hh:nn:ss', Now) + '  ' + AText);
end;

procedure TfrmMain.SetBusy(ABusy: Boolean);
begin
  FBusy                := ABusy;
  btnMe.Enabled        := not ABusy;
  btnRefresh.Enabled   := not ABusy;
  btnHealth.Enabled    := not ABusy;
  btnLogoutAll.Enabled := not ABusy;
  btnLogout.Enabled    := not ABusy;
  aiBusy.Animate       := ABusy;
  aiBusy.Visible       := ABusy;
end;

// AAction arka planda çalışır ve arayüze dokunmaz; sonucu ana thread'de ActionFinished gösterir.
procedure TfrmMain.RunAction(const ATitle: string; const AAction: TFunc<string>);
begin
  if FBusy then
    Exit;
  SetBusy(True);
  TTask.Run(
    procedure
    var
      LError: string;
      LOutput: string;
    begin
      LError  := '';
      LOutput := '';
      try
        LOutput := AAction();
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          ActionFinished(ATitle, LOutput, LError);
        end);
    end);
end;

procedure TfrmMain.ActionFinished(const ATitle: string; const AOutput: string; const AError: string);
begin
  SetBusy(False);
  if AError <> '' then
    AppendLog(Format(TLocalizer.Text('Main.ActionFailed', '%s failed: %s'), [ATitle, AError]))
  else
    AppendLog(Format(TLocalizer.Text('Main.ActionSucceeded', '%s succeeded'), [ATitle]) + sLineBreak + AOutput);
  if FClient.Session.IsAuthenticated then
    ShowSession
  else
    ShowLoginAgain;
end;

procedure TfrmMain.ShowLoginAgain;
begin
  // Önceki kullanıcının anlık bağlantısı kapanır; gösterge gizlenir.
  StopRealtime;
  Hide;
  // Giriş formu her zaman ana dilde (İngilizce) açılır.
  TLocalizer.SetLanguage('');
  // Önceki kullanıcının asistan geçmişi ekranda kalmasın.
  FreeAndNil(FAssistant);
  // Önceki kullanıcının yetkileri bellekte kalmasın.
  TUserGrants.Clear;
  TLabelSets.Clear;
  // Dil adları kullanıcının dilinde saklanır; yeni kullanıcı için yeniden okunur.
  TActiveLanguages.Clear;
  // Seçme listeleri kullanıcının dilinde ve yetkisiyle okunur.
  TEntityLookups.Clear;
  if not TfrmLogin.Execute(FClient) then
  begin
    Application.Terminate;
    Exit;
  end;
  memLog.Clear;
  ApplyUserLanguage;
  LoadUserGrants;
  LoadScreenDefs;
  LoadLabelSets;
  LoadUserProfile;
  ShowSession;
  ShowPage(pnlHome, TLocalizer.Text('Main.PageHome', 'Home'));
  // Menü yeni kullanıcının diliyle yeniden kurulur; Definitions kapalı, Home seçili başlar.
  BuildNav;
  Show;
  StartRealtime;
end;

const
  C_ICON_CELL_WIDTH = 112;
  C_ICON_DRAW_SIZE  = 48;
  C_ICON_TOP_MARGIN = 8;
  C_ICON_TEXT_TOP   = 62;

procedure TfrmMain.btnNavIconsClick(Sender: TObject);
begin
  ShowPage(pnlIcons, TLocalizer.Text('Main.PageIcons', 'Icons'));
  EnsureIconsLoaded;
end;

// İkon paketi ilk kez bu sayfa açıldığında yüklenir; süre bilgi satırında gösterilir.
procedure TfrmMain.EnsureIconsLoaded;
begin
  if TIconLibrary.IsLoaded then
    Exit;
  Screen.Cursor := crHourGlass;
  try
    try
      TIconLibrary.Load;
    except
      on E: Exception do
        lblIconInfo.Caption := Format(TLocalizer.Text('Main.IconPackFailed', 'Icon pack could not be loaded: %s'), [E.Message]);
    end;
  finally
    Screen.Cursor := crDefault;
  end;
  ApplyIconFilter;
end;

procedure TfrmMain.ApplyIconFilter;
var
  LCount: Integer;
  LFilter: string;
  LIndex: Integer;
begin
  if not TIconLibrary.IsLoaded then
    Exit;
  LFilter := LowerCase(Trim(edtIconSearch.Text));
  LCount  := 0;
  SetLength(FIconIndexes, TIconLibrary.Count);
  for LIndex := 0 to TIconLibrary.Count - 1 do
  begin
    if (LFilter = '') or LowerCase(TIconLibrary.NameOf(LIndex)).Contains(LFilter) then
    begin
      FIconIndexes[LCount] := LIndex;
      Inc(LCount);
    end;
  end;
  SetLength(FIconIndexes, LCount);
  lblIconInfo.Caption := Format(
    TLocalizer.Text('Main.IconInfo', '%d / %d icons  |  pack inside exe: %d KB (unpacked %d KB)  |  load time: %d ms'),
    [LCount, TIconLibrary.Count, TIconLibrary.PackBytes div 1024, TIconLibrary.RawBytes div 1024,
    TIconLibrary.LoadMs]);
  lblIconSelected.Caption := '';
  UpdateIconGrid;
end;

procedure TfrmMain.UpdateIconGrid;
var
  LCols: Integer;
begin
  if not TIconLibrary.IsLoaded then
    Exit;
  LCols             := Max(1, grdIcons.ClientWidth div C_ICON_CELL_WIDTH);
  grdIcons.ColCount := LCols;
  grdIcons.RowCount := Max(1, (Length(FIconIndexes) + LCols - 1) div LCols);
  grdIcons.Invalidate;
end;

procedure TfrmMain.edtIconSearchChange(Sender: TObject);
begin
  ApplyIconFilter;
end;

procedure TfrmMain.pnlIconsResize(Sender: TObject);
begin
  UpdateIconGrid;
end;

// Yalnızca görünen hücreler çizilir; ikon SVG'den doğrudan hedef boyutta üretilir.
procedure TfrmMain.grdIconsDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
var
  LIconLeft: Integer;
  LIconRect: TRect;
  LName: string;
  LPosition: Integer;
  LTextRect: TRect;
begin
  LPosition := ARow * grdIcons.ColCount + ACol;
  if not TIconLibrary.IsLoaded or (LPosition >= Length(FIconIndexes)) then
    Exit;
  LIconLeft := ARect.Left + (ARect.Width - C_ICON_DRAW_SIZE) div 2;
  LIconRect := TRect.Create(LIconLeft, ARect.Top + C_ICON_TOP_MARGIN, LIconLeft + C_ICON_DRAW_SIZE,
    ARect.Top + C_ICON_TOP_MARGIN + C_ICON_DRAW_SIZE);
  TIconLibrary.Collection.Draw(grdIcons.Canvas, LIconRect, FIconIndexes[LPosition], True);
  LName     := TIconLibrary.NameOf(FIconIndexes[LPosition]);
  LTextRect := TRect.Create(ARect.Left + 2, ARect.Top + C_ICON_TEXT_TOP, ARect.Right - 2, ARect.Bottom - 2);
  grdIcons.Canvas.Brush.Style := bsClear;
  grdIcons.Canvas.Font.Color  := StyleServices.GetSystemColor(clWindowText);
  DrawText(grdIcons.Canvas.Handle, PChar(LName), Length(LName), LTextRect,
    DT_CENTER or DT_WORDBREAK or DT_END_ELLIPSIS or DT_NOPREFIX);
end;

procedure TfrmMain.grdIconsSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
var
  LPosition: Integer;
begin
  LPosition := ARow * grdIcons.ColCount + ACol;
  CanSelect := LPosition < Length(FIconIndexes);
  if CanSelect then
    lblIconSelected.Caption := Format(TLocalizer.Text('Main.IconSelected', 'Selected: %s  (index: %d)'),
      [TIconLibrary.NameOf(FIconIndexes[LPosition]), FIconIndexes[LPosition]]);
end;

const
  C_ENTITY_GRANTS = 'usersgrants'; // profil ve kullanıcı yetkileri
  C_ENTITY_CAPTIONS = 'captions';  // Library: caption ve mesaj listeleri (kendi ekranı var)
  C_ENTITY_CHANNELS = 'channels';  // Workspace > Messaging: sohbet ekranı (TfrmChat, kendi ekranı var)
  C_ENTITY_NOTIFICATIONS = 'notifications';  // Workspace > Notifications (TfrmNotifications, kendi ekranı var)
  C_ENTITY_NOTIFY_SETTINGS = 'notificationsettings';  // Notification Settings (TfrmNotificationSettings)
  C_ENTITY_MAPPS_HOTEL = 'mappshotel';  // Hotels > Hotel Mappings (TfrmMappingMatrix, kendi ekranı var)
  C_ENTITY_MAPPS_ROOM  = 'mappsroom';   // Hotels > Room Mappings (TfrmMappingMatrix)
  C_ENTITY_MAPPS_BOARD = 'mappsboard';  // Hotels > Code Mappings (TfrmMappingMatrix)
  C_ENTITY_UNREAD   = 'unread';    // sunucu: [workspace].[GetUnreadSummary]
  C_UNREAD_DELAY_MS = 800;         // olaydan sonra okunmamış sayılarının okunması (toplu)
  // Mesajlaşma ekranlarının formları (Chat, Channels, Announcements) ve genel satırı (Messaging)
  C_MESSAGING_FORMS: array[1..3] of Integer = (10221, 10222, 11242);
  C_FORM_MESSAGING  = 10228;
  // Bildirim ekranı (Notifications) ve GetUnreadSummary içindeki satırı
  C_FORM_NOTIFICATIONS = 10211;
  C_VIEW_NOTIFICATIONS = 4;

  // Yan menü öğelerinin Tag değerleri. Modül öğesinin Tag değeri modül numarasıdır ([system].[System]
  // SystemID; kullanıcı kararı 02.12.2026). Numaralar C_NAV_TAG_MODULE_MIN değerinden büyüktür; altındaki
  // değerler sabit öğelerindir.
  C_NAV_TAG_HOME        = 1;
  C_NAV_TAG_SESSION     = 2;
  C_NAV_TAG_ICONS       = 3;
  C_NAV_TAG_FONT_ICONS  = 4;
  C_NAV_TAG_SECTION     = 5;   // "Other operations" ana öğesi: açılıp kapanır, sayfa açmaz
  C_NAV_TAG_ASSISTANT   = 6;
  C_GLYPH_ASSISTANT     = #$E99A;  // Segoe "Robot"
  C_NAV_TAG_SIGN_OUT    = 9;
  C_NAV_TAG_EXIT        = 10;
  C_NAV_TAG_MODULE_MIN  = 100;
  C_NAV_TOP             = 60;  // marka satırının altı (96 DPI)

  C_CAP_OTHER_OPERATIONS = 15360;  // Other Transactions / Diğer İşlemler
  C_BASE_PPI            = 96;
  C_CAPTION_BUTTONS_WIDTH = 140;  // sistem düğmelerinin yaklaşık genişliği (96 DPI)

// Tablonun giriş formu. Giriş formu henüz yazılmamış tablolar için nil döner ve menüye alınmaz.
function EditClassOf(const AEntity: string): TfrmEntityEditClass;
begin
  if SameText(AEntity, 'system') then
    Result := TfrmSystemEdit
  else if SameText(AEntity, 'commons') then
    Result := TfrmCommonEdit
  else if SameText(AEntity, 'geographics') then
    Result := TfrmGeographicEdit
  else if SameText(AEntity, 'financials') then
    Result := TfrmFinancialEdit
  else if SameText(AEntity, 'users') then
    Result := TfrmUserEdit
  else if SameText(AEntity, 'company') then
    Result := TfrmCompanyEdit
  else if SameText(AEntity, 'compania') then
    Result := TfrmCompaniaEdit
  else if SameText(AEntity, 'operators') then
    Result := TfrmOperatorEdit
  else if SameText(AEntity, 'hotels') then
    Result := TfrmHotelEdit
  else if SameText(AEntity, 'rooms') then
    Result := TfrmRoomEdit
  else if SameText(AEntity, 'excursions') then
    Result := TfrmExcursionEdit
  else if SameText(AEntity, 'contacts') then
    Result := TfrmContactEdit
  else if SameText(AEntity, 'tasks') then
    Result := TfrmTaskEdit
  else if SameText(AEntity, 'events') then
    Result := TfrmEventEdit
  else if SameText(AEntity, 'notes') then
    Result := TfrmNoteEdit
  else if SameText(AEntity, 'lists') then
    Result := TfrmListEdit
  else if SameText(AEntity, 'persons') then
    Result := TfrmPersonEdit
  else if SameText(AEntity, 'operations') then
    Result := TfrmOperationEdit
  else if SameText(AEntity, 'vehicles') then
    Result := TfrmVehicleEdit
  else if SameText(AEntity, 'regions') then
    Result := TfrmRegionEdit
  else if SameText(AEntity, 'flights') then
    Result := TfrmFlightEdit
  else if SameText(AEntity, 'parameters') then
    Result := TfrmParameterEdit
  else if SameText(AEntity, 'subregions') then
    Result := TfrmSubRegionEdit
  else if SameText(AEntity, 'airportregions') then
    Result := TfrmAirportRegionEdit
  else if SameText(AEntity, 'routeregions') then
    Result := TfrmRouteRegionEdit
  else if SameText(AEntity, 'routesubregions') then
    Result := TfrmRouteSubRegionEdit
  else if SameText(AEntity, 'routehotels') then
    Result := TfrmRouteHotelEdit
  else if SameText(AEntity, 'defaults') then
    Result := TfrmDefaultEdit
  // Ekran tanımları (System > Screens, Sql\073): yazma yalnızca tam yetkili profile açıktır.
  else if SameText(AEntity, 'screendefs') then
    Result := TfrmScreenDefEdit
  else if SameText(AEntity, 'screenlookups') then
    Result := TfrmScreenLookupEdit
  else
    Result := nil;
end;

// Girişten sonra (ve dil değişince) bir kez okunur, bellekte tutulur (kullanıcı kararı 02.12.2026):
// TSystemCatalog = [system].[System] modül, form ve rapor kayıtları (Type 1012, 1013, 1014).
// Menü ve modüller sunucuya yeniden sormaz. Okunamazsa menü yalnızca sabit öğelerle kurulur.
procedure TfrmMain.LoadCatalog;
begin
  try
    TSystemCatalog.Load(FClient, TLocalizer.Language);
  except
    on E: Exception do
      AppendLog('System catalog could not be loaded: ' + E.Message);
  end;
end;

// Form kaydının modüldeki öğesi (Dashboard kartı). Açılacak ekran form numarasından bulunur (TFormPages);
// [system].[EntityForms] tablosu kullanılmaz. Ekranı olmayan form menüde görünür ama "henüz hazır değil"
// bilgisiyle açılır (Def.Name boş). Def.FormID form kaydının numarasıdır: başlık ve yetki ondandır.
function TfrmMain.FormItem(const AForm: TSystemRow): TModuleItem;
var
  LDef: TEntityDef;
  LKnown: Boolean;
  LPage: TFormPage;
begin
  Result.Def       := Default(TEntityDef);
  Result.EditClass := nil;
  Result.Group     := '';
  if TFormPages.TryFind(AForm.SystemID, LPage) then
  begin
    // Kendi ekranı olanlar genel liste yerine o ekranda açılır: yetkiler (usersgrants ->
    // TfrmPermissions) ve caption / mesaj listeleri (captions -> TfrmCaptionList).
    if SameText(LPage.Entity, C_ENTITY_GRANTS) or SameText(LPage.Entity, C_ENTITY_CAPTIONS) or
      SameText(LPage.Entity, C_ENTITY_CHANNELS) or SameText(LPage.Entity, C_ENTITY_NOTIFICATIONS) or
      SameText(LPage.Entity, C_ENTITY_NOTIFY_SETTINGS) or SameText(LPage.Entity, C_ENTITY_MAPPS_HOTEL) or
      SameText(LPage.Entity, C_ENTITY_MAPPS_ROOM) or SameText(LPage.Entity, C_ENTITY_MAPPS_BOARD) or
      TfrmRouteSettings.Supports(LPage.Entity, LPage.RecordType) or
      TfrmRouteTree.Supports(LPage.Entity, LPage.RecordType) or TfrmRegionCombinations.Supports(LPage.Entity) or
      TfrmTourDetails.Supports(LPage.Entity) or TfrmTourPrices.Supports(LPage.Entity) or
      TfrmTicketSales.Supports(LPage.Entity) or TfrmTicketBooklets.Supports(LPage.Entity) or
      TfrmTransferPlans.Supports(LPage.Entity) or TfrmTransferMonitor.Supports(LPage.Entity) or
      TfrmTransferPlanning.Supports(LPage.Entity) or TfrmPickUpTimes.Supports(LPage.Entity) or
      TfrmGuideHotels.Supports(LPage.Entity) or TfrmSalesParameters.Supports(LPage.Entity) or
      TfrmCocktails.Supports(LPage.Entity) or TfrmHotelFactsheets.Supports(LPage.Entity) or
      TfrmContracts.Supports(LPage.Entity) or TfrmContractReportCenter.Supports(LPage.Entity) or
      TfrmEdfControl.Supports(LPage.Entity) or TfrmBookings.Supports(LPage.Entity) then
    begin
      LDef             := Default(TEntityDef);
      LDef.Name        := LPage.Entity;
      LDef.HasSubTypes := True;
      LKnown           := True;
    end
    else
      LKnown := (EditClassOf(LPage.Entity) <> nil) and TEntityDefs.TryTableDef(LPage.Entity, LDef);
    if LKnown then
    begin
      LDef.FormID    := AForm.SystemID;
      LDef.Title     := AForm.Name;
      LDef.TypeValue := LPage.RecordType;
      TEntityDefs.ApplyTypeRules(LDef);
      Result.Def       := LDef;
      Result.EditClass := EditClassOf(LPage.Entity);
      // Form kayıtları (System > Forms) ekranın bütün tanımını da düzenleyen kendi formunda açılır (Sql\075).
      if SameText(LPage.Entity, 'system') and (LPage.RecordType = C_SYSTEM_TYPE_FORMS) then
        Result.EditClass := TfrmFormEdit;
    end;
  end;
  Result.Def.FormID := AForm.SystemID;
  Result.Def.Title  := AForm.Name;
  Result.NameEN     := AForm.NameEN;
end;

// Bir modülün formları: modüle bağlı aktif form kayıtları (Type 1013, Module = AModuleID), standart sırayla.
// Order = 0 olan ve ardından Order > 0 kayıt gelen form başlıktır; yalnızca kendisi de bir ekran açıyorsa
// (ör. Tour Operators -> operators) eklenir. Diğer formlar sayfadır. Başlığın adı, sonraki başlığa kadar gelen
// formların grubudur (TModuleItem.Group); altı boş Order = 0 kaydı kendi başına sayfadır ve önceki grubu kapatır.
function TfrmMain.ModuleItems(AModuleID: Integer): TArray<TModuleItem>;
var
  LForms: TArray<TSystemRow>;
  LGroup: string;
  LIndex: Integer;
  LIsHeader: Boolean;
  LItem: TModuleItem;
  LPage: TFormPage;
begin
  Result := nil;
  LGroup := '';
  LForms := TSystemCatalog.Rows(C_SYSTEM_TYPE_FORMS, AModuleID);
  for LIndex := 0 to High(LForms) do
  begin
    LIsHeader := (LForms[LIndex].Order = 0) and (LIndex < High(LForms)) and (LForms[LIndex + 1].Order > 0);
    if LIsHeader then
      LGroup := LForms[LIndex].Name
    else if LForms[LIndex].Order = 0 then
      LGroup := '';
    if not LIsHeader or TFormPages.TryFind(LForms[LIndex].SystemID, LPage) then
    begin
      LItem       := FormItem(LForms[LIndex]);
      LItem.Group := LGroup;
      Result      := Result + [LItem];
    end;
  end;
end;

// Modül menüde her zaman görünür; kullanıcının modüldeki hiçbir formu açma yetkisi yoksa öğesi tıklanamaz
// (gizlenmez - kullanıcı kararı 02.12.2026). Yetkiler formlar içindir: modülün aktif formlarından biri
// açılabiliyorsa modül açılır. Formu tanımlanmamış modül açık kalır (boş açılır).
function TfrmMain.ModuleEnabled(AModuleID: Integer): Boolean;
var
  LForm: TSystemRow;
  LForms: TArray<TSystemRow>;
begin
  LForms := TSystemCatalog.Rows(C_SYSTEM_TYPE_FORMS, AModuleID);
  Result := Length(LForms) = 0;
  for LForm in LForms do
    Result := Result or TUserGrants.CanOpen(LForm.SystemID);
end;

// Modülün ana formu: modüle bağlı (Module = AModuleID) ve Order = 0 olan form kaydı (kullanıcı kararı
// 02.12.2026). Birden çok varsa standart sıradaki ilki alınır; hiç yoksa 0 döner.
function TfrmMain.ModuleFormID(AModuleID: Integer): Integer;
var
  LForm: TSystemRow;
begin
  Result := 0;
  for LForm in TSystemCatalog.Rows(C_SYSTEM_TYPE_FORMS, AModuleID) do
  begin
    if (LForm.Order = 0) and (Result = 0) then
      Result := LForm.SystemID;
  end;
end;

// Ana modül: Module alanı kendi numarası (ya da boş) olan kayıt (ör. Definitions; Order = 0).
function IsMainModule(const ARow: TSystemRow): Boolean;
begin
  Result := (ARow.ModuleID = 0) or (ARow.ModuleID = ARow.SystemID);
end;

// Alt modül: Module alanı ana modülün numarası olan başka bir kayıt (ör. Definitions > Hotels).
function IsSubModuleOf(const ARow: TSystemRow; AMainID: Integer): Boolean;
begin
  Result := (ARow.ModuleID = AMainID) and (ARow.SystemID <> AMainID);
end;

// Yan menünün modülleri bellekteki modül kayıtlarıdır (TSystemCatalog: Type 1012, ürün HappyVerse for
// Travel, yalnızca aktif olanlar; standart sıra). Ana modül açılıp kapanan öğedir, alt modülleri hemen
// altına eklenir; alt modülü olmayan ana modül doğrudan sayfa açar. Öğenin Tag değeri modül numarasıdır.
procedure TfrmMain.AddNavModules;
var
  LChild: TSystemRow;
  LHasChild: Boolean;
  LItem: Integer;
  LParent: Integer;
  LRow: TSystemRow;
  LRows: TArray<TSystemRow>;
begin
  LRows := TSystemCatalog.Rows(C_SYSTEM_TYPE_MODULES);
  for LRow in LRows do
  begin
    if IsMainModule(LRow) then
    begin
      LHasChild := False;
      for LChild in LRows do
        LHasChild := LHasChild or IsSubModuleOf(LChild, LRow.SystemID);
      if LHasChild then
      begin
        LParent := FNav.AddItem(LRow.Name, TSystemCatalog.Glyph(LRow.SystemID, C_GLYPH_LIST), LRow.SystemID,
          C_NAV_NO_ITEM, True);
        for LChild in LRows do
        begin
          if IsSubModuleOf(LChild, LRow.SystemID) then
          begin
            LItem := FNav.AddItem(LChild.Name, TSystemCatalog.Glyph(LChild.SystemID, C_GLYPH_PAGE),
              LChild.SystemID, LParent);
            FNav.SetItemEnabled(LItem, ModuleEnabled(LChild.SystemID));
          end;
        end;
      end
      else
      begin
        LItem := FNav.AddItem(LRow.Name, TSystemCatalog.Glyph(LRow.SystemID, C_GLYPH_PAGE), LRow.SystemID);
        FNav.SetItemEnabled(LItem, ModuleEnabled(LRow.SystemID));
      end;
    end;
  end;
end;

// Yan menüyü kurar. İlk çağrıda TNavPane oluşturulur; sonraki çağrılarda (yeniden giriş) öğeler
// kullanıcının diliyle yeniden eklenir.
procedure TfrmMain.BuildNav;
var
  LOther: Integer;
  LTop: Integer;
begin
  if FNav = nil then
  begin
    LTop := MulDiv(C_NAV_TOP, CurrentPPI, C_BASE_PPI);
    // Panelin zemini VCL stilinden değil menü renginden boyanır.
    pnlNav.StyleElements    := pnlNav.StyleElements - [seClient];
    pnlNav.ParentBackground := False;
    pnlNav.Color            := C_NAV_COLOR_PANE;
    // Oturumu kapatma artık menünün altındaki öğedir.
    btnLogout.Visible := False;
    FNav        := TNavPane.Create(Self);
    FNav.Parent := pnlNav;
    FNav.SetBounds(0, LTop, pnlNav.ClientWidth, pnlNav.ClientHeight - LTop);
    FNav.Anchors  := [akLeft, akTop, akRight, akBottom];
    FNav.OnSelect  := NavSelect;
    FNav.OnRestore := NavRestore;
    BuildShell;
  end;
  FHeader.SearchHint := TLocalizer.Text('Main.Search', 'Search');
  FHeader.ClearSearch;
  FNav.Clear;
  // Modül, form ve rapor kayıtları her kurulumda (giriş, yeniden giriş, dil değişimi) bir kez okunur.
  LoadCatalog;
  AddNavModules;
  // Yapay zekâ asistanı: modüllerin altında, her kullanıcıya açık (veri yetkisini sunucu denetler).
  FNav.AddItem(TLocalizer.Text('Main.PageAssistant', 'Assistant'), C_GLYPH_ASSISTANT, C_NAV_TAG_ASSISTANT);
  // Modül olmayan sayfalar (Home, Session, Icons) modüllerin altında, "Other operations" ana öğesindedir.
  LOther := FNav.AddItem(TLocalizer.Caption(C_CAP_OTHER_OPERATIONS, 'Other operations'), C_GLYPH_ALL_APPS,
    C_NAV_TAG_SECTION, C_NAV_NO_ITEM, True);
  FNav.AddItem(TLocalizer.Text('Main.PageHome', 'Home'), C_GLYPH_HOME, C_NAV_TAG_HOME, LOther);
  FNav.AddItem(TLocalizer.Text('Main.PageSession', 'Session'), C_GLYPH_CONTACT, C_NAV_TAG_SESSION, LOther);
  FNav.AddItem(TLocalizer.Text('Main.PageIcons', 'Icons'), C_GLYPH_PICTURE, C_NAV_TAG_ICONS, LOther);
  FNav.AddItem(TLocalizer.Text('Main.PageFontIcons', 'Font icons'), C_GLYPH_FONT, C_NAV_TAG_FONT_ICONS, LOther);
  // Alta sabit öğeler: sonra eklenen daha altta durur (Sign out, altında Exit).
  FNav.AddItem(TLocalizer.Caption(C_CAP_SIGN_OUT, TLocalizer.Text('Main.ActionSignOut', 'Sign out')),
    C_GLYPH_SIGN_OUT, C_NAV_TAG_SIGN_OUT, C_NAV_NO_ITEM, False, True);
  FNav.AddItem(TLocalizer.Caption(C_CAP_EXIT, 'Exit'), C_GLYPH_POWER, C_NAV_TAG_EXIT, C_NAV_NO_ITEM, False, True);
  FNavPage := C_NAV_TAG_HOME;
  FNav.SelectTag(FNavPage);
end;

// Üst şerit pencerenin başlık çubuğuna yerleştirilir (Windows 11 uygulamalarındaki gibi): VCL'in özel
// başlık çubuğu (CustomTitleBar + TTitleBarPanel). Küçültme / büyütme / kapatma düğmeleri sistemindir;
// şerit onların soluna kadar uzanır. Özel başlık desteklenmiyorsa şerit normal başlığın altında durur.
procedure TfrmMain.BuildTitleBar;
begin
  if C_USE_CUSTOM_TITLE_BAR and CustomTitleBar.Supported then
  begin
    FTitleBar        := TTitleBarPanel.Create(Self);
    FTitleBar.Parent := Self;
    CustomTitleBar.Control                 := FTitleBar;
    CustomTitleBar.SystemHeight            := False;
    CustomTitleBar.Height                  := MulDiv(C_NAV_HEADER_HEIGHT, CurrentPPI, C_BASE_PPI);
    CustomTitleBar.ShowCaption             := False;
    CustomTitleBar.ShowIcon                := False;
    CustomTitleBar.SystemColors            := False;
    CustomTitleBar.BackgroundColor         := C_NAV_COLOR_PANE;
    CustomTitleBar.InactiveBackgroundColor := C_NAV_COLOR_PANE;
    CustomTitleBar.ForegroundColor         := C_NAV_COLOR_TEXT;
    CustomTitleBar.InactiveForegroundColor := C_NAV_COLOR_SUBTLE;
    CustomTitleBar.Enabled                 := True;
    // VCL paneli ilk çiziminde ve pencere durumu değişince kendisi yerleştirir (UpdateAlign); o ana
    // kadar panel küçüktür. Şerit bu yüzden panelin soluna yaslanır (yüksekliği paneli izler) ve
    // genişliği panelden değil formdan hesaplanır.
    FHeader.Parent       := FTitleBar;
    FHeader.Align        := alLeft;
    FHeader.TitleBarMode := True;
    OnResize             := FormResize;
    OnShow               := FormResize;
    LayoutHeader;
  end
  else
  begin
    FHeader.Parent := Self;
    FHeader.Height := MulDiv(C_NAV_HEADER_HEIGHT, CurrentPPI, C_BASE_PPI);
    FHeader.Align  := alTop;
  end;
end;

// Üst şerit başlık çubuğunda sistem düğmelerinin (küçült / büyüt / kapat) soluna kadar yer kaplar.
procedure TfrmMain.LayoutHeader;
var
  LRight: Integer;
begin
  if (FHeader = nil) or (FTitleBar = nil) then
    Exit;
  LRight := CustomTitleBar.CaptionButtonsRect.Left;
  // Düğmelerin yeri henüz bilinmiyorsa (pencere oluşurken) yaklaşık genişlik bırakılır.
  if (LRight <= 0) or (LRight > ClientWidth) then
    LRight := ClientWidth - MulDiv(C_CAPTION_BUTTONS_WIDTH, CurrentPPI, C_BASE_PPI);
  FHeader.Width := Max(0, LRight);
end;

procedure TfrmMain.FormResize(Sender: TObject);
begin
  LayoutHeader;
end;

// Oturum açan kullanıcının profilinden ikonunu okur (üst şeritte adının yanında gösterilir).
// Okunamazsa kullanıcı ikonsuz (kişi simgesiyle) gösterilir.
procedure TfrmMain.LoadUserProfile;
begin
  FUserIconID := 0;
  try
    FUserIconID := TUserProfileData.Load(FClient).IconID;
    if FUserIconID > 0 then
      TIconLibrary.Load;
  except
    on E: Exception do
      AppendLog('User profile could not be loaded: ' + E.Message);
  end;
end;

procedure TfrmMain.ShowHeaderUser;
begin
  if FHeader <> nil then
    FHeader.SetUser(FClient.Session.FullName, FUserIconID,
      TLocalizer.Caption(C_CAP_MY_PROFILE, TLocalizer.Text('Main.UserProfile', 'My profile')));
end;

// Kullanıcı dilini değiştirdi: caption seti, form başlıkları ve seçim listeleri yeni dille yüklenir,
// menü yeniden kurulur. Açık modül kapatılır (ekranları eski dilde kalmasın).
procedure TfrmMain.ReloadLanguage;
begin
  CloseModule;
  // Asistan sayfasının metinleri yeni dille kurulsun diye sayfa yeniden oluşturulur.
  FreeAndNil(FAssistant);
  TActiveLanguages.Clear;
  TEntityLookups.Clear;
  ApplyUserLanguage;
  LoadLabelSets;
  BuildNav;
  ShowSession;
  ShowPage(pnlHome, TLocalizer.Text('Main.PageHome', 'Home'));
end;

// Üst şeritte kullanıcı alanına tıklandı: kullanıcının kendi profil formu açılır.
procedure TfrmMain.HeaderUserClick(Sender: TObject);
var
  LResult: TUserProfileResult;
begin
  if FBusy or ((FModule <> nil) and FModule.Busy) then
    Exit;
  LResult := TfrmUserProfile.Execute(FClient);
  if LResult.Saved then
    FUserIconID := LResult.IconID;
  if LResult.PasswordChanged then
    // Parola değişince sunucu tüm oturumları kapatır: yerel oturum da kapatılır ve giriş formu açılır.
    btnLogoutClick(nil)
  else if LResult.LanguageChanged then
    ReloadLanguage
  else if LResult.Saved then
    ShowHeaderUser;
end;

// Üst şerit ve içerik çerçevesi (bir kez kurulur). Sayfa panelleri çerçevenin içine alınır.
procedure TfrmMain.BuildShell;
var
  LPanel: TPanel;
  LPanels: TArray<TPanel>;
begin
  FNavWidth := pnlNav.Width;
  FHeader             := TNavHeader.Create(Self);
  FHeader.OnMenuClick := HeaderMenuClick;
  FHeader.OnSearch    := HeaderSearch;
  FHeader.OnUserClick := HeaderUserClick;
  FHeader.OnBadgeClick := BadgeClick;
  BuildTitleBar;
  FFrame        := TNavContentFrame.Create(Self);
  FFrame.Parent := pnlBody;
  FFrame.Align  := alClient;
  TNavPane.ColorPanel(pnlBody, C_NAV_COLOR_PANE);
  LPanels := TArray<TPanel>.Create(pnlHome, pnlSession, pnlIcons);
  for LPanel in LPanels do
  begin
    LPanel.Parent := FFrame;
    TNavPane.ColorPanel(LPanel, C_NAV_COLOR_CONTENT);
  end;
end;

// Yan menüyü daraltır (yalnızca simgeler) ya da genişletir.
procedure TfrmMain.SetNavCompact(ACompact: Boolean);
begin
  FNav.Compact     := ACompact;
  lblBrand.Visible := not ACompact;
  if ACompact then
    pnlNav.Width := MulDiv(C_NAV_COMPACT_WIDTH, CurrentPPI, C_BASE_PPI)
  else
    pnlNav.Width := FNavWidth;
end;

procedure TfrmMain.HeaderMenuClick(Sender: TObject);
begin
  SetNavCompact(not FNav.Compact);
end;

procedure TfrmMain.NavRestore(Sender: TObject);
begin
  SetNavCompact(False);
end;

// Arama: yan menüde yalnızca başlığı uyan sayfalar ve modüller, açık modülün Dashboard'unda da uyan kartlar kalır.
procedure TfrmMain.HeaderSearch(Sender: TObject);
var
  LText: string;
begin
  LText := Trim(FHeader.SearchText);
  if LText <> '' then
  begin
    if FNav.Compact then
      SetNavCompact(False);
  end;
  FNav.Filter := LText;
  if FModule <> nil then
    FModule.ApplyFilter(LText);
end;

// Programdan çıkış: ana formun kapatılması istenir; onay FormCloseQuery içinde sorulur. Kapatma, yan
// menünün fare olayı bittikten sonra işlensin diye mesajla istenir.
procedure TfrmMain.RequestExit;
begin
  PostMessage(Handle, WM_CLOSE, 0, 0);
end;

procedure TfrmMain.NavSelect(Sender: TObject; AIndex: Integer; ATag: Integer);
begin
  // Programdan çıkışta (Exit) onay FormCloseQuery içinde sorulur.
  if (FModule <> nil) and (FModule.Busy or ((ATag <> C_NAV_TAG_EXIT) and not FModule.CanLeave)) then
  begin
    // Açık modül sunucudan yanıt bekliyor ya da kaydedilmemiş kayıttan çıkılmadı: seçim eski yerinde kalır.
    FNav.SelectTag(FNavPage);
    Exit;
  end;
  if ATag >= C_NAV_TAG_MODULE_MIN then
  begin
    // Modülün ana formu içerik alanına gömülür. Seçimle birlikte yan menü daralır.
    FNavPage := ATag;
    SetNavCompact(True);
    OpenModule(ATag, FNav.ItemCaption(AIndex));
  end
  else if ATag = C_NAV_TAG_SIGN_OUT then
  begin
    FNav.SelectTag(FNavPage);
    if not FBusy then
      btnLogoutClick(nil);
  end
  else if ATag = C_NAV_TAG_EXIT then
  begin
    FNav.SelectTag(FNavPage);
    RequestExit;
  end
  else
  begin
    FNavPage := ATag;
    SetNavCompact(True);
    case ATag of
      C_NAV_TAG_HOME:     btnNavHomeClick(nil);
      C_NAV_TAG_SESSION:  btnNavSessionClick(nil);
      C_NAV_TAG_ICONS:    btnNavIconsClick(nil);
      C_NAV_TAG_FONT_ICONS: ShowFontIcons;
      C_NAV_TAG_ASSISTANT:  ShowAssistant;
    end;
  end;
end;

// Modülün ana formunu (dashboard + formlar) ana formun içerik alanında açar. Modülün Monitor / Dashboard formu varsa
// doğrudan o gösterilir; AStartFormID > 0 ise o form (TSystemCatalog.StartForm).
// AModuleID: seçilen menü öğesinin Tag değeri = modül numarası. Modülün kartları bellekteki form
// kayıtlarından kurulur (sunucuya sorulmaz). Formu tanımlanmamış modül de açılır (boş dashboard).
procedure TfrmMain.OpenModule(AModuleID: Integer; const ATitle: string; AStartFormID: Integer);
begin
  ShowPage(nil, ATitle);
  FModuleRoot := TSystemCatalog.MainModuleName(TSystemCatalog.Rows(C_SYSTEM_TYPE_MODULES), AModuleID);
  if FModuleRoot = '' then
    FModuleRoot := Caption;
  FModule := TfrmModuleMain.CreateEmbedded(FFrame, AModuleID, ATitle, ModuleItems(AModuleID), AStartFormID);
  // Tag = FormID: açılan ana form, modülün Order = 0 form kaydıdır.
  FModule.Tag := ModuleFormID(AModuleID);
  FModule.OnTitleChange := ModuleTitleChange;
  // İlk sayfa olay bağlanmadan açıldı; yol metni burada yazılır.
  ModuleTitleChange(FModule);
end;

{ Mesajlaşma: anlık bağlantı ve başlık çubuğundaki gösterge }

// Mesajlaşma ekranlarından en az biri açılabiliyorsa gösterge ve anlık bağlantı kullanılır.
function TfrmMain.CanUseMessaging: Boolean;
var
  LFormID: Integer;
begin
  Result := False;
  for LFormID in C_MESSAGING_FORMS do
    Result := Result or TUserGrants.CanOpen(LFormID);
end;

function TfrmMain.CanUseNotifications: Boolean;
begin
  Result := TUserGrants.CanOpen(C_FORM_NOTIFICATIONS);
end;

// Girişten sonra: WebSocket bağlantısı kurulur (adres REST adresinden türer) ve sayılar okunur. Mesajlaşma
// ya da bildirim ekranı açılabilen kullanıcıda çalışır; göstergeler yetkiye göre görünür.
procedure TfrmMain.StartRealtime;
var
  LSelf: TfrmMain;
begin
  if not (CanUseMessaging or CanUseNotifications) then
    Exit;
  if FUnreadTimer = nil then
  begin
    FUnreadTimer          := TTimer.Create(Self);
    FUnreadTimer.Enabled  := False;
    FUnreadTimer.Interval := C_UNREAD_DELAY_MS;
    FUnreadTimer.OnTimer  := UnreadTimer;
  end;
  if FRealtimeHandle = 0 then
  begin
    LSelf := Self;
    FRealtimeHandle := TRealtimeClient.Subscribe(
      procedure(const AEvent: TRealtimeEvent)
      begin
        LSelf.RealtimeEvent(AEvent);
      end);
  end;
  UpdateBadges;
  if TAppContext.Settings.RealtimeEnabled then
    TRealtimeClient.Start(FClient, FClient.BaseUrl)
  else
    TRealtimeClient.Stop;
  RequestUnread;
end;

procedure TfrmMain.StopRealtime;
begin
  TRealtimeClient.Stop;
  if FRealtimeHandle > 0 then
    TRealtimeClient.Unsubscribe(FRealtimeHandle);
  FRealtimeHandle := 0;
  if FUnreadTimer <> nil then
    FUnreadTimer.Enabled := False;
  FillChar(FUnread, SizeOf(FUnread), 0);
  FNotifyUnread := 0;
  // Oturum kapanıyor: sonraki kullanıcının ayarları yeniden okunur.
  TNotificationSettings.Clear;
  if FHeader <> nil then
  begin
    FHeader.SetBadge(hbMessages, False, 0, '');
    FHeader.SetBadge(hbNotifications, False, 0, '');
  end;
end;

// Başlık çubuğundaki göstergeler: mesaj (üç ekranın toplamı) ve zil (okunmamış bildirimler).
procedure TfrmMain.UpdateBadges;
var
  LTotal: Integer;
  LView: Integer;
begin
  LTotal := 0;
  for LView := Low(FUnread) to High(FUnread) do
    LTotal := LTotal + FUnread[LView];
  FHeader.SetBadge(hbMessages, CanUseMessaging, LTotal, TLocalizer.FormTitle(C_FORM_MESSAGING, 'Messaging'));
  FHeader.SetBadge(hbNotifications, CanUseNotifications, FNotifyUnread,
    TLocalizer.FormTitle(C_FORM_NOTIFICATIONS, 'Notifications'));
end;

// Her olay (yeni mesaj, kanal değişikliği, yeniden bağlanma, okuma) sayıların yeniden okunmasını ister.
procedure TfrmMain.RealtimeEvent(const AEvent: TRealtimeEvent);
begin
  RequestUnread;
end;

// Arka arkaya gelen olaylar tek okumada birleşir.
procedure TfrmMain.RequestUnread;
begin
  if FUnreadTimer = nil then
    Exit;
  FUnreadTimer.Enabled := False;
  FUnreadTimer.Enabled := True;
end;

procedure TfrmMain.UnreadTimer(Sender: TObject);
begin
  FUnreadTimer.Enabled := False;
  LoadUnread;
end;

procedure TfrmMain.LoadUnread;
var
  LClient: THVApiClient;
  LSelf: TfrmMain;
begin
  if FUnreadBusy then
  begin
    FUnreadPending := True;
    Exit;
  end;
  if not FClient.Session.IsAuthenticated then
    Exit;
  FUnreadBusy := True;
  LClient     := FClient;
  LSelf       := Self;
  TTask.Run(
    procedure
    var
      LError: string;
      LJson: string;
    begin
      LError := '';
      LJson  := '';
      try
        LJson := LClient.EntityList(C_ENTITY_UNREAD, '{}');
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          LSelf.UnreadLoaded(LJson, LError);
        end);
    end);
end;

procedure TfrmMain.UnreadLoaded(const AJson: string; const AError: string);
var
  LIndex: Integer;
  LItems: TJSONValue;
  LJson: TJSONValue;
  LRow: TJSONObject;
  LView: Integer;
begin
  FUnreadBusy := False;
  if AError <> '' then
    AppendLog('Unread messages could not be loaded: ' + AError)
  else if FRealtimeHandle > 0 then
  begin
    FillChar(FUnread, SizeOf(FUnread), 0);
    FNotifyUnread := 0;
    LJson := TJSONObject.ParseJSONValue(AJson);
    try
      LItems := nil;
      if LJson is TJSONObject then
        LItems := TJsonHelper.Find(TJSONObject(LJson), 'items');
      if LItems is TJSONArray then
      begin
        for LIndex := 0 to TJSONArray(LItems).Count - 1 do
        begin
          if TJSONArray(LItems).Items[LIndex] is TJSONObject then
          begin
            LRow  := TJSONObject(TJSONArray(LItems).Items[LIndex]);
            LView := TJsonHelper.Int(LRow, 'View');
            if (LView >= Low(FUnread)) and (LView <= High(FUnread)) then
              FUnread[LView] := TJsonHelper.Int(LRow, 'UnreadCount')
            else if LView = C_VIEW_NOTIFICATIONS then
              FNotifyUnread := TJsonHelper.Int(LRow, 'UnreadCount');
          end;
        end;
      end;
    finally
      LJson.Free;
    end;
    UpdateBadges;
  end;
  if FUnreadPending then
  begin
    FUnreadPending := False;
    LoadUnread;
  end;
end;

procedure TfrmMain.BadgeClick(Sender: TObject; ABadge: TNavHeaderBadge);
begin
  if ABadge = hbNotifications then
    OpenFormInModule(C_FORM_NOTIFICATIONS)
  else
    OpenMessaging;
end;

// Göstergeye tıklandı: okunmamış mesajı olan ilk ekran (yoksa açılabilen ilk ekran) Workspace > Messaging
// modülünde açılır. Modül formun kaydındaki modüldür (TSystemCatalog).
procedure TfrmMain.OpenMessaging;
var
  LFormID: Integer;
  LView: Integer;
begin
  // Önce okunmamış mesajı olan ilk ekran, yoksa açılabilen ilk ekran (Chat, Channels, Announcements sırası).
  LFormID := 0;
  for LView := Low(C_MESSAGING_FORMS) to High(C_MESSAGING_FORMS) do
  begin
    if (LFormID = 0) and (FUnread[LView] > 0) and TUserGrants.CanOpen(C_MESSAGING_FORMS[LView]) then
      LFormID := C_MESSAGING_FORMS[LView];
  end;
  for LView := Low(C_MESSAGING_FORMS) to High(C_MESSAGING_FORMS) do
  begin
    if (LFormID = 0) and TUserGrants.CanOpen(C_MESSAGING_FORMS[LView]) then
      LFormID := C_MESSAGING_FORMS[LView];
  end;
  OpenFormInModule(LFormID);
end;

// Formu kendi modülünde açar (modül formun kaydındaki modüldür, TSystemCatalog). Yetki modülde denetlenir.
procedure TfrmMain.OpenFormInModule(AFormID: Integer);
var
  LModule: TSystemRow;
  LModuleID: Integer;
  LRow: TSystemRow;
begin
  if (AFormID = 0) or FBusy or ((FModule <> nil) and FModule.Busy) then
    Exit;
  LModuleID := 0;
  for LRow in TSystemCatalog.Rows(C_SYSTEM_TYPE_FORMS) do
  begin
    if LRow.SystemID = AFormID then
      LModuleID := LRow.ModuleID;
  end;
  if (LModuleID > 0) and CanLeaveModule then
  begin
    LModule := Default(TSystemRow);
    for LRow in TSystemCatalog.Rows(C_SYSTEM_TYPE_MODULES) do
    begin
      if LRow.SystemID = LModuleID then
        LModule := LRow;
    end;
    FNavPage := LModuleID;
    FNav.SelectTag(LModuleID);
    SetNavCompact(True);
    OpenModule(LModuleID, LModule.Name, AFormID);
  end;
end;

procedure TfrmMain.btnNavHomeClick(Sender: TObject);
begin
  ShowPage(pnlHome, TLocalizer.Text('Main.PageHome', 'Home'));
end;

procedure TfrmMain.btnNavSessionClick(Sender: TObject);
begin
  ShowPage(pnlSession, TLocalizer.Text('Main.PageSession', 'Session'));
end;

procedure TfrmMain.btnLogoutClick(Sender: TObject);
var
  LClient: THVApiClient;
begin
  LClient := FClient;
  RunAction(TLocalizer.Text('Main.ActionSignOut', 'Sign out'),
    function: string
    begin
      LClient.Logout;
      Result := '';
    end);
end;

procedure TfrmMain.btnMeClick(Sender: TObject);
var
  LClient: THVApiClient;
begin
  LClient := FClient;
  RunAction('GET auth/me',
    function: string
    begin
      Result := LClient.Me;
    end);
end;

procedure TfrmMain.btnRefreshClick(Sender: TObject);
var
  LClient: THVApiClient;
begin
  LClient := FClient;
  RunAction('POST auth/refresh',
    function: string
    begin
      LClient.Refresh;
      Result := TLocalizer.Text('Main.TokensRenewed', 'New access and refresh tokens received.');
    end);
end;

procedure TfrmMain.btnHealthClick(Sender: TObject);
var
  LClient: THVApiClient;
begin
  LClient := FClient;
  RunAction('GET health',
    function: string
    begin
      Result := LClient.Health;
    end);
end;

procedure TfrmMain.btnLogoutAllClick(Sender: TObject);
var
  LClient: THVApiClient;
begin
  LClient := FClient;
  RunAction('POST auth/logout-all',
    function: string
    begin
      LClient.LogoutAll;
      Result := '';
    end);
end;

end.
