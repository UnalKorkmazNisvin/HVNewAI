# -*- coding: utf-8 -*-
# [operation].[RouteRegions] giriş formu: güzergahın bölge satırı (06.12.2026).
# Tür: 101 güzergah (RouteID -> Geographics 1117; havalimanını sunucu güzergahın üst kaydından yazar), 103 havalimanından
# doğrudan (RouteID boş). Tür, havalimanı, güzergah ve bölge yeni kayıtta seçilir, sonra değişmez (sunucu 422).
# Şehir ve bölgeyi sunucu yazar (formda kapalı). Yeni kayıtta boş bırakılan süre, mesafe ve sıra Geographics'teki
# varsayılanlardan gelir.
# Yeni kayıtta sunucu bölgenin aktif alt bölgelerini ve oradaki otelleri güzergaha ekler; silmede onları da siler.
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from _common import *
CLS = 'TfrmRouteRegionEdit'
SPEC = {
    'unit': 'fRouteRegionEdit', 'form': 'frmRouteRegionEdit', 'cls': CLS,
    'entity': 'routeregions', 'caption': 'Route region setting', 'dir': 'Source/Forms/Operation',
    'doc': '[operation].[RouteRegions] giriş formu: güzergahın bölge satırı (süre, mesafe, sıra).',
    'rows': [
        [(S, 'Type', 'Type (101 route, 103 airport)', 0, {'max': 32767, 'value': 101}),
         (L, 'AirportID', 'Airport', 10540, {}),
         (L, 'RegionID', 'Region', 10538, {'span': 2})],
        [(L, 'RouteID', 'Route', 10541, {'span': 2}),
         (E, 'Airport', 'Airport Code', 10849, {'maxlen': 4})],
        [(L, 'CityID', 'City', 11074, {}),
         (S, 'Option', 'Option', 12069, {'max': 32767}),
         (S, 'ReferenceID', 'Reference', 10906, {})],
        TIME_ROW, KM_ROW, AMOUNT_ROW,
        [('hid', 'Details', '', 0, {})],
        NOTES_ROW,
    ],
    'checks': CHECKS,
}
SPEC.update(rules(CLS, 'ApplyRouteRules',
    '// Tür, havalimanı, güzergah ve bölge yalnızca yeni kayıtta seçilir (sunucu 422). Şehir, bölge ve havalimanı\n'
    '// kodunu sunucu yazar.',
    [('spnType', 'LIsNew'), ('lkpAirportID', 'LIsNew'), ('lkpRouteID', 'LIsNew'), ('lkpRegionID', 'LIsNew'), ('lkpCityID', 'False'), ('edtAirport', 'False')]))
