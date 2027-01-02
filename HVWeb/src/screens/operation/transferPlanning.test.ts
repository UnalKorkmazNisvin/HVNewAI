import { act, createElement, type ComponentType } from 'react';
import { createRoot, type Root } from 'react-dom/client';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { EntityRow } from '../../api/entities';
import type { CustomScreenProps } from '../types';
import { TransferPlanningScreen } from './TransferPlanningScreen';
import {
  C_NO_FILTER, buildMatrix, cellKey, filterLines, guestsRequest, lineOptions, planBody, planDayId, planTabs, planningCell, planningTotals, routesOf, toggleKeys,
} from './transferPlanning';

const { request } = vi.hoisted(() => ({ request: vi.fn() }));
vi.mock('../../auth/AuthContext', () => ({ useAuth: () => ({ authorizedRequest: request }) }));
vi.mock('../../catalog/CatalogContext', () => ({ useCatalog: () => ({ grants: {} }) }));
vi.mock('../../lib/catalog', async (AOriginal) => ({ ...(await AOriginal<object>()), can: () => true }));
(globalThis as Record<string, unknown>).IS_REACT_ACT_ENVIRONMENT = true;

const line = (AKeys: string, ADirection: number, AFlight: string, AHotel: number, AMore: EntityRow = {}): EntityRow => ({
  RowKeys: AKeys, Direction: ADirection, FlightKey: AFlight, FlightCode: AFlight, Port: 'DUS', FlightTime: '10:00', HotelID: AHotel, HotelName: `Hotel ${AHotel}`, RegionName: 'Side',
  SubRegionName: 'Kumkoy', ClassID: 15823, ClassName: 'Shuttle', AirportID: 5, OperatorID: 1, OperatorCode: 'OP', TransferTaskID: 0, PlanCode: '', TotalPax: AKeys.split(',').length, ...AMore,
});
const C_LINES = [
  line('1-1,2-1', 1, 'AA1', 1),
  line('3-1', 1, 'AA1', 1, { TransferTaskID: 9, PlanCode: 'A001', OperatorID: 2, OperatorCode: 'ZZ' }),
  line('4-2', 1, 'BB2', 2, { RegionName: 'Alanya' }),
  line('5-3', 2, 'CC3', 1),
];

describe('transfer planning rows', () => {
  it('has the tabs of each screen', () => {
    expect(planTabs(1).map((T) => T.key)).toEqual(['arrivals', 'departures', 'tasks']);
    expect(planTabs(2).map((T) => T.key)).toEqual(['pair', 'tasks']);
    expect(planTabs(3).map((T) => T.key)).toEqual(['sub', 'tasks']);
  });

  it('puts the passengers of a hotel and a flight into one cell', () => {
    const LMatrix = buildMatrix(C_LINES.slice(0, 3));
    expect(LMatrix.flights.map((F) => [F.key, F.pax])).toEqual([['AA1', 3], ['BB2', 1]]);
    expect(LMatrix.hotels.map((H) => H.name)).toEqual(['Hotel 2', 'Hotel 1']);
    expect(LMatrix.cells.get(cellKey('1/15823', 'AA1'))).toMatchObject({ pax: 3, unplanned: '2', codes: 'A001', closed: false });
    expect(LMatrix.cells.has(cellKey('1/15823', 'BB2'))).toBe(false);
    // Başka transfer sınıfı ayrı satırdır.
    expect(buildMatrix([C_LINES[0], line('6-1', 1, 'AA1', 1, { ClassID: 15824 })]).hotels).toHaveLength(2);
  });

  it('filters the day on the screen', () => {
    expect(filterLines(C_LINES, C_NO_FILTER)).toHaveLength(4);
    expect(filterLines(C_LINES, { ...C_NO_FILTER, unplanned: true })).toHaveLength(3);
    expect(filterLines(C_LINES, { ...C_NO_FILTER, region: 'Alanya' })).toEqual([C_LINES[2]]);
    expect(filterLines(C_LINES, { ...C_NO_FILTER, airportId: '6' })).toHaveLength(0);
    expect(lineOptions(C_LINES, 'OperatorID', 'OperatorCode')).toEqual([{ id: '1', name: 'OP' }, { id: '2', name: 'ZZ' }]);
    expect(routesOf([{ Kind: 'Route', ID: 1, Name: 'R1', ParentID: 5 }, { Kind: 'Route', ID: 2, Name: 'R2', ParentID: 6 }], '6')).toEqual([{ id: '2', name: 'R2' }]);
  });

  it('selects and releases a whole row', () => {
    expect([...toggleKeys(new Set(['a']), ['a', 'b'])]).toEqual(['a', 'b']);
    expect([...toggleKeys(new Set(['a', 'b', 'c']), ['a', 'b'])]).toEqual(['c']);
  });

  it('asks only for the passengers it needs', () => {
    expect(guestsRequest(1, '2027-02-10', C_LINES.slice(0, 2), 'EN')).toMatchObject({ Direction: 1, FlightKey: 'AA1', HotelID: 1, PlanDate: '2027-02-10' });
    expect(guestsRequest(1, '2027-02-10', C_LINES.slice(0, 3), 'EN')).toMatchObject({ FlightKey: '', HotelID: 0 });
  });

  it('leaves infants out of the count, and names them when only they have no task', () => {
    const LInfant = line('6-1', 1, 'AA1', 1, { TotalPax: 0, Infant: 1 });
    expect(planningTotals([C_LINES[1], LInfant])).toBe('Total Pax: 1 | Unplanned: 1 Infant');
    expect(buildMatrix([C_LINES[1], LInfant]).cells.get(cellKey('1/15823', 'AA1'))).toMatchObject({ pax: 1, unplanned: '1 Infant' });
    expect(planningTotals([C_LINES[0], LInfant])).toBe('Total Pax: 2 | Unplanned: 2');
  });

  it('counts the unplanned only when there are some', () => {
    expect(planningTotals(C_LINES)).toBe('Total Pax: 5 | Unplanned: 4');
    expect(planningTotals([C_LINES[1]])).toBe('Total Pax: 1');
    expect(planningCell({ IsApproved: 1 }, { field: 'State', title: '', kind: 'text' })).toBe('Approved');
  });
});

describe('transfer planning records', () => {
  const C_EMPTY = { code: '', time: '', routeId: '0' };
  it('asks for the next code when no code is written', () => {
    expect(planDayId('2027-02-10')).toBe(20270210);
    expect(planBody(1, [C_LINES[0]], C_EMPTY, false)).toEqual({ Type: 1, RowKeys: '1-1,2-1', PlanCode: '0', RouteID: 0 });
    expect(planBody(1, [C_LINES[0]], { ...C_EMPTY, code: ' b2 ', routeId: '7' }, true)).toEqual({ Type: 1, RowKeys: '1-1,2-1', PlanCode: 'b2', RouteID: 7, SkipLimits: 1 });
  });
  it('changes only the time of planned passengers', () => {
    expect(planBody(1, [C_LINES[1]], { ...C_EMPTY, time: '05:30' }, false)).toEqual({ Type: 1, RowKeys: '3-1', PlanTime: '05:30' });
    expect(planBody(1, C_LINES.slice(0, 2), { ...C_EMPTY, time: '05:30' }, false)).toMatchObject({ PlanCode: '0', PlanTime: '05:30' });
  });
});

// ---------------------------------------------------------------- ekran

let entryOpen = 1;
let host: HTMLDivElement;
let root: Root;
const C_TASK = { TransferTaskID: 9, TaskNo: 1001, PlanCode: 'A001', Direction: 1, StartTime: '09:30', Seats: 16, FreeSeats: 3, IsApproved: 0, IsFinished: 0, RowVersion: 77 };

async function answer(APath: string, AOptions?: { method?: string; body?: EntityRow }): Promise<unknown> {
  const LBody = AOptions?.body ?? {};
  const list = (AItems: EntityRow[]) => ({ items: AItems, total: AItems.length });
  if (!APath.endsWith('/list')) return { id: 1 };
  if (LBody.View === 1) return list([['Airport', 5, 'AYT'], ['Vehicle', 71, 'M-01'], ['EntryOpen', entryOpen, '']].map(([Kind, ID, Name]) => ({ Kind, ID, Name, ParentID: 0 })));
  if (LBody.View === 3) return list([C_TASK]);
  if (LBody.View === 2) return list(C_LINES.flatMap((L) => String(L.RowKeys).split(',').map((K) => ({ ...L, RowKeys: K, GuestName: `G ${K}`, TotalPax: 1 }))));
  return list(C_LINES);
}
const settle = () => act(async () => void (await new Promise((R) => setTimeout(R, 20))));
const button = (AText: string) => [...host.querySelectorAll('button')].find((B) => B.textContent?.trim() === AText) as HTMLButtonElement;
const region = (AName: string) => host.querySelector(`[aria-label="${AName}"]`) as HTMLElement;
const puts = () => request.mock.calls.filter(([, O]) => O?.method === 'PUT').map(([P, O]) => [String(P), O.body]);
async function press(AElement: HTMLElement) {
  await act(async () => AElement.click());
  await settle();
}
async function open(AType: number) {
  await act(async () => {
    root.render(createElement(TransferPlanningScreen as ComponentType<CustomScreenProps>, { page: { entity: 'operationplans', recordType: AType }, formId: 1, title: '', listLanguage: 'EN' } as never));
  });
  await settle();
}

beforeEach(() => {
  entryOpen = 1;
  request.mockReset();
  request.mockImplementation(answer);
  host = document.body.appendChild(document.createElement('div'));
  root = createRoot(host);
});
afterEach(async () => {
  await act(async () => root.unmount());
  host.remove();
});

describe('transfer planning screen', () => {
  it('plans the selected cell and then one passenger of it', async () => {
    await open(1);
    await press(host.querySelector('.plan-cell[aria-pressed="false"]') as HTMLElement);
    expect(button('Set Plan').disabled).toBe(false);
    await press(host.querySelectorAll<HTMLElement>('.plan-matrix tbody .plan-cell')[1]);
    expect(region('Passengers').querySelectorAll('tbody tr')).toHaveLength(4);
    await press(region('Passengers').querySelector('tbody tr') as HTMLElement);
    await press(button('Set Plan'));
    expect(puts()).toHaveLength(1);
    expect(puts()[0][1]).toMatchObject({ Type: 1, RowKeys: '1-1', PlanCode: '0', SkipLimits: 1 });
    expect(host.querySelector('[role="status"]')?.textContent).toBe('Saved.');
  });

  it('never mixes the arrivals and the departures', async () => {
    await open(2);
    await press(region('Arrivals').querySelector('tbody tr') as HTMLElement);
    await press(region('Departures').querySelector('tbody tr') as HTMLElement);
    await press(button('Set Plan'));
    expect(puts()[0][1]).toMatchObject({ Type: 2, RowKeys: '5-3' });
    expect(puts()[0][1].SkipLimits).toBeUndefined();
  });

  it('approves and removes a task', async () => {
    await open(1);
    await press(button('Tasks'));
    await press(button('Approve'));
    expect(puts()[0]).toEqual([expect.stringContaining('operationplantasks/9'), { Type: 1, IsApproved: 1, RowVersion: 77 }]);
    await press(button('Remove'));
    await press(button('Confirm remove'));
    expect(request.mock.calls.some(([P, O]) => O?.method === 'DELETE' && String(P).includes('operationplantasks/9'))).toBe(true);
  });

  it('is view only while the entry is closed', async () => {
    entryOpen = 0;
    await open(3);
    expect(host.textContent).toContain('This screen is view only.');
    expect(button('Set Plan').disabled).toBe(true);
  });
});
