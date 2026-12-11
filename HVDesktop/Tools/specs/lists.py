# -*- coding: utf-8 -*-
# [workspace].[Lists] giriş formu: dağıtım listesi ve üyeleri (Directory > Distribution Lists).
# Etiket numaraları [system].[Captions] kayıtlarıdır (04.12.2026'da tablodan metinle bulundu; Members 23702 ve
# Directory 23703 kullanıcıdan, tabloda doğrulandı).
# Üyeler rehber kayıtlarıdır ([workspace].[Members], ItemType 1) ve liste kaydıyla birlikte gidip gelir: gizli
# edtMembersJson kutusu okurken [{"ContactID", "Name"}], kaydederken [numara, ...] taşır (sunucu: @MembersJson).
# Members sayfası (kullanıcı kararı 04.12.2026): kategori seçim kutusu (cmbCategory: Users, Tour Guide, Hotel
# Guide ...) + arama kutusu (boxSearch) + işaret sütunlu tablo (grdMembers) + "Selected" kutusu (yalnızca
# üyeler). Adaylar rehberin listesidir (entities/contacts); kullanıcının rehberi okuma yetkisi yoksa tablo
# yalnızca mevcut üyeleri gösterir. Üyeler tabloda her zaman en üsttedir.
E, L, T = 'edt', 'lkp', 'txt'
SPEC = {
    'unit': 'fListEdit', 'form': 'frmListEdit', 'cls': 'TfrmListEdit',
    'entity': 'lists', 'caption': 'Distribution List', 'dir': 'Source/Forms/Workspace',
    'doc': '[workspace].[Lists] giriş formu: dağıtım listesi ve üyeleri.',
    'iuses': ['System.Generics.Collections', 'Vcl.Grids'],
    'private': '''  strict private
    /// Rehberin listesi (aday üyeler): FetchData'da JSON olarak okunur, LoadData'da dizilere açılır.
    FContactsJson: string;
    /// Adaylar (paralel diziler): numara, kategori (C_GROUP_...), tablo hücreleri (C_COL_... - 1 sırasıyla) ve
    /// aramada kullanılan küçük harfli metin.
    FCandidateIDs: TArray<Integer>;
    FCandidateGroups: TArray<Integer>;
    FCandidateCells: TArray<TArray<string>>;
    FCandidateSearch: TArray<string>;
    /// Listenin üyeleri: ContactID -> ad. Tablodaki işaretler buraya yazılır.
    FMembers: TDictionary<Integer, string>;
    /// Tabloda gösterilen satırlar: rehber kaydının numarası, adaylardaki sırası (-1: adaylarda yok) ve
    /// adaylarda olmayan üyenin adı.
    FRowIDs: TArray<Integer>;
    FRowCandidates: TArray<Integer>;
    FRowNames: TArray<string>;
    procedure FillCategories;
    procedure FillMembers;
    procedure FilterChanged(Sender: TObject);
    procedure GridDblClick(Sender: TObject);
    procedure GridDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure GridKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure GridMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    function MembersToJson: string;
    procedure ReadCandidates;
    procedure ReadMembers(const AJson: string);
    function RowCell(ARow: Integer; ACol: Integer): string;
    procedure SizeColumns;
    procedure ToggleRow(AGridRow: Integer);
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
    'extra_const': '''  C_ENTITY_CONTACTS    = 'contacts';
  C_FIELD_LANGUAGE     = 'Language';
  C_FIELD_ITEMS        = 'items';
  C_FIELD_CONTACT_ID   = 'ContactID';
  C_FIELD_NAME         = 'Name';
  C_FIELD_CONTACT_NAME = 'ContactName';
  C_FIELD_OWNER_NAME   = 'OwnerName';
  C_FIELD_OWNER_TYPE   = 'OwnerType';
  C_FIELD_TITLE        = 'Title';
  C_FIELD_EMAIL        = 'Email';
  C_UNKNOWN_FORMAT     = '#%d';   // adı bilinmeyen (rehberden silinmiş) üye
  C_SEARCH_SEPARATOR   = ' ';
  C_LOG_CONTACTS       = 'Contact list could not be loaded: ';

  // Kategoriler: cmbCategory öğelerinin sırası (ItemIndex). Rehber kaydının sahibinden (OwnerType) türer;
  // kişilerde (operation.Persons) tür, eşitlemenin Title kolonuna yazdığı İngilizce metinden tanınır.
  C_GROUP_ALL         = 0;
  C_GROUP_USERS       = 1;
  C_GROUP_TOUR_GUIDE  = 2;
  C_GROUP_HOTEL_GUIDE = 3;
  C_GROUP_TRANSFERIST = 4;
  C_GROUP_DRIVER      = 5;
  C_GROUP_HOTELS      = 6;
  C_GROUP_OPERATORS   = 7;
  C_GROUP_COMPANIES   = 8;
  C_GROUP_DIRECTORY   = 9;   // kullanıcının rehbere eklediği kayıtlar
  C_GROUP_CAPTIONS: array[C_GROUP_ALL..C_GROUP_DIRECTORY] of Integer = (10155, 10723, 10345, 10346, 10347,
    10348, 11916, 11915, 16163, 23703);
  C_GROUP_TEXTS: array[C_GROUP_ALL..C_GROUP_DIRECTORY] of string = ('All', 'Users', 'Tour Guide',
    'Hotel Guide', 'Transferist', 'Driver', 'Hotels', 'Tour Operators', 'Companies', 'Directory');
  C_OWNER_COMPANY  = 1;
  C_OWNER_HOTEL    = 2;
  C_OWNER_OPERATOR = 3;
  C_OWNER_USER     = 4;
  C_OWNER_PERSON   = 5;

  // Tablo: 0. sütun işaret kutusu, sonrakiler adayın hücreleri.
  C_COL_CHECK      = 0;
  C_COL_NAME       = 1;
  C_COL_COUNT      = 5;
  C_COLUMN_CAPTIONS: array[C_COL_NAME..C_COL_COUNT - 1] of Integer = (18229, 11008, 13077, 10660);
  C_COLUMN_TEXTS: array[C_COL_NAME..C_COL_COUNT - 1] of string = ('Name', 'Organisation', 'Title', 'E-mail');
  C_COLUMN_PERCENTS: array[C_COL_NAME..C_COL_COUNT - 1] of Integer = (30, 30, 15, 25);
  C_FIXED_ROWS     = 1;
  C_CHECK_WIDTH    = 34;   // işaret sütunu (96 dpi)
  C_CHECK_SIZE     = 16;   // işaret kutusu (96 dpi)
  C_TEXT_PAD       = 6;
  C_BASE_PPI       = 96;
''',
    'extra_decl': '''    procedure FetchData; override;
    procedure LoadData; override;
    procedure CollectData; override;
  public
    destructor Destroy; override;
''',
    'extra_impl': '''
// Rehber kaydının kategorisi (C_GROUP_...).
function GroupOf(AOwnerType: Integer; const ATitle: string): Integer;
var
  LIndex: Integer;
begin
  Result := C_GROUP_DIRECTORY;
  case AOwnerType of
    C_OWNER_COMPANY:
      Result := C_GROUP_COMPANIES;
    C_OWNER_HOTEL:
      Result := C_GROUP_HOTELS;
    C_OWNER_OPERATOR:
      Result := C_GROUP_OPERATORS;
    C_OWNER_USER:
      Result := C_GROUP_USERS;
    C_OWNER_PERSON:
      begin
        // Türü tanınmayan kişi (yeni bir kişi türü) "Directory" altında kalır.
        for LIndex := C_GROUP_TOUR_GUIDE to C_GROUP_DRIVER do
        begin
          if SameText(Trim(ATitle), C_GROUP_TEXTS[LIndex]) then
            Result := LIndex;
        end;
      end;
  end;
end;

destructor TfrmListEdit.Destroy;
begin
  FMembers.Free;
  inherited;
end;

// Kayıtla birlikte (arka planda) rehberin listesi de okunur. Okunamazsa (ör. rehber yetkisi yok) form yine
// açılır; Members sayfası yalnızca mevcut üyeleri gösterir.
procedure TfrmListEdit.FetchData;
var
  LFilter: TJSONObject;
begin
  inherited;
  FContactsJson := '';
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair(C_FIELD_LANGUAGE, TLocalizer.Language);
    try
      FContactsJson := TAppContext.Client.EntityList(C_ENTITY_CONTACTS, LFilter.ToJSON);
    except
      on E: Exception do
        TClientLog.Error(C_LOG_CONTACTS + E.Message);
    end;
  finally
    LFilter.Free;
  end;
end;

// Rehber listesini ({"items":[{...}, ...]}) aday dizilerine açar. Adı boş kayıtta (kartın genel iletişimi)
// ad sütununa kurumun adı yazılır.
procedure TfrmListEdit.ReadCandidates;
var
  LCells: TArray<string>;
  LCount: Integer;
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LRoot: TJSONValue;
begin
  FCandidateIDs    := nil;
  FCandidateGroups := nil;
  FCandidateCells  := nil;
  FCandidateSearch := nil;
  LRoot := TJSONObject.ParseJSONValue(FContactsJson);
  try
    LItems := nil;
    if LRoot is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LRoot), C_FIELD_ITEMS);
    if LItems is TJSONArray then
    begin
      SetLength(FCandidateIDs, TJSONArray(LItems).Count);
      SetLength(FCandidateGroups, TJSONArray(LItems).Count);
      SetLength(FCandidateCells, TJSONArray(LItems).Count);
      SetLength(FCandidateSearch, TJSONArray(LItems).Count);
      LCount := 0;
      for LIndex := 0 to TJSONArray(LItems).Count - 1 do
      begin
        if TJSONArray(LItems).Items[LIndex] is TJSONObject then
        begin
          LItem  := TJSONObject(TJSONArray(LItems).Items[LIndex]);
          LCells := [Trim(TJsonHelper.Str(LItem, C_FIELD_CONTACT_NAME)),
            Trim(TJsonHelper.Str(LItem, C_FIELD_OWNER_NAME)), Trim(TJsonHelper.Str(LItem, C_FIELD_TITLE)),
            Trim(TJsonHelper.Str(LItem, C_FIELD_EMAIL))];
          if LCells[0] = '' then
            LCells[0] := LCells[1];
          FCandidateIDs[LCount]    := TJsonHelper.Int(LItem, C_FIELD_CONTACT_ID);
          FCandidateGroups[LCount] := GroupOf(TJsonHelper.Int(LItem, C_FIELD_OWNER_TYPE), LCells[2]);
          FCandidateCells[LCount]  := LCells;
          FCandidateSearch[LCount] := AnsiLowerCase(string.Join(C_SEARCH_SEPARATOR, LCells));
          Inc(LCount);
        end;
      end;
      SetLength(FCandidateIDs, LCount);
      SetLength(FCandidateGroups, LCount);
      SetLength(FCandidateCells, LCount);
      SetLength(FCandidateSearch, LCount);
    end;
  finally
    LRoot.Free;
  end;
  FContactsJson := '';
end;

// Kayıttaki üyeleri okur: [{"ContactID": n, "Name": "..."}, ...] (sunucudan) ya da [n, ...] (kaydedilmiş hali).
procedure TfrmListEdit.ReadMembers(const AJson: string);
var
  LID: Integer;
  LIndex: Integer;
  LName: string;
  LRoot: TJSONValue;
  LValue: TJSONValue;
begin
  FMembers.Clear;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    if LRoot is TJSONArray then
    begin
      for LIndex := 0 to TJSONArray(LRoot).Count - 1 do
      begin
        LValue := TJSONArray(LRoot).Items[LIndex];
        LID    := 0;
        LName  := '';
        if LValue is TJSONObject then
        begin
          LID   := TJsonHelper.Int(TJSONObject(LValue), C_FIELD_CONTACT_ID);
          LName := Trim(TJsonHelper.Str(TJSONObject(LValue), C_FIELD_NAME));
        end
        else if LValue is TJSONNumber then
          LID := TJSONNumber(LValue).AsInt;
        if LID > 0 then
        begin
          if LName = '' then
            LName := Format(C_UNKNOWN_FORMAT, [LID]);
          FMembers.AddOrSetValue(LID, LName);
        end;
      end;
    end;
  finally
    LRoot.Free;
  end;
end;

// Üyelerin numaraları, JSON dizisi ([1001, 1002]); sunucudaki @MembersJson.
function TfrmListEdit.MembersToJson: string;
var
  LArray: TJSONArray;
  LID: Integer;
begin
  LArray := TJSONArray.Create;
  try
    for LID in FMembers.Keys do
      LArray.Add(LID);
    Result := LArray.ToJSON;
  finally
    LArray.Free;
  end;
end;

// Kategori kutusunun öğeleri (bir kez; kullanıcının dilinde). Sıra C_GROUP_... sabitleridir.
procedure TfrmListEdit.FillCategories;
var
  LIndex: Integer;
begin
  if cmbCategory.Items.Count > 0 then
    Exit;
  for LIndex := Low(C_GROUP_TEXTS) to High(C_GROUP_TEXTS) do
    cmbCategory.Items.Add(TLocalizer.Caption(C_GROUP_CAPTIONS[LIndex], C_GROUP_TEXTS[LIndex]));
  cmbCategory.ItemIndex := C_GROUP_ALL;
end;

// Tablonun satırlarını yeniden kurar: seçili kategoriye ve arama metnine uyan kayıtlardan önce üyeler,
// ardından - "Selected" işaretli değilse - diğerleri. Adaylarda olmayan üyeler (rehberden silinmiş ya da
// rehber okunamadı) yalnızca "All" kategorisinde, adlarıyla gösterilir.
procedure TfrmListEdit.FillMembers;
var
  LCount: Integer;
  LGroup: Integer;
  LIndex: Integer;
  LNeedle: string;
  LPair: TPair<Integer, string>;
  LPass: Integer;
  LSeen: TDictionary<Integer, Boolean>;
begin
  LNeedle := AnsiLowerCase(Trim(boxSearch.Text));
  LGroup  := Max(cmbCategory.ItemIndex, C_GROUP_ALL);
  LCount  := 0;
  SetLength(FRowIDs, Length(FCandidateIDs) + FMembers.Count);
  SetLength(FRowCandidates, Length(FRowIDs));
  SetLength(FRowNames, Length(FRowIDs));
  LSeen := TDictionary<Integer, Boolean>.Create;
  try
    // 1. geçiş: üye olan adaylar; 2. geçiş: üye olmayan adaylar.
    for LPass := 1 to 2 do
    begin
      for LIndex := 0 to High(FCandidateIDs) do
      begin
        if (LPass = 1) and FMembers.ContainsKey(FCandidateIDs[LIndex]) then
          LSeen.AddOrSetValue(FCandidateIDs[LIndex], True);
        if ((LPass = 1) = FMembers.ContainsKey(FCandidateIDs[LIndex])) and
          ((LPass = 1) or not cbxSelectedOnly.Checked) and
          ((LGroup = C_GROUP_ALL) or (FCandidateGroups[LIndex] = LGroup)) and
          ((LNeedle = '') or (Pos(LNeedle, FCandidateSearch[LIndex]) > 0)) then
        begin
          FRowIDs[LCount]        := FCandidateIDs[LIndex];
          FRowCandidates[LCount] := LIndex;
          FRowNames[LCount]      := '';
          Inc(LCount);
        end;
      end;
      // Adaylarda olmayan üyeler, üye adayların ardından.
      if (LPass = 1) and (LGroup = C_GROUP_ALL) then
      begin
        for LPair in FMembers do
        begin
          if not LSeen.ContainsKey(LPair.Key) and
            ((LNeedle = '') or (Pos(LNeedle, AnsiLowerCase(LPair.Value)) > 0)) then
          begin
            FRowIDs[LCount]        := LPair.Key;
            FRowCandidates[LCount] := -1;
            FRowNames[LCount]      := LPair.Value;
            Inc(LCount);
          end;
        end;
      end;
    end;
  finally
    LSeen.Free;
  end;
  SetLength(FRowIDs, LCount);
  SetLength(FRowCandidates, LCount);
  SetLength(FRowNames, LCount);
  SizeColumns;
  grdMembers.RowCount := Max(C_FIXED_ROWS + 1, LCount + C_FIXED_ROWS);
  grdMembers.Row      := C_FIXED_ROWS;
  grdMembers.Invalidate;
end;

// Satırın hücresi (ARow: FRowIDs sırası; ACol: C_COL_NAME ..). Adaylarda olmayan üyede yalnızca ad vardır.
function TfrmListEdit.RowCell(ARow: Integer; ACol: Integer): string;
begin
  Result := '';
  if (ARow < 0) or (ARow > High(FRowIDs)) then
    Exit;
  if FRowCandidates[ARow] >= 0 then
    Result := FCandidateCells[FRowCandidates[ARow]][ACol - C_COL_NAME]
  else if ACol = C_COL_NAME then
    Result := FRowNames[ARow];
end;

// Sütun genişlikleri: işaret sütunu sabit, kalanı C_COLUMN_PERCENTS oranlarıyla paylaşılır.
procedure TfrmListEdit.SizeColumns;
var
  LCol: Integer;
  LRest: Integer;
begin
  grdMembers.ColCount := C_COL_COUNT;
  grdMembers.ColWidths[C_COL_CHECK] := MulDiv(C_CHECK_WIDTH, CurrentPPI, C_BASE_PPI);
  LRest := grdMembers.ClientWidth - GetSystemMetrics(SM_CXVSCROLL) - grdMembers.ColWidths[C_COL_CHECK];
  for LCol := C_COL_NAME to C_COL_COUNT - 1 do
    grdMembers.ColWidths[LCol] := Max(grdMembers.DefaultColWidth, MulDiv(LRest, C_COLUMN_PERCENTS[LCol], 100));
end;

// Satırın işaretini değiştirir: üye eklenir ya da çıkarılır; form değişmiş sayılır. Satır yerinde kalır
// (sıralama bir sonraki süzmede yenilenir).
procedure TfrmListEdit.ToggleRow(AGridRow: Integer);
var
  LName: string;
  LRow: Integer;
begin
  LRow := AGridRow - C_FIXED_ROWS;
  if (LRow < 0) or (LRow > High(FRowIDs)) then
    Exit;
  if FMembers.ContainsKey(FRowIDs[LRow]) then
    FMembers.Remove(FRowIDs[LRow])
  else
  begin
    LName := RowCell(LRow, C_COL_NAME);
    if LName = '' then
      LName := Format(C_UNKNOWN_FORMAT, [FRowIDs[LRow]]);
    FMembers.AddOrSetValue(FRowIDs[LRow], LName);
  end;
  grdMembers.Invalidate;
  ControlChanged(grdMembers);
end;

procedure TfrmListEdit.GridDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
var
  LBox: TRect;
  LFlags: Cardinal;
  LRow: Integer;
  LSize: Integer;
  LText: string;
  LTextRect: TRect;
begin
  LRow := ARow - C_FIXED_ROWS;
  grdMembers.Canvas.Brush.Style := bsSolid;
  if ARow < C_FIXED_ROWS then
    grdMembers.Canvas.Brush.Color := C_NAV_COLOR_PANE
  else if gdSelected in AState then
    grdMembers.Canvas.Brush.Color := C_NAV_COLOR_SELECTED
  else
    grdMembers.Canvas.Brush.Color := C_NAV_COLOR_CARD;
  grdMembers.Canvas.FillRect(ARect);
  // DefaultDrawing kapalıyken tuval tablonun yazı tipini kendiliğinden almaz.
  grdMembers.Canvas.Font.Assign(grdMembers.Font);
  grdMembers.Canvas.Font.Color := C_NAV_COLOR_TEXT;
  LText := '';
  if ACol = C_COL_CHECK then
  begin
    if (LRow >= 0) and (LRow <= High(FRowIDs)) then
    begin
      LSize := MulDiv(C_CHECK_SIZE, CurrentPPI, C_BASE_PPI);
      LBox  := Rect(0, 0, LSize, LSize);
      LBox.Offset(ARect.Left + (ARect.Width - LSize) div 2, ARect.Top + (ARect.Height - LSize) div 2);
      LFlags := DFCS_BUTTONCHECK or DFCS_FLAT;
      if FMembers.ContainsKey(FRowIDs[LRow]) then
        LFlags := LFlags or DFCS_CHECKED;
      DrawFrameControl(grdMembers.Canvas.Handle, LBox, DFC_BUTTON, LFlags);
    end;
  end
  else if ACol < C_COL_COUNT then
  begin
    if ARow < C_FIXED_ROWS then
      LText := TLocalizer.Caption(C_COLUMN_CAPTIONS[ACol], C_COLUMN_TEXTS[ACol])
    else
      LText := RowCell(LRow, ACol);
  end;
  if LText <> '' then
  begin
    LTextRect := ARect;
    LTextRect.Inflate(-MulDiv(C_TEXT_PAD, CurrentPPI, C_BASE_PPI), 0);
    grdMembers.Canvas.Brush.Style := bsClear;
    DrawText(grdMembers.Canvas.Handle, PChar(LText), Length(LText), LTextRect,
      DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
  end;
end;

// İşaret sütununa tıklama satırın işaretini değiştirir.
procedure TfrmListEdit.GridMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  LCol: LongInt;
  LRow: LongInt;
begin
  grdMembers.MouseToCell(X, Y, LCol, LRow);
  if (Button = mbLeft) and (LCol = C_COL_CHECK) then
    ToggleRow(LRow);
end;

// Diğer sütunlarda çift tıklama da işareti değiştirir (işaret sütununda tek tıklama yeterlidir).
procedure TfrmListEdit.GridDblClick(Sender: TObject);
var
  LCol: LongInt;
  LPoint: TPoint;
  LRow: LongInt;
begin
  LPoint := grdMembers.ScreenToClient(Mouse.CursorPos);
  grdMembers.MouseToCell(LPoint.X, LPoint.Y, LCol, LRow);
  if LCol > C_COL_CHECK then
    ToggleRow(LRow);
end;

// Boşluk tuşu seçili satırın işaretini değiştirir.
procedure TfrmListEdit.GridKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_SPACE then
  begin
    Key := 0;
    ToggleRow(grdMembers.Row);
  end;
end;

// Kategori, arama metni ya da "Selected" kutusu değişti: tablo yeniden kurulur (kayıt değişmiş sayılmaz).
procedure TfrmListEdit.FilterChanged(Sender: TObject);
begin
  FillMembers;
end;

// Members sayfası kayıttaki MembersJson ile (gizli edtMembersJson kutusu) doldurulur. Kategori, arama ve
// "Selected" kutuları taban formun bağladığı değişiklik takibinden çıkarılır: yalnızca tabloyu süzerler.
procedure TfrmListEdit.LoadData;
begin
  inherited;
  if FMembers = nil then
    FMembers := TDictionary<Integer, string>.Create;
  ReadCandidates;
  ReadMembers(edtMembersJson.Text);
  FillCategories;
  cmbCategory.OnChange    := FilterChanged;
  boxSearch.OnChange      := FilterChanged;
  cbxSelectedOnly.OnClick := FilterChanged;
  grdMembers.OnDrawCell   := GridDrawCell;
  grdMembers.OnMouseUp    := GridMouseUp;
  grdMembers.OnDblClick   := GridDblClick;
  grdMembers.OnKeyDown    := GridKeyDown;
  FillMembers;
end;

// Kaydetmeden önce üyelerin numaraları gizli kutuya yazılır; kayıtla birlikte gider.
procedure TfrmListEdit.CollectData;
begin
  edtMembersJson.Text := MembersToJson;
  inherited;
end;
''',
    'tabs': [
        {'name': 'General', 'caption': 'General', 'cap': 10396,
         'rows': [
             [('hid', 'MembersJson', '', 0, {})],
             [(E, 'ListName', 'Name', 18229, {'span': 4, 'maxlen': 160})],
             [(T, 'Notes', 'Notes', 11035, {'span': 4, 'rows': 2, 'maxlen': 1024})],
             [(L, 'IconID', 'Icon', 10835, {'tag': 0})],
         ],
         'checks': [
             [('IsPrivate', 'Private', 10818, False), ('Status', 'Status', 10306, True)],
         ]},
        {'name': 'Members', 'caption': 'Members', 'cap': 23702,
         'rows': [
             [('cmb', 'Category', 'Category', 10910, {'span': 2}),
              ('box', 'Search', 'Search', 19060, {'span': 2})],
             [('grd', 'Members', 'Members', 23702, {'span': 4, 'rows': 7, 'cols': 5})],
         ],
         'checks': [
             [('cbxSelectedOnly', 'Selected', 11791, False)],
         ]},
    ],
}
