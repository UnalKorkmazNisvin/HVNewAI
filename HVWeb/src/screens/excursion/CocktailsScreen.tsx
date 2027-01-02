import { useEffect, useMemo, useState } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { ApiError } from '../../api/http';
import { entitiesApi } from '../../api/entities';
import { can, C_GLYPH_ADD, C_GLYPH_DELETE, C_GLYPH_REFRESH, C_GLYPH_SAVE } from '../../lib/catalog';
import { Glyph } from '../../components/NavPane';
import { log } from '../../lib/log';
import { todayIso } from './stops';
import {
  C_DEFAULT_DAYS,
  C_MAX_DAYS,
  C_VIEW_GUIDES,
  C_VIEW_HOTELS,
  C_VIEW_LANGS,
  cocktailsFilter,
  invalidTimes,
  parseHotels,
  parseLangs,
  saveBody,
  type CocktailHotel,
  type CocktailLang,
} from './cocktails';
import type { CustomScreenProps } from '../types';
import { DateInput } from '../../components/DateInput';

const C_ENTITY_COCKTAILS = 'cocktails';
const C_SEARCH_DELAY_MS = 400;

interface GuideOption {
  id: number;
  name: string;
}

/**
 * Kokteyl Saatleri (masaüstü TfrmCocktails): üstte otel rehberi ve giriş tarihi; sağda rehberin otelleri (varsayılan
 * o gün kaydı olanlar, "All hotels" rehberin dönemindeki bütün oteller ve arama); solda seçili otelin dil başına
 * buluşma yeri / info tarihi / saat tablosu ve Add / Update / Delete. Add kaydı yoksa ekler, varsa günceller.
 */
export function CocktailsScreen({ formId, listLanguage }: CustomScreenProps) {
  const { authorizedRequest } = useAuth();
  const catalog = useCatalog();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [date, setDate] = useState(todayIso());
  const [guides, setGuides] = useState<GuideOption[]>([]);
  const [guideId, setGuideId] = useState(0);
  const [allHotels, setAllHotels] = useState(false);
  const [search, setSearch] = useState('');
  const [searchText, setSearchText] = useState('');
  const [hotels, setHotels] = useState<CocktailHotel[]>([]);
  const [hotelId, setHotelId] = useState(0);
  const [langs, setLangs] = useState<CocktailLang[]>([]);
  const [cocktailsId, setCocktailsId] = useState(0);
  const [days, setDays] = useState(C_DEFAULT_DAYS);
  const [loading, setLoading] = useState(false);
  const [busy, setBusy] = useState(false);
  const [reload, setReload] = useState(0);
  const [error, setError] = useState('');
  const [status, setStatus] = useState('');
  const [confirmDelete, setConfirmDelete] = useState(false);
  const canCreate = can(catalog.grants, formId, 'create');
  const canUpdate = can(catalog.grants, formId, 'update');
  const canDelete = can(catalog.grants, formId, 'delete');
  const editable = (canCreate || canUpdate) && hotelId > 0 && langs.length > 0;
  const validDate = /^\d{4}-\d{2}-\d{2}$/.test(date);

  // Arama yazılırken her tuşta okunmaz (masaüstündeki zamanlayıcı gibi).
  useEffect(() => {
    const LTimer = window.setTimeout(() => setSearchText(search), C_SEARCH_DELAY_MS);
    return () => window.clearTimeout(LTimer);
  }, [search]);

  useEffect(() => {
    if (!validDate) return;
    const LAbort = new AbortController();
    api
      .list(C_ENTITY_COCKTAILS, cocktailsFilter(C_VIEW_GUIDES, listLanguage, date, 0), LAbort.signal)
      .then((R) => {
        const LGuides = R.items.map((I) => ({ id: Number(I.OwnerID ?? 0), name: String(I.OwnerName ?? '') }));
        setGuides(LGuides);
        setGuideId((G) => (LGuides.some((O) => O.id === G) ? G : 0));
      })
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(E instanceof ApiError ? E.message : 'The guides could not be loaded.');
      });
    return () => LAbort.abort();
  }, [api, listLanguage, date, validDate]);

  useEffect(() => {
    setHotels([]);
    setLangs([]);
    if (!validDate || guideId === 0) return;
    const LAbort = new AbortController();
    setLoading(true);
    api
      .list(C_ENTITY_COCKTAILS, cocktailsFilter(C_VIEW_HOTELS, listLanguage, date, guideId, { all: allHotels, search: searchText }), LAbort.signal)
      .then((R) => {
        const LHotels = parseHotels(R.items);
        setHotels(LHotels);
        setHotelId((H) => (LHotels.some((O) => O.hotelId === H) ? H : (LHotels[0]?.hotelId ?? 0)));
      })
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(E instanceof ApiError ? E.message : 'The hotels could not be loaded.');
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setLoading(false);
      });
    return () => LAbort.abort();
  }, [api, listLanguage, date, validDate, guideId, allHotels, searchText, reload]);

  useEffect(() => {
    setLangs([]);
    setCocktailsId(0);
    setConfirmDelete(false);
    if (!validDate || guideId === 0 || hotelId === 0) return;
    const LAbort = new AbortController();
    api
      .list(C_ENTITY_COCKTAILS, cocktailsFilter(C_VIEW_LANGS, listLanguage, date, guideId, { hotelId }), LAbort.signal)
      .then((R) => {
        const LData = parseLangs(R.items);
        setLangs(LData.langs);
        setCocktailsId(LData.cocktailsId);
      })
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(E instanceof ApiError ? E.message : 'The cocktail hours could not be loaded.');
      });
    return () => LAbort.abort();
  }, [api, listLanguage, date, validDate, guideId, hotelId, reload]);

  function changeLang(AIndex: number, AField: 'point' | 'infoDate' | 'time', AValue: string) {
    setLangs((L) => L.map((V, I) => (I === AIndex ? { ...V, [AField]: AValue } : V)));
    setStatus('');
  }

  async function save(AUpdate: boolean) {
    const LInvalid = invalidTimes(langs);
    if (LInvalid.length > 0) {
      setError(`Enter the time as HH:MM (${LInvalid.join(', ')}).`);
      return;
    }
    setBusy(true);
    setError('');
    setStatus('');
    try {
      await api.save(C_ENTITY_COCKTAILS, AUpdate ? cocktailsId : 0, saveBody(guideId, hotelId, date, langs, days));
      log.info('cocktails saved', { hotel: hotelId, update: AUpdate });
      setStatus('Saved.');
      setReload((R) => R + 1);
    } catch (E) {
      setError(E instanceof ApiError ? E.message : 'The cocktail hours could not be saved.');
    } finally {
      setBusy(false);
    }
  }

  async function remove() {
    if (!confirmDelete) {
      setConfirmDelete(true);
      return;
    }
    setBusy(true);
    setError('');
    try {
      await api.remove(C_ENTITY_COCKTAILS, cocktailsId);
      log.info('cocktails deleted', { id: cocktailsId });
      setStatus('Deleted.');
      setReload((R) => R + 1);
    } catch (E) {
      setError(E instanceof ApiError ? E.message : 'The cocktail hours could not be deleted.');
    } finally {
      setBusy(false);
      setConfirmDelete(false);
    }
  }

  const hotel = hotels.find((H) => H.hotelId === hotelId);

  return (
    <div className="cocktails">
      <div className="card cocktails-head">
        <label className="inline-field">
          <span>Hotel Guide</span>
          <select aria-label="Hotel Guide" value={guideId} onChange={(E) => setGuideId(Number(E.target.value))} disabled={busy}>
            <option value={0}>Select a guide…</option>
            {guides.map((G) => (
              <option key={G.id} value={G.id}>{G.name}</option>
            ))}
          </select>
        </label>
        <label className="inline-field">
          <span>Arrival Date</span>
          <DateInput aria-label="Arrival Date" value={date} onChange={setDate} disabled={busy} />
        </label>
        <label className="inline-field">
          <span>Day</span>
          <input type="number" aria-label="Day" className="cocktails-days" min={0} max={C_MAX_DAYS} value={days} onChange={(E) => setDays(Math.max(0, Math.min(C_MAX_DAYS, Number(E.target.value) || 0)))} title="Info date = arrival date + day, when a line has no info date" />
        </label>
        <span className="spacer" />
        {status && <span className="muted nowrap" role="status">{status}</span>}
        <button type="button" className="btn" onClick={() => setReload((R) => R + 1)} disabled={busy || loading}>
          <Glyph glyph={C_GLYPH_REFRESH} />
          Refresh
        </button>
      </div>
      {error && <div className="alert alert-critical" role="alert">{error}</div>}
      <div className="cocktails-body">
        <section className="card cascade-pane" aria-label="Cocktail hours">
          <div className="cascade-head">
            <h2 className="cascade-title">Cocktail Hours{hotel ? ` – ${hotel.name}` : ''}</h2>
            <span className="spacer" />
            {canDelete && cocktailsId > 0 && (
              <>
                {confirmDelete && <button type="button" className="btn btn-subtle" onClick={() => setConfirmDelete(false)} disabled={busy}>Keep</button>}
                <button type="button" className={`btn${confirmDelete ? ' btn-critical' : ''}`} onClick={() => void remove()} disabled={busy}>
                  <Glyph glyph={C_GLYPH_DELETE} />
                  {confirmDelete ? 'Confirm delete' : 'Delete'}
                </button>
              </>
            )}
            {canUpdate && cocktailsId > 0 && (
              <button type="button" className="btn" onClick={() => void save(true)} disabled={busy || !editable}>
                <Glyph glyph={C_GLYPH_SAVE} />
                Update
              </button>
            )}
            {canCreate && (
              <button type="button" className="btn btn-accent" onClick={() => void save(false)} disabled={busy || !editable || guideId === 0}>
                <Glyph glyph={C_GLYPH_ADD} />
                Add
              </button>
            )}
          </div>
          <div className="table-wrap cascade-wrap">
            <table className="grid cascade-grid">
              <thead>
                <tr>
                  <th>Language</th>
                  <th>Meeting Point</th>
                  <th>Info Date</th>
                  <th>Time</th>
                </tr>
              </thead>
              <tbody>
                {langs.length === 0 && (
                  <tr>
                    <td className="empty" colSpan={4}>{guideId === 0 ? 'Select a guide.' : hotelId === 0 ? 'Select a hotel.' : 'No languages.'}</td>
                  </tr>
                )}
                {langs.map((L, I) => (
                  <tr key={L.code}>
                    <td>{L.name || L.code}</td>
                    <td className="cell-input"><input aria-label={`Meeting point, ${L.name}`} value={L.point} disabled={!editable || busy} onChange={(E) => changeLang(I, 'point', E.target.value)} /></td>
                    <td className="cell-input"><DateInput aria-label={`Info date, ${L.name}`} value={L.infoDate} disabled={!editable || busy} onChange={(V) => changeLang(I, 'infoDate', V)} /></td>
                    <td className="cell-input"><input aria-label={`Time, ${L.name}`} placeholder="HH:MM" value={L.time} disabled={!editable || busy} onChange={(E) => changeLang(I, 'time', E.target.value)} /></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
        <section className="card cascade-pane" aria-label="Guide hotels">
          <div className="cascade-head">
            <h2 className="cascade-title">Guide Hotels</h2>
            <span className="muted small nowrap">{loading ? 'Loading…' : guideId ? hotels.length : ''}</span>
            <span className="spacer" />
            <label className="check small">
              <input type="checkbox" checked={allHotels} onChange={(E) => setAllHotels(E.target.checked)} disabled={guideId === 0} />
              All hotels
            </label>
            {allHotels && <input className="search" type="search" placeholder="Search…" aria-label="Search hotels" value={search} onChange={(E) => setSearch(E.target.value)} />}
          </div>
          <div className="table-wrap cascade-wrap">
            <table className="grid cascade-grid">
              <thead>
                <tr>
                  <th>Hotel</th>
                  <th>Region</th>
                  <th className="num">Record Id</th>
                  <th>Cocktail</th>
                </tr>
              </thead>
              <tbody>
                {!loading && hotels.length === 0 && (
                  <tr>
                    <td className="empty" colSpan={4}>{guideId === 0 ? 'Select a guide.' : allHotels ? 'No hotels.' : 'No cocktail records on this day. Tick "All hotels" to add one.'}</td>
                  </tr>
                )}
                {hotels.map((H) => (
                  <tr key={H.hotelId} className={`row-link${H.hotelId === hotelId ? ' selected' : ''}${H.inPeriod ? '' : ' muted'}`} onClick={() => setHotelId(H.hotelId)} title={H.inPeriod ? H.code : `${H.code} – not in the guide's period on this day`}>
                    <td>{H.name}</td>
                    <td>{H.subRegion}</td>
                    <td className="num">{H.hotelId}</td>
                    <td>{H.summary}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
      </div>
    </div>
  );
}
