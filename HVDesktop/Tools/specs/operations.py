# -*- coding: utf-8 -*-
# [operation].[Operations] giriş formu: operasyon sözlüğü (araç ve uçak marka / model / tip, yakıt tipi; 06.12.2026).
# Etiket numaraları [system].[Captions] kayıtlarıdır (06.12.2026'da tablodan metinle bulundu; "Max pax" için kayıt
# yok, 0). Ad ve ipucu çok dillidir (edtNameEN ... -> "Languages Details" sayfası TfrmBaseEdit'ten).
# Tür (Types) form kaydının Lines değeridir ve menü ekranından gelir (spnTypes alt tanımda kapalıdır; değişirse sunucu 422):
#   1611 Aircraft Brands, 1612 Aircraft Models, 1631 Vehicle Brands, 1632 Vehicle Models, 1633 Vehicle Types,
#   1634 Vehicle Fuel Types. Alanlar türe göre açılır (ApplyOperationRules):
#   - ReferenceID (üst kayıt): modellerde marka, araç tiplerinde model; diğer türlerde gizli.
#   - OptionsID (kullanım, VehicleUsage seti): yalnızca araç tiplerinde. Category'yi sunucu kullanımdan yazar.
#   - Lines / Order: araç model ve tiplerinde en az / en çok kişi, diğerlerinde sıra numarası.
# [Group] formda yoktur: sunucu türün form grubunu yazar.
E, S, D, L = 'edt', 'spn', 'dtp', 'lkp'
B = {'max': 255}
SPEC = {
    'unit': 'fOperationEdit', 'form': 'frmOperationEdit', 'cls': 'TfrmOperationEdit',
    'entity': 'operations', 'caption': 'Operation definition', 'dir': 'Source/Forms/Operation',
    'doc': '[operation].[Operations] giriş formu: araç / uçak marka, model, tip ve yakıt tipi.',
    'extra_uses': '''
uses
  uLocalizer;
''',
    'private': '''  strict private
    procedure ApplyOperationRules;
''',
    'extra_decl': '''    procedure LoadData; override;
''',
    'extra_const': '''  // Sözlük türleri (Types = form kaydının Lines değeri; sunucuda [operation].[OperationTypes])
  C_TYPE_AIRCRAFT_MODELS = 1612;
  C_TYPE_VEHICLE_MODELS  = 1632;
  C_TYPE_VEHICLE_TYPES   = 1633;
  // Etiketler
  C_CAP_BRAND    = 12245;   // Brand / Marka
  C_CAP_MODEL    = 12358;   // Model
  C_CAP_MIN_PAX  = 12056;   // Minimum Pax / Minimum Kişi
  C_CAP_LINES    = 12179;   // Lines
  C_CAP_ORDER    = 12239;   // Order / Sıra
  C_TEXT_MAX_PAX = 'Max pax';   // caption kaydı yok
''',
    'extra_impl': '''
// Türe göre alanları açar / kapatır ve etiketleri yazar (06.12.2026):
//   - Üst kayıt (ReferenceID) modellerde markadır, araç tiplerinde modeldir; diğer türlerde gizlidir.
//   - Kullanım (OptionsID) yalnızca araç tiplerindedir.
//   - Araç model ve tiplerinde Lines / Order en az / en çok kişi sayısıdır; diğerlerinde sıra numarasıdır.
procedure TfrmOperationEdit.ApplyOperationRules;
var
  LHasParent: Boolean;
  LPaxRange: Boolean;
  LType: Integer;
begin
  LType      := RecordType;
  LHasParent := (LType = C_TYPE_AIRCRAFT_MODELS) or (LType = C_TYPE_VEHICLE_MODELS) or
    (LType = C_TYPE_VEHICLE_TYPES);
  LPaxRange  := (LType = C_TYPE_VEHICLE_MODELS) or (LType = C_TYPE_VEHICLE_TYPES);
  lkpReferenceID.Visible      := LHasParent;
  lblFieldReferenceID.Visible := LHasParent;
  if LType = C_TYPE_VEHICLE_TYPES then
    lblFieldReferenceID.Caption := TLocalizer.Caption(C_CAP_MODEL, 'Model')
  else
    lblFieldReferenceID.Caption := TLocalizer.Caption(C_CAP_BRAND, 'Brand');
  lkpOptionsID.Visible      := LType = C_TYPE_VEHICLE_TYPES;
  lblFieldOptionsID.Visible := lkpOptionsID.Visible;
  if LPaxRange then
  begin
    lblFieldLines.Caption := TLocalizer.Caption(C_CAP_MIN_PAX, 'Min pax');
    lblFieldOrder.Caption := C_TEXT_MAX_PAX;
  end
  else
  begin
    lblFieldLines.Caption := TLocalizer.Caption(C_CAP_LINES, 'Lines');
    lblFieldOrder.Caption := TLocalizer.Caption(C_CAP_ORDER, 'Order');
  end;
end;

procedure TfrmOperationEdit.LoadData;
begin
  inherited;
  ApplyOperationRules;
end;
''',
    'rows': [
        [(E, 'NameEN', 'Name (English)', 11865, {'span': 2, 'maxlen': 240}),
         (E, 'NameTR', 'Name (Turkish)', 11866, {'span': 2, 'maxlen': 240})],
        [(E, 'HintEN', 'Hint (English)', 11145, {'span': 2, 'maxlen': 400}),
         (E, 'HintTR', 'Hint (Turkish)', 11146, {'span': 2, 'maxlen': 400})],
        [(E, 'NameUser', 'Name (user language)', 15192, {'span': 2, 'maxlen': 240}),
         (E, 'HintUser', 'Hint (user language)', 15725, {'span': 2, 'maxlen': 400})],
        [(E, 'Code', 'Code', 10615, {'maxlen': 10}),
         (S, 'Types', 'Type', 10783, {'max': 32767}),
         (L, 'ReferenceID', 'Brand', 12245, {}),
         (L, 'OptionsID', 'Usage', 11352, {})],
        [(S, 'Lines', 'Lines', 12179, {'max': 32767}),
         (S, 'Order', 'Order', 12239, {'max': 32767}),
         (E, 'GroupCode', 'Group code', 10857, {'maxlen': 20}),
         (E, 'AlterCode', 'Alter code', 19806, {'maxlen': 20})],
        [(D, 'DateFrom', 'Date from', 10747, {}),
         (D, 'DateTo', 'Date to', 10748, {}),
         (S, 'Category', 'Category', 10910, dict(B, value=1)),
         (S, 'Level', 'Level', 10782, dict(B, value=1))],
        [(S, 'TruvaID', 'Truva ID', 23720, {}),
         (L, 'IconID', 'Icon', 10835, {'tag': 188}),
         ('hid', 'Details', '', 0, {})],
        [('txt', 'Notes', 'Notes', 11035, {'span': 4, 'rows': 2, 'maxlen': 240})],
    ],
    'checks': [
        [('Status', 'Status', 10306, True)],
    ],
}
