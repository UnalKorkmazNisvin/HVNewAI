import { describe, expect, it } from 'vitest';
import { axisLimit, dateText, dayText, parseSummary, periodText } from './summary';

const C_SUMMARY = parseSummary([
  { Kind: 'Text', Code: 'Today', Name: 'bugün' },
  { Kind: 'Total', Code: 'Today', Date: '2026-12-24', ContractNew: 9, ContractChanged: 72, ActionNew: 160, ActionChanged: 399 },
  { Kind: 'Day', Code: '', Date: '2026-12-23', ContractNew: 2, ContractChanged: 33, ActionNew: 142, ActionChanged: 457 },
  { Kind: 'Day', Code: '', Date: '2026-12-24', ContractNew: 9, ContractChanged: 72, ActionNew: 160, ActionChanged: 399 },
  { Kind: 'Week', Code: '', Date: '2026-12-21', ContractNew: 26 },
  { Kind: 'ActionStatus', Code: '', ID: 1, Name: 'Onaylandı', Count: 40 },
  { Kind: 'ActionStatus', Code: '', ID: 3, Name: 'Taslak', Count: 0 },
  { Kind: 'Imported', Code: '', Date: '2026-12-25' },
]);

describe('contract summary', () => {
  it('splits the rows of the server', () => {
    expect(C_SUMMARY.texts.get('Today')).toBe('bugün');
    expect(C_SUMMARY.totals.get('Today')?.ActionChanged).toBe(399);
    expect(C_SUMMARY.days.map((D) => D.ContractNew)).toEqual([2, 9]);
    expect(C_SUMMARY.weeks).toHaveLength(1);
    expect(C_SUMMARY.shares.get('ActionStatus')).toEqual([{ name: 'Onaylandı', count: 40 }, { name: 'Taslak', count: 0 }]);
    expect(C_SUMMARY.imported).toBe('2026-12-25');
  });

  it('has no import note when nothing was imported', () => expect(parseSummary([]).imported).toBe(''));

  it('rounds the axis up to four whole steps', () => {
    expect([0, 1, 4, 5, 9, 21, 72, 399, 457, 2000].map(axisLimit)).toEqual([4, 4, 4, 8, 20, 40, 80, 400, 800, 2000]);
  });

  it('writes a day and the week from Monday to Sunday', () => {
    expect(dayText('2026-12-24')).toBe('24.12');
    expect(dateText('2026-12-24')).toBe('24.12.2026');
    expect(periodText('2026-12-24', false)).toBe('24.12.2026');
    expect(periodText('2026-12-28', true)).toBe('28.12 - 03.01.2027');
  });
});
