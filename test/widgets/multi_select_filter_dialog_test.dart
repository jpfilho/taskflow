import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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

  group('UI-SHARED-005 — MultiSelectFilterDialog responsivo em Tema Claro', () {
    const fixtureOptions = <String>[
      'ALFA OPERAÇÃO 01',
      'BRAVO OPERAÇÃO 02',
      'CHARLIE OPERAÇÃO 03',
      'DELTA OPERAÇÃO 04',
      'ECO OPERAÇÃO 05',
      'FOXTROT OPERAÇÃO 06',
      'GOLF OPERAÇÃO 07',
      'HOTEL OPERAÇÃO 08',
    ];

    Finder findDialogVerticalScrollables() {
      return find.descendant(
        of: find.byType(MultiSelectFilterDialog),
        matching: find.byWidgetPredicate(
          (widget) => widget is Scrollable && widget.axis == Axis.vertical,
        ),
      );
    }

    Rect getDialogSurfaceRect(WidgetTester tester) {
      final surface = find
          .descendant(
            of: find.byType(Dialog),
            matching: find.byType(Material),
          )
          .first;
      return tester.getRect(surface);
    }

    void expectInsideAndClickable(
      WidgetTester tester,
      Finder finder, {
      required Rect usableViewport,
      required Rect dialogRect,
    }) {
      expect(finder, findsOneWidget);
      expect(finder.hitTestable(), findsOneWidget);

      final rect = tester.getRect(finder);
      expect(rect.width, greaterThan(0));
      expect(rect.height, greaterThan(0));
      expect(rect.left, greaterThanOrEqualTo(dialogRect.left - 0.5));
      expect(rect.right, lessThanOrEqualTo(dialogRect.right + 0.5));
      expect(rect.top, greaterThanOrEqualTo(dialogRect.top - 0.5));
      expect(rect.bottom, lessThanOrEqualTo(dialogRect.bottom + 0.5));
      expect(rect.bottom, lessThanOrEqualTo(usableViewport.bottom + 0.5));
      expect(rect.right, lessThanOrEqualTo(usableViewport.right + 0.5));
    }

    Future<void> pumpDialogHost(
      WidgetTester tester, {
      required ThemeData theme,
      required Size viewportSize,
      required double textScale,
      required double keyboardHeight,
      required bool responsiveActions,
      required Set<String> initialSelection,
      required ValueChanged<Set<String>> onSelectionChanged,
      required ValueChanged<Set<String>?> onDialogResult,
      List<String> options = fixtureOptions,
      String title = 'Filtrar Opções',
      String? searchHint = 'Pesquisar opção...',
    }) async {
      tester.view.physicalSize = viewportSize;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          builder: (context, child) {
            final data = MediaQuery.of(context);
            return MediaQuery(
              data: data.copyWith(
                textScaler: TextScaler.linear(textScale),
                viewInsets: EdgeInsets.only(bottom: keyboardHeight),
              ),
              child: child!,
            );
          },
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  final result = await showDialog<Set<String>>(
                    context: context,
                    builder: (_) => responsiveActions
                        ? MultiSelectFilterDialog(
                            title: title,
                            options: options,
                            selectedValues: initialSelection,
                            searchHint: searchHint,
                            responsiveActions: true,
                            onSelectionChanged: onSelectionChanged,
                          )
                        : MultiSelectFilterDialog(
                            title: title,
                            options: options,
                            selectedValues: initialSelection,
                            searchHint: searchHint,
                            onSelectionChanged: onSelectionChanged,
                          ),
                  );
                  onDialogResult(result);
                },
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      );
    }

    final claroScenarios = <({
      String name,
      Size viewportSize,
      double textScale,
      double keyboardHeight,
      bool expectDesktopLayout,
    })>[
      (
        name: '320x640 texto 200% teclado 260px',
        viewportSize: const Size(320, 640),
        textScale: 2.0,
        keyboardHeight: 260,
        expectDesktopLayout: false,
      ),
      (
        name: '390x844 texto 160% teclado 260px',
        viewportSize: const Size(390, 844),
        textScale: 1.6,
        keyboardHeight: 260,
        expectDesktopLayout: false,
      ),
      (
        name: '1440x900 texto 100% desktop',
        viewportSize: const Size(1440, 900),
        textScale: 1.0,
        keyboardHeight: 0,
        expectDesktopLayout: true,
      ),
    ];

    for (final responsiveActions in const <bool>[false, true]) {
      final modeLabel = responsiveActions
          ? 'com opt-in responsiveActions'
          : 'no construtor padrão';

      for (final scenario in claroScenarios) {
        testWidgets(
          'Fluxo completo no tema Claro ($modeLabel) em ${scenario.name}',
          (tester) async {
            final initialSelection = <String>{'DELTA OPERAÇÃO 04'};
            Set<String>? callbackResult;
            Set<String>? dialogResult;

            await pumpDialogHost(
              tester,
              theme: TaskFlowTheme.light(),
              viewportSize: scenario.viewportSize,
              textScale: scenario.textScale,
              keyboardHeight: scenario.keyboardHeight,
              responsiveActions: responsiveActions,
              initialSelection: initialSelection,
              onSelectionChanged: (selected) => callbackResult = selected,
              onDialogResult: (result) => dialogResult = result,
            );

            await tester.tap(find.text('Abrir'));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            final usableViewport = Rect.fromLTWH(
              0,
              0,
              scenario.viewportSize.width,
              scenario.viewportSize.height - scenario.keyboardHeight,
            );
            final dialogRect = getDialogSurfaceRect(tester);
            expect(
              dialogRect.bottom,
              lessThanOrEqualTo(usableViewport.bottom + 0.5),
            );
            expect(
              dialogRect.right,
              lessThanOrEqualTo(usableViewport.right + 0.5),
            );

            // Sem rolagens verticais concorrentes dentro do seletor
            final verticalScrollable = findDialogVerticalScrollables();
            expect(verticalScrollable, findsOneWidget);

            // Busca e ações de rodapé acessíveis e clicáveis inicialmente
            final searchFinder = find.byType(TextField);
            final cancelFinder = find.text('Cancelar');
            final applyFinder = find.text('Aplicar');
            expectInsideAndClickable(
              tester,
              searchFinder,
              usableViewport: usableViewport,
              dialogRect: dialogRect,
            );
            expectInsideAndClickable(
              tester,
              cancelFinder,
              usableViewport: usableViewport,
              dialogRect: dialogRect,
            );
            expectInsideAndClickable(
              tester,
              applyFinder,
              usableViewport: usableViewport,
              dialogRect: dialogRect,
            );

            final cancelRect = tester.getRect(cancelFinder);
            final applyRect = tester.getRect(applyFinder);
            expect(cancelRect.overlaps(applyRect), isFalse);

            if (scenario.expectDesktopLayout) {
              expect(dialogRect.width, closeTo(560.0, 0.5));
              expect(dialogRect.height, closeTo(900 * 0.86, 0.5));
              expect((cancelRect.center.dy - applyRect.center.dy).abs(), lessThan(4.0));
              expect(cancelRect.right, lessThan(applyRect.left));
            }

            // Rola até o último item e confirma busca + rodapé acessíveis durante rolagem
            final lastOptionFinder = find.text('HOTEL OPERAÇÃO 08');
            await tester.scrollUntilVisible(
              lastOptionFinder,
              60,
              scrollable: verticalScrollable,
            );
            await tester.ensureVisible(lastOptionFinder);
            await tester.pumpAndSettle();

            if (!scenario.expectDesktopLayout) {
              final scrollableState = tester.state<ScrollableState>(
                verticalScrollable,
              );
              expect(scrollableState.position.pixels, greaterThan(0));
            }

            expectInsideAndClickable(
              tester,
              lastOptionFinder,
              usableViewport: usableViewport,
              dialogRect: dialogRect,
            );
            expectInsideAndClickable(
              tester,
              searchFinder,
              usableViewport: usableViewport,
              dialogRect: dialogRect,
            );
            expectInsideAndClickable(
              tester,
              cancelFinder,
              usableViewport: usableViewport,
              dialogRect: dialogRect,
            );
            expectInsideAndClickable(
              tester,
              applyFinder,
              usableViewport: usableViewport,
              dialogRect: dialogRect,
            );

            // Seleciona item no fim da lista
            await tester.tap(lastOptionFinder);
            await tester.pumpAndSettle();

            // Usa busca diretamente mesmo estando rolado no final do conteúdo
            await tester.enterText(searchFinder, 'ALFA');
            await tester.pumpAndSettle();
            expect(find.text('BRAVO OPERAÇÃO 02'), findsNothing);

            final alfaFinder = find.text('ALFA OPERAÇÃO 01');
            await tester.ensureVisible(alfaFinder);
            await tester.pumpAndSettle();
            expectInsideAndClickable(
              tester,
              alfaFinder,
              usableViewport: usableViewport,
              dialogRect: dialogRect,
            );

            // Selecionar Todos seleciona apenas o recorte filtrado mantendo seleções anteriores
            final selectAllFinder = find.text('Selecionar Todos');
            await tester.ensureVisible(selectAllFinder);
            await tester.pumpAndSettle();
            expectInsideAndClickable(
              tester,
              selectAllFinder,
              usableViewport: usableViewport,
              dialogRect: dialogRect,
            );
            await tester.tap(selectAllFinder);
            await tester.pumpAndSettle();

            await tester.ensureVisible(find.text('3 selecionado(s)'));
            await tester.pumpAndSettle();
            expect(find.text('3 selecionado(s)'), findsOneWidget);

            // Desmarcar Todos com busca ativa remove apenas o item filtrado
            final deselectAllFinder = find.text('Desmarcar Todos');
            await tester.ensureVisible(deselectAllFinder);
            await tester.pumpAndSettle();
            expectInsideAndClickable(
              tester,
              deselectAllFinder,
              usableViewport: usableViewport,
              dialogRect: dialogRect,
            );
            await tester.tap(deselectAllFinder);
            await tester.pumpAndSettle();

            await tester.ensureVisible(find.text('2 selecionado(s)'));
            await tester.pumpAndSettle();
            expect(find.text('2 selecionado(s)'), findsOneWidget);

            // Limpar busca e aplicar retorno final
            final clearSearchFinder = find.byTooltip('Limpar');
            expectInsideAndClickable(
              tester,
              clearSearchFinder,
              usableViewport: usableViewport,
              dialogRect: dialogRect,
            );
            await tester.tap(clearSearchFinder);
            await tester.pumpAndSettle();
            expect(find.byTooltip('Limpar'), findsNothing);

            expectInsideAndClickable(
              tester,
              applyFinder,
              usableViewport: usableViewport,
              dialogRect: dialogRect,
            );
            await tester.tap(applyFinder);
            await tester.pumpAndSettle();

            expect(find.byType(MultiSelectFilterDialog), findsNothing);
            expect(
              callbackResult,
              equals({'DELTA OPERAÇÃO 04', 'HOTEL OPERAÇÃO 08'}),
            );
            expect(
              dialogResult,
              equals({'DELTA OPERAÇÃO 04', 'HOTEL OPERAÇÃO 08'}),
            );
            expect(tester.takeException(), isNull);
          },
        );
      }

      testWidgets(
        'Cancelar mantém valor anterior no tema Claro ($modeLabel) em 320x640 texto 200% teclado 260px',
        (tester) async {
          final initialSelection = <String>{'DELTA OPERAÇÃO 04'};
          var onSelectionChangedCalled = false;
          Set<String>? dialogResult = const <String>{'SENTINELA'};

          await pumpDialogHost(
            tester,
            theme: TaskFlowTheme.light(),
            viewportSize: const Size(320, 640),
            textScale: 2.0,
            keyboardHeight: 260,
            responsiveActions: responsiveActions,
            initialSelection: initialSelection,
            onSelectionChanged: (_) => onSelectionChangedCalled = true,
            onDialogResult: (result) => dialogResult = result,
          );

          await tester.tap(find.text('Abrir'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          const usableViewport = Rect.fromLTWH(0, 0, 320, 380);
          final dialogRect = getDialogSurfaceRect(tester);

          // Altera seleção temporária dentro do diálogo antes de cancelar
          final deselectAllFinder = find.text('Desmarcar Todos');
          await tester.ensureVisible(deselectAllFinder);
          await tester.pumpAndSettle();
          expectInsideAndClickable(
            tester,
            deselectAllFinder,
            usableViewport: usableViewport,
            dialogRect: dialogRect,
          );
          await tester.tap(deselectAllFinder);
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('0 selecionado(s)'));
          await tester.pumpAndSettle();
          expect(find.text('0 selecionado(s)'), findsOneWidget);

          final cancelFinder = find.text('Cancelar');
          expectInsideAndClickable(
            tester,
            cancelFinder,
            usableViewport: usableViewport,
            dialogRect: dialogRect,
          );
          await tester.tap(cancelFinder);
          await tester.pumpAndSettle();

          expect(find.byType(MultiSelectFilterDialog), findsNothing);
          expect(onSelectionChangedCalled, isFalse);
          expect(dialogResult, isNull);
          expect(initialSelection, equals({'DELTA OPERAÇÃO 04'}));
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'Estado vazio de busca no tema Claro compacto 320x640 texto 200% teclado 260px sem overflow',
      (tester) async {
        await pumpDialogHost(
          tester,
          theme: TaskFlowTheme.light(),
          viewportSize: const Size(320, 640),
          textScale: 2.0,
          keyboardHeight: 260,
          responsiveActions: false,
          initialSelection: const <String>{'DELTA OPERAÇÃO 04'},
          onSelectionChanged: (_) {},
          onDialogResult: (_) {},
        );

        await tester.tap(find.text('Abrir'));
        await tester.pumpAndSettle();

        const usableViewport = Rect.fromLTWH(0, 0, 320, 380);
        final dialogRect = getDialogSurfaceRect(tester);

        await tester.enterText(find.byType(TextField), 'SEM CORRESPONDENCIA');
        await tester.pumpAndSettle();

        final verticalScrollable = findDialogVerticalScrollables();
        expect(verticalScrollable, findsOneWidget);

        // Mensagem de ausência de resultados visível e acessível no scroll único
        final emptyMessageFinder = find.text('Nenhum empregado encontrado');
        await tester.scrollUntilVisible(
          emptyMessageFinder,
          60,
          scrollable: verticalScrollable,
        );
        await tester.ensureVisible(emptyMessageFinder);
        await tester.pumpAndSettle();
        expect(emptyMessageFinder, findsOneWidget);

        final emptyMessageRect = tester.getRect(emptyMessageFinder);
        expect(emptyMessageRect.width, greaterThan(0));
        expect(emptyMessageRect.height, greaterThan(0));
        expect(emptyMessageRect.left, greaterThanOrEqualTo(dialogRect.left - 0.5));
        expect(emptyMessageRect.right, lessThanOrEqualTo(dialogRect.right + 0.5));
        expect(emptyMessageRect.top, greaterThanOrEqualTo(dialogRect.top - 0.5));
        expect(emptyMessageRect.bottom, lessThanOrEqualTo(dialogRect.bottom + 0.5));
        expect(
          emptyMessageRect.bottom,
          lessThanOrEqualTo(usableViewport.bottom + 0.5),
        );

        // Ações em massa seguem alcançáveis ao rolar o mesmo scroll único
        final deselectAllFinder = find.text('Desmarcar Todos');
        await tester.scrollUntilVisible(
          deselectAllFinder,
          60,
          scrollable: verticalScrollable,
        );
        await tester.ensureVisible(deselectAllFinder);
        await tester.pumpAndSettle();
        expectInsideAndClickable(
          tester,
          deselectAllFinder,
          usableViewport: usableViewport,
          dialogRect: dialogRect,
        );

        // Mesmo rolado, busca (Limpar) e rodapé (Cancelar) permanecem clicáveis
        final clearSearchFinder = find.byTooltip('Limpar');
        expectInsideAndClickable(
          tester,
          clearSearchFinder,
          usableViewport: usableViewport,
          dialogRect: dialogRect,
        );
        final cancelFinder = find.text('Cancelar');
        expectInsideAndClickable(
          tester,
          cancelFinder,
          usableViewport: usableViewport,
          dialogRect: dialogRect,
        );

        // Limpa busca e confirma restauração da lista antes de cancelar
        await tester.tap(clearSearchFinder);
        await tester.pumpAndSettle();
        expect(find.byTooltip('Limpar'), findsNothing);
        expect(emptyMessageFinder, findsNothing);

        final restoredOptionFinder = find.text('ALFA OPERAÇÃO 01');
        await tester.scrollUntilVisible(
          restoredOptionFinder,
          60,
          scrollable: verticalScrollable,
        );
        await tester.ensureVisible(restoredOptionFinder);
        await tester.pumpAndSettle();
        expectInsideAndClickable(
          tester,
          restoredOptionFinder,
          usableViewport: usableViewport,
          dialogRect: dialogRect,
        );

        await tester.tap(cancelFinder);
        await tester.pumpAndSettle();
        expect(find.byType(MultiSelectFilterDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    for (final responsiveActions in const <bool>[false, true]) {
      final modeLabel = responsiveActions
          ? 'com opt-in responsiveActions'
          : 'no construtor padrão';

      testWidgets(
        'Título longo quebra inteiro sem reticências no tema Claro 320x640 texto 200% teclado 260px ($modeLabel)',
        (tester) async {
          const fullTitle = 'Filtrar centros de trabalho';
          final initialSelection = <String>{'DELTA OPERAÇÃO 04'};
          Set<String>? callbackResult;
          Set<String>? dialogResult;

          await pumpDialogHost(
            tester,
            theme: TaskFlowTheme.light(),
            viewportSize: const Size(320, 640),
            textScale: 2.0,
            keyboardHeight: 260,
            responsiveActions: responsiveActions,
            initialSelection: initialSelection,
            title: fullTitle,
            searchHint: 'Pesquisar centro de trabalho...',
            onSelectionChanged: (selected) => callbackResult = selected,
            onDialogResult: (result) => dialogResult = result,
          );

          await tester.tap(find.text('Abrir'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          const usableViewport = Rect.fromLTWH(0, 0, 320, 380);
          final dialogRect = getDialogSurfaceRect(tester);
          expect(
            dialogRect.bottom,
            lessThanOrEqualTo(usableViewport.bottom + 0.5),
          );
          expect(
            dialogRect.right,
            lessThanOrEqualTo(usableViewport.right + 0.5),
          );

          // Mede RenderParagraph para comprovar título completo quebrado em linhas sem reticências
          final titleFinder = find.text(fullTitle);
          expect(titleFinder, findsOneWidget);
          final titleWidget = tester.widget<Text>(titleFinder);
          expect(titleWidget.maxLines, isNull);
          expect(titleWidget.overflow, isNot(TextOverflow.ellipsis));

          final renderParagraph = tester.renderObject<RenderParagraph>(
            titleFinder,
          );
          expect(renderParagraph.didExceedMaxLines, isFalse);
          expect(renderParagraph.text.toPlainText(), equals(fullTitle));

          final wordMatches = RegExp(r'\S+').allMatches(fullTitle).toList();
          expect(wordMatches, isNotEmpty);
          final lineTops = <int>{};
          for (final match in wordMatches) {
            final wordBoxes = renderParagraph.getBoxesForSelection(
              TextSelection(baseOffset: match.start, extentOffset: match.end),
            );
            expect(wordBoxes, isNotEmpty);
            for (final box in wordBoxes) {
              expect(box.right - box.left, greaterThan(0));
              expect(box.left, greaterThanOrEqualTo(-0.5));
              expect(
                box.right,
                lessThanOrEqualTo(renderParagraph.size.width + 0.5),
              );
              expect(box.top, greaterThanOrEqualTo(-0.5));
              expect(
                box.bottom,
                lessThanOrEqualTo(renderParagraph.size.height + 0.5),
              );
              lineTops.add(box.top.round());
            }
          }
          expect(lineTops.length, greaterThanOrEqualTo(2));

          final lastCharBoxes = renderParagraph.getBoxesForSelection(
            const TextSelection(
              baseOffset: fullTitle.length - 1,
              extentOffset: fullTitle.length,
            ),
          );
          expect(lastCharBoxes, isNotEmpty);
          expect(
            lastCharBoxes.first.right - lastCharBoxes.first.left,
            greaterThan(0),
          );
          expect(
            lastCharBoxes.first.right,
            lessThanOrEqualTo(renderParagraph.size.width + 0.5),
          );
          expect(
            lastCharBoxes.first.bottom,
            lessThanOrEqualTo(renderParagraph.size.height + 0.5),
          );

          final titleRect = tester.getRect(titleFinder);
          expect(titleRect.left, greaterThanOrEqualTo(dialogRect.left - 0.5));
          expect(titleRect.right, lessThanOrEqualTo(dialogRect.right + 0.5));
          expect(titleRect.top, greaterThanOrEqualTo(dialogRect.top - 0.5));
          expect(titleRect.bottom, lessThanOrEqualTo(dialogRect.bottom + 0.5));

          // Busca, área de rolagem única e rodapé (Cancelar + Aplicar) simultaneamente visíveis
          final searchFinder = find.byType(TextField);
          final cancelFinder = find.text('Cancelar');
          final applyFinder = find.text('Aplicar');
          final closeFinder = find.byTooltip('Fechar');
          final verticalScrollable = findDialogVerticalScrollables();
          expect(verticalScrollable, findsOneWidget);

          expectInsideAndClickable(
            tester,
            closeFinder,
            usableViewport: usableViewport,
            dialogRect: dialogRect,
          );
          expectInsideAndClickable(
            tester,
            searchFinder,
            usableViewport: usableViewport,
            dialogRect: dialogRect,
          );
          expectInsideAndClickable(
            tester,
            cancelFinder,
            usableViewport: usableViewport,
            dialogRect: dialogRect,
          );
          expectInsideAndClickable(
            tester,
            applyFinder,
            usableViewport: usableViewport,
            dialogRect: dialogRect,
          );

          final searchRect = tester.getRect(searchFinder);
          final scrollRect = tester.getRect(verticalScrollable);
          final cancelRect = tester.getRect(cancelFinder);
          final applyRect = tester.getRect(applyFinder);
          expect(cancelRect.overlaps(applyRect), isFalse);
          expect(titleRect.bottom, lessThanOrEqualTo(searchRect.top + 1.0));
          expect(scrollRect.height, greaterThan(80));
          expect(scrollRect.top, greaterThanOrEqualTo(searchRect.bottom - 1.0));
          expect(scrollRect.bottom, lessThanOrEqualTo(cancelRect.top + 1.0));

          // Fluxo real de rolagem, seleção, busca e retorno permanece inalterado
          final lastOptionFinder = find.text('HOTEL OPERAÇÃO 08');
          await tester.scrollUntilVisible(
            lastOptionFinder,
            60,
            scrollable: verticalScrollable,
          );
          await tester.ensureVisible(lastOptionFinder);
          await tester.pumpAndSettle();
          expect(
            tester.state<ScrollableState>(verticalScrollable).position.pixels,
            greaterThan(0),
          );
          expectInsideAndClickable(
            tester,
            lastOptionFinder,
            usableViewport: usableViewport,
            dialogRect: dialogRect,
          );
          await tester.tap(lastOptionFinder);
          await tester.pumpAndSettle();

          await tester.enterText(searchFinder, 'ALFA');
          await tester.pumpAndSettle();
          expect(find.text('BRAVO OPERAÇÃO 02'), findsNothing);

          final selectAllFinder = find.text('Selecionar Todos');
          await tester.scrollUntilVisible(
            selectAllFinder,
            -60,
            scrollable: verticalScrollable,
          );
          await tester.ensureVisible(selectAllFinder);
          await tester.pumpAndSettle();
          expectInsideAndClickable(
            tester,
            selectAllFinder,
            usableViewport: usableViewport,
            dialogRect: dialogRect,
          );
          await tester.tap(selectAllFinder);
          await tester.pumpAndSettle();

          expectInsideAndClickable(
            tester,
            applyFinder,
            usableViewport: usableViewport,
            dialogRect: dialogRect,
          );
          await tester.tap(applyFinder);
          await tester.pumpAndSettle();

          expect(find.byType(MultiSelectFilterDialog), findsNothing);
          expect(
            callbackResult,
            equals({
              'DELTA OPERAÇÃO 04',
              'HOTEL OPERAÇÃO 08',
              'ALFA OPERAÇÃO 01',
            }),
          );
          expect(
            dialogResult,
            equals({
              'DELTA OPERAÇÃO 04',
              'HOTEL OPERAÇÃO 08',
              'ALFA OPERAÇÃO 01',
            }),
          );
          expect(tester.takeException(), isNull);
        },
      );
    }

    for (final entry in <String, ThemeData>{
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    }.entries) {
      for (final responsiveActions in const <bool>[false, true]) {
        final modeLabel = responsiveActions
            ? 'com opt-in responsiveActions'
            : 'no construtor padrão';

        testWidgets(
          'Tema ${entry.key} preserva layout desktop, ações clicáveis e retorno ($modeLabel)',
          (tester) async {
            Set<String>? callbackResult;
            Set<String>? dialogResult;

            await pumpDialogHost(
              tester,
              theme: entry.value,
              viewportSize: const Size(1440, 900),
              textScale: 1.0,
              keyboardHeight: 0,
              responsiveActions: responsiveActions,
              initialSelection: const <String>{'CHARLIE OPERAÇÃO 03'},
              onSelectionChanged: (selected) => callbackResult = selected,
              onDialogResult: (result) => dialogResult = result,
            );

            await tester.tap(find.text('Abrir'));
            await tester.pumpAndSettle();

            const usableViewport = Rect.fromLTWH(0, 0, 1440, 900);
            final dialogRect = getDialogSurfaceRect(tester);
            expect(dialogRect.width, closeTo(560.0, 0.5));
            expect(dialogRect.height, closeTo(900 * 0.86, 0.5));
            expect(findDialogVerticalScrollables(), findsOneWidget);

            expectInsideAndClickable(
              tester,
              find.text('ALFA OPERAÇÃO 01'),
              usableViewport: usableViewport,
              dialogRect: dialogRect,
            );
            await tester.tap(find.text('ALFA OPERAÇÃO 01'));
            await tester.pumpAndSettle();

            expectInsideAndClickable(
              tester,
              find.text('Aplicar'),
              usableViewport: usableViewport,
              dialogRect: dialogRect,
            );
            await tester.tap(find.text('Aplicar'));
            await tester.pumpAndSettle();

            expect(
              callbackResult,
              equals({'CHARLIE OPERAÇÃO 03', 'ALFA OPERAÇÃO 01'}),
            );
            expect(
              dialogResult,
              equals({'CHARLIE OPERAÇÃO 03', 'ALFA OPERAÇÃO 01'}),
            );
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  });
}
