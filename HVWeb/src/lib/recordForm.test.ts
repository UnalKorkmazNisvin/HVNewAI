import { describe, expect, it } from 'vitest';
import type { EntityMetadata, EntityParam } from '../api/entities';
import type { ScreenDef } from './catalog';
import { buildSaveBody, fieldLabel, formFields, groupFields, initialValues, saveParams, validate, type FieldSpec } from './recordForm';

const P = (name: string, type: string, maxLength = 4, role = 'field') => ({ name, type, maxLength, role });

// [operation].[CrudOperations] parametrelerinin bir kısmı
const C_META: EntityMetadata = {
  entity: 'operations',
  schema: 'operation',
  key: 'OperationID',
  save: {
    procedure: 'CrudOperations',
    parameters: [
      P('OperationID', 'int', 4, 'key'), P('Language', 'varchar', 3), P('NameEN', 'nvarchar', -1), P('NameTR', 'nvarchar', -1),
      P('NameUser', 'nvarchar', -1), P('NamesJson', 'nvarchar', -1), P('Types', 'int'), P('Code', 'nvarchar', 20),
      P('Notes', 'nvarchar', 480), P('Details', 'nvarchar', 8000), P('ReferenceID', 'int'), P('DateFrom', 'date', 3),
      P('IsDefault', 'tinyint', 1), P('Status', 'tinyint', 1), P('IconID', 'int'),
    ],
  },
};

const C_DEF: ScreenDef = {
  entity: 'operations', typeValue: 1633, title: '', formId: 0, keyField: 'OperationID', typeFilter: 'Types',
  hasLanguage: true, hasSubTypes: false, serverOrder: false, columns: [{ fieldName: 'Code', title: 'Code', width: 0, captionId: 0 }],
  side: null, filter: null,
};

const C_FIELDS = formFields(C_META, { def: C_DEF, userLanguage: 'TR', findLookup: (F) => (F === 'ReferenceID'
  ? { entity: 'operations', field: 'ReferenceID', recordType: 1633, targetEntity: 'operations', targetType: 1632, filterField: '', filterValue: 0, labelSets: '' }
  : undefined) });

describe('recordForm', () => {
  it('labels Category and Level fields as Category and Level', () => {
    expect(fieldLabel('Category', 'TR')).toBe('Category');
    expect(fieldLabel('Level', 'TR')).toBe('Level');
  });

  it('groups consecutive bool fields into one block and keeps field order', () => {
    const F = (AName: string, AKind: FieldSpec['kind']) => ({ name: AName, kind: AKind }) as FieldSpec;
    const LBlocks = groupFields([F('Code', 'text'), F('IsA', 'bool'), F('IsB', 'bool'), F('Level', 'int'), F('IsC', 'bool')]);
    expect(LBlocks.map((B) => (B.kind === 'bools' ? B.fields.map((X) => X.name).join('+') : B.field.name))).toEqual([
      'Code',
      'IsA+IsB',
      'Level',
      'IsC',
    ]);
  });

  it('labels', () => {
    expect(fieldLabel('NameEN', 'TR')).toBe('Name (EN)');
    expect(fieldLabel('NameUser', 'DE')).toBe('Name (DE)');
    expect(fieldLabel('GroupCode', 'TR')).toBe('Group code');
    expect(fieldLabel('ReferenceID', 'TR')).toBe('Reference ID');
  });

  it('fields: names first, hidden JSON/language, user language row only for other languages, Status last', () => {
    expect(C_FIELDS.map((F) => F.name)).toEqual(['NameEN', 'NameTR', 'Types', 'Code', 'Notes', 'ReferenceID', 'DateFrom', 'IsDefault', 'IconID', 'Status']);
    const LByName = Object.fromEntries(C_FIELDS.map((F) => [F.name, F]));
    expect(LByName.Types.readOnly).toBe(true);
    expect(LByName.NameEN.required).toBe(true);
    expect(LByName.Notes.kind).toBe('text');
    expect(LByName.ReferenceID.kind).toBe('lookup');
    expect(LByName.DateFrom.kind).toBe('date');
    expect(LByName.IsDefault.kind).toBe('bool');
    expect(LByName.Status.kind).toBe('status');
    expect(LByName.IconID.kind).toBe('icon');
    const LGerman = formFields(C_META, { def: C_DEF, userLanguage: 'DE', findLookup: () => undefined });
    expect(LGerman.some((F) => F.name === 'NameUser')).toBe(true);
  });

  it('new record: defaults applied, Status active', () => {
    const LValues = initialValues(C_FIELDS, null, { Types: 1633 });
    expect(LValues.Types).toBe('1633');
    expect(LValues.Status).toBe('1');
    expect(LValues.IsDefault).toBe('0');
  });

  it('validate: English name required, numbers checked', () => {
    const LValues = initialValues(C_FIELDS, null, {});
    expect(validate(C_FIELDS, LValues)).toMatch(/Name \(EN\) is required/);
    expect(validate(C_FIELDS, { ...LValues, NameEN: 'Bus', ReferenceID: 'x' })).toMatch(/whole number/);
    expect(validate(C_FIELDS, { ...LValues, NameEN: 'Bus' })).toBe('');
  });

  it('refuses a number that can be read in two ways and keeps a saved one', () => {
    const LFields: FieldSpec[] = [{ name: 'Price', label: 'Price', kind: 'decimal', readOnly: false, required: false }];
    const LParams = [{ name: 'Price', type: 'decimal' }] as EntityParam[];
    const priceOf = (AText: string) => buildSaveBody(LParams, LFields, { Price: AText }, null, {}, 'TR').Price;
    const LSaved = initialValues(LFields, { Price: 1.125 }, {});
    expect(LSaved.Price).toBe('1.1250');
    expect(validate(LFields, LSaved)).toBe('');
    expect(priceOf(LSaved.Price)).toBe(1.125);
    expect(validate(LFields, { Price: '1.500' })).toBe('"1.500" can be read in two ways. Write 1500 or 1.5000.');
    expect(validate(LFields, { Price: 'x' })).toBe('Price must be a number.');
    expect(priceOf('1.234,50')).toBe(1234.5);
    expect(priceOf('')).toBeNull();
  });

  it('save body keeps unshown fields of the record and sends language and row version', () => {
    const LItem = { OperationID: 5, NameEN: 'Bus', NameTR: 'Otobüs', NameUser: 'Otobüs', Types: 1633, Code: 'B', Notes: null,
      Details: '{"x":1}', ReferenceID: 7, DateFrom: '2026-01-01', IsDefault: 0, Status: 1, IconID: 12, RowVersion: 99 };
    const LValues = { ...initialValues(C_FIELDS, LItem, {}), NameEN: 'Big bus', ReferenceID: '8', Code: '' };
    const LBody = buildSaveBody(saveParams(C_META), C_FIELDS, LValues, LItem, {}, 'TR');
    expect(LBody).toMatchObject({ NameEN: 'Big bus', ReferenceID: 8, Details: '{"x":1}', IconID: 12, Types: 1633, Language: 'TR',
      RowVersion: 99, Code: '', DateFrom: '2026-01-01', Status: 1, NameUser: 'Otobüs' });
    expect('OperationID' in LBody).toBe(false);
  });

  it('NamesJson is never echoed from the record; it is sent only when language texts were edited', () => {
    const LItem = { OperationID: 5, NameEN: 'Bus', NamesJson: '{"names":[{"code":"DE","name":"Bus"}]}', Types: 1633, Status: 1 };
    const LValues = initialValues(C_FIELDS, LItem, {});
    const LPlain = buildSaveBody(saveParams(C_META), C_FIELDS, LValues, LItem, {}, 'TR');
    expect('NamesJson' in LPlain).toBe(false);
    const LEdited = buildSaveBody(saveParams(C_META), C_FIELDS, LValues, LItem, {}, 'TR', { names: '[{"code":"DE","name":"Autobus"}]', hints: '[]' });
    expect(LEdited.NamesJson).toBe('[{"code":"DE","name":"Autobus"}]');
    expect('HintsJson' in LEdited).toBe(false);
  });
});

