import { useEffect, useMemo, useState } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { ApiError } from '../../api/http';
import { entitiesApi } from '../../api/entities';
import { log } from '../../lib/log';
import type { CustomScreenProps } from '../types';
import { CascadeScreen, type PaneExtraContext } from './CascadeScreen';
import { num } from './cascade';
import {
  C_ENTITY_GUIDE_HOTELS,
  C_GUIDE_HOTELS_CONFIG,
  C_GUIDES,
  C_PERIODS,
  isoDate,
  periodBody,
  periodError,
  type PeriodInput,
} from './guideHotels';
import { DateInput } from '../../components/DateInput';

const C_EMPTY: PeriodInput = { dateFrom: '', dateTo: '', notes: '' };

/** Dönem düzenleyicisi: seçili dönemle dolar; Add yeni dönem, Copy seçili dönemi otelleriyle kopyalar, Update değiştirir. */
function PeriodEditor({ ctx }: { ctx: PaneExtraContext }) {
  const { authorizedRequest } = useAuth();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const LGuide = num(ctx.selection[C_GUIDES], 'OwnerID');
  const LPeriodRow = ctx.selection[C_PERIODS];
  const LPeriod = num(LPeriodRow, 'GuideHotelID');
  const [input, setInput] = useState<PeriodInput>(C_EMPTY);
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    setInput(
      LPeriodRow
        ? { dateFrom: isoDate(LPeriodRow.DateFrom), dateTo: isoDate(LPeriodRow.DateTo), notes: String(LPeriodRow.Notes ?? '') }
        : C_EMPTY,
    );
    // Yalnızca seçili dönem değişince doldurulur.
  }, [LPeriod]);

  async function save(ASourceId: number, AUpdate: boolean) {
    const LError = periodError(input);
    if (LError) {
      ctx.setError(LError);
      return;
    }
    setSaving(true);
    ctx.setError('');
    ctx.setStatus('');
    try {
      const LId = await api.save(C_ENTITY_GUIDE_HOTELS, AUpdate ? LPeriod : 0, periodBody(LGuide, input, ASourceId, AUpdate));
      log.info('guide period saved', { guide: LGuide, period: AUpdate ? LPeriod : LId, copy: ASourceId });
      await ctx.reload(AUpdate ? LPeriod : LId);
      ctx.setStatus(AUpdate ? 'Period updated.' : 'Period added.');
    } catch (E) {
      ctx.setError(E instanceof ApiError ? E.message : 'The period could not be saved.');
    } finally {
      setSaving(false);
    }
  }

  const LBusy = ctx.busy || saving;
  const LUpdated = LPeriodRow
    ? [LPeriodRow.UpdatedName, LPeriodRow.UpdatedTerminal, LPeriodRow.UpdatedAt].filter((V) => V).map(String).join(' · ')
    : '';
  return (
    <div className="period-editor">
      <label className="inline-field">
        <span>Begin</span>
        <DateInput value={input.dateFrom} onChange={(V) => setInput({ ...input, dateFrom: V })} disabled={LGuide === 0} />
      </label>
      <label className="inline-field">
        <span>End</span>
        <DateInput value={input.dateTo} onChange={(V) => setInput({ ...input, dateTo: V })} disabled={LGuide === 0} />
      </label>
      <label className="inline-field period-notes">
        <span>Notes</span>
        <input type="text" value={input.notes} onChange={(E) => setInput({ ...input, notes: E.target.value })} disabled={LGuide === 0} />
      </label>
      <div className="period-actions">
        <button type="button" className="btn btn-accent" onClick={() => void save(0, false)} disabled={LBusy || LGuide === 0 || !ctx.canCreate}>
          Add
        </button>
        <button type="button" className="btn" onClick={() => void save(LPeriod, false)} disabled={LBusy || LPeriod === 0 || !ctx.canCreate} title="New period with the hotels of the selected period">
          Copy
        </button>
        <button type="button" className="btn" onClick={() => void save(0, true)} disabled={LBusy || LPeriod === 0 || !ctx.canUpdate}>
          Update
        </button>
        {LUpdated && <span className="muted nowrap">{LUpdated}</span>}
      </div>
    </div>
  );
}

/** guidehotels: Rehber Otelleri (10207). */
export function GuideHotelsScreen({ formId, listLanguage }: CustomScreenProps) {
  const extras = useMemo(() => ({ [C_PERIODS]: (ctx: PaneExtraContext) => <PeriodEditor ctx={ctx} /> }), []);
  return <CascadeScreen config={C_GUIDE_HOTELS_CONFIG} formId={formId} listLanguage={listLanguage} extras={extras} />;
}
