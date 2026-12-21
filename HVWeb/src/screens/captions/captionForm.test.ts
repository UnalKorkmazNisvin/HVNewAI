import { describe, expect, it } from 'vitest';
import {
  buildCaptionBody,
  C_CAPTION_TYPE_LABEL,
  C_CAPTION_TYPE_MESSAGE,
  labelSetChoices,
  newValues,
  validateCaption,
  valuesFromItem,
} from './captionForm';

const LItem = {
  CaptionID: 12, CaptionType: 1003, NameEN: 'Save', NameTR: 'Kaydet', NameUser: '', HintEN: '', HintTR: '', HintUser: '',
  IconID: 7, Level: 2, GroupCode: 'BTN', Group: 3, Lines: 1, Order: 4, Category: 1, TruvaID: 0, ReferenceID: 501,
  LabelSets: 'Buttons, Common', Status: 1, IsGroup: false, IsDefault: true, IsSpecial: false,
  NamesJson: '{"names":[{"code":"DE","name":"Speichern"}]}',
};

describe('caption form', () => {
  it('reads the item and builds the body without user fields', () => {
    const LValues = valuesFromItem(LItem);
    expect(LValues.LabelSets).toEqual(['Buttons', 'Common']);
    expect(LValues.IsDefault).toBe(true);
    const LBody = buildCaptionBody(12, C_CAPTION_TYPE_LABEL, 'tr', LValues, null);
    expect(LBody).toMatchObject({ CaptionID: 12, Language: 'TR', LabelSets: 'Buttons,Common', ReferenceID: 501, Status: 1, Group: 3 });
    expect('NamesJson' in LBody).toBe(false);
    expect('UserID' in LBody).toBe(false);
  });

  it('never sends label sets for messages and adds language texts when edited', () => {
    const LBody = buildCaptionBody(0, C_CAPTION_TYPE_MESSAGE, 'EN', valuesFromItem(LItem), { names: '[]', hints: '[]' });
    expect(LBody.LabelSets).toBe('');
    expect(LBody.NamesJson).toBe('[]');
  });

  it('starts a new record from the last record of the group', () => {
    const LSource = { Group: 3, Lines: 1, Order: 4, IconID: 7, Level: 9, ReferenceID: 501 };
    const LLabel = newValues(C_CAPTION_TYPE_LABEL, { group: 3, lines: 1, source: LSource });
    expect(LLabel).toMatchObject({ Group: '3', Lines: '1', Order: '5', IconID: '7', Level: '0', ReferenceID: '501', Category: '1', Status: true });
    const LMessage = newValues(C_CAPTION_TYPE_MESSAGE, { group: -1, lines: -1, source: LSource });
    expect(LMessage).toMatchObject({ Group: '3', Lines: '1', Level: '9' });
    expect(newValues(C_CAPTION_TYPE_LABEL, { group: 2, lines: 0, source: null })).toMatchObject({ Group: '2', Order: '0', ReferenceID: '0' });
  });

  it('validates like the desktop form', () => {
    const LValues = valuesFromItem(LItem);
    expect(validateCaption(LValues, C_CAPTION_TYPE_LABEL)).toBe('');
    expect(validateCaption({ ...LValues, NameEN: ' ' }, C_CAPTION_TYPE_LABEL)).toMatch(/English name/);
    expect(validateCaption({ ...LValues, Level: '300' }, C_CAPTION_TYPE_LABEL)).toMatch(/Level must be/);
    expect(validateCaption({ ...LValues, Order: 'x' }, C_CAPTION_TYPE_LABEL)).toMatch(/Order must be/);
  });

  it('lists label set names alphabetically and keeps unknown names', () => {
    const LItems = [{ captionId: 1, code: '', name: 'Düğmeler', nameEn: 'Buttons', iconId: 0, order: 1 }, { captionId: 2, code: '', name: 'A', nameEn: 'Alpha', iconId: 0, order: 2 }];
    expect(labelSetChoices(LItems, ['Legacy', 'buttons'])).toEqual(['Alpha', 'Buttons', 'Legacy']);
  });
});
