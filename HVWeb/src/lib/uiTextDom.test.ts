import { afterEach, describe, expect, it } from 'vitest';
import { startUiTextTranslation } from './uiTextDom';

const LTexts = new Map([
  ['save', 'Kaydet'],
  ['code', 'Kod'],
  ['search', 'Arama'],
]);

describe('uiTextDom', () => {
  afterEach(() => {
    document.body.innerHTML = '';
  });

  it('translates static texts and attributes but not table data or translate="no"', () => {
    document.body.innerHTML =
      '<button> Save </button><label>Code:</label><input placeholder="Search">' +
      '<table><tbody><tr><td>Save</td></tr></tbody></table><span translate="no">Code</span>';
    const LStop = startUiTextTranslation(document.body, LTexts);
    expect(document.querySelector('button')!.textContent).toBe(' Kaydet ');
    expect(document.querySelector('label')!.textContent).toBe('Kod:');
    expect(document.querySelector('input')!.getAttribute('placeholder')).toBe('Arama');
    expect(document.querySelector('td')!.textContent).toBe('Save');
    expect(document.querySelector('span')!.textContent).toBe('Code');
    LStop();
    expect(document.querySelector('button')!.textContent).toBe(' Save ');
    expect(document.querySelector('input')!.getAttribute('placeholder')).toBe('Search');
  });

  it('translates the empty table message although it is in the table body', async () => {
    const LStop = startUiTextTranslation(document.body, new Map([['no records.', 'Kayıt yok.']]));
    const LTable = document.createElement('table');
    LTable.innerHTML = '<tbody></tbody>';
    document.body.appendChild(LTable);
    await Promise.resolve();
    const LRow = document.createElement('tr');
    LRow.innerHTML = '<td class="empty" colspan="3">No records.</td><td>No records.</td>';
    LTable.querySelector('tbody')!.appendChild(LRow);
    await Promise.resolve();
    expect([...LTable.querySelectorAll('td')].map((C) => C.textContent)).toEqual(['Kayıt yok.', 'No records.']);
    LStop();
  });

  it('translates texts added or changed later', async () => {
    const LStop = startUiTextTranslation(document.body, LTexts);
    const LButton = document.createElement('button');
    LButton.textContent = 'Save';
    document.body.appendChild(LButton);
    await Promise.resolve();
    expect(LButton.textContent).toBe('Kaydet');
    LButton.firstChild!.nodeValue = 'Code';
    await Promise.resolve();
    expect(LButton.textContent).toBe('Kod');
    LStop();
  });
});
