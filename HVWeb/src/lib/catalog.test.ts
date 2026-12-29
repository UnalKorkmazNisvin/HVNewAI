import { describe, expect, it } from 'vitest';
import {
  buildModuleItems,
  buildModuleNav,
  can,
  canOpen,
  findLookup,
  isDashboardName,
  isOverviewName,
  mainModuleName,
  parseGrants,
  parseScreenDefs,
  parseSystemRows,
  resolveFormScreen,
  startFormOf,
  visibleItemsOf,
  type FormScreen,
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

  it('buildModuleItems: a header is listed only if it has its own screen', () => {
    const LItems = buildModuleItems(C_ROWS, parseGrants({ items: [[0, 0, 0, 0, 10439, 0, 0]] }), C_SCREENS, 10132);
    expect(LItems.map((I) => I.title)).toEqual(['Vehicle Brands', 'Vehicle Types', 'Region Settings', 'Custom']);
    // Başlık (Region Settings) kendi ekranı olduğu için kendi grubunun ilk kartıdır.
    expect(LItems.map((I) => I.group)).toEqual(['Transfer Operation', 'Transfer Operation', 'Region Settings', 'Region Settings']);
  });

  it('buildModuleItems: a form before the first header or after an empty header has no group', () => {
    const LRows = parseSystemRows([
      row(1, 1013, 10133, 1, 'First'),
      { ...row(2, 1013, 10133, 0, 'Geographical Definitions'), NameUser: 'Coğrafi' },
      row(3, 1013, 10133, 1, 'Countries'),
      row(4, 1013, 10133, 0, 'Standalone'),
      { ...row(5, 1013, 10133, 0, 'Financial Definitions'), NameUser: 'Finansal' },
      row(6, 1013, 10133, 1, 'Banks'),
    ]);
    const LItems = buildModuleItems(LRows, parseGrants({ items: [] }), C_SCREENS, 10133);
    expect(LItems.map((I) => [I.formId, I.group])).toEqual([[1, ''], [3, 'Coğrafi'], [4, ''], [6, 'Finansal']]);
  });

  it('mainModuleName: only a sub-module has one, in the language of the user', () => {
    const LModules = parseSystemRows([
      { ...row(10134, 1012, 10134, 0, 'Contracts'), NameUser: 'Kontratlar' },
      row(10135, 1012, 10134, 1, 'Hotel'),
      row(10160, 1012, 0, 0, 'Address Book'),
      row(10170, 1012, 999, 1, 'Passive main module'),
    ]);
    expect([10135, 10134, 10160, 10170, 1].map((M) => mainModuleName(LModules, M))).toEqual(['Kontratlar', '', '', '', '']);
  });

  it('isOverviewName: whole word, any case', () => {
    expect(['Contract Monitor', 'Reservations Monitor', 'SALES DASHBOARD'].map(isOverviewName)).toEqual([true, true, true]);
    expect(['Contract Entry', 'Monitoring Rules', ''].map(isOverviewName)).toEqual([false, false, false]);
  });

  describe('startFormOf', () => {
    const LAll = parseGrants({ items: [[0, 0, 0, 0, 10439, 0, 0]] });
    // Kullanıcının dilindeki ad kuralı etkilemez: 10239 Türkçe adıyla gelir.
    const LRows = parseSystemRows([
      row(10240, 1013, 10135, 1, 'Contract Entry'),
      { ...row(10239, 1013, 10135, 2, 'Contract Monitor'), NameUser: 'Kontrat İzleme' },
      row(10293, 1013, 10135, 3, 'Reservations Monitor'),
      row(10500, 1013, 10136, 1, 'Only Form'),
    ]);
    const LScreens = parseScreenDefs({
      pages: [
        { formId: 10239, entity: 'contracts', recordType: 1 },
        { formId: 10293, entity: 'bookings', recordType: 1 },
      ],
      screens: [],
    });
    const LReady = (S: FormScreen): boolean => S.kind !== 'none';
    const LStart = (AModule: number, AGrants = LAll, AIsReady = LReady) =>
      startFormOf(buildModuleItems(LRows, AGrants, LScreens, AModule), AIsReady)?.formId;

    it('opens the first monitor in menu order', () => expect(LStart(10135)).toBe(10239));
    it('skips a monitor the user cannot open', () => {
      expect(LStart(10135, parseGrants({ items: [[10293, 1013, 10118, 10135, 10444, 0, 0]] }))).toBe(10293);
      expect(LStart(10135, parseGrants({ items: [[10240, 1013, 10118, 10135, 10444, 0, 0]] }))).toBeUndefined();
    });
    it('skips a monitor without a screen in this client', () => {
      expect(LStart(10135, LAll, (S) => S.kind === 'custom' && S.page.entity === 'bookings')).toBe(10293);
      expect(LStart(10135, LAll, () => false)).toBeUndefined();
    });
    describe('registered Dashboard form', () => {
      // Kontratlar (10135) gibi: Dashboard kaydı ekransız ve menüde Monitor'dan önce.
      const LItemsOf = (AGrants = LAll) =>
        buildModuleItems(
          parseSystemRows([
            row(10238, 1013, 10135, 1, 'Dashboard'),
            row(10239, 1013, 10135, 2, 'Contract Monitor'),
            row(10240, 1013, 10135, 3, 'Contract Entry'),
          ]),
          AGrants, LScreens, 10135,
        );
      const LNoDashboard = parseGrants({ items: [[10239, 1013, 10118, 10135, 10444, 0, 0]] });
      const LWithScreen = () => true;

      it('name must be exactly Dashboard', () => {
        expect(['Dashboard', ' dashboard ', 'Sales Dashboard'].map(isDashboardName)).toEqual([true, true, false]);
      });
      it('without a screen: opens the cards and has no card', () => {
        expect(startFormOf(LItemsOf(), LReady)).toBeUndefined();
        expect(visibleItemsOf(LItemsOf(), LReady).map((I) => I.formId)).toEqual([10239, 10240]);
      });
      it('with its own screen: opens it and has a card', () => {
        expect(startFormOf(LItemsOf(), LWithScreen)?.formId).toBe(10238);
        expect(visibleItemsOf(LItemsOf(), LWithScreen).map((I) => I.formId)).toEqual([10238, 10239, 10240]);
      });
      it('not permitted: opens the next overview form', () => {
        expect(startFormOf(LItemsOf(LNoDashboard), LReady)?.formId).toBe(10239);
        expect(startFormOf(LItemsOf(LNoDashboard), LWithScreen)?.formId).toBe(10239);
        expect(visibleItemsOf(LItemsOf(LNoDashboard), LWithScreen).map((I) => I.formId)).toEqual([10239, 10240]);
      });
    });
    it('opens the only form of a module, if permitted', () => {
      expect(LStart(10136)).toBe(10500);
      expect(LStart(10136, parseGrants({ items: [] }))).toBeUndefined();
    });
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

