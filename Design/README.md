# Tasarım belirteçleri (İ6)

`tokens.json` masaüstü, web ve mobil için renk, yazı tipi, aralık, köşe yarıçapı ve yoğunluk değerlerinin tek
kaynağıdır. Değer değiştirmek ya da yeni belirteç eklemek için yalnızca bu dosya düzenlenir, sonra:

```
python Design/gen_design_tokens.py
```

Üretilen dosyalar (elle düzenlenmez, üretilenle birlikte commit edilir):

| Dosya | Kullanan |
|---|---|
| `HVDesktop/Source/Core/uDesignTokens.pas` | Masaüstü: `C_TOKEN_*` sabitleri (`uNavPane`, `uAppTheme` ve formlar bunlara bağlı) |
| `Design/build/tokens.css` | Web: `--hv-*` CSS değişkenleri; koyu tema `[data-theme="dark"]` ya da sistem tercihi |
| `Design/build/tokens.flat.json` | Mobil ve diğer istemciler: düz `ad -> değer` listesi |

HVTests `TestDesignTokens` JSON ile `uDesignTokens.pas`'ın aynı olduğunu denetler; script çalıştırılmadan JSON
değişirse test düşer.

Kurallar:

- Renkler `#RRGGBB`, her renk `light` / `dark` çifti. Delphi'de açık tema `C_TOKEN_COLOR_X`, koyu tema
  `C_TOKEN_COLOR_X_DARK` adını alır. Masaüstü şimdilik yalnızca açık temayı kullanır.
- Ölçüler 96 dpi'de pikseldir; masaüstü formları `ScalePx` / `MulDiv(..., CurrentPPI, 96)` ile ölçekler.
- Yoğunluk: `compact` (satır 32 px) operasyon ekranları, `comfortable` (satır 42 px) varsayılan, dokunmatik ve web.
- Formda yeni sabit renk yazılmaz; gerekiyorsa anlamıyla adlandırılmış bir belirteç eklenir
  (ör. `color.status.stopped` stop sale).
