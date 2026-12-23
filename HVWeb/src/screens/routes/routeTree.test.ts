import { describe, expect, it } from 'vitest';
import { buildRouteTree, findItem, hotelsOf, searchRows, selectionOf, visibleItems } from './routeTree';

const regions = [
  { RouteRegionsID: 1, RegionID: 10, RegionName: 'Manavgat' },
  { RouteRegionsID: 2, RegionID: 20, RegionName: 'Side' },
];
const subs = [
  { RouteSubRegionsID: 11, RegionID: 10, SubRegionID: 100, SubRegionName: 'Kızılot' },
  { RouteSubRegionsID: 12, RegionID: 10, SubRegionID: 101, SubRegionName: 'Cenger' },
  { RouteSubRegionsID: 21, RegionID: 20, SubRegionID: 200, SubRegionName: 'Kumköy' },
];
const hotels = [
  { RouteHotelsID: 1, SubRegionID: 100, HotelID: 5, HotelName: 'Adora Calma' },
  { RouteHotelsID: 2, SubRegionID: 100, HotelID: 6, HotelName: '' },
  { RouteHotelsID: 3, SubRegionID: 101, HotelID: 7, HotelName: 'İnci' },
  { RouteHotelsID: 4, SubRegionID: 999, HotelID: 8, HotelName: 'Orphan' },
];

describe('route tree', () => {
  it('groups sub regions under their region with hotel counts', () => {
    const LTree = buildRouteTree(regions, subs, hotels);
    expect(LTree.map((R) => [R.name, R.subRegions.length, R.hotelCount])).toEqual([['Manavgat', 2, 3], ['Side', 1, 0]]);
    expect(LTree[0].subRegions[0].hotelCount).toBe(2);
  });

  it('keeps sub regions whose region is not in the list', () => {
    const LTree = buildRouteTree([], [{ ...subs[0], RegionName: 'Manavgat' }], []);
    expect(LTree[0]).toMatchObject({ id: 0, regionId: 10, name: 'Manavgat' });
    expect(LTree[0].subRegions).toHaveLength(1);
  });

  it('counts the hotels of a repeated sub region once', () => {
    const LTree = buildRouteTree(regions, [...subs, { ...subs[0], RouteSubRegionsID: 13 }], hotels);
    expect(LTree[0].subRegions).toHaveLength(3);
    expect(LTree[0].hotelCount).toBe(3);
  });

  it('skips the sub regions of collapsed regions', () => {
    const LTree = buildRouteTree(regions, subs, hotels);
    expect(visibleItems(LTree, new Set([10])).map(selectionOf)).toEqual([
      { kind: 'region', id: 10 },
      { kind: 'region', id: 20 },
      { kind: 'sub', id: 21 },
    ]);
  });

  it('lists the hotels of the selected sub region or region', () => {
    const LTree = buildRouteTree(regions, subs, hotels);
    expect(hotelsOf(hotels, findItem(LTree, { kind: 'sub', id: 11 }))).toHaveLength(2);
    expect(hotelsOf(hotels, findItem(LTree, { kind: 'region', id: 10 }))).toHaveLength(3);
    expect(hotelsOf(hotels, findItem(LTree, { kind: 'sub', id: 99 }))).toEqual([]);
  });

  it('searches with Turkish letters', () => {
    expect(searchRows(hotels, ['HotelName'], 'inci')).toHaveLength(1);
    expect(searchRows(hotels, ['HotelName'], ' ')).toHaveLength(4);
  });
});
