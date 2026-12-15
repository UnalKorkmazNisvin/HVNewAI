unit uEditGrid;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Grids;

type
  /// Giriş formlarında JSON dizisi olarak kayıtla gidip gelen düzenlenebilir tablo (ör. liste tanımının sütunları,
  /// tablonun arama bağlantıları). Sekmenin üstüne düğme şeridi (Satır ekle, Satır sil, Yukarı, Aşağı), altına
  /// TStringGrid konur. Her kolon bir JSON alanıdır; sayı alanlarında boş hücre 0 gider, sayı olmayan hücre
  /// TryGetJson'da reddedilir. Tablodaki sıra = dizideki sıra. Bileşen ve denetimleri forma aittir.
  TEditGrid = class(TComponent)
  strict private
    FFields: TArray<string>;
    FGrid: TStringGrid;
    FNumbers: TArray<string>;
    FOnChange: TNotifyEvent;
    FPage: TTabSheet;
    procedure ButtonClick(Sender: TObject);
    procedure Changed;
    procedure GridSetEditText(Sender: TObject; ACol, ARow: Integer; const Value: string);
    function IsNumberField(const AField: string): Boolean;
    function ToJson(out AJson: string; out ARow: Integer; out ACol: Integer): Boolean;
  public
    /// APage üzerine tablo kurar. AFields: JSON alan adları (kolon sırası); ATitles / AWidths (96 DPI): başlıklar ve
    /// genişlikler; ANumberFields: sayı tutan alanlar; AOnChange: hücre ya da satır değişince çağrılır
    /// (genellikle formun ControlChanged'i).
    class function CreateOn(AOwner: TComponent; APage: TTabSheet; const AFields: array of string;
      const ATitles: array of string; const AWidths: array of Integer; const ANumberFields: array of string;
      AOnChange: TNotifyEvent): TEditGrid; static;
    /// JSON dizisini tabloya yazar; dizi değilse (yeni kayıt, boş metin) tek boş satır kalır.
    procedure LoadJson(const AJson: string);
    /// Boş olmayan satırları JSON dizisine çevirir. Sayı alanında sayı olmayan hücre varsa False döner,
    /// AMessage hatayı söyler; hücre seçilir ve sekmesi açılır.
    function TryGetJson(out AJson: string; out AMessage: string): Boolean;
    /// Hücreleri dolu satır yoksa True.
    function IsEmpty: Boolean;
    /// Tabloyu ve sekmesini öne getirir (ör. "en az bir satır gerekli" hatasında).
    procedure Activate;
    property Grid: TStringGrid read FGrid;
    property Page: TTabSheet read FPage;
  end;

implementation

uses
  System.JSON,
  System.Math,
  System.StrUtils,
  uLocalizer;

const
  // Düğmenin Tag değeri = işlem
  C_ACTION_ADD    = 1;
  C_ACTION_DELETE = 2;
  C_ACTION_UP     = 3;
  C_ACTION_DOWN   = 4;
  C_BAR_HEIGHT    = 36;   // 96 DPI
  C_BUTTON_WIDTH  = 100;
  C_BUTTON_GAP    = 8;
  C_BUTTON_TOP    = 4;
  C_BUTTON_HEIGHT = 28;
  C_ROW_HEIGHT    = 26;
  C_BASE_PPI      = 96;

class function TEditGrid.CreateOn(AOwner: TComponent; APage: TTabSheet; const AFields: array of string;
  const ATitles: array of string; const AWidths: array of Integer; const ANumberFields: array of string;
  AOnChange: TNotifyEvent): TEditGrid;
const
  C_KEYS: array[0..3] of string = ('ScreenEdit.AddRow', 'ScreenEdit.DeleteRow', 'ScreenEdit.MoveUp',
    'ScreenEdit.MoveDown');
  C_TEXTS: array[0..3] of string = ('Add row', 'Delete row', 'Move up', 'Move down');
var
  LBar: TPanel;
  LButton: TButton;
  LIndex: Integer;
  LPPI: Integer;
begin
  Assert(Length(AFields) = Length(ATitles), 'TEditGrid: AFields and ATitles differ in length');
  Assert(Length(AFields) = Length(AWidths), 'TEditGrid: AFields and AWidths differ in length');
  Result := TEditGrid.Create(AOwner);
  Result.FPage     := APage;
  Result.FOnChange := AOnChange;
  SetLength(Result.FFields, Length(AFields));
  for LIndex := 0 to High(AFields) do
    Result.FFields[LIndex] := AFields[LIndex];
  SetLength(Result.FNumbers, Length(ANumberFields));
  for LIndex := 0 to High(ANumberFields) do
    Result.FNumbers[LIndex] := ANumberFields[LIndex];
  LPPI := APage.CurrentPPI;

  LBar := TPanel.Create(AOwner);
  LBar.Parent      := APage;
  LBar.Align       := alTop;
  LBar.Height      := MulDiv(C_BAR_HEIGHT, LPPI, C_BASE_PPI);
  LBar.BevelOuter  := bvNone;
  LBar.ShowCaption := False;
  for LIndex := 0 to High(C_KEYS) do
  begin
    LButton := TButton.Create(AOwner);
    LButton.Parent  := LBar;
    LButton.SetBounds(MulDiv(LIndex * (C_BUTTON_WIDTH + C_BUTTON_GAP), LPPI, C_BASE_PPI),
      MulDiv(C_BUTTON_TOP, LPPI, C_BASE_PPI), MulDiv(C_BUTTON_WIDTH, LPPI, C_BASE_PPI),
      MulDiv(C_BUTTON_HEIGHT, LPPI, C_BASE_PPI));
    LButton.Caption := TLocalizer.Text(C_KEYS[LIndex], C_TEXTS[LIndex]);
    LButton.Tag     := LIndex + 1;
    LButton.OnClick := Result.ButtonClick;
  end;

  Result.FGrid := TStringGrid.Create(AOwner);
  Result.FGrid.Parent           := APage;
  Result.FGrid.Align            := alClient;
  Result.FGrid.ColCount         := Length(AFields);
  Result.FGrid.RowCount         := 2;
  Result.FGrid.FixedCols        := 0;
  Result.FGrid.FixedRows        := 1;
  Result.FGrid.DefaultRowHeight := MulDiv(C_ROW_HEIGHT, LPPI, C_BASE_PPI);
  Result.FGrid.Options          := [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goEditing, goTabs,
    goThumbTracking];
  for LIndex := 0 to High(ATitles) do
  begin
    Result.FGrid.Cells[LIndex, 0]  := ATitles[LIndex];
    Result.FGrid.ColWidths[LIndex] := MulDiv(AWidths[LIndex], LPPI, C_BASE_PPI);
  end;
  Result.FGrid.OnSetEditText := Result.GridSetEditText;
end;

function TEditGrid.IsNumberField(const AField: string): Boolean;
begin
  Result := MatchText(AField, FNumbers);
end;

procedure TEditGrid.Changed;
begin
  if Assigned(FOnChange) then
    FOnChange(FGrid);
end;

procedure TEditGrid.GridSetEditText(Sender: TObject; ACol, ARow: Integer; const Value: string);
begin
  Changed;
end;

procedure TEditGrid.LoadJson(const AJson: string);
var
  LArray: TJSONArray;
  LCol: Integer;
  LItem: TJSONValue;
  LParsed: TJSONValue;
  LRow: Integer;
  LValue: TJSONValue;
begin
  for LRow := FGrid.FixedRows to FGrid.RowCount - 1 do
    FGrid.Rows[LRow].Clear;
  FGrid.RowCount := FGrid.FixedRows + 1;
  LParsed := TJSONObject.ParseJSONValue(AJson);
  try
    if not (LParsed is TJSONArray) then
      Exit;
    LArray := TJSONArray(LParsed);
    FGrid.RowCount := FGrid.FixedRows + Max(1, LArray.Count);
    for LRow := 0 to LArray.Count - 1 do
    begin
      LItem := LArray.Items[LRow];
      if not (LItem is TJSONObject) then
        Continue;
      for LCol := 0 to High(FFields) do
      begin
        LValue := TJSONObject(LItem).GetValue(FFields[LCol]);
        if (LValue <> nil) and not (LValue is TJSONNull) then
          FGrid.Cells[LCol, LRow + FGrid.FixedRows] := LValue.Value;
      end;
    end;
  finally
    LParsed.Free;
  end;
end;

function TEditGrid.ToJson(out AJson: string; out ARow: Integer; out ACol: Integer): Boolean;
var
  LArray: TJSONArray;
  LBlank: Boolean;
  LCol: Integer;
  LItem: TJSONObject;
  LNumber: Integer;
  LRow: Integer;
  LText: string;
begin
  Result := True;
  ARow   := 0;
  ACol   := 0;
  LArray := TJSONArray.Create;
  try
    for LRow := FGrid.FixedRows to FGrid.RowCount - 1 do
    begin
      LBlank := True;
      for LCol := 0 to High(FFields) do
      begin
        if Trim(FGrid.Cells[LCol, LRow]) <> '' then
          LBlank := False;
      end;
      if LBlank then
        Continue;
      LItem := TJSONObject.Create;
      LArray.AddElement(LItem);
      for LCol := 0 to High(FFields) do
      begin
        LText := Trim(FGrid.Cells[LCol, LRow]);
        if IsNumberField(FFields[LCol]) then
        begin
          if LText = '' then
            LText := '0';
          if not TryStrToInt(LText, LNumber) then
          begin
            if Result then
            begin
              ARow := LRow;
              ACol := LCol;
            end;
            Result  := False;
            LNumber := 0;
          end;
          LItem.AddPair(FFields[LCol], TJSONNumber.Create(LNumber));
        end
        else
          LItem.AddPair(FFields[LCol], LText);
      end;
    end;
    AJson := LArray.ToJSON;
  finally
    LArray.Free;
  end;
end;

function TEditGrid.TryGetJson(out AJson: string; out AMessage: string): Boolean;
var
  LCol: Integer;
  LRow: Integer;
begin
  AMessage := '';
  Result   := ToJson(AJson, LRow, LCol);
  if Result then
    Exit;
  AMessage := Format(TLocalizer.Text('ScreenEdit.InvalidNumber', 'Row %d: "%s" is not a whole number.'),
    [LRow, FGrid.Cells[LCol, LRow]]);
  Activate;
  FGrid.Row := LRow;
  FGrid.Col := LCol;
end;

function TEditGrid.IsEmpty: Boolean;
var
  LCol: Integer;
  LRow: Integer;
begin
  Result := True;
  for LRow := FGrid.FixedRows to FGrid.RowCount - 1 do
  begin
    for LCol := 0 to FGrid.ColCount - 1 do
    begin
      if Trim(FGrid.Cells[LCol, LRow]) <> '' then
        Exit(False);
    end;
  end;
end;

procedure TEditGrid.Activate;
begin
  if FPage.PageControl <> nil then
    FPage.PageControl.ActivePage := FPage;
  if FGrid.CanFocus then
    FGrid.SetFocus;
end;

// Satır ekle (seçili satırın altına), sil, yukarı / aşağı taşı.
procedure TEditGrid.ButtonClick(Sender: TObject);
var
  LIndex: Integer;
  LRow: Integer;
  LSwap: TStringList;
  LTarget: Integer;
begin
  LRow := Max(FGrid.Row, FGrid.FixedRows);
  case TComponent(Sender).Tag of
    C_ACTION_ADD:
      begin
        FGrid.RowCount := FGrid.RowCount + 1;
        for LIndex := FGrid.RowCount - 1 downto LRow + 2 do
          FGrid.Rows[LIndex].Assign(FGrid.Rows[LIndex - 1]);
        FGrid.Rows[LRow + 1].Clear;
        FGrid.Row := LRow + 1;
      end;
    C_ACTION_DELETE:
      begin
        for LIndex := LRow to FGrid.RowCount - 2 do
          FGrid.Rows[LIndex].Assign(FGrid.Rows[LIndex + 1]);
        if FGrid.RowCount > FGrid.FixedRows + 1 then
          FGrid.RowCount := FGrid.RowCount - 1
        else
          FGrid.Rows[FGrid.FixedRows].Clear;
      end;
    C_ACTION_UP, C_ACTION_DOWN:
      begin
        if TComponent(Sender).Tag = C_ACTION_UP then
          LTarget := LRow - 1
        else
          LTarget := LRow + 1;
        if (LTarget < FGrid.FixedRows) or (LTarget >= FGrid.RowCount) then
          Exit;
        LSwap := TStringList.Create;
        try
          LSwap.Assign(FGrid.Rows[LRow]);
          FGrid.Rows[LRow].Assign(FGrid.Rows[LTarget]);
          FGrid.Rows[LTarget].Assign(LSwap);
        finally
          LSwap.Free;
        end;
        FGrid.Row := LTarget;
      end;
  end;
  Changed;
end;

end.
