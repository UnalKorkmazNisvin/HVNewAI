import { describe, expect, it } from 'vitest';
import { itemTime, notificationSource, notificationSubText, parseNotifications, parseSettings, settingsBody, validateReminder } from './notifications';

describe('notifications', () => {
  const [LTask, LEvent, LGone] = parseNotifications([
    { NotificationID: 1, SourceType: 3, SourceID: 50, Kind: 1, View: 2, IsRead: false, CreatedAt: '2026-12-20T09:15:00', Title: 'Check transfer', SenderName: 'Ayşe' },
    { NotificationID: 2, SourceType: 2, SourceID: 60, Kind: 1, View: 1, IsRead: 1, OccursAt: '2026-12-21T14:30:00', Title: 'Meeting' },
    { NotificationID: 3, SourceType: 3, SourceID: 70, Kind: 2, View: 0, SenderName: 'Ali' },
  ]);

  it('describes and resolves the source record', () => {
    expect(notificationSubText(LTask)).toBe('Assigned to you by Ayşe');
    expect(notificationSubText(LEvent)).toBe('Reminder, starts 21.12.2026 14:30');
    expect(notificationSubText(LGone)).toBe('Completed by Ali');
    expect(notificationSource(LTask)).toEqual({ entity: 'tasks', view: 2, id: 50 });
    expect(notificationSource(LEvent)).toEqual({ entity: 'events', view: 1, id: 60 });
    expect(notificationSource(LGone)).toBeNull();
    expect(LEvent.isRead).toBe(true);
  });

  it('shows the time today and the date otherwise', () => {
    expect(itemTime(LTask.createdAt, new Date(2026, 11, 20, 18, 0))).toBe('09:15');
    expect(itemTime(LTask.createdAt, new Date(2026, 11, 22, 18, 0))).toBe('20.12.2026 09:15');
  });

  it('reads, validates and writes settings', () => {
    expect(parseSettings([])).toMatchObject({ notifyReminders: true, defaultReminderMinutes: 5 });
    const LSettings = parseSettings([{ NotifyTaskAssigned: 0, NotifyTaskCompleted: true, NotifyReminders: 1, DefaultReminderMinutes: -1 }]);
    expect(LSettings).toEqual({ notifyTaskAssigned: false, notifyTaskCompleted: true, notifyReminders: true, defaultReminderMinutes: -1 });
    expect(settingsBody(LSettings)).toEqual({ NotifyTaskAssigned: 0, NotifyTaskCompleted: 1, NotifyReminders: 1, DefaultReminderMinutes: -1 });
    expect(validateReminder('15')).toBe('');
    expect(validateReminder('-2')).toMatch(/between -1 and 43200/);
    expect(validateReminder('1.5')).not.toBe('');
  });
});
