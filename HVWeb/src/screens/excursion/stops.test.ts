import { describe, expect, it } from 'vitest';
import { addDays, dayHeader, parseStops, stopsFilter, toggleBody, weekDaysBody, weekDaysFlags } from './stops';

describe('sales parameters', () => {
  it('parses rows and the first day', () => {
    const LResult = parseStops([{ OwnerID: 5, OwnerCode: 'T1', OwnerName: 'Tour', WeekDays: '1010000', Cells: '1031', DateFrom: '2026-12-20T00:00:00' }]);
    expect(LResult.dateFrom).toBe('2026-12-20');
    expect(LResult.rows[0]).toEqual({ excursionId: 5, code: 'T1', name: 'Tour', weekDays: '1010000', cells: '1031' });
  });

  it('computes dates and headers', () => {
    expect(addDays('2026-12-30', 3)).toBe('2027-01-02');
    expect(dayHeader('2026-12-21')).toEqual({ label: '21-12', weekDay: 0 });
    expect(dayHeader('2026-12-20').weekDay).toBe(6);
  });

  it('builds the bodies', () => {
    expect(stopsFilter('EN', '2026-12-20')).toEqual({ Language: 'EN', View: 0, DateFrom: '2026-12-20', Days: 21 });
    expect(stopsFilter('EN', '2026-12-20', 5).ExcursionID).toBe(5);
    expect(toggleBody(5, '2026-12-20', 2)).toEqual({ ExcursionID: 5, Date: '2026-12-22' });
    expect(weekDaysBody(5, weekDaysFlags('11'))).toEqual({ ExcursionID: 5, WeekDays: '1100000' });
  });
});
