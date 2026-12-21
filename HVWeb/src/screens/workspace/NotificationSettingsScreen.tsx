import { useEffect, useMemo, useState, type FormEvent } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { ApiError } from '../../api/http';
import { entitiesApi } from '../../api/entities';
import { can, C_GLYPH_SAVE } from '../../lib/catalog';
import { Glyph } from '../../components/NavPane';
import { log } from '../../lib/log';
import { C_DEFAULT_SETTINGS, C_REMINDER_MAX, C_REMINDER_MIN, parseSettings, settingsBody, validateReminder, type NotificationSettings } from './notifications';
import type { CustomScreenProps } from '../types';

const C_ENTITY_SETTINGS = 'notificationsettings';

/**
 * Bildirim ayarları (masaüstü TfrmNotificationSettings): kullanıcı yalnızca kendi ayarlarını görür ve değiştirir.
 * Save formun Update yetkisine bağlıdır; kayıtta anahtar gönderilmez (sunucu kullanıcının satırını yazar).
 */
export function NotificationSettingsScreen({ formId }: CustomScreenProps) {
  const { authorizedRequest } = useAuth();
  const catalog = useCatalog();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [settings, setSettings] = useState<NotificationSettings>(C_DEFAULT_SETTINGS);
  const [minutes, setMinutes] = useState(String(C_DEFAULT_SETTINGS.defaultReminderMinutes));
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [saved, setSaved] = useState(false);
  const canSave = can(catalog.grants, formId, 'update');

  useEffect(() => {
    const LAbort = new AbortController();
    api
      .list(C_ENTITY_SETTINGS, {}, LAbort.signal)
      .then((R) => {
        const LSettings = parseSettings(R.items);
        setSettings(LSettings);
        setMinutes(String(LSettings.defaultReminderMinutes));
      })
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        setError(E instanceof ApiError ? E.message : 'The settings could not be loaded.');
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setLoading(false);
      });
    return () => LAbort.abort();
  }, [api]);

  function toggle(AKey: 'notifyTaskAssigned' | 'notifyTaskCompleted' | 'notifyReminders', AValue: boolean) {
    setSettings((S) => ({ ...S, [AKey]: AValue }));
    setSaved(false);
  }

  async function handleSave(AEvent: FormEvent) {
    AEvent.preventDefault();
    if (!canSave || busy) return;
    const LMessage = validateReminder(minutes);
    if (LMessage) {
      setError(LMessage);
      return;
    }
    setBusy(true);
    setError('');
    try {
      await api.save(C_ENTITY_SETTINGS, 0, settingsBody({ ...settings, defaultReminderMinutes: Number(minutes) }));
      setSaved(true);
      log.info('notification settings saved');
    } catch (E) {
      setError(E instanceof ApiError ? E.message : 'The settings could not be saved.');
    } finally {
      setBusy(false);
    }
  }

  const disabled = !canSave || busy || loading;
  return (
    <form className="card settings-card" onSubmit={handleSave} noValidate>
      {loading && <p className="muted">Loading…</p>}
      {!canSave && !loading && <div className="alert alert-caution">You can view these settings but not change them.</div>}
      <label className="check form-check">
        <input type="checkbox" checked={settings.notifyTaskAssigned} disabled={disabled} onChange={(E) => toggle('notifyTaskAssigned', E.target.checked)} />
        Notify me when a task is assigned to me
      </label>
      <label className="check form-check">
        <input type="checkbox" checked={settings.notifyTaskCompleted} disabled={disabled} onChange={(E) => toggle('notifyTaskCompleted', E.target.checked)} />
        Notify me when a task I requested is completed
      </label>
      <label className="check form-check">
        <input type="checkbox" checked={settings.notifyReminders} disabled={disabled} onChange={(E) => toggle('notifyReminders', E.target.checked)} />
        Notify me of calendar reminders
      </label>
      <div className="field field-narrow">
        <label htmlFor="ns-reminder">Default reminder for new calendar entries (minutes before start, -1 = none)</label>
        <input id="ns-reminder" type="number" min={C_REMINDER_MIN} max={C_REMINDER_MAX} step={1} value={minutes} disabled={disabled}
          onChange={(E) => { setMinutes(E.target.value); setSaved(false); }} />
      </div>
      {error && <div className="alert alert-critical" role="alert">{error}</div>}
      {saved && <div className="alert alert-success" role="status">Saved.</div>}
      {canSave && (
        <div>
          <button type="submit" className="btn btn-accent" disabled={disabled}>
            <Glyph glyph={C_GLYPH_SAVE} />
            {busy ? 'Saving…' : 'Save'}
          </button>
        </div>
      )}
    </form>
  );
}
