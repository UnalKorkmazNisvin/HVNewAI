# -*- coding: utf-8 -*-
# [system].[ScreenPages] giriş formu: form numarası -> açılacak ekran (tablo + kayıt türü) (Ö3, Sql\073; 14.12.2026).
# Yazma yalnızca tam yetkili profile açıktır (sunucu 403). Form numarası System > Forms kayıtlarından seçilir
# (ScreenLookups: screenpages.FormID -> system 1013).
E, S, L = 'edt', 'spn', 'lkp'
SPEC = {
    'unit': 'fScreenPageEdit', 'form': 'frmScreenPageEdit', 'cls': 'TfrmScreenPageEdit',
    'entity': 'screenpages', 'caption': 'Screen Page', 'dir': 'Source/Forms/System',
    'doc': '[system].[ScreenPages] giriş formu: form numarası -> ekran (tablo + kayıt türü).',
    'rows': [
        [(L, 'FormID', 'Form', 12540, {'span': 2}),
         (E, 'Entity', 'Entity', 17364, {'maxlen': 50}),
         (S, 'RecordType', 'Record type', 16988, {})],
    ],
    'checks': [],
}
