# -*- coding: utf-8 -*-
# [system].[ScreenLookups] giriş formu: giriş formlarındaki numara alanlarının arama bağlantısı (Ö3, Sql\073).
# Yazma yalnızca tam yetkili profile açıktır. RecordType 0: kaydın her türü; TargetEntity ya da LabelSets
# (virgülle ayrılmış seçim listeleri) zorunludur (sunucu 400). FormID (Sql\075): bağlantının sahibi olan form kaydı
# (başvuru içindir; System > Forms kayıtlarından seçilir).
E, S = 'edt', 'spn'
SPEC = {
    'unit': 'fScreenLookupEdit', 'form': 'frmScreenLookupEdit', 'cls': 'TfrmScreenLookupEdit',
    'entity': 'screenlookups', 'caption': 'Screen Lookup', 'dir': 'Source/Forms/System',
    'doc': '[system].[ScreenLookups] giriş formu: numara alanının seçileceği tablo / tür ya da seçim listeleri.',
    'rows': [
        [(E, 'Entity', 'Entity', 17364, {'maxlen': 50}),
         (E, 'Field', 'Field', 0, {'maxlen': 50}),
         (S, 'RecordType', 'Record type', 16988, {})],
        [(E, 'TargetEntity', 'Target entity', 0, {'maxlen': 50}),
         (S, 'TargetType', 'Target type', 0, {}),
         (E, 'FilterField', 'Filter field', 0, {'maxlen': 50}),
         (S, 'FilterValue', 'Filter value', 0, {})],
        [(E, 'LabelSets', 'Label sets', 0, {'span': 4, 'maxlen': 200})],
        [('lkp', 'FormID', 'Form', 12540, {'span': 2})],
    ],
    'checks': [],
}
