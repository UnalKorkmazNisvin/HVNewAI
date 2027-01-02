import { describe, expect, it } from 'vitest';
import { parseDate, parseTime, showDate, showDateTime } from './dateText';

describe('dateText', () => {
  it('biçim tarayıcının diline bağlı değildir', () => {
    expect(showDate('2027-01-07')).toBe('07.01.2027');
    expect(showDate('2027-01-07T09:05')).toBe('07.01.2027 09:05');
    expect(showDate('2027-01-07 09:05:30')).toBe('07.01.2027 09:05:30');
    expect(showDateTime(new Date(2027, 0, 7, 9, 5))).toBe('07.01.2027 09:05');
  });

  it('tarih olmayan metne dokunmaz', () => {
    expect(showDate('TRN-2027-01-07')).toBe('TRN-2027-01-07');
    expect(showDate(12)).toBe('12');
    expect(showDate(null)).toBe('');
  });

  it('gün önce, ay sonra okunur', () => {
    expect(parseDate('7.1.2027')).toBe('2027-01-07');
    expect(parseDate('07/01/2027')).toBe('2027-01-07');
    expect(parseDate('2027-01-07')).toBe('2027-01-07');
    expect(parseDate('01.13.2027')).toBeNull();
    expect(parseDate('31.02.2027')).toBeNull();
    expect(parseDate('07.01.20')).toBeNull();
    expect(parseDate('07.01.0202')).toBeNull();
  });

  it('saat 24 saatlik okunur', () => {
    expect(parseTime('9:05')).toBe('09:05');
    expect(parseTime('24:00')).toBeNull();
  });
});
