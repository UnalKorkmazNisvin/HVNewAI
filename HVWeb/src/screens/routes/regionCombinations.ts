import type { ListRequest } from '../../api/entities';
import { C_ENTITY_GEOGRAPHICS, C_GEO_REGION, C_GEO_SUBREGION, C_NUMBER_COLUMNS, num, type CascadeConfig } from './cascade';

const C_VIEW_CITIES = 1;
const C_CITIES = 0;
const C_REGIONS = 1;
const C_SUBREGIONS = 2;

/**
 * Bölge Kombinasyonları (12248; Sql 062; masaüstü TfrmRegionCombinations): şehir > bölgeden bölgeye kombinasyon >
 * iki bölgenin alt bölgeleri arasındaki kombinasyon. Eklenen bölge / alt bölge için sunucu şehrin diğerleriyle eksik
 * kombinasyonları iki yönde ekler.
 */
export const C_REGION_COMBINATIONS: CascadeConfig = {
  panes: [
    {
      title: 'Cities',
      entity: 'regions',
      idField: 'OwnerID',
      keyField: 'CityID',
      columns: [
        { field: 'OwnerName', title: 'City', kind: 'text' },
        { field: 'OwnerCode', title: 'Airport', kind: 'text' },
        { field: 'OwnerID', title: 'Record Id', kind: 'text' },
        { field: 'UpperName', title: 'Country', kind: 'text' },
      ],
    },
    {
      title: 'Region combinations',
      entity: 'regions',
      idField: 'RegionsID',
      keyField: 'RegionID',
      columns: [{ field: 'RegionName', title: 'Region', kind: 'text' }, { field: 'RegionsID', title: 'Record Id', kind: 'text' }, ...C_NUMBER_COLUMNS, { field: 'RegionToName', title: 'Target Region', kind: 'text' }],
      adds: [{ key: 'add', label: 'Add Region' }],
    },
    {
      title: 'Sub region combinations',
      entity: 'subregions',
      idField: 'SubRegionsID',
      keyField: 'SubRegionFrom',
      columns: [{ field: 'SubRegionFromName', title: 'Sub Region', kind: 'text' }, { field: 'SubRegionsID', title: 'Record Id', kind: 'text' }, ...C_NUMBER_COLUMNS, { field: 'SubRegionToName', title: 'Target Region', kind: 'text' }],
      adds: [{ key: 'add', label: 'Add Sub Region' }],
    },
  ],
  layout: [[C_CITIES], [C_REGIONS, C_SUBREGIONS]],
  // Masaüstünde şehir listesi genişliğin %35'i.
  columnShares: [35, 65],
  listBody(APane, ASelection, ALanguage): ListRequest | null {
    if (APane === C_CITIES) return { Language: ALanguage, View: C_VIEW_CITIES };
    const LCity = num(ASelection[C_CITIES], 'CityID');
    if (LCity === 0) return null;
    if (APane === C_REGIONS) return { Language: ALanguage, CityID: LCity };
    const LRegion = num(ASelection[C_REGIONS], 'RegionID');
    if (LRegion === 0) return null;
    return { Language: ALanguage, CityID: LCity, RegionID: LRegion, RegionToID: num(ASelection[C_REGIONS], 'RegionToID') };
  },
  picker(APane, _AKey, ASelection) {
    if (APane === C_REGIONS) {
      const LCity = num(ASelection[C_CITIES], 'CityID');
      return LCity === 0 ? null : { title: 'Add Region', targetEntity: C_ENTITY_GEOGRAPHICS, targetType: C_GEO_REGION, filterField: 'UpperID', filterValue: LCity };
    }
    if (APane === C_SUBREGIONS) {
      // Seçili kombinasyonun çıkış bölgesinin alt bölgeleri.
      const LRegion = num(ASelection[C_REGIONS], 'RegionID');
      return LRegion === 0 ? null : { title: 'Add Sub Region', targetEntity: C_ENTITY_GEOGRAPHICS, targetType: C_GEO_SUBREGION, filterField: 'UpperID', filterValue: LRegion };
    }
    return null;
  },
  addBody(APane, _AKey, ASelection, APickedId) {
    return APane === C_REGIONS
      ? { CityID: num(ASelection[C_CITIES], 'CityID'), RegionID: APickedId, RegionToID: APickedId }
      : { SubRegionFrom: APickedId, SubRegionTo: APickedId };
  },
};
