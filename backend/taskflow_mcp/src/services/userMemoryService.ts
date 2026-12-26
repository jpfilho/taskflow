import crypto from 'node:crypto';
import fs from 'node:fs/promises';
import path from 'node:path';
import { z } from 'zod';
import type { AppConfig } from '../config/env.js';
import type { UnifiedToolDefinition } from './operationalToolsService.js';

export interface UserMemoryFact {
  id: string;
  text: string;
  category: string;
  updatedAt: string;
}

export interface StoredConversationMessage {
  role: 'user' | 'assistant';
  content: string;
  toolsUsed?: string[];
  timestamp: string;
}

export interface UserMemoryStoreData {
  userId: string;
  updatedAt: string;
  facts: UserMemoryFact[];
  conversations: Record<string, StoredConversationMessage[]>;
}

const UuidSchema = z.string().uuid();
const MAX_FACTS_PER_USER = 30;
const MAX_CONVERSATIONS_PER_USER = 25;
const MAX_MESSAGES_PER_CONVERSATION = 40;

const inMemoryTestStore = new Map<string, UserMemoryStoreData>();

export function clearInMemoryUserMemoryStore(): void {
  inMemoryTestStore.clear();
}

function validateUserId(userId: string): string {
  const parsed = UuidSchema.safeParse(userId.trim());
  if (!parsed.success) {
    throw new Error('Identificador de usuario invalido para memoria.');
  }
  return parsed.data;
}

function getMemoryFilePath(userId: string): string {
  const safeId = validateUserId(userId);
  return path.resolve(process.cwd(), 'data', 'user_memory', `${safeId}.json`);
}

function createEmptyStore(userId: string): UserMemoryStoreData {
  return {
    userId,
    updatedAt: new Date().toISOString(),
    facts: [],
    conversations: {},
  };
}

export async function loadUserMemory(
  config: AppConfig,
  rawUserId: string,
): Promise<UserMemoryStoreData> {
  const userId = validateUserId(rawUserId);
  if (config.nodeEnv === 'test') {
    return inMemoryTestStore.get(userId) ?? createEmptyStore(userId);
  }

  const filePath = getMemoryFilePath(userId);
  try {
    const raw = await fs.readFile(filePath, 'utf8');
    const parsed = JSON.parse(raw) as Partial<UserMemoryStoreData>;
    return {
      userId,
      updatedAt: typeof parsed.updatedAt === 'string' ? parsed.updatedAt : new Date().toISOString(),
      facts: Array.isArray(parsed.facts) ? parsed.facts.slice(0, MAX_FACTS_PER_USER) : [],
      conversations:
        parsed.conversations && typeof parsed.conversations === 'object'
          ? parsed.conversations
          : {},
    };
  } catch {
    return createEmptyStore(userId);
  }
}

async function persistUserMemory(config: AppConfig, data: UserMemoryStoreData): Promise<void> {
  data.updatedAt = new Date().toISOString();
  if (config.nodeEnv === 'test') {
    inMemoryTestStore.set(data.userId, JSON.parse(JSON.stringify(data)) as UserMemoryStoreData);
    return;
  }

  const filePath = getMemoryFilePath(data.userId);
  const dir = path.dirname(filePath);
  await fs.mkdir(dir, { recursive: true, mode: 0o700 });
  const tmpPath = `${filePath}.tmp`;
  await fs.writeFile(tmpPath, `${JSON.stringify(data, null, 2)}\n`, {
    encoding: 'utf8',
    mode: 0o600,
  });
  await fs.rename(tmpPath, filePath);
}

export async function upsertUserMemoryFact(
  config: AppConfig,
  rawUserId: string,
  text: string,
  category = 'preferencia',
): Promise<UserMemoryFact[]> {
  const cleanText = text.trim().replace(/\s+/g, ' ').slice(0, 400);
  if (!cleanText) {
    throw new Error('Texto da memoria nao pode ser vazio.');
  }
  const cleanCategory = category.trim().slice(0, 40) || 'preferencia';
  const store = await loadUserMemory(config, rawUserId);
  const now = new Date().toISOString();

  const existingIdx = store.facts.findIndex(
    (f) => f.text.toLowerCase() === cleanText.toLowerCase(),
  );
  if (existingIdx >= 0) {
    store.facts[existingIdx] = {
      ...store.facts[existingIdx],
      text: cleanText,
      category: cleanCategory,
      updatedAt: now,
    };
  } else {
    store.facts.unshift({
      id: crypto.randomUUID(),
      text: cleanText,
      category: cleanCategory,
      updatedAt: now,
    });
  }

  if (store.facts.length > MAX_FACTS_PER_USER) {
    store.facts = store.facts.slice(0, MAX_FACTS_PER_USER);
  }

  await persistUserMemory(config, store);
  return store.facts;
}

export async function deleteUserMemoryFact(
  config: AppConfig,
  rawUserId: string,
  factId?: string,
): Promise<UserMemoryFact[]> {
  const store = await loadUserMemory(config, rawUserId);
  if (!factId) {
    store.facts = [];
  } else {
    store.facts = store.facts.filter((f) => f.id !== factId);
  }
  await persistUserMemory(config, store);
  return store.facts;
}

export async function getUserAssistantConversation(
  config: AppConfig,
  rawUserId: string,
  assistantId: string,
): Promise<StoredConversationMessage[]> {
  const cleanAssistant = assistantId.trim().slice(0, 80);
  if (!cleanAssistant) return [];
  const store = await loadUserMemory(config, rawUserId);
  return store.conversations[cleanAssistant] ?? [];
}

export async function saveUserAssistantConversation(
  config: AppConfig,
  rawUserId: string,
  assistantId: string,
  messages: StoredConversationMessage[],
): Promise<StoredConversationMessage[]> {
  const cleanAssistant = assistantId.trim().slice(0, 80);
  if (!cleanAssistant) return [];
  const store = await loadUserMemory(config, rawUserId);

  if (messages.length === 0) {
    delete store.conversations[cleanAssistant];
  } else {
    store.conversations[cleanAssistant] = messages.slice(-MAX_MESSAGES_PER_CONVERSATION);
    const keys = Object.keys(store.conversations);
    if (keys.length > MAX_CONVERSATIONS_PER_USER) {
      delete store.conversations[keys[0]!];
    }
  }

  await persistUserMemory(config, store);
  return store.conversations[cleanAssistant] ?? [];
}

export async function appendTurnToUserConversation(params: {
  config: AppConfig;
  userId: string;
  assistantId: string;
  userPrompt: string;
  assistantReply: string;
  toolsUsed: string[];
}): Promise<void> {
  const { config, userId, assistantId, userPrompt, assistantReply, toolsUsed } = params;
  const cleanAssistant = assistantId.trim().slice(0, 80);
  if (!cleanAssistant || !assistantReply.trim()) return;

  const store = await loadUserMemory(config, userId);
  const current = store.conversations[cleanAssistant] ?? [];
  const now = new Date().toISOString();

  current.push({
    role: 'user',
    content: userPrompt.slice(0, 16000),
    timestamp: now,
  });
  current.push({
    role: 'assistant',
    content: assistantReply.slice(0, 24000),
    ...(toolsUsed.length > 0 ? { toolsUsed } : {}),
    timestamp: now,
  });

  store.conversations[cleanAssistant] = current.slice(-MAX_MESSAGES_PER_CONVERSATION);
  await persistUserMemory(config, store);
}

export function buildUserMemoryPromptSection(facts: readonly UserMemoryFact[]): string {
  if (facts.length === 0) return '';
  const lines = facts.map((f, idx) => `${idx + 1}. [${f.category}] ${f.text}`);
  return `\n\n# MEMÓRIA PERSISTENTE DESTE USUÁRIO\nConsidere estas preferências e contextos salvos especificamente para este usuário:\n${lines.join('\n')}`;
}

const SalvarMemoriaArgs = z
  .object({
    lembranca: z.string().min(3).max(400),
    categoria: z
      .enum(['preferencia', 'operacional', 'equipamento', 'formato'])
      .default('preferencia'),
  })
  .strict();

export function buildUserMemoryTool(
  config: AppConfig,
  userId: string,
): UnifiedToolDefinition {
  return {
    name: 'salvar_memoria_usuario',
    title: 'Salvar Preferencia ou Contexto na Memoria do Usuario',
    description:
      'Salva uma preferencia, foco operacional, subestacao/equipamento acompanhado ou formato preferido na memoria individual permanente do usuario logado quando ele pedir para lembrar algo.',
    zodInputSchema: SalvarMemoriaArgs,
    parametersJsonSchema: {
      type: 'object',
      properties: {
        lembranca: {
          type: 'string',
          description:
            'Fato ou preferencia objetiva para lembrar sobre este usuario (ex.: "Prefere tabelas resumidas e acompanha prioritariamente a SE Teresina TSD").',
        },
        categoria: {
          type: 'string',
          enum: ['preferencia', 'operacional', 'equipamento', 'formato'],
          description: 'Categoria da memoria.',
        },
      },
      required: ['lembranca'],
      additionalProperties: false,
    },
    execute: async (rawArgs) => {
      const input = SalvarMemoriaArgs.parse(rawArgs ?? {});
      const facts = await upsertUserMemoryFact(
        config,
        userId,
        input.lembranca,
        input.categoria,
      );
      return {
        salvo: true,
        total_memorias_usuario: facts.length,
        lembranca_registrada: input.lembranca,
      };
    },
  };
}
