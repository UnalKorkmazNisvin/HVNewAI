import { describe, expect, it } from 'vitest';
import { C_DETAIL_SECTIONS, detailJson, detailState, detailsTooLong, splitCodes, validateDetails } from './operatorDetails';

const C_SOURCE = JSON.stringify({
  operationals: {
    clientCountry: 10208, markets: ['DE', 'CH'], operators: ['***'], childAgeMax: 12.99, childAllowed: 1, minStay: '7',
    boards: ['AI'], paymentBank: 5,
  },
  points: [{ id: 1 }],
});
const same = (AText: string) => AText;

describe('operatorDetails', () => {
  it('reads numbers, codes and flags; missing keys are empty', () => {
    const LState = detailState(C_SOURCE);
    expect(LState).toMatchObject({ clientCountry: '10208', markets: 'DE, CH', operators: '***', childAgeMax: '12.99', childAllowed: '1', minStay: '7' });
    expect(LState).toMatchObject({ currency: '0', languages: '', printInfo: '0' });
  });

  it('writes only what changed and keeps the keys the form does not show', () => {
    const LJson = JSON.parse(detailJson(C_SOURCE, { ...detailState(C_SOURCE), markets: 'DE, nl', infantAge: '1,99', childAllowed: '0' }));
    expect(LJson.points).toEqual([{ id: 1 }]);
    expect(LJson.operationals).toMatchObject({
      boards: ['AI'], paymentBank: 5, operators: ['***'], minStay: '7', markets: ['DE', 'NL'], infantAge: 1.99, childAllowed: 0, currency: 0,
    });
  });

  it('an empty column becomes an object with every shown key', () => {
    const LJson = JSON.parse(detailJson('', detailState('')));
    expect(Object.keys(LJson.operationals)).toEqual(C_DETAIL_SECTIONS.flatMap((S) => S.fields.map((F) => F.key)));
  });

  it('codes are split, upper-cased and unique', () => {
    expect(splitCodes(' de; ch,DE  *** ')).toEqual(['DE', 'CH', '***']);
  });

  it('rejects text in number fields', () => {
    expect(validateDetails({ ...detailState(''), infantAge: '1,99' }, same)).toBe('');
    expect(validateDetails({ ...detailState(''), infantAge: '1.9.9' }, same)).toContain('Max Infant Age');
    expect(validateDetails({ ...detailState(''), paymentDay: '7a' }, same)).toContain('Payment Day');
  });

  it('knows the column length', () => {
    expect(detailsTooLong(C_SOURCE)).toBe(false);
    expect(detailsTooLong('x'.repeat(4001))).toBe(true);
  });

  it('no key is shown twice', () => {
    const LKeys = C_DETAIL_SECTIONS.flatMap((S) => S.fields.map((F) => F.key));
    expect(new Set(LKeys).size).toBe(LKeys.length);
  });
});
