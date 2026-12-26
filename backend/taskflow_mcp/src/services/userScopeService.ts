import { z } from 'zod';
import type { AppConfig } from '../config/env.js';

export interface ResolvedUserScope {
  readonly userId: string;
  readonly isRoot: boolean;
  readonly hasConfiguredProfile: boolean;
  readonly regionalIds: readonly string[];
  readonly divisaoIds: readonly string[];
  readonly segmentoIds: readonly string[];
  readonly regionais: readonly string[];
  readonly divisoes: readonly string[];
  readonly segmentos: readonly string[];
  readonly allowedCentrosTrabalho: readonly string[];
}

export class UserScopeAccessError extends Error {
  readonly statusCode: number;

  constructor(message: string, statusCode = 403) {
    super(message);
    this.name = 'UserScopeAccessError';
    this.statusCode = statusCode;
  }
}

const UuidSchema = z.string().uuid();

interface CachedScopeEntry {
  scope: ResolvedUserScope;
  expiresAt: number;
}

const scopeCache = new Map<string, CachedScopeEntry>();
const CACHE_TTL_MS = 60_000;

export function clearUserScopeCache(): void {
  scopeCache.clear();
}

async function fetchSupaJson<T>(
  config: AppConfig,
  pathWithQuery: string,
  userBearerToken?: string,
): Promise<T> {
  if (!config.supabaseRestUrl || !config.supabaseAnonKey) {
    throw new Error('Fonte de dados Supabase nao configurada no servidor.');
  }
  const bearer = userBearerToken?.trim() || config.supabaseAnonKey;
  const res = await fetch(`${config.supabaseRestUrl}${pathWithQuery}`, {
    method: 'GET',
    headers: {
      apikey: config.supabaseAnonKey,
      Authorization: `Bearer ${bearer}`,
      Accept: 'application/json',
    },
    signal: AbortSignal.timeout(12000),
  });
  if (!res.ok) {
    throw new Error(`Falha ao consultar perfil organizacional no Supabase (HTTP ${res.status}).`);
  }
  return (await res.json()) as T;
}

function parseBoolIsRoot(raw: unknown): boolean {
  if (typeof raw === 'boolean') return raw;
  if (typeof raw === 'string') return raw.trim().toLowerCase() === 'true';
  return false;
}

/**
 * Carrega e valida server-side o escopo organizacional (Regional / Divisao / Segmentos)
 * do usuario logado no TaskFlow, replicando exatamente a regra de TaskService, NotaSAPService,
 * OrdemService, ATService e SIService.
 */
export async function resolveTaskflowUserScope(
  config: AppConfig,
  rawUserId: string | undefined,
  userBearerToken?: string,
): Promise<ResolvedUserScope> {
  const trimmedId = (rawUserId ?? '').trim();
  if (!trimmedId) {
    throw new UserScopeAccessError(
      'Usuario nao autenticado (cabecalho X-Taskflow-User-Id ausente). Faca login no TaskFlow para consultar dados do seu perfil (Regional/Divisao/Segmentos).',
      401,
    );
  }

  const uuidParse = UuidSchema.safeParse(trimmedId);
  if (!uuidParse.success) {
    throw new UserScopeAccessError('Identificador de usuario invalido.', 400);
  }

  const userId = uuidParse.data;
  const cached = scopeCache.get(userId);
  if (cached && cached.expiresAt > Date.now()) {
    return cached.scope;
  }

  const users = await fetchSupaJson<
    Array<{ id: string; email?: string | null; ativo?: boolean; is_root?: boolean | string }>
  >(
    config,
    `/usuarios?id=eq.${encodeURIComponent(userId)}&ativo=eq.true&select=id,email,ativo,is_root&limit=1`,
    userBearerToken,
  );

  if (users.length === 0) {
    throw new UserScopeAccessError(
      'Usuario nao encontrado ou inativo no TaskFlow. Acesso aos dados operacionais bloqueado.',
      403,
    );
  }

  const userRow = users[0];
  const userEmail = (userRow.email ?? '').trim().toLowerCase();
  if (config.aiAllowedEmails.length > 0 && !config.aiAllowedEmails.includes(userEmail)) {
    throw new UserScopeAccessError(
      'Usuario nao autorizado a acessar o modulo Assistentes IA neste ambiente.',
      403,
    );
  }
  const isRoot = parseBoolIsRoot(userRow.is_root);

  if (isRoot) {
    const rootScope: ResolvedUserScope = Object.freeze({
      userId,
      isRoot: true,
      hasConfiguredProfile: true,
      regionalIds: Object.freeze([]),
      divisaoIds: Object.freeze([]),
      segmentoIds: Object.freeze([]),
      regionais: Object.freeze([]),
      divisoes: Object.freeze([]),
      segmentos: Object.freeze([]),
      allowedCentrosTrabalho: Object.freeze([]),
    });
    scopeCache.set(userId, { scope: rootScope, expiresAt: Date.now() + CACHE_TTL_MS });
    return rootScope;
  }

  const [regRows, divRows, segRows, centrosRows] = await Promise.all([
    fetchSupaJson<
      Array<{ regional_id?: string; regionais?: { id?: string; regional?: string } | null }>
    >(
      config,
      `/usuarios_regionais?usuario_id=eq.${encodeURIComponent(userId)}&select=regional_id,regionais(id,regional)`,
      userBearerToken,
    ),
    fetchSupaJson<
      Array<{ divisao_id?: string; divisoes?: { id?: string; divisao?: string } | null }>
    >(
      config,
      `/usuarios_divisoes?usuario_id=eq.${encodeURIComponent(userId)}&select=divisao_id,divisoes(id,divisao)`,
      userBearerToken,
    ),
    fetchSupaJson<
      Array<{ segmento_id?: string; segmentos?: { id?: string; segmento?: string } | null }>
    >(
      config,
      `/usuarios_segmentos?usuario_id=eq.${encodeURIComponent(userId)}&select=segmento_id,segmentos(id,segmento)`,
      userBearerToken,
    ),
    fetchSupaJson<
      Array<{
        centro_trabalho?: string;
        regional_id?: string | null;
        divisao_id?: string | null;
        segmento_id?: string | null;
        ativo?: boolean | null;
      }>
    >(
      config,
      '/centros_trabalho?select=centro_trabalho,regional_id,divisao_id,segmento_id,ativo',
      userBearerToken,
    ),
  ]);

  const regionalIds: string[] = [];
  const regionais: string[] = [];
  for (const r of regRows) {
    if (r.regional_id) {
      regionalIds.push(r.regional_id);
      if (r.regionais?.regional) regionais.push(r.regionais.regional);
    }
  }

  const divisaoIds: string[] = [];
  const divisoes: string[] = [];
  for (const d of divRows) {
    if (d.divisao_id) {
      divisaoIds.push(d.divisao_id);
      if (d.divisoes?.divisao) divisoes.push(d.divisoes.divisao);
    }
  }

  const segmentoIds: string[] = [];
  const segmentos: string[] = [];
  for (const s of segRows) {
    if (s.segmento_id) {
      segmentoIds.push(s.segmento_id);
      if (s.segmentos?.segmento) segmentos.push(s.segmentos.segmento);
    }
  }

  const hasConfiguredProfile =
    regionalIds.length > 0 || divisaoIds.length > 0 || segmentoIds.length > 0;

  let allowedCentrosTrabalho: string[] = [];
  if (hasConfiguredProfile) {
    const regSet = new Set(regionalIds);
    const divSet = new Set(divisaoIds);
    const segSet = new Set(segmentoIds);

    const matched = new Set<string>();
    for (const c of centrosRows) {
      const ct = (c.centro_trabalho ?? '').trim();
      if (!ct) continue;
      const okRegional = regSet.size === 0 || (c.regional_id != null && regSet.has(c.regional_id));
      const okDivisao = divSet.size === 0 || (c.divisao_id != null && divSet.has(c.divisao_id));
      const okSegmento = segSet.size === 0 || (c.segmento_id != null && segSet.has(c.segmento_id));
      if (okRegional && okDivisao && okSegmento) {
        matched.add(ct);
      }
    }
    allowedCentrosTrabalho = Array.from(matched);
  }

  const resolved: ResolvedUserScope = Object.freeze({
    userId,
    isRoot: false,
    hasConfiguredProfile,
    regionalIds: Object.freeze(regionalIds),
    divisaoIds: Object.freeze(divisaoIds),
    segmentoIds: Object.freeze(segmentoIds),
    regionais: Object.freeze(regionais),
    divisoes: Object.freeze(divisoes),
    segmentos: Object.freeze(segmentos),
    allowedCentrosTrabalho: Object.freeze(allowedCentrosTrabalho),
  });

  scopeCache.set(userId, { scope: resolved, expiresAt: Date.now() + CACHE_TTL_MS });
  return resolved;
}

export function formatUserScopeSummary(scope: ResolvedUserScope): {
  is_root: boolean;
  perfil_configurado: boolean;
  regionais: readonly string[];
  divisoes: readonly string[];
  segmentos: readonly string[];
  centros_trabalho_permitidos: number;
} {
  return {
    is_root: scope.isRoot,
    perfil_configurado: scope.hasConfiguredProfile,
    regionais: scope.regionais,
    divisoes: scope.divisoes,
    segmentos: scope.segmentos,
    centros_trabalho_permitidos: scope.allowedCentrosTrabalho.length,
  };
}
