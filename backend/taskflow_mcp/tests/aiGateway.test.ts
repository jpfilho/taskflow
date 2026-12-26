import { Client } from '@modelcontextprotocol/sdk/client/index.js';
import { StreamableHTTPClientTransport } from '@modelcontextprotocol/sdk/client/streamableHttp.js';
import type { AddressInfo } from 'node:net';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { resetPrimaryProviderCooldown } from '../src/ai/aiProviders.js';
import { createApp } from '../src/app.js';
import { loadConfig, type AppConfig } from '../src/config/env.js';
import { StructuredLogger } from '../src/logging/logger.js';
import { clearOperationalRefCache } from '../src/services/operationalToolsService.js';
import {
  buildSignedNotaAnexoUrls,
  clearMediaProbeCache,
} from '../src/services/mediaProxyService.js';
import { clearInMemoryUserMemoryStore } from '../src/services/userMemoryService.js';
import { clearUserScopeCache } from '../src/services/userScopeService.js';

const TEST_MCP_KEY = 'test-only-mcp-key-0123456789abcdef';
const FAKE_SUPA_URL = 'http://supabase.mock.local/rest/v1';
const FAKE_SUPA_ANON = 'fake-supabase-anon-key-1234567890';
const FAKE_GEMINI_KEY = 'mock-gemini-unit-test-key-0001';

const ROOT_USER_ID = 'f6801beb-9e1e-441b-bcc1-4ee61f3eeac7';
const SCOPED_USER_ID = '3d037ec9-f72b-414a-9f0d-0be282a04d58';
const SECOND_USER_ID = '9f664302-ef96-45ea-a89c-cba3ccebc53f';

function buildConfig(overrides: Partial<Record<string, string>> = {}): AppConfig {
  return loadConfig({
    NODE_ENV: 'test',
    TASKFLOW_ENV: 'dev',
    DATA_MODE: 'supabase_readonly',
    PORT: '0',
    HOST: '127.0.0.1',
    MCP_API_KEY: TEST_MCP_KEY,
    SUPABASE_REST_URL: FAKE_SUPA_URL,
    SUPABASE_ANON_KEY: FAKE_SUPA_ANON,
    AI_PROVIDER: 'gemini',
    AI_DEFAULT_MODEL: 'gemini-3-flash-preview',
    GEMINI_API_KEY: FAKE_GEMINI_KEY,
    GEMINI_API_BASE_URL: 'https://gemini.mock.local/v1beta',
    OPENAI_COMPATIBLE_BASE_URL: 'https://primary-proxy.mock.local/v1',
    OPENAI_COMPATIBLE_API_KEY: 'mock-primary-unit-test-key-0001',
    OPENAI_FALLBACK_BASE_URL: 'https://fallback-proxy.mock.local/v1',
    OPENAI_FALLBACK_API_KEY: 'mock-fallback-unit-test-key-0002',
    OPENAI_FALLBACK_MODEL: 'nvidia/nemotron-3.5-lightning-30b-a3b',
    COPILOT_BASE_URL: 'https://directline.mock.local/v3/directline',
    COPILOT_DIRECTLINE_SECRET: 'dl-secret-mock-1234567890',
    AI_CORS_ORIGINS: 'http://localhost:8081',
    ...overrides,
  });
}

async function startTestServer(config: AppConfig) {
  const logs: string[] = [];
  const logger = new StructuredLogger('info', (line) => logs.push(line));
  const app = createApp(config, logger);
  let baseUrl = '';
  let closeFn: () => Promise<void> = async () => {};

  await new Promise<void>((resolve) => {
    const srv = app.listen(0, '127.0.0.1', () => {
      const addr = srv.address() as AddressInfo;
      baseUrl = `http://127.0.0.1:${addr.port}`;
      closeFn = () =>
        new Promise<void>((res, rej) => {
          srv.close((err) => (err ? rej(err) : res()));
        });
      resolve();
    });
  });

  return { baseUrl, logs, close: closeFn };
}

function handleMockUserScopeQueries(url: string): Response | null {
  if (url.startsWith(`${FAKE_SUPA_URL}/usuarios?id=eq.${ROOT_USER_ID}`)) {
    return new Response(
      JSON.stringify([{ id: ROOT_USER_ID, ativo: true, is_root: true }]),
      { status: 200, headers: { 'Content-Type': 'application/json' } },
    );
  }
  if (
    url.startsWith(`${FAKE_SUPA_URL}/usuarios?id=eq.${SCOPED_USER_ID}`) ||
    url.startsWith(`${FAKE_SUPA_URL}/usuarios?id=eq.${SECOND_USER_ID}`)
  ) {
    const id = url.includes(SCOPED_USER_ID) ? SCOPED_USER_ID : SECOND_USER_ID;
    return new Response(
      JSON.stringify([{ id, ativo: true, is_root: false }]),
      { status: 200, headers: { 'Content-Type': 'application/json' } },
    );
  }
  if (url.startsWith(`${FAKE_SUPA_URL}/usuarios_regionais?usuario_id=eq.${SCOPED_USER_ID}`)) {
    return new Response(
      JSON.stringify([
        {
          regional_id: 'reg-tsd',
          regionais: { id: 'reg-tsd', regional: 'Teresina' },
        },
      ]),
      { status: 200, headers: { 'Content-Type': 'application/json' } },
    );
  }
  if (url.startsWith(`${FAKE_SUPA_URL}/usuarios_divisoes?usuario_id=eq.${SCOPED_USER_ID}`)) {
    return new Response(
      JSON.stringify([
        {
          divisao_id: 'div-fmt',
          divisoes: { id: 'div-fmt', divisao: 'NEPTRFMT' },
        },
      ]),
      { status: 200, headers: { 'Content-Type': 'application/json' } },
    );
  }
  if (url.startsWith(`${FAKE_SUPA_URL}/usuarios_segmentos?usuario_id=eq.${SCOPED_USER_ID}`)) {
    return new Response(
      JSON.stringify([
        {
          segmento_id: 'seg-se',
          segmentos: { id: 'seg-se', segmento: 'Subestação' },
        },
      ]),
      { status: 200, headers: { 'Content-Type': 'application/json' } },
    );
  }
  if (url.startsWith(`${FAKE_SUPA_URL}/usuarios_regionais?usuario_id=eq.${SECOND_USER_ID}`)) {
    return new Response(
      JSON.stringify([{ regional_id: 'reg-rec', regionais: { id: 'reg-rec', regional: 'Recife' } }]),
      { status: 200, headers: { 'Content-Type': 'application/json' } },
    );
  }
  if (url.startsWith(`${FAKE_SUPA_URL}/usuarios_divisoes?usuario_id=eq.${SECOND_USER_ID}`)) {
    return new Response(JSON.stringify([]), {
      status: 200,
      headers: { 'Content-Type': 'application/json' },
    });
  }
  if (url.startsWith(`${FAKE_SUPA_URL}/usuarios_segmentos?usuario_id=eq.${SECOND_USER_ID}`)) {
    return new Response(JSON.stringify([]), {
      status: 200,
      headers: { 'Content-Type': 'application/json' },
    });
  }
  if (url.startsWith(`${FAKE_SUPA_URL}/centros_trabalho?`)) {
    return new Response(
      JSON.stringify([
        {
          centro_trabalho: 'MNSE.TSA',
          regional_id: 'reg-tsd',
          divisao_id: 'div-fmt',
          segmento_id: 'seg-se',
          ativo: true,
        },
        {
          centro_trabalho: 'MNPT.PAF',
          regional_id: 'reg-rec',
          divisao_id: 'div-paf',
          segmento_id: 'seg-prot',
          ativo: true,
        },
      ]),
      { status: 200, headers: { 'Content-Type': 'application/json' } },
    );
  }
  return null;
}

describe('TaskFlow AI Gateway Multi-Provedor, Escopo Organizacional, Streaming Real & Memoria', () => {
  const realFetch = globalThis.fetch;

  afterEach(() => {
    globalThis.fetch = realFetch;
    resetPrimaryProviderCooldown();
    clearUserScopeCache();
    clearInMemoryUserMemoryStore();
    clearOperationalRefCache();
    clearMediaProbeCache();
    vi.restoreAllMocks();
  });

  it('expoe GET /api/ai/status com CORS controlado, 7 tools reais e sem vazar segredos', async () => {
    const srv = await startTestServer(buildConfig());
    try {
      const res = await realFetch(`${srv.baseUrl}/api/ai/status`, {
        headers: { Origin: 'http://localhost:8081' },
      });
      expect(res.status).toBe(200);
      expect(res.headers.get('access-control-allow-origin')).toBe('http://localhost:8081');

      const bodyText = await res.text();
      expect(bodyText).not.toContain(FAKE_GEMINI_KEY);
      expect(bodyText).not.toContain(FAKE_SUPA_ANON);

      const data = JSON.parse(bodyText) as {
        provider: string;
        configured: boolean;
        toolsAvailable: Array<{ name: string }>;
      };
      expect(data.provider).toBe('gemini');
      expect(data.configured).toBe(true);
      expect(data.toolsAvailable.map((t) => t.name)).toEqual([
        'resumo_operacional',
        'analisar_agrupamento_operacional',
        'consultar_tarefas',
        'consultar_notas_sap',
        'detalhar_nota_sap',
        'consultar_ordens_sap',
        'consultar_ats',
        'consultar_sis',
        'consultar_imagens_anexos_defeitos',
      ]);
    } finally {
      await srv.close();
    }
  });

  it('bloqueia POST /api/ai/chat sem X-Taskflow-User-Id (401 fail-closed) quando useTools=true em supabase_readonly', async () => {
    const srv = await startTestServer(buildConfig());
    try {
      const res = await realFetch(`${srv.baseUrl}/api/ai/chat`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ userPrompt: 'Liste todas as notas SAP' }),
      });
      expect(res.status).toBe(401);
      const body = (await res.json()) as { error: string };
      expect(body.error).toBe('user_scope_denied');
    } finally {
      await srv.close();
    }
  });

  it('aplica estritamente o escopo Regional/Divisao/Segmentos do usuario logado e bloqueia Nota SAP de outra regional', async () => {
    const srv = await startTestServer(buildConfig({ AI_PROVIDER: 'gemini' }));
    let geminiCallCount = 0;
    const capturedSupaUrls: string[] = [];
    let toolResponsePayload = '';

    globalThis.fetch = vi.fn(async (input: RequestInfo | URL, init?: RequestInit) => {
      const url =
        typeof input === 'string' ? input : input instanceof URL ? input.toString() : input.url;
      if (url.startsWith('http://127.0.0.1:')) {
        return realFetch(input, init);
      }

      const scopeResp = handleMockUserScopeQueries(url);
      if (scopeResp) return scopeResp;

      if (url.includes('gemini.mock.local')) {
        geminiCallCount++;
        if (geminiCallCount === 1) {
          return new Response(
            JSON.stringify({
              candidates: [
                {
                  content: {
                    role: 'model',
                    parts: [
                      {
                        functionCall: {
                          name: 'consultar_tarefas',
                          args: { limite: 5 },
                        },
                        thoughtSignature: 'sig-gemini3-preserve-me',
                      },
                      {
                        functionCall: {
                          name: 'detalhar_nota_sap',
                          args: { numero_nota: '99999999' },
                        },
                      },
                    ],
                  },
                },
              ],
            }),
            { status: 200, headers: { 'Content-Type': 'application/json' } },
          );
        }
        toolResponsePayload = String(init?.body ?? '');
        return new Response(
          JSON.stringify({
            candidates: [
              {
                content: {
                  role: 'model',
                  parts: [
                    {
                      text: 'Tarefas filtradas para Teresina/NEPTRFMT/Subestacao e nota 99999999 bloqueada por escopo.',
                    },
                  ],
                },
              },
            ],
          }),
          { status: 200, headers: { 'Content-Type': 'application/json' } },
        );
      }

      if (url.startsWith(`${FAKE_SUPA_URL}/tasks?`)) {
        capturedSupaUrls.push(url);
        return new Response(JSON.stringify([{ id: 't1', tarefa: 'Inspecao TSD' }]), {
          status: 200,
          headers: { 'Content-Type': 'application/json', 'content-range': '0-0/1' },
        });
      }

      if (url.startsWith(`${FAKE_SUPA_URL}/notas_sap?nota=eq.99999999`)) {
        // Nota pertence a MNPT.PAF (Recife), fora do escopo MNSE.TSA (Teresina) do SCOPED_USER_ID
        return new Response(
          JSON.stringify([
            {
              id: 'nota-recife',
              nota: '99999999',
              descricao: 'Nota sigilosa outra regional',
              centro_trabalho_responsavel: 'MNPT.PAF',
            },
          ]),
          { status: 200, headers: { 'Content-Type': 'application/json' } },
        );
      }

      throw new Error(`Unexpected URL: ${url}`);
    }) as typeof fetch;

    try {
      const res = await realFetch(`${srv.baseUrl}/api/ai/chat`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'X-Taskflow-User-Id': SCOPED_USER_ID,
        },
        body: JSON.stringify({
          systemPrompt: 'Voce e o assistente SAP.',
          userPrompt: 'Liste minhas tarefas e detalhe a nota 99999999.',
        }),
      });
      expect(res.status).toBe(200);
      expect(capturedSupaUrls.length).toBe(1);
      const decodedTaskQuery = decodeURIComponent(capturedSupaUrls[0]!);
      expect(decodedTaskQuery).toContain('regional_id=in.("reg-tsd")');
      expect(decodedTaskQuery).toContain('divisao_id=in.("div-fmt")');
      expect(decodedTaskQuery).toContain('segmento_id=in.("seg-se")');

      // Confirma que a nota de outra regional foi bloqueada e thoughtSignature preservado
      expect(toolResponsePayload).toContain('acesso_restrito_perfil');
      expect(toolResponsePayload).not.toContain('Nota sigilosa outra regional');
      expect(toolResponsePayload).toContain('sig-gemini3-preserve-me');
    } finally {
      await srv.close();
    }
  });

  it('transmite tokens SSE em tempo real (stream: true) com fallback OpenAI-compativel e progresso das tools', async () => {
    const srv = await startTestServer(buildConfig({ AI_PROVIDER: 'openai_compatible' }));
    let fallbackCalls = 0;

    globalThis.fetch = vi.fn(async (input: RequestInfo | URL, init?: RequestInit) => {
      const url =
        typeof input === 'string' ? input : input instanceof URL ? input.toString() : input.url;
      if (url.startsWith('http://127.0.0.1:')) {
        return realFetch(input, init);
      }

      const scopeResp = handleMockUserScopeQueries(url);
      if (scopeResp) return scopeResp;

      if (url.includes('primary-proxy.mock.local')) {
        return new Response(
          JSON.stringify({
            choices: [
              {
                message: {
                  role: 'assistant',
                  content: "Free-plan credits can't be used with the Genspark API / LLM proxy.",
                },
              },
            ],
          }),
          { status: 200, headers: { 'Content-Type': 'application/json' } },
        );
      }

      if (url.includes('fallback-proxy.mock.local')) {
        fallbackCalls++;
        const encoder = new TextEncoder();
        if (fallbackCalls === 1) {
          const stream1 = new ReadableStream<Uint8Array>({
            start(controller) {
              controller.enqueue(
                encoder.encode(
                  `data: ${JSON.stringify({
                    choices: [
                      {
                        delta: {
                          tool_calls: [
                            {
                              index: 0,
                              id: 'call_1',
                              function: { name: 'consultar_sis', arguments: '{"lim' },
                            },
                          ],
                        },
                      },
                    ],
                  })}\n\n`,
                ),
              );
              controller.enqueue(
                encoder.encode(
                  `data: ${JSON.stringify({
                    choices: [
                      {
                        delta: {
                          tool_calls: [
                            {
                              index: 0,
                              function: { arguments: 'ite":5}' },
                            },
                          ],
                        },
                      },
                    ],
                  })}\n\ndata: [DONE]\n\n`,
                ),
              );
              controller.close();
            },
          });
          return new Response(stream1, {
            status: 200,
            headers: { 'Content-Type': 'text/event-stream; charset=utf-8' },
          });
        }

        const stream2 = new ReadableStream<Uint8Array>({
          start(controller) {
            for (const token of ['Foram ', 'consultadas ', '2 SIs ', 'no escopo TSD.']) {
              controller.enqueue(
                encoder.encode(
                  `data: ${JSON.stringify({ choices: [{ delta: { content: token } }] })}\n\n`,
                ),
              );
            }
            controller.enqueue(encoder.encode('data: [DONE]\n\n'));
            controller.close();
          },
        });
        return new Response(stream2, {
          status: 200,
          headers: { 'Content-Type': 'text/event-stream; charset=utf-8' },
        });
      }

      if (url.startsWith(`${FAKE_SUPA_URL}/sis?`)) {
        expect(decodeURIComponent(url)).toContain('cntr_trab=in.("MNSE.TSA")');
        return new Response(
          JSON.stringify([
            { id: '1', solicitacao: 'SI-2026-01' },
            { id: '2', solicitacao: 'SI-2026-02' },
          ]),
          { status: 200, headers: { 'Content-Type': 'application/json', 'content-range': '0-1/2' } },
        );
      }

      throw new Error(`Unexpected URL: ${url}`);
    }) as typeof fetch;

    try {
      const res = await realFetch(`${srv.baseUrl}/api/ai/chat`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'X-Taskflow-User-Id': SCOPED_USER_ID,
        },
        body: JSON.stringify({
          assistantId: 'sap-specialist',
          userPrompt: 'Liste as SIs abertas',
          stream: true,
        }),
      });
      expect(res.status).toBe(200);
      const sseText = await res.text();
      expect(sseText).toContain('Consultando ferramenta:');
      expect(sseText).toContain('consultar_sis');
      expect(sseText).toContain('"delta":"Foram "');
      expect(sseText).toContain('"delta":"consultadas "');
      expect(sseText).toContain('data: [DONE]');

      // Verifica que a conversa ficou salva na memoria exclusiva de SCOPED_USER_ID e NAO visivel para SECOND_USER_ID
      const memUser1 = await realFetch(`${srv.baseUrl}/api/ai/memory?assistantId=sap-specialist`, {
        headers: { 'X-Taskflow-User-Id': SCOPED_USER_ID },
      });
      const memBody1 = (await memUser1.json()) as {
        conversation: Array<{ content: string }>;
      };
      expect(memBody1.conversation.length).toBe(2);
      expect(memBody1.conversation[1]!.content).toBe('Foram consultadas 2 SIs no escopo TSD.');

      const memUser2 = await realFetch(`${srv.baseUrl}/api/ai/memory?assistantId=sap-specialist`, {
        headers: { 'X-Taskflow-User-Id': SECOND_USER_ID },
      });
      const memBody2 = (await memUser2.json()) as {
        conversation: Array<{ content: string }>;
      };
      expect(memBody2.conversation.length).toBe(0);
    } finally {
      await srv.close();
    }
  });

  it('isola memoria de longo prazo por usuario e suporta Copilot Studio + 8 tools no /mcp', async () => {
    const srv = await startTestServer(buildConfig({ AI_PROVIDER: 'copilot' }));

    globalThis.fetch = vi.fn(async (input: RequestInfo | URL, init?: RequestInit) => {
      const url =
        typeof input === 'string' ? input : input instanceof URL ? input.toString() : input.url;
      if (url.startsWith('http://127.0.0.1:')) {
        return realFetch(input, init);
      }
      const scopeResp = handleMockUserScopeQueries(url);
      if (scopeResp) return scopeResp;

      if (url === 'https://directline.mock.local/v3/directline/conversations') {
        return new Response(
          JSON.stringify({ conversationId: 'conv-prod-123', token: 'conv-token-abc' }),
          { status: 200, headers: { 'Content-Type': 'application/json' } },
        );
      }
      if (url.endsWith('/conversations/conv-prod-123/activities') && init?.method === 'POST') {
        const posted = String(init.body ?? '');
        expect(posted).toContain('Prefere tabelas compactas da SE Teresina');
        return new Response(JSON.stringify({ id: 'act-1' }), {
          status: 200,
          headers: { 'Content-Type': 'application/json' },
        });
      }
      if (
        url.includes('/conversations/conv-prod-123/activities') &&
        (!init?.method || init.method === 'GET')
      ) {
        return new Response(
          JSON.stringify({
            watermark: '1',
            activities: [
              {
                type: 'message',
                from: { id: 'copilot-agent' },
                text: 'Resposta homologada via Microsoft Copilot Studio com memoria do usuario.',
              },
            ],
          }),
          { status: 200, headers: { 'Content-Type': 'application/json' } },
        );
      }
      throw new Error(`Unexpected URL: ${url}`);
    }) as typeof fetch;

    try {
      // Salva preferencia na memoria do SCOPED_USER_ID
      const addFactRes = await realFetch(`${srv.baseUrl}/api/ai/memory/facts`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'X-Taskflow-User-Id': SCOPED_USER_ID,
        },
        body: JSON.stringify({
          text: 'Prefere tabelas compactas da SE Teresina',
          category: 'preferencia',
        }),
      });
      expect(addFactRes.status).toBe(200);

      const chatRes = await realFetch(`${srv.baseUrl}/api/ai/chat`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'X-Taskflow-User-Id': SCOPED_USER_ID,
        },
        body: JSON.stringify({ userPrompt: 'Resumo executivo' }),
      });
      expect(chatRes.status).toBe(200);
      const chatBody = (await chatRes.json()) as { provider: string; content: string };
      expect(chatBody.provider).toBe('copilot');
      expect(chatBody.content).toContain('Microsoft Copilot Studio');

      const transport = new StreamableHTTPClientTransport(new URL(`${srv.baseUrl}/mcp`), {
        requestInit: { headers: { 'x-api-key': TEST_MCP_KEY } },
      });
      const mcpClient = new Client({ name: 'copilot-studio-sim', version: '1.0.0' });
      await mcpClient.connect(transport);
      try {
        const listed = await mcpClient.listTools();
        expect(listed.tools.map((t) => t.name)).toEqual([
          'verificar_conexao',
          'resumo_operacional',
          'analisar_agrupamento_operacional',
          'consultar_tarefas',
          'consultar_notas_sap',
          'detalhar_nota_sap',
          'consultar_ordens_sap',
          'consultar_ats',
          'consultar_sis',
          'consultar_imagens_anexos_defeitos',
        ]);
      } finally {
        await mcpClient.close();
      }
    } finally {
      await srv.close();
    }
  });

  it('valida escopo e magic bytes no proxy de midia /api/ai/media/nota-anexo/:anexoId (401 sem auth, 403 fora do escopo, 200 video .mov salvo como .jpg)', async () => {
    const config = buildConfig();
    const srv = await startTestServer(config);
    const ALLOWED_ANEXO_ID = 'a39f7575-4ef9-47be-b1fa-f0a3867b1ba7';
    const OTHER_REGIONAL_ANEXO_ID = 'b48e8686-5ef9-47be-b1fa-f0a3867b1ba8';
    // QuickTime magic bytes: 00 00 00 14 66 74 79 70 71 74 20 20 ('ftypqt  ')
    const fakeMovBytes = Uint8Array.from([
      0x00, 0x00, 0x00, 0x14, 0x66, 0x74, 0x79, 0x70,
      0x71, 0x74, 0x20, 0x20, 0x00, 0x00, 0x02, 0x00,
    ]);

    globalThis.fetch = vi.fn(async (input: RequestInfo | URL, init?: RequestInit) => {
      const url =
        typeof input === 'string' ? input : input instanceof URL ? input.toString() : input.url;
      if (url.startsWith('http://127.0.0.1:')) {
        return realFetch(input, init);
      }
      const scopeResp = handleMockUserScopeQueries(url);
      if (scopeResp) return scopeResp;

      if (url.includes(`/notas_sap_anexos?id=eq.${ALLOWED_ANEXO_ID}`)) {
        return new Response(
          JSON.stringify([
            {
              id: ALLOWED_ANEXO_ID,
              nome_original: '11506705_Imagem1.jpg',
              caminho_arquivo: 'nota-1/11506705_Imagem1.jpg',
              bucket: 'notas-sap-anexos',
              mime_type: 'image/jpeg',
              notas_sap: {
                nota: '11506705',
                centro_trabalho_responsavel: 'MNSE.TSA',
              },
            },
          ]),
          { status: 200, headers: { 'Content-Type': 'application/json' } },
        );
      }
      if (url.includes(`/notas_sap_anexos?id=eq.${OTHER_REGIONAL_ANEXO_ID}`)) {
        return new Response(
          JSON.stringify([
            {
              id: OTHER_REGIONAL_ANEXO_ID,
              nome_original: '99999999_Imagem1.jpg',
              caminho_arquivo: 'nota-2/99999999_Imagem1.jpg',
              bucket: 'notas-sap-anexos',
              mime_type: 'image/jpeg',
              notas_sap: {
                nota: '99999999',
                centro_trabalho_responsavel: 'MNPT.PAF',
              },
            },
          ]),
          { status: 200, headers: { 'Content-Type': 'application/json' } },
        );
      }
      if (url.includes('/storage/v1/object/notas-sap-anexos/')) {
        return new Response(fakeMovBytes, {
          status: 200,
          headers: {
            'Content-Type': 'image/jpeg',
            'Content-Length': String(fakeMovBytes.byteLength),
          },
        });
      }
      throw new Error(`Unexpected URL: ${url}`);
    }) as typeof fetch;

    try {
      // 1) Sem assinatura nem X-Taskflow-User-Id -> 401
      const noAuthRes = await realFetch(
        `${srv.baseUrl}/api/ai/media/nota-anexo/${ALLOWED_ANEXO_ID}`,
      );
      expect(noAuthRes.status).toBe(401);

      // 2) Anexo de outra regional assinado para SCOPED_USER_ID -> 403 fail-closed
      const forbiddenSigned = buildSignedNotaAnexoUrls({
        config,
        gatewayApiBaseUrl: `${srv.baseUrl}/api/ai`,
        anexoId: OTHER_REGIONAL_ANEXO_ID,
        userId: SCOPED_USER_ID,
      });
      const forbiddenRes = await realFetch(forbiddenSigned.viewUrl);
      expect(forbiddenRes.status).toBe(403);

      // 3) Anexo autorizado (MNSE.TSA) com magic bytes QuickTime salvo como .jpg -> 200 video/quicktime
      const allowedSigned = buildSignedNotaAnexoUrls({
        config,
        gatewayApiBaseUrl: `${srv.baseUrl}/api/ai`,
        anexoId: ALLOWED_ANEXO_ID,
        userId: SCOPED_USER_ID,
      });
      const okRes = await realFetch(allowedSigned.viewUrl);
      expect(okRes.status).toBe(200);
      expect(okRes.headers.get('content-type')).toBe('video/quicktime');
      const streamedBytes = new Uint8Array(await okRes.arrayBuffer());
      expect(streamedBytes.byteLength).toBe(fakeMovBytes.byteLength);
    } finally {
      await srv.close();
    }
  });
});
