// Masaüstünün kullandığı CaptionID'leri web ve mobile taşır. Masaüstü bir metni bileşenin Tag değeriyle (CaptionID)
// çevirir; DFM'deki İngilizce metin caption kaydının İngilizcesiyle aynı olmak zorunda değildir
// (ör. "Is default" -> 10652 "Default"). Web ve mobil metni İngilizcesiyle aradığı için bu eşleme gerekir.
//
// Kaynak: HVDesktop/Source altındaki .dfm (Tag + Caption / TextHint) ve .pas (TLocalizer.Caption(C_..., 'metin')).
// Çıktı : HVWeb/src/lib/captionIds.ts, HVMobile/Source/Core/uMobileCaptionIds.pas (elle değiştirilmez).
// Çalıştırma (masaüstünde Tag değişince): cd HVWeb && npm run captions
import { readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const C_ROOT = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const C_DESKTOP = join(C_ROOT, 'HVDesktop', 'Source');
const C_MIN_CAPTION_ID = 10000;

// Masaüstünde aynı İngilizce metinle bulunmayan web / mobil metinleri.
const C_EXTRA = {
  choose: 10884, // Select
  'other languages': 10194, // Languages Details
  'contact details': 18553, // Communication Details
  'confirm new password': 10992, // New password again
  'loading…': 23713, // Loading...
  'delete this record?': 20882,
};

const normalize = (AText) => AText.replace(/&/g, '').replace(/\s+/g, ' ').trim().toLowerCase();

/** "IsDefault" -> "Is default" (web fieldLabel, mobil FieldLabel ile aynı kural; anahtar zaten küçük harf). */
const fieldLabel = (AName) => AName.replace(/([a-z0-9])([A-Z])/g, '$1 $2').replace(/([A-Z]+)([A-Z][a-z])/g, '$1 $2');

function files(AFolder, AExtension) {
  return readdirSync(AFolder, { withFileTypes: true })
    .sort((A, B) => (A.name < B.name ? -1 : 1))
    .flatMap((E) => {
      if (E.isDirectory()) return E.name.startsWith('__') ? [] : files(join(AFolder, E.name), AExtension);
      return E.name.toLowerCase().endsWith(AExtension) ? [join(AFolder, E.name)] : [];
    });
}

/** DFM metni: 'abc'#231'd'; birden çok satıra bölünen (+ ile biten) uzun metinler alınmaz. */
function dfmText(AValue) {
  if (AValue.endsWith('+') || AValue === '') return '';
  return [...AValue.matchAll(/'((?:[^']|'')*)'|#(\d+)/g)]
    .map((M) => (M[1] !== undefined ? M[1].replace(/''/g, "'") : String.fromCharCode(Number(M[2]))))
    .join('');
}

const captions = new Map(); // metin -> (CaptionID -> kullanım sayısı)
const fields = new Map(); // bileşen adından türetilen alan başlığı -> aynısı

function count(AMap, AText, AId) {
  const LKey = normalize(AText);
  if (LKey === '' || LKey.includes('%') || !(AId >= C_MIN_CAPTION_ID)) return;
  const LIds = AMap.get(LKey) ?? new Map();
  LIds.set(AId, (LIds.get(AId) ?? 0) + 1);
  AMap.set(LKey, LIds);
}

for (const LFile of files(C_DESKTOP, '.dfm')) {
  const LStack = [];
  for (const LRaw of readFileSync(LFile, 'latin1').split(/\r?\n/)) {
    const LLine = LRaw.trim();
    const LObject = /^(?:object|inherited|inline)\b\s*(\w*)/.exec(LLine);
    if (LObject) {
      LStack.push({ name: LObject[1], tag: 0, texts: [] });
    } else if (LLine === 'end' && LStack.length > 0) {
      const LItem = LStack.pop();
      // Formun Tag'i FormID, lkp alanlarınınki kayıt numarasıdır (uLocalizer).
      if (LStack.length > 0 && !LItem.name.startsWith('lkp')) {
        LItem.texts.forEach((T) => count(captions, T, LItem.tag));
        const LField = /^(?:lbl|chk)([A-Z]\w*)$/.exec(LItem.name);
        if (LField) count(fields, fieldLabel(LField[1]), LItem.tag);
      }
    } else if (LStack.length > 0) {
      const LProperty = /^(Tag|Caption|TextHint) = (.*)$/.exec(LLine);
      if (LProperty?.[1] === 'Tag') LStack.at(-1).tag = Number(LProperty[2]);
      else if (LProperty) LStack.at(-1).texts.push(dfmText(LProperty[2]));
    }
  }
}

const sources = files(C_DESKTOP, '.pas').map((F) => readFileSync(F, 'utf8'));
const constants = (AText) => new Map([...AText.matchAll(/\b(C_\w+)\s*=\s*(\d+)\s*;/g)].map((M) => [M[1], Number(M[2])]));
const shared = constants(sources.find((S) => /^\W*unit uCaptionIds;/.test(S)) ?? '');
for (const LSource of sources) {
  const LLocal = constants(LSource);
  for (const M of LSource.matchAll(/TLocalizer\.Caption\((C_\w+),\s*'((?:[^']|'')*)'\)/g)) {
    count(captions, M[2].replace(/''/g, "'"), LLocal.get(M[1]) ?? shared.get(M[1]) ?? 0);
  }
}

/** En çok kullanılan numara; eşitlikte küçük olan. */
const best = (AIds) => [...AIds].sort((A, B) => B[1] - A[1] || A[0] - B[0])[0][0];

const result = new Map();
for (const [K, V] of fields) result.set(K, best(V));
for (const [K, V] of captions) result.set(K, best(V));
for (const [K, V] of Object.entries(C_EXTRA)) result.set(K, V);
const rows = [...result].sort((A, B) => (A[0] < B[0] ? -1 : 1));
if (rows.length < 100) throw new Error(`Only ${rows.length} captions found; is ${C_DESKTOP} complete?`);

const C_NOTE = 'HVWeb/scripts/gen-caption-ids.mjs üretir (npm run captions); elle değiştirmeyin.';
writeFileSync(
  join(C_ROOT, 'HVWeb', 'src', 'lib', 'captionIds.ts'),
  `// ${C_NOTE}\n// Masaüstünde bu İngilizce metin için kullanılan CaptionID (anahtar küçük harf).\n` +
    'export const C_CAPTION_IDS: Readonly<Record<string, number>> = {\n' +
    rows.map(([K, V]) => `  ${JSON.stringify(K)}: ${V},\n`).join('') +
    '};\n',
);

const pascal = [
  'unit uMobileCaptionIds;',
  '',
  `// ${C_NOTE}`,
  '// Masaüstünde bu İngilizce metin için kullanılan CaptionID (anahtar küçük harf).',
  '',
  'interface',
  '',
  'type',
  '  TCaptionAlias = record',
  '    Key: string;',
  '    CaptionID: Integer;',
  '  end;',
  '',
  'const',
  `  C_CAPTION_ALIASES: array[0..${rows.length - 1}] of TCaptionAlias = (`,
  ...rows.map(([K, V], I) => `    (Key: '${K.replace(/'/g, "''")}'; CaptionID: ${V})${I < rows.length - 1 ? ',' : ''}`),
  '  );',
  '',
  'implementation',
  '',
  'end.',
  '',
];
writeFileSync(join(C_ROOT, 'HVMobile', 'Source', 'Core', 'uMobileCaptionIds.pas'), '\uFEFF' + pascal.join('\r\n'));
console.log(`captions: ${rows.length} texts`);
