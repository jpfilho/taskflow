import { z } from 'zod';
import type { AppConfig } from '../config/env.js';
import type { StructuredLogger } from '../logging/logger.js';
import { queryActivities, summarizeSchedule } from './activityQueryService.js';
import {
  buildSignedNotaAnexoUrls,
  probeStorageMediaHeader,
} from './mediaProxyService.js';
import {
  formatUserScopeSummary,
  type ResolvedUserScope,
} from './userScopeService.js';

export interface CollectedMediaGalleryItem {
  id_anexo: string;
  nota: string;
  situacao_sap: string;
  prioridade: string | null;
  subestacao_local: string;
  sala: string | null;
  equipamento: string | null;
  descricao_defeito: string | null;
  nome_arquivo: string;
  tipo_midia: 'image' | 'video' | 'document' | 'other';
  mime_real: string;
  video_sap_salvo_como_jpg: boolean;
  tamanho_kb: number | null;
  url_midia: string;
  url_download: string;
}

export interface ToolExecutionContext {
  /** JWT do usuario autenticado no Supabase (opcional; usa anon key em DEV se ausente) */
  userBearerToken?: string;
  /** Escopo organizacional obrigatorio (Regional / Divisao / Segmentos) resolvido no servidor */
  userScope?: ResolvedUserScope;
  /** Base publica da API do Gateway IA (ex.: http://localhost:3005/api/ai) para assinar URLs de midia */
  gatewayApiBaseUrl?: string;
  /** Coletor deterministico de evidencias visuais para renderizar galeria sem corromper assinaturas HMAC */
  onMediaCollected?: (items: CollectedMediaGalleryItem[]) => void;
}

export interface UnifiedToolDefinition {
  name: string;
  title: string;
  description: string;
  zodInputSchema?: z.ZodTypeAny;
  parametersJsonSchema: Record<string, unknown>;
  execute: (rawArgs: Record<string, unknown>, ctx?: ToolExecutionContext) => Promise<unknown>;
}

interface LocalRefRow {
  id: string;
  local: string;
  local_instalacao_sap: string;
  regional_id: string | null;
  divisao_id: string | null;
  segmento_id: string | null;
}

interface CentroRefRow {
  id: string;
  centro_trabalho: string;
  regional_id: string | null;
  divisao_id: string | null;
  segmento_id: string | null;
}

let cachedLocaisRef: {
  expiresAt: number;
  locais: LocalRefRow[];
  centrosMap: Map<string, CentroRefRow>;
} | null = null;

export function clearOperationalRefCache(): void {
  cachedLocaisRef = null;
}

function sanitizePostgrestFilterTerm(term: string): string {
  return term
    .trim()
    .replace(/[%_*(),\\"]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim()
    .slice(0, 80);
}

function formatPostgrestInList(values: readonly string[]): string {
  const escaped = values.map((v) => `"${v.replace(/"/g, '')}"`);
  return `in.(${escaped.join(',')})`;
}

/**
 * Paridade 100% com `NotaSAP.estaAberta` / `NotaSAP.estaConcluida` (`lib/models/nota_sap.dart`)
 * e exclusao de `MREL` (`lib/services/nota_sap_service.dart`).
 */
export function classifyNotaSapSituation(
  rawStatusSistema: unknown,
): 'excluida_mrel' | 'aberta' | 'concluida' {
  const s = String(rawStatusSistema ?? '').toUpperCase().trim();
  if (s.includes('MREL')) return 'excluida_mrel';
  if (s.includes('MSEN') || s.includes('CONC') || s.includes('ENCE') || s.includes('CANC')) {
    return 'concluida';
  }
  if (s.includes('MSPN') || s.includes('MSPR') || s === '') {
    return 'aberta';
  }
  return 'concluida';
}

function classifyOrdemAtSiSituation(
  rawStatusSistema: unknown,
  rawStatusUsuario?: unknown,
): 'aberta' | 'concluida' {
  const ss = String(rawStatusSistema ?? '').toUpperCase();
  const su = String(rawStatusUsuario ?? '').toUpperCase();
  if (
    ss.includes('ENCE') ||
    ss.includes('CONC') ||
    ss.includes('CANC') ||
    su.includes('CONC') ||
    su.includes('CANC')
  ) {
    return 'concluida';
  }
  return 'aberta';
}

function classifyTaskSituation(rawStatus: unknown): 'aberta' | 'concluida' | 'cancelada' {
  const st = String(rawStatus ?? '').toUpperCase().trim();
  if (st === 'CONC') return 'concluida';
  if (st === 'CANC') return 'cancelada';
  return 'aberta';
}

function applyTaskUserScope(params: URLSearchParams, scope?: ResolvedUserScope): boolean {
  if (!scope || scope.isRoot) return true;
  if (!scope.hasConfiguredProfile) return false;

  if (scope.regionalIds.length > 0) {
    params.append('regional_id', formatPostgrestInList(scope.regionalIds));
  }
  if (scope.divisaoIds.length > 0) {
    params.append('divisao_id', formatPostgrestInList(scope.divisaoIds));
  }
  if (scope.segmentoIds.length > 0) {
    params.append('segmento_id', formatPostgrestInList(scope.segmentoIds));
  }
  return true;
}

function applySapWorkCenterUserScope(
  params: URLSearchParams,
  columnName: 'centro_trabalho_responsavel' | 'cntr_trab',
  scope?: ResolvedUserScope,
  optionalNarrowFilter?: string,
): boolean {
  const cleanNarrow = optionalNarrowFilter ? sanitizePostgrestFilterTerm(optionalNarrowFilter) : '';

  if (!scope || scope.isRoot) {
    if (cleanNarrow) {
      params.append(columnName, `ilike.*${cleanNarrow}*`);
    }
    return true;
  }

  if (!scope.hasConfiguredProfile || scope.allowedCentrosTrabalho.length === 0) {
    return false;
  }

  let effectiveCentros = scope.allowedCentrosTrabalho;
  if (cleanNarrow) {
    const upperTerm = cleanNarrow.toUpperCase();
    effectiveCentros = effectiveCentros.filter((ct) => ct.toUpperCase().includes(upperTerm));
    if (effectiveCentros.length === 0) {
      return false;
    }
  }

  params.append(columnName, formatPostgrestInList(effectiveCentros));
  return true;
}

function isWorkCenterAllowedForScope(
  rawWorkCenter: unknown,
  scope?: ResolvedUserScope,
): boolean {
  if (!scope || scope.isRoot) return true;
  if (!scope.hasConfiguredProfile || scope.allowedCentrosTrabalho.length === 0) return false;
  const target = typeof rawWorkCenter === 'string' ? rawWorkCenter.trim().toUpperCase() : '';
  if (!target) return false;
  return scope.allowedCentrosTrabalho.some((ct) => ct.trim().toUpperCase() === target);
}

async function postgrestGet<T = Record<string, unknown>>(
  config: AppConfig,
  pathWithQuery: string,
  ctx?: ToolExecutionContext,
  options?: { countExact?: boolean },
): Promise<{ rows: T[]; totalCount: number | null }> {
  if (!config.supabaseRestUrl || !config.supabaseAnonKey) {
    throw new Error('Fonte de dados Supabase nao configurada no servidor.');
  }
  const bearer = ctx?.userBearerToken?.trim() || config.supabaseAnonKey;
  const headers: Record<string, string> = {
    apikey: config.supabaseAnonKey,
    Authorization: `Bearer ${bearer}`,
    Accept: 'application/json',
  };
  if (options?.countExact) {
    headers.Prefer = 'count=exact';
  }

  const url = `${config.supabaseRestUrl}${pathWithQuery.startsWith('/') ? '' : '/'}${pathWithQuery}`;
  const response = await fetch(url, {
    method: 'GET',
    headers,
    signal: AbortSignal.timeout(20000),
  });

  if (!response.ok) {
    throw new Error(`Consulta PostgREST falhou (HTTP ${response.status}).`);
  }

  const rows = (await response.json()) as T[];
  let totalCount: number | null = null;
  const contentRange = response.headers.get('content-range');
  if (contentRange && contentRange.includes('/')) {
    const totalPart = contentRange.split('/')[1];
    if (totalPart && totalPart !== '*') {
      const parsed = Number.parseInt(totalPart, 10);
      if (Number.isFinite(parsed)) totalCount = parsed;
    }
  }
  return { rows, totalCount };
}

/**
 * Busca 100% dos registros filtrados (ate `maxTotalRows`, padrao 30.000) usando paginacao paralela de 1.000 linhas
 * sobre colunas enxutas, eliminando tetos artificiais de 30 ou 1.000 registros em contagens e rankings.
 */
async function postgrestFetchAllScoped<T = Record<string, unknown>>(
  config: AppConfig,
  tablePath: string,
  baseParams: URLSearchParams,
  ctx?: ToolExecutionContext,
  maxTotalRows = 30000,
): Promise<{ rows: T[]; totalCount: number }> {
  const pageSize = 1000;
  const firstParams = new URLSearchParams(baseParams);
  if (!firstParams.has('order')) {
    firstParams.set('order', 'id.asc');
  }
  firstParams.set('limit', String(pageSize));
  firstParams.set('offset', '0');

  const firstPage = await postgrestGet<T>(
    config,
    `${tablePath}?${firstParams.toString()}`,
    ctx,
    { countExact: true },
  );

  const totalCount = firstPage.totalCount ?? firstPage.rows.length;
  if (firstPage.rows.length < pageSize || totalCount <= pageSize) {
    return { rows: firstPage.rows, totalCount };
  }

  const targetCap = Math.min(totalCount, maxTotalRows);
  const offsets: number[] = [];
  for (let offset = pageSize; offset < targetCap; offset += pageSize) {
    offsets.push(offset);
  }

  // Executa ate 6 paginas simultaneamente por lote para alta performance sem sobrecarregar o PostgREST
  const allRows: T[] = [...firstPage.rows];
  const concurrency = 6;
  for (let i = 0; i < offsets.length; i += concurrency) {
    const slice = offsets.slice(i, i + concurrency);
    const pages = await Promise.all(
      slice.map((offset) => {
        const p = new URLSearchParams(baseParams);
        if (!p.has('order')) p.set('order', 'id.asc');
        p.set('limit', String(pageSize));
        p.set('offset', String(offset));
        return postgrestGet<T>(config, `${tablePath}?${p.toString()}`, ctx);
      }),
    );
    for (const pg of pages) {
      allRows.push(...pg.rows);
    }
  }

  return { rows: allRows, totalCount };
}

/**
 * Carrega e mantem em cache (5 min) a tabela `locais` e `centros_trabalho` para resolver
 * `local_instalacao` -> Subestacao/LT oficial com 100% de paridade com `NotaSAPService.enriquecerMapaNotaComLocalEPrazo`.
 */
async function getLocaisResolver(
  config: AppConfig,
  ctx?: ToolExecutionContext,
): Promise<(localInstalacao: unknown, centroTrabalho: unknown) => string> {
  if (!cachedLocaisRef || cachedLocaisRef.expiresAt <= Date.now()) {
    try {
      const [locRes, ctRes] = await Promise.all([
        postgrestGet<LocalRefRow>(
          config,
          '/locais?select=id,local,local_instalacao_sap,regional_id,divisao_id,segmento_id&local_instalacao_sap=not.is.null&limit=5000',
          ctx,
        ),
        postgrestGet<CentroRefRow>(
          config,
          '/centros_trabalho?ativo=eq.true&select=id,centro_trabalho,regional_id,divisao_id,segmento_id&order=id.asc&limit=2000',
          ctx,
        ),
      ]);

      const centrosMap = new Map<string, CentroRefRow>();
      for (const ct of ctRes.rows) {
        const key = String(ct.centro_trabalho ?? '').trim().toUpperCase();
        if (key && !centrosMap.has(key)) {
          centrosMap.set(key, ct);
        }
      }

      const validLocais = locRes.rows.filter(
        (l) => typeof l.local_instalacao_sap === 'string' && l.local_instalacao_sap.trim().length > 0,
      );

      cachedLocaisRef = {
        expiresAt: Date.now() + 5 * 60 * 1000,
        locais: validLocais,
        centrosMap,
      };
    } catch {
      // Fallback gracioso caso a tabela locais nao esteja mockada em testes unitarios
      return (localInstalacao: unknown) => fallbackExtractSapStation(localInstalacao);
    }
  }

  const { locais, centrosMap } = cachedLocaisRef;
  if (locais.length === 0) {
    return (localInstalacao: unknown) => fallbackExtractSapStation(localInstalacao);
  }

  return (localInstalacao: unknown, centroTrabalho: unknown): string => {
    const localInstStr = typeof localInstalacao === 'string' ? localInstalacao.trim() : '';
    if (!localInstStr) return 'NAO_INFORMADO';

    const ctKey = typeof centroTrabalho === 'string' ? centroTrabalho.trim().toUpperCase() : '';
    const ctNota = ctKey ? centrosMap.get(ctKey) : undefined;
    const ctReg = ctNota?.regional_id ?? null;
    const ctDiv = ctNota?.divisao_id ?? null;
    const ctSeg = ctNota?.segmento_id ?? null;

    let melhorLocal: string | null = null;
    let melhorRank = 999;
    let maiorTamanhoCodigo = -1;
    let melhorId = '';

    for (const loc of locais) {
      const sapCode = loc.local_instalacao_sap;
      if (!sapCode || !localInstStr.includes(sapCode)) continue;

      let rank = 6;
      if (ctReg && loc.regional_id === ctReg && loc.divisao_id === ctDiv && loc.segmento_id === ctSeg) {
        rank = 0;
      } else if (ctReg && loc.regional_id === ctReg && loc.divisao_id === ctDiv) {
        rank = 1;
      } else if (ctReg && loc.regional_id === ctReg && loc.segmento_id === ctSeg) {
        rank = 2;
      } else if (ctReg && loc.regional_id === ctReg) {
        rank = 3;
      } else if (ctDiv && loc.divisao_id === ctDiv && loc.segmento_id === ctSeg) {
        rank = 4;
      } else if (ctSeg && loc.segmento_id === ctSeg) {
        rank = 5;
      }

      const lenCodigo = sapCode.length;
      const locId = String(loc.id ?? '');

      if (
        rank < melhorRank ||
        (rank === melhorRank &&
          (lenCodigo > maiorTamanhoCodigo ||
            (lenCodigo === maiorTamanhoCodigo && (!melhorId || locId < melhorId))))
      ) {
        melhorRank = rank;
        maiorTamanhoCodigo = lenCodigo;
        melhorId = locId;
        melhorLocal = loc.local;
      }
    }

    return melhorLocal || fallbackExtractSapStation(localInstStr);
  };
}

function fallbackExtractSapStation(rawLocalInst: unknown): string {
  const s = typeof rawLocalInst === 'string' ? rawLocalInst.trim() : '';
  if (!s) return 'NAO_INFORMADO';
  const parts = s.split('-');
  if (parts.length >= 3 && parts[2]) {
    const code = parts[2].trim();
    return code.length === 4 && code.startsWith('S') ? code.slice(1) : code;
  }
  return s;
}

function countByField(
  rows: Array<Record<string, unknown>>,
  field: string,
  fallback = 'NAO_INFORMADO',
): Record<string, number> {
  const counts: Record<string, number> = {};
  for (const row of rows) {
    const raw = row[field];
    const key =
      typeof raw === 'string' && raw.trim().length > 0 ? raw.trim() : fallback;
    counts[key] = (counts[key] ?? 0) + 1;
  }
  return counts;
}

const ResumoOperacionalArgs = z
  .object({
    divisao: z.string().max(60).optional(),
    local: z.string().max(80).optional(),
  })
  .strict();

const AnalisarAgrupamentoArgs = z
  .object({
    entidade: z.enum(['notas_sap', 'tarefas', 'ordens_sap', 'ats', 'sis']),
    agrupar_por: z
      .enum([
        'subestacao_local',
        'equipamento',
        'sala',
        'prioridade',
        'status',
        'tipo',
        'centro_trabalho',
        'divisao',
        'executor',
        'coordenador',
        'mes',
      ])
      .default('subestacao_local'),
    situacao: z.enum(['todas', 'abertas', 'concluidas']).default('todas'),
    local: z.string().max(80).optional(),
    sala: z.string().max(40).optional(),
    equipamento: z.string().max(40).optional(),
    busca: z.string().max(80).optional(),
    tipo: z.string().max(20).optional(),
    prioridade: z.string().max(30).optional(),
    data_inicial: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
    data_final: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
    top_n: z.number().int().min(1).max(50).default(20),
  })
  .strict();

const ConsultarTarefasArgs = z
  .object({
    busca: z.string().max(80).optional(),
    status: z.string().max(30).optional(),
    divisao: z.string().max(60).optional(),
    local: z.string().max(80).optional(),
    prioridade: z.string().max(30).optional(),
    data_inicial: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
    data_final: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
    apenas_abertas: z.boolean().default(true),
    limite: z.number().int().min(1).max(100).default(20),
    offset: z.number().int().min(0).max(10000).default(0),
  })
  .strict();

const ConsultarNotasSapArgs = z
  .object({
    busca: z.string().max(80).optional(),
    local: z.string().max(80).optional(),
    sala: z.string().max(40).optional(),
    equipamento: z.string().max(40).optional(),
    tipo: z.string().max(20).optional(),
    prioridade: z.string().max(30).optional(),
    centro_trabalho: z.string().max(40).optional(),
    situacao: z.enum(['abertas', 'concluidas', 'todas']).optional(),
    apenas_abertas: z.boolean().optional(),
    limite: z.number().int().min(1).max(200).default(50),
    offset: z.number().int().min(0).max(10000).default(0),
  })
  .strict();

const DetalharNotaSapArgs = z
  .object({
    numero_nota: z.string().min(3).max(30),
  })
  .strict();

const ConsultarImagensAnexosDefeitosArgs = z
  .object({
    numero_nota: z.string().max(120).optional(),
    sala: z.string().max(40).optional(),
    equipamento: z.string().max(40).optional(),
    local: z.string().max(80).optional(),
    busca: z.string().max(80).optional(),
    prioridade: z.string().max(30).optional(),
    situacao: z.enum(['todas', 'abertas', 'concluidas']).optional(),
    apenas_midia_visual: z.boolean().default(true),
    limite: z.number().int().min(1).max(24).default(12),
  })
  .strict();

const ConsultarOrdensArgs = z
  .object({
    busca: z.string().max(80).optional(),
    tipo: z.string().max(20).optional(),
    centro_trabalho: z.string().max(40).optional(),
    apenas_abertas: z.boolean().default(true),
    limite: z.number().int().min(1).max(100).default(20),
    offset: z.number().int().min(0).max(10000).default(0),
  })
  .strict();

const ConsultarAtsArgs = z
  .object({
    busca: z.string().max(80).optional(),
    centro_trabalho: z.string().max(40).optional(),
    apenas_abertas: z.boolean().default(true),
    limite: z.number().int().min(1).max(100).default(20),
    offset: z.number().int().min(0).max(10000).default(0),
  })
  .strict();

const ConsultarSisArgs = z
  .object({
    busca: z.string().max(80).optional(),
    centro_trabalho: z.string().max(40).optional(),
    apenas_abertas: z.boolean().default(true),
    limite: z.number().int().min(1).max(100).default(20),
    offset: z.number().int().min(0).max(10000).default(0),
  })
  .strict();

/**
 * Constroi o catalogo unificado de ferramentas deterministas (Read-Only).
 * Todas as consultas respeitam estritamente o perfil organizacional (Regional / Divisao / Segmentos) do usuario logado
 * e processam agregacoes/rankings sobre 100% dos registros do escopo (sem teto de 30 linhas).
 */
export function buildUnifiedToolCatalog(
  config: AppConfig,
  logger: StructuredLogger,
): UnifiedToolDefinition[] {
  if (config.dataMode === 'synthetic') {
    return [
      {
        name: 'resumo_programacao',
        title: 'Resumo da Programacao (Sintetico)',
        description:
          'Calcula indicadores agregados deterministas da programacao sintetica (totais por status, segmento, equipe e horas).',
        parametersJsonSchema: {
          type: 'object',
          properties: {
            data_inicial: { type: 'string', description: 'Data YYYY-MM-DD' },
            data_final: { type: 'string', description: 'Data YYYY-MM-DD' },
            segmento: {
              type: 'string',
              enum: ['SUBESTACAO', 'LINHA_TRANSMISSAO', 'OPERACAO'],
            },
            equipe: { type: 'string' },
            local: { type: 'string' },
          },
          additionalProperties: false,
        },
        execute: async (rawArgs) => summarizeSchedule(rawArgs as never),
      },
      {
        name: 'consultar_atividades',
        title: 'Consultar Atividades (Sintetico)',
        description:
          'Lista atividades sinteticas com filtros por periodo, segmento, equipe, status e local.',
        parametersJsonSchema: {
          type: 'object',
          properties: {
            data_inicial: { type: 'string' },
            data_final: { type: 'string' },
            segmento: {
              type: 'string',
              enum: ['SUBESTACAO', 'LINHA_TRANSMISSAO', 'OPERACAO'],
            },
            equipe: { type: 'string' },
            status: { type: 'string', enum: ['PROG', 'ANDA', 'CONC', 'CANC', 'RPGR'] },
            local: { type: 'string' },
            limite: { type: 'integer' },
            offset: { type: 'integer' },
          },
          additionalProperties: false,
        },
        execute: async (rawArgs) =>
          queryActivities({
            limite: 10,
            offset: 0,
            ...(rawArgs as Record<string, unknown>),
          } as never),
      },
    ];
  }

  const emptyFullRes = Promise.resolve({
    rows: [] as Array<Record<string, unknown>>,
    totalCount: 0,
  });

  return [
    {
      name: 'resumo_operacional',
      title: 'Resumo Operacional Deterministico (100% do Escopo)',
      description:
        'Calcula contagens exatas sobre 100% dos registros do escopo do usuario logado (Regional/Divisao/Segmentos) para Tarefas, Notas SAP (abertas e concluidas, excluindo MREL), Ordens, ATs e SIs.',
      zodInputSchema: ResumoOperacionalArgs,
      parametersJsonSchema: {
        type: 'object',
        properties: {
          divisao: {
            type: 'string',
            description: 'Filtro opcional adicional de divisao nas tarefas.',
          },
          local: {
            type: 'string',
            description: 'Filtro opcional por subestacao/local ou prefixo de local_instalacao (ex.: TSD, TSA, PRI).',
          },
        },
        additionalProperties: false,
      },
      execute: async (rawArgs, ctx) => {
        const started = Date.now();
        const input = ResumoOperacionalArgs.parse(rawArgs ?? {});
        const scope = ctx?.userScope;
        const div = input.divisao ? sanitizePostgrestFilterTerm(input.divisao) : '';
        const loc = input.local ? sanitizePostgrestFilterTerm(input.local) : '';

        const taskParams = new URLSearchParams({
          select: 'id,status,divisao,prioridade,local,horas_previstas',
          order: 'id.asc',
        });
        if (div) taskParams.append('divisao', `ilike.*${div}*`);
        if (loc) taskParams.append('local', `ilike.*${loc}*`);
        const canReadTasks = applyTaskUserScope(taskParams, scope);

        const notaParams = new URLSearchParams({
          select:
            'id,tipo,text_prioridade,status_sistema,status_usuario,centro_trabalho_responsavel,local_instalacao',
          order: 'id.asc',
        });
        if (loc) notaParams.append('local_instalacao', `ilike.*${loc}*`);
        const canReadNotas = applySapWorkCenterUserScope(
          notaParams,
          'centro_trabalho_responsavel',
          scope,
        );

        const ordemParams = new URLSearchParams({
          select: 'id,tipo,status_sistema,status_usuario,centro_trabalho_responsavel',
          order: 'id.asc',
        });
        if (loc) ordemParams.append('local_instalacao', `ilike.*${loc}*`);
        const canReadOrdens = applySapWorkCenterUserScope(
          ordemParams,
          'centro_trabalho_responsavel',
          scope,
        );

        const atParams = new URLSearchParams({
          select: 'id,status_usuario,status_sistema,cntr_trab,valido',
          order: 'id.asc',
        });
        if (loc) atParams.append('local_instalacao', `ilike.*${loc}*`);
        const canReadAts = applySapWorkCenterUserScope(atParams, 'cntr_trab', scope);

        const siParams = new URLSearchParams({
          select: 'id,tipo,status_usuario,status_sistema,cntr_trab',
          order: 'id.asc',
        });
        if (loc) siParams.append('local_instalacao', `ilike.*${loc}*`);
        const canReadSis = applySapWorkCenterUserScope(siParams, 'cntr_trab', scope);

        const [resolveLocal, tasksRes, notasRes, ordensRes, atsRes, sisRes] = await Promise.all([
          getLocaisResolver(config, ctx),
          canReadTasks ? postgrestFetchAllScoped(config, '/tasks', taskParams, ctx) : emptyFullRes,
          canReadNotas
            ? postgrestFetchAllScoped(config, '/notas_sap', notaParams, ctx)
            : emptyFullRes,
          canReadOrdens
            ? postgrestFetchAllScoped(config, '/ordens', ordemParams, ctx)
            : emptyFullRes,
          canReadAts ? postgrestFetchAllScoped(config, '/ats', atParams, ctx) : emptyFullRes,
          canReadSis ? postgrestFetchAllScoped(config, '/sis', siParams, ctx) : emptyFullRes,
        ]);

        const notasValidas: Array<Record<string, unknown>> = [];
        const notasAbertas: Array<Record<string, unknown>> = [];
        const notasConcluidas: Array<Record<string, unknown>> = [];

        for (const n of notasRes.rows) {
          const sit = classifyNotaSapSituation(n.status_sistema);
          if (sit === 'excluida_mrel') continue;
          const enriched = {
            ...n,
            subestacao_local: resolveLocal(n.local_instalacao, n.centro_trabalho_responsavel),
          };
          notasValidas.push(enriched);
          if (sit === 'aberta') notasAbertas.push(enriched);
          else notasConcluidas.push(enriched);
        }

        const tarefasAtivas = tasksRes.rows.filter(
          (t) => classifyTaskSituation(t.status) === 'aberta',
        );
        const tarefasConcluidas = tasksRes.rows.filter(
          (t) => classifyTaskSituation(t.status) === 'concluida',
        );

        logger.info('tool_resumo_operacional', {
          durationMs: Date.now() - started,
          scopedRoot: scope?.isRoot ?? null,
          notasProcessadas: notasRes.rows.length,
        });

        return {
          fonte: 'supabase_readonly_100_porcento',
          escopo_usuario: scope ? formatUserScopeSummary(scope) : null,
          filtros_aplicados: { divisao: div || null, local: loc || null },
          tarefas: {
            total_analisado: tasksRes.rows.length,
            ativas: tarefasAtivas.length,
            concluidas: tarefasConcluidas.length,
            por_status: countByField(tasksRes.rows, 'status'),
            ativas_por_divisao: countByField(tarefasAtivas, 'divisao'),
            ativas_por_prioridade: countByField(tarefasAtivas, 'prioridade', 'Normal'),
          },
          notas_sap: {
            total_bruto_no_banco: notasRes.totalCount,
            total_validas_sem_mrel: notasValidas.length,
            abertas: notasAbertas.length,
            concluidas: notasConcluidas.length,
            abertas_por_prioridade: countByField(
              notasAbertas,
              'text_prioridade',
              'Nao informada',
            ),
            abertas_por_subestacao_local: countByField(notasAbertas, 'subestacao_local'),
            concluidas_por_subestacao_local: countByField(notasConcluidas, 'subestacao_local'),
            abertas_por_tipo: countByField(notasAbertas, 'tipo'),
            abertas_por_centro_trabalho: countByField(
              notasAbertas,
              'centro_trabalho_responsavel',
            ),
          },
          ordens_sap: {
            total_analisado: ordensRes.rows.length,
            por_tipo: countByField(ordensRes.rows, 'tipo'),
            por_centro_trabalho: countByField(ordensRes.rows, 'centro_trabalho_responsavel'),
          },
          ats: {
            total_analisado: atsRes.rows.length,
            por_centro_trabalho: countByField(atsRes.rows, 'cntr_trab'),
          },
          sis: {
            total_analisado: sisRes.rows.length,
            por_tipo: countByField(sisRes.rows, 'tipo'),
          },
        };
      },
    },
    {
      name: 'analisar_agrupamento_operacional',
      title: 'Ranking e Agrupamento Analitico sobre 100% da Base do Escopo',
      description:
        'Varre 100% dos registros do escopo do usuario (sem limite de 30 linhas!) para responder perguntas de ranking, comparacao, "qual subestacao/equipamento/executor tem mais...", totais de concluidas vs abertas e distribuicoes por subestacao_local, equipamento, sala, prioridade, status, tipo, centro_trabalho, divisao, executor, coordenador ou mes.',
      zodInputSchema: AnalisarAgrupamentoArgs,
      parametersJsonSchema: {
        type: 'object',
        properties: {
          entidade: {
            type: 'string',
            enum: ['notas_sap', 'tarefas', 'ordens_sap', 'ats', 'sis'],
            description: 'Tabela operacional a contabilizar integralmente.',
          },
          agrupar_por: {
            type: 'string',
            enum: [
              'subestacao_local',
              'equipamento',
              'sala',
              'prioridade',
              'status',
              'tipo',
              'centro_trabalho',
              'divisao',
              'executor',
              'coordenador',
              'mes',
            ],
            description:
              'Dimensao do ranking/agrupamento (use subestacao_local para Subestacoes/LTs como TSD, TSA, PRI, BEA).',
          },
          situacao: {
            type: 'string',
            enum: ['todas', 'abertas', 'concluidas'],
            description:
              'Filtra quais registros entram na ordenacao principal do ranking: todas, apenas abertas ou apenas concluidas.',
          },
          local: {
            type: 'string',
            description: 'Filtro opcional de subestacao/local (ex.: TSD).',
          },
          sala: {
            type: 'string',
            description: 'Filtro opcional de sala/vao (ex.: 01K1, 15V9).',
          },
          equipamento: {
            type: 'string',
            description: 'Filtro opcional de equipamento SAP.',
          },
          busca: {
            type: 'string',
            description: 'Filtro opcional de texto na descricao/tarefa.',
          },
          tipo: { type: 'string', description: 'Filtro opcional de tipo (ex.: NM, N1).' },
          prioridade: { type: 'string', description: 'Filtro opcional de prioridade.' },
          data_inicial: { type: 'string', description: 'YYYY-MM-DD opcional.' },
          data_final: { type: 'string', description: 'YYYY-MM-DD opcional.' },
          top_n: {
            type: 'integer',
            description: 'Quantidade de grupos no ranking (1 a 50, padrao 20).',
          },
        },
        required: ['entidade', 'agrupar_por'],
        additionalProperties: false,
      },
      execute: async (rawArgs, ctx) => {
        const started = Date.now();
        const input = AnalisarAgrupamentoArgs.parse(rawArgs ?? {});
        const scope = ctx?.userScope;
        const resolveLocal = await getLocaisResolver(config, ctx);

        interface GroupAccumulator {
          grupo: string;
          total: number;
          abertas: number;
          concluidas: number;
        }
        const groups = new Map<string, GroupAccumulator>();
        let totalAnalisado = 0;
        let totalAbertas = 0;
        let totalConcluidas = 0;

        const addRecord = (rawGroupKey: unknown, isConcluida: boolean) => {
          const key =
            typeof rawGroupKey === 'string' && rawGroupKey.trim().length > 0
              ? rawGroupKey.trim()
              : 'NAO_INFORMADO';
          totalAnalisado++;
          if (isConcluida) totalConcluidas++;
          else totalAbertas++;

          let acc = groups.get(key);
          if (!acc) {
            acc = { grupo: key, total: 0, abertas: 0, concluidas: 0 };
            groups.set(key, acc);
          }
          acc.total++;
          if (isConcluida) acc.concluidas++;
          else acc.abertas++;
        };

        const extractMonth = (rawDate: unknown): string => {
          const s = typeof rawDate === 'string' ? rawDate.trim() : '';
          return s.length >= 7 ? s.slice(0, 7) : 'SEM_DATA';
        };

        const filterLocalUpper = input.local
          ? sanitizePostgrestFilterTerm(input.local).toUpperCase()
          : '';

        if (input.entidade === 'notas_sap') {
          const params = new URLSearchParams({
            select:
              'id,tipo,descricao,local_instalacao,sala,equipamento,text_prioridade,status_sistema,status_usuario,centro_trabalho_responsavel,criado_em,encerramento',
            order: 'id.asc',
          });
          if (!applySapWorkCenterUserScope(params, 'centro_trabalho_responsavel', scope)) {
            return {
              escopo_usuario: scope ? formatUserScopeSummary(scope) : null,
              total_analisado_100_porcento: 0,
              ranking: [],
            };
          }
          if (input.sala) {
            params.append('sala', `ilike.*${sanitizePostgrestFilterTerm(input.sala)}*`);
          }
          if (input.equipamento) {
            params.append(
              'equipamento',
              `ilike.*${sanitizePostgrestFilterTerm(input.equipamento)}*`,
            );
          }
          if (input.tipo) params.append('tipo', `ilike.${sanitizePostgrestFilterTerm(input.tipo)}`);
          if (input.prioridade) {
            params.append(
              'text_prioridade',
              `ilike.*${sanitizePostgrestFilterTerm(input.prioridade)}*`,
            );
          }
          if (input.busca) {
            const q = sanitizePostgrestFilterTerm(input.busca);
            if (q) params.append('descricao', `ilike.*${q}*`);
          }
          if (input.data_inicial) params.append('criado_em', `gte.${input.data_inicial}`);
          if (input.data_final) params.append('criado_em', `lte.${input.data_final}`);

          const { rows } = await postgrestFetchAllScoped(config, '/notas_sap', params, ctx);
          for (const row of rows) {
            const sit = classifyNotaSapSituation(row.status_sistema);
            if (sit === 'excluida_mrel') continue;
            const isConc = sit === 'concluida';
            if (input.situacao === 'abertas' && isConc) continue;
            if (input.situacao === 'concluidas' && !isConc) continue;

            const seLocal = resolveLocal(row.local_instalacao, row.centro_trabalho_responsavel);
            if (
              filterLocalUpper &&
              !seLocal.toUpperCase().includes(filterLocalUpper) &&
              !String(row.local_instalacao ?? '')
                .toUpperCase()
                .includes(filterLocalUpper)
            ) {
              continue;
            }

            let groupKey: unknown = seLocal;
            switch (input.agrupar_por) {
              case 'subestacao_local':
                groupKey = seLocal;
                break;
              case 'equipamento':
                groupKey = row.equipamento;
                break;
              case 'sala':
                groupKey = row.sala;
                break;
              case 'prioridade':
                groupKey = row.text_prioridade;
                break;
              case 'status':
                groupKey = row.status_usuario || row.status_sistema;
                break;
              case 'tipo':
                groupKey = row.tipo;
                break;
              case 'centro_trabalho':
                groupKey = row.centro_trabalho_responsavel;
                break;
              case 'mes':
                groupKey = extractMonth(isConc ? row.encerramento || row.criado_em : row.criado_em);
                break;
              default:
                groupKey = seLocal;
            }
            addRecord(groupKey, isConc);
          }
        } else if (input.entidade === 'tarefas') {
          const params = new URLSearchParams({
            select:
              'id,tarefa,status,divisao,regional,local,tipo,prioridade,executor,coordenador,data_inicio,data_fim',
            order: 'id.asc',
          });
          if (!applyTaskUserScope(params, scope)) {
            return {
              escopo_usuario: scope ? formatUserScopeSummary(scope) : null,
              total_analisado_100_porcento: 0,
              ranking: [],
            };
          }
          if (input.busca) {
            const q = sanitizePostgrestFilterTerm(input.busca);
            if (q) params.append('tarefa', `ilike.*${q}*`);
          }
          if (input.prioridade) {
            params.append('prioridade', `ilike.*${sanitizePostgrestFilterTerm(input.prioridade)}*`);
          }
          if (input.data_inicial) params.append('data_fim', `gte.${input.data_inicial}`);
          if (input.data_final) params.append('data_inicio', `lte.${input.data_final}`);

          const { rows } = await postgrestFetchAllScoped(config, '/tasks', params, ctx);
          for (const row of rows) {
            const sit = classifyTaskSituation(row.status);
            if (sit === 'cancelada') continue;
            const isConc = sit === 'concluida';
            if (input.situacao === 'abertas' && isConc) continue;
            if (input.situacao === 'concluidas' && !isConc) continue;

            const locVal = String(row.local ?? '');
            if (filterLocalUpper && !locVal.toUpperCase().includes(filterLocalUpper)) continue;

            let groupKey: unknown = row.local;
            switch (input.agrupar_por) {
              case 'subestacao_local':
                groupKey = row.local;
                break;
              case 'divisao':
                groupKey = row.divisao;
                break;
              case 'prioridade':
                groupKey = row.prioridade;
                break;
              case 'status':
                groupKey = row.status;
                break;
              case 'tipo':
                groupKey = row.tipo;
                break;
              case 'executor':
                groupKey = row.executor;
                break;
              case 'coordenador':
                groupKey = row.coordenador;
                break;
              case 'mes':
                groupKey = extractMonth(row.data_inicio);
                break;
              default:
                groupKey = row.local;
            }
            addRecord(groupKey, isConc);
          }
        } else {
          // ordens_sap, ats ou sis
          const tablePath =
            input.entidade === 'ordens_sap'
              ? '/ordens'
              : input.entidade === 'ats'
                ? '/ats'
                : '/sis';
          const ctCol =
            input.entidade === 'ordens_sap' ? 'centro_trabalho_responsavel' : 'cntr_trab';
          const selectCols =
            input.entidade === 'ordens_sap'
              ? 'id,tipo,texto_breve,local_instalacao,sala,equipamento,texto_prioridade,status_sistema,status_usuario,centro_trabalho_responsavel,inicio_base'
              : 'id,texto_breve,local_instalacao,cntr_trab,status_sistema,status_usuario,data_inicio';

          const params = new URLSearchParams({ select: selectCols, order: 'id.asc' });
          if (!applySapWorkCenterUserScope(params, ctCol, scope)) {
            return {
              escopo_usuario: scope ? formatUserScopeSummary(scope) : null,
              total_analisado_100_porcento: 0,
              ranking: [],
            };
          }
          if (input.busca) {
            const q = sanitizePostgrestFilterTerm(input.busca);
            if (q) params.append('texto_breve', `ilike.*${q}*`);
          }

          const { rows } = await postgrestFetchAllScoped(config, tablePath, params, ctx);
          for (const row of rows) {
            const isConc =
              classifyOrdemAtSiSituation(row.status_sistema, row.status_usuario) === 'concluida';
            if (input.situacao === 'abertas' && isConc) continue;
            if (input.situacao === 'concluidas' && !isConc) continue;

            const seLocal = resolveLocal(row.local_instalacao, row[ctCol]);
            if (
              filterLocalUpper &&
              !seLocal.toUpperCase().includes(filterLocalUpper) &&
              !String(row.local_instalacao ?? '')
                .toUpperCase()
                .includes(filterLocalUpper)
            ) {
              continue;
            }

            let groupKey: unknown = seLocal;
            switch (input.agrupar_por) {
              case 'subestacao_local':
                groupKey = seLocal;
                break;
              case 'equipamento':
                groupKey = row.equipamento;
                break;
              case 'sala':
                groupKey = row.sala;
                break;
              case 'prioridade':
                groupKey = row.texto_prioridade;
                break;
              case 'status':
                groupKey = row.status_usuario || row.status_sistema;
                break;
              case 'tipo':
                groupKey = row.tipo;
                break;
              case 'centro_trabalho':
                groupKey = row[ctCol];
                break;
              case 'mes':
                groupKey = extractMonth(row.inicio_base ?? row.data_inicio);
                break;
              default:
                groupKey = seLocal;
            }
            addRecord(groupKey, isConc);
          }
        }

        const sortKey: 'total' | 'abertas' | 'concluidas' =
          input.situacao === 'concluidas'
            ? 'concluidas'
            : input.situacao === 'abertas'
              ? 'abertas'
              : 'total';

        const sortedGroups = Array.from(groups.values()).sort(
          (a, b) => b[sortKey] - a[sortKey] || b.total - a.total,
        );

        const ranking = sortedGroups.slice(0, input.top_n).map((g, idx) => ({
          posicao: idx + 1,
          grupo: g.grupo,
          quantidade_no_criterio: g[sortKey],
          total_geral_do_grupo: g.total,
          abertas: g.abertas,
          concluidas: g.concluidas,
          percentual_do_total:
            totalAnalisado > 0 ? Number(((g[sortKey] / totalAnalisado) * 100).toFixed(1)) : 0,
        }));

        logger.info('tool_analisar_agrupamento_operacional', {
          entidade: input.entidade,
          agruparPor: input.agrupar_por,
          situacao: input.situacao,
          totalAnalisado,
          gruposDistintos: sortedGroups.length,
          durationMs: Date.now() - started,
        });

        return {
          fonte: 'supabase_readonly_100_porcento',
          amostragem_parcial: false,
          escopo_usuario: scope ? formatUserScopeSummary(scope) : null,
          criterio: {
            entidade: input.entidade,
            agrupar_por: input.agrupar_por,
            situacao: input.situacao,
          },
          total_analisado_100_porcento: totalAnalisado,
          total_abertas: totalAbertas,
          total_concluidas: totalConcluidas,
          total_grupos_distintos: sortedGroups.length,
          lider_ranking: ranking[0] ?? null,
          ranking,
        };
      },
    },
    {
      name: 'consultar_tarefas',
      title: 'Consultar Tarefas Operacionais',
      description:
        'Lista tarefas operacionais individuais permitidas ao perfil do usuario logado (ate 100 por pagina com offset). Para contagens totais ou rankings por local/executor/status sobre toda a base, use analisar_agrupamento_operacional.',
      zodInputSchema: ConsultarTarefasArgs,
      parametersJsonSchema: {
        type: 'object',
        properties: {
          busca: { type: 'string', description: 'Texto em tarefa, local, executor, ordem ou SI.' },
          status: { type: 'string', description: 'Codigo do status (ex.: PROG, ANDA, CONC).' },
          divisao: { type: 'string', description: 'Divisao.' },
          local: { type: 'string', description: 'Local ou subestacao.' },
          prioridade: { type: 'string' },
          data_inicial: { type: 'string', description: 'YYYY-MM-DD' },
          data_final: { type: 'string', description: 'YYYY-MM-DD' },
          apenas_abertas: { type: 'boolean', description: 'Exclui CONC e CANC (padrao true).' },
          limite: { type: 'integer', description: '1 a 100 (padrao 20).' },
          offset: { type: 'integer', description: 'Paginacao opcional (padrao 0).' },
        },
        additionalProperties: false,
      },
      execute: async (rawArgs, ctx) => {
        const input = ConsultarTarefasArgs.parse(rawArgs ?? {});
        const scope = ctx?.userScope;
        const params = new URLSearchParams({
          select:
            'id,tarefa,status,divisao,regional,local,tipo,prioridade,executor,coordenador,ordem,si,data_inicio,data_fim,horas_previstas,observacoes',
          order: 'data_inicio.asc.nullslast',
          limit: String(input.limite),
          offset: String(input.offset),
        });

        if (!applyTaskUserScope(params, scope)) {
          return {
            escopo_usuario: scope ? formatUserScopeSummary(scope) : null,
            total_encontrado: 0,
            retornados: 0,
            aviso_perfil:
              'Usuario sem perfil organizacional (Regional/Divisao/Segmento) vinculado.',
            tarefas: [],
          };
        }

        if (input.apenas_abertas && !input.status) {
          params.append('status', 'not.in.(CONC,CANC)');
        } else if (input.status) {
          params.append('status', `ilike.${sanitizePostgrestFilterTerm(input.status)}`);
        }
        if (input.divisao) {
          params.append('divisao', `ilike.*${sanitizePostgrestFilterTerm(input.divisao)}*`);
        }
        if (input.local) {
          params.append('local', `ilike.*${sanitizePostgrestFilterTerm(input.local)}*`);
        }
        if (input.prioridade) {
          params.append('prioridade', `ilike.*${sanitizePostgrestFilterTerm(input.prioridade)}*`);
        }
        if (input.data_inicial) {
          params.append('data_fim', `gte.${input.data_inicial}`);
        }
        if (input.data_final) {
          params.append('data_inicio', `lte.${input.data_final}`);
        }
        if (input.busca) {
          const q = sanitizePostgrestFilterTerm(input.busca);
          if (q) {
            params.set(
              'or',
              `(tarefa.ilike.*${q}*,local.ilike.*${q}*,executor.ilike.*${q}*,ordem.ilike.*${q}*,si.ilike.*${q}*)`,
            );
          }
        }
        const { rows, totalCount } = await postgrestGet(
          config,
          `/tasks?${params.toString()}`,
          ctx,
          { countExact: true },
        );
        const compactRows = rows.map((row) => {
          const obs = typeof row.observacoes === 'string' ? row.observacoes.trim() : '';
          return {
            ...row,
            observacoes: obs.length > 240 ? `${obs.slice(0, 237)}...` : obs || null,
          };
        });
        return {
          escopo_usuario: scope ? formatUserScopeSummary(scope) : null,
          total_encontrado: totalCount ?? compactRows.length,
          retornados: compactRows.length,
          offset: input.offset,
          tarefas: compactRows,
        };
      },
    },
    {
      name: 'consultar_notas_sap',
      title: 'Consultar Notas SAP (Listagem Detalhada)',
      description:
        'Lista Notas SAP individuais permitidas ao escopo do usuario (ate 100 por pagina com offset), ja enriquecidas com a Subestacao/Local oficial e situacao (aberta/concluida). ATENCAO: para perguntas de ranking, totais por subestacao/equipamento ou "qual subestacao tem mais notas...", use analisar_agrupamento_operacional que contabiliza 100% da base!',
      zodInputSchema: ConsultarNotasSapArgs,
      parametersJsonSchema: {
        type: 'object',
        properties: {
          busca: {
            type: 'string',
            description: 'Numero da nota, descricao, local_instalacao, equipamento ou ordem.',
          },
          local: {
            type: 'string',
            description: 'Codigo da subestacao ou trecho de local_instalacao (ex.: TSD, STSD).',
          },
          sala: { type: 'string', description: 'Sala/estrutura (ex.: 15V9).' },
          equipamento: { type: 'string', description: 'Codigo do equipamento SAP.' },
          tipo: { type: 'string', description: 'Tipo da nota (ex.: NM, N1, N2, N3).' },
          prioridade: { type: 'string', description: 'Texto de prioridade (ex.: Alta, Media).' },
          centro_trabalho: {
            type: 'string',
            description: 'Filtro adicional de centro de trabalho dentro do escopo permitido.',
          },
          situacao: {
            type: 'string',
            enum: ['abertas', 'concluidas', 'todas'],
            description:
              'Filtra notas abertas (MSPN/MSPR), concluidas (MSEN/CONC/ENCE) ou todas. Quando sala, equipamento ou busca e informado sem situacao, retorna todas por padrao.',
          },
          apenas_abertas: {
            type: 'boolean',
            description: 'Opcional: true para listar apenas abertas, false para todas.',
          },
          limite: { type: 'integer', description: '1 a 200 (padrao 50).' },
          offset: { type: 'integer', description: 'Paginacao opcional (padrao 0).' },
        },
        additionalProperties: false,
      },
      execute: async (rawArgs, ctx) => {
        const input = ConsultarNotasSapArgs.parse(rawArgs ?? {});
        const scope = ctx?.userScope;
        const resolveLocal = await getLocaisResolver(config, ctx);

        const hasTargetedEntityFilter = Boolean(
          input.sala?.trim() || input.equipamento?.trim() || input.busca?.trim(),
        );
        const effectiveSit: 'abertas' | 'concluidas' | 'todas' =
          input.situacao ??
          (typeof input.apenas_abertas === 'boolean'
            ? input.apenas_abertas
              ? 'abertas'
              : 'todas'
            : hasTargetedEntityFilter
              ? 'todas'
              : 'abertas');

        const buildCommonBaseParams = () => {
          const p = new URLSearchParams();
          applySapWorkCenterUserScope(
            p,
            'centro_trabalho_responsavel',
            scope,
            input.centro_trabalho,
          );
          p.append('status_sistema', 'not.ilike.*MREL*');
          if (input.local) {
            p.append('local_instalacao', `ilike.*${sanitizePostgrestFilterTerm(input.local)}*`);
          }
          if (input.sala) {
            p.append('sala', `ilike.*${sanitizePostgrestFilterTerm(input.sala)}*`);
          }
          if (input.equipamento) {
            p.append(
              'equipamento',
              `ilike.*${sanitizePostgrestFilterTerm(input.equipamento)}*`,
            );
          }
          if (input.tipo) {
            p.append('tipo', `ilike.${sanitizePostgrestFilterTerm(input.tipo)}`);
          }
          if (input.prioridade) {
            p.append(
              'text_prioridade',
              `ilike.*${sanitizePostgrestFilterTerm(input.prioridade)}*`,
            );
          }
          if (input.busca) {
            const q = sanitizePostgrestFilterTerm(input.busca);
            if (q) {
              p.set(
                'or',
                `(nota.ilike.*${q}*,descricao.ilike.*${q}*,local_instalacao.ilike.*${q}*,equipamento.ilike.*${q}*,ordem.ilike.*${q}*)`,
              );
            }
          }
          return p;
        };

        const checkParams = new URLSearchParams();
        if (
          !applySapWorkCenterUserScope(
            checkParams,
            'centro_trabalho_responsavel',
            scope,
            input.centro_trabalho,
          )
        ) {
          return {
            escopo_usuario: scope ? formatUserScopeSummary(scope) : null,
            total_encontrado: 0,
            retornados: 0,
            notas_sap: [],
          };
        }

        const listParams = buildCommonBaseParams();
        listParams.set(
          'select',
          'id,nota,tipo,descricao,local_instalacao,sala,equipamento,text_prioridade,status_sistema,status_usuario,centro_trabalho_responsavel,ordem,criado_em,conclusao_desejada,encerramento,notificacao',
        );
        listParams.set('order', 'criado_em.desc.nullslast');
        listParams.set('limit', String(input.limite));
        listParams.set('offset', String(input.offset));

        if (effectiveSit === 'abertas') {
          listParams.append('status_sistema', 'not.ilike.*MSEN*');
          listParams.append('status_sistema', 'not.ilike.*ENCE*');
          listParams.append('status_sistema', 'not.ilike.*CONC*');
          listParams.append('status_sistema', 'not.ilike.*CANC*');
        } else if (effectiveSit === 'concluidas') {
          listParams.append('status_sistema', 'ilike.*MSEN*');
        }

        const summaryParams = buildCommonBaseParams();
        summaryParams.set('select', 'id,status_sistema');
        summaryParams.set('order', 'id.asc');

        const [{ rows, totalCount }, allFilteredForSummary] = await Promise.all([
          postgrestGet(config, `/notas_sap?${listParams.toString()}`, ctx, {
            countExact: true,
          }),
          postgrestFetchAllScoped(config, '/notas_sap', summaryParams, ctx),
        ]);

        let totalAbertasFiltro = 0;
        let totalConcluidasFiltro = 0;
        for (const sRow of allFilteredForSummary.rows) {
          const sit = classifyNotaSapSituation(sRow.status_sistema);
          if (sit === 'aberta') totalAbertasFiltro++;
          else if (sit === 'concluida') totalConcluidasFiltro++;
        }

        const enrichedRows = rows.map((r) => ({
          ...r,
          subestacao_local: resolveLocal(r.local_instalacao, r.centro_trabalho_responsavel),
          situacao_sap: classifyNotaSapSituation(r.status_sistema),
        }));
        return {
          escopo_usuario: scope ? formatUserScopeSummary(scope) : null,
          filtro_situacao_aplicado_na_listagem: effectiveSit,
          resumo_exato_do_filtro: {
            total_geral_no_filtro: totalAbertasFiltro + totalConcluidasFiltro,
            total_abertas_no_filtro: totalAbertasFiltro,
            total_concluidas_no_filtro: totalConcluidasFiltro,
          },
          total_encontrado: totalCount ?? enrichedRows.length,
          retornados: enrichedRows.length,
          offset: input.offset,
          notas_sap: enrichedRows,
        };
      },
    },
    {
      name: 'detalhar_nota_sap',
      title: 'Detalhar Nota SAP com Analise, Anexos e Historico',
      description:
        'Busca os detalhes completos de uma Nota SAP especifica pelo numero (ex.: 11506705), respeitando o escopo Regional/Divisao/Segmentos do usuario logado.',
      zodInputSchema: DetalharNotaSapArgs,
      parametersJsonSchema: {
        type: 'object',
        properties: {
          numero_nota: {
            type: 'string',
            description: 'Numero da Nota SAP (ex.: 11506705).',
          },
        },
        required: ['numero_nota'],
        additionalProperties: false,
      },
      execute: async (rawArgs, ctx) => {
        const input = DetalharNotaSapArgs.parse(rawArgs ?? {});
        const scope = ctx?.userScope;
        const num = sanitizePostgrestFilterTerm(input.numero_nota);
        const { rows: notas } = await postgrestGet(
          config,
          `/notas_sap?nota=eq.${encodeURIComponent(num)}&select=*&limit=1`,
          ctx,
        );
        if (notas.length === 0) {
          return { encontrada: false, numero_nota: num };
        }
        const nota = notas[0];

        if (!isWorkCenterAllowedForScope(nota.centro_trabalho_responsavel, scope)) {
          return {
            encontrada: false,
            acesso_restrito_perfil: true,
            numero_nota: num,
            mensagem:
              'A Nota SAP solicitada pertence a um Centro de Trabalho fora do escopo organizacional (Regional/Divisao/Segmento) do usuario logado.',
            escopo_usuario: scope ? formatUserScopeSummary(scope) : null,
          };
        }

        const resolveLocal = await getLocaisResolver(config, ctx);
        const notaId = String(nota.id ?? '');
        const eq = typeof nota.equipamento === 'string' ? nota.equipamento.trim() : '';
        const sala = typeof nota.sala === 'string' ? nota.sala.trim() : '';

        const histParams = new URLSearchParams({
          equipamento: `eq.${eq}`,
          id: `neq.${notaId}`,
          select:
            'nota,tipo,descricao,sala,local_instalacao,centro_trabalho_responsavel,status_sistema,status_usuario,criado_em,encerramento,ordem',
          order: 'criado_em.desc.nullslast',
          limit: '25',
        });
        const canReadHist =
          Boolean(eq) &&
          applySapWorkCenterUserScope(histParams, 'centro_trabalho_responsavel', scope);

        const [analiseRes, anexosRes, historicoRes] = await Promise.all([
          postgrestGet(
            config,
            `/notas_sap_analises?nota_sap_id=eq.${encodeURIComponent(notaId)}&select=status_analise,diagnostico_previo,escopo_detalhado,observacoes_planejamento,necessita_desligamento,necessita_bloqueio,estimativa_horas,quantidade_tecnicos,requisitos_seguranca,analista_nome,updated_at&limit=1`,
            ctx,
          ).catch(() => ({ rows: [], totalCount: 0 })),
          postgrestGet(
            config,
            `/notas_sap_anexos?nota_sap_id=eq.${encodeURIComponent(notaId)}&anexo_derivado_de_id=is.null&select=id,nome_original,nome_arquivo,caminho_arquivo,bucket,tipo_arquivo,mime_type,tamanho_bytes,legenda,origem,relevante_analise`,
            ctx,
          ).catch(() => ({ rows: [], totalCount: 0 })),
          canReadHist
            ? postgrestGet(config, `/notas_sap?${histParams.toString()}`, ctx, {
                countExact: true,
              }).catch(() => ({ rows: [], totalCount: 0 }))
            : Promise.resolve({ rows: [], totalCount: 0 }),
        ]);

        const enrichAnexoRow = async (a: Record<string, unknown>) => {
          const anexoId = typeof a.id === 'string' ? a.id.trim() : '';
          const fileName = String(a.nome_original ?? a.nome_arquivo ?? '');
          const detected = await probeStorageMediaHeader({
            config,
            bucket: typeof a.bucket === 'string' ? a.bucket : 'notas-sap-anexos',
            caminhoArquivo: typeof a.caminho_arquivo === 'string' ? a.caminho_arquivo : '',
            fallbackMime: typeof a.mime_type === 'string' ? a.mime_type : undefined,
            fileName,
            userBearerToken: ctx?.userBearerToken,
          });
          const urls =
            anexoId && scope?.userId
              ? buildSignedNotaAnexoUrls({
                  config,
                  gatewayApiBaseUrl: ctx?.gatewayApiBaseUrl,
                  anexoId,
                  userId: scope.userId,
                })
              : null;
          return {
            id_anexo: anexoId || null,
            nome_original: a.nome_original ?? a.nome_arquivo ?? null,
            legenda: a.legenda ?? null,
            tipo_midia: detected.mediaType,
            mime_real: detected.mimeType,
            video_sap_salvo_como_jpg: detected.disguisedVideoAsImage,
            tamanho_kb:
              typeof a.tamanho_bytes === 'number'
                ? Math.round(a.tamanho_bytes / 102.4) / 10
                : null,
            relevante_analise: Boolean(a.relevante_analise),
            url_midia: urls?.viewUrl ?? null,
            url_download: urls?.downloadUrl ?? null,
          };
        };

        const enrichedAnexosNota = await Promise.all(anexosRes.rows.map(enrichAnexoRow));
        const subLocalNota = resolveLocal(
          nota.local_instalacao,
          nota.centro_trabalho_responsavel,
        );
        const sitNota = classifyNotaSapSituation(nota.status_sistema);

        if (ctx?.onMediaCollected && enrichedAnexosNota.length > 0) {
          const collectedFromDetail: CollectedMediaGalleryItem[] = enrichedAnexosNota
            .filter((a) => Boolean(a.id_anexo && a.url_midia))
            .map((a) => ({
              id_anexo: String(a.id_anexo),
              nota: String(nota.nota ?? num),
              situacao_sap: sitNota,
              prioridade:
                typeof nota.text_prioridade === 'string' ? nota.text_prioridade : null,
              subestacao_local: subLocalNota,
              sala: sala || null,
              equipamento: eq || null,
              descricao_defeito:
                typeof nota.descricao === 'string' ? nota.descricao : null,
              nome_arquivo: String(a.nome_original ?? 'anexo'),
              tipo_midia: a.tipo_midia,
              mime_real: a.mime_real,
              video_sap_salvo_como_jpg: a.video_sap_salvo_como_jpg,
              tamanho_kb: a.tamanho_kb,
              url_midia: String(a.url_midia),
              url_download: String(a.url_download ?? a.url_midia),
            }));
          if (collectedFromDetail.length > 0) {
            ctx.onMediaCollected(collectedFromDetail);
          }
        }

        return {
          encontrada: true,
          escopo_usuario: scope ? formatUserScopeSummary(scope) : null,
          subestacao_local: subLocalNota,
          situacao_sap: sitNota,
          nota_sap: nota,
          analise_tecnica: analiseRes.rows[0] ?? null,
          anexos_da_nota: enrichedAnexosNota.map(
            ({ url_midia: _u, url_download: _d, ...metaOnly }) => metaOnly,
          ),
          galeria_visual_automatica:
            enrichedAnexosNota.length > 0
              ? 'As fotos/videos desta nota serao exibidos automaticamente na galeria visual da interface.'
              : null,
          historico_mesmo_equipamento: {
            equipamento: eq || null,
            sala: sala || null,
            total_notas_historico: historicoRes.totalCount ?? historicoRes.rows.length,
            ultimas_notas: historicoRes.rows,
          },
        };
      },
    },
    {
      name: 'consultar_ordens_sap',
      title: 'Consultar Ordens de Manutencao SAP',
      description:
        'Lista Ordens de Manutencao SAP individuais permitidas ao perfil do usuario logado (ate 100 por pagina com offset). Para rankings/totais sobre toda a base, use analisar_agrupamento_operacional.',
      zodInputSchema: ConsultarOrdensArgs,
      parametersJsonSchema: {
        type: 'object',
        properties: {
          busca: { type: 'string' },
          tipo: { type: 'string' },
          centro_trabalho: { type: 'string' },
          apenas_abertas: { type: 'boolean' },
          limite: { type: 'integer', description: '1 a 100 (padrao 20).' },
          offset: { type: 'integer', description: 'Paginacao opcional (padrao 0).' },
        },
        additionalProperties: false,
      },
      execute: async (rawArgs, ctx) => {
        const input = ConsultarOrdensArgs.parse(rawArgs ?? {});
        const scope = ctx?.userScope;
        const resolveLocal = await getLocaisResolver(config, ctx);
        const params = new URLSearchParams({
          select:
            'id,ordem,tipo,texto_breve,denominacao_objeto,local_instalacao,sala,equipamento,status_sistema,status_usuario,centro_trabalho_responsavel,inicio_base,fim_base,tolerancia,codigo_si,codigo_at,texto_prioridade',
          order: 'inicio_base.desc.nullslast',
          limit: String(input.limite),
          offset: String(input.offset),
        });

        if (
          !applySapWorkCenterUserScope(
            params,
            'centro_trabalho_responsavel',
            scope,
            input.centro_trabalho,
          )
        ) {
          return {
            escopo_usuario: scope ? formatUserScopeSummary(scope) : null,
            total_encontrado: 0,
            retornados: 0,
            ordens: [],
          };
        }

        if (input.apenas_abertas) {
          params.append('status_sistema', 'not.ilike.*ENCE*');
        }
        if (input.tipo) {
          params.append('tipo', `ilike.${sanitizePostgrestFilterTerm(input.tipo)}`);
        }
        if (input.busca) {
          const q = sanitizePostgrestFilterTerm(input.busca);
          if (q) {
            params.set(
              'or',
              `(ordem.ilike.*${q}*,texto_breve.ilike.*${q}*,local_instalacao.ilike.*${q}*,equipamento.ilike.*${q}*)`,
            );
          }
        }
        const { rows, totalCount } = await postgrestGet(
          config,
          `/ordens?${params.toString()}`,
          ctx,
          { countExact: true },
        );
        return {
          escopo_usuario: scope ? formatUserScopeSummary(scope) : null,
          total_encontrado: totalCount ?? rows.length,
          retornados: rows.length,
          offset: input.offset,
          ordens: rows.map((r) => ({
            ...r,
            subestacao_local: resolveLocal(
              r.local_instalacao,
              r.centro_trabalho_responsavel,
            ),
          })),
        };
      },
    },
    {
      name: 'consultar_ats',
      title: 'Consultar Autorizacoes de Trabalho (ATs)',
      description:
        'Lista Autorizacoes de Trabalho (ATs) permitidas ao perfil do usuario logado (ate 100 por pagina com offset). Para rankings/totais sobre toda a base, use analisar_agrupamento_operacional.',
      zodInputSchema: ConsultarAtsArgs,
      parametersJsonSchema: {
        type: 'object',
        properties: {
          busca: { type: 'string' },
          centro_trabalho: { type: 'string' },
          apenas_abertas: { type: 'boolean' },
          limite: { type: 'integer', description: '1 a 100 (padrao 20).' },
          offset: { type: 'integer', description: 'Paginacao opcional (padrao 0).' },
        },
        additionalProperties: false,
      },
      execute: async (rawArgs, ctx) => {
        const input = ConsultarAtsArgs.parse(rawArgs ?? {});
        const scope = ctx?.userScope;
        const resolveLocal = await getLocaisResolver(config, ctx);
        const params = new URLSearchParams({
          select:
            'id,autorz_trab,texto_breve,local_instalacao,cntr_trab,status_usuario,status_sistema,data_inicio,data_fim,valido,si',
          order: 'data_inicio.desc.nullslast',
          limit: String(input.limite),
          offset: String(input.offset),
        });

        if (!applySapWorkCenterUserScope(params, 'cntr_trab', scope, input.centro_trabalho)) {
          return {
            escopo_usuario: scope ? formatUserScopeSummary(scope) : null,
            total_encontrado: 0,
            retornados: 0,
            ats: [],
          };
        }

        if (input.apenas_abertas) {
          params.append('status_sistema', 'not.ilike.*ENCE*');
        }
        if (input.busca) {
          const q = sanitizePostgrestFilterTerm(input.busca);
          if (q) {
            params.set(
              'or',
              `(autorz_trab.ilike.*${q}*,texto_breve.ilike.*${q}*,local_instalacao.ilike.*${q}*,si.ilike.*${q}*)`,
            );
          }
        }
        const { rows, totalCount } = await postgrestGet(
          config,
          `/ats?${params.toString()}`,
          ctx,
          { countExact: true },
        );
        return {
          escopo_usuario: scope ? formatUserScopeSummary(scope) : null,
          total_encontrado: totalCount ?? rows.length,
          retornados: rows.length,
          offset: input.offset,
          ats: rows.map((r) => ({
            ...r,
            subestacao_local: resolveLocal(r.local_instalacao, r.cntr_trab),
          })),
        };
      },
    },
    {
      name: 'consultar_sis',
      title: 'Consultar Solicitacoes de Impedimento (SIs)',
      description:
        'Lista Solicitacoes de Impedimento (SIs) permitidas ao perfil do usuario logado (ate 100 por pagina com offset). Para rankings/totais sobre toda a base, use analisar_agrupamento_operacional.',
      zodInputSchema: ConsultarSisArgs,
      parametersJsonSchema: {
        type: 'object',
        properties: {
          busca: { type: 'string' },
          centro_trabalho: { type: 'string' },
          apenas_abertas: { type: 'boolean' },
          limite: { type: 'integer', description: '1 a 100 (padrao 20).' },
          offset: { type: 'integer', description: 'Paginacao opcional (padrao 0).' },
        },
        additionalProperties: false,
      },
      execute: async (rawArgs, ctx) => {
        const input = ConsultarSisArgs.parse(rawArgs ?? {});
        const scope = ctx?.userScope;
        const resolveLocal = await getLocaisResolver(config, ctx);
        const params = new URLSearchParams({
          select:
            'id,solicitacao,tipo,texto_breve,local_instalacao,cntr_trab,status_usuario,status_sistema,data_inicio,data_fim,hora_inicio,hora_fim,valido,atrib_at',
          order: 'data_inicio.desc.nullslast',
          limit: String(input.limite),
          offset: String(input.offset),
        });

        if (!applySapWorkCenterUserScope(params, 'cntr_trab', scope, input.centro_trabalho)) {
          return {
            escopo_usuario: scope ? formatUserScopeSummary(scope) : null,
            total_encontrado: 0,
            retornados: 0,
            sis: [],
          };
        }

        if (input.apenas_abertas) {
          params.append('status_sistema', 'not.ilike.*ENCE*');
        }
        if (input.busca) {
          const q = sanitizePostgrestFilterTerm(input.busca);
          if (q) {
            params.set(
              'or',
              `(solicitacao.ilike.*${q}*,texto_breve.ilike.*${q}*,local_instalacao.ilike.*${q}*,atrib_at.ilike.*${q}*)`,
            );
          }
        }
        const { rows, totalCount } = await postgrestGet(
          config,
          `/sis?${params.toString()}`,
          ctx,
          { countExact: true },
        );
        return {
          escopo_usuario: scope ? formatUserScopeSummary(scope) : null,
          total_encontrado: totalCount ?? rows.length,
          retornados: rows.length,
          offset: input.offset,
          sis: rows.map((r) => ({
            ...r,
            subestacao_local: resolveLocal(r.local_instalacao, r.cntr_trab),
          })),
        };
      },
    },
    {
      name: 'consultar_imagens_anexos_defeitos',
      title: 'Consultar Fotos, Videos e Anexos de Defeitos SAP',
      description:
        'Recupera fotos, videos (incluindo videos do SAP GOS salvos como .jpg) e documentos anexados as Notas SAP do escopo do usuario logado, filtrando por sala (ex.: 01K1), equipamento (ex.: 11344356), subestacao/local (ex.: TSD), numero_nota ou palavra-chave do defeito (ex.: oleo, ventilador, vazamento). Retorna URLs assinadas prontas para exibir na galeria visual ```media``` do chat.',
      zodInputSchema: ConsultarImagensAnexosDefeitosArgs,
      parametersJsonSchema: {
        type: 'object',
        properties: {
          numero_nota: {
            type: 'string',
            description:
              'Numero de uma Nota SAP ou lista separada por virgula (ex.: "11591587" ou "11591587, 11581899").',
          },
          sala: {
            type: 'string',
            description: 'Sala/vao da subestacao (ex.: "01K1", "15V9").',
          },
          equipamento: {
            type: 'string',
            description: 'Codigo do equipamento SAP (ex.: "11344356").',
          },
          local: {
            type: 'string',
            description: 'Subestacao/LT ou trecho de local_instalacao (ex.: "TSD", "TSA", "PRI").',
          },
          busca: {
            type: 'string',
            description:
              'Palavra-chave do defeito na descricao da nota ou legenda (ex.: "oleo", "ventilador", "isolador").',
          },
          prioridade: {
            type: 'string',
            description: 'Filtro opcional por prioridade da nota.',
          },
          situacao: {
            type: 'string',
            enum: ['todas', 'abertas', 'concluidas'],
            description:
              'Filtra anexos de notas abertas, concluidas ou todas (padrao: todas, priorizando notas abertas no topo).',
          },
          apenas_midia_visual: {
            type: 'boolean',
            description:
              'Se true (padrao), prioriza fotos e videos visuais; se false, inclui PDFs/documentos.',
          },
          limite: {
            type: 'integer',
            description: 'Quantidade maxima de evidencias visuais a retornar (1 a 24, padrao 12).',
          },
        },
        additionalProperties: false,
      },
      execute: async (rawArgs, ctx) => {
        const started = Date.now();
        const input = ConsultarImagensAnexosDefeitosArgs.parse(rawArgs ?? {});
        const scope = ctx?.userScope;

        if (
          scope &&
          !scope.isRoot &&
          (!scope.hasConfiguredProfile || scope.allowedCentrosTrabalho.length === 0)
        ) {
          return {
            escopo_usuario: formatUserScopeSummary(scope),
            total_anexos_encontrados: 0,
            total_notas_com_anexo: 0,
            evidencias: [],
          };
        }

        const resolveLocal = await getLocaisResolver(config, ctx);
        const params = new URLSearchParams({
          anexo_derivado_de_id: 'is.null',
          select:
            'id,nota_sap_id,nome_original,nome_arquivo,caminho_arquivo,bucket,tipo_arquivo,mime_type,tamanho_bytes,legenda,relevante_analise,created_at,notas_sap!inner(id,nota,tipo,descricao,sala,equipamento,local_instalacao,centro_trabalho_responsavel,text_prioridade,status_sistema,criado_em,encerramento)',
          order: 'created_at.desc',
          limit: '150',
        });

        if (scope && !scope.isRoot) {
          params.append(
            'notas_sap.centro_trabalho_responsavel',
            formatPostgrestInList(scope.allowedCentrosTrabalho),
          );
        }

        const noteTokens = (input.numero_nota ?? '')
          .split(/[,;\s]+/)
          .map((t) => sanitizePostgrestFilterTerm(t))
          .filter((t) => t.length >= 3);

        if (noteTokens.length === 1) {
          params.append('notas_sap.nota', `eq.${noteTokens[0]}`);
        } else if (noteTokens.length > 1) {
          params.append('notas_sap.nota', formatPostgrestInList(noteTokens));
        } else {
          params.append('notas_sap.status_sistema', 'not.ilike.*MREL*');
        }

        if (input.sala) {
          params.append(
            'notas_sap.sala',
            `ilike.*${sanitizePostgrestFilterTerm(input.sala)}*`,
          );
        }
        if (input.equipamento) {
          params.append(
            'notas_sap.equipamento',
            `ilike.*${sanitizePostgrestFilterTerm(input.equipamento)}*`,
          );
        }
        if (input.local) {
          params.append(
            'notas_sap.local_instalacao',
            `ilike.*${sanitizePostgrestFilterTerm(input.local)}*`,
          );
        }
        if (input.prioridade) {
          params.append(
            'notas_sap.text_prioridade',
            `ilike.*${sanitizePostgrestFilterTerm(input.prioridade)}*`,
          );
        }
        if (input.busca) {
          const q = sanitizePostgrestFilterTerm(input.busca);
          if (q) {
            params.append(
              'notas_sap.or',
              `(nota.ilike.*${q}*,descricao.ilike.*${q}*,local_instalacao.ilike.*${q}*,equipamento.ilike.*${q}*,sala.ilike.*${q}*)`,
            );
          }
        }

        const { rows, totalCount } = await postgrestGet<Record<string, unknown>>(
          config,
          `/notas_sap_anexos?${params.toString()}`,
          ctx,
          { countExact: true },
        );

        const targetSituacao = input.situacao ?? 'todas';

        interface CandidateRow {
          anexo: Record<string, unknown>;
          notaObj: Record<string, unknown>;
          situacaoSap: 'aberta' | 'concluida' | 'excluida_mrel';
          subestacaoLocal: string;
        }

        const candidates: CandidateRow[] = [];
        for (const r of rows) {
          const rawNota = r.notas_sap;
          const notaObj = (
            Array.isArray(rawNota) ? rawNota[0] : rawNota
          ) as Record<string, unknown> | undefined;
          if (!notaObj) continue;

          if (!isWorkCenterAllowedForScope(notaObj.centro_trabalho_responsavel, scope)) {
            continue;
          }

          const situacaoSap = classifyNotaSapSituation(notaObj.status_sistema);
          if (noteTokens.length === 0 && situacaoSap === 'excluida_mrel') continue;
          if (targetSituacao === 'abertas' && situacaoSap !== 'aberta') continue;
          if (targetSituacao === 'concluidas' && situacaoSap !== 'concluida') continue;

          if (input.apenas_midia_visual) {
            const tipoArq = String(r.tipo_arquivo ?? '').toLowerCase();
            const mime = String(r.mime_type ?? '').toLowerCase();
            const fname = String(r.nome_original ?? r.nome_arquivo ?? '').toLowerCase();
            const isPdfOrDoc =
              tipoArq === 'pdf' ||
              tipoArq === 'documento' ||
              mime === 'application/pdf' ||
              /\.(pdf|docx?|xlsx?|csv|txt)$/.test(fname);
            if (isPdfOrDoc) continue;
          }

          const subestacaoLocal = resolveLocal(
            notaObj.local_instalacao,
            notaObj.centro_trabalho_responsavel,
          );
          candidates.push({ anexo: r, notaObj, situacaoSap, subestacaoLocal });
        }

        // Prioriza notas abertas primeiro, depois marcadas como relevantes na analise, depois mais recentes
        candidates.sort((a, b) => {
          const aOpen = a.situacaoSap === 'aberta' ? 0 : 1;
          const bOpen = b.situacaoSap === 'aberta' ? 0 : 1;
          if (aOpen !== bOpen) return aOpen - bOpen;

          const aRel = a.anexo.relevante_analise ? 0 : 1;
          const bRel = b.anexo.relevante_analise ? 0 : 1;
          if (aRel !== bRel) return aRel - bRel;

          const aDate = String(a.notaObj.criado_em ?? '');
          const bDate = String(b.notaObj.criado_em ?? '');
          return bDate.localeCompare(aDate);
        });

        const notasDistintasSet = new Set(
          candidates.map((c) => String(c.notaObj.nota ?? '')),
        );
        const selected = candidates.slice(0, input.limite);

        const evidencias = await Promise.all(
          selected.map(async ({ anexo, notaObj, situacaoSap, subestacaoLocal }) => {
            const anexoId = String(anexo.id ?? '').trim();
            const fileName = String(
              anexo.nome_original ?? anexo.nome_arquivo ?? 'evidencia.jpg',
            );
            const detected = await probeStorageMediaHeader({
              config,
              bucket:
                typeof anexo.bucket === 'string'
                  ? anexo.bucket
                  : 'notas-sap-anexos',
              caminhoArquivo:
                typeof anexo.caminho_arquivo === 'string'
                  ? anexo.caminho_arquivo
                  : '',
              fallbackMime:
                typeof anexo.mime_type === 'string'
                  ? anexo.mime_type
                  : undefined,
              fileName,
              userBearerToken: ctx?.userBearerToken,
            });

            const urls =
              anexoId && (scope?.userId || ctx?.gatewayApiBaseUrl)
                ? buildSignedNotaAnexoUrls({
                    config,
                    gatewayApiBaseUrl: ctx?.gatewayApiBaseUrl,
                    anexoId,
                    userId: scope?.userId,
                  })
                : null;

            return {
              id_anexo: anexoId,
              nota: String(notaObj.nota ?? ''),
              situacao_sap: situacaoSap,
              prioridade: notaObj.text_prioridade ?? null,
              subestacao_local: subestacaoLocal,
              sala: notaObj.sala ?? null,
              equipamento: notaObj.equipamento ?? null,
              descricao_defeito: notaObj.descricao ?? null,
              criado_em: notaObj.criado_em ?? null,
              nome_arquivo: fileName,
              legenda: anexo.legenda ?? null,
              tipo_midia: detected.mediaType,
              mime_real: detected.mimeType,
              video_sap_salvo_como_jpg: detected.disguisedVideoAsImage,
              tamanho_kb:
                typeof anexo.tamanho_bytes === 'number'
                  ? Math.round(anexo.tamanho_bytes / 102.4) / 10
                  : null,
              url_midia: urls?.viewUrl ?? null,
              url_download: urls?.downloadUrl ?? null,
            };
          }),
        );

        if (ctx?.onMediaCollected && evidencias.length > 0) {
          const validItems: CollectedMediaGalleryItem[] = evidencias
            .filter((ev) => Boolean(ev.id_anexo && ev.url_midia))
            .map((ev) => ({
              id_anexo: ev.id_anexo,
              nota: ev.nota,
              situacao_sap: ev.situacao_sap,
              prioridade:
                typeof ev.prioridade === 'string' ? ev.prioridade : null,
              subestacao_local: ev.subestacao_local,
              sala: typeof ev.sala === 'string' ? ev.sala : null,
              equipamento:
                typeof ev.equipamento === 'string' ? ev.equipamento : null,
              descricao_defeito:
                typeof ev.descricao_defeito === 'string'
                  ? ev.descricao_defeito
                  : null,
              nome_arquivo: ev.nome_arquivo,
              tipo_midia: ev.tipo_midia,
              mime_real: ev.mime_real,
              video_sap_salvo_como_jpg: ev.video_sap_salvo_como_jpg,
              tamanho_kb: ev.tamanho_kb,
              url_midia: String(ev.url_midia),
              url_download: String(ev.url_download ?? ev.url_midia),
            }));
          if (validItems.length > 0) {
            ctx.onMediaCollected(validItems);
          }
        }

        logger.info('tool_consultar_imagens_anexos_defeitos', {
          durationMs: Date.now() - started,
          totalCandidates: candidates.length,
          returned: evidencias.length,
        });

        // Para chamadas via Chat UI (onMediaCollected presente), omite as URLs longas com assinatura HMAC do payload enviado ao LLM
        // para economizar tokens e impedir alucinacao de assinatura, anexando a galeria ```media``` deterministicamente no final.
        // Para chamadas via MCP puro (Copilot Studio sem onMediaCollected), preserva url_midia e url_download completas.
        const evidenciasForModel = ctx?.onMediaCollected
          ? evidencias.map(
              ({ url_midia: _u, url_download: _d, ...concise }) => concise,
            )
          : evidencias;

        return {
          escopo_usuario: scope ? formatUserScopeSummary(scope) : null,
          filtros_aplicados: {
            numero_nota: input.numero_nota ?? null,
            sala: input.sala ?? null,
            equipamento: input.equipamento ?? null,
            local: input.local ?? null,
            busca: input.busca ?? null,
            situacao: targetSituacao,
          },
          total_anexos_brutos_consulta: totalCount ?? rows.length,
          total_anexos_filtrados: candidates.length,
          total_notas_com_anexo: notasDistintasSet.size,
          retornados: evidencias.length,
          galeria_visual_automatica:
            evidencias.length > 0
              ? 'A galeria visual interativa com todas as fotos e videos acima sera anexada automaticamente abaixo da sua resposta pelo Gateway — explique os defeitos e notas sem precisar inventar ou copiar URLs.'
              : null,
          evidencias: evidenciasForModel,
        };
      },
    },
  ];
}
