# -*- coding: utf-8 -*-
# [operation].[Parameters] giriş formu: operasyon ayarları (06.12.2026).
# Tek ekran (10226 Operational Settings), tür yoktur. Kayıt havalimanı + transfer şirketi çiftidir (şirket boşsa
# havalimanının genel ayarı). Süreler dakika olarak girilir (0 - 1439); sunucu *Time kolonlarını dakikadan yazar.
# [Details] eski ekranın ek ayarlarıdır (JSON); formda gizli durur, olduğu gibi gidip gelir.
# Bağlantılar (uEntityLookups): AirportID -> Geographics 1116 (Level 1), CompanyID -> Company 5.
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from _common import *
M = {'max': 1439}
C = {'max': 32767}
SPEC = {
    'unit': 'fParameterEdit', 'form': 'frmParameterEdit', 'cls': 'TfrmParameterEdit',
    'entity': 'parameters', 'caption': 'Operational settings', 'dir': 'Source/Forms/Operation',
    'doc': '[operation].[Parameters] giriş formu: havalimanı / transfer şirketi bazında operasyon ayarları.',
    'rows': [
        [(L, 'AirportID', 'Airport', 10540, {'span': 2}),
         (L, 'CompanyID', 'Transfer Company', 10392, {'span': 2})],
        [(S, 'MeetMinuteArrival', 'Meeting min. (arrival)', 0, M),
         (S, 'MeetMinuteDeparture', 'Meeting min. (departure)', 0, M),
         (S, 'DayChangeMinuteArrival', 'Day change min. (arrival)', 0, M),
         (S, 'DayChangeMinuteDeparture', 'Day change min. (departure)', 0, M)],
        [(S, 'FlightMinuteArrival', 'Flight min. (arrival)', 0, M),
         (S, 'FlightMinuteDeparture', 'Flight min. (departure)', 0, M),
         (S, 'HotelMinuteArrival', 'Hotel min. (arrival)', 0, M),
         (S, 'HotelMinuteDeparture', 'Hotel min. (departure)', 0, M)],
        [(S, 'HotelCountArrival', 'Hotel count (arrival)', 0, C),
         (S, 'HotelCountDeparture', 'Hotel count (departure)', 0, C),
         (S, 'FlightCountArrival', 'Flight count (arrival)', 0, C),
         (S, 'FlightCountDeparture', 'Flight count (departure)', 0, C)],
        [(S, 'Category', 'Category', 10910, dict(B, value=1)),
         (S, 'Level', 'Level', 10782, dict(B, value=1)),
         ('hid', 'Details', '', 0, {})],
        [('txt', 'Notes', 'Notes', 11035, {'span': 4, 'rows': 2, 'maxlen': 320})],
    ],
    'checks': CHECKS,
}
