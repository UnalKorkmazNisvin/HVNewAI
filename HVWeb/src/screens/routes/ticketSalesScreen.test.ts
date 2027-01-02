import { act, createElement, type ComponentType } from 'react';
import { createRoot, type Root } from 'react-dom/client';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { EntityRow } from '../../api/entities';
import type { CustomScreenProps } from '../types';
import { TicketBookletsScreen } from './TicketBookletsScreen';
import { TicketSalesScreen } from './TicketSalesScreen';

const { request } = vi.hoisted(() => ({ request: vi.fn() }));
vi.mock('../../auth/AuthContext', () => ({ useAuth: () => ({ authorizedRequest: request }) }));
vi.mock('../../catalog/CatalogContext', () => ({ useCatalog: () => ({ grants: {} }) }));
vi.mock('../../lib/catalog', async (AOriginal) => ({ ...(await AOriginal<object>()), can: () => true }));

(globalThis as Record<string, unknown>).IS_REACT_ACT_ENVIRONMENT = true;

let entryOpen = 1;
let host: HTMLDivElement;
let root: Root;

const C_SALE = {
  TicketSaleID: 1, TicketID: 101, TicketCode: 'A-1', GuideID: 7, ExcursionID: 1, ExcursionName: 'Boat', HotelID: 21, HotelName: 'Hotel A', OperatorID: 5,
  ClientName: 'Client A', Adult: 2, Child: 0, Infant: 0, TotalPax: 2, SellingID: 14184, PaymentID: 16418, Amount: 80, CurrencyCode: 'EUR', Status: 1,
  IsSettled: 0, IsDayLocked: 0, RowVersion: 9,
};
const C_CHOICES = [
  ['Guide', 7, 'Guide A'], ['Tour', 1, 'Boat'], ['Tour', 2, 'City'], ['Hotel', 21, 'Hotel A'], ['Hotel', 22, 'Hotel B'], ['Operator', 5, 'Operator A'],
  ['Selling', 14184, 'Normal'], ['Payment', 16418, 'Cash'], ['Title', 13078, 'Mr'],
];

async function answer(APath: string, AOptions?: { method?: string; body?: EntityRow }): Promise<unknown> {
  const LBody = AOptions?.body ?? {};
  const list = (AItems: EntityRow[]) => ({ items: AItems, total: AItems.length });
  if (!APath.endsWith('/list')) return { id: 1 };
  if (APath.includes('ticketpaxes')) return list([{ TicketPaxID: 11, TicketSaleID: 1, FullName: 'Client A', IsNoShow: 0, RowVersion: 4 }]);
  if (APath.includes('ticketbooklets')) {
    if (LBody.View === 2) return list([{ GuideID: 7, GuideName: 'Guide A', Serial: 'A', NextNo: 51, Free: 3, EntryOpen: entryOpen }]);
    return list(LBody.View === 0 ? [{ BookletID: 3, Serial: 'A', FirstNo: 1, LastNo: 50, RowVersion: 2 }] : [{ TicketID: 101, TicketCode: 'A-1', Status: 0 }]);
  }
  switch (LBody.View) {
    case 1: return list([...C_CHOICES.map(([Kind, ID, Name]) => ({ Kind, ID, Name, ParentID: 0 })), { Kind: 'EntryOpen', ID: entryOpen, Name: '' }]);
    case 2: return list([{ HotelID: 22, HotelName: 'Hotel B', Guests: 12 }]);
    case 3: return list([1, 2].map((N) => ({ BookingRoomID: 500, FullName: `Guest ${N}`, OperatorID: 5, OperatorCode: 'OP', Voucher: 'V5', Adult: 2, Child: 1, Infant: 0 })));
    case 4: return list([{ TicketID: 200, TicketCode: 'A-10' }]);
    case 5: return list([{ ContractID: 9, Amount: 100, CurrencyCode: 'EUR', PickupTime: '07:45' }]);
    case 6: return list([{ ...C_SALE, TicketPaxID: 11, FullName: 'Client A' }]);
    case 7: return list([]);
    default: return list([C_SALE]);
  }
}

const settle = () => act(async () => void (await new Promise((R) => setTimeout(R, 20))));
const button = (AText: string) => [...host.querySelectorAll('button')].find((B) => B.textContent === AText) as HTMLButtonElement;
const calls = (AMethod: string) => request.mock.calls.filter(([, O]) => O?.method === AMethod);
const saves = () => [...calls('PUT'), ...calls('POST').filter(([P]) => !String(P).endsWith('/list'))];

async function click(AText: string) {
  await act(async () => button(AText).click());
  await settle();
}

async function type(AField: string, AValue: string) {
  const LInput = host.querySelector<HTMLInputElement | HTMLSelectElement>(`#record-${AField}`);
  if (!LInput) throw new Error(`no field ${AField}`);
  await act(async () => {
    Object.getOwnPropertyDescriptor(Object.getPrototypeOf(LInput), 'value')?.set?.call(LInput, AValue);
    LInput.dispatchEvent(new Event(LInput instanceof HTMLSelectElement ? 'change' : 'input', { bubbles: true }));
  });
  await settle();
}

async function open(AScreen: ComponentType<CustomScreenProps>, AType: number, AFormId: number) {
  await act(async () => {
    root.render(createElement(AScreen, { page: { entity: 'ticketsales', recordType: AType }, formId: AFormId, title: '', listLanguage: 'EN' } as never));
  });
  await settle();
  await settle();
}

beforeEach(() => {
  entryOpen = 1;
  request.mockImplementation(answer);
  host = document.body.appendChild(document.createElement('div'));
  root = createRoot(host);
});

afterEach(() => {
  act(() => root.unmount());
  host.remove();
  request.mockReset();
});

describe('ticket sales screen', () => {
  it('sells a ticket to the guests in the hotel', async () => {
    await open(TicketSalesScreen, 0, 10318);
    await click('New Ticket');
    await type('GuideID', '7');
    // Rehberin misafiri olan otel başta, ilk boş bilet seçilidir.
    expect(host.querySelector<HTMLSelectElement>('#record-TicketID')?.value).toBe('200');
    expect([...host.querySelectorAll('#record-HotelID option')].map((O) => O.textContent)).toEqual(['', 'Hotel B (12)', 'Hotel A']);
    await type('HotelID', '22');
    await type('BookingRoomID', '500');
    await type('ExcursionID', '2');
    expect(host.textContent).toContain('Amount: 100.00 EUR');
    await click('Save');
    // Oda numarası boş: önce sorulur.
    expect(saves()).toHaveLength(0);
    expect(host.textContent).toContain('Room number did not entered');
    await type('RoomNumber', '305');
    await click('Save');
    expect(saves()).toHaveLength(1);
    expect(saves()[0][1].body).toMatchObject({
      GuideID: 7, TicketID: 200, HotelID: 22, ExcursionID: 2, BookingRoomID: 500, OperatorID: 5, ClientName: 'Guest 1', Voucher: 'V5', Adult: 2, Child: 1,
      PickupTime: '07:45', RoomNumber: '305', SellingID: 14184, PaymentID: 16418,
    });
    expect(host.querySelector('form.record-panel')).toBeNull();
  });

  it('asks for the reason before a ticket is cancelled', async () => {
    await open(TicketSalesScreen, 0, 10318);
    await click('Cancel Ticket');
    await click('Save');
    expect(saves()).toHaveLength(0);
    await type('CancelNote', 'Ill');
    await click('Save');
    expect(saves()[0][1].body).toEqual({ CancelNote: 'Ill', Status: 3, RowVersion: 9 });
  });

  it('deletes a sale only after the second click', async () => {
    await open(TicketSalesScreen, 0, 10318);
    await click('Set as Free');
    expect(calls('DELETE')).toHaveLength(0);
    await click('Confirm set as free');
    expect(calls('DELETE').map(([P]) => P)).toEqual(['v1/entities/ticketsales/1']);
  });

  it('marks a no show in the tour explorer, where tickets are not entered', async () => {
    await open(TicketSalesScreen, 1, 10317);
    expect(button('New Ticket')).toBeUndefined();
    await click('All Names');
    await click('No Show');
    await type('AllPaxes', '1');
    await click('Save');
    expect(saves()[0][0]).toBe('v1/entities/ticketpaxes/11');
    expect(saves()[0][1].body).toEqual({ IsNoShow: 1, AllPaxes: 1, NoShowNote: '', RowVersion: 4 });
  });

  it('is view only while tickets are sold in the old system', async () => {
    entryOpen = 0;
    await open(TicketSalesScreen, 0, 10318);
    expect(host.textContent).toContain('This screen is view only.');
    for (const LText of ['New Ticket', 'Same Clients', 'Edit', 'Recalculate', 'Cancel Ticket', 'Set as Free', 'No Show']) expect(button(LText).disabled).toBe(true);
  });
});

describe('ticket booklets screen', () => {
  it('opens a booklet with the next numbers', async () => {
    await open(TicketBookletsScreen, 0, 10320);
    await click('New');
    await click('Save');
    expect(saves()[0][1].body).toMatchObject({ GuideID: 7, Serial: 'A', FirstNo: 51, LastNo: 100 });
  });

  it('is view only while tickets are sold in the old system', async () => {
    entryOpen = 0;
    await open(TicketBookletsScreen, 0, 10320);
    expect(host.textContent).toContain('This screen is view only.');
    expect(button('New').disabled).toBe(true);
    expect(button('Edit').disabled).toBe(true);
    expect(button('Remove')).toBeUndefined();
  });
});
