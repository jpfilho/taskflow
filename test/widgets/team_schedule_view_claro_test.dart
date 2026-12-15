import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/executor.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/executor_service.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/widgets/common/taskflow_tooltip.dart';
import 'package:task2026/widgets/team_schedule_view.dart';

class _OfflineFakeTaskService implements TaskService {
  final List<Task> tasks;
  final List<Map<String, dynamic>> execucoesDia;
  int refreshCalls = 0;
  int getTasksForRangeCalls = 0;

  _OfflineFakeTaskService({
    required this.tasks,
    required this.execucoesDia,
  });

  @override
  RealtimeChannel subscribeToTasks({
    required void Function(Task task) onUpsert,
    required void Function(String taskId) onDelete,
  }) {
    throw UnsupportedError('Realtime desativado em teste offline.');
  }

  @override
  Future<List<Task>> getTasksForRange({
    required DateTime startDate,
    required DateTime endDate,
    bool aplicarPerfil = true,
  }) async {
    getTasksForRangeCalls++;
    return tasks;
  }

  @override
  Future<List<Map<String, dynamic>>> getExecucoesDia({
    required List<String> executorIds,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final allowed = executorIds.toSet();
    return execucoesDia
        .where((row) => allowed.contains(row['executor_id']?.toString()))
        .toList();
  }

  @override
  Future<void> refreshMvExecucoesDia() async {
    refreshCalls++;
  }

  @override
  Future<Task?> updateTask(String id, Task updatedTask) async {
    return updatedTask;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _OfflineFakeExecutorService implements ExecutorService {
  final List<Executor> executores;
  final List<Executor> coordenadores;

  _OfflineFakeExecutorService({
    required this.executores,
    this.coordenadores = const [],
  });

  @override
  Future<List<Executor>> getAllExecutores() async => executores;

  @override
  Future<List<Executor>> getCoordenadores() async => coordenadores;

  @override
  Future<List<Executor>> getCoordenadoresPorPerfilUsuario({
    required List<String> regionalIds,
    required List<String> divisaoIds,
    required List<String> segmentoIds,
  }) async =>
      coordenadores;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

({
  DateTime startDate,
  DateTime endDate,
  List<Executor> executores,
  List<Task> tasks,
  List<Map<String, dynamic>> execucoes,
}) _buildSyntheticFixture({
  int extraIdleExecutors = 0,
  bool includeConflict = true,
  int totalDays = 9,
}) {
  final startDate = DateTime(2026, 1, 30);
  final endDate =
      startDate.add(Duration(days: totalDays - 1)); // padrão: 9 dias (Jan -> Fev)

  final longExecutor = Executor(
    id: 'exec-01',
    nome: 'ALEXANDRE ROBERTO VASCONCELOS DE ALBUQUERQUE FILHO',
    nomeCompleto:
        'ALEXANDRE ROBERTO VASCONCELOS DE ALBUQUERQUE FILHO - EQUIPE ESPECIAL',
    matricula: 'MAT-2026-000987654321',
    empresa: 'CONSÓRCIO TRANSMISSÃO ENERGIA ELÉTRICA NACIONAL S.A.',
    funcao: 'EXECUTOR LÍDER DE MANUTENÇÃO ELÉTRICA',
    divisao: 'DIVISÃO DE MANUTENÇÃO DE SUBESTAÇÕES E LINHAS',
    login: 'alexandre.filho',
    telefone: '(21) 99999-0001',
    ramal: '4101',
    ativo: true,
  );

  final coordExecutor = Executor(
    id: 'exec-02',
    nome: 'CARLOS SOUZA',
    nomeCompleto: 'CARLOS EDUARDO SOUZA',
    matricula: '10452',
    empresa: 'FURNAS',
    funcao: 'COORDENADOR',
    divisao: 'DMO.O',
    login: 'carlos.souza',
    ativo: true,
  );

  final executores = <Executor>[
    longExecutor,
    coordExecutor,
    for (int i = 0; i < extraIdleExecutors; i++)
      Executor(
        id: 'exec-extra-$i',
        nome: 'EXECUTOR FICTÍCIO ${i + 1}',
        nomeCompleto: 'EXECUTOR FICTÍCIO COMPLETO ${i + 1}',
        matricula: '200${i + 10}',
        empresa: 'FURNAS',
        funcao: 'EXECUTOR',
        divisao: 'DMO.O',
        ativo: true,
      ),
  ];

  final longTask = Task(
    id: 'task-01',
    status: 'PROG',
    regional: 'REGIONAL CENTRO-OESTE',
    divisao: 'DIVISÃO DE MANUTENÇÃO DE LINHAS E SUBESTAÇÕES DE ALTA TENSÃO',
    locais: const ['SE ARARAQUARA 500KV - SETOR NORTE EXPANSÃO'],
    tipo: 'MNT',
    tarefa:
        'Inspeção termográfica completa e manutenção preventiva em barramentos de 500kV com equipe especializada',
    executor: longExecutor.nome,
    coordenador: 'CARLOS EDUARDO SOUZA',
    dataInicio: DateTime(2026, 1, 30),
    dataFim: DateTime(2026, 2, 3),
    executorIds: const ['exec-01'],
    ganttSegments: [
      GanttSegment(
        dataInicio: DateTime(2026, 1, 30),
        dataFim: DateTime(2026, 2, 3),
        label: 'SE ARARAQUARA 500KV',
        tipo: 'MNT',
        tipoPeriodo: 'EXECUCAO',
      ),
    ],
  );

  final secondTask = Task(
    id: 'task-02',
    status: 'ANDA',
    regional: 'REGIONAL SUL',
    divisao: 'DIVISÃO OPERAÇÃO',
    locais: const ['SE ITUMBIARA'],
    tipo: 'INS',
    tarefa: 'Acompanhamento de ensaios de relé de proteção',
    executor: longExecutor.nome,
    coordenador: 'MARIA SILVA',
    dataInicio: DateTime(2026, 2, 1),
    dataFim: DateTime(2026, 2, 3),
    executorIds: const ['exec-01'],
    ganttSegments: [
      GanttSegment(
        dataInicio: DateTime(2026, 2, 1),
        dataFim: DateTime(2026, 2, 3),
        label: 'SE ITUMBIARA',
        tipo: 'INS',
        tipoPeriodo: 'EXECUCAO',
      ),
    ],
  );

  final execucoes = <Map<String, dynamic>>[
    for (int d = 0; d < 5; d++)
      {
        'executor_id': 'exec-01',
        'task_id': 'task-01',
        'day': DateTime(2026, 1, 30 + d).toIso8601String().substring(0, 10),
        'tipo_periodo': 'EXECUCAO',
        'local_nome': 'SE ARARAQUARA 500KV - SETOR NORTE EXPANSÃO',
        'task_status': 'PROG',
        'task_tipo': 'MNT',
        'task_tarefa': longTask.tarefa,
        'task_coordenador': longTask.coordenador,
        'has_conflict': includeConflict && d >= 2,
      },
    if (includeConflict)
      for (int d = 0; d < 3; d++)
        {
          'executor_id': 'exec-01',
          'task_id': 'task-02',
          'day': DateTime(2026, 2, 1 + d).toIso8601String().substring(0, 10),
          'tipo_periodo': 'EXECUCAO',
          'local_nome': 'SE ITUMBIARA',
          'task_status': 'ANDA',
          'task_tipo': 'INS',
          'task_tarefa': secondTask.tarefa,
          'task_coordenador': secondTask.coordenador,
          'has_conflict': true,
        },
  ];

  return (
    startDate: startDate,
    endDate: endDate,
    executores: executores,
    tasks: includeConflict ? [longTask, secondTask] : [longTask],
    execucoes: execucoes,
  );
}

class _ThemeSwitchHarness extends StatefulWidget {
  final ThemeData initialTheme;
  final Size size;
  final double textScale;
  final Duration themeAnimationDuration;
  final Widget child;

  const _ThemeSwitchHarness({
    super.key,
    required this.initialTheme,
    required this.size,
    required this.textScale,
    this.themeAnimationDuration = Duration.zero,
    required this.child,
  });

  @override
  State<_ThemeSwitchHarness> createState() => _ThemeSwitchHarnessState();
}

class _ThemeSwitchHarnessState extends State<_ThemeSwitchHarness> {
  late ThemeData _theme = widget.initialTheme;

  void setTheme(ThemeData next) {
    if (!mounted) return;
    setState(() => _theme = next);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: _theme,
      themeAnimationDuration: widget.themeAnimationDuration,
      home: MediaQuery(
        data: MediaQueryData(
          size: widget.size,
          textScaler: TextScaler.linear(widget.textScale),
        ),
        child: Scaffold(body: widget.child),
      ),
    );
  }
}

Offset _assertVisibleTapPoint(
  Rect targetRect,
  Size viewportSize, {
  Rect? clipBounds,
}) {
  final viewportRect = Offset.zero & viewportSize;
  final effectiveBounds =
      clipBounds != null ? viewportRect.intersect(clipBounds) : viewportRect;
  final visible = targetRect.intersect(effectiveBounds);
  expect(
    visible.width,
    greaterThan(4.0),
    reason:
        'Região visível do alvo precisa ter largura > 4px ($targetRect vs $effectiveBounds)',
  );
  expect(
    visible.height,
    greaterThan(4.0),
    reason:
        'Região visível do alvo precisa ter altura > 4px ($targetRect vs $effectiveBounds)',
  );
  final tapPoint = visible.center;
  expect(tapPoint.dx, greaterThanOrEqualTo(effectiveBounds.left));
  expect(tapPoint.dx, lessThanOrEqualTo(effectiveBounds.right));
  expect(tapPoint.dy, greaterThanOrEqualTo(effectiveBounds.top));
  expect(tapPoint.dy, lessThanOrEqualTo(effectiveBounds.bottom));
  return tapPoint;
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  /// Harness determinístico com controle explícito de `themeAnimationDuration`
  /// para testar tanto troca imediata quanto transição animada vs tema assentado.
  Future<void Function(ThemeData)> pumpTeamSchedule(
    WidgetTester tester, {
    required Size size,
    required double textScale,
    required ThemeData initialTheme,
    Duration themeAnimationDuration = Duration.zero,
    required Widget child,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final harnessKey = GlobalKey<_ThemeSwitchHarnessState>();
    await tester.pumpWidget(
      _ThemeSwitchHarness(
        key: harnessKey,
        initialTheme: initialTheme,
        size: size,
        textScale: textScale,
        themeAnimationDuration: themeAnimationDuration,
        child: child,
      ),
    );
    await tester.pumpAndSettle();
    return (ThemeData nextTheme) {
      harnessKey.currentState!.setTheme(nextTheme);
    };
  }

  group('UI-EQUIPE-001#programacao-claro — Troca de tema estável no harness', () {
    testWidgets(
      'detecta exclusivamente Claro assentado e troca Claro -> Escuro -> AXIA -> Claro em 320/200 e 1440/100 sem erros',
      (tester) async {
        final compactFixture = _buildSyntheticFixture(includeConflict: true);
        final compactTaskService = _OfflineFakeTaskService(
          tasks: compactFixture.tasks,
          execucoesDia: compactFixture.execucoes,
        );
        final compactExecutorService = _OfflineFakeExecutorService(
          executores: compactFixture.executores,
        );

        // 1. Mobile 320x640 / 200% — troca ao vivo preservando controllers (com conflito)
        final setCompactTheme = await pumpTeamSchedule(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          initialTheme: TaskFlowTheme.light(),
          child: TeamScheduleView(
            taskService: compactTaskService,
            executorService: compactExecutorService,
            startDate: compactFixture.startDate,
            endDate: compactFixture.endDate,
            filteredTasks: compactFixture.tasks,
          ),
        );

        BuildContext viewContext() =>
            tester.element(find.byType(TeamScheduleView));

        expect(TeamScheduleView.isThemeTransitioning(viewContext()), isFalse);
        expect(TeamScheduleView.isClaroTheme(viewContext()), isTrue);
        expect(find.byKey(TeamScheduleView.claroCompactToolbarKey), findsOneWidget);
        expect(
          tester
              .widget<TaskFlowTooltip>(find.byType(TaskFlowTooltip).first)
              .adaptiveClaroLayout,
          isTrue,
        );

        // Troca para Escuro
        setCompactTheme(TaskFlowTheme.dark());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(TeamScheduleView.isThemeTransitioning(viewContext()), isFalse);
        expect(TeamScheduleView.isClaroTheme(viewContext()), isFalse);
        expect(find.byKey(TeamScheduleView.claroCompactToolbarKey), findsNothing);
        expect(
          tester
              .widget<TaskFlowTooltip>(find.byType(TaskFlowTooltip).first)
              .adaptiveClaroLayout,
          isFalse,
        );

        // Troca para AXIA
        setCompactTheme(TaskFlowTheme.axia());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(TeamScheduleView.isThemeTransitioning(viewContext()), isFalse);
        expect(TeamScheduleView.isClaroTheme(viewContext()), isFalse);
        expect(find.byKey(TeamScheduleView.claroCompactToolbarKey), findsNothing);
        expect(
          tester
              .widget<TaskFlowTooltip>(find.byType(TaskFlowTooltip).first)
              .adaptiveClaroLayout,
          isFalse,
        );

        // Retorno para Claro
        setCompactTheme(TaskFlowTheme.light());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(TeamScheduleView.isThemeTransitioning(viewContext()), isFalse);
        expect(TeamScheduleView.isClaroTheme(viewContext()), isTrue);
        expect(find.byKey(TeamScheduleView.claroCompactToolbarKey), findsOneWidget);
        expect(
          tester
              .widget<TaskFlowTooltip>(find.byType(TaskFlowTooltip).first)
              .adaptiveClaroLayout,
          isTrue,
        );

        // 2. Desktop 1440x900 / 100% — troca ao vivo sem ampliar escopo visual de Escuro/AXIA.
        // Nota: no legado 9d5af11 (_ExecutorTableRow:5198), linhas com conflito aplicam
        // Border.left(width: 3) sobre 630px, causando overflow preexistente de 3px em
        // Escuro/AXIA desktop. Aqui validamos troca de tema limpa sem mascarar erros;
        // o caso com conflito no Claro desktop é validado em teste dedicado abaixo.
        final desktopFixture = _buildSyntheticFixture(includeConflict: false);
        final desktopTaskService = _OfflineFakeTaskService(
          tasks: desktopFixture.tasks,
          execucoesDia: desktopFixture.execucoes,
        );
        final desktopExecutorService = _OfflineFakeExecutorService(
          executores: desktopFixture.executores,
        );

        final setDesktopTheme = await pumpTeamSchedule(
          tester,
          size: const Size(1440, 900),
          textScale: 1.0,
          initialTheme: TaskFlowTheme.light(),
          child: TeamScheduleView(
            taskService: desktopTaskService,
            executorService: desktopExecutorService,
            startDate: desktopFixture.startDate,
            endDate: desktopFixture.endDate,
            filteredTasks: desktopFixture.tasks,
          ),
        );

        expect(TeamScheduleView.isThemeTransitioning(viewContext()), isFalse);
        expect(TeamScheduleView.isClaroTheme(viewContext()), isTrue);
        expect(find.byKey(TeamScheduleView.claroDesktopCommandsKey), findsOneWidget);

        setDesktopTheme(TaskFlowTheme.dark());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(TeamScheduleView.isThemeTransitioning(viewContext()), isFalse);
        expect(TeamScheduleView.isClaroTheme(viewContext()), isFalse);
        expect(find.byKey(TeamScheduleView.claroDesktopCommandsKey), findsNothing);
        expect(find.byTooltip('Ajuste temporal do Gantt'), findsOneWidget);

        setDesktopTheme(TaskFlowTheme.axia());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(TeamScheduleView.isThemeTransitioning(viewContext()), isFalse);
        expect(TeamScheduleView.isClaroTheme(viewContext()), isFalse);
        expect(find.byKey(TeamScheduleView.claroDesktopCommandsKey), findsNothing);
        expect(find.byTooltip('Ajuste temporal do Gantt'), findsOneWidget);

        setDesktopTheme(TaskFlowTheme.light());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(TeamScheduleView.isThemeTransitioning(viewContext()), isFalse);
        expect(TeamScheduleView.isClaroTheme(viewContext()), isTrue);
        expect(find.byKey(TeamScheduleView.claroDesktopCommandsKey), findsOneWidget);
      },
    );

    testWidgets(
      'diferencia tema em transição animada de tema assentado em Claro -> AXIA -> Escuro -> Claro',
      (tester) async {
        final fixture = _buildSyntheticFixture(includeConflict: false);
        final taskService = _OfflineFakeTaskService(
          tasks: fixture.tasks,
          execucoesDia: fixture.execucoes,
        );
        final executorService = _OfflineFakeExecutorService(
          executores: fixture.executores,
        );

        final setTheme = await pumpTeamSchedule(
          tester,
          size: const Size(1440, 900),
          textScale: 1.0,
          initialTheme: TaskFlowTheme.light(),
          themeAnimationDuration: const Duration(milliseconds: 200),
          child: TeamScheduleView(
            taskService: taskService,
            executorService: executorService,
            startDate: fixture.startDate,
            endDate: fixture.endDate,
            filteredTasks: fixture.tasks,
          ),
        );

        BuildContext viewContext() =>
            tester.element(find.byType(TeamScheduleView));

        expect(TeamScheduleView.isThemeTransitioning(viewContext()), isFalse);
        expect(TeamScheduleView.isClaroTheme(viewContext()), isTrue);

        // Claro -> AXIA: meio da animação é transição, não Claro assentado
        setTheme(TaskFlowTheme.axia());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        expect(TeamScheduleView.isThemeTransitioning(viewContext()), isTrue);
        expect(TeamScheduleView.isClaroTheme(viewContext()), isFalse);

        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(TeamScheduleView.isThemeTransitioning(viewContext()), isFalse);
        expect(TeamScheduleView.isClaroTheme(viewContext()), isFalse);

        // AXIA -> Escuro
        setTheme(TaskFlowTheme.dark());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        expect(TeamScheduleView.isThemeTransitioning(viewContext()), isTrue);
        expect(TeamScheduleView.isClaroTheme(viewContext()), isFalse);

        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(TeamScheduleView.isThemeTransitioning(viewContext()), isFalse);
        expect(TeamScheduleView.isClaroTheme(viewContext()), isFalse);

        // Escuro -> Claro
        setTheme(TaskFlowTheme.light());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        expect(TeamScheduleView.isThemeTransitioning(viewContext()), isTrue);
        expect(TeamScheduleView.isClaroTheme(viewContext()), isFalse);

        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(TeamScheduleView.isThemeTransitioning(viewContext()), isFalse);
        expect(TeamScheduleView.isClaroTheme(viewContext()), isTrue);
      },
    );
  });

  group('UI-EQUIPE-001#programacao-claro — Auditoria nos 4 viewports', () {
    final viewportCases = [
      (name: '320x640 / 200%', size: const Size(320, 640), scale: 2.0, compact: true),
      (name: '390x844 / 160%', size: const Size(390, 844), scale: 1.6, compact: true),
      (name: '768x900 / 160%', size: const Size(768, 900), scale: 1.6, compact: true),
      (name: '1440x900 / 100%', size: const Size(1440, 900), scale: 1.0, compact: false),
    ];

    for (final vp in viewportCases) {
      testWidgets(
        'renderiza TeamScheduleView real sem overflow em ${vp.name} e reduz rolagem horizontal',
        (tester) async {
          final fixture = _buildSyntheticFixture();
          final taskService = _OfflineFakeTaskService(
            tasks: fixture.tasks,
            execucoesDia: fixture.execucoes,
          );
          final executorService = _OfflineFakeExecutorService(
            executores: fixture.executores,
          );

          await pumpTeamSchedule(
            tester,
            size: vp.size,
            textScale: vp.scale,
            initialTheme: TaskFlowTheme.light(),
            child: TeamScheduleView(
              taskService: taskService,
              executorService: executorService,
              startDate: fixture.startDate,
              endDate: fixture.endDate,
              filteredTasks: fixture.tasks,
            ),
          );

          expect(tester.takeException(), isNull);

          // Cabeçalhos das 6 colunas preservados
          for (final header in const [
            'DIVISÃO',
            'EMPRESA',
            'FUNÇÃO',
            'MATRÍCULA',
            'TAREFAS',
            'NOME',
          ]) {
            expect(find.text(header), findsOneWidget);
          }

          // Comandos existentes acessíveis
          expect(find.byTooltip('Ajuste temporal do Gantt'), findsOneWidget);
          expect(find.byTooltip('Atualizar dados'), findsOneWidget);
          expect(find.byTooltip('Mostrar local e tarefa'), findsOneWidget);
          expect(find.byTooltip('Ocultar textos'), findsOneWidget);

          // Meses mesclados visíveis (Jan -> Fev)
          expect(find.text('Janeiro 2026'), findsOneWidget);
          expect(find.text('Fevereiro 2026'), findsOneWidget);

          // Rótulo da tarefa acessível por tooltip no toque (mesmo no modo só local)
          final tapTooltipFinder = find.byWidgetPredicate(
            (w) =>
                w is Tooltip &&
                w.triggerMode == TooltipTriggerMode.tap &&
                (w.message ?? '').contains(fixture.tasks.first.tarefa),
          );
          expect(tapTooltipFinder, findsAtLeastNWidgets(1));

          // Ao alternar para "Mostrar local e tarefa", rótulo da tarefa aparece
          // diretamente na barra em todos os 4 viewports (320/200, 390/160, 768/160, 1440/100)
          await tester.tap(find.byTooltip('Mostrar local e tarefa'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text(fixture.tasks.first.tarefa), findsAtLeastNWidgets(1));

          await tester.tap(find.byTooltip('Mostrar só local'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          if (vp.compact) {
            final toolbarFinder =
                find.byKey(TeamScheduleView.claroCompactToolbarKey);
            expect(toolbarFinder, findsOneWidget);
            expect(
              tester.getRect(toolbarFinder).width,
              lessThanOrEqualTo(vp.size.width),
            );

            final mainScrollFinder =
                find.byKey(TeamScheduleView.claroMainHorizontalScrollKey);
            expect(mainScrollFinder, findsOneWidget);
            final mainScroll =
                tester.widget<SingleChildScrollView>(mainScrollFinder);
            final controller = mainScroll.controller!;

            if (vp.size.width == 320) {
              // Base 9d5af11 tinha 618px; Claro compacto reduz abaixo do baseline
              expect(controller.position.maxScrollExtent, lessThan(618.0));
              expect(controller.position.maxScrollExtent, greaterThan(0));
            }
          } else {
            final cmdFinder =
                find.byKey(TeamScheduleView.claroDesktopCommandsKey);
            expect(cmdFinder, findsOneWidget);
            final cmdRect = tester.getRect(cmdFinder);
            expect(cmdRect.right, lessThanOrEqualTo(vp.size.width + 0.5));
          }
        },
      );
    }
  });

  group('UI-EQUIPE-001#programacao-claro — Alcance do menu, comandos, sincronização e callbacks', () {
    testWidgets(
      'comprova alcance do menu de escala, atualização e toggles em 320x640 / 200%',
      (tester) async {
        final fixture = _buildSyntheticFixture();
        final taskService = _OfflineFakeTaskService(
          tasks: fixture.tasks,
          execucoesDia: fixture.execucoes,
        );
        final executorService = _OfflineFakeExecutorService(
          executores: fixture.executores,
        );

        await pumpTeamSchedule(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          initialTheme: TaskFlowTheme.light(),
          child: TeamScheduleView(
            taskService: taskService,
            executorService: executorService,
            startDate: fixture.startDate,
            endDate: fixture.endDate,
            filteredTasks: fixture.tasks,
          ),
        );

        final mainScroll = tester.widget<SingleChildScrollView>(
          find.byKey(TeamScheduleView.claroMainHorizontalScrollKey),
        );
        final standardExtent = mainScroll.controller!.position.maxScrollExtent;
        expect(standardExtent, lessThan(618.0));

        // 1. Menu Ajuste temporal do Gantt alcançável dentro de 320px
        final menuButton = find.byTooltip('Ajuste temporal do Gantt');
        expect(tester.getRect(menuButton).right, lessThanOrEqualTo(320.0));
        await tester.tap(menuButton);
        await tester.pumpAndSettle();

        expect(find.text('Escala padrão'), findsOneWidget);
        expect(find.text('Ajustar período à tela'), findsOneWidget);
        expect(find.text('Visualização compacta'), findsOneWidget);
        expect(find.text('Visualização ampliada'), findsOneWidget);

        await tester.tap(find.text('Visualização compacta'));
        await tester.pumpAndSettle();
        final compactExtent = mainScroll.controller!.position.maxScrollExtent;
        expect(compactExtent, lessThan(standardExtent));

        await tester.tap(menuButton);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Visualização ampliada'));
        await tester.pumpAndSettle();
        final expandedExtent = mainScroll.controller!.position.maxScrollExtent;
        expect(expandedExtent, greaterThan(standardExtent));

        // 2. Rolagem para região realmente visível, sincronização do Gantt e diferenciação
        //    entre tooltip Material da tarefa (trecho sem conflito) e overlay de conflito (TaskFlowTooltip)
        const compactViewport = Size(320, 640);
        final mainScrollRect = tester.getRect(
          find.byKey(TeamScheduleView.claroMainHorizontalScrollKey),
        );
        mainScroll.controller!.jumpTo(520.0);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Sincronização visual do Gantt: cabeçalhos de mês/dia alinhados à barra e à célula de conflito
        final taskBarTooltip = find.byWidgetPredicate(
          (w) =>
              w is Tooltip &&
              w.triggerMode == TooltipTriggerMode.tap &&
              (w.message ?? '').startsWith(
                '${fixture.tasks.first.locais.first} — ${fixture.tasks.first.tarefa}',
              ),
        );
        expect(taskBarTooltip, findsOneWidget);
        final conflictCells = find.byType(TaskFlowTooltip);
        expect(conflictCells, findsNWidgets(3));

        final barRect = tester.getRect(taskBarTooltip);
        final firstConflictRect = tester.getRect(conflictCells.first);
        final day30Container = find
            .ancestor(of: find.text('30'), matching: find.byType(Container))
            .first;
        final day01Container = find
            .ancestor(of: find.text('01'), matching: find.byType(Container))
            .first;
        final monthFebContainer = find
            .ancestor(
              of: find.text('Fevereiro 2026'),
              matching: find.byType(Container),
            )
            .first;
        final monthHeaderScrollFinder = find
            .ancestor(
              of: find.text('Fevereiro 2026'),
              matching: find.byType(SingleChildScrollView),
            )
            .first;
        final dayHeaderScrollFinder = find
            .ancestor(
              of: find.text('01'),
              matching: find.byType(SingleChildScrollView),
            )
            .first;
        final monthHeaderScroll =
            tester.widget<SingleChildScrollView>(monthHeaderScrollFinder);
        final dayHeaderWidth = tester.getSize(dayHeaderScrollFinder).width;
        expect(monthHeaderScroll.controller, isNot(same(mainScroll.controller)));
        expect(dayHeaderWidth, greaterThan(0.0));
        expect(
          tester.getSize(monthHeaderScrollFinder).width,
          closeTo(dayHeaderWidth, 0.5),
        );
        expect(
          monthHeaderScroll.controller!.position.viewportDimension,
          closeTo(dayHeaderWidth, 0.5),
        );
        expect(tester.getRect(day30Container).left, closeTo(barRect.left, 0.5));
        expect(
          tester.getRect(day01Container).left,
          closeTo(firstConflictRect.left, 0.5),
        );
        expect(
          tester.getRect(monthFebContainer).left,
          closeTo(firstConflictRect.left, 0.5),
        );

        // 2a. Toque em região visível SEM conflito da barra abre o tooltip Material da tarefa
        final nonConflictBarRect = Rect.fromLTRB(
          barRect.left,
          barRect.top,
          firstConflictRect.left,
          barRect.bottom,
        );
        final taskTooltipTapPoint = _assertVisibleTapPoint(
          nonConflictBarRect,
          compactViewport,
          clipBounds: mainScrollRect,
        );
        expect(find.textContaining(fixture.tasks.first.tarefa), findsNothing);
        await tester.tapAt(taskTooltipTapPoint);
        await tester.pump(const Duration(milliseconds: 200));
        expect(tester.takeException(), isNull);

        final materialTooltipText =
            find.textContaining(fixture.tasks.first.tarefa);
        expect(materialTooltipText, findsOneWidget);
        final materialTooltipVisible = tester
            .getRect(materialTooltipText)
            .intersect(Offset.zero & compactViewport);
        expect(materialTooltipVisible.width, greaterThan(40.0));
        expect(materialTooltipVisible.height, greaterThan(10.0));
        // Ação em área sem conflito não abre o overlay Conflito de agenda
        expect(find.text('Conflito de agenda'), findsNothing);
        expect(find.text('Filtrar Conflitos'), findsNothing);

        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        expect(find.textContaining(fixture.tasks.first.tarefa), findsNothing);

        // 2b. Toque no centro visível da célula de conflito (após ensureVisible) abre o overlay
        //     TaskFlowTooltip sem overflow em _buildInfoChip, com quebra de linha no chip e Filtrar Conflitos
        await tester.ensureVisible(conflictCells.first);
        await tester.pumpAndSettle();
        final conflictTooltipWidget =
            tester.widget<TaskFlowTooltip>(conflictCells.first);
        expect(conflictTooltipWidget.adaptiveClaroLayout, isTrue);
        expect(conflictTooltipWidget.content.tasks, isNotNull);
        expect(
          conflictTooltipWidget.content.tasks!.length,
          greaterThanOrEqualTo(2),
        );

        final conflictTapPoint = _assertVisibleTapPoint(
          tester.getRect(conflictCells.first),
          compactViewport,
          clipBounds: mainScrollRect,
        );
        await tester.tapAt(conflictTapPoint);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(find.text('Conflito de agenda'), findsOneWidget);
        expect(find.text('DANGER'), findsOneWidget);
        expect(find.text('EXECUTOR'), findsOneWidget);
        expect(find.text('TAREFAS:'), findsOneWidget);
        for (final conflictTaskDesc in conflictTooltipWidget.content.tasks!) {
          expect(find.text(conflictTaskDesc), findsOneWidget);
        }

        // Nome longo do executor visível no chip, quebrando em múltiplas linhas sem reduzir escala (fontSize 13)
        final overlayExecutorElements = find
            .text(fixture.executores.first.nome)
            .evaluate()
            .where((el) {
              final r = tester.getRect(find.byElementPredicate((e) => e == el));
              return r.left >= 0 &&
                  r.right <= compactViewport.width &&
                  r.top >= 0 &&
                  r.bottom <= compactViewport.height;
            })
            .toList();
        expect(overlayExecutorElements, hasLength(1));
        final executorTextWidget = overlayExecutorElements.single.widget as Text;
        expect(executorTextWidget.style?.fontSize, 13.0);
        final executorTextRect = tester.getRect(
          find.byElementPredicate((e) => e == overlayExecutorElements.single),
        );
        expect(executorTextRect.height, greaterThan(20.0));
        expect(executorTextRect.right, lessThanOrEqualTo(compactViewport.width));

        // Ação Filtrar Conflitos visível dentro do viewport e funcional
        expect(find.text('CARLOS SOUZA'), findsOneWidget);
        final filterConflictsFinder = find.text('Filtrar Conflitos');
        expect(filterConflictsFinder, findsOneWidget);
        final filterBtnTapPoint = _assertVisibleTapPoint(
          tester.getRect(filterConflictsFinder),
          compactViewport,
        );
        await tester.tapAt(filterBtnTapPoint);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Conflito de agenda'), findsNothing);
        expect(find.text('CARLOS SOUZA'), findsNothing);

        // Reabre o overlay em região visível e remove o filtro para restaurar todos os executores
        final conflictCellFiltered = find.byType(TaskFlowTooltip).first;
        final reopenTapPoint = _assertVisibleTapPoint(
          tester.getRect(conflictCellFiltered),
          compactViewport,
          clipBounds: mainScrollRect,
        );
        await tester.tapAt(reopenTapPoint);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final removeFilterFinder = find.text('Remover Filtro');
        expect(removeFilterFinder, findsOneWidget);
        final removeBtnTapPoint = _assertVisibleTapPoint(
          tester.getRect(removeFilterFinder),
          compactViewport,
        );
        await tester.tapAt(removeBtnTapPoint);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Conflito de agenda'), findsNothing);
        expect(find.text('CARLOS SOUZA'), findsOneWidget);

        mainScroll.controller!.jumpTo(0);
        await tester.pumpAndSettle();

        // 3. Toggle local/tarefa (com rótulo visível na barra) e ocultar/mostrar textos
        await tester.tap(find.byTooltip('Mostrar local e tarefa'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Mostrar só local'), findsOneWidget);
        expect(find.text(fixture.tasks.first.tarefa), findsAtLeastNWidgets(1));

        await tester.tap(find.byTooltip('Ocultar textos'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Mostrar textos'), findsOneWidget);

        // 4. Atualizar dados dispara refresh no TaskService sem erro
        await tester.tap(find.byTooltip('Atualizar dados'));
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pumpAndSettle();
        expect(taskService.refreshCalls, 1);

        // Avança timer do SnackBar para finalizar sem timers pendentes
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'preserva sincronização vertical Tabela <-> Gantt na troca Claro -> Escuro -> AXIA -> Claro',
      (tester) async {
        final fixture = _buildSyntheticFixture(
          extraIdleExecutors: 24,
          includeConflict: false,
        );
        final taskService = _OfflineFakeTaskService(
          tasks: fixture.tasks,
          execucoesDia: fixture.execucoes,
        );
        final executorService = _OfflineFakeExecutorService(
          executores: fixture.executores,
        );

        final setTheme = await pumpTeamSchedule(
          tester,
          size: const Size(1440, 900),
          textScale: 1.0,
          initialTheme: TaskFlowTheme.light(),
          child: TeamScheduleView(
            taskService: taskService,
            executorService: executorService,
            startDate: fixture.startDate,
            endDate: fixture.endDate,
            filteredTasks: fixture.tasks,
          ),
        );

        final listViews = tester.widgetList<ListView>(find.byType(ListView)).toList();
        expect(listViews.length, 2);
        final tableVertCtrl = listViews[0].controller!;
        final ganttVertCtrl = listViews[1].controller!;
        expect(tableVertCtrl.position.maxScrollExtent, greaterThan(0));

        tableVertCtrl.jumpTo(120);
        await tester.pump();
        expect(ganttVertCtrl.offset, closeTo(120, 0.5));

        setTheme(TaskFlowTheme.dark());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        setTheme(TaskFlowTheme.axia());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        setTheme(TaskFlowTheme.light());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        tableVertCtrl.jumpTo(60);
        await tester.pump();
        expect(ganttVertCtrl.offset, closeTo(60, 0.5));
      },
    );

    testWidgets(
      'preserva atalhos de split, rolagem sincronizada, conflito sem overflow e callbacks no Claro desktop',
      (tester) async {
        final fixture = _buildSyntheticFixture(
          extraIdleExecutors: 24,
          includeConflict: true,
        );
        final taskService = _OfflineFakeTaskService(
          tasks: fixture.tasks,
          execucoesDia: fixture.execucoes,
        );
        final executorService = _OfflineFakeExecutorService(
          executores: fixture.executores,
        );

        Map<String, List<String>>? loadedFilterOptions;
        Task? editedTask;
        String? editedExecutorId;
        Task? duplicatedTask;
        Task? subtaskParent;
        Task? deletedTask;

        await pumpTeamSchedule(
          tester,
          size: const Size(1440, 900),
          textScale: 1.0,
          initialTheme: TaskFlowTheme.light(),
          child: TeamScheduleView(
            taskService: taskService,
            executorService: executorService,
            startDate: fixture.startDate,
            endDate: fixture.endDate,
            filteredTasks: fixture.tasks,
            onTeamDataLoaded: (opts) => loadedFilterOptions = opts,
            onEdit: (task, {executorIdToEdit}) {
              editedTask = task;
              editedExecutorId = executorIdToEdit;
            },
            onDuplicate: (task) => duplicatedTask = task,
            onCreateSubtask: (task) => subtaskParent = task,
            onDelete: (task) => deletedTask = task,
          ),
        );

        // 0. Conflito no Claro desktop renderiza sem overflow (0px)
        expect(tester.takeException(), isNull);

        // 1. Callback onTeamDataLoaded recebido
        expect(loadedFilterOptions, isNotNull);
        expect(loadedFilterOptions!['divisoes'], isNotEmpty);
        expect(loadedFilterOptions!['nomes'], isNotEmpty);

        // 2. Sincronização vertical Tabela <-> Gantt no Claro
        final listViews = tester.widgetList<ListView>(find.byType(ListView)).toList();
        expect(listViews.length, 2);
        final tableVertCtrl = listViews[0].controller!;
        final ganttVertCtrl = listViews[1].controller!;
        expect(tableVertCtrl.position.maxScrollExtent, greaterThan(0));

        tableVertCtrl.jumpTo(120);
        await tester.pump();
        expect(ganttVertCtrl.offset, closeTo(120, 0.5));
        tableVertCtrl.jumpTo(0);
        await tester.pumpAndSettle();

        // 3. Atalhos de split: relação entre ação, área visível (320px vs 630px) e controller
        final tableScrollFinder =
            find.byKey(TeamScheduleView.claroTableHorizontalScrollKey);
        expect(tableScrollFinder, findsNothing);

        await tester.tap(find.byTooltip('Maximizar Gantt'));
        await tester.pumpAndSettle();
        expect(tableScrollFinder, findsOneWidget);
        expect(tester.getSize(tableScrollFinder).width, closeTo(320.0, 1.0));
        final tableHorizCtrl =
            tester.widget<SingleChildScrollView>(tableScrollFinder).controller!;
        expect(tableHorizCtrl.position.maxScrollExtent, closeTo(310.0, 1.0));
        tableHorizCtrl.jumpTo(120);
        await tester.pump();
        expect(tableHorizCtrl.offset, closeTo(120, 0.5));

        // Botão de restaurar permanece visível e alcançável dentro da faixa de 320px
        final restoreBtn = find.byTooltip('Restaurar divisão padrão');
        expect(tester.getRect(restoreBtn).right, lessThanOrEqualTo(320.0));
        await tester.tap(restoreBtn);
        await tester.pumpAndSettle();
        expect(tableScrollFinder, findsNothing);

        // 4. Contraste de conflito e tooltips de texto longo no tema Claro
        expect(find.byTooltip(fixture.executores.first.nomeCompleto!), findsOneWidget);
        expect(find.byTooltip(fixture.executores.first.divisao!), findsOneWidget);

        // 5. Modal de detalhes do executor (atalho Ver dados do executor)
        await tester.tap(find.byTooltip('Ver dados do executor').first);
        await tester.pumpAndSettle();
        expect(find.text('Informações Pessoais'), findsOneWidget);
        await tester.ensureVisible(find.text('Fechar'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Fechar'));
        await tester.pumpAndSettle();

        // 6. Modal de atividades do executor e callbacks (Editar, Duplicar, Subtarefa, Excluir)
        await tester.tap(find.byTooltip('Ver atividades').first);
        await tester.pumpAndSettle();
        expect(find.textContaining('Atividades de '), findsOneWidget);

        await tester.ensureVisible(find.byIcon(Icons.more_vert).first);
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.more_vert).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Editar'));
        await tester.pumpAndSettle();
        expect(editedTask?.id, 'task-01');
        expect(editedExecutorId, 'exec-01');

        await tester.tap(find.byIcon(Icons.more_vert).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Duplicar'));
        await tester.pumpAndSettle();
        expect(duplicatedTask?.id, 'task-01');

        await tester.tap(find.byIcon(Icons.more_vert).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Inserir Subtarefa'));
        await tester.pumpAndSettle();
        expect(subtaskParent?.id, 'task-01');

        await tester.tap(find.byIcon(Icons.more_vert).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Excluir'));
        await tester.pumpAndSettle();
        expect(deletedTask?.id, 'task-01');

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'estado vazio no tema Claro preserva cabeçalho e texto sem overflow em 320x640 / 200%',
      (tester) async {
        final taskService = _OfflineFakeTaskService(
          tasks: const [],
          execucoesDia: const [],
        );
        final executorService = _OfflineFakeExecutorService(
          executores: const [],
        );

        await pumpTeamSchedule(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          initialTheme: TaskFlowTheme.light(),
          child: TeamScheduleView(
            taskService: taskService,
            executorService: executorService,
            startDate: DateTime(2026, 2, 1),
            endDate: DateTime(2026, 2, 9),
            filteredTasks: const [],
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.byKey(TeamScheduleView.claroEmptyStateKey), findsOneWidget);
        expect(find.text('Nenhum executor encontrado'), findsOneWidget);
        expect(find.text('DIVISÃO'), findsOneWidget);
      },
    );

    testWidgets(
      'overlay de conflito em 320x640 com textScale 200% no Overlay quebra chip sem overflow, preserva opt-in e Filtrar Conflitos',
      (tester) async {
        // Opt-in padrão do componente comum preserva demais chamadores
        const defaultTooltip = TaskFlowTooltip(
          content: TooltipContent(title: 'Exemplo'),
          child: SizedBox.shrink(),
        );
        expect(defaultTooltip.adaptiveClaroLayout, isFalse);

        final fixture = _buildSyntheticFixture(includeConflict: true);
        final taskService = _OfflineFakeTaskService(
          tasks: fixture.tasks,
          execucoesDia: fixture.execucoes,
        );
        final executorService = _OfflineFakeExecutorService(
          executores: fixture.executores,
        );

        const viewport = Size(320, 640);
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                size: viewport,
                textScaler: const TextScaler.linear(2.0),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: TeamScheduleView(
                taskService: taskService,
                executorService: executorService,
                startDate: fixture.startDate,
                endDate: fixture.endDate,
                filteredTasks: fixture.tasks,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final mainScrollFinder =
            find.byKey(TeamScheduleView.claroMainHorizontalScrollKey);
        final mainScrollRect = tester.getRect(mainScrollFinder);
        final conflictCell = find.byType(TaskFlowTooltip).first;

        await tester.ensureVisible(conflictCell);
        await tester.pumpAndSettle();

        final tapPoint = _assertVisibleTapPoint(
          tester.getRect(conflictCell),
          viewport,
          clipBounds: mainScrollRect,
        );
        await tester.tapAt(tapPoint);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(find.text('Conflito de agenda'), findsOneWidget);
        expect(find.text('EXECUTOR'), findsOneWidget);
        expect(find.text('TAREFAS:'), findsOneWidget);

        final overlayExecutorElements = find
            .text(fixture.executores.first.nome)
            .evaluate()
            .where((el) {
              final r = tester.getRect(find.byElementPredicate((e) => e == el));
              return r.left >= 0 && r.right <= viewport.width;
            })
            .toList();
        expect(overlayExecutorElements, hasLength(1));
        final executorText = overlayExecutorElements.single.widget as Text;
        expect(executorText.style?.fontSize, 13.0);
        final executorRect = tester.getRect(
          find.byElementPredicate((e) => e == overlayExecutorElements.single),
        );
        expect(executorRect.height, greaterThan(40.0));
        expect(executorRect.right, lessThanOrEqualTo(viewport.width));

        final filterBtn = find.text('Filtrar Conflitos');
        expect(filterBtn, findsOneWidget);
        await tester.ensureVisible(filterBtn);
        await tester.pumpAndSettle();
        final filterTapPoint = _assertVisibleTapPoint(
          tester.getRect(filterBtn),
          viewport,
        );
        await tester.tapAt(filterTapPoint);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Conflito de agenda'), findsNothing);
        expect(find.text('CARLOS SOUZA'), findsNothing);
      },
    );

    testWidgets(
      'comprova sincronização horizontal do Gantt, diferenciação de tooltips e Filtrar Conflitos no Claro desktop',
      (tester) async {
        final fixture = _buildSyntheticFixture(
          extraIdleExecutors: 12,
          includeConflict: true,
          totalDays: 20,
        );
        final taskService = _OfflineFakeTaskService(
          tasks: fixture.tasks,
          execucoesDia: fixture.execucoes,
        );
        final executorService = _OfflineFakeExecutorService(
          executores: fixture.executores,
        );

        const desktopViewport = Size(1440, 900);
        await pumpTeamSchedule(
          tester,
          size: desktopViewport,
          textScale: 1.0,
          initialTheme: TaskFlowTheme.light(),
          child: TeamScheduleView(
            taskService: taskService,
            executorService: executorService,
            startDate: fixture.startDate,
            endDate: fixture.endDate,
            filteredTasks: fixture.tasks,
          ),
        );
        expect(tester.takeException(), isNull);

        // Ativa escala ampliada para exigir rolagem horizontal sincronizada no Gantt (20 * 52 = 1040px)
        await tester.tap(find.byTooltip('Ajuste temporal do Gantt'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Visualização ampliada'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final horizControllers = tester
            .widgetList<SingleChildScrollView>(find.byType(SingleChildScrollView))
            .where(
              (sv) =>
                  sv.scrollDirection == Axis.horizontal &&
                  sv.controller != null &&
                  sv.controller!.hasClients,
            )
            .map((sv) => sv.controller!)
            .toList();
        expect(horizControllers.length, greaterThanOrEqualTo(4));
        expect(horizControllers.last.position.maxScrollExtent, greaterThan(120.0));

        // 1. Sincronização horizontal: barra inferior -> meses, dias e linhas do Gantt
        horizControllers.last.jumpTo(120.0);
        await tester.pump();
        for (final ctrl in horizControllers) {
          expect(ctrl.offset, closeTo(120.0, 0.5));
        }

        // 2. Sincronização bidirecional: cabeçalho de meses -> dias, linhas e barra inferior
        horizControllers.first.jumpTo(40.0);
        await tester.pumpAndSettle();
        for (final ctrl in horizControllers) {
          expect(ctrl.offset, closeTo(40.0, 0.5));
        }

        final conflictCells = find.byType(TaskFlowTooltip);
        expect(conflictCells, findsNWidgets(3));
        final firstConflictRect = tester.getRect(conflictCells.first);
        final day01Container = find
            .ancestor(of: find.text('01'), matching: find.byType(Container))
            .first;
        final monthFebContainer = find
            .ancestor(
              of: find.text('Fevereiro 2026'),
              matching: find.byType(Container),
            )
            .first;
        expect(
          tester.getRect(day01Container).left,
          closeTo(firstConflictRect.left, 0.5),
        );
        expect(
          tester.getRect(monthFebContainer).left,
          closeTo(firstConflictRect.left, 0.5),
        );

        // 3. Diferenciação por ação dentro da região visível do Gantt (x >= 636)
        const ganttClipRect = Rect.fromLTRB(636, 0, 1440, 900);
        final taskBarTooltip = find.byWidgetPredicate(
          (w) =>
              w is Tooltip &&
              w.triggerMode == TooltipTriggerMode.tap &&
              (w.message ?? '').startsWith(
                '${fixture.tasks.first.locais.first} — ${fixture.tasks.first.tarefa}',
              ),
        );
        expect(taskBarTooltip, findsOneWidget);
        final barRect = tester.getRect(taskBarTooltip);
        final nonConflictRect = Rect.fromLTRB(
          barRect.left,
          barRect.top,
          firstConflictRect.left,
          barRect.bottom,
        );

        final taskTapPoint = _assertVisibleTapPoint(
          nonConflictRect,
          desktopViewport,
          clipBounds: ganttClipRect,
        );
        await tester.tapAt(taskTapPoint);
        await tester.pump(const Duration(milliseconds: 200));
        expect(tester.takeException(), isNull);
        expect(find.textContaining(fixture.tasks.first.tarefa), findsOneWidget);
        expect(find.text('Conflito de agenda'), findsNothing);

        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();

        final conflictTapPoint = _assertVisibleTapPoint(
          firstConflictRect,
          desktopViewport,
          clipBounds: ganttClipRect,
        );
        await tester.tapAt(conflictTapPoint);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Conflito de agenda'), findsOneWidget);
        expect(find.text('TAREFAS:'), findsOneWidget);
        expect(find.text('CARLOS SOUZA'), findsOneWidget);

        final filterBtn = find.text('Filtrar Conflitos');
        expect(filterBtn, findsOneWidget);
        final filterTapPoint = _assertVisibleTapPoint(
          tester.getRect(filterBtn),
          desktopViewport,
        );
        await tester.tapAt(filterTapPoint);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Conflito de agenda'), findsNothing);
        expect(find.text('CARLOS SOUZA'), findsNothing);
      },
    );
  });
}
