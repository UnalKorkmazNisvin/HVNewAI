import type { EntityRow } from '../../api/entities';
import { showDate } from '../../lib/dateText';
import { text } from './contracts';

/**
 * Basılan raporlar (Sql 161 GetTransferPrintRows): A4 dikey belge, tarayıcının yazdırma penceresiyle basılır ya da PDF
 * olarak kaydedilir. Yerleşimi, satır türlerinin görünüşünü (TransferReportPrints) ve satırları sunucu verir.
 * Masaüstündeki karşılığı uReportPrint.pas'tır.
 */
const C_LOGOS = import.meta.glob<string>('@brand/Reports/Logos/*.png', { eager: true, query: '?url', import: 'default' });
const C_LOGO_WIDTH = 0.19;
const C_TITLE_FACTOR = 1.45;
const C_LINE = '0.75pt solid #000';
const C_FONT = 'Calibri, Carlito, Arial, sans-serif';
const C_COPYRIGHT = 'Copyright © 2022, 2029 Nisvin Teknoloji A.Ş.  Antalya, Türkiye';
const C_ERROR_LAYOUT = 'The report layout could not be read.';
const C_ALIGNS: Record<string, string> = { L: 'left', C: 'center', R: 'right' };

export interface PrintColumn {
  width: number;
  /** L, C ya da R */
  align: string;
  isBold: boolean;
  /** İki yanında çizgi vardır. */
  hasLine: boolean;
  isDate: boolean;
}

/** Satır türünün görünüşü; alanların anlamı Sql 161 TransferReportPrints'tedir. */
export interface PrintStyle {
  Height: number;
  Lines?: string;
  Bold?: number[];
  Size?: number[];
  Align?: string[];
  Images?: string[];
  Plain?: number;
  Repeat?: number;
  Wrap?: number;
}

export interface PrintLayout {
  size: number;
  hasBox: boolean;
  titles: number[];
  columns: PrintColumn[];
  spans: Record<string, number[]>;
  styles: Record<string, PrintStyle>;
  head: string[];
  logo: string;
}

export interface PrintLine {
  kind: string;
  cells: string[];
}

export function parseLayout(AText: string): PrintLayout {
  const LLayout = JSON.parse(AText) as {
    Size: number; Box: number; Titles: number[]; Columns: [number, string, number, number, number][];
    Spans: Record<string, number[]>; Styles: Record<string, PrintStyle>; Head: string[]; Logo: string;
  };
  return {
    size: LLayout.Size,
    hasBox: LLayout.Box === 1,
    titles: LLayout.Titles,
    columns: LLayout.Columns.map(([LWidth, LAlign, LBold, LLine, LDate]) => ({
      width: LWidth,
      align: LAlign,
      isBold: LBold === 1,
      hasLine: LLine === 1,
      isDate: LDate === 1,
    })),
    spans: LLayout.Spans,
    styles: LLayout.Styles,
    head: LLayout.Head,
    logo: LLayout.Logo,
  };
}

/** İlk satır yerleşimdir, ötekiler yukarıdan aşağı yazılır. */
export function parsePrint(AItems: EntityRow[]): { layout: PrintLayout; lines: PrintLine[] } {
  const [LFirst, ...LRest] = AItems;
  if (text(LFirst?.Kind) !== 'Layout') throw new Error(C_ERROR_LAYOUT);
  return {
    layout: parseLayout(text(LFirst.Cells)),
    lines: LRest.map((R) => ({ kind: text(R.Kind), cells: (JSON.parse(text(R.Cells) || '[]') as unknown[]).map(text) })),
  };
}

/** "2026-09-01 - Salı", "2026-09-01 - 2026-09-07": günler ekrandaki biçimle yazılır. */
export const titleText = (AText: string) => AText.split(' - ').map(showDate).join(' - ');

/** CSS metni: tırnak, ters bölü ve satır sonu kaçırılır. */
export const cssText = (AText: string) => `"${AText.replace(/["\\\n\r\f]/g, (C) => `\\${C.charCodeAt(0).toString(16)} `)}"`;

/** Hücre sırasıyla verilen değerlerin sonuncusu sonraki hücrelerde de geçerlidir. */
const cellValue = <T>(AValues: T[] | undefined, ACell: number): T | undefined => AValues?.[Math.min(ACell, AValues.length - 1)];

const pageStyle = (ASize: number, AUser: string, ANow: string) => `
@page {
  size: A4 portrait;
  margin: 21mm 5mm 15mm 5mm;
  @top-right { content: ${cssText(ANow)} "\\a" counter(page) "/" counter(pages); white-space: pre; text-align: right; font: 11pt ${C_FONT}; }
  @bottom-left { content: ${cssText(C_COPYRIGHT)}; white-space: pre; color: #808080; font: 9pt ${C_FONT}; }
  @bottom-right { content: ${cssText(AUser)}; white-space: pre; font: 9pt ${C_FONT}; }
}
* { box-sizing: border-box; }
body { margin: 0; color: #000; background: #fff; font: ${ASize}pt ${C_FONT}; }
table { width: 100%; table-layout: fixed; border-collapse: collapse; }
table + table, tbody.break { break-before: page; }
tr { break-inside: avoid; }
td { padding: 0 1.5pt; line-height: 1.1; white-space: pre; vertical-align: middle; position: relative; }
td.cut { overflow: hidden; }
td.wrap { white-space: pre-wrap; vertical-align: top; }
td.title { text-align: center; }
td.title img { position: absolute; left: 0; top: 0; object-fit: contain; }
td.images img { height: 100%; object-fit: contain; }
`;

const logoUrl = (AName: string) =>
  Object.entries(C_LOGOS).find(([P]) => P.toUpperCase().endsWith(`/${AName.toUpperCase()}.PNG`))?.[1] ?? '';

/** Belgeyi boş bir sayfaya kurar. Metinler textContent ile yazılır. */
export function buildPrint(ADocument: Document, AItems: EntityRow[], AUser: string, ANow: string): void {
  const { layout, lines } = parsePrint(AItems);
  const LLastColumn = layout.columns.length - 1;
  const LTotal = layout.columns.reduce((S, C) => S + C.width, 0);
  let LTable: HTMLTableElement | null = null;
  let LBody: HTMLTableSectionElement | null = null;
  /** Sayfa başının satırları (Repeat) yazılırken dolu. */
  let LHeading: HTMLTableSectionElement | null = null;

  function image(AName: string): HTMLImageElement {
    const LImage = ADocument.createElement('img');
    LImage.src = logoUrl(AName);
    LImage.alt = '';
    return LImage;
  }

  /** ACell hücrenin satırdaki sırası, AFrom ve ATo kapladığı kolonlardır. */
  function cell(AStyle: PrintStyle, ACell: number, AFrom: number, ATo: number): HTMLTableCellElement {
    const LCell = ADocument.createElement('td');
    const LColumn = layout.columns[AFrom];
    const LLines = AStyle.Lines ?? '';
    const LIsGrid = LLines.includes('G');
    const LBold = cellValue(AStyle.Bold, ACell);
    const LSize = cellValue(AStyle.Size, ACell);
    if (LBold === undefined ? LColumn.isBold : LBold === 1) LCell.style.fontWeight = '700';
    if (LSize !== undefined) LCell.style.fontSize = `${LSize}pt`;
    LCell.style.textAlign = C_ALIGNS[cellValue(AStyle.Align, ACell) ?? LColumn.align];
    if (LIsGrid || LLines.includes('T')) LCell.style.borderTop = C_LINE;
    if (LIsGrid || LLines.includes('B')) LCell.style.borderBottom = C_LINE;
    if (LColumn.hasLine && !AStyle.Plain) LCell.style.borderLeft = LCell.style.borderRight = C_LINE;
    if (layout.hasBox && AFrom === 0) LCell.style.borderLeft = C_LINE;
    if (layout.hasBox && ATo >= LLastColumn) LCell.style.borderRight = C_LINE;
    return LCell;
  }

  function row(AParent: HTMLElement, AKind: string, ACells: string[]) {
    const LStyle = layout.styles[AKind];
    if (!LStyle) throw new Error(C_ERROR_LAYOUT);
    const LRow = ADocument.createElement('tr');
    LRow.className = AKind;
    LRow.style.height = `${LStyle.Height}pt`;
    const LHasSides = /[GS]/.test(LStyle.Lines ?? '');
    let LFrom = 0;
    ACells.forEach((AText, LIndex) => {
      if (LFrom > LLastColumn) return;
      const LTo = Math.min(LFrom + (layout.spans[AKind]?.[LIndex] ?? 1) - 1, LLastColumn);
      const LImages = LIndex === ACells.length - 1 ? LStyle.Images ?? [] : [];
      const LAlign = cellValue(LStyle.Align, LIndex) ?? layout.columns[LFrom].align;
      const LIsCut = LTo === LLastColumn || (ACells[LIndex + 1] ?? '') !== '';
      // Sola yaslı metin yanındaki boş hücrelerin üstüne taşar; ötekilerin hücreleri birleştirilir.
      const LIsMerged = LImages.length > 0 || (AText !== '' && (LStyle.Wrap === 1 || LAlign !== 'L' || LIsCut));
      const LCells: HTMLTableCellElement[] = [];
      if (LIsMerged) {
        LCells.push(cell(LStyle, LIndex, LFrom, LTo));
        LCells[0].colSpan = LTo - LFrom + 1;
      } else for (let C = LFrom; C <= LTo; C += 1) LCells.push(cell(LStyle, LIndex, C, C));
      if (LHasSides) {
        LCells[0].style.borderLeft = C_LINE;
        LCells[LCells.length - 1].style.borderRight = C_LINE;
      }
      LCells[0].textContent = layout.columns[LFrom].isDate ? showDate(AText) : AText;
      if (LStyle.Wrap) LCells[0].classList.add('wrap');
      if (LIsCut) LCells[0].classList.add('cut');
      if (LImages.length > 0) {
        LCells[0].classList.add('images');
        for (const LName of LImages) {
          const LImage = image(LName);
          LImage.style.width = `${100 / LImages.length}%`;
          LImage.style.height = `${LStyle.Height - 2}pt`;
          LCells[0].append(LImage);
        }
      }
      LRow.append(...LCells);
      LFrom = LTo + 1;
    });
    AParent.append(LRow);
  }

  /** Sayfa başı thead içindedir: tarayıcı onu tablonun her kâğıdında yineler. */
  function startPage(ATitles: string[]) {
    LTable = ADocument.createElement('table');
    const LGroup = ADocument.createElement('colgroup');
    for (const LColumn of layout.columns) {
      const LCol = ADocument.createElement('col');
      LCol.style.width = `${((LColumn.width * 100) / LTotal).toFixed(3)}%`;
      LGroup.append(LCol);
    }
    LHeading = ADocument.createElement('thead');
    LBody = ADocument.createElement('tbody');
    for (const [LIndex, LSize] of layout.titles.entries()) {
      const LRow = ADocument.createElement('tr');
      LRow.style.height = `${LSize * C_TITLE_FACTOR}pt`;
      const LCell = ADocument.createElement('td');
      LCell.className = 'title';
      LCell.colSpan = layout.columns.length;
      LCell.style.fontSize = `${LSize}pt`;
      LCell.textContent = titleText(ATitles[LIndex] ?? '');
      if (LIndex === 0) {
        const LLogo = image(layout.logo);
        LLogo.style.width = `${C_LOGO_WIDTH * 100}%`;
        LLogo.style.height = `${layout.titles.reduce((S, T) => S + T, 0) * C_TITLE_FACTOR}pt`;
        LCell.append(LLogo);
      }
      LRow.append(LCell);
      LHeading.append(LRow);
    }
    LTable.append(LGroup, LHeading, LBody);
    ADocument.body.append(LTable);
  }

  const LSheet = ADocument.createElement('style');
  LSheet.textContent = pageStyle(layout.size, AUser, ANow);
  ADocument.head.append(LSheet);
  for (const LLine of lines) {
    if (LLine.kind === 'Page') startPage(LLine.cells);
    else if (LLine.kind === 'Break') {
      LBody = ADocument.createElement('tbody');
      LBody.className = 'break';
      (LTable as HTMLTableElement | null)?.append(LBody);
    } else if (LHeading && layout.styles[LLine.kind]?.Repeat) row(LHeading, LLine.kind, LLine.cells);
    else {
      // Kolon başlığı sayfa başının son satırıdır.
      if (LHeading && layout.head.length > 0) row(LHeading, 'Head', layout.head);
      LHeading = null;
      if (LBody) row(LBody, LLine.kind, LLine.cells);
    }
  }
}

const C_FRAME_ID = 'report-print';

/** Belge görünmeyen bir çerçevede kurulur; resimler yüklenince yazdırma penceresi açılır. */
export async function printReport(AItems: EntityRow[], AUser: string): Promise<void> {
  document.getElementById(C_FRAME_ID)?.remove();
  const LFrame = document.createElement('iframe');
  LFrame.id = C_FRAME_ID;
  LFrame.title = 'Print';
  LFrame.style.cssText = 'position:fixed;width:0;height:0;border:0;visibility:hidden';
  document.body.append(LFrame);
  const LWindow = LFrame.contentWindow;
  if (!LWindow) throw new Error('The print window could not be opened.');
  const LNow = new Date();
  const LTime = [LNow.getHours(), LNow.getMinutes(), LNow.getSeconds()].map((N) => String(N).padStart(2, '0')).join(':');
  const LDay = [LNow.getFullYear(), LNow.getMonth() + 1, LNow.getDate()].map((N) => String(N).padStart(2, '0')).join('-');
  buildPrint(LWindow.document, AItems, AUser, `${showDate(LDay)} ${LTime}`);
  await Promise.all([...LWindow.document.images].map((I) => I.decode().catch(() => undefined)));
  LWindow.addEventListener('afterprint', () => LFrame.remove());
  LWindow.focus();
  LWindow.print();
}
