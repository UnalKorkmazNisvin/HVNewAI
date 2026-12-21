// Simgeler: Fluent UI System Icons (MIT, @fluentui/svg-icons), Segoe Fluent Icons ile aynı aileden.
// Masaüstündeki Segoe karşılıkları catalog.ts'deki eşlemededir. SVG'ler derlemeye gömülür; Windows dışında da
// aynı görünür. Yeni simge: dosyayı içe aktarıp C_ICONS'a ekleyin (yalnızca içe aktarılanlar pakete girer).

import home from '@fluentui/svg-icons/icons/home_20_regular.svg?raw';
import arrowSync from '@fluentui/svg-icons/icons/arrow_sync_20_regular.svg?raw';
import person from '@fluentui/svg-icons/icons/person_20_regular.svg?raw';
import apps from '@fluentui/svg-icons/icons/apps_20_regular.svg?raw';
import document from '@fluentui/svg-icons/icons/document_20_regular.svg?raw';
import textBulletListLtr from '@fluentui/svg-icons/icons/text_bullet_list_ltr_20_regular.svg?raw';
import signOut from '@fluentui/svg-icons/icons/sign_out_20_regular.svg?raw';
import navigation from '@fluentui/svg-icons/icons/navigation_20_regular.svg?raw';
import search from '@fluentui/svg-icons/icons/search_20_regular.svg?raw';
import chevronDown from '@fluentui/svg-icons/icons/chevron_down_20_regular.svg?raw';
import chevronUp from '@fluentui/svg-icons/icons/chevron_up_20_regular.svg?raw';
import lockClosed from '@fluentui/svg-icons/icons/lock_closed_20_regular.svg?raw';
import shieldKeyhole from '@fluentui/svg-icons/icons/shield_keyhole_20_regular.svg?raw';
import library from '@fluentui/svg-icons/icons/library_20_regular.svg?raw';
import desktop from '@fluentui/svg-icons/icons/desktop_20_regular.svg?raw';
import grid from '@fluentui/svg-icons/icons/grid_20_regular.svg?raw';
import peopleTeam from '@fluentui/svg-icons/icons/people_team_20_regular.svg?raw';
import building from '@fluentui/svg-icons/icons/building_20_regular.svg?raw';
import map from '@fluentui/svg-icons/icons/map_20_regular.svg?raw';
import vehicleBus from '@fluentui/svg-icons/icons/vehicle_bus_20_regular.svg?raw';
import airplane from '@fluentui/svg-icons/icons/airplane_20_regular.svg?raw';
import dataPie from '@fluentui/svg-icons/icons/data_pie_20_regular.svg?raw';
import globe from '@fluentui/svg-icons/icons/globe_20_regular.svg?raw';
import box from '@fluentui/svg-icons/icons/box_20_regular.svg?raw';
import form from '@fluentui/svg-icons/icons/form_20_regular.svg?raw';
import print from '@fluentui/svg-icons/icons/print_20_regular.svg?raw';
import personBoard from '@fluentui/svg-icons/icons/person_board_20_regular.svg?raw';
import add from '@fluentui/svg-icons/icons/add_20_regular.svg?raw';
import deleteSvg from '@fluentui/svg-icons/icons/delete_20_regular.svg?raw';
import save from '@fluentui/svg-icons/icons/save_20_regular.svg?raw';
import dismiss from '@fluentui/svg-icons/icons/dismiss_20_regular.svg?raw';
import calendarLtr from '@fluentui/svg-icons/icons/calendar_ltr_20_regular.svg?raw';
import taskListLtr from '@fluentui/svg-icons/icons/task_list_ltr_20_regular.svg?raw';
import send from '@fluentui/svg-icons/icons/send_20_regular.svg?raw';
import people from '@fluentui/svg-icons/icons/people_20_regular.svg?raw';
import alert from '@fluentui/svg-icons/icons/alert_20_regular.svg?raw';
import mailRead from '@fluentui/svg-icons/icons/mail_read_20_regular.svg?raw';

const C_ICONS = {
  home,
  arrowSync,
  person,
  apps,
  document,
  textBulletListLtr,
  signOut,
  navigation,
  search,
  chevronDown,
  chevronUp,
  lockClosed,
  shieldKeyhole,
  library,
  desktop,
  grid,
  peopleTeam,
  building,
  map,
  vehicleBus,
  airplane,
  dataPie,
  globe,
  box,
  form,
  print,
  personBoard,
  add,
  delete: deleteSvg,
  save,
  dismiss,
  calendarLtr,
  taskListLtr,
  send,
  people,
  alert,
  mailRead,
} as const;

export type IconName = keyof typeof C_ICONS;

export function iconSvg(AName: IconName): string {
  return C_ICONS[AName];
}
