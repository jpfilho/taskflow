import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';

/// Tabelas alimentadas pelo robô Python SAP e seus respectivos códigos em `robo_logs`.
enum SapRoboTabela {
  notasSap(
    tabela: 'notas_sap',
    codigoRelatorio: 'RIQMEL20_APC',
    rotulo: 'Notas SAP',
  ),
  ordens(
    tabela: 'ordens',
    codigoRelatorio: 'RIAUFK20',
    rotulo: 'Ordens SAP',
  ),
  sis(
    tabela: 'sis',
    codigoRelatorio: 'RIWCWA02_APC',
    rotulo: 'SIs',
  ),
  ats(
    tabela: 'ats',
    codigoRelatorio: 'RIWCWW02',
    rotulo: 'ATs',
  ),
  horasSap(
    tabela: 'horas_sap',
    codigoRelatorio: 'RIAFRU20',
    rotulo: 'Horas SAP',
  ),
  confirmacoes(
    tabela: 'confirmacao_sap',
    codigoRelatorio: 'ORDER',
    rotulo: 'Confirmações SAP',
  );

  final String tabela;
  final String codigoRelatorio;
  final String rotulo;

  const SapRoboTabela({
    required this.tabela,
    required this.codigoRelatorio,
    required this.rotulo,
  });
}

@immutable
class SapRoboUltimaAtualizacao {
  final SapRoboTabela tabela;
  final DateTime? atualizadoEm;
  final bool confirmadoUpsertSupabase;
  final String? ultimoStatusCiclo;
  final DateTime? ultimoStatusEm;
  final String? ultimaMensagem;
  final bool consultaDisponivel;

  const SapRoboUltimaAtualizacao({
    required this.tabela,
    this.atualizadoEm,
    this.confirmadoUpsertSupabase = false,
    this.ultimoStatusCiclo,
    this.ultimoStatusEm,
    this.ultimaMensagem,
    this.consultaDisponivel = true,
  });

  bool get ultimoCicloComErro {
    if (ultimoStatusCiclo?.toUpperCase() != 'ERRO') return false;
    if (atualizadoEm == null) return true;
    return ultimoStatusEm != null && ultimoStatusEm!.isAfter(atualizadoEm!);
  }
}

typedef SapRoboLogsQueryFn = Future<List<Map<String, dynamic>>> Function({
  required String relatorio,
  String? status,
  String? mensagemIlike,
  List<String>? statuses,
  required int limit,
});

/// Consulta a última atualização confirmada pelo robô Python em `public.robo_logs`,
/// mantendo horário independente para cada tabela SAP/Horas/Confirmações.
class SapRoboSyncService {
  static const String _mensagemUpsertSucesso = 'Supabase atualizado com sucesso';
  static const String _prefixoSemDados = 'Sem dados para exportar';

  static final Map<SapRoboTabela, ({SapRoboUltimaAtualizacao info, DateTime cachedAt})>
      _sharedCache = {};

  final SupabaseClient? _clientOverride;
  final SapRoboLogsQueryFn? _queryOverride;
  final Duration cacheTtl;
  final Map<SapRoboTabela, ({SapRoboUltimaAtualizacao info, DateTime cachedAt})>
      _instanceCache = {};

  SapRoboSyncService({
    SupabaseClient? client,
    SapRoboLogsQueryFn? queryLogs,
    this.cacheTtl = const Duration(seconds: 60),
  })  : _clientOverride = client,
        _queryOverride = queryLogs;

  bool get _usaCacheCompartilhado =>
      _clientOverride == null && _queryOverride == null;

  Map<SapRoboTabela, ({SapRoboUltimaAtualizacao info, DateTime cachedAt})>
      get _cache => _usaCacheCompartilhado ? _sharedCache : _instanceCache;

  void invalidarCache([SapRoboTabela? tabela]) {
    if (tabela == null) {
      _cache.clear();
    } else {
      _cache.remove(tabela);
    }
  }

  @visibleForTesting
  static void limparCacheParaTestes() {
    _sharedCache.clear();
  }

  Future<SapRoboUltimaAtualizacao> obterUltimaAtualizacao(
    SapRoboTabela tabela, {
    bool forceRefresh = false,
  }) async {
    final agora = DateTime.now();
    if (!forceRefresh) {
      final cached = _cache[tabela];
      if (cached != null && agora.difference(cached.cachedAt) < cacheTtl) {
        return cached.info;
      }
    }

    try {
      final rowsEtapa = await _executarQuery(
        relatorio: tabela.codigoRelatorio,
        status: 'ETAPA',
        mensagemIlike: '%$_mensagemUpsertSucesso%',
        limit: 1,
      );
      final rowsCiclo = await _executarQuery(
        relatorio: tabela.codigoRelatorio,
        statuses: const ['CONCLUIDO', 'ERRO', 'INICIADO'],
        limit: 5,
      );

      DateTime? atualizadoEm;
      var confirmadoUpsert = false;

      if (rowsEtapa.isNotEmpty) {
        final dt = _parseCreatedAt(rowsEtapa.first['created_at']);
        if (dt != null) {
          atualizadoEm = dt;
          confirmadoUpsert = true;
        }
      }

      if (atualizadoEm == null && rowsCiclo.isNotEmpty) {
        final concluidos = rowsCiclo
            .where((r) => r['status']?.toString().toUpperCase() == 'CONCLUIDO')
            .toList();
        if (concluidos.isNotEmpty) {
          Map<String, dynamic>? candidato = concluidos.cast<Map<String, dynamic>?>().firstWhere(
                (r) {
                  final msg = r?['mensagem']?.toString().trim() ?? '';
                  return !msg.startsWith(_prefixoSemDados);
                },
                orElse: () => null,
              );
          candidato ??= concluidos.first;
          atualizadoEm = _parseCreatedAt(candidato['created_at']);
        }
      }

      String? ultimoStatusCiclo;
      DateTime? ultimoStatusEm;
      String? ultimaMensagem;
      if (rowsCiclo.isNotEmpty) {
        final latest = rowsCiclo.first;
        ultimoStatusCiclo = latest['status']?.toString();
        ultimoStatusEm = _parseCreatedAt(latest['created_at']);
        final rawMsg = latest['mensagem']?.toString().trim();
        ultimaMensagem = (rawMsg == null || rawMsg.isEmpty) ? null : rawMsg;
      }

      final info = SapRoboUltimaAtualizacao(
        tabela: tabela,
        atualizadoEm: atualizadoEm,
        confirmadoUpsertSupabase: confirmadoUpsert,
        ultimoStatusCiclo: ultimoStatusCiclo,
        ultimoStatusEm: ultimoStatusEm,
        ultimaMensagem: ultimaMensagem,
        consultaDisponivel: true,
      );
      _cache[tabela] = (info: info, cachedAt: DateTime.now());
      return info;
    } catch (_) {
      // Nunca envenena cache nem propaga falha para não quebrar a tela sem backend.
      return SapRoboUltimaAtualizacao(
        tabela: tabela,
        consultaDisponivel: false,
      );
    }
  }

  Future<List<Map<String, dynamic>>> _executarQuery({
    required String relatorio,
    String? status,
    String? mensagemIlike,
    List<String>? statuses,
    required int limit,
  }) async {
    final override = _queryOverride;
    if (override != null) {
      return override(
        relatorio: relatorio,
        status: status,
        mensagemIlike: mensagemIlike,
        statuses: statuses,
        limit: limit,
      );
    }

    final client = _clientOverride ?? SupabaseConfig.client;
    var query = client
        .from('robo_logs')
        .select('created_at, status, mensagem')
        .eq('relatorio', relatorio);

    if (status != null) {
      query = query.eq('status', status);
    }
    if (statuses != null && statuses.isNotEmpty) {
      query = query.inFilter('status', statuses);
    }
    if (mensagemIlike != null) {
      query = query.ilike('mensagem', mensagemIlike);
    }

    final response =
        await query.order('created_at', ascending: false).limit(limit);
    return (response as List)
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  DateTime? _parseCreatedAt(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw.toLocal();
    final parsed = DateTime.tryParse(raw.toString().trim());
    return parsed?.toLocal();
  }
}
