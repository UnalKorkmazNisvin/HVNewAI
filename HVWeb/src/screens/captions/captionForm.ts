// Caption / mesaj giriş formunun saf mantığı (masaüstü TfrmCaptionEdit): ön değerler, doğrulama, istek gövdesi.
import type { EntityRow } from '../../api/entities';
import type { LabelItem } from '../../lib/referenceData';

export const C_CAPTION_TYPE_LABEL = 1003;
export const C_CAPTION_TYPE_MESSAGE = 1005;
/** Reference alanının seti: caption'da form tipi, mesajda mesaj tipi. */
export const C_SET_LABEL_TYPES = 'LabelTypes';
export const C_SET_MESSAGE_TYPES = 'MessageTypes';
/** "Label sets" listesinin seçenekleri bu setteki İngilizce adlardır. */
export const C_SET_LABEL_SETS = 'LabelSets';

const C_SET_SEPARATOR = ',';
const C_NEW_CATEGORY = 1;
export const C_MAX_LEVEL = 255;
export const C_MAX_SMALLINT = 32767;
const C_MAX_TINYINT = 255;
const C_MAX_INT = 2147483647;
const C_MAX_LABEL_SETS = 400;
const C_MAX_GROUP_CODE = 20;
const C_MAX_HINT = 4000;

export interface CaptionValues {
  NameEN: string;
  NameTR: string;
  NameUser: string;
  HintEN: string;
  HintTR: string;
  HintUser: string;
  IconID: string;
  Level: string;
  GroupCode: string;
  Group: string;
  Lines: string;
  Order: string;
  Category: string;
  TruvaID: string;
  ReferenceID: string;
  LabelSets: string[];
  Status: boolean;
  IsGroup: boolean;
  IsDefault: boolean;
  IsSpecial: boolean;
}

export interface NewCaptionSeed {
  group: number;
  lines: number;
  /** Listede grubun son kaydı (captions/item): sıra +1, ikon, reference ve mesajda Level ondan gelir. */
  source: EntityRow | null;
}

const str = (AValue: unknown) => (AValue === null || AValue === undefined ? '' : String(AValue));
const num = (AValue: unknown) => {
  const LValue = Number(AValue ?? 0);
  return Number.isFinite(LValue) ? LValue : 0;
};
const bool = (AValue: unknown) => AValue === true || AValue === 1 || AValue === '1' || AValue === 'true';

export function isMessageType(ACaptionType: number): boolean {
  return ACaptionType === C_CAPTION_TYPE_MESSAGE;
}

/** Kullanıcının dili EN ve TR dışındaysa o dilin alanları da gösterilir. */
export function hasUserLanguage(ALanguage: string): boolean {
  const LCode = ALanguage.toUpperCase();
  return LCode !== '' && LCode !== 'EN' && LCode !== 'TR';
}

export function splitLabelSets(AText: unknown): string[] {
  return str(AText)
    .split(C_SET_SEPARATOR)
    .map((N) => N.trim())
    .filter(Boolean);
}

/** Kayıttaki değerler (captions/item yanıtı). */
export function valuesFromItem(AItem: EntityRow): CaptionValues {
  return {
    NameEN: str(AItem.NameEN),
    NameTR: str(AItem.NameTR),
    NameUser: str(AItem.NameUser),
    HintEN: str(AItem.HintEN),
    HintTR: str(AItem.HintTR),
    HintUser: str(AItem.HintUser),
    IconID: String(num(AItem.IconID)),
    Level: String(num(AItem.Level)),
    GroupCode: str(AItem.GroupCode),
    Group: String(num(AItem.Group)),
    Lines: String(num(AItem.Lines)),
    Order: String(num(AItem.Order)),
    Category: String(num(AItem.Category)),
    TruvaID: String(num(AItem.TruvaID)),
    ReferenceID: String(num(AItem.ReferenceID)),
    LabelSets: splitLabelSets(AItem.LabelSets),
    Status: num(AItem.Status) !== 0,
    IsGroup: bool(AItem.IsGroup),
    IsDefault: bool(AItem.IsDefault),
    IsSpecial: bool(AItem.IsSpecial),
  };
}

/**
 * Yeni kayıt: açıldığı listenin grubunda başlar; grubun son kaydı varsa sıra bir artar, ikon ve reference aynı
 * kalır, mesajda Level de (mesaj tipinden gelir). "All" seçiliyse grup / satır da o kayıttan alınır.
 */
export function newValues(ACaptionType: number, ASeed: NewCaptionSeed): CaptionValues {
  const LSource = ASeed.source;
  const LUseSourceGroup = ASeed.group <= 0 && ASeed.lines <= 0 && LSource !== null;
  return {
    NameEN: '',
    NameTR: '',
    NameUser: '',
    HintEN: '',
    HintTR: '',
    HintUser: '',
    IconID: String(LSource ? num(LSource.IconID) : 0),
    Level: String(LSource && isMessageType(ACaptionType) ? num(LSource.Level) : 0),
    GroupCode: '',
    Group: String(LUseSourceGroup ? num(LSource?.Group) : Math.max(ASeed.group, 0)),
    Lines: String(LUseSourceGroup ? num(LSource?.Lines) : Math.max(ASeed.lines, 0)),
    Order: String(LSource ? Math.min(num(LSource.Order) + 1, C_MAX_SMALLINT) : 0),
    Category: String(C_NEW_CATEGORY),
    TruvaID: '0',
    ReferenceID: String(LSource ? num(LSource.ReferenceID) : 0),
    LabelSets: [],
    Status: true,
    IsGroup: false,
    IsDefault: false,
    IsSpecial: false,
  };
}

/** "Label sets" seçenekleri: LabelSets setindeki İngilizce adlar + kayıtta yazılı olup sette olmayanlar, alfabetik. */
export function labelSetChoices(ASetItems: LabelItem[], ACurrent: string[]): string[] {
  const LNames = new Map<string, string>();
  for (const LName of [...ASetItems.map((I) => I.nameEn.trim()), ...ACurrent]) {
    if (LName && !LNames.has(LName.toLowerCase())) LNames.set(LName.toLowerCase(), LName);
  }
  return [...LNames.values()].sort((A, B) => A.localeCompare(B, 'en'));
}

function checkRange(ALabel: string, AText: string, AMax: number): string {
  const LValue = Number(AText.trim() === '' ? '0' : AText);
  if (!Number.isInteger(LValue) || LValue < 0 || LValue > AMax) return `${ALabel} must be a number between 0 and ${AMax}.`;
  return '';
}

/** Masaüstündeki denetimler; son söz sunucunundur. Boş dizi = geçerli. */
export function validateCaption(AValues: CaptionValues, ACaptionType: number): string {
  if (AValues.NameEN.trim() === '') return 'The English name is required.';
  const LChecks: Array<[string, string, number]> = [
    ['Level', AValues.Level, C_MAX_LEVEL],
    ['Group', AValues.Group, C_MAX_SMALLINT],
    ['Line', AValues.Lines, C_MAX_SMALLINT],
    ['Order', AValues.Order, C_MAX_SMALLINT],
    ['Category', AValues.Category, C_MAX_TINYINT],
    ['Truva ID', AValues.TruvaID, C_MAX_INT],
    ['Icon no', AValues.IconID, C_MAX_INT],
  ];
  for (const [LLabel, LText, LMax] of LChecks) {
    const LMessage = checkRange(LLabel, LText, LMax);
    if (LMessage) return LMessage;
  }
  if (AValues.GroupCode.trim().length > C_MAX_GROUP_CODE) return `Group code can be at most ${C_MAX_GROUP_CODE} characters.`;
  if ([AValues.HintEN, AValues.HintTR, AValues.HintUser].some((H) => H.length > C_MAX_HINT)) return 'Hint text is too long.';
  if (!isMessageType(ACaptionType) && AValues.LabelSets.join(C_SET_SEPARATOR).length > C_MAX_LABEL_SETS) {
    return `Too many label sets are selected (the names can be at most ${C_MAX_LABEL_SETS} characters in total).`;
  }
  return '';
}

/**
 * captions/create | update gövdesi (TCaptionUpdateRequest). UserID / UserTerminal gönderilmez: sunucu oturumdan
 * alır. Dil metinleri yalnızca dil detayları değiştiyse eklenir; yoksa sunucu diğer dillere dokunmaz.
 */
export function buildCaptionBody(
  ACaptionId: number,
  ACaptionType: number,
  ALanguage: string,
  AValues: CaptionValues,
  ATexts: { names: string; hints: string } | null,
): EntityRow {
  const LInt = (AText: string) => Number(AText.trim() === '' ? '0' : AText);
  const LBody: EntityRow = {
    CaptionID: ACaptionId,
    CaptionType: ACaptionType,
    Language: ALanguage.toUpperCase(),
    NameEN: AValues.NameEN.trim(),
    NameTR: AValues.NameTR.trim(),
    NameUser: AValues.NameUser.trim(),
    HintEN: AValues.HintEN.trim(),
    HintTR: AValues.HintTR.trim(),
    HintUser: AValues.HintUser.trim(),
    IconID: LInt(AValues.IconID),
    Level: LInt(AValues.Level),
    GroupCode: AValues.GroupCode.trim(),
    Group: LInt(AValues.Group),
    Lines: LInt(AValues.Lines),
    Order: LInt(AValues.Order),
    Category: LInt(AValues.Category),
    TruvaID: LInt(AValues.TruvaID),
    ReferenceID: LInt(AValues.ReferenceID),
    // Mesajlar hiçbir sete girmez.
    LabelSets: isMessageType(ACaptionType) ? '' : AValues.LabelSets.join(C_SET_SEPARATOR),
    Status: AValues.Status ? 1 : 0,
    IsGroup: AValues.IsGroup,
    IsDefault: AValues.IsDefault,
    IsSpecial: AValues.IsSpecial,
  };
  if (ATexts) {
    LBody.NamesJson = ATexts.names;
    LBody.HintsJson = ATexts.hints;
  }
  return LBody;
}
