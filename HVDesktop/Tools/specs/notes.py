# -*- coding: utf-8 -*-
# [workspace].[Notes] giriş formu: not, vardiya devir notu ve mesaj şablonu (My Notes, Handover Notes, Message
# Templates). Etiket numaraları [system].[Captions] kayıtlarıdır (04.12.2026'da tablodan metinle bulundu).
# Pinned 23701 kullanıcıdan, tabloda doğrulandı.
# View kaydın ekranıdır (1 My Notes, 2 Handover Notes, 3 Message Templates = tablodaki Category): liste
# ekranından açılan formda kilitlidir. Metin (Body) kayda bağlı çok satırlı kutudur (txtBody).
E, S, D, L, T = 'edt', 'spn', 'dtp', 'lkp', 'txt'
SPEC = {
    'unit': 'fNoteEdit', 'form': 'frmNoteEdit', 'cls': 'TfrmNoteEdit',
    'entity': 'notes', 'caption': 'Note', 'dir': 'Source/Forms/Workspace',
    'doc': '[workspace].[Notes] giriş formu: not / vardiya devir notu / mesaj şablonu.',
    'extra_const': '''  C_VIEW_MY_NOTES = 1;   // kişisel notlar ekranı
  C_VIEW_HANDOVER = 2;   // vardiya devir notları ekranı
''',
    'extra_decl': '''    procedure ApplyNewDefaults; override;
''',
    'extra_impl': '''
// Yeni kayıt, açıldığı ekrana göre başlar: My Notes ekranından açılan not kişiseldir; devir notunun günü
// bugündür (vardiya günü).
procedure TfrmNoteEdit.ApplyNewDefaults;
var
  LView: Integer;
begin
  inherited;
  LView := Round(spnView.Value);
  chkIsPrivate.Checked := LView = C_VIEW_MY_NOTES;
  if LView = C_VIEW_HANDOVER then
  begin
    dtpNoteDate.Date    := Date;
    dtpNoteDate.Checked := True;
  end;
end;
''',
    'rows': [
        [(E, 'Title', 'Title', 18045, {'span': 4, 'maxlen': 200})],
        [(T, 'Body', 'Note', 17801, {'span': 4, 'rows': 4})],
        [(D, 'NoteDate', 'Date', 10741, {}),
         (L, 'DepartmentID', 'Department', 11972, {}),
         (S, 'View', 'Type', 10783, {'max': 3, 'value': 1}),
         (L, 'IconID', 'Icon', 10835, {'tag': 0})],
    ],
    'checks': [
        [('IsPinned', 'Pinned', 23701, False), ('IsPrivate', 'Private', 10818, False),
         ('Status', 'Status', 10306, True)],
    ],
}
