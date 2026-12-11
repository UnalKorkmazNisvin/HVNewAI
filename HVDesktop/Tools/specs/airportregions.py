# -*- coding: utf-8 -*-
# [operation].[AirportRegions] giriş formu: havalimanından bölgeye ayar (06.12.2026).
# Tek ekran (12260 Airport Region Settings). Havalimanı + bölge yeni kayıtta seçilir, sonra değişmez (sunucu 422).
# Şehri sunucu bölgenin üst kaydından, havalimanı kodunu (Airport) havalimanından yazar.
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from _common import *
CLS = 'TfrmAirportRegionEdit'
SPEC = {
    'unit': 'fAirportRegionEdit', 'form': 'frmAirportRegionEdit', 'cls': CLS,
    'entity': 'airportregions', 'caption': 'Airport region setting', 'dir': 'Source/Forms/Operation',
    'doc': '[operation].[AirportRegions] giriş formu: havalimanından bölgeye süre, mesafe, sıra ve zon.',
    'rows': [
        [(L, 'AirportID', 'Airport', 10540, {'span': 2}),
         (L, 'RegionID', 'Region', 10538, {'span': 2})],
        [(L, 'CityID', 'City', 11074, {}),
         (S, 'ZoneID', 'Zone ID', 0, {}),
         (S, 'Zone', 'Zone', 23274, {'max': 32767}),
         (S, 'Option', 'Option', 12069, {'max': 32767})],
        TIME_ROW, KM_ROW, AMOUNT_ROW,
        [('hid', 'Details', '', 0, {})],
        NOTES_ROW,
    ],
    'checks': CHECKS,
}
SPEC.update(rules(CLS, 'ApplyAirportRegionRules',
    '// Havalimanı ve bölge yalnızca yeni kayıtta seçilir (sunucu 422); şehri sunucu bölgeden yazar.',
    [('lkpAirportID', 'LIsNew'), ('lkpRegionID', 'LIsNew'), ('lkpCityID', 'False')]))
