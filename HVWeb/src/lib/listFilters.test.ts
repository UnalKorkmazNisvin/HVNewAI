import { describe, expect, it } from 'vitest';
import { listFiltersOf } from './listFilters';

const N = (entity: string, typeValue = 0) => listFiltersOf({ entity, typeValue })?.map((F) => F.field);

describe('listFilters', () => {
  it('a sub type has its own filters, other types fall back to the table', () => {
    expect(N('Geographics', 1113)).toEqual(['UpperID']);
    expect(N('geographics', 1118)).toEqual([]);
    expect(N('users', 1031)).toEqual(['ProfileID', 'DepartmentID']);
  });

  it('screens without a status parameter have no extra filters', () => {
    for (const LEntity of ['contacts', 'tasks', 'notes', 'events', 'lists', 'screendefs']) expect(N(LEntity)).toBeUndefined();
  });

  it('the operator type is not repeated: it is the filter of the screen definition', () => {
    expect(N('operators')).toEqual(['CountryID']);
  });
});
