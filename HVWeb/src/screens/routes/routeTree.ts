import type { EntityRow } from '../../api/entities';
import { cellText, num } from './cascade';

/**
 * Rota Ayarları ağacı: rotanın bölgeleri, altlarında alt bölgeleri ve otel sayıları. Üç liste (routeregions,
 * routesubregions, routehotels) rota için bir kez okunur; ağaç ve otel paneli bu satırlardan kurulur.
 */
export interface SubRegionNode {
  /** RouteSubRegionsID */
  id: number;
  row: EntityRow;
  name: string;
  hotelCount: number;
}

export interface RegionNode {
  /** RouteRegionsID; bölge kaydı yoksa 0 (alt bölgeleri var ama bölgesi listede değil). */
  id: number;
  regionId: number;
  row: EntityRow;
  name: string;
  subRegions: SubRegionNode[];
  hotelCount: number;
}

/** Ağaçta seçili satır: bölge (RegionID) ya da alt bölge (RouteSubRegionsID). */
export interface TreeSelection {
  kind: 'region' | 'sub';
  id: number;
}

export type TreeItem = { kind: 'region'; region: RegionNode } | { kind: 'sub'; region: RegionNode; sub: SubRegionNode };

/** Kaydın adı; ad yoksa (silinmiş otel, çevirisiz bölge) "#numara". */
export function nameOrId(ARow: EntityRow, ANameField: string, AIdField: string): string {
  return cellText(ARow, ANameField).trim() || `#${num(ARow, AIdField)}`;
}

export function buildRouteTree(ARegions: EntityRow[], ASubRegions: EntityRow[], AHotels: EntityRow[]): RegionNode[] {
  const LHotels = new Map<number, number>();
  for (const R of AHotels) LHotels.set(num(R, 'SubRegionID'), (LHotels.get(num(R, 'SubRegionID')) ?? 0) + 1);
  const LNodes = ARegions.map<RegionNode>((R) => ({
    id: num(R, 'RouteRegionsID'),
    regionId: num(R, 'RegionID'),
    row: R,
    name: nameOrId(R, 'RegionName', 'RegionID'),
    subRegions: [],
    hotelCount: 0,
  }));
  const LByRegion = new Map<number, RegionNode>();
  for (const N of LNodes) if (!LByRegion.has(N.regionId)) LByRegion.set(N.regionId, N);
  for (const R of ASubRegions) {
    const LRegionId = num(R, 'RegionID');
    let LNode = LByRegion.get(LRegionId);
    if (!LNode) {
      // Bölge kaydı olmayan alt bölge gizlenmez: bölge satırı yalnızca adıyla, sayıları olmadan görünür.
      const LRow = { RegionID: LRegionId, RegionName: R.RegionName };
      LNode = { id: 0, regionId: LRegionId, row: LRow, name: nameOrId(LRow, 'RegionName', 'RegionID'), subRegions: [], hotelCount: 0 };
      LByRegion.set(LRegionId, LNode);
      LNodes.push(LNode);
    }
    LNode.subRegions.push({
      id: num(R, 'RouteSubRegionsID'),
      row: R,
      name: nameOrId(R, 'SubRegionName', 'SubRegionID'),
      hotelCount: LHotels.get(num(R, 'SubRegionID')) ?? 0,
    });
  }
  // Aynı alt bölge rotada iki kez kayıtlıysa otelleri bölge toplamında bir kez sayılır.
  for (const N of LNodes) {
    N.hotelCount = [...subRegionIds(N)].reduce((S, I) => S + (LHotels.get(I) ?? 0), 0);
  }
  return LNodes;
}

function subRegionIds(ANode: RegionNode): Set<number> {
  return new Set(ANode.subRegions.map((S) => num(S.row, 'SubRegionID')));
}

/** Ekrandaki satır sırası (kapalı bölgelerin alt bölgeleri yok); yukarı / aşağı ok bu sırayla gezer. */
export function visibleItems(ATree: RegionNode[], ACollapsed: ReadonlySet<number>): TreeItem[] {
  return ATree.flatMap<TreeItem>((R) => [
    { kind: 'region', region: R },
    ...(ACollapsed.has(R.regionId) ? [] : R.subRegions.map<TreeItem>((S) => ({ kind: 'sub', region: R, sub: S }))),
  ]);
}

export function selectionOf(AItem: TreeItem): TreeSelection {
  return AItem.kind === 'region' ? { kind: 'region', id: AItem.region.regionId } : { kind: 'sub', id: AItem.sub.id };
}

export function findItem(ATree: RegionNode[], ASelection: TreeSelection | null): TreeItem | undefined {
  if (!ASelection) return undefined;
  return visibleItems(ATree, new Set()).find((I) => {
    const LSelection = selectionOf(I);
    return LSelection.kind === ASelection.kind && LSelection.id === ASelection.id;
  });
}

/** Seçili alt bölgenin, bölge seçiliyse bütün alt bölgelerinin otelleri. */
export function hotelsOf(AHotels: EntityRow[], AItem: TreeItem | undefined): EntityRow[] {
  if (!AItem) return [];
  const LIds = AItem.kind === 'sub' ? new Set([num(AItem.sub.row, 'SubRegionID')]) : subRegionIds(AItem.region);
  return AHotels.filter((R) => LIds.has(num(R, 'SubRegionID')));
}

/** Verilen alanlardan birinde arama metni geçen satırlar (Türkçe büyük / küçük harf). */
export function searchRows(ARows: EntityRow[], AFields: string[], ASearch: string): EntityRow[] {
  const LText = ASearch.trim().toLocaleLowerCase('tr');
  if (!LText) return ARows;
  return ARows.filter((R) => AFields.some((F) => cellText(R, F).toLocaleLowerCase('tr').includes(LText)));
}
