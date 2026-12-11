# -*- coding: utf-8 -*-
# [common].[Excursions]: tur ve diğer ürün kartları (CategoryID = ürün tipi, ProductTypes seti; varsayılan 10402
# Tours). Varsayılanlar tablodaki kolon varsayılanlarıdır. Tekillik ürün tipi (CategoryID) içindedir.
T, V, Z, TODAY = "N''", "''", '0', 'CAST(GETDATE() AS date)'
SPEC = {
    'table': 'Excursions', 'entity': 'Excursions', 'key': 'ExcursionID', 'seq': 'ExcursionID',
    'name': 'ExcursionName', 'hint': 'ExcursionHint', 'code': 'ExcursionCode',
    'title': 'tur ve diğer ürün kartları', 'file': '016_common_excursions.sql', 'scope': 'CategoryID', 'type_col': 'CategoryID',
    'cols': [
        ('ExcursionCode', 'nvarchar(10)', T), ('Commons', 'nvarchar(4000)', "N'{}'"),
        ('Details', 'varchar(4000)', "'{}'"), ('CategoryID', 'int', '10402'), ('ClassID', 'int', Z),
        ('RegionFromID', 'int', Z), ('RegionToID', 'int', Z), ('RegionID', 'int', Z), ('InvoicingID', 'int', Z),
        ('PaymentID', 'int', Z), ('GroupID', 'int', Z), ('BranchID', 'int', Z), ('ReferenceID', 'int', Z),
        ('TruvaID', 'int', Z), ('Order', 'smallint', Z), ('GiataCode', 'varchar(10)', V),
        ('AlterCode', 'varchar(20)', V), ('GroupCode', 'nvarchar(20)', T), ('RateMin', 'numeric(15, 2)', Z),
        ('RateMax', 'numeric(15, 2)', Z), ('StayMin', 'smallint', Z), ('StayMax', 'smallint', Z),
        ('TotalRooms', 'smallint', Z), ('TotalDays', 'smallint', Z), ('TotalHours', 'smallint', Z),
        ('TotalKilometer', 'smallint', Z), ('DateFrom', 'date', TODAY), ('DateTo', 'date', TODAY),
        ('DateResigned', 'date', TODAY), ('Category', 'tinyint', '1'), ('Level', 'tinyint', '1'),
        ('Status', 'tinyint', '1'), ('IsOperational', 'tinyint', Z), ('IsCommon', 'tinyint', Z),
        ('IsDefault', 'tinyint', Z), ('IsSpecial', 'tinyint', Z), ('IconID', 'int', Z)],
    'list': ['ExcursionID', 'ExcursionCode', 'CategoryID', 'ClassID', 'RegionFromID', 'RegionToID', 'RegionID',
             'InvoicingID', 'GroupID', 'Order', 'TotalDays', 'TotalHours', 'Category', 'Level', 'Status', 'IconID'],
    'filters': ['CategoryID', 'RegionID'],
    'mirror': [],
}
