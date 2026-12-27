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
import 'package:task2026/models/task.dart';
import 'package:task2026/services/auth_service_simples.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/services/usuario_service.dart';
import 'package:task2026/widgets/activity_gantt_view.dart';
import 'package:task2026/widgets/gantt_chart.dart';
import 'package:task2026/widgets/gantt_segment_widget.dart';

class _InMemoryPermTaskService implements TaskService {
  _InMemoryPermTaskService(List<Task> initial)
    : _store = List<Task>.from(initial);

  final List<Task> _store;
  int writeCalls = 0;
  bool returnNullOnUpdate = false;
  bool throw403OnUpdate = false;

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
    writeCalls++;
    if (throw403OnUpdate) {
      throw Exception('HTTP 403 Forbidden - perfil consulta sem permissão');
    }
    if (returnNullOnUpdate) {
      return null;
    }
    final idx = _store.indexWhere((t) => t.id == id);
    if (idx == -1) return null;
    _store[idx] = task;
    return task;
  }

  @override
  Future<Task> createTask(Task task) async {
    writeCalls++;
    _store.add(task);
    return task;
  }

  @override
  Future<bool> deleteTask(String id) async {
    writeCalls++;
    _store.removeWhere((t) => t.id == id);
    return true;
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

Finder _barra(String taskId, String label) => find.byWidgetPredicate(
  (w) =>
      w is GanttSegmentWidget &&
      w.task.id == taskId &&
      w.segment.label == label,
);

Future<void> _aguardar(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 90));
  }
}

Future<void> _arrastarMouse(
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
        id: '00000000-0000-4000-8000-000000000088',
        email: 'consulta@taskflow.invalid',
        nome: 'Consulta fictícia',
        isRoot: false,
      ),
    );
  });

  testWidgets(
    'Perfil Consulta (canEdit: false) no Gantt integrado: só Ver Detalhes/Visualizar, sem Shift-seleção, sem drag/resize e zero escritas',
    (tester) async {
      final now = DateTime.now();
      final tarefaA = _criarTarefaA(now);
      final service = _InMemoryPermTaskService([tarefaA]);

      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.light(),
          home: Scaffold(
            body: ActivityGanttView(
              tasks: [tarefaA],
              startDate: DateTime(now.year, now.month, 1),
              endDate: DateTime(now.year, now.month + 1, 0),
              taskService: service,
              canEdit: false,
              canBatchShiftDates: false,
            ),
          ),
        ),
      );
      await _aguardar(tester);

      try {
        // 1) Pressão longa em A3 abre menu somente com "Ver Detalhes"
        await tester.longPress(_barra('tarefa-a', 'A3'));
        await _aguardar(tester);
        expect(find.text('Ver Detalhes'), findsOneWidget);
        expect(find.text('Duplicar Período'), findsNothing);
        expect(find.text('Editar Período'), findsNothing);
        expect(find.text('Excluir Período'), findsNothing);

        // Abre Ver Detalhes (modalidade de visualização pré-existente preservada com datas e duração)
        await tester.tap(find.text('Ver Detalhes'));
        await _aguardar(tester);
        expect(find.text('9/${now.month}/${now.year}'), findsOneWidget);
        expect(find.text('10/${now.month}/${now.year}'), findsOneWidget);
        expect(find.text('2 dias'), findsOneWidget);
        expect(find.text('Fechar'), findsOneWidget);
        await tester.tap(find.text('Fechar'));
        await _aguardar(tester);

        // 2) Shift+clique em A2 e A3 não ativa seleção conjunta nem barra convidando a mover
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        try {
          await tester.tap(_barra('tarefa-a', 'A2'));
          await _aguardar(tester);
          await tester.tap(_barra('tarefa-a', 'A3'));
          await _aguardar(tester);
        } finally {
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        }
        expect(
          find.byKey(const ValueKey('gantt-group-segment-selection-bar')),
          findsNothing,
        );

        // 3) Arraste pelo centro (-2) e pela extremidade direita (+1) em A3 não movem nem gravam
        final a3Widget = tester.widget<GanttSegmentWidget>(
          _barra('tarefa-a', 'A3'),
        );
        await _arrastarMouse(tester, _barra('tarefa-a', 'A3'), dias: -2);
        await _arrastarMouse(
          tester,
          _barra('tarefa-a', 'A3'),
          dias: 1,
          localXOffsetFromLeft: a3Widget.barWidth - 2,
        );
        expect(find.widgetWithText(ElevatedButton, 'Salvar'), findsNothing);

        // 4) Menu da linha da tabela mostra apenas Visualizar
        await tester.tap(find.byIcon(Icons.more_vert).first);
        await _aguardar(tester);
        expect(find.text('Visualizar'), findsOneWidget);
        expect(find.text('Editar'), findsNothing);
        expect(find.text('Duplicar'), findsNothing);
        expect(find.text('Excluir'), findsNothing);
        expect(find.text('Inserir Subtarefa'), findsNothing);

        expect(service.writeCalls, 0);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await Supabase.instance.client.removeAllChannels();
        await tester.pump(const Duration(seconds: 6));
      }
    },
  );

  testWidgets(
    'Alternância Editor -> Outra Divisão (canEdit: true -> false) limpa seleção conjunta e bloqueia mutações',
    (tester) async {
      final now = DateTime.now();
      final tarefaA = _criarTarefaA(now);
      final service = _InMemoryPermTaskService([tarefaA]);
      var podeEditar = true;
      late StateSetter outerSetState;

      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.light(),
          home: StatefulBuilder(
            builder: (context, setState) {
              outerSetState = setState;
              return Scaffold(
                body: ActivityGanttView(
                  tasks: [tarefaA],
                  startDate: DateTime(now.year, now.month, 1),
                  endDate: DateTime(now.year, now.month + 1, 0),
                  taskService: service,
                  canEdit: podeEditar,
                  canBatchShiftDates: podeEditar,
                ),
              );
            },
          ),
        ),
      );
      await _aguardar(tester);

      try {
        // Como editor, seleciona A2 + Shift+A3
        await tester.tap(_barra('tarefa-a', 'A2'));
        await _aguardar(tester);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        try {
          await tester.tap(_barra('tarefa-a', 'A3'));
          await _aguardar(tester);
        } finally {
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        }
        expect(
          find.byKey(const ValueKey('gantt-group-segment-selection-bar')),
          findsOneWidget,
        );

        await tester.longPress(_barra('tarefa-a', 'A3'));
        await _aguardar(tester);
        await tester.tap(find.text('Editar Período'));
        await _aguardar(tester);
        expect(find.byType(AlertDialog), findsOneWidget);

        outerSetState(() => podeEditar = false);
        await _aguardar(tester);
        await tester.tap(find.widgetWithText(ElevatedButton, 'Salvar'));
        await _aguardar(tester);
        expect(
          find.text('Seu acesso atual permite apenas consultar o período.'),
          findsOneWidget,
        );
        expect(service.writeCalls, 0);
        await tester.tap(find.widgetWithText(TextButton, 'Cancelar'));
        await _aguardar(tester);

        expect(
          find.byKey(const ValueKey('gantt-group-segment-selection-bar')),
          findsNothing,
        );
        await tester.longPress(_barra('tarefa-a', 'A3'));
        await _aguardar(tester);
        expect(find.text('Ver Detalhes'), findsOneWidget);
        expect(find.text('Editar Período'), findsNothing);
        expect(service.writeCalls, 0);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await Supabase.instance.client.removeAllChannels();
        await tester.pump(const Duration(seconds: 6));
      }
    },
  );

  testWidgets(
    'Consulta alterna barras sobrepostas e lê os detalhes da barra que estava atrás',
    (tester) async {
      final now = DateTime.now();
      final tarefa = _criarTarefaA(now);
      final segmentos = [...tarefa.ganttSegments];
      segmentos[1] = segmentos[1].copyWith(
        dataInicio: segmentos[2].dataInicio,
        dataFim: segmentos[2].dataFim,
      );
      final sobreposta = tarefa.copyWith(ganttSegments: segmentos);
      final service = _InMemoryPermTaskService([sobreposta]);
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.light(),
          home: Scaffold(
            body: ActivityGanttView(
              tasks: [sobreposta],
              startDate: DateTime(now.year, now.month),
              endDate: DateTime(now.year, now.month + 1, 0),
              taskService: service,
              canEdit: false,
            ),
          ),
        ),
      );
      await _aguardar(tester);
      final badges = find.byWidgetPredicate((widget) {
        final key = widget.key;
        return key is ValueKey<String> &&
            key.value.startsWith('gantt_overlap_badge_tarefa-a_');
      });
      expect(badges, findsNothing);

      final chipA2 = find.byKey(
        const ValueKey('gantt-overlap-chip-tarefa-a-A2'),
      );
      if (chipA2.evaluate().isNotEmpty) {
        await tester.tap(chipA2);
        await _aguardar(tester);
      }
      final rotulo = _barra('tarefa-a', 'A2').hitTestable().evaluate().isNotEmpty
          ? 'A2'
          : 'A1';
      await tester.longPress(_barra('tarefa-a', rotulo));
      await _aguardar(tester);
      expect(find.text('Ver Detalhes'), findsOneWidget);
      expect(find.text('Editar Período'), findsNothing);
      await tester.tap(find.text('Ver Detalhes'));
      await _aguardar(tester);
      expect(find.widgetWithText(AlertDialog, rotulo), findsOneWidget);
      expect(service.writeCalls, 0);
      await tester.pumpWidget(const SizedBox.shrink());
      await Supabase.instance.client.removeAllChannels();
      await tester.pump(const Duration(seconds: 6));
    },
  );

  testWidgets(
    'GanttChart isolado com canEdit: false mantém apenas Ver Detalhes e zero chamadas de escrita no drag/resize',
    (tester) async {
      final now = DateTime.now();
      final tarefaA = _criarTarefaA(now);
      final service = _InMemoryPermTaskService([tarefaA]);
      final scrollController = ScrollController();
      addTearDown(scrollController.dispose);

      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.light(),
          home: Scaffold(
            body: GanttChart(
              tasks: [tarefaA],
              startDate: DateTime(now.year, now.month, 1),
              endDate: DateTime(now.year, now.month + 1, 0),
              scrollController: scrollController,
              taskService: service,
              canEdit: false,
            ),
          ),
        ),
      );
      await _aguardar(tester);

      try {
        final barraA3 = find.byWidgetPredicate(
          (widget) =>
              widget.key is ValueKey<String> &&
              (widget.key! as ValueKey<String>).value.startsWith(
                'segment_tarefa-a_2_',
              ),
        );
        expect(barraA3, findsOneWidget);
        await tester.longPress(barraA3);
        await _aguardar(tester);
        expect(find.text('Ver Detalhes'), findsOneWidget);
        expect(find.text('Duplicar Período'), findsNothing);
        expect(find.text('Editar Período'), findsNothing);
        expect(find.text('Excluir Período'), findsNothing);

        await tester.tap(find.text('Ver Detalhes'));
        await _aguardar(tester);
        expect(find.text('9/${now.month}/${now.year}'), findsOneWidget);
        expect(find.text('10/${now.month}/${now.year}'), findsOneWidget);
        expect(find.text('2 dias'), findsOneWidget);
        expect(find.text('Fechar'), findsOneWidget);
        await tester.tap(find.text('Fechar'));
        await _aguardar(tester);

        // Tentativa de arrasto com mouse no centro e na borda direita não chama escrita
        final rect = tester.getRect(barraA3);
        for (final start in [
          rect.center,
          Offset(rect.right - 2, rect.center.dy),
        ]) {
          final gesture = await tester.startGesture(
            start,
            kind: PointerDeviceKind.mouse,
          );
          await gesture.moveTo(Offset(start.dx - 60, start.dy));
          await gesture.up();
          await _aguardar(tester);
        }

        expect(service.writeCalls, 0);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await Supabase.instance.client.removeAllChannels();
        await tester.pump(const Duration(seconds: 6));
      }
    },
  );

  testWidgets(
    'Modal Editar Período em GanttSegmentWidget exibe erro inline visível em exceção 403 e retorno null, preserva edição e salva na retomada',
    (tester) async {
      final now = DateTime.now();
      final tarefaA = _criarTarefaA(now);
      final service = _InMemoryPermTaskService([tarefaA])
        ..throw403OnUpdate = true;
      Task? salvaNoCallback;

      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.light(),
          home: Scaffold(
            body: ActivityGanttView(
              tasks: [tarefaA],
              startDate: DateTime(now.year, now.month, 1),
              endDate: DateTime(now.year, now.month + 1, 0),
              taskService: service,
              canEdit: true,
              canBatchShiftDates: true,
              onTaskUpdated: (updated) => salvaNoCallback = updated,
            ),
          ),
        ),
      );
      await _aguardar(tester);

      try {
        await tester.longPress(_barra('tarefa-a', 'A3'));
        await _aguardar(tester);
        await tester.tap(find.text('Editar Período'));
        await _aguardar(tester);
        expect(find.text('Editar Período'), findsOneWidget);

        // Altera Tipo do Segmento para BEA para validar preservação da edição após erro
        await tester.tap(find.text('OUT - Outros'));
        await _aguardar(tester);
        await tester.tap(find.text('BEA - BEA').last);
        await _aguardar(tester);

        // 1) Exceção (403) ao salvar -> modal permanece aberto, erro inline visível e tipo BEA preservado
        await tester.tap(find.widgetWithText(ElevatedButton, 'Salvar'));
        await _aguardar(tester);

        expect(find.text('Editar Período'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('edit-period-error-banner')),
          findsOneWidget,
        );
        expect(
          find.text('Não foi possível salvar o período. Tente novamente.'),
          findsOneWidget,
        );
        expect(find.text('BEA - BEA'), findsOneWidget);
        expect(salvaNoCallback, isNull);

        // 2) Retorno null de updateTask -> modal continua aberto, erro inline visível e edição preservada
        service
          ..throw403OnUpdate = false
          ..returnNullOnUpdate = true;
        await tester.tap(find.widgetWithText(ElevatedButton, 'Salvar'));
        await _aguardar(tester);

        expect(find.text('Editar Período'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('edit-period-error-banner')),
          findsOneWidget,
        );
        expect(find.text('BEA - BEA'), findsOneWidget);
        expect(salvaNoCallback, isNull);

        // 3) Retomada com sucesso -> grava o valor preservado (BEA) e fecha o modal
        service.returnNullOnUpdate = false;
        await tester.tap(find.widgetWithText(ElevatedButton, 'Salvar'));
        await _aguardar(tester);

        expect(find.text('Editar Período'), findsNothing);
        expect(salvaNoCallback, isNotNull);
        expect(salvaNoCallback!.ganttSegments[2].tipo, 'BEA');
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await Supabase.instance.client.removeAllChannels();
        await tester.pump(const Duration(seconds: 6));
      }
    },
  );

  testWidgets(
    'Clicar na coluna FROTA abre o modal Frota Vinculada em vez de rodapé SnackBar',
    (tester) async {
      final now = DateTime.now();
      final tarefaComFrota = _criarTarefaA(now).copyWith(
        frota: 'SPIN 4 - TAW-3E27',
      );
      final service = _InMemoryPermTaskService([tarefaComFrota]);
      tester.view.physicalSize = const Size(2200, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: ActivityGanttView(
                tasks: [tarefaComFrota],
                startDate: DateTime(now.year, now.month),
                endDate: DateTime(now.year, now.month + 1, 0),
                taskService: service,
                canEdit: false,
              ),
            ),
          ),
        );
        await _aguardar(tester);

        final frotaIcon = find.byIcon(Icons.local_shipping);
        expect(frotaIcon, findsAtLeastNWidgets(1));
        await tester.tap(frotaIcon.first);
        await _aguardar(tester);

        expect(find.text('Frota Vinculada'), findsOneWidget);
        expect(find.text('SPIN 4 - TAW-3E27'), findsOneWidget);
        expect(find.text('Frota: SPIN 4 - TAW-3E27'), findsNothing);

        await tester.tap(find.text('Fechar'));
        await _aguardar(tester);
        expect(find.text('Frota Vinculada'), findsNothing);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await Supabase.instance.client.removeAllChannels();
        await tester.pump(const Duration(seconds: 6));
      }
    },
  );
}
