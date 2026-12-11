# -*- coding: utf-8 -*-
# [common].[Rooms] giriş formu: otelin oda tanımı (Hotel Rooms 10184; temel oda tanımı, 05.12.2026).
# Etiket numaraları [system].[Captions] kayıtlarıdır (05.12.2026'da tablodan metinle bulundu; 0 = uygun kayıt yok,
# DFM'deki İngilizce metin gösterilir). Sekmeli form: General / Capacity / Details. Ad ve ipucu çok dillidir.
# Tablonun bütün kolonları formda durur: yordam gönderilmeyen alanı varsayılanla yazar.
# Sunucu kuralları (Sql\039_common_rooms.sql): oda kodu = RoomID (sunucu verir, değişmez), otel sonradan
# değişmez (422), sıra otel içinde 1..N yeniden numaralanır, boş bağlantılara eski sistemin varsayılanları yazılır.
# Paxes sekmesi (05.12.2026): odanın kişi kombinasyonları ([common].[RoomPaxes], Sql\041_common_roompaxes.sql).
# Kombinasyonları oda kaydından sonra sunucu üretir; sekmede yalnızca Aktif ([Status]) ve Görünüm ([Category])
# işaretleri değişir ve tıklandığı anda kaydedilir (eski ekrandaki gibi; formun Save / Cancel düğmelerinden
# bağımsızdır). Okuma entities/roompaxes ucuyla (@RoomID süzgeci) yapılır.
E, S, N, L, T = 'edt', 'spn', 'num', 'lkp', 'txt'
B = {'max': 255}
SM = {'max': 32767}
SPEC = {
    'unit': 'fRoomEdit', 'form': 'frmRoomEdit', 'cls': 'TfrmRoomEdit',
    'entity': 'rooms', 'caption': 'Hotel room', 'dir': 'Source/Forms/Common',
    'doc': '[common].[Rooms] giriş formu: otelin oda tanımı.',
    'iuses': ['System.Generics.Collections', 'Vcl.Grids'],
    'private': '''  strict private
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
''',
    'extra_uses': '''
uses
  System.JSON,
  System.Math,
  uAppContext,
  uClientLog,
  uJsonHelper,
  uLocalizer,
  uNavPane;
''',
    'extra_const': '''  C_ENTITY_ROOM_PAXES = 'roompaxes';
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
''',
    'extra_decl': '''    procedure FetchData; override;
    procedure LoadData; override;
''',
    'extra_impl': '''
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
''',
    'tabs': [
        {'name': 'General', 'caption': 'General', 'cap': 10396,
         'rows': [
             [(E, 'NameEN', 'Name (English)', 11865, {'span': 2, 'maxlen': 4000}),
              (E, 'NameTR', 'Name (Turkish)', 11866, {'span': 2, 'maxlen': 4000})],
             [(E, 'HintEN', 'Hint (English)', 11145, {'span': 2, 'maxlen': 4000}),
              (E, 'HintTR', 'Hint (Turkish)', 11146, {'span': 2, 'maxlen': 4000})],
             [(E, 'NameUser', 'Name (user language)', 15192, {'span': 2, 'maxlen': 4000}),
              (E, 'HintUser', 'Hint (user language)', 15725, {'span': 2, 'maxlen': 4000})],
             [(L, 'HotelID', 'Hotel', 10740, {'span': 2}),
              (E, 'RoomCode', 'Room code', 12085, {'maxlen': 20}),
              (S, 'Order', 'Order', 12239, SM)],
             [(L, 'CategoryID', 'Room type', 11950, {}),
              (L, 'ViewID', 'Room view', 11951, {}),
              (L, 'BuildingID', 'Building', 11947, {}),
              (S, 'RoomCount', 'Room count', 11348, SM)],
             [(L, 'AllotmentID', 'Allotment type', 12091, {}),
              (L, 'PricingID', 'Pricing', 12092, {}),
              (L, 'DurationID', 'Duration', 10673, {}),
              (L, 'ChildrenID', 'Children', 13313, {})],
             [(E, 'AlterCode', 'Alter code', 19806, {'maxlen': 20}),
              (E, 'GroupCode', 'Group code', 10709, {'maxlen': 20}),
              (E, 'HotelCode', 'Hotel code', 16353, {'maxlen': 14}),
              (E, 'BaseCode', 'Base code', 22240, {'maxlen': 14})],
         ],
         'checks': [
             [('Status', 'Status', 10306, True), ('IsDefault', 'Is default', 10652, False),
              ('IsSpecial', 'Is special', 15240, False), ('IsCommon', 'Common', 10604, False)],
             [('IsBase', 'Base room', 10607, False)],
         ]},
        {'name': 'Capacity', 'caption': 'Capacity', 'cap': 11297,
         'rows': [
             [(S, 'AdultMin', 'Min adult', 11129, B),
              (S, 'AdultMax', 'Max adult', 11130, B),
              (S, 'ChildMin', 'Min child', 11132, B),
              (S, 'ChildMax', 'Max child', 11133, B)],
             [(S, 'InfantMin', 'Min infant', 11192, B),
              (S, 'InfantMax', 'Max infant', 11193, B),
              (S, 'StandartBed', 'Std bed', 22247, B),
              (S, 'TotalBed', 'Total beds', 11189, B)],
             [(S, 'MinPax', 'Min pax', 0, B),
              (S, 'MaxPax', 'Max pax', 0, B),
              (S, 'BedRooms', 'Bedrooms', 11135, B),
              (S, 'InfantSts', 'Infant status', 0, B)],
             [(N, 'InfantAge', 'Age of infant', 10679, {}),
              (N, 'ChildAge', 'Age of child', 10678, {}),
              (S, 'ChildAges', 'Child ages', 0, B),
              (S, 'Forecast', 'Forecast', 11787, B)],
             [(S, 'Adult', 'Adult', 12275, B),
              (S, 'Child', 'Child', 12276, B),
              (S, 'CalcAdult', 'Calc adult', 0, B),
              (S, 'CalcChild', 'Calc child', 0, B)],
             [(S, 'RoomMin', 'Min rooms', 12467, B),
              (S, 'RoomMax', 'Max rooms', 12466, B),
              (S, 'OneMale', 'One male', 0, B),
              (S, 'TwoMale', 'Two male', 0, B)],
         ],
         'checks': []},
        {'name': 'Details', 'caption': 'Details', 'cap': 10182,
         'rows': [
             [(N, 'RateMin', 'Min rate', 11182, {}),
              (N, 'RateMax', 'Max rate', 11183, {}),
              (E, 'GiataCode', 'Giata code', 11977, {'maxlen': 14}),
              (E, 'BaseValues', 'Base values', 0, {'maxlen': 20})],
             [(S, 'SellingID', 'Selling', 12108, {}),
              (S, 'BaseID', 'Base room', 10607, {}),
              (S, 'GroupID', 'Group', 10031, {}),
              (S, 'CommonID', 'Common', 10604, {})],
             [(S, 'TruvaID', 'Truva ID', 23720, {}),
              (S, 'ReferenceID', 'Reference', 10906, {}),
              (S, 'Category', 'Category', 10910, {'max': 255, 'value': 1}),
              (S, 'Level', 'Level', 10782, {'max': 255, 'value': 1})],
             [(L, 'IconID', 'Icon ID', 10835, {'tag': 774}),
              (E, 'Notes', 'Notes', 10243, {'span': 2, 'maxlen': 200})],
             [(T, 'Details', 'Details', 10182, {'span': 4, 'rows': 2})],
             [(E, 'Features', 'Features', 22243, {'span': 4, 'maxlen': 4000, 'text': '{}'})],
             [(E, 'Mappings', 'Mappings', 0, {'span': 4, 'maxlen': 8000})],
         ],
         'checks': []},
        {'name': 'Paxes', 'caption': 'Room Combinations', 'cap': 22505,
         'rows': [
             [('grd', 'Paxes', 'Room Combinations', 22505, {'span': 4, 'rows': 8, 'cols': 8})],
         ],
         'checks': []},
    ],
}
