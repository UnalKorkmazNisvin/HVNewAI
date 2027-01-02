unit fCocktails;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.JSON,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Grids,
  uDateField,
  uUserGrants;

type
  /// Rehberin o gün kokteyl kaydı olan (ya da dönemindeki) oteli (Sql\069 GetCocktailsList @View 0).
  TCocktailHotel = record
    HotelID: Integer;
    Code: string;
    Name: string;
    SubRegion: string;
    /// Otel rehberin o gün geçerli döneminde mi (değilse yalnızca kaydı var).
    InPeriod: Boolean;
    CocktailsID: Integer;
    /// Dil kodu + saat, virgülle (ör. 'DE 10:30, NL 11:00').
    Summary: string;
  end;

  /// Kokteyl Saatleri (10210 Cocktail Times ve 10323 Cocktail Hours; Sql\069): eski ekranın düzeni (ekran görüntüsü
  /// 06.12.2026). Üstte Otel Rehberi ve Giriş Tarihi; solda seçili otelin dil başına Buluşma Yeri / Info Tarihi /
  /// Zaman tablosu (hücrede düzenlenir) ve Ekle / Güncelle / Sil; sağda rehberin otelleri. Otel listesi varsayılan
  /// olarak o gün kaydı olan otellerdir; "Tüm Oteller" rehberin dönemindeki bütün otelleri (Bul ile süzülür) getirir.
  /// Eski ekranın "Otel Yolcuları" tablosu rezervasyon veritabanına bağlıdır (Faz 4). Tag = FormID.
  TfrmCocktails = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    btnRefresh: TButton;
    pnlFilter: TPanel;
    lblGuide: TLabel;
    cmbGuide: TComboBox;
    lblDate: TLabel;
    dtpDate: TDateTimePicker;
    lblSearch: TLabel;
    edtSearch: TEdit;
    chkAllHotels: TCheckBox;
    pnlLeft: TPanel;
    pnlLangsHeader: TPanel;
    lblCocktails: TLabel;
    btnAdd: TButton;
    btnUpdate: TButton;
    btnDelete: TButton;
    lblDays: TLabel;
    edtDays: TEdit;
    udDays: TUpDown;
    grdLangs: TStringGrid;
    splMain: TSplitter;
    pnlRight: TPanel;
    lblHotels: TLabel;
    grdHotels: TStringGrid;
    tmrSearch: TTimer;
    procedure btnAddClick(Sender: TObject);
    procedure btnDeleteClick(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnUpdateClick(Sender: TObject);
    procedure chkAllHotelsClick(Sender: TObject);
    procedure cmbGuideChange(Sender: TObject);
    procedure dtpDateChange(Sender: TObject);
    procedure edtSearchChange(Sender: TObject);
    procedure grdHotelsDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure grdHotelsSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
    procedure grdLangsDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure grdLangsSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
    procedure tmrSearchTimer(Sender: TObject);
  strict private
    /// Sunucudan yanıtı beklenen istek sayısı.
    FPending: Integer;
    FGuideIDs: TArray<Integer>;
    /// Dil tablosunun satırlarındaki dil kodları (satır sırasıyla).
    FLangCodes: TArray<string>;
    FHotels: TArray<TCocktailHotel>;
    /// Dil tablosunun okunduğu otel ve kaydı (yoksa 0).
    FLangHotelID: Integer;
    FCocktailsID: Integer;
    /// Info tarihi hücresinin üstündeki takvimli kutu ve üstünde durduğu satır.
    FInfoDate: TDateField;
    FInfoRow: Integer;
    /// Listeler okunurken seçim olayları yeni istek başlatmasın.
    FSelecting: Boolean;
    procedure ApplyLangEditing(ACol: Integer; ARow: Integer);
    procedure InfoDateChanged(Sender: TObject);
    procedure LangsKeyDown(Sender: TObject; var AKey: Word; AShift: TShiftState);
    procedure LangsMouseUp(Sender: TObject; AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
    procedure LangsScrolled(Sender: TObject);
    procedure PlaceInfoDate;
    function CanChange(AAction: TGrantAction): Boolean;
    function DateText: string;
    function DetailsJson: string;
    function FilterJson(AView: Integer; AHotelID: Integer): string;
    function GuideID: Integer;
    function HotelEntry: Integer;
    procedure ClearLangs;
    procedure FillHotels;
    procedure LoadGuides;
    procedure LoadHotels(ASelectHotelID: Integer);
    procedure LoadLangs;
    procedure GuidesLoaded(const AJson: string; const AError: string);
    procedure HotelsLoaded(ASelectHotelID: Integer; const AJson: string; const AError: string);
    procedure LangsLoaded(AHotelID: Integer; const AJson: string; const AError: string);
    function ReadItems(const AJson: string): TArray<TJSONObject>;
    procedure RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
    procedure Save(AUpdate: Boolean);
    procedure SetPending(ADelta: Integer);
    procedure Setup(AFormID: Integer; const ATitle: string);
    procedure UpdateButtons;
  strict private
    // Açık formlar: arka plandaki isteğin sonucu, form bu arada serbest kaldıysa uygulanmaz.
    class var FLive: TList<TfrmCocktails>;
    class constructor CreateLive;
    class destructor DestroyLive;
    class function IsLive(AForm: TfrmCocktails): Boolean; static;
  public
    /// Sayfa bu ekranda açılıyor mu: cocktails tablosunun sayfaları (10210 ve 10323).
    class function Supports(const AEntity: string): Boolean; static;
    /// Ekranı AParent içine gömülü açar. Dönen formun sahibi AParent'tır; çağıran, Busy True iken formu serbest
    /// bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; AFormID: Integer; const ATitle: string): TfrmCocktails; static;
    procedure AfterConstruction; override;
    destructor Destroy; override;
    /// Sunucudan yanıt bekleniyor.
    function Busy: Boolean;
  end;

implementation

{$R *.dfm}

uses
  System.DateUtils,
  System.Math,
  System.Threading,
  Winapi.Windows,
  Vcl.Graphics,
  uApiClient,
  uAppContext,
  uAppTheme,
  uDateText,
  uJsonHelper,
  uLocalizer,
  uNavPane,
  fMessage;

const
  C_ENTITY_COCKTAILS   = 'cocktails';
  C_FIELD_ITEMS        = 'items';
  C_FIELD_LANGUAGE     = 'Language';
  C_FIELD_VIEW         = 'View';
  C_FIELD_DATE         = 'Date';
  C_FIELD_GUIDE        = 'GuideID';
  C_FIELD_HOTEL        = 'HotelID';
  C_FIELD_ALL          = 'All';
  C_FIELD_SEARCH       = 'Search';
  C_FIELD_DETAILS      = 'Details';
  C_FIELD_OWNER_ID     = 'OwnerID';
  C_FIELD_OWNER_NAME   = 'OwnerName';
  C_FIELD_HOTEL_CODE   = 'HotelCode';
  C_FIELD_HOTEL_NAME   = 'HotelName';
  C_FIELD_SUB_REGION   = 'SubRegionName';
  C_FIELD_IN_PERIOD    = 'InPeriod';
  C_FIELD_COCKTAILS_ID = 'CocktailsID';
  C_FIELD_SUMMARY      = 'Summary';
  C_FIELD_LANG_CODE    = 'LangCode';
  C_FIELD_LANG_NAME    = 'LangName';
  C_FIELD_POINT        = 'Point';
  C_FIELD_INFO_DATE    = 'InfoDate';
  C_FIELD_TIME         = 'Time';
  C_JSON_ROOT          = 'Cocktails';
  C_JSON_CODE          = 'Code';
  C_JSON_POINT         = 'Point';
  C_JSON_DATE          = 'Date';
  C_JSON_TIME          = 'Time';
  C_VIEW_HOTELS        = 0;
  C_VIEW_GUIDES        = 1;
  C_VIEW_LANGS         = 2;
  C_NO_ID              = 0;
  C_NO_ENTRY           = -1;
  C_NO_ROW             = -1;
  C_ISO_DATE           = 'yyyy-mm-dd';
  // Dil tablosu: dil (salt okunur), buluşma yeri, info tarihi, zaman (dil kodu FLangCodes'ta).
  C_LANG_COL_NAME      = 0;
  C_LANG_COL_POINT     = 1;
  C_LANG_COL_DATE      = 2;
  C_LANG_COL_TIME      = 3;
  C_LANG_COLUMNS       = 4;
  // Otel tablosu: otel, bölge, kayıt numarası, kokteyl özeti.
  C_HOTEL_COL_NAME     = 0;
  C_HOTEL_COL_REGION   = 1;
  C_HOTEL_COL_ID       = 2;
  C_HOTEL_COL_SUMMARY  = 3;
  C_HOTEL_COLUMNS      = 4;
  C_CAP_HOTEL_GUIDE    = 10346;   // Hotel Guide (Otel Rehberi)
  C_CAP_ARRIVAL_DATE   = 10147;   // Arrival Date (Giriş Tarihi)
  C_CAP_SEARCH         = 10193;   // Search (Bul)
  C_CAP_ALL_HOTELS     = 14575;   // All Hotels (Tüm Oteller)
  C_CAP_COCKTAIL_HOURS = 15707;   // Cocktail Hours (Kokteyl Saatleri)
  C_CAP_DAY            = 12118;   // Day (Gün): info tarihi = giriş + gün
  C_CAP_LANGUAGES      = 10542;   // Languages (Diller)
  C_CAP_MEETING_POINT  = 12321;   // Meeting Point (Buluşma Yeri)
  C_CAP_INFO_DATE      = 11820;   // Info Date (Info Tarihi)
  C_CAP_TIME           = 11927;   // Time (Zaman)
  C_CAP_GUIDE_HOTELS   = 13733;   // Guide Hotels (Rehber Otelleri)
  C_CAP_HOTEL          = 10740;   // Hotel
  C_CAP_REGION         = 10538;   // Region (Bölge)
  C_CAP_RECORD_ID      = 10832;   // Record Id
  C_CAP_COCKTAIL       = 13235;   // Cocktail (Kokteyl)
  C_CAP_LOADING        = 23713;   // Loading... (035)
  C_CAP_SAVED          = 23727;   // Saved. (064)
  C_MESSAGE_CONFIRM_DELETE = 20882;   // silme onayı (fBaseEdit ile aynı)
  C_CONFIRM_FOCUS_NO   = 2;
  C_BASE_PPI           = 96;
  C_TEXT_MARGIN        = 6;
  C_WIDTH_LANG         = 110;
  C_WIDTH_POINT        = 250;
  C_WIDTH_DATE         = C_DATE_FIELD_WIDTH;
  C_WIDTH_TIME         = 64;
  C_WIDTH_HOTEL        = 280;
  C_WIDTH_REGION       = 130;
  C_WIDTH_ID           = 70;
  C_WIDTH_SUMMARY      = 200;
  C_DEFAULT_DAYS       = 1;

{ TfrmCocktails }

class constructor TfrmCocktails.CreateLive;
begin
  FLive := TList<TfrmCocktails>.Create;
end;

class destructor TfrmCocktails.DestroyLive;
begin
  FreeAndNil(FLive);
end;

class function TfrmCocktails.IsLive(AForm: TfrmCocktails): Boolean;
begin
  Result := (FLive <> nil) and FLive.Contains(AForm);
end;

procedure TfrmCocktails.AfterConstruction;
begin
  inherited;
  if FLive <> nil then
    FLive.Add(Self);
end;

destructor TfrmCocktails.Destroy;
begin
  if FLive <> nil then
    FLive.Remove(Self);
  // DFM okunamadan çıkılmışsa kontroller nil olabilir.
  if tmrSearch <> nil then
    tmrSearch.Enabled := False;
  if grdHotels <> nil then
  begin
    grdHotels.OnSelectCell := nil;
    grdHotels.OnDrawCell   := nil;
  end;
  if grdLangs <> nil then
  begin
    grdLangs.OnSelectCell := nil;
    grdLangs.OnDrawCell   := nil;
    grdLangs.OnKeyDown    := nil;
    grdLangs.OnMouseUp    := nil;
    grdLangs.OnTopLeftChanged := nil;
  end;
  if cmbGuide <> nil then
    cmbGuide.OnChange := nil;
  if dtpDate <> nil then
    dtpDate.OnChange := nil;
  if edtSearch <> nil then
    edtSearch.OnChange := nil;
  if chkAllHotels <> nil then
    chkAllHotels.OnClick := nil;
  inherited;
end;

class function TfrmCocktails.Supports(const AEntity: string): Boolean;
begin
  Result := SameText(AEntity, C_ENTITY_COCKTAILS);
end;

class function TfrmCocktails.CreateEmbedded(AParent: TWinControl; AFormID: Integer;
  const ATitle: string): TfrmCocktails;
begin
  Result := TfrmCocktails.Create(AParent);
  try
    Result.BorderStyle := bsNone;
    Result.Parent      := AParent;
    Result.Align       := alClient;
    Result.Setup(AFormID, ATitle);
    Result.Visible := True;
  except
    Result.Free;
    raise;
  end;
end;

function TfrmCocktails.Busy: Boolean;
begin
  Result := FPending > 0;
end;

procedure TfrmCocktails.Setup(AFormID: Integer; const ATitle: string);
begin
  // Tag = FormID (10210 ya da 10323): başlık ve yetki bu numaradan gelir.
  Tag := AFormID;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlFilter, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlLeft, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlLangsHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlRight, C_NAV_COLOR_CONTENT);
  lblTitle.Caption     := ATitle;
  lblInfo.Font.Color   := C_NAV_COLOR_SUBTLE;
  lblGuide.Caption     := TLocalizer.Caption(C_CAP_HOTEL_GUIDE, 'Hotel Guide');
  lblDate.Caption      := TLocalizer.Caption(C_CAP_ARRIVAL_DATE, 'Arrival Date');
  lblSearch.Caption    := TLocalizer.Caption(C_CAP_SEARCH, 'Search');
  chkAllHotels.Caption := TLocalizer.Caption(C_CAP_ALL_HOTELS, 'All Hotels');
  lblCocktails.Caption := TLocalizer.Caption(C_CAP_COCKTAIL_HOURS, 'Cocktail Hours');
  lblDays.Caption      := TLocalizer.Caption(C_CAP_DAY, 'Day');
  lblHotels.Caption    := TLocalizer.Caption(C_CAP_GUIDE_HOTELS, 'Guide Hotels');
  udDays.Position      := C_DEFAULT_DAYS;
  FInfoRow := C_NO_ROW;
  FInfoDate := TDateField.Create(Self);
  FInfoDate.Visible      := False;
  FInfoDate.Parent       := grdLangs;
  FInfoDate.OnDateChange := InfoDateChanged;
  grdLangs.OnKeyDown        := LangsKeyDown;
  grdLangs.OnMouseUp        := LangsMouseUp;
  grdLangs.OnTopLeftChanged := LangsScrolled;
  grdLangs.ColCount := C_LANG_COLUMNS;
  grdLangs.ColWidths[C_LANG_COL_NAME]  := MulDiv(C_WIDTH_LANG, CurrentPPI, C_BASE_PPI);
  grdLangs.ColWidths[C_LANG_COL_POINT] := MulDiv(C_WIDTH_POINT, CurrentPPI, C_BASE_PPI);
  grdLangs.ColWidths[C_LANG_COL_DATE]  := MulDiv(C_WIDTH_DATE, CurrentPPI, C_BASE_PPI);
  grdLangs.ColWidths[C_LANG_COL_TIME]  := MulDiv(C_WIDTH_TIME, CurrentPPI, C_BASE_PPI);
  grdHotels.ColCount := C_HOTEL_COLUMNS;
  grdHotels.ColWidths[C_HOTEL_COL_NAME]    := MulDiv(C_WIDTH_HOTEL, CurrentPPI, C_BASE_PPI);
  grdHotels.ColWidths[C_HOTEL_COL_REGION]  := MulDiv(C_WIDTH_REGION, CurrentPPI, C_BASE_PPI);
  grdHotels.ColWidths[C_HOTEL_COL_ID]      := MulDiv(C_WIDTH_ID, CurrentPPI, C_BASE_PPI);
  grdHotels.ColWidths[C_HOTEL_COL_SUMMARY] := MulDiv(C_WIDTH_SUMMARY, CurrentPPI, C_BASE_PPI);
  dtpDate.Date := Date;
  ClearLangs;
  FillHotels;
  LoadGuides;
end;

function TfrmCocktails.DateText: string;
begin
  Result := FormatDateTime(C_ISO_DATE, dtpDate.Date);
end;

function TfrmCocktails.GuideID: Integer;
begin
  Result := C_NO_ID;
  if (cmbGuide.ItemIndex >= 0) and (cmbGuide.ItemIndex <= High(FGuideIDs)) then
    Result := FGuideIDs[cmbGuide.ItemIndex];
end;

// Otel tablosunda seçili satırın kayıt sırası; boş ya da başlık satırında C_NO_ENTRY.
function TfrmCocktails.HotelEntry: Integer;
begin
  Result := C_NO_ENTRY;
  if (grdHotels.Row >= grdHotels.FixedRows) and (grdHotels.Row - grdHotels.FixedRows <= High(FHotels)) then
    Result := grdHotels.Row - grdHotels.FixedRows;
end;

function TfrmCocktails.CanChange(AAction: TGrantAction): Boolean;
begin
  Result := TUserGrants.Can(Integer(Tag), AAction);
end;

// Dil tablosunda yalnızca buluşma yeri, info tarihi ve zaman; otel seçiliyken, yetki varsa ve sunucu beklenmiyorsa.
// Metinler hücreye yazılır, tarih hücrenin üstündeki takvimli kutudan girilir.
procedure TfrmCocktails.ApplyLangEditing(ACol: Integer; ARow: Integer);
var
  LEditable: Boolean;
begin
  LEditable := not Busy and (FLangHotelID <> C_NO_ID) and (Length(FLangCodes) > 0) and
    (CanChange(gaCreate) or CanChange(gaUpdate));
  if LEditable and ((ACol = C_LANG_COL_POINT) or (ACol = C_LANG_COL_TIME)) then
    grdLangs.Options := grdLangs.Options + [goEditing]
  else
    grdLangs.Options := grdLangs.Options - [goEditing];
  FInfoRow := C_NO_ROW;
  if LEditable and (ACol = C_LANG_COL_DATE) and (ARow - grdLangs.FixedRows <= High(FLangCodes)) then
    FInfoRow := ARow;
  if FInfoRow <> C_NO_ROW then
    FInfoDate.IsoDate := grdLangs.Cells[C_LANG_COL_DATE, FInfoRow];
  PlaceInfoDate;
end;

// Kutu, tarih hücresinin üstünde durur; hücre kaydırılıp görünmez olunca gizlenir.
procedure TfrmCocktails.PlaceInfoDate;
var
  LRect: TRect;
begin
  LRect := TRect.Empty;
  if FInfoRow <> C_NO_ROW then
    LRect := grdLangs.CellRect(C_LANG_COL_DATE, FInfoRow);
  if not LRect.IsEmpty then
    FInfoDate.BoundsRect := LRect;
  FInfoDate.Visible := not LRect.IsEmpty;
end;

procedure TfrmCocktails.InfoDateChanged(Sender: TObject);
begin
  if FInfoRow <> C_NO_ROW then
    grdLangs.Cells[C_LANG_COL_DATE, FInfoRow] := FInfoDate.IsoDate;
end;

// Tarih hücresinde F2, Enter ya da rakam takvimli kutuya geçirir.
procedure TfrmCocktails.LangsKeyDown(Sender: TObject; var AKey: Word; AShift: TShiftState);
begin
  if FInfoDate.Visible and FInfoDate.CanFocus and
    ((AKey = VK_F2) or (AKey = VK_RETURN) or (AKey in [Ord('0')..Ord('9'), VK_NUMPAD0..VK_NUMPAD9])) then
  begin
    AKey := 0;
    FInfoDate.SetFocus;
  end;
end;

// Kolon genişliği fareyle değişmiş olabilir.
procedure TfrmCocktails.LangsMouseUp(Sender: TObject; AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  PlaceInfoDate;
end;

procedure TfrmCocktails.LangsScrolled(Sender: TObject);
begin
  PlaceInfoDate;
end;

procedure TfrmCocktails.UpdateButtons;
var
  LHotel: Boolean;
  LIdle: Boolean;
begin
  LIdle  := not Busy;
  LHotel := (FLangHotelID <> C_NO_ID) and (HotelEntry <> C_NO_ENTRY);
  btnRefresh.Enabled   := LIdle;
  cmbGuide.Enabled     := LIdle;
  dtpDate.Enabled      := LIdle;
  btnAdd.Enabled       := LIdle and LHotel and (GuideID <> C_NO_ID) and CanChange(gaCreate);
  btnUpdate.Enabled    := LIdle and LHotel and (FCocktailsID <> C_NO_ID) and CanChange(gaUpdate);
  btnDelete.Enabled    := LIdle and LHotel and (FCocktailsID <> C_NO_ID) and CanChange(gaDelete);
  ApplyLangEditing(grdLangs.Col, grdLangs.Row);
end;

procedure TfrmCocktails.SetPending(ADelta: Integer);
begin
  FPending := Max(0, FPending + ADelta);
  UpdateButtons;
end;

// İş arka planda yapılır; sonuç (metin, hata) ana thread'de ADone'a verilir.
procedure TfrmCocktails.RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
var
  LSelf: TfrmCocktails;
begin
  LSelf := Self;
  SetPending(1);
  TTask.Run(
    procedure
    var
      LError: string;
      LResult: string;
    begin
      LError  := '';
      LResult := '';
      try
        LResult := AWork();
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          // Form yanıt beklenirken serbest kaldıysa sonuç atılır.
          if IsLive(LSelf) then
          begin
            LSelf.SetPending(-1);
            ADone(LResult, LError);
          end;
        end);
    end);
end;

// Süzgeç: dil, görünüm, giriş tarihi, rehber; otel listesinde "Tüm Oteller" ve arama, dil tablosunda otel.
function TfrmCocktails.FilterJson(AView: Integer; AHotelID: Integer): string;
var
  LFilter: TJSONObject;
begin
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair(C_FIELD_LANGUAGE, TLocalizer.Language);
    LFilter.AddPair(C_FIELD_VIEW, TJSONNumber.Create(AView));
    LFilter.AddPair(C_FIELD_DATE, DateText);
    LFilter.AddPair(C_FIELD_GUIDE, TJSONNumber.Create(GuideID));
    if AView = C_VIEW_HOTELS then
    begin
      LFilter.AddPair(C_FIELD_ALL, TJSONNumber.Create(Ord(chkAllHotels.Checked)));
      LFilter.AddPair(C_FIELD_SEARCH, Trim(edtSearch.Text));
    end
    else if AView = C_VIEW_LANGS then
      LFilter.AddPair(C_FIELD_HOTEL, TJSONNumber.Create(AHotelID));
    Result := LFilter.ToJSON;
  finally
    LFilter.Free;
  end;
end;

// Yanıtın items dizisindeki nesneler; dönen nesneler AJson'dan ayrılmış kopyalardır, çağıran serbest bırakır.
function TfrmCocktails.ReadItems(const AJson: string): TArray<TJSONObject>;
var
  LIndex: Integer;
  LItems: TJSONValue;
  LRoot: TJSONValue;
begin
  Result := nil;
  LRoot  := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := nil;
    if LRoot is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LRoot), C_FIELD_ITEMS);
    if LItems is TJSONArray then
    begin
      for LIndex := 0 to TJSONArray(LItems).Count - 1 do
      begin
        if TJSONArray(LItems).Items[LIndex] is TJSONObject then
          Result := Result + [TJSONObject(TJSONArray(LItems).Items[LIndex].Clone)];
      end;
    end;
  finally
    LRoot.Free;
  end;
end;

{ Rehberler }

procedure TfrmCocktails.LoadGuides;
var
  LClient: THVApiClient;
  LFilterJson: string;
  LSelf: TfrmCocktails;
begin
  LFilterJson := FilterJson(C_VIEW_GUIDES, C_NO_ID);
  LClient     := TAppContext.Client;
  LSelf       := Self;
  lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_COCKTAILS, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.GuidesLoaded(AJson, AError);
    end);
end;

// Rehber listesi yenilenir (seçili rehber korunur); ardından otelleri okunur.
procedure TfrmCocktails.GuidesLoaded(const AJson: string; const AError: string);
var
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TArray<TJSONObject>;
  LSelectedID: Integer;
begin
  if AError <> '' then
  begin
    lblInfo.Caption := AError;
    Exit;
  end;
  LSelectedID := GuideID;
  LItems      := ReadItems(AJson);
  FSelecting  := True;
  cmbGuide.Items.BeginUpdate;
  try
    cmbGuide.Items.Clear;
    FGuideIDs := nil;
    for LItem in LItems do
    begin
      try
        FGuideIDs := FGuideIDs + [TJsonHelper.Int(LItem, C_FIELD_OWNER_ID)];
        cmbGuide.Items.Add(TJsonHelper.Str(LItem, C_FIELD_OWNER_NAME));
      finally
        LItem.Free;
      end;
    end;
    cmbGuide.ItemIndex := -1;
    for LIndex := 0 to High(FGuideIDs) do
    begin
      if FGuideIDs[LIndex] = LSelectedID then
        cmbGuide.ItemIndex := LIndex;
    end;
  finally
    cmbGuide.Items.EndUpdate;
    FSelecting := False;
  end;
  if not Busy then
    lblInfo.Caption := '';
  LoadHotels(FLangHotelID);
end;

{ Oteller }

procedure TfrmCocktails.LoadHotels(ASelectHotelID: Integer);
var
  LClient: THVApiClient;
  LFilterJson: string;
  LSelectID: Integer;
  LSelf: TfrmCocktails;
begin
  if GuideID = C_NO_ID then
  begin
    FHotels := nil;
    FillHotels;
    ClearLangs;
    UpdateButtons;
    Exit;
  end;
  LFilterJson := FilterJson(C_VIEW_HOTELS, C_NO_ID);
  LClient     := TAppContext.Client;
  LSelectID   := ASelectHotelID;
  LSelf       := Self;
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_COCKTAILS, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.HotelsLoaded(LSelectID, AJson, AError);
    end);
end;

procedure TfrmCocktails.HotelsLoaded(ASelectHotelID: Integer; const AJson: string; const AError: string);
var
  LHotel: TCocktailHotel;
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TArray<TJSONObject>;
  LRow: Integer;
begin
  if AError <> '' then
  begin
    lblInfo.Caption := AError;
    Exit;
  end;
  LItems  := ReadItems(AJson);
  FHotels := nil;
  for LItem in LItems do
  begin
    try
      LHotel := Default(TCocktailHotel);
      LHotel.HotelID     := TJsonHelper.Int(LItem, C_FIELD_HOTEL);
      LHotel.Code        := TJsonHelper.Str(LItem, C_FIELD_HOTEL_CODE);
      LHotel.Name        := TJsonHelper.Str(LItem, C_FIELD_HOTEL_NAME);
      LHotel.SubRegion   := TJsonHelper.Str(LItem, C_FIELD_SUB_REGION);
      LHotel.InPeriod    := TJsonHelper.Int(LItem, C_FIELD_IN_PERIOD) <> 0;
      LHotel.CocktailsID := TJsonHelper.Int(LItem, C_FIELD_COCKTAILS_ID);
      LHotel.Summary     := TJsonHelper.Str(LItem, C_FIELD_SUMMARY);
      FHotels := FHotels + [LHotel];
    finally
      LItem.Free;
    end;
  end;
  FSelecting := True;
  try
    FillHotels;
    LRow := grdHotels.FixedRows;
    for LIndex := 0 to High(FHotels) do
    begin
      if FHotels[LIndex].HotelID = ASelectHotelID then
        LRow := grdHotels.FixedRows + LIndex;
    end;
    grdHotels.Row := LRow;
  finally
    FSelecting := False;
  end;
  LoadLangs;
end;

procedure TfrmCocktails.FillHotels;
begin
  grdHotels.RowCount  := grdHotels.FixedRows + Max(1, Length(FHotels));
  grdHotels.Invalidate;
end;

{ Dil satırları }

procedure TfrmCocktails.ClearLangs;
begin
  FLangHotelID := C_NO_ID;
  FCocktailsID := C_NO_ID;
  FLangCodes   := nil;
  grdLangs.RowCount := grdLangs.FixedRows + 1;
  grdLangs.Rows[grdLangs.FixedRows].Clear;
  grdLangs.Invalidate;
end;

// Seçili otelin o günkü kaydı (yoksa boş satırlar) okunur.
procedure TfrmCocktails.LoadLangs;
var
  LClient: THVApiClient;
  LEntry: Integer;
  LFilterJson: string;
  LHotelID: Integer;
  LSelf: TfrmCocktails;
begin
  LEntry := HotelEntry;
  if LEntry = C_NO_ENTRY then
  begin
    ClearLangs;
    UpdateButtons;
    Exit;
  end;
  LHotelID    := FHotels[LEntry].HotelID;
  LFilterJson := FilterJson(C_VIEW_LANGS, LHotelID);
  LClient     := TAppContext.Client;
  LSelf       := Self;
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_COCKTAILS, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.LangsLoaded(LHotelID, AJson, AError);
    end);
end;

procedure TfrmCocktails.LangsLoaded(AHotelID: Integer; const AJson: string; const AError: string);
var
  LItem: TJSONObject;
  LItems: TArray<TJSONObject>;
  LRow: Integer;
begin
  if AError <> '' then
  begin
    lblInfo.Caption := AError;
    Exit;
  end;
  LItems       := ReadItems(AJson);
  FLangHotelID := AHotelID;
  FCocktailsID := C_NO_ID;
  FLangCodes   := nil;
  grdLangs.RowCount := grdLangs.FixedRows + Max(1, Length(LItems));
  grdLangs.Rows[grdLangs.FixedRows].Clear;
  LRow := grdLangs.FixedRows;
  for LItem in LItems do
  begin
    try
      grdLangs.Cells[C_LANG_COL_NAME, LRow]  := TJsonHelper.Str(LItem, C_FIELD_LANG_NAME);
      grdLangs.Cells[C_LANG_COL_POINT, LRow] := TJsonHelper.Str(LItem, C_FIELD_POINT);
      grdLangs.Cells[C_LANG_COL_DATE, LRow]  := TJsonHelper.Str(LItem, C_FIELD_INFO_DATE);
      grdLangs.Cells[C_LANG_COL_TIME, LRow]  := TJsonHelper.Str(LItem, C_FIELD_TIME);
      FLangCodes := FLangCodes + [TJsonHelper.Str(LItem, C_FIELD_LANG_CODE)];
      FCocktailsID := TJsonHelper.Int(LItem, C_FIELD_COCKTAILS_ID);
    finally
      LItem.Free;
    end;
    Inc(LRow);
  end;
  grdLangs.Invalidate;
  UpdateButtons;
end;

// Dil satırlarının sunucuya giden hali: buluşma yeri, tarihi ya da saati dolu satırlar. Info tarihi boşsa giriş
// tarihi + Gün yazılır (eski ekranın sayı kutusu).
function TfrmCocktails.DetailsJson: string;
var
  LDetails: TJSONObject;
  LInfoDate: string;
  LLine: TJSONObject;
  LLines: TJSONArray;
  LPoint: string;
  LRow: Integer;
  LTime: string;
begin
  LDetails := TJSONObject.Create;
  try
    LLines := TJSONArray.Create;
    LDetails.AddPair(C_JSON_ROOT, LLines);
    for LRow := grdLangs.FixedRows to grdLangs.RowCount - 1 do
    begin
      LPoint    := Trim(grdLangs.Cells[C_LANG_COL_POINT, LRow]);
      LInfoDate := Trim(grdLangs.Cells[C_LANG_COL_DATE, LRow]);
      LTime     := Trim(grdLangs.Cells[C_LANG_COL_TIME, LRow]);
      if (LRow - grdLangs.FixedRows > High(FLangCodes)) or ((LPoint = '') and (LInfoDate = '') and (LTime = '')) then
        Continue;
      if LInfoDate = '' then
        LInfoDate := FormatDateTime(C_ISO_DATE, IncDay(dtpDate.Date, udDays.Position));
      LLine := TJSONObject.Create;
      LLines.AddElement(LLine);
      LLine.AddPair(C_JSON_CODE, FLangCodes[LRow - grdLangs.FixedRows]);
      LLine.AddPair(C_JSON_POINT, LPoint);
      LLine.AddPair(C_JSON_DATE, LInfoDate);
      LLine.AddPair(C_JSON_TIME, LTime);
    end;
    Result := LDetails.ToJSON;
  finally
    LDetails.Free;
  end;
end;

// AUpdate False: Ekle (otel + gün kaydı yoksa eklenir, varsa güncellenir; eski CREATEUPDATE). True: Güncelle.
procedure TfrmCocktails.Save(AUpdate: Boolean);
var
  LClient: THVApiClient;
  LData: TJSONObject;
  LDataJson: string;
  LHotelID: Integer;
  LID: Integer;
  LSelf: TfrmCocktails;
begin
  if Busy or (FLangHotelID = C_NO_ID) then
    Exit;
  grdLangs.EditorMode := False;
  LData := TJSONObject.Create;
  try
    LData.AddPair(C_FIELD_GUIDE, TJSONNumber.Create(GuideID));
    LData.AddPair(C_FIELD_HOTEL, TJSONNumber.Create(FLangHotelID));
    LData.AddPair(C_FIELD_DATE, DateText);
    LData.AddPair(C_FIELD_DETAILS, DetailsJson);
    LDataJson := LData.ToJSON;
  finally
    LData.Free;
  end;
  LID := C_NO_ID;
  if AUpdate then
    LID := FCocktailsID;
  LClient  := TAppContext.Client;
  LHotelID := FLangHotelID;
  LSelf    := Self;
  RunRequest(
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(C_ENTITY_COCKTAILS, LID, LDataJson));
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.lblInfo.Caption := AError
      else
      begin
        LSelf.lblInfo.Caption := TLocalizer.Caption(C_CAP_SAVED, 'Saved.');
        LSelf.LoadHotels(LHotelID);
      end;
    end);
end;

procedure TfrmCocktails.btnAddClick(Sender: TObject);
begin
  Save(False);
end;

procedure TfrmCocktails.btnUpdateClick(Sender: TObject);
begin
  if FCocktailsID <> C_NO_ID then
    Save(True);
end;

// Seçili otelin o günkü kaydı silinir (onay sorulur).
procedure TfrmCocktails.btnDeleteClick(Sender: TObject);
var
  LClient: THVApiClient;
  LHotelID: Integer;
  LID: Integer;
  LSelf: TfrmCocktails;
begin
  if Busy or (FCocktailsID = C_NO_ID) or not CanChange(gaDelete) then
    Exit;
  if not TfrmMessage.Confirm(C_MESSAGE_CONFIRM_DELETE, C_CONFIRM_FOCUS_NO,
    TLocalizer.Message(C_MESSAGE_CONFIRM_DELETE, 'Delete this record?')) then
    Exit;
  LClient  := TAppContext.Client;
  LID      := FCocktailsID;
  LHotelID := FLangHotelID;
  LSelf    := Self;
  RunRequest(
    function: string
    begin
      LClient.EntityDelete(C_ENTITY_COCKTAILS, LID);
      Result := '';
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.lblInfo.Caption := AError
      else
        LSelf.LoadHotels(LHotelID);
    end);
end;

procedure TfrmCocktails.btnRefreshClick(Sender: TObject);
begin
  if not Busy then
    LoadGuides;
end;

procedure TfrmCocktails.cmbGuideChange(Sender: TObject);
begin
  if not FSelecting and not Busy then
  begin
    ClearLangs;
    LoadHotels(C_NO_ID);
  end;
end;

// Giriş tarihi değişince rehberlerin o günkü sayıları ve oteller yeniden okunur.
procedure TfrmCocktails.dtpDateChange(Sender: TObject);
begin
  if not Busy then
    LoadGuides;
end;

procedure TfrmCocktails.chkAllHotelsClick(Sender: TObject);
begin
  if not Busy then
    LoadHotels(FLangHotelID);
end;

// Arama yazılırken her tuşta istek gitmesin: kısa bir beklemeden sonra okunur.
procedure TfrmCocktails.edtSearchChange(Sender: TObject);
begin
  tmrSearch.Enabled := False;
  tmrSearch.Enabled := True;
end;

procedure TfrmCocktails.tmrSearchTimer(Sender: TObject);
begin
  if Busy then
    Exit;   // sunucu beklenirken zamanlayıcı açık kalır, sonra yeniden dener
  tmrSearch.Enabled := False;
  LoadHotels(FLangHotelID);
end;

// Otel değişince dil satırları okunur; sunucu beklenirken satır değiştirilemez.
procedure TfrmCocktails.grdHotelsSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
begin
  if ARow = grdHotels.Row then
    Exit;
  if not FSelecting and Busy then
  begin
    CanSelect := False;
    Exit;
  end;
  grdHotels.Invalidate;
  if not FSelecting then
    TThread.ForceQueue(nil,
      procedure
      begin
        if IsLive(Self) and not Busy then
          LoadLangs;
      end);
end;

// Yalnızca buluşma yeri, info tarihi ve zaman sütunları düzenlenir.
procedure TfrmCocktails.grdLangsSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
begin
  ApplyLangEditing(ACol, ARow);
  grdLangs.Invalidate;
end;

procedure TfrmCocktails.grdLangsDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect;
  AState: TGridDrawState);
var
  LText: string;
  LTextRect: TRect;
begin
  grdLangs.Canvas.Brush.Style := bsSolid;
  if ARow < grdLangs.FixedRows then
    grdLangs.Canvas.Brush.Color := C_NAV_COLOR_PANE
  else if (ARow = grdLangs.Row) and (ACol = grdLangs.Col) then
    grdLangs.Canvas.Brush.Color := C_NAV_COLOR_SELECTED
  else
    grdLangs.Canvas.Brush.Color := C_NAV_COLOR_CARD;
  grdLangs.Canvas.FillRect(ARect);
  // DefaultDrawing kapalıyken tuval tablonun yazı tipini kendiliğinden almaz.
  grdLangs.Canvas.Font.Assign(grdLangs.Font);
  grdLangs.Canvas.Font.Color := C_NAV_COLOR_TEXT;
  if ARow < grdLangs.FixedRows then
  begin
    case ACol of
      C_LANG_COL_NAME:  LText := TLocalizer.Caption(C_CAP_LANGUAGES, 'Languages');
      C_LANG_COL_POINT: LText := TLocalizer.Caption(C_CAP_MEETING_POINT, 'Meeting Point');
      C_LANG_COL_DATE:  LText := TLocalizer.Caption(C_CAP_INFO_DATE, 'Info Date');
      C_LANG_COL_TIME:  LText := TLocalizer.Caption(C_CAP_TIME, 'Time');
    else
      LText := '';
    end;
  end
  else
    LText := TDateText.Show(grdLangs.Cells[ACol, ARow]);
  if LText = '' then
    Exit;
  grdLangs.Canvas.Brush.Style := bsClear;
  LTextRect := ARect;
  InflateRect(LTextRect, -MulDiv(C_TEXT_MARGIN, CurrentPPI, C_BASE_PPI), 0);
  DrawText(grdLangs.Canvas.Handle, PChar(LText), Length(LText), LTextRect,
    DT_SINGLELINE or DT_VCENTER or DT_LEFT or DT_END_ELLIPSIS or DT_NOPREFIX);
end;

procedure TfrmCocktails.grdHotelsDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect;
  AState: TGridDrawState);
var
  LAlign: Cardinal;
  LEntry: Integer;
  LText: string;
  LTextRect: TRect;
begin
  LEntry := C_NO_ENTRY;
  if (ARow >= grdHotels.FixedRows) and (ARow - grdHotels.FixedRows <= High(FHotels)) then
    LEntry := ARow - grdHotels.FixedRows;
  grdHotels.Canvas.Brush.Style := bsSolid;
  if ARow < grdHotels.FixedRows then
    grdHotels.Canvas.Brush.Color := C_NAV_COLOR_PANE
  else if (LEntry <> C_NO_ENTRY) and (ARow = grdHotels.Row) then
    grdHotels.Canvas.Brush.Color := C_NAV_COLOR_SELECTED
  else
    grdHotels.Canvas.Brush.Color := C_NAV_COLOR_CARD;
  grdHotels.Canvas.FillRect(ARect);
  grdHotels.Canvas.Font.Assign(grdHotels.Font);
  grdHotels.Canvas.Font.Color := C_NAV_COLOR_TEXT;
  LText  := '';
  LAlign := DT_LEFT;
  if ARow < grdHotels.FixedRows then
  begin
    case ACol of
      C_HOTEL_COL_NAME:    LText := TLocalizer.Caption(C_CAP_HOTEL, 'Hotel');
      C_HOTEL_COL_REGION:  LText := TLocalizer.Caption(C_CAP_REGION, 'Region');
      C_HOTEL_COL_ID:      LText := TLocalizer.Caption(C_CAP_RECORD_ID, 'Record Id');
      C_HOTEL_COL_SUMMARY: LText := TLocalizer.Caption(C_CAP_COCKTAIL, 'Cocktail');
    end;
  end
  else if LEntry <> C_NO_ENTRY then
  begin
    // Rehberin döneminde olmayan (yalnızca kaydı olan) otel soluk yazılır.
    if not FHotels[LEntry].InPeriod then
      grdHotels.Canvas.Font.Color := C_NAV_COLOR_SUBTLE;
    // Kaydı olan otel kalın yazılır.
    if FHotels[LEntry].CocktailsID <> C_NO_ID then
      grdHotels.Canvas.Font.Style := [fsBold];
    case ACol of
      C_HOTEL_COL_NAME:    LText := FHotels[LEntry].Name;
      C_HOTEL_COL_REGION:  LText := FHotels[LEntry].SubRegion;
      C_HOTEL_COL_ID:
        begin
          LText  := IntToStr(FHotels[LEntry].HotelID);
          LAlign := DT_RIGHT;
        end;
      C_HOTEL_COL_SUMMARY: LText := FHotels[LEntry].Summary;
    end;
  end;
  if LText = '' then
    Exit;
  grdHotels.Canvas.Brush.Style := bsClear;
  LTextRect := ARect;
  InflateRect(LTextRect, -MulDiv(C_TEXT_MARGIN, CurrentPPI, C_BASE_PPI), 0);
  DrawText(grdHotels.Canvas.Handle, PChar(LText), Length(LText), LTextRect,
    DT_SINGLELINE or DT_VCENTER or LAlign or DT_END_ELLIPSIS or DT_NOPREFIX);
end;

end.
