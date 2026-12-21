// Profil ve kullanıcı yetkileri ekranının saf mantığı (masaüstü TfrmPermissions). Yetkiler [system].[UsersGrants]
// tablosundadır: Type 1021 profil (User = profilin SystemID'si), 1031 kullanıcı (User = UsersID).
import type { EntityRow } from '../../api/entities';
import { C_GRANT_ADMIN, C_GRANT_CREATE, C_GRANT_DELETE, C_GRANT_READ, C_GRANT_UPDATE, C_SYSTEM_TYPE_FORMS, C_SYSTEM_TYPE_MODULES, C_SYSTEM_TYPE_REPORTS } from '../../lib/catalog';

export const C_GRANT_TYPE_PROFILE = 1021;
export const C_GRANT_TYPE_USER = 1031;
const C_SYSTEM_TYPE_PRODUCTS = 1011;
const C_GRANT_SUPERVISOR = 10440;
const C_REPORT_PREVIEW = 10445;
const C_REPORT_EXPORT = 10446;
const C_REPORT_PERSONAL = 10447;
export const C_LEVEL_NONE = 0;
const C_STATUS_ACTIVE = 1;

/** Seviye kutusunun sırası: az yetkiliden çok yetkiliye (kümülatif). */
const C_FORM_LEVELS = [C_GRANT_READ, C_GRANT_CREATE, C_GRANT_UPDATE, C_GRANT_DELETE, C_GRANT_SUPERVISOR, C_GRANT_ADMIN];
const C_REPORT_LEVELS = [C_REPORT_PREVIEW, C_REPORT_EXPORT, C_REPORT_PERSONAL];
const C_LEVEL_NAMES: Record<number, string> = {
  [C_GRANT_ADMIN]: 'Admin',
  [C_GRANT_SUPERVISOR]: 'Supervisor',
  [C_GRANT_DELETE]: 'Delete',
  [C_GRANT_UPDATE]: 'Update',
  [C_GRANT_CREATE]: 'Create',
  [C_GRANT_READ]: 'Read',
  [C_REPORT_PREVIEW]: 'Preview',
  [C_REPORT_EXPORT]: 'Export',
  [C_REPORT_PERSONAL]: 'Personal data',
};

export interface PermissionOwner {
  id: number;
  name: string;
}

export interface PermissionItem {
  formId: number;
  sysType: number;
  productId: number;
  moduleId: number;
  name: string;
  productName: string;
  moduleName: string;
}

export interface PermissionGrant {
  grantsId: number;
  productId: number;
  moduleId: number;
  groupId: number;
  sysType: number;
  details: string;
  level: number;
  deleteLevel: number;
  reportLevel: number;
  status: number;
}

const num = (AValue: unknown) => Number(AValue ?? 0) || 0;
const nameOf = (ARow: EntityRow) => String(ARow.NameUser || ARow.NameEN || '');

export function isReport(AItem: PermissionItem): boolean {
  return AItem.sysType === C_SYSTEM_TYPE_REPORTS;
}

export function levelName(ALevel: number): string {
  return C_LEVEL_NAMES[ALevel] ?? '';
}

/** Satırın türüne göre seçilebilecek seviyeler; ilk seçenek "No access" (0). */
export function levelsFor(AItem: PermissionItem): number[] {
  return [C_LEVEL_NONE, ...(isReport(AItem) ? C_REPORT_LEVELS : C_FORM_LEVELS)];
}

/** system listesinden (Type 0: hepsi) formlar ve raporlar; ürün ve modül adları aynı listeden. */
export function parseItems(ARows: EntityRow[]): PermissionItem[] {
  const LNames = new Map<number, string>();
  for (const LRow of ARows) {
    const LType = num(LRow.Type);
    if (LType === C_SYSTEM_TYPE_PRODUCTS || LType === C_SYSTEM_TYPE_MODULES) LNames.set(num(LRow.SystemID), nameOf(LRow));
  }
  return ARows
    .filter((R) => num(R.Type) === C_SYSTEM_TYPE_FORMS || num(R.Type) === C_SYSTEM_TYPE_REPORTS)
    .map((R) => ({
      formId: num(R.SystemID),
      sysType: num(R.Type),
      productId: num(R.Product),
      moduleId: num(R.Module),
      name: nameOf(R),
      productName: LNames.get(num(R.Product)) ?? '',
      moduleName: LNames.get(num(R.Module)) ?? '',
    }));
}

/** Sahipler: kullanıcı yetkilerinde users listesi, profil yetkilerinde system listesindeki profiller (Type 1021). */
export function parseOwners(ARows: EntityRow[], AGrantType: number): PermissionOwner[] {
  if (AGrantType === C_GRANT_TYPE_USER) {
    return ARows.map((R) => ({ id: num(R.UsersID), name: `${String(R.FullName ?? '')} (${String(R.LoginName ?? '')})` })).filter((O) => O.id > 0);
  }
  return ARows.filter((R) => num(R.Type) === C_GRANT_TYPE_PROFILE).map((R) => ({ id: num(R.SystemID), name: nameOf(R) }));
}

/** usersgrants listesi -> form numarası -> satır. */
export function parseGrants(ARows: EntityRow[]): Map<number, PermissionGrant> {
  const LResult = new Map<number, PermissionGrant>();
  for (const R of ARows) {
    LResult.set(num(R.Form), {
      grantsId: num(R.GrantsID),
      productId: num(R.Product),
      moduleId: num(R.Module),
      groupId: num(R.Group),
      sysType: num(R.SysType),
      details: String(R.Details ?? ''),
      level: num(R.Grants),
      deleteLevel: num(R.Delete),
      reportLevel: num(R.Reports),
      status: num(R.Status),
    });
  }
  return LResult;
}

/** Listede görünen satırlar: kutu işaretli değilse yalnızca sahibin yetki satırı olanlar; metin süzgeci ad, ürün, modül, no. */
export function visibleItems(AItems: PermissionItem[], AGrants: Map<number, PermissionGrant>, AShowAll: boolean, AFilter: string): PermissionItem[] {
  const LText = AFilter.trim().toLocaleUpperCase('tr');
  return AItems.filter(
    (I) =>
      (AShowAll || AGrants.has(I.formId)) &&
      (LText === '' ||
        I.name.toLocaleUpperCase('tr').includes(LText) ||
        I.productName.toLocaleUpperCase('tr').includes(LText) ||
        I.moduleName.toLocaleUpperCase('tr').includes(LText) ||
        String(I.formId).includes(LText)),
  );
}

export type GrantChange = { kind: 'none' } | { kind: 'delete'; grantsId: number } | { kind: 'save'; grantsId: number; body: EntityRow };

/**
 * Seçilen seviyenin isteği: satır yoksa eklenir, varsa güncellenir, "No access" ise silinir. Var olan satırın diğer
 * alanları (Group, Delete, Reports, Details) korunur. Değişiklik yoksa istek yoktur.
 */
export function grantChange(AGrantType: number, AOwnerId: number, AItem: PermissionItem, AGrant: PermissionGrant | undefined, ALevel: number): GrantChange {
  if (!AGrant && ALevel === C_LEVEL_NONE) return { kind: 'none' };
  if (AGrant && AGrant.level === ALevel && AGrant.status === C_STATUS_ACTIVE) return { kind: 'none' };
  if (ALevel === C_LEVEL_NONE) return AGrant ? { kind: 'delete', grantsId: AGrant.grantsId } : { kind: 'none' };
  const LGrant = AGrant ?? { grantsId: 0, productId: AItem.productId, moduleId: AItem.moduleId, groupId: 0, sysType: AItem.sysType, details: '', level: 0, deleteLevel: 0, reportLevel: 0, status: 0 };
  return {
    kind: 'save',
    grantsId: LGrant.grantsId,
    body: {
      Type: AGrantType,
      User: AOwnerId,
      Product: LGrant.productId,
      Module: LGrant.moduleId,
      Form: AItem.formId,
      Group: LGrant.groupId,
      SysType: LGrant.sysType,
      Details: LGrant.details,
      Grants: ALevel,
      Delete: LGrant.deleteLevel,
      Reports: LGrant.reportLevel,
      Status: C_STATUS_ACTIVE,
    },
  };
}
