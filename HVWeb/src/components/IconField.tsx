import { useEffect, useMemo, useRef, useState } from 'react';
import { C_GLYPH_CLOSE } from '../lib/catalog';
import { C_NO_ICON, filterIcons, iconTitle, iconUrl, loadIconNames } from '../lib/iconLibrary';
import { Glyph } from './NavPane';

interface IconFieldProps {
  id: string;
  /** IconID metin olarak (form değeri); boş ya da "0" ikon yok. */
  value: string;
  disabled: boolean;
  onChange: (AValue: string) => void;
}

/**
 * Kaydın ikonu (masaüstü TfrmBaseEdit lkpIconID): seçili ikon ve adı gösterilir; "Choose" ikon arama penceresini
 * açar, "Remove" ikonu kaldırır (0).
 */
export function IconField({ id, value, disabled, onChange }: IconFieldProps) {
  const [names, setNames] = useState<string[]>([]);
  const [picking, setPicking] = useState(false);
  const LIconID = Number.parseInt(value || '0', 10) || C_NO_ICON;

  useEffect(() => {
    let LActive = true;
    loadIconNames().then((ANames) => LActive && setNames(ANames));
    return () => {
      LActive = false;
    };
  }, []);

  const LKnown = LIconID > C_NO_ICON && LIconID < names.length;
  const LText = LIconID === C_NO_ICON ? 'No icon' : LKnown ? iconTitle(names[LIconID]) : `#${LIconID}`;

  return (
    <div className="icon-field">
      <span className="icon-preview" aria-hidden>
        {LIconID > C_NO_ICON && <img src={iconUrl(LIconID)} alt="" />}
      </span>
      <span id={id} className={`icon-name${LIconID === C_NO_ICON ? ' muted' : ''}`} title={LIconID > C_NO_ICON ? `${LIconID} - ${LText}` : undefined}>
        {LText}
        {LIconID > C_NO_ICON && <span className="muted small"> ({LIconID})</span>}
      </span>
      <span className="spacer" />
      <button type="button" className="btn" disabled={disabled} onClick={() => setPicking(true)}>
        Choose…
      </button>
      {LIconID > C_NO_ICON && (
        <button type="button" className="btn btn-subtle" disabled={disabled} onClick={() => onChange(String(C_NO_ICON))}>
          Remove
        </button>
      )}
      {picking && (
        <IconPicker
          names={names}
          selected={LIconID}
          onPick={(AIconID) => {
            onChange(String(AIconID));
            setPicking(false);
          }}
          onClose={() => setPicking(false)}
        />
      )}
    </div>
  );
}

interface IconPickerProps {
  names: string[];
  selected: number;
  onPick: (AIconID: number) => void;
  onClose: () => void;
}

/** İkon arama penceresi (masaüstü TfrmIconPicker): ada ya da numaraya göre süzülen ikon ızgarası, tıklayınca seçilir. */
function IconPicker({ names, selected, onPick, onClose }: IconPickerProps) {
  const [search, setSearch] = useState('');
  const selectedRef = useRef<HTMLButtonElement | null>(null);
  const visible = useMemo(() => filterIcons(names, search), [names, search]);

  // Escape yalnızca bu pencereyi kapatır; kayıt paneline ulaşmaz.
  useEffect(() => {
    const LKey = (E: KeyboardEvent) => {
      if (E.key !== 'Escape') return;
      E.stopImmediatePropagation();
      onClose();
    };
    window.addEventListener('keydown', LKey, true);
    return () => window.removeEventListener('keydown', LKey, true);
  }, [onClose]);

  // Açılışta seçili ikon görünür alana getirilir.
  useEffect(() => {
    selectedRef.current?.scrollIntoView({ block: 'center' });
  }, []);

  return (
    <div className="icon-picker-layer" role="dialog" aria-modal="true" aria-label="Icons">
      <button type="button" className="panel-scrim" aria-label="Close" onClick={onClose} />
      <div className="icon-picker">
        <header className="panel-head">
          <div>
            <div className="small muted">
              {visible.length} of {Math.max(names.length - 1, 0)} icon(s)
            </div>
            <h2 className="panel-title">Icons</h2>
          </div>
          <button type="button" className="icon-btn" onClick={onClose} aria-label="Close" title="Close (Esc)">
            <Glyph glyph={C_GLYPH_CLOSE} />
          </button>
        </header>
        <div className="icon-picker-search">
          <input
            className="search"
            type="search"
            placeholder="Search by name or number…"
            aria-label="Search icons"
            value={search}
            autoFocus
            onChange={(E) => setSearch(E.target.value)}
            onKeyDown={(E) => {
              if (E.key === 'Enter' && visible.length > 0) {
                E.preventDefault();
                onPick(visible[0]);
              }
            }}
          />
        </div>
        <div className="icon-grid">
          {names.length === 0 && <p className="muted">Icons could not be loaded.</p>}
          {visible.map((LIconID) => (
            <button
              key={LIconID}
              ref={LIconID === selected ? selectedRef : undefined}
              type="button"
              className={`icon-cell${LIconID === selected ? ' selected' : ''}`}
              title={`${LIconID} - ${iconTitle(names[LIconID])}`}
              onClick={() => onPick(LIconID)}
            >
              <img src={iconUrl(LIconID)} alt="" loading="lazy" width={32} height={32} />
              <span className="icon-cell-name">{iconTitle(names[LIconID])}</span>
              <span className="muted small">{LIconID}</span>
            </button>
          ))}
          {names.length > 0 && visible.length === 0 && <p className="muted">No icons match.</p>}
        </div>
      </div>
    </div>
  );
}
