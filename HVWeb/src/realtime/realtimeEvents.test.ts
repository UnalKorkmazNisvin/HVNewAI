import { describe, expect, it } from 'vitest';
import { parseRealtimeMessage, reconnectDelayMs, socketUrl } from './realtimeEvents';

describe('realtime events', () => {
  it('parses known server events only', () => {
    expect(parseRealtimeMessage('{"type":"message","channelId":4,"messageId":90,"senderId":7}')).toEqual({ kind: 'message', channelId: 4, messageId: 90, senderId: 7 });
    expect(parseRealtimeMessage('{"type":"notification"}')).toMatchObject({ kind: 'notification', channelId: 0 });
    expect(parseRealtimeMessage('{"type":"pong"}')).toBeNull();
    expect(parseRealtimeMessage('not json')).toBeNull();
  });

  it('builds the socket url from the REST base', () => {
    expect(socketUrl('/hv/api/', 'http://localhost:5173/module/1', 'abc')).toBe('ws://localhost:5173/hv/api/realtime/ws?ticket=abc');
    expect(socketUrl('https://api.example.com/hv/api', 'https://app.example.com/', 't')).toBe('wss://api.example.com/hv/api/realtime/ws?ticket=t');
  });

  it('backs off and stays at the last delay', () => {
    expect(reconnectDelayMs(0)).toBe(2000);
    expect(reconnectDelayMs(9)).toBe(60000);
  });
});
