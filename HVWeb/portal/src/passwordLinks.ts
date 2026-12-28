import { request } from '../../src/api/http';
import type { Language } from './texts';

/** Adrese tek kullanımlık bağlantı ister. Sunucunun cevabı adresin kayıtlı olup olmadığını belli etmez. */
export function requestLink(AEmail: string, ALanguage: Language): Promise<void> {
  return request<void>('auth/portal-link', { method: 'POST', body: { Email: AEmail, Language: ALanguage } });
}

export function setPassword(AToken: string, ANewPassword: string): Promise<void> {
  return request<void>('auth/portal-password', { method: 'POST', body: { Token: AToken, NewPassword: ANewPassword } });
}
