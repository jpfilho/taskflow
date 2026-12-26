import crypto from 'node:crypto';
import type { Request, Response, NextFunction } from 'express';
import { rateLimit } from 'express-rate-limit';
import type { AppConfig } from '../config/env.js';
import type { StructuredLogger } from '../logging/logger.js';

function sha256(value: string): Buffer {
  return crypto.createHash('sha256').update(value, 'utf8').digest();
}

/**
 * Comparacao em tempo constante independente do tamanho das chaves.
 */
export function constantTimeKeyMatches(provided: string, expected: string): boolean {
  if (!provided || !expected) return false;
  return crypto.timingSafeEqual(sha256(provided), sha256(expected));
}

/**
 * Middleware fail-closed de autenticacao por chave de API no header HTTP.
 */
export function createApiKeyAuthMiddleware(config: AppConfig, logger: StructuredLogger) {
  return (req: Request, res: Response, next: NextFunction): void => {
    if (!config.apiKey) {
      logger.error('auth_misconfigured');
      res.status(503).json({
        error: 'service_unavailable',
        message: 'Autenticacao do servidor nao configurada.',
      });
      return;
    }

    const rawHeader = req.headers[config.apiKeyHeader];
    const providedKey = Array.isArray(rawHeader) ? rawHeader[0] : rawHeader;

    if (typeof providedKey !== 'string' || providedKey.trim().length === 0) {
      logger.warn('auth_missing_api_key', {
        path: req.path,
        method: req.method,
        ip: req.ip,
      });
      res.status(401).json({
        error: 'unauthorized',
        message: 'Chave de API obrigatoria ausente.',
      });
      return;
    }

    if (!constantTimeKeyMatches(providedKey.trim(), config.apiKey)) {
      logger.warn('auth_invalid_api_key', {
        path: req.path,
        method: req.method,
        ip: req.ip,
      });
      res.status(401).json({
        error: 'unauthorized',
        message: 'Chave de API invalida.',
      });
      return;
    }

    next();
  };
}

/**
 * Rate limiter por IP para proteger o endpoint MCP contra abuso/DoS.
 */
export function createMcpRateLimiter(config: AppConfig, logger: StructuredLogger) {
  return rateLimit({
    windowMs: config.rateLimitWindowMs,
    limit: config.rateLimitMaxRequests,
    standardHeaders: 'draft-7',
    legacyHeaders: false,
    handler: (req, res) => {
      logger.warn('rate_limit_exceeded', {
        path: req.path,
        method: req.method,
        ip: req.ip,
      });
      res.status(429).json({
        error: 'too_many_requests',
        message: 'Limite de requisicoes excedido. Tente novamente em instantes.',
      });
    },
  });
}
