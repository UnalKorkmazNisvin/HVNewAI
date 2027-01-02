import { act, createElement } from 'react';
import { createRoot, type Root } from 'react-dom/client';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { EntityRow } from '../../api/entities';
import { ContractReportCenterScreen } from './ContractReportCenterScreen';

const { request } = vi.hoisted(() => ({ request: vi.fn() }));
vi.mock('../../auth/AuthContext', () => ({ useAuth: () => ({ authorizedRequest: request }) }));

(globalThis as Record<string, unknown>).IS_REACT_ACT_ENVIRONMENT = true;

let definitions: EntityRow[] = [];
let host: HTMLDivElement;
let root: Root;

const report = (AId: number, AName: string): EntityRow[] => [
  { Kind: 'Report', ReportID: AId, Name: AName, GroupName: '' },
  { Kind: 'Filter', ReportID: AId, Code: 'TourFrom', Name: 'Tour Date From', Format: 'Date', IsRequired: 1, Value: '2026-12-01' },
  { Kind: 'Column', ReportID: AId, Code: 'Group1', Name: 'Group', Format: 'G' },
];

async function answer(_APath: string, AOptions?: { body?: EntityRow }): Promise<unknown> {
  const LItems = AOptions?.body?.ReportID === 0 ? definitions : [{ Group1: '2026-12-31', RowKind: null }];
  return { items: LItems, total: LItems.length };
}

const bodies = () => request.mock.calls.map(([, O]) => O.body as EntityRow);

async function open(AEntity: string, AType: number) {
  await act(async () => {
    root.render(createElement(ContractReportCenterScreen, { page: { entity: AEntity, recordType: AType }, formId: 1, title: '', listLanguage: 'EN' } as never));
  });
  await act(async () => void (await new Promise((R) => setTimeout(R, 20))));
}

beforeEach(() => {
  request.mockImplementation(answer);
  host = document.body.appendChild(document.createElement('div'));
  root = createRoot(host);
});

afterEach(() => {
  act(() => root.unmount());
  host.remove();
  request.mockReset();
});

describe('report center screen', () => {
  it('runs the only report of a tour form without a report list', async () => {
    definitions = report(40021, 'Statistics');
    await open('tourreportcenter', 1);
    expect(bodies()[0]).toEqual({ Language: 'EN', Type: 1, ReportID: 0 });
    expect(bodies()[1]).toMatchObject({ ReportID: 40021, Filters: '{"TourFrom":"2026-12-01"}' });
    expect(host.querySelector('.reports-list')).toBeNull();
    expect(host.querySelector('td')?.textContent).toBe('31.12.2026');
  });

  it('sends the type of a transfer operation form', async () => {
    const LText = { Kind: 'Filter', ReportID: 30025, Code: 'FlightCode', Name: 'Flight Code', Format: 'Text', IsRequired: 0, Value: ' XQ 1 ' };
    definitions = [...report(30025, 'Unassigned'), LText];
    await open('transferreportcenter', 3);
    expect(bodies()[0]).toEqual({ Language: 'EN', Type: 3, ReportID: 0 });
    expect(bodies()[1]).toMatchObject({ ReportID: 30025, Filters: '{"TourFrom":"2026-12-01","FlightCode":"XQ 1"}' });
    expect(host.querySelector<HTMLInputElement>('input[maxlength="50"]')?.value).toBe(' XQ 1 ');
  });

  it('waits for Show when there are several reports, and sends no type for contracts', async () => {
    definitions = [...report(10001, 'First'), ...report(10002, 'Second')];
    await open('contractreportcenter', 0);
    expect(bodies()).toEqual([{ Language: 'EN', ReportID: 0 }]);
    expect(host.querySelectorAll('.reports-item')).toHaveLength(2);
  });
});
