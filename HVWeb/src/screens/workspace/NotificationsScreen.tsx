import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { useRealtime, useRealtimeReload } from '../../realtime/RealtimeContext';
import { ApiError } from '../../api/http';
import { entitiesApi } from '../../api/entities';
import { baseDef, canOpen, C_GLYPH_EVENT, C_GLYPH_MARK_READ, C_GLYPH_REFRESH, C_GLYPH_TASK, type ScreenDef } from '../../lib/catalog';
import { Glyph } from '../../components/NavPane';
import { RecordPanel } from '../../components/RecordPanel';
import { log } from '../../lib/log';
import {
  C_MARK_ALL_ID,
  C_NOTIFICATIONS_TAKE,
  C_SOURCE_EVENTS,
  itemTime,
  notificationSource,
  notificationSubText,
  parseNotifications,
  type NotificationItem,
} from './notifications';
import type { CustomScreenProps } from '../types';

const C_ENTITY_NOTIFICATIONS = 'notifications';

interface SourcePanel {
  def: ScreenDef;
  formId: number;
  title: string;
  recordId: number;
}

/**
 * Bildirimler (masaüstü TfrmNotifications, Workspace > Notifications): en yeni en üstte; okunmamış satır kalın ve
 * işaretli. Satıra tıklamak bildirimi okundu yapar ve kaynak kaydı (ajanda / iş) kendi formunda açar. "Mark all as
 * read" hepsini okundu yapar. Anlık olay (notification) ve her bağlantı listeyi yeniden okutur.
 */
export function NotificationsScreen(_AProps: CustomScreenProps) {
  const { authorizedRequest } = useAuth();
  const catalog = useCatalog();
  const { publish } = useRealtime();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [items, setItems] = useState<NotificationItem[]>([]);
  const [unreadOnly, setUnreadOnly] = useState(false);
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [info, setInfo] = useState('');
  const [error, setError] = useState('');
  const [reload, setReload] = useState(0);
  const [panel, setPanel] = useState<SourcePanel | null>(null);
  const abortRef = useRef<AbortController | null>(null);

  useEffect(() => {
    abortRef.current?.abort();
    const LAbort = new AbortController();
    abortRef.current = LAbort;
    setLoading(true);
    setError('');
    api
      .list(C_ENTITY_NOTIFICATIONS, { UnreadOnly: unreadOnly, Take: C_NOTIFICATIONS_TAKE }, LAbort.signal)
      .then((R) => setItems(parseNotifications(R.items)))
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        setError(E instanceof ApiError ? E.message : 'The notifications could not be loaded.');
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setLoading(false);
      });
    return () => LAbort.abort();
  }, [api, unreadOnly, reload]);

  useRealtimeReload(['notification'], useCallback(() => setReload((R) => R + 1), []));

  const unread = items.filter((I) => !I.isRead).length;

  async function markRead(AId: number) {
    setBusy(true);
    setError('');
    try {
      if (AId === C_MARK_ALL_ID) await api.save(C_ENTITY_NOTIFICATIONS, 0, {});
      else await api.save(C_ENTITY_NOTIFICATIONS, AId, {});
      publish({ kind: 'read', channelId: 0, messageId: 0, senderId: 0 });
    } catch (E) {
      setError(E instanceof ApiError ? E.message : 'The notification could not be updated.');
    } finally {
      setBusy(false);
      setReload((R) => R + 1);
    }
  }

  function openItem(AItem: NotificationItem) {
    if (busy) return;
    setInfo('');
    if (!AItem.isRead) markRead(AItem.id);
    const LSource = notificationSource(AItem);
    const LPage = LSource ? catalog.screens?.pages.find((P) => P.entity.toLowerCase() === LSource.entity && P.recordType === LSource.view) : undefined;
    const LDef = LSource ? baseDef(catalog.screens, LSource.entity, LSource.view) : undefined;
    if (!LSource || !LPage || !LDef || !canOpen(catalog.grants, LPage.formId)) {
      setInfo('This record is no longer available.');
      return;
    }
    const LTitle = catalog.rows.find((R) => R.systemId === LPage.formId)?.name ?? AItem.title;
    setPanel({ def: { ...LDef, typeValue: LSource.view }, formId: LPage.formId, title: LTitle, recordId: LSource.id });
    log.info('notification opened', { id: AItem.id, entity: LSource.entity });
  }

  return (
    <section className="card list-card">
      <div className="list-toolbar">
        <label className="check">
          <input type="checkbox" checked={unreadOnly} onChange={(E) => setUnreadOnly(E.target.checked)} />
          Unread only
        </label>
        <span className="muted nowrap">{loading ? 'Loading…' : unread > 0 ? `${unread} unread` : `${items.length} notification(s)`}</span>
        <span className="spacer" />
        <button type="button" className="btn" onClick={() => markRead(C_MARK_ALL_ID)} disabled={busy || unread === 0}>
          <Glyph glyph={C_GLYPH_MARK_READ} />
          Mark all as read
        </button>
        <button type="button" className="btn" onClick={() => setReload((R) => R + 1)} disabled={loading}>
          <Glyph glyph={C_GLYPH_REFRESH} />
          Refresh
        </button>
      </div>
      {error && <div className="alert alert-critical" role="alert">{error}</div>}
      {info && <div className="alert alert-caution" role="status">{info}</div>}
      {!loading && items.length === 0 && !error && <p className="muted empty-note">{unreadOnly ? 'No unread notifications.' : 'You have no notifications.'}</p>}
      <ul className="notice-list">
        {items.map((I) => (
          <li key={I.id}>
            <button type="button" className={`notice${I.isRead ? '' : ' notice-unread'}`} onClick={() => openItem(I)} disabled={busy}>
              <span className="notice-dot" aria-hidden />
              <span className="notice-icon"><Glyph glyph={I.sourceType === C_SOURCE_EVENTS ? C_GLYPH_EVENT : C_GLYPH_TASK} /></span>
              <span className="notice-text">
                <span className="notice-title">{I.title || '(untitled)'}</span>
                <span className="notice-sub muted">{notificationSubText(I)}</span>
              </span>
              <span className="notice-time muted">{itemTime(I.createdAt)}</span>
              {!I.isRead && <span className="sr-only">Unread</span>}
            </button>
          </li>
        ))}
      </ul>
      {panel && (
        <RecordPanel
          def={panel.def}
          formId={panel.formId}
          title={panel.title}
          recordId={panel.recordId}
          defaults={{}}
          onClose={() => setPanel(null)}
          onChanged={() => setReload((R) => R + 1)}
        />
      )}
    </section>
  );
}
