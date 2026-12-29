unit fEdfControl;

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Grids,
  uContractTickPanel,
  uRecordGrid;

type
  /// Seçim listesinin satırı (Sql\146 GetEdfContractsList @View 1).
  TEdfChoice = record
    Kind: string;
    ID: Integer;
    Name: string;
    IsDefault: Boolean;
  end;

  /// Listedeki otel; IsListed: EDF listesinde var.
  TEdfHotel = record
    HotelID: Integer;
    IsListed: Boolean;
  end;

  /// EDF & Giata Control (10249; Sql\146). İki sayfa:
  ///   EDF Hotels   solda EDF'ye aktarılan kontratı olan oteller (listede olmayan kırmızı), sağda EDF listesi; işaretli
  ///                oteller Add ile listeye eklenir.
  ///   XML Control  süzgeçlerle kontratların fiyatları; seçilenin, süzgeçteki operatör için kontrat, min konaklama ve
  ///                kontenjan XML'i. Belge sunucuda her seçimde yeniden hazırlanır, kaydedilmez.
  /// Tag = FormID.
  TfrmEdfControl = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    btnRefresh: TButton;
    pgcPages: TPageControl;
    tabHotels: TTabSheet;
    pnlExported: TPanel;
    pnlExportedTitle: TPanel;
    lblExported: TLabel;
    btnAdd: TButton;
    pnlTicks: TPanel;
    splHotels: TSplitter;
    pnlListed: TPanel;
    pnlListedTitle: TPanel;
    lblListed: TLabel;
    grdListed: TDrawGrid;
    tabXml: TTabSheet;
    pnlFilter: TPanel;
    cmbSeason: TComboBox;
    cmbOperator: TComboBox;
    cmbStatus: TComboBox;
    edtSearch: TEdit;
    btnShow: TButton;
    lblCount: TLabel;
    pnlDocument: TPanel;
    tbcDocuments: TTabControl;
    mmoXml: TMemo;
    pnlDocumentButtons: TPanel;
    btnCopy: TButton;
    btnSaveAs: TButton;
    lblDocument: TLabel;
    splContracts: TSplitter;
    grdContracts: TDrawGrid;
    procedure btnAddClick(Sender: TObject);
    procedure btnCopyClick(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnSaveAsClick(Sender: TObject);
    procedure btnShowClick(Sender: TObject);
    procedure edtSearchKeyPress(Sender: TObject; var Key: Char);
    procedure FormResize(Sender: TObject);
    procedure mmoXmlKeyPress(Sender: TObject; var Key: Char);
    procedure pgcPagesChange(Sender: TObject);
    procedure splitterMoved(Sender: TObject);
    procedure tbcDocumentsChange(Sender: TObject);
  strict private
    FChoices: TArray<TEdfChoice>;
    FContractGrid: TRecordGrid;
    /// Gösterilen kontratların operatörü: süzgeç sonradan değişse de belge bununla istenir.
    FContractOperatorID: Integer;
    /// Son istenen belgenin sırası: arada başka kontrat seçildiyse eski yanıt atılır.
    FDocumentNo: Integer;
    /// Belgenin dosya adı (otelin Truva numarası ve belge türü).
    FFileName: string;
    FHasContracts: Boolean;
    FHotels: TArray<TEdfHotel>;
    FListedGrid: TRecordGrid;
    FPending: Integer;
    FSaving: Boolean;
    FTicks: TContractTickPanel;
    procedure ChoicesLoaded(const AJson: string; const AError: string);
    procedure ContractSelected(Sender: TObject);
    procedure ContractsLoaded(const AJson: string; const AError: string);
    procedure DocumentLoaded(const AJson: string; const AError: string);
    procedure ExportedLoaded(const AJson: string; const AError: string);
    procedure FillBox(ABox: TComboBox; const ATitle: string; const AKind: string; AHasAll: Boolean);
    procedure HotelColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
    procedure HotelsSaved(AAdded: Integer; const AError: string);
    procedure ListedLoaded(const AJson: string; const AError: string);
    procedure LoadChoices;
    procedure LoadContracts;
    procedure LoadDocument;
    procedure LoadHotels;
    procedure RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
    procedure Setup(AFormID: Integer; const ATitle: string);
    procedure ShowDocument(const AText: string; const AInfo: string);
    procedure SizeGrids;
    function StatusName(AStatus: Integer): string;
    procedure TicksChanged(Sender: TObject);
    function TickedIDs: TArray<Integer>;
    procedure UpdateState;
  public
    /// Sayfa bu ekranda açılıyor mu: edfcontracts tablosunun sayfası (10249).
    class function Supports(const AEntity: string): Boolean; static;
    /// Ekranı AParent içine gömülü açar. Dönen formun sahibi AParent'tır; çağıran, Busy True iken formu serbest
    /// bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; AFormID: Integer; const ATitle: string): TfrmEdfControl; static;
    destructor Destroy; override;
    /// Kayıt sürüyor. Okuma beklenirken ekrandan çıkılabilir: sonucu atılır.
    function Busy: Boolean;
  end;

implementation

{$R *.dfm}

uses
  System.IOUtils,
  System.Math,
  System.Threading,
  Winapi.Windows,
  Vcl.Clipbrd,
  Vcl.Dialogs,
  uApiClient,
  uAppContext,
  uAppTheme,
  uContractTexts,
  uDesignTokens,
  uJsonHelper,
  uLiveForms,
  uLocalizer,
  uNavPane,
  uUserGrants;

const
  C_ENTITY_CONTRACTS = 'edfcontracts';
  C_ENTITY_DOCUMENTS = 'edfdocuments';
  C_ENTITY_HOTELS    = 'edfhotels';
  C_FIELD_HOTEL_IDS  = 'HotelIDs';
  C_KIND_SEASON      = 'Season';
  C_KIND_OPERATOR    = 'Operator';
  C_KIND_STATUS      = 'Status';
  C_VIEW_LISTED      = 0;
  C_VIEW_EXPORTED    = 1;
  C_VIEW_CHOICES     = 1;
  C_NO_ID            = 0;
  C_PAGE_SIZE        = 500;    // sunucunun üst sınırı
  C_KEY_ENTER        = #13;
  C_KEY_SELECT_ALL   = #1;     // Ctrl+A
  C_XML_EXTENSION    = 'xml';
  C_XML_FILTER       = 'XML (*.xml)|*.xml';
  // Sekmenin sırası + 1 = Sql\146 @Document
  C_DOCUMENT_NAMES: array[1..3] of string = ('Contract', 'MinStay', 'Allotment');

  C_CAP_SHOW         = 13012;   // Show (Göster)
  C_CAP_ADD          = 10981;   // Add (Ekle)
  C_CAP_ALL          = 10155;   // All (Hepsi)
  C_CAP_SEARCH       = 10193;   // Search (Bul)
  C_CAP_LOADING      = 23713;   // Loading...
  C_CAP_CONTRACT     = 11897;   // Contract (Kontrat)
  C_CAP_CONTRACT_NO  = 11898;   // Contract # (Kontrat No)
  C_CAP_REVISION_NO  = 23076;   // Revision No (Revizyon No)
  C_CAP_HOTEL_CODE   = 16353;   // Hotel Code (Otel Kodu)
  C_CAP_HOTEL        = 10740;   // Hotel (Otel)
  C_CAP_REGION       = 10538;   // Region (Bölge)
  C_CAP_OPERATOR     = 10035;   // Tour Operator (Tur Operatörü)
  C_CAP_SEASON       = 11934;   // Season (Sezon)
  C_CAP_BOARD        = 10672;   // Board (Pansiyon Tipi)
  C_CAP_CURRENCY     = 11890;   // Currency (Döviz)
  C_CAP_DATE_FROM    = 10747;   // Date From (Başlama Tarihi)
  C_CAP_DATE_TO      = 10748;   // Date To (Bitiş Tarihi)
  C_CAP_SALES_FROM   = 22320;   // Sales Start Date (Satış Başlama)
  C_CAP_SALES_TO     = 22321;   // Sales End Date (Satış Bitiş)
  C_CAP_STATUS       = 10306;   // Status (Durum)
  C_CAP_ALLOTMENT    = 10174;   // Allotment (Kontenjan)
  C_CAP_RECORD_ID    = 10832;   // Record Id
  C_CAP_TRUVA_ID     = 23720;   // Truva ID (Truva No)
  C_CAP_USER         = 10344;   // User (Kullanıcı)

  // Genişlikler 96 DPI içindir; 0 kalan yeri doldurur.
  C_WIDTHS_EXPORTED: array[0..4] of Integer  = (70, 80, 0, 80, 100);
  C_WIDTHS_LISTED: array[0..6] of Integer    = (70, 80, 0, 80, 100, 130, 130);
  C_WIDTHS_CONTRACTS: array[0..12] of Integer = (220, 80, 70, 120, 70, 100, 60, 60, 90, 90, 90, 90, 100);

function WidthsOf(const AWidths: array of Integer): TArray<Integer>;
var
  LIndex: Integer;
begin
  SetLength(Result, Length(AWidths));
  for LIndex := 0 to High(AWidths) do
    Result[LIndex] := AWidths[LIndex];
end;

// yyyy-mm-ddThh:nn:ss: tarih bilgisayarın biçimiyle, saat dakikaya kadar.
function DateTimeText(const AIsoText: string): string;
begin
  Result := Trim(LocalDateText(Copy(AIsoText, 1, 10)) + ' ' + Copy(AIsoText, 12, 5));
end;

function SelectedID(ABox: TComboBox): Integer;
begin
  Result := C_NO_ID;
  if ABox.ItemIndex >= 0 then
    Result := Integer(NativeInt(ABox.Items.Objects[ABox.ItemIndex]));
end;

{ TfrmEdfControl }

class function TfrmEdfControl.Supports(const AEntity: string): Boolean;
begin
  Result := SameText(AEntity, C_ENTITY_CONTRACTS);
end;

class function TfrmEdfControl.CreateEmbedded(AParent: TWinControl; AFormID: Integer;
  const ATitle: string): TfrmEdfControl;
begin
  Result := TfrmEdfControl.Create(AParent);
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

destructor TfrmEdfControl.Destroy;
begin
  OnResize := nil;
  inherited;
end;

function TfrmEdfControl.Busy: Boolean;
begin
  Result := FSaving;
end;

procedure TfrmEdfControl.Setup(AFormID: Integer; const ATitle: string);
var
  LHotelTitles: TArray<string>;
  LTickTitles: TArray<string>;
begin
  // Tag = FormID: başlık ve yetki bu numaradan gelir.
  Tag := AFormID;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlExportedTitle, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlListedTitle, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlFilter, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlDocumentButtons, C_NAV_COLOR_CONTENT);
  lblTitle.Caption       := ATitle;
  lblInfo.Font.Color     := C_NAV_COLOR_SUBTLE;
  lblCount.Font.Color    := C_NAV_COLOR_SUBTLE;
  lblDocument.Font.Color := C_NAV_COLOR_SUBTLE;
  tabHotels.Caption      := TLocalizer.Text('Edf.Hotels', 'EDF Hotels');
  tabXml.Caption         := TLocalizer.Text('Edf.XmlControl', 'XML Control');
  btnAdd.Caption         := TLocalizer.Caption(C_CAP_ADD, 'Add');
  btnAdd.Visible         := TUserGrants.Can(AFormID, gaCreate);
  btnShow.Caption        := TLocalizer.Caption(C_CAP_SHOW, 'Show');
  btnCopy.Caption        := TLocalizer.Text('Edf.Copy', 'Copy');
  btnSaveAs.Caption      := TLocalizer.Text('Edf.SaveAs', 'Save As...');
  edtSearch.TextHint     := TLocalizer.Caption(C_CAP_SEARCH, 'Search');
  tbcDocuments.Tabs.Clear;
  tbcDocuments.Tabs.Add(TLocalizer.Caption(C_CAP_CONTRACT, 'Contract'));
  tbcDocuments.Tabs.Add(TLocalizer.Text('Edf.MinStay', 'Min Stay'));
  tbcDocuments.Tabs.Add(TLocalizer.Caption(C_CAP_ALLOTMENT, 'Allotment'));
  tbcDocuments.TabIndex := 0;
  mmoXml.Color          := C_NAV_COLOR_CARD;
  mmoXml.Font.Color     := C_NAV_COLOR_TEXT;

  LHotelTitles := [TLocalizer.Caption(C_CAP_RECORD_ID, 'Record Id'), TLocalizer.Caption(C_CAP_HOTEL_CODE, 'Hotel Code'),
    TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'), TLocalizer.Text('Edf.GiataCode', 'Giata Code'),
    TLocalizer.Caption(C_CAP_TRUVA_ID, 'Truva ID')];
  // Ekleme yetkisi yoksa işaret kolonu da yoktur.
  LTickTitles := nil;
  if TUserGrants.Can(AFormID, gaCreate) then
    LTickTitles := [TLocalizer.Caption(C_CAP_ADD, 'Add')];
  FTicks := TContractTickPanel.CreateIn(Self, pnlTicks, LHotelTitles, WidthsOf(C_WIDTHS_EXPORTED),
    LTickTitles, [], TLocalizer.Text('Edf.MissingHint',
    'Hotels in red are not in the EDF list. Click the column title to select all.'), TicksChanged);
  FTicks.OnCellColor := HotelColor;
  FListedGrid := TRecordGrid.CreateFor(grdListed, LHotelTitles + [TLocalizer.Caption(C_CAP_USER, 'User'),
    TLocalizer.Text('Edf.AddedAt', 'Added At')], WidthsOf(C_WIDTHS_LISTED), []);
  FContractGrid := TRecordGrid.CreateFor(grdContracts, [TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'),
    TLocalizer.Caption(C_CAP_CONTRACT_NO, 'Contract #'), TLocalizer.Caption(C_CAP_REVISION_NO, 'Revision No'),
    TLocalizer.Caption(C_CAP_REGION, 'Region'), TLocalizer.Caption(C_CAP_SEASON, 'Season'),
    TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'), TLocalizer.Caption(C_CAP_BOARD, 'Board'),
    TLocalizer.Caption(C_CAP_CURRENCY, 'Currency'), TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'),
    TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'), TLocalizer.Caption(C_CAP_SALES_FROM, 'Sales Start Date'),
    TLocalizer.Caption(C_CAP_SALES_TO, 'Sales End Date'), TLocalizer.Caption(C_CAP_STATUS, 'Status')],
    WidthsOf(C_WIDTHS_CONTRACTS), []);
  FContractGrid.OnSelect := ContractSelected;
  pgcPages.ActivePage := tabHotels;
  ShowDocument('', '');
  LoadHotels;
end;

procedure TfrmEdfControl.SizeGrids;
begin
  if FListedGrid <> nil then
    FListedGrid.SizeColumns;
  if FContractGrid <> nil then
    FContractGrid.SizeColumns;
end;

procedure TfrmEdfControl.FormResize(Sender: TObject);
begin
  SizeGrids;
end;

procedure TfrmEdfControl.splitterMoved(Sender: TObject);
begin
  SizeGrids;
end;

procedure TfrmEdfControl.UpdateState;
var
  LIdle: Boolean;
begin
  LIdle := FPending = 0;
  btnRefresh.Enabled  := LIdle;
  btnAdd.Enabled      := LIdle and (Length(TickedIDs) > 0);
  btnShow.Enabled     := LIdle and (Length(FChoices) > 0);
  btnCopy.Enabled     := mmoXml.GetTextLen > 0;
  btnSaveAs.Enabled   := btnCopy.Enabled;
end;

// İş arka planda yapılır; sonuç (metin, hata) ana thread'de ADone'a verilir. Form bu arada kapandıysa sonuç atılır.
procedure TfrmEdfControl.RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
var
  LSelf: TfrmEdfControl;
  LTicket: Integer;
begin
  LSelf   := Self;
  LTicket := TLiveForms.Ticket(Self);
  Inc(FPending);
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
        LResult := AWork();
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
            ADone(LResult, LError);
            LSelf.UpdateState;
          end;
        end);
    end);
end;

procedure TfrmEdfControl.btnRefreshClick(Sender: TObject);
begin
  if FPending > 0 then
    Exit;
  if pgcPages.ActivePage = tabHotels then
    LoadHotels
  else if Length(FChoices) = 0 then
    LoadChoices
  else
    LoadContracts;
end;

// İkinci sayfanın listeleri ilk açılışında okunur.
procedure TfrmEdfControl.pgcPagesChange(Sender: TObject);
begin
  lblInfo.Caption := '';
  SizeGrids;
  if (pgcPages.ActivePage = tabXml) and not FHasContracts then
  begin
    FHasContracts := True;
    LoadChoices;
  end;
end;

{ EDF otelleri }

procedure TfrmEdfControl.LoadHotels;
var
  LClient: THVApiClient;
  LExported: string;
  LListed: string;
  LSelf: TfrmEdfControl;
begin
  LSelf     := Self;
  LClient   := TAppContext.Client;
  LListed   := Format('{"Language":"%s","View":%d}', [TLocalizer.Language, C_VIEW_LISTED]);
  LExported := Format('{"Language":"%s","View":%d}', [TLocalizer.Language, C_VIEW_EXPORTED]);
  lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_HOTELS, LListed);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.ListedLoaded(AJson, AError);
    end);
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_HOTELS, LExported);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.ExportedLoaded(AJson, AError);
    end);
end;

procedure TfrmEdfControl.ListedLoaded(const AJson: string; const AError: string);
var
  LRows: TArray<TRecordRow>;
begin
  if AError <> '' then
  begin
    lblInfo.Caption := AError;
    Exit;
  end;
  LRows := nil;
  ReadItems(AJson,
    procedure(ARow: TJSONObject)
    begin
      LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(ARow, 'RecordID'), [TJsonHelper.Str(ARow, 'HotelID'),
        TJsonHelper.Str(ARow, 'HotelCode'), TJsonHelper.Str(ARow, 'HotelName'), TJsonHelper.Str(ARow, 'GiataCode'),
        TJsonHelper.Str(ARow, 'TruvaID'), TJsonHelper.Str(ARow, 'UserName'),
        DateTimeText(TJsonHelper.Str(ARow, 'UserDate'))])];
    end);
  FListedGrid.SetRows(LRows, C_NO_ID);
  lblListed.Caption := Format('%s (%d)', [TLocalizer.Text('Edf.HotelList', 'EDF Hotel List'), Length(LRows)]);
end;

procedure TfrmEdfControl.ExportedLoaded(const AJson: string; const AError: string);
var
  LMissing: Integer;
  LSelf: TfrmEdfControl;
begin
  if AError <> '' then
  begin
    lblInfo.Caption := AError;
    Exit;
  end;
  LSelf    := Self;
  LMissing := 0;
  FHotels  := nil;
  FTicks.Rows.Clear;
  ReadItems(AJson,
    procedure(ARow: TJSONObject)
    var
      LHotel: TEdfHotel;
    begin
      LHotel.HotelID  := TJsonHelper.Int(ARow, 'HotelID');
      LHotel.IsListed := TJsonHelper.Int(ARow, 'IsListed') = 1;
      if not LHotel.IsListed then
        Inc(LMissing);
      LSelf.FHotels := LSelf.FHotels + [LHotel];
      LSelf.FTicks.AddRow(LHotel.HotelID, [TJsonHelper.Str(ARow, 'HotelID'), TJsonHelper.Str(ARow, 'HotelCode'),
        TJsonHelper.Str(ARow, 'HotelName'), TJsonHelper.Str(ARow, 'GiataCode'), TJsonHelper.Str(ARow, 'TruvaID')],
        [False]);
    end);
  FTicks.ShowRows;
  lblExported.Caption := Format(TLocalizer.Text('Edf.ExportedHotels', 'Exported Hotels (%d, %d not in the EDF list)'),
    [Length(FHotels), LMissing]);
  if lblInfo.Caption = TLocalizer.Caption(C_CAP_LOADING, 'Loading...') then
    lblInfo.Caption := '';
end;

// EDF listesinde olmayan otel kırmızıdır.
procedure TfrmEdfControl.HotelColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
var
  LHotel: TEdfHotel;
begin
  for LHotel in FHotels do
  begin
    if (LHotel.HotelID = AID) and not LHotel.IsListed then
      AText := C_TOKEN_COLOR_STATUS_STOPPED;
  end;
end;

procedure TfrmEdfControl.TicksChanged(Sender: TObject);
begin
  UpdateState;
end;

function TfrmEdfControl.TickedIDs: TArray<Integer>;
var
  LRow: TTickRow;
begin
  Result := nil;
  if FTicks = nil then
    Exit;
  for LRow in FTicks.Rows do
  begin
    if LRow.HasTick then
      Result := Result + [LRow.ID];
  end;
end;

procedure TfrmEdfControl.btnAddClick(Sender: TObject);
var
  LClient: THVApiClient;
  LData: TJSONObject;
  LDataJson: string;
  LID: Integer;
  LIDs: string;
  LSelf: TfrmEdfControl;
begin
  if FPending > 0 then
    Exit;
  LIDs := '';
  for LID in TickedIDs do
    LIDs := JoinText(LIDs, ',', IntToStr(LID));
  // Dizi, yordamın metin parametresidir: JSON metni olarak gider.
  LData := TJSONObject.Create;
  try
    LData.AddPair(C_FIELD_HOTEL_IDS, '[' + LIDs + ']');
    LDataJson := LData.ToJSON;
  finally
    LData.Free;
  end;
  LClient := TAppContext.Client;
  LSelf   := Self;
  FSaving := True;
  RunRequest(
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(C_ENTITY_HOTELS, C_NO_ID, LDataJson));
    end,
    procedure(AResult: string; AError: string)
    begin
      LSelf.HotelsSaved(StrToIntDef(AResult, 0), AError);
    end);
end;

procedure TfrmEdfControl.HotelsSaved(AAdded: Integer; const AError: string);
begin
  FSaving := False;
  if AError <> '' then
  begin
    lblInfo.Caption := AError;
    Exit;
  end;
  LoadHotels;
  lblInfo.Caption := Format(TLocalizer.Text('Edf.HotelsAdded', '%d hotel(s) added to the EDF list.'), [AAdded]);
end;

{ XML kontrolü }

procedure TfrmEdfControl.LoadChoices;
var
  LClient: THVApiClient;
  LFilterJson: string;
  LSelf: TfrmEdfControl;
begin
  LClient     := TAppContext.Client;
  LSelf       := Self;
  LFilterJson := Format('{"Language":"%s","View":%d}', [TLocalizer.Language, C_VIEW_CHOICES]);
  lblCount.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_CONTRACTS, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.ChoicesLoaded(AJson, AError);
    end);
end;

procedure TfrmEdfControl.ChoicesLoaded(const AJson: string; const AError: string);
var
  LChoices: TArray<TEdfChoice>;
begin
  lblCount.Caption := AError;
  if AError <> '' then
    Exit;
  LChoices := nil;
  ReadItems(AJson,
    procedure(ARow: TJSONObject)
    var
      LChoice: TEdfChoice;
    begin
      LChoice.Kind      := TJsonHelper.Str(ARow, 'Kind');
      LChoice.ID        := TJsonHelper.Int(ARow, 'ID');
      LChoice.Name      := JoinText(TJsonHelper.Str(ARow, 'Code'), ' - ', TJsonHelper.Str(ARow, 'Name'));
      LChoice.IsDefault := TJsonHelper.Int(ARow, 'IsDefault') = 1;
      LChoices := LChoices + [LChoice];
    end);
  FChoices := LChoices;
  FillBox(cmbSeason, TLocalizer.Caption(C_CAP_SEASON, 'Season'), C_KIND_SEASON, True);
  // Belge bir operatör için hazırlanır: "Hepsi" yoktur.
  FillBox(cmbOperator, TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'), C_KIND_OPERATOR, False);
  FillBox(cmbStatus, TLocalizer.Caption(C_CAP_STATUS, 'Status'), C_KIND_STATUS, True);
  LoadContracts;
end;

procedure TfrmEdfControl.FillBox(ABox: TComboBox; const ATitle: string; const AKind: string; AHasAll: Boolean);
var
  LChoice: TEdfChoice;
  LDefault: Integer;
begin
  LDefault := 0;
  ABox.Items.BeginUpdate;
  try
    ABox.Items.Clear;
    if AHasAll then
      ABox.Items.AddObject(ATitle + ': ' + TLocalizer.Caption(C_CAP_ALL, 'All'), nil);
    for LChoice in FChoices do
    begin
      if LChoice.Kind = AKind then
      begin
        ABox.Items.AddObject(LChoice.Name, TObject(NativeInt(LChoice.ID)));
        if LChoice.IsDefault then
          LDefault := ABox.Items.Count - 1;
      end;
    end;
  finally
    ABox.Items.EndUpdate;
  end;
  ABox.Hint      := ATitle;
  ABox.ShowHint  := True;
  ABox.ItemIndex := Min(LDefault, ABox.Items.Count - 1);
end;

procedure TfrmEdfControl.btnShowClick(Sender: TObject);
begin
  if btnShow.Enabled then
    LoadContracts;
end;

procedure TfrmEdfControl.edtSearchKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = C_KEY_ENTER then
  begin
    Key := #0;
    btnShowClick(btnShow);
  end;
end;

procedure TfrmEdfControl.LoadContracts;
var
  LClient: THVApiClient;
  LFilter: TJSONObject;
  LFilterJson: string;
  LSelf: TfrmEdfControl;
begin
  FContractOperatorID := SelectedID(cmbOperator);
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair('Language', TLocalizer.Language);
    LFilter.AddPair('SeasonID', TJSONNumber.Create(SelectedID(cmbSeason)));
    LFilter.AddPair('OperatorID', TJSONNumber.Create(FContractOperatorID));
    LFilter.AddPair('Status', TJSONNumber.Create(SelectedID(cmbStatus)));
    LFilter.AddPair('Search', Trim(edtSearch.Text));
    LFilter.AddPair('PageSize', TJSONNumber.Create(C_PAGE_SIZE));
    LFilterJson := LFilter.ToJSON;
  finally
    LFilter.Free;
  end;
  LClient := TAppContext.Client;
  LSelf   := Self;
  Inc(FDocumentNo);
  FContractGrid.SetRows(nil, C_NO_ID);
  ShowDocument('', '');
  lblCount.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_CONTRACTS, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.ContractsLoaded(AJson, AError);
    end);
end;

procedure TfrmEdfControl.ContractsLoaded(const AJson: string; const AError: string);
var
  LRows: TArray<TRecordRow>;
  LSelf: TfrmEdfControl;
  LTotal: Integer;
begin
  lblCount.Caption := AError;
  if AError <> '' then
    Exit;
  LRows  := nil;
  LSelf  := Self;
  LTotal := ReadItems(AJson,
    procedure(ARow: TJSONObject)
    begin
      LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(ARow, 'RevisionID'), [TJsonHelper.Str(ARow, 'HotelName'),
        TJsonHelper.Str(ARow, 'ContractID'), TJsonHelper.Str(ARow, 'RevisionNo'), TJsonHelper.Str(ARow, 'RegionName'),
        TJsonHelper.Str(ARow, 'SeasonCode'), TJsonHelper.Str(ARow, 'OperatorCode'), TJsonHelper.Str(ARow, 'BoardCode'),
        TJsonHelper.Str(ARow, 'CurrencyCode'), LocalDateText(TJsonHelper.Str(ARow, 'DateFrom')),
        LocalDateText(TJsonHelper.Str(ARow, 'DateTo')), LocalDateText(TJsonHelper.Str(ARow, 'SalesFrom')),
        LocalDateText(TJsonHelper.Str(ARow, 'SalesTo')),
        LSelf.StatusName(TJsonHelper.Int(ARow, 'Status'))])];
    end);
  FContractGrid.SetRows(LRows, C_NO_ID);
  if Length(LRows) < LTotal then
    lblCount.Caption := Format(TLocalizer.Text('Contracts.ReportCut',
      'The first %d of %d rows are shown. Narrow the filters to see the rest.'), [Length(LRows), LTotal])
  else if LTotal = 0 then
    lblCount.Caption := TLocalizer.Text('Edf.NoContracts', 'No records found.')
  else
    lblCount.Caption := Format(TLocalizer.Text('Contracts.ReportRows', '%d row(s)'), [LTotal]);
end;

function TfrmEdfControl.StatusName(AStatus: Integer): string;
var
  LChoice: TEdfChoice;
begin
  Result := '';
  for LChoice in FChoices do
  begin
    if (LChoice.Kind = C_KIND_STATUS) and (LChoice.ID = AStatus) then
      Result := LChoice.Name;
  end;
end;

procedure TfrmEdfControl.ContractSelected(Sender: TObject);
begin
  LoadDocument;
end;

procedure TfrmEdfControl.tbcDocumentsChange(Sender: TObject);
begin
  LoadDocument;
end;

procedure TfrmEdfControl.LoadDocument;
var
  LClient: THVApiClient;
  LDocumentNo: Integer;
  LFilterJson: string;
  LSelf: TfrmEdfControl;
begin
  Inc(FDocumentNo);
  if FContractGrid.CurrentID = C_NO_ID then
  begin
    ShowDocument('', '');
    Exit;
  end;
  LClient     := TAppContext.Client;
  LSelf       := Self;
  LDocumentNo := FDocumentNo;
  LFilterJson := Format('{"Language":"%s","RevisionID":%d,"OperatorID":%d,"Document":%d}', [TLocalizer.Language,
    FContractGrid.CurrentID, FContractOperatorID, tbcDocuments.TabIndex + 1]);
  ShowDocument('', TLocalizer.Caption(C_CAP_LOADING, 'Loading...'));
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_DOCUMENTS, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      if LSelf.FDocumentNo = LDocumentNo then
        LSelf.DocumentLoaded(AJson, AError);
    end);
end;

procedure TfrmEdfControl.DocumentLoaded(const AJson: string; const AError: string);
var
  LInfo: string;
  LRoomCount: Integer;
  LText: string;
  LTruvaID: string;
begin
  LText      := '';
  LTruvaID   := '';
  LRoomCount := 0;
  LInfo      := AError;
  if AError = '' then
  begin
    ReadItems(AJson,
      procedure(ARow: TJSONObject)
      begin
        LText      := TJsonHelper.Str(ARow, 'XmlText');
        LTruvaID   := TJsonHelper.Str(ARow, 'TruvaID');
        LRoomCount := TJsonHelper.Int(ARow, 'RoomCount');
      end);
    if LRoomCount = 0 then
      LInfo := TLocalizer.Text('Edf.NotExported', 'The contract is not exported to this operator.')
    else
      LInfo := Format(TLocalizer.Text('Edf.RoomCount', '%d room(s)'), [LRoomCount]);
  end;
  FFileName := Format('%s_%d_%s', [LTruvaID, FContractGrid.CurrentID, C_DOCUMENT_NAMES[tbcDocuments.TabIndex + 1]]);
  ShowDocument(LText, LInfo);
end;

procedure TfrmEdfControl.ShowDocument(const AText: string; const AInfo: string);
begin
  mmoXml.Lines.Text   := AText;
  lblDocument.Caption := AInfo;
  UpdateState;
end;

procedure TfrmEdfControl.mmoXmlKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = C_KEY_SELECT_ALL then
  begin
    Key := #0;
    mmoXml.SelectAll;
  end;
end;

procedure TfrmEdfControl.btnCopyClick(Sender: TObject);
begin
  Clipboard.AsText := mmoXml.Lines.Text;
end;

procedure TfrmEdfControl.btnSaveAsClick(Sender: TObject);
var
  LDialog: TSaveDialog;
begin
  LDialog := TSaveDialog.Create(nil);
  try
    LDialog.DefaultExt := C_XML_EXTENSION;
    LDialog.Filter     := C_XML_FILTER;
    LDialog.FileName   := FFileName + '.' + C_XML_EXTENSION;
    LDialog.Options    := LDialog.Options + [ofOverwritePrompt, ofPathMustExist];
    if LDialog.Execute then
    begin
      try
        // Belge kendini UTF-8 olarak bildirir; başına BOM yazılmaz.
        TFile.WriteAllBytes(LDialog.FileName, TEncoding.UTF8.GetBytes(mmoXml.Lines.Text));
      except
        on E: Exception do
          lblDocument.Caption := E.Message;
      end;
    end;
  finally
    LDialog.Free;
  end;
end;

end.
