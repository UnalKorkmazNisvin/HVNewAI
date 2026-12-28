import { describe, expect, it } from 'vitest';
import { normalizeTime, parseCell, pickRow, pickerRows, rowCode, searchPicker } from './cascade';
import { routeSettingsConfig } from './routeSettings';
import { C_REGION_COMBINATIONS } from './regionCombinations';

describe('cascade cells', () => {
  it('normalizes durations', () => {
    expect(normalizeTime('1:05')).toBe('01:05');
    expect(normalizeTime('23:59')).toBe('23:59');
    expect(normalizeTime('24:00')).toBeNull();
    expect(normalizeTime('1:5')).toBeNull();
  });

  it('validates cell values like the desktop', () => {
    expect(parseCell('integer', ' 12 ')).toEqual({ ok: true, value: 12, shown: '12' });
    expect(parseCell('integer', '-1').ok).toBe(false);
    expect(parseCell('decimal', '1,5')).toEqual({ ok: true, value: 1.5, shown: '1.5' });
    expect(parseCell('decimal', '1.234,5')).toEqual({ ok: true, value: 1234.5, shown: '1234.5' });
    expect(parseCell('decimal', '1.500')).toEqual({ ok: false, message: '"1.500" can be read in two ways. Write 1500 or 1.5000.' });
    expect(parseCell('decimal', '-0.5').ok).toBe(false);
    expect(parseCell('decimal', 'x').ok).toBe(false);
    expect(parseCell('time', '2:30')).toEqual({ ok: true, value: '02:30', shown: '02:30' });
    expect(parseCell('text', 'a').ok).toBe(false);
  });

  it('filters, searches and selects rows', () => {
    const LRows = [
      { GeographicID: 1, NameEN: 'Side', GeographicCode: 'SID', UpperID: 7 },
      { GeographicID: 2, NameEN: 'Kemer', GeographicCode: 'KEM', UpperID: 8 },
    ];
    expect(pickerRows(LRows, { title: '', targetEntity: 'geographics', targetType: 1114, filterField: 'UpperID', filterValue: 7 })).toHaveLength(1);
    expect(searchPicker(LRows, 'kem')[0].GeographicID).toBe(2);
    expect(rowCode(LRows[0])).toBe('SID');
    expect(pickRow(LRows, 'GeographicID', 2)).toBe(1);
    expect(pickRow(LRows, 'GeographicID', 99)).toBe(0);
    expect(pickRow([], 'GeographicID', 1)).toBe(-1);
  });
});

describe('route settings', () => {
  const owner = { OwnerID: 40, CityID: 7 };
  it('builds list bodies from the selection', () => {
    const LRoute = routeSettingsConfig(101);
    expect(LRoute.listBody(0, [], 'TR')).toEqual({ Language: 'TR', Type: 101, View: 1 });
    expect(LRoute.listBody(1, [owner], 'TR')).toEqual({ Language: 'TR', Type: 101, RouteID: 40 });
    expect(routeSettingsConfig(103).listBody(2, [owner, { RegionID: 5 }], 'TR')).toEqual({ Language: 'TR', Type: 103, AirportID: 40, RegionID: 5 });
    expect(LRoute.listBody(3, [owner, { RegionID: 5 }, undefined], 'TR')).toBeNull();
  });

  it('picks regions from the owner city or all operational regions', () => {
    const LAirport = routeSettingsConfig(103);
    expect(LAirport.picker(1, 'add', [owner], false)).toMatchObject({ filterField: 'UpperID', filterValue: 7, targetType: 1114 });
    expect(LAirport.picker(1, 'add', [owner], true)).toMatchObject({ filterField: 'Level', filterValue: 1 });
    expect(LAirport.picker(3, 'add', [owner, { RegionID: 5 }, { SubRegionID: 9 }], false)).toMatchObject({ targetEntity: 'hotels', filterField: 'SubRegionID', filterValue: 9 });
    expect(LAirport.picker(2, 'add', [owner], false)).toBeNull();
  });

  it('sends the owner as airport or route', () => {
    expect(routeSettingsConfig(103).addBody(1, 'add', [owner], 5)).toEqual({ Type: 103, AirportID: 40, RouteID: 0, RegionID: 5 });
    expect(routeSettingsConfig(101).addBody(3, 'add', [owner], 77)).toEqual({ Type: 101, AirportID: 0, RouteID: 40, HotelID: 77 });
  });
});

describe('region combinations', () => {
  it('reads combinations of the selected city and regions', () => {
    const LSel = [{ CityID: 7 }, { RegionID: 5, RegionToID: 6 }];
    expect(C_REGION_COMBINATIONS.listBody(0, [], 'EN')).toEqual({ Language: 'EN', View: 1 });
    expect(C_REGION_COMBINATIONS.listBody(2, LSel, 'EN')).toEqual({ Language: 'EN', CityID: 7, RegionID: 5, RegionToID: 6 });
    expect(C_REGION_COMBINATIONS.addBody(1, 'add', LSel, 9)).toEqual({ CityID: 7, RegionID: 9, RegionToID: 9 });
    expect(C_REGION_COMBINATIONS.addBody(2, 'add', LSel, 11)).toEqual({ SubRegionFrom: 11, SubRegionTo: 11 });
    expect(C_REGION_COMBINATIONS.picker(2, 'add', LSel, false)).toMatchObject({ targetType: 1115, filterValue: 5 });
  });
});

import { C_PICKUP_TIMES } from './pickupTimes';

describe('pick-up times', () => {
  const tour = { OwnerID: 3, ExcursionID: 3 };
  it('lists sub regions and hotels of the selected tour', () => {
    expect(C_PICKUP_TIMES.listBody(0, [], 'EN')).toEqual({ Language: 'EN', View: 1 });
    expect(C_PICKUP_TIMES.listBody(1, [tour], 'EN')).toEqual({ Language: 'EN', View: 0, Types: 101, ExcursionID: 3 });
    expect(C_PICKUP_TIMES.listBody(2, [tour, { SubRegionID: 601 }], 'EN')).toEqual({ Language: 'EN', View: 0, Types: 103, ExcursionID: 3, SubRegionID: 601 });
  });
  it('builds the add bodies', () => {
    expect(C_PICKUP_TIMES.addBody(1, 'copy', [tour], 9)).toEqual({ ExcursionID: 3, Types: 101, SourceID: 9 });
    expect(C_PICKUP_TIMES.addBody(1, 'region', [tour], 501)).toEqual({ ExcursionID: 3, Types: 101, RegionID: 501 });
    expect(C_PICKUP_TIMES.addBody(2, 'hotel', [tour, { SubRegionID: 601 }], 801)).toEqual({ ExcursionID: 3, Types: 103, SubRegionID: 601, HotelID: 801 });
    expect(C_PICKUP_TIMES.picker(1, 'copy', [tour], false)).toMatchObject({ targetEntity: 'excursions', targetType: 10402 });
    expect(C_PICKUP_TIMES.picker(2, 'hotel', [tour], false)).toBeNull();
  });
});

import { C_TOUR_DETAILS } from './tourDetails';
import { descendantsOf } from './cascade';

describe('tour details', () => {
  it('has two independent chains', () => {
    expect(descendantsOf(C_TOUR_DETAILS, 0)).toEqual([1]);
    expect(descendantsOf(C_TOUR_DETAILS, 2)).toEqual([3]);
    expect(descendantsOf(C_PICKUP_TIMES, 0)).toEqual([1, 2]);
  });
  it('adds the selected service to the selected tour', () => {
    expect(C_TOUR_DETAILS.directAdd!(1, 'selected', [{ ExcursionID: 3 }, undefined, { CategoryID: 2 }, { ServiceID: 70 }])).toEqual({ ExcursionID: 3, ServiceID: 70 });
    expect(C_TOUR_DETAILS.directAdd!(1, 'selected', [{ ExcursionID: 3 }])).toBeNull();
    expect(C_TOUR_DETAILS.listBody(3, [undefined, undefined, { CategoryID: 2 }], 'EN')).toEqual({ Language: 'EN', View: 2, CategoryID: 2 });
  });
});
