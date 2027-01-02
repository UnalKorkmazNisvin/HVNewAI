import { act, createElement } from 'react';
import { createRoot, type Root } from 'react-dom/client';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { EntityRow } from '../../api/entities';
import { TourPricesScreen } from './TourPricesScreen';

const { request } = vi.hoisted(() => ({ request: vi.fn() }));
vi.mock('../../auth/AuthContext', () => ({ useAuth: () => ({ authorizedRequest: request }) }));
vi.mock('../../catalog/CatalogContext', () => ({ useCatalog: () => ({ grants: {} }) }));
vi.mock('../../lib/catalog', async (AOriginal) => ({ ...(await AOriginal<object>()), can: () => true }));

(globalThis as Record<string, unknown>).IS_REACT_ACT_ENVIRONMENT = true;

let prices: EntityRow[] = [];
let entryOpen = 1;
let host: HTMLDivElement;
let root: Root;

/** Sunucunun yerine geçer: yetişkin fiyatından Single'ı türetir (Sql 150 CrudTourCosts gibi). */
async function answer(APath: string, AOptions?: { method?: string; body?: EntityRow }): Promise<unknown> {
  const LBody = AOptions?.body ?? {};
  const list = (AItems: EntityRow[]) => ({ items: AItems, total: AItems.length });
  if (AOptions?.method === 'PUT') {
    const LId = Number(APath.split('/').pop());
    prices = prices.map((P) => (P.CostID === LId ? { ...P, ...LBody, Single: Number(LBody.Adult) * 2 } : P));
    return { id: LId };
  }
  if (APath.includes('tourcosts')) return list(LBody.ContractID === 10 ? prices : []);
  if (LBody.View === 2) return list([{ Kind: 'EntryOpen', ID: entryOpen, Name: '' }, { Kind: 'Party', ID: 5, Name: 'Supplier A' }]);
  if (LBody.View === 1) return list([]);
  return list([{ ContractID: 10, PartyName: 'Supplier A', DateFrom: '2026-01-01', DateTo: '2026-12-31' }]);
}

const settle = () => act(async () => void (await new Promise((R) => setTimeout(R, 20))));
const button = (AText: string, AAt = 0) => [...host.querySelectorAll('button')].filter((B) => B.textContent?.includes(AText))[AAt];

async function open() {
  await act(async () => {
    root.render(createElement(TourPricesScreen, { page: { entity: 'tourcontracts', recordType: 1 }, formId: 10254, title: '', listLanguage: 'TR' } as never));
  });
  await settle();
}

beforeEach(() => {
  prices = [{ CostID: 1, ContractID: 10, ProductID: 3, ProductName: 'Boat', Adult: 40, Single: 0 }];
  entryOpen = 1;
  request.mockImplementation(answer);
  host = document.body.appendChild(document.createElement('div'));
  root = createRoot(host);
});

afterEach(() => {
  act(() => root.unmount());
  host.remove();
  request.mockReset();
});

describe('tour prices screen', () => {
  it('reads the prices again after a cell is saved', async () => {
    await open();
    const LCell = [...host.querySelectorAll('td')].find((C) => C.textContent === '40');
    await act(async () => LCell?.click());
    const LInput = host.querySelector<HTMLInputElement>('td input');
    expect(LInput).not.toBeNull();
    await act(async () => {
      Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value')?.set?.call(LInput, '70');
      LInput?.dispatchEvent(new Event('input', { bubbles: true }));
    });
    await act(async () => void LInput?.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', bubbles: true })));
    await settle();
    const LSaves = request.mock.calls.filter(([, O]) => O?.method === 'PUT');
    expect(LSaves).toHaveLength(1);
    expect(LSaves[0][1].body).toEqual({ Adult: 70 });
    // 140'ı sunucu yazdı: ekranda görünmesi satırların yeniden okunduğunu gösterir.
    expect([...host.querySelectorAll('td')].map((C) => C.textContent)).toContain('140');
  });

  it('is view only while the entry is in the old system', async () => {
    entryOpen = 0;
    await open();
    expect(host.textContent).toContain('This screen is view only.');
    expect(button('New').disabled).toBe(true);
    expect(button('Add All')).toBeUndefined();
    await act(async () => button('Edit').click());
    expect(host.querySelector('form.record-panel')).not.toBeNull();
    expect(button('Save').disabled).toBe(true);
  });
});
