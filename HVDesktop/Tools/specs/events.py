# -*- coding: utf-8 -*-
# [workspace].[Events] giriş formu: etkinlik, hatırlatma ve nöbet kaydı (My Calendar, Team Calendar, Reminders,
# Duty Roster). Etiket numaraları [system].[Captions] kayıtlarıdır (04.12.2026'da tablodan metinle bulundu;
# Event type 23698, All day 23699, Start time 23700 kullanıcıdan, tabloda doğrulandı).
# View kaydın ekranıdır (1 My Calendar, 2 Team Calendar, 3 Reminders, 4 Duty Roster): liste ekranından açılan
# formda kilitlidir. Kişisel <-> ortak geçişi "Private" kutusuyla yapılır (sunucu: @IsPrivate).
# Tarih ve saat ayrı alanlardadır (tarih seçici yalnızca tarih taşır): saatler 'HH:MM' metnidir; ikisi de boşsa ya
# da "All day" işaretliyse kayıt tüm gün sürer. ReminderMinutes: başlangıçtan kaç dakika önce; -1 hatırlatma yok.
# RecurrenceRule formda yoktur (sunucu saklar ama liste tekrarları açmaz).
E, S, D, L = 'edt', 'spn', 'dtp', 'lkp'
SPEC = {
    'unit': 'fEventEdit', 'form': 'frmEventEdit', 'cls': 'TfrmEventEdit',
    'entity': 'events', 'caption': 'Event', 'dir': 'Source/Forms/Workspace',
    'doc': '[workspace].[Events] giriş formu: etkinlik / hatırlatma / nöbet kaydı.',
    'extra_const': '''  C_VIEW_MY_CALENDAR = 1;   // kişisel takvim ekranı
  C_VIEW_REMINDERS   = 3;   // hatırlatmalar ekranı
  C_VIEW_DUTY_ROSTER = 4;   // nöbet ekranı
''',
    'extra_decl': '''    procedure ApplyNewDefaults; override;
''',
    'extra_impl': '''
// Yeni kayıt, açıldığı ekrana göre başlar: My Calendar ve Reminders ekranından açılan kayıt kişiseldir.
// Başlangıç tarihi bugündür (zorunlu alan). Nöbet kaydı gün bazındadır: "All day" işaretli açılır
// (kullanıcı kararı 04.12.2026).
procedure TfrmEventEdit.ApplyNewDefaults;
var
  LView: Integer;
begin
  inherited;
  LView := Round(spnView.Value);
  chkIsPrivate.Checked := (LView = C_VIEW_MY_CALENDAR) or (LView = C_VIEW_REMINDERS);
  chkIsAllDay.Checked  := LView = C_VIEW_DUTY_ROSTER;
  dtpStartDate.Date    := Date;
  dtpStartDate.Checked := True;
end;
''',
    'rows': [
        [(E, 'Title', 'Subject', 11971, {'span': 4, 'maxlen': 200})],
        [(L, 'EventTypeID', 'Event type', 23698, {}),
         (E, 'Location', 'Place', 12568, {'span': 2, 'maxlen': 200}),
         (L, 'GeographicID', 'Region', 10538, {})],
        [(D, 'StartDate', 'Start date', 10872, {}),
         (E, 'StartTime', 'Start time', 23700, {'maxlen': 5}),
         (D, 'EndDate', 'End date', 11936, {}),
         (E, 'EndTime', 'End time', 12324, {'maxlen': 5})],
        [(L, 'OrganizerID', 'Responsible', 12514, {}),
         (L, 'DepartmentID', 'Department', 11972, {}),
         (S, 'ReminderMinutes', 'Reminder', 12495, {'min': -1, 'max': 43200, 'value': -1}),
         (S, 'View', 'Type', 10783, {'max': 4, 'value': 2})],
        [(L, 'IconID', 'Icon', 10835, {'tag': 0})],
        [('txt', 'Notes', 'Description', 10915, {'span': 4, 'rows': 2, 'maxlen': 2000})],
    ],
    'checks': [
        [('IsAllDay', 'All day', 23699, False), ('IsPrivate', 'Private', 10818, False),
         ('Status', 'Status', 10306, True)],
    ],
}
