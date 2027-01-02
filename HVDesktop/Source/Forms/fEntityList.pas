unit fEntityList;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.UITypes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Grids,
  Vcl.Mask,
  Vcl.Menus,
  RzEdit,
  RzSpnEdt,
  fEntityEdit,
  uEntityDefs,
  uEntityLookups,
  uStatePanel,
  uViewState;

const
  /// Listede başka satıra geçildi: seçim tıklama ve klavye olayı bittikten sonra işlenir (onay sorusu ve
  /// kayıt yükleme, ızgaranın fare / tuş olayının içinde çalışmaz).
  C_WM_SYNC_RECORD = WM_APP + 1;

type
  /// Ek süzgecin (TListFilters) seçim kutusu, seçim bağlantısı ve seçeneklerin değerleri (ilki 0 = All).
  TExtraFilter = record
    Field: string;
    Box: TComboBox;
    Lookup: TEntityLookup;
    Values: TArray<Integer>;
  end;

  /// Araç çubuğundaki arama ya da süzgeç kutusu: solundaki etiketi (yoksa nil) ve genişlik sınırları (96 DPI).
  TToolItem = record
    TitleLabel: TLabel;
    Control: TWinControl;
    MinWidth: Integer;
    MaxWidth: Integer;
  end;

  /// Tanım tablolarının ortak liste ekranı. Hangi tabloyu, hangi sütunlarla göstereceği TEntityDef
  /// ile verilir; kayıtlar sunucudaki "entities/list" ucundan gelir. Satıra çift tıklamak ya da
  /// Details düğmesi kaydı AEditClass formunda açar; New boş kayıt açar.
  /// Formun Tag değeri çalışma anında FormID yapılır: başlık form listesinden gelir, New düğmesi
  /// kullanıcının Create yetkisine göre açılır. Arama, yüklenmiş satırlar üzerinde yapılır.
  /// Tanımda yan liste varsa (TEntityDef.Side) solda bir seçim listesi görünür: önce o yüklenir,
  /// ardından seçilen kaydın satırları listelenir (ör. System > Forms: seçilen modülün formları).
  /// Tüm listelerde geçerli iki gösterim kuralı (bkz. grdListDrawCell):
  ///   - Sunucudan IconID kolonu geliyorsa ve değeri > 0 ise ikon, ad sütununun başına çizilir.
  ///   - Sütunlar arasında Status varsa sayı yerine caption 10314 (aktif) / 10313 (pasif) ikonu ve metni gelir.
  /// Grid'e sağ tıklamak sütun menüsünü açar: işareti kaldırılan sütun gizlenir ve seçim kullanıcı bazında
  /// saklanır (TListLayouts). Export düğmesi süzgeçten geçen satırları görünen sütunlarla Excel'e yazar.
  /// Çoklu seçim: Shift + tık / Shift + ok tuşları ardışık satırları seçer, menüdeki "Select all" görünen tüm
  /// satırları. Listede Status sütunu varsa ve kullanıcının Update yetkisi varsa menüden seçilenler toplu olarak
  /// aktif / pasif yapılır (POST entities/status, Sql\082).
  /// Liste TListFilters tablosundaysa araç çubuğuna durum (açılışta aktifler) ve tablodaki alanlar eklenir. Süzme
  /// sunucudadır.
  /// Araç çubuğu tek satırdır (web gibi): arama, süzgeçler, sağda düğmeler. Pencere daraldıkça kutular daralır,
  /// yine sığmazsa düğmeler ikinci satıra iner (ArrangeTools).
  /// Kayıt formu isterse (TfrmEntityEdit.OpensBesideList) ve liste modüle gömülüyse kayıt pencere yerine listenin
  /// sağında açılır: çift tık, Enter ya da Details açar; açıkken listede başka satıra geçmek o kaydı yükler.
  /// Kaydedilmemiş değişiklik varsa önce sorulur. Aradaki çizgiyle genişlik değişir; ikisi birlikte sığmıyorsa
  /// kayıt listenin yerini alır.
  TfrmEntityList = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    pnlTools: TPanel;
    lblType: TLabel;
    spnType: TRzSpinEdit;
    edtSearch: TEdit;
    btnRefresh: TButton;
    btnExport: TButton;
    btnNew: TButton;
    btnDetails: TButton;
    btnClose: TButton;
    lblInfo: TLabel;
    grdList: TStringGrid;
    pnlSide: TPanel;
    lblSide: TLabel;
    lstSide: TListBox;
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnExportClick(Sender: TObject);
    procedure btnNewClick(Sender: TObject);
    procedure btnDetailsClick(Sender: TObject);
    procedure btnCloseClick(Sender: TObject);
    procedure edtSearchChange(Sender: TObject);
    procedure grdListDblClick(Sender: TObject);
    procedure lstSideClick(Sender: TObject);
    procedure grdListDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
  strict private
    FBusy: Boolean;
    FDef: TEntityDef;
    FEditClass: TfrmEntityEditClass;
    /// Süzgeçten geçen satırların kayıt numaraları (grid satır sırasıyla).
    FIds: TArray<Integer>;
    /// Yüklenen tüm satırlar: her satır sütun sırasıyla metinler.
    FRows: TArray<TArray<string>>;
    FRowIds: TArray<Integer>;
    /// Yüklenen satırların ikon numaraları (IconID kolonu yoksa 0) ve durumları (Status).
    FRowIcons: TArray<Integer>;
    FRowStatus: TArray<Integer>;
    /// Grid satırı -> FRows sırası (süzgeçten geçen satırlar).
    FRowIndex: TArray<Integer>;
    /// Ad ve durum sütunlarının sırası; yoksa -1. Bu sütunların hücre metni boş bırakılır, içerik çizilir.
    FNameCol: Integer;
    FStatusCol: Integer;
    /// Yüklenen satırlardan en az birinin ikonu var: ad sütununda ikon yeri ayrılır.
    FHasIcons: Boolean;
    /// Yan listedeki kayıt numaraları (liste sırasıyla; 0 = tümü) ve seçili satır.
    FSideIds: TArray<Integer>;
    /// Yan listedeki kayıtların [Order] değerleri (FSideIds ile aynı sırada; "(All)" ve Order kolonu olmayan
    /// kayıtlar için C_NO_ORDER). Order = 0 ana kayıttır (kalın yazılır), > 0 altındaki kayıttır (içeriden başlar).
    FSideOrders: TArray<Integer>;
    FSideIndex: Integer;
    /// Tanımda liste süzgeci varsa (TEntityDef.ListFilter) seçim kutusu ve seçeneklerin değerleri (ilki 0 = All).
    FFilterBox: TComboBox;
    FFilterValues: TArray<Integer>;
    /// Ek süzgeçler (TListFilters) ve durum süzgeci (liste tabloda yoksa nil).
    FExtraFilters: TArray<TExtraFilter>;
    FStatusBox: TComboBox;
    /// Araç çubuğundaki arama ve süzgeç kutuları, soldan sağa.
    FTools: TArray<TToolItem>;
    /// Sütun menüsü (grid'e sağ tık): önce her sütun için bir öğe (sütun sırasıyla), ardından "tümünü göster".
    FColumnsMenu: TPopupMenu;
    /// Sütunların gizli olup olmadığı ve gizlenmeden önceki genişlikleri (FDef.Columns sırasıyla).
    FHidden: TArray<Boolean>;
    FShownWidths: TArray<Integer>;
    /// Izgaranın üstündeki ortak durum paneli (İ11): yükleniyor, kayıt yok, yetki yok, bağlantı yok.
    FStatePanel: TStatePanel;
    /// Kaydın listenin yanında açılması: form ilk açılışta oluşur ve kayıttan kayda yeniden kullanılır.
    FBeside: Boolean;
    FEdit: TfrmEntityEdit;
    FEditPanel: TPanel;
    FEditSplitter: TSplitter;
    /// Kayıt alanının kullanıcının seçtiği genişliği (sığmazsa daha dar gösterilir).
    FEditWidth: Integer;
    /// Izgara kodla doldurulurken True: OnClick kullanıcı seçimi sayılmaz.
    FFilling: Boolean;
    /// Kullanıcı başka satıra geçti; kaydı henüz yüklenmedi.
    FSyncPending: Boolean;
    /// Kayıt formunda bir kayıt değişti; liste henüz yenilenmedi.
    FReloadPending: Boolean;
    procedure ArrangeEdit;
    procedure CreateEdit;
    procedure EditClosed(Sender: TObject);
    procedure EditFinished(Sender: TObject);
    function EditOpen: Boolean;
    function GetBusy: Boolean;
    procedure GridClick(Sender: TObject);
    procedure GridKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure SelectId(AID: Integer);
    procedure SetEditVisible(AVisible: Boolean);
    procedure ShowBeside(AID: Integer);
    procedure SplitterMoved(Sender: TObject);
    procedure SyncRecord;
    procedure WMSyncRecord(var Message: TMessage); message C_WM_SYNC_RECORD;
    procedure ApplyColumnVisibility;
    procedure ColumnMenuClick(Sender: TObject);
    function ExportText(ASource: Integer; ACol: Integer): string;
    function LayoutKey: string;
    procedure SaveLayout;
    procedure SetupColumnsMenu;
    procedure ShowAllColumnsClick(Sender: TObject);
    procedure SelectAllClick(Sender: TObject);
    function SelectedIds: TArray<Integer>;
    procedure SetStatusClick(Sender: TObject);
    procedure StatusChanged(const AJson: string; const AError: string);
    function VisibleColumnCount: Integer;
    procedure ApplyFilter;
    procedure FilterBoxChange(Sender: TObject);
    procedure FilterItemsLoaded(const AError: string);
    function FilterLookup: TEntityLookup;
    function NewDefaultsJson: string;
    procedure LoadFilterItems;
    procedure SetupListFilter;
    function AddFilterBox(const ATitle: string; AMinWidth: Integer; AMaxWidth: Integer): TComboBox;
    procedure AddTool(ALabel: TLabel; AControl: TWinControl; AMinWidth: Integer; AMaxWidth: Integer);
    procedure ArrangeTools;
    function ExtraValue(const AFilter: TExtraFilter): Integer;
    procedure FillExtraFilters;
    procedure SetupExtraFilters;
    procedure SideDrawItem(AControl: TWinControl; AIndex: Integer; ARect: TRect; AState: TOwnerDrawState);
    procedure StartLists;
    procedure DrawCellText(const ARect: TRect; const AText: string; ASelected: Boolean);
    function FilterJson: string;
    function HasSide: Boolean;
    procedure LoadSide;
    procedure SideLoaded(const AJson: string; const AError: string);
    procedure ListLoaded(const AJson: string; const AError: string; AState: TViewState);
    procedure OpenSelected;
    procedure ParseRows(const AJson: string);
    procedure SortRows;
    procedure Reload;
    function SelectedId: Integer;
    procedure SetBusy(ABusy: Boolean);
    procedure Setup(const ADef: TEntityDef; AEditClass: TfrmEntityEditClass);
  protected
    procedure Resize; override;
  public
    class procedure Open(const ADef: TEntityDef; AEditClass: TfrmEntityEditClass); static;
    /// Listeyi AParent içine gömülü (çerçevesiz, alanı dolduran) açar; modül ana formu kullanır.
    /// Dönen formun sahibi AParent'tır; çağıran, Busy True iken formu serbest bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; const ADef: TEntityDef;
      AEditClass: TfrmEntityEditClass): TfrmEntityList; static;
    /// Ekrandan ayrılmadan önce sorulur: yandaki kayıtta kaydedilmemiş değişiklik varsa onay ister.
    function CanLeave: Boolean;
    /// Liste ya da yandaki kayıt formu sunucudan yanıt bekliyor.
    property Busy: Boolean read GetBusy;
  end;

implementation

{$R *.dfm}

uses
  System.Generics.Defaults,
  System.JSON,
  System.Math,
  System.Threading,
  System.Types,
  Vcl.Themes,
  uIconLibrary,
  uApiClient,
  uAppContext,
  uClientLog,
  uAppTheme,
  uDateText,
  uDesignTokens,
  uNavPane,
  uJsonHelper,
  uLabelSets,
  uListExport,
  uListFilters,
  uListLayouts,
  uLiveForms,
  uLocalizer,
  uShortcuts,
  uUserGrants;

const
  C_FIELD_ITEMS    = 'items';
  C_FIELD_LANGUAGE = 'Language';
  C_FIELD_NAME_EN  = 'NameEN';
  C_FIELD_NAME_USR = 'NameUser';
  C_TITLE_PADDING  = 16;   // başlık metninin iki yanındaki toplam boşluk (96 DPI)
  C_FIXED_ROWS     = 1;
  C_FIELD_ICON_ID  = 'IconID';
  C_FIELD_STATUS   = 'Status';
  C_STATUS_ACTIVE  = 1;
  C_FIELD_ORDER    = 'Order';
  C_NO_ORDER       = -1;   // yan listede Order değeri olmayan satır ("(All)")
  // Yan liste satırları (96 DPI)
  C_SIDE_ITEM_HEIGHT = 20;
  C_SIDE_INDENT      = 14;
  // Durum sütununun metni ve ikonu bu caption kayıtlarından gelir.
  C_CAPTION_ACTIVE  = 10314;
  C_CAPTION_PASSIVE = 10313;
  C_NO_COLUMN      = -1;
  C_CAPTION_ALL    = 10155;   // All / Hepsi (liste süzgecinin ilk seçeneği)
  C_TEXT_ALL       = 'All';
  C_CAPTION_STATUS = 10306;   // Status / Durum
  C_TEXT_STATUS    = 'Status';
  // Çok dilli adı olmayan tabloda sıralamanın yapıldığı sütun: ikinci sütun kaydın adıdır.
  C_SORT_PLAIN_COLUMN = 1;

  // Çizilen hücreler (96 DPI ölçüleri)
  C_BASE_PPI         = 96;
  C_CELL_PAD         = 4;
  C_ICON_SIZE        = 16;
  C_ICON_GAP         = 6;
  C_STATUS_DOT       = 10;   // caption'ın ikonu yoksa çizilen nokta
  C_STATUS_MIN_WIDTH = 110;
  C_COLOR_ACTIVE     = C_TOKEN_COLOR_STATUS_SUCCESS;   // yeşil (Design\tokens.json)
  C_COLOR_PASSIVE    = C_TOKEN_COLOR_STATUS_NEUTRAL;   // gri
  // Toplu durum menüsünün değerleri (öğenin Tag'i) ve bir istekteki en çok kayıt (sunucuyla aynı, Sql\082).
  C_STATUS_PASSIVE    = 0;
  // Durum süzgecinin değerleri, kutudaki sırayla: Active, Passive, All (liste yordamında @Status < 0 = tümü).
  C_STATUS_FILTER: array[0..2] of Integer = (C_STATUS_ACTIVE, C_STATUS_PASSIVE, -1);
  C_FILTER_DROP_COUNT = 20;
  // Araç çubuğu (96 DPI)
  C_TOOL_MARGIN     = 24;
  C_TOOL_TOP        = 12;
  C_TOOL_BOTTOM     = 14;
  C_TOOL_GAP        = 12;
  C_TOOL_LABEL_GAP  = 6;
  C_TOOL_BUTTON_GAP = 6;
  C_TOOL_ROW_HEIGHT = 27;
  C_TOOL_ROW_GAP    = 8;
  C_SEARCH_MIN      = 140;
  C_SEARCH_MAX      = 260;
  C_FILTER_MIN      = 100;
  C_FILTER_MAX      = 190;
  C_STATUS_MIN      = 80;
  C_STATUS_MAX      = 110;
  C_BULK_MAX          = 500;
  C_FIELD_UPDATED     = 'updated';
  // Gizli sütunun genişliği: VCL grid'i negatif genişlikteki sütunu (çizgisiyle birlikte) çizmez.
  C_HIDDEN_WIDTH     = -1;
  // Listenin yanındaki kayıt (96 DPI). En az genişlik, giriş formlarının tasarım genişliğidir.
  C_EDIT_WIDTH       = 600;
  C_EDIT_MIN_WIDTH   = 560;
  C_LIST_MIN_WIDTH   = 260;
  C_SPLITTER_WIDTH   = 5;

class procedure TfrmEntityList.Open(const ADef: TEntityDef; AEditClass: TfrmEntityEditClass);
var
  LForm: TfrmEntityList;
begin
  LForm := TfrmEntityList.Create(nil);
  try
    LForm.Setup(ADef, AEditClass);
    LForm.ShowModal;
  finally
    LForm.Free;
  end;
end;

class function TfrmEntityList.CreateEmbedded(AParent: TWinControl; const ADef: TEntityDef;
  AEditClass: TfrmEntityEditClass): TfrmEntityList;
begin
  Result := TfrmEntityList.Create(AParent);
  try
    Result.BorderStyle      := bsNone;
    Result.Parent           := AParent;
    Result.Align            := alClient;
    Result.btnClose.Visible := False;
    Result.FBeside          := (AEditClass <> nil) and AEditClass.OpensBesideList;
    Result.Setup(ADef, AEditClass);
    Result.Visible := True;
  except
    Result.Free;
    raise;
  end;
end;

procedure TfrmEntityList.Setup(const ADef: TEntityDef; AEditClass: TfrmEntityEditClass);
var
  LIndex: Integer;
begin
  FDef       := ADef;
  FEditClass := AEditClass;
  // Tag = FormID: başlık ve yetki bu numaradan gelir.
  Tag := FDef.FormID;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.GlyphButton(btnRefresh, C_GLYPH_REFRESH);
  // Başlık çağıran tarafından çözülmüş gelir (alt tanımın adı).
  Caption               := FDef.Title;
  lblTitle.Caption      := Caption;
  lblInfo.Font.Color    := C_COLOR_TEXT_SECONDARY;
  // Alt tanımda tür sabittir; tür kutusu yalnızca tablonun tamamı listelenirken görünür.
  lblType.Visible       := (FDef.TypeFilter <> '') and (FDef.TypeValue <= 0);
  spnType.Visible       := lblType.Visible;
  AddTool(nil, edtSearch, C_SEARCH_MIN, C_SEARCH_MAX);
  SetupListFilter;
  if lblType.Visible and (FFilterBox <> nil) then
    AddTool(lblType, FFilterBox, C_FILTER_MIN, C_FILTER_MAX)
  else if lblType.Visible then
    AddTool(lblType, spnType, C_FILTER_MIN, C_FILTER_MIN);
  SetupExtraFilters;
  ArrangeTools;
  spnType.CheckRange    := True;
  spnType.AllowKeyEdit  := True;
  btnNew.Enabled        := TUserGrants.Can(FDef.FormID, gaCreate);
  // Ortak kısayollar (İ8): Ctrl+N yeni, Ctrl+F arama, F5 yenile.
  TShortcuts.Bind(Self, scNew, btnNew);
  TShortcuts.Bind(Self, scSearch, edtSearch);
  TShortcuts.Bind(Self, scRefresh, btnRefresh);
  FStatePanel := TStatePanel.CreateOver(grdList, btnRefreshClick);
  if FBeside then
  begin
    FEditWidth        := MulDiv(C_EDIT_WIDTH, CurrentPPI, C_BASE_PPI);
    grdList.OnClick   := GridClick;
    grdList.OnKeyDown := GridKeyDown;
  end;
  grdList.ColCount      := Length(FDef.Columns);
  grdList.RowCount      := C_FIXED_ROWS + 1;
  // Başlık genişlikleri grid'in yazı tipiyle ölçülür.
  grdList.Canvas.Font.Assign(grdList.Font);
  FNameCol   := C_NO_COLUMN;
  FStatusCol := C_NO_COLUMN;
  for LIndex := 0 to High(FDef.Columns) do
  begin
    // Başlık caption kaydından gelir (kullanıcının dilinde); sütun, başlığı sığacak kadar genişletilir.
    grdList.Cells[LIndex, 0]  := TEntityDefs.ColumnTitle(FDef.Columns[LIndex]);
    grdList.ColWidths[LIndex] := Max(FDef.Columns[LIndex].Width,
      grdList.Canvas.TextWidth(grdList.Cells[LIndex, 0]) + MulDiv(C_TITLE_PADDING, CurrentPPI, C_BASE_PPI));
    if FDef.Columns[LIndex].FieldName = C_COLUMN_NAME then
      FNameCol := LIndex
    else if SameText(FDef.Columns[LIndex].FieldName, C_FIELD_STATUS) then
    begin
      FStatusCol := LIndex;
      // Simge ve yazı sığsın.
      grdList.ColWidths[LIndex] := Max(grdList.ColWidths[LIndex], MulDiv(C_STATUS_MIN_WIDTH, CurrentPPI, C_BASE_PPI));
    end;
  end;
  SetupColumnsMenu;
  // İkon paketi yüklenemezse satırlar ikonsuz görünür.
  try
    TIconLibrary.Load;
  except
    on E: Exception do
      lblInfo.Caption := E.Message;
  end;
  pnlSide.Visible := HasSide;
  if HasSide then
  begin
    lblSide.Caption := FDef.Side.Title;
    // Satırlar elle çizilir: ana kayıtlar (Order = 0) kalın, altındakiler içeriden (SideDrawItem).
    lstSide.Style      := lbOwnerDrawFixed;
    lstSide.ItemHeight := MulDiv(C_SIDE_ITEM_HEIGHT, CurrentPPI, C_BASE_PPI);
    lstSide.OnDrawItem := SideDrawItem;
  end;
  // Seçim kutularının seçenekleri bir tablodan geliyorsa önce onlar okunur; listeler ardından başlar.
  if ((FFilterBox <> nil) and (FDef.ListFilter.Entity <> '')) or (Length(FExtraFilters) > 0) then
    LoadFilterItems
  else
    StartLists;
end;

// Listeleri okumaya başlar: yan liste varsa önce o (asıl liste, yan liste yüklenip ilk kayıt seçildikten sonra
// okunur), yoksa doğrudan asıl liste.
procedure TfrmEntityList.StartLists;
begin
  if HasSide then
    LoadSide
  else
    Reload;
end;

function TfrmEntityList.HasSide: Boolean;
begin
  Result := FDef.Side.Entity <> '';
end;

// Yan listeyi (ör. modüller) sunucudan okur.
procedure TfrmEntityList.LoadSide;
var
  LClient: THVApiClient;
  LEntity: string;
  LFilter: string;
  LJson: TJSONObject;
  LTicket: Integer;
begin
  LJson := TJSONObject.Create;
  try
    LJson.AddPair(C_FIELD_LANGUAGE, TLocalizer.Language);
    if FDef.Side.TypeField <> '' then
      LJson.AddPair(FDef.Side.TypeField, TJSONNumber.Create(FDef.Side.TypeValue));
    // Seçim kutusundaki değer yan listeyi de süzer (ör. ürüne göre modüller).
    if FDef.ListFilter.ApplyToSide and (FFilterBox <> nil) and (FFilterBox.ItemIndex > 0) and
      (FFilterBox.ItemIndex <= High(FFilterValues)) then
      LJson.AddPair(FDef.ListFilter.Field, TJSONNumber.Create(FFilterValues[FFilterBox.ItemIndex]));
    LFilter := LJson.ToJSON;
  finally
    LJson.Free;
  end;
  LClient := TAppContext.Client;
  LEntity := FDef.Side.Entity;
  SetBusy(True);
  LTicket := TLiveForms.Ticket(Self);
  TTask.Run(
    procedure
    var
      LError: string;
      LResult: string;
    begin
      LError  := '';
      LResult := '';
      try
        LResult := LClient.EntityList(LEntity, LFilter);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          // Form yanıt beklenirken serbest kaldıysa sonuç atılır.
          if TLiveForms.IsLive(LTicket) then
            SideLoaded(LResult, LError);
        end);
    end);
end;

// Yan liste: en üstte "tümü", altında kayıtlar (kullanıcı dilindeki ad; yoksa İngilizcesi).
// İlk kayıt seçilir ve asıl liste onunla okunur; yan liste okunamadıysa asıl liste süzgeçsiz okunur.
procedure TfrmEntityList.SideLoaded(const AJson: string; const AError: string);
var
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LJson: TJSONValue;
  LOrder: Integer;
  LText: string;
begin
  SetBusy(False);
  FSideIds    := [0];
  FSideOrders := [C_NO_ORDER];
  lstSide.Items.BeginUpdate;
  try
    lstSide.Items.Clear;
    lstSide.Items.Add(TLocalizer.Text('EntityList.SideAll', '(All)'));
    LJson := TJSONObject.ParseJSONValue(AJson);
    try
      LItems := nil;
      if LJson is TJSONObject then
        LItems := TJsonHelper.Find(TJSONObject(LJson), C_FIELD_ITEMS);
      if LItems is TJSONArray then
      begin
        for LIndex := 0 to TJSONArray(LItems).Count - 1 do
        begin
          if TJSONArray(LItems).Items[LIndex] is TJSONObject then
          begin
            LItem := TJSONObject(TJSONArray(LItems).Items[LIndex]);
            // Yan liste bir seçim listesidir: pasif kayıtlar (Status <> 1) alınmaz. Status kolonu olmayan
            // tabloda kayıt pasif sayılmaz.
            if (TJsonHelper.Find(LItem, C_FIELD_STATUS) = nil) or
              (TJsonHelper.Int(LItem, C_FIELD_STATUS) = C_STATUS_ACTIVE) then
            begin
              LText := TJsonHelper.Str(LItem, C_FIELD_NAME_USR);
              if LText = '' then
                LText := TJsonHelper.Str(LItem, C_FIELD_NAME_EN);
              lstSide.Items.Add(LText);
              FSideIds    := FSideIds + [TJsonHelper.Int(LItem, FDef.Side.KeyField)];
              // Düz yan listede (Side.Flat) Order kırılım değildir: girinti / kalın yazı yok.
              if FDef.Side.Flat then
                LOrder := C_NO_ORDER
              else
                LOrder := TJsonHelper.Int(LItem, C_FIELD_ORDER, C_NO_ORDER);
              FSideOrders := FSideOrders + [LOrder];
            end;
          end;
        end;
      end;
    finally
      LJson.Free;
    end;
  finally
    lstSide.Items.EndUpdate;
  end;
  FSideIndex        := Min(1, High(FSideIds));
  lstSide.ItemIndex := FSideIndex;
  Reload;
  if AError <> '' then
    lblInfo.Caption := AError;
end;

procedure TfrmEntityList.lstSideClick(Sender: TObject);
begin
  if FBusy then
    // Önceki istek sürüyor; seçim eski satırda kalır.
    lstSide.ItemIndex := FSideIndex
  else if lstSide.ItemIndex <> FSideIndex then
  begin
    FSideIndex := lstSide.ItemIndex;
    Reload;
  end;
end;

procedure TfrmEntityList.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Arka plandaki isteğin sonucu forma döneceği için istek sürerken form kapatılmaz.
  CanClose := not Busy;
end;

{ Kaydın listenin yanında açılması }

function TfrmEntityList.EditOpen: Boolean;
begin
  Result := (FEditPanel <> nil) and FEditPanel.Visible;
end;

function TfrmEntityList.GetBusy: Boolean;
begin
  Result := FBusy or ((FEdit <> nil) and FEdit.Busy);
end;

function TfrmEntityList.CanLeave: Boolean;
begin
  Result := not EditOpen or FEdit.ConfirmLeave;
end;

// Kayıt alanı, ayırıcı ve kayıt formu ilk kayıt açılırken oluşturulur.
procedure TfrmEntityList.CreateEdit;
begin
  if FEdit <> nil then
    Exit;
  if FEditPanel = nil then
  begin
    FEditPanel             := TPanel.Create(Self);
    FEditPanel.Visible     := False;
    FEditPanel.BevelOuter  := bvNone;
    FEditPanel.ShowCaption := False;
    FEditPanel.Width       := FEditWidth;
    FEditPanel.Parent      := Self;
    FEditPanel.Align       := alRight;
    FEditSplitter          := TSplitter.Create(Self);
    FEditSplitter.Visible  := False;
    FEditSplitter.Width    := MulDiv(C_SPLITTER_WIDTH, CurrentPPI, C_BASE_PPI);
    FEditSplitter.MinSize  := MulDiv(C_LIST_MIN_WIDTH, CurrentPPI, C_BASE_PPI);
    FEditSplitter.Parent   := Self;
    FEditSplitter.Align    := alRight;
    FEditSplitter.OnMoved  := SplitterMoved;
  end;
  FEdit := FEditClass.CreateBeside(FEditPanel, FDef.FormID, FDef.TypeFilter, FDef.TypeValue, FDef.Title);
  FEdit.OnClosed   := EditClosed;
  FEdit.OnFinished := EditFinished;
  // Odak listedeyken de Ctrl+S açık kaydı kaydeder.
  TShortcuts.Bind(Self, scSave, FEdit.btnSave);
end;

procedure TfrmEntityList.SetEditVisible(AVisible: Boolean);
begin
  if AVisible = EditOpen then
    Exit;
  if AVisible then
  begin
    FEditPanel.Visible := True;
    ArrangeEdit;
  end
  else
  begin
    if grdList.CanFocus then
      grdList.SetFocus;
    FEditSplitter.Visible := False;
    FEditPanel.Visible    := False;
    if FStatePanel.Visible then
      FStatePanel.FitToHost;
  end;
end;

// Kayıt alanının genişliği: kullanıcının seçtiği, liste ve kayıt için en az genişlikler arasında. İkisi birlikte
// sığmıyorsa (dar pencere) kayıt listenin yerini alır; kapatılınca liste geri gelir.
procedure TfrmEntityList.ArrangeEdit;
var
  LAvailable: Integer;
  LMinEdit: Integer;
  LMinList: Integer;
begin
  if not EditOpen then
    Exit;
  LAvailable := ClientWidth;
  if pnlSide.Visible then
    Dec(LAvailable, pnlSide.Width);
  LMinEdit := MulDiv(C_EDIT_MIN_WIDTH, CurrentPPI, C_BASE_PPI);
  LMinList := MulDiv(C_LIST_MIN_WIDTH, CurrentPPI, C_BASE_PPI) + FEditSplitter.Width;
  DisableAlign;
  try
    FEditSplitter.Visible := LAvailable >= LMinEdit + LMinList;
    if FEditSplitter.Visible then
      FEditPanel.Width := EnsureRange(FEditWidth, LMinEdit, LAvailable - LMinList)
    else
      FEditPanel.Width := Max(LAvailable, 0);
    // Sağa yaslananlar sağ kenarlarına göre dizilir: kayıt alanı en sağda, ayırıcı onun solunda.
    FEditPanel.Left    := ClientWidth;
    FEditSplitter.Left := 0;
  finally
    EnableAlign;
  end;
  if FStatePanel.Visible then
    FStatePanel.FitToHost;
end;

procedure TfrmEntityList.Resize;
begin
  inherited;
  ArrangeTools;
  ArrangeEdit;
end;

procedure TfrmEntityList.SplitterMoved(Sender: TObject);
begin
  FEditWidth := FEditPanel.Width;
  ArrangeEdit;
end;

// Kaydı listenin yanında açar; AID = 0 yeni kayıttır. Açık kayıtta kaydedilmemiş değişiklik varsa sorulur;
// vazgeçilirse listede açık kaydın satırı yeniden seçilir.
procedure TfrmEntityList.ShowBeside(AID: Integer);
begin
  if Busy then
    Exit;
  CreateEdit;
  if EditOpen and not FEdit.ConfirmLeave then
    SelectId(FEdit.RecordID)
  else
  begin
    FSyncPending := False;
    SetEditVisible(True);
    if AID > 0 then
      FEdit.ShowRecord(AID)
    else
      FEdit.ShowNew(NewDefaultsJson);
  end;
end;

// Listede AID kaydının satırını seçer; kayıt listede yoksa (ör. arama dışında kaldı) seçim değişmez.
procedure TfrmEntityList.SelectId(AID: Integer);
var
  LIndex: Integer;
  LRow: Integer;
begin
  LRow := C_NO_COLUMN;
  for LIndex := 0 to High(FIds) do
  begin
    if (AID > 0) and (FIds[LIndex] = AID) then
      LRow := LIndex + C_FIXED_ROWS;
  end;
  if (LRow = C_NO_COLUMN) or (LRow = grdList.Row) then
    Exit;
  FFilling := True;
  try
    grdList.Row := LRow;
  finally
    FFilling := False;
  end;
end;

// Izgarada satır değişti (fare ya da klavye). Birden çok satır seçiliyorsa kayıt değiştirilmez.
procedure TfrmEntityList.GridClick(Sender: TObject);
begin
  if FFilling or not EditOpen then
    Exit;
  FSyncPending := grdList.Selection.Top = grdList.Selection.Bottom;
  if FSyncPending then
    PostMessage(Handle, C_WM_SYNC_RECORD, 0, 0);
end;

procedure TfrmEntityList.GridKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_RETURN) and (Shift = []) then
  begin
    Key := 0;
    OpenSelected;
  end;
end;

procedure TfrmEntityList.WMSyncRecord(var Message: TMessage);
begin
  // Fare hâlâ basılı (satır aralığı seçiliyor olabilir): bırakılınca OnClick yeniden bildirir.
  if GetCapture <> grdList.Handle then
    SyncRecord;
end;

// Bekleyen işi yapar: önce değişen kayıt için liste yenilenir, ardından listede seçilen kayıt açılır. Liste ya da
// kayıt meşgulse iş bekler; işlem bitince (ListLoaded, EditFinished) yeniden çağrılır.
procedure TfrmEntityList.SyncRecord;
var
  LId: Integer;
begin
  if FEdit = nil then
    Exit;
  if FEdit.TakeChanged then
    FReloadPending := True;
  if Busy then
    Exit;
  if FReloadPending then
  begin
    FReloadPending := False;
    Reload;
  end
  else if FSyncPending then
  begin
    FSyncPending := False;
    LId          := SelectedId;
    if EditOpen and (LId > 0) and (LId <> FEdit.RecordID) then
      ShowBeside(LId);
  end;
end;

procedure TfrmEntityList.EditClosed(Sender: TObject);
begin
  FSyncPending := False;
  SetEditVisible(False);
  SyncRecord;
end;

procedure TfrmEntityList.EditFinished(Sender: TObject);
begin
  SyncRecord;
end;

procedure TfrmEntityList.SetBusy(ABusy: Boolean);
var
  LFilter: TExtraFilter;
begin
  FBusy              := ABusy;
  btnRefresh.Enabled := not ABusy;
  btnExport.Enabled  := not ABusy;
  if FFilterBox <> nil then
    FFilterBox.Enabled := not ABusy;
  if FStatusBox <> nil then
    FStatusBox.Enabled := not ABusy;
  for LFilter in FExtraFilters do
    LFilter.Box.Enabled := not ABusy;
  btnDetails.Enabled := not ABusy;
  btnClose.Enabled   := not ABusy;
  btnNew.Enabled     := not ABusy and TUserGrants.Can(FDef.FormID, gaCreate);
  if ABusy then
    lblInfo.Caption := TLocalizer.Text('EntityList.Loading', 'Loading...');
end;

// Liste yordamına gidecek süzgeçler: kullanıcının dili, (varsa) tür ve yan listede seçilen kayıt.
function TfrmEntityList.FilterJson: string;
var
  LFilter: TExtraFilter;
  LJson: TJSONObject;
begin
  LJson := TJSONObject.Create;
  try
    // İkinci ad sütununun dili: kullanıcının dili; kullanıcı İngilizce kullanıyorsa Türkçe.
    if FDef.HasLanguage then
      LJson.AddPair(C_FIELD_LANGUAGE, TLocalizer.ListLanguage);
    if (FDef.TypeFilter <> '') and (FDef.TypeValue > 0) then
      LJson.AddPair(FDef.TypeFilter, TJSONNumber.Create(FDef.TypeValue))
    else if FDef.TypeFilter <> '' then
      LJson.AddPair(FDef.TypeFilter, TJSONNumber.Create(Int64(Round(spnType.Value))));
    // Seçim kutusunda "All" dışında bir seçenek varsa onun değeri süzgeç olarak gider.
    if (FFilterBox <> nil) and (FFilterBox.ItemIndex > 0) and (FFilterBox.ItemIndex <= High(FFilterValues)) then
      LJson.AddPair(FDef.ListFilter.Field, TJSONNumber.Create(FFilterValues[FFilterBox.ItemIndex]));
    if HasSide and (FSideIndex >= 0) and (FSideIndex <= High(FSideIds)) and (FSideIds[FSideIndex] > 0) then
      LJson.AddPair(FDef.Side.FilterField, TJSONNumber.Create(FSideIds[FSideIndex]));
    if (FStatusBox <> nil) and (FStatusBox.ItemIndex >= 0) then
      LJson.AddPair(C_FIELD_STATUS, TJSONNumber.Create(C_STATUS_FILTER[FStatusBox.ItemIndex]));
    for LFilter in FExtraFilters do
    begin
      if ExtraValue(LFilter) > 0 then
        LJson.AddPair(LFilter.Field, TJSONNumber.Create(ExtraValue(LFilter)));
    end;
    Result := LJson.ToJSON;
  finally
    LJson.Free;
  end;
end;

procedure TfrmEntityList.Reload;
var
  LClient: THVApiClient;
  LEntity: string;
  LFilter: string;
  LTicket: Integer;
begin
  if FBusy then
    Exit;
  LClient := TAppContext.Client;
  LEntity := FDef.Name;
  LFilter := FilterJson;
  SetBusy(True);
  // Izgara boşken yükleniyor durumu gösterilir; dolu ızgara yenilenirken eski kayıtlar görünür kalır.
  if Length(FRows) = 0 then
    FStatePanel.ShowState(vsLoading);
  LTicket := TLiveForms.Ticket(Self);
  TTask.Run(
    procedure
    var
      LError: string;
      LJson: string;
      LState: TViewState;
    begin
      LError := '';
      LJson  := '';
      LState := vsData;
      try
        LJson := LClient.EntityList(LEntity, LFilter);
      except
        on E: Exception do
        begin
          LError := E.Message;
          LState := TViewStates.OfException(E);
        end;
      end;
      TThread.Queue(nil,
        procedure
        begin
          // Form yanıt beklenirken serbest kaldıysa sonuç atılır.
          if TLiveForms.IsLive(LTicket) then
            ListLoaded(LJson, LError, LState);
        end);
    end);
end;

procedure TfrmEntityList.ListLoaded(const AJson: string; const AError: string; AState: TViewState);
begin
  SetBusy(False);
  if AError <> '' then
  begin
    FRows   := nil;
    FRowIds := nil;
    ApplyFilter;
    lblInfo.Caption := AError;
    FStatePanel.ShowError(AState, AError);
  end
  else
  begin
    ParseRows(AJson);
    SortRows;
    ApplyFilter;
  end;
  SyncRecord;
end;

// Sunucu yanıtını ({"items":[{...}, ...]}) sütun sırasıyla metin satırlarına çevirir.
procedure TfrmEntityList.ParseRows(const AJson: string);
var
  LCol: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LJson: TJSONValue;
  LRow: Integer;
  LText: string;
begin
  FRows      := nil;
  FRowIds    := nil;
  FRowIcons  := nil;
  FRowStatus := nil;
  FHasIcons  := False;
  LJson      := TJSONObject.ParseJSONValue(AJson);
  try
    if not (LJson is TJSONObject) then
      Exit;
    LItems := TJsonHelper.Find(TJSONObject(LJson), C_FIELD_ITEMS);
    if not (LItems is TJSONArray) then
      Exit;
    SetLength(FRows, TJSONArray(LItems).Count);
    SetLength(FRowIds, TJSONArray(LItems).Count);
    SetLength(FRowIcons, TJSONArray(LItems).Count);
    SetLength(FRowStatus, TJSONArray(LItems).Count);
    for LRow := 0 to TJSONArray(LItems).Count - 1 do
    begin
      SetLength(FRows[LRow], Length(FDef.Columns));
      if TJSONArray(LItems).Items[LRow] is TJSONObject then
      begin
        LItem         := TJSONObject(TJSONArray(LItems).Items[LRow]);
        FRowIds[LRow] := TJsonHelper.Int(LItem, FDef.KeyField);
        // IconID ve Status sütun olarak istenmemiş olsa da satırdan okunur (kolon yoksa 0).
        FRowIcons[LRow]  := TJsonHelper.Int(LItem, C_FIELD_ICON_ID);
        FRowStatus[LRow] := TJsonHelper.Int(LItem, C_FIELD_STATUS);
        FHasIcons        := FHasIcons or (FRowIcons[LRow] > 0);
        for LCol := 0 to High(FDef.Columns) do
        begin
          // Ad sütunu İngilizce adı gösterir; ikinci dil kendi sütunundadır (C_COLUMN_NAME_USER).
          if FDef.Columns[LCol].FieldName = C_COLUMN_NAME then
            LText := TJsonHelper.Str(LItem, C_FIELD_NAME_EN)
          else
            LText := TJsonHelper.LocalTimeText(TJsonHelper.Str(LItem, FDef.Columns[LCol].FieldName));
          FRows[LRow][LCol] := LText;
        end;
      end;
    end;
  finally
    LJson.Free;
  end;
end;

// Tanımda liste süzgeci varsa tür kutusunun yerine bir seçim kutusu konur (yerini ArrangeTools verir). İlk seçenek
// "All"dır; diğerleri seçim listesinden (LabelSet) ya da tanımdaki sabit seçeneklerden gelir; seçenekler bir tablodan
// geliyorsa (ListFilter.Entity) açılışta okunup sonradan eklenir (LoadFilterItems). Seçim değişince liste sunucudan
// yeniden okunur.
procedure TfrmEntityList.SetupListFilter;
var
  LIndex: Integer;
  LItem: TLabelItem;
begin
  if FDef.ListFilter.Field = '' then
    Exit;
  lblType.Caption := TLocalizer.Caption(FDef.ListFilter.CaptionID, FDef.ListFilter.Title);
  lblType.Visible := True;
  spnType.Visible := False;
  FFilterBox        := TComboBox.Create(Self);
  FFilterBox.Parent := pnlTools;
  FFilterBox.Style  := csDropDownList;
  FFilterBox.TabOrder := btnRefresh.TabOrder;
  FFilterBox.Items.Add(TLocalizer.Caption(C_CAPTION_ALL, C_TEXT_ALL));
  FFilterValues := [0];
  if FDef.ListFilter.LabelSet <> '' then
  begin
    for LItem in TLabelSets.Items(FDef.ListFilter.LabelSet) do
    begin
      FFilterBox.Items.Add(LItem.Name);
      FFilterValues := FFilterValues + [LItem.CaptionID];
    end;
  end
  else
  begin
    for LIndex := 0 to High(FDef.ListFilter.Values) do
    begin
      FFilterBox.Items.Add(TLocalizer.Caption(FDef.ListFilter.Captions[LIndex], FDef.ListFilter.Texts[LIndex]));
      FFilterValues := FFilterValues + [FDef.ListFilter.Values[LIndex]];
    end;
  end;
  FFilterBox.ItemIndex := 0;
  FFilterBox.OnChange  := FilterBoxChange;
end;

// Araç çubuğuna etiketiyle birlikte bir seçim kutusu ekler. Yerini ArrangeTools verir.
function TfrmEntityList.AddFilterBox(const ATitle: string; AMinWidth: Integer; AMaxWidth: Integer): TComboBox;
var
  LLabel: TLabel;
begin
  LLabel               := TLabel.Create(Self);
  LLabel.Parent        := pnlTools;
  LLabel.ShowAccelChar := False;
  LLabel.Caption       := ATitle;
  Result               := TComboBox.Create(Self);
  Result.Parent        := pnlTools;
  Result.Style         := csDropDownList;
  Result.DropDownCount := C_FILTER_DROP_COUNT;
  // Sekme sırası: arama kutusundan sonra, düğmelerden önce.
  Result.TabOrder      := btnRefresh.TabOrder;
  AddTool(LLabel, Result, AMinWidth, AMaxWidth);
end;

procedure TfrmEntityList.AddTool(ALabel: TLabel; AControl: TWinControl; AMinWidth: Integer; AMaxWidth: Integer);
var
  LTool: TToolItem;
begin
  LTool.TitleLabel := ALabel;
  LTool.Control    := AControl;
  LTool.MinWidth   := AMinWidth;
  LTool.MaxWidth   := AMaxWidth;
  FTools           := FTools + [LTool];
end;

// Araç çubuğunu yerleştirir: solda arama ve süzgeçler, sağda düğmeler, hepsi aynı satırda. Yer azaldıkça kutular en
// az genişliklerine kadar daralır; yine sığmıyorsa düğmeler, o da yetmezse süzgeçler alt satıra geçer.
procedure TfrmEntityList.ArrangeTools;
var
  LAvailable: Integer;
  LButton: TButton;
  LButtons: TArray<TButton>;
  LButtonsWidth: Integer;
  LFixed: Integer;
  LHeight: Integer;
  LLabelWidth: Integer;
  LLeft: Integer;
  LMargin: Integer;
  LMax: Integer;
  LMin: Integer;
  LRoom: Integer;
  LRowHeight: Integer;
  LTool: TToolItem;
  LTop: Integer;
  LWidth: Integer;
  LWrap: Boolean;

  function ScaledPx(AValue: Integer): Integer;
  begin
    Result := MulDiv(AValue, CurrentPPI, C_BASE_PPI);
  end;

begin
  // Setup'tan önce (form oluşurken) kutular henüz belli değildir.
  if Length(FTools) = 0 then
    Exit;
  LButtons := [btnRefresh, btnExport, btnNew, btnDetails];
  if btnClose.Visible then
    LButtons := LButtons + [btnClose];
  LButtonsWidth := ScaledPx(C_TOOL_BUTTON_GAP) * High(LButtons);
  for LButton in LButtons do
    Inc(LButtonsWidth, LButton.Width);
  LFixed := ScaledPx(C_TOOL_GAP) * High(FTools);
  LMin   := 0;
  LMax   := 0;
  for LTool in FTools do
  begin
    if LTool.TitleLabel <> nil then
      Inc(LFixed, LTool.TitleLabel.Width + ScaledPx(C_TOOL_LABEL_GAP));
    Inc(LMin, ScaledPx(LTool.MinWidth));
    Inc(LMax, ScaledPx(LTool.MaxWidth));
  end;
  LMargin    := ScaledPx(C_TOOL_MARGIN);
  LAvailable := pnlTools.ClientWidth - 2 * LMargin;
  LWrap      := LFixed + LMin + ScaledPx(C_TOOL_GAP) + LButtonsWidth > LAvailable;
  LRoom      := LAvailable - LFixed;
  if not LWrap then
    Dec(LRoom, ScaledPx(C_TOOL_GAP) + LButtonsWidth);
  LRoom      := EnsureRange(LRoom, LMin, LMax);
  LRowHeight := ScaledPx(C_TOOL_ROW_HEIGHT);
  LLeft      := LMargin;
  LTop       := ScaledPx(C_TOOL_TOP);
  for LTool in FTools do
  begin
    LWidth := ScaledPx(LTool.MinWidth) +
      MulDiv(ScaledPx(LTool.MaxWidth) - ScaledPx(LTool.MinWidth), LRoom - LMin, Max(LMax - LMin, 1));
    LLabelWidth := 0;
    if LTool.TitleLabel <> nil then
      LLabelWidth := LTool.TitleLabel.Width + ScaledPx(C_TOOL_LABEL_GAP);
    if (LLeft > LMargin) and (LLeft + LLabelWidth + LWidth > LMargin + LAvailable) then
    begin
      LLeft := LMargin;
      Inc(LTop, LRowHeight + ScaledPx(C_TOOL_ROW_GAP));
    end;
    if LTool.TitleLabel <> nil then
      LTool.TitleLabel.SetBounds(LLeft, LTop + (LRowHeight - LTool.TitleLabel.Height) div 2, LTool.TitleLabel.Width,
        LTool.TitleLabel.Height);
    Inc(LLeft, LLabelWidth);
    LTool.Control.SetBounds(LLeft, LTop + (LRowHeight - LTool.Control.Height) div 2, LWidth, LTool.Control.Height);
    Inc(LLeft, LWidth + ScaledPx(C_TOOL_GAP));
  end;
  LLeft := LMargin;
  if LWrap then
    Inc(LTop, LRowHeight + ScaledPx(C_TOOL_ROW_GAP))
  else
    Inc(LLeft, LAvailable - LButtonsWidth);
  for LButton in LButtons do
  begin
    LButton.SetBounds(LLeft, LTop + (LRowHeight - LButton.Height) div 2, LButton.Width, LButton.Height);
    Inc(LLeft, LButton.Width + ScaledPx(C_TOOL_BUTTON_GAP));
  end;
  LHeight := LTop + LRowHeight + ScaledPx(C_TOOL_BOTTOM);
  if pnlTools.Height <> LHeight then
  begin
    pnlTools.Height := LHeight;
    if (FStatePanel <> nil) and FStatePanel.Visible then
      FStatePanel.FitToHost;
  end;
end;

// Listenin ek süzgeçleri (TListFilters; web ile aynı): durum ve alan kutuları.
// Alan kutularının seçenekleri LoadFilterItems ile okunup FillExtraFilters'ta eklenir.
procedure TfrmEntityList.SetupExtraFilters;
var
  LField: TListFilterField;
  LFields: TArray<TListFilterField>;
  LFilter: TExtraFilter;
begin
  if not TListFilters.TryFind(FDef.Name, FDef.TypeValue, LFields) then
    Exit;
  FStatusBox := AddFilterBox(TLocalizer.Caption(C_CAPTION_STATUS, C_TEXT_STATUS), C_STATUS_MIN, C_STATUS_MAX);
  FStatusBox.Items.Add(TLocalizer.Caption(C_CAPTION_ACTIVE, 'Active'));
  FStatusBox.Items.Add(TLocalizer.Caption(C_CAPTION_PASSIVE, 'Passive'));
  FStatusBox.Items.Add(TLocalizer.Caption(C_CAPTION_ALL, C_TEXT_ALL));
  FStatusBox.ItemIndex := 0;
  FStatusBox.OnChange  := FilterBoxChange;
  for LField in LFields do
  begin
    LFilter := Default(TExtraFilter);
    if TEntityLookups.TryFind(FDef.Name, LField.Field, FDef.TypeValue, LFilter.Lookup) then
    begin
      LFilter.Field  := LField.Field;
      LFilter.Values := [0];
      LFilter.Box    := AddFilterBox(TLocalizer.Caption(LField.CaptionID, LField.Title), C_FILTER_MIN, C_FILTER_MAX);
      LFilter.Box.Items.Add(TLocalizer.Caption(C_CAPTION_ALL, C_TEXT_ALL));
      LFilter.Box.ItemIndex := 0;
      LFilter.Box.OnChange  := FilterBoxChange;
      FExtraFilters := FExtraFilters + [LFilter];
    end;
  end;
end;

// Ek süzgeçte seçili değer; "All" ise 0.
function TfrmEntityList.ExtraValue(const AFilter: TExtraFilter): Integer;
begin
  Result := 0;
  if (AFilter.Box.ItemIndex > 0) and (AFilter.Box.ItemIndex <= High(AFilter.Values)) then
    Result := AFilter.Values[AFilter.Box.ItemIndex];
end;

// Okunan seçenekler ek süzgeç kutularına yazılır (pasif kayıtlar alınmaz). Okunamayan listede yalnızca "All" kalır.
procedure TfrmEntityList.FillExtraFilters;
var
  LIndex: Integer;
  LRow: TEntityLookupRow;
  LRows: TArray<TEntityLookupRow>;
begin
  for LIndex := 0 to High(FExtraFilters) do
  begin
    if TEntityLookups.TryRows(FExtraFilters[LIndex].Lookup, LRows) then
    begin
      for LRow in LRows do
      begin
        if not LRow.Passive then
        begin
          FExtraFilters[LIndex].Box.Items.Add(LRow.Name);
          FExtraFilters[LIndex].Values := FExtraFilters[LIndex].Values + [LRow.ID];
        end;
      end;
    end;
  end;
end;

// Yeni kayıt, listedeki seçimlerle açılır: seçim kutusundaki değer (ör. ürün, operatör tipi, otel / grup) ve
// yan listede seçili kayıt (ör. modül) formdaki aynı adlı alanlara yazılır. Seçim yoksa ("All") boş döner.
function TfrmEntityList.NewDefaultsJson: string;
var
  LFilter: TExtraFilter;
  LJson: TJSONObject;
begin
  Result := '';
  LJson  := TJSONObject.Create;
  try
    if (FFilterBox <> nil) and (FFilterBox.ItemIndex > 0) and (FFilterBox.ItemIndex <= High(FFilterValues)) then
      LJson.AddPair(FDef.ListFilter.Field, TJSONNumber.Create(FFilterValues[FFilterBox.ItemIndex]));
    if HasSide and (FSideIndex >= 0) and (FSideIndex <= High(FSideIds)) and (FSideIds[FSideIndex] > 0) then
      LJson.AddPair(FDef.Side.FilterField, TJSONNumber.Create(FSideIds[FSideIndex]));
    for LFilter in FExtraFilters do
    begin
      if ExtraValue(LFilter) > 0 then
        LJson.AddPair(LFilter.Field, TJSONNumber.Create(ExtraValue(LFilter)));
    end;
    if LJson.Count > 0 then
      Result := LJson.ToJSON;
  finally
    LJson.Free;
  end;
end;

// Yan listenin satırı: Order = 0 olan kayıt (ana kayıt, ör. modül grubu) kalın yazılır; Order > 0 olanların
// metni biraz içeriden başlar. "(All)" ve Order değeri olmayan kayıtlar düz yazılır.
procedure TfrmEntityList.SideDrawItem(AControl: TWinControl; AIndex: Integer; ARect: TRect;
  AState: TOwnerDrawState);
var
  LCanvas: TCanvas;
  LOrder: Integer;
  LRect: TRect;
  LText: string;
begin
  if (AIndex < 0) or (AIndex >= lstSide.Items.Count) then
    Exit;
  LCanvas := lstSide.Canvas;
  if odSelected in AState then
  begin
    LCanvas.Brush.Color := StyleServices.GetSystemColor(clHighlight);
    LCanvas.Font.Color  := StyleServices.GetSystemColor(clHighlightText);
  end
  else
  begin
    LCanvas.Brush.Color := StyleServices.GetSystemColor(clWindow);
    LCanvas.Font.Color  := StyleServices.GetSystemColor(clWindowText);
  end;
  LCanvas.FillRect(ARect);
  LOrder := C_NO_ORDER;
  if AIndex <= High(FSideOrders) then
    LOrder := FSideOrders[AIndex];
  if LOrder = 0 then
    LCanvas.Font.Style := [fsBold]
  else
    LCanvas.Font.Style := [];
  LRect := ARect;
  Inc(LRect.Left, MulDiv(C_CELL_PAD, CurrentPPI, C_BASE_PPI));
  if LOrder > 0 then
    Inc(LRect.Left, MulDiv(C_SIDE_INDENT, CurrentPPI, C_BASE_PPI));
  LText := lstSide.Items[AIndex];
  LCanvas.Brush.Style := bsClear;
  DrawText(LCanvas.Handle, PChar(LText), Length(LText), LRect,
    DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
end;

// Seçim değişti: yan liste de süzülüyorsa önce o, yoksa asıl liste yeniden okunur.
procedure TfrmEntityList.FilterBoxChange(Sender: TObject);
begin
  if FBusy then
    Exit;
  if HasSide and FDef.ListFilter.ApplyToSide then
    LoadSide
  else
    Reload;
end;

// Seçenekleri tablodan gelen seçim kutusunun kaynağı (TEntityLookups önbelleği).
function TfrmEntityList.FilterLookup: TEntityLookup;
begin
  Result              := Default(TEntityLookup);
  Result.TargetEntity := FDef.ListFilter.Entity;
  Result.TargetType   := FDef.ListFilter.EntityType;
end;

// Seçim kutularının seçeneklerini arka planda okur (önbellekteyse sunucuya gidilmez). Bir liste okunamazsa
// diğerleri yine okunur.
procedure TfrmEntityList.LoadFilterItems;
var
  LClient: THVApiClient;
  LFilter: TExtraFilter;
  LLookups: TArray<TEntityLookup>;
  LTicket: Integer;
begin
  LClient  := TAppContext.Client;
  LLookups := nil;
  if FDef.ListFilter.Entity <> '' then
    LLookups := [FilterLookup];
  for LFilter in FExtraFilters do
    LLookups := LLookups + [LFilter.Lookup];
  SetBusy(True);
  LTicket := TLiveForms.Ticket(Self);
  TTask.Run(
    procedure
    var
      LError: string;
      LLookup: TEntityLookup;
    begin
      LError := '';
      for LLookup in LLookups do
      begin
        try
          TEntityLookups.Ensure(LClient, LLookup);
        except
          on E: Exception do
          begin
            LError := E.Message;
            TClientLog.Error('List filter options could not be loaded: ' + E.Message);
          end;
        end;
      end;
      TThread.Queue(nil,
        procedure
        begin
          // Form yanıt beklenirken serbest kaldıysa sonuç atılır.
          if TLiveForms.IsLive(LTicket) then
            FilterItemsLoaded(LError);
        end);
    end);
end;

// Seçenekler okundu: kullanımdaki kayıtlar kutuya eklenir, tanımdaki varsayılan seçilir ve listeler başlar.
// Seçenekler okunamadıysa kutuda yalnızca "All" kalır.
procedure TfrmEntityList.FilterItemsLoaded(const AError: string);
var
  LRow: TEntityLookupRow;
  LRows: TArray<TEntityLookupRow>;
  LSelect: Integer;
begin
  SetBusy(False);
  if AError <> '' then
    lblInfo.Caption := AError;
  FillExtraFilters;
  LSelect := 0;
  if (FFilterBox <> nil) and (FDef.ListFilter.Entity <> '') and TEntityLookups.TryRows(FilterLookup, LRows) then
  begin
    for LRow in LRows do
    begin
      if not LRow.Passive then
      begin
        FFilterBox.Items.Add(LRow.Name);
        FFilterValues := FFilterValues + [LRow.ID];
        if LRow.ID = FDef.ListFilter.DefaultValue then
          LSelect := High(FFilterValues);
      end;
    end;
  end;
  if FFilterBox <> nil then
    FFilterBox.ItemIndex := LSelect;
  StartLists;
end;

// Liste ada göre sıralıdır (sunucunun sırası ne olursa olsun; TEntityDef.ServerOrder olan tablolar hariç,
// onlar sunucunun sırasıyla kalır): büyük/küçük harfe bakılmaz, yerel dil
// kurallarıyla; adı aynı olanlar kayıt numarasına göre. Ad sütunu: çok dilli tablolarda İngilizce ad (Name),
// diğerlerinde ikinci sütun (ör. Users: Full name, Company: Company name).
procedure TfrmEntityList.SortRows;
var
  LCol: Integer;
  LIcons: TArray<Integer>;
  LIds: TArray<Integer>;
  LIndex: Integer;
  LOrder: TArray<Integer>;
  LRows: TArray<TArray<string>>;
  LStatus: TArray<Integer>;
begin
  // Sunucunun sırasıyla gösterilecek tablolarda (ör. System: Type, Group, Lines, Order) sıralama yapılmaz.
  if FDef.ServerOrder then
    Exit;
  LCol := FNameCol;
  if LCol = C_NO_COLUMN then
    LCol := Min(C_SORT_PLAIN_COLUMN, High(FDef.Columns));
  if (LCol < 0) or (Length(FRows) < 2) then
    Exit;
  LRows   := FRows;
  LIds    := FRowIds;
  LIcons  := FRowIcons;
  LStatus := FRowStatus;
  SetLength(LOrder, Length(LRows));
  for LIndex := 0 to High(LOrder) do
    LOrder[LIndex] := LIndex;
  TArray.Sort<Integer>(LOrder, TComparer<Integer>.Construct(
    function(const ALeft: Integer; const ARight: Integer): Integer
    begin
      Result := AnsiCompareText(LRows[ALeft][LCol], LRows[ARight][LCol]);
      if Result = 0 then
        Result := LIds[ALeft] - LIds[ARight];
    end));
  // Dört dizi aynı sırayla yeniden kurulur.
  SetLength(FRows, Length(LOrder));
  SetLength(FRowIds, Length(LOrder));
  SetLength(FRowIcons, Length(LOrder));
  SetLength(FRowStatus, Length(LOrder));
  for LIndex := 0 to High(LOrder) do
  begin
    FRows[LIndex]      := LRows[LOrder[LIndex]];
    FRowIds[LIndex]    := LIds[LOrder[LIndex]];
    FRowIcons[LIndex]  := LIcons[LOrder[LIndex]];
    FRowStatus[LIndex] := LStatus[LOrder[LIndex]];
  end;
end;

// Arama metnini içeren satırları grid'e yazar (büyük/küçük harfe bakılmaz; boş arama tümünü gösterir). Kayıt
// listenin yanında açılıyorsa seçim satır sırasıyla değil kayıtla korunur: açık kayıt, kullanıcı o sırada başka
// satıra geçtiyse (FSyncPending) o satırın kaydı.
procedure TfrmEntityList.ApplyFilter;
var
  LCol: Integer;
  LCount: Integer;
  LFilter: string;
  LMatch: Boolean;
  LRow: Integer;
  LSelected: Integer;
begin
  LSelected := SelectedId;
  if EditOpen and not FSyncPending and (FEdit.RecordID > 0) then
    LSelected := FEdit.RecordID;
  FFilling := True;
  LFilter := Trim(edtSearch.Text).ToUpper;
  LCount  := 0;
  SetLength(FIds, Length(FRows));
  SetLength(FRowIndex, Length(FRows));
  grdList.RowCount := Max(C_FIXED_ROWS + 1, Length(FRows) + C_FIXED_ROWS);
  for LRow := 0 to High(FRows) do
  begin
    LMatch := LFilter = '';
    for LCol := 0 to High(FRows[LRow]) do
      LMatch := LMatch or FRows[LRow][LCol].ToUpper.Contains(LFilter) or
        TDateText.Show(FRows[LRow][LCol]).Contains(LFilter);
    if LMatch then
    begin
      for LCol := 0 to High(FRows[LRow]) do
      begin
        // Ad ve durum hücreleri grdListDrawCell'de çizilir; metinleri boş bırakılır.
        if (LCol = FNameCol) or (LCol = FStatusCol) then
          grdList.Cells[LCol, LCount + C_FIXED_ROWS] := ''
        else
          grdList.Cells[LCol, LCount + C_FIXED_ROWS] := TDateText.Show(FRows[LRow][LCol]);
      end;
      FIds[LCount]      := FRowIds[LRow];
      FRowIndex[LCount] := LRow;
      Inc(LCount);
    end;
  end;
  SetLength(FIds, LCount);
  SetLength(FRowIndex, LCount);
  grdList.RowCount := Max(C_FIXED_ROWS + 1, LCount + C_FIXED_ROWS);
  if LCount = 0 then
    grdList.Rows[C_FIXED_ROWS].Clear;
  grdList.Invalidate;
  lblInfo.Caption := Format(TLocalizer.Text('EntityList.Count', '%d of %d record(s)'), [LCount, Length(FRows)]);
  FStatePanel.ShowRows(Length(FRows), LCount);
  FFilling := False;
  if FBeside then
    SelectId(LSelected);
end;

procedure TfrmEntityList.DrawCellText(const ARect: TRect; const AText: string; ASelected: Boolean);
var
  LRect: TRect;
begin
  LRect := ARect;
  grdList.Canvas.Brush.Style := bsClear;
  if ASelected then
    grdList.Canvas.Font.Color := StyleServices.GetSystemColor(clHighlightText)
  else
    grdList.Canvas.Font.Color := StyleServices.GetSystemColor(clWindowText);
  DrawText(grdList.Canvas.Handle, PChar(AText), Length(AText), LRect,
    DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
end;

// Ad sütunu: (varsa) ikon + ad. Durum sütunu: caption 10314 (aktif) / 10313 (pasif) ikonu ve metni.
// Hücrenin zeminini ve seçim rengini grid boyar; burada yalnızca içerik çizilir.
procedure TfrmEntityList.grdListDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect;
  AState: TGridDrawState);
var
  LCaptionID: Integer;
  LDefault: string;
  LDot: TRect;
  LIcon: TRect;
  LIconID: Integer;
  LRow: Integer;
  LSize: Integer;
  LSource: Integer;
  LText: TRect;
begin
  LRow := ARow - C_FIXED_ROWS;
  if (LRow < 0) or (LRow > High(FRowIndex)) or ((ACol <> FNameCol) and (ACol <> FStatusCol)) then
    Exit;
  LSource := FRowIndex[LRow];
  LText   := ARect;
  Inc(LText.Left, MulDiv(C_CELL_PAD, CurrentPPI, C_BASE_PPI));
  Dec(LText.Right, MulDiv(C_CELL_PAD, CurrentPPI, C_BASE_PPI));
  if ACol = FNameCol then
  begin
    if FHasIcons then
    begin
      // İkonu olmayan satırlarda da yer ayrılır: adlar alt alta hizalı kalır.
      LSize   := MulDiv(C_ICON_SIZE, CurrentPPI, C_BASE_PPI);
      LIcon   := TRect.Create(LText.Left, ARect.Top + (ARect.Height - LSize) div 2, LText.Left + LSize,
        ARect.Top + (ARect.Height - LSize) div 2 + LSize);
      LIconID := FRowIcons[LSource];
      if TIconLibrary.IsLoaded and (LIconID > 0) and (LIconID < TIconLibrary.Count) then
        TIconLibrary.Collection.Draw(grdList.Canvas, LIcon, LIconID, True);
      Inc(LText.Left, LSize + MulDiv(C_ICON_GAP, CurrentPPI, C_BASE_PPI));
    end;
    DrawCellText(LText, FRows[LSource][ACol], gdSelected in AState);
  end
  else
  begin
    if FRowStatus[LSource] = C_STATUS_ACTIVE then
    begin
      LCaptionID := C_CAPTION_ACTIVE;
      LDefault   := 'Active';
    end
    else
    begin
      LCaptionID := C_CAPTION_PASSIVE;
      LDefault   := 'Passive';
    end;
    LIconID := TLocalizer.IconID(LCaptionID);
    if TIconLibrary.IsLoaded and (LIconID > 0) and (LIconID < TIconLibrary.Count) then
    begin
      LSize := MulDiv(C_ICON_SIZE, CurrentPPI, C_BASE_PPI);
      LIcon := TRect.Create(LText.Left, ARect.Top + (ARect.Height - LSize) div 2, LText.Left + LSize,
        ARect.Top + (ARect.Height - LSize) div 2 + LSize);
      TIconLibrary.Collection.Draw(grdList.Canvas, LIcon, LIconID, True);
    end
    else
    begin
      // Caption'a ikon atanmamışsa (ya da ikon paketi yüklenemediyse) renkli nokta çizilir.
      LSize := MulDiv(C_STATUS_DOT, CurrentPPI, C_BASE_PPI);
      LDot  := TRect.Create(LText.Left, ARect.Top + (ARect.Height - LSize) div 2, LText.Left + LSize,
        ARect.Top + (ARect.Height - LSize) div 2 + LSize);
      if LCaptionID = C_CAPTION_ACTIVE then
        grdList.Canvas.Brush.Color := C_COLOR_ACTIVE
      else
        grdList.Canvas.Brush.Color := C_COLOR_PASSIVE;
      grdList.Canvas.Brush.Style := bsSolid;
      grdList.Canvas.Pen.Color   := grdList.Canvas.Brush.Color;
      grdList.Canvas.Ellipse(LDot.Left, LDot.Top, LDot.Right, LDot.Bottom);
    end;
    Inc(LText.Left, LSize + MulDiv(C_ICON_GAP, CurrentPPI, C_BASE_PPI));
    DrawCellText(LText, TLocalizer.Caption(LCaptionID, LDefault), gdSelected in AState);
  end;
end;

function TfrmEntityList.SelectedId: Integer;
var
  LIndex: Integer;
begin
  Result := 0;
  LIndex := grdList.Row - C_FIXED_ROWS;
  if (LIndex >= 0) and (LIndex <= High(FIds)) then
    Result := FIds[LIndex];
end;

procedure TfrmEntityList.OpenSelected;
var
  LId: Integer;
begin
  LId := SelectedId;
  if Busy or (LId <= 0) then
    Exit;
  if FBeside then
  begin
    // Açık kayıt yeniden yüklenmez; okunamadıysa yeniden denenir.
    if not EditOpen or (FEdit.RecordID <> LId) or not FEdit.Ready then
      ShowBeside(LId);
  end
  else if FEditClass.EditRecord(LId, FDef.FormID, FDef.TypeFilter, FDef.TypeValue, FDef.Title) then
    Reload;
end;

procedure TfrmEntityList.btnRefreshClick(Sender: TObject);
begin
  Reload;
end;

// Kullanıcının bu listedeki sütun düzeninin anahtarı: aynı tablonun farklı alt tanımları (tür) ayrı saklanır.
function TfrmEntityList.LayoutKey: string;
begin
  Result := Format('%d.%s.%d', [FDef.FormID, FDef.Name, FDef.TypeValue]);
end;

// Sütun menüsünü kurar ve kullanıcının kayıtlı düzenini uygular (Setup, başlıklar ve genişlikler hazırken çağırır).
procedure TfrmEntityList.SetupColumnsMenu;
var
  LField: string;
  LHidden: TArray<string>;
  LIndex: Integer;
  LItem: TMenuItem;
begin
  SetLength(FHidden, Length(FDef.Columns));
  SetLength(FShownWidths, Length(FDef.Columns));
  LHidden      := TListLayouts.HiddenFields(TAppContext.Client.Session.LoginName, LayoutKey);
  FColumnsMenu := TPopupMenu.Create(Self);
  for LIndex := 0 to High(FDef.Columns) do
  begin
    FShownWidths[LIndex] := grdList.ColWidths[LIndex];
    FHidden[LIndex]      := False;
    for LField in LHidden do
      FHidden[LIndex] := FHidden[LIndex] or SameText(LField, FDef.Columns[LIndex].FieldName);
    LItem         := TMenuItem.Create(FColumnsMenu);
    LItem.Caption := StringReplace(grdList.Cells[LIndex, 0], '&', '&&', [rfReplaceAll]);
    LItem.Tag     := LIndex;
    LItem.OnClick := ColumnMenuClick;
    FColumnsMenu.Items.Add(LItem);
  end;
  FColumnsMenu.Items.NewBottomLine;
  LItem         := TMenuItem.Create(FColumnsMenu);
  LItem.Caption := TLocalizer.Text('EntityList.ShowAllColumns', 'Show all columns');
  LItem.OnClick := ShowAllColumnsClick;
  FColumnsMenu.Items.Add(LItem);
  FColumnsMenu.Items.NewBottomLine;
  LItem         := TMenuItem.Create(FColumnsMenu);
  LItem.Caption := TLocalizer.Text('EntityList.SelectAll', 'Select all');
  LItem.OnClick := SelectAllClick;
  FColumnsMenu.Items.Add(LItem);
  // Toplu durum yalnızca Status sütunu olan listede ve Update yetkisiyle.
  if (FStatusCol <> C_NO_COLUMN) and TUserGrants.Can(FDef.FormID, gaUpdate) then
  begin
    LItem         := TMenuItem.Create(FColumnsMenu);
    LItem.Caption := TLocalizer.Text('EntityList.SetActive', 'Set selected active');
    LItem.Tag     := C_STATUS_ACTIVE;
    LItem.OnClick := SetStatusClick;
    FColumnsMenu.Items.Add(LItem);
    LItem         := TMenuItem.Create(FColumnsMenu);
    LItem.Caption := TLocalizer.Text('EntityList.SetPassive', 'Set selected passive');
    LItem.Tag     := C_STATUS_PASSIVE;
    LItem.OnClick := SetStatusClick;
    FColumnsMenu.Items.Add(LItem);
  end;
  // Kayıtlı düzen tüm sütunları gizliyorsa (ör. tanımdaki sütunlar değişti) hepsi gösterilir.
  if VisibleColumnCount = 0 then
  begin
    for LIndex := 0 to High(FHidden) do
      FHidden[LIndex] := False;
  end;
  grdList.PopupMenu := FColumnsMenu;
  ApplyColumnVisibility;
end;

function TfrmEntityList.VisibleColumnCount: Integer;
var
  LHidden: Boolean;
begin
  Result := 0;
  for LHidden in FHidden do
  begin
    if not LHidden then
      Inc(Result);
  end;
end;

// Gizli sütunlar daraltılır; yeniden gösterilen sütun gizlenmeden önceki genişliğine döner.
procedure TfrmEntityList.ApplyColumnVisibility;
var
  LIndex: Integer;
begin
  for LIndex := 0 to High(FHidden) do
  begin
    if FHidden[LIndex] then
      grdList.ColWidths[LIndex] := C_HIDDEN_WIDTH
    else if grdList.ColWidths[LIndex] <= 0 then
      grdList.ColWidths[LIndex] := FShownWidths[LIndex];
    FColumnsMenu.Items[LIndex].Checked := not FHidden[LIndex];
  end;
end;

procedure TfrmEntityList.SaveLayout;
var
  LFields: TArray<string>;
  LIndex: Integer;
begin
  LFields := nil;
  for LIndex := 0 to High(FHidden) do
  begin
    if FHidden[LIndex] then
      LFields := LFields + [FDef.Columns[LIndex].FieldName];
  end;
  TListLayouts.SetHiddenFields(TAppContext.Client.Session.LoginName, LayoutKey, LFields);
end;

// Sütun öğesi: sütunu gizler ya da gösterir. Son görünen sütun gizlenmez.
procedure TfrmEntityList.ColumnMenuClick(Sender: TObject);
var
  LIndex: Integer;
begin
  LIndex := TMenuItem(Sender).Tag;
  if (LIndex < 0) or (LIndex > High(FHidden)) or (not FHidden[LIndex] and (VisibleColumnCount <= 1)) then
    Exit;
  if not FHidden[LIndex] then
    FShownWidths[LIndex] := grdList.ColWidths[LIndex];
  FHidden[LIndex] := not FHidden[LIndex];
  ApplyColumnVisibility;
  SaveLayout;
end;

procedure TfrmEntityList.ShowAllColumnsClick(Sender: TObject);
var
  LIndex: Integer;
begin
  for LIndex := 0 to High(FHidden) do
    FHidden[LIndex] := False;
  ApplyColumnVisibility;
  SaveLayout;
end;

procedure TfrmEntityList.SelectAllClick(Sender: TObject);
var
  LRange: TGridRect;
begin
  if Length(FIds) = 0 then
    Exit;
  LRange.Left   := 0;
  LRange.Right  := grdList.ColCount - 1;
  LRange.Top    := C_FIXED_ROWS;
  LRange.Bottom := C_FIXED_ROWS + High(FIds);
  grdList.Selection := LRange;
end;

// Seçili satırların kayıt numaraları (grid seçimi ardışık satırlardır).
function TfrmEntityList.SelectedIds: TArray<Integer>;
var
  LRow: Integer;
begin
  Result := nil;
  for LRow := grdList.Selection.Top to grdList.Selection.Bottom do
  begin
    if (LRow - C_FIXED_ROWS >= 0) and (LRow - C_FIXED_ROWS <= High(FIds)) then
      Result := Result + [FIds[LRow - C_FIXED_ROWS]];
  end;
end;

// Toplu durum: seçilen kayıtlar menü öğesinin Tag'indeki duruma (1 aktif, 0 pasif) getirilir.
procedure TfrmEntityList.SetStatusClick(Sender: TObject);
var
  LClient: THVApiClient;
  LEntity: string;
  LIds: TArray<Integer>;
  LStatus: Integer;
  LTicket: Integer;
begin
  LIds := SelectedIds;
  if FBusy or (Length(LIds) = 0) or (Length(LIds) > C_BULK_MAX) then
  begin
    if Length(LIds) > C_BULK_MAX then
      lblInfo.Caption := Format(TLocalizer.Text('EntityList.BulkMax', 'At most %d records can be changed at once'),
        [C_BULK_MAX]);
    Exit;
  end;
  LClient := TAppContext.Client;
  LEntity := FDef.Name;
  LStatus := TMenuItem(Sender).Tag;
  SetBusy(True);
  LTicket := TLiveForms.Ticket(Self);
  TTask.Run(
    procedure
    var
      LError: string;
      LJson: string;
    begin
      LError := '';
      LJson  := '';
      try
        LJson := LClient.EntitySetStatus(LEntity, LIds, LStatus);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          // Form yanıt beklenirken serbest kaldıysa sonuç atılır.
          if TLiveForms.IsLive(LTicket) then
            StatusChanged(LJson, LError);
        end);
    end);
end;

// Toplu durum bitti: liste yeniden okunur ve sonuç bilgi satırında gösterilir (hata varsa hata metni).
procedure TfrmEntityList.StatusChanged(const AJson: string; const AError: string);
var
  LJson: TJSONValue;
  LUpdated: Integer;
begin
  SetBusy(False);
  if AError <> '' then
  begin
    TClientLog.Error('Bulk status failed (' + FDef.Name + '): ' + AError);
    lblInfo.Caption := AError;
  end
  else
  begin
    LUpdated := 0;
    LJson    := TJSONObject.ParseJSONValue(AJson);
    try
      if LJson is TJSONObject then
        LUpdated := TJsonHelper.Int(TJSONObject(LJson), C_FIELD_UPDATED);
    finally
      LJson.Free;
    end;
    TClientLog.Info(Format('Bulk status (%s): %d record(s) updated', [FDef.Name, LUpdated]));
    // Satırlar yeni durumlarıyla yeniden okunur; bu tablodan beslenen seçim listeleri eskidi.
    TEntityLookups.Invalidate(FDef.Name);
    Reload;
    // Yandaki kaydın durumu ve sürümü değişmiş olabilir: değişiklik girilmemişse yeniden okunur.
    if EditOpen and (FEdit.RecordID > 0) and not FEdit.HasChanges and not FEdit.Busy then
      FEdit.ShowRecord(FEdit.RecordID);
  end;
end;

// Aktarılan hücre metni: durum sütunu ekrandaki gibi Active / Passive, diğerleri yüklenen metin (ad sütunu
// İngilizce ad).
function TfrmEntityList.ExportText(ASource: Integer; ACol: Integer): string;
begin
  if ACol <> FStatusCol then
    Result := FRows[ASource][ACol]
  else if FRowStatus[ASource] = C_STATUS_ACTIVE then
    Result := TLocalizer.Caption(C_CAPTION_ACTIVE, 'Active')
  else
    Result := TLocalizer.Caption(C_CAPTION_PASSIVE, 'Passive');
end;

// Süzgeçten geçen satırları (ekrandaki sırayla) görünen sütunlarla Excel'e yazar.
procedure TfrmEntityList.btnExportClick(Sender: TObject);
var
  LCol: Integer;
  LCols: TArray<Integer>;
  LFileName: string;
  LIndex: Integer;
  LRow: Integer;
  LRows: TArray<TArray<string>>;
  LTitles: TArray<string>;
begin
  if FBusy or (Length(FRowIndex) = 0) then
    Exit;
  LFileName := TListExport.AskFileName(FDef.Title);
  if LFileName = '' then
    Exit;
  LCols := nil;
  for LCol := 0 to High(FHidden) do
  begin
    if not FHidden[LCol] then
      LCols := LCols + [LCol];
  end;
  SetLength(LTitles, Length(LCols));
  for LIndex := 0 to High(LCols) do
    LTitles[LIndex] := grdList.Cells[LCols[LIndex], 0];
  SetLength(LRows, Length(FRowIndex));
  for LRow := 0 to High(FRowIndex) do
  begin
    SetLength(LRows[LRow], Length(LCols));
    for LIndex := 0 to High(LCols) do
      LRows[LRow][LIndex] := ExportText(FRowIndex[LRow], LCols[LIndex]);
  end;
  try
    TListExport.ToXlsx(LFileName, LTitles, LRows);
    lblInfo.Caption := Format(TLocalizer.Text('EntityList.Exported', '%d record(s) exported'), [Length(LRows)]);
  except
    on E: Exception do
    begin
      TClientLog.Error('List export failed (' + FDef.Name + '): ' + E.Message);
      lblInfo.Caption := E.Message;
    end;
  end;
end;

procedure TfrmEntityList.btnNewClick(Sender: TObject);
begin
  if Busy then
    Exit;
  if FBeside then
    ShowBeside(0)
  else if FEditClass.NewRecord(FDef.FormID, FDef.TypeFilter, FDef.TypeValue, FDef.Title, NewDefaultsJson) then
    Reload;
end;

procedure TfrmEntityList.btnDetailsClick(Sender: TObject);
begin
  OpenSelected;
end;

procedure TfrmEntityList.grdListDblClick(Sender: TObject);
begin
  OpenSelected;
end;

procedure TfrmEntityList.edtSearchChange(Sender: TObject);
begin
  ApplyFilter;
end;

procedure TfrmEntityList.btnCloseClick(Sender: TObject);
begin
  Close;
end;

end.
