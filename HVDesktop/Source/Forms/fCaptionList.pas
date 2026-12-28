unit fCaptionList;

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
  Vcl.Grids,
  uStatePanel,
  uViewState;

type
  /// Soldaki listede bir ana grup: [system].[Captions] tablosunda [Order] = 0 olan kayıt.
  TCaptionGroup = record
    CaptionID: Integer;
    /// Tüm kayıtlar satırında -1.
    Group: Integer;
    Lines: Integer;
    IconID: Integer;
    Name: string;
  end;

  /// Sağdaki listede bir kayıt.
  TCaptionRow = record
    CaptionID: Integer;
    Order: Integer;
    IconID: Integer;
    Level: Integer;
    NameEN: string;
    NameUser: string;
    HintEN: string;
    HintUser: string;
  end;

  /// Caption kayıtlarının liste ekranı; System modülünde Library grubunun altına gömülür:
  ///   Captions  CaptionType 1003 (bileşen metinleri, ipuçları, ikonlar)
  ///   Messages  CaptionType 1005 (sistem mesajları)
  /// Solda ana gruplar ([Order] = 0 olan kayıtlar), sağda seçilen grubun kayıtları görünür:
  /// [Group] ve [Lines] değerleri ana grupla aynı olan kayıtlar (ana grubun kendisi dahil), [Order]
  /// sırasıyla. Soldaki ilk satır "(All)" tüm kayıtları getirir.
  /// Kayıtlar sunucudan okunur ("entities/list": captiongroups, captiondetails). Satıra çift
  /// tıklamak ya da Details kaydı TfrmCaptionEdit'te açar; New boş kayıt açar. Bir kayıt değişince
  /// bellekteki caption seti sunucudan yeniden yüklenir.
  /// Formun Tag değeri çalışma anında FormID yapılır (başlık ve New düğmesinin yetkisi).
  TfrmCaptionList = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    pnlTools: TPanel;
    edtSearch: TEdit;
    btnRefresh: TButton;
    btnExport: TButton;
    btnNew: TButton;
    btnDetails: TButton;
    pnlGroups: TPanel;
    lblGroups: TLabel;
    grdGroups: TDrawGrid;
    grdList: TDrawGrid;
    procedure edtSearchChange(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnExportClick(Sender: TObject);
    procedure btnNewClick(Sender: TObject);
    procedure btnDetailsClick(Sender: TObject);
    procedure grdListDblClick(Sender: TObject);
    procedure grdListDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure grdGroupsDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure grdGroupsSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
  strict private
    FBusy: Boolean;
    FCaptionType: Integer;
    FGroups: TArray<TCaptionGroup>;
    /// Soldaki seçili grubun FGroups sırası.
    FGroupIndex: Integer;
    /// Grid satırı kodla değiştirilirken seçim olayı yok sayılır.
    FSelecting: Boolean;
    /// Seçili grubun sunucudan gelen kayıtları ve arama süzgecinden geçenlerin sıraları.
    FRows: TArray<TCaptionRow>;
    FVisible: TArray<Integer>;
    /// Kayıt ızgarasının üstündeki ortak durum paneli (İ11) ve son isteğin hata durumu.
    FStatePanel: TStatePanel;
    FLoadState: TViewState;
    procedure ApplyFilter;
    function CellText(const ARow: TCaptionRow; ACol: Integer): string;
    function ColumnTitle(ACol: Integer): string;
    procedure Changed;
    procedure DetailsLoaded(const AJson: string; const AError: string);
    procedure DrawIcon(ACanvas: TCanvas; const ARect: TRect; AIconID: Integer; ACentered: Boolean);
    procedure DrawCellText(ACanvas: TCanvas; const ARect: TRect; const AText: string; ASelected: Boolean);
    procedure GroupsLoaded(const AJson: string; const AError: string);
    procedure LoadDetails;
    procedure LoadGroups;
    function Matches(const ARow: TCaptionRow; const AFilter: string): Boolean;
    procedure OpenSelected;
    procedure RunList(const AEntity: string; const AFilter: string; const ADone: TProc<string, string>);
    procedure SetBusy(ABusy: Boolean);
    procedure Setup(ACaptionType: Integer; AFormID: Integer; const ATitle: string);
  public
    /// Listeyi AParent içine gömülü açar. ACaptionType: 1003 ya da 1005.
    /// Dönen formun sahibi AParent'tır; çağıran, Busy True iken formu serbest bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; ACaptionType: Integer; AFormID: Integer;
      const ATitle: string): TfrmCaptionList; static;
    /// Sunucudan yanıt bekleniyor.
    property Busy: Boolean read FBusy;
  end;

implementation

{$R *.dfm}

uses
  System.JSON,
  System.Math,
  System.Threading,
  System.Types,
  Vcl.Themes,
  uApiClient,
  uAppContext,
  uClientLog,
  uAppTheme,
  uNavPane,
  uCaptionSync,
  uIconLibrary,
  uJsonHelper,
  uLabelSets,
  uListExport,
  uLiveForms,
  uLocalizer,
  uShortcuts,
  uUserGrants,
  fCaptionEdit;

const
  C_ENTITY_GROUPS  = 'captiongroups';   // sunucu: [system].[GetCaptionGroupList]
  C_ENTITY_DETAILS = 'captiondetails';  // sunucu: [system].[GetCaptionDetailList]
  C_FIELD_ITEMS    = 'items';
  C_ALL            = -1;                // Group / Lines süzgeci yok

  C_BASE_PPI   = 96;
  C_FIXED_ROWS = 1;
  C_ICON_SIZE  = 20;
  C_ICON_SMALL = 16;
  C_ICON_GAP   = 6;
  C_CELL_PAD   = 6;

  C_COL_ICON      = 0;
  C_COL_ID        = 1;
  C_COL_ORDER     = 2;
  C_COL_ICON_ID   = 3;
  C_COL_LEVEL     = 4;
  C_COL_NAME_EN   = 5;
  C_COL_NAME_USER = 6;
  C_COL_HINT_EN   = 7;
  C_COL_HINT_USER = 8;
  C_COL_COUNT     = 9;
  C_COL_TITLES: array[0..C_COL_COUNT - 1] of string = ('Icon', 'CaptionID', 'Order', 'IconID', 'Level',
    'Name', 'Name', 'Hint', 'Hint');
  // Başlıkların caption kayıtları (0 = kayıt yok, İngilizce metin gösterilir): Icon, Id, Order No, Icon no,
  // Level, Name, Name, Hint, Hint. Ad ve ipucu sütunlarında başlığa dil kodu eklenir: "Name (EN)", "Name (TR)";
  // ikinci dil TLocalizer.ListLanguage'dır.
  C_COL_CAPTIONS: array[0..C_COL_COUNT - 1] of Integer = (10835, 12854, 11869, 10618, 10782,
    10587, 10587, 23676, 23676);
  C_TITLE_LANGUAGE_FORMAT = '%s (%s)';
  C_LANGUAGE_EN           = 'EN';
  C_COL_WIDTHS: array[0..C_COL_COUNT - 1] of Integer = (44, 80, 52, 60, 52, 220, 220, 220, 220);

  C_GRP_COL_GROUP = 0;
  C_GRP_COL_LINES = 1;
  C_GRP_COL_NAME  = 2;
  C_GRP_COL_COUNT = 3;
  C_CAP_MAIN_GROUPS = 12119;   // Main Groups / Ana Gruplar (sol listenin üstündeki etiket)
  C_GRP_TITLES: array[0..C_GRP_COL_COUNT - 1] of string = ('Group', 'Lines', 'Main group');
  // Başlıkların caption kayıtları: Group, Line, Main Group.
  C_GRP_CAPTIONS: array[0..C_GRP_COL_COUNT - 1] of Integer = (10031, 12179, 23107);
  C_GRP_WIDTHS: array[0..C_GRP_COL_COUNT - 1] of Integer = (52, 48, 204);

class function TfrmCaptionList.CreateEmbedded(AParent: TWinControl; ACaptionType: Integer; AFormID: Integer;
  const ATitle: string): TfrmCaptionList;
begin
  Result := TfrmCaptionList.Create(AParent);
  try
    Result.BorderStyle := bsNone;
    Result.Parent      := AParent;
    Result.Align       := alClient;
    Result.Setup(ACaptionType, AFormID, ATitle);
    Result.Visible := True;
  except
    Result.Free;
    raise;
  end;
end;

procedure TfrmCaptionList.Setup(ACaptionType: Integer; AFormID: Integer; const ATitle: string);
var
  LCol: Integer;
begin
  FCaptionType := ACaptionType;
  FGroupIndex  := C_ALL;
  // Tag = FormID: başlık ve yetki bu numaradan gelir.
  Tag := AFormID;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.GlyphButton(btnRefresh, C_GLYPH_REFRESH);
  // Ortak kısayollar (İ8): Ctrl+N yeni, Ctrl+F arama, F5 yenile.
  TShortcuts.Bind(Self, scNew, btnNew);
  TShortcuts.Bind(Self, scSearch, edtSearch);
  TShortcuts.Bind(Self, scRefresh, btnRefresh);
  FStatePanel := TStatePanel.CreateOver(grdList, btnRefreshClick);
  // Başlık çağıran tarafından çözülmüş gelir (alt tanımın adı).
  Caption            := ATitle;
  lblTitle.Caption   := ATitle;
  lblInfo.Font.Color := C_COLOR_TEXT_SECONDARY;
  lblGroups.Caption  := TLocalizer.Caption(C_CAP_MAIN_GROUPS, 'Main groups');
  grdList.ColCount   := C_COL_COUNT;
  for LCol := 0 to C_COL_COUNT - 1 do
    grdList.ColWidths[LCol] := MulDiv(C_COL_WIDTHS[LCol], CurrentPPI, C_BASE_PPI);
  grdGroups.ColCount := C_GRP_COL_COUNT;
  for LCol := 0 to C_GRP_COL_COUNT - 1 do
    grdGroups.ColWidths[LCol] := MulDiv(C_GRP_WIDTHS[LCol], CurrentPPI, C_BASE_PPI);
  grdList.DoubleBuffered   := True;
  grdGroups.DoubleBuffered := True;
  // Atanmış ikonların çizilebilmesi için ikon paketi yüklenir; yüklenemezse satırlar ikonsuz görünür.
  try
    TIconLibrary.Load;
  except
    on E: Exception do
      lblInfo.Caption := E.Message;
  end;
  LoadGroups;
end;

procedure TfrmCaptionList.SetBusy(ABusy: Boolean);
begin
  FBusy              := ABusy;
  btnRefresh.Enabled := not ABusy;
  btnExport.Enabled  := not ABusy;
  btnDetails.Enabled := not ABusy;
  btnNew.Enabled     := not ABusy and TUserGrants.Can(Integer(Tag), gaCreate);
  if ABusy then
    lblInfo.Caption := TLocalizer.Text('CaptionList.Loading', 'Loading...');
end;

// Listeyi arka planda okur; sonuç (JSON, hata metni) ana thread'de ADone'a verilir.
procedure TfrmCaptionList.RunList(const AEntity: string; const AFilter: string; const ADone: TProc<string, string>);
var
  LClient: THVApiClient;
  LTicket: Integer;
begin
  LClient := TAppContext.Client;
  SetBusy(True);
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
        LJson := LClient.EntityList(AEntity, AFilter);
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
          begin
            SetBusy(False);
            FLoadState := LState;
            ADone(LJson, LError);
          end;
        end);
    end);
end;

// Ana grupları ([Order] = 0) okur.
procedure TfrmCaptionList.LoadGroups;
var
  LFilter: string;
  LJson: TJSONObject;
begin
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('CaptionType', TJSONNumber.Create(FCaptionType));
    LJson.AddPair('Language', TLocalizer.Language);
    LFilter := LJson.ToJSON;
  finally
    LJson.Free;
  end;
  RunList(C_ENTITY_GROUPS, LFilter,
    procedure(AJson: string; AError: string)
    begin
      GroupsLoaded(AJson, AError);
    end);
end;

// Sol liste: en üstte "(All)", altında ana gruplar. Önceki seçim (Group + Lines) korunur; yoksa ilk
// ana grup seçilir. Ardından seçili grubun kayıtları okunur.
procedure TfrmCaptionList.GroupsLoaded(const AJson: string; const AError: string);
var
  LGroup: TCaptionGroup;
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LJson: TJSONValue;
  LKeep: TCaptionGroup;
  LSelected: Integer;
begin
  LKeep := Default(TCaptionGroup);
  if (FGroupIndex >= 0) and (FGroupIndex <= High(FGroups)) then
    LKeep := FGroups[FGroupIndex];
  LGroup       := Default(TCaptionGroup);
  LGroup.Group := C_ALL;
  LGroup.Lines := C_ALL;
  LGroup.Name  := TLocalizer.Text('CaptionList.All', '(All)');
  FGroups      := [LGroup];
  LJson        := TJSONObject.ParseJSONValue(AJson);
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
          LItem            := TJSONObject(TJSONArray(LItems).Items[LIndex]);
          LGroup.CaptionID := TJsonHelper.Int(LItem, 'CaptionID');
          LGroup.Group     := TJsonHelper.Int(LItem, 'Group');
          LGroup.Lines     := TJsonHelper.Int(LItem, 'Lines');
          LGroup.IconID    := TJsonHelper.Int(LItem, 'IconID');
          LGroup.Name      := TJsonHelper.Str(LItem, 'NameUser');
          if LGroup.Name = '' then
            LGroup.Name := TJsonHelper.Str(LItem, 'NameEN');
          FGroups := FGroups + [LGroup];
        end;
      end;
    end;
  finally
    LJson.Free;
  end;
  // İlk açılışta ilk ana grup; yenilemede önceki grup (hâlâ varsa).
  LSelected := Min(1, High(FGroups));
  if FGroupIndex >= 0 then
  begin
    LSelected := 0;
    for LIndex := 1 to High(FGroups) do
    begin
      if (FGroups[LIndex].Group = LKeep.Group) and (FGroups[LIndex].Lines = LKeep.Lines) and (LKeep.Group <> C_ALL) then
        LSelected := LIndex;
    end;
  end;
  FGroupIndex := LSelected;
  FSelecting  := True;
  try
    grdGroups.RowCount := Length(FGroups) + C_FIXED_ROWS;
    grdGroups.Row      := FGroupIndex + C_FIXED_ROWS;
  finally
    FSelecting := False;
  end;
  grdGroups.Invalidate;
  if AError <> '' then
  begin
    FRows := nil;
    ApplyFilter;
    lblInfo.Caption := AError;
    FStatePanel.ShowError(FLoadState, AError);
  end
  else
    LoadDetails;
end;

// Seçili ana grubun kayıtlarını okur: [Group] ve [Lines] değerleri eşleşenler.
procedure TfrmCaptionList.LoadDetails;
var
  LFilter: string;
  LJson: TJSONObject;
begin
  if (FGroupIndex < 0) or (FGroupIndex > High(FGroups)) then
    Exit;
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('CaptionType', TJSONNumber.Create(FCaptionType));
    LJson.AddPair('Group', TJSONNumber.Create(FGroups[FGroupIndex].Group));
    LJson.AddPair('Lines', TJSONNumber.Create(FGroups[FGroupIndex].Lines));
    // İkinci dil sütunları (Name / Hint "user"): kullanıcı İngilizce kullanıyorsa Türkçe gösterilir.
    LJson.AddPair('Language', TLocalizer.ListLanguage);
    LFilter := LJson.ToJSON;
  finally
    LJson.Free;
  end;
  RunList(C_ENTITY_DETAILS, LFilter,
    procedure(AJson: string; AError: string)
    begin
      DetailsLoaded(AJson, AError);
    end);
end;

procedure TfrmCaptionList.DetailsLoaded(const AJson: string; const AError: string);
var
  LCount: Integer;
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LJson: TJSONValue;
begin
  FRows := nil;
  LJson := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := nil;
    if LJson is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LJson), C_FIELD_ITEMS);
    if LItems is TJSONArray then
    begin
      LCount := 0;
      SetLength(FRows, TJSONArray(LItems).Count);
      for LIndex := 0 to TJSONArray(LItems).Count - 1 do
      begin
        if TJSONArray(LItems).Items[LIndex] is TJSONObject then
        begin
          LItem                   := TJSONObject(TJSONArray(LItems).Items[LIndex]);
          FRows[LCount].CaptionID := TJsonHelper.Int(LItem, 'CaptionID');
          FRows[LCount].Order     := TJsonHelper.Int(LItem, 'Order');
          FRows[LCount].IconID    := TJsonHelper.Int(LItem, 'IconID');
          FRows[LCount].Level     := TJsonHelper.Int(LItem, 'Level');
          FRows[LCount].NameEN    := TJsonHelper.Str(LItem, 'NameEN');
          FRows[LCount].NameUser  := TJsonHelper.Str(LItem, 'NameUser');
          FRows[LCount].HintEN    := TJsonHelper.Str(LItem, 'HintEN');
          FRows[LCount].HintUser  := TJsonHelper.Str(LItem, 'HintUser');
          Inc(LCount);
        end;
      end;
      SetLength(FRows, LCount);
    end;
  finally
    LJson.Free;
  end;
  ApplyFilter;
  if AError <> '' then
  begin
    lblInfo.Caption := AError;
    FStatePanel.ShowError(FLoadState, AError);
  end;
end;

// Arama metni CaptionID ve dört metin alanında aranır.
function TfrmCaptionList.Matches(const ARow: TCaptionRow; const AFilter: string): Boolean;
begin
  Result := (AFilter = '') or IntToStr(ARow.CaptionID).Contains(AFilter) or ARow.NameEN.ToLower.Contains(AFilter) or
    ARow.NameUser.ToLower.Contains(AFilter) or ARow.HintEN.ToLower.Contains(AFilter) or
    ARow.HintUser.ToLower.Contains(AFilter);
end;

// Yüklenmiş kayıtlardan arama metnine uyanları listeler.
procedure TfrmCaptionList.ApplyFilter;
var
  LCount: Integer;
  LFilter: string;
  LIndex: Integer;
begin
  LFilter := Trim(edtSearch.Text).ToLower;
  LCount  := 0;
  SetLength(FVisible, Length(FRows));
  for LIndex := 0 to High(FRows) do
  begin
    if Matches(FRows[LIndex], LFilter) then
    begin
      FVisible[LCount] := LIndex;
      Inc(LCount);
    end;
  end;
  SetLength(FVisible, LCount);
  // Başlık satırı sabit olduğu için ızgarada en az bir veri satırı bulunur; kayıt yoksa boş çizilir.
  grdList.RowCount := Max(C_FIXED_ROWS + 1, LCount + C_FIXED_ROWS);
  grdList.Invalidate;
  lblInfo.Caption := Format(TLocalizer.Text('CaptionList.Info', '%d of %d record(s)  |  language: %s'),
    [LCount, Length(FRows), TLocalizer.ListLanguage]);
  FStatePanel.ShowRows(Length(FRows), LCount);
end;

function TfrmCaptionList.CellText(const ARow: TCaptionRow; ACol: Integer): string;
begin
  case ACol of
    C_COL_ID:        Result := IntToStr(ARow.CaptionID);
    C_COL_ORDER:     Result := IntToStr(ARow.Order);
    C_COL_ICON_ID:   Result := IntToStr(ARow.IconID);
    C_COL_LEVEL:     Result := IntToStr(ARow.Level);
    C_COL_NAME_EN:   Result := ARow.NameEN;
    C_COL_NAME_USER: Result := ARow.NameUser;
    C_COL_HINT_EN:   Result := ARow.HintEN;
    C_COL_HINT_USER: Result := ARow.HintUser;
  else
    Result := '';
  end;
end;

// Sütun başlığı (kullanıcının dilinde); ad ve ipucu sütunlarına dil kodu eklenir: "Name (EN)", "Name (TR)".
function TfrmCaptionList.ColumnTitle(ACol: Integer): string;
begin
  Result := C_COL_TITLES[ACol];
  if C_COL_CAPTIONS[ACol] > 0 then
    Result := TLocalizer.Caption(C_COL_CAPTIONS[ACol], Result);
  if (ACol = C_COL_NAME_EN) or (ACol = C_COL_HINT_EN) then
    Result := Format(C_TITLE_LANGUAGE_FORMAT, [Result, C_LANGUAGE_EN])
  else if (ACol = C_COL_NAME_USER) or (ACol = C_COL_HINT_USER) then
    Result := Format(C_TITLE_LANGUAGE_FORMAT, [Result, TLocalizer.ListLanguage]);
end;

// IconID, ikon kütüphanesindeki sıra numarasıdır; 0 "ikon yok" demektir.
// ACentered: ikon hücrenin ortasına (ikon sütunu) ya da soluna (adın başı) çizilir.
procedure TfrmCaptionList.DrawIcon(ACanvas: TCanvas; const ARect: TRect; AIconID: Integer; ACentered: Boolean);
var
  LLeft: Integer;
  LSize: Integer;
  LTop: Integer;
begin
  if not TIconLibrary.IsLoaded or (AIconID <= 0) or (AIconID >= TIconLibrary.Count) then
    Exit;
  if ACentered then
  begin
    LSize := MulDiv(C_ICON_SIZE, CurrentPPI, C_BASE_PPI);
    LLeft := ARect.Left + (ARect.Width - LSize) div 2;
  end
  else
  begin
    LSize := MulDiv(C_ICON_SMALL, CurrentPPI, C_BASE_PPI);
    LLeft := ARect.Left;
  end;
  LTop := ARect.Top + (ARect.Height - LSize) div 2;
  TIconLibrary.Collection.Draw(ACanvas, TRect.Create(LLeft, LTop, LLeft + LSize, LTop + LSize), AIconID, True);
end;

procedure TfrmCaptionList.DrawCellText(ACanvas: TCanvas; const ARect: TRect; const AText: string; ASelected: Boolean);
var
  LRect: TRect;
begin
  LRect := ARect;
  ACanvas.Brush.Style := bsClear;
  if ASelected then
    ACanvas.Font.Color := StyleServices.GetSystemColor(clHighlightText)
  else
    ACanvas.Font.Color := StyleServices.GetSystemColor(clWindowText);
  DrawText(ACanvas.Handle, PChar(AText), Length(AText), LRect,
    DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
end;

procedure TfrmCaptionList.grdListDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect;
  AState: TGridDrawState);
var
  LPad: Integer;
  LRow: Integer;
  LText: string;
begin
  LText := '';
  LRow  := ARow - C_FIXED_ROWS;
  if ARow < C_FIXED_ROWS then
    LText := ColumnTitle(ACol)
  else if LRow <= High(FVisible) then
  begin
    if ACol = C_COL_ICON then
      DrawIcon(grdList.Canvas, ARect, FRows[FVisible[LRow]].IconID, True)
    else
      LText := CellText(FRows[FVisible[LRow]], ACol);
  end;
  if LText = '' then
    Exit;
  LPad := MulDiv(C_CELL_PAD, CurrentPPI, C_BASE_PPI);
  DrawCellText(grdList.Canvas, TRect.Create(ARect.Left + LPad, ARect.Top, ARect.Right - LPad, ARect.Bottom), LText,
    gdSelected in AState);
end;

// Sol liste: Group, Lines ve (varsa ikonuyla) ana grubun adı. "(All)" satırında numara yazılmaz.
procedure TfrmCaptionList.grdGroupsDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect;
  AState: TGridDrawState);
var
  LGroup: TCaptionGroup;
  LPad: Integer;
  LRect: TRect;
  LRow: Integer;
  LText: string;
begin
  LPad  := MulDiv(C_CELL_PAD, CurrentPPI, C_BASE_PPI);
  LRect := TRect.Create(ARect.Left + LPad, ARect.Top, ARect.Right - LPad, ARect.Bottom);
  LRow  := ARow - C_FIXED_ROWS;
  LText := '';
  if ARow < C_FIXED_ROWS then
    LText := TLocalizer.Caption(C_GRP_CAPTIONS[ACol], C_GRP_TITLES[ACol])
  else if LRow <= High(FGroups) then
  begin
    LGroup := FGroups[LRow];
    if ACol = C_GRP_COL_NAME then
    begin
      LText := LGroup.Name;
      if LGroup.Group <> C_ALL then
      begin
        DrawIcon(grdGroups.Canvas, LRect, LGroup.IconID, False);
        Inc(LRect.Left, MulDiv(C_ICON_SMALL + C_ICON_GAP, CurrentPPI, C_BASE_PPI));
      end;
    end
    else if LGroup.Group <> C_ALL then
    begin
      if ACol = C_GRP_COL_GROUP then
        LText := IntToStr(LGroup.Group)
      else
        LText := IntToStr(LGroup.Lines);
    end;
  end;
  if LText <> '' then
    DrawCellText(grdGroups.Canvas, LRect, LText, gdSelected in AState);
end;

procedure TfrmCaptionList.grdGroupsSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
var
  LIndex: Integer;
begin
  if FSelecting then
    Exit;
  LIndex := ARow - C_FIXED_ROWS;
  // İstek sürerken grup değiştirilmez; seçim eski satırda kalır.
  CanSelect := not FBusy and (LIndex >= 0) and (LIndex <= High(FGroups));
  if CanSelect and (LIndex <> FGroupIndex) then
  begin
    FGroupIndex := LIndex;
    LoadDetails;
  end;
end;

// Bir kayıt eklendi, değişti ya da silindiyse:
//   - bellekteki caption seti (TCaptionSync; yerel kopya da güncellenir) ve seçim listeleri
//     (TLabelSets) sunucudan yeniden yüklenir,
//   - ana formun ve bu formun bileşenleri (Tag ile caption kayıtlarına bağlıdırlar) yeni setle yenilenir,
//   - gruplar ve seçili grubun kayıtları yeniden okunur (kayıt bir ana grup olabilir ya da başka bir
//     gruba taşınmış olabilir).
// Set yüklenemezse eldeki set (giriş formunun güncellediği kayıtla) kullanılmaya devam eder.
procedure TfrmCaptionList.Changed;
begin
  try
    TCaptionSync.Run(TAppContext.Client, TLocalizer.Language);
    // Seçim listeleri caption kayıtlarından oluşur; onlar da yenilenir.
    TLabelSets.Load(TAppContext.Client, TLocalizer.Language);
  except
    on E: Exception do
      lblInfo.Caption := E.Message;
  end;
  if (Application.MainForm <> nil) and (Application.MainForm <> Self) then
    TLocalizer.Apply(Application.MainForm);
  TLocalizer.Apply(Self);
  TNavPane.GlyphButton(btnRefresh, C_GLYPH_REFRESH);
  // Apply formun başlığını form listesinden yeniden yazar; görünen başlık alt tanımın adıdır.
  Caption := lblTitle.Caption;
  LoadGroups;
end;

procedure TfrmCaptionList.OpenSelected;
var
  LRow: Integer;
begin
  LRow := grdList.Row - C_FIXED_ROWS;
  if FBusy or (LRow < 0) or (LRow > High(FVisible)) then
    Exit;
  if TfrmCaptionEdit.EditCaption(FRows[FVisible[LRow]].CaptionID) then
    Changed;
end;

procedure TfrmCaptionList.grdListDblClick(Sender: TObject);
begin
  OpenSelected;
end;

procedure TfrmCaptionList.btnDetailsClick(Sender: TObject);
begin
  OpenSelected;
end;

// Yeni kayıt bu listenin türünde (caption / mesaj) ve soldaki seçili grubun Group / Lines değerleriyle açılır.
// Sağda seçili kayıt varsa yeni kayıt sıra numarasını (bir fazlası), ikonu ve Reference değerini ondan
// devralır (kullanıcı kararı 04.12.2026).
procedure TfrmCaptionList.btnNewClick(Sender: TObject);
var
  LGroup: Integer;
  LLines: Integer;
  LRow: Integer;
  LSourceID: Integer;
begin
  if FBusy then
    Exit;
  LGroup    := 0;
  LLines    := 0;
  LSourceID := 0;
  LRow      := grdList.Row - C_FIXED_ROWS;
  if (LRow >= 0) and (LRow <= High(FVisible)) then
    LSourceID := FRows[FVisible[LRow]].CaptionID;
  if (FGroupIndex >= 0) and (FGroupIndex <= High(FGroups)) and (FGroups[FGroupIndex].Group <> C_ALL) then
  begin
    LGroup := FGroups[FGroupIndex].Group;
    LLines := FGroups[FGroupIndex].Lines;
  end;
  if TfrmCaptionEdit.NewCaption(FCaptionType, LGroup, LLines, LSourceID) then
    Changed;
end;

procedure TfrmCaptionList.btnRefreshClick(Sender: TObject);
begin
  if not FBusy then
    LoadGroups;
end;

// Arama süzgecinden geçen kayıtları (ekrandaki sırayla) Excel'e yazar; çizilen ikon sütunu alınmaz (IconID var).
procedure TfrmCaptionList.btnExportClick(Sender: TObject);
var
  LCol: Integer;
  LFileName: string;
  LRow: Integer;
  LRows: TArray<TArray<string>>;
  LTitles: TArray<string>;
begin
  if FBusy or (Length(FVisible) = 0) then
    Exit;
  LFileName := TListExport.AskFileName(Caption);
  if LFileName = '' then
    Exit;
  SetLength(LTitles, C_COL_COUNT - 1);
  for LCol := C_COL_ICON + 1 to C_COL_COUNT - 1 do
    LTitles[LCol - 1] := ColumnTitle(LCol);
  SetLength(LRows, Length(FVisible));
  for LRow := 0 to High(FVisible) do
  begin
    SetLength(LRows[LRow], C_COL_COUNT - 1);
    for LCol := C_COL_ICON + 1 to C_COL_COUNT - 1 do
      LRows[LRow][LCol - 1] := CellText(FRows[FVisible[LRow]], LCol);
  end;
  try
    TListExport.ToXlsx(LFileName, LTitles, LRows);
    lblInfo.Caption := Format(TLocalizer.Text('EntityList.Exported', '%d record(s) exported'), [Length(LRows)]);
  except
    on E: Exception do
    begin
      TClientLog.Error('Caption list export failed: ' + E.Message);
      lblInfo.Caption := E.Message;
    end;
  end;
end;

procedure TfrmCaptionList.edtSearchChange(Sender: TObject);
begin
  ApplyFilter;
end;

end.
