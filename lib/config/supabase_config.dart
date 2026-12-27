import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseConfig {
  // URLs de Desenvolvimento (Servidor Antigo VPS)
  static const String _devSupabaseUrl = 'http://212.85.0.249:8000';
  static const String _devApiBaseUrl = 'http://212.85.0.249:3001';

  // URLs de Produção (Rede Interna - Supabase/Kong: 8000, Node/API: 3001, Web: 8085)
  static const String _prodSupabaseUrl = 'http://10.140.50.12:8000';
  static const String _prodApiBaseUrl = 'http://10.140.50.12:3001';

  // Prefixo encaminhado pelo proxy reverso (IIS) para a API Node.js (:3001)
  static const String nodeApiProxyPrefix = '/node-api';

  // Release (Produção) vs Debug/Local (Desenvolvimento)
  static const String _env =
      String.fromEnvironment('ENVIRONMENT', defaultValue: '');

  // Origem(ns) explicitamente autorizada(s) para acesso web via proxy reverso.
  // Exemplo homologação + HTTPS definitivo:
  // --dart-define=TASKFLOW_PROXY_ORIGIN=http://10.128.1.219:8085,https://10.128.1.219,https://taskflow.empresa.com.br
  static const String _proxyOriginEnv =
      String.fromEnvironment('TASKFLOW_PROXY_ORIGIN', defaultValue: '');

  /// Normaliza e valida estritamente uma origem explícita de proxy (`https` ou `http`
  /// explicitamente autorizado para homologação controlada, com host válido, sem
  /// credenciais, sem caminho/query/fragmento; portas padrão 80/443 normalizadas RFC 6454).
  static String? normalizeProxyOrigin(String rawOrigin) {
    final trimmed = rawOrigin.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.isEmpty) return null;

    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasAuthority || uri.host.isEmpty) return null;
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'https' && scheme != 'http') return null;
    if (uri.userInfo.isNotEmpty) return null;
    if (uri.path.isNotEmpty && uri.path != '/') return null;
    if (uri.hasQuery || uri.hasFragment) return null;

    final defaultPort = scheme == 'https' ? 443 : 80;
    final int? effectivePort =
        (uri.hasPort && uri.port != defaultPort && uri.port != 0)
            ? uri.port
            : null;

    return Uri(
      scheme: scheme,
      host: uri.host.toLowerCase(),
      port: effectivePort,
    ).origin;
  }

  /// Mantém compatibilidade para validação exclusiva de origens HTTPS.
  static String? normalizeHttpsOrigin(String rawOrigin) {
    final normalized = normalizeProxyOrigin(rawOrigin);
    if (normalized == null || !normalized.startsWith('https://')) return null;
    return normalized;
  }

  /// Extrai o conjunto de origens explicitamente autorizadas em [rawConfig].
  static Set<String> parseAuthorizedProxyOrigins(String rawConfig) {
    if (rawConfig.trim().isEmpty) return const <String>{};
    final result = <String>{};
    for (final part in rawConfig.split(RegExp(r'[,;]'))) {
      final normalized = normalizeProxyOrigin(part);
      if (normalized != null) {
        result.add(normalized);
      }
    }
    return result;
  }

  /// Retorna a origem do navegador somente quando:
  /// 1. A execução é Web ([isWeb] == true);
  /// 2. [currentUri] possui esquema `https` ou `http` válido;
  /// 3. A origem normalizada (esquema + host + porta) coincide EXATAMENTE com
  ///    uma origem previamente cadastrada em [proxyOriginConfig].
  static String? resolveAuthorizedProxyOrigin({
    required bool isWeb,
    required Uri currentUri,
    String proxyOriginConfig = _proxyOriginEnv,
  }) {
    if (!isWeb) return null;
    final authorized = parseAuthorizedProxyOrigins(proxyOriginConfig);
    if (authorized.isEmpty) return null;

    final scheme = currentUri.scheme.toLowerCase();
    if (!currentUri.hasAuthority ||
        currentUri.host.isEmpty ||
        (scheme != 'https' && scheme != 'http')) {
      return null;
    }

    final defaultPort = scheme == 'https' ? 443 : 80;
    final int? effectivePort =
        (currentUri.hasPort && currentUri.port != defaultPort && currentUri.port != 0)
            ? currentUri.port
            : null;

    final browserOrigin = Uri(
      scheme: scheme,
      host: currentUri.host.toLowerCase(),
      port: effectivePort,
    ).origin;

    return authorized.contains(browserOrigin) ? browserOrigin : null;
  }

  /// Origem do proxy reverso atualmente ativa (ou `null` fora do proxy autorizado).
  static String? get activeProxyOrigin => resolveAuthorizedProxyOrigin(
        isWeb: kIsWeb,
        currentUri: Uri.base,
      );

  /// Indica se a sessão Web atual está operando através de origem autorizada de proxy.
  static bool get isUsingAuthorizedProxy => activeProxyOrigin != null;

  /// Resolve a URL base do Supabase/Kong garantindo precedência da origem
  /// autorizada de proxy sobre [environment], preservando integralmente produção direta, DEV e mobile.
  static String resolveSupabaseUrl({
    required bool isWeb,
    required bool isReleaseMode,
    required Uri currentUri,
    String environment = _env,
    String proxyOriginConfig = _proxyOriginEnv,
  }) {
    final proxyOrigin = resolveAuthorizedProxyOrigin(
      isWeb: isWeb,
      currentUri: currentUri,
      proxyOriginConfig: proxyOriginConfig,
    );
    if (proxyOrigin != null) return proxyOrigin;

    if (environment == 'production' || environment == 'prod') {
      return _prodSupabaseUrl;
    }
    if (environment == 'dev') return _devSupabaseUrl;

    if (isWeb) {
      final host = currentUri.host;
      if (host.contains('212.85.0.249') ||
          host.contains('localhost') ||
          host.contains('127.0.0.1')) {
        return _devSupabaseUrl;
      }
      if (host.contains('10.140.50.12')) {
        return _prodSupabaseUrl;
      }
    }
    return isReleaseMode ? _prodSupabaseUrl : _devSupabaseUrl;
  }

  /// Resolve a URL base da API Node.js (`:3001` direto ou `<proxyOrigin>/node-api` via IIS).
  static String resolveApiBaseUrl({
    required bool isWeb,
    required bool isReleaseMode,
    required Uri currentUri,
    String environment = _env,
    String proxyOriginConfig = _proxyOriginEnv,
  }) {
    final proxyOrigin = resolveAuthorizedProxyOrigin(
      isWeb: isWeb,
      currentUri: currentUri,
      proxyOriginConfig: proxyOriginConfig,
    );
    if (proxyOrigin != null) return '$proxyOrigin$nodeApiProxyPrefix';

    if (environment == 'production' || environment == 'prod') {
      return _prodApiBaseUrl;
    }
    if (environment == 'dev') return _devApiBaseUrl;

    if (isWeb) {
      final host = currentUri.host;
      if (host.contains('212.85.0.249') ||
          host.contains('localhost') ||
          host.contains('127.0.0.1')) {
        return _devApiBaseUrl;
      }
      if (host.contains('10.140.50.12')) {
        return _prodApiBaseUrl;
      }
    }
    return isReleaseMode ? _prodApiBaseUrl : _devApiBaseUrl;
  }

  static String get supabaseUrl => resolveSupabaseUrl(
        isWeb: kIsWeb,
        isReleaseMode: kReleaseMode,
        currentUri: Uri.base,
      );

  static String get apiBaseUrl => resolveApiBaseUrl(
        isWeb: kIsWeb,
        isReleaseMode: kReleaseMode,
        currentUri: Uri.base,
      );

  /// Reescreve dinamicamente URLs persistidas do Supabase Storage (`/storage/v1/...`)
  /// entre origens conhecidas do TaskFlow (produção interna `10.140.50.12:8000`,
  /// DEV `212.85.0.249:8000` e origens autorizadas no proxy), evitando
  /// Mixed Content e timeout sem alterar registros gravados no banco.
  static String? normalizeStorageUrl(
    String? rawUrl, {
    String? targetSupabaseBaseUrl,
    String proxyOriginConfig = _proxyOriginEnv,
  }) {
    if (rawUrl == null) return null;
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return rawUrl;

    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasAuthority || !uri.path.startsWith('/storage/v1/')) {
      return rawUrl;
    }

    final int? effectivePort = (uri.hasPort &&
            uri.port != 0 &&
            !((uri.scheme.toLowerCase() == 'https' && uri.port == 443) ||
                (uri.scheme.toLowerCase() == 'http' && uri.port == 80)))
        ? uri.port
        : null;
    final sourceOrigin = Uri(
      scheme: uri.scheme.toLowerCase(),
      host: uri.host.toLowerCase(),
      port: effectivePort,
    ).origin;

    final knownOrigins = <String>{
      _prodSupabaseUrl,
      _devSupabaseUrl,
      ...parseAuthorizedProxyOrigins(proxyOriginConfig),
    };
    if (!knownOrigins.contains(sourceOrigin)) {
      return rawUrl;
    }

    final targetBase =
        (targetSupabaseBaseUrl ?? supabaseUrl).replaceAll(RegExp(r'/+$'), '');
    final suffixIndex = trimmed.indexOf('/storage/v1/');
    if (suffixIndex == -1) return rawUrl;
    return '$targetBase${trimmed.substring(suffixIndex)}';
  }

  // Chave anon do Supabase
  static const String supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJyb2xlIjoiYW5vbiIsImlzcyI6InN1cGFiYXNlIiwiaWF0IjoxNzY1ODE3OTgzLCJleHAiOjIwODExNzc5ODN9.YQByqDrpmw0en7VeEcjDfvvTx8Ind_q8gD6-bzEY4Yc';

  static Future<void> initialize() async {
    await Supabase.initialize(
      url: supabaseUrl,
      anonKey: supabaseAnonKey,
    );
  }

  static SupabaseClient get client => Supabase.instance.client;
}
