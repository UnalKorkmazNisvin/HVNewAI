import { describe, expect, it } from 'vitest';
import { cellText, columnTitle } from './screenColumns';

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
});
