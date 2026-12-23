import { apiConfig } from './config';
import { log } from '../lib/log';

/**
 * Sunucu hata gövdesi: {"error":{"code":"<CaptionID|kod>","message":"<metin>"}} (uApiErrorMapper).
 * status 0: ağ hatası ya da zaman aşımı (sunucuya ulaşılamadı).
 */
export class ApiError extends Error {
  readonly status: number;
  readonly code: string;

  constructor(AStatus: number, ACode: string, AMessage: string) {
    super(AMessage);
    this.name = 'ApiError';
    this.status = AStatus;
    this.code = ACode;
  }

  get isUnauthorized(): boolean {
    return this.status === 401;
  }
}

export const C_CODE_TIMEOUT = 'Timeout';
export const C_CODE_NETWORK = 'NetworkError';

export interface RequestOptions {
  method?: 'GET' | 'POST' | 'PUT' | 'DELETE';
  body?: unknown;
  /** İkili gövde (dosya yükleme); doluysa body yerine application/octet-stream gönderilir. */
  rawBody?: Blob;
  /** 'blob': yanıt dosyadır (dosya indirme); varsayılan JSON. */
  responseType?: 'json' | 'blob';
  query?: Record<string, string | number | undefined>;
  /** Access token; verilirse Authorization: Bearer başlığı eklenir. */
  token?: string;
  signal?: AbortSignal;
  timeoutMs?: number;
}

function buildUrl(APath: string, AQuery?: RequestOptions['query']): string {
  const LUrl = apiConfig.baseUrl + APath.replace(/^\//, '');
  if (!AQuery) return LUrl;
  const LParams = new URLSearchParams();
  for (const [LKey, LValue] of Object.entries(AQuery)) {
    if (LValue !== undefined && LValue !== '') LParams.set(LKey, String(LValue));
  }
  const LText = LParams.toString();
  return LText ? `${LUrl}?${LText}` : LUrl;
}

async function readError(AResponse: Response): Promise<ApiError> {
  let LCode = `Http${AResponse.status}`;
  let LMessage = AResponse.statusText || 'Request failed.';
  try {
    const LBody = (await AResponse.json()) as { error?: { code?: string; message?: string } };
    if (LBody?.error) {
      LCode = LBody.error.code || LCode;
      LMessage = LBody.error.message || LMessage;
    }
  } catch {
    // Gövde JSON değil (ör. proxy'nin HTML hata sayfası): durum metni yeterli.
  }
  return new ApiError(AResponse.status, LCode, LMessage);
}

/**
 * Tek HTTP isteği: zaman aşımı, JSON gövde, hata gövdesinin ApiError'a çevrilmesi ve loglama.
 * Token yenileme burada değil, AuthContext'teki authorizedRequest'tedir.
 */
export async function request<T>(APath: string, AOptions: RequestOptions = {}): Promise<T> {
  const LMethod = AOptions.method ?? 'GET';
  const LUrl = buildUrl(APath, AOptions.query);
  const LTimeout = new AbortController();
  const LTimer = setTimeout(() => LTimeout.abort(), AOptions.timeoutMs ?? apiConfig.timeoutMs);
  const LSignal = AOptions.signal ? AbortSignal.any([AOptions.signal, LTimeout.signal]) : LTimeout.signal;

  const LHeaders: Record<string, string> = { Accept: AOptions.responseType === 'blob' ? '*/*' : 'application/json' };
  if (AOptions.rawBody) LHeaders['Content-Type'] = 'application/octet-stream';
  else if (AOptions.body !== undefined) LHeaders['Content-Type'] = 'application/json';
  if (AOptions.token) LHeaders.Authorization = `Bearer ${AOptions.token}`;

  const LStarted = performance.now();
  let LResponse: Response;
  try {
    LResponse = await fetch(LUrl, {
      method: LMethod,
      headers: LHeaders,
      body: AOptions.rawBody ?? (AOptions.body !== undefined ? JSON.stringify(AOptions.body) : undefined),
      signal: LSignal,
    });
  } catch (E) {
    // Çağıranın iptali (sayfadan çıkış) hata sayılmaz, olduğu gibi yükselir.
    if (AOptions.signal?.aborted) throw E;
    if (LTimeout.signal.aborted) {
      log.warn('api timeout', { method: LMethod, path: APath });
      throw new ApiError(0, C_CODE_TIMEOUT, 'The server did not respond in time.');
    }
    log.warn('api network error', { method: LMethod, path: APath, error: String(E) });
    throw new ApiError(0, C_CODE_NETWORK, 'Cannot reach the server.');
  } finally {
    clearTimeout(LTimer);
  }

  const LElapsed = Math.round(performance.now() - LStarted);
  if (!LResponse.ok) {
    const LError = await readError(LResponse);
    // Gövde ve token loglanmaz; yalnızca yol, durum ve kod.
    log.warn('api error', { method: LMethod, path: APath, status: LError.status, code: LError.code, ms: LElapsed });
    throw LError;
  }
  log.debug('api ok', { method: LMethod, path: APath, status: LResponse.status, ms: LElapsed });

  if (LResponse.status === 204) return undefined as T;
  if (AOptions.responseType === 'blob') return (await LResponse.blob()) as T;
  const LText = await LResponse.text();
  return (LText ? JSON.parse(LText) : undefined) as T;
}
