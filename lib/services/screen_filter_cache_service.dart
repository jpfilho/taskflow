import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_service_simples.dart';

/// Serviço centralizado para persistência local (SharedPreferences) dos filtros
/// selecionados em telas como Notas SAP, Ordens, ATs e SIs.
///
/// Os dados são isolados por usuário autenticado (`currentUser?.id`) para que
/// cada usuário mantenha suas próprias preferências ao navegar entre páginas
/// ou reabrir o navegador.
class ScreenFilterCacheService {
  ScreenFilterCacheService._internal();

  static final ScreenFilterCacheService instance =
      ScreenFilterCacheService._internal();

  static const String _keyPrefix = 'taskflow_screen_filters';

  String get _userScope {
    final userId = AuthServiceSimples().currentUser?.id;
    if (userId == null || userId.trim().isEmpty) {
      return 'default';
    }
    return userId.trim();
  }

  String _storageKey(String screenKey) =>
      '${_keyPrefix}_${_userScope}_$screenKey';

  Future<Map<String, dynamic>?> loadFilters(String screenKey) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey(screenKey));
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
      return null;
    } catch (e) {
      debugPrint('⚠️ Erro ao carregar filtros ($screenKey): $e');
      return null;
    }
  }

  Future<void> saveFilters(
    String screenKey,
    Map<String, dynamic> filters,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey(screenKey), jsonEncode(filters));
    } catch (e) {
      debugPrint('⚠️ Erro ao salvar filtros ($screenKey): $e');
    }
  }

  Future<void> clearFilters(String screenKey) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey(screenKey));
    } catch (e) {
      debugPrint('⚠️ Erro ao limpar filtros ($screenKey): $e');
    }
  }

  static Set<String> readStringSet(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is List) {
      return value.whereType<String>().toSet();
    }
    return <String>{};
  }

  static String? readNullableString(Map<String, dynamic> map, String key) {
    final value = map[key];
    return value is String ? value : null;
  }

  static bool readBool(
    Map<String, dynamic> map,
    String key, {
    bool defaultValue = false,
  }) {
    final value = map[key];
    return value is bool ? value : defaultValue;
  }

  static int? readNullableInt(Map<String, dynamic> map, String key) {
    final value = map[key];
    return value is int ? value : null;
  }

  static DateTime? readNullableDateTime(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value);
    }
    return null;
  }
}

