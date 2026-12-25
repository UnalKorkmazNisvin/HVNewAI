import type { EntityRow, ListRequest } from '../../api/entities';

/** Otel kontratları (form 10239 / 10240 / 10241 / 10242; Sql 093 ve 096; masaüstü TfrmContracts). */
export const C_ENTITY_CONTRACTS = 'contracts';
export const C_ENTITY_REVISIONS = 'contractrevisions';
export const C_ENTITY_SHARES = 'contractshares';
export const C_ENTITY_CANCELLATIONS = 'contractcancellations';
export const C_ENTITY_PERIODS = 'contractperiods';
export const C_ENTITY_ROOMS = 'contractrooms';
export const C_ENTITY_ROOM_PAXES = 'contractroompaxes';
export const C_ENTITY_ROOM_SHARES = 'contractroomshares';
/** Sayfa türleri ([system].[EntityFormID]): menüden açılan form ekranı kendi sekmesiyle açar. */
export const C_TYPE_PERIODS = 2;
export const C_TYPE_ROOMS = 3;
export const C_VIEW_CHOICES = 1;
export const C_PAGE_SIZE = 100;

export interface Choice {
  id: number;
  name: string;
}

/** Seçim listeleri tek istekle gelir (@View = 1): Kind -> seçenekler, sunucunun sırasıyla. */
export type ContractChoices = ReadonlyMap<string, Choice[]>;

export interface ContractFilter {
  search: string;
  seasonId: number;
  operatorId: number;
  usageId: number;
  status: number;
}

export const C_NO_FILTER: ContractFilter = { search: '', seasonId: 0, operatorId: 0, usageId: 0, status: 0 };

/** Kartta gösterilen alan; value kullanıcı verisidir, yalnızca başlık (ve flag değeri) çevrilir. */
export interface ContractField {
  label: string;
  value: string;
  translate?: boolean;
  wide?: boolean;
}

export const text = (AValue: unknown) => (AValue === null || AValue === undefined ? '' : String(AValue));

/** 0 "belirtilmedi" demektir ve boş gösterilir. */
export const numberText = (AValue: unknown) => (Number(AValue ?? 0) === 0 ? '' : String(AValue));

export const flagText = (AValue: unknown) => (Number(AValue ?? 0) === 1 ? 'Yes' : 'No');

export function parseChoices(AItems: EntityRow[]): ContractChoices {
  const LResult = new Map<string, Choice[]>();
  for (const LRow of AItems) {
    const LKind = text(LRow.Kind);
    const LList = LResult.get(LKind) ?? [];
    LList.push({ id: Number(LRow.ID ?? 0), name: text(LRow.Name) });
    LResult.set(LKind, LList);
  }
  return LResult;
}

/** Seçim listesinde olmayan (ör. pasif) kayıt numarasıyla gösterilir. */
export function choiceName(AChoices: ContractChoices, AKind: string, AId: unknown): string {
  const LId = Number(AId ?? 0);
  if (LId === 0) return '';
  return AChoices.get(AKind)?.find((C) => C.id === LId)?.name || `#${LId}`;
}

export function contractsRequest(ALanguage: string, AFilter: ContractFilter, APage: number): ListRequest {
  return {
    Language: ALanguage,
    SeasonID: AFilter.seasonId,
    OperatorID: AFilter.operatorId,
    UsageID: AFilter.usageId,
    Status: AFilter.status,
    Search: AFilter.search.trim(),
    Page: APage,
    PageSize: C_PAGE_SIZE,
  };
}

/** "1 - 3"; iki sınır aynıysa tek sayı. */
export function limitText(AMin: unknown, AMax: unknown): string {
  const LMin = Number(AMin ?? 0);
  const LMax = Number(AMax ?? 0);
  return LMin === LMax ? String(LMax) : `${LMin} - ${LMax}`;
}

/** Seçilen oda; revizyonda yoksa ilk oda. Oda RoomID ile izlenir: revizyon değişince aynı oda seçili kalır. */
export function roomOf(ARooms: EntityRow[], ARoomId: number): EntityRow | undefined {
  return ARooms.find((R) => Number(R.RoomID) === ARoomId) ?? ARooms[0];
}

/** "101 - 200 / 2764"; kayıt yoksa "0". */
export function rangeText(APage: number, ARowCount: number, ATotal: number): string {
  if (ARowCount === 0) return '0';
  const LFirst = (APage - 1) * C_PAGE_SIZE;
  return `${LFirst + 1} - ${LFirst + ARowCount} / ${ATotal}`;
}

const joined = (ASeparator: string, ...AParts: string[]) => AParts.filter((P) => P !== '').join(ASeparator);

/** Kontrat kartının alanları, masaüstündeki sırayla. */
export function contractFields(ARecord: EntityRow, AChoices: ContractChoices): ContractField[] {
  const choice = (ALabel: string, AKind: string): ContractField => ({ label: ALabel, value: choiceName(AChoices, AKind, ARecord[`${AKind}ID`]) });
  const flag = (ALabel: string, AName: string): ContractField => ({ label: ALabel, value: flagText(ARecord[AName]), translate: true });
  return [
    { label: 'Hotel', value: text(ARecord.HotelName) },
    { label: 'Tour Operator', value: text(ARecord.OperatorName) },
    choice('Company', 'Company'),
    choice('Season', 'Season'),
    choice('Board', 'Board'),
    choice('Currency', 'Currency'),
    choice('Market', 'Market'),
    choice('Usage', 'Usage'),
    { label: 'Buying Contract', value: numberText(ARecord.BuyingContractID) },
    { label: 'Signed By', value: text(ARecord.SignedBy) },
    { label: 'Signed for the Hotel By', value: joined(' / ', text(ARecord.HotelSignedBy), text(ARecord.HotelSignedByEx)) },
    flag('Exportable', 'IsExporting'),
    flag('Shareable', 'IsShareable'),
    choice('Payment', 'Payment'),
    { label: 'Payment Day', value: joined(' | ', numberText(ARecord.PaymentDay), choiceName(AChoices, 'PaymentDay', ARecord.PaymentDayID)) },
    flag('Direct Payment', 'IsDirectPayment'),
    choice('Pricing', 'Pricing'),
    choice('Application', 'Application'),
    choice('Duration', 'Duration'),
    choice('Children', 'Children'),
    { label: 'Age of Infant', value: numberText(ARecord.InfantAge) },
    { label: 'Min Rooms', value: numberText(ARecord.MinRooms) },
    { label: 'Minimum Stay', value: numberText(ARecord.MinStay) },
    { label: 'Countries', value: text(ARecord.Countries), wide: true },
  ];
}
