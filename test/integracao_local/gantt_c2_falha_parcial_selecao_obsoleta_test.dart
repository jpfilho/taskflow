import 'package:flutter/gestures.dart';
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
import 'package:task2026/widgets/gantt_segment_widget.dart';

class _InMemoryPartialStaleTaskService implements TaskService {
  _InMemoryPartialStaleTaskService(List<Task> initial)
    : _store = List<Task>.from(initial);

  final List<Task> _store;
  final Set<String> failUpdateIds = <String>{};
  final Set<String> throwGetByIdIds = <String>{};

  void alterarExternamente(Task updated) {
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
      throw Exception('versao_indisponivel_$id');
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
    if (failUpdateIds.contains(id)) return null;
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

Task _criarTarefaA(DateTime baseMonth) {
  return Task(
    id: 'tarefa-a',
    tarefa: 'Inspeção fictícia A',
    status: 'PROG',
    regional: 'Regional fictícia',
    divisao: 'Divisão fictícia',
    tipo: 'INS',
    coordenador: 'Coordenação fictícia',
    dataInicio: DateTime(baseMonth.year, baseMonth.month, 2, 8, 0),
    dataFim: DateTime(baseMonth.year, baseMonth.month, 10, 17, 0),
    ganttSegments: [
      GanttSegment(
        dataInicio: DateTime(baseMonth.year, baseMonth.month, 2, 8, 0),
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
        dataFim: DateTime(baseMonth.year, baseMonth.month, 10, 17, 0),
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
    dataFim: DateTime(baseMonth.year, baseMonth.month, 8, 17, 0),
    ganttSegments: [
      GanttSegment(
        dataInicio: DateTime(baseMonth.year, baseMonth.month, 4, 8, 0),
        dataFim: DateTime(baseMonth.year, baseMonth.month, 5, 17, 0),
        label: 'B1',
        tipo: 'OUT',
      ),
      GanttSegment(
        dataInicio: DateTime(baseMonth.year, baseMonth.month, 7, 8, 0),
        dataFim: DateTime(baseMonth.year, baseMonth.month, 8, 17, 0),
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

Future<void> _arrastarCentroComMouse(
  WidgetTester tester,
  Finder barra, {
  required int dias,
}) async {
  final widget = tester.widget<GanttSegmentWidget>(barra);
  final rect = tester.getRect(barra);
  final startPos = rect.center;
  final totalDx = widget.dayWidth * dias;
  final gesture = await tester.startGesture(
    startPos,
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump(const Duration(milliseconds: 20));
  for (var i = 1; i <= 6; i++) {
    await gesture.moveTo(Offset(startPos.dx + (totalDx * i / 6), startPos.dy));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await gesture.up();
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
    'Falha parcial com segmento alterado externamente (A2 05-07 + B2 salvo 10-11) não mantém seleção obsoleta e exibe selecione novamente',
    (tester) async {
      final now = DateTime.now();
      final tarefaA = _criarTarefaA(now);
      final tarefaB = _criarTarefaB(now);
      final service = _InMemoryPartialStaleTaskService([tarefaA, tarefaB]);

      await _montarMain(tester, service);
      try {
        await _clicarComModificador(tester, _barra('tarefa-a', 'A2'));
        await _clicarComModificador(
          tester,
          _barra('tarefa-b', 'B2'),
          modificador: LogicalKeyboardKey.shiftLeft,
        );
        await _arrastarCentroComMouse(tester, _barra('tarefa-b', 'B2'), dias: 3);

        // Simula Aba 2 redimensionando A2 para 05-07 antes da Aba 1 salvar
        final segsA = List<GanttSegment>.from(tarefaA.ganttSegments);
        segsA[1] = segsA[1].copyWith(
          dataFim: DateTime(now.year, now.month, 7, 17, 0),
        );
        service.alterarExternamente(tarefaA.copyWith(ganttSegments: segsA));

        await tester.tap(find.byKey(const ValueKey('group-drag-confirm-btn')));
        await _aguardar(tester);

        final aAtual = (await service.getTaskById('tarefa-a'))!;
        final bAtual = (await service.getTaskById('tarefa-b'))!;
        expect(aAtual.ganttSegments[1].dataInicio.day, 5);
        expect(aAtual.ganttSegments[1].dataFim.day, 7);
        expect(bAtual.ganttSegments[1].dataInicio.day, 10);
        expect(bAtual.ganttSegments[1].dataFim.day, 11);

        expect(
          find.byKey(const ValueKey('selected_gantt_segment_tarefa-a_A2')),
          findsNothing,
        );
        expect(find.text('1 período selecionado'), findsNothing);
        expect(
          find.byKey(const ValueKey('gantt-group-segment-selection-bar')),
          findsOneWidget,
        );
        expect(find.textContaining('Falha parcial ao mover períodos'), findsWidgets);
        expect(find.textContaining('selecione novamente'), findsWidgets);
        expect(find.textContaining('ainda selecionados'), findsNothing);
      } finally {
        await _desmontar(tester);
      }
    },
  );

  testWidgets(
    'Falha parcial com versão indisponível (erro em getTaskById de A, B salva) também não mantém seleção de retry para A',
    (tester) async {
      final now = DateTime.now();
      final tarefaA = _criarTarefaA(now);
      final tarefaB = _criarTarefaB(now);
      final service = _InMemoryPartialStaleTaskService([tarefaA, tarefaB])
        ..throwGetByIdIds.add('tarefa-a');

      await _montarMain(tester, service);
      try {
        await _clicarComModificador(tester, _barra('tarefa-a', 'A2'));
        await _clicarComModificador(
          tester,
          _barra('tarefa-b', 'B2'),
          modificador: LogicalKeyboardKey.shiftLeft,
        );
        await _arrastarCentroComMouse(tester, _barra('tarefa-b', 'B2'), dias: 3);
        await tester.tap(find.byKey(const ValueKey('group-drag-confirm-btn')));
        await _aguardar(tester);

        expect(
          find.byKey(const ValueKey('selected_gantt_segment_tarefa-a_A2')),
          findsNothing,
        );
        expect(find.text('1 período selecionado'), findsNothing);
        expect(find.textContaining('selecione novamente'), findsWidgets);
      } finally {
        await _desmontar(tester);
      }
    },
  );

  testWidgets(
    'Falha parcial com chave resolvida antes de updateTask (B2 recusada sem edição externa) mantém B2 marcada e aviso coerente',
    (tester) async {
      final now = DateTime.now();
      final tarefaA = _criarTarefaA(now);
      final tarefaB = _criarTarefaB(now);
      final service = _InMemoryPartialStaleTaskService([tarefaA, tarefaB])
        ..failUpdateIds.add('tarefa-b');

      await _montarMain(tester, service);
      try {
        await _clicarComModificador(tester, _barra('tarefa-a', 'A2'));
        await _clicarComModificador(
          tester,
          _barra('tarefa-b', 'B2'),
          modificador: LogicalKeyboardKey.shiftLeft,
        );
        await _arrastarCentroComMouse(tester, _barra('tarefa-a', 'A2'), dias: 3);
        await tester.tap(find.byKey(const ValueKey('group-drag-confirm-btn')));
        await _aguardar(tester);

        expect(
          find.byKey(const ValueKey('selected_gantt_segment_tarefa-b_B2')),
          findsOneWidget,
        );
        expect(find.text('1 período selecionado'), findsOneWidget);
        expect(find.textContaining('Falha parcial ao mover períodos'), findsWidgets);
        expect(find.textContaining('selecione novamente'), findsWidgets);
      } finally {
        await _desmontar(tester);
      }
    },
  );
}
