import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/comunidade.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/chat_comunidades_list.dart';

double _contrastRatio(Color foreground, Color background) {
  final l1 = foreground.computeLuminance();
  final l2 = background.computeLuminance();
  final lighter = l1 > l2 ? l1 : l2;
  final darker = l1 > l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}

List<Comunidade> _fictionalComunidades() => <Comunidade>[
      Comunidade(
        id: 'com-0',
        regionalId: 'reg-ne',
        regionalNome: 'Regional Nordeste',
        divisaoId: 'div-ope',
        divisaoNome: 'Operação Leste',
        segmentoId: 'seg-se',
        segmentoNome: 'Subestações',
        descricao: null,
      ),
      Comunidade(
        id: 'com-1',
        regionalId: 'reg-ne',
        regionalNome: 'Regional Nordeste',
        divisaoId: 'div-man',
        divisaoNome: 'Manutenção Preventiva',
        segmentoId: 'seg-lt',
        segmentoNome: 'Linhas de Transmissão',
        descricao:
            'Canal operacional para alinhamento diário das equipes de campo e programação.',
      ),
      Comunidade(
        id: 'com-105',
        regionalId: 'reg-su',
        regionalNome: 'Regional Sul',
        divisaoId: 'div-pro',
        divisaoNome: 'Proteção e Automação Integrada',
        segmentoId: 'seg-tel',
        segmentoNome: 'Teleproteção de Alta Tensão',
        descricao:
            'Comunidade dedicada a ocorrências críticas, manobras programadas e registros técnicos.',
      ),
    ];

const Map<String, int> _fictionalUnread = <String, int>{
  'com-0': 0,
  'com-1': 1,
  'com-105': 105,
};

class _ChatComunidadesCallbacks {
  final List<String?> selectedIds = <String?>[];
  int refreshCalls = 0;
  int menuCalls = 0;
}

Future<_ChatComunidadesCallbacks> _pumpChatComunidades(
  WidgetTester tester, {
  required double width,
  required List<Comunidade> comunidades,
  Map<String, int> unreadPerCommunity = const <String, int>{},
  double height = 800.0,
  double textScale = 1.6,
  AppTheme theme = AppTheme.light,
  bool includeMenuCallback = true,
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

  final callbacks = _ChatComunidadesCallbacks();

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
      home: ChatComunidadesList(
        comunidades: comunidades,
        unreadPerCommunity: unreadPerCommunity,
        onComunidadeSelected: callbacks.selectedIds.add,
        onRefresh: () => callbacks.refreshCalls++,
        onMenuPressed: includeMenuCallback ? () => callbacks.menuCalls++ : null,
      ),
    ),
  );
  await tester.pumpAndSettle();

  return callbacks;
}

Future<void> _scrollItemIntoView(
  WidgetTester tester,
  Finder itemFinder,
) async {
  if (itemFinder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      itemFinder,
      160.0,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(itemFinder);
  await tester.pumpAndSettle();
}

Offset _visibleOffsetInItem(
  WidgetTester tester,
  Finder itemFinder, {
  required double viewportHeight,
  required double horizontalFraction,
}) {
  final appBarBottom = tester.getRect(find.byType(AppBar)).bottom;
  final rect = tester.getRect(itemFinder);
  final visibleTop =
      rect.top < appBarBottom ? appBarBottom + 8.0 : rect.top + 8.0;
  final visibleBottom =
      rect.bottom > viewportHeight ? viewportHeight - 8.0 : rect.bottom - 8.0;
  final dx = rect.left + (rect.width * horizontalFraction);
  final dy = (visibleTop + visibleBottom) / 2.0;
  return Offset(dx, dy);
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

  group('ChatComunidadesList — Claro mobile e desktop (UI-CHAT-001)', () {
    for (final width in const <double>[360.0, 390.0]) {
      testWidgets(
        'em ${width.toInt()}px com TextScaler 1.6 alinha TFDS Claro, contraste >=4.5:1, 99+, foco, alcance e callbacks puros',
        (tester) async {
          final comunidades = _fictionalComunidades();
          final lightColors = TFSemanticColors.light();
          const viewportHeight = 800.0;

          final callbacks = await _pumpChatComunidades(
            tester,
            width: width,
            height: viewportHeight,
            textScale: 1.6,
            theme: AppTheme.light,
            comunidades: comunidades,
            unreadPerCommunity: _fictionalUnread,
          );

          expect(tester.takeException(), isNull);

          // Cabeçalho TFDS navy e superfície Claro sem ações novas
          final appBar = tester.widget<AppBar>(find.byType(AppBar));
          expect(appBar.backgroundColor, TFPrimitiveColors.navy800);
          expect(appBar.foregroundColor, lightColors.textInverse);
          expect(
            _contrastRatio(appBar.foregroundColor!, appBar.backgroundColor!),
            greaterThanOrEqualTo(4.5),
          );

          final titleFinder = find.text('Comunidades');
          expect(titleFinder, findsOneWidget);
          final titleRect = tester.getRect(titleFinder);
          expect(titleRect.left, greaterThanOrEqualTo(0.0));
          expect(titleRect.right, lessThanOrEqualTo(width + 0.01));

          final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
          expect(scaffold.backgroundColor, lightColors.background);

          expect(find.byType(IconButton), findsNWidgets(2));
          expect(find.byTooltip('Abrir menu'), findsOneWidget);
          expect(find.byTooltip('Atualizar comunidades'), findsOneWidget);

          // Foco por teclado no primeiro item da lista com destaque TFDS
          final firstItemFinder = find.byKey(
            const ValueKey<String>('chat_comunidade_item_com-0'),
          );
          final firstInkWell = tester.widget<InkWell>(
            find.descendant(
              of: firstItemFinder,
              matching: find.byType(InkWell),
            ),
          );
          expect(firstInkWell.focusColor, lightColors.focus);

          bool firstItemFocused = false;
          for (int step = 0; step < 6; step++) {
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pumpAndSettle();
            final tileMaterial = tester.widget<Material>(
              find.descendant(
                of: firstItemFinder,
                matching: find.byType(Material),
              ),
            );
            final shape = tileMaterial.shape;
            if (shape is RoundedRectangleBorder &&
                shape.side.color == lightColors.borderFocus &&
                shape.side.width == TFBorders.wFocus) {
              firstItemFocused = true;
              break;
            }
          }
          expect(firstItemFocused, isTrue);

          // Verificação de rótulos completos, descrições, alcance de viewport,
          // contadores 0/1/105 (99+), contraste >= 4.5:1 e semântica de não lidas
          final expectedTapFractions = <String, double>{
            'com-0': 0.12, // área esquerda (avatar)
            'com-1': 0.50, // área central (título/descrição)
            'com-105': 0.88, // área direita (chevron/trailing)
          };

          for (final comunidade in comunidades) {
            final id = comunidade.id!;
            final unread = _fictionalUnread[id] ?? 0;
            final expectedTitle =
                '${comunidade.divisaoNome} - ${comunidade.segmentoNome}';
            final expectedDescription = comunidade.descricao ??
                '${comunidade.divisaoNome} • ${comunidade.segmentoNome}';

            final itemFinder = find.byKey(
              ValueKey<String>('chat_comunidade_item_$id'),
            );
            await _scrollItemIntoView(tester, itemFinder);

            final itemRect = tester.getRect(itemFinder);
            expect(itemRect.left, greaterThanOrEqualTo(0.0));
            expect(itemRect.right, lessThanOrEqualTo(width + 0.01));

            final tileMaterial = tester.widget<Material>(
              find.descendant(
                of: itemFinder,
                matching: find.byType(Material),
              ),
            );
            expect(tileMaterial.color, lightColors.surface);

            final itemTitleFinder = find.descendant(
              of: itemFinder,
              matching: find.text(expectedTitle),
            );
            expect(itemTitleFinder, findsOneWidget);
            final titleWidget = tester.widget<Text>(itemTitleFinder);
            expect(titleWidget.maxLines, isNull);
            expect(titleWidget.overflow, isNull);
            expect(titleWidget.style?.color, lightColors.textPrimary);
            expect(
              _contrastRatio(titleWidget.style!.color!, lightColors.surface),
              greaterThanOrEqualTo(4.5),
            );
            final itemTitleRect = tester.getRect(itemTitleFinder);
            expect(itemTitleRect.left, greaterThanOrEqualTo(0.0));
            expect(itemTitleRect.right, lessThanOrEqualTo(width + 0.01));

            final itemDescFinder = find.descendant(
              of: itemFinder,
              matching: find.text(expectedDescription),
            );
            expect(itemDescFinder, findsOneWidget);
            final descWidget = tester.widget<Text>(itemDescFinder);
            expect(descWidget.maxLines, isNull);
            expect(descWidget.overflow, isNull);
            expect(descWidget.style?.color, lightColors.textSecondary);
            expect(
              _contrastRatio(descWidget.style!.color!, lightColors.surface),
              greaterThanOrEqualTo(4.5),
            );
            final itemDescRect = tester.getRect(itemDescFinder);
            expect(itemDescRect.left, greaterThanOrEqualTo(0.0));
            expect(itemDescRect.right, lessThanOrEqualTo(width + 0.01));

            final badgeFinder = find.byKey(
              ValueKey<String>('chat_comunidade_badge_$id'),
            );
            if (unread == 0) {
              expect(badgeFinder, findsNothing);
            } else {
              expect(badgeFinder, findsOneWidget);
              final badgeRect = tester.getRect(badgeFinder);
              expect(badgeRect.left, greaterThanOrEqualTo(0.0));
              expect(badgeRect.right, lessThanOrEqualTo(width + 0.01));

              final badgeContainer = tester.widget<Container>(badgeFinder);
              final badgeDecoration =
                  badgeContainer.decoration! as BoxDecoration;
              final badgeTextWidget = tester.widget<Text>(
                find.descendant(of: badgeFinder, matching: find.byType(Text)),
              );

              final expectedBadgeText = unread > 99 ? '99+' : '$unread';
              expect(badgeTextWidget.data, expectedBadgeText);
              if (unread > 99) {
                expect(find.text('$unread'), findsNothing);
              }

              // Par TFDS com contraste >= 4,5:1 (sem branco sobre #25D366)
              expect(badgeDecoration.color, lightColors.primary);
              expect(badgeDecoration.color, isNot(const Color(0xFF25D366)));
              expect(badgeTextWidget.style?.color, lightColors.primaryForeground);
              expect(
                _contrastRatio(
                  badgeTextWidget.style!.color!,
                  badgeDecoration.color!,
                ),
                greaterThanOrEqualTo(4.5),
              );

              // Semântica explícita de mensagens não lidas
              final expectedUnreadSemantics = unread == 1
                  ? '1 mensagem não lida'
                  : 'Mais de 99 mensagens não lidas';
              final badgeSemantics = tester.widget<Semantics>(
                find
                    .ancestor(
                      of: badgeFinder,
                      matching: find.byType(Semantics),
                    )
                    .first,
              );
              expect(badgeSemantics.properties.label, expectedUnreadSemantics);
              expect(
                tester.getSemantics(itemFinder).label,
                contains(expectedUnreadSemantics),
              );
            }

            // Asserção de alcance e navegação usando o item todo
            final tapPoint = _visibleOffsetInItem(
              tester,
              itemFinder,
              viewportHeight: viewportHeight,
              horizontalFraction: expectedTapFractions[id]!,
            );
            expect(tapPoint.dx, greaterThanOrEqualTo(0.0));
            expect(tapPoint.dx, lessThanOrEqualTo(width));
            await tester.tapAt(tapPoint);
            await tester.pump();
            expect(callbacks.selectedIds.last, id);
          }

          expect(callbacks.selectedIds, <String?>['com-0', 'com-1', 'com-105']);

          // Callbacks puros de menu e atualização alcançáveis no cabeçalho
          await tester.tap(find.byTooltip('Abrir menu'));
          await tester.pump();
          expect(callbacks.menuCalls, 1);

          await tester.tap(find.byTooltip('Atualizar comunidades'));
          await tester.pump();
          expect(callbacks.refreshCalls, 1);

          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'em desktop 1440px mantém leitura centralizada, contadores 0/1/105 e callbacks puros',
      (tester) async {
        final comunidades = _fictionalComunidades();
        final lightColors = TFSemanticColors.light();
        const width = 1440.0;
        const height = 900.0;

        final callbacks = await _pumpChatComunidades(
          tester,
          width: width,
          height: height,
          textScale: 1.0,
          theme: AppTheme.light,
          comunidades: comunidades,
          unreadPerCommunity: _fictionalUnread,
        );

        expect(tester.takeException(), isNull);

        final appBar = tester.widget<AppBar>(find.byType(AppBar));
        expect(appBar.backgroundColor, TFPrimitiveColors.navy800);

        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, lightColors.background);

        for (final comunidade in comunidades) {
          final id = comunidade.id!;
          final itemFinder = find.byKey(
            ValueKey<String>('chat_comunidade_item_$id'),
          );
          expect(itemFinder, findsOneWidget);

          final rect = tester.getRect(itemFinder);
          expect(rect.width, lessThanOrEqualTo(880.01));
          expect(rect.left, greaterThan(0.0));
          expect(rect.right, lessThan(width));
        }

        expect(
          find.byKey(const ValueKey<String>('chat_comunidade_badge_com-0')),
          findsNothing,
        );
        expect(find.text('1'), findsOneWidget);
        expect(find.text('99+'), findsOneWidget);
        expect(find.text('105'), findsNothing);

        final badge105Finder = find.byKey(
          const ValueKey<String>('chat_comunidade_badge_com-105'),
        );
        final badge105Container = tester.widget<Container>(badge105Finder);
        final badge105Decoration =
            badge105Container.decoration! as BoxDecoration;
        final badge105Text = tester.widget<Text>(
          find.descendant(of: badge105Finder, matching: find.byType(Text)),
        );
        expect(
          _contrastRatio(
            badge105Text.style!.color!,
            badge105Decoration.color!,
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          tester
              .getSemantics(
                find.byKey(const ValueKey<String>('chat_comunidade_item_com-1')),
              )
              .label,
          contains('1 mensagem não lida'),
        );
        expect(
          tester
              .getSemantics(
                find.byKey(
                  const ValueKey<String>('chat_comunidade_item_com-105'),
                ),
              )
              .label,
          contains('Mais de 99 mensagens não lidas'),
        );

        // Callbacks puros selecionar / menu / atualizar
        await tester.tap(
          find.byKey(const ValueKey<String>('chat_comunidade_item_com-105')),
        );
        await tester.pump();
        expect(callbacks.selectedIds, <String?>['com-105']);

        await tester.tap(find.byTooltip('Abrir menu'));
        await tester.pump();
        expect(callbacks.menuCalls, 1);

        await tester.tap(find.byTooltip('Atualizar comunidades'));
        await tester.pump();
        expect(callbacks.refreshCalls, 1);

        // Sem onMenuPressed não exibe botão de menu, mantendo atualizar
        final noMenuCallbacks = await _pumpChatComunidades(
          tester,
          width: width,
          height: height,
          textScale: 1.0,
          theme: AppTheme.light,
          comunidades: comunidades,
          unreadPerCommunity: _fictionalUnread,
          includeMenuCallback: false,
        );
        expect(find.byIcon(Icons.menu), findsNothing);
        expect(find.byType(IconButton), findsOneWidget);
        await tester.tap(find.byTooltip('Atualizar comunidades'));
        await tester.pump();
        expect(noMenuCallbacks.refreshCalls, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'exibe estado vazio TFDS no Claro em 360px (1.6x) e desktop 1440px sem novas ações e com callbacks puros',
      (tester) async {
        final lightColors = TFSemanticColors.light();

        for (final viewport in const <(double, double, double)>[
          (360.0, 800.0, 1.6),
          (1440.0, 900.0, 1.0),
        ]) {
          final (width, height, textScale) = viewport;
          final callbacks = await _pumpChatComunidades(
            tester,
            width: width,
            height: height,
            textScale: textScale,
            theme: AppTheme.light,
            comunidades: const <Comunidade>[],
            unreadPerCommunity: const <String, int>{},
          );

          expect(tester.takeException(), isNull);

          final appBar = tester.widget<AppBar>(find.byType(AppBar));
          expect(appBar.backgroundColor, TFPrimitiveColors.navy800);

          final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
          expect(scaffold.backgroundColor, lightColors.background);

          expect(find.byType(TFEmptyState), findsOneWidget);
          final emptyTitleFinder = find.text('Nenhuma comunidade encontrada');
          expect(emptyTitleFinder, findsOneWidget);

          final emptyTitleRect = tester.getRect(emptyTitleFinder);
          expect(emptyTitleRect.left, greaterThanOrEqualTo(0.0));
          expect(emptyTitleRect.right, lessThanOrEqualTo(width + 0.01));

          // Sem ações novas introduzidas no estado vazio
          expect(find.byType(IconButton), findsNWidgets(2));
          expect(find.byType(ElevatedButton), findsNothing);
          expect(find.byType(TextButton), findsNothing);

          await tester.tap(find.byTooltip('Abrir menu'));
          await tester.pump();
          expect(callbacks.menuCalls, 1);

          await tester.tap(find.byTooltip('Atualizar comunidades'));
          await tester.pump();
          expect(callbacks.refreshCalls, 1);

          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'preserva visual e comportamento originais nos temas Escuro e AXIA',
      (tester) async {
        final comunidades = _fictionalComunidades();

        for (final theme in const <AppTheme>[AppTheme.dark, AppTheme.axia]) {
          final callbacks = await _pumpChatComunidades(
            tester,
            width: 390.0,
            height: 800.0,
            textScale: 1.0,
            theme: theme,
            comunidades: comunidades,
            unreadPerCommunity: _fictionalUnread,
          );

          expect(tester.takeException(), isNull);

          final appBar = tester.widget<AppBar>(find.byType(AppBar));
          expect(appBar.backgroundColor, const Color(0xFF075E54));
          expect(find.byType(ListTile), findsNWidgets(comunidades.length));
          expect(find.byType(CircleAvatar), findsNWidgets(comunidades.length));
          expect(find.text('1'), findsOneWidget);
          expect(find.text('99+'), findsOneWidget);

          final legacyBadgeContainer = tester.widget<Container>(
            find
                .ancestor(
                  of: find.text('99+'),
                  matching: find.byType(Container),
                )
                .first,
          );
          final legacyDecoration =
              legacyBadgeContainer.decoration as BoxDecoration?;
          expect(legacyDecoration?.color, const Color(0xFF25D366));

          await tester.tap(find.byType(ListTile).first);
          await tester.pump();
          expect(callbacks.selectedIds, <String?>['com-0']);

          await tester.tap(find.byIcon(Icons.menu));
          await tester.pump();
          expect(callbacks.menuCalls, 1);

          await tester.tap(find.byIcon(Icons.refresh));
          await tester.pump();
          expect(callbacks.refreshCalls, 1);

          // Estado vazio legado preservado
          await _pumpChatComunidades(
            tester,
            width: 390.0,
            height: 800.0,
            textScale: 1.0,
            theme: theme,
            comunidades: const <Comunidade>[],
          );
          expect(find.byType(TFEmptyState), findsNothing);
          expect(find.byIcon(Icons.groups), findsOneWidget);
          expect(find.text('Nenhuma comunidade encontrada'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
