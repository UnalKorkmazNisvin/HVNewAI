import { apiConfig } from './config';
import { request } from './http';

/** AuthService.TLoginResponse */
export interface LoginResponse {
  AccessToken: string;
  RefreshToken: string;
  TokenType: string;
  /** Access token ömrü (saniye) */
  ExpiresIn: number;
  UsersID: number;
  LoginName: string;
  FullName: string;
  UserType: number;
  LevelID: number;
  LanguageCode: string;
  MustChangePassword: boolean;
}

/** Tarayıcıyı oturum listesinde ayırt etmek için kısa ad (ör. "Web - Chrome / Windows"). */
export function describeDevice(AUserAgent: string = navigator.userAgent): string {
  const LBrowser =
    /Edg\//.test(AUserAgent) ? 'Edge' :
    /Firefox\//.test(AUserAgent) ? 'Firefox' :
    /Chrome\//.test(AUserAgent) ? 'Chrome' :
    /Safari\//.test(AUserAgent) ? 'Safari' : 'Browser';
  const LOs =
    /Windows/.test(AUserAgent) ? 'Windows' :
    /Android/.test(AUserAgent) ? 'Android' :
    /iPhone|iPad/.test(AUserAgent) ? 'iOS' :
    /Mac OS X/.test(AUserAgent) ? 'macOS' :
    /Linux/.test(AUserAgent) ? 'Linux' : '';
  return `Web - ${LBrowser}${LOs ? ' / ' + LOs : ''}`;
}

export const authApi = {
  login(AUserName: string, APassword: string): Promise<LoginResponse> {
    return request<LoginResponse>('auth/login', {
      method: 'POST',
      body: {
        UserName: AUserName,
        Password: APassword,
        ClientType: apiConfig.clientType,
        DeviceName: describeDevice(),
        ...(apiConfig.portal ? { Portal: true } : {}),
      },
    });
  },

  refresh(ARefreshToken: string): Promise<LoginResponse> {
    return request<LoginResponse>('auth/refresh', { method: 'POST', body: { RefreshToken: ARefreshToken } });
  },

  logout(ARefreshToken: string): Promise<void> {
    return request<void>('auth/logout', { method: 'POST', body: { RefreshToken: ARefreshToken } });
  },

  changePassword(AToken: string, ACurrent: string, ANew: string): Promise<void> {
    return request<void>('auth/change-password', {
      method: 'POST',
      token: AToken,
      body: { CurrentPassword: ACurrent, NewPassword: ANew },
    });
  },
};
