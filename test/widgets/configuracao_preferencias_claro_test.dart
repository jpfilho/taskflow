import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/providers/theme_provider.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/configuracao_view.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget buildHost({
    required ThemeProvider themeProvider,
    ThemeData? fixedTheme,
    TextScaler textScaler = TextScaler.noScaling,
    ValueNotifier<EdgeInsets>? keyboardInsets,
  }) {
    return ListenableBuilder(
      key: ObjectKey(themeProvider),
      listenable: themeProvider,
      builder: (context, _) {
        return MaterialApp(
          theme: fixedTheme ?? themeProvider.themeData,
          builder: (context, child) {
            final current = child ?? const SizedBox.shrink();
            if (keyboardInsets != null) {
              return ValueListenableBuilder<EdgeInsets>(
                valueListenable: keyboardInsets,
                builder: (context, insets, _) {
                  return MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: textScaler,
                      viewInsets: insets,
                    ),
                    child: current,
                  );
                },
              );
            }
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: textScaler,
              ),
              child: current,
            );
          },
          home: ConfiguracaoView(themeProvider: themeProvider),
        );
      },
    );
  }

  group(
    'UI-CONF-001.01 e UI-CONF-001.02 — Regressão Claro (Tema e Densidade)',
    () {
      testWidgets(
        'seleção, cancelamento e fechar em Tema a partir do tema Claro persistem sem rede',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final themeProvider = ThemeProvider();
          await tester.pumpWidget(buildHost(themeProvider: themeProvider));
          await tester.pumpAndSettle();

          expect(find.text('Tema do Aplicativo'), findsOneWidget);
          expect(find.text('Tema atual: Claro'), findsOneWidget);

          // Abre seleção de tema a partir do tema Claro
          await tester.tap(find.text('Tema do Aplicativo'));
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('claro_selection_dialog_surface')),
            findsOneWidget,
          );
          expect(find.text('Claro'), findsOneWidget);
          expect(find.text('Escuro'), findsOneWidget);
          expect(find.text('Axia'), findsOneWidget);
          expect(find.text('Fechar'), findsOneWidget);

          // Ordem preservada
          expect(
            tester.getTopLeft(find.text('Claro')).dy,
            lessThan(tester.getTopLeft(find.text('Escuro')).dy),
          );
          expect(
            tester.getTopLeft(find.text('Escuro')).dy,
            lessThan(tester.getTopLeft(find.text('Axia')).dy),
          );

          // Semântica de seleção ativa em Claro
          expect(
            find.ancestor(
              of: find.text('Claro'),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is Semantics &&
                    widget.properties.button == true &&
                    widget.properties.selected == true &&
                    widget.properties.inMutuallyExclusiveGroup == true,
              ),
            ),
            findsOneWidget,
          );

          // Cancelar via Fechar preserva tema Claro e preferências
          await tester.tap(find.text('Fechar'));
          await tester.pumpAndSettle();
          expect(find.text('Fechar'), findsNothing);
          expect(themeProvider.currentTheme, AppTheme.light);
          expect(find.text('Tema atual: Claro'), findsOneWidget);

          final prefs = await SharedPreferences.getInstance();
          expect(prefs.getInt('app_theme'), isNull);

          // Cancelar via Escape preserva tema Claro
          await tester.tap(find.text('Tema do Aplicativo'));
          await tester.pumpAndSettle();
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(find.text('Fechar'), findsNothing);
          expect(themeProvider.currentTheme, AppTheme.light);

          // Selecionar Escuro a partir do tema Claro
          await tester.tap(find.text('Tema do Aplicativo'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Escuro'));
          await tester.pumpAndSettle();

          expect(find.text('Fechar'), findsNothing);
          expect(themeProvider.currentTheme, AppTheme.dark);
          expect(find.text('Tema atual: Escuro'), findsOneWidget);
          expect(prefs.getInt('app_theme'), AppTheme.dark.index);

          // Retornar ao tema Claro e selecionar Axia
          await themeProvider.setTheme(AppTheme.light);
          await tester.pumpAndSettle();

          await tester.tap(find.text('Tema do Aplicativo'));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('claro_selection_dialog_surface')),
            findsOneWidget,
          );
          await tester.tap(find.text('Axia'));
          await tester.pumpAndSettle();

          expect(find.text('Fechar'), findsNothing);
          expect(themeProvider.currentTheme, AppTheme.axia);
          expect(find.text('Tema atual: Axia'), findsOneWidget);
          expect(prefs.getInt('app_theme'), AppTheme.axia.index);
        },
      );

      testWidgets(
        'escolha e cancelamento de densidade no tema Claro preservam descrições e SharedPreferences',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final themeProvider = ThemeProvider();
          await tester.pumpWidget(buildHost(themeProvider: themeProvider));
          await tester.pumpAndSettle();

          expect(find.text('Densidade da Interface'), findsOneWidget);
          expect(
            find.text(
              'Densidade atual: Confortável (Mais espaçamento. Padrão do sistema.)',
            ),
            findsOneWidget,
          );

          await tester.tap(find.text('Densidade da Interface'));
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('claro_selection_dialog_surface')),
            findsOneWidget,
          );
          expect(find.text('Confortável'), findsOneWidget);
          expect(
            find.text('Mais espaçamento. Padrão do sistema.'),
            findsOneWidget,
          );
          expect(find.text('Compacta'), findsOneWidget);
          expect(
            find.text('Ideal para notebooks (14" a 15.6").'),
            findsOneWidget,
          );
          expect(find.text('Densa'), findsOneWidget);
          expect(
            find.text('Máxima informação em telas desktop.'),
            findsOneWidget,
          );

          expect(
            tester.getTopLeft(find.text('Confortável')).dy,
            lessThan(tester.getTopLeft(find.text('Compacta')).dy),
          );
          expect(
            tester.getTopLeft(find.text('Compacta')).dy,
            lessThan(tester.getTopLeft(find.text('Densa')).dy),
          );
          expect(
            find.ancestor(
              of: find.text('Confortável'),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is Semantics &&
                    widget.properties.button == true &&
                    widget.properties.selected == true &&
                    widget.properties.inMutuallyExclusiveGroup == true,
              ),
            ),
            findsOneWidget,
          );

          // Fechar sem alterar densidade
          await tester.tap(find.text('Fechar'));
          await tester.pumpAndSettle();
          expect(find.text('Fechar'), findsNothing);
          expect(themeProvider.currentDensity, TFDensityMode.comfortable);

          final prefs = await SharedPreferences.getInstance();
          expect(prefs.getString('ui_density'), isNull);

          // Selecionar Compacta
          await tester.tap(find.text('Densidade da Interface'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Compacta'));
          await tester.pumpAndSettle();

          expect(find.text('Fechar'), findsNothing);
          expect(themeProvider.currentDensity, TFDensityMode.compact);
          expect(
            find.text(
              'Densidade atual: Compacta (Ideal para notebooks (14" a 15.6").)',
            ),
            findsOneWidget,
          );
          expect(prefs.getString('ui_density'), 'compact');

          // Selecionar Densa
          await tester.tap(find.text('Densidade da Interface'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Densa'));
          await tester.pumpAndSettle();

          expect(find.text('Fechar'), findsNothing);
          expect(themeProvider.currentDensity, TFDensityMode.dense);
          expect(
            find.text(
              'Densidade atual: Densa (Máxima informação em telas desktop.)',
            ),
            findsOneWidget,
          );
          expect(prefs.getString('ui_density'), 'dense');
        },
      );

      testWidgets(
        'ConfiguracaoView em 360 px e 390 px com texto 1,6x e teclado sem overflow comparado a desktop 1440 px',
        (tester) async {
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          // 1) Mobile 360x800 com texto 1,6x e teclado virtual (280 px)
          tester.view.physicalSize = const Size(360, 800);
          tester.view.devicePixelRatio = 1.0;

          final keyboard360 = ValueNotifier<EdgeInsets>(EdgeInsets.zero);
          addTearDown(keyboard360.dispose);
          final provider360 = ThemeProvider();

          await tester.pumpWidget(
            buildHost(
              themeProvider: provider360,
              textScaler: const TextScaler.linear(1.6),
              keyboardInsets: keyboard360,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Modal de Tema em 360 px com teclado elevado
          await tester.tap(find.text('Tema do Aplicativo'));
          await tester.pumpAndSettle();
          keyboard360.value = const EdgeInsets.only(bottom: 280);
          await tester.pumpAndSettle();

          final dialogWidth360 = tester
              .getSize(find.byKey(const Key('claro_selection_dialog_surface')))
              .width;
          expect(dialogWidth360, lessThanOrEqualTo(328.0));
          expect(tester.takeException(), isNull);

          await tester.tap(find.text('Fechar'));
          await tester.pumpAndSettle();

          // Modal de Densidade em 360 px com teclado elevado
          keyboard360.value = EdgeInsets.zero;
          await tester.pumpAndSettle();
          await tester.tap(find.text('Densidade da Interface'));
          await tester.pumpAndSettle();
          keyboard360.value = const EdgeInsets.only(bottom: 280);
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          await tester.ensureVisible(find.text('Densa'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Densa'));
          await tester.pumpAndSettle();

          expect(provider360.currentDensity, TFDensityMode.dense);
          final prefs360 = await SharedPreferences.getInstance();
          expect(prefs360.getString('ui_density'), 'dense');

          // 2) Mobile 390x844 com texto 1,6x (sem teclado e com teclado 300 px)
          SharedPreferences.setMockInitialValues({});
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1.0;

          final keyboard390 = ValueNotifier<EdgeInsets>(EdgeInsets.zero);
          addTearDown(keyboard390.dispose);
          final provider390 = ThemeProvider();

          await tester.pumpWidget(
            buildHost(
              themeProvider: provider390,
              textScaler: const TextScaler.linear(1.6),
              keyboardInsets: keyboard390,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Modal de Tema em 390 px com teclado de 300 px
          await tester.tap(find.text('Tema do Aplicativo'));
          await tester.pumpAndSettle();
          keyboard390.value = const EdgeInsets.only(bottom: 300);
          await tester.pumpAndSettle();

          final dialogWidth390 = tester
              .getSize(find.byKey(const Key('claro_selection_dialog_surface')))
              .width;
          expect(dialogWidth390, lessThanOrEqualTo(358.0));
          expect(tester.takeException(), isNull);
          await tester.tap(find.text('Fechar'));
          await tester.pumpAndSettle();

          // Modal de Densidade em 390 px com teclado de 300 px
          await tester.ensureVisible(find.text('Densidade da Interface'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Densidade da Interface'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.ensureVisible(find.text('Compacta'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Compacta'));
          await tester.pumpAndSettle();

          expect(provider390.currentDensity, TFDensityMode.compact);
          final prefs390 = await SharedPreferences.getInstance();
          expect(prefs390.getString('ui_density'), 'compact');

          // 3) Desktop 1440x900
          SharedPreferences.setMockInitialValues({});
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;
          final provider1440 = ThemeProvider();

          await tester.pumpWidget(buildHost(themeProvider: provider1440));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.tap(find.text('Tema do Aplicativo'));
          await tester.pumpAndSettle();
          final dialogWidth1440 = tester
              .getSize(find.byKey(const Key('claro_selection_dialog_surface')))
              .width;
          expect(dialogWidth1440, lessThanOrEqualTo(460.0));
          expect(dialogWidth1440, greaterThan(dialogWidth390));
          await tester.tap(find.text('Fechar'));
          await tester.pumpAndSettle();

          await tester.tap(find.text('Densidade da Interface'));
          await tester.pumpAndSettle();
          expect(
            tester
                .getSize(
                  find.byKey(const Key('claro_selection_dialog_surface')),
                )
                .width,
            lessThanOrEqualTo(460.0),
          );
          await tester.tap(find.text('Fechar'));
          await tester.pumpAndSettle();
        },
      );

      testWidgets(
        'navegação por teclado e restauração de foco funcionam em Tema e Densidade no tema Claro',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final themeProvider = ThemeProvider();
          await tester.pumpWidget(buildHost(themeProvider: themeProvider));
          await tester.pumpAndSettle();

          // Foco no card de Tema -> Enter abre -> Escape cancela e restaura foco
          final themeInkWell = tester.widget<InkWell>(
            find
                .ancestor(
                  of: find.text('Tema do Aplicativo'),
                  matching: find.byType(InkWell),
                )
                .first,
          );
          final themeFocusNode = themeInkWell.focusNode!;
          themeFocusNode.requestFocus();
          await tester.pumpAndSettle();
          expect(themeFocusNode.hasPrimaryFocus, isTrue);

          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          expect(find.text('Fechar'), findsOneWidget);
          expect(themeFocusNode.hasPrimaryFocus, isFalse);

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(find.text('Fechar'), findsNothing);
          expect(themeProvider.currentTheme, AppTheme.light);
          expect(themeFocusNode.hasPrimaryFocus, isTrue);

          // Foco no card de Densidade -> Enter abre -> Tab -> Enter seleciona Compacta e restaura foco
          final densityInkWell = tester.widget<InkWell>(
            find
                .ancestor(
                  of: find.text('Densidade da Interface'),
                  matching: find.byType(InkWell),
                )
                .first,
          );
          final densityFocusNode = densityInkWell.focusNode!;
          densityFocusNode.requestFocus();
          await tester.pumpAndSettle();
          expect(densityFocusNode.hasPrimaryFocus, isTrue);

          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          expect(find.text('Fechar'), findsOneWidget);

          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();

          expect(find.text('Fechar'), findsNothing);
          expect(themeProvider.currentDensity, TFDensityMode.compact);
          expect(densityFocusNode.hasPrimaryFocus, isTrue);

          final prefs = await SharedPreferences.getInstance();
          expect(prefs.getString('ui_density'), 'compact');
        },
      );

      testWidgets(
        'temas Escuro e AXIA preservam apresentação anterior sem ativar variante Claro',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          for (final entry in <AppTheme, ThemeData>{
            AppTheme.dark: TaskFlowTheme.dark(),
            AppTheme.axia: TaskFlowTheme.axia(),
          }.entries) {
            SharedPreferences.setMockInitialValues({
              'app_theme': entry.key.index,
            });
            final themeProvider = ThemeProvider();

            await tester.pumpWidget(
              buildHost(
                themeProvider: themeProvider,
                fixedTheme: entry.value,
              ),
            );
            await tester.pumpAndSettle();

            // Modal de Tema mantém apresentação anterior (não usa superfície Claro)
            await tester.tap(find.text('Tema do Aplicativo'));
            await tester.pumpAndSettle();
            expect(
              find.byKey(const Key('claro_selection_dialog_surface')),
              findsNothing,
            );
            expect(find.text('Claro'), findsOneWidget);
            expect(find.text('Escuro'), findsOneWidget);
            expect(find.text('Axia'), findsOneWidget);
            expect(find.text('Fechar'), findsOneWidget);
            await tester.tap(find.text('Fechar'));
            await tester.pumpAndSettle();

            // Modal de Densidade mantém apresentação anterior (não usa superfície Claro)
            await tester.tap(find.text('Densidade da Interface'));
            await tester.pumpAndSettle();
            expect(
              find.byKey(const Key('claro_selection_dialog_surface')),
              findsNothing,
            );
            expect(find.text('Confortável'), findsOneWidget);
            expect(find.text('Compacta'), findsOneWidget);
            expect(find.text('Densa'), findsOneWidget);
            expect(find.text('Fechar'), findsOneWidget);
            await tester.tap(find.text('Fechar'));
            await tester.pumpAndSettle();

            expect(themeProvider.currentTheme, entry.key);
          }
        },
      );
    },
  );
}
