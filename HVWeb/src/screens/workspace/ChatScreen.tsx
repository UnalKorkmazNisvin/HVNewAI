import { useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState, type KeyboardEvent } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { useRealtime, useRealtimeReload } from '../../realtime/RealtimeContext';
import { ApiError } from '../../api/http';
import { entitiesApi } from '../../api/entities';
import { can, C_GLYPH_ADD, C_GLYPH_PEOPLE, C_GLYPH_REFRESH, C_GLYPH_SEND } from '../../lib/catalog';
import { Glyph } from '../../components/NavPane';
import { log } from '../../lib/log';
import {
  canWrite,
  C_MAX_BODY,
  C_MESSAGES_TAKE,
  C_VIEW_ANNOUNCEMENTS,
  C_VIEW_CHANNELS,
  C_VIEW_CHAT,
  filterChannels,
  mergeMessages,
  messageBody,
  messagesFilter,
  parseChannels,
  parseMessages,
  type ChatChannel,
  type ChatMessage,
  type MessageLoad,
} from './chat';
import { itemTime } from './notifications';
import { ChannelPanel } from './ChannelPanel';
import type { CustomScreenProps } from '../types';
import type { RealtimeEvent } from '../../realtime/realtimeEvents';

const C_ENTITY_CHANNELS = 'channels';
const C_ENTITY_MESSAGES = 'messages';

type PanelState = { channelId: number } | null;

/**
 * Mesajlaşma (masaüstü TfrmChat): Chat (1), Channels (2), Announcements (3) formları aynı ekranı açar; ekran
 * yalnızca kendi türündeki konuşmaları listeler. Solda konuşmalar (son yazışılan üstte, okunmamış sayısı), sağda
 * seçili konuşmanın mesajları (eskiden yeniye) ve yazma kutusu (Ctrl+Enter gönderir). Anlık olay yalnızca "yeniden
 * çek" demektir: açık konuşmaya mesaj gelince yeni mesajlar, her olayda konuşma listesi okunur.
 */
export function ChatScreen({ page, formId }: CustomScreenProps) {
  const { authorizedRequest, user } = useAuth();
  const catalog = useCatalog();
  const { publish } = useRealtime();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const userLanguage = user?.languageCode || 'EN';
  const view = [C_VIEW_CHAT, C_VIEW_CHANNELS, C_VIEW_ANNOUNCEMENTS].includes(page.recordType) ? page.recordType : C_VIEW_CHAT;

  const [channels, setChannels] = useState<ChatChannel[]>([]);
  const [channelsLoading, setChannelsLoading] = useState(true);
  const [channelsReload, setChannelsReload] = useState(0);
  const [search, setSearch] = useState('');
  const [currentId, setCurrentId] = useState(0);
  const [messages, setMessages] = useState<ChatMessage[]>([]);
  const [hasOlder, setHasOlder] = useState(false);
  const [messagesLoading, setMessagesLoading] = useState(false);
  const [text, setText] = useState('');
  const [sending, setSending] = useState(false);
  const [error, setError] = useState('');
  const [panel, setPanel] = useState<PanelState>(null);
  const messagesRef = useRef<ChatMessage[]>([]);
  const currentRef = useRef(0);
  const scrollRef = useRef<HTMLDivElement | null>(null);
  const stickBottom = useRef(true);
  messagesRef.current = messages;
  currentRef.current = currentId;

  // Konuşma listesi.
  useEffect(() => {
    const LAbort = new AbortController();
    setChannelsLoading(true);
    api
      .list(C_ENTITY_CHANNELS, { Language: userLanguage, View: view }, LAbort.signal)
      .then((R) => setChannels(parseChannels(R.items)))
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        setError(E instanceof ApiError ? E.message : 'The conversations could not be loaded.');
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setChannelsLoading(false);
      });
    return () => LAbort.abort();
  }, [api, userLanguage, view, channelsReload]);

  const loadMessages = useCallback(
    async (AChannelId: number, AMode: MessageLoad) => {
      if (AChannelId <= 0) return;
      const LBase = AMode === 'initial' ? [] : messagesRef.current;
      setMessagesLoading(true);
      try {
        const LResult = await api.list(C_ENTITY_MESSAGES, messagesFilter(AChannelId, LBase, AMode));
        if (currentRef.current !== AChannelId) return;
        const LIncoming = parseMessages(LResult.items);
        const LMode: MessageLoad = AMode === 'newer' && LBase.length === 0 ? 'initial' : AMode;
        if (LMode !== 'newer') setHasOlder(LIncoming.length >= C_MESSAGES_TAKE);
        stickBottom.current = LMode !== 'older';
        setMessages((M) => mergeMessages(LMode === 'initial' ? [] : M, LIncoming, LMode));
        // Okundu bilgisi sunucuda yazıldı (GetMessagesList): sayaçlar yenilenir.
        if (LMode !== 'older' && LIncoming.length > 0) {
          publish({ kind: 'read', channelId: AChannelId, messageId: 0, senderId: 0 });
          setChannels((C) => C.map((X) => (X.id === AChannelId ? { ...X, unreadCount: 0 } : X)));
        }
      } catch (E) {
        if (currentRef.current === AChannelId) setError(E instanceof ApiError ? E.message : 'The messages could not be loaded.');
      } finally {
        if (currentRef.current === AChannelId) setMessagesLoading(false);
      }
    },
    [api, publish],
  );

  function openChannel(AChannelId: number) {
    if (AChannelId === currentId) return;
    setError('');
    setMessages([]);
    setHasOlder(false);
    setCurrentId(AChannelId);
    currentRef.current = AChannelId;
    messagesRef.current = [];
    loadMessages(AChannelId, 'initial');
  }

  useRealtimeReload(
    ['message', 'channel'],
    useCallback(
      (AEvent: RealtimeEvent | null) => {
        setChannelsReload((R) => R + 1);
        const LCurrent = currentRef.current;
        if (LCurrent <= 0) return;
        if (!AEvent || AEvent.kind === 'connected' || (AEvent.kind === 'message' && AEvent.channelId === LCurrent)) loadMessages(LCurrent, 'newer');
      },
      [loadMessages],
    ),
    30000,
  );

  // Yeni mesajda en alta kaydırılır; eski mesajlar yüklenince kullanıcının yeri korunur.
  const prevHeight = useRef(0);
  useLayoutEffect(() => {
    const LBox = scrollRef.current;
    if (!LBox) return;
    if (stickBottom.current) LBox.scrollTop = LBox.scrollHeight;
    else LBox.scrollTop = LBox.scrollHeight - prevHeight.current + LBox.scrollTop;
    prevHeight.current = LBox.scrollHeight;
  }, [messages]);

  const current = channels.find((C) => C.id === currentId);
  const writable = canWrite(current);
  const visible = useMemo(() => filterChannels(channels, search), [channels, search]);

  async function send() {
    const LBody = text.trim();
    if (!LBody || sending || currentId <= 0 || !writable) return;
    if (LBody.length > C_MAX_BODY) {
      setError(`A message can be at most ${C_MAX_BODY} characters.`);
      return;
    }
    setSending(true);
    setError('');
    try {
      await api.save(C_ENTITY_MESSAGES, 0, messageBody(currentId, LBody));
      setText('');
      log.info('message sent', { channelId: currentId });
      await loadMessages(currentId, 'newer');
      setChannelsReload((R) => R + 1);
    } catch (E) {
      // Metin kutuda kalır.
      setError(E instanceof ApiError ? E.message : 'The message could not be sent.');
    } finally {
      setSending(false);
    }
  }

  function handleKey(AEvent: KeyboardEvent<HTMLTextAreaElement>) {
    if (AEvent.key === 'Enter' && (AEvent.ctrlKey || AEvent.metaKey)) {
      AEvent.preventDefault();
      send();
    }
  }

  const canCreate = can(catalog.grants, formId, 'create');
  const emptyText = view === C_VIEW_CHAT ? 'No conversations yet.' : view === C_VIEW_CHANNELS ? 'No channels yet.' : 'No announcements yet.';

  return (
    <div className="chat">
      <aside className="chat-list card" aria-label="Conversations">
        <div className="side-head chat-list-head">
          <input className="search" type="search" placeholder="Search…" aria-label="Search conversations" value={search} onChange={(E) => setSearch(E.target.value)} />
          {canCreate && (
            <button type="button" className="btn btn-accent" onClick={() => setPanel({ channelId: 0 })} title={view === C_VIEW_CHAT ? 'New conversation' : 'New channel'}>
              <Glyph glyph={C_GLYPH_ADD} />
              New
            </button>
          )}
        </div>
        <ul className="chat-items">
          {visible.map((C) => (
            <li key={C.id}>
              <button type="button" className={`chat-item${C.id === currentId ? ' active' : ''}${C.unreadCount > 0 ? ' chat-item-unread' : ''}`} onClick={() => openChannel(C.id)}>
                <span className="chat-avatar" aria-hidden>{(C.name || '?').slice(0, 1).toLocaleUpperCase('tr')}</span>
                <span className="chat-item-text">
                  <span className="chat-item-name">{C.name || '(no name)'}</span>
                  <span className="chat-item-last muted">{C.lastText || C.topic}</span>
                </span>
                <span className="chat-item-meta">
                  <span className="muted small">{itemTime(C.lastMessageAt)}</span>
                  {C.unreadCount > 0 && <span className="chat-badge" aria-label={`${C.unreadCount} unread`}>{C.unreadCount}</span>}
                </span>
              </button>
            </li>
          ))}
          {channelsLoading && channels.length === 0 && <li className="muted small side-note">Loading…</li>}
          {!channelsLoading && visible.length === 0 && <li className="muted small side-note">{emptyText}</li>}
        </ul>
      </aside>

      <section className="chat-main card" aria-label="Messages">
        {currentId <= 0 ? (
          <p className="muted empty-note">Select a conversation on the left.</p>
        ) : (
          <>
            <header className="chat-head">
              <div className="chat-head-text">
                <strong>{current?.name || '…'}</strong>
                {current?.topic && <span className="muted small">{current.topic}</span>}
              </div>
              {view !== C_VIEW_CHAT && (
                <button type="button" className="btn" onClick={() => setPanel({ channelId: currentId })}>
                  <Glyph glyph={C_GLYPH_PEOPLE} />
                  Members
                </button>
              )}
              <button type="button" className="icon-btn" onClick={() => loadMessages(currentId, 'newer')} disabled={messagesLoading} aria-label="Refresh" title="Refresh">
                <Glyph glyph={C_GLYPH_REFRESH} />
              </button>
            </header>
            <div className="chat-messages" ref={scrollRef}>
              {hasOlder && (
                <button type="button" className="btn btn-subtle chat-older" onClick={() => loadMessages(currentId, 'older')} disabled={messagesLoading}>
                  Load earlier messages
                </button>
              )}
              {!messagesLoading && messages.length === 0 && <p className="muted empty-note">No messages yet.</p>}
              {messages.map((M, LIndex) => {
                const LPrev = messages[LIndex - 1];
                const LShowName = !M.isMine && (!LPrev || LPrev.senderId !== M.senderId);
                return (
                  <div key={M.id} className={`bubble-row${M.isMine ? ' mine' : ''}`}>
                    <div className="bubble">
                      {LShowName && <div className="bubble-name">{M.senderName || 'Unknown'}</div>}
                      <div className="bubble-body">{M.body}</div>
                      <div className="bubble-time">{itemTime(M.createdAt)}</div>
                    </div>
                  </div>
                );
              })}
            </div>
            {error && <div className="alert alert-critical" role="alert">{error}</div>}
            {writable ? (
              <div className="chat-compose">
                <textarea
                  rows={2}
                  value={text}
                  maxLength={C_MAX_BODY}
                  placeholder="Write a message (Ctrl+Enter to send)"
                  aria-label="Message"
                  disabled={sending}
                  onChange={(E) => setText(E.target.value)}
                  onKeyDown={handleKey}
                />
                <button type="button" className="btn btn-accent" onClick={send} disabled={sending || text.trim() === ''}>
                  <Glyph glyph={C_GLYPH_SEND} />
                  Send
                </button>
              </div>
            ) : (
              current && <p className="muted small chat-readonly">{current.isClosed ? 'This conversation is closed.' : 'Only the channel admins can post here.'}</p>
            )}
          </>
        )}
      </section>

      {panel && (
        <ChannelPanel
          view={view}
          formId={formId}
          channelId={panel.channelId}
          onClose={() => setPanel(null)}
          onSaved={(AId) => {
            setPanel(null);
            setChannelsReload((R) => R + 1);
            if (AId > 0 && AId !== currentId) openChannel(AId);
          }}
          onDeleted={() => {
            setPanel(null);
            setCurrentId(0);
            setMessages([]);
            setChannelsReload((R) => R + 1);
          }}
        />
      )}
    </div>
  );
}
