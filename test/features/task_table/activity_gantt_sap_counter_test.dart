import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/models/task_table_column.dart';
import 'package:task2026/widgets/activity_gantt_view.dart';
import 'package:task2026/widgets/sap_tolerancia_icon.dart';
import 'package:task2026/widgets/task_table.dart';

Task _buildTask({
  String status = 'PROG',
  DateTime? dataInicio,
  DateTime? dataFim,
}) {
  return Task(
    id: 'task-3c-1',
    status: status,
    regional: 'REG',
    divisao: 'DIV',
    tipo: 'MAN',
    tarefa: 'Inspeção subestação',
    coordenador: 'Coord',
    dataInicio: dataInicio ?? DateTime(2026, 5, 10),
    dataFim: dataFim ?? DateTime(2026, 5, 12),
  );
}

Future<void> _pumpCell(
  WidgetTester tester, {
  required ThemeData theme,
  required ActivityGanttSapCounterCell cell,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: Scaffold(body: Center(child: cell)),
    ),
  );
  await tester.pump();
}

void main() {
  final themes = <({String name, ThemeData theme, bool isDark})>[
    (name: 'Light', theme: TaskFlowTheme.light(), isDark: false),
    (name: 'Dark', theme: TaskFlowTheme.dark(), isDark: true),
    (name: 'AXIA', theme: TaskFlowTheme.axia(), isDark: false),
  ];

  group('ActivityGanttSapCounterCell — temas e tons semânticos', () {
    for (final entry in themes) {
      testWidgets(
        '${entry.name}: vínculo ativo não-CONC usa alto contraste (neutralActive) em Nota SAP, Ordem e AT',
        (tester) async {
          final task = _buildTask(status: 'PROG');
          final specs = <({
            String label,
            IconData icon,
            double width,
            int count,
            bool useTolerance,
          })>[
            (
              label: 'Nota SAP',
              icon: Icons.description,
              width: TaskTableColumn.nota.width(false),
              count: 3,
              useTolerance: true,
            ),
            (
              label: 'Ordem',
              icon: Icons.list_alt,
              width: TaskTableColumn.ordem.width(false),
              count: 2,
              useTolerance: true,
            ),
            (
              label: 'AT',
              icon: Icons.assignment,
              width: TaskTableColumn.at.width(false),
              count: 1,
              useTolerance: false,
            ),
          ];

          for (final spec in specs) {
            await _pumpCell(
              tester,
              theme: entry.theme,
              cell: ActivityGanttSapCounterCell(
                task: task,
                width: spec.width,
                isMobile: false,
                icon: spec.icon,
                count: spec.count,
                openCount: 0,
                onTap: () {},
                useTolerance: spec.useTolerance,
              ),
            );

            final cellContext = tester.element(
              find.byType(ActivityGanttSapCounterCell),
            );
            final expectedColor = TaskTableResourceCounterCell.resolveIconColor(
              cellContext,
              TaskTableResourceTone.neutralActive,
            );
            final iconWidget = tester.widget<Icon>(find.byIcon(spec.icon));
            final countText = tester.widget<Text>(find.text('${spec.count}'));

            expect(
              iconWidget.color,
              expectedColor,
              reason: '${entry.name} / ${spec.label} deve usar neutralActive',
            );
            expect(iconWidget.color, cellContext.tfColors.textPrimary);
            if (entry.isDark) {
              expect(iconWidget.color, isNot(Colors.black87));
              expect(iconWidget.color, TFPrimitiveColors.slate50);
            }
            expect(iconWidget.size, 14);
            expect(countText.style?.color, cellContext.tfColors.textPrimary);
            expect(countText.style?.fontSize, 10);
            expect(
              tester.getSize(find.byType(ActivityGanttSapCounterCell)),
              Size(spec.width, 50),
            );
            expect(
              find.byType(SapToleranciaIcon),
              spec.useTolerance ? findsOneWidget : findsNothing,
            );
          }
        },
      );

      testWidgets(
        '${entry.name}: variações de CONC (com pendência, encerrado e sem vínculo)',
        (tester) async {
          final taskConc = _buildTask(status: ' conc ');

          // 1) CONC com pendência (openCount > 0) -> danger
          await _pumpCell(
            tester,
            theme: entry.theme,
            cell: ActivityGanttSapCounterCell(
              task: taskConc,
              width: TaskTableColumn.ordem.width(false),
              icon: Icons.list_alt,
              count: 2,
              openCount: 1,
              onTap: () {},
              useTolerance: true,
            ),
          );

          var cellContext = tester.element(
            find.byType(ActivityGanttSapCounterCell),
          );
          expect(
            tester.widget<Icon>(find.byIcon(Icons.list_alt)).color,
            TaskTableResourceCounterCell.resolveIconColor(
              cellContext,
              TaskTableResourceTone.danger,
            ),
          );
          expect(find.text('2'), findsOneWidget);

          // 2) CONC totalmente encerrado (openCount == 0) -> positive
          await _pumpCell(
            tester,
            theme: entry.theme,
            cell: ActivityGanttSapCounterCell(
              task: taskConc,
              width: TaskTableColumn.at.width(false),
              icon: Icons.assignment,
              count: 4,
              openCount: 0,
              onTap: () {},
            ),
          );

          cellContext = tester.element(
            find.byType(ActivityGanttSapCounterCell),
          );
          expect(
            tester.widget<Icon>(find.byIcon(Icons.assignment)).color,
            TaskTableResourceCounterCell.resolveIconColor(
              cellContext,
              TaskTableResourceTone.positive,
            ),
          );
          expect(find.text('4'), findsOneWidget);

          // 3) CONC sem vínculo (count == 0) -> inactive e sem número
          await _pumpCell(
            tester,
            theme: entry.theme,
            cell: ActivityGanttSapCounterCell(
              task: taskConc,
              width: TaskTableColumn.nota.width(false),
              icon: Icons.description,
              count: 0,
              openCount: 0,
              onTap: () {},
              useTolerance: true,
            ),
          );

          cellContext = tester.element(
            find.byType(ActivityGanttSapCounterCell),
          );
          expect(
            tester.widget<Icon>(find.byIcon(Icons.description)).color,
            TaskTableResourceCounterCell.resolveIconColor(
              cellContext,
              TaskTableResourceTone.inactive,
            ),
          );
          expect(find.text('0'), findsNothing);
        },
      );

      testWidgets(
        '${entry.name}: sem vínculo usa inactive, oculta contador e preserva callback onTap',
        (tester) async {
          for (final status in const ['ANDA', 'CONC']) {
            final task = _buildTask(status: status);
            final specs = <({
              IconData icon,
              double width,
              bool useTolerance,
            })>[
              (
                icon: Icons.description,
                width: TaskTableColumn.nota.width(false),
                useTolerance: true,
              ),
              (
                icon: Icons.list_alt,
                width: TaskTableColumn.ordem.width(false),
                useTolerance: true,
              ),
              (
                icon: Icons.assignment,
                width: TaskTableColumn.at.width(false),
                useTolerance: false,
              ),
            ];

            for (final spec in specs) {
              var tapped = 0;
              await _pumpCell(
                tester,
                theme: entry.theme,
                cell: ActivityGanttSapCounterCell(
                  task: task,
                  width: spec.width,
                  icon: spec.icon,
                  count: 0,
                  openCount: 0,
                  onTap: () => tapped++,
                  useTolerance: spec.useTolerance,
                  menorTolerancia: spec.useTolerance
                      ? DateTime(2026, 5, 1)
                      : null,
                ),
              );

              final cellContext = tester.element(
                find.byType(ActivityGanttSapCounterCell),
              );
              expect(
                tester.widget<Icon>(find.byIcon(spec.icon)).color,
                TaskTableResourceCounterCell.resolveIconColor(
                  cellContext,
                  TaskTableResourceTone.inactive,
                ),
              );
              expect(find.text('0'), findsNothing);
              expect(find.byType(Tooltip), findsNothing);

              await tester.tap(find.byType(ActivityGanttSapCounterCell));
              await tester.pump();
              expect(tapped, 1);
            }
          }
        },
      );
    }
  });

  group('ActivityGanttSapCounterCell — tolerância de Nota SAP e Ordem', () {
    testWidgets(
      'exibe círculo e tooltip de tolerância em Nota SAP e Ordem fora do prazo no Dark mantendo ícone legível',
      (tester) async {
        final task = _buildTask(
          status: 'PROG',
          dataInicio: DateTime(2026, 5, 10),
          dataFim: DateTime(2026, 5, 15),
        );
        final menorTolerancia = DateTime(2026, 5, 10);

        for (final spec in const [
          (icon: Icons.description, width: 50.0),
          (icon: Icons.list_alt, width: 50.0),
        ]) {
          await _pumpCell(
            tester,
            theme: TaskFlowTheme.dark(),
            cell: ActivityGanttSapCounterCell(
              task: task,
              width: spec.width,
              icon: spec.icon,
              count: 2,
              openCount: 1,
              onTap: () {},
              useTolerance: true,
              menorTolerancia: menorTolerancia,
            ),
          );

          final cellContext = tester.element(
            find.byType(ActivityGanttSapCounterCell),
          );
          final tooltipFinder = find.descendant(
            of: find.byType(SapToleranciaIcon),
            matching: find.byType(Tooltip),
          );
          expect(tooltipFinder, findsOneWidget);
          expect(
            tester.widget<Tooltip>(tooltipFinder).message,
            'Tarefa programada após a tolerância (10/05/2026)',
          );

          final circleContainer = tester.widget<Container>(
            find.descendant(
              of: find.byType(SapToleranciaIcon),
              matching: find.byType(Container),
            ),
          );
          final decoration = circleContainer.decoration! as BoxDecoration;
          expect(decoration.shape, BoxShape.circle);
          expect(
            decoration.border,
            Border.all(color: Colors.red.shade600, width: 1.5),
          );

          final iconWidget = tester.widget<Icon>(find.byIcon(spec.icon));
          expect(iconWidget.color, cellContext.tfColors.textPrimary);
          expect(iconWidget.color, isNot(Colors.black87));
        }
      },
    );

    testWidgets(
      'não exibe círculo quando tarefa está dentro da tolerância e mantém escala mobile',
      (tester) async {
        final task = _buildTask(
          status: 'ANDA',
          dataInicio: DateTime(2026, 5, 10),
          dataFim: DateTime(2026, 5, 12),
        );

        await _pumpCell(
          tester,
          theme: TaskFlowTheme.light(),
          cell: ActivityGanttSapCounterCell(
            task: task,
            width: TaskTableColumn.nota.width(true),
            isMobile: true,
            icon: Icons.description,
            count: 12,
            openCount: 0,
            onTap: () {},
            useTolerance: true,
            menorTolerancia: DateTime(2026, 5, 12),
          ),
        );

        expect(
          find.descendant(
            of: find.byType(SapToleranciaIcon),
            matching: find.byType(Tooltip),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(SapToleranciaIcon),
            matching: find.byType(Container),
          ),
          findsNothing,
        );
        expect(tester.widget<Icon>(find.byIcon(Icons.description)).size, 12);
        expect(tester.widget<Text>(find.text('12')).style?.fontSize, 9);
        expect(
          tester.getSize(find.byType(ActivityGanttSapCounterCell)),
          Size(TaskTableColumn.nota.width(true), 50),
        );
      },
    );
  });
}
