// Tarayıcı logu. Üretimde debug satırları yazılmaz. Parola, token ve kişisel veri loglanmaz.

type LogData = Record<string, unknown>;

const C_DEBUG = import.meta.env.DEV;

export const log = {
  debug(AMessage: string, AData?: LogData): void {
    if (C_DEBUG) console.debug(`[HV] ${AMessage}`, AData ?? '');
  },
  info(AMessage: string, AData?: LogData): void {
    console.info(`[HV] ${AMessage}`, AData ?? '');
  },
  warn(AMessage: string, AData?: LogData): void {
    console.warn(`[HV] ${AMessage}`, AData ?? '');
  },
};
