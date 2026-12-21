import { C_ADDRESS_FIELDS, type ContactRow, type ContactState } from '../lib/contactDetails';

interface ContactDetailsProps {
  state: ContactState;
  disabled: boolean;
  onChange: (AState: ContactState) => void;
}

type RowKey = 'name' | 'email' | 'phone' | 'other';
const C_ROW_COLUMNS: Array<{ key: RowKey; title: string }> = [
  { key: 'name', title: 'Name' },
  { key: 'email', title: 'E-Mail' },
  { key: 'phone', title: 'Phone' },
  { key: 'other', title: 'Gsm' },
];

/** İletişim detayları sekmesi (masaüstü TfrmContactDetails): adres alanları ve ünvan başına kişi tablosu. */
export function ContactDetails({ state, disabled, onChange }: ContactDetailsProps) {
  function setAddress(AId: string, AText: string) {
    onChange({ ...state, address: { ...state.address, [AId]: AText } });
  }

  function setRow(AIndex: number, AKey: RowKey, AText: string) {
    onChange({ ...state, rows: state.rows.map((R, I): ContactRow => (I === AIndex ? { ...R, [AKey]: AText } : R)) });
  }

  return (
    <div className="contact-details">
      <div className="contact-address">
        {C_ADDRESS_FIELDS.map((F) => (
          <div key={F.id} className="field">
            <label htmlFor={`contact-${F.id}`}>{F.label}</label>
            <input id={`contact-${F.id}`} type="text" value={state.address[F.id] ?? ''} disabled={disabled} onChange={(E) => setAddress(F.id, E.target.value)} />
          </div>
        ))}
      </div>
      <div className="table-wrap contact-table">
        <table className="grid">
          <thead>
            <tr>
              <th>Title</th>
              {C_ROW_COLUMNS.map((C) => (
                <th key={C.key}>{C.title}</th>
              ))}
            </tr>
          </thead>
          <tbody>
            {state.rows.map((R, I) => (
              <tr key={R.titleId}>
                <td className="nowrap">{R.title}</td>
                {C_ROW_COLUMNS.map((C) => (
                  <td key={C.key}>
                    <input className="cell-input" type="text" aria-label={`${R.title} ${C.title}`} value={R[C.key]} disabled={disabled} onChange={(E) => setRow(I, C.key, E.target.value)} />
                  </td>
                ))}
              </tr>
            ))}
            {state.rows.length === 0 && (
              <tr>
                <td colSpan={C_ROW_COLUMNS.length + 1} className="muted">No contact titles are defined.</td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
