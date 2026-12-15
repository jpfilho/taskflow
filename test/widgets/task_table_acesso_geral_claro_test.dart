import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/models/task_table_column.dart';
import 'package:task2026/widgets/common/task_table_column_picker_dialog.dart';
import 'package:task2026/widgets/task_table.dart';
import 'package:task2026/widgets/task_view_dialog.dart';

const String _kParentWithChildrenId = 'task-fict-pai-01';
const String _kParentWithChildrenTitle =
    'Manutenção Preventiva Completa de Subestação Seccionadora Norte com Inspeção Termográfica Prolongada';
const String _kFirstSubtaskTitle =
    'Subtarefa Fictícia 01 — Verificação de Relés de Proteção Diferencial e Cablagem Auxiliar no Painel Principal';
const String _kSecondSubtaskTitle =
    'Subtarefa Fictícia 02 — Ensaio Funcional de Disjuntores de Alta Tensão e Registro Fotográfico Técnico';
const String _kExecutorPeriodName = 'Carlos Eduardo Ferreira da Silva';
const String _kFrotaPeriodName =
    'Caminhonete 4x4 Operacional Fictícia - ABC-1234 - Cabine Dupla';
const String _kLastTaskId = 'task-fict-pai-20';
const String _kLastTaskTitle =
    'Atividade Final da Tabela — Inspeção Integrada de Encerramento Operacional do Setor Sul';

/// Gerador local de fixtures fictícias (pais longos, subtarefas longas e períodos).
List<Task> _buildFictitiousTasks() {
  final baseStart = DateTime(2026, 6, 1);
  final tasks = <Task>[];

  const statuses = <String>[
    'ANDA',
    'ANDA',
    'ANDA',
    'ANDA',
    'ANDA',
    'PROG',
    'PROG',
    'PROG',
    'PROG',
    'PROG',
    'CONC',
    'CONC',
    'CONC',
    'CONC',
    'CONC',
    'RPAR',
    'RPAR',
    'CANC',
    'CANC',
    'CANC',
  ];

  const statusNames = <String, String>{
    'ANDA': 'Em Andamento',
    'PROG': 'Programada',
    'CONC': 'Concluída',
    'RPAR': 'Reprogramada',
    'CANC': 'Cancelada',
  };

  for (var i = 0; i < statuses.length; i++) {
    final index = i + 1;
    final id = index == 1
        ? _kParentWithChildrenId
        : index == statuses.length
        ? _kLastTaskId
        : 'task-fict-pai-${index.toString().padLeft(2, '0')}';
    final status = statuses[i];
    final start = baseStart.add(Duration(days: i));
    final end = start.add(const Duration(days: 3));

    final isFirst = index == 1;
    final isLast = index == statuses.length;

    final title = isFirst
        ? _kParentWithChildrenTitle
        : isLast
        ? _kLastTaskTitle
        : 'Atividade Operacional Fictícia ${index.toString().padLeft(2, '0')} — '
              'Inspeção Detalhada de Equipamentos Eletromecânicos na Linha Tronco Leste';

    tasks.add(
      Task(
        id: id,
        status: status,
        statusNome: statusNames[status] ?? status,
        regional: 'Regional Fictícia Centro-Oeste',
        divisao: 'Divisão de Manutenção Eletromecânica',
        segmento: 'Subestações e Linhas',
        locais: <String>[
          'Subestação Fictícia Alpha ${index.toString().padLeft(2, '0')}',
          'Pátio de Manobras Setor Norte',
        ],
        equipes: <String>['Equipe Alfa Operacional'],
        equipeExecutores: isFirst
            ? <EquipeExecutorInfo>[
                EquipeExecutorInfo(
                  executorNome: _kExecutorPeriodName,
                  papel: 'ENCARREGADO',
                ),
                EquipeExecutorInfo(
                  executorNome: 'Mariana Cristina Almeida',
                  papel: 'EXECUTOR',
                ),
                EquipeExecutorInfo(
                  executorNome: 'Roberto Henrique Costa',
                  papel: 'FISCAL',
                ),
              ]
            : null,
        tipo: index.isEven ? 'MANUTENÇÃO CORRETIVA' : 'MANUTENÇÃO PREVENTIVA',
        ordem: 'ORD-2026-${(1000 + index)}',
        tarefa: title,
        executores: <String>[
          _kExecutorPeriodName,
          'Mariana Cristina Almeida',
          'Roberto Henrique Costa',
        ],
        executor:
            '$_kExecutorPeriodName, Mariana Cristina Almeida, Roberto Henrique Costa',
        frotaIds: isFirst ? const <String>['frota-fict-01', 'frota-fict-02'] : const <String>[],
        frota: isFirst ? _kFrotaPeriodName : '',
        coordenador: 'Coordenador Fictício Responsável ${index.toString().padLeft(2, '0')}',
        si: isFirst ? 'SI-2026-9001' : '',
        precisaSi: index == 2,
        dataInicio: start,
        dataFim: end,
        prioridade: isFirst ? 'Alta' : 'Média',
        observacoes:
            'Observação fictícia de consulta geral sem alteração de dados operacionais.',
        executorPeriods: isFirst
            ? <ExecutorPeriod>[
                ExecutorPeriod(
                  executorId: 'exec-fict-01',
                  executorNome: _kExecutorPeriodName,
                  periods: <GanttSegment>[
                    GanttSegment(
                      dataInicio: start,
                      dataFim: start.add(const Duration(days: 1)),
                      label: 'EXECUCAO',
                      tipo: 'BEA',
                    ),
                  ],
                ),
              ]
            : const <ExecutorPeriod>[],
        frotaPeriods: isFirst
            ? <FrotaPeriod>[
                FrotaPeriod(
                  frotaId: 'frota-fict-01',
                  frotaNome: _kFrotaPeriodName,
                  periods: <GanttSegment>[
                    GanttSegment(
                      dataInicio: start,
                      dataFim: start.add(const Duration(days: 2)),
                      label: 'EXECUCAO',
                      tipo: 'BEA',
                    ),
                  ],
                ),
              ]
            : const <FrotaPeriod>[],
      ),
    );
  }

  // Subtarefas filhas longas vinculadas à tarefa pai #1 e à tarefa pai #6.
  tasks.addAll(<Task>[
    Task(
      id: 'task-fict-sub-01',
      parentId: _kParentWithChildrenId,
      status: 'ANDA',
      statusNome: 'Em Andamento',
      regional: 'Regional Fictícia Centro-Oeste',
      divisao: 'Divisão de Manutenção Eletromecânica',
      locais: const <String>['Subestação Fictícia Alpha 01'],
      tipo: 'MANUTENÇÃO PREVENTIVA',
      ordem: 'ORD-2026-1001-A',
      tarefa: _kFirstSubtaskTitle,
      executores: const <String>['Mariana Cristina Almeida'],
      executor: 'Mariana Cristina Almeida',
      coordenador: 'Coordenador Fictício Responsável 01',
      dataInicio: baseStart,
      dataFim: baseStart.add(const Duration(days: 1)),
    ),
    Task(
      id: 'task-fict-sub-02',
      parentId: _kParentWithChildrenId,
      status: 'PROG',
      statusNome: 'Programada',
      regional: 'Regional Fictícia Centro-Oeste',
      divisao: 'Divisão de Manutenção Eletromecânica',
      locais: const <String>['Subestação Fictícia Alpha 01'],
      tipo: 'MANUTENÇÃO PREVENTIVA',
      ordem: 'ORD-2026-1001-B',
      tarefa: _kSecondSubtaskTitle,
      executores: const <String>['Roberto Henrique Costa'],
      executor: 'Roberto Henrique Costa',
      coordenador: 'Coordenador Fictício Responsável 01',
      dataInicio: baseStart.add(const Duration(days: 1)),
      dataFim: baseStart.add(const Duration(days: 2)),
    ),
    Task(
      id: 'task-fict-sub-03',
      parentId: 'task-fict-pai-06',
      status: 'PROG',
      statusNome: 'Programada',
      regional: 'Regional Fictícia Centro-Oeste',
      divisao: 'Divisão de Manutenção Eletromecânica',
      locais: const <String>['Subestação Fictícia Alpha 06'],
      tipo: 'MANUTENÇÃO CORRETIVA',
      tarefa:
          'Subtarefa Fictícia 03 — Conferência de Isoladores e Apertação de Conexões do Barramento Auxiliar',
      executores: const <String>['Mariana Cristina Almeida'],
      executor: 'Mariana Cristina Almeida',
      coordenador: 'Coordenador Fictício Responsável 06',
      dataInicio: baseStart.add(const Duration(days: 5)),
      dataFim: baseStart.add(const Duration(days: 6)),
    ),
  ]);

  return tasks;
}

class _ReadOnlyTableHost extends StatefulWidget {
  final List<Task> initialTasks;
  final bool initialLoading;
  final double textScale;
  final ScrollController verticalController;
  final ScrollController horizontalController;
  final String? sortColumn;
  final String Function(Task)? getSortValue;
  final void Function(Task)? onSelectedRecorded;
  final bool openDetailDialogOnSelect;

  const _ReadOnlyTableHost({
    super.key,
    required this.initialTasks,
    this.initialLoading = false,
    required this.textScale,
    required this.verticalController,
    required this.horizontalController,
    this.sortColumn,
    this.getSortValue,
    this.onSelectedRecorded,
    this.openDetailDialogOnSelect = true,
  });

  @override
  State<_ReadOnlyTableHost> createState() => _ReadOnlyTableHostState();
}

class _ReadOnlyTableHostState extends State<_ReadOnlyTableHost> {
  late List<Task> _tasks;
  late bool _isLoading;
  String? _sortColumn;
  String Function(Task)? _getSortValue;

  @override
  void initState() {
    super.initState();
    _tasks = widget.initialTasks;
    _isLoading = widget.initialLoading;
    _sortColumn = widget.sortColumn;
    _getSortValue = widget.getSortValue;
  }

  void updateState({
    List<Task>? tasks,
    bool? isLoading,
    String? sortColumn,
    String Function(Task)? getSortValue,
    bool clearSort = false,
  }) {
    setState(() {
      if (tasks != null) _tasks = tasks;
      if (isLoading != null) _isLoading = isLoading;
      if (clearSort) {
        _sortColumn = null;
        _getSortValue = null;
      } else {
        if (sortColumn != null) _sortColumn = sortColumn;
        if (getSortValue != null) _getSortValue = getSortValue;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: TaskFlowTheme.light(),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(widget.textScale),
          ),
          child: child!,
        );
      },
      home: Builder(
        builder: (scaffoldContext) {
          return Scaffold(
            body: TaskTable(
              tasks: _tasks,
              scrollController: widget.verticalController,
              horizontalController: widget.horizontalController,
              isLoading: _isLoading,
              sortColumn: _sortColumn,
              getSortValue: _getSortValue,
              warningsByTaskId: const {},
              // Usuário de consulta geral: sem callbacks de edição/escrita.
              onEdit: null,
              onDelete: null,
              onDuplicate: null,
              onCreateSubtask: null,
              onTaskSelected: (task) {
                widget.onSelectedRecorded?.call(task);
                if (widget.openDetailDialogOnSelect) {
                  showDialog<void>(
                    context: scaffoldContext,
                    builder: (_) => TaskViewDialog(
                      task: task,
                      onEdit: null,
                    ),
                  );
                }
              },
            ),
          );
        },
      ),
    );
  }
}

void _configureViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> _pumpInitialTable(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
  // Avança o timer interno de 2s de vazio para não deixar timers pendentes.
  await tester.pump(const Duration(seconds: 2));
  await tester.pump();
}

Future<void> _unmountCleanly(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  expect(tester.takeException(), isNull);
}

Rect _headerCellRect(WidgetTester tester, String headerTitle) {
  final headerText = find.text(headerTitle);
  expect(headerText, findsOneWidget);
  final headerBox = find.ancestor(
    of: headerText,
    matching: find.byType(SizedBox),
  );
  return tester.getRect(headerBox.first);
}

ScrollController _findHeaderHorizontalController(
  WidgetTester tester,
  ScrollController bodyHorizontalController,
) {
  final scrollViews = tester
      .widgetList<SingleChildScrollView>(
        find.descendant(
          of: find.byType(TaskTable),
          matching: find.byType(SingleChildScrollView),
        ),
      )
      .where((sv) => sv.scrollDirection == Axis.horizontal)
      .toList();

  expect(scrollViews.length, greaterThanOrEqualTo(2));
  final headerScrollView = scrollViews.firstWhere(
    (sv) => sv.controller != null && sv.controller != bodyHorizontalController,
  );
  return headerScrollView.controller!;
}

double _resolvedColumnWidth(
  WidgetTester tester,
  TaskTableColumn col, {
  required bool isMobile,
}) {
  if (col == TaskTableColumn.tarefa) {
    final tableContext = tester.element(find.byType(TaskTable));
    return TaskTableHierarchyTitle.resolveColumnWidth(
      tableContext,
      isMobile: isMobile,
    );
  }
  return col.width(isMobile);
}

double _columnStartOffset(
  WidgetTester tester,
  TaskTableColumn target,
  bool isMobile,
) {
  double offset = 0;
  for (final col in TaskTableColumn.values) {
    if (col == target) break;
    offset += _resolvedColumnWidth(tester, col, isMobile: isMobile);
  }
  return offset;
}

Future<void> _scrollColumnIntoView(
  WidgetTester tester,
  ScrollController horizontalController,
  TaskTableColumn column, {
  required bool isMobile,
  required double viewportWidth,
}) async {
  final maxExtent = horizontalController.position.maxScrollExtent;
  if (maxExtent <= 0) return;
  final start = _columnStartOffset(tester, column, isMobile);
  final width = _resolvedColumnWidth(tester, column, isMobile: isMobile);
  final center = start + (width / 2);
  final targetOffset = (center - (viewportWidth / 2)).clamp(0.0, maxExtent);
  horizontalController.jumpTo(targetOffset);
  await tester.pump();
}

Finder _hierarchyTitleCell(String fullTitle) {
  return find.byWidgetPredicate(
    (widget) => widget is TaskTableHierarchyTitle && widget.title == fullTitle,
  );
}

Finder _hierarchyTitleText(String titleText) {
  return find.descendant(
    of: find.byType(TaskTableHierarchyTitle),
    matching: find.text(titleText),
  );
}

Finder _hierarchyTitlePrimaryText(String fullTitle) {
  return find
      .descendant(
        of: _hierarchyTitleCell(fullTitle),
        matching: find.byType(Text),
      )
      .first;
}

void _expectRowTextInsideCellBounds(WidgetTester tester, String fullTitle) {
  final hierarchyTitleFinder = _hierarchyTitleCell(fullTitle);
  expect(hierarchyTitleFinder, findsOneWidget);
  final textFinder = _hierarchyTitlePrimaryText(fullTitle);
  expect(textFinder, findsOneWidget);

  final cellRect = tester.getRect(hierarchyTitleFinder);
  final textRect = tester.getRect(textFinder);
  final textWidget = tester.widget<Text>(textFinder);

  expect(cellRect.height, closeTo(TaskTableRowSurface.rowHeight, 0.5));
  expect(textRect.top, greaterThanOrEqualTo(cellRect.top - 0.5));
  expect(textRect.bottom, lessThanOrEqualTo(cellRect.bottom + 0.5));
  expect(textWidget.semanticsLabel ?? textWidget.data, fullTitle);
}

Future<void> _expectHeaderAndRowAlignment(
  WidgetTester tester, {
  required bool isMobile,
  required ScrollController horizontalController,
}) async {
  final headerController = _findHeaderHorizontalController(
    tester,
    horizontalController,
  );
  expect(headerController.offset, closeTo(horizontalController.offset, 0.5));

  // Faixa superior preserva altura exata de alinhamento com o Gantt (25px).
  final headerBarRect = tester.getRect(find.byType(TaskTableHeaderBar));
  expect(headerBarRect.height, closeTo(25.0, 0.5));

  // A linha principal tem altura fixa de 50px (ou 51px se houver divisória de grupo).
  final firstRowFinder = find.byType(TaskTableRowSurface).first;
  final firstRowWidget = tester.widget<TaskTableRowSurface>(firstRowFinder);
  final expectedRowHeight =
      TaskTableRowSurface.rowHeight +
      (firstRowWidget.showGroupDivider
          ? TaskTableRowSurface.groupDividerHeight
          : 0.0);
  expect(
    tester.getRect(firstRowFinder).height,
    closeTo(expectedRowHeight, 0.5),
  );

  // Coerência horizontal exata entre cabeçalho TAREFA e célula TAREFA da primeira linha.
  final expectedTarefaWidth = _resolvedColumnWidth(
    tester,
    TaskTableColumn.tarefa,
    isMobile: isMobile,
  );
  final tarefaHeaderRect = _headerCellRect(tester, 'TAREFA');
  final firstTitleCell = find.descendant(
    of: firstRowFinder,
    matching: find.byType(TaskTableHierarchyTitle),
  );
  expect(firstTitleCell, findsOneWidget);
  final firstTitleRect = tester.getRect(firstTitleCell);
  expect(firstTitleRect.left, closeTo(tarefaHeaderRect.left, 0.5));
  expect(firstTitleRect.width, closeTo(expectedTarefaWidth, 0.5));
  expect(tarefaHeaderRect.width, closeTo(expectedTarefaWidth, 0.5));

  // Coerência horizontal entre cabeçalho FROTA e indicador de frota da primeira linha.
  final frotaHeaderRect = _headerCellRect(tester, 'FROTA');
  final firstFrotaIcon = find.descendant(
    of: firstRowFinder,
    matching: find.byIcon(Icons.local_shipping),
  );
  expect(firstFrotaIcon, findsOneWidget);
  final firstFrotaCell = find.ancestor(
    of: firstFrotaIcon,
    matching: find.byType(TaskTableResourceCounterCell),
  );
  final firstFrotaRect = tester.getRect(firstFrotaCell.first);
  expect(firstFrotaRect.left, closeTo(frotaHeaderRect.left, 0.5));
  expect(
    firstFrotaRect.width,
    closeTo(TaskTableColumn.frota.width(isMobile), 0.5),
  );
}

const String _kFictitiousSupabaseUrl = 'http://127.0.0.1:54321';
const String _kFictitiousSupabaseAnonKey =
    'fictitious-offline-test-anon-key-not-a-real-secret';

bool _supabaseInitializedForTests = false;

bool _isSupabaseInstanceReady() {
  try {
    final _ = Supabase.instance.client;
    return true;
  } catch (_) {
    return false;
  }
}

http.Client _createBlockedSupabaseHttpClient() {
  return MockClient((request) async {
    final path = request.url.path;
    final method = request.method.toUpperCase();
    final acceptHeader = request.headers.entries
        .firstWhere(
          (entry) => entry.key.toLowerCase() == 'accept',
          orElse: () => const MapEntry<String, String>('', ''),
        )
        .value
        .toLowerCase();

    const jsonHeaders = <String, String>{
      'content-type': 'application/json; charset=utf-8',
    };

    if (method == 'HEAD') {
      return http.Response(
        '',
        200,
        headers: const <String, String>{
          'content-type': 'application/json; charset=utf-8',
          'content-range': '*/0',
        },
      );
    }

    if (path.contains('/rest/v1/')) {
      if (acceptHeader.contains('application/vnd.pgrst.object+json')) {
        return http.Response(
          '{"code":"PGRST116","details":"The result contains 0 rows","hint":null,"message":"JSON object requested, multiple (or no) rows returned"}',
          406,
          headers: jsonHeaders,
        );
      }

      return http.Response(
        '[]',
        200,
        headers: const <String, String>{
          'content-type': 'application/json; charset=utf-8',
          'content-range': '*/0',
        },
      );
    }

    if (path.contains('/storage/v1/')) {
      return http.Response('[]', 200, headers: jsonHeaders);
    }

    return http.Response('{}', 200, headers: jsonHeaders);
  });
}

Future<void> _ensureFictitiousSupabaseInitialized() async {
  if (_supabaseInitializedForTests || _isSupabaseInstanceReady()) {
    _supabaseInitializedForTests = true;
    return;
  }

  SharedPreferences.setMockInitialValues(<String, Object>{});
  await Supabase.initialize(
    url: _kFictitiousSupabaseUrl,
    anonKey: _kFictitiousSupabaseAnonKey,
    httpClient: _createBlockedSupabaseHttpClient(),
    authOptions: const FlutterAuthClientOptions(
      autoRefreshToken: false,
    ),
    debug: false,
  );
  _supabaseInitializedForTests = true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _ensureFictitiousSupabaseInitialized();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await TaskTableColumnService.instance.saveColumns(
      TaskTableColumn.values.toSet(),
      presetId: 'all',
    );
  });

  group('TaskTable real — consulta geral no tema Claro', () {
    testWidgets(
      '320x640 @ 200%: fallback celular coerente, hierarquia, rolagem até o final, detalhe somente leitura e modais',
      (tester) async {
        const viewport = Size(320, 640);
        _configureViewport(tester, viewport);

        final verticalController = ScrollController();
        final horizontalController = ScrollController();
        addTearDown(verticalController.dispose);
        addTearDown(horizontalController.dispose);

        final selectedTasks = <Task>[];
        final tasks = _buildFictitiousTasks();

        await tester.pumpWidget(
          _ReadOnlyTableHost(
            initialTasks: tasks,
            textScale: 2.0,
            verticalController: verticalController,
            horizontalController: horizontalController,
            onSelectedRecorded: selectedTasks.add,
          ),
        );
        await _pumpInitialTable(tester);

        expect(tester.takeException(), isNull);
        final tableContext = tester.element(find.byType(TaskTable));
        expect(TaskTableFrotaDialog.isClaroTheme(tableContext), isTrue);

        // Cabeçalho e indicadores coerentes com a linha em 320x640/200%.
        await _expectHeaderAndRowAlignment(
          tester,
          isMobile: true,
          horizontalController: horizontalController,
        );
        _expectRowTextInsideCellBounds(tester, _kParentWithChildrenTitle);

        // Expansão de hierarquia (subtarefas longas + período executor + período frota).
        horizontalController.jumpTo(0);
        await tester.pump();

        final firstRow = find.byType(TaskTableRowSurface).first;
        final expandButton = find.descendant(
          of: firstRow,
          matching: find.byIcon(Icons.expand_more),
        );
        expect(expandButton, findsOneWidget);
        await tester.tap(expandButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);

        // Subtarefas, executor e frota renderizam sem overflow nem corte vertical.
        expect(_hierarchyTitleCell(_kFirstSubtaskTitle), findsOneWidget);
        expect(_hierarchyTitleCell(_kSecondSubtaskTitle), findsOneWidget);
        expect(_hierarchyTitleCell(_kExecutorPeriodName), findsOneWidget);
        expect(_hierarchyTitleCell(_kFrotaPeriodName), findsOneWidget);
        _expectRowTextInsideCellBounds(tester, _kFirstSubtaskTitle);
        _expectRowTextInsideCellBounds(tester, _kExecutorPeriodName);
        _expectRowTextInsideCellBounds(tester, _kFrotaPeriodName);

        // Recolher hierarquia remove linhas filhas.
        final collapseButton = find.descendant(
          of: find.byType(TaskTableRowSurface).first,
          matching: find.byIcon(Icons.expand_less),
        );
        expect(collapseButton, findsOneWidget);
        await tester.tap(collapseButton);
        await tester.pump();
        expect(_hierarchyTitleCell(_kFirstSubtaskTitle), findsNothing);
        expect(_hierarchyTitleCell(_kExecutorPeriodName), findsNothing);
        expect(_hierarchyTitleCell(_kFrotaPeriodName), findsNothing);
        expect(tester.takeException(), isNull);

        // Menu AÇÕES: usuário sem edição não dispara escrita nem altera permissões.
        final actionsButton = find.descendant(
          of: find.byType(TaskTableRowSurface).first,
          matching: find.byIcon(Icons.more_vert),
        );
        expect(actionsButton, findsOneWidget);
        await tester.tap(actionsButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        expect(find.text('Visualizar'), findsOneWidget);
        expect(find.text('Editar'), findsOneWidget);
        expect(find.text('Excluir'), findsOneWidget);

        // Selecionar Editar sem callback de escrita é no-op seguro (não abre formulário).
        await tester.tap(find.text('Editar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(TaskViewDialog), findsNothing);
        expect(selectedTasks, isEmpty);
        expect(tester.takeException(), isNull);

        // Selecionar Excluir também é no-op seguro e não remove linhas.
        await tester.tap(actionsButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Excluir'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(_hierarchyTitleCell(_kParentWithChildrenTitle), findsOneWidget);
        expect(selectedTasks, isEmpty);
        expect(tester.takeException(), isNull);

        // Selecionar a linha trazendo TAREFA à área visível abre TaskViewDialog somente leitura.
        await _scrollColumnIntoView(
          tester,
          horizontalController,
          TaskTableColumn.tarefa,
          isMobile: true,
          viewportWidth: viewport.width,
        );
        await tester.tap(_hierarchyTitleCell(_kParentWithChildrenTitle));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        expect(selectedTasks.length, 1);
        expect(selectedTasks.first.id, _kParentWithChildrenId);
        expect(find.byType(TaskViewDialog), findsOneWidget);
        expect(find.text('Editar Tarefa'), findsNothing);

        // Fechar detalhe retorna normalmente para a tabela.
        final closeDetailButton = find.descendant(
          of: find.byType(TaskViewDialog),
          matching: find.text('Fechar'),
        );
        expect(closeDetailButton, findsOneWidget);
        await tester.tap(closeDetailButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(TaskViewDialog), findsNothing);
        expect(find.byType(TaskTable), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Indicador de FROTA abre TaskTableFrotaDialog no tema Claro e fecha normalmente.
        await _scrollColumnIntoView(
          tester,
          horizontalController,
          TaskTableColumn.frota,
          isMobile: true,
          viewportWidth: viewport.width,
        );
        final frotaIcon = find.descendant(
          of: find.byType(TaskTableRowSurface).first,
          matching: find.byIcon(Icons.local_shipping),
        );
        await tester.tap(frotaIcon);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byKey(TaskTableFrotaDialog.dialogKey), findsOneWidget);
        expect(find.byKey(TaskTableFrotaDialog.vehicleTextKey), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(TaskTableFrotaDialog.closeActionButtonKey));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byKey(TaskTableFrotaDialog.dialogKey), findsNothing);

        // Rolagem complementar horizontal alcança o final das colunas (APOIOS) com sincronização.
        final maxHorizontal = horizontalController.position.maxScrollExtent;
        expect(maxHorizontal, greaterThan(0));
        horizontalController.jumpTo(maxHorizontal);
        await tester.pump();

        final headerController = _findHeaderHorizontalController(
          tester,
          horizontalController,
        );
        expect(headerController.offset, closeTo(maxHorizontal, 0.5));
        final apoiosHeaderRect = _headerCellRect(tester, 'APOIOS');
        expect(apoiosHeaderRect.left, greaterThanOrEqualTo(0));
        expect(apoiosHeaderRect.right, lessThanOrEqualTo(viewport.width + 1.0));

        // Rolagem vertical alcança o final real da tabela.
        await _scrollColumnIntoView(
          tester,
          horizontalController,
          TaskTableColumn.tarefa,
          isMobile: true,
          viewportWidth: viewport.width,
        );
        final maxVertical = verticalController.position.maxScrollExtent;
        expect(maxVertical, greaterThan(0));
        verticalController.jumpTo(maxVertical);
        await tester.pump();

        expect(_hierarchyTitleCell(_kLastTaskTitle), findsOneWidget);
        final lastRowRect = tester.getRect(_hierarchyTitleCell(_kLastTaskTitle));
        expect(lastRowRect.bottom, lessThanOrEqualTo(viewport.height + 1.0));
        expect(lastRowRect.left, greaterThanOrEqualTo(0));
        expect(lastRowRect.right, lessThanOrEqualTo(viewport.width + 1.0));

        // Botão Colunas da faixa superior abre o seletor e cancela sem exceção.
        await tester.tap(find.byKey(TaskTableHeaderBar.columnsButtonKey));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(TaskTableColumnPickerDialog), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Cancelar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(TaskTableColumnPickerDialog), findsNothing);

        await _unmountCleanly(tester);
      },
    );

    testWidgets(
      '390x844 @ 160%: coerência de cabeçalho/indicadores, ordenação com divisórias de grupo, hierarquia e alcance do fim',
      (tester) async {
        const viewport = Size(390, 844);
        _configureViewport(tester, viewport);

        final verticalController = ScrollController();
        final horizontalController = ScrollController();
        addTearDown(verticalController.dispose);
        addTearDown(horizontalController.dispose);

        final selectedTasks = <Task>[];
        final tasks = _buildFictitiousTasks();

        await tester.pumpWidget(
          _ReadOnlyTableHost(
            initialTasks: tasks,
            textScale: 1.6,
            verticalController: verticalController,
            horizontalController: horizontalController,
            sortColumn: 'STATUS',
            getSortValue: (task) => task.status,
            onSelectedRecorded: selectedTasks.add,
          ),
        );
        await _pumpInitialTable(tester);

        expect(tester.takeException(), isNull);
        await _expectHeaderAndRowAlignment(
          tester,
          isMobile: true,
          horizontalController: horizontalController,
        );
        _expectRowTextInsideCellBounds(tester, _kParentWithChildrenTitle);

        // Verifica divisória de agrupamento quando ordenação está ativa (ANDA -> PROG no índice 5).
        final visibleRows = tester
            .widgetList<TaskTableRowSurface>(find.byType(TaskTableRowSurface))
            .toList();
        expect(visibleRows.length, greaterThanOrEqualTo(6));
        expect(visibleRows[0].showGroupDivider, isFalse);
        expect(visibleRows[1].showGroupDivider, isFalse);
        expect(visibleRows[5].showGroupDivider, isTrue);

        // Expande tarefa pai e valida que linhas filhas não geram divisória de grupo nem overflow.
        final expandButton = find.descendant(
          of: find.byType(TaskTableRowSurface).first,
          matching: find.byIcon(Icons.expand_more),
        );
        await tester.tap(expandButton);
        await tester.pump();
        expect(_hierarchyTitleCell(_kFirstSubtaskTitle), findsOneWidget);
        expect(_hierarchyTitleCell(_kExecutorPeriodName), findsOneWidget);
        expect(_hierarchyTitleCell(_kFrotaPeriodName), findsOneWidget);
        _expectRowTextInsideCellBounds(tester, _kFirstSubtaskTitle);

        final expandedRows = tester
            .widgetList<TaskTableRowSurface>(find.byType(TaskTableRowSurface))
            .toList();
        expect(expandedRows[1].kind, TaskTableRowKind.subtask);
        expect(expandedRows[1].showGroupDivider, isFalse);

        // Recolhe para validar navegação de seleção via menu Visualizar (somente leitura).
        await tester.tap(
          find.descendant(
            of: find.byType(TaskTableRowSurface).first,
            matching: find.byIcon(Icons.expand_less),
          ),
        );
        await tester.pump();

        await tester.tap(
          find.descendant(
            of: find.byType(TaskTableRowSurface).first,
            matching: find.byIcon(Icons.more_vert),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Visualizar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(selectedTasks.length, 1);
        expect(find.byType(TaskViewDialog), findsOneWidget);
        expect(find.text('Editar Tarefa'), findsNothing);
        expect(tester.takeException(), isNull);

        await tester.tap(
          find.descendant(
            of: find.byType(TaskViewDialog),
            matching: find.text('Fechar'),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(TaskViewDialog), findsNothing);

        // Alcança final horizontal (APOIOS) e final vertical (última tarefa).
        final maxHorizontal = horizontalController.position.maxScrollExtent;
        expect(maxHorizontal, greaterThan(0));
        horizontalController.jumpTo(maxHorizontal);
        await tester.pump();
        final headerController = _findHeaderHorizontalController(
          tester,
          horizontalController,
        );
        expect(headerController.offset, closeTo(maxHorizontal, 0.5));
        final apoiosRect = _headerCellRect(tester, 'APOIOS');
        expect(apoiosRect.right, lessThanOrEqualTo(viewport.width + 1.0));

        horizontalController.jumpTo(0);
        await tester.pump();
        verticalController.jumpTo(verticalController.position.maxScrollExtent);
        await tester.pump();
        expect(_hierarchyTitleCell(_kLastTaskTitle), findsOneWidget);
        expect(
          tester.getRect(_hierarchyTitleCell(_kLastTaskTitle)).bottom,
          lessThanOrEqualTo(viewport.height + 1.0),
        );

        await _unmountCleanly(tester);
      },
    );

    testWidgets(
      '768x900 @ 160%: preserva densidade de grade desktop, rolagem complementar, ordenação e detalhe somente leitura',
      (tester) async {
        const viewport = Size(768, 900);
        _configureViewport(tester, viewport);

        final verticalController = ScrollController();
        final horizontalController = ScrollController();
        addTearDown(verticalController.dispose);
        addTearDown(horizontalController.dispose);

        final selectedTasks = <Task>[];
        final tasks = _buildFictitiousTasks();

        await tester.pumpWidget(
          _ReadOnlyTableHost(
            initialTasks: tasks,
            textScale: 1.6,
            verticalController: verticalController,
            horizontalController: horizontalController,
            sortColumn: 'STATUS',
            getSortValue: (task) => task.status,
            onSelectedRecorded: selectedTasks.add,
          ),
        );
        await _pumpInitialTable(tester);

        expect(tester.takeException(), isNull);
        await _expectHeaderAndRowAlignment(
          tester,
          isMobile: false,
          horizontalController: horizontalController,
        );
        _expectRowTextInsideCellBounds(tester, _kParentWithChildrenTitle);

        // Expande hierarquia e confirma encaixe vertical em 160% para subtarefa/executor/frota.
        await tester.tap(
          find.descendant(
            of: find.byType(TaskTableRowSurface).first,
            matching: find.byIcon(Icons.expand_more),
          ),
        );
        await tester.pump();
        expect(_hierarchyTitleText(_kFirstSubtaskTitle), findsOneWidget);
        _expectRowTextInsideCellBounds(tester, _kFirstSubtaskTitle);
        _expectRowTextInsideCellBounds(tester, _kExecutorPeriodName);
        _expectRowTextInsideCellBounds(tester, _kFrotaPeriodName);
        expect(tester.takeException(), isNull);

        // Rolagem horizontal sincronizada até APOIOS.
        final maxHorizontal = horizontalController.position.maxScrollExtent;
        expect(maxHorizontal, greaterThan(0));
        horizontalController.jumpTo(maxHorizontal);
        await tester.pump();
        final headerController = _findHeaderHorizontalController(
          tester,
          horizontalController,
        );
        expect(headerController.offset, closeTo(maxHorizontal, 0.5));
        expect(
          _headerCellRect(tester, 'APOIOS').right,
          lessThanOrEqualTo(viewport.width + 1.0),
        );

        // Rolagem vertical até última atividade.
        horizontalController.jumpTo(0);
        await tester.pump();
        verticalController.jumpTo(verticalController.position.maxScrollExtent);
        await tester.pump();
        expect(find.text(_kLastTaskTitle), findsOneWidget);

        // Seleção direta da última tarefa abre TaskViewDialog somente leitura.
        await tester.tap(find.text(_kLastTaskTitle));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(selectedTasks.length, 1);
        expect(selectedTasks.first.id, _kLastTaskId);
        expect(find.byType(TaskViewDialog), findsOneWidget);
        expect(find.text('Editar Tarefa'), findsNothing);
        expect(tester.takeException(), isNull);

        await tester.tap(
          find.descendant(
            of: find.byType(TaskViewDialog),
            matching: find.text('Fechar'),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(TaskViewDialog), findsNothing);

        await _unmountCleanly(tester);
      },
    );

    testWidgets(
      '1440x900 @ 100%: preserva densidade e familiaridade desktop completas sem overflow horizontal',
      (tester) async {
        const viewport = Size(1440, 900);
        _configureViewport(tester, viewport);

        final verticalController = ScrollController();
        final horizontalController = ScrollController();
        addTearDown(verticalController.dispose);
        addTearDown(horizontalController.dispose);

        final hostKey = GlobalKey<_ReadOnlyTableHostState>();
        final selectedTasks = <Task>[];
        final tasks = _buildFictitiousTasks();

        await tester.pumpWidget(
          _ReadOnlyTableHost(
            key: hostKey,
            initialTasks: tasks,
            textScale: 1.0,
            verticalController: verticalController,
            horizontalController: horizontalController,
            sortColumn: 'STATUS',
            getSortValue: (task) => task.status,
            onSelectedRecorded: selectedTasks.add,
          ),
        );
        await _pumpInitialTable(tester);

        expect(tester.takeException(), isNull);

        // Em 1440x900/100% todas as 16 colunas cabem sem rolagem horizontal forçada.
        expect(horizontalController.position.maxScrollExtent, closeTo(0.0, 0.5));
        await _expectHeaderAndRowAlignment(
          tester,
          isMobile: false,
          horizontalController: horizontalController,
        );
        expect(
          _headerCellRect(tester, 'APOIOS').right,
          lessThanOrEqualTo(viewport.width),
        );

        // Em 100% o espaçamento padrão da célula TAREFA é preservado (padding vertical 4px).
        final firstTitleContainer = tester.widget<Container>(
          find
              .descendant(
                of: find.byType(TaskTableHierarchyTitle).first,
                matching: find.byType(Container),
              )
              .first,
        );
        expect(
          firstTitleContainer.padding,
          const EdgeInsets.only(left: 6, right: 6, top: 4, bottom: 4),
        );

        // Ordenação por PERÍODO não deve exibir divisória de agrupamento.
        hostKey.currentState!.updateState(
          sortColumn: 'PERÍODO',
          getSortValue: (task) => task.status,
        );
        await tester.pump();
        final periodoRows = tester
            .widgetList<TaskTableRowSurface>(find.byType(TaskTableRowSurface))
            .toList();
        expect(periodoRows.every((r) => !r.showGroupDivider), isTrue);

        // Expansão de hierarquia, alcance da última linha e abertura de detalhe somente leitura.
        await tester.tap(
          find.descendant(
            of: find.byType(TaskTableRowSurface).first,
            matching: find.byIcon(Icons.expand_more),
          ),
        );
        await tester.pump();
        expect(_hierarchyTitleText(_kFirstSubtaskTitle), findsOneWidget);
        expect(_hierarchyTitleText(_kExecutorPeriodName), findsOneWidget);
        expect(_hierarchyTitleText(_kFrotaPeriodName), findsOneWidget);

        expect(verticalController.position.maxScrollExtent, greaterThan(0));
        verticalController.jumpTo(verticalController.position.maxScrollExtent);
        await tester.pump();
        expect(_hierarchyTitleText(_kLastTaskTitle), findsOneWidget);

        await tester.tap(_hierarchyTitleText(_kLastTaskTitle));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(selectedTasks.length, 1);
        expect(selectedTasks.first.id, _kLastTaskId);
        expect(find.byType(TaskViewDialog), findsOneWidget);
        expect(find.text('Editar Tarefa'), findsNothing);
        expect(tester.takeException(), isNull);

        await tester.tap(
          find.descendant(
            of: find.byType(TaskViewDialog),
            matching: find.text('Fechar'),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(TaskViewDialog), findsNothing);

        await _unmountCleanly(tester);
      },
    );

    testWidgets(
      'Estados de carregamento, vazio e retorno no próprio widget em 320x640 @ 200%',
      (tester) async {
        _configureViewport(tester, const Size(320, 640));

        final verticalController = ScrollController();
        final horizontalController = ScrollController();
        addTearDown(verticalController.dispose);
        addTearDown(horizontalController.dispose);

        final hostKey = GlobalKey<_ReadOnlyTableHostState>();
        final tasks = _buildFictitiousTasks();

        // 1) Carregamento inicial (tasks vazio + isLoading: true)
        await tester.pumpWidget(
          _ReadOnlyTableHost(
            key: hostKey,
            initialTasks: const <Task>[],
            initialLoading: true,
            textScale: 2.0,
            verticalController: verticalController,
            horizontalController: horizontalController,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.byType(TFLoading), findsOneWidget);
        expect(find.text('Carregando tarefas...'), findsOneWidget);
        expect(find.byType(TFEmptyState), findsNothing);
        expect(tester.takeException(), isNull);

        // 2) Transição carregamento -> vazio (isLoading: false + tasks vazio)
        hostKey.currentState!.updateState(isLoading: false);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.byType(TFEmptyState), findsOneWidget);
        expect(find.text('Nenhuma tarefa encontrada'), findsOneWidget);
        expect(
          find.text('Nenhuma tarefa corresponde aos filtros aplicados.'),
          findsOneWidget,
        );
        expect(find.byType(TFLoading), findsNothing);
        expect(tester.takeException(), isNull);

        // 3) Retorno com tarefas preenchidas restaura tabela completa
        hostKey.currentState!.updateState(tasks: tasks, isLoading: false);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byType(TFEmptyState), findsNothing);
        expect(find.byType(TFLoading), findsNothing);
        expect(find.byType(TaskTableHeaderBar), findsOneWidget);
        expect(_hierarchyTitleCell(_kParentWithChildrenTitle), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 4) Montagem direta vazia (isLoading: false) respeita atraso interno de 2s e retorna
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();

        final directHostKey = GlobalKey<_ReadOnlyTableHostState>();
        await tester.pumpWidget(
          _ReadOnlyTableHost(
            key: directHostKey,
            initialTasks: const <Task>[],
            initialLoading: false,
            textScale: 2.0,
            verticalController: verticalController,
            horizontalController: horizontalController,
          ),
        );
        await tester.pump();
        expect(find.byType(TFLoading), findsOneWidget);
        expect(find.byType(TFEmptyState), findsNothing);

        await tester.pump(const Duration(seconds: 2));
        await tester.pump();
        expect(find.byType(TFEmptyState), findsOneWidget);
        expect(find.text('Nenhuma tarefa encontrada'), findsOneWidget);
        expect(tester.takeException(), isNull);

        directHostKey.currentState!.updateState(tasks: tasks);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byType(TaskTableHeaderBar), findsOneWidget);
        expect(_hierarchyTitleCell(_kParentWithChildrenTitle), findsOneWidget);

        await _unmountCleanly(tester);
      },
    );
  });

  group('Coluna TAREFA — legibilidade com prefixo comum no tema Claro', () {
    const commonPrefixTitle1 =
        'Manutenção Preventiva Completa de Subestação Seccionadora Norte — Transformador T1';
    const commonPrefixTitle2 =
        'Manutenção Preventiva Completa de Subestação Seccionadora Norte — Disjuntor 52-04';
    const commonPrefixTitle3 =
        'Manutenção Preventiva Completa de Subestação Seccionadora Norte — Barramento 138kV';
    const shortTitle = 'Inspeção SE Norte';
    const longSubtaskTitle =
        'Subtarefa Operacional SE Norte — Verificação de Relés Diferenciais no Painel 01';
    const shortSubtaskTitle = 'Teste de Relé 02';

    List<Task> buildCommonPrefixTasks() {
      final baseStart = DateTime(2026, 7, 1);
      Task makeTask({
        required String id,
        String? parentId,
        required String status,
        required String statusNome,
        required String title,
        required int dayOffset,
        bool includePeriods = false,
      }) {
        final start = baseStart.add(Duration(days: dayOffset));
        final end = start.add(const Duration(days: 2));
        return Task(
          id: id,
          parentId: parentId,
          status: status,
          statusNome: statusNome,
          regional: 'Regional Fictícia Centro-Oeste',
          divisao: 'Divisão de Manutenção Eletromecânica',
          segmento: 'Subestações e Linhas',
          locais: const <String>['Subestação Seccionadora Norte'],
          equipes: const <String>['Equipe Alfa Operacional'],
          tipo: 'MANUTENÇÃO PREVENTIVA',
          ordem: 'ORD-2026-${2000 + dayOffset}',
          tarefa: title,
          executores: const <String>[_kExecutorPeriodName],
          executor: _kExecutorPeriodName,
          frotaIds: includePeriods ? const <String>['frota-fict-01'] : const <String>[],
          frota: includePeriods ? _kFrotaPeriodName : '',
          coordenador: 'Coordenador Fictício Responsável',
          dataInicio: start,
          dataFim: end,
          prioridade: 'Alta',
          executorPeriods: includePeriods
              ? <ExecutorPeriod>[
                  ExecutorPeriod(
                    executorId: 'exec-fict-01',
                    executorNome: _kExecutorPeriodName,
                    periods: <GanttSegment>[
                      GanttSegment(
                        dataInicio: start,
                        dataFim: start.add(const Duration(days: 1)),
                        label: 'EXECUCAO',
                        tipo: 'BEA',
                      ),
                    ],
                  ),
                ]
              : const <ExecutorPeriod>[],
          frotaPeriods: includePeriods
              ? <FrotaPeriod>[
                  FrotaPeriod(
                    frotaId: 'frota-fict-01',
                    frotaNome: _kFrotaPeriodName,
                    periods: <GanttSegment>[
                      GanttSegment(
                        dataInicio: start,
                        dataFim: end,
                        label: 'EXECUCAO',
                        tipo: 'BEA',
                      ),
                    ],
                  ),
                ]
              : const <FrotaPeriod>[],
        );
      }

      return <Task>[
        makeTask(
          id: 'task-prefix-01',
          status: 'ANDA',
          statusNome: 'Em Andamento',
          title: commonPrefixTitle1,
          dayOffset: 0,
          includePeriods: true,
        ),
        makeTask(
          id: 'task-prefix-02',
          status: 'PROG',
          statusNome: 'Programada',
          title: commonPrefixTitle2,
          dayOffset: 1,
        ),
        makeTask(
          id: 'task-prefix-03',
          status: 'CONC',
          statusNome: 'Concluída',
          title: commonPrefixTitle3,
          dayOffset: 2,
        ),
        makeTask(
          id: 'task-short-04',
          status: 'PROG',
          statusNome: 'Programada',
          title: shortTitle,
          dayOffset: 3,
        ),
        makeTask(
          id: 'task-prefix-sub-01',
          parentId: 'task-prefix-01',
          status: 'ANDA',
          statusNome: 'Em Andamento',
          title: longSubtaskTitle,
          dayOffset: 0,
        ),
        makeTask(
          id: 'task-prefix-sub-02',
          parentId: 'task-prefix-01',
          status: 'PROG',
          statusNome: 'Programada',
          title: shortSubtaskTitle,
          dayOffset: 1,
        ),
      ];
    }

    Future<void> focusFirstRowViaKeyboard(WidgetTester tester) async {
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      final firstRowFinder = find.byType(TaskTableRowSurface).first;
      bool focused = false;
      for (int i = 0; i < 40; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final focusedDecoration = find.descendant(
          of: firstRowFinder,
          matching: find.byWidgetPredicate(
            (w) => w is Container && w.foregroundDecoration != null,
          ),
        );
        if (focusedDecoration.evaluate().isNotEmpty) {
          focused = true;
          break;
        }
      }
      expect(
        focused,
        isTrue,
        reason: 'A primeira linha deve ser alcançável por navegação de teclado (Tab).',
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
    }

    Future<void> verifyCompactScenario(
      WidgetTester tester, {
      required Size viewport,
      required double textScale,
    }) async {
      final semanticsHandle = tester.ensureSemantics();
      try {
        _configureViewport(tester, viewport);

        final verticalController = ScrollController();
        final horizontalController = ScrollController();
        addTearDown(verticalController.dispose);
        addTearDown(horizontalController.dispose);

        final selectedTasks = <Task>[];

        await tester.pumpWidget(
          _ReadOnlyTableHost(
            initialTasks: buildCommonPrefixTasks(),
            textScale: textScale,
            verticalController: verticalController,
            horizontalController: horizontalController,
            onSelectedRecorded: selectedTasks.add,
          ),
        );
        await _pumpInitialTable(tester);
        expect(tester.takeException(), isNull);

        // 1) Largura ampliada sincronizada entre cabeçalho/célula e coluna inteira cabendo na tela.
        await _expectHeaderAndRowAlignment(
          tester,
          isMobile: true,
          horizontalController: horizontalController,
        );
        expect(
          _headerCellRect(tester, 'TAREFA').width,
          closeTo(TaskTableHierarchyTitle.compactScaledMobileWidth, 0.5),
        );

        await _scrollColumnIntoView(
          tester,
          horizontalController,
          TaskTableColumn.tarefa,
          isMobile: true,
          viewportWidth: viewport.width,
        );

        final headerRect = _headerCellRect(tester, 'TAREFA');
        expect(headerRect.left, greaterThanOrEqualTo(0));
        expect(headerRect.right, lessThanOrEqualTo(viewport.width + 1.0));

        // 2) Três títulos longos com prefixo comum são visualmente distinguíveis e sem corte vertical.
        final commonTitles = <String>[
          commonPrefixTitle1,
          commonPrefixTitle2,
          commonPrefixTitle3,
        ];
        final expectedSuffixTokens = <String>[
          'T1',
          '52-04',
          '138kV',
        ];
        final displayedTexts = <String>[];

        for (int i = 0; i < commonTitles.length; i++) {
          final fullTitle = commonTitles[i];
          _expectRowTextInsideCellBounds(tester, fullTitle);
          final textFinder = _hierarchyTitlePrimaryText(fullTitle);
          final textWidget = tester.widget<Text>(textFinder);
          final rendered = textWidget.data ?? '';

          expect(rendered, isNot(equals(fullTitle)));
          expect(rendered, startsWith('Manut'));
          expect(rendered, contains('…'));
          expect(rendered, contains(expectedSuffixTokens[i]));
          expect(textWidget.semanticsLabel, fullTitle);
          expect(tester.getSemantics(textFinder).label, contains(fullTitle));
          displayedTexts.add(rendered);
        }
        expect(displayedTexts.toSet().length, 3);

        // 3) Nome curto é preservado integralmente sem truncamento artificial.
        _expectRowTextInsideCellBounds(tester, shortTitle);
        final shortTextWidget = tester.widget<Text>(
          _hierarchyTitlePrimaryText(shortTitle),
        );
        expect(shortTextWidget.data, shortTitle);
        expect(shortTextWidget.data, isNot(contains('…')));
        expect(shortTextWidget.semanticsLabel, isNull);

        // 4) Acesso por toque longo exibe o nome integral sem abrir o diálogo de detalhes.
        expect(find.text(commonPrefixTitle2), findsNothing);
        await tester.longPress(_hierarchyTitleCell(commonPrefixTitle2));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text(commonPrefixTitle2), findsOneWidget);
        expect(find.byType(TaskViewDialog), findsNothing);
        expect(tester.takeException(), isNull);

        Tooltip.dismissAllToolTips();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pump();
        expect(find.text(commonPrefixTitle2), findsNothing);

        // 5) Clique/toque simples preserva abertura do detalhe somente leitura com nome integral.
        await tester.tap(_hierarchyTitleCell(commonPrefixTitle2));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(selectedTasks.length, 1);
        expect(selectedTasks.last.id, 'task-prefix-02');
        expect(find.byType(TaskViewDialog), findsOneWidget);
        expect(find.text('Editar Tarefa'), findsNothing);
        expect(
          find.descendant(
            of: find.byType(TaskViewDialog),
            matching: find.text(commonPrefixTitle2),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await tester.tap(
          find.descendant(
            of: find.byType(TaskViewDialog),
            matching: find.text('Fechar'),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(TaskViewDialog), findsNothing);

        // 6) Acesso por teclado: foco exibe nome integral, Escape dispensa e Enter abre detalhes.
        expect(find.text(commonPrefixTitle1), findsNothing);
        await focusFirstRowViaKeyboard(tester);
        expect(find.text(commonPrefixTitle1), findsOneWidget);
        expect(find.byType(TaskViewDialog), findsNothing);
        expect(tester.takeException(), isNull);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pump();
        expect(find.text(commonPrefixTitle1), findsNothing);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(selectedTasks.length, 2);
        expect(selectedTasks.last.id, 'task-prefix-01');
        expect(find.byType(TaskViewDialog), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(
          find.descendant(
            of: find.byType(TaskViewDialog),
            matching: find.text('Fechar'),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(TaskViewDialog), findsNothing);

        // 7) Hierarquia (subtarefa longa, subtarefa curta, executor e frota) mantém altura 50px e semântica integral.
        horizontalController.jumpTo(0);
        await tester.pump();
        await tester.tap(
          find.descendant(
            of: find.byType(TaskTableRowSurface).first,
            matching: find.byIcon(Icons.expand_more),
          ),
        );
        await tester.pump();
        await _scrollColumnIntoView(
          tester,
          horizontalController,
          TaskTableColumn.tarefa,
          isMobile: true,
          viewportWidth: viewport.width,
        );

        _expectRowTextInsideCellBounds(tester, longSubtaskTitle);
        final longSubtaskTextFinder = _hierarchyTitlePrimaryText(longSubtaskTitle);
        final longSubtaskText = tester.widget<Text>(longSubtaskTextFinder);
        expect(longSubtaskText.data, contains('…'));
        expect(longSubtaskText.data, contains('Painel 01'));
        expect(
          tester.getSemantics(longSubtaskTextFinder).label,
          contains(longSubtaskTitle),
        );

        _expectRowTextInsideCellBounds(tester, shortSubtaskTitle);
        expect(
          tester.widget<Text>(_hierarchyTitlePrimaryText(shortSubtaskTitle)).data,
          shortSubtaskTitle,
        );

        _expectRowTextInsideCellBounds(tester, _kExecutorPeriodName);
        _expectRowTextInsideCellBounds(tester, _kFrotaPeriodName);
        expect(
          tester
              .getSemantics(_hierarchyTitlePrimaryText(_kExecutorPeriodName))
              .label,
          contains(_kExecutorPeriodName),
        );
        expect(
          tester
              .getSemantics(_hierarchyTitlePrimaryText(_kFrotaPeriodName))
              .label,
          contains(_kFrotaPeriodName),
        );

        await _unmountCleanly(tester);
      } finally {
        semanticsHandle.dispose();
      }
    }

    testWidgets(
      '320x640 @ 200%: discrimina três títulos de prefixo igual, preserva nome curto, teclado/toque, hierarquia e detalhes',
      (tester) async {
        await verifyCompactScenario(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
        );
      },
    );

    testWidgets(
      '390x844 @ 160%: discrimina três títulos de prefixo igual, preserva nome curto, teclado/toque, hierarquia e detalhes',
      (tester) async {
        await verifyCompactScenario(
          tester,
          viewport: const Size(390, 844),
          textScale: 1.6,
        );
      },
    );

    testWidgets(
      '1440x900 @ 100%: preserva largura desktop (184px), textos íntegros, hierarquia e detalhes sem alterar layout',
      (tester) async {
        const viewport = Size(1440, 900);
        _configureViewport(tester, viewport);

        final verticalController = ScrollController();
        final horizontalController = ScrollController();
        addTearDown(verticalController.dispose);
        addTearDown(horizontalController.dispose);

        final selectedTasks = <Task>[];

        await tester.pumpWidget(
          _ReadOnlyTableHost(
            initialTasks: buildCommonPrefixTasks(),
            textScale: 1.0,
            verticalController: verticalController,
            horizontalController: horizontalController,
            onSelectedRecorded: selectedTasks.add,
          ),
        );
        await _pumpInitialTable(tester);
        expect(tester.takeException(), isNull);

        expect(horizontalController.position.maxScrollExtent, closeTo(0.0, 0.5));
        await _expectHeaderAndRowAlignment(
          tester,
          isMobile: false,
          horizontalController: horizontalController,
        );
        expect(
          _headerCellRect(tester, 'TAREFA').width,
          closeTo(TaskTableColumn.tarefa.defaultWidth, 0.5),
        );

        // No desktop 100% os três títulos longos e o curto preservam exatamente o texto original.
        for (final title in <String>[
          commonPrefixTitle1,
          commonPrefixTitle2,
          commonPrefixTitle3,
          shortTitle,
        ]) {
          expect(_hierarchyTitleText(title), findsOneWidget);
          _expectRowTextInsideCellBounds(tester, title);
          final textWidget = tester.widget<Text>(
            _hierarchyTitlePrimaryText(title),
          );
          expect(textWidget.data, title);
          expect(textWidget.semanticsLabel, isNull);
        }

        // Hierarquia no desktop 100% mantém 50px fixos e textos sem reescrita compacta.
        await tester.tap(
          find.descendant(
            of: find.byType(TaskTableRowSurface).first,
            matching: find.byIcon(Icons.expand_more),
          ),
        );
        await tester.pump();
        expect(_hierarchyTitleText(longSubtaskTitle), findsOneWidget);
        expect(_hierarchyTitleText(shortSubtaskTitle), findsOneWidget);
        expect(_hierarchyTitleText(_kExecutorPeriodName), findsOneWidget);
        expect(_hierarchyTitleText(_kFrotaPeriodName), findsOneWidget);
        _expectRowTextInsideCellBounds(tester, longSubtaskTitle);
        _expectRowTextInsideCellBounds(tester, shortSubtaskTitle);

        // Clique abre TaskViewDialog somente leitura com o título integral e fecha normalmente.
        await tester.tap(_hierarchyTitleText(commonPrefixTitle3));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(selectedTasks.length, 1);
        expect(selectedTasks.first.id, 'task-prefix-03');
        expect(find.byType(TaskViewDialog), findsOneWidget);
        expect(find.text('Editar Tarefa'), findsNothing);
        expect(tester.takeException(), isNull);

        await tester.tap(
          find.descendant(
            of: find.byType(TaskViewDialog),
            matching: find.text('Fechar'),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(TaskViewDialog), findsNothing);

        await _unmountCleanly(tester);
      },
    );
  });
}
