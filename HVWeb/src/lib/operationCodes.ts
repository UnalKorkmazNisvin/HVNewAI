// [operation].[Operations] kodlarının anlamı (Sql\051 başlığı ve veritabanı, 19.12.2026).
//  - Types: form kaydının Lines değeri; [operation].[OperationTypes]().
//  - Status: 1 aktif, 0 pasif (toplu durum, Sql\082).
//  - Category yalnızca araç tiplerinde kullanımın (VehicleUsage, 23254-23258) sırasıdır; kullanımın metni
//    UsageText'te geldiği için listede ayrıca gösterilmez.

export const C_OPERATION_TYPES: ReadonlyArray<{ value: number; name: string }> = [
  { value: 1611, name: 'Aircraft Brands' },
  { value: 1612, name: 'Aircraft Models' },
  { value: 1631, name: 'Vehicle Brands' },
  { value: 1632, name: 'Vehicle Models' },
  { value: 1633, name: 'Vehicle Types' },
  { value: 1634, name: 'Vehicle Fuel Types' },
];

export function operationTypeName(AValue: unknown): string {
  const LType = C_OPERATION_TYPES.find((T) => T.value === Number(AValue));
  return LType ? LType.name : String(AValue ?? '');
}

export const C_STATUS_ACTIVE = 1;

export function statusText(AValue: unknown): string {
  return Number(AValue) === C_STATUS_ACTIVE ? 'Active' : 'Passive';
}
