# -*- coding: utf-8 -*-
# [operation].[Persons] giriş formu: operasyon personeli (tur rehberi, otel rehberi, transferman, sürücü).
# Etiket numaraları [system].[Captions] kayıtlarıdır (05.12.2026'da tablodan metinle bulundu; Truva ID 23720, Items
# 23721 ve "Languages and operators" sekmesi 23722 Sql\038_operation_persons_captions.sql ile eklendi).
# Sekmeli form: General / Languages and operators.
# Ekran (View) menü öğesidir (1 Guides, 2 Transferists, 3 Drivers); kaydın türü TypeID'dir (OperationPersons seti)
# ve sonradan değişmez (sunucu 422): tür alanı yalnızca yeni kayıtta ve Guides ekranında açıktır.
# Tablonun bütün kolonları formda durur (gösterilmeyenler dahil): yordam gönderilmeyen alanı varsayılanla yazar.
E, S, D, L = 'edt', 'spn', 'dtp', 'lkp'
B = {'max': 255}
SPEC = {
    'unit': 'fPersonEdit', 'form': 'frmPersonEdit', 'cls': 'TfrmPersonEdit',
    'entity': 'persons', 'caption': 'Person', 'dir': 'Source/Forms/Operation',
    'doc': '[operation].[Persons] giriş formu: rehber / transferman / sürücü kartı.',
    'iuses': ['Vcl.CheckLst', 'uEntityLookups'],
    'extra_uses': '''
uses
  System.Generics.Collections,
  System.JSON,
  uAppContext,
  uClientLog;
''',
    'private': '''  strict private
    procedure ApplyPersonRules;
''',
    'extra_decl': '''    procedure FetchData; override;
    procedure LoadData; override;
    function ValidateData(out AMessage: string): Boolean; override;
    procedure CollectData; override;
    procedure ApplyNewDefaults; override;
    function RecordType: Integer; override;
    procedure LookupSelected(const AField: string; const ARow: TEntityLookupRow); override;
''',
    'extra_const': '''  C_FIELD_TYPE_ID = 'TypeID';
  // Menü ekranları (View; sunucuda [operation].[PersonViews]) ve kişi türleri (OperationPersons seti)
  C_VIEW_GUIDES       = 1;
  C_VIEW_TRANSFERISTS = 2;
  C_VIEW_DRIVERS      = 3;
  C_TYPE_TOUR_GUIDE   = 10345;
  C_TYPE_HOTEL_GUIDE  = 10346;
  C_TYPE_TRANSFERIST  = 10347;
  C_TYPE_DRIVER       = 10348;
  // Languages and operators sayfası: [Details] kolonundaki JSON. Yapı (eski sistemle aynı): Languages = rehberin
  // konuştuğu dillerin KODLARI (Geographics 1118), Operators = çalıştığı operatörlerin KODLARI
  // ([common].[Operators]), Details ve Other = serbest metin. Diğer anahtarlar korunur.
  C_DETAIL_LANGUAGES   = 'Languages';
  C_DETAIL_OPERATORS   = 'Operators';
  C_DETAIL_TEXT        = 'Details';
  C_DETAIL_OTHER       = 'Other';
  C_CODE_SEPARATOR     = ' - ';   // listede satır: "KOD - Ad"
  C_ENTITY_GEOGRAPHICS = 'geographics';
  C_TYPE_LANGUAGES     = 1118;
  // Rehberin dil listesinde yalnızca operasyonel diller (Geographics 1118, Level = 1; Ünal 05.12.2026).
  C_FIELD_LEVEL        = 'Level';
  C_LEVEL_OPERATIONAL  = 1;
  C_ENTITY_OPERATORS   = 'operators';
  // [Details] varchar(2000)
  C_MAX_DETAILS        = 2000;
  C_TEXT_DETAILS_TOO_LONG = 'The language and operator selections are too long to save.';
  C_LOG_CODE_LISTS     = 'Language / operator lists could not be loaded: ';
  C_EMPTY_JSON         = '{}';   // kolonun tablodaki varsayılanı
''',
    'extra_impl': '''
// Kod listelerinin kaynağı: tablonun bütün kayıtları (TEntityLookups önbelleği).
function CodeLookup(const AEntity: string; AType: Integer): TEntityLookup;
begin
  Result              := Default(TEntityLookup);
  Result.TargetEntity := AEntity;
  Result.TargetType   := AType;
end;

// Dil listesinin kaynağı: yalnızca operasyonel diller.
function LanguageLookup: TEntityLookup;
begin
  Result             := CodeLookup(C_ENTITY_GEOGRAPHICS, C_TYPE_LANGUAGES);
  Result.FilterField := C_FIELD_LEVEL;
  Result.FilterValue := C_LEVEL_OPERATIONAL;
end;

// Listeyi "KOD - Ad" satırlarıyla doldurur (bir kez; liste önbellekte değilse boş kalır). Kodu olmayan ve pasif
// kayıtlar alınmaz.
procedure FillCodeList(AList: TCheckListBox; const ALookup: TEntityLookup);
var
  LRow: TEntityLookupRow;
  LRows: TArray<TEntityLookupRow>;
begin
  if (AList.Items.Count > 0) or not TEntityLookups.TryRows(ALookup, LRows) then
    Exit;
  AList.Sorted := True;
  AList.Items.BeginUpdate;
  try
    for LRow in LRows do
    begin
      if (LRow.Code <> '') and not LRow.Passive then
        AList.Items.Add(LRow.Code + C_CODE_SEPARATOR + LRow.Name);
    end;
  finally
    AList.Items.EndUpdate;
  end;
end;

// Liste satırının kodu ("KOD - Ad" -> "KOD").
function ItemCode(const AText: string): string;
var
  LPos: Integer;
begin
  LPos := Pos(C_CODE_SEPARATOR, AText);
  if LPos > 0 then
    Result := Copy(AText, 1, LPos - 1)
  else
    Result := AText;
end;

// JSON dizisindeki kodları listede işaretler. Listede olmayan kod (silinmiş kayıt ya da liste okunamadı)
// yalnızca koduyla satır olarak eklenir: kayıtta kaybolmasın.
procedure CheckCodes(AList: TCheckListBox; AArray: TJSONValue);
var
  LCode: string;
  LFound: Boolean;
  LIndex: Integer;
  LItem: Integer;
begin
  for LItem := 0 to AList.Items.Count - 1 do
    AList.Checked[LItem] := False;
  if AArray is TJSONArray then
  begin
    for LIndex := 0 to TJSONArray(AArray).Count - 1 do
    begin
      LCode  := Trim(TJSONArray(AArray).Items[LIndex].Value);
      LFound := False;
      for LItem := 0 to AList.Items.Count - 1 do
      begin
        if ItemCode(AList.Items[LItem]) = LCode then
        begin
          AList.Checked[LItem] := True;
          LFound := True;
        end;
      end;
      if not LFound and (LCode <> '') then
        AList.Checked[AList.Items.Add(LCode)] := True;
    end;
  end;
end;

// Listede işaretli satırların kodları (JSON dizisi; çağıran sahiplenir).
function CheckedCodes(AList: TCheckListBox): TJSONArray;
var
  LItem: Integer;
begin
  Result := TJSONArray.Create;
  for LItem := 0 to AList.Items.Count - 1 do
  begin
    if AList.Checked[LItem] then
      Result.Add(ItemCode(AList.Items[LItem]));
  end;
end;

// Details JSON'ını Languages and operators sayfasındaki alanlara yazar (boş / geçersiz metinde hepsi boş).
procedure DetailsToControls(AForm: TfrmPersonEdit; const AJson: string);
var
  LRoot: TJSONValue;
  LValue: TJSONValue;
begin
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    AForm.memDetailsText.Text  := '';
    AForm.memDetailsOther.Text := '';
    if LRoot is TJSONObject then
    begin
      LValue := TJSONObject(LRoot).GetValue(C_DETAIL_TEXT);
      if LValue is TJSONString then
        AForm.memDetailsText.Text := AdjustLineBreaks(LValue.Value);
      LValue := TJSONObject(LRoot).GetValue(C_DETAIL_OTHER);
      if LValue is TJSONString then
        AForm.memDetailsOther.Text := AdjustLineBreaks(LValue.Value);
      CheckCodes(AForm.clbLanguages, TJSONObject(LRoot).GetValue(C_DETAIL_LANGUAGES));
      CheckCodes(AForm.clbOperators, TJSONObject(LRoot).GetValue(C_DETAIL_OPERATORS));
    end
    else
    begin
      CheckCodes(AForm.clbLanguages, nil);
      CheckCodes(AForm.clbOperators, nil);
    end;
  finally
    LRoot.Free;
  end;
end;

// Sayfadaki değerlerle güncellenmiş Details JSON'ı. AJson içindeki diğer anahtarlar korunur.
function ControlsToDetails(AForm: TfrmPersonEdit; const AJson: string): string;
var
  LObject: TJSONObject;
  LPair: TJSONPair;
  LRoot: TJSONValue;
begin
  LRoot := TJSONObject.ParseJSONValue(AJson);
  if LRoot is TJSONObject then
    LObject := TJSONObject(LRoot)
  else
  begin
    LRoot.Free;
    LObject := TJSONObject.Create;
  end;
  try
    LPair := LObject.RemovePair(C_DETAIL_TEXT);
    LPair.Free;
    LObject.AddPair(C_DETAIL_TEXT, Trim(AForm.memDetailsText.Text));
    LPair := LObject.RemovePair(C_DETAIL_OTHER);
    LPair.Free;
    LObject.AddPair(C_DETAIL_OTHER, Trim(AForm.memDetailsOther.Text));
    LPair := LObject.RemovePair(C_DETAIL_LANGUAGES);
    LPair.Free;
    LObject.AddPair(C_DETAIL_LANGUAGES, CheckedCodes(AForm.clbLanguages));
    LPair := LObject.RemovePair(C_DETAIL_OPERATORS);
    LPair.Free;
    LObject.AddPair(C_DETAIL_OPERATORS, CheckedCodes(AForm.clbOperators));
    Result := LObject.ToJSON;
  finally
    LObject.Free;
  end;
end;

// Türe ve ekrana göre alanları açar / kapatır (05.12.2026):
//   - Tür (TypeID) yalnızca yeni kayıtta değiştirilebilir (sunucu da 422 ile reddeder) ve yalnızca Guides
//     ekranında (iki rehber türü) ya da ekransız açılışta açıktır; Transferists ve Drivers'ta türü ekran verir.
//   - Languages and operators sayfası yalnızca rehberlerde (Tour Guide, Hotel Guide) görünür.
procedure TfrmPersonEdit.ApplyPersonRules;
var
  LType: Integer;
  LView: Integer;
begin
  LType := Integer(lkpTypeID.Tag);
  LView := inherited RecordType;
  lkpTypeID.Enabled    := (Mode = emNew) and ((LView <= 0) or (LView = C_VIEW_GUIDES));
  tabScope.TabVisible  := (LType = C_TYPE_TOUR_GUIDE) or (LType = C_TYPE_HOTEL_GUIDE);
end;

// Kayıtla birlikte (arka planda) dil ve operatör listeleri de okunur (önbellekteyse sunucuya gidilmez).
procedure TfrmPersonEdit.FetchData;
begin
  inherited;
  try
    TEntityLookups.Ensure(TAppContext.Client, LanguageLookup);
    TEntityLookups.Ensure(TAppContext.Client, CodeLookup(C_ENTITY_OPERATORS, 0));
  except
    on E: Exception do
      TClientLog.Error(C_LOG_CODE_LISTS + E.Message);
  end;
end;

// Languages and operators sayfası kayıttaki Details JSON'ıyla (gizli edtDetails kutusu) doldurulur.
procedure TfrmPersonEdit.LoadData;
begin
  inherited;
  FillCodeList(clbLanguages, LanguageLookup);
  FillCodeList(clbOperators, CodeLookup(C_ENTITY_OPERATORS, 0));
  DetailsToControls(Self, edtDetails.Text);
  // İşaret değişikliği formu değişmiş sayar (OnClickCheck taban formun otomatik bağladığı olaylardan değildir).
  clbLanguages.OnClickCheck := ControlChanged;
  clbOperators.OnClickCheck := ControlChanged;
  ApplyPersonRules;
end;

// Seçimler kolona sığmıyorsa kayıt yapılmaz.
function TfrmPersonEdit.ValidateData(out AMessage: string): Boolean;
begin
  Result := inherited ValidateData(AMessage);
  if Result and tabScope.TabVisible and (Length(ControlsToDetails(Self, edtDetails.Text)) > C_MAX_DETAILS) then
  begin
    AMessage := C_TEXT_DETAILS_TOO_LONG;
    Result   := False;
  end;
end;

// Details JSON'ı yalnızca sayfası görünen türde (rehberler) yeniden yazılır; diğerlerinde olduğu gibi kalır.
procedure TfrmPersonEdit.CollectData;
begin
  if tabScope.TabVisible then
    edtDetails.Text := ControlsToDetails(Self, edtDetails.Text)
  else if Trim(edtDetails.Text) = '' then
    edtDetails.Text := C_EMPTY_JSON;
  inherited;
end;

// Yeni kayıt, açıldığı ekranın türüyle başlar. Guides ekranında seçim kutusunda tür seçiliyse o (liste ekranı
// TypeID olarak gönderir), değilse Tour Guide. inherited RecordType ekranı (View) verir.
procedure TfrmPersonEdit.ApplyNewDefaults;
begin
  inherited;
  if lkpTypeID.Tag <= 0 then
  begin
    case inherited RecordType of
      C_VIEW_GUIDES:
        lkpTypeID.Tag := C_TYPE_TOUR_GUIDE;
      C_VIEW_TRANSFERISTS:
        lkpTypeID.Tag := C_TYPE_TRANSFERIST;
      C_VIEW_DRIVERS:
        lkpTypeID.Tag := C_TYPE_DRIVER;
    end;
  end;
end;

// Bu tabloda kaydın türü TypeID'dir (ekran değil): arama bağlantıları ona göre seçilir.
function TfrmPersonEdit.RecordType: Integer;
begin
  Result := Integer(lkpTypeID.Tag);
end;

// Tür değişince (yeni kayıtta) Languages and operators sayfasının görünürlüğü yeniden belirlenir.
procedure TfrmPersonEdit.LookupSelected(const AField: string; const ARow: TEntityLookupRow);
begin
  inherited;
  if SameText(AField, C_FIELD_TYPE_ID) then
  begin
    ApplyPersonRules;
    RefreshLookups;
  end;
end;
''',
    'tabs': [
        {'name': 'General', 'caption': 'General', 'cap': 10396,
         'rows': [
             [(E, 'Name', 'Name', 10587, {'span': 2, 'maxlen': 80}),
              (L, 'TypeID', 'Type', 10783, {}),
              (L, 'IconID', 'Icon', 10835, {'tag': 1722})],
             [(L, 'CompanyID', 'Company', 10766, {'span': 2}),
              (E, 'Codes', 'Short code', 10578, {'maxlen': 80}),
              (E, 'UserCode', 'User name', 10711, {'maxlen': 80})],
             [(E, 'Phone', 'Phone', 10661, {'maxlen': 20}),
              (E, 'EMail', 'E-Mail', 10660, {'span': 2, 'maxlen': 80}),
              (L, 'GenderID', 'Gender', 10595, {})],
             [(L, 'LanguageID', 'Language', 10671, {}),
              (L, 'NationalityID', 'Nationality', 19731, {}),
              (L, 'ProfileID', 'Profile', 10730, {}),
              (D, 'BirthDate', 'Birthdate', 10596, {})],
             [(D, 'DateFrom', 'Date from', 10747, {}),
              (D, 'DateTo', 'Date to', 10748, {}),
              (S, 'Category', 'Category', 10910, dict(B, value=1)),
              (S, 'Level', 'Level', 10782, dict(B, value=1))],
             [(S, 'TruvaID', 'Truva ID', 23720, {}),
              (S, 'ReferenceID', 'Reference', 10906, {}),
              (E, 'Items', 'Items', 23721, {'maxlen': 12}),
              ('hid', 'Details', '', 0, {})],
             [('txt', 'Notes', 'Notes', 11035, {'span': 4, 'rows': 2, 'maxlen': 400})],
         ],
         'checks': [
             [('Status', 'Status', 10306, True)],
         ]},
        {'name': 'Scope', 'caption': 'Languages and operators', 'cap': 23722,
         'rows': [
             [('clb', 'Languages', 'Languages', 10542, {'span': 2, 'rows': 5}),
              ('clb', 'Operators', 'Operators', 15378, {'span': 2, 'rows': 5})],
             [('mem', 'DetailsText', 'Details', 10182, {'span': 2, 'rows': 2, 'maxlen': 1000}),
              ('mem', 'DetailsOther', 'Other', 21948, {'span': 2, 'rows': 2, 'maxlen': 1000})],
         ]},
    ],
}
