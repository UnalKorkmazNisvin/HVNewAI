import { describe, expect, it } from 'vitest';
import { C_MATRICES, cellAction, filterRows, listBody, matrixOf, normalizeCodes, parseMatrix, saveBody, seasonOptions, defaultSeason } from './matrix';

const items = [
  { RowKind: 0, OperatorID: 7, OperatorCode: 'TUI' },
  { RowKind: 0, OperatorID: 9, OperatorCode: 'JET' },
  { RowKind: 1, RowID: 100, RowName: 'Sea Hotel', RowNameUser: '', RowCode: 'SEA', Mapps: JSON.stringify([{ OperatorID: 9, MappsID: 55, MappingCode: 'A1;B2;' }, { OperatorID: 99, MappsID: 1, MappingCode: 'X' }]) },
  { RowKind: 1, RowID: 101, RowName: 'Sun', RowNameUser: 'Güneş', RowCode: 'SUN', Mapps: '' },
  { RowKind: 2, RowID: 31, RowName: 'Summer 2027' },
  { RowKind: 3, RowID: 100, RowName: 'Sea Hotel', RowCode: 'SEA' },
];

describe('mapping matrix', () => {
  it('parses operators, rows and cells in operator order', () => {
    const LData = parseMatrix(items, true);
    expect(LData.operators.map((O) => O.code)).toEqual(['TUI', 'JET']);
    expect(LData.rows[0].cells).toEqual([{ mappsId: 0, code: '' }, { mappsId: 55, code: 'A1;B2' }]);
    expect(LData.rows[1].name).toBe('Güneş');
    expect(LData.seasons).toEqual([{ id: 31, name: 'Summer 2027' }]);
    expect(LData.hotels).toEqual([{ id: 100, name: 'Sea Hotel (SEA)' }]);
  });

  it('normalizes code lists', () => {
    expect(normalizeCodes(' a ; ;b;')).toBe('a;b');
    expect(normalizeCodes(';')).toBe('');
    expect(parseMatrix(items, false).rows[0].cells[1].code).toBe('A1;B2;');
  });

  it('decides the cell action', () => {
    expect(cellAction({ mappsId: 0, code: '' }, '')).toBe('none');
    expect(cellAction({ mappsId: 0, code: '' }, 'X')).toBe('create');
    expect(cellAction({ mappsId: 5, code: 'X' }, 'Y')).toBe('update');
    expect(cellAction({ mappsId: 5, code: 'X' }, '')).toBe('delete');
    expect(cellAction({ mappsId: 5, code: 'X' }, 'X')).toBe('none');
  });

  it('filters rows by name or code', () => {
    const LRows = parseMatrix(items, true).rows;
    expect(filterRows(LRows, 'sun').map((R) => R.id)).toEqual([101]);
    expect(filterRows(LRows, ' ')).toHaveLength(2);
  });

  it('builds list and save bodies', () => {
    const LRoom = matrixOf('MappsRoom')!;
    expect(listBody(LRoom, 'TR', { hotelId: 100, seasonId: 31 })).toEqual({ Language: 'TR', HotelID: 100, SeasonID: 31 });
    expect(listBody(C_MATRICES[0], 'TR', { hotelId: 1, seasonId: 2 })).toEqual({ Language: 'TR' });
    expect(saveBody(LRoom, 7, 200, 'DBL', { hotelId: 100, seasonId: 0 })).toEqual({ OperatorID: 7, RoomID: 200, HotelID: 100, SeasonID: 0, MappingCode: 'DBL' });
    expect(saveBody(C_MATRICES[2], 7, 3, 'AI', { hotelId: 0, seasonId: 0 })).toEqual({ OperatorID: 7, BoardID: 3, MappingCode: 'AI' });
  });

  it('offers General first and selects the newest season', () => {
    expect(seasonOptions([{ id: 31, name: 'S' }]).map((S) => S.id)).toEqual([0, 31]);
    expect(defaultSeason([])).toBe(0);
    expect(defaultSeason([{ id: 31, name: 'S' }])).toBe(31);
  });
});
