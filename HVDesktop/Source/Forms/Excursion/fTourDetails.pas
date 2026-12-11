unit fTourDetails;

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
  /// Ekranın dört tablosu: solda turlar, ortada seçili turun hizmetleri (ExcursionDetails), sağ üstte hizmet
  /// kategorileri, sağ altta seçili kategorinin hizmet kartları.
  TTourPaneKind = (tpTours, tpServices, tpCategories, tpCandidates);

  /// Bir tablonun sunucudan okunan satırları. Cells[satır][sütun] tabloda görünen metindir.
  TTourPaneData = record
    /// Kayıt numarası (tur, hizmet satırı, kategori ya da hizmet kartı).
    IDs: TArray<Integer>;
    /// Alt tabloyu süzen numara: turda ExcursionID, kategoride CategoryID.
    Keys: TArray<Integer>;
    Cells: TArray<TArray<string>>;
  end;

  /// Tur Detayları (10204; Sql\065): eski ekranın düzeni (ekran görüntüsü 06.12.2026). Tur seçilince hizmetleri,
  /// kategori seçilince o kategorinin hizmet kartları okunur. Sıra, sayı, gün ve varış saati hücrede değiştirilir;
  /// hücreden çıkınca yalnızca o alan kaydedilir (UPDATE gönderilmeyen alanları korur). "Seçileni Ekle" sağ alttaki
  /// hizmeti seçili tura ekler (sunucu sırayı turdaki en büyük sıra + 1 yazar), "Seçileni sil" seçili hizmet satırını
  /// siler. Tag = FormID.
  TfrmTourDetails = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    btnRefresh: TButton;
    pnlLeft: TPanel;
    grdTours: TStringGrid;
    pnlRight: TPanel;
    pnlCategories: TPanel;
    grdCategories: TStringGrid;
    pnlCandidates: TPanel;
    pnlCandidateTools: TPanel;
    btnServiceAdd: TButton;
    grdCandidates: TStringGrid;
    pnlCenter: TPanel;
    pnlServiceTools: TPanel;
    btnServiceDelete: TButton;
    grdServices: TStringGrid;
    procedure FormResize(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnServiceAddClick(Sender: TObject);
    procedure btnServiceDeleteClick(Sender: TObject);
    procedure grdCandidatesDblClick(Sender: TObject);
    procedure grdDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure grdExit(Sender: TObject);
    procedure grdGetEditText(Sender: TObject; ACol, ARow: LongInt; var Value: string);
    procedure grdSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
    procedure grdSetEditText(Sender: TObject; ACol, ARow: LongInt; const Value: string);
  strict private
    /// Sunucudan yanıtı beklenen istek sayısı.
    FPending: Integer;
    FPanes: array[TTourPaneKind] of TTourPaneData;
    /// Tabloların sütunları: C_COLUMNS içindeki sıralar.
    FColumns: array[TTourPaneKind] of TArray<Integer>;
    /// Alt tabloları süzen seçimler (0 = seçim yok).
    FExcursionID: Integer;
    FCategoryID: Integer;
    /// Düzenlenmekte olan hücre: tablo, grid koordinatı (-1 = yok) ve yazılan metin.
    FEditPane: TTourPaneKind;
    FEditCol: Integer;
    FEditRow: Integer;
    FEditText: string;
    /// Programın yaptığı satır seçimi alt tabloyu yeniden okutmaz.
    FSelecting: Boolean;
    procedure AddService;
    procedure ApplyEditing(AKind: TTourPaneKind; ACol: Integer; ARow: Integer);
    function CanChange(AAction: Integer): Boolean;
    procedure ClearPane(AKind: TTourPaneKind);
    procedure CommitEdit;
    procedure DeleteService;
    procedure FillGrid(AKind: TTourPaneKind);
    function FilterJson(AKind: TTourPaneKind): string;
    function GridOf(AKind: TTourPaneKind): TStringGrid;
    function HasChild(AKind: TTourPaneKind; out AChild: TTourPaneKind): Boolean;
    procedure LoadChildren(AKind: TTourPaneKind; AEntry: Integer);
    procedure LoadPane(AKind: TTourPaneKind; ASelectID: Integer);
    function PaneOf(AGrid: TObject): TTourPaneKind;
    procedure PaneLoaded(AKind: TTourPaneKind; const AJson: string; const AError: string; ASelectID: Integer);
    procedure ReadPane(AKind: TTourPaneKind; const AJson: string);
    function RowIndex(AKind: TTourPaneKind; AGridRow: Integer): Integer;
    procedure RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
    procedure SaveCell(AKind: TTourPaneKind; AEntry: Integer; ACol: Integer; const AText: string);
    procedure SetPending(ADelta: Integer);
    procedure Setup(AFormID: Integer; const ATitle: string);
    procedure UpdateButtons;
  strict private
    // Açık formlar: arka plandaki isteğin sonucu, form bu arada serbest kaldıysa uygulanmaz.
    class var FLive: TList<TfrmTourDetails>;
    class constructor CreateLive;
    class destructor DestroyLive;
    class function IsLive(AForm: TfrmTourDetails): Boolean; static;
  public
    /// Sayfa bu ekranda açılıyor mu: excursiondetails tablosunun sayfası (10204).
    class function Supports(const AEntity: string): Boolean; static;
    /// Ekranı AParent içine gömülü açar. Dönen formun sahibi AParent'tır; çağıran, Busy True iken formu serbest
    /// bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; AFormID: Integer; const ATitle: string): TfrmTourDetails; static;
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
  uJsonHelper,
  uLocalizer,
  uNavPane,
  uUserGrants,
  fMessage;

type
  TCellKind = (ckText, ckInteger, ckTime);

  /// Tablonun liste görünümü (@View), kayıt numarası ve alt tabloyu süzen alanı.
  TPaneInfo = record
    View: Integer;
    IDField: string;
    KeyField: string;
  end;

  /// Tablo sütunu: liste yordamının kolonu, başlığı (CaptionID), 96 DPI genişliği ve düzenleme biçimi
  /// (ckText düzenlenmez).
  TPaneColumn = record
    Pane: TTourPaneKind;
    Field: string;
    CaptionID: Integer;
    Caption: string;
    Width: Integer;
    Kind: TCellKind;
  end;

const
  C_ENTITY_DETAILS = 'excursiondetails';
  // GetExcursionDetailsList @View: 0 hizmet satırları, 1 turlar, 2 kategorideki hizmet kartları, 3 kategoriler.
  C_PANES: array[TTourPaneKind] of TPaneInfo = (
    (View: 1; IDField: 'OwnerID'; KeyField: 'ExcursionID'),
    (View: 0; IDField: 'DetailsID'; KeyField: 'ServiceID'),
    (View: 3; IDField: 'CategoryID'; KeyField: 'CategoryID'),
    (View: 2; IDField: 'ServiceID'; KeyField: 'ServiceID'));
  C_COLUMNS: array[0..15] of TPaneColumn = (
    (Pane: tpTours; Field: 'OwnerName'; CaptionID: 12227; Caption: 'Name of Tour'; Width: 230; Kind: ckText),
    (Pane: tpTours; Field: 'OwnerCode'; CaptionID: 10615; Caption: 'Code'; Width: 70; Kind: ckText),
    (Pane: tpTours; Field: 'OwnerID'; CaptionID: 10832; Caption: 'Record Id'; Width: 70; Kind: ckText),
    (Pane: tpServices; Field: 'ServiceName'; CaptionID: 11979; Caption: 'Service'; Width: 230; Kind: ckText),
    (Pane: tpServices; Field: 'Order'; CaptionID: 12239; Caption: 'Order'; Width: 55; Kind: ckInteger),
    (Pane: tpServices; Field: 'Count'; CaptionID: 11958; Caption: 'Count'; Width: 55; Kind: ckInteger),
    (Pane: tpServices; Field: 'Days'; CaptionID: 12118; Caption: 'Day'; Width: 55; Kind: ckInteger),
    (Pane: tpServices; Field: 'Time'; CaptionID: 15031; Caption: 'Arrival Time'; Width: 85; Kind: ckTime),
    (Pane: tpServices; Field: 'DetailsID'; CaptionID: 10832; Caption: 'Record Id'; Width: 70; Kind: ckText),
    (Pane: tpServices; Field: 'CategoryName'; CaptionID: 10910; Caption: 'Category'; Width: 130; Kind: ckText),
    (Pane: tpCategories; Field: 'CategoryName'; CaptionID: 10910; Caption: 'Category'; Width: 170; Kind: ckText),
    (Pane: tpCategories; Field: 'CategoryID'; CaptionID: 10832; Caption: 'Record Id'; Width: 70; Kind: ckText),
    (Pane: tpCategories; Field: 'RecordCount'; CaptionID: 11958; Caption: 'Count'; Width: 60; Kind: ckText),
    (Pane: tpCandidates; Field: 'ServiceName'; CaptionID: 11979; Caption: 'Service'; Width: 230; Kind: ckText),
    (Pane: tpCandidates; Field: 'ServiceCode'; CaptionID: 10615; Caption: 'Code'; Width: 70; Kind: ckText),
    (Pane: tpCandidates; Field: 'ServiceID'; CaptionID: 10832; Caption: 'Record Id'; Width: 70; Kind: ckText));
  C_FIELD_ITEMS        = 'items';
  C_FIELD_LANGUAGE     = 'Language';
  C_FIELD_VIEW         = 'View';
  C_FIELD_EXCURSION    = 'ExcursionID';
  C_FIELD_SERVICE      = 'ServiceID';
  C_FIELD_CATEGORY     = 'CategoryID';
  C_NEW_RECORD         = 0;
  C_NO_ID              = 0;
  C_NO_ENTRY           = -1;
  C_NO_CELL            = -1;
  C_FIXED_ROWS         = 1;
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
  C_SIDE_SHARE         = 28;   // sol (turlar) ve sağ (kategoriler / hizmet kartları) tabloların genişliği (%)
  C_CATEGORY_SHARE     = 22;   // sağ üstteki kategori tablosunun yüksekliği (%)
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

{ TfrmTourDetails }

class constructor TfrmTourDetails.CreateLive;
begin
  FLive := TList<TfrmTourDetails>.Create;
end;

class destructor TfrmTourDetails.DestroyLive;
begin
  FreeAndNil(FLive);
end;

class function TfrmTourDetails.IsLive(AForm: TfrmTourDetails): Boolean;
begin
  Result := (FLive <> nil) and FLive.Contains(AForm);
end;

procedure TfrmTourDetails.AfterConstruction;
begin
  inherited;
  if FLive <> nil then
    FLive.Add(Self);
end;

// Kapanış: tablolar yok edilirken düzenleyici kapanır ve OnSetEditText / OnExit gelir; bu sırada kayıt isteği
// başlatılmasın diye olaylar önce ayrılır (TfrmRegionCombinations ile aynı).
destructor TfrmTourDetails.Destroy;
var
  LKind: TTourPaneKind;
begin
  if FLive <> nil then
    FLive.Remove(Self);
  for LKind := Low(TTourPaneKind) to High(TTourPaneKind) do
  begin
    // DFM okunamadan çıkılmışsa kontroller nil olabilir.
    if GridOf(LKind) <> nil then
    begin
      GridOf(LKind).OnExit        := nil;
      GridOf(LKind).OnSelectCell  := nil;
      GridOf(LKind).OnSetEditText := nil;
      GridOf(LKind).OnGetEditText := nil;
      GridOf(LKind).OnDrawCell    := nil;
      GridOf(LKind).OnDblClick    := nil;
    end;
  end;
  OnResize := nil;
  inherited;
end;

class function TfrmTourDetails.Supports(const AEntity: string): Boolean;
begin
  Result := SameText(AEntity, C_ENTITY_DETAILS);
end;

class function TfrmTourDetails.CreateEmbedded(AParent: TWinControl; AFormID: Integer;
  const ATitle: string): TfrmTourDetails;
begin
  Result := TfrmTourDetails.Create(AParent);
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

function TfrmTourDetails.Busy: Boolean;
begin
  Result := FPending > 0;
end;

procedure TfrmTourDetails.Setup(AFormID: Integer; const ATitle: string);
var
  LIndex: Integer;
  LKind: TTourPaneKind;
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
  TNavPane.ColorPanel(pnlServiceTools, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlCandidateTools, C_NAV_COLOR_CONTENT);
  lblTitle.Caption   := ATitle;
  lblInfo.Font.Color := C_NAV_COLOR_SUBTLE;
  for LKind := Low(TTourPaneKind) to High(TTourPaneKind) do
    FillGrid(LKind);
  FormResize(Self);
  LoadPane(tpTours, C_NO_ID);
  LoadPane(tpCategories, C_NO_ID);
end;

function TfrmTourDetails.GridOf(AKind: TTourPaneKind): TStringGrid;
begin
  case AKind of
    tpTours:      Result := grdTours;
    tpServices:   Result := grdServices;
    tpCategories: Result := grdCategories;
  else
    Result := grdCandidates;
  end;
end;

function TfrmTourDetails.PaneOf(AGrid: TObject): TTourPaneKind;
var
  LKind: TTourPaneKind;
begin
  Result := tpTours;
  for LKind := Low(TTourPaneKind) to High(TTourPaneKind) do
  begin
    if GridOf(LKind) = AGrid then
      Result := LKind;
  end;
end;

// Üst / alt tablo zinciri: turlar > hizmet satırları, kategoriler > hizmet kartları.
function TfrmTourDetails.HasChild(AKind: TTourPaneKind; out AChild: TTourPaneKind): Boolean;
begin
  AChild := AKind;
  Result := AKind in [tpTours, tpCategories];
  if Result then
    AChild := Succ(AKind);
end;

// Grid satırının kayıt sırası; boş ya da başlık satırında C_NO_ENTRY.
function TfrmTourDetails.RowIndex(AKind: TTourPaneKind; AGridRow: Integer): Integer;
begin
  Result := C_NO_ENTRY;
  if (AGridRow >= C_FIXED_ROWS) and (AGridRow - C_FIXED_ROWS <= High(FPanes[AKind].IDs)) then
    Result := AGridRow - C_FIXED_ROWS;
end;

// Kayıt eklemek, değiştirmek ya da silmek için yetki (C_ACTION_...).
function TfrmTourDetails.CanChange(AAction: Integer): Boolean;
begin
  case AAction of
    C_ACTION_CREATE: Result := TUserGrants.Can(Integer(Tag), gaCreate);
    C_ACTION_DELETE: Result := TUserGrants.Can(Integer(Tag), gaDelete);
  else
    Result := TUserGrants.Can(Integer(Tag), gaUpdate);
  end;
end;

procedure TfrmTourDetails.FormResize(Sender: TObject);
begin
  // DFM okunurken (kontroller henüz yokken) gelebilir.
  if (pnlLeft = nil) or (pnlRight = nil) or (pnlCategories = nil) then
    Exit;
  // Solda turlar, ortada hizmet satırları, sağda kategoriler (üstte) ve hizmet kartları.
  pnlLeft.Width        := MulDiv(ClientWidth, C_SIDE_SHARE, C_PERCENT);
  pnlRight.Width       := MulDiv(ClientWidth, C_SIDE_SHARE, C_PERCENT);
  pnlCategories.Height := MulDiv(pnlRight.ClientHeight, C_CATEGORY_SHARE, C_PERCENT);
end;

procedure TfrmTourDetails.UpdateButtons;
var
  LIdle: Boolean;
begin
  LIdle := not Busy;
  btnRefresh.Enabled       := LIdle;
  btnServiceAdd.Enabled    := LIdle and (FExcursionID > 0) and (RowIndex(tpCandidates, grdCandidates.Row) >= 0) and
    CanChange(C_ACTION_CREATE);
  btnServiceDelete.Enabled := LIdle and (RowIndex(tpServices, grdServices.Row) >= 0) and
    CanChange(C_ACTION_DELETE);
end;

procedure TfrmTourDetails.SetPending(ADelta: Integer);
var
  LKind: TTourPaneKind;
begin
  FPending := Max(0, FPending + ADelta);
  for LKind := Low(TTourPaneKind) to High(TTourPaneKind) do
    ApplyEditing(LKind, GridOf(LKind).Col, GridOf(LKind).Row);
  UpdateButtons;
end;

// Yalnızca hizmet satırlarının sayı / saat sütunları, yetki varsa ve sunucu beklenmiyorsa düzenlenir.
procedure TfrmTourDetails.ApplyEditing(AKind: TTourPaneKind; ACol: Integer; ARow: Integer);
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
procedure TfrmTourDetails.RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
var
  LSelf: TfrmTourDetails;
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

// Süzgeç: dil, görünüm ve üst tablodaki seçim (Sql\065 GetExcursionDetailsList).
function TfrmTourDetails.FilterJson(AKind: TTourPaneKind): string;
var
  LFilter: TJSONObject;
begin
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair(C_FIELD_LANGUAGE, TLocalizer.Language);
    LFilter.AddPair(C_FIELD_VIEW, TJSONNumber.Create(C_PANES[AKind].View));
    case AKind of
      tpServices:
        LFilter.AddPair(C_FIELD_EXCURSION, TJSONNumber.Create(FExcursionID));
      tpCandidates:
        LFilter.AddPair(C_FIELD_CATEGORY, TJSONNumber.Create(FCategoryID));
    end;
    Result := LFilter.ToJSON;
  finally
    LFilter.Free;
  end;
end;

// Tablo ve (varsa) alt tablosu boşaltılır.
procedure TfrmTourDetails.ClearPane(AKind: TTourPaneKind);
var
  LChild: TTourPaneKind;
begin
  if FEditPane = AKind then
  begin
    FEditCol := C_NO_CELL;
    FEditRow := C_NO_CELL;
  end;
  FPanes[AKind] := Default(TTourPaneData);
  case AKind of
    tpTours:      FExcursionID := C_NO_ID;
    tpCategories: FCategoryID := C_NO_ID;
  end;
  FillGrid(AKind);
  if HasChild(AKind, LChild) then
    ClearPane(LChild);
  UpdateButtons;
end;

procedure TfrmTourDetails.LoadPane(AKind: TTourPaneKind; ASelectID: Integer);
var
  LClient: THVApiClient;
  LFilterJson: string;
  LKind: TTourPaneKind;
  LSelf: TfrmTourDetails;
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
      Result := LClient.EntityList(C_ENTITY_DETAILS, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.PaneLoaded(LKind, AJson, AError, LSelectID);
    end);
end;

// Okunan satırlar tabloya yazılır; ASelectID numaralı kayıt (yoksa ilk satır) seçilir ve alt tablo okunur.
procedure TfrmTourDetails.PaneLoaded(AKind: TTourPaneKind; const AJson: string; const AError: string;
  ASelectID: Integer);
var
  LChild: TTourPaneKind;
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
procedure TfrmTourDetails.LoadChildren(AKind: TTourPaneKind; AEntry: Integer);
var
  LChild: TTourPaneKind;
  LKey: Integer;
begin
  if not HasChild(AKind, LChild) then
    Exit;
  LKey := C_NO_ID;
  if AEntry <> C_NO_ENTRY then
    LKey := FPanes[AKind].Keys[AEntry];
  if AKind = tpTours then
    FExcursionID := LKey
  else
    FCategoryID := LKey;
  if LKey = C_NO_ID then
    ClearPane(LChild)
  else
    LoadPane(LChild, C_NO_ID);
end;

procedure TfrmTourDetails.ReadPane(AKind: TTourPaneKind; const AJson: string);
var
  LCol: Integer;
  LEntry: Integer;
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LRoot: TJSONValue;
begin
  FPanes[AKind] := Default(TTourPaneData);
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
procedure TfrmTourDetails.FillGrid(AKind: TTourPaneKind);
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
procedure TfrmTourDetails.CommitEdit;
var
  LCol: Integer;
  LEntry: Integer;
  LKind: TTourPaneKind;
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

// Yalnızca değişen alan gönderilir (UPDATE gönderilmeyen alanları korur; Sql\065). Değer geçersizse ya da
// kaydedilemezse hücre eski değeriyle kalır ve hata başlıkta gösterilir.
procedure TfrmTourDetails.SaveCell(AKind: TTourPaneKind; AEntry: Integer; ACol: Integer; const AText: string);
var
  LClient: THVApiClient;
  LCol: Integer;
  LColumn: TPaneColumn;
  LData: TJSONObject;
  LDataJson: string;
  LEntry: Integer;
  LID: Integer;
  LInteger: Integer;
  LKind: TTourPaneKind;
  LSelf: TfrmTourDetails;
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
      Result := IntToStr(LClient.EntitySave(C_ENTITY_DETAILS, LID, LDataJson));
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

// Sağ alttaki seçili hizmet kartı seçili tura eklenir; hizmet satırları yeniden okunur ve yeni satır seçilir.
procedure TfrmTourDetails.AddService;
var
  LClient: THVApiClient;
  LData: TJSONObject;
  LDataJson: string;
  LEntry: Integer;
  LSelf: TfrmTourDetails;
begin
  CommitEdit;
  LEntry := RowIndex(tpCandidates, grdCandidates.Row);
  if Busy or (FExcursionID = C_NO_ID) or (LEntry = C_NO_ENTRY) or not CanChange(C_ACTION_CREATE) then
    Exit;
  LData := TJSONObject.Create;
  try
    LData.AddPair(C_FIELD_EXCURSION, TJSONNumber.Create(FExcursionID));
    LData.AddPair(C_FIELD_SERVICE, TJSONNumber.Create(FPanes[tpCandidates].IDs[LEntry]));
    LDataJson := LData.ToJSON;
  finally
    LData.Free;
  end;
  LClient := TAppContext.Client;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(C_ENTITY_DETAILS, C_NEW_RECORD, LDataJson));
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.lblInfo.Caption := AError
      else
        LSelf.LoadPane(tpServices, StrToIntDef(AResult, C_NO_ID));
    end);
end;

// Seçili hizmet satırı silinir (onay sorulur).
procedure TfrmTourDetails.DeleteService;
var
  LClient: THVApiClient;
  LEntry: Integer;
  LID: Integer;
  LSelf: TfrmTourDetails;
begin
  CommitEdit;
  LEntry := RowIndex(tpServices, grdServices.Row);
  if Busy or (LEntry = C_NO_ENTRY) or not CanChange(C_ACTION_DELETE) then
    Exit;
  if not TfrmMessage.Confirm(C_MESSAGE_CONFIRM_DELETE, C_CONFIRM_FOCUS_NO,
    TLocalizer.Message(C_MESSAGE_CONFIRM_DELETE, 'Delete this record?')) then
    Exit;
  LClient := TAppContext.Client;
  LID     := FPanes[tpServices].IDs[LEntry];
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      LClient.EntityDelete(C_ENTITY_DETAILS, LID);
      Result := '';
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.lblInfo.Caption := AError
      else
        LSelf.LoadPane(tpServices, C_NO_ID);
    end);
end;

procedure TfrmTourDetails.btnRefreshClick(Sender: TObject);
begin
  if Busy then
    Exit;
  LoadPane(tpTours, FExcursionID);
  LoadPane(tpCategories, FCategoryID);
end;

procedure TfrmTourDetails.btnServiceAddClick(Sender: TObject);
begin
  AddService;
end;

procedure TfrmTourDetails.btnServiceDeleteClick(Sender: TObject);
begin
  DeleteService;
end;

procedure TfrmTourDetails.grdCandidatesDblClick(Sender: TObject);
begin
  AddService;
end;

// Satır değişince alt tablo yeniden okunur; sunucu beklenirken satır değiştirilemez.
procedure TfrmTourDetails.grdSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
var
  LChild: TTourPaneKind;
  LGrid: TStringGrid;
  LKind: TTourPaneKind;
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

procedure TfrmTourDetails.grdGetEditText(Sender: TObject; ACol, ARow: LongInt; var Value: string);
var
  LEntry: Integer;
  LKind: TTourPaneKind;
begin
  LKind  := PaneOf(Sender);
  LEntry := RowIndex(LKind, ARow);
  Value  := '';
  if (LKind = FEditPane) and (ACol = FEditCol) and (ARow = FEditRow) then
    Value := FEditText
  else if (LEntry <> C_NO_ENTRY) and (ACol >= 0) and (ACol <= High(FColumns[LKind])) then
    Value := FPanes[LKind].Cells[LEntry][ACol];
end;

procedure TfrmTourDetails.grdSetEditText(Sender: TObject; ACol, ARow: LongInt; const Value: string);
begin
  FEditPane := PaneOf(Sender);
  FEditCol  := ACol;
  FEditRow  := ARow;
  FEditText := Value;
end;

procedure TfrmTourDetails.grdExit(Sender: TObject);
begin
  CommitEdit;
end;

procedure TfrmTourDetails.grdDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
var
  LAlign: Cardinal;
  LColumn: TPaneColumn;
  LEntry: Integer;
  LGrid: TStringGrid;
  LKind: TTourPaneKind;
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
