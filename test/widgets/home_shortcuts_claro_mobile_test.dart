import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/config/app_menu_config.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/home_shortcuts_screen.dart';

class _ShortcutTapCall {
  final int index;
  final String? viewMode;
  final int? selectedTab;

  const _ShortcutTapCall(
    this.index, {
    this.viewMode,
    this.selectedTab,
  });
}

const Map<int, String> _expectedSubtitles = <int, String>{
  0: 'Gantt & Tarefas',
  1: 'Escala & Recursos',
  2: 'Veículos & Controle',
  20: 'Apontamento SAP',
  27: 'Conferência Ordens',
  16: 'Notas de Manutenção',
  17: 'Ordens de Serviço',
  18: 'Autorizações Trab.',
  19: 'Solicitações Interv.',
  15: 'Canais & Mensagens',
  23: 'Álbuns de Imagens',
  26: 'Chamados & Suporte',
  14: 'Preferências',
};

List<AppMenuItem> _offlineMenuItems() => AppMenuConfig.getVisibleItems(
      isRoot: false,
      showGtd: false,
      showGtdAndSupressao: false,
    );

TFSemanticColors _semanticColorsFor(AppTheme theme) {
  switch (theme) {
    case AppTheme.light:
      return TFSemanticColors.light();
    case AppTheme.dark:
      return TFSemanticColors.dark();
    case AppTheme.axia:
      return TFSemanticColors.axia();
  }
}

Future<List<_ShortcutTapCall>> _pumpHomeShortcuts(
  WidgetTester tester, {
  required double width,
  required List<AppMenuItem> items,
  double height = 800.0,
  double textScale = 1.6,
  AppTheme theme = AppTheme.light,
  int? criticalAlertsCount = 3,
  String displayName = 'Usuário',
  bool isRoot = false,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    'app_theme': theme.index,
  });
  await ThemeService.loadTheme();
  expect(ThemeService.getCurrentTheme(), theme);

  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final calls = <_ShortcutTapCall>[];

  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeService.getThemeData(theme),
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        );
      },
      home: Builder(
        builder: (context) => HomeShortcutsScreen(
          criticalAlertsCount: criticalAlertsCount,
          onShortcutTap: (index, {viewMode, selectedTab}) {
            calls.add(
              _ShortcutTapCall(
                index,
                viewMode: viewMode,
                selectedTab: selectedTab,
              ),
            );
          },
        ).buildPresentation(
          context,
          allItems: items,
          displayName: displayName,
          isRoot: isRoot,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  return calls;
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  tearDown(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'app_theme': AppTheme.light.index,
    });
    await ThemeService.loadTheme();
  });

  group('HomeShortcutsScreen — Claro estreito mobile (UI-AUTH-003)', () {
    for (final width in const <double>[360.0, 390.0]) {
      testWidgets(
        'em ${width.toInt()}px com texto 1,6x exibe rótulos completos sem extravasar e preserva toques em Feed e Pendências',
        (tester) async {
          final visibleItems = _offlineMenuItems();
          final lightColors = TFSemanticColors.light();
          final calls = await _pumpHomeShortcuts(
            tester,
            width: width,
            items: visibleItems,
            textScale: 1.6,
            theme: AppTheme.light,
            criticalAlertsCount: 3,
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(GridView), findsNothing);
          expect(find.byTooltip('Meu Perfil'), findsOneWidget);

          // Card de pendências críticas e badge no card de Programação
          final pendenciasFinder = find.text('PENDÊNCIAS CRÍTICAS');
          expect(pendenciasFinder, findsOneWidget);
          expect(
            find.text('3 atividades requerem atenção imediata.'),
            findsOneWidget,
          );
          expect(find.text('3'), findsOneWidget);

          // Barra inferior com 5 ações, rótulos completos, contraste textSecondary nos não selecionados e dentro da viewport
          final bottomNavRow = find.ancestor(
            of: find.text('Início'),
            matching: find.byType(Row),
          );
          expect(bottomNavRow, findsOneWidget);

          for (final navLabel in const <String>[
            'Início',
            'Programação',
            'Feed',
            'Chat',
            'Config',
          ]) {
            final labelFinder = find.descendant(
              of: bottomNavRow,
              matching: find.text(navLabel),
            );
            expect(labelFinder, findsOneWidget);

            final textWidget = tester.widget<Text>(labelFinder);
            expect(textWidget.data, navLabel);
            expect(textWidget.overflow, isNot(TextOverflow.ellipsis));
            expect(
              textWidget.style?.color,
              navLabel == 'Início'
                  ? lightColors.primary
                  : lightColors.textSecondary,
            );

            final rect = tester.getRect(labelFinder);
            expect(rect.left, greaterThanOrEqualTo(0.0));
            expect(rect.right, lessThanOrEqualTo(width + 0.01));
          }

          // Ícones inativos da barra inferior preservam cor atenuada
          for (final inactiveIcon in const <IconData>[
            Icons.grid_view_rounded,
            Icons.dynamic_feed_rounded,
            Icons.chat_bubble_outline_rounded,
            Icons.settings_rounded,
          ]) {
            final iconWidget = tester.widget<Icon>(
              find.descendant(
                of: bottomNavRow,
                matching: find.byIcon(inactiveIcon),
              ),
            );
            expect(iconWidget.color, lightColors.textMuted);
          }

          // Todos os cartões visíveis preservam ordem, rótulos e subtítulos completos com contraste reforçado
          final listViewFinder = find.byType(ListView);
          final cardFinders = find.descendant(
            of: listViewFinder,
            matching: find.byType(TFCard),
          );
          expect(cardFinders, findsNWidgets(visibleItems.length + 1));

          for (int i = 0; i < visibleItems.length; i++) {
            final item = visibleItems[i];
            final expectedSubtitle =
                _expectedSubtitles[item.index] ?? 'Gestão Operacional';
            final cardFinder = cardFinders.at(i + 1);
            final cardTexts = tester
                .widgetList<Text>(
                  find.descendant(of: cardFinder, matching: find.byType(Text)),
                )
                .toList();

            expect(cardTexts.length, greaterThanOrEqualTo(2));
            final titleWidget = cardTexts[cardTexts.length - 2];
            final subtitleWidget = cardTexts[cardTexts.length - 1];

            expect(titleWidget.data, item.label);
            expect(titleWidget.maxLines, isNull);
            expect(titleWidget.overflow, isNull);

            expect(subtitleWidget.data, expectedSubtitle);
            expect(subtitleWidget.maxLines, isNull);
            expect(subtitleWidget.overflow, isNull);
            expect(subtitleWidget.style?.color, lightColors.textSecondary);

            if (item.index == 0) {
              expect(cardTexts.first.data, '3');
            }
          }

          // Grid reconhecível em 2 colunas com cartões alinhados por linha
          final firstCardRect = tester.getRect(cardFinders.at(1));
          final secondCardRect = tester.getRect(cardFinders.at(2));
          final thirdCardRect = tester.getRect(cardFinders.at(3));
          expect(firstCardRect.top, closeTo(secondCardRect.top, 0.5));
          expect(firstCardRect.height, closeTo(secondCardRect.height, 0.5));
          expect(secondCardRect.left, greaterThan(firstCardRect.right));
          expect(firstCardRect.left, greaterThanOrEqualTo(0.0));
          expect(secondCardRect.right, lessThanOrEqualTo(width + 0.01));
          expect(thirdCardRect.top, greaterThan(firstCardRect.bottom));
          expect(thirdCardRect.left, closeTo(firstCardRect.left, 0.5));

          // Toque em Pendências Críticas -> índice 9
          await tester.tap(pendenciasFinder);
          await tester.pump();
          expect(calls.length, 1);
          expect(calls.last.index, 9);
          expect(calls.last.viewMode, isNull);
          expect(calls.last.selectedTab, isNull);

          // Toque em Feed na barra inferior -> índice 0 com viewMode 'feed' e selectedTab 4
          final feedFinder = find.descendant(
            of: bottomNavRow,
            matching: find.text('Feed'),
          );
          await tester.tap(feedFinder);
          await tester.pump();
          expect(calls.length, 2);
          expect(calls.last.index, 0);
          expect(calls.last.viewMode, 'feed');
          expect(calls.last.selectedTab, 4);

          // Preserva callbacks das demais ações da barra inferior
          await tester.tap(
            find.descendant(of: bottomNavRow, matching: find.text('Programação')),
          );
          await tester.pump();
          expect(calls.length, 3);
          expect(calls.last.index, 0);
          expect(calls.last.viewMode, isNull);
          expect(calls.last.selectedTab, isNull);

          await tester.tap(
            find.descendant(of: bottomNavRow, matching: find.text('Chat')),
          );
          await tester.pump();
          expect(calls.length, 4);
          expect(calls.last.index, 15);

          await tester.tap(
            find.descendant(of: bottomNavRow, matching: find.text('Config')),
          );
          await tester.pump();
          expect(calls.length, 5);
          expect(calls.last.index, 14);

          await tester.tap(
            find.descendant(of: bottomNavRow, matching: find.text('Início')),
          );
          await tester.pump();
          expect(calls.length, 5);

          // Toque em cartão com rótulo longo ("Confirmação de Ordens" -> índice 27)
          final confirmacaoFinder = find.text('Confirmação de Ordens');
          await tester.ensureVisible(confirmacaoFinder);
          await tester.pumpAndSettle();
          await tester.tap(confirmacaoFinder);
          await tester.pump();
          expect(calls.length, 6);
          expect(calls.last.index, 27);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'preserva layout e cores originais em temas Escuro e Axia mesmo abaixo de TFBreakpoints.xs',
      (tester) async {
        final visibleItems = _offlineMenuItems();
        for (final theme in const <AppTheme>[AppTheme.dark, AppTheme.axia]) {
          final themeColors = _semanticColorsFor(theme);
          await _pumpHomeShortcuts(
            tester,
            width: 460.0,
            items: visibleItems,
            textScale: 1.0,
            theme: theme,
            criticalAlertsCount: null,
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(GridView), findsOneWidget);

          final subtitleWidget = tester.widget<Text>(find.text('Gantt & Tarefas'));
          expect(subtitleWidget.style?.color, themeColors.textMuted);

          final bottomNavRow = find.ancestor(
            of: find.text('Início'),
            matching: find.byType(Row),
          );
          final feedNavWidget = tester.widget<Text>(
            find.descendant(of: bottomNavRow, matching: find.text('Feed')),
          );
          expect(feedNavWidget.style?.color, themeColors.textMuted);
        }
      },
    );

    testWidgets(
      'preserva layout e cores originais no Claro quando largura local é >= TFBreakpoints.xs',
      (tester) async {
        final visibleItems = _offlineMenuItems();
        final lightColors = TFSemanticColors.light();
        await _pumpHomeShortcuts(
          tester,
          width: TFBreakpoints.xs,
          items: visibleItems,
          textScale: 1.0,
          theme: AppTheme.light,
          criticalAlertsCount: null,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(GridView), findsOneWidget);

        final subtitleWidget = tester.widget<Text>(find.text('Gantt & Tarefas'));
        expect(subtitleWidget.style?.color, lightColors.textMuted);

        final bottomNavRow = find.ancestor(
          of: find.text('Início'),
          matching: find.byType(Row),
        );
        final feedNavWidget = tester.widget<Text>(
          find.descendant(of: bottomNavRow, matching: find.text('Feed')),
        );
        expect(feedNavWidget.style?.color, lightColors.textMuted);
      },
    );
  });
}
