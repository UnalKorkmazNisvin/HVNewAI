import { describe, expect, it } from 'vitest';

// İç ekranlar otel kullanıcısına hiç gitmesin: portalın HVWeb'den kullandığı dosyalar yalnızca bunlardır.
const C_SHARED = [
  'src/api/auth.ts',
  'src/api/config.ts',
  'src/api/entities.ts',
  'src/api/http.ts',
  'src/auth/AuthContext.tsx',
  'src/auth/tokenStore.ts',
  'src/components/AuthLayout.tsx',
  'src/components/Brand.tsx',
  'src/components/DateInput.tsx',
  'src/components/Glyph.tsx',
  'src/lib/dateText.ts',
  'src/lib/icons.ts',
  'src/lib/log.ts',
];

const C_SOURCES: Record<string, string> = Object.fromEntries(
  Object.entries({
    ...import.meta.glob<string>('../../src/**/*.{ts,tsx}', { query: '?raw', import: 'default', eager: true }),
    ...import.meta.glob<string>('./**/*.{ts,tsx}', { query: '?raw', import: 'default', eager: true }),
  }).map(([APath, ASource]) => [APath.startsWith('./') ? `portal/src/${APath.slice(2)}` : APath.slice(6), ASource]),
);

function resolveImport(AFrom: string, AImport: string): string | null {
  const LParts = AFrom.split('/').slice(0, -1);
  AImport.split('/').forEach((L) => {
    if (L === '..') LParts.pop();
    else if (L !== '.') LParts.push(L);
  });
  const LPath = LParts.join('/');
  return [LPath, `${LPath}.ts`, `${LPath}.tsx`, `${LPath}/index.ts`].find((L) => L in C_SOURCES) ?? null;
}

function reachable(AStart: string): Set<string> {
  const LSeen = new Set<string>();
  const LQueue = [AStart];
  while (LQueue.length > 0) {
    const LFile = LQueue.pop()!;
    if (LSeen.has(LFile)) continue;
    LSeen.add(LFile);
    for (const LMatch of C_SOURCES[LFile].matchAll(/(?:from|import)\s*\(?\s*['"](\.[^'"]+)['"]/g)) {
      const LTarget = resolveImport(LFile, LMatch[1]);
      if (LTarget) LQueue.push(LTarget);
      else if (!LMatch[1].endsWith('.css')) throw new Error(`${LFile}: ${LMatch[1]}`);
    }
  }
  return LSeen;
}

describe('portal paketi', () => {
  it('HVWeb\'in yalnızca izin verilen ortak dosyalarını kullanır', () => {
    const LShared = [...reachable('portal/src/main.tsx')].filter((L) => L.startsWith('src/')).sort();
    expect(LShared).toEqual(C_SHARED);
  });
});
