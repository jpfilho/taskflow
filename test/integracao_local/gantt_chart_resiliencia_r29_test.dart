import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/conflict_service.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/widgets/gantt_chart.dart';

import 'captura_r3.dart';

Task _buildGanttTask({
  required String id,
  required String title,
  String? parentId,
  int segmentsCount = 1,
}) {
  final start = DateTime(2026, 12, 10);
  final end = DateTime(2026, 12, 13);
  final segments = List.generate(
    segmentsCount,
    (index) => GanttSegment(
      label: 'Período ${index + 1}',
      tipo: 'BEA',
      tipoPeriodo: 'EXECUCAO',
      dataInicio: start.add(Duration(days: index * 4)),
      dataFim: end.add(Duration(days: index * 4)),
    ),
  );
  return Task(
    id: id,
    status: 'PROG',
    regional: 'REGIONAL NORDESTE',
    divisao: 'NEPTRFMT',
    segmento: 'SUBESTAÇÕES',
    locais: const ['SE ALFA'],
    tipo: 'Manutenção Preventiva',
    tarefa: title,
    equipes: const ['EQUIPE SE-01'],
    executores: const ['JOÃO SILVA'],
    executorIds: const ['11111111-1111-1111-1111-111111111111'],
    coordenador: 'ENG. LEONARDO',
    parentId: parentId,
    dataInicio: segments.first.dataInicio,
    dataFim: segments.last.dataFim,
    dataAtualizacao: DateTime(2026, 12, 1),
    ganttSegments: segments,
  );
}

class _FakeConflictService implements ConflictService {
  Completer<bool>? firstAvailCompleter;
  bool throwOnSecond = false;
  int availabilityCalls = 0;

  @override
  Future<bool> isBackendAvailable() async {
    availabilityCalls++;
    if (availabilityCalls == 1 && firstAvailCompleter != null) {
      return firstAvailCompleter!.future;
    }
    if (throwOnSecond && availabilityCalls >= 2) {
      throw Exception('internal_conflict_view_timeout');
    }
    return true;
  }

  @override
  Future<Map<String, ConflictInfo>> getConflictsForRange(
    DateTime startDate,
    DateTime endDate, {
    List<String>? executorIds,
  }) async {
    if (availabilityCalls >= 2) {
      return const {
        '11111111-1111-1111-1111-111111111111_2026-12-10': ConflictInfo(
          hasConflict: true,
          descriptions: ['Conflito recente SE BETA'],
        ),
      };
    }
    return const {};
  }

  @override
  Future<Map<String, List<ExecutionEventFromBackend>>>
  getExecutionEventsForRange(
    DateTime startDate,
    DateTime endDate, {
    List<String>? executorIds,
  }) async => const {};

  @override
  Future<bool> isFleetConflictBackendAvailable() async => false;

  @override
  Future<Map<String, ConflictInfo>> getFleetConflictsForRange(
    DateTime startDate,
    DateTime endDate, {
    List<String>? frotaIds,
  }) async => const {};

  @override
  Future<Map<String, List<FleetExecutionEventFromBackend>>>
  getFleetExecutionEventsForRange(
    DateTime startDate,
    DateTime endDate, {
    List<String>? frotaIds,
  }) async => const {};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeGanttTaskService implements TaskService {
  Completer<Task?>? pendingUpdate;
  Task? Function(String id, Task task)? onUpdate;
  int updateCalls = 0;

  Completer<List<Task>>? firstSubtaskCompleter;
  int subtaskCalls = 0;

  @override
  Future<Task?> updateTask(String id, Task task) async {
    updateCalls++;
    if (pendingUpdate != null) {
      return pendingUpdate!.future;
    }
    if (onUpdate != null) {
      return onUpdate!(id, task);
    }
    return task;
  }

  @override
  Future<List<Task>> getSubtasks(String parentId) async {
    subtaskCalls++;
    if (subtaskCalls == 1 && firstSubtaskCompleter != null) {
      return firstSubtaskCompleter!.future;
    }
    return [
      _buildGanttTask(
        id: 'sub-$parentId-$subtaskCalls',
        title: 'Subtarefa $subtaskCalls',
        parentId: parentId,
      ),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrapGanttApp({
  required Widget child,
  ThemeData? theme,
  double textScale = 1.0,
}) {
  final base = theme ?? TaskFlowTheme.light();
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: base.copyWith(textTheme: base.textTheme.apply(fontFamily: 'Roboto')),
    builder: (context, innerChild) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: innerChild!,
    ),
    home: Scaffold(body: child),
  );
}

Future<void> _abrirMenuDoSegmento(WidgetTester tester, String semanticLabel) async {
  final target = find.bySemanticsLabel(semanticLabel).first;
  await tester.longPress(target);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    try {
      await Supabase.initialize(
        url: 'http://127.0.0.1:9',
        anonKey: 'gantt-r29-fixture',
        authOptions: const FlutterAuthClientOptions(
          autoRefreshToken: false,
          detectSessionInUri: false,
          localStorage: EmptyLocalStorage(),
        ),
      );
    } catch (_) {}
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    '_loadBackendConflicts descarta resposta tardia e notifica onConflictsLoaded mesmo após falha',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final scrollController = ScrollController();
      addTearDown(scrollController.dispose);

      final fakeConflicts = _FakeConflictService()
        ..firstAvailCompleter = Completer<bool>();
      int loadedCalls = 0;

      final task = _buildGanttTask(id: 't-conf', title: 'Tarefa Conflito R29');

      await tester.pumpWidget(
        _wrapGanttApp(
          child: GanttChart(
            tasks: [task],
            startDate: DateTime(2026, 12, 1),
            endDate: DateTime(2026, 12, 31),
            scale: GanttScale.daily,
            scrollController: scrollController,
            conflictService: fakeConflicts,
            tasksVersion: 1,
            onConflictsLoaded: () => loadedCalls++,
          ),
        ),
      );
      await tester.pump();
      expect(loadedCalls, 0);

      // Dispara segunda carga mais recente antes da primeira concluir
      await tester.pumpWidget(
        _wrapGanttApp(
          child: GanttChart(
            tasks: [task],
            startDate: DateTime(2026, 12, 1),
            endDate: DateTime(2026, 12, 31),
            scale: GanttScale.daily,
            scrollController: scrollController,
            conflictService: fakeConflicts,
            tasksVersion: 2,
            onConflictsLoaded: () => loadedCalls++,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(loadedCalls, 1);

      // Agora a carga 1 tardia retorna false (indisponível) — não deve sobrescrever nem chamar onConflictsLoaded
      fakeConflicts.firstAvailCompleter!.complete(false);
      await tester.pumpAndSettle();
      expect(loadedCalls, 1);

      // Terceira carga lança exceção — onConflictsLoaded ainda deve ser chamado no finally
      fakeConflicts.throwOnSecond = true;
      await tester.pumpWidget(
        _wrapGanttApp(
          child: GanttChart(
            tasks: [task],
            startDate: DateTime(2026, 12, 1),
            endDate: DateTime(2026, 12, 31),
            scale: GanttScale.daily,
            scrollController: scrollController,
            conflictService: fakeConflicts,
            tasksVersion: 3,
            onConflictsLoaded: () => loadedCalls++,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(loadedCalls, 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'trocar horizontalController em didUpdateWidget sincroniza sem erro nem vazamento',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final verticalController = ScrollController();
      final horizontalA = ScrollController();
      final horizontalB = ScrollController();
      addTearDown(() {
        verticalController.dispose();
        horizontalB.dispose();
      });

      final task = _buildGanttTask(id: 't-hc', title: 'Tarefa Controller R29');

      await tester.pumpWidget(
        _wrapGanttApp(
          child: GanttChart(
            tasks: [task],
            startDate: DateTime(2026, 12, 1),
            endDate: DateTime(2026, 12, 31),
            scale: GanttScale.daily,
            scrollController: verticalController,
            horizontalController: horizontalA,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        _wrapGanttApp(
          child: GanttChart(
            tasks: [task],
            startDate: DateTime(2026, 12, 1),
            endDate: DateTime(2026, 12, 31),
            scale: GanttScale.daily,
            scrollController: verticalController,
            horizontalController: horizontalB,
          ),
        ),
      );
      await tester.pumpAndSettle();

      horizontalB.jumpTo(40);
      await tester.pump();
      horizontalA.dispose();

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Editar Período bloqueia duplo clique, mantém diálogo aberto no erro sem expor exceção bruta e recupera no retry (390x844 1,6x)',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await prepararCapturaR3(tester, mesmoSemCaptura: true);

      final scrollController = ScrollController();
      addTearDown(scrollController.dispose);

      final completer = Completer<Task?>();
      final fakeService = _FakeGanttTaskService()..pendingUpdate = completer;
      Task? updatedCallbackTask;
      final task = _buildGanttTask(id: 't-edit', title: 'Tarefa Editar R29');

      await tester.pumpWidget(
        _wrapGanttApp(
          textScale: 1.6,
          child: GanttChart(
            tasks: [task],
            startDate: DateTime(2026, 12, 1),
            endDate: DateTime(2026, 12, 31),
            scale: GanttScale.daily,
            scrollController: scrollController,
            taskService: fakeService,
            onTaskUpdated: (t) => updatedCallbackTask = t,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _abrirMenuDoSegmento(tester, 'Tarefa Editar R29 — Local: SE ALFA');
      await tester.tap(find.text('Editar Período'));
      await tester.pumpAndSettle();

      expect(find.text('Editar Período'), findsOneWidget);
      expect(find.text('Salvar'), findsOneWidget);

      // Primeiro toque em Salvar inicia requisição; segundo toque durante execução é ignorado
      await tester.tap(find.text('Salvar'));
      await tester.pump();
      expect(find.text('Salvando...'), findsOneWidget);
      await tester.tap(find.text('Salvando...'));
      await tester.pump();
      expect(fakeService.updateCalls, 1);

      // Falha com erro interno — diálogo deve permanecer aberto sem expor detalhe técnico nem falso sucesso
      completer.completeError(Exception('secret_db_constraint_leak'));
      await tester.pumpAndSettle();

      expect(find.text('Editar Período'), findsOneWidget);
      expect(
        find.text('Não foi possível salvar o período. Tente novamente.'),
        findsOneWidget,
      );
      expect(find.textContaining('secret_db_constraint_leak'), findsNothing);
      expect(find.text('Período atualizado com sucesso!'), findsNothing);
      expect(updatedCallbackTask, isNull);
      expect(tester.takeException(), isNull);

      await capturarR3(tester, 'gantt-editar-periodo-erro', pasta: 'r29');

      // Segunda tentativa bem-sucedida fecha o diálogo e confirma atualização
      fakeService.pendingUpdate = null;
      fakeService.onUpdate = (_, updated) => updated;
      await tester.tap(find.text('Salvar'));
      await tester.pumpAndSettle();

      expect(find.text('Editar Período'), findsNothing);
      expect(find.text('Período atualizado com sucesso!'), findsOneWidget);
      expect(updatedCallbackTask, isNotNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Duplicar e Excluir Período não exibem falso sucesso quando updateTask retorna null ou falha',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final scrollController = ScrollController();
      addTearDown(scrollController.dispose);

      final fakeService = _FakeGanttTaskService()
        ..onUpdate = (_, __) => null;
      final task = _buildGanttTask(
        id: 't-dup-del',
        title: 'Tarefa Duplicar Excluir R29',
        segmentsCount: 2,
      );

      await tester.pumpWidget(
        _wrapGanttApp(
          child: GanttChart(
            tasks: [task],
            startDate: DateTime(2026, 12, 1),
            endDate: DateTime(2026, 12, 31),
            scale: GanttScale.daily,
            scrollController: scrollController,
            taskService: fakeService,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Duplicar com retorno null
      await _abrirMenuDoSegmento(
        tester,
        'Tarefa Duplicar Excluir R29 — Local: SE ALFA',
      );
      await tester.tap(find.text('Duplicar Período'));
      await tester.pumpAndSettle();

      expect(
        find.text('Não foi possível duplicar o período. Tente novamente.'),
        findsOneWidget,
      );
      expect(find.textContaining('Período duplicado adicionado'), findsNothing);

      // Excluir com exceção
      fakeService.onUpdate = (_, __) => throw Exception('leak_delete_token');
      await _abrirMenuDoSegmento(
        tester,
        'Tarefa Duplicar Excluir R29 — Local: SE ALFA',
      );
      await tester.tap(find.text('Excluir Período'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Excluir'));
      await tester.pumpAndSettle();

      expect(
        find.text('Não foi possível excluir o período. Tente novamente.'),
        findsOneWidget,
      );
      expect(find.textContaining('excluído com sucesso'), findsNothing);
      expect(find.textContaining('leak_delete_token'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '_loadAllSubtasks ignora resultado tardio após troca de tasks',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final scrollController = ScrollController();
      addTearDown(scrollController.dispose);

      final firstCompleter = Completer<List<Task>>();
      final fakeService = _FakeGanttTaskService()
        ..firstSubtaskCompleter = firstCompleter;

      final task1 = _buildGanttTask(id: 't-sub-1', title: 'Pai 1');
      final task2 = _buildGanttTask(id: 't-sub-2', title: 'Pai 2');

      await tester.pumpWidget(
        _wrapGanttApp(
          child: GanttChart(
            tasks: [task1],
            startDate: DateTime(2026, 12, 1),
            endDate: DateTime(2026, 12, 31),
            scale: GanttScale.daily,
            scrollController: scrollController,
            taskService: fakeService,
            allSubtasksExpanded: true,
          ),
        ),
      );
      await tester.pump();

      // Atualiza lista de tarefas antes da primeira carga de subtarefas finalizar
      await tester.pumpWidget(
        _wrapGanttApp(
          child: GanttChart(
            tasks: [task1, task2],
            startDate: DateTime(2026, 12, 1),
            endDate: DateTime(2026, 12, 31),
            scale: GanttScale.daily,
            scrollController: scrollController,
            taskService: fakeService,
            allSubtasksExpanded: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Completa a primeira carga com lista antiga — deve ser descartada sem erro
      firstCompleter.complete([
        _buildGanttTask(
          id: 'sub-obsoleta',
          title: 'Subtarefa Obsoleta',
          parentId: 't-sub-1',
        ),
      ]);
      await tester.pumpAndSettle();

      expect(find.textContaining('Subtarefa Obsoleta'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
