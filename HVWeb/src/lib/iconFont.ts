// Segoe Fluent Icons yalnızca Windows'ta bulunur. Yoksa (Android, iOS, macOS, Linux) simge yerine
// öğenin baş harfi gösterilir; bunun için yazı tipi bir kez ölçülerek denetlenir.
let FAvailable: boolean | undefined;

const C_PROBE = '\uE700\uE80F\uE7C3';

export function iconFontAvailable(): boolean {
  if (FAvailable !== undefined) return FAvailable;
  try {
    const LContext = document.createElement('canvas').getContext('2d');
    if (!LContext) return (FAvailable = true);
    LContext.font = '16px monospace';
    const LFallback = LContext.measureText(C_PROBE).width;
    LContext.font = '16px "Segoe Fluent Icons", "Segoe MDL2 Assets", monospace';
    FAvailable = LContext.measureText(C_PROBE).width !== LFallback;
  } catch {
    FAvailable = true;
  }
  return FAvailable;
}
