import type { AiProviderType, AppConfig } from '../config/env.js';
import type { StructuredLogger } from '../logging/logger.js';
import type {
  ToolExecutionContext,
  UnifiedToolDefinition,
} from '../services/operationalToolsService.js';

export interface ChatHistoryItem {
  role: 'user' | 'assistant';
  content: string;
}

export type AiRealtimeStreamEvent =
  | { type: 'status'; text: string }
  | { type: 'meta'; provider: AiProviderType; model: string; toolsUsed: string[] }
  | { type: 'delta'; text: string };

export interface AiChatRequest {
  systemPrompt: string;
  userPrompt: string;
  modelName?: string;
  temperature?: number;
  maxTokens?: number;
  history?: ChatHistoryItem[];
  toolContext?: ToolExecutionContext;
  onStreamEvent?: (event: AiRealtimeStreamEvent) => void;
}

export interface AiChatResponse {
  provider: AiProviderType;
  model: string;
  content: string;
  toolsUsed: string[];
}

export interface AiModelCatalogItem {
  provider: AiProviderType;
  name: string;
  label: string;
  description: string;
}

export function getAvailableModelsForProvider(
  provider: AiProviderType,
  defaultModel: string,
): AiModelCatalogItem[] {
  if (provider === 'gemini') {
    return [
      {
        provider: 'gemini',
        name: 'gemini-3-flash-preview',
        label: 'Google Gemini 3 Flash (Recomendado DEV)',
        description:
          'Modelo rapido de ultima geracao do Google (1M tokens) com suporte nativo a Function Calling e graficos.',
      },
      {
        provider: 'gemini',
        name: 'gemini-3-pro-preview',
        label: 'Google Gemini 3 Pro (Analise Profunda)',
        description:
          'Raciocinio complexo para diagnostico operacional, correlacao de historico SAP e planos executivos.',
      },
      {
        provider: 'gemini',
        name: 'gemini-2.5-flash',
        label: 'Google Gemini 2.5 Flash (Compatibilidade)',
        description: 'Alternativa estavel para contas Google AI Studio com cota padrao.',
      },
    ];
  }

  if (provider === 'copilot') {
    return [
      {
        provider: 'copilot',
        name: 'copilot-studio-agent',
        label: 'Microsoft Copilot Studio (Producao Corporativa)',
        description:
          'Agente corporativo homologado no Microsoft 365 / Copilot Studio conectado as tools MCP do TaskFlow.',
      },
    ];
  }

  const items: AiModelCatalogItem[] = [
    {
      provider: 'openai_compatible',
      name: defaultModel || 'nvidia/nemotron-3.5-lightning-30b-a3b',
      label: `Gateway DEV (${defaultModel || 'nvidia/nemotron-3.5-lightning-30b-a3b'})`,
      description:
        'Modelo padrao configurado no Gateway OpenAI-Compativel com Function Calling ativo.',
    },
    {
      provider: 'openai_compatible',
      name: 'nvidia/nemotron-3.5-lightning-30b-a3b',
      label: 'Nemotron 3.5 Lightning 30B (Rapido + Tools)',
      description:
        'Baixa latencia e alta precisao em Function Calling para consultas SAP e Tarefas.',
    },
    {
      provider: 'openai_compatible',
      name: 'nvidia/nemotron-3-nano-omni-30b-a3b-reasoning',
      label: 'Nemotron 3 Reasoning 30B (Analise Profunda)',
      description: 'Modelo com raciocinio passo a passo e Function Calling operacional.',
    },
    {
      provider: 'openai_compatible',
      name: 'gpt-5-mini',
      label: 'GPT-5 Mini (Proxy OpenAI/Genspark)',
      description: 'Modelo rapido via endpoint OpenAI ou proxy corporativo.',
    },
    {
      provider: 'openai_compatible',
      name: 'claude-sonnet-4-6',
      label: 'Claude Sonnet 4.6 (Proxy Compativel)',
      description: 'Analise textual e sintese operacional via endpoint compativel.',
    },
  ];
  const seen = new Set<string>();
  return items.filter((m) => {
    if (seen.has(m.name)) return false;
    seen.add(m.name);
    return true;
  });
}

export function maskSecretKey(rawKey: string): string {
  const clean = rawKey.trim();
  if (!clean) return '';
  if (clean.length <= 10) return '****';
  return `${clean.slice(0, 5)}***...${clean.slice(-4)}`;
}

function toGeminiSchema(schema: Record<string, unknown>): Record<string, unknown> {
  const out: Record<string, unknown> = {};
  for (const [k, v] of Object.entries(schema)) {
    if (k === 'additionalProperties') continue;
    if (v && typeof v === 'object' && !Array.isArray(v)) {
      out[k] = toGeminiSchema(v as Record<string, unknown>);
    } else {
      out[k] = v;
    }
  }
  return out;
}

function resolveGeminiModel(requestedModel: string | undefined, defaultModel: string): string {
  const candidate = (requestedModel ?? '').trim();
  if (candidate.startsWith('gemini-')) return candidate;
  if (defaultModel.startsWith('gemini-')) return defaultModel;
  return 'gemini-3-flash-preview';
}

interface SlidingStreamAbortController {
  signal: AbortSignal;
  touch: () => void;
  dispose: () => void;
}

/**
 * Controlador de timeout deslizante (idle timeout):
 * - Aborta apenas se o servidor upstream ficar sem enviar nenhum chunk por `idleTimeoutMs` (padrao 60s),
 *   ou se exceder o teto absoluto de seguranca `maxTotalMs` (padrao 240s).
 * - Evita cortar respostas longas no meio da escrita (`The operation was aborted due to timeout`).
 */
function createSlidingAbortController(
  idleTimeoutMs = 60_000,
  maxTotalMs = 240_000,
): SlidingStreamAbortController {
  const controller = new AbortController();
  let idleTimer: ReturnType<typeof setTimeout> | null = setTimeout(() => {
    controller.abort(new Error('Tempo limite de inatividade aguardando tokens do provedor de IA.'));
  }, idleTimeoutMs);

  const maxTimer = setTimeout(() => {
    controller.abort(new Error('Tempo maximo total de geracao excedido (240s).'));
  }, maxTotalMs);

  return {
    signal: controller.signal,
    touch: () => {
      if (idleTimer) clearTimeout(idleTimer);
      idleTimer = setTimeout(() => {
        controller.abort(
          new Error('Tempo limite de inatividade aguardando tokens do provedor de IA.'),
        );
      }, idleTimeoutMs);
    },
    dispose: () => {
      if (idleTimer) clearTimeout(idleTimer);
      idleTimer = null;
      clearTimeout(maxTimer);
    },
  };
}

/**
 * Leitor universal de linhas SSE (`data: ...`) em tempo real a partir de um ReadableStream Web.
 */
async function consumeSseJsonLines(
  body: ReadableStream<Uint8Array>,
  onDataLine: (rawData: string) => void,
  onChunkActivity?: () => void,
): Promise<void> {
  const reader = body.getReader();
  const decoder = new TextDecoder('utf-8');
  let buffer = '';

  try {
    while (true) {
      const { done, value } = await reader.read();
      onChunkActivity?.();
      if (done) break;
      buffer += decoder.decode(value, { stream: true });

      let newlineIdx = buffer.indexOf('\n');
      while (newlineIdx !== -1) {
        const line = buffer.slice(0, newlineIdx).trim();
        buffer = buffer.slice(newlineIdx + 1);
        if (line.startsWith('data:')) {
          const payload = line.slice(5).trim();
          if (payload) onDataLine(payload);
        }
        newlineIdx = buffer.indexOf('\n');
      }
    }
    buffer += decoder.decode();
    for (const rawLine of buffer.split('\n')) {
      const line = rawLine.trim();
      if (line.startsWith('data:')) {
        const payload = line.slice(5).trim();
        if (payload) onDataLine(payload);
      }
    }
  } finally {
    reader.releaseLock();
  }
}

/**
 * 1) Provedor Oficial Google Gemini REST API (v1beta) com Function Calling e Streaming Real (`streamGenerateContent?alt=sse`).
 */
async function executeGeminiChat(
  config: AppConfig,
  req: AiChatRequest,
  tools: UnifiedToolDefinition[],
  logger: StructuredLogger,
): Promise<AiChatResponse> {
  const apiKey = config.ai.geminiApiKey.trim();
  if (!apiKey) {
    throw new Error(
      'Chave GEMINI_API_KEY nao configurada no servidor DEV. Clique em "Configurar Provedor IA" e cole sua chave gratuita do Google AI Studio (prefixo AIza...).',
    );
  }

  const model = resolveGeminiModel(req.modelName, config.ai.defaultModel);
  const isStreaming = Boolean(req.onStreamEvent);
  const endpointAction = isStreaming ? 'streamGenerateContent?alt=sse' : 'generateContent';
  const url = `${config.ai.geminiBaseUrl}/models/${encodeURIComponent(model)}:${endpointAction}`;
  const toolMap = new Map(tools.map((t) => [t.name, t]));
  const toolsUsed: string[] = [];
  const timeoutMs = Math.max(config.requestTimeoutMs, 60000);

  const contents: Array<Record<string, unknown>> = [];
  for (const h of req.history ?? []) {
    if (!h.content.trim()) continue;
    contents.push({
      role: h.role === 'assistant' ? 'model' : 'user',
      parts: [{ text: h.content }],
    });
  }
  contents.push({
    role: 'user',
    parts: [{ text: req.userPrompt }],
  });

  const functionDeclarations = tools.map((t) => ({
    name: t.name,
    description: t.description,
    parameters: toGeminiSchema(t.parametersJsonSchema),
  }));

  const maxRounds = 5;
  for (let round = 0; round < maxRounds; round++) {
    const payload: Record<string, unknown> = {
      contents,
      generationConfig: {
        temperature: req.temperature ?? 0.3,
        maxOutputTokens: Math.max(req.maxTokens ?? 4096, 2048),
      },
    };
    if (req.systemPrompt.trim()) {
      payload.systemInstruction = {
        parts: [{ text: req.systemPrompt }],
      };
    }
    if (functionDeclarations.length > 0) {
      payload.tools = [{ functionDeclarations }];
    }

    const guard = createSlidingAbortController(Math.max(timeoutMs, 60000), 240000);
    let parts: Array<Record<string, unknown>> = [];
    let accumulatedText = '';

    try {
      const res = await fetch(url, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': apiKey,
        },
        body: JSON.stringify(payload),
        signal: guard.signal,
      });
      guard.touch();

      if (!res.ok) {
        const errText = await res.text().catch(() => '');
        let detail = `Status HTTP ${res.status}`;
        try {
          const parsed = JSON.parse(errText) as { error?: { message?: string } };
          if (parsed.error?.message) detail = parsed.error.message;
        } catch {
          // mantem status
        }
        throw new Error(`Erro na API Google Gemini (${model}): ${detail}`);
      }

      const contentType = res.headers.get('content-type') ?? '';
      if (isStreaming && res.body && contentType.includes('text/event-stream')) {
        await consumeSseJsonLines(
          res.body,
          (dataStr) => {
            if (dataStr === '[DONE]') return;
            try {
              const chunk = JSON.parse(dataStr) as {
                candidates?: Array<{
                  content?: { parts?: Array<Record<string, unknown>> };
                }>;
              };
              const chunkParts = chunk.candidates?.[0]?.content?.parts ?? [];
              for (const p of chunkParts) {
                parts.push(p);
                if (typeof p.text === 'string' && p.text.length > 0 && !p.thought) {
                  accumulatedText += p.text;
                  req.onStreamEvent?.({ type: 'delta', text: p.text });
                }
              }
            } catch {
              // ignora linha malformada
            }
          },
          () => guard.touch(),
        );
      } else {
        const data = (await res.json()) as {
          candidates?: Array<{
            content?: { role?: string; parts?: Array<Record<string, unknown>> };
          }>;
        };
        parts = data.candidates?.[0]?.content?.parts ?? [];
        for (const p of parts) {
          if (typeof p.text === 'string' && p.text.length > 0 && !p.thought) {
            accumulatedText += p.text;
            req.onStreamEvent?.({ type: 'delta', text: p.text });
          }
        }
      }
    } finally {
      guard.dispose();
    }

    const functionCalls = parts.filter(
      (p) => p.functionCall && typeof (p.functionCall as { name?: unknown }).name === 'string',
    );

    if (functionCalls.length === 0) {
      return {
        provider: 'gemini',
        model,
        content: accumulatedText.trim() || 'A IA concluiu o processamento sem texto adicional.',
        toolsUsed,
      };
    }

    contents.push({
      role: 'model',
      parts,
    });

    const responseParts: Array<Record<string, unknown>> = [];
    for (const part of functionCalls) {
      const fc = part.functionCall as { name: string; args?: Record<string, unknown> };
      const def = toolMap.get(fc.name);
      toolsUsed.push(fc.name);
      req.onStreamEvent?.({
        type: 'status',
        text: `Consultando ferramenta: ${def?.title ?? fc.name}...`,
      });
      req.onStreamEvent?.({
        type: 'meta',
        provider: 'gemini',
        model,
        toolsUsed: [...toolsUsed],
      });

      let output: unknown;
      if (!def) {
        output = { error: `Ferramenta '${fc.name}' nao encontrada.` };
      } else {
        try {
          output = await def.execute(fc.args ?? {}, req.toolContext);
        } catch (err) {
          logger.warn('ai_tool_execution_error', {
            provider: 'gemini',
            tool: fc.name,
            message: err instanceof Error ? err.message : 'erro',
          });
          output = {
            error: err instanceof Error ? err.message : 'Falha ao executar ferramenta.',
          };
        }
      }
      responseParts.push({
        functionResponse: {
          name: fc.name,
          response:
            output && typeof output === 'object' && !Array.isArray(output)
              ? output
              : { result: output },
        },
      });
    }

    req.onStreamEvent?.({
      type: 'status',
      text: 'Redigindo resposta com os dados consultados...',
    });

    contents.push({
      role: 'user',
      parts: responseParts,
    });
  }

  throw new Error('Limite de iteracoes de ferramentas excedido no provedor Gemini.');
}

let primaryFreePlanCooldownUntil = 0;

export function resetPrimaryProviderCooldown(): void {
  primaryFreePlanCooldownUntil = 0;
}

const LEGACY_EOL_MODELS = new Set([
  'qwen/qwen2.5-72b-instruct',
  'nvidia/llama-3.1-nemotron-ultra-253b-v1',
  'deepseek-ai/deepseek-r1',
  'meta/llama-3.3-70b-instruct',
  'google/gemma-3-27b-it',
]);

interface StreamedToolCallBuilder {
  id: string;
  type: 'function';
  function: { name: string; arguments: string };
}

async function runOpenAiEndpointChat(params: {
  baseUrl: string;
  apiKey: string;
  model: string;
  req: AiChatRequest;
  tools: UnifiedToolDefinition[];
  requestTimeoutMs: number;
  logger: StructuredLogger;
}): Promise<AiChatResponse> {
  const { baseUrl, apiKey, model, req, tools, requestTimeoutMs, logger } = params;
  const url = `${baseUrl}/chat/completions`;
  const toolMap = new Map(tools.map((t) => [t.name, t]));
  const toolsUsed: string[] = [];
  const isStreaming = Boolean(req.onStreamEvent);
  const checkFreePlanBanner = baseUrl.includes('genspark.ai');
  const timeoutMs = Math.max(requestTimeoutMs, 75000);

  const messages: Array<Record<string, unknown>> = [];
  if (req.systemPrompt.trim()) {
    messages.push({ role: 'system', content: req.systemPrompt });
  }
  for (const h of req.history ?? []) {
    if (!h.content.trim()) continue;
    messages.push({ role: h.role, content: h.content });
  }
  messages.push({ role: 'user', content: req.userPrompt });

  const openAiTools = tools.map((t) => ({
    type: 'function',
    function: {
      name: t.name,
      description: t.description,
      parameters: t.parametersJsonSchema,
    },
  }));

  const isReasoningHeavy = /nemotron|reasoning|r1|thinking/i.test(model);
  const effectiveMaxTokens = isReasoningHeavy
    ? Math.max(req.maxTokens ?? 10240, 10240)
    : Math.max(req.maxTokens ?? 4096, 2048);

  const maxRounds = 5;
  let forcedFinalSynthesis = false;

  for (let round = 0; round < maxRounds; round++) {
    const payload: Record<string, unknown> = {
      model,
      messages,
      temperature: req.temperature ?? 0.3,
      max_tokens: effectiveMaxTokens,
      stream: isStreaming,
    };
    if (openAiTools.length > 0 && !forcedFinalSynthesis) {
      payload.tools = openAiTools;
      payload.tool_choice = 'auto';
    }

    const guard = createSlidingAbortController(Math.max(timeoutMs, 60000), 240000);
    let contentAccum = '';
    let toolCalls: StreamedToolCallBuilder[] = [];

    try {
      const res = await fetch(url, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${apiKey}`,
          'User-Agent': 'TaskFlow-AI-Gateway/1.0',
        },
        body: JSON.stringify(payload),
        signal: guard.signal,
      });
      guard.touch();

      if (!res.ok) {
        const errText = await res.text().catch(() => '');
        let detail = `Status HTTP ${res.status}`;
        try {
          const parsed = JSON.parse(errText) as {
            detail?: string;
            title?: string;
            error?: { message?: string } | string;
          };
          if (typeof parsed.detail === 'string') detail = parsed.detail;
          else if (typeof parsed.error === 'string') detail = parsed.error;
          else if (parsed.error?.message) detail = parsed.error.message;
          else if (typeof parsed.title === 'string') detail = parsed.title;
        } catch {
          // mantem status
        }
        throw new Error(`Erro no provedor OpenAI-Compativel (${model}): ${detail}`);
      }

      const contentType = res.headers.get('content-type') ?? '';

      if (isStreaming && res.body && contentType.includes('text/event-stream')) {
        const tcByIndex = new Map<number, StreamedToolCallBuilder>();
        let pendingGuardBuffer = '';
        let guardReleased = !checkFreePlanBanner;
        let lastReasoningStatusAt = 0;

        await consumeSseJsonLines(
          res.body,
          (dataStr) => {
            if (dataStr === '[DONE]') return;
            try {
              const parsed = JSON.parse(dataStr) as {
                choices?: Array<{
                  delta?: {
                    content?: string | null;
                    reasoning_content?: string | null;
                    tool_calls?: Array<{
                      index?: number;
                      id?: string;
                      function?: { name?: string; arguments?: string };
                    }>;
                  };
                }>;
              };
              const delta = parsed.choices?.[0]?.delta;
              if (!delta) return;

              if (
                typeof delta.reasoning_content === 'string' &&
                delta.reasoning_content.length > 0 &&
                contentAccum.length === 0
              ) {
                const now = Date.now();
                if (now - lastReasoningStatusAt > 2000) {
                  lastReasoningStatusAt = now;
                  req.onStreamEvent?.({
                    type: 'status',
                    text:
                      round === 0
                        ? 'Analisando pergunta e selecionando ferramentas...'
                        : 'Estruturando análise com os dados do banco...',
                  });
                }
              }

              if (typeof delta.content === 'string' && delta.content.length > 0) {
                contentAccum += delta.content;
                if (!guardReleased) {
                  pendingGuardBuffer += delta.content;
                  if (pendingGuardBuffer.includes("Free-plan credits can't be used")) {
                    return;
                  }
                  if (
                    pendingGuardBuffer.length >= 60 ||
                    !"Free-plan credits can't be used with the Genspark API".startsWith(
                      pendingGuardBuffer.trimStart(),
                    )
                  ) {
                    guardReleased = true;
                    req.onStreamEvent?.({ type: 'delta', text: pendingGuardBuffer });
                    pendingGuardBuffer = '';
                  }
                } else {
                  req.onStreamEvent?.({ type: 'delta', text: delta.content });
                }
              }

              if (Array.isArray(delta.tool_calls)) {
                for (const tc of delta.tool_calls) {
                  const idx = typeof tc.index === 'number' ? tc.index : 0;
                  let builder = tcByIndex.get(idx);
                  if (!builder) {
                    builder = {
                      id: tc.id || `call_${round}_${idx}`,
                      type: 'function',
                      function: { name: '', arguments: '' },
                    };
                    tcByIndex.set(idx, builder);
                  }
                  if (tc.id) builder.id = tc.id;
                  if (tc.function?.name) builder.function.name += tc.function.name;
                  if (tc.function?.arguments) builder.function.arguments += tc.function.arguments;
                }
              }
            } catch {
              // ignora chunk malformado
            }
          },
          () => guard.touch(),
        );

        if (!guardReleased && pendingGuardBuffer.length > 0) {
          if (!pendingGuardBuffer.includes("Free-plan credits can't be used")) {
            req.onStreamEvent?.({ type: 'delta', text: pendingGuardBuffer });
          }
        }

        toolCalls = Array.from(tcByIndex.entries())
          .sort((a, b) => a[0] - b[0])
          .map((entry) => entry[1])
          .filter((tc) => tc.function.name.trim().length > 0);
      } else {
        // Modo JSON (testes com mock JSON ou stream=false)
        const data = (await res.json()) as {
          choices?: Array<{
            message?: {
              role?: string;
              content?: string | null;
              tool_calls?: Array<{
                id: string;
                type: string;
                function: { name: string; arguments: string };
              }>;
            };
          }>;
        };
        const msg = data.choices?.[0]?.message;
        if (!msg) {
          throw new Error('Resposta vazia do provedor OpenAI-compativel.');
        }
        contentAccum = msg.content ?? '';
        toolCalls = (msg.tool_calls ?? []).map((tc) => ({
          id: tc.id,
          type: 'function',
          function: { name: tc.function.name, arguments: tc.function.arguments },
        }));

        if (
          isStreaming &&
          toolCalls.length === 0 &&
          contentAccum.trim().length > 0 &&
          !contentAccum.includes("Free-plan credits can't be used")
        ) {
          req.onStreamEvent?.({ type: 'delta', text: contentAccum });
        }
      }
    } finally {
      guard.dispose();
    }

    const contentStr = contentAccum.trim();
    if (contentStr.includes("Free-plan credits can't be used with the Genspark API")) {
      throw new Error(
        'GENSPARK_FREE_PLAN: A chave Genspark (gsk-...) informada pertence a um plano sem creditos de API liberados no proxy.',
      );
    }

    if (toolCalls.length === 0) {
      if (!contentStr && !forcedFinalSynthesis && round < maxRounds - 1) {
        forcedFinalSynthesis = true;
        req.onStreamEvent?.({
          type: 'status',
          text: 'Sintetizando resposta final...',
        });
        messages.push({
          role: 'user',
          content:
            'Sintetize imediatamente a resposta final em portugues de forma objetiva com base nos dados ja consultados, sem estender o raciocinio interno.',
        });
        continue;
      }
      return {
        provider: 'openai_compatible',
        model,
        content: contentStr || 'A IA concluiu sem texto adicional.',
        toolsUsed,
      };
    }

    messages.push({
      role: 'assistant',
      content: contentAccum || null,
      tool_calls: toolCalls,
    });

    for (const tc of toolCalls) {
      const fnName = tc.function.name;
      toolsUsed.push(fnName);
      const def = toolMap.get(fnName);
      req.onStreamEvent?.({
        type: 'status',
        text: `Consultando ferramenta: ${def?.title ?? fnName}...`,
      });
      req.onStreamEvent?.({
        type: 'meta',
        provider: 'openai_compatible',
        model,
        toolsUsed: [...toolsUsed],
      });

      let parsedArgs: Record<string, unknown> = {};
      try {
        parsedArgs = tc.function.arguments ? JSON.parse(tc.function.arguments) : {};
      } catch {
        parsedArgs = {};
      }

      let output: unknown;
      if (!def) {
        output = { error: `Ferramenta '${fnName}' nao encontrada.` };
      } else {
        try {
          output = await def.execute(parsedArgs, req.toolContext);
        } catch (err) {
          logger.warn('ai_tool_execution_error', {
            provider: 'openai_compatible',
            tool: fnName,
            message: err instanceof Error ? err.message : 'erro',
          });
          output = {
            error: err instanceof Error ? err.message : 'Falha ao executar ferramenta.',
          };
        }
      }

      messages.push({
        role: 'tool',
        tool_call_id: tc.id,
        content: JSON.stringify(output),
      });
    }

    req.onStreamEvent?.({
      type: 'status',
      text: 'Gerando resposta em tempo real...',
    });
  }

  throw new Error('Limite de iteracoes de ferramentas excedido no provedor OpenAI-compativel.');
}

async function executeOpenAiCompatibleChat(
  config: AppConfig,
  req: AiChatRequest,
  tools: UnifiedToolDefinition[],
  logger: StructuredLogger,
): Promise<AiChatResponse> {
  const primaryKey = config.ai.openAiCompatibleApiKey.trim();
  const fallbackKey = config.ai.openAiFallbackApiKey.trim();

  if (!primaryKey && !fallbackKey) {
    throw new Error(
      'Chave OPENAI_COMPATIBLE_API_KEY nao configurada no servidor DEV. Configure a chave ou altere o provedor para Google Gemini (AIza...).',
    );
  }

  const requested = (req.modelName ?? '').trim();
  const resolvedPrimaryModel =
    !requested || LEGACY_EOL_MODELS.has(requested) || requested.startsWith('gemini-')
      ? config.ai.defaultModel
      : requested;

  if (primaryKey && Date.now() >= primaryFreePlanCooldownUntil) {
    try {
      const primaryModel =
        config.ai.openAiCompatibleBaseUrl.includes('genspark.ai') &&
        (resolvedPrimaryModel.startsWith('nvidia/') || resolvedPrimaryModel.startsWith('qwen/'))
          ? config.ai.defaultModel.startsWith('nvidia/')
            ? 'gpt-5-mini'
            : config.ai.defaultModel
          : resolvedPrimaryModel;

      return await runOpenAiEndpointChat({
        baseUrl: config.ai.openAiCompatibleBaseUrl,
        apiKey: primaryKey,
        model: primaryModel,
        req,
        tools,
        requestTimeoutMs: config.requestTimeoutMs,
        logger,
      });
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      if (fallbackKey) {
        if (msg.startsWith('GENSPARK_FREE_PLAN:')) {
          primaryFreePlanCooldownUntil = Date.now() + 10 * 60 * 1000;
        }
        logger.warn('ai_primary_openai_fallback_triggered', {
          reason: msg.slice(0, 160),
          fallbackBaseUrl: config.ai.openAiFallbackBaseUrl,
          fallbackModel: config.ai.openAiFallbackModel,
        });
        const fallbackModel =
          requested.startsWith('nvidia/') && !LEGACY_EOL_MODELS.has(requested)
            ? requested
            : config.ai.openAiFallbackModel;
        return runOpenAiEndpointChat({
          baseUrl: config.ai.openAiFallbackBaseUrl,
          apiKey: fallbackKey,
          model: fallbackModel,
          req,
          tools,
          requestTimeoutMs: config.requestTimeoutMs,
          logger,
        });
      }
      if (msg.startsWith('GENSPARK_FREE_PLAN:')) {
        throw new Error(
          'A chave Genspark (gsk-...) informada pertence a um plano gratuito sem permissao de uso via API. Gere gratuitamente uma chave oficial do Google AI Studio (prefixo AIza...) em https://aistudio.google.com/apikey e selecione "Google Gemini (DEV)" no botao "Configurar Provedor IA".',
        );
      }
      throw err;
    }
  }

  return runOpenAiEndpointChat({
    baseUrl: config.ai.openAiFallbackBaseUrl,
    apiKey: fallbackKey,
    model: config.ai.openAiFallbackModel,
    req,
    tools,
    requestTimeoutMs: config.requestTimeoutMs,
    logger,
  });
}

async function executeCopilotStudioChat(
  config: AppConfig,
  req: AiChatRequest,
): Promise<AiChatResponse> {
  let token = config.ai.copilotDirectLineSecret.trim();

  if (!token && config.ai.copilotTokenEndpoint) {
    const tokenRes = await fetch(config.ai.copilotTokenEndpoint, {
      method: 'GET',
      signal: AbortSignal.timeout(15000),
    });
    if (!tokenRes.ok) {
      throw new Error(
        `Falha ao obter token do Microsoft Copilot Studio (HTTP ${tokenRes.status}).`,
      );
    }
    const tokenData = (await tokenRes.json()) as { token?: string };
    token = tokenData.token?.trim() ?? '';
  }

  if (!token) {
    throw new Error(
      'Microsoft Copilot Studio ainda nao configurado (defina COPILOT_TOKEN_ENDPOINT ou COPILOT_DIRECTLINE_SECRET ao promover para Producao).',
    );
  }

  const base = config.ai.copilotBaseUrl;
  const authHeaders = {
    Authorization: `Bearer ${token}`,
    'Content-Type': 'application/json',
  };

  req.onStreamEvent?.({
    type: 'status',
    text: 'Conectando ao Agente Microsoft Copilot Studio...',
  });

  const convRes = await fetch(`${base}/conversations`, {
    method: 'POST',
    headers: authHeaders,
    signal: AbortSignal.timeout(15000),
  });
  if (!convRes.ok) {
    throw new Error(`Falha ao iniciar conversa no Copilot Studio (HTTP ${convRes.status}).`);
  }
  const convData = (await convRes.json()) as { conversationId: string; token?: string };
  const conversationId = convData.conversationId;
  const convHeaders = {
    Authorization: `Bearer ${convData.token || token}`,
    'Content-Type': 'application/json',
  };

  const sendRes = await fetch(
    `${base}/conversations/${encodeURIComponent(conversationId)}/activities`,
    {
      method: 'POST',
      headers: convHeaders,
      body: JSON.stringify({
        type: 'message',
        from: { id: req.toolContext?.userScope?.userId ?? 'taskflow-user' },
        text: req.userPrompt,
        locale: 'pt-BR',
        channelData: {
          assistantInstructions: req.systemPrompt,
          userId: req.toolContext?.userScope?.userId ?? null,
        },
      }),
      signal: AbortSignal.timeout(15000),
    },
  );
  if (!sendRes.ok) {
    throw new Error(`Falha ao enviar mensagem ao Copilot Studio (HTTP ${sendRes.status}).`);
  }

  req.onStreamEvent?.({
    type: 'status',
    text: 'Aguardando resposta do Microsoft Copilot Studio...',
  });

  const senderId = req.toolContext?.userScope?.userId ?? 'taskflow-user';
  const deadline = Date.now() + Math.min(Math.max(config.requestTimeoutMs, 30000), 45000);
  let watermark = '';
  while (Date.now() < deadline) {
    await new Promise((r) => setTimeout(r, 850));
    const q = watermark ? `?watermark=${encodeURIComponent(watermark)}` : '';
    const actRes = await fetch(
      `${base}/conversations/${encodeURIComponent(conversationId)}/activities${q}`,
      {
        method: 'GET',
        headers: convHeaders,
        signal: AbortSignal.timeout(10000),
      },
    );
    if (!actRes.ok) continue;
    const actData = (await actRes.json()) as {
      watermark?: string;
      activities?: Array<{
        type?: string;
        from?: { id?: string; role?: string };
        text?: string;
      }>;
    };
    if (actData.watermark) watermark = actData.watermark;
    const botReplies = (actData.activities ?? []).filter(
      (a) =>
        a.type === 'message' &&
        a.from?.id !== senderId &&
        a.from?.id !== 'taskflow-user' &&
        typeof a.text === 'string' &&
        a.text.trim().length > 0,
    );
    if (botReplies.length > 0) {
      const fullContent = botReplies.map((r) => r.text!.trim()).join('\n\n');
      req.onStreamEvent?.({ type: 'delta', text: fullContent });
      return {
        provider: 'copilot',
        model: 'copilot-studio-agent',
        content: fullContent,
        toolsUsed: [],
      };
    }
  }

  throw new Error('Tempo limite aguardando resposta do Agente Microsoft Copilot Studio.');
}

export async function executeUnifiedAiChat(
  config: AppConfig,
  req: AiChatRequest,
  tools: UnifiedToolDefinition[],
  logger: StructuredLogger,
): Promise<AiChatResponse> {
  switch (config.ai.provider) {
    case 'gemini':
      return executeGeminiChat(config, req, tools, logger);
    case 'copilot':
      return executeCopilotStudioChat(config, req);
    case 'openai_compatible':
      return executeOpenAiCompatibleChat(config, req, tools, logger);
  }
}
