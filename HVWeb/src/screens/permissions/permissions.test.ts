import { describe, expect, it } from 'vitest';
import { C_GRANT_TYPE_PROFILE, C_GRANT_TYPE_USER, grantChange, levelsFor, parseGrants, parseItems, parseOwners, visibleItems } from './permissions';

const LSystem = [
  { SystemID: 10118, Type: 1011, NameEN: 'Travel' },
  { SystemID: 10132, Type: 1012, NameEN: 'Operations', NameUser: 'Operasyon' },
  { SystemID: 11244, Type: 1013, Product: 10118, Module: 10132, NameEN: 'Vehicle Brands' },
  { SystemID: 12001, Type: 1014, Product: 10118, Module: 10132, NameEN: 'Daily list' },
  { SystemID: 11133, Type: 1021, NameEN: 'Full access' },
];

describe('permissions', () => {
  it('splits forms, reports and owners', () => {
    const LItems = parseItems(LSystem);
    expect(LItems).toHaveLength(2);
    expect(LItems[0]).toMatchObject({ formId: 11244, productName: 'Travel', moduleName: 'Operasyon' });
    expect(levelsFor(LItems[1])).toEqual([0, 10445, 10446, 10447]);
    expect(parseOwners(LSystem, C_GRANT_TYPE_PROFILE)).toEqual([{ id: 11133, name: 'Full access' }]);
    expect(parseOwners([{ UsersID: 5, FullName: 'Ali Veli', LoginName: 'ali' }], C_GRANT_TYPE_USER)).toEqual([{ id: 5, name: 'Ali Veli (ali)' }]);
  });

  it('shows only granted rows unless all forms is checked', () => {
    const LItems = parseItems(LSystem);
    const LGrants = parseGrants([{ GrantsID: 7, Form: 11244, Grants: 10444, Status: 1 }]);
    expect(visibleItems(LItems, LGrants, false, '').map((I) => I.formId)).toEqual([11244]);
    expect(visibleItems(LItems, LGrants, true, 'daily').map((I) => I.formId)).toEqual([12001]);
  });

  it('builds add, update, delete and no-op requests', () => {
    const [LForm] = parseItems(LSystem);
    const LGrants = parseGrants([{ GrantsID: 7, Form: 11244, Product: 10118, Module: 10132, Group: 3, SysType: 1013, Details: '{"x":1}', Grants: 10444, Delete: 2, Reports: 0, Status: 1 }]);
    expect(grantChange(C_GRANT_TYPE_USER, 5, LForm, undefined, 0)).toEqual({ kind: 'none' });
    expect(grantChange(C_GRANT_TYPE_USER, 5, LForm, LGrants.get(11244), 10444)).toEqual({ kind: 'none' });
    expect(grantChange(C_GRANT_TYPE_USER, 5, LForm, LGrants.get(11244), 0)).toEqual({ kind: 'delete', grantsId: 7 });
    const LUpdate = grantChange(C_GRANT_TYPE_USER, 5, LForm, LGrants.get(11244), 10442);
    expect(LUpdate).toMatchObject({ kind: 'save', grantsId: 7, body: { Group: 3, Details: '{"x":1}', Delete: 2, Grants: 10442, User: 5, Type: 1031 } });
    const LNew = grantChange(C_GRANT_TYPE_PROFILE, 11133, LForm, undefined, 10439);
    expect(LNew).toMatchObject({ kind: 'save', grantsId: 0, body: { Product: 10118, Module: 10132, SysType: 1013, Grants: 10439, Status: 1 } });
  });
});
