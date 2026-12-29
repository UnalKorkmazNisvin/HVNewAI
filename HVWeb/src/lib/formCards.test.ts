import { describe, expect, it } from 'vitest';
// @ts-expect-error Node tipleri projede kurulu değil
import { readFileSync } from 'node:fs';
import { C_CARD_GROUPS, C_FORM_GLYPHS, C_NAME_GLYPHS, cardCountText, cardGlyphOf, groupCards } from './formCards';

// Masaüstü kaynakları proje kökünün dışında olduğu için Vite üzerinden değil diskten okunur (testler HVWeb'de çalışır).
const desktopCatalog: string = readFileSync('../HVDesktop/Source/Core/uSystemCatalog.pas', 'utf8');
const desktopTexts: string = readFileSync('../HVDesktop/Assets/Lang/tr.json', 'utf8');

// Masaüstü listesinin (uSystemCatalog.pas) satırları.
function desktopRows(AExpression: RegExp): string[][] {
  return [...desktopCatalog.matchAll(AExpression)].map((M) => M.slice(1));
}

describe('masaüstü ile aynı listeler', () => {
  it('form numarası simgeleri', () => {
    const LForms = desktopCatalog.slice(desktopCatalog.indexOf('// Formlar (modülün kartları)'), desktopCatalog.indexOf('C_NAME_GLYPHS: array'));
    const LDesktop = [...LForms.matchAll(/\(SystemID: (\d+); Glyph: #\$(\w+)\)/g)].map((M) => [M[1], M[2]]);
    expect(LDesktop.length).toBeGreaterThan(0);
    expect(Object.entries(C_FORM_GLYPHS).map(([K, G]) => [K, G.code]).sort()).toEqual(LDesktop.sort());
  });

  it('ada göre simgeler (sırası da)', () => {
    expect(C_NAME_GLYPHS.map((G) => [G.pattern, G.code])).toEqual(desktopRows(/\(Pattern: '([^']+)'; Glyph: #\$(\w+)\)/g));
  });

  it('gruplar ve Türkçeleri', () => {
    const LTexts = JSON.parse(desktopTexts.replace(/^\uFEFF/, '')) as Record<string, string>;
    const LWeb = Object.entries(C_CARD_GROUPS).flatMap(([M, LGroups]) =>
      LGroups.flatMap((G) => G.formIds.map((F) => [M, String(F), G.key, G.title])));
    expect(LWeb).toEqual(desktopRows(/\(ModuleID: (\d+); FormID: (\d+); TextKey: '([^']+)'; Title: '([^']+)'\)/g));
    for (const G of Object.values(C_CARD_GROUPS).flat()) expect(LTexts[G.key]).toBe(G.titleTR);
  });

  it('bir masaüstü simgesinin web karşılığı tektir', () => {
    const LIcons = new Map<string, string>();
    for (const G of [...Object.values(C_FORM_GLYPHS), ...C_NAME_GLYPHS]) {
      expect(LIcons.get(G.code) ?? G.icon).toBe(G.icon);
      LIcons.set(G.code, G.icon);
    }
  });
});

describe('cardGlyphOf', () => {
  it('numara, ad, ekran, varsayılan sırasıyla', () => {
    expect(cardGlyphOf(10240, 'Contract Monitor', 'contracts', 'document')).toBe('edit');
    expect(cardGlyphOf(1, 'Reservations Monitor', 'users', 'document')).toBe('eye');
    expect(cardGlyphOf(1, 'Something', 'USERS', 'document')).toBe('people');
    expect(cardGlyphOf(1, 'Something', '', 'document')).toBe('document');
  });

  it('özel sözcük önce gelir, sözcüğün parçası uymaz', () => {
    expect(cardGlyphOf(1, 'Hotel Mappings', '', 'document')).toBe('link');
    expect(cardGlyphOf(1, 'EDF & Giata Control', '', 'document')).toBe('link');
    expect(cardGlyphOf(1, 'Flight Companies', '', 'document')).toBe('briefcase');
    expect(cardGlyphOf(1, 'Hotel Rooms', '', 'document')).toBe('key');
    expect(cardGlyphOf(1, 'Monitoring', '', 'document')).toBe('document');
  });

  it('Otel modülünün bilinen formlarında simgeler birbirinden farklıdır', () => {
    const LIds = C_CARD_GROUPS[10135].flatMap((G) => G.formIds);
    expect(new Set(LIds.map((F) => C_FORM_GLYPHS[F].icon)).size).toBe(LIds.length);
  });
});

describe('groupCards', () => {
  const item = (formId: number, group = '') => ({ formId, group });
  const summary = (AModuleId: number, AItems: ReturnType<typeof item>[], ALanguage = 'TR') =>
    groupCards(AModuleId, AItems, ALanguage).map((S) => [S.title, S.items.map((I) => I.formId)]);

  it('Otel: kodda tanımlı gruplar başlıklardan önceliklidir, bilinmeyen form son grupta, boş grup yok', () => {
    const LItems = [item(10239, 'A'), item(10240, 'A'), item(99999, 'B'), item(10246, 'B')];
    expect(summary(10135, LItems, 'tr')).toEqual([['Kontrat', [10240, 10239]], ['Araçlar', [10246, 99999]]]);
    expect(summary(10135, LItems, 'EN')[0][0]).toBe('Contract');
  });

  it('çok başlıklı modül: başlıklar kayıt sırasıyla, başlıksız formlar başta', () => {
    const LItems = [item(1), item(2, 'Coğrafi'), item(3, 'Coğrafi'), item(4, 'Finansal'), item(5)];
    expect(summary(10133, LItems)).toEqual([['', [1, 5]], ['Coğrafi', [2, 3]], ['Finansal', [4]]]);
  });

  it('başlıksız ya da tek başlıklı modülde grup yok, menü sırası', () => {
    expect(summary(10133, [item(3), item(1), item(2)])).toEqual([['', [3, 1, 2]]]);
    expect(summary(10133, [item(3), item(1, 'Tek'), item(2, 'Tek')])).toEqual([['', [3, 1, 2]]]);
    expect(summary(10133, [])).toEqual([]);
  });
});

it('cardCountText: sıfır ve bilinmeyen sayı yazılmaz', () => {
  expect(['12', '0', '', undefined].map(cardCountText)).toEqual(['12', '', '', '']);
});
