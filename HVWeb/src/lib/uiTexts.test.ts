import { describe, expect, it } from 'vitest';
import { parseUiTexts, uiText } from './uiTexts';

describe('uiTexts', () => {
  const LSet = {
    items: [
      [10914, 1003, 0, 0, 'Level', 'Seviye', '', ''],
      [10910, 1003, 0, 0, 'Category', 'Kategori', '', ''],
      [10782, 1003, 0, 0, 'Level', 'Düzey', '', ''],
      [11649, 1003, 0, 0, '&Level', 'Se&viye', '', ''],
      [20001, 1005, 0, 0, 'Code', 'Mesaj', '', ''],
      [20002, 1003, 0, 0, 'Code', '', '', ''],
    ],
  };

  it('translates English labels to the user language, lowest caption id wins', () => {
    const LTexts = parseUiTexts(LSet);
    expect(uiText(LTexts, 'Category')).toBe('Kategori');
    expect(uiText(LTexts, 'Level')).toBe('Düzey');
    expect(uiText(LTexts, 'level')).toBe('Düzey');
  });

  it('uses messages only when no label has the text, keeps English without a translation', () => {
    const LTexts = parseUiTexts({ items: [...LSet.items, [20003, 1005, 0, 0, 'Category', 'Mesaj', '', '']] });
    expect(uiText(LTexts, 'Category')).toBe('Kategori');
    expect(uiText(LTexts, 'Code')).toBe('Mesaj');
    expect(uiText(LTexts, 'Record Id')).toBe('Record Id');
    expect(uiText(parseUiTexts(null), 'Category')).toBe('Category');
  });

  it('translates the word before a parenthesised suffix such as the language code', () => {
    const LTexts = parseUiTexts({ items: [[10587, 1003, 0, 0, 'Name', 'İsim', '', ''], [23676, 1003, 0, 0, 'Hint', 'İpucu', '', '']] });
    expect(uiText(LTexts, 'Name (EN)')).toBe('İsim (EN)');
    expect(uiText(LTexts, 'Hint (TR)')).toBe('İpucu (TR)');
    expect(uiText(LTexts, 'Code (EN)')).toBe('Code (EN)');
  });
});
