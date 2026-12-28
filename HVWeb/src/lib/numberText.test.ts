import { describe, expect, it } from 'vitest';
import { entryText, isAmbiguousNumber, numberError, parseNumber } from './numberText';

// Örnekler masaüstündeki TestNumberText.pas ile aynıdır: iki istemci aynı metni aynı okumalıdır.
describe('numberText', () => {
  it.each([
    ['1500', 1500], ['12.5', 12.5], ['12,50', 12.5], ['1.234,56', 1234.56], ['1,234.56', 1234.56], ['1.500,125', 1500.125],
    ['1.234.567', 1234567], ['0.125', 0.125], ['.5', 0.5], ['5,', 5], ['1500.250', 1500.25], ['1.5000', 1.5], ['-2,5', -2.5],
  ])('reads %s', (AText, AExpected) => {
    expect(parseNumber(AText)).toBe(AExpected);
  });

  it.each(['1.500', '1,500', ' 125.000 ', '-1.500', '.', '', '12x', '1e3', '1.50,25', '12.34.567', '1.234,5,6'])('refuses "%s"', (AText) => {
    expect(parseNumber(AText)).toBeNull();
  });

  it('shows a saved number so that it can be read back', () => {
    for (const LText of ['1.125', '125.000', '2.60', '1500.250', '0.125', '-36.885']) {
      expect(parseNumber(entryText(LText))).toBe(Number(LText));
    }
    expect(entryText('2.60')).toBe('2.60');
  });

  it('says how to write an ambiguous number', () => {
    expect(isAmbiguousNumber('1.500')).toBe(true);
    expect(numberError('1.500', 'other')).toBe('"1.500" can be read in two ways. Write 1500 or 1.5000.');
    expect(numberError('12x', 'other')).toBe('other');
    expect(numberError('', 'other')).toBe('other');
  });
});
