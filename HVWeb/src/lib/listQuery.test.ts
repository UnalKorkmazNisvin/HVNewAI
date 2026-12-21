import { describe, expect, it } from 'vitest';
import { filterRows, pageCount, paginate, sortRows } from './listQuery';

const C_ROWS = [
  { Code: 'TRF', Name: 'Transfer', Order: 3 },
  { Code: 'EXC', Name: 'İstanbul Turu', Order: 1 },
  { Code: 'HTL', Name: null, Order: 2 },
  { Code: 'ACC', Name: 'ılıca konaklama', Order: 10 },
];

describe('filterRows', () => {
  it('boş aramada tüm satırları döndürür', () => {
    expect(filterRows(C_ROWS, '  ', ['Name'])).toHaveLength(4);
  });

  it('Türkçe büyük/küçük harfe duyarsız arar (İ -> i, I -> ı)', () => {
    expect(filterRows(C_ROWS, 'istanbul', ['Name']).map((R) => R.Code)).toEqual(['EXC']);
    expect(filterRows(C_ROWS, 'ILICA', ['Name']).map((R) => R.Code)).toEqual(['ACC']);
  });

  it('birden çok kolonda arar ve null değerde hata vermez', () => {
    expect(filterRows(C_ROWS, 'htl', ['Code', 'Name']).map((R) => R.Code)).toEqual(['HTL']);
  });
});

describe('sortRows', () => {
  it('sayıları sayısal sıralar', () => {
    expect(sortRows(C_ROWS, { column: 'Order', direction: 'asc' }).map((R) => R.Order)).toEqual([1, 2, 3, 10]);
    expect(sortRows(C_ROWS, { column: 'Order', direction: 'desc' }).map((R) => R.Order)).toEqual([10, 3, 2, 1]);
  });

  it('boş değerler her iki yönde de sonda kalır', () => {
    expect(sortRows(C_ROWS, { column: 'Name', direction: 'asc' }).at(-1)?.Code).toBe('HTL');
    expect(sortRows(C_ROWS, { column: 'Name', direction: 'desc' }).at(-1)?.Code).toBe('HTL');
  });

  it('sıralama yoksa diziyi değiştirmez', () => {
    expect(sortRows(C_ROWS, null)).toBe(C_ROWS);
  });
});

describe('paginate', () => {
  const LRows = Array.from({ length: 23 }, (_, I) => I + 1);

  it('sayfa sayısını hesaplar, boş listede 1 döner', () => {
    expect(pageCount(23, 10)).toBe(3);
    expect(pageCount(0, 10)).toBe(1);
  });

  it('istenen sayfayı döndürür, aralık dışını sınıra çeker', () => {
    expect(paginate(LRows, 3, 10)).toEqual([21, 22, 23]);
    expect(paginate(LRows, 99, 10)).toEqual([21, 22, 23]);
    expect(paginate(LRows, 0, 10)).toHaveLength(10);
  });
});
