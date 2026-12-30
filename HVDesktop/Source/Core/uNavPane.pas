unit uNavPane;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.UITypes,
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  uDesignTokens,
  uSystemCatalog;

const
  // Renkler tasarım belirteçlerinden gelir (Design\tokens.json -> uDesignTokens; İ6). Değer değiştirmek için
  // JSON düzenlenip gen_design_tokens.py çalıştırılır; buradaki adlar mevcut formlar için kalır.
  C_NAV_COLOR_PANE     = C_TOKEN_COLOR_SURFACE_PANE;      // yan menü zemini
  C_NAV_COLOR_HOT      = C_TOKEN_COLOR_SURFACE_HOVER;     // fare üzerindeyken
  C_NAV_COLOR_SELECTED = C_TOKEN_COLOR_SURFACE_SELECTED;  // seçili öğe
  C_NAV_COLOR_ACCENT   = C_TOKEN_COLOR_ACCENT_DEFAULT;    // seçim çubuğu
  C_NAV_COLOR_CONTENT  = C_TOKEN_COLOR_SURFACE_CONTENT;   // içerik alanı zemini
  C_NAV_COLOR_CARD     = C_TOKEN_COLOR_SURFACE_CARD;
  C_NAV_COLOR_BORDER   = C_TOKEN_COLOR_BORDER_DEFAULT;
  C_NAV_COLOR_TEXT     = C_TOKEN_COLOR_TEXT_PRIMARY;
  C_NAV_COLOR_SUBTLE   = C_TOKEN_COLOR_TEXT_SECONDARY;
  C_NAV_COLOR_DISABLED = C_TOKEN_COLOR_TEXT_DISABLED;     // tıklanamayan öğe (yetki yok)

  // Segoe Fluent Icons / Segoe MDL2 Assets simgeleri
  C_GLYPH_HOME        = #$E80F;
  C_GLYPH_REFRESH     = #$E8EE;   // liste formlarındaki Refresh düğmesi (kullanıcı seçimi 02.12.2026)
  C_GLYPH_CONTACT     = #$E77B;
  C_GLYPH_PEOPLE      = #$E716;
  C_GLYPH_PERMISSIONS = #$E8D7;
  C_GLYPH_SETTINGS    = #$E713;
  C_GLYPH_LIBRARY     = #$E8F1;
  C_GLYPH_GLOBE       = #$E774;
  C_GLYPH_PAYMENT     = #$E8C7;
  C_GLYPH_FONT        = #$E8D2;
  C_GLYPH_PICTURE     = #$E8B9;
  C_GLYPH_ALL_APPS    = #$E71D;
  C_GLYPH_PAGE        = #$E7C3;
  C_GLYPH_LIST        = #$EA37;
  C_GLYPH_SIGN_OUT    = #$F3B1;
  C_GLYPH_POWER       = #$E7E8;
  C_GLYPH_CHEVRON_DOWN = #$E70D;
  C_GLYPH_CHEVRON_UP   = #$E70E;
  C_GLYPH_CHEVRON_RIGHT = #$E76C;
  C_GLYPH_MENU         = #$E700;
  C_GLYPH_SEARCH       = #$E721;
  C_GLYPH_CHAT         = #$E8BD;   // üst şeritteki mesaj göstergesi (Segoe "Message")
  C_GLYPH_LOCK         = #$E72E;   // yetkisi olmayan formun kartı
  C_GLYPH_BELL         = #$EA8F;   // üst şeritteki bildirim göstergesi (Segoe "Ringer")

  C_NAV_NO_ITEM = -1;

  // 96 DPI ölçüleri; formlar MulDiv(..., CurrentPPI, 96) ile ölçekler.
  C_NAV_HEADER_HEIGHT = 48;  // üst şerit (TNavHeader)
  C_NAV_COMPACT_WIDTH = 48;  // daraltılmış yan menü

type
  /// Üst şeritteki göstergeler (soldan sağa): mesajlar, bildirimler.
  TNavHeaderBadge = (hbMessages, hbNotifications);
  TNavBadgeClickEvent = procedure(Sender: TObject; ABadge: TNavHeaderBadge) of object;

  TNavItem = record
    Caption: string;
    /// Simge yazı tipindeki karakter; boşsa simge çizilmez.
    Glyph: string;
    Tag: Integer;
    /// Üst öğenin sıra numarası; C_NAV_NO_ITEM ise üst düzey öğedir.
    Parent: Integer;
    /// True: tıklanınca seçilmez, alt öğelerini açar ya da kapatır.
    Expandable: Boolean;
    Expanded: Boolean;
    /// True: panelin altına sabitlenir (ör. ayarlar, oturumu kapat).
    Footer: Boolean;
    /// True: öğe soluk çizilir, tıklanamaz (ör. kullanıcının yetkisi olmayan form). Bkz. SetItemEnabled.
    Disabled: Boolean;
  end;

  TNavItemEvent = procedure(Sender: TObject; AIndex: Integer; ATag: Integer) of object;

  /// WinUI 3 NavigationView görünümünde yan menü: simge + metin, seçili öğede dolgu ve solda vurgu
  /// çubuğu, fare üzerindeyken dolgu, açılıp kapanan alt öğeler, altta sabit öğeler.
  /// Çalışma anında oluşturulur:
  ///   FNav := TNavPane.Create(Self);
  ///   FNav.Parent := pnlNav;  FNav.Align := alClient;
  ///   FNav.AddItem('Home', C_GLYPH_HOME, 1);
  ///   LIndex := FNav.AddItem('Definitions', C_GLYPH_ALL_APPS, 5, C_NAV_NO_ITEM, True);
  ///   FNav.AddItem('Commons', C_GLYPH_LIBRARY, 101, LIndex);
  ///   FNav.OnSelect := NavSelect;
  /// OnSelect yalnızca yaprak öğelerde, OnExpand açılır öğe AÇILIRKEN tetiklenir (alt öğeler o anda
  /// yüklenebilir). Liste panele sığmazsa fare tekerleğiyle kayar.
  /// Compact: yalnızca simgeler görünür (dar menü); açık öğelerin alt öğeleri de simge olarak kalır,
  /// metin ipucu olarak çıkar.
  /// Filter: boş değilse başlığında bu metin geçen yaprak öğeler düz liste olarak görünür (arama).
  TNavPane = class(TCustomControl)
  strict private
    FCompact: Boolean;
    FFilter: string;
    FHot: Integer;
    FItems: TList<TNavItem>;
    FOnExpand: TNavItemEvent;
    FOnRestore: TNotifyEvent;
    FOnSelect: TNavItemEvent;
    FScroll: Integer;
    FSelected: Integer;
    procedure BuildLayout(out AOrder: TArray<Integer>; out ARects: TArray<TRect>);
    procedure DrawItem(AIndex: Integer; const ARect: TRect);
    function ItemAt(AX: Integer; AY: Integer): Integer;
    function ScalePx(AValue: Integer): Integer;
    procedure SetCompact(AValue: Boolean);
    procedure SetFilter(const AValue: string);
    procedure CMMouseLeave(var AMessage: TMessage); message CM_MOUSELEAVE;
    procedure WMEraseBkgnd(var AMessage: TWMEraseBkgnd); message WM_ERASEBKGND;
  protected
    procedure Paint; override;
    procedure MouseMove(Shift: TShiftState; X: Integer; Y: Integer); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X: Integer; Y: Integer); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// Panelin zeminini VCL stilinden değil verilen renkten boyatır.
    class procedure ColorPanel(APanel: TPanel; AColor: TColor); static;
    /// Öğe ekler ve sıra numarasını döndürür.
    function AddItem(const ACaption: string; const AGlyph: string; ATag: Integer;
      AParent: Integer = C_NAV_NO_ITEM; AExpandable: Boolean = False; AFooter: Boolean = False): Integer;
    procedure Clear;
    /// AParent öğesinin alt öğelerini kaldırır. Sıra numaraları değişmesin diye öğeler listeden
    /// çıkarılmaz, görünmez yapılır.
    procedure ClearChildren(AParent: Integer);
    function IndexOfTag(ATag: Integer): Integer;
    function ItemTag(AIndex: Integer): Integer;
    function ItemCaption(AIndex: Integer): string;
    /// Seçili öğeyi olay tetiklemeden değiştirir; öğe kapalı bir grubun altındaysa grup açılır.
    procedure SelectTag(ATag: Integer);
    procedure SetExpanded(AIndex: Integer; AExpanded: Boolean);
    /// Öğeyi tıklanabilir / tıklanamaz yapar; tıklanamayan öğe gizlenmez, soluk görünür.
    ///   FNav.SetItemEnabled(FNav.AddItem('Hotels', C_GLYPH_PAGE, 10129), False);
    procedure SetItemEnabled(AIndex: Integer; AEnabled: Boolean);
    class function IconFontName: string; static;
    /// Düğmeyi yalnızca simge gösterecek hâle getirir: yazısı ipucuna (Hint) taşınır, yerine simge yazı
    /// tipindeki karakter konur. TLocalizer.Apply düğmenin yazısını geri yazdığı için ondan SONRA çağrılır;
    /// yinelenen çağrı zararsızdır.
    ///   TNavPane.GlyphButton(btnRefresh, C_GLYPH_REFRESH);
    class procedure GlyphButton(AButton: TButton; const AGlyph: string); static;
    property Compact: Boolean read FCompact write SetCompact;
    property Filter: string read FFilter write SetFilter;
    property SelectedIndex: Integer read FSelected;
    property OnExpand: TNavItemEvent read FOnExpand write FOnExpand;
    /// Daraltılmış menüde açılır bir öğeye tıklandığında: form menüyü genişletir.
    property OnRestore: TNotifyEvent read FOnRestore write FOnRestore;
    property OnSelect: TNavItemEvent read FOnSelect write FOnSelect;
  end;

  TNavCard = record
    Title: string;
    /// Kartın sağındaki sayı; boşsa yazılmaz.
    Value: string;
    Glyph: string;
    /// Kartın üstündeki grup başlığı; aynı gruptaki kartlar art arda gelir. Boşsa başlık yazılmaz.
    Group: string;
    Tag: Integer;
    /// Kart her zaman mı, yalnızca aramada mı (Filter dolu) görünür; csNever: hiç görünmez.
    Show: TCardShow;
    /// True: kart soluk çizilir, tıklanamaz (ör. kullanıcının yetkisi olmayan form).
    Disabled: Boolean;
  end;

  TNavCardEvent = procedure(Sender: TObject; ATag: Integer) of object;

  /// Görünen bir kartın yeri (TNavCardView.Slots).
  ///   Index    kartın SetCards ile verilen listedeki sırası
  ///   Heading  kart grubunun ilk görünen kartıysa grup başlığının yeri; değilse boş dikdörtgen
  TNavCardSlot = record
    Index: Integer;
    Bounds: TRect;
    Heading: TRect;
  end;

  /// Dashboard kartları: beyaz, ince kenarlıklı, yuvarlatılmış köşeli kutular; solda simge, ortada başlık, sağda
  /// (varsa) sayı ya da yetkisiz kartta kilit. Kartlar genişliğe göre yan yana dizilir, sığmazsa tekerlekle kayar.
  /// Her grup (TNavCard.Group) başlığıyla yeni satırda başlar; grupsuz kartlar listenin başında olmalıdır.
  /// Filter: boş değilse yalnızca başlığında bu metin geçen kartlar görünür (arama); kartı kalmayan grubun başlığı da
  /// görünmez. Kartın görünürlüğü TNavCard.Show'dadır.
  TNavCardView = class(TCustomControl)
  strict private
    FCards: TArray<TNavCard>;
    FFilter: string;
    FHot: Integer;
    FOnCardClick: TNavCardEvent;
    FScroll: Integer;
    function CardAt(AX: Integer; AY: Integer): Integer;
    function CardWidth: Integer;
    function IsShown(const ACard: TNavCard): Boolean;
    function Columns: Integer;
    function MaxScroll: Integer;
    procedure PaintCard(const ASlot: TNavCardSlot);
    procedure PaintHeading(const AText: string; const ABounds: TRect);
    procedure PaintText(const AText: string; const ABounds: TRect; AFlags: Cardinal);
    function ScalePx(AValue: Integer): Integer;
    procedure SetFilter(const AValue: string);
    procedure CMMouseLeave(var AMessage: TMessage); message CM_MOUSELEAVE;
    procedure WMEraseBkgnd(var AMessage: TWMEraseBkgnd); message WM_ERASEBKGND;
  protected
    procedure Paint; override;
    procedure MouseMove(Shift: TShiftState; X: Integer; Y: Integer); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X: Integer; Y: Integer); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Resize; override;
    procedure SetCards(const ACards: TArray<TNavCard>);
    /// Görünen kartların hepsine yeten yükseklik (kaydırmadan bağımsız).
    function ContentHeight: Integer;
    /// Süzgece uyan kartların yerleri (kaydırma düşülmüş), soldan sağa ve yukarıdan aşağıya.
    function Slots: TArray<TNavCardSlot>;
    /// Kartın değerini değiştirir (ör. sayılar sunucudan geldiğinde).
    procedure SetValue(AIndex: Integer; const AValue: string);
    property Filter: string read FFilter write SetFilter;
    property OnCardClick: TNavCardEvent read FOnCardClick write FOnCardClick;
  end;

  /// Üst şerit: solda menü (hamburger) düğmesi, yanında yol (ör. "HappyVerse > Home"), ortada arama kutusu,
  /// sağda oturum açan kullanıcı (ikon + ad; tıklanınca OnUserClick).
  /// Formun en üstüne Align = alTop ile ya da formun özel başlık çubuğuna (TTitleBarPanel) yerleştirilir.
  ///   OnMenuClick  menü düğmesine tıklandı (yan menü daraltılır ya da genişletilir)
  ///   OnSearch     arama metni değişti (SearchText okunur)
  ///   OnUserClick  kullanıcı alanına tıklandı (profil formu açılır)
  /// TitleBarMode: şerit başlık çubuğundadır; düğme, arama ve kullanıcı alanı dışındaki yerler fareyi
  /// alttaki başlık çubuğuna bırakır (pencere oradan sürüklenir, çift tıklamayla büyür).
  TNavHeader = class(TCustomControl)
  strict private
    /// Göstergeler (kullanıcı alanının solunda): simge ve okunmamış sayısı. Bkz. SetBadge.
    FBadgeCount: array[TNavHeaderBadge] of Integer;
    FBadgeHint: array[TNavHeaderBadge] of string;
    FBadgeVisible: array[TNavHeaderBadge] of Boolean;
    /// Fare bir göstergenin üzerinde (FHotBadgeKind hangisi olduğunu söyler).
    FHotBadge: Boolean;
    FHotBadgeKind: TNavHeaderBadge;
    FOnBadgeClick: TNavBadgeClickEvent;
    FEdit: TEdit;
    FHotMenu: Boolean;
    FHotUser: Boolean;
    FOnMenuClick: TNotifyEvent;
    FOnSearch: TNotifyEvent;
    FOnUserClick: TNotifyEvent;
    FPath: TArray<string>;
    FTitleBarMode: Boolean;
    FUserHint: string;
    FUserIconID: Integer;
    FUserName: string;
    function BadgeAt(const APoint: TPoint; out ABadge: TNavHeaderBadge): Boolean;
    function BadgeRect(ABadge: TNavHeaderBadge): TRect;
    function BadgesLeft: Integer;
    procedure EditChange(Sender: TObject);
    procedure PaintBadge(ABadge: TNavHeaderBadge; const ARect: TRect; ARadius: Integer);
    function GetSearchHint: string;
    function GetSearchText: string;
    function MenuRect: TRect;
    procedure PaintPath(ALimit: Integer);
    procedure PlaceEdit;
    function ScalePx(AValue: Integer): Integer;
    function SearchRect: TRect;
    procedure SetSearchHint(const AValue: string);
    procedure SetTitleBarMode(AValue: Boolean);
    function UserRect: TRect;
    procedure CMMouseLeave(var AMessage: TMessage); message CM_MOUSELEAVE;
    procedure WMEraseBkgnd(var AMessage: TWMEraseBkgnd); message WM_ERASEBKGND;
    procedure WMNCHitTest(var AMessage: TWMNCHitTest); message WM_NCHITTEST;
  protected
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseMove(Shift: TShiftState; X: Integer; Y: Integer); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X: Integer; Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ClearSearch;
    /// Yol metninin basamakları; sonuncusu (açık sayfa) kalın yazılır.
    ///   FHeader.SetPath(['Contracts', 'Hotel', 'Contract Entry']);
    procedure SetPath(const APath: TArray<string>);
    /// Sağda gösterilen kullanıcı: AIconID ikon kütüphanesindeki sıra (0 = ikon yok, kişi simgesi çizilir);
    /// AHint fare üzerindeyken çıkan ipucu. AName boşsa alan gizlenir.
    procedure SetUser(const AName: string; AIconID: Integer; const AHint: string);
    /// Gösterge (mesajlar ya da bildirimler): AVisible False ise gizlenir; ACount > 0 ise simgenin köşesinde
    /// sayı çizilir (99'dan büyükse "99+"). AHint fare üzerindeyken çıkan ipucu.
    procedure SetBadge(ABadge: TNavHeaderBadge; AVisible: Boolean; ACount: Integer; const AHint: string);
    property SearchHint: string read GetSearchHint write SetSearchHint;
    property SearchText: string read GetSearchText;
    /// Arama kutusu (Ctrl+F kısayolunun hedefi, uShortcuts).
    property SearchEdit: TEdit read FEdit;
    property TitleBarMode: Boolean read FTitleBarMode write SetTitleBarMode;
    property OnMenuClick: TNotifyEvent read FOnMenuClick write FOnMenuClick;
    property OnSearch: TNotifyEvent read FOnSearch write FOnSearch;
    property OnUserClick: TNotifyEvent read FOnUserClick write FOnUserClick;
    property OnBadgeClick: TNavBadgeClickEvent read FOnBadgeClick write FOnBadgeClick;
  end;

  /// İçerik çerçevesi: menü renginde zemin üzerinde, sol üst köşesi yuvarlatılmış ince kenarlıklı
  /// içerik kartı. Sayfa panelleri bunun içine (Parent) alınır; Align = alClient olan paneller
  /// yuvarlak köşeyi örtmeyecek kadar içeriden başlar.
  TNavContentFrame = class(TCustomControl)
  strict private
    function ScalePx(AValue: Integer): Integer;
    procedure WMEraseBkgnd(var AMessage: TWMEraseBkgnd); message WM_ERASEBKGND;
  protected
    procedure AdjustClientRect(var Rect: TRect); override;
    procedure Paint; override;
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  uIconLibrary;

const
  C_BASE_PPI         = 96;
  // Kaldırılan alt öğelerin üst öğe numarası: hiçbir öğeye denk gelmediği için çizilmezler.
  C_NAV_REMOVED      = MaxInt;
  C_FONT_FLUENT      = 'Segoe Fluent Icons';
  C_FONT_MDL2        = 'Segoe MDL2 Assets';

  // Ölçüler 96 DPI içindir; çizimde ekranın DPI değerine göre ölçeklenir.
  C_ITEM_HEIGHT      = 40;
  C_ITEM_INSET_X     = 4;
  C_ITEM_INSET_Y     = 2;
  C_ITEM_RADIUS      = 8;
  C_BAR_WIDTH        = 3;
  C_BAR_HEIGHT       = 16;
  C_GLYPH_LEFT       = 12;
  C_TEXT_LEFT        = 44;
  C_CHILD_INDENT     = 28;
  C_CHILD_INDENT_COMPACT = 6;  // daraltılmış menüde alt öğe girintisi
  C_CHEVRON_RIGHT    = 28;
  C_GLYPH_SIZE       = 16;
  C_CHEVRON_SIZE     = 10;
  C_TEXT_SIZE        = 14;
  C_PANE_PADDING     = 4;
  C_WHEEL_STEP       = 40;

  C_CARD_WIDTH       = 270;  // en az; kartlar satırı dolduracak kadar genişler
  C_CARD_HEIGHT      = 56;
  C_CARD_GAP         = 12;
  C_CARD_RADIUS      = 8;
  C_CARD_PADDING     = 16;
  C_CARD_GLYPH_SIZE  = 22;
  C_CARD_TITLE_SIZE  = 14;
  C_CARD_VALUE_SIZE  = 16;
  C_CARD_LOCK_SIZE   = 14;
  C_CARD_TEXT_LEFT   = 52;
  C_CARD_VALUE_GAP   = 8;    // başlık ile sağdaki sayı arası
  C_CARD_GROUP_SIZE  = 14;
  C_CARD_GROUP_LINE  = 12;   // grup adı ile sağındaki çizgi arası
  C_CARD_GROUP_HEIGHT = 30;  // grup başlığının satırı
  C_CARD_GROUP_GAP   = 12;   // önceki grubun kartlarıyla başlık arası (kart aralığına eklenir)

  C_HEADER_MENU_INSET = 4;
  C_HEADER_MENU_SIZE  = 40;
  C_HEADER_TEXT_LEFT  = 56;
  C_HEADER_GAP        = 8;
  C_HEADER_PADDING    = 12;
  C_SEARCH_WIDTH      = 360;
  C_SEARCH_HEIGHT     = 32;
  C_SEARCH_MIN_LEFT   = 300;
  C_SEARCH_MIN_WIDTH  = 120;
  C_SEARCH_GLYPH_AREA = 32;
  C_SEARCH_GLYPH_SIZE = 12;
  C_USER_ICON_SIZE    = 24;
  C_USER_PADDING      = 8;
  C_USER_MAX_TEXT     = 220;
  C_BADGE_COUNT_SIZE  = 16;   // göstergedeki sayı dairesi
  C_BADGE_COUNT_FONT  = 9;
  C_BADGE_COUNT_MAX   = 99;
  C_BADGE_GAP         = 2;    // yan yana iki gösterge arası
  C_BADGE_GLYPHS: array[TNavHeaderBadge] of string = (C_GLYPH_CHAT, C_GLYPH_BELL);

  C_FRAME_PADDING     = 8;

{ TNavPane }

constructor TNavPane.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle   := ControlStyle + [csOpaque];
  DoubleBuffered := True;
  FItems         := TList<TNavItem>.Create;
  FHot           := C_NAV_NO_ITEM;
  FSelected      := C_NAV_NO_ITEM;
  Color          := C_NAV_COLOR_PANE;
end;

destructor TNavPane.Destroy;
begin
  FItems.Free;
  inherited;
end;

class function TNavPane.IconFontName: string;
begin
  // Segoe Fluent Icons Windows 11 ile gelir; Windows 10'da aynı kodlar Segoe MDL2 Assets'tedir.
  if Screen.Fonts.IndexOf(C_FONT_FLUENT) >= 0 then
    Result := C_FONT_FLUENT
  else
    Result := C_FONT_MDL2;
end;

class procedure TNavPane.GlyphButton(AButton: TButton; const AGlyph: string);
begin
  if AButton.Caption <> AGlyph then
    AButton.Hint := AButton.Caption;
  AButton.ShowHint    := True;
  AButton.Caption     := AGlyph;
  AButton.Font.Name   := IconFontName;
  AButton.Font.Height := -MulDiv(C_GLYPH_SIZE, AButton.CurrentPPI, C_BASE_PPI);
end;

function TNavPane.ScalePx(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, C_BASE_PPI);
end;

class procedure TNavPane.ColorPanel(APanel: TPanel; AColor: TColor);
begin
  APanel.StyleElements    := APanel.StyleElements - [seClient];
  APanel.ParentBackground := False;
  APanel.Color            := AColor;
end;

procedure TNavPane.SetCompact(AValue: Boolean);
begin
  if FCompact = AValue then
    Exit;
  FCompact := AValue;
  FScroll  := 0;
  Invalidate;
end;

procedure TNavPane.SetFilter(const AValue: string);
begin
  if FFilter = AValue then
    Exit;
  FFilter := AValue;
  FHot    := C_NAV_NO_ITEM;
  FScroll := 0;
  Invalidate;
end;

function TNavPane.AddItem(const ACaption: string; const AGlyph: string; ATag: Integer; AParent: Integer;
  AExpandable: Boolean; AFooter: Boolean): Integer;
var
  LItem: TNavItem;
begin
  LItem            := Default(TNavItem);
  LItem.Caption    := ACaption;
  LItem.Glyph      := AGlyph;
  LItem.Tag        := ATag;
  LItem.Parent     := AParent;
  LItem.Expandable := AExpandable;
  LItem.Footer     := AFooter;
  Result           := FItems.Add(LItem);
  Invalidate;
end;

procedure TNavPane.Clear;
begin
  FItems.Clear;
  FHot      := C_NAV_NO_ITEM;
  FSelected := C_NAV_NO_ITEM;
  FScroll   := 0;
  Invalidate;
end;

procedure TNavPane.ClearChildren(AParent: Integer);
var
  LIndex: Integer;
  LItem: TNavItem;
begin
  for LIndex := 0 to FItems.Count - 1 do
  begin
    LItem := FItems[LIndex];
    if LItem.Parent = AParent then
    begin
      LItem.Parent    := C_NAV_REMOVED;
      FItems[LIndex]  := LItem;
      if FSelected = LIndex then
        FSelected := C_NAV_NO_ITEM;
    end;
  end;
  FHot := C_NAV_NO_ITEM;
  Invalidate;
end;

function TNavPane.IndexOfTag(ATag: Integer): Integer;
var
  LIndex: Integer;
begin
  Result := C_NAV_NO_ITEM;
  for LIndex := 0 to FItems.Count - 1 do
  begin
    if (Result = C_NAV_NO_ITEM) and (FItems[LIndex].Tag = ATag) and (FItems[LIndex].Parent <> C_NAV_REMOVED) then
      Result := LIndex;
  end;
end;

function TNavPane.ItemTag(AIndex: Integer): Integer;
begin
  if (AIndex >= 0) and (AIndex < FItems.Count) then
    Result := FItems[AIndex].Tag
  else
    Result := 0;
end;

function TNavPane.ItemCaption(AIndex: Integer): string;
begin
  if (AIndex >= 0) and (AIndex < FItems.Count) then
    Result := FItems[AIndex].Caption
  else
    Result := '';
end;

procedure TNavPane.SelectTag(ATag: Integer);
var
  LParent: Integer;
begin
  FSelected := IndexOfTag(ATag);
  if FSelected <> C_NAV_NO_ITEM then
  begin
    LParent := FItems[FSelected].Parent;
    if (LParent >= 0) and (LParent < FItems.Count) then
      SetExpanded(LParent, True);
  end;
  Invalidate;
end;

procedure TNavPane.SetExpanded(AIndex: Integer; AExpanded: Boolean);
var
  LItem: TNavItem;
  LOther: Integer;
begin
  if (AIndex < 0) or (AIndex >= FItems.Count) then
    Exit;
  // Aynı anda tek alt menü açık kalır: biri açılınca açık olan diğerleri kapanır (kullanıcı kararı
  // 03.12.2026). Tıklamayla ve SelectTag ile açılmada da geçerlidir.
  if AExpanded then
  begin
    for LOther := 0 to FItems.Count - 1 do
    begin
      if (LOther <> AIndex) and FItems[LOther].Expanded then
      begin
        LItem           := FItems[LOther];
        LItem.Expanded  := False;
        FItems[LOther]  := LItem;
      end;
    end;
  end;
  LItem          := FItems[AIndex];
  LItem.Expanded := AExpanded;
  FItems[AIndex] := LItem;
  Invalidate;
end;

procedure TNavPane.SetItemEnabled(AIndex: Integer; AEnabled: Boolean);
var
  LItem: TNavItem;
begin
  if (AIndex < 0) or (AIndex >= FItems.Count) then
    Exit;
  LItem          := FItems[AIndex];
  LItem.Disabled := not AEnabled;
  FItems[AIndex] := LItem;
  Invalidate;
end;

// Görünen öğelerin sırası ve dikdörtgenleri: üst düzey öğeler yukarıdan aşağıya, açık olanların alt
// öğeleri hemen altında; alta sabitlenen öğeler panelin dibinde.
procedure TNavPane.BuildLayout(out AOrder: TArray<Integer>; out ARects: TArray<TRect>);
var
  LBottom: Integer;
  LChild: Integer;
  LCount: Integer;
  LHeight: Integer;
  LIndex: Integer;
  LTop: Integer;

  procedure Place(AItemIndex: Integer; ATop: Integer);
  begin
    AOrder[LCount] := AItemIndex;
    ARects[LCount] := Rect(0, ATop, ClientWidth, ATop + LHeight);
    Inc(LCount);
  end;

begin
  LHeight := ScalePx(C_ITEM_HEIGHT);
  LCount  := 0;
  SetLength(AOrder, FItems.Count);
  SetLength(ARects, FItems.Count);
  LTop := ScalePx(C_PANE_PADDING) - FScroll;
  for LIndex := 0 to FItems.Count - 1 do
  begin
    if FFilter <> '' then
    begin
      // Arama: başlığı uyan yaprak öğeler, hangi öğenin altında olduklarına bakılmadan listelenir.
      if not FItems[LIndex].Footer and not FItems[LIndex].Expandable and
        (FItems[LIndex].Parent <> C_NAV_REMOVED) and ContainsText(FItems[LIndex].Caption, FFilter) then
      begin
        Place(LIndex, LTop);
        Inc(LTop, LHeight);
      end;
    end
    else if (FItems[LIndex].Parent = C_NAV_NO_ITEM) and not FItems[LIndex].Footer then
    begin
      Place(LIndex, LTop);
      Inc(LTop, LHeight);
      // Açık öğenin alt öğeleri daraltılmış menüde de (yalnızca simge olarak) görünür.
      if FItems[LIndex].Expandable and FItems[LIndex].Expanded then
      begin
        for LChild := 0 to FItems.Count - 1 do
        begin
          if FItems[LChild].Parent = LIndex then
          begin
            Place(LChild, LTop);
            Inc(LTop, LHeight);
          end;
        end;
      end;
    end;
  end;
  LBottom := ClientHeight - ScalePx(C_PANE_PADDING);
  for LIndex := FItems.Count - 1 downto 0 do
  begin
    if (FItems[LIndex].Parent = C_NAV_NO_ITEM) and FItems[LIndex].Footer then
    begin
      Dec(LBottom, LHeight);
      Place(LIndex, LBottom);
    end;
  end;
  SetLength(AOrder, LCount);
  SetLength(ARects, LCount);
end;

function TNavPane.ItemAt(AX: Integer; AY: Integer): Integer;
var
  LIndex: Integer;
  LOrder: TArray<Integer>;
  LRects: TArray<TRect>;
begin
  Result := C_NAV_NO_ITEM;
  BuildLayout(LOrder, LRects);
  // Alta sabitlenen öğeler listenin üzerinde durur; bu yüzden sondan başa bakılır.
  for LIndex := High(LOrder) downto 0 do
  begin
    if (Result = C_NAV_NO_ITEM) and LRects[LIndex].Contains(Point(AX, AY)) then
      Result := LOrder[LIndex];
  end;
end;

procedure TNavPane.DrawItem(AIndex: Integer; const ARect: TRect);
var
  LBar: TRect;
  LChevron: string;
  LIndent: Integer;
  LItem: TNavItem;
  LPill: TRect;
  LRadius: Integer;
  LText: TRect;
begin
  LItem := FItems[AIndex];
  LPill := ARect;
  LPill.Inflate(-ScalePx(C_ITEM_INSET_X), -ScalePx(C_ITEM_INSET_Y));
  LRadius := ScalePx(C_ITEM_RADIUS);
  LIndent := 0;
  // Daraltılmış menüde alt öğeler az bir girintiyle çizilir; üst düzey öğelerden ayırt edilsin.
  if (LItem.Parent <> C_NAV_NO_ITEM) and (FFilter = '') then
  begin
    if FCompact then
      LIndent := ScalePx(C_CHILD_INDENT_COMPACT)
    else
      LIndent := ScalePx(C_CHILD_INDENT);
  end;
  // Zemin: alta sabit öğeler listenin üzerine çizildiği için her öğe kendi zeminini boyar.
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := C_NAV_COLOR_PANE;
  Canvas.FillRect(ARect);
  if (AIndex = FSelected) or ((AIndex = FHot) and not LItem.Disabled) then
  begin
    if AIndex = FSelected then
      Canvas.Brush.Color := C_NAV_COLOR_SELECTED
    else
      Canvas.Brush.Color := C_NAV_COLOR_HOT;
    Canvas.Pen.Color := Canvas.Brush.Color;
    Canvas.RoundRect(LPill.Left, LPill.Top, LPill.Right, LPill.Bottom, LRadius, LRadius);
  end;
  if AIndex = FSelected then
  begin
    LBar := Rect(LPill.Left, 0, LPill.Left + ScalePx(C_BAR_WIDTH), ScalePx(C_BAR_HEIGHT));
    LBar.Offset(0, LPill.Top + (LPill.Height - LBar.Height) div 2);
    Canvas.Brush.Color := C_NAV_COLOR_ACCENT;
    Canvas.Pen.Color   := C_NAV_COLOR_ACCENT;
    Canvas.RoundRect(LBar.Left, LBar.Top, LBar.Right, LBar.Bottom, ScalePx(C_BAR_WIDTH), ScalePx(C_BAR_WIDTH));
  end;
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Color  := C_NAV_COLOR_TEXT;
  if LItem.Disabled then
    Canvas.Font.Color := C_NAV_COLOR_DISABLED;
  if LItem.Glyph <> '' then
  begin
    Canvas.Font.Name   := IconFontName;
    Canvas.Font.Height := -ScalePx(C_GLYPH_SIZE);
    LText := Rect(LPill.Left + ScalePx(C_GLYPH_LEFT) + LIndent, LPill.Top, LPill.Right, LPill.Bottom);
    DrawText(Canvas.Handle, PChar(LItem.Glyph), Length(LItem.Glyph), LText,
      DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX);
  end;
  if LItem.Expandable and not FCompact then
  begin
    if LItem.Expanded then
      LChevron := C_GLYPH_CHEVRON_UP
    else
      LChevron := C_GLYPH_CHEVRON_DOWN;
    Canvas.Font.Name   := IconFontName;
    Canvas.Font.Height := -ScalePx(C_CHEVRON_SIZE);
    Canvas.Font.Color  := C_NAV_COLOR_SUBTLE;
    LText := Rect(LPill.Right - ScalePx(C_CHEVRON_RIGHT), LPill.Top, LPill.Right, LPill.Bottom);
    DrawText(Canvas.Handle, PChar(LChevron), Length(LChevron), LText, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX);
    Canvas.Font.Color := C_NAV_COLOR_TEXT;
    if LItem.Disabled then
      Canvas.Font.Color := C_NAV_COLOR_DISABLED;
  end;
  if not FCompact then
  begin
    Canvas.Font.Name   := Font.Name;
    Canvas.Font.Height := -ScalePx(C_TEXT_SIZE);
    LText := Rect(LPill.Left + ScalePx(C_TEXT_LEFT) + LIndent, LPill.Top, LPill.Right - ScalePx(C_CHEVRON_RIGHT),
      LPill.Bottom);
    DrawText(Canvas.Handle, PChar(LItem.Caption), Length(LItem.Caption), LText,
      DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
  end;
end;

procedure TNavPane.Paint;
var
  LIndex: Integer;
  LOrder: TArray<Integer>;
  LRects: TArray<TRect>;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := C_NAV_COLOR_PANE;
  Canvas.FillRect(ClientRect);
  BuildLayout(LOrder, LRects);
  for LIndex := 0 to High(LOrder) do
    DrawItem(LOrder[LIndex], LRects[LIndex]);
end;

procedure TNavPane.WMEraseBkgnd(var AMessage: TWMEraseBkgnd);
begin
  // Zemin Paint içinde boyanır; ayrıca silmek titremeye yol açar.
  AMessage.Result := 1;
end;

procedure TNavPane.CMMouseLeave(var AMessage: TMessage);
begin
  inherited;
  if FHot <> C_NAV_NO_ITEM then
  begin
    FHot := C_NAV_NO_ITEM;
    Invalidate;
  end;
end;

procedure TNavPane.MouseMove(Shift: TShiftState; X: Integer; Y: Integer);
var
  LHot: Integer;
begin
  inherited;
  LHot := ItemAt(X, Y);
  if LHot <> FHot then
  begin
    FHot := LHot;
    // Daraltılmış menüde öğenin adı ipucu olarak gösterilir.
    Application.CancelHint;
    Hint     := ItemCaption(LHot);
    ShowHint := FCompact and (LHot <> C_NAV_NO_ITEM);
    Invalidate;
  end;
end;

procedure TNavPane.MouseDown(Button: TMouseButton; Shift: TShiftState; X: Integer; Y: Integer);
var
  LIndex: Integer;
  LItem: TNavItem;
  LWasCompact: Boolean;
begin
  inherited;
  LIndex := ItemAt(X, Y);
  if (Button <> mbLeft) or (LIndex = C_NAV_NO_ITEM) then
    Exit;
  LItem := FItems[LIndex];
  // Tıklanamayan öğe (ör. yetkisiz form) seçilmez, açılmaz.
  if LItem.Disabled then
    Exit;
  // Daraltılmış menüde açılır öğeye tıklamak önce menüyü genişletir; öğe zaten açıksa açık kalır.
  LWasCompact := FCompact;
  if FCompact and LItem.Expandable and Assigned(FOnRestore) then
    FOnRestore(Self);
  if LItem.Expandable and LWasCompact and LItem.Expanded then
    Invalidate
  else if LItem.Expandable then
  begin
    // Açılırken olay, alt öğeler görünmeden önce tetiklenir; işleyici alt öğeleri ekleyebilir.
    if not LItem.Expanded and Assigned(FOnExpand) then
      FOnExpand(Self, LIndex, LItem.Tag);
    SetExpanded(LIndex, not LItem.Expanded);
  end
  else
  begin
    FSelected := LIndex;
    Invalidate;
    if Assigned(FOnSelect) then
      FOnSelect(Self, LIndex, LItem.Tag);
  end;
end;

function TNavPane.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
var
  LCount: Integer;
  LFooter: Integer;
  LIndex: Integer;
  LMax: Integer;
  LOrder: TArray<Integer>;
  LRects: TArray<TRect>;
begin
  BuildLayout(LOrder, LRects);
  LCount  := 0;
  LFooter := 0;
  for LIndex := 0 to High(LOrder) do
  begin
    if FItems[LOrder[LIndex]].Footer then
      Inc(LFooter)
    else
      Inc(LCount);
  end;
  // Kaydırılabilecek en büyük miktar: liste, alttaki sabit öğelerin üstünde kalan alana sığmıyorsa.
  LMax := Max(0, LCount * ScalePx(C_ITEM_HEIGHT) + 2 * ScalePx(C_PANE_PADDING) -
    (ClientHeight - LFooter * ScalePx(C_ITEM_HEIGHT)));
  if WheelDelta > 0 then
    FScroll := Max(0, FScroll - ScalePx(C_WHEEL_STEP))
  else
    FScroll := Min(LMax, FScroll + ScalePx(C_WHEEL_STEP));
  Invalidate;
  Result := True;
end;

{ TNavCardView }

constructor TNavCardView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle   := ControlStyle + [csOpaque];
  DoubleBuffered := True;
  FHot           := C_NAV_NO_ITEM;
  Color          := C_NAV_COLOR_CONTENT;
end;

function TNavCardView.ScalePx(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, C_BASE_PPI);
end;

procedure TNavCardView.SetCards(const ACards: TArray<TNavCard>);
begin
  FCards  := Copy(ACards);
  FHot    := C_NAV_NO_ITEM;
  FScroll := 0;
  Invalidate;
end;

procedure TNavCardView.SetValue(AIndex: Integer; const AValue: string);
begin
  if (AIndex < 0) or (AIndex > High(FCards)) then
    Exit;
  FCards[AIndex].Value := AValue;
  Invalidate;
end;

function TNavCardView.Columns: Integer;
begin
  Result := Max(1, (ClientWidth + ScalePx(C_CARD_GAP)) div (ScalePx(C_CARD_WIDTH) + ScalePx(C_CARD_GAP)));
end;

// Kartlar satırı doldurur; sağ kenarları grup başlığının çizgisiyle hizalıdır.
function TNavCardView.CardWidth: Integer;
begin
  Result := (ClientWidth - (Columns - 1) * ScalePx(C_CARD_GAP)) div Columns;
end;

procedure TNavCardView.SetFilter(const AValue: string);
begin
  if FFilter = AValue then
    Exit;
  FFilter := AValue;
  FHot    := C_NAV_NO_ITEM;
  FScroll := 0;
  Invalidate;
end;

function TNavCardView.IsShown(const ACard: TNavCard): Boolean;
begin
  if FFilter = '' then
    Result := ACard.Show = csAlways
  else
    Result := (ACard.Show <> csNever) and ContainsText(ACard.Title, FFilter);
end;

function TNavCardView.Slots: TArray<TNavCardSlot>;
var
  LColumn: Integer;
  LGroup: string;
  LIndex: Integer;
  LSlot: TNavCardSlot;
  LTop: Integer;
begin
  Result  := nil;
  LGroup  := '';
  LColumn := 0;
  LTop    := -FScroll;
  for LIndex := 0 to High(FCards) do
  begin
    if IsShown(FCards[LIndex]) then
    begin
      LSlot       := Default(TNavCardSlot);
      LSlot.Index := LIndex;
      if FCards[LIndex].Group <> LGroup then
      begin
        // Yeni grup: önceki grubun son satırının altına geçilir.
        if Length(Result) > 0 then
          LTop := Result[High(Result)].Bounds.Bottom + ScalePx(C_CARD_GAP) + ScalePx(C_CARD_GROUP_GAP);
        LGroup  := FCards[LIndex].Group;
        LColumn := 0;
        LSlot.Heading := Rect(0, LTop, ClientWidth, LTop + ScalePx(C_CARD_GROUP_HEIGHT));
        LTop := LSlot.Heading.Bottom;
      end
      else if LColumn = Columns then
      begin
        LColumn := 0;
        LTop    := LTop + ScalePx(C_CARD_HEIGHT) + ScalePx(C_CARD_GAP);
      end;
      LSlot.Bounds := Bounds(LColumn * (CardWidth + ScalePx(C_CARD_GAP)), LTop, CardWidth, ScalePx(C_CARD_HEIGHT));
      Inc(LColumn);
      Result := Result + [LSlot];
    end;
  end;
end;

function TNavCardView.ContentHeight: Integer;
var
  LSlots: TArray<TNavCardSlot>;
begin
  Result := 0;
  LSlots := Slots;
  if Length(LSlots) > 0 then
    Result := LSlots[High(LSlots)].Bounds.Bottom + FScroll;
end;

function TNavCardView.MaxScroll: Integer;
begin
  Result := Max(0, ContentHeight - ClientHeight);
end;

function TNavCardView.CardAt(AX: Integer; AY: Integer): Integer;
var
  LSlot: TNavCardSlot;
begin
  Result := C_NAV_NO_ITEM;
  for LSlot in Slots do
  begin
    if not FCards[LSlot.Index].Disabled and LSlot.Bounds.Contains(Point(AX, AY)) then
      Result := LSlot.Index;
  end;
end;

procedure TNavCardView.Resize;
begin
  inherited;
  // Alan büyüdüyse kaydırma, son satırın altında boşluk bırakmayacak kadar geri alınır.
  if FScroll > 0 then
    FScroll := Min(FScroll, MaxScroll);
  Invalidate;
end;

procedure TNavCardView.PaintText(const AText: string; const ABounds: TRect; AFlags: Cardinal);
var
  LBounds: TRect;
begin
  LBounds := ABounds;
  DrawText(Canvas.Handle, PChar(AText), Length(AText), LBounds,
    DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX or AFlags);
end;

procedure TNavCardView.PaintCard(const ASlot: TNavCardSlot);
var
  LBounds: TRect;
  LCard: TNavCard;
  LText: TRect;
begin
  LCard   := FCards[ASlot.Index];
  LBounds := ASlot.Bounds;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := C_NAV_COLOR_CARD;
  if ASlot.Index = FHot then
    Canvas.Pen.Color := C_NAV_COLOR_ACCENT
  else
    Canvas.Pen.Color := C_NAV_COLOR_BORDER;
  Canvas.RoundRect(LBounds.Left, LBounds.Top, LBounds.Right, LBounds.Bottom, ScalePx(C_CARD_RADIUS),
    ScalePx(C_CARD_RADIUS));
  Canvas.Brush.Style := bsClear;
  LText := Rect(LBounds.Left + ScalePx(C_CARD_PADDING), LBounds.Top, LBounds.Right - ScalePx(C_CARD_PADDING),
    LBounds.Bottom);
  Canvas.Font.Name   := TNavPane.IconFontName;
  Canvas.Font.Height := -ScalePx(C_CARD_GLYPH_SIZE);
  Canvas.Font.Color  := IfThen(LCard.Disabled, C_NAV_COLOR_DISABLED, C_NAV_COLOR_ACCENT);
  PaintText(LCard.Glyph, LText, DT_LEFT);
  if LCard.Disabled then
  begin
    Canvas.Font.Height := -ScalePx(C_CARD_LOCK_SIZE);
    PaintText(C_GLYPH_LOCK, LText, DT_RIGHT);
    LText.Right := LText.Right - ScalePx(C_CARD_LOCK_SIZE) - ScalePx(C_CARD_VALUE_GAP);
  end;
  Canvas.Font.Name := Font.Name;
  if not LCard.Disabled and (LCard.Value <> '') then
  begin
    Canvas.Font.Height := -ScalePx(C_CARD_VALUE_SIZE);
    Canvas.Font.Style  := [fsBold];
    Canvas.Font.Color  := C_NAV_COLOR_SUBTLE;
    PaintText(LCard.Value, LText, DT_RIGHT);
    LText.Right := LText.Right - Canvas.TextWidth(LCard.Value) - ScalePx(C_CARD_VALUE_GAP);
    Canvas.Font.Style  := [];
  end;
  Canvas.Font.Height := -ScalePx(C_CARD_TITLE_SIZE);
  Canvas.Font.Color  := IfThen(LCard.Disabled, C_NAV_COLOR_DISABLED, C_NAV_COLOR_TEXT);
  LText.Left := LBounds.Left + ScalePx(C_CARD_TEXT_LEFT);
  PaintText(LCard.Title, LText, DT_LEFT);
end;

// Grup başlığı: ad ve sağında satırın sonuna kadar ince çizgi.
procedure TNavCardView.PaintHeading(const AText: string; const ABounds: TRect);
var
  LLeft: Integer;
begin
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Name   := Font.Name;
  Canvas.Font.Height := -ScalePx(C_CARD_GROUP_SIZE);
  Canvas.Font.Style  := [fsBold];
  Canvas.Font.Color  := C_NAV_COLOR_TEXT;
  PaintText(AText, ABounds, DT_LEFT);
  LLeft := ABounds.Left + Canvas.TextWidth(AText) + ScalePx(C_CARD_GROUP_LINE);
  Canvas.Font.Style := [];
  if LLeft < ABounds.Right then
  begin
    Canvas.Pen.Color := C_NAV_COLOR_BORDER;
    Canvas.MoveTo(LLeft, ABounds.CenterPoint.Y);
    Canvas.LineTo(ABounds.Right, ABounds.CenterPoint.Y);
  end;
end;

procedure TNavCardView.Paint;
var
  LSlot: TNavCardSlot;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := C_NAV_COLOR_CONTENT;
  Canvas.FillRect(ClientRect);
  for LSlot in Slots do
  begin
    if not LSlot.Heading.IsEmpty then
      PaintHeading(FCards[LSlot.Index].Group, LSlot.Heading);
    PaintCard(LSlot);
  end;
end;

procedure TNavCardView.WMEraseBkgnd(var AMessage: TWMEraseBkgnd);
begin
  AMessage.Result := 1;
end;

procedure TNavCardView.CMMouseLeave(var AMessage: TMessage);
begin
  inherited;
  if FHot <> C_NAV_NO_ITEM then
  begin
    FHot := C_NAV_NO_ITEM;
    Invalidate;
  end;
end;

procedure TNavCardView.MouseMove(Shift: TShiftState; X: Integer; Y: Integer);
var
  LHot: Integer;
begin
  inherited;
  LHot := CardAt(X, Y);
  if LHot <> FHot then
  begin
    FHot := LHot;
    if LHot = C_NAV_NO_ITEM then
      Cursor := crDefault
    else
      Cursor := crHandPoint;
    Invalidate;
  end;
end;

procedure TNavCardView.MouseDown(Button: TMouseButton; Shift: TShiftState; X: Integer; Y: Integer);
var
  LIndex: Integer;
begin
  inherited;
  LIndex := CardAt(X, Y);
  if (Button = mbLeft) and (LIndex <> C_NAV_NO_ITEM) and Assigned(FOnCardClick) then
    FOnCardClick(Self, FCards[LIndex].Tag);
end;

function TNavCardView.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  if WheelDelta > 0 then
    FScroll := Max(0, FScroll - ScalePx(C_WHEEL_STEP))
  else
    FScroll := Min(MaxScroll, FScroll + ScalePx(C_WHEEL_STEP));
  Invalidate;
  Result := True;
end;

{ TNavHeader }

constructor TNavHeader.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle   := ControlStyle + [csOpaque];
  DoubleBuffered := True;
  Color          := C_NAV_COLOR_PANE;
  FEdit               := TEdit.Create(Self);
  FEdit.Parent        := Self;
  FEdit.BorderStyle   := bsNone;
  // Kutu bu denetimin çizdiği çerçevenin içinde durur; rengi stilden değil karttan gelir.
  FEdit.StyleElements := [];
  FEdit.Color         := C_NAV_COLOR_CARD;
  FEdit.Font.Color    := C_NAV_COLOR_TEXT;
  FEdit.OnChange      := EditChange;
end;

function TNavHeader.ScalePx(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, C_BASE_PPI);
end;

procedure TNavHeader.EditChange(Sender: TObject);
begin
  if Assigned(FOnSearch) then
    FOnSearch(Self);
end;

function TNavHeader.GetSearchHint: string;
begin
  Result := FEdit.TextHint;
end;

procedure TNavHeader.SetSearchHint(const AValue: string);
begin
  FEdit.TextHint := AValue;
end;

function TNavHeader.GetSearchText: string;
begin
  Result := FEdit.Text;
end;

procedure TNavHeader.ClearSearch;
begin
  if FEdit.Text <> '' then
    FEdit.Text := '';
end;

procedure TNavHeader.SetPath(const APath: TArray<string>);
begin
  FPath := Copy(APath);
  Invalidate;
end;

// Menü düğmesi şeridin yüksekliğine göre dikeyde ortalanır (ekranı kaplayan pencerede başlık çubuğu
// birkaç piksel daha kısadır).
function TNavHeader.MenuRect: TRect;
var
  LTop: Integer;
begin
  LTop   := Max(0, (ClientHeight - ScalePx(C_HEADER_MENU_SIZE)) div 2);
  Result := Rect(ScalePx(C_HEADER_MENU_INSET), LTop, ScalePx(C_HEADER_MENU_INSET) + ScalePx(C_HEADER_MENU_SIZE),
    LTop + ScalePx(C_HEADER_MENU_SIZE));
end;

// Arama kutusu şeridin ortasında durur; dar pencerede yol metnini örtmemek için sağa kayar ve daralır.
function TNavHeader.SearchRect: TRect;
var
  LLeft: Integer;
  LRight: Integer;
  LTop: Integer;
begin
  LLeft  := Max((ClientWidth - ScalePx(C_SEARCH_WIDTH)) div 2, ScalePx(C_SEARCH_MIN_LEFT));
  LRight := ClientWidth - ScalePx(C_HEADER_PADDING);
  // Kullanıcı alanı ya da gösterge varsa arama kutusu onlara kadar uzanabilir.
  if BadgesLeft >= 0 then
    LRight := BadgesLeft - ScalePx(C_HEADER_GAP)
  else if FUserName <> '' then
    LRight := UserRect.Left - ScalePx(C_HEADER_GAP);
  LRight := Min(LLeft + ScalePx(C_SEARCH_WIDTH), LRight);
  LTop   := (ClientHeight - ScalePx(C_SEARCH_HEIGHT)) div 2;
  Result := Rect(LLeft, LTop, LRight, LTop + ScalePx(C_SEARCH_HEIGHT));
end;

// Kullanıcı alanı: şeridin sağında ikon + ad. Ad uzunsa C_USER_MAX_TEXT genişliğinde kesilir.
function TNavHeader.UserRect: TRect;
var
  LTop: Integer;
  LWidth: Integer;
begin
  Result := TRect.Empty;
  if (FUserName = '') or not HandleAllocated then
    Exit;
  Canvas.Font.Name   := Font.Name;
  Canvas.Font.Height := -ScalePx(C_TEXT_SIZE);
  Canvas.Font.Style  := [];
  LWidth := 2 * ScalePx(C_USER_PADDING) + ScalePx(C_USER_ICON_SIZE) + ScalePx(C_HEADER_GAP) +
    Min(Canvas.TextWidth(FUserName), ScalePx(C_USER_MAX_TEXT));
  LTop   := Max(0, (ClientHeight - ScalePx(C_HEADER_MENU_SIZE)) div 2);
  Result := Rect(ClientWidth - ScalePx(C_HEADER_PADDING) - LWidth, LTop, ClientWidth - ScalePx(C_HEADER_PADDING),
    LTop + ScalePx(C_HEADER_MENU_SIZE));
end;

// Gösterge: kullanıcı alanının solunda (kullanıcı yoksa sağ kenarda) kare düğme. Görünen göstergeler sağdan
// sola dizilir: bildirimler kullanıcı alanına en yakındır, mesajlar onun solundadır.
function TNavHeader.BadgeRect(ABadge: TNavHeaderBadge): TRect;
var
  LKind: TNavHeaderBadge;
  LRight: Integer;
  LTop: Integer;
  LUser: TRect;
begin
  Result := TRect.Empty;
  if not FBadgeVisible[ABadge] or not HandleAllocated then
    Exit;
  LUser := UserRect;
  if LUser.IsEmpty then
    LRight := ClientWidth - ScalePx(C_HEADER_PADDING)
  else
    LRight := LUser.Left - ScalePx(C_HEADER_GAP);
  LTop := Max(0, (ClientHeight - ScalePx(C_HEADER_MENU_SIZE)) div 2);
  for LKind := High(TNavHeaderBadge) downto Low(TNavHeaderBadge) do
  begin
    if FBadgeVisible[LKind] then
    begin
      if LKind = ABadge then
        Result := Rect(LRight - ScalePx(C_HEADER_MENU_SIZE), LTop, LRight, LTop + ScalePx(C_HEADER_MENU_SIZE));
      LRight := LRight - ScalePx(C_HEADER_MENU_SIZE) - ScalePx(C_BADGE_GAP);
    end;
  end;
end;

// Görünen göstergelerin en solu (gösterge yoksa -1): arama kutusu ve sayfa yolu buraya kadar uzanır.
function TNavHeader.BadgesLeft: Integer;
var
  LKind: TNavHeaderBadge;
  LRect: TRect;
begin
  Result := -1;
  for LKind := Low(TNavHeaderBadge) to High(TNavHeaderBadge) do
  begin
    LRect := BadgeRect(LKind);
    if not LRect.IsEmpty and ((Result < 0) or (LRect.Left < Result)) then
      Result := LRect.Left;
  end;
end;

function TNavHeader.BadgeAt(const APoint: TPoint; out ABadge: TNavHeaderBadge): Boolean;
var
  LKind: TNavHeaderBadge;
begin
  Result := False;
  ABadge := Low(TNavHeaderBadge);
  for LKind := Low(TNavHeaderBadge) to High(TNavHeaderBadge) do
  begin
    if not Result and BadgeRect(LKind).Contains(APoint) then
    begin
      ABadge := LKind;
      Result := True;
    end;
  end;
end;

procedure TNavHeader.SetBadge(ABadge: TNavHeaderBadge; AVisible: Boolean; ACount: Integer; const AHint: string);
begin
  if (FBadgeVisible[ABadge] = AVisible) and (FBadgeCount[ABadge] = ACount) and (FBadgeHint[ABadge] = AHint) then
    Exit;
  FBadgeVisible[ABadge] := AVisible;
  FBadgeCount[ABadge]   := ACount;
  FBadgeHint[ABadge]    := AHint;
  PlaceEdit;
  Invalidate;
end;

procedure TNavHeader.SetUser(const AName: string; AIconID: Integer; const AHint: string);
begin
  FUserName   := AName;
  FUserIconID := AIconID;
  FUserHint   := AHint;
  PlaceEdit;
  Invalidate;
end;

procedure TNavHeader.PlaceEdit;
var
  LRect: TRect;
begin
  LRect := SearchRect;
  // Kutuya yer kalmadıysa arama gizlenir.
  FEdit.Visible := LRect.Width >= ScalePx(C_SEARCH_MIN_WIDTH);
  FEdit.SetBounds(LRect.Left + ScalePx(C_HEADER_PADDING), LRect.Top + (LRect.Height - FEdit.Height) div 2,
    Max(0, LRect.Width - ScalePx(C_HEADER_PADDING) - ScalePx(C_SEARCH_GLYPH_AREA)), FEdit.Height);
end;

// Başlık çubuğu DWM'in "cam" alanıdır: orada çift tamponsuz çizilen pikseller saydam kalır. VCL çift
// tamponlu denetimleri opak tamponla çizer (TWinControl.WMPaint); arama kutusu da bu yüzden çift tamponludur.
procedure TNavHeader.SetTitleBarMode(AValue: Boolean);
begin
  FTitleBarMode := AValue;
  if FTitleBarMode then
    FEdit.DoubleBuffered := True;
  Invalidate;
end;

procedure TNavHeader.Resize;
begin
  inherited;
  PlaceEdit;
  Invalidate;
end;

// Yol: basamaklar arasında ok, sonuncusu kalın. Sığmayan basamak üç noktayla kesilir.
procedure TNavHeader.PaintPath(ALimit: Integer);
var
  LGlyph: string;
  LIndex: Integer;
  LText: TRect;
begin
  LGlyph := C_GLYPH_CHEVRON_RIGHT;
  LText  := Rect(ScalePx(C_HEADER_TEXT_LEFT), 0, ALimit, ClientHeight);
  for LIndex := 0 to High(FPath) do
  begin
    if (LIndex > 0) and (LText.Left < ALimit) then
    begin
      Canvas.Font.Name   := TNavPane.IconFontName;
      Canvas.Font.Height := -ScalePx(C_CHEVRON_SIZE);
      Canvas.Font.Color  := C_NAV_COLOR_SUBTLE;
      DrawText(Canvas.Handle, PChar(LGlyph), Length(LGlyph), LText, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX);
      LText.Left := LText.Left + ScalePx(C_CHEVRON_SIZE) + ScalePx(C_HEADER_GAP);
    end;
    Canvas.Font.Name   := Font.Name;
    Canvas.Font.Height := -ScalePx(C_TEXT_SIZE);
    Canvas.Font.Color  := C_NAV_COLOR_SUBTLE;
    if LIndex = High(FPath) then
    begin
      Canvas.Font.Style := [fsBold];
      Canvas.Font.Color := C_NAV_COLOR_TEXT;
    end;
    if LText.Left < ALimit then
      DrawText(Canvas.Handle, PChar(FPath[LIndex]), Length(FPath[LIndex]), LText,
        DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
    LText.Left := LText.Left + Canvas.TextWidth(FPath[LIndex]) + ScalePx(C_HEADER_GAP);
  end;
  Canvas.Font.Style := [];
end;

procedure TNavHeader.Paint;
var
  LBadges: array[TNavHeaderBadge] of TRect;
  LBadgesLeft: Integer;
  LGlyph: string;
  LKind: TNavHeaderBadge;
  LIcon: TRect;
  LLimit: Integer;
  LRadius: Integer;
  LRect: TRect;
  LText: TRect;
  LUser: TRect;
begin
  // Kullanıcı alanı ölçülürken yazı tipi değişir; bu yüzden çizimden önce hesaplanır.
  LUser := UserRect;
  for LKind := Low(TNavHeaderBadge) to High(TNavHeaderBadge) do
    LBadges[LKind] := BadgeRect(LKind);
  LBadgesLeft := BadgesLeft;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := C_NAV_COLOR_PANE;
  Canvas.FillRect(ClientRect);
  LRadius := ScalePx(C_ITEM_RADIUS);
  // Menü düğmesi
  LRect := MenuRect;
  if FHotMenu then
  begin
    Canvas.Brush.Color := C_NAV_COLOR_HOT;
    Canvas.Pen.Color   := C_NAV_COLOR_HOT;
    Canvas.RoundRect(LRect.Left, LRect.Top, LRect.Right, LRect.Bottom, LRadius, LRadius);
  end;
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Name   := TNavPane.IconFontName;
  Canvas.Font.Height := -ScalePx(C_GLYPH_SIZE);
  Canvas.Font.Style  := [];
  Canvas.Font.Color  := C_NAV_COLOR_TEXT;
  LGlyph := C_GLYPH_MENU;
  DrawText(Canvas.Handle, PChar(LGlyph), Length(LGlyph), LRect,
    DT_SINGLELINE or DT_VCENTER or DT_CENTER or DT_NOPREFIX);
  // Arama kutusu
  LLimit := ClientWidth - ScalePx(C_HEADER_PADDING);
  if LBadgesLeft >= 0 then
    LLimit := LBadgesLeft - ScalePx(C_HEADER_GAP)
  else if not LUser.IsEmpty then
    LLimit := LUser.Left - ScalePx(C_HEADER_GAP);
  if FEdit.Visible then
  begin
    LRect  := SearchRect;
    LLimit := LRect.Left - ScalePx(C_HEADER_GAP);
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := C_NAV_COLOR_CARD;
    Canvas.Pen.Color   := C_NAV_COLOR_BORDER;
    Canvas.RoundRect(LRect.Left, LRect.Top, LRect.Right, LRect.Bottom, LRadius, LRadius);
    Canvas.Brush.Style := bsClear;
    Canvas.Font.Height := -ScalePx(C_SEARCH_GLYPH_SIZE);
    Canvas.Font.Color  := C_NAV_COLOR_SUBTLE;
    LGlyph := C_GLYPH_SEARCH;
    LText  := Rect(LRect.Right - ScalePx(C_SEARCH_GLYPH_AREA), LRect.Top, LRect.Right, LRect.Bottom);
    DrawText(Canvas.Handle, PChar(LGlyph), Length(LGlyph), LText,
      DT_SINGLELINE or DT_VCENTER or DT_CENTER or DT_NOPREFIX);
  end;
  PaintPath(LLimit);
  // Göstergeler: simge; okunmamış varsa sağ üst köşesinde vurgu renginde sayı
  for LKind := Low(TNavHeaderBadge) to High(TNavHeaderBadge) do
  begin
    if not LBadges[LKind].IsEmpty then
      PaintBadge(LKind, LBadges[LKind], LRadius);
  end;
  // Kullanıcı: ikon (yoksa kişi simgesi) + ad
  if not LUser.IsEmpty then
  begin
    if FHotUser then
    begin
      Canvas.Brush.Style := bsSolid;
      Canvas.Brush.Color := C_NAV_COLOR_HOT;
      Canvas.Pen.Color   := C_NAV_COLOR_HOT;
      Canvas.RoundRect(LUser.Left, LUser.Top, LUser.Right, LUser.Bottom, LRadius, LRadius);
    end;
    Canvas.Brush.Style := bsClear;
    LIcon := Rect(0, 0, ScalePx(C_USER_ICON_SIZE), ScalePx(C_USER_ICON_SIZE));
    LIcon.Offset(LUser.Left + ScalePx(C_USER_PADDING), LUser.Top + (LUser.Height - LIcon.Height) div 2);
    if TIconLibrary.IsLoaded and (FUserIconID > 0) and (FUserIconID < TIconLibrary.Count) then
      TIconLibrary.Collection.Draw(Canvas, LIcon, FUserIconID, True)
    else
    begin
      Canvas.Font.Name   := TNavPane.IconFontName;
      Canvas.Font.Height := -ScalePx(C_GLYPH_SIZE);
      Canvas.Font.Color  := C_NAV_COLOR_TEXT;
      LGlyph := C_GLYPH_CONTACT;
      DrawText(Canvas.Handle, PChar(LGlyph), Length(LGlyph), LIcon,
        DT_SINGLELINE or DT_VCENTER or DT_CENTER or DT_NOPREFIX);
    end;
    Canvas.Brush.Style := bsClear;
    Canvas.Font.Name   := Font.Name;
    Canvas.Font.Height := -ScalePx(C_TEXT_SIZE);
    Canvas.Font.Color  := C_NAV_COLOR_TEXT;
    LText := Rect(LIcon.Right + ScalePx(C_HEADER_GAP), LUser.Top, LUser.Right - ScalePx(C_USER_PADDING), LUser.Bottom);
    DrawText(Canvas.Handle, PChar(FUserName), Length(FUserName), LText,
      DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
  end;
end;

procedure TNavHeader.WMEraseBkgnd(var AMessage: TWMEraseBkgnd);
begin
  AMessage.Result := 1;
end;

procedure TNavHeader.CMMouseLeave(var AMessage: TMessage);
begin
  inherited;
  if FHotMenu or FHotUser or FHotBadge then
  begin
    FHotMenu  := False;
    FHotUser  := False;
    FHotBadge := False;
    Invalidate;
  end;
end;

// Başlık çubuğunda: düğme, arama kutusu ve kullanıcı alanı dışındaki yerler fareyi alttaki pencereye
// bırakır; form orayı başlık sayar (sürükleme, çift tıklama, üst kenardan boyutlandırma).
procedure TNavHeader.WMNCHitTest(var AMessage: TWMNCHitTest);
var
  LBadge: TNavHeaderBadge;
  LPoint: TPoint;
begin
  inherited;
  if FTitleBarMode and not (csDesigning in ComponentState) then
  begin
    LPoint := ScreenToClient(Point(AMessage.XPos, AMessage.YPos));
    if not MenuRect.Contains(LPoint) and not SearchRect.Contains(LPoint) and not UserRect.Contains(LPoint) and
      not BadgeAt(LPoint, LBadge) then
      AMessage.Result := HTTRANSPARENT;
  end;
end;

procedure TNavHeader.MouseMove(Shift: TShiftState; X: Integer; Y: Integer);
var
  LHot: Boolean;
  LHotBadge: Boolean;
  LHotKind: TNavHeaderBadge;
  LHotUser: Boolean;
begin
  inherited;
  LHot      := MenuRect.Contains(Point(X, Y));
  LHotUser  := UserRect.Contains(Point(X, Y));
  LHotBadge := BadgeAt(Point(X, Y), LHotKind);
  if (LHot <> FHotMenu) or (LHotUser <> FHotUser) or (LHotBadge <> FHotBadge) or
    (LHotBadge and (LHotKind <> FHotBadgeKind)) then
  begin
    FHotMenu      := LHot;
    FHotUser      := LHotUser;
    FHotBadge     := LHotBadge;
    FHotBadgeKind := LHotKind;
    Application.CancelHint;
    if FHotBadge then
      Hint := FBadgeHint[FHotBadgeKind]
    else
      Hint := FUserHint;
    ShowHint := (FHotUser or FHotBadge) and (Hint <> '');
    Invalidate;
  end;
end;

procedure TNavHeader.MouseDown(Button: TMouseButton; Shift: TShiftState; X: Integer; Y: Integer);
var
  LBadge: TNavHeaderBadge;
begin
  inherited;
  if (Button = mbLeft) and MenuRect.Contains(Point(X, Y)) and Assigned(FOnMenuClick) then
    FOnMenuClick(Self)
  else if (Button = mbLeft) and UserRect.Contains(Point(X, Y)) and Assigned(FOnUserClick) then
    FOnUserClick(Self)
  else if (Button = mbLeft) and BadgeAt(Point(X, Y), LBadge) and Assigned(FOnBadgeClick) then
    FOnBadgeClick(Self, LBadge);
end;

// Gösterge: simge; sayı > 0 ise sağ üst köşesinde vurgu renginde sayı dairesi.
procedure TNavHeader.PaintBadge(ABadge: TNavHeaderBadge; const ARect: TRect; ARadius: Integer);
var
  LCount: string;
  LCountRect: TRect;
  LGlyph: string;
  LGlyphRect: TRect;
begin
  if FHotBadge and (FHotBadgeKind = ABadge) then
  begin
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := C_NAV_COLOR_HOT;
    Canvas.Pen.Color   := C_NAV_COLOR_HOT;
    Canvas.RoundRect(ARect.Left, ARect.Top, ARect.Right, ARect.Bottom, ARadius, ARadius);
  end;
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Name   := TNavPane.IconFontName;
  Canvas.Font.Height := -ScalePx(C_GLYPH_SIZE);
  Canvas.Font.Style  := [];
  Canvas.Font.Color  := C_NAV_COLOR_TEXT;
  LGlyph     := C_BADGE_GLYPHS[ABadge];
  LGlyphRect := ARect;
  DrawText(Canvas.Handle, PChar(LGlyph), Length(LGlyph), LGlyphRect,
    DT_SINGLELINE or DT_VCENTER or DT_CENTER or DT_NOPREFIX);
  if FBadgeCount[ABadge] > 0 then
  begin
    if FBadgeCount[ABadge] > C_BADGE_COUNT_MAX then
      LCount := IntToStr(C_BADGE_COUNT_MAX) + '+'
    else
      LCount := IntToStr(FBadgeCount[ABadge]);
    Canvas.Font.Name   := Font.Name;
    Canvas.Font.Height := -ScalePx(C_BADGE_COUNT_FONT);
    Canvas.Font.Style  := [fsBold];
    LCountRect := Rect(0, 0, Max(ScalePx(C_BADGE_COUNT_SIZE), Canvas.TextWidth(LCount) + ScalePx(6)),
      ScalePx(C_BADGE_COUNT_SIZE));
    LCountRect.Offset(ARect.Right - LCountRect.Width - ScalePx(2), ARect.Top + ScalePx(2));
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := C_NAV_COLOR_ACCENT;
    Canvas.Pen.Color   := C_NAV_COLOR_ACCENT;
    Canvas.RoundRect(LCountRect.Left, LCountRect.Top, LCountRect.Right, LCountRect.Bottom,
      LCountRect.Height, LCountRect.Height);
    Canvas.Brush.Style := bsClear;
    Canvas.Font.Color  := C_NAV_COLOR_CARD;
    DrawText(Canvas.Handle, PChar(LCount), Length(LCount), LCountRect,
      DT_SINGLELINE or DT_VCENTER or DT_CENTER or DT_NOPREFIX);
    Canvas.Font.Style := [];
  end;
end;

{ TNavContentFrame }

constructor TNavContentFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csAcceptsControls, csOpaque];
  Color        := C_NAV_COLOR_PANE;
end;

function TNavContentFrame.ScalePx(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, C_BASE_PPI);
end;

// İçindeki paneller yuvarlak köşenin ve kenarlığın içinden başlar.
procedure TNavContentFrame.AdjustClientRect(var Rect: TRect);
begin
  inherited AdjustClientRect(Rect);
  Inc(Rect.Left, ScalePx(C_FRAME_PADDING));
  Inc(Rect.Top, ScalePx(C_FRAME_PADDING));
end;

procedure TNavContentFrame.Paint;
var
  LCorner: Integer;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := C_NAV_COLOR_PANE;
  Canvas.FillRect(ClientRect);
  // Kart sağa ve aşağıya pencerenin dışına taşar: yalnızca sol üst köşe ile sol ve üst kenarlık görünür.
  LCorner := 2 * ScalePx(C_FRAME_PADDING);
  Canvas.Brush.Color := C_NAV_COLOR_CONTENT;
  Canvas.Pen.Color   := C_NAV_COLOR_BORDER;
  Canvas.RoundRect(0, 0, ClientWidth + LCorner, ClientHeight + LCorner, LCorner, LCorner);
end;

procedure TNavContentFrame.Resize;
begin
  inherited;
  Invalidate;
end;

procedure TNavContentFrame.WMEraseBkgnd(var AMessage: TWMEraseBkgnd);
begin
  AMessage.Result := 1;
end;

end.
