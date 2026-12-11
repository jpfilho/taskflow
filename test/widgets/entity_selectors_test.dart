import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/at.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/models/si.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/widgets/at_selection_dialog.dart';
import 'package:task2026/widgets/nota_sap_selection_dialog.dart';
import 'package:task2026/widgets/ordem_selection_dialog.dart';
import 'package:task2026/widgets/si_selection_dialog.dart';
import 'package:task2026/widgets/tag_selector_dialog.dart';
import 'package:task2026/widgets/task_selection_dialog.dart';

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
  });
}
