import { describe, expect, it } from 'vitest';
import { cocktailsFilter, detailsJson, invalidTimes, parseHotels, parseLangs, saveBody } from './cocktails';

describe('cocktails', () => {
  it('parses hotels and languages', () => {
    expect(parseHotels([{ HotelID: 8, HotelName: 'Sea', HotelCode: 'S', SubRegionName: 'Side', InPeriod: 1, CocktailsID: 4, Summary: 'DE 10:30' }])[0]).toMatchObject({ hotelId: 8, inPeriod: true, cocktailsId: 4 });
    const LLangs = parseLangs([{ LangCode: 'DE', LangName: 'German', Point: 'Lobby', InfoDate: '2026-12-21T00:00:00', Time: '10:30', CocktailsID: 4 }, { LangCode: 'NL', LangName: 'Dutch', CocktailsID: 0 }]);
    expect(LLangs.cocktailsId).toBe(4);
    expect(LLangs.langs[0].infoDate).toBe('2026-12-21');
  });

  it('builds filters', () => {
    expect(cocktailsFilter(0, 'EN', '2026-12-20', 5, { all: true, search: ' sea ' })).toEqual({ Language: 'EN', View: 0, Date: '2026-12-20', GuideID: 5, All: 1, Search: 'sea' });
    expect(cocktailsFilter(2, 'EN', '2026-12-20', 5, { hotelId: 8 })).toEqual({ Language: 'EN', View: 2, Date: '2026-12-20', GuideID: 5, HotelID: 8 });
    expect(cocktailsFilter(1, 'EN', '2026-12-20', 0)).toEqual({ Language: 'EN', View: 1, Date: '2026-12-20', GuideID: 0 });
  });

  it('sends filled lines with the default info date', () => {
    const LLangs = [
      { code: 'DE', name: 'German', point: 'Lobby', infoDate: '', time: '10:30' },
      { code: 'NL', name: 'Dutch', point: '', infoDate: '', time: '' },
    ];
    expect(JSON.parse(detailsJson(LLangs, '2026-12-20', 1))).toEqual({ Cocktails: [{ Code: 'DE', Point: 'Lobby', Date: '2026-12-21', Time: '10:30' }] });
    expect(saveBody(5, 8, '2026-12-20', LLangs, 2).Details).toContain('2026-12-22');
    expect(invalidTimes([{ code: 'DE', name: 'German', point: '', infoDate: '', time: '25:00' }])).toEqual(['German']);
  });
});
