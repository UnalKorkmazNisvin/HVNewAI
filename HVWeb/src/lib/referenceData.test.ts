import { describe, expect, it } from 'vitest';
import { labelSetItems, parseActiveLanguages, parseLabelSets, parseTexts, textsToJson } from './referenceData';

describe('referenceData', () => {
  it('label sets: grouped by set name (case-insensitive), user name preferred, several sets joined', () => {
    const LSets = parseLabelSets([
      { GroupName: 'Gender', CaptionID: 1, CaptionCode: 'M', CaptionName: 'Male', CaptionUser: 'Erkek' },
      { GroupName: 'Gender', CaptionID: 2, CaptionCode: 'F', CaptionName: 'Female', CaptionUser: '' },
      { GroupName: 'PaxTypes', CaptionID: 3, CaptionName: 'Adult' },
      { GroupName: '', CaptionID: 4 },
    ]);
    expect(labelSetItems(LSets, 'gender').map((I) => I.name)).toEqual(['Erkek', 'Female']);
    expect(labelSetItems(LSets, 'Gender, PaxTypes').map((I) => I.captionId)).toEqual([1, 2, 3]);
    expect(labelSetItems(LSets, 'Unknown')).toEqual([]);
  });

  it('active languages: Level 1 only, ordered by TransferOrder, code upper-cased', () => {
    const LLangs = parseActiveLanguages([
      { GeographicCode: 'de', NameEN: 'German', Level: 1, TransferOrder: 3 },
      { GeographicCode: 'EN', NameEN: 'English', Level: 1, TransferOrder: 1 },
      { GeographicCode: 'RU', NameEN: 'Russian', Level: 0, TransferOrder: 2 },
      { GeographicCode: 'TR', NameUser: 'Türkçe', Level: 1, TransferOrder: 1 },
    ]);
    expect(LLangs.map((L) => L.code)).toEqual(['EN', 'TR', 'DE']);
    expect(LLangs[1].name).toBe('Türkçe');
  });

  it('texts: read {"names":[...]} and write an array for every allowed language', () => {
    const LTexts = parseTexts('{"names":[{"code":"de","name":"Frühstück"},{"code":"EN","name":"Breakfast"}]}');
    expect(LTexts.get('DE')).toBe('Frühstück');
    expect(parseTexts('not json').size).toBe(0);
    expect(parseTexts(null).size).toBe(0);
    const LJson = textsToJson([{ code: 'EN', name: '' }, { code: 'DE', name: '' }, { code: 'FR', name: '' }], LTexts);
    expect(JSON.parse(LJson)).toEqual([{ code: 'EN', name: 'Breakfast' }, { code: 'DE', name: 'Frühstück' }, { code: 'FR', name: '' }]);
  });
});
