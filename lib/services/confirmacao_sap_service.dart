import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/confirmacao_sap.dart';
import '../config/supabase_config.dart';

class ConfirmacaoSapService {
  final SupabaseClient _supabase = SupabaseConfig.client;

  PostgrestFilterBuilder<PostgrestList> _consulta({
    required String colunas,
    String? search,
    Map<String, dynamic>? filters,
  }) {
    var query = _supabase.from('confirmacao_sap').select(colunas);
    if (search != null && search.isNotEmpty) {
      query = query.or(
        'confirmacao.ilike.%$search%,'
        'ordem.ilike.%$search%,'
        'texto_breve.ilike.%$search%,'
        'criado_por.ilike.%$search%,'
        'tipo.ilike.%$search%,'
        'operacao.ilike.%$search%,'
        'centro_trabalho.ilike.%$search%',
      );
    }

    for (final entry
        in filters?.entries ?? const <MapEntry<String, dynamic>>[]) {
      final value = entry.value;
      if (value is Iterable && value.isNotEmpty) {
        query = query.inFilter(entry.key, value.toList());
      } else if (value is String && value.isNotEmpty) {
        query = query.eq(entry.key, value);
      }
    }
    return query;
  }

  PostgrestTransformBuilder<PostgrestList> _pagina({
    String? search,
    Map<String, dynamic>? filters,
    required int page,
    required int pageSize,
  }) {
    final from = page * pageSize;
    return _consulta(
      colunas: '*',
      search: search,
      filters: filters,
    ).order('confirmacao', ascending: false).range(from, from + pageSize - 1);
  }

  Future<({List<ConfirmacaoSap> itens, int total})> getPagina({
    String? search,
    Map<String, dynamic>? filters,
    int page = 0,
    int pageSize = 50,
  }) async {
    final response = await _pagina(
      search: search,
      filters: filters,
      page: page,
      pageSize: pageSize,
    ).count(CountOption.exact);
    return (
      itens: response.data.map(ConfirmacaoSap.fromMap).toList(),
      total: response.count,
    );
  }

  Future<List<ConfirmacaoSap>> list({
    String? search,
    Map<String, dynamic>? filters,
    int page = 0,
    int pageSize = 50,
  }) async {
    final response = await _pagina(
      search: search,
      filters: filters,
      page: page,
      pageSize: pageSize,
    );
    return response.map(ConfirmacaoSap.fromMap).toList();
  }

  Future<int> count({String? search, Map<String, dynamic>? filters}) async {
    final response = await _consulta(
      colunas: 'confirmacao',
      search: search,
      filters: filters,
    ).limit(1).count(CountOption.exact);
    return response.count;
  }

  /// Obter valores únicos para filtros
  Future<List<String>> getDistinctValues(String column) async {
    final response = await _supabase
        .from('confirmacao_sap')
        .select(column)
        .not(column, 'is', null);

    return response
        .map((item) => item[column]?.toString())
        .whereType<String>()
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }
}
