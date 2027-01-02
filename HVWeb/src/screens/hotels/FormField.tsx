import { useId, type ReactNode } from 'react';
import { DateInput } from '../../components/DateInput';

interface FormFieldProps {
  label: string;
  value: string;
  disabled: boolean;
  onChange: (AValue: string) => void;
  type?: 'text' | 'time' | 'date';
  numeric?: boolean;
  invalid?: boolean;
  maxLength?: number;
  className?: string;
  /** Verilirse seçim listesi olur (option / optgroup). */
  children?: ReactNode;
}

/** Factsheet formlarındaki tek alan: başlık + metin kutusu ya da seçim listesi. */
export function FormField({ label, value, disabled, onChange, type = 'text', numeric = false, invalid = false, maxLength, className = '', children }: FormFieldProps) {
  const id = useId();
  return (
    <div className={`field ${className}`.trim()}>
      <label htmlFor={id}>{label}</label>
      {children ? (
        <select id={id} value={value} disabled={disabled} onChange={(E) => onChange(E.target.value)}>
          {children}
        </select>
      ) : type === 'date' ? (
        <DateInput id={id} value={value} aria-invalid={invalid} disabled={disabled} onChange={onChange} />
      ) : (
        <input id={id} type={type} inputMode={numeric ? 'decimal' : undefined} value={value} maxLength={maxLength} aria-invalid={invalid} disabled={disabled} onChange={(E) => onChange(E.target.value)} />
      )}
    </div>
  );
}
