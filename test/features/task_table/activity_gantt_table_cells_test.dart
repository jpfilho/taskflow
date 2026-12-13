import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/warnings/warnings.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/models/task_table_column.dart';
import 'package:task2026/widgets/activity_gantt_view.dart'
    show ActivityGanttAlertasCell, ActivityGanttTaskTitleCell;
import 'package:task2026/widgets/common/activity_table_style.dart';
import 'package:task2026/widgets/task_table.dart'
    show TaskTableHierarchyTitle, TaskTableRowKind;

typedef _ThemeEntry = ({String name, ThemeData theme});

List<_ThemeEntry> _allThemes() => [
  (name: 'light', theme: TaskFlowTheme.light()),
  (name: 'dark', theme: TaskFlowTheme.dark()),
  (name: 'axia', theme: TaskFlowTheme.axia()),
];

const List<String> _representativeStatuses = ['PROG', 'ANDA', 'CONC', 'CANC'];

Color _fallbackStatusColor(String status) {
  return switch (status) {
    'PROG' => Colors.blue,
    'CONC' => Colors.green,
    'ANDA' => Colors.orange,
    _ => Colors.grey,
  };
}

Color _resolveRowSurface(BuildContext context, String status) {
  return ActivityTableStyle.statusRowBackground(
    context,
    status: status,
    statusColor: _fallbackStatusColor(status),
  );
}

double _contrastRatio(Color foreground, Color background) {
  final effectiveForeground = Color.alphaBlend(foreground, background);
  final l1 = effectiveForeground.computeLuminance();
  final l2 = background.computeLuminance();
  final lighter = l1 >= l2 ? l1 : l2;
  final darker = l1 >= l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}

Task _buildDeterministicTask({
  required String id,
  required String tarefa,
  String status = 'PROG',
  String? parentId,
  String executor = 'João Silva',
  String frota = 'Caminhão Munk 04 - ABC1D23',
  DateTime? dataInicio,
  DateTime? dataFim,
}) {
  return Task(
    id: id,
    parentId: parentId,
    status: status,
    regional: 'Regional Norte',
    divisao: 'Divisão Manutenção',
    tipo: 'MANUT',
    tarefa: tarefa,
    executor: executor,
    executores: executor.isEmpty ? const [] : [executor],
    frota: frota,
    coordenador: 'Carlos Coordenador',
    dataInicio: dataInicio ?? DateTime(2026, 4, 5, 8, 0),
    dataFim: dataFim ?? DateTime(2026, 4, 8, 17, 0),
  );
}

List<TaskWarning> _buildDeterministicWarnings(
  String taskId, {
  String severity = 'HIGH',
  int count = 2,
}) {
  return List.generate(
    count,
    (index) => TaskWarning(
      taskId: taskId,
      warningCode: 'W${index + 1}',
      severity: index == 0 ? severity : 'LOW',
      message: 'Alerta determinístico ${index + 1} ($severity)',
      fixHint: 'Revisar programação operacional',
    ),
  );
}

Widget _wrapCellHarness({
  required ThemeData theme,
  required Widget child,
  double textScaleFactor = 1.0,
  Size surfaceSize = const Size(420, 120),
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme,
    home: MediaQuery(
      data: MediaQueryData(
        size: surfaceSize,
        textScaler: TextScaler.linear(textScaleFactor),
      ),
      child: Scaffold(
        body: Center(child: child),
      ),
    ),
  );
}

void main() {
  group('ActivityGanttTaskTitleCell & ActivityGanttAlertasCell (offline)', () {
    testWidgets(
      '1. Mantém contraste >= 4.5:1 nos 3 temas e status representativos em todos os níveis de hierarquia',
      (tester) async {
        final width = TaskTableColumn.tarefa.width(false);

        for (final entry in _allThemes()) {
          for (final status in _representativeStatuses) {
            final mainTask = _buildDeterministicTask(
              id: 'main-$status',
              status: status,
              tarefa: 'Inspeção Transformador 01',
            );
            final subtask = _buildDeterministicTask(
              id: 'sub-$status',
              parentId: mainTask.id,
              status: status,
              tarefa: 'Revisar relé de proteção diferencial',
            );
            final executorRow = _buildDeterministicTask(
              id: '${mainTask.id}_executor_exec-1_1',
              parentId: mainTask.id,
              status: status,
              tarefa: 'Fallback Executor',
              executor: 'João Silva',
              dataInicio: DateTime(2026, 4, 5, 8, 0),
              dataFim: DateTime(2026, 4, 8, 17, 0),
            );
            final frotaRow = _buildDeterministicTask(
              id: '${mainTask.id}_frota_frota-1_1',
              parentId: mainTask.id,
              status: status,
              tarefa: 'Fallback Frota',
              frota: 'Caminhão Munk 04 - ABC1D23',
              dataInicio: DateTime(2026, 4, 5, 8, 0),
              dataFim: DateTime(2026, 4, 7, 17, 0),
            );

            late Color rowBg;
            await tester.pumpWidget(
              _wrapCellHarness(
                theme: entry.theme,
                surfaceSize: const Size(420, 320),
                child: Builder(
                  builder: (context) {
                    rowBg = _resolveRowSurface(context, status);
                    return Container(
                      color: rowBg,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ActivityGanttTaskTitleCell(
                            task: mainTask,
                            width: width,
                          ),
                          ActivityGanttTaskTitleCell(
                            task: subtask,
                            width: width,
                            isSubtask: true,
                          ),
                          ActivityGanttTaskTitleCell(
                            task: executorRow,
                            width: width,
                            isExecutorRow: true,
                          ),
                          ActivityGanttTaskTitleCell(
                            task: frotaRow,
                            width: width,
                            isFrotaRow: true,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            );
            await tester.pump();

            final expectedTexts = [
              'Inspeção Transformador 01',
              'Revisar relé de proteção diferencial',
              'João Silva',
              'Período: 05/04 a 08/04 (4d)',
              'Caminhão Munk 04 - ABC1D23',
              'Período: 05/04 a 07/04 (3d)',
            ];

            for (final label in expectedTexts) {
              final textFinder = find.text(label);
              expect(
                textFinder,
                findsOneWidget,
                reason:
                    'Texto "$label" ausente em tema=${entry.name} status=$status',
              );
              final textWidget = tester.widget<Text>(textFinder);
              final fg = textWidget.style?.color;
              expect(fg, isNotNull);
              final ratio = _contrastRatio(fg!, rowBg);
              expect(
                ratio,
                greaterThanOrEqualTo(4.5),
                reason:
                    'Contraste insuficiente ($ratio) para "$label" em tema=${entry.name} status=$status',
              );
            }

            // Tooltips de hierarquia preservados
            final tooltips = tester
                .widgetList<Tooltip>(find.byType(Tooltip))
                .map((t) => t.message)
                .toList();
            expect(
              tooltips,
              containsAll([
                'Subtarefa',
                'Período por executor',
                'Período por frota',
              ]),
              reason:
                  'Tooltips de hierarquia ausentes em tema=${entry.name} status=$status',
            );
          }
        }
      },
    );

    testWidgets(
      '2. Preserva fallbacks de executor/frota e formatação do período',
      (tester) async {
        final width = TaskTableColumn.tarefa.width(false);
        final execFallbackTask = _buildDeterministicTask(
          id: 'main-1_executor_exec-2_1',
          parentId: 'main-1',
          status: 'ANDA',
          tarefa: 'Equipe Linha Viva (fallback)',
          executor: '',
          dataInicio: DateTime(2026, 4, 10, 8, 0),
          dataFim: DateTime(2026, 4, 10, 17, 0),
        );
        final frotaFallbackTask = _buildDeterministicTask(
          id: 'main-1_frota_frota-2_1',
          parentId: 'main-1',
          status: 'CONC',
          tarefa: 'Viatura Reserva (fallback)',
          frota: '',
          dataInicio: DateTime(2026, 4, 11, 8, 0),
          dataFim: DateTime(2026, 4, 13, 17, 0),
        );

        await tester.pumpWidget(
          _wrapCellHarness(
            theme: TaskFlowTheme.dark(),
            surfaceSize: const Size(420, 200),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ActivityGanttTaskTitleCell(
                  task: execFallbackTask,
                  width: width,
                  isExecutorRow: true,
                ),
                ActivityGanttTaskTitleCell(
                  task: frotaFallbackTask,
                  width: width,
                  isFrotaRow: true,
                ),
              ],
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Equipe Linha Viva (fallback)'), findsOneWidget);
        expect(find.text('Período: 10/04 a 10/04 (1d)'), findsOneWidget);
        expect(find.text('Viatura Reserva (fallback)'), findsOneWidget);
        expect(find.text('Período: 11/04 a 13/04 (3d)'), findsOneWidget);
      },
    );

    testWidgets(
      '3. Preserva geometria fixa (altura 50, largura de coluna e recuo por nível) em desktop e mobile',
      (tester) async {
        final task = _buildDeterministicTask(
          id: 'geom-1',
          status: 'ANDA',
          tarefa: 'Inspeção Subestação Leste',
        );

        for (final isMobile in [false, true]) {
          final tarefaWidth = TaskTableColumn.tarefa.width(isMobile);
          final alertasWidth = TaskTableColumn.alertas.width(isMobile);
          final expectedMainLeft = isMobile ? 4.0 : 6.0;
          final expectedChildLeft = isMobile ? 10.0 : 14.0;

          final cases = [
            (
              label: 'main',
              isSubtask: false,
              isExecutorRow: false,
              isFrotaRow: false,
              expectedKind: TaskTableRowKind.main,
              expectedLeft: expectedMainLeft,
            ),
            (
              label: 'subtask',
              isSubtask: true,
              isExecutorRow: false,
              isFrotaRow: false,
              expectedKind: TaskTableRowKind.subtask,
              expectedLeft: expectedChildLeft,
            ),
            (
              label: 'executor',
              isSubtask: false,
              isExecutorRow: true,
              isFrotaRow: false,
              expectedKind: TaskTableRowKind.executor,
              expectedLeft: expectedChildLeft,
            ),
            (
              label: 'frota',
              isSubtask: false,
              isExecutorRow: false,
              isFrotaRow: true,
              expectedKind: TaskTableRowKind.frota,
              expectedLeft: expectedChildLeft,
            ),
          ];

          for (final item in cases) {
            await tester.pumpWidget(
              _wrapCellHarness(
                theme: TaskFlowTheme.dark(),
                child: ActivityGanttTaskTitleCell(
                  task: task,
                  width: tarefaWidth,
                  isMobile: isMobile,
                  isSubtask: item.isSubtask,
                  isExecutorRow: item.isExecutorRow,
                  isFrotaRow: item.isFrotaRow,
                ),
              ),
            );
            await tester.pump();

            final cellSize = tester.getSize(
              find.byType(ActivityGanttTaskTitleCell),
            );
            expect(
              cellSize,
              equals(Size(tarefaWidth, 50.0)),
              reason: 'Tamanho inválido em ${item.label} (isMobile=$isMobile)',
            );

            final hierarchyWidget = tester.widget<TaskTableHierarchyTitle>(
              find.byType(TaskTableHierarchyTitle),
            );
            expect(hierarchyWidget.kind, equals(item.expectedKind));

            final outerContainer = tester
                .widgetList<Container>(
                  find.descendant(
                    of: find.byType(TaskTableHierarchyTitle),
                    matching: find.byType(Container),
                  ),
                )
                .first;
            final padding = outerContainer.padding! as EdgeInsets;
            expect(
              padding.left,
              equals(item.expectedLeft),
              reason: 'Recuo esquerdo divergente em ${item.label}',
            );
          }

          await tester.pumpWidget(
            _wrapCellHarness(
              theme: TaskFlowTheme.dark(),
              child: ActivityGanttAlertasCell(
                width: alertasWidth,
                isMobile: isMobile,
                statusBg: const Color(0xFF0F172A),
                warnings: _buildDeterministicWarnings(task.id),
                onTap: () {},
              ),
            ),
          );
          await tester.pump();

          expect(
            tester.getSize(find.byType(ActivityGanttAlertasCell)),
            equals(Size(alertasWidth, 50.0)),
            reason: 'Geometria inválida em alertas (isMobile=$isMobile)',
          );
        }
      },
    );

    testWidgets(
      '4. Aplica Tooltip de 550 ms apenas em título principal > 34 chars e suporta TextScaler 1.25 sem overflow nos 3 temas',
      (tester) async {
        const titleExactly34 = '1234567890123456789012345678901234';
        const longTitle =
            'Manutenção preventiva completa no painel principal de distribuição 138kV';
        expect(titleExactly34.length, equals(34));
        expect(longTitle.length, greaterThan(34));

        final shortMainTask = _buildDeterministicTask(
          id: 'short-34',
          status: 'PROG',
          tarefa: titleExactly34,
        );
        final longMainTask = _buildDeterministicTask(
          id: 'long-main',
          status: 'ANDA',
          tarefa: longTitle,
        );
        final longSubtask = _buildDeterministicTask(
          id: 'long-sub',
          parentId: longMainTask.id,
          status: 'ANDA',
          tarefa: longTitle,
        );
        final longExecTask = _buildDeterministicTask(
          id: 'long-main_executor_exec-1_1',
          parentId: longMainTask.id,
          status: 'ANDA',
          tarefa: longTitle,
          executor: 'João Carlos Ferreira de Albuquerque Neto',
        );
        final longFrotaTask = _buildDeterministicTask(
          id: 'long-main_frota_frota-1_1',
          parentId: longMainTask.id,
          status: 'CONC',
          tarefa: longTitle,
          frota: 'Caminhão Guindauto Articulado Pesado 14 - XYZ9K88',
        );

        // Exatamente 34 caracteres: sem Tooltip
        await tester.pumpWidget(
          _wrapCellHarness(
            theme: TaskFlowTheme.light(),
            child: ActivityGanttTaskTitleCell(
              task: shortMainTask,
              width: TaskTableColumn.tarefa.width(false),
            ),
          ),
        );
        await tester.pump();
        expect(
          find.descendant(
            of: find.byType(ActivityGanttTaskTitleCell),
            matching: find.byType(Tooltip),
          ),
          findsNothing,
        );

        // Mais de 34 caracteres em principal: Tooltip com waitDuration de 550 ms
        await tester.pumpWidget(
          _wrapCellHarness(
            theme: TaskFlowTheme.dark(),
            child: ActivityGanttTaskTitleCell(
              task: longMainTask,
              width: TaskTableColumn.tarefa.width(false),
            ),
          ),
        );
        await tester.pump();

        final mainTooltipFinder = find.descendant(
          of: find.byType(ActivityGanttTaskTitleCell),
          matching: find.byType(Tooltip),
        );
        expect(mainTooltipFinder, findsOneWidget);
        final mainTooltip = tester.widget<Tooltip>(mainTooltipFinder);
        expect(mainTooltip.message, equals(longTitle));
        expect(
          mainTooltip.waitDuration,
          equals(const Duration(milliseconds: 550)),
        );

        // Subtarefa longa mantém somente o Tooltip de hierarquia 'Subtarefa'
        await tester.pumpWidget(
          _wrapCellHarness(
            theme: TaskFlowTheme.dark(),
            child: ActivityGanttTaskTitleCell(
              task: longSubtask,
              width: TaskTableColumn.tarefa.width(false),
              isSubtask: true,
            ),
          ),
        );
        await tester.pump();
        final subTooltipFinder = find.descendant(
          of: find.byType(ActivityGanttTaskTitleCell),
          matching: find.byType(Tooltip),
        );
        expect(subTooltipFinder, findsOneWidget);
        expect(
          tester.widget<Tooltip>(subTooltipFinder).message,
          equals('Subtarefa'),
        );

        // Escala de fonte 1.25 nos 3 temas (desktop e mobile) sem overflow
        for (final entry in _allThemes()) {
          for (final isMobile in [false, true]) {
            final tarefaWidth = TaskTableColumn.tarefa.width(isMobile);
            final alertasWidth = TaskTableColumn.alertas.width(isMobile);

            await tester.pumpWidget(
              _wrapCellHarness(
                theme: entry.theme,
                textScaleFactor: 1.25,
                surfaceSize: const Size(420, 360),
                child: Builder(
                  builder: (context) {
                    final rowBg = _resolveRowSurface(context, 'ANDA');
                    return Container(
                      color: rowBg,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ActivityGanttTaskTitleCell(
                                task: longMainTask,
                                width: tarefaWidth,
                                isMobile: isMobile,
                              ),
                              ActivityGanttAlertasCell(
                                width: alertasWidth,
                                isMobile: isMobile,
                                statusBg: rowBg,
                                warnings: _buildDeterministicWarnings(
                                  longMainTask.id,
                                ),
                                onTap: () {},
                              ),
                            ],
                          ),
                          ActivityGanttTaskTitleCell(
                            task: longSubtask,
                            width: tarefaWidth,
                            isMobile: isMobile,
                            isSubtask: true,
                          ),
                          ActivityGanttTaskTitleCell(
                            task: longExecTask,
                            width: tarefaWidth,
                            isMobile: isMobile,
                            isExecutorRow: true,
                          ),
                          ActivityGanttTaskTitleCell(
                            task: longFrotaTask,
                            width: tarefaWidth,
                            isMobile: isMobile,
                            isFrotaRow: true,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            );
            await tester.pump();

            expect(
              tester.takeException(),
              isNull,
              reason:
                  'Overflow com TextScaler 1.25 em tema=${entry.name} isMobile=$isMobile',
            );

            for (final element in find
                .byType(ActivityGanttTaskTitleCell)
                .evaluate()) {
              expect(element.size, equals(Size(tarefaWidth, 50.0)));
            }
          }
        }
      },
    );

    testWidgets(
      '5. Coluna ALERTAS usa WarningsBadge(useThemeColors: true), garante contraste >= 4.5:1 no contador e preserva onTap',
      (tester) async {
        final width = TaskTableColumn.alertas.width(false);

        for (final entry in _allThemes()) {
          for (final status in ['PROG', 'ANDA', 'CONC']) {
            for (final severity in ['HIGH', 'MEDIUM', 'LOW']) {
              var tapCount = 0;
              final warnings = _buildDeterministicWarnings(
                'alert-$status-$severity',
                severity: severity,
                count: 3,
              );
              late Color rowBg;

              await tester.pumpWidget(
                _wrapCellHarness(
                  theme: entry.theme,
                  child: Builder(
                    builder: (context) {
                      rowBg = _resolveRowSurface(context, status);
                      return Container(
                        color: rowBg,
                        child: ActivityGanttAlertasCell(
                          width: width,
                          statusBg: rowBg,
                          warnings: warnings,
                          onTap: () => tapCount++,
                        ),
                      );
                    },
                  ),
                ),
              );
              await tester.pump();

              final badge = tester.widget<WarningsBadge>(
                find.byType(WarningsBadge),
              );
              expect(badge.useThemeColors, isTrue);
              expect(badge.rowBackgroundColor, equals(rowBg));

              final countText = tester.widget<Text>(find.text('3'));
              final countContrast = _contrastRatio(
                countText.style!.color!,
                rowBg,
              );
              expect(
                countContrast,
                greaterThanOrEqualTo(4.5),
                reason:
                    'Contraste do contador de alertas ($countContrast) < 4.5 em tema=${entry.name} status=$status sev=$severity',
              );

              final iconWidget = tester.widget<Icon>(
                find.byIcon(Icons.warning_amber_rounded),
              );
              final iconContrast = _contrastRatio(iconWidget.color!, rowBg);
              expect(
                iconContrast,
                greaterThanOrEqualTo(3.0),
                reason:
                    'Contraste do ícone de alerta ($iconContrast) < 3.0 em tema=${entry.name} status=$status sev=$severity',
              );

              await tester.tap(find.byType(ActivityGanttAlertasCell));
              await tester.pump();
              expect(tapCount, equals(1));
            }
          }

          // Estado sem alertas: ícone semântico, opt-in ativo e contraste >= 3:1 no fundo efetivo
          Color? emptyRowBg;
          await tester.pumpWidget(
            _wrapCellHarness(
              theme: entry.theme,
              child: Builder(
                builder: (context) {
                  final resolvedBg = _resolveRowSurface(context, 'PROG');
                  emptyRowBg = resolvedBg;
                  return Container(
                    color: resolvedBg,
                    child: ActivityGanttAlertasCell(
                      width: width,
                      statusBg: resolvedBg,
                      warnings: const [],
                      onTap: () {},
                    ),
                  );
                },
              ),
            ),
          );
          await tester.pump();

          expect(emptyRowBg, isNotNull);
          final effectiveEmptyBg = emptyRowBg!;

          final emptyBadge = tester.widget<WarningsBadge>(
            find.byType(WarningsBadge),
          );
          expect(emptyBadge.useThemeColors, isTrue);
          expect(emptyBadge.rowBackgroundColor, equals(effectiveEmptyBg));

          final checkIconFinder = find.byIcon(Icons.check_circle_outline);
          expect(checkIconFinder, findsOneWidget);

          final checkIcon = tester.widget<Icon>(checkIconFinder);
          expect(checkIcon.color, isNotNull);
          final emptyIconContrast = _contrastRatio(
            checkIcon.color!,
            effectiveEmptyBg,
          );
          expect(
            emptyIconContrast,
            greaterThanOrEqualTo(3.0),
            reason:
                'Contraste do ícone vazio ($emptyIconContrast) < 3.0 em tema=${entry.name}',
          );
        }
      },
    );
  });
}
