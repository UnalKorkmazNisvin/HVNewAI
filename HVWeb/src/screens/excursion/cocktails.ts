import type { EntityRow, ListRequest } from '../../api/entities';
import { addDays } from './stops';

/** Kokteyl Saatleri (10210 / 10323; Sql 069 GetCocktailsList; masaüstü TfrmCocktails). */
export const C_VIEW_HOTELS = 0;
export const C_VIEW_GUIDES = 1;
export const C_VIEW_LANGS = 2;
export const C_DEFAULT_DAYS = 1;
export const C_MAX_DAYS = 9;

export interface CocktailHotel {
  hotelId: number;
  code: string;
  name: string;
  subRegion: string;
  /** Otel rehberin o gün geçerli döneminde mi (değilse yalnızca kaydı var). */
  inPeriod: boolean;
  cocktailsId: number;
  /** Dil kodu + saat, virgülle (ör. 'DE 10:30, NL 11:00'). */
  summary: string;
}

export interface CocktailLang {
  code: string;
  name: string;
  point: string;
  infoDate: string;
  time: string;
}

export function parseHotels(AItems: EntityRow[]): CocktailHotel[] {
  return AItems.map((R) => ({
    hotelId: Number(R.HotelID ?? 0),
    code: String(R.HotelCode ?? ''),
    name: String(R.HotelName ?? ''),
    subRegion: String(R.SubRegionName ?? ''),
    inPeriod: Number(R.InPeriod ?? 0) !== 0,
    cocktailsId: Number(R.CocktailsID ?? 0),
    summary: String(R.Summary ?? ''),
  }));
}

/** Dil satırları ve otelin o günkü kokteyl kaydı (satırlardan biri taşır; yoksa 0). */
export function parseLangs(AItems: EntityRow[]): { langs: CocktailLang[]; cocktailsId: number } {
  let cocktailsId = 0;
  const langs = AItems.map((R) => {
    if (Number(R.CocktailsID ?? 0) > 0) cocktailsId = Number(R.CocktailsID);
    return {
      code: String(R.LangCode ?? ''),
      name: String(R.LangName ?? ''),
      point: String(R.Point ?? ''),
      infoDate: String(R.InfoDate ?? '').slice(0, 10),
      time: String(R.Time ?? ''),
    };
  });
  return { langs, cocktailsId };
}

export function cocktailsFilter(AView: number, ALanguage: string, ADate: string, AGuideId: number, AExtra: { all?: boolean; search?: string; hotelId?: number } = {}): ListRequest {
  const LBody: ListRequest = { Language: ALanguage, View: AView, Date: ADate, GuideID: AGuideId };
  if (AView === C_VIEW_HOTELS) {
    LBody.All = AExtra.all ? 1 : 0;
    LBody.Search = (AExtra.search ?? '').trim();
  } else if (AView === C_VIEW_LANGS) LBody.HotelID = AExtra.hotelId ?? 0;
  return LBody;
}

/**
 * Sunucuya giden Details: buluşma yeri, tarihi ya da saati dolu dil satırları. Info tarihi boşsa giriş tarihi + gün
 * yazılır (masaüstü DetailsJson).
 */
export function detailsJson(ALangs: CocktailLang[], ADate: string, ADays: number): string {
  const LLines = ALangs.filter((L) => L.point.trim() || L.infoDate.trim() || L.time.trim()).map((L) => ({
    Code: L.code,
    Point: L.point.trim(),
    Date: L.infoDate.trim() || addDays(ADate, ADays),
    Time: L.time.trim(),
  }));
  return JSON.stringify({ Cocktails: LLines });
}

export function saveBody(AGuideId: number, AHotelId: number, ADate: string, ALangs: CocktailLang[], ADays: number): EntityRow {
  return { GuideID: AGuideId, HotelID: AHotelId, Date: ADate, Details: detailsJson(ALangs, ADate, ADays) };
}

/** Saat boş ya da SS:DD olmalı. */
export function invalidTimes(ALangs: CocktailLang[]): string[] {
  return ALangs.filter((L) => L.time.trim() !== '' && !/^([01]?\d|2[0-3]):[0-5]\d$/.test(L.time.trim())).map((L) => L.name || L.code);
}
