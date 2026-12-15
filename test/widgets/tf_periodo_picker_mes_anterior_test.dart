import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// ignore: avoid_relative_lib_imports
import '../../lib/design_system/components/inputs/tf_periodo_picker.dart';

class _PickerTestHost {
  DateTimeRange? resultado;
  bool completou = false;

  Future<void> montarEAbrir(
    WidgetTester tester, {
    required DateTimeRange initialDateRange,
    DateTime? firstDate,
    DateTime? lastDate,
    DateTime Function()? clock,
    Size? surfaceSize,
    double textScaleFactor = 1.0,
  }) async {
    resultado = null;
    completou = false;

    if (surfaceSize != null) {
      await tester.binding.setSurfaceSize(surfaceSize);
      addTearDown(() => tester.binding.setSurfaceSize(null));
    }

    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(
              textScaler: TextScaler.linear(textScaleFactor),
            ),
            child: child!,
          );
        },
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () async {
                  final picked = await showTFPeriodoPicker(
                    context: context,
                    initialDateRange: initialDateRange,
                    firstDate: firstDate,
                    lastDate: lastDate,
                    clock: clock,
                  );
                  resultado = picked;
                  completou = true;
                },
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    );

    await reabrir(tester);
  }

  Future<void> reabrir(WidgetTester tester) async {
    resultado = null;
    completou = false;
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
  }
}

Future<void> _tocarAtalho(WidgetTester tester, String label) async {
  final finder = find.widgetWithText(ActionChip, label);
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  const todosAtalhos = [
    'Mês anterior',
    'Este mês',
    'Próximo mês',
    'Este trimestre',
    'Este ano',
  ];

  testWidgets(
    'ordena Mês anterior antes de Este mês e retorna 01/11/2026–30/11/2026 em dezembro de 2026 por toque real',
    (tester) async {
      final host = _PickerTestHost();
      await host.montarEAbrir(
        tester,
        initialDateRange: DateTimeRange(
          start: DateTime(2026, 12, 1),
          end: DateTime(2026, 12, 31),
        ),
        clock: () => DateTime(2026, 12, 13),
      );

      final labels = tester
          .widgetList<ActionChip>(find.byType(ActionChip))
          .map((chip) => (chip.label as Text).data)
          .toList();
      expect(labels, todosAtalhos);

      await _tocarAtalho(tester, 'Mês anterior');

      expect(find.byType(Dialog), findsNothing);
      expect(host.completou, isTrue);
      expect(
        host.resultado,
        DateTimeRange(
          start: DateTime(2026, 11, 1),
          end: DateTime(2026, 11, 30),
        ),
      );
    },
  );

  testWidgets(
    'em janeiro retrocede para dezembro do ano anterior na virada de ano',
    (tester) async {
      final host = _PickerTestHost();
      await host.montarEAbrir(
        tester,
        initialDateRange: DateTimeRange(
          start: DateTime(2026, 1, 1),
          end: DateTime(2026, 1, 31),
        ),
        clock: () => DateTime(2026, 1, 15),
      );

      await _tocarAtalho(tester, 'Mês anterior');

      expect(host.completou, isTrue);
      expect(
        host.resultado,
        DateTimeRange(
          start: DateTime(2025, 12, 1),
          end: DateTime(2025, 12, 31),
        ),
      );
    },
  );

  testWidgets(
    'em março de ano bissexto retorna fevereiro completo incluindo 29/02',
    (tester) async {
      final host = _PickerTestHost();
      await host.montarEAbrir(
        tester,
        initialDateRange: DateTimeRange(
          start: DateTime(2024, 3, 1),
          end: DateTime(2024, 3, 31),
        ),
        clock: () => DateTime(2024, 3, 31),
      );

      await _tocarAtalho(tester, 'Mês anterior');

      expect(host.completou, isTrue);
      expect(
        host.resultado,
        DateTimeRange(
          start: DateTime(2024, 2, 1),
          end: DateTime(2024, 2, 29),
        ),
      );
    },
  );

  testWidgets(
    'em março de ano não bissexto retorna 01/02 a 28/02',
    (tester) async {
      final host = _PickerTestHost();
      await host.montarEAbrir(
        tester,
        initialDateRange: DateTimeRange(
          start: DateTime(2026, 3, 1),
          end: DateTime(2026, 3, 31),
        ),
        clock: () => DateTime(2026, 3, 10),
      );

      await _tocarAtalho(tester, 'Mês anterior');

      expect(host.completou, isTrue);
      expect(
        host.resultado,
        DateTimeRange(
          start: DateTime(2026, 2, 1),
          end: DateTime(2026, 2, 28),
        ),
      );
    },
  );

  testWidgets(
    'deixa somente Mês anterior indisponível quando mês anterior não cabe completo em firstDate ou lastDate',
    (tester) async {
      // firstDate corta o início do mês anterior (01/11/2026 < 02/11/2026)
      final hostFirst = _PickerTestHost();
      await hostFirst.montarEAbrir(
        tester,
        initialDateRange: DateTimeRange(
          start: DateTime(2026, 12, 1),
          end: DateTime(2026, 12, 31),
        ),
        firstDate: DateTime(2026, 11, 2),
        lastDate: DateTime(2030),
        clock: () => DateTime(2026, 12, 13),
      );

      final chipMesAnterior = tester.widget<ActionChip>(
        find.widgetWithText(ActionChip, 'Mês anterior'),
      );
      expect(chipMesAnterior.onPressed, isNull);

      for (final outro in todosAtalhos.skip(1)) {
        final chip = tester.widget<ActionChip>(
          find.widgetWithText(ActionChip, outro),
        );
        expect(chip.onPressed, isNotNull, reason: '$outro deve continuar ativo');
      }

      // Toque no atalho indisponível não fecha nem emite intervalo
      await _tocarAtalho(tester, 'Mês anterior');
      expect(find.byType(Dialog), findsOneWidget);
      expect(hostFirst.completou, isFalse);
      expect(hostFirst.resultado, isNull);

      // Demais atalhos continuam operando normalmente
      await _tocarAtalho(tester, 'Este mês');
      expect(hostFirst.completou, isTrue);
      expect(
        hostFirst.resultado,
        DateTimeRange(
          start: DateTime(2026, 12, 1),
          end: DateTime(2026, 12, 31),
        ),
      );

      // lastDate corta o fim do mês anterior (30/11/2026 > 29/11/2026)
      final hostLast = _PickerTestHost();
      await hostLast.montarEAbrir(
        tester,
        initialDateRange: DateTimeRange(
          start: DateTime(2026, 11, 10),
          end: DateTime(2026, 11, 20),
        ),
        firstDate: DateTime(2020),
        lastDate: DateTime(2026, 11, 29),
        clock: () => DateTime(2026, 12, 13),
      );

      expect(
        tester
            .widget<ActionChip>(find.widgetWithText(ActionChip, 'Mês anterior'))
            .onPressed,
        isNull,
      );
      for (final outro in todosAtalhos.skip(1)) {
        expect(
          tester
              .widget<ActionChip>(find.widgetWithText(ActionChip, outro))
              .onPressed,
          isNotNull,
          reason: '$outro não deve ser alterado pela regra de limite',
        );
      }

      await tester.tap(find.widgetWithText(TextButton, 'Cancelar'));
      await tester.pumpAndSettle();

      // Virada de ano fora do firstDate padrão (janeiro/2020 -> dez/2019 < 2020)
      final hostViradaForaLimite = _PickerTestHost();
      await hostViradaForaLimite.montarEAbrir(
        tester,
        initialDateRange: DateTimeRange(
          start: DateTime(2020, 1, 1),
          end: DateTime(2020, 1, 31),
        ),
        clock: () => DateTime(2020, 1, 15),
      );
      expect(
        tester
            .widget<ActionChip>(find.widgetWithText(ActionChip, 'Mês anterior'))
            .onPressed,
        isNull,
      );
      for (final outro in todosAtalhos.skip(1)) {
        expect(
          tester
              .widget<ActionChip>(find.widgetWithText(ActionChip, outro))
              .onPressed,
          isNotNull,
        );
      }
      await tester.tap(find.widgetWithText(TextButton, 'Cancelar'));
      await tester.pumpAndSettle();

      // Limites exatos contendo o mês anterior completo habilitam o atalho
      final hostExato = _PickerTestHost();
      await hostExato.montarEAbrir(
        tester,
        initialDateRange: DateTimeRange(
          start: DateTime(2026, 11, 10),
          end: DateTime(2026, 11, 20),
        ),
        firstDate: DateTime(2026, 11, 1),
        lastDate: DateTime(2026, 11, 30),
        clock: () => DateTime(2026, 12, 13),
      );

      await _tocarAtalho(tester, 'Mês anterior');
      expect(hostExato.completou, isTrue);
      expect(
        hostExato.resultado,
        DateTimeRange(
          start: DateTime(2026, 11, 1),
          end: DateTime(2026, 11, 30),
        ),
      );
    },
  );

  testWidgets(
    'não emite intervalo ao cancelar pelo botão Cancelar ou Fechar',
    (tester) async {
      final host = _PickerTestHost();
      await host.montarEAbrir(
        tester,
        initialDateRange: DateTimeRange(
          start: DateTime(2026, 12, 1),
          end: DateTime(2026, 12, 31),
        ),
        clock: () => DateTime(2026, 12, 13),
      );

      await tester.tap(find.widgetWithText(TextButton, 'Cancelar'));
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsNothing);
      expect(host.completou, isTrue);
      expect(host.resultado, isNull);

      await host.reabrir(tester);
      await tester.tap(find.byTooltip('Fechar'));
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsNothing);
      expect(host.completou, isTrue);
      expect(host.resultado, isNull);
    },
  );

  testWidgets(
    'preserva setas do calendário, modos Dias/Meses/Anos, atalhos existentes e Salvar',
    (tester) async {
      final host = _PickerTestHost();
      await host.montarEAbrir(
        tester,
        initialDateRange: DateTimeRange(
          start: DateTime(2026, 12, 1),
          end: DateTime(2026, 12, 31),
        ),
        clock: () => DateTime(2026, 12, 13),
      );

      // Seta Mês anterior navega o calendário sem fechar o diálogo
      expect(find.text('Dezembro de 2026'), findsOneWidget);
      await tester.tap(find.byTooltip('Mês anterior'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.text('Novembro de 2026'), findsOneWidget);

      // Alternância entre Meses, Anos e Dias preservada
      await tester.tap(find.text('Meses'));
      await tester.pumpAndSettle();
      expect(find.text('Jan'), findsOneWidget);

      await tester.tap(find.text('Anos'));
      await tester.pumpAndSettle();
      expect(find.text('2025'), findsOneWidget);

      await tester.tap(find.text('Dias'));
      await tester.pumpAndSettle();

      // Confirmar por Salvar preserva o intervalo selecionado
      await tester.tap(find.widgetWithText(ElevatedButton, 'Salvar'));
      await tester.pumpAndSettle();
      expect(host.completou, isTrue);
      expect(
        host.resultado,
        DateTimeRange(
          start: DateTime(2026, 12, 1),
          end: DateTime(2026, 12, 31),
        ),
      );

      // Atalho existente Próximo mês preservado
      await host.reabrir(tester);
      await _tocarAtalho(tester, 'Próximo mês');
      expect(
        host.resultado,
        DateTimeRange(
          start: DateTime(2027, 1, 1),
          end: DateTime(2027, 1, 31),
        ),
      );
    },
  );

  testWidgets(
    'em tela estreita 320x640 a 200%, cinco atalhos e Salvar/Cancelar ficam acessíveis sem overflow',
    (tester) async {
      final host = _PickerTestHost();
      await host.montarEAbrir(
        tester,
        initialDateRange: DateTimeRange(
          start: DateTime(2026, 12, 1),
          end: DateTime(2026, 12, 31),
        ),
        clock: () => DateTime(2026, 12, 13),
        surfaceSize: const Size(320, 640),
        textScaleFactor: 2.0,
      );

      expect(tester.takeException(), isNull);

      for (final label in todosAtalhos) {
        final chipFinder = find.widgetWithText(ActionChip, label);
        expect(chipFinder, findsOneWidget);
        await tester.ensureVisible(chipFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      const viewport = Rect.fromLTWH(0, 0, 320, 640);
      final cancelarFinder = find.widgetWithText(TextButton, 'Cancelar');
      final salvarRodapeFinder = find.widgetWithText(ElevatedButton, 'Salvar');
      expect(cancelarFinder, findsOneWidget);
      expect(salvarRodapeFinder, findsOneWidget);
      expect(viewport.contains(tester.getCenter(cancelarFinder)), isTrue);
      expect(viewport.contains(tester.getCenter(salvarRodapeFinder)), isTrue);

      await _tocarAtalho(tester, 'Mês anterior');
      expect(tester.takeException(), isNull);
      expect(host.completou, isTrue);
      expect(
        host.resultado,
        DateTimeRange(
          start: DateTime(2026, 11, 1),
          end: DateTime(2026, 11, 30),
        ),
      );

      // Cancelar também funciona em 320x640 a 200% sem emitir resultado
      await host.reabrir(tester);
      expect(tester.takeException(), isNull);
      await tester.tap(cancelarFinder);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(host.completou, isTrue);
      expect(host.resultado, isNull);
    },
  );

  testWidgets(
    'em tela estreita 390x844 a 160%, cinco atalhos e Salvar/Cancelar ficam acessíveis sem overflow',
    (tester) async {
      final host = _PickerTestHost();
      await host.montarEAbrir(
        tester,
        initialDateRange: DateTimeRange(
          start: DateTime(2026, 12, 1),
          end: DateTime(2026, 12, 31),
        ),
        clock: () => DateTime(2026, 12, 13),
        surfaceSize: const Size(390, 844),
        textScaleFactor: 1.6,
      );

      expect(tester.takeException(), isNull);

      for (final label in todosAtalhos) {
        final chipFinder = find.widgetWithText(ActionChip, label);
        expect(chipFinder, findsOneWidget);
        await tester.ensureVisible(chipFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      const viewport = Rect.fromLTWH(0, 0, 390, 844);
      final cancelarFinder = find.widgetWithText(TextButton, 'Cancelar');
      final salvarRodapeFinder = find.widgetWithText(ElevatedButton, 'Salvar');
      expect(cancelarFinder, findsOneWidget);
      expect(salvarRodapeFinder, findsOneWidget);
      expect(viewport.contains(tester.getCenter(cancelarFinder)), isTrue);
      expect(viewport.contains(tester.getCenter(salvarRodapeFinder)), isTrue);

      await _tocarAtalho(tester, 'Mês anterior');
      expect(tester.takeException(), isNull);
      expect(host.completou, isTrue);
      expect(
        host.resultado,
        DateTimeRange(
          start: DateTime(2026, 11, 1),
          end: DateTime(2026, 11, 30),
        ),
      );
    },
  );
}
