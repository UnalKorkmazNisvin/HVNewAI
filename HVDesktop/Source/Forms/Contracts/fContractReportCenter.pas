unit fContractReportCenter;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Grids,
  uContractTexts,
  uRecordGrid;

type
  /// Raporun bir süzgeci ya da kolonu (Sql\147 ve Sql\156 'Filter' ve 'Column' satırları).
  TReportField = record
    ReportID: Integer;
    Code: string;
    Name: string;
    /// Süzgeçte seçim listesinin türü ya da Date; kolonda T metin, D tarih, G metin ya da gün,
    /// N sayı, A tutar, P yüzde.
    Format: string;
    Width: Integer;
    IsRequired: Boolean;
    /// Süzgecin ilk değeri: [1,2] ya da yyyy-mm-dd; boş olabilir.
    Value: string;
    /// Aynı süzgeç başka raporda da varsa değeri korunur; ilk değeri farklı olan ayrı süzgeçtir.
    function Key: string;
  end;

  TReportInfo = record
    ID: Integer;
    Name: string;
    GroupName: string;
    /// Basılan çıktısı var (uReportPrint).
    HasPrint: Boolean;
  end;

  /// Kontrat Raporları (10248; Sql\147) ve Turlar'ın kontrol ekranlarıyla raporları (Sql\156): solda gruplu rapor
  /// listesi, sağda seçili raporun süzgeçleri ve satırları. Formun tek raporu varsa liste gizlenir ve rapor
  /// kendiliğinden çalışır.
  /// Raporları, süzgeçlerini ve kolonlarını sunucu tanımlar; ekran rapora özel bir şey bilmez. Kontratlar ekranından
  /// açılan rapor penceresi (fContractReports, Sql\117) bundan ayrıdır.
  /// Tag = FormID.
  TfrmContractReportCenter = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    btnRefresh: TButton;
    grdReports: TDrawGrid;
    splReports: TSplitter;
    pnlReport: TPanel;
    pnlFilter: TPanel;
    pnlButtons: TPanel;
    lblReport: TLabel;
    lblCount: TLabel;
    btnPrint: TButton;
    btnShow: TButton;
    btnExcel: TButton;
    grdRows: TDrawGrid;
    procedure btnExcelClick(Sender: TObject);
    procedure btnPrintClick(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnShowClick(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure splReportsMoved(Sender: TObject);
  strict private
    FEntity: string;
    /// Turlarda raporların formu (Sql\156 @Type); kontratlarda kullanılmaz.
    FTypeValue: Integer;
    /// Süzgeç kutuları; sırası FFilters ile aynıdır.
    FBoxes: TObjectList<TWinControl>;
    /// Numarası verilen türün seçenekleri (Kind -> liste).
    FChoices: TObjectDictionary<string, TList<TContractChoice>>;
    FColumns: TArray<TReportField>;
    FFields: TList<TReportField>;
    FFilterDefs: TList<TReportField>;
    FFilters: TArray<TReportField>;
    FLabels: TObjectList<TLabel>;
    FPending: Integer;
    /// Hücrelerin sunucudan gelen değerleri (Excel için) ve satır türleri; satırın numarası sırası + 1'dir.
    FRawRows: TArray<TArray<string>>;
    FReportGrid: TRecordGrid;
    FReportID: Integer;
    FReports: TArray<TReportInfo>;
    /// Son istenen raporun sırası: arada başka rapor seçildiyse eski yanıt atılır.
    FRequestNo: Integer;
    FRowGrid: TRecordGrid;
    FRowKinds: TArray<Integer>;
    /// Süzgeçlerin değerleri (TReportField.Key -> JSON metni ya da tarih).
    FValues: TDictionary<string, string>;
    procedure AddFilterBox(AIndex: Integer);
    procedure ArrangeFilters;
    function CellText(const AColumn: TReportField; const AValue: string): string;
    procedure DateChanged(Sender: TObject);
    procedure TextChanged(Sender: TObject);
    procedure DefinitionsLoaded(const AJson: string; const AError: string);
    function FilterCaption(const AFilter: TReportField): string;
    function FiltersJson(AIsPrint: Boolean): string;
    function HasRequired: Boolean;
    procedure ListButtonClick(Sender: TObject);
    procedure LoadDefinitions;
    procedure PrintDone(const AFileName: string; const AError: string);
    function ReportRequests(AIsPrint: Boolean): TArray<string>;
    procedure ReportSelected(Sender: TObject);
    procedure RowColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
    procedure RowsLoaded(const APages: TArray<string>; const AError: string);
    procedure SelectReport(AReportID: Integer);
    function SelectedIDs(const AFilter: TReportField): TArray<Integer>;
    procedure Setup(const AEntity: string; AFormID: Integer; ATypeValue: Integer; const ATitle: string);
    procedure ShowReportList(AVisible: Boolean);
    procedure StartReport;
    procedure UpdateState;
  public
    /// Sayfa bu ekranda açılıyor mu: contractreportcenter (10248), tourreportcenter ya da transferreportcenter
    /// tablosunun sayfası.
    class function Supports(const AEntity: string): Boolean; static;
    /// Ekranı AParent içine gömülü açar; dönen formun sahibi AParent'tır. Yalnızca okur: istek beklenirken
    /// kapatılabilir, sonucu atılır.
    class function CreateEmbedded(AParent: TWinControl; const AEntity: string; AFormID: Integer;
      ATypeValue: Integer; const ATitle: string): TfrmContractReportCenter; static;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

implementation

{$R *.dfm}

uses
  System.JSON,
  System.Math,
  System.Threading,
  Winapi.ShellAPI,
  Winapi.Windows,
  fContractPick,
  uApiClient,
  uAppContext,
  uAppTheme,
  uClientLog,
  uDateField,
  uJsonHelper,
  uListExport,
  uLiveForms,
  uLocalizer,
  uNavPane,
  uReportPrint;

const
  C_ENTITY_CONTRACT = 'contractreportcenter';
  C_ENTITY_TOUR     = 'tourreportcenter';
  C_ENTITY_TRANSFER = 'transferreportcenter';
  C_KIND_REPORT     = 'Report';
  C_KIND_FILTER     = 'Filter';
  C_KIND_COLUMN     = 'Column';
  C_VALUE_PRINT     = 'Print';
  C_FIELD_PRINT     = 'Print';
  C_PRINT_ON        = '1';
  C_FORMAT_DATE     = 'Date';
  C_FORMAT_TEXT     = 'Text';
  C_TEXT_LENGTH     = 50;
  C_CELL_DATE       = 'D';
  C_CELL_GROUP      = 'G';
  C_CELL_NUMBER     = 'N';
  C_CELL_AMOUNT     = 'A';
  C_CELL_PERCENT    = 'P';
  C_FIELD_ROW_KIND  = 'RowKind';
  C_NO_ID           = 0;
  C_NO_KIND         = -1;
  C_KIND_TOTAL      = 1;       // 0 euro toplamı, 1 toplam
  C_PAGE_SIZE       = 20000;   // üst sınırı daha küçük olan sunucu kendi sınırı kadar gönderir
  C_MAX_ROWS        = 20000;
  C_MAX_PAGES       = 4;
  C_BASE_PPI        = 96;
  C_BOX_WIDTH       = 158;
  C_BOX_HEIGHT      = 25;
  C_BOX_GAP         = 8;
  C_LABEL_HEIGHT    = 17;
  C_LINE_HEIGHT     = 50;
  C_PAD             = 12;

  C_CAP_SHOW        = 13012;   // Show (Göster)
  C_CAP_ALL         = 10155;   // All (Hepsi)
  C_CAP_LOADING     = 23713;   // Loading...
  C_CAP_REPORT      = 23773;   // Report (Rapor)
  C_CAP_EXCEL       = 12974;   // Excel

{ TReportField }

function TReportField.Key: string;
begin
  Result := Code + '|' + Format + '|' + Value;
end;

{ TfrmContractReportCenter }

class function TfrmContractReportCenter.Supports(const AEntity: string): Boolean;
begin
  Result := SameText(AEntity, C_ENTITY_CONTRACT) or SameText(AEntity, C_ENTITY_TOUR) or
    SameText(AEntity, C_ENTITY_TRANSFER);
end;

class function TfrmContractReportCenter.CreateEmbedded(AParent: TWinControl; const AEntity: string;
  AFormID: Integer; ATypeValue: Integer; const ATitle: string): TfrmContractReportCenter;
begin
  Result := TfrmContractReportCenter.Create(AParent);
  try
    Result.BorderStyle := bsNone;
    Result.Parent      := AParent;
    Result.Align       := alClient;
    Result.Setup(AEntity, AFormID, ATypeValue, ATitle);
    Result.Visible := True;
  except
    Result.Free;
    raise;
  end;
end;

// Listeler, formun kendisi yüklenirken gelen OnResize'dan önce hazır olmalıdır.
constructor TfrmContractReportCenter.Create(AOwner: TComponent);
begin
  FBoxes      := TObjectList<TWinControl>.Create(True);
  FLabels     := TObjectList<TLabel>.Create(True);
  FChoices    := TObjectDictionary<string, TList<TContractChoice>>.Create([doOwnsValues]);
  FFields     := TList<TReportField>.Create;
  FFilterDefs := TList<TReportField>.Create;
  FValues     := TDictionary<string, string>.Create;
  inherited;
end;

destructor TfrmContractReportCenter.Destroy;
begin
  OnResize := nil;
  FBoxes.Free;
  FLabels.Free;
  FChoices.Free;
  FFields.Free;
  FFilterDefs.Free;
  FValues.Free;
  inherited;
end;

procedure TfrmContractReportCenter.Setup(const AEntity: string; AFormID: Integer; ATypeValue: Integer;
  const ATitle: string);
begin
  FEntity    := AEntity;
  FTypeValue := ATypeValue;
  // Tag = FormID: başlık ve yetki bu numaradan gelir.
  Tag := AFormID;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlReport, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlFilter, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlButtons, C_NAV_COLOR_CONTENT);
  lblTitle.Caption    := ATitle;
  lblInfo.Font.Color  := C_NAV_COLOR_SUBTLE;
  lblCount.Font.Color := C_NAV_COLOR_SUBTLE;
  lblReport.Caption   := '';
  btnShow.Caption     := TLocalizer.Caption(C_CAP_SHOW, 'Show');
  btnExcel.Caption    := TLocalizer.Caption(C_CAP_EXCEL, 'Excel');
  FReportGrid := TRecordGrid.CreateFor(grdReports, [TLocalizer.Caption(C_CAP_REPORT, 'Report')], [0], []);
  FReportGrid.OnSelect := ReportSelected;
  FRowGrid := TRecordGrid.CreateFor(grdRows, [''], [0], []);
  FRowGrid.OnCellColor := RowColor;
  LoadDefinitions;
end;

procedure TfrmContractReportCenter.FormResize(Sender: TObject);
begin
  if FReportGrid <> nil then
    FReportGrid.SizeColumns;
  ArrangeFilters;
  if FRowGrid <> nil then
    FRowGrid.SizeColumns;
end;

// Gizlenen bölme çubuğu yeniden gösterilince listenin sağında kalsın diye sol kenarı da verilir.
procedure TfrmContractReportCenter.ShowReportList(AVisible: Boolean);
begin
  grdReports.Visible := AVisible;
  splReports.Visible := AVisible;
  splReports.Left    := grdReports.Left + grdReports.Width;
  FormResize(Self);
end;

procedure TfrmContractReportCenter.splReportsMoved(Sender: TObject);
begin
  FormResize(Sender);
end;

procedure TfrmContractReportCenter.UpdateState;
begin
  btnRefresh.Enabled := FPending = 0;
  btnShow.Enabled    := (FPending = 0) and (FReportID <> C_NO_ID) and HasRequired;
  btnExcel.Enabled   := Length(FRawRows) > 0;
  btnPrint.Enabled   := btnShow.Enabled;
end;

{ Tanımlar }

procedure TfrmContractReportCenter.btnRefreshClick(Sender: TObject);
begin
  if FPending = 0 then
    LoadDefinitions;
end;

procedure TfrmContractReportCenter.LoadDefinitions;
var
  LClient: THVApiClient;
  LEntity: string;
  LRequest: string;
  LSelf: TfrmContractReportCenter;
  LTicket: Integer;
begin
  LClient  := TAppContext.Client;
  LEntity  := FEntity;
  LSelf    := Self;
  LTicket  := TLiveForms.Ticket(Self);
  LRequest := Format('{"Language":"%s","ReportID":0}', [TLocalizer.Language]);
  // Turlar ve transfer operasyonunda tür, raporların formunu seçer.
  if not SameText(FEntity, C_ENTITY_CONTRACT) then
    LRequest := Format('{"Language":"%s","Type":%d,"ReportID":0}', [TLocalizer.Language, FTypeValue]);
  Inc(FPending);
  lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  UpdateState;
  TTask.Run(
    procedure
    var
      LError: string;
      LResult: string;
    begin
      LError  := '';
      LResult := '';
      try
        LResult := LClient.EntityList(LEntity, LRequest);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          if TLiveForms.IsLive(LTicket) then
          begin
            Dec(LSelf.FPending);
            LSelf.DefinitionsLoaded(LResult, LError);
            LSelf.UpdateState;
          end;
        end);
    end);
end;

procedure TfrmContractReportCenter.DefinitionsLoaded(const AJson: string; const AError: string);
var
  LGroupName: string;
  LReport: TReportInfo;
  LReports: TArray<TReportInfo>;
  LRows: TArray<TRecordRow>;
  LSelf: TfrmContractReportCenter;
begin
  lblInfo.Caption := AError;
  if AError <> '' then
    Exit;
  LSelf    := Self;
  LReports := nil;
  FChoices.Clear;
  FFields.Clear;
  FFilterDefs.Clear;
  ReadItems(AJson,
    procedure(ARow: TJSONObject)
    var
      LChoice: TContractChoice;
      LField: TReportField;
      LInfo: TReportInfo;
      LKind: string;
      LList: TList<TContractChoice>;
    begin
      LKind := TJsonHelper.Str(ARow, 'Kind');
      if LKind = C_KIND_REPORT then
      begin
        LInfo.ID        := TJsonHelper.Int(ARow, 'ReportID');
        LInfo.Name      := TJsonHelper.Str(ARow, 'Name');
        LInfo.GroupName := TJsonHelper.Str(ARow, 'GroupName');
        LInfo.HasPrint  := TJsonHelper.Str(ARow, 'Value') = C_VALUE_PRINT;
        LReports := LReports + [LInfo];
      end
      else if (LKind = C_KIND_FILTER) or (LKind = C_KIND_COLUMN) then
      begin
        LField.ReportID   := TJsonHelper.Int(ARow, 'ReportID');
        LField.Code       := TJsonHelper.Str(ARow, 'Code');
        LField.Name       := TJsonHelper.Str(ARow, 'Name');
        LField.Format     := TJsonHelper.Str(ARow, 'Format');
        LField.Width      := TJsonHelper.Int(ARow, 'Width');
        LField.IsRequired := TJsonHelper.Int(ARow, 'IsRequired') = 1;
        LField.Value      := TJsonHelper.Str(ARow, 'Value');
        if LKind = C_KIND_FILTER then
          LSelf.FFilterDefs.Add(LField)
        else
          LSelf.FFields.Add(LField);
      end
      else
      begin
        LChoice      := Default(TContractChoice);
        LChoice.Kind := LKind;
        LChoice.ID   := TJsonHelper.Int(ARow, 'ID');
        LChoice.Code := TJsonHelper.Str(ARow, 'Code');
        LChoice.Name := TJsonHelper.Str(ARow, 'Name');
        if not LSelf.FChoices.TryGetValue(LKind, LList) then
        begin
          LList := TList<TContractChoice>.Create;
          LSelf.FChoices.Add(LKind, LList);
        end;
        LList.Add(LChoice);
      end;
    end);
  FReports   := LReports;
  LRows      := nil;
  LGroupName := '';
  for LReport in FReports do
  begin
    if LReport.GroupName <> LGroupName then
      LRows := LRows + [TRecordRow.Create(C_NO_ID, [LReport.GroupName])];
    LGroupName := LReport.GroupName;
    LRows      := LRows + [TRecordRow.Create(LReport.ID, [LReport.Name])];
  end;
  if (FReportID = C_NO_ID) and (Length(FReports) > 0) then
    FReportID := FReports[0].ID;
  FReportGrid.SetRows(LRows, FReportID);
  ShowReportList(Length(FReports) <> 1);
  SelectReport(FReportID);
  if (Length(FReports) = 1) and HasRequired then
    StartReport;
end;

{ Süzgeçler }

procedure TfrmContractReportCenter.ReportSelected(Sender: TObject);
begin
  if FReportGrid.CurrentID <> C_NO_ID then
    SelectReport(FReportGrid.CurrentID);
end;

procedure TfrmContractReportCenter.SelectReport(AReportID: Integer);
var
  LField: TReportField;
  LIndex: Integer;
  LReport: TReportInfo;
  LRight: TRecordColumns;
  LTitles: TArray<string>;
  LWidths: TArray<Integer>;
begin
  FReportID := AReportID;
  Inc(FRequestNo);
  FFilters := nil;
  FColumns := nil;
  FRawRows := nil;
  LTitles  := nil;
  LWidths  := nil;
  LRight   := [];
  lblCount.Caption  := '';
  lblReport.Caption := '';
  btnPrint.Visible  := False;
  for LReport in FReports do
  begin
    if LReport.ID = AReportID then
    begin
      lblReport.Caption := LReport.Name;
      btnPrint.Visible  := LReport.HasPrint;
    end;
  end;
  for LField in FFilterDefs do
  begin
    if LField.ReportID = AReportID then
      FFilters := FFilters + [LField];
  end;
  for LField in FFields do
  begin
    if LField.ReportID = AReportID then
    begin
      if (LField.Format = C_CELL_NUMBER) or (LField.Format = C_CELL_AMOUNT) or (LField.Format = C_CELL_PERCENT) then
        Include(LRight, Length(FColumns));
      FColumns := FColumns + [LField];
      LTitles  := LTitles + [LField.Name];
      LWidths  := LWidths + [LField.Width];
    end;
  end;
  if Length(LTitles) > 0 then
    FRowGrid.SetColumns(LTitles, LWidths, LRight);
  FBoxes.Clear;
  FLabels.Clear;
  for LIndex := 0 to High(FFilters) do
    AddFilterBox(LIndex);
  ArrangeFilters;
  UpdateState;
end;

// Kutunun Tag'i süzgecin sırasıdır.
procedure TfrmContractReportCenter.AddFilterBox(AIndex: Integer);
var
  LButton: TButton;
  LDate: TDateField;
  LEdit: TEdit;
  LFilter: TReportField;
  LLabel: TLabel;
begin
  LFilter := FFilters[AIndex];
  if not FValues.ContainsKey(LFilter.Key) then
    FValues.Add(LFilter.Key, LFilter.Value);
  LLabel := TLabel.Create(nil);
  FLabels.Add(LLabel);
  LLabel.Parent           := pnlFilter;
  LLabel.AutoSize         := False;
  LLabel.EllipsisPosition := epEndEllipsis;
  LLabel.ShowAccelChar    := False;
  LLabel.Caption          := LFilter.Name;
  if LFilter.IsRequired then
    LLabel.Caption := LFilter.Name + ' *';
  if LFilter.Format = C_FORMAT_DATE then
  begin
    LDate := TDateField.Create(nil);
    FBoxes.Add(LDate);
    LDate.Parent       := pnlFilter;
    LDate.Tag          := AIndex;
    LDate.IsoDate      := FValues[LFilter.Key];
    LDate.OnDateChange := DateChanged;
  end
  else if LFilter.Format = C_FORMAT_TEXT then
  begin
    LEdit := TEdit.Create(nil);
    FBoxes.Add(LEdit);
    LEdit.Parent    := pnlFilter;
    LEdit.Tag       := AIndex;
    LEdit.MaxLength := C_TEXT_LENGTH;
    LEdit.Text      := FValues[LFilter.Key];
    LEdit.OnChange  := TextChanged;
  end
  else
  begin
    LButton := TButton.Create(nil);
    FBoxes.Add(LButton);
    LButton.Parent  := pnlFilter;
    LButton.Tag     := AIndex;
    LButton.Caption := FilterCaption(LFilter);
    LButton.OnClick := ListButtonClick;
  end;
  FBoxes[AIndex].TabOrder := AIndex;
end;

// Kutular panelin genişliğine sığdığı kadar yan yanadır; panelin yüksekliği satır sayısına göredir.
procedure TfrmContractReportCenter.ArrangeFilters;

  function Scaled(AValue: Integer): Integer;
  begin
    Result := MulDiv(AValue, CurrentPPI, C_BASE_PPI);
  end;

var
  LIndex: Integer;
  LLeft: Integer;
  LPerLine: Integer;
  LTop: Integer;
begin
  if (FBoxes = nil) or (FBoxes.Count = 0) then
    Exit;
  LPerLine := Max(1, (pnlFilter.ClientWidth - Scaled(C_PAD)) div Scaled(C_BOX_WIDTH + C_BOX_GAP));
  for LIndex := 0 to FBoxes.Count - 1 do
  begin
    LLeft := Scaled(C_PAD) + (LIndex mod LPerLine) * Scaled(C_BOX_WIDTH + C_BOX_GAP);
    LTop  := (LIndex div LPerLine) * Scaled(C_LINE_HEIGHT);
    FLabels[LIndex].SetBounds(LLeft, LTop, Scaled(C_BOX_WIDTH), Scaled(C_LABEL_HEIGHT));
    FBoxes[LIndex].SetBounds(LLeft, LTop + Scaled(C_LABEL_HEIGHT + 2), Scaled(C_BOX_WIDTH), Scaled(C_BOX_HEIGHT));
  end;
  pnlFilter.Height := ((FBoxes.Count - 1) div LPerLine + 1) * Scaled(C_LINE_HEIGHT);
end;

function TfrmContractReportCenter.SelectedIDs(const AFilter: TReportField): TArray<Integer>;
var
  LItem: TJSONValue;
  LValue: TJSONValue;
begin
  Result := nil;
  LValue := TJSONObject.ParseJSONValue(FValues[AFilter.Key]);
  try
    if LValue is TJSONArray then
    begin
      for LItem in TJSONArray(LValue) do
        Result := Result + [StrToIntDef(LItem.Value, C_NO_ID)];
    end;
  finally
    LValue.Free;
  end;
end;

// "Hepsi", tek seçimde kaydın adı, birden çoksa sayısı.
function TfrmContractReportCenter.FilterCaption(const AFilter: TReportField): string;
var
  LChoice: TContractChoice;
  LIDs: TArray<Integer>;
  LList: TList<TContractChoice>;
begin
  LIDs := SelectedIDs(AFilter);
  if Length(LIDs) = 0 then
  begin
    Result := TLocalizer.Caption(C_CAP_ALL, 'All');
    if AFilter.IsRequired then
      Result := TLocalizer.Text('Reports.SelectBox', 'Select...');
  end
  else
  begin
    Result := Format(TLocalizer.Text('Reports.Selected', '%d selected'), [Length(LIDs)]);
    if (Length(LIDs) = 1) and FChoices.TryGetValue(AFilter.Format, LList) then
    begin
      for LChoice in LList do
      begin
        if LChoice.ID = LIDs[0] then
          Result := LChoice.Name;
      end;
    end;
  end;
end;

procedure TfrmContractReportCenter.ListButtonClick(Sender: TObject);
var
  LFilter: TReportField;
  LID: Integer;
  LIDs: TArray<Integer>;
  LList: TList<TContractChoice>;
  LText: string;
begin
  LFilter := FFilters[TButton(Sender).Tag];
  if not FChoices.TryGetValue(LFilter.Format, LList) then
    Exit;
  LIDs := SelectedIDs(LFilter);
  if TfrmContractPick.Execute(LFilter.Name, LList.ToArray, LIDs) then
  begin
    LText := '';
    for LID in LIDs do
      LText := JoinText(LText, ',', IntToStr(LID));
    if LText <> '' then
      LText := '[' + LText + ']';
    FValues[LFilter.Key]    := LText;
    TButton(Sender).Caption := FilterCaption(LFilter);
    UpdateState;
  end;
end;

procedure TfrmContractReportCenter.DateChanged(Sender: TObject);
var
  LDate: TDateField;
begin
  LDate := TDateField(Sender);
  FValues[FFilters[LDate.Tag].Key] := LDate.IsoDate;
  UpdateState;
end;

procedure TfrmContractReportCenter.TextChanged(Sender: TObject);
var
  LEdit: TEdit;
begin
  LEdit := TEdit(Sender);
  FValues[FFilters[LEdit.Tag].Key] := Trim(LEdit.Text);
  UpdateState;
end;

function TfrmContractReportCenter.HasRequired: Boolean;
var
  LFilter: TReportField;
begin
  Result := True;
  for LFilter in FFilters do
    Result := Result and (not LFilter.IsRequired or (FValues[LFilter.Key] <> ''));
end;

function TfrmContractReportCenter.FiltersJson(AIsPrint: Boolean): string;
var
  LFilter: TReportField;
  LJson: TJSONObject;
  LValue: string;
begin
  LJson := TJSONObject.Create;
  try
    for LFilter in FFilters do
    begin
      LValue := FValues[LFilter.Key];
      if (LValue <> '') and ((LFilter.Format = C_FORMAT_DATE) or (LFilter.Format = C_FORMAT_TEXT)) then
        LJson.AddPair(LFilter.Code, LValue)
      else if LValue <> '' then
        LJson.AddPair(LFilter.Code, TJSONObject.ParseJSONValue(LValue));
    end;
    if AIsPrint then
      LJson.AddPair(C_FIELD_PRINT, C_PRINT_ON);
    Result := LJson.ToJSON;
  finally
    LJson.Free;
  end;
end;

{ Rapor }

procedure TfrmContractReportCenter.btnShowClick(Sender: TObject);
begin
  if btnShow.Enabled then
    StartReport;
end;

// Raporun sayfalarının istekleri.
function TfrmContractReportCenter.ReportRequests(AIsPrint: Boolean): TArray<string>;
var
  LFilters: string;
  LJson: TJSONObject;
  LPage: Integer;
begin
  LFilters := FiltersJson(AIsPrint);
  SetLength(Result, C_MAX_PAGES);
  for LPage := 0 to High(Result) do
  begin
    LJson := TJSONObject.Create;
    try
      LJson.AddPair('Language', TLocalizer.Language);
      LJson.AddPair('ReportID', TJSONNumber.Create(FReportID));
      // Nesne, yordamın metin parametresidir: JSON metni olarak gider.
      LJson.AddPair('Filters', LFilters);
      LJson.AddPair('Page', TJSONNumber.Create(LPage + 1));
      LJson.AddPair('PageSize', TJSONNumber.Create(C_PAGE_SIZE));
      Result[LPage] := LJson.ToJSON;
    finally
      LJson.Free;
    end;
  end;
end;

// Her sayfa raporu baştan çalıştırır: yalnızca sunucu satırların (en çok AMaxRows) tamamını göndermediyse sürer.
// Okunmayan satır kaldıysa AIsCut True olur.
function ReadPages(AClient: THVApiClient; const AEntity: string; const ARequests: TArray<string>; AMaxRows: Integer;
  out AIsCut: Boolean): TArray<string>;
var
  LCount: Integer;
  LIndex: Integer;
  LTotal: Integer;
begin
  Result := nil;
  LIndex := 0;
  LCount := 0;
  repeat
    Result := Result + [AClient.EntityList(AEntity, ARequests[LIndex])];
    LTotal := ReadItems(Result[LIndex],
      procedure(ARow: TJSONObject)
      begin
        Inc(LCount);
      end);
    Inc(LIndex);
  until (LIndex > High(ARequests)) or (LCount >= Min(LTotal, AMaxRows));
  AIsCut := LCount < LTotal;
end;

procedure TfrmContractReportCenter.StartReport;
var
  LClient: THVApiClient;
  LEntity: string;
  LRequestNo: Integer;
  LRequests: TArray<string>;
  LSelf: TfrmContractReportCenter;
  LTicket: Integer;
begin
  LRequests := ReportRequests(False);
  Inc(FRequestNo);
  Inc(FPending);
  LClient    := TAppContext.Client;
  LEntity    := FEntity;
  LSelf      := Self;
  LTicket    := TLiveForms.Ticket(Self);
  LRequestNo := FRequestNo;
  FRawRows   := nil;
  FRowGrid.SetRows(nil, C_NO_ID);
  lblCount.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  UpdateState;
  TTask.Run(
    procedure
    var
      LError: string;
      LIsCut: Boolean;
      LPages: TArray<string>;
    begin
      LError := '';
      LPages := nil;
      try
        LPages := ReadPages(LClient, LEntity, LRequests, C_MAX_ROWS, LIsCut);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          if TLiveForms.IsLive(LTicket) then
          begin
            Dec(LSelf.FPending);
            if LSelf.FRequestNo = LRequestNo then
              LSelf.RowsLoaded(LPages, LError);
            LSelf.UpdateState;
          end;
        end);
    end);
end;

procedure TfrmContractReportCenter.RowsLoaded(const APages: TArray<string>; const AError: string);
var
  LColumns: TArray<TReportField>;
  LKinds: TList<Integer>;
  LPage: string;
  LRaw: TList<TArray<string>>;
  LRows: TList<TRecordRow>;
  LSelf: TfrmContractReportCenter;
  LTotal: Integer;
begin
  lblCount.Caption := AError;
  if AError <> '' then
    Exit;
  LColumns := FColumns;
  LSelf    := Self;
  LTotal   := 0;
  LKinds   := TList<Integer>.Create;
  try
    LRaw := TList<TArray<string>>.Create;
    try
      LRows := TList<TRecordRow>.Create;
      try
        for LPage in APages do
          LTotal := Max(LTotal, ReadItems(LPage,
            procedure(ARow: TJSONObject)
            var
              LCells: TArray<string>;
              LIndex: Integer;
              LTexts: TArray<string>;
            begin
              SetLength(LCells, Length(LColumns));
              SetLength(LTexts, Length(LColumns));
              for LIndex := 0 to High(LColumns) do
              begin
                LCells[LIndex] := TJsonHelper.Str(ARow, LColumns[LIndex].Code);
                LTexts[LIndex] := LSelf.CellText(LColumns[LIndex], LCells[LIndex]);
              end;
              LKinds.Add(TJsonHelper.Int(ARow, C_FIELD_ROW_KIND, C_NO_KIND));
              LRaw.Add(LCells);
              LRows.Add(TRecordRow.Create(LRows.Count + 1, LTexts));
            end));
        FRowKinds := LKinds.ToArray;
        FRawRows  := LRaw.ToArray;
        FRowGrid.SetRows(LRows.ToArray, C_NO_ID);
      finally
        LRows.Free;
      end;
    finally
      LRaw.Free;
    end;
  finally
    LKinds.Free;
  end;
  if Length(FRawRows) < LTotal then
    lblCount.Caption := Format(TLocalizer.Text('Contracts.ReportCut',
      'The first %d of %d rows are shown. Narrow the filters to see the rest.'), [Length(FRawRows), LTotal])
  else
    lblCount.Caption := Format(TLocalizer.Text('Contracts.ReportRows', '%d row(s)'), [LTotal]);
end;

function TfrmContractReportCenter.CellText(const AColumn: TReportField; const AValue: string): string;
var
  LNumber: Double;
begin
  Result := AValue;
  if (AColumn.Format = C_CELL_DATE) or (AColumn.Format = C_CELL_GROUP) then
    Result := LocalDateText(AValue)
  else if ((AColumn.Format = C_CELL_AMOUNT) or (AColumn.Format = C_CELL_PERCENT)) and
    TryStrToFloat(AValue, LNumber, TFormatSettings.Invariant) then
  begin
    if AColumn.Format = C_CELL_AMOUNT then
      Result := FormatFloat('#,##0.00', LNumber)
    else
      Result := FormatFloat('#,##0.0', LNumber);
  end;
end;

// Kişi / ciro raporlarında toplam satırları gri zeminlidir.
procedure TfrmContractReportCenter.RowColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
begin
  if (AID > C_NO_ID) and (AID <= Length(FRowKinds)) and InRange(FRowKinds[AID - 1], 0, C_KIND_TOTAL) then
    ABack := C_NAV_COLOR_HOT;
end;

// Çıktı ekrandaki satırlardan değil, süzgeçlerin şimdiki değerleriyle sunucudan gelir. Belge geçici bir PDF'tir:
// açılan pencere ön izlemedir; yazıcı ve kaydetme oradadır.
procedure TfrmContractReportCenter.btnPrintClick(Sender: TObject);
var
  LClient: THVApiClient;
  LCutText: string;
  LEntity: string;
  LFileName: string;
  LRequests: TArray<string>;
  LSelf: TfrmContractReportCenter;
  LTicket: Integer;
begin
  LRequests := ReportRequests(True);
  LClient   := TAppContext.Client;
  LCutText  := TLocalizer.Text('Reports.PrintCut', 'The printout is too long. Narrow the filters.');
  LEntity   := FEntity;
  LFileName := TReportPrint.TempFileName(lblReport.Caption);
  LSelf     := Self;
  LTicket   := TLiveForms.Ticket(Self);
  Inc(FPending);
  lblCount.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  UpdateState;
  TTask.Run(
    procedure
    var
      LError: string;
      LIsCut: Boolean;
      LPages: TArray<string>;
      LPath: string;
    begin
      LError := '';
      LPath  := '';
      try
        // Yarım liste basılmaz.
        LPages := ReadPages(LClient, LEntity, LRequests, MaxInt, LIsCut);
        if LIsCut then
          LError := LCutText
        else if TReportPrint.SaveToPdf(LPages, LFileName, LClient.Session.FullName) then
          LPath := LFileName;
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          if TLiveForms.IsLive(LTicket) then
          begin
            Dec(LSelf.FPending);
            LSelf.PrintDone(LPath, LError);
            LSelf.UpdateState;
          end;
        end);
    end);
end;

// Dosya da hata da yoksa basılacak satır yoktur.
procedure TfrmContractReportCenter.PrintDone(const AFileName: string; const AError: string);
begin
  lblCount.Caption := AError;
  if AError <> '' then
    TClientLog.Error('Report print failed: ' + AError)
  else if AFileName = '' then
    lblCount.Caption := Format(TLocalizer.Text('Contracts.ReportRows', '%d row(s)'), [0])
  else
    ShellExecute(Handle, 'open', PChar(AFileName), nil, nil, SW_SHOWNORMAL);
end;

procedure TfrmContractReportCenter.btnExcelClick(Sender: TObject);
var
  LCells: TArray<TArray<string>>;
  LFileName: string;
  LIndex: Integer;
  LNumbers: TArray<Integer>;
  LRow: Integer;
  LTitles: TArray<string>;
begin
  if Length(FRawRows) = 0 then
    Exit;
  LFileName := TListExport.AskFileName(lblReport.Caption);
  if LFileName <> '' then
  begin
    LNumbers := nil;
    SetLength(LTitles, Length(FColumns));
    for LIndex := 0 to High(FColumns) do
    begin
      LTitles[LIndex] := FColumns[LIndex].Name;
      if (FColumns[LIndex].Format = C_CELL_AMOUNT) or (FColumns[LIndex].Format = C_CELL_PERCENT) then
        LNumbers := LNumbers + [LIndex];
    end;
    // Tutar ve yüzde sunucudan geldiği gibi (sayı olarak), tarih ekrandaki gibi yazılır.
    SetLength(LCells, Length(FRawRows));
    for LRow := 0 to High(FRawRows) do
    begin
      LCells[LRow] := Copy(FRawRows[LRow]);
      for LIndex := 0 to High(FColumns) do
      begin
        if (FColumns[LIndex].Format = C_CELL_DATE) or (FColumns[LIndex].Format = C_CELL_GROUP) then
          LCells[LRow][LIndex] := LocalDateText(LCells[LRow][LIndex]);
      end;
    end;
    try
      TListExport.ToXlsx(LFileName, LTitles, LCells, LNumbers);
      lblCount.Caption := Format(TLocalizer.Text('EntityList.Exported', '%d record(s) exported'), [Length(LCells)]);
    except
      on E: Exception do
      begin
        TClientLog.Error('Report export failed: ' + E.Message);
        lblCount.Caption := E.Message;
      end;
    end;
  end;
end;

end.
