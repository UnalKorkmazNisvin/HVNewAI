# -*- coding: utf-8 -*-
# [common].[Hotels]: otel ve otel grubu kartları (Category 1 = otel, 2 = otel grubu). Varsayılanlar tablodaki
# kolon varsayılanlarıdır. Tekillik tür (Category) içindedir.
V, Z, J = "''", '0', "N'{}'"
SPEC = {
    'table': 'Hotels', 'entity': 'Hotels', 'key': 'HotelID', 'seq': 'HotelID',
    'name': 'HotelName', 'hint': 'HotelHint', 'code': 'HotelCode',
    'title': 'otel ve otel grubu kartları', 'file': '015_common_hotels.sql', 'scope': 'Category',
    'cols': [
        ('HotelCode', 'varchar(20)', V), ('Commons', 'nvarchar(4000)', J), ('Details', 'nvarchar(4000)', J),
        ('Factsheet', 'nvarchar(4000)', J), ('CategoryID', 'int', Z), ('ClassID', 'int', Z),
        ('SubRegionID', 'int', Z), ('InvoicingID', 'int', Z), ('PaymentID', 'int', Z), ('PricingID', 'int', Z),
        ('DurationID', 'int', Z), ('ChildrenID', 'int', Z), ('GroupID', 'int', Z), ('BranchID', 'int', Z),
        ('LocationID', 'int', Z), ('Order', 'smallint', Z), ('GiataCode', 'varchar(10)', V),
        ('AlterCode', 'varchar(120)', V), ('TaxCode', 'varchar(20)', V), ('TaxName', 'varchar(80)', V),
        ('AcctCode', 'varchar(20)', V), ('EInvoice', 'varchar(2)', V), ('EInvMail', 'varchar(80)', V),
        ('TruvaID', 'int', Z), ('ReferenceID', 'int', Z), ('RateMin', 'numeric(15, 2)', Z),
        ('RateMax', 'numeric(15, 2)', Z), ('StayMin', 'smallint', Z), ('StayMax', 'smallint', Z),
        ('Points', 'numeric(5, 2)', Z), ('TotalRooms', 'smallint', Z), ('TotalFloors', 'smallint', Z),
        ('TotalBlocks', 'smallint', Z), ('DistanceToCity', 'smallint', Z), ('MinutesToCity', 'smallint', Z),
        ('DistanceToAirport', 'smallint', Z), ('MinutesToAirport', 'smallint', Z),
        ('DateFrom', 'date', "'19000101'"), ('DateTo', 'date', "'19000101'"),
        ('DateRenovated', 'date', "'19000101'"), ('Category', 'tinyint', '1'), ('Level', 'tinyint', '1'),
        ('Status', 'tinyint', '1'), ('IsCommon', 'tinyint', Z), ('IsDefault', 'tinyint', Z),
        ('IsSpecial', 'tinyint', Z), ('IconID', 'int', Z)],
    'list': ['HotelID', 'HotelCode', 'CategoryID', 'ClassID', 'SubRegionID', 'GroupID', 'BranchID', 'GiataCode',
             'Order', 'TotalRooms', 'Category', 'Level', 'Status', 'IconID'],
    'filters': ['Category', 'ClassID', 'SubRegionID'],
    'contacts': 2,
    'mirror': [('TaxCode', 'taxno', 20), ('TaxName', 'taxoffice', 80), ('EInvMail', 'email.eInvoice', 80)],
}
