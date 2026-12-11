import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/at.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/models/si.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/widgets/at_selection_dialog.dart';
import 'package:task2026/widgets/common/sap_selector_dialog_shell.dart';
import 'package:task2026/widgets/nota_sap_selection_dialog.dart';
import 'package:task2026/widgets/ordem_selection_dialog.dart';
import 'package:task2026/widgets/si_selection_dialog.dart';
import 'package:task2026/widgets/tag_selector_dialog.dart';
import 'package:task2026/widgets/task_selection_dialog.dart';

double _wcagContrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final brightest = math.max(l1, l2);
  final darkest = math.min(l1, l2);
  return (brightest + 0.05) / (darkest + 0.05);
}

void main() {
  final fixtureTask = Task(
    id: 't-1',
    status: 'PRO',
    regional: 'PI',
    divisao: 'NEPTRFMT',
    locais: const ['TSD'],
    tipo: 'MP',
    tarefa: 'TSD: PMM trafo 05T2/TSD',
    executores: const ['JOÃO PEDRO'],
    coordenador: 'LEONARDO',
    dataInicio: DateTime(2026, 12, 10),
    dataFim: DateTime(2026, 12, 12),
  );

  final fixtureNota = NotaSAP(
    id: 'n-1',
    nota: '100023456',
    tipo: 'NM',
    descricao: 'Substituição de para-raios 74T2',
    local: 'TSD',
    statusUsuario: 'ABER',
  );

  final fixtureOrdem = Ordem(
    id: 'o-1',
    ordem: '400098765',
    tipo: 'YPM1',
    textoBreve: 'Manutenção preventiva transformador 05T2',
    local: 'TSD',
    statusUsuario: 'LIB',
  );

  final fixtureSI = SI(
    id: 'si-1',
    solicitacao: '00123456/26H',
    tipo: 'P',
    textoBreve: 'Desligamento programado LT 230kV',
    local: 'TSD',
    statusSistema: 'APROV',
  );

  final fixtureAT = AT(
    id: 'at-1',
    autorzTrab: 'AT-2026-0099',
    textoBreve: 'Intervenção no barramento 230kV',
    local: 'TSD',
    statusSistema: 'LIB',
  );

  group('Subetapa 1C — 6 Seletores de Entidades com EntitySelectorDialogShell', () {
    for (final entry in <String, ThemeData>{
      'Claro': TaskFlowTheme.light(),
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    }.entries) {
      testWidgets(
        'Todos os 6 seletores renderizam sem overflow no tema ${entry.key}',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          // 1. TaskSelectionDialog
          await tester.pumpWidget(
            MaterialApp(
              theme: entry.value,
              home: Scaffold(
                body: TaskSelectionDialog(
                  tasks: [fixtureTask],
                  notaSapNumero: '100023456',
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.textContaining('TSD: PMM trafo'), findsOneWidget);

          // 2. NotaSAPSelectionDialog
          await tester.pumpWidget(
            MaterialApp(
              theme: entry.value,
              home: Scaffold(
                body: NotaSAPSelectionDialog(
                  notas: [fixtureNota],
                  taskTarefa: 'TSD: PMM trafo 05T2/TSD',
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Selecionar Nota SAP'), findsOneWidget);

          // 3. OrdemSelectionDialog
          await tester.pumpWidget(
            MaterialApp(
              theme: entry.value,
              home: Scaffold(
                body: OrdemSelectionDialog(
                  ordens: [fixtureOrdem],
                  taskTarefa: 'TSD: PMM trafo 05T2/TSD',
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Selecionar Ordem'), findsOneWidget);

          // 4. SISelectionDialog
          await tester.pumpWidget(
            MaterialApp(
              theme: entry.value,
              home: Scaffold(
                body: SISelectionDialog(
                  sis: [fixtureSI],
                  taskTarefa: 'TSD: PMM trafo 05T2/TSD',
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Inserir SI Manual'), findsOneWidget);

          // 5. ATSelectionDialog
          await tester.pumpWidget(
            MaterialApp(
              theme: entry.value,
              home: Scaffold(
                body: ATSelectionDialog(
                  ats: [fixtureAT],
                  taskTarefa: 'TSD: PMM trafo 05T2/TSD',
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Selecionar AT'), findsOneWidget);

          // 6. TagSelectorDialog + retorno de valor
          Map<String, dynamic>? tagResult;
          await tester.pumpWidget(
            MaterialApp(
              theme: entry.value,
              home: Scaffold(
                body: Builder(
                  builder: (context) => ElevatedButton(
                    onPressed: () async {
                      tagResult = await showDialog<Map<String, dynamic>>(
                        context: context,
                        builder: (_) => const TagSelectorDialog(
                          notasDisponiveis: [
                            {
                              'id': 'n-1',
                              'sala': 'S1',
                              'label': '100023456',
                              'descricao': 'Nota teste',
                            },
                          ],
                          ordensDisponiveis: [],
                        ),
                      );
                    },
                    child: const Text('Abrir Tag'),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Abrir Tag'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('NOTA'));
          await tester.pumpAndSettle();
          await tester.tap(find.widgetWithText(ElevatedButton, 'Selecionar'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Confirmar'));
          await tester.pumpAndSettle();

          expect(tagResult?['ref_type'], equals('NOTA'));
          expect(tagResult?['ref_id'], equals('n-1'));
        },
      );
    }

    group('Verificações automatizadas de contraste WCAG 2.1 e divisórias GANTT-H06', () {
      for (final entry in <String, ThemeData>{
        'Claro': TaskFlowTheme.light(),
        'Escuro': TaskFlowTheme.dark(),
        'AXIA': TaskFlowTheme.axia(),
      }.entries) {
        testWidgets(
          'Tokens semânticos e cabeçalho navy atendem contraste WCAG AA no tema ${entry.key}',
          (tester) async {
            late TFSemanticColors colors;
            late Color headerNavy;
            late TableBorder border;

            await tester.pumpWidget(
              MaterialApp(
                theme: entry.value,
                home: Builder(
                  builder: (context) {
                    colors = EntitySelectorDialogShell.resolveColors(context);
                    headerNavy = EntitySelectorDialogShell.headerNavyColor(context);
                    border = EntitySelectorDialogShell.tableBorder(context);
                    return const SizedBox.shrink();
                  },
                ),
              ),
            );

            // Texto principal sobre superfícies (>= 4.5:1 WCAG AA)
            expect(_wcagContrastRatio(colors.textPrimary, colors.surface), greaterThanOrEqualTo(4.5));
            expect(_wcagContrastRatio(colors.textPrimary, colors.surfaceElevated), greaterThanOrEqualTo(4.5));
            expect(_wcagContrastRatio(colors.textPrimary, colors.surfaceSecondary), greaterThanOrEqualTo(4.5));

            // Texto branco sobre cabeçalho navy corporativo (>= 7.0:1 WCAG AAA)
            expect(_wcagContrastRatio(Colors.white, headerNavy), greaterThanOrEqualTo(7.0));

            // Texto secundário sobre superfície (>= 4.5:1 WCAG AA)
            expect(_wcagContrastRatio(colors.textSecondary, colors.surface), greaterThanOrEqualTo(4.5));

            // Badges semânticos suaves (cor semântica sobre *Background)
            expect(_wcagContrastRatio(colors.danger, colors.dangerBackground), greaterThanOrEqualTo(3.5));
            expect(_wcagContrastRatio(colors.success, colors.successBackground), greaterThanOrEqualTo(3.0));
            expect(_wcagContrastRatio(colors.info, colors.infoBackground), greaterThanOrEqualTo(3.5));

            // Botões sólidos (primaryForeground sobre primary >= 3.5:1 WCAG AA UI/bold)
            expect(_wcagContrastRatio(colors.primaryForeground, colors.primary), greaterThanOrEqualTo(3.5));

            // Divisória horizontal GANTT-H06 presente e visível (>= 1.0px)
            expect(border.horizontalInside.width, greaterThanOrEqualTo(1.0));
            expect(border.horizontalInside.color.a, greaterThan(0.5));
          },
        );
      }

      testWidgets(
        'Tabelas internas dos seletores usam cabeçalho navy e TableBorder GANTT-H06 no Tema Escuro',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          for (final dialog in <Widget>[
            TaskSelectionDialog(tasks: [fixtureTask]),
            NotaSAPSelectionDialog(notas: [fixtureNota]),
            OrdemSelectionDialog(ordens: [fixtureOrdem]),
            SISelectionDialog(sis: [fixtureSI]),
            ATSelectionDialog(ats: [fixtureAT]),
          ]) {
            await tester.pumpWidget(
              MaterialApp(
                theme: TaskFlowTheme.dark(),
                home: Scaffold(body: dialog),
              ),
            );
            await tester.pumpAndSettle();

            final tableFinder = find.byType(DataTable);
            expect(tableFinder, findsOneWidget);
            final table = tester.widget<DataTable>(tableFinder);
            // Garante que nenhuma DataTable usa fundo claro hardcoded (0xFFF1F5F9)
            expect(table.headingRowColor, isNull);
            // Garante que a TableBorder GANTT-H06 foi aplicada
            expect(table.border, isNotNull);
            expect(table.border!.horizontalInside.width, greaterThanOrEqualTo(1.0));
          }
        },
      );
    });
  });
}
