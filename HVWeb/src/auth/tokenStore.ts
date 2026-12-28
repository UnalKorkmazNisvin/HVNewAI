import { apiConfig } from '../api/config';

// Token saklama.
//  - Access token yalnızca bellekte durur (15 dk; sayfa yenilenince refresh ile yeniden alınır).
//  - Refresh token "Beni hatırla" işaretliyse localStorage'da, değilse sessionStorage'da (sekme kapanınca silinir).
// Not: Tarayıcı deposundaki refresh token XSS'e açıktır. Kalıcı çözüm sunucunun refresh token'ı
// HttpOnly + Secure + SameSite=Strict çerezle vermesidir (AuthService'te ayrı bir web akışı); o zaman bu
// birim yalnızca bellekteki access token'ı tutar.

// Portal HVWeb ile aynı kaynaktan sunulsa da oturumları karışmasın.
const C_PREFIX = apiConfig.portal ? 'hv.portal.' : 'hv.';
const C_KEY_REFRESH = `${C_PREFIX}refreshToken`;
const C_KEY_USER = `${C_PREFIX}lastUserName`;

let FAccessToken: string | null = null;

export const tokenStore = {
  get accessToken(): string | null {
    return FAccessToken;
  },

  set accessToken(AValue: string | null) {
    FAccessToken = AValue;
  },

  get refreshToken(): string | null {
    return sessionStorage.getItem(C_KEY_REFRESH) ?? localStorage.getItem(C_KEY_REFRESH);
  },

  saveRefreshToken(AValue: string, ARemember: boolean): void {
    this.clearRefreshToken();
    (ARemember ? localStorage : sessionStorage).setItem(C_KEY_REFRESH, AValue);
  },

  /** Yenilemede token döner; aynı depoda (hatırla / hatırlama) tutulur. */
  replaceRefreshToken(AValue: string): void {
    const LRemember = localStorage.getItem(C_KEY_REFRESH) !== null;
    this.saveRefreshToken(AValue, LRemember);
  },

  clearRefreshToken(): void {
    sessionStorage.removeItem(C_KEY_REFRESH);
    localStorage.removeItem(C_KEY_REFRESH);
  },

  clear(): void {
    FAccessToken = null;
    this.clearRefreshToken();
  },

  get lastUserName(): string {
    return localStorage.getItem(C_KEY_USER) ?? '';
  },

  set lastUserName(AValue: string) {
    localStorage.setItem(C_KEY_USER, AValue);
  },
};
