import { StreamableHTTPServerTransport } from '@modelcontextprotocol/sdk/server/streamableHttp.js';
import express, { type NextFunction, type Request, type Response } from 'express';
import { createAiGatewayRouter } from './ai/aiRouter.js';
import { createApiKeyAuthMiddleware, createMcpRateLimiter } from './auth/apiKeyAuth.js';
import type { AppConfig } from './config/env.js';
import type { StructuredLogger } from './logging/logger.js';
import { createTaskflowMcpServer } from './mcp/createMcpServer.js';

export function createApp(config: AppConfig, logger: StructuredLogger) {
  const app = express();

  app.disable('x-powered-by');
  app.set('trust proxy', 1);

  // Cabecalhos defensivos
  app.use((_req, res, next) => {
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.setHeader('X-Frame-Options', 'DENY');
    res.setHeader('Cache-Control', 'no-store');
    next();
  });

  // Limite estrito de tamanho de payload JSON
  app.use(express.json({ limit: config.maxPayloadBytes }));

  // Tratamento seguro de JSON malformado ou payload acima do limite
  app.use((err: unknown, _req: Request, res: Response, next: NextFunction) => {
    if (err && typeof err === 'object' && 'type' in err) {
      const errType = (err as { type?: string }).type;
      if (errType === 'entity.too.large') {
        res.status(413).json({
          error: 'payload_too_large',
          message: 'Payload excede o limite permitido.',
        });
        return;
      }
      if (errType === 'entity.parse.failed') {
        res.status(400).json({
          error: 'invalid_json',
          message: 'Corpo JSON invalido.',
        });
        return;
      }
    }
    next(err);
  });

  // Health check local (sem informacoes sensiveis)
  app.get('/health', (_req, res) => {
    res.status(200).json({
      status: 'ok',
      service: config.serviceName,
      version: config.serviceVersion,
      environment: config.taskflowEnv,
      data_mode: config.dataMode,
    });
  });

  const rateLimiter = createMcpRateLimiter(config, logger);
  const apiKeyAuth = createApiKeyAuthMiddleware(config, logger);

  // Gateway unificado de IA para o Flutter (Gemini DEV / Proxy / Copilot Studio PROD)
  app.use('/api/ai', createAiGatewayRouter(config, logger, rateLimiter));

  // Endpoint MCP Streamable HTTP (stateless)
  app.post('/mcp', rateLimiter, apiKeyAuth, async (req: Request, res: Response) => {
    const server = createTaskflowMcpServer(config, logger);
    const transport = new StreamableHTTPServerTransport({
      sessionIdGenerator: undefined,
    });

    let timedOut = false;
    const timeoutHandle = setTimeout(() => {
      timedOut = true;
      logger.warn('mcp_request_timeout', { path: req.path });
      if (!res.headersSent) {
        res.status(504).json({
          jsonrpc: '2.0',
          error: { code: -32001, message: 'Tempo limite de execucao excedido.' },
          id: null,
        });
      }
    }, config.requestTimeoutMs);

    res.on('close', () => {
      clearTimeout(timeoutHandle);
      void transport.close().catch(() => {});
      void server.close().catch(() => {});
    });

    try {
      await server.connect(transport);
      await transport.handleRequest(req, res, req.body);
    } catch (error) {
      clearTimeout(timeoutHandle);
      logger.error('mcp_request_error', {
        message: error instanceof Error ? error.message : 'Erro desconhecido',
      });
      if (!res.headersSent && !timedOut) {
        res.status(500).json({
          jsonrpc: '2.0',
          error: { code: -32603, message: 'Erro interno ao processar requisicao MCP.' },
          id: null,
        });
      }
    }
  });

  // Em modo stateless, GET/DELETE /mcp retornam 405 conforme especificacao Streamable HTTP
  const methodNotAllowed = (_req: Request, res: Response) => {
    res.status(405).json({
      jsonrpc: '2.0',
      error: { code: -32000, message: 'Metodo nao permitido em modo stateless.' },
      id: null,
    });
  };
  app.get('/mcp', rateLimiter, apiKeyAuth, methodNotAllowed);
  app.delete('/mcp', rateLimiter, apiKeyAuth, methodNotAllowed);

  // 404 padrao
  app.use((_req, res) => {
    res.status(404).json({
      error: 'not_found',
      message: 'Recurso nao encontrado.',
    });
  });

  // Fallback global de erro sem vazar stack trace
  app.use((err: unknown, _req: Request, res: Response, _next: NextFunction) => {
    logger.error('unhandled_http_error', {
      message: err instanceof Error ? err.message : 'Erro interno',
    });
    if (!res.headersSent) {
      res.status(500).json({
        error: 'internal_server_error',
        message: 'Erro interno no servidor.',
      });
    }
  });

  return app;
}
