unit fModuleMain;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  fEntityEdit,
  uEntityDefs,
  uNavPane,
  uRealtimeClient;

type
  /// Modülün yan menüsündeki bir alt kırılım.
  ///   Def.Name       sunucudaki tablo adı ('commons', 'users', 'usersgrants', ...)
  ///   Def.TypeValue  alt tanımın türü (0: tablonun tamamı)
  ///   Def.Title      yan menüde ve sayfa başlığında görünen ad
  ///   EditClass      kayıtların giriş formu; kendi ekranı olanlarda (usersgrants, captions) nil
  ///   Group          yan menüde altında duracağı grup (ör. Commons: Operationals); boşsa doğrudan menüde
  TModuleItem = record
    Def: TEntityDef;
    EditClass: TfrmEntityEditClass;
    Group: string;
  end;

  /// Bir modülün ana formu. Tüm modüller bu düzende açılır (WinUI NavigationView görünümü):
  ///   - solda modülün yan menüsü (TNavPane): en üstte Dashboard, altında modülün alt kırılımları,
  ///   - sağda seçilen sayfa: Dashboard (modülün özeti) ya da alt kırılımın ekranı.
  /// Alt kırılımın ekranı sağ tarafa gömülür: tanım tablolarında ortak liste (TfrmEntityList),
  /// yetkilerde yetki ekranı (TfrmPermissions). Kayıt formları bu ekranlardan açılır.
  /// Dashboard, alt kırılımları kayıt sayılarıyla kart olarak gösterir; karta tıklamak o sayfayı açar.
  /// Form bağımsız açılmaz: ana formun içerik alanına gömülür (CreateEmbedded). Arama metni ana formun
  /// üst şeridinden gelir (ApplyFilter); sayfa değiştikçe OnTitleChange ile yol metni (PageTitle) bildirilir.
  /// Modüle özgü göstergeler ileride Dashboard sayfasına eklenir.
  TfrmModuleMain = class(TForm)
    pnlNav: TPanel;
    lblModule: TLabel;
    pnlBody: TPanel;
    pnlDashboard: TPanel;
    lblDashTitle: TLabel;
    lblDashInfo: TLabel;
    pnlHost: TPanel;
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
  strict private
    FBusy: Boolean;
    FCards: TNavCardView;
    FChild: TForm;
    FCurrent: Integer;
    FFrame: TNavContentFrame;
    FItems: TArray<TModuleItem>;
    /// Yan menüyü daraltan / genişleten düğme (menü simgesi); modül adının solundadır.
    FMenuButton: TLabel;
    FNav: TNavPane;
    /// Yan menünün geniş hâldeki genişliği (daraltılıp açılırken geri yüklenir).
    FNavWidth: Integer;
    FOnTitleChange: TNotifyEvent;
    FPageTitle: string;
    /// Ekranı henüz hazır olmayan form seçildiğinde gösterilen bilgi; ilk gerektiğinde oluşturulur.
    FPlaceholder: TLabel;
    /// Anlık bildirim aboneliği (TRealtimeClient): Dashboard açıkken sayılar yeniden okunur.
    FSubscription: Integer;
    FTitle: string;
    procedure BuildCards;
    procedure BuildNav;
    procedure BuildShell;
    procedure CardClick(Sender: TObject; ATag: Integer);
    function CurrentTag: Integer;
    function IndexOfForm(AFormID: Integer): Integer;
    function ChildBusy: Boolean;
    procedure CountsLoaded(const AJsonByEntity: TArray<string>; const AEntities: TArray<string>;
      const AError: string);
    function ItemGlyph(const AItem: TModuleItem): string;
    procedure LoadCounts;
    procedure NavSelect(Sender: TObject; AIndex: Integer; ATag: Integer);
    procedure RealtimeEvent(const AEvent: TRealtimeEvent);
    procedure SetPageTitle(const APage: string);
    procedure Setup(const ATitle: string; const AItems: TArray<TModuleItem>);
    procedure ShowDashboard;
    procedure ShowItem(AIndex: Integer);
    procedure ShowPlaceholder(AVisible: Boolean);
    procedure BuildMenuButton;
    procedure MenuButtonClick(Sender: TObject);
    procedure NavRestore(Sender: TObject);
    procedure SetNavCompact(ACompact: Boolean);
  public
    /// Modülün ana formunu AParent içine gömer. AItems yan menüdeki alt kırılımlardır (sırasıyla).
    /// Formun sahibi AParent'tır; çağıran, başka sayfaya geçerken formu Free eder (önce Busy'ye bakar).
    class function CreateEmbedded(AParent: TWinControl; const ATitle: string;
      const AItems: TArray<TModuleItem>): TfrmModuleMain; static;
    destructor Destroy; override;
    /// Arama: yan menüde yalnızca başlığı uyan alt kırılımlar kalır; boş metin menüyü eski hâline getirir.
    procedure ApplyFilter(const AText: string);
    /// Sunucudan yanıt bekleniyor; bu sırada form kapatılmamalıdır.
    function Busy: Boolean;
    /// Açık ekrandan ayrılmadan önce sorulur (Busy False iken): kaydedilmemiş değişiklik varsa onay ister.
    function CanLeave: Boolean;
    /// Modüldeki AFormID formunun ekranını açar (ör. başlık çubuğundaki mesaj göstergesi). Form modülde
    /// yoksa, yetki yoksa ya da açık ekran yanıt bekliyorsa bir şey yapmaz.
    procedure OpenForm(AFormID: Integer);
    /// Yol metni: "Modül" ya da "Modül / Sayfa".
    property PageTitle: string read FPageTitle;
    property OnTitleChange: TNotifyEvent read FOnTitleChange write FOnTitleChange;
  end;

implementation

{$R *.dfm}

uses
  System.JSON,
  System.Threading,
  uApiClient,
  uAppContext,
  uAppTheme,
  uJsonHelper,
  uLiveForms,
  uLocalizer,
  uSystemCatalog,
  uUserGrants,
  fCalendar,
  fCaptionList,
  fChat,
  fEntityList,
  fMappingMatrix,
  fNotifications,
  fNotificationSettings,
  fPermissions,
  fRegionCombinations,
  fRouteSettings,
  fRouteTree,
  fTourDetails,
  fPickUpTimes,
  fGuideHotels,
  fSalesParameters,
  fCocktails,
  fHotelFactsheets,
  fContracts,
  fBookings;

const
  C_INDEX_DASHBOARD = -1;
  C_ENTITY_GRANTS   = 'usersgrants';
  C_ENTITY_USERS    = 'users';
  C_ENTITY_CAPTIONS = 'captions';   // Library: Captions (1003), Messages (1005)
  C_ENTITY_CHANNELS = 'channels';   // Workspace > Messaging: Chat (1), Channels (2), Announcements (3)
  C_ENTITY_NOTIFICATIONS = 'notifications';   // Workspace > Notifications
  C_ENTITY_NOTIFY_SETTINGS = 'notificationsettings';   // Notification Settings
  C_ENTITY_EVENTS   = 'events';     // Workspace ajanda ekranları: takvim (TfrmCalendar; liste görünümü içinde)
  C_ENTITY_COUNTS   = 'entitycounts';   // sunucu: tablonun türlere göre aktif kayıt sayıları

  // Yan menü öğesinin ve dashboard kartının Tag değeri form numarasıdır ([system].[System] SystemID =
  // Def.FormID; yetkiler de bu numarayladır - kullanıcı kararı 02.12.2026). 0: Dashboard.
  C_NAV_TAG_DASHBOARD = 0;
  C_NO_ITEM           = -1;
  // Grup öğeleri sayfa açmaz; Tag değerleri hiçbir sayfaya denk gelmez.
  C_NAV_TAG_GROUP   = -1;
  C_BASE_PPI        = 96;
  C_NAV_TOP         = 60;
  C_CARDS_LEFT      = 32;
  C_CARDS_TOP       = 124;
  C_CARDS_MARGIN    = 24;
  C_COUNT_PENDING   = '...';
  // Yan menüyü daraltma düğmesi (96 DPI)
  C_MENU_LEFT       = 8;
  C_MENU_TOP        = 14;
  C_MENU_SIZE       = 32;
  C_MENU_GLYPH_SIZE = 16;
  C_MENU_GAP        = 4;
  C_TITLE_RIGHT     = 16;
  C_COUNT_NONE      = '-';    // ekranı henüz hazır olmayan formun kartı

class function TfrmModuleMain.CreateEmbedded(AParent: TWinControl; const ATitle: string;
  const AItems: TArray<TModuleItem>): TfrmModuleMain;
begin
  Result := TfrmModuleMain.Create(AParent);
  try
    Result.BorderStyle := bsNone;
    Result.Parent      := AParent;
    Result.Align       := alClient;
    Result.Setup(ATitle, AItems);
    Result.Visible := True;
  except
    Result.Free;
    raise;
  end;
end;

// İçerik çerçevesi. Sayfa panelleri çerçevenin içine alınır.
procedure TfrmModuleMain.BuildShell;
begin
  FFrame        := TNavContentFrame.Create(Self);
  FFrame.Parent := pnlBody;
  FFrame.Align  := alClient;
  pnlDashboard.Parent := FFrame;
  pnlHost.Parent      := FFrame;
  TNavPane.ColorPanel(pnlNav, C_NAV_COLOR_PANE);
  TNavPane.ColorPanel(pnlBody, C_NAV_COLOR_PANE);
  TNavPane.ColorPanel(pnlDashboard, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlHost, C_NAV_COLOR_CONTENT);
end;

procedure TfrmModuleMain.ApplyFilter(const AText: string);
begin
  // Arama sonuçları adlarıyla görünsün diye daraltılmış menü genişletilir.
  if (AText <> '') and FNav.Compact then
    SetNavCompact(False);
  FNav.Filter := AText;
end;

// Yan menüyü daraltma düğmesi: modül adının soluna menü simgesi konur, ad sağa kaydırılır.
procedure TfrmModuleMain.BuildMenuButton;
begin
  FNavWidth               := pnlNav.Width;
  FMenuButton             := TLabel.Create(Self);
  FMenuButton.Parent      := pnlNav;
  FMenuButton.AutoSize    := False;
  FMenuButton.SetBounds(MulDiv(C_MENU_LEFT, CurrentPPI, C_BASE_PPI), MulDiv(C_MENU_TOP, CurrentPPI, C_BASE_PPI),
    MulDiv(C_MENU_SIZE, CurrentPPI, C_BASE_PPI), MulDiv(C_MENU_SIZE, CurrentPPI, C_BASE_PPI));
  FMenuButton.Alignment   := taCenter;
  FMenuButton.Layout      := tlCenter;
  FMenuButton.Font.Name   := TNavPane.IconFontName;
  FMenuButton.Font.Height := -MulDiv(C_MENU_GLYPH_SIZE, CurrentPPI, C_BASE_PPI);
  FMenuButton.Font.Color  := C_NAV_COLOR_TEXT;
  FMenuButton.Caption     := C_GLYPH_MENU;
  FMenuButton.Cursor      := crHandPoint;
  FMenuButton.OnClick     := MenuButtonClick;
  lblModule.Left  := FMenuButton.Left + FMenuButton.Width + MulDiv(C_MENU_GAP, CurrentPPI, C_BASE_PPI);
  lblModule.Width := pnlNav.ClientWidth - lblModule.Left - MulDiv(C_TITLE_RIGHT, CurrentPPI, C_BASE_PPI);
end;

procedure TfrmModuleMain.MenuButtonClick(Sender: TObject);
begin
  SetNavCompact(not FNav.Compact);
end;

// Daraltılmış menüde açılır bir gruba tıklandı: menü genişler.
procedure TfrmModuleMain.NavRestore(Sender: TObject);
begin
  SetNavCompact(False);
end;

// Yan menüyü daraltır (yalnızca simgeler) ya da genişletir; ana formdaki menüyle aynı davranış.
procedure TfrmModuleMain.SetNavCompact(ACompact: Boolean);
begin
  FNav.Compact      := ACompact;
  lblModule.Visible := not ACompact;
  if ACompact then
    pnlNav.Width := MulDiv(C_NAV_COMPACT_WIDTH, CurrentPPI, C_BASE_PPI)
  else
    pnlNav.Width := FNavWidth;
end;

function TfrmModuleMain.Busy: Boolean;
begin
  Result := FBusy or ChildBusy;
end;

function TfrmModuleMain.CanLeave: Boolean;
begin
  if FChild is TfrmEntityList then
    Result := TfrmEntityList(FChild).CanLeave
  else
    Result := not (FChild is TfrmHotelFactsheets) or TfrmHotelFactsheets(FChild).ConfirmLeave;
end;

// Yol metnini günceller ve ana forma bildirir. APage boşsa modülün kendisi (Dashboard) gösterilir.
procedure TfrmModuleMain.SetPageTitle(const APage: string);
begin
  if APage = '' then
    FPageTitle := FTitle
  else
    FPageTitle := FTitle + ' / ' + APage;
  if Assigned(FOnTitleChange) then
    FOnTitleChange(Self);
end;

procedure TfrmModuleMain.Setup(const ATitle: string; const AItems: TArray<TModuleItem>);
var
  LSelf: TfrmModuleMain;
begin
  FItems            := AItems;
  FCurrent          := C_INDEX_DASHBOARD;
  FTitle            := ATitle;
  Caption           := ATitle;
  lblModule.Caption := ATitle;
  TAppTheme.ApplyTo(Self);
  BuildShell;
  lblDashTitle.Font.Color := C_NAV_COLOR_TEXT;
  lblDashInfo.Font.Color  := C_NAV_COLOR_SUBTLE;
  lblDashTitle.Caption    := ATitle;
  BuildNav;
  BuildCards;
  LSelf := Self;
  FSubscription := TRealtimeClient.Subscribe(
    procedure(const AEvent: TRealtimeEvent)
    begin
      LSelf.RealtimeEvent(AEvent);
    end);
  ShowDashboard;
  // Tek sayfalı modül (ör. alt türü olmayan tablo) doğrudan o sayfayla açılır.
  if Length(FItems) = 1 then
    ShowItem(0)
  else if Length(FItems) = 0 then
    // Sayfası henüz tanımlanmamış modül boş açılır (kullanıcı kararı 02.12.2026).
    lblDashInfo.Caption := TLocalizer.Text('Module.Empty', 'No forms have been defined for this module yet.');
end;

function TfrmModuleMain.ItemGlyph(const AItem: TModuleItem): string;
begin
  if SameText(AItem.Def.Name, C_ENTITY_GRANTS) then
    Result := C_GLYPH_PERMISSIONS
  else if SameText(AItem.Def.Name, C_ENTITY_USERS) then
    Result := C_GLYPH_PEOPLE
  else if SameText(AItem.Def.Name, C_ENTITY_CAPTIONS) then
    Result := C_GLYPH_FONT
  else if SameText(AItem.Def.Name, C_ENTITY_CHANNELS) then
    Result := C_GLYPH_CHAT
  else if SameText(AItem.Def.Name, C_ENTITY_NOTIFICATIONS) then
    Result := C_GLYPH_BELL
  else if SameText(AItem.Def.Name, C_ENTITY_NOTIFY_SETTINGS) then
    Result := C_GLYPH_SETTINGS
  else
    Result := C_GLYPH_PAGE;
  // Form kaydına simge atanmışsa (TSystemCatalog.Glyph) o kullanılır.
  Result := TSystemCatalog.Glyph(AItem.Def.FormID, Result);
end;

// Yan menü: Dashboard ve alt kırılımlar. Grubu olan kırılımlar, açılıp kapanan grup öğesinin altına
// eklenir (iki basamaklı menü); gruplar ilk kırılımlarının sırasıyla görünür.
procedure TfrmModuleMain.BuildNav;
var
  LGroups: TDictionary<string, Integer>;
  LIndex: Integer;
  LItem: Integer;
  LParent: Integer;
  LTop: Integer;
begin
  LTop        := MulDiv(C_NAV_TOP, CurrentPPI, C_BASE_PPI);
  FNav        := TNavPane.Create(Self);
  FNav.Parent := pnlNav;
  FNav.SetBounds(0, LTop, pnlNav.ClientWidth, pnlNav.ClientHeight - LTop);
  FNav.Anchors  := [akLeft, akTop, akRight, akBottom];
  FNav.OnSelect  := NavSelect;
  FNav.OnRestore := NavRestore;
  BuildMenuButton;
  FNav.AddItem(TLocalizer.Text('Module.Dashboard', 'Dashboard'), C_GLYPH_HOME, 0);
  LGroups := TDictionary<string, Integer>.Create;
  try
    for LIndex := 0 to High(FItems) do
    begin
      LParent := C_NAV_NO_ITEM;
      if FItems[LIndex].Group <> '' then
      begin
        if not LGroups.TryGetValue(LowerCase(FItems[LIndex].Group), LParent) then
        begin
          LParent := FNav.AddItem(FItems[LIndex].Group, C_GLYPH_LIST, C_NAV_TAG_GROUP, C_NAV_NO_ITEM, True);
          LGroups.Add(LowerCase(FItems[LIndex].Group), LParent);
        end;
      end;
      LItem := FNav.AddItem(FItems[LIndex].Def.Title, ItemGlyph(FItems[LIndex]), FItems[LIndex].Def.FormID,
        LParent);
      // Açma yetkisi olmayan form menüde kalır ama tıklanamaz (kullanıcı kararı 02.12.2026).
      FNav.SetItemEnabled(LItem, TUserGrants.CanOpen(FItems[LIndex].Def.FormID));
    end;
  finally
    LGroups.Free;
  end;
end;

// Dashboard kartları: her alt kırılım için başlık ve kayıt sayısı. Kartın Tag değeri FItems sırasıdır.
procedure TfrmModuleMain.BuildCards;
var
  LCards: TArray<TNavCard>;
  LIndex: Integer;
  LLeft: Integer;
  LMargin: Integer;
  LTop: Integer;
begin
  LLeft   := MulDiv(C_CARDS_LEFT, CurrentPPI, C_BASE_PPI);
  LTop    := MulDiv(C_CARDS_TOP, CurrentPPI, C_BASE_PPI);
  LMargin := MulDiv(C_CARDS_MARGIN, CurrentPPI, C_BASE_PPI);
  FCards        := TNavCardView.Create(Self);
  FCards.Parent := pnlDashboard;
  FCards.SetBounds(LLeft, LTop, pnlDashboard.ClientWidth - LLeft - LMargin,
    pnlDashboard.ClientHeight - LTop - LMargin);
  FCards.Anchors     := [akLeft, akTop, akRight, akBottom];
  FCards.OnCardClick := CardClick;
  SetLength(LCards, Length(FItems));
  for LIndex := 0 to High(FItems) do
  begin
    LCards[LIndex].Title := FItems[LIndex].Def.Title;
    if FItems[LIndex].Def.Name = '' then
      LCards[LIndex].Value := C_COUNT_NONE
    else
      LCards[LIndex].Value := C_COUNT_PENDING;
    LCards[LIndex].Glyph := ItemGlyph(FItems[LIndex]);
    LCards[LIndex].Tag   := FItems[LIndex].Def.FormID;
  end;
  FCards.SetCards(LCards);
end;

// Gömülü ekranın sunucudan yanıt beklediği sırada sayfa değiştirilmez ve form kapatılmaz:
// yanıt geldiğinde ekran artık yoksa program hata verir.
function TfrmModuleMain.ChildBusy: Boolean;
begin
  Result := ((FChild is TfrmEntityList) and TfrmEntityList(FChild).Busy) or
    ((FChild is TfrmPermissions) and TfrmPermissions(FChild).Busy) or
    ((FChild is TfrmCaptionList) and TfrmCaptionList(FChild).Busy) or
    ((FChild is TfrmChat) and TfrmChat(FChild).Busy) or
    ((FChild is TfrmNotifications) and TfrmNotifications(FChild).Busy) or
    ((FChild is TfrmNotificationSettings) and TfrmNotificationSettings(FChild).Busy) or
    ((FChild is TfrmMappingMatrix) and TfrmMappingMatrix(FChild).Busy) or
    ((FChild is TfrmRouteSettings) and TfrmRouteSettings(FChild).Busy) or
    ((FChild is TfrmRouteTree) and TfrmRouteTree(FChild).Busy) or
    ((FChild is TfrmRegionCombinations) and TfrmRegionCombinations(FChild).Busy) or
    ((FChild is TfrmTourDetails) and TfrmTourDetails(FChild).Busy) or
    ((FChild is TfrmPickUpTimes) and TfrmPickUpTimes(FChild).Busy) or
    ((FChild is TfrmGuideHotels) and TfrmGuideHotels(FChild).Busy) or
    ((FChild is TfrmSalesParameters) and TfrmSalesParameters(FChild).Busy) or
    ((FChild is TfrmCocktails) and TfrmCocktails(FChild).Busy) or
    ((FChild is TfrmHotelFactsheets) and TfrmHotelFactsheets(FChild).Busy) or
    ((FChild is TfrmContracts) and TfrmContracts(FChild).Busy) or
    ((FChild is TfrmBookings) and TfrmBookings(FChild).Busy) or
    ((FChild is TfrmCalendar) and TfrmCalendar(FChild).Busy);
end;

procedure TfrmModuleMain.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := not Busy;
end;

procedure TfrmModuleMain.NavSelect(Sender: TObject; AIndex: Integer; ATag: Integer);
begin
  if ChildBusy or not CanLeave then
    // Geçiş yapılamadı; seçim eski sayfada kalır.
    FNav.SelectTag(CurrentTag)
  else if ATag = C_NAV_TAG_DASHBOARD then
    ShowDashboard
  else
    ShowItem(IndexOfForm(ATag));
end;

procedure TfrmModuleMain.OpenForm(AFormID: Integer);
begin
  if not ChildBusy and CanLeave then
    ShowItem(IndexOfForm(AFormID));
end;

procedure TfrmModuleMain.CardClick(Sender: TObject; ATag: Integer);
begin
  if not ChildBusy and CanLeave then
    ShowItem(IndexOfForm(ATag));
end;

// Açık sayfanın menüdeki Tag değeri: form numarası; Dashboard açıksa C_NAV_TAG_DASHBOARD.
function TfrmModuleMain.CurrentTag: Integer;
begin
  if (FCurrent >= 0) and (FCurrent <= High(FItems)) then
    Result := FItems[FCurrent].Def.FormID
  else
    Result := C_NAV_TAG_DASHBOARD;
end;

// Form numarasının FItems içindeki sırası; yoksa C_NO_ITEM.
function TfrmModuleMain.IndexOfForm(AFormID: Integer): Integer;
var
  LIndex: Integer;
begin
  Result := C_NO_ITEM;
  for LIndex := High(FItems) downto 0 do
  begin
    if FItems[LIndex].Def.FormID = AFormID then
      Result := LIndex;
  end;
end;

// Dashboard her gösterildiğinde sayılar yeniden okunur (başka ekranda kayıt eklenmiş, atanmış olabilir).
procedure TfrmModuleMain.ShowDashboard;
begin
  FreeAndNil(FChild);
  FCurrent             := C_INDEX_DASHBOARD;
  pnlHost.Visible      := False;
  pnlDashboard.Visible := True;
  FNav.SelectTag(C_NAV_TAG_DASHBOARD);
  SetPageTitle('');
  LoadCounts;
end;

destructor TfrmModuleMain.Destroy;
begin
  if FSubscription > 0 then
    TRealtimeClient.Unsubscribe(FSubscription);
  inherited;
end;

// Anlık olay: başka kullanıcının yaptığı değişiklik (iş ataması, hatırlatma) ya da yeniden bağlanma.
// Dashboard açıksa sayılar yeniden okunur; olay veri taşımaz.
procedure TfrmModuleMain.RealtimeEvent(const AEvent: TRealtimeEvent);
begin
  if (AEvent.Kind in [rekNotification, rekConnected]) and pnlDashboard.Visible then
    LoadCounts;
end;

// Alt kırılımın ekranını sağ tarafa gömer.
procedure TfrmModuleMain.ShowItem(AIndex: Integer);
var
  LItem: TModuleItem;
begin
  if (AIndex < 0) or (AIndex > High(FItems)) then
    Exit;
  // Yetkisiz form karttan ya da tek sayfalı modülün açılışından da açılmaz.
  if not TUserGrants.CanOpen(FItems[AIndex].Def.FormID) then
    Exit;
  LItem := FItems[AIndex];
  FreeAndNil(FChild);
  FCurrent             := AIndex;
  pnlDashboard.Visible := False;
  pnlHost.Visible      := True;
  if SameText(LItem.Def.Name, C_ENTITY_GRANTS) then
    // TypeValue: 1021 profil yetkileri, 1031 kullanıcı yetkileri
    FChild := TfrmPermissions.CreateEmbedded(pnlHost, LItem.Def.TypeValue, LItem.Def.FormID, LItem.Def.Title)
  else if SameText(LItem.Def.Name, C_ENTITY_CAPTIONS) then
    // TypeValue: 1003 caption'lar, 1005 mesajlar
    FChild := TfrmCaptionList.CreateEmbedded(pnlHost, LItem.Def.TypeValue, LItem.Def.FormID, LItem.Def.Title)
  else if SameText(LItem.Def.Name, C_ENTITY_CHANNELS) then
    // TypeValue: 1 Chat, 2 Channels, 3 Announcements
    FChild := TfrmChat.CreateEmbedded(pnlHost, LItem.Def.TypeValue, LItem.Def.FormID, LItem.Def.Title)
  else if SameText(LItem.Def.Name, C_ENTITY_NOTIFICATIONS) then
    FChild := TfrmNotifications.CreateEmbedded(pnlHost, LItem.Def.FormID, LItem.Def.Title)
  else if SameText(LItem.Def.Name, C_ENTITY_NOTIFY_SETTINGS) then
    FChild := TfrmNotificationSettings.CreateEmbedded(pnlHost, LItem.Def.FormID, LItem.Def.Title)
  else if TfrmMappingMatrix.Supports(LItem.Def.Name) then
    // Hotel / Room / Code Mappings: eşleştirme matrisi (mappshotel, mappsroom, mappsboard)
    FChild := TfrmMappingMatrix.CreateEmbedded(pnlHost, LItem.Def.FormID, LItem.Def.Title, LItem.Def.Name)
  else if TfrmRouteSettings.Supports(LItem.Def.Name, LItem.Def.TypeValue) then
    // Havaalanı Bölge Ayarları (routeregions, Type 103): havalimanı > bölge > alt bölge > otel tabloları
    FChild := TfrmRouteSettings.CreateEmbedded(pnlHost, LItem.Def.FormID, LItem.Def.Title, LItem.Def.TypeValue)
  else if TfrmRouteTree.Supports(LItem.Def.Name, LItem.Def.TypeValue) then
    // Rota Ayarları (routeregions, Type 101): güzergah listesi, bölge > alt bölge ağacı, oteller
    FChild := TfrmRouteTree.CreateEmbedded(pnlHost, LItem.Def.FormID, LItem.Def.Title)
  else if TfrmRegionCombinations.Supports(LItem.Def.Name) then
    // Bölge Kombinasyonları (regions): şehir > bölge kombinasyonu > alt bölge kombinasyonu tabloları
    FChild := TfrmRegionCombinations.CreateEmbedded(pnlHost, LItem.Def.FormID, LItem.Def.Title)
  else if TfrmTourDetails.Supports(LItem.Def.Name) then
    // Tur Detayları (excursiondetails): turlar > hizmetler, kategoriler > hizmet kartları tabloları
    FChild := TfrmTourDetails.CreateEmbedded(pnlHost, LItem.Def.FormID, LItem.Def.Title)
  else if TfrmPickUpTimes.Supports(LItem.Def.Name) then
    // Otel Alış Zamanları (pickuptimes): turlar > alt bölgeler > oteller tabloları
    FChild := TfrmPickUpTimes.CreateEmbedded(pnlHost, LItem.Def.FormID, LItem.Def.Title)
  else if TfrmGuideHotels.Supports(LItem.Def.Name) then
    // Rehber Otelleri (guidehotels): rehberler > dönemler (+ operatörler) > oteller tabloları
    FChild := TfrmGuideHotels.CreateEmbedded(pnlHost, LItem.Def.FormID, LItem.Def.Title)
  else if TfrmSalesParameters.Supports(LItem.Def.Name) then
    // Satış Parametreleri (stops): tur x gün satış durdurma tablosu
    FChild := TfrmSalesParameters.CreateEmbedded(pnlHost, LItem.Def.FormID, LItem.Def.Title)
  else if TfrmCocktails.Supports(LItem.Def.Name) then
    // Kokteyl Saatleri (cocktails; 10210 ve 10323): rehber + giriş tarihi, otellerin dil başına buluşma saatleri
    FChild := TfrmCocktails.CreateEmbedded(pnlHost, LItem.Def.FormID, LItem.Def.Title)
  else if TfrmHotelFactsheets.Supports(LItem.Def.Name) then
    // FactSheet (hotelfactsheets; 10190): otelin belgeleri, olanakları ve belgedeki odalar
    FChild := TfrmHotelFactsheets.CreateEmbedded(pnlHost, LItem.Def.FormID, LItem.Def.Title)
  else if TfrmContracts.Supports(LItem.Def.Name) then
    // Otel kontratları (contracts; 10239 Contract Monitor, 10240 Contract Entry, 10242 Contract Periods, 10241 Contract
    // Rooms, 10243 Contract Rates, 10244 Actions, 10245 Special Offers, 10247 Yield): liste ve seçili kontratın
    // bilgileri; tür, açılacak sekmeyi belirler
    FChild := TfrmContracts.CreateEmbedded(pnlHost, LItem.Def.FormID, LItem.Def.TypeValue, LItem.Def.Title)
  else if TfrmBookings.Supports(LItem.Def.Name) then
    // Rezervasyonlar (bookings; 10292 Reservations, 10293 Reservation Monitor, 10294 Reservation Entry)
    FChild := TfrmBookings.CreateEmbedded(pnlHost, LItem.Def.FormID, LItem.Def.TypeValue, LItem.Def.Title)
  else if SameText(LItem.Def.Name, C_ENTITY_EVENTS) and (LItem.EditClass <> nil) then
    // Ajanda: takvim (ay / hafta); genel liste takvimin "List" görünümüdür.
    FChild := TfrmCalendar.CreateEmbedded(pnlHost, LItem.Def, LItem.EditClass)
  else if LItem.EditClass <> nil then
    FChild := TfrmEntityList.CreateEmbedded(pnlHost, LItem.Def, LItem.EditClass);
  ShowPlaceholder(LItem.Def.Name = '');
  FNav.SelectTag(LItem.Def.FormID);
  SetPageTitle(LItem.Def.Title);
end;

// Form kaydı var ama istemcide ekranı henüz yok (Def.Name boş): sayfa alanında bilgi yazısı gösterilir.
procedure TfrmModuleMain.ShowPlaceholder(AVisible: Boolean);
begin
  if AVisible and (FPlaceholder = nil) then
  begin
    FPlaceholder            := TLabel.Create(Self);
    FPlaceholder.Parent     := pnlHost;
    FPlaceholder.Left       := MulDiv(C_CARDS_LEFT, CurrentPPI, C_BASE_PPI);
    FPlaceholder.Top        := MulDiv(C_CARDS_LEFT, CurrentPPI, C_BASE_PPI);
    FPlaceholder.Font.Color := C_NAV_COLOR_SUBTLE;
    FPlaceholder.Caption    := TLocalizer.Text('Module.FormNotReady', 'This form is not available yet.');
  end;
  if FPlaceholder <> nil then
    FPlaceholder.Visible := AVisible;
end;

// Dashboard için kayıt sayıları: modüldeki her tablo için sunucudan türlere göre sayılar alınır.
procedure TfrmModuleMain.LoadCounts;
var
  LClient: THVApiClient;
  LEntities: TArray<string>;
  LItem: TModuleItem;
  LKnown: Boolean;
  LName: string;
  LTicket: Integer;
begin
  // Okuma sürüyorsa yenisi başlatılmaz.
  if FBusy then
    Exit;
  LEntities := nil;
  for LItem in FItems do
  begin
    // Ekranı olmayan formların (Def.Name boş) sayısı sorulmaz.
    LKnown := LItem.Def.Name = '';
    for LName in LEntities do
      LKnown := LKnown or SameText(LName, LItem.Def.Name);
    if not LKnown then
      LEntities := LEntities + [LItem.Def.Name];
  end;
  if Length(LEntities) = 0 then
    Exit;
  LClient := TAppContext.Client;
  FBusy   := True;
  lblDashInfo.Caption := TLocalizer.Text('Module.Loading', 'Loading...');
  LTicket := TLiveForms.Ticket(Self);
  TTask.Run(
    procedure
    var
      LError: string;
      LJson: TArray<string>;
      LTaskIndex: Integer;
    begin
      LError := '';
      SetLength(LJson, Length(LEntities));
      try
        for LTaskIndex := 0 to High(LEntities) do
          LJson[LTaskIndex] := LClient.EntityList(C_ENTITY_COUNTS,
            Format('{"Entity":"%s"}', [LEntities[LTaskIndex]]));
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          // Form yanıt beklenirken serbest kaldıysa sonuç atılır.
          if TLiveForms.IsLive(LTicket) then
            CountsLoaded(LJson, LEntities, LError);
        end);
    end);
end;

procedure TfrmModuleMain.CountsLoaded(const AJsonByEntity: TArray<string>; const AEntities: TArray<string>;
  const AError: string);
var
  LCounts: TDictionary<string, string>;
  LEntityIndex: Integer;
  LIndex: Integer;
  LItems: TJSONValue;
  LJson: TJSONValue;
  LRow: TJSONObject;
  LText: string;
begin
  FBusy := False;
  if AError <> '' then
  begin
    lblDashInfo.Caption := AError;
    Exit;
  end;
  LCounts := TDictionary<string, string>.Create;
  try
    for LEntityIndex := 0 to High(AEntities) do
    begin
      LJson := TJSONObject.ParseJSONValue(AJsonByEntity[LEntityIndex]);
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
              LRow := TJSONObject(TJSONArray(LItems).Items[LIndex]);
              // Anahtar: tablo adı + tür
              LCounts.AddOrSetValue(LowerCase(AEntities[LEntityIndex]) + ':' + TJsonHelper.Str(LRow, 'Type'),
                TJsonHelper.Str(LRow, 'RecordCount'));
            end;
          end;
        end;
      finally
        LJson.Free;
      end;
    end;
    for LIndex := 0 to High(FItems) do
    begin
      if FItems[LIndex].Def.Name = '' then
        LText := C_COUNT_NONE
      else if not LCounts.TryGetValue(LowerCase(FItems[LIndex].Def.Name) + ':' +
        IntToStr(FItems[LIndex].Def.TypeValue), LText) then
        LText := '0';
      FCards.SetValue(LIndex, LText);
    end;
  finally
    LCounts.Free;
  end;
  lblDashInfo.Caption := TLocalizer.Text('Module.DashboardHint',
    'Record counts by definition. Select a card to open it.');
end;

end.
