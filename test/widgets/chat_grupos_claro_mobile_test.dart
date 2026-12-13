import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/grupo_chat.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/chat_grupos_list.dart';

double _contrastRatio(Color foreground, Color background) {
  final l1 = foreground.computeLuminance();
  final l2 = background.computeLuminance();
  final lighter = l1 > l2 ? l1 : l2;
  final darker = l1 > l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}

String _expectedFormattedDate(DateTime? date, DateTime referenceNow) {
  if (date == null) return '';
  final difference = referenceNow.difference(date);
  if (difference.inDays == 0) {
    return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  } else if (difference.inDays == 1) {
    return 'Ontem';
  } else if (difference.inDays < 7) {
    return '${difference.inDays}d';
  } else {
    return '${date.day}/${date.month}';
  }
}

List<GrupoChat> _fictionalGrupos(DateTime now) => <GrupoChat>[
      GrupoChat(
        id: 'grp-0',
        tarefaId: 'tar-0',
        tarefaNome: 'Inspeção Diária do Pátio de Manobras',
        comunidadeId: 'com-1',
        totalMensagens: 0,
        ultimaMensagemAt: null,
        ultimaMensagemPreview: null,
      ),
      GrupoChat(
        id: 'grp-1',
        tarefaId: 'tar-1',
        tarefaNome: 'Manutenção Preventiva do Disjuntor 52-1',
        comunidadeId: 'com-1',
        totalMensagens: 5,
        ultimaMensagemAt: now.subtract(const Duration(minutes: 5)),
        ultimaMensagemPreview: '📷 Imagem',
      ),
      GrupoChat(
        id: 'grp-ontem',
        tarefaId: 'tar-ontem',
        tarefaNome: 'Revisão de Proteção e Teleproteção da Linha 230kV Norte',
        comunidadeId: 'com-1',
        totalMensagens: 42,
        ultimaMensagemAt: now.subtract(const Duration(hours: 26)),
        ultimaMensagemPreview:
            'Equipe confirmou ensaio dos relés principais e liberação para operação assistida.',
      ),
      GrupoChat(
        id: 'grp-105',
        tarefaId: 'tar-105',
        tarefaNome:
            'Adequação de Aterramento e Malha Crítica — Subestação Integrada',
        comunidadeId: 'com-1',
        totalMensagens: 1248,
        ultimaMensagemAt: now.subtract(const Duration(days: 3, hours: 2)),
        ultimaMensagemPreview:
            'Relatório técnico atualizado com medições finais e cronograma de campo aprovado.',
      ),
      GrupoChat(
        id: null,
        tarefaId: 'tar-fallback',
        tarefaNome: 'Vistoria Semanal de Transformadores Auxiliares',
        comunidadeId: 'com-1',
        totalMensagens: 1,
        ultimaMensagemAt: now.subtract(const Duration(days: 15)),
        ultimaMensagemPreview: 'Checklist concluído sem pendências críticas.',
      ),
    ];

const Map<String, int> _fictionalUnread = <String, int>{
  'grp-0': 0,
  'grp-1': 1,
  'grp-ontem': 12,
  'grp-105': 105,
  'tar-fallback': 0,
};

class _ChatGruposCallbacks {
  final List<String> selectedIds = <String>[];
  final List<String> loadedComunidadeIds = <String>[];
  int backCalls = 0;
  int loadCalls = 0;
}

Future<_ChatGruposCallbacks> _pumpChatGrupos(
  WidgetTester tester, {
  required double width,
  required Future<List<GrupoChat>> Function(String comunidadeId) loadGrupos,
  Map<String, int> unreadPerGroup = const <String, int>{},
  String comunidadeId = 'com-1',
  double height = 800.0,
  double textScale = 1.6,
  AppTheme theme = AppTheme.light,
  bool isEmbedded = false,
  Widget? embeddedTitle,
  bool settle = true,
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

  final callbacks = _ChatGruposCallbacks();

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
      home: ChatGruposList(
        key: UniqueKey(),
        comunidadeId: comunidadeId,
        onGrupoSelected: callbacks.selectedIds.add,
        onBack: () => callbacks.backCalls++,
        isEmbedded: isEmbedded,
        embeddedTitle: embeddedTitle,
        loadGrupos: (id) {
          callbacks.loadCalls++;
          callbacks.loadedComunidadeIds.add(id);
          return loadGrupos(id);
        },
        getUnreadCount: (grupoKey) => unreadPerGroup[grupoKey] ?? 0,
      ),
    ),
  );

  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }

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

  group('ChatGruposList — Claro mobile e desktop (UI-CHAT-001)', () {
    for (final width in const <double>[360.0, 390.0]) {
      testWidgets(
        'em ${width.toInt()}px com TextScaler 1.6 alinha TFDS Claro, contraste >=4.5:1, datas, contadores, foco, alcance e callbacks puros',
        (tester) async {
          final now = DateTime.now();
          final grupos = _fictionalGrupos(now);
          final lightColors = TFSemanticColors.light();
          const viewportHeight = 800.0;

          final callbacks = await _pumpChatGrupos(
            tester,
            width: width,
            height: viewportHeight,
            textScale: 1.6,
            theme: AppTheme.light,
            loadGrupos: (_) async => grupos,
            unreadPerGroup: _fictionalUnread,
          );

          expect(tester.takeException(), isNull);
          expect(callbacks.loadCalls, 1);
          expect(callbacks.loadedComunidadeIds, <String>['com-1']);

          // Cabeçalho TFDS navy e superfície Claro sem ações extras
          final appBar = tester.widget<AppBar>(find.byType(AppBar));
          expect(appBar.backgroundColor, TFPrimitiveColors.navy800);
          expect(appBar.foregroundColor, lightColors.textInverse);
          expect(
            _contrastRatio(appBar.foregroundColor!, appBar.backgroundColor!),
            greaterThanOrEqualTo(4.5),
          );

          final titleFinder = find.text('Grupos');
          expect(titleFinder, findsOneWidget);
          final titleRect = tester.getRect(titleFinder);
          expect(titleRect.left, greaterThanOrEqualTo(0.0));
          expect(titleRect.right, lessThanOrEqualTo(width + 0.01));

          final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
          expect(scaffold.backgroundColor, lightColors.background);

          expect(find.byType(IconButton), findsNWidgets(2));
          expect(find.byTooltip('Voltar'), findsOneWidget);
          expect(find.byTooltip('Atualizar grupos'), findsOneWidget);

          // Foco por teclado no primeiro item com destaque TFDS
          final firstItemFinder = find.byKey(
            const ValueKey<String>('chat_grupo_item_grp-0'),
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

          final expectedTapFractions = <String, double>{
            'grp-0': 0.12,
            'grp-1': 0.50,
            'grp-ontem': 0.88,
            'grp-105': 0.50,
            'tar-fallback': 0.25,
          };

          for (final grupo in grupos) {
            final grupoKey = grupo.id ?? grupo.tarefaId;
            final unread = _fictionalUnread[grupoKey] ?? 0;
            final totalMensagens = grupo.totalMensagens ?? 0;
            final expectedPreview =
                (grupo.ultimaMensagemPreview != null &&
                        grupo.ultimaMensagemPreview!.trim().isNotEmpty)
                    ? grupo.ultimaMensagemPreview!.trim()
                    : 'Nenhuma mensagem';
            final expectedDate =
                _expectedFormattedDate(grupo.ultimaMensagemAt, now);

            final itemFinder = find.byKey(
              ValueKey<String>('chat_grupo_item_$grupoKey'),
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

            // Rótulo completo do grupo
            final itemTitleFinder = find.descendant(
              of: itemFinder,
              matching: find.text(grupo.tarefaNome),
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

            // Preview da última mensagem
            final itemPreviewFinder = find.descendant(
              of: itemFinder,
              matching: find.text(expectedPreview),
            );
            expect(itemPreviewFinder, findsOneWidget);
            final previewWidget = tester.widget<Text>(itemPreviewFinder);
            expect(previewWidget.maxLines, isNull);
            expect(previewWidget.overflow, isNull);
            expect(previewWidget.style?.color, lightColors.textSecondary);
            expect(
              _contrastRatio(previewWidget.style!.color!, lightColors.surface),
              greaterThanOrEqualTo(4.5),
            );
            final itemPreviewRect = tester.getRect(itemPreviewFinder);
            expect(itemPreviewRect.left, greaterThanOrEqualTo(0.0));
            expect(itemPreviewRect.right, lessThanOrEqualTo(width + 0.01));

            // Data formatada
            final dateFinder = find.byKey(
              ValueKey<String>('chat_grupo_date_$grupoKey'),
            );
            if (expectedDate.isEmpty) {
              expect(dateFinder, findsNothing);
            } else {
              expect(dateFinder, findsOneWidget);
              final dateWidget = tester.widget<Text>(dateFinder);
              expect(dateWidget.data, expectedDate);
              final expectedDateColor =
                  unread > 0 ? lightColors.primary : lightColors.textSecondary;
              expect(dateWidget.style?.color, expectedDateColor);
              expect(
                _contrastRatio(dateWidget.style!.color!, lightColors.surface),
                greaterThanOrEqualTo(4.5),
              );
              final dateRect = tester.getRect(dateFinder);
              expect(dateRect.left, greaterThanOrEqualTo(0.0));
              expect(dateRect.right, lessThanOrEqualTo(width + 0.01));
            }

            // Contador total de mensagens
            final totalBadgeFinder = find.byKey(
              ValueKey<String>('chat_grupo_total_badge_$grupoKey'),
            );
            if (totalMensagens <= 0) {
              expect(totalBadgeFinder, findsNothing);
            } else {
              expect(totalBadgeFinder, findsOneWidget);
              final totalRect = tester.getRect(totalBadgeFinder);
              expect(totalRect.left, greaterThanOrEqualTo(0.0));
              expect(totalRect.right, lessThanOrEqualTo(width + 0.01));

              final totalContainer = tester.widget<Container>(totalBadgeFinder);
              final totalDecoration =
                  totalContainer.decoration! as BoxDecoration;
              final totalTextWidget = tester.widget<Text>(
                find.descendant(
                  of: totalBadgeFinder,
                  matching: find.byType(Text),
                ),
              );
              expect(totalTextWidget.data, '$totalMensagens');
              expect(totalDecoration.color, lightColors.surfaceSecondary);
              expect(totalTextWidget.style?.color, lightColors.textSecondary);
              expect(
                _contrastRatio(
                  totalTextWidget.style!.color!,
                  totalDecoration.color!,
                ),
                greaterThanOrEqualTo(4.5),
              );

              final expectedTotalSemantics = totalMensagens == 1
                  ? '1 mensagem no total'
                  : '$totalMensagens mensagens no total';
              expect(
                tester.getSemantics(itemFinder).label,
                contains(expectedTotalSemantics),
              );
            }

            // Badge de não lidas (sem branco sobre #25D366)
            final unreadBadgeFinder = find.byKey(
              ValueKey<String>('chat_grupo_unread_badge_$grupoKey'),
            );
            if (unread <= 0) {
              expect(unreadBadgeFinder, findsNothing);
            } else {
              expect(unreadBadgeFinder, findsOneWidget);
              final unreadRect = tester.getRect(unreadBadgeFinder);
              expect(unreadRect.left, greaterThanOrEqualTo(0.0));
              expect(unreadRect.right, lessThanOrEqualTo(width + 0.01));

              final unreadContainer =
                  tester.widget<Container>(unreadBadgeFinder);
              final unreadDecoration =
                  unreadContainer.decoration! as BoxDecoration;
              final unreadTextWidget = tester.widget<Text>(
                find.descendant(
                  of: unreadBadgeFinder,
                  matching: find.byType(Text),
                ),
              );

              final expectedUnreadText = unread > 99 ? '99+' : '$unread';
              expect(unreadTextWidget.data, expectedUnreadText);
              if (unread > 99) {
                expect(find.text('$unread'), findsNothing);
              }

              expect(unreadDecoration.color, lightColors.primary);
              expect(unreadDecoration.color, isNot(const Color(0xFF25D366)));
              expect(
                unreadTextWidget.style?.color,
                lightColors.primaryForeground,
              );
              expect(
                _contrastRatio(
                  unreadTextWidget.style!.color!,
                  unreadDecoration.color!,
                ),
                greaterThanOrEqualTo(4.5),
              );

              final expectedUnreadSemantics = unread == 1
                  ? '1 mensagem não lida'
                  : (unread > 99
                      ? 'Mais de 99 mensagens não lidas'
                      : '$unread mensagens não lidas');
              expect(
                tester.getSemantics(itemFinder).label,
                contains(expectedUnreadSemantics),
              );
            }

            // Toque alcançável no item inteiro preservando ordem e fallback de id
            final tapPoint = _visibleOffsetInItem(
              tester,
              itemFinder,
              viewportHeight: viewportHeight,
              horizontalFraction: expectedTapFractions[grupoKey]!,
            );
            expect(tapPoint.dx, greaterThanOrEqualTo(0.0));
            expect(tapPoint.dx, lessThanOrEqualTo(width));
            await tester.tapAt(tapPoint);
            await tester.pump();
            expect(callbacks.selectedIds.last, grupoKey);
          }

          expect(callbacks.selectedIds, <String>[
            'grp-0',
            'grp-1',
            'grp-ontem',
            'grp-105',
            'tar-fallback',
          ]);

          // Callbacks puros de Voltar e Atualizar
          await tester.tap(find.byTooltip('Voltar'));
          await tester.pump();
          expect(callbacks.backCalls, 1);

          await tester.tap(find.byTooltip('Atualizar grupos'));
          await tester.pumpAndSettle();
          expect(callbacks.loadCalls, 2);
          expect(callbacks.loadedComunidadeIds, <String>['com-1', 'com-1']);

          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'em desktop 1440px mantém leitura centralizada, datas, contadores, contraste >=4.5:1 e callbacks puros',
      (tester) async {
        final now = DateTime.now();
        final grupos = _fictionalGrupos(now);
        final lightColors = TFSemanticColors.light();
        const width = 1440.0;
        const height = 900.0;

        final callbacks = await _pumpChatGrupos(
          tester,
          width: width,
          height: height,
          textScale: 1.0,
          theme: AppTheme.light,
          loadGrupos: (_) async => grupos,
          unreadPerGroup: _fictionalUnread,
        );

        expect(tester.takeException(), isNull);

        final appBar = tester.widget<AppBar>(find.byType(AppBar));
        expect(appBar.backgroundColor, TFPrimitiveColors.navy800);

        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, lightColors.background);

        for (final grupo in grupos) {
          final grupoKey = grupo.id ?? grupo.tarefaId;
          final itemFinder = find.byKey(
            ValueKey<String>('chat_grupo_item_$grupoKey'),
          );
          expect(itemFinder, findsOneWidget);

          final rect = tester.getRect(itemFinder);
          expect(rect.width, lessThanOrEqualTo(880.01));
          expect(rect.left, greaterThan(0.0));
          expect(rect.right, lessThan(width));
        }

        expect(
          find.byKey(const ValueKey<String>('chat_grupo_unread_badge_grp-0')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('chat_grupo_total_badge_grp-0')),
          findsNothing,
        );
        expect(find.text('Ontem'), findsOneWidget);
        expect(find.text('3d'), findsOneWidget);
        expect(find.text('1248'), findsOneWidget);
        expect(find.text('99+'), findsOneWidget);
        expect(find.text('105'), findsNothing);

        final unread105Finder = find.byKey(
          const ValueKey<String>('chat_grupo_unread_badge_grp-105'),
        );
        final unread105Container = tester.widget<Container>(unread105Finder);
        final unread105Decoration =
            unread105Container.decoration! as BoxDecoration;
        final unread105Text = tester.widget<Text>(
          find.descendant(of: unread105Finder, matching: find.byType(Text)),
        );
        expect(
          _contrastRatio(
            unread105Text.style!.color!,
            unread105Decoration.color!,
          ),
          greaterThanOrEqualTo(4.5),
        );

        await tester.tap(
          find.byKey(const ValueKey<String>('chat_grupo_item_grp-105')),
        );
        await tester.pump();
        expect(callbacks.selectedIds, <String>['grp-105']);

        await tester.tap(find.byTooltip('Voltar'));
        await tester.pump();
        expect(callbacks.backCalls, 1);

        await tester.tap(find.byTooltip('Atualizar grupos'));
        await tester.pumpAndSettle();
        expect(callbacks.loadCalls, 2);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'evolui estados carregando e vazio TFDS no Claro em 360px (1.6x) e desktop 1440px com callbacks puros',
      (tester) async {
        final lightColors = TFSemanticColors.light();

        for (final viewport in const <(double, double, double)>[
          (360.0, 800.0, 1.6),
          (1440.0, 900.0, 1.0),
        ]) {
          final (width, height, textScale) = viewport;
          final completer = Completer<List<GrupoChat>>();
          int callCount = 0;

          final callbacks = await _pumpChatGrupos(
            tester,
            width: width,
            height: height,
            textScale: textScale,
            theme: AppTheme.light,
            settle: false,
            loadGrupos: (_) {
              callCount++;
              if (callCount == 1) {
                return completer.future;
              }
              return Future<List<GrupoChat>>.value(const <GrupoChat>[]);
            },
          );

          expect(tester.takeException(), isNull);

          // Estado carregando TFDS
          final appBar = tester.widget<AppBar>(find.byType(AppBar));
          expect(appBar.backgroundColor, TFPrimitiveColors.navy800);

          final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
          expect(scaffold.backgroundColor, lightColors.background);

          expect(find.byType(TFLoading), findsOneWidget);
          expect(find.byType(CircularProgressIndicator), findsOneWidget);

          final loadingTextFinder = find.text('Carregando grupos...');
          expect(loadingTextFinder, findsOneWidget);
          final loadingText = tester.widget<Text>(loadingTextFinder);
          expect(loadingText.style?.color, lightColors.textSecondary);
          expect(
            _contrastRatio(loadingText.style!.color!, lightColors.background),
            greaterThanOrEqualTo(4.5),
          );
          final loadingRect = tester.getRect(loadingTextFinder);
          expect(loadingRect.left, greaterThanOrEqualTo(0.0));
          expect(loadingRect.right, lessThanOrEqualTo(width + 0.01));

          // Transição para estado vazio TFDS
          completer.complete(const <GrupoChat>[]);
          await tester.pumpAndSettle();

          expect(find.byType(TFLoading), findsNothing);
          expect(find.byType(TFEmptyState), findsOneWidget);

          final emptyTitleFinder = find.text('Nenhum grupo encontrado');
          expect(emptyTitleFinder, findsOneWidget);
          final emptyTitleRect = tester.getRect(emptyTitleFinder);
          expect(emptyTitleRect.left, greaterThanOrEqualTo(0.0));
          expect(emptyTitleRect.right, lessThanOrEqualTo(width + 0.01));

          // Sem ações extras no estado vazio
          expect(find.byType(IconButton), findsNWidgets(2));
          expect(find.byType(ElevatedButton), findsNothing);
          expect(find.byType(TextButton), findsNothing);

          await tester.tap(find.byTooltip('Voltar'));
          await tester.pump();
          expect(callbacks.backCalls, 1);

          await tester.tap(find.byTooltip('Atualizar grupos'));
          await tester.pumpAndSettle();
          expect(callbacks.loadCalls, 2);

          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'preserva modo embutido com embeddedTitle, callback proprio, sem botao Voltar e com Atualizar',
      (tester) async {
        final now = DateTime.now();
        final grupos = _fictionalGrupos(now);

        for (final viewport in const <(double, double, double)>[
          (360.0, 800.0, 1.6),
          (1440.0, 900.0, 1.0),
        ]) {
          final (width, height, textScale) = viewport;
          int embeddedTitleTaps = 0;

          final callbacks = await _pumpChatGrupos(
            tester,
            width: width,
            height: height,
            textScale: textScale,
            theme: AppTheme.light,
            isEmbedded: true,
            embeddedTitle: InkWell(
              onTap: () => embeddedTitleTaps++,
              child: const Text(
                'Operação Leste',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            loadGrupos: (_) async => grupos,
            unreadPerGroup: _fictionalUnread,
          );

          expect(tester.takeException(), isNull);

          expect(find.byIcon(Icons.arrow_back), findsNothing);
          expect(find.byTooltip('Voltar'), findsNothing);
          expect(find.byType(IconButton), findsOneWidget);
          expect(find.byTooltip('Atualizar grupos'), findsOneWidget);

          final embeddedTitleFinder = find.text('Operação Leste');
          expect(embeddedTitleFinder, findsOneWidget);
          final embeddedRect = tester.getRect(embeddedTitleFinder);
          expect(embeddedRect.left, greaterThanOrEqualTo(0.0));
          expect(embeddedRect.right, lessThanOrEqualTo(width + 0.01));

          await tester.tap(embeddedTitleFinder);
          await tester.pump();
          expect(embeddedTitleTaps, 1);

          await tester.tap(find.byTooltip('Atualizar grupos'));
          await tester.pumpAndSettle();
          expect(callbacks.loadCalls, 2);

          await tester.tap(
            find.byKey(const ValueKey<String>('chat_grupo_item_grp-0')),
          );
          await tester.pump();
          expect(callbacks.selectedIds, <String>['grp-0']);
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'preserva visual e comportamento originais nos temas Escuro e AXIA',
      (tester) async {
        final now = DateTime.now();
        final grupos = _fictionalGrupos(now);

        for (final theme in const <AppTheme>[AppTheme.dark, AppTheme.axia]) {
          // Carregando legado
          final loadingCompleter = Completer<List<GrupoChat>>();
          await _pumpChatGrupos(
            tester,
            width: 390.0,
            height: 800.0,
            textScale: 1.0,
            theme: theme,
            settle: false,
            loadGrupos: (_) => loadingCompleter.future,
            unreadPerGroup: _fictionalUnread,
          );
          expect(find.byType(TFLoading), findsNothing);
          expect(find.byType(CircularProgressIndicator), findsOneWidget);
          loadingCompleter.complete(grupos);
          await tester.pumpAndSettle();

          // Lista legada
          final appBar = tester.widget<AppBar>(find.byType(AppBar));
          expect(appBar.backgroundColor, const Color(0xFF075E54));
          expect(find.byType(ListTile), findsNWidgets(grupos.length));
          expect(find.byType(CircleAvatar), findsNWidgets(grupos.length));
          expect(find.text('Ontem'), findsOneWidget);
          expect(find.text('3d'), findsOneWidget);
          expect(find.text('1248'), findsOneWidget);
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

          // Callbacks puros no modo legado
          final callbacks = await _pumpChatGrupos(
            tester,
            width: 390.0,
            height: 800.0,
            textScale: 1.0,
            theme: theme,
            loadGrupos: (_) async => grupos,
            unreadPerGroup: _fictionalUnread,
          );

          await tester.tap(find.byType(ListTile).first);
          await tester.pump();
          expect(callbacks.selectedIds, <String>['grp-0']);

          await tester.tap(find.byIcon(Icons.arrow_back));
          await tester.pump();
          expect(callbacks.backCalls, 1);

          await tester.tap(find.byIcon(Icons.refresh));
          await tester.pumpAndSettle();
          expect(callbacks.loadCalls, 2);

          // Modo embutido legado
          await _pumpChatGrupos(
            tester,
            width: 390.0,
            height: 800.0,
            textScale: 1.0,
            theme: theme,
            isEmbedded: true,
            embeddedTitle: const Text('Título Embutido Legado'),
            loadGrupos: (_) async => grupos,
            unreadPerGroup: _fictionalUnread,
          );
          expect(find.byIcon(Icons.arrow_back), findsNothing);
          expect(find.text('Título Embutido Legado'), findsOneWidget);

          // Estado vazio legado
          await _pumpChatGrupos(
            tester,
            width: 390.0,
            height: 800.0,
            textScale: 1.0,
            theme: theme,
            loadGrupos: (_) async => const <GrupoChat>[],
          );
          expect(find.byType(TFEmptyState), findsNothing);
          expect(find.byIcon(Icons.chat_bubble_outline), findsOneWidget);
          expect(find.text('Nenhum grupo encontrado'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
