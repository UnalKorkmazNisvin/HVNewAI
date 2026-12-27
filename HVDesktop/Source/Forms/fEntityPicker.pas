unit fEntityPicker;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Grids,
  uEntityDefs,
  uEntityLookups;

type
  /// Tanım kayıtları için ortak arama ve seçme formu (ikon seçme formunun tanımlar için olanı).
  /// Hangi tablonun hangi türünün listeleneceği TEntityLookup ile verilir; sütunlar tablonun liste
  /// tanımından gelir (numara, kod, İngilizce ad, ikinci dildeki ad). Üstteki kutu bütün sütunlarda
  /// arar; metin bir numaraysa o numaralı kayıt da bulunur.
  ///   if TfrmEntityPicker.Execute(LLookup, 'Upper ID', LID) then ...   // OK, çift tıklama ya da Enter
  /// "Remove" seçimi kaldırır (0 döner). Liste önbellekten açılır (TEntityLookups); Refresh sunucudan
  /// yeniden okur.
  TfrmEntityPicker = class(TForm)
    edtSearch: TEdit;
    grdRows: TDrawGrid;
    lblInfo: TLabel;
    pnlFooter: TPanel;
    btnRemove: TButton;
    btnRefresh: TButton;
    btnOk: TButton;
    btnCancel: TButton;
    lblVersion: TLabel;
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormShow(Sender: TObject);
    procedure edtSearchChange(Sender: TObject);
    procedure edtSearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure grdRowsDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure grdRowsDblClick(Sender: TObject);
    procedure btnRemoveClick(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
  strict private
    FBusy: Boolean;
    FColumns: TArray<TEntityColumn>;
    /// Yüklenen satırlardan en az birinin ikonu var: ad sütununda ikon yeri ayrılır.
    FHasIcons: Boolean;
    /// Listede görünen satırların FRows içindeki sıraları (süzgeçten sonra).
    FIndexes: TArray<Integer>;
    FLookup: TEntityLookup;
    FNameCol: Integer;
    FRows: TArray<TEntityLookupRow>;
    FSelected: Integer;
    procedure ApplyFilter(ASelect: Integer);
    function CurrentID: Integer;
    procedure Reload;
    procedure RowsLoaded(const ARows: TArray<TEntityLookupRow>; const AError: string);
    procedure SetBusy(ABusy: Boolean);
    procedure FitColumns;
    procedure LoadIcons;
    procedure SetRows(const ARows: TArray<TEntityLookupRow>);
    procedure SetupColumns;
  public
    /// AID listede seçili gelir. Seçim yapılırsa True döner ve AID seçilen kaydın numarası olur
    /// (seçim kaldırıldıysa 0). ATitle pencere başlığıdır (alanın etiketi).
    class function Execute(const ALookup: TEntityLookup; const ATitle: string; var AID: Integer): Boolean; static;
    /// Çağıranın verdiği satırlardan seçtirir; satırlar verildikleri sırayla gösterilir, sunucudan okunmaz ve
    /// seçim kaldırılamaz. AColumns: satırların Cells dizisinin sütunları.
    class function ExecuteRows(const AColumns: TArray<TEntityColumn>; const ARows: TArray<TEntityLookupRow>;
      const ATitle: string; var AID: Integer): Boolean; static;
  end;

implementation

{$R *.dfm}

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Math,
  System.Threading,
  System.UITypes,
  uApiClient,
  uAppContext,
  uAppTheme,
  uAppVersion,
  uIconLibrary,
  uLocalizer,
  uNavPane;

const
  C_FIXED_ROWS = 1;
  C_NO_ID      = 0;
  C_NO_COLUMN  = -1;
  C_ICON_SIZE  = 16;   // 96 DPI
  C_TEXT_PAD   = 6;
  C_BASE_PPI   = 96;
  C_TEXT_INFO    = '%d of %d record(s)';
  C_TEXT_LOADING = 'Loading...';

class function TfrmEntityPicker.Execute(const ALookup: TEntityLookup; const ATitle: string;
  var AID: Integer): Boolean;
var
  LForm: TfrmEntityPicker;
  LRows: TArray<TEntityLookupRow>;
begin
  LForm := TfrmEntityPicker.Create(nil);
  try
    TAppTheme.ApplyTo(LForm);
    TLocalizer.Apply(LForm);
    if ATitle <> '' then
      LForm.Caption := ATitle;
    LForm.lblInfo.Font.Color := C_COLOR_TEXT_SECONDARY;
    TAppVersion.ApplyTo(LForm.lblVersion);
    LForm.FLookup   := ALookup;
    LForm.FSelected := AID;
    LForm.SetupColumns;
    if TEntityLookups.TryRows(ALookup, LRows) then
    begin
      LForm.SetRows(LRows);
      LForm.ApplyFilter(AID);
    end
    else
      LForm.Reload;
    Result := LForm.ShowModal = mrOk;
    if Result then
      AID := LForm.FSelected;
  finally
    LForm.Free;
  end;
end;

class function TfrmEntityPicker.ExecuteRows(const AColumns: TArray<TEntityColumn>;
  const ARows: TArray<TEntityLookupRow>; const ATitle: string; var AID: Integer): Boolean;
var
  LForm: TfrmEntityPicker;
begin
  LForm := TfrmEntityPicker.Create(nil);
  try
    TAppTheme.ApplyTo(LForm);
    TLocalizer.Apply(LForm);
    LForm.Caption            := ATitle;
    LForm.lblInfo.Font.Color := C_COLOR_TEXT_SECONDARY;
    TAppVersion.ApplyTo(LForm.lblVersion);
    LForm.btnRemove.Visible  := False;
    LForm.btnRefresh.Visible := False;
    LForm.FSelected := AID;
    LForm.FColumns  := AColumns;
    LForm.FRows     := ARows;
    LForm.FitColumns;
    LForm.LoadIcons;
    LForm.ApplyFilter(AID);
    Result := LForm.ShowModal = mrOk;
    if Result then
      AID := LForm.FSelected;
  finally
    LForm.Free;
  end;
end;

// Sütunlar tablonun liste tanımından gelir.
procedure TfrmEntityPicker.SetupColumns;
begin
  FColumns := TEntityLookups.Columns(FLookup);
  FitColumns;
end;

// Ad sütunları kalan genişliği paylaşır.
procedure TfrmEntityPicker.FitColumns;
var
  LCol: Integer;
  LExtra: Integer;
  LNameCols: Integer;
  LTotal: Integer;
  LWidth: Integer;
begin
  FNameCol := C_NO_COLUMN;
  if Length(FColumns) = 0 then
    Exit;
  grdRows.ColCount := Length(FColumns);
  LTotal    := 0;
  LNameCols := 0;
  for LCol := 0 to High(FColumns) do
  begin
    LWidth := MulDiv(FColumns[LCol].Width, CurrentPPI, C_BASE_PPI);
    grdRows.ColWidths[LCol] := LWidth;
    LTotal := LTotal + LWidth;
    if (FColumns[LCol].FieldName = C_COLUMN_NAME) or (FColumns[LCol].FieldName = C_COLUMN_NAME_USER) then
      Inc(LNameCols);
    if (FNameCol = C_NO_COLUMN) and (FColumns[LCol].FieldName = C_COLUMN_NAME) then
      FNameCol := LCol;
  end;
  // Ad sütunu yoksa (ör. users) ikon ve kalan genişlik son sütuna verilir.
  if FNameCol = C_NO_COLUMN then
    FNameCol := Min(1, High(FColumns));
  LExtra := grdRows.ClientWidth - GetSystemMetrics(SM_CXVSCROLL) - LTotal;
  if LExtra <> 0 then
  begin
    if LNameCols = 0 then
      grdRows.ColWidths[High(FColumns)] := Max(grdRows.DefaultColWidth, grdRows.ColWidths[High(FColumns)] + LExtra)
    else
    begin
      for LCol := 0 to High(FColumns) do
      begin
        if (FColumns[LCol].FieldName = C_COLUMN_NAME) or (FColumns[LCol].FieldName = C_COLUMN_NAME_USER) then
          grdRows.ColWidths[LCol] := Max(grdRows.DefaultColWidth, grdRows.ColWidths[LCol] + LExtra div LNameCols);
      end;
    end;
  end;
end;

procedure TfrmEntityPicker.SetRows(const ARows: TArray<TEntityLookupRow>);
var
  LDef: TEntityDef;
  LIndex: Integer;
  LNameCol: Integer;
begin
  // Tablodan gelen liste her zaman ada göre sıralıdır (ad sütunu: FNameCol); adı aynı olanlar kayıt numarasına
  // göre. Seçim listeleri (LabelSets) sıralanmaz: set içindeki kendi sıralarıyla gösterilir.
  // Önbellekteki dizi başka yerlerde kendi sırasıyla kullanılır: kopyası sıralanır.
  // Pasif kayıtlar (Status <> 1) seçim listesinde gösterilmez; yalnızca alanda zaten seçili olan pasif kayıt
  // listede kalır (kullanıcı neyin seçili olduğunu görsün).
  FRows := nil;
  for LIndex := 0 to High(ARows) do
  begin
    if not ARows[LIndex].Passive or (ARows[LIndex].ID = FSelected) then
      FRows := FRows + [ARows[LIndex]];
  end;
  LNameCol := FNameCol;
  // Sunucunun sırasıyla gösterilen tablolar da (TEntityDef.ServerOrder; ör. System) sıralanmaz.
  if TEntityDefs.TryTableDef(FLookup.TargetEntity, LDef) and LDef.ServerOrder then
    LNameCol := C_NO_COLUMN;
  if (LNameCol >= 0) and not TEntityLookups.IsLocal(FLookup) then
    TArray.Sort<TEntityLookupRow>(FRows, TComparer<TEntityLookupRow>.Construct(
      function(const ALeft: TEntityLookupRow; const ARight: TEntityLookupRow): Integer
      var
        LLeft: string;
        LRight: string;
      begin
        LLeft  := '';
        LRight := '';
        if LNameCol <= High(ALeft.Cells) then
          LLeft := ALeft.Cells[LNameCol];
        if LNameCol <= High(ARight.Cells) then
          LRight := ARight.Cells[LNameCol];
        Result := AnsiCompareText(LLeft, LRight);
        if Result = 0 then
          Result := ALeft.ID - ARight.ID;
      end));
  LoadIcons;
end;

procedure TfrmEntityPicker.LoadIcons;
var
  LIndex: Integer;
begin
  FHasIcons := False;
  for LIndex := 0 to High(FRows) do
    FHasIcons := FHasIcons or (FRows[LIndex].IconID > 0);
  if FHasIcons then
  begin
    try
      TIconLibrary.Load;
    except
      // İkon paketi yüklenemezse liste ikonsuz çizilir.
      on E: Exception do
        FHasIcons := False;
    end;
  end;
end;

procedure TfrmEntityPicker.SetBusy(ABusy: Boolean);
begin
  FBusy              := ABusy;
  btnRefresh.Enabled := not ABusy;
  btnOk.Enabled      := not ABusy;
  btnRemove.Enabled  := not ABusy;
  if ABusy then
    lblInfo.Caption := TLocalizer.Text('EntityPicker.Loading', C_TEXT_LOADING);
end;

// Listeyi arka planda sunucudan okur; sonuç RowsLoaded ile ana thread'e döner.
procedure TfrmEntityPicker.Reload;
var
  LClient: THVApiClient;
  LLocalRows: TArray<TEntityLookupRow>;
  LLookup: TEntityLookup;
begin
  if FBusy then
    Exit;
  // Seçim listeleri bellekten okunur (TLabelSets); sunucuya gidilmez.
  if TEntityLookups.IsLocal(FLookup) then
  begin
    if TEntityLookups.TryRows(FLookup, LLocalRows) then
      SetRows(LLocalRows);
    ApplyFilter(FSelected);
    Exit;
  end;
  LClient := TAppContext.Client;
  LLookup := FLookup;
  SetBusy(True);
  TTask.Run(
    procedure
    var
      LError: string;
      LRows: TArray<TEntityLookupRow>;
    begin
      LError := '';
      LRows  := nil;
      try
        LRows := TEntityLookups.Load(LClient, LLookup);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          RowsLoaded(LRows, LError);
        end);
    end);
end;

procedure TfrmEntityPicker.RowsLoaded(const ARows: TArray<TEntityLookupRow>; const AError: string);
begin
  SetBusy(False);
  // Okuma başarısızsa eldeki liste korunur ve hata bilgi satırında gösterilir.
  if AError = '' then
    SetRows(ARows);
  ApplyFilter(FSelected);
  if AError <> '' then
    lblInfo.Caption := AError;
end;

// Liste önbellekten açıldığında seçili satır form görünmeden önce ayarlanır; grid'in penceresi o anda
// yoksa liste oraya kaymaz (TCustomGrid.ClampInView). Form görünürken seçili satır ortaya getirilir.
procedure TfrmEntityPicker.FormShow(Sender: TObject);
var
  LTop: Integer;
begin
  LTop := Max(C_FIXED_ROWS, grdRows.Row - grdRows.VisibleRowCount div 2);
  grdRows.TopRow := Min(LTop, Max(C_FIXED_ROWS, grdRows.RowCount - grdRows.VisibleRowCount));
end;

// Arka plandaki okumanın sonucu forma döneceği için okuma sürerken form kapatılmaz.
procedure TfrmEntityPicker.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := not FBusy;
end;

// Listeyi arama metnine göre doldurur: herhangi bir sütunu metni içeren ya da numarası metne eşit olan
// kayıtlar. ASelect listede varsa o satır seçili gelir; yoksa ilk satır.
procedure TfrmEntityPicker.ApplyFilter(ASelect: Integer);
var
  LCol: Integer;
  LCount: Integer;
  LFilter: string;
  LIndex: Integer;
  LMatch: Boolean;
  LRow: Integer;
begin
  LFilter := AnsiLowerCase(Trim(string(edtSearch.Text)));
  LCount  := 0;
  LRow    := 0;
  SetLength(FIndexes, Length(FRows));
  for LIndex := 0 to High(FRows) do
  begin
    LMatch := (LFilter = '') or (IntToStr(FRows[LIndex].ID) = LFilter);
    for LCol := 0 to High(FRows[LIndex].Cells) do
      LMatch := LMatch or AnsiLowerCase(FRows[LIndex].Cells[LCol]).Contains(LFilter);
    if LMatch then
    begin
      FIndexes[LCount] := LIndex;
      if FRows[LIndex].ID = ASelect then
        LRow := LCount;
      Inc(LCount);
    end;
  end;
  SetLength(FIndexes, LCount);
  lblInfo.Caption := Format(TLocalizer.Text('EntityList.Count', C_TEXT_INFO), [LCount, Length(FRows)]);
  // Başlık satırı sabit olduğu için ızgarada en az bir veri satırı bulunur; kayıt yoksa boş çizilir.
  grdRows.RowCount := Max(C_FIXED_ROWS + 1, LCount + C_FIXED_ROWS);
  grdRows.Row      := LRow + C_FIXED_ROWS;
  grdRows.Invalidate;
end;

// Seçili satırdaki kaydın numarası; liste boşsa C_NO_ID.
function TfrmEntityPicker.CurrentID: Integer;
var
  LRow: Integer;
begin
  LRow := grdRows.Row - C_FIXED_ROWS;
  if (LRow >= 0) and (LRow <= High(FIndexes)) then
    Result := FRows[FIndexes[LRow]].ID
  else
    Result := C_NO_ID;
end;

procedure TfrmEntityPicker.edtSearchChange(Sender: TObject);
begin
  ApplyFilter(CurrentID);
end;

// Arama kutusundayken aşağı / yukarı ok listede gezdirir.
procedure TfrmEntityPicker.edtSearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_DOWN) and (grdRows.Row < grdRows.RowCount - 1) then
  begin
    grdRows.Row := grdRows.Row + 1;
    Key := 0;
  end
  else if (Key = VK_UP) and (grdRows.Row > C_FIXED_ROWS) then
  begin
    grdRows.Row := grdRows.Row - 1;
    Key := 0;
  end;
end;

procedure TfrmEntityPicker.grdRowsDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect;
  AState: TGridDrawState);
var
  LIcon: TRect;
  LIconID: Integer;
  LRow: Integer;
  LSize: Integer;
  LText: string;
  LTextRect: TRect;
begin
  LRow := ARow - C_FIXED_ROWS;
  grdRows.Canvas.Brush.Style := bsSolid;
  if ARow < C_FIXED_ROWS then
    grdRows.Canvas.Brush.Color := C_NAV_COLOR_PANE
  else if gdSelected in AState then
    grdRows.Canvas.Brush.Color := C_NAV_COLOR_SELECTED
  else
    grdRows.Canvas.Brush.Color := C_NAV_COLOR_CARD;
  grdRows.Canvas.FillRect(ARect);
  // DefaultDrawing kapalıyken tuval grid'in yazı tipini kendiliğinden almaz.
  grdRows.Canvas.Font.Assign(grdRows.Font);
  grdRows.Canvas.Font.Color := C_NAV_COLOR_TEXT;
  LText     := '';
  LTextRect := ARect;
  LTextRect.Inflate(-MulDiv(C_TEXT_PAD, CurrentPPI, C_BASE_PPI), 0);
  if ACol <= High(FColumns) then
  begin
    if ARow < C_FIXED_ROWS then
      LText := FColumns[ACol].Title
    else if LRow <= High(FIndexes) then
    begin
      if ACol <= High(FRows[FIndexes[LRow]].Cells) then
        LText := FRows[FIndexes[LRow]].Cells[ACol];
      // İkon ad sütununun başına çizilir; listede ikonlu kayıt varsa ikonsuzlarda da yer ayrılır.
      if FHasIcons and (ACol = FNameCol) then
      begin
        LSize   := MulDiv(C_ICON_SIZE, CurrentPPI, C_BASE_PPI);
        LIconID := FRows[FIndexes[LRow]].IconID;
        if TIconLibrary.IsLoaded and (LIconID > 0) and (LIconID < TIconLibrary.Count) then
        begin
          LIcon := Rect(0, 0, LSize, LSize);
          LIcon.Offset(LTextRect.Left, ARect.Top + (ARect.Height - LSize) div 2);
          TIconLibrary.Collection.Draw(grdRows.Canvas, LIcon, LIconID, True);
        end;
        LTextRect.Left := LTextRect.Left + LSize + MulDiv(C_TEXT_PAD, CurrentPPI, C_BASE_PPI);
      end;
    end;
  end;
  if LText <> '' then
  begin
    grdRows.Canvas.Brush.Style := bsClear;
    DrawText(grdRows.Canvas.Handle, PChar(LText), Length(LText), LTextRect,
      DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
  end;
end;

procedure TfrmEntityPicker.grdRowsDblClick(Sender: TObject);
begin
  if not FBusy and (CurrentID <> C_NO_ID) then
  begin
    FSelected   := CurrentID;
    ModalResult := mrOk;
  end;
end;

procedure TfrmEntityPicker.btnRemoveClick(Sender: TObject);
begin
  FSelected   := C_NO_ID;
  ModalResult := mrOk;
end;

procedure TfrmEntityPicker.btnRefreshClick(Sender: TObject);
begin
  FSelected := CurrentID;
  Reload;
end;

end.
