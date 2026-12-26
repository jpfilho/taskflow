import fs from 'node:fs/promises';
import path from 'node:path';
import { Router, type Request, type Response } from 'express';
import { z } from 'zod';
import type { AiProviderType, AppConfig } from '../config/env.js';
import type { StructuredLogger } from '../logging/logger.js';
import {
  buildUnifiedToolCatalog,
  type CollectedMediaGalleryItem,
} from '../services/operationalToolsService.js';
import { handleScopedNotaAnexoStream } from '../services/mediaProxyService.js';
import {
  appendTurnToUserConversation,
  buildUserMemoryPromptSection,
  buildUserMemoryTool,
  deleteUserMemoryFact,
  getUserAssistantConversation,
  loadUserMemory,
  saveUserAssistantConversation,
  upsertUserMemoryFact,
} from '../services/userMemoryService.js';
import {
  formatUserScopeSummary,
  resolveTaskflowUserScope,
  UserScopeAccessError,
} from '../services/userScopeService.js';
import {
  executeUnifiedAiChat,
  getAvailableModelsForProvider,
  maskSecretKey,
  resetPrimaryProviderCooldown,
} from './aiProviders.js';

const ChatRequestSchema = z
  .object({
    assistantId: z.string().max(80).optional(),
    systemPrompt: z.string().max(120000).default(''),
    userPrompt: z.string().min(1).max(32000),
    modelName: z.string().max(120).optional(),
    temperature: z.number().min(0).max(2).optional(),
    maxTokens: z.number().int().min(64).max(16384).optional(),
    stream: z.boolean().default(false),
    useTools: z.boolean().default(true),
    persistConversation: z.boolean().default(true),
    history: z
      .array(
        z
          .object({
            role: z.enum(['user', 'assistant']),
            content: z.string().max(32000),
          })
          .strict(),
      )
      .max(40)
      .optional(),
  })
  .strict();

const DevConfigUpdateSchema = z
  .object({
    provider: z.enum(['gemini', 'openai_compatible', 'copilot']),
    apiKey: z.string().max(2048).optional(),
    baseUrl: z.string().url().max(512).optional(),
    defaultModel: z.string().min(1).max(120).optional(),
    copilotTokenEndpoint: z.string().url().max(512).optional(),
  })
  .strict();

const MemoryFactInputSchema = z
  .object({
    text: z.string().min(2).max(400),
    category: z.string().min(2).max(40).default('preferencia'),
  })
  .strict();

const SaveConversationInputSchema = z
  .object({
    messages: z
      .array(
        z
          .object({
            role: z.enum(['user', 'assistant']),
            content: z.string().max(32000),
            toolsUsed: z.array(z.string().max(80)).max(20).optional(),
            timestamp: z.string().max(64).optional(),
          })
          .strict(),
      )
      .max(40),
  })
  .strict();

function getProviderMeta(config: AppConfig): {
  provider: AiProviderType;
  providerLabel: string;
  configured: boolean;
  maskedKey: string;
} {
  const p = config.ai.provider;
  if (p === 'gemini') {
    const key = config.ai.geminiApiKey;
    return {
      provider: p,
      providerLabel: 'Google Gemini API (DEV)',
      configured: key.trim().length > 0,
      maskedKey: maskSecretKey(key),
    };
  }
  if (p === 'copilot') {
    const secret = config.ai.copilotDirectLineSecret || config.ai.copilotTokenEndpoint;
    return {
      provider: p,
      providerLabel: 'Microsoft Copilot Studio (PROD)',
      configured: secret.trim().length > 0,
      maskedKey: config.ai.copilotDirectLineSecret
        ? maskSecretKey(config.ai.copilotDirectLineSecret)
        : config.ai.copilotTokenEndpoint
          ? 'token-endpoint-configurado'
          : '',
    };
  }
  const key = config.ai.openAiCompatibleApiKey || config.ai.openAiFallbackApiKey;
  return {
    provider: p,
    providerLabel: 'Gateway OpenAI-Compativel (DEV)',
    configured: key.trim().length > 0,
    maskedKey: maskSecretKey(key),
  };
}

async function persistEnvUpdates(updates: Record<string, string>): Promise<void> {
  const envPath = path.resolve(process.cwd(), '.env');
  let existing = '';
  try {
    existing = await fs.readFile(envPath, 'utf8');
  } catch {
    existing = '';
  }

  const lines = existing ? existing.split(/\r?\n/) : [];
  const remaining = new Map(Object.entries(updates));

  const nextLines = lines.map((line) => {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith('#') || !trimmed.includes('=')) {
      return line;
    }
    const eqIdx = line.indexOf('=');
    const key = line.slice(0, eqIdx).trim();
    if (remaining.has(key)) {
      const val = remaining.get(key)!;
      remaining.delete(key);
      return `${key}=${val}`;
    }
    return line;
  });

  for (const [k, v] of remaining.entries()) {
    nextLines.push(`${k}=${v}`);
  }

  await fs.writeFile(envPath, `${nextLines.join('\n').replace(/\n+$/, '')}\n`, {
    encoding: 'utf8',
    mode: 0o600,
  });
}

function isAllowedCorsOrigin(origin: string, config: AppConfig): boolean {
  if (config.corsOrigins.includes(origin) || config.corsOrigins.includes('*')) {
    return true;
  }
  if (config.taskflowEnv === 'dev') {
    return /^https?:\/\/(localhost|127\.0\.0\.1|192\.168\.\d+\.\d+|172\.(1[6-9]|2\d|3[01])\.\d+\.\d+|10\.\d+\.\d+\.\d+|[a-z0-9-]+\.local)(:\d+)?$/i.test(
      origin,
    );
  }
  return false;
}

function extractHeaderValue(req: Request, headerName: string): string | undefined {
  const raw = req.headers[headerName];
  const val = Array.isArray(raw) ? raw[0] : raw;
  return typeof val === 'string' && val.trim().length > 0 ? val.trim() : undefined;
}

function resolveGatewayApiBaseUrl(req: Request): string {
  const fwdProto = extractHeaderValue(req, 'x-forwarded-proto')?.split(',')[0]?.trim();
  const fwdHost = extractHeaderValue(req, 'x-forwarded-host')?.split(',')[0]?.trim();
  const proto = fwdProto || req.protocol || 'http';
  const host = fwdHost || req.get('host') || '127.0.0.1:3005';
  return `${proto}://${host}/api/ai`;
}

function stripEmptyPlaceholderCharts(markdown: string): string {
  return markdown
    .replace(
      /^[ \t]*```chart[ \t]*\r?\n([\s\S]*?)^[ \t]*```[ \t]*$/gm,
      (fullBlock, innerJson: string) => {
        try {
          const parsed = JSON.parse(innerJson.trim()) as {
            type?: string;
            data?: unknown;
          };
          const t = String(parsed.type ?? '').toLowerCase();
          const isEmptyArr = Array.isArray(parsed.data) && parsed.data.length === 0;
          if (t === 'none' || t === 'placeholder' || isEmptyArr) {
            return '';
          }
        } catch {
          // mantem caso nao seja placeholder JSON
        }
        return fullBlock;
      },
    )
    .replace(/^\*Observa[çc][ãa]o:[^\n]*placeholder[^\n]*\*\s*$/gim, '')
    .replace(/\n{3,}/g, '\n\n')
    .trim();
}

function buildDeterministicMediaMarkdownBlock(
  items: CollectedMediaGalleryItem[],
): string {
  if (items.length === 0) return '';
  const distinctNotas = new Set(items.map((i) => i.nota)).size;
  const payload = {
    title: `Evidências Visuais SAP (${items.length} arquivo${items.length === 1 ? '' : 's'} em ${distinctNotas} nota${distinctNotas === 1 ? '' : 's'})`,
    items: items.map((i) => ({
      id: i.id_anexo,
      nota: i.nota,
      status: i.situacao_sap,
      priority: i.prioridade,
      station: i.subestacao_local,
      sala: i.sala,
      equipment: i.equipamento,
      title: i.descricao_defeito || `Nota SAP ${i.nota}`,
      fileName: i.nome_arquivo,
      type: i.tipo_midia,
      mimeType: i.mime_real,
      disguisedVideo: i.video_sap_salvo_como_jpg,
      sizeKb: i.tamanho_kb,
      url: i.url_midia,
      downloadUrl: i.url_download,
    })),
  };
  return `\n\n\`\`\`media\n${JSON.stringify(payload)}\n\`\`\``;
}

async function requireVerifiedUserId(
  req: Request,
  config: AppConfig,
): Promise<{ userId: string; bearerToken?: string }> {
  const userId = extractHeaderValue(req, 'x-taskflow-user-id');
  const bearerToken = extractHeaderValue(req, 'x-supabase-token');
  if (config.dataMode === 'supabase_readonly') {
    const scope = await resolveTaskflowUserScope(config, userId, bearerToken);
    return { userId: scope.userId, bearerToken };
  }
  if (!userId) {
    throw new UserScopeAccessError('Cabecalho X-Taskflow-User-Id obrigatorio.', 401);
  }
  return { userId, bearerToken };
}

export function createAiGatewayRouter(
  config: AppConfig,
  logger: StructuredLogger,
  rateLimiter: ReturnType<typeof import('../auth/apiKeyAuth.js').createMcpRateLimiter>,
): Router {
  const router = Router();

  router.use((req, res, next) => {
    const origin = req.headers.origin;
    if (origin && isAllowedCorsOrigin(origin, config)) {
      res.setHeader('Access-Control-Allow-Origin', origin);
      res.setHeader('Vary', 'Origin');
      res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS');
      res.setHeader(
        'Access-Control-Allow-Headers',
        'Content-Type, Authorization, X-Supabase-Token, X-Taskflow-User-Id, Range',
      );
      res.setHeader(
        'Access-Control-Expose-Headers',
        'Content-Length, Content-Range, Content-Type, Accept-Ranges',
      );
    }
    if (req.method === 'OPTIONS') {
      res.status(204).end();
      return;
    }
    next();
  });

  router.use(rateLimiter);

  // 0) Proxy Read-Only seguro de evidencias visuais (fotos/videos/PDFs SAP) com escopo Regional/Divisao/Segmentos
  router.get('/media/nota-anexo/:anexoId', async (req: Request, res: Response) => {
    await handleScopedNotaAnexoStream(req, res, config, logger);
  });

  // 1) Status e escopo do usuario logado (nunca retorna segredos)
  router.get('/status', async (req: Request, res: Response) => {
    const meta = getProviderMeta(config);
    const tools = buildUnifiedToolCatalog(config, logger);
    const userId = extractHeaderValue(req, 'x-taskflow-user-id');
    const userBearerToken = extractHeaderValue(req, 'x-supabase-token');

    let userScopeSummary: ReturnType<typeof formatUserScopeSummary> | null = null;
    let memoryFactsCount = 0;
    if (userId) {
      try {
        if (config.dataMode === 'supabase_readonly') {
          const resolved = await resolveTaskflowUserScope(config, userId, userBearerToken);
          userScopeSummary = formatUserScopeSummary(resolved);
        }
        const mem = await loadUserMemory(config, userId);
        memoryFactsCount = mem.facts.length;
      } catch {
        userScopeSummary = null;
      }
    }

    res.status(200).json({
      status: 'ok',
      environment: config.taskflowEnv,
      dataMode: config.dataMode,
      provider: meta.provider,
      providerLabel: meta.providerLabel,
      configured: meta.configured,
      maskedKey: meta.maskedKey,
      defaultModel: config.ai.defaultModel,
      allowDevConfig: config.taskflowEnv === 'dev',
      userScope: userScopeSummary,
      memoryFactsCount,
      toolsAvailable: tools.map((t) => ({ name: t.name, title: t.title })),
      models: getAvailableModelsForProvider(meta.provider, config.ai.defaultModel),
    });
  });

  // 2) Memoria individual por usuario (fatos de longo prazo + historico por assistente)
  router.get('/memory', async (req: Request, res: Response) => {
    try {
      const { userId } = await requireVerifiedUserId(req, config);
      const store = await loadUserMemory(config, userId);
      const assistantId =
        typeof req.query.assistantId === 'string' ? req.query.assistantId.trim() : '';
      res.status(200).json({
        userId,
        facts: store.facts,
        conversation: assistantId
          ? await getUserAssistantConversation(config, userId, assistantId)
          : undefined,
      });
    } catch (err) {
      const code = err instanceof UserScopeAccessError ? err.statusCode : 400;
      res.status(code).json({
        error: 'memory_access_error',
        message: err instanceof Error ? err.message : 'Falha ao carregar memoria do usuario.',
      });
    }
  });

  router.post('/memory/facts', async (req: Request, res: Response) => {
    try {
      const { userId } = await requireVerifiedUserId(req, config);
      const parsed = MemoryFactInputSchema.parse(req.body ?? {});
      const facts = await upsertUserMemoryFact(config, userId, parsed.text, parsed.category);
      res.status(200).json({ status: 'ok', facts });
    } catch (err) {
      const code = err instanceof UserScopeAccessError ? err.statusCode : 400;
      res.status(code).json({
        error: 'memory_write_error',
        message: err instanceof Error ? err.message : 'Falha ao salvar memoria do usuario.',
      });
    }
  });

  router.delete('/memory/facts', async (req: Request, res: Response) => {
    try {
      const { userId } = await requireVerifiedUserId(req, config);
      const factId = typeof req.query.factId === 'string' ? req.query.factId.trim() : undefined;
      const facts = await deleteUserMemoryFact(config, userId, factId || undefined);
      res.status(200).json({ status: 'ok', facts });
    } catch (err) {
      const code = err instanceof UserScopeAccessError ? err.statusCode : 400;
      res.status(code).json({
        error: 'memory_delete_error',
        message: err instanceof Error ? err.message : 'Falha ao remover memoria do usuario.',
      });
    }
  });

  router.put('/memory/conversations/:assistantId', async (req: Request, res: Response) => {
    try {
      const { userId } = await requireVerifiedUserId(req, config);
      const parsed = SaveConversationInputSchema.parse(req.body ?? {});
      const now = new Date().toISOString();
      const assistantId = String(req.params.assistantId ?? '');
      const conversation = await saveUserAssistantConversation(
        config,
        userId,
        assistantId,
        parsed.messages.map((m) => ({
          role: m.role,
          content: m.content,
          toolsUsed: m.toolsUsed,
          timestamp: m.timestamp ?? now,
        })),
      );
      res.status(200).json({ status: 'ok', conversation });
    } catch (err) {
      const code = err instanceof UserScopeAccessError ? err.statusCode : 400;
      res.status(code).json({
        error: 'conversation_save_error',
        message: err instanceof Error ? err.message : 'Falha ao salvar conversa do usuario.',
      });
    }
  });

  router.delete('/memory/conversations/:assistantId', async (req: Request, res: Response) => {
    try {
      const { userId } = await requireVerifiedUserId(req, config);
      const assistantId = String(req.params.assistantId ?? '');
      await saveUserAssistantConversation(config, userId, assistantId, []);
      res.status(200).json({ status: 'ok', conversation: [] });
    } catch (err) {
      const code = err instanceof UserScopeAccessError ? err.statusCode : 400;
      res.status(code).json({
        error: 'conversation_clear_error',
        message: err instanceof Error ? err.message : 'Falha ao limpar conversa do usuario.',
      });
    }
  });

  // 3) Atualizacao segura de provedor/chave APENAS em ambiente DEV
  router.post('/dev-config', async (req: Request, res: Response) => {
    if (config.taskflowEnv !== 'dev') {
      res.status(403).json({
        error: 'forbidden',
        message: 'Alteracao dinamica de provedor permitida apenas em ambiente DEV.',
      });
      return;
    }

    const parsed = DevConfigUpdateSchema.safeParse(req.body ?? {});
    if (!parsed.success) {
      res.status(400).json({
        error: 'invalid_request',
        message: parsed.error.issues.map((i) => i.message).join('; '),
      });
      return;
    }

    const input = parsed.data;
    const envUpdates: Record<string, string> = {
      AI_PROVIDER: input.provider,
    };

    config.ai.provider = input.provider;
    resetPrimaryProviderCooldown();

    if (input.defaultModel) {
      config.ai.defaultModel = input.defaultModel.trim();
      envUpdates.AI_DEFAULT_MODEL = config.ai.defaultModel;
    } else if (input.provider === 'gemini' && !config.ai.defaultModel.startsWith('gemini-')) {
      config.ai.defaultModel = 'gemini-3-flash-preview';
      envUpdates.AI_DEFAULT_MODEL = 'gemini-3-flash-preview';
    } else if (input.provider === 'copilot') {
      config.ai.defaultModel = 'copilot-studio-agent';
      envUpdates.AI_DEFAULT_MODEL = 'copilot-studio-agent';
    }

    const cleanKey = input.apiKey?.trim();
    if (typeof cleanKey === 'string' && cleanKey.length > 0) {
      if (input.provider === 'gemini') {
        config.ai.geminiApiKey = cleanKey;
        envUpdates.GEMINI_API_KEY = cleanKey;
      } else if (input.provider === 'openai_compatible') {
        config.ai.openAiCompatibleApiKey = cleanKey;
        envUpdates.OPENAI_COMPATIBLE_API_KEY = cleanKey;
      } else if (input.provider === 'copilot') {
        config.ai.copilotDirectLineSecret = cleanKey;
        envUpdates.COPILOT_DIRECTLINE_SECRET = cleanKey;
      }
    }

    if (input.baseUrl) {
      const cleanUrl = input.baseUrl.replace(/\/+$/, '');
      if (input.provider === 'gemini') {
        config.ai.geminiBaseUrl = cleanUrl;
        envUpdates.GEMINI_API_BASE_URL = cleanUrl;
      } else if (input.provider === 'openai_compatible') {
        config.ai.openAiCompatibleBaseUrl = cleanUrl;
        envUpdates.OPENAI_COMPATIBLE_BASE_URL = cleanUrl;
      } else if (input.provider === 'copilot') {
        config.ai.copilotBaseUrl = cleanUrl;
        envUpdates.COPILOT_BASE_URL = cleanUrl;
      }
    }

    if (input.copilotTokenEndpoint && input.provider === 'copilot') {
      config.ai.copilotTokenEndpoint = input.copilotTokenEndpoint.trim();
      envUpdates.COPILOT_TOKEN_ENDPOINT = config.ai.copilotTokenEndpoint;
    }

    try {
      if (config.nodeEnv !== 'test') {
        await persistEnvUpdates(envUpdates);
      }
    } catch (err) {
      logger.warn('dev_config_persist_warning', {
        message: err instanceof Error ? err.message : 'erro ao gravar .env',
      });
    }

    logger.info('ai_dev_provider_updated', {
      provider: config.ai.provider,
      defaultModel: config.ai.defaultModel,
    });

    const meta = getProviderMeta(config);
    res.status(200).json({
      status: 'ok',
      provider: meta.provider,
      providerLabel: meta.providerLabel,
      configured: meta.configured,
      maskedKey: meta.maskedKey,
      defaultModel: config.ai.defaultModel,
      models: getAvailableModelsForProvider(meta.provider, config.ai.defaultModel),
    });
  });

  // 4) Chat unificado com Streaming SSE em tempo real, Escopo do Usuario (Regional/Divisao/Segmentos) e Memoria por Usuario
  router.post('/chat', async (req: Request, res: Response) => {
    const startedAt = Date.now();
    const parsed = ChatRequestSchema.safeParse(req.body ?? {});
    if (!parsed.success) {
      res.status(400).json({
        error: 'invalid_request',
        message: parsed.error.issues
          .map((i) => `${i.path.join('.') || 'body'}: ${i.message}`)
          .join('; '),
      });
      return;
    }

    const body = parsed.data;
    const userBearerToken = extractHeaderValue(req, 'x-supabase-token');
    const userId = extractHeaderValue(req, 'x-taskflow-user-id');

    // Valida escopo organizacional ANTES de abrir o stream SSE para retornar 401/403 HTTP limpo caso negado
    let resolvedScope = undefined;
    try {
      if (body.useTools && config.dataMode === 'supabase_readonly') {
        resolvedScope = await resolveTaskflowUserScope(config, userId, userBearerToken);
      }
    } catch (err) {
      if (err instanceof UserScopeAccessError) {
        logger.warn('ai_chat_scope_denied', {
          statusCode: err.statusCode,
          message: err.message,
        });
        res.status(err.statusCode).json({
          error: 'user_scope_denied',
          message: err.message,
        });
        return;
      }
      res.status(502).json({
        error: 'user_scope_resolution_failed',
        message: err instanceof Error ? err.message : 'Falha ao validar escopo do usuario.',
      });
      return;
    }

    const verifiedUserId = resolvedScope?.userId ?? userId;
    const gatewayApiBaseUrl = resolveGatewayApiBaseUrl(req);
    const collectedMediaById = new Map<string, CollectedMediaGalleryItem>();
    const collectMediaItems = (items: CollectedMediaGalleryItem[]) => {
      for (const item of items) {
        if (item.id_anexo && !collectedMediaById.has(item.id_anexo) && collectedMediaById.size < 24) {
          collectedMediaById.set(item.id_anexo, item);
        }
      }
    };
    let userMemorySection = '';
    if (verifiedUserId) {
      try {
        const memStore = await loadUserMemory(config, verifiedUserId);
        userMemorySection = buildUserMemoryPromptSection(memStore.facts);
      } catch {
        userMemorySection = '';
      }
    }

    const baseTools = body.useTools ? buildUnifiedToolCatalog(config, logger) : [];
    const tools =
      body.useTools && verifiedUserId
        ? [...baseTools, buildUserMemoryTool(config, verifiedUserId)]
        : baseTools;

    const scopeSystemNote = resolvedScope
      ? resolvedScope.isRoot
        ? '\n\n# ESCOPO DE ACESSO DO USUÁRIO LOGADO\nUsuário ROOT autenticado (acesso global às Regionais, Divisões e Segmentos).'
        : `\n\n# ESCOPO DE ACESSO DO USUÁRIO LOGADO (OBRIGATÓRIO)\nAs ferramentas já filtram automaticamente todos os dados para o perfil do usuário logado:\n- Regionais: ${resolvedScope.regionais.join(', ') || 'Todas'}\n- Divisões: ${resolvedScope.divisoes.join(', ') || 'Todas'}\n- Segmentos: ${resolvedScope.segmentos.join(', ') || 'Todos'}\n- Centros de trabalho permitidos: ${resolvedScope.allowedCentrosTrabalho.length}`
      : '';

    const fullSystemPrompt = `${body.systemPrompt}${scopeSystemNote}${userMemorySection}`.trim();

    if (body.stream) {
      res.setHeader('Content-Type', 'text/event-stream; charset=utf-8');
      res.setHeader('Cache-Control', 'no-cache, no-transform');
      res.setHeader('Connection', 'keep-alive');
      res.setHeader('X-Accel-Buffering', 'no');
      res.flushHeaders?.();

      const writeSse = (obj: unknown) => {
        if (!res.writableEnded) {
          res.write(`data: ${JSON.stringify(obj)}\n\n`);
        }
      };

      writeSse({ status: 'Conectado ao Gateway IA...' });

      let emittedAnyDelta = false;
      try {
        const result = await executeUnifiedAiChat(
          config,
          {
            systemPrompt: fullSystemPrompt,
            userPrompt: body.userPrompt,
            modelName: body.modelName,
            temperature: body.temperature,
            maxTokens: body.maxTokens,
            history: body.history,
            toolContext: {
              userBearerToken,
              userScope: resolvedScope,
              gatewayApiBaseUrl,
              onMediaCollected: collectMediaItems,
            },
            onStreamEvent: (ev) => {
              if (ev.type === 'status') {
                writeSse({ status: ev.text });
              } else if (ev.type === 'meta') {
                writeSse({
                  meta: {
                    provider: ev.provider,
                    model: ev.model,
                    toolsUsed: ev.toolsUsed,
                  },
                });
              } else if (ev.type === 'delta') {
                emittedAnyDelta = true;
                writeSse({ delta: ev.text });
              }
            },
          },
          tools,
          logger,
        );

        if (!emittedAnyDelta && result.content) {
          writeSse({ delta: result.content });
        }

        const shouldAttachGallery =
          collectedMediaById.size > 0 &&
          !result.content.includes('```media') &&
          (result.toolsUsed.includes('consultar_imagens_anexos_defeitos') ||
            /\b(imagem|imagens|foto|fotos|video|vídeo|videos|vídeos|anexo|anexos|evidencia|evidência|evidencias|evidências|mostr|exib|kd|cadê|cade)\b/i.test(
              body.userPrompt,
            ));

        if (shouldAttachGallery) {
          const mediaBlock = buildDeterministicMediaMarkdownBlock(
            Array.from(collectedMediaById.values()),
          );
          result.content = `${stripEmptyPlaceholderCharts(result.content)}${mediaBlock}`;
          writeSse({ delta: mediaBlock });
        } else {
          result.content = stripEmptyPlaceholderCharts(result.content);
        }

        writeSse({
          meta: {
            provider: result.provider,
            model: result.model,
            toolsUsed: result.toolsUsed,
          },
        });

        if (body.persistConversation && verifiedUserId && body.assistantId) {
          await appendTurnToUserConversation({
            config,
            userId: verifiedUserId,
            assistantId: body.assistantId,
            userPrompt: body.userPrompt,
            assistantReply: result.content,
            toolsUsed: result.toolsUsed,
          }).catch(() => {});
        }

        logger.info('ai_chat_completed', {
          provider: result.provider,
          model: result.model,
          stream: true,
          toolsCount: result.toolsUsed.length,
          toolsUsed: result.toolsUsed,
          durationMs: Date.now() - startedAt,
        });

        if (!res.writableEnded) {
          res.write('data: [DONE]\n\n');
          res.end();
        }
      } catch (err) {
        const message =
          err instanceof Error ? err.message : 'Falha ao processar requisicao no Gateway de IA.';
        logger.warn('ai_chat_failed', {
          provider: config.ai.provider,
          stream: true,
          durationMs: Date.now() - startedAt,
          message,
        });
        writeSse({ error: message });
        if (!res.writableEnded) {
          res.write('data: [DONE]\n\n');
          res.end();
        }
      }
      return;
    }

    try {
      const result = await executeUnifiedAiChat(
        config,
        {
          systemPrompt: fullSystemPrompt,
          userPrompt: body.userPrompt,
          modelName: body.modelName,
          temperature: body.temperature,
          maxTokens: body.maxTokens,
          history: body.history,
          toolContext: {
            userBearerToken,
            userScope: resolvedScope,
            gatewayApiBaseUrl,
            onMediaCollected: collectMediaItems,
          },
        },
        tools,
        logger,
      );

      const shouldAttachGallery =
        collectedMediaById.size > 0 &&
        !result.content.includes('```media') &&
        (result.toolsUsed.includes('consultar_imagens_anexos_defeitos') ||
          /\b(imagem|imagens|foto|fotos|video|vídeo|videos|vídeos|anexo|anexos|evidencia|evidência|evidencias|evidências|mostr|exib|kd|cadê|cade)\b/i.test(
            body.userPrompt,
          ));

      if (shouldAttachGallery) {
        result.content = `${stripEmptyPlaceholderCharts(result.content)}${buildDeterministicMediaMarkdownBlock(
          Array.from(collectedMediaById.values()),
        )}`;
      } else {
        result.content = stripEmptyPlaceholderCharts(result.content);
      }

      if (body.persistConversation && verifiedUserId && body.assistantId) {
        await appendTurnToUserConversation({
          config,
          userId: verifiedUserId,
          assistantId: body.assistantId,
          userPrompt: body.userPrompt,
          assistantReply: result.content,
          toolsUsed: result.toolsUsed,
        }).catch(() => {});
      }

      logger.info('ai_chat_completed', {
        provider: result.provider,
        model: result.model,
        stream: false,
        toolsCount: result.toolsUsed.length,
        toolsUsed: result.toolsUsed,
        durationMs: Date.now() - startedAt,
      });

      res.status(200).json(result);
    } catch (err) {
      const message =
        err instanceof Error ? err.message : 'Falha ao processar requisicao no Gateway de IA.';
      logger.warn('ai_chat_failed', {
        provider: config.ai.provider,
        stream: false,
        durationMs: Date.now() - startedAt,
        message,
      });
      res.status(502).json({
        error: 'ai_provider_error',
        provider: config.ai.provider,
        message,
      });
    }
  });

  return router;
}
