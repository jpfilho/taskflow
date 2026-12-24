import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/at.dart';
import 'package:task2026/models/status.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/at_service.dart';
import 'package:task2026/services/status_service.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/widgets/at_view.dart';

import '../integracao_local/captura_r3.dart';

class _ViewportPreset {
  final String label;
  final Size size;
  final double textScale;
  final bool expectsTwoColumnDetails;
  final bool startsInTable;

  const _ViewportPreset({
    required this.label,
    required this.size,
    required this.textScale,
    required this.expectsTwoColumnDetails,
    required this.startsInTable,
  });
}

const List<_ViewportPreset> _claroPresets = [
  _ViewportPreset(
    label: '320x640/200%',
    size: Size(320, 640),
    textScale: 2.0,
    expectsTwoColumnDetails: false,
    startsInTable: true,
  ),
  _ViewportPreset(
    label: '390x844/160%',
    size: Size(390, 844),
    textScale: 1.6,
    expectsTwoColumnDetails: false,
    startsInTable: true,
  ),
  _ViewportPreset(
    label: '768x900/160%',
    size: Size(768, 900),
    textScale: 1.6,
    expectsTwoColumnDetails: true,
    startsInTable: true,
  ),
  _ViewportPreset(
    label: '1440x900/100%',
    size: Size(1440, 900),
    textScale: 1.0,
    expectsTwoColumnDetails: true,
    startsInTable: true,
  ),
];

class _FakeATService implements ATService {
  final List<AT> ats;
  final List<Map<String, dynamic>> programadas;

  _FakeATService({
    required this.ats,
    required this.programadas,
  });

  List<AT> _applyFilters({
    List<String>? filtroStatus,
    List<String>? filtroLocal,
    List<String>? filtroStatusUsuario,
  }) {
    return ats.where((at) {
      if (filtroStatus != null && filtroStatus.isNotEmpty) {
        if (!filtroStatus.contains(at.statusSistema)) return false;
      }
      if (filtroLocal != null && filtroLocal.isNotEmpty) {
        final local = (at.local ?? at.localInstalacao ?? '').toLowerCase();
        if (!filtroLocal.any((f) => local.contains(f.toLowerCase()))) {
          return false;
        }
      }
      if (filtroStatusUsuario != null && filtroStatusUsuario.isNotEmpty) {
        if (!filtroStatusUsuario.contains(at.statusUsuario)) return false;
      }
      return true;
    }).toList();
  }

  @override
  Future<Map<String, List<String>>> getValoresFiltros() async {
    final status = ats
        .map((e) => e.statusSistema)
        .whereType<String>()
        .toSet()
        .toList()
      ..sort();
    final locais = ats
        .map((e) => e.local ?? e.localInstalacao)
        .whereType<String>()
        .toSet()
        .toList()
      ..sort();
    final statusUsuario = ats
        .map((e) => e.statusUsuario)
        .whereType<String>()
        .toSet()
        .toList()
      ..sort();
    return {
      'status': status,
      'local': locais,
      'statusUsuario': statusUsuario,
    };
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
    final filtered = _applyFilters(
      filtroStatus: filtroStatus,
      filtroLocal: filtroLocal,
      filtroStatusUsuario: filtroStatusUsuario,
    );
    final start = offset ?? 0;
    if (start >= filtered.length) return [];
    final slice = filtered.skip(start);
    return limit != null ? slice.take(limit).toList() : slice.toList();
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
    ).length;
  }

  @override
  Future<List<Map<String, dynamic>>> getATsProgramadas() async => programadas;

  @override
  Future<void> vincularATATarefa(String taskId, String atId) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeStatusService implements StatusService {
  final List<Status> statuses;
  final StreamController<String> _controller =
      StreamController<String>.broadcast();

  _FakeStatusService({this.statuses = const []});

  @override
  Stream<String> get statusChangeStream => _controller.stream;

  @override
  Future<List<Status>> getAllStatus() async => statuses;

  @override
  void dispose() {
    _controller.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTaskService implements TaskService {
  final Map<String, Task> tasksById;
  Future<List<Task>>? respostaPendente;
  int consultas = 0;

  _FakeTaskService(List<Task> tasks)
      : tasksById = {for (final t in tasks) t.id: t};

  @override
  Future<List<Task>> getTasksForSelection() async {
    consultas++;
    if (respostaPendente != null) return respostaPendente!;
    return tasksById.values.toList();
  }

  @override
  Future<Task?> getTaskById(String id) async => tasksById[id];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<AT> _buildFixtureATs() {
  return [
    AT(
      id: 'at-1',
      autorzTrab: 'AT-FICT-001',
      local: 'SUB-NORTE',
      edificacao: 'H-S-NORTE',
      localInstalacao: 'H-S-NORTE-TR01',
      textoBreve:
          'Manutenção preventiva completa no transformador de potência 01T1 com ensaios dielétricos e termografia detalhada em campo',
      statusSistema: 'LIBE',
      statusUsuario: 'CRSI',
      cen: 'GPM1',
      cntrTrab: 'MNSE.NRT',
      si: 'SI-2026-001',
      criadoPor: 'OPERADOR.FICTICIO',
      dataInicio: DateTime(2099, 5, 10),
      validoDesde: '08:00:00',
      dataFim: DateTime(2099, 5, 12),
      validoAte: '17:30:00',
      dataCriacao: DateTime(2026, 11, 1),
      dataImportacao: DateTime(2026, 12, 1),
    ),
    AT(
      id: 'at-2',
      autorzTrab: 'AT-FICT-002',
      local: 'SUB-SUL',
      edificacao: 'H-S-SUL',
      localInstalacao: 'H-S-SUL-DJ04',
      textoBreve:
          'Substituição de disjuntor 230kV bay 04 com bloqueio de religamento',
      statusSistema: 'CAPC',
      statusUsuario: 'ABER',
      cen: 'GPM2',
      cntrTrab: 'MNSE.SUL',
      si: 'SI-2026-002',
      criadoPor: 'TECNICO.FICTICIO',
      dataInicio: DateTime(2024, 3, 1),
      validoDesde: '07:30:00',
      dataFim: DateTime(2024, 3, 5),
      validoAte: '16:00:00',
      dataCriacao: DateTime(2024, 2, 20),
      dataImportacao: DateTime(2024, 2, 25),
    ),
    AT(
      id: 'at-3',
      autorzTrab: 'AT-FICT-003',
      local: 'SUB-LESTE',
      edificacao: 'H-S-LESTE',
      localInstalacao: 'H-S-LESTE-LT02',
      textoBreve: 'Verificação de chaves seccionadoras linha 02',
      statusSistema: 'SCDM',
      statusUsuario: 'CONC',
      cen: 'GPM3',
      cntrTrab: 'MNSE.LST',
      si: 'SI-2026-003',
      criadoPor: 'ANALISTA.FICTICIO',
      dataInicio: DateTime(2024, 1, 10),
      validoDesde: '09:00:00',
      dataFim: DateTime(2024, 1, 12),
      validoAte: '18:00:00',
      dataCriacao: DateTime(2024, 1, 5),
      dataImportacao: DateTime(2024, 1, 6),
    ),
  ];
}

List<Task> _buildFixtureTasks() {
  return [
    Task(
      id: 'task-1',
      status: 'PROG',
      regional: 'NE',
      divisao: 'DIV-FICT',
      tipo: 'MP',
      tarefa: 'Inspeção Transformador 01T1 — Subestação Norte',
      coordenador: 'COORD.FICTICIO',
      dataInicio: DateTime(2099, 5, 10),
      dataFim: DateTime(2099, 5, 12),
      locais: const ['SUB-NORTE'],
    ),
    Task(
      id: 'task-2',
      status: 'OUTRO',
      regional: 'NE',
      divisao: 'DIV-FICT',
      tipo: 'MP',
      tarefa: 'Ensaio Óleo Isolante 01T1',
      coordenador: 'COORD.FICTICIO',
      dataInicio: DateTime(2099, 5, 11),
      dataFim: DateTime(2099, 5, 12),
      locais: const ['SUB-NORTE'],
    ),
    Task(
      id: 'task-3',
      status: 'OUTRO',
      regional: 'NE',
      divisao: 'DIV-FICT',
      tipo: 'MC',
      tarefa: 'Checklist Chaves LT02',
      coordenador: 'COORD.FICTICIO',
      dataInicio: DateTime(2024, 1, 10),
      dataFim: DateTime(2024, 1, 12),
      locais: const ['SUB-LESTE'],
    ),
  ];
}

List<Map<String, dynamic>> _buildFixtureProgramadas() {
  return [
    {
      'vinculo_id': 'vinc-1',
      'vinculado_em': DateTime(2026, 12, 10),
      'at': {'id': 'at-1', 'autorz_trab': 'AT-FICT-001'},
      'tarefa': {
        'id': 'task-1',
        'tarefa': 'Inspeção Transformador 01T1 — Subestação Norte',
        'status': 'PROG',
      },
    },
    {
      'vinculo_id': 'vinc-2',
      'vinculado_em': DateTime(2026, 12, 8),
      'at': {'id': 'at-1', 'autorz_trab': 'AT-FICT-001'},
      'tarefa': {
        'id': 'task-2',
        'tarefa': 'Ensaio Óleo Isolante 01T1',
        'status': 'OUTRO',
      },
    },
    {
      'vinculo_id': 'vinc-3',
      'vinculado_em': DateTime(2024, 1, 9),
      'at': {'id': 'at-3', 'autorz_trab': 'AT-FICT-003'},
      'tarefa': {
        'id': 'task-3',
        'tarefa': 'Checklist Chaves LT02',
        'status': 'OUTRO',
      },
    },
  ];
}

double _wcagContrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final brightest = math.max(l1, l2);
  final darkest = math.min(l1, l2);
  return (brightest + 0.05) / (darkest + 0.05);
}

Color _findBadgeBackgroundColor(WidgetTester tester, Finder textFinder) {
  final containerFinder = find.ancestor(
    of: textFinder,
    matching: find.byWidgetPredicate((widget) {
      if (widget is Container && widget.decoration is BoxDecoration) {
        final decoration = widget.decoration as BoxDecoration;
        return decoration.color != null;
      }
      return false;
    }),
  );
  expect(containerFinder, findsWidgets);
  final container = tester.widget<Container>(containerFinder.first);
  return (container.decoration as BoxDecoration).color!;
}

Future<void> _pumpATView(
  WidgetTester tester, {
  required Size size,
  required double textScale,
  required ThemeData theme,
  List<Status> statuses = const [],
  Future<void> Function(BuildContext, Task)? onOpenLinkedTask,
  TaskService? taskService,
}) async {
  await prepararCapturaR3(tester, mesmoSemCaptura: true);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final statusService = _FakeStatusService(statuses: statuses);
  addTearDown(statusService.dispose);

  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        );
      },
      home: ATView(
        atService: _FakeATService(
          ats: _buildFixtureATs(),
          programadas: _buildFixtureProgramadas(),
        ),
        statusService: statusService,
        taskService: taskService ?? _FakeTaskService(_buildFixtureTasks()),
        initialCanEditTasks: true,
        useFilterCache: false,
        onOpenLinkedTask: onOpenLinkedTask,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _switchViewMode(
  WidgetTester tester, {
  required _ViewportPreset preset,
  required String targetLabel,
}) async {
  if (preset.size.width >= 1024) {
    final segment = find.text(targetLabel).hitTestable();
    expect(segment, findsWidgets);
    await tester.tap(segment.first);
    await tester.pumpAndSettle();
    return;
  }

  final dropdown = find.byType(DropdownButton<String>).hitTestable();
  expect(dropdown, findsOneWidget);
  await tester.tap(dropdown);
  await tester.pumpAndSettle();

  final item = find.text(targetLabel).hitTestable().last;
  expect(item, findsOneWidget);
  await tester.tap(item);
  await tester.pumpAndSettle();
}

Future<void> _scrollHorizontallyUntilVisible(
  WidgetTester tester, {
  required Finder target,
  required Size viewportSize,
}) async {
  final hScrollFinder = find.byWidgetPredicate(
    (w) => w is SingleChildScrollView && w.scrollDirection == Axis.horizontal,
  );
  expect(hScrollFinder, findsOneWidget);
  final scrollRect = tester.getRect(hScrollFinder);
  final start = Offset(
    math.min(scrollRect.right - 20, viewportSize.width * 0.85),
    scrollRect.top + math.min(60.0, scrollRect.height * 0.5),
  );

  for (var i = 0; i < 30; i++) {
    final targetRect = tester.getRect(target);
    if (targetRect.left >= 0 &&
        targetRect.right <= viewportSize.width &&
        target.hitTestable().evaluate().isNotEmpty) {
      return;
    }
    final dx = targetRect.right > viewportSize.width
        ? -(viewportSize.width * 0.65)
        : (viewportSize.width * 0.65);
    await tester.dragFrom(start, Offset(dx, 0));
    await tester.pumpAndSettle();
  }
}

Future<void> _scrollVerticallyInRectUntilVisible(
  WidgetTester tester, {
  required Finder target,
  required Rect bounds,
  bool upward = false,
}) async {
  final dragStart = Offset(
    bounds.center.dx,
    upward
        ? bounds.top + bounds.height * 0.25
        : bounds.top + bounds.height * 0.75,
  );
  final dy = upward ? (bounds.height * 0.55) : -(bounds.height * 0.55);

  for (var i = 0; i < 30; i++) {
    if (target.evaluate().isNotEmpty) {
      final rect = tester.getRect(target.first);
      if (rect.top >= bounds.top - 1 &&
          rect.bottom <= bounds.bottom + 1 &&
          target.hitTestable().evaluate().isNotEmpty) {
        return;
      }
    }
    await tester.dragFrom(dragStart, Offset(0, dy));
    await tester.pumpAndSettle();
  }
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Vincular a Tarefa da AT abre antes de receber a consulta', (tester) async {
    final tarefas = _buildFixtureTasks();
    final resposta = Completer<List<Task>>();
    final taskService = _FakeTaskService(tarefas)
      ..respostaPendente = resposta.future;
    await _pumpATView(
      tester,
      size: const Size(1440, 900),
      textScale: 1,
      theme: TaskFlowTheme.light(),
      taskService: taskService,
    );
    await tester.tap(find.text('Cards'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('AT AT-FICT-001'));
    await tester.pumpAndSettle();
    final vincular = find.text('Vincular a Tarefa');
    await tester.ensureVisible(vincular);
    await tester.tap(vincular);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Buscando tarefas disponíveis para vincular…'), findsOneWidget);
    expect(find.text('VINCULAR AT AT-FICT-001 A TAREFA'), findsOneWidget);
    expect(taskService.consultas, 1);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    resposta.complete(tarefas);
    await tester.pumpAndSettle();
    expect(find.text('Vincular Selecionados'), findsNothing);
    expect(taskService.consultas, 1);
  });

  group('ATView — Regras puras de programação e destaque de prazo', () {
    test('filtrarPorProgramacao preserva ordem das ATs em todos os filtros', () {
      final ats = _buildFixtureATs();
      final programadasIds = {'at-1', 'at-3'};

      expect(
        ATView.filtrarPorProgramacao(
          ats,
          filtroProgramacao: 'todas',
          atsProgramadasIds: programadasIds,
        ).map((a) => a.autorzTrab).toList(),
        equals(['AT-FICT-001', 'AT-FICT-002', 'AT-FICT-003']),
      );
      expect(
        ATView.filtrarPorProgramacao(
          ats,
          filtroProgramacao: 'programadas',
          atsProgramadasIds: programadasIds,
        ).map((a) => a.autorzTrab).toList(),
        equals(['AT-FICT-001', 'AT-FICT-003']),
      );
      expect(
        ATView.filtrarPorProgramacao(
          ats,
          filtroProgramacao: 'nao_programadas',
          atsProgramadasIds: programadasIds,
        ).map((a) => a.autorzTrab).toList(),
        equals(['AT-FICT-002']),
      );
    });

    test('isAtAtrasada destaca somente ATs abertas com Fim Base ultrapassado', () {
      final ref = DateTime(2026, 12, 13);
      final ats = _buildFixtureATs();

      expect(ATView.isAtAtrasada(ats[0], referencia: ref), isFalse);
      expect(ATView.isAtAtrasada(ats[1], referencia: ref), isTrue);
      expect(ATView.isAtAtrasada(ats[2], referencia: ref), isFalse);
    });
  });

  group('Tema Claro — Recorte Tabela no ponto de entrada real', () {
    for (final preset in _claroPresets) {
      testWidgets(
        'Tabela preserva 11 colunas, escala altura, rola até GPM, abre detalhes e mantém ordenação/vínculos/prazo (${preset.label})',
        (tester) async {
          await _pumpATView(
            tester,
            size: preset.size,
            textScale: preset.textScale,
            theme: TaskFlowTheme.light(),
          );

          if (!preset.startsInTable) {
            await _switchViewMode(tester, preset: preset, targetLabel: 'Tabela');
          }

          expect(tester.takeException(), isNull);
          if (preset.size.width <= 390) {
            expect(find.text('Página 1 de 1'), findsOneWidget);
          }
          final tableFinder = find.byType(DataTable);
          expect(tableFinder, findsOneWidget);

          final table = tester.widget<DataTable>(tableFinder);
          final columnLabels = table.columns
              .map((c) => (c.label as Text).data)
              .toList();
          expect(
            columnLabels,
            equals([
              'Ações',
              'Status',
              'Tarefa Vinculada',
              'AT',
              'Texto Breve',
              'Status Sistema',
              'Status Usuário',
              'Local',
              'Início Base',
              'Fim Base',
              'GPM',
            ]),
          );
          expect(table.rows.length, equals(3));

          // Altura adaptada à escala de texto no tema Claro
          expect(table.dataRowMaxHeight, equals(double.infinity));
          if (preset.textScale > 1.0) {
            expect(table.headingRowHeight, greaterThan(38.0));
            expect(table.dataRowMinHeight, greaterThan(40.0));
          } else {
            expect(table.headingRowHeight, greaterThanOrEqualTo(38.0));
            expect(table.dataRowMinHeight, greaterThanOrEqualTo(34.0));
          }

          // Preserva ordenação das ATs
          final y1 = tester.getTopLeft(find.text('AT-FICT-001')).dy;
          final y2 = tester.getTopLeft(find.text('AT-FICT-002')).dy;
          final y3 = tester.getTopLeft(find.text('AT-FICT-003')).dy;
          expect(y1, lessThan(y2));
          expect(y2, lessThan(y3));

          // Indicadores de vínculos e destaque de prazo
          expect(find.text('PROG'), findsOneWidget);
          expect(find.text('+1'), findsOneWidget);
          expect(find.text('2'), findsOneWidget);
          expect(find.text('Não Programada'), findsOneWidget);
          expect(find.text('OUTRO'), findsOneWidget);
          expect(
            find.byWidgetPredicate(
              (w) =>
                  w is Tooltip &&
                  (w.message ?? '').startsWith('Fim Base ultrapassado'),
            ),
            findsOneWidget,
          );

          // Abrir menu de detalhes pela área visível da coluna Ações
          final detailsBtn = find.byTooltip('Ver Detalhes').hitTestable();
          expect(detailsBtn, findsWidgets);
          await tester.tap(detailsBtn.first);
          await tester.pumpAndSettle();

          expect(find.byType(AlertDialog), findsOneWidget);
          expect(find.text('Detalhes da AT: AT-FICT-001'), findsOneWidget);
          await tester.tap(find.text('Fechar').hitTestable());
          await tester.pumpAndSettle();
          expect(find.byType(AlertDialog), findsNothing);

          // Rolagem horizontal pela área visível até a última coluna (GPM)
          final lastColumnHeader = find.descendant(
            of: tableFinder,
            matching: find.text('GPM'),
          );
          final lastColumnCell = find.descendant(
            of: tableFinder,
            matching: find.text('GPM1'),
          );
          await _scrollHorizontallyUntilVisible(
            tester,
            target: lastColumnCell,
            viewportSize: preset.size,
          );
          expect(
            lastColumnHeader.hitTestable(),
            findsOneWidget,
            reason: 'Última coluna GPM visível ao final da rolagem horizontal',
          );
          expect(lastColumnCell.hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'Tabela abre modal de múltiplas vinculações e navega para tarefa vinculada',
      (tester) async {
        Task? openedTask;
        await _pumpATView(
          tester,
          size: const Size(1440, 900),
          textScale: 1.0,
          theme: TaskFlowTheme.light(),
          onOpenLinkedTask: (ctx, task) async {
            openedTask = task;
          },
        );

        await tester.tap(
          find.text('Inspeção Transformador 01T1 — Subestação Norte').hitTestable(),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Tarefas vinculadas à at AT-FICT-001'),
          findsOneWidget,
        );
        expect(find.text('Ensaio Óleo Isolante 01T1'), findsOneWidget);

        await tester.tap(find.text('Ensaio Óleo Isolante 01T1').hitTestable());
        await tester.pumpAndSettle();
        expect(openedTask?.id, equals('task-2'));
      },
    );
  });

  group('Tema Claro — Recorte Cartões no ponto de entrada real', () {
    for (final preset in _claroPresets) {
      testWidgets(
        'Cartões exibem início/fim legíveis, expandem, recolhem e acessam conteúdo e tarefas vinculadas (${preset.label})',
        (tester) async {
          Task? openedTask;
          await _pumpATView(
            tester,
            size: preset.size,
            textScale: preset.textScale,
            theme: TaskFlowTheme.light(),
            onOpenLinkedTask: (ctx, task) async {
              openedTask = task;
            },
          );

          if (preset.startsInTable) {
            await _switchViewMode(tester, preset: preset, targetLabel: 'Cards');
          }

          expect(tester.takeException(), isNull);
          final firstTile = find.byType(ExpansionTile).first;
          expect(firstTile, findsOneWidget);
          expect(find.text('AT AT-FICT-001'), findsOneWidget);
          if (preset.size.width <= 390) {
            expect(find.text('Página 1 de 1'), findsOneWidget);
          }


          // Leitura garantida de início e fim (inclusive em 320px a 200%)
          final listRect = tester.getRect(find.byType(ListView).first);
          final startFinder = find.descendant(
            of: firstTile,
            matching: find.textContaining('10/05/2099 08:00'),
          );
          final endFinder = find.descendant(
            of: firstTile,
            matching: find.textContaining('12/05/2099 17:30'),
          );
          await _scrollVerticallyInRectUntilVisible(
            tester,
            target: startFinder,
            bounds: listRect,
          );
          expect(startFinder.hitTestable(), findsAtLeastNWidgets(1));
          await _scrollVerticallyInRectUntilVisible(
            tester,
            target: endFinder,
            bounds: listRect,
          );
          expect(endFinder.hitTestable(), findsAtLeastNWidgets(1));

          if (preset.size.width < 900 || preset.textScale > 1.25) {
            expect(
              find.descendant(of: firstTile, matching: find.text('Início:')),
              findsOneWidget,
            );
            expect(
              find.descendant(of: firstTile, matching: find.text('Fim:')),
              findsOneWidget,
            );
            for (final f in [startFinder.first, endFinder.first]) {
              final r = tester.getRect(f);
              expect(r.left, greaterThanOrEqualTo(0));
              expect(r.right, lessThanOrEqualTo(preset.size.width));
            }
          }

          // Garantir cabeçalho visível e expandir cartão pelo toque na área visível
          await _scrollVerticallyInRectUntilVisible(
            tester,
            target: find.text('AT AT-FICT-001'),
            bounds: listRect,
            upward: true,
          );
          await tester.tap(find.text('AT AT-FICT-001').hitTestable().first);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await _scrollVerticallyInRectUntilVisible(
            tester,
            target: find.text('Criado Por:'),
            bounds: listRect,
          );
          expect(find.text('Criado Por:'), findsOneWidget);
          expect(find.text('OPERADOR.FICTICIO'), findsOneWidget);

          // Rolar pela área visível até comandos e tarefas vinculadas
          await _scrollVerticallyInRectUntilVisible(
            tester,
            target: find.text('Tarefas Vinculadas (2)'),
            bounds: listRect,
          );
          expect(find.text('Tarefas Vinculadas (2)'), findsOneWidget);
          expect(find.text('Ver Detalhes'), findsOneWidget);
          expect(find.text('Criar Tarefa'), findsOneWidget);
          expect(find.text('Vincular a Tarefa'), findsOneWidget);

          await _scrollVerticallyInRectUntilVisible(
            tester,
            target: find.text('Ensaio Óleo Isolante 01T1'),
            bounds: listRect,
          );
          await tester.tap(find.text('Ensaio Óleo Isolante 01T1').hitTestable());
          await tester.pumpAndSettle();
          expect(openedTask?.id, equals('task-2'));

          // Rolar de volta ao topo e recolher cartão
          await _scrollVerticallyInRectUntilVisible(
            tester,
            target: find.text('AT AT-FICT-001'),
            bounds: listRect,
            upward: true,
          );
          await tester.tap(find.text('AT AT-FICT-001').hitTestable().first);
          await tester.pumpAndSettle();
          expect(find.text('Criado Por:'), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'Cartões preservam comandos de filtro de programação',
      (tester) async {
        await _pumpATView(
          tester,
          size: const Size(1440, 900),
          textScale: 1.0,
          theme: TaskFlowTheme.light(),
        );
        await _switchViewMode(
          tester,
          preset: _claroPresets.last,
          targetLabel: 'Cards',
        );

        expect(find.text('AT AT-FICT-001'), findsOneWidget);
        expect(find.text('AT AT-FICT-002'), findsOneWidget);
        expect(find.text('AT AT-FICT-003'), findsOneWidget);

        await tester.tap(find.text('Não Programadas').hitTestable());
        await tester.pumpAndSettle();
        expect(find.text('AT AT-FICT-001'), findsNothing);
        expect(find.text('AT AT-FICT-002'), findsOneWidget);
        expect(find.text('AT AT-FICT-003'), findsNothing);

        await tester.tap(find.text('Programadas').hitTestable());
        await tester.pumpAndSettle();
        expect(find.text('AT AT-FICT-001'), findsOneWidget);
        expect(find.text('AT AT-FICT-002'), findsNothing);
        expect(find.text('AT AT-FICT-003'), findsOneWidget);
      },
    );
  });

  group('Tema Claro — Contraste WCAG AA de texto branco nos estados cinza e azul', () {
    testWidgets(
      'Texto branco nos estados cinza e azul atinge contraste >= 4.5:1 no Tema Claro',
      (tester) async {
        await _pumpATView(
          tester,
          size: const Size(768, 900),
          textScale: 1.0,
          theme: TaskFlowTheme.light(),
          statuses: [
            Status(id: 'st-prog', codigo: 'PROG', status: 'Programada', cor: '#2196F3'),
            Status(id: 'st-outro', codigo: 'OUTRO', status: 'Outro', cor: '#9E9E9E'),
          ],
        );
        await _switchViewMode(
          tester,
          preset: _claroPresets[2],
          targetLabel: 'Cards',
        );

        // Estado cinza (Status Sistema: LIBE)
        final graySystemText = tester.widget<Text>(find.text('LIBE').first);
        expect(graySystemText.style?.color, equals(Colors.white));
        final graySystemBg =
            _findBadgeBackgroundColor(tester, find.text('LIBE').first);
        expect(
          _wcagContrastRatio(Colors.white, graySystemBg),
          greaterThanOrEqualTo(4.5),
          reason: 'Contraste de texto branco no estado cinza LIBE',
        );

        // Estado azul (Status Sistema: CAPC)
        final blueSystemText = tester.widget<Text>(find.text('CAPC').first);
        expect(blueSystemText.style?.color, equals(Colors.white));
        final blueSystemBg =
            _findBadgeBackgroundColor(tester, find.text('CAPC').first);
        expect(
          _wcagContrastRatio(Colors.white, blueSystemBg),
          greaterThanOrEqualTo(4.5),
          reason: 'Contraste de texto branco no estado azul CAPC',
        );

        // Estado azul de tarefa vinculada (PROG +1)
        final blueTaskFinder = find.text('PROG +1').first;
        final blueTaskText = tester.widget<Text>(blueTaskFinder);
        expect(blueTaskText.style?.color, equals(Colors.white));
        final blueTaskBg = _findBadgeBackgroundColor(tester, blueTaskFinder);
        expect(
          _wcagContrastRatio(Colors.white, blueTaskBg),
          greaterThanOrEqualTo(4.5),
          reason: 'Contraste de texto branco no estado azul PROG',
        );

        // Estado cinza de tarefa vinculada (OUTRO)
        final grayTaskFinder = find.text('OUTRO').first;
        final grayTaskText = tester.widget<Text>(grayTaskFinder);
        expect(grayTaskText.style?.color, equals(Colors.white));
        final grayTaskBg = _findBadgeBackgroundColor(tester, grayTaskFinder);
        expect(
          _wcagContrastRatio(Colors.white, grayTaskBg),
          greaterThanOrEqualTo(4.5),
          reason: 'Contraste de texto branco no estado cinza OUTRO',
        );

        // Identidade navy com texto branco
        expect(
          _wcagContrastRatio(Colors.white, TFPrimitiveColors.navy800),
          greaterThanOrEqualTo(4.5),
        );
      },
    );
  });

  group('Tema Claro — Recorte Detalhes no ponto de entrada real', () {
    for (final preset in _claroPresets) {
      testWidgets(
        'Detalhes mantêm ordem, dados, escala sem redução, duas colunas quando aplicável, rolagem até o último campo, Copiar AT e Fechar (${preset.label})',
        (tester) async {
          final copied = <String>[];
          final platform =
              TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
          platform.setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              copied.add((call.arguments as Map<dynamic, dynamic>)['text'] as String);
            }
            return null;
          });
          addTearDown(() {
            platform.setMockMethodCallHandler(SystemChannels.platform, null);
          });

          await _pumpATView(
            tester,
            size: preset.size,
            textScale: preset.textScale,
            theme: TaskFlowTheme.light(),
          );

          if (preset.startsInTable) {
            final detailsBtn = find.byTooltip('Ver Detalhes').first;
            await _scrollHorizontallyUntilVisible(
              tester,
              target: detailsBtn,
              viewportSize: preset.size,
            );
            await tester.tap(find.byTooltip('Ver Detalhes').hitTestable().first);
          } else {
            await tester.tap(find.text('AT AT-FICT-001').hitTestable().first);
            await tester.pumpAndSettle();
            final listRect = tester.getRect(find.byType(ListView).first);
            await _scrollVerticallyInRectUntilVisible(
              tester,
              target: find.text('Ver Detalhes'),
              bounds: listRect,
            );
            await tester.tap(find.text('Ver Detalhes').hitTestable());
          }
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          final dialogFinder = find.byType(AlertDialog);
          expect(dialogFinder, findsOneWidget);
          final dialogRect = tester.getRect(dialogFinder);

          // Escala de texto preservada sem redução
          final dialogCtx = tester.element(dialogFinder);
          expect(
            MediaQuery.textScalerOf(dialogCtx).scale(14.0),
            closeTo(14.0 * preset.textScale, 0.01),
          );

          // Títulos de seção e layout com duas colunas onde já se aplica
          final sec1 = find.descendant(
            of: dialogFinder,
            matching: find.text('Identificação e Localização'),
          );
          final sec2 = find.descendant(
            of: dialogFinder,
            matching: find.text('Situação, Período e Rastreabilidade'),
          );
          expect(sec1, findsOneWidget);
          expect(sec2, findsOneWidget);

          final sec1Rect = tester.getRect(sec1);
          final sec2Rect = tester.getRect(sec2);
          expect(sec1Rect.right, lessThanOrEqualTo(dialogRect.right + 1.0));
          expect(sec2Rect.right, lessThanOrEqualTo(dialogRect.right + 1.0));

          if (preset.expectsTwoColumnDetails) {
            expect(sec2Rect.left, greaterThan(sec1Rect.left));
            expect((sec2Rect.top - sec1Rect.top).abs(), lessThan(24.0));
          } else {
            expect(sec2Rect.top, greaterThan(sec1Rect.bottom));
          }

          // Ordem exata de todos os rótulos nas duas seções
          const orderedLabelsSec1 = [
            'AT:',
            'Texto Breve:',
            'Local:',
            'Denominação Local:',
            'Denominação Objeto:',
            'Local Instalação:',
            'Código SI:',
          ];
          const orderedLabelsSec2 = [
            'Status Sistema:',
            'Status Usuário:',
            'GPM:',
            'CntrTrab:',
            'Criado Por:',
            'Início Base:',
            'Fim Base:',
            'Data Criação:',
            'Data Importação:',
          ];

          double prevY = -double.infinity;
          for (final label in orderedLabelsSec1) {
            final f = find.descendant(of: dialogFinder, matching: find.text(label));
            expect(f, findsOneWidget, reason: 'Rótulo $label em ${preset.label}');
            final r = tester.getRect(f);
            expect(r.top, greaterThanOrEqualTo(prevY));
            expect(r.right, lessThanOrEqualTo(dialogRect.right + 1.0));
            prevY = r.top;
          }

          prevY = -double.infinity;
          for (final label in orderedLabelsSec2) {
            final f = find.descendant(of: dialogFinder, matching: find.text(label));
            expect(f, findsOneWidget, reason: 'Rótulo $label em ${preset.label}');
            final r = tester.getRect(f);
            expect(r.top, greaterThanOrEqualTo(prevY));
            expect(r.right, lessThanOrEqualTo(dialogRect.right + 1.0));
            prevY = r.top;
          }

          // Rolagem pela área visível do modal até o último campo (Data Importação / 01/12/2026)
          final scrollFinder = find.byKey(const Key('at_details_scroll_view'));
          expect(scrollFinder, findsOneWidget);
          final scrollRect = tester.getRect(scrollFinder);
          final lastValueFinder = find.descendant(
            of: dialogFinder,
            matching: find.text('01/12/2026'),
          );
          await _scrollVerticallyInRectUntilVisible(
            tester,
            target: lastValueFinder,
            bounds: scrollRect,
          );
          final lastValueRect = tester.getRect(lastValueFinder);
          expect(lastValueRect.top, greaterThanOrEqualTo(scrollRect.top - 1.0));
          expect(
            lastValueRect.bottom,
            lessThanOrEqualTo(scrollRect.bottom + 1.0),
          );
          expect(lastValueRect.right, lessThanOrEqualTo(dialogRect.right + 1.0));

          // Ação Copiar AT
          final copyBtn = find.descendant(
            of: dialogFinder,
            matching: find.byTooltip('Copiar AT'),
          ).hitTestable();
          expect(copyBtn, findsOneWidget);
          await tester.tap(copyBtn);
          await tester.pumpAndSettle();
          expect(copied, equals(['AT-FICT-001']));

          // Ação Fechar
          final closeBtn = find.descendant(
            of: dialogFinder,
            matching: find.text('Fechar'),
          ).hitTestable();
          expect(closeBtn, findsOneWidget);
          await tester.tap(closeBtn);
          await tester.pumpAndSettle();
          expect(find.byType(AlertDialog), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('Paridade de Escuro e AXIA — Comportamento e aparência preservados', () {
    for (final entry in <String, ThemeData>{
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    }.entries) {
      testWidgets(
        'Tema ${entry.key} preserva aparência original em Tabela, Cartões e Detalhes',
        (tester) async {
          await _pumpATView(
            tester,
            size: const Size(1440, 900),
            textScale: 1.0,
            theme: entry.value,
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(DataTable), findsOneWidget);

          // Escuro e AXIA preservam as cores originais sem override do Tema Claro
          final libeBg =
              _findBadgeBackgroundColor(tester, find.text('LIBE').first);
          final capcBg =
              _findBadgeBackgroundColor(tester, find.text('CAPC').first);
          expect(libeBg, equals(Colors.grey));
          expect(capcBg, equals(Colors.blue));

          // Detalhes abre e fecha normalmente
          await tester.tap(find.byTooltip('Ver Detalhes').hitTestable().first);
          await tester.pumpAndSettle();
          expect(find.text('Detalhes da AT: AT-FICT-001'), findsOneWidget);
          expect(find.byKey(const Key('at_details_scroll_view')), findsNothing);
          await tester.tap(find.text('Fechar').hitTestable());
          await tester.pumpAndSettle();

          // Cartões preservam o formato original de período nos temas Escuro e AXIA
          await _switchViewMode(
            tester,
            preset: _claroPresets.last,
            targetLabel: 'Cards',
          );
          expect(find.text('AT AT-FICT-001'), findsOneWidget);
          expect(
            find.text('10/05/2099 08:00 → 12/05/2099 17:30'),
            findsOneWidget,
          );
          expect(find.text('Início:'), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}
