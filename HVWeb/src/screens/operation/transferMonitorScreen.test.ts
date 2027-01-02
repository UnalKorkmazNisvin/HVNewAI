import { act, createElement, type ComponentType } from 'react';
import { createRoot, type Root } from 'react-dom/client';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { EntityRow } from '../../api/entities';
import type { CustomScreenProps } from '../types';
import { TransferMonitorScreen } from './TransferMonitorScreen';
import { monitorCell, monitorClass, rowColumns, rowsRequest } from './transferMonitor';

const { request } = vi.hoisted(() => ({ request: vi.fn() }));
vi.mock('../../auth/AuthContext', () => ({ useAuth: () => ({ authorizedRequest: request }) }));

(globalThis as Record<string, unknown>).IS_REACT_ACT_ENVIRONMENT = true;

let host: HTMLDivElement;
let root: Root;

const C_DAY = '2026-05-10';
const C_FLIGHTS = [
  { FlightID: 1, FlightDate: C_DAY, Direction: 1, FlightKey: 'XQ1|DUS|AYT', FlightCode: 'XQ1', PortFrom: 'DUS', PortTo: 'AYT', Adult: 4, Child: 1, Infant: 0, Unplanned: 2 },
  { FlightID: 2, FlightDate: C_DAY, Direction: 2, FlightKey: 'XQ2|AYT|DUS', FlightCode: 'XQ2', PortFrom: 'AYT', PortTo: 'DUS', Adult: 3, Child: 0, Infant: 1, Unplanned: 0 },
];
const C_TASKS = [
  { TransferTaskID: 600, TaskDate: C_DAY, TaskNo: 1, PlanCode: 'A1', TypeName: 'Arrival', Adult: 2, Seats: 5, FreeSeats: 3, IsApproved: 1 },
  { TransferTaskID: 601, TaskDate: C_DAY, TaskNo: 2, PlanCode: 'T1', TypeName: 'Excursion', ExcursionName: 'Boat', Adult: 9, Seats: 5, FreeSeats: -4 },
];
const C_GUESTS = [{ GuestTransferID: 1, FlightCode: 'XQ1', GuestNames: 'MUSTER Max', HotelName: 'Hotel A', Adult: 2, Child: 1, Infant: 0 }];

const settle = () => act(async () => void (await new Promise((R) => setTimeout(R, 20))));
const lists = (AEntity: string): EntityRow[] => request.mock.calls.filter(([P]) => String(P).includes(AEntity)).map(([, O]) => O.body);

async function click(AText: string, ASelector = 'button') {
  await act(async () => ([...host.querySelectorAll(ASelector)].find((B) => B.textContent?.startsWith(AText)) as HTMLElement).click());
  await settle();
}

async function change(AElement: Element | null, AValue: string) {
  await act(async () => {
    Object.getOwnPropertyDescriptor(Object.getPrototypeOf(AElement), 'value')?.set?.call(AElement, AValue);
    AElement?.dispatchEvent(new Event(AElement instanceof HTMLSelectElement ? 'change' : 'input', { bubbles: true }));
  });
  await settle();
}

async function open(AType: number) {
  await act(async () => {
    root.render(createElement(TransferMonitorScreen as ComponentType<CustomScreenProps>, { page: { entity: 'operationtasks', recordType: AType }, formId: 1, title: '', listLanguage: 'EN' } as never));
  });
  await settle();
  await settle();
}

beforeEach(() => {
  request.mockImplementation(async (APath: string) => {
    const LItems = APath.includes('operationflights') ? C_FLIGHTS : APath.includes('operationtasks') ? C_TASKS : C_GUESTS;
    return { items: LItems, total: LItems.length };
  });
  host = document.body.appendChild(document.createElement('div'));
  root = createRoot(host);
});

afterEach(() => {
  act(() => root.unmount());
  host.remove();
  request.mockReset();
});

describe('transfer monitor screens', () => {
  it('opens the operation monitor with the passengers and shows the tours among the tasks', async () => {
    await open(1);
    expect(host.textContent).toContain('Passengers: 2 + 1 + 0');
    expect(host.querySelectorAll('section')).toHaveLength(1);
    expect(host.querySelector('select')?.options).toHaveLength(3);
    await click('Tasks');
    expect(host.textContent).toContain('Tasks: 2');
    expect(host.textContent).toContain('Boat');
    await change(host.querySelector('select'), '4');
    expect(lists('operationtasks').at(-1)).toMatchObject({ Type: 1, Direction: 4 });
    await click('Passengers');
    expect(lists('operationguests').at(-1)).toMatchObject({ Type: 1, Direction: 0 });
  });

  it('reads the passengers of the chosen flight', async () => {
    await open(4);
    expect(host.textContent).toContain('Flights: 2 | 7 + 1 + 1 | Unplanned: 2');
    expect(lists('operationguests')[0]).toMatchObject({ Type: 4, View: 0, FlightKey: 'XQ1|DUS|AYT', Direction: 1, DateFrom: C_DAY, DateTo: C_DAY });
    await act(async () => (host.querySelectorAll('tbody tr')[1] as HTMLElement).click());
    await settle();
    expect(lists('operationguests').at(-1)).toMatchObject({ FlightKey: 'XQ2|AYT|DUS', Direction: 2 });
    await click('Refresh');
    expect(host.querySelector('tr.selected')?.textContent).toContain('XQ2');
  });

  it('starts aircraft operations with a week and the hotels', async () => {
    await open(3);
    const LBody = lists('operationflights')[0];
    expect((Date.parse(String(LBody.DateTo)) - Date.parse(String(LBody.DateFrom))) / 86400000).toBe(6);
    expect(lists('operationguests')[0]).toMatchObject({ View: 1 });
  });

  it('searches only after refresh', async () => {
    await open(5);
    const LCount = lists('operationtasks').length;
    await change(host.querySelector('input[type=search]'), ' A1 ');
    expect(lists('operationtasks')).toHaveLength(LCount);
    await click('Refresh');
    expect(lists('operationtasks').at(-1)).toMatchObject({ Type: 5, Search: 'A1' });
    expect(lists('operationguests').at(-1)).toMatchObject({ TransferTaskID: 600 });
  });

  it('shows the error of the server', async () => {
    request.mockRejectedValue(new Error('x'));
    await open(2);
    expect(host.querySelector('[role=alert]')?.textContent).toBe('The list could not be loaded.');
  });
});

describe('transfer monitor rows', () => {
  it('marks full and closed tasks', () => {
    expect(C_TASKS.map(monitorClass)).toEqual(['row-muted', 'row-critical']);
    expect(monitorCell({ Seats: 0, FreeSeats: 0 }, { field: 'FreeSeats', title: '', kind: 'integer' })).toBe('');
    expect(monitorCell({ IsFinished: 1, IsApproved: 1 }, { field: 'State', title: '', kind: 'text' })).toBe('Finished');
  });

  it('shows an infant without a task when everybody else has one', () => {
    const LColumn = { field: 'Unplanned', title: '', kind: 'count' } as never;
    expect(monitorCell({ Unplanned: 0, UnplannedInfant: 1 }, LColumn)).toBe('1 Infant');
    expect(monitorCell({ Unplanned: 2, UnplannedInfant: 1 }, LColumn)).toBe('2');
    expect(monitorCell({ Unplanned: 0, UnplannedInfant: 0 }, LColumn)).toBe('');
  });

  it('keeps the kilometers for the transfer detail', () => {
    const LHas = (AType: number, AField: string) => rowColumns(AType, 'tasks').some((C) => C.field === AField);
    expect([LHas(5, 'Kilometer'), LHas(2, 'Kilometer'), LHas(1, 'ExcursionName'), LHas(2, 'ExcursionName')]).toEqual([true, false, true, false]);
  });

  it('never ends a range before it starts', () => {
    const LFilter = { dateFrom: '2026-05-10', dateTo: '2026-05-01', direction: 0, search: '' };
    expect(rowsRequest(3, LFilter, 'EN').DateTo).toBe('2026-05-10');
    expect(rowsRequest(4, { ...LFilter, dateTo: '2026-05-20' }, 'EN').DateTo).toBe('2026-05-10');
  });
});
