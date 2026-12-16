import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/si.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/widgets/task_table.dart';

import 'captura_r3.dart';

Task _buildTask({
  required String id,
  required String title,
  String? parentId,
  String si = '',
}) {
  return Task(
    id: id,
    status: 'PROG',
    regional: 'REGIONAL NORDESTE',
    divisao: 'NEPTRFMT',
    segmento: 'SUBESTAÇÕES',
    locais: const ['SE ALFA 230KV'],
    tipo: 'Manutenção Preventiva',
    tarefa: title,
    ordem: 'ORD-001',
    si: si,
    equipes: const ['EQUIPE SE-01'],
    executores: const ['JOÃO SILVA'],
    coordenador: 'ENG. LEONARDO',
    parentId: parentId,
    dataInicio: DateTime(2026, 12, 10),
    dataFim: DateTime(2026, 12, 12),
  );
}

class _FakeSubtasksTaskService implements TaskService {
  bool falhar = true;
  int chamadas = 0;

  @override
  Future<List<Task>> getSubtasks(String parentId) async {
    chamadas++;
    if (falhar) {
      throw Exception('Erro simulado ao carregar subtarefas');
    }
    return [
      _buildTask(
        id: 'sub-r27-1',
        title: 'Subtarefa carregada R27',
        parentId: parentId,
      ),
    ];
  }

  @override
  Future<({
    Map<String, int> notasNaoEncerradas,
    Map<String, int> ordensNaoEncerradas,
    Map<String, int> atsNaoEncerradas,
  })> getEncerramentoSapPorTarefas(List<String> taskIds) async => (
        notasNaoEncerradas: <String, int>{},
        ordensNaoEncerradas: <String, int>{},
        atsNaoEncerradas: <String, int>{},
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrapTable({
  required Widget child,
  double textScale = 1.0,
}) {
  final base = TaskFlowTheme.light();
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    try {
      await Supabase.initialize(
        url: 'http://127.0.0.1:9',
        anonKey: 'task-table-r27-fixture',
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
    'corrida em _loadCounts não sobrescreve contagens mais recentes por resposta tardia',
    (tester) async {
      tester.view.physicalSize = const Size(1600, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final vController = ScrollController();
      addTearDown(vController.dispose);

      final lentaA = Completer<Map<String, int>>();
      final taskA = _buildTask(id: 'task-r27-a', title: 'Atividade A R27');
      final taskB = _buildTask(id: 'task-r27-b', title: 'Atividade B R27');

      Future<Map<String, int>> notasCountLoader(List<String> ids) async {
        if (ids.contains('task-r27-a')) {
          return lentaA.future;
        }
        return {'task-r27-b': 3};
      }

      await tester.pumpWidget(
        _wrapTable(
          child: TaskTable(
            tasks: [taskA],
            scrollController: vController,
            notasCountLoader: notasCountLoader,
          ),
        ),
      );
      await tester.pump();

      // Atualiza para tarefa B antes de A responder
      await tester.pumpWidget(
        _wrapTable(
          child: TaskTable(
            tasks: [taskB],
            scrollController: vController,
            notasCountLoader: notasCountLoader,
          ),
        ),
      );
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('3'), findsWidgets);

      // Resposta tardia de A tenta devolver 9 para ambos
      lentaA.complete({'task-r27-a': 9, 'task-r27-b': 9});
      await tester.pumpAndSettle();

      expect(find.text('3'), findsWidgets);
      expect(find.text('9'), findsNothing);
    },
  );

  testWidgets(
    'erro ao expandir subtarefas exibe SnackBar, reverte expansão local e permite nova tentativa',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final vController = ScrollController();
      addTearDown(vController.dispose);

      final fakeService = _FakeSubtasksTaskService();
      final parentTask = _buildTask(id: 'parent-r27', title: 'Atividade Pai R27');
      final childPlaceholder = _buildTask(
        id: 'sub-r27-1',
        title: 'Subtarefa carregada R27',
        parentId: 'parent-r27',
      );

      await tester.pumpWidget(
        _wrapTable(
          child: TaskTable(
            tasks: [parentTask, childPlaceholder],
            scrollController: vController,
            taskService: fakeService,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Subtarefa carregada R27'), findsNothing);

      // 1ª tentativa falha -> SnackBar e expansão revertida
      await tester.tap(find.byTooltip('Expandir subtarefas'));
      await tester.pumpAndSettle();

      expect(
        find.text('Não foi possível carregar as subtarefas. Tente novamente.'),
        findsOneWidget,
      );
      expect(find.text('Subtarefa carregada R27'), findsNothing);
      expect(find.byTooltip('Expandir subtarefas'), findsOneWidget);

      // 2ª tentativa com serviço recuperado -> exibe subtarefa
      fakeService.falhar = false;
      await tester.tap(find.byTooltip('Expandir subtarefas'));
      await tester.pumpAndSettle();

      expect(find.text('Subtarefa carregada R27'), findsOneWidget);
      expect(fakeService.chamadas, 2);
    },
  );

  testWidgets(
    'duplo clique em Notas SAP dispara uma única consulta e falha não expõe exceção bruta',
    (tester) async {
      tester.view.physicalSize = const Size(1600, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final vController = ScrollController();
      final hController = ScrollController();
      addTearDown(vController.dispose);
      addTearDown(hController.dispose);

      var chamadasNotas = 0;
      final pendente = Completer<List<NotaSAP>>();

      await tester.pumpWidget(
        _wrapTable(
          child: TaskTable(
            tasks: [_buildTask(id: 'task-r27-nota', title: 'Atividade Nota R27')],
            scrollController: vController,
            horizontalController: hController,
            notasCountLoader: (_) async => {'task-r27-nota': 2},
            notasByTaskLoader: (_) {
              chamadasNotas++;
              return pendente.future;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Localiza célula de Nota (badge '2')
      final notaBadge = find.text('2').first;
      await tester.ensureVisible(notaBadge);
      await tester.tap(notaBadge);
      await tester.pump();
      // Segundo toque enquanto ainda pendente deve ser ignorado
      await tester.tap(notaBadge);
      await tester.pump();

      expect(chamadasNotas, 1);

      pendente.completeError(Exception('secret_token_internal_postgres_401'));
      await tester.pumpAndSettle();

      expect(find.text('Erro ao carregar notas'), findsOneWidget);
      expect(
        find.text('Não foi possível carregar as notas SAP vinculadas. Tente novamente.'),
        findsOneWidget,
      );
      expect(find.textContaining('secret_token_internal'), findsNothing);

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'trocar horizontalController em didUpdateWidget sincroniza sem erro ou vazamento',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final vController = ScrollController();
      final hController1 = ScrollController();
      final hController2 = ScrollController();
      addTearDown(vController.dispose);
      addTearDown(hController1.dispose);
      addTearDown(hController2.dispose);

      final tasks = [_buildTask(id: 'task-r27-scroll', title: 'Atividade Scroll R27')];

      await tester.pumpWidget(
        _wrapTable(
          child: TaskTable(
            tasks: tasks,
            scrollController: vController,
            horizontalController: hController1,
          ),
        ),
      );
      await tester.pumpAndSettle();

      hController1.jumpTo(120);
      await tester.pump();

      await tester.pumpWidget(
        _wrapTable(
          child: TaskTable(
            tasks: tasks,
            scrollController: vController,
            horizontalController: hController2,
          ),
        ),
      );
      await tester.pumpAndSettle();

      hController2.jumpTo(180);
      await tester.pump();
      expect(hController2.offset, 180);

      // Desmonta a tabela para validar dispose limpo
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'celular 390x844 a 1,6x não abre texto SI da tarefa quando não há SI vinculada e exibe SIs vinculadas quando existir',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await prepararCapturaR3(tester, mesmoSemCaptura: true);

      final vController = ScrollController();
      final hController = ScrollController();
      addTearDown(vController.dispose);
      addTearDown(hController.dispose);

      const longSiText =
          'SI-2026-99887766 — Desligamento programado de longa duração no barramento '
          '230kV da Subestação Teresina Norte com coordenação regional e testes de proteção.';

      await tester.pumpWidget(
        _wrapTable(
          textScale: 1.6,
          child: TaskTable(
            tasks: [
              _buildTask(
                id: 'task-r27-si',
                title: 'Atividade SI R27',
                si: longSiText,
              ),
            ],
            scrollController: vController,
            horizontalController: hController,
            sisCountLoader: (_) async => {'task-r27-si': 0},
            sisByTaskLoader: (_) async => const <SI>[],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Rola horizontalmente até o máximo para revelar a célula SI na tabela
      hController.jumpTo(hController.position.maxScrollExtent);
      await tester.pumpAndSettle();

      // A célula SI está inativa e não abre o antigo diálogo de texto livre
      final siIconSemVinculo = find.byIcon(Icons.description).hitTestable().last;
      await tester.tap(siIconSemVinculo);
      await tester.pumpAndSettle();

      expect(find.text('SI da Tarefa'), findsNothing);
      expect(find.text('SI informada na tarefa'), findsNothing);
      expect(find.text(longSiText), findsNothing);
      expect(tester.takeException(), isNull);

      // Com SI vinculada, o toque abre SIs Vinculadas normalmente
      await tester.pumpWidget(
        _wrapTable(
          textScale: 1.6,
          child: TaskTable(
            key: const ValueKey('task-table-r27-com-si'),
            tasks: [
              _buildTask(
                id: 'task-r27-si',
                title: 'Atividade SI R27',
                si: longSiText,
              ),
            ],
            scrollController: vController,
            horizontalController: hController,
            sisCountLoader: (_) async => {'task-r27-si': 1},
            sisByTaskLoader: (_) async => [
              SI(
                id: 'si-r27-1',
                solicitacao: 'SI-2026-1010',
                tipo: 'T5',
                statusSistema: 'LIB',
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      hController.jumpTo(hController.position.maxScrollExtent);
      await tester.pumpAndSettle();

      final siIconComVinculo = find.byIcon(Icons.description).hitTestable().last;
      await tester.tap(siIconComVinculo);
      await tester.pumpAndSettle();

      expect(find.text('SIs Vinculadas'), findsOneWidget);
      expect(find.text('SI: SI-2026-1010'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Fechar'));
      await tester.pumpAndSettle();
      expect(find.text('SIs Vinculadas'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
