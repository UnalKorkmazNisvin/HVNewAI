import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { ApiError } from '../../api/http';
import { entitiesApi, type EntityRow } from '../../api/entities';
import { EntityTable, type ColumnDef } from '../../components/EntityTable';
import { Glyph } from '../../components/NavPane';
import { can, C_GLYPH_ADD } from '../../lib/catalog';
import { cellText } from '../../lib/screenColumns';
import { C_STATUS_ACTIVE, statusText } from '../../lib/operationCodes';
import { C_CAPTION_TYPE_LABEL, C_CAPTION_TYPE_MESSAGE } from './captionForm';
import { CaptionPanel } from './CaptionPanel';
import type { CustomScreenProps } from '../types';

const C_ENTITY_GROUPS = 'captiongroups';
const C_ENTITY_DETAILS = 'captiondetails';
/** Group / Lines süzgeci yok: türün bütün kayıtları. */
const C_ALL = -1;

interface CaptionGroup {
  group: number;
  lines: number;
  iconId: number;
  name: string;
}

type PanelState = { captionId: number } | null;

const C_ALL_GROUP: CaptionGroup = { group: C_ALL, lines: C_ALL, iconId: 0, name: 'All' };

/**
 * Caption ve mesaj listesi (masaüstü TfrmCaptionList): solda ana gruplar ([Order] = 0 kayıtlar), sağda seçilen grubun
 * kayıtları. Kayıtlar captiongroups / captiondetails listelerinden okunur, captions/* uçlarıyla yazılır.
 * Ekranın türü formun sayfa eşlemesindeki RecordType'tır: 1003 caption, 1005 sistem mesajı.
 */
export function CaptionsScreen({ page, formId, title, listLanguage }: CustomScreenProps) {
  const { authorizedRequest, user } = useAuth();
  const catalog = useCatalog();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const userLanguage = user?.languageCode || 'EN';
  const captionType = page.recordType === C_CAPTION_TYPE_MESSAGE ? C_CAPTION_TYPE_MESSAGE : C_CAPTION_TYPE_LABEL;

  const [groups, setGroups] = useState<CaptionGroup[]>([C_ALL_GROUP]);
  const [selected, setSelected] = useState<CaptionGroup | null>(null);
  const [groupsError, setGroupsError] = useState('');
  const [groupFilter, setGroupFilter] = useState('');
  const [panel, setPanel] = useState<PanelState>(null);
  const [reloadSignal, setReloadSignal] = useState(0);
  const rowsRef = useRef<EntityRow[]>([]);

  // Ana gruplar; yenilemede önceki seçim (Group + Lines) korunur, ilk açılışta ilk ana grup seçilir.
  useEffect(() => {
    const LAbort = new AbortController();
    setGroupsError('');
    api
      .list(C_ENTITY_GROUPS, { CaptionType: captionType, Language: userLanguage }, LAbort.signal)
      .then((AResult) => {
        const LList: CaptionGroup[] = [
          C_ALL_GROUP,
          ...AResult.items.map((R) => ({
            group: Number(R.Group ?? 0),
            lines: Number(R.Lines ?? 0),
            iconId: Number(R.IconID ?? 0),
            name: String(R.NameUser || R.NameEN || ''),
          })),
        ];
        setGroups(LList);
        setSelected((S) => LList.find((G) => S && G.group === S.group && G.lines === S.lines) ?? LList[Math.min(1, LList.length - 1)]);
      })
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        setGroupsError(E instanceof ApiError ? E.message : 'The groups could not be loaded.');
        setSelected((S) => S ?? C_ALL_GROUP);
      });
    return () => LAbort.abort();
  }, [api, captionType, userLanguage, reloadSignal]);

  const visibleGroups = useMemo(() => {
    const LText = groupFilter.trim().toLocaleLowerCase('tr');
    return LText ? groups.filter((G) => G.group === C_ALL || G.name.toLocaleLowerCase('tr').includes(LText)) : groups;
  }, [groups, groupFilter]);

  const listUpper = listLanguage.toUpperCase();
  const columns = useMemo<ColumnDef[]>(
    () => [
      { key: 'CaptionID', title: 'ID', width: '80px', align: 'end' },
      { key: 'Order', title: 'Order', width: '64px', align: 'end' },
      { key: 'Level', title: 'Level', width: '64px', align: 'end' },
      { key: 'IconID', title: 'Icon no', width: '72px', align: 'end' },
      { key: 'NameEN', title: 'Name (EN)' },
      { key: 'NameUser', title: `Name (${listUpper})` },
      { key: 'HintEN', title: 'Hint (EN)', value: (R: EntityRow) => cellText(R, 'HintEN') },
      { key: 'HintUser', title: `Hint (${listUpper})`, value: (R: EntityRow) => cellText(R, 'HintUser') },
      {
        key: 'Status',
        title: 'Status',
        width: '90px',
        value: (R: EntityRow) => statusText(R.Status),
        render: (R: EntityRow) => (
          <span className={Number(R.Status) === C_STATUS_ACTIVE ? 'badge badge-success' : 'badge badge-neutral'}>{statusText(R.Status)}</span>
        ),
      },
    ],
    [listUpper],
  );

  const filters = useMemo(
    () => (selected ? { CaptionType: captionType, Group: selected.group, Lines: selected.lines, Language: listLanguage } : null),
    [selected, captionType, listLanguage],
  );

  const handleRows = useCallback((ARows: EntityRow[]) => {
    rowsRef.current = ARows;
  }, []);

  /** Yeni kaydın kaynağı: seçili grubun en büyük sıralı kaydı (masaüstünde listede seçili kayıt); "All"da yok. */
  function sourceId(): number {
    const LLast = rowsRef.current.reduce<EntityRow | null>((A, R) => (!A || Number(R.Order ?? 0) >= Number(A.Order ?? 0) ? R : A), null);
    return Number(LLast?.CaptionID ?? 0);
  }

  const canCreate = can(catalog.grants, formId, 'create');

  return (
    <>
      <div className="screen-split">
        <aside className="side-list card" aria-label="Main groups">
          <div className="side-head">
            <span className="side-title">Main groups</span>
            <input className="search" type="search" placeholder="Filter…" aria-label="Filter main groups" value={groupFilter}
              onChange={(E) => setGroupFilter(E.target.value)} />
          </div>
          {groupsError && <div className="alert alert-critical">{groupsError}</div>}
          <ul className="side-items">
            {visibleGroups.map((G) => (
              <li key={`${G.group}:${G.lines}`}>
                <button
                  type="button"
                  className={`side-item${selected && selected.group === G.group && selected.lines === G.lines ? ' active' : ''}`}
                  onClick={() => setSelected(G)}
                  title={G.group === C_ALL ? 'All records' : `${G.name} (group ${G.group}, line ${G.lines})`}
                >
                  {G.name}
                  {G.group !== C_ALL && <span className="side-item-meta">{G.group}.{G.lines}</span>}
                </button>
              </li>
            ))}
          </ul>
        </aside>
        {filters && (
          <EntityTable
            entity={C_ENTITY_DETAILS}
            columns={columns}
            filters={filters}
            pageSize={50}
            reloadSignal={reloadSignal}
            onRows={handleRows}
            rowKey={(R) => String(R.CaptionID ?? JSON.stringify(R))}
            onRowClick={(R) => Number(R.CaptionID ?? 0) > 0 && setPanel({ captionId: Number(R.CaptionID) })}
            actions={
              canCreate ? (
                <button type="button" className="btn btn-accent" onClick={() => setPanel({ captionId: 0 })}>
                  <Glyph glyph={C_GLYPH_ADD} />
                  New
                </button>
              ) : undefined
            }
          />
        )}
      </div>
      {panel && selected && (
        <CaptionPanel
          formId={formId}
          title={title}
          captionType={captionType}
          captionId={panel.captionId}
          seedGroup={selected.group}
          seedLines={selected.lines}
          seedSourceId={panel.captionId > 0 || selected.group === C_ALL ? 0 : sourceId()}
          onClose={() => setPanel(null)}
          onChanged={() => setReloadSignal((S) => S + 1)}
        />
      )}
    </>
  );
}
