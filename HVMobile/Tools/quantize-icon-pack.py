# build-icon-pack.js çıktısındaki PNG'leri 128 renge indirip yeniden yazar (paket ~13 MB -> ~2.5 MB).
# Kullanım: python quantize-icon-pack.py <girdi.bin> <hv-mobile-icons.hvpng>   (Pillow gerekir)
# Paket biçimi: 'HVIP', sürüm 1, adet, piksel (4'er bayt LE); her ikon: ad uzunluğu (2), ad, PNG uzunluğu (4), PNG.
import io
import struct
import sys

from PIL import Image


def main(ASource, ATarget):
    LData = open(ASource, 'rb').read()
    LMagic, LVersion, LCount, LSize = struct.unpack('<IIII', LData[:16])
    if LMagic != 0x50495648 or LVersion != 1:
        raise SystemExit('Icon pack is not recognized')
    LOffset = 16
    LParts = [LData[:16]]
    for _ in range(LCount):
        LNameSize, = struct.unpack('<H', LData[LOffset:LOffset + 2])
        LName = LData[LOffset + 2:LOffset + 2 + LNameSize]
        LOffset += 2 + LNameSize
        LPngSize, = struct.unpack('<I', LData[LOffset:LOffset + 4])
        LOffset += 4
        LPng = LData[LOffset:LOffset + LPngSize]
        LOffset += LPngSize
        if LPng:
            LImage = Image.open(io.BytesIO(LPng)).convert('RGBA').quantize(colors=128, method=Image.Quantize.FASTOCTREE)
            LOut = io.BytesIO()
            LImage.save(LOut, 'PNG', optimize=True)
            LPng = LOut.getvalue()
        LParts += [struct.pack('<H', LNameSize), LName, struct.pack('<I', len(LPng)), LPng]
    open(ATarget, 'wb').write(b''.join(LParts))


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
