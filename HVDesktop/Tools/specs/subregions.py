# -*- coding: utf-8 -*-
# [operation].[SubRegions] giriş formu: alt bölge kombinasyonu (alt bölgeden alt bölgeye süre; 06.12.2026).
# Kombinasyon (çıkış ve varış alt bölgesi, Geographics 1115) yeni kayıtta seçilir, sonra değişmez (sunucu 422).
# Şehir ve bölgeleri sunucu alt bölgelerin üst kayıtlarından yazar; formda kapalı durur.
# Yeni kombinasyon eklenince sunucu şehirdeki eksik alt bölge kombinasyonlarını sıfır süreyle ekler.
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from _common import *
CLS = 'TfrmSubRegionEdit'
SPEC = {
    'unit': 'fSubRegionEdit', 'form': 'frmSubRegionEdit', 'cls': CLS,
    'entity': 'subregions', 'caption': 'Sub region combination', 'dir': 'Source/Forms/Operation',
    'doc': '[operation].[SubRegions] giriş formu: alt bölgeden alt bölgeye transfer süresi, mesafe ve sıra.',
    'rows': [
        [(L, 'SubRegionFrom', 'Sub region from', 10539, {'span': 2}),
         (L, 'SubRegionTo', 'Sub region to', 0, {'span': 2})],
        [(L, 'RegionID', 'Region From', 15880, {}),
         (L, 'RegionToID', 'Region to', 15882, {}),
         (L, 'CityID', 'City', 11074, {}),
         (E, 'Codes', 'Code', 10615, {'maxlen': 14})],
        TIME_ROW, KM_ROW, AMOUNT_ROW,
        [(S, 'Option', 'Option', 12069, {'max': 32767}),
         ('hid', 'Details', '', 0, {})],
        NOTES_ROW,
    ],
    'checks': CHECKS,
}
SPEC.update(rules(CLS, 'ApplySubRegionRules',
    '// Kombinasyon (çıkış ve varış alt bölgesi) yalnızca yeni kayıtta seçilir (sunucu 422). Şehir ve bölgeleri sunucu\n'
    '// alt bölgelerden yazar.',
    [('lkpSubRegionFrom', 'LIsNew'), ('lkpSubRegionTo', 'LIsNew'), ('lkpRegionID', 'False'),
     ('lkpRegionToID', 'False'), ('lkpCityID', 'False')]))
