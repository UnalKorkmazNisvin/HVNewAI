unit fGuideHotels;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Grids;

type
  /// Ekranın dört tablosu: solda rehberler, ortada seçili rehberin dönemleri ve rehber kartındaki tur operatörleri,
  /// sağda seçili dönemin otelleri.
  TGuidePaneKind = (gpGuides, gpPeriods, gpOperators, gpHotels);

  /// Otel ekleme düğmeleri: bölgenin otelleri, alt bölgenin otelleri, tek otel.
  TGuideHotelAddKind = (haRegion, haSubRegion, haHotel);

  /// Bir tablonun sunucudan okunan satırları. Cells[satır][sütun] tabloda görünen metindir.
  TGuidePaneData = record
    /// Kayıt numarası (rehber, dönem, operatör ya da otel satırı).
    IDs: TArray<Integer>;
    Cells: TArray<TArray<string>>;
  end;

  /// Dönem satırının düzenleme alanlarına yazılan değerleri.
  TGuidePeriodInfo = record
    DateFrom: TDate;
    DateTo: TDate;
    Notes: string;
    /// Son değiştiren: ad, terminal ve zaman (eski ekranın alt satırı).
    Changed: string;
  end;

  /// Rehber Otelleri (10207; Sql\067): eski ekranın düzeni (ekran görüntüsü 06.12.2026). Rehber seçilince dönemleri
  /// ve rehber kartındaki tur operatörleri (salt okunur), dönem seçilince otelleri okunur. Dönem, ortadaki alanlardan
  /// eklenir / güncellenir / silinir; "Kopyala" seçili dönemi otelleriyle birlikte alanlardaki tarihlere kopyalar.
  /// Otel tablosu: Listeden sil, Bölge Ekle (bölgenin bütün otelleri), Alt Bölge Ekle, Otel Ekle. Tag = FormID.
  TfrmGuideHotels = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    btnRefresh: TButton;
    pnlLeft: TPanel;
    grdGuides: TStringGrid;
    pnlRight: TPanel;
    pnlHotelTools: TPanel;
    btnHotelDelete: TButton;
    btnRegionAdd: TButton;
    btnSubRegionAdd: TButton;
    btnHotelAdd: TButton;
    grdHotels: TStringGrid;
    pnlCenter: TPanel;
    pnlPeriodEdit: TPanel;
    lblDateFrom: TLabel;
    dtpDateFrom: TDateTimePicker;
    lblDateTo: TLabel;
    dtpDateTo: TDateTimePicker;
    lblNotes: TLabel;
    edtNotes: TEdit;
    btnPeriodAdd: TButton;
    btnPeriodUpdate: TButton;
    btnPeriodDelete: TButton;
    btnPeriodCopy: TButton;
    lblChanged: TLabel;
    grdPeriods: TStringGrid;
    pnlOperators: TPanel;
    grdOperators: TStringGrid;
    procedure FormResize(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnHotelAddClick(Sender: TObject);
    procedure btnHotelDeleteClick(Sender: TObject);
    procedure btnPeriodClick(Sender: TObject);
    procedure grdDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure grdSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
  strict private
    /// Sunucudan yanıtı beklenen istek sayısı.
    FPending: Integer;
    FPanes: array[TGuidePaneKind] of TGuidePaneData;
    /// Dönem satırlarının düzenleme değerleri (FPanes[gpPeriods] ile aynı sırada).
    FPeriods: TArray<TGuidePeriodInfo>;
    /// Tabloların sütunları: C_COLUMNS içindeki sıralar.
    FColumns: array[TGuidePaneKind] of TArray<Integer>;
    /// Alt tabloları süzen seçimler (0 = seçim yok).
    FGuideID: Integer;
    FPeriodID: Integer;
    /// Programın yaptığı satır seçimi alt tabloyu yeniden okutmaz.
    FSelecting: Boolean;
    procedure AddHotels(AKind: TGuideHotelAddKind);
    function CanChange(AAction: Integer): Boolean;
    procedure ClearPane(AKind: TGuidePaneKind);
    procedure DeleteHotel;
    procedure DeletePeriod;
    procedure FillGrid(AKind: TGuidePaneKind);
    procedure FillPeriodEdit(AEntry: Integer);
    function FilterJson(AKind: TGuidePaneKind): string;
    function GridOf(AKind: TGuidePaneKind): TStringGrid;
    procedure LoadChildren(AKind: TGuidePaneKind; AEntry: Integer);
    procedure LoadPane(AKind: TGuidePaneKind; ASelectID: Integer);
    function PaneOf(AGrid: TObject): TGuidePaneKind;
    procedure PaneLoaded(AKind: TGuidePaneKind; const AJson: string; const AError: string; ASelectID: Integer);
    function PeriodJson(ACopyFrom: Integer; out AJson: string): Boolean;
    procedure ReadPane(AKind: TGuidePaneKind; const AJson: string);
    function RowIndex(AKind: TGuidePaneKind; AGridRow: Integer): Integer;
    procedure RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
    procedure SavePeriod(AID: Integer; const ADataJson: string);
    procedure SetPending(ADelta: Integer);
    procedure Setup(AFormID: Integer; const ATitle: string);
    procedure UpdateButtons;
  strict private
    // Açık formlar: arka plandaki isteğin sonucu, form bu arada serbest kaldıysa uygulanmaz.
    class var FLive: TList<TfrmGuideHotels>;
    class constructor CreateLive;
    class destructor DestroyLive;
    class function IsLive(AForm: TfrmGuideHotels): Boolean; static;
  public
    /// Sayfa bu ekranda açılıyor mu: guidehotels tablosunun sayfası (10207).
    class function Supports(const AEntity: string): Boolean; static;
    /// Ekranı AParent içine gömülü açar. Dönen formun sahibi AParent'tır; çağıran, Busy True iken formu serbest
    /// bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; AFormID: Integer; const ATitle: string): TfrmGuideHotels; static;
    procedure AfterConstruction; override;
    destructor Destroy; override;
    /// Sunucudan yanıt bekleniyor.
    function Busy: Boolean;
  end;

implementation

{$R *.dfm}

uses
  System.DateUtils,
  System.JSON,
  System.Math,
  System.Threading,
  Winapi.Windows,
  Vcl.Graphics,
  uApiClient,
  uAppContext,
  uAppTheme,
  uDateText,
  uEntityLookups,
  uJsonHelper,
  uLocalizer,
  uNavPane,
  uUserGrants,
  fEntityPicker,
  fMessage;

type
  TCellKind = (ckText, ckDate);

  /// Tablonun liste görünümü (@View), Category süzgeci (0 = yok) ve kayıt numarası alanı.
  TPaneInfo = record
    View: Integer;
    Category: Integer;
    IDField: string;
  end;

  /// Tablo sütunu: liste yordamının kolonu, başlığı (CaptionID), 96 DPI genişliği ve biçimi (ckDate: 'yyyy-mm-dd'
  /// metni kullanıcının tarih biçiminde gösterilir).
  TPaneColumn = record
    Pane: TGuidePaneKind;
    Field: string;
    CaptionID: Integer;
    Caption: string;
    Width: Integer;
    Kind: TCellKind;
  end;

const
  C_ENTITY_GUIDE_HOTELS = 'guidehotels';
  C_CATEGORY_PERIOD    = 1;
  C_CATEGORY_HOTEL     = 3;
  // GetGuideHotelsList @View: 0 satırlar (Category ile süzülür), 1 rehberler, 2 rehber kartındaki operatörler.
  C_PANES: array[TGuidePaneKind] of TPaneInfo = (
    (View: 1; Category: 0; IDField: 'OwnerID'),
    (View: 0; Category: C_CATEGORY_PERIOD; IDField: 'GuideHotelID'),
    (View: 2; Category: 0; IDField: 'OperatorID'),
    (View: 0; Category: C_CATEGORY_HOTEL; IDField: 'GuideHotelID'));
  C_COLUMNS: array[0..12] of TPaneColumn = (
    (Pane: gpGuides; Field: 'OwnerName'; CaptionID: 10587; Caption: 'Name'; Width: 210; Kind: ckText),
    (Pane: gpGuides; Field: 'OwnerID'; CaptionID: 10832; Caption: 'Record Id'; Width: 70; Kind: ckText),
    (Pane: gpGuides; Field: 'LanguageName'; CaptionID: 10671; Caption: 'Language'; Width: 90; Kind: ckText),
    (Pane: gpPeriods; Field: 'GuideHotelID'; CaptionID: 10832; Caption: 'Record Id'; Width: 80; Kind: ckText),
    (Pane: gpPeriods; Field: 'DateFrom'; CaptionID: 11935; Caption: 'Begin Date'; Width: 100; Kind: ckDate),
    (Pane: gpPeriods; Field: 'DateTo'; CaptionID: 11936; Caption: 'End Date'; Width: 100; Kind: ckDate),
    (Pane: gpPeriods; Field: 'Notes'; CaptionID: 10243; Caption: 'Notes'; Width: 200; Kind: ckText),
    (Pane: gpOperators; Field: 'OperatorName'; CaptionID: 10035; Caption: 'Tour Operator'; Width: 260; Kind: ckText),
    (Pane: gpOperators; Field: 'OperatorCode'; CaptionID: 10615; Caption: 'Code'; Width: 70; Kind: ckText),
    (Pane: gpOperators; Field: 'OperatorID'; CaptionID: 10832; Caption: 'Record Id'; Width: 70; Kind: ckText),
    (Pane: gpHotels; Field: 'HotelName'; CaptionID: 10740; Caption: 'Hotel'; Width: 250; Kind: ckText),
    (Pane: gpHotels; Field: 'SubRegionName'; CaptionID: 10539; Caption: 'Sub Region'; Width: 130; Kind: ckText),
    (Pane: gpHotels; Field: 'HotelID'; CaptionID: 10832; Caption: 'Record Id'; Width: 70; Kind: ckText));
  C_FIELD_ITEMS        = 'items';
  C_FIELD_LANGUAGE     = 'Language';
  C_FIELD_VIEW         = 'View';
  C_FIELD_CATEGORY     = 'Category';
  C_FIELD_GUIDE        = 'GuideID';
  C_FIELD_MAIN         = 'MainID';
  C_FIELD_DATE_FROM    = 'DateFrom';
  C_FIELD_DATE_TO      = 'DateTo';
  C_FIELD_NOTES        = 'Notes';
  C_FIELD_SOURCE       = 'SourceID';
  C_FIELD_REGION       = 'RegionID';
  C_FIELD_SUBREGION    = 'SubRegionID';
  C_FIELD_HOTEL        = 'HotelID';
  C_FIELD_CHANGED_NAME = 'UpdatedName';
  C_FIELD_CHANGED_TERM = 'UpdatedTerminal';
  C_FIELD_CHANGED_AT   = 'UpdatedAt';
  // Seçim listeleri (TfrmEntityPicker): bölge 1114, alt bölge 1115, oteller.
  C_ENTITY_GEOGRAPHICS = 'geographics';
  C_ENTITY_HOTELS      = 'hotels';
  C_GEO_REGION         = 1114;
  C_GEO_SUBREGION      = 1115;
  C_NEW_RECORD         = 0;
  C_NO_ID              = 0;
  C_NO_ENTRY           = -1;
  C_FIXED_ROWS         = 1;
  C_ISO_DATE           = 'yyyy-mm-dd';
  C_CAP_BEGIN_DATE     = 11935;   // Begin Date
  C_CAP_END_DATE       = 11936;   // End Date
  C_CAP_NOTES          = 10243;   // Notes
  C_CAP_ADD_REGION     = 10223;   // Add Region
  C_CAP_ADD_SUBREGION  = 23134;   // Add Sub Region
  C_CAP_ADD_HOTEL      = 10224;   // Add Hotel
  C_CAP_LOADING        = 23713;   // Loading... (035)
  C_CAP_SAVED          = 23727;   // Saved. (064)
  C_CAP_INVALID_RANGE  = 23729;   // The begin date cannot be later than the end date. (067)
  C_MESSAGE_CONFIRM_DELETE = 20882;   // silme onayı (fBaseEdit ile aynı)
  C_CONFIRM_FOCUS_NO   = 2;
  C_ACTION_CREATE      = 0;
  C_ACTION_UPDATE      = 1;
  C_ACTION_DELETE      = 2;
  C_BASE_PPI           = 96;
  C_TEXT_MARGIN        = 6;
  C_GUIDES_SHARE       = 24;   // soldaki rehber tablosunun genişliği (%)
  C_HOTELS_SHARE       = 36;   // sağdaki otel tablosunun genişliği (%)
  C_OPERATORS_SHARE    = 40;   // ortadaki operatör tablosunun yüksekliği (orta panelin %)
  C_PERCENT            = 100;

// 'yyyy-mm-dd' metni tarihe çevrilir; değilse False.
function TryIsoDate(const AText: string; out ADate: TDate): Boolean;
var
  LDay: Integer;
  LMonth: Integer;
  LValue: TDateTime;
  LYear: Integer;
begin
  ADate  := 0;
  Result := (Length(AText) >= Length(C_ISO_DATE)) and TryStrToInt(Copy(AText, 1, 4), LYear) and
    TryStrToInt(Copy(AText, 6, 2), LMonth) and TryStrToInt(Copy(AText, 9, 2), LDay) and
    TryEncodeDate(LYear, LMonth, LDay, LValue);
  if Result then
    ADate := DateOf(LValue);
end;

{ TfrmGuideHotels }

class constructor TfrmGuideHotels.CreateLive;
begin
  FLive := TList<TfrmGuideHotels>.Create;
end;

class destructor TfrmGuideHotels.DestroyLive;
begin
  FreeAndNil(FLive);
end;

class function TfrmGuideHotels.IsLive(AForm: TfrmGuideHotels): Boolean;
begin
  Result := (FLive <> nil) and FLive.Contains(AForm);
end;

procedure TfrmGuideHotels.AfterConstruction;
begin
  inherited;
  if FLive <> nil then
    FLive.Add(Self);
end;

// Kapanış: tablolar yok edilirken seçim olayı gelebilir; olaylar önce ayrılır (TfrmTourDetails ile aynı).
destructor TfrmGuideHotels.Destroy;
var
  LKind: TGuidePaneKind;
begin
  if FLive <> nil then
    FLive.Remove(Self);
  for LKind := Low(TGuidePaneKind) to High(TGuidePaneKind) do
  begin
    // DFM okunamadan çıkılmışsa kontroller nil olabilir.
    if GridOf(LKind) <> nil then
    begin
      GridOf(LKind).OnSelectCell := nil;
      GridOf(LKind).OnDrawCell   := nil;
    end;
  end;
  OnResize := nil;
  inherited;
end;

class function TfrmGuideHotels.Supports(const AEntity: string): Boolean;
begin
  Result := SameText(AEntity, C_ENTITY_GUIDE_HOTELS);
end;

class function TfrmGuideHotels.CreateEmbedded(AParent: TWinControl; AFormID: Integer;
  const ATitle: string): TfrmGuideHotels;
begin
  Result := TfrmGuideHotels.Create(AParent);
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

function TfrmGuideHotels.Busy: Boolean;
begin
  Result := FPending > 0;
end;

procedure TfrmGuideHotels.Setup(AFormID: Integer; const ATitle: string);
var
  LIndex: Integer;
  LKind: TGuidePaneKind;
begin
  // Tag = FormID: başlık ve yetki bu numaradan gelir.
  Tag := AFormID;
  for LIndex := Low(C_COLUMNS) to High(C_COLUMNS) do
    FColumns[C_COLUMNS[LIndex].Pane] := FColumns[C_COLUMNS[LIndex].Pane] + [LIndex];
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlPeriodEdit, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlHotelTools, C_NAV_COLOR_CONTENT);
  lblTitle.Caption    := ATitle;
  lblInfo.Font.Color  := C_NAV_COLOR_SUBTLE;
  lblChanged.Font.Color := C_NAV_COLOR_SUBTLE;
  lblDateFrom.Caption := TLocalizer.Caption(C_CAP_BEGIN_DATE, 'Begin Date');
  lblDateTo.Caption   := TLocalizer.Caption(C_CAP_END_DATE, 'End Date');
  lblNotes.Caption    := TLocalizer.Caption(C_CAP_NOTES, 'Notes');
  dtpDateFrom.Date    := Date;
  dtpDateTo.Date      := Date;
  for LKind := Low(TGuidePaneKind) to High(TGuidePaneKind) do
    FillGrid(LKind);
  FormResize(Self);
  LoadPane(gpGuides, C_NO_ID);
end;

function TfrmGuideHotels.GridOf(AKind: TGuidePaneKind): TStringGrid;
begin
  case AKind of
    gpGuides:    Result := grdGuides;
    gpPeriods:   Result := grdPeriods;
    gpOperators: Result := grdOperators;
  else
    Result := grdHotels;
  end;
end;

function TfrmGuideHotels.PaneOf(AGrid: TObject): TGuidePaneKind;
var
  LKind: TGuidePaneKind;
begin
  Result := gpGuides;
  for LKind := Low(TGuidePaneKind) to High(TGuidePaneKind) do
  begin
    if GridOf(LKind) = AGrid then
      Result := LKind;
  end;
end;

// Grid satırının kayıt sırası; boş ya da başlık satırında C_NO_ENTRY.
function TfrmGuideHotels.RowIndex(AKind: TGuidePaneKind; AGridRow: Integer): Integer;
begin
  Result := C_NO_ENTRY;
  if (AGridRow >= C_FIXED_ROWS) and (AGridRow - C_FIXED_ROWS <= High(FPanes[AKind].IDs)) then
    Result := AGridRow - C_FIXED_ROWS;
end;

// Kayıt eklemek, değiştirmek ya da silmek için yetki (C_ACTION_...).
function TfrmGuideHotels.CanChange(AAction: Integer): Boolean;
begin
  case AAction of
    C_ACTION_CREATE: Result := TUserGrants.Can(Integer(Tag), gaCreate);
    C_ACTION_DELETE: Result := TUserGrants.Can(Integer(Tag), gaDelete);
  else
    Result := TUserGrants.Can(Integer(Tag), gaUpdate);
  end;
end;

procedure TfrmGuideHotels.FormResize(Sender: TObject);
begin
  // DFM okunurken (kontroller henüz yokken) gelebilir.
  if (pnlLeft = nil) or (pnlRight = nil) or (pnlCenter = nil) or (pnlOperators = nil) then
    Exit;
  pnlLeft.Width       := MulDiv(ClientWidth, C_GUIDES_SHARE, C_PERCENT);
  pnlRight.Width      := MulDiv(ClientWidth, C_HOTELS_SHARE, C_PERCENT);
  pnlOperators.Height := MulDiv(pnlCenter.ClientHeight - pnlPeriodEdit.Height, C_OPERATORS_SHARE, C_PERCENT);
end;

procedure TfrmGuideHotels.UpdateButtons;
var
  LIdle: Boolean;
  LPeriod: Boolean;
begin
  LIdle   := not Busy;
  LPeriod := LIdle and (FPeriodID > 0);
  btnRefresh.Enabled      := LIdle;
  btnPeriodAdd.Enabled    := LIdle and (FGuideID > 0) and CanChange(C_ACTION_CREATE);
  btnPeriodCopy.Enabled   := LPeriod and (FGuideID > 0) and CanChange(C_ACTION_CREATE);
  btnPeriodUpdate.Enabled := LPeriod and CanChange(C_ACTION_UPDATE);
  btnPeriodDelete.Enabled := LPeriod and CanChange(C_ACTION_DELETE);
  btnRegionAdd.Enabled    := LPeriod and CanChange(C_ACTION_CREATE);
  btnSubRegionAdd.Enabled := LPeriod and CanChange(C_ACTION_CREATE);
  btnHotelAdd.Enabled     := LPeriod and CanChange(C_ACTION_CREATE);
  btnHotelDelete.Enabled  := LIdle and (RowIndex(gpHotels, grdHotels.Row) >= 0) and CanChange(C_ACTION_DELETE);
end;

procedure TfrmGuideHotels.SetPending(ADelta: Integer);
begin
  FPending := Max(0, FPending + ADelta);
  UpdateButtons;
end;

// İş arka planda yapılır; sonuç (metin, hata) ana thread'de ADone'a verilir.
procedure TfrmGuideHotels.RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
var
  LSelf: TfrmGuideHotels;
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

// Süzgeç: dil, görünüm ve üst tablolardaki seçim (Sql\067 GetGuideHotelsList).
function TfrmGuideHotels.FilterJson(AKind: TGuidePaneKind): string;
var
  LFilter: TJSONObject;
begin
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair(C_FIELD_LANGUAGE, TLocalizer.Language);
    LFilter.AddPair(C_FIELD_VIEW, TJSONNumber.Create(C_PANES[AKind].View));
    if C_PANES[AKind].Category > 0 then
      LFilter.AddPair(C_FIELD_CATEGORY, TJSONNumber.Create(C_PANES[AKind].Category));
    case AKind of
      gpPeriods, gpOperators:
        LFilter.AddPair(C_FIELD_GUIDE, TJSONNumber.Create(FGuideID));
      gpHotels:
        LFilter.AddPair(C_FIELD_MAIN, TJSONNumber.Create(FPeriodID));
    end;
    Result := LFilter.ToJSON;
  finally
    LFilter.Free;
  end;
end;

// Tablo ve ona bağlı tablolar boşaltılır: rehber > dönemler ve operatörler, dönem > oteller.
procedure TfrmGuideHotels.ClearPane(AKind: TGuidePaneKind);
begin
  FPanes[AKind] := Default(TGuidePaneData);
  FillGrid(AKind);
  case AKind of
    gpGuides:
      begin
        FGuideID := C_NO_ID;
        ClearPane(gpPeriods);
        ClearPane(gpOperators);
      end;
    gpPeriods:
      begin
        FPeriods  := nil;
        FPeriodID := C_NO_ID;
        FillPeriodEdit(C_NO_ENTRY);
        ClearPane(gpHotels);
      end;
  end;
  UpdateButtons;
end;

procedure TfrmGuideHotels.LoadPane(AKind: TGuidePaneKind; ASelectID: Integer);
var
  LClient: THVApiClient;
  LFilterJson: string;
  LKind: TGuidePaneKind;
  LSelf: TfrmGuideHotels;
  LSelectID: Integer;
begin
  LFilterJson := FilterJson(AKind);
  ClearPane(AKind);
  LClient   := TAppContext.Client;
  LKind     := AKind;
  LSelectID := ASelectID;
  LSelf     := Self;
  lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_GUIDE_HOTELS, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.PaneLoaded(LKind, AJson, AError, LSelectID);
    end);
end;

// Okunan satırlar tabloya yazılır; ASelectID numaralı kayıt (yoksa ilk satır) seçilir ve bağlı tablolar okunur.
procedure TfrmGuideHotels.PaneLoaded(AKind: TGuidePaneKind; const AJson: string; const AError: string;
  ASelectID: Integer);
var
  LEntry: Integer;
  LIndex: Integer;
begin
  if AError <> '' then
  begin
    lblInfo.Caption := AError;
    Exit;
  end;
  if not Busy then
    lblInfo.Caption := '';
  ReadPane(AKind, AJson);
  FillGrid(AKind);
  LEntry := C_NO_ENTRY;
  for LIndex := 0 to High(FPanes[AKind].IDs) do
  begin
    if (LEntry = C_NO_ENTRY) and (FPanes[AKind].IDs[LIndex] = ASelectID) then
      LEntry := LIndex;
  end;
  if (LEntry = C_NO_ENTRY) and (Length(FPanes[AKind].IDs) > 0) then
    LEntry := 0;
  if LEntry <> C_NO_ENTRY then
  begin
    FSelecting := True;
    try
      GridOf(AKind).Row := C_FIXED_ROWS + LEntry;
    finally
      FSelecting := False;
    end;
  end;
  LoadChildren(AKind, LEntry);
  UpdateButtons;
end;

// AKind tablosunda AEntry satırı seçildi: bağlı tablolar bu satıra göre okunur (satır yoksa boşaltılır).
procedure TfrmGuideHotels.LoadChildren(AKind: TGuidePaneKind; AEntry: Integer);
var
  LID: Integer;
begin
  LID := C_NO_ID;
  if AEntry <> C_NO_ENTRY then
    LID := FPanes[AKind].IDs[AEntry];
  case AKind of
    gpGuides:
      begin
        FGuideID := LID;
        if LID = C_NO_ID then
        begin
          ClearPane(gpPeriods);
          ClearPane(gpOperators);
        end
        else
        begin
          LoadPane(gpPeriods, C_NO_ID);
          LoadPane(gpOperators, C_NO_ID);
        end;
      end;
    gpPeriods:
      begin
        FPeriodID := LID;
        FillPeriodEdit(AEntry);
        if LID = C_NO_ID then
          ClearPane(gpHotels)
        else
          LoadPane(gpHotels, C_NO_ID);
      end;
  end;
end;

procedure TfrmGuideHotels.ReadPane(AKind: TGuidePaneKind; const AJson: string);
var
  LCol: Integer;
  LEntry: Integer;
  LIndex: Integer;
  LInfo: TGuidePeriodInfo;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LRoot: TJSONValue;
  LTerminal: string;
begin
  FPanes[AKind] := Default(TGuidePaneData);
  if AKind = gpPeriods then
    FPeriods := nil;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := nil;
    if LRoot is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LRoot), C_FIELD_ITEMS);
    if LItems is TJSONArray then
    begin
      for LIndex := 0 to TJSONArray(LItems).Count - 1 do
      begin
        if TJSONArray(LItems).Items[LIndex] is TJSONObject then
        begin
          LItem  := TJSONObject(TJSONArray(LItems).Items[LIndex]);
          LEntry := Length(FPanes[AKind].IDs);
          FPanes[AKind].IDs := FPanes[AKind].IDs + [TJsonHelper.Int(LItem, C_PANES[AKind].IDField)];
          SetLength(FPanes[AKind].Cells, LEntry + 1);
          SetLength(FPanes[AKind].Cells[LEntry], Length(FColumns[AKind]));
          for LCol := 0 to High(FColumns[AKind]) do
            FPanes[AKind].Cells[LEntry][LCol] := TJsonHelper.Str(LItem, C_COLUMNS[FColumns[AKind][LCol]].Field);
          if AKind = gpPeriods then
          begin
            LInfo := Default(TGuidePeriodInfo);
            TryIsoDate(TJsonHelper.Str(LItem, C_FIELD_DATE_FROM), LInfo.DateFrom);
            TryIsoDate(TJsonHelper.Str(LItem, C_FIELD_DATE_TO), LInfo.DateTo);
            LInfo.Notes := TJsonHelper.Str(LItem, C_FIELD_NOTES);
            LTerminal   := TJsonHelper.Str(LItem, C_FIELD_CHANGED_TERM);
            LInfo.Changed := Trim(TJsonHelper.Str(LItem, C_FIELD_CHANGED_NAME) + '   ' + LTerminal);
            if TJsonHelper.Str(LItem, C_FIELD_CHANGED_AT) <> '' then
              LInfo.Changed := LInfo.Changed + ' - ' +
                TDateText.Show(TJsonHelper.LocalTimeText(TJsonHelper.Str(LItem, C_FIELD_CHANGED_AT)));
            FPeriods := FPeriods + [LInfo];
          end;
        end;
      end;
    end;
  finally
    LRoot.Free;
  end;
end;

// Satır / sütun sayısı değişirken grid seçimi kendiliğinden kayabilir: bu seçim bağlı tabloları okutmaz.
procedure TfrmGuideHotels.FillGrid(AKind: TGuidePaneKind);
var
  LCol: Integer;
  LGrid: TStringGrid;
  LSelecting: Boolean;
begin
  LGrid      := GridOf(AKind);
  LSelecting := FSelecting;
  FSelecting := True;
  try
    LGrid.ColCount := Max(1, Length(FColumns[AKind]));
    LGrid.RowCount := C_FIXED_ROWS + Max(1, Length(FPanes[AKind].IDs));
    LGrid.Row      := C_FIXED_ROWS;
    for LCol := 0 to High(FColumns[AKind]) do
      LGrid.ColWidths[LCol] := MulDiv(C_COLUMNS[FColumns[AKind][LCol]].Width, CurrentPPI, C_BASE_PPI);
  finally
    FSelecting := LSelecting;
  end;
  LGrid.Invalidate;
end;

// Dönem alanları seçili satırın değerleriyle doldurulur (satır yoksa notlar ve değiştiren boşaltılır; tarihler
// yeni dönem için kalır).
procedure TfrmGuideHotels.FillPeriodEdit(AEntry: Integer);
begin
  if (AEntry <> C_NO_ENTRY) and (AEntry <= High(FPeriods)) then
  begin
    if FPeriods[AEntry].DateFrom > 0 then
      dtpDateFrom.Date := FPeriods[AEntry].DateFrom;
    if FPeriods[AEntry].DateTo > 0 then
      dtpDateTo.Date := FPeriods[AEntry].DateTo;
    edtNotes.Text      := FPeriods[AEntry].Notes;
    lblChanged.Caption := FPeriods[AEntry].Changed;
  end
  else
  begin
    edtNotes.Text      := '';
    lblChanged.Caption := '';
  end;
end;

// Dönem alanlarından kayıt verisi (rehber, tarihler, notlar; ACopyFrom > 0 ise kaynak dönem). Başlama bitişten
// sonraysa False (uyarı başlıkta).
function TfrmGuideHotels.PeriodJson(ACopyFrom: Integer; out AJson: string): Boolean;
var
  LData: TJSONObject;
begin
  AJson  := '';
  Result := DateOf(dtpDateFrom.Date) <= DateOf(dtpDateTo.Date);
  if not Result then
  begin
    lblInfo.Caption := TLocalizer.Caption(C_CAP_INVALID_RANGE, 'The begin date cannot be later than the end date.');
    Exit;
  end;
  LData := TJSONObject.Create;
  try
    LData.AddPair(C_FIELD_CATEGORY, TJSONNumber.Create(C_CATEGORY_PERIOD));
    LData.AddPair(C_FIELD_GUIDE, TJSONNumber.Create(FGuideID));
    LData.AddPair(C_FIELD_DATE_FROM, FormatDateTime(C_ISO_DATE, dtpDateFrom.Date));
    LData.AddPair(C_FIELD_DATE_TO, FormatDateTime(C_ISO_DATE, dtpDateTo.Date));
    LData.AddPair(C_FIELD_NOTES, Trim(edtNotes.Text));
    if ACopyFrom > 0 then
      LData.AddPair(C_FIELD_SOURCE, TJSONNumber.Create(ACopyFrom));
    AJson := LData.ToJSON;
  finally
    LData.Free;
  end;
end;

// Dönem kaydedilir (AID = 0 yeni dönem); dönemler yeniden okunur ve kaydedilen dönem seçilir.
procedure TfrmGuideHotels.SavePeriod(AID: Integer; const ADataJson: string);
var
  LClient: THVApiClient;
  LDataJson: string;
  LID: Integer;
  LSelf: TfrmGuideHotels;
begin
  LClient   := TAppContext.Client;
  LID       := AID;
  LDataJson := ADataJson;
  LSelf     := Self;
  RunRequest(
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(C_ENTITY_GUIDE_HOTELS, LID, LDataJson));
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.lblInfo.Caption := AError
      else
      begin
        LSelf.LoadPane(gpPeriods, StrToIntDef(AResult, LID));
        LSelf.lblInfo.Caption := TLocalizer.Caption(C_CAP_SAVED, 'Saved.');
      end;
    end);
end;

// Seçili dönem silinir (onay sorulur); sunucu dönemin operatör ve otel satırlarını da siler.
procedure TfrmGuideHotels.DeletePeriod;
var
  LClient: THVApiClient;
  LID: Integer;
  LSelf: TfrmGuideHotels;
begin
  if Busy or (FPeriodID = C_NO_ID) or not CanChange(C_ACTION_DELETE) then
    Exit;
  if not TfrmMessage.Confirm(C_MESSAGE_CONFIRM_DELETE, C_CONFIRM_FOCUS_NO,
    TLocalizer.Message(C_MESSAGE_CONFIRM_DELETE, 'Delete this record?')) then
    Exit;
  LClient := TAppContext.Client;
  LID     := FPeriodID;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      LClient.EntityDelete(C_ENTITY_GUIDE_HOTELS, LID);
      Result := '';
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.lblInfo.Caption := AError
      else
        LSelf.LoadPane(gpPeriods, C_NO_ID);
    end);
end;

// Seçim listesinden seçilen bölgenin / alt bölgenin bütün otelleri ya da tek otel seçili döneme eklenir (sunucu
// dönemde olanları atlar); otel tablosu yeniden okunur.
procedure TfrmGuideHotels.AddHotels(AKind: TGuideHotelAddKind);
var
  LClient: THVApiClient;
  LData: TJSONObject;
  LDataJson: string;
  LLookup: TEntityLookup;
  LPickedID: Integer;
  LSelf: TfrmGuideHotels;
  LTitle: string;
begin
  if Busy or (FPeriodID = C_NO_ID) or not CanChange(C_ACTION_CREATE) then
    Exit;
  LLookup := Default(TEntityLookup);
  LLookup.Entity := C_ENTITY_GUIDE_HOTELS;
  case AKind of
    haRegion:
      begin
        LLookup.Field        := C_FIELD_REGION;
        LLookup.TargetEntity := C_ENTITY_GEOGRAPHICS;
        LLookup.TargetType   := C_GEO_REGION;
        LTitle := TLocalizer.Caption(C_CAP_ADD_REGION, 'Add Region');
      end;
    haSubRegion:
      begin
        LLookup.Field        := C_FIELD_SUBREGION;
        LLookup.TargetEntity := C_ENTITY_GEOGRAPHICS;
        LLookup.TargetType   := C_GEO_SUBREGION;
        LTitle := TLocalizer.Caption(C_CAP_ADD_SUBREGION, 'Add Sub Region');
      end;
  else
    begin
      LLookup.Field        := C_FIELD_HOTEL;
      LLookup.TargetEntity := C_ENTITY_HOTELS;
      LTitle := TLocalizer.Caption(C_CAP_ADD_HOTEL, 'Add Hotel');
    end;
  end;
  LPickedID := C_NO_ID;
  if not TfrmEntityPicker.Execute(LLookup, LTitle, LPickedID) or (LPickedID = C_NO_ID) then
    Exit;
  LData := TJSONObject.Create;
  try
    LData.AddPair(C_FIELD_CATEGORY, TJSONNumber.Create(C_CATEGORY_HOTEL));
    LData.AddPair(C_FIELD_MAIN, TJSONNumber.Create(FPeriodID));
    LData.AddPair(LLookup.Field, TJSONNumber.Create(LPickedID));
    LDataJson := LData.ToJSON;
  finally
    LData.Free;
  end;
  LClient := TAppContext.Client;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(C_ENTITY_GUIDE_HOTELS, C_NEW_RECORD, LDataJson));
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.lblInfo.Caption := AError
      else
        LSelf.LoadPane(gpHotels, StrToIntDef(AResult, C_NO_ID));
    end);
end;

// Seçili otel satırı silinir (onay sorulur).
procedure TfrmGuideHotels.DeleteHotel;
var
  LClient: THVApiClient;
  LEntry: Integer;
  LID: Integer;
  LSelf: TfrmGuideHotels;
begin
  LEntry := RowIndex(gpHotels, grdHotels.Row);
  if Busy or (LEntry = C_NO_ENTRY) or not CanChange(C_ACTION_DELETE) then
    Exit;
  if not TfrmMessage.Confirm(C_MESSAGE_CONFIRM_DELETE, C_CONFIRM_FOCUS_NO,
    TLocalizer.Message(C_MESSAGE_CONFIRM_DELETE, 'Delete this record?')) then
    Exit;
  LClient := TAppContext.Client;
  LID     := FPanes[gpHotels].IDs[LEntry];
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      LClient.EntityDelete(C_ENTITY_GUIDE_HOTELS, LID);
      Result := '';
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.lblInfo.Caption := AError
      else
        LSelf.LoadPane(gpHotels, C_NO_ID);
    end);
end;

procedure TfrmGuideHotels.btnRefreshClick(Sender: TObject);
begin
  if Busy then
    Exit;
  LoadPane(gpGuides, FGuideID);
end;

// Dönem düğmeleri: Ekle (alanlardan yeni dönem), Güncelle (seçili dönem), Sil, Kopyala (seçili dönem otelleriyle
// birlikte alanlardaki tarihlere).
procedure TfrmGuideHotels.btnPeriodClick(Sender: TObject);
var
  LDataJson: string;
begin
  if Busy then
    Exit;
  if Sender = btnPeriodDelete then
    DeletePeriod
  else if Sender = btnPeriodUpdate then
  begin
    if (FPeriodID <> C_NO_ID) and CanChange(C_ACTION_UPDATE) and PeriodJson(C_NO_ID, LDataJson) then
      SavePeriod(FPeriodID, LDataJson);
  end
  else if Sender = btnPeriodCopy then
  begin
    if (FGuideID <> C_NO_ID) and (FPeriodID <> C_NO_ID) and CanChange(C_ACTION_CREATE) and
      PeriodJson(FPeriodID, LDataJson) then
      SavePeriod(C_NEW_RECORD, LDataJson);
  end
  else if (Sender = btnPeriodAdd) and (FGuideID <> C_NO_ID) and CanChange(C_ACTION_CREATE) and
    PeriodJson(C_NO_ID, LDataJson) then
    SavePeriod(C_NEW_RECORD, LDataJson);
end;

procedure TfrmGuideHotels.btnHotelAddClick(Sender: TObject);
begin
  if Sender = btnRegionAdd then
    AddHotels(haRegion)
  else if Sender = btnSubRegionAdd then
    AddHotels(haSubRegion)
  else if Sender = btnHotelAdd then
    AddHotels(haHotel);
end;

procedure TfrmGuideHotels.btnHotelDeleteClick(Sender: TObject);
begin
  DeleteHotel;
end;

// Satır değişince bağlı tablolar yeniden okunur; sunucu beklenirken satır değiştirilemez.
procedure TfrmGuideHotels.grdSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
var
  LGrid: TStringGrid;
  LKind: TGuidePaneKind;
  LRowChanged: Boolean;
begin
  LKind       := PaneOf(Sender);
  LGrid       := GridOf(LKind);
  LRowChanged := ARow <> LGrid.Row;
  if LRowChanged and not FSelecting and Busy then
  begin
    CanSelect := False;
    Exit;
  end;
  if LRowChanged and not FSelecting and (LKind in [gpGuides, gpPeriods]) then
    LoadChildren(LKind, RowIndex(LKind, ARow));
  LGrid.Invalidate;
  UpdateButtons;
end;

procedure TfrmGuideHotels.grdDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
var
  LColumn: TPaneColumn;
  LDate: TDate;
  LEntry: Integer;
  LGrid: TStringGrid;
  LKind: TGuidePaneKind;
  LText: string;
  LTextRect: TRect;
begin
  LKind  := PaneOf(Sender);
  LGrid  := GridOf(LKind);
  LEntry := RowIndex(LKind, ARow);
  LGrid.Canvas.Brush.Style := bsSolid;
  if ARow < C_FIXED_ROWS then
    LGrid.Canvas.Brush.Color := C_NAV_COLOR_PANE
  else if (LEntry <> C_NO_ENTRY) and (ARow = LGrid.Row) then
    LGrid.Canvas.Brush.Color := C_NAV_COLOR_SELECTED
  else
    LGrid.Canvas.Brush.Color := C_NAV_COLOR_CARD;
  LGrid.Canvas.FillRect(ARect);
  // DefaultDrawing kapalıyken tuval tablonun yazı tipini kendiliğinden almaz.
  LGrid.Canvas.Font.Assign(LGrid.Font);
  LGrid.Canvas.Font.Color := C_NAV_COLOR_TEXT;
  if (ACol < 0) or (ACol > High(FColumns[LKind])) then
    Exit;
  LColumn := C_COLUMNS[FColumns[LKind][ACol]];
  LText   := '';
  if ARow < C_FIXED_ROWS then
    LText := TLocalizer.Caption(LColumn.CaptionID, LColumn.Caption)
  else if LEntry <> C_NO_ENTRY then
  begin
    LText := FPanes[LKind].Cells[LEntry][ACol];
    if (LColumn.Kind = ckDate) and TryIsoDate(LText, LDate) then
      LText := DateToStr(LDate);
  end;
  LTextRect := ARect;
  InflateRect(LTextRect, -MulDiv(C_TEXT_MARGIN, CurrentPPI, C_BASE_PPI), 0);
  DrawText(LGrid.Canvas.Handle, PChar(LText), Length(LText), LTextRect,
    DT_SINGLELINE or DT_VCENTER or DT_LEFT or DT_END_ELLIPSIS or DT_NOPREFIX);
end;

end.
