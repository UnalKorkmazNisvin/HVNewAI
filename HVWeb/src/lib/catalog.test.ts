import { describe, expect, it } from 'vitest';
import {
  buildModuleItems,
  buildModuleNav,
  can,
  canOpen,
  findLookup,
  parseGrants,
  parseScreenDefs,
  parseSystemRows,
  resolveFormScreen,
  type SystemRow,
} from './catalog';

// Sunucunun 'system' listesi biçiminde satır.
function row(ASystemID: number, AType: number, AModule: number, AOrder: number, AName: string, AStatus = 1) {
  return { SystemID: ASystemID, Type: AType, Module: AModule, Order: AOrder, IconID: 0, NameEN: AName, NameUser: '', Status: AStatus };
}

const C_ROWS: SystemRow[] = parseSystemRows([
  row(10126, 1012, 10126, 0, 'Definitions'),
  row(10127, 1012, 10126, 1, 'System Definitions'),
  row(10132, 1012, 10126, 6, 'Operations'),
  row(10999, 1012, 10126, 7, 'Passive', 0),
  row(10163, 1012, 0, 0, 'Address Book'),
  // Operations modülü: başlık (Order 0) + iki form, sonra altı boş başlık
  row(11243, 1013, 10132, 0, 'Transfer Operation'),
  row(11244, 1013, 10132, 1, 'Vehicle Brands'),
  row(11246, 1013, 10132, 3, 'Vehicle Types'),
  row(10223, 1013, 10132, 0, 'Region Settings'),
  row(12000, 1013, 10132, 4, 'Custom'),
]);

const C_SCREENS = parseScreenDefs({
  pages: [
    { formId: 11244, entity: 'operations', recordType: 1631 },
    { formId: 11246, entity: 'operations', recordType: 1633 },
    { formId: 10223, entity: 'routeregions', recordType: 0 },
  ],
  screens: [
    {
      entity: 'operations', typeValue: 0, title: 'Operations', keyField: 'OperationID', typeFilter: 'Types',
      hasLanguage: true, columns: [{ fieldName: 'Code', title: 'Code', width: 80 }, { fieldName: 'Name', title: 'Name' }],
    },
  ],
});

describe('catalog', () => {
  it('parseSystemRows: skips passive rows and falls back to the English name', () => {
    expect(C_ROWS.some((R) => R.systemId === 10999)).toBe(false);
    expect(C_ROWS[0].name).toBe('Definitions');
  });

  it('grants: Form 0 row applies to every form; Read and higher open', () => {
    const LAdmin = parseGrants({ format: 1, items: [[0, 1013, 10118, 0, 10439, 0, 0]] });
    expect(canOpen(LAdmin, 11244)).toBe(true);
    const LUser = parseGrants({ format: 1, items: [[11244, 1013, 10118, 10132, 10444, 0, 0]] });
    expect(canOpen(LUser, 11244)).toBe(true);
    expect(canOpen(LUser, 11246)).toBe(false);
    expect(() => parseGrants({})).toThrow();
  });

  it('buildModuleNav: main module with sub-modules becomes a group; modules without forms stay enabled', () => {
    const LGrants = parseGrants({ format: 1, items: [[11244, 1013, 10118, 10132, 10444, 0, 0]] });
    const LNav = buildModuleNav(C_ROWS, LGrants);
    expect(LNav.map((N) => N.name)).toEqual(['Definitions', 'Address Book']);
    expect(LNav[0].children.map((C) => C.name)).toEqual(['System Definitions', 'Operations']);
    expect(LNav[0].children[1].enabled).toBe(true);
    expect(LNav[1].enabled).toBe(true);
    const LNone = buildModuleNav(C_ROWS, parseGrants({ items: [] }));
    expect(LNone[0].children[1].enabled).toBe(false);
  });

  it('buildModuleItems: header without a screen groups the following forms; empty header closes the group', () => {
    const LItems = buildModuleItems(C_ROWS, parseGrants({ items: [[0, 0, 0, 0, 10439, 0, 0]] }), C_SCREENS, 10132);
    expect(LItems.map((I) => [I.title, I.group])).toEqual([
      ['Vehicle Brands', 'Transfer Operation'],
      ['Vehicle Types', 'Transfer Operation'],
      ['Region Settings', 'Region Settings'],
      ['Custom', 'Region Settings'],
    ]);
  });

  it('resolveFormScreen: typed page uses the base definition with its record type; custom entities are not listed', () => {
    const LScreen = resolveFormScreen(C_SCREENS, 11246);
    expect(LScreen.kind).toBe('list');
    if (LScreen.kind === 'list') {
      expect(LScreen.def.typeValue).toBe(1633);
      expect(LScreen.def.typeFilter).toBe('Types');
    }
    expect(resolveFormScreen(C_SCREENS, 10223).kind).toBe('custom');
    expect(resolveFormScreen(C_SCREENS, 12000).kind).toBe('none');
    expect(resolveFormScreen(null, 11246).kind).toBe('none');
  });

  it('can: cumulative levels (Update allows read/create/update, not delete)', () => {
    const LGrants = parseGrants({ items: [[11246, 1013, 10118, 10132, 10442, 0, 0]] });
    expect(can(LGrants, 11246, 'read')).toBe(true);
    expect(can(LGrants, 11246, 'create')).toBe(true);
    expect(can(LGrants, 11246, 'update')).toBe(true);
    expect(can(LGrants, 11246, 'delete')).toBe(false);
  });

  it('screens: side list and lookups; typed lookup row wins over the generic one', () => {
    const LScreens = parseScreenDefs({
      screens: [{ entity: 'system', typeValue: 1013, keyField: 'SystemID', columns: [{ fieldName: 'Code' }],
        side: { entity: 'system', title: 'Modules', typeField: 'Type', typeValue: 1012, keyField: 'SystemID', filterField: 'Module' },
        filter: { field: 'Product', title: 'Product', entity: 'system', entityType: 1011, default: 10118, applyToSide: true } }],
      lookups: [
        { entity: 'operations', field: 'ReferenceID', recordType: 0, targetEntity: 'operations', targetType: 1631 },
        { entity: 'operations', field: 'ReferenceID', recordType: 1633, targetEntity: 'operations', targetType: 1632 },
      ],
    });
    expect(LScreens.defs.get('system|1013')?.side).toMatchObject({ entity: 'system', filterField: 'Module', flat: false });
    expect(LScreens.defs.get('system|1013')?.filter).toMatchObject({ field: 'Product', entity: 'system', entityType: 1011, defaultValue: 10118, applyToSide: true });
    expect(findLookup(LScreens, 'operations', 1633, 'ReferenceID')?.targetType).toBe(1632);
    expect(findLookup(LScreens, 'operations', 1632, 'ReferenceID')?.targetType).toBe(1631);
    expect(findLookup(LScreens, 'operations', 1633, 'Code')).toBeUndefined();
  });
});

