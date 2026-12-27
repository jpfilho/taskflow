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

class _InMemoryUxTaskService implements TaskService {
  _InMemoryUxTaskService(List<Task> initial)
    : _store = List<Task>.from(initial);

  final List<Task> _store;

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
    observacoes: 'Observação exclusiva da tarefa original A.',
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

/// Simula arrasto real de ponteiro passando pelo kPanSlop do Flutter
/// (pressionando exatamente no centro ou na borda desejada).
Future<void> _arrastarComMouseReal(
  WidgetTester tester,
  Finder barra, {
  required int dias,
  double? localXOffsetFromLeft,
}) async {
  final widget = tester.widget<GanttSegmentWidget>(barra);
  final rect = tester.getRect(barra);
  final startX = localXOffsetFromLeft != null
      ? rect.left + localXOffsetFromLeft
      : rect.center.dx;
  final startPos = Offset(startX, rect.center.dy);
  final totalDx = widget.dayWidth * dias;

  final gesture = await tester.startGesture(startPos, kind: PointerDeviceKind.mouse);
  await tester.pump(const Duration(milliseconds: 20));
  const steps = 6;
  for (var i = 1; i <= steps; i++) {
    await gesture.moveTo(Offset(startPos.dx + (totalDx * i / steps), startPos.dy));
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
    'Mouse real no centro de barra curta move grupo (+ e -) sem acionar resize; borda intencional ainda redimensiona',
    (tester) async {
      final now = DateTime.now();
      final tarefaA = _criarTarefaA(now);
      final tarefaB = _criarTarefaB(now);
      final service = _InMemoryUxTaskService([tarefaA, tarefaB]);

      await _montarMain(tester, service);
      try {
        // Seleciona A1 (02-03) e Shift+B2 (07-08)
        await _clicarComModificador(tester, _barra('tarefa-a', 'A1'));
        await _clicarComModificador(
          tester,
          _barra('tarefa-b', 'B2'),
          modificador: LogicalKeyboardKey.shiftLeft,
        );
        expect(find.text('2 períodos selecionados (2 tarefas)'), findsOneWidget);

        // Arrasto real pelo centro de B2 para a DIREITA (+3 dias) -> DEVE mover grupo (não resize!)
        await _arrastarComMouseReal(tester, _barra('tarefa-b', 'B2'), dias: 3);
        expect(find.text('Deslocamento pendente: +3 dias'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('group-drag-confirm-btn')));
        await _aguardar(tester);

        var aAtual = (await service.getTaskById('tarefa-a'))!;
        var bAtual = (await service.getTaskById('tarefa-b'))!;
        expect(aAtual.ganttSegments[0].dataInicio.day, 5);
        expect(aAtual.ganttSegments[0].dataFim.day, 6);
        expect(bAtual.ganttSegments[1].dataInicio.day, 10);
        expect(bAtual.ganttSegments[1].dataFim.day, 11);

        // Arrasto real pelo centro de B2 para a ESQUERDA (-2 dias) -> DEVE mover grupo (não resize!)
        await _arrastarComMouseReal(tester, _barra('tarefa-b', 'B2'), dias: -2);
        expect(find.text('Deslocamento pendente: -2 dias'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('group-drag-confirm-btn')));
        await _aguardar(tester);

        aAtual = (await service.getTaskById('tarefa-a'))!;
        bAtual = (await service.getTaskById('tarefa-b'))!;
        expect(aAtual.ganttSegments[0].dataInicio.day, 3);
        expect(aAtual.ganttSegments[0].dataFim.day, 4);
        expect(bAtual.ganttSegments[1].dataInicio.day, 8);
        expect(bAtual.ganttSegments[1].dataFim.day, 9);

        // Borda direita intencional de B2 (barWidth - 2) ainda faz resize individual!
        final b2Widget = tester.widget<GanttSegmentWidget>(_barra('tarefa-b', 'B2'));
        await _arrastarComMouseReal(
          tester,
          _barra('tarefa-b', 'B2'),
          dias: 1,
          localXOffsetFromLeft: b2Widget.barWidth - 2,
        );
        // Não abriu deslocamento de grupo; abriu confirmação individual de resize ("Salvar")
        expect(find.byKey(const ValueKey('group-drag-confirm-btn')), findsNothing);
        await tester.tap(find.widgetWithText(ElevatedButton, 'Salvar'));
        await _aguardar(tester);

        bAtual = (await service.getTaskById('tarefa-b'))!;
        expect(bAtual.ganttSegments[1].dataInicio.day, 8);
        expect(bAtual.ganttSegments[1].dataFim.day, 10);

        // Limpa grupo e comprova arrasto individual sem grupo pelo centro (-1 e +1) preservado
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await _aguardar(tester);
        await _arrastarComMouseReal(tester, _barra('tarefa-a', 'A2'), dias: -1);
        expect(find.byKey(const ValueKey('group-drag-confirm-btn')), findsNothing);
        await tester.tap(find.widgetWithText(ElevatedButton, 'Salvar'));
        await _aguardar(tester);
        aAtual = (await service.getTaskById('tarefa-a'))!;
        expect(aAtual.ganttSegments[1].dataInicio.day, 4);
        expect(aAtual.ganttSegments[1].dataFim.day, 5);
      } finally {
        await _desmontar(tester);
      }
    },
  );

  testWidgets(
    'Sobreposição legítima (A1 movida para coincidir com A2 05-06) mantém A1 visível no topo, sinaliza sobreposição e permite alternar acesso entre A1 e A2',
    (tester) async {
      final now = DateTime.now();
      final tarefaA = _criarTarefaA(now);
      final tarefaB = _criarTarefaB(now);
      final service = _InMemoryUxTaskService([tarefaA, tarefaB]);

      await _montarMain(tester, service);
      try {
        await _clicarComModificador(tester, _barra('tarefa-a', 'A1'));
        await _clicarComModificador(
          tester,
          _barra('tarefa-b', 'B2'),
          modificador: LogicalKeyboardKey.shiftLeft,
        );

        // Move A1 (02-03) e B2 (07-08) em +3 -> A1 passa a coincidir com A2 (05-06)!
        await _arrastarComMouseReal(tester, _barra('tarefa-a', 'A1'), dias: 3);
        await tester.tap(find.byKey(const ValueKey('group-drag-confirm-btn')));
        await _aguardar(tester);

        // Datas sobrepostas preservadas sem alterar A2
        final aSalva = (await service.getTaskById('tarefa-a'))!;
        expect(aSalva.ganttSegments[0].dataInicio.day, 5);
        expect(aSalva.ganttSegments[0].dataFim.day, 6);
        expect(aSalva.ganttSegments[1].dataInicio.day, 5);
        expect(aSalva.ganttSegments[1].dataFim.day, 6);

        // A1 (selecionada) está pintada POR CIMA de A2 na Stack, sem exibir o badge escuro (+N) nas barras
        final segmentosDeA = tester
            .widgetList<GanttSegmentWidget>(
              find.byWidgetPredicate(
                (w) => w is GanttSegmentWidget && w.task.id == 'tarefa-a',
              ),
            )
            .map((w) => w.segment.label)
            .toList();
        expect(segmentosDeA.last, 'A1');
        expect(
          find.byKey(const ValueKey('gantt_overlap_badge_tarefa-a_A1')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('gantt-overlap-chip-tarefa-a-A1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('gantt-overlap-chip-tarefa-a-A2')),
          findsOneWidget,
        );

        // Clicar no chip de A2 traz A2 para o topo da Stack, dando acesso direto à barra oculta
        await tester.tap(
          find.byKey(const ValueKey('gantt-overlap-chip-tarefa-a-A2')),
        );
        await _aguardar(tester);

        final segmentosAposTrazerA2 = tester
            .widgetList<GanttSegmentWidget>(
              find.byWidgetPredicate(
                (w) => w is GanttSegmentWidget && w.task.id == 'tarefa-a',
              ),
            )
            .map((w) => w.segment.label)
            .toList();
        expect(segmentosAposTrazerA2.last, 'A2');

        // Clicar no chip de A1 alterna de volta para A1 no topo, mantendo as barras sem badge escuro
        await tester.tap(
          find.byKey(const ValueKey('gantt-overlap-chip-tarefa-a-A1')),
        );
        await _aguardar(tester);
        expect(
          find.byKey(const ValueKey('gantt_overlap_badge_tarefa-a_A2')),
          findsNothing,
        );

        final segmentosAposAlternar = tester
            .widgetList<GanttSegmentWidget>(
              find.byWidgetPredicate(
                (w) => w is GanttSegmentWidget && w.task.id == 'tarefa-a',
              ),
            )
            .map((w) => w.segment.label)
            .toList();
        expect(segmentosAposAlternar.last, 'A1');
      } finally {
        await _desmontar(tester);
      }
    },
  );
}
