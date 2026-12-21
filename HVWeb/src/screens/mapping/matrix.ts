import type { EntityRow, ListRequest } from '../../api/entities';

/** Bir eşleştirme matrisinin ayarları (masaüstü fMappingMatrix C_MATRICES). */
export interface MatrixInfo {
  entity: string;
  rowField: string;
  rowCaption: string;
  codeCaption: string;
  /** Hücre birden çok kod tutar ("A;B"); değilse tek kod. */
  codeList: boolean;
  /** Otel ve sezon seçimi (oda matrisi). */
  hasFilters: boolean;
}

export const C_MATRICES: MatrixInfo[] = [
  { entity: 'mappshotel', rowField: 'HotelID', rowCaption: 'Hotel', codeCaption: 'Hotel Code', codeList: true, hasFilters: false },
  { entity: 'mappsroom', rowField: 'RoomID', rowCaption: 'Room', codeCaption: 'Room Code', codeList: true, hasFilters: true },
  { entity: 'mappsboard', rowField: 'BoardID', rowCaption: 'Board', codeCaption: 'Code', codeList: false, hasFilters: false },
];

export function matrixOf(AEntity: string): MatrixInfo | undefined {
  return C_MATRICES.find((M) => M.entity === AEntity.toLowerCase());
}

// Sunucunun satır türleri (Sql 043-045): 0 operatör (sütun), 1 eşleştirilen kayıt, 2 sezon, 3 otel.
const C_ROW_OPERATOR = 0;
const C_ROW_RECORD = 1;
const C_ROW_SEASON = 2;
const C_ROW_HOTEL = 3;
export const C_GENERAL_SEASON = 0;
const C_CODE_SEPARATOR = ';';

export interface MatrixOperator {
  id: number;
  code: string;
}

export interface MatrixCell {
  mappsId: number;
  code: string;
}

export interface MatrixRow {
  id: number;
  name: string;
  code: string;
  /** Operatör sırasıyla hücreler. */
  cells: MatrixCell[];
}

export interface MatrixOption {
  id: number;
  name: string;
}

export interface MatrixData {
  operators: MatrixOperator[];
  rows: MatrixRow[];
  seasons: MatrixOption[];
  hotels: MatrixOption[];
}

/** Sunucu kod listesini her kodu ';' ile bitirerek saklar ("A;B;"); ekranda "A;B" gösterilir. */
export function normalizeCodes(AText: string): string {
  return AText
    .split(C_CODE_SEPARATOR)
    .map((P) => P.trim())
    .filter((P) => P !== '')
    .join(C_CODE_SEPARATOR);
}

export function cleanCode(AText: string, ACodeList: boolean): string {
  return ACodeList ? normalizeCodes(AText) : AText.trim();
}

function rowName(R: EntityRow): string {
  return String(R.RowNameUser || R.RowName || '');
}

function parseMapps(AValue: unknown): EntityRow[] {
  if (Array.isArray(AValue)) return AValue as EntityRow[];
  if (typeof AValue !== 'string' || AValue === '') return [];
  try {
    const LParsed: unknown = JSON.parse(AValue);
    return Array.isArray(LParsed) ? (LParsed as EntityRow[]) : [];
  } catch {
    return [];
  }
}

/** Liste yanıtını operatör, satır ve süzgeç listelerine çevirir; hücreler operatör sırasıyla dizilir. */
export function parseMatrix(AItems: EntityRow[], ACodeList: boolean): MatrixData {
  const LKind = (R: EntityRow) => Number(R.RowKind ?? -1);
  const operators = AItems
    .filter((R) => LKind(R) === C_ROW_OPERATOR)
    .map((R) => ({ id: Number(R.OperatorID ?? 0), code: String(R.OperatorCode ?? '') }));
  const LIndex = new Map(operators.map((O, I) => [O.id, I]));
  const rows = AItems
    .filter((R) => LKind(R) === C_ROW_RECORD)
    .map((R) => {
      const cells: MatrixCell[] = operators.map(() => ({ mappsId: 0, code: '' }));
      for (const M of parseMapps(R.Mapps)) {
        const LAt = LIndex.get(Number(M.OperatorID ?? 0));
        if (LAt !== undefined) cells[LAt] = { mappsId: Number(M.MappsID ?? 0), code: cleanCode(String(M.MappingCode ?? ''), ACodeList) };
      }
      return { id: Number(R.RowID ?? 0), name: rowName(R), code: String(R.RowCode ?? ''), cells };
    });
  const seasons = AItems.filter((R) => LKind(R) === C_ROW_SEASON).map((R) => ({ id: Number(R.RowID ?? 0), name: String(R.RowName ?? '') }));
  const hotels = AItems
    .filter((R) => LKind(R) === C_ROW_HOTEL)
    .map((R) => ({ id: Number(R.RowID ?? 0), name: `${rowName(R)} (${String(R.RowCode ?? '')})` }));
  return { operators, rows, seasons, hotels };
}

/** Arama metni adında ya da kodunda geçen satırlar. */
export function filterRows(ARows: MatrixRow[], ASearch: string): MatrixRow[] {
  const LText = ASearch.trim().toLocaleUpperCase();
  if (!LText) return ARows;
  return ARows.filter((R) => R.name.toLocaleUpperCase().includes(LText) || R.code.toLocaleUpperCase().includes(LText));
}

export type CellAction = 'none' | 'create' | 'update' | 'delete';

/** Hücreye yazılan kodun kaydı: yeni kod CREATE, değişen UPDATE, boşaltılan DELETE. */
export function cellAction(ACell: MatrixCell, ACode: string): CellAction {
  if (ACode === ACell.code) return 'none';
  if (ACode === '') return ACell.mappsId > 0 ? 'delete' : 'none';
  return ACell.mappsId > 0 ? 'update' : 'create';
}

export interface MatrixFilter {
  hotelId: number;
  seasonId: number;
}

export function listBody(AInfo: MatrixInfo, ALanguage: string, AFilter: MatrixFilter): ListRequest {
  return AInfo.hasFilters
    ? { Language: ALanguage, HotelID: AFilter.hotelId, SeasonID: AFilter.seasonId }
    : { Language: ALanguage };
}

export function saveBody(AInfo: MatrixInfo, AOperatorId: number, ARowId: number, ACode: string, AFilter: MatrixFilter): EntityRow {
  const LBody: EntityRow = { OperatorID: AOperatorId, [AInfo.rowField]: ARowId };
  if (AInfo.hasFilters) {
    LBody.HotelID = AFilter.hotelId;
    LBody.SeasonID = AFilter.seasonId;
  }
  LBody.MappingCode = ACode;
  return LBody;
}

/** Sezon seçenekleri: önce "General" (sezonsuz), sonra sunucunun sezonları; varsayılan en yeni sezon (ilk gelen). */
export function seasonOptions(ASeasons: MatrixOption[]): MatrixOption[] {
  return [{ id: C_GENERAL_SEASON, name: 'General' }, ...ASeasons];
}

export function defaultSeason(ASeasons: MatrixOption[]): number {
  return ASeasons.length > 0 ? ASeasons[0].id : C_GENERAL_SEASON;
}
