import type { AuthorizedRequest } from '../../src/api/entities';
import type { Language, Texts } from './texts';

// hotel/... uçları (HotelPortalService.pas, Sql\136). Alan adları sunucunun yanıtıyla aynıdır.

export type RequestView = 'waiting' | 'answered' | 'cancelled';

/** RequestType: 1 yeni, 2 değişiklik, 3 iptal */
export const C_TYPE_CANCEL = 3;
/** Status: 1 bekliyor, 2 teyitli, 3 reddedildi */
export const C_STATUS_WAITING = 1;
export const C_STATUS_CONFIRMED = 2;
export const C_STATUS_REJECTED = 3;
export const C_PAGE_SIZE = 50;
export const C_MAX_CONFIRMATION_NO = 40;
export const C_MAX_REASON = 400;

export interface PortalHotel {
  hotelID: number;
  hotelCode: string;
  hotelName: string;
  waiting: number;
  overdue: number;
}

export interface PortalUser {
  fullName: string;
  isOpen: boolean;
  hotels: PortalHotel[];
}

export interface PortalRequest {
  confirmationID: number;
  rowVersion: number;
  requestType: number;
  status: number;
  hotelID: number;
  hotelName: string;
  voucher: string;
  operatorCode: string | null;
  roomName: string | null;
  boardCode: string | null;
  arrivalDate: string | null;
  departureDate: string | null;
  nights: number | null;
  adult: number | null;
  child: number | null;
  infant: number | null;
  sentAt: string | null;
  dueAt: string | null;
  isOverdue: boolean;
  answeredAt: string | null;
  confirmationNo: string;
  reason: string;
}

export interface PortalRequestRow extends PortalRequest {
  guestName: string | null;
  totalCount: number;
}

export interface PortalGuest {
  firstName: string;
  lastName: string;
  /** 1 yetişkin, 2 çocuk, 3 bebek */
  guestType: number;
  age: number | null;
}

export interface PortalFlight {
  /** 1 geliş, 2 dönüş */
  direction: number;
  flightDate: string | null;
  flightCode: string;
  portFrom: string;
  portTo: string;
  takeOff: string | null;
  landing: string | null;
}

export interface PortalRequestDetail extends PortalRequest {
  countryCode: string | null;
  isHoneymoon: boolean;
  isDirectPayment: boolean;
  guests: PortalGuest[];
  flights: PortalFlight[];
}

export interface RequestFilter {
  view: RequestView;
  hotelID: number;
  search: string;
  arrivalFrom: string;
  arrivalTo: string;
  page: number;
}

export interface PortalAnswer {
  confirmationID: number;
  rowVersion: number;
  isConfirmed: boolean;
  confirmationNo?: string;
  reason?: string;
}

export function requestsApi(ARequest: AuthorizedRequest) {
  return {
    me(ALanguage: Language, ASignal?: AbortSignal): Promise<PortalUser> {
      return ARequest<PortalUser>('hotel/me', { query: { Language: ALanguage }, signal: ASignal });
    },
    async list(AFilter: RequestFilter, ALanguage: Language, ASignal?: AbortSignal): Promise<{ rows: PortalRequestRow[]; total: number }> {
      const LResponse = await ARequest<{ items: PortalRequestRow[] }>('hotel/confirmations/list', {
        method: 'POST',
        body: {
          ...AFilter,
          search: AFilter.search.trim(),
          arrivalFrom: AFilter.arrivalFrom || null,
          arrivalTo: AFilter.arrivalTo || null,
          pageSize: C_PAGE_SIZE,
          language: ALanguage,
        },
        signal: ASignal,
      });
      return { rows: LResponse.items, total: LResponse.items[0]?.totalCount ?? 0 };
    },
    detail(AConfirmationID: number, ALanguage: Language, ASignal?: AbortSignal): Promise<PortalRequestDetail> {
      return ARequest<PortalRequestDetail>(`hotel/confirmations/${AConfirmationID}`, { query: { Language: ALanguage }, signal: ASignal });
    },
    answer(AAnswers: PortalAnswer[]): Promise<{ answered: number }> {
      return ARequest<{ answered: number }>('hotel/confirmations/answer', { method: 'POST', body: { answers: AAnswers } });
    },
  };
}

export function confirmAnswer(ARow: PortalRequest, AConfirmationNo = ''): PortalAnswer {
  return { confirmationID: ARow.confirmationID, rowVersion: ARow.rowVersion, isConfirmed: true, confirmationNo: AConfirmationNo.trim() };
}

export function rejectAnswer(ARow: PortalRequest, AReason: string): PortalAnswer {
  return { confirmationID: ARow.confirmationID, rowVersion: ARow.rowVersion, isConfirmed: false, reason: AReason.trim() };
}

/** '2027-05-01' -> '01.05.2027'. Tarih saat dilimine çevrilmez (gün kaymasın). */
export function dateText(AValue: string | null): string {
  const LParts = (AValue ?? '').slice(0, 10).split('-');
  return LParts.length === 3 ? `${LParts[2]}.${LParts[1]}.${LParts[0]}` : '';
}

/** UTC zamanı kullanıcının saatiyle: '01.05.2027 14:30' */
export function timeText(AValue: string | null): string {
  if (!AValue) return '';
  const LDate = new Date(AValue);
  if (Number.isNaN(LDate.getTime())) return '';
  const LTwo = (ANumber: number) => String(ANumber).padStart(2, '0');
  return `${LTwo(LDate.getDate())}.${LTwo(LDate.getMonth() + 1)}.${LDate.getFullYear()} ${LTwo(LDate.getHours())}:${LTwo(LDate.getMinutes())}`;
}

/** '2+1+0'; kişi sayısı bilinmiyorsa boş */
export function paxText(ARow: PortalRequest): string {
  return ARow.adult === null ? '' : `${ARow.adult}+${ARow.child ?? 0}+${ARow.infant ?? 0}`;
}

export function typeText(AType: number, ATexts: Texts): string {
  return [ATexts.typeNew, ATexts.typeChange, ATexts.typeCancel][AType - 1] ?? '';
}

export function statusText(AStatus: number, ATexts: Texts): string {
  return [ATexts.statusWaiting, ATexts.statusConfirmed, ATexts.statusRejected][AStatus - 1] ?? '';
}
