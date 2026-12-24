/// Usa pesquisa literal. Os caracteres especiais são tratados localmente para
/// que a busca nunca seja interpretada como parte da sintaxe do PostgREST.
String? sapOrSearch(String term, String numberColumn) {
  if (term.isEmpty || RegExp(r'[^\p{L}\p{N} \-]', unicode: true).hasMatch(term)) {
    return null;
  }
  return '$numberColumn.ilike.%$term%,texto_breve.ilike.%$term%';
}

Future<List<T>> collectSapSearch<T>({
  required String term,
  required Future<List<T>> Function(int offset, int limit) fetch,
  required String Function(T) id,
  required String Function(T) number,
  required String? Function(T) description,
}) async {
  const pageSize = 500;
  final needle = term.toLowerCase();
  final seen = <String>{};
  final matches = <T>[];
  var offset = 0;
  while (true) {
    final page = await fetch(offset, pageSize);
    if (page.isEmpty) return matches;
    final countBefore = seen.length;
    for (final row in page) {
      if (seen.add(id(row)) &&
          (number(row).toLowerCase().contains(needle) ||
              (description(row) ?? '').toLowerCase().contains(needle))) {
        matches.add(row);
      }
    }
    if (countBefore == seen.length) {
      throw StateError('A consulta SAP repetiu a página de resultados.');
    }
    offset += page.length;
  }
}
