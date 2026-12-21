// Anlık bildirim olayları (HVApiServer uRealtimeHub; masaüstü TRealtimeClient ile aynı anlam). Soketten yalnızca
// "yeniden çek" işareti gelir; veri her zaman REST'ten okunur.

export type RealtimeKind = 'message' | 'channel' | 'notification' | 'connected' | 'read';

export interface RealtimeEvent {
  kind: RealtimeKind;
  channelId: number;
  messageId: number;
  senderId: number;
}

/** Yeniden bağlanma aralıkları (saniye); son değer tekrarlanır. */
export const C_RECONNECT_DELAYS = [2, 5, 10, 30, 60];

const C_SERVER_KINDS: ReadonlySet<string> = new Set(['message', 'channel', 'notification']);

/** Sunucu mesajı ({"type":"message","channelId":..,"messageId":..,"senderId":..}); bilinmeyen tür null. */
export function parseRealtimeMessage(AText: string): RealtimeEvent | null {
  try {
    const LData = JSON.parse(AText) as Record<string, unknown>;
    const LType = String(LData?.type ?? '');
    if (!C_SERVER_KINDS.has(LType)) return null;
    return {
      kind: LType as RealtimeKind,
      channelId: Number(LData.channelId ?? 0) || 0,
      messageId: Number(LData.messageId ?? 0) || 0,
      senderId: Number(LData.senderId ?? 0) || 0,
    };
  } catch {
    return null;
  }
}

export function reconnectDelayMs(AAttempt: number): number {
  return C_RECONNECT_DELAYS[Math.min(AAttempt, C_RECONNECT_DELAYS.length - 1)] * 1000;
}

/** REST taban adresinden soket adresi: aynı sunucu ve yol, http -> ws, https -> wss. */
export function socketUrl(ABaseUrl: string, APageHref: string, ATicket: string): string {
  const LUrl = new URL(`${ABaseUrl.replace(/\/?$/, '/')}realtime/ws`, APageHref);
  LUrl.protocol = LUrl.protocol === 'https:' ? 'wss:' : 'ws:';
  LUrl.searchParams.set('ticket', ATicket);
  return LUrl.toString();
}
