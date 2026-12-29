import { describe, expect, it } from 'vitest';
import { parseChoices } from './contracts';
import { addHotelsBody, defaultFilter, documentFileName, edfContractsRequest } from './edf';

const C_ITEMS = [
  { Kind: 'Season', ID: 3, Name: 'S2027', IsDefault: 0 },
  { Kind: 'Operator', ID: 1126, Name: 'A', IsDefault: 0 },
  { Kind: 'Operator', ID: 1127, Name: 'B', IsDefault: 1 },
  { Kind: 'Status', ID: 1, Name: 'Published', IsDefault: 1 },
];

describe('edf', () => {
  it('opens with the defaults of the server', () => {
    expect(defaultFilter(C_ITEMS, parseChoices(C_ITEMS))).toEqual({ seasonId: 0, operatorId: 1127, status: 1, search: '' });
  });

  it('always has an operator', () => {
    const LItems = C_ITEMS.map((R) => ({ ...R, IsDefault: 0 }));
    expect(defaultFilter(LItems, parseChoices(LItems)).operatorId).toBe(1126);
  });

  it('sends the filters and the page size', () => {
    expect(edfContractsRequest('TR', { seasonId: 3, operatorId: 1127, status: 1, search: ' side ' })).toEqual({
      Language: 'TR', SeasonID: 3, OperatorID: 1127, Status: 1, Search: 'side', PageSize: 500,
    });
  });

  it('sends the hotels as JSON text', () => {
    expect(addHotelsBody(new Set([5, 7]))).toEqual({ HotelIDs: '[5,7]' });
  });

  it('names the file after the hotel and the document', () => {
    expect(documentFileName({ TruvaID: 81, RevisionID: 42, Document: 2 })).toBe('81_42_MinStay.xml');
  });
});
