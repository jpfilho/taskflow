import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/utils/responsive.dart';
import 'package:task2026/widgets/task_table.dart';

double _contrastRatio(Color foreground, Color background) {
  final effectiveBg = background.a < 1.0
      ? Color.alphaBlend(background, Colors.white)
      : background;
  final effectiveFg = foreground.a < 1.0
      ? Color.alphaBlend(foreground, effectiveBg)
      : foreground;
  final l1 = effectiveFg.computeLuminance();
  final l2 = effectiveBg.computeLuminance();
  final lighter = l1 > l2 ? l1 : l2;
  final darker = l1 > l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}

Widget _buildHeaderHarness({
  required ThemeData theme,
  required bool isMobile,
  required VoidCallback? onConfigureColumns,
  double width = 640,
  double textScale = 1.0,
  FocusNode? columnsFocusNode,
}) {
  return MaterialApp(
    theme: theme,
    home: MediaQuery(
      data: MediaQueryData(
        size: Size(width, 400),
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: TaskTableHeaderBar(
              isMobile: isMobile,
              onConfigureColumns: onConfigureColumns,
              columnsFocusNode: columnsFocusNode,
            ),
          ),
        ),
      ),
    ),
  );
}

BoxDecoration _findBarDecoration(WidgetTester tester) {
  final container = tester.widget<Container>(
    find
        .descendant(
          of: find.byType(TaskTableHeaderBar),
          matching: find.byType(Container),
        )
        .first,
  );
  return container.decoration! as BoxDecoration;
}

BoxDecoration _findButtonDecoration(WidgetTester tester) {
  final container = tester.widget<Container>(
    find
        .descendant(
          of: find.byKey(TaskTableHeaderBar.columnsButtonKey),
          matching: find.byType(Container),
        )
        .first,
  );
  return container.decoration! as BoxDecoration;
}

void main() {
  group('TaskTableHeaderBar - altura, conteúdo e semântica', () {
    testWidgets(
      'mantém altura fixa de 25 px, textos, tooltip, área de toque >= 24 px e semântica de botão',
      (tester) async {
        var calls = 0;
        final semanticsHandle = tester.ensureSemantics();

        try {
          await tester.pumpWidget(
            _buildHeaderHarness(
              theme: TaskFlowTheme.light(),
              isMobile: false,
              onConfigureColumns: () => calls++,
            ),
          );

          final barFinder = find.byType(TaskTableHeaderBar);
          final buttonFinder = find.byKey(TaskTableHeaderBar.columnsButtonKey);
          final titleFinder = find.text(TaskTableHeaderBar.titleText);
          final columnsFinder = find.text(TaskTableHeaderBar.columnsLabel);
          final iconFinder = find.byIcon(Icons.tune_rounded);
          final tooltipFinder = find.byType(Tooltip);

          expect(titleFinder, findsOneWidget);
          expect(columnsFinder, findsOneWidget);
          expect(iconFinder, findsOneWidget);
          expect(tooltipFinder, findsOneWidget);

          final tooltip = tester.widget<Tooltip>(tooltipFinder);
          expect(
            tooltip.message,
            'Personalizar colunas (expandir área do Gantt)',
          );

          final barRect = tester.getRect(barFinder);
          final buttonRect = tester.getRect(buttonFinder);
          final titleRect = tester.getRect(titleFinder);
          final columnsRect = tester.getRect(columnsFinder);

          expect(barRect.height, equals(Responsive.kActivitiesHeaderTopHeight));
          expect(barRect.height, equals(25.0));

          // Área de toque de pelo menos 24 px dentro dos 25 px da faixa
          expect(buttonRect.height, greaterThanOrEqualTo(24.0));
          expect(buttonRect.height, lessThanOrEqualTo(barRect.height));
          expect(buttonRect.width, greaterThanOrEqualTo(24.0));
          expect(buttonRect.top, greaterThanOrEqualTo(barRect.top));
          expect(buttonRect.bottom, lessThanOrEqualTo(barRect.bottom));
          expect(buttonRect.left, greaterThanOrEqualTo(barRect.left));
          expect(buttonRect.right, lessThanOrEqualTo(barRect.right));

          // Rótulos contidos na faixa e sem colisão
          expect(titleRect.top, greaterThanOrEqualTo(barRect.top));
          expect(titleRect.bottom, lessThanOrEqualTo(barRect.bottom));
          expect(columnsRect.top, greaterThanOrEqualTo(buttonRect.top));
          expect(columnsRect.bottom, lessThanOrEqualTo(buttonRect.bottom));
          expect(titleRect.right, lessThanOrEqualTo(buttonRect.left));

          // Semântica de botão habilitado e clicável
          final semanticsData = tester
              .getSemantics(buttonFinder)
              .getSemanticsData();
          expect(semanticsData.flagsCollection.isButton, isTrue);
          expect(
            semanticsData.flagsCollection.isEnabled,
            equals(Tristate.isTrue),
          );
          expect(semanticsData.hasAction(SemanticsAction.tap), isTrue);
          expect(semanticsData.label, contains('Colunas'));
          expect(
            semanticsData.tooltip,
            equals(TaskTableHeaderBar.columnsTooltip),
          );

          // Callback clicável
          await tester.tap(buttonFinder);
          await tester.pump();
          expect(calls, equals(1));
        } finally {
          semanticsHandle.dispose();
        }
      },
    );
  });

  group('TaskTableHeaderBar - largura estreita (320 px) e TextScaler 1.25', () {
    for (final isMobile in [true, false]) {
      testWidgets(
        'não corta rótulos nem estoura 25 px a 320 px com TextScaler 1.25 (isMobile: $isMobile)',
        (tester) async {
          await tester.pumpWidget(
            _buildHeaderHarness(
              theme: TaskFlowTheme.light(),
              isMobile: isMobile,
              width: 320,
              textScale: 1.25,
              onConfigureColumns: () {},
            ),
          );

          expect(tester.takeException(), isNull);

          final barRect = tester.getRect(find.byType(TaskTableHeaderBar));
          final buttonRect = tester.getRect(
            find.byKey(TaskTableHeaderBar.columnsButtonKey),
          );
          final titleFinder = find.text(TaskTableHeaderBar.titleText);
          final columnsFinder = find.text(TaskTableHeaderBar.columnsLabel);
          final titleRect = tester.getRect(titleFinder);
          final columnsRect = tester.getRect(columnsFinder);

          expect(barRect.width, equals(320.0));
          expect(barRect.height, equals(Responsive.kActivitiesHeaderTopHeight));

          expect(buttonRect.height, greaterThanOrEqualTo(24.0));
          expect(buttonRect.height, lessThanOrEqualTo(25.0));
          expect(buttonRect.right, lessThanOrEqualTo(barRect.right));
          expect(titleRect.left, greaterThanOrEqualTo(barRect.left));
          expect(titleRect.right, lessThanOrEqualTo(buttonRect.left));
          expect(titleRect.top, greaterThanOrEqualTo(barRect.top));
          expect(titleRect.bottom, lessThanOrEqualTo(barRect.bottom));
          expect(columnsRect.top, greaterThanOrEqualTo(buttonRect.top));
          expect(columnsRect.bottom, lessThanOrEqualTo(buttonRect.bottom));
          expect(columnsRect.right, lessThanOrEqualTo(buttonRect.right));

          // Garante que nenhum rótulo foi truncado/elipsado
          final titleParagraph = tester.renderObject<RenderParagraph>(titleFinder);
          final columnsParagraph = tester.renderObject<RenderParagraph>(
            columnsFinder,
          );
          expect(titleParagraph.didExceedMaxLines, isFalse);
          expect(columnsParagraph.didExceedMaxLines, isFalse);
        },
      );
    }
  });

  group('TaskTableHeaderBar - teclado (Tab/Enter/Space), foco visível e hover', () {
    testWidgets(
      'recebe foco via Tab com indicador visível e aciona callback com Enter e Space',
      (tester) async {
        var calls = 0;
        final focusNode = FocusNode();
        addTearDown(focusNode.dispose);

        await tester.pumpWidget(
          _buildHeaderHarness(
            theme: TaskFlowTheme.light(),
            isMobile: false,
            columnsFocusNode: focusNode,
            onConfigureColumns: () => calls++,
          ),
        );

        final colors = TaskFlowTheme.light()
            .extension<TaskFlowThemeExtension>()!
            .colors;

        // Antes do foco, borda é transparente
        final unfocusedDecoration = _findButtonDecoration(tester);
        expect(unfocusedDecoration.border!.top.color, equals(Colors.transparent));

        // Tab move o foco para o botão Colunas
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(focusNode.hasFocus, isTrue);

        // Foco visível com token TFDS borderFocus
        final focusedDecoration = _findButtonDecoration(tester);
        expect(focusedDecoration.border!.top.color, equals(colors.borderFocus));

        // Enter aciona o callback
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(calls, equals(1));

        // Space aciona o callback
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(calls, equals(2));
      },
    );

    testWidgets('aplica destaque visual em hover e restaura ao sair', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildHeaderHarness(
          theme: TaskFlowTheme.light(),
          isMobile: false,
          onConfigureColumns: () {},
        ),
      );

      final colors = TaskFlowTheme.light()
          .extension<TaskFlowThemeExtension>()!
          .colors;
      final buttonFinder = find.byKey(TaskTableHeaderBar.columnsButtonKey);

      expect(_findButtonDecoration(tester).color, equals(Colors.transparent));

      final gesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);

      await gesture.moveTo(tester.getCenter(buttonFinder));
      await tester.pump();

      expect(_findButtonDecoration(tester).color, equals(colors.hover));

      await gesture.moveTo(const Offset(5, 300));
      await tester.pump();

      expect(_findButtonDecoration(tester).color, equals(Colors.transparent));
    });
  });

  group('TaskTableHeaderBar - tokens TFDS e contraste nos 3 temas', () {
    final themes = <String, ThemeData>{
      'Light': TaskFlowTheme.light(),
      'Dark': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    };

    for (final entry in themes.entries) {
      testWidgets(
        'usa tokens TFDS com contraste WCAG AA (>= 4.5:1) em repouso, hover e foco no tema ${entry.key}',
        (tester) async {
          final theme = entry.value;
          final colors = theme.extension<TaskFlowThemeExtension>()!.colors;
          final focusNode = FocusNode();
          addTearDown(focusNode.dispose);

          await tester.pumpWidget(
            _buildHeaderHarness(
              theme: theme,
              isMobile: false,
              columnsFocusNode: focusNode,
              onConfigureColumns: () {},
            ),
          );

          final barDecoration = _findBarDecoration(tester);
          final barBg = barDecoration.color!;
          final barBorderColor = barDecoration.border!.bottom.color;

          expect(barBg, equals(colors.surfaceSecondary));
          expect(barBorderColor, equals(colors.borderDefault));

          final titleText = tester.widget<Text>(
            find.text(TaskTableHeaderBar.titleText),
          );
          final columnsText = tester.widget<Text>(
            find.text(TaskTableHeaderBar.columnsLabel),
          );
          final columnsIcon = tester.widget<Icon>(
            find.byIcon(Icons.tune_rounded),
          );

          final titleColor = titleText.style!.color!;
          final normalActionColor = columnsText.style!.color!;

          expect(titleColor, equals(colors.textSecondary));
          expect(columnsIcon.color, equals(normalActionColor));

          // Contraste em estado normal (>= 4.5:1)
          expect(
            _contrastRatio(titleColor, barBg),
            greaterThanOrEqualTo(4.5),
            reason: 'Contraste de ATIVIDADES no tema ${entry.key}',
          );
          expect(
            _contrastRatio(normalActionColor, barBg),
            greaterThanOrEqualTo(4.5),
            reason: 'Contraste de Colunas (normal) no tema ${entry.key}',
          );

          // Estado hover: contraste do rótulo sobre fundo mesclado (>= 4.5:1)
          final gesture = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          await gesture.addPointer(location: Offset.zero);
          addTearDown(gesture.removePointer);

          final buttonFinder = find.byKey(TaskTableHeaderBar.columnsButtonKey);
          await gesture.moveTo(tester.getCenter(buttonFinder));
          await tester.pump();

          final hoverButtonBg = _findButtonDecoration(tester).color!;
          final effectiveHoverBg = Color.alphaBlend(hoverButtonBg, barBg);
          final hoverActionColor = tester
              .widget<Text>(find.text(TaskTableHeaderBar.columnsLabel))
              .style!
              .color!;

          expect(
            _contrastRatio(hoverActionColor, effectiveHoverBg),
            greaterThanOrEqualTo(4.5),
            reason: 'Contraste de Colunas (hover) no tema ${entry.key}',
          );

          // Sai do hover e entra em foco via Tab
          await gesture.moveTo(const Offset(5, 300));
          await tester.pump();

          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          expect(focusNode.hasFocus, isTrue);

          final focusDecoration = _findButtonDecoration(tester);
          final focusBorderColor = focusDecoration.border!.top.color;
          final effectiveFocusBg = Color.alphaBlend(
            focusDecoration.color!,
            barBg,
          );
          final focusActionColor = tester
              .widget<Text>(find.text(TaskTableHeaderBar.columnsLabel))
              .style!
              .color!;

          expect(focusBorderColor, equals(colors.borderFocus));
          expect(
            _contrastRatio(focusBorderColor, barBg),
            greaterThanOrEqualTo(3.0),
            reason: 'Contraste da borda de foco no tema ${entry.key}',
          );
          expect(
            _contrastRatio(focusActionColor, effectiveFocusBg),
            greaterThanOrEqualTo(4.5),
            reason: 'Contraste de Colunas (foco) no tema ${entry.key}',
          );
        },
      );
    }
  });
}
