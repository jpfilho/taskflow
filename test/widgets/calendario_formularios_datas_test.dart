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

class _InMemoryCalendarFormTaskService implements TaskService {
  _InMemoryCalendarFormTaskService(List<Task> initial)
    : _store = List<Task>.from(initial);

  final List<Task> _store;
  int updateCalls = 0;
  int createCalls = 0;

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
    updateCalls++;
    final idx = _store.indexWhere((t) => t.id == id);
    if (idx != -1) _store[idx] = task;
    return task;
  }

  @override
  Future<Task> createTask(Task task) async {
    createCalls++;
    _store.add(task);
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

Future<void> _aguardarQuadros(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 90));
  }
}

Future<void> _tocar(WidgetTester tester, Finder finder) async {
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _dia(int numero) =>
    find.descendant(of: find.byType(Dialog).last, matching: find.text('$numero'));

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
    'Seletor compartilhado oferece Dias, Meses e Anos, rótulos clicáveis e intervalo entre anos (1440x900)',
    (tester) async {
      List<DateTimeRange>? resultado;
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.light(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  resultado = await showTFMultiDateRangePicker(
                    context: context,
                    initialDateRange: DateTimeRange(
                      start: DateTime(2026, 12, 2),
                      end: DateTime(2026, 12, 3),
                    ),
                    clock: () => DateTime(2026, 12, 15),
                  );
                },
                child: const Text('Abrir Datas'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir Datas'));
      await tester.pumpAndSettle();

      expect(find.text('Dias'), findsOneWidget);
      expect(find.text('Meses'), findsOneWidget);
      expect(find.text('Anos'), findsOneWidget);

      await _tocar(tester, find.byKey(const ValueKey('tf_periodo_month_label_btn')));
      expect(find.text('Dez'), findsOneWidget);

      await _tocar(tester, find.text('Dez'));
      await _tocar(tester, find.byTooltip('Próximo ano'));
      await _tocar(tester, find.text('Jan'));

      await _tocar(tester, find.byKey(const ValueKey('tf_periodo_year_label_btn')));
      expect(find.text('2026'), findsOneWidget);
      expect(find.text('2027'), findsOneWidget);

      await _tocar(tester, find.text('Meses'));
      await _tocar(tester, find.widgetWithText(ElevatedButton, 'Salvar'));

      expect(resultado, hasLength(1));
      expect(resultado!.single.start, DateTime(2026, 12, 1));
      expect(resultado!.single.end, DateTime(2027, 1, 31));
    },
  );

  testWidgets(
    'Seleção múltipla e atalhos aplicáveis funcionam em 390x844 sem overflow',
    (tester) async {
      List<DateTimeRange>? resultado;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.light(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  resultado = await showTFMultiPeriodoPicker(
                    context: context,
                    initialDateRange: DateTimeRange(
                      start: DateTime(2026, 12, 2),
                      end: DateTime(2026, 12, 3),
                    ),
                    clock: () => DateTime(2026, 12, 15),
                  );
                },
                child: const Text('Abrir Datas'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir Datas'));
      await tester.pumpAndSettle();

      await _tocar(tester, find.text('Este mês'));
      await _tocar(
        tester,
        find.widgetWithText(OutlinedButton, 'Adicionar período e marcar outro'),
      );
      await _tocar(tester, find.text('Próximo mês'));
      await _tocar(tester, find.widgetWithText(ElevatedButton, 'Salvar (2)'));

      expect(resultado, hasLength(2));
      expect(resultado![0], DateTimeRange(start: DateTime(2026, 12, 1), end: DateTime(2026, 12, 31)));
      expect(resultado![1], DateTimeRange(start: DateTime(2027, 1, 1), end: DateTime(2027, 1, 31)));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'showTFDataUnicaPicker navega por Anos -> Meses -> Dias e retorna a data escolhida',
    (tester) async {
      DateTime? escolhida;
      tester.view.physicalSize = const Size(1366, 768);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.light(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  escolhida = await showTFDataUnicaPicker(
                    context: context,
                    initialDate: DateTime(2026, 12, 2),
                  );
                },
                child: const Text('Abrir Data'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Abrir Data'));
      await tester.pumpAndSettle();

      await _tocar(tester, find.text('Anos'));
      await _tocar(tester, find.text('2027'));
      await _tocar(tester, find.text('Jan'));
      await _tocar(tester, _dia(3));
      await _tocar(tester, find.widgetWithText(ElevatedButton, 'Salvar'));

      expect(escolhida, DateTime(2027, 1, 3));
    },
  );

  testWidgets(
    'Programação -> Editar tarefa: calendário de A1 oferece Dias/Meses/Anos, atravessa o ano mantendo A2/A3 intactos e cancelar não grava',
    (tester) async {
      final now = DateTime.now();
      final tarefaA = Task(
        id: 'tarefa-edit-a',
        tarefa: 'Inspeção fictícia A',
        status: 'PROG',
        regional: 'Regional fictícia',
        divisao: 'Divisão fictícia',
        tipo: 'INS',
        coordenador: 'Coordenação fictícia',
        dataInicio: DateTime(now.year, now.month, 2, 8, 30, 45),
        dataFim: DateTime(now.year, now.month, 10, 17, 15, 20),
        ganttSegments: [
          GanttSegment(
            dataInicio: DateTime(2026, 12, 2, 8, 30, 45),
            dataFim: DateTime(2026, 12, 3, 17, 15, 20),
            label: 'A1',
            tipo: 'OUT',
            tipoPeriodo: 'EXECUCAO',
          ),
          GanttSegment(
            dataInicio: DateTime(2026, 12, 5, 8, 0),
            dataFim: DateTime(2026, 12, 6, 17, 0),
            label: 'A2',
            tipo: 'OUT',
            tipoPeriodo: 'EXECUCAO',
          ),
          GanttSegment(
            dataInicio: DateTime(2026, 12, 9, 8, 0),
            dataFim: DateTime(2026, 12, 10, 17, 0),
            label: 'A3',
            tipo: 'OUT',
            tipoPeriodo: 'EXECUCAO',
          ),
        ],
      );
      final service = _InMemoryCalendarFormTaskService([tarefaA]);

      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: TaskFlowTheme.light(),
          home: MainScreen(taskService: service),
        ),
      );
      await _aguardarQuadros(tester);

      try {
        await tester.tap(find.byIcon(Icons.more_vert).first);
        await _aguardarQuadros(tester);
        await tester.tap(find.text('Editar'));
        await _aguardarQuadros(tester);

        await tester.tap(find.text('Datas').hitTestable());
        await _aguardarQuadros(tester);

        // Abre calendário do primeiro período (A1: 2/12/2026 - 3/12/2026)
        await tester.tap(find.text('2/12/2026 - 3/12/2026'));
        await _aguardarQuadros(tester);

        expect(find.text('Dias'), findsOneWidget);
        expect(find.text('Meses'), findsOneWidget);
        expect(find.text('Anos'), findsOneWidget);

        // Testa troca de abas e volta para Dias para selecionar 30/12/2026 - 03/01/2027
        await _tocar(tester, find.text('Meses'));
        expect(find.text('Dez'), findsOneWidget);
        await _tocar(tester, find.text('Anos'));
        expect(find.text('2027'), findsOneWidget);
        await _tocar(tester, find.text('Dias'));

        await _tocar(tester, _dia(30));
        await _tocar(tester, find.byTooltip('Próximo mês'));
        await _tocar(tester, _dia(3));
        await _tocar(
          tester,
          find.descendant(
            of: find.byType(Dialog).last,
            matching: find.widgetWithText(ElevatedButton, 'Salvar'),
          ).last,
        );

        // A1 atualizado, A2 e A3 intactos
        expect(find.text('30/12/2026 - 3/1/2027'), findsOneWidget);
        expect(find.text('5/12/2026 - 6/12/2026'), findsOneWidget);
        expect(find.text('9/12/2026 - 10/12/2026'), findsOneWidget);

        // Cancelar o formulário inteiro não grava nada
        await tester.tap(find.text('Cancelar').last);
        await _aguardarQuadros(tester);
        expect(service.updateCalls, 0);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await Supabase.instance.client.removeAllChannels();
        await tester.pump(const Duration(seconds: 6));
      }
    },
  );

  testWidgets(
    'Programação -> Criar tarefa: aba Datas abre calendário com Dias/Meses/Anos, aceita 30/12/2026-03/01/2027 e cancelar não grava',
    (tester) async {
      final service = _InMemoryCalendarFormTaskService(const []);

      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: TaskFlowTheme.light(),
          home: MainScreen(taskService: service),
        ),
      );
      await _aguardarQuadros(tester);

      try {
        await tester.tap(find.byTooltip('Criar').first);
        await _aguardarQuadros(tester);

        await tester.tap(find.text('Datas').hitTestable());
        await _aguardarQuadros(tester);

        final card = find.ancestor(
          of: find.text('Período 1'),
          matching: find.byType(Card),
        );
        if (card.evaluate().isNotEmpty) {
          await tester.tap(
            find.descendant(
              of: card,
              matching: find.textContaining(RegExp(r'\d+/\d+/\d+ - \d+/\d+/\d+')),
            ),
          );
        } else {
          await tester.tap(find.byIcon(Icons.add_circle).first);
          await _aguardarQuadros(tester);
          await tester.tap(find.byIcon(Icons.date_range).first);
        }
        await _aguardarQuadros(tester);

        expect(find.text('Dias'), findsOneWidget);
        expect(find.text('Meses'), findsOneWidget);
        expect(find.text('Anos'), findsOneWidget);

        // Navega para 2026 -> Dez -> Dias -> 30 -> Próximo mês -> 3
        await _tocar(tester, find.text('Anos'));
        await _tocar(tester, find.text('2026'));
        await _tocar(tester, find.text('Meses'));
        await _tocar(tester, find.text('Dez'));
        await _tocar(tester, find.text('Dias'));
        await _tocar(tester, _dia(30));
        await _tocar(tester, find.byTooltip('Próximo mês'));
        await _tocar(tester, _dia(3));
        await _tocar(tester, find.widgetWithText(ElevatedButton, 'Salvar'));

        expect(find.text('30/12/2026 - 3/1/2027'), findsOneWidget);

        // Cancelar o formulário inteiro não grava nada
        await tester.tap(find.text('Cancelar').last);
        await _aguardarQuadros(tester);
        expect(service.createCalls, 0);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await Supabase.instance.client.removeAllChannels();
        await tester.pump(const Duration(seconds: 6));
      }
    },
  );
}
