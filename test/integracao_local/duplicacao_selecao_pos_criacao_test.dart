import 'dart:async';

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

class _InMemorySelectionTaskService implements TaskService {
  _InMemorySelectionTaskService(List<Task> initial)
    : _store = List<Task>.from(initial);

  final List<Task> _store;
  int _seq = 1;
  bool falharNaCriacao = false;
  Completer<Task>? createCompleter;
  int createCalls = 0;
  final List<String> fetchedIds = [];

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
  }) async {
    return _store.where((t) {
      if (status != null && status.isNotEmpty && !status.contains(t.status)) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Future<Task?> getTaskById(String id) async {
    fetchedIds.add(id);
    for (final t in _store) {
      if (t.id == id) return t;
    }
    return null;
  }

  @override
  Future<List<Task>> getSubtasks(String parentId) async =>
      _store.where((t) => t.parentId == parentId).toList();

  @override
  Future<Task> createTask(Task task) async {
    createCalls++;
    if (falharNaCriacao) {
      throw Exception('falha_ficticia_create');
    }
    if (createCompleter != null) {
      final result = await createCompleter!.future;
      _store.add(result);
      return result;
    }
    final persisted = task.copyWith(id: 'tarefa-copia-id-${_seq++}');
    _store.add(persisted);
    return persisted;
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

Task _criarTarefaFicticia({
  required String id,
  required String titulo,
  String status = 'PROG',
  int diaInicio = 2,
  int diaFim = 4,
}) {
  final now = DateTime.now();
  final ini = DateTime(now.year, now.month, diaInicio, 8, 0);
  final fim = DateTime(now.year, now.month, diaFim, 17, 0);
  return Task(
    id: id,
    tarefa: titulo,
    status: status,
    regional: 'Regional fictícia',
    divisao: 'Divisão fictícia',
    tipo: 'INS',
    coordenador: 'Coordenação fictícia',
    dataInicio: ini,
    dataFim: fim,
    ganttSegments: [
      GanttSegment(
        dataInicio: ini,
        dataFim: fim,
        label: 'P1',
        tipo: 'OUT',
      ),
    ],
  );
}

Future<void> _aguardarQuadros(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 90));
  }
}

Future<void> _montarMain(
  WidgetTester tester,
  TaskService service,
) async {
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
  await _aguardarQuadros(tester);
}

Future<void> _desmontarMain(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await Supabase.instance.client.removeAllChannels();
  await tester.pump(const Duration(seconds: 6));
}

bool? _checkboxValue(WidgetTester tester, String taskId) {
  final finder = find.byKey(ValueKey('task-batch-row-checkbox-$taskId'));
  expect(finder, findsOneWidget);
  return tester.widget<Checkbox>(finder).value;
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
    'Modo Selecionar aberto com A e B marcadas: duplicar A pelo menu substitui A pela cópia por ID e preserva B',
    (tester) async {
      final tarefaA = _criarTarefaFicticia(
        id: 'tarefa-a',
        titulo: 'Inspeção fictícia A',
        diaInicio: 2,
        diaFim: 3,
      );
      final tarefaB = _criarTarefaFicticia(
        id: 'tarefa-b',
        titulo: 'Manutenção fictícia B',
        diaInicio: 5,
        diaFim: 6,
      );
      final service = _InMemorySelectionTaskService([tarefaA, tarefaB]);

      await _montarMain(tester, service);
      try {
        await tester.tap(find.byKey(const ValueKey('task-batch-toggle-select-btn')));
        await _aguardarQuadros(tester);

        await tester.tap(find.byKey(const ValueKey('task-batch-row-checkbox-tarefa-a')));
        await _aguardarQuadros(tester);
        await tester.tap(find.byKey(const ValueKey('task-batch-row-checkbox-tarefa-b')));
        await _aguardarQuadros(tester);

        expect(find.text('2 selecionadas'), findsOneWidget);
        expect(_checkboxValue(tester, 'tarefa-a'), isTrue);
        expect(_checkboxValue(tester, 'tarefa-b'), isTrue);

        // Duplica a primeira linha (tarefa-a) pelo menu da linha
        await tester.tap(find.byIcon(Icons.more_vert).first);
        await _aguardarQuadros(tester);
        await tester.tap(find.text('Duplicar'));
        await _aguardarQuadros(tester);

        expect(find.text('2 selecionadas'), findsOneWidget);
        expect(_checkboxValue(tester, 'tarefa-a'), isFalse);
        expect(_checkboxValue(tester, 'tarefa-b'), isTrue);
        expect(_checkboxValue(tester, 'tarefa-copia-id-1'), isTrue);

        expect(
          find.byKey(const ValueKey('selected_table_row_tarefa-copia-id-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('selected_gantt_row_tarefa-copia-id-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('selected_table_row_tarefa-a')),
          findsNothing,
        );
      } finally {
        await _desmontarMain(tester);
      }
    },
  );

  testWidgets(
    'Duplicar via Visualizar seleciona a cópia pelo ID persistido e ao entrar em Selecionar inicia com 1 selecionada na cópia',
    (tester) async {
      final tarefaA = _criarTarefaFicticia(
        id: 'tarefa-a',
        titulo: 'Inspeção fictícia A',
      );
      final service = _InMemorySelectionTaskService([tarefaA]);

      await _montarMain(tester, service);
      try {
        // Abre Visualizar clicando na linha da tarefa A
        await tester.tap(find.text('Inspeção fictícia A').first);
        await _aguardarQuadros(tester);

        final botaoDuplicar = find.text('Duplicar');
        await tester.ensureVisible(botaoDuplicar);
        await tester.tap(botaoDuplicar);
        await _aguardarQuadros(tester);

        // Marcador visual na tabela e no Gantt aponta para o ID retornado pelo serviço
        expect(
          find.byKey(const ValueKey('selected_table_row_tarefa-copia-id-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('selected_gantt_row_tarefa-copia-id-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('selected_table_row_tarefa-a')),
          findsNothing,
        );

        // Entrar em modo Selecionar após duplicar fora dele já traz a cópia marcada (1 selecionada)
        await tester.tap(find.byKey(const ValueKey('task-batch-toggle-select-btn')));
        await _aguardarQuadros(tester);

        expect(find.text('1 selecionada'), findsOneWidget);
        expect(_checkboxValue(tester, 'tarefa-copia-id-1'), isTrue);
        expect(_checkboxValue(tester, 'tarefa-a'), isFalse);
      } finally {
        await _desmontarMain(tester);
      }
    },
  );

  testWidgets(
    'Erro na duplicação preserva seleção anterior (primária e checkboxes) e evita dupla criação',
    (tester) async {
      final tarefaA = _criarTarefaFicticia(
        id: 'tarefa-a',
        titulo: 'Inspeção fictícia A',
      );
      final service = _InMemorySelectionTaskService([tarefaA])
        ..falharNaCriacao = true;

      await _montarMain(tester, service);
      try {
        await tester.tap(find.byKey(const ValueKey('task-batch-toggle-select-btn')));
        await _aguardarQuadros(tester);
        await tester.tap(find.byKey(const ValueKey('task-batch-row-checkbox-tarefa-a')));
        await _aguardarQuadros(tester);
        expect(_checkboxValue(tester, 'tarefa-a'), isTrue);

        await tester.tap(find.byIcon(Icons.more_vert).first);
        await _aguardarQuadros(tester);
        await tester.tap(find.text('Duplicar'));
        await _aguardarQuadros(tester);

        expect(find.text('Erro ao duplicar tarefa. Tente novamente.'), findsOneWidget);
        expect(find.text('1 selecionada'), findsOneWidget);
        expect(_checkboxValue(tester, 'tarefa-a'), isTrue);
        expect(service.tasks, hasLength(1));
      } finally {
        await _desmontarMain(tester);
      }
    },
  );
}
