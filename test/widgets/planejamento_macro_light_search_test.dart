import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/planejamento_macro/planejamento_macro_view.dart';

void main() {
  Widget buildHeaderHarness({
    required TextEditingController controller,
    required AppTheme appTheme,
    required ValueChanged<String> onSearchSubmitted,
    required VoidCallback onSearchCleared,
    VoidCallback? onOpenCapacityConfig,
    VoidCallback? onRefresh,
    double textScale = 1.0,
  }) {
    return MaterialApp(
      theme: ThemeService.getThemeData(appTheme),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        );
      },
      home: Scaffold(
        body: PlanejamentoMacroHeader(
          searchController: controller,
          appTheme: appTheme,
          onSearchSubmitted: onSearchSubmitted,
          onSearchCleared: onSearchCleared,
          onOpenCapacityConfig: onOpenCapacityConfig ?? () {},
          onRefresh: onRefresh ?? () {},
        ),
      ),
    );
  }

  group('UI-SAP-002 - PlanejamentoMacroHeader busca estreita no tema Claro', () {
    testWidgets(
      '390px Claro com escala 1.6 exibe busca abaixo do cabecalho, cresce em altura, atualiza limpar sem disparo por tecla e preserva submit/limpar/acoes',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final controller = TextEditingController();
        addTearDown(controller.dispose);

        final submittedValues = <String>[];
        var clearCalls = 0;
        var capacityCalls = 0;
        var refreshCalls = 0;

        await tester.pumpWidget(
          buildHeaderHarness(
            controller: controller,
            appTheme: AppTheme.light,
            onSearchSubmitted: submittedValues.add,
            onSearchCleared: () => clearCalls++,
            onOpenCapacityConfig: () => capacityCalls++,
            onRefresh: () => refreshCalls++,
            textScale: 1.0,
          ),
        );
        await tester.pumpAndSettle();

        final narrowFinder = find.byKey(PlanejamentoMacroHeader.narrowSearchFieldKey);
        expect(narrowFinder, findsOneWidget);
        expect(find.byKey(PlanejamentoMacroHeader.desktopSearchFieldKey), findsNothing);
        final normalHeight = tester.getSize(narrowFinder).height;

        await tester.pumpWidget(
          buildHeaderHarness(
            controller: controller,
            appTheme: AppTheme.light,
            onSearchSubmitted: submittedValues.add,
            onSearchCleared: () => clearCalls++,
            onOpenCapacityConfig: () => capacityCalls++,
            onRefresh: () => refreshCalls++,
            textScale: 1.6,
          ),
        );
        await tester.pumpAndSettle();

        final field = tester.widget<TextField>(narrowFinder);
        expect(field.textInputAction, TextInputAction.search);
        expect(find.text('Buscar grupo ou nota...'), findsOneWidget);

        final titleRect = tester.getRect(find.text('Planejamento Macro'));
        final fieldRect = tester.getRect(narrowFinder);
        expect(fieldRect.top, greaterThan(titleRect.bottom));
        expect(fieldRect.width, closeTo(358.0, 1.0));
        expect(fieldRect.height, greaterThan(normalHeight));

        final clearFinder = find.byTooltip('Limpar busca');
        expect(clearFinder, findsNothing);

        await tester.enterText(narrowFinder, '115');
        await tester.pump();
        expect(submittedValues, isEmpty);
        expect(clearCalls, 0);
        expect(clearFinder, findsOneWidget);

        final clearSize = tester.getSize(clearFinder);
        expect(clearSize.width, greaterThanOrEqualTo(44.0));
        expect(clearSize.height, greaterThanOrEqualTo(44.0));

        await tester.enterText(narrowFinder, '11599101');
        await tester.pump();
        expect(submittedValues, isEmpty);

        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pump();
        expect(submittedValues, ['11599101']);

        await tester.tap(clearFinder);
        await tester.pump();
        expect(controller.text, isEmpty);
        expect(clearCalls, 1);
        expect(clearFinder, findsNothing);

        await tester.enterText(narrowFinder, 'abc');
        await tester.pump();
        expect(clearFinder, findsOneWidget);

        await tester.enterText(narrowFinder, '');
        await tester.pump();
        expect(clearFinder, findsNothing);
        expect(submittedValues, ['11599101']);
        expect(clearCalls, 1);

        await tester.tap(find.byTooltip('Parâmetros de Capacidade & Balanceamento'));
        await tester.tap(find.byTooltip('Atualizar dados (ignora cache)'));
        await tester.pump();
        expect(capacityCalls, 1);
        expect(refreshCalls, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Desktop >=900 preserva campo inline legado e callbacks em Claro, Escuro e Axia',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final appTheme in [AppTheme.light, AppTheme.dark, AppTheme.axia]) {
          final controller = TextEditingController();
          addTearDown(controller.dispose);

          final submittedValues = <String>[];
          var clearCalls = 0;

          await tester.pumpWidget(
            buildHeaderHarness(
              controller: controller,
              appTheme: appTheme,
              onSearchSubmitted: submittedValues.add,
              onSearchCleared: () => clearCalls++,
            ),
          );
          await tester.pumpAndSettle();

          final desktopFinder = find.byKey(PlanejamentoMacroHeader.desktopSearchFieldKey);
          expect(desktopFinder, findsOneWidget);
          expect(find.byKey(PlanejamentoMacroHeader.narrowSearchFieldKey), findsNothing);

          final field = tester.widget<TextField>(desktopFinder);
          expect(field.textInputAction, isNull);

          final desktopSize = tester.getSize(desktopFinder);
          expect(desktopSize.width, closeTo(240.0, 1.0));
          expect(desktopSize.height, closeTo(38.0, 1.0));

          final titleRect = tester.getRect(find.text('Planejamento Macro'));
          final fieldRect = tester.getRect(desktopFinder);
          expect(fieldRect.left, greaterThanOrEqualTo(titleRect.right));

          await tester.enterText(desktopFinder, 'DJ 12T2');
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await tester.pump();
          expect(submittedValues, ['DJ 12T2']);

          final prefilledController = TextEditingController(text: 'DJ 12T2');
          addTearDown(prefilledController.dispose);

          await tester.pumpWidget(
            buildHeaderHarness(
              controller: prefilledController,
              appTheme: appTheme,
              onSearchSubmitted: submittedValues.add,
              onSearchCleared: () => clearCalls++,
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byIcon(Icons.close), findsOneWidget);
          await tester.tap(find.byIcon(Icons.close));
          await tester.pump();
          expect(prefilledController.text, isEmpty);
          expect(clearCalls, 1);
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      '390px Escuro e Axia preservam cabecalho estreito sem linha de busca',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final appTheme in [AppTheme.dark, AppTheme.axia]) {
          final controller = TextEditingController();
          addTearDown(controller.dispose);

          await tester.pumpWidget(
            buildHeaderHarness(
              controller: controller,
              appTheme: appTheme,
              onSearchSubmitted: (_) {},
              onSearchCleared: () {},
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byKey(PlanejamentoMacroHeader.narrowSearchFieldKey), findsNothing);
          expect(find.byKey(PlanejamentoMacroHeader.desktopSearchFieldKey), findsNothing);
          expect(find.byType(TextField), findsNothing);
          expect(find.text('Planejamento Macro'), findsOneWidget);
          expect(find.byTooltip('Parâmetros de Capacidade & Balanceamento'), findsOneWidget);
          expect(find.byTooltip('Atualizar dados (ignora cache)'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
