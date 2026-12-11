# -*- coding: utf-8 -*-
# [common].[Operators] giriş formu. Etiket numaraları [system].[Captions] kayıtlarıdır (0 = henüz kayıt seçilmedi).
# Sekmeli form: General / Details / Communication Details. Ad ve ipucu çok dillidir (edtNameEN ... -> alt şeritte
# "Languages Details"). İletişim detaylarıyla aynı bilgiyi taşıyan kolonlar (TaxCode, TaxName, EInvMail) ayrı alan
# olarak yoktur: iletişim detayları sayfasından girilir, kolonları sunucu JSON'dan yazar.
E, S, N, D, L = 'edt', 'spn', 'num', 'dtp', 'lkp'
SPEC = {
    'unit': 'fOperatorEdit', 'form': 'frmOperatorEdit', 'cls': 'TfrmOperatorEdit',
    'entity': 'operators', 'caption': 'Operator', 'dir': 'Source/Forms/Common',
    'doc': '[common].[Operators] giriş formu: tur operatörü kartı.',
    'tabs': [
        {'name': 'General', 'caption': 'General', 'cap': 10396,
         'rows': [
             [('hid', 'Commons', '', 0, {})],
             [(E, 'NameEN', 'Name (English)', 11865, {'span': 2, 'maxlen': 4000}),
              (E, 'NameTR', 'Name (Turkish)', 11866, {'span': 2, 'maxlen': 4000})],
             [(E, 'HintEN', 'Hint (English)', 11145, {'span': 2, 'maxlen': 4000}),
              (E, 'HintTR', 'Hint (Turkish)', 11146, {'span': 2, 'maxlen': 4000})],
             [(E, 'NameUser', 'Name (user language)', 15192, {'span': 2, 'maxlen': 4000}),
              (E, 'HintUser', 'Hint (user language)', 15725, {'span': 2, 'maxlen': 4000})],
             [(E, 'OperatorCode', 'Code', 10615, {'maxlen': 14}),
              (L, 'CategoryID', 'Operator type', 13213, {}),
              (L, 'CountryID', 'Country', 10664, {}),
              (L, 'MarketID', 'Market', 10549, {})],
             [(L, 'MainOperatorID', 'Main operator', 22037, {}),
              (L, 'InvoicingID', 'Invoicing', 12141, {}),
              (L, 'PaymentID', 'Payment', 12397, {}),
              (L, 'GroupID', 'Group', 10031, {})],
             [(L, 'OperationID', 'Operation', 0, {}),
              (L, 'AccountingID', 'Accounting', 10130, {}),
              (L, 'LocationID', 'Location', 0, {}),
              (S, 'Order', 'Order', 12239, {'max': 32767})],
             [(E, 'GiataCode', 'Giata code', 11977, {'maxlen': 20}),
              (E, 'AlterCode', 'Alter code', 19806, {'maxlen': 20}),
              (E, 'GroupCode', 'Group code', 10857, {'maxlen': 20}),
              (E, 'AcctCode', 'Account code', 10768, {'maxlen': 20})],
         ],
         'checks': [
             [('Status', 'Status', 10306, True), ('IsDefault', 'Is default', 10652, False),
              ('IsSpecial', 'Is special', 15240, False), ('IsCommon', 'Common', 10604, False)],
         ]},
        {'name': 'Details', 'caption': 'Details', 'cap': 10182,
         'rows': [
             [(N, 'RateMin', 'Min rate', 11182, {}),
              (N, 'RateMax', 'Max rate', 11183, {}),
              (S, 'StayMin', 'Min stay', 14207, {'max': 32767}),
              (S, 'StayMax', 'Max stay', 14424, {'max': 32767})],
             [(D, 'DateFrom', 'Date from', 10747, {}),
              (D, 'DateTo', 'Date to', 10748, {}),
              (S, 'EInvoice', 'E-Invoice', 22987, {'max': 255}),
              (S, 'TruvaID', 'Truva ID', 22038, {})],
             [(L, 'ReferenceID', 'Reference', 10906, {}),
              (S, 'Category', 'Category', 10910, {'max': 255, 'value': 1}),
              (S, 'Level', 'Level', 10782, {'max': 255, 'value': 1}),
              (L, 'IconID', 'Icon ID', 10835, {'tag': 1135})],
             [(E, 'Details', 'Details', 10182, {'span': 4, 'maxlen': 4000, 'text': '{}'})],
         ],
         'checks': [
             [('IsUnderMain', 'Under main', 11203, False), ('IsVisibleToWeb', 'Visible to web', 22047, False),
              ('IsContracting', 'Contracting', 11204, True), ('IsPermitable', 'Permitable', 11205, True)],
             [('IsBuyingtoMain', 'Buying to main', 0, False), ('IsSellingtoMain', 'Selling to main', 0, False),
              ('IsOperational', 'Operational', 15205, False), ('IsIntegrated', 'Integrated', 22046, False)],
         ]},
        {'name': 'Contact', 'caption': 'Communication Details', 'cap': 18553, 'contact': True},
    ],
}
