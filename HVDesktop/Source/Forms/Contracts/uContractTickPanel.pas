unit uContractTickPanel;

interface

uses
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.Grids,
  Vcl.StdCtrls,
  uFieldPanel,
  uRecordGrid;

type
  /// Tablonun altındaki alanlardan biri; değeri tabloda da kolondur.
  TTickField = record
    Name: string;
    Caption: string;
    Kind: TFieldKind;
    Width: Integer;
    constructor Create(const AName: string; const ACaption: string; AKind: TFieldKind; AWidth: Integer);
  end;

  /// Tablonun satırı. Values alanların değerleridir (tarih sunucu biçiminde); boş değer karttaki değerdir.
  TTickRow = class
  public
    ID: Integer;
    /// Satırın bağlı olduğu kayıt (ör. ödemede operatör) ve tarafı.
    OwnerID: Integer;
    IsBuying: Boolean;
    Texts: TArray<string>;
    Ticks: TArray<Boolean>;
    Values: TArray<string>;
    /// Alanların açılıştaki değerleri; paneli kullanan tutar.
    LoadedValues: TArray<string>;
    /// Birlikte işaretlenen satırların ortak kodu; boş satır tek başınadır.
    GroupCode: string;
    IsChanged: Boolean;
    IsHidden: Boolean;
    function HasTick: Boolean;
  end;

  /// Aksiyon penceresinin parçaları (fContractAction): kutuları tıklanarak işaretlenen liste ve altında seçili satırın
  /// alanları. Kutunun başlığına tıklamak görünen bütün satırları işaretler, hepsi işaretliyse kaldırır; boşluk tuşu
  /// ilk kutuyu değiştirir. Aynı GroupCode'lu satırların kutusu birlikte işaretlenir; işaret kaldırmak, ClearsGroup
  /// açık değilse yalnızca o satır içindir. Kutusu olan listede hiçbir kutusu işaretli olmayan satırın
  /// alanları kapalıdır.
  ///   FRooms := TContractTickPanel.CreateIn(Self, tabRooms, ['Room'], [0], ['Status'], [], '', RoomsChanged);
  ///   FRooms.AddRow(1041, ['DBL'], [True]);  FRooms.ShowRows;
  TContractTickPanel = class(TPanel)
  strict private
    FClearsGroup: Boolean;
    FDefs: TArray<TTickField>;
    FFields: TFieldPanel;
    FGrid: TDrawGrid;
    FHint: TLabel;
    FOnRowChange: TNotifyEvent;
    FRowGrid: TRecordGrid;
    FRows: TObjectList<TTickRow>;
    FTextCount: Integer;
    FTextWidths: TArray<Integer>;
    FTickCount: Integer;
    function CanLeave: Boolean;
    function CurrentRow: TTickRow;
    function GetOnCellColor: TRecordColorEvent;
    procedure FieldChanged(Sender: TObject);
    procedure GridKeyPress(Sender: TObject; var Key: Char);
    procedure GridMouseUp(Sender: TObject; AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
    function IsOpen(ARow: TTickRow): Boolean;
    procedure RowSelected(Sender: TObject);
    procedure SetOnCellColor(const AValue: TRecordColorEvent);
    procedure ShowFields;
    procedure ShowGrid;
    procedure Toggle(ARow: TTickRow; ATick: Integer);
    procedure ToggleAll(ATick: Integer);
    procedure TicksChanged;
  protected
    procedure Resize; override;
  public
    /// Panelin sahibi AOwner'dır (form). ATextWidths: 96 DPI genişlikler, 0 kalan yeri doldurur. AOnChange: kullanıcı
    /// bir kutuyu ya da alanı değiştirince.
    constructor CreateIn(AOwner: TComponent; AParent: TWinControl; const ATextTitles: TArray<string>;
      const ATextWidths: TArray<Integer>; const ATickTitles: TArray<string>; const AFields: TArray<TTickField>;
      const AHint: string; AOnChange: TNotifyEvent);
    destructor Destroy; override;
    /// Eklenen satırlar ShowRows ile görünür.
    function AddRow(AID: Integer; const ATexts: TArray<string>; const ATicks: TArray<Boolean>): TTickRow;
    procedure ShowRows;
    function TryValidate(out AMessage: string): Boolean;
    function HasChanges: Boolean;
    /// Satırları gösterilmiş panelin penceresini, kalan yeri dolduran kolonun en uzun metni kesilmeyecek kadar
    /// genişletir ve ana pencerenin ortasına koyar. Pencere ekranın çalışma alanından taşmaz; panel genişliğini
    /// pencereyle birlikte değiştirmelidir.
    procedure FitForm(AForm: TForm);
    property ClearsGroup: Boolean read FClearsGroup write FClearsGroup;
    property Fields: TArray<TTickField> read FDefs;
    /// Satırın renkleri (TRecordGrid.OnCellColor); satır numarası TTickRow.ID'dir.
    property OnCellColor: TRecordColorEvent read GetOnCellColor write SetOnCellColor;
    property Rows: TObjectList<TTickRow> read FRows;
  end;

implementation

uses
  Winapi.Windows,
  System.JSON,
  System.Math,
  System.SysUtils,
  System.Types,
  uContractTexts,
  uNavPane;

const
  C_MARK_ON      = #$2611;   // işaretli kutu
  C_MARK_OFF     = #$2610;   // boş kutu
  C_KEY_SPACE    = ' ';
  C_FIRST_TICK   = 0;
  C_BASE_PPI     = 96;
  C_MARGIN       = 12;
  C_HINT_HEIGHT  = 24;
  C_ROW_HEIGHT   = 26;
  C_WIDTH_TICK   = 80;
  C_TEXT_PAD     = 20;   // hücrenin iki yanındaki boşluk ve çizgi payı

{ TTickField }

constructor TTickField.Create(const AName: string; const ACaption: string; AKind: TFieldKind; AWidth: Integer);
begin
  Name    := AName;
  Caption := ACaption;
  Kind    := AKind;
  Width   := AWidth;
end;

{ TTickRow }

function TTickRow.HasTick: Boolean;
var
  LTick: Boolean;
begin
  Result := False;
  for LTick in Ticks do
    Result := Result or LTick;
end;

{ TContractTickPanel }

constructor TContractTickPanel.CreateIn(AOwner: TComponent; AParent: TWinControl; const ATextTitles: TArray<string>;
  const ATextWidths: TArray<Integer>; const ATickTitles: TArray<string>; const AFields: TArray<TTickField>;
  const AHint: string; AOnChange: TNotifyEvent);
var
  LField: TTickField;
  LTick: string;
  LTitles: TArray<string>;
  LWidths: TArray<Integer>;
begin
  inherited Create(AOwner);
  FRows        := TObjectList<TTickRow>.Create(True);
  FOnRowChange := AOnChange;
  FDefs        := AFields;
  FTextCount   := Length(ATextTitles);
  FTextWidths  := Copy(ATextWidths);
  FTickCount   := Length(ATickTitles);
  BevelOuter   := bvNone;
  ShowCaption  := False;
  Parent       := AParent;
  Align        := alClient;
  TNavPane.ColorPanel(Self, C_NAV_COLOR_CONTENT);

  FHint := TLabel.Create(Self);
  FHint.Parent        := Self;
  FHint.AutoSize      := False;
  FHint.ShowAccelChar := False;
  FHint.Font.Color    := C_NAV_COLOR_SUBTLE;
  FHint.Caption       := AHint;

  LTitles := Copy(ATextTitles);
  LWidths := Copy(ATextWidths);
  for LTick in ATickTitles do
  begin
    LTitles := LTitles + [LTick];
    LWidths := LWidths + [C_WIDTH_TICK];
  end;
  for LField in AFields do
  begin
    LTitles := LTitles + [LField.Caption];
    LWidths := LWidths + [LField.Width];
  end;
  FGrid := TDrawGrid.Create(Self);
  FGrid.Parent           := Self;
  FGrid.BorderStyle      := bsNone;
  FGrid.FixedCols        := 0;
  FGrid.ColCount         := Length(LTitles);
  FGrid.DefaultDrawing   := False;
  FGrid.DefaultRowHeight := MulDiv(C_ROW_HEIGHT, CurrentPPI, C_BASE_PPI);
  FGrid.Options          := [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking];
  FGrid.OnKeyPress       := GridKeyPress;
  FGrid.OnMouseUp        := GridMouseUp;
  FRowGrid := TRecordGrid.CreateFor(FGrid, LTitles, LWidths, []);
  FRowGrid.OnLeave  := CanLeave;
  FRowGrid.OnSelect := RowSelected;

  if Length(AFields) > 0 then
  begin
    FFields := TFieldPanel.CreateIn(Self, Self, alBottom, FieldChanged);
    for LField in AFields do
      FFields.Add(LField.Name, LField.Caption, LField.Kind, LField.Width);
    FFields.Arrange;
  end;
  ShowFields;
  Resize;
end;

destructor TContractTickPanel.Destroy;
begin
  FOnRowChange := nil;
  FreeAndNil(FRows);
  inherited;
end;

procedure TContractTickPanel.Resize;
var
  LBottom: Integer;
  LHint: Integer;
  LLeft: Integer;
begin
  inherited;
  // Tablo kurulmadan önce de çağrılır.
  if FRowGrid = nil then
    Exit;
  LLeft   := MulDiv(C_MARGIN, CurrentPPI, C_BASE_PPI);
  LHint   := MulDiv(C_HINT_HEIGHT, CurrentPPI, C_BASE_PPI);
  LBottom := 0;
  if FFields <> nil then
    LBottom := FFields.Height;
  FHint.SetBounds(LLeft, 0, ClientWidth - 2 * LLeft, LHint);
  FGrid.SetBounds(LLeft, LHint, ClientWidth - 2 * LLeft, ClientHeight - LHint - LBottom);
  FRowGrid.SizeColumns;
end;

function TContractTickPanel.AddRow(AID: Integer; const ATexts: TArray<string>;
  const ATicks: TArray<Boolean>): TTickRow;
begin
  Result := TTickRow.Create;
  FRows.Add(Result);
  Result.ID    := AID;
  Result.Texts := ATexts;
  Result.Ticks := ATicks;
  SetLength(Result.Ticks, FTickCount);
  SetLength(Result.Values, Length(FDefs));
end;

function TContractTickPanel.CurrentRow: TTickRow;
var
  LRow: TTickRow;
begin
  Result := nil;
  for LRow in FRows do
  begin
    if (LRow.ID = FRowGrid.CurrentID) and not LRow.IsHidden then
      Result := LRow;
  end;
end;

function TContractTickPanel.GetOnCellColor: TRecordColorEvent;
begin
  Result := FRowGrid.OnCellColor;
end;

procedure TContractTickPanel.SetOnCellColor(const AValue: TRecordColorEvent);
begin
  FRowGrid.OnCellColor := AValue;
end;

function TContractTickPanel.IsOpen(ARow: TTickRow): Boolean;
begin
  Result := (ARow <> nil) and ((FTickCount = 0) or ARow.HasTick);
end;

procedure TContractTickPanel.ShowRows;
begin
  ShowGrid;
  ShowFields;
end;

procedure TContractTickPanel.ShowGrid;
var
  LCells: TArray<string>;
  LField: Integer;
  LMark: string;
  LRow: TTickRow;
  LRows: TArray<TRecordRow>;
  LTick: Boolean;
begin
  LRows := nil;
  for LRow in FRows do
  begin
    if not LRow.IsHidden then
    begin
      LCells := Copy(LRow.Texts);
      SetLength(LCells, FTextCount);
      for LTick in LRow.Ticks do
      begin
        LMark := C_MARK_OFF;
        if LTick then
          LMark := C_MARK_ON;
        LCells := LCells + [LMark];
      end;
      for LField := 0 to High(FDefs) do
      begin
        if not IsOpen(LRow) then
          LCells := LCells + ['']
        else if FDefs[LField].Kind = fkDate then
          LCells := LCells + [LocalDateText(LRow.Values[LField])]
        else
          LCells := LCells + [LRow.Values[LField]];
      end;
      LRows := LRows + [TRecordRow.Create(LRow.ID, LCells)];
    end;
  end;
  FRowGrid.SetRows(LRows, FRowGrid.CurrentID);
end;

// Seçili satırın alanları; satır seçili ya da işaretli değilse boş ve kapalıdır.
procedure TContractTickPanel.ShowFields;
var
  LField: Integer;
  LJson: TJSONObject;
  LRow: TTickRow;
begin
  if FFields = nil then
    Exit;
  LRow := CurrentRow;
  if IsOpen(LRow) then
  begin
    LJson := TJSONObject.Create;
    try
      for LField := 0 to High(FDefs) do
        LJson.AddPair(FDefs[LField].Name, LRow.Values[LField]);
      FFields.LoadRow(LJson);
    finally
      LJson.Free;
    end;
  end
  else
    FFields.LoadRow(nil);
  FFields.Editable := IsOpen(LRow);
end;

procedure TContractTickPanel.TicksChanged;
begin
  ShowRows;
  if Assigned(FOnRowChange) then
    FOnRowChange(Self);
end;

// İşareti kaldırılan satırın değerleri durur: yeniden işaretlenirse geri gelir.
procedure TContractTickPanel.Toggle(ARow: TTickRow; ATick: Integer);
var
  LInGroup: Boolean;
  LRow: TTickRow;
  LTicked: Boolean;
begin
  LTicked := not ARow.Ticks[ATick];
  for LRow in FRows do
  begin
    LInGroup := (ARow.GroupCode <> '') and (LRow.GroupCode = ARow.GroupCode) and not LRow.IsHidden and
      (LTicked or FClearsGroup);
    if ((LRow = ARow) or LInGroup) and (LRow.Ticks[ATick] <> LTicked) then
    begin
      LRow.Ticks[ATick] := LTicked;
      LRow.IsChanged    := True;
    end;
  end;
  TicksChanged;
end;

procedure TContractTickPanel.ToggleAll(ATick: Integer);
var
  LAll: Boolean;
  LRow: TTickRow;
begin
  LAll := True;
  for LRow in FRows do
    LAll := LAll and (LRow.IsHidden or LRow.Ticks[ATick]);
  for LRow in FRows do
  begin
    if not LRow.IsHidden and (LRow.Ticks[ATick] = LAll) then
    begin
      LRow.Ticks[ATick] := not LAll;
      LRow.IsChanged    := True;
    end;
  end;
  TicksChanged;
end;

procedure TContractTickPanel.GridMouseUp(Sender: TObject; AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
var
  LCol: Integer;
  LLine: Integer;
  LTick: Integer;
begin
  FGrid.MouseToCell(AX, AY, LCol, LLine);
  LTick := LCol - FTextCount;
  if (AButton <> TMouseButton.mbLeft) or (LTick < 0) or (LTick >= FTickCount) or (LLine < 0) or not CanLeave then
    Exit;
  // Boş alanda ya da başka satırda bırakılan düğme bir şey değiştirmez.
  if LLine < FGrid.FixedRows then
    ToggleAll(LTick)
  else if (LLine = FGrid.Row) and (CurrentRow <> nil) then
    Toggle(CurrentRow, LTick);
end;

procedure TContractTickPanel.GridKeyPress(Sender: TObject; var Key: Char);
begin
  if (Key <> C_KEY_SPACE) or (FTickCount = 0) or (CurrentRow = nil) or not CanLeave then
    Exit;
  Key := #0;
  Toggle(CurrentRow, C_FIRST_TICK);
end;

procedure TContractTickPanel.RowSelected(Sender: TObject);
begin
  ShowFields;
end;

// Değeri hatalı yazılmış satırdan ayrılınmaz: odak hatalı kutuya gider.
function TContractTickPanel.CanLeave: Boolean;
var
  LMessage: string;
begin
  Result := TryValidate(LMessage);
end;

function TContractTickPanel.TryValidate(out AMessage: string): Boolean;
begin
  AMessage := '';
  Result   := (FFields = nil) or FFields.TryValidate(AMessage);
end;

procedure TContractTickPanel.FieldChanged(Sender: TObject);
var
  LField: Integer;
  LRow: TTickRow;
begin
  LRow := CurrentRow;
  if not IsOpen(LRow) then
    Exit;
  for LField := 0 to High(FDefs) do
    LRow.Values[LField] := FFields.Value(FDefs[LField].Name);
  LRow.IsChanged := True;
  // Yazılmakta olan alanlar yeniden doldurulmaz: yalnızca tablo yenilenir.
  ShowGrid;
  if Assigned(FOnRowChange) then
    FOnRowChange(Self);
end;

function TContractTickPanel.HasChanges: Boolean;
var
  LRow: TTickRow;
begin
  Result := False;
  for LRow in FRows do
    Result := Result or LRow.IsChanged;
end;

procedure TContractTickPanel.FitForm(AForm: TForm);
var
  LArea: TRect;
  LCenter: TPoint;
  LCol: Integer;
  LMissing: Integer;
  LNeed: Integer;
  LRow: TTickRow;
begin
  LMissing := 0;
  FGrid.Canvas.Font.Assign(FGrid.Font);
  for LCol := 0 to FTextCount - 1 do
  begin
    if FTextWidths[LCol] = 0 then
    begin
      LNeed := 0;
      for LRow in FRows do
      begin
        if LCol <= High(LRow.Texts) then
          LNeed := Max(LNeed, FGrid.Canvas.TextWidth(LRow.Texts[LCol]));
      end;
      // Dikey kaydırma çubuğu pencere açılınca belirebilir; yeri ayrılır.
      LMissing := LNeed + MulDiv(C_TEXT_PAD, CurrentPPI, C_BASE_PPI) + GetSystemMetrics(SM_CXVSCROLL) -
        FGrid.ColWidths[LCol];
    end;
  end;
  LArea   := Screen.WorkAreaRect;
  LCenter := LArea.CenterPoint;
  if Application.MainForm <> nil then
  begin
    LArea   := Application.MainForm.Monitor.WorkareaRect;
    LCenter := Application.MainForm.BoundsRect.CenterPoint;
  end;
  AForm.Width  := Min(AForm.Width + Max(0, LMissing), LArea.Width);
  AForm.Height := Min(AForm.Height, LArea.Height);
  // poMainFormCenter, kenara dayalı ana pencerede formu ekrandan taşırır.
  AForm.Position := poDesigned;
  AForm.Left     := Max(LArea.Left, Min(LCenter.X - AForm.Width div 2, LArea.Right - AForm.Width));
  AForm.Top      := Max(LArea.Top, Min(LCenter.Y - AForm.Height div 2, LArea.Bottom - AForm.Height));
end;

end.
