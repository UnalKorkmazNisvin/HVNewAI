unit fRoomEdit;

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
  System.Generics.Collections,
  Vcl.Grids;

type
  /// [common].[Rooms] giriş formu: otelin oda tanımı.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmRoomEdit = class(TfrmEntityEdit)
    pgcMain: TPageControl;
    tabGeneral: TTabSheet;
    tabCapacity: TTabSheet;
    tabDetails: TTabSheet;
    tabPaxes: TTabSheet;
    lblFieldNameEN: TLabel;
    lblFieldNameTR: TLabel;
    lblFieldHintEN: TLabel;
    lblFieldHintTR: TLabel;
    lblFieldNameUser: TLabel;
    lblFieldHintUser: TLabel;
    lblFieldHotelID: TLabel;
    lblFieldRoomCode: TLabel;
    lblFieldOrder: TLabel;
    lblFieldCategoryID: TLabel;
    lblFieldViewID: TLabel;
    lblFieldBuildingID: TLabel;
    lblFieldRoomCount: TLabel;
    lblFieldAllotmentID: TLabel;
    lblFieldPricingID: TLabel;
    lblFieldDurationID: TLabel;
    lblFieldChildrenID: TLabel;
    lblFieldAlterCode: TLabel;
    lblFieldGroupCode: TLabel;
    lblFieldHotelCode: TLabel;
    lblFieldBaseCode: TLabel;
    lblFieldAdultMin: TLabel;
    lblFieldAdultMax: TLabel;
    lblFieldChildMin: TLabel;
    lblFieldChildMax: TLabel;
    lblFieldInfantMin: TLabel;
    lblFieldInfantMax: TLabel;
    lblFieldStandartBed: TLabel;
    lblFieldTotalBed: TLabel;
    lblFieldMinPax: TLabel;
    lblFieldMaxPax: TLabel;
    lblFieldBedRooms: TLabel;
    lblFieldInfantSts: TLabel;
    lblFieldInfantAge: TLabel;
    lblFieldChildAge: TLabel;
    lblFieldChildAges: TLabel;
    lblFieldForecast: TLabel;
    lblFieldAdult: TLabel;
    lblFieldChild: TLabel;
    lblFieldCalcAdult: TLabel;
    lblFieldCalcChild: TLabel;
    lblFieldRoomMin: TLabel;
    lblFieldRoomMax: TLabel;
    lblFieldOneMale: TLabel;
    lblFieldTwoMale: TLabel;
    lblFieldRateMin: TLabel;
    lblFieldRateMax: TLabel;
    lblFieldGiataCode: TLabel;
    lblFieldBaseValues: TLabel;
    lblFieldSellingID: TLabel;
    lblFieldBaseID: TLabel;
    lblFieldGroupID: TLabel;
    lblFieldCommonID: TLabel;
    lblFieldTruvaID: TLabel;
    lblFieldReferenceID: TLabel;
    lblFieldCategory: TLabel;
    lblFieldLevel: TLabel;
    lblFieldIconID: TLabel;
    lblFieldNotes: TLabel;
    lblFieldDetails: TLabel;
    lblFieldFeatures: TLabel;
    lblFieldMappings: TLabel;
    lblFieldPaxes: TLabel;
    edtNameEN: TEdit;
    edtNameTR: TEdit;
    edtHintEN: TEdit;
    edtHintTR: TEdit;
    edtNameUser: TEdit;
    edtHintUser: TEdit;
    lkpHotelID: TButtonedEdit;
    edtRoomCode: TEdit;
    spnOrder: TRzSpinEdit;
    lkpCategoryID: TButtonedEdit;
    lkpViewID: TButtonedEdit;
    lkpBuildingID: TButtonedEdit;
    spnRoomCount: TRzSpinEdit;
    lkpAllotmentID: TButtonedEdit;
    lkpPricingID: TButtonedEdit;
    lkpDurationID: TButtonedEdit;
    lkpChildrenID: TButtonedEdit;
    edtAlterCode: TEdit;
    edtGroupCode: TEdit;
    edtHotelCode: TEdit;
    edtBaseCode: TEdit;
    spnAdultMin: TRzSpinEdit;
    spnAdultMax: TRzSpinEdit;
    spnChildMin: TRzSpinEdit;
    spnChildMax: TRzSpinEdit;
    spnInfantMin: TRzSpinEdit;
    spnInfantMax: TRzSpinEdit;
    spnStandartBed: TRzSpinEdit;
    spnTotalBed: TRzSpinEdit;
    spnMinPax: TRzSpinEdit;
    spnMaxPax: TRzSpinEdit;
    spnBedRooms: TRzSpinEdit;
    spnInfantSts: TRzSpinEdit;
    numInfantAge: TEdit;
    numChildAge: TEdit;
    spnChildAges: TRzSpinEdit;
    spnForecast: TRzSpinEdit;
    spnAdult: TRzSpinEdit;
    spnChild: TRzSpinEdit;
    spnCalcAdult: TRzSpinEdit;
    spnCalcChild: TRzSpinEdit;
    spnRoomMin: TRzSpinEdit;
    spnRoomMax: TRzSpinEdit;
    spnOneMale: TRzSpinEdit;
    spnTwoMale: TRzSpinEdit;
    numRateMin: TEdit;
    numRateMax: TEdit;
    edtGiataCode: TEdit;
    edtBaseValues: TEdit;
    spnSellingID: TRzSpinEdit;
    spnBaseID: TRzSpinEdit;
    spnGroupID: TRzSpinEdit;
    spnCommonID: TRzSpinEdit;
    spnTruvaID: TRzSpinEdit;
    spnReferenceID: TRzSpinEdit;
    spnCategory: TRzSpinEdit;
    spnLevel: TRzSpinEdit;
    lkpIconID: TButtonedEdit;
    edtNotes: TEdit;
    txtDetails: TMemo;
    edtFeatures: TEdit;
    edtMappings: TEdit;
    grdPaxes: TDrawGrid;
    chkStatus: TCheckBox;
    chkIsDefault: TCheckBox;
    chkIsSpecial: TCheckBox;
    chkIsCommon: TCheckBox;
    chkIsBase: TCheckBox;
  strict private
    /// Kombinasyon listesi: FetchData'da JSON olarak okunur, LoadData'da dizilere açılır.
    FPaxesJson: string;
    /// Tablodaki satırlar (paralel diziler): kayıt numarası, Aktif ve Görünüm işaretleri, metin hücreleri
    /// (C_COL_ORDER .. C_COL_COUNT - 1 sırasıyla).
    FPaxIDs: TArray<Integer>;
    FPaxStatus: TArray<Integer>;
    FPaxCategory: TArray<Integer>;
    FPaxCells: TArray<TArray<string>>;
    procedure FillPaxes;
    procedure GridDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure GridKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure GridMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure ReadPaxes;
    procedure SizeColumns;
    procedure ToggleFlag(AGridRow: Integer; ACol: Integer);
  protected
    function EntityName: string; override;
    procedure FetchData; override;
    procedure LoadData; override;
  end;

implementation

{$R *.dfm}

uses
  System.JSON,
  System.Math,
  uAppContext,
  uClientLog,
  uJsonHelper,
  uLocalizer,
  uNavPane;

const
  C_ENTITY_NAME = 'rooms';  // sunucudaki ad (entities uçları)
  C_ENTITY_ROOM_PAXES = 'roompaxes';
  C_FIELD_LANGUAGE    = 'Language';
  C_FIELD_ITEMS       = 'items';
  C_FIELD_ROOM_ID     = 'RoomID';
  C_FIELD_PAX_ID      = 'RoomPaxID';
  C_FIELD_STATUS      = 'Status';
  C_FIELD_CATEGORY    = 'Category';
  C_LOG_PAXES         = 'Room pax combinations could not be loaded: ';
  C_MULTI_FORMAT      = '0.###';

  // Tablo: 0. ve 1. sütun işaret kutusu (Aktif, Görünüm), sonrakiler kombinasyonun hücreleri.
  C_COL_STATUS   = 0;
  C_COL_CATEGORY = 1;
  C_COL_ORDER    = 2;
  C_COL_COUNT    = 8;
  C_COLUMN_CAPTIONS: array[C_COL_STATUS..C_COL_COUNT - 1] of Integer = (11987, 10651, 12239, 12275, 12276, 12049,
    22334, 22335);
  C_COLUMN_TEXTS: array[C_COL_STATUS..C_COL_COUNT - 1] of string = ('Active', 'Visible', 'Order', 'Adult', 'Child',
    'Child and Infant Ages', 'Adult Multiply', 'Child Multiply');
  // Metin sütunlarının JSON alanları (C_COL_ORDER'dan başlayarak).
  C_COLUMN_FIELDS: array[C_COL_ORDER..C_COL_COUNT - 1] of string = ('PaxOrder', 'Adult', 'Child', 'ChildText',
    'AdultMultiply', 'ChildMultiply');
  C_COLUMN_PERCENTS: array[C_COL_ORDER..C_COL_COUNT - 1] of Integer = (8, 8, 8, 46, 15, 15);
  C_FIXED_ROWS   = 1;
  C_CHECK_WIDTH  = 64;   // işaret sütunları (96 dpi)
  C_CHECK_SIZE   = 16;   // işaret kutusu (96 dpi)
  C_TEXT_PAD     = 6;
  C_BASE_PPI     = 96;

function TfrmRoomEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

// Hücre metni: sayı ise biçimlenir (çarpanlar en çok üç ondalık), değilse olduğu gibi.
function CellText(AItem: TJSONObject; const AField: string): string;
var
  LValue: TJSONValue;
begin
  LValue := TJsonHelper.Find(AItem, AField);
  if LValue is TJSONNumber then
    Result := FormatFloat(C_MULTI_FORMAT, TJSONNumber(LValue).AsDouble)
  else
    Result := TJsonHelper.Str(AItem, AField);
end;

// Kayıtla birlikte (arka planda) odanın kombinasyonları da okunur; yeni kayıtta kombinasyon yoktur. Okunamazsa
// form yine açılır, Paxes sayfası boş kalır.
procedure TfrmRoomEdit.FetchData;
var
  LFilter: TJSONObject;
begin
  inherited;
  FPaxesJson := '';
  if RecordID <= 0 then
    Exit;
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair(C_FIELD_LANGUAGE, TLocalizer.Language);
    LFilter.AddPair(C_FIELD_ROOM_ID, TJSONNumber.Create(RecordID));
    try
      FPaxesJson := TAppContext.Client.EntityList(C_ENTITY_ROOM_PAXES, LFilter.ToJSON);
    except
      on E: Exception do
        TClientLog.Error(C_LOG_PAXES + E.Message);
    end;
  finally
    LFilter.Free;
  end;
end;

// Kombinasyon listesini ({"items":[{...}, ...]}) dizilere açar.
procedure TfrmRoomEdit.ReadPaxes;
var
  LCells: TArray<string>;
  LCol: Integer;
  LCount: Integer;
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LRoot: TJSONValue;
begin
  FPaxIDs      := nil;
  FPaxStatus   := nil;
  FPaxCategory := nil;
  FPaxCells    := nil;
  LRoot := TJSONObject.ParseJSONValue(FPaxesJson);
  try
    LItems := nil;
    if LRoot is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LRoot), C_FIELD_ITEMS);
    if LItems is TJSONArray then
    begin
      SetLength(FPaxIDs, TJSONArray(LItems).Count);
      SetLength(FPaxStatus, TJSONArray(LItems).Count);
      SetLength(FPaxCategory, TJSONArray(LItems).Count);
      SetLength(FPaxCells, TJSONArray(LItems).Count);
      LCount := 0;
      for LIndex := 0 to TJSONArray(LItems).Count - 1 do
      begin
        if TJSONArray(LItems).Items[LIndex] is TJSONObject then
        begin
          LItem := TJSONObject(TJSONArray(LItems).Items[LIndex]);
          SetLength(LCells, C_COL_COUNT - C_COL_ORDER);
          for LCol := C_COL_ORDER to C_COL_COUNT - 1 do
            LCells[LCol - C_COL_ORDER] := CellText(LItem, C_COLUMN_FIELDS[LCol]);
          FPaxIDs[LCount]      := TJsonHelper.Int(LItem, C_FIELD_PAX_ID);
          FPaxStatus[LCount]   := TJsonHelper.Int(LItem, C_FIELD_STATUS);
          FPaxCategory[LCount] := TJsonHelper.Int(LItem, C_FIELD_CATEGORY);
          FPaxCells[LCount]    := LCells;
          Inc(LCount);
        end;
      end;
      SetLength(FPaxIDs, LCount);
      SetLength(FPaxStatus, LCount);
      SetLength(FPaxCategory, LCount);
      SetLength(FPaxCells, LCount);
    end;
  finally
    LRoot.Free;
  end;
  FPaxesJson := '';
end;

// Sütun genişlikleri: işaret sütunları sabit, kalanı C_COLUMN_PERCENTS oranlarıyla paylaşılır.
procedure TfrmRoomEdit.SizeColumns;
var
  LCol: Integer;
  LRest: Integer;
begin
  grdPaxes.ColCount := C_COL_COUNT;
  grdPaxes.ColWidths[C_COL_STATUS]   := MulDiv(C_CHECK_WIDTH, CurrentPPI, C_BASE_PPI);
  grdPaxes.ColWidths[C_COL_CATEGORY] := MulDiv(C_CHECK_WIDTH, CurrentPPI, C_BASE_PPI);
  LRest := grdPaxes.ClientWidth - GetSystemMetrics(SM_CXVSCROLL) - 2 * grdPaxes.ColWidths[C_COL_STATUS];
  for LCol := C_COL_ORDER to C_COL_COUNT - 1 do
    grdPaxes.ColWidths[LCol] := Max(grdPaxes.DefaultColWidth, MulDiv(LRest, C_COLUMN_PERCENTS[LCol], 100));
end;

procedure TfrmRoomEdit.FillPaxes;
begin
  SizeColumns;
  grdPaxes.RowCount := Max(C_FIXED_ROWS + 1, Length(FPaxIDs) + C_FIXED_ROWS);
  grdPaxes.Row      := C_FIXED_ROWS;
  grdPaxes.Invalidate;
end;

// Aktif ya da Görünüm işaretini değiştirir ve hemen kaydeder (yalnızca o işaret gönderilir). Kaydedilemezse
// işaret eski haline döner ve hata formda gösterilir.
procedure TfrmRoomEdit.ToggleFlag(AGridRow: Integer; ACol: Integer);
var
  LField: string;
  LJson: TJSONObject;
  LRow: Integer;
  LValue: Integer;
begin
  LRow := AGridRow - C_FIXED_ROWS;
  if (LRow < 0) or (LRow > High(FPaxIDs)) or ((ACol <> C_COL_STATUS) and (ACol <> C_COL_CATEGORY)) then
    Exit;
  if ACol = C_COL_STATUS then
  begin
    LField := C_FIELD_STATUS;
    LValue := 1 - Ord(FPaxStatus[LRow] = 1);
  end
  else
  begin
    LField := C_FIELD_CATEGORY;
    LValue := 1 - Ord(FPaxCategory[LRow] = 1);
  end;
  LJson := TJSONObject.Create;
  try
    LJson.AddPair(LField, TJSONNumber.Create(LValue));
    try
      TAppContext.Client.EntitySave(C_ENTITY_ROOM_PAXES, FPaxIDs[LRow], LJson.ToJSON);
      if ACol = C_COL_STATUS then
        FPaxStatus[LRow] := LValue
      else
        FPaxCategory[LRow] := LValue;
      ClearError;
    except
      on E: Exception do
        ShowError(E.Message);
    end;
  finally
    LJson.Free;
  end;
  grdPaxes.Invalidate;
end;

procedure TfrmRoomEdit.GridDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
var
  LBox: TRect;
  LChecked: Boolean;
  LFlags: Cardinal;
  LRow: Integer;
  LSize: Integer;
  LText: string;
  LTextRect: TRect;
begin
  LRow := ARow - C_FIXED_ROWS;
  grdPaxes.Canvas.Brush.Style := bsSolid;
  if ARow < C_FIXED_ROWS then
    grdPaxes.Canvas.Brush.Color := C_NAV_COLOR_PANE
  else if gdSelected in AState then
    grdPaxes.Canvas.Brush.Color := C_NAV_COLOR_SELECTED
  else
    grdPaxes.Canvas.Brush.Color := C_NAV_COLOR_CARD;
  grdPaxes.Canvas.FillRect(ARect);
  // DefaultDrawing kapalıyken tuval tablonun yazı tipini kendiliğinden almaz.
  grdPaxes.Canvas.Font.Assign(grdPaxes.Font);
  grdPaxes.Canvas.Font.Color := C_NAV_COLOR_TEXT;
  LText := '';
  if ARow < C_FIXED_ROWS then
  begin
    if ACol < C_COL_COUNT then
      LText := TLocalizer.Caption(C_COLUMN_CAPTIONS[ACol], C_COLUMN_TEXTS[ACol]);
  end
  else if (LRow >= 0) and (LRow <= High(FPaxIDs)) then
  begin
    if (ACol = C_COL_STATUS) or (ACol = C_COL_CATEGORY) then
    begin
      if ACol = C_COL_STATUS then
        LChecked := FPaxStatus[LRow] = 1
      else
        LChecked := FPaxCategory[LRow] = 1;
      LSize := MulDiv(C_CHECK_SIZE, CurrentPPI, C_BASE_PPI);
      LBox  := Rect(0, 0, LSize, LSize);
      LBox.Offset(ARect.Left + (ARect.Width - LSize) div 2, ARect.Top + (ARect.Height - LSize) div 2);
      LFlags := DFCS_BUTTONCHECK or DFCS_FLAT;
      if LChecked then
        LFlags := LFlags or DFCS_CHECKED;
      DrawFrameControl(grdPaxes.Canvas.Handle, LBox, DFC_BUTTON, LFlags);
    end
    else if ACol < C_COL_COUNT then
      LText := FPaxCells[LRow][ACol - C_COL_ORDER];
  end;
  if LText <> '' then
  begin
    LTextRect := ARect;
    LTextRect.Inflate(-MulDiv(C_TEXT_PAD, CurrentPPI, C_BASE_PPI), 0);
    grdPaxes.Canvas.Brush.Style := bsClear;
    DrawText(grdPaxes.Canvas.Handle, PChar(LText), Length(LText), LTextRect,
      DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
  end;
end;

// İşaret sütunlarına tıklama o işareti değiştirir.
procedure TfrmRoomEdit.GridMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  LCol: LongInt;
  LRow: LongInt;
begin
  grdPaxes.MouseToCell(X, Y, LCol, LRow);
  if Button = mbLeft then
    ToggleFlag(LRow, LCol);
end;

// Boşluk tuşu seçili satırın Aktif işaretini değiştirir.
procedure TfrmRoomEdit.GridKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_SPACE then
  begin
    Key := 0;
    ToggleFlag(grdPaxes.Row, C_COL_STATUS);
  end;
end;

// Oda kodu sunucuda verilir (RoomID) ve değişmez; oda başka bir otele taşınamaz (sunucu da 422 ile reddeder).
// Paxes sayfası FetchData'da okunan kombinasyonlarla doldurulur.
procedure TfrmRoomEdit.LoadData;
begin
  inherited;
  edtRoomCode.ReadOnly := True;
  lkpHotelID.Enabled   := Mode = emNew;
  ReadPaxes;
  grdPaxes.OnDrawCell := GridDrawCell;
  grdPaxes.OnMouseUp  := GridMouseUp;
  grdPaxes.OnKeyDown  := GridKeyDown;
  FillPaxes;
end;

end.
