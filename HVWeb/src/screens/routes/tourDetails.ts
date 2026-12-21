import type { ListRequest } from '../../api/entities';
import { num, type CascadeConfig } from './cascade';

const C_TOURS = 0;
const C_SERVICES = 1;
const C_CATEGORIES = 2;
const C_CANDIDATES = 3;
// GetExcursionDetailsList @View: 0 hizmet satırları, 1 turlar, 2 kategorideki hizmet kartları, 3 kategoriler.
const C_VIEW_SERVICES = 0;
const C_VIEW_TOURS = 1;
const C_VIEW_CANDIDATES = 2;
const C_VIEW_CATEGORIES = 3;

/**
 * Tur Detayları (10204; Sql 065; masaüstü TfrmTourDetails): solda turlar, ortada seçili turun hizmetleri; sağda
 * hizmet kategorileri ve seçili kategorinin hizmet kartları. "Add selected" sağ alttaki hizmeti seçili tura ekler
 * (sunucu sırayı turdaki en büyük sıra + 1 yazar), "Remove" seçili hizmet satırını siler.
 */
export const C_TOUR_DETAILS: CascadeConfig = {
  panes: [
    {
      title: 'Tours',
      entity: 'excursiondetails',
      idField: 'OwnerID',
      keyField: 'ExcursionID',
      parent: -1,
      columns: [
        { field: 'OwnerName', title: 'Name of Tour', kind: 'text' },
        { field: 'OwnerCode', title: 'Code', kind: 'text' },
        { field: 'OwnerID', title: 'Record Id', kind: 'text' },
      ],
    },
    {
      title: 'Services of the tour',
      entity: 'excursiondetails',
      idField: 'DetailsID',
      keyField: 'ServiceID',
      parent: C_TOURS,
      columns: [
        { field: 'ServiceName', title: 'Service', kind: 'text' },
        { field: 'Order', title: 'Order', kind: 'integer' },
        { field: 'Count', title: 'Count', kind: 'integer' },
        { field: 'Days', title: 'Day', kind: 'integer' },
        { field: 'Time', title: 'Arrival Time', kind: 'clock' },
        { field: 'DetailsID', title: 'Record Id', kind: 'text' },
        { field: 'CategoryName', title: 'Category', kind: 'text' },
      ],
      adds: [{ key: 'selected', label: 'Add selected service' }],
      canDelete: true,
    },
    {
      title: 'Categories',
      entity: 'excursiondetails',
      idField: 'CategoryID',
      keyField: 'CategoryID',
      parent: -1,
      columns: [
        { field: 'CategoryName', title: 'Category', kind: 'text' },
        { field: 'CategoryID', title: 'Record Id', kind: 'text' },
        { field: 'RecordCount', title: 'Count', kind: 'text' },
      ],
    },
    {
      title: 'Services',
      entity: 'excursiondetails',
      idField: 'ServiceID',
      keyField: 'ServiceID',
      parent: C_CATEGORIES,
      columns: [
        { field: 'ServiceName', title: 'Service', kind: 'text' },
        { field: 'ServiceCode', title: 'Code', kind: 'text' },
        { field: 'ServiceID', title: 'Record Id', kind: 'text' },
      ],
    },
  ],
  layout: [[C_TOURS], [C_SERVICES], [C_CATEGORIES, C_CANDIDATES]],
  columnShares: [28, 44, 28],
  listBody(APane, ASelection, ALanguage): ListRequest | null {
    if (APane === C_TOURS) return { Language: ALanguage, View: C_VIEW_TOURS };
    if (APane === C_CATEGORIES) return { Language: ALanguage, View: C_VIEW_CATEGORIES };
    if (APane === C_SERVICES) {
      const LTour = num(ASelection[C_TOURS], 'ExcursionID');
      return LTour === 0 ? null : { Language: ALanguage, View: C_VIEW_SERVICES, ExcursionID: LTour };
    }
    const LCategory = num(ASelection[C_CATEGORIES], 'CategoryID');
    return LCategory === 0 ? null : { Language: ALanguage, View: C_VIEW_CANDIDATES, CategoryID: LCategory };
  },
  picker() {
    return null;
  },
  addBody() {
    return {};
  },
  directAdd(APane, _AKey, ASelection) {
    const LTour = num(ASelection[C_TOURS], 'ExcursionID');
    const LService = num(ASelection[C_CANDIDATES], 'ServiceID');
    return APane === C_SERVICES && LTour > 0 && LService > 0 ? { ExcursionID: LTour, ServiceID: LService } : null;
  },
};
