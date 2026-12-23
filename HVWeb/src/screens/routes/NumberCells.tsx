import { useEffect, useRef, useState, type KeyboardEvent } from 'react';
import type { EntityRow } from '../../api/entities';
import { cellText, displayText, parseCell, type PaneColumn } from './cascade';

/** Kaydedilen hücre: true kaydedildi; false ise yazılan değer kutuda kalır. */
export type SaveCell = (AField: string, AValue: number | string, AShown: string) => Promise<boolean>;

interface NumberCellsProps {
  row: EntityRow;
  columns: PaneColumn[];
  /** Sütun başlıklarının kullanıcı dilindeki karşılıkları (columns sırasıyla). */
  labels: string[];
  rowName: string;
  /** Seçili satır ve değiştirme yetkisi: hücreler giriş kutusudur. */
  editing: boolean;
  /** Satır bu sütuna tıklanarak ya da okla seçildiyse odaklanacak alan. */
  focusField: string;
  onSelect(AField: string): void;
  onSave: SaveCell;
  onError(AMessage: string): void;
  /** Yukarı / aşağı ok: komşu satırın aynı sütunu. */
  onMove(ADirection: number, AField: string): void;
}

/** Satırın sayı ve süre hücreleri: Enter, ok ya da kutudan çıkmak yalnızca o alanı kaydeder, Esc vazgeçer. */
export function NumberCells({ row, columns, labels, rowName, editing, focusField, onSelect, onSave, onError, onMove }: NumberCellsProps) {
  return columns.map((C, I) =>
    editing ? (
      <td key={C.field} className="num route-cell" data-label={labels[I]} onClick={(E) => E.stopPropagation()}>
        <NumberInput
          saved={cellText(row, C.field)}
          column={C}
          label={`${rowName}: ${labels[I]}`}
          focused={focusField === C.field}
          onSave={onSave}
          onError={onError}
          onMove={onMove}
        />
      </td>
    ) : (
      <td
        key={C.field}
        className={`num${Number(cellText(row, C.field)) === 0 ? ' route-zero' : ''}`}
        data-label={labels[I]}
        onClick={(E) => {
          E.stopPropagation();
          onSelect(C.field);
        }}
      >
        {displayText(row, C)}
      </td>
    ),
  );
}

interface NumberInputProps {
  saved: string;
  column: PaneColumn;
  label: string;
  focused: boolean;
  onSave: SaveCell;
  onError(AMessage: string): void;
  onMove(ADirection: number, AField: string): void;
}

function NumberInput({ saved, column, label, focused, onSave, onError, onMove }: NumberInputProps) {
  const [text, setText] = useState(saved);
  const [invalid, setInvalid] = useState(false);
  const input = useRef<HTMLInputElement>(null);
  // Kaydı süren metin: Enter'dan sonra kutudan çıkınca aynı değer ikinci kez gönderilmez.
  const sending = useRef<string | null>(null);

  useEffect(() => {
    sending.current = null;
    setText(saved);
  }, [saved]);
  useEffect(() => {
    if (focused) input.current?.focus();
  }, [focused]);

  /** false: değer geçersiz, satırdan çıkılmaz. */
  function commit(): boolean {
    const LText = text.trim();
    if (LText === saved || LText === sending.current) {
      setInvalid(false);
      return true;
    }
    const LValue = parseCell(column.kind, LText);
    if (!LValue.ok) {
      setInvalid(true);
      onError(`${label}. ${LValue.message}`);
      return false;
    }
    setInvalid(false);
    setText(LValue.shown);
    if (LValue.shown === saved) return true;
    sending.current = LValue.shown;
    void onSave(column.field, LValue.value, LValue.shown).then((ASaved) => {
      if (ASaved) return;
      sending.current = null;
      setInvalid(true);
    });
    return true;
  }

  function keyDown(AEvent: KeyboardEvent<HTMLInputElement>) {
    if (AEvent.key === 'Enter') {
      AEvent.preventDefault();
      commit();
    } else if (AEvent.key === 'Escape') {
      setText(saved);
      setInvalid(false);
      onError('');
    } else if (AEvent.key === 'ArrowUp' || AEvent.key === 'ArrowDown') {
      AEvent.preventDefault();
      if (commit()) onMove(AEvent.key === 'ArrowUp' ? -1 : 1, column.field);
    }
  }

  return (
    <input
      ref={input}
      className="route-input"
      value={text}
      aria-label={label}
      aria-invalid={invalid || undefined}
      inputMode={column.kind === 'integer' ? 'numeric' : undefined}
      onChange={(E) => setText(E.target.value)}
      onFocus={(E) => E.target.select()}
      onBlur={commit}
      onKeyDown={keyDown}
    />
  );
}
