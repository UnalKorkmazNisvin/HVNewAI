# -*- coding: utf-8 -*-
# [common].[Operators]: tur operatörü kartları. Varsayılanlar tablodaki kolon varsayılanlarıdır.
T, V, Z = "N''", "''", '0'
SPEC = {
    'table': 'Operators', 'entity': 'Operators', 'key': 'OperatorID', 'seq': 'OperatorID',
    'name': 'OperatorName', 'hint': 'OperatorHint', 'code': 'OperatorCode',
    'title': 'tur operatörü kartları', 'file': '014_common_operators.sql', 'scope': None,
    'cols': [
        ('OperatorCode', 'nvarchar(14)', T), ('Commons', 'nvarchar(4000)', "N'{}'"),
        ('Details', 'varchar(4000)', "'{}'"), ('CategoryID', 'int', Z), ('CountryID', 'int', Z),
        ('MarketID', 'int', Z), ('InvoicingID', 'int', Z), ('PaymentID', 'int', Z), ('GroupID', 'int', Z),
        ('OperationID', 'int', Z), ('AccountingID', 'int', Z), ('LocationID', 'int', Z),
        ('MainOperatorID', 'int', Z), ('Order', 'smallint', Z), ('GiataCode', 'varchar(20)', V),
        ('AlterCode', 'varchar(20)', V), ('GroupCode', 'nvarchar(20)', T), ('TaxCode', 'varchar(20)', V),
        ('TaxName', 'varchar(80)', V), ('AcctCode', 'varchar(20)', V), ('EInvoice', 'tinyint', Z),
        ('EInvMail', 'varchar(80)', V), ('TruvaID', 'int', Z), ('ReferenceID', 'int', Z),
        ('RateMin', 'numeric(15, 2)', Z), ('RateMax', 'numeric(15, 2)', Z), ('StayMin', 'smallint', Z),
        ('StayMax', 'smallint', Z), ('DateFrom', 'date', "'19000101'"), ('DateTo', 'date', "'19000101'"),
        ('Category', 'tinyint', '1'), ('Level', 'tinyint', '1'), ('Status', 'tinyint', '1'),
        ('IsCommon', 'tinyint', Z), ('IsUnderMain', 'tinyint', Z), ('IsVisibleToWeb', 'tinyint', Z),
        ('IsContracting', 'tinyint', '1'), ('IsPermitable', 'tinyint', '1'), ('IsBuyingtoMain', 'tinyint', Z),
        ('IsSellingtoMain', 'tinyint', Z), ('IsOperational', 'tinyint', Z), ('IsIntegrated', 'tinyint', Z),
        ('IsDefault', 'tinyint', Z), ('IsSpecial', 'tinyint', Z), ('IconID', 'int', Z)],
    'list': ['OperatorID', 'OperatorCode', 'CategoryID', 'CountryID', 'MarketID', 'MainOperatorID', 'GiataCode',
             'GroupCode', 'Order', 'Category', 'Level', 'Status', 'IconID'],
    'filters': ['CategoryID', 'CountryID'],
    'contacts': 3,
    'mirror': [('TaxCode', 'taxno', 20), ('TaxName', 'taxoffice', 80), ('EInvMail', 'email.eInvoice', 80)],
}
