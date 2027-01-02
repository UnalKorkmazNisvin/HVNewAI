import { describe, expect, it } from 'vitest';
import type { EntityRow } from '../../api/entities';
import { showDate } from '../../lib/dateText';
import { buildPrint } from './reportPrint';

const C_LAYOUT = JSON.stringify({
  Size: 7, Box: 0, Titles: [13, 9.5], Columns: [[40, 'L', 1, 0, 0], [20, 'C', 0, 1, 1], [20, 'R', 0, 0, 0]],
  Spans: { Total: [2, 1], Foot: [2, 1] },
  Styles: {
    Flight: { Height: 12.5, Lines: 'TS', Bold: [0, 1], Repeat: 1 },
    Head: { Height: 11.8, Lines: 'TB', Bold: [1], Plain: 1, Repeat: 1 },
    Row: { Height: 9.8 },
    Total: { Height: 15.4, Lines: 'G', Align: ['C'], Size: [9] },
    Foot: { Height: 46, Wrap: 1, Images: ['Stamp1', 'Stamp2'] },
  },
  Head: ['Name', 'Date', 'T'], Logo: 'STC',
});
const line = (AKind: string, ...ACells: unknown[]): EntityRow => ({ Kind: AKind, Cells: JSON.stringify(ACells) });
const C_START: EntityRow[] = [{ Kind: 'Layout', Cells: C_LAYOUT }, line('Page', 'Plan', '2026-09-01 - Salı')];

function build(...ALines: EntityRow[]): Document {
  const LDocument = document.implementation.createHTMLDocument('');
  buildPrint(LDocument, [...C_START, ...ALines], 'A "B"', '01.09.2026');
  return LDocument;
}

describe('report print', () => {
  it('repeats the titles, the flights and the column names on every sheet', () => {
    const LDocument = build(line('Flight', '1', 'XQ1', ''), line('Row', 'Lara', '2026-09-01', 2), line('Break'), line('Row', 'Side', '', 1));
    const LHeading = [...LDocument.querySelectorAll('thead tr')].map((R) => R.textContent);
    expect(LHeading).toEqual(['Plan', `${showDate('2026-09-01')} - Salı`, '1XQ1', 'NameDateT']);
    expect([...LDocument.querySelectorAll('tbody')].map((B) => B.className)).toEqual(['', 'break']);
    expect(LDocument.querySelector('tbody td:nth-child(2)')?.textContent).toBe(showDate('2026-09-01'));
  });

  it('starts a table for each page', () => {
    expect(build(line('Row', 'a'), line('Page', 'Other'), line('Row', 'b')).querySelectorAll('table')).toHaveLength(2);
  });

  it('draws the style of the row kind, and the column where the style is silent', () => {
    const LDocument = build(line('Row', 'Lara', '', 2), line('Total', 'Sum', 5));
    const [LName, LDate] = LDocument.querySelectorAll<HTMLElement>('tr.Row td');
    const LTotal = LDocument.querySelector<HTMLTableCellElement>('tr.Total td');
    expect(LName.style.fontWeight).toBe('700');
    expect(LDate.style.borderLeft).not.toBe('');
    expect(LName.style.borderTop).toBe('');
    expect([LTotal?.colSpan, LTotal?.style.textAlign, LTotal?.style.fontSize]).toEqual([2, 'center', '9pt']);
    expect(LTotal?.style.borderTop).not.toBe('');
  });

  it('puts the images in the last cell and writes the text of a note as text', () => {
    const LFoot = build(line('Foot', '<b>x</b>', '')).querySelector('tr.Foot');
    expect(LFoot?.querySelectorAll('img')).toHaveLength(2);
    expect(LFoot?.firstElementChild?.textContent).toBe('<b>x</b>');
  });

  it('refuses a row kind that the layout does not know', () => {
    expect(() => build(line('Other', 'x'))).toThrow();
  });
});
