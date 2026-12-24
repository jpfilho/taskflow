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

class _InMemoryVisualBannerTaskService implements TaskService {
  _InMemoryVisualBannerTaskService(List<Task> initial)
    : _store = List<Task>.from(initial);

  final List<Task> _store;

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
    'A 1280x720, aviso persistente de falha parcial com título longo não intersecta controles de navegação do Gantt e mantém todos os controles acessíveis',
    (tester) async {
      final now = DateTime.now();
      final tarefaLongaA = Task(
        id: 'tarefa-longa-concorrencia-id-001',
        tarefa:
            'Inspeção Preventiva Extraordinária de Subestação 230kV com Título Extenso para Teste de Quebra de Linha',
        status: 'PROG',
        regional: 'Regional fictícia',
        divisao: 'Divisão fictícia',
        tipo: 'INS',
        coordenador: 'Coordenação fictícia',
        dataInicio: DateTime(now.year, now.month, 2, 8, 0),
        dataFim: DateTime(now.year, now.month, 10, 17, 0),
        ganttSegments: [
          GanttSegment(
            dataInicio: DateTime(now.year, now.month, 2, 8, 0),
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
        ],
      );
      final tarefaB = Task(
        id: 'tarefa-b-normal-002',
        tarefa: 'Manutenção fictícia B',
        status: 'PROG',
        regional: 'Regional fictícia',
        divisao: 'Divisão fictícia',
        tipo: 'MAN',
        coordenador: 'Coordenação fictícia',
        dataInicio: DateTime(now.year, now.month, 4, 8, 0),
        dataFim: DateTime(now.year, now.month, 8, 17, 0),
        ganttSegments: [
          GanttSegment(
            dataInicio: DateTime(now.year, now.month, 7, 8, 0),
            dataFim: DateTime(now.year, now.month, 8, 17, 0),
            label: 'B2',
            tipo: 'OUT',
          ),
        ],
      );
      final service = _InMemoryVisualBannerTaskService([tarefaLongaA, tarefaB]);

      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: TaskFlowTheme.light(),
          home: MainScreen(taskService: service),
        ),
      );
      await _aguardar(tester);

      try {
        await _clicarComModificador(
          tester,
          _barra('tarefa-longa-concorrencia-id-001', 'A2'),
        );
        await _clicarComModificador(
          tester,
          _barra('tarefa-b-normal-002', 'B2'),
          modificador: LogicalKeyboardKey.shiftLeft,
        );
        await _arrastarCentroComMouse(
          tester,
          _barra('tarefa-b-normal-002', 'B2'),
          dias: 3,
        );

        // Alteração concorrente em A2 antes de Salvar -> gera aviso persistente longo
        final segsA = List<GanttSegment>.from(tarefaLongaA.ganttSegments);
        segsA[1] = segsA[1].copyWith(
          dataFim: DateTime(now.year, now.month, 7, 17, 0),
        );
        service.alterarExternamente(
          tarefaLongaA.copyWith(ganttSegments: segsA),
        );

        await tester.tap(find.byKey(const ValueKey('group-drag-confirm-btn')));
        await _aguardar(tester);

        final bannerFinder = find.byKey(
          const ValueKey('gantt-group-segment-selection-bar'),
        );
        final quickActionsFinder = find.byKey(
          const ValueKey('gantt-split-quick-actions'),
        );
        final dismissFinder = find.byKey(
          const ValueKey('group-drag-dismiss-banner-btn'),
        );

        expect(bannerFinder, findsOneWidget);
        expect(quickActionsFinder, findsOneWidget);
        expect(dismissFinder, findsOneWidget);
        expect(tester.takeException(), isNull);

        // Geometria: banner persistente inteiramente acima dos controles de navegação (sem interseção!)
        final bannerRect = tester.getRect(bannerFinder);
        final controlsRect = tester.getRect(quickActionsFinder);
        final dismissRect = tester.getRect(dismissFinder);
        final intersection = bannerRect.intersect(controlsRect);

        expect(
          intersection.isEmpty ||
              intersection.width <= 0 ||
              intersection.height <= 0,
          isTrue,
          reason:
              'Aviso persistente ($bannerRect) não deve intersectar controles de navegação do Gantt ($controlsRect).',
        );
        expect(
          bannerRect.bottom,
          lessThanOrEqualTo(controlsRect.top + 0.5),
          reason:
              'O aviso persistente deve ficar acima dos controles do Gantt.',
        );
        expect(
          dismissRect.intersect(controlsRect).isEmpty,
          isTrue,
          reason: 'Botão Dispensar não deve colidir com os controles do Gantt.',
        );

        // Acesso real aos controles de navegação (Maximizar Gantt e Restaurar) enquanto o aviso está aberto
        final maximizeGanttFinder = find.descendant(
          of: quickActionsFinder,
          matching: find.byTooltip('Maximizar Gantt'),
        );
        final restoreSplitFinder = find.descendant(
          of: quickActionsFinder,
          matching: find.byTooltip('Restaurar divisão padrão'),
        );
        expect(maximizeGanttFinder.hitTestable(), findsOneWidget);
        await tester.tap(maximizeGanttFinder);
        await _aguardar(tester);
        expect(tester.takeException(), isNull);

        // Após Maximizar Gantt, banner continua acima dos controles sem interseção e sem overflow
        final bannerAfterMax = tester.getRect(bannerFinder);
        final controlsAfterMax = tester.getRect(quickActionsFinder);
        expect(bannerAfterMax.intersect(controlsAfterMax).isEmpty, isTrue);
        expect(
          bannerAfterMax.bottom,
          lessThanOrEqualTo(controlsAfterMax.top + 0.5),
        );

        // Restauração da divisão padrão também funciona sem overflow
        expect(restoreSplitFinder.hitTestable(), findsOneWidget);
        await tester.tap(restoreSplitFinder);
        await _aguardar(tester);
        expect(tester.takeException(), isNull);

        // Acesso real ao botão Dispensar fecha o aviso persistente e preserva os controles
        await tester.tap(dismissFinder);
        await _aguardar(tester);
        expect(bannerFinder, findsNothing);
        expect(quickActionsFinder, findsOneWidget);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await Supabase.instance.client.removeAllChannels();
        await tester.pump(const Duration(seconds: 6));
      }
    },
  );
}
