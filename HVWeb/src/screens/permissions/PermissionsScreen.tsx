import { useEffect, useMemo, useState } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { ApiError } from '../../api/http';
import { entitiesApi } from '../../api/entities';
import { can, C_GLYPH_REFRESH } from '../../lib/catalog';
import { Glyph } from '../../components/NavPane';
import { log } from '../../lib/log';
import {
  C_GRANT_TYPE_USER,
  C_LEVEL_NONE,
  grantChange,
  isReport,
  levelName,
  levelsFor,
  parseGrants,
  parseItems,
  parseOwners,
  visibleItems,
  type PermissionGrant,
  type PermissionItem,
  type PermissionOwner,
} from './permissions';
import type { CustomScreenProps } from '../types';

const C_ENTITY_SYSTEM = 'system';
const C_ENTITY_USERS = 'users';
const C_ENTITY_GRANTS = 'usersgrants';

/**
 * Profil ve kullanıcı yetkileri (masaüstü TfrmPermissions). Formun sayfa eşlemesindeki RecordType yetki türüdür:
 * 1021 profil, 1031 kullanıcı. Solda sahipler, sağda seçili sahibin yetki satırı olan formlar ve raporlar; "All forms"
 * hepsini listeler. Satırdaki seviye değişince hemen kaydedilir: satır yoksa eklenir, varsa güncellenir, "No access"
 * silinir. Son yetki denetimi sunucudadır.
 */
export function PermissionsScreen({ page, formId }: CustomScreenProps) {
  const { authorizedRequest, user } = useAuth();
  const catalog = useCatalog();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const userLanguage = user?.languageCode || 'EN';
  const grantType = page.recordType === C_GRANT_TYPE_USER ? C_GRANT_TYPE_USER : 1021;

  const [owners, setOwners] = useState<PermissionOwner[]>([]);
  const [items, setItems] = useState<PermissionItem[]>([]);
  const [baseError, setBaseError] = useState('');
  const [baseLoading, setBaseLoading] = useState(true);
  const [ownerId, setOwnerId] = useState(0);
  const [ownerFilter, setOwnerFilter] = useState('');
  const [grants, setGrants] = useState<Map<number, PermissionGrant>>(new Map());
  const [grantsLoading, setGrantsLoading] = useState(false);
  const [showAll, setShowAll] = useState(false);
  const [formFilter, setFormFilter] = useState('');
  const [savingForm, setSavingForm] = useState(0);
  const [error, setError] = useState('');
  const [reloadGrants, setReloadGrants] = useState(0);

  const canUpdate = can(catalog.grants, formId, 'update');
  const canDelete = can(catalog.grants, formId, 'delete');

  // Formlar / raporlar (system, Type 0) ve sahipler (users ya da system içindeki profiller).
  useEffect(() => {
    const LAbort = new AbortController();
    setBaseLoading(true);
    setBaseError('');
    const LSystem = api.list(C_ENTITY_SYSTEM, { Language: userLanguage, Type: 0 }, LAbort.signal);
    const LOwners = grantType === C_GRANT_TYPE_USER ? api.list(C_ENTITY_USERS, {}, LAbort.signal) : LSystem;
    Promise.all([LSystem, LOwners])
      .then(([ASystem, AOwners]) => {
        setItems(parseItems(ASystem.items));
        setOwners(parseOwners(AOwners.items, grantType));
      })
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        setBaseError(E instanceof ApiError ? E.message : 'The forms and owners could not be loaded.');
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setBaseLoading(false);
      });
    return () => LAbort.abort();
  }, [api, grantType, userLanguage]);

  // Seçili sahibin yetki satırları.
  useEffect(() => {
    if (ownerId <= 0) {
      setGrants(new Map());
      return;
    }
    const LAbort = new AbortController();
    setGrantsLoading(true);
    setError('');
    api
      .list(C_ENTITY_GRANTS, { Type: grantType, User: ownerId }, LAbort.signal)
      .then((AResult) => setGrants(parseGrants(AResult.items)))
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        setError(E instanceof ApiError ? E.message : 'The permissions could not be loaded.');
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setGrantsLoading(false);
      });
    return () => LAbort.abort();
  }, [api, grantType, ownerId, reloadGrants]);

  const visibleOwners = useMemo(() => {
    const LText = ownerFilter.trim().toLocaleLowerCase('tr');
    return LText ? owners.filter((O) => O.name.toLocaleLowerCase('tr').includes(LText)) : owners;
  }, [owners, ownerFilter]);

  const rows = useMemo(() => visibleItems(items, grants, showAll, formFilter), [items, grants, showAll, formFilter]);

  async function applyLevel(AItem: PermissionItem, ALevel: number) {
    const LChange = grantChange(grantType, ownerId, AItem, grants.get(AItem.formId), ALevel);
    if (LChange.kind === 'none' || savingForm > 0) return;
    setSavingForm(AItem.formId);
    setError('');
    try {
      if (LChange.kind === 'delete') await api.remove(C_ENTITY_GRANTS, LChange.grantsId);
      else await api.save(C_ENTITY_GRANTS, LChange.grantsId, LChange.body);
      log.info('grant applied', { grantType, ownerId, formId: AItem.formId, level: ALevel });
    } catch (E) {
      setError(E instanceof ApiError ? E.message : 'The permission could not be saved.');
    } finally {
      setSavingForm(0);
      setReloadGrants((R) => R + 1);
    }
  }

  const ownerLabel = grantType === C_GRANT_TYPE_USER ? 'Users' : 'Profiles';

  return (
    <div className="screen-split">
      <aside className="side-list card" aria-label={ownerLabel}>
        <div className="side-head">
          <span className="side-title">{ownerLabel}</span>
          <input className="search" type="search" placeholder="Filter…" aria-label={`Filter ${ownerLabel.toLowerCase()}`} value={ownerFilter}
            onChange={(E) => setOwnerFilter(E.target.value)} />
        </div>
        {baseError && <div className="alert alert-critical">{baseError}</div>}
        <ul className="side-items">
          {visibleOwners.map((O) => (
            <li key={O.id}>
              <button type="button" className={`side-item${ownerId === O.id ? ' active' : ''}`} onClick={() => savingForm === 0 && setOwnerId(O.id)} title={O.name}>
                {O.name}
              </button>
            </li>
          ))}
          {baseLoading && <li className="muted small side-note">Loading…</li>}
          {!baseLoading && visibleOwners.length === 0 && !baseError && <li className="muted small side-note">No records</li>}
        </ul>
      </aside>

      <section className="card list-card">
        <div className="list-toolbar">
          <input className="search" type="search" placeholder="Search forms…" aria-label="Search forms and reports" value={formFilter}
            onChange={(E) => setFormFilter(E.target.value)} />
          <label className="check">
            <input type="checkbox" checked={showAll} onChange={(E) => setShowAll(E.target.checked)} />
            All forms
          </label>
          <span className="muted nowrap">
            {ownerId <= 0 ? 'Select an owner' : grantsLoading ? 'Loading…' : `${grants.size} permission(s)`}
          </span>
          <span className="spacer" />
          <button className="btn" type="button" onClick={() => setReloadGrants((R) => R + 1)} disabled={ownerId <= 0 || grantsLoading}>
            <Glyph glyph={C_GLYPH_REFRESH} />
            Refresh
          </button>
        </div>
        {error && (
          <div className="alert alert-critical" role="alert">
            {error}
          </div>
        )}
        {!canUpdate && ownerId > 0 && <div className="alert alert-caution">You can view these permissions but not change them.</div>}
        <div className="table-wrap">
          <table className="grid">
            <thead>
              <tr>
                <th style={{ width: '80px' }}>ID</th>
                <th style={{ width: '80px' }}>Kind</th>
                <th>Product</th>
                <th>Module</th>
                <th>Form / report</th>
                <th style={{ width: '170px' }}>Level</th>
              </tr>
            </thead>
            <tbody>
              {ownerId > 0 &&
                rows.map((I) => {
                  const LGrant = grants.get(I.formId);
                  const LLevel = LGrant?.level ?? C_LEVEL_NONE;
                  return (
                    <tr key={I.formId} className={LGrant ? undefined : 'row-muted'}>
                      <td data-label="ID">{I.formId}</td>
                      <td data-label="Kind">{isReport(I) ? 'Report' : 'Form'}</td>
                      <td data-label="Product">{I.productName}</td>
                      <td data-label="Module">{I.moduleName}</td>
                      <td data-label="Form / report">{I.name}</td>
                      <td data-label="Level">
                        <select
                          aria-label={`Level for ${I.name}`}
                          value={String(LLevel)}
                          disabled={!canUpdate || grantsLoading || savingForm > 0}
                          onChange={(E) => applyLevel(I, Number(E.target.value))}
                        >
                          {levelsFor(I)
                            .filter((L) => L !== C_LEVEL_NONE || canDelete || !LGrant)
                            .map((L) => (
                              <option key={L} value={String(L)}>
                                {L === C_LEVEL_NONE ? 'No access' : levelName(L)}
                              </option>
                            ))}
                          {LLevel !== C_LEVEL_NONE && !levelsFor(I).includes(LLevel) && <option value={String(LLevel)}>#{LLevel}</option>}
                        </select>
                        {savingForm === I.formId && <span className="muted small"> Saving…</span>}
                      </td>
                    </tr>
                  );
                })}
              {ownerId > 0 && !grantsLoading && rows.length === 0 && (
                <tr>
                  <td colSpan={6} className="empty">
                    {showAll ? 'No forms match the search.' : 'No permissions yet. Check "All forms" to grant a new one.'}
                  </td>
                </tr>
              )}
              {ownerId <= 0 && (
                <tr>
                  <td colSpan={6} className="empty">
                    Select a {grantType === C_GRANT_TYPE_USER ? 'user' : 'profile'} on the left.
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      </section>
    </div>
  );
}
