import type { CustomBrand } from '../../src/components/Brand';

// Müşterinin adı, logosu ve rengi pakette değildir: sitenin customer/brand.json dosyasından açılışta okunur, böylece aynı
// derleme her müşteride çalışır. Dosya yoksa ya da okunamazsa HappyVerse görünür. Örnek: portal/public/customer.example.
const C_FOLDER = 'customer/';
const C_TIMEOUT_MS = 3000;
const C_MIN_CONTRAST = 4.5;
const C_DARK_SURFACE = '#2B2B2B';

export interface PortalBrand extends CustomBrand {
  /** #RRGGBB ya da null */
  color: string | null;
}

function text(AValue: unknown): string {
  return typeof AValue === 'string' ? AValue.trim() : '';
}

export function parseBrand(AJson: unknown, AYear: number): PortalBrand | null {
  if (typeof AJson !== 'object' || AJson === null) return null;
  const LJson = AJson as Record<string, unknown>;
  const LName = text(LJson.name);
  if (!LName) return null;
  const LLogo = text(LJson.logo);
  const LColor = text(LJson.color);
  return {
    name: LName,
    // Yalnızca aynı klasördeki bir resim; adres ya da yol kabul edilmez.
    logoUrl: /^[\w-][\w.-]*\.(svg|png|jpe?g|webp)$/i.test(LLogo) ? C_FOLDER + LLogo : null,
    color: /^#[0-9a-f]{6}$/i.test(LColor) ? LColor : null,
    footer: text(LJson.footer) || `© ${AYear} ${LName}`,
  };
}

export async function loadBrand(): Promise<PortalBrand | null> {
  const LAbort = new AbortController();
  const LTimer = window.setTimeout(() => LAbort.abort(), C_TIMEOUT_MS);
  try {
    const LResponse = await fetch(`${C_FOLDER}brand.json`, { cache: 'no-cache', signal: LAbort.signal });
    return LResponse.ok ? parseBrand(await LResponse.json(), new Date().getFullYear()) : null;
  } catch {
    return null;
  } finally {
    window.clearTimeout(LTimer);
  }
}

function channels(AColor: string): number[] {
  return [1, 3, 5].map((L) => parseInt(AColor.slice(L, L + 2), 16));
}

/** AColor'a APart kadar ATarget karıştırır (0..1). */
export function mix(AColor: string, ATarget: string, APart: number): string {
  const LTarget = channels(ATarget);
  return `#${channels(AColor)
    .map((L, I) => Math.round(L + (LTarget[I] - L) * APart).toString(16).padStart(2, '0'))
    .join('')}`;
}

function luminance(AColor: string): number {
  const [LRed, LGreen, LBlue] = channels(AColor).map((L) => {
    const LPart = L / 255;
    return LPart <= 0.04045 ? LPart / 12.92 : ((LPart + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * LRed + 0.7152 * LGreen + 0.0722 * LBlue;
}

export function contrast(A: string, B: string): number {
  const [LLow, LHigh] = [luminance(A), luminance(B)].sort((X, Y) => X - Y);
  return (LHigh + 0.05) / (LLow + 0.05);
}

/** Renk zeminde okunana kadar ATarget'a doğru kaydırılır: açık bir firma rengi düğmeyi okunmaz yapmasın. */
export function readable(AColor: string, ASurface: string, ATarget: string): string {
  let LPart = 0;
  while (LPart < 1 && contrast(mix(AColor, ATarget, LPart), ASurface) < C_MIN_CONTRAST) LPart += 0.05;
  return mix(AColor, ATarget, Math.min(LPart, 1));
}

export function brandColors(AColor: string, AIsDark: boolean): Record<string, string> {
  const LLight = readable(AColor, '#FFFFFF', '#000000');
  const LAccent = AIsDark ? readable(AColor, C_DARK_SURFACE, '#FFFFFF') : LLight;
  const LSurface = AIsDark ? C_DARK_SURFACE : '#FFFFFF';
  return {
    '--hv-color-accent-default': LAccent,
    '--hv-color-accent-subtle': mix(LAccent, LSurface, AIsDark ? 0.75 : 0.88),
    '--hv-color-accent-bubble': mix(LAccent, LSurface, AIsDark ? 0.75 : 0.85),
    // Giriş sayfasındaki alanın yazısı iki temada da beyazdır.
    '--hv-color-brand-primary': LLight,
    '--hv-color-brand-secondary': mix(LLight, '#000000', 0.35),
    '--hv-color-brand-highlight': mix(LLight, '#FFFFFF', 0.6),
  };
}

export function applyBrand(ABrand: PortalBrand): void {
  if (ABrand.logoUrl) document.querySelector('link[rel="icon"]')?.replaceWith(iconLink(ABrand.logoUrl));
  const LColor = ABrand.color;
  if (!LColor) return;
  const LDark = window.matchMedia('(prefers-color-scheme: dark)');
  const paint = () =>
    Object.entries(brandColors(LColor, LDark.matches)).forEach(([LName, LValue]) =>
      document.documentElement.style.setProperty(LName, LValue),
    );
  paint();
  LDark.addEventListener('change', paint);
  document.querySelector('meta[name="theme-color"]')?.setAttribute('content', brandColors(LColor, false)['--hv-color-brand-primary']);
}

function iconLink(AUrl: string): HTMLLinkElement {
  const LLink = document.createElement('link');
  LLink.rel = 'icon';
  LLink.href = AUrl;
  return LLink;
}
