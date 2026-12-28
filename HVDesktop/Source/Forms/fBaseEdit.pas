unit fBaseEdit;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.WinXCtrls,
  uApiClient,
  uLanguageTexts;

type
  TEditMode = (emEdit, emNew);

  /// Boyutlanan formda bir alanın tasarımdaki yatay yeri (İ9). Margin: kapsayıcısının sol kenar boşluğu.
  TEditLayoutItem = record
    Control: TControl;
    Margin: Integer;
    Left: Integer;
    Width: Integer;
    /// Resim ve çizim alanları (ikon önizlemesi) genişlemez, yalnızca yeri değişir.
    FixedWidth: Boolean;
    /// Başlığına göre boyutlanan etiket (AutoSize): genişliğine dokunulmaz, yalnızca yeri değişir. Tasarımdaki
    /// genişlik İngilizce metnindir; onunla orantılanırsa daha uzun olan çeviri kesilir.
    OwnWidth: Boolean;
  end;

  /// Kayıt giriş/düzenleme formlarının ortak atası. Standart işlemler burada yapılır:
  ///   - tema, dil ve düğme ikonları (TAppTheme, TLocalizer; düğmelerin Tag değeri CaptionID'dir),
  ///   - başlık, bilgi/hata satırı, bekleme göstergesi,
  ///   - New / Save / Delete / Cancel / Close düğmeleri ve davranışları,
  ///   - çok dilli formlarda Cancel yerine "Languages Details": bütün izinli dillerde ad ve ipucu girişi,
  ///   - değişiklik takibi ve kaydedilmemiş değişiklikle çıkarken onay,
  ///   - doğrulama, ardından kaydın ya da silmenin arka planda (arayüzü dondurmadan) yapılması,
  ///   - Ctrl+S ile kaydetme, Esc ile kapatma,
  ///   - açılışta ve yeni kayıtta imlecin ilk giriş alanına konması,
  ///   - Enter ile bir sonraki alana geçiş (düğmelerde Enter düğmeyi çalıştırır),
  ///   - pnlContent içindeki alanların sekme sırasının soldan sağa, yukarıdan aşağıya dizilmesi
  ///     (tasarımdaki TabOrder değerleri dikkate alınmaz; aynı satır sayılma payı C_ROW_TOLERANCE).
  ///
  /// Düğmeler:
  ///   New     boş bir kayıt açar (Mode = emNew)
  ///   Update  kaydeder: yeni kayıtta ekler, mevcut kayıtta günceller; form açık kalır
  ///   Delete  onay alıp kaydı siler ve formu kapatır
  ///   Cancel  yapılan değişiklikleri geri alır (kaydı yeniden yükler)
  ///   Close   formu kapatır
  ///
  /// Türetilen form alanlarını pnlContent içine yerleştirir ve şu metotları ezer:
  ///   FetchData     kaydı sunucudan okur; Mode = emNew ise bir şey yapmaz (ARKA PLAN thread'i)
  ///   LoadData      alanları doldurur; Mode = emNew ise boş kayıt hazırlar (ana thread)
  ///   ValidateData  girişleri denetler (ana thread)
  ///   CollectData   alanlardaki değerleri değişkenlere alır (ana thread)
  ///   SaveData      sunucu çağrısını yapar; Mode'a göre ekler ya da günceller (ARKA PLAN thread'i)
  ///   AfterSave     kayıt başarılı olunca çalışır; çağrıldığında Mode henüz değişmemiştir (ana thread)
  ///   DeleteData    silme çağrısını yapar (ARKA PLAN thread'i)
  ///   AfterDelete   silme başarılı olunca çalışır (ana thread)
  ///   AllowNew, AllowDelete  ilgili düğmelerin gösterilip gösterilmeyeceği
  ///
  /// Gömülü kullanım (EmbedIn): form pencere olarak değil, listenin yanındaki alanda açılır ve tek form
  /// kayıttan kayda yeniden kullanılır (OpenEmbedded). New düğmesi gizlenir (listedeki New kullanılır), Close
  /// başlığın sağına alınır. Form kendini serbest bırakmaz: Close ve Delete OnClosed ile, biten sunucu işlemi
  /// OnFinished ile bildirilir. Execute ile açılan formlarda hiçbir şey değişmez.
  TfrmBaseEdit = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblSubtitle: TLabel;
    aiBusy: TActivityIndicator;
    pnlInfo: TPanel;
    lblInfo: TLabel;
    pnlFooter: TPanel;
    btnNew: TButton;
    btnSave: TButton;
    btnDelete: TButton;
    btnCancel: TButton;
    btnClose: TButton;
    pnlContent: TPanel;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FormKeyPress(Sender: TObject; var Key: Char);
    procedure btnNewClick(Sender: TObject);
    procedure btnSaveClick(Sender: TObject);
    procedure btnDeleteClick(Sender: TObject);
    procedure btnCancelClick(Sender: TObject);
    procedure btnCloseClick(Sender: TObject);
  strict private
    FBaseMode: TEditMode;
    FBusy: Boolean;
    FChanged: Boolean;
    FFocusFirst: Boolean;
    FLoaded: Boolean;
    FLoading: Boolean;
    FMode: TEditMode;
    FModified: Boolean;
    FReady: Boolean;
    FRestoreFocus: TWinControl;
    /// Dil detayları: kayıttaki metin JSON'ları, izinli dillerdeki metinler ve durumları.
    FHintsSource: string;
    FNamesSource: string;
    FTexts: TLanguageTexts;
    FTextsEdited: Boolean;
    FTextsLoaded: Boolean;
    /// Dil detayları sayfası (çok dilli formlar): sayfa denetimi (formun kendi TPageControl'ü ya da açılışta
    /// oluşturulan), "Languages Details" sayfası ve ona gömülü TfrmLanguageTexts (sayfa ilk açıldığında oluşur).
    FPages: TWinControl;
    FLanguageTab: TWinControl;
    FLanguageForm: TForm;
    /// Yatay yerleşim (İ9): alanların tasarımdaki yerleri, tasarımdaki form genişliği ve kenar boşluğu.
    FLayout: TArray<TEditLayoutItem>;
    FDesignWidth: Integer;
    FDesignMargin: Integer;
    /// Gömülü kullanım (EmbedIn): alt şeridin kenar boşluğu ve listeye bildirilen olaylar.
    FEmbedded: Boolean;
    FEmbedMargin: Integer;
    FOnClosed: TNotifyEvent;
    FOnFinished: TNotifyEvent;
    procedure CMChildKey(var Message: TMessage); message CM_CHILDKEY;
    procedure CloseForm;
    function FocusTaken: Boolean;
    function MoveToNextField(AActive: TWinControl): Boolean;
    procedure ApplyLayout;
    procedure MakeResizable;
    procedure PlaceRightButtons;
    procedure RecordLayout(AParent: TWinControl);
    procedure ArrangeDetailsButton;
    procedure CommitLanguageTab;
    procedure EnterLanguageTab;
    procedure LanguageFormChanged(Sender: TObject);
    function LanguageFormBusy: Boolean;
    function LanguageTabActive: Boolean;
    procedure PagesChange(Sender: TObject);
    procedure PagesChanging(Sender: TObject; var AllowChange: Boolean);
    procedure SetupLanguageTab;
    function ConfirmDiscard: Boolean;
    function FieldText(const AControlName: string): string;
    procedure SetFieldText(const AControlName: string; const AText: string);
    procedure ControlsToTexts(var ATexts: TLanguageTexts);
    procedure TextsToControls(const ATexts: TLanguageTexts);
    procedure DataFetched;
    procedure ArrangeTabOrder(AParent: TWinControl);
    procedure AssignButtonIcons;
    procedure DeleteSucceeded;
    procedure FocusFirstField;
    procedure HookChangeEvents;
    function IconLookup: TButtonedEdit;
    procedure IconLookupChange(Sender: TObject);
    procedure IconLookupClick(Sender: TObject);
    procedure IconLookupKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure RefreshIconLookup;
    procedure SetupIconLookup;
    procedure OperationFinished(const AError: string; const ADone: TProc);
    procedure Reload;
    procedure SaveSucceeded;
    procedure SetBusy(ABusy: Boolean);
    procedure UpdateButtons;
    procedure WidenButtons;
    procedure WidenContent;
  protected
    procedure Resize; override;
    procedure FetchData; virtual;
    procedure LoadData; virtual;
    function ValidateData(out AMessage: string): Boolean; virtual;
    procedure CollectData; virtual;
    procedure SaveData; virtual; abstract;
    procedure AfterSave; virtual;
    procedure DeleteData; virtual;
    procedure AfterDelete; virtual;
    function AllowNew: Boolean; virtual;
    function AllowDelete: Boolean; virtual;
    /// True: form çok dilli metin girer (edtNameEN alanı vardır). Bu formlarda dil detayları formun bir
    /// sayfasıdır ("Languages Details", CaptionID 10194): alanlar doğrudan pnlContent içindeyse açılışta
    /// "General" sayfasına taşınır, form zaten sekmeliyse sayfa sona eklenir. Sayfaya girilirken ana formdaki
    /// EN / TR / kullanıcı dili metinleri listeye, sayfadan çıkılırken (ve kaydederken) listedekiler ana forma
    /// yazılır. Cancel düğmesi bu formlarda da Cancel'dır.
    function HasLanguageDetails: Boolean; virtual;
    /// Cancel düğmesinin yerinde duran detay düğmesinin CaptionID'si; 0 ise düğme Cancel olarak kalır.
    /// Varsayılan 0. Alt şeritte kendi detay düğmesini isteyen form ezer (ShowDetails ile birlikte).
    function DetailsCaptionID: Integer; virtual;
    /// Caption kaydı bulunamazsa detay düğmesinde gösterilecek İngilizce metin.
    function DetailsCaptionText: string; virtual;
    /// Detay düğmesine basıldı. Varsayılan: bir şey yapmaz.
    procedure ShowDetails; virtual;
    /// Türetilen form, kayıt yüklenirken (LoadData) kayıttaki metin JSON'larını verir; yeni kayıtta boş.
    procedure SetLanguageSource(const ANamesJson: string; const AHintsJson: string);
    /// Dil detayları formunda değişiklik yapıldıysa True; o zaman kayıtla birlikte LanguageNamesJson /
    /// LanguageHintsJson gönderilir (sunucudaki @NamesJson / @HintsJson). Ana formdaki EN / TR / kullanıcı
    /// dili alanlarının son hâli bu metinlere işlenmiş olarak döner.
    function LanguageTextsEdited: Boolean;
    function LanguageNamesJson: string;
    function LanguageHintsJson: string;
    /// Alanların OnChange (onay kutularında OnClick) olayına bağlanır; kendi işleyicisi olan alanlar
    /// bunu çağırmalıdır.
    procedure ControlChanged(Sender: TObject);
    procedure SetTitle(const ATitle: string; const ASubtitle: string);
    procedure ShowError(const AMessage: string);
    procedure ShowInfo(const AMessage: string);
    procedure ClearError;
    /// İkon alanı (lkpIconID adlı TButtonedEdit): ikon numarası denetimin Tag değerindedir; kutu ikonun adını,
    /// sol düğme ikonun kendisini gösterir; sağ düğme, çift tıklama ya da F4 ikon arama formunu açar, Delete
    /// ikonu kaldırır. IconValue numarayı okur; SetIconValue numarayı değiştirir ve formu değişmiş sayar.
    /// Kayıt yüklenirken türetilen form yalnızca Tag değerini yazar; ad ve ikon yüklemeden sonra çizilir.
    function IconValue: Integer;
    procedure SetIconValue(AIconID: Integer);
    /// AWork arka planda çalışır ve arayüze dokunmaz; bu sırada form meşgul görünür. Bitince ana
    /// thread'de, hata yoksa ADone çağrılır; hata varsa hata satırında gösterilir.
    procedure RunInBackground(const AWork: TProc; const ADone: TProc);
    property Mode: TEditMode read FMode;
    property Modified: Boolean read FModified write FModified;
    /// True: form bir listenin yanına gömülüdür (EmbedIn).
    property Embedded: Boolean read FEmbedded;
  public
    FClient: THVApiClient;
    /// Formu AParent içine gömer (çerçevesiz, alanı doldurur). Kayıt OpenEmbedded ile yüklenir.
    procedure EmbedIn(AParent: TWinControl);
    /// Gömülü formu verilen kiple yeniden yükler. Çağıran önce ConfirmLeave ile sorar.
    procedure OpenEmbedded(AMode: TEditMode);
    /// Sunucudan yanıt bekleniyor (ya da çeviri sürüyor); bu sırada form serbest bırakılmaz.
    function Busy: Boolean;
    function HasChanges: Boolean;
    /// Kayıttan ayrılmadan önce sorulur: meşgulse False; kaydedilmemiş değişiklik varsa onay istenir, onay
    /// verilirse değişiklikler bırakılmış sayılır.
    function ConfirmLeave: Boolean;
    /// Son çağrıdan bu yana kayıt eklendi, güncellendi ya da silindiyse True (liste yenilenmelidir).
    function TakeChanged: Boolean;
    /// Kayıt yüklendi; okuma başarısızsa False kalır.
    property Ready: Boolean read FReady;
    /// Gömülü form kapatıldı (Close, Esc ya da silme).
    property OnClosed: TNotifyEvent read FOnClosed write FOnClosed;
    /// Gömülü formdaki sunucu işlemi bitti ve ardından yenisi başlamadı.
    property OnFinished: TNotifyEvent read FOnFinished write FOnFinished;
    /// Formu modal açar. Açıkken en az bir kayıt eklendi, güncellendi ya da silindiyse True döner.
    function Execute(AMode: TEditMode = emEdit): Boolean;
  end;

implementation

{$R *.dfm}

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Math,
  System.Threading,
  System.TypInfo,
  System.UITypes,
  Vcl.ComCtrls,
  Vcl.Dialogs,
  Vcl.VirtualImageList,
  uAppContext,
  uAppTheme,
  uClientLog,
  uIconLibrary,
  uCaptionIds,
  uLiveForms,
  uLocalizer,
  uShortcuts,
  fIconPicker,
  fLanguageTexts,
  fMessage;

const
  // Sistem mesajları (CaptionType 1005); sistemin kendi mesaj diyaloğuyla sorulur (TfrmMessage).
  C_MESSAGE_CONFIRM_DELETE  = 20882;   // silme onayı
  C_MESSAGE_DISCARD_CHANGES = 21600;   // kaydetmeden çıkış
  C_CONFIRM_FOCUS_NO        = 2;       // onay sorularında odak No düğmesinde açılır
  // Çok dilli metin alanları (türetilen formlarda aynı adlarla bulunur)
  C_CONTROL_NAME_EN   = 'edtNameEN';
  C_CONTROL_NAME_TR   = 'edtNameTR';
  C_CONTROL_NAME_USER = 'edtNameUser';
  C_CONTROL_HINT_EN   = 'edtHintEN';
  C_CONTROL_HINT_TR   = 'edtHintTR';
  C_CONTROL_HINT_USER = 'edtHintUser';
  C_LANGUAGE_EN       = 'EN';
  C_LANGUAGE_TR       = 'TR';
  C_TEXT_LANGUAGE_DETAILS = 'Languages Details';
  // Dil detayları için açılışta oluşturulan sayfa denetimi (96 DPI ölçüleri)
  C_PAGES_NAME          = 'pgcAuto';
  C_PAGE_GENERAL_NAME   = 'tabGeneralAuto';
  C_PAGE_LANGUAGES_NAME = 'tabLanguages';
  C_PAGES_MARGIN        = 8;
  C_PAGES_HEADER        = 30;
  // İçerik alanının (pnlContent) tasarımdaki en az yüksekliği: Commons / System (504) üç, Financials (560) bir
  // satır (24 px) uzar; daha uzun formlar (Geographics, Captions) değişmez.
  C_PAGES_MIN_CONTENT   = 584;
  C_CAP_GENERAL         = 10396;   // General
  C_TEXT_GENERAL        = 'General';
  // İkon alanı: lkpIconID adlı TButtonedEdit (Tag = ikon numarası)
  C_ICON_LOOKUP_NAME  = 'lkpIconID';
  C_ICON_LOOKUP_SIZE  = 16;
  C_ICON_SEARCH_NAME  = 'magnifying_glass';
  C_CAP_NO_ICON       = 23669;   // No Icon
  C_TEXT_NO_ICON      = 'No icon';
  C_ICON_HINT_FORMAT  = '%d - %s';
  C_PREVIEW_BASE_PPI  = 96;
  // Form açılırken giriş alanları tasarımdaki genişliğin bu yüzdesine getirilir (uzun adlar ve ipuçları sığsın);
  // ekranın çalışma alanına sığmıyorsa daha dar açılır. Sonra kullanıcı formu genişletip daraltabilir (İ9).
  C_CONTENT_WIDTH_PERCENT = 200;
  // Alt şeritteki düğmeler tasarımdaki genişlikten bu kadar geniştir (96 DPI); form genişlediği için yer var.
  C_BUTTON_EXTRA_WIDTH    = 24;
  // "Languages Details" düğmesinin genişliği (96 DPI): metin ve ikon sığar.
  C_DETAILS_BUTTON_WIDTH  = 204;
  C_EVENT_ON_CHANGE   = 'OnChange';
  C_EVENT_ON_CLICK    = 'OnClick';
  C_NOTIFY_EVENT_TYPE = 'TNotifyEvent';
  C_BUTTON_ICON_SIZE  = 24;
  C_PROP_USE_WHEEL    = 'UseWheelForScrolling';
  C_ROW_TOLERANCE     = 10;  // Top değerleri bu kadar piksel içinde olan alanlar aynı satırda sayılır

procedure TfrmBaseEdit.FormCreate(Sender: TObject);
begin
  TAppTheme.ApplyTo(Self);
  FClient   := TAppContext.Client;
//  LSession  := FClient.Session;
  // WidenContent'ten önce: alanlar sayfaya taşınmış olmalı (sayfanın içi de genişletilir).
  if HasLanguageDetails then
    SetupLanguageTab;
  WidenContent;
  WidenButtons;
  if DetailsCaptionID > 0 then
    ArrangeDetailsButton;
  // Düğmelerin metni, ipucu ve ikon numarası Tag (CaptionID) üzerinden gelir.
  TLocalizer.Apply(Self);
  AssignButtonIcons;
  lblInfo.Font.Color     := C_COLOR_TEXT_PRIMARY;
  lblSubtitle.Font.Color := C_COLOR_TEXT_SECONDARY;
  // HookChangeEvents'ten önce: ikon alanının OnChange olayı dolu olmalı (metni kodla yazılır).
  SetupIconLookup;
  HookChangeEvents;
  ArrangeTabOrder(pnlContent);
  // Ortak kısayollar (İ8): Ctrl+N yeni, Ctrl+S kaydet. Esc, btnClose'un Cancel özelliğiyle kapatır.
  TShortcuts.Bind(Self, scNew, btnNew);
  TShortcuts.Bind(Self, scSave, btnSave);
end;

type
  TTabItem = record
    Control: TWinControl;
    Row: Integer;
  end;

// AParent içindeki alanların sekme sırasını konumlarına göre verir: önce satır (yukarıdan aşağıya),
// satır içinde soldan sağa. İç içe paneller kendi içinde aynı kuralla dizilir.
procedure TfrmBaseEdit.ArrangeTabOrder(AParent: TWinControl);
var
  LIndex: Integer;
  LItem: TTabItem;
  LItems: TList<TTabItem>;
  LRow: Integer;
  LRowTop: Integer;
begin
  LItems := TList<TTabItem>.Create;
  try
    for LIndex := 0 to AParent.ControlCount - 1 do
    begin
      if AParent.Controls[LIndex] is TWinControl then
      begin
        LItem.Control := TWinControl(AParent.Controls[LIndex]);
        LItem.Row     := 0;
        LItems.Add(LItem);
      end;
    end;
    // 1. Yukarıdan aşağıya sırala ve satır numarası ver.
    LItems.Sort(TComparer<TTabItem>.Construct(
      function(const ALeft, ARight: TTabItem): Integer
      begin
        Result := ALeft.Control.Top - ARight.Control.Top;
        if Result = 0 then
          Result := ALeft.Control.Left - ARight.Control.Left;
      end));
    LRow    := 0;
    LRowTop := 0;
    for LIndex := 0 to LItems.Count - 1 do
    begin
      LItem := LItems[LIndex];
      if (LIndex = 0) or (LItem.Control.Top > LRowTop + C_ROW_TOLERANCE) then
      begin
        Inc(LRow);
        LRowTop := LItem.Control.Top;
      end;
      LItem.Row      := LRow;
      LItems[LIndex] := LItem;
    end;
    // 2. Satır, satır içinde soldan sağa.
    LItems.Sort(TComparer<TTabItem>.Construct(
      function(const ALeft, ARight: TTabItem): Integer
      begin
        Result := ALeft.Row - ARight.Row;
        if Result = 0 then
          Result := ALeft.Control.Left - ARight.Control.Left;
      end));
    for LIndex := 0 to LItems.Count - 1 do
    begin
      LItems[LIndex].Control.TabOrder := LIndex;
      if LItems[LIndex].Control.ControlCount > 0 then
        ArrangeTabOrder(LItems[LIndex].Control);
    end;
  finally
    LItems.Free;
  end;
end;

// İmleci sekme sırasındaki ilk kullanılabilir alana koyar. Form salt okunursa (alanlar kapalı) bir şey yapmaz.
procedure TfrmBaseEdit.FocusFirstField;
var
  LControl: TWinControl;
  LDone: Boolean;
  LIndex: Integer;
  LList: TList;
begin
  LList := TList.Create;
  try
    pnlContent.GetTabOrderList(LList);
    LDone := False;
    for LIndex := 0 to LList.Count - 1 do
    begin
      LControl := TWinControl(LList[LIndex]);
      if not LDone and LControl.TabStop and LControl.CanFocus then
      begin
        LControl.SetFocus;
        LDone := True;
      end;
    end;
  finally
    LList.Free;
  end;
end;

// Düğmelerden en az birinin caption kaydında ikon tanımlıysa ortak ikon listesi bağlanır.
// Liste yüklenemezse düğmeler ikonsuz kalır; form yine çalışır.
procedure TfrmBaseEdit.AssignButtonIcons;
var
  LButton: TButton;
  LButtons: TArray<TButton>;
  LImages: TVirtualImageList;
  LNeeded: Boolean;
begin
  LButtons := [btnNew, btnSave, btnDelete, btnCancel, btnClose];
  LNeeded  := False;
  for LButton in LButtons do
    LNeeded := LNeeded or (TLocalizer.IconID(Integer(LButton.Tag), 0) > 0);
  if not LNeeded then
    Exit;
  try
    LImages := TIconLibrary.ImageList(C_BUTTON_ICON_SIZE);
    for LButton in LButtons do
      LButton.Images := LImages;
  except
    on E: Exception do
      TClientLog.Error('Button icons could not be loaded: ' + E.Message);
  end;
end;

// Olayı boş olan her alana ControlChanged bağlanır; böylece türetilen formda her alan için ayrı kod
// yazmadan değişiklik takibi yapılır. Giriş alanlarında OnChange, onay kutularında OnClick kullanılır.
procedure TfrmBaseEdit.HookChangeEvents;
var
  LComponent: TComponent;
  LEvent: TNotifyEvent;
  LEventName: string;
  LIndex: Integer;
  LInfo: PPropInfo;
begin
  LEvent := ControlChanged;
  for LIndex := 0 to ComponentCount - 1 do
  begin
    LComponent := Components[LIndex];
    if LComponent is TCustomCheckBox then
      LEventName := C_EVENT_ON_CLICK
    else
      LEventName := C_EVENT_ON_CHANGE;
    // Sayfa denetiminin OnChange olayı sayfa değişimidir, veri değişikliği değildir: bağlanmaz.
    if LComponent is TPageControl then
      LEventName := '';
    LInfo := GetPropInfo(LComponent, LEventName);
    // Yalnızca TNotifyEvent imzalı olaylara bağlanılır (ör. TListView.OnChange farklıdır).
    if (LInfo <> nil) and (LInfo.PropType^.Kind = tkMethod) and
      SameText(string(LInfo.PropType^.Name), C_NOTIFY_EVENT_TYPE) and
      (GetMethodProp(LComponent, LInfo).Code = nil) then
      SetMethodProp(LComponent, LInfo, TMethod(LEvent));
  end;
end;

{ İkon alanı (lkpIconID) }

function TfrmBaseEdit.IconLookup: TButtonedEdit;
var
  LComponent: TComponent;
begin
  Result     := nil;
  LComponent := FindComponent(C_ICON_LOOKUP_NAME);
  if LComponent is TButtonedEdit then
    Result := TButtonedEdit(LComponent);
end;

procedure TfrmBaseEdit.SetupIconLookup;
var
  LEdit: TButtonedEdit;
begin
  LEdit := IconLookup;
  if LEdit = nil then
    Exit;
  LEdit.ReadOnly := True;
  LEdit.TextHint := TLocalizer.Caption(C_CAP_NO_ICON, C_TEXT_NO_ICON);
  try
    LEdit.Images := TIconLibrary.ImageList(C_ICON_LOOKUP_SIZE);
    LEdit.RightButton.ImageIndex := TIconLibrary.IndexOf(C_ICON_SEARCH_NAME);
  except
    // İkon paketi yüklenemezse düğmeler çizilmez; çift tıklama ve F4 yine çalışır.
    on E: Exception do
      TClientLog.Error('Icon pack could not be loaded: ' + E.Message);
  end;
  LEdit.LeftButton.Visible  := False;
  LEdit.RightButton.Visible := True;
  LEdit.OnRightButtonClick  := IconLookupClick;
  LEdit.OnLeftButtonClick   := IconLookupClick;
  LEdit.OnDblClick          := IconLookupClick;
  LEdit.OnKeyDown           := IconLookupKeyDown;
  LEdit.OnChange            := IconLookupChange;
end;

// Kutunun metni kodla yazılır (ikonun adı); değişiklik SetIconValue içinde bildirilir.
procedure TfrmBaseEdit.IconLookupChange(Sender: TObject);
begin
  // Bilerek boş: metin değişikliği kullanıcı girişi değildir.
end;

function TfrmBaseEdit.IconValue: Integer;
var
  LEdit: TButtonedEdit;
begin
  Result := 0;
  LEdit  := IconLookup;
  if LEdit <> nil then
    Result := Integer(LEdit.Tag);
end;

// Kutuyu Tag değerindeki ikon numarasına göre yeniden yazar: metin ikonun adı, sol düğme ikonun kendisi.
procedure TfrmBaseEdit.RefreshIconLookup;
var
  LEdit: TButtonedEdit;
  LIconID: Integer;
  LText: string;
  LValid: Boolean;
begin
  LEdit := IconLookup;
  if LEdit = nil then
    Exit;
  LIconID := Integer(LEdit.Tag);
  LValid  := TIconLibrary.IsLoaded and (LIconID > 0) and (LIconID < TIconLibrary.Count);
  LText   := '';
  if LValid then
    LText := TIconLibrary.NameOf(LIconID)
  else if LIconID > 0 then
    LText := IntToStr(LIconID);
  if LValid then
    LEdit.LeftButton.ImageIndex := LIconID;
  LEdit.LeftButton.Visible := LValid;
  if LEdit.Text <> LText then
    LEdit.Text := LText;
  // Numara kutuda görünmediği için ipucunda gösterilir.
  LEdit.Hint     := Format(C_ICON_HINT_FORMAT, [LIconID, LText]);
  LEdit.ShowHint := LIconID > 0;
end;

procedure TfrmBaseEdit.SetIconValue(AIconID: Integer);
var
  LEdit: TButtonedEdit;
begin
  LEdit := IconLookup;
  if LEdit = nil then
    Exit;
  if LEdit.Tag <> AIconID then
  begin
    LEdit.Tag := AIconID;
    ControlChanged(LEdit);
  end;
  RefreshIconLookup;
end;

// Arama düğmesi, ikon ya da çift tıklama: ikon arama formunu açar. Kutu kapalıysa (ör. mesajlarda ikon
// türden gelir) form açılmaz.
procedure TfrmBaseEdit.IconLookupClick(Sender: TObject);
var
  LEdit: TButtonedEdit;
  LIconID: Integer;
begin
  LEdit := IconLookup;
  if FBusy or (LEdit = nil) or not LEdit.Enabled then
    Exit;
  LIconID := IconValue;
  if TfrmIconPicker.Execute(LIconID) then
    SetIconValue(LIconID);
end;

// F4 ikon arama formunu açar; Delete ikonu kaldırır.
procedure TfrmBaseEdit.IconLookupKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Shift <> [] then
    Exit;
  if Key = VK_F4 then
  begin
    Key := 0;
    IconLookupClick(Sender);
  end
  else if Key = VK_DELETE then
  begin
    Key := 0;
    SetIconValue(0);
  end;
end;

function TfrmBaseEdit.Execute(AMode: TEditMode): Boolean;
begin
  FMode     := AMode;
  FBaseMode := AMode;
  ShowModal;
  Result := FChanged;
end;

{ Gömülü kullanım }

// Alt şeritte New'in yeri kalmasın diye New, Save ve Delete bir düğme sola kayar (New alanın dışında ve gizlidir;
// düğme aralığı New ile Save arasından hesaplandığı için New da birlikte kayar). Close başlığın sağına geçer.
procedure TfrmBaseEdit.EmbedIn(AParent: TWinControl);
var
  LShift: Integer;
begin
  FEmbedded            := True;
  Constraints.MinWidth := 0;
  BorderStyle          := bsNone;
  FEmbedMargin         := btnNew.Left;
  LShift               := btnSave.Left - btnNew.Left;
  btnNew.Left          := btnNew.Left - LShift;
  btnSave.Left         := btnSave.Left - LShift;
  btnDelete.Left       := btnDelete.Left - LShift;
  btnClose.Parent      := pnlHeader;
  btnClose.Top         := (pnlHeader.Height - btnClose.Height) div 2;
  // Listeden Tab ile gelindiğinde önce alanlara gidilir; Esc kapatmayı sürdürür.
  btnClose.TabStop     := False;
  aiBusy.Anchors       := [akLeft, akTop];
  lblTitle.EllipsisPosition := epEndEllipsis;
  UpdateButtons;
  Parent := AParent;
  Align  := alClient;
  PlaceRightButtons;
  Visible := True;
end;

procedure TfrmBaseEdit.OpenEmbedded(AMode: TEditMode);
begin
  if Busy then
    Exit;
  FMode     := AMode;
  FBaseMode := AMode;
  FModified := False;
  // Listede ok tuşlarıyla gezinirken odak listede kalır; yalnızca yeni kayıtta ilk alana gidilir.
  FFocusFirst := AMode = emNew;
  Reload;
end;

function TfrmBaseEdit.Busy: Boolean;
begin
  Result := FBusy or LanguageFormBusy;
end;

function TfrmBaseEdit.HasChanges: Boolean;
begin
  Result := FModified;
end;

function TfrmBaseEdit.ConfirmLeave: Boolean;
begin
  Result := not Busy and (not FModified or ConfirmDiscard);
  if Result then
    FModified := False;
end;

function TfrmBaseEdit.TakeChanged: Boolean;
begin
  Result   := FChanged;
  FChanged := False;
end;

// Pencereyi kapatır; gömülü formda onayı sorup listeye bildirir (form serbest bırakılmaz).
procedure TfrmBaseEdit.CloseForm;
begin
  if not FEmbedded then
    Close
  else if CloseQuery then
  begin
    FModified := False;
    if Assigned(FOnClosed) then
      FOnClosed(Self);
  end;
end;

// İşlem sürerken kullanıcı bu formun dışındaki bir denetime (ör. listeye) geçti: odak geri alınmaz.
function TfrmBaseEdit.FocusTaken: Boolean;
begin
  Result := FEmbedded and (Screen.ActiveControl <> nil) and not (Screen.ActiveControl is TCustomForm) and
    not ContainsControl(Screen.ActiveControl);
end;

// Gömülü formda KeyPreview çalışmaz (tuşlar en üstteki forma gider): Enter burada karşılanır.
procedure TfrmBaseEdit.CMChildKey(var Message: TMessage);
begin
  if FEmbedded and (Message.WParam = VK_RETURN) and MoveToNextField(TWinControl(Message.LParam)) then
    Message.Result := 1
  else
    inherited;
end;

procedure TfrmBaseEdit.FormShow(Sender: TObject);
begin
  if FLoaded or FEmbedded then
    Exit;
  FLoaded     := True;
  FFocusFirst := True;
  Reload;
end;

// Kaydı Mode'a göre yeniden yükler: FetchData arka planda sunucudan okur, ardından DataFetched
// alanları doldurur. Okuma başarısız olursa hata gösterilir ve kayıt düğmeleri kapalı kalır.
procedure TfrmBaseEdit.Reload;
begin
  FReady := False;
  ClearError;
  RunInBackground(FetchData, DataFetched);
end;

procedure TfrmBaseEdit.DataFetched;
begin
  FLoading := True;
  try
    LoadData;
  finally
    FLoading := False;
  end;
  FModified := False;
  FReady    := True;
  RefreshIconLookup;
  UpdateButtons;
  // Açılışta ve yeni kayıtta imleç ilk alana gider; kayıttan sonraki yeniden yüklemede yerinde kalır.
  if FFocusFirst then
  begin
    FFocusFirst := False;
    FocusFirstField;
  end;
end;

procedure TfrmBaseEdit.UpdateButtons;
begin
  btnNew.Visible    := AllowNew and not FEmbedded;
  btnDelete.Visible := AllowDelete;
  btnNew.Enabled    := not FBusy and (FMode = emEdit);
  btnSave.Enabled   := not FBusy and FReady;
  btnDelete.Enabled := not FBusy and FReady and (FMode = emEdit);
  // Detay düğmesi (dil detayları ya da formun kendi detayı) kayıt yüklendikten sonra açılır.
  btnCancel.Enabled := not FBusy and (FReady or (DetailsCaptionID = 0));
  btnClose.Enabled  := not FBusy;
end;

function TfrmBaseEdit.ConfirmDiscard: Boolean;
begin
  // Mesaj kaydı caption setinde yoksa İngilizce metin gösterilir.
  Result := TfrmMessage.Confirm(C_MESSAGE_DISCARD_CHANGES, C_CONFIRM_FOCUS_NO,
    TLocalizer.Message(C_MESSAGE_DISCARD_CHANGES, 'There are unsaved changes. Discard them?'));
end;

procedure TfrmBaseEdit.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Arka plandaki işlemin sonucu forma döneceği için işlem sürerken form kapatılmaz.
  CanClose := not FBusy and not LanguageFormBusy;
  if CanClose and FModified then
    CanClose := ConfirmDiscard;
end;

procedure TfrmBaseEdit.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = Ord('S')) and (Shift = [ssCtrl]) then
  begin
    Key := 0;
    btnSaveClick(btnSave);
  end;
end;

procedure TfrmBaseEdit.FormKeyPress(Sender: TObject; var Key: Char);
begin
  if (Key = #13) and MoveToNextField(ActiveControl) then
    Key := #0;
end;

// Enter bir sonraki alana geçer. Düğmelerde Enter düğmeyi çalıştırır; çok satırlı metin alanında
// yeni satır açar; açık bir açılır listede seçimi onaylar (bu durumlarda False döner).
function TfrmBaseEdit.MoveToNextField(AActive: TWinControl): Boolean;
begin
  Result := (AActive <> nil) and (not (AActive is TButtonControl) or (AActive is TCustomCheckBox)) and
    not (AActive is TCustomMemo) and
    not ((AActive is TCustomComboBox) and TCustomComboBox(AActive).DroppedDown);
  if Result then
    SelectNext(AActive, True, True);
end;

procedure TfrmBaseEdit.FetchData;
begin
  // Türetilen form kaydı burada sunucudan okur (arka plan thread'i).
end;

procedure TfrmBaseEdit.LoadData;
begin
  // Türetilen form alanlarını burada doldurur.
end;

function TfrmBaseEdit.ValidateData(out AMessage: string): Boolean;
begin
  AMessage := '';
  Result   := True;
end;

procedure TfrmBaseEdit.CollectData;
begin
  // Türetilen form alanlardaki değerleri burada değişkenlerine alır.
end;

procedure TfrmBaseEdit.AfterSave;
begin
  // Türetilen form kayıt sonrası yapılacakları burada yapar.
end;

procedure TfrmBaseEdit.DeleteData;
begin
  // Silmeyi destekleyen form sunucu çağrısını burada yapar.
end;

procedure TfrmBaseEdit.AfterDelete;
begin
  // Türetilen form silme sonrası yapılacakları burada yapar.
end;

function TfrmBaseEdit.AllowNew: Boolean;
begin
  Result := True;
end;

function TfrmBaseEdit.AllowDelete: Boolean;
begin
  Result := True;
end;

procedure TfrmBaseEdit.ControlChanged(Sender: TObject);
begin
  if FLoading then
    Exit;
  FModified := True;
  ClearError;
end;

procedure TfrmBaseEdit.SetTitle(const ATitle: string; const ASubtitle: string);
begin
  Caption             := ATitle;
  lblTitle.Caption    := ATitle;
  lblSubtitle.Caption := ASubtitle;
end;

procedure TfrmBaseEdit.ShowError(const AMessage: string);
begin
  pnlInfo.Color   := C_COLOR_CRITICAL_BACKGROUND;
  lblInfo.Caption := AMessage;
  pnlInfo.Visible := True;
end;

procedure TfrmBaseEdit.ShowInfo(const AMessage: string);
begin
  pnlInfo.Color   := C_COLOR_SUCCESS_BACKGROUND;
  lblInfo.Caption := AMessage;
  pnlInfo.Visible := True;
end;

procedure TfrmBaseEdit.ClearError;
begin
  pnlInfo.Visible := False;
end;

procedure TfrmBaseEdit.SetBusy(ABusy: Boolean);
begin
  FBusy              := ABusy;
  pnlContent.Enabled := not ABusy;
  aiBusy.Animate     := ABusy;
  aiBusy.Visible     := ABusy;
  UpdateButtons;
end;

// AWork arka planda çalışır ve arayüze dokunmaz. Bitince ana thread'de, hata yoksa ADone çağrılır.
procedure TfrmBaseEdit.RunInBackground(const AWork: TProc; const ADone: TProc);
var
  LTicket: Integer;
begin
  // İşlem sırasında alanlar kapatıldığı için odak kaybolur; bitince aynı alana geri verilir.
  if not FEmbedded then
    FRestoreFocus := ActiveControl
  else if ContainsControl(Screen.ActiveControl) then
    FRestoreFocus := Screen.ActiveControl
  else
    FRestoreFocus := nil;
  SetBusy(True);
  LTicket := TLiveForms.Ticket(Self);
  TTask.Run(
    procedure
    var
      LError: string;
    begin
      LError := '';
      try
        AWork();
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          // Form yanıt beklenirken serbest kaldıysa sonuç atılır.
          if TLiveForms.IsLive(LTicket) then
            OperationFinished(LError, ADone);
        end);
    end);
end;

procedure TfrmBaseEdit.OperationFinished(const AError: string; const ADone: TProc);
begin
  SetBusy(False);
  if (FRestoreFocus <> nil) and FRestoreFocus.CanFocus and not FocusTaken then
    FRestoreFocus.SetFocus;
  FRestoreFocus := nil;
  if AError <> '' then
    ShowError(AError)
  else
    ADone();
  if FEmbedded and not FBusy then
  begin
    // Kayıt okunamadıysa alanlarda önceki kaydın değerleri durur; düzenlenmesin diye içerik kapalı kalır.
    if not FReady then
      pnlContent.Enabled := False;
    if Assigned(FOnFinished) then
      FOnFinished(Self);
  end;
end;

procedure TfrmBaseEdit.btnSaveClick(Sender: TObject);
var
  LMessage: string;
begin
  if FBusy or not FReady then
    Exit;
  ClearError;
  // Dil detayları sayfası açıksa oradaki metinler önce ana formdaki alanlara işlenir.
  CommitLanguageTab;
  if not ValidateData(LMessage) then
  begin
    ShowError(LMessage);
    Exit;
  end;
  CollectData;
  RunInBackground(SaveData, SaveSucceeded);
end;

// Kayıttan sonra form açık kalır; yeni kayıt artık düzenleme kipindedir.
procedure TfrmBaseEdit.SaveSucceeded;
begin
  AfterSave;
  FChanged  := True;
  FMode     := emEdit;
  FBaseMode := emEdit;
  Reload;
  ShowInfo(TLocalizer.Text('Common.Saved', 'Saved.'));
end;

procedure TfrmBaseEdit.btnDeleteClick(Sender: TObject);
begin
  if FBusy or (FMode <> emEdit) then
    Exit;
  if not TfrmMessage.Confirm(C_MESSAGE_CONFIRM_DELETE, C_CONFIRM_FOCUS_NO,
    TLocalizer.Message(C_MESSAGE_CONFIRM_DELETE, 'Delete this record?')) then
    Exit;
  ClearError;
  RunInBackground(DeleteData, DeleteSucceeded);
end;

procedure TfrmBaseEdit.DeleteSucceeded;
begin
  AfterDelete;
  FChanged  := True;
  FModified := False;
  CloseForm;
end;

procedure TfrmBaseEdit.btnNewClick(Sender: TObject);
begin
  if FBusy or (FModified and not ConfirmDiscard) then
    Exit;
  FMode       := emNew;
  FFocusFirst := True;
  Reload;
end;

// Değişiklikleri geri alır: yeni kayıt girişinden vazgeçilirse formun açıldığı kayda dönülür.
// Çok dilli formlarda bu düğme "Languages Details" düğmesidir; diğerlerinde değişiklikleri geri alır.
procedure TfrmBaseEdit.btnCancelClick(Sender: TObject);
begin
  if FBusy then
    Exit;
  if DetailsCaptionID > 0 then
    ShowDetails
  else
  begin
    FMode := FBaseMode;
    Reload;
  end;
end;

// Formu boyutlanır yapar ve alanları formun genişliğiyle orantılı yerleştirir (İ9). Her alanın sol kenar
// boşluğundan uzaklığı ve genişliği aynı oranla büyür; kenar boşluğu, sütun düzeni ve yükseklikler aynı kalır.
// Türetilen formların tasarımı (DFM) değişmez. Açılış genişliği tasarımın C_CONTENT_WIDTH_PERCENT'idir; ekranın
// çalışma alanına sığmazsa sığdığı kadar (en az tasarımdaki genişlik). Sekmeli formlarda (pnlContent içinde
// TPageControl) her sayfanın içindeki alanlar da aynı kuralla yerleşir (RecordLayout).
procedure TfrmBaseEdit.WidenContent;
var
  LFrame: Integer;
  LIndex: Integer;
  LMargin: Integer;
  LWanted: Integer;
begin
  if pnlContent.ControlCount = 0 then
    Exit;
  LMargin := pnlContent.Controls[0].Left;
  for LIndex := 1 to pnlContent.ControlCount - 1 do
  begin
    if pnlContent.Controls[LIndex].Left < LMargin then
      LMargin := pnlContent.Controls[LIndex].Left;
  end;
  FLayout := nil;
  RecordLayout(pnlContent);
  FDesignMargin := LMargin;
  FDesignWidth  := ClientWidth;
  LWanted       := 2 * LMargin + MulDiv(ClientWidth - 2 * LMargin, C_CONTENT_WIDTH_PERCENT, 100);
  MakeResizable;
  LFrame      := Width - ClientWidth;
  ClientWidth := Max(FDesignWidth, Min(LWanted, Monitor.WorkareaRect.Width - LFrame));
  ApplyLayout;
end;

// AParent içindeki hizalanmamış (Align = alNone) alanların tasarımdaki yerini saklar; sayfa denetiminin
// (TPageControl) her sayfası ve kaydırma kutusu (TScrollBox) için kendini yeniden çağırır. Yatay yeri ApplyLayout
// verdiği için sağa çapa kaldırılır; dikey çapalar (ör. aşağı uzayan not alanı) kalır.
procedure TfrmBaseEdit.RecordLayout(AParent: TWinControl);
var
  LControl: TControl;
  LIndex: Integer;
  LItem: TEditLayoutItem;
  LMargin: Integer;
  LPage: Integer;
begin
  if AParent.ControlCount = 0 then
    Exit;
  LMargin := AParent.Controls[0].Left;
  for LIndex := 1 to AParent.ControlCount - 1 do
  begin
    if AParent.Controls[LIndex].Left < LMargin then
      LMargin := AParent.Controls[LIndex].Left;
  end;
  for LIndex := 0 to AParent.ControlCount - 1 do
  begin
    LControl := AParent.Controls[LIndex];
    if LControl.Align = alNone then
    begin
      LItem.Control    := LControl;
      LItem.Margin     := LMargin;
      LItem.Left       := LControl.Left;
      LItem.Width      := LControl.Width;
      LItem.FixedWidth := (LControl is TImage) or (LControl is TPaintBox);
      LItem.OwnWidth   := (LControl is TLabel) and TLabel(LControl).AutoSize and not TLabel(LControl).WordWrap;
      LControl.Anchors := LControl.Anchors - [akRight] + [akLeft];
      FLayout          := FLayout + [LItem];
    end;
    if LControl is TPageControl then
    begin
      for LPage := 0 to TPageControl(LControl).PageCount - 1 do
        RecordLayout(TPageControl(LControl).Pages[LPage]);
    end;
    if LControl is TScrollBox then
    begin
      // Fare tekerleğiyle kaydırma: özellik bu VCL sürümünde yoksa atlanır.
      if IsPublishedProp(LControl, C_PROP_USE_WHEEL) then
        SetOrdProp(LControl, C_PROP_USE_WHEEL, Ord(True));
      RecordLayout(TScrollBox(LControl));
    end;
  end;
end;

// Bağımsız açılan form boyutlanır (genişlik tasarımdakinden dar olamaz). İstemci alanı korunur.
procedure TfrmBaseEdit.MakeResizable;
var
  LClientHeight: Integer;
  LClientWidth: Integer;
begin
  if Parent <> nil then
    Exit;
  LClientWidth  := ClientWidth;
  LClientHeight := ClientHeight;
  BorderStyle   := bsSizeable;
  BorderIcons   := [biSystemMenu, biMaximize];
  ClientWidth   := LClientWidth;
  ClientHeight  := LClientHeight;
  Constraints.MinWidth := Width;
end;

// Alanları formun o anki genişliğine göre yerleştirir: oran = içerik genişliği / tasarımdaki içerik genişliği
// (en az 1).
procedure TfrmBaseEdit.ApplyLayout;
var
  LFactor: Double;
  LItem: TEditLayoutItem;
  LWidth: Integer;
begin
  // Form henüz kurulmadı (DFM okunurken ya da WidenContent'ten önce gelen boyut olayları).
  if FDesignWidth = 0 then
    Exit;
  if FDesignWidth > 2 * FDesignMargin then
  begin
    LFactor := Max(1.0, (ClientWidth - 2 * FDesignMargin) / (FDesignWidth - 2 * FDesignMargin));
    for LItem in FLayout do
    begin
      if LItem.OwnWidth then
        LWidth := LItem.Control.Width
      else if LItem.FixedWidth then
        LWidth := LItem.Width
      else
        LWidth := Round(LItem.Width * LFactor);
      LItem.Control.SetBounds(LItem.Margin + Round((LItem.Left - LItem.Margin) * LFactor), LItem.Control.Top,
        LWidth, LItem.Control.Height);
    end;
  end;
  PlaceRightButtons;
end;

procedure TfrmBaseEdit.Resize;
begin
  inherited;
  ApplyLayout;
end;

function TfrmBaseEdit.HasLanguageDetails: Boolean;
begin
  Result := FindComponent(C_CONTROL_NAME_EN) is TCustomEdit;
end;

function TfrmBaseEdit.DetailsCaptionID: Integer;
begin
  Result := 0;
end;

function TfrmBaseEdit.DetailsCaptionText: string;
begin
  Result := C_TEXT_LANGUAGE_DETAILS;
end;

procedure TfrmBaseEdit.ShowDetails;
begin
  // Kendi detay düğmesi olan form ezer.
end;

{ Dil detayları sayfası }

// Çok dilli formda "Languages Details" sayfasını hazırlar. Formun kendi sayfa denetimi varsa (sekmeli form)
// sayfa onun sonuna eklenir. Yoksa pnlContent'i dolduran bir sayfa denetimi oluşturulur ve bütün alanlar
// "General" sayfasına taşınır; form, sekme başlığı ve kenar boşluğu kadar yükselir. Gömülü form sayfa ilk
// açıldığında oluşturulur (EnterLanguageTab).
procedure TfrmBaseEdit.SetupLanguageTab;
var
  LControls: TArray<TControl>;
  LExtra: Integer;
  LGeneral: TTabSheet;
  LIndex: Integer;
  LLeft: Integer;
  LMargin: Integer;
  LPages: TPageControl;
  LSheet: TTabSheet;
begin
  LPages := nil;
  for LIndex := 0 to pnlContent.ControlCount - 1 do
  begin
    if (LPages = nil) and (pnlContent.Controls[LIndex] is TPageControl) then
      LPages := TPageControl(pnlContent.Controls[LIndex]);
  end;
  if LPages = nil then
  begin
    LMargin := MulDiv(C_PAGES_MARGIN, CurrentPPI, C_PREVIEW_BASE_PPI);
    SetLength(LControls, pnlContent.ControlCount);
    LLeft := MaxInt;
    for LIndex := 0 to pnlContent.ControlCount - 1 do
    begin
      LControls[LIndex] := pnlContent.Controls[LIndex];
      if LControls[LIndex].Left < LLeft then
        LLeft := LControls[LIndex].Left;
    end;
    // Kısa formlar, dil listesinde yeterli satır görünsün diye en az C_PAGES_MIN_CONTENT yüksekliğine çıkarılır.
    LExtra := MulDiv(C_PAGES_MIN_CONTENT, CurrentPPI, C_PREVIEW_BASE_PPI) - pnlContent.Height;
    if LExtra < 0 then
      LExtra := 0;
    ClientHeight := ClientHeight + MulDiv(C_PAGES_HEADER, CurrentPPI, C_PREVIEW_BASE_PPI) + 2 * LMargin + LExtra;
    LPages        := TPageControl.Create(Self);
    LPages.Name   := C_PAGES_NAME;
    LPages.Parent := pnlContent;
    // Yer önce elle verilir (form oluşturulurken hizalama henüz yapılmaz; WidenContent sol kenarı kullanır),
    // sonra pnlContent'e yaslanır: form sonradan yükselip kısalırsa (ör. Captions) sayfalar da uyar.
    LPages.SetBounds(LMargin, LMargin, pnlContent.Width - 2 * LMargin, pnlContent.Height);
    LPages.AlignWithMargins := True;
    LPages.Margins.SetBounds(LMargin, LMargin, LMargin, LMargin);
    LPages.Align := alClient;
    LGeneral             := TTabSheet.Create(Self);
    LGeneral.Name        := C_PAGE_GENERAL_NAME;
    LGeneral.PageControl := LPages;
    LGeneral.Tag         := C_CAP_GENERAL;
    LGeneral.Caption     := C_TEXT_GENERAL;
    // Alanlar sayfaya taşınır; sol kenar boşluğu sayfanın kenar boşluğuna iner.
    for LIndex := 0 to High(LControls) do
    begin
      LControls[LIndex].Parent := LGeneral;
      LControls[LIndex].Left   := LControls[LIndex].Left - (LLeft - LMargin);
    end;
  end;
  LSheet             := TTabSheet.Create(Self);
  LSheet.Name        := C_PAGE_LANGUAGES_NAME;
  LSheet.PageControl := LPages;
  LSheet.Tag         := C_CAP_LANGUAGE_DETAILS;
  LSheet.Caption     := C_TEXT_LANGUAGE_DETAILS;
  LPages.ActivePageIndex := 0;
  LPages.OnChanging := PagesChanging;
  LPages.OnChange   := PagesChange;
  FPages       := LPages;
  FLanguageTab := LSheet;
end;

function TfrmBaseEdit.LanguageTabActive: Boolean;
begin
  Result := (FPages <> nil) and (TPageControl(FPages).ActivePage = FLanguageTab);
end;

function TfrmBaseEdit.LanguageFormBusy: Boolean;
begin
  Result := (FLanguageForm <> nil) and TfrmLanguageTexts(FLanguageForm).Busy;
end;

// Sayfadan çıkılmadan önce: çeviri sürüyorsa çıkılmaz; dil detayları sayfasından çıkılıyorsa metinler işlenir.
procedure TfrmBaseEdit.PagesChanging(Sender: TObject; var AllowChange: Boolean);
begin
  AllowChange := not LanguageFormBusy;
  if AllowChange then
    CommitLanguageTab;
end;

procedure TfrmBaseEdit.PagesChange(Sender: TObject);
begin
  if LanguageTabActive then
    EnterLanguageTab;
end;

// Dil detayları sayfasındaki liste değişti (elle ya da çeviriyle): form değişmiş sayılır ve kayıtla birlikte
// bütün dillerin metinleri gönderilir.
procedure TfrmBaseEdit.LanguageFormChanged(Sender: TObject);
begin
  FTextsEdited := True;
  ControlChanged(Sender);
end;

// Dil detayları sayfası açıksa listedeki metinleri alır; EN, TR ve kullanıcı dili ana formdaki alanlara yazılır.
procedure TfrmBaseEdit.CommitLanguageTab;
begin
  if LanguageTabActive and (FLanguageForm <> nil) and FTextsLoaded then
  begin
    TfrmLanguageTexts(FLanguageForm).ReadTexts(FTexts);
    TextsToControls(FTexts);
  end;
end;

// Cancel düğmesi "Languages Details" olur. Metni uzun olduğu için soldaki üç düğme birer aralık kadar
// daraltılır ve düğme Close'un soluna kadar genişletilir.
procedure TfrmBaseEdit.ArrangeDetailsButton;
var
  LGap: Integer;
  LWidth: Integer;
begin
  btnCancel.Tag     := DetailsCaptionID;
  btnCancel.Caption := DetailsCaptionText;
  // Form genişlediği için soldaki düğmeler daraltılmaz; düğme Close'un soluna, metnine yetecek genişlikte konur.
  LGap   := btnSave.Left - btnNew.Left - btnNew.Width;
  LWidth := MulDiv(C_DETAILS_BUTTON_WIDTH, CurrentPPI, C_PREVIEW_BASE_PPI);
  btnCancel.SetBounds(btnClose.Left - LGap - LWidth, btnCancel.Top, LWidth, btnCancel.Height);
end;

// Alt şeritteki düğmeleri C_BUTTON_EXTRA_WIDTH kadar genişletir: New / Save / Delete soldan, Cancel / Close
// sağdan aynı aralıkla dizilir. WidenContent'ten sonra çağrılır (formun genişliği belli olmalı).
procedure TfrmBaseEdit.WidenButtons;
var
  LExtra: Integer;
  LGap: Integer;
  LWidth: Integer;
begin
  LExtra := MulDiv(C_BUTTON_EXTRA_WIDTH, CurrentPPI, C_PREVIEW_BASE_PPI);
  LGap   := btnSave.Left - btnNew.Left - btnNew.Width;
  LWidth := btnNew.Width + LExtra;
  btnNew.Width := LWidth;
  btnSave.SetBounds(btnNew.Left + LWidth + LGap, btnSave.Top, LWidth, btnSave.Height);
  btnDelete.SetBounds(btnSave.Left + LWidth + LGap, btnDelete.Top, LWidth, btnDelete.Height);
  btnClose.Width  := LWidth;
  btnCancel.Width := LWidth;
  PlaceRightButtons;
end;

// Cancel / Close düğmelerini formun genişliğine göre sağa dizer (genişlikleri değişmez). Tasarımdaki sağa çapa
// (akRight) kaldırılır: form oluşturulurken alt şerit henüz yeniden hizalanmamış olabilir ve çapanın hesabı o
// andaki genişliğe göre yapılır; yer her boyut değişiminde burada formun genişliğinden hesaplanır.
// Gömülü formda Close başlıktadır: bekleme göstergesi onun soluna gelir, başlık metni kalan yere sığdırılır.
procedure TfrmBaseEdit.PlaceRightButtons;
var
  LGap: Integer;
  LMargin: Integer;
begin
  LGap              := btnSave.Left - btnNew.Left - btnNew.Width;
  btnClose.Anchors  := [akLeft, akTop];
  btnCancel.Anchors := [akLeft, akTop];
  LMargin           := btnNew.Left;
  if FEmbedded then
    LMargin := FEmbedMargin;
  btnClose.Left  := ClientWidth - LMargin - btnClose.Width;
  btnCancel.Left := btnClose.Left - LGap - btnCancel.Width;
  if FEmbedded then
  begin
    btnCancel.Left    := ClientWidth - LMargin - btnCancel.Width;
    aiBusy.Left       := btnClose.Left - LGap - aiBusy.Width;
    lblTitle.Width    := Max(0, aiBusy.Left - LGap - lblTitle.Left);
    lblSubtitle.Width := lblTitle.Width;
  end;
end;

procedure TfrmBaseEdit.SetLanguageSource(const ANamesJson: string; const AHintsJson: string);
begin
  FNamesSource := ANamesJson;
  FHintsSource := AHintsJson;
  FTexts       := Default(TLanguageTexts);
  FTextsLoaded := False;
  FTextsEdited := False;
  // Kayıt yeniden yüklendi: dil detayları sayfası açıksa ilk sayfaya dönülür (liste eski kaydındır).
  if LanguageTabActive then
    TPageControl(FPages).ActivePageIndex := 0;
end;

// Bir metin alanının değeri; alan yoksa boş.
function TfrmBaseEdit.FieldText(const AControlName: string): string;
begin
  if FindComponent(AControlName) is TCustomEdit then
    Result := Trim(TCustomEdit(FindComponent(AControlName)).Text)
  else
    Result := '';
end;

procedure TfrmBaseEdit.SetFieldText(const AControlName: string; const AText: string);
begin
  if (FindComponent(AControlName) is TCustomEdit) and (TCustomEdit(FindComponent(AControlName)).Text <> AText) then
    TCustomEdit(FindComponent(AControlName)).Text := AText;
end;

// Ana formdaki dil alanları (EN, TR ve kullanıcının dili) metinlere işlenir: bu diller için ana form
// geçerlidir.
procedure TfrmBaseEdit.ControlsToTexts(var ATexts: TLanguageTexts);
begin
  ATexts.SetText(C_LANGUAGE_EN, FieldText(C_CONTROL_NAME_EN), FieldText(C_CONTROL_HINT_EN));
  ATexts.SetText(C_LANGUAGE_TR, FieldText(C_CONTROL_NAME_TR), FieldText(C_CONTROL_HINT_TR));
  if not SameText(TLocalizer.Language, C_LANGUAGE_EN) and not SameText(TLocalizer.Language, C_LANGUAGE_TR) then
    ATexts.SetText(TLocalizer.Language, FieldText(C_CONTROL_NAME_USER), FieldText(C_CONTROL_HINT_USER));
end;

// Dil detaylarında değişen EN, TR ve kullanıcı dili metinleri ana formdaki alanlara geri yazılır.
procedure TfrmBaseEdit.TextsToControls(const ATexts: TLanguageTexts);
begin
  SetFieldText(C_CONTROL_NAME_EN, ATexts.NameOf(C_LANGUAGE_EN));
  SetFieldText(C_CONTROL_HINT_EN, ATexts.HintOf(C_LANGUAGE_EN));
  SetFieldText(C_CONTROL_NAME_TR, ATexts.NameOf(C_LANGUAGE_TR));
  SetFieldText(C_CONTROL_HINT_TR, ATexts.HintOf(C_LANGUAGE_TR));
  if not SameText(TLocalizer.Language, C_LANGUAGE_EN) and not SameText(TLocalizer.Language, C_LANGUAGE_TR) then
  begin
    SetFieldText(C_CONTROL_NAME_USER, ATexts.NameOf(TLocalizer.Language));
    SetFieldText(C_CONTROL_HINT_USER, ATexts.HintOf(TLocalizer.Language));
  end;
end;

// Dil detayları sayfasına girildi. Diller ilk girişte sunucudan okunur (okunamazsa ilk sayfaya dönülür). Ana
// formdaki EN / TR / kullanıcı dili metinleri listeye işlenir. Sayfa yalnızca metinleri toplar; kayıt Save ile.
procedure TfrmBaseEdit.EnterLanguageTab;
var
  LLoaded: Boolean;
begin
  LLoaded       := False;
  Screen.Cursor := crHourGlass;
  try
    try
      if not FTextsLoaded then
      begin
        FTexts       := TLanguageTexts.Load(FClient, FNamesSource, FHintsSource);
        FTextsLoaded := True;
      end;
      LLoaded := True;
    except
      on E: Exception do
        ShowError(E.Message);
    end;
  finally
    Screen.Cursor := crDefault;
  end;
  if LLoaded then
  begin
    if FLanguageForm = nil then
      FLanguageForm := TfrmLanguageTexts.CreateEmbedded(FLanguageTab, FClient, LanguageFormChanged);
    ControlsToTexts(FTexts);
    TfrmLanguageTexts(FLanguageForm).LoadTexts(FTexts);
  end
  else
    TPageControl(FPages).ActivePageIndex := 0;
end;

function TfrmBaseEdit.LanguageTextsEdited: Boolean;
begin
  Result := FTextsEdited and FTextsLoaded;
end;

function TfrmBaseEdit.LanguageNamesJson: string;
begin
  ControlsToTexts(FTexts);
  Result := FTexts.NamesJson;
end;

function TfrmBaseEdit.LanguageHintsJson: string;
begin
  ControlsToTexts(FTexts);
  Result := FTexts.HintsJson;
end;

procedure TfrmBaseEdit.btnCloseClick(Sender: TObject);
begin
  CloseForm;
end;

end.
