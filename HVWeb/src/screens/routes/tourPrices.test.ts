import { describe, expect, it } from 'vitest';
import { descendantsOf } from './cascade';
import { C_CONTRACTS, C_PRICES, C_PROMO_PRICES, C_PROMO_SHARES, C_PROMOTIONS, C_SHARES, contractBody, contractFields, contractValues, tourPricesConfig } from './tourPrices';

const LSel = [{ ContractID: 10 }, { ContractID: 20 }, { SaleID: 1, ExcursionID: 7 }, { SaleID: 2, ExcursionID: 8 }];

describe('tour prices', () => {
  it('reads each table for its own contract', () => {
    const LSales = tourPricesConfig(2);
    expect(LSales.listBody(C_CONTRACTS, [], 'TR')).toEqual({ Language: 'TR', Type: 2, View: 0 });
    expect(LSales.listBody(C_PROMOTIONS, LSel, 'TR')).toEqual({ Language: 'TR', Type: 2, View: 1, MainID: 10 });
    expect(LSales.listBody(C_PRICES, LSel, 'TR')).toEqual({ Language: 'TR', ContractID: 10, View: 0 });
    expect(LSales.listBody(C_PROMO_PRICES, LSel, 'TR')).toEqual({ Language: 'TR', ContractID: 20, View: 0 });
    expect(LSales.listBody(C_PROMO_SHARES, [LSel[0], undefined], 'TR')).toBeNull();
    expect(descendantsOf(LSales, C_CONTRACTS)).toEqual([1, 2, 3, 4, 5]);
    expect(descendantsOf(LSales, C_PROMOTIONS)).toEqual([3, 5]);
  });

  it('shows VAT only for costs, regions and operators only for selling rates', () => {
    const LCosts = tourPricesConfig(1);
    expect(LCosts.panes).toHaveLength(4);
    expect(LCosts.panes[C_PRICES].columns.some((C) => C.field === 'Vat')).toBe(true);
    expect(LCosts.panes[C_PRICES].adds?.map((A) => A.key)).toEqual(['row', 'all']);
    const LSales = tourPricesConfig(2);
    expect(LSales.panes[C_PRICES].columns.some((C) => C.field === 'Vat')).toBe(false);
    expect(LSales.panes[C_PRICES].adds?.map((A) => A.key)).toEqual(['row', 'region', 'all']);
  });

  it('adds tours, regions, services, operators and all missing rows', () => {
    const LSales = tourPricesConfig(2);
    expect(LSales.addBody(C_PRICES, 'row', LSel, 5)).toEqual({ ContractID: 10, ExcursionID: 5 });
    expect(LSales.addBody(C_PROMO_PRICES, 'region', LSel, 5)).toEqual({ ContractID: 20, ExcursionID: 8, RegionID: 5 });
    expect(LSales.addBody(C_SHARES, 'operator', LSel, 5)).toEqual({ ContractID: 10, OperatorID: 5 });
    expect(tourPricesConfig(1).addBody(C_PRICES, 'row', LSel, 5)).toEqual({ ContractID: 10, ProductID: 5 });
    expect(LSales.directAdd?.(C_PROMO_PRICES, 'all', LSel)).toEqual({ ContractID: 20 });
    expect(LSales.directAdd?.(C_PRICES, 'row', LSel)).toBeNull();
    expect(LSales.picker(C_PRICES, 'region', LSel, false)?.listBody).toEqual({ ContractID: 10, ExcursionID: 7, View: 2 });
    expect(LSales.picker(C_PRICES, 'region', [LSel[0]], false)).toBeNull();
  });

  it('suggests values for new records', () => {
    const LContract = { ContractID: 10, CompanyID: 1112, CurrencyID: 30059, AreaID: 3, DateFrom: '2026-01-01', DateTo: '2026-12-31', SalesFrom: '2026-01-01', SalesTo: '2026-12-31' };
    const LNew = contractValues(contractFields(1, false, true), undefined, LContract, false);
    expect(LNew).toMatchObject({ CompanyID: '1112', CurrencyID: '30059', RateBaseID: '14181', ChildRate: '50', DateFrom: '', ProviderID: '' });
    const LPromotion = contractValues(contractFields(2, true, true), undefined, LContract, true);
    expect(LPromotion).toMatchObject({ DateFrom: '2026-01-01', SalesTo: '2026-12-31', RateBaseID: '' });
  });

  it('validates and builds the record', () => {
    const LFields = contractFields(2, true, true);
    const LGood = { RateBaseID: '15981', AdultRate: '5,5', ChildRate: '', DateFrom: '2026-06-01', DateTo: '2026-06-30', SalesFrom: '2026-05-01', SalesTo: '2026-06-30', Notes: ' a ', SourceID: '' };
    expect(contractBody(LFields, LGood)).toEqual({
      ok: true,
      body: { RateBaseID: 15981, AdultRate: 5.5, DateFrom: '2026-06-01', DateTo: '2026-06-30', SalesFrom: '2026-05-01', SalesTo: '2026-06-30', Notes: 'a' },
    });
    expect(contractBody(LFields, { ...LGood, RateBaseID: '' })).toMatchObject({ ok: false, field: 'RateBaseID' });
    expect(contractBody(LFields, { ...LGood, DateTo: '2026-05-01' })).toMatchObject({ ok: false, field: 'DateTo' });
    expect(contractBody(LFields, { ...LGood, AdultRate: 'x' })).toMatchObject({ ok: false, field: 'AdultRate' });
  });
});
