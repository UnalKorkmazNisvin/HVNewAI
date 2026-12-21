import { useEffect, useMemo, useState } from 'react';
import { useShell } from '../components/AppLayout';
import { EntityTable, type ColumnDef } from '../components/EntityTable';
import type { EntityRow } from '../api/entities';
import { C_OPERATION_TYPES, C_STATUS_ACTIVE, operationTypeName, statusText } from '../lib/operationCodes';

// [operation].[GetOperationsList] kolonları (Sql\051). Ad: kullanıcı dilindeki metin, yoksa İngilizce.
const C_COLUMNS: ColumnDef[] = [
  { key: 'Code', title: 'Code', width: '8rem' },
  {
    key: 'Name',
    title: 'Name',
    value: (R: EntityRow) => (R.NameUser as string) || (R.NameEN as string) || '',
  },
  { key: 'Types', title: 'Type', width: '10rem', value: (R: EntityRow) => operationTypeName(R.Types) },
  { key: 'ReferenceName', title: 'Parent' },
  { key: 'UsageText', title: 'Usage' },
  { key: 'GroupCode', title: 'Group', width: '7rem' },
  { key: 'Order', title: 'Order', width: '5rem', align: 'end' },
  {
    key: 'Status',
    title: 'Status',
    width: '6rem',
    value: (R: EntityRow) => statusText(R.Status),
    render: (R: EntityRow) => (
      <span className={Number(R.Status) === C_STATUS_ACTIVE ? 'badge badge-success' : 'badge badge-neutral'}>
        {statusText(R.Status)}
      </span>
    ),
  },
];

export function OperationsPage() {
  // 0 = tüm türler. Not: sunucuda türsüz istek için yetki satırı yoktur ([system].[EntityFormID]);
  // tam yetkili olmayan kullanıcı "All types"ta 403 alabilir, o durumda bir tür seçer.
  const { setTitle } = useShell();
  useEffect(() => setTitle('Operations'), [setTitle]);
  const [types, setTypes] = useState(0);
  const filters = useMemo(() => ({ Types: types }), [types]);

  return (
    <>
      <div className="page-head">
        <h1 className="title">Operations</h1>
        <label className="inline-field">
          <span className="muted">Type</span>
          <select value={types} onChange={(E) => setTypes(Number(E.target.value))}>
            <option value={0}>All types</option>
            {C_OPERATION_TYPES.map((T) => (
              <option key={T.value} value={T.value}>
                {T.name}
              </option>
            ))}
          </select>
        </label>
      </div>
      <EntityTable entity="operations" columns={C_COLUMNS} filters={filters} rowKey={(R) => R.OperationID as number} />
    </>
  );
}
