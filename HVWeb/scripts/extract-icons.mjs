// Masaüstünün ikon paketini (HVDesktop/Assets/HVIcons.hvpack) web'in statik dosyalarına açar:
//   public/hv-icons/<IconID>.svg  ve  public/hv-icons/index.json (sıraya göre ikon adları).
// IconID ikonun paketteki sırasıdır (masaüstü TIconLibrary ile aynı). Paket değişmediyse bir şey yapmaz.
// Paket biçimi: başlık (Magic 'HVIC', sürüm 1, açık boyut, adet; 4'er bayt LE) + zlib gövde;
// gövdede her ikon: ad uzunluğu (2 bayt), ad (UTF-8), SVG uzunluğu (4 bayt), SVG (UTF-8).
import { existsSync, mkdirSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { inflateSync } from 'node:zlib';

const C_MAGIC = 0x43495648;
const C_VERSION = 1;
const C_ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const C_PACK = resolve(C_ROOT, '..', 'HVDesktop', 'Assets', 'HVIcons.hvpack');
const C_OUT = join(C_ROOT, 'public', 'hv-icons');
const C_INDEX = join(C_OUT, 'index.json');

function main() {
  if (!existsSync(C_PACK)) {
    console.warn(`[icons] ${C_PACK} not found; record icons will not be shown.`);
    return;
  }
  if (existsSync(C_INDEX) && statSync(C_INDEX).mtimeMs >= statSync(C_PACK).mtimeMs) return;
  const LPack = readFileSync(C_PACK);
  const LMagic = LPack.readUInt32LE(0);
  const LVersion = LPack.readUInt32LE(4);
  const LRawSize = LPack.readUInt32LE(8);
  const LCount = LPack.readUInt32LE(12);
  if (LMagic !== C_MAGIC || LVersion !== C_VERSION) throw new Error('Icon pack is not recognized or its version is not supported');
  const LRaw = inflateSync(LPack.subarray(16));
  if (LRaw.length !== LRawSize) throw new Error('Icon pack is corrupt (size)');
  mkdirSync(C_OUT, { recursive: true });
  const LNames = [];
  let LOffset = 0;
  for (let LIndex = 0; LIndex < LCount; LIndex++) {
    const LNameSize = LRaw.readUInt16LE(LOffset);
    LOffset += 2;
    const LName = LRaw.toString('utf8', LOffset, LOffset + LNameSize);
    LOffset += LNameSize;
    const LSvgSize = LRaw.readUInt32LE(LOffset);
    LOffset += 4;
    if (LOffset + LSvgSize > LRaw.length) throw new Error('Icon pack is corrupt (SVG)');
    writeFileSync(join(C_OUT, `${LIndex}.svg`), LRaw.subarray(LOffset, LOffset + LSvgSize));
    LOffset += LSvgSize;
    LNames.push(LName);
  }
  writeFileSync(C_INDEX, JSON.stringify(LNames));
  console.log(`[icons] ${LCount} icons written to public/hv-icons`);
}

main();
