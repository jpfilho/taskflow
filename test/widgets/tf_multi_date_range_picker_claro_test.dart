// ignore_for_file: avoid_relative_lib_imports

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../lib/design_system/components/inputs/tf_date_range_picker.dart';
import '../../lib/design_system/foundations/tf_colors.dart';
import '../../lib/design_system/theme/taskflow_theme.dart';

class _ViewportCase {
  final String label;
  final Size size;
  final double textScale;
  final bool expectCompactMonthLabel;

  const _ViewportCase({
    required this.label,
    required this.size,
    required this.textScale,
    required this.expectCompactMonthLabel,
  });
}

const List<_ViewportCase> _referenceViewports = [
  _ViewportCase(
    label: '320x640 @ 200%',
    size: Size(320, 640),
    textScale: 2.0,
    expectCompactMonthLabel: true,
  ),
  _ViewportCase(
    label: '390x844 @ 160%',
    size: Size(390, 844),
    textScale: 1.6,
    expectCompactMonthLabel: false,
  ),
  _ViewportCase(
    label: '768x900 @ 160%',
    size: Size(768, 900),
    textScale: 1.6,
    expectCompactMonthLabel: false,
  ),
  _ViewportCase(
    label: '1440x900 @ 100%',
    size: Size(1440, 900),
    textScale: 1.0,
    expectCompactMonthLabel: false,
  ),
];

void main() {
  Future<void> configureViewport(
    WidgetTester tester, {
    required Size size,
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Future<void> runWithErrorAndSemanticsGuard(
    WidgetTester tester,
    Future<void> Function(List<FlutterErrorDetails> errors) body,
  ) async {
    final errors = <FlutterErrorDetails>[];
    final previousOnError = FlutterError.onError;
    final semantics = tester.ensureSemantics();
    FlutterError.onError = (details) {
      errors.add(details);
    };
    try {
      await body(errors);
    } finally {
      FlutterError.onError = previousOnError;
      semantics.dispose();
    }
  }

  Future<void> pumpPickerHost(
    WidgetTester tester, {
    required ThemeData theme,
    required double textScale,
    required ValueChanged<List<DateTimeRange>?> onResult,
    DateTimeRange? initialDateRange,
    DateTime? firstDate,
    DateTime? lastDate,
    String? helpText,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        builder: (context, child) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          );
        },
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () async {
                  final result = await showTFMultiDateRangePicker(
                    context: context,
                    initialDateRange: initialDateRange,
                    firstDate: firstDate,
                    lastDate: lastDate,
                    helpText: helpText,
                  );
                  onResult(result);
                },
                child: const Text('Abrir seletor fictício'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openPicker(WidgetTester tester) async {
    await tester.tap(find.text('Abrir seletor fictício'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
  }

  Finder dayFinder(int day) =>
      find.descendant(of: find.byType(Dialog), matching: find.text('$day'));

  Finder addPeriodButtonFinder() => find.widgetWithText(
        OutlinedButton,
        'Adicionar período e marcar outro',
      );

  Finder cancelButtonFinder() => find.widgetWithText(TextButton, 'Cancelar');

  Finder footerSaveButtonFinder(String label) =>
      find.widgetWithText(ElevatedButton, label);

  Future<void> scrollAndTap(WidgetTester tester, Finder finder) async {
    expect(finder, findsOneWidget);
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  bool isTargetFocused(Finder target) {
    final primaryFocus = FocusManager.instance.primaryFocus;
    // Desconsidera FocusScopeNode, que representa o escopo e não o alvo individual.
    if (primaryFocus == null || primaryFocus is FocusScopeNode) {
      return false;
    }
    final primaryContext = primaryFocus.context;
    if (primaryContext == null) return false;
    final matches = target.evaluate();
    if (matches.isEmpty) return false;
    final targetElement = matches.first;
    if (primaryContext == targetElement) return true;

    var found = false;
    primaryContext.visitAncestorElements((ancestor) {
      if (ancestor == targetElement) {
        found = true;
        return false;
      }
      return true;
    });
    if (found) return true;

    targetElement.visitAncestorElements((ancestor) {
      final widget = ancestor.widget;
      if (widget is FocusScope ||
          (widget is Focus && widget.focusNode is FocusScopeNode)) {
        return false;
      }
      if (ancestor == primaryContext) {
        found = true;
        return false;
      }
      return true;
    });
    return found;
  }

  Future<bool> moveFocusByKeyboard(
    WidgetTester tester,
    Finder target, {
    bool backward = false,
    int maxSteps = 80,
  }) async {
    // Sempre envia pelo menos uma tecla real, sem saída antecipada por foco existente.
    for (var i = 0; i < maxSteps; i++) {
      if (backward) {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        try {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        } finally {
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        }
      } else {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      }
      await tester.pumpAndSettle();
      if (isTargetFocused(target)) {
        return true;
      }
    }
    return false;
  }

  void expectVisibleInScrollViewport(
    WidgetTester tester,
    Finder scrollViewFinder,
    Finder target,
    String description,
  ) {
    final viewportRect = tester.getRect(scrollViewFinder);
    final targetRect = tester.getRect(target);
    final intersection = viewportRect.intersect(targetRect);
    expect(
      !intersection.isEmpty &&
          intersection.width > 0 &&
          intersection.height > 0,
      isTrue,
      reason: '$description deve ter interseção real com o viewport da rolagem '
          '(viewport=$viewportRect, target=$targetRect).',
    );
    expect(
      viewportRect.contains(targetRect.center),
      isTrue,
      reason: '$description deve manter o centro visível no viewport da rolagem '
          '(viewport=$viewportRect, target=$targetRect).',
    );
    expect(
      targetRect.top >= viewportRect.top - 1.0 &&
          targetRect.bottom <= viewportRect.bottom + 1.0,
      isTrue,
      reason: '$description deve permanecer verticalmente dentro do viewport da rolagem '
          '(viewport=$viewportRect, target=$targetRect).',
    );
  }

  group('showTFMultiDateRangePicker - Tema Claro e responsividade', () {
    for (final viewport in _referenceViewports) {
      testWidgets(
        'sem overflow e controles alcançáveis por rolagem em ${viewport.label}',
        (tester) async {
          await runWithErrorAndSemanticsGuard(tester, (errors) async {
            await configureViewport(tester, size: viewport.size);

            List<DateTimeRange>? picked;
            // Agosto de 2026 tem 6 semanas (dia 1 no sábado, dias 30 e 31 na última semana).
            await pumpPickerHost(
              tester,
              theme: TaskFlowTheme.light(),
              textScale: viewport.textScale,
              initialDateRange: DateTimeRange(
                start: DateTime(2026, 8, 3),
                end: DateTime(2026, 8, 5),
              ),
              firstDate: DateTime(2026, 8, 1),
              lastDate: DateTime(2026, 9, 30),
              helpText: 'Períodos fictícios de escala',
              onResult: (value) => picked = value,
            );

            await openPicker(tester);

            // Verifica adaptação do rótulo do mês sem overflow.
            if (viewport.expectCompactMonthLabel) {
              expect(find.text('ago. 2026'), findsOneWidget);
            } else {
              expect(
                find.text('agosto de 2026').evaluate().isNotEmpty ||
                    find.text('ago. 2026').evaluate().isNotEmpty,
                isTrue,
              );
            }
            expect(find.bySemanticsLabel('agosto de 2026'), findsOneWidget);

            // Navegação entre meses (próximo e anterior).
            await scrollAndTap(tester, find.byTooltip('Próximo mês'));
            expect(find.bySemanticsLabel('setembro de 2026'), findsOneWidget);
            await scrollAndTap(tester, find.byTooltip('Mês anterior'));
            expect(find.bySemanticsLabel('agosto de 2026'), findsOneWidget);

            // Alcance da última semana (dias 30 e 31) e adição de período.
            await scrollAndTap(tester, dayFinder(30));
            await scrollAndTap(tester, dayFinder(31));
            await scrollAndTap(tester, addPeriodButtonFinder());

            expect(find.text('30/8 - 31/8/2026'), findsOneWidget);

            // Remoção do período adicionado.
            await scrollAndTap(
              tester,
              find.byTooltip('Remover período 30/8 - 31/8/2026'),
            );
            expect(find.text('30/8 - 31/8/2026'), findsNothing);

            // Seleciona novamente e comprova alcance de Cancelar e Salvar.
            await scrollAndTap(tester, dayFinder(30));
            await scrollAndTap(tester, dayFinder(31));

            await tester.ensureVisible(cancelButtonFinder());
            await tester.pumpAndSettle();
            expect(cancelButtonFinder(), findsOneWidget);

            await scrollAndTap(tester, footerSaveButtonFinder('Salvar'));

            expect(picked, isNotNull);
            expect(picked, hasLength(1));
            expect(picked!.first.start, DateTime(2026, 8, 30));
            expect(picked!.first.end, DateTime(2026, 8, 31));
            expect(errors, isEmpty);
            expect(tester.takeException(), isNull);
          });
        },
      );
    }

    testWidgets(
      'preserva tokens TFDS, identidade navy no tema Claro e rótulo completo no desktop',
      (tester) async {
        await runWithErrorAndSemanticsGuard(tester, (errors) async {
          await configureViewport(tester, size: const Size(1440, 900));

          await pumpPickerHost(
            tester,
            theme: TaskFlowTheme.light(),
            textScale: 1.0,
            initialDateRange: DateTimeRange(
              start: DateTime(2026, 8, 3),
              end: DateTime(2026, 8, 5),
            ),
            firstDate: DateTime(2026, 8, 1),
            lastDate: DateTime(2026, 9, 30),
            helpText: 'Escala fictícia Claro',
            onResult: (_) {},
          );

          await openPicker(tester);

          expect(find.text('agosto de 2026'), findsOneWidget);

          final dialog = tester.widget<Dialog>(find.byType(Dialog));
          expect(dialog.backgroundColor, TFSemanticColors.light().surfaceElevated);

          final headerContainer = tester.widget<Container>(
            find
                .ancestor(
                  of: find.text('Escala fictícia Claro'),
                  matching: find.byType(Container),
                )
                .first,
          );
          expect(headerContainer.color, TFPrimitiveColors.navy800);

          final saveButton = tester.widget<ElevatedButton>(
            footerSaveButtonFinder('Salvar'),
          );
          final resolvedSaveBg = saveButton.style?.backgroundColor?.resolve({});
          expect(resolvedSaveBg, TFPrimitiveColors.navy800);

          final weekdayText = tester.widget<Text>(
            find.descendant(of: find.byType(Dialog), matching: find.text('D')).first,
          );
          expect(weekdayText.style?.color, TFSemanticColors.light().textSecondary);

          final normalDayText = tester.widget<Text>(dayFinder(10));
          expect(normalDayText.style?.color, TFSemanticColors.light().textPrimary);

          expect(errors, isEmpty);
          expect(tester.takeException(), isNull);
        });
      },
    );

    testWidgets(
      'comprova alcance via Tab e Shift+Tab de navegação, última semana, Adicionar, remoção, Cancelar e Salvar em 320x640/200%',
      (tester) async {
        await runWithErrorAndSemanticsGuard(tester, (errors) async {
          await configureViewport(tester, size: const Size(320, 640));

          await pumpPickerHost(
            tester,
            theme: TaskFlowTheme.light(),
            textScale: 2.0,
            initialDateRange: DateTimeRange(
              start: DateTime(2026, 8, 3),
              end: DateTime(2026, 8, 5),
            ),
            firstDate: DateTime(2026, 8, 1),
            lastDate: DateTime(2026, 9, 30),
            helpText: 'Acessibilidade teclado fictícia',
            onResult: (_) {},
          );

          await openPicker(tester);

          final scrollViewFinder = find.descendant(
            of: find.byType(Dialog),
            matching: find.byType(SingleChildScrollView),
          );
          expect(scrollViewFinder, findsOneWidget);

          final scrollableFinder = find.descendant(
            of: scrollViewFinder,
            matching: find.byType(Scrollable),
          );
          expect(scrollableFinder, findsOneWidget);
          final scrollState = tester.state<ScrollableState>(scrollableFinder);

          // Adiciona o período inicial e marca a última semana como rascunho ativo
          // para que todos os controles estejam habilitados na sequência de teclado.
          await scrollAndTap(tester, addPeriodButtonFinder());
          await scrollAndTap(tester, dayFinder(30));
          await scrollAndTap(tester, dayFinder(31));

          // Rola até o fim antes do teclado para reproduzir o cenário real em que
          // o topo fica fora da tela, sem corrigir a rolagem durante Tab/Shift+Tab.
          scrollState.position.jumpTo(scrollState.position.maxScrollExtent);
          await tester.pumpAndSettle();
          expect(scrollState.position.pixels, greaterThan(0));

          final targets = <MapEntry<String, Finder>>[
            MapEntry('Mês anterior', find.byTooltip('Mês anterior')),
            MapEntry('Próximo mês', find.byTooltip('Próximo mês')),
            MapEntry(
              'Última semana (dia 31)',
              find.ancestor(of: dayFinder(31), matching: find.byType(InkWell)),
            ),
            MapEntry('Adicionar período', addPeriodButtonFinder()),
            MapEntry(
              'Remover período',
              find.byTooltip('Remover período 3/8 - 5/8/2026'),
            ),
            MapEntry('Cancelar', cancelButtonFinder()),
            MapEntry('Salvar', footerSaveButtonFinder('Salvar (2)')),
          ];

          // Avanço por Tab passando por todos os controles.
          for (final entry in targets) {
            final reached = await moveFocusByKeyboard(tester, entry.value);
            expect(
              reached,
              isTrue,
              reason: 'Controle "${entry.key}" deve ser alcançável via Tab.',
            );
            expectVisibleInScrollViewport(
              tester,
              scrollViewFinder,
              entry.value,
              'Controle "${entry.key}" após Tab',
            );
          }

          final bottomOffsetAfterForward = scrollState.position.pixels;
          expect(bottomOffsetAfterForward, greaterThan(0));

          // Wrap-around por Tab do fim do diálogo de volta ao topo (Mês anterior).
          final wrappedToPreviousMonth = await moveFocusByKeyboard(
            tester,
            targets.first.value,
          );
          expect(
            wrappedToPreviousMonth,
            isTrue,
            reason:
                'Tab no fim do diálogo deve retornar ao topo alcançando "Mês anterior".',
          );
          expectVisibleInScrollViewport(
            tester,
            scrollViewFinder,
            targets.first.value,
            'Controle "Mês anterior" após wrap-around por Tab',
          );
          final topOffsetAfterWrap = scrollState.position.pixels;
          expect(topOffsetAfterWrap, lessThan(bottomOffsetAfterForward));

          // Retorno por Shift+Tab por todos os controles em ordem inversa,
          // incluindo wrap-around do topo de volta ao rodapé "Salvar".
          for (final entry in targets.reversed) {
            final reached = await moveFocusByKeyboard(
              tester,
              entry.value,
              backward: true,
            );
            expect(
              reached,
              isTrue,
              reason:
                  'Controle "${entry.key}" deve ser alcançável no retorno via Shift+Tab.',
            );
            expectVisibleInScrollViewport(
              tester,
              scrollViewFinder,
              entry.value,
              'Controle "${entry.key}" após Shift+Tab',
            );
            if (entry.key == 'Salvar') {
              expect(scrollState.position.pixels, greaterThan(topOffsetAfterWrap));
            }
          }

          expect(errors, isEmpty);
          expect(tester.takeException(), isNull);
        });
      },
    );

    testWidgets(
      'lista crescente, segundo intervalo em ordem inversa, deduplicação, remoção, limites, horários e ordem de retorno',
      (tester) async {
        await runWithErrorAndSemanticsGuard(tester, (errors) async {
          await configureViewport(tester, size: const Size(320, 640));

          List<DateTimeRange>? picked;
          await pumpPickerHost(
            tester,
            theme: TaskFlowTheme.light(),
            textScale: 2.0,
            initialDateRange: DateTimeRange(
              start: DateTime(2026, 8, 3, 14, 30),
              end: DateTime(2026, 8, 5, 19, 45),
            ),
            firstDate: DateTime(2026, 8, 2),
            lastDate: DateTime(2026, 9, 25),
            helpText: 'Fluxo completo fictício',
            onResult: (value) => picked = value,
          );

          await openPicker(tester);

          // Limite inferior: não retrocede antes de agosto/2026 e dia 1 está desabilitado.
          await scrollAndTap(tester, find.byTooltip('Mês anterior'));
          expect(find.bySemanticsLabel('agosto de 2026'), findsOneWidget);
          await scrollAndTap(tester, dayFinder(1));
          expect(find.text('3 de ago. – 5 de ago.'), findsOneWidget);

          // 1º período adicionado.
          await scrollAndTap(tester, addPeriodButtonFinder());
          expect(find.text('3/8 - 5/8/2026'), findsOneWidget);

          // 2º período selecionado em ordem inversa (15 -> 10).
          await scrollAndTap(tester, dayFinder(15));
          await scrollAndTap(tester, dayFinder(10));
          expect(find.text('10 de ago. – 15 de ago.'), findsOneWidget);
          await scrollAndTap(tester, addPeriodButtonFinder());
          expect(find.text('10/8 - 15/8/2026'), findsOneWidget);

          // Deduplicação ao tentar adicionar o mesmo período novamente (10 -> 15).
          await scrollAndTap(tester, dayFinder(10));
          await scrollAndTap(tester, dayFinder(15));
          await scrollAndTap(tester, addPeriodButtonFinder());
          expect(find.text('10/8 - 15/8/2026'), findsOneWidget);

          // 3º período na última semana (lista crescente).
          await scrollAndTap(tester, dayFinder(30));
          await scrollAndTap(tester, dayFinder(31));
          await scrollAndTap(tester, addPeriodButtonFinder());
          expect(find.text('30/8 - 31/8/2026'), findsOneWidget);
          expect(footerSaveButtonFinder('Salvar (3)'), findsOneWidget);

          // Remoção do período intermediário (10/8 - 15/8/2026).
          await scrollAndTap(
            tester,
            find.byTooltip('Remover período 10/8 - 15/8/2026'),
          );
          expect(find.text('10/8 - 15/8/2026'), findsNothing);
          expect(find.text('3/8 - 5/8/2026'), findsOneWidget);
          expect(find.text('30/8 - 31/8/2026'), findsOneWidget);
          expect(footerSaveButtonFinder('Salvar (2)'), findsOneWidget);

          // Deduplicação no rascunho ativo antes de salvar (3 -> 5 já adicionado).
          await scrollAndTap(tester, dayFinder(3));
          await scrollAndTap(tester, dayFinder(5));
          expect(footerSaveButtonFinder('Salvar (2)'), findsOneWidget);

          // Navega para setembro/2026 e valida limite superior (não passa de setembro, dia 26 desabilitado).
          await scrollAndTap(tester, find.byTooltip('Próximo mês'));
          expect(find.bySemanticsLabel('setembro de 2026'), findsOneWidget);
          await scrollAndTap(tester, find.byTooltip('Próximo mês'));
          expect(find.bySemanticsLabel('setembro de 2026'), findsOneWidget);

          await scrollAndTap(tester, dayFinder(20));
          await scrollAndTap(tester, dayFinder(26)); // desabilitado (> 25/09)
          await scrollAndTap(tester, dayFinder(22));
          expect(footerSaveButtonFinder('Salvar (3)'), findsOneWidget);

          // Salva e confere ordem de retorno e horários zerados (00:00:00).
          await scrollAndTap(tester, footerSaveButtonFinder('Salvar (3)'));

          expect(picked, isNotNull);
          expect(picked, hasLength(3));
          expect(picked![0], DateTimeRange(start: DateTime(2026, 8, 3), end: DateTime(2026, 8, 5)));
          expect(picked![1], DateTimeRange(start: DateTime(2026, 8, 30), end: DateTime(2026, 8, 31)));
          expect(picked![2], DateTimeRange(start: DateTime(2026, 9, 20), end: DateTime(2026, 9, 22)));
          for (final range in picked!) {
            expect(range.start.hour, 0);
            expect(range.start.minute, 0);
            expect(range.end.hour, 0);
            expect(range.end.minute, 0);
          }

          expect(errors, isEmpty);
          expect(tester.takeException(), isNull);
        });
      },
    );

    testWidgets(
      'cancelamento via Cancelar e via Fechar retorna null sem persistir seleções',
      (tester) async {
        await runWithErrorAndSemanticsGuard(tester, (errors) async {
          await configureViewport(tester, size: const Size(320, 640));

          var receivedCallback = false;
          List<DateTimeRange>? picked = [
            DateTimeRange(start: DateTime(2026, 1, 1), end: DateTime(2026, 1, 2)),
          ];

          await pumpPickerHost(
            tester,
            theme: TaskFlowTheme.light(),
            textScale: 2.0,
            initialDateRange: DateTimeRange(
              start: DateTime(2026, 8, 3),
              end: DateTime(2026, 8, 5),
            ),
            firstDate: DateTime(2026, 8, 1),
            lastDate: DateTime(2026, 9, 30),
            helpText: 'Cancelamento fictício',
            onResult: (value) {
              receivedCallback = true;
              picked = value;
            },
          );

          // Cancelar pelo botão de rodapé após adicionar período.
          await openPicker(tester);
          await scrollAndTap(tester, addPeriodButtonFinder());
          await scrollAndTap(tester, cancelButtonFinder());
          expect(receivedCallback, isTrue);
          expect(picked, isNull);

          // Cancelar pelo botão Fechar do cabeçalho.
          receivedCallback = false;
          picked = [
            DateTimeRange(start: DateTime(2026, 1, 1), end: DateTime(2026, 1, 2)),
          ];
          await openPicker(tester);
          await scrollAndTap(tester, find.byTooltip('Fechar'));
          expect(receivedCallback, isTrue);
          expect(picked, isNull);

          expect(errors, isEmpty);
          expect(tester.takeException(), isNull);
        });
      },
    );
  });

  group('showTFMultiDateRangePicker - Paridade Escuro e AXIA', () {
    final themeCases = <MapEntry<String, ThemeData>>[
      MapEntry('Escuro', TaskFlowTheme.dark()),
      MapEntry('AXIA', TaskFlowTheme.axia()),
    ];

    for (final themeCase in themeCases) {
      testWidgets(
        'paridade visual, sem overflow e fluxo completo no tema ${themeCase.key} em 320x640/200%',
        (tester) async {
          await runWithErrorAndSemanticsGuard(tester, (errors) async {
            await configureViewport(tester, size: const Size(320, 640));

            final expectedColors = themeCase.key == 'Escuro'
                ? TFSemanticColors.dark()
                : TFSemanticColors.axia();

            List<DateTimeRange>? picked;
            await pumpPickerHost(
              tester,
              theme: themeCase.value,
              textScale: 2.0,
              initialDateRange: DateTimeRange(
                start: DateTime(2026, 8, 4),
                end: DateTime(2026, 8, 6),
              ),
              firstDate: DateTime(2026, 8, 1),
              lastDate: DateTime(2026, 9, 30),
              helpText: 'Períodos fictícios ${themeCase.key}',
              onResult: (value) => picked = value,
            );

            await openPicker(tester);

            final dialog = tester.widget<Dialog>(find.byType(Dialog));
            expect(dialog.backgroundColor, expectedColors.surfaceElevated);

            final dayText = tester.widget<Text>(dayFinder(12));
            expect(dayText.style?.color, expectedColors.textPrimary);

            final headerContainer = tester.widget<Container>(
              find
                  .ancestor(
                    of: find.text('Períodos fictícios ${themeCase.key}'),
                    matching: find.byType(Container),
                  )
                  .first,
            );
            expect(headerContainer.color, TFPrimitiveColors.navy800);

            await scrollAndTap(tester, addPeriodButtonFinder());
            await scrollAndTap(tester, dayFinder(31));
            await scrollAndTap(tester, dayFinder(30));
            await scrollAndTap(tester, footerSaveButtonFinder('Salvar (2)'));

            expect(picked, isNotNull);
            expect(picked, hasLength(2));
            expect(
              picked![0],
              DateTimeRange(start: DateTime(2026, 8, 4), end: DateTime(2026, 8, 6)),
            );
            expect(
              picked![1],
              DateTimeRange(
                start: DateTime(2026, 8, 30),
                end: DateTime(2026, 8, 31),
              ),
            );

            expect(errors, isEmpty);
            expect(tester.takeException(), isNull);
          });
        },
      );
    }
  });
}
