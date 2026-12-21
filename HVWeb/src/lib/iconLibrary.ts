// Kayıt ikonları (IconID): masaüstünün ikon paketi (HVDesktop/Assets/HVIcons.hvpack) derlemeden önce
// scripts/extract-icons.mjs ile public/hv-icons altına açılır. IconID ikonun paketteki sırasıdır
// (masaüstü TIconLibrary ile aynı); 0 "ikon yok" demektir.
import { log } from './log';

export const C_NO_ICON = 0;
const C_ICON_FOLDER = 'hv-icons/';
const C_INDEX_FILE = 'index.json';

let FNames: Promise<string[]> | undefined;

function folderUrl(): string {
  return `${import.meta.env.BASE_URL}${C_ICON_FOLDER}`;
}

/** İkonun SVG adresi; ikon yoksa boş. */
export function iconUrl(AIconID: number): string {
  return AIconID > C_NO_ICON ? `${folderUrl()}${AIconID}.svg` : '';
}

/** İkon adları (sırası IconID). Bir kez okunur; okunamazsa boş liste döner ve sonraki çağrıda yeniden denenir. */
export function loadIconNames(): Promise<string[]> {
  if (!FNames) {
    FNames = fetch(`${folderUrl()}${C_INDEX_FILE}`)
      .then((R) => {
        if (!R.ok) throw new Error(`HTTP ${R.status}`);
        return R.json() as Promise<unknown>;
      })
      .then((AData) => (Array.isArray(AData) ? AData.map((N) => String(N)) : []))
      .catch((E) => {
        log.warn('icon names could not be loaded', { error: String(E) });
        FNames = undefined;
        return [];
      });
  }
  return FNames;
}

/** "businessperson3" -> "businessperson3"; "air_tube_carrier" -> "air tube carrier". */
export function iconTitle(AName: string): string {
  return AName.replace(/_/g, ' ');
}

/**
 * Arama: adı metni içeren ya da numarası metne eşit olan ikonlar (masaüstü TfrmIconPicker.ApplyFilter).
 * 0 ("ikon yok") listelenmez. Sonuç IconID dizisidir.
 */
export function filterIcons(ANames: string[], ASearch: string): number[] {
  const LFilter = ASearch.trim().toLowerCase();
  const LResult: number[] = [];
  for (let LIndex = C_NO_ICON + 1; LIndex < ANames.length; LIndex++) {
    const LName = ANames[LIndex].toLowerCase();
    if (LFilter === '' || LName.includes(LFilter) || iconTitle(LName).includes(LFilter) || String(LIndex) === LFilter) {
      LResult.push(LIndex);
    }
  }
  return LResult;
}
