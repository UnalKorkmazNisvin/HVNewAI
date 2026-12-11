unit fIconPicker;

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
  Vcl.Grids;

type
  /// İkon arama ve seçme formu: ikon kütüphanesindeki ikonlar satır satır listelenir (ikon, numara, ad);
  /// üstteki kutu ada ya da numaraya göre süzer. Giriş formlarında ikon numarası kutusuna ya da ikon
  /// önizlemesine çift tıklanınca açılır (TfrmBaseEdit).
  ///   if TfrmIconPicker.Execute(LIconID) then ...   // OK, çift tıklama ya da Enter: LIconID seçilen ikon
  /// "Remove icon" ikonu kaldırır (0 döner). Numara, TIconLibrary sırasıdır (veritabanındaki IconID).
  TfrmIconPicker = class(TForm)
    edtSearch: TEdit;
    grdIcons: TDrawGrid;
    lblInfo: TLabel;
    pnlFooter: TPanel;
    btnNoIcon: TButton;
    btnOk: TButton;
    btnCancel: TButton;
    procedure FormShow(Sender: TObject);
    procedure edtSearchChange(Sender: TObject);
    procedure edtSearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure grdIconsDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure grdIconsDblClick(Sender: TObject);
    procedure btnNoIconClick(Sender: TObject);
  strict private
    /// Listede görünen ikonların kütüphanedeki sıraları (süzgeçten sonra).
    FIndexes: TArray<Integer>;
    FSelected: Integer;
    procedure ApplyFilter(ASelect: Integer);
    function CurrentIcon: Integer;
  public
    /// AIconID listede seçili gelir. Seçim yapılırsa True döner ve AIconID seçilen ikonun numarası olur
    /// (ikon kaldırıldıysa 0).
    class function Execute(var AIconID: Integer): Boolean; static;
  end;

implementation

{$R *.dfm}

uses
  System.Math,
  System.UITypes,
  uAppTheme,
  uClientLog,
  uIconLibrary,
  uLocalizer,
  uNavPane;

const
  C_COL_ICON   = 0;
  C_COL_ID     = 1;
  C_COL_NAME   = 2;
  C_FIXED_ROWS = 1;
  C_FIRST_ICON = 1;    // 0 "ikon yok" demektir; listede gösterilmez
  C_NO_ICON    = 0;
  C_ICON_SIZE  = 24;   // 96 DPI
  C_TEXT_PAD   = 6;
  C_BASE_PPI   = 96;

  C_CAP_ICONS  = 13122;  // Icons / Simgeler (pencere başlığı)
  C_CAP_NAME   = 10587;  // Name / İsim
  C_CAP_ICON   = 10835;  // Icon / Simge
  C_TITLE_ID   = 'ID';
  C_TEXT_INFO  = '%d of %d icon(s)';

class function TfrmIconPicker.Execute(var AIconID: Integer): Boolean;
var
  LForm: TfrmIconPicker;
begin
  LForm := TfrmIconPicker.Create(nil);
  try
    TAppTheme.ApplyTo(LForm);
    TLocalizer.Apply(LForm);
    // Formun Tag değeri FormID'dir (bu formun form kaydı yok); başlık caption kaydından alınır.
    LForm.Caption               := TLocalizer.Caption(C_CAP_ICONS, LForm.Caption);
    LForm.lblInfo.Font.Color    := C_COLOR_TEXT_SECONDARY;
    try
      TIconLibrary.Load;
    except
      // İkon paketi yüklenemezse form boş listeyle açılır.
      on E: Exception do
        TClientLog.Error('Icon pack could not be loaded: ' + E.Message);
    end;
    LForm.FSelected := AIconID;
    LForm.ApplyFilter(AIconID);
    Result := LForm.ShowModal = mrOk;
    if Result then
      AIconID := LForm.FSelected;
  finally
    LForm.Free;
  end;
end;

// Seçili satır form görünmeden önce ayarlanır; o anda grid'in penceresi olmadığı için liste oraya kaymaz
// (TCustomGrid.ClampInView pencere yokken bir şey yapmaz). Form görünürken seçili satır listenin ortasına
// getirilir.
procedure TfrmIconPicker.FormShow(Sender: TObject);
var
  LTop: Integer;
begin
  LTop := Max(C_FIXED_ROWS, grdIcons.Row - grdIcons.VisibleRowCount div 2);
  grdIcons.TopRow := Min(LTop, Max(C_FIXED_ROWS, grdIcons.RowCount - grdIcons.VisibleRowCount));
end;

// Listeyi arama metnine göre doldurur: adı metni içeren ya da numarası metne eşit olan ikonlar.
// ASelect listede varsa o satır seçili gelir; yoksa ilk satır.
procedure TfrmIconPicker.ApplyFilter(ASelect: Integer);
var
  LCount: Integer;
  LFilter: string;
  LIndex: Integer;
  LRow: Integer;
begin
  FIndexes := nil;
  LRow     := 0;
  if TIconLibrary.IsLoaded then
  begin
    LFilter := LowerCase(Trim(string(edtSearch.Text)));
    LCount  := 0;
    SetLength(FIndexes, TIconLibrary.Count);
    for LIndex := C_FIRST_ICON to TIconLibrary.Count - 1 do
    begin
      if (LFilter = '') or LowerCase(TIconLibrary.NameOf(LIndex)).Contains(LFilter) or (IntToStr(LIndex) = LFilter) then
      begin
        FIndexes[LCount] := LIndex;
        if LIndex = ASelect then
          LRow := LCount;
        Inc(LCount);
      end;
    end;
    SetLength(FIndexes, LCount);
    lblInfo.Caption := Format(C_TEXT_INFO, [LCount, TIconLibrary.Count - C_FIRST_ICON]);
  end;
  // Başlık satırı sabit olduğu için ızgarada en az bir veri satırı bulunur; ikon yoksa boş çizilir.
  grdIcons.RowCount := Max(C_FIXED_ROWS + 1, Length(FIndexes) + C_FIXED_ROWS);
  grdIcons.Row      := LRow + C_FIXED_ROWS;
  grdIcons.Invalidate;
end;

// Seçili satırdaki ikonun numarası; liste boşsa C_NO_ICON.
function TfrmIconPicker.CurrentIcon: Integer;
var
  LRow: Integer;
begin
  LRow := grdIcons.Row - C_FIXED_ROWS;
  if (LRow >= 0) and (LRow <= High(FIndexes)) then
    Result := FIndexes[LRow]
  else
    Result := C_NO_ICON;
end;

procedure TfrmIconPicker.edtSearchChange(Sender: TObject);
begin
  ApplyFilter(CurrentIcon);
end;

// Arama kutusundayken aşağı / yukarı ok listede gezdirir.
procedure TfrmIconPicker.edtSearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_DOWN) and (grdIcons.Row < grdIcons.RowCount - 1) then
  begin
    grdIcons.Row := grdIcons.Row + 1;
    Key := 0;
  end
  else if (Key = VK_UP) and (grdIcons.Row > C_FIXED_ROWS) then
  begin
    grdIcons.Row := grdIcons.Row - 1;
    Key := 0;
  end;
end;

procedure TfrmIconPicker.grdIconsDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect;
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
  grdIcons.Canvas.Brush.Style := bsSolid;
  if ARow < C_FIXED_ROWS then
    grdIcons.Canvas.Brush.Color := C_NAV_COLOR_PANE
  else if gdSelected in AState then
    grdIcons.Canvas.Brush.Color := C_NAV_COLOR_SELECTED
  else
    grdIcons.Canvas.Brush.Color := C_NAV_COLOR_CARD;
  grdIcons.Canvas.FillRect(ARect);
  // DefaultDrawing kapalıyken tuval grid'in yazı tipini kendiliğinden almaz; formun yazı tipi (10 punto)
  // açıkça atanır.
  grdIcons.Canvas.Font.Assign(grdIcons.Font);
  grdIcons.Canvas.Font.Color := C_NAV_COLOR_TEXT;
  LText := '';
  if ARow < C_FIXED_ROWS then
  begin
    case ACol of
      C_COL_ICON: LText := TLocalizer.Caption(C_CAP_ICON, 'Icon');
      C_COL_ID:   LText := C_TITLE_ID;
      C_COL_NAME: LText := TLocalizer.Caption(C_CAP_NAME, 'Name');
    end;
  end
  else if TIconLibrary.IsLoaded and (LRow <= High(FIndexes)) then
  begin
    LIconID := FIndexes[LRow];
    case ACol of
      C_COL_ICON:
        begin
          LSize := MulDiv(C_ICON_SIZE, CurrentPPI, C_BASE_PPI);
          LIcon := Rect(0, 0, LSize, LSize);
          LIcon.Offset(ARect.Left + (ARect.Width - LSize) div 2, ARect.Top + (ARect.Height - LSize) div 2);
          TIconLibrary.Collection.Draw(grdIcons.Canvas, LIcon, LIconID, True);
        end;
      C_COL_ID:   LText := IntToStr(LIconID);
      C_COL_NAME: LText := TIconLibrary.NameOf(LIconID);
    end;
  end;
  if LText <> '' then
  begin
    LTextRect := ARect;
    LTextRect.Inflate(-MulDiv(C_TEXT_PAD, CurrentPPI, C_BASE_PPI), 0);
    grdIcons.Canvas.Brush.Style := bsClear;
    DrawText(grdIcons.Canvas.Handle, PChar(LText), Length(LText), LTextRect,
      DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
  end;
end;

procedure TfrmIconPicker.grdIconsDblClick(Sender: TObject);
begin
  if CurrentIcon <> C_NO_ICON then
  begin
    FSelected   := CurrentIcon;
    ModalResult := mrOk;
  end;
end;

procedure TfrmIconPicker.btnNoIconClick(Sender: TObject);
begin
  FSelected   := C_NO_ICON;
  ModalResult := mrOk;
end;

end.
