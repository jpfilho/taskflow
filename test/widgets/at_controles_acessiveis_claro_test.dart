import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/at.dart';
import 'package:task2026/models/status.dart';
import 'package:task2026/services/at_service.dart';
import 'package:task2026/services/status_service.dart';
import 'package:task2026/widgets/at_view.dart';
import 'package:task2026/widgets/ats_dashboard_view.dart';

import '../helpers/real_font_loader.dart';

class _PresetClaro {
  final String label;
  final Size size;
  final double textScale;
  final bool isCompact;
  final bool expectsCommandText;

  const _PresetClaro({
    required this.label,
    required this.size,
    required this.textScale,
    required this.isCompact,
    required this.expectsCommandText,
  });
}

const List<_PresetClaro> _presetsClaro = [
  _PresetClaro(
    label: '320x640/200%',
    size: Size(320, 640),
    textScale: 2.0,
    isCompact: true,
    expectsCommandText: false,
  ),
  _PresetClaro(
    label: '390x844/160%',
    size: Size(390, 844),
    textScale: 1.6,
    isCompact: true,
    expectsCommandText: true,
  ),
  _PresetClaro(
    label: '768x1024/160%',
    size: Size(768, 1024),
    textScale: 1.6,
    isCompact: true,
    expectsCommandText: true,
  ),
  _PresetClaro(
    label: '1440x900/100%',
    size: Size(1440, 900),
    textScale: 1.0,
    isCompact: false,
    expectsCommandText: true,
  ),
];

class _FakeStatusService implements StatusService {
  final StreamController<String> _controller =
      StreamController<String>.broadcast();

  @override
  Stream<String> get statusChangeStream => _controller.stream;

  @override
  Future<List<Status>> getAllStatus() async => const [];

  @override
  void dispose() {
    _controller.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeATService implements ATService {
  final List<AT> dataset;
  final Set<String> programadasIds;
  int getAllCalls = 0;

  _FakeATService({
    required this.dataset,
    required this.programadasIds,
  });

  List<AT> _applyFilters({
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) {
    return dataset.where((at) {
      if (filtroStatus != null && filtroStatus.isNotEmpty) {
        if (!filtroStatus.contains(at.statusSistema)) return false;
      }
      if (filtroLocal != null && filtroLocal.isNotEmpty) {
        final localVal = (at.local ?? at.localInstalacao ?? '').toLowerCase();
        if (!filtroLocal.any((f) => localVal.contains(f.toLowerCase()))) {
          return false;
        }
      }
      if (filtroStatusUsuario != null && filtroStatusUsuario.isNotEmpty) {
        if (!filtroStatusUsuario.contains(at.statusUsuario)) return false;
      }
      if (dataInicio != null) {
        if (at.dataFim == null || at.dataFim!.isBefore(dataInicio)) {
          return false;
        }
      }
      if (dataFim != null) {
        if (at.dataFim == null || at.dataFim!.isAfter(dataFim)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  @override
  Future<List<AT>> getAllATs({
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
    int? limit,
    int? offset,
  }) async {
    getAllCalls++;
    final filtered = _applyFilters(
      filtroStatus: filtroStatus,
      filtroLocal: filtroLocal,
      filtroStatusUsuario: filtroStatusUsuario,
      dataInicio: dataInicio,
      dataFim: dataFim,
    );
    if (limit == null && offset == null) {
      return filtered;
    }
    final start = offset ?? 0;
    if (start >= filtered.length) return <AT>[];
    return filtered.skip(start).take(limit ?? filtered.length).toList();
  }

  @override
  Future<({List<AT> itens, int total})> getPaginaATs({
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
    required int limit,
    required int offset,
  }) async {
    final itens = await getAllATs(
      filtroStatus: filtroStatus,
      filtroLocal: filtroLocal,
      filtroStatusUsuario: filtroStatusUsuario,
      dataInicio: dataInicio,
      dataFim: dataFim,
      limit: limit,
      offset: offset,
    );
    final total = await contarATs(
      filtroStatus: filtroStatus,
      filtroLocal: filtroLocal,
      filtroStatusUsuario: filtroStatusUsuario,
      dataInicio: dataInicio,
      dataFim: dataFim,
    );
    return (itens: itens, total: total);
  }

  @override
  Future<int> contarATs({
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) async {
    return _applyFilters(
      filtroStatus: filtroStatus,
      filtroLocal: filtroLocal,
      filtroStatusUsuario: filtroStatusUsuario,
      dataInicio: dataInicio,
      dataFim: dataFim,
    ).length;
  }

  @override
  Future<Map<String, List<String>>> getValoresFiltros() async {
    final status = dataset
        .map((a) => a.statusSistema)
        .whereType<String>()
        .toSet()
        .toList()
      ..sort();
    final local = dataset
        .map((a) => a.local ?? a.localInstalacao)
        .whereType<String>()
        .toSet()
        .toList()
      ..sort();
    final statusUsr = dataset
        .map((a) => a.statusUsuario)
        .whereType<String>()
        .toSet()
        .toList()
      ..sort();
    return {
      'status': status,
      'local': local,
      'statusUsuario': statusUsr,
    };
  }

  @override
  Future<List<Map<String, dynamic>>> getATsProgramadas() async {
    return dataset
        .where((at) => programadasIds.contains(at.id))
        .map(
          (at) => <String, dynamic>{
            'vinculo_id': 'v-${at.id}',
            'vinculado_em': DateTime(2026, 6, 1),
            'at': <String, dynamic>{
              'id': at.id,
              'autorz_trab': at.autorzTrab,
            },
            'tarefa': <String, dynamic>{
              'id': 'task-${at.id}',
              'tarefa': 'Tarefa ${at.autorzTrab}',
              'status': 'PROG',
            },
          },
        )
        .toList();
  }

  @override
  Future<List<AT>> getAllATsSemPaginacao() async => List<AT>.from(dataset);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<AT> _buildFixtureDataset() {
  final base = DateTime(2026, 12, 13);
  String dia(DateTime d) => d.toIso8601String().substring(0, 10);

  return List.generate(55, (index) {
    final n = index + 1;
    final fim = base.add(Duration(days: n == 1 ? -3 : n <= 26 ? 4 : 15));
    return AT.fromMap({
      'id': 'at-$n',
      'autorz_trab': 'AT-EXEMPLO-$n',
      'tipo': n.isEven ? 'M2' : 'M1',
      'texto_breve':
          'Teste de proteção e sinalização do alimentador da unidade de demonstração $n',
      'local': n == 53
          ? 'Local fictício só de canceladas'
          : n >= 54
              ? 'Local fictício só de encerradas'
              : n % 3 == 0
                  ? 'Unidade fictícia Leste'
                  : 'Subestação Metropolitana Fictícia Unidade Norte 500 kV',
      'local_instalacao': 'DEMO-INSTALACAO-$n',
      'cntr_trab': 'Centro de Trabalho Fictício 01',
      'criado_por': 'Coordenação Fictícia',
      'status_sistema': n == 53 ? 'CANC' : n >= 54 ? 'ENCE' : 'LIBE',
      'status_usuario': n == 53 ? 'CANC' : n >= 54 ? 'CONC' : 'ABER',
      'data_inicio': dia(base.subtract(const Duration(days: 10))),
      'data_fim': dia(fim),
      'created_at': '${dia(base)}T08:00:00Z',
    });
  });
}

// ignore: deprecated_member_use
bool _hasFlag(SemanticsData data, SemanticsFlag flag) => data.hasFlag(flag);

List<SemanticsNode> _collectButtonNodes(SemanticsNode root) {
  final result = <SemanticsNode>[];
  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    if (_hasFlag(data, SemanticsFlag.isButton)) {
      result.add(node);
      return;
    }
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(root);
  return result;
}

SemanticsNode _findButtonNodeByLabel(SemanticsNode root, String label) {
  final matches = _collectButtonNodes(root)
      .where((n) => n.getSemanticsData().label == label)
      .toList();
  expect(
    matches.length,
    equals(1),
    reason: 'Esperado exatamente 1 botão acessível com nome "$label"',
  );
  return matches.single;
}

Future<({
  _FakeATService atService,
  List<String> overflowErrors,
})> _pumpATView(
  WidgetTester tester, {
  required Size size,
  required double textScale,
  required ThemeData theme,
  String initialViewMode = 'dashboard',
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final statusService = _FakeStatusService();
  addTearDown(statusService.dispose);

  final atService = _FakeATService(
    dataset: _buildFixtureDataset(),
    programadasIds: const {'at-1', 'at-12'},
  );

  final overflowErrors = <String>[];
  final previousOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    final msg = details.exceptionAsString().split('\n').first;
    if (msg.contains('RenderFlex overflowed')) {
      overflowErrors.add(msg);
      return;
    }
    previousOnError?.call(details);
  };
  addTearDown(() {
    FlutterError.onError = previousOnError;
  });

  await tester.pumpWidget(
    MaterialApp(
      theme: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
      ),
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        );
      },
      home: ATView(
        key: UniqueKey(),
        atService: atService,
        statusService: statusService,
        initialCanEditTasks: false,
        initialViewMode: initialViewMode,
        useFilterCache: false,
      ),
    ),
  );
  await tester.pumpAndSettle();

  return (atService: atService, overflowErrors: overflowErrors);
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await loadRealTestFonts();
  });

  group('ATView Tema Claro — 9 controles acessíveis do cabeçalho', () {
    for (final preset in _presetsClaro) {
      testWidgets(
        'Identifica os 2 grupos compactos, 6 filtros (incluindo dois Todas distintos) e 3 comandos com nome único, grupo, estado, foco visível e painel acessível (${preset.label})',
        (tester) async {
          final semantics = tester.ensureSemantics();
          try {
            final env = await _pumpATView(
              tester,
              size: preset.size,
              textScale: preset.textScale,
              theme: TaskFlowTheme.light(),
              initialViewMode: 'dashboard',
            );

          // 1. Relação com os grupos semânticos
          final sitGroupFinder = find.byKey(ATView.situationFilterGroupKey);
          final progGroupFinder = find.byKey(ATView.programmingFilterGroupKey);
          expect(sitGroupFinder, findsOneWidget);
          expect(progGroupFinder, findsOneWidget);

          final sitGroupNode = tester.getSemantics(sitGroupFinder);
          final progGroupNode = tester.getSemantics(progGroupFinder);
          expect(
            sitGroupNode.getSemanticsData().label,
            equals('Filtro de Situação das ATs'),
          );
          expect(
            progGroupNode.getSemanticsData().label,
            equals('Filtro de Programação das ATs'),
          );

          // 2. Identificação visual no cabeçalho
          if (preset.isCompact) {
            expect(find.text('Situação · Abertas'), findsOneWidget);
            expect(find.text('Programação · Todas'), findsOneWidget);
          } else {
            expect(find.text('ATs'), findsOneWidget);
            expect(
              find.descendant(of: sitGroupFinder, matching: find.text('Todas')),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: sitGroupFinder,
                matching: find.text('Abertas'),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: sitGroupFinder,
                matching: find.text('Concluídas'),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: progGroupFinder,
                matching: find.text('Todas'),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: progGroupFinder,
                matching: find.text('Programadas'),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: progGroupFinder,
                matching: find.text('Não Programadas'),
              ),
              findsOneWidget,
            );
            expect(find.text('Tabela'), findsOneWidget);
            expect(find.text('Cards'), findsOneWidget);
            expect(find.text('Calendário'), findsOneWidget);
            expect(find.text('Dashboard'), findsOneWidget);
          }

          if (preset.expectsCommandText) {
            expect(find.text('Atualizar'), findsOneWidget);
            expect(find.text('Filtros'), findsOneWidget);
            expect(find.text('Exportar'), findsOneWidget);
          }

          // Tooltips visuais presentes sem duplicar semântica
          for (final tooltipMsg in const [
            'Situação: Todas',
            'Situação: Abertas',
            'Situação: Concluídas',
            'Programação: Todas',
            'Programação: Programadas',
            'Programação: Não Programadas',
            'Atualizar ATs',
            'Filtros — Abrir painel',
            'Exportar ATs',
          ]) {
            final tooltipFinder = find.byWidgetPredicate(
              (w) =>
                  w is Tooltip &&
                  w.message == tooltipMsg &&
                  w.excludeFromSemantics == true,
            );
            expect(
              tooltipFinder,
              findsOneWidget,
              reason: 'Tooltip "$tooltipMsg" em ${preset.label}',
            );
          }

          // 3. Um único nome acessível por controle e zero botões sem nome nos 6 filtros
          final sitButtons = _collectButtonNodes(sitGroupNode);
          final progButtons = _collectButtonNodes(progGroupNode);
          expect(sitButtons.length, equals(3));
          expect(progButtons.length, equals(3));

          final sitLabels =
              sitButtons.map((n) => n.getSemanticsData().label).toList();
          final progLabels =
              progButtons.map((n) => n.getSemanticsData().label).toList();
          expect(
            sitLabels,
            equals([
              'Situação: Todas',
              'Situação: Abertas',
              'Situação: Concluídas',
            ]),
          );
          expect(
            progLabels,
            equals([
              'Programação: Todas',
              'Programação: Programadas',
              'Programação: Não Programadas',
            ]),
          );

          // Nenhuma duplicação de nome nem tooltip duplicado nos 6 filtros
          for (final node in [...sitButtons, ...progButtons]) {
            final data = node.getSemanticsData();
            expect(data.label, isNotEmpty);
            expect(data.label.contains('\n'), isFalse);
            expect(data.tooltip, isEmpty);
            expect(_hasFlag(data, SemanticsFlag.isButton), isTrue);
            expect(
              data.flagsCollection.isInMutuallyExclusiveGroup,
              isTrue,
            );
            expect(_hasFlag(data, SemanticsFlag.isFocusable), isTrue);
            expect(data.hasAction(SemanticsAction.tap), isTrue);
          }

          // Estado inicial de seleção
          expect(
            _hasFlag(
              _findButtonNodeByLabel(sitGroupNode, 'Situação: Abertas')
                  .getSemanticsData(),
              SemanticsFlag.isSelected,
            ),
            isTrue,
          );
          expect(
            _hasFlag(
              _findButtonNodeByLabel(sitGroupNode, 'Situação: Todas')
                  .getSemanticsData(),
              SemanticsFlag.isSelected,
            ),
            isFalse,
          );
          expect(
            _hasFlag(
              _findButtonNodeByLabel(sitGroupNode, 'Situação: Concluídas')
                  .getSemanticsData(),
              SemanticsFlag.isSelected,
            ),
            isFalse,
          );
          expect(
            _hasFlag(
              _findButtonNodeByLabel(progGroupNode, 'Programação: Todas')
                  .getSemanticsData(),
              SemanticsFlag.isSelected,
            ),
            isTrue,
          );
          expect(
            _hasFlag(
              _findButtonNodeByLabel(progGroupNode, 'Programação: Programadas')
                  .getSemanticsData(),
              SemanticsFlag.isSelected,
            ),
            isFalse,
          );
          expect(
            _hasFlag(
              _findButtonNodeByLabel(
                progGroupNode,
                'Programação: Não Programadas',
              ).getSemanticsData(),
              SemanticsFlag.isSelected,
            ),
            isFalse,
          );

          // 4. Três comandos: Atualizar, Filtros e Exportar (nome único, ação e expansão)
          final refreshFinder = find.byKey(ATView.refreshButtonKey);
          final filtersFinder = find.byKey(ATView.filtersButtonKey);
          final exportFinder = find.byKey(ATView.exportButtonKey);
          expect(refreshFinder, findsOneWidget);
          expect(filtersFinder, findsOneWidget);
          expect(exportFinder, findsOneWidget);

          final refreshData =
              tester.getSemantics(refreshFinder).getSemanticsData();
          expect(refreshData.label, equals('Atualizar ATs'));
          expect(refreshData.hint, equals('Recarrega lista e indicadores'));
          expect(refreshData.tooltip, isEmpty);
          expect(_hasFlag(refreshData, SemanticsFlag.isButton), isTrue);
          expect(_hasFlag(refreshData, SemanticsFlag.isFocusable), isTrue);
          expect(refreshData.hasAction(SemanticsAction.tap), isTrue);

          final filtersClosedData =
              tester.getSemantics(filtersFinder).getSemanticsData();
          expect(filtersClosedData.label, equals('Filtros'));
          expect(filtersClosedData.hint, equals('Abrir painel'));
          expect(filtersClosedData.tooltip, isEmpty);
          expect(_hasFlag(filtersClosedData, SemanticsFlag.isButton), isTrue);
          expect(
            _hasFlag(filtersClosedData, SemanticsFlag.isFocusable),
            isTrue,
          );
          expect(filtersClosedData.hasAction(SemanticsAction.tap), isTrue);
          expect(
            _hasFlag(filtersClosedData, SemanticsFlag.hasExpandedState),
            isTrue,
          );
          expect(
            _hasFlag(filtersClosedData, SemanticsFlag.isExpanded),
            isFalse,
          );

          final exportData =
              tester.getSemantics(exportFinder).getSemanticsData();
          expect(exportData.label, equals('Exportar ATs'));
          expect(exportData.hint, equals('Abrir opções de exportação'));
          expect(exportData.tooltip, isEmpty);
          expect(_hasFlag(exportData, SemanticsFlag.isButton), isTrue);
          expect(_hasFlag(exportData, SemanticsFlag.isFocusable), isTrue);
          expect(exportData.hasAction(SemanticsAction.tap), isTrue);

          // 5. Toque em Atualizar recarrega os dados
          final callsBeforeRefresh = env.atService.getAllCalls;
          await tester.tap(refreshFinder.hitTestable());
          await tester.pumpAndSettle();
          expect(env.atService.getAllCalls, greaterThan(callsBeforeRefresh));

          // 6. Toque em Filtros abre painel acessível, atualiza expansão e exibe contador perceptível
          expect(find.byKey(ATView.filtersPanelKey), findsNothing);
          await tester.tap(filtersFinder.hitTestable());
          await tester.pumpAndSettle();

          final filtersOpenData =
              tester.getSemantics(filtersFinder).getSemanticsData();
          expect(
            _hasFlag(filtersOpenData, SemanticsFlag.isExpanded),
            isTrue,
          );
          expect(filtersOpenData.hint, equals('Ocultar painel'));

          final panelFinder = find.byKey(ATView.filtersPanelKey);
          expect(panelFinder, findsOneWidget);
          expect(
            tester.getSemantics(panelFinder).getSemanticsData().label,
            equals('Painel de filtros de ATs'),
          );
          expect(
            find.descendant(
              of: panelFinder,
              matching: find.text('Status Sistema'),
            ),
            findsOneWidget,
          );

          // Seleciona Ano (Data Fim) = 2026 para ativar 1 filtro e verificar contador visual + semântico
          final anoDropdown = find.descendant(
            of: panelFinder,
            matching: find.byType(DropdownButtonFormField<int?>),
          );
          await tester.ensureVisible(anoDropdown.first);
          await tester.pumpAndSettle();
          await tester.tap(anoDropdown.first);
          await tester.pumpAndSettle();
          await tester.tap(find.text('2026').hitTestable().last);
          await tester.pumpAndSettle();

          final filtersWithCountData =
              tester.getSemantics(filtersFinder).getSemanticsData();
          expect(filtersWithCountData.label, equals('Filtros (1 ativo)'));
          expect(
            find.descendant(of: filtersFinder, matching: find.text('1')),
            findsOneWidget,
          );

          // Recolhe painel e confirma contador ainda perceptível no cabeçalho
          await tester.tap(filtersFinder.hitTestable());
          await tester.pumpAndSettle();
          expect(find.byKey(ATView.filtersPanelKey), findsNothing);
          final filtersCollapsedCountData =
              tester.getSemantics(filtersFinder).getSemanticsData();
          expect(filtersCollapsedCountData.label, equals('Filtros (1 ativo)'));
          expect(
            _hasFlag(filtersCollapsedCountData, SemanticsFlag.isExpanded),
            isFalse,
          );
          expect(
            find.descendant(of: filtersFinder, matching: find.text('1')),
            findsOneWidget,
          );

          // 7. Foco visível e ativação por teclado (Enter e Space) nos 3 comandos
          final refreshFocusNode = Focus.of(
            tester.element(
              find.descendant(of: refreshFinder, matching: find.byType(Row)),
            ),
          );
          refreshFocusNode.requestFocus();
          await tester.pumpAndSettle();
          expect(refreshFocusNode.hasFocus, isTrue);
          expect(
            _hasFlag(
              tester.getSemantics(refreshFinder).getSemanticsData(),
              SemanticsFlag.isFocused,
            ),
            isTrue,
          );
          final callsBeforeEnterRefresh = env.atService.getAllCalls;
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          expect(
            env.atService.getAllCalls,
            greaterThan(callsBeforeEnterRefresh),
          );

          final filtersElement = tester.element(filtersFinder);
          final filtersFocusNode = Focus.of(
            tester.element(
              find.descendant(of: filtersFinder, matching: find.byType(Row)),
            ),
          );
          filtersFocusNode.requestFocus();
          await tester.pumpAndSettle();
          expect(filtersFocusNode.hasFocus, isTrue);
          expect(
            _hasFlag(
              tester.getSemantics(filtersFinder).getSemanticsData(),
              SemanticsFlag.isFocused,
            ),
            isTrue,
          );

          // Anel de foco visível no ancestral DecoratedBox e borda de foco no OutlinedButton
          final filtersBtnWidget =
              tester.widget<OutlinedButton>(filtersFinder);
          final focusedSide =
              filtersBtnWidget.style?.side?.resolve({WidgetState.focused});
          expect(focusedSide?.color, equals(TFPrimitiveColors.blue700));
          expect(focusedSide?.width, greaterThanOrEqualTo(2.0));

          final focusRingBox = find.ancestor(
            of: filtersFinder,
            matching: find.byWidgetPredicate(
              (w) =>
                  w is DecoratedBox &&
                  w.decoration is BoxDecoration &&
                  ((w.decoration as BoxDecoration).boxShadow?.isNotEmpty ??
                      false),
            ),
          );
          expect(focusRingBox, findsOneWidget);

          // Enter abre o painel de filtros
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          expect(find.byKey(ATView.filtersPanelKey), findsOneWidget);

          // Space fecha o painel de filtros
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pumpAndSettle();
          expect(find.byKey(ATView.filtersPanelKey), findsNothing);

          // Confirma zero overflow em ATView antes de abrir diálogo externo de exportação
          expect(
            env.overflowErrors,
            isEmpty,
            reason:
                'Sem overflow em ${preset.label}: ${env.overflowErrors.join('; ')}',
          );

          // Exportar abre o diálogo de exportação via Space
          final exportFocusNode = Focus.of(
            tester.element(
              find.descendant(of: exportFinder, matching: find.byType(Row)),
            ),
          );
          exportFocusNode.requestFocus();
          await tester.pumpAndSettle();
          expect(exportFocusNode.hasFocus, isTrue);
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pumpAndSettle();
          expect(find.text('Exportar ATs'), findsOneWidget);
          Navigator.of(filtersElement).pop();
          await tester.pumpAndSettle();
            expect(find.text('Exportar ATs'), findsNothing);

            expect(tester.takeException(), isNull);
          } finally {
            semantics.dispose();
          }
        },
      );
    }

    testWidgets(
      'Teclado (Enter e Space) e foco visível nos segmentos de Situação e Programação',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          final env = await _pumpATView(
            tester,
            size: const Size(390, 844),
            textScale: 1.6,
            theme: TaskFlowTheme.light(),
            initialViewMode: 'dashboard',
          );

        final concluidasFinder = find.bySemanticsLabel('Situação: Concluídas');
        final programadasFinder =
            find.bySemanticsLabel('Programação: Programadas');
        expect(concluidasFinder, findsOneWidget);
        expect(programadasFinder, findsOneWidget);

        // Foco no segmento Concluídas + ativação com Enter
        final concluidasIcon = find.descendant(
          of: find.byKey(ATView.situationFilterGroupKey),
          matching: find.byIcon(Icons.check_circle),
        );
        final concluidasFocus = Focus.of(tester.element(concluidasIcon));
        concluidasFocus.requestFocus();
        await tester.pumpAndSettle();
        expect(concluidasFocus.hasFocus, isTrue);

        // Confirma foco visível no estilo do SegmentedButton e no DecoratedBox do segmento
        final sitSegmented = tester.widget<SegmentedButton<String>>(
          find.descendant(
            of: find.byKey(ATView.situationFilterGroupKey),
            matching: find.byType(SegmentedButton<String>),
          ),
        );
        expect(
          sitSegmented.style?.overlayColor?.resolve({WidgetState.focused}),
          isNotNull,
        );
        expect(
          find.ancestor(
            of: concluidasIcon,
            matching: find.byWidgetPredicate(
              (w) =>
                  w is DecoratedBox &&
                  w.decoration is BoxDecoration &&
                  ((w.decoration as BoxDecoration).boxShadow?.isNotEmpty ??
                      false),
            ),
          ),
          findsOneWidget,
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();

        final dashAfterConcluidas =
            tester.widget<AtsDashboardView>(find.byType(AtsDashboardView));
          expect(
            dashAfterConcluidas.ats.map((a) => a.id).toList(),
            unorderedEquals(['at-54', 'at-55']),
          );
          expect(find.text('Situação · Concluídas'), findsOneWidget);
          expect(
            _hasFlag(
              _findButtonNodeByLabel(
                tester.getSemantics(find.byKey(ATView.situationFilterGroupKey)),
                'Situação: Concluídas',
              ).getSemanticsData(),
              SemanticsFlag.isSelected,
            ),
            isTrue,
          );

          // Volta para Abertas via Space
          final abertasIcon = find.descendant(
            of: find.byKey(ATView.situationFilterGroupKey),
            matching: find.byIcon(Icons.hourglass_empty),
          );
          final abertasFocus = Focus.of(tester.element(abertasIcon));
          abertasFocus.requestFocus();
          await tester.pumpAndSettle();
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pumpAndSettle();
          expect(
            _hasFlag(
              _findButtonNodeByLabel(
                tester.getSemantics(find.byKey(ATView.situationFilterGroupKey)),
                'Situação: Abertas',
              ).getSemanticsData(),
              SemanticsFlag.isSelected,
            ),
            isTrue,
          );

          // Seleciona Programadas via Space -> resulta exatamente em at-1 e at-12
          final progIcon = find.descendant(
            of: find.byKey(ATView.programmingFilterGroupKey),
            matching: find.byIcon(Icons.event_available),
          );
          final progFocus = Focus.of(tester.element(progIcon));
          progFocus.requestFocus();
          await tester.pumpAndSettle();
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pumpAndSettle();

          final dashAfterProg =
              tester.widget<AtsDashboardView>(find.byType(AtsDashboardView));
          expect(
            dashAfterProg.ats.map((a) => a.id).toList(),
            unorderedEquals(['at-1', 'at-12']),
          );
          expect(find.text('Programação · Programadas'), findsOneWidget);
          expect(
            _hasFlag(
              _findButtonNodeByLabel(
                tester
                    .getSemantics(find.byKey(ATView.programmingFilterGroupKey)),
                'Programação: Programadas',
              ).getSemanticsData(),
              SemanticsFlag.isSelected,
            ),
            isTrue,
          );
          expect(env.overflowErrors, isEmpty);
          expect(tester.takeException(), isNull);
        } finally {
          semantics.dispose();
        }
      },
    );
  });

  group('ATView Tema Claro — Resposta dos filtros em Dashboard, Tabela e Cards',
      () {
    for (final viewMode in const ['dashboard', 'tabela', 'cards']) {
      for (final preset in _presetsClaro) {
        testWidgets(
          'Toque em Concluídas e Programadas entrega as 2 ATs esperadas em $viewMode (${preset.label})',
          (tester) async {
            final semantics = tester.ensureSemantics();
            try {
              final env = await _pumpATView(
                tester,
                size: preset.size,
                textScale: preset.textScale,
                theme: TaskFlowTheme.light(),
                initialViewMode: viewMode,
              );

            // 1. Toque em Situação: Concluídas -> at-54 e at-55 (2 ATs)
            final concluidasBtn =
                find.bySemanticsLabel('Situação: Concluídas').hitTestable();
            expect(concluidasBtn, findsOneWidget);
            await tester.tap(concluidasBtn);
            await tester.pumpAndSettle();

            if (viewMode == 'dashboard') {
              final dash = tester
                  .widget<AtsDashboardView>(find.byType(AtsDashboardView));
              expect(
                dash.ats.map((a) => a.id).toList(),
                unorderedEquals(['at-54', 'at-55']),
              );
            } else if (viewMode == 'tabela') {
              final table = tester.widget<DataTable>(find.byType(DataTable));
              expect(table.rows.length, equals(2));
              expect(find.text('2 ATs'), findsOneWidget);
              expect(find.text('AT-EXEMPLO-54'), findsOneWidget);
              expect(find.text('AT-EXEMPLO-55'), findsOneWidget);
            } else {
              expect(find.text('2 ATs'), findsOneWidget);
              final listView =
                  tester.widget<ListView>(find.byType(ListView).first);
              expect(listView.childrenDelegate.estimatedChildCount, equals(2));
              expect(find.text('AT AT-EXEMPLO-54'), findsOneWidget);
              await tester.scrollUntilVisible(
                find.text('AT AT-EXEMPLO-55'),
                200,
                scrollable: find.descendant(
                  of: find.byType(ListView).first,
                  matching: find.byType(Scrollable),
                ),
              );
              expect(find.text('AT AT-EXEMPLO-55'), findsOneWidget);
            }

            // 2. Volta para Situação: Abertas e toca em Programação: Programadas -> at-1 e at-12 (2 ATs)
            await tester
                .tap(find.bySemanticsLabel('Situação: Abertas').hitTestable());
            await tester.pumpAndSettle();

            await tester.tap(
              find.bySemanticsLabel('Programação: Programadas').hitTestable(),
            );
            await tester.pumpAndSettle();

            if (viewMode == 'dashboard') {
              final dash = tester
                  .widget<AtsDashboardView>(find.byType(AtsDashboardView));
              expect(
                dash.ats.map((a) => a.id).toList(),
                unorderedEquals(['at-1', 'at-12']),
              );
            } else if (viewMode == 'tabela') {
              final table = tester.widget<DataTable>(find.byType(DataTable));
              expect(table.rows.length, equals(2));
              expect(find.text('2 ATs'), findsOneWidget);
              expect(find.text('AT-EXEMPLO-1'), findsOneWidget);
              expect(find.text('AT-EXEMPLO-12'), findsOneWidget);
            } else {
              expect(find.text('2 ATs'), findsOneWidget);
              final listView =
                  tester.widget<ListView>(find.byType(ListView).first);
              expect(listView.childrenDelegate.estimatedChildCount, equals(2));
              expect(find.text('AT AT-EXEMPLO-1'), findsOneWidget);
              await tester.scrollUntilVisible(
                find.text('AT AT-EXEMPLO-12'),
                200,
                scrollable: find.descendant(
                  of: find.byType(ListView).first,
                  matching: find.byType(Scrollable),
                ),
              );
              expect(find.text('AT AT-EXEMPLO-12'), findsOneWidget);
            }

            // 3. Testa Programação: Não Programadas e Situação: Todas sem overflow
            await tester.tap(
              find
                  .bySemanticsLabel('Programação: Não Programadas')
                  .hitTestable(),
            );
            await tester.pumpAndSettle();
            if (viewMode == 'dashboard') {
              final dash = tester
                  .widget<AtsDashboardView>(find.byType(AtsDashboardView));
              expect(dash.ats.length, equals(51));
            } else {
              expect(find.text('51 ATs'), findsOneWidget);
            }

            await tester
                .tap(find.bySemanticsLabel('Programação: Todas').hitTestable());
            await tester.pumpAndSettle();
            await tester
                .tap(find.bySemanticsLabel('Situação: Todas').hitTestable());
            await tester.pumpAndSettle();
            if (viewMode == 'dashboard') {
              final dash = tester
                  .widget<AtsDashboardView>(find.byType(AtsDashboardView));
              expect(dash.ats.length, equals(55));
            } else {
              expect(find.text('55 ATs'), findsOneWidget);
            }

              expect(
                env.overflowErrors,
                isEmpty,
                reason:
                    'Sem overflow em $viewMode (${preset.label}): ${env.overflowErrors.join('; ')}',
              );
              expect(tester.takeException(), isNull);
            } finally {
              semantics.dispose();
            }
          },
        );
      }
    }
  });

  group('Paridade de Escuro e AXIA — Comportamento original preservado', () {
    for (final entry in <String, ThemeData>{
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    }.entries) {
      testWidgets(
        'Tema ${entry.key} mantém cabeçalho original sem overrides do Tema Claro',
        (tester) async {
          await _pumpATView(
            tester,
            size: const Size(1440, 900),
            textScale: 1.0,
            theme: entry.value,
            initialViewMode: 'tabela',
          );

          expect(find.byKey(ATView.situationFilterGroupKey), findsNothing);
          expect(find.byKey(ATView.programmingFilterGroupKey), findsNothing);
          expect(find.byKey(ATView.refreshButtonKey), findsNothing);
          expect(find.byKey(ATView.filtersButtonKey), findsNothing);
          expect(find.byKey(ATView.exportButtonKey), findsNothing);

          expect(find.text('ATs'), findsOneWidget);
          expect(find.text('Abertas'), findsOneWidget);
          expect(find.text('Concluídas'), findsOneWidget);
          expect(find.text('Programadas'), findsOneWidget);
          expect(find.text('Não Programadas'), findsOneWidget);
          expect(find.text('Atualizar'), findsOneWidget);
          expect(find.text('Filtros'), findsOneWidget);
          expect(find.text('Exportar'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}
