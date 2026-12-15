import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/frota.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/utils/responsive.dart';
import 'package:task2026/widgets/common/activity_split_layout.dart';
import 'package:task2026/widgets/common/taskflow_calendar_marker_tooltip.dart';
import 'package:task2026/widgets/fleet_schedule_view.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('pt_BR');
  });

  List<DateTime> buildDays(DateTime start, int count) {
    return List<DateTime>.generate(
      count,
      (i) => DateTime(start.year, start.month, start.day + i),
    );
  }

  List<FleetTaskRow> buildSyntheticRows() {
    final start = DateTime(2026, 1, 30);
    final end = DateTime(2026, 2, 4);

    final mainTask = Task(
      id: 'fleet-task-01',
      status: 'PROG',
      regional: 'REGIONAL CENTRO-OESTE',
      divisao: 'DIVISÃO DE MANUTENÇÃO DE LINHAS E SUBESTAÇÕES DE ALTA TENSÃO',
      locais: const ['SE ARARAQUARA 500KV - SETOR NORTE EXPANSÃO'],
      tipo: 'MNT',
      tarefa:
          'Transporte de equipamentos pesados e apoio operacional de campo com caminhão munck',
      executor: 'EQUIPE CAMPO NORTE',
      frota: 'MUNCK PESADO 01 - ABC-1D23',
      coordenador: 'COORDENADOR OPERACIONAL FICTÍCIO',
      dataInicio: start,
      dataFim: end,
      ganttSegments: [
        GanttSegment(
          dataInicio: start,
          dataFim: end,
          label: 'SE ARARAQUARA 500KV',
          tipo: 'MNT',
          tipoPeriodo: 'EXECUCAO',
        ),
      ],
    );

    final secondTask = Task(
      id: 'fleet-task-02',
      status: 'ANDA',
      regional: 'REGIONAL SUL',
      divisao: 'DIVISÃO OPERAÇÃO',
      locais: const ['SE ITUMBIARA'],
      tipo: 'INS',
      tarefa: 'Apoio logístico para inspeção de relés',
      executor: 'TÉCNICO SINTÉTICO',
      frota: 'MUNCK PESADO 01 - ABC-1D23',
      coordenador: 'MARIA FICTÍCIA',
      dataInicio: DateTime(2026, 2, 1),
      dataFim: DateTime(2026, 2, 3),
    );

    final oficinaTask = Task(
      id: 'fleet-task-03',
      status: 'ANDA',
      regional: 'REGIONAL SUL',
      divisao: 'DIVISÃO MANUTENÇÃO',
      locais: const ['OFICINA CENTRAL'],
      tipo: 'OFICINA',
      tarefa: 'Revisão preventiva de freios e suspensão',
      executor: 'OFICINA CREDENCIADA',
      frota: 'PICKUP CAMPO 4X4 - XYZ-9K88',
      coordenador: 'CARLOS FICTÍCIO',
      dataInicio: DateTime(2026, 1, 31),
      dataFim: DateTime(2026, 2, 2),
    );

    final munckFrota = Frota(
      id: 'frota-01',
      nome: 'MUNCK PESADO 01 - UNIDADE REGIONAL EXPANSÃO',
      marca: 'MERCEDES-BENZ',
      tipoVeiculo: 'MUNCK',
      placa: 'ABC-1D23',
      propriedade: Frota.PROPRIO,
      regional: 'REGIONAL CENTRO-OESTE',
      divisao: 'DIVISÃO DE MANUTENÇÃO DE LINHAS E SUBESTAÇÕES',
      segmento: 'MANUTENÇÃO',
      ativo: true,
    );

    final pickupFrota = Frota(
      id: 'frota-02',
      nome: 'PICKUP CAMPO 4X4',
      marca: 'TOYOTA',
      tipoVeiculo: 'PICKUP',
      placa: 'XYZ-9K88',
      propriedade: Frota.LOCADO,
      regional: 'REGIONAL SUL',
      divisao: 'DMO.S',
      segmento: 'OPERAÇÃO',
      emManutencao: true,
      ativo: true,
    );

    final idleFrota = Frota(
      id: 'frota-03',
      nome: 'CARRO LEVE APOIO 07',
      marca: 'FIAT',
      tipoVeiculo: 'CARRO_LEVE',
      placa: 'QWE-4R56',
      propriedade: Frota.TERCEIRO,
      regional: 'REGIONAL NORTE',
      divisao: 'DMO.N',
      ativo: true,
    );

    return [
      FleetTaskRow(frota: munckFrota, tasks: [mainTask, secondTask]),
      FleetTaskRow(frota: pickupFrota, tasks: [oficinaTask]),
      FleetTaskRow(frota: idleFrota, tasks: const []),
    ];
  }

  Future<void> pumpViewport(
    WidgetTester tester, {
    required Size size,
    required double textScale,
    required ThemeData theme,
    required Widget child,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        themeAnimationDuration: Duration.zero,
        home: MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(body: child),
        ),
      ),
    );
    await tester.pump();
  }

  /// Composição real dos widgets públicos de apresentação Claro de [FleetScheduleView]
  /// usando apenas registros sintéticos e controladores explícitos.
  Widget buildClaroScheduleHarness({
    required List<FleetTaskRow> rows,
    required List<DateTime> days,
    required ScrollController mainHorizController,
    required ScrollController tableHorizController,
    required ScrollController tableVertController,
    required ScrollController ganttMonthController,
    required ScrollController ganttHorizController,
    required ScrollController ganttVertController,
    String ganttFitMode = 'standard',
    bool isRefreshing = false,
    bool showOnlyLocalText = true,
    bool showSegmentTexts = true,
    double? preferredTableWidth,
    Set<String> conflictFrotaIds = const {'frota-01'},
    Set<String> oficinaFrotaIds = const {'frota-02'},
    ValueChanged<String>? onSelectFitMode,
    VoidCallback? onRefresh,
    VoidCallback? onToggleOnlyLocalText,
    VoidCallback? onToggleSegmentTexts,
    void Function(FleetTaskRow)? onShowTasks,
    void Function(Frota)? onShowDetails,
  }) {
    return Builder(
      builder: (context) {
        final isCompact =
            Responsive.isMobile(context) || Responsive.isTablet(context);
        final columnWidths = FleetScheduleLightPresentation.columnWidths(
          context,
          isCompact: isCompact,
        );
        final monthHeaderHeight =
            FleetScheduleLightPresentation.monthHeaderHeight(context);
        final dayHeaderHeight =
            FleetScheduleLightPresentation.dayHeaderHeight(context);
        final rowHeight = FleetScheduleLightPresentation.rowHeight(context);
        final colors = context.tfColors;

        Widget buildTableBody() {
          if (rows.isEmpty) {
            return const FleetScheduleEmptyState();
          }
          return ListView.builder(
            controller: tableVertController,
            padding: EdgeInsets.zero,
            itemCount: rows.length,
            itemExtent: rowHeight,
            itemBuilder: (context, index) {
              final row = rows[index];
              return FleetScheduleTableRow(
                row: row,
                columnWidths: columnWidths,
                hasConflict: conflictFrotaIds.contains(row.frota.id),
                hasOficinaToday: oficinaFrotaIds.contains(row.frota.id),
                onShowTasks: () => onShowTasks?.call(row),
                onShowDetails: () => onShowDetails?.call(row.frota),
              );
            },
          );
        }

        Widget buildGanttBody(double dayWidth) {
          final totalWidth = days.length * dayWidth;
          return ListView.builder(
            controller: ganttVertController,
            padding: EdgeInsets.zero,
            itemCount: rows.length,
            itemExtent: rowHeight,
            itemBuilder: (context, index) {
              final row = rows[index];
              return Container(
                width: totalWidth,
                height: rowHeight,
                color: row.tasks.isEmpty ? colors.background : colors.surface,
              );
            },
          );
        }

        if (isCompact) {
          final tableWidth = columnWidths.total;
          return LayoutBuilder(
            builder: (context, constraints) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FleetScheduleCompactToolbar(
                    fleetCount: rows.length,
                    ganttFitMode: ganttFitMode,
                    isRefreshing: isRefreshing,
                    showOnlyLocalText: showOnlyLocalText,
                    showSegmentTexts: showSegmentTexts,
                    onSelectFitMode: onSelectFitMode ?? (_) {},
                    onRefresh: onRefresh ?? () {},
                    onToggleOnlyLocalText: onToggleOnlyLocalText ?? () {},
                    onToggleSegmentTexts: onToggleSegmentTexts ?? () {},
                  ),
                  Expanded(
                    child: rows.isEmpty
                        ? const FleetScheduleEmptyState()
                        : LayoutBuilder(
                            builder: (context, bodyConstraints) {
                              final bodyHeight = bodyConstraints.maxHeight;
                              final viewportWidth = bodyConstraints.maxWidth;
                              final dayWidth = FleetScheduleLightPresentation
                                  .compactDayWidth(
                                context,
                                fitMode: ganttFitMode,
                                daysCount: days.length,
                                viewportWidth: viewportWidth,
                              );
                              final ganttWidth =
                                  (days.isEmpty ? 1 : days.length) * dayWidth;

                              return Scrollbar(
                                controller: mainHorizController,
                                thumbVisibility: true,
                                thickness: 8,
                                radius: const Radius.circular(4),
                                child: SingleChildScrollView(
                                  key: FleetScheduleLightPresentation
                                      .mainHorizontalScrollKey,
                                  controller: mainHorizController,
                                  scrollDirection: Axis.horizontal,
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  child: SizedBox(
                                    width: tableWidth + ganttWidth,
                                    height: bodyHeight,
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        DecoratedBox(
                                          position:
                                              DecorationPosition.foreground,
                                          decoration: BoxDecoration(
                                            border: Border(
                                              right: BorderSide(
                                                color: colors.borderDefault,
                                                width: 1,
                                              ),
                                            ),
                                          ),
                                          child: SizedBox(
                                            width: tableWidth,
                                            height: bodyHeight,
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: [
                                                Container(
                                                  height: monthHeaderHeight,
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 10,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        colors.surfaceSecondary,
                                                    border: Border(
                                                      bottom: BorderSide(
                                                        color: colors
                                                            .borderDefault,
                                                        width: 1,
                                                      ),
                                                    ),
                                                  ),
                                                  alignment:
                                                      Alignment.centerLeft,
                                                  child: Text(
                                                    'TABELA DE FROTAS',
                                                    style: TextStyle(
                                                      fontSize: 10.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color:
                                                          colors.textSecondary,
                                                    ),
                                                    maxLines: 1,
                                                    softWrap: false,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                FleetScheduleHeaderBar(
                                                  height: dayHeaderHeight,
                                                  columnWidths: columnWidths,
                                                ),
                                                Expanded(
                                                  child: buildTableBody(),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: ganttWidth,
                                          height: bodyHeight,
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              FleetScheduleMonthHeaderStrip(
                                                days: days,
                                                dayWidth: dayWidth,
                                                height: monthHeaderHeight,
                                                needsScroll: false,
                                              ),
                                              FleetScheduleDayHeaderStrip(
                                                days: days,
                                                dayWidth: dayWidth,
                                                height: dayHeaderHeight,
                                                todayOffset: dayWidth * 2,
                                                canvasWidth: ganttWidth,
                                                holidayColorForDay: (d) =>
                                                    d.day == 1
                                                        ? Colors.purple[100]
                                                        : null,
                                                holidayMarkerForDay: (d) =>
                                                    d.day == 1
                                                        ? CalendarMarkerData(
                                                            title:
                                                                'Feriado Sintético',
                                                            type: MarkerType
                                                                .nationalHoliday,
                                                            date: d,
                                                            observation:
                                                                'Dia não útil',
                                                          )
                                                        : null,
                                              ),
                                              Expanded(
                                                child: buildGanttBody(dayWidth),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          );
        }

        // Desktop split
        return LayoutBuilder(
          builder: (context, constraints) {
            const dividerW = 6.0;
            final available =
                (constraints.maxWidth - dividerW).clamp(400.0, 10000.0);
            final tableWidth = ActivitySplitLayout.resolve(
              available: available,
              fullTable: columnWidths.total,
              preferred: preferredTableWidth,
            );
            final ganttWidth = (available - tableWidth)
                .clamp(ActivitySplitLayout.minGantt, available);
            final safeDaysCount = days.isEmpty ? 1 : days.length;
            final dayWidth =
                ((ganttWidth - 16) / safeDaysCount).clamp(22.0, 100.0);
            final totalGanttWidth = days.length * dayWidth;
            final canvasWidth =
                totalGanttWidth > ganttWidth ? totalGanttWidth : ganttWidth;
            final ganttNeedsScroll = totalGanttWidth > ganttWidth;
            final tableNeedsScroll = tableWidth < columnWidths.total;

            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: tableWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        height: monthHeaderHeight,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: colors.surfaceSecondary,
                          border: Border(
                            bottom: BorderSide(
                              color: colors.borderDefault,
                              width: 1,
                            ),
                          ),
                        ),
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'FROTA',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, bodyConstraints) {
                            final tableContent = SizedBox(
                              width: tableNeedsScroll
                                  ? columnWidths.total
                                  : tableWidth,
                              height: bodyConstraints.maxHeight,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  FleetScheduleHeaderBar(
                                    height: dayHeaderHeight,
                                    columnWidths: columnWidths,
                                  ),
                                  Expanded(child: buildTableBody()),
                                ],
                              ),
                            );
                            if (tableNeedsScroll) {
                              return Scrollbar(
                                controller: tableHorizController,
                                thumbVisibility: true,
                                thickness: 8,
                                radius: const Radius.circular(4),
                                child: SingleChildScrollView(
                                  key: FleetScheduleLightPresentation
                                      .tableHorizontalScrollKey,
                                  controller: tableHorizController,
                                  scrollDirection: Axis.horizontal,
                                  physics: const ClampingScrollPhysics(),
                                  child: tableContent,
                                ),
                              );
                            }
                            return tableContent;
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                Container(width: dividerW, color: colors.borderDefault),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FleetScheduleMonthHeaderStrip(
                        days: days,
                        dayWidth: dayWidth,
                        height: monthHeaderHeight,
                        horizontalScrollController: ganttMonthController,
                        needsScroll: ganttNeedsScroll,
                        trailingCommands: Container(
                          key: FleetScheduleLightPresentation
                              .desktopGanttCommandClusterKey,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            color: colors.surfaceSecondary,
                            border: Border(
                              left: BorderSide(
                                color: colors.borderDefault,
                                width: 1,
                              ),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: FleetScheduleCommandCluster(
                            ganttFitMode: ganttFitMode,
                            isRefreshing: isRefreshing,
                            showOnlyLocalText: showOnlyLocalText,
                            showSegmentTexts: showSegmentTexts,
                            onSelectFitMode: onSelectFitMode ?? (_) {},
                            onRefresh: onRefresh ?? () {},
                            onToggleOnlyLocalText:
                                onToggleOnlyLocalText ?? () {},
                            onToggleSegmentTexts: onToggleSegmentTexts ?? () {},
                          ),
                        ),
                      ),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, bodyConstraints) {
                            return Scrollbar(
                              controller: ganttHorizController,
                              thumbVisibility: ganttNeedsScroll,
                              thickness: 8,
                              radius: const Radius.circular(4),
                              child: SingleChildScrollView(
                                controller: ganttHorizController,
                                scrollDirection: Axis.horizontal,
                                physics: ganttNeedsScroll
                                    ? const AlwaysScrollableScrollPhysics()
                                    : const NeverScrollableScrollPhysics(),
                                child: SizedBox(
                                  width: canvasWidth,
                                  height: bodyConstraints.maxHeight,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      FleetScheduleDayHeaderStrip(
                                        days: days,
                                        dayWidth: dayWidth,
                                        height: dayHeaderHeight,
                                        todayOffset: dayWidth * 2,
                                        canvasWidth: canvasWidth,
                                      ),
                                      Expanded(
                                        child: buildGanttBody(dayWidth),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  group('UI-FROTA-001#programacao-claro — Detecção exclusiva do tema Claro', () {
    testWidgets(
      'ativa apresentação Claro apenas no tema Claro e preserva Escuro e AXIA',
      (tester) async {
        bool? claroResult;
        bool? darkResult;
        bool? axiaResult;

        await pumpViewport(
          tester,
          size: const Size(1440, 900),
          textScale: 1.0,
          theme: TaskFlowTheme.light(),
          child: Builder(
            builder: (context) {
              claroResult = FleetScheduleLightPresentation.isClaroTheme(context);
              return const SizedBox.shrink();
            },
          ),
        );
        expect(claroResult, isTrue);

        await pumpViewport(
          tester,
          size: const Size(1440, 900),
          textScale: 1.0,
          theme: TaskFlowTheme.dark(),
          child: Builder(
            builder: (context) {
              darkResult = FleetScheduleLightPresentation.isClaroTheme(context);
              return const SizedBox.shrink();
            },
          ),
        );
        expect(darkResult, isFalse);

        await pumpViewport(
          tester,
          size: const Size(1440, 900),
          textScale: 1.0,
          theme: TaskFlowTheme.axia(),
          child: Builder(
            builder: (context) {
              axiaResult = FleetScheduleLightPresentation.isClaroTheme(context);
              return const SizedBox.shrink();
            },
          ),
        );
        expect(axiaResult, isFalse);
      },
    );
  });

  group('UI-FROTA-001#programacao-claro — Ganho de deslocamento em 320/200', () {
    testWidgets(
      'reduz deslocamento horizontal abaixo da linha de base de 690 px em 320x640 / 200%',
      (tester) async {
        final mainHoriz = ScrollController();
        final tableHoriz = ScrollController();
        final tableVert = ScrollController();
        final ganttMonth = ScrollController();
        final ganttHoriz = ScrollController();
        final ganttVert = ScrollController();
        addTearDown(() {
          mainHoriz.dispose();
          tableHoriz.dispose();
          tableVert.dispose();
          ganttMonth.dispose();
          ganttHoriz.dispose();
          ganttVert.dispose();
        });

        // Período de 9 dias: linha de base 9d5af11 = 740 + 9*30 - 320 = 690 px.
        final days = buildDays(DateTime(2026, 1, 30), 9);

        await pumpViewport(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          theme: TaskFlowTheme.light(),
          child: buildClaroScheduleHarness(
            rows: buildSyntheticRows(),
            days: days,
            mainHorizController: mainHoriz,
            tableHorizController: tableHoriz,
            tableVertController: tableVert,
            ganttMonthController: ganttMonth,
            ganttHorizController: ganttHoriz,
            ganttVertController: ganttVert,
          ),
        );

        expect(tester.takeException(), isNull);

        const baselineDisplacement9Days = 740.0 + (9 * 30.0) - 320.0;
        expect(baselineDisplacement9Days, 690.0);

        // Novo compacto Claro: tabela 580 px + 9 * 28 px = 832 px -> 512 px (-178 px)
        expect(mainHoriz.position.maxScrollExtent, 512.0);
        expect(
          mainHoriz.position.maxScrollExtent,
          lessThan(baselineDisplacement9Days),
        );

        mainHoriz.jumpTo(mainHoriz.position.maxScrollExtent);
        await tester.pump();
        expect(mainHoriz.offset, 512.0);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'mantém ganho de deslocamento em período mais longo (15 dias) e em modo compact',
      (tester) async {
        final mainHoriz = ScrollController();
        final tableHoriz = ScrollController();
        final tableVert = ScrollController();
        final ganttMonth = ScrollController();
        final ganttHoriz = ScrollController();
        final ganttVert = ScrollController();
        addTearDown(() {
          mainHoriz.dispose();
          tableHoriz.dispose();
          tableVert.dispose();
          ganttMonth.dispose();
          ganttHoriz.dispose();
          ganttVert.dispose();
        });

        final days = buildDays(DateTime(2026, 1, 30), 15);

        await pumpViewport(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          theme: TaskFlowTheme.light(),
          child: buildClaroScheduleHarness(
            rows: buildSyntheticRows(),
            days: days,
            ganttFitMode: 'compact',
            mainHorizController: mainHoriz,
            tableHorizController: tableHoriz,
            tableVertController: tableVert,
            ganttMonthController: ganttMonth,
            ganttHorizController: ganttHoriz,
            ganttVertController: ganttVert,
          ),
        );

        expect(tester.takeException(), isNull);
        const baseline15Days = 740.0 + (15 * 30.0) - 320.0;
        // 580 + 15 * 24 - 320 = 620 px (< 870 px baseline)
        expect(mainHoriz.position.maxScrollExtent, 620.0);
        expect(mainHoriz.position.maxScrollExtent, lessThan(baseline15Days));
      },
    );
  });

  group('UI-FROTA-001#programacao-claro — Auditoria nos 4 viewports', () {
    final viewportCases = [
      (
        name: '320x640 / 200%',
        size: const Size(320, 640),
        scale: 2.0,
        compact: true,
      ),
      (
        name: '390x844 / 160%',
        size: const Size(390, 844),
        scale: 1.6,
        compact: true,
      ),
      (
        name: '768x900 / 160%',
        size: const Size(768, 900),
        scale: 1.6,
        compact: true,
      ),
      (
        name: '1440x900 / 100%',
        size: const Size(1440, 900),
        scale: 1.0,
        compact: false,
      ),
    ];

    for (final vp in viewportCases) {
      testWidgets(
        'renderiza sem overflow em ${vp.name} com textos longos, conflito e oficina',
        (tester) async {
          final mainHoriz = ScrollController();
          final tableHoriz = ScrollController();
          final tableVert = ScrollController();
          final ganttMonth = ScrollController();
          final ganttHoriz = ScrollController();
          final ganttVert = ScrollController();
          addTearDown(() {
            mainHoriz.dispose();
            tableHoriz.dispose();
            tableVert.dispose();
            ganttMonth.dispose();
            ganttHoriz.dispose();
            ganttVert.dispose();
          });

          final rows = buildSyntheticRows();
          final days = buildDays(DateTime(2026, 1, 30), 14);

          await pumpViewport(
            tester,
            size: vp.size,
            textScale: vp.scale,
            theme: TaskFlowTheme.light(),
            child: buildClaroScheduleHarness(
              rows: rows,
              days: days,
              mainHorizController: mainHoriz,
              tableHorizController: tableHoriz,
              tableVertController: tableVert,
              ganttMonthController: ganttMonth,
              ganttHorizController: ganttHoriz,
              ganttVertController: ganttVert,
            ),
          );

          expect(tester.takeException(), isNull);

          for (final header in const [
            'REGIONAL',
            'DIVISÃO',
            'PROPRIEDADE',
            'TIPO',
            'PLACA',
            'TAREFAS',
            'NOME',
          ]) {
            expect(find.text(header), findsOneWidget);
          }

          expect(find.byTooltip('Ajuste temporal do Gantt'), findsOneWidget);
          expect(find.byTooltip('Atualizar dados'), findsOneWidget);
          expect(find.byTooltip('Mostrar local e tarefa'), findsOneWidget);
          expect(find.byTooltip('Ocultar textos'), findsOneWidget);

          expect(find.text('Janeiro 2026'), findsOneWidget);
          expect(find.text('Fevereiro 2026'), findsOneWidget);

          if (vp.compact) {
            final toolbarFinder =
                find.byKey(FleetScheduleLightPresentation.compactToolbarKey);
            expect(toolbarFinder, findsOneWidget);
            expect(
              tester.getRect(toolbarFinder).width,
              lessThanOrEqualTo(vp.size.width),
            );

            expect(
              find.byKey(
                FleetScheduleLightPresentation.mainHorizontalScrollKey,
              ),
              findsOneWidget,
            );

            final baselineDisplacement =
                740.0 + (days.length * 30.0) - vp.size.width;
            expect(mainHoriz.position.maxScrollExtent, greaterThan(0));
            expect(
              mainHoriz.position.maxScrollExtent,
              lessThan(baselineDisplacement),
            );

            mainHoriz.jumpTo(180);
            await tester.pump();
            expect(mainHoriz.offset, 180);
            expect(tester.takeException(), isNull);
          } else {
            final cmdFinder = find.byKey(
              FleetScheduleLightPresentation.desktopGanttCommandClusterKey,
            );
            expect(cmdFinder, findsOneWidget);
            final cmdRect = tester.getRect(cmdFinder);
            final monthScrollFinder = find.descendant(
              of: find.byType(FleetScheduleMonthHeaderStrip),
              matching: find.byType(SingleChildScrollView),
            );
            final monthScrollRect = tester.getRect(monthScrollFinder);
            expect(
              monthScrollRect.right,
              lessThanOrEqualTo(cmdRect.left + 0.5),
            );
          }
        },
      );
    }
  });

  group('UI-FROTA-001#programacao-claro — Comandos, rolagem e limites', () {
    testWidgets(
      'menu Ajuste temporal do Gantt preserva opções e callbacks no desktop',
      (tester) async {
        final mainHoriz = ScrollController();
        final tableHoriz = ScrollController();
        final tableVert = ScrollController();
        final ganttMonth = ScrollController();
        final ganttHoriz = ScrollController();
        final ganttVert = ScrollController();
        addTearDown(() {
          mainHoriz.dispose();
          tableHoriz.dispose();
          tableVert.dispose();
          ganttMonth.dispose();
          ganttHoriz.dispose();
          ganttVert.dispose();
        });

        String selectedFit = 'standard';
        int refreshCount = 0;

        await pumpViewport(
          tester,
          size: const Size(1440, 900),
          textScale: 1.0,
          theme: TaskFlowTheme.light(),
          child: StatefulBuilder(
            builder: (context, setState) {
              return buildClaroScheduleHarness(
                rows: buildSyntheticRows(),
                days: buildDays(DateTime(2026, 2, 1), 15),
                ganttFitMode: selectedFit,
                mainHorizController: mainHoriz,
                tableHorizController: tableHoriz,
                tableVertController: tableVert,
                ganttMonthController: ganttMonth,
                ganttHorizController: ganttHoriz,
                ganttVertController: ganttVert,
                onSelectFitMode: (mode) => setState(() => selectedFit = mode),
                onRefresh: () => setState(() => refreshCount++),
              );
            },
          ),
        );

        expect(tester.takeException(), isNull);

        await tester.tap(find.byTooltip('Ajuste temporal do Gantt'));
        await tester.pumpAndSettle();
        expect(find.text('Escala padrão'), findsOneWidget);
        expect(find.text('Ajustar período à tela'), findsOneWidget);
        expect(find.text('Visualização compacta'), findsOneWidget);
        expect(find.text('Visualização ampliada'), findsOneWidget);

        await tester.tap(find.text('Ajustar período à tela'));
        await tester.pumpAndSettle();
        expect(selectedFit, 'fit');

        await tester.tap(find.byTooltip('Atualizar dados'));
        await tester.pump();
        expect(refreshCount, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('comandos compactos preservam callbacks em 320x640 / 200%', (
      tester,
    ) async {
      String selectedFit = 'standard';
      int refreshCount = 0;
      bool onlyLocal = true;
      bool showTexts = true;

      await pumpViewport(
        tester,
        size: const Size(320, 640),
        textScale: 2.0,
        theme: TaskFlowTheme.light(),
        child: StatefulBuilder(
          builder: (context, setState) {
            return FleetScheduleCompactToolbar(
              fleetCount: 12,
              ganttFitMode: selectedFit,
              isRefreshing: false,
              showOnlyLocalText: onlyLocal,
              showSegmentTexts: showTexts,
              onSelectFitMode: (mode) => setState(() => selectedFit = mode),
              onRefresh: () => setState(() => refreshCount++),
              onToggleOnlyLocalText: () =>
                  setState(() => onlyLocal = !onlyLocal),
              onToggleSegmentTexts: () =>
                  setState(() => showTexts = !showTexts),
            );
          },
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('FROTA'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);

      await tester.tap(find.byTooltip('Atualizar dados'));
      await tester.pump();
      expect(refreshCount, 1);

      await tester.tap(find.byTooltip('Mostrar local e tarefa'));
      await tester.pump();
      expect(onlyLocal, isFalse);
      expect(find.byTooltip('Mostrar só local'), findsOneWidget);

      await tester.tap(find.byTooltip('Ocultar textos'));
      await tester.pump();
      expect(showTexts, isFalse);
      expect(find.byTooltip('Mostrar textos'), findsOneWidget);

      await tester.tap(find.byTooltip('Ajuste temporal do Gantt'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Visualização compacta'));
      await tester.pumpAndSettle();
      expect(selectedFit, 'compact');
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'linha da tabela preserva callbacks, tooltips, destaque de conflito e badge OFICINA sem overflow',
      (tester) async {
        final rows = buildSyntheticRows();
        final conflictRow = rows.first;
        int tasksTapped = 0;
        int detailsTapped = 0;

        await pumpViewport(
          tester,
          size: const Size(768, 900),
          textScale: 1.6,
          theme: TaskFlowTheme.light(),
          child: Builder(
            builder: (context) {
              final widths = FleetScheduleLightPresentation.columnWidths(
                context,
                isCompact: false,
              );
              return SizedBox(
                width: widths.total,
                height: FleetScheduleLightPresentation.rowHeight(context),
                child: FleetScheduleTableRow(
                  row: conflictRow,
                  columnWidths: widths,
                  hasConflict: true,
                  hasOficinaToday: true,
                  onShowTasks: () => tasksTapped++,
                  onShowDetails: () => detailsTapped++,
                ),
              );
            },
          ),
        );

        expect(tester.takeException(), isNull);

        await tester.tap(find.byTooltip('Ver atividades'));
        await tester.pump();
        expect(tasksTapped, 1);

        await tester.tap(find.byTooltip('Ver dados da frota'));
        await tester.pump();
        expect(detailsTapped, 1);

        expect(find.byTooltip(conflictRow.frota.nome), findsOneWidget);
        expect(find.byTooltip(conflictRow.frota.divisao!), findsOneWidget);

        final rowContainer = tester.widget<Container>(
          find
              .descendant(
                of: find.byType(FleetScheduleTableRow),
                matching: find.byType(Container),
              )
              .first,
        );
        final decoration = rowContainer.decoration! as BoxDecoration;
        expect(
          decoration.color,
          FleetScheduleLightPresentation.conflictRowBackground,
        );
      },
    );

    testWidgets(
      'permite rolagem horizontal da tabela no desktop quando split está estreito',
      (tester) async {
        final mainHoriz = ScrollController();
        final tableHoriz = ScrollController();
        final tableVert = ScrollController();
        final ganttMonth = ScrollController();
        final ganttHoriz = ScrollController();
        final ganttVert = ScrollController();
        addTearDown(() {
          mainHoriz.dispose();
          tableHoriz.dispose();
          tableVert.dispose();
          ganttMonth.dispose();
          ganttHoriz.dispose();
          ganttVert.dispose();
        });

        await pumpViewport(
          tester,
          size: const Size(1440, 900),
          textScale: 1.0,
          theme: TaskFlowTheme.light(),
          child: buildClaroScheduleHarness(
            rows: buildSyntheticRows(),
            days: buildDays(DateTime(2026, 2, 1), 15),
            preferredTableWidth: ActivitySplitLayout.minTable,
            mainHorizController: mainHoriz,
            tableHorizController: tableHoriz,
            tableVertController: tableVert,
            ganttMonthController: ganttMonth,
            ganttHorizController: ganttHoriz,
            ganttVertController: ganttVert,
          ),
        );

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(FleetScheduleLightPresentation.tableHorizontalScrollKey),
          findsOneWidget,
        );
        expect(tableHoriz.position.maxScrollExtent, greaterThan(0));
        tableHoriz.jumpTo(150);
        await tester.pump();
        expect(tableHoriz.offset, 150);
      },
    );

    testWidgets(
      'estado vazio mantém barra compacta e mensagem legível sem overflow em 320x640 / 200%',
      (tester) async {
        final mainHoriz = ScrollController();
        final tableHoriz = ScrollController();
        final tableVert = ScrollController();
        final ganttMonth = ScrollController();
        final ganttHoriz = ScrollController();
        final ganttVert = ScrollController();
        addTearDown(() {
          mainHoriz.dispose();
          tableHoriz.dispose();
          tableVert.dispose();
          ganttMonth.dispose();
          ganttHoriz.dispose();
          ganttVert.dispose();
        });

        await pumpViewport(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          theme: TaskFlowTheme.light(),
          child: buildClaroScheduleHarness(
            rows: const [],
            days: buildDays(DateTime(2026, 2, 1), 9),
            mainHorizController: mainHoriz,
            tableHorizController: tableHoriz,
            tableVertController: tableVert,
            ganttMonthController: ganttMonth,
            ganttHorizController: ganttHoriz,
            ganttVertController: ganttVert,
          ),
        );

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(FleetScheduleLightPresentation.emptyStateKey),
          findsOneWidget,
        );
        expect(find.text('Nenhuma frota encontrada'), findsOneWidget);
        expect(find.text('FROTA'), findsOneWidget);
      },
    );

    testWidgets(
      'modais de detalhes e tarefas preservam renderização Claro (compacto e desktop), Escuro e AXIA',
      (tester) async {
        final rows = buildSyntheticRows();
        final frota = rows.first.frota;
        final tasks = rows.first.tasks;

        final modalCases = [
          (theme: TaskFlowTheme.light(), size: const Size(320, 640), scale: 1.6),
          (theme: TaskFlowTheme.light(), size: const Size(1440, 900), scale: 1.0),
          (theme: TaskFlowTheme.dark(), size: const Size(1440, 900), scale: 1.0),
          (theme: TaskFlowTheme.axia(), size: const Size(1440, 900), scale: 1.0),
        ];

        for (final c in modalCases) {
          await pumpViewport(
            tester,
            size: c.size,
            textScale: c.scale,
            theme: c.theme,
            child: buildFleetDetailsModalForTesting(frota: frota),
          );
          expect(tester.takeException(), isNull);
          expect(find.text(frota.nome), findsOneWidget);

          await pumpViewport(
            tester,
            size: c.size,
            textScale: c.scale,
            theme: c.theme,
            child: buildFleetTasksModalForTesting(
              frota: frota,
              tasks: tasks,
              startDate: DateTime(2026, 1, 30),
              endDate: DateTime(2026, 2, 4),
            ),
          );
          expect(tester.takeException(), isNull);
          expect(find.text('Atividades de ${frota.nome}'), findsOneWidget);
        }
      },
    );
  });
}
