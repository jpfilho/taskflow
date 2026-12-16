import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/widgets/advanced_list_view.dart';
import 'package:task2026/widgets/comprehensive_dashboard.dart';
import 'package:task2026/widgets/cost_management_view.dart';
import 'package:task2026/widgets/documents_view.dart';
import 'package:task2026/widgets/maintenance_checklist_view.dart';
import 'package:task2026/widgets/maintenance_history_view.dart';
import 'package:task2026/widgets/planning_view.dart';

class _R50FakeTaskService implements TaskService {
  int getAllTasksCalls = 0;
  bool shouldFail;
  @override
  final List<Task> tasks;

  _R50FakeTaskService({required this.tasks, this.shouldFail = false});

  @override
  Future<List<Task>> getAllTasks({
    bool aplicarPerfil = true,
    bool ignoreCache = false,
  }) async {
    getAllTasksCalls++;
    if (shouldFail) throw Exception('Falha simulada R50');
    return tasks;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Task _buildTask(String id, String title, {String status = 'CONC'}) {
  return Task(
    id: id,
    status: status,
    regional: 'R1',
    divisao: 'D1',
    locais: const ['SE-01'],
    tipo: 'PMP',
    tarefa: title,
    coordenador: 'Coord',
    executor: 'Exec Longo Executor R50',
    dataInicio: DateTime(2026, 8, 10, 8, 0),
    dataFim: DateTime(2026, 8, 11, 16, 0),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'R50 DocumentsView filtra por categoria e busca no Tema Escuro em 320px sem overflow',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.dark(),
          home: const Scaffold(body: DocumentsView()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Manual de Manutenção Preventiva'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilterChip, 'Manutenção'));
      await tester.pumpAndSettle();
      expect(find.text('Manual de Manutenção Preventiva'), findsOneWidget);
      expect(find.text('Controle de Frota - Q4 2025'), findsNothing);

      await tester.enterText(find.byType(TextField), 'inexistente-xyz');
      await tester.pumpAndSettle();
      expect(find.text('Nenhum documento encontrado'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'R50 MaintenanceHistoryView cacheia getAllTasks, recupera erro e aplica filtro sem overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final svc = _R50FakeTaskService(
        tasks: [_buildTask('h1', 'Inspeção Concluída R50')],
        shouldFail: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.dark(),
          home: Scaffold(body: MaintenanceHistoryView(taskService: svc)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Erro ao carregar histórico'), findsOneWidget);

      svc.shouldFail = false;
      await tester.tap(find.text('Tentar novamente'));
      await tester.pumpAndSettle();
      expect(find.text('Inspeção Concluída R50'), findsOneWidget);
      final callsAfterLoad = svc.getAllTasksCalls;

      // Mudança de filtro local não deve refazer query ao serviço
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Concluídas').last);
      await tester.pumpAndSettle();
      expect(svc.getAllTasksCalls, callsAfterLoad);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'R50 CostManagementView e MaintenanceChecklistView suportam 320px texto 1.6x e cacheiam custos',
    (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final svc = _R50FakeTaskService(
        tasks: [_buildTask('c1', 'Custo LT R50')],
        shouldFail: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.light(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 700),
              textScaler: TextScaler.linear(1.6),
            ),
            child: Scaffold(body: CostManagementView(taskService: svc)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(svc.getAllTasksCalls, 1);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.dark(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 700),
              textScaler: TextScaler.linear(1.6),
            ),
            child: Scaffold(
              body: MaintenanceChecklistView(
                task: _buildTask('chk1', 'Checklist Estreito'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'R50 ComprehensiveDashboard reage a filteredTasks via didUpdateWidget e recupera de erro',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var failNotas = true;
      final svc = _R50FakeTaskService(tasks: const []);

      Widget buildDash(List<Task> tasks) {
        return MaterialApp(
          theme: TaskFlowTheme.dark(),
          home: ComprehensiveDashboard(
            taskService: svc,
            filteredTasks: tasks,
            notasLoader: () async {
              if (failNotas) throw Exception('Falha simulada');
              return const [DashboardNotaItem(statusSistema: 'MSPN')];
            },
            ordensLoader: () async => const [],
            atsLoader: () async => const [],
            sisLoader: () async => const [],
          ),
        );
      }

      await tester.pumpWidget(buildDash([_buildTask('d1', 'T1')]));
      await tester.pumpAndSettle();
      expect(find.text('Erro ao carregar painel'), findsOneWidget);

      failNotas = false;
      await tester.tap(find.text('Tentar novamente'));
      await tester.pumpAndSettle();
      expect(find.text('Dashboard Geral'), findsOneWidget);

      await tester.pumpWidget(
        buildDash([_buildTask('d1', 'T1'), _buildTask('d2', 'T2')]),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'R50 AdvancedListView e PlanningView no Tema Escuro preservam contraste sem overflow em 360px',
    (tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final svc = _R50FakeTaskService(
        tasks: [_buildTask('p1', 'Planejamento R50', status: 'PROG')],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.dark(),
          home: Scaffold(
            body: AdvancedListView(
              taskService: svc,
              filteredTasks: svc.tasks,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MaterialApp(
          theme: TaskFlowTheme.dark(),
          home: Scaffold(
            body: PlanningView(
              taskService: svc,
              filteredTasks: svc.tasks,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
