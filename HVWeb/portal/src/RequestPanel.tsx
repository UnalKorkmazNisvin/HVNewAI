import { useEffect, useState } from 'react';
import { Glyph } from '../../src/components/Glyph';
import { useTexts } from './LanguageContext';
import { errorText } from './texts';
import {
  C_MAX_CONFIRMATION_NO,
  C_MAX_REASON,
  C_STATUS_CONFIRMED,
  C_TYPE_CANCEL,
  confirmAnswer,
  dateText,
  paxText,
  rejectAnswer,
  statusText,
  timeText,
  typeText,
  type PortalAnswer,
  type PortalRequestDetail,
} from './requests';

interface RequestPanelProps {
  confirmationID: number;
  /** Portal kullanıma açılmadıysa yalnızca okunur. */
  canAnswer: boolean;
  load(AConfirmationID: number, ASignal: AbortSignal): Promise<PortalRequestDetail>;
  /** Cevap yazılamazsa hata metnini döndürür; yazılırsa panel çağıran tarafından kapatılır. */
  onAnswer(AAnswer: PortalAnswer): Promise<string | null>;
  onClose(): void;
}

/** İsteğin ayrıntısı ve cevabı: sağdan açılan panel (HVWeb kayıt paneliyle aynı görünüm). */
export function RequestPanel({ confirmationID, canAnswer, load, onAnswer, onClose }: RequestPanelProps) {
  const { T } = useTexts();
  const [detail, setDetail] = useState<PortalRequestDetail | null>(null);
  const [loadError, setLoadError] = useState<unknown>(null);
  const [error, setError] = useState<string | null>(null);
  const [number, setNumber] = useState('');
  const [reason, setReason] = useState('');
  const [rejecting, setRejecting] = useState(false);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    const LAbort = new AbortController();
    setLoadError(null);
    load(confirmationID, LAbort.signal)
      .then((ADetail) => {
        setDetail(ADetail);
        setNumber(ADetail.confirmationNo);
      })
      .catch((E: unknown) => {
        if (!LAbort.signal.aborted) setLoadError(E);
      });
    return () => LAbort.abort();
  }, [confirmationID, load]);

  useEffect(() => {
    const LKey = (E: KeyboardEvent) => {
      if (E.key === 'Escape' && !busy) onClose();
    };
    window.addEventListener('keydown', LKey);
    return () => window.removeEventListener('keydown', LKey);
  }, [onClose, busy]);

  async function send(AAnswer: PortalAnswer) {
    if (busy) return;
    setBusy(true);
    setError(null);
    const LError = await onAnswer(AAnswer);
    // Başarıda panel kapanmıştır.
    if (LError !== null) {
      setError(LError);
      setBusy(false);
    }
  }

  const isConfirmed = detail?.status === C_STATUS_CONFIRMED;
  const guestTypes = [T.adult, T.child, T.infant];

  return (
    <div className="panel-layer" role="dialog" aria-modal="true" aria-label={detail?.voucher || T.title}>
      <button type="button" className="panel-scrim" aria-label={T.close} disabled={busy} onClick={onClose} />
      <section className="record-panel">
        <header className="panel-head">
          <div>
            <div className="small muted">{detail ? typeText(detail.requestType, T) : ' '}</div>
            <h2 className="panel-title">{detail?.voucher || T.loading}</h2>
          </div>
          <button type="button" className="icon-btn" aria-label={T.close} title={T.close} disabled={busy} onClick={onClose} autoFocus>
            <Glyph glyph="dismiss" />
          </button>
        </header>

        <div className="panel-body">
          {loadError !== null && (
            <div className="alert alert-critical" role="alert">
              {errorText(loadError, T, 'load')}
            </div>
          )}
          {detail && (
            <>
              <dl className="props">
                <dt>{T.hotel}</dt>
                <dd>{detail.hotelName}</dd>
                <dt>{T.operator}</dt>
                <dd>{[detail.operatorCode, detail.countryCode].filter(Boolean).join(' / ') || '-'}</dd>
                <dt>{T.room}</dt>
                <dd>{detail.roomName || '-'}</dd>
                <dt>{T.board}</dt>
                <dd>{detail.boardCode || '-'}</dd>
                <dt>{T.arrival}</dt>
                <dd>{dateText(detail.arrivalDate) || '-'}</dd>
                <dt>{T.departure}</dt>
                <dd>{dateText(detail.departureDate) || '-'}</dd>
                <dt>{T.nights}</dt>
                <dd>{detail.nights ?? '-'}</dd>
                <dt>{T.paxShort}</dt>
                <dd title={T.pax}>{paxText(detail) || '-'}</dd>
                {detail.isHoneymoon && (
                  <>
                    <dt>{T.honeymoon}</dt>
                    <dd>{T.yes}</dd>
                  </>
                )}
                {detail.isDirectPayment && (
                  <>
                    <dt>{T.directPayment}</dt>
                    <dd>{T.yes}</dd>
                  </>
                )}
                <dt>{T.status}</dt>
                <dd>{statusText(detail.status, T)}</dd>
                <dt>{T.sentAt}</dt>
                <dd>{timeText(detail.sentAt) || '-'}</dd>
                {detail.answeredAt ? (
                  <>
                    <dt>{T.answeredAt}</dt>
                    <dd>{timeText(detail.answeredAt)}</dd>
                  </>
                ) : (
                  <>
                    <dt>{T.dueAt}</dt>
                    <dd>
                      {timeText(detail.dueAt) || '-'} {detail.isOverdue && <span className="badge badge-caution">{T.overdue}</span>}
                    </dd>
                  </>
                )}
                {detail.reason && (
                  <>
                    <dt>{T.reason}</dt>
                    <dd>{detail.reason}</dd>
                  </>
                )}
              </dl>

              {detail.guests.length > 0 && (
                <section>
                  <h3 className="portal-section">{T.guests}</h3>
                  <ul className="portal-lines">
                    {detail.guests.map((G, LIndex) => (
                      <li key={LIndex}>
                        <span>
                          {G.lastName} {G.firstName}
                        </span>
                        <span className="muted">
                          {guestTypes[G.guestType - 1]}
                          {G.age !== null && `, ${T.age}: ${G.age}`}
                        </span>
                      </li>
                    ))}
                  </ul>
                </section>
              )}
              {detail.flights.length > 0 && (
                <section>
                  <h3 className="portal-section">{T.flights}</h3>
                  <ul className="portal-lines">
                    {detail.flights.map((F, LIndex) => (
                      <li key={LIndex}>
                        <span>
                          {F.direction === 1 ? T.flightArrival : T.flightDeparture}: {F.flightCode} {F.portFrom}-{F.portTo}
                        </span>
                        <span className="muted">
                          {dateText(F.flightDate)} {F.direction === 1 ? F.landing : F.takeOff}
                        </span>
                      </li>
                    ))}
                  </ul>
                </section>
              )}

              {canAnswer && (rejecting ? (
                <label className="field">
                  <span>{T.reasonRequired}</span>
                  <textarea rows={3} maxLength={C_MAX_REASON} value={reason} autoFocus onChange={(E) => setReason(E.target.value)} />
                </label>
              ) : (
                <label className="field">
                  <span>{T.confirmationNo}</span>
                  <input
                    maxLength={C_MAX_CONFIRMATION_NO}
                    placeholder={T.confirmationNoHint}
                    value={number}
                    onChange={(E) => setNumber(E.target.value)}
                  />
                </label>
              ))}
            </>
          )}
        </div>

        {error !== null && (
          <div className="alert alert-critical panel-alert" role="alert">
            {error}
          </div>
        )}
        {detail && canAnswer && (
          <footer className="panel-foot">
            {rejecting ? (
              <>
                <button
                  type="button"
                  className="btn btn-critical"
                  disabled={busy || !reason.trim()}
                  onClick={() => send(rejectAnswer(detail, reason))}
                >
                  {busy ? T.saving : T.sendRejection}
                </button>
                <button type="button" className="btn" disabled={busy} onClick={() => setRejecting(false)}>
                  {T.cancel}
                </button>
              </>
            ) : (
              <>
                <button
                  type="button"
                  className="btn btn-accent"
                  disabled={busy || (isConfirmed && number.trim() === detail.confirmationNo)}
                  onClick={() => send(confirmAnswer(detail, number))}
                >
                  {busy ? T.saving : isConfirmed ? T.saveNumber : detail.requestType === C_TYPE_CANCEL ? T.confirmCancellation : T.confirm}
                </button>
                {!isConfirmed && (
                  <button type="button" className="btn" disabled={busy} onClick={() => setRejecting(true)}>
                    {T.reject}
                  </button>
                )}
              </>
            )}
          </footer>
        )}
      </section>
    </div>
  );
}
