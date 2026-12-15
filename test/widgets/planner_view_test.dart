import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/status.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/widgets/planner_view.dart';
import 'package:task2026/widgets/task_form_dialog.dart'
    show resolveInitialTaskFormStatus;
import '../helpers/real_font_loader.dart';

class _UpdateCall {
  final String id;
  final Task task;

  const _UpdateCall(this.id, this.task);
}

class _FakeTaskService implements TaskService {
  final List<_UpdateCall> updateCalls = [];
  bool shouldThrowOnUpdate = false;
  bool shouldReturnNullOnUpdate = false;

  @override
  Future<Task?> updateTask(String id, Task updatedTask) async {
    updateCalls.add(_UpdateCall(id, updatedTask));
    if (shouldThrowOnUpdate) {
      throw Exception('Falha simulada ao atualizar tarefa');
    }
    if (shouldReturnNullOnUpdate) {
      return null;
    }
    return updatedTask;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<Status> _fixtureStatuses() => [
  Status(id: 'st-prog', codigo: 'PROG', status: 'Programado', cor: '#2563EB'),
  Status(id: 'st-anda', codigo: 'ANDA', status: 'Em Andamento', cor: '#F59E0B'),
  Status(id: 'st-conc', codigo: 'CONC', status: 'Concluído', cor: '#16A34A'),
  Status(id: 'st-canc', codigo: 'CANC', status: 'Cancelado', cor: '#DC2626'),
  Status(id: 'st-rpar', codigo: 'RPAR', status: 'Reprogramado', cor: '#7C3AED'),
];

List<Task> _fixtureTasks() => [
  Task(
    id: 'task-1',
    statusId: 'st-prog',
    status: 'PROG',
    statusNome: 'Programado',
    regional: 'REG-FICT',
    divisao: 'DIV-FICT-01',
    locais: const ['Subestação Fictícia Norte'],
    tipo: 'MAN',
    tarefa: 'Inspeção de Disjuntor 230kV',
    executores: const ['Pessoa Executora Fictícia A'],
    executor: 'Pessoa Executora Fictícia A',
    coordenador: 'Pessoa Coordenadora Fictícia',
    dataInicio: DateTime(2027, 1, 12),
    dataFim: DateTime(2027, 1, 18),
    prioridade: 'ALTA',
  ),
  Task(
    id: 'task-2',
    statusId: 'st-anda',
    status: 'ANDA',
    statusNome: 'Em Andamento',
    regional: 'REG-FICT',
    divisao: 'DIV-FICT-01',
    locais: const ['Linha Fictícia LT-04'],
    tipo: 'COR',
    tarefa: 'Substituição de Isolador Avariado',
    executores: const ['Pessoa Executora Fictícia B'],
    executor: 'Pessoa Executora Fictícia B',
    coordenador: 'Pessoa Coordenadora Fictícia',
    dataInicio: DateTime(2020, 1, 1),
    dataFim: DateTime(2020, 1, 5),
    prioridade: 'MÉDIA',
  ),
  Task(
    id: 'task-3',
    statusId: 'st-conc',
    status: 'CONC',
    statusNome: 'Concluído',
    regional: 'REG-FICT',
    divisao: 'DIV-FICT-01',
    locais: const ['Subestação Fictícia Sul'],
    tipo: 'PRE',
    tarefa: 'Termografia de Barramento',
    executores: const ['Pessoa Executora Fictícia C'],
    executor: 'Pessoa Executora Fictícia C',
    coordenador: 'Pessoa Coordenadora Fictícia',
    dataInicio: DateTime(2020, 2, 1),
    dataFim: DateTime(2020, 2, 3),
    prioridade: 'BAIXA',
  ),
  Task(
    id: 'task-4',
    statusId: 'st-prog',
    status: 'PROG',
    statusNome: 'Programado',
    regional: 'REG-FICT',
    divisao: 'DIV-FICT-01',
    locais: const ['Subestação Fictícia Norte'],
    tipo: 'MAN',
    tarefa: 'Checklist de Aterramento',
    executores: const ['Pessoa Executora Fictícia D'],
    executor: 'Pessoa Executora Fictícia D',
    coordenador: 'Pessoa Coordenadora Fictícia',
    dataInicio: DateTime(2027, 6, 11),
    dataFim: DateTime(2027, 6, 12),
    parentId: 'task-1',
  ),
];

double _contrastRatio(Color foreground, Color background) {
  final l1 = foreground.computeLuminance();
  final l2 = background.computeLuminance();
  final lighter = l1 > l2 ? l1 : l2;
  final darker = l1 > l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}

Color? _nearestContainerBgColor(WidgetTester tester, Finder target) {
  final targetElement = tester.element(target);
  Color? bg;
  targetElement.visitAncestorElements((element) {
    final widget = element.widget;
    if (widget is Container) {
      if (widget.color != null) {
        bg = widget.color;
        return false;
      }
      final decoration = widget.decoration;
      if (decoration is BoxDecoration && decoration.color != null) {
        bg = decoration.color;
        return false;
      }
    } else if (widget is AnimatedContainer) {
      final decoration = widget.decoration;
      if (decoration is BoxDecoration && decoration.color != null) {
        bg = decoration.color;
        return false;
      }
    }
    return true;
  });
  return bg;
}

bool _isFocusInside(WidgetTester tester, Finder ancestor) {
  final focusContext = FocusManager.instance.primaryFocus?.context;
  if (focusContext == null) return false;
  final targetElement = tester.element(ancestor);
  if (focusContext == targetElement) return true;
  var found = false;
  focusContext.visitAncestorElements((element) {
    if (element == targetElement) {
      found = true;
      return false;
    }
    return true;
  });
  return found;
}

Future<bool> _tabUntilFocused(
  WidgetTester tester,
  Finder target, {
  Finder? excludeDescendant,
  int maxTabs = 30,
}) async {
  for (int i = 0; i < maxTabs; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final insideTarget = _isFocusInside(tester, target);
    final insideExcluded =
        excludeDescendant != null && _isFocusInside(tester, excludeDescendant);
    if (insideTarget && !insideExcluded) {
      return true;
    }
  }
  return false;
}

Widget _buildHarness({
  required ThemeData theme,
  required List<Task> tasks,
  required _FakeTaskService taskService,
  Future<List<Status>> Function()? loadStatuses,
  VoidCallback? onTasksUpdated,
  ValueChanged<Task>? onTaskSelected,
  ValueChanged<Task>? onCreateTask,
  ValueChanged<Task>? onEdit,
  ValueChanged<Task>? onDelete,
  ValueChanged<Task>? onDuplicate,
  ValueChanged<Task>? onCreateSubtask,
  bool canEditTasks = true,
  Future<bool> Function()? ensureCanEdit,
  VoidCallback? onOpenFilters,
  double textScale = 1.0,
  bool applyRobotoFont = false,
}) {
  final effectiveTheme = applyRobotoFont
      ? theme.copyWith(textTheme: theme.textTheme.apply(fontFamily: 'Roboto'))
      : theme;

  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: effectiveTheme,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: child!,
    ),
    home: Scaffold(
      body: PlannerView(
        tasks: tasks,
        taskService: taskService,
        loadStatuses: loadStatuses ?? () async => _fixtureStatuses(),
        onTasksUpdated: onTasksUpdated ?? () {},
        onTaskSelected: onTaskSelected ?? (_) {},
        onCreateTask: onCreateTask,
        onEdit: onEdit ?? (_) {},
        onDelete: onDelete ?? (_) {},
        onDuplicate: onDuplicate ?? (_) {},
        onCreateSubtask: onCreateSubtask ?? (_) {},
        canEditTasks: canEditTasks,
        ensureCanEdit: ensureCanEdit,
        onOpenFilters: onOpenFilters,
      ),
    ),
  );
}

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  group('PlannerView (UI-ATIV-006) — Carregamento, desmontagem e estado vazio', () {
    testWidgets('exibe TFLoading enquanto carrega status e transita para colunas', (
      tester,
    ) async {
      _setViewport(tester, const Size(1440, 900));
      final completer = Completer<List<Status>>();
      final fakeService = _FakeTaskService();

      await tester.pumpWidget(
        _buildHarness(
          theme: TaskFlowTheme.light(),
          tasks: _fixtureTasks(),
          taskService: fakeService,
          loadStatuses: () => completer.future,
        ),
      );
      await tester.pump();

      expect(find.byType(TFLoading), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Carregando colunas do Planner...'), findsOneWidget);

      completer.complete(_fixtureStatuses());
      await tester.pumpAndSettle();

      expect(find.byType(TFLoading), findsNothing);
      expect(find.text('Planner'), findsOneWidget);
      expect(find.text('Programado'), findsOneWidget);
      expect(find.text('Em Andamento'), findsOneWidget);
    });

    testWidgets('permite desmontar durante busca de status sem setState após dispose', (
      tester,
    ) async {
      _setViewport(tester, const Size(390, 844));
      final completer = Completer<List<Status>>();
      final fakeService = _FakeTaskService();

      await tester.pumpWidget(
        _buildHarness(
          theme: TaskFlowTheme.light(),
          tasks: _fixtureTasks(),
          taskService: fakeService,
          loadStatuses: () => completer.future,
        ),
      );
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: Text('Outra tela'))),
      );
      completer.complete(_fixtureStatuses());
      await tester.pumpAndSettle();

      expect(find.text('Outra tela'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('exibe TFEmptyState quando catálogo está vazio e desabilita Nova Tarefa sem Bad state', (
      tester,
    ) async {
      _setViewport(tester, const Size(390, 844));
      final fakeService = _FakeTaskService();
      var onCreateCalls = 0;
      var onEditCalls = 0;

      await tester.pumpWidget(
        _buildHarness(
          theme: TaskFlowTheme.light(),
          tasks: _fixtureTasks(),
          taskService: fakeService,
          loadStatuses: () async => const [],
          onCreateTask: (_) => onCreateCalls++,
          onEdit: (_) => onEditCalls++,
          textScale: 1.6,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(TFEmptyState), findsOneWidget);
      expect(find.text('Nenhum status disponível'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('planner_new_task_action')));
      await tester.pump();

      expect(onCreateCalls, 0);
      expect(onEditCalls, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('exibe estado vazio por coluna quando lista de tarefas filtradas está vazia', (
      tester,
    ) async {
      _setViewport(tester, const Size(1440, 900));
      final fakeService = _FakeTaskService();

      await tester.pumpWidget(
        _buildHarness(
          theme: TaskFlowTheme.light(),
          tasks: const [],
          taskService: fakeService,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('0 tarefas'), findsOneWidget);
      expect(find.text('Nenhuma tarefa'), findsWidgets);
      expect(find.text('Adicionar tarefa'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });

  group('PlannerView (UI-ATIV-006) — Ordem, fallback legado, filtros e scroll horizontal', () {
    testWidgets('preserva ordem dos status, agrupamento, fallback na 1ª coluna e tarefas filtradas', (
      tester,
    ) async {
      _setViewport(tester, const Size(1440, 900));
      final fakeService = _FakeTaskService();
      final unknownStatusTask = Task(
        id: 'task-unknown',
        status: 'LEGADO',
        regional: 'REG-FICT',
        divisao: 'DIV-FICT-01',
        tipo: 'OUT',
        tarefa: 'Registro fictício sem código vigente',
        coordenador: 'Pessoa Coordenadora Fictícia',
        dataInicio: DateTime(2027, 7, 1),
        dataFim: DateTime(2027, 7, 2),
      );

      final allTasks = [..._fixtureTasks(), unknownStatusTask];

      await tester.pumpWidget(
        _buildHarness(
          theme: TaskFlowTheme.light(),
          tasks: allTasks,
          taskService: fakeService,
        ),
      );
      await tester.pumpAndSettle();

      final progX = tester
          .getTopLeft(find.byKey(const ValueKey('planner_column_PROG')))
          .dx;
      final andaX = tester
          .getTopLeft(find.byKey(const ValueKey('planner_column_ANDA')))
          .dx;
      final concX = tester
          .getTopLeft(find.byKey(const ValueKey('planner_column_CONC')))
          .dx;
      expect(progX, lessThan(andaX));
      expect(andaX, lessThan(concX));

      expect(
        find.descendant(
          of: find.byKey(const ValueKey('planner_column_PROG')),
          matching: find.text('Registro fictício sem código vigente'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('planner_column_PROG')),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );

      await tester.pumpWidget(
        _buildHarness(
          theme: TaskFlowTheme.light(),
          tasks: [_fixtureTasks()[1]],
          taskService: fakeService,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1 tarefa'), findsOneWidget);
      expect(find.text('Substituição de Isolador Avariado'), findsOneWidget);
      expect(find.text('Inspeção de Disjuntor 230kV'), findsNothing);
    });

    testWidgets('mantém rolagem horizontal em 1440x900 e 1366x768 até a última coluna', (
      tester,
    ) async {
      for (final viewport in const [Size(1440, 900), Size(1366, 768)]) {
        _setViewport(tester, viewport);
        final fakeService = _FakeTaskService();

        await tester.pumpWidget(
          _buildHarness(
            theme: TaskFlowTheme.light(),
            tasks: _fixtureTasks(),
            taskService: fakeService,
          ),
        );
        await tester.pumpAndSettle();

        final listFinder = find.byKey(const ValueKey('planner_columns_list'));
        final listView = tester.widget<ListView>(listFinder);
        expect(listView.scrollDirection, Axis.horizontal);

        final scrollable = tester.state<ScrollableState>(
          find.descendant(of: listFinder, matching: find.byType(Scrollable)).first,
        );
        expect(scrollable.position.maxScrollExtent, greaterThan(0));

        scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('planner_column_RPAR')), findsOneWidget);
        expect(find.text('Reprogramado'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('não exibe controles inativos no cabeçalho e só mostra Filtros quando conectado', (
      tester,
    ) async {
      _setViewport(tester, const Size(1440, 900));
      final fakeService = _FakeTaskService();

      await tester.pumpWidget(
        _buildHarness(
          theme: TaskFlowTheme.light(),
          tasks: _fixtureTasks(),
          taskService: fakeService,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('Filtros'), findsNothing);
      expect(find.byTooltip('Agrupar por'), findsNothing);

      var filterOpens = 0;
      await tester.pumpWidget(
        _buildHarness(
          theme: TaskFlowTheme.light(),
          tasks: _fixtureTasks(),
          taskService: fakeService,
          onOpenFilters: () => filterOpens++,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('Filtros'), findsOneWidget);
      expect(find.byTooltip('Agrupar por'), findsNothing);
      await tester.tap(find.byTooltip('Filtros'));
      await tester.pump();
      expect(filterOpens, 1);
    });
  });

  group('PlannerView (UI-ATIV-006) — Permissão de consulta vs perfil permitido', () {
    testWidgets('perfil de consulta mantém abertura do detalhe e oculta/bloqueia ações de edição', (
      tester,
    ) async {
      _setViewport(tester, const Size(1440, 900));
      final fakeService = _FakeTaskService();
      final selected = <Task>[];
      final created = <Task>[];
      final edited = <Task>[];
      final deleted = <Task>[];

      await tester.pumpWidget(
        _buildHarness(
          theme: TaskFlowTheme.light(),
          tasks: _fixtureTasks(),
          taskService: fakeService,
          canEditTasks: false,
          onTaskSelected: selected.add,
          onCreateTask: created.add,
          onEdit: edited.add,
          onDelete: deleted.add,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('planner_new_task_action')), findsNothing);
      expect(find.text('Adicionar tarefa'), findsNothing);

      await tester.tap(find.text('Inspeção de Disjuntor 230kV'));
      await tester.pump();
      expect(selected.map((t) => t.id), ['task-1']);

      await tester.tap(find.byKey(const ValueKey('planner_card_menu_task-1')));
      await tester.pumpAndSettle();
      expect(find.text('Visualizar'), findsOneWidget);
      expect(find.text('Editar'), findsNothing);
      expect(find.text('Duplicar'), findsNothing);
      expect(find.text('Criar Subtarefa'), findsNothing);
      expect(find.text('Excluir'), findsNothing);

      await tester.tap(find.text('Visualizar'));
      await tester.pumpAndSettle();
      expect(selected.map((t) => t.id), ['task-1', 'task-1']);

      final startCenter = tester.getCenter(
        find.byKey(const ValueKey('task-1_PROG')),
      );
      final targetCenter = tester.getCenter(
        find.byKey(const ValueKey('planner_column_ANDA')),
      );
      final gesture = await tester.startGesture(startCenter);
      await tester.pump();
      await gesture.moveTo(targetCenter);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Solte aqui para mover'), findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();

      expect(fakeService.updateCalls, isEmpty);
      expect(created, isEmpty);
      expect(edited, isEmpty);
      expect(deleted, isEmpty);
    });

    testWidgets('bloqueia movimentação quando ensureCanEdit nega permissão (ex.: outra divisão)', (
      tester,
    ) async {
      _setViewport(tester, const Size(1440, 900));
      final fakeService = _FakeTaskService();
      var ensureCalls = 0;
      var updatedCount = 0;

      await tester.pumpWidget(
        _buildHarness(
          theme: TaskFlowTheme.light(),
          tasks: _fixtureTasks(),
          taskService: fakeService,
          canEditTasks: true,
          ensureCanEdit: () async {
            ensureCalls++;
            return false;
          },
          onTasksUpdated: () => updatedCount++,
        ),
      );
      await tester.pumpAndSettle();

      final startCenter = tester.getCenter(
        find.byKey(const ValueKey('task-1_PROG')),
      );
      final targetCenter = tester.getCenter(
        find.byKey(const ValueKey('planner_column_ANDA')),
      );

      final gesture = await tester.startGesture(startCenter);
      await tester.pump();
      await gesture.moveTo(Offset(startCenter.dx + 40, startCenter.dy));
      await tester.pump();
      await gesture.moveTo(targetCenter);
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(ensureCalls, 1);
      expect(fakeService.updateCalls, isEmpty);
      expect(updatedCount, 0);
      expect(find.textContaining('Tarefa movida para'), findsNothing);
    });

    testWidgets('perfil fictício permitido executa seleção, menu completo e confirmação de exclusão', (
      tester,
    ) async {
      _setViewport(tester, const Size(1440, 900));
      final fakeService = _FakeTaskService();
      final selected = <Task>[];
      final edited = <Task>[];
      final duplicated = <Task>[];
      final subtasks = <Task>[];
      final deleted = <Task>[];

      await tester.pumpWidget(
        _buildHarness(
          theme: TaskFlowTheme.light(),
          tasks: _fixtureTasks(),
          taskService: fakeService,
          canEditTasks: true,
          ensureCanEdit: () async => true,
          onTaskSelected: selected.add,
          onEdit: edited.add,
          onDelete: deleted.add,
          onDuplicate: duplicated.add,
          onCreateSubtask: subtasks.add,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Inspeção de Disjuntor 230kV'));
      await tester.pump();
      expect(selected.map((t) => t.id), ['task-1']);

      await tester.tap(find.byKey(const ValueKey('planner_card_menu_task-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Visualizar'));
      await tester.pumpAndSettle();
      expect(selected.map((t) => t.id), ['task-1', 'task-1']);

      await tester.longPress(find.text('Inspeção de Disjuntor 230kV'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar'));
      await tester.pumpAndSettle();
      expect(edited.map((t) => t.id), ['task-1']);

      await tester.tap(find.byKey(const ValueKey('planner_card_menu_task-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Duplicar'));
      await tester.pumpAndSettle();
      expect(duplicated.map((t) => t.id), ['task-1']);

      await tester.tap(find.byKey(const ValueKey('planner_card_menu_task-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Criar Subtarefa'));
      await tester.pumpAndSettle();
      expect(subtasks.map((t) => t.id), ['task-1']);

      await tester.tap(find.byKey(const ValueKey('planner_card_menu_task-4')));
      await tester.pumpAndSettle();
      expect(find.text('Criar Subtarefa'), findsNothing);
      Navigator.of(tester.element(find.text('Visualizar'))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('planner_card_menu_task-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Excluir'));
      await tester.pumpAndSettle();

      expect(find.byType(TFModalDialog), findsOneWidget);
      expect(find.text('Confirmar Exclusão'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(TFModalDialog),
          matching: find.text('Cancelar'),
        ),
      );
      await tester.pumpAndSettle();
      expect(deleted, isEmpty);

      await tester.tap(find.byKey(const ValueKey('planner_card_menu_task-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Excluir'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(TFModalDialog),
          matching: find.text('Excluir'),
        ),
      );
      await tester.pumpAndSettle();
      expect(deleted.map((t) => t.id), ['task-1']);
    });
  });

  group('PlannerView (UI-ATIV-006) — Criação pela coluna e movimentação com erro/retorno nulo', () {
    testWidgets('encaminha criação pelo cabeçalho e pela coluna ao fluxo de criação preservando status', (
      tester,
    ) async {
      _setViewport(tester, const Size(1440, 900));
      final fakeService = _FakeTaskService();
      final createFlowDrafts = <Task>[];
      final editByIdCalls = <String>[];

      await tester.pumpWidget(
        _buildHarness(
          theme: TaskFlowTheme.light(),
          tasks: _fixtureTasks(),
          taskService: fakeService,
          onCreateTask: createFlowDrafts.add,
          onEdit: (task) => editByIdCalls.add(task.id),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('planner_new_task_action')));
      await tester.pump();
      expect(createFlowDrafts, hasLength(1));
      expect(createFlowDrafts.last.id, isEmpty);
      expect(createFlowDrafts.last.status, 'PROG');
      expect(createFlowDrafts.last.statusId, 'st-prog');
      expect(editByIdCalls, isEmpty);

      await tester.tap(find.byKey(const ValueKey('planner_add_task_ANDA')));
      await tester.pump();
      expect(createFlowDrafts, hasLength(2));
      expect(createFlowDrafts.last.id, isEmpty);
      expect(createFlowDrafts.last.status, 'ANDA');
      expect(createFlowDrafts.last.statusId, 'st-anda');
      expect(createFlowDrafts.last.statusNome, 'Em Andamento');
      expect(editByIdCalls, isEmpty);
    });

    test('resolveInitialTaskFormStatus pré-seleciona status da coluna quando válido e faz fallback quando inválido', () {
      final catalog = _fixtureStatuses();

      final byId = resolveInitialTaskFormStatus(
        catalog,
        initialStatusId: 'st-anda',
      );
      expect(byId?.codigo, 'ANDA');
      expect(byId?.id, 'st-anda');

      final byCode = resolveInitialTaskFormStatus(
        catalog,
        initialStatusCode: 'conc',
      );
      expect(byCode?.codigo, 'CONC');
      expect(byCode?.id, 'st-conc');

      final invalidFallback = resolveInitialTaskFormStatus(
        catalog,
        initialStatusId: 'inexistente',
        initialStatusCode: 'NAO_EXISTE',
      );
      expect(invalidFallback?.codigo, 'PROG');

      final defaultNoArgs = resolveInitialTaskFormStatus(catalog);
      expect(defaultNoArgs?.codigo, 'PROG');

      expect(resolveInitialTaskFormStatus(const []), isNull);
    });

    testWidgets('exibe feedback de drag-hover e move tarefa ao soltar em coluna diferente', (
      tester,
    ) async {
      _setViewport(tester, const Size(1440, 900));
      final fakeService = _FakeTaskService();
      var updatedCount = 0;

      await tester.pumpWidget(
        _buildHarness(
          theme: TaskFlowTheme.light(),
          tasks: _fixtureTasks(),
          taskService: fakeService,
          ensureCanEdit: () async => true,
          onTasksUpdated: () => updatedCount++,
        ),
      );
      await tester.pumpAndSettle();

      final sourceCard = find.byKey(const ValueKey('task-1_PROG'));
      final targetColumn = find.byKey(const ValueKey('planner_column_ANDA'));

      final startCenter = tester.getCenter(sourceCard);
      final targetCenter = tester.getCenter(targetColumn);

      final gesture = await tester.startGesture(startCenter);
      await tester.pump();
      await gesture.moveTo(Offset(startCenter.dx + 40, startCenter.dy));
      await tester.pump();
      await gesture.moveTo(targetCenter);
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Solte aqui para mover'), findsOneWidget);

      await gesture.up();
      await tester.pumpAndSettle();

      expect(fakeService.updateCalls, hasLength(1));
      expect(fakeService.updateCalls.first.id, 'task-1');
      expect(fakeService.updateCalls.first.task.status, 'ANDA');
      expect(fakeService.updateCalls.first.task.statusId, 'st-anda');
      expect(fakeService.updateCalls.first.task.statusNome, 'Em Andamento');
      expect(updatedCount, 1);
      expect(find.text('Tarefa movida para Em Andamento'), findsOneWidget);
    });

    testWidgets('rejeita soltar tarefa na mesma coluna de status sem chamar updateTask', (
      tester,
    ) async {
      _setViewport(tester, const Size(1440, 900));
      final fakeService = _FakeTaskService();
      var updatedCount = 0;

      await tester.pumpWidget(
        _buildHarness(
          theme: TaskFlowTheme.light(),
          tasks: _fixtureTasks(),
          taskService: fakeService,
          onTasksUpdated: () => updatedCount++,
        ),
      );
      await tester.pumpAndSettle();

      final sourceCard = find.byKey(const ValueKey('task-1_PROG'));
      final sameColumn = find.byKey(const ValueKey('planner_column_PROG'));

      final startCenter = tester.getCenter(sourceCard);
      final sameColRect = tester.getRect(sameColumn);
      final sameColBottom = Offset(
        sameColRect.center.dx,
        sameColRect.bottom - 90,
      );

      final gesture = await tester.startGesture(startCenter);
      await tester.pump();
      await gesture.moveTo(sameColBottom);
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Solte aqui para mover'), findsNothing);

      await gesture.up();
      await tester.pumpAndSettle();

      expect(fakeService.updateCalls, isEmpty);
      expect(updatedCount, 0);
    });

    testWidgets('trata retorno nulo de updateTask como falha sem mensagem de sucesso', (
      tester,
    ) async {
      _setViewport(tester, const Size(1440, 900));
      final fakeService = _FakeTaskService()..shouldReturnNullOnUpdate = true;
      var updatedCount = 0;

      await tester.pumpWidget(
        _buildHarness(
          theme: TaskFlowTheme.light(),
          tasks: _fixtureTasks(),
          taskService: fakeService,
          ensureCanEdit: () async => true,
          onTasksUpdated: () => updatedCount++,
        ),
      );
      await tester.pumpAndSettle();

      final startCenter = tester.getCenter(
        find.byKey(const ValueKey('task-1_PROG')),
      );
      final targetCenter = tester.getCenter(
        find.byKey(const ValueKey('planner_column_ANDA')),
      );

      final gesture = await tester.startGesture(startCenter);
      await tester.pump();
      await gesture.moveTo(Offset(startCenter.dx + 40, startCenter.dy));
      await tester.pump();
      await gesture.moveTo(targetCenter);
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(fakeService.updateCalls, hasLength(1));
      expect(updatedCount, 0);
      expect(find.textContaining('Tarefa movida para'), findsNothing);
      expect(find.textContaining('Erro ao mover tarefa'), findsOneWidget);
    });

    testWidgets('exibe feedback de erro quando updateTask lança exceção', (
      tester,
    ) async {
      _setViewport(tester, const Size(1440, 900));
      final fakeService = _FakeTaskService()..shouldThrowOnUpdate = true;
      var updatedCount = 0;

      await tester.pumpWidget(
        _buildHarness(
          theme: TaskFlowTheme.light(),
          tasks: _fixtureTasks(),
          taskService: fakeService,
          onTasksUpdated: () => updatedCount++,
        ),
      );
      await tester.pumpAndSettle();

      final startCenter = tester.getCenter(
        find.byKey(const ValueKey('task-1_PROG')),
      );
      final targetCenter = tester.getCenter(
        find.byKey(const ValueKey('planner_column_ANDA')),
      );

      final gesture = await tester.startGesture(startCenter);
      await tester.pump();
      await gesture.moveTo(Offset(startCenter.dx + 40, startCenter.dy));
      await tester.pump();
      await gesture.moveTo(targetCenter);
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(fakeService.updateCalls, hasLength(1));
      expect(updatedCount, 0);
      expect(find.textContaining('Tarefa movida para'), findsNothing);
      expect(find.textContaining('Erro ao mover tarefa'), findsOneWidget);
    });
  });

  group('PlannerView (UI-ATIV-006) — Teclado e foco visível', () {
    testWidgets('permite navegar por Tab e ativar Nova Tarefa, card e menu via Enter', (
      tester,
    ) async {
      _setViewport(tester, const Size(1440, 900));
      final fakeService = _FakeTaskService();
      final created = <Task>[];
      final selected = <Task>[];

      await tester.pumpWidget(
        _buildHarness(
          theme: TaskFlowTheme.light(),
          tasks: _fixtureTasks(),
          taskService: fakeService,
          onCreateTask: created.add,
          onTaskSelected: selected.add,
        ),
      );
      await tester.pumpAndSettle();

      final focusedNewTask = await _tabUntilFocused(
        tester,
        find.byKey(const ValueKey('planner_new_task_action')),
      );
      expect(focusedNewTask, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(created, hasLength(1));

      final cardFinder = find.byKey(const ValueKey('task-1_PROG'));
      final menuButtonFinder = find.byKey(
        const ValueKey('planner_card_menu_task-1'),
      );
      final focusedCard = await _tabUntilFocused(
        tester,
        cardFinder,
        excludeDescendant: menuButtonFinder,
      );
      expect(focusedCard, isTrue);
      await tester.pumpAndSettle();

      final cardContainer = tester.widget<AnimatedContainer>(
        find
            .descendant(of: cardFinder, matching: find.byType(AnimatedContainer))
            .first,
      );
      final decoration = cardContainer.decoration! as BoxDecoration;
      final border = decoration.border! as Border;
      expect(border.top.color, TaskFlowThemeExtension.light().colors.borderFocus);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(selected.map((t) => t.id), ['task-1']);

      final focusedMenu = await _tabUntilFocused(tester, menuButtonFinder);
      expect(focusedMenu, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Editar'), findsOneWidget);
      expect(find.text('Excluir'), findsOneWidget);
    });
  });

  group('PlannerView (UI-ATIV-006) — Tema Claro: 4 larguras, datas completas e contraste', () {
    for (final (width, height, scale) in const [
      (320.0, 640.0, 2.0),
      (390.0, 844.0, 1.6),
      (768.0, 1024.0, 1.6),
      (1440.0, 900.0, 1.0),
    ]) {
      testWidgets(
        'Claro ${width.toInt()}x${height.toInt()} texto ${(scale * 100).round()}%: datas completas sem truncar, consulta e scroll',
        (tester) async {
          _setViewport(tester, Size(width, height));
          await tester.runAsync(loadRealTestFonts);
          final fakeService = _FakeTaskService();
          final selected = <Task>[];
          final tasks = _fixtureTasks();

          await tester.pumpWidget(
            _buildHarness(
              theme: TaskFlowTheme.light(),
              tasks: tasks,
              taskService: fakeService,
              onTaskSelected: selected.add,
              textScale: scale,
              applyRobotoFont: true,
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.text('Planner'), findsOneWidget);

          final dateFinder = find.text('12/01/2027 - 18/01/2027').hitTestable();
          expect(dateFinder, findsWidgets);
          final dateParagraph = tester.renderObject<RenderParagraph>(
            dateFinder.first,
          );
          expect(
            dateParagraph.didExceedMaxLines,
            isFalse,
            reason:
                'Intervalo de datas não pode truncar em ${width.toInt()}px @ ${(scale * 100).round()}%',
          );

          final dateWidget = tester.widget<Text>(dateFinder.first);
          final cardBg = _nearestContainerBgColor(tester, dateFinder.first)!;
          expect(
            _contrastRatio(dateWidget.style!.color!, cardBg),
            greaterThanOrEqualTo(4.5),
          );

          final firstTitle = find.text(tasks.first.tarefa);
          expect(firstTitle.hitTestable(), findsOneWidget);
          await tester.tap(firstTitle);
          await tester.pumpAndSettle();
          expect(selected.map((t) => t.id), ['task-1']);

          await tester.longPress(firstTitle);
          await tester.pumpAndSettle();
          expect(find.text('Visualizar'), findsOneWidget);
          await tester.tap(find.text('Visualizar'));
          await tester.pumpAndSettle();
          expect(selected.map((t) => t.id), ['task-1', 'task-1']);

          final programado = find.text('Programado');
          final concluido = find.text('Concluído');
          final headerY = tester.getCenter(programado).dy;
          for (
            var swipe = 0;
            swipe < 5 && concluido.hitTestable().evaluate().isEmpty;
            swipe++
          ) {
            await tester.dragFrom(
              Offset(width - 24, headerY),
              Offset(-width * 0.7, 0),
            );
            await tester.pumpAndSettle();
          }
          if (concluido.evaluate().isNotEmpty) {
            await tester.ensureVisible(concluido);
            await tester.pumpAndSettle();
          }
          expect(concluido.hitTestable(), findsOneWidget);

          final doneTitle = find.text(tasks[2].tarefa);
          expect(doneTitle.hitTestable(), findsOneWidget);
          final doneDateFinder = find
              .text('01/02/2020 - 03/02/2020')
              .hitTestable();
          expect(doneDateFinder, findsOneWidget);
          expect(
            tester.renderObject<RenderParagraph>(doneDateFinder).didExceedMaxLines,
            isFalse,
          );

          await tester.tap(doneTitle);
          await tester.pumpAndSettle();
          expect(selected.last.id, 'task-3');
          expect(fakeService.updateCalls, isEmpty);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('valida identidade e contraste WCAG AA (>= 4.5:1) completo no tema Claro', (
      tester,
    ) async {
      _setViewport(tester, const Size(1440, 900));
      final fakeService = _FakeTaskService();

      await tester.pumpWidget(
        _buildHarness(
          theme: TaskFlowTheme.light(),
          tasks: _fixtureTasks(),
          taskService: fakeService,
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      final titleWidget = tester.widget<Text>(find.text('Planner'));
      expect(titleWidget.style?.color, TFPrimitiveColors.navy800);

      final headerBg = _nearestContainerBgColor(tester, find.text('Planner'))!;
      expect(
        _contrastRatio(titleWidget.style!.color!, headerBg),
        greaterThanOrEqualTo(4.5),
      );

      final andaTitleFinder = find.text('Em Andamento');
      final andaTitle = tester.widget<Text>(andaTitleFinder);
      final andaHeaderBg = _nearestContainerBgColor(tester, andaTitleFinder)!;
      expect(
        _contrastRatio(andaTitle.style!.color!, andaHeaderBg),
        greaterThanOrEqualTo(4.5),
      );

      final andaCountFinder = find.descendant(
        of: find.byKey(const ValueKey('planner_column_ANDA')),
        matching: find.text('1'),
      );
      final andaCountText = tester.widget<Text>(andaCountFinder);
      final andaCountBg = _nearestContainerBgColor(tester, andaCountFinder)!;
      expect(
        _contrastRatio(andaCountText.style!.color!, andaCountBg),
        greaterThanOrEqualTo(4.5),
      );

      final overdueDateFinder = find.text('01/01/2020 - 05/01/2020');
      final overdueDateText = tester.widget<Text>(overdueDateFinder);
      final cardBg = _nearestContainerBgColor(tester, overdueDateFinder)!;
      expect(
        _contrastRatio(overdueDateText.style!.color!, cardBg),
        greaterThanOrEqualTo(4.5),
      );

      for (final priorityLabel in const ['ALTA', 'MÉDIA', 'BAIXA']) {
        final badgeFinder = find.ancestor(
          of: find.text(priorityLabel),
          matching: find.byType(TFStatusBadge),
        );
        final badge = tester.widget<TFStatusBadge>(badgeFinder);
        final badgeCardBg = _nearestContainerBgColor(tester, badgeFinder)!;
        final fg = badge.customColor!;
        final blendedBg = Color.alphaBlend(
          fg.withValues(alpha: 0.15),
          badgeCardBg,
        );
        expect(
          _contrastRatio(fg, blendedBg),
          greaterThanOrEqualTo(4.5),
        );
      }
    });
  });

  group('PlannerView (UI-ATIV-006) — Regressão das outras aparências (Escuro e AXIA)', () {
    final regressionThemes = <String, ({ThemeData data, Color expectedHeading})>{
      'Escuro': (
        data: TaskFlowTheme.dark(),
        expectedHeading: TFPrimitiveColors.slate50,
      ),
      'AXIA': (
        data: TaskFlowTheme.axia(),
        expectedHeading: TFPrimitiveColors.axiaNavy,
      ),
    };

    for (final entry in regressionThemes.entries) {
      testWidgets(
        'sem regressão de layout, identidade e contraste em ${entry.key} (1440x900, 1366x768 e 1.25x)',
        (tester) async {
          for (final (viewport, scale) in const [
            (Size(1440, 900), 1.0),
            (Size(1366, 768), 1.25),
          ]) {
            _setViewport(tester, viewport);
            final fakeService = _FakeTaskService();

            await tester.pumpWidget(
              _buildHarness(
                theme: entry.value.data,
                tasks: _fixtureTasks(),
                taskService: fakeService,
                textScale: scale,
              ),
            );
            await tester.pumpAndSettle();

            expect(
              tester.takeException(),
              isNull,
              reason: 'Regressão no tema ${entry.key} em $viewport @ $scale',
            );

            final titleWidget = tester.widget<Text>(find.text('Planner'));
            expect(titleWidget.style?.color, entry.value.expectedHeading);

            final headerBg = _nearestContainerBgColor(
              tester,
              find.text('Planner'),
            )!;
            expect(
              _contrastRatio(titleWidget.style!.color!, headerBg),
              greaterThanOrEqualTo(4.5),
            );

            final overdueDateFinder = find.text('01/01/2020 - 05/01/2020');
            expect(overdueDateFinder, findsOneWidget);
            expect(
              tester
                  .renderObject<RenderParagraph>(overdueDateFinder)
                  .didExceedMaxLines,
              isFalse,
            );
          }
        },
      );
    }
  });
}
