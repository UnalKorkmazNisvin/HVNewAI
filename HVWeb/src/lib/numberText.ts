// Kullanıcının yazdığı ondalıklı sayı; kural masaüstüyle aynıdır (HVDesktop uNumberText.pas). Ondalık ayırıcı nokta da
// virgül de olabilir; binlik ayırıcı yalnızca anlamı kesinse okunur: 1.234,50 ve 1.234.567. Tek ayırıcıdan sonra tam üç
// rakam varsa (1.500) sayı bin beş yüz de bir buçuk da olabilir: okunmaz, hangisi olduğu sorulur. 0.125 ve 1500.250
// böyle değildir.

const C_AMBIGUOUS = /^[-+]?[1-9]\d{0,2}[.,]\d{3}$/;
/** İlk grup 1 - 3, sonrakiler tam 3 rakamdır. */
const C_GROUPED_BY_POINT = /^\d{1,3}(\.\d{3})*$/;
const C_GROUPED_BY_COMMA = /^\d{1,3}(,\d{3})*$/;
const C_DIGITS = /^\d*$/;

/** İki türlü okunabilen metin: 1.500, 125,000. */
export const isAmbiguousNumber = (AText: string): boolean => C_AMBIGUOUS.test(AText.trim());

/** Metnin sayı değeri; boş, hatalı ya da iki türlü okunabiliyorsa null. */
export function parseNumber(AText: string): number | null {
  const LText = AText.trim();
  if (isAmbiguousNumber(LText)) return null;
  const LUnsigned = LText.replace(/^[-+]/, '');
  const LPoint = LUnsigned.lastIndexOf('.');
  const LComma = LUnsigned.lastIndexOf(',');
  let LDecimalAt = Math.max(LPoint, LComma);
  let LGroup = '';
  if (LPoint >= 0 && LComma >= 0) {
    // İkisi de varsa sondaki ondalık, öteki binlik ayırıcıdır.
    LGroup = LPoint > LComma ? ',' : '.';
  } else if (LDecimalAt >= 0 && LUnsigned.indexOf(LUnsigned[LDecimalAt]) !== LDecimalAt) {
    // Aynı ayırıcı birden çoksa hepsi binliktir.
    LGroup = LUnsigned[LDecimalAt];
    LDecimalAt = -1;
  }
  let LWhole = LDecimalAt >= 0 ? LUnsigned.slice(0, LDecimalAt) : LUnsigned;
  const LFraction = LDecimalAt >= 0 ? LUnsigned.slice(LDecimalAt + 1) : '';
  if (LGroup !== '') {
    if (!(LGroup === '.' ? C_GROUPED_BY_POINT : C_GROUPED_BY_COMMA).test(LWhole)) return null;
    LWhole = LWhole.split(LGroup).join('');
  }
  if (LWhole + LFraction === '' || !C_DIGITS.test(LWhole) || !C_DIGITS.test(LFraction)) return null;
  const LValue = Number(`${LWhole || '0'}.${LFraction || '0'}`);
  return LText.startsWith('-') && LValue !== 0 ? -LValue : LValue;
}

/** Kutuda gösterilecek metin: ANumber sunucu biçimindedir (nokta). 1.125, geri okunabilsin diye 1.1250 yazılır. */
export const entryText = (ANumber: string): string => (isAmbiguousNumber(ANumber) ? `${ANumber}0` : ANumber);

/** Okunamayan metnin hatası: iki türlü okunabiliyorsa nasıl yazılacağı, değilse ADefault. */
export function numberError(AText: string, ADefault: string): string {
  const LText = AText.trim();
  return isAmbiguousNumber(LText) ? `"${LText}" can be read in two ways. Write ${LText.replace(/[.,]/, '')} or ${LText}0.` : ADefault;
}
