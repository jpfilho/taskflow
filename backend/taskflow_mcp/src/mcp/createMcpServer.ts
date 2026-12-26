import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import type { AppConfig } from '../config/env.js';
import type { StructuredLogger } from '../logging/logger.js';
import { registerTaskflowTools } from '../tools/registerTools.js';

export function createTaskflowMcpServer(
  config: AppConfig,
  logger: StructuredLogger,
): McpServer {
  const server = new McpServer({
    name: config.serviceName,
    version: config.serviceVersion,
  });

  registerTaskflowTools(server, config, logger);
  return server;
}
