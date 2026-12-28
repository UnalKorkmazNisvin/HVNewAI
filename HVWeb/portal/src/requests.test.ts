import { describe, expect, it, vi } from 'vitest';
import { ApiError, C_CODE_NETWORK } from '../../src/api/http';
import { browserLanguage, C_TEXTS, errorText } from './texts';
import {
  confirmAnswer,
  dateText,
  paxText,
  rejectAnswer,
  requestsApi,
  statusText,
  timeText,
  typeText,
  type PortalRequest,
  type RequestFilter,
} from './requests';

const C_ROW = { confirmationID: 7, rowVersion: 3, adult: 2, child: 1, infant: null } as PortalRequest;
const C_FILTER: RequestFilter = { view: 'waiting', hotelID: 0, search: ' Yılmaz ', arrivalFrom: '', arrivalTo: '2027-05-01', page: 2 };

describe('requestsApi', () => {
  it('boş tarihi null, aramayı kırpılmış gönderir; toplamı ilk satırdan alır', async () => {
    const LRequest = vi.fn().mockResolvedValue({ items: [{ totalCount: 81 }] });
    const LResult = await requestsApi(LRequest).list(C_FILTER, 'TR');
    expect(LResult.total).toBe(81);
    expect(LRequest.mock.calls[0][0]).toBe('hotel/confirmations/list');
    expect(LRequest.mock.calls[0][1].body).toMatchObject({ search: 'Yılmaz', arrivalFrom: null, arrivalTo: '2027-05-01', page: 2, language: 'TR' });
  });

  it('satır yoksa toplam sıfırdır', async () => {
    expect((await requestsApi(vi.fn().mockResolvedValue({ items: [] })).list(C_FILTER, 'EN')).total).toBe(0);
  });
});

describe('cevaplar', () => {
  it('okunan satır sürümünü taşır', () => {
    expect(confirmAnswer(C_ROW, ' A12 ')).toEqual({ confirmationID: 7, rowVersion: 3, isConfirmed: true, confirmationNo: 'A12' });
    expect(rejectAnswer(C_ROW, ' Dolu ')).toEqual({ confirmationID: 7, rowVersion: 3, isConfirmed: false, reason: 'Dolu' });
  });
});

describe('biçimler', () => {
  it('tarih saat dilimine çevrilmez', () => {
    expect(dateText('2027-05-01')).toBe('01.05.2027');
    expect(dateText('2027-05-01T00:00:00Z')).toBe('01.05.2027');
    expect(dateText(null)).toBe('');
  });

  it('zaman kullanıcının saatiyle gösterilir', () => {
    const LLocal = new Date(2027, 4, 1, 14, 5);
    expect(timeText(LLocal.toISOString())).toBe('01.05.2027 14:05');
    expect(timeText('bozuk')).toBe('');
  });

  it('kişi, tür ve durum', () => {
    expect(paxText(C_ROW)).toBe('2+1+0');
    expect(paxText({ ...C_ROW, adult: null })).toBe('');
    expect(typeText(3, C_TEXTS.TR)).toBe('İptal');
    expect(statusText(2, C_TEXTS.EN)).toBe('Confirmed');
    expect(statusText(9, C_TEXTS.EN)).toBe('');
  });
});

describe('metinler', () => {
  it('iki dilde de boş metin yok', () => {
    expect(Object.keys(C_TEXTS.TR).sort()).toEqual(Object.keys(C_TEXTS.EN).sort());
    expect([...Object.values(C_TEXTS.TR), ...Object.values(C_TEXTS.EN)].every((L) => L.trim() !== '')).toBe(true);
  });

  it('tarayıcı dili', () => {
    expect(browserLanguage('tr-TR')).toBe('TR');
    expect(browserLanguage('de-DE')).toBe('EN');
  });

  it('sunucu hatası portalın dilinde gösterilir', () => {
    expect(errorText(new ApiError(401, 'X', 'Invalid'), C_TEXTS.TR, 'login')).toBe(C_TEXTS.TR.errorLogin);
    expect(errorText(new ApiError(401, 'X', 'Invalid'), C_TEXTS.TR, 'password')).toBe(C_TEXTS.TR.errorPassword);
    expect(errorText(new ApiError(400, 'X', 'must be at least 10 characters'), C_TEXTS.TR, 'password')).toBe('Yeni parola en az 10 karakter olmalı.');
    expect(errorText(new ApiError(400, 'X', 'too easy to guess'), C_TEXTS.TR, 'setPassword')).toBe(C_TEXTS.TR.passwordTooWeak);
    expect(errorText(new ApiError(422, 'X', 'x'), C_TEXTS.TR, 'link')).toBe(C_TEXTS.TR.errorNoMail);
    expect(errorText(new ApiError(422, 'X', 'x'), C_TEXTS.TR, 'answer')).toBe(C_TEXTS.TR.errorConfirmed);
    expect(errorText(new ApiError(409, 'X', 'Changed'), C_TEXTS.EN, 'answer')).toBe(C_TEXTS.EN.errorChanged);
    expect(errorText(new ApiError(0, C_CODE_NETWORK, 'x'), C_TEXTS.EN, 'load')).toBe(C_TEXTS.EN.errorNetwork);
    expect(errorText(new Error('x'), C_TEXTS.EN, 'load')).toBe(C_TEXTS.EN.errorUnexpected);
  });
});
