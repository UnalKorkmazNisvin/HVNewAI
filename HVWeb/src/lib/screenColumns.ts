// Ekran tanımı sütunlarının başlık ve hücre metni kuralları (masaüstü TEntityDefs.ColumnTitle, TfrmEntityList).
import type { EntityRow } from '../api/entities';
import type { ScreenColumn } from './catalog';
import { showDate, showDateTime } from './dateText';

/** İngilizce ad sütunu: satırdaki NameEN gösterilir. */
export const C_COLUMN_NAME = 'Name';
/** İkinci dil sütunu: liste dilindeki ad. */
export const C_COLUMN_NAME_USER = 'NameUser';
const C_FIELD_NAME_EN = 'NameEN';
const C_FIELD_STATUS = 'Status';

const C_ISO_DATE = /^\d{4}-\d{2}-\d{2}/;
const C_ISO_DATE_TIME = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(:\d{2}(\.\d+)?)?(Z|[+-]\d{2}:?\d{2})?$/;

/** Başlık: ad sütunlarında "Name (EN)" / "Name (TR)"; diğerlerinde tanımdaki İngilizce başlık. */
export function columnTitle(AColumn: ScreenColumn, AListLanguage: string): string {
  if (AColumn.fieldName === C_COLUMN_NAME) return 'Name (EN)';
  if (AColumn.fieldName === C_COLUMN_NAME_USER) return `Name (${AListLanguage})`;
  return AColumn.title || AColumn.fieldName;
}

export function isStatusField(AFieldName: string): boolean {
  return AFieldName === C_FIELD_STATUS;
}

/** Hücre metni: ad sütunu NameEN'den okunur; ISO tarih-saat yerel saate çevrilir. */
export function cellText(ARow: EntityRow, AFieldName: string): string {
  const LValue = AFieldName === C_COLUMN_NAME ? (ARow[C_FIELD_NAME_EN] ?? ARow[C_COLUMN_NAME]) : ARow[AFieldName];
  if (LValue == null) return '';
  if (typeof LValue === 'boolean') return LValue ? 'Yes' : 'No';
  const LText = String(LValue);
  if (C_ISO_DATE_TIME.test(LText)) {
    const LDate = new Date(LText);
    if (!Number.isNaN(LDate.getTime())) return showDateTime(LDate);
  }
  return showDate(LText);
}

/** Sıralama ve arama değeri: tarihte önce yyyy-mm-dd gelir ki gün.ay.yıl metni sırayı bozmasın; ekrandaki hali de aranır. */
export function sortText(ARow: EntityRow, AFieldName: string): string {
  const LShown = cellText(ARow, AFieldName);
  const LRaw = String(ARow[AFieldName] ?? '');
  return C_ISO_DATE.test(LRaw) ? `${LRaw} ${LShown}` : LShown;
}
