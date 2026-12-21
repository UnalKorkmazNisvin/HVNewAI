import { describe, expect, it } from 'vitest';
import { C_GUIDE_HOTELS_CONFIG, isoDate, periodBody, periodError } from './guideHotels';

describe('guideHotels', () => {
  it('validates the period dates', () => {
    expect(periodError({ dateFrom: '', dateTo: '2026-05-01', notes: '' })).toBe('Enter the begin and end dates.');
    expect(periodError({ dateFrom: '2026-06-01', dateTo: '2026-05-01', notes: '' })).toBe('The begin date cannot be later than the end date.');
    expect(periodError({ dateFrom: '2026-05-01', dateTo: '2026-05-01', notes: '' })).toBe('');
  });

  it('builds add, copy and update bodies', () => {
    const LInput = { dateFrom: '2026-05-01', dateTo: '2026-10-31', notes: 'Summer' };
    expect(periodBody(7, LInput, 0, false)).toEqual({ DateFrom: '2026-05-01', DateTo: '2026-10-31', Notes: 'Summer', Category: 1, GuideID: 7 });
    expect(periodBody(7, LInput, 42, false)).toMatchObject({ Category: 1, GuideID: 7, SourceID: 42 });
    expect(periodBody(7, LInput, 42, true)).toEqual({ DateFrom: '2026-05-01', DateTo: '2026-10-31', Notes: 'Summer' });
  });

  it('reads server dates and lists hotels of the selected period', () => {
    expect(isoDate('2026-05-01T00:00:00')).toBe('2026-05-01');
    expect(isoDate(null)).toBe('');
    const LSel = [{ OwnerID: 7 }, { GuideHotelID: 42 }];
    expect(C_GUIDE_HOTELS_CONFIG.listBody(3, LSel, 'EN')).toEqual({ Language: 'EN', View: 0, Category: 3, MainID: 42 });
    expect(C_GUIDE_HOTELS_CONFIG.listBody(2, LSel, 'EN')).toEqual({ Language: 'EN', View: 2, GuideID: 7 });
    expect(C_GUIDE_HOTELS_CONFIG.addBody(3, 'subregion', LSel, 9)).toEqual({ Category: 3, MainID: 42, SubRegionID: 9 });
  });
});
