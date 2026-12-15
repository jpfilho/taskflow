import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/task_sort_rule.dart';
import 'package:task2026/widgets/common/task_sort_rules_dialog.dart';

import '../helpers/real_font_loader.dart';

void main() {
  setUpAll(loadRealTestFonts);

  const initialTwoRules = [
    TaskSortRule(column: 'COORDENADOR', ascending: true),
    TaskSortRule(column: 'EXECUTOR', ascending: false),
  ];

  Future<void> pumpDialogHost(
    WidgetTester tester, {
    required Size size,
    required double textScale,
    required bool isMobile,
    required void Function(bool?) onDialogResult,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final theme = TaskFlowTheme.light();
    await tester.pumpWidget(
      MaterialApp(
        theme: theme.copyWith(
          textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
        ),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                final result = await TaskSortRulesDialog.show(
                  context,
                  isMobile: isMobile,
                );
                onDialogResult(result);
              },
              child: const Text('Ordenação'),
            ),
          ),
        ),
      ),
    );
  }

  Future<List<TaskSortRule>> readPersistedRules() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('taskflow_multi_sort_rules_v1');
    expect(raw, isNotNull);
    return (jsonDecode(raw!) as List<dynamic>)
        .map((item) => TaskSortRule.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  for (final (width, height, scale) in [
    (320.0, 640.0, 2.0),
    (390.0, 844.0, 1.6),
  ]) {
    testWidgets(
      'Tema Claro em ${width.toInt()}x${height.toInt()} (${(scale * 100).toInt()}%) renderiza duas regras sem overflow e aplica com persistência simulada',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final service = TaskSortService.instance;
        await service.saveRules(initialTwoRules);

        bool? dialogResult;
        await pumpDialogHost(
          tester,
          size: Size(width, height),
          textScale: scale,
          isMobile: true,
          onDialogResult: (value) => dialogResult = value,
        );

        await tester.tap(find.text('Ordenação'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        expect(find.text('Ordenação em Múltiplos Níveis'), findsOneWidget);
        expect(
          find.text(
            'Defina a ordem principal e critérios secundários para desempate',
          ),
          findsOneWidget,
        );
        expect(
          find.text('em caso de empate, depois ordenar por:'),
          findsOneWidget,
        );
        expect(
          find.text('Adicionar Sub-ordenação (Critério de Desempate)'),
          findsOneWidget,
        );
        expect(find.byType(DropdownButton<String>), findsNWidgets(2));
        expect(find.text('COORDENADOR'), findsOneWidget);
        expect(find.text('EXECUTOR'), findsOneWidget);
        expect(find.text('Crescente'), findsOneWidget);
        expect(find.text('Decrescente'), findsOneWidget);
        expect(
          find.byTooltip('Remover este critério de desempate'),
          findsOneWidget,
        );
        expect(find.byTooltip('Fechar'), findsOneWidget);

        // Largura útil para ambos os seletores de coluna.
        final firstDropdownRect = tester.getRect(
          find.byType(DropdownButton<String>).first,
        );
        final secondDropdownRect = tester.getRect(
          find.byType(DropdownButton<String>).last,
        );
        expect(firstDropdownRect.width, greaterThanOrEqualTo(180));
        expect(secondDropdownRect.width, greaterThanOrEqualTo(180));

        // Botões do rodapé visíveis e sem corte dentro da viewport.
        final aplicarFinder = find.widgetWithText(TFButton, 'Aplicar');
        final restaurarFinder = find.widgetWithText(
          TFButton,
          'Restaurar Padrão',
        );
        expect(aplicarFinder, findsOneWidget);
        expect(restaurarFinder, findsOneWidget);

        final aplicarRect = tester.getRect(aplicarFinder);
        final restaurarRect = tester.getRect(restaurarFinder);

        expect(aplicarRect.left, greaterThanOrEqualTo(0));
        expect(aplicarRect.right, lessThanOrEqualTo(width));
        expect(aplicarRect.top, greaterThanOrEqualTo(0));
        expect(aplicarRect.bottom, lessThanOrEqualTo(height));

        expect(restaurarRect.left, greaterThanOrEqualTo(0));
        expect(restaurarRect.right, lessThanOrEqualTo(width));
        expect(restaurarRect.top, greaterThanOrEqualTo(0));
        expect(restaurarRect.bottom, lessThanOrEqualTo(height));

        // Dispara Aplicar e valida retorno e persistência simulada.
        await tester.tap(aplicarFinder);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(dialogResult, isTrue);
        expect(find.text('Ordenação em Múltiplos Níveis'), findsNothing);
        expect(service.rules, equals(initialTwoRules));
        expect(await readPersistedRules(), equals(initialTwoRules));
      },
    );
  }

  testWidgets(
    'Tema Claro em 320x640 (200%) permite alternar direção, restaurar padrão e aplicar',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final service = TaskSortService.instance;
      await service.saveRules(initialTwoRules);

      bool? dialogResult;
      await pumpDialogHost(
        tester,
        size: const Size(320, 640),
        textScale: 2.0,
        isMobile: true,
        onDialogResult: (value) => dialogResult = value,
      );

      await tester.tap(find.text('Ordenação'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Alterna a direção do segundo critério (EXECUTOR: Decrescente -> Crescente).
      final decrescenteFinder = find.text('Decrescente');
      await tester.ensureVisible(decrescenteFinder);
      await tester.pumpAndSettle();
      await tester.tap(decrescenteFinder);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Decrescente'), findsNothing);
      expect(find.text('Crescente'), findsNWidgets(2));

      // Restaura padrão (LOCAL crescente) e aplica.
      await tester.tap(find.widgetWithText(TFButton, 'Restaurar Padrão'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(DropdownButton<String>), findsOneWidget);
      expect(find.text('LOCAL'), findsOneWidget);

      await tester.tap(find.widgetWithText(TFButton, 'Aplicar'));
      await tester.pumpAndSettle();

      const defaultRules = [TaskSortRule(column: 'LOCAL', ascending: true)];
      expect(tester.takeException(), isNull);
      expect(dialogResult, isTrue);
      expect(service.rules, equals(defaultRules));
      expect(await readPersistedRules(), equals(defaultRules));
    },
  );

  testWidgets(
    'Tema Claro em desktop (1280x800, 100%) preserva o diálogo padrão TFModalDialog',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final service = TaskSortService.instance;
      await service.saveRules(initialTwoRules);

      bool? dialogResult;
      await pumpDialogHost(
        tester,
        size: const Size(1280, 800),
        textScale: 1.0,
        isMobile: false,
        onDialogResult: (value) => dialogResult = value,
      );

      await tester.tap(find.text('Ordenação'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(TFModalDialog), findsOneWidget);
      expect(find.byType(DropdownButton<String>), findsNWidgets(2));

      await tester.tap(find.widgetWithText(TFButton, 'Aplicar'));
      await tester.pumpAndSettle();

      expect(dialogResult, isTrue);
      expect(service.rules, equals(initialTwoRules));
    },
  );
}
