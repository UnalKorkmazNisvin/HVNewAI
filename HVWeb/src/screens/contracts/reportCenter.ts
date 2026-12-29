import type { EntityRow, ListRequest } from '../../api/entities';
import { text } from './contracts';

/** Kontrat Raporları (form 10248; Sql 147; masaüstü TfrmContractReportCenter). Raporları sunucu tanımlar. */
export const C_ENTITY_REPORT_CENTER = 'contractreportcenter';
export const C_FORMAT_DATE = 'Date';
/** Ekranda bir sayfada gösterilen satır. */
export const C_REPORT_VIEW_SIZE = 500;
/** Dosyaya aktarırken sunucunun üst sınırı ve en çok okunan sayfa (masaüstüyle aynı: 20.000 satır). */
export const C_REPORT_EXPORT_SIZE = 5000;
export const C_REPORT_EXPORT_PAGES = 4;
const C_ROW_TOTAL = 1;

export interface ReportInfo {
  id: number;
  name: string;
  groupName: string;
}

/** Raporun süzgeci ya da kolonu. format: süzgeçte seçim listesinin türü ya da Date; kolonda T, D, N, A ya da P. */
export interface ReportField {
  reportId: number;
  code: string;
  name: string;
  format: string;
  isRequired: boolean;
  /** Süzgecin ilk değeri: [1,2] ya da yyyy-mm-dd; boş olabilir. */
  value: string;
}

export interface ReportChoice {
  id: number;
  code: string;
  name: string;
}

export interface ReportDefinitions {
  reports: ReportInfo[];
  filters: ReportField[];
  columns: ReportField[];
  choices: ReadonlyMap<string, ReportChoice[]>;
}

/** Süzgeçlerin değerleri: listede numaralar, tarihte yyyy-mm-dd. */
export type FilterValue = number[] | string;
export type FilterValues = Readonly<Record<string, FilterValue>>;

export function parseDefinitions(AItems: EntityRow[]): ReportDefinitions {
  const LResult = { reports: [] as ReportInfo[], filters: [] as ReportField[], columns: [] as ReportField[] };
  const LChoices = new Map<string, ReportChoice[]>();
  for (const LRow of AItems) {
    const LKind = text(LRow.Kind);
    if (LKind === 'Report') {
      LResult.reports.push({ id: Number(LRow.ReportID), name: text(LRow.Name), groupName: text(LRow.GroupName) });
    } else if (LKind === 'Filter' || LKind === 'Column') {
      (LKind === 'Filter' ? LResult.filters : LResult.columns).push({
        reportId: Number(LRow.ReportID),
        code: text(LRow.Code),
        name: text(LRow.Name),
        format: text(LRow.Format),
        isRequired: Number(LRow.IsRequired) === 1,
        value: text(LRow.Value),
      });
    } else {
      const LList = LChoices.get(LKind) ?? [];
      LList.push({ id: Number(LRow.ID), code: text(LRow.Code), name: text(LRow.Name) });
      LChoices.set(LKind, LList);
    }
  }
  return { ...LResult, choices: LChoices };
}

/** Aynı süzgeç başka raporda da varsa değeri korunur; ilk değeri farklı olan ayrı süzgeçtir. */
export const filterKey = (AFilter: ReportField) => `${AFilter.code}|${AFilter.format}|${AFilter.value}`;

export function filterValue(AFilter: ReportField, AValues: FilterValues): FilterValue {
  const LValue = AValues[filterKey(AFilter)];
  if (LValue !== undefined) return LValue;
  if (AFilter.format === C_FORMAT_DATE) return AFilter.value;
  return AFilter.value === '' ? [] : (JSON.parse(AFilter.value) as number[]);
}

export const hasRequired = (AFilters: ReportField[], AValues: FilterValues) =>
  AFilters.every((F) => !F.isRequired || filterValue(F, AValues).length > 0);

/** Nesne, yordamın metin parametresidir: JSON metni olarak gider. Boş süzgeç gönderilmez. */
export function reportRequest(
  ALanguage: string, AReportId: number, AFilters: ReportField[], AValues: FilterValues, APage: number, APageSize: number,
): ListRequest {
  const LFilters: Record<string, FilterValue> = {};
  for (const LFilter of AFilters) {
    const LValue = filterValue(LFilter, AValues);
    if (LValue.length > 0) LFilters[LFilter.code] = LValue;
  }
  return { Language: ALanguage, ReportID: AReportId, Filters: JSON.stringify(LFilters), Page: APage, PageSize: APageSize };
}

export const isNumeric = (AColumn: ReportField) => ['N', 'A', 'P'].includes(AColumn.format);

/** Kişi / ciro raporlarında toplam satırı (0 euro toplamı, 1 toplam). */
export const isTotalRow = (ARow: EntityRow) =>
  ARow.RowKind !== null && ARow.RowKind !== undefined && Number(ARow.RowKind) <= C_ROW_TOTAL;

export function cellText(AColumn: ReportField, ARow: EntityRow, ALanguage: string): string {
  const LText = text(ARow[AColumn.code]);
  if (LText === '' || (AColumn.format !== 'A' && AColumn.format !== 'P')) return LText;
  const LDigits = AColumn.format === 'A' ? 2 : 1;
  return Number(LText).toLocaleString(ALanguage.toLowerCase(), { minimumFractionDigits: LDigits, maximumFractionDigits: LDigits });
}

/**
 * Excel'in açtığı CSV. Türkçe'de alanlar noktalı virgülle, ondalıklar virgülle ayrılır. Formül gibi başlayan metnin
 * önüne kesme işareti konur; sayı kolonları olduğu gibi kalır.
 */
export function reportCsv(AColumns: ReportField[], ARows: EntityRow[], ALanguage: string): string {
  const LIsEnglish = ALanguage.toUpperCase() === 'EN';
  const LSeparator = LIsEnglish ? ',' : ';';
  const LQuote = (AText: string) => (/[",;\r\n]/.test(AText) ? `"${AText.replace(/"/g, '""')}"` : AText);
  const LCell = (AColumn: ReportField, ARow: EntityRow) => {
    const LText = text(ARow[AColumn.code]);
    if (isNumeric(AColumn)) return LQuote(LIsEnglish ? LText : LText.replace('.', ','));
    return LQuote(/^[=+\-@\t]/.test(LText) ? `'${LText}` : LText);
  };
  const LLines = [AColumns.map((C) => LQuote(C.name)), ...ARows.map((R) => AColumns.map((C) => LCell(C, R)))];
  return `\uFEFF${LLines.map((L) => L.join(LSeparator)).join('\r\n')}\r\n`;
}

/** Dosya adına uymayan karakterler "_" olur. */
export const reportFileName = (AName: string, AToday: string) => `${AName.replace(/[\\/:*?"<>|]/g, '_')}_${AToday}.csv`;
