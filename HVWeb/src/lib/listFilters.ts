// Tanım listelerinin ek süzgeçleri (masaüstü karşılığı: HVDesktop/Source/Core/uListFilters.pas; ikisi birlikte değişir).
// Tablodaki her listede durum süzgeci vardır ve liste aktif kayıtlarla açılır; yordamı @Status almalıdır. Ekran
// tanımındaki seçim kutusu (ScreenDef.filter) ve yan listeyle birlikte bir ekranda en çok üç süzgeç olur (hotels hariç).
import type { ScreenDef } from './catalog';

/** field: hem liste yordamının parametresi hem kayıttaki alan; seçenekler alanın seçim bağlantısından gelir. */
export interface ListFilterField {
  field: string;
  title: string;
}

const F = (field: string, title: string): ListFilterField => ({ field, title });

/** Anahtar: tablo ya da tablo|tür (alt tanıma özgü). Boş dizi: yalnızca durum süzgeci. */
const C_FILTERS: Readonly<Record<string, ListFilterField[]>> = {
  hotels: [F('ClassID', 'Class'), F('SubRegionID', 'Sub Region')],
  // Operatör tipi süzgeci ekran tanımındadır (ScreenDef.filter).
  operators: [F('CountryID', 'Country')],
  company: [F('CountryID', 'Country')],
  compania: [],
  rooms: [F('CategoryID', 'Room type')],
  excursions: [F('RegionID', 'Region')],
  'excursions|10402': [F('RegionID', 'City')],
  commons: [],
  financials: [],
  geographics: [],
  'geographics|1112': [F('UpperID', 'Continent')],
  'geographics|1113': [F('UpperID', 'Country')],
  'geographics|1114': [F('UpperID', 'City')],
  'geographics|1115': [F('UpperID', 'Region')],
  'geographics|1116': [F('UpperID', 'City')],
  'geographics|1117': [F('UpperID', 'Airport')],
  'geographics|1121': [F('UpperID', 'Region')],
  'geographics|1122': [F('UpperID', 'City')],
  'geographics|1123': [F('UpperID', 'Currency')],
  system: [],
  users: [F('ProfileID', 'Profile'), F('DepartmentID', 'Department')],
  persons: [F('CompanyID', 'Company')],
  vehicles: [F('TypeID', 'Vehicle Type')],
  defaults: [F('CompanyID', 'Transfer Company')],
  parameters: [],
  flights: [],
  operations: [],
  regions: [],
  routehotels: [],
  routesubregions: [],
};

/** Listenin ek süzgeçleri; undefined: ne ek süzgeç ne durum süzgeci var. */
export function listFiltersOf(ADef: Pick<ScreenDef, 'entity' | 'typeValue'>): ListFilterField[] | undefined {
  const LEntity = ADef.entity.toLowerCase();
  return C_FILTERS[`${LEntity}|${ADef.typeValue}`] ?? C_FILTERS[LEntity];
}
