// Seçim listeleri (masaüstü TLabelSets), izinli diller (TActiveLanguages) ve kaydın dil metinleri (TLanguageTexts).
// Saf fonksiyonlar; veriyi CatalogContext ilk gerektiğinde bir kez okur.
import type { EntityRow } from '../api/entities';

export interface LabelItem {
  captionId: number;
  code: string;
  /** Gösterilecek ad: kullanıcının dilindeki ad, yoksa İngilizcesi. */
  name: string;
  /** İngilizce ad (set adları gibi anahtar olarak kullanılan yerlerde çevirisi kullanılmaz). */
  nameEn: string;
  iconId: number;
  /** Caption'ın [Order] değeri (mesaj türünde mesajın Level değeri buradan gelir). */
  order: number;
}

/** Set adı (küçük harf) -> öğeler; set içindeki sıra sunucunun sırasıdır. */
export type LabelSets = Map<string, LabelItem[]>;

/** labelsets listesi ([system].[GetLabelSetList]): {"items":[{"GroupName":"Gender","CaptionID":..}, ...]}. */
export function parseLabelSets(AItems: EntityRow[]): LabelSets {
  const LResult: LabelSets = new Map();
  for (const LRow of AItems) {
    const LKey = String(LRow.GroupName ?? '').trim().toLowerCase();
    if (!LKey) continue;
    const LList = LResult.get(LKey) ?? [];
    LList.push({
      captionId: Number(LRow.CaptionID ?? 0),
      code: String(LRow.CaptionCode ?? ''),
      name: String(LRow.CaptionUser || LRow.CaptionName || LRow.CaptionCode || ''),
      nameEn: String(LRow.CaptionName ?? ''),
      iconId: Number(LRow.IconID ?? 0),
      order: Number(LRow.Order ?? 0),
    });
    LResult.set(LKey, LList);
  }
  return LResult;
}

/** Virgülle ayrılmış setlerin öğeleri (masaüstü TEntityLookups: "Set1,Set2"). Gönderilen değer CaptionID'dir. */
export function labelSetItems(ASets: LabelSets, ASetNames: string): LabelItem[] {
  return ASetNames
    .split(',')
    .map((N) => N.trim().toLowerCase())
    .filter(Boolean)
    .flatMap((N) => ASets.get(N) ?? []);
}

export interface ActiveLanguage {
  code: string;
  name: string;
}

export const C_TYPE_LANGUAGES = 1118;
const C_LEVEL_ALLOWED = 1;

/** geographics (GeographicType 1118) satırlarından izinli diller (Level = 1), TransferOrder sırasıyla. */
export function parseActiveLanguages(AItems: EntityRow[]): ActiveLanguage[] {
  return AItems
    .filter((R) => Number(R.Level) === C_LEVEL_ALLOWED)
    .map((R, I) => ({
      code: String(R.GeographicCode ?? '').trim().toUpperCase(),
      name: String(R.NameUser || R.NameEN || ''),
      order: Number(R.TransferOrder ?? 0),
      index: I,
    }))
    .filter((L) => L.code.length === 2 || L.code.length === 3)
    .sort((A, B) => A.order - B.order || A.index - B.index)
    .map(({ code, name }) => ({ code, name }));
}

/** Kayıttaki metin JSON'u ({"names":[{"code":"DE","name":".."}]}; NamesJson ve HintsJson aynı biçim) -> kod -> metin. */
export function parseTexts(AJson: unknown): Map<string, string> {
  const LResult = new Map<string, string>();
  if (typeof AJson !== 'string' || AJson.trim() === '') return LResult;
  try {
    const LRoot = JSON.parse(AJson) as { names?: Array<{ code?: string; name?: string }> };
    for (const LItem of LRoot?.names ?? []) {
      if (LItem?.code) LResult.set(LItem.code.toUpperCase(), LItem.name ?? '');
    }
  } catch {
    // Bozuk JSON: metin yokmuş gibi davranılır.
  }
  return LResult;
}

/** Sunucuya gidecek biçim: her izinli dil için [{"code":"EN","name":".."}, ...]; boş metin o dili siler. */
export function textsToJson(ALanguages: ActiveLanguage[], ATexts: Map<string, string>): string {
  return JSON.stringify(ALanguages.map((L) => ({ code: L.code, name: (ATexts.get(L.code) ?? '').trim() })));
}
