import { describe, expect, it } from 'vitest';
import { describeDevice } from './auth';
import { supportsServerPaging, type EntityMetadata } from './entities';

describe('describeDevice', () => {
  it('Edge ve Chrome ayrılır (Edge UA, Chrome içerir)', () => {
    const LEdge = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0 Safari/537.36 Edg/130.0';
    const LChrome = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0 Safari/537.36';
    expect(describeDevice(LEdge)).toBe('Web - Edge / Windows');
    expect(describeDevice(LChrome)).toBe('Web - Chrome / Windows');
  });

  it('iPhone Safari', () => {
    const LUa = 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1';
    expect(describeDevice(LUa)).toBe('Web - Safari / iOS');
  });
});

describe('supportsServerPaging', () => {
  const LMeta = (ANames: string[]): EntityMetadata => ({
    entity: 'x',
    schema: 's',
    key: 'ID',
    list: { procedure: 'p', parameters: ANames.map((N) => ({ name: N, type: 'int', maxLength: 0, role: 'paging' })) },
  });

  it('Page ve PageSize birlikte varsa sunucu sayfalaması', () => {
    expect(supportsServerPaging(LMeta(['Search', 'Page', 'PageSize']))).toBe(true);
  });

  it('yalnızca Search varsa ya da metadata yoksa istemci sayfalaması', () => {
    expect(supportsServerPaging(LMeta(['Search']))).toBe(false);
    expect(supportsServerPaging(undefined)).toBe(false);
  });
});
