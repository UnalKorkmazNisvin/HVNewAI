unit fPickUpTimes;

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
  Vcl.Grids;

type
  /// Ekranın üç tablosu: solda turlar, ortada seçili turun alt bölgeleri (Types 101), sağda seçili alt bölgenin
  /// otelleri (Types 103).
  TPickUpPaneKind = (ppTours, ppSubRegions, ppHotels);

  /// Ekleme düğmeleri: başka turdan kopyala, bölgenin bütün alt bölgeleri, tek alt bölge, otel.
  TPickUpAddKind = (paCopy, paRegion, paSubRegion, paHotel);

  /// Bir tablonun sunucudan okunan satırları. Cells[satır][sütun] tabloda görünen metindir.
  TPickUpPaneData = record
    /// Kayıt numarası (tur ya da PickUpsID).
    IDs: TArray<Integer>;
    /// Alt tabloyu süzen numara: turda ExcursionID, alt bölgede SubRegionID.
    Keys: TArray<Integer>;
    Cells: TArray<TArray<string>>;
  end;

  /// Otel Alış Zamanları (10205; Sql\066): eski ekranın düzeni (ekran görüntüsü 06.12.2026). Tur seçilince alt
  /// bölgeleri, alt bölge seçilince otelleri okunur. Saat ve sıra hücrede değiştirilir; hücreden çıkınca yalnızca o
  /// alan kaydedilir. "Kopyala" seçilen başka turun alt bölgelerini, "Bölge Ekle" bölgenin bütün alt bölgelerini
  /// (sıra = alt bölgenin transfer sırası), "Alt Bölge Ekle" tek alt bölgeyi seçili tura ekler; "Otel Ekle" seçili
  /// alt bölgeye otel ekler (saat ve sıra alt bölgeden). Alt bölge silinince otelleri de silinir. Tag = FormID.
  TfrmPickUpTimes = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    btnRefresh: TButton;
    pnlLeft: TPanel;
    grdTours: TStringGrid;
    pnlCenter: TPanel;
    pnlSubRegionTools: TPanel;
    btnSubRegionDelete: TButton;
    btnCopy: TButton;
    btnRegionAdd: TButton;
    btnSubRegionAdd: TButton;
    grdSubRegions: TStringGrid;
    pnlRight: TPanel;
    pnlHotelTools: TPanel;
    btnHotelDelete: TButton;
    btnHotelAdd: TButton;
    grdHotels: TStringGrid;
    procedure FormResize(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnAddClick(Sender: TObject);
    procedure btnDeleteClick(Sender: TObject);
    procedure grdDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure grdExit(Sender: TObject);
    procedure grdGetEditText(Sender: TObject; ACol, ARow: LongInt; var Value: string);
    procedure grdSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
    procedure grdSetEditText(Sender: TObject; ACol, ARow: LongInt; const Value: string);
  strict private
    /// Sunucudan yanıtı beklenen istek sayısı.
    FPending: Integer;
    FPanes: array[TPickUpPaneKind] of TPickUpPaneData;
    /// Tabloların sütunları: C_COLUMNS içindeki sıralar.
    FColumns: array[TPickUpPaneKind] of TArray<Integer>;
    /// Alt tabloları süzen seçimler (0 = seçim yok).
    FExcursionID: Integer;
    FSubRegionID: Integer;
    /// Düzenlenmekte olan hücre: tablo, grid koordinatı (-1 = yok) ve yazılan metin.
    FEditPane: TPickUpPaneKind;
    FEditCol: Integer;
    FEditRow: Integer;
    FEditText: string;
    /// Programın yaptığı satır seçimi alt tabloyu yeniden okutmaz.
    FSelecting: Boolean;
    procedure AddRows(AKind: TPickUpAddKind);
    procedure ApplyEditing(AKind: TPickUpPaneKind; ACol: Integer; ARow: Integer);
    function CanChange(AAction: Integer): Boolean;
    procedure ClearPane(AKind: TPickUpPaneKind);
    procedure CommitEdit;
    procedure DeleteRow(AKind: TPickUpPaneKind);
    procedure FillGrid(AKind: TPickUpPaneKind);
    function FilterJson(AKind: TPickUpPaneKind): string;
    function GridOf(AKind: TPickUpPaneKind): TStringGrid;
    function HasChild(AKind: TPickUpPaneKind; out AChild: TPickUpPaneKind): Boolean;
    procedure LoadChildren(AKind: TPickUpPaneKind; AEntry: Integer);
    procedure LoadPane(AKind: TPickUpPaneKind; ASelectID: Integer);
    function PaneOf(AGrid: TObject): TPickUpPaneKind;
    procedure PaneLoaded(AKind: TPickUpPaneKind; const AJson: string; const AError: string; ASelectID: Integer);
    procedure ReadPane(AKind: TPickUpPaneKind; const AJson: string);
    function RowIndex(AKind: TPickUpPaneKind; AGridRow: Integer): Integer;
    procedure RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
    procedure SaveCell(AKind: TPickUpPaneKind; AEntry: Integer; ACol: Integer; const AText: string);
    procedure SetPending(ADelta: Integer);
    procedure Setup(AFormID: Integer; const ATitle: string);
    procedure UpdateButtons;
  strict private
    // Açık formlar: arka plandaki isteğin sonucu, form bu arada serbest kaldıysa uygulanmaz.
    class var FLive: TList<TfrmPickUpTimes>;
    class constructor CreateLive;
    class destructor DestroyLive;
    class function IsLive(AForm: TfrmPickUpTimes): Boolean; static;
  public
    /// Sayfa bu ekranda açılıyor mu: pickuptimes tablosunun sayfası (10205).
    class function Supports(const AEntity: string): Boolean; static;
    /// Ekranı AParent içine gömülü açar. Dönen formun sahibi AParent'tır; çağıran, Busy True iken formu serbest
    /// bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; AFormID: Integer; const ATitle: string): TfrmPickUpTimes; static;
    procedure AfterConstruction; override;
    destructor Destroy; override;
    /// Sunucudan yanıt bekleniyor.
    function Busy: Boolean;
  end;

implementation

{$R *.dfm}

uses
  System.JSON,
  System.Math,
  System.Threading,
  Winapi.Windows,
  Vcl.Graphics,
  uApiClient,
  uAppContext,
  uAppTheme,
  uEntityLookups,
  uJsonHelper,
  uLocalizer,
  uNavPane,
  uUserGrants,
  fEntityPicker,
  fMessage;

type
  TCellKind = (ckText, ckInteger, ckTime);

  /// Tablonun liste görünümü (@View), türü (Types; 0 = süzülmez), kayıt numarası ve alt tabloyu süzen alanı.
  TPaneInfo = record
    View: Integer;
    Types: Integer;
    IDField: string;
    KeyField: string;
  end;

  /// Tablo sütunu: liste yordamının kolonu, başlığı (CaptionID), 96 DPI genişliği ve düzenleme biçimi
  /// (ckText düzenlenmez).
  TPaneColumn = record
    Pane: TPickUpPaneKind;
    Field: string;
    CaptionID: Integer;
    Caption: string;
    Width: Integer;
    Kind: TCellKind;
  end;

const
  C_ENTITY_PICKUPS     = 'pickuptimes';
  C_TYPE_SUBREGION     = 101;
  C_TYPE_HOTEL         = 103;
  // GetPickUpTimesList @View: 0 satırlar (Types ile süzülür), 1 turlar.
  C_PANES: array[TPickUpPaneKind] of TPaneInfo = (
    (View: 1; Types: 0; IDField: 'OwnerID'; KeyField: 'ExcursionID'),
    (View: 0; Types: C_TYPE_SUBREGION; IDField: 'PickUpsID'; KeyField: 'SubRegionID'),
    (View: 0; Types: C_TYPE_HOTEL; IDField: 'PickUpsID'; KeyField: 'HotelID'));
  C_COLUMNS: array[0..12] of TPaneColumn = (
    (Pane: ppTours; Field: 'OwnerName'; CaptionID: 12227; Caption: 'Name of Tour'; Width: 230; Kind: ckText),
    (Pane: ppTours; Field: 'OwnerCode'; CaptionID: 10615; Caption: 'Code'; Width: 70; Kind: ckText),
    (Pane: ppTours; Field: 'OwnerID'; CaptionID: 10832; Caption: 'Record Id'; Width: 70; Kind: ckText),
    (Pane: ppSubRegions; Field: 'RegionName'; CaptionID: 10538; Caption: 'Region'; Width: 170; Kind: ckText),
    (Pane: ppSubRegions; Field: 'SubRegionName'; CaptionID: 10539; Caption: 'Sub Region'; Width: 170; Kind: ckText),
    (Pane: ppSubRegions; Field: 'Time'; CaptionID: 11927; Caption: 'Time'; Width: 70; Kind: ckTime),
    (Pane: ppSubRegions; Field: 'Order'; CaptionID: 18967; Caption: 'Order'; Width: 60; Kind: ckInteger),
    (Pane: ppSubRegions; Field: 'PickUpsID'; CaptionID: 10832; Caption: 'Record Id'; Width: 70; Kind: ckText),
    (Pane: ppHotels; Field: 'HotelName'; CaptionID: 10740; Caption: 'Hotel'; Width: 220; Kind: ckText),
    (Pane: ppHotels; Field: 'SubRegionName'; CaptionID: 10539; Caption: 'Sub Region'; Width: 120; Kind: ckText),
    (Pane: ppHotels; Field: 'Time'; CaptionID: 11927; Caption: 'Time'; Width: 70; Kind: ckTime),
    (Pane: ppHotels; Field: 'Order'; CaptionID: 18967; Caption: 'Order'; Width: 60; Kind: ckInteger),
    (Pane: ppHotels; Field: 'PickUpsID'; CaptionID: 10832; Caption: 'Record Id'; Width: 70; Kind: ckText));
  C_FIELD_ITEMS        = 'items';
  C_FIELD_LANGUAGE     = 'Language';
  C_FIELD_VIEW         = 'View';
  C_FIELD_TYPES        = 'Types';
  C_FIELD_EXCURSION    = 'ExcursionID';
  C_FIELD_SUBREGION    = 'SubRegionID';
  C_FIELD_REGION       = 'RegionID';
  C_FIELD_HOTEL        = 'HotelID';
  C_FIELD_SOURCE       = 'SourceID';
    // Seçim listeleri (TfrmEntityPicker): tur kartları (10402), bölge 1114, alt bölge 1115, alt bölgenin otelleri.
  C_ENTITY_EXCURSIONS  = 'excursions';
  C_ENTITY_GEOGRAPHICS = 'geographics';
  C_ENTITY_HOTELS      = 'hotels';
  C_EXCURSION_TOUR     = 10402;
  C_GEO_REGION         = 1114;
  C_GEO_SUBREGION      = 1115;
  C_NEW_RECORD         = 0;
  C_NO_ID              = 0;
  C_NO_ENTRY           = -1;
  C_NO_CELL            = -1;
  C_FIXED_ROWS         = 1;
  C_CAP_COPY           = 23110;   // Copy
  C_CAP_ADD_REGION     = 10223;   // Add Region
  C_CAP_ADD_SUBREGION  = 23134;   // Add Sub Region
  C_CAP_ADD_HOTEL      = 10224;   // Add Hotel
  C_CAP_LOADING        = 23713;   // Loading... (035)
  C_CAP_INVALID_NUMBER = 23724;   // Enter a whole number (0 or more). (064)
  C_CAP_SAVED          = 23727;   // Saved. (064)
  C_CAP_INVALID_CLOCK  = 23728;   // Enter the time as HH:MM. (065)
  C_MESSAGE_CONFIRM_DELETE = 20882;   // silme onayı (fBaseEdit ile aynı)
  C_CONFIRM_FOCUS_NO   = 2;
  C_ACTION_CREATE      = 0;
  C_ACTION_UPDATE      = 1;
  C_ACTION_DELETE      = 2;
  C_BASE_PPI           = 96;
  C_TEXT_MARGIN        = 6;
  C_TOURS_SHARE        = 26;   // soldaki tur tablosunun genişliği (%)
  C_HOTELS_SHARE       = 34;   // sağdaki otel tablosunun genişliği (%)
  C_PERCENT            = 100;
  C_MAX_HOUR           = 23;
  C_MAX_MINUTE         = 59;
  C_TIME_SEPARATOR     = ':';

// Saat metni 'SS:DD' (ya da 'S:DD') ise 'SS:DD' biçiminde döner; değilse False.
function NormalizeTime(const AText: string; out ATime: string): Boolean;
var
  LHour: Integer;
  LMinute: Integer;
  LParts: TArray<string>;
begin
  ATime  := '';
  LParts := AText.Split([C_TIME_SEPARATOR]);
  Result := (Length(LParts) = 2) and (Length(LParts[1]) = 2) and TryStrToInt(LParts[0], LHour) and
    TryStrToInt(LParts[1], LMinute) and (LHour >= 0) and (LHour <= C_MAX_HOUR) and (LMinute >= 0) and
    (LMinute <= C_MAX_MINUTE);
  if Result then
    ATime := Format('%.2d:%.2d', [LHour, LMinute]);
end;

{ TfrmPickUpTimes }

class constructor TfrmPickUpTimes.CreateLive;
begin
  FLive := TList<TfrmPickUpTimes>.Create;
end;

class destructor TfrmPickUpTimes.DestroyLive;
begin
  FreeAndNil(FLive);
end;

class function TfrmPickUpTimes.IsLive(AForm: TfrmPickUpTimes): Boolean;
begin
  Result := (FLive <> nil) and FLive.Contains(AForm);
end;

procedure TfrmPickUpTimes.AfterConstruction;
begin
  inherited;
  if FLive <> nil then
    FLive.Add(Self);
end;

// Kapanış: tablolar yok edilirken düzenleyici kapanır ve OnSetEditText / OnExit gelir; bu sırada kayıt isteği
// başlatılmasın diye olaylar önce ayrılır (TfrmTourDetails ile aynı).
destructor TfrmPickUpTimes.Destroy;
var
  LKind: TPickUpPaneKind;
begin
  if FLive <> nil then
    FLive.Remove(Self);
  for LKind := Low(TPickUpPaneKind) to High(TPickUpPaneKind) do
  begin
    // DFM okunamadan çıkılmışsa kontroller nil olabilir.
    if GridOf(LKind) <> nil then
    begin
      GridOf(LKind).OnExit        := nil;
      GridOf(LKind).OnSelectCell  := nil;
      GridOf(LKind).OnSetEditText := nil;
      GridOf(LKind).OnGetEditText := nil;
      GridOf(LKind).OnDrawCell    := nil;
    end;
  end;
  OnResize := nil;
  inherited;
end;

class function TfrmPickUpTimes.Supports(const AEntity: string): Boolean;
begin
  Result := SameText(AEntity, C_ENTITY_PICKUPS);
end;

class function TfrmPickUpTimes.CreateEmbedded(AParent: TWinControl; AFormID: Integer;
  const ATitle: string): TfrmPickUpTimes;
begin
  Result := TfrmPickUpTimes.Create(AParent);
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

function TfrmPickUpTimes.Busy: Boolean;
begin
  Result := FPending > 0;
end;

procedure TfrmPickUpTimes.Setup(AFormID: Integer; const ATitle: string);
var
  LIndex: Integer;
  LKind: TPickUpPaneKind;
begin
  // Tag = FormID: başlık ve yetki bu numaradan gelir.
  Tag      := AFormID;
  FEditCol := C_NO_CELL;
  FEditRow := C_NO_CELL;
  for LIndex := Low(C_COLUMNS) to High(C_COLUMNS) do
    FColumns[C_COLUMNS[LIndex].Pane] := FColumns[C_COLUMNS[LIndex].Pane] + [LIndex];
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlSubRegionTools, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlHotelTools, C_NAV_COLOR_CONTENT);
  lblTitle.Caption   := ATitle;
  lblInfo.Font.Color := C_NAV_COLOR_SUBTLE;
  for LKind := Low(TPickUpPaneKind) to High(TPickUpPaneKind) do
    FillGrid(LKind);
  FormResize(Self);
  LoadPane(ppTours, C_NO_ID);
end;

function TfrmPickUpTimes.GridOf(AKind: TPickUpPaneKind): TStringGrid;
begin
  case AKind of
    ppTours:      Result := grdTours;
    ppSubRegions: Result := grdSubRegions;
  else
    Result := grdHotels;
  end;
end;

function TfrmPickUpTimes.PaneOf(AGrid: TObject): TPickUpPaneKind;
var
  LKind: TPickUpPaneKind;
begin
  Result := ppTours;
  for LKind := Low(TPickUpPaneKind) to High(TPickUpPaneKind) do
  begin
    if GridOf(LKind) = AGrid then
      Result := LKind;
  end;
end;

// Üst / alt tablo zinciri: turlar > alt bölgeler > oteller.
function TfrmPickUpTimes.HasChild(AKind: TPickUpPaneKind; out AChild: TPickUpPaneKind): Boolean;
begin
  AChild := AKind;
  Result := AKind < High(TPickUpPaneKind);
  if Result then
    AChild := Succ(AKind);
end;

// Grid satırının kayıt sırası; boş ya da başlık satırında C_NO_ENTRY.
function TfrmPickUpTimes.RowIndex(AKind: TPickUpPaneKind; AGridRow: Integer): Integer;
begin
  Result := C_NO_ENTRY;
  if (AGridRow >= C_FIXED_ROWS) and (AGridRow - C_FIXED_ROWS <= High(FPanes[AKind].IDs)) then
    Result := AGridRow - C_FIXED_ROWS;
end;

// Kayıt eklemek, değiştirmek ya da silmek için yetki (C_ACTION_...).
function TfrmPickUpTimes.CanChange(AAction: Integer): Boolean;
begin
  case AAction of
    C_ACTION_CREATE: Result := TUserGrants.Can(Integer(Tag), gaCreate);
    C_ACTION_DELETE: Result := TUserGrants.Can(Integer(Tag), gaDelete);
  else
    Result := TUserGrants.Can(Integer(Tag), gaUpdate);
  end;
end;

procedure TfrmPickUpTimes.FormResize(Sender: TObject);
begin
  // DFM okunurken (kontroller henüz yokken) gelebilir.
  if (pnlLeft = nil) or (pnlRight = nil) then
    Exit;
  // Solda turlar, ortada alt bölgeler, sağda oteller.
  pnlLeft.Width  := MulDiv(ClientWidth, C_TOURS_SHARE, C_PERCENT);
  pnlRight.Width := MulDiv(ClientWidth, C_HOTELS_SHARE, C_PERCENT);
end;

procedure TfrmPickUpTimes.UpdateButtons;
var
  LCreate: Boolean;
  LIdle: Boolean;
begin
  LIdle   := not Busy;
  LCreate := LIdle and (FExcursionID > 0) and CanChange(C_ACTION_CREATE);
  btnRefresh.Enabled         := LIdle;
  btnCopy.Enabled            := LCreate;
  btnRegionAdd.Enabled       := LCreate;
  btnSubRegionAdd.Enabled    := LCreate;
  btnHotelAdd.Enabled        := LCreate and (FSubRegionID > 0);
  btnSubRegionDelete.Enabled := LIdle and (RowIndex(ppSubRegions, grdSubRegions.Row) >= 0) and
    CanChange(C_ACTION_DELETE);
  btnHotelDelete.Enabled     := LIdle and (RowIndex(ppHotels, grdHotels.Row) >= 0) and CanChange(C_ACTION_DELETE);
end;

procedure TfrmPickUpTimes.SetPending(ADelta: Integer);
var
  LKind: TPickUpPaneKind;
begin
  FPending := Max(0, FPending + ADelta);
  for LKind := Low(TPickUpPaneKind) to High(TPickUpPaneKind) do
    ApplyEditing(LKind, GridOf(LKind).Col, GridOf(LKind).Row);
  UpdateButtons;
end;

// Yalnızca alt bölge / otel satırlarının saat ve sıra sütunları, yetki varsa ve sunucu beklenmiyorsa düzenlenir.
procedure TfrmPickUpTimes.ApplyEditing(AKind: TPickUpPaneKind; ACol: Integer; ARow: Integer);
var
  LEditable: Boolean;
begin
  LEditable := not Busy and (RowIndex(AKind, ARow) >= 0) and (ACol >= 0) and (ACol <= High(FColumns[AKind])) and
    (C_COLUMNS[FColumns[AKind][ACol]].Kind <> ckText) and CanChange(C_ACTION_UPDATE);
  if LEditable then
    GridOf(AKind).Options := GridOf(AKind).Options + [goEditing]
  else
    GridOf(AKind).Options := GridOf(AKind).Options - [goEditing];
end;

// İş arka planda yapılır; sonuç (metin, hata) ana thread'de ADone'a verilir.
procedure TfrmPickUpTimes.RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
var
  LSelf: TfrmPickUpTimes;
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

// Süzgeç: dil, görünüm, tür ve üst tablolardaki seçim (Sql\066 GetPickUpTimesList).
function TfrmPickUpTimes.FilterJson(AKind: TPickUpPaneKind): string;
var
  LFilter: TJSONObject;
begin
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair(C_FIELD_LANGUAGE, TLocalizer.Language);
    LFilter.AddPair(C_FIELD_VIEW, TJSONNumber.Create(C_PANES[AKind].View));
    if AKind <> ppTours then
    begin
      LFilter.AddPair(C_FIELD_TYPES, TJSONNumber.Create(C_PANES[AKind].Types));
      LFilter.AddPair(C_FIELD_EXCURSION, TJSONNumber.Create(FExcursionID));
    end;
    if AKind = ppHotels then
      LFilter.AddPair(C_FIELD_SUBREGION, TJSONNumber.Create(FSubRegionID));
    Result := LFilter.ToJSON;
  finally
    LFilter.Free;
  end;
end;

// Tablo ve (varsa) alt tabloları boşaltılır.
procedure TfrmPickUpTimes.ClearPane(AKind: TPickUpPaneKind);
var
  LChild: TPickUpPaneKind;
begin
  if FEditPane = AKind then
  begin
    FEditCol := C_NO_CELL;
    FEditRow := C_NO_CELL;
  end;
  FPanes[AKind] := Default(TPickUpPaneData);
  case AKind of
    ppTours:      FExcursionID := C_NO_ID;
    ppSubRegions: FSubRegionID := C_NO_ID;
  end;
  FillGrid(AKind);
  if HasChild(AKind, LChild) then
    ClearPane(LChild);
  UpdateButtons;
end;

procedure TfrmPickUpTimes.LoadPane(AKind: TPickUpPaneKind; ASelectID: Integer);
var
  LClient: THVApiClient;
  LFilterJson: string;
  LKind: TPickUpPaneKind;
  LSelf: TfrmPickUpTimes;
  LSelectID: Integer;
begin
  CommitEdit;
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
      Result := LClient.EntityList(C_ENTITY_PICKUPS, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.PaneLoaded(LKind, AJson, AError, LSelectID);
    end);
end;

// Okunan satırlar tabloya yazılır; ASelectID numaralı kayıt (yoksa ilk satır) seçilir ve alt tablo okunur.
procedure TfrmPickUpTimes.PaneLoaded(AKind: TPickUpPaneKind; const AJson: string; const AError: string;
  ASelectID: Integer);
var
  LChild: TPickUpPaneKind;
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
  if HasChild(AKind, LChild) then
    LoadChildren(AKind, LEntry);
  UpdateButtons;
end;

// AKind tablosunda AEntry satırı seçildi: alt tablo bu satıra göre okunur (satır yoksa boşaltılır).
procedure TfrmPickUpTimes.LoadChildren(AKind: TPickUpPaneKind; AEntry: Integer);
var
  LChild: TPickUpPaneKind;
  LKey: Integer;
begin
  if not HasChild(AKind, LChild) then
    Exit;
  LKey := C_NO_ID;
  if AEntry <> C_NO_ENTRY then
    LKey := FPanes[AKind].Keys[AEntry];
  if AKind = ppTours then
    FExcursionID := LKey
  else
    FSubRegionID := LKey;
  if LKey = C_NO_ID then
    ClearPane(LChild)
  else
    LoadPane(LChild, C_NO_ID);
end;

procedure TfrmPickUpTimes.ReadPane(AKind: TPickUpPaneKind; const AJson: string);
var
  LCol: Integer;
  LEntry: Integer;
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LRoot: TJSONValue;
begin
  FPanes[AKind] := Default(TPickUpPaneData);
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
          FPanes[AKind].IDs  := FPanes[AKind].IDs + [TJsonHelper.Int(LItem, C_PANES[AKind].IDField)];
          FPanes[AKind].Keys := FPanes[AKind].Keys + [TJsonHelper.Int(LItem, C_PANES[AKind].KeyField)];
          SetLength(FPanes[AKind].Cells, LEntry + 1);
          SetLength(FPanes[AKind].Cells[LEntry], Length(FColumns[AKind]));
          for LCol := 0 to High(FColumns[AKind]) do
            FPanes[AKind].Cells[LEntry][LCol] := TJsonHelper.Str(LItem, C_COLUMNS[FColumns[AKind][LCol]].Field);
        end;
      end;
    end;
  finally
    LRoot.Free;
  end;
end;

// Satır / sütun sayısı değişirken grid seçimi kendiliğinden kayabilir: bu seçim alt tabloyu okutmaz.
procedure TfrmPickUpTimes.FillGrid(AKind: TPickUpPaneKind);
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

// Düzenlenen hücre kaydedilir (metin değiştiyse). Başka hücre seçilince, tablodan çıkınca ve tablo yeniden
// okunmadan önce çağrılır.
procedure TfrmPickUpTimes.CommitEdit;
var
  LCol: Integer;
  LEntry: Integer;
  LKind: TPickUpPaneKind;
  LText: string;
begin
  if (FEditCol = C_NO_CELL) or (FEditRow = C_NO_CELL) or (csDestroying in ComponentState) then
    Exit;
  LKind    := FEditPane;
  LEntry   := RowIndex(LKind, FEditRow);
  LCol     := FEditCol;
  LText    := Trim(FEditText);
  FEditCol := C_NO_CELL;
  FEditRow := C_NO_CELL;
  if (LEntry <> C_NO_ENTRY) and (LCol <= High(FColumns[LKind])) and
    (LText <> FPanes[LKind].Cells[LEntry][LCol]) then
    SaveCell(LKind, LEntry, LCol, LText)
  else
    GridOf(LKind).Invalidate;
end;

// Yalnızca değişen alan gönderilir (UPDATE gönderilmeyen alanları korur; Sql\066). Değer geçersizse ya da
// kaydedilemezse hücre eski değeriyle kalır ve hata başlıkta gösterilir.
procedure TfrmPickUpTimes.SaveCell(AKind: TPickUpPaneKind; AEntry: Integer; ACol: Integer; const AText: string);
var
  LClient: THVApiClient;
  LCol: Integer;
  LColumn: TPaneColumn;
  LData: TJSONObject;
  LDataJson: string;
  LEntry: Integer;
  LID: Integer;
  LInteger: Integer;
  LKind: TPickUpPaneKind;
  LSelf: TfrmPickUpTimes;
  LShown: string;
  LTime: string;
  LValid: Boolean;
begin
  LColumn := C_COLUMNS[FColumns[AKind][ACol]];
  LData   := TJSONObject.Create;
  try
    case LColumn.Kind of
      ckInteger:
        begin
          LValid := TryStrToInt(AText, LInteger) and (LInteger >= 0);
          if LValid then
          begin
            LShown := IntToStr(LInteger);
            LData.AddPair(LColumn.Field, TJSONNumber.Create(LInteger));
          end
          else
            lblInfo.Caption := TLocalizer.Caption(C_CAP_INVALID_NUMBER, 'Enter a whole number (0 or more).');
        end;
      ckTime:
        begin
          LValid := NormalizeTime(AText, LTime);
          LShown := LTime;
          if LValid then
            LData.AddPair(LColumn.Field, LTime)
          else
            lblInfo.Caption := TLocalizer.Caption(C_CAP_INVALID_CLOCK, 'Enter the time as HH:MM.');
        end;
    else
      LValid := False;
    end;
    LDataJson := LData.ToJSON;
  finally
    LData.Free;
  end;
  GridOf(AKind).Invalidate;
  if not LValid then
    Exit;
  LClient := TAppContext.Client;
  LID     := FPanes[AKind].IDs[AEntry];
  LKind   := AKind;
  LEntry  := AEntry;
  LCol    := ACol;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(C_ENTITY_PICKUPS, LID, LDataJson));
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.lblInfo.Caption := AError
      else
      begin
        // Tablo bu arada yeniden okunduysa satır başka kayıt olabilir.
        if (LEntry <= High(LSelf.FPanes[LKind].IDs)) and (LSelf.FPanes[LKind].IDs[LEntry] = LID) then
          LSelf.FPanes[LKind].Cells[LEntry][LCol] := LShown;
        LSelf.lblInfo.Caption := TLocalizer.Caption(C_CAP_SAVED, 'Saved.');
      end;
      LSelf.GridOf(LKind).Invalidate;
    end);
end;

// Seçim listesinden seçilen kayıt seçili tura (otelde seçili alt bölgeye) eklenir; tablo yeniden okunur.
// Kopyala ve Bölge Ekle birden çok satır yazar (sunucu set-based ekler, olanları atlar).
procedure TfrmPickUpTimes.AddRows(AKind: TPickUpAddKind);
var
  LClient: THVApiClient;
  LData: TJSONObject;
  LDataJson: string;
  LLookup: TEntityLookup;
  LPane: TPickUpPaneKind;
  LPickedID: Integer;
  LSelf: TfrmPickUpTimes;
  LTitle: string;
begin
  CommitEdit;
  if Busy or (FExcursionID = C_NO_ID) or not CanChange(C_ACTION_CREATE) then
    Exit;
  if (AKind = paHotel) and (FSubRegionID = C_NO_ID) then
    Exit;
  LLookup := Default(TEntityLookup);
  LLookup.Entity := C_ENTITY_PICKUPS;
  case AKind of
    paCopy:
      begin
        LLookup.Field        := C_FIELD_SOURCE;
        LLookup.TargetEntity := C_ENTITY_EXCURSIONS;
        LLookup.TargetType   := C_EXCURSION_TOUR;
        LTitle := TLocalizer.Caption(C_CAP_COPY, 'Copy');
      end;
    paRegion:
      begin
        LLookup.Field        := C_FIELD_REGION;
        LLookup.TargetEntity := C_ENTITY_GEOGRAPHICS;
        LLookup.TargetType   := C_GEO_REGION;
        LTitle := TLocalizer.Caption(C_CAP_ADD_REGION, 'Add Region');
      end;
    paSubRegion:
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
      LLookup.FilterField  := C_FIELD_SUBREGION;
      LLookup.FilterValue  := FSubRegionID;
      LTitle := TLocalizer.Caption(C_CAP_ADD_HOTEL, 'Add Hotel');
    end;
  end;
  LPickedID := C_NO_ID;
  if not TfrmEntityPicker.Execute(LLookup, LTitle, LPickedID) or (LPickedID = C_NO_ID) then
    Exit;
  LData := TJSONObject.Create;
  try
    LData.AddPair(C_FIELD_EXCURSION, TJSONNumber.Create(FExcursionID));
    case AKind of
      paCopy:
        begin
          LData.AddPair(C_FIELD_TYPES, TJSONNumber.Create(C_TYPE_SUBREGION));
          LData.AddPair(C_FIELD_SOURCE, TJSONNumber.Create(LPickedID));
        end;
      paRegion:
        begin
          LData.AddPair(C_FIELD_TYPES, TJSONNumber.Create(C_TYPE_SUBREGION));
          LData.AddPair(C_FIELD_REGION, TJSONNumber.Create(LPickedID));
        end;
      paSubRegion:
        begin
          LData.AddPair(C_FIELD_TYPES, TJSONNumber.Create(C_TYPE_SUBREGION));
          LData.AddPair(C_FIELD_SUBREGION, TJSONNumber.Create(LPickedID));
        end;
    else
      begin
        LData.AddPair(C_FIELD_TYPES, TJSONNumber.Create(C_TYPE_HOTEL));
        LData.AddPair(C_FIELD_SUBREGION, TJSONNumber.Create(FSubRegionID));
        LData.AddPair(C_FIELD_HOTEL, TJSONNumber.Create(LPickedID));
      end;
    end;
    LDataJson := LData.ToJSON;
  finally
    LData.Free;
  end;
  if AKind = paHotel then
    LPane := ppHotels
  else
    LPane := ppSubRegions;
  LClient := TAppContext.Client;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(C_ENTITY_PICKUPS, C_NEW_RECORD, LDataJson));
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.lblInfo.Caption := AError
      else
        LSelf.LoadPane(LPane, StrToIntDef(AResult, C_NO_ID));
    end);
end;

// Seçili alt bölge ya da otel satırı silinir (onay sorulur). Alt bölge silinince sunucu otellerini de siler.
procedure TfrmPickUpTimes.DeleteRow(AKind: TPickUpPaneKind);
var
  LClient: THVApiClient;
  LEntry: Integer;
  LID: Integer;
  LKind: TPickUpPaneKind;
  LSelf: TfrmPickUpTimes;
begin
  CommitEdit;
  LEntry := RowIndex(AKind, GridOf(AKind).Row);
  if Busy or (AKind = ppTours) or (LEntry = C_NO_ENTRY) or not CanChange(C_ACTION_DELETE) then
    Exit;
  if not TfrmMessage.Confirm(C_MESSAGE_CONFIRM_DELETE, C_CONFIRM_FOCUS_NO,
    TLocalizer.Message(C_MESSAGE_CONFIRM_DELETE, 'Delete this record?')) then
    Exit;
  LClient := TAppContext.Client;
  LID     := FPanes[AKind].IDs[LEntry];
  LKind   := AKind;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      LClient.EntityDelete(C_ENTITY_PICKUPS, LID);
      Result := '';
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.lblInfo.Caption := AError
      else
        LSelf.LoadPane(LKind, C_NO_ID);
    end);
end;

procedure TfrmPickUpTimes.btnRefreshClick(Sender: TObject);
begin
  if Busy then
    Exit;
  LoadPane(ppTours, FExcursionID);
end;

procedure TfrmPickUpTimes.btnAddClick(Sender: TObject);
begin
  if Sender = btnCopy then
    AddRows(paCopy)
  else if Sender = btnRegionAdd then
    AddRows(paRegion)
  else if Sender = btnSubRegionAdd then
    AddRows(paSubRegion)
  else if Sender = btnHotelAdd then
    AddRows(paHotel);
end;

procedure TfrmPickUpTimes.btnDeleteClick(Sender: TObject);
begin
  if Sender = btnSubRegionDelete then
    DeleteRow(ppSubRegions)
  else if Sender = btnHotelDelete then
    DeleteRow(ppHotels);
end;

// Satır değişince alt tablo yeniden okunur; sunucu beklenirken satır değiştirilemez.
procedure TfrmPickUpTimes.grdSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
var
  LChild: TPickUpPaneKind;
  LGrid: TStringGrid;
  LKind: TPickUpPaneKind;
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
  if (LKind <> FEditPane) or (ACol <> FEditCol) or (ARow <> FEditRow) then
    CommitEdit;
  if LRowChanged and not FSelecting and HasChild(LKind, LChild) then
    LoadChildren(LKind, RowIndex(LKind, ARow));
  ApplyEditing(LKind, ACol, ARow);
  LGrid.Invalidate;
  UpdateButtons;
end;

procedure TfrmPickUpTimes.grdGetEditText(Sender: TObject; ACol, ARow: LongInt; var Value: string);
var
  LEntry: Integer;
  LKind: TPickUpPaneKind;
begin
  LKind  := PaneOf(Sender);
  LEntry := RowIndex(LKind, ARow);
  Value  := '';
  if (LKind = FEditPane) and (ACol = FEditCol) and (ARow = FEditRow) then
    Value := FEditText
  else if (LEntry <> C_NO_ENTRY) and (ACol >= 0) and (ACol <= High(FColumns[LKind])) then
    Value := FPanes[LKind].Cells[LEntry][ACol];
end;

procedure TfrmPickUpTimes.grdSetEditText(Sender: TObject; ACol, ARow: LongInt; const Value: string);
begin
  FEditPane := PaneOf(Sender);
  FEditCol  := ACol;
  FEditRow  := ARow;
  FEditText := Value;
end;

procedure TfrmPickUpTimes.grdExit(Sender: TObject);
begin
  CommitEdit;
end;

procedure TfrmPickUpTimes.grdDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
var
  LAlign: Cardinal;
  LColumn: TPaneColumn;
  LEntry: Integer;
  LGrid: TStringGrid;
  LKind: TPickUpPaneKind;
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
    // Kaydedilmeyi bekleyen metin, kayıttaki değerin yerine gösterilir.
    if (LKind = FEditPane) and (ACol = FEditCol) and (ARow = FEditRow) then
      LText := FEditText
    else
      LText := FPanes[LKind].Cells[LEntry][ACol];
  end;
  LAlign := DT_LEFT;
  if (ARow >= C_FIXED_ROWS) and (LColumn.Kind <> ckText) then
    LAlign := DT_RIGHT;
  LTextRect := ARect;
  InflateRect(LTextRect, -MulDiv(C_TEXT_MARGIN, CurrentPPI, C_BASE_PPI), 0);
  DrawText(LGrid.Canvas.Handle, PChar(LText), Length(LText), LTextRect,
    DT_SINGLELINE or DT_VCENTER or LAlign or DT_END_ELLIPSIS or DT_NOPREFIX);
end;

end.
