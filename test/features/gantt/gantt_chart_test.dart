import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/config/supabase_config.dart';
import 'package:task2026/widgets/gantt_chart.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/utils/responsive.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/design_system/components/inputs/tf_periodo_picker.dart';
import 'package:task2026/services/theme_service.dart';
import '../../helpers/real_font_loader.dart';

Widget _buildTestApp(
  Widget child, {
  ThemeData? theme,
  double width = 1280,
  double height = 800,
  double textScaleFactor = 1.0,
  TextStyle? defaultTextStyleOverride,
}) {
  Widget body = SizedBox(
    width: width,
    height: height,
    child: child,
  );
  if (defaultTextStyleOverride != null) {
    body = DefaultTextStyle.merge(
      style: defaultTextStyleOverride,
      child: body,
    );
  }

  return MaterialApp(
    theme: theme ?? TaskFlowTheme.light(),
    builder: (context, appChild) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        size: Size(width, height),
        textScaler: TextScaler.linear(textScaleFactor),
      ),
      child: appChild!,
    ),
    home: Scaffold(body: body),
  );
}

Task _createMockTask({
  required String id,
  required String tarefa,
  String status = 'PROG',
  String? parentId,
  String executor = 'João Silva',
  String coordenador = 'Carlos Coord',
  String tipo = 'Manutenção',
  List<String> locais = const ['Subestação Norte'],
  DateTime? dataInicio,
  DateTime? dataFim,
  DateTime? dataAtualizacao,
  List<GanttSegment>? segmentos,
}) {
  final start = dataInicio ?? DateTime(2026, 9, 1, 8, 0);
  final end = dataFim ?? DateTime(2026, 9, 5, 17, 0);
  return Task(
    id: id,
    tarefa: tarefa,
    status: status,
    regional: 'Regional Norte',
    divisao: 'Divisão Sul',
    tipo: tipo,
    coordenador: coordenador,
    dataInicio: start,
    dataFim: end,
    dataAtualizacao: dataAtualizacao,
    parentId: parentId,
    executor: executor,
    locais: locais,
    executores: [executor],
    equipes: const ['Equipe Alpha'],
    ganttSegments: segmentos ??
        [
          GanttSegment(
            tipo: 'BEA',
            tipoPeriodo: 'EXECUCAO',
            label: 'Execução',
            dataInicio: start,
            dataFim: end,
          ),
        ],
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    try {
      await SupabaseConfig.initialize();
    } catch (_) {}
  });

  group('GanttChart — Phase 14A Widget & Presentation Tests', () {
    testWidgets('1. Renderiza GanttChart com dataset vazio', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      final scrollController = ScrollController();
      final horizontalController = ScrollController();

      await tester.pumpWidget(
        _buildTestApp(
          GanttChart(
            tasks: const [],
            startDate: DateTime(2026, 9, 1),
            endDate: DateTime(2026, 9, 30),
            scrollController: scrollController,
            horizontalController: horizontalController,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(GanttChart), findsOneWidget);

      scrollController.dispose();
      horizontalController.dispose();
    });

    testWidgets('2. Renderiza tarefas e períodos no GanttChart em escala diária', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      final scrollController = ScrollController();
      final horizontalController = ScrollController();

      final tasks = [
        _createMockTask(
          id: 'task-1',
          tarefa: 'Manutenção de Disjuntor 230kV',
          dataInicio: DateTime(2026, 9, 1),
          dataFim: DateTime(2026, 9, 10),
        ),
        _createMockTask(
          id: 'task-2',
          tarefa: 'Inspeção Termográfica SE Norte',
          dataInicio: DateTime(2026, 9, 5),
          dataFim: DateTime(2026, 9, 15),
        ),
      ];

      await tester.pumpWidget(
        _buildTestApp(
          GanttChart(
            tasks: tasks,
            startDate: DateTime(2026, 9, 1),
            endDate: DateTime(2026, 9, 30),
            scale: GanttScale.daily,
            scrollController: scrollController,
            horizontalController: horizontalController,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(GanttChart), findsOneWidget);

      scrollController.dispose();
      horizontalController.dispose();
    });

    testWidgets('3. Escala semanal e mensal renderizam corretamente', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      final scrollController = ScrollController();
      final horizontalController = ScrollController();

      final tasks = [
        _createMockTask(
          id: 'task-1',
          tarefa: 'Revisão Geral Anual',
          dataInicio: DateTime(2026, 9, 1),
          dataFim: DateTime(2026, 9, 30),
        ),
      ];

      // Teste Escala Semanal
      await tester.pumpWidget(
        _buildTestApp(
          GanttChart(
            tasks: tasks,
            startDate: DateTime(2026, 9, 1),
            endDate: DateTime(2026, 10, 31),
            scale: GanttScale.weekly,
            scrollController: scrollController,
            horizontalController: horizontalController,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GanttChart), findsOneWidget);

      // Teste Escala Mensal
      await tester.pumpWidget(
        _buildTestApp(
          GanttChart(
            tasks: tasks,
            startDate: DateTime(2026, 1, 1),
            endDate: DateTime(2026, 12, 31),
            scale: GanttScale.monthly,
            scrollController: scrollController,
            horizontalController: horizontalController,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GanttChart), findsOneWidget);

      scrollController.dispose();
      horizontalController.dispose();
    });

    testWidgets('4. Contrato Geométrico e Constantes Protegidas', (tester) async {
      // Validar constantes geométricas protegidas
      expect(Responsive.kActivitiesHeaderTopHeight, equals(25.0));
      expect(Responsive.kActivitiesHeaderRowHeight, equals(50.0));
    });

    testWidgets('5. Suporte a Temas (Light, Dark, AXIA)', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      final scrollController = ScrollController();
      final horizontalController = ScrollController();

      final tasks = [
        _createMockTask(
          id: 'task-theme',
          tarefa: 'Teste de Temas Gantt',
        ),
      ];

      // Light Theme
      await tester.pumpWidget(
        _buildTestApp(
          GanttChart(
            tasks: tasks,
            startDate: DateTime(2026, 9, 1),
            endDate: DateTime(2026, 9, 15),
            scrollController: scrollController,
            horizontalController: horizontalController,
          ),
          theme: TaskFlowTheme.light(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GanttChart), findsOneWidget);

      // Dark Theme
      await tester.pumpWidget(
        _buildTestApp(
          GanttChart(
            tasks: tasks,
            startDate: DateTime(2026, 9, 1),
            endDate: DateTime(2026, 9, 15),
            scrollController: scrollController,
            horizontalController: horizontalController,
          ),
          theme: TaskFlowTheme.dark(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GanttChart), findsOneWidget);

      // AXIA Theme
      await tester.pumpWidget(
        _buildTestApp(
          GanttChart(
            tasks: tasks,
            startDate: DateTime(2026, 9, 1),
            endDate: DateTime(2026, 9, 15),
            scrollController: scrollController,
            horizontalController: horizontalController,
          ),
          theme: TaskFlowTheme.axia(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GanttChart), findsOneWidget);

      scrollController.dispose();
      horizontalController.dispose();
    });

    testWidgets('6. Responsividade em diferentes viewports (Mobile, Tablet, Desktop)', (tester) async {
      final tasks = [
        _createMockTask(
          id: 'task-resp',
          tarefa: 'Teste Responsivo Gantt',
        ),
      ];

      // Mobile 390px
      await tester.binding.setSurfaceSize(const Size(390, 844));
      final scMobile = ScrollController();
      final hcMobile = ScrollController();
      await tester.pumpWidget(
        _buildTestApp(
          GanttChart(
            tasks: tasks,
            startDate: DateTime(2026, 9, 1),
            endDate: DateTime(2026, 9, 15),
            scrollController: scMobile,
            horizontalController: hcMobile,
          ),
          width: 390,
          height: 844,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GanttChart), findsOneWidget);
      scMobile.dispose();
      hcMobile.dispose();

      // Tablet 768px
      await tester.binding.setSurfaceSize(const Size(768, 1024));
      final scTablet = ScrollController();
      final hcTablet = ScrollController();
      await tester.pumpWidget(
        _buildTestApp(
          GanttChart(
            tasks: tasks,
            startDate: DateTime(2026, 9, 1),
            endDate: DateTime(2026, 9, 15),
            scrollController: scTablet,
            horizontalController: hcTablet,
          ),
          width: 768,
          height: 1024,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GanttChart), findsOneWidget);
      scTablet.dispose();
      hcTablet.dispose();

      // Desktop 1280px
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      final scDesktop = ScrollController();
      final hcDesktop = ScrollController();
      await tester.pumpWidget(
        _buildTestApp(
          GanttChart(
            tasks: tasks,
            startDate: DateTime(2026, 9, 1),
            endDate: DateTime(2026, 9, 15),
            scrollController: scDesktop,
            horizontalController: hcDesktop,
          ),
          width: 1280,
          height: 800,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GanttChart), findsOneWidget);
      scDesktop.dispose();
      hcDesktop.dispose();
    });
  });

  group('GanttChart — UI-ATIV-003 Escala de Texto, Detalhes e Navegação', () {
    testWidgets(
      '7. Matriz 4/4 (1440×900 100%, 768×900 160%, 390×844 160%, 320×640 200%) sem overflow preservando TextScaler e semântica',
      (tester) async {
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final semantics = tester.ensureSemantics();
        try {

        const fullTaskName =
            'Manutenção Preventiva de Disjuntor 230kV Bay 04';
        const locations = ['Subestação Norte', 'Pátio 230kV'];
        const fullLocationText = 'Subestação Norte, Pátio 230kV';

        final tasks = [
          _createMockTask(
            id: 'task-scale-matrix',
            tarefa: fullTaskName,
            locais: locations,
            dataInicio: DateTime(2026, 9, 1),
            dataFim: DateTime(2026, 9, 10),
            dataAtualizacao: DateTime(2026, 9, 1),
          ),
        ];

        final scenarios = <({
          String label,
          Size size,
          double scale,
          bool expectTwoLines,
        })>[
          (
            label: '1440×900 texto 100%',
            size: const Size(1440, 900),
            scale: 1.0,
            expectTwoLines: true,
          ),
          (
            label: '768×900 texto 160%',
            size: const Size(768, 900),
            scale: 1.6,
            expectTwoLines: false,
          ),
          (
            label: '390×844 texto 160%',
            size: const Size(390, 844),
            scale: 1.6,
            expectTwoLines: false,
          ),
          (
            label: '320×640 texto 200%',
            size: const Size(320, 640),
            scale: 2.0,
            expectTwoLines: false,
          ),
        ];

        for (final scenario in scenarios) {
          await tester.binding.setSurfaceSize(scenario.size);
          final sc = ScrollController();
          final hc = ScrollController();

          await tester.pumpWidget(
            _buildTestApp(
              GanttChart(
                tasks: tasks,
                startDate: DateTime(2026, 9, 1),
                endDate: DateTime(2026, 9, 30),
                scale: GanttScale.daily,
                scrollController: sc,
                horizontalController: hc,
              ),
              theme: TaskFlowTheme.light(),
              width: scenario.size.width,
              height: scenario.size.height,
              textScaleFactor: scenario.scale,
              defaultTextStyleOverride: const TextStyle(height: 1.43),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            tester.takeException(),
            isNull,
            reason: 'Não deve haver overflow em ${scenario.label}',
          );

          final taskTextFinder = find.textContaining('Manutenção Preventiva');
          expect(
            taskTextFinder,
            findsOneWidget,
            reason: 'Tarefa deve permanecer visível em ${scenario.label}',
          );

          // Verifica que a escala de texto real não foi reduzida na barra.
          final taskElement = tester.element(taskTextFinder);
          expect(
            MediaQuery.textScalerOf(taskElement).scale(11.0),
            closeTo(11.0 * scenario.scale, 0.01),
            reason: 'TextScaler real deve ser preservado em ${scenario.label}',
          );

          final locationTextFinder = find.textContaining('Subestação Norte');
          if (scenario.expectTwoLines) {
            expect(
              locationTextFinder,
              findsOneWidget,
              reason:
                  'Duas linhas (local + tarefa) devem ser mantidas quando cabem em ${scenario.label}',
            );
          } else {
            expect(
              locationTextFinder,
              findsNothing,
              reason:
                  'Quando duas linhas não cabem em 46px (${scenario.label}), prioriza apenas a tarefa visível',
            );
          }

          // Nome completo da tarefa e local sempre acessíveis via semântica.
          expect(
            find.bySemanticsLabel(RegExp(RegExp.escape(fullTaskName))),
            findsOneWidget,
            reason:
                'Nome completo da tarefa deve constar na semântica em ${scenario.label}',
          );
          expect(
            find.bySemanticsLabel(RegExp(RegExp.escape(fullLocationText))),
            findsOneWidget,
            reason:
                'Local completo deve constar na semântica em ${scenario.label}',
          );

          // Constantes compartilhadas de cabeçalho preservadas.
          expect(Responsive.kActivitiesHeaderTopHeight, equals(25.0));
          expect(Responsive.kActivitiesHeaderRowHeight, equals(50.0));

          sc.dispose();
          hc.dispose();
        }
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets(
      '8. Ver Detalhes e Fechar via gesto existente a 200% em 320×640 empilha rótulos e evita overflow',
      (tester) async {
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.binding.setSurfaceSize(const Size(320, 640));

        const fullTaskName =
            'Manutenção Preventiva de Disjuntor 230kV Bay 04';
        const fullLocationText = 'Subestação Norte, Pátio 230kV';

        final sc = ScrollController();
        final hc = ScrollController();
        addTearDown(() {
          sc.dispose();
          hc.dispose();
        });

        await tester.pumpWidget(
          _buildTestApp(
            GanttChart(
              tasks: [
                _createMockTask(
                  id: 'task-details-200',
                  tarefa: fullTaskName,
                  locais: const ['Subestação Norte', 'Pátio 230kV'],
                  dataInicio: DateTime(2026, 9, 1),
                  dataFim: DateTime(2026, 9, 10),
                  dataAtualizacao: DateTime(2026, 9, 1),
                ),
              ],
              startDate: DateTime(2026, 9, 1),
              endDate: DateTime(2026, 9, 30),
              scale: GanttScale.daily,
              scrollController: sc,
              horizontalController: hc,
            ),
            theme: TaskFlowTheme.light(),
            width: 320,
            height: 640,
            textScaleFactor: 2.0,
            defaultTextStyleOverride: const TextStyle(height: 1.43),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Abre menu contextual via gesto existente (longPress na barra).
        await tester.longPress(find.textContaining('Manutenção Preventiva'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Ver Detalhes'), findsOneWidget);

        // Abre diálogo Ver Detalhes.
        await tester.tap(find.text('Ver Detalhes'));
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final dialogFinder = find.byType(AlertDialog);
        expect(dialogFinder, findsOneWidget);

        final tarefaLabelFinder = find.descendant(
          of: dialogFinder,
          matching: find.text('Tarefa:'),
        );
        final tarefaValueFinder = find.descendant(
          of: dialogFinder,
          matching: find.text(fullTaskName),
        );
        final localLabelFinder = find.descendant(
          of: dialogFinder,
          matching: find.text('Local:'),
        );
        final localValueFinder = find.descendant(
          of: dialogFinder,
          matching: find.text(fullLocationText),
        );
        final duracaoLabelFinder = find.descendant(
          of: dialogFinder,
          matching: find.text('Duração:'),
        );
        final duracaoValueFinder = find.descendant(
          of: dialogFinder,
          matching: find.text('10 dias'),
        );

        expect(tarefaLabelFinder, findsOneWidget);
        expect(tarefaValueFinder, findsOneWidget);
        expect(localLabelFinder, findsOneWidget);
        expect(localValueFinder, findsOneWidget);
        expect(duracaoLabelFinder, findsOneWidget);
        expect(duracaoValueFinder, findsOneWidget);

        // Em diálogo estreito a 200%, rótulos e valores ficam empilhados.
        expect(
          tester.getRect(tarefaValueFinder).top,
          greaterThanOrEqualTo(tester.getRect(tarefaLabelFinder).bottom),
        );
        expect(
          tester.getRect(duracaoValueFinder).top,
          greaterThanOrEqualTo(tester.getRect(duracaoLabelFinder).bottom),
        );

        // Fecha o diálogo sem erros.
        await tester.tap(
          find.descendant(
            of: dialogFinder,
            matching: find.widgetWithText(TextButton, 'Fechar'),
          ),
        );
        await tester.pumpAndSettle();
        expect(dialogFinder, findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '9. Alternar escala, usar atalho Mês anterior e rolar lateralmente alcança datas seguintes',
      (tester) async {
        addTearDown(() => tester.binding.setSurfaceSize(null));
        const viewportWidth = 480.0;
        const viewportHeight = 844.0;
        await tester.binding.setSurfaceSize(
          const Size(viewportWidth, viewportHeight),
        );

        final sc = ScrollController();
        final hc = ScrollController();
        addTearDown(() {
          sc.dispose();
          hc.dispose();
        });

        var currentScale = GanttScale.daily;
        var currentStart = DateTime(2026, 9, 1);
        var currentEnd = DateTime(2026, 9, 30);

        final tasks = [
          _createMockTask(
            id: 'task-nav',
            tarefa: 'Inspeção de Transformador',
            locais: const ['Subestação Leste'],
            dataInicio: DateTime(2026, 8, 20),
            dataFim: DateTime(2026, 9, 12),
            dataAtualizacao: DateTime(2026, 9, 1),
          ),
        ];

        await tester.pumpWidget(
          _buildTestApp(
            StatefulBuilder(
              builder: (context, setState) {
                return Column(
                  children: [
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        TextButton(
                          onPressed: () => setState(
                            () => currentScale = GanttScale.weekly,
                          ),
                          child: const Text('Escala Semanal'),
                        ),
                        TextButton(
                          onPressed: () => setState(
                            () => currentScale = GanttScale.monthly,
                          ),
                          child: const Text('Escala Mensal'),
                        ),
                        TextButton(
                          onPressed: () => setState(
                            () => currentScale = GanttScale.daily,
                          ),
                          child: const Text('Escala Diária'),
                        ),
                        TextButton(
                          onPressed: () async {
                            final range = await showTFPeriodoPicker(
                              context: context,
                              initialDateRange: DateTimeRange(
                                start: currentStart,
                                end: currentEnd,
                              ),
                              clock: () => DateTime(2026, 9, 15),
                            );
                            if (range != null) {
                              setState(() {
                                currentStart = range.start;
                                currentEnd = range.end;
                              });
                            }
                          },
                          child: const Text('Período'),
                        ),
                      ],
                    ),
                    Expanded(
                      child: GanttChart(
                        tasks: tasks,
                        startDate: currentStart,
                        endDate: currentEnd,
                        scale: currentScale,
                        scrollController: sc,
                        horizontalController: hc,
                      ),
                    ),
                  ],
                );
              },
            ),
            theme: TaskFlowTheme.light(),
            width: viewportWidth,
            height: viewportHeight,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Setembro 2026'), findsOneWidget);
        expect(find.text('01'), findsOneWidget);

        // Alterna para Semanal e comprova atualização dos períodos.
        await tester.tap(find.text('Escala Semanal'));
        await tester.pumpAndSettle();
        expect(find.text('07/09'), findsOneWidget);
        expect(find.text('01'), findsNothing);

        // Alterna para Mensal e comprova atualização dos períodos.
        await tester.tap(find.text('Escala Mensal'));
        await tester.pumpAndSettle();
        expect(find.text('Set 2026'), findsOneWidget);

        // Retorna para Diária e aplica o atalho Mês anterior no seletor de período.
        await tester.tap(find.text('Escala Diária'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Período'));
        await tester.pumpAndSettle();

        final mesAnteriorChip = find.widgetWithText(ActionChip, 'Mês anterior');
        expect(mesAnteriorChip, findsOneWidget);
        await tester.ensureVisible(mesAnteriorChip);
        await tester.tap(mesAnteriorChip);
        await tester.pumpAndSettle();

        // Período completo atualizado para Agosto 2026 (01 a 31).
        expect(find.text('Agosto 2026'), findsOneWidget);
        expect(find.text('Setembro 2026'), findsNothing);
        expect(find.text('01'), findsOneWidget);
        expect(find.text('31'), findsOneWidget);

        // Rolagem lateral alcança as datas seguintes (dia 31 entra na área visível).
        expect(hc.hasClients, isTrue);
        expect(hc.position.maxScrollExtent, greaterThan(0));
        expect(
          tester.getTopLeft(find.text('31')).dx,
          greaterThanOrEqualTo(viewportWidth),
        );

        hc.jumpTo(hc.position.maxScrollExtent);
        await tester.pumpAndSettle();

        final day31Left = tester.getTopLeft(find.text('31')).dx;
        expect(day31Left, greaterThanOrEqualTo(0));
        expect(day31Left, lessThan(viewportWidth));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '10. Cabeçalho semanal preserva alinhamento do eixo, fonte 11px e evita ícone de 30px cobrir o mês',
      (tester) async {
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final semantics = tester.ensureSemantics();
        try {

        // Caso A: mês inicia em x = 0 (Junho 2026 começa na segunda-feira 01/06) a 200%.
        await tester.binding.setSurfaceSize(const Size(320, 640));
        final scA = ScrollController();
        final hcA = ScrollController();
        addTearDown(() {
          scA.dispose();
          hcA.dispose();
        });

        await tester.pumpWidget(
          _buildTestApp(
            GanttChart(
              tasks: [
                _createMockTask(
                  id: 'task-weekly-jun',
                  tarefa: 'Revisão Semanal Junho',
                  dataInicio: DateTime(2026, 6, 1),
                  dataFim: DateTime(2026, 6, 14),
                ),
              ],
              startDate: DateTime(2026, 6, 1),
              endDate: DateTime(2026, 6, 30),
              scale: GanttScale.weekly,
              scrollController: scA,
              horizontalController: hcA,
            ),
            theme: TaskFlowTheme.light(),
            width: 320,
            height: 640,
            textScaleFactor: 2.0,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final handleRectA = tester.getRect(
          find
              .ancestor(
                of: find.byIcon(Icons.drag_handle),
                matching: find.byType(Container),
              )
              .first,
        );
        expect(handleRectA.width, closeTo(30.0, 0.01));

        final junhoTextFinder = find.text('Junho 2026');
        expect(junhoTextFinder, findsOneWidget);
        expect(
          tester.getRect(junhoTextFinder).left,
          greaterThanOrEqualTo(handleRectA.right),
        );
        expect(tester.widget<Text>(junhoTextFinder).style?.fontSize, equals(11.0));
        expect(find.bySemanticsLabel('Junho 2026'), findsOneWidget);
        expect(
          find.byWidgetPredicate(
            (w) => w is Tooltip && w.message == 'Junho 2026',
          ),
          findsOneWidget,
        );

        // Caso B: semana inicial cruza Agosto/Setembro 2026 a 160% — ícone de 30px
        // não cobre o início de Setembro 2026 e o eixo permanece alinhado.
        await tester.binding.setSurfaceSize(const Size(390, 844));
        final scB = ScrollController();
        final hcB = ScrollController();
        addTearDown(() {
          scB.dispose();
          hcB.dispose();
        });

        await tester.pumpWidget(
          _buildTestApp(
            GanttChart(
              tasks: [
                _createMockTask(
                  id: 'task-weekly-sep',
                  tarefa: 'Revisão Semanal Setembro',
                  dataInicio: DateTime(2026, 9, 1),
                  dataFim: DateTime(2026, 10, 15),
                ),
              ],
              startDate: DateTime(2026, 9, 1),
              endDate: DateTime(2026, 10, 31),
              scale: GanttScale.weekly,
              scrollController: scB,
              horizontalController: hcB,
            ),
            theme: TaskFlowTheme.light(),
            width: 390,
            height: 844,
            textScaleFactor: 1.6,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final handleRectB = tester.getRect(
          find
              .ancestor(
                of: find.byIcon(Icons.drag_handle),
                matching: find.byType(Container),
              )
              .first,
        );
        final setembroTextFinder = find.text('Setembro 2026');
        expect(setembroTextFinder, findsOneWidget);
        expect(
          tester.getRect(setembroTextFinder).left,
          greaterThanOrEqualTo(handleRectB.right),
        );
        expect(
          find.byWidgetPredicate(
            (w) => w is Tooltip && w.message == 'Agosto 2026',
          ),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel('Agosto 2026'), findsOneWidget);

        // Alinhamento do eixo: fim do grupo Setembro 2026 coincide com início de Outubro 2026 e coluna 05/10.
        final setHeaderRect = tester.getRect(
          find.byWidgetPredicate(
            (w) => w is Tooltip && w.message == 'Setembro 2026',
          ),
        );
        final outHeaderRect = tester.getRect(
          find.byWidgetPredicate(
            (w) => w is Tooltip && w.message == 'Outubro 2026',
          ),
        );
        final week0510CellRect = tester.getRect(
          find
              .ancestor(
                of: find.text('05/10'),
                matching: find.byType(Container),
              )
              .first,
        );
        expect(setHeaderRect.right, closeTo(outHeaderRect.left, 0.01));
        expect(outHeaderRect.left, closeTo(week0510CellRect.left, 0.01));
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets(
      '11. Preserva temas Escuro e AXIA a 200% sem overflow e mantém contrato de cor legado',
      (tester) async {
        addTearDown(() async {
          await tester.binding.setSurfaceSize(null);
          await ThemeService.saveTheme(AppTheme.light);
        });
        await tester.binding.setSurfaceSize(const Size(320, 640));

        final tasks = [
          _createMockTask(
            id: 'task-themes-200',
            tarefa: 'Inspeção de Relé de Proteção 230kV',
            locais: const ['Subestação Sul'],
            dataInicio: DateTime(2026, 9, 1),
            dataFim: DateTime(2026, 9, 10),
            dataAtualizacao: DateTime(2026, 9, 1),
          ),
        ];

        for (final entry in <(AppTheme, ThemeData)>[
          (AppTheme.dark, TaskFlowTheme.dark()),
          (AppTheme.axia, TaskFlowTheme.axia()),
        ]) {
          await ThemeService.saveTheme(entry.$1);
          final sc = ScrollController();
          final hc = ScrollController();

          await tester.pumpWidget(
            _buildTestApp(
              GanttChart(
                tasks: tasks,
                startDate: DateTime(2026, 9, 1),
                endDate: DateTime(2026, 9, 30),
                scale: GanttScale.daily,
                scrollController: sc,
                horizontalController: hc,
              ),
              theme: entry.$2,
              width: 320,
              height: 640,
              textScaleFactor: 2.0,
              defaultTextStyleOverride: const TextStyle(height: 1.43),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.textContaining('Inspeção de Relé'), findsOneWidget);
          expect(
            resolveGanttBarTextColor(
              backgroundColor: Colors.yellow,
              configuredTextColor: Colors.white,
              activeTheme: entry.$1,
            ),
            equals(Colors.white),
          );

          sc.dispose();
          hc.dispose();
        }
      },
    );
  });

  group('GanttChart — Legibilidade Semanal Exclusiva no Claro', () {
    setUpAll(() async {
      await loadRealTestFonts();
    });

    ({double paintedWidth, double singleLineHeight})
    expectCompleteSingleLineText(
      WidgetTester tester,
      Finder textFinder, {
      required String reason,
    }) {
      expect(textFinder, findsOneWidget, reason: reason);
      final renderParagraph = tester.renderObject<RenderParagraph>(textFinder);
      final fullPainter = TextPainter(
        text: renderParagraph.text,
        textDirection: renderParagraph.textDirection,
        textScaler: renderParagraph.textScaler,
        locale: renderParagraph.locale,
        textWidthBasis: renderParagraph.textWidthBasis,
        textHeightBehavior: renderParagraph.textHeightBehavior,
        maxLines: 1,
      )..layout(maxWidth: double.infinity);
      final fullWidth = fullPainter.width;
      final fullHeight = fullPainter.height;
      fullPainter.dispose();

      expect(
        renderParagraph.didExceedMaxLines,
        isFalse,
        reason: '$reason — texto não deve truncar com reticências',
      );
      expect(
        renderParagraph.size.width,
        greaterThanOrEqualTo(fullWidth - 0.5),
        reason: '$reason — largura renderizada deve comportar o texto completo',
      );
      expect(
        renderParagraph.size.height,
        lessThanOrEqualTo(fullHeight + 0.5),
        reason: '$reason — texto não deve quebrar em múltiplas linhas',
      );

      return (paintedWidth: fullWidth, singleLineHeight: fullHeight);
    }

    Rect expectWeeklyCellComplete(
      WidgetTester tester,
      String label, {
      required String scenarioLabel,
    }) {
      final textFinder = find.text(label);
      final metrics = expectCompleteSingleLineText(
        tester,
        textFinder,
        reason: 'Rótulo semanal "$label" em $scenarioLabel',
      );
      final cellFinder = find
          .ancestor(of: textFinder, matching: find.byType(Container))
          .first;
      final cellRect = tester.getRect(cellFinder);
      final textRect = tester.getRect(textFinder);

      expect(
        cellRect.width,
        greaterThan(kGanttMinPeriodWidth),
        reason:
            'Coluna semanal "$label" em $scenarioLabel deve superar os 20px legados',
      );
      expect(
        cellRect.width,
        greaterThanOrEqualTo(
          metrics.paintedWidth +
              (kGanttPeriodCellBorderWidth * 2) +
              kGanttPeriodCellLeftPadding -
              0.5,
        ),
        reason:
            'Coluna semanal "$label" em $scenarioLabel deve comportar largura pintada + bordas e padding',
      );
      expect(
        textRect.left,
        greaterThanOrEqualTo(
          cellRect.left +
              kGanttPeriodCellBorderWidth +
              kGanttPeriodCellLeftPadding -
              0.5,
        ),
        reason: 'Padding esquerdo da célula "$label" preservado em $scenarioLabel',
      );
      expect(
        textRect.right,
        lessThanOrEqualTo(cellRect.right - kGanttPeriodCellBorderWidth + 0.5),
        reason: 'Rótulo "$label" não pode invadir a borda direita em $scenarioLabel',
      );
      return cellRect;
    }

    testWidgets(
      '12. Escala semanal no Claro pinta rótulos completos (1ª, última e cruzando mês), cabeçalho inteiro e barra alinhada em 320×640/200% e 390×844/160%',
      (tester) async {
        addTearDown(() async {
          await tester.binding.setSurfaceSize(null);
          await ThemeService.saveTheme(AppTheme.light);
        });
        await ThemeService.saveTheme(AppTheme.light);

        final tasks = [
          _createMockTask(
            id: 'task-nov-two-weeks',
            tarefa: 'Manutenção Disjuntor 230kV Bay 04',
            locais: const ['Subestação Norte', 'Pátio 230kV'],
            dataInicio: DateTime(2026, 11, 2),
            dataFim: DateTime(2026, 11, 12),
            dataAtualizacao: DateTime(2026, 11, 1),
          ),
        ];

        final scenarios = <({String label, Size size, double scale})>[
          (
            label: '320×640 texto 200%',
            size: const Size(320, 640),
            scale: 2.0,
          ),
          (
            label: '390×844 texto 160%',
            size: const Size(390, 844),
            scale: 1.6,
          ),
        ];

        for (final scenario in scenarios) {
          await tester.binding.setSurfaceSize(scenario.size);
          final sc = ScrollController();
          final hc = ScrollController();
          addTearDown(() {
            sc.dispose();
            hc.dispose();
          });

          // Novembro 2026 (01/11 domingo a 30/11 segunda):
          // - 1ª semana: 26/10 (cruza Outubro/Novembro)
          // - semanas de Novembro: 02/11, 09/11, 16/11, 23/11
          // - última semana: 30/11 (cruza Novembro/Dezembro)
          await tester.pumpWidget(
            _buildTestApp(
              GanttChart(
                key: ValueKey('weekly_light_${scenario.label}'),
                tasks: tasks,
                startDate: DateTime(2026, 11, 1),
                endDate: DateTime(2026, 11, 30),
                scale: GanttScale.weekly,
                scrollController: sc,
                horizontalController: hc,
              ),
              theme: TaskFlowTheme.light(),
              width: scenario.size.width,
              height: scenario.size.height,
              textScaleFactor: scenario.scale,
              defaultTextStyleOverride: const TextStyle(height: 1.43),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            tester.takeException(),
            isNull,
            reason: 'Sem overflow na escala semanal em ${scenario.label}',
          );

          // Preserva TextScaler real e alturas compartilhadas.
          final week0211Element = tester.element(find.text('02/11'));
          expect(
            MediaQuery.textScalerOf(week0211Element).scale(11.0),
            closeTo(11.0 * scenario.scale, 0.01),
            reason: 'TextScaler real preservado em ${scenario.label}',
          );
          expect(Responsive.kActivitiesHeaderTopHeight, equals(25.0));
          expect(Responsive.kActivitiesHeaderRowHeight, equals(50.0));

          // Preserva ícone reservado de 30px no topo esquerdo.
          final handleRect = tester.getRect(
            find
                .ancestor(
                  of: find.byIcon(Icons.drag_handle),
                  matching: find.byType(Container),
                )
                .first,
          );
          expect(handleRect.width, closeTo(30.0, 0.01));

          // Valida pintura completa da 1ª semana (cruzando Out/Nov),
          // 1ª semana de Novembro e última semana (cruzando Nov/Dez).
          final firstWeekRect = expectWeeklyCellComplete(
            tester,
            '26/10',
            scenarioLabel: scenario.label,
          );
          final novStartWeekRect = expectWeeklyCellComplete(
            tester,
            '02/11',
            scenarioLabel: scenario.label,
          );
          final lastWeekRect = expectWeeklyCellComplete(
            tester,
            '30/11',
            scenarioLabel: scenario.label,
          );

          // Geometria única: todas as colunas compartilham a mesma largura.
          expect(novStartWeekRect.width, closeTo(firstWeekRect.width, 0.01));
          expect(lastWeekRect.width, closeTo(firstWeekRect.width, 0.01));
          expect(
            novStartWeekRect.left,
            closeTo(firstWeekRect.right, 0.01),
          );

          // Cabeçalho "Novembro 2026" pintado completo (não trunca para "Nove..."),
          // sem colidir com o ícone de 30px e alinhado à fronteira 26/10 -> 02/11.
          final novHeaderTextFinder = find.text('Novembro 2026');
          expectCompleteSingleLineText(
            tester,
            novHeaderTextFinder,
            reason: 'Cabeçalho "Novembro 2026" em ${scenario.label}',
          );
          expect(
            tester.getRect(novHeaderTextFinder).left,
            greaterThanOrEqualTo(handleRect.right),
          );

          final outHeaderRect = tester.getRect(
            find.byWidgetPredicate(
              (w) => w is Tooltip && w.message == 'Outubro 2026',
            ),
          );
          final novHeaderRect = tester.getRect(
            find.byWidgetPredicate(
              (w) => w is Tooltip && w.message == 'Novembro 2026',
            ),
          );
          expect(outHeaderRect.right, closeTo(novHeaderRect.left, 0.01));
          expect(novHeaderRect.left, closeTo(novStartWeekRect.left, 0.01));

          // Primeira barra de 2 semanas agora tem rótulo visível (>= 40px)
          // e permanece alinhada à geometria da coluna 02/11.
          final visibleBarTextFinder = find.textContaining('Manuten');
          expect(
            visibleBarTextFinder,
            findsOneWidget,
            reason:
                'Barra de 2 semanas deve exibir rótulo visível em ${scenario.label}',
          );
          final barRect = tester.getRect(visibleBarTextFinder);
          expect(barRect.left, greaterThanOrEqualTo(novStartWeekRect.left));

          // Rolagem horizontal alcança a última semana (30/11) dentro da viewport.
          expect(hc.hasClients, isTrue);
          if (hc.position.maxScrollExtent > 0) {
            hc.jumpTo(hc.position.maxScrollExtent);
            await tester.pumpAndSettle();
          }
          final scrolledLastWeekRect = tester.getRect(
            find
                .ancestor(
                  of: find.text('30/11'),
                  matching: find.byType(Container),
                )
                .first,
          );
          expect(
            scrolledLastWeekRect.left,
            greaterThanOrEqualTo(0.0),
            reason: 'Última semana 30/11 acessível na viewport em ${scenario.label}',
          );
          expect(
            scrolledLastWeekRect.right,
            lessThanOrEqualTo(scenario.size.width + 1.0),
            reason: 'Última semana 30/11 cabe inteira ao final da rolagem em ${scenario.label}',
          );
        }
      },
    );

    testWidgets(
      '13. Barra curta semanal mantém título e local completos acessíveis por semântica e por Ver Detalhes em 320×640/200% e 390×844/160%',
      (tester) async {
        addTearDown(() async {
          await tester.binding.setSurfaceSize(null);
          await ThemeService.saveTheme(AppTheme.light);
        });
        await ThemeService.saveTheme(AppTheme.light);

        const shortTaskName = 'Inspeção Termográfica Relé 500kV';
        const shortTaskLocations = ['Subestação Oeste', 'Bay 07'];
        const shortTaskLocationText = 'Subestação Oeste, Bay 07';

        final tasks = [
          _createMockTask(
            id: 'task-nov-short-1w',
            tarefa: shortTaskName,
            locais: shortTaskLocations,
            dataInicio: DateTime(2026, 11, 2),
            dataFim: DateTime(2026, 11, 5),
            dataAtualizacao: DateTime(2026, 11, 1),
          ),
        ];

        final scenarios = <({String label, Size size, double scale})>[
          (
            label: '320×640 texto 200%',
            size: const Size(320, 640),
            scale: 2.0,
          ),
          (
            label: '390×844 texto 160%',
            size: const Size(390, 844),
            scale: 1.6,
          ),
        ];

        final semantics = tester.ensureSemantics();
        try {
          for (final scenario in scenarios) {
            await tester.binding.setSurfaceSize(scenario.size);
            final sc = ScrollController();
            final hc = ScrollController();
            addTearDown(() {
              sc.dispose();
              hc.dispose();
            });

            await tester.pumpWidget(
              _buildTestApp(
                GanttChart(
                  key: ValueKey('weekly_short_bar_${scenario.label}'),
                  tasks: tasks,
                  startDate: DateTime(2026, 11, 1),
                  endDate: DateTime(2026, 11, 30),
                  scale: GanttScale.weekly,
                  scrollController: sc,
                  horizontalController: hc,
                ),
                theme: TaskFlowTheme.light(),
                width: scenario.size.width,
                height: scenario.size.height,
                textScaleFactor: scenario.scale,
                defaultTextStyleOverride: const TextStyle(height: 1.43),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Semântica sempre expõe título e local completos mesmo quando a barra
            // de 1 semana fica abaixo de 40px (sem texto pintado interno).
            final weekCellWidth = tester
                .getRect(
                  find
                      .ancestor(
                        of: find.text('02/11'),
                        matching: find.byType(Container),
                      )
                      .first,
                )
                .width;
            final singleWeekBarWidth = weekCellWidth * 0.5;
            if (singleWeekBarWidth < 40.0) {
              expect(
                find.textContaining('Inspeção Termográfica'),
                findsNothing,
                reason:
                    'Barra curta (< 40px) omite rótulo interno em ${scenario.label}',
              );
            }

            final semanticBarFinder = find.bySemanticsLabel(
              RegExp(RegExp.escape(shortTaskName)),
            );
            expect(
              semanticBarFinder,
              findsOneWidget,
              reason: 'Título completo exposto por semântica em ${scenario.label}',
            );
            expect(
              find.bySemanticsLabel(
                RegExp(RegExp.escape(shortTaskLocationText)),
              ),
              findsOneWidget,
              reason: 'Local completo exposto por semântica em ${scenario.label}',
            );

            // Acesso completo por Ver Detalhes via longPress na barra curta.
            await tester.longPress(semanticBarFinder);
            await tester.pumpAndSettle();
            expect(find.text('Ver Detalhes'), findsOneWidget);

            await tester.tap(find.text('Ver Detalhes'));
            await tester.pump(const Duration(milliseconds: 200));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            final dialogFinder = find.byType(AlertDialog);
            expect(dialogFinder, findsOneWidget);
            expect(
              find.descendant(
                of: dialogFinder,
                matching: find.text(shortTaskName),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: dialogFinder,
                matching: find.text(shortTaskLocationText),
              ),
              findsOneWidget,
            );

            await tester.tap(
              find.descendant(
                of: dialogFinder,
                matching: find.widgetWithText(TextButton, 'Fechar'),
              ),
            );
            await tester.pumpAndSettle();
            expect(dialogFinder, findsNothing);
            expect(tester.takeException(), isNull);
          }
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets(
      '14. Exclusividade no Claro semanal: preserva Escuro/AXIA, outros modos e contrato único de periodWidth',
      (tester) async {
        addTearDown(() async {
          await tester.binding.setSurfaceSize(null);
          await ThemeService.saveTheme(AppTheme.light);
        });
        await tester.binding.setSurfaceSize(const Size(320, 640));

        final tasks = [
          _createMockTask(
            id: 'task-exclusivity',
            tarefa: 'Inspeção Exclusividade Semanal',
            dataInicio: DateTime(2026, 11, 2),
            dataFim: DateTime(2026, 11, 12),
            dataAtualizacao: DateTime(2026, 11, 1),
          ),
        ];

        // 1) Escuro e AXIA na escala semanal mantêm 20px legados.
        for (final entry in <(AppTheme, ThemeData, String)>[
          (AppTheme.dark, TaskFlowTheme.dark(), 'Escuro'),
          (AppTheme.axia, TaskFlowTheme.axia(), 'AXIA'),
        ]) {
          await ThemeService.saveTheme(entry.$1);
          final sc = ScrollController();
          final hc = ScrollController();
          addTearDown(() {
            sc.dispose();
            hc.dispose();
          });

          await tester.pumpWidget(
            _buildTestApp(
              GanttChart(
                key: ValueKey('weekly_theme_${entry.$3}'),
                tasks: tasks,
                startDate: DateTime(2026, 11, 1),
                endDate: DateTime(2026, 11, 30),
                scale: GanttScale.weekly,
                scrollController: sc,
                horizontalController: hc,
              ),
              theme: entry.$2,
              width: 320,
              height: 640,
              textScaleFactor: 2.0,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final cellRect = tester.getRect(
            find
                .ancestor(
                  of: find.text('02/11'),
                  matching: find.byType(Container),
                )
                .first,
          );
          expect(
            cellRect.width,
            closeTo(kGanttMinPeriodWidth, 0.01),
            reason: 'Tema ${entry.$3} deve preservar largura legada de 20px',
          );
        }

        // 2) No Claro, outros modos (Diária e Mensal) mantêm cálculo legado de 20px.
        await ThemeService.saveTheme(AppTheme.light);
        for (final entry in <(GanttScale, String, DateTime, DateTime)>[
          (
            GanttScale.daily,
            '01',
            DateTime(2026, 11, 1),
            DateTime(2026, 11, 30),
          ),
          (
            GanttScale.monthly,
            'Nov 2026',
            DateTime(2026, 1, 1),
            DateTime(2026, 12, 31),
          ),
        ]) {
          final sc = ScrollController();
          final hc = ScrollController();
          addTearDown(() {
            sc.dispose();
            hc.dispose();
          });

          await tester.pumpWidget(
            _buildTestApp(
              GanttChart(
                key: ValueKey('light_other_scale_${entry.$1.name}'),
                tasks: tasks,
                startDate: entry.$3,
                endDate: entry.$4,
                scale: entry.$1,
                scrollController: sc,
                horizontalController: hc,
              ),
              theme: TaskFlowTheme.light(),
              width: 320,
              height: 640,
              textScaleFactor: 2.0,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final cellRect = tester.getRect(
            find
                .ancestor(
                  of: find.text(entry.$2),
                  matching: find.byType(Container),
                )
                .first,
          );
          expect(
            cellRect.width,
            closeTo(kGanttMinPeriodWidth, 0.01),
            reason: 'Modo ${entry.$1} no Claro deve preservar largura legada de 20px',
          );
        }

        // 3) Contrato direto de resolveGanttPeriodWidth (antes vs depois).
        expect(
          resolveGanttPeriodWidth(
            screenWidth: 320,
            desiredVisible: 12,
            scale: GanttScale.weekly,
            hasPeriods: true,
            isLightTheme: false,
            weeklyLabelMinWidth: 66.0,
          ),
          equals(20.0),
        );
        expect(
          resolveGanttPeriodWidth(
            screenWidth: 320,
            desiredVisible: 12,
            scale: GanttScale.weekly,
            hasPeriods: true,
            isLightTheme: true,
            weeklyLabelMinWidth: 66.0,
          ),
          equals(66.0),
        );
        // Largura desktop já suficiente (1440px -> 42px) permanece preservada.
        expect(
          resolveGanttPeriodWidth(
            screenWidth: 1440,
            desiredVisible: 12,
            scale: GanttScale.weekly,
            hasPeriods: true,
            isLightTheme: true,
            weeklyLabelMinWidth: 36.0,
          ),
          closeTo(42.0, 0.01),
        );
        // Rótulo acima de 80px não estoura clamp e mantém largura suficiente.
        expect(
          resolveGanttPeriodWidth(
            screenWidth: 320,
            desiredVisible: 12,
            scale: GanttScale.weekly,
            hasPeriods: true,
            isLightTheme: true,
            weeklyLabelMinWidth: 116.0,
          ),
          equals(116.0),
        );
      },
    );
  });
}
