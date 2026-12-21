// Masaüstü ikon paketini (HVDesktop/Assets/HVIcons.hvpack) mobilin PNG paketine çevirir (sıra = IconID).
// Kullanım: node build-icon-pack.js <HVIcons.hvpack> 96 <çıktı.bin>  (Playwright + Chromium gerekir),
// sonra: python quantize-icon-pack.py <çıktı.bin> ..\Assets\hv-mobile-icons.hvpng
const { chromium } = require('playwright');
const fs = require('fs'); const zlib = require('zlib');
const [pack, size, out] = [process.argv[2], +process.argv[3], process.argv[4]];
const b = fs.readFileSync(pack); const cnt = b.readUInt32LE(12); const raw = zlib.inflateSync(b.subarray(16));
let o = 0; const items = [];
for (let i = 0; i < cnt; i++) { const n = raw.readUInt16LE(o); o += 2; const name = raw.toString('utf8', o, o + n); o += n; const s = raw.readUInt32LE(o); o += 4; items.push({ name, svg: raw.toString('utf8', o, o + s) }); o += s; }
(async () => {
  const br = await chromium.launch(); const pg = await br.newPage();
  const res = await pg.evaluate(async ({ items, size }) => {
    const out = [];
    for (const it of items) {
      try {
        const url = 'data:image/svg+xml;base64,' + btoa(unescape(encodeURIComponent(it.svg)));
        const img = new Image(); img.src = url; await img.decode();
        const c = document.createElement('canvas'); c.width = size; c.height = size;
        c.getContext('2d').drawImage(img, 0, 0, size, size);
        out.push(c.toDataURL('image/png').split(',')[1]);
      } catch (e) { out.push(''); }
    }
    return out;
  }, { items, size });
  await br.close();
  const parts = []; const hdr = Buffer.alloc(16);
  hdr.writeUInt32LE(0x50495648, 0); hdr.writeUInt32LE(1, 4); hdr.writeUInt32LE(cnt, 8); hdr.writeUInt32LE(size, 12); parts.push(hdr);
  let empty = 0;
  items.forEach((it, i) => { const nm = Buffer.from(it.name, 'utf8'); const png = Buffer.from(res[i], 'base64'); if (!png.length) empty++;
    const h = Buffer.alloc(2); h.writeUInt16LE(nm.length); const l = Buffer.alloc(4); l.writeUInt32LE(png.length); parts.push(h, nm, l, png); });
  fs.writeFileSync(out, Buffer.concat(parts));
  console.log(out, cnt, 'empty', empty, fs.statSync(out).size);
})();
