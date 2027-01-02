import { describe, expect, it } from 'vitest';
import { cellText, columnTitle, sortText } from './screenColumns';

describe('screenColumns', () => {
  it('name columns are titled with their language', () => {
    expect(columnTitle({ fieldName: 'Name', title: 'Name', width: 0, captionId: 0 }, 'TR')).toBe('Name (EN)');
    expect(columnTitle({ fieldName: 'NameUser', title: '', width: 0, captionId: 0 }, 'TR')).toBe('Name (TR)');
    expect(columnTitle({ fieldName: 'Code', title: 'Code', width: 0, captionId: 0 }, 'TR')).toBe('Code');
  });

  it('Name column reads NameEN; empty values become empty text', () => {
    expect(cellText({ NameEN: 'Antalya', Name: 'x' }, 'Name')).toBe('Antalya');
    expect(cellText({ Code: null }, 'Code')).toBe('');
    expect(cellText({ Flag: true }, 'Flag')).toBe('Yes');
    expect(cellText({ Code: 'AYT' }, 'Code')).toBe('AYT');
  });

  it('dates are always dd.mm.yyyy and still sort by day', () => {
    expect(cellText({ Day: '2027-01-07' }, 'Day')).toBe('07.01.2027');
    expect(cellText({ Day: '2027-01-07T09:05:00' }, 'Day')).toBe('07.01.2027 09:05');
    expect(sortText({ Day: '2026-12-31' }, 'Day') < sortText({ Day: '2027-01-07' }, 'Day')).toBe(true);
    expect(sortText({ Code: 'AYT' }, 'Code')).toBe('AYT');
  });
});
