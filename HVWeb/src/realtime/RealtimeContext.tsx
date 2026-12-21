import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState, type ReactNode } from 'react';
import { useAuth } from '../auth/AuthContext';
import { apiConfig } from '../api/config';
import { log } from '../lib/log';
import { parseRealtimeMessage, reconnectDelayMs, socketUrl, type RealtimeEvent } from './realtimeEvents';

type Listener = (AEvent: RealtimeEvent) => void;

interface RealtimeContextValue {
  /** Soket açık mı? Kapalıyken ekranlar kendileri belli aralıkla yeniler. */
  connected: boolean;
  subscribe: (AListener: Listener) => () => void;
  /** Bu istemcide oluşan olay (ör. okundu): diğer ekranlara duyurulur, sunucuya gitmez. */
  publish: (AEvent: RealtimeEvent) => void;
}

const RealtimeContext = createContext<RealtimeContextValue | null>(null);

/** Tarayıcı soket üzerinden boşta kalan bağlantıyı http.sys'in (~120 sn) kesmemesi için ping aralığı. */
const C_PING_MS = 30000;

interface TicketResponse {
  Ticket?: string;
}

/**
 * Anlık bildirim bağlantısı (masaüstü TRealtimeClient): girişten sonra POST realtime/ticket ile 30 sn'lik tek
 * kullanımlık bilet alınır, soket "realtime/ws?ticket=" ile açılır (access token adrese yazılmaz). Koparsa 2, 5, 10,
 * 30, 60 sn arayla yeniden bağlanır; her bağlantıda "connected" olayı gider ve ekranlar verilerini tazeler.
 * Sunucuda anlık bildirim kapalıysa (503) program etkilenmez; yalnızca ekranlar kendiliğinden yenilenmez.
 */
export function RealtimeProvider({ children }: { children: ReactNode }) {
  const { authorizedRequest, status } = useAuth();
  const listeners = useRef(new Set<Listener>());
  const [connected, setConnected] = useState(false);

  const emit = useCallback((AEvent: RealtimeEvent) => {
    for (const LListener of [...listeners.current]) {
      try {
        LListener(AEvent);
      } catch (E) {
        log.warn('realtime listener failed', { error: String(E) });
      }
    }
  }, []);

  useEffect(() => {
    if (status !== 'signedIn') return;
    let LStopped = false;
    let LSocket: WebSocket | null = null;
    let LRetry: ReturnType<typeof setTimeout> | undefined;
    let LPing: ReturnType<typeof setInterval> | undefined;
    let LAttempt = 0;

    const LSchedule = () => {
      if (LStopped) return;
      const LDelay = reconnectDelayMs(LAttempt);
      LAttempt += 1;
      LRetry = setTimeout(LConnect, LDelay);
    };

    async function LConnect() {
      if (LStopped) return;
      try {
        const LTicket = await authorizedRequest<TicketResponse>('realtime/ticket', { method: 'POST' });
        if (LStopped || !LTicket?.Ticket) {
          if (!LStopped) LSchedule();
          return;
        }
        LSocket = new WebSocket(socketUrl(apiConfig.baseUrl, window.location.href, LTicket.Ticket));
        LSocket.onopen = () => {
          LAttempt = 0;
          setConnected(true);
          log.info('realtime connected');
          emit({ kind: 'connected', channelId: 0, messageId: 0, senderId: 0 });
          LPing = setInterval(() => LSocket?.readyState === WebSocket.OPEN && LSocket.send('{"type":"ping"}'), C_PING_MS);
        };
        LSocket.onmessage = (E) => {
          const LEvent = typeof E.data === 'string' ? parseRealtimeMessage(E.data) : null;
          if (LEvent) emit(LEvent);
        };
        LSocket.onclose = () => {
          clearInterval(LPing);
          setConnected(false);
          LSocket = null;
          LSchedule();
        };
      } catch (E) {
        // Anlık bildirim kapalı (503) ya da ağ hatası: sessizce yeniden denenir.
        log.warn('realtime ticket failed', { error: String(E) });
        LSchedule();
      }
    }

    LConnect();
    return () => {
      LStopped = true;
      clearTimeout(LRetry);
      clearInterval(LPing);
      if (LSocket) {
        LSocket.onclose = null;
        LSocket.close();
      }
      setConnected(false);
    };
  }, [status, authorizedRequest, emit]);

  const subscribe = useCallback((AListener: Listener) => {
    listeners.current.add(AListener);
    return () => {
      listeners.current.delete(AListener);
    };
  }, []);

  const value = useMemo(() => ({ connected, subscribe, publish: emit }), [connected, subscribe, emit]);
  return <RealtimeContext.Provider value={value}>{children}</RealtimeContext.Provider>;
}

export function useRealtime(): RealtimeContextValue {
  const LValue = useContext(RealtimeContext);
  if (!LValue) throw new Error('useRealtime must be used inside RealtimeProvider');
  return LValue;
}

/**
 * Ekranın yenileme kancası: verilen olaylardan biri gelince (ve her bağlantıda) AReload çağrılır; soket kapalıyken
 * AFallbackMs aralıkla yenilenir.
 */
export function useRealtimeReload(AKinds: RealtimeEvent['kind'][], AReload: (AEvent: RealtimeEvent | null) => void, AFallbackMs = 60000) {
  const { connected, subscribe } = useRealtime();
  const reloadRef = useRef(AReload);
  reloadRef.current = AReload;
  const kindsKey = AKinds.join(',');

  useEffect(() => {
    const LKinds = new Set(kindsKey.split(','));
    return subscribe((E) => {
      if (E.kind === 'connected' || LKinds.has(E.kind)) reloadRef.current(E);
    });
  }, [subscribe, kindsKey]);

  useEffect(() => {
    if (connected || AFallbackMs <= 0) return;
    const LTimer = setInterval(() => reloadRef.current(null), AFallbackMs);
    return () => clearInterval(LTimer);
  }, [connected, AFallbackMs]);
}
