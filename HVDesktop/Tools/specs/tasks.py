# -*- coding: utf-8 -*-
# [workspace].[Tasks] giriş formu: iş, talep ve tekrarlayan iş şablonu (My Tasks, Team Tasks, Requests, Checklists).
# Etiket numaraları [system].[Captions] kayıtlarıdır (03.12.2026'da tablodan metinle bulundu; Parent task 23697
# kullanıcıdan).
# View kaydın ekranıdır (1 My Tasks, 2 Team Tasks, 3 Requests, 4 Checklists): liste ekranından açılan formda
# kilitlidir. Kişisel <-> ortak geçişi "Private" kutusuyla yapılır (sunucu: @IsPrivate). Açıklama kayda bağlı
# çok satırlı kutudur (txtNotes; 04.12.2026); StartAt / DueAt yalnızca tarih taşır.
E, S, D, L = 'edt', 'spn', 'dtp', 'lkp'
SPEC = {
    'unit': 'fTaskEdit', 'form': 'frmTaskEdit', 'cls': 'TfrmTaskEdit',
    'entity': 'tasks', 'caption': 'Task', 'dir': 'Source/Forms/Workspace',
    'doc': '[workspace].[Tasks] giriş formu: iş / talep / tekrarlayan iş şablonu.',
    'extra_uses': '''
uses
  uLabelSets;
''',
    'extra_const': '''  C_VIEW_MY_TASKS     = 1;   // kişisel işler ekranı
  C_SET_TASK_STATUS   = 'TaskStatus';
  C_SET_TASK_PRIORITY = 'TaskPriority';
  C_ORDER_OPEN        = 1;   // TaskStatus setinde Open'ın sırası
  C_ORDER_NORMAL      = 2;   // TaskPriority setinde Normal'in sırası
''',
    'extra_decl': '''    procedure ApplyNewDefaults; override;
''',
    'extra_impl': '''
// Yeni kayıt, açıldığı ekrana göre başlar: My Tasks ekranından açılan iş kişiseldir. Durum Open, öncelik Normal
// seçili gelir (kullanıcı kararı 03.12.2026): öğeler seçim listesinde sıralarından bulunur (caption'ın Order
// değeri); eşleşen öğe yoksa alan boş kalır ve varsayılanı sunucu yazar.
procedure TfrmTaskEdit.ApplyNewDefaults;
var
  LItem: TLabelItem;
begin
  inherited;
  chkIsPrivate.Checked := Round(spnView.Value) = C_VIEW_MY_TASKS;
  for LItem in TLabelSets.Items(C_SET_TASK_STATUS) do
  begin
    if LItem.Order = C_ORDER_OPEN then
      lkpProgressID.Tag := LItem.CaptionID;
  end;
  for LItem in TLabelSets.Items(C_SET_TASK_PRIORITY) do
  begin
    if LItem.Order = C_ORDER_NORMAL then
      lkpPriorityID.Tag := LItem.CaptionID;
  end;
end;
''',
    'rows': [
        [(E, 'Title', 'Subject', 11971, {'span': 4, 'maxlen': 200})],
        [(L, 'TaskTypeID', 'Category', 10910, {}),
         (L, 'ProgressID', 'Status', 12042, {}),
         (L, 'PriorityID', 'Priority', 12824, {}),
         (S, 'Completion', 'Progress', 10901, {'max': 100})],
        [(D, 'StartAt', 'Start date', 10872, {}),
         (D, 'DueAt', 'End date', 11936, {}),
         (L, 'AssigneeID', 'Responsible', 12514, {}),
         (L, 'DepartmentID', 'Department', 11972, {})],
        [(S, 'View', 'Type', 10783, {'max': 4, 'value': 2}),
         (S, 'ParentID', 'Parent task', 23697, {}),
         (S, 'Order', 'Order no', 11869, {'max': 32767}),
         (L, 'IconID', 'Icon', 10835, {'tag': 0})],
        [('txt', 'Notes', 'Description', 10915, {'span': 4, 'rows': 2, 'maxlen': 4000})],
    ],
    'checks': [
        [('IsPrivate', 'Private', 10818, False), ('Status', 'Status', 10306, True)],
    ],
}
