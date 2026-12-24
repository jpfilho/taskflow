import 'package:flutter/material.dart';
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
import 'package:task2026/widgets/gantt_chart.dart';
import 'package:task2026/widgets/gantt_segment_widget.dart';

class _InMemoryGanttTaskService implements TaskService {
  _InMemoryGanttTaskService(List<Task> initial)
    : _store = List<Task>.from(initial);

  final List<Task> _store;
  bool retornarNullNoUpdate = false;
  bool lancarErroNoUpdate = false;
  int updateCalls = 0;

  @override
  Future<List<Task>> getAllTasks({
    bool aplicarPerfil = true,
    bool ignoreCache = false,
  }) async => List<Task>.from(_store);

  @override
  RealtimeChannel subscribeToTasks({
    required void Function(Task task) onUpsert,
    required void Function(String taskId) onDelete,
  }) => Supabase.instance.client.channel('gantt-teste-sem-inscricao');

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
    if (lancarErroNoUpdate) {
      throw Exception('falha_ficticia_update');
    }
    if (retornarNullNoUpdate) {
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

Task _criarTarefaComTresPeriodos({
  required String id,
  String titulo = 'Inspeção fictícia A',
}) {
  final now = DateTime.now();
  return Task(
    id: id,
    tarefa: titulo,
    status: 'PROG',
    regional: 'Regional fictícia',
    divisao: 'Divisão fictícia',
    tipo: 'INS',
    coordenador: 'Coordenação fictícia',
    dataInicio: DateTime(now.year, now.month, 2, 8, 30),
    dataFim: DateTime(now.year, now.month, 10, 17, 45),
    ganttSegments: [
      GanttSegment(
        dataInicio: DateTime(now.year, now.month, 2, 8, 30),
        dataFim: DateTime(now.year, now.month, 3, 17, 0),
        label: 'A1',
        tipo: 'OUT',
      ),
      GanttSegment(
        dataInicio: DateTime(now.year, now.month, 5, 8, 0),
        dataFim: DateTime(now.year, now.month, 6, 17, 0),
        label: 'A2',
        tipo: 'OUT',
      ),
      GanttSegment(
        dataInicio: DateTime(now.year, now.month, 9, 8, 0),
        dataFim: DateTime(now.year, now.month, 10, 17, 45),
        label: 'A3',
        tipo: 'OUT',
      ),
    ],
  );
}

Finder _segmentoPorId(String taskId, String rotulo) => find.byWidgetPredicate(
  (widget) =>
      widget is GanttSegmentWidget &&
      widget.task.id == taskId &&
      widget.segment.label == rotulo,
);

Future<void> _aguardarQuadros(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 90));
  }
}

Future<void> _montarMain(
  WidgetTester tester,
  TaskService taskService,
) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: TaskFlowTheme.light(),
      home: MainScreen(taskService: taskService),
    ),
  );
  await _aguardarQuadros(tester);
}

Future<void> _desmontarMain(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await Supabase.instance.client.removeAllChannels();
  await tester.pump(const Duration(seconds: 6));
}

Future<void> _acionarExclusaoNoSegmento(
  WidgetTester tester,
  Finder segmento,
) async {
  await tester.longPress(segmento);
  await _aguardarQuadros(tester);
  await tester.tap(find.text('Excluir Período'));
  await _aguardarQuadros(tester);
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
    'Exclusão de A1 na Programação remove imediatamente sem Atualizar dados e preserva dataInicio/dataFim e horários',
    (tester) async {
      final tarefaA = _criarTarefaComTresPeriodos(id: 'tarefa-a-1');
      final inicioOriginal = tarefaA.dataInicio;
      final fimOriginal = tarefaA.dataFim;
      final service = _InMemoryGanttTaskService([tarefaA]);

      await _montarMain(tester, service);
      try {
        await _acionarExclusaoNoSegmento(tester, _segmentoPorId('tarefa-a-1', 'A1'));
        expect(find.textContaining('excluir o período "A1"'), findsOneWidget);
        await tester.tap(find.widgetWithText(ElevatedButton, 'Excluir'));
        await _aguardarQuadros(tester);

        expect(_segmentoPorId('tarefa-a-1', 'A1'), findsNothing);
        expect(_segmentoPorId('tarefa-a-1', 'A2'), findsOneWidget);
        expect(_segmentoPorId('tarefa-a-1', 'A3'), findsOneWidget);

        final persistida = await service.getTaskById('tarefa-a-1');
        expect(persistida!.ganttSegments.map((s) => s.label), ['A2', 'A3']);
        expect(persistida.dataInicio, inicioOriginal);
        expect(persistida.dataFim, fimOriginal);
      } finally {
        await _desmontarMain(tester);
      }
    },
  );

  testWidgets(
    'Com duas linhas de mesmo título, excluir A1 afeta apenas o ID alvo e mantém a outra linha intacta',
    (tester) async {
      final original = _criarTarefaComTresPeriodos(
        id: 'tarefa-a-original',
        titulo: 'Inspeção fictícia A',
      );
      final copia = _criarTarefaComTresPeriodos(
        id: 'tarefa-a-copia',
        titulo: 'Inspeção fictícia A',
      );
      final service = _InMemoryGanttTaskService([original, copia]);

      await _montarMain(tester, service);
      try {
        await _acionarExclusaoNoSegmento(
          tester,
          _segmentoPorId('tarefa-a-copia', 'A1'),
        );
        await tester.tap(find.widgetWithText(ElevatedButton, 'Excluir'));
        await _aguardarQuadros(tester);

        expect(_segmentoPorId('tarefa-a-copia', 'A1'), findsNothing);
        expect(_segmentoPorId('tarefa-a-copia', 'A2'), findsOneWidget);
        expect(_segmentoPorId('tarefa-a-copia', 'A3'), findsOneWidget);

        expect(_segmentoPorId('tarefa-a-original', 'A1'), findsOneWidget);
        expect(_segmentoPorId('tarefa-a-original', 'A2'), findsOneWidget);
        expect(_segmentoPorId('tarefa-a-original', 'A3'), findsOneWidget);

        final origPersistida = await service.getTaskById('tarefa-a-original');
        final copiaPersistida = await service.getTaskById('tarefa-a-copia');
        expect(origPersistida!.ganttSegments.map((s) => s.label), ['A1', 'A2', 'A3']);
        expect(copiaPersistida!.ganttSegments.map((s) => s.label), ['A2', 'A3']);
      } finally {
        await _desmontarMain(tester);
      }
    },
  );

  testWidgets(
    'Falha na gravação ao excluir período exibe erro amigável e mantém a barra na grade',
    (tester) async {
      final tarefaA = _criarTarefaComTresPeriodos(id: 'tarefa-a-erro');
      final service = _InMemoryGanttTaskService([tarefaA])
        ..retornarNullNoUpdate = true;

      await _montarMain(tester, service);
      try {
        await _acionarExclusaoNoSegmento(
          tester,
          _segmentoPorId('tarefa-a-erro', 'A1'),
        );
        await tester.tap(find.widgetWithText(ElevatedButton, 'Excluir'));
        await _aguardarQuadros(tester);

        expect(
          find.text('Não foi possível excluir o período. Tente novamente.'),
          findsOneWidget,
        );
        expect(_segmentoPorId('tarefa-a-erro', 'A1'), findsOneWidget);
        final persistida = await service.getTaskById('tarefa-a-erro');
        expect(persistida!.ganttSegments.map((s) => s.label), ['A1', 'A2', 'A3']);
      } finally {
        await _desmontarMain(tester);
      }
    },
  );

  testWidgets(
    'Regra do último período bloqueia exclusão no Gantt unificado',
    (tester) async {
      final base = _criarTarefaComTresPeriodos(id: 'tarefa-a-ultimo');
      final unico = base.copyWith(ganttSegments: [base.ganttSegments.last]);
      final service = _InMemoryGanttTaskService([unico]);

      await _montarMain(tester, service);
      try {
        await _acionarExclusaoNoSegmento(
          tester,
          _segmentoPorId('tarefa-a-ultimo', 'A3'),
        );
        expect(
          find.text('Não é possível excluir o último período da tarefa!'),
          findsOneWidget,
        );
        expect(_segmentoPorId('tarefa-a-ultimo', 'A3'), findsOneWidget);
        expect(service.updateCalls, 0);
      } finally {
        await _desmontarMain(tester);
      }
    },
  );

  testWidgets(
    'GanttChart isolado aciona onTaskUpdated imediatamente sem truncar dataInicio/dataFim',
    (tester) async {
      final now = DateTime.now();
      var tarefaAtual = _criarTarefaComTresPeriodos(id: 'tarefa-isolada-1');
      final inicioOriginal = tarefaAtual.dataInicio;
      final fimOriginal = tarefaAtual.dataFim;
      final service = _InMemoryGanttTaskService([tarefaAtual]);
      Task? recebidaNoCallback;
      final vertical = ScrollController();
      addTearDown(vertical.dispose);

      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: TaskFlowTheme.light(),
          home: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: GanttChart(
                tasks: [tarefaAtual],
                scrollController: vertical,
                startDate: DateTime(now.year, now.month, 1),
                endDate: DateTime(now.year, now.month + 1, 0),
                taskService: service,
                onTaskUpdated: (updated) {
                  recebidaNoCallback = updated;
                  setState(() => tarefaAtual = updated);
                },
              ),
            ),
          ),
        ),
      );
      await _aguardarQuadros(tester);

      final barras = find.byWidgetPredicate(
        (widget) => widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith('segment_tarefa-isolada-1_'),
      );
      final barraA1 = find.byWidgetPredicate(
        (widget) => widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith('segment_tarefa-isolada-1_0_'),
      );
      expect(barras, findsNWidgets(3));
      expect(barraA1, findsOneWidget);
      await tester.longPress(barraA1);
      await _aguardarQuadros(tester);
      await tester.tap(find.text('Excluir Período'));
      await _aguardarQuadros(tester);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Excluir'));
      await _aguardarQuadros(tester);

      expect(recebidaNoCallback, isNotNull);
      expect(recebidaNoCallback!.ganttSegments.map((s) => s.label), ['A2', 'A3']);
      expect(recebidaNoCallback!.dataInicio, inicioOriginal);
      expect(recebidaNoCallback!.dataFim, fimOriginal);
      expect(barras, findsNWidgets(2));
      await _desmontarMain(tester);
    },
  );
}
