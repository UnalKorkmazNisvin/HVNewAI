import { useCallback, useEffect, useMemo, useState } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { ApiError } from '../../api/http';
import { entitiesApi, type EntityRow } from '../../api/entities';
import type { CustomScreenProps } from '../types';
import { CascadeScreen, type PaneExtraContext } from './CascadeScreen';
import { cellText, num } from './cascade';
import { SimpleFormPanel } from './RecordFormPanel';
import { C_BOOKLET_FIELDS, C_BOOKLETS, C_ENTITY_BOOKLETS, C_ENTRY_CLOSED, C_GUIDES, C_VIEW_GUIDES, bookletsConfig, formValues, isoDay, newBooklet } from './ticketSales';

const C_CONFIG = bookletsConfig();

/** Koçanlar tablosunun New / Edit düğmeleri. */
function BookletTools({ ctx }: { ctx: PaneExtraContext }) {
  const [open, setOpen] = useState<'' | 'new' | 'edit'>('');
  const LGuide = ctx.selection[C_GUIDES];
  const LBooklet = ctx.selection[C_BOOKLETS];
  const LRow = open === 'edit' ? LBooklet : undefined;
  const close = useCallback(() => setOpen(''), []);
  return (
    <div className="period-editor">
      <button type="button" className="btn" onClick={() => setOpen('new')} disabled={ctx.busy || !ctx.canCreate || !LGuide}>New</button>
      <button type="button" className="btn" onClick={() => setOpen('edit')} disabled={ctx.busy || !ctx.canUpdate || !LBooklet}>Edit</button>
      {open && LGuide && (
        <SimpleFormPanel
          title="Ticket Booklet"
          subtitle={cellText(LGuide, 'GuideName')}
          entity={C_ENTITY_BOOKLETS}
          id={num(LRow, 'BookletID')}
          fields={C_BOOKLET_FIELDS}
          first={LRow ? formValues(C_BOOKLET_FIELDS, LRow) : newBooklet(LGuide, isoDay(new Date()))}
          extra={{ GuideID: num(LGuide, 'GuideID'), ...(LRow ? { RowVersion: LRow.RowVersion } : {}) }}
          onSaved={() => {
            close();
            // Rehberin boş bilet sayısı ve sıradaki numarası da değişir.
            ctx.refresh();
          }}
          onClose={close}
        />
      )}
    </div>
  );
}

const C_EXTRAS = { [C_BOOKLETS]: (ctx: PaneExtraContext) => <BookletTools ctx={ctx} /> };

/** ticketbooklets: Bilet Koçanları (10320). */
export function TicketBookletsScreen({ formId, listLanguage }: CustomScreenProps) {
  const { authorizedRequest } = useAuth();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [guides, setGuides] = useState<EntityRow[] | null>(null);
  const [error, setError] = useState('');

  useEffect(() => {
    const LAbort = new AbortController();
    api
      .list(C_ENTITY_BOOKLETS, { Language: listLanguage, View: C_VIEW_GUIDES }, LAbort.signal)
      .then((R) => setGuides(R.items))
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(E instanceof ApiError ? E.message : 'The list could not be loaded.');
      });
    return () => LAbort.abort();
  }, [api, listLanguage]);

  if (error) return <div className="alert alert-critical" role="alert">{error}</div>;
  if (!guides) return <p className="muted">Loading…</p>;
  const LOpen = num(guides[0], 'EntryOpen') === 1;
  return (
    <>
      {!LOpen && <p className="muted">{C_ENTRY_CLOSED}</p>}
      <CascadeScreen config={C_CONFIG} formId={formId} listLanguage={listLanguage} extras={C_EXTRAS} readOnly={!LOpen} />
    </>
  );
}
