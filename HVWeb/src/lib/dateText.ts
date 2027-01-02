// Tarihlerin ekrandaki metni ve kutuya yazılan tarihin okunması. Bir web sayfası Windows'un bölge ayarını göremez,
// tarayıcının dili ise bilgisayardan bilgisayara değişir (ABD biçimi buradan geliyordu); bu yüzden biçim her
// tarayıcıda gg.aa.yyyy'dir. Sunucuya giden ve sunucudan gelen değer yyyy-mm-dd kalır.

export const C_DATE_HINT = 'dd.mm.yyyy';
const C_MIN_YEAR = 1900;

const pad = (AValue: number) => String(AValue).padStart(2, '0');

/**
 * Baştan sona 'yyyy-mm-dd' ya da 'yyyy-mm-dd hh:nn[:ss]' (araya T de girebilir) olan metin 'dd.mm.yyyy [hh:nn[:ss]]'
 * olur; başka metin olduğu gibi döner, boş değer ''.
 */
export function showDate(AValue: unknown): string {
  const LText = AValue === null || AValue === undefined ? '' : String(AValue);
  const LMatch = /^(\d{4})-(\d{2})-(\d{2})(?:[ T](\d{2}:\d{2}(?::\d{2})?))?$/.exec(LText);
  if (!LMatch) return LText;
  return `${LMatch[3]}.${LMatch[2]}.${LMatch[1]}${LMatch[4] ? ` ${LMatch[4]}` : ''}`;
}

/** Yerel saatle 'dd.mm.yyyy hh:nn'. */
export function showDateTime(ADate: Date): string {
  return `${pad(ADate.getDate())}.${pad(ADate.getMonth() + 1)}.${ADate.getFullYear()} ${pad(ADate.getHours())}:${pad(ADate.getMinutes())}`;
}

/** Yazılan tarih -> 'yyyy-mm-dd': gün.ay.yıl (ayırıcı . / - olabilir) ya da yyyy-mm-dd; tarih değilse null. */
export function parseDate(AText: string): string | null {
  const LText = AText.trim();
  const LIso = /^(\d{4})-(\d{2})-(\d{2})$/.exec(LText);
  const LLocal = /^(\d{1,2})[./-](\d{1,2})[./-](\d{4})$/.exec(LText);
  const LParts = LIso ? [LIso[1], LIso[2], LIso[3]] : LLocal ? [LLocal[3], LLocal[2], LLocal[1]] : null;
  if (!LParts) return null;
  const [LYear, LMonth, LDay] = LParts.map(Number);
  const LDate = new Date(Date.UTC(LYear, LMonth - 1, LDay));
  if (LYear < C_MIN_YEAR || LDate.getUTCMonth() !== LMonth - 1 || LDate.getUTCDate() !== LDay) return null;
  return `${LYear}-${pad(LMonth)}-${pad(LDay)}`;
}

/** Yazılan saat -> 'hh:nn'; saat değilse null. */
export function parseTime(AText: string): string | null {
  const LMatch = /^([01]?\d|2[0-3]):([0-5]\d)$/.exec(AText.trim());
  return LMatch ? `${LMatch[1].padStart(2, '0')}:${LMatch[2]}` : null;
}
