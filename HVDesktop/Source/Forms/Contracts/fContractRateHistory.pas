unit fContractRateHistory;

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
  Vcl.Grids,
  uContractPrices,
  uRecordGrid;

type
  /// Seçili fiyat hücresinin geçmişi (Sql\122 GetContractRateHistoryList; eski RatesHistory penceresi). Son değişiklik
  /// en üsttedir; bir önceki satırdan farklı olan hücre renklidir. Kombinasyon hücresinde kombinasyonun fiyatları,
  /// oda hücresinde baz fiyat, formül ve birim fiyat görünür.
  TfrmContractRateHistory = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblCount: TLabel;
    grdList: TDrawGrid;
    pnlButtons: TPanel;
    lblInfo: TLabel;
    btnCancel: TButton;
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormResize(Sender: TObject);
  strict private
    FBusy: Boolean;
    FCell: TPriceCell;
    FListGrid: TRecordGrid;
    FRows: TArray<TRecordRow>;
    procedure CellColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
    function Cells(AItem: TJSONObject): TArray<string>;
    procedure ListLoaded(const AJson: string; const AError: string);
    procedure Setup(const ACell: TPriceCell);
    procedure StartList;
  public
    destructor Destroy; override;
    class procedure Execute(const ACell: TPriceCell); static;
  end;

implementation

{$R *.dfm}

uses
  System.Generics.Collections,
  System.Threading,
  uApiClient,
  uAppContext,
  uAppTheme,
  uContractTexts,
  uDesignTokens,
  uJsonHelper,
  uLocalizer,
  uNavPane;

const
  C_ENTITY_HISTORY     = 'contractratehistory';
  C_FIELD_ITEMS        = 'items';
  C_NO_ID              = 0;
  C_INFO_COLUMNS       = 3;       // zaman, kullanıcı ve bilgisayar: her satırda değişir, renklenmez
  C_CAP_LOADING        = 23713;   // Loading...
  C_CAP_CHANGED_AT     = 23742;   // Changed at (Değişiklik zamanı)
  C_CAP_USER           = 11868;   // User (Kullanıcı)
  C_CAP_TERMINAL       = 12456;   // Terminal
  C_CAP_FORMULA        = 22235;   // Formula (Formül)
  C_CAP_ADULT_MULTIPLY = 22334;   // Adult Multiply (Yetişkin Çarpan)
  C_CAP_CHILD_MULTIPLY = 22335;   // Child Multiply (Çocuk Çarpan)
  C_CAP_TOTAL_RECORDS  = 22445;   // Total Records : (Toplam Kayıt :)

{ TfrmContractRateHistory }

class procedure TfrmContractRateHistory.Execute(const ACell: TPriceCell);
var
  LForm: TfrmContractRateHistory;
begin
  LForm := TfrmContractRateHistory.Create(Application);
  try
    LForm.Setup(ACell);
    LForm.ShowModal;
  finally
    LForm.Free;
  end;
end;

destructor TfrmContractRateHistory.Destroy;
begin
  OnResize := nil;
  inherited;
end;

procedure TfrmContractRateHistory.Setup(const ACell: TPriceCell);
var
  LTitles: TArray<string>;
  LUnitPrice: string;
begin
  FCell := ACell;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlButtons, C_NAV_COLOR_CONTENT);
  Caption             := TLocalizer.Text('Contracts.PriceHistory', 'Price History');
  lblTitle.Caption    := ACell.Title;
  lblInfo.Font.Color  := C_NAV_COLOR_SUBTLE;
  lblCount.Font.Color := C_NAV_COLOR_SUBTLE;
  LUnitPrice          := TLocalizer.Text('Contracts.UnitPrice', 'Unit Price');
  LTitles             := [TLocalizer.Caption(C_CAP_CHANGED_AT, 'Changed at'), TLocalizer.Caption(C_CAP_USER, 'User'),
    TLocalizer.Caption(C_CAP_TERMINAL, 'Terminal')];
  if ACell.ContractPaxID = C_NO_ID then
    FListGrid := TRecordGrid.CreateFor(grdList, LTitles + [TLocalizer.Text('Contracts.BasePrice', 'Base Price'),
      TLocalizer.Caption(C_CAP_FORMULA, 'Formula'), LUnitPrice], [160, 0, 160, 110, 110, 110], [3, 5])
  else
    FListGrid := TRecordGrid.CreateFor(grdList, LTitles + [LUnitPrice,
      TLocalizer.Caption(C_CAP_ADULT_MULTIPLY, 'Adult Multiply'),
      TLocalizer.Caption(C_CAP_CHILD_MULTIPLY, 'Child Multiply'),
      TLocalizer.Text('Contracts.AdultPrice', 'Adult Price'),
      TLocalizer.Text('Contracts.ChildPrice', 'Child Price'), TLocalizer.Text('Contracts.TotalPrice', 'Total Price')],
      [160, 0, 160, 100, 110, 110, 110, 100, 110], [3, 4, 5, 6, 7, 8]);
  FListGrid.OnCellColor := CellColor;
  StartList;
end;

procedure TfrmContractRateHistory.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Yanıt pencereye döneceği için istek sürerken pencere kapatılmaz.
  CanClose := not FBusy;
end;

procedure TfrmContractRateHistory.FormResize(Sender: TObject);
begin
  if FListGrid <> nil then
    FListGrid.SizeColumns;
end;

// Satırın numarası FRows'taki sırasıdır (1'den başlar); altındaki satır bir önceki değişikliktir.
procedure TfrmContractRateHistory.CellColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
begin
  if (AID < 1) or (AID >= Length(FRows)) or (ACol < C_INFO_COLUMNS) then
    Exit;
  if FRows[AID - 1].Cells[ACol] <> FRows[AID].Cells[ACol] then
  begin
    ABack := C_TOKEN_COLOR_STATUS_CAUTION_BACKGROUND;
    AText := C_TOKEN_COLOR_TEXT_PRIMARY;
  end;
end;

function TfrmContractRateHistory.Cells(AItem: TJSONObject): TArray<string>;
begin
  Result := [TJsonHelper.LocalTimeText(TJsonHelper.Str(AItem, 'ChangedAt')), TJsonHelper.Str(AItem, 'UserName'),
    TJsonHelper.Str(AItem, 'UserTerminal')];
  if FCell.ContractPaxID = C_NO_ID then
    Result := Result + [PriceText(AItem, 'BaseRate'), TJsonHelper.Str(AItem, 'BaseFormula'),
      PriceText(AItem, 'UnitRate')]
  else
    Result := Result + [PriceText(AItem, 'UnitRate'), PriceText(AItem, 'AdultMultiply'),
      PriceText(AItem, 'ChildMultiply'), PriceText(AItem, 'AdultRate'), PriceText(AItem, 'ChildRate'),
      PriceText(AItem, 'TotalRate')];
end;

procedure TfrmContractRateHistory.StartList;
var
  LClient: THVApiClient;
  LFilterJson: string;
  LSelf: TfrmContractRateHistory;
begin
  LFilterJson := Format('{"Language":"%s","ContractRoomID":%d,"PeriodID":%d,"ContractPaxID":%d}',
    [TLocalizer.Language, FCell.ContractRoomID, FCell.PeriodID, FCell.ContractPaxID]);
  LClient           := TAppContext.Client;
  LSelf             := Self;
  FBusy             := True;
  btnCancel.Enabled := False;
  lblInfo.Caption   := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  TTask.Run(
    procedure
    var
      LError: string;
      LResult: string;
    begin
      LError  := '';
      LResult := '';
      try
        LResult := LClient.EntityList(C_ENTITY_HISTORY, LFilterJson);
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

procedure TfrmContractRateHistory.ListLoaded(const AJson: string; const AError: string);
var
  LItem: TJSONValue;
  LItems: TJSONValue;
  LRoot: TJSONValue;
begin
  FBusy             := False;
  btnCancel.Enabled := True;
  lblInfo.Caption   := AError;
  FRows             := nil;
  if AError <> '' then
    Exit;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := nil;
    if LRoot is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LRoot), C_FIELD_ITEMS);
    if LItems is TJSONArray then
    begin
      for LItem in TJSONArray(LItems) do
      begin
        if LItem is TJSONObject then
          FRows := FRows + [TRecordRow.Create(Length(FRows) + 1, Cells(TJSONObject(LItem)))];
      end;
    end;
  finally
    LRoot.Free;
  end;
  FListGrid.SetRows(FRows, C_NO_ID);
  lblCount.Caption := TLocalizer.Caption(C_CAP_TOTAL_RECORDS, 'Total Records :') + ' ' + IntToStr(Length(FRows));
  if Length(FRows) = 0 then
    lblInfo.Caption := TLocalizer.Text('Contracts.NoPriceHistory', 'This price has never been entered.')
  else
    lblInfo.Caption := TLocalizer.Text('Contracts.PriceHistoryHint',
      'The latest change is at the top. The coloured values are the ones that changed.');
end;

end.
