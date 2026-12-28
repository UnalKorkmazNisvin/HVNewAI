// İstemci ayarları. Değerler derleme anında .env dosyasından gelir (bkz. .env.example).

function withTrailingSlash(AValue: string): string {
  return AValue.endsWith('/') ? AValue : AValue + '/';
}

export const apiConfig = {
  /** HVApiServer taban adresi, ör. "/hv/api/" ya da "https://api.ornek.com/hv/api/". */
  baseUrl: withTrailingSlash(import.meta.env.VITE_HV_API_BASE ?? '/hv/api/'),
  /** Tek isteğin zaman aşımı (ms). */
  timeoutMs: Number(import.meta.env.VITE_HV_API_TIMEOUT ?? 20000),
  /** AuthService.TLoginRequest.ClientType: 1 masaüstü, 2 web, 3 mobil. */
  clientType: 2,
  /** Otel portalı derlemesi (portal/vite.config.ts): girişte Portal gönderilir, oturum anahtarları ayrılır. */
  portal: import.meta.env.VITE_HV_PORTAL === '1',
} as const;
