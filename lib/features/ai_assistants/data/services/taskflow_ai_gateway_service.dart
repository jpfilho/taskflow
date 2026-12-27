import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../../config/supabase_config.dart';
import '../../../../services/auth_service_simples.dart';
import '../../domain/models/llm_model_config.dart';
import '../../domain/services/llm_provider.dart';
import 'sse_fetch_client_stub.dart'
    if (dart.library.js_interop) 'sse_fetch_client_web.dart' as sse_client;

class AiToolInfo {
  final String name;
  final String title;

  const AiToolInfo({required this.name, required this.title});

  factory AiToolInfo.fromJson(Map<String, dynamic> json) {
    return AiToolInfo(
      name: json['name']?.toString() ?? '',
      title: json['title']?.toString() ?? json['name']?.toString() ?? '',
    );
  }
}

class AiUserScopeSummary {
  final bool isRoot;
  final bool perfilConfigurado;
  final List<String> regionais;
  final List<String> divisoes;
  final List<String> segmentos;
  final int centrosTrabalhoPermitidos;

  const AiUserScopeSummary({
    required this.isRoot,
    required this.perfilConfigurado,
    required this.regionais,
    required this.divisoes,
    required this.segmentos,
    required this.centrosTrabalhoPermitidos,
  });

  factory AiUserScopeSummary.fromJson(Map<String, dynamic> json) {
    return AiUserScopeSummary(
      isRoot: json['is_root'] as bool? ?? false,
      perfilConfigurado: json['perfil_configurado'] as bool? ?? false,
      regionais: (json['regionais'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      divisoes: (json['divisoes'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      segmentos: (json['segmentos'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      centrosTrabalhoPermitidos:
          (json['centros_trabalho_permitidos'] as num?)?.toInt() ?? 0,
    );
  }

  String get displayLabel {
    if (isRoot) return 'Acesso Global (Root)';
    if (!perfilConfigurado) return 'Sem perfil organizacional vinculado';
    final parts = <String>[];
    if (regionais.isNotEmpty) parts.add('Regional: ${regionais.join(", ")}');
    if (divisoes.isNotEmpty) parts.add('Divisão: ${divisoes.join(", ")}');
    if (segmentos.isNotEmpty) parts.add('Segmento: ${segmentos.join(", ")}');
    if (centrosTrabalhoPermitidos > 0) {
      parts.add('$centrosTrabalhoPermitidos CTs');
    }
    return parts.join(' · ');
  }
}

class AiUserMemoryFact {
  final String id;
  final String text;
  final String category;
  final String updatedAt;

  const AiUserMemoryFact({
    required this.id,
    required this.text,
    required this.category,
    required this.updatedAt,
  });

  factory AiUserMemoryFact.fromJson(Map<String, dynamic> json) {
    return AiUserMemoryFact(
      id: json['id']?.toString() ?? '',
      text: json['text']?.toString() ?? '',
      category: json['category']?.toString() ?? 'preferencia',
      updatedAt: json['updatedAt']?.toString() ?? '',
    );
  }
}

class AiSavedMessage {
  final String role;
  final String content;
  final List<String> toolsUsed;

  const AiSavedMessage({
    required this.role,
    required this.content,
    this.toolsUsed = const [],
  });

  factory AiSavedMessage.fromJson(Map<String, dynamic> json) {
    return AiSavedMessage(
      role: json['role']?.toString() ?? 'assistant',
      content: json['content']?.toString() ?? '',
      toolsUsed: (json['toolsUsed'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class AiUserMemorySnapshot {
  final List<AiUserMemoryFact> facts;
  final List<AiSavedMessage> conversation;

  const AiUserMemorySnapshot({
    this.facts = const [],
    this.conversation = const [],
  });
}

class AiGatewayStatus {
  final bool online;
  final String environment;
  final String dataMode;
  final String provider;
  final String providerLabel;
  final bool configured;
  final String maskedKey;
  final String defaultModel;
  final bool allowDevConfig;
  final AiUserScopeSummary? userScope;
  final int memoryFactsCount;
  final List<AiToolInfo> toolsAvailable;
  final List<LlmModelConfig> models;
  final String? errorMessage;

  const AiGatewayStatus({
    required this.online,
    required this.environment,
    required this.dataMode,
    required this.provider,
    required this.providerLabel,
    required this.configured,
    required this.maskedKey,
    required this.defaultModel,
    required this.allowDevConfig,
    required this.toolsAvailable,
    required this.models,
    this.userScope,
    this.memoryFactsCount = 0,
    this.errorMessage,
  });

  factory AiGatewayStatus.fromJson(Map<String, dynamic> json) {
    final rawTools = json['toolsAvailable'] as List<dynamic>? ?? const [];
    final rawModels = json['models'] as List<dynamic>? ?? const [];
    final parsedModels = rawModels
        .whereType<Map<String, dynamic>>()
        .map(LlmModelConfig.fromJson)
        .toList();
    final rawScope = json['userScope'];

    return AiGatewayStatus(
      online: true,
      environment: json['environment']?.toString() ?? 'dev',
      dataMode: json['dataMode']?.toString() ?? 'supabase_readonly',
      provider: json['provider']?.toString() ?? 'gemini',
      providerLabel: json['providerLabel']?.toString() ?? 'Gateway IA TaskFlow',
      configured: json['configured'] as bool? ?? false,
      maskedKey: json['maskedKey']?.toString() ?? '',
      defaultModel: json['defaultModel']?.toString() ?? 'gemini-3-flash-preview',
      allowDevConfig: json['allowDevConfig'] as bool? ?? false,
      userScope: rawScope is Map<String, dynamic>
          ? AiUserScopeSummary.fromJson(rawScope)
          : null,
      memoryFactsCount: (json['memoryFactsCount'] as num?)?.toInt() ?? 0,
      toolsAvailable: rawTools
          .whereType<Map<String, dynamic>>()
          .map(AiToolInfo.fromJson)
          .toList(),
      models: parsedModels.isNotEmpty ? parsedModels : defaultGatewayModels,
    );
  }

  factory AiGatewayStatus.offline(String message) {
    return AiGatewayStatus(
      online: false,
      environment: 'dev',
      dataMode: 'offline',
      provider: 'offline',
      providerLabel: 'Gateway IA Offline',
      configured: false,
      maskedKey: '',
      defaultModel: 'gemini-3-flash-preview',
      allowDevConfig: false,
      toolsAvailable: const [],
      models: defaultGatewayModels,
      errorMessage: message,
    );
  }
}

class AiStreamEvent {
  final String? deltaText;
  final String? statusText;
  final String? errorText;
  final String? provider;
  final String? model;
  final List<String> toolsUsed;

  const AiStreamEvent({
    this.deltaText,
    this.statusText,
    this.errorText,
    this.provider,
    this.model,
    this.toolsUsed = const [],
  });
}

class TaskflowAiGatewayService implements LlmProvider {
  static const String _definedGatewayUrl =
      String.fromEnvironment('AI_GATEWAY_URL', defaultValue: '');
  static const String _env =
      String.fromEnvironment('ENVIRONMENT', defaultValue: '');

  final http.Client? _injectedClient;
  final String? _baseUrlOverride;
  final String? Function()? _userIdProvider;

  TaskflowAiGatewayService({
    http.Client? httpClient,
    String? baseUrlOverride,
    String? Function()? userIdProvider,
  })  : _injectedClient = httpClient,
        _baseUrlOverride = baseUrlOverride,
        _userIdProvider = userIdProvider;

  String get gatewayBaseUrl {
    final overrideUrl = _baseUrlOverride;
    if (overrideUrl != null && overrideUrl.trim().isNotEmpty) {
      return overrideUrl.trim().replaceAll(RegExp(r'/+$'), '');
    }
    if (_definedGatewayUrl.trim().isNotEmpty) {
      return _definedGatewayUrl.trim().replaceAll(RegExp(r'/+$'), '');
    }
    if (SupabaseConfig.isUsingAuthorizedProxy) {
      return '${SupabaseConfig.apiBaseUrl}/api/ai';
    }
    if (_env == 'production' || _env == 'prod') {
      return '${SupabaseConfig.apiBaseUrl}/api/ai';
    }
    if (kIsWeb) {
      final host = Uri.base.host.trim();
      if (host.contains('10.140.50.12')) {
        return '${SupabaseConfig.apiBaseUrl}/api/ai';
      }
      final targetHost = host.isNotEmpty ? host : '127.0.0.1';
      return 'http://$targetHost:3005/api/ai';
    }
    if (kReleaseMode && _env != 'dev') {
      return '${SupabaseConfig.apiBaseUrl}/api/ai';
    }
    return 'http://127.0.0.1:3005/api/ai';
  }

  String? get currentUserId {
    if (_userIdProvider != null) {
      return _userIdProvider();
    }
    try {
      return AuthServiceSimples().currentUser?.id;
    } catch (_) {
      return null;
    }
  }

  String get fallbackLocalScopeLabel {
    try {
      final user = AuthServiceSimples().currentUser;
      if (user == null) return 'Usuário não identificado';
      if (user.isRoot) return 'Acesso Global (Root)';
      final parts = <String>[];
      if (user.regionais.isNotEmpty) {
        parts.add('Regional: ${user.regionais.join(", ")}');
      }
      if (user.divisoes.isNotEmpty) {
        parts.add('Divisão: ${user.divisoes.join(", ")}');
      }
      if (user.segmentos.isNotEmpty) {
        parts.add('Segmento: ${user.segmentos.join(", ")}');
      }
      return parts.isNotEmpty ? parts.join(' · ') : 'Escopo do perfil ativo';
    } catch (_) {
      return 'Escopo do perfil ativo';
    }
  }

  String? _tryGetSupabaseAccessToken() {
    try {
      return SupabaseConfig.client.auth.currentSession?.accessToken;
    } catch (_) {
      return null;
    }
  }

  Map<String, String> _buildHeaders({bool sse = false}) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': sse ? 'text/event-stream' : 'application/json',
    };
    final token = _tryGetSupabaseAccessToken();
    if (token != null && token.trim().isNotEmpty) {
      headers['X-Supabase-Token'] = token.trim();
    }
    final uid = currentUserId;
    if (uid != null && uid.trim().isNotEmpty) {
      headers['X-Taskflow-User-Id'] = uid.trim();
    }
    return headers;
  }

  Future<AiGatewayStatus> getStatus() async {
    final client = _injectedClient ?? http.Client();
    final shouldClose = _injectedClient == null;
    try {
      final response = await client
          .get(
            Uri.parse('$gatewayBaseUrl/status'),
            headers: _buildHeaders(),
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final decoded =
            jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
        return AiGatewayStatus.fromJson(decoded);
      }
      return AiGatewayStatus.offline(
        'Gateway IA respondeu HTTP ${response.statusCode}.',
      );
    } catch (e) {
      return AiGatewayStatus.offline(
        'Servidor AI Gateway não acessível em $gatewayBaseUrl.',
      );
    } finally {
      if (shouldClose) client.close();
    }
  }

  Future<AiUserMemorySnapshot> getUserMemory({String? assistantId}) async {
    final client = _injectedClient ?? http.Client();
    final shouldClose = _injectedClient == null;
    try {
      final q = (assistantId != null && assistantId.trim().isNotEmpty)
          ? '?assistantId=${Uri.encodeQueryComponent(assistantId.trim())}'
          : '';
      final response = await client
          .get(
            Uri.parse('$gatewayBaseUrl/memory$q'),
            headers: _buildHeaders(),
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode != 200) {
        return const AiUserMemorySnapshot();
      }
      final decoded =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final rawFacts = decoded['facts'] as List<dynamic>? ?? const [];
      final rawConv = decoded['conversation'] as List<dynamic>? ?? const [];

      return AiUserMemorySnapshot(
        facts: rawFacts
            .whereType<Map<String, dynamic>>()
            .map(AiUserMemoryFact.fromJson)
            .toList(),
        conversation: rawConv
            .whereType<Map<String, dynamic>>()
            .map(AiSavedMessage.fromJson)
            .toList(),
      );
    } catch (_) {
      return const AiUserMemorySnapshot();
    } finally {
      if (shouldClose) client.close();
    }
  }

  Future<List<AiUserMemoryFact>> addUserMemoryFact(
    String text, {
    String category = 'preferencia',
  }) async {
    final client = _injectedClient ?? http.Client();
    final shouldClose = _injectedClient == null;
    try {
      final response = await client
          .post(
            Uri.parse('$gatewayBaseUrl/memory/facts'),
            headers: _buildHeaders(),
            body: jsonEncode({'text': text.trim(), 'category': category}),
          )
          .timeout(const Duration(seconds: 8));
      final decoded =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      if (response.statusCode != 200) {
        throw Exception(
          decoded['message']?.toString() ?? 'Falha ao salvar memória.',
        );
      }
      final rawFacts = decoded['facts'] as List<dynamic>? ?? const [];
      return rawFacts
          .whereType<Map<String, dynamic>>()
          .map(AiUserMemoryFact.fromJson)
          .toList();
    } finally {
      if (shouldClose) client.close();
    }
  }

  Future<List<AiUserMemoryFact>> deleteUserMemoryFact({String? factId}) async {
    final client = _injectedClient ?? http.Client();
    final shouldClose = _injectedClient == null;
    try {
      final q = (factId != null && factId.trim().isNotEmpty)
          ? '?factId=${Uri.encodeQueryComponent(factId.trim())}'
          : '';
      final response = await client
          .delete(
            Uri.parse('$gatewayBaseUrl/memory/facts$q'),
            headers: _buildHeaders(),
          )
          .timeout(const Duration(seconds: 8));
      final decoded =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final rawFacts = decoded['facts'] as List<dynamic>? ?? const [];
      return rawFacts
          .whereType<Map<String, dynamic>>()
          .map(AiUserMemoryFact.fromJson)
          .toList();
    } finally {
      if (shouldClose) client.close();
    }
  }

  Future<void> clearAssistantConversation(String assistantId) async {
    final client = _injectedClient ?? http.Client();
    final shouldClose = _injectedClient == null;
    try {
      await client
          .delete(
            Uri.parse(
              '$gatewayBaseUrl/memory/conversations/${Uri.encodeComponent(assistantId)}',
            ),
            headers: _buildHeaders(),
          )
          .timeout(const Duration(seconds: 8));
    } catch (_) {
      // ignora falha silenciosa ao limpar
    } finally {
      if (shouldClose) client.close();
    }
  }

  Future<AiGatewayStatus> updateDevConfig({
    required String provider,
    String? apiKey,
    String? baseUrl,
    String? defaultModel,
    String? copilotTokenEndpoint,
  }) async {
    final client = _injectedClient ?? http.Client();
    final shouldClose = _injectedClient == null;
    try {
      final payload = <String, dynamic>{
        'provider': provider,
        if (apiKey != null && apiKey.trim().isNotEmpty) 'apiKey': apiKey.trim(),
        if (baseUrl != null && baseUrl.trim().isNotEmpty)
          'baseUrl': baseUrl.trim(),
        if (defaultModel != null && defaultModel.trim().isNotEmpty)
          'defaultModel': defaultModel.trim(),
        if (copilotTokenEndpoint != null &&
            copilotTokenEndpoint.trim().isNotEmpty)
          'copilotTokenEndpoint': copilotTokenEndpoint.trim(),
      };

      final response = await client
          .post(
            Uri.parse('$gatewayBaseUrl/dev-config'),
            headers: _buildHeaders(),
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 12));

      final bodyText = utf8.decode(response.bodyBytes);
      final decoded = jsonDecode(bodyText) as Map<String, dynamic>;
      if (response.statusCode != 200) {
        throw Exception(
          decoded['message']?.toString() ??
              'Falha ao salvar configuração DEV (HTTP ${response.statusCode}).',
        );
      }
      return await getStatus();
    } finally {
      if (shouldClose) client.close();
    }
  }

  @override
  Future<String> generateResponse({
    required String systemPrompt,
    required String userPrompt,
    required String modelName,
    double temperature = 0.3,
    int maxTokens = 4096,
    List<Map<String, String>>? history,
    bool useTools = true,
    String? assistantId,
  }) async {
    final client = _injectedClient ?? http.Client();
    final shouldClose = _injectedClient == null;
    try {
      final payload = <String, dynamic>{
        if (assistantId != null && assistantId.isNotEmpty)
          'assistantId': assistantId,
        'systemPrompt': systemPrompt,
        'userPrompt': userPrompt,
        'modelName': modelName,
        'temperature': temperature,
        'maxTokens': maxTokens,
        'stream': false,
        'useTools': useTools,
        if (history != null && history.isNotEmpty) 'history': history,
      };

      final response = await client
          .post(
            Uri.parse('$gatewayBaseUrl/chat'),
            headers: _buildHeaders(),
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 180));

      final decoded =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      if (response.statusCode == 200) {
        return decoded['content']?.toString() ?? '';
      }
      throw Exception(
        decoded['message']?.toString() ??
            'Erro no Gateway de IA (HTTP ${response.statusCode}).',
      );
    } finally {
      if (shouldClose) client.close();
    }
  }

  @override
  Stream<String> generateResponseStream({
    required String systemPrompt,
    required String userPrompt,
    required String modelName,
    double temperature = 0.3,
    int maxTokens = 4096,
    List<Map<String, String>>? history,
  }) async* {
    await for (final event in generateEventsStream(
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
      modelName: modelName,
      temperature: temperature,
      maxTokens: maxTokens,
      history: history,
    )) {
      if (event.errorText != null && event.errorText!.isNotEmpty) {
        throw Exception(event.errorText);
      }
      final chunk = event.deltaText;
      if (chunk != null && chunk.isNotEmpty) {
        yield chunk;
      }
    }
  }

  Stream<AiStreamEvent> generateEventsStream({
    required String systemPrompt,
    required String userPrompt,
    required String modelName,
    double temperature = 0.3,
    int maxTokens = 4096,
    List<Map<String, String>>? history,
    bool useTools = true,
    String? assistantId,
  }) async* {
    final jsonBody = jsonEncode(<String, dynamic>{
      if (assistantId != null && assistantId.isNotEmpty)
        'assistantId': assistantId,
      'systemPrompt': systemPrompt,
      'userPrompt': userPrompt,
      'modelName': modelName,
      'temperature': temperature,
      'maxTokens': maxTokens,
      'stream': true,
      'useTools': useTools,
      if (history != null && history.isNotEmpty) 'history': history,
    });

    final lineStream = sse_client.postSseLineStream(
      url: Uri.parse('$gatewayBaseUrl/chat'),
      headers: _buildHeaders(sse: true),
      jsonBody: jsonBody,
      injectedClient: _injectedClient,
    );

    await for (final line in lineStream) {
      final trimmed = line.trim();
      if (!trimmed.startsWith('data:')) continue;
      final dataStr = trimmed.substring(5).trim();
      if (dataStr.isEmpty) continue;
      if (dataStr == '[DONE]') break;

      try {
        final jsonMap = jsonDecode(dataStr) as Map<String, dynamic>;
        if (jsonMap['error'] != null) {
          yield AiStreamEvent(errorText: jsonMap['error'].toString());
          continue;
        }
        if (jsonMap['status'] != null) {
          yield AiStreamEvent(statusText: jsonMap['status'].toString());
        }
        if (jsonMap['meta'] is Map<String, dynamic>) {
          final meta = jsonMap['meta'] as Map<String, dynamic>;
          final tools = (meta['toolsUsed'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList();
          yield AiStreamEvent(
            provider: meta['provider']?.toString(),
            model: meta['model']?.toString(),
            toolsUsed: tools,
          );
        }
        final delta = jsonMap['delta']?.toString();
        if (delta != null && delta.isNotEmpty) {
          yield AiStreamEvent(deltaText: delta);
        }
      } catch (_) {
        // Ignora chunk parcial malformado
      }
    }
  }
}
