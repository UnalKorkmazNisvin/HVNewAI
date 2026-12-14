unit fScreenDefEdit;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.WinXCtrls,
  Vcl.ComCtrls,
  Vcl.Mask,
  RzEdit,
  RzSpnEdt,
  fBaseEdit,
  fEntityEdit,
  Vcl.Grids;

type
  /// [system].[ScreenDefs] giriş formu: liste ekranı tanımı, sütunları ve seçim kutusu seçenekleri.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmScreenDefEdit = class(TfrmEntityEdit)
    pgcMain: TPageControl;
    tabGeneral: TTabSheet;
    tabSide: TTabSheet;
    tabFilter: TTabSheet;
    tabColumns: TTabSheet;
    tabOptions: TTabSheet;
    lblFieldEntity: TLabel;
    lblFieldTypeValue: TLabel;
    lblFieldTitle: TLabel;
    lblFieldFormID: TLabel;
    lblFieldKeyField: TLabel;
    lblFieldTypeFilter: TLabel;
    lblFieldSideEntity: TLabel;
    lblFieldSideTypeValue: TLabel;
    lblFieldSideTypeField: TLabel;
    lblFieldSideKeyField: TLabel;
    lblFieldSideFilterField: TLabel;
    lblFieldSideCaptionID: TLabel;
    lblFieldSideTitle: TLabel;
    lblFieldFilterField: TLabel;
    lblFieldFilterCaptionID: TLabel;
    lblFieldFilterTitle: TLabel;
    lblFieldFilterLabelSet: TLabel;
    lblFieldFilterEntity: TLabel;
    lblFieldFilterEntityType: TLabel;
    lblFieldFilterDefault: TLabel;
    edtEntity: TEdit;
    spnTypeValue: TRzSpinEdit;
    edtTitle: TEdit;
    lkpFormID: TButtonedEdit;
    edtKeyField: TEdit;
    edtTypeFilter: TEdit;
    edtColumnsJson: TEdit;
    edtOptionsJson: TEdit;
    edtSideEntity: TEdit;
    spnSideTypeValue: TRzSpinEdit;
    edtSideTypeField: TEdit;
    edtSideKeyField: TEdit;
    edtSideFilterField: TEdit;
    spnSideCaptionID: TRzSpinEdit;
    edtSideTitle: TEdit;
    edtFilterField: TEdit;
    spnFilterCaptionID: TRzSpinEdit;
    edtFilterTitle: TEdit;
    edtFilterLabelSet: TEdit;
    edtFilterEntity: TEdit;
    spnFilterEntityType: TRzSpinEdit;
    spnFilterDefault: TRzSpinEdit;
    chkHasLanguage: TCheckBox;
    chkHasSubTypes: TCheckBox;
    chkServerOrder: TCheckBox;
    chkSideFlat: TCheckBox;
    chkFilterApplyToSide: TCheckBox;
  strict private
    /// Sütunlar ve seçim kutusu seçenekleri tabloları (sekmelere gömülü; ilk yüklemede oluşturulur, forma aittir).
    FColumns: TStringGrid;
    FOptions: TStringGrid;
    function CreateGrid(APage: TTabSheet; const ATitles: array of string; const AWidths: array of Integer;
      AGridIndex: Integer): TStringGrid;
    function CheckGrid(AGrid: TStringGrid; APage: TTabSheet; const AFields: array of string;
      out AJson: string; out AMessage: string): Boolean;
    procedure GridButtonClick(Sender: TObject);
    procedure GridSetEditText(Sender: TObject; ACol, ARow: Integer; const Value: string);
    class procedure LoadGrid(AGrid: TStringGrid; const AJson: string; const AFields: array of string); static;
    class function GridToJson(AGrid: TStringGrid; const AFields: array of string; out AJson: string;
      out ARow: Integer; out ACol: Integer): Boolean; static;
  protected
    function EntityName: string; override;
    procedure LoadData; override;
    function ValidateData(out AMessage: string): Boolean; override;
    procedure CollectData; override;
  end;

implementation

{$R *.dfm}

uses
  System.JSON,
  System.Math,
  uLocalizer;

const
  C_ENTITY_NAME = 'screendefs';  // sunucudaki ad (entities uçları)
  // Tabloların JSON alanları (yordamdaki @ColumnsJson / @OptionsJson; GetScreenDefItem ColumnsJson / OptionsJson)
  C_COLUMN_FIELDS: array[0..3] of string = ('FieldName', 'Title', 'Width', 'CaptionID');
  C_OPTION_FIELDS: array[0..2] of string = ('Value', 'CaptionID', 'Text');
  // Düğmenin Tag değeri: tablo (0 sütunlar, 1 seçenekler) * C_GRID_ACTION_STEP + işlem
  C_GRID_ACTION_STEP  = 10;
  C_GRID_ADD          = 1;
  C_GRID_DELETE       = 2;
  C_GRID_UP           = 3;
  C_GRID_DOWN         = 4;
  C_GRID_COLUMNS      = 0;
  C_GRID_OPTIONS      = 1;
  C_GRID_BAR_HEIGHT   = 36;   // 96 DPI
  C_GRID_BUTTON_WIDTH = 100;
  C_GRID_BUTTON_GAP   = 8;
  C_GRID_ROW_HEIGHT   = 26;
  C_BASE_PPI          = 96;

function TfrmScreenDefEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

// Sayı tutan JSON alanları; boş hücre 0 gider.
function IsNumberField(const AField: string): Boolean;
begin
  Result := SameText(AField, 'Width') or SameText(AField, 'CaptionID') or SameText(AField, 'Value');
end;

// Sekmenin üstüne düğme şeridi (Satır ekle, Satır sil, Yukarı, Aşağı), altına düzenlenebilir tablo konur.
function TfrmScreenDefEdit.CreateGrid(APage: TTabSheet; const ATitles: array of string;
  const AWidths: array of Integer; AGridIndex: Integer): TStringGrid;
const
  C_KEYS: array[0..3] of string = ('ScreenEdit.AddRow', 'ScreenEdit.DeleteRow', 'ScreenEdit.MoveUp',
    'ScreenEdit.MoveDown');
  C_TEXTS: array[0..3] of string = ('Add row', 'Delete row', 'Move up', 'Move down');
var
  LBar: TPanel;
  LButton: TButton;
  LIndex: Integer;
begin
  LBar := TPanel.Create(Self);
  LBar.Parent      := APage;
  LBar.Align       := alTop;
  LBar.Height      := MulDiv(C_GRID_BAR_HEIGHT, CurrentPPI, C_BASE_PPI);
  LBar.BevelOuter  := bvNone;
  LBar.ShowCaption := False;
  for LIndex := 0 to High(C_KEYS) do
  begin
    LButton := TButton.Create(Self);
    LButton.Parent  := LBar;
    LButton.SetBounds(MulDiv(LIndex * (C_GRID_BUTTON_WIDTH + C_GRID_BUTTON_GAP), CurrentPPI, C_BASE_PPI),
      MulDiv(4, CurrentPPI, C_BASE_PPI), MulDiv(C_GRID_BUTTON_WIDTH, CurrentPPI, C_BASE_PPI),
      MulDiv(28, CurrentPPI, C_BASE_PPI));
    LButton.Caption := TLocalizer.Text(C_KEYS[LIndex], C_TEXTS[LIndex]);
    LButton.Tag     := AGridIndex * C_GRID_ACTION_STEP + LIndex + 1;
    LButton.OnClick := GridButtonClick;
  end;
  Result := TStringGrid.Create(Self);
  Result.Parent           := APage;
  Result.Align            := alClient;
  Result.ColCount         := Length(ATitles);
  Result.RowCount         := 2;
  Result.FixedCols        := 0;
  Result.FixedRows        := 1;
  Result.DefaultRowHeight := MulDiv(C_GRID_ROW_HEIGHT, CurrentPPI, C_BASE_PPI);
  Result.Options          := [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goEditing, goTabs,
    goThumbTracking];
  for LIndex := 0 to High(ATitles) do
  begin
    Result.Cells[LIndex, 0]  := ATitles[LIndex];
    Result.ColWidths[LIndex] := MulDiv(AWidths[LIndex], CurrentPPI, C_BASE_PPI);
  end;
  Result.OnSetEditText := GridSetEditText;
end;

procedure TfrmScreenDefEdit.LoadData;
begin
  inherited;
  if FColumns = nil then
  begin
    FColumns := CreateGrid(tabColumns, [TLocalizer.Text('ScreenEdit.FieldName', 'Field name'),
      TLocalizer.Text('ScreenEdit.Title', 'Title'), TLocalizer.Text('ScreenEdit.Width', 'Width'),
      TLocalizer.Text('ScreenEdit.CaptionID', 'Caption ID')], [160, 200, 70, 90], C_GRID_COLUMNS);
    FOptions := CreateGrid(tabOptions, [TLocalizer.Text('ScreenEdit.Value', 'Value'),
      TLocalizer.Text('ScreenEdit.CaptionID', 'Caption ID'), TLocalizer.Text('ScreenEdit.Text', 'Text')],
      [90, 90, 250], C_GRID_OPTIONS);
  end;
  LoadGrid(FColumns, edtColumnsJson.Text, C_COLUMN_FIELDS);
  LoadGrid(FOptions, edtOptionsJson.Text, C_OPTION_FIELDS);
end;

// JSON dizisini tabloya yazar; dizi değilse (yeni kayıt) tek boş satır kalır.
class procedure TfrmScreenDefEdit.LoadGrid(AGrid: TStringGrid; const AJson: string; const AFields: array of string);
var
  LArray: TJSONArray;
  LCol: Integer;
  LItem: TJSONValue;
  LParsed: TJSONValue;
  LRow: Integer;
  LValue: TJSONValue;
begin
  for LRow := AGrid.FixedRows to AGrid.RowCount - 1 do
    AGrid.Rows[LRow].Clear;
  AGrid.RowCount := AGrid.FixedRows + 1;
  LParsed := TJSONObject.ParseJSONValue(AJson);
  try
    if not (LParsed is TJSONArray) then
      Exit;
    LArray := TJSONArray(LParsed);
    AGrid.RowCount := AGrid.FixedRows + Max(1, LArray.Count);
    for LRow := 0 to LArray.Count - 1 do
    begin
      LItem := LArray.Items[LRow];
      if not (LItem is TJSONObject) then
        Continue;
      for LCol := 0 to High(AFields) do
      begin
        LValue := TJSONObject(LItem).GetValue(AFields[LCol]);
        if (LValue <> nil) and not (LValue is TJSONNull) then
          AGrid.Cells[LCol, LRow + AGrid.FixedRows] := LValue.Value;
      end;
    end;
  finally
    LParsed.Free;
  end;
end;

// Tablonun boş olmayan satırlarını JSON dizisine çevirir. Sayı alanında sayı olmayan ilk hücre ARow / ACol'de
// döner (Result = False); boş sayı hücresi 0 gider.
class function TfrmScreenDefEdit.GridToJson(AGrid: TStringGrid; const AFields: array of string;
  out AJson: string; out ARow: Integer; out ACol: Integer): Boolean;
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
    for LRow := AGrid.FixedRows to AGrid.RowCount - 1 do
    begin
      LBlank := True;
      for LCol := 0 to High(AFields) do
      begin
        if Trim(AGrid.Cells[LCol, LRow]) <> '' then
          LBlank := False;
      end;
      if LBlank then
        Continue;
      LItem := TJSONObject.Create;
      LArray.AddElement(LItem);
      for LCol := 0 to High(AFields) do
      begin
        LText := Trim(AGrid.Cells[LCol, LRow]);
        if IsNumberField(AFields[LCol]) then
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
          LItem.AddPair(AFields[LCol], TJSONNumber.Create(LNumber));
        end
        else
          LItem.AddPair(AFields[LCol], LText);
      end;
    end;
    AJson := LArray.ToJSON;
  finally
    LArray.Free;
  end;
end;

// Hatalı hücre seçilir ve sekmesi açılır.
function TfrmScreenDefEdit.CheckGrid(AGrid: TStringGrid; APage: TTabSheet; const AFields: array of string;
  out AJson: string; out AMessage: string): Boolean;
var
  LCol: Integer;
  LRow: Integer;
begin
  AMessage := '';
  Result   := GridToJson(AGrid, AFields, AJson, LRow, LCol);
  if Result then
    Exit;
  AMessage := Format(TLocalizer.Text('ScreenEdit.InvalidNumber', 'Row %d: "%s" is not a whole number.'),
    [LRow, AGrid.Cells[LCol, LRow]]);
  pgcMain.ActivePage := APage;
  AGrid.Row := LRow;
  AGrid.Col := LCol;
  if AGrid.CanFocus then
    AGrid.SetFocus;
end;

function TfrmScreenDefEdit.ValidateData(out AMessage: string): Boolean;
var
  LJson: string;
begin
  Result := inherited ValidateData(AMessage);
  if Result and (FColumns <> nil) then
  begin
    Result := CheckGrid(FColumns, tabColumns, C_COLUMN_FIELDS, LJson, AMessage);
    if Result and (LJson = '[]') then
    begin
      AMessage := TLocalizer.Text('ScreenEdit.NoColumns', 'At least one column is required.');
      pgcMain.ActivePage := tabColumns;
      Result := False;
    end;
  end;
  if Result and (FOptions <> nil) then
    Result := CheckGrid(FOptions, tabOptions, C_OPTION_FIELDS, LJson, AMessage);
end;

// Kaydetmeden önce tablolar JSON olarak gizli kutulara yazılır; kayıtla birlikte gider.
procedure TfrmScreenDefEdit.CollectData;
var
  LCol: Integer;
  LJson: string;
  LRow: Integer;
begin
  if (FColumns <> nil) and GridToJson(FColumns, C_COLUMN_FIELDS, LJson, LRow, LCol) then
    edtColumnsJson.Text := LJson;
  if (FOptions <> nil) and GridToJson(FOptions, C_OPTION_FIELDS, LJson, LRow, LCol) then
    edtOptionsJson.Text := LJson;
  inherited;
end;

procedure TfrmScreenDefEdit.GridSetEditText(Sender: TObject; ACol, ARow: Integer; const Value: string);
begin
  ControlChanged(Sender);
end;

// Satır ekle (seçili satırın altına), sil, yukarı / aşağı taşı.
procedure TfrmScreenDefEdit.GridButtonClick(Sender: TObject);
var
  LGrid: TStringGrid;
  LIndex: Integer;
  LRow: Integer;
  LSwap: TStringList;
  LTarget: Integer;
begin
  if TComponent(Sender).Tag div C_GRID_ACTION_STEP = C_GRID_OPTIONS then
    LGrid := FOptions
  else
    LGrid := FColumns;
  if LGrid = nil then
    Exit;
  LRow := Max(LGrid.Row, LGrid.FixedRows);
  case TComponent(Sender).Tag mod C_GRID_ACTION_STEP of
    C_GRID_ADD:
      begin
        LGrid.RowCount := LGrid.RowCount + 1;
        for LIndex := LGrid.RowCount - 1 downto LRow + 2 do
          LGrid.Rows[LIndex].Assign(LGrid.Rows[LIndex - 1]);
        LGrid.Rows[LRow + 1].Clear;
        LGrid.Row := LRow + 1;
      end;
    C_GRID_DELETE:
      begin
        for LIndex := LRow to LGrid.RowCount - 2 do
          LGrid.Rows[LIndex].Assign(LGrid.Rows[LIndex + 1]);
        if LGrid.RowCount > LGrid.FixedRows + 1 then
          LGrid.RowCount := LGrid.RowCount - 1
        else
          LGrid.Rows[LGrid.FixedRows].Clear;
      end;
    C_GRID_UP, C_GRID_DOWN:
      begin
        if TComponent(Sender).Tag mod C_GRID_ACTION_STEP = C_GRID_UP then
          LTarget := LRow - 1
        else
          LTarget := LRow + 1;
        if (LTarget < LGrid.FixedRows) or (LTarget >= LGrid.RowCount) then
          Exit;
        LSwap := TStringList.Create;
        try
          LSwap.Assign(LGrid.Rows[LRow]);
          LGrid.Rows[LRow].Assign(LGrid.Rows[LTarget]);
          LGrid.Rows[LTarget].Assign(LSwap);
        finally
          LSwap.Free;
        end;
        LGrid.Row := LTarget;
      end;
  end;
  ControlChanged(LGrid);
end;

end.
