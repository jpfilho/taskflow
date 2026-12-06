import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../config/supabase_config.dart';

/// Gerencia o token assinado de sessão para o gateway autenticado de Apoios Operacionais.
/// Isolado por `usuarioId` e armazenado em `FlutterSecureStorage`.
/// Nunca utiliza `service_role` e não altera o fluxo global de login do TaskFlow.
class ApoiosAuthSessionService extends ChangeNotifier {
  static final ApoiosAuthSessionService _instance =
      ApoiosAuthSessionService._internal();
  factory ApoiosAuthSessionService() => _instance;
  ApoiosAuthSessionService._internal();

  static const String _storageKeyPrefix = 'apoios_gateway_token_';

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  String? _currentToken;
  String? _currentUserId;

  String? get currentToken => _currentToken;
  String? get currentUserId => _currentUserId;
  bool get hasValidToken =>
      _currentToken != null &&
      _currentToken!.isNotEmpty &&
      !_isJwtExpired(_currentToken!);

  Future<void> setToken({
    required String usuarioId,
    required String token,
  }) async {
    _currentUserId = usuarioId;
    _currentToken = token;
    final storageKey = '$_storageKeyPrefix$usuarioId';
    try {
      await _secureStorage.write(
        key: storageKey,
        value: token,
      );
    } catch (_) {
      // Ignorar falha de secure storage em ambientes Web HTTP ou testes sem plugin
    }
    if (kIsWeb) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(storageKey, token);
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<String?> restoreTokenForUser(String usuarioId) async {
    final storageKey = '$_storageKeyPrefix$usuarioId';
    String? saved;
    try {
      saved = await _secureStorage.read(key: storageKey);
    } catch (_) {
      saved = null;
    }
    if ((saved == null || saved.isEmpty) && kIsWeb) {
      try {
        final prefs = await SharedPreferences.getInstance();
        saved = prefs.getString(storageKey);
      } catch (_) {
        saved = null;
      }
    }
    if (saved != null && saved.isNotEmpty && !_isJwtExpired(saved)) {
      _currentUserId = usuarioId;
      _currentToken = saved;
      notifyListeners();
      if (_isTokenExpiringSoon(saved)) {
        // Renova silenciosamente em segundo plano antes de expirar
        refreshToken();
      }
      return saved;
    }
    if (_currentUserId == usuarioId && _currentToken != null) {
      _currentToken = null;
      notifyListeners();
    }
    return null;
  }

  Future<bool> refreshToken({http.Client? httpClient}) async {
    final tokenAtual = _currentToken;
    if (tokenAtual == null || tokenAtual.isEmpty || _isJwtExpired(tokenAtual)) {
      return false;
    }
    final client = httpClient ?? http.Client();
    try {
      final url = Uri.parse('${SupabaseConfig.apiBaseUrl}/auth/apoios-refresh');
      final response = await client
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $tokenAtual',
            },
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return false;
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (data['ok'] != true) return false;
      final novoToken = data['token']?.toString();
      final userId =
          (data['usuario'] as Map?)?['id']?.toString() ?? _currentUserId;
      if (novoToken == null ||
          novoToken.isEmpty ||
          userId == null ||
          userId.isEmpty) {
        return false;
      }
      await setToken(usuarioId: userId, token: novoToken);
      return true;
    } catch (_) {
      return false;
    } finally {
      if (httpClient == null) client.close();
    }
  }

  Future<bool> authenticateWithPassword({
    required String email,
    required String password,
    http.Client? httpClient,
  }) async {
    final client = httpClient ?? http.Client();
    try {
      final url = Uri.parse('${SupabaseConfig.apiBaseUrl}/auth/apoios-login');
      final response = await client
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email.trim().toLowerCase(),
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        if (data['ok'] == true) {
          final token = data['token']?.toString();
          final userId = (data['usuario'] as Map?)?['id']?.toString();
          if (token != null &&
              token.isNotEmpty &&
              userId != null &&
              userId.isNotEmpty) {
            await setToken(usuarioId: userId, token: token);
            return true;
          }
        }
      }

      // Fallback para usuários autenticados via Active Directory
      final adUrl = Uri.parse('${SupabaseConfig.apiBaseUrl}/auth/ad-login');
      final adResponse = await client
          .post(
            adUrl,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'username': email.trim(),
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 10));
      if (adResponse.statusCode != 200) return false;
      final adData = jsonDecode(adResponse.body) as Map<String, dynamic>;
      if (adData['ok'] != true) return false;
      final adToken = adData['apoiosToken']?.toString();
      final adUserId = (adData['usuario'] as Map?)?['id']?.toString();
      if (adToken == null ||
          adToken.isEmpty ||
          adUserId == null ||
          adUserId.isEmpty) {
        return false;
      }
      await setToken(usuarioId: adUserId, token: adToken);
      return true;
    } catch (_) {
      return false;
    } finally {
      if (httpClient == null) client.close();
    }
  }

  Future<bool> exchangeSupabaseSession({http.Client? httpClient}) async {
    try {
      final session = Supabase.instance.client.auth.currentSession;
      if (session == null || session.accessToken.isEmpty) return false;
      final client = httpClient ?? http.Client();
      try {
        final url =
            Uri.parse('${SupabaseConfig.apiBaseUrl}/auth/apoios-exchange');
        final response = await client
            .post(
              url,
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer ${session.accessToken}',
              },
            )
            .timeout(const Duration(seconds: 8));

        if (response.statusCode != 200) return false;
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        if (data['ok'] != true) return false;
        final token = data['token']?.toString();
        final userId = (data['usuario'] as Map?)?['id']?.toString();
        if (token == null ||
            token.isEmpty ||
            userId == null ||
            userId.isEmpty) {
          return false;
        }
        await setToken(usuarioId: userId, token: token);
        return true;
      } finally {
        if (httpClient == null) client.close();
      }
    } catch (_) {
      return false;
    }
  }

  Future<void> clearSession({
    String? usuarioId,
    http.Client? httpClient,
  }) async {
    final tokenToRevoke = _currentToken;
    final targetUser = usuarioId ?? _currentUserId;
    _currentToken = null;
    _currentUserId = null;

    if (tokenToRevoke != null && tokenToRevoke.isNotEmpty) {
      final client = httpClient ?? http.Client();
      try {
        final url = Uri.parse('${SupabaseConfig.apiBaseUrl}/auth/apoios-logout');
        await client
            .post(
              url,
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $tokenToRevoke',
              },
            )
            .timeout(const Duration(seconds: 4));
      } catch (_) {
        // Sem bloqueio offline ao fazer logout local
      } finally {
        if (httpClient == null) client.close();
      }
    }

    if (targetUser != null && targetUser.isNotEmpty) {
      final storageKey = '$_storageKeyPrefix$targetUser';
      try {
        await _secureStorage.delete(key: storageKey);
      } catch (_) {}
      if (kIsWeb) {
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.remove(storageKey);
        } catch (_) {}
      }
    }
    notifyListeners();
  }

  static bool _isJwtExpired(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return true;
      final normalized = base64Url.normalize(parts[1]);
      final payload =
          jsonDecode(utf8.decode(base64Url.decode(normalized))) as Map;
      final exp = (payload['exp'] as num?)?.toInt();
      if (exp == null) return true;
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      return exp <= now + 30;
    } catch (_) {
      return true;
    }
  }

  static bool _isTokenExpiringSoon(
    String token, {
    int thresholdSeconds = 7 * 24 * 60 * 60,
  }) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return true;
      final normalized = base64Url.normalize(parts[1]);
      final payload =
          jsonDecode(utf8.decode(base64Url.decode(normalized))) as Map;
      final exp = (payload['exp'] as num?)?.toInt();
      if (exp == null) return true;
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      return exp <= now + thresholdSeconds;
    } catch (_) {
      return true;
    }
  }
}

