import { describe, expect, it } from 'vitest';
import {
  C_ALL_TOURS, C_EMPTY_DAY, clearPlanBody, dayRequests, lockBody, planCell, planTotals, rowTickets, tabRows, taskClass, taskFields, taskValues, tourRows,
} from './transferPlans';

const text = (AField: string) => ({ field: AField, title: '', kind: 'text' as const });
const C_DAY = {
  ...C_EMPTY_DAY,
  hotels: [
    { TicketSaleID: 1, TicketSaleIDs: '1,12', ExcursionID: 1, Adult: 4, Child: 1, Infant: 0 },
    { TicketSaleID: 2, TicketSaleIDs: '2', ExcursionID: 2, Adult: 2, Child: 0, Infant: 1 },
  ],
  tickets: [
    { TicketSaleID: 1, PickupTaskID: 5, DropTaskID: 5 },
    { TicketSaleID: 2, PickupTaskID: 0, DropTaskID: 0 },
    { TicketSaleID: 12, PickupTaskID: 6, DropTaskID: 5 },
  ],
  unplanned: [{ TicketSaleID: 2, ExcursionID: 2 }],
};

describe('transfer plan of a day', () => {
  it('reads the day once and never ends the range before it', () => {
    const LRequests = dayRequests('2026-05-10', '2026-05-01', 'EN');
    expect(LRequests.map((R) => R.key)).toEqual(['tours', 'hotels', 'tasks', 'tickets', 'unplanned']);
    expect(LRequests[4].body).toEqual({ Language: 'EN', DateFrom: '2026-05-10', DateTo: '2026-05-10', Unplanned: 1 });
  });

  it('shows the rows of the tour and the tickets of the row', () => {
    expect(tabRows(C_DAY, 'hotels', C_ALL_TOURS)).toHaveLength(2);
    expect(tabRows(C_DAY, 'hotels', 2)).toEqual([C_DAY.hotels[1]]);
    expect(tabRows(C_DAY, 'unplanned', 1)).toHaveLength(1);
    // 1 numaralı bilet 12 ile karışmaz.
    expect(rowTickets(C_DAY, 'hotels', C_DAY.hotels[0]).map((T) => T.TicketSaleID)).toEqual([1, 12]);
    expect(rowTickets(C_DAY, 'hotels', C_DAY.hotels[1]).map((T) => T.TicketSaleID)).toEqual([2]);
    expect(rowTickets(C_DAY, 'tasks', { TransferTaskID: 5 }).map((T) => T.TicketSaleID)).toEqual([1, 12]);
    expect(rowTickets(C_DAY, 'tasks', { TransferTaskID: 6 }).map((T) => T.TicketSaleID)).toEqual([12]);
  });

  it('adds the day up', () => {
    expect(tourRows([{ ExcursionID: 1, TotalPax: 8, Unplanned: 1 }, { ExcursionID: 2, TotalPax: 4, Unplanned: 0 }])[0]).toMatchObject({ ExcursionID: -1, TotalPax: 12, Unplanned: 1 });
    expect(planTotals(C_DAY.hotels, 'hotels')).toBe('Hotels: 2 | 6 + 1 + 1');
    expect(planTotals(C_DAY.hotels, 'tasks')).toBe('Tasks: 2');
  });

  it('writes the state and the seats of a task', () => {
    expect(planCell({ Seats: 0, FreeSeats: -5 }, text('FreeSeats'))).toBe('');
    expect(planCell({ Seats: 16, FreeSeats: -5 }, text('FreeSeats'))).toBe('-5');
    expect(planCell({ IsApproved: 1, IsFinished: 1 }, text('State'))).toBe('Finished');
    expect(planCell({ IsApproved: 1, IsFinished: 0 }, text('State'))).toBe('Approved');
    expect(taskClass({ FreeSeats: -1, IsApproved: 1 })).toBe('row-critical');
    expect(taskClass({ FreeSeats: 1, IsApproved: 1 })).toBe('row-muted');
    expect(taskClass({ FreeSeats: 0 })).toBe('');
  });
});

describe('transfer plan records', () => {
  it('locks and unlocks the day of a tour', () => {
    expect(lockBody({ ExcursionID: 3, TourDate: '2026-05-10', IsLocked: 0 })).toEqual({ ExcursionID: 3, TourDate: '2026-05-10', IsLocked: 1 });
    expect(lockBody({ ExcursionID: 3, TourDate: '2026-05-10', IsLocked: 1 }).IsLocked).toBe(0);
  });

  it('clears the plan of every ticket of the hotel', () => {
    expect(clearPlanBody(C_DAY.hotels[0])).toEqual({ PickupCode: '', DropCode: '', OtherSales: '1,12' });
    expect(clearPlanBody({ TicketSaleID: 9 }).OtherSales).toBe('');
  });

  it('asks for the tour and the plan number only for a new task', () => {
    const LChoices = [{ Kind: 'Vehicle', ID: 71, Name: 'M-01', ParentID: 61 }, { Kind: 'Type', ID: 15804, Name: 'Daily', ParentID: 0 }];
    const LNew = taskFields(LChoices, true);
    expect(LNew.filter((F) => F.required).map((F) => F.field)).toEqual(['TypeID', 'ExcursionID', 'PlanCode']);
    expect(taskValues(LNew, undefined, 3)).toMatchObject({ TypeID: '15804', ExcursionID: '3', VehicleID: '0', StartTime: '' });
    expect(taskValues(LNew, undefined, C_ALL_TOURS).ExcursionID).toBe('');
    const LEdit = taskFields(LChoices, false);
    expect(LEdit.some((F) => F.field === 'PlanCode')).toBe(false);
    expect(LEdit.find((F) => F.field === 'VehicleID')?.options).toEqual([{ id: '0', name: '-' }, { id: '71', name: 'M-01' }]);
    expect(taskValues(LEdit, { VehicleID: 71, StartTime: '07:15' }, 3)).toMatchObject({ VehicleID: '71', StartTime: '07:15', DriverID: '0' });
  });
});
