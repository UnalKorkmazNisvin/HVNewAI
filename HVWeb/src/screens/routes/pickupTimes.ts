import type { ListRequest } from '../../api/entities';
import { C_ENTITY_GEOGRAPHICS, C_ENTITY_HOTELS, C_GEO_REGION, C_GEO_SUBREGION, num, type CascadeConfig } from './cascade';

const C_TOURS = 0;
const C_SUBREGIONS = 1;
const C_HOTELS = 2;
const C_TYPE_SUBREGION = 101;
const C_TYPE_HOTEL = 103;
const C_VIEW_ROWS = 0;
const C_VIEW_TOURS = 1;
const C_ENTITY_EXCURSIONS = 'excursions';
const C_EXCURSION_TOUR = 10402;

/**
 * Otel Alış Zamanları (10205; Sql 066; masaüstü TfrmPickUpTimes): tur > alt bölgeler (Types 101) > alt bölgenin
 * otelleri (Types 103). Copy başka turun alt bölgelerini, Add Region bölgenin bütün alt bölgelerini, Add Sub Region
 * tek alt bölgeyi ekler; Add Hotel seçili alt bölgeye otel ekler (saat ve sıra alt bölgeden). Alt bölge silinince
 * otelleri de silinir.
 */
export const C_PICKUP_TIMES: CascadeConfig = {
  panes: [
    {
      title: 'Tours',
      entity: 'pickuptimes',
      idField: 'OwnerID',
      keyField: 'ExcursionID',
      columns: [
        { field: 'OwnerName', title: 'Name of Tour', kind: 'text' },
        { field: 'OwnerCode', title: 'Code', kind: 'text' },
        { field: 'OwnerID', title: 'Record Id', kind: 'text' },
      ],
    },
    {
      title: 'Sub regions',
      entity: 'pickuptimes',
      idField: 'PickUpsID',
      keyField: 'SubRegionID',
      columns: [
        { field: 'RegionName', title: 'Region', kind: 'text' },
        { field: 'SubRegionName', title: 'Sub Region', kind: 'text' },
        { field: 'Time', title: 'Time', kind: 'clock' },
        { field: 'Order', title: 'Order', kind: 'integer' },
        { field: 'PickUpsID', title: 'Record Id', kind: 'text' },
      ],
      adds: [
        { key: 'copy', label: 'Copy' },
        { key: 'region', label: 'Add Region' },
        { key: 'subregion', label: 'Add Sub Region' },
      ],
      canDelete: true,
    },
    {
      title: 'Hotels',
      entity: 'pickuptimes',
      idField: 'PickUpsID',
      keyField: 'HotelID',
      columns: [
        { field: 'HotelName', title: 'Hotel', kind: 'text' },
        { field: 'SubRegionName', title: 'Sub Region', kind: 'text' },
        { field: 'Time', title: 'Time', kind: 'clock' },
        { field: 'Order', title: 'Order', kind: 'integer' },
        { field: 'PickUpsID', title: 'Record Id', kind: 'text' },
      ],
      adds: [{ key: 'hotel', label: 'Add Hotel' }],
      canDelete: true,
    },
  ],
  layout: [[C_TOURS], [C_SUBREGIONS], [C_HOTELS]],
  columnShares: [26, 40, 34],
  listBody(APane, ASelection, ALanguage): ListRequest | null {
    if (APane === C_TOURS) return { Language: ALanguage, View: C_VIEW_TOURS };
    const LTour = num(ASelection[C_TOURS], 'ExcursionID');
    if (LTour === 0) return null;
    if (APane === C_SUBREGIONS) return { Language: ALanguage, View: C_VIEW_ROWS, Types: C_TYPE_SUBREGION, ExcursionID: LTour };
    const LSub = num(ASelection[C_SUBREGIONS], 'SubRegionID');
    if (LSub === 0) return null;
    return { Language: ALanguage, View: C_VIEW_ROWS, Types: C_TYPE_HOTEL, ExcursionID: LTour, SubRegionID: LSub };
  },
  picker(APane, AKey, ASelection) {
    if (num(ASelection[C_TOURS], 'ExcursionID') === 0) return null;
    if (APane === C_SUBREGIONS && AKey === 'copy')
      return { title: 'Copy from tour', targetEntity: C_ENTITY_EXCURSIONS, targetType: C_EXCURSION_TOUR, filterField: '', filterValue: 0 };
    if (APane === C_SUBREGIONS && AKey === 'region')
      return { title: 'Add Region', targetEntity: C_ENTITY_GEOGRAPHICS, targetType: C_GEO_REGION, filterField: '', filterValue: 0 };
    if (APane === C_SUBREGIONS && AKey === 'subregion')
      return { title: 'Add Sub Region', targetEntity: C_ENTITY_GEOGRAPHICS, targetType: C_GEO_SUBREGION, filterField: '', filterValue: 0 };
    if (APane === C_HOTELS) {
      const LSub = num(ASelection[C_SUBREGIONS], 'SubRegionID');
      return LSub === 0 ? null : { title: 'Add Hotel', targetEntity: C_ENTITY_HOTELS, targetType: 0, filterField: 'SubRegionID', filterValue: LSub };
    }
    return null;
  },
  addBody(APane, AKey, ASelection, APickedId) {
    const LTour = num(ASelection[C_TOURS], 'ExcursionID');
    if (APane === C_HOTELS) return { ExcursionID: LTour, Types: C_TYPE_HOTEL, SubRegionID: num(ASelection[C_SUBREGIONS], 'SubRegionID'), HotelID: APickedId };
    const LField = AKey === 'copy' ? 'SourceID' : AKey === 'region' ? 'RegionID' : 'SubRegionID';
    return { ExcursionID: LTour, Types: C_TYPE_SUBREGION, [LField]: APickedId };
  },
};
