import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/config/supabase_config.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/conflict_service.dart';
import 'package:task2026/widgets/activity_gantt_view.dart';
import 'package:task2026/widgets/common/taskflow_tooltip.dart';
import 'package:task2026/widgets/gantt_chart.dart';
import 'package:task2026/widgets/gantt_segment_widget.dart';

class _FakeConflictService extends ConflictService {
  final Map<String, ConflictInfo> conflictSummary;
  final Map<String, List<ExecutionEventFromBackend>> eventsByDay;
  final List<ConflictAcceptance> acceptances;

  _FakeConflictService({
    required this.conflictSummary,
    required this.eventsByDay,
    this.acceptances = const [],
  });

  @override
  Future<bool> isBackendAvailable() async => true;

  @override
  Future<bool> isFleetConflictBackendAvailable() async => true;

  @override
  Future<Map<String, ConflictInfo>> getConflictsForRange(
    DateTime startDate,
    DateTime endDate, {
    List<String>? executorIds,
  }) async => conflictSummary;

  @override
  Future<Map<String, List<ExecutionEventFromBackend>>> getExecutionEventsForRange(
    DateTime startDate,
    DateTime endDate, {
    List<String>? executorIds,
  }) async => eventsByDay;

  @override
  Future<Map<String, ConflictInfo>> getFleetConflictsForRange(
    DateTime startDate,
    DateTime endDate, {
    List<String>? frotaIds,
  }) async => {};

  @override
  Future<Map<String, List<FleetExecutionEventFromBackend>>> getFleetExecutionEventsForRange(
    DateTime startDate,
    DateTime endDate, {
    List<String>? frotaIds,
  }) async => {};

  @override
  Future<List<ConflictAcceptance>> getActiveAcceptances({bool forceRefresh = false}) async => acceptances;
}

Widget _buildTestApp(Widget child) {
  return MaterialApp(
    theme: TaskFlowTheme.light(),
    home: Scaffold(
      body: SizedBox(
        width: 1280,
        height: 800,
        child: child,
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    try {
      await SupabaseConfig.initialize();
    } catch (_) {}
  });

  final day10 = DateTime(2026, 3, 10);
  final start = DateTime(2026, 3, 5);
  final end = DateTime(2026, 3, 15);

  final taskA = Task(
    id: 'taskA',
    tarefa: 'Tarefa A',
    status: 'PROG',
    regional: 'R1',
    divisao: 'D1',
    tipo: 'MANUTENCAO',
    coordenador: 'Coord',
    executor: 'João Silva',
    executorIds: ['exec-1'],
    locais: ['LOC_1'],
    dataInicio: start,
    dataFim: end,
    ganttSegments: [
      GanttSegment(
        tipo: 'BEA',
        tipoPeriodo: 'EXECUCAO',
        label: 'Execução',
        dataInicio: start,
        dataFim: end,
      ),
    ],
  );

  testWidgets('GanttSegmentWidget: ação exibe "Filtrar Conflitos" e chama callback com IDs', (tester) async {
    Set<String>? receivedFilterIds;
    bool filterCalled = false;

    final seg = taskA.ganttSegments.first;
    final periods = [
      GanttPeriod(start: day10, end: day10.add(const Duration(days: 1)), label: '10/03'),
    ];

    await tester.pumpWidget(
      _buildTestApp(
        GanttSegmentWidget(
          task: taskA,
          segmentIndex: 0,
          segment: seg,
          normalizedStartDate: start,
          normalizedEndDate: end,
          barWidth: 200,
          dayWidth: 20,
          periods: periods,
          color: Colors.blue,
          textColor: Colors.white,
          conflictDays: [day10],
          conflictTaskIdsByDay: {
            day10: {'taskA', 'taskB'},
          },
          isConflictFilterActive: false,
          onFilterConflictTasks: (ids) {
            filterCalled = true;
            receivedFilterIds = ids;
          },
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Encontra o TaskFlowTooltip
    final tooltipFinder = find.byType(TaskFlowTooltip);
    expect(tooltipFinder, findsOneWidget);

    final tooltipWidget = tester.widget<TaskFlowTooltip>(tooltipFinder);
    expect(tooltipWidget.content.actionLabel, equals('Filtrar Conflitos'));

    // Executa a ação simulando o clique no botão do tooltip
    tooltipWidget.content.onAction!();
    await tester.pumpAndSettle();

    expect(filterCalled, isTrue);
    expect(receivedFilterIds, equals({'taskA', 'taskB'}));
  });

  testWidgets('GanttSegmentWidget: quando filtro já está ativo, exibe "Remover Filtro" e chama callback com null', (tester) async {
    Set<String>? receivedFilterIds = {'taskA', 'taskB'};
    bool filterCalled = false;

    final seg = taskA.ganttSegments.first;
    final periods = [
      GanttPeriod(start: day10, end: day10.add(const Duration(days: 1)), label: '10/03'),
    ];

    await tester.pumpWidget(
      _buildTestApp(
        GanttSegmentWidget(
          task: taskA,
          segmentIndex: 0,
          segment: seg,
          normalizedStartDate: start,
          normalizedEndDate: end,
          barWidth: 200,
          dayWidth: 20,
          periods: periods,
          color: Colors.blue,
          textColor: Colors.white,
          conflictDays: [day10],
          conflictTaskIdsByDay: {
            day10: {'taskA', 'taskB'},
          },
          isConflictFilterActive: true, // Já ativo
          onFilterConflictTasks: (ids) {
            filterCalled = true;
            receivedFilterIds = ids;
          },
        ),
      ),
    );

    await tester.pumpAndSettle();

    final tooltipFinder = find.byType(TaskFlowTooltip);
    expect(tooltipFinder, findsOneWidget);

    final tooltipWidget = tester.widget<TaskFlowTooltip>(tooltipFinder);
    expect(tooltipWidget.content.actionLabel, equals('Remover Filtro'));

    // Executa ação para remover filtro
    tooltipWidget.content.onAction!();
    await tester.pumpAndSettle();

    expect(filterCalled, isTrue);
    // null representa explicitamente "remover filtro" (Itens 8 e 36)
    expect(receivedFilterIds, isNull);
  });

  testWidgets('GanttSegmentWidget: conflictDetailsByDay isola executor em conflito, lista tarefas e propaga contexto', (tester) async {
    final multiExecTask = Task(
      id: 'taskMulti',
      tarefa: 'Manutenção Linha',
      status: 'PROG',
      regional: 'R1',
      divisao: 'D1',
      tipo: 'MANUTENCAO',
      coordenador: 'Coord',
      executor: 'ADÃO - WT, PAULO, RAIMUNDO - WT',
      executores: ['ADÃO - WT', 'PAULO', 'RAIMUNDO - WT'],
      executorIds: ['e1', 'e2', 'e3'],
      locais: ['LOC_1'],
      dataInicio: start,
      dataFim: end,
      ganttSegments: [
        GanttSegment(
          tipo: 'BEA',
          tipoPeriodo: 'EXECUCAO',
          label: 'Execução',
          dataInicio: start,
          dataFim: end,
        ),
      ],
    );

    Set<String>? ctxIds;
    DateTime? ctxDay;
    List<String>? ctxExecNames;
    Set<String>? ctxExecIds;

    final seg = multiExecTask.ganttSegments.first;
    final periods = [
      GanttPeriod(start: day10, end: day10.add(const Duration(days: 1)), label: '10/03'),
    ];

    await tester.pumpWidget(
      _buildTestApp(
        GanttSegmentWidget(
          task: multiExecTask,
          segmentIndex: 0,
          segment: seg,
          normalizedStartDate: start,
          normalizedEndDate: end,
          barWidth: 200,
          dayWidth: 20,
          periods: periods,
          color: Colors.blue,
          textColor: Colors.white,
          conflictDays: [day10],
          conflictDetailsByDay: {
            day10: DayConflictDetails(
              taskIds: {'taskMulti', 'taskOther'},
              executorIds: {'e3'},
              executorNames: ['RAIMUNDO - WT'],
              descriptions: [
                'RAIMUNDO - WT • LOC_1 — Manutenção Linha (esta tarefa)',
                'RAIMUNDO - WT • LOC_2 — Troca de Postes',
              ],
              reason: 'Em 10/03/2026, este executor está alocado em mais de um local simultaneamente.',
            ),
          },
          isConflictFilterActive: false,
          onFilterConflictWithContext: (ids, {day, executorNames, executorIds, descriptions}) {
            ctxIds = ids;
            ctxDay = day;
            ctxExecNames = executorNames;
            ctxExecIds = executorIds;
          },
        ),
      ),
    );

    await tester.pumpAndSettle();

    final tooltipWidget = tester.widget<TaskFlowTooltip>(find.byType(TaskFlowTooltip));
    expect(tooltipWidget.content.executor, equals('RAIMUNDO - WT'));
    expect(tooltipWidget.content.tasks?.length, equals(2));
    expect(tooltipWidget.content.actionLabel, equals('Filtrar Conflitos'));

    tooltipWidget.content.onAction!();
    await tester.pumpAndSettle();

    expect(ctxIds, equals({'taskMulti', 'taskOther'}));
    expect(ctxDay, equals(day10));
    expect(ctxExecNames, equals(['RAIMUNDO - WT']));
    expect(ctxExecIds, equals({'e3'}));
  });

  testWidgets('GanttSegmentWidget: exibe "Aceitar Conflito" e dispara callback para executor e frota', (tester) async {
    DateTime? acceptedDay;
    bool? acceptedExec;
    bool? acceptedFrota;

    final seg = taskA.ganttSegments.first;
    final periods = [
      GanttPeriod(start: day10, end: day10.add(const Duration(days: 1)), label: '10/03'),
    ];

    await tester.pumpWidget(
      _buildTestApp(
        GanttSegmentWidget(
          task: taskA,
          segmentIndex: 0,
          segment: seg,
          normalizedStartDate: start,
          normalizedEndDate: end,
          barWidth: 200,
          dayWidth: 20,
          periods: periods,
          color: Colors.blue,
          textColor: Colors.white,
          conflictDays: [day10],
          conflictDaysFrota: [day10],
          onAcceptConflict: (day, details, {required hasExecutorConflict, required hasFrotaConflict}) {
            acceptedDay = day;
            acceptedExec = hasExecutorConflict;
            acceptedFrota = hasFrotaConflict;
          },
        ),
      ),
    );

    await tester.pumpAndSettle();

    final tooltipWidget = tester.widget<TaskFlowTooltip>(find.byType(TaskFlowTooltip));
    expect(tooltipWidget.content.secondaryActionLabel, equals('Aceitar Conflito'));
    tooltipWidget.content.onSecondaryAction!();
    await tester.pumpAndSettle();

    expect(acceptedDay, equals(day10));
    expect(acceptedExec, isTrue);
    expect(acceptedFrota, isTrue);
  });

  group('ActivityGanttView — conflitos aceitos e mesmo local no Gantt e executores', () {
    bool hasRedExecutorSpan(WidgetTester tester) {
      final redColor = Colors.red[700];
      for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
        final span = rich.text;
        if (span is TextSpan && span.children != null) {
          for (final child in span.children!) {
            if (child is TextSpan &&
                child.style?.color == redColor &&
                (child.text ?? '').contains('João Silva')) {
              return true;
            }
          }
        }
      }
      return false;
    }

    Task makeTask(String id, String locId, String locName) {
      return Task(
        id: id,
        tarefa: 'Inspeção $id',
        status: 'PROG',
        regional: 'R1',
        divisao: 'D1',
        tipo: 'MANUTENCAO',
        coordenador: 'Coord',
        executor: 'João Silva',
        executores: const ['João Silva'],
        executorIds: const ['exec-1'],
        locais: [locName],
        localIds: [locId],
        dataInicio: day10,
        dataFim: day10,
        ganttSegments: [
          GanttSegment(
            tipo: 'BEA',
            tipoPeriodo: 'EXECUCAO',
            label: 'Execução',
            dataInicio: day10,
            dataFim: day10,
          ),
        ],
      );
    }

    testWidgets('conflito aceito limpa barras vermelhas do Gantt e nome vermelho do executor mesmo se resumo vier com hasConflict=true', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final t1 = makeTask('t1', 'loc-1', 'SE A');
      final t2 = makeTask('t2', 'loc-2', 'SE B');
      const dayKey = '2026-03-10';
      final fakeService = _FakeConflictService(
        conflictSummary: {
          'exec-1_$dayKey': const ConflictInfo(hasConflict: true, descriptions: ['SE A', 'SE B']),
        },
        eventsByDay: {
          dayKey: [
            ExecutionEventFromBackend(
              executorId: 'exec-1',
              executorNome: 'João Silva',
              day: day10,
              locationKey: 'loc-1',
              taskId: 't1',
              description: 'SE A — Inspeção t1',
            ),
            ExecutionEventFromBackend(
              executorId: 'exec-1',
              executorNome: 'João Silva',
              day: day10,
              locationKey: 'loc-2',
              taskId: 't2',
              description: 'SE B — Inspeção t2',
            ),
          ],
        },
        acceptances: [
          ConflictAcceptance(
            id: 'acc-1',
            resourceType: 'EXECUTOR',
            resourceId: 'exec-1',
            resourceNome: 'João Silva',
            taskIdA: 't1',
            taskIdB: 't2',
            acceptedAt: day10,
          ),
        ],
      );

      await tester.pumpWidget(
        _buildTestApp(
          ActivityGanttView(
            key: const ValueKey('gantt_accepted'),
            tasks: [t1, t2],
            tasksForConflictDetection: [t1, t2],
            startDate: day10.subtract(const Duration(days: 1)),
            endDate: day10.add(const Duration(days: 1)),
            conflictService: fakeService,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();

      final segments = tester.widgetList<GanttSegmentWidget>(find.byType(GanttSegmentWidget)).toList();
      expect(segments, isNotEmpty);
      for (final seg in segments) {
        expect(seg.conflictDays, isEmpty);
      }
      expect(hasRedExecutorSpan(tester), isFalse);
    });

    testWidgets('atividades no mesmo local não ficam vermelhas no Gantt nem no nome do executor', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final t1 = makeTask('t1', 'loc-1', 'SE A');
      final t2 = makeTask('t2', 'LOC-1', 'SE A');
      const dayKey = '2026-03-10';
      final fakeService = _FakeConflictService(
        conflictSummary: {
          'exec-1_$dayKey': const ConflictInfo(hasConflict: true, descriptions: ['SE A']),
        },
        eventsByDay: {
          dayKey: [
            ExecutionEventFromBackend(
              executorId: 'exec-1',
              executorNome: 'João Silva',
              day: day10,
              locationKey: 'loc-1',
              taskId: 't1',
              description: 'SE A — Inspeção t1',
            ),
            ExecutionEventFromBackend(
              executorId: 'exec-1',
              executorNome: 'João Silva',
              day: day10,
              locationKey: 'LOC-1',
              taskId: 't2',
              description: 'SE A — Inspeção t2',
            ),
          ],
        },
      );

      await tester.pumpWidget(
        _buildTestApp(
          ActivityGanttView(
            key: const ValueKey('gantt_same_loc'),
            tasks: [t1, t2],
            tasksForConflictDetection: [t1, t2],
            startDate: day10.subtract(const Duration(days: 1)),
            endDate: day10.add(const Duration(days: 1)),
            conflictService: fakeService,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();

      final segments = tester.widgetList<GanttSegmentWidget>(find.byType(GanttSegmentWidget)).toList();
      expect(segments, isNotEmpty);
      for (final seg in segments) {
        expect(seg.conflictDays, isEmpty);
      }
      expect(hasRedExecutorSpan(tester), isFalse);
    });

    testWidgets('conflito real em locais distintos sem aceite continua marcando Gantt e executor em vermelho', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final t1 = makeTask('t1', 'loc-1', 'SE A');
      final t2 = makeTask('t2', 'loc-2', 'SE B');
      const dayKey = '2026-03-10';
      final fakeService = _FakeConflictService(
        conflictSummary: {
          'exec-1_$dayKey': const ConflictInfo(hasConflict: true, descriptions: ['SE A', 'SE B']),
        },
        eventsByDay: {
          dayKey: [
            ExecutionEventFromBackend(
              executorId: 'exec-1',
              executorNome: 'João Silva',
              day: day10,
              locationKey: 'loc-1',
              taskId: 't1',
              description: 'SE A — Inspeção t1',
            ),
            ExecutionEventFromBackend(
              executorId: 'exec-1',
              executorNome: 'João Silva',
              day: day10,
              locationKey: 'loc-2',
              taskId: 't2',
              description: 'SE B — Inspeção t2',
            ),
          ],
        },
      );

      await tester.pumpWidget(
        _buildTestApp(
          ActivityGanttView(
            key: const ValueKey('gantt_unaccepted'),
            tasks: [t1, t2],
            tasksForConflictDetection: [t1, t2],
            startDate: day10.subtract(const Duration(days: 1)),
            endDate: day10.add(const Duration(days: 1)),
            conflictService: fakeService,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();

      final segments = tester.widgetList<GanttSegmentWidget>(find.byType(GanttSegmentWidget)).toList();
      expect(segments, isNotEmpty);
      expect(segments.any((seg) => seg.conflictDays?.contains(day10) ?? false), isTrue);
      expect(hasRedExecutorSpan(tester), isTrue);
    });
  });
}
