unit uContractSharePanel;

interface

uses
  System.Classes,
  System.Generics.Collections,
  System.JSON,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.Grids,
  Vcl.StdCtrls,
  uContractTexts,
  uFieldPanel,
  uRecordGrid;

type
  /// Listedeki operatör ve kontrattaki paylaşımı. Tarihler sunucu biçimindedir; boş tarih kontratın tarihidir.
  TContractShareRow = class
  public
    OperatorID: Integer;
    OperatorName: string;
    /// C_JOINT_GROUP operatörlerinden biri.
    IsJoint: Boolean;
    IsShared: Boolean;
    IsExporting: Boolean;
    SharingID: Integer;
    DateFrom: string;
    DateTo: string;
    SalesFrom: string;
    SalesTo: string;
    Remarks: string;
    /// Kayıtlı paylaşımın sürümü; paylaşım yoksa boş.
    RowVersion: string;
    IsChanged: Boolean;
    procedure ReadFrom(AItem: TJSONObject);
    function ToJson: TJSONObject;
  end;

  /// Kontratı paylaşan operatörler (fContractEdit): eski kontrat girişindeki gibi bütün operatörler listededir,
  /// paylaşılanlar işaretlidir. Status ve Export kutuları tıklanarak (Status ayrıca boşluk tuşuyla) değişir; seçili
  /// operatörün paylaşım şekli, tarihleri ve notu alttaki alanlardadır. Kontratın kendi operatörü listede yoktur.
  /// Ortak operatörlerden (C_JOINT_GROUP) birinde işaretlenen kutu diğerlerinde de işaretlenir; kaldırmak tek
  /// operatör içindir.
  TContractSharePanel = class(TPanel)
  strict private
    FFields: TFieldPanel;
    FGrid: TDrawGrid;
    FOnRowChange: TNotifyEvent;
    FOperatorID: Integer;
    FRowGrid: TRecordGrid;
    FRows: TObjectList<TContractShareRow>;
    FSharings: TArray<TFieldChoice>;
    FTitle: TLabel;
    function CanLeave: Boolean;
    procedure FieldChanged(Sender: TObject);
    procedure GridKeyPress(Sender: TObject; var Key: Char);
    procedure GridMouseUp(Sender: TObject; AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
    procedure JoinShares(ARow: TContractShareRow; AExport: Boolean);
    procedure MarkChanged(ARow: TContractShareRow);
    function RowOf(AOperatorID: Integer): TContractShareRow;
    procedure RowSelected(Sender: TObject);
    function SharingName(ASharingID: Integer): string;
    procedure ShowFields;
    procedure ShowRows;
    procedure ToggleExport(ARow: TContractShareRow);
    procedure ToggleShare(ARow: TContractShareRow);
  protected
    procedure Resize; override;
  public
    /// Panelin sahibi AOwner'dır (form). AOnChange: kullanıcı bir paylaşımı değiştirince.
    constructor CreateIn(AOwner: TComponent; AParent: TWinControl; AOnChange: TNotifyEvent);
    destructor Destroy; override;
    /// AChoices: kontrat ekranının seçim listeleri; AShares: kontratın paylaşımları (contractshares), yeni kontratta
    /// nil. Paylaşan operatörler listenin başındadır.
    procedure Load(const AChoices: TArray<TContractChoice>; AShares: TObjectList<TJSONObject>);
    /// Kontratın operatörü; listeden çıkar.
    procedure SetOperator(AOperatorID: Integer);
    /// Yeni kontratın önerisi: yalnızca bu operatörler (virgüllü numaralar) işaretlenir.
    procedure CheckOperators(const AOperatorIDs: string);
    function TryValidate(out AMessage: string): Boolean;
    /// Değişen paylaşımlar (Sql\093 SetContractShares). Yeni kontratta işaretlilerin hepsi; kayıtlı kontratta
    /// değişen yoksa boş metin.
    function ChangesJson(AIsNew: Boolean): string;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  uJsonHelper,
  uLocalizer,
  uNavPane;

const
  C_CAP_OPERATOR   = 10035;   // Tour Operator (Tur Operatörü)
  C_CAP_STATUS     = 10306;   // Status (Durum)
  C_CAP_SHARING    = 14319;   // Sharing (Paylaşım)
  C_CAP_EXPORT     = 12985;   // Export
  C_CAP_USAGE      = 11352;   // Usage (Kullanım)
  C_CAP_DATE_FROM  = 10747;   // Date From (Başlama Tarihi)
  C_CAP_DATE_TO    = 10748;   // Date To (Bitiş Tarihi)
  C_CAP_SALES_FROM = 22320;   // Sales Start Date (Satış Başlama)
  C_CAP_SALES_TO   = 22321;   // Sales End Date (Satış Bitiş)
  C_CAP_NOTES      = 10243;   // Notes (Notlar)
  C_KIND_OPERATOR  = 'Operator';
  C_KIND_SHARING   = 'Sharing';
  C_FIELD_SHARING  = 'SharingID';
  C_FIELD_FROM     = 'DateFrom';
  C_FIELD_TO       = 'DateTo';
  C_FIELD_SALES    = 'SalesFrom';
  C_FIELD_SALES_TO = 'SalesTo';
  C_FIELD_REMARKS  = 'Remarks';
  C_FIELD_EXPORT   = 'IsExporting';
  C_FIELD_OPERATOR = 'OperatorID';
  C_FIELD_VERSION  = 'RowVersion';
  C_SHARING_SHARED = 14319;   // yeni paylaşımın şekli (Sql\093 varsayılanı)
  C_COL_STATUS     = 1;
  C_COL_EXPORT     = 3;
  C_COL_COUNT      = 9;
  C_MARK_ON        = #$2611;  // işaretli kutu
  C_MARK_OFF       = #$2610;  // boş kutu
  C_KEY_SPACE      = ' ';
  C_FLAG_ON        = 1;
  C_NO_ID          = 0;
  C_BASE_PPI       = 96;
  C_MARGIN         = 12;
  C_TITLE_HEIGHT   = 24;
  C_ROW_HEIGHT     = 26;
  C_MAX_REMARKS    = 200;

{ TContractShareRow }

procedure TContractShareRow.ReadFrom(AItem: TJSONObject);
begin
  IsShared    := True;
  IsExporting := TJsonHelper.Int(AItem, C_FIELD_EXPORT) = C_FLAG_ON;
  SharingID   := TJsonHelper.Int(AItem, C_FIELD_SHARING);
  DateFrom    := TJsonHelper.Str(AItem, C_FIELD_FROM);
  DateTo      := TJsonHelper.Str(AItem, C_FIELD_TO);
  SalesFrom   := TJsonHelper.Str(AItem, C_FIELD_SALES);
  SalesTo     := TJsonHelper.Str(AItem, C_FIELD_SALES_TO);
  Remarks     := TJsonHelper.Str(AItem, C_FIELD_REMARKS);
  RowVersion  := TJsonHelper.Str(AItem, C_FIELD_VERSION);
end;

function TContractShareRow.ToJson: TJSONObject;
var
  LVersion: Int64;
begin
  Result := TJSONObject.Create;
  Result.AddPair(C_FIELD_OPERATOR, TJSONNumber.Create(OperatorID));
  Result.AddPair('IsShared', TJSONNumber.Create(Ord(IsShared)));
  Result.AddPair(C_FIELD_SHARING, TJSONNumber.Create(SharingID));
  Result.AddPair(C_FIELD_EXPORT, TJSONNumber.Create(Ord(IsExporting)));
  Result.AddPair(C_FIELD_FROM, DateFrom);
  Result.AddPair(C_FIELD_TO, DateTo);
  Result.AddPair(C_FIELD_SALES, SalesFrom);
  Result.AddPair(C_FIELD_SALES_TO, SalesTo);
  Result.AddPair(C_FIELD_REMARKS, Remarks);
  if TryStrToInt64(RowVersion, LVersion) then
    Result.AddPair(C_FIELD_VERSION, TJSONNumber.Create(LVersion));
end;

{ TContractSharePanel }

constructor TContractSharePanel.CreateIn(AOwner: TComponent; AParent: TWinControl; AOnChange: TNotifyEvent);
begin
  inherited Create(AOwner);
  FRows        := TObjectList<TContractShareRow>.Create(True);
  FOnRowChange := AOnChange;
  BevelOuter   := bvNone;
  ShowCaption  := False;
  Parent       := AParent;
  Align        := alClient;
  TNavPane.ColorPanel(Self, C_NAV_COLOR_CONTENT);

  FTitle := TLabel.Create(Self);
  FTitle.Parent        := Self;
  FTitle.AutoSize      := False;
  FTitle.ShowAccelChar := False;
  FTitle.Font.Color    := C_NAV_COLOR_SUBTLE;
  FTitle.Caption       := TLocalizer.Caption(C_CAP_SHARING, 'Sharing') + ' | ' +
    TLocalizer.Text('Contracts.ShareDatesHint', 'An empty date is the date of the contract.');

  FGrid := TDrawGrid.Create(Self);
  FGrid.Parent           := Self;
  FGrid.BorderStyle      := bsNone;
  FGrid.FixedCols        := 0;
  FGrid.ColCount         := C_COL_COUNT;
  FGrid.DefaultDrawing   := False;
  FGrid.DefaultRowHeight := MulDiv(C_ROW_HEIGHT, CurrentPPI, C_BASE_PPI);
  FGrid.Options          := [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking];
  FGrid.OnKeyPress       := GridKeyPress;
  FGrid.OnMouseUp        := GridMouseUp;
  FRowGrid := TRecordGrid.CreateFor(FGrid, [TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'),
    TLocalizer.Caption(C_CAP_STATUS, 'Status'), TLocalizer.Caption(C_CAP_USAGE, 'Usage'),
    TLocalizer.Caption(C_CAP_EXPORT, 'Export'), TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'),
    TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'), TLocalizer.Caption(C_CAP_SALES_FROM, 'Sales Start Date'),
    TLocalizer.Caption(C_CAP_SALES_TO, 'Sales End Date'), TLocalizer.Caption(C_CAP_NOTES, 'Notes')],
    [210, 60, 100, 60, 105, 95, 105, 95, 0], []);
  FRowGrid.OnLeave  := CanLeave;
  FRowGrid.OnSelect := RowSelected;

  FFields := TFieldPanel.CreateIn(Self, Self, alBottom, FieldChanged);
  FFields.Add(C_FIELD_SHARING, TLocalizer.Caption(C_CAP_USAGE, 'Usage'), fkChoice, 152);
  FFields.Add(C_FIELD_FROM, TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'), fkDate, 105);
  FFields.Add(C_FIELD_TO, TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'), fkDate, 105);
  FFields.Add(C_FIELD_SALES, TLocalizer.Caption(C_CAP_SALES_FROM, 'Sales Start Date'), fkDate, 105);
  FFields.Add(C_FIELD_SALES_TO, TLocalizer.Caption(C_CAP_SALES_TO, 'Sales End Date'), fkDate, 105);
  FFields.Add(C_FIELD_REMARKS, TLocalizer.Caption(C_CAP_NOTES, 'Notes'), fkText, 604, C_MAX_REMARKS);
  FFields.Arrange;
  Resize;
end;

destructor TContractSharePanel.Destroy;
begin
  FOnRowChange := nil;
  FreeAndNil(FRows);
  inherited;
end;

procedure TContractSharePanel.Resize;
var
  LLeft: Integer;
  LTitle: Integer;
begin
  inherited;
  // Alanlar kurulmadan önce de çağrılır.
  if FFields = nil then
    Exit;
  LLeft  := MulDiv(C_MARGIN, CurrentPPI, C_BASE_PPI);
  LTitle := MulDiv(C_TITLE_HEIGHT, CurrentPPI, C_BASE_PPI);
  FTitle.SetBounds(LLeft, 0, ClientWidth - 2 * LLeft, LTitle);
  FGrid.SetBounds(LLeft, LTitle, ClientWidth - 2 * LLeft, ClientHeight - LTitle - FFields.Height);
  FRowGrid.SizeColumns;
end;

procedure TContractSharePanel.Load(const AChoices: TArray<TContractChoice>; AShares: TObjectList<TJSONObject>);
var
  LChoice: TContractChoice;
  LRow: TContractShareRow;
  LShare: TJSONObject;
begin
  FRows.Clear;
  FSharings := nil;
  if AShares <> nil then
  begin
    for LShare in AShares do
    begin
      LRow := TContractShareRow.Create;
      FRows.Add(LRow);
      LRow.OperatorID   := TJsonHelper.Int(LShare, C_FIELD_OPERATOR);
      LRow.OperatorName := TJsonHelper.Str(LShare, 'OperatorName');
      LRow.ReadFrom(LShare);
    end;
  end;
  for LChoice in AChoices do
  begin
    if LChoice.Kind = C_KIND_SHARING then
      FSharings := FSharings + [TFieldChoice.Create(LChoice.ID, LChoice.Name)]
    else if (LChoice.Kind = C_KIND_OPERATOR) and (RowOf(LChoice.ID) = nil) then
    begin
      LRow := TContractShareRow.Create;
      FRows.Add(LRow);
      LRow.OperatorID   := LChoice.ID;
      LRow.OperatorName := LChoice.Name;
    end;
  end;
  for LRow in FRows do
    LRow.IsJoint := OperatorGroup(AChoices, LRow.OperatorID) = C_JOINT_GROUP;
  FFields.SetChoices(C_FIELD_SHARING, FSharings);
  ShowRows;
  ShowFields;
end;

procedure TContractSharePanel.SetOperator(AOperatorID: Integer);
var
  LCurrent: Integer;
begin
  if AOperatorID = FOperatorID then
    Exit;
  FOperatorID := AOperatorID;
  LCurrent    := FRowGrid.CurrentID;
  ShowRows;
  // Seçili operatör listeden çıktıysa alanları da boşalır.
  if FRowGrid.CurrentID <> LCurrent then
    ShowFields;
end;

procedure TContractSharePanel.CheckOperators(const AOperatorIDs: string);
var
  LList: string;
  LRow: TContractShareRow;
begin
  LList := ',' + AOperatorIDs + ',';
  for LRow in FRows do
  begin
    if LRow.IsShared <> LList.Contains(',' + IntToStr(LRow.OperatorID) + ',') then
      ToggleShare(LRow);
  end;
  ShowRows;
  ShowFields;
end;

function TContractSharePanel.RowOf(AOperatorID: Integer): TContractShareRow;
var
  LRow: TContractShareRow;
begin
  Result := nil;
  for LRow in FRows do
  begin
    if LRow.OperatorID = AOperatorID then
      Result := LRow;
  end;
end;

function TContractSharePanel.SharingName(ASharingID: Integer): string;
var
  LSharing: TFieldChoice;
begin
  Result := '';
  for LSharing in FSharings do
  begin
    if LSharing.ID = ASharingID then
      Result := LSharing.Name;
  end;
end;

procedure TContractSharePanel.ShowRows;
var
  LCells: TArray<string>;
  LRow: TContractShareRow;
  LRows: TArray<TRecordRow>;
begin
  LRows := nil;
  for LRow in FRows do
  begin
    if LRow.OperatorID <> FOperatorID then
    begin
      LCells := [LRow.OperatorName, C_MARK_OFF, '', C_MARK_OFF];
      if LRow.IsShared then
        LCells := [LRow.OperatorName, C_MARK_ON, SharingName(LRow.SharingID), C_MARK_OFF,
          LocalDateText(LRow.DateFrom), LocalDateText(LRow.DateTo), LocalDateText(LRow.SalesFrom),
          LocalDateText(LRow.SalesTo), LRow.Remarks];
      if LRow.IsShared and LRow.IsExporting then
        LCells[C_COL_EXPORT] := C_MARK_ON;
      LRows := LRows + [TRecordRow.Create(LRow.OperatorID, LCells)];
    end;
  end;
  FRowGrid.SetRows(LRows, FRowGrid.CurrentID);
end;

// Seçili operatörün alanları; paylaşılmıyorsa boş ve kapalıdır.
procedure TContractSharePanel.ShowFields;
var
  LJson: TJSONObject;
  LRow: TContractShareRow;
begin
  LRow := RowOf(FRowGrid.CurrentID);
  if (LRow <> nil) and LRow.IsShared then
  begin
    LJson := LRow.ToJson;
    try
      FFields.LoadRow(LJson);
    finally
      LJson.Free;
    end;
  end
  else
    FFields.LoadRow(nil);
  FFields.Editable := (LRow <> nil) and LRow.IsShared;
end;

procedure TContractSharePanel.MarkChanged(ARow: TContractShareRow);
begin
  ARow.IsChanged := True;
  if Assigned(FOnRowChange) then
    FOnRowChange(Self);
end;

// İşareti kaldırılan paylaşımın değerleri durur: yeniden işaretlenirse geri gelir.
procedure TContractSharePanel.ToggleShare(ARow: TContractShareRow);
begin
  ARow.IsShared := not ARow.IsShared;
  if ARow.SharingID = C_NO_ID then
  begin
    ARow.SharingID   := C_SHARING_SHARED;
    ARow.IsExporting := True;
  end;
  MarkChanged(ARow);
end;

procedure TContractSharePanel.ToggleExport(ARow: TContractShareRow);
begin
  if ARow.IsShared then
  begin
    ARow.IsExporting := not ARow.IsExporting;
    MarkChanged(ARow);
  end;
end;

// Eski ekranın ortak işaretlemesi: açılan paylaşım ya da export diğer ortak operatörlerde de açılır.
procedure TContractSharePanel.JoinShares(ARow: TContractShareRow; AExport: Boolean);
var
  LRow: TContractShareRow;
begin
  if not ARow.IsJoint or not ARow.IsShared or (AExport and not ARow.IsExporting) then
    Exit;
  for LRow in FRows do
  begin
    if LRow.IsJoint and (LRow.OperatorID <> FOperatorID) then
    begin
      if not AExport and not LRow.IsShared then
        ToggleShare(LRow);
      if AExport and not LRow.IsExporting then
        ToggleExport(LRow);
    end;
  end;
end;

procedure TContractSharePanel.GridMouseUp(Sender: TObject; AButton: TMouseButton; AShift: TShiftState; AX,
  AY: Integer);
var
  LCol: Integer;
  LLine: Integer;
  LRow: TContractShareRow;
begin
  FGrid.MouseToCell(AX, AY, LCol, LLine);
  LRow := RowOf(FRowGrid.CurrentID);
  // Başlık, boş alan ya da başka satırda bırakılan düğme bir şey değiştirmez.
  if (AButton <> TMouseButton.mbLeft) or (LLine < FGrid.FixedRows) or (LLine <> FGrid.Row) or (LRow = nil) or
    not (LCol in [C_COL_STATUS, C_COL_EXPORT]) or not CanLeave then
    Exit;
  if LCol = C_COL_STATUS then
    ToggleShare(LRow)
  else
    ToggleExport(LRow);
  JoinShares(LRow, LCol = C_COL_EXPORT);
  ShowRows;
  ShowFields;
end;

procedure TContractSharePanel.GridKeyPress(Sender: TObject; var Key: Char);
var
  LRow: TContractShareRow;
begin
  LRow := RowOf(FRowGrid.CurrentID);
  if (Key <> C_KEY_SPACE) or (LRow = nil) or not CanLeave then
    Exit;
  Key := #0;
  ToggleShare(LRow);
  JoinShares(LRow, False);
  ShowRows;
  ShowFields;
end;

procedure TContractSharePanel.RowSelected(Sender: TObject);
begin
  ShowFields;
end;

// Tarihi hatalı yazılmış operatörden ayrılınmaz, işareti de değişmez: odak hatalı kutuya gider.
function TContractSharePanel.CanLeave: Boolean;
var
  LMessage: string;
begin
  Result := FFields.TryValidate(LMessage);
end;

function TContractSharePanel.TryValidate(out AMessage: string): Boolean;
begin
  Result := FFields.TryValidate(AMessage);
end;

procedure TContractSharePanel.FieldChanged(Sender: TObject);
var
  LRow: TContractShareRow;
begin
  LRow := RowOf(FRowGrid.CurrentID);
  if (LRow = nil) or not LRow.IsShared then
    Exit;
  LRow.SharingID := FFields.ChoiceID(C_FIELD_SHARING);
  LRow.DateFrom  := FFields.Value(C_FIELD_FROM);
  LRow.DateTo    := FFields.Value(C_FIELD_TO);
  LRow.SalesFrom := FFields.Value(C_FIELD_SALES);
  LRow.SalesTo   := FFields.Value(C_FIELD_SALES_TO);
  LRow.Remarks   := FFields.Value(C_FIELD_REMARKS);
  MarkChanged(LRow);
  ShowRows;
end;

function TContractSharePanel.ChangesJson(AIsNew: Boolean): string;
var
  LIncluded: Boolean;
  LItems: TJSONArray;
  LRow: TContractShareRow;
begin
  Result := '';
  LItems := TJSONArray.Create;
  try
    for LRow in FRows do
    begin
      LIncluded := LRow.IsShared;
      if not AIsNew then
        LIncluded := LRow.IsChanged and (LRow.IsShared or (LRow.RowVersion <> ''));
      // Kontratın yeni operatörünün paylaşımını sunucu kaldırır (Sql\093 CrudContracts).
      if LIncluded and (LRow.OperatorID <> FOperatorID) then
        LItems.AddElement(LRow.ToJson);
    end;
    if AIsNew or (LItems.Count > 0) then
      Result := LItems.ToJSON;
  finally
    LItems.Free;
  end;
end;

end.
