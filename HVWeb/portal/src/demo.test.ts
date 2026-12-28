import { describe, expect, it } from 'vitest';
import { C_DEMO_EMAIL, C_DEMO_PASSWORD, createDemoApi } from '../demo/api';

const C_AUTH = 'Bearer demo';

describe('deneme sunucusu', () => {
  it('parolayı bağlantıyla değiştirir, bağlantı bir kez geçer', () => {
    const LLog: string[] = [];
    const LApi = createDemoApi((L) => LLog.push(L));
    LApi('auth/portal-link', { Email: C_DEMO_EMAIL }, '');
    const LToken = LLog[0].split('/').pop();
    expect(LApi('auth/portal-password', { Token: LToken, NewPassword: '1234567890' }, '').status).toBe(400);
    expect(LApi('auth/portal-password', { Token: LToken, NewPassword: 'mavi-tekne-42' }, '').status).toBe(204);
    expect(LApi('auth/portal-password', { Token: LToken, NewPassword: 'mavi-tekne-43' }, '').status).toBe(410);
    expect(LApi('auth/login', { UserName: C_DEMO_EMAIL, Password: C_DEMO_PASSWORD }, '').status).toBe(401);
    expect(LApi('auth/login', { UserName: C_DEMO_EMAIL, Password: 'mavi-tekne-42' }, '').status).toBe(200);
  });

  it('cevabı yazar, eski satır sürümünü ve teyitlinin reddini kabul etmez', () => {
    const LApi = createDemoApi(() => undefined);
    const LAnswer = (AVersion: number, AIsConfirmed: boolean) =>
      LApi('hotel/confirmations/answer', { answers: [{ confirmationID: 1001, rowVersion: AVersion, isConfirmed: AIsConfirmed }] }, C_AUTH).status;
    expect(LApi('hotel/me', {}, '').status).toBe(401);
    expect(LAnswer(1, true)).toBe(200);
    expect(LAnswer(1, true)).toBe(409);
    expect(LAnswer(2, false)).toBe(422);
  });
});
