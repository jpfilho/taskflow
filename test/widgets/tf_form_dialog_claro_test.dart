import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/segmento.dart';
import 'package:task2026/models/status.dart';
import 'package:task2026/widgets/segmento_form_dialog.dart';
import 'package:task2026/widgets/status_form_dialog.dart';

import '../helpers/real_font_loader.dart';

void main() {
  setUpAll(loadRealTestFonts);
  Future<void> pumpDialogHost(
    WidgetTester tester, {
    required Size size,
    required double textScale,
    required ThemeData theme,
    required WidgetBuilder dialogBuilder,
    required ValueChanged<Object?> onResult,
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () async {
                  final result = await showDialog<Object?>(
                    context: context,
                    builder: dialogBuilder,
                  );
                  onResult(result);
                },
                child: const Text('Abrir formulário'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  void expectActionFullyVisibleAndComplete(
    WidgetTester tester, {
    required String label,
    required Size viewportSize,
  }) {
    final finder = find.text(label);
    expect(finder, findsOneWidget);
    expect(finder.hitTestable(), findsOneWidget);

    final paragraph = tester.renderObject<RenderParagraph>(finder);
    expect(
      paragraph.didExceedMaxLines,
      isFalse,
      reason: 'Rótulo "$label" não deve sofrer truncamento.',
    );

    final rect = tester.getRect(finder);
    final visibleBottom = viewportSize.height - tester.view.viewInsets.bottom;
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(viewportSize.width + 0.5));
    expect(rect.bottom, lessThanOrEqualTo(visibleBottom + 0.5));
  }

  group('TFFormDialog — rodapé adaptativo no tema Claro', () {
    final scenarios = [
      (
        name: '320x640 a 200%',
        size: const Size(320, 640),
        scale: 2.0,
        keyboard: 260.0,
        expectStacked: true,
      ),
      (
        name: '360x800 a 160%',
        size: const Size(360, 800),
        scale: 1.6,
        keyboard: 280.0,
        expectStacked: null,
      ),
      (
        name: '1440x900 a 100%',
        size: const Size(1440, 900),
        scale: 1.0,
        keyboard: 0.0,
        expectStacked: false,
      ),
    ];

    final actions = [
      (id: 'segmento-criacao', title: 'Segmento', saveLabel: 'Criar Segmento'),
      (id: 'status-criacao', title: 'Status', saveLabel: 'Criar Status'),
      (
        id: 'tipo-criacao',
        title: 'Tipo',
        saveLabel: 'Criar Tipo de Atividade',
      ),
      (id: 'edicao', title: 'Editar', saveLabel: 'Salvar Alterações'),
    ];

    for (final scenario in scenarios) {
      for (final action in actions) {
        testWidgets(
          '${action.id} em ${scenario.name}: rótulos completos, toque em salvar e retorno de Cancelar',
          (tester) async {
            final overflowErrors = <String>[];
            final originalOnError = FlutterError.onError;
            FlutterError.onError = (details) {
              final message = details.exceptionAsString();
              if (message.contains('RenderFlex overflowed')) {
                overflowErrors.add(message);
              } else {
                originalOnError?.call(details);
              }
            };

            try {
              Object? dialogResult = 'sentinel';
              var saveCalls = 0;
              var cancelCalls = 0;

              await pumpDialogHost(
                tester,
                size: scenario.size,
                textScale: scenario.scale,
                theme: TaskFlowTheme.light(),
                onResult: (value) => dialogResult = value,
                dialogBuilder: (dialogContext) => TFFormDialog(
                  title: action.title,
                  saveLabel: action.saveLabel,
                  onCancel: () {
                    cancelCalls++;
                    Navigator.of(dialogContext).pop();
                  },
                  onSave: () {
                    saveCalls++;
                    Navigator.of(dialogContext).pop('salvo:${action.id}');
                  },
                  child: const SizedBox(
                    height: 120,
                    child: Text('Conteúdo do formulário'),
                  ),
                ),
              );

              // 1. Abrir e verificar sem teclado
              await tester.tap(find.text('Abrir formulário'));
              await tester.pumpAndSettle();

              expect(overflowErrors, isEmpty);
              expectActionFullyVisibleAndComplete(
                tester,
                label: 'Cancelar',
                viewportSize: scenario.size,
              );
              expectActionFullyVisibleAndComplete(
                tester,
                label: action.saveLabel,
                viewportSize: scenario.size,
              );

              final buttons = tester.widgetList<TFButton>(find.byType(TFButton)).toList();
              expect(buttons, hasLength(2));
              expect(buttons[0].variant, TFButtonVariant.secondary);
              expect(buttons[1].variant, TFButtonVariant.primary);

              final cancelRect = tester.getRect(find.text('Cancelar'));
              final saveRect = tester.getRect(find.text(action.saveLabel));
              final stacked = buttons.first.fullWidth;
              final expectedStacked = scenario.expectStacked;
              if (expectedStacked != null) expect(stacked, expectedStacked);
              if (stacked) {
                expect(buttons.every((b) => b.fullWidth && b.allowMultiline), isTrue);
                expect(cancelRect.bottom, lessThan(saveRect.top));
                final cancelButtonContainer = find.ancestor(
                  of: find.text('Cancelar'),
                  matching: find.byType(AnimatedContainer),
                );
                final saveButtonContainer = find.ancestor(
                  of: find.text(action.saveLabel),
                  matching: find.byType(AnimatedContainer),
                );
                expect(
                  tester.getSize(cancelButtonContainer.first).height,
                  greaterThanOrEqualTo(44.0),
                );
                expect(
                  tester.getSize(saveButtonContainer.first).height,
                  greaterThanOrEqualTo(44.0),
                );
              } else {
                expect(buttons.every((b) => !b.fullWidth && !b.allowMultiline), isTrue);
                expect(cancelRect.right, lessThan(saveRect.left));
                expect(
                  (cancelRect.center.dy - saveRect.center.dy).abs(),
                  lessThan(1.0),
                );
              }

              // 2. Verificar acesso com teclado simulado
              if (scenario.keyboard > 0) {
                tester.view.viewInsets = FakeViewPadding(
                  bottom: scenario.keyboard,
                );
                await tester.pumpAndSettle();

                expect(overflowErrors, isEmpty);
                expectActionFullyVisibleAndComplete(
                  tester,
                  label: 'Cancelar',
                  viewportSize: scenario.size,
                );
                expectActionFullyVisibleAndComplete(
                  tester,
                  label: action.saveLabel,
                  viewportSize: scenario.size,
                );

                tester.view.viewInsets = FakeViewPadding.zero;
                await tester.pumpAndSettle();
              }

              // 3. Toque na ação primária
              await tester.tap(find.text(action.saveLabel).hitTestable());
              await tester.pumpAndSettle();
              expect(saveCalls, 1);
              expect(dialogResult, 'salvo:${action.id}');
              expect(find.byType(TFFormDialog), findsNothing);

              // 4. Reabrir e validar retorno de Cancelar
              dialogResult = 'sentinel';
              await tester.tap(find.text('Abrir formulário'));
              await tester.pumpAndSettle();

              await tester.tap(find.text('Cancelar').hitTestable());
              await tester.pumpAndSettle();
              expect(cancelCalls, 1);
              expect(dialogResult, isNull);
              expect(find.byType(TFFormDialog), findsNothing);
            } finally {
              FlutterError.onError = originalOnError;
            }
          },
        );
      }
    }

    testWidgets(
      'mantém rolagem do formulário, foco e ativação por Enter/Espaço em 320x640 a 200%',
      (tester) async {
        var saveCalls = 0;
        var cancelCalls = 0;
        final lastFieldController = TextEditingController();
        addTearDown(lastFieldController.dispose);

        await pumpDialogHost(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          theme: TaskFlowTheme.light(),
          onResult: (_) {},
          dialogBuilder: (dialogContext) => TFFormDialog(
            title: 'Tipo',
            saveLabel: 'Criar Tipo de Atividade',
            onCancel: () {
              cancelCalls++;
              Navigator.of(dialogContext).pop();
            },
            onSave: () {
              saveCalls++;
              Navigator.of(dialogContext).pop('ok');
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 360),
                TextFormField(
                  key: const Key('campo-final'),
                  controller: lastFieldController,
                  decoration: const InputDecoration(labelText: 'Campo final'),
                ),
              ],
            ),
          ),
        );

        await tester.tap(find.text('Abrir formulário'));
        await tester.pumpAndSettle();

        // Rolagem até o último campo do formulário
        final fieldFinder = find.byKey(const Key('campo-final'));
        await Scrollable.ensureVisible(tester.element(fieldFinder));
        await tester.pumpAndSettle();
        await tester.enterText(fieldFinder, 'Valor final');
        await tester.pumpAndSettle();
        expect(lastFieldController.text, 'Valor final');

        // Ordem de foco: Cancelar -> Criar Tipo de Atividade e ativação via Enter
        final cancelFocusNode = Focus.of(
          tester.element(find.text('Cancelar')),
        );
        final saveFocusNode = Focus.of(
          tester.element(find.text('Criar Tipo de Atividade')),
        );
        cancelFocusNode.requestFocus();
        await tester.pump();
        expect(cancelFocusNode.hasFocus, isTrue);

        expect(FocusManager.instance.primaryFocus!.nextFocus(), isTrue);
        await tester.pump();
        expect(saveFocusNode.hasFocus, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(saveCalls, 1);
        expect(cancelCalls, 0);

        // Reabrir e ativar Cancelar via Espaço
        await tester.tap(find.text('Abrir formulário'));
        await tester.pumpAndSettle();

        final reopenedCancelFocusNode = Focus.of(
          tester.element(find.text('Cancelar')),
        );
        reopenedCancelFocusNode.requestFocus();
        await tester.pump();
        expect(reopenedCancelFocusNode.hasFocus, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(cancelCalls, 1);
      },
    );

    testWidgets(
      'preserva isSaving e bloqueia duplo clique no rodapé adaptado em 320x640 a 200%',
      (tester) async {
        var saveCalls = 0;
        var cancelCalls = 0;

        await pumpDialogHost(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          theme: TaskFlowTheme.light(),
          onResult: (_) {},
          dialogBuilder: (_) => TFFormDialog(
            title: 'Tipo',
            saveLabel: 'Criar Tipo de Atividade',
            isSaving: true,
            onCancel: () => cancelCalls++,
            onSave: () => saveCalls++,
            child: const SizedBox(height: 80),
          ),
        );

        await tester.tap(find.text('Abrir formulário'));
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expectActionFullyVisibleAndComplete(
          tester,
          label: 'Cancelar',
          viewportSize: const Size(320, 640),
        );
        expectActionFullyVisibleAndComplete(
          tester,
          label: 'Criar Tipo de Atividade',
          viewportSize: const Size(320, 640),
        );

        await tester.tap(find.text('Criar Tipo de Atividade'));
        await tester.tap(find.text('Cancelar'));
        await tester.pump();

        expect(saveCalls, 0);
        expect(cancelCalls, 0);
      },
    );

    testWidgets(
      'SegmentoFormDialog e StatusFormDialog em criação e edição no Claro',
      (tester) async {
        Object? result = 'sentinel';
        final lightTheme = TaskFlowTheme.light();
        final formTheme = lightTheme.copyWith(
          textTheme: lightTheme.textTheme.apply(fontFamily: 'Roboto'),
        );


        // Criação de Segmento em 320x640 a 200%
        await pumpDialogHost(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          theme: formTheme,
          onResult: (value) => result = value,
          dialogBuilder: (_) => const SegmentoFormDialog(),
        );

        await tester.tap(find.text('Abrir formulário'));
        await tester.pumpAndSettle();
        expectActionFullyVisibleAndComplete(
          tester,
          label: 'Criar Segmento',
          viewportSize: const Size(320, 640),
        );
        expectActionFullyVisibleAndComplete(
          tester,
          label: 'Cancelar',
          viewportSize: const Size(320, 640),
        );

        final segField = find.byType(TextFormField).first;
        await Scrollable.ensureVisible(tester.element(segField));
        await tester.pumpAndSettle();
        await tester.enterText(segField, 'Proteção');
        await tester.pumpAndSettle();

        await tester.tap(find.text('Criar Segmento').hitTestable());
        await tester.pumpAndSettle();
        expect(result, isA<Segmento>());
        expect((result! as Segmento).segmento, 'Proteção');

        // Edição de Status em 360x800 a 160% com retorno de Cancelar e Salvar Alterações
        result = 'sentinel';
        final existingStatus = Status(
          id: 'status-1',
          codigo: 'PROG',
          status: 'Programado',
          cor: '#2196F3',
        );
        await pumpDialogHost(
          tester,
          size: const Size(360, 800),
          textScale: 1.6,
          theme: formTheme,
          onResult: (value) => result = value,
          dialogBuilder: (_) => StatusFormDialog(status: existingStatus),
        );

        await tester.tap(find.text('Abrir formulário'));
        await tester.pumpAndSettle();
        expectActionFullyVisibleAndComplete(
          tester,
          label: 'Salvar Alterações',
          viewportSize: const Size(360, 800),
        );

        await tester.tap(find.text('Cancelar').hitTestable());
        await tester.pumpAndSettle();
        expect(result, isNull);

        result = 'sentinel';
        await tester.tap(find.text('Abrir formulário'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Salvar Alterações').hitTestable());
        await tester.pumpAndSettle();
        expect(result, isA<Status>());
        expect((result! as Status).id, 'status-1');
      },
    );

    for (final themeEntry in [
      (name: 'Escuro', theme: TaskFlowTheme.dark()),
      (name: 'AXIA', theme: TaskFlowTheme.axia()),
    ]) {
      testWidgets(
        'mantém layout existente de rodapé no tema ${themeEntry.name}',
        (tester) async {
          final originalOnError = FlutterError.onError;
          FlutterError.onError = (details) {
            if (!details.exceptionAsString().contains('RenderFlex overflowed')) {
              originalOnError?.call(details);
            }
          };

          try {
            await pumpDialogHost(
              tester,
              size: const Size(320, 640),
              textScale: 2.0,
              theme: themeEntry.theme,
              onResult: (_) {},
              dialogBuilder: (dialogContext) => TFFormDialog(
                title: 'Tipo',
                saveLabel: 'Criar Tipo de Atividade',
                onCancel: () => Navigator.of(dialogContext).pop(),
                onSave: () => Navigator.of(dialogContext).pop('ok'),
                child: const SizedBox(height: 80),
              ),
            );

            await tester.tap(find.text('Abrir formulário'));
            await tester.pumpAndSettle();

            // Em Escuro e AXIA o rodapé continua usando os dois TFButton padrão em Row.
            final buttons = tester.widgetList<TFButton>(find.byType(TFButton)).toList();
            expect(buttons, hasLength(2));
            expect(buttons.every((b) => !b.fullWidth && !b.allowMultiline), isTrue);
          } finally {
            FlutterError.onError = originalOnError;
          }
        },
      );
    }
  });
}
