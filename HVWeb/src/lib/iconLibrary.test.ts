import { describe, expect, it } from 'vitest';
import { filterIcons, iconTitle, iconUrl } from './iconLibrary';

const C_NAMES = ['3d_glasses', 'add', 'address_book', 'airplane', 'air_tube_carrier'];

describe('iconLibrary', () => {
  it('filter: by name, by spaced name, by number; icon 0 is never listed', () => {
    expect(filterIcons(C_NAMES, '')).toEqual([1, 2, 3, 4]);
    expect(filterIcons(C_NAMES, 'ADD')).toEqual([1, 2]);
    expect(filterIcons(C_NAMES, 'tube carrier')).toEqual([4]);
    expect(filterIcons(C_NAMES, '3')).toEqual([3]);
    expect(filterIcons(C_NAMES, 'glasses')).toEqual([]);
  });

  it('url and title', () => {
    expect(iconUrl(0)).toBe('');
    expect(iconUrl(12)).toMatch(/hv-icons\/12\.svg$/);
    expect(iconTitle('air_tube_carrier')).toBe('air tube carrier');
  });
});
