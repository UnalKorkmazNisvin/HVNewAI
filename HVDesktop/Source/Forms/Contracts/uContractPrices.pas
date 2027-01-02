unit uContractPrices;

interface

uses
  System.Classes,
  System.Generics.Collections,
  System.JSON,
  System.SysUtils,
  Vcl.Graphics,
  Vcl.Grids,
  Vcl.StdCtrls,
  uGridCellEdit,
  uRecordGrid;

type
  /// Formun arka plan isteği: iş (metin döndürür) ve ana thread'de çağrılan sonucu (metin, hata).
  TContractRequest = procedure(const AWork: TFunc<string>; const ADone: TProc<string, string>) of object;
  TContractPriceInfo = procedure(const AText: string) of object;

  /// Fiyat geçmişi sorulan hücre. ContractPaxID 0 ise odanın birim fiyatıdır.
  TPriceCell = record
    ContractRoomID: Integer;
    PeriodID: Integer;
    ContractPaxID: Integer;
    Title: string;
  end;

  /// Fiyat tablosu: satırları kayıt (oda ya da kombinasyon), kolonları kendi fiyatı olan dönemler. İlk iki kolon
  /// bilgidir. Fiyatı ortak (aynı kodlu) dönemlerin tarihleri tek kolonun başlığındadır.
  TPriceTable = class
  strict private
    FGrid: TRecordGrid;
    FDates: TFunc<Integer, string>;
    FInfo: TFunc<TJSONObject, TArray<string>>;
    FItems: TObjectList<TJSONObject>;
    FKeyField: string;
    FPeriodIDs: TArray<Integer>;
    FRowIDs: TArray<Integer>;
    FTitles: TArray<string>;
    FShownTitles: TArray<string>;
    function PeriodTitle(AItem: TJSONObject): string;
    function SameColumns(const ATitles: TArray<string>): Boolean;
  public
    constructor Create(AGrid: TRecordGrid; const AKeyField: string; const ATitles: TArray<string>;
      const AInfo: TFunc<TJSONObject, TArray<string>>);
    destructor Destroy; override;
    procedure Clear;
    /// Yanıtın "items" satırlarını saklar.
    procedure Read(const AJson: string);
    /// Kolonlar aynı kaldıysa kaydırma yeri ve etkin hücre korunur.
    procedure Show(const ACell: TFunc<TJSONObject, string>; ASelectID: Integer);
    /// Tablo hücresinin kaydı; bilgi kolonunda nil.
    function ItemAt(ACol: Integer; ARow: Integer): TJSONObject;
    function Find(ARowID: Integer; APeriodID: Integer): TJSONObject;
    /// PeriodID'nin başlıkta gösterilecek tarihleri; verilmezse ya da boş dönerse kaydın kendi tarihleri yazılır.
    property Dates: TFunc<Integer, string> read FDates write FDates;
    property KeyField: string read FKeyField;
  end;

  /// Sunucuya gönderilmeyi bekleyen hücre.
  TPriceChange = record
    IsPax: Boolean;
    AllPeriods: Boolean;
    RowID: Integer;
    PeriodID: Integer;
    Field: string;
    Value: string;
  end;

  /// Kontratın fiyat sekmesi (fContracts; form 10243, Sql\099): üstte oda x dönem birim fiyatları ya da dönem
  /// formülleri, altta seçili odanın kombinasyon fiyatları ya da çarpanları. Hücre yazılınca hemen kaydedilir ve
  /// bağlı fiyatlar sunucuda yeniden hesaplanıp okunur (eski ContractRates ekranı gibi). Odanın hücresine yazılan sayı
  /// baz fiyattır; odanın ya da dönemin formülü varsa hücrede formülün sonucu görünür.
  /// Fiyat etkisi (PriceEffect, eski "Hesaplama Araçları") fiyatları yalnızca ekranda değiştirir; etki varken giriş
  /// kapalıdır.
  /// İstekler sırayla gider: kayıt sürerken yazılan hücreler bekler, her kayıttan sonra satır sürümleri yenilenir.
  TContractPrices = class(TComponent)
  strict private
    FAllPeriods: TCheckBox;
    FCanEdit: Boolean;
    FChanges: TQueue<TPriceChange>;
    FContractID: Integer;
    FError: string;
    FFailed: Boolean;
    FLoadedContractID: Integer;
    FLoadedPaxRoomID: Integer;
    FLoadedRevisionID: Integer;
    FOnInfo: TContractPriceInfo;
    FOnRoomSelect: TNotifyEvent;
    FPaxDraw: TDrawGrid;
    FPaxEdit: TGridCellEdit;
    FPaxGrid: TRecordGrid;
    FPaxTable: TPriceTable;
    FPaxView: TComboBox;
    FPriceEffect: Double;
    FRateEdit: TGridCellEdit;
    FRateGrid: TRecordGrid;
    FRateDraw: TDrawGrid;
    FRateTable: TPriceTable;
    FRateView: TComboBox;
    FRequest: TContractRequest;
    FRequesting: Boolean;
    FRevisionID: Integer;
    FRoomID: Integer;
    FStalePaxes: Boolean;
    FStaleRates: Boolean;
    procedure AddChange(AItem: TJSONObject; AIsPax: Boolean; const AField: string; const AValue: string);
    procedure CellMoved(Sender: TObject);
    function ChangeJson(const AChange: TPriceChange; AItem: TJSONObject; out AID: Integer): string;
    function EntryOpen: Boolean;
    procedure LoadPaxes;
    procedure LoadRates;
    procedure NextStep;
    procedure PaxColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
    function PaxField: string;
    function PaxOpen(ACol: Integer; ARow: Integer; out AText: string): Boolean;
    function PaxSave(ACol: Integer; ARow: Integer; const AText: string): Boolean;
    procedure PaxViewChange(Sender: TObject);
    procedure RateColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
    procedure RateSelected(Sender: TObject);
    function RateOpen(ACol: Integer; ARow: Integer; out AText: string): Boolean;
    function RateSave(ACol: Integer; ARow: Integer; const AText: string): Boolean;
    procedure RateViewChange(Sender: TObject);
    procedure SendChange;
    procedure SetCanEdit(AValue: Boolean);
    procedure SetPriceEffect(AValue: Double);
    procedure SetPeriodDates(const AValue: TFunc<Integer, string>);
    procedure ShowError(const AText: string);
    procedure ShowPaxes;
    procedure ShowRates;
    function TryNumber(const AText: string; out AValue: string): Boolean;
  public
    /// Bileşenin sahibi ARates'in formudur.
    constructor CreateFor(ARates: TDrawGrid; ARatePaxes: TDrawGrid; ARateView: TComboBox; APaxView: TComboBox;
      AAllPeriods: TCheckBox; const ARequest: TContractRequest);
    destructor Destroy; override;
    procedure Clear;
    /// Kayıtlar değişmiş olabilir: sonraki Load yeniden okur.
    procedure Invalidate;
    /// Yalnızca fiyat sekmesi açıkken çağrılır; okunmuş olanı yeniden okumaz.
    procedure Load(AContractID: Integer; ARevisionID: Integer; ARoomID: Integer);
    procedure SelectRoom(ARoomID: Integer);
    procedure SizeColumns;
    /// Tablonun etkin hücresi: AIsPax ise kombinasyonun, değilse odanın fiyatı. Hücre fiyat değilse False.
    function TryCell(AIsPax: Boolean; out ACell: TPriceCell): Boolean;
    /// Seçili oda (ContractRoomID).
    function CurrentRoomID: Integer;
    property CanEdit: Boolean read FCanEdit write SetCanEdit;
    /// Gösterilen fiyatların yüzde etkisi (ör. -7.5); 0 ise fiyatlar kayıttaki gibidir.
    property PriceEffect: Double read FPriceEffect write SetPriceEffect;
    property OnInfo: TContractPriceInfo read FOnInfo write FOnInfo;
    /// Dönemin ve fiyatını ondan alan dönemlerin tarihleri (PeriodID ile).
    property PeriodDates: TFunc<Integer, string> write SetPeriodDates;
    /// Kullanıcı birim fiyat tablosunda başka odaya geçti.
    property OnRoomSelect: TNotifyEvent read FOnRoomSelect write FOnRoomSelect;
  end;

implementation

uses
  System.Math,
  uApiClient,
  uAppContext,
  uContractTexts,
  uDesignTokens,
  uJsonHelper,
  uLocalizer,
  uNumberText,
  uNavPane;

const
  C_ENTITY_RATES        = 'contractrates';
  C_ENTITY_RATE_PAXES   = 'contractratepaxes';
  C_FIELD_ITEMS         = 'items';
  C_FIELD_CONTRACT_ROOM = 'ContractRoomID';
  C_FIELD_CONTRACT_PAX  = 'ContractPaxID';
  C_FIELD_PERIOD        = 'PeriodID';
  C_FIELD_ROW_VERSION   = 'RowVersion';
  C_FIELD_BASE_RATE     = 'BaseRate';
  C_FIELD_FORMULA       = 'BaseFormula';
  C_FIELD_UNIT_RATE     = 'UnitRate';
  C_FIELD_ADULT_RATE    = 'AdultRate';
  C_FIELD_CHILD_RATE    = 'ChildRate';
  C_FIELD_ADULT_MULTI   = 'AdultMultiply';
  C_FIELD_CHILD_MULTI   = 'ChildMultiply';
  C_CAP_ROOM            = 10691;   // Room (Oda)
  C_CAP_BASE_ROOM       = 10607;   // Base Room (Baz Oda)
  C_CAP_FORMULA         = 22235;   // Formula (Formül)
  C_CAP_COMBINATIONS    = 14075;   // Combinations (Kombinasyonlar)
  C_CAP_OPEN            = 12235;   // Open (Açık)
  C_CAP_YES             = 10002;   // Yes (Evet)
  C_CAP_NO              = 10003;   // No (Hayır)
  C_CAP_ADULT_MULTIPLY  = 22334;   // Adult Multiply (Yetişkin Çarpan)
  C_CAP_CHILD_MULTIPLY  = 22335;   // Child Multiply (Çocuk Çarpan)
  C_VIEW_PRICE          = 0;       // iki kutuda da ilk satır; kombinasyonda toplam fiyattır ve girişe kapalıdır
  C_VIEW_FORMULA        = 1;
  C_VIEW_ADULT_RATE     = 1;
  C_VIEW_CHILD_RATE     = 2;
  C_VIEW_ADULT_MULTI    = 3;
  C_VIEW_CHILD_MULTI    = 4;
  C_INFO_COLUMNS        = 2;
  C_WIDTH_NAME          = 300;
  C_WIDTH_INFO          = 120;
  C_WIDTH_PERIOD        = 200;
  C_MARK_MULTIPLY       = '*';
  C_MARK_MANUAL         = '!';
  C_JOIN                = #9;
  C_PERCENT             = 100;
  C_ROUND_HALF          = 0.5 + 1E-6;   // ikilik kesirde yarımın altında kalan sayı sunucudaki gibi yukarı yuvarlanır
  C_SEPARATOR           = ' | ';
  C_FLAG_ON             = 1;
  C_NO_ID               = 0;

// Fiyat, yüzde etkisiyle ve kuruşa yuvarlanmış olarak (Sql\119 ile aynı kural); etkisizse ya da 0 ise olduğu gibi.
function EffectText(ARow: TJSONObject; const AField: string; AEffect: Double): string;
var
  LPrice: Double;
begin
  LPrice := StrToFloatDef(TJsonHelper.Str(ARow, AField), 0, TFormatSettings.Invariant);
  if IsZero(AEffect) or IsZero(LPrice) then
    Result := PriceText(ARow, AField)
  else
    Result := FormatFloat('0.00', Int(LPrice * (C_PERCENT + AEffect) + C_ROUND_HALF) / C_PERCENT,
      TFormatSettings.Invariant);
end;

// Birim fiyat; dönemin kendi formülü varsa yanında gösterilir: "125.00 (*1.25)".
function RateText(ARow: TJSONObject; AEffect: Double): string;
begin
  Result := EffectText(ARow, C_FIELD_UNIT_RATE, AEffect);
  if TJsonHelper.Int(ARow, 'IsOwnFormula') = C_FLAG_ON then
    Result := Result + ' (' + TJsonHelper.Str(ARow, C_FIELD_FORMULA) + ')';
end;

// Dönemin formülü; odanınkinden farklıysa işaretlidir.
function FormulaText(ARow: TJSONObject): string;
begin
  Result := TJsonHelper.Str(ARow, C_FIELD_FORMULA);
  if TJsonHelper.Int(ARow, 'IsOwnFormula') = C_FLAG_ON then
    Result := Trim(Result + ' ' + C_MARK_MULTIPLY);
end;

// İşaret, döneme özel çarpanı ya da elle yazılan fiyatı söyler.
function MarkText(ARow: TJSONObject): string;
begin
  Result := '';
  if TJsonHelper.Int(ARow, 'IsManual') = C_FLAG_ON then
    Result := ' ' + C_MARK_MANUAL
  else if TJsonHelper.Int(ARow, 'IsOwnMultiply') = C_FLAG_ON then
    Result := ' ' + C_MARK_MULTIPLY;
end;

// Kombinasyonun fiyatı; çocuk fiyatı varsa "225.00 (150.00 + 75.00)".
function TotalText(ARow: TJSONObject; AEffect: Double): string;
begin
  Result := EffectText(ARow, 'TotalRate', AEffect);
  if StrToFloatDef(TJsonHelper.Str(ARow, C_FIELD_CHILD_RATE), 0, TFormatSettings.Invariant) <> 0 then
    Result := Result + ' (' + EffectText(ARow, C_FIELD_ADULT_RATE, AEffect) + ' + ' +
      EffectText(ARow, C_FIELD_CHILD_RATE, AEffect) + ')';
  Result := Result + MarkText(ARow);
end;

{ TPriceTable }

constructor TPriceTable.Create(AGrid: TRecordGrid; const AKeyField: string; const ATitles: TArray<string>;
  const AInfo: TFunc<TJSONObject, TArray<string>>);
begin
  inherited Create;
  FGrid     := AGrid;
  FKeyField := AKeyField;
  FTitles   := ATitles;
  FInfo     := AInfo;
  FItems    := TObjectList<TJSONObject>.Create(True);
end;

destructor TPriceTable.Destroy;
begin
  FItems.Free;
  inherited;
end;

procedure TPriceTable.Clear;
begin
  FItems.Clear;
  FRowIDs    := nil;
  FPeriodIDs := nil;
  FGrid.SetRows(nil, C_NO_ID);
end;

procedure TPriceTable.Read(const AJson: string);
var
  LItem: TJSONValue;
  LItems: TJSONValue;
  LRoot: TJSONValue;
begin
  FItems.Clear;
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
          FItems.Add(TJSONObject(LItem.Clone));
      end;
    end;
  finally
    LRoot.Free;
  end;
end;

function TPriceTable.SameColumns(const ATitles: TArray<string>): Boolean;
begin
  Result := string.Join(C_JOIN, ATitles) = string.Join(C_JOIN, FShownTitles);
end;

function TPriceTable.PeriodTitle(AItem: TJSONObject): string;
var
  LDates: string;
begin
  LDates := '';
  if Assigned(FDates) then
    LDates := FDates(TJsonHelper.Int(AItem, C_FIELD_PERIOD));
  if LDates = '' then
    LDates := DayMonthRange(TJsonHelper.Str(AItem, 'DateFrom'), TJsonHelper.Str(AItem, 'DateTo'));
  Result := JoinText(TJsonHelper.Str(AItem, 'Code'), C_SEPARATOR, LDates);
end;

procedure TPriceTable.Show(const ACell: TFunc<TJSONObject, string>; ASelectID: Integer);
var
  LCells: TArray<string>;
  LCol: Integer;
  LColumns: TDictionary<Integer, Integer>;
  LID: Integer;
  LItem: TJSONObject;
  LPeriodID: Integer;
  LRight: TRecordColumns;
  LRowIndex: TDictionary<Integer, Integer>;
  LRows: TArray<TRecordRow>;
  LTitles: TArray<string>;
  LWidths: TArray<Integer>;
begin
  LTitles    := FTitles;
  LWidths    := [C_WIDTH_NAME, C_WIDTH_INFO];
  LRight     := [];
  LRows      := nil;
  FPeriodIDs := nil;
  FRowIDs    := nil;
  LColumns   := TDictionary<Integer, Integer>.Create;
  LRowIndex  := TDictionary<Integer, Integer>.Create;
  try
    for LItem in FItems do
    begin
      LPeriodID := TJsonHelper.Int(LItem, C_FIELD_PERIOD);
      if not LColumns.ContainsKey(LPeriodID) then
      begin
        LCol := Length(LTitles);
        LColumns.Add(LPeriodID, LCol);
        FPeriodIDs := FPeriodIDs + [LPeriodID];
        LTitles    := LTitles + [PeriodTitle(LItem)];
        LWidths    := LWidths + [C_WIDTH_PERIOD];
        if LCol <= High(Byte) then
          Include(LRight, LCol);
      end;
    end;
    for LItem in FItems do
    begin
      LID := TJsonHelper.Int(LItem, FKeyField);
      if not LRowIndex.ContainsKey(LID) then
      begin
        LCells := FInfo(LItem);
        SetLength(LCells, Length(LTitles));
        LRowIndex.Add(LID, Length(LRows));
        FRowIDs := FRowIDs + [LID];
        LRows   := LRows + [TRecordRow.Create(LID, LCells)];
      end;
      LRows[LRowIndex[LID]].Cells[LColumns[TJsonHelper.Int(LItem, C_FIELD_PERIOD)]] := ACell(LItem);
    end;
  finally
    LRowIndex.Free;
    LColumns.Free;
  end;
  if not SameColumns(LTitles) then
  begin
    FGrid.SetColumns(LTitles, LWidths, LRight);
    FShownTitles := LTitles;
  end;
  FGrid.SetRows(LRows, ASelectID);
end;

function TPriceTable.ItemAt(ACol: Integer; ARow: Integer): TJSONObject;
var
  LCol: Integer;
  LRow: Integer;
begin
  Result := nil;
  LCol   := ACol - C_INFO_COLUMNS;
  LRow   := ARow - 1;   // başlık satırı
  if (LCol >= 0) and (LCol <= High(FPeriodIDs)) and (LRow >= 0) and (LRow <= High(FRowIDs)) then
    Result := Find(FRowIDs[LRow], FPeriodIDs[LCol]);
end;

function TPriceTable.Find(ARowID: Integer; APeriodID: Integer): TJSONObject;
var
  LItem: TJSONObject;
begin
  Result := nil;
  for LItem in FItems do
  begin
    if (TJsonHelper.Int(LItem, FKeyField) = ARowID) and (TJsonHelper.Int(LItem, C_FIELD_PERIOD) = APeriodID) then
      Result := LItem;
  end;
end;

{ TContractPrices }

constructor TContractPrices.CreateFor(ARates: TDrawGrid; ARatePaxes: TDrawGrid; ARateView: TComboBox;
  APaxView: TComboBox; AAllPeriods: TCheckBox; const ARequest: TContractRequest);
var
  LPaxTitles: TArray<string>;
  LRateTitles: TArray<string>;
begin
  inherited Create(ARates.Owner);
  FRequest    := ARequest;
  FRateDraw   := ARates;
  FPaxDraw    := ARatePaxes;
  FRateView   := ARateView;
  FPaxView    := APaxView;
  FAllPeriods := AAllPeriods;
  FChanges    := TQueue<TPriceChange>.Create;

  LRateTitles := [TLocalizer.Caption(C_CAP_ROOM, 'Room'), TLocalizer.Caption(C_CAP_BASE_ROOM, 'Base Room')];
  FRateGrid   := TRecordGrid.CreateFor(ARates, LRateTitles, [C_WIDTH_NAME, C_WIDTH_INFO], []);
  FRateGrid.OnSelect    := RateSelected;
  FRateGrid.OnCellClick := CellMoved;
  FRateGrid.OnCellColor := RateColor;
  FRateTable := TPriceTable.Create(FRateGrid, C_FIELD_CONTRACT_ROOM, LRateTitles,
    function(ARow: TJSONObject): TArray<string>
    begin
      Result := [JoinText(TJsonHelper.Str(ARow, 'ContractCode'), ' | ', TJsonHelper.Str(ARow, 'RoomName')),
        JoinText(TJsonHelper.Str(ARow, 'BaseCode'), ' ', TJsonHelper.Str(ARow, 'RoomFormula'))];
    end);
  FRateEdit := TGridCellEdit.CreateFor(ARates, False);
  FRateEdit.OnOpen := RateOpen;
  FRateEdit.OnSave := RateSave;

  LPaxTitles := [TLocalizer.Caption(C_CAP_COMBINATIONS, 'Combinations'), TLocalizer.Caption(C_CAP_OPEN, 'Open')];
  FPaxGrid   := TRecordGrid.CreateFor(ARatePaxes, LPaxTitles, [C_WIDTH_NAME, C_WIDTH_INFO], []);
  FPaxGrid.OnCellClick := CellMoved;
  FPaxGrid.OnCellColor := PaxColor;
  FPaxTable := TPriceTable.Create(FPaxGrid, C_FIELD_CONTRACT_PAX, LPaxTitles,
    function(ARow: TJSONObject): TArray<string>
    var
      LOpen: string;
    begin
      LOpen := TLocalizer.Caption(C_CAP_NO, 'No');
      if TJsonHelper.Int(ARow, 'IsOpen') = C_FLAG_ON then
        LOpen := TLocalizer.Caption(C_CAP_YES, 'Yes');
      Result := [JoinText(JoinText(TJsonHelper.Str(ARow, 'Adult'), ' + ', NumberText(ARow, 'Child')), ' | ',
        TJsonHelper.Str(ARow, 'ChildText')), LOpen];
    end);
  FPaxEdit := TGridCellEdit.CreateFor(ARatePaxes, True);
  FPaxEdit.OnOpen := PaxOpen;
  FPaxEdit.OnSave := PaxSave;

  // Satırların sırası C_VIEW_ sabitleridir.
  FRateView.Items.Add(TLocalizer.Text('Contracts.UnitPrice', 'Unit Price'));
  FRateView.Items.Add(TLocalizer.Caption(C_CAP_FORMULA, 'Formula'));
  FRateView.ItemIndex := C_VIEW_PRICE;
  FRateView.OnChange  := RateViewChange;
  FPaxView.Items.Add(TLocalizer.Text('Contracts.TotalPrice', 'Total Price'));
  FPaxView.Items.Add(TLocalizer.Text('Contracts.AdultPrice', 'Adult Price'));
  FPaxView.Items.Add(TLocalizer.Text('Contracts.ChildPrice', 'Child Price'));
  FPaxView.Items.Add(TLocalizer.Caption(C_CAP_ADULT_MULTIPLY, 'Adult Multiply'));
  FPaxView.Items.Add(TLocalizer.Caption(C_CAP_CHILD_MULTIPLY, 'Child Multiply'));
  FPaxView.ItemIndex  := C_VIEW_PRICE;
  FPaxView.OnChange   := PaxViewChange;
  FAllPeriods.Caption := TLocalizer.Text('Contracts.ApplyToAllPeriods', 'Apply to All Periods');
  FAllPeriods.Visible := False;
end;

destructor TContractPrices.Destroy;
begin
  FChanges.Free;
  FPaxTable.Free;
  FRateTable.Free;
  inherited;
end;

procedure TContractPrices.SizeColumns;
begin
  FRateGrid.SizeColumns;
  FPaxGrid.SizeColumns;
end;

function TContractPrices.CurrentRoomID: Integer;
begin
  Result := FRateGrid.CurrentID;
end;

function TContractPrices.TryCell(AIsPax: Boolean; out ACell: TPriceCell): Boolean;
var
  LItem: TJSONObject;
  LRoom: TJSONObject;
begin
  ACell := Default(TPriceCell);
  if AIsPax then
    LItem := FPaxTable.ItemAt(FPaxDraw.Col, FPaxDraw.Row)
  else
    LItem := FRateTable.ItemAt(FRateDraw.Col, FRateDraw.Row);
  Result := LItem <> nil;
  if not Result then
    Exit;
  ACell.ContractRoomID := TJsonHelper.Int(LItem, C_FIELD_CONTRACT_ROOM);
  ACell.PeriodID       := TJsonHelper.Int(LItem, C_FIELD_PERIOD);
  LRoom := FRateTable.Find(ACell.ContractRoomID, ACell.PeriodID);
  if LRoom <> nil then
    ACell.Title := JoinText(TJsonHelper.Str(LRoom, 'ContractCode'), C_SEPARATOR, TJsonHelper.Str(LRoom, 'RoomName'));
  if AIsPax then
  begin
    ACell.ContractPaxID := TJsonHelper.Int(LItem, C_FIELD_CONTRACT_PAX);
    ACell.Title := JoinText(ACell.Title, C_SEPARATOR, JoinText(JoinText(TJsonHelper.Str(LItem, 'Adult'), ' + ',
      NumberText(LItem, 'Child')), C_SEPARATOR, TJsonHelper.Str(LItem, 'ChildText')));
  end;
  ACell.Title := JoinText(ACell.Title, C_SEPARATOR, LocalDateText(TJsonHelper.Str(LItem, 'DateFrom')) + ' - ' +
    LocalDateText(TJsonHelper.Str(LItem, 'DateTo')));
end;

procedure TContractPrices.SetCanEdit(AValue: Boolean);
begin
  FCanEdit := AValue;
  if not FCanEdit then
  begin
    FRateEdit.Cancel;
    FPaxEdit.Cancel;
  end;
  FAllPeriods.Visible := EntryOpen and (FPaxView.ItemIndex >= C_VIEW_ADULT_MULTI);
end;

function TContractPrices.EntryOpen: Boolean;
begin
  Result := FCanEdit and IsZero(FPriceEffect);
end;

procedure TContractPrices.SetPriceEffect(AValue: Double);
begin
  if SameValue(AValue, FPriceEffect) then
    Exit;
  FRateEdit.Cancel;
  FPaxEdit.Cancel;
  FPriceEffect := AValue;
  FAllPeriods.Visible := EntryOpen and (FPaxView.ItemIndex >= C_VIEW_ADULT_MULTI);
  if FLoadedRevisionID <> C_NO_ID then
  begin
    ShowRates;
    ShowPaxes;
  end;
end;

procedure TContractPrices.SetPeriodDates(const AValue: TFunc<Integer, string>);
begin
  FRateTable.Dates := AValue;
  FPaxTable.Dates  := AValue;
end;

{ Okuma }

// Bekleyen kayıtlar gönderilmeye devam eder; tablo onlardan sonra boşalır.
procedure TContractPrices.Clear;
begin
  FRateEdit.Cancel;
  FPaxEdit.Cancel;
  FContractID := C_NO_ID;
  FRevisionID := C_NO_ID;
  FRoomID     := C_NO_ID;
  NextStep;
end;

procedure TContractPrices.Invalidate;
begin
  FStaleRates := True;
  FStalePaxes := True;
end;

procedure TContractPrices.Load(AContractID: Integer; ARevisionID: Integer; ARoomID: Integer);
begin
  FContractID := AContractID;
  FRevisionID := ARevisionID;
  FRoomID     := ARoomID;
  // Okunamayan tablo sekmeye dönünce yeniden denenir.
  if FFailed then
    Invalidate;
  FFailed := False;
  NextStep;
end;

procedure TContractPrices.SelectRoom(ARoomID: Integer);
begin
  FRateGrid.SelectID(ARoomID);
end;

// Aynı anda tek istek vardır; biri bitince sıradaki iş buradan seçilir.
procedure TContractPrices.NextStep;
begin
  if FRequesting then
    Exit;
  if FStaleRates and (FLoadedRevisionID <> C_NO_ID) and ((FChanges.Count > 0) or (FRevisionID = FLoadedRevisionID)) then
    LoadRates
  else if FStalePaxes and (FLoadedPaxRoomID <> C_NO_ID) and
    ((FChanges.Count > 0) or (FRoomID = FLoadedPaxRoomID)) then
    LoadPaxes
  else if FChanges.Count > 0 then
    SendChange
  else if FRevisionID <> FLoadedRevisionID then
  begin
    FLoadedContractID := FContractID;
    FLoadedRevisionID := FRevisionID;
    FLoadedPaxRoomID  := C_NO_ID;
    FRateEdit.Cancel;
    FPaxEdit.Cancel;
    FRateTable.Clear;
    FPaxTable.Clear;
    if FRevisionID <> C_NO_ID then
      LoadRates;
  end
  else if FRoomID <> FLoadedPaxRoomID then
  begin
    FLoadedPaxRoomID := FRoomID;
    FPaxEdit.Cancel;
    FPaxTable.Clear;
    if FRoomID <> C_NO_ID then
      LoadPaxes;
  end
  else if FError <> '' then
  begin
    // Hata, yenilenen tabloyla birlikte görünür.
    if Assigned(FOnInfo) then
      FOnInfo(FError);
    FError := '';
  end;
end;

procedure TContractPrices.ShowError(const AText: string);
begin
  if AText <> '' then
    FError := AText;
end;

procedure TContractPrices.LoadRates;
var
  LClient: THVApiClient;
  LFilterJson: string;
  LSelf: TContractPrices;
begin
  FStaleRates := False;
  FRequesting := True;
  LFilterJson := Format('{"Language":"%s","ContractID":%d,"RevisionID":%d}', [TLocalizer.Language,
    FLoadedContractID, FLoadedRevisionID]);
  LClient     := TAppContext.Client;
  LSelf       := Self;
  FRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_RATES, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.FRequesting := False;
      LSelf.ShowError(AError);
      if AError <> '' then
        LSelf.FFailed := True
      else
      begin
        LSelf.FRateTable.Read(AJson);
        LSelf.ShowRates;
      end;
      LSelf.NextStep;
    end);
end;

procedure TContractPrices.LoadPaxes;
var
  LClient: THVApiClient;
  LFilterJson: string;
  LSelf: TContractPrices;
begin
  FStalePaxes := False;
  FRequesting := True;
  LFilterJson := Format('{"Language":"%s","ContractRoomID":%d}', [TLocalizer.Language, FLoadedPaxRoomID]);
  LClient     := TAppContext.Client;
  LSelf       := Self;
  FRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_RATE_PAXES, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.FRequesting := False;
      LSelf.ShowError(AError);
      if AError <> '' then
        LSelf.FFailed := True
      else
      begin
        LSelf.FPaxTable.Read(AJson);
        LSelf.ShowPaxes;
      end;
      LSelf.NextStep;
    end);
end;

procedure TContractPrices.ShowRates;
var
  LSelectID: Integer;
begin
  LSelectID := FRoomID;
  if FRateGrid.CurrentID <> C_NO_ID then
    LSelectID := FRateGrid.CurrentID;
  if FRateView.ItemIndex = C_VIEW_FORMULA then
    FRateTable.Show(
      function(ARow: TJSONObject): string
      begin
        Result := FormulaText(ARow);
      end, LSelectID)
  else
    FRateTable.Show(
      function(ARow: TJSONObject): string
      begin
        Result := RateText(ARow, FPriceEffect);
      end, LSelectID);
end;

procedure TContractPrices.ShowPaxes;
var
  LField: string;
begin
  LField := PaxField;
  FPaxTable.Show(
    function(ARow: TJSONObject): string
    begin
      if LField = '' then
        Result := TotalText(ARow, FPriceEffect)
      else if (LField = C_FIELD_ADULT_RATE) or (LField = C_FIELD_CHILD_RATE) then
        Result := EffectText(ARow, LField, FPriceEffect) + MarkText(ARow)
      else
        Result := PriceText(ARow, LField) + MarkText(ARow);
    end, FPaxGrid.CurrentID);
end;

procedure TContractPrices.RateViewChange(Sender: TObject);
begin
  FRateEdit.Cancel;
  ShowRates;
end;

procedure TContractPrices.PaxViewChange(Sender: TObject);
begin
  FPaxEdit.Cancel;
  FAllPeriods.Checked := False;
  FAllPeriods.Visible := EntryOpen and (FPaxView.ItemIndex >= C_VIEW_ADULT_MULTI);
  ShowPaxes;
end;

procedure TContractPrices.RateSelected(Sender: TObject);
begin
  if Assigned(FOnRoomSelect) then
    FOnRoomSelect(Self);
end;

// Aynı satırda kolon değişince de etkin hücre yeniden çizilir.
procedure TContractPrices.CellMoved(Sender: TObject);
begin
  FRateDraw.Invalidate;
  FPaxDraw.Invalidate;
end;

// Yazılacak hücre seçili satırdan ayrılır.
procedure TContractPrices.RateColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
begin
  if EntryOpen and (AID = FRateGrid.CurrentID) and (ACol = FRateDraw.Col) and (ACol >= C_INFO_COLUMNS) then
    ABack := C_TOKEN_COLOR_ACCENT_SUBTLE;
end;

procedure TContractPrices.PaxColor(AID: Integer; ACol: Integer; var ABack: TColor; var AText: TColor);
begin
  if EntryOpen and (PaxField <> '') and (AID = FPaxGrid.CurrentID) and (ACol = FPaxDraw.Col) and
    (ACol >= C_INFO_COLUMNS) then
    ABack := C_TOKEN_COLOR_ACCENT_SUBTLE;
end;

{ Giriş }

// Kombinasyon tablosunda gösterilen ve girilen alan; toplam fiyatta boş.
function TContractPrices.PaxField: string;
begin
  case FPaxView.ItemIndex of
    C_VIEW_ADULT_RATE:
      Result := C_FIELD_ADULT_RATE;
    C_VIEW_CHILD_RATE:
      Result := C_FIELD_CHILD_RATE;
    C_VIEW_ADULT_MULTI:
      Result := C_FIELD_ADULT_MULTI;
    C_VIEW_CHILD_MULTI:
      Result := C_FIELD_CHILD_MULTI;
  else
    Result := '';
  end;
end;

// AValue sunucunun biçimindedir; boş metin sayı değildir.
function TContractPrices.TryNumber(const AText: string; out AValue: string): Boolean;
var
  LNumber: Double;
begin
  Result := TNumberText.TryParse(AText, LNumber) and (LNumber >= 0);
  AValue := FloatToStr(LNumber, TFormatSettings.Invariant);
  if not Result and Assigned(FOnInfo) then
    FOnInfo(TNumberText.ErrorText(AText,
      Format(TLocalizer.Text('Contracts.NumberInvalid', '"%s" is not a valid number.'), [AText])));
end;

function TContractPrices.RateOpen(ACol: Integer; ARow: Integer; out AText: string): Boolean;
var
  LItem: TJSONObject;
begin
  AText  := '';
  LItem  := FRateTable.ItemAt(ACol, ARow);
  Result := EntryOpen and (LItem <> nil);
  if not Result then
    Exit;
  if FRateView.ItemIndex = C_VIEW_FORMULA then
    AText := TJsonHelper.Str(LItem, C_FIELD_FORMULA)
  else
    AText := TNumberText.EntryText(PriceText(LItem, C_FIELD_BASE_RATE));
end;

function TContractPrices.RateSave(ACol: Integer; ARow: Integer; const AText: string): Boolean;
var
  LText: string;
  LValue: string;
begin
  LText := AText;
  // Boş birim fiyat, fiyatı kaldırır.
  if (LText = '') and (FRateView.ItemIndex <> C_VIEW_FORMULA) then
    LText := '0';
  if FRateView.ItemIndex = C_VIEW_FORMULA then
  begin
    AddChange(FRateTable.ItemAt(ACol, ARow), False, C_FIELD_FORMULA, LText);
    Result := True;
  end
  else
  begin
    Result := TryNumber(LText, LValue);
    if Result then
      AddChange(FRateTable.ItemAt(ACol, ARow), False, C_FIELD_BASE_RATE, LValue);
  end;
end;

function TContractPrices.PaxOpen(ACol: Integer; ARow: Integer; out AText: string): Boolean;
var
  LField: string;
  LItem: TJSONObject;
begin
  AText  := '';
  LField := PaxField;
  LItem  := FPaxTable.ItemAt(ACol, ARow);
  Result := EntryOpen and (LItem <> nil) and (LField <> '');
  // Çocuksuz kombinasyonun çocuk fiyatı yoktur.
  if Result and ((LField = C_FIELD_CHILD_RATE) or (LField = C_FIELD_CHILD_MULTI)) then
    Result := TJsonHelper.Int(LItem, 'Child') > 0;
  if Result then
    AText := TNumberText.EntryText(PriceText(LItem, LField))
  else if EntryOpen and (LItem <> nil) and (LField = '') and Assigned(FOnInfo) then
    FOnInfo(TLocalizer.Text('Contracts.ChoosePriceView',
      'Choose Adult Price, Child Price or a multiplier above the table to type into it.'));
end;

function TContractPrices.PaxSave(ACol: Integer; ARow: Integer; const AText: string): Boolean;
var
  LValue: string;
begin
  Result := TryNumber(AText, LValue);
  if Result then
    AddChange(FPaxTable.ItemAt(ACol, ARow), True, PaxField, LValue);
end;

procedure TContractPrices.AddChange(AItem: TJSONObject; AIsPax: Boolean; const AField: string; const AValue: string);
var
  LChange: TPriceChange;
begin
  if AItem = nil then
    Exit;
  LChange.IsPax      := AIsPax;
  LChange.AllPeriods := AIsPax and FAllPeriods.Visible and FAllPeriods.Checked;
  if AIsPax then
    LChange.RowID := TJsonHelper.Int(AItem, FPaxTable.KeyField)
  else
    LChange.RowID := TJsonHelper.Int(AItem, FRateTable.KeyField);
  LChange.PeriodID := TJsonHelper.Int(AItem, C_FIELD_PERIOD);
  LChange.Field    := AField;
  LChange.Value    := AValue;
  FChanges.Enqueue(LChange);
  if Assigned(FOnInfo) then
    FOnInfo('');
  NextStep;
end;

// Kaydı olan hücre güncellenir, olmayan açılır (AID 0).
function TContractPrices.ChangeJson(const AChange: TPriceChange; AItem: TJSONObject; out AID: Integer): string;
var
  LJson: TJSONObject;
  LVersion: Int64;
begin
  if AChange.IsPax then
    AID := TJsonHelper.Int(AItem, 'RatePaxID')
  else
    AID := TJsonHelper.Int(AItem, 'RateID');
  LJson := TJSONObject.Create;
  try
    if AID <> C_NO_ID then
    begin
      if TryStrToInt64(TJsonHelper.Str(AItem, C_FIELD_ROW_VERSION), LVersion) then
        LJson.AddPair(C_FIELD_ROW_VERSION, TJSONNumber.Create(LVersion));
    end
    else
    begin
      if AChange.IsPax then
        LJson.AddPair(C_FIELD_CONTRACT_PAX, TJSONNumber.Create(AChange.RowID))
      else
        LJson.AddPair(C_FIELD_CONTRACT_ROOM, TJSONNumber.Create(AChange.RowID));
      LJson.AddPair(C_FIELD_PERIOD, TJSONNumber.Create(AChange.PeriodID));
    end;
    if AChange.AllPeriods then
      LJson.AddPair('AllPeriods', TJSONNumber.Create(C_FLAG_ON));
    if AChange.Field = C_FIELD_FORMULA then
      LJson.AddPair(AChange.Field, AChange.Value)
    else
      LJson.AddPair(AChange.Field, TJSONNumber.Create(StrToFloat(AChange.Value, TFormatSettings.Invariant)));
    Result := LJson.ToJSON;
  finally
    LJson.Free;
  end;
end;

procedure TContractPrices.SendChange;
var
  LChange: TPriceChange;
  LClient: THVApiClient;
  LDataJson: string;
  LEntity: string;
  LID: Integer;
  LItem: TJSONObject;
  LSelf: TContractPrices;
begin
  LChange := FChanges.Dequeue;
  LEntity := C_ENTITY_RATES;
  if LChange.IsPax then
  begin
    LEntity := C_ENTITY_RATE_PAXES;
    LItem   := FPaxTable.Find(LChange.RowID, LChange.PeriodID);
  end
  else
    LItem := FRateTable.Find(LChange.RowID, LChange.PeriodID);
  // Yenilenen tabloda artık olmayan hücre (başka kullanıcı odayı ya da dönemi sildi).
  if LItem = nil then
  begin
    ShowError(TLocalizer.Text('Contracts.PriceCellGone', 'The room or the period was deleted by another user.'));
    NextStep;
    Exit;
  end;
  LDataJson   := ChangeJson(LChange, LItem, LID);
  LClient     := TAppContext.Client;
  LSelf       := Self;
  FRequesting := True;
  FRequest(
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(LEntity, LID, LDataJson));
    end,
    procedure(AText: string; AError: string)
    begin
      LSelf.FRequesting := False;
      LSelf.ShowError(AError);
      LSelf.Invalidate;
      LSelf.NextStep;
    end);
end;

end.
