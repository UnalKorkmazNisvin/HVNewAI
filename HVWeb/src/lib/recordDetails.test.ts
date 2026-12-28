import { describe, expect, it } from 'vitest';
import { detailConfigOf, detailFields, detailJson, detailState, detailsTooLong, normalizeDay, splitCodes, validateDetails } from './recordDetails';

const C_OPERATOR = detailConfigOf('Operators')!;
const C_HOTEL = detailConfigOf('hotels')!;

const C_SOURCE = JSON.stringify({
  operationals: {
    clientCountry: 10208, markets: ['DE', 'CH'], operators: ['***'], childAgeMax: 12.99, childAllowed: 1, minStay: '7',
    boards: ['AI'], paymentBank: 5,
  },
  points: [{ id: 1 }],
});
const same = (AText: string) => AText;

describe('recordDetails', () => {
  it('reads numbers, codes and flags; missing keys are empty', () => {
    const LState = detailState(C_OPERATOR, C_SOURCE);
    expect(LState).toMatchObject({ clientCountry: '10208', markets: 'DE, CH', operators: '***', childAgeMax: '12.99', childAllowed: '1', minStay: '7' });
    expect(LState).toMatchObject({ currency: '0', languages: '', printInfo: '0' });
  });

  it('writes only what changed and keeps the keys the form does not show', () => {
    const LJson = JSON.parse(detailJson(C_OPERATOR, C_SOURCE, { ...detailState(C_OPERATOR, C_SOURCE), markets: 'DE, nl', infantAge: '1,99', childAllowed: '0' }));
    expect(LJson.points).toEqual([{ id: 1 }]);
    expect(LJson.operationals).toMatchObject({
      boards: ['AI'], paymentBank: 5, operators: ['***'], minStay: '7', markets: ['DE', 'NL'], infantAge: 1.99, childAllowed: 0, currency: 0,
    });
  });

  it('an empty column becomes an object with every shown key', () => {
    const LJson = JSON.parse(detailJson(C_OPERATOR, '', detailState(C_OPERATOR, '')));
    expect(Object.keys(LJson.operationals)).toEqual(detailFields(C_OPERATOR).map((F) => F.key));
  });

  it('codes are split, upper-cased and unique', () => {
    expect(splitCodes(' de; ch,DE  *** ')).toEqual(['DE', 'CH', '***']);
  });

  it('refuses a number that can be read in two ways and keeps a saved one', () => {
    const LState = detailState(C_OPERATOR, JSON.stringify({ operationals: { infantAge: 1.125 } }));
    expect(LState.infantAge).toBe('1.1250');
    expect(validateDetails(C_OPERATOR, LState, same)).toBe('');
    expect(JSON.parse(detailJson(C_OPERATOR, '', LState)).operationals.infantAge).toBe(1.125);
    expect(validateDetails(C_OPERATOR, { ...LState, infantAge: '1.500' }, same)).toContain('Write 1500 or 1.5000');
    expect(validateDetails(C_OPERATOR, { ...LState, infantAge: '-1' }, same)).toContain('must be a number');
    expect(validateDetails(C_OPERATOR, { ...LState, infantAge: '' }, same)).toBe('');
  });

  it('rejects text in number fields', () => {
    expect(validateDetails(C_OPERATOR, { ...detailState(C_OPERATOR, ''), infantAge: '1,99' }, same)).toBe('');
    expect(validateDetails(C_OPERATOR, { ...detailState(C_OPERATOR, ''), infantAge: '1.9.9' }, same)).toContain('Max Infant Age');
    expect(validateDetails(C_OPERATOR, { ...detailState(C_OPERATOR, ''), paymentDay: '7a' }, same)).toContain('Payment Day');
  });

  it('knows the column length', () => {
    expect(detailsTooLong(C_SOURCE)).toBe(false);
    expect(detailsTooLong('x'.repeat(4001))).toBe(true);
  });

  it('no key is shown twice', () => {
    for (const C of [C_OPERATOR, C_HOTEL]) {
      const LKeys = detailFields(C).map((F) => F.key.toLowerCase());
      expect(new Set(LKeys).size).toBe(LKeys.length);
    }
  });

  it('only operators and hotels have the tab', () => {
    expect(detailConfigOf('rooms')).toBeUndefined();
  });

  it('hotel keys are found in both spellings and written back as they are', () => {
    const LSource = JSON.stringify({ operationals: { male: 1, childAllowed: 'Y', infantAge: 1.99, seasonBegin: '01-01', boards: ['BB'] }, points: [] });
    const LState = detailState(C_HOTEL, LSource);
    expect(LState).toMatchObject({ Male: '1', ChildAllowed: '1', InfantAge: '1.99', SeasonBegin: '01-01', boards: 'BB' });
    const LJson = JSON.parse(detailJson(C_HOTEL, LSource, { ...LState, Male: '2', Day2: '3', NoShow2: '1' }));
    expect(Object.keys(LJson)).toEqual(['operationals', 'points']);
    expect(LJson.operationals).toMatchObject({ male: 2, childAllowed: 'Y', Day2: 3, NoShow2: 1 });
    expect(LJson.operationals).not.toHaveProperty('Male');
  });

  it('a new hotel gets the spelling the server procedures read', () => {
    expect(Object.keys(JSON.parse(detailJson(C_HOTEL, '{}', detailState(C_HOTEL, '{}'))))).toEqual(['Operationals']);
  });

  it('season days accept other separators; the same day is not a change', () => {
    expect(normalizeDay('1.4')).toBe('01-04');
    expect(normalizeDay('29/02')).toBe('29-02');
    expect(normalizeDay('')).toBe('');
    expect(normalizeDay('31-04')).toBeUndefined();
    const LSource = JSON.stringify({ Operationals: { SeasonBegin: '01.04', SeasonEnd: '31.10' } });
    const LState = { ...detailState(C_HOTEL, LSource), SeasonEnd: '15.11' };
    expect(JSON.parse(detailJson(C_HOTEL, LSource, LState)).Operationals).toMatchObject({ SeasonBegin: '01.04', SeasonEnd: '15-11' });
    expect(validateDetails(C_HOTEL, { ...LState, SeasonEnd: '32-10' }, same)).toContain('Season To');
  });
});
