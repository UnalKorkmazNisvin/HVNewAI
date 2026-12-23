import type { ListRequest } from '../../api/entities';
import {
  C_ENTITY_GEOGRAPHICS,
  C_ENTITY_HOTELS,
  C_GEO_REGION,
  C_GEO_SUBREGION,
  C_LEVEL_OPERATIONAL,
  C_NUMBER_COLUMNS,
  num,
  type CascadeConfig,
} from './cascade';

export const C_TYPE_ROUTE = 101;
export const C_TYPE_AIRPORT = 103;
const C_VIEW_OWNERS = 1;
export const C_OWNERS = 0;
export const C_REGIONS = 1;
export const C_SUBREGIONS = 2;
export const C_HOTELS = 3;

/**
 * Rota Ayarları (10224, Type 101) ve Havaalanı Bölge Ayarları (12260, Type 103): havalimanı (101'de güzergah) >
 * bölge > alt bölge > otel (masaüstü TfrmRouteSettings; Sql 059 / 060).
 */
export function routeSettingsConfig(ARecordType: number): CascadeConfig {
  const LRoutes = ARecordType === C_TYPE_ROUTE;
  const LOwnerField = LRoutes ? 'RouteID' : 'AirportID';
  return {
    panes: [
      {
        title: LRoutes ? 'Routes' : 'Airports',
        entity: 'routeregions',
        idField: 'OwnerID',
        keyField: 'OwnerID',
        columns: [
          { field: 'OwnerName', title: LRoutes ? 'Route' : 'Airport', kind: 'text' },
          { field: 'OwnerCode', title: 'Code', kind: 'text' },
          { field: 'OwnerID', title: 'Record Id', kind: 'text' },
          { field: 'UpperName', title: LRoutes ? 'Airport' : 'City', kind: 'text' },
        ],
      },
      {
        title: 'Regions',
        entity: 'routeregions',
        idField: 'RouteRegionsID',
        keyField: 'RegionID',
        columns: [{ field: 'RegionName', title: 'Region', kind: 'text' }, { field: 'RouteRegionsID', title: 'Record Id', kind: 'text' }, ...C_NUMBER_COLUMNS, { field: 'CityName', title: 'City', kind: 'text' }],
        adds: [{ key: 'add', label: 'Add Region' }],
        canDelete: true,
      },
      {
        title: 'Sub regions',
        entity: 'routesubregions',
        idField: 'RouteSubRegionsID',
        keyField: 'SubRegionID',
        columns: [{ field: 'SubRegionName', title: 'Sub Region', kind: 'text' }, { field: 'RouteSubRegionsID', title: 'Record Id', kind: 'text' }, ...C_NUMBER_COLUMNS, { field: 'RegionName', title: 'Region', kind: 'text' }],
        adds: [{ key: 'add', label: 'Add Sub Region' }],
        canDelete: true,
      },
      {
        title: 'Hotels',
        entity: 'routehotels',
        idField: 'RouteHotelsID',
        keyField: 'HotelID',
        columns: [{ field: 'HotelName', title: 'Hotel', kind: 'text' }, ...C_NUMBER_COLUMNS.slice(0, 5)],
        adds: [{ key: 'add', label: 'Add Hotel' }],
        canDelete: true,
      },
    ],
    layout: [
      [C_OWNERS, C_REGIONS],
      [C_SUBREGIONS, C_HOTELS],
    ],
    otherCityPane: C_REGIONS,
    listBody(APane, ASelection, ALanguage) {
      const LBody: ListRequest = { Language: ALanguage, Type: ARecordType };
      if (APane === C_OWNERS) return { ...LBody, View: C_VIEW_OWNERS };
      const LOwner = num(ASelection[C_OWNERS], 'OwnerID');
      if (LOwner === 0) return null;
      LBody[LOwnerField] = LOwner;
      if (APane === C_SUBREGIONS) {
        const LRegion = num(ASelection[C_REGIONS], 'RegionID');
        if (LRegion === 0) return null;
        LBody.RegionID = LRegion;
      }
      if (APane === C_HOTELS) {
        const LSub = num(ASelection[C_SUBREGIONS], 'SubRegionID');
        if (LSub === 0) return null;
        LBody.SubRegionID = LSub;
      }
      return LBody;
    },
    picker(APane, _AKey, ASelection, AOtherCity) {
      if (APane === C_REGIONS) {
        if (num(ASelection[C_OWNERS], 'OwnerID') === 0) return null;
        // Havalimanının (101'de güzergahın havalimanının) şehrindeki bölgeler; "Different city" ise tüm operasyonel bölgeler.
        const LCity = num(ASelection[C_OWNERS], 'CityID');
        return AOtherCity || LCity === 0
          ? { title: 'Add Region', targetEntity: C_ENTITY_GEOGRAPHICS, targetType: C_GEO_REGION, filterField: 'Level', filterValue: C_LEVEL_OPERATIONAL }
          : { title: 'Add Region', targetEntity: C_ENTITY_GEOGRAPHICS, targetType: C_GEO_REGION, filterField: 'UpperID', filterValue: LCity };
      }
      if (APane === C_SUBREGIONS) {
        const LRegion = num(ASelection[C_REGIONS], 'RegionID');
        return LRegion === 0 ? null : { title: 'Add Sub Region', targetEntity: C_ENTITY_GEOGRAPHICS, targetType: C_GEO_SUBREGION, filterField: 'UpperID', filterValue: LRegion };
      }
      if (APane === C_HOTELS) {
        const LSub = num(ASelection[C_SUBREGIONS], 'SubRegionID');
        return LSub === 0 ? null : { title: 'Add Hotel', targetEntity: C_ENTITY_HOTELS, targetType: 0, filterField: 'SubRegionID', filterValue: LSub };
      }
      return null;
    },
    addBody(APane, _AKey, ASelection, APickedId) {
      const LOwner = num(ASelection[C_OWNERS], 'OwnerID');
      const LKey = APane === C_REGIONS ? 'RegionID' : APane === C_SUBREGIONS ? 'SubRegionID' : 'HotelID';
      // 103: havalimanı gönderilir, güzergah 0; 101: güzergah gönderilir, havalimanını sunucu güzergahtan yazar.
      return { Type: ARecordType, AirportID: LRoutes ? 0 : LOwner, RouteID: LRoutes ? LOwner : 0, [LKey]: APickedId };
    },
  };
}
