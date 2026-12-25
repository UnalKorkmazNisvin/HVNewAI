// FactSheet okumasını, belgeyle karşılaştırılmış referans satırlarla karşılaştırır: eksik, yanlış ve belgede
// karşılığı olmayan satırları yazar. Model ya da talimat (uFactsheetPrompt) değiştiğinde çalıştırılır.
//
//   node compare.mjs 1017 [1018 ...] --server NISWIN52\MSSQLSERVER01   öneriler veritabanından okunur (yalnızca okur)
//   node compare.mjs okuma.json                                         önerinin Content JSON'u dosyadan okunur
//
//   --server  yoksa HV_TEST_SQL_SERVER, o da yoksa "." kullanılır; veritabanı HAPPYCORES, Windows doğrulaması
//   --trust   sqlcmd -C (sunucu sertifikası güvenilir değilse)
//   --all     yalnızca metinde kalan değerleri ve bölünmüş / birleşmiş satırları da yazar
//
// Çıkış kodu: 0 eksik ve yanlış yok, 1 var, 2 karşılaştırılamadı. Paket kurulumu gerekmez.
import { execFileSync } from 'node:child_process';
import { mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const C_REFERENCES = join(dirname(fileURLToPath(import.meta.url)), 'references');
const C_DATABASE = 'HAPPYCORES';
const C_MIN_SCORE = 0.6; // iki satırın aynı tesisi anlattığı en düşük puan
const C_MIN_COVERAGE = 0.8; // adın bu kadarı başka satırın metnindeyse satır orada sayılır
const C_OTHER_PAGE = 0.9; // aynı tesis belgenin iki uzak sayfasında geçebilir
const C_MIN_PARTS = 2; // referans satırının en az bu kadar parçası ayrı satır olmuşsa satır okunmuş sayılır
const C_NUMBERS = ['Quantity', 'Area', 'Capacity', 'AgeFrom', 'AgeTo'];
const C_ROOM_SECTION = 2;
const C_TIMES = ['TimeFrom', 'TimeTo'];
const C_DATES = ['DateFrom', 'DateTo'];
const C_CODES = ['FeeType', 'Reservation'];
const C_CODE_TEXTS = {
  FeeType: ['not stated', 'free', 'extra charge', 'conditional'],
  Reservation: ['not stated', 'not needed', 'required'],
};
const C_STOP_WORDS = new Set([
  'the',
  'of',
  'and',
  'for',
  'in',
  'at',
  'on',
  'to',
  'a',
  'an',
  'with',
  'service',
  'hotel',
]);
const C_SYNONYMS = {
  gym: 'fitness',
  elevator: 'lift',
  hammam: 'turkish',
  tv: 'television',
  wifi: 'internet',
  dart: 'darts',
};

// --- Metin ------------------------------------------------------------------------------------------------------

const fold = (AText) =>
  String(AText ?? '')
    .replace(/[ıİ]/g, 'i')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .replace(/wi-fi/g, 'wifi')
    .replace(/['’`]s?\b/g, ' ');

const stem = (AWord) => {
  const LWord =
    AWord.length > 4
      ? AWord.replace(/ies$/, 'y')
          .replace(/(ch|sh|x|ss)es$/, '$1')
          .replace(/([^s])s$/, '$1')
      : AWord;
  return C_SYNONYMS[LWord] ?? LWord;
};

const words = (AText) => (fold(AText).match(/[a-z0-9]+/g) ?? []).map(stem).filter((AWord) => !C_STOP_WORDS.has(AWord));

const digits = (AText) => (fold(AText).match(/\d+/g) ?? []).join(',');

/** Az geçen sözcük ağır basar: "Lia Pool Bar" ile "Palm Pool Bar" ayrı satırlardır. */
function wordWeights(ATexts) {
  const LCounts = new Map();
  for (const LText of ATexts)
    for (const LWord of new Set(words(LText))) LCounts.set(LWord, (LCounts.get(LWord) ?? 0) + 1);
  return (AWord) => 1 / Math.sqrt(LCounts.get(AWord) ?? 1);
}

const weigh = (AWords, AWeight) => [...AWords].reduce((ASum, AWord) => ASum + AWeight(AWord), 0);

/** Referans satırı `aliases` ile başka okumalarda görülen adlarını da taşıyabilir. */
const rowSimilarity = (AWant, AGot, AWeight) =>
  Math.max(...[AWant.name, ...(AWant.aliases ?? [])].map((AName) => similarity(AName, AGot.name, AWeight)));

const withoutBrackets = (AText) =>
  String(AText ?? '')
    .replace(/\([^)]*\)/g, ' ')
    .trim() || AText;

/** Parantez içi ayrıntı ("Shops (jewellery, leather)") eşleşmeyi bozmaz. */
const similarity = (ALeft, ARight, AWeight) =>
  Math.max(
    nameSimilarity(ALeft, ARight, AWeight),
    nameSimilarity(withoutBrackets(ALeft), withoutBrackets(ARight), AWeight) * 0.95,
  );

function nameSimilarity(ALeft, ARight, AWeight) {
  const LLeft = new Set(words(ALeft));
  const LRight = new Set(words(ARight));
  if (!LLeft.size || !LRight.size) return 0;
  // "Hair dryer" / "Hairdryer"
  if ([...LLeft].join('') === [...LRight].join('')) return 1;
  const LCommon = [...LLeft].filter((AWord) => LRight.has(AWord));
  const LScore = (2 * weigh(LCommon, AWeight)) / (weigh(LLeft, AWeight) + weigh(LRight, AWeight));
  return digits(ALeft) === digits(ARight) ? LScore : LScore * 0.6;
}

/** Adın sözcüklerinin ne kadarı metinlerde geçiyor (0..1). */
function coverage(AName, ATexts, AWeight) {
  const LName = new Set(words(AName));
  const LTexts = new Set(ATexts.flatMap(words));
  return LName.size
    ? weigh(
        [...LName].filter((AWord) => LTexts.has(AWord)),
        AWeight,
      ) / weigh(LName, AWeight)
    : 0;
}

// --- Satırlar ---------------------------------------------------------------------------------------------------

const number = (AText) => {
  const LValue = Number.parseFloat(String(AText ?? '').replace(',', '.'));
  return Number.isNaN(LValue) ? null : LValue;
};

const time = (AText) => (AText ? String(AText).slice(0, 5).replace('24:00', '00:00') : '');

const textOf = (ARow) => [ARow.name, ARow.condition].join(' ; ');

const fromReading = (AItem) => ({
  ...AItem,
  page: Number(AItem.PageNo) || 0,
  section: AItem.Section,
  name: AItem.ItemName,
  condition: AItem.Condition,
});

/** Tesisin yeri: koşulun başında adı geçen oteller. null: yazılmamış, []: bütün otellerin. */
function placeOf(ARow, AHotels) {
  if (ARow.place) return ARow.place;
  const LFirst = fold(String(ARow.condition ?? '').split(';')[0]);
  if (/^shared by all/.test(LFirst)) return [];
  const LFound = AHotels.filter((AHotel) => LFirst.includes(fold(AHotel)));
  return LFound.length ? LFound : null;
}

const hasNumber = (AText, AValue) =>
  (
    String(AText)
      .replace(/(\d),(?=\d)/g, '$1.')
      .match(/\d+(\.\d+)?/g) ?? []
  ).some((AItem) => Number(AItem) === AValue);

const hasTime = (AText, AValue) =>
  (String(AText).match(/\b\d{1,2}[:.]\d{2}\b/g) ?? []).some(
    (AItem) => time(AItem.replace('.', ':').padStart(5, '0')) === AValue,
  );

/** Eşleşen iki satırın alan farkları. AInText: değer alanda değil, satırın metninde. */
function differences(AExpected, AFound, AReference, AHotel) {
  const LResult = [];
  const LOpen = new Set(AExpected.open ?? []);
  const LFoundText = textOf(AFound);
  const LExpectedText = textOf(AExpected);
  const add = (AKind, AField, AWant, AGot) => LResult.push({ kind: AKind, field: AField, want: AWant, got: AGot });
  const compare = (AField, AWant, AGot, AIsIn) => {
    if (LOpen.has(AField) || AWant === AGot) return;
    if (AWant === null || AWant === '') add(AIsIn(LExpectedText, AGot) ? 'text' : 'unsupported', AField, 'empty', AGot);
    else if (AGot === null || AGot === '') add(AIsIn(LFoundText, AWant) ? 'text' : 'absent', AField, AWant, 'empty');
    else add('wrong', AField, AWant, AGot);
  };
  for (const LField of C_NUMBERS) compare(LField, number(AExpected[LField]), number(AFound[LField]), hasNumber);
  for (const LField of C_TIMES) compare(LField, time(AExpected[LField]), time(AFound[LField]), hasTime);
  // Belgenin geçerlilik dönemi satıra yazılmışsa tek fark olarak sayılır.
  const LPeriod = C_DATES.map((AField) => AReference.document[AField]).join(' - ');
  if (!AExpected.DateFrom && !AExpected.DateTo && [AFound.DateFrom, AFound.DateTo].join(' - ') === LPeriod)
    add('period', 'DateFrom, DateTo', 'empty', LPeriod);
  else for (const LField of C_DATES) compare(LField, AExpected[LField] ?? '', AFound[LField] ?? '', () => false);
  // Tek derinlik basılıysa DepthFrom, DepthTo ya da ikisi birden dolu olabilir.
  const depths = (ARow) =>
    [...new Set([number(ARow.DepthFrom), number(ARow.DepthTo)].filter((AValue) => AValue !== null))].join('-');
  compare('Depth', depths(AExpected), depths(AFound), (AText, AValue) => hasNumber(AText, Number(AValue)));
  for (const LField of C_CODES) {
    const LWant = AExpected[LField] ?? 0;
    const LGot = AFound[LField] ?? 0;
    const LTexts = C_CODE_TEXTS[LField];
    if (!LOpen.has(LField) && LWant !== LGot)
      add(LWant === 0 ? 'unsupported' : LGot === 0 ? 'absent' : 'wrong', LField, LTexts[LWant], LTexts[LGot]);
  }
  const LWant = placeOf(AExpected, AReference.hotels);
  const LGot = placeOf(AFound, AReference.hotels);
  const show = (APlace) => (APlace === null ? 'not written' : APlace.length ? APlace.join(' and ') : 'all hotels');
  if (AReference.hotels.length > 1 && LWant?.length) {
    const LIsOwn = LWant.includes(AHotel);
    const LIsRight = LGot === null ? LIsOwn : LGot.some((AName) => LWant.includes(AName));
    if (!LIsRight) add(LGot === null ? 'absent' : 'wrong', 'Place', show(LWant), show(LGot));
  }
  return LResult;
}

/** En yüksek puanlı çiftten başlayarak bire bir eşleme. */
function match(AExpected, AFound, AScore) {
  const LPairs = [];
  AExpected.forEach((AWant, AWantIndex) =>
    AFound.forEach((AGot, AGotIndex) => {
      const LScore = AScore(AWant, AGot);
      if (LScore >= C_MIN_SCORE) LPairs.push([LScore, AWantIndex, AGotIndex]);
    }),
  );
  LPairs.sort((ALeft, ARight) => ARight[0] - ALeft[0] || ALeft[1] - ARight[1] || ALeft[2] - ARight[2]);
  const LWants = new Map();
  const LGots = new Set();
  for (const [, LWant, LGot] of LPairs)
    if (!LWants.has(LWant) && !LGots.has(LGot)) {
      LWants.set(LWant, LGot);
      LGots.add(LGot);
    }
  return {
    pairs: [...LWants]
      .sort((ALeft, ARight) => ALeft[0] - ARight[0])
      .map(([AWant, AGot]) => [AExpected[AWant], AFound[AGot]]),
    missing: AExpected.filter((_, AIndex) => !LWants.has(AIndex)),
    extra: AFound.filter((_, AIndex) => !LGots.has(AIndex)),
  };
}

function itemScore(AWant, AGot, AWeight, AReference, AHotel) {
  if (Math.abs(AWant.page - AGot.page) > 1) return rowSimilarity(AWant, AGot, AWeight) * C_OTHER_PAGE;
  let LScore = rowSimilarity(AWant, AGot, AWeight);
  if (LScore < 0.4) return 0;
  if (AWant.page === AGot.page) LScore += 0.05;
  if (AWant.section === AGot.section) LScore += 0.05;
  for (const LField of [...C_TIMES, ...C_DATES])
    if (AWant[LField] && AGot[LField]) LScore += time(AWant[LField]) === time(AGot[LField]) ? 0.05 : -0.05;
  for (const LField of ['Area', 'Capacity', 'AgeFrom'])
    if (AWant[LField] && AGot[LField]) LScore += number(AWant[LField]) === number(AGot[LField]) ? 0.05 : -0.05;
  if (differences(AWant, AGot, AReference, AHotel).some((AItem) => AItem.field === 'Place')) LScore -= 0.1;
  return LScore;
}

// --- Karşılaştırma ----------------------------------------------------------------------------------------------

function compareReading(AReference, AReading) {
  const LHotel =
    AReference.hotels.find((AName) => fold(AName) === fold(AReading.document?.HotelName)) ?? AReference.hotel;
  const LIsReferenceHotel = LHotel === AReference.hotel;
  // Aynı belgenin başka oteli okunduysa yalnızca ortak ve yeri yazılı satırlar karşılaştırılır.
  const LExpected = AReference.items.filter((AItem) => LIsReferenceHotel || !AItem.ownOnly);
  const LFound = (AReading.items ?? []).map(fromReading);
  const LWeight = wordWeights([...LExpected, ...LFound].map((ARow) => ARow.name));
  const LMatch = match(LExpected, LFound, (AWant, AGot) => itemScore(AWant, AGot, LWeight, AReference, LHotel));
  const near = (ARow, ARows) => ARows.filter((AOther) => Math.abs(AOther.page - ARow.page) <= 1);
  const isIn = (ARow, ARows) => coverage(ARow.name, near(ARow, ARows).map(textOf), LWeight) >= C_MIN_COVERAGE;
  const isInOne = (ARow, ARows) =>
    near(ARow, ARows).some((AOther) => coverage(ARow.name, [textOf(AOther)], LWeight) >= C_MIN_COVERAGE);
  // Eksik satırın bilgisi bir satırın metninde ya da eşleşmeyen satırlara bölünmüş olabilir.
  const partsOf = (ARow) => near(ARow, LMatch.extra).filter((AOther) => isInOne(AOther, [ARow]));
  const LMerged = LMatch.missing.filter(
    (ARow) => isInOne(ARow, LFound) || isIn(ARow, LMatch.extra) || partsOf(ARow).length >= C_MIN_PARTS,
  );
  const LSplit = LMatch.extra.filter((ARow) => isInOne(ARow, LExpected));
  // Başka oteli anlatan okumada o otelin kendi satırlarının (oda özellikleri, yapım yılı ...) referansı yoktur.
  const LOwnOnly = LIsReferenceHotel ? [] : AReference.items.filter((AItem) => AItem.ownOnly);
  const isOwn = (ARow) =>
    !LIsReferenceHotel &&
    (ARow.section === C_ROOM_SECTION ||
      LOwnOnly.some((AItem) => similarity(AItem.name, ARow.name, LWeight) >= C_MIN_SCORE));
  const LExtra = LMatch.extra.filter((ARow) => !LSplit.includes(ARow));
  const LRooms = LIsReferenceHotel ? compareRooms(AReference, AReading) : [];
  return {
    hotel: LHotel,
    expected: LExpected.length,
    found: LFound.length,
    matched: LMatch.pairs.length,
    document: LIsReferenceHotel ? compareDocument(AReference, AReading) : [],
    rooms: LRooms,
    missing: LMatch.missing.filter((ARow) => !LMerged.includes(ARow)),
    merged: LMerged,
    extra: LExtra.filter((ARow) => !isOwn(ARow)),
    own: LExtra.filter(isOwn).length,
    split: LSplit,
    values: LMatch.pairs.flatMap(([AWant, AGot]) =>
      differences(AWant, AGot, AReference, LHotel).map((AItem) => ({ ...AItem, row: AWant, foundName: AGot.name })),
    ),
  };
}

const compareDocument = (AReference, AReading) =>
  Object.entries(AReference.document)
    .filter(([AField, AValue]) => fold(AValue).trim() !== fold(AReading.document?.[AField]).trim())
    .map(([AField, AValue]) => `${AField}: expected ${AValue}, found ${AReading.document?.[AField] || 'empty'}`);

function compareRooms(AReference, AReading) {
  const LFields = ['RoomCount', 'Area', 'MaxPax'];
  const LFound = AReading.rooms ?? [];
  const LWeight = wordWeights([...AReference.rooms, ...LFound].map((ARoom) => ARoom.RoomName));
  const LMatch = match(AReference.rooms, LFound, (AWant, AGot) =>
    LFields.reduce(
      (ASum, AField) => ASum + (number(AWant[AField]) === number(AGot[AField]) ? 0.05 : 0),
      similarity(AWant.RoomName, AGot.RoomName, LWeight),
    ),
  );
  return [
    ...LMatch.missing.map((ARoom) => `missing room: ${ARoom.RoomName}`),
    ...LMatch.extra.map((ARoom) => `room not in the reference: ${ARoom.RoomName}`),
    ...LMatch.pairs.flatMap(([AWant, AGot]) =>
      LFields.filter((AField) => number(AWant[AField]) !== number(AGot[AField])).map(
        (AField) =>
          `${AWant.RoomName}: ${AField} expected ${AWant[AField] ?? 'empty'}, found ${AGot[AField] || 'empty'}`,
      ),
    ),
  ];
}

// --- Kaynaklar --------------------------------------------------------------------------------------------------

/** Öneri, konsol kodlamasından etkilenmemek için Base64 (UTF-16) olarak okunur. */
function readProposal(AProposalID, AOptions) {
  const LFolder = mkdtempSync(join(tmpdir(), 'hvfactsheet-'));
  try {
    const LFile = join(LFolder, 'proposal.sql');
    writeFileSync(
      LFile,
      `SET NOCOUNT ON;
SELECT CAST(N'' AS xml).value('xs:base64Binary(xs:hexBinary(sql:column("T.Bytes")))', 'varchar(max)')
FROM (SELECT CAST((SELECT P.ProposalID, P.Model, P.InputTokens, P.OutputTokens, P.DurationMs,
                          JSON_QUERY(P.Content) AS Content
                   FROM [common].[HotelFactsheetProposals] AS P
                   WHERE P.ProposalID = ${AProposalID}
                   FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) AS varbinary(max)) AS Bytes) AS T;
`,
    );
    const LArguments = ['-S', AOptions.server, '-d', C_DATABASE, '-E', '-b', '-I', '-y', '0', '-i', LFile];
    if (AOptions.trust) LArguments.push('-C');
    const LText = execFileSync('sqlcmd', LArguments, { encoding: 'latin1', maxBuffer: 64 * 1024 * 1024 });
    const LBase64 = LText.replace(/\s+/g, '');
    if (!LBase64 || LBase64 === 'NULL') throw new Error(`Proposal ${AProposalID} was not found.`);
    return JSON.parse(Buffer.from(LBase64, 'base64').toString('utf16le'));
  } finally {
    rmSync(LFolder, { recursive: true, force: true });
  }
}

function readFile(AFile) {
  const LJson = JSON.parse(readFileSync(AFile, 'utf8').replace(/^\uFEFF/, ''));
  return LJson.Content ? LJson : { Content: LJson };
}

const readReferences = () =>
  readdirSync(C_REFERENCES)
    .filter((AName) => AName.endsWith('.json'))
    .map((AName) => JSON.parse(readFileSync(join(C_REFERENCES, AName), 'utf8')));

/** Okunan belgenin referansı: otel adı ve sezonu aynı olan. */
const findReference = (AReferences, ADocument) =>
  AReferences.find(
    (AItem) =>
      AItem.hotels.some((AName) => fold(AName) === fold(ADocument?.HotelName)) &&
      AItem.document.SeasonYear === ADocument?.SeasonYear &&
      AItem.document.SeasonKind === ADocument?.SeasonKind,
  );

// --- Rapor ------------------------------------------------------------------------------------------------------

function report(ATitle, AResult, AIsAll) {
  const LBad = AResult.values.filter((AItem) => AItem.kind !== 'text');
  const list = (AName, ALines) => {
    if (ALines.length) console.log(`\n${AName} (${ALines.length})\n${ALines.map((ALine) => `  ${ALine}`).join('\n')}`);
  };
  const rowText = (ARow) => `p.${ARow.page} s.${ARow.section} ${ARow.name}`;
  const valueText = (AItem) => `${rowText(AItem.row)}: ${AItem.field} expected ${AItem.want}, found ${AItem.got}`;
  const kind = (AKind) => AResult.values.filter((AItem) => AItem.kind === AKind).map(valueText);
  console.log(`\n=== ${ATitle}: ${AResult.hotel}`);
  list('Document and rooms', [...AResult.document, ...AResult.rooms]);
  list('Missing rows', AResult.missing.map(rowText));
  list('Wrong values', kind('wrong'));
  list('Values not read', kind('absent'));
  list('Values without support in the reference', kind('unsupported'));
  const LPeriods = AResult.values.filter((AItem) => AItem.kind === 'period').map((AItem) => rowText(AItem.row));
  if (LPeriods.length && !AIsAll)
    console.log(`\nDocument period repeated in ${LPeriods.length} rows, e.g. ${LPeriods[0]}`);
  else list('Document period repeated in the row', LPeriods);
  list(
    'Rows without a counterpart (invented, or missing in the reference: check the document)',
    AResult.extra.map(rowText),
  );
  if (AIsAll) {
    list('Values only in the text of the row', kind('text'));
    list('Reference rows found inside other rows', AResult.merged.map(rowText));
    list('Rows that are part of a reference row', AResult.split.map(rowText));
  }
  const count = (AKind) => LBad.filter((AItem) => AItem.kind === AKind).length;
  console.log(
    `\n${AResult.matched} of ${AResult.expected} reference rows matched, ${AResult.merged.length} inside other rows, ` +
      `${AResult.missing.length} missing; ${count('wrong')} wrong, ${count('absent')} not read, ` +
      `${count('unsupported') + count('period')} unsupported values; ${AResult.found} rows read, ` +
      `${AResult.extra.length} without a counterpart, ${AResult.own} of this hotel not checked; document and rooms: ${AResult.document.length + AResult.rooms.length} differences`,
  );
  return AResult.missing.length + LBad.length + AResult.document.length + AResult.rooms.length === 0;
}

function parseArguments(AArguments) {
  const LOptions = { server: process.env.HV_TEST_SQL_SERVER || '.', trust: false, all: false, sources: [] };
  const LRest = [...AArguments];
  while (LRest.length) {
    const LItem = LRest.shift();
    if (LItem === '--server') LOptions.server = LRest.shift() ?? '';
    else if (LItem === '--trust') LOptions.trust = true;
    else if (LItem === '--all') LOptions.all = true;
    else if (/^\d+$/.test(LItem) || LItem.endsWith('.json')) LOptions.sources.push(LItem);
    else throw new Error(`Unknown argument: ${LItem}`);
  }
  if (!LOptions.sources.length || !LOptions.server)
    throw new Error('Usage: node compare.mjs <ProposalID | file.json> [...] [--server NAME] [--trust] [--all]');
  return LOptions;
}

try {
  const LOptions = parseArguments(process.argv.slice(2));
  const LReferences = readReferences();
  let LIsClean = true;
  for (const LSource of LOptions.sources) {
    const LReading = /^\d+$/.test(LSource) ? readProposal(LSource, LOptions) : readFile(LSource);
    const LReference = findReference(LReferences, LReading.Content?.document);
    if (!LReference)
      throw new Error(`${LSource}: there is no reference for "${LReading.Content?.document?.HotelName}".`);
    const LModel = LReading.Model
      ? ` (${LReading.Model}, tokens ${LReading.InputTokens} / ${LReading.OutputTokens}, ${Math.round(LReading.DurationMs / 1000)} s)`
      : '';
    LIsClean = report(`${LSource}${LModel}`, compareReading(LReference, LReading.Content), LOptions.all) && LIsClean;
  }
  process.exitCode = LIsClean ? 0 : 1;
} catch (LError) {
  console.error(LError.message);
  process.exitCode = 2;
}
