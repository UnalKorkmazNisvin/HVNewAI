unit fDeletedContracts;

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Grids,
  uRecordGrid,
  fContracts;

type
  /// Silinen kontratlar ve duran kontratların silinen revizyonları (Sql\116 GetDeletedContractsList); seçilen kayıt
  /// silinmeden önceki haliyle geri alınır (CrudDeletedContracts, 10240 Delete yetkisi). Son silinen en üsttedir; liste
  /// en çok C_PAGE_SIZE satırdır, eskisi aramayla bulunur. Kontrat girişi eski sistemdeyken geri alma kapalıdır.
  TfrmDeletedContracts = class(TForm)
    pnlFilter: TPanel;
    edtSearch: TEdit;
    lblCount: TLabel;
    grdList: TDrawGrid;
    pnlButtons: TPanel;
    lblInfo: TLabel;
    btnRestore: TButton;
    btnCancel: TButton;
    tmrSearch: TTimer;
    procedure btnRestoreClick(Sender: TObject);
    procedure edtSearchChange(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormResize(Sender: TObject);
    procedure tmrSearchTimer(Sender: TObject);
  strict private
    FBusy: Boolean;
    FEntryOpen: Boolean;
    FResultID: Integer;
    /// Listenin satırları; tablodaki satırın numarası buradaki sırasıdır (1'den başlar).
    FItems: TContractItems;
    FListGrid: TRecordGrid;
    FUsages: TArray<TContractChoice>;
    procedure ListLoaded(const AJson: string; const AError: string);
    procedure ListSelected(Sender: TObject);
    procedure RestoreFinished(AID: Integer; const AError: string);
    function SelectedItem: TJSONObject;
    procedure Setup(const AChoices: TArray<TContractChoice>);
    procedure ShowRows(ARoot: TJSONObject);
    procedure StartList;
    procedure StartRestore(AContractID: Integer; const ADataJson: string);
    procedure UpdateState;
    function UsageName(AID: Integer): string;
  public
    destructor Destroy; override;
    /// AChoices: kontrat ekranının seçim listeleri (kullanım adları). Geri alınan kontratın numarasını döndürür;
    /// vazgeçilirse 0.
    class function Execute(const AChoices: TArray<TContractChoice>): Integer; static;
  end;

implementation

{$R *.dfm}

uses
  System.Generics.Collections,
  System.Threading,
  uApiClient,
  uAppContext,
  uAppTheme,
  uJsonHelper,
  uLocalizer,
  uNavPane;

const
  C_CAP_LOADING     = 23713;   // Loading...
  C_CAP_SEARCH      = 10193;   // Search (Bul)
  C_CAP_CONTRACT_NO = 11898;   // Contract # (Kontrat No)
  C_CAP_REVISION_NO = 23076;   // Revision No (Revizyon No)
  C_CAP_HOTEL       = 10740;   // Hotel (Otel)
  C_CAP_OPERATOR    = 10035;   // Tour Operator (Tur Operatörü)
  C_CAP_SEASON      = 11934;   // Season (Sezon)
  C_CAP_BOARD       = 10672;   // Board (Pansiyon Tipi)
  C_CAP_CURRENCY    = 11890;   // Currency (Döviz)
  C_CAP_USAGE       = 11352;   // Usage (Kullanım)
  C_CAP_DATE_FROM   = 10747;   // Date From (Başlama Tarihi)
  C_CAP_DATE_TO     = 10748;   // Date To (Bitiş Tarihi)
  C_CAP_SALES_FROM  = 22320;   // Sales Start Date (Satış Başlama)
  C_CAP_SALES_TO    = 22321;   // Sales End Date (Satış Bitiş)
  C_ENTITY_DELETED  = 'deletedcontracts';
  C_FIELD_ITEMS     = 'items';
  C_KIND_USAGE      = 'Usage';
  C_FLAG_ON         = 1;
  C_NO_ID           = 0;
  C_PAGE_SIZE       = 500;     // sunucunun üst sınırı

{ TfrmDeletedContracts }

class function TfrmDeletedContracts.Execute(const AChoices: TArray<TContractChoice>): Integer;
var
  LForm: TfrmDeletedContracts;
begin
  LForm := TfrmDeletedContracts.Create(Application);
  try
    LForm.Setup(AChoices);
    if LForm.ShowModal = mrOk then
      Result := LForm.FResultID
    else
      Result := C_NO_ID;
  finally
    LForm.Free;
  end;
end;

destructor TfrmDeletedContracts.Destroy;
begin
  OnResize := nil;
  FItems.Free;
  inherited;
end;

procedure TfrmDeletedContracts.Setup(const AChoices: TArray<TContractChoice>);
begin
  FUsages := AChoices;
  FItems  := TContractItems.Create(True);
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlFilter, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlButtons, C_NAV_COLOR_CONTENT);
  Caption             := TLocalizer.Text('Contracts.Deleted', 'Deleted Contracts');
  btnRestore.Caption  := TLocalizer.Text('Contracts.Restore', 'Restore');
  edtSearch.TextHint  := TLocalizer.Caption(C_CAP_SEARCH, 'Search');
  lblInfo.Font.Color  := C_NAV_COLOR_SUBTLE;
  lblCount.Font.Color := C_NAV_COLOR_SUBTLE;
  FListGrid := TRecordGrid.CreateFor(grdList, [TLocalizer.Caption(C_CAP_CONTRACT_NO, 'Contract #'),
    TLocalizer.Caption(C_CAP_REVISION_NO, 'Revision No'), TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'),
    TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'), TLocalizer.Caption(C_CAP_SEASON, 'Season'),
    TLocalizer.Caption(C_CAP_BOARD, 'Board'), TLocalizer.Caption(C_CAP_CURRENCY, 'Currency'),
    TLocalizer.Caption(C_CAP_USAGE, 'Usage'), TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'),
    TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'), TLocalizer.Caption(C_CAP_SALES_FROM, 'Sales Start Date'),
    TLocalizer.Caption(C_CAP_SALES_TO, 'Sales End Date'), TLocalizer.Text('Contracts.DeletedBy', 'Deleted By'),
    TLocalizer.Text('Contracts.DeletedAt', 'Deleted At')],
    [80, 90, 0, 100, 65, 75, 60, 65, 90, 90, 90, 90, 130, 140], [0, 1]);
  FListGrid.OnSelect := ListSelected;
  StartList;
end;

procedure TfrmDeletedContracts.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Yanıt pencereye döneceği için istek sürerken pencere kapatılmaz.
  CanClose := not FBusy;
end;

procedure TfrmDeletedContracts.FormResize(Sender: TObject);
begin
  if FListGrid <> nil then
    FListGrid.SizeColumns;
end;

procedure TfrmDeletedContracts.UpdateState;
begin
  btnRestore.Enabled := FEntryOpen and not FBusy and (SelectedItem <> nil);
  btnCancel.Enabled  := not FBusy;
end;

function TfrmDeletedContracts.SelectedItem: TJSONObject;
begin
  Result := nil;
  if (FListGrid.CurrentID > C_NO_ID) and (FListGrid.CurrentID <= FItems.Count) then
    Result := FItems[FListGrid.CurrentID - 1];
end;

function TfrmDeletedContracts.UsageName(AID: Integer): string;
var
  LChoice: TContractChoice;
begin
  Result := '';
  for LChoice in FUsages do
  begin
    if (LChoice.Kind = C_KIND_USAGE) and (LChoice.ID = AID) then
      Result := LChoice.Name;
  end;
end;

{ Liste }

procedure TfrmDeletedContracts.edtSearchChange(Sender: TObject);
begin
  // Arama yazılırken her tuşta istek gitmesin: kısa bir beklemeden sonra okunur.
  tmrSearch.Enabled := False;
  tmrSearch.Enabled := True;
end;

procedure TfrmDeletedContracts.tmrSearchTimer(Sender: TObject);
begin
  if FBusy then
    Exit;   // sunucu beklenirken zamanlayıcı açık kalır, sonra yeniden dener
  tmrSearch.Enabled := False;
  StartList;
end;

procedure TfrmDeletedContracts.ListSelected(Sender: TObject);
begin
  UpdateState;
end;

procedure TfrmDeletedContracts.StartList;
var
  LClient: THVApiClient;
  LFilter: TJSONObject;
  LFilterJson: string;
  LSelf: TfrmDeletedContracts;
begin
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair('Language', TLocalizer.Language);
    LFilter.AddPair('Search', Trim(edtSearch.Text));
    LFilter.AddPair('Page', TJSONNumber.Create(1));
    LFilter.AddPair('PageSize', TJSONNumber.Create(C_PAGE_SIZE));
    LFilterJson := LFilter.ToJSON;
  finally
    LFilter.Free;
  end;
  LClient := TAppContext.Client;
  LSelf   := Self;
  FBusy   := True;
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
        LResult := LClient.EntityList(C_ENTITY_DELETED, LFilterJson);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          LSelf.ListLoaded(LResult, LError);
        end);
    end);
end;

procedure TfrmDeletedContracts.ListLoaded(const AJson: string; const AError: string);
var
  LRoot: TJSONValue;
begin
  FBusy            := False;
  lblInfo.Caption  := AError;
  lblCount.Caption := '';
  FItems.Clear;
  FListGrid.SetRows(nil, C_NO_ID);
  if AError = '' then
  begin
    LRoot := TJSONObject.ParseJSONValue(AJson);
    try
      if LRoot is TJSONObject then
        ShowRows(TJSONObject(LRoot));
    finally
      LRoot.Free;
    end;
  end;
  UpdateState;
end;

procedure TfrmDeletedContracts.ShowRows(ARoot: TJSONObject);
var
  LItem: TJSONObject;
  LItems: TJSONValue;
  LRevision: string;
  LRows: TArray<TRecordRow>;
  LValue: TJSONValue;
begin
  LItems := TJsonHelper.Find(ARoot, C_FIELD_ITEMS);
  if not (LItems is TJSONArray) then
    Exit;
  LRows := nil;
  for LValue in TJSONArray(LItems) do
  begin
    if LValue is TJSONObject then
      FItems.Add(TJSONObject(LValue.Clone));
  end;
  for LItem in FItems do
  begin
    // Boş revizyon numarası kontratın kendisidir.
    LRevision := '';
    if TJsonHelper.Int(LItem, 'RevisionID') <> C_NO_ID then
      LRevision := TJsonHelper.Str(LItem, 'RevisionNo');
    LRows := LRows + [TRecordRow.Create(Length(LRows) + 1, [TJsonHelper.Str(LItem, 'ContractID'), LRevision,
      TJsonHelper.Str(LItem, 'HotelName'), TJsonHelper.Str(LItem, 'OperatorCode'),
      TJsonHelper.Str(LItem, 'SeasonCode'), TJsonHelper.Str(LItem, 'BoardCode'),
      TJsonHelper.Str(LItem, 'CurrencyCode'), UsageName(TJsonHelper.Int(LItem, 'UsageID')),
      TJsonHelper.Str(LItem, 'DateFrom'), TJsonHelper.Str(LItem, 'DateTo'), TJsonHelper.Str(LItem, 'SalesFrom'),
      TJsonHelper.Str(LItem, 'SalesTo'), TJsonHelper.Str(LItem, 'DeletedByName'),
      TJsonHelper.LocalTimeText(TJsonHelper.Str(LItem, 'DeletedAt'))])];
  end;
  FListGrid.SetRows(LRows, C_NO_ID);
  if FItems.Count = 0 then
    lblInfo.Caption := TLocalizer.Text('Contracts.NoDeleted', 'There is no deleted contract.')
  else
  begin
    FEntryOpen       := TJsonHelper.Int(FItems[0], 'EntryOpen') = C_FLAG_ON;
    lblCount.Caption := Format('%d / %d', [FItems.Count, TJsonHelper.Int(FItems[0], 'TotalCount')]);
    if FEntryOpen then
      lblInfo.Caption := TLocalizer.Text('Contracts.RestoreInfo',
        'The contract comes back as it was before it was deleted. If it was published, it goes on sale again.')
    else
      lblInfo.Caption := TLocalizer.Text('Contracts.RestoreClosed',
        'Contracts are still entered in the old system. They cannot be restored here yet.');
  end;
end;

{ Geri alma }

procedure TfrmDeletedContracts.btnRestoreClick(Sender: TObject);
var
  LItem: TJSONObject;
begin
  LItem := SelectedItem;
  if FBusy or not FEntryOpen or (LItem = nil) then
    Exit;
  StartRestore(TJsonHelper.Int(LItem, 'ContractID'),
    Format('{"RevisionID":%d}', [TJsonHelper.Int(LItem, 'RevisionID')]));
end;

procedure TfrmDeletedContracts.StartRestore(AContractID: Integer; const ADataJson: string);
var
  LClient: THVApiClient;
  LDataJson: string;
  LSelf: TfrmDeletedContracts;
begin
  LClient   := TAppContext.Client;
  LDataJson := ADataJson;
  LSelf     := Self;
  FBusy     := True;
  lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  UpdateState;
  TTask.Run(
    procedure
    var
      LError: string;
    begin
      LError := '';
      try
        LClient.EntitySave(C_ENTITY_DELETED, AContractID, LDataJson);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          LSelf.RestoreFinished(AContractID, LError);
        end);
    end);
end;

procedure TfrmDeletedContracts.RestoreFinished(AID: Integer; const AError: string);
begin
  FBusy           := False;
  lblInfo.Caption := AError;
  UpdateState;
  if AError = '' then
  begin
    FResultID   := AID;
    ModalResult := mrOk;
  end;
end;

end.
