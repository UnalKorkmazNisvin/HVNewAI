import { useEffect, useState } from 'react';
import type { EntityRow } from '../../api/entities';
import { Glyph } from '../../components/NavPane';
import { C_GLYPH_ADD, C_GLYPH_DELETE, C_GLYPH_SAVE } from '../../lib/catalog';
import { log } from '../../lib/log';
import { C_ENTITY_ROOMS, C_ROOM_FIELDS, C_VIEW_CHOICES, invalidFields, invalidMessage, roomIdsOf, toBody, toForm, toggleRoom, type Choice, type FormValues } from './factsheets';
import { FormField } from './FormField';
import { useFactsheetRows, type FactsheetTabProps } from './useFactsheetRows';

const C_KEY = 'FactsheetRoomID';

interface FactsheetRoomsProps extends FactsheetTabProps {
  views: Choice[];
  onDirty: (ADirty: boolean) => void;
}

/** Belgedeki odalar ve otelin HappyVerse odalarıyla eşleşmesi (bir belge odası birden çok odaya bağlanabilir). */
export function FactsheetRooms({ factsheetId, views, listLanguage, canCreate, canUpdate, canDelete, onDirty, onSaved }: FactsheetRoomsProps) {
  const { api, rows, loading, busy, error, setError, save, remove } = useFactsheetRows(C_ENTITY_ROOMS, C_KEY, factsheetId, listLanguage, onSaved);
  const [hotelRooms, setHotelRooms] = useState<EntityRow[]>([]);
  const [form, setForm] = useState<FormValues | null>(null);
  const [editing, setEditing] = useState<EntityRow | null>(null);
  const [dirty, setDirty] = useState(false);
  const [confirmDelete, setConfirmDelete] = useState(false);
  const invalid = form ? invalidFields(form, C_ROOM_FIELDS) : [];
  const enabled = !busy && (editing ? canUpdate : canCreate);

  useEffect(() => onDirty(dirty), [dirty, onDirty]);

  useEffect(() => {
    const LAbort = new AbortController();
    api
      .list(C_ENTITY_ROOMS, { Language: listLanguage, FactsheetID: factsheetId, View: C_VIEW_CHOICES }, LAbort.signal)
      .then((R) => setHotelRooms(R.items))
      .catch((E) => {
        if (!LAbort.signal.aborted) log.warn('hotel rooms failed', { error: String(E) });
      });
    return () => LAbort.abort();
  }, [api, factsheetId, listLanguage]);

  function open(ARow: EntityRow | null) {
    setEditing(ARow);
    setForm(toForm(ARow ?? {}, C_ROOM_FIELDS));
    setDirty(false);
    setConfirmDelete(false);
    setError('');
  }

  function close() {
    setForm(null);
    setEditing(null);
    setDirty(false);
    setConfirmDelete(false);
  }

  function change(AField: string, AValue: string) {
    setForm((F) => (F ? { ...F, [AField]: AValue } : F));
    setDirty(true);
  }

  async function submit() {
    if (!form) return;
    if (form.RoomName.trim() === '') return setError('Enter the room name.');
    if (invalid.length > 0) return setError(invalidMessage(form, invalid, C_ROOM_FIELDS));
    if (await save(editing, toBody(form, C_ROOM_FIELDS))) {
      if (editing) close();
      else open(null);
    }
  }

  async function removeRoom() {
    if (!confirmDelete) return setConfirmDelete(true);
    if (editing && (await remove(editing))) close();
  }

  const field = (AField: string, ALabel: string, AProps: { numeric?: boolean; className?: string; maxLength?: number } = {}) =>
    form && <FormField label={ALabel} value={form[AField]} disabled={!enabled} invalid={invalid.includes(AField)} onChange={(V) => change(AField, V)} {...AProps} />;
  const LSelected = form ? roomIdsOf(form.RoomIDs) : [];
  const LTotal = rows.reduce((S, R) => S + Number(R.RoomCount ?? 0), 0);

  return (
    <>
      <div className="cascade-head">
        <span className="muted small nowrap">{loading ? 'Loading…' : rows.length}</span>
        <span className="muted small nowrap"><span>Total Rooms:</span> <span translate="no">{LTotal}</span></span>
        <span className="spacer" />
        {canCreate && (
          <button type="button" className="btn" onClick={() => open(null)} disabled={busy || dirty}>
            <Glyph glyph={C_GLYPH_ADD} />
            New
          </button>
        )}
      </div>
      {error && <div className="alert alert-critical" role="alert">{error}</div>}
      {form && (
        <form className="factsheets-form" aria-label="Room" onSubmit={(E) => { E.preventDefault(); void submit(); }}>
          <div className="form-grid">
            {field('RoomName', 'Room Name', { className: 'field-wide', maxLength: 200 })}
            {field('RoomCount', 'Room Count', { numeric: true })}
            {field('Area', 'Area (m²)', { numeric: true })}
            {field('MaxPax', 'Max. Persons', { numeric: true })}
            {field('Beds', 'Bed Information', { maxLength: 200 })}
            <FormField label="Room View" value={form.ViewID} disabled={!enabled} onChange={(V) => change('ViewID', V)}>
              <option value="0">–</option>
              {form.ViewID !== '0' && !views.some((V) => String(V.id) === form.ViewID) && <option value={form.ViewID}>{String(editing?.ViewText || `#${form.ViewID}`)}</option>}
              {views.map((V) => (
                <option key={V.id} value={V.id} translate="no">{V.name}</option>
              ))}
            </FormField>
            {field('PageNo', 'Page', { numeric: true })}
            {field('Order', 'Order', { numeric: true })}
            {field('Notes', 'Notes', { className: 'field-wide', maxLength: 500 })}
          </div>
          <fieldset className="check-list factsheets-notes" disabled={!enabled}>
            <legend>Matched Rooms</legend>
            <div className="factsheets-rooms">
              {hotelRooms.length === 0 && <span className="muted">No records.</span>}
              {hotelRooms.map((R) => (
                <label key={String(R.RoomID)} className="check">
                  <input type="checkbox" checked={LSelected.includes(Number(R.RoomID))} onChange={() => change('RoomIDs', toggleRoom(form.RoomIDs, Number(R.RoomID)))} />
                  <span translate="no">{String(R.RoomName || R.RoomCode)}{Number(R.RoomCount) > 0 ? ` (${R.RoomCount})` : ''}</span>
                </label>
              ))}
            </div>
          </fieldset>
          <div className="factsheets-actions">
            <span className="spacer" />
            {editing && canDelete && (
              <button type="button" className={`btn${confirmDelete ? ' btn-critical' : ''}`} onClick={() => void removeRoom()} disabled={busy}>
                <Glyph glyph={C_GLYPH_DELETE} />
                {confirmDelete ? 'Confirm delete' : 'Delete'}
              </button>
            )}
            <button type="button" className="btn btn-subtle" onClick={close} disabled={busy}>{dirty ? 'Cancel' : 'Close'}</button>
            {(editing ? canUpdate : canCreate) && (
              <button type="submit" className="btn btn-accent" disabled={busy || !dirty}>
                <Glyph glyph={C_GLYPH_SAVE} />
                Save
              </button>
            )}
          </div>
        </form>
      )}
      <div className="table-wrap">
        <table className="grid cascade-grid">
          <thead>
            <tr>
              <th>Room Name</th>
              <th className="num">Room Count</th>
              <th className="num">Area (m²)</th>
              <th className="num">Max. Persons</th>
              <th>Bed Information</th>
              <th>Room View</th>
              <th>Matched Rooms</th>
            </tr>
          </thead>
          <tbody>
            {!loading && rows.length === 0 && (
              <tr>
                <td className="empty" colSpan={7}>No records.</td>
              </tr>
            )}
            {rows.map((R) => (
              <tr key={String(R[C_KEY])} tabIndex={0} className={`row-link${editing?.[C_KEY] === R[C_KEY] ? ' selected' : ''}`}
                onClick={() => !dirty && open(R)} onKeyDown={(E) => E.key === 'Enter' && !dirty && open(R)}>
                <td>{String(R.RoomName ?? '')}</td>
                <td className="num">{String(R.RoomCount ?? '')}</td>
                <td className="num">{String(R.Area ?? '')}</td>
                <td className="num">{String(R.MaxPax ?? '')}</td>
                <td>{String(R.Beds ?? '')}</td>
                <td>{String(R.ViewText ?? '')}</td>
                <td>{String(R.RoomsText ?? '')}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </>
  );
}
