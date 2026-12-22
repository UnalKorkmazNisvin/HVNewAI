import { afterEach, describe, expect, it, vi } from 'vitest';
import { captionsApi } from './captions';
import { request } from './http';

describe('captionsApi', () => {
  afterEach(() => vi.unstubAllGlobals());

  it('sends the empty Version parameter when reading the caption set', async () => {
    const LFetch = vi.fn(async (_AUrl: string) => new Response('{"items":[]}', { status: 200 }));
    vi.stubGlobal('fetch', LFetch);
    await captionsApi(request).set('TR');
    expect(LFetch.mock.calls[0][0]).toMatch(/captions\?Language=TR&Version=$/);
  });
});
