import { describe, expect, it } from 'vitest';
import type { ScreenDef } from './catalog';
import type { FieldSpec } from './recordForm';
import { C_SECTION_OTHER, neighborId, recordLayoutOf, sectionFields } from './recordLayouts';

const D = (entity: string, side: unknown = null) => ({ entity, side }) as ScreenDef;
const F = (name: string) => ({ name, kind: 'text' }) as FieldSpec;

describe('recordLayouts', () => {
  it('only operators open beside the list; a screen with a side list keeps the panel', () => {
    expect(recordLayoutOf(D('Operators'))).toBeDefined();
    expect(recordLayoutOf(D('hotels'))).toBeUndefined();
    expect(recordLayoutOf(D('operators', { entity: 'commons' }))).toBeUndefined();
  });

  it('keeps every field exactly once: unlisted ones go to Other, empty sections are dropped', () => {
    const LFields = ['NameEN', 'HintEN', 'GroupID', 'OperatorCode', 'IsDefault', 'Status'].map(F);
    const LSections = sectionFields(recordLayoutOf(D('operators'))!, LFields);
    expect(LSections.map((S) => [S.title, S.fields.map((X) => X.name)])).toEqual([
      ['General', ['NameEN', 'OperatorCode', 'Status']],
      ['Permissions', ['IsDefault']],
      [C_SECTION_OTHER, ['HintEN', 'GroupID']],
    ]);
  });

  it('location is closed for now: it is hidden and not listed in a section', () => {
    const LLayout = recordLayoutOf(D('operators'))!;
    expect(LLayout.hiddenFields).toEqual(['LocationID']);
    expect(LLayout.sections.flatMap((S) => S.fields)).not.toContain('LocationID');
  });

  it('no field is listed in two sections', () => {
    const LNames = recordLayoutOf(D('operators'))!.sections.flatMap((S) => S.fields);
    expect(new Set(LNames).size).toBe(LNames.length);
  });

  it('neighbors follow the list order and stop at its ends', () => {
    expect(neighborId([5, 9, 2], 9, 1)).toBe(2);
    expect(neighborId([5, 9, 2], 9, -1)).toBe(5);
    expect(neighborId([5, 9, 2], 2, 1)).toBe(0);
    expect(neighborId([5, 9, 2], 5, -1)).toBe(0);
    expect(neighborId([5, 9, 2], 7, 1)).toBe(0);
  });
});
