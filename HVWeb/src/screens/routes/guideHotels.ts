import type { EntityRow, ListRequest } from '../../api/entities';
import { C_ENTITY_GEOGRAPHICS, C_ENTITY_HOTELS, C_GEO_REGION, C_GEO_SUBREGION, num, type CascadeConfig } from './cascade';

export const C_GUIDES = 0;
export const C_PERIODS = 1;
export const C_OPERATORS = 2;
export const C_GUIDE_HOTELS = 3;
export const C_ENTITY_GUIDE_HOTELS = 'guidehotels';
const C_VIEW_ROWS = 0;
const C_VIEW_GUIDES = 1;
const C_VIEW_OPERATORS = 2;
export const C_CATEGORY_PERIOD = 1;
const C_CATEGORY_HOTEL = 3;

export interface PeriodInput {
  dateFrom: string;
  dateTo: string;
  notes: string;
}

/** Dönem kaydının hatası (yoksa boş). Tarihler yyyy-mm-dd. */
export function periodError(AInput: PeriodInput): string {
  if (!AInput.dateFrom || !AInput.dateTo) return 'Enter the begin and end dates.';
  if (AInput.dateFrom > AInput.dateTo) return 'The begin date cannot be later than the end date.';
  return '';
}

/** Dönem gövdesi: Add (ASourceId 0), Copy (ASourceId = kopyalanan dönem) ya da Update (PUT, GuideID gönderilmez). */
export function periodBody(AGuideId: number, AInput: PeriodInput, ASourceId: number, AUpdate: boolean): EntityRow {
  const LBody: EntityRow = { DateFrom: AInput.dateFrom, DateTo: AInput.dateTo, Notes: AInput.notes };
  if (AUpdate) return LBody;
  LBody.Category = C_CATEGORY_PERIOD;
  LBody.GuideID = AGuideId;
  if (ASourceId > 0) LBody.SourceID = ASourceId;
  return LBody;
}

/** Sunucunun tarih metni (yyyy-mm-dd ya da yyyy-mm-ddThh:nn:ss) -> date input değeri. */
export function isoDate(AValue: unknown): string {
  const LText = String(AValue ?? '');
  return /^\d{4}-\d{2}-\d{2}/.test(LText) ? LText.slice(0, 10) : '';
}

/**
 * Rehber Otelleri (10207; masaüstü TfrmGuideHotels): rehber > dönemleri (Category 1) ve rehberin operatörleri;
 * dönem > dönemin otelleri (Category 3, MainID = dönem). Otel bölge, alt bölge ya da tek otel olarak eklenir.
 * Dönem ekleme / kopyalama / değiştirme ekranın dönem düzenleyicisindedir.
 */
export const C_GUIDE_HOTELS_CONFIG: CascadeConfig = {
  panes: [
    {
      title: 'Guides',
      entity: C_ENTITY_GUIDE_HOTELS,
      idField: 'OwnerID',
      keyField: 'OwnerID',
      parent: -1,
      columns: [
        { field: 'OwnerName', title: 'Guide', kind: 'text' },
        { field: 'OwnerCode', title: 'Code', kind: 'text' },
        { field: 'OwnerID', title: 'Record Id', kind: 'text' },
      ],
    },
    {
      title: 'Periods',
      entity: C_ENTITY_GUIDE_HOTELS,
      idField: 'GuideHotelID',
      keyField: 'GuideHotelID',
      parent: C_GUIDES,
      grow: 2,
      columns: [
        { field: 'DateFrom', title: 'Begin', kind: 'date' },
        { field: 'DateTo', title: 'End', kind: 'date' },
        { field: 'Notes', title: 'Notes', kind: 'text' },
        { field: 'GuideHotelID', title: 'Record Id', kind: 'text' },
      ],
      canDelete: true,
    },
    {
      title: 'Operators',
      entity: C_ENTITY_GUIDE_HOTELS,
      idField: 'OperatorID',
      keyField: 'OperatorID',
      parent: C_GUIDES,
      columns: [
        { field: 'OperatorName', title: 'Operator', kind: 'text' },
        { field: 'OperatorCode', title: 'Code', kind: 'text' },
      ],
    },
    {
      title: 'Hotels',
      entity: C_ENTITY_GUIDE_HOTELS,
      idField: 'GuideHotelID',
      keyField: 'HotelID',
      parent: C_PERIODS,
      columns: [
        { field: 'HotelName', title: 'Hotel', kind: 'text' },
        { field: 'SubRegionName', title: 'Sub Region', kind: 'text' },
        { field: 'HotelID', title: 'Hotel Id', kind: 'text' },
      ],
      adds: [
        { key: 'region', label: 'Add Region' },
        { key: 'subregion', label: 'Add Sub Region' },
        { key: 'hotel', label: 'Add Hotel' },
      ],
      canDelete: true,
    },
  ],
  layout: [[C_GUIDES], [C_PERIODS, C_OPERATORS], [C_GUIDE_HOTELS]],
  columnShares: [24, 40, 36],
  listBody(APane, ASelection, ALanguage): ListRequest | null {
    if (APane === C_GUIDES) return { Language: ALanguage, View: C_VIEW_GUIDES };
    const LGuide = num(ASelection[C_GUIDES], 'OwnerID');
    if (LGuide === 0) return null;
    if (APane === C_PERIODS) return { Language: ALanguage, View: C_VIEW_ROWS, Category: C_CATEGORY_PERIOD, GuideID: LGuide };
    if (APane === C_OPERATORS) return { Language: ALanguage, View: C_VIEW_OPERATORS, GuideID: LGuide };
    const LPeriod = num(ASelection[C_PERIODS], 'GuideHotelID');
    if (LPeriod === 0) return null;
    return { Language: ALanguage, View: C_VIEW_ROWS, Category: C_CATEGORY_HOTEL, MainID: LPeriod };
  },
  picker(APane, AKey, ASelection) {
    if (APane !== C_GUIDE_HOTELS || num(ASelection[C_PERIODS], 'GuideHotelID') === 0) return null;
    if (AKey === 'region')
      return { title: 'Add Region', targetEntity: C_ENTITY_GEOGRAPHICS, targetType: C_GEO_REGION, filterField: '', filterValue: 0 };
    if (AKey === 'subregion')
      return { title: 'Add Sub Region', targetEntity: C_ENTITY_GEOGRAPHICS, targetType: C_GEO_SUBREGION, filterField: '', filterValue: 0 };
    return { title: 'Add Hotel', targetEntity: C_ENTITY_HOTELS, targetType: 0, filterField: '', filterValue: 0 };
  },
  addBody(_APane, AKey, ASelection, APickedId) {
    const LField = AKey === 'region' ? 'RegionID' : AKey === 'subregion' ? 'SubRegionID' : 'HotelID';
    return { Category: C_CATEGORY_HOTEL, MainID: num(ASelection[C_PERIODS], 'GuideHotelID'), [LField]: APickedId };
  },
};
