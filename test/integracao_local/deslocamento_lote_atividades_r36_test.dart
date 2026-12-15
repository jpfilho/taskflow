import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/utils/task_date_shift.dart';
import 'package:task2026/widgets/activity_gantt_view.dart';
import 'package:task2026/widgets/task_batch_date_shift_dialog.dart';
import 'package:task2026/widgets/task_table.dart';

Task _buildTask({
  required String id,
  required String title,
  String status = 'PROG',
  required DateTime inicio,
  required DateTime fim,
  List<GanttSegment> segments = const [],
  List<ExecutorPeriod> executorPeriods = const [],
  List<FrotaPeriod> frotaPeriods = const [],
}) {
  return Task(
    id: id,
    status: status,
    regional: 'REGIONAL NORDESTE',
    divisao: 'NEPTRFMT',
    segmento: 'LINHAS',
    locais: const ['SE ALFA'],
    tipo: 'PATRULHAMENTO',
    tarefa: title,
    equipes: const ['EQUIPE A'],
    executores: const ['JOÃO'],
    coordenador: 'TALLES',
    dataInicio: inicio,
    dataFim: fim,
    ganttSegments: segments,
    executorPeriods: executorPeriods,
    frotaPeriods: frotaPeriods,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    try {
      await Supabase.initialize(
        url: 'http://127.0.0.1:9',
        anonKey: 'r36-fixture-key',
        authOptions: const FlutterAuthClientOptions(
          autoRefreshToken: false,
          detectSessionInUri: false,
          localStorage: EmptyLocalStorage(),
        ),
      );
    } catch (_) {}
  });

  group('R36 — Motor TaskDateShiftPlanner', () {
    test(
      'desloca em dias corridos (+7 e -5) preservando horários, segmentos, executores e frotas',
      () {
        final seg = GanttSegment(
          dataInicio: DateTime(2026, 12, 10, 7, 30),
          dataFim: DateTime(2026, 12, 11, 16, 45),
          label: 'Execução',
          tipo: 'BEA',
        );
        final execPeriod = ExecutorPeriod(
          executorId: 'exec-1',
          executorNome: 'JOÃO',
          periods: [
            GanttSegment(
              dataInicio: DateTime(2026, 12, 10, 8, 0),
              dataFim: DateTime(2026, 12, 10, 17, 0),
              label: 'Dia 1',
              tipo: 'BEA',
            ),
          ],
        );
        final frotaPeriod = FrotaPeriod(
          frotaId: 'frota-1',
          frotaNome: 'L200',
          periods: [
            GanttSegment(
              dataInicio: DateTime(2026, 12, 10, 6, 30),
              dataFim: DateTime(2026, 12, 12, 18, 0),
              label: 'Deslocamento',
              tipo: 'BEA',
              tipoPeriodo: 'DESLOCAMENTO',
            ),
          ],
        );
        final task = _buildTask(
          id: 't1',
          title: 'Inspeção LT 01',
          inicio: DateTime(2026, 12, 10, 7, 30),
          fim: DateTime(2026, 12, 12, 18, 0),
          segments: [seg],
          executorPeriods: [execPeriod],
          frotaPeriods: [frotaPeriod],
        );

        final avanco = TaskDateShiftPlanner.planejarDeslocamentoTarefa(task, 7);
        expect(avanco.shifted.dataInicio, DateTime(2026, 12, 17, 7, 30));
        expect(avanco.shifted.dataFim, DateTime(2026, 12, 19, 18, 0));
        expect(
          avanco.shifted.ganttSegments.first.dataInicio,
          DateTime(2026, 12, 17, 7, 30),
        );
        expect(
          avanco.shifted.executorPeriods.first.periods.first.dataFim,
          DateTime(2026, 12, 17, 17, 0),
        );
        expect(
          avanco.shifted.frotaPeriods.first.periods.first.dataInicio,
          DateTime(2026, 12, 17, 6, 30),
        );
        expect(avanco.shifted.locais, task.locais);
        expect(avanco.shifted.coordenador, task.coordenador);

        final recuo = TaskDateShiftPlanner.planejarDeslocamentoTarefa(task, -5);
        expect(recuo.shifted.dataInicio, DateTime(2026, 12, 5, 7, 30));
        expect(recuo.shifted.dataFim, DateTime(2026, 12, 7, 18, 0));
      },
    );

    test(
      'calcula delta por nova data inicial e ajusta sábado/domingo conforme direção',
      () {
        final tA = _buildTask(
          id: 'a',
          title: 'Atividade A',
          inicio: DateTime(2026, 12, 7, 8, 0), // segunda
          fim: DateTime(2026, 12, 8, 17, 0), // terça
        );
        final tB = _buildTask(
          id: 'b',
          title: 'Atividade B',
          inicio: DateTime(2026, 12, 10, 8, 0), // quinta (+3d depois de A)
          fim: DateTime(2026, 12, 11, 17, 0),
        );

        final delta = TaskDateShiftPlanner.calcularDeltaPorNovaDataInicio(
          [tB, tA],
          DateTime(2026, 12, 21), // +14d
        );
        expect(delta, 14);

        // Deslocar segunda (07/12) +5d cai sábado (12/12) -> com ajuste vai p/ segunda (14/12).
        final adjFrente = TaskDateShiftPlanner.planejarDeslocamentoTarefa(
          tA,
          5,
          ajustarFimDeSemana: true,
        );
        expect(adjFrente.ajustouFimDeSemana, isTrue);
        expect(adjFrente.shifted.dataInicio, DateTime(2026, 12, 14, 8, 0));
        expect(adjFrente.shifted.dataFim, DateTime(2026, 12, 15, 17, 0));

        // Deslocar segunda (07/12) -2d cai sábado (05/12) -> ao antecipar volta p/ sexta (04/12).
        final adjTras = TaskDateShiftPlanner.planejarDeslocamentoTarefa(
          tA,
          -2,
          ajustarFimDeSemana: true,
        );
        expect(adjTras.ajustouFimDeSemana, isTrue);
        expect(adjTras.shifted.dataInicio, DateTime(2026, 12, 4, 8, 0));

        expect(
          TaskDateShiftPlanner.excedeToleranciaSap(
            DateTime(2026, 12, 20, 8, 0),
            DateTime(2026, 12, 19, 23, 59),
          ),
          isTrue,
        );
        expect(
          TaskDateShiftPlanner.excedeToleranciaSap(
            DateTime(2026, 12, 19, 18, 0),
            DateTime(2026, 12, 19, 0, 0),
          ),
          isFalse,
        );
      },
    );
  });

  group('R36 — Modal e fluxos na Tabela e Gantt', () {
    testWidgets(
      'TaskBatchDateShiftDialog renderiza sem travas por status em Claro, Escuro e AXIA (1440x900 e 390x844)',
      (tester) async {
        final tasks = [
          _buildTask(
            id: 't1',
            title: 'Tarefa PROG',
            status: 'PROG',
            inicio: DateTime(2026, 12, 7, 8, 0),
            fim: DateTime(2026, 12, 8, 17, 0),
          ),
          _buildTask(
            id: 't2',
            title: 'Tarefa ANDA',
            status: 'ANDA',
            inicio: DateTime(2026, 12, 9, 8, 0),
            fim: DateTime(2026, 12, 10, 17, 0),
          ),
          _buildTask(
            id: 't3',
            title: 'Tarefa CONC',
            status: 'CONC',
            inicio: DateTime(2026, 12, 11, 8, 0),
            fim: DateTime(2026, 12, 12, 17, 0),
          ),
        ];

        final cenarios = <(Size, ThemeData)>[
          (const Size(1440, 900), TaskFlowTheme.light()),
          (const Size(390, 844), TaskFlowTheme.dark()),
          (const Size(1440, 900), TaskFlowTheme.axia()),
        ];

        for (final (sz, theme) in cenarios) {
          tester.view.physicalSize = sz;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: TaskBatchDateShiftDialog(
                  tasks: tasks,
                  menorToleranciaPorTarefa: {
                    't1': DateTime(2026, 12, 12),
                  },
                  onApply: (_, __, ___, ____) async =>
                      const TaskBatchShiftOutcome(
                        snapshotsAplicados: [],
                        falhas: [],
                      ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.text('Deslocar Atividades no Tempo'), findsOneWidget);
          expect(find.text('3 selecionadas'), findsOneWidget);
          await tester.scrollUntilVisible(
            find.text('Tarefa PROG'),
            120,
            scrollable: find.byType(Scrollable).first,
          );
          expect(find.text('Tarefa PROG'), findsOneWidget);
          expect(find.text('Passa tolerância SAP (12/12/2026)'), findsOneWidget);
          await tester.scrollUntilVisible(
            find.text('Tarefa CONC'),
            120,
            scrollable: find.byType(Scrollable).first,
          );
          expect(find.text('Tarefa ANDA'), findsOneWidget);
          expect(find.text('Tarefa CONC'), findsOneWidget);
        }
      },
    );

    testWidgets(
      'TaskTable permite selecionar tarefas, aplicar deslocamento e desfazer em 1 clique',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final vCtrl = ScrollController();
        final hCtrl = ScrollController();
        addTearDown(vCtrl.dispose);
        addTearDown(hCtrl.dispose);

        final tasks = [
          _buildTask(
            id: 't-table-1',
            title: 'Inspeção Alfa',
            status: 'PROG',
            inicio: DateTime(2026, 12, 10, 8, 0),
            fim: DateTime(2026, 12, 11, 17, 0),
          ),
          _buildTask(
            id: 't-table-2',
            title: 'Inspeção Beta',
            status: 'ANDA',
            inicio: DateTime(2026, 12, 12, 8, 0),
            fim: DateTime(2026, 12, 13, 17, 0),
          ),
        ];

        List<Task>? tarefasEnviadas;
        int? deltaEnviado;
        bool? weekendEnviado;
        int reloadCount = 0;
        int undoCalls = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: TaskTable(
                tasks: tasks,
                scrollController: vCtrl,
                horizontalController: hCtrl,
                canBatchShiftDates: true,
                onBatchDatesShifted: () async {
                  reloadCount++;
                },
                batchShiftExecutor: (
                  selecionadas,
                  deltaDias,
                  ajustarFimDeSemana,
                  onProgress,
                ) async {
                  tarefasEnviadas = selecionadas;
                  deltaEnviado = deltaDias;
                  weekendEnviado = ajustarFimDeSemana;
                  onProgress(selecionadas.length, selecionadas.length);
                  return TaskBatchShiftOutcome(
                    snapshotsAplicados: selecionadas
                        .map(TaskDateSnapshot.fromTask)
                        .toList(),
                    falhas: const [],
                  );
                },
                batchUndoExecutor: (snapshots, onProgress) async {
                  undoCalls += snapshots.length;
                  return (
                    restauradas: snapshots.length,
                    falhas: const <({String taskId, String tarefa})>[],
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('task-batch-toggle-select-btn')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('task-batch-selection-bar')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const ValueKey('task-batch-row-checkbox-t-table-1')),
        );
        await tester.tap(
          find.byKey(const ValueKey('task-batch-row-checkbox-t-table-2')),
        );
        await tester.pumpAndSettle();

        expect(find.text('2 selecionadas'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('batch-open-shift-dialog-btn')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('task-batch-date-shift-dialog')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('shift-shortcut-14')));
        await tester.tap(find.byKey(const ValueKey('shift-weekend-switch')));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('shift-dialog-confirm-btn')),
        );
        await tester.pumpAndSettle();

        expect(tarefasEnviadas?.length, 2);
        expect(deltaEnviado, 14);
        expect(weekendEnviado, isTrue);
        expect(reloadCount, 1);

        // Barra agora exibe Desfazer último deslocamento (2)
        expect(
          find.byKey(const ValueKey('batch-undo-shift-btn')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('batch-undo-shift-btn')));
        await tester.pumpAndSettle();

        expect(undoCalls, 2);
        expect(reloadCount, 2);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ActivityGanttView habilita seleção múltipla e deslocamento em lote preservando layout',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final tasks = [
          _buildTask(
            id: 't-gantt-1',
            title: 'Gantt Lote 1',
            status: 'CONC',
            inicio: DateTime(2026, 12, 10, 8, 0),
            fim: DateTime(2026, 12, 11, 17, 0),
          ),
        ];

        var aplicado = false;
        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: ActivityGanttView(
                tasks: tasks,
                startDate: DateTime(2026, 12, 1),
                endDate: DateTime(2026, 12, 31),
                canBatchShiftDates: true,
                batchShiftExecutor: (selecionadas, deltaDias, _, __) async {
                  aplicado = selecionadas.length == 1 && deltaDias == 7;
                  return TaskBatchShiftOutcome(
                    snapshotsAplicados: selecionadas
                        .map(TaskDateSnapshot.fromTask)
                        .toList(),
                    falhas: const [],
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('task-batch-toggle-select-btn')),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('task-batch-row-checkbox-t-gantt-1')),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('batch-open-shift-dialog-btn')),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('shift-dialog-confirm-btn')),
        );
        await tester.pumpAndSettle();

        expect(aplicado, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
