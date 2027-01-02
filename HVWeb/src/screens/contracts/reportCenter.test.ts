import { describe, expect, it } from 'vitest';
import {
  cellText, filterValue, hasRequired, isTotalRow, parseDefinitions, reportCsv, reportFileName, reportRequest, filterKey,
} from './reportCenter';

const C_ITEMS = [
  { Kind: 'Report', ReportID: 10004, Name: 'Actions', GroupName: 'Actions' },
  { Kind: 'Filter', ReportID: 10004, Code: 'Operators', Name: 'Operator', Format: 'Operator', IsRequired: 1, Value: '' },
  { Kind: 'Filter', ReportID: 10004, Code: 'Statuses', Name: 'Status', Format: 'ActionStatus', IsRequired: 0, Value: '[1]' },
  { Kind: 'Filter', ReportID: 10004, Code: 'StayFrom', Name: 'Stay From', Format: 'Date', IsRequired: 0, Value: '' },
  { Kind: 'Column', ReportID: 10004, Code: 'HotelName', Name: 'Hotel', Format: 'T' },
  { Kind: 'Column', ReportID: 10004, Code: 'Amount', Name: 'Amount', Format: 'A' },
  { Kind: 'Operator', ReportID: 0, ID: 1127, Code: 'OPB', Name: 'Operator B' },
];
const C_DEFS = parseDefinitions(C_ITEMS);
const [C_OPERATORS] = C_DEFS.filters;

describe('report center', () => {
  it('splits the definitions of the server', () => {
    expect(C_DEFS.reports).toEqual([{ id: 10004, name: 'Actions', groupName: 'Actions', hasPrint: false }]);
    expect(C_DEFS.filters).toHaveLength(3);
    expect(C_DEFS.columns.map((C) => C.code)).toEqual(['HotelName', 'Amount']);
    expect(C_DEFS.choices.get('Operator')).toEqual([{ id: 1127, code: 'OPB', name: 'Operator B' }]);
  });

  it('starts with the default values and asks for the required filter', () => {
    expect(filterValue(C_DEFS.filters[1], {})).toEqual([1]);
    expect(hasRequired(C_DEFS.filters, {})).toBe(false);
    expect(hasRequired(C_DEFS.filters, { [filterKey(C_OPERATORS)]: [1127] })).toBe(true);
  });

  it('sends only the filled filters, as JSON text', () => {
    expect(reportRequest('TR', 10004, C_DEFS.filters, { [filterKey(C_OPERATORS)]: [1127] }, 2, 500)).toEqual({
      Language: 'TR', ReportID: 10004, Filters: '{"Operators":[1127],"Statuses":[1]}', Page: 2, PageSize: 500,
    });
  });

  it('knows the reports with a printout and asks for its rows', () => {
    const LDefs = parseDefinitions([{ Kind: 'Report', ReportID: 30001, Name: 'Tasks', GroupName: '', Value: 'Print' }]);
    expect(LDefs.reports[0].hasPrint).toBe(true);
    expect(reportRequest('TR', 30001, [], {}, 1, 500, true).Filters).toBe('{"Print":"1"}');
  });

  it('lets a default be cleared', () => {
    const LValues = { [filterKey(C_DEFS.filters[1])]: [] };
    expect(reportRequest('TR', 10004, C_DEFS.filters, LValues, 1, 500).Filters).toBe('{}');
  });

  it('formats amounts and leaves empty cells empty', () => {
    expect(cellText(C_DEFS.columns[1], { Amount: 1234.5 }, 'EN')).toBe('1,234.50');
    expect(cellText(C_DEFS.columns[1], { Amount: null }, 'EN')).toBe('');
  });

  it('marks only the total rows', () => {
    expect([{ RowKind: 0 }, { RowKind: 1 }, { RowKind: 2 }, {}, { RowKind: null }].map(isTotalRow)).toEqual([true, true, false, false, false]);
  });

  it('writes a CSV that Excel opens without running a formula', () => {
    const LRows = [{ HotelName: '=1+1', Amount: -12.5 }, { HotelName: 'A "B"; C', Amount: null }];
    expect(reportCsv(C_DEFS.columns, LRows, 'TR')).toBe('\uFEFFHotel;Amount\r\n\'=1+1;"-12,5"\r\n"A ""B""; C";\r\n');
  });

  it('removes the characters a file name cannot have', () => {
    expect(reportFileName('Pax / Revenue', '2026-12-29')).toBe('Pax _ Revenue_2026-12-29.csv');
  });
});
