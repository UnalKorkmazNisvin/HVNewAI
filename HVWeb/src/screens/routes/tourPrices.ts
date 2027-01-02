import type { EntityRow, ListRequest } from '../../api/entities';
import { numberError, parseNumber } from '../../lib/numberText';
import { num, type CascadeConfig, type PaneColumn, type PaneDef, type PickerSpec, type Selection } from './cascade';

/**
 * Tur kontratları ve fiyatları (masaüstü TfrmTourPrices; Sql 150): 10254 Costs (tür 1) ve 10257 Selling Rates (tür 2).
 * Kontrat > promosyonları, fiyatları ve (satışta) operatörleri; promosyon > fiyatları ve operatörleri.
 */
export const C_CONTRACTS = 0;
export const C_PROMOTIONS = 1;
export const C_PRICES = 2;
export const C_PROMO_PRICES = 3;
export const C_SHARES = 4;
export const C_PROMO_SHARES = 5;
export const C_TYPE_SALES = 2;
export const C_ENTITY_TOUR_CONTRACTS = 'tourcontracts';
// GetTourContractsList View: 0 kontratlar, 1 promosyonlar, 2 seçim listeleri.
const C_VIEW_PROMOTIONS = 1;
export const C_VIEW_CHOICES = 2;
// Fiyat ve paylaşım listelerinde View: 1 eklenebilecek kayıtlar, 2 turun eklenebilecek bölgeleri.
const C_VIEW_ADD = 1;
const C_VIEW_REGIONS = 2;
const C_DEFAULT_RATE_BASE = '14181';
const C_DEFAULT_CHILD = '50';

const C_DATES: PaneColumn[] = [
  { field: 'DateFrom', title: 'Date From', kind: 'date' },
  { field: 'DateTo', title: 'Date To', kind: 'date' },
  { field: 'SalesFrom', title: 'Sales Start Date', kind: 'date' },
  { field: 'SalesTo', title: 'Sales End Date', kind: 'date' },
];

/** Fiyat, paylaşım ve promosyon tablolarının bağlı olduğu kontrat numarası. */
function contractOf(APane: number, ASelection: Selection): number {
  const LOwner = APane === C_PROMO_PRICES || APane === C_PROMO_SHARES ? C_PROMOTIONS : C_CONTRACTS;
  return num(ASelection[LOwner], 'ContractID');
}

function pricePane(ATitle: string, AParent: number, AIsSales: boolean, AGrow: number): PaneDef {
  const LName: PaneColumn[] = AIsSales
    ? [
        { field: 'ExcursionName', title: 'Tour', kind: 'text' },
        { field: 'RegionName', title: 'Region', kind: 'text' },
      ]
    : [{ field: 'ProductName', title: 'Service', kind: 'text' }];
  const LPrices: PaneColumn[] = [
    { field: 'Adult', title: 'Adult', kind: 'decimal' },
    { field: 'Single', title: 'Single', kind: 'decimal' },
    { field: 'Extra', title: 'Extra', kind: 'decimal' },
    { field: 'AgeFrom', title: 'Age From', kind: 'decimal' },
    { field: 'AgeTo', title: 'Age To', kind: 'decimal' },
    { field: 'Child', title: 'Child', kind: 'decimal' },
  ];
  return {
    title: ATitle,
    entity: AIsSales ? 'toursales' : 'tourcosts',
    idField: AIsSales ? 'SaleID' : 'CostID',
    keyField: AIsSales ? 'ExcursionID' : 'ProductID',
    parent: AParent,
    grow: AGrow,
    columns: [...LName, ...LPrices, ...(AIsSales ? [] : [{ field: 'Vat', title: 'VAT', kind: 'decimal' } as PaneColumn])],
    adds: [
      { key: 'row', label: AIsSales ? 'Add Tour' : 'Add Service' },
      ...(AIsSales ? [{ key: 'region', label: 'Add Region' }] : []),
      { key: 'all', label: 'Add All' },
    ],
    canDelete: true,
    // Yetişkin fiyatından Single, Extra ve Child'ı sunucu yazar.
    reloadAfterSave: true,
  };
}

function sharePane(ATitle: string, AParent: number, AGrow: number): PaneDef {
  return {
    title: ATitle,
    entity: 'tourshares',
    idField: 'ShareID',
    keyField: 'OperatorID',
    parent: AParent,
    grow: AGrow,
    columns: [{ field: 'OperatorName', title: 'Tour Operator', kind: 'text' }, ...C_DATES],
    adds: [{ key: 'operator', label: 'Add Operator' }],
    canDelete: true,
  };
}

export function tourPricesConfig(AType: number): CascadeConfig {
  const LIsSales = AType === C_TYPE_SALES;
  const LPanes: PaneDef[] = [
    {
      title: 'Contracts',
      entity: C_ENTITY_TOUR_CONTRACTS,
      idField: 'ContractID',
      keyField: 'ContractID',
      parent: -1,
      grow: 3,
      columns: [
        { field: 'PartyName', title: LIsSales ? 'Tour Operator' : 'Supplier', kind: 'text' },
        ...C_DATES,
        { field: 'CurrencyCode', title: 'Currency Unit', kind: 'text' },
        { field: 'ChildRate', title: 'Child %', kind: 'text' },
        { field: 'AgeFrom', title: 'Age From', kind: 'text' },
        { field: 'AgeTo', title: 'Age To', kind: 'text' },
        { field: 'RateBaseName', title: 'Calculation Method', kind: 'text' },
        { field: 'AreaName', title: 'Operation Region', kind: 'text' },
        { field: 'ContractID', title: 'Record Id', kind: 'text' },
      ],
      canDelete: true,
    },
    {
      title: 'Promotions',
      entity: C_ENTITY_TOUR_CONTRACTS,
      idField: 'ContractID',
      keyField: 'ContractID',
      parent: C_CONTRACTS,
      grow: 2,
      columns: [
        { field: 'RateBaseName', title: 'Calculation Method', kind: 'text' },
        ...C_DATES,
        { field: 'AdultRate', title: 'Adult Discount', kind: 'text' },
        { field: 'ChildRate', title: 'Child Discount', kind: 'text' },
        { field: 'ContractID', title: 'Record Id', kind: 'text' },
      ],
      canDelete: true,
    },
    pricePane('Prices', C_CONTRACTS, LIsSales, 3),
    pricePane('Promotion Prices', C_PROMOTIONS, LIsSales, 2),
  ];
  if (LIsSales) LPanes.push(sharePane('Operators', C_CONTRACTS, 3), sharePane('Promotion Operators', C_PROMOTIONS, 2));
  const LRowField = LIsSales ? 'ExcursionID' : 'ProductID';

  return {
    panes: LPanes,
    layout: LIsSales
      ? [[C_CONTRACTS, C_PROMOTIONS], [C_PRICES, C_PROMO_PRICES], [C_SHARES, C_PROMO_SHARES]]
      : [[C_CONTRACTS, C_PROMOTIONS], [C_PRICES, C_PROMO_PRICES]],
    columnShares: LIsSales ? [32, 46, 22] : [38, 62],
    listBody(APane, ASelection, ALanguage): ListRequest | null {
      if (APane === C_CONTRACTS) return { Language: ALanguage, Type: AType, View: 0 };
      const LContract = contractOf(APane, ASelection);
      if (LContract === 0) return null;
      if (APane === C_PROMOTIONS) return { Language: ALanguage, Type: AType, View: C_VIEW_PROMOTIONS, MainID: LContract };
      return { Language: ALanguage, ContractID: LContract, View: 0 };
    },
    picker(APane, AKey, ASelection): PickerSpec | null {
      const LContract = contractOf(APane, ASelection);
      if (LContract === 0) return null;
      const LSpec = { targetEntity: LPanes[APane].entity, targetType: 0, filterField: '', filterValue: 0 };
      if (AKey === 'operator') return { ...LSpec, title: 'Add Operator', listBody: { ContractID: LContract, View: C_VIEW_ADD } };
      if (AKey === 'row') {
        return { ...LSpec, title: LIsSales ? 'Add Tour' : 'Add Service', listBody: { ContractID: LContract, View: C_VIEW_ADD } };
      }
      const LTour = num(ASelection[APane], 'ExcursionID');
      if (AKey !== 'region' || LTour === 0) return null;
      return { ...LSpec, title: 'Add Region', listBody: { ContractID: LContract, ExcursionID: LTour, View: C_VIEW_REGIONS } };
    },
    // Sunucu bütün eksik satırları ekler.
    directAdd(APane, AKey, ASelection): EntityRow | null {
      const LContract = contractOf(APane, ASelection);
      return AKey === 'all' && LContract > 0 ? { ContractID: LContract } : null;
    },
    addBody(APane, AKey, ASelection, APickedId): EntityRow {
      const LBody: EntityRow = { ContractID: contractOf(APane, ASelection) };
      if (AKey === 'operator') return { ...LBody, OperatorID: APickedId };
      if (AKey === 'region') return { ...LBody, ExcursionID: num(ASelection[APane], 'ExcursionID'), RegionID: APickedId };
      return { ...LBody, [LRowField]: APickedId };
    },
  };
}

export type ContractFieldKind = 'choice' | 'date' | 'number' | 'text';

export interface ContractField {
  field: string;
  title: string;
  kind: ContractFieldKind;
  /** choice: seçim listesinin Kind değeri; 'Source' aynı tablonun kayıtlarıdır. */
  choices?: string;
  required?: boolean;
}

const C_DATE_FIELDS: ContractField[] = C_DATES.map((D) => ({ field: D.field, title: D.title, kind: 'date', required: true }));
const C_NOTES: ContractField = { field: 'Notes', title: 'Notes', kind: 'text' };
const C_SOURCE: ContractField = { field: 'SourceID', title: 'Copy Prices From', kind: 'choice', choices: 'Source' };

/** Kontrat ya da promosyon panelinin alanları. */
export function contractFields(AType: number, AIsPromotion: boolean, AIsNew: boolean): ContractField[] {
  const LSource = AIsNew ? [C_SOURCE] : [];
  if (AIsPromotion) {
    return [
      { field: 'RateBaseID', title: 'Calculation Method', kind: 'choice', choices: 'Discount', required: true },
      { field: 'AdultRate', title: 'Adult Discount', kind: 'number' },
      { field: 'ChildRate', title: 'Child Discount', kind: 'number' },
      ...C_DATE_FIELDS,
      C_NOTES,
      ...LSource,
    ];
  }
  return [
    AType === C_TYPE_SALES
      ? { field: 'OperatorID', title: 'Tour Operator', kind: 'choice', choices: 'Party', required: true }
      : { field: 'ProviderID', title: 'Supplier', kind: 'choice', choices: 'Party', required: true },
    { field: 'CompanyID', title: 'Operation Company', kind: 'choice', choices: 'Company', required: true },
    { field: 'AreaID', title: 'Operation Region', kind: 'choice', choices: 'Area', required: true },
    { field: 'RateBaseID', title: 'Calculation Method', kind: 'choice', choices: 'RateBase', required: true },
    { field: 'CurrencyID', title: 'Currency Unit', kind: 'choice', choices: 'Currency', required: true },
    ...C_DATE_FIELDS,
    { field: 'Signed', title: 'Signed Date', kind: 'date' },
    { field: 'ChildRate', title: 'Child %', kind: 'number' },
    { field: 'AgeFrom', title: 'Age From', kind: 'number' },
    { field: 'AgeTo', title: 'Age To', kind: 'number' },
    C_NOTES,
    ...LSource,
  ];
}

export type ContractValues = Record<string, string>;

/** Panelin ilk değerleri: kaydın kendisi; yeni kontratta seçili kontratın, promosyonda kontratın tarihleri önerilir. */
export function contractValues(AFields: ContractField[], ARow: EntityRow | undefined, AContract: EntityRow | undefined, AIsPromotion: boolean): ContractValues {
  const LResult: ContractValues = {};
  for (const F of AFields) LResult[F.field] = ARow ? String(ARow[F.field] ?? '') : '';
  if (ARow) return LResult;
  const LCopied = AIsPromotion ? C_DATES.map((D) => D.field) : ['CompanyID', 'CurrencyID', 'AreaID'];
  for (const F of LCopied) LResult[F] = String(AContract?.[F] ?? '');
  if (!AIsPromotion) {
    LResult.RateBaseID = C_DEFAULT_RATE_BASE;
    LResult.ChildRate = C_DEFAULT_CHILD;
  }
  return LResult;
}

export type ContractBody = { ok: true; body: EntityRow } | { ok: false; message: string; field: string };

/** Kayıt gövdesi: boş alan gönderilmez (sunucu kayıtlı değeri korur), notlar boşaltılabilir. */
export function contractBody(AFields: ContractField[], AValues: ContractValues): ContractBody {
  const LBody: EntityRow = {};
  for (const F of AFields) {
    const LText = (AValues[F.field] ?? '').trim();
    if (F.kind === 'text') LBody[F.field] = LText;
    else if (LText === '' || (F.kind === 'choice' && LText === '0')) {
      if (F.required) return { ok: false, message: 'Fill in the required fields.', field: F.field };
    } else if (F.kind === 'number') {
      const LValue = parseNumber(LText);
      if (LValue === null || LValue < 0) return { ok: false, message: numberError(LText, 'Enter a number (0 or more).'), field: F.field };
      LBody[F.field] = LValue;
    } else LBody[F.field] = F.kind === 'choice' ? Number(LText) : LText;
  }
  for (const [LFrom, LTo] of [['DateFrom', 'DateTo'], ['SalesFrom', 'SalesTo']]) {
    if (String(LBody[LFrom] ?? '') > String(LBody[LTo] ?? '')) {
      return { ok: false, message: 'The begin date cannot be later than the end date.', field: LTo };
    }
  }
  return { ok: true, body: LBody };
}
