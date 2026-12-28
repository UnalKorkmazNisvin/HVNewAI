import { describe, expect, it } from 'vitest';
import { brandColors, contrast, parseBrand } from './brand';

describe('parseBrand', () => {
  it('adı olmayan ya da bozuk dosyayı yok sayar', () => {
    [null, 'x', [], {}, { name: ' ' }, { name: 5 }].forEach((L) => expect(parseBrand(L, 2027)).toBeNull());
  });

  it('eksik alanları tamamlar', () => {
    expect(parseBrand({ name: ' Test Travel ' }, 2027)).toEqual({ name: 'Test Travel', logoUrl: null, color: null, footer: '© 2027 Test Travel' });
  });

  it('logoyu yalnızca kendi klasöründen alır', () => {
    expect(parseBrand({ name: 'A', logo: 'logo.svg' }, 2027)?.logoUrl).toBe('customer/logo.svg');
    ['../x.svg', 'https://x.invalid/a.svg', '//x.invalid/a.png', 'a.html', '.svg'].forEach((L) =>
      expect(parseBrand({ name: 'A', logo: L }, 2027)?.logoUrl).toBeNull(),
    );
  });

  it('rengi yalnızca #RRGGBB olarak alır', () => {
    expect(parseBrand({ name: 'A', color: '#E2001A' }, 2027)?.color).toBe('#E2001A');
    ['red', '#fff', 'url(x)', '#12345g'].forEach((L) => expect(parseBrand({ name: 'A', color: L }, 2027)?.color).toBeNull());
  });
});

describe('brandColors', () => {
  it('her renkte yazı okunur kalır', () => {
    ['#FFFFFF', '#000000', '#FFCC00', '#E2001A', '#1668E3', '#00FF00'].forEach((L) => {
      const LLight = brandColors(L, false);
      const LDark = brandColors(L, true);
      expect(contrast(LLight['--hv-color-accent-default'], '#FFFFFF')).toBeGreaterThanOrEqual(4.5);
      expect(contrast(LDark['--hv-color-accent-default'], '#2B2B2B')).toBeGreaterThanOrEqual(4.5);
      expect(contrast(LDark['--hv-color-accent-default'], '#000000')).toBeGreaterThanOrEqual(4.5);
      expect(contrast(LDark['--hv-color-brand-primary'], '#FFFFFF')).toBeGreaterThanOrEqual(4.5);
    });
  });
});
