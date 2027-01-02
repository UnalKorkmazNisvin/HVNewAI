import type { ComponentType } from 'react';
import type { FormScreen } from '../lib/catalog';
import type { CustomScreenProps } from './types';
import { CaptionsScreen } from './captions/CaptionsScreen';
import { PermissionsScreen } from './permissions/PermissionsScreen';
import { NotificationsScreen } from './workspace/NotificationsScreen';
import { NotificationSettingsScreen } from './workspace/NotificationSettingsScreen';
import { ChatScreen } from './workspace/ChatScreen';
import { MappingMatrixScreen } from './mapping/MappingMatrixScreen';
import { SalesParametersScreen } from './excursion/SalesParametersScreen';
import { CocktailsScreen } from './excursion/CocktailsScreen';
import { HotelFactsheetsScreen } from './hotels/HotelFactsheetsScreen';
import { ContractsScreen } from './contracts/ContractsScreen';
import { ContractReportCenterScreen } from './contracts/ContractReportCenterScreen';
import { EdfControlScreen } from './contracts/EdfControlScreen';
import { PickUpTimesScreen, RegionCombinationsScreen, RouteSettingsScreen, TourDetailsScreen } from './routes/RouteScreens';
import { GuideHotelsScreen } from './routes/GuideHotelsScreen';
import { TourPricesScreen } from './routes/TourPricesScreen';
import { TicketSalesScreen } from './routes/TicketSalesScreen';
import { TicketBookletsScreen } from './routes/TicketBookletsScreen';
import { TransferPlansScreen } from './routes/TransferPlansScreen';
import { TransferMonitorScreen } from './operation/TransferMonitorScreen';
import { TransferPlanningScreen } from './operation/TransferPlanningScreen';

/** Tablo adı (küçük harf) -> web'e taşınmış özel ekran. Listede olmayanlar "henüz web'de yok" gösterir. */
const C_SCREENS: Record<string, ComponentType<CustomScreenProps>> = {
  captions: CaptionsScreen,
  usersgrants: PermissionsScreen,
  notifications: NotificationsScreen,
  notificationsettings: NotificationSettingsScreen,
  channels: ChatScreen,
  mappshotel: MappingMatrixScreen,
  mappsroom: MappingMatrixScreen,
  mappsboard: MappingMatrixScreen,
  routeregions: RouteSettingsScreen,
  regions: RegionCombinationsScreen,
  pickuptimes: PickUpTimesScreen,
  stops: SalesParametersScreen,
  excursiondetails: TourDetailsScreen,
  guidehotels: GuideHotelsScreen,
  cocktails: CocktailsScreen,
  hotelfactsheets: HotelFactsheetsScreen,
  contracts: ContractsScreen,
  edfcontracts: EdfControlScreen,
  contractreportcenter: ContractReportCenterScreen,
  tourcontracts: TourPricesScreen,
  ticketsales: TicketSalesScreen,
  ticketbooklets: TicketBookletsScreen,
  transfertasks: TransferPlansScreen,
  tourreportcenter: ContractReportCenterScreen,
  transferreportcenter: ContractReportCenterScreen,
  operationtasks: TransferMonitorScreen,
  operationplans: TransferPlanningScreen,
};

export function customScreenOf(AEntity: string): ComponentType<CustomScreenProps> | undefined {
  return C_SCREENS[AEntity.toLowerCase()];
}

/** Formun ekranı web'de açılabiliyor mu: genel liste ya da web'e taşınmış özel ekran. */
export function isScreenReady(AScreen: FormScreen): boolean {
  return AScreen.kind === 'list' || (AScreen.kind === 'custom' && customScreenOf(AScreen.page.entity) !== undefined);
}
