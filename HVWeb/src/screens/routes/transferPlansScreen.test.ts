import { act, createElement, type ComponentType } from 'react';
import { createRoot, type Root } from 'react-dom/client';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { EntityRow } from '../../api/entities';
import type { CustomScreenProps } from '../types';
import { TransferPlansScreen } from './TransferPlansScreen';

const { request } = vi.hoisted(() => ({ request: vi.fn() }));
vi.mock('../../auth/AuthContext', () => ({ useAuth: () => ({ authorizedRequest: request }) }));
vi.mock('../../catalog/CatalogContext', () => ({ useCatalog: () => ({ grants: {} }) }));
vi.mock('../../lib/catalog', async (AOriginal) => ({ ...(await AOriginal<object>()), can: () => true }));

(globalThis as Record<string, unknown>).IS_REACT_ACT_ENVIRONMENT = true;

let entryOpen = 1;
let host: HTMLDivElement;
let root: Root;

const C_TASK = {
  TransferTaskID: 501, TaskNo: 1, PlanCode: 'A', TypeID: 15804, ExcursionID: 1, ExcursionName: 'Boat', StartTime: '07:15', EndTime: '12:15', VehicleID: 71,
  VehicleTypeID: 61, Plate: 'P1', DriverID: 0, Seats: 16, FreeSeats: 11, IsApproved: 0, IsFinished: 0, RowVersion: 9,
};
const C_TICKET = { TicketSaleID: 1, TicketCode: 'A-1', ExcursionID: 1, HotelName: 'Hotel A', Adult: 2, PickupCode: 'A', DropCode: 'A', PlanTime: '08:15', PickupTaskID: 501, DropTaskID: 501 };
const C_OPEN = { TicketSaleID: 3, TicketCode: 'A-3', ExcursionID: 2, HotelName: 'Hotel B', Adult: 1, PickupCode: '', DropCode: '' };

async function answer(APath: string, AOptions?: { method?: string; body?: EntityRow }): Promise<unknown> {
  const LBody = AOptions?.body ?? {};
  const list = (AItems: EntityRow[]) => ({ items: AItems, total: AItems.length });
  if (!APath.endsWith('/list')) return { id: 1 };
  if (APath.includes('tourdaylocks'))
    return list([
      { ExcursionID: 1, ExcursionName: 'Boat', TourDate: '2026-05-10', TotalPax: 4, Unplanned: 0, TourDayLockID: 0, IsLocked: 0 },
      { ExcursionID: 2, ExcursionName: 'City', TourDate: '2026-05-10', TotalPax: 1, Unplanned: 1, TourDayLockID: 8, IsLocked: 1 },
    ]);
  if (APath.includes('transfertasks'))
    return list(LBody.View === 1
      ? [['Type', 15804, 'Daily'], ['Tour', 1, 'Boat'], ['Vehicle', 71, 'M-01'], ['Guide', 7, 'Guide A'], ['EntryOpen', entryOpen, '']].map(([Kind, ID, Name]) => ({ Kind, ID, Name, ParentID: 0 }))
      : [C_TASK]);
  if (LBody.View === 1) return list([{ ...C_TICKET, TicketSaleIDs: '1,2', Tickets: 2, Adult: 4 }, { ...C_OPEN, TicketSaleIDs: '3', Tickets: 1 }]);
  return list(LBody.Unplanned === 1 ? [C_OPEN] : [C_TICKET, { ...C_TICKET, TicketSaleID: 2, TicketCode: 'A-2' }, C_OPEN]);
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

async function clickRow(AText: string) {
  await act(async () => ([...host.querySelectorAll('tbody tr')].find((R) => R.textContent?.startsWith(AText)) as HTMLElement).click());
  await settle();
}

async function open() {
  await act(async () => {
    root.render(createElement(TransferPlansScreen as ComponentType<CustomScreenProps>, { page: { entity: 'transfertasks', recordType: 0 }, formId: 10319, title: '', listLanguage: 'EN' } as never));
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

describe('transfer plans screen', () => {
  it('plans every ticket of a hotel', async () => {
    await open();
    expect(host.textContent).toContain('Hotels: 2 | 5 + 0 + 0');
    await click('Set Plan');
    await type('PickupCode', 'B');
    await type('PlanTime', '8:30');
    await click('Save');
    expect(saves()[0][0]).toBe('v1/entities/ticketplans/1');
    expect(saves()[0][1].body).toEqual({ PickupCode: 'B', DropCode: 'A', PlanTime: '08:30', OtherSales: '1,2' });
  });

  it('shows the tour that was chosen and locks its day', async () => {
    await open();
    expect(button('Lock Day').disabled).toBe(true);
    await clickRow('Boat');
    expect(host.textContent).not.toContain('Hotel B');
    await click('Lock Day');
    expect(saves()[0][1].body).toEqual({ ExcursionID: 1, TourDate: '2026-05-10', IsLocked: 1 });
    await clickRow('City');
    await click('Unlock Day');
    const [LPath, LOptions] = calls('PUT')[0];
    expect(LPath).toBe('v1/entities/tourdaylocks/8');
    expect(LOptions.body).toMatchObject({ ExcursionID: 2, IsLocked: 0 });
  });

  it('edits, approves and removes a task', async () => {
    await open();
    await click('Tasks');
    await click('Edit');
    await type('GuideID', '7');
    await type('StartTime', '');
    await click('Save');
    expect(saves()[0][0]).toBe('v1/entities/transfertasks/501');
    expect(saves()[0][1].body).toMatchObject({ GuideID: 7, StartTime: '', EndTime: '12:15', VehicleID: 71, DriverID: 0, RowVersion: 9 });
    expect(saves()[0][1].body).not.toHaveProperty('PlanCode');
    await click('Approve');
    expect(saves()[1][1].body).toEqual({ IsApproved: 1, RowVersion: 9 });
    await click('Remove');
    expect(calls('DELETE')).toHaveLength(0);
    await click('Confirm remove');
    expect(calls('DELETE').map(([P]) => P)).toEqual(['v1/entities/transfertasks/501']);
  });

  it('opens a task for the chosen tour on the day shown', async () => {
    await open();
    await clickRow('Boat');
    await click('Tasks');
    await click('New Task');
    await click('Save');
    expect(saves()).toHaveLength(0);
    await type('PlanCode', 'C');
    await click('Save');
    expect(saves()[0][1].body).toMatchObject({ TypeID: 15804, ExcursionID: 1, PlanCode: 'C' });
    expect(saves()[0][1].body.TourDate).toMatch(/^\d{4}-\d\d-\d\d$/);
  });

  it('plans a ticket that was left out', async () => {
    await open();
    await click('Unplanned');
    expect(host.textContent).toContain('Date To');
    await click('Set Plan');
    await type('PickupCode', 'A');
    await click('Save');
    expect(saves()[0][0]).toBe('v1/entities/ticketplans/3');
    expect(saves()[0][1].body).toMatchObject({ PickupCode: 'A', DropCode: '', OtherSales: '' });
  });

  it('is view only while transfers are planned in the old system', async () => {
    entryOpen = 0;
    await open();
    expect(host.textContent).toContain('This screen is view only.');
    await clickRow('Boat');
    for (const LText of ['Lock Day', 'Set Plan', 'Clear Plan']) expect(button(LText).disabled).toBe(true);
    await click('Tasks');
    for (const LText of ['New Task', 'Edit', 'Approve', 'Set as Finished', 'Remove']) expect(button(LText).disabled).toBe(true);
  });
});
