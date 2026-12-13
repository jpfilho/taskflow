import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/config/supabase_config.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/apoios_operacionais/presentation/widgets/task_apoio_form_section.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/task_form_dialog.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
    try {
      await SupabaseConfig.initialize();
    } catch (_) {}
  });

  group(
    'UI-ATIV-010 / UI-ATIV-010.01 — Tema Claro: faixa de abas, rodapé, Executor/Tipo e largura local (fixture de criação real)',
    () {
      final creationFixtureStart = DateTime(2026, 12, 10);
      final creationFixtureEnd = DateTime(2026, 12, 12);
      const expectedNonRootTabs = <String>[
        'Básicas',
        'Respons.',
        'Frota',
        'Datas',
        'Obs.',
        'Anexos',
        'SAP',
      ];

      Future<void> waitForFinder(
        WidgetTester tester,
        Finder finder,
      ) async {
        for (var attempt = 0; attempt < 25; attempt++) {
          if (finder.evaluate().isNotEmpty) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 20)),
            );
            await tester.pump(const Duration(milliseconds: 50));
            return;
          }
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          if (attempt == 15) {
            await tester.pump(const Duration(seconds: 31));
          } else {
            await tester.pump(const Duration(milliseconds: 50));
          }
        }
      }

      Future<List<Task?>> pumpCreationDialogHost(
        WidgetTester tester, {
        required Size viewportSize,
        double textScale = 1.0,
        double keyboardInset = 0.0,
        int? initialTabIndex,
        bool waitBasicLoaded = false,
      }) async {
        SharedPreferences.setMockInitialValues({});
        await ThemeService.saveTheme(AppTheme.light);
        tester.view.physicalSize = viewportSize;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final dialogResults = <Task?>[];

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            builder: (context, child) {
              final mq = MediaQuery.of(context);
              return MediaQuery(
                data: mq.copyWith(
                  textScaler: TextScaler.linear(textScale),
                  viewInsets: mq.viewInsets.copyWith(bottom: keyboardInset),
                ),
                child: child!,
              );
            },
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      final result = await showDialog<Task>(
                        context: ctx,
                        builder: (_) => TaskFormDialog(
                          startDate: creationFixtureStart,
                          endDate: creationFixtureEnd,
                          initialTabIndex: initialTabIndex,
                        ),
                      );
                      dialogResults.add(result);
                    },
                    child: const Text('Abrir Criação Real'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir Criação Real'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        if (waitBasicLoaded) {
          await waitForFinder(tester, find.byType(TaskApoioFormSection));
        }
        return dialogResults;
      }

      testWidgets(
        'Desktop 1440x900 (1,0x): preserva largura 1000 px, ordem/permissões das 7 abas sem PEX/APR, Apoios e rodapé em linha única',
        (tester) async {
          final results = await pumpCreationDialogHost(
            tester,
            viewportSize: const Size(1440, 900),
            textScale: 1.0,
            waitBasicLoaded: true,
          );

          expect(tester.takeException(), isNull);
          expect(find.text('Criar Tarefa'), findsOneWidget);

          final tabBarFinder = find.byType(TabBar);
          final tabBar = tester.widget<TabBar>(tabBarFinder);
          final tabBarRect = tester.getRect(tabBarFinder);

          expect(tabBarRect.width, closeTo(1000.0, 0.5));
          expect(tabBar.isScrollable, isFalse);
          expect(tabBar.tabAlignment, TabAlignment.fill);
          expect(tabBar.tabs.length, expectedNonRootTabs.length);
          expect(find.text('PEX/APR'), findsNothing);

          double? previousX;
          for (final label in expectedNonRootTabs) {
            final labelFinder = find.text(label);
            expect(labelFinder, findsOneWidget);
            final centerX = tester.getCenter(labelFinder).dx;
            if (previousX != null) {
              expect(centerX, greaterThan(previousX));
            }
            previousX = centerX;
          }

          // Área original de Apoios preservada na aba Básicas após carregamento inicial
          expect(find.byType(TaskApoioFormSection), findsOneWidget);
          expect(find.text('Apoios Operacionais (opcional)'), findsOneWidget);
          await tester.ensureVisible(
            find.text('Apoios Operacionais (opcional)'),
          );
          await tester.tap(find.text('Apoios Operacionais (opcional)'));
          await tester.pump();
          expect(find.text('Solicitar apoio'), findsOneWidget);

          final cancelFinder = find.widgetWithText(TextButton, 'Cancelar');
          final createFinder = find.widgetWithText(ElevatedButton, 'Criar');
          final cancelRect = tester.getRect(cancelFinder);
          final createRect = tester.getRect(createFinder);

          expect(
            (cancelRect.center.dy - createRect.center.dy).abs(),
            lessThan(2.0),
          );
          expect(cancelRect.right, lessThan(createRect.left));
          expect(cancelRect.left, greaterThanOrEqualTo(tabBarRect.left));
          expect(createRect.right, lessThanOrEqualTo(tabBarRect.right));

          // Callback Criar valida localmente antes de qualquer persistência
          await tester.tap(createFinder);
          await tester.pump();
          expect(find.text('Selecione pelo menos um local'), findsOneWidget);
          expect(find.text('Criar Tarefa'), findsOneWidget);

          // Callback Cancelar fecha o diálogo retornando null
          await tester.tap(cancelFinder);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(find.text('Criar Tarefa'), findsNothing);
          expect(results, hasLength(1));
          expect(results.single, isNull);
        },
      );

      testWidgets(
        'Desktop 1440x900 (1,6x): preserva 1000 px, escala faixa de abas para rolável e mantém Apoios e rodapé íntegros',
        (tester) async {
          await pumpCreationDialogHost(
            tester,
            viewportSize: const Size(1440, 900),
            textScale: 1.6,
            waitBasicLoaded: true,
          );

          expect(tester.takeException(), isNull);
          expect(find.text('Criar Tarefa'), findsOneWidget);

          final tabBarFinder = find.byType(TabBar);
          final tabBar = tester.widget<TabBar>(tabBarFinder);
          final tabBarRect = tester.getRect(tabBarFinder);

          expect(tabBarRect.width, closeTo(1000.0, 0.5));
          expect(tabBar.isScrollable, isTrue);
          expect(tabBar.tabAlignment, TabAlignment.start);
          expect(tabBar.tabs.length, expectedNonRootTabs.length);
          expect(find.text('PEX/APR'), findsNothing);
          expect(find.byType(TaskApoioFormSection), findsOneWidget);

          final cancelFinder = find.widgetWithText(TextButton, 'Cancelar');
          final createFinder = find.widgetWithText(ElevatedButton, 'Criar');
          final cancelRect = tester.getRect(cancelFinder);
          final createRect = tester.getRect(createFinder);

          expect(cancelRect.left, greaterThanOrEqualTo(tabBarRect.left));
          expect(createRect.right, lessThanOrEqualTo(tabBarRect.right));

          await tester.tap(cancelFinder);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(find.text('Criar Tarefa'), findsNothing);
        },
      );

      testWidgets(
        'Mobile 360x800 (1,0x): preserva Apoios, abas sem PEX/APR e navegação real até SAP',
        (tester) async {
          await pumpCreationDialogHost(
            tester,
            viewportSize: const Size(360, 800),
            textScale: 1.0,
            initialTabIndex: 0,
            waitBasicLoaded: true,
          );

          expect(tester.takeException(), isNull);
          expect(find.text('Criar Tarefa'), findsOneWidget);
          expect(find.byType(TaskApoioFormSection), findsOneWidget);
          expect(find.text('Apoios Operacionais (opcional)'), findsOneWidget);

          final tabBarFinder = find.byType(TabBar);
          final tabBar = tester.widget<TabBar>(tabBarFinder);
          final tabBarRect = tester.getRect(tabBarFinder);

          expect(tabBar.isScrollable, isTrue);
          expect(tabBar.tabAlignment, TabAlignment.start);
          expect(tabBar.tabs.length, expectedNonRootTabs.length);
          expect(find.text('PEX/APR'), findsNothing);
          expect(tabBarRect.left, greaterThanOrEqualTo(0.0));
          expect(tabBarRect.right, lessThanOrEqualTo(360.0));

          await tester.ensureVisible(find.text('Respons.'));
          await tester.tap(find.text('Respons.'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          await waitForFinder(tester, find.byType(DropdownButton<String>));
          expect(find.text('Executor / Equipe'), findsOneWidget);
          expect(
            tester
                .widget<DropdownButton<String>>(
                  find.byType(DropdownButton<String>),
                )
                .isExpanded,
            isTrue,
          );

          await tester.ensureVisible(find.text('Obs.'));
          await tester.tap(find.text('Obs.'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(find.text('Observações'), findsOneWidget);

          await tester.ensureVisible(find.text('Anexos'));
          await tester.tap(find.text('Anexos'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(find.text('Salve a tarefa primeiro'), findsOneWidget);

          await tester.ensureVisible(find.text('SAP'));
          await tester.tap(find.text('SAP'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          await tester.tap(find.text('Notas SAP'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(
            find.text('Itens SAP podem ser vinculados após criar a tarefa'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          final cancelFinder = find.widgetWithText(TextButton, 'Cancelar');
          final createFinder = find.widgetWithText(ElevatedButton, 'Criar');
          final cancelRect = tester.getRect(cancelFinder);
          final createRect = tester.getRect(createFinder);
          expect(cancelRect.left, greaterThanOrEqualTo(tabBarRect.left - 0.5));
          expect(cancelRect.right, lessThanOrEqualTo(tabBarRect.right + 0.5));
          expect(createRect.left, greaterThanOrEqualTo(tabBarRect.left - 0.5));
          expect(createRect.right, lessThanOrEqualTo(tabBarRect.right + 0.5));

          await tester.tap(cancelFinder);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(find.text('Criar Tarefa'), findsNothing);
        },
      );

      for (final viewport in const <Size>[Size(360, 800), Size(390, 844)]) {
        testWidgets(
          'Mobile ${viewport.width.toInt()}x${viewport.height.toInt()} com texto 1,6x e teclado (300 px): abas alcançadas, Tipo de Executor e ações fixas do rodapé sem overflow',
          (tester) async {
            const keyboardHeight = 300.0;
            final results = await pumpCreationDialogHost(
              tester,
              viewportSize: viewport,
              textScale: 1.6,
              keyboardInset: keyboardHeight,
              initialTabIndex: 5,
            );

            expect(tester.takeException(), isNull);
            expect(find.text('Criar Tarefa'), findsOneWidget);
            expect(find.text('Salve a tarefa primeiro'), findsOneWidget);

            final tabBarFinder = find.byType(TabBar);
            final tabBar = tester.widget<TabBar>(tabBarFinder);
            final tabBarRect = tester.getRect(tabBarFinder);

            expect(tabBar.isScrollable, isTrue);
            expect(tabBar.tabAlignment, TabAlignment.start);
            expect(tabBar.tabs.length, expectedNonRootTabs.length);
            expect(find.text('PEX/APR'), findsNothing);
            expect(tabBarRect.left, greaterThanOrEqualTo(0.0));
            expect(tabBarRect.right, lessThanOrEqualTo(viewport.width));

            final cancelFinder = find.widgetWithText(TextButton, 'Cancelar');
            final createFinder = find.widgetWithText(ElevatedButton, 'Criar');
            final cancelRect = tester.getRect(cancelFinder);
            final createRect = tester.getRect(createFinder);

            expect(cancelRect.left, greaterThanOrEqualTo(tabBarRect.left - 0.5));
            expect(cancelRect.right, lessThanOrEqualTo(tabBarRect.right + 0.5));
            expect(createRect.left, greaterThanOrEqualTo(tabBarRect.left - 0.5));
            expect(createRect.right, lessThanOrEqualTo(tabBarRect.right + 0.5));
            expect(
              cancelRect.bottom,
              lessThanOrEqualTo(viewport.height - keyboardHeight + 0.5),
            );
            expect(
              createRect.bottom,
              lessThanOrEqualTo(viewport.height - keyboardHeight + 0.5),
            );

            // Alcançar aba Obs. com teclado ativo e inserir texto fictício
            await tester.ensureVisible(find.text('Obs.'));
            await tester.tap(find.text('Obs.'));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 400));
            await tester.enterText(
              find.byType(TextFormField).first,
              'Observação fictícia com teclado aberto',
            );
            await tester.pump();
            expect(tester.takeException(), isNull);

            // Alcançar aba Respons. e validar DropdownButtonFormField 'Tipo' sem overflow a 1,6x
            await tester.ensureVisible(find.text('Respons.'));
            await tester.tap(find.text('Respons.'));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 400));
            await waitForFinder(tester, find.byType(DropdownButton<String>));
            expect(find.text('Executor / Equipe'), findsOneWidget);
            expect(
              tester
                  .widget<DropdownButton<String>>(
                    find.byType(DropdownButton<String>),
                  )
                  .isExpanded,
              isTrue,
            );
            expect(tester.takeException(), isNull);

            // Alcançar aba SAP pela faixa rolável e abrir menu de sub-abas
            await tester.ensureVisible(find.text('SAP'));
            await tester.tap(find.text('SAP'));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 300));
            await tester.tap(find.text('Notas SAP'));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 400));
            expect(
              find.text('Itens SAP podem ser vinculados após criar a tarefa'),
              findsOneWidget,
            );
            expect(tester.takeException(), isNull);

            // Ações fixas do rodapé permanecem acionáveis acima do teclado
            await tester.tap(cancelFinder);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 400));
            expect(find.text('Criar Tarefa'), findsNothing);
            expect(results, hasLength(1));
            expect(results.single, isNull);
          },
        );
      }

      testWidgets(
        'Largura local restrita (390 px) em viewport Desktop 1440x900 (1,6x): faixa de abas e rodapé adaptam pela largura local',
        (tester) async {
          SharedPreferences.setMockInitialValues({});
          await ThemeService.saveTheme(AppTheme.light);
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              theme: TaskFlowTheme.light(),
              builder: (context, child) {
                final mq = MediaQuery.of(context);
                return MediaQuery(
                  data: mq.copyWith(textScaler: const TextScaler.linear(1.6)),
                  child: child!,
                );
              },
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 390,
                    height: 800,
                    child: TaskFormDialog(
                      startDate: creationFixtureStart,
                      endDate: creationFixtureEnd,
                      initialTabIndex: 5,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          expect(tester.takeException(), isNull);
          final tabBarFinder = find.byType(TabBar);
          final tabBar = tester.widget<TabBar>(tabBarFinder);
          final tabBarRect = tester.getRect(tabBarFinder);

          expect(tabBarRect.width, lessThanOrEqualTo(390.0));
          expect(tabBar.isScrollable, isTrue);
          expect(tabBar.tabAlignment, TabAlignment.start);
          expect(tabBar.tabs.length, expectedNonRootTabs.length);
          expect(find.text('PEX/APR'), findsNothing);

          final cancelRect = tester.getRect(
            find.widgetWithText(TextButton, 'Cancelar'),
          );
          final createRect = tester.getRect(
            find.widgetWithText(ElevatedButton, 'Criar'),
          );
          expect(cancelRect.left, greaterThanOrEqualTo(tabBarRect.left - 0.5));
          expect(cancelRect.right, lessThanOrEqualTo(tabBarRect.right + 0.5));
          expect(createRect.left, greaterThanOrEqualTo(tabBarRect.left - 0.5));
          expect(createRect.right, lessThanOrEqualTo(tabBarRect.right + 0.5));
        },
      );
    },
  );
}
