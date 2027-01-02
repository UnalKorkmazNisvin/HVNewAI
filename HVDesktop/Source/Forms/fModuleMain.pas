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
  uContractSummary,
  uNavPane,
  uRealtimeClient,
  uSystemCatalog;

type
  /// Modülün bir formu (Dashboard kartı).
  ///   Def.Name       sunucudaki tablo adı ('commons', 'users', 'usersgrants', ...)
  ///   Def.TypeValue  alt tanımın türü (0: tablonun tamamı)
  ///   Def.Title      kartta ve sayfa başlığında görünen ad
  ///   EditClass      kayıtların giriş formu; kendi ekranı olanlarda (usersgrants, captions) nil
  ///   NameEN         formun İngilizce adı: izleme formunu (Monitor / Dashboard) tanımak için (TSystemCatalog.StartForm)
  ///   Group          formun üstündeki başlık kaydının adı (kullanıcının dilinde); yoksa boş (TSystemCatalog.CardPlaces)
  TModuleItem = record
    Def: TEntityDef;
    EditClass: TfrmEntityEditClass;
    NameEN: string;
    Group: string;
  end;

  /// Bir modülün ana formu. Tüm modüller bu düzende açılır:
  ///   - Dashboard: alt kırılımların kartları (modülün özeti),
  ///   - alt kırılımın ekranı: üstte Dashboard'a dönen geri düğmesi, altında tam genişlikte ekran.
  /// Modülün yan menüsü ve form listesi yoktur; formlara kartlardan gidilir (kullanıcı isteği 29.12.2026).
  /// Alt kırılımın ekranı sayfa alanına gömülür: tanım tablolarında ortak liste (TfrmEntityList),
  /// yetkilerde yetki ekranı (TfrmPermissions). Kayıt formları bu ekranlardan açılır.
  /// Modül, izleme formu (ör. Contract Monitor) varsa onunla, yoksa Dashboard ile açılır (TSystemCatalog.StartForm).
  /// Dashboard, alt kırılımları kart olarak gösterir; karta tıklamak o sayfayı açar. Kartların sırası ve grupları
  /// TSystemCatalog.CardPlaces'tedir; sayı yalnızca sıfırdan büyükse yazılır (kullanıcı isteği 29.12.2026).
  /// Form bağımsız açılmaz: ana formun içerik alanına gömülür (CreateEmbedded). Arama metni ana formun
  /// üst şeridinden gelir (ApplyFilter); sayfa değiştikçe OnTitleChange ile yol (PagePath) bildirilir.
  /// Kontratlar > Otel modülünde kartların altında kontrat ve aksiyon özeti durur (TContractSummaryView; Sql\149);
  /// arama sırasında yalnızca kartlar görünür.
  TfrmModuleMain = class(TForm)
    pnlTop: TPanel;
    btnBack: TButton;
    pnlBody: TPanel;
    pnlDashboard: TPanel;
    lblDashTitle: TLabel;
    lblDashInfo: TLabel;
    pnlHost: TPanel;
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure btnBackClick(Sender: TObject);
  strict private
    FBusy: Boolean;
    FCards: TNavCardView;
    FChild: TForm;
    FFrame: TNavContentFrame;
    /// FItems içindeki her formun grup başlığı (kullanıcının dilinde); grubu olmayan modülde boş.
    FGroups: TArray<string>;
    /// Modülün bütün formları, kart sırasıyla; kartı görünmeyen form da (FShows) numarasıyla açılabilir (Ctrl+K).
    FItems: TArray<TModuleItem>;
    FOnTitleChange: TNotifyEvent;
    FPagePath: TArray<string>;
    /// Ekranı henüz hazır olmayan form seçildiğinde gösterilen bilgi; ilk gerektiğinde oluşturulur.
    FPlaceholder: TLabel;
    /// FItems içindeki her formun kartının görünürlüğü
    FShows: TArray<TCardShow>;
    /// Anlık bildirim aboneliği (TRealtimeClient): Dashboard açıkken sayılar yeniden okunur.
    FSubscription: Integer;
    /// Yalnızca kontrat modülünde ve kontratları okuyabilen kullanıcıda; diğerlerinde nil.
    FSummary: TContractSummaryView;
    FTitle: string;
    procedure ArrangeDashboard(Sender: TObject);
    procedure BuildCards;
    procedure BuildShell;
    procedure BuildSummary(AModuleID: Integer);
    procedure CardClick(Sender: TObject; ATag: Integer);
    function IndexOfForm(AFormID: Integer): Integer;
    function ChildBusy: Boolean;
    procedure CountsLoaded(const AJsonByEntity: TArray<string>; const AEntities: TArray<string>;
      const AError: string);
    function ItemGlyph(const AItem: TModuleItem): string;
    procedure LoadCounts;
    procedure LoadSummary;
    procedure RealtimeEvent(const AEvent: TRealtimeEvent);
    procedure SetPagePath(const APath: TArray<string>);
    procedure Setup(AModuleID: Integer; const ATitle: string; const AItems: TArray<TModuleItem>;
      AStartFormID: Integer);
    procedure SetItems(AModuleID: Integer; const AItems: TArray<TModuleItem>);
    function StartFormID(const AItems: TArray<TModuleItem>; AStartFormID: Integer): Integer;
    procedure ShowDashboard;
    procedure ShowItem(AIndex: Integer);
    procedure ShowPlaceholder(AVisible: Boolean);
  public
    /// Modülün ana formunu AParent içine gömer. AItems modülün formlarıdır (sırasıyla).
    /// Formun sahibi AParent'tır; çağıran, başka sayfaya geçerken formu Free eder (önce Busy'ye bakar).
    /// AStartFormID: ilk açılacak form (ör. başlık çubuğundaki mesaj göstergesi); 0 ise modülün kendi açılış sayfası.
    class function CreateEmbedded(AParent: TWinControl; AModuleID: Integer; const ATitle: string;
      const AItems: TArray<TModuleItem>; AStartFormID: Integer = 0): TfrmModuleMain; static;
    destructor Destroy; override;
    /// Arama: Dashboard'da yalnızca başlığı uyan kartlar kalır; ekranın sekmesi olan formlar (csSearch) yalnızca
    /// aramada görünür. Boş metin Dashboard'un kendi kartlarını gösterir.
    procedure ApplyFilter(const AText: string);
    /// Sunucudan yanıt bekleniyor; bu sırada form kapatılmamalıdır.
    function Busy: Boolean;
    /// Açık ekrandan ayrılmadan önce sorulur (Busy False iken): kaydedilmemiş değişiklik varsa onay ister.
    function CanLeave: Boolean;
    /// Yolun modüldeki basamakları: modülün adı ve (form açıksa) formun adı.
    property PagePath: TArray<string> read FPagePath;
    property OnTitleChange: TNotifyEvent read FOnTitleChange write FOnTitleChange;
  end;

implementation

{$R *.dfm}

uses
  System.JSON,
  System.Math,
  System.Threading,
  uApiClient,
  uAppContext,
  uAppTheme,
  uJsonHelper,
  uLiveForms,
  uLocalizer,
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
  fContracts,
  fContractReportCenter,
  fEdfControl,
  fBookings;

const
  C_ENTITY_GRANTS   = 'usersgrants';
  C_ENTITY_USERS    = 'users';
  C_ENTITY_CAPTIONS = 'captions';   // Library: Captions (1003), Messages (1005)
  C_ENTITY_CHANNELS = 'channels';   // Workspace > Messaging: Chat (1), Channels (2), Announcements (3)
  C_ENTITY_NOTIFICATIONS = 'notifications';   // Workspace > Notifications
  C_ENTITY_NOTIFY_SETTINGS = 'notificationsettings';   // Notification Settings
  C_ENTITY_EVENTS   = 'events';     // Workspace ajanda ekranları: takvim (TfrmCalendar; liste görünümü içinde)
  C_ENTITY_CONTRACTS = 'contracts';
  C_ENTITY_SUMMARY  = 'contractsummary';   // sunucu: kontrat ve aksiyon özeti (Sql\149)
  C_MODULE_CONTRACTS = 10135;               // Kontratlar > Otel
  C_ENTITY_COUNTS   = 'entitycounts';   // sunucu: tablonun türlere göre aktif kayıt sayıları

  // Dashboard kartının Tag değeri form numarasıdır ([system].[System] SystemID = Def.FormID; yetkiler de bu
  // numarayladır - kullanıcı kararı 02.12.2026).
  C_NO_ITEM         = -1;
  C_BASE_PPI        = 96;
  C_CARDS_LEFT      = 32;
  C_CARDS_TOP       = 124;
  C_CARDS_MARGIN    = 24;
  C_BACK_ARROW      = #$2190'  ';

class function TfrmModuleMain.CreateEmbedded(AParent: TWinControl; AModuleID: Integer; const ATitle: string;
  const AItems: TArray<TModuleItem>; AStartFormID: Integer): TfrmModuleMain;
begin
  Result := TfrmModuleMain.Create(AParent);
  try
    Result.BorderStyle := bsNone;
    Result.Parent      := AParent;
    Result.Align       := alClient;
    Result.Setup(AModuleID, ATitle, AItems, AStartFormID);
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
  TNavPane.ColorPanel(pnlTop, C_NAV_COLOR_PANE);
  TNavPane.ColorPanel(pnlBody, C_NAV_COLOR_PANE);
  TNavPane.ColorPanel(pnlDashboard, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlHost, C_NAV_COLOR_CONTENT);
end;

procedure TfrmModuleMain.ApplyFilter(const AText: string);
begin
  FCards.Filter := AText;
  ArrangeDashboard(nil);
end;

// Kontrat özeti: modülün kontrat formlarından birini açabilen kullanıcıya.
procedure TfrmModuleMain.BuildSummary(AModuleID: Integer);
var
  LItem: TModuleItem;
  LReadable: Boolean;
begin
  LReadable := False;
  for LItem in FItems do
    LReadable := LReadable or (SameText(LItem.Def.Name, C_ENTITY_CONTRACTS) and TUserGrants.CanOpen(LItem.Def.FormID));
  if (AModuleID <> C_MODULE_CONTRACTS) or not LReadable then
    Exit;
  FSummary        := TContractSummaryView.Create(Self);
  FSummary.Parent := pnlDashboard;
  FCards.Anchors  := [akLeft, akTop];
  pnlDashboard.OnResize := ArrangeDashboard;
  ArrangeDashboard(nil);
end;

// Kartlar ve altındaki özet. Kartlar alanın en çok yarısını alır; arama sırasında özet gizlenir.
procedure TfrmModuleMain.ArrangeDashboard(Sender: TObject);
var
  LHeight: Integer;
  LMargin: Integer;
  LTop: Integer;
begin
  if FSummary = nil then
    Exit;
  LMargin := MulDiv(C_CARDS_MARGIN, CurrentPPI, C_BASE_PPI);
  LHeight := pnlDashboard.ClientHeight - FCards.Top - LMargin;
  FCards.Width     := pnlDashboard.ClientWidth - FCards.Left - LMargin;
  FSummary.Visible := FCards.Filter = '';
  if not FSummary.Visible then
  begin
    FCards.Height := LHeight;
    Exit;
  end;
  FCards.Height := Min(FCards.ContentHeight, LHeight div 2);
  LTop          := FCards.Top + FCards.Height + LMargin;
  FSummary.SetBounds(FCards.Left, LTop, FCards.Width, Max(0, pnlDashboard.ClientHeight - LTop - LMargin));
end;

// Geri: modülün kartlı Dashboard'u. Ekran sunucudan yanıt bekliyorsa ya da kaydedilmemiş değişiklikten
// vazgeçilmediyse ekranda kalınır.
procedure TfrmModuleMain.btnBackClick(Sender: TObject);
begin
  if not ChildBusy and CanLeave then
    ShowDashboard;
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

// Yolu günceller ve ana forma bildirir.
procedure TfrmModuleMain.SetPagePath(const APath: TArray<string>);
begin
  FPagePath := APath;
  if Assigned(FOnTitleChange) then
    FOnTitleChange(Self);
end;

// Modül açılırken gösterilecek formun numarası; 0: kartlı Dashboard. İstenen form (AStartFormID > 0) yoksa kural
// TSystemCatalog.StartForm'dadır. Yetkisiz form hiçbir durumda seçilmez.
function TfrmModuleMain.StartFormID(const AItems: TArray<TModuleItem>; AStartFormID: Integer): Integer;
var
  LForms: TArray<TStartForm>;
  LIndex: Integer;
begin
  Result := AStartFormID;
  if AStartFormID <= 0 then
  begin
    SetLength(LForms, Length(AItems));
    for LIndex := 0 to High(AItems) do
      LForms[LIndex] := TStartForm.Create(AItems[LIndex].NameEN, AItems[LIndex].Def.Name <> '',
        TUserGrants.CanOpen(AItems[LIndex].Def.FormID));
    LIndex := TSystemCatalog.StartForm(LForms);
    if LIndex <> C_START_DASHBOARD then
      Result := AItems[LIndex].Def.FormID;
  end;
  if not TUserGrants.CanOpen(Result) then
    Result := 0;
end;

// Kayıtlı Dashboard formunun açılabilen kendi ekranı var mı?
function OwnDashboard(const AItem: TModuleItem): Boolean;
begin
  Result := TSystemCatalog.IsDashboardName(AItem.NameEN) and (AItem.Def.Name <> '') and
    TUserGrants.CanOpen(AItem.Def.FormID);
end;

// Kayıtlı Dashboard formunun açılabilen kendi ekranı yoksa kartı gösterilmez: o kayıt kartlı Dashboard'un kendisidir.
// Kartların sırası, grubu ve görünürlüğü: TSystemCatalog.CardPlaces.
procedure TfrmModuleMain.SetItems(AModuleID: Integer; const AItems: TArray<TModuleItem>);
var
  LCanOpen: TArray<Boolean>;
  LFormIDs: TArray<Integer>;
  LHeaders: TArray<string>;
  LItem: TModuleItem;
  LPlace: TCardPlace;
  LShown: TArray<TModuleItem>;
begin
  LShown   := nil;
  LCanOpen := nil;
  LFormIDs := nil;
  LHeaders := nil;
  for LItem in AItems do
  begin
    if OwnDashboard(LItem) or not TSystemCatalog.IsDashboardName(LItem.NameEN) then
    begin
      LShown   := LShown + [LItem];
      LCanOpen := LCanOpen + [TUserGrants.CanOpen(LItem.Def.FormID)];
      LFormIDs := LFormIDs + [LItem.Def.FormID];
      LHeaders := LHeaders + [LItem.Group];
    end;
  end;
  FItems  := nil;
  FGroups := nil;
  FShows  := nil;
  for LPlace in TSystemCatalog.CardPlaces(AModuleID, LFormIDs, LHeaders, LCanOpen) do
  begin
    FItems  := FItems + [LShown[LPlace.Index]];
    FGroups := FGroups + [LPlace.Title];
    FShows  := FShows + [LPlace.Show];
  end;
end;

procedure TfrmModuleMain.Setup(AModuleID: Integer; const ATitle: string; const AItems: TArray<TModuleItem>;
  AStartFormID: Integer);
var
  LSelf: TfrmModuleMain;
  LStart: Integer;
begin
  SetItems(AModuleID, AItems);
  FTitle  := ATitle;
  Caption := ATitle;
  TAppTheme.ApplyTo(Self);
  BuildShell;
  lblDashTitle.Font.Color := C_NAV_COLOR_TEXT;
  lblDashInfo.Font.Color  := C_NAV_COLOR_SUBTLE;
  lblDashTitle.Caption    := ATitle;
  btnBack.Caption         := C_BACK_ARROW + TLocalizer.Text('Module.Back', 'Back');
  BuildCards;
  BuildSummary(AModuleID);
  LSelf := Self;
  FSubscription := TRealtimeClient.Subscribe(
    procedure(const AEvent: TRealtimeEvent)
    begin
      LSelf.RealtimeEvent(AEvent);
    end);
  LStart := IndexOfForm(StartFormID(AItems, AStartFormID));
  if LStart = C_NO_ITEM then
    ShowDashboard
  else
    ShowItem(LStart);
  if Length(FItems) = 0 then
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
  // Form kaydının numarasına ya da İngilizce adına simge atanmışsa o kullanılır.
  Result := TSystemCatalog.FormGlyph(AItem.Def.FormID, AItem.NameEN, Result);
end;

// Dashboard kartları: her alt kırılım için simge ve başlık; kayıt sayıları sonradan gelir (CountsLoaded). Açma
// yetkisi olmayan formun kartı soluktur, tıklanamaz (kullanıcı kararı 02.12.2026).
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
    LCards[LIndex].Title    := FItems[LIndex].Def.Title;
    LCards[LIndex].Group    := FGroups[LIndex];
    LCards[LIndex].Glyph    := ItemGlyph(FItems[LIndex]);
    LCards[LIndex].Tag      := FItems[LIndex].Def.FormID;
    LCards[LIndex].Show     := FShows[LIndex];
    LCards[LIndex].Disabled := not TUserGrants.CanOpen(FItems[LIndex].Def.FormID);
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
    ((FChild is TfrmTourPrices) and TfrmTourPrices(FChild).Busy) or
    ((FChild is TfrmTicketSales) and TfrmTicketSales(FChild).Busy) or
    ((FChild is TfrmTicketBooklets) and TfrmTicketBooklets(FChild).Busy) or
    ((FChild is TfrmTransferPlans) and TfrmTransferPlans(FChild).Busy) or
    ((FChild is TfrmTransferMonitor) and TfrmTransferMonitor(FChild).Busy) or
    ((FChild is TfrmTransferPlanning) and TfrmTransferPlanning(FChild).Busy) or
    ((FChild is TfrmPickUpTimes) and TfrmPickUpTimes(FChild).Busy) or
    ((FChild is TfrmGuideHotels) and TfrmGuideHotels(FChild).Busy) or
    ((FChild is TfrmSalesParameters) and TfrmSalesParameters(FChild).Busy) or
    ((FChild is TfrmCocktails) and TfrmCocktails(FChild).Busy) or
    ((FChild is TfrmHotelFactsheets) and TfrmHotelFactsheets(FChild).Busy) or
    ((FChild is TfrmContracts) and TfrmContracts(FChild).Busy) or
    ((FChild is TfrmEdfControl) and TfrmEdfControl(FChild).Busy) or
    ((FChild is TfrmBookings) and TfrmBookings(FChild).Busy) or
    ((FChild is TfrmCalendar) and TfrmCalendar(FChild).Busy);
end;

procedure TfrmModuleMain.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := not Busy;
end;

procedure TfrmModuleMain.CardClick(Sender: TObject; ATag: Integer);
begin
  if not ChildBusy and CanLeave then
    ShowItem(IndexOfForm(ATag));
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
  pnlTop.Visible       := False;
  pnlHost.Visible      := False;
  pnlDashboard.Visible := True;
  SetPagePath([FTitle]);
  LoadCounts;
  LoadSummary;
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
  begin
    LoadCounts;
    LoadSummary;
  end;
end;

// Alt kırılımın ekranını sayfa alanına gömer; üstünde geri düğmesi görünür.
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
  pnlTop.Visible       := True;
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
  else if TfrmTourPrices.Supports(LItem.Def.Name) then
    // Tur kontratları (tourcontracts; 10254 Costs, 10257 Selling Rates): kontratlar, promosyonlar ve fiyatları
    FChild := TfrmTourPrices.CreateEmbedded(pnlHost, LItem.Def.FormID, LItem.Def.TypeValue, LItem.Def.Title)
  else if TfrmTicketSales.Supports(LItem.Def.Name) then
    // Tur biletleri (ticketsales; 10318 Satış, 10317 Turlar Gezgini): süzgeç, biletler, yolcular
    FChild := TfrmTicketSales.CreateEmbedded(pnlHost, LItem.Def.FormID, LItem.Def.TypeValue, LItem.Def.Title)
  else if TfrmTicketBooklets.Supports(LItem.Def.Name) then
    // Bilet Koçanları (ticketbooklets; 10320): rehberler > koçanlar > biletler tabloları
    FChild := TfrmTicketBooklets.CreateEmbedded(pnlHost, LItem.Def.FormID, LItem.Def.Title)
  else if TfrmTransferPlans.Supports(LItem.Def.Name) then
    // Tur transfer planı (transfertasks; 10319): günün turları > oteller, araç görevleri, plansız biletler
    FChild := TfrmTransferPlans.CreateEmbedded(pnlHost, LItem.Def.FormID, LItem.Def.Title)
  else if TfrmTransferMonitor.Supports(LItem.Def.Name) then
    // Transfer operasyonunun izleme ekranları (operationtasks; 10327, 10328, 10329, 12250, 12251): tür ekranı seçer
    FChild := TfrmTransferMonitor.CreateEmbedded(pnlHost, LItem.Def.FormID, LItem.Def.TypeValue, LItem.Def.Title)
  else if TfrmTransferPlanning.Supports(LItem.Def.Name) then
    // Transfer planlama (operationplans; 12247, 12249, 12252): yolcuların araçlara dağıtılması
    FChild := TfrmTransferPlanning.CreateEmbedded(pnlHost, LItem.Def.FormID, LItem.Def.TypeValue, LItem.Def.Title)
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
  else if TfrmContractReportCenter.Supports(LItem.Def.Name) then
    // Kontrat Raporları (contractreportcenter; 10248) ve Turlar'ın istatistik, fiyat, maliyet ve rapor ekranları
    // (tourreportcenter; 10321, 10322, 10324, 12270-12275), transfer operasyonunun kontrol, istatistik ve raporları
    // (transferreportcenter; 10330, 10334, 12265-12268): raporları sunucu tanımlar, tür formu seçer
    FChild := TfrmContractReportCenter.CreateEmbedded(pnlHost, LItem.Def.Name, LItem.Def.FormID,
      LItem.Def.TypeValue, LItem.Def.Title)
  else if TfrmEdfControl.Supports(LItem.Def.Name) then
    // EDF & Giata Control (edfcontracts; 10249): EDF otelleri ve kontratların XML'i
    FChild := TfrmEdfControl.CreateEmbedded(pnlHost, LItem.Def.FormID, LItem.Def.Title)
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
  SetPagePath([FTitle, LItem.Def.Title]);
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

// Özet arka planda okunur; ekranı kilitlemez (Busy). Form bu arada kapanırsa sonuç atılır.
procedure TfrmModuleMain.LoadSummary;
var
  LClient: THVApiClient;
  LRequest: string;
  LSelf: TfrmModuleMain;
  LTicket: Integer;
begin
  if FSummary = nil then
    Exit;
  LClient  := TAppContext.Client;
  LRequest := Format('{"Language":"%s"}', [TLocalizer.Language]);
  LSelf    := Self;
  LTicket  := TLiveForms.Ticket(Self);
  FSummary.ShowMessage(TLocalizer.Text('Module.Loading', 'Loading...'));
  TTask.Run(
    procedure
    var
      LError: string;
      LResult: string;
    begin
      LError  := '';
      LResult := '';
      try
        LResult := LClient.EntityList(C_ENTITY_SUMMARY, LRequest);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          if TLiveForms.IsLive(LTicket) then
          begin
            if LError = '' then
              LSelf.FSummary.ShowSummary(TContractSummary.Create(LResult))
            else
              LSelf.FSummary.ShowMessage(LError);
          end;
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
      // Kaydı olmayan ya da sayısı bilinmeyen formun kartında sayı yazılmaz.
      if not LCounts.TryGetValue(LowerCase(FItems[LIndex].Def.Name) + ':' +
        IntToStr(FItems[LIndex].Def.TypeValue), LText) or (StrToIntDef(LText, 0) <= 0) then
        LText := '';
      FCards.SetValue(LIndex, LText);
    end;
  finally
    LCounts.Free;
  end;
  lblDashInfo.Caption := TLocalizer.Text('Module.DashboardHint',
    'Select a card to open it.');
end;

end.
