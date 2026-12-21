import { useEffect, useMemo, useState, type FormEvent } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { ApiError } from '../../api/http';
import { entitiesApi } from '../../api/entities';
import { can, C_GLYPH_CLOSE, C_GLYPH_DELETE, C_GLYPH_SAVE } from '../../lib/catalog';
import { Glyph } from '../../components/NavPane';
import { log } from '../../lib/log';
import { channelBody, chatBody, C_VIEW_CHAT, parseChannelDetail, parseChatUsers, type ChannelDetail, type ChatUser } from './chat';

const C_ENTITY_CHANNELS = 'channels';
const C_ENTITY_USERS = 'chatusers';

interface ChannelPanelProps {
  view: number;
  formId: number;
  /** 0: yeni konuşma / kanal. */
  channelId: number;
  onClose: () => void;
  /** Açılan / kaydedilen konuşmanın numarası. */
  onSaved: (AChannelId: number) => void;
  onDeleted: () => void;
}

/**
 * Konuşma açma ve kanal ayrıntısı (masaüstü TfrmChannelEdit). Chat'te listeden bir kullanıcı seçilir (yazışma varsa
 * sunucu onu döndürür). Kanal / duyuruda ad, konu ve üyeler; var olan kanalı yalnızca yöneticisi değiştirir, Delete
 * yetkisi de varsa siler. Yöneticilerin üyeliği kilitlidir.
 */
export function ChannelPanel({ view, formId, channelId, onClose, onSaved, onDeleted }: ChannelPanelProps) {
  const { authorizedRequest, user } = useAuth();
  const catalog = useCatalog();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const userLanguage = user?.languageCode || 'EN';
  const isNew = channelId <= 0;
  const chatMode = view === C_VIEW_CHAT && isNew;

  const [users, setUsers] = useState<ChatUser[]>([]);
  const [detail, setDetail] = useState<ChannelDetail>(() => parseChannelDetail(null));
  const [peerId, setPeerId] = useState(0);
  const [filter, setFilter] = useState('');
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [confirmDelete, setConfirmDelete] = useState(false);

  const editable = isNew ? can(catalog.grants, formId, 'create') : detail.isAdmin && can(catalog.grants, formId, 'update');
  const canDelete = !isNew && view !== C_VIEW_CHAT && detail.isAdmin && can(catalog.grants, formId, 'delete');

  useEffect(() => {
    const LAbort = new AbortController();
    Promise.all([
      api.list(C_ENTITY_USERS, { View: view }, LAbort.signal),
      isNew ? Promise.resolve(null) : api.item(C_ENTITY_CHANNELS, channelId, userLanguage, LAbort.signal),
    ])
      .then(([AUsers, AItem]) => {
        setUsers(parseChatUsers(AUsers.items));
        setDetail(parseChannelDetail(AItem));
      })
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        setError(E instanceof ApiError ? E.message : 'The details could not be loaded.');
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setLoading(false);
      });
    return () => LAbort.abort();
  }, [api, view, channelId, isNew, userLanguage]);

  useEffect(() => {
    const LHandler = (E: globalThis.KeyboardEvent) => {
      if (E.key === 'Escape' && !busy) onClose();
    };
    window.addEventListener('keydown', LHandler);
    return () => window.removeEventListener('keydown', LHandler);
  }, [busy, onClose]);

  const visibleUsers = useMemo(() => {
    const LText = filter.trim().toLocaleLowerCase('tr');
    return LText ? users.filter((U) => U.name.toLocaleLowerCase('tr').includes(LText)) : users;
  }, [users, filter]);

  function toggleMember(AId: number, AChecked: boolean) {
    setDetail((D) => {
      const LMembers = new Set(D.members);
      if (AChecked) LMembers.add(AId);
      else if (!D.locked.has(AId)) LMembers.delete(AId);
      return { ...D, members: LMembers };
    });
  }

  async function handleSave(AEvent: FormEvent) {
    AEvent.preventDefault();
    if (!editable || busy) return;
    if (chatMode && peerId <= 0) {
      setError('Select a user.');
      return;
    }
    if (!chatMode && detail.name.trim() === '') {
      setError('The name is required.');
      return;
    }
    setBusy(true);
    setError('');
    try {
      const LId = await api.save(C_ENTITY_CHANNELS, isNew ? 0 : channelId, chatMode ? chatBody(peerId) : channelBody(view, detail));
      log.info('channel saved', { id: LId, view, isNew });
      onSaved(LId > 0 ? LId : channelId);
    } catch (E) {
      setError(E instanceof ApiError ? E.message : 'The conversation could not be saved.');
    } finally {
      setBusy(false);
    }
  }

  async function handleDelete() {
    if (!canDelete || busy) return;
    if (!confirmDelete) {
      setConfirmDelete(true);
      return;
    }
    setBusy(true);
    setError('');
    try {
      await api.remove(C_ENTITY_CHANNELS, channelId);
      log.info('channel deleted', { id: channelId });
      onDeleted();
    } catch (E) {
      setError(E instanceof ApiError ? E.message : 'The channel could not be deleted.');
      setConfirmDelete(false);
    } finally {
      setBusy(false);
    }
  }

  const disabled = !editable || busy || loading;
  const title = chatMode ? 'New conversation' : isNew ? (view === C_VIEW_CHAT ? 'New conversation' : 'New channel') : detail.name || 'Channel';

  return (
    <div className="panel-layer">
      <button type="button" className="panel-scrim" aria-label="Close" onClick={() => !busy && onClose()} />
      <form className="record-panel" onSubmit={handleSave} aria-label={title} noValidate>
        <header className="panel-head">
          <div>
            <div className="small muted">{chatMode ? 'Select the user to write to' : isNew ? 'Name, topic and members' : 'Channel details'}</div>
            <h2 className="panel-title">{title}</h2>
          </div>
          <button type="button" className="icon-btn" onClick={onClose} disabled={busy} aria-label="Close" title="Close (Esc)">
            <Glyph glyph={C_GLYPH_CLOSE} />
          </button>
        </header>
        <div className="panel-body">
          {loading && <p className="muted">Loading…</p>}
          {!loading && !isNew && !editable && <div className="alert alert-caution">Only the channel admins can change this channel.</div>}
          {!loading && !chatMode && (
            <>
              <div className="field">
                <label htmlFor="ch-name">Name<span className="req" aria-hidden> *</span></label>
                <input id="ch-name" type="text" value={detail.name} disabled={disabled} onChange={(E) => setDetail((D) => ({ ...D, name: E.target.value }))} />
              </div>
              <div className="field">
                <label htmlFor="ch-topic">Topic</label>
                <input id="ch-topic" type="text" value={detail.topic} disabled={disabled} onChange={(E) => setDetail((D) => ({ ...D, topic: E.target.value }))} />
              </div>
            </>
          )}
          {!loading && (
            <fieldset className="field check-list user-list">
              <legend>{chatMode ? 'Users' : `Members (${detail.members.size})`}</legend>
              <input className="search" type="search" placeholder="Filter…" aria-label="Filter users" value={filter} onChange={(E) => setFilter(E.target.value)} />
              {visibleUsers.map((U) =>
                chatMode ? (
                  <label key={U.id} className="check">
                    <input type="radio" name="peer" checked={peerId === U.id} disabled={disabled} onChange={() => setPeerId(U.id)} />
                    {U.name}
                  </label>
                ) : (
                  <label key={U.id} className="check">
                    <input type="checkbox" checked={detail.members.has(U.id)} disabled={disabled || detail.locked.has(U.id)} onChange={(E) => toggleMember(U.id, E.target.checked)} />
                    {U.name}
                    {detail.locked.has(U.id) && <span className="muted small"> (admin)</span>}
                  </label>
                ),
              )}
              {visibleUsers.length === 0 && <p className="muted small">No users.</p>}
            </fieldset>
          )}
        </div>
        {error && <div className="alert alert-critical panel-alert" role="alert">{error}</div>}
        <footer className="panel-foot">
          {canDelete && (
            <button type="button" className={`btn${confirmDelete ? ' btn-critical' : ''}`} onClick={handleDelete} disabled={busy || loading}>
              <Glyph glyph={C_GLYPH_DELETE} />
              {confirmDelete ? 'Confirm delete' : 'Delete'}
            </button>
          )}
          {confirmDelete && <button type="button" className="btn btn-subtle" onClick={() => setConfirmDelete(false)} disabled={busy}>Keep</button>}
          <span className="spacer" />
          <button type="button" className="btn" onClick={onClose} disabled={busy}>Cancel</button>
          {editable && (
            <button type="submit" className="btn btn-accent" disabled={disabled}>
              <Glyph glyph={C_GLYPH_SAVE} />
              {chatMode ? 'Open' : busy ? 'Saving…' : 'Save'}
            </button>
          )}
        </footer>
      </form>
    </div>
  );
}
