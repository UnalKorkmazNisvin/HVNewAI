import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState, type ReactNode } from 'react';
import { authApi, type LoginResponse } from '../api/auth';
import { ApiError, request, type RequestOptions } from '../api/http';
import type { AuthorizedRequest } from '../api/entities';
import { tokenStore } from './tokenStore';
import { log } from '../lib/log';

export interface SessionUser {
  usersId: number;
  loginName: string;
  fullName: string;
  languageCode: string;
  mustChangePassword: boolean;
}

type AuthStatus = 'restoring' | 'signedOut' | 'signedIn';

interface AuthContextValue {
  status: AuthStatus;
  user: SessionUser | null;
  login(AUserName: string, APassword: string, ARemember: boolean): Promise<SessionUser>;
  logout(): Promise<void>;
  /** Parola değişince sunucu tüm oturumları kapatır; istemci de oturumu bırakır. */
  changePassword(ACurrent: string, ANew: string): Promise<void>;
  /** Access token ekler; 401'de bir kez yeniler ve isteği tekrarlar. */
  authorizedRequest: AuthorizedRequest;
}

const AuthContext = createContext<AuthContextValue | null>(null);

function toUser(AResponse: LoginResponse): SessionUser {
  return {
    usersId: AResponse.UsersID,
    loginName: AResponse.LoginName,
    fullName: AResponse.FullName,
    languageCode: AResponse.LanguageCode,
    mustChangePassword: AResponse.MustChangePassword,
  };
}

export function AuthProvider({ children }: { children: ReactNode }) {
  const [status, setStatus] = useState<AuthStatus>('restoring');
  const [user, setUser] = useState<SessionUser | null>(null);
  // Aynı anda düşen 401'ler tek bir refresh isteğini paylaşır (refresh token tek kullanımlıktır;
  // ikinci kullanım sunucuda oturum zincirini iptal eder).
  const refreshing = useRef<Promise<string> | null>(null);

  const applySession = useCallback((AResponse: LoginResponse) => {
    tokenStore.accessToken = AResponse.AccessToken;
    tokenStore.replaceRefreshToken(AResponse.RefreshToken);
    const LUser = toUser(AResponse);
    setUser(LUser);
    setStatus('signedIn');
    return LUser;
  }, []);

  const signOutLocally = useCallback(() => {
    tokenStore.clear();
    setUser(null);
    setStatus('signedOut');
  }, []);

  const refreshAccessToken = useCallback((): Promise<string> => {
    if (refreshing.current) return refreshing.current;
    const LRefresh = tokenStore.refreshToken;
    if (!LRefresh) return Promise.reject(new ApiError(401, 'NoSession', 'No session; please sign in again.'));

    refreshing.current = authApi
      .refresh(LRefresh)
      .then((AResponse) => {
        applySession(AResponse);
        return AResponse.AccessToken;
      })
      .catch((E: unknown) => {
        // Yalnızca sunucunun reddi oturumu kapatır; ağ hatasında token korunur, sonraki istek yeniden dener.
        if (E instanceof ApiError && E.status >= 400 && E.status < 500) {
          log.info('session expired');
          signOutLocally();
        }
        throw E;
      })
      .finally(() => {
        refreshing.current = null;
      });
    return refreshing.current;
  }, [applySession, signOutLocally]);

  const authorizedRequest = useCallback<AuthorizedRequest>(
    async <T,>(APath: string, AOptions: Omit<RequestOptions, 'token'> = {}): Promise<T> => {
      const LToken = tokenStore.accessToken ?? (await refreshAccessToken());
      try {
        return await request<T>(APath, { ...AOptions, token: LToken });
      } catch (E) {
        if (!(E instanceof ApiError) || !E.isUnauthorized) throw E;
        const LNewToken = await refreshAccessToken();
        return request<T>(APath, { ...AOptions, token: LNewToken });
      }
    },
    [refreshAccessToken],
  );

  // Açılışta saklı refresh token varsa oturumu sessizce geri yükle.
  useEffect(() => {
    if (!tokenStore.refreshToken) {
      setStatus('signedOut');
      return;
    }
    // Ağ hatasında da giriş ekranı gösterilir; token yalnızca sunucu reddederse silinir.
    refreshAccessToken().catch(() => setStatus('signedOut'));
  }, [refreshAccessToken]);

  const login = useCallback(
    async (AUserName: string, APassword: string, ARemember: boolean) => {
      const LResponse = await authApi.login(AUserName, APassword);
      tokenStore.saveRefreshToken(LResponse.RefreshToken, ARemember);
      tokenStore.lastUserName = ARemember ? AUserName : '';
      log.info('signed in', { usersId: LResponse.UsersID });
      return applySession(LResponse);
    },
    [applySession],
  );

  const logout = useCallback(async () => {
    const LRefresh = tokenStore.refreshToken;
    signOutLocally();
    if (LRefresh) {
      try {
        await authApi.logout(LRefresh);
      } catch (E) {
        // Yerel oturum zaten kapandı; sunucudaki kayıt süresi dolunca düşer.
        log.warn('logout failed', { error: String(E) });
      }
    }
  }, [signOutLocally]);

  const changePassword = useCallback(
    async (ACurrent: string, ANew: string) => {
      const LToken = tokenStore.accessToken ?? (await refreshAccessToken());
      await authApi.changePassword(LToken, ACurrent, ANew);
      signOutLocally();
    },
    [refreshAccessToken, signOutLocally],
  );

  const value = useMemo(
    () => ({ status, user, login, logout, changePassword, authorizedRequest }),
    [status, user, login, logout, changePassword, authorizedRequest],
  );

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth(): AuthContextValue {
  const LContext = useContext(AuthContext);
  if (!LContext) throw new Error('useAuth must be used inside AuthProvider.');
  return LContext;
}
