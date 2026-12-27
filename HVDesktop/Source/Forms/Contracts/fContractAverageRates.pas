unit fContractAverageRates;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.JSON,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Grids,
  uRecordGrid;

type
  /// Seçili revizyonun ortalama fiyatları (Sql\122 GetContractAverageRatesList; eski ContractAverageRates penceresi).
  /// Üstte dönemler: her odanın birim fiyatı ve kontenjanın tamamı satılırsa dönemin cirosu. Altta odalar: gün
  /// ağırlıklı ortalama fiyat, kontenjan ve ciro. Son satırlar toplamdır; hesabın tamamı sunucudadır.
  TfrmContractAverageRates = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    grdPeriods: TDrawGrid;
    splRooms: TSplitter;
    grdRooms: TDrawGrid;
    pnlButtons: TPanel;
    lblInfo: TLabel;
    btnCancel: TButton;
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormResize(Sender: TObject);
  strict private
    FBusy: Boolean;
    FContractID: Integer;
    FRevisionID: Integer;
    FPeriodGrid: TRecordGrid;
    FRoomGrid: TRecordGrid;
    procedure ListLoaded(const AJson: string; const AError: string);
    procedure Setup(AContractID: Integer; ARevisionID: Integer; const ATitle: string);
    procedure ShowPeriods(AItems: TList<TJSONObject>);
    procedure ShowRooms(AItems: TList<TJSONObject>);
    procedure StartList;
  public
    destructor Destroy; override;
    class procedure Execute(AContractID: Integer; ARevisionID: Integer; const ATitle: string); static;
  end;

implementation

{$R *.dfm}

uses
  System.Threading,
  uApiClient,
  uAppContext,
  uAppTheme,
  uContractTexts,
  uJsonHelper,
  uLocalizer,
  uNavPane;

const
  C_ENTITY_AVERAGES   = 'contractaveragerates';
  C_FIELD_ITEMS       = 'items';
  C_FIELD_ROOM        = 'ContractRoomID';
  C_FIELD_PERIOD      = 'PeriodID';
  C_NO_ID             = 0;
  C_PERIOD_COLUMNS    = 4;       // odalardan önceki kolonlar
  C_WIDTH_ROOM        = 90;
  C_WIDTH_TURNOVER    = 140;
  C_CAP_LOADING       = 23713;   // Loading...
  C_CAP_AVERAGE_RATES = 22239;   // Average Rates (Ortalama Fiyatlar)
  C_CAP_AVERAGE_PRICE = 13991;   // Average Price (Ortalama Fiyat)
  C_CAP_CODE          = 10615;   // Code (Kodu)
  C_CAP_ROOM          = 10691;   // Room (Oda)
  C_CAP_DATE_FROM     = 10747;   // Date From (Başlama Tarihi)
  C_CAP_DATE_TO       = 10748;   // Date To (Bitiş Tarihi)
  C_CAP_DAYS          = 15014;   // Days (Gün Sayı)
  C_CAP_ALLOTMENT     = 10174;   // Allotment (Kontenjan)
  C_CAP_TOTAL_BEDS    = 11189;   // Total Beds (Toplam Yatak)
  C_CAP_TOTAL         = 12655;   // Total (Toplam)

{ TfrmContractAverageRates }

class procedure TfrmContractAverageRates.Execute(AContractID: Integer; ARevisionID: Integer; const ATitle: string);
var
  LForm: TfrmContractAverageRates;
begin
  LForm := TfrmContractAverageRates.Create(Application);
  try
    LForm.Setup(AContractID, ARevisionID, ATitle);
    LForm.ShowModal;
  finally
    LForm.Free;
  end;
end;

destructor TfrmContractAverageRates.Destroy;
begin
  OnResize := nil;
  inherited;
end;

procedure TfrmContractAverageRates.Setup(AContractID: Integer; ARevisionID: Integer; const ATitle: string);
begin
  FContractID := AContractID;
  FRevisionID := ARevisionID;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlButtons, C_NAV_COLOR_CONTENT);
  Caption             := TLocalizer.Caption(C_CAP_AVERAGE_RATES, 'Average Rates');
  lblTitle.Caption    := ATitle;
  lblInfo.Font.Color  := C_NAV_COLOR_SUBTLE;
  FPeriodGrid := TRecordGrid.CreateFor(grdPeriods, [TLocalizer.Caption(C_CAP_CODE, 'Code'),
    TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From')], [60, 0], []);
  FRoomGrid := TRecordGrid.CreateFor(grdRooms, [TLocalizer.Caption(C_CAP_CODE, 'Code'),
    TLocalizer.Caption(C_CAP_ROOM, 'Room'), TLocalizer.Text('Contracts.PersonTurnover', 'Turnover per Person'),
    TLocalizer.Caption(C_CAP_AVERAGE_PRICE, 'Average Price'), TLocalizer.Caption(C_CAP_ALLOTMENT, 'Allotment'),
    TLocalizer.Text('Contracts.StandardBeds', 'Standard Beds'), TLocalizer.Caption(C_CAP_TOTAL_BEDS, 'Total Beds'),
    TLocalizer.Text('Contracts.TotalTurnover', 'Total Turnover')], [90, 0, 150, 120, 90, 110, 110, 160],
    [2, 3, 4, 5, 6, 7]);
  StartList;
end;

procedure TfrmContractAverageRates.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Yanıt pencereye döneceği için istek sürerken pencere kapatılmaz.
  CanClose := not FBusy;
end;

procedure TfrmContractAverageRates.FormResize(Sender: TObject);
begin
  if FRoomGrid = nil then
    Exit;
  FPeriodGrid.SizeColumns;
  FRoomGrid.SizeColumns;
end;

procedure TfrmContractAverageRates.StartList;
var
  LClient: THVApiClient;
  LFilterJson: string;
  LSelf: TfrmContractAverageRates;
begin
  LFilterJson := Format('{"Language":"%s","ContractID":%d,"RevisionID":%d}', [TLocalizer.Language, FContractID,
    FRevisionID]);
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
        LResult := LClient.EntityList(C_ENTITY_AVERAGES, LFilterJson);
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

procedure TfrmContractAverageRates.ListLoaded(const AJson: string; const AError: string);
var
  LItem: TJSONValue;
  LItems: TJSONValue;
  LList: TList<TJSONObject>;
  LRoot: TJSONValue;
begin
  FBusy             := False;
  btnCancel.Enabled := True;
  lblInfo.Caption   := AError;
  if AError <> '' then
    Exit;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    LList := TList<TJSONObject>.Create;
    try
      LItems := nil;
      if LRoot is TJSONObject then
        LItems := TJsonHelper.Find(TJSONObject(LRoot), C_FIELD_ITEMS);
      if LItems is TJSONArray then
      begin
        for LItem in TJSONArray(LItems) do
        begin
          if LItem is TJSONObject then
            LList.Add(TJSONObject(LItem));
        end;
      end;
      if LList.Count = 0 then
        lblInfo.Caption := TLocalizer.Text('Contracts.NoRoomPeriod', 'The revision has no room or period.')
      else
      begin
        ShowPeriods(LList);
        ShowRooms(LList);
        lblInfo.Caption := TLocalizer.Text('Contracts.AverageRatesHint',
          'Turnover is the unit price if the whole allotment is sold: allotment x standard beds x days. ' +
          'The average price is weighted by days, the total by days and beds.');
      end;
    finally
      LList.Free;
    end;
  finally
    LRoot.Free;
  end;
end;

// Satır oda x dönemdir; odalar kolon, dönemler satır olur. Dönemin ve kontratın toplamları her satırda yinelenir.
procedure TfrmContractAverageRates.ShowPeriods(AItems: TList<TJSONObject>);
var
  LCell: string;
  LCells: TArray<string>;
  LCol: Integer;
  LCols: TDictionary<Integer, Integer>;
  LID: Integer;
  LItem: TJSONObject;
  LRight: TRecordColumns;
  LRowIndex: TDictionary<Integer, Integer>;
  LRows: TArray<TRecordRow>;
  LTitles: TArray<string>;
  LWidths: TArray<Integer>;
begin
  LTitles := [TLocalizer.Caption(C_CAP_CODE, 'Code'), TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'),
    TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'), TLocalizer.Caption(C_CAP_DAYS, 'Days')];
  LWidths   := [60, 100, 100, 70];
  LRight    := [C_PERIOD_COLUMNS - 1];
  LRows     := nil;
  LCols     := TDictionary<Integer, Integer>.Create;
  LRowIndex := TDictionary<Integer, Integer>.Create;
  try
    for LItem in AItems do
    begin
      LID := TJsonHelper.Int(LItem, C_FIELD_ROOM);
      if not LCols.ContainsKey(LID) then
      begin
        LCols.Add(LID, Length(LTitles));
        LCell := TJsonHelper.Str(LItem, 'ContractCode');
        if LCell = '' then
          LCell := TJsonHelper.Str(LItem, 'RoomName');
        LTitles := LTitles + [LCell];
        LWidths := LWidths + [C_WIDTH_ROOM];
      end;
    end;
    LTitles := LTitles + [TLocalizer.Text('Contracts.PeriodTurnover', 'Sales per Period'),
      TLocalizer.Text('Contracts.DayTurnover', 'Turnover per Day')];
    LWidths := LWidths + [C_WIDTH_TURNOVER, C_WIDTH_TURNOVER];
    for LCol := C_PERIOD_COLUMNS to High(LTitles) do
    begin
      if LCol <= High(Byte) then
        Include(LRight, LCol);
    end;
    for LItem in AItems do
    begin
      LID := TJsonHelper.Int(LItem, C_FIELD_PERIOD);
      if not LRowIndex.ContainsKey(LID) then
      begin
        LCells := [TJsonHelper.Str(LItem, 'Code'), TJsonHelper.Str(LItem, 'DateFrom'),
          TJsonHelper.Str(LItem, 'DateTo'), TJsonHelper.Str(LItem, 'Days')];
        SetLength(LCells, Length(LTitles));
        LCells[High(LCells) - 1] := PriceText(LItem, 'PeriodTurnover');
        LCells[High(LCells)]     := PriceText(LItem, 'DayTurnover');
        LRowIndex.Add(LID, Length(LRows));
        LRows := LRows + [TRecordRow.Create(LID, LCells)];
      end;
      LRows[LRowIndex[LID]].Cells[LCols[TJsonHelper.Int(LItem, C_FIELD_ROOM)]] := PriceText(LItem, 'UnitRate');
    end;
  finally
    LRowIndex.Free;
    LCols.Free;
  end;
  // Toplam satırı seçilmez (ID 0).
  SetLength(LCells, 0);
  SetLength(LCells, Length(LTitles));
  LCells[0]                    := TLocalizer.Caption(C_CAP_TOTAL, 'Total');
  LCells[C_PERIOD_COLUMNS - 1] := TJsonHelper.Str(AItems[0], 'TotalDays');
  LCells[High(LCells) - 1]     := PriceText(AItems[0], 'TotalTurnover');
  LRows := LRows + [TRecordRow.Create(C_NO_ID, LCells)];
  FPeriodGrid.SetColumns(LTitles, LWidths, LRight);
  FPeriodGrid.SetRows(LRows, C_NO_ID);
end;

procedure TfrmContractAverageRates.ShowRooms(AItems: TList<TJSONObject>);
var
  LID: Integer;
  LItem: TJSONObject;
  LLastID: Integer;
  LRows: TArray<TRecordRow>;
begin
  LLastID := C_NO_ID;
  LRows   := nil;
  // Satırlar oda sırasıyla gelir: odanın ilk satırı yeter.
  for LItem in AItems do
  begin
    LID := TJsonHelper.Int(LItem, C_FIELD_ROOM);
    if LID <> LLastID then
      LRows := LRows + [TRecordRow.Create(LID, [TJsonHelper.Str(LItem, 'ContractCode'),
        TJsonHelper.Str(LItem, 'RoomName'), PriceText(LItem, 'RoomPersonTurnover'), PriceText(LItem, 'RoomAverage'),
        TJsonHelper.Str(LItem, 'Allotment'), TJsonHelper.Str(LItem, 'StandardBeds'), TJsonHelper.Str(LItem, 'Beds'),
        PriceText(LItem, 'RoomTurnover')])];
    LLastID := LID;
  end;
  LItem := AItems[0];
  LRows := LRows + [TRecordRow.Create(C_NO_ID, [TLocalizer.Caption(C_CAP_TOTAL, 'Total'), '',
    PriceText(LItem, 'PersonTurnover'), PriceText(LItem, 'AverageRate'), TJsonHelper.Str(LItem, 'TotalRooms'), '',
    TJsonHelper.Str(LItem, 'TotalBeds'), PriceText(LItem, 'TotalTurnover')])];
  FRoomGrid.SetRows(LRows, C_NO_ID);
end;

end.
