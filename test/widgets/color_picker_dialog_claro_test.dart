import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/widgets/color_picker_dialog.dart';

class _DialogHarness {
  Color? result;
  bool completed = false;
}

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final lighter = l1 >= l2 ? l1 : l2;
  final darker = l1 >= l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}

String _formatHex(Color color) {
  return '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';
}

Future<_DialogHarness> _openColorPickerDialog(
  WidgetTester tester, {
  required Size surfaceSize,
  required Brightness brightness,
  double textScale = 1.0,
  Color initialColor = const Color(0xFF1E3A5F),
  String title = 'Selecionar Cor de Destaque',
}) async {
  tester.view.physicalSize = surfaceSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final harness = _DialogHarness();

  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(
        brightness: brightness,
        useMaterial3: true,
      ),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        );
      },
      home: Scaffold(
        body: Builder(
          builder: (context) {
            return Center(
              child: ElevatedButton(
                onPressed: () async {
                  harness.result = await showDialog<Color>(
                    context: context,
                    builder: (_) => ColorPickerDialog(
                      initialColor: initialColor,
                      title: title,
                    ),
                  );
                  harness.completed = true;
                },
                child: const Text('Abrir seletor'),
              ),
            );
          },
        ),
      ),
    ),
  );

  await tester.tap(find.text('Abrir seletor'));
  await tester.pumpAndSettle();

  expect(find.byType(ColorPickerDialog), findsOneWidget);
  expect(tester.takeException(), isNull);
  return harness;
}

Rect _getDialogSurfaceRect(WidgetTester tester) {
  final surfaceFinder = find
      .descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(Material),
      )
      .first;
  return tester.getRect(surfaceFinder);
}

void main() {
  group('ColorPickerDialog - Claro (UI-CONF-001.03)', () {
    testWidgets(
      'celular 360px com texto 1,6x: sem overflow, rolagem funcional, presets alcançáveis e Confirmar retorna cor editada',
      (tester) async {
        const viewport = Size(360, 640);
        final harness = await _openColorPickerDialog(
          tester,
          surfaceSize: viewport,
          brightness: Brightness.light,
          textScale: 1.6,
          initialColor: Colors.orange,
        );

        final dialogRect = _getDialogSurfaceRect(tester);
        expect(dialogRect.left, greaterThanOrEqualTo(0));
        expect(dialogRect.top, greaterThanOrEqualTo(0));
        expect(dialogRect.right, lessThanOrEqualTo(viewport.width));
        expect(dialogRect.bottom, lessThanOrEqualTo(viewport.height));

        expect(find.byType(Scrollbar), findsOneWidget);
        expect(find.byType(SingleChildScrollView), findsOneWidget);

        final lastPresetFinder = find.byKey(
          const Key('color_picker_preset_#0A003C'),
        );
        await tester.ensureVisible(lastPresetFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final scrollableState = tester.state<ScrollableState>(
          find.descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.byType(Scrollable),
          ),
        );
        expect(scrollableState.position.maxScrollExtent, greaterThan(0));
        expect(scrollableState.position.pixels, greaterThan(0));

        final presetRect = tester.getRect(lastPresetFinder);
        expect(presetRect.width, greaterThanOrEqualTo(44));
        expect(presetRect.height, greaterThanOrEqualTo(44));

        await tester.tap(lastPresetFinder);
        await tester.pumpAndSettle();

        final hexText = tester.widget<Text>(
          find.byKey(const Key('color_picker_hex_text')),
        );
        expect(hexText.data, '#0A003C');

        final cancelFinder = find.widgetWithText(TextButton, 'Cancelar');
        final confirmFinder = find.widgetWithText(ElevatedButton, 'Confirmar');
        final cancelRect = tester.getRect(cancelFinder);
        final confirmRect = tester.getRect(confirmFinder);

        expect(cancelRect.overlaps(confirmRect), isFalse);
        expect(cancelRect.height, greaterThanOrEqualTo(44));
        expect(confirmRect.height, greaterThanOrEqualTo(44));
        expect(cancelRect.right, lessThanOrEqualTo(viewport.width));
        expect(confirmRect.right, lessThanOrEqualTo(viewport.width));
        expect(cancelRect.bottom, lessThanOrEqualTo(viewport.height));
        expect(confirmRect.bottom, lessThanOrEqualTo(viewport.height));

        await tester.tap(confirmFinder);
        await tester.pumpAndSettle();

        expect(harness.completed, isTrue);
        expect(harness.result, const Color(0xFF0A003C));
        expect(find.byType(ColorPickerDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'celular 390px com texto 1,6x: sem overflow, preset branco legível e Cancelar retorna null',
      (tester) async {
        const viewport = Size(390, 844);
        final harness = await _openColorPickerDialog(
          tester,
          surfaceSize: viewport,
          brightness: Brightness.light,
          textScale: 1.6,
          initialColor: const Color(0xFF1E3A5F),
        );

        final dialogRect = _getDialogSurfaceRect(tester);
        expect(dialogRect.left, greaterThanOrEqualTo(0));
        expect(dialogRect.right, lessThanOrEqualTo(viewport.width));
        expect(dialogRect.bottom, lessThanOrEqualTo(viewport.height));

        final whitePresetFinder = find.byKey(
          const Key('color_picker_preset_#FFFFFF'),
        );
        await tester.ensureVisible(whitePresetFinder);
        await tester.pumpAndSettle();

        await tester.tap(whitePresetFinder);
        await tester.pumpAndSettle();

        final hexText = tester.widget<Text>(
          find.byKey(const Key('color_picker_hex_text')),
        );
        expect(hexText.data, '#FFFFFF');

        final checkIcon = tester.widget<Icon>(
          find.descendant(
            of: whitePresetFinder,
            matching: find.byIcon(Icons.check),
          ),
        );
        expect(
          _contrastRatio(checkIcon.color!, Colors.white),
          greaterThanOrEqualTo(4.5),
        );

        await tester.tap(find.widgetWithText(TextButton, 'Cancelar'));
        await tester.pumpAndSettle();

        expect(harness.completed, isTrue);
        expect(harness.result, isNull);
        expect(find.byType(ColorPickerDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'desktop 1440px: largura limitada, ações lado a lado e edição HSV preserva formato HEX e retorno',
      (tester) async {
        const viewport = Size(1440, 900);
        final harness = await _openColorPickerDialog(
          tester,
          surfaceSize: viewport,
          brightness: Brightness.light,
          textScale: 1.0,
          initialColor: const Color(0xFF1E3A5F),
        );

        final dialogRect = _getDialogSurfaceRect(tester);
        expect(dialogRect.width, lessThanOrEqualTo(480));
        expect(dialogRect.right, lessThanOrEqualTo(viewport.width));
        expect(dialogRect.bottom, lessThanOrEqualTo(viewport.height));

        final cancelRect = tester.getRect(
          find.widgetWithText(TextButton, 'Cancelar'),
        );
        final confirmRect = tester.getRect(
          find.widgetWithText(ElevatedButton, 'Confirmar'),
        );
        expect(cancelRect.overlaps(confirmRect), isFalse);
        expect(cancelRect.right, lessThanOrEqualTo(confirmRect.left));
        expect((cancelRect.center.dy - confirmRect.center.dy).abs(), lessThan(2));

        final sliders = find.byType(Slider);
        expect(sliders, findsNWidgets(3));

        final hueSliderRect = tester.getRect(sliders.at(0));
        await tester.tapAt(
          Offset(
            hueSliderRect.left + hueSliderRect.width * 0.25,
            hueSliderRect.center.dy,
          ),
        );
        await tester.pumpAndSettle();

        final hexText = tester.widget<Text>(
          find.byKey(const Key('color_picker_hex_text')),
        );
        final displayedHex = hexText.data!;
        expect(displayedHex, matches(RegExp(r'^#[0-9A-F]{6}$')));
        expect(displayedHex, isNot('#1E3A5F'));

        await tester.tap(find.widgetWithText(ElevatedButton, 'Confirmar'));
        await tester.pumpAndSettle();

        expect(harness.completed, isTrue);
        expect(harness.result, isNotNull);
        expect(_formatHex(harness.result!), displayedHex);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'contraste WCAG AA do valor HEX e do ícone de seleção em cores claras, médias e escuras',
      (tester) async {
        await _openColorPickerDialog(
          tester,
          surfaceSize: const Size(390, 844),
          brightness: Brightness.light,
          textScale: 1.0,
        );

        final lightTokens = TFSemanticColors.light();
        const testedColors = [
          Colors.orange,
          Colors.cyan,
          Colors.green,
          Colors.white,
          Colors.black,
          Color(0xFF0A003C),
        ];

        for (final presetColor in testedColors) {
          final presetHex = _formatHex(presetColor);
          final presetFinder = find.byKey(Key('color_picker_preset_$presetHex'));
          await tester.ensureVisible(presetFinder);
          await tester.pumpAndSettle();

          await tester.tap(presetFinder);
          await tester.pumpAndSettle();

          final hexBadge = tester.widget<Container>(
            find.byKey(const Key('color_picker_hex_badge')),
          );
          final badgeColor = (hexBadge.decoration! as BoxDecoration).color!;
          final hexText = tester.widget<Text>(
            find.byKey(const Key('color_picker_hex_text')),
          );
          final hexTextColor = hexText.style!.color!;

          expect(hexText.data, presetHex);
          expect(badgeColor, lightTokens.surfaceElevated);
          expect(hexTextColor, lightTokens.textPrimary);
          expect(
            _contrastRatio(hexTextColor, badgeColor),
            greaterThanOrEqualTo(4.5),
          );

          final checkFinder = find.descendant(
            of: presetFinder,
            matching: find.byIcon(Icons.check),
          );
          expect(checkFinder, findsOneWidget);
          final checkIcon = tester.widget<Icon>(checkFinder);
          expect(
            _contrastRatio(checkIcon.color!, presetColor),
            greaterThanOrEqualTo(4.5),
          );
        }

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Escuro/AXIA: preserva experiência original sem badge Claro e mantém retorno',
      (tester) async {
        final harness = await _openColorPickerDialog(
          tester,
          surfaceSize: const Size(1440, 900),
          brightness: Brightness.dark,
          textScale: 1.0,
          initialColor: const Color(0xFF0A003C),
        );

        final alertDialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
        expect(
          alertDialog.backgroundColor,
          TFSemanticColors.dark().surfaceElevated,
        );
        expect(find.byKey(const Key('color_picker_hex_badge')), findsNothing);
        expect(find.byType(Scrollbar), findsNothing);

        final hexText = tester.widget<Text>(find.text('#0A003C'));
        expect(hexText.style?.color, Colors.white);

        final checkFinder = find.byIcon(Icons.check);
        expect(checkFinder, findsOneWidget);
        final presetCircleFinder = find
            .ancestor(of: checkFinder, matching: find.byType(Container))
            .first;
        expect(tester.getSize(presetCircleFinder), const Size(38, 38));

        await tester.tap(find.widgetWithText(ElevatedButton, 'Confirmar'));
        await tester.pumpAndSettle();

        expect(harness.completed, isTrue);
        expect(harness.result, const Color(0xFF0A003C));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
