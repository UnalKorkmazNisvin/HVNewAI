# -*- coding: utf-8 -*-
# [common].[Company] giriş formu. Etiket numaraları [system].[Captions] kayıtlarıdır (0 = henüz kayıt seçilmedi).
# Sekmeli form: General / Communication Details. İletişim detaylarıyla aynı bilgiyi taşıyan kolonlar (PostalAddress,
# TaxNo, TaxOffice, EInvEmail, Email, Phone, Fax, Www) ayrı alan olarak yoktur: iletişim detayları sayfasından
# girilir, kolonları sunucu JSON'dan yazar. JSON gizli edtCommons kutusunda taşınır.
E, S, N, D, L = 'edt', 'spn', 'num', 'dtp', 'lkp'
SPEC = {
    'unit': 'fCompanyEdit', 'form': 'frmCompanyEdit', 'cls': 'TfrmCompanyEdit',
    'entity': 'company', 'caption': 'Company', 'dir': 'Source/Forms/Common',
    'doc': '[common].[Company] giriş formu: şirket / cari kartı.',
    'uses': ['uLabelSets'],
    'load_extra': """  // Şirket rolü (CategoryID) kullanıcı tarafından seçilmez: kaydın türünden (Category) gelir; alan kilitlidir.
  lkpCategoryID.Enabled := False;
""",
    'extra_decl': """    procedure ApplyNewDefaults; override;
""",
    'extra_const': """  C_SET_COMPANY_ROLES = 'CompanyRoles';
""",
    'extra_impl': """
// Yeni kayıtta rol, CompanyRoles setinde sırası (caption'ın Order değeri) kaydın türüne eşit olan öğedir:
// 5 Transfer Company, 6 Flight Company, 7 Excursion Company. Eşleşen öğe yoksa rol boş kalır.
procedure TfrmCompanyEdit.ApplyNewDefaults;
var
  LItem: TLabelItem;
begin
  inherited;
  lkpCategoryID.Tag := 0;
  for LItem in TLabelSets.Items(C_SET_COMPANY_ROLES) do
  begin
    if LItem.Order = Round(spnCategory.Value) then
      lkpCategoryID.Tag := LItem.CaptionID;
  end;
end;
""",
    'tabs': [
        {'name': 'General', 'caption': 'General', 'cap': 10396,
         'rows': [
             [('hid', 'Commons', '', 0, {})],
             [(E, 'CompanyName', 'Company name', 10647, {'span': 2, 'maxlen': 80}),
              (E, 'OfficialName', 'Official name', 10649, {'span': 2, 'maxlen': 120})],
             [(E, 'CompanyCode', 'Code', 10615, {'maxlen': 10}),
              (L, 'CategoryID', 'Company role', 12208, {}),
              (L, 'MainID', 'Main company', 10590, {}),
              (L, 'CountryID', 'Country', 10664, {})],
             [(E, 'DeliveryAddress', 'Delivery address', 17164, {'span': 2, 'maxlen': 300}),
              (S, 'EInvoice', 'E-Invoice', 22987, {'max': 255, 'value': 1}),
              (L, 'IconID', 'Icon ID', 10835, {'tag': 1136})],
             [(L, 'PaymentMethod', 'Payment method', 12209, {}),
              (L, 'PaymentDayType', 'Payment day type', 13921, {}),
              (S, 'PaymentDay', 'Payment day', 10778, {'max': 32767}),
              (S, 'PaymentCurrency', 'Payment currency', 17324, {'max': 32767})],
             [(N, 'CreditLimit', 'Credit limit', 12635, {}),
              (D, 'OpenedDate', 'Opened date', 12665, {}),
              (D, 'ClosedDate', 'Closing date', 19017, {}),
              (S, 'Points', 'Points', 19140, {'max': 255})],
             [(S, 'ReferenceID', 'Reference ID', 10906, {}),
              (S, 'NextID', 'Next company', 16819, {}),
              (S, 'PreviousID', 'Previous company', 17724, {}),
              (S, 'TruvaID', 'Truva ID', 22038, {})],
             [(E, 'GroupCode', 'Group code', 10857, {'maxlen': 20}),
              (E, 'AlterCode', 'Alternative code', 19806, {'maxlen': 20}),
              (S, 'Category', 'Category', 10910, {'max': 255, 'value': 1}),
              (S, 'Level', 'Level', 10782, {'max': 255, 'value': 1})],
             [(E, 'Comments', 'Comments', 12537, {'span': 4, 'maxlen': 4000})],
         ],
         'checks': [
             [('Status', 'Status', 10306, True), ('IsCompany', 'Company', 11870, False),
              ('IsAccounting', 'Accounting', 17392, False), ('IsOperational', 'Operational', 15205, False)],
             [('IsPermitable', 'Permitable', 11205, False), ('IsBlacklist', 'Black list', 11983, False),
              ('IsDefault', 'Is default', 10652, False), ('IsSpecial', 'Is special', 15240, False)],
         ]},
        {'name': 'Contact', 'caption': 'Communication Details', 'cap': 18553, 'contact': True},
    ],
}
