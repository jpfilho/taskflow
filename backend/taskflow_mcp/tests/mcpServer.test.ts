import { Client } from '@modelcontextprotocol/sdk/client/index.js';
import { StreamableHTTPClientTransport } from '@modelcontextprotocol/sdk/client/streamableHttp.js';
import type { AddressInfo } from 'node:net';
import fs from 'node:fs/promises';
import path from 'node:path';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createApp } from '../src/app.js';
import { loadConfig, type AppConfig } from '../src/config/env.js';
import { StructuredLogger } from '../src/logging/logger.js';

const TEST_API_KEY = 'test-only-synthetic-mcp-key-0123456789abcdef';

function createTestConfig(overrides: Partial<Record<string, string>> = {}): AppConfig {
  return loadConfig({
    NODE_ENV: 'test',
    TASKFLOW_ENV: 'test',
    PORT: '0',
    HOST: '127.0.0.1',
    MCP_API_KEY: TEST_API_KEY,
    MCP_API_KEY_HEADER: 'x-api-key',
    MCP_RATE_LIMIT_WINDOW_MS: '60000',
    MCP_RATE_LIMIT_MAX_REQUESTS: '100',
    MCP_MAX_PAYLOAD_BYTES: '65536',
    MCP_REQUEST_TIMEOUT_MS: '5000',
    LOG_LEVEL: 'info',
    ...overrides,
  });
}

describe('TaskFlow MCP Server - Fase 1 (PoC Sintetica)', () => {
  let baseUrl = '';
  let serverClose: (() => Promise<void>) | undefined;
  const capturedLogs: string[] = [];

  beforeAll(async () => {
    const config = createTestConfig();
    const logger = new StructuredLogger('debug', (line) => capturedLogs.push(line));
    const app = createApp(config, logger);

    await new Promise<void>((resolve) => {
      const srv = app.listen(0, '127.0.0.1', () => {
        const addr = srv.address() as AddressInfo;
        baseUrl = `http://127.0.0.1:${addr.port}`;
        serverClose = () =>
          new Promise<void>((res, rej) => {
            srv.close((err) => (err ? rej(err) : res()));
          });
        resolve();
      });
    });
  });

  afterAll(async () => {
    if (serverClose) await serverClose();
  });

  it('falha em modo fail-closed quando MCP_API_KEY esta ausente ou com placeholder', () => {
    expect(() => loadConfig({ MCP_API_KEY: '' })).toThrow(/fail-closed/i);
    expect(() =>
      loadConfig({ MCP_API_KEY: 'PREENCHER_COM_CHAVE_ALEATORIA_FORTE_MIN_32_CHARS' }),
    ).toThrow(/fail-closed/i);
  });

  it('responde healthcheck local sem expor dados sensiveis', async () => {
    const res = await fetch(`${baseUrl}/health`);
    expect(res.status).toBe(200);
    const body = (await res.json()) as Record<string, unknown>;
    expect(body).toEqual({
      status: 'ok',
      service: 'taskflow-mcp-server',
      version: '0.1.0',
      environment: 'test',
      data_mode: 'synthetic',
    });
  });

  it('rejeita requisicoes ao /mcp sem autenticacao (401)', async () => {
    const res = await fetch(`${baseUrl}/mcp`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'tools/list' }),
    });
    expect(res.status).toBe(401);
  });

  it('rejeita requisicoes ao /mcp com chave invalida (401)', async () => {
    const res = await fetch(`${baseUrl}/mcp`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'x-api-key': 'chave-invalida-qualquer',
      },
      body: JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'tools/list' }),
    });
    expect(res.status).toBe(401);
  });

  it('retorna 405 em GET /mcp autenticado (modo stateless Streamable HTTP)', async () => {
    const res = await fetch(`${baseUrl}/mcp`, {
      method: 'GET',
      headers: { 'x-api-key': TEST_API_KEY },
    });
    expect(res.status).toBe(405);
  });

  it('negocia protocolo MCP via StreamableHTTPClientTransport, descobre as 3 tools e executa cada uma', async () => {
    const transport = new StreamableHTTPClientTransport(new URL(`${baseUrl}/mcp`), {
      requestInit: {
        headers: {
          'x-api-key': TEST_API_KEY,
        },
      },
    });
    const client = new Client({ name: 'taskflow-test-client', version: '1.0.0' });

    await client.connect(transport);

    try {
      // Descoberta das ferramentas
      const toolsResult = await client.listTools();
      const toolNames = toolsResult.tools.map((t) => t.name).sort();
      expect(toolNames).toEqual([
        'consultar_atividades',
        'resumo_programacao',
        'verificar_conexao',
      ]);

      for (const tool of toolsResult.tools) {
        expect(tool.annotations?.readOnlyHint).toBe(true);
        expect(tool.annotations?.destructiveHint).toBe(false);
      }

      // 1. verificar_conexao
      const connRes = await client.callTool({
        name: 'verificar_conexao',
        arguments: { echo: 'ping-poc' },
      });
      expect(connRes.isError).toBeFalsy();
      const connData = connRes.structuredContent as Record<string, unknown>;
      expect(connData.status).toBe('ok');
      expect(connData.dados_sinteticos).toBe(true);
      expect(connData.modo_dados).toBe('synthetic');
      expect(connData.echo).toBe('ping-poc');

      // 2. consultar_atividades (com filtros + paginacao)
      const listRes = await client.callTool({
        name: 'consultar_atividades',
        arguments: {
          segmento: 'SUBESTACAO',
          limite: 25,
          offset: 0,
        },
      });
      expect(listRes.isError).toBeFalsy();
      const listData = listRes.structuredContent as {
        dados_sinteticos: boolean;
        total_encontrado: number;
        atividades: Array<{
          segmento: string;
          status: string;
          equipe: string;
          horas_programadas: number;
        }>;
      };
      expect(listData.dados_sinteticos).toBe(true);
      expect(listData.total_encontrado).toBeGreaterThan(0);
      expect(listData.atividades.length).toBe(listData.total_encontrado);
      for (const a of listData.atividades) {
        expect(a.segmento).toBe('SUBESTACAO');
      }

      // 3. resumo_programacao (mesmo filtro -> consistencia matematica)
      const summaryRes = await client.callTool({
        name: 'resumo_programacao',
        arguments: {
          segmento: 'SUBESTACAO',
        },
      });
      expect(summaryRes.isError).toBeFalsy();
      const summaryData = summaryRes.structuredContent as {
        dados_sinteticos: boolean;
        total_atividades: number;
        atividades_por_status: Record<string, number>;
        atividades_por_segmento: Record<string, number>;
        atividades_por_equipe: Record<string, number>;
        horas_programadas_total: number;
      };
      expect(summaryData.dados_sinteticos).toBe(true);
      expect(summaryData.total_atividades).toBe(listData.total_encontrado);

      const expectedHours = listData.atividades.reduce(
        (acc, item) => acc + item.horas_programadas,
        0,
      );
      expect(summaryData.horas_programadas_total).toBe(expectedHours);
      expect(summaryData.atividades_por_segmento.SUBESTACAO).toBe(listData.total_encontrado);

      const sumByStatus = Object.values(summaryData.atividades_por_status).reduce(
        (a, b) => a + b,
        0,
      );
      expect(sumByStatus).toBe(summaryData.total_atividades);

      // Validacao de parametros incorretos (data_inicial > data_final)
      const invalidRes = await client.callTool({
        name: 'consultar_atividades',
        arguments: {
          data_inicial: '2026-12-20',
          data_final: '2026-12-10',
        },
      });
      expect(invalidRes.isError).toBe(true);
    } finally {
      await transport.close();
      await client.close();
    }
  });

  it('rejeita payload acima do limite configurado (413)', async () => {
    const oversized = JSON.stringify({ data: 'x'.repeat(70000) });
    const res = await fetch(`${baseUrl}/mcp`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'x-api-key': TEST_API_KEY,
      },
      body: oversized,
    });
    expect(res.status).toBe(413);
  });

  it('aplica rate limiting e retorna 429 quando o limite e excedido', async () => {
    const strictConfig = createTestConfig({ MCP_RATE_LIMIT_MAX_REQUESTS: '2' });
    const logger = new StructuredLogger('error', () => {});
    const strictApp = createApp(strictConfig, logger);

    const srv = await new Promise<import('node:http').Server>((resolve) => {
      const s = strictApp.listen(0, '127.0.0.1', () => resolve(s));
    });

    try {
      const addr = srv.address() as AddressInfo;
      const url = `http://127.0.0.1:${addr.port}/mcp`;

      const r1 = await fetch(url, { method: 'GET', headers: { 'x-api-key': TEST_API_KEY } });
      const r2 = await fetch(url, { method: 'GET', headers: { 'x-api-key': TEST_API_KEY } });
      const r3 = await fetch(url, { method: 'GET', headers: { 'x-api-key': TEST_API_KEY } });

      expect(r1.status).toBe(405);
      expect(r2.status).toBe(405);
      expect(r3.status).toBe(429);
    } finally {
      await new Promise<void>((res) => srv.close(() => res()));
    }
  });

  it('garante isolamento completo do banco de dados e ausencia da chave nos logs', async () => {
    const pkgRaw = await fs.readFile(path.resolve(process.cwd(), 'package.json'), 'utf8');
    const pkg = JSON.parse(pkgRaw) as { dependencies?: Record<string, string> };
    const deps = Object.keys(pkg.dependencies ?? {});
    expect(deps.some((d) => d.includes('supabase') || d === 'pg' || d.includes('postgres'))).toBe(
      false,
    );

    // Garante que a chave de API nunca foi gravada nos logs capturados
    const joinedLogs = capturedLogs.join('\n');
    expect(joinedLogs.includes(TEST_API_KEY)).toBe(false);
  });
});
