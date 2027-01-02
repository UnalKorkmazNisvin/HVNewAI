unit fTicketBooklets;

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
  fContractRow,
  uRecordGrid;

type
  /// Rehberler > seçili rehberin koçanları > seçili koçanın biletleri.
  TBookletPane = (bpGuides, bpBooklets, bpTickets);

  /// Bilet koçanları (Sql\152; 10320): koçan kaydedilince numara aralığının biletlerini sunucu açar. Satılmış bileti
  /// olan koçan değiştirilmez ve silinmez (sunucu denetler). 'TicketEntryOpen' kapalıyken ekran salt okunurdur.
  /// Tag = FormID.
  TfrmTicketBooklets = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    btnRefresh: TButton;
    pnlGuides: TPanel;
    pnlGuidesTools: TPanel;
    lblGuides: TLabel;
    grdGuides: TDrawGrid;
    pnlBooklets: TPanel;
    pnlBookletsTools: TPanel;
    lblBooklets: TLabel;
    btnNew: TButton;
    btnEdit: TButton;
    btnDelete: TButton;
    grdBooklets: TDrawGrid;
    pnlTickets: TPanel;
    pnlTicketsTools: TPanel;
    lblTickets: TLabel;
    grdTickets: TDrawGrid;
    procedure FormResize(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnRecordClick(Sender: TObject);
    procedure btnDeleteClick(Sender: TObject);
  strict private
    FEntryOpen: Boolean;
    FFields: array[TBookletPane] of TArray<string>;
    FGens: array[TBookletPane] of Integer;
    FGrids: array[TBookletPane] of TRecordGrid;
    FPending: Integer;
    FRows: array[TBookletPane] of TJSONObject;
    function BookletSetup(AItem: TJSONObject): TContractRowSetup;
    function CanWrite(AAction: Integer): Boolean;
    function CellText(AItem: TJSONObject; const AField: string): string;
    procedure ClearPane(APane: TBookletPane);
    function CurrentItem(APane: TBookletPane): TJSONObject;
    procedure GridSelect(Sender: TObject);
    function Items(APane: TBookletPane): TArray<TJSONObject>;
    procedure LoadPane(APane: TBookletPane; ASelectID: Integer);
    procedure PaneLoaded(APane: TBookletPane; AGen: Integer; const AJson: string; const AError: string;
      ASelectID: Integer);
    procedure RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
    procedure SetPending(ADelta: Integer);
    procedure Setup(AFormID: Integer; const ATitle: string);
    procedure SetupGrids;
    procedure ShowInfo(const AText: string);
    procedure ShowRows(APane: TBookletPane; ASelectID: Integer);
    procedure UpdateButtons;
  public
    class function Supports(const AEntity: string): Boolean; static;
    /// Ekranı AParent içine gömülü açar. Dönen formun sahibi AParent'tır; çağıran, Busy True iken formu serbest
    /// bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; AFormID: Integer;
      const ATitle: string): TfrmTicketBooklets; static;
    destructor Destroy; override;
    /// Sunucudan yanıt bekleniyor.
    function Busy: Boolean;
  end;

implementation

{$R *.dfm}

uses
  System.Math,
  Winapi.Windows,
  uApiClient,
  uAppContext,
  uAppTheme,
  uContractTexts,
  uFieldPanel,
  uFormRequest,
  uJsonHelper,
  uLocalizer,
  uNavPane,
  uUserGrants,
  fMessage;

const
  C_ENTITY          = 'ticketbooklets';
  // GetTicketBookletsList @View: tablo sırasıyla rehberler, koçanlar, koçanın biletleri.
  C_VIEWS: array[TBookletPane] of Integer = (2, 0, 1);
  C_KEYS: array[TBookletPane] of string = ('GuideID', 'BookletID', 'TicketID');
  C_FIELD_STATUS    = 'Status';
  C_CAP_GUIDE       = 12287;   // Guide (Rehber)
  C_CAP_TICKETS     = 20528;   // Tickets
  C_CAP_TICKET      = 15721;   // Ticket No
  C_CAP_SERIAL      = 12205;   // Serial
  C_CAP_FIRST       = 12305;   // First No
  C_CAP_LAST        = 11940;   // Last No
  C_CAP_ISSUED      = 12543;   // Issue Date
  C_CAP_CANCELLED   = 10024;   // Cancelled
  C_CAP_NOTES       = 10243;   // Notes
  C_CAP_STATUS      = 10306;   // Status
  C_CAP_TOUR        = 11092;   // Tour
  C_CAP_SOLD        = 11081;   // Sales Date
  C_CAP_TOUR_DATE   = 15782;   // Tour Date
  C_CAP_HOTEL       = 10097;   // Hotel
  C_CAP_OPERATOR    = 11047;   // Operator
  C_CAP_PAYMENT     = 12074;   // Type of Payment
  C_CAP_AMOUNT      = 12105;   // Amount
  C_CAP_CURRENCY    = 11890;   // Currency
  C_CAP_NEW         = 10612;   // New
  C_CAP_LOADING     = 23713;   // Loading...
  C_MESSAGE_CONFIRM_DELETE = 20882;   // silme onayı (fBaseEdit ile aynı)
  C_CONFIRM_NO      = 2;
  C_ACTION_CREATE   = 0;
  C_ACTION_UPDATE   = 1;
  C_ACTION_DELETE   = 2;
  C_NO_ID           = 0;
  C_STATUS_FREE     = 0;
  C_STATUS_CANCELLED = 3;
  C_BOOKLET_SIZE    = 50;      // yeni koçanda önerilen bilet sayısı
  C_PERCENT         = 100;
  C_LEFT_SHARE      = 20;
  C_CENTER_SHARE    = 40;
  C_WIDTH_SHORT     = 62;
  C_WIDTH_DATE      = 84;
  C_WIDTH_NAME      = 150;
  C_WIDTH_FIELD     = 240;
  C_WIDTH_FIELD_NUM = 100;
  C_WIDTH_NOTES     = 494;
  C_MAX_SERIAL      = 5;
  C_MAX_NOTES       = 300;

class function TfrmTicketBooklets.Supports(const AEntity: string): Boolean;
begin
  Result := SameText(AEntity, C_ENTITY);
end;

class function TfrmTicketBooklets.CreateEmbedded(AParent: TWinControl; AFormID: Integer;
  const ATitle: string): TfrmTicketBooklets;
begin
  Result := TfrmTicketBooklets.Create(AParent);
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

destructor TfrmTicketBooklets.Destroy;
var
  LPane: TBookletPane;
begin
  OnResize := nil;
  for LPane := Low(TBookletPane) to High(TBookletPane) do
    FreeAndNil(FRows[LPane]);
  inherited;
end;

function TfrmTicketBooklets.Busy: Boolean;
begin
  Result := FPending > 0;
end;

procedure TfrmTicketBooklets.Setup(AFormID: Integer; const ATitle: string);
begin
  // Tag = FormID: başlık ve yetki bu numaradan gelir.
  Tag := AFormID;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlGuidesTools, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlBookletsTools, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlTicketsTools, C_NAV_COLOR_CONTENT);
  lblTitle.Caption    := ATitle;
  lblInfo.Font.Color  := C_NAV_COLOR_SUBTLE;
  btnEdit.Caption     := TLocalizer.Text('TourPrices.Edit', 'Edit');
  lblGuides.Caption   := TLocalizer.Caption(C_CAP_GUIDE, 'Guide');
  lblBooklets.Caption := TLocalizer.Text('TicketSales.Booklets', 'Ticket Booklets');
  lblTickets.Caption  := TLocalizer.Caption(C_CAP_TICKETS, 'Tickets');
  SetupGrids;
  FormResize(Self);
  UpdateButtons;
  LoadPane(bpGuides, C_NO_ID);
end;

procedure TfrmTicketBooklets.SetupGrids;
var
  LPane: TBookletPane;
  LUnused: string;
begin
  LUnused := TLocalizer.Text('TicketSales.Unused', 'Unused');
  FFields[bpGuides]   := ['GuideName', 'Free'];
  FFields[bpBooklets] := ['Serial', 'FirstNo', 'LastNo', 'IssuedOn', 'Free', 'Sold', 'Cancelled', 'Notes'];
  FFields[bpTickets]  := ['TicketCode', C_FIELD_STATUS, 'ExcursionName', 'SoldDate', 'TourDate', 'HotelName',
    'OperatorCode', 'PaymentName', 'Amount', 'CurrencyCode'];
  FGrids[bpGuides]   := TRecordGrid.CreateFor(grdGuides, [TLocalizer.Caption(C_CAP_GUIDE, 'Guide'), LUnused],
    [0, C_WIDTH_SHORT], [1]);
  FGrids[bpBooklets] := TRecordGrid.CreateFor(grdBooklets, [TLocalizer.Caption(C_CAP_SERIAL, 'Serial'),
    TLocalizer.Caption(C_CAP_FIRST, 'First No'), TLocalizer.Caption(C_CAP_LAST, 'Last No'),
    TLocalizer.Caption(C_CAP_ISSUED, 'Issue Date'), LUnused, TLocalizer.Text('TicketSales.Used', 'Used'),
    TLocalizer.Caption(C_CAP_CANCELLED, 'Cancelled'), TLocalizer.Caption(C_CAP_NOTES, 'Notes')],
    [C_WIDTH_SHORT, C_WIDTH_SHORT, C_WIDTH_SHORT, C_WIDTH_DATE, C_WIDTH_SHORT, C_WIDTH_SHORT, C_WIDTH_SHORT, 0],
    [1, 2, 4, 5, 6]);
  FGrids[bpTickets]  := TRecordGrid.CreateFor(grdTickets, [TLocalizer.Caption(C_CAP_TICKET, 'Ticket No'),
    TLocalizer.Caption(C_CAP_STATUS, 'Status'), TLocalizer.Caption(C_CAP_TOUR, 'Tour'),
    TLocalizer.Caption(C_CAP_SOLD, 'Sales Date'), TLocalizer.Caption(C_CAP_TOUR_DATE, 'Tour Date'),
    TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'), TLocalizer.Caption(C_CAP_OPERATOR, 'Operator'),
    TLocalizer.Caption(C_CAP_PAYMENT, 'Type of Payment'), TLocalizer.Caption(C_CAP_AMOUNT, 'Amount'),
    TLocalizer.Caption(C_CAP_CURRENCY, 'Currency')],
    [C_WIDTH_DATE, C_WIDTH_SHORT, C_WIDTH_NAME, C_WIDTH_DATE, C_WIDTH_DATE, C_WIDTH_NAME, C_WIDTH_DATE, C_WIDTH_DATE,
    C_WIDTH_DATE, C_WIDTH_SHORT], [8]);
  for LPane := Low(TBookletPane) to High(TBookletPane) do
    FGrids[LPane].OnSelect := GridSelect;
end;

procedure TfrmTicketBooklets.FormResize(Sender: TObject);
var
  LPane: TBookletPane;
begin
  // DFM okunurken (kontroller henüz yokken) gelebilir.
  if (pnlGuides = nil) or (pnlBooklets = nil) or (FGrids[High(TBookletPane)] = nil) then
    Exit;
  pnlGuides.Width   := MulDiv(ClientWidth, C_LEFT_SHARE, C_PERCENT);
  pnlBooklets.Width := MulDiv(ClientWidth, C_CENTER_SHARE, C_PERCENT);
  for LPane := Low(TBookletPane) to High(TBookletPane) do
    FGrids[LPane].SizeColumns;
end;

// Yetki ve satışın bu sistemde açık olması; son denetim sunucudadır.
function TfrmTicketBooklets.CanWrite(AAction: Integer): Boolean;
begin
  case AAction of
    C_ACTION_CREATE: Result := TUserGrants.Can(Integer(Tag), gaCreate);
    C_ACTION_DELETE: Result := TUserGrants.Can(Integer(Tag), gaDelete);
  else
    Result := TUserGrants.Can(Integer(Tag), gaUpdate);
  end;
  Result := Result and FEntryOpen;
end;

procedure TfrmTicketBooklets.UpdateButtons;
var
  LBooklet: Boolean;
begin
  LBooklet           := FGrids[bpBooklets].CurrentID <> C_NO_ID;
  btnRefresh.Enabled := not Busy;
  btnNew.Enabled     := not Busy and (FGrids[bpGuides].CurrentID <> C_NO_ID) and CanWrite(C_ACTION_CREATE);
  btnEdit.Enabled    := not Busy and LBooklet and CanWrite(C_ACTION_UPDATE);
  btnDelete.Enabled  := not Busy and LBooklet and CanWrite(C_ACTION_DELETE);
end;

procedure TfrmTicketBooklets.SetPending(ADelta: Integer);
begin
  FPending := Max(0, FPending + ADelta);
  UpdateButtons;
end;

procedure TfrmTicketBooklets.ShowInfo(const AText: string);
begin
  lblInfo.Caption := AText;
  if (AText = '') and not FEntryOpen then
    lblInfo.Caption := TLocalizer.Text('TicketSales.EntryClosed',
      'Tour tickets are still sold in the old system. This screen is view only.');
  lblInfo.Hint     := lblInfo.Caption;
  lblInfo.ShowHint := True;
end;

procedure TfrmTicketBooklets.RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
var
  LDone: TProc<string, string>;
  LSelf: TfrmTicketBooklets;
begin
  LDone := ADone;
  LSelf := Self;
  SetPending(1);
  TFormRequest.Run(Self, AWork,
    procedure(AResult: string; AError: string)
    begin
      LSelf.SetPending(-1);
      LDone(AResult, AError);
    end);
end;

{ ---------- Tablolar ---------- }

function TfrmTicketBooklets.Items(APane: TBookletPane): TArray<TJSONObject>;
var
  LIndex: Integer;
  LItems: TJSONValue;
begin
  Result := nil;
  LItems := nil;
  if FRows[APane] <> nil then
    LItems := TJsonHelper.Find(FRows[APane], 'items');
  if not (LItems is TJSONArray) then
    Exit;
  for LIndex := 0 to TJSONArray(LItems).Count - 1 do
  begin
    if TJSONArray(LItems).Items[LIndex] is TJSONObject then
      Result := Result + [TJSONObject(TJSONArray(LItems).Items[LIndex])];
  end;
end;

function TfrmTicketBooklets.CurrentItem(APane: TBookletPane): TJSONObject;
var
  LItem: TJSONObject;
begin
  Result := nil;
  for LItem in Items(APane) do
  begin
    if TJsonHelper.Int(LItem, C_KEYS[APane]) = FGrids[APane].CurrentID then
      Result := LItem;
  end;
end;

function TfrmTicketBooklets.CellText(AItem: TJSONObject; const AField: string): string;
begin
  Result := TJsonHelper.Str(AItem, AField);
  if AField = C_FIELD_STATUS then
  begin
    case TJsonHelper.Int(AItem, AField) of
      C_STATUS_FREE:      Result := TLocalizer.Text('TicketSales.Unused', 'Unused');
      C_STATUS_CANCELLED: Result := TLocalizer.Caption(C_CAP_CANCELLED, 'Cancelled');
    else
      Result := TLocalizer.Text('TicketSales.Used', 'Used');
    end;
  end
  else if AField = 'Amount' then
  begin
    Result := '';
    if TJsonHelper.Int(AItem, 'TicketSaleID') <> C_NO_ID then
      Result := AmountText(AItem, AField);
  end
  else if AField.EndsWith('Date') or AField.EndsWith('On') then
    Result := LocalDateText(Result);
end;

procedure TfrmTicketBooklets.ShowRows(APane: TBookletPane; ASelectID: Integer);
var
  LCells: TArray<string>;
  LField: string;
  LItem: TJSONObject;
  LRows: TArray<TRecordRow>;
begin
  LRows := nil;
  for LItem in Items(APane) do
  begin
    LCells := nil;
    for LField in FFields[APane] do
      LCells := LCells + [CellText(LItem, LField)];
    LRows := LRows + [TRecordRow.Create(TJsonHelper.Int(LItem, C_KEYS[APane]), LCells)];
  end;
  FGrids[APane].SetRows(LRows, ASelectID);
  // Seçilecek kayıt yoksa ilk satır seçilir.
  if (FGrids[APane].CurrentID = C_NO_ID) and (Length(LRows) > 0) then
    FGrids[APane].SelectID(LRows[0].ID);
end;

procedure TfrmTicketBooklets.ClearPane(APane: TBookletPane);
var
  LPane: TBookletPane;
begin
  for LPane := APane to High(TBookletPane) do
  begin
    Inc(FGens[LPane]);
    FreeAndNil(FRows[LPane]);
    FGrids[LPane].SetRows(nil, C_NO_ID);
  end;
end;

// Tablo ve altındakiler boşaltılıp yeniden okunur; ASelectID (yoksa ilk satır) seçilir.
procedure TfrmTicketBooklets.LoadPane(APane: TBookletPane; ASelectID: Integer);
var
  LClient: THVApiClient;
  LFilterJson: string;
  LGen: Integer;
  LPane: TBookletPane;
  LSelectID: Integer;
  LSelf: TfrmTicketBooklets;
begin
  ClearPane(APane);
  UpdateButtons;
  if (APane <> bpGuides) and (FGrids[Pred(APane)].CurrentID = C_NO_ID) then
    Exit;
  LFilterJson := Format('{"Language":"%s","View":%d', [TLocalizer.Language, C_VIEWS[APane]]);
  if APane <> bpGuides then
    LFilterJson := LFilterJson + Format(',"%s":%d', [C_KEYS[Pred(APane)], FGrids[Pred(APane)].CurrentID]);
  LFilterJson := LFilterJson + '}';
  LClient     := TAppContext.Client;
  LGen        := FGens[APane];
  LPane       := APane;
  LSelectID   := ASelectID;
  LSelf       := Self;
  ShowInfo(TLocalizer.Caption(C_CAP_LOADING, 'Loading...'));
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.PaneLoaded(LPane, LGen, AJson, AError, LSelectID);
    end);
end;

procedure TfrmTicketBooklets.PaneLoaded(APane: TBookletPane; AGen: Integer; const AJson: string;
  const AError: string; ASelectID: Integer);
var
  LItems: TArray<TJSONObject>;
  LRoot: TJSONValue;
begin
  // Bu arada başka bir satır seçildiyse yanıt atılır.
  if AGen <> FGens[APane] then
    Exit;
  if AError <> '' then
  begin
    ShowInfo(AError);
    Exit;
  end;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  if LRoot is TJSONObject then
  begin
    FreeAndNil(FRows[APane]);
    FRows[APane] := TJSONObject(LRoot);
  end
  else
    LRoot.Free;
  if APane = bpGuides then
  begin
    LItems     := Items(bpGuides);
    FEntryOpen := (Length(LItems) > 0) and (TJsonHelper.Int(LItems[0], 'EntryOpen') = 1);
  end;
  ShowRows(APane, ASelectID);
  if APane < High(TBookletPane) then
    LoadPane(Succ(APane), C_NO_ID);
  if not Busy then
    ShowInfo('');
  UpdateButtons;
end;

procedure TfrmTicketBooklets.GridSelect(Sender: TObject);
begin
  if Sender = FGrids[bpGuides] then
    LoadPane(bpBooklets, C_NO_ID)
  else if Sender = FGrids[bpBooklets] then
    LoadPane(bpTickets, C_NO_ID);
  UpdateButtons;
end;

procedure TfrmTicketBooklets.btnRefreshClick(Sender: TObject);
begin
  if not Busy then
    LoadPane(bpGuides, FGrids[bpGuides].CurrentID);
end;

{ ---------- Koçan ---------- }

// Yeni koçanda rehberin serisi ve son numaradan sonrası önerilir.
function TfrmTicketBooklets.BookletSetup(AItem: TJSONObject): TContractRowSetup;
var
  LGuide: TJSONObject;
  LNext: Integer;
begin
  LGuide             := CurrentItem(bpGuides);
  Result             := Default(TContractRowSetup);
  Result.Title       := TLocalizer.Text('TicketSales.Booklet', 'Ticket Booklet') + ' | ' +
    TJsonHelper.Str(LGuide, 'GuideName');
  Result.Entity      := C_ENTITY;
  Result.EntryOpen   := FEntryOpen;
  Result.ParentField := C_KEYS[bpGuides];
  Result.ParentID    := FGrids[bpGuides].CurrentID;
  Result.Fields := [
    TContractRowField.Create('Serial', TLocalizer.Caption(C_CAP_SERIAL, 'Serial'), fkText, C_WIDTH_FIELD_NUM,
      C_MAX_SERIAL),
    TContractRowField.Create('FirstNo', TLocalizer.Caption(C_CAP_FIRST, 'First No'), fkInteger, C_WIDTH_FIELD_NUM),
    TContractRowField.Create('LastNo', TLocalizer.Caption(C_CAP_LAST, 'Last No'), fkInteger, C_WIDTH_FIELD_NUM),
    TContractRowField.Create('IssuedOn', TLocalizer.Caption(C_CAP_ISSUED, 'Issue Date'), fkDate, C_WIDTH_FIELD_NUM),
    TContractRowField.Create('Notes', TLocalizer.Caption(C_CAP_NOTES, 'Notes'), fkText, C_WIDTH_NOTES, C_MAX_NOTES)];
  if AItem <> nil then
  begin
    Result.ID     := TJsonHelper.Int(AItem, C_KEYS[bpBooklets]);
    Result.Values := AItem.ToJSON;
  end
  else
  begin
    LNext         := TJsonHelper.Int(LGuide, 'NextNo');
    Result.Title  := Result.Title + ' | ' + TLocalizer.Caption(C_CAP_NEW, 'New');
    Result.Values := Format('{"Serial":"%s","FirstNo":%d,"LastNo":%d,"IssuedOn":"%s"}', [
      TJsonHelper.Str(LGuide, 'Serial').Replace('\', '\\').Replace('"', '\"'), LNext, LNext + C_BOOKLET_SIZE - 1,
      FormatDateTime('yyyy-mm-dd', Date)]);
  end;
end;

procedure TfrmTicketBooklets.btnRecordClick(Sender: TObject);
var
  LID: Integer;
  LItem: TJSONObject;
begin
  if Busy then
    Exit;
  LItem := nil;
  if Sender = btnEdit then
    LItem := CurrentItem(bpBooklets);
  LID := TfrmContractRow.Execute(BookletSetup(LItem));
  if LID <> C_NO_ID then
    LoadPane(bpGuides, FGrids[bpGuides].CurrentID);
end;

procedure TfrmTicketBooklets.btnDeleteClick(Sender: TObject);
var
  LClient: THVApiClient;
  LID: Integer;
  LSelf: TfrmTicketBooklets;
begin
  LID := FGrids[bpBooklets].CurrentID;
  if not btnDelete.Enabled or not TfrmMessage.Confirm(C_MESSAGE_CONFIRM_DELETE, C_CONFIRM_NO,
    TLocalizer.Message(C_MESSAGE_CONFIRM_DELETE, 'Delete this record?')) then
    Exit;
  LClient := TAppContext.Client;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      LClient.EntityDelete(C_ENTITY, LID);
      Result := '';
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.ShowInfo(AError)
      else
        LSelf.LoadPane(bpGuides, LSelf.FGrids[bpGuides].CurrentID);
    end);
end;

end.
