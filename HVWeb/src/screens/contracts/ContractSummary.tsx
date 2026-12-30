import { useEffect, useMemo, useState } from 'react';
import { ApiError } from '../../api/http';
import { entitiesApi } from '../../api/entities';
import { useAuth } from '../../auth/AuthContext';
import {
  axisLimit,
  C_AXIS_PARTS,
  C_ENTITY_SUMMARY,
  C_TILES,
  dateText,
  dayText,
  parseSummary,
  periodText,
  type ContractSummary as Summary,
  type SummaryPeriod,
  type SummaryValue,
} from './summary';

const C_SHARE_COLUMNS = [['ContractStatus', 'ActionStatus'], ['HotelStatus'], ['ActionCategory']];
const C_AXIS = Array.from({ length: C_AXIS_PARTS + 1 }, (_, I) => C_AXIS_PARTS - I);

/**
 * Kontratlar > Otel dashboard'unda kartların altındaki özet (masaüstü TContractSummaryView): girilen ve değiştirilen
 * kontrat ve aksiyonlar (bugün, bu hafta, geçen hafta; günlük / haftalık grafik) ve durumlara göre sayılar.
 */
export function ContractSummary({ listLanguage }: { listLanguage: string }) {
  const { authorizedRequest } = useAuth();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [summary, setSummary] = useState<Summary | null>(null);
  const [weekly, setWeekly] = useState(false);
  const [error, setError] = useState('');

  useEffect(() => {
    const LAbort = new AbortController();
    api
      .list(C_ENTITY_SUMMARY, { Language: listLanguage }, LAbort.signal)
      .then((R) => {
        if (LAbort.signal.aborted) return;
        setSummary(parseSummary(R.items));
        setError('');
      })
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(E instanceof ApiError ? E.message : 'The summary could not be loaded.');
      });
    return () => LAbort.abort();
  }, [api, listLanguage]);

  if (!summary) return <p className="muted">{error || 'Loading…'}</p>;

  const textOf = (ACode: string) => summary.texts.get(ACode) ?? ACode;
  const numberOf = (AValue: number) => AValue.toLocaleString(listLanguage.toLowerCase());
  const totalOf = (ACode: string, AValue: SummaryValue) => numberOf(summary.totals.get(ACode)?.[AValue] ?? 0);
  const LChart = { periods: weekly ? summary.weeks : summary.days, weekly, textOf, numberOf };

  return (
    <section className="summary">
      <h2 className="card-section-title">{textOf('Summary')}</h2>
      {summary.imported && <p className="muted small">{textOf('Imported')} {dateText(summary.imported)}</p>}
      <div className="summary-tiles">
        {C_TILES.map((T) => (
          <div key={T} className="summary-panel summary-tile">
            <span className="muted">{textOf(T)}</span>
            <span><strong>{totalOf('Today', T)}</strong> <span className="muted small">{textOf('Today')}</span></span>
            <span className="small">
              {textOf('ThisWeek')}: {totalOf('ThisWeek', T)} <span aria-hidden="true">·</span> {textOf('LastWeek')}: {totalOf('LastWeek', T)}
            </span>
          </div>
        ))}
      </div>
      <div className="segment">
        <button type="button" aria-pressed={!weekly} onClick={() => setWeekly(false)}>{textOf('Daily')}</button>
        <button type="button" aria-pressed={weekly} onClick={() => setWeekly(true)}>{textOf('Weekly')}</button>
      </div>
      <div className="summary-charts">
        <MovesChart title={textOf('Contracts')} entered="ContractNew" changed="ContractChanged" {...LChart} />
        <MovesChart title={textOf('Actions')} entered="ActionNew" changed="ActionChanged" {...LChart} />
      </div>
      <div className="summary-shares">
        {C_SHARE_COLUMNS.map((AKinds) => (
          <div key={AKinds[0]} className="summary-share-column">
            {AKinds.map((K) => (
              <Shares key={K} title={textOf(K)} rows={summary.shares.get(K) ?? []} numberOf={numberOf} />
            ))}
          </div>
        ))}
      </div>
    </section>
  );
}

interface MovesChartProps {
  title: string;
  entered: SummaryValue;
  changed: SummaryValue;
  periods: SummaryPeriod[];
  weekly: boolean;
  textOf: (ACode: string) => string;
  numberOf: (AValue: number) => string;
}

/** Dönemlerin girilen ve değiştirilen sayıları yan yana sütunlar; iki seri tek eksendedir. */
function MovesChart({ title, entered, changed, periods, weekly, textOf, numberOf }: MovesChartProps) {
  const LLimit = axisLimit(Math.max(0, ...periods.flatMap((P) => [P[entered], P[changed]])));
  const heightOf = (AValue: number) => `${(AValue / LLimit) * 100}%`;
  return (
    <figure className="summary-panel summary-chart">
      <figcaption>
        <strong>{title}</strong>
        <span className="summary-legend small muted">
          <span><i className="summary-key summary-entered" />{textOf('Entered')}</span>
          <span><i className="summary-key summary-changed" />{textOf('Changed')}</span>
        </span>
      </figcaption>
      <div className="summary-plot">
        <div className="summary-axis small muted" aria-hidden="true">
          {C_AXIS.map((I) => <span key={I}>{numberOf((LLimit / C_AXIS_PARTS) * I)}</span>)}
        </div>
        <div className="summary-slots">
          {periods.map((P) => (
            <div
              key={P.date}
              className="summary-slot"
              role="img"
              aria-label={`${periodText(P.date, weekly)}: ${textOf('Entered')} ${P[entered]}, ${textOf('Changed')} ${P[changed]}`}
            >
              <div className="summary-bars">
                {P[entered] > 0 && <i className="summary-entered" style={{ height: heightOf(P[entered]) }} />}
                {P[changed] > 0 && <i className="summary-changed" style={{ height: heightOf(P[changed]) }} />}
              </div>
              <span className="summary-date small muted">{dayText(P.date)}</span>
              <div className="summary-tip small">
                <strong>{periodText(P.date, weekly)}</strong>
                <span><i className="summary-key summary-entered" />{textOf('Entered')}<b>{numberOf(P[entered])}</b></span>
                <span><i className="summary-key summary-changed" />{textOf('Changed')}<b>{numberOf(P[changed])}</b></span>
              </div>
            </div>
          ))}
        </div>
      </div>
    </figure>
  );
}

/** Dağılım: ad, en büyüğe oranlı çubuk ve sayı. */
function Shares({ title, rows, numberOf }: { title: string; rows: { name: string; count: number }[]; numberOf: (AValue: number) => string }) {
  const LMax = Math.max(1, ...rows.map((R) => R.count));
  return (
    <div className="summary-panel">
      <strong>{title}</strong>
      <dl className="summary-share">
        {rows.map((R) => (
          <div key={R.name}>
            <dt title={R.name}>{R.name}</dt>
            <dd>
              <span className="summary-track">{R.count > 0 && <i className="summary-entered" style={{ width: `${(R.count / LMax) * 100}%` }} />}</span>
              <span>{numberOf(R.count)}</span>
            </dd>
          </div>
        ))}
      </dl>
    </div>
  );
}
