import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/main.dart' show MainScreen;
import 'package:task2026/models/task.dart';
import 'package:task2026/services/auth_service_simples.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/services/usuario_service.dart';
import 'package:task2026/widgets/activity_gantt_view.dart';
import 'package:task2026/widgets/gantt_segment_widget.dart';
import 'package:task2026/widgets/header_bar.dart';

class _InMemoryGroupDragTaskService implements TaskService {
  _InMemoryGroupDragTaskService(List<Task> initial)
    : _store = List<Task>.from(initial);

  final List<Task> _store;
  final Set<String> failUpdateIds = <String>{};
  final Set<String> throwGetByIdIds = <String>{};
  int updateCalls = 0;

  void substituirSemNotificar(Task updated) {
    final idx = _store.indexWhere((t) => t.id == updated.id);
    if (idx != -1) _store[idx] = updated;
  }

  @override
  List<Task> get tasks => List.unmodifiable(_store);

  @override
  Future<List<Task>> getAllTasks({
    bool aplicarPerfil = true,
    bool ignoreCache = false,
  }) async => List<Task>.from(_store);

  @override
  Future<List<Task>> filterTasks({
    List<String>? status,
    List<String>? regional,
    List<String>? divisao,
    List<String>? local,
    List<String>? tipo,
    List<String>? executor,
    List<String>? coordenador,
    List<String>? frota,
    DateTime? dataInicioMin,
    DateTime? dataFimMax,
    bool forceRefresh = false,
  }) async => List<Task>.from(_store);

  @override
  Future<Task?> getTaskById(String id) async {
    if (throwGetByIdIds.contains(id)) {
      throw Exception('falha_getTaskById_$id');
    }
    for (final t in _store) {
      if (t.id == id) return t;
    }
    return null;
  }

  @override
  Future<List<Task>> getSubtasks(String parentId) async =>
      _store.where((t) => t.parentId == parentId).toList();

  @override
  Future<Task?> updateTask(String id, Task task) async {
    updateCalls++;
    if (failUpdateIds.contains(id)) {
      return null;
    }
    final idx = _store.indexWhere((t) => t.id == id);
    if (idx == -1) return null;
    _store[idx] = task;
    return task;
  }

  @override
  Future<Map<String, List<Task>>> getConcorrentesMesmoLocalPeriodo({
    required List<Task> minhasTarefas,
    required DateTime dataInicioMin,
    required DateTime dataFimMax,
  }) async => const {};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Task _criarTarefaA(
  DateTime baseMonth, {
  String id = 'tarefa-a',
  String titulo = 'Inspeção fictícia A',
}) {
  return Task(
    id: id,
    tarefa: titulo,
    status: 'PROG',
    regional: 'Regional fictícia',
    divisao: 'Divisão fictícia',
    tipo: 'INS',
    coordenador: 'Coordenação fictícia',
    observacoes: 'Observação exclusiva da tarefa original A.',
    dataInicio: DateTime(baseMonth.year, baseMonth.month, 2, 8, 30, 15),
    dataFim: DateTime(baseMonth.year, baseMonth.month, 10, 17, 45, 30),
    ganttSegments: [
      GanttSegment(
        dataInicio: DateTime(baseMonth.year, baseMonth.month, 2, 8, 30, 15),
        dataFim: DateTime(baseMonth.year, baseMonth.month, 3, 17, 0),
        label: 'A1',
        tipo: 'OUT',
      ),
      GanttSegment(
        dataInicio: DateTime(baseMonth.year, baseMonth.month, 5, 8, 0),
        dataFim: DateTime(baseMonth.year, baseMonth.month, 6, 17, 0),
        label: 'A2',
        tipo: 'OUT',
      ),
      GanttSegment(
        dataInicio: DateTime(baseMonth.year, baseMonth.month, 9, 8, 0),
        dataFim: DateTime(baseMonth.year, baseMonth.month, 10, 17, 45, 30),
        label: 'A3',
        tipo: 'OUT',
      ),
    ],
  );
}

Task _criarTarefaB(DateTime baseMonth) {
  return Task(
    id: 'tarefa-b',
    tarefa: 'Manutenção fictícia B',
    status: 'PROG',
    regional: 'Regional fictícia',
    divisao: 'Divisão fictícia',
    tipo: 'MAN',
    coordenador: 'Coordenação fictícia',
    dataInicio: DateTime(baseMonth.year, baseMonth.month, 4, 8, 0),
    dataFim: DateTime(baseMonth.year, baseMonth.month, 12, 17, 0),
    ganttSegments: [
      GanttSegment(
        dataInicio: DateTime(baseMonth.year, baseMonth.month, 4, 8, 0),
        dataFim: DateTime(baseMonth.year, baseMonth.month, 5, 17, 0),
        label: 'B1',
        tipo: 'OUT',
      ),
      GanttSegment(
        dataInicio: DateTime(baseMonth.year, baseMonth.month, 11, 8, 0),
        dataFim: DateTime(baseMonth.year, baseMonth.month, 12, 17, 0),
        label: 'B2',
        tipo: 'OUT',
      ),
    ],
  );
}

Finder _barra(String taskId, String label) => find.byWidgetPredicate(
  (w) => w is GanttSegmentWidget && w.task.id == taskId && w.segment.label == label,
);

Future<void> _aguardar(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 90));
  }
}

Future<void> _montarMain(WidgetTester tester, TaskService service) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: TaskFlowTheme.light(),
      home: MainScreen(taskService: service),
    ),
  );
  await _aguardar(tester);
}

Future<void> _desmontar(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await Supabase.instance.client.removeAllChannels();
  await tester.pump(const Duration(seconds: 6));
}

Future<void> _clicarComModificador(
  WidgetTester tester,
  Finder barra, {
  LogicalKeyboardKey? modificador,
}) async {
  if (modificador != null) {
    await tester.sendKeyDownEvent(modificador);
  }
  try {
    await tester.tap(barra);
    await _aguardar(tester);
  } finally {
    if (modificador != null) {
      await tester.sendKeyUpEvent(modificador);
    }
  }
}

Future<void> _arrastarBarra(
  WidgetTester tester,
  Finder barra, {
  required int dias,
  bool pelaBordaDireita = false,
}) async {
  final widget = tester.widget<GanttSegmentWidget>(barra);
  final gesto = tester.widget<GestureDetector>(
    find
        .descendant(
          of: barra,
          matching: find.byWidgetPredicate(
            (w) =>
                w is GestureDetector &&
                w.onPanStart != null &&
                w.onPanEnd != null,
          ),
        )
        .first,
  );
  final inicio = Offset(
    pelaBordaDireita ? widget.barWidth - 2 : widget.barWidth / 2,
    12,
  );
  final movimento = Offset(widget.dayWidth * dias, 0);
  gesto.onPanStart!(DragStartDetails(localPosition: inicio));
  gesto.onPanUpdate!(
    DragUpdateDetails(
      delta: movimento,
      globalPosition: inicio + movimento,
      localPosition: inicio + movimento,
    ),
  );
  gesto.onPanEnd!(DragEndDetails());
  await _aguardar(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    try {
      await Supabase.initialize(
        url: 'http://127.0.0.1:9',
        anonKey: 'laboratorio-ficticio',
        authOptions: const FlutterAuthClientOptions(
          autoRefreshToken: false,
          detectSessionInUri: false,
          localStorage: EmptyLocalStorage(),
        ),
        httpClient: MockClient(
          (request) async => http.Response(
            '[]',
            200,
            headers: {
              'content-type': 'application/json',
              'content-range': '*/0',
            },
            request: request,
          ),
        ),
        debug: false,
      );
    } catch (_) {}
    await AuthServiceSimples().atualizarUsuarioAtual(
      Usuario(
        id: '00000000-0000-4000-8000-000000000087',
        email: 'laboratorio@taskflow.invalid',
        nome: 'Operador fictício',
        isRoot: true,
      ),
    );
  });

  testWidgets(
    'Seleção conjunta (clique + Shift-clique) na mesma tarefa move A2 e A3 juntas e preserva A1 e horários',
    (tester) async {
      final now = DateTime.now();
      final tarefaA = _criarTarefaA(now);
      final service = _InMemoryGroupDragTaskService([tarefaA]);

      await _montarMain(tester, service);
      try {
        await _clicarComModificador(tester, _barra('tarefa-a', 'A2'));
        expect(find.text('1 período selecionado'), findsOneWidget);

        await _clicarComModificador(
          tester,
          _barra('tarefa-a', 'A3'),
          modificador: LogicalKeyboardKey.shiftLeft,
        );
        expect(find.text('2 períodos selecionados (1 tarefa)'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('selected_gantt_segment_tarefa-a_A2')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('selected_gantt_segment_tarefa-a_A3')),
          findsOneWidget,
        );

        await _arrastarBarra(tester, _barra('tarefa-a', 'A2'), dias: 2);
        expect(find.text('Deslocamento pendente: +2 dias'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('group-drag-confirm-btn')));
        await _aguardar(tester);

        final salva = (await service.getTaskById('tarefa-a'))!;
        expect(salva.ganttSegments[0].dataInicio, tarefaA.ganttSegments[0].dataInicio);
        expect(salva.ganttSegments[0].dataFim, tarefaA.ganttSegments[0].dataFim);
        expect(salva.ganttSegments[1].dataInicio, DateTime(now.year, now.month, 7, 8, 0));
        expect(salva.ganttSegments[1].dataFim, DateTime(now.year, now.month, 8, 17, 0));
        expect(salva.ganttSegments[2].dataInicio, DateTime(now.year, now.month, 11, 8, 0));
        expect(salva.ganttSegments[2].dataFim, DateTime(now.year, now.month, 12, 17, 45, 30));
        expect(service.updateCalls, 1);
      } finally {
        await _desmontar(tester);
      }
    },
  );

  testWidgets(
    'Seleção entre tarefas diferentes (Cmd/Meta-clique) move A1 e B1 juntas atravessando virada de mês',
    (tester) async {
      final now = DateTime.now();
      final tarefaA = _criarTarefaA(now).copyWith(
        ganttSegments: [
          GanttSegment(
            dataInicio: DateTime(now.year, now.month, 1, 8, 0),
            dataFim: DateTime(now.year, now.month, 2, 17, 0),
            label: 'A1',
            tipo: 'OUT',
          ),
          GanttSegment(
            dataInicio: DateTime(now.year, now.month, 8, 8, 0),
            dataFim: DateTime(now.year, now.month, 9, 17, 0),
            label: 'A2',
            tipo: 'OUT',
          ),
        ],
      );
      final tarefaB = _criarTarefaB(now).copyWith(
        ganttSegments: [
          GanttSegment(
            dataInicio: DateTime(now.year, now.month, 1, 8, 0),
            dataFim: DateTime(now.year, now.month, 2, 17, 0),
            label: 'B1',
            tipo: 'OUT',
          ),
          GanttSegment(
            dataInicio: DateTime(now.year, now.month, 10, 8, 0),
            dataFim: DateTime(now.year, now.month, 11, 17, 0),
            label: 'B2',
            tipo: 'OUT',
          ),
        ],
      );
      final service = _InMemoryGroupDragTaskService([tarefaA, tarefaB]);

      await _montarMain(tester, service);
      tester.widget<HeaderBar>(find.byType(HeaderBar)).onDateRangeChanged(
        DateTime(now.year, now.month, 1 - 5),
        DateTime(now.year, now.month + 1, 0),
      );
      await _aguardar(tester);
      try {
        await _clicarComModificador(
          tester,
          _barra('tarefa-a', 'A1'),
          modificador: LogicalKeyboardKey.metaLeft,
        );
        await _clicarComModificador(
          tester,
          _barra('tarefa-b', 'B1'),
          modificador: LogicalKeyboardKey.metaLeft,
        );
        expect(find.text('2 períodos selecionados (2 tarefas)'), findsOneWidget);

        await _arrastarBarra(tester, _barra('tarefa-a', 'A1'), dias: -3);
        await tester.tap(find.byKey(const ValueKey('group-drag-confirm-btn')));
        await _aguardar(tester);

        final salvaA = (await service.getTaskById('tarefa-a'))!;
        final salvaB = (await service.getTaskById('tarefa-b'))!;
        final esperadoIni = DateTime(now.year, now.month, 1 - 3, 8, 0);
        final esperadoFim = DateTime(now.year, now.month, 2 - 3, 17, 0);

        expect(salvaA.ganttSegments[0].dataInicio, esperadoIni);
        expect(salvaA.ganttSegments[0].dataFim, esperadoFim);
        expect(salvaA.ganttSegments[1].dataInicio, tarefaA.ganttSegments[1].dataInicio);

        expect(salvaB.ganttSegments[0].dataInicio, esperadoIni);
        expect(salvaB.ganttSegments[0].dataFim, esperadoFim);
        expect(salvaB.ganttSegments[1].dataInicio, tarefaB.ganttSegments[1].dataInicio);
      } finally {
        await _desmontar(tester);
      }
    },
  );

  testWidgets(
    'Unidade com dois segmentos onde um foi alterado externamente rejeita edição da tarefa sem sobrescrever',
    (tester) async {
      final now = DateTime.now();
      final tarefaA = _criarTarefaA(now);
      final service = _InMemoryGroupDragTaskService([tarefaA]);

      await _montarMain(tester, service);
      try {
        await _clicarComModificador(tester, _barra('tarefa-a', 'A2'));
        await _clicarComModificador(
          tester,
          _barra('tarefa-a', 'A3'),
          modificador: LogicalKeyboardKey.shiftLeft,
        );
        await _arrastarBarra(tester, _barra('tarefa-a', 'A2'), dias: 2);

        // Alteração externa em A3 no serviço antes de clicar em Salvar
        final segmentosExternos = List<GanttSegment>.from(tarefaA.ganttSegments);
        segmentosExternos[2] = segmentosExternos[2].copyWith(
          dataInicio: DateTime(now.year, now.month, 12, 8, 0),
          dataFim: DateTime(now.year, now.month, 13, 17, 45, 30),
        );
        service.substituirSemNotificar(
          tarefaA.copyWith(ganttSegments: segmentosExternos),
        );

        await tester.tap(find.byKey(const ValueKey('group-drag-confirm-btn')));
        await _aguardar(tester);

        // Nenhuma gravação foi executada e a edição externa de A3 foi preservada
        expect(service.updateCalls, 0);
        final atual = (await service.getTaskById('tarefa-a'))!;
        expect(atual.ganttSegments[1].dataInicio, tarefaA.ganttSegments[1].dataInicio);
        expect(atual.ganttSegments[2].dataInicio, DateTime(now.year, now.month, 12, 8, 0));
        expect(
          find.textContaining('período alterado externamente antes da gravação'),
          findsWidgets,
        );
        expect(find.textContaining('(tarefa-a)'), findsWidgets);
      } finally {
        await _desmontar(tester);
      }
    },
  );

  testWidgets(
    'Falha parcial em duas tarefas: A persiste, B falha com aviso por ID e sem reversão integral por snapshot',
    (tester) async {
      final now = DateTime.now();
      final tarefaA = _criarTarefaA(now);
      final tarefaB = _criarTarefaB(now);
      final service = _InMemoryGroupDragTaskService([tarefaA, tarefaB])
        ..failUpdateIds.add('tarefa-b');

      await _montarMain(tester, service);
      try {
        await _clicarComModificador(tester, _barra('tarefa-a', 'A2'));
        await _clicarComModificador(
          tester,
          _barra('tarefa-b', 'B1'),
          modificador: LogicalKeyboardKey.shiftLeft,
        );
        await _arrastarBarra(tester, _barra('tarefa-a', 'A2'), dias: 2);
        await tester.tap(find.byKey(const ValueKey('group-drag-confirm-btn')));
        await _aguardar(tester);

        final aposA = (await service.getTaskById('tarefa-a'))!;
        final aposB = (await service.getTaskById('tarefa-b'))!;
        expect(aposA.ganttSegments[1].dataInicio, DateTime(now.year, now.month, 7, 8, 0));
        expect(aposB.ganttSegments[0].dataInicio, tarefaB.ganttSegments[0].dataInicio);

        expect(find.textContaining('Falha parcial ao mover períodos'), findsWidgets);
        expect(find.textContaining('1 tarefa(s) salva(s) e 1 com falha'), findsWidgets);
        expect(find.textContaining('Manutenção fictícia B (tarefa-b)'), findsWidgets);
        expect(find.textContaining('não garante transação atômica'), findsWidgets);
        expect(find.text('Reverter salvas'), findsNothing);
        expect(
          find.byKey(const ValueKey('selected_gantt_segment_tarefa-b_B1')),
          findsOneWidget,
        );
      } finally {
        await _desmontar(tester);
      }
    },
  );

  testWidgets(
    'Falha parcial com chave desatualizada informa como selecionar novamente',
    (tester) async {
      final hoje = DateTime.now();
      final original = _criarTarefaA(hoje);
      final outra = _criarTarefaB(hoje);
      final service = _InMemoryGroupDragTaskService([original, outra]);
      await _montarMain(tester, service);
      try {
        await _clicarComModificador(tester, _barra('tarefa-a', 'A2'));
        await _clicarComModificador(
          tester,
          _barra('tarefa-b', 'B2'),
          modificador: LogicalKeyboardKey.shiftLeft,
        );
        await _arrastarBarra(tester, _barra('tarefa-b', 'B2'), dias: 3);
        final externa = original.ganttSegments[1].copyWith(
          dataFim: DateTime(hoje.year, hoje.month, 7, 17),
        );
        final periodos = [...original.ganttSegments]..[1] = externa;
        service.substituirSemNotificar(
          original.copyWith(ganttSegments: periodos),
        );
        await tester.tap(find.byKey(const ValueKey('group-drag-confirm-btn')));
        await _aguardar(tester);

        final a = (await service.getTaskById('tarefa-a'))!;
        final b = (await service.getTaskById('tarefa-b'))!;
        expect(a.ganttSegments[1].dataFim, externa.dataFim);
        expect(
          b.ganttSegments[1].dataInicio,
          outra.ganttSegments[1].dataInicio.add(const Duration(days: 3)),
        );
        expect(find.textContaining('Falha parcial ao mover períodos'), findsWidgets);
        expect(find.byKey(const ValueKey('selected_gantt_segment_tarefa-a_A2')), findsNothing);
        expect(find.textContaining('ainda selecionados'), findsNothing);
        expect(find.textContaining('selecione novamente'), findsWidgets);
      } finally {
        await _desmontar(tester);
      }
    },
  );

  testWidgets(
    'Exceção em getTaskById e na recarga libera _isSavingGroupDrag e reporta falhas distintas para títulos iguais por ID',
    (tester) async {
      final now = DateTime.now();
      final tarefa1 = _criarTarefaA(now, id: 'dup-id-1', titulo: 'Inspeção fictícia A');
      final tarefa2 = _criarTarefaA(now, id: 'dup-id-2', titulo: 'Inspeção fictícia A');
      final service = _InMemoryGroupDragTaskService([tarefa1, tarefa2])
        ..throwGetByIdIds.addAll(['dup-id-1', 'dup-id-2']);

      var recargaLancaErro = false;
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: TaskFlowTheme.light(),
          home: Scaffold(
            body: ActivityGanttView(
              tasks: [tarefa1, tarefa2],
              startDate: DateTime(now.year, now.month, 1),
              endDate: DateTime(now.year, now.month + 1, 0),
              taskService: service,
              canBatchShiftDates: true,
              onBatchDatesShifted: () async {
                if (recargaLancaErro) {
                  throw Exception('falha_recarga_ficticia');
                }
              },
            ),
          ),
        ),
      );
      await _aguardar(tester);

      try {
        await _clicarComModificador(tester, _barra('dup-id-1', 'A2'));
        await _clicarComModificador(
          tester,
          _barra('dup-id-2', 'A2'),
          modificador: LogicalKeyboardKey.shiftLeft,
        );
        await _arrastarBarra(tester, _barra('dup-id-1', 'A2'), dias: 2);
        await tester.tap(find.byKey(const ValueKey('group-drag-confirm-btn')));
        await _aguardar(tester);

        // Ambas reportadas por ID (2 tarefas com falha, não colapsadas pelo título igual)
        expect(find.textContaining('2 tarefa(s) com falha'), findsWidgets);
        expect(find.textContaining('dup-id-1'), findsWidgets);
        expect(find.textContaining('dup-id-2'), findsWidgets);

        expect(find.textContaining('selecione novamente'), findsWidgets);
        expect(
          find.byKey(const ValueKey('group-select-clear-btn')),
          findsNothing,
        );

        // Sem versão consultada, as barras precisam ser selecionadas novamente.
        service.throwGetByIdIds.clear();
        recargaLancaErro = true;

        await _clicarComModificador(tester, _barra('dup-id-1', 'A2'));
        await _clicarComModificador(
          tester,
          _barra('dup-id-2', 'A2'),
          modificador: LogicalKeyboardKey.shiftLeft,
        );

        await _arrastarBarra(tester, _barra('dup-id-1', 'A2'), dias: 2);
        await tester.tap(find.byKey(const ValueKey('group-drag-confirm-btn')));
        await _aguardar(tester);

        expect(service.updateCalls, 2);
        expect(find.textContaining('falha ao atualizar a grade'), findsWidgets);
        // Botão Limpar seleção continua ativo (estado de gravação liberado)
        final clearBtn = tester.widget<OutlinedButton>(
          find.byKey(const ValueKey('group-select-clear-btn')),
        );
        expect(clearBtn.onPressed, isNotNull);
      } finally {
        await _desmontar(tester);
      }
    },
  );

  testWidgets(
    'Esc cancela arraste pendente sem gravar, segundo Esc limpa seleção e canBatchShiftDates: false bloqueia arraste',
    (tester) async {
      final now = DateTime.now();
      final tarefaA = _criarTarefaA(now);
      final service = _InMemoryGroupDragTaskService([tarefaA]);

      await _montarMain(tester, service);
      try {
        await _clicarComModificador(tester, _barra('tarefa-a', 'A2'));
        await _clicarComModificador(
          tester,
          _barra('tarefa-a', 'A3'),
          modificador: LogicalKeyboardKey.controlLeft,
        );
        await _arrastarBarra(tester, _barra('tarefa-a', 'A2'), dias: 2);
        expect(find.byKey(const ValueKey('group-drag-confirm-btn')), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await _aguardar(tester);
        expect(find.byKey(const ValueKey('group-drag-confirm-btn')), findsNothing);
        expect(find.text('2 períodos selecionados (1 tarefa)'), findsOneWidget);
        expect(service.updateCalls, 0);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await _aguardar(tester);
        expect(
          find.byKey(const ValueKey('gantt-group-segment-selection-bar')),
          findsNothing,
        );
      } finally {
        await _desmontar(tester);
      }

      // Permissão somente leitura bloqueia arraste coordenado
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: TaskFlowTheme.light(),
          home: Scaffold(
            body: ActivityGanttView(
              tasks: [tarefaA],
              startDate: DateTime(now.year, now.month, 1),
              endDate: DateTime(now.year, now.month + 1, 0),
              taskService: service,
              canBatchShiftDates: false,
            ),
          ),
        ),
      );
      await _aguardar(tester);
      try {
        await _clicarComModificador(tester, _barra('tarefa-a', 'A2'));
        await _clicarComModificador(
          tester,
          _barra('tarefa-a', 'A3'),
          modificador: LogicalKeyboardKey.shiftLeft,
        );
        await _arrastarBarra(tester, _barra('tarefa-a', 'A2'), dias: 2);
        expect(
          find.text('Você não tem permissão para mover períodos nesta programação.'),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('group-drag-confirm-btn')), findsNothing);
        expect(service.updateCalls, 0);
      } finally {
        await _desmontar(tester);
      }
    },
  );
}
