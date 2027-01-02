import { useRef, useState, type KeyboardEvent } from 'react';
import { C_DATE_HINT, parseDate, parseTime, showDate } from '../lib/dateText';
import { Glyph } from './Glyph';

interface DateInputProps {
  /** yyyy-mm-dd; boş = ''. */
  value: string;
  onChange: (AValue: string) => void;
  id?: string;
  disabled?: boolean;
  required?: boolean;
  autoFocus?: boolean;
  className?: string;
  'aria-label'?: string;
  'aria-invalid'?: boolean;
}

const C_ARROW_DOWN = 'ArrowDown';
const C_ENTER = 'Enter';

/**
 * Tarih kutusu: gg.aa.yyyy yazılır ya da takvimden seçilir (düğme veya Alt + aşağı ok). type="date" doğrudan
 * kullanılmaz, çünkü onun biçimi tarayıcının diline göre değişir; burada yalnızca takvimi açar. Yarım kalan metin
 * değeri değiştirmez, kutudan çıkınca eski tarih geri gelir.
 */
export function DateInput({ value, onChange, disabled = false, className = '', ...AProps }: DateInputProps) {
  // Yazılmakta olan metin; null iken kutu değeri gösterir.
  const [draft, setDraft] = useState<string | null>(null);
  const picker = useRef<HTMLInputElement>(null);

  const type = (AText: string) => {
    setDraft(AText);
    const LValue = AText.trim() === '' ? '' : parseDate(AText);
    if (LValue !== null && LValue !== value) onChange(LValue);
  };

  const open = () => {
    const LInput = picker.current;
    if (!LInput || disabled) return;
    setDraft(null);
    // Eski tarayıcıda showPicker yoktur: tıklama takvimi açar.
    if (typeof LInput.showPicker === 'function') LInput.showPicker();
    else LInput.click();
  };

  const keyDown = (E: KeyboardEvent<HTMLInputElement>) => {
    if (E.altKey && E.key === C_ARROW_DOWN) {
      E.preventDefault();
      open();
    }
    // Yarım tarihle Enter formu eski değerle göndermesin.
    if (E.key === C_ENTER && draft !== null && draft.trim() !== '' && parseDate(draft) === null) E.preventDefault();
  };

  return (
    <span className="date-input">
      <input
        {...AProps}
        type="text"
        inputMode="text"
        autoComplete="off"
        className={className || undefined}
        placeholder={C_DATE_HINT}
        translate="no"
        maxLength={C_DATE_HINT.length}
        value={draft ?? showDate(value)}
        disabled={disabled}
        onChange={(E) => type(E.target.value)}
        onBlur={() => setDraft(null)}
        onKeyDown={keyDown}
      />
      <button type="button" className="date-input-button" tabIndex={-1} aria-hidden disabled={disabled} onClick={open}>
        <Glyph glyph="calendarLtr" />
      </button>
      <input ref={picker} type="date" className="date-input-picker" tabIndex={-1} aria-hidden value={value} disabled={disabled}
        onChange={(E) => onChange(E.target.value)} />
    </span>
  );
}

/** Tarih ve saat: değer 'yyyy-mm-ddThh:nn', boş = ''. Tarih boşalınca değer boşalır; saat yazılmadıysa 00:00'dır. */
export function DateTimeInput({ value, onChange, ...AProps }: DateInputProps) {
  const [draft, setDraft] = useState<string | null>(null);
  const LDate = value.slice(0, 10);
  const LTime = value.slice(11, 16);
  return (
    <span className="date-time-input">
      <DateInput {...AProps} value={LDate} onChange={(V) => onChange(V === '' ? '' : `${V}T${LTime || '00:00'}`)} />
      <input
        type="text"
        placeholder="HH:MM"
        aria-label="Time"
        maxLength={5}
        value={draft ?? LTime}
        disabled={AProps.disabled || LDate === ''}
        onChange={(E) => {
          setDraft(E.target.value);
          const LValue = parseTime(E.target.value);
          if (LValue !== null) onChange(`${LDate}T${LValue}`);
        }}
        onBlur={() => setDraft(null)}
      />
    </span>
  );
}
