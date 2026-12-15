import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/confirmacao.dart';
import 'package:task2026/models/confirmacao_sap.dart';
import 'package:task2026/services/confirmacao_sap_service.dart';
import 'package:task2026/services/confirmacao_service.dart';
import 'package:task2026/widgets/confirmacao_form_dialog.dart';
import 'package:task2026/widgets/confirmacao_ordens_view.dart';
import 'package:task2026/widgets/confirmacao_sap_view.dart';

import '../helpers/real_font_loader.dart';
import '../integracao_local/captura_r3.dart';

const String _ordemPrimeira = '4000000101';
const String _ordemRecente = '4000000202';
const String _ordemAntiga = '4000000303';
const String _centroFicticio = 'Centro Fictício Norte';
const String _textoBreveFicticio =
    'Cadastro sintético de demonstração para testes offline';
const String _textoOperacaoFicticio =
    'Unidade Regional Fictícia • Verificação de proteção e sinalização';

ConfirmacaoSap _buildConfirmacao(
  String ordem, {
  String? confirmacao,
  String? tipo,
  String operacao = '0010',
  String subOperacao = '0020',
  String statusUsuario = 'PREP',
  String centroTrabalho = _centroFicticio,
  double trabalhoReal = 7.5,
}) {
  return ConfirmacaoSap(
    confirmacao: confirmacao ?? 'CONF-$ordem',
    tipo: tipo ?? (ordem == _ordemPrimeira ? 'PM01' : 'PM02'),
    ordem: ordem,
    operacao: operacao,
    subOperacao: subOperacao,
    textoBreve: _textoBreveFicticio,
    textoBreveOperacao: _textoOperacaoFicticio,
    statusUsuario: statusUsuario,
    statusSistema: 'CONF',
    restricaoInicio: DateTime(2026, 12, 10),
    resHorIn: '08:00',
    fimRestricao: DateTime(2026, 12, 12),
    resHoraF: '17:00',
    centroTrabalho: centroTrabalho,
    criadoPor: 'Pessoa Fictícia de Teste',
    trabalhoReal: trabalhoReal,
    dataConfirmacao: DateTime(2026, 12, 11),
  );
}

List<ConfirmacaoSap> _buildDatasetPadrao({int extras = 49}) {
  return [
    _buildConfirmacao(_ordemPrimeira, tipo: 'PM01'),
    _buildConfirmacao(_ordemRecente, tipo: 'PM02'),
    _buildConfirmacao(_ordemAntiga, tipo: 'PM02'),
    ...List<ConfirmacaoSap>.generate(
      extras,
      (i) => _buildConfirmacao(
        '${5200000000 + i}',
        tipo: i.isEven ? 'PM01' : 'PM02',
      ),
    ),
  ];
}

List<ConfirmacaoSap> _buildDatasetPaginado(int total) {
  return List<ConfirmacaoSap>.generate(total, (index) {
    final pageNumber = (index ~/ 50) + 1;
    final rowNumber = (index % 50) + 1;
    final suffix = rowNumber.toString().padLeft(3, '0');
    return _buildConfirmacao(
      '${6000000000 + index}',
      confirmacao: 'CONF-P$pageNumber-$suffix',
      tipo: pageNumber.isOdd ? 'PM01' : 'PM02',
    );
  });
}

Map<String, Set<String>> _copyFilters(Map<String, dynamic>? filters) {
  if (filters == null) return const {};
  return {
    for (final entry in filters.entries)
      entry.key: entry.value is Iterable
          ? (entry.value as Iterable).map((e) => e.toString()).toSet()
          : entry.value is String && (entry.value as String).isNotEmpty
              ? <String>{entry.value as String}
              : <String>{},
  };
}

class _ListCall {
  final String? search;
  final Map<String, Set<String>> filters;
  final Map<String, dynamic>? rawFilters;
  final int page;
  final int pageSize;

  _ListCall({
    required this.search,
    required this.filters,
    required this.rawFilters,
    required this.page,
    required this.pageSize,
  });
}

class _CountCall {
  final String? search;
  final Map<String, Set<String>> filters;
  final Map<String, dynamic>? rawFilters;

  _CountCall({
    required this.search,
    required this.filters,
    required this.rawFilters,
  });
}

class _ControllableConfirmacaoSapService implements ConfirmacaoSapService {
  final List<ConfirmacaoSap> items;
  final Future<List<ConfirmacaoSap>> Function(
    _ControllableConfirmacaoSapService service,
    String? search,
    Map<String, dynamic>? filters,
    int page,
    int pageSize,
  )? onList;
  final Future<int> Function(
    _ControllableConfirmacaoSapService service,
    String? search,
    Map<String, dynamic>? filters,
  )? onCount;
  final Future<List<String>> Function(String column)? onOptions;

  final List<_ListCall> listCalls = [];
  final List<_CountCall> countCalls = [];
  final List<String> optionCalls = [];

  _ControllableConfirmacaoSapService({
    required this.items,
    this.onList,
    this.onCount,
    this.onOptions,
  });

  String? _valueForColumn(ConfirmacaoSap item, String column) {
    switch (column) {
      case 'tipo':
        return item.tipo;
      case 'ordem':
        return item.ordem;
      case 'operacao':
        return item.operacao;
      case 'status_usuario':
        return item.statusUsuario;
      case 'centro_trabalho':
        return item.centroTrabalho;
      default:
        return null;
    }
  }

  List<ConfirmacaoSap> filterItems({
    String? search,
    Map<String, dynamic>? filters,
  }) {
    final normalizedSearch = (search ?? '').trim().toLowerCase();
    return items.where((item) {
      if (normalizedSearch.isNotEmpty) {
        final fields = <String?>[
          item.confirmacao,
          item.ordem,
          item.textoBreve,
          item.textoBreveOperacao,
          item.criadoPor,
          item.tipo,
          item.operacao,
          item.centroTrabalho,
        ];
        final matches = fields.any(
          (value) =>
              value != null && value.toLowerCase().contains(normalizedSearch),
        );
        if (!matches) return false;
      }

      if (filters != null && filters.isNotEmpty) {
        for (final entry in filters.entries) {
          final rawValue = entry.value;
          if (rawValue is Iterable && rawValue.isNotEmpty) {
            final allowed = rawValue.map((e) => e.toString()).toSet();
            final itemValue = _valueForColumn(item, entry.key);
            if (itemValue == null || !allowed.contains(itemValue)) {
              return false;
            }
          } else if (rawValue is String && rawValue.isNotEmpty) {
            final itemValue = _valueForColumn(item, entry.key);
            if (itemValue != rawValue) {
              return false;
            }
          }
        }
      }
      return true;
    }).toList();
  }

  List<ConfirmacaoSap> defaultList({
    String? search,
    Map<String, dynamic>? filters,
    int page = 0,
    int pageSize = 50,
  }) {
    final filtered = filterItems(search: search, filters: filters);
    final start = page * pageSize;
    if (start >= filtered.length) return const [];
    final end =
        start + pageSize > filtered.length ? filtered.length : start + pageSize;
    return filtered.sublist(start, end);
  }

  int defaultCount({
    String? search,
    Map<String, dynamic>? filters,
  }) {
    return filterItems(search: search, filters: filters).length;
  }

  @override
  Future<({List<ConfirmacaoSap> itens, int total})> getPagina({
    String? search,
    Map<String, dynamic>? filters,
    int page = 0,
    int pageSize = 50,
  }) async {
    final itens = await list(
      search: search,
      filters: filters,
      page: page,
      pageSize: pageSize,
    );
    final total = await count(search: search, filters: filters);
    return (itens: itens, total: total);
  }

  @override
  Future<List<ConfirmacaoSap>> list({
    String? search,
    Map<String, dynamic>? filters,
    int page = 0,
    int pageSize = 50,
  }) async {
    listCalls.add(
      _ListCall(
        search: search,
        filters: _copyFilters(filters),
        rawFilters: filters,
        page: page,
        pageSize: pageSize,
      ),
    );
    if (onList != null) {
      return onList!(this, search, filters, page, pageSize);
    }
    return defaultList(
      search: search,
      filters: filters,
      page: page,
      pageSize: pageSize,
    );
  }

  @override
  Future<int> count({
    String? search,
    Map<String, dynamic>? filters,
  }) async {
    countCalls.add(
      _CountCall(
        search: search,
        filters: _copyFilters(filters),
        rawFilters: filters,
      ),
    );
    if (onCount != null) {
      return onCount!(this, search, filters);
    }
    return defaultCount(search: search, filters: filters);
  }

  @override
  Future<List<String>> getDistinctValues(String column) async {
    optionCalls.add(column);
    if (onOptions != null) return onOptions!(column);
    final values = items
        .map((item) => _valueForColumn(item, column))
        .whereType<String>()
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return values;
  }
}

class _FakeConfirmacaoService implements ConfirmacaoService {
  @override
  Future<Map<String, dynamic>> listWithCount({
    String? search,
    Map<String, dynamic>? filters,
    int page = 0,
    int pageSize = 50,
  }) async {
    return {'items': <Confirmacao>[], 'total': 0};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pumpClaroApp(
  WidgetTester tester, {
  required Widget home,
  Size size = const Size(390, 844),
  double textScale = 1.6,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final baseTheme = TaskFlowTheme.light();
  final claroTheme = baseTheme.copyWith(
    textTheme: baseTheme.textTheme.apply(fontFamily: 'Roboto'),
  );

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: claroTheme,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        );
      },
      home: home,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _observarSemOverflow(
  String contexto,
  Future<void> Function() acao,
) async {
  final overflows = <String>[];
  final previousOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    final firstLine = details.exceptionAsString().split('\n').first;
    if (firstLine.contains('RenderFlex overflowed')) {
      overflows.add('$contexto: $firstLine');
      return;
    }
    previousOnError?.call(details);
  };

  try {
    await acao();
  } finally {
    FlutterError.onError = previousOnError;
  }

  expect(overflows, isEmpty, reason: overflows.join('\n'));
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadRealTestFonts();
  });

  group('ConfirmacaoSapView - Concorrência e proteção contra resultado obsoleto', () {
    for (final size in [const Size(390, 844), const Size(1440, 900)]) {
      testWidgets('abre a tabela e consulta opções do filtro a pedido em ${size.width.toInt()} px', (
        tester,
      ) async {
        await prepararCapturaR3(tester);
        final opcoes = Completer<List<String>>();
        var tentativa = 0;
        final service = _ControllableConfirmacaoSapService(
          items: _buildDatasetPadrao(),
          onOptions: (_) async {
            if (++tentativa == 1) return opcoes.future;
            return ['PM01', 'PM02'];
          },
        );
        await _pumpClaroApp(
          tester,
          home: Scaffold(body: ConfirmacaoSapView(service: service)),
          size: size,
          textScale: size.width < 500 ? 1.6 : 1.0,
        );
        expect(service.optionCalls, isEmpty);
        expect(service.listCalls, hasLength(1));
        expect(find.byType(DataTable), findsOneWidget);

        final filters = find.ancestor(
          of: find.text('Centro Trabalho'),
          matching: find.byType(SingleChildScrollView),
        );
        final tipo = find.descendant(of: filters, matching: find.text('Tipo'));
        await tester.tap(tipo);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(service.optionCalls, ['tipo']);
        expect(find.text('Carregando opções...'), findsOneWidget);
        await capturarR3(tester, 'iw41-opcoes-sob-demanda', pasta: 'r13');

        opcoes.completeError(StateError('falha fictícia nas opções'));
        await tester.pumpAndSettle();
        expect(find.text('Não foi possível carregar as opções do filtro.'), findsOneWidget);
        await tester.tap(find.text('Tentar novamente'));
        await tester.pumpAndSettle();
        expect(service.optionCalls, ['tipo', 'tipo']);
        expect(
          find.descendant(of: find.byType(Dialog), matching: find.text('PM02')),
          findsOneWidget,
        );
        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        await tester.tap(tipo);
        await tester.pumpAndSettle();
        expect(service.optionCalls, ['tipo', 'tipo']);
        expect(service.listCalls, hasLength(1));
        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('agrupa a digitação e executa imediatamente ao confirmar a busca', (
      tester,
    ) async {
      final service = _ControllableConfirmacaoSapService(items: _buildDatasetPadrao());
      await _pumpClaroApp(
        tester,
        home: Scaffold(body: ConfirmacaoSapView(service: service)),
      );
      final search = find.byType(TextField);
      for (final term in ['c', 'co', 'comp', 'compressor']) {
        await tester.enterText(search, term);
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(service.listCalls, hasLength(1));
      expect(find.textContaining('Página 1 de'), findsNothing);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(service.listCalls.map((consulta) => consulta.search), ['', 'compressor']);

      await tester.enterText(search, _ordemPrimeira);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(service.listCalls.last.search, _ordemPrimeira);
      await tester.pump(const Duration(milliseconds: 350));
      expect(service.listCalls, hasLength(3));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'respostas paginadas fora da ordem com quantidades distintas mantém linha e total mais recentes',
      (tester) async {
        final antigaListCompleter = Completer<List<ConfirmacaoSap>>();
        final staleRows = List<ConfirmacaoSap>.generate(
          50,
          (i) => _buildConfirmacao(
            i == 0 ? _ordemAntiga : '${7100000000 + i}',
            confirmacao: i == 0 ? 'CONF-$_ordemAntiga' : 'CONF-ANT-$i',
          ),
        );

        final service = _ControllableConfirmacaoSapService(
          items: _buildDatasetPadrao(),
          onList: (svc, search, filters, page, pageSize) async {
            if (search == 'consulta-antiga') return antigaListCompleter.future;
            if (search == 'consulta-recente') {
              return [_buildConfirmacao(_ordemRecente)];
            }
            return svc.defaultList(
              search: search,
              filters: filters,
              page: page,
              pageSize: pageSize,
            );
          },
          onCount: (svc, search, filters) async {
            if (search == 'consulta-antiga') return 120;
            if (search == 'consulta-recente') return 1;
            return svc.defaultCount(search: search, filters: filters);
          },
        );

        await _pumpClaroApp(
          tester,
          home: Scaffold(body: ConfirmacaoSapView(service: service)),
        );

        expect(find.text('Página 1 de 2 (52 itens)'), findsOneWidget);

        final searchField = find.byType(TextField);
        await tester.enterText(searchField, 'consulta-antiga');
        await tester.pump(const Duration(milliseconds: 301));
        expect(find.byType(TFLoading), findsOneWidget);
        expect(service.listCalls.last.search, 'consulta-antiga');

        await tester.enterText(searchField, 'consulta-recente');
        await tester.pumpAndSettle();

        expect(find.byType(TFLoading), findsNothing);
        expect(find.text('CONF-$_ordemRecente'), findsOneWidget);
        expect(find.text('CONF-$_ordemAntiga'), findsNothing);
        expect(find.textContaining('Página'), findsNothing);
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows, hasLength(1));

        // Resposta atrasada da consulta antiga (com 50 linhas e total 120)
        antigaListCompleter.complete(staleRows);
        await tester.pumpAndSettle();

        expect(find.text('CONF-$_ordemRecente'), findsOneWidget);
        expect(find.text('CONF-$_ordemAntiga'), findsNothing);
        expect(find.textContaining('120 itens'), findsNothing);
        expect(find.textContaining('Página'), findsNothing);
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows, hasLength(1));
        expect(
          service.countCalls.where((call) => call.search == 'consulta-antiga'),
          hasLength(1),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'count atrasado da consulta antiga usa busca capturada e não mistura linhas e total de consultas diferentes',
      (tester) async {
        final antigaCountCompleter = Completer<int>();
        final recentRows = List<ConfirmacaoSap>.generate(
          50,
          (i) => _buildConfirmacao(
            i == 0 ? _ordemRecente : '${7200000000 + i}',
            confirmacao: i == 0 ? 'CONF-$_ordemRecente' : 'CONF-REC-$i',
          ),
        );

        final service = _ControllableConfirmacaoSapService(
          items: _buildDatasetPadrao(),
          onList: (svc, search, filters, page, pageSize) async {
            if (search == 'consulta-antiga') {
              return [_buildConfirmacao(_ordemAntiga)];
            }
            if (search == 'consulta-recente') return recentRows;
            return svc.defaultList(
              search: search,
              filters: filters,
              page: page,
              pageSize: pageSize,
            );
          },
          onCount: (svc, search, filters) async {
            if (search == 'consulta-antiga') return antigaCountCompleter.future;
            if (search == 'consulta-recente') return 75;
            return svc.defaultCount(search: search, filters: filters);
          },
        );

        await _pumpClaroApp(
          tester,
          home: Scaffold(body: ConfirmacaoSapView(service: service)),
        );

        final searchField = find.byType(TextField);
        await tester.enterText(searchField, 'consulta-antiga');
        await tester.pump(const Duration(milliseconds: 301));

        // A resposta antiga permanece pendente na etapa de total simulada
        expect(service.countCalls.last.search, 'consulta-antiga');
        expect(find.byType(TFLoading), findsOneWidget);

        // Nova consulta conclui enquanto count antigo ainda está pendente
        await tester.enterText(searchField, 'consulta-recente');
        await tester.pumpAndSettle();

        expect(find.text('CONF-$_ordemRecente'), findsOneWidget);
        expect(find.text('CONF-$_ordemAntiga'), findsNothing);
        expect(find.text('Página 1 de 2 (75 itens)'), findsOneWidget);
        expect(
          tester.widget<DataTable>(find.byType(DataTable)).rows,
          hasLength(50),
        );

        // Count antigo atrasado retorna 120 e deve ser descartado
        antigaCountCompleter.complete(120);
        await tester.pumpAndSettle();

        expect(find.text('CONF-$_ordemRecente'), findsOneWidget);
        expect(find.text('CONF-$_ordemAntiga'), findsNothing);
        expect(find.text('Página 1 de 2 (75 itens)'), findsOneWidget);
        expect(find.textContaining('120 itens'), findsNothing);
        expect(
          service.countCalls.where((call) => call.search == 'consulta-antiga'),
          hasLength(1),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'resposta ou falha de requisição obsoleta não encerra loading nem exibe erro enquanto consulta recente está pendente',
      (tester) async {
        final antigaCompleter = Completer<List<ConfirmacaoSap>>();
        final recenteCompleter = Completer<List<ConfirmacaoSap>>();

        final service = _ControllableConfirmacaoSapService(
          items: _buildDatasetPadrao(),
          onList: (svc, search, filters, page, pageSize) async {
            if (search == 'consulta-antiga') return antigaCompleter.future;
            if (search == 'consulta-recente') return recenteCompleter.future;
            return svc.defaultList(
              search: search,
              filters: filters,
              page: page,
              pageSize: pageSize,
            );
          },
          onCount: (svc, search, filters) async {
            if (search == 'consulta-recente') return 1;
            return svc.defaultCount(search: search, filters: filters);
          },
        );

        await _pumpClaroApp(
          tester,
          home: Scaffold(body: ConfirmacaoSapView(service: service)),
        );

        final searchField = find.byType(TextField);
        await tester.enterText(searchField, 'consulta-antiga');
        await tester.pump(const Duration(milliseconds: 301));
        await tester.enterText(searchField, 'consulta-recente');
        await tester.pump(const Duration(milliseconds: 301));

        expect(find.byType(TFLoading), findsOneWidget);

        // Requisição antiga falha enquanto a recente ainda está carregando
        antigaCompleter.completeError(Exception('Erro obsoleto ignorado'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(TFLoading), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);

        // Requisição recente conclui normalmente
        recenteCompleter.complete([_buildConfirmacao(_ordemRecente)]);
        await tester.pumpAndSettle();

        expect(find.byType(TFLoading), findsNothing);
        expect(find.byType(SnackBar), findsNothing);
        expect(find.text('CONF-$_ordemRecente'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'filtro alterado durante consulta preserva snapshot de filtros da chamada antiga e descarta resposta atrasada',
      (tester) async {
        final antigaListCompleter = Completer<List<ConfirmacaoSap>>();
        final itemPm01 = _buildConfirmacao(_ordemPrimeira, tipo: 'PM01');
        final itemPm02 = _buildConfirmacao(_ordemRecente, tipo: 'PM02');

        final service = _ControllableConfirmacaoSapService(
          items: [itemPm01, itemPm02],
          onList: (svc, search, filters, page, pageSize) async {
            final tipoFilter = filters?['tipo'];
            final hasTipoFilter =
                tipoFilter is Iterable && tipoFilter.isNotEmpty;
            if (search == 'corrida-filtro' && !hasTipoFilter) {
              return antigaListCompleter.future;
            }
            if (search == 'corrida-filtro' && hasTipoFilter) {
              return [itemPm02];
            }
            return svc.defaultList(
              search: search,
              filters: filters,
              page: page,
              pageSize: pageSize,
            );
          },
          onCount: (svc, search, filters) async {
            final tipoFilter = filters?['tipo'];
            final hasTipoFilter =
                tipoFilter is Iterable && tipoFilter.isNotEmpty;
            if (search == 'corrida-filtro' && !hasTipoFilter) return 80;
            if (search == 'corrida-filtro' && hasTipoFilter) return 1;
            return svc.defaultCount(search: search, filters: filters);
          },
        );

        await _pumpClaroApp(
          tester,
          home: Scaffold(body: ConfirmacaoSapView(service: service)),
        );

        await tester.enterText(find.byType(TextField), 'corrida-filtro');
        await tester.pump(const Duration(milliseconds: 301));
        expect(find.byType(TFLoading), findsOneWidget);

        final staleCall = service.listCalls.last;
        expect(staleCall.filters['tipo'], isEmpty);

        // Abre filtro Tipo enquanto a consulta anterior ainda está em voo
        final filterBarFinder = find.ancestor(
          of: find.text('Centro Trabalho'),
          matching: find.byType(SingleChildScrollView),
        );
        await tester.tap(
          find.descendant(of: filterBarFinder, matching: find.text('Tipo')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Filtrar Tipo'), findsOneWidget);
        await tester.tap(
          find.descendant(of: find.byType(Dialog), matching: find.text('PM02')),
        );
        await tester.pump();
        await tester.tap(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text('Aplicar'),
          ),
        );
        await tester.pumpAndSettle();

        // Verifica que o snapshot de filtros da chamada antiga permaneceu isolado
        expect(staleCall.rawFilters?['tipo'], isEmpty);
        expect(service.listCalls.last.filters['tipo'], const {'PM02'});
        expect(service.countCalls.last.filters['tipo'], const {'PM02'});
        expect(
          find.descendant(of: filterBarFinder, matching: find.text('PM02')),
          findsOneWidget,
        );
        expect(find.text('CONF-$_ordemRecente'), findsOneWidget);
        expect(find.text('CONF-$_ordemPrimeira'), findsNothing);
        expect(find.textContaining('Página'), findsNothing);

        // Resposta antiga sem filtro chega atrasada e é descartada
        antigaListCompleter.complete([itemPm01, itemPm02]);
        await tester.pumpAndSettle();

        expect(
          find.descendant(of: filterBarFinder, matching: find.text('PM02')),
          findsOneWidget,
        );
        expect(find.text('CONF-$_ordemRecente'), findsOneWidget);
        expect(find.text('CONF-$_ordemPrimeira'), findsNothing);
        expect(find.textContaining('80 itens'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'limpeza da busca durante consulta pendente descarta resposta antiga e restaura lista completa',
      (tester) async {
        final antigaCompleter = Completer<List<ConfirmacaoSap>>();

        final service = _ControllableConfirmacaoSapService(
          items: _buildDatasetPadrao(),
          onList: (svc, search, filters, page, pageSize) async {
            if (search == 'consulta-antiga') return antigaCompleter.future;
            return svc.defaultList(
              search: search,
              filters: filters,
              page: page,
              pageSize: pageSize,
            );
          },
          onCount: (svc, search, filters) async {
            if (search == 'consulta-antiga') return 1;
            return svc.defaultCount(search: search, filters: filters);
          },
        );

        await _pumpClaroApp(
          tester,
          home: Scaffold(body: ConfirmacaoSapView(service: service)),
        );

        await tester.enterText(find.byType(TextField), 'consulta-antiga');
        await tester.pump(const Duration(milliseconds: 301));
        expect(find.byType(TFLoading), findsOneWidget);

        // Limpa busca enquanto consulta-antiga ainda está pendente
        await tester.tap(find.byTooltip('Limpar busca'));
        await tester.pumpAndSettle();

        expect(find.byType(TFLoading), findsNothing);
        expect(find.text('CONF-$_ordemPrimeira'), findsOneWidget);
        expect(find.text('Página 1 de 2 (52 itens)'), findsOneWidget);
        expect(
          tester.widget<DataTable>(find.byType(DataTable)).rows,
          hasLength(50),
        );
        expect(find.byTooltip('Limpar busca'), findsNothing);

        // Resposta atrasada da consulta limpa anteriormente é descartada
        antigaCompleter.complete([_buildConfirmacao(_ordemAntiga)]);
        await tester.pumpAndSettle();

        expect(find.text('CONF-$_ordemPrimeira'), findsOneWidget);
        expect(find.text('Página 1 de 2 (52 itens)'), findsOneWidget);
        expect(
          tester.widget<DataTable>(find.byType(DataTable)).rows,
          hasLength(50),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'paginação concorrente descarta página atrasada ao avançar e ao retornar página',
      (tester) async {
        final dataset = _buildDatasetPaginado(120);
        Completer<List<ConfirmacaoSap>>? page1ForwardCompleter;
        Completer<List<ConfirmacaoSap>>? page1BackCompleter;
        var page1Calls = 0;

        final service = _ControllableConfirmacaoSapService(
          items: dataset,
          onList: (svc, search, filters, page, pageSize) async {
            if (page == 1) {
              page1Calls++;
              if (page1Calls == 1) {
                page1ForwardCompleter = Completer<List<ConfirmacaoSap>>();
                return page1ForwardCompleter!.future;
              }
              if (page1Calls == 2) {
                page1BackCompleter = Completer<List<ConfirmacaoSap>>();
                return page1BackCompleter!.future;
              }
            }
            return svc.defaultList(
              search: search,
              filters: filters,
              page: page,
              pageSize: pageSize,
            );
          },
        );

        await _pumpClaroApp(
          tester,
          home: Scaffold(body: ConfirmacaoSapView(service: service)),
        );

        expect(find.text('Página 1 de 3 (120 itens)'), findsOneWidget);
        expect(find.text('CONF-P1-001'), findsOneWidget);

        // Avança para página 2 (pendente) e imediatamente para página 3 (rápida)
        await tester.tap(find.byTooltip('Próxima página'));
        await tester.pump();
        expect(page1ForwardCompleter, isNotNull);
        expect(find.byType(TFLoading), findsOneWidget);

        await tester.tap(find.byTooltip('Próxima página'));
        await tester.pumpAndSettle();

        expect(find.text('Página 3 de 3 (120 itens)'), findsOneWidget);
        expect(find.text('CONF-P3-001'), findsOneWidget);
        expect(
          tester.widget<DataTable>(find.byType(DataTable)).rows,
          hasLength(20),
        );

        // Resposta atrasada da página 2 não deve substituir a página 3
        page1ForwardCompleter!.complete(dataset.sublist(50, 100));
        await tester.pumpAndSettle();

        expect(find.text('Página 3 de 3 (120 itens)'), findsOneWidget);
        expect(find.text('CONF-P3-001'), findsOneWidget);
        expect(find.text('CONF-P2-001'), findsNothing);
        expect(
          tester.widget<DataTable>(find.byType(DataTable)).rows,
          hasLength(20),
        );

        // Volta para página 2 (pendente) e imediatamente para página 1 (rápida)
        await tester.tap(find.byTooltip('Página anterior'));
        await tester.pump();
        expect(page1BackCompleter, isNotNull);

        await tester.tap(find.byTooltip('Página anterior'));
        await tester.pumpAndSettle();

        expect(find.text('Página 1 de 3 (120 itens)'), findsOneWidget);
        expect(find.text('CONF-P1-001'), findsOneWidget);
        expect(
          tester.widget<DataTable>(find.byType(DataTable)).rows,
          hasLength(50),
        );

        // Resposta atrasada da página 2 ao voltar não deve substituir a página 1
        page1BackCompleter!.complete(dataset.sublist(50, 100));
        await tester.pumpAndSettle();

        expect(find.text('Página 1 de 3 (120 itens)'), findsOneWidget);
        expect(find.text('CONF-P1-001'), findsOneWidget);
        expect(find.text('CONF-P2-001'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'falha da requisição atual encerra loading, exibe erro, ignora resposta anterior e permite retorno bem-sucedido',
      (tester) async {
        final antigaCompleter = Completer<List<ConfirmacaoSap>>();
        final falhaCompleter = Completer<List<ConfirmacaoSap>>();
        var consultasCompressor = 0;
        await prepararCapturaR3(tester);

        final service = _ControllableConfirmacaoSapService(
          items: _buildDatasetPadrao(),
          onList: (svc, search, filters, page, pageSize) async {
            if (search == 'consulta-antiga') return antigaCompleter.future;
            if (search == 'compressor') {
              if (++consultasCompressor == 1) return falhaCompleter.future;
              return [_buildConfirmacao(_ordemRecente)];
            }
            return svc.defaultList(
              search: search,
              filters: filters,
              page: page,
              pageSize: pageSize,
            );
          },
          onCount: (svc, search, filters) async {
            if (search == 'compressor') return 1;
            return svc.defaultCount(search: search, filters: filters);
          },
        );

        await _pumpClaroApp(
          tester,
          home: Scaffold(body: ConfirmacaoSapView(service: service)),
        );

        expect(find.text('CONF-$_ordemPrimeira'), findsOneWidget);
        expect(find.text('Página 1 de 2 (52 itens)'), findsOneWidget);

        final searchField = find.byType(TextField);
        await tester.enterText(searchField, 'consulta-antiga');
        await tester.pump(const Duration(milliseconds: 301));

        await tester.enterText(searchField, 'compressor');
        await tester.pump(const Duration(milliseconds: 301));
        expect(find.byType(TFLoading), findsOneWidget);
        expect(find.textContaining('Página 1 de'), findsNothing);

        // Requisição atual falha -> encerra loading e exibe erro
        falhaCompleter.completeError(
          const PostgrestException(
            code: '57014',
            message: 'canceling statement due to statement timeout',
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(TFLoading), findsNothing);
        expect(
          find.text('Não foi possível carregar os dados SAP'),
          findsOneWidget,
        );
        expect(find.textContaining('A consulta demorou'), findsOneWidget);
        expect(find.text('compressor'), findsOneWidget);
        expect(find.textContaining('Página 1 de'), findsNothing);
        await capturarR3(tester, 'iw41-timeout', pasta: 'r13');

        // Resposta antiga atrasada após a falha da atual continua descartada
        antigaCompleter.complete([_buildConfirmacao(_ordemAntiga)]);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('CONF-$_ordemAntiga'), findsNothing);
        expect(find.text('CONF-$_ordemPrimeira'), findsNothing);

        // A nova tentativa repete o termo atual e recupera os resultados.
        await tester.tap(find.text('Tentar novamente'));
        await tester.pumpAndSettle();

        expect(service.listCalls.last.search, 'compressor');
        expect(consultasCompressor, 2);
        expect(find.byType(TFLoading), findsNothing);
        expect(find.text('CONF-$_ordemRecente'), findsOneWidget);
        expect(find.text('CONF-$_ordemAntiga'), findsNothing);
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows, hasLength(1));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'preserva filtro, seleção informada ao pai e fluxo até Nova Confirmação mesmo com resposta atrasada',
      (tester) async {
        final antigaCompleter = Completer<List<ConfirmacaoSap>>();

        final service = _ControllableConfirmacaoSapService(
          items: _buildDatasetPadrao(extras: 5),
          onList: (svc, search, filters, page, pageSize) async {
            if (search == 'consulta-antiga') return antigaCompleter.future;
            if (search == 'consulta-recente') {
              return [_buildConfirmacao(_ordemRecente, tipo: 'PM02')];
            }
            return svc.defaultList(
              search: search,
              filters: filters,
              page: page,
              pageSize: pageSize,
            );
          },
          onCount: (svc, search, filters) async {
            if (search == 'consulta-antiga') return 90;
            if (search == 'consulta-recente') return 1;
            return svc.defaultCount(search: search, filters: filters);
          },
        );

        await _pumpClaroApp(
          tester,
          size: const Size(390, 844),
          textScale: 1.6,
          home: ConfirmacaoOrdensView(
            service: _FakeConfirmacaoService(),
            sapService: service,
          ),
        );

        await tester.tap(find.text('SAP (Tabela)').hitTestable());
        await tester.pumpAndSettle();

        final sapView = find.byType(ConfirmacaoSapView);
        expect(sapView, findsOneWidget);

        // Aplica filtro Tipo -> PM02
        final filterBarFinder = find.descendant(
          of: sapView,
          matching: find.ancestor(
            of: find.text('Centro Trabalho'),
            matching: find.byType(SingleChildScrollView),
          ),
        );
        await tester.tap(
          find.descendant(of: filterBarFinder, matching: find.text('Tipo')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(of: find.byType(Dialog), matching: find.text('PM02')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text('Aplicar'),
          ),
        );
        await tester.pumpAndSettle();

        final searchField = find.descendant(
          of: sapView,
          matching: find.byType(TextField),
        );
        final dataTableFinder = find.descendant(
          of: sapView,
          matching: find.byType(DataTable),
        );

        // Dispara consulta antiga (pendente) e depois consulta recente (conclui)
        await tester.enterText(searchField, 'consulta-antiga');
        await tester.pump(const Duration(milliseconds: 301));
        await tester.enterText(searchField, 'consulta-recente');
        await tester.pumpAndSettle();

        // Seleciona linha recente para informar ao pai (ConfirmacaoOrdensView)
        final recentRowFinder = find.descendant(
          of: dataTableFinder,
          matching: find.text('CONF-$_ordemRecente'),
        );
        expect(recentRowFinder.hitTestable(), findsOneWidget);
        await tester.tap(recentRowFinder);
        await tester.pumpAndSettle();

        // Resposta atrasada chega após a seleção e deve ser ignorada
        antigaCompleter.complete([_buildConfirmacao(_ordemAntiga, tipo: 'PM02')]);
        await tester.pumpAndSettle();

        expect(
          find.descendant(of: filterBarFinder, matching: find.text('PM02')),
          findsOneWidget,
        );
        expect(recentRowFinder, findsOneWidget);
        expect(
          find.descendant(
            of: dataTableFinder,
            matching: find.text('CONF-$_ordemAntiga'),
          ),
          findsNothing,
        );
        expect(
          tester.widget<DataTable>(dataTableFinder).rows.single.selected,
          isTrue,
        );

        // Abre Nova Confirmação e valida pré-preenchimento com a linha recente selecionada
        await tester.tap(
          find
              .byKey(const ValueKey('confirmacao_ordens_nova_button'))
              .hitTestable(),
        );
        await tester.pumpAndSettle();

        final dialogFinder = find.byType(ConfirmacaoFormDialog);
        expect(dialogFinder, findsOneWidget);
        expect(
          tester.widget<ConfirmacaoFormDialog>(dialogFinder).sapData?.ordem,
          _ordemRecente,
        );
        expect(
          find.descendant(
            of: dialogFinder,
            matching: find.byWidgetPredicate(
              (w) => w is EditableText && w.controller.text == _ordemRecente,
            ),
          ),
          findsOneWidget,
        );

        Navigator.of(tester.element(dialogFinder)).pop(false);
        await tester.pumpAndSettle();
        expect(dialogFinder, findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('ConfirmacaoOrdensView - Fluxo IW41 aba SAP nos viewports do Tema Claro', () {
    const viewports = <(double, double, double)>[
      (320.0, 640.0, 2.0),
      (390.0, 844.0, 1.6),
      (768.0, 1024.0, 1.6),
      (1440.0, 900.0, 1.0),
    ];

    for (final (width, height, scale) in viewports) {
      testWidgets(
        'navegação, paginação, busca simples e seleção até Nova Confirmação em ${width.toInt()}px / ${(scale * 100).toInt()}%',
        (tester) async {
          final sapService = _ControllableConfirmacaoSapService(
            items: _buildDatasetPadrao(),
          );

          await _observarSemOverflow(
            'IW41 ${width.toInt()}@${scale}x',
            () async {
              await _pumpClaroApp(
                tester,
                size: Size(width, height),
                textScale: scale,
                home: ConfirmacaoOrdensView(
                  service: _FakeConfirmacaoService(),
                  sapService: sapService,
                ),
              );

              await tester.tap(find.text('SAP (Tabela)').hitTestable());
              await tester.pumpAndSettle();

              final sapView = find.byType(ConfirmacaoSapView);
              expect(sapView, findsOneWidget);

              final searchField = find.descendant(
                of: sapView,
                matching: find.byType(TextField),
              );
              final tableFinder = find.descendant(
                of: sapView,
                matching: find.byType(DataTable),
              );

              expect(
                tester.widget<DataTable>(tableFinder).rows,
                hasLength(50),
              );
              expect(find.text('Página 1 de 2 (52 itens)'), findsOneWidget);

              final nextButton = find
                  .descendant(
                    of: sapView,
                    matching: find.byTooltip('Próxima página'),
                  )
                  .hitTestable();
              expect(nextButton, findsOneWidget);
              await tester.tap(nextButton);
              await tester.pumpAndSettle();

              expect(
                tester.widget<DataTable>(tableFinder).rows,
                hasLength(2),
              );
              expect(find.text('Página 2 de 2 (52 itens)'), findsOneWidget);

              await tester.enterText(searchField, _ordemPrimeira);
              await tester.testTextInput.receiveAction(TextInputAction.done);
              await tester.pumpAndSettle();

              expect(
                tester.widget<DataTable>(tableFinder).rows,
                hasLength(1),
              );
              final selectedRow = find.text('CONF-$_ordemPrimeira');
              expect(selectedRow.hitTestable(), findsOneWidget);
              await tester.tap(selectedRow);
              await tester.pumpAndSettle();

              await tester.tap(
                find
                    .byKey(const ValueKey('confirmacao_ordens_nova_button'))
                    .hitTestable(),
              );
              await tester.pumpAndSettle();

              final dialogFinder = find.byType(ConfirmacaoFormDialog);
              expect(dialogFinder, findsOneWidget);
              expect(
                tester
                    .widget<ConfirmacaoFormDialog>(dialogFinder)
                    .sapData
                    ?.ordem,
                _ordemPrimeira,
              );
              expect(
                find.descendant(
                  of: dialogFinder,
                  matching: find.byWidgetPredicate(
                    (w) =>
                        w is EditableText &&
                        w.controller.text == _ordemPrimeira,
                  ),
                ),
                findsOneWidget,
              );

              Navigator.of(tester.element(dialogFinder)).pop(false);
              await tester.pumpAndSettle();
              expect(dialogFinder, findsNothing);
              expect(tester.takeException(), isNull);
            },
          );
        },
      );
    }
  });
}
