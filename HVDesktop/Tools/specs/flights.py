# -*- coding: utf-8 -*-
# [operation].[Flights] giriş formu: uçuş kodu (06.12.2026).
# Etiket numaraları [system].[Captions] kayıtlarıdır (06.12.2026'da tablodan metinle bulundu); kaydı olmayanlar 0.
# Tür (Types) menü ekranından gelir: 1614 Flight Codes (11254); spnTypes kapalıdır (sunucu 422).
# Bağlantılar (uEntityLookups): TakeOffID / LandingID / TransferID -> Geographics 1116 (havalimanı), CarrierID ->
# Company 6 (havayolu), AircraftID -> Operations 1612 (uçak modeli), ConnectionID / ReturnID -> Flights 1614.
# Sunucu: havalimanı kodlarını (PortFrom / PortTo / PortTransfer) seçilen havalimanından, ad boşsa adı koddan ve
# rotadan yazar ('XQ 0125  ( TXL - 10:30 - AYT - 13:45 )'). Saatler 'SS:DD'.
E, S, D, L = 'edt', 'spn', 'dtp', 'lkp'
B = {'max': 255}
SPEC = {
    'unit': 'fFlightEdit', 'form': 'frmFlightEdit', 'cls': 'TfrmFlightEdit',
    'entity': 'flights', 'caption': 'Flight', 'dir': 'Source/Forms/Operation',
    'doc': '[operation].[Flights] giriş formu: uçuş kodu, rota ve saatler.',
    'rows': [
        [(E, 'Code', 'Flight Code', 12254, {'maxlen': 12}),
         (E, 'Name', 'Name', 10587, {'span': 2, 'maxlen': 60}),
         (S, 'Types', 'Type', 10783, {'max': 32767})],
        [(L, 'CarrierID', 'Carrier Company', 10552, {'span': 2}),
         (L, 'AircraftID', 'Aircraft', 12252, {'span': 2})],
        [(L, 'TakeOffID', 'Origin Airport', 15842, {'span': 2}),
         (E, 'TakeOff', 'Takeoff', 12255, {'maxlen': 5}),
         (E, 'PortFrom', 'From', 0, {'maxlen': 4})],
        [(L, 'LandingID', 'Destination Airport', 15845, {'span': 2}),
         (E, 'Landing', 'Landing', 12256, {'maxlen': 5}),
         (E, 'PortTo', 'To', 0, {'maxlen': 4})],
        [(L, 'TransferID', 'Transfer Airport', 15929, {'span': 2}),
         (E, 'TransferLanding', 'Transfer landing', 0, {'maxlen': 5}),
         (E, 'TransferTakeOff', 'Transfer takeoff', 0, {'maxlen': 5})],
        [(L, 'ConnectionID', 'Connection', 0, {'span': 2}),
         (L, 'ReturnID', 'Return flight', 0, {'span': 2})],
        [(S, 'Seats', 'Seats', 12241, {'max': 32767}),
         (S, 'SeatsMax', 'Max seats', 0, {'max': 32767}),
         (S, 'Count', 'Count', 11958, {'max': 32767}),
         (S, 'Order', 'Order', 12239, {'max': 32767})],
        [(D, 'DateFrom', 'Date from', 10747, {}),
         (D, 'DateTo', 'Date to', 10748, {}),
         (S, 'Category', 'Category', 10910, dict(B, value=1)),
         (S, 'Level', 'Level', 10782, dict(B, value=1))],
        [(E, 'Connection', 'Connection code', 0, {'maxlen': 12}),
         (E, 'AlterCode', 'Alter code', 19806, {'maxlen': 20}),
         (E, 'IATACode', 'IATA code', 0, {'maxlen': 20}),
         (L, 'IconID', 'Icon', 10835, {'tag': 188})],
        [(S, 'TruvaID', 'Truva ID', 23720, {}),
         (S, 'ReferenceID', 'Reference', 10906, {}),
         (S, 'OptionsID', 'Options', 12069, {}),
         ('hid', 'PortTransfer', '', 0, {}),
         ('hid', 'Details', '', 0, {})],
        [('txt', 'Notes', 'Notes', 11035, {'span': 4, 'rows': 2, 'maxlen': 120})],
    ],
    'checks': [
        [('Status', 'Status', 10306, True)],
    ],
}
