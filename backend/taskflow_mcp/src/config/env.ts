import { z } from 'zod';

export type AiProviderType = 'gemini' | 'openai_compatible' | 'copilot';
export type DataModeType = 'synthetic' | 'supabase_readonly';

const envSchema = z.object({
  NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
  TASKFLOW_ENV: z.enum(['dev', 'test', 'prod']).default('dev'),
  DATA_MODE: z.enum(['synthetic', 'supabase_readonly']).default('synthetic'),
  PORT: z.coerce.number().int().min(0).max(65535).default(3005),
  HOST: z.string().min(1).default('127.0.0.1'),
  MCP_API_KEY: z.string().min(16, 'MCP_API_KEY deve possuir ao menos 16 caracteres.'),
  MCP_API_KEY_HEADER: z
    .string()
    .min(1)
    .max(64)
    .regex(/^[a-z0-9-]+$/i, 'Nome de cabecalho invalido.')
    .default('x-api-key'),
  MCP_RATE_LIMIT_WINDOW_MS: z.coerce.number().int().min(1000).max(3600000).default(60000),
  MCP_RATE_LIMIT_MAX_REQUESTS: z.coerce.number().int().min(1).max(1000).default(60),
  MCP_MAX_PAYLOAD_BYTES: z.coerce.number().int().min(1024).max(2097152).default(65536),
  MCP_REQUEST_TIMEOUT_MS: z.coerce.number().int().min(500).max(120000).default(10000),
  LOG_LEVEL: z.enum(['debug', 'info', 'warn', 'error']).default('info'),

  // Supabase PostgREST read-only (usado apenas quando DATA_MODE=supabase_readonly)
  SUPABASE_REST_URL: z.string().url().optional(),
  SUPABASE_ANON_KEY: z.string().min(10).optional(),

  // Gateway Multi-Provedor de IA (DEV: gemini / openai_compatible | PROD: copilot)
  AI_PROVIDER: z.enum(['gemini', 'openai_compatible', 'copilot']).default('gemini'),
  AI_DEFAULT_MODEL: z.string().min(1).default('gemini-3-flash-preview'),
  AI_CORS_ORIGINS: z
    .string()
    .default('http://localhost:8081,http://127.0.0.1:8081,http://192.168.18.38:8081'),
  AI_ALLOWED_EMAILS: z.string().optional(),

  GEMINI_API_KEY: z.string().optional(),
  GEMINI_API_BASE_URL: z
    .string()
    .url()
    .default('https://generativelanguage.googleapis.com/v1beta'),

  OPENAI_COMPATIBLE_API_KEY: z.string().optional(),
  OPENAI_COMPATIBLE_BASE_URL: z
    .string()
    .url()
    .default('https://www.genspark.ai/api/llm_proxy/v1'),

  OPENAI_FALLBACK_API_KEY: z.string().optional(),
  OPENAI_FALLBACK_BASE_URL: z
    .string()
    .url()
    .default('https://integrate.api.nvidia.com/v1'),
  OPENAI_FALLBACK_MODEL: z
    .string()
    .min(1)
    .default('nvidia/nemotron-3.5-lightning-30b-a3b'),

  COPILOT_DIRECTLINE_SECRET: z.string().optional(),
  COPILOT_TOKEN_ENDPOINT: z.string().url().optional(),
  COPILOT_BASE_URL: z
    .string()
    .url()
    .default('https://directline.botframework.com/v3/directline'),
});

export interface AiRuntimeSettings {
  provider: AiProviderType;
  defaultModel: string;
  geminiApiKey: string;
  geminiBaseUrl: string;
  openAiCompatibleApiKey: string;
  openAiCompatibleBaseUrl: string;
  openAiFallbackApiKey: string;
  openAiFallbackBaseUrl: string;
  openAiFallbackModel: string;
  copilotDirectLineSecret: string;
  copilotTokenEndpoint: string;
  copilotBaseUrl: string;
}

export interface AppConfig {
  readonly serviceName: 'taskflow-mcp-server';
  readonly serviceVersion: '0.1.0';
  readonly nodeEnv: 'development' | 'test' | 'production';
  readonly taskflowEnv: 'dev' | 'test' | 'prod';
  readonly dataMode: DataModeType;
  readonly port: number;
  readonly host: string;
  readonly apiKey: string;
  readonly apiKeyHeader: string;
  readonly rateLimitWindowMs: number;
  readonly rateLimitMaxRequests: number;
  readonly maxPayloadBytes: number;
  readonly requestTimeoutMs: number;
  readonly logLevel: 'debug' | 'info' | 'warn' | 'error';
  readonly supabaseRestUrl?: string;
  readonly supabaseAnonKey?: string;
  readonly corsOrigins: readonly string[];
  readonly aiAllowedEmails: readonly string[];
  readonly ai: AiRuntimeSettings;
}

export function loadConfig(env: NodeJS.ProcessEnv = process.env): AppConfig {
  const cleanedEnv: Record<string, string | undefined> = { ...env };
  for (const key of [
    'SUPABASE_REST_URL',
    'SUPABASE_ANON_KEY',
    'GEMINI_API_KEY',
    'OPENAI_COMPATIBLE_API_KEY',
    'OPENAI_FALLBACK_API_KEY',
    'COPILOT_DIRECTLINE_SECRET',
    'COPILOT_TOKEN_ENDPOINT',
  ]) {
    if (typeof cleanedEnv[key] === 'string' && cleanedEnv[key]!.trim() === '') {
      delete cleanedEnv[key];
    }
  }

  const parsed = envSchema.safeParse(cleanedEnv);
  if (!parsed.success) {
    const issues = parsed.error.issues
      .map((i) => `${i.path.join('.') || 'env'}: ${i.message}`)
      .join('; ');
    throw new Error(`Configuracao invalida (fail-closed): ${issues}`);
  }

  const data = parsed.data;
  if (data.MCP_API_KEY.startsWith('PREENCHER')) {
    throw new Error('Configuracao invalida (fail-closed): MCP_API_KEY ainda contem valor placeholder.');
  }

  if (data.DATA_MODE === 'supabase_readonly') {
    if (!data.SUPABASE_REST_URL || !data.SUPABASE_ANON_KEY) {
      throw new Error(
        'Configuracao invalida (fail-closed): SUPABASE_REST_URL e SUPABASE_ANON_KEY sao obrigatorios em DATA_MODE=supabase_readonly.',
      );
    }
  }

  const corsOrigins = data.AI_CORS_ORIGINS.split(',')
    .map((s) => s.trim())
    .filter(Boolean);
  const aiAllowedEmails = (data.AI_ALLOWED_EMAILS ?? '')
    .split(',')
    .map((s) => s.trim().toLowerCase())
    .filter(Boolean);

  // Objeto ai mutavel apenas em memoria de DEV para troca dinamica de chave/provedor
  const aiSettings: AiRuntimeSettings = {
    provider: data.AI_PROVIDER,
    defaultModel: data.AI_DEFAULT_MODEL,
    geminiApiKey: data.GEMINI_API_KEY?.trim() ?? '',
    geminiBaseUrl: data.GEMINI_API_BASE_URL.replace(/\/+$/, ''),
    openAiCompatibleApiKey: data.OPENAI_COMPATIBLE_API_KEY?.trim() ?? '',
    openAiCompatibleBaseUrl: data.OPENAI_COMPATIBLE_BASE_URL.replace(/\/+$/, ''),
    openAiFallbackApiKey: data.OPENAI_FALLBACK_API_KEY?.trim() ?? '',
    openAiFallbackBaseUrl: data.OPENAI_FALLBACK_BASE_URL.replace(/\/+$/, ''),
    openAiFallbackModel: data.OPENAI_FALLBACK_MODEL.trim(),
    copilotDirectLineSecret: data.COPILOT_DIRECTLINE_SECRET?.trim() ?? '',
    copilotTokenEndpoint: data.COPILOT_TOKEN_ENDPOINT?.trim() ?? '',
    copilotBaseUrl: data.COPILOT_BASE_URL.replace(/\/+$/, ''),
  };

  return Object.freeze({
    serviceName: 'taskflow-mcp-server',
    serviceVersion: '0.1.0',
    nodeEnv: data.NODE_ENV,
    taskflowEnv: data.TASKFLOW_ENV,
    dataMode: data.DATA_MODE,
    port: data.PORT,
    host: data.HOST,
    apiKey: data.MCP_API_KEY,
    apiKeyHeader: data.MCP_API_KEY_HEADER.toLowerCase(),
    rateLimitWindowMs: data.MCP_RATE_LIMIT_WINDOW_MS,
    rateLimitMaxRequests: data.MCP_RATE_LIMIT_MAX_REQUESTS,
    maxPayloadBytes: data.MCP_MAX_PAYLOAD_BYTES,
    requestTimeoutMs: data.MCP_REQUEST_TIMEOUT_MS,
    logLevel: data.LOG_LEVEL,
    supabaseRestUrl: data.SUPABASE_REST_URL?.replace(/\/+$/, ''),
    supabaseAnonKey: data.SUPABASE_ANON_KEY,
    corsOrigins: Object.freeze(corsOrigins),
    aiAllowedEmails: Object.freeze(aiAllowedEmails),
    ai: aiSettings,
  });
}
