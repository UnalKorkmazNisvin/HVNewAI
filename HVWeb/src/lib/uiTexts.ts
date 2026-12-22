// Arayüz metinlerinin kullanıcı dilindeki karşılıkları (masaüstü TLocalizer / uCaptionSync). Kaynak sunucudaki
// caption setidir (GET captions?Language=..). Kodda numarası olmayan metinler (ör. genel kayıt formunun alan
// başlıkları) önce masaüstünün o metin için kullandığı CaptionID ile (captionIds), yoksa İngilizce metniyle eşlenir: aynı İngilizce metne sahip label kayıtlarından numarası en küçüğü geçerlidir.

import { C_CAPTION_IDS } from './captionIds';

/** Normalleştirilmiş İngilizce metin → kullanıcı dilindeki metin. */
export type UiTexts = Map<string, string>;

const C_CAPTION_TYPE_LABEL = 1003;
const C_CAPTION_TYPE_MESSAGE = 1005;
const C_COL_ID = 0;
const C_COL_TYPE = 1;
const C_COL_NAME_EN = 4;
const C_COL_NAME_USER = 5;

/** Büyük / küçük harf, kısayol işareti (&) ve fazla boşluk eşlemeyi bozmaz. */
function normalize(AText: string): string {
  return AText.replace(/&/g, '').replace(/\s+/g, ' ').trim().toLowerCase();
}

/** Caption setinin items dizisinden sözlük kurar: label (1003) ve mesaj (1005) kayıtları, çevirisi olanlar. */
export function parseUiTexts(AResponse: unknown): UiTexts {
  const LTexts: UiTexts = new Map();
  const LItems = (AResponse as { items?: unknown } | null)?.items;
  if (!Array.isArray(LItems)) return LTexts;
  // Önce label (1003) kayıtları, sonra sistem mesajları (1005); her grupta numarası küçük olan geçerlidir.
  const LRank = (R: unknown[]) => (Number(R[C_COL_TYPE]) === C_CAPTION_TYPE_LABEL ? 0 : 1);
  const LRows = LItems.filter(
    (R): R is unknown[] => Array.isArray(R) && [C_CAPTION_TYPE_LABEL, C_CAPTION_TYPE_MESSAGE].includes(Number(R[C_COL_TYPE])),
  );
  LRows.sort((A, B) => LRank(A) - LRank(B) || Number(A[C_COL_ID]) - Number(B[C_COL_ID]));
  const userText = (R: unknown[]) => String(R[C_COL_NAME_USER] ?? '').replace(/&/g, '').trim();
  // Masaüstünün eşlemesi önceliklidir; kaydın çevirisi yoksa metin eşlemesine kalır.
  const LById = new Map(LRows.map((R) => [Number(R[C_COL_ID]), userText(R)]));
  for (const [LKey, LId] of Object.entries(C_CAPTION_IDS)) {
    const LUser = LById.get(LId);
    if (LUser) LTexts.set(LKey, LUser);
  }
  for (const R of LRows) {
    const LKey = normalize(String(R[C_COL_NAME_EN] ?? ''));
    const LUser = userText(R);
    if (LKey !== '' && LUser !== '' && !LTexts.has(LKey)) LTexts.set(LKey, LUser);
  }
  return LTexts;
}

// Sonda parantez içindeki ek (dil kodu vb.) sözlükte aranmaz: "Name (EN)" -> "İsim (EN)".
const C_PAREN_SUFFIX = /^(.*\S)(\s*\([^()]*\))$/;

/** İngilizce metnin kullanıcı dilindeki karşılığı; yoksa metnin kendisi. */
export function uiText(ATexts: UiTexts, AEnglish: string): string {
  const LFull = ATexts.get(normalize(AEnglish));
  if (LFull !== undefined) return LFull;
  const LParts = C_PAREN_SUFFIX.exec(AEnglish);
  const LBase = LParts ? ATexts.get(normalize(LParts[1])) : undefined;
  return LParts && LBase !== undefined ? LBase + LParts[2] : AEnglish;
}
