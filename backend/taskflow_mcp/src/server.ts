import fs from 'node:fs';
import path from 'node:path';
import { createApp } from './app.js';
import { loadConfig } from './config/env.js';
import { StructuredLogger } from './logging/logger.js';

const envFile = path.resolve(process.cwd(), '.env');
if (fs.existsSync(envFile) && typeof process.loadEnvFile === 'function') {
  process.loadEnvFile(envFile);
}

const config = loadConfig();
const logger = new StructuredLogger(config.logLevel);
const app = createApp(config, logger);

const server = app.listen(config.port, config.host, () => {
  logger.info('server_started', {
    host: config.host,
    port: config.port,
    environment: config.taskflowEnv,
    dataMode: config.dataMode,
  });
});

function shutdown(signal: string): void {
  logger.info('server_shutting_down', { signal });
  server.close(() => {
    logger.info('server_stopped');
    process.exit(0);
  });
}

process.on('SIGINT', () => shutdown('SIGINT'));
process.on('SIGTERM', () => shutdown('SIGTERM'));
