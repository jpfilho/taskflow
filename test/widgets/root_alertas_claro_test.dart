import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/widgets/alerts_view.dart';

class _FictitiousRoleGate extends StatelessWidget {
  final String activeRole;
  final Set<String> authorizedRoles;
  final Widget child;

  const _FictitiousRoleGate({
    required this.activeRole,
    required this.authorizedRoles,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (!authorizedRoles.contains(activeRole)) {
      return const Center(child: Text('Acesso restrito ao papel autorizado'));
    }
    return child;
  }
}

class _ViewportCase {
  final String label;
  final Size size;
  final double textScale;
  final int expectedSummaryColumns;

  const _ViewportCase({
    required this.label,
    required this.size,
    required this.textScale,
    required this.expectedSummaryColumns,
  });
}

void main() {
  final referenceNow = DateTime(2026, 12, 13, 12, 0);

  List<Task> buildFictitiousTasks() {
    return [
      Task(
        id: 'fict-001',
        status: 'ANDA',
        regional: 'REG-SUL-DEMO',
        divisao: 'DIV-MANUT-01',
        tipo: 'COR',
        tarefa:
            'Inspeção termográfica emergencial na Subestação Fictícia Alpha-01',
        executor: '',
        frota: 'FR-101',
        coordenador: 'Coord. Demo A',
        dataInicio: DateTime(2026, 12, 5, 8, 0),
        dataFim: DateTime(2026, 12, 8, 10, 0),
      ),
      Task(
        id: 'fict-002',
        status: 'PROG',
        regional: 'REG-NORTE-DEMO',
        divisao: 'DIV-LINHAS-02',
        tipo: 'PMP',
        tarefa:
            'Revisão de isoladores da Linha de Transmissão Simulada LT-402',
        executor: 'Equipe Fictícia Beta',
        frota: 'FR-204',
        coordenador: 'Coord. Demo B',
        dataInicio: DateTime(2026, 12, 9, 8, 0),
        dataFim: DateTime(2026, 12, 11, 10, 0),
      ),
      Task(
        id: 'fict-003',
        status: 'PROG',
        regional: 'REG-LESTE-DEMO',
        divisao: 'DIV-SUB-03',
        tipo: 'PMP',
        tarefa:
            'Manutenção preventiva trimestral no Transformador Simulado TR-07',
        executor: 'Técnico Fictício Gama',
        frota: '-N/A-',
        coordenador: 'Coord. Demo C',
        dataInicio: DateTime(2026, 12, 16, 14, 0),
        dataFim: DateTime(2026, 12, 18, 18, 0),
      ),
      Task(
        id: 'fict-004',
        status: 'ANDA',
        regional: 'REG-OESTE-DEMO',
        divisao: 'DIV-AUTO-04',
        tipo: 'PMP',
        tarefa: 'Calibração de relés de proteção no Painel Simulado P-19',
        executor: '-N/A-',
        frota: '',
        coordenador: 'Coord. Demo D',
        dataInicio: DateTime(2026, 12, 12, 9, 0),
        dataFim: DateTime(2026, 12, 22, 17, 0),
      ),
      Task(
        id: 'fict-005',
        status: 'CONC',
        regional: 'REG-SUL-DEMO',
        divisao: 'DIV-MANUT-01',
        tipo: 'PMP',
        tarefa: 'Ensaio concluído no Disjuntor Fictício DJ-03',
        executor: 'Equipe Fictícia Delta',
        frota: 'FR-305',
        coordenador: 'Coord. Demo A',
        dataInicio: DateTime(2026, 12, 1, 8, 0),
        dataFim: DateTime(2026, 12, 3, 17, 0),
      ),
    ];
  }

  const viewportCases = <_ViewportCase>[
    _ViewportCase(
      label: '320x640 @ 200%',
      size: Size(320, 640),
      textScale: 2.0,
      expectedSummaryColumns: 1,
    ),
    _ViewportCase(
      label: '390x844 @ 160%',
      size: Size(390, 844),
      textScale: 1.6,
      expectedSummaryColumns: 2,
    ),
    _ViewportCase(
      label: '768x900 @ 160%',
      size: Size(768, 900),
      textScale: 1.6,
      expectedSummaryColumns: 2,
    ),
    _ViewportCase(
      label: '1440x900 @ 100%',
      size: Size(1440, 900),
      textScale: 1.0,
      expectedSummaryColumns: 4,
    ),
  ];

  Future<List<FlutterErrorDetails>> pumpAlertsHarness(
    WidgetTester tester, {
    required ThemeData theme,
    required Size size,
    required double textScale,
    required List<Task> tasks,
    String activeRole = 'root_ficticio',
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final capturedErrors = <FlutterErrorDetails>[];
    final previousOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      capturedErrors.add(details);
    };

    try {
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme,
          builder: (context, child) {
            return MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            );
          },
          home: Scaffold(
            body: _FictitiousRoleGate(
              activeRole: activeRole,
              authorizedRoles: const {'root_ficticio'},
              child: AlertsView(
                filteredTasks: tasks,
                referenceNow: referenceNow,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    } finally {
      FlutterError.onError = previousOnError;
    }

    return capturedErrors;
  }

  void expectSummaryCardUnclipped(
    WidgetTester tester, {
    required Key cardKey,
    required String label,
    required String value,
    required double viewportWidth,
  }) {
    final cardFinder = find.byKey(cardKey);
    expect(cardFinder, findsOneWidget);

    final cardRect = tester.getRect(cardFinder);
    expect(cardRect.left, greaterThanOrEqualTo(-0.5));
    expect(cardRect.right, lessThanOrEqualTo(viewportWidth + 0.5));

    final labelFinder = find.descendant(
      of: cardFinder,
      matching: find.text(label),
    );
    final valueFinder = find.descendant(
      of: cardFinder,
      matching: find.text(value),
    );
    expect(labelFinder, findsOneWidget);
    expect(valueFinder, findsOneWidget);

    final labelRect = tester.getRect(labelFinder);
    final valueRect = tester.getRect(valueFinder);

    expect(labelRect.top, greaterThanOrEqualTo(cardRect.top - 0.5));
    expect(labelRect.bottom, lessThanOrEqualTo(cardRect.bottom + 0.5));
    expect(labelRect.left, greaterThanOrEqualTo(cardRect.left - 0.5));
    expect(labelRect.right, lessThanOrEqualTo(cardRect.right + 0.5));

    expect(valueRect.top, greaterThanOrEqualTo(cardRect.top - 0.5));
    expect(valueRect.bottom, lessThanOrEqualTo(cardRect.bottom + 0.5));
    expect(valueRect.left, greaterThanOrEqualTo(cardRect.left - 0.5));
    expect(valueRect.right, lessThanOrEqualTo(cardRect.right + 0.5));
  }

  void expectSummaryGridColumns(WidgetTester tester, int expectedColumns) {
    final criticalRect = tester.getRect(
      find.byKey(const ValueKey('alerts_summary_card_critical')),
    );
    final warningsRect = tester.getRect(
      find.byKey(const ValueKey('alerts_summary_card_warnings')),
    );
    final infoRect = tester.getRect(
      find.byKey(const ValueKey('alerts_summary_card_info')),
    );
    final totalRect = tester.getRect(
      find.byKey(const ValueKey('alerts_summary_card_total')),
    );

    if (expectedColumns == 1) {
      expect(criticalRect.bottom, lessThan(warningsRect.top));
      expect(warningsRect.bottom, lessThan(infoRect.top));
      expect(infoRect.bottom, lessThan(totalRect.top));
      expect((criticalRect.left - warningsRect.left).abs(), lessThan(1.0));
    } else if (expectedColumns == 2) {
      expect((criticalRect.top - warningsRect.top).abs(), lessThan(1.0));
      expect((criticalRect.height - warningsRect.height).abs(), lessThan(1.0));
      expect(criticalRect.right, lessThan(warningsRect.left));
      expect(infoRect.top, greaterThan(criticalRect.bottom));
      expect((infoRect.top - totalRect.top).abs(), lessThan(1.0));
      expect((infoRect.height - totalRect.height).abs(), lessThan(1.0));
      expect(infoRect.right, lessThan(totalRect.left));
    } else {
      expect((criticalRect.top - warningsRect.top).abs(), lessThan(1.0));
      expect((warningsRect.top - infoRect.top).abs(), lessThan(1.0));
      expect((infoRect.top - totalRect.top).abs(), lessThan(1.0));
      expect(criticalRect.right, lessThan(warningsRect.left));
      expect(warningsRect.right, lessThan(infoRect.left));
      expect(infoRect.right, lessThan(totalRect.left));
      expect((criticalRect.height - totalRect.height).abs(), lessThan(1.0));
    }
  }

  void expectCategoriesAndSeverityRules(WidgetTester tester) {
    expect(find.text('Alertas e Notificações'), findsOneWidget);
    expect(find.text('3 crítico(s)'), findsOneWidget);
    expect(find.byType(TFStatusBadge), findsOneWidget);

    expect(
      find.descendant(
        of: find.byKey(const ValueKey('alerts_section_critical')),
        matching: find.text('Alertas Críticos'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('alerts_section_warnings')),
        matching: find.text('Avisos Importantes'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('alerts_section_info')),
        matching: find.text('Informações'),
      ),
      findsOneWidget,
    );

    final criticalList = find.byKey(const ValueKey('alerts_list_critical'));
    expect(
      find.descendant(of: criticalList, matching: find.text('Resumo de Atrasos')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: criticalList,
        matching: find.text(
          '2 atividade(s) atrasada(s) requerem atenção imediata',
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: criticalList,
        matching: find.text('Atividade Atrasada'),
      ),
      findsNWidgets(2),
    );
    expect(
      find.descendant(
        of: criticalList,
        matching: find.text('A atividade está 5 dia(s) atrasada'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: criticalList,
        matching: find.text('Vencimento: 8/12/2026'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: criticalList,
        matching: find.text('A atividade está 2 dia(s) atrasada'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: criticalList,
        matching: find.text('Vencimento: 11/12/2026'),
      ),
      findsOneWidget,
    );

    final warningsList = find.byKey(const ValueKey('alerts_list_warnings'));
    expect(
      find.descendant(
        of: warningsList,
        matching: find.text('Manutenção Preventiva Próxima'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: warningsList,
        matching: find.text('Manutenção preventiva em 3 dia(s)'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: warningsList,
        matching: find.text('Data: 16/12/2026'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: warningsList,
        matching: find.text('Atividade sem Executor'),
      ),
      findsNWidgets(2),
    );

    final infoList = find.byKey(const ValueKey('alerts_list_info'));
    expect(
      find.descendant(
        of: infoList,
        matching: find.text('Frota não especificada'),
      ),
      findsNWidgets(2),
    );
    expect(
      find.descendant(
        of: infoList,
        matching: find.text(
          'Calibração de relés de proteção no Painel Simulado P-19',
        ),
      ),
      findsOneWidget,
    );

    expect(
      find.text('Ensaio concluído no Disjuntor Fictício DJ-03'),
      findsNothing,
    );
  }

  Future<void> expectScrollReachesAllCategories(
    WidgetTester tester,
    Size viewportSize,
  ) async {
    final lastInfoTaskFinder = find.descendant(
      of: find.byKey(const ValueKey('alerts_list_info')),
      matching: find.text(
        'Calibração de relés de proteção no Painel Simulado P-19',
      ),
    );
    expect(lastInfoTaskFinder, findsOneWidget);

    await tester.ensureVisible(lastInfoTaskFinder);
    await tester.pumpAndSettle();

    final lastInfoRect = tester.getRect(lastInfoTaskFinder);
    expect(lastInfoRect.top, greaterThanOrEqualTo(-0.5));
    expect(lastInfoRect.bottom, lessThanOrEqualTo(viewportSize.height + 0.5));
    expect(lastInfoRect.left, greaterThanOrEqualTo(-0.5));
    expect(lastInfoRect.right, lessThanOrEqualTo(viewportSize.width + 0.5));

    final headerFinder = find.byKey(const ValueKey('alerts_header'));
    await tester.ensureVisible(headerFinder);
    await tester.pumpAndSettle();

    final headerRect = tester.getRect(headerFinder);
    expect(headerRect.top, greaterThanOrEqualTo(-0.5));
    expect(headerRect.right, lessThanOrEqualTo(viewportSize.width + 0.5));
  }

  group('AlertsView - restrição de papel fictício em memória', () {
    testWidgets('bloqueia papel fictício não autorizado e libera autorizado', (
      tester,
    ) async {
      final blockedErrors = await pumpAlertsHarness(
        tester,
        theme: TaskFlowTheme.light(),
        size: const Size(1440, 900),
        textScale: 1.0,
        tasks: buildFictitiousTasks(),
        activeRole: 'operador_ficticio',
      );
      expect(blockedErrors, isEmpty);
      expect(find.byType(AlertsView), findsNothing);
      expect(find.text('Acesso restrito ao papel autorizado'), findsOneWidget);

      final allowedErrors = await pumpAlertsHarness(
        tester,
        theme: TaskFlowTheme.light(),
        size: const Size(1440, 900),
        textScale: 1.0,
        tasks: buildFictitiousTasks(),
        activeRole: 'root_ficticio',
      );
      expect(allowedErrors, isEmpty);
      expect(find.byType(AlertsView), findsOneWidget);
    });
  });

  group('AlertsView - tema Claro (TFDS + identidade navy)', () {
    for (final viewport in viewportCases) {
      testWidgets(
        'renderiza sem overflow nem corte em ${viewport.label}',
        (tester) async {
          final errors = await pumpAlertsHarness(
            tester,
            theme: TaskFlowTheme.light(),
            size: viewport.size,
            textScale: viewport.textScale,
            tasks: buildFictitiousTasks(),
          );

          expect(
            errors,
            isEmpty,
            reason: errors.map((e) => e.exceptionAsString()).join('\n'),
          );
          expect(tester.takeException(), isNull);

          final headerContainer = tester.widget<Container>(
            find.byKey(const ValueKey('alerts_header')),
          );
          final headerDecoration = headerContainer.decoration as BoxDecoration?;
          expect(headerDecoration?.color, equals(TFPrimitiveColors.navy800));

          expectSummaryGridColumns(tester, viewport.expectedSummaryColumns);

          expectSummaryCardUnclipped(
            tester,
            cardKey: const ValueKey('alerts_summary_card_critical'),
            label: 'Críticos',
            value: '3',
            viewportWidth: viewport.size.width,
          );
          expectSummaryCardUnclipped(
            tester,
            cardKey: const ValueKey('alerts_summary_card_warnings'),
            label: 'Avisos',
            value: '3',
            viewportWidth: viewport.size.width,
          );
          expectSummaryCardUnclipped(
            tester,
            cardKey: const ValueKey('alerts_summary_card_info'),
            label: 'Informações',
            value: '2',
            viewportWidth: viewport.size.width,
          );
          expectSummaryCardUnclipped(
            tester,
            cardKey: const ValueKey('alerts_summary_card_total'),
            label: 'Total',
            value: '8',
            viewportWidth: viewport.size.width,
          );

          expectCategoriesAndSeverityRules(tester);
          await expectScrollReachesAllCategories(tester, viewport.size);
        },
      );
    }

    testWidgets('exibe estado vazio limpo nas três categorias no Claro', (
      tester,
    ) async {
      final errors = await pumpAlertsHarness(
        tester,
        theme: TaskFlowTheme.light(),
        size: const Size(320, 640),
        textScale: 2.0,
        tasks: const [],
      );

      expect(errors, isEmpty);
      expect(tester.takeException(), isNull);
      expect(find.text('Nenhum alerta nesta categoria'), findsNWidgets(3));
      expect(find.byType(TFStatusBadge), findsNothing);
      expectSummaryCardUnclipped(
        tester,
        cardKey: const ValueKey('alerts_summary_card_total'),
        label: 'Total',
        value: '0',
        viewportWidth: 320,
      );
    });
  });

  group('AlertsView - equivalência e isolamento em Escuro e AXIA', () {
    final parityThemes = <String, ThemeData>{
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    };

    for (final themeEntry in parityThemes.entries) {
      for (final viewport in viewportCases) {
        testWidgets(
          '${themeEntry.key} preserva identidade e evita overflow em ${viewport.label}',
          (tester) async {
            final errors = await pumpAlertsHarness(
              tester,
              theme: themeEntry.value,
              size: viewport.size,
              textScale: viewport.textScale,
              tasks: buildFictitiousTasks(),
            );

            expect(
              errors,
              isEmpty,
              reason: errors.map((e) => e.exceptionAsString()).join('\n'),
            );
            expect(tester.takeException(), isNull);

            final headerContainer = tester.widget<Container>(
              find.byKey(const ValueKey('alerts_header')),
            );
            expect(headerContainer.decoration, isNull);
            expect(find.byType(TFCard), findsWidgets);

            expectSummaryGridColumns(tester, viewport.expectedSummaryColumns);

            expectSummaryCardUnclipped(
              tester,
              cardKey: const ValueKey('alerts_summary_card_critical'),
              label: 'Críticos',
              value: '3',
              viewportWidth: viewport.size.width,
            );
            expectSummaryCardUnclipped(
              tester,
              cardKey: const ValueKey('alerts_summary_card_warnings'),
              label: 'Avisos',
              value: '3',
              viewportWidth: viewport.size.width,
            );
            expectSummaryCardUnclipped(
              tester,
              cardKey: const ValueKey('alerts_summary_card_info'),
              label: 'Informações',
              value: '2',
              viewportWidth: viewport.size.width,
            );
            expectSummaryCardUnclipped(
              tester,
              cardKey: const ValueKey('alerts_summary_card_total'),
              label: 'Total',
              value: '8',
              viewportWidth: viewport.size.width,
            );

            expectCategoriesAndSeverityRules(tester);
            await expectScrollReachesAllCategories(tester, viewport.size);
          },
        );
      }
    }
  });
}
