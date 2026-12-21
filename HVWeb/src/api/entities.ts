import type { RequestOptions } from './http';

/** authorizedRequest imzası (AuthContext): token ve yenileme oradadır. */
export type AuthorizedRequest = <T>(APath: string, AOptions?: Omit<RequestOptions, 'token'>) => Promise<T>;

export type EntityRow = Record<string, unknown>;

export interface ListResponse {
  items: EntityRow[];
  total: number;
}

export interface EntityParam {
  name: string;
  type: string;
  maxLength: number;
  /** key | paging | filter | field */
  role: string;
}

export interface EntityColumn {
  name: string;
  type: string;
  nullable: boolean;
}

export interface EntityOperation {
  procedure: string;
  parameters: EntityParam[];
  columns?: EntityColumn[];
}

/** GET v1/meta/entities/{Name} */
export interface EntityMetadata {
  entity: string;
  schema: string;
  key: string;
  list?: EntityOperation;
  item?: EntityOperation;
  save?: EntityOperation;
}

/** Liste isteği: süzgeçler + (yordam destekliyorsa) Search / SortBy / Page / PageSize. */
export type ListRequest = Record<string, string | number | boolean | null>;

export function entitiesApi(ARequest: AuthorizedRequest) {
  return {
    metadata(AName: string, ASignal?: AbortSignal): Promise<EntityMetadata> {
      return ARequest<EntityMetadata>(`v1/meta/entities/${encodeURIComponent(AName)}`, { signal: ASignal });
    },

    list(AName: string, ABody: ListRequest, ASignal?: AbortSignal): Promise<ListResponse> {
      return ARequest<ListResponse>(`v1/entities/${encodeURIComponent(AName)}/list`, {
        method: 'POST',
        body: ABody,
        signal: ASignal,
      });
    },

    /** GET v1/entities/{Name}/{Id}: {"item":{...}}; kayıt yoksa 404. */
    async item(AName: string, AId: number, ALanguage: string, ASignal?: AbortSignal): Promise<EntityRow> {
      const LResult = await ARequest<{ item?: EntityRow }>(`v1/entities/${encodeURIComponent(AName)}/${AId}`, {
        query: { Language: ALanguage },
        signal: ASignal,
      });
      return LResult?.item ?? {};
    },

    /** POST (yeni) ya da PUT (değişiklik): {"value": kayıt no}. */
    async save(AName: string, AId: number, ABody: EntityRow): Promise<number> {
      const LPath = AId > 0 ? `v1/entities/${encodeURIComponent(AName)}/${AId}` : `v1/entities/${encodeURIComponent(AName)}`;
      const LResult = await ARequest<{ value?: number } | number>(LPath, { method: AId > 0 ? 'PUT' : 'POST', body: ABody });
      return typeof LResult === 'number' ? LResult : Number(LResult?.value ?? 0);
    },

    /** GET v1/entities/{Name}/{Id}/history: kaydın değişiklik geçmişi (Sql 078). */
    history(AName: string, AId: number, ALanguage: string, ASignal?: AbortSignal): Promise<ListResponse> {
      return ARequest<ListResponse>(`v1/entities/${encodeURIComponent(AName)}/${AId}/history`, {
        query: { Language: ALanguage },
        signal: ASignal,
      });
    },

    /** DELETE v1/entities/{Name}/{Id}: kaydı silinmiş işaretler. */
    remove(AName: string, AId: number): Promise<void> {
      return ARequest<void>(`v1/entities/${encodeURIComponent(AName)}/${AId}`, { method: 'DELETE' });
    },
  };
}

/** Liste yordamı sunucu tarafı sayfalamayı destekliyor mu (Page ve PageSize parametreleri)? */
export function supportsServerPaging(AMeta: EntityMetadata | undefined): boolean {
  const LNames = new Set((AMeta?.list?.parameters ?? []).filter((P) => P.role === 'paging').map((P) => P.name.toLowerCase()));
  return LNames.has('page') && LNames.has('pagesize');
}
