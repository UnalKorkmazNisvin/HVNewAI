import type { AuthorizedRequest, EntityRow } from './entities';

/**
 * Caption / mesaj kayıtları (HVApiServer CaptionService, `captions/*`). Bu tablo v1 entity uçlarıyla değil kendi
 * servisiyle yazılır; yetki [system].[SaveCaption] içinde (Captions formu) oturumdaki kullanıcıyla denetlenir.
 */
export function captionsApi(ARequest: AuthorizedRequest) {
  return {
    /**
     * GET captions: kullanıcı dilindeki arayüz metinleri (caption seti). Version boş da olsa adreste yer almalı;
     * request() boş query değerlerini attığı için adres burada kurulur (masaüstü ve mobil de "&Version=" gönderir).
     */
    set(ALanguage: string, ASignal?: AbortSignal): Promise<unknown> {
      return ARequest<unknown>(`captions?Language=${encodeURIComponent(ALanguage)}&Version=`, { signal: ASignal });
    },

    /** GET captions/item: kaydın bütün alanları; NamesJson / HintsJson {"names":[...]} metni. */
    item(ACaptionId: number, ALanguage: string, ASignal?: AbortSignal): Promise<EntityRow> {
      return ARequest<EntityRow>('captions/item', { query: { CaptionID: ACaptionId, Language: ALanguage }, signal: ASignal });
    },

    /** POST captions/create: yeni CaptionID ({"value": n}). */
    async create(ABody: EntityRow): Promise<number> {
      const LResult = await ARequest<{ value?: number } | number>('captions/create', { method: 'POST', body: ABody });
      return typeof LResult === 'number' ? LResult : Number(LResult?.value ?? 0);
    },

    update(ABody: EntityRow): Promise<void> {
      return ARequest<void>('captions/update', { method: 'POST', body: ABody });
    },

    /** Kaydı pasife alır. */
    remove(ACaptionId: number): Promise<void> {
      return ARequest<void>('captions/delete', { method: 'POST', body: { CaptionID: ACaptionId } });
    },
  };
}
