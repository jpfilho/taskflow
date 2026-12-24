import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/si.dart';
import 'package:task2026/models/status.dart';
import 'package:task2026/services/si_service.dart';
import 'package:task2026/services/status_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/si_dashboard_view.dart';
import 'package:task2026/widgets/si_view.dart';

import '../helpers/real_font_loader.dart';

class _ViewportCase {
  final String label;
  final Size size;
  final double textScale;
  final bool isCompact;

  const _ViewportCase({
    required this.label,
    required this.size,
    required this.textScale,
    required this.isCompact,
  });
}

const List<_ViewportCase> _claroViewports = [
  _ViewportCase(
    label: '320x640/200%',
    size: Size(320, 640),
    textScale: 2.0,
    isCompact: true,
  ),
  _ViewportCase(
    label: '390x844/160%',
    size: Size(390, 844),
    textScale: 1.6,
    isCompact: true,
  ),
  _ViewportCase(
    label: '768x1024/160%',
    size: Size(768, 1024),
    textScale: 1.6,
    isCompact: true,
  ),
  _ViewportCase(
    label: '1440x900/100%',
    size: Size(1440, 900),
    textScale: 1.0,
    isCompact: false,
  ),
];

const List<(String mode, String label)> _coveredModes = [
  ('dashboard', 'Dashboard'),
  ('tabela', 'Tabela'),
  ('cards', 'Cards'),
];

List<SI> _buildFixtureSIs() {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  return [
    SI(
      id: 'si-1',
      solicitacao: 'SI-FICT-001',
      tipo: 'T5',
      textoBreve:
          'Manutenção preventiva fictícia no disjuntor principal da baia 04',
      local: 'SE ALFA 230KV',
      localInstalacao: 'SE-ALFA-230KV-BAIA-04-DJ01',
      atribAT: 'AT-FICT-901',
      criadoPor: 'Ana Ficticia',
      cen: 'CEN1',
      cntrTrab: 'MNSE.ALF',
      statusSistema: 'CAPC',
      statusUsuario: 'APRV',
      dataCriacao: today.subtract(const Duration(days: 15)),
      dataInicio: today.add(const Duration(days: 2)),
      horaInicio: '08:30:00',
      dataFim: today.add(const Duration(days: 5)),
      horaFim: '17:45:00',
      dataImportacao: today.subtract(const Duration(days: 10)),
    ),
    SI(
      id: 'si-2',
      solicitacao: 'SI-FICT-002',
      tipo: 'T1',
      textoBreve:
          'Revisão fictícia do circuito de proteção com seccionadora auxiliar',
      local: 'SE BETA 500KV',
      localInstalacao: 'SE-BETA-500KV-SETOR-SUL-SC02',
      atribAT: 'AT-FICT-902',
      criadoPor: 'Carlos Exemplo',
      cen: 'CEN2',
      cntrTrab: 'MNSE.BET',
      statusSistema: 'CRI.',
      statusUsuario: 'CRSI',
      dataCriacao: today.subtract(const Duration(days: 20)),
      dataInicio: today.subtract(const Duration(days: 12)),
      horaInicio: '07:00:00',
      dataFim: today.subtract(const Duration(days: 3)),
      horaFim: '16:15:00',
      dataImportacao: today.subtract(const Duration(days: 18)),
    ),
    SI(
      id: 'si-3',
      solicitacao: 'SI-FICT-003',
      tipo: 'T7',
      textoBreve:
          'Verificação final fictícia concluída no transformador auxiliar',
      local: 'SE GAMA 138KV',
      localInstalacao: 'SE-GAMA-138KV-TR01',
      atribAT: 'AT-FICT-903',
      criadoPor: 'Marina Modelo',
      cen: 'CEN3',
      cntrTrab: 'MNSE.GAM',
      statusSistema: 'ENCE',
      statusUsuario: 'CONC',
      dataCriacao: today.subtract(const Duration(days: 40)),
      dataInicio: today.subtract(const Duration(days: 30)),
      horaInicio: '09:00:00',
      dataFim: today.subtract(const Duration(days: 25)),
      horaFim: '18:00:00',
      dataImportacao: today.subtract(const Duration(days: 24)),
    ),
    SI(
      id: 'si-4',
      solicitacao: 'SI-FICT-004',
      tipo: 'T5',
      textoBreve: 'Inspeção fictícia de barramento principal em subestação',
      local: 'SE ALFA 230KV',
      localInstalacao: 'SE-ALFA-230KV-BARR-01',
      atribAT: 'AT-FICT-904',
      criadoPor: 'Ana Ficticia',
      cen: 'CEN1',
      cntrTrab: 'MNSE.ALF',
      statusSistema: 'LIBE',
      statusUsuario: 'ABER',
      dataCriacao: today.subtract(const Duration(days: 5)),
      dataInicio: today.add(const Duration(days: 1)),
      horaInicio: '08:00:00',
      dataFim: today.add(const Duration(days: 10)),
      horaFim: '17:00:00',
      dataImportacao: today.subtract(const Duration(days: 4)),
    ),
  ];
}

List<Map<String, dynamic>> _buildFixtureProgramadas(List<SI> sis) {
  final si1 = sis[0];
  return [
    {
      'vinculo_id': 'vinc-1',
      'vinculado_em': DateTime(2026, 3, 4),
      'si': si1,
      'tarefa': {
        'id': 'task-1',
        'tarefa': 'Inspeção de Disjuntor Baia 04 - Equipe Norte',
        'status': 'PROG',
        'data_inicio': '2026-12-07T08:30:00',
        'data_fim': '2099-12-10T17:45:00',
      },
    },
  ];
}

List<Status> _buildFixtureStatuses() => [
      Status(
        id: 'st-prog',
        codigo: 'PROG',
        status: 'Programada',
        cor: '#2196F3',
      ),
      Status(
        id: 'st-anda',
        codigo: 'ANDA',
        status: 'Em Andamento',
        cor: '#FF9800',
      ),
      Status(
        id: 'st-pend',
        codigo: 'PEND',
        status: 'Pendente',
        cor: '#9E9E9E',
      ),
    ];

class _FakeSIService implements SIService {
  final List<SI> sis;
  final List<Map<String, dynamic>> programadas;

  int getAllSIsCalls = 0;
  int contarSIsCalls = 0;
  int importCalls = 0;
  int vincularCalls = 0;

  _FakeSIService({required this.sis, required this.programadas});

  List<SI> _applyFilters({
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) {
    return sis.where((si) {
      if (filtroStatus != null && filtroStatus.isNotEmpty) {
        if (!filtroStatus.contains(si.statusSistema)) return false;
      }
      if (filtroLocal != null && filtroLocal.isNotEmpty) {
        final loc = (si.local ?? si.localInstalacao ?? '').toLowerCase();
        if (!filtroLocal.any((f) => loc.contains(f.toLowerCase()))) {
          return false;
        }
      }
      if (filtroStatusUsuario != null && filtroStatusUsuario.isNotEmpty) {
        if (!filtroStatusUsuario.contains(si.statusUsuario)) return false;
      }
      if (dataInicio != null &&
          (si.dataInicio == null || si.dataInicio!.isBefore(dataInicio))) {
        return false;
      }
      if (dataFim != null &&
          (si.dataFim == null || si.dataFim!.isAfter(dataFim))) {
        return false;
      }
      return true;
    }).toList();
  }

  int _compareNullableDate(DateTime? a, DateTime? b) {
    if (a == null && b == null) return 0;
    if (a == null) return 1;
    if (b == null) return -1;
    return a.compareTo(b);
  }

  @override
  Future<List<SI>> getAllSIs({
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
    int? limit,
    int? offset,
    String? orderBy,
    bool ascending = false,
  }) async {
    getAllSIsCalls++;
    final filtered = _applyFilters(
      filtroStatus: filtroStatus,
      filtroLocal: filtroLocal,
      filtroStatusUsuario: filtroStatusUsuario,
      dataInicio: dataInicio,
      dataFim: dataFim,
    );

    filtered.sort((a, b) {
      final cmp = orderBy == 'solicitacao'
          ? a.solicitacao.compareTo(b.solicitacao)
          : _compareNullableDate(a.dataInicio, b.dataInicio);
      return ascending ? cmp : -cmp;
    });

    final start = offset ?? 0;
    if (start >= filtered.length) return [];
    final end = limit != null
        ? (start + limit).clamp(0, filtered.length)
        : filtered.length;
    return filtered.sublist(start, end);
  }

  @override
  Future<int> contarSIs({
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
  }) async {
    contarSIsCalls++;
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
    return {
      'status': sis
          .map((s) => s.statusSistema)
          .whereType<String>()
          .toSet()
          .toList()
        ..sort(),
      'local': sis
          .map((s) => s.local ?? s.localInstalacao)
          .whereType<String>()
          .toSet()
          .toList()
        ..sort(),
      'statusUsuario': sis
          .map((s) => s.statusUsuario)
          .whereType<String>()
          .toSet()
          .toList()
        ..sort(),
    };
  }

  @override
  Future<List<Map<String, dynamic>>> getSIsProgramadas() async => programadas;

  @override
  Future<List<SI>> getAllSIsSemPaginacao() async => List<SI>.from(sis);

  @override
  Future<SI?> getSIById(String id) async {
    for (final s in sis) {
      if (s.id == id) return s;
    }
    return null;
  }

  @override
  Future<SI?> getSIPorSolicitacao(String solicitacao) async {
    for (final s in sis) {
      if (s.solicitacao == solicitacao) return s;
    }
    return null;
  }

  @override
  Future<SI> criarSIManual(String solicitacao) async =>
      SI(id: 'manual', solicitacao: solicitacao);

  @override
  Future<Map<String, dynamic>> importarSIsDoCSV(String csvContent) async {
    importCalls++;
    return {
      'sucesso': false,
      'erro': 'Importação desabilitada em teste',
    };
  }

  @override
  Future<void> vincularSITarefa(String taskId, String siId) async {
    vincularCalls++;
  }

  @override
  Future<void> desvincularSITarefa(String taskId, String siId) async {}

  @override
  Future<Map<String, int>> contarSIsPorTarefas(List<String> taskIds) async =>
      {};

  @override
  Future<List<SI>> buscarSIs({
    required String termo,
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
    DateTime? dataInicio,
    DateTime? dataFim,
    String? orderBy,
    bool ascending = false,
  }) async {
    final needle = termo.toLowerCase();
    return _applyFilters(
      filtroStatus: filtroStatus,
      filtroLocal: filtroLocal,
      filtroStatusUsuario: filtroStatusUsuario,
      dataInicio: dataInicio,
      dataFim: dataFim,
    ).where((item) {
      return item.solicitacao.toLowerCase().contains(needle) ||
          (item.textoBreve ?? '').toLowerCase().contains(needle) ||
          (item.local ?? '').toLowerCase().contains(needle) ||
          (item.localInstalacao ?? '').toLowerCase().contains(needle);
    }).toList();
  }

  @override
  Future<List<SI>> getSIsPorTarefa(
    String taskId, {
    bool propagarErro = false,
  }) async =>
      [];

  @override
  Future<List<String>> getTarefasPorSI(String siId) async => [];
}

class _FakeStatusService implements StatusService {
  final _controller = StreamController<String>.broadcast();
  final List<Status> statuses;

  _FakeStatusService(this.statuses);

  @override
  Stream<String> get statusChangeStream => _controller.stream;

  @override
  Future<List<Status>> getAllStatus() async => statuses;

  @override
  Future<Status?> getStatusById(String id) async => null;

  @override
  Future<Status?> getStatusByCodigo(String codigo) async {
    for (final s in statuses) {
      if (s.codigo == codigo) return s;
    }
    return null;
  }

  @override
  Future<Status?> createStatus(Status status) async => status;

  @override
  Future<Status?> updateStatus(String id, Status status) async => status;

  @override
  Future<bool> deleteStatus(String id) async => true;

  @override
  Future<List<Status>> filterStatus({String? codigo, String? status}) async =>
      statuses;

  @override
  Future<List<Status>> searchStatus(String query) async => statuses;

  @override
  void notifyAllStatusChanged() => _controller.add('all');

  @override
  void notifyStatusChanged(String statusId) => _controller.add(statusId);

  @override
  void dispose() => _controller.close();
}

void _configureViewport(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> _pumpSIView(
  WidgetTester tester, {
  required ThemeData theme,
  required Size size,
  required double textScale,
  required _FakeSIService siService,
  required _FakeStatusService statusService,
  required String initialMode,
  bool canEditTasks = false,
  Set<String>? initialFiltroStatus,
  Set<String>? initialFiltroLocal,
  bool initialFiltrosVisiveis = false,
  Key? viewKey,
}) async {
  _configureViewport(tester, size);
  await tester.pumpWidget(
    MaterialApp(
      key: viewKey ?? UniqueKey(),
      theme: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
      ),
      debugShowCheckedModeBanner: false,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      home: SIView(
        siService: siService,
        statusService: statusService,
        initialModoVisualizacao: initialMode,
        canEditTasksOverride: canEditTasks,
        enableFilterCache: false,
        initialFiltroStatus: initialFiltroStatus,
        initialFiltroLocal: initialFiltroLocal,
        initialFiltrosVisiveis: initialFiltrosVisiveis,
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

List<SemanticsNode> _collectButtonSemantics(SemanticsNode root) {
  final buttons = <SemanticsNode>[];
  void visit(SemanticsNode node) {
    node.visitChildren((child) {
      final data = child.getSemanticsData();
      if (data.hasFlag(SemanticsFlag.isButton)) {
        buttons.add(child);
      } else {
        visit(child);
      }
      return true;
    });
  }

  visit(root);
  return buttons;
}

FocusNode _focusControl(WidgetTester tester, Finder controlFinder) {
  expect(controlFinder, findsWidgets);
  final root = controlFinder.first;
  final candidates = find.descendant(
    of: root,
    matching: find.byWidgetPredicate(
      (w) => w is Text || w is Icon || w is Padding,
    ),
    matchRoot: true,
  );
  FocusNode? found;
  for (final element in candidates.evaluate()) {
    final node = Focus.maybeOf(element);
    if (node != null && node.canRequestFocus) {
      found = node;
      break;
    }
  }
  expect(
    found,
    isNotNull,
    reason: 'FocusNode não encontrado para $controlFinder',
  );
  found!.requestFocus();
  return found;
}

void _expectSingleCleanButtonSemantics(
  SemanticsNode node, {
  required String expectedLabel,
  bool? expectedExpanded,
  bool? expectedSelected,
  bool requireTapHint = false,
}) {
  final data = node.getSemanticsData();
  expect(data.hasFlag(SemanticsFlag.isButton), isTrue);
  expect(data.hasFlag(SemanticsFlag.isFocusable), isTrue);
  expect(data.hasAction(SemanticsAction.tap), isTrue);
  expect(data.label, expectedLabel);
  expect(
    data.label.contains('\n'),
    isFalse,
    reason: 'Nome acessível não deve conter rótulos concatenados/duplicados: ${data.label}',
  );
  expect(
    data.tooltip,
    isEmpty,
    reason: 'Tooltip não deve duplicar o nome acessível na árvore semântica.',
  );
  if (requireTapHint) {
    final hints = (data.customSemanticsActionIds ?? const <int>[])
        .map(CustomSemanticsAction.getAction)
        .whereType<CustomSemanticsAction>()
        .where((action) => action.action == SemanticsAction.tap)
        .map((action) => action.hint?.trim() ?? '');
    expect(
      hints.where((hint) => hint.isNotEmpty),
      isNotEmpty,
      reason: 'Controle "$expectedLabel" deve fornecer indicação de ação por toque.',
    );
  }
  if (expectedExpanded != null) {
    expect(data.hasFlag(SemanticsFlag.hasExpandedState), isTrue);
    expect(data.hasFlag(SemanticsFlag.isExpanded), expectedExpanded);
  }
  if (expectedSelected != null) {
    expect(data.hasFlag(SemanticsFlag.isSelected), expectedSelected);
  }
}

void _expectVisibleFocusStyle(WidgetTester tester, Key buttonKey) {
  final button = tester.widget<ButtonStyleButton>(find.byKey(buttonKey));
  final style = button.style;
  expect(style, isNotNull);
  final focusedSide = style!.side?.resolve({WidgetState.focused});
  expect(focusedSide, isNotNull);
  expect(focusedSide!.width, greaterThanOrEqualTo(2.0));
  expect(focusedSide.color.a, greaterThan(0));
  final focusedOverlay = style.overlayColor?.resolve({WidgetState.focused});
  expect(focusedOverlay, isNotNull);
  expect(focusedOverlay!.a, greaterThan(0));
}

Future<void> _expectTouchTooltipWithoutAction(
  WidgetTester tester, {
  required Finder target,
  required String expectedMessage,
}) async {
  final beforeCount = find.text(expectedMessage).evaluate().length;
  await tester.longPress(target);
  await tester.pump(const Duration(milliseconds: 200));
  expect(
    find.text(expectedMessage).evaluate().length,
    beforeCount + 1,
    reason: 'Toque longo deve exibir indicação visual "$expectedMessage".',
  );
  await tester.pump(const Duration(seconds: 3));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
    await loadRealTestFonts();
  });

  group('Contrato do nome acessível de Filtros', () {
    test('anuncia contagem de filtros ativos e ação de abrir/fechar sem duplicação', () {
      expect(
        SIView.buildFiltersAccessibleLabel(
          activeFiltersCount: 0,
          isPanelOpen: false,
        ),
        'Filtros, nenhum filtro ativo, abrir painel',
      );
      expect(
        SIView.buildFiltersAccessibleLabel(
          activeFiltersCount: 0,
          isPanelOpen: true,
        ),
        'Filtros, nenhum filtro ativo, fechar painel',
      );
      expect(
        SIView.buildFiltersAccessibleLabel(
          activeFiltersCount: 1,
          isPanelOpen: false,
        ),
        'Filtros, 1 filtro ativo, abrir painel',
      );
      expect(
        SIView.buildFiltersAccessibleLabel(
          activeFiltersCount: 1,
          isPanelOpen: true,
        ),
        'Filtros, 1 filtro ativo, fechar painel',
      );
      expect(
        SIView.buildFiltersAccessibleLabel(
          activeFiltersCount: 3,
          isPanelOpen: false,
        ),
        'Filtros, 3 filtros ativos, abrir painel',
      );
      expect(
        SIView.buildFiltersAccessibleLabel(
          activeFiltersCount: 3,
          isPanelOpen: true,
        ),
        'Filtros, 3 filtros ativos, fechar painel',
      );
    });
  });

  group('Cabeçalho acessível de SIs no Claro — 4 viewports x Dashboard, Tabela e Cards', () {
    for (final vp in _claroViewports) {
      for (final (mode, modeLabel) in _coveredModes) {
        testWidgets(
          'Valida nomes, grupos, toque, foco, Enter/Space e estados em $modeLabel (${vp.label})',
          (tester) async {
            final semanticsHandle = tester.ensureSemantics();
            try {
              final sis = _buildFixtureSIs();
              final siService = _FakeSIService(
                sis: sis,
                programadas: _buildFixtureProgramadas(sis),
              );
              final statusService = _FakeStatusService(_buildFixtureStatuses());
              addTearDown(statusService.dispose);

              await _pumpSIView(
                tester,
                theme: TaskFlowTheme.light(),
                size: vp.size,
                textScale: vp.textScale,
                siService: siService,
                statusService: statusService,
                initialMode: mode,
                canEditTasks: false,
              );

              // Confirma o modo renderizado
              if (mode == 'dashboard') {
                expect(find.byType(SiDashboardView), findsOneWidget);
              } else if (mode == 'tabela') {
                expect(find.byKey(SIView.dataTableKey), findsOneWidget);
              } else {
                expect(find.byKey(SIView.cardsListKey), findsOneWidget);
              }

              // 1. Grupo Situação preservado, legível e com estado de seleção
              final situationGroup =
                  tester.getSemantics(find.byKey(SIView.situationGroupKey));
              expect(situationGroup.getSemanticsData().label, 'Situação das SIs');
              final situationButtons = _collectButtonSemantics(situationGroup);
              expect(situationButtons.length, 3);
              _expectSingleCleanButtonSemantics(
                situationButtons[0],
                expectedLabel: 'Abertas',
                expectedSelected: true,
              );
              _expectSingleCleanButtonSemantics(
                situationButtons[1],
                expectedLabel: 'Concluídas',
                expectedSelected: false,
              );
              _expectSingleCleanButtonSemantics(
                situationButtons[2],
                expectedLabel: 'Todas',
                expectedSelected: false,
              );

              // 2. Grupo Modo de visualização com relação ao grupo e seleção no desktop
              final viewModeGroup =
                  tester.getSemantics(find.byKey(SIView.viewModeGroupKey));
              expect(viewModeGroup.getSemanticsData().label, 'Modo de visualização');
              final viewModeButtons = _collectButtonSemantics(viewModeGroup);
              if (vp.isCompact) {
                expect(viewModeButtons.length, 1);
                expect(viewModeButtons.first.getSemanticsData().label, modeLabel);
              } else {
                expect(viewModeButtons.length, 4);
                const expectedModes = ['Tabela', 'Cards', 'Calendário', 'Dashboard'];
                for (var i = 0; i < expectedModes.length; i++) {
                  _expectSingleCleanButtonSemantics(
                    viewModeButtons[i],
                    expectedLabel: expectedModes[i],
                    expectedSelected: expectedModes[i] == modeLabel,
                  );
                }
              }

              // 3. Grupo Ações de SIs: ordem, um único nome por controle, sem duplicação e com ação de toque
              final commandsGroup =
                  tester.getSemantics(find.byKey(SIView.commandsGroupKey));
              expect(commandsGroup.getSemanticsData().label, 'Ações de SIs');
              final commandButtons = _collectButtonSemantics(commandsGroup);
              expect(commandButtons.length, 4);

              _expectSingleCleanButtonSemantics(
                commandButtons[0],
                expectedLabel: 'Importar CSV',
                requireTapHint: true,
              );
              _expectSingleCleanButtonSemantics(
                commandButtons[1],
                expectedLabel: 'Atualizar',
                requireTapHint: true,
              );
              _expectSingleCleanButtonSemantics(
                commandButtons[2],
                expectedLabel: 'Filtros, nenhum filtro ativo, abrir painel',
                expectedExpanded: false,
                requireTapHint: true,
              );
              _expectSingleCleanButtonSemantics(
                commandButtons[3],
                expectedLabel: 'Exportar',
                requireTapHint: true,
              );

              // Rótulos visíveis do desktop preservados / alvo de toque no compacto
              if (vp.isCompact) {
                for (final key in const [
                  SIView.importCsvButtonKey,
                  SIView.refreshButtonKey,
                  SIView.filtersButtonKey,
                  SIView.exportButtonKey,
                ]) {
                  final rect = tester.getRect(find.byKey(key));
                  expect(rect.width, greaterThanOrEqualTo(44.0));
                  expect(rect.height, greaterThanOrEqualTo(44.0));
                }
              } else {
                expect(find.text('Importar CSV'), findsOneWidget);
                expect(find.text('Atualizar'), findsOneWidget);
                expect(find.text('Filtros'), findsOneWidget);
                expect(find.text('Exportar'), findsOneWidget);
              }

              // 4. Indicação de ação por toque (long-press tooltip) sem importar nem exportar
              await _expectTouchTooltipWithoutAction(
                tester,
                target: find.byKey(SIView.importCsvButtonKey),
                expectedMessage: 'Importar CSV',
              );
              await _expectTouchTooltipWithoutAction(
                tester,
                target: find.byKey(SIView.exportButtonKey),
                expectedMessage: 'Exportar',
              );
              await _expectTouchTooltipWithoutAction(
                tester,
                target: find.byKey(SIView.filtersButtonKey),
                expectedMessage: 'Filtros, nenhum filtro ativo, abrir painel',
              );
              expect(siService.importCalls, 0);
              expect(find.byKey(SIView.filtersPanelKey), findsNothing);

              // 5. Toque (tap) para abrir/fechar painel de filtros e atualizar com fixtures
              await tester.tap(find.byKey(SIView.filtersButtonKey));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
              expect(find.byKey(SIView.filtersPanelKey), findsOneWidget);
              _expectSingleCleanButtonSemantics(
                tester.getSemantics(find.byKey(SIView.filtersButtonKey)),
                expectedLabel: 'Filtros, nenhum filtro ativo, fechar painel',
                expectedExpanded: true,
                requireTapHint: true,
              );

              await tester.tap(find.byKey(SIView.filtersButtonKey));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
              expect(find.byKey(SIView.filtersPanelKey), findsNothing);
              _expectSingleCleanButtonSemantics(
                tester.getSemantics(find.byKey(SIView.filtersButtonKey)),
                expectedLabel: 'Filtros, nenhum filtro ativo, abrir painel',
                expectedExpanded: false,
                requireTapHint: true,
              );

              final callsBeforeTapRefresh = siService.getAllSIsCalls;
              final countBeforeTapRefresh = siService.contarSIsCalls;
              await tester.tap(find.byKey(SIView.refreshButtonKey));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
              expect(siService.getAllSIsCalls, greaterThan(callsBeforeTapRefresh));
              expect(siService.contarSIsCalls, greaterThan(countBeforeTapRefresh));

              // 6. Foco visível e ativação por teclado (Enter e Space)
              for (final key in const [
                SIView.importCsvButtonKey,
                SIView.refreshButtonKey,
                SIView.filtersButtonKey,
                SIView.exportButtonKey,
              ]) {
                _expectVisibleFocusStyle(tester, key);
              }

              // Foco em Importar CSV e Exportar (sem disparar ação real)
              final importNode =
                  _focusControl(tester, find.byKey(SIView.importCsvButtonKey));
              await tester.pumpAndSettle();
              expect(importNode.hasPrimaryFocus, isTrue);
              expect(
                tester
                    .getSemantics(find.byKey(SIView.importCsvButtonKey))
                    .getSemanticsData()
                    .hasFlag(SemanticsFlag.isFocused),
                isTrue,
              );

              final exportNode =
                  _focusControl(tester, find.byKey(SIView.exportButtonKey));
              await tester.pumpAndSettle();
              expect(exportNode.hasPrimaryFocus, isTrue);
              expect(
                tester
                    .getSemantics(find.byKey(SIView.exportButtonKey))
                    .getSemanticsData()
                    .hasFlag(SemanticsFlag.isFocused),
                isTrue,
              );

              // Filtros: Enter abre, Space fecha
              final filtersNode =
                  _focusControl(tester, find.byKey(SIView.filtersButtonKey));
              await tester.pumpAndSettle();
              expect(filtersNode.hasPrimaryFocus, isTrue);
              expect(
                tester
                    .getSemantics(find.byKey(SIView.filtersButtonKey))
                    .getSemanticsData()
                    .hasFlag(SemanticsFlag.isFocused),
                isTrue,
              );

              await tester.sendKeyEvent(LogicalKeyboardKey.enter);
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
              expect(find.byKey(SIView.filtersPanelKey), findsOneWidget);
              _expectSingleCleanButtonSemantics(
                tester.getSemantics(find.byKey(SIView.filtersButtonKey)),
                expectedLabel: 'Filtros, nenhum filtro ativo, fechar painel',
                expectedExpanded: true,
                requireTapHint: true,
              );

              await tester.sendKeyEvent(LogicalKeyboardKey.space);
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
              expect(find.byKey(SIView.filtersPanelKey), findsNothing);
              _expectSingleCleanButtonSemantics(
                tester.getSemantics(find.byKey(SIView.filtersButtonKey)),
                expectedLabel: 'Filtros, nenhum filtro ativo, abrir painel',
                expectedExpanded: false,
                requireTapHint: true,
              );

              // Atualizar: Space e Enter recarregam fixtures
              final refreshNode =
                  _focusControl(tester, find.byKey(SIView.refreshButtonKey));
              await tester.pumpAndSettle();
              expect(refreshNode.hasPrimaryFocus, isTrue);

              final callsBeforeSpace = siService.getAllSIsCalls;
              await tester.sendKeyEvent(LogicalKeyboardKey.space);
              await tester.pumpAndSettle();
              expect(siService.getAllSIsCalls, greaterThan(callsBeforeSpace));

              final callsBeforeEnter = siService.getAllSIsCalls;
              await tester.sendKeyEvent(LogicalKeyboardKey.enter);
              await tester.pumpAndSettle();
              expect(siService.getAllSIsCalls, greaterThan(callsBeforeEnter));

              // Situação: foco visível + Enter seleciona Concluídas, Space restaura Abertas
              final concluidasText = find.descendant(
                of: find.byKey(SIView.situationGroupKey),
                matching: find.text('Concluídas'),
              );
              final concluidasNode = _focusControl(tester, concluidasText);
              await tester.pumpAndSettle();
              expect(concluidasNode.hasPrimaryFocus, isTrue);
              if (find.byKey(SIView.situationFilterWrapKey).evaluate().isNotEmpty) {
                final focusedPillMaterial = tester.widget<Material>(
                  find.ancestor(
                    of: concluidasText,
                    matching: find.byType(Material),
                  ).first,
                );
                final shape = focusedPillMaterial.shape as RoundedRectangleBorder;
                expect(shape.side.width, greaterThanOrEqualTo(2.0));
              } else {
                final seg = tester.widget<SegmentedButton<String>>(
                  find.byKey(SIView.situationFilterSegmentedKey),
                );
                final focusedSide =
                    seg.style?.side?.resolve({WidgetState.focused});
                expect(focusedSide, isNotNull);
                expect(focusedSide!.width, greaterThanOrEqualTo(2.0));
              }

              await tester.sendKeyEvent(LogicalKeyboardKey.enter);
              await tester.pumpAndSettle();
              final sitAfterConcluidas = _collectButtonSemantics(
                tester.getSemantics(find.byKey(SIView.situationGroupKey)),
              );
              _expectSingleCleanButtonSemantics(
                sitAfterConcluidas[0],
                expectedLabel: 'Abertas',
                expectedSelected: false,
              );
              _expectSingleCleanButtonSemantics(
                sitAfterConcluidas[1],
                expectedLabel: 'Concluídas',
                expectedSelected: true,
              );

              final abertasText = find.descendant(
                of: find.byKey(SIView.situationGroupKey),
                matching: find.text('Abertas'),
              );
              final abertasNode = _focusControl(tester, abertasText);
              await tester.pumpAndSettle();
              expect(abertasNode.hasPrimaryFocus, isTrue);

              await tester.sendKeyEvent(LogicalKeyboardKey.space);
              await tester.pumpAndSettle();
              final sitAfterAbertas = _collectButtonSemantics(
                tester.getSemantics(find.byKey(SIView.situationGroupKey)),
              );
              _expectSingleCleanButtonSemantics(
                sitAfterAbertas[0],
                expectedLabel: 'Abertas',
                expectedSelected: true,
              );

              expect(siService.importCalls, 0);
              expect(siService.vincularCalls, 0);
              expect(tester.takeException(), isNull);
            } finally {
              semanticsHandle.dispose();
            }
          },
        );
      }
    }
  });

  group('Botão Filtros — filtros ativos, limpeza e ausência de duplicação', () {
    for (final vp in _claroViewports) {
      testWidgets(
        'Anuncia 1 e 2 filtros ativos, abre/fecha e limpa filtros no Claro (${vp.label})',
        (tester) async {
          final semanticsHandle = tester.ensureSemantics();
          try {
            final sis = _buildFixtureSIs();
            final siService = _FakeSIService(
              sis: sis,
              programadas: _buildFixtureProgramadas(sis),
            );
            final statusService = _FakeStatusService(_buildFixtureStatuses());
            addTearDown(statusService.dispose);

            // 1 filtro ativo
            await _pumpSIView(
              tester,
              theme: TaskFlowTheme.light(),
              size: vp.size,
              textScale: vp.textScale,
              siService: siService,
              statusService: statusService,
              initialMode: 'cards',
              initialFiltroStatus: const {'CAPC'},
            );

            _expectSingleCleanButtonSemantics(
              tester.getSemantics(find.byKey(SIView.filtersButtonKey)),
              expectedLabel: 'Filtros, 1 filtro ativo, abrir painel',
              expectedExpanded: false,
              requireTapHint: true,
            );
            expect(find.text('1 SI'), findsOneWidget);
            expect(find.text('SI-FICT-001'), findsOneWidget);
            expect(find.text('SI-FICT-002'), findsNothing);

            // 2 filtros ativos (montagem independente com novas fixtures iniciais)
            await _pumpSIView(
              tester,
              theme: TaskFlowTheme.light(),
              size: vp.size,
              textScale: vp.textScale,
              siService: siService,
              statusService: statusService,
              initialMode: 'cards',
              initialFiltroStatus: const {'CAPC'},
              initialFiltroLocal: const {'SE ALFA 230KV'},
            );

            _expectSingleCleanButtonSemantics(
              tester.getSemantics(find.byKey(SIView.filtersButtonKey)),
              expectedLabel: 'Filtros, 2 filtros ativos, abrir painel',
              expectedExpanded: false,
              requireTapHint: true,
            );
            expect(find.text('1 SI'), findsOneWidget);

            // Abrir painel por toque e confirmar mudança de anúncio e expansão
            await tester.tap(find.byKey(SIView.filtersButtonKey));
            await tester.pumpAndSettle();
            expect(find.byKey(SIView.filtersPanelKey), findsOneWidget);
            _expectSingleCleanButtonSemantics(
              tester.getSemantics(find.byKey(SIView.filtersButtonKey)),
              expectedLabel: 'Filtros, 2 filtros ativos, fechar painel',
              expectedExpanded: true,
              requireTapHint: true,
            );

            // Limpar filtros atualiza contagem e resultados
            final clearBtn = find.text('Limpar filtros');
            await tester.ensureVisible(clearBtn);
            await tester.pumpAndSettle();
            await tester.tap(clearBtn);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            _expectSingleCleanButtonSemantics(
              tester.getSemantics(find.byKey(SIView.filtersButtonKey)),
              expectedLabel: 'Filtros, nenhum filtro ativo, fechar painel',
              expectedExpanded: true,
              requireTapHint: true,
            );
            expect(find.text('3 SIs'), findsOneWidget);

            // Fechar painel preserva filtros limpos e volta estado para abrir painel
            await tester.tap(find.byKey(SIView.filtersButtonKey));
            await tester.pumpAndSettle();
            expect(find.byKey(SIView.filtersPanelKey), findsNothing);
            _expectSingleCleanButtonSemantics(
              tester.getSemantics(find.byKey(SIView.filtersButtonKey)),
              expectedLabel: 'Filtros, nenhum filtro ativo, abrir painel',
              expectedExpanded: false,
              requireTapHint: true,
            );
            expect(find.text('SI-FICT-001'), findsOneWidget);
          } finally {
            semanticsHandle.dispose();
          }
        },
      );
    }

    testWidgets(
      'Aplicação interativa de filtro de data no painel atualiza contador acessível em 1440x900',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          final sis = _buildFixtureSIs();
          final siService = _FakeSIService(
            sis: sis,
            programadas: _buildFixtureProgramadas(sis),
          );
          final statusService = _FakeStatusService(_buildFixtureStatuses());
          addTearDown(statusService.dispose);

          await _pumpSIView(
            tester,
            theme: TaskFlowTheme.light(),
            size: const Size(1440, 900),
            textScale: 1.0,
            siService: siService,
            statusService: statusService,
            initialMode: 'tabela',
          );

          await tester.tap(find.byKey(SIView.filtersButtonKey));
          await tester.pumpAndSettle();
          expect(find.byKey(SIView.filtersPanelKey), findsOneWidget);

          // Selecionar Data Início usando o DatePicker padrão (confirma data atual)
          await tester.tap(
            find.descendant(
              of: find.byKey(SIView.filtersPanelKey),
              matching: find.text('Data Início'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('OK'));
          await tester.pumpAndSettle();

          _expectSingleCleanButtonSemantics(
            tester.getSemantics(find.byKey(SIView.filtersButtonKey)),
            expectedLabel: 'Filtros, 1 filtro ativo, fechar painel',
            expectedExpanded: true,
            requireTapHint: true,
          );

          // Fechar painel mantém a contagem anunciada e alterna para abrir painel
          await tester.tap(find.byKey(SIView.filtersButtonKey));
          await tester.pumpAndSettle();
          _expectSingleCleanButtonSemantics(
            tester.getSemantics(find.byKey(SIView.filtersButtonKey)),
            expectedLabel: 'Filtros, 1 filtro ativo, abrir painel',
            expectedExpanded: false,
            requireTapHint: true,
          );
        } finally {
          semanticsHandle.dispose();
        }
      },
    );
  });

  group('Reprodutor Chrome 8781 (390 e 768 em escala padrão) + preservação de permissões e temas', () {
    for (final size in const [Size(390, 844), Size(768, 1024)]) {
      testWidgets(
        'Nenhum botão de comando perde nome em ${size.width.toInt()}x${size.height.toInt()} (Dashboard Claro)',
        (tester) async {
          final semanticsHandle = tester.ensureSemantics();
          try {
            final sis = _buildFixtureSIs();
            final siService = _FakeSIService(
              sis: sis,
              programadas: _buildFixtureProgramadas(sis),
            );
            final statusService = _FakeStatusService(_buildFixtureStatuses());
            addTearDown(statusService.dispose);

            await _pumpSIView(
              tester,
              theme: TaskFlowTheme.light(),
              size: size,
              textScale: 1.0,
              siService: siService,
              statusService: statusService,
              initialMode: 'dashboard',
            );

            final commandsGroup =
                tester.getSemantics(find.byKey(SIView.commandsGroupKey));
            final commandButtons = _collectButtonSemantics(commandsGroup);
            expect(commandButtons.length, 4);
            final commandLabels =
                commandButtons.map((n) => n.getSemanticsData().label).toList();
            expect(
              commandLabels,
              [
                'Importar CSV',
                'Atualizar',
                'Filtros, nenhum filtro ativo, abrir painel',
                'Exportar',
              ],
            );
            for (final label in commandLabels) {
              expect(label.trim(), isNotEmpty);
            }

            final situationButtons = _collectButtonSemantics(
              tester.getSemantics(find.byKey(SIView.situationGroupKey)),
            );
            expect(situationButtons.length, 3);
            expect(
              situationButtons.map((n) => n.getSemanticsData().label).toList(),
              ['Abertas', 'Concluídas', 'Todas'],
            );
            _expectSingleCleanButtonSemantics(
              situationButtons[0],
              expectedLabel: 'Abertas',
              expectedSelected: true,
            );
            _expectSingleCleanButtonSemantics(
              situationButtons[1],
              expectedLabel: 'Concluídas',
              expectedSelected: false,
            );
            _expectSingleCleanButtonSemantics(
              situationButtons[2],
              expectedLabel: 'Todas',
              expectedSelected: false,
            );
          } finally {
            semanticsHandle.dispose();
          }
        },
      );
    }

    testWidgets(
      'Preserva permissão canEditTasks=false nos Cards e preserva aparência/comportamento de Escuro e AXIA',
      (tester) async {
        final sis = _buildFixtureSIs();
        final siService = _FakeSIService(
          sis: sis,
          programadas: _buildFixtureProgramadas(sis),
        );
        final statusService = _FakeStatusService(_buildFixtureStatuses());
        addTearDown(statusService.dispose);

        // Permissão preservada no Claro
        await _pumpSIView(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(390, 844),
          textScale: 1.6,
          siService: siService,
          statusService: statusService,
          initialMode: 'cards',
          canEditTasks: false,
        );
        expect(find.byKey(SIView.cardsListKey), findsOneWidget);
        final siCardFinder = find.text('SI-FICT-001');
        expect(siCardFinder, findsOneWidget);
        await tester.ensureVisible(siCardFinder);
        await tester.pumpAndSettle();
        await tester.tap(siCardFinder);
        await tester.pumpAndSettle();
        final createBtnFinder = find.ancestor(
          of: find.text('Criar Tarefa'),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        );
        expect(createBtnFinder, findsOneWidget);
        expect(
          tester.widget<ButtonStyleButton>(createBtnFinder).onPressed,
          isNull,
        );

        // Demais temas preservam implementação legada sem alterações do Claro
        for (final theme in [TaskFlowTheme.dark(), TaskFlowTheme.axia()]) {
          await _pumpSIView(
            tester,
            theme: theme,
            size: const Size(1440, 900),
            textScale: 1.0,
            siService: siService,
            statusService: statusService,
            initialMode: 'tabela',
          );

          expect(find.byKey(SIView.commandsGroupKey), findsNothing);
          expect(find.byKey(SIView.situationGroupKey), findsNothing);
          expect(find.byKey(SIView.viewModeGroupKey), findsNothing);
          expect(find.text('Importar CSV'), findsOneWidget);
          expect(find.text('Atualizar'), findsOneWidget);
          expect(find.text('Filtros'), findsOneWidget);
          expect(find.text('Exportar'), findsOneWidget);
        }
      },
    );
  });
}
