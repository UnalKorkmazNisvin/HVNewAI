import type { EntityRow, ListRequest } from '../../api/entities';
import { text, type ContractChoices } from './contracts';

/** EDF & Giata Control (form 10249; Sql 146; masaüstü TfrmEdfControl). */
export const C_ENTITY_EDF_HOTELS = 'edfhotels';
export const C_ENTITY_EDF_CONTRACTS = 'edfcontracts';
export const C_ENTITY_EDF_DOCUMENTS = 'edfdocuments';
export const C_VIEW_LISTED = 0;
export const C_VIEW_EXPORTED = 1;
/** Sunucunun üst sınırı. */
export const C_EDF_PAGE_SIZE = 500;
/** Sql 146 @Document. */
export const C_DOCUMENTS = [
  { id: 1, text: 'Contract', fileName: 'Contract' },
  { id: 2, text: 'Min Stay', fileName: 'MinStay' },
  { id: 3, text: 'Allotment', fileName: 'Allotment' },
] as const;

export interface EdfFilter {
  seasonId: number;
  operatorId: number;
  status: number;
  search: string;
}

/** Ekranın açılış süzgeci: sunucunun IsDefault dediği satırlar; operatör yoksa listenin ilki (belge bir operatör içindir). */
export function defaultFilter(AItems: EntityRow[], AChoices: ContractChoices): EdfFilter {
  const LDefault = (AKind: string) => Number(AItems.find((R) => R.Kind === AKind && Number(R.IsDefault) === 1)?.ID ?? 0);
  return {
    seasonId: LDefault('Season'),
    operatorId: LDefault('Operator') || (AChoices.get('Operator')?.[0]?.id ?? 0),
    status: LDefault('Status'),
    search: '',
  };
}

export function edfContractsRequest(ALanguage: string, AFilter: EdfFilter): ListRequest {
  return {
    Language: ALanguage,
    SeasonID: AFilter.seasonId,
    OperatorID: AFilter.operatorId,
    Status: AFilter.status,
    Search: AFilter.search.trim(),
    PageSize: C_EDF_PAGE_SIZE,
  };
}

/** Dizi, yordamın metin parametresidir: JSON metni olarak gider. */
export function addHotelsBody(AHotelIds: Iterable<number>): EntityRow {
  return { HotelIDs: JSON.stringify([...AHotelIds]) };
}

export function documentFileName(ADocument: EntityRow): string {
  const LKind = C_DOCUMENTS.find((D) => D.id === Number(ADocument.Document))?.fileName ?? '';
  return `${text(ADocument.TruvaID)}_${text(ADocument.RevisionID)}_${LKind}.xml`;
}
