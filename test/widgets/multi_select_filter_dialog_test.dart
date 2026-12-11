import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/widgets/multi_select_filter_dialog.dart';
import 'package:task2026/widgets/common/taskflow_tooltip.dart';

void main() {
  group('Subetapa 1A — Barrel TFDS, MultiSelectFilterDialog e Tooltips', () {
    test('Barrel TFDS exporta showTFDateRangePicker e showTFPeriodoPicker', () {
      expect(showTFDateRangePicker, isA<Function>());
      expect(showTFPeriodoPicker, isA<Function>());
    });

    for (final entry in <String, ThemeData>{
      'Claro': TaskFlowTheme.light(),
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    }.entries) {
      testWidgets(
        'MultiSelectFilterDialog renderiza, busca, seleciona e aplica no tema ${entry.key}',
        (tester) async {
          Set<String>? resultado;
          await tester.pumpWidget(
            MaterialApp(
              theme: entry.value,
              home: Scaffold(
                body: Builder(
                  builder: (context) => ElevatedButton(
                    onPressed: () {
                      showDialog<Set<String>>(
                        context: context,
                        builder: (_) => MultiSelectFilterDialog(
                          title: 'Filtrar Executores',
                          options: const ['JOÃO PEDRO', 'WELLIGTON', 'DANIEL'],
                          selectedValues: const {'DANIEL'},
                          searchHint: 'Buscar executor...',
                          onSelectionChanged: (sel) => resultado = sel,
                        ),
                      );
                    },
                    child: const Text('Abrir'),
                  ),
                ),
              ),
            ),
          );

          await tester.tap(find.text('Abrir'));
          await tester.pumpAndSettle();

          expect(find.text('Filtrar Executores'), findsOneWidget);
          expect(find.text('1 selecionado(s)'), findsOneWidget);

          // Busca filtra corretamente
          await tester.enterText(find.byType(TextField), 'JOÃO');
          await tester.pumpAndSettle();
          expect(find.text('JOÃO PEDRO'), findsOneWidget);
          expect(find.text('WELLIGTON'), findsNothing);

          // Selecionar filtrado e aplicar
          await tester.tap(find.text('Selecionar Todos'));
          await tester.pumpAndSettle();
          expect(find.text('2 selecionado(s)'), findsOneWidget);

          await tester.tap(find.text('Aplicar'));
          await tester.pumpAndSettle();

          expect(resultado, equals({'DANIEL', 'JOÃO PEDRO'}));
        },
      );

      testWidgets(
        'TaskFlowTooltip abre e adapta ao tema ${entry.key} sem exceções',
        (tester) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: entry.value,
              home: const Scaffold(
                body: Center(
                  child: TaskFlowTooltip(
                    content: TooltipContent(
                      title: 'Conflito de Alocação',
                      severity: TooltipSeverity.warning,
                      executor: 'JOÃO PEDRO',
                      reason: 'Dupla alocação no mesmo dia.',
                      tasks: ['Manutenção Trafo 05T2', 'Inspeção SE TSD'],
                    ),
                    child: Text('Alvo Tooltip'),
                  ),
                ),
              ),
            ),
          );

          await tester.tap(find.text('Alvo Tooltip'));
          await tester.pumpAndSettle();

          expect(find.text('Conflito de Alocação'), findsOneWidget);
          expect(find.text('JOÃO PEDRO'), findsOneWidget);
          expect(find.text('Manutenção Trafo 05T2'), findsOneWidget);
        },
      );
    }
  });
}
