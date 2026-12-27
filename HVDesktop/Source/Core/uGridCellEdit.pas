unit uGridCellEdit;

interface

uses
  Winapi.Messages,
  System.Classes,
  Vcl.Controls,
  Vcl.Grids,
  Vcl.StdCtrls;

type
  /// Hücre girişe açık mı; açıksa AText kutunun ilk metnidir.
  TCellOpenEvent = function(ACol: Integer; ARow: Integer; out AText: string): Boolean of object;

  /// Yazılan metin; False ise metin geçersizdir ve kutu açık kalır.
  TCellSaveEvent = function(ACol: Integer; ARow: Integer; const AText: string): Boolean of object;

  /// Tek hücrenin kutusu: Tab, Enter ve Esc formun değil kutunundur.
  TCellBox = class(TEdit)
  strict private
    procedure WMGetDlgCode(var AMessage: TWMGetDlgCode); message WM_GETDLGCODE;
  end;

  /// Salt çizilen tabloya (TRecordGrid) hücre girişi ekler. Yazmaya başlamak, F2, Enter ya da çift tıklama kutuyu açar.
  /// Enter kaydedip sıradaki hücreye geçer (EnterDown: aşağı, değilse sağa), Tab sağa, oklar yukarı ve aşağı; Esc
  /// vazgeçer. Kutudan çıkmak da kaydeder. Bileşen tablonun formuna aittir.
  TGridCellEdit = class(TComponent)
  strict private
    FBox: TCellBox;
    FClosing: Boolean;
    FCol: Integer;
    FEnterDown: Boolean;
    FFirstText: string;
    FGrid: TDrawGrid;
    FOnOpen: TCellOpenEvent;
    FOnSave: TCellSaveEvent;
    FRow: Integer;
    procedure BoxExit(Sender: TObject);
    procedure BoxKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure BoxKeyPress(Sender: TObject; var Key: Char);
    procedure CloseBox(AFocusGrid: Boolean);
    procedure GridDblClick(Sender: TObject);
    procedure GridKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure GridKeyPress(Sender: TObject; var Key: Char);
    procedure GridScroll(Sender: TObject);
    procedure MoveBy(ACols: Integer; ARows: Integer);
    procedure OpenBox(const ATyped: string);
    function SaveBox: Boolean;
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    constructor CreateFor(AGrid: TDrawGrid; AEnterDown: Boolean);
    /// Açık kutuyu kaydetmeden kapatır.
    procedure Cancel;
    property OnOpen: TCellOpenEvent read FOnOpen write FOnOpen;
    property OnSave: TCellSaveEvent read FOnSave write FOnSave;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.SysUtils,
  System.Types;

const
  C_FIRST_CHAR = ' ';

{ TCellBox }

procedure TCellBox.WMGetDlgCode(var AMessage: TWMGetDlgCode);
begin
  inherited;
  AMessage.Result := AMessage.Result or DLGC_WANTALLKEYS or DLGC_WANTTAB or DLGC_WANTARROWS;
end;

{ TGridCellEdit }

constructor TGridCellEdit.CreateFor(AGrid: TDrawGrid; AEnterDown: Boolean);
begin
  inherited Create(AGrid.Owner);
  FGrid      := AGrid;
  FEnterDown := AEnterDown;
  FGrid.FreeNotification(Self);
  FGrid.OnDblClick       := GridDblClick;
  FGrid.OnKeyDown        := GridKeyDown;
  FGrid.OnKeyPress       := GridKeyPress;
  FGrid.OnTopLeftChanged := GridScroll;
  FBox := TCellBox.Create(Self);
  FBox.Visible    := False;
  FBox.Parent     := FGrid;
  FBox.AutoSize   := False;
  FBox.OnExit     := BoxExit;
  FBox.OnKeyDown  := BoxKeyDown;
  FBox.OnKeyPress := BoxKeyPress;
end;

// Kutu tablonun içindedir: tablo giderse kutu da onunla gider.
procedure TGridCellEdit.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;
  if (AOperation = opRemove) and (AComponent = FGrid) then
    FGrid := nil;
  if (AOperation = opRemove) and (AComponent = FBox) then
    FBox := nil;
end;

// ATyped boş değilse kutu yazılan karakterle, boşsa hücrenin değeriyle ve seçili açılır.
procedure TGridCellEdit.OpenBox(const ATyped: string);
var
  LRect: TRect;
  LText: string;
begin
  if FBox.Visible or not FGrid.CanFocus or not Assigned(FOnOpen) or not FOnOpen(FGrid.Col, FGrid.Row, LText) then
    Exit;
  FCol       := FGrid.Col;
  FRow       := FGrid.Row;
  FFirstText := LText;
  LRect      := FGrid.CellRect(FCol, FRow);
  FBox.SetBounds(LRect.Left, LRect.Top, LRect.Width, LRect.Height);
  FBox.Text    := LText;
  FBox.Visible := True;
  FBox.SetFocus;
  if ATyped = '' then
    FBox.SelectAll
  else
  begin
    FBox.Text     := ATyped;
    FBox.SelStart := Length(ATyped);
  end;
end;

procedure TGridCellEdit.CloseBox(AFocusGrid: Boolean);
begin
  // Kutu gizlenirken OnExit yeniden gelir.
  FClosing := True;
  try
    if AFocusGrid and FGrid.CanFocus then
      FGrid.SetFocus;
    FBox.Visible := False;
  finally
    FClosing := False;
  end;
end;

procedure TGridCellEdit.Cancel;
begin
  if FBox.Visible then
    CloseBox(FBox.Focused);
end;

// Değişmeyen metin kaydedilmez.
function TGridCellEdit.SaveBox: Boolean;
begin
  Result := (FBox.Text = FFirstText) or not Assigned(FOnSave) or FOnSave(FCol, FRow, Trim(FBox.Text));
end;

procedure TGridCellEdit.BoxExit(Sender: TObject);
begin
  if FClosing then
    Exit;
  // Geçersiz metinle başka yere geçilirse hücre eski değerinde kalır; nedenini OnSave söylemiştir.
  SaveBox;
  CloseBox(False);
end;

procedure TGridCellEdit.GridScroll(Sender: TObject);
begin
  if FBox.Visible and not FClosing then
  begin
    SaveBox;
    CloseBox(FBox.Focused);
  end;
end;

// Sağdaki son hücreden sonra alt satırın ilk hücresi gelir; tablonun sonunda yerinde kalır.
procedure TGridCellEdit.MoveBy(ACols: Integer; ARows: Integer);
var
  LCol: Integer;
  LRow: Integer;
  LText: string;
begin
  LCol := FCol + ACols;
  LRow := FRow + ARows;
  if (LCol >= FGrid.ColCount) and (LRow < FGrid.RowCount - 1) then
  begin
    Inc(LRow);
    LCol := FGrid.FixedCols;
    while (LCol < FCol) and not FOnOpen(LCol, LRow, LText) do
      Inc(LCol);
  end;
  FGrid.Row := EnsureRange(LRow, FGrid.FixedRows, FGrid.RowCount - 1);
  FGrid.Col := EnsureRange(LCol, FGrid.FixedCols, FGrid.ColCount - 1);
end;

procedure TGridCellEdit.BoxKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  LCols: Integer;
  LKey: Word;
  LRows: Integer;
begin
  LKey := Key;
  if not (LKey in [VK_RETURN, VK_TAB, VK_UP, VK_DOWN, VK_ESCAPE]) then
    Exit;
  Key := 0;
  if LKey = VK_ESCAPE then
    CloseBox(True)
  else if SaveBox then
  begin
    CloseBox(True);
    LCols := 0;
    LRows := 0;
    if LKey = VK_UP then
      LRows := -1
    else if (LKey = VK_DOWN) or ((LKey = VK_RETURN) and FEnterDown) then
      LRows := 1
    else if (LKey = VK_TAB) and (ssShift in Shift) then
      LCols := -1
    else
      LCols := 1;
    MoveBy(LCols, LRows);
  end;
end;

// Bu tuşlar OnKeyDown'da işlendi; kutuya geçerse Windows uyarı sesi çalar.
procedure TGridCellEdit.BoxKeyPress(Sender: TObject; var Key: Char);
begin
  if (Key = Char(VK_RETURN)) or (Key = Char(VK_TAB)) or (Key = Char(VK_ESCAPE)) then
    Key := #0;
end;

procedure TGridCellEdit.GridDblClick(Sender: TObject);
begin
  OpenBox('');
end;

procedure TGridCellEdit.GridKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key <> VK_F2) and (Key <> VK_RETURN) then
    Exit;
  Key := 0;
  OpenBox('');
end;

procedure TGridCellEdit.GridKeyPress(Sender: TObject; var Key: Char);
begin
  if Key < C_FIRST_CHAR then
    Exit;
  OpenBox(Trim(Key));
  Key := #0;
end;

end.
