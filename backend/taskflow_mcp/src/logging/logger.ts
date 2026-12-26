export type LogLevel = 'debug' | 'info' | 'warn' | 'error';

const LEVEL_WEIGHT: Record<LogLevel, number> = {
  debug: 10,
  info: 20,
  warn: 30,
  error: 40,
};

const SENSITIVE_KEY_PATTERN =
  /(api[-_]?key|authorization|token|secret|password|senha|credential|supabase|cookie|jwt)/i;

/**
 * Remove ou mascara campos sensiveis antes de serializar em log estruturado.
 */
export function sanitizeForLog(value: unknown, depth = 0): unknown {
  if (depth > 5) return '[TRUNCATED_DEPTH]';
  if (value === null || value === undefined) return value;
  if (typeof value === 'string') {
    return value.length > 300 ? `${value.slice(0, 300)}...[TRUNCATED]` : value;
  }
  if (typeof value === 'number' || typeof value === 'boolean') {
    return value;
  }
  if (Array.isArray(value)) {
    return value.slice(0, 20).map((item) => sanitizeForLog(item, depth + 1));
  }
  if (typeof value === 'object') {
    const out: Record<string, unknown> = {};
    for (const [k, v] of Object.entries(value as Record<string, unknown>)) {
      if (SENSITIVE_KEY_PATTERN.test(k)) {
        out[k] = '[REDACTED]';
      } else {
        out[k] = sanitizeForLog(v, depth + 1);
      }
    }
    return out;
  }
  return String(value);
}

export class StructuredLogger {
  private readonly minWeight: number;
  private readonly sink: (line: string) => void;

  constructor(
    level: LogLevel = 'info',
    sink: (line: string) => void = (line) => process.stdout.write(`${line}\n`),
  ) {
    this.minWeight = LEVEL_WEIGHT[level];
    this.sink = sink;
  }

  debug(event: string, meta?: Record<string, unknown>): void {
    this.emit('debug', event, meta);
  }

  info(event: string, meta?: Record<string, unknown>): void {
    this.emit('info', event, meta);
  }

  warn(event: string, meta?: Record<string, unknown>): void {
    this.emit('warn', event, meta);
  }

  error(event: string, meta?: Record<string, unknown>): void {
    this.emit('error', event, meta);
  }

  private emit(level: LogLevel, event: string, meta?: Record<string, unknown>): void {
    if (LEVEL_WEIGHT[level] < this.minWeight) return;
    const entry: Record<string, unknown> = {
      timestamp: new Date().toISOString(),
      level,
      service: 'taskflow-mcp-server',
      event,
    };
    if (meta) {
      entry.meta = sanitizeForLog(meta);
    }
    this.sink(JSON.stringify(entry));
  }
}
