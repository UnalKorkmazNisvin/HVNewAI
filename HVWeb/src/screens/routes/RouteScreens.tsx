import { useMemo } from 'react';
import type { CustomScreenProps } from '../types';
import { CascadeScreen } from './CascadeScreen';
import { RouteTreeScreen } from './RouteTreeScreen';
import { C_TYPE_AIRPORT, C_TYPE_ROUTE, routeSettingsConfig } from './routeSettings';
import { C_REGION_COMBINATIONS } from './regionCombinations';
import { C_PICKUP_TIMES } from './pickupTimes';
import { C_TOUR_DETAILS } from './tourDetails';

/** routeregions: Type 101 Rota Ayarları (10224), Type 103 Havaalanı Bölge Ayarları (12260). */
export function RouteSettingsScreen({ page, formId, listLanguage }: CustomScreenProps) {
  const LType = page.recordType === C_TYPE_AIRPORT ? C_TYPE_AIRPORT : C_TYPE_ROUTE;
  const config = useMemo(() => routeSettingsConfig(LType), [LType]);
  // Rota Ayarları ağaç düzenindedir; Havaalanı Bölge Ayarları dört tablolu düzende kalır.
  return LType === C_TYPE_ROUTE ? (
    <RouteTreeScreen config={config} formId={formId} listLanguage={listLanguage} />
  ) : (
    <CascadeScreen config={config} formId={formId} listLanguage={listLanguage} />
  );
}

/** regions: Bölge Kombinasyonları (12248). */
export function RegionCombinationsScreen({ formId, listLanguage }: CustomScreenProps) {
  return <CascadeScreen config={C_REGION_COMBINATIONS} formId={formId} listLanguage={listLanguage} />;
}

/** pickuptimes: Otel Alış Zamanları (10205). */
export function PickUpTimesScreen({ formId, listLanguage }: CustomScreenProps) {
  return <CascadeScreen config={C_PICKUP_TIMES} formId={formId} listLanguage={listLanguage} />;
}

/** excursiondetails: Tur Detayları (10204). */
export function TourDetailsScreen({ formId, listLanguage }: CustomScreenProps) {
  return <CascadeScreen config={C_TOUR_DETAILS} formId={formId} listLanguage={listLanguage} />;
}
