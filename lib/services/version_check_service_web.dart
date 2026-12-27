import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Verifica periodicamente se há nova versão da aplicação (version.txt ou fallback version.json no servidor).
/// Só ativo na web. Ao detectar nova versão, [hasNewVersion] fica true e o app
/// pode mostrar um banner com botão "Atualizar"; [reloadApp] recarrega a página.
class VersionCheckService {
  VersionCheckService._();
  static final VersionCheckService instance = VersionCheckService._();

  final ValueNotifier<bool> hasNewVersion = ValueNotifier<bool>(false);

  String? _currentVersion;
  bool _useVersionJsonFallback = false;
  static const _checkInterval = Duration(minutes: 3);

  void start() {
    _currentVersion = null;
    _checkVersion();
    Timer.periodic(_checkInterval, (_) => _checkVersion());
    html.document.addEventListener('visibilitychange', _onVisibilityChange);
  }

  void _onVisibilityChange(html.Event _) {
    if (html.document.visibilityState == 'visible') {
      _checkVersion();
    }
  }

  Future<String?> _fetchServerVersion() async {
    final ts = '${DateTime.now().millisecondsSinceEpoch}';

    if (!_useVersionJsonFallback) {
      final txtUrl = Uri.base.resolve('version.txt').replace(
        queryParameters: {'t': ts},
      );
      final txtResp = await http.get(txtUrl).timeout(
        const Duration(seconds: 10),
        onTimeout: () => http.Response('', 408),
      );

      if (txtResp.statusCode == 200) {
        final raw = txtResp.body.trim();
        final lower = raw.toLowerCase();
        if (raw.isNotEmpty &&
            !lower.startsWith('<!doctype') &&
            !lower.startsWith('<html')) {
          final firstLine = raw.split(RegExp(r'[\r\n]+')).first.trim();
          if (firstLine.isNotEmpty) return firstLine;
        }
      } else if (txtResp.statusCode == 404) {
        // Evita repetir requisições 404 em servidores onde apenas version.json do Flutter foi publicado
        _useVersionJsonFallback = true;
      } else {
        return null;
      }
    }

    final jsonUrl = Uri.base.resolve('version.json').replace(
      queryParameters: {'t': ts},
    );
    final jsonResp = await http.get(jsonUrl).timeout(
      const Duration(seconds: 10),
      onTimeout: () => http.Response('', 408),
    );
    if (jsonResp.statusCode != 200) return null;

    final rawJson = jsonResp.body.trim();
    if (rawJson.isEmpty || rawJson.startsWith('<')) return null;
    final decoded = jsonDecode(rawJson);
    if (decoded is Map) {
      final ver = decoded['version']?.toString().trim() ?? '';
      final build = decoded['build_number']?.toString().trim() ?? '';
      if (ver.isNotEmpty || build.isNotEmpty) {
        return build.isNotEmpty ? '$ver+$build' : ver;
      }
    }
    return null;
  }

  Future<void> _checkVersion() async {
    try {
      final serverVersion = await _fetchServerVersion();
      if (serverVersion == null || serverVersion.isEmpty) return;

      if (_currentVersion == null) {
        _currentVersion = serverVersion;
        if (kDebugMode) {
          final logVersion = serverVersion.length > 80
              ? '${serverVersion.substring(0, 80)}...'
              : serverVersion;
          print('📌 Versão atual da aplicação: $logVersion');
        }
        return;
      }

      if (_currentVersion != serverVersion) {
        _currentVersion = serverVersion;
        if (!kDebugMode) {
          hasNewVersion.value = true;
        }
        if (kDebugMode) {
          print('🆕 Nova versão disponível: $serverVersion');
        }
      }
    } catch (e) {
      if (kDebugMode) {
        print('⚠️ VersionCheckService: $e');
      }
    }
  }

  void reloadApp() {
    html.window.location.reload();
  }
}
