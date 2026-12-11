# -*- coding: utf-8 -*-
# [operation].[Defaults] giriş formu: operasyon varsayılanları (06.12.2026).
# Tek ekran (12293 Operation Defaults), tür yoktur. Havalimanı (ve isteğe bağlı transfer şirketi) için sıralı geliş /
# dönüş satırları: süre, kod ve durum. Saat 'SS:DD' yazılır, dakika sunucuda hesaplanır (saat boşsa dakikadan yazılır).
# Bağlantılar (uEntityLookups): AirportID -> Geographics 1116 (Level 1), CompanyID -> Company 5. ParamID düz numaradır.
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from _common import *
SPEC = {
    'unit': 'fDefaultEdit', 'form': 'frmDefaultEdit', 'cls': 'TfrmDefaultEdit',
    'entity': 'defaults', 'caption': 'Operation default', 'dir': 'Source/Forms/Operation',
    'doc': '[operation].[Defaults] giriş formu: havalimanı / transfer şirketi bazında geliş ve dönüş varsayılanları.',
    'rows': [
        [(L, 'AirportID', 'Airport', 10540, {'span': 2}),
         (L, 'CompanyID', 'Transfer Company', 10392, {'span': 2})],
        [(S, 'Order', 'Order', 12239, {'max': 32767}),
         (S, 'ParamID', 'Parameter', 0, {}),
         (S, 'Category', 'Category', 10910, dict(B, value=1)),
         (S, 'Level', 'Level', 10782, dict(B, value=1))],
        [(E, 'TimeArrival', 'Arrival time', 0, {'maxlen': 5, 'text': '00:00'}),
         (S, 'MinuteArrival', 'Arrival minutes', 0, {'max': 1439}),
         (E, 'CodeArrival', 'Arrival code', 0, {'maxlen': 5, 'text': 'A'}),
         (S, 'StatusArrival', 'Arrival status', 0, B)],
        [(E, 'TimeDeparture', 'Departure time', 0, {'maxlen': 5, 'text': '00:00'}),
         (S, 'MinuteDeparture', 'Departure minutes', 0, {'max': 1439}),
         (E, 'CodeDeparture', 'Departure code', 0, {'maxlen': 5, 'text': 'D'}),
         (S, 'StatusDeparture', 'Departure status', 0, B)],
        [('hid', 'Details', '', 0, {})],
        [('txt', 'Notes', 'Notes', 11035, {'span': 4, 'rows': 2, 'maxlen': 320})],
    ],
    'checks': CHECKS,
}
