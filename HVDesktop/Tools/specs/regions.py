# -*- coding: utf-8 -*-
# [operation].[Regions] giriş formu: bölge kombinasyonu (şehir içinde bölgeden bölgeye transfer süresi; 06.12.2026).
# Etiket numaraları [system].[Captions] kayıtlarıdır (06.12.2026'da tablodan metinle bulundu). Kaydı olmayanlar 0'dır.
# Tek ekran (12248 Region Combinations), tür yoktur. Şehir + çıkış + varış kombinasyonu yeni kayıtta seçilir, sonra
# değişmez (sunucu 422). Süre 'SS:DD' yazılır, dakika sunucuda hesaplanır (süre boşsa dakikadan yazılır).
# Bağlantılar (uEntityLookups): CityID -> Geographics 1113, RegionID / RegionToID -> Geographics 1114 (Level 1).
# Yeni kombinasyon eklenince sunucu şehirdeki eksik kombinasyonları sıfır süreyle ekler.
E, S, D, L, N = 'edt', 'spn', 'dtp', 'lkp', 'num'
B = {'max': 255}
SPEC = {
    'unit': 'fRegionEdit', 'form': 'frmRegionEdit', 'cls': 'TfrmRegionEdit',
    'entity': 'regions', 'caption': 'Region combination', 'dir': 'Source/Forms/Operation',
    'doc': '[operation].[Regions] giriş formu: bölgeden bölgeye transfer süresi, mesafe ve sıra.',
    'private': '''  strict private
    procedure ApplyRegionRules;
''',
    'extra_decl': '''    procedure LoadData; override;
''',
    'extra_impl': '''
// Kombinasyon (şehir, çıkış ve varış bölgesi) yalnızca yeni kayıtta seçilir; kayıtlı kombinasyonda değiştirilemez
// (sunucu 422). Başka bir kombinasyon için yeni kayıt açılır.
procedure TfrmRegionEdit.ApplyRegionRules;
var
  LIsNew: Boolean;
begin
  LIsNew                 := RecordID = 0;
  lkpCityID.Enabled      := LIsNew;
  lkpRegionID.Enabled    := LIsNew;
  lkpRegionToID.Enabled  := LIsNew;
end;

procedure TfrmRegionEdit.LoadData;
begin
  inherited;
  ApplyRegionRules;
end;
''',
    'rows': [
        [(L, 'CityID', 'City', 11074, {'span': 2}),
         (E, 'Codes', 'Code', 10615, {'maxlen': 14}),
         (S, 'Option', 'Option', 12069, {'max': 32767})],
        [(L, 'RegionID', 'Region From', 15880, {'span': 2}),
         (L, 'RegionToID', 'Region to', 15882, {'span': 2})],
        [(E, 'Time', 'Time', 16047, {'maxlen': 5, 'text': '00:00'}),
         (S, 'Minutes', 'Minutes', 0, {'max': 1439}),
         (E, 'ReturnTime', 'Return time', 0, {'maxlen': 5, 'text': '00:00'}),
         (S, 'ReturnMinutes', 'Return minutes', 0, {'max': 1439})],
        [(S, 'Kilometer', 'Kilometer', 11926, {'max': 32767}),
         (S, 'ReturnKilometer', 'Return kilometer', 0, {'max': 32767}),
         (S, 'Order', 'Transfer Order', 15964, {'max': 32767}),
         (S, 'ReturnOrder', 'Return Transfer Order', 15969, {'max': 32767})],
        [(N, 'Multiply', 'Multiply', 16413, {}),
         (N, 'Amount', 'Amount', 16317, {}),
         (S, 'Category', 'Category', 10910, dict(B, value=1)),
         (S, 'Level', 'Level', 10782, dict(B, value=1))],
        [('hid', 'Details', '', 0, {})],
        [('txt', 'Notes', 'Notes', 11035, {'span': 4, 'rows': 2, 'maxlen': 180})],
    ],
    'checks': [
        [('Status', 'Status', 10306, True)],
    ],
}
