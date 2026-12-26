import type { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import { z } from 'zod';
import type { AppConfig } from '../config/env.js';
import { SYNTHETIC_DATA_NOTICE } from '../data/syntheticActivities.js';
import type { StructuredLogger } from '../logging/logger.js';
import {
  ConsultarAtividadesInputSchema,
  ConsultarAtividadesOutputSchema,
  ResumoProgramacaoInputSchema,
  ResumoProgramacaoOutputSchema,
  VerificarConexaoInputSchema,
  VerificarConexaoOutputSchema,
} from '../schemas/toolSchemas.js';
import { queryActivities, summarizeSchedule } from '../services/activityQueryService.js';
import { buildUnifiedToolCatalog } from '../services/operationalToolsService.js';

const READ_ONLY_ANNOTATIONS = {
  readOnlyHint: true,
  destructiveHint: false,
  idempotentHint: true,
  openWorldHint: false,
} as const;

function buildToolResult(payload: unknown) {
  return {
    content: [
      {
        type: 'text' as const,
        text: JSON.stringify(payload, null, 2),
      },
    ],
    structuredContent: payload as Record<string, unknown>,
  };
}

export function registerTaskflowTools(
  server: McpServer,
  config: AppConfig,
  logger: StructuredLogger,
): void {
  // Modo supabase_readonly: registra verificar_conexao + as 7 ferramentas operacionais reais no MCP (para o Copilot Studio)
  if (config.dataMode === 'supabase_readonly') {
    server.registerTool(
      'verificar_conexao',
      {
        title: 'Verificar Conexao TaskFlow MCP',
        description:
          'Verifica a saude, versao, ambiente e modo de leitura operacional (Read-Only) do servidor MCP do TaskFlow AI.',
        inputSchema: VerificarConexaoInputSchema,
        annotations: READ_ONLY_ANNOTATIONS,
      },
      async (args) => {
        const startedAt = Date.now();
        const input = VerificarConexaoInputSchema.parse(args ?? {});
        const payload = {
          status: 'ok',
          servico: config.serviceName,
          versao: config.serviceVersion,
          ambiente: config.taskflowEnv,
          modo_dados: config.dataMode,
          dados_sinteticos: false,
          aviso_dados: 'Leitura operacional determinista (PostgREST Read-Only).',
          data_hora_consulta: new Date().toISOString(),
          ...(input.echo ? { echo: input.echo } : {}),
        };
        logger.info('mcp_tool_executed', {
          tool: 'verificar_conexao',
          durationMs: Date.now() - startedAt,
        });
        return buildToolResult(payload);
      },
    );

    const unified = buildUnifiedToolCatalog(config, logger);
    for (const def of unified) {
      server.registerTool(
        def.name,
        {
          title: def.title,
          description: def.description,
          inputSchema: (def.zodInputSchema as typeof VerificarConexaoInputSchema | undefined) ?? z.object({}).passthrough(),
          annotations: READ_ONLY_ANNOTATIONS,
        },
        async (args: Record<string, unknown>) => {
          const startedAt = Date.now();
          const result = await def.execute((args ?? {}) as Record<string, unknown>);
          logger.info('mcp_tool_executed', {
            tool: def.name,
            durationMs: Date.now() - startedAt,
          });
          return buildToolResult(result);
        },
      );
    }
    return;
  }

  // 1. verificar_conexao (Modo Sintetico Fase 1)
  server.registerTool(
    'verificar_conexao',
    {
      title: 'Verificar Conexao TaskFlow MCP',
      description:
        'Verifica a saude, versao, ambiente (DEV) e modo de dados sinteticos do servidor MCP do TaskFlow AI.',
      inputSchema: VerificarConexaoInputSchema,
      outputSchema: VerificarConexaoOutputSchema,
      annotations: READ_ONLY_ANNOTATIONS,
    },
    async (args) => {
      const startedAt = Date.now();
      const input = VerificarConexaoInputSchema.parse(args ?? {});
      const payload = VerificarConexaoOutputSchema.parse({
        status: 'ok',
        servico: config.serviceName,
        versao: config.serviceVersion,
        ambiente: config.taskflowEnv,
        modo_dados: config.dataMode,
        dados_sinteticos: true,
        aviso_dados: SYNTHETIC_DATA_NOTICE,
        data_hora_consulta: new Date().toISOString(),
        ...(input.echo ? { echo: input.echo } : {}),
      });

      logger.info('mcp_tool_executed', {
        tool: 'verificar_conexao',
        durationMs: Date.now() - startedAt,
      });

      return buildToolResult(payload);
    },
  );

  // 2. consultar_atividades
  server.registerTool(
    'consultar_atividades',
    {
      title: 'Consultar Atividades (Dados Sinteticos)',
      description:
        'Consulta atividades sinteticas de manutencao e operacao do TaskFlow com filtros por periodo, segmento (SUBESTACAO, LINHA_TRANSMISSAO, OPERACAO), equipe, status (PROG, ANDA, CONC, CANC, RPGR), local e paginacao.',
      inputSchema: ConsultarAtividadesInputSchema,
      outputSchema: ConsultarAtividadesOutputSchema,
      annotations: READ_ONLY_ANNOTATIONS,
    },
    async (args) => {
      const startedAt = Date.now();
      const input = ConsultarAtividadesInputSchema.parse(args ?? {});
      const rawResult = queryActivities(input);
      const payload = ConsultarAtividadesOutputSchema.parse(rawResult);

      logger.info('mcp_tool_executed', {
        tool: 'consultar_atividades',
        durationMs: Date.now() - startedAt,
        filtros: input,
        totalEncontrado: payload.total_encontrado,
        retornados: payload.atividades.length,
      });

      return buildToolResult(payload);
    },
  );

  // 3. resumo_programacao
  server.registerTool(
    'resumo_programacao',
    {
      title: 'Resumo da Programacao (Dados Sinteticos)',
      description:
        'Calcula deterministicamente indicadores agregados da programacao sintetica (totais por status, segmento, equipe, distribuicao por periodo e horas programadas) consistentes com consultar_atividades.',
      inputSchema: ResumoProgramacaoInputSchema,
      outputSchema: ResumoProgramacaoOutputSchema,
      annotations: READ_ONLY_ANNOTATIONS,
    },
    async (args) => {
      const startedAt = Date.now();
      const input = ResumoProgramacaoInputSchema.parse(args ?? {});
      const rawResult = summarizeSchedule(input);
      const payload = ResumoProgramacaoOutputSchema.parse(rawResult);

      logger.info('mcp_tool_executed', {
        tool: 'resumo_programacao',
        durationMs: Date.now() - startedAt,
        filtros: input,
        totalAtividades: payload.total_atividades,
      });

      return buildToolResult(payload);
    },
  );
}
