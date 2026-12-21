// Bildirim ve bildirim ayarları ekranlarının saf mantığı (masaüstü TfrmNotifications, TfrmNotificationSettings).
import type { EntityRow } from '../../api/entities';

/** SourceType ve Kind değerleri (034_workspace_notifications.sql). */
export const C_SOURCE_EVENTS = 2;
export const C_SOURCE_TASKS = 3;
const C_KIND_TASK_ASSIGNED = 1;
const C_KIND_TASK_COMPLETED = 2;
export const C_NOTIFICATIONS_TAKE = 100;
/** CrudNotifications: CREATE (Id 0) = hepsi okundu, UPDATE (Id > 0) = o bildirim okundu. */
export const C_MARK_ALL_ID = 0;

export interface NotificationItem {
  id: number;
  sourceType: number;
  sourceId: number;
  kind: number;
  /** Kaynak kaydın türü (TaskView / EventView); 0: kayıt silinmiş ya da artık görülemiyor. */
  view: number;
  isRead: boolean;
  createdAt: Date | null;
  occursAt: Date | null;
  title: string;
  senderName: string;
}

const bool = (AValue: unknown) => AValue === true || AValue === 1 || AValue === '1' || AValue === 'true';

/** Sunucu tarihi: "Z" ya da saat dilimi yoksa yerel saat sayılır (masaüstü TryISO8601ToDate(.., False) ile aynı). */
export function parseServerDate(AValue: unknown): Date | null {
  if (typeof AValue !== 'string' || AValue.trim() === '') return null;
  const LDate = new Date(AValue);
  return Number.isNaN(LDate.getTime()) ? null : LDate;
}

export function parseNotifications(ARows: EntityRow[]): NotificationItem[] {
  return ARows.map((R) => ({
    id: Number(R.NotificationID ?? 0),
    sourceType: Number(R.SourceType ?? 0),
    sourceId: Number(R.SourceID ?? 0),
    kind: Number(R.Kind ?? 0),
    view: Number(R.View ?? 0),
    isRead: bool(R.IsRead),
    createdAt: parseServerDate(R.CreatedAt),
    occursAt: parseServerDate(R.OccursAt),
    title: String(R.Title ?? ''),
    senderName: String(R.SenderName ?? ''),
  }));
}

const pad = (AValue: number) => String(AValue).padStart(2, '0');

/** dd.mm.yyyy hh:nn (masaüstü biçimi). */
export function formatDateTime(ADate: Date | null): string {
  if (!ADate) return '';
  return `${pad(ADate.getDate())}.${pad(ADate.getMonth() + 1)}.${ADate.getFullYear()} ${pad(ADate.getHours())}:${pad(ADate.getMinutes())}`;
}

/** Satırdaki zaman: bugünse saat, değilse tarih ve saat. */
export function itemTime(ADate: Date | null, ANow: Date = new Date()): string {
  if (!ADate) return '';
  const LSameDay = ADate.getFullYear() === ANow.getFullYear() && ADate.getMonth() === ANow.getMonth() && ADate.getDate() === ANow.getDate();
  return LSameDay ? `${pad(ADate.getHours())}:${pad(ADate.getMinutes())}` : formatDateTime(ADate);
}

/** Başlığın altındaki açıklama: hatırlatma / atayan / tamamlayan. */
export function notificationSubText(AItem: NotificationItem): string {
  if (AItem.sourceType === C_SOURCE_EVENTS) return `Reminder, starts ${formatDateTime(AItem.occursAt)}`;
  if (AItem.kind === C_KIND_TASK_ASSIGNED) return `Assigned to you by ${AItem.senderName}`;
  if (AItem.kind === C_KIND_TASK_COMPLETED) return `Completed by ${AItem.senderName}`;
  return '';
}

/** Kaynak kaydın tablosu ve türü; açılamıyorsa null (kayıt silinmiş, görülemiyor ya da bilinmeyen kaynak). */
export function notificationSource(AItem: NotificationItem): { entity: string; view: number; id: number } | null {
  if (AItem.view <= 0 || AItem.sourceId <= 0) return null;
  if (AItem.sourceType === C_SOURCE_EVENTS) return { entity: 'events', view: AItem.view, id: AItem.sourceId };
  if (AItem.sourceType === C_SOURCE_TASKS) return { entity: 'tasks', view: AItem.view, id: AItem.sourceId };
  return null;
}

// --- Bildirim ayarları -------------------------------------------------------------------------------

export interface NotificationSettings {
  notifyTaskAssigned: boolean;
  notifyTaskCompleted: boolean;
  notifyReminders: boolean;
  /** Yeni ajanda kaydında başlangıçtan kaç dakika önce hatırlatılır; -1 hatırlatma yok. */
  defaultReminderMinutes: number;
}

export const C_REMINDER_MIN = -1;
export const C_REMINDER_MAX = 43200;
const C_DEFAULT_REMINDER = 5;

export const C_DEFAULT_SETTINGS: NotificationSettings = {
  notifyTaskAssigned: true,
  notifyTaskCompleted: true,
  notifyReminders: true,
  defaultReminderMinutes: C_DEFAULT_REMINDER,
};

/** notificationsettings listesi: kullanıcının tek satırı; yoksa varsayılanlar. */
export function parseSettings(ARows: EntityRow[]): NotificationSettings {
  const LRow = ARows[0];
  if (!LRow) return { ...C_DEFAULT_SETTINGS };
  const LMinutes = Number(LRow.DefaultReminderMinutes);
  return {
    notifyTaskAssigned: bool(LRow.NotifyTaskAssigned),
    notifyTaskCompleted: bool(LRow.NotifyTaskCompleted),
    notifyReminders: bool(LRow.NotifyReminders),
    defaultReminderMinutes: LRow.DefaultReminderMinutes === undefined || LRow.DefaultReminderMinutes === null || Number.isNaN(LMinutes) ? C_DEFAULT_REMINDER : LMinutes,
  };
}

export function validateReminder(AText: string): string {
  const LValue = Number(AText.trim());
  if (AText.trim() === '' || !Number.isInteger(LValue) || LValue < C_REMINDER_MIN || LValue > C_REMINDER_MAX) {
    return `The reminder must be a whole number between ${C_REMINDER_MIN} and ${C_REMINDER_MAX}.`;
  }
  return '';
}

/** Kayıt gövdesi: CREATE ve UPDATE sunucuda aynıdır (kullanıcının kendi satırı), anahtar gönderilmez. */
export function settingsBody(ASettings: NotificationSettings): EntityRow {
  return {
    NotifyTaskAssigned: ASettings.notifyTaskAssigned ? 1 : 0,
    NotifyTaskCompleted: ASettings.notifyTaskCompleted ? 1 : 0,
    NotifyReminders: ASettings.notifyReminders ? 1 : 0,
    DefaultReminderMinutes: ASettings.defaultReminderMinutes,
  };
}
