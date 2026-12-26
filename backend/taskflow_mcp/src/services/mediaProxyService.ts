import crypto from 'node:crypto';
import { Readable } from 'node:stream';
import type { Request, Response } from 'express';
import type { AppConfig } from '../config/env.js';
import type { StructuredLogger } from '../logging/logger.js';
import {
  resolveTaskflowUserScope,
  UserScopeAccessError,
  type ResolvedUserScope,
} from './userScopeService.js';

export type DetectedMediaKind = 'image' | 'video' | 'document' | 'other';

export interface DetectedMediaInfo {
  mediaType: DetectedMediaKind;
  mimeType: string;
  disguisedVideoAsImage: boolean;
}

const UUID_REGEX =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const DEFAULT_MEDIA_TOKEN_TTL_MS = 7 * 24 * 60 * 60 * 1000; // 7 dias (escopo do usuario sempre revalidado ao vivo)

const headerProbeCache = new Map<
  string,
  { expiresAt: number; info: DetectedMediaInfo }
>();

export function clearMediaProbeCache(): void {
  headerProbeCache.clear();
}

function getSigningSecret(config: AppConfig): string {
  const base = config.apiKey?.trim() || 'taskflow-dev-media-fallback-key';
  return `taskflow-media-v1:${base}`;
}

function computeMediaHmac(
  secret: string,
  kind: 'nota-anexo',
  itemId: string,
  userId: string,
  exp: number,
): string {
  return crypto
    .createHmac('sha256', secret)
    .update(`v1:${kind}:${itemId}:${userId}:${exp}`)
    .digest('hex');
}

export function buildSignedNotaAnexoUrls(params: {
  config: AppConfig;
  gatewayApiBaseUrl?: string;
  anexoId: string;
  userId?: string;
  ttlMs?: number;
}): { viewUrl: string; downloadUrl: string } {
  const baseApi = (params.gatewayApiBaseUrl?.trim() || '/api/ai').replace(
    /\/+$/,
    '',
  );
  const uid = params.userId?.trim() || 'mcp-scoped';
  const exp = Date.now() + (params.ttlMs ?? DEFAULT_MEDIA_TOKEN_TTL_MS);
  const sig = computeMediaHmac(
    getSigningSecret(params.config),
    'nota-anexo',
    params.anexoId,
    uid,
    exp,
  );
  const qs = `uid=${encodeURIComponent(uid)}&exp=${exp}&sig=${sig}`;
  const viewUrl = `${baseApi}/media/nota-anexo/${encodeURIComponent(params.anexoId)}?${qs}`;
  return {
    viewUrl,
    downloadUrl: `${viewUrl}&download=1`,
  };
}

export function verifyMediaSignature(params: {
  config: AppConfig;
  kind: 'nota-anexo';
  itemId: string;
  userId: string;
  expRaw: string;
  sigRaw: string;
}): boolean {
  const exp = Number.parseInt(params.expRaw, 10);
  if (!Number.isFinite(exp) || exp < Date.now()) {
    return false;
  }
  const expected = computeMediaHmac(
    getSigningSecret(params.config),
    params.kind,
    params.itemId,
    params.userId,
    exp,
  );
  const provided = params.sigRaw.trim().toLowerCase();
  if (provided.length !== expected.length) return false;
  try {
    return crypto.timingSafeEqual(
      Buffer.from(provided, 'utf8'),
      Buffer.from(expected, 'utf8'),
    );
  } catch {
    return false;
  }
}

function inferFromExtensionOrMime(
  fallbackMime?: string,
  fileName?: string,
): DetectedMediaInfo {
  const ext = (fileName ?? '').split('.').pop()?.trim().toLowerCase() ?? '';
  const mime = (fallbackMime ?? '').trim().toLowerCase();

  if (
    mime.startsWith('video/') ||
    ['mp4', 'mov', 'webm', 'avi', 'mkv', 'm4v'].includes(ext)
  ) {
    return {
      mediaType: 'video',
      mimeType: mime.startsWith('video/')
        ? mime
        : ext === 'mov'
          ? 'video/quicktime'
          : 'video/mp4',
      disguisedVideoAsImage: false,
    };
  }

  if (
    mime.startsWith('image/') ||
    ['jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp'].includes(ext)
  ) {
    return {
      mediaType: 'image',
      mimeType: mime.startsWith('image/')
        ? mime
        : ext === 'png'
          ? 'image/png'
          : ext === 'webp'
            ? 'image/webp'
            : ext === 'gif'
              ? 'image/gif'
              : 'image/jpeg',
      disguisedVideoAsImage: false,
    };
  }

  if (
    mime === 'application/pdf' ||
    ext === 'pdf' ||
    ['doc', 'docx', 'xls', 'xlsx', 'txt', 'csv'].includes(ext)
  ) {
    return {
      mediaType: 'document',
      mimeType:
        mime || (ext === 'pdf' ? 'application/pdf' : 'application/octet-stream'),
      disguisedVideoAsImage: false,
    };
  }

  return {
    mediaType: 'other',
    mimeType: mime || 'application/octet-stream',
    disguisedVideoAsImage: false,
  };
}

/**
 * Inspeciona magic bytes reais do arquivo para corrigir casos classicos do SAP GOS
 * onde videos QuickTime/MP4 (.mov/.mp4) foram salvos com extensao `.jpg` e `image/jpeg`.
 */
export function detectMagicBytesMedia(
  head: Uint8Array,
  fallbackMime?: string,
  fileName?: string,
): DetectedMediaInfo {
  const ext = (fileName ?? '').split('.').pop()?.trim().toLowerCase() ?? '';
  const looksLikeImageExt = ['jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp'].includes(
    ext,
  );

  if (head.length >= 3 && head[0] === 0xff && head[1] === 0xd8 && head[2] === 0xff) {
    return {
      mediaType: 'image',
      mimeType: 'image/jpeg',
      disguisedVideoAsImage: false,
    };
  }

  if (
    head.length >= 8 &&
    head[0] === 0x89 &&
    head[1] === 0x50 &&
    head[2] === 0x4e &&
    head[3] === 0x47
  ) {
    return {
      mediaType: 'image',
      mimeType: 'image/png',
      disguisedVideoAsImage: false,
    };
  }

  if (
    head.length >= 4 &&
    head[0] === 0x47 &&
    head[1] === 0x49 &&
    head[2] === 0x46 &&
    head[3] === 0x38
  ) {
    return {
      mediaType: 'image',
      mimeType: 'image/gif',
      disguisedVideoAsImage: false,
    };
  }

  if (
    head.length >= 12 &&
    head[0] === 0x52 &&
    head[1] === 0x49 &&
    head[2] === 0x46 &&
    head[3] === 0x46 &&
    head[8] === 0x57 &&
    head[9] === 0x45 &&
    head[10] === 0x42 &&
    head[11] === 0x50
  ) {
    return {
      mediaType: 'image',
      mimeType: 'image/webp',
      disguisedVideoAsImage: false,
    };
  }

  // ISO BMFF / QuickTime container: bytes 4..8 == 'ftyp'
  if (
    head.length >= 12 &&
    head[4] === 0x66 &&
    head[5] === 0x74 &&
    head[6] === 0x79 &&
    head[7] === 0x70
  ) {
    const brand = Buffer.from(head.subarray(8, 12)).toString('ascii');
    const isQuickTime = brand === 'qt  ';
    return {
      mediaType: 'video',
      mimeType: isQuickTime ? 'video/quicktime' : 'video/mp4',
      disguisedVideoAsImage: looksLikeImageExt,
    };
  }

  // Matroska / WebM: 1A 45 DF A3
  if (
    head.length >= 4 &&
    head[0] === 0x1a &&
    head[1] === 0x45 &&
    head[2] === 0xdf &&
    head[3] === 0xa3
  ) {
    return {
      mediaType: 'video',
      mimeType: 'video/webm',
      disguisedVideoAsImage: looksLikeImageExt,
    };
  }

  // PDF: %PDF (25 50 44 46)
  if (
    head.length >= 4 &&
    head[0] === 0x25 &&
    head[1] === 0x50 &&
    head[2] === 0x44 &&
    head[3] === 0x46
  ) {
    return {
      mediaType: 'document',
      mimeType: 'application/pdf',
      disguisedVideoAsImage: false,
    };
  }

  return inferFromExtensionOrMime(fallbackMime, fileName);
}

function resolveSupabaseStorageOrigin(config: AppConfig): string {
  return (config.supabaseRestUrl ?? '').replace(/\/rest\/v1\/?$/, '');
}

function encodeStorageObjectPath(rawPath: string): string {
  return rawPath
    .split('/')
    .filter((seg) => seg.length > 0)
    .map((seg) => encodeURIComponent(seg))
    .join('/');
}

/**
 * Faz probe leve dos primeiros 16 bytes no Supabase Storage (com cache em memoria de 30 min)
 * para identificar videos `.mov` salvos como `.jpg` no SAP GOS antes mesmo de responder ao LLM.
 */
export async function probeStorageMediaHeader(params: {
  config: AppConfig;
  bucket?: string | null;
  caminhoArquivo?: string | null;
  fallbackMime?: string | null;
  fileName?: string | null;
  userBearerToken?: string;
}): Promise<DetectedMediaInfo> {
  const bucket = (params.bucket ?? 'notas-sap-anexos').trim();
  const caminho = (params.caminhoArquivo ?? '').trim();
  const fallback = inferFromExtensionOrMime(
    params.fallbackMime ?? undefined,
    params.fileName ?? undefined,
  );

  if (
    !bucket ||
    !caminho ||
    !params.config.supabaseRestUrl ||
    !params.config.supabaseAnonKey
  ) {
    return fallback;
  }

  const cacheKey = `${bucket}/${caminho}`;
  const cached = headerProbeCache.get(cacheKey);
  if (cached && cached.expiresAt > Date.now()) {
    return cached.info;
  }

  try {
    const storageOrigin = resolveSupabaseStorageOrigin(params.config);
    const url = `${storageOrigin}/storage/v1/object/${encodeURIComponent(bucket)}/${encodeStorageObjectPath(caminho)}`;
    const bearer = params.userBearerToken?.trim() || params.config.supabaseAnonKey;
    const res = await fetch(url, {
      method: 'GET',
      headers: {
        apikey: params.config.supabaseAnonKey,
        Authorization: `Bearer ${bearer}`,
        Range: 'bytes=0-15',
      },
      signal: AbortSignal.timeout(2500),
    });

    if (!res.ok) {
      return fallback;
    }

    const head = new Uint8Array(await res.arrayBuffer());
    const detected =
      head.length >= 4
        ? detectMagicBytesMedia(
            head,
            params.fallbackMime ?? undefined,
            params.fileName ?? undefined,
          )
        : fallback;

    headerProbeCache.set(cacheKey, {
      expiresAt: Date.now() + 30 * 60 * 1000,
      info: detected,
    });
    return detected;
  } catch {
    return fallback;
  }
}

function isWorkCenterAllowed(
  rawWorkCenter: unknown,
  scope: ResolvedUserScope,
): boolean {
  if (scope.isRoot) return true;
  if (!scope.hasConfiguredProfile || scope.allowedCentrosTrabalho.length === 0) {
    return false;
  }
  const target =
    typeof rawWorkCenter === 'string' ? rawWorkCenter.trim().toUpperCase() : '';
  if (!target) return false;
  return scope.allowedCentrosTrabalho.some(
    (ct) => ct.trim().toUpperCase() === target,
  );
}

/**
 * Endpoint Read-Only `GET /api/ai/media/nota-anexo/:anexoId`
 * - Exige assinatura HMAC temporaria valida OU cabecalho X-Taskflow-User-Id verificado;
 * - Revalida o escopo organizacional (Regional / Divisao / Segmentos) da Nota SAP pai (fail-closed);
 * - Corrige Content-Type real via magic bytes (suportando videos SAP GOS `.mov` salvos como `.jpg`) e Range streaming.
 */
export async function handleScopedNotaAnexoStream(
  req: Request,
  res: Response,
  config: AppConfig,
  logger: StructuredLogger,
): Promise<void> {
  const anexoId = String(req.params.anexoId ?? '').trim();
  if (!UUID_REGEX.test(anexoId)) {
    res.status(400).json({
      error: 'invalid_anexo_id',
      message: 'Identificador de anexo invalido.',
    });
    return;
  }

  if (!config.supabaseRestUrl || !config.supabaseAnonKey) {
    res.status(503).json({
      error: 'storage_unavailable',
      message: ' Armazenamento Supabase nao configurado neste modo.',
    });
    return;
  }

  const headerUidRaw = req.headers['x-taskflow-user-id'];
  const headerUid = Array.isArray(headerUidRaw) ? headerUidRaw[0] : headerUidRaw;
  const headerBearerRaw = req.headers['x-supabase-token'];
  const headerBearer = Array.isArray(headerBearerRaw)
    ? headerBearerRaw[0]
    : headerBearerRaw;

  const queryUid = typeof req.query.uid === 'string' ? req.query.uid.trim() : '';
  const queryExp = typeof req.query.exp === 'string' ? req.query.exp.trim() : '';
  const querySig = typeof req.query.sig === 'string' ? req.query.sig.trim() : '';
  const forceDownload = req.query.download === '1';

  let verifiedUserId = '';
  if (queryUid && queryExp && querySig) {
    const validSig = verifyMediaSignature({
      config,
      kind: 'nota-anexo',
      itemId: anexoId,
      userId: queryUid,
      expRaw: queryExp,
      sigRaw: querySig,
    });
    if (!validSig) {
      res.status(403).json({
        error: 'invalid_or_expired_media_signature',
        message: 'Assinatura de visualizacao expirada ou invalida.',
      });
      return;
    }
    verifiedUserId = queryUid;
  } else if (typeof headerUid === 'string' && headerUid.trim().length > 0) {
    verifiedUserId = headerUid.trim();
  } else {
    res.status(401).json({
      error: 'media_auth_required',
      message: 'Autenticacao de escopo obrigatoria para visualizar anexos SAP.',
    });
    return;
  }

  let userScope: ResolvedUserScope;
  try {
    userScope = await resolveTaskflowUserScope(
      config,
      verifiedUserId,
      typeof headerBearer === 'string' ? headerBearer : undefined,
    );
  } catch (err) {
    const status = err instanceof UserScopeAccessError ? err.statusCode : 403;
    res.status(status).json({
      error: 'media_scope_denied',
      message:
        err instanceof Error
          ? err.message
          : 'Escopo do usuario nao autorizado para anexos.',
    });
    return;
  }

  try {
    const bearer =
      (typeof headerBearer === 'string' && headerBearer.trim()) ||
      config.supabaseAnonKey;
    const metaUrl = `${config.supabaseRestUrl}/notas_sap_anexos?id=eq.${encodeURIComponent(anexoId)}&select=id,nota_sap_id,nome_original,nome_arquivo,caminho_arquivo,bucket,tipo_arquivo,mime_type,tamanho_bytes,notas_sap!inner(nota,centro_trabalho_responsavel)&limit=1`;
    const metaRes = await fetch(metaUrl, {
      headers: {
        apikey: config.supabaseAnonKey,
        Authorization: `Bearer ${bearer}`,
        Accept: 'application/json',
      },
      signal: AbortSignal.timeout(12000),
    });

    if (!metaRes.ok) {
      res.status(502).json({
        error: 'anexo_metadata_error',
        message: `Falha ao consultar metadados do anexo (HTTP ${metaRes.status}).`,
      });
      return;
    }

    const rows = (await metaRes.json()) as Array<{
      id: string;
      nome_original?: string | null;
      nome_arquivo?: string | null;
      caminho_arquivo?: string | null;
      bucket?: string | null;
      mime_type?: string | null;
      notas_sap?:
        | { nota?: string; centro_trabalho_responsavel?: string }
        | Array<{ nota?: string; centro_trabalho_responsavel?: string }>;
    }>;

    if (!Array.isArray(rows) || rows.length === 0) {
      res.status(404).json({
        error: 'anexo_not_found',
        message: 'Anexo SAP nao encontrado.',
      });
      return;
    }

    const row = rows[0];
    const notaParent = Array.isArray(row.notas_sap)
      ? row.notas_sap[0]
      : row.notas_sap;

    if (!isWorkCenterAllowed(notaParent?.centro_trabalho_responsavel, userScope)) {
      logger.warn('media_proxy_scope_blocked', {
        anexoId,
        nota: notaParent?.nota ?? null,
      });
      res.status(403).json({
        error: 'anexo_out_of_user_scope',
        message:
          'Este anexo pertence a uma Nota SAP fora da Regional/Divisao/Segmento do usuario logado.',
      });
      return;
    }

    const bucket = (row.bucket ?? 'notas-sap-anexos').trim();
    const caminho = (row.caminho_arquivo ?? '').trim();
    if (!bucket || !caminho) {
      res.status(404).json({
        error: 'anexo_storage_path_missing',
        message: 'Caminho do arquivo no Storage ausente.',
      });
      return;
    }

    const fileName = (row.nome_original || row.nome_arquivo || `${anexoId}.bin`)
      .replace(/["\r\n]/g, '')
      .trim();

    // Detecta o MIME real (com cache) para nao enviar video QuickTime com Content-Type image/jpeg
    const detected = await probeStorageMediaHeader({
      config,
      bucket,
      caminhoArquivo: caminho,
      fallbackMime: row.mime_type,
      fileName,
      userBearerToken: bearer,
    });

    const storageOrigin = resolveSupabaseStorageOrigin(config);
    const objectUrl = `${storageOrigin}/storage/v1/object/${encodeURIComponent(bucket)}/${encodeStorageObjectPath(caminho)}`;
    const upstreamHeaders: Record<string, string> = {
      apikey: config.supabaseAnonKey,
      Authorization: `Bearer ${bearer}`,
    };
    const rangeHeader = req.headers.range;
    if (typeof rangeHeader === 'string' && rangeHeader.trim().length > 0) {
      upstreamHeaders.Range = rangeHeader;
    }

    const objRes = await fetch(objectUrl, {
      method: 'GET',
      headers: upstreamHeaders,
      signal: AbortSignal.timeout(45000),
    });

    if (!objRes.ok || !objRes.body) {
      res.status(objRes.status === 404 ? 404 : 502).json({
        error: 'storage_fetch_failed',
        message: `Arquivo nao disponivel no Storage (HTTP ${objRes.status}).`,
      });
      return;
    }

    let downloadName = fileName;
    if (
      detected.disguisedVideoAsImage &&
      /\.(jpe?g|png)$/i.test(downloadName)
    ) {
      downloadName = downloadName.replace(
        /\.(jpe?g|png)$/i,
        detected.mimeType === 'video/quicktime' ? '.mov' : '.mp4',
      );
    }

    res.status(objRes.status);
    res.setHeader('Content-Type', detected.mimeType);
    res.setHeader('Cross-Origin-Resource-Policy', 'cross-origin');
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.setHeader('Cache-Control', 'private, max-age=3600');
    res.setHeader('Accept-Ranges', 'bytes');
    res.setHeader(
      'Content-Disposition',
      `${forceDownload ? 'attachment' : 'inline'}; filename="${encodeURIComponent(downloadName)}"`,
    );

    const contentLength = objRes.headers.get('content-length');
    if (contentLength) {
      res.setHeader('Content-Length', contentLength);
    }
    const contentRange = objRes.headers.get('content-range');
    if (contentRange) {
      res.setHeader('Content-Range', contentRange);
    }

    const nodeStream = Readable.fromWeb(objRes.body as never);
    nodeStream.on('error', () => {
      if (!res.writableEnded) res.end();
    });
    nodeStream.pipe(res);
  } catch (err) {
    logger.warn('media_proxy_stream_error', {
      anexoId,
      message: err instanceof Error ? err.message : 'erro inesperado',
    });
    if (!res.headersSent) {
      res.status(502).json({
        error: 'media_proxy_failed',
        message: 'Falha ao carregar midia do Storage.',
      });
    }
  }
}
