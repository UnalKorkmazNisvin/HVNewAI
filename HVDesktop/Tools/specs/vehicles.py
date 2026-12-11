# -*- coding: utf-8 -*-
# [operation].[Vehicles] giriş formu: araç kartı (06.12.2026).
# Etiket numaraları [system].[Captions] kayıtlarıdır (eski araç formunun etiketleri, Group 3550; 06.12.2026'da
# tablodan metinle bulundu). Kaydı olmayanlar (Max pax, Number tag, Inspected, RFID, Net ID) 0'dır, metin gösterilir.
# Sekmeli form: General / Details. Tek ekran (11249), tür yoktur.
# Bağlantılar (uEntityLookups): TypeID / ModelID / BrandID / FuelID -> Operations 1633 / 1632 / 1631 / 1634,
# ProviderID -> Company 5 (transfer şirketi), DriverID -> Persons 3 (Drivers), OperationID -> VehicleOperation seti.
# Sunucu: model boşsa tipin modelini, marka boşsa modelin markasını, koltuk aralığı boşsa tipin kişi aralığını yazar.
# Tablonun bütün kolonları formda durur: yordam gönderilmeyen alanı varsayılanla yazar.
E, S, D, L, N = 'edt', 'spn', 'dtp', 'lkp', 'num'
B = {'max': 255}
SPEC = {
    'unit': 'fVehicleEdit', 'form': 'frmVehicleEdit', 'cls': 'TfrmVehicleEdit',
    'entity': 'vehicles', 'caption': 'Vehicle', 'dir': 'Source/Forms/Operation',
    'doc': '[operation].[Vehicles] giriş formu: araç kartı.',
    'tabs': [
        {'name': 'General', 'caption': 'General', 'cap': 10396,
         'rows': [
             [(E, 'Code', 'Vehicle No', 16079, {'maxlen': 10}),
              (E, 'Plate', 'Plate', 16084, {'maxlen': 16}),
              (E, 'Names', 'Name', 10587, {'span': 2, 'maxlen': 60})],
             [(L, 'TypeID', 'Vehicle Type', 16054, {}),
              (L, 'ModelID', 'Model', 12358, {}),
              (L, 'BrandID', 'Brand', 16080, {}),
              (L, 'FuelID', 'Fuel Type', 16051, {})],
             [(L, 'ProviderID', 'Transfer Company', 10392, {'span': 2}),
              (L, 'DriverID', 'Driver', 12359, {}),
              (L, 'OperationID', 'Operation Type', 16077, {})],
             [(S, 'Seats', 'Total Seats', 16071, {'max': 32767}),
              (S, 'SeatsMin', 'Minimum Pax', 12056, {'max': 32767}),
              (S, 'SeatsMax', 'Max pax', 0, {'max': 32767}),
              (E, 'Phone', 'Phone', 16065, {'maxlen': 20})],
             [(D, 'DateFrom', 'Date from', 10747, {}),
              (D, 'DateTo', 'Date to', 10748, {}),
              (S, 'Category', 'Category', 10910, dict(B, value=1)),
              (S, 'Level', 'Level', 10782, dict(B, value=1))],
             [(E, 'NumberTag', 'Number tag', 0, {'maxlen': 16}),
              (S, 'Order', 'Order', 12239, {'max': 32767}),
              (L, 'IconID', 'Icon', 10835, {'tag': 188}),
              ('hid', 'Details', '', 0, {})],
             [('txt', 'Notes', 'Notes', 11035, {'span': 4, 'rows': 2, 'maxlen': 240})],
         ],
         'checks': [
             [('Status', 'Status', 10306, True)],
         ]},
        {'name': 'Details', 'caption': 'Details', 'cap': 10182,
         'rows': [
             [(D, 'DateTraffic', 'Traffic Insurance', 16101, {}),
              (D, 'DateInsurance', 'Vehicle Insurance', 16102, {}),
              (D, 'DateInspection', 'Vehicle Check Date', 16103, {}),
              (S, 'Inspection', 'Check Duration', 16067, {'max': 32767})],
             [(S, 'Kilometer', 'Kilometer', 11926, {}),
              (S, 'KilometerFrom', 'Begin Kilometer', 16068, {}),
              (S, 'KilometerTo', 'End Kilometer', 16069, {}),
              (S, 'Inspected', 'Inspected', 0, {'max': 32767})],
             [(N, 'Consumption', 'Consumption', 18498, {}),
              (N, 'TankTotal', 'Fuel Limit', 16074, {}),
              (N, 'Total', 'Total', 12330, {}),
              (D, 'Date', 'Date', 10741, {})],
             [(E, 'RFID', 'RFID', 0, {'maxlen': 40}),
              (E, 'NetID', 'Net ID', 0, {'maxlen': 40}),
              (E, 'TagID', 'Tag ID', 23131, {'span': 2, 'maxlen': 80})],
             [(E, 'Barcode', 'Barcode', 23132, {'span': 4, 'maxlen': 480})],
             [(E, 'GroupCode', 'Group code', 10857, {'maxlen': 40}),
              (E, 'AlterCode', 'Alter code', 19806, {'maxlen': 20}),
              (S, 'TruvaID', 'Truva ID', 23720, {}),
              (S, 'ReferenceID', 'Reference', 10906, {})],
             [(S, 'OptionsID', 'Options', 12069, {}),
              (S, 'Group', 'Group', 10031, {'max': 32767}),
              (S, 'Lines', 'Lines', 12179, {'max': 32767})],
         ]},
    ],
}
