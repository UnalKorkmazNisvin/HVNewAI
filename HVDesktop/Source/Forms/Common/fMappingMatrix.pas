unit fMappingMatrix;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Grids;

type
  /// Eşleştirme matrisi ekranı (kullanıcı kararı 05.12.2026: eski matris yapısı). Modülün sağ tarafına gömülür.
  /// Satırlar eşleştirilen kayıtlar, sütunlar operatörlerdir; hücre o operatördeki kod(lar)dır:
  ///   - mappshotel  Hotels > Hotel Mappings (10186; Sql\043): satır otel, hücre kod listesi ("A;B")
  ///   - mappsroom   Hotels > Hotel Room Mappings (10187; Sql\044): otel ve sezon seçilir, satır oda, kod listesi
  ///   - mappsboard  Hotels > Code Mappings (10185; Sql\045): satır pansiyon tipi (Commons 1151), tek kod (genel)
  /// Sunucu her matriste aynı kolonları döner (RowKind 0 operatör, RowKind 1 satır + Mapps JSON). Hücreye yazılan
  /// kod başka hücreye geçince ya da tablodan çıkınca hemen kaydedilir: yeni kod CREATE, değişen kod UPDATE,
  /// silinen kod DELETE gönderir. Arama kutusu satır adı ve koduna göre süzer (istemcide). Tag = FormID.
  TfrmMappingMatrix = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    pnlTools: TPanel;
    cmbHotel: TComboBox;
    cmbSeason: TComboBox;
    edtSearch: TEdit;
    btnRefresh: TButton;
    grdMatrix: TStringGrid;
    procedure btnRefreshClick(Sender: TObject);
    procedure cmbFilterChange(Sender: TObject);
    procedure edtSearchChange(Sender: TObject);
    procedure grdMatrixDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure grdMatrixExit(Sender: TObject);
    procedure grdMatrixGetEditText(Sender: TObject; ACol, ARow: LongInt; var Value: string);
    procedure grdMatrixSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
    procedure grdMatrixSetEditText(Sender: TObject; ACol, ARow: LongInt; const Value: string);
  strict private
    FBusy: Boolean;
    FKind: Integer;
    // Süzgeç seçenekleri (oda matrisi): combo sırası -> otel / sezon numarası
    FHotelIDs: TArray<Integer>;
    FSeasonIDs: TArray<Integer>;
    // Sunucu beklenirken süzgeç değiştiyse yanıt gelince matris yeniden okunur.
    FReloadPending: Boolean;
    FRowIDs: TArray<Integer>;
    FRowNames: TArray<string>;
    FRowCodes: TArray<string>;
    FOperatorIDs: TArray<Integer>;
    FOperatorCodes: TArray<string>;
    // [satır][operatör]: eşleşme numarası (0 = yok) ve kod
    FMappsIDs: TArray<TArray<Integer>>;
    FCodes: TArray<TArray<string>>;
    // Görünen satırlar: grid satırı (FixedRows sonrası) -> satır sırası
    FRows: TArray<Integer>;
    // Düzenlenmekte olan hücre (grid koordinatı; -1 = yok) ve yazılan metin
    FEditCol: Integer;
    FEditRow: Integer;
    FEditText: string;
    procedure ApplyEditing(ACol: Integer; ARow: Integer);
    procedure ArrangeTools;
    function CanEdit: Boolean;
    function CleanCode(const AText: string): string;
    procedure CommitEdit;
    procedure FillRows;
    function RowIndex(AGridRow: Integer): Integer;
    procedure LoadMatrix;
    procedure MatrixLoaded(const AJson: string; const AError: string);
    procedure ReadMatrix(const AJson: string);
    procedure RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
    procedure SaveCell(ARow: Integer; AOperator: Integer; const ACode: string);
    function SelectedID(ACombo: TComboBox; const AIDs: TArray<Integer>): Integer;
    procedure SetBusy(ABusy: Boolean);
    procedure Setup(AFormID: Integer; const ATitle: string; const AEntity: string);
    procedure SizeColumns;
  strict private
    // Açık matris formları: arka plandaki isteğin sonucu, form bu arada serbest kaldıysa uygulanmaz.
    class var FLive: TList<TfrmMappingMatrix>;
    class constructor CreateLive;
    class destructor DestroyLive;
    class function IsLive(AForm: TfrmMappingMatrix): Boolean; static;
  public
    /// AEntity matrisi açılabiliyor mu (mappshotel, mappsroom, mappsboard).
    class function Supports(const AEntity: string): Boolean; static;
    /// AEntity matrisini AParent içine gömülü açar. Dönen formun sahibi AParent'tır; çağıran, Busy True iken
    /// formu serbest bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; AFormID: Integer; const ATitle: string;
      const AEntity: string): TfrmMappingMatrix; static;
    procedure AfterConstruction; override;
    destructor Destroy; override;
    /// Sunucudan yanıt bekleniyor.
    property Busy: Boolean read FBusy;
  end;

implementation

{$R *.dfm}

uses
  System.JSON,
  System.Math,
  System.Threading,
  Winapi.Windows,
  Vcl.Graphics,
  uApiClient,
  uAppContext,
  uAppTheme,
  uJsonHelper,
  uLocalizer,
  uNavPane,
  uUserGrants;

type
  /// Bir matrisin ayarları: sunucudaki ad, kaydedilen satır anahtarı, başlıklar ve kod biçimi.
  TMatrixInfo = record
    Entity: string;
    RowField: string;
    RowCaptionID: Integer;
    RowCaption: string;
    CodeCaptionID: Integer;
    CodeCaption: string;
    CodeList: Boolean;
    HasFilters: Boolean;
  end;

const
  C_MATRICES: array[0..2] of TMatrixInfo = (
    (Entity: 'mappshotel'; RowField: 'HotelID'; RowCaptionID: 10740; RowCaption: 'Hotel';
     CodeCaptionID: 16353; CodeCaption: 'Hotel Code'; CodeList: True; HasFilters: False),
    (Entity: 'mappsroom'; RowField: 'RoomID'; RowCaptionID: 10691; RowCaption: 'Room';
     CodeCaptionID: 12085; CodeCaption: 'Room Code'; CodeList: True; HasFilters: True),
    (Entity: 'mappsboard'; RowField: 'BoardID'; RowCaptionID: 10550; RowCaption: 'Board';
     CodeCaptionID: 10615; CodeCaption: 'Code'; CodeList: False; HasFilters: False));
  C_NO_KIND         = -1;
  C_FIELD_ITEMS     = 'items';
  C_FIELD_LANGUAGE  = 'Language';
  C_FIELD_ROW_ID    = 'RowID';
  C_FIELD_ROW_NAME  = 'RowName';
  C_FIELD_ROW_USER  = 'RowNameUser';
  C_FIELD_ROW_CODE  = 'RowCode';
  C_FIELD_OP_ID     = 'OperatorID';
  C_FIELD_OP_CODE   = 'OperatorCode';
  C_FIELD_MAPPS_ID  = 'MappsID';
  C_FIELD_CODE      = 'MappingCode';
  C_FIELD_MAPPS     = 'Mapps';
  C_FIELD_ROW_KIND  = 'RowKind';
  C_ROW_OPERATOR    = 0;
  C_ROW_RECORD      = 1;
  C_ROW_SEASON      = 2;
  C_ROW_HOTEL       = 3;
  C_FIELD_HOTEL_ID  = 'HotelID';
  C_FIELD_SEASON_ID = 'SeasonID';
  C_CAP_GENERAL     = 10038;   // General (sezondan bağımsız kodlar)
  C_GENERAL_SEASON  = 0;
  C_NO_ITEM         = -1;
  C_CODE_SEPARATOR  = ';';
  C_CAP_LOADING     = 23713;   // Loading... (035)
  C_COL_NAME        = 0;
  C_COL_CODE        = 1;
  C_FIXED_COLS      = 2;
  C_FIXED_ROWS      = 1;
  C_NO_CELL         = -1;
  C_BASE_PPI        = 96;
  C_NAME_WIDTH      = 320;
  C_CODE_WIDTH      = 90;
  C_OPERATOR_WIDTH  = 110;
  C_TEXT_MARGIN     = 6;

// Matrisin C_MATRICES içindeki sırası; yoksa C_NO_KIND.
function KindOf(const AEntity: string): Integer;
var
  LIndex: Integer;
begin
  Result := C_NO_KIND;
  for LIndex := Low(C_MATRICES) to High(C_MATRICES) do
  begin
    if (Result = C_NO_KIND) and SameText(C_MATRICES[LIndex].Entity, AEntity) then
      Result := LIndex;
  end;
end;

{ TfrmMappingMatrix }

class constructor TfrmMappingMatrix.CreateLive;
begin
  FLive := TList<TfrmMappingMatrix>.Create;
end;

class destructor TfrmMappingMatrix.DestroyLive;
begin
  FreeAndNil(FLive);
end;

class function TfrmMappingMatrix.IsLive(AForm: TfrmMappingMatrix): Boolean;
begin
  Result := (FLive <> nil) and FLive.Contains(AForm);
end;

procedure TfrmMappingMatrix.AfterConstruction;
begin
  inherited;
  if FLive <> nil then
    FLive.Add(Self);
end;

// Kapanış: alt kontroller serbest kalırken olaylar tetiklenmesin. Tablo yok edilirken düzenleyici kapanır,
// metni SetEditText ile geri yazılır ve OnExit gelir; bu sırada combo'lar serbest kalmış olabilir
// (alan nil) ve kayıt isteği başlatılırdı. Olaylar önce ayrılır, form canlı listeden çıkar.
destructor TfrmMappingMatrix.Destroy;
begin
  if FLive <> nil then
    FLive.Remove(Self);
  // DFM okunamadan çıkılmışsa kontroller nil olabilir.
  if grdMatrix <> nil then
  begin
    grdMatrix.OnExit        := nil;
    grdMatrix.OnSelectCell  := nil;
    grdMatrix.OnSetEditText := nil;
    grdMatrix.OnGetEditText := nil;
    grdMatrix.OnDrawCell    := nil;
  end;
  if cmbHotel <> nil then
    cmbHotel.OnChange := nil;
  if cmbSeason <> nil then
    cmbSeason.OnChange := nil;
  if edtSearch <> nil then
    edtSearch.OnChange := nil;
  inherited;
end;

class function TfrmMappingMatrix.Supports(const AEntity: string): Boolean;
begin
  Result := KindOf(AEntity) <> C_NO_KIND;
end;

class function TfrmMappingMatrix.CreateEmbedded(AParent: TWinControl; AFormID: Integer; const ATitle: string;
  const AEntity: string): TfrmMappingMatrix;
begin
  if not Supports(AEntity) then
    raise EArgumentException.CreateFmt('Unknown mapping matrix: %s', [AEntity]);
  Result := TfrmMappingMatrix.Create(AParent);
  try
    Result.BorderStyle := bsNone;
    Result.Parent      := AParent;
    Result.Align       := alClient;
    Result.Setup(AFormID, ATitle, AEntity);
    Result.Visible := True;
  except
    Result.Free;
    raise;
  end;
end;

procedure TfrmMappingMatrix.Setup(AFormID: Integer; const ATitle: string; const AEntity: string);
begin
  // Tag = FormID: başlık ve yetki bu numaradan gelir.
  Tag      := AFormID;
  FKind    := KindOf(AEntity);
  FEditCol := C_NO_CELL;
  FEditRow := C_NO_CELL;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlTools, C_NAV_COLOR_CONTENT);
  lblTitle.Caption   := ATitle;
  lblInfo.Font.Color := C_NAV_COLOR_SUBTLE;
  ArrangeTools;
  SizeColumns;
  LoadMatrix;
end;

// Otel ve sezon seçimi yalnızca oda matrisinde vardır; diğerlerinde arama ve yenile sola kayar.
procedure TfrmMappingMatrix.ArrangeTools;
var
  LShift: Integer;
begin
  cmbHotel.Visible  := C_MATRICES[FKind].HasFilters;
  cmbSeason.Visible := C_MATRICES[FKind].HasFilters;
  if not C_MATRICES[FKind].HasFilters then
  begin
    LShift := edtSearch.Left - cmbHotel.Left;
    edtSearch.Left  := edtSearch.Left - LShift;
    btnRefresh.Left := btnRefresh.Left - LShift;
  end;
end;

// Combo'da seçili kaydın numarası; seçim yoksa 0.
function TfrmMappingMatrix.SelectedID(ACombo: TComboBox; const AIDs: TArray<Integer>): Integer;
begin
  Result := 0;
  if (ACombo.ItemIndex >= 0) and (ACombo.ItemIndex <= High(AIDs)) then
    Result := AIDs[ACombo.ItemIndex];
end;

// Hücre düzenleme açıkken bekleyen kayıt da yetkiye bağlıdır: yeni kod Create, değişen Update ister.
function TfrmMappingMatrix.CanEdit: Boolean;
begin
  Result := not FBusy and (TUserGrants.Can(Integer(Tag), gaCreate) or TUserGrants.Can(Integer(Tag), gaUpdate));
end;

// Yalnızca operatör hücreleri, yetki varsa ve sunucu beklenmiyorsa düzenlenir.
procedure TfrmMappingMatrix.ApplyEditing(ACol: Integer; ARow: Integer);
begin
  if (ACol >= C_FIXED_COLS) and (RowIndex(ARow) >= 0) and CanEdit then
    grdMatrix.Options := grdMatrix.Options + [goEditing]
  else
    grdMatrix.Options := grdMatrix.Options - [goEditing];
end;

procedure TfrmMappingMatrix.SetBusy(ABusy: Boolean);
begin
  FBusy := ABusy;
  btnRefresh.Enabled := not ABusy;
  cmbHotel.Enabled   := not ABusy;
  cmbSeason.Enabled  := not ABusy;
  ApplyEditing(grdMatrix.Col, grdMatrix.Row);
end;

// İş arka planda yapılır; sonuç (metin, hata) ana thread'de ADone'a verilir.
procedure TfrmMappingMatrix.RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
var
  LSelf: TfrmMappingMatrix;
begin
  LSelf := Self;
  SetBusy(True);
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
          // Form yanıt beklenirken serbest kaldıysa sonuç atılır.
          if IsLive(LSelf) then
          begin
            LSelf.SetBusy(False);
            ADone(LResult, LError);
            if LSelf.FReloadPending then
            begin
              LSelf.FReloadPending := False;
              LSelf.LoadMatrix;
            end;
          end;
        end);
    end);
end;

procedure TfrmMappingMatrix.LoadMatrix;
var
  LClient: THVApiClient;
  LEntity: string;
  LFilter: TJSONObject;
  LFilterJson: string;
  LSelf: TfrmMappingMatrix;
begin
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair(C_FIELD_LANGUAGE, TLocalizer.Language);
    if C_MATRICES[FKind].HasFilters then
    begin
      LFilter.AddPair(C_FIELD_HOTEL_ID, TJSONNumber.Create(SelectedID(cmbHotel, FHotelIDs)));
      LFilter.AddPair(C_FIELD_SEASON_ID, TJSONNumber.Create(SelectedID(cmbSeason, FSeasonIDs)));
    end;
    LFilterJson := LFilter.ToJSON;
  finally
    LFilter.Free;
  end;
  LClient := TAppContext.Client;
  LEntity := C_MATRICES[FKind].Entity;
  LSelf   := Self;
  lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(LEntity, LFilterJson);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.MatrixLoaded(AJson, AError);
    end);
end;

procedure TfrmMappingMatrix.MatrixLoaded(const AJson: string; const AError: string);
begin
  if AError <> '' then
    lblInfo.Caption := AError
  else
  begin
    lblInfo.Caption := '';
    ReadMatrix(AJson);
    FillRows;
  end;
end;

// Kod listesi ekranda ';' ile ayrılmış kodlardır, sonda ';' yoktur ("A;B"). Sunucu her kodu ';' ile bitirerek
// saklar ("A;B;", boş liste ";"); karşılaştırma bu biçim üzerinden yapılır.
function NormalizeCodes(const AText: string): string;
var
  LPart: string;
begin
  Result := '';
  for LPart in AText.Split([C_CODE_SEPARATOR]) do
  begin
    if Trim(LPart) <> '' then
    begin
      if Result <> '' then
        Result := Result + C_CODE_SEPARATOR;
      Result := Result + Trim(LPart);
    end;
  end;
end;

// Ekranda gösterilen ve karşılaştırılan kod: kod listesi matrisinde (mappshotel) NormalizeCodes, tek kodda kırpılmış
// metin.
function TfrmMappingMatrix.CleanCode(const AText: string): string;
begin
  if C_MATRICES[FKind].CodeList then
    Result := NormalizeCodes(AText)
  else
    Result := Trim(AText);
end;

// Sunucu iki tür satır döner (Sql\043, 045): RowKind 0 sütun olacak operatörler, RowKind 1 eşleştirilen kayıtlar
// (Mapps alanında eşleşmeleri JSON dizisi olarak). Burada satır ve operatör listelerine ve [satır][operatör]
// dizilerine çevrilir.
procedure TfrmMappingMatrix.ReadMatrix(const AJson: string);
var
  LEntry: Integer;
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LMapp: TJSONValue;
  LMapps: TJSONValue;
  LName: string;
  LOperator: Integer;
  LOperators: TDictionary<Integer, Integer>;
  LRoot: TJSONValue;
begin
  FRowIDs      := nil;
  FRowNames    := nil;
  FRowCodes    := nil;
  FOperatorIDs   := nil;
  FOperatorCodes := nil;
  FMappsIDs      := nil;
  FCodes         := nil;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := nil;
    if LRoot is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LRoot), C_FIELD_ITEMS);
    if LItems is TJSONArray then
    begin
      LOperators := TDictionary<Integer, Integer>.Create;
      try
        // Operatör satırları kayıtlardan önce gelir; her satırın sütun sayısı bunlardan çıkar.
        for LIndex := 0 to TJSONArray(LItems).Count - 1 do
        begin
          if (TJSONArray(LItems).Items[LIndex] is TJSONObject) and
            (TJsonHelper.Int(TJSONObject(TJSONArray(LItems).Items[LIndex]), C_FIELD_ROW_KIND) = C_ROW_OPERATOR) then
          begin
            LItem := TJSONObject(TJSONArray(LItems).Items[LIndex]);
            LOperators.AddOrSetValue(TJsonHelper.Int(LItem, C_FIELD_OP_ID), Length(FOperatorIDs));
            FOperatorIDs   := FOperatorIDs + [TJsonHelper.Int(LItem, C_FIELD_OP_ID)];
            FOperatorCodes := FOperatorCodes + [TJsonHelper.Str(LItem, C_FIELD_OP_CODE)];
          end;
        end;
        for LIndex := 0 to TJSONArray(LItems).Count - 1 do
        begin
          if (TJSONArray(LItems).Items[LIndex] is TJSONObject) and
            (TJsonHelper.Int(TJSONObject(TJSONArray(LItems).Items[LIndex]), C_FIELD_ROW_KIND) = C_ROW_RECORD) then
          begin
            LItem  := TJSONObject(TJSONArray(LItems).Items[LIndex]);
            LEntry := Length(FRowIDs);
            LName  := TJsonHelper.Str(LItem, C_FIELD_ROW_USER);
            if LName = '' then
              LName := TJsonHelper.Str(LItem, C_FIELD_ROW_NAME);
            FRowIDs   := FRowIDs + [TJsonHelper.Int(LItem, C_FIELD_ROW_ID)];
            FRowNames := FRowNames + [LName];
            FRowCodes := FRowCodes + [TJsonHelper.Str(LItem, C_FIELD_ROW_CODE)];
            SetLength(FMappsIDs, LEntry + 1);
            SetLength(FCodes, LEntry + 1);
            SetLength(FMappsIDs[LEntry], Length(FOperatorIDs));
            SetLength(FCodes[LEntry], Length(FOperatorIDs));
            LMapps := TJSONObject.ParseJSONValue(TJsonHelper.Str(LItem, C_FIELD_MAPPS));
            try
              if LMapps is TJSONArray then
              begin
                for LMapp in TJSONArray(LMapps) do
                begin
                  if (LMapp is TJSONObject) and
                    LOperators.TryGetValue(TJsonHelper.Int(TJSONObject(LMapp), C_FIELD_OP_ID), LOperator) then
                  begin
                    FMappsIDs[LEntry][LOperator] := TJsonHelper.Int(TJSONObject(LMapp), C_FIELD_MAPPS_ID);
                    FCodes[LEntry][LOperator]    := CleanCode(TJsonHelper.Str(TJSONObject(LMapp), C_FIELD_CODE));
                  end;
                end;
              end;
            finally
              LMapps.Free;
            end;
          end;
        end;
        // Süzgeç seçenekleri (oda matrisi; Sql\044): sezonlar her yanıtta, oteller yalnızca otel seçilmemişken
        // gelir. Combo'lar bir kez doldurulur; sezon olarak en yenisi seçilir (aktarılan kodlar sezonludur).
        if C_MATRICES[FKind].HasFilters and (cmbSeason.Items.Count = 0) then
        begin
          cmbSeason.Items.Add(TLocalizer.Caption(C_CAP_GENERAL, 'General'));
          FSeasonIDs := [C_GENERAL_SEASON];
          for LIndex := 0 to TJSONArray(LItems).Count - 1 do
          begin
            if (TJSONArray(LItems).Items[LIndex] is TJSONObject) and
              (TJsonHelper.Int(TJSONObject(TJSONArray(LItems).Items[LIndex]), C_FIELD_ROW_KIND) = C_ROW_SEASON) then
            begin
              LItem := TJSONObject(TJSONArray(LItems).Items[LIndex]);
              cmbSeason.Items.Add(TJsonHelper.Str(LItem, C_FIELD_ROW_NAME));
              FSeasonIDs := FSeasonIDs + [TJsonHelper.Int(LItem, C_FIELD_ROW_ID)];
            end;
          end;
          cmbSeason.ItemIndex := Min(1, cmbSeason.Items.Count - 1);
        end;
        if C_MATRICES[FKind].HasFilters and (cmbHotel.Items.Count = 0) then
        begin
          for LIndex := 0 to TJSONArray(LItems).Count - 1 do
          begin
            if (TJSONArray(LItems).Items[LIndex] is TJSONObject) and
              (TJsonHelper.Int(TJSONObject(TJSONArray(LItems).Items[LIndex]), C_FIELD_ROW_KIND) = C_ROW_HOTEL) then
            begin
              LItem := TJSONObject(TJSONArray(LItems).Items[LIndex]);
              LName := TJsonHelper.Str(LItem, C_FIELD_ROW_USER);
              if LName = '' then
                LName := TJsonHelper.Str(LItem, C_FIELD_ROW_NAME);
              cmbHotel.Items.Add(Format('%s (%s)', [LName, TJsonHelper.Str(LItem, C_FIELD_ROW_CODE)]));
              FHotelIDs := FHotelIDs + [TJsonHelper.Int(LItem, C_FIELD_ROW_ID)];
            end;
          end;
          cmbHotel.ItemIndex := C_NO_ITEM;
        end;
      finally
        LOperators.Free;
      end;
    end;
  finally
    LRoot.Free;
  end;
end;

// Görünen satırlar: arama metni adında ya da kodunda geçen kayıtlar.
procedure TfrmMappingMatrix.FillRows;
var
  LFilter: string;
  LEntry: Integer;
begin
  FEditCol := C_NO_CELL;
  FEditRow := C_NO_CELL;
  LFilter  := Trim(edtSearch.Text).ToUpper;
  FRows    := nil;
  for LEntry := 0 to High(FRowIDs) do
  begin
    if (LFilter = '') or FRowNames[LEntry].ToUpper.Contains(LFilter) or
      FRowCodes[LEntry].ToUpper.Contains(LFilter) then
      FRows := FRows + [LEntry];
  end;
  grdMatrix.ColCount := C_FIXED_COLS + Max(1, Length(FOperatorIDs));
  grdMatrix.RowCount := C_FIXED_ROWS + Max(1, Length(FRows));
  SizeColumns;
  grdMatrix.Invalidate;
end;

procedure TfrmMappingMatrix.SizeColumns;
var
  LCol: Integer;
begin
  grdMatrix.ColWidths[C_COL_NAME] := MulDiv(C_NAME_WIDTH, CurrentPPI, C_BASE_PPI);
  grdMatrix.ColWidths[C_COL_CODE] := MulDiv(C_CODE_WIDTH, CurrentPPI, C_BASE_PPI);
  for LCol := C_FIXED_COLS to grdMatrix.ColCount - 1 do
    grdMatrix.ColWidths[LCol] := MulDiv(C_OPERATOR_WIDTH, CurrentPPI, C_BASE_PPI);
end;

// Grid satırının kayıt sırası; boş ya da başlık satırında -1.
function TfrmMappingMatrix.RowIndex(AGridRow: Integer): Integer;
begin
  Result := -1;
  if (AGridRow >= C_FIXED_ROWS) and (AGridRow - C_FIXED_ROWS <= High(FRows)) then
    Result := FRows[AGridRow - C_FIXED_ROWS];
end;

// Düzenlenen hücre kaydedilir (metin değiştiyse). Başka hücre seçilince, arama değişince ve tablodan
// çıkınca çağrılır.
procedure TfrmMappingMatrix.CommitEdit;
var
  LCode: string;
  LEntry: Integer;
  LOperator: Integer;
begin
  if (FEditCol = C_NO_CELL) or (FEditRow = C_NO_CELL) or (csDestroying in ComponentState) then
    Exit;
  LEntry    := RowIndex(FEditRow);
  LOperator := FEditCol - C_FIXED_COLS;
  LCode     := CleanCode(FEditText);
  FEditCol  := C_NO_CELL;
  FEditRow  := C_NO_CELL;
  if (LEntry >= 0) and (LOperator >= 0) and (LOperator <= High(FOperatorIDs)) and
    (LCode <> FCodes[LEntry][LOperator]) then
    SaveCell(LEntry, LOperator, LCode);
end;

// Yeni kod CREATE (Id 0), değişen kod UPDATE (Id = MappsID), boşaltılan kod DELETE gönderir.
// Kaydedilemezse hücre eski koduyla kalır ve hata başlıkta gösterilir.
procedure TfrmMappingMatrix.SaveCell(ARow: Integer; AOperator: Integer; const ACode: string);
var
  LClient: THVApiClient;
  LCode: string;
  LData: TJSONObject;
  LDataJson: string;
  LEntity: string;
  LEntry: Integer;
  LMappsID: Integer;
  LOperator: Integer;
  LSelf: TfrmMappingMatrix;
begin
  // Kaydı olmayan hücre boşaltıldıysa gönderilecek bir şey yoktur.
  if (FMappsIDs[ARow][AOperator] = 0) and (ACode = '') then
    Exit;
  LMappsID  := FMappsIDs[ARow][AOperator];
  LEntry    := ARow;
  LOperator := AOperator;
  LCode     := ACode;
  LData := TJSONObject.Create;
  try
    LData.AddPair(C_FIELD_OP_ID, TJSONNumber.Create(FOperatorIDs[AOperator]));
    LData.AddPair(C_MATRICES[FKind].RowField, TJSONNumber.Create(FRowIDs[ARow]));
    if C_MATRICES[FKind].HasFilters then
    begin
      LData.AddPair(C_FIELD_HOTEL_ID, TJSONNumber.Create(SelectedID(cmbHotel, FHotelIDs)));
      LData.AddPair(C_FIELD_SEASON_ID, TJSONNumber.Create(SelectedID(cmbSeason, FSeasonIDs)));
    end;
    LData.AddPair(C_FIELD_CODE, LCode);
    LDataJson := LData.ToJSON;
  finally
    LData.Free;
  end;
  LClient := TAppContext.Client;
  LEntity := C_MATRICES[FKind].Entity;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      if LCode = '' then
      begin
        LClient.EntityDelete(LEntity, LMappsID);
        Result := '0';
      end
      else
        Result := IntToStr(LClient.EntitySave(LEntity, LMappsID, LDataJson));
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.lblInfo.Caption := AError
      else
      begin
        LSelf.FMappsIDs[LEntry][LOperator] := StrToIntDef(AResult, 0);
        LSelf.FCodes[LEntry][LOperator]    := LCode;
        LSelf.lblInfo.Caption := TLocalizer.Text('Common.Saved', 'Saved.');
      end;
      LSelf.grdMatrix.Invalidate;
    end);
end;

procedure TfrmMappingMatrix.btnRefreshClick(Sender: TObject);
begin
  if not FBusy then
    LoadMatrix;
end;

// Otel ya da sezon değişti: matris yeniden okunur (sunucu beklenirken değiştiyse yanıt gelince).
procedure TfrmMappingMatrix.cmbFilterChange(Sender: TObject);
begin
  CommitEdit;
  if FBusy then
    FReloadPending := True
  else
    LoadMatrix;
end;

procedure TfrmMappingMatrix.edtSearchChange(Sender: TObject);
begin
  CommitEdit;
  FillRows;
end;

procedure TfrmMappingMatrix.grdMatrixSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
begin
  if (ACol <> FEditCol) or (ARow <> FEditRow) then
    CommitEdit;
  ApplyEditing(ACol, ARow);
end;

procedure TfrmMappingMatrix.grdMatrixGetEditText(Sender: TObject; ACol, ARow: LongInt; var Value: string);
var
  LEntry: Integer;
begin
  LEntry := RowIndex(ARow);
  Value  := '';
  if (ACol = FEditCol) and (ARow = FEditRow) then
    Value := FEditText
  else if (LEntry >= 0) and (ACol >= C_FIXED_COLS) and (ACol - C_FIXED_COLS <= High(FOperatorIDs)) then
    Value := FCodes[LEntry][ACol - C_FIXED_COLS];
end;

procedure TfrmMappingMatrix.grdMatrixSetEditText(Sender: TObject; ACol, ARow: LongInt; const Value: string);
begin
  FEditCol  := ACol;
  FEditRow  := ARow;
  FEditText := Value;
end;

procedure TfrmMappingMatrix.grdMatrixExit(Sender: TObject);
begin
  CommitEdit;
end;

procedure TfrmMappingMatrix.grdMatrixDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect;
  AState: TGridDrawState);
var
  LEntry: Integer;
  LOperator: Integer;
  LText: string;
  LTextRect: TRect;
begin
  LEntry    := RowIndex(ARow);
  LOperator := ACol - C_FIXED_COLS;
  grdMatrix.Canvas.Brush.Style := bsSolid;
  if (ARow < C_FIXED_ROWS) or (ACol < C_FIXED_COLS) then
    grdMatrix.Canvas.Brush.Color := C_NAV_COLOR_PANE
  else if gdSelected in AState then
    grdMatrix.Canvas.Brush.Color := C_NAV_COLOR_SELECTED
  else
    grdMatrix.Canvas.Brush.Color := C_NAV_COLOR_CARD;
  grdMatrix.Canvas.FillRect(ARect);
  // DefaultDrawing kapalıyken tuval tablonun yazı tipini kendiliğinden almaz.
  grdMatrix.Canvas.Font.Assign(grdMatrix.Font);
  grdMatrix.Canvas.Font.Color := C_NAV_COLOR_TEXT;
  LText := '';
  if ARow < C_FIXED_ROWS then
  begin
    if ACol = C_COL_NAME then
      LText := TLocalizer.Caption(C_MATRICES[FKind].RowCaptionID, C_MATRICES[FKind].RowCaption)
    else if ACol = C_COL_CODE then
      LText := TLocalizer.Caption(C_MATRICES[FKind].CodeCaptionID, C_MATRICES[FKind].CodeCaption)
    else if LOperator <= High(FOperatorCodes) then
      LText := FOperatorCodes[LOperator];
  end
  else if LEntry >= 0 then
  begin
    if ACol = C_COL_NAME then
      LText := FRowNames[LEntry]
    else if ACol = C_COL_CODE then
      LText := FRowCodes[LEntry]
    else if LOperator <= High(FOperatorIDs) then
    begin
      // Kaydedilmeyi bekleyen metin, kayıttaki kodun yerine gösterilir.
      if (ACol = FEditCol) and (ARow = FEditRow) then
        LText := FEditText
      else
        LText := FCodes[LEntry][LOperator];
    end;
  end;
  LTextRect := ARect;
  InflateRect(LTextRect, -MulDiv(C_TEXT_MARGIN, CurrentPPI, C_BASE_PPI), 0);
  DrawText(grdMatrix.Canvas.Handle, PChar(LText), Length(LText), LTextRect,
    DT_SINGLELINE or DT_VCENTER or DT_LEFT or DT_END_ELLIPSIS or DT_NOPREFIX);
end;

end.
