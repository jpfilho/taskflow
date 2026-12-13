import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/equipe.dart';
import 'package:task2026/models/equipe_executor.dart';
import 'package:task2026/widgets/equipe_form_dialog.dart';

Future<void> _pumpEquipeDialogHost(
  WidgetTester tester, {
  required Size viewportSize,
  double textScale = 1.0,
  double keyboardHeight = 0.0,
  Equipe? equipe,
  required ValueChanged<Equipe?> onResult,
}) async {
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: TaskFlowTheme.light(),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(textScale),
            viewInsets: EdgeInsets.only(bottom: keyboardHeight),
          ),
          child: child!,
        );
      },
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () async {
                final result = await showDialog<Equipe>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => EquipeFormDialog(equipe: equipe),
                );
                onResult(result);
              },
              child: const Text('Abrir Equipe'),
            ),
          ),
        ),
      ),
    ),
  );

  await tester.tap(find.text('Abrir Equipe'));
  await tester.pumpAndSettle();
}

FocusNode _focusNodeForTFButton(WidgetTester tester, Finder buttonFinder) {
  final gestureFinder = find.descendant(
    of: buttonFinder,
    matching: find.byType(GestureDetector),
  );
  expect(gestureFinder, findsWidgets);
  return Focus.of(tester.element(gestureFinder.first));
}

void _expectCompleteButtonLabel(
  WidgetTester tester,
  Finder buttonFinder,
  String expectedLabel, {
  required bool expectMultiline,
}) {
  final button = tester.widget<TFButton>(buttonFinder);
  expect(button.label, expectedLabel);
  if (expectMultiline) {
    expect(button.fullWidth, isTrue);
    expect(button.allowMultiline, isTrue);
  }
  final textFinder = find.descendant(
    of: buttonFinder,
    matching: find.text(expectedLabel),
  );
  expect(textFinder, findsOneWidget);
  final textWidget = tester.widget<Text>(textFinder);
  if (expectMultiline) {
    expect(textWidget.overflow, isNull);
    expect(textWidget.softWrap, isTrue);
  }
}

void main() {
  group('EquipeFormDialog — UI-EQUIPE-002.02 (Tema Claro)', () {
    testWidgets(
      'Usa TFFormDialog e renderiza Cadastro e Edição sem overflow no Tema Claro',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: const Scaffold(
              body: EquipeFormDialog(key: ValueKey('equipe-cadastro')),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(TFFormDialog), findsOneWidget);
        expect(find.text('Nova Equipe'), findsOneWidget);
        expect(find.text('Nome da Equipe'), findsOneWidget);
        expect(find.text('Regional'), findsOneWidget);
        expect(find.text('Divisão'), findsOneWidget);
        expect(find.text('Segmento'), findsOneWidget);
        expect(find.text('Adicionar Executor'), findsOneWidget);
        expect(find.text('Cancelar'), findsOneWidget);
        expect(find.text('Criar Equipe'), findsOneWidget);

        final equipe = Equipe(
          id: 'eq-1',
          nome: 'Equipe Teste',
          tipo: 'FIXA',
          ativo: true,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: EquipeFormDialog(
                key: const ValueKey('equipe-edicao'),
                equipe: equipe,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(TFFormDialog), findsOneWidget);
        expect(find.text('Editar Equipe'), findsOneWidget);
        expect(find.text('Equipe Teste'), findsOneWidget);
        expect(find.text('Salvar Alterações'), findsOneWidget);
      },
    );

    testWidgets(
      '320x640/200% com teclado: rodapé responsivo empilhado, rótulos completos, foco e ativação em Cancelar e Salvar',
      (tester) async {
        const viewport = Size(320, 640);
        const keyboardHeight = 240.0;
        Equipe? cancelResult = Equipe(
          id: 'sentinel',
          nome: 'Sentinel',
          tipo: 'FIXA',
        );

        await _pumpEquipeDialogHost(
          tester,
          viewportSize: viewport,
          textScale: 2.0,
          keyboardHeight: keyboardHeight,
          onResult: (value) => cancelResult = value,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(TFFormDialog), findsOneWidget);
        expect(
          find.text('Atualize os dados e a composição da equipe.'),
          findsOneWidget,
        );

        final cancelFinder = find.widgetWithText(TFButton, 'Cancelar');
        final createFinder = find.widgetWithText(TFButton, 'Criar Equipe');
        expect(cancelFinder, findsOneWidget);
        expect(createFinder, findsOneWidget);

        _expectCompleteButtonLabel(
          tester,
          cancelFinder,
          'Cancelar',
          expectMultiline: true,
        );
        _expectCompleteButtonLabel(
          tester,
          createFinder,
          'Criar Equipe',
          expectMultiline: true,
        );

        final cancelRect = tester.getRect(cancelFinder);
        final createRect = tester.getRect(createFinder);
        final visibleBottom = viewport.height - keyboardHeight;

        expect(cancelRect.bottom, lessThanOrEqualTo(createRect.top));
        expect(cancelRect.top, greaterThanOrEqualTo(0.0));
        expect(createRect.bottom, lessThanOrEqualTo(visibleBottom));
        expect(cancelRect.left, greaterThanOrEqualTo(0.0));
        expect(cancelRect.right, lessThanOrEqualTo(viewport.width));
        expect(createRect.left, greaterThanOrEqualTo(0.0));
        expect(createRect.right, lessThanOrEqualTo(viewport.width));
        expect(cancelRect.height, greaterThanOrEqualTo(44.0));
        expect(createRect.height, greaterThanOrEqualTo(44.0));

        // Foco e ativação por teclado em Cancelar
        final cancelFocus = _focusNodeForTFButton(tester, cancelFinder);
        final createFocus = _focusNodeForTFButton(tester, createFinder);
        expect(cancelFocus.canRequestFocus, isTrue);
        expect(createFocus.canRequestFocus, isTrue);

        createFocus.requestFocus();
        await tester.pump();
        expect(createFocus.hasFocus, isTrue);

        cancelFocus.requestFocus();
        await tester.pump();
        expect(cancelFocus.hasFocus, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(TFFormDialog), findsNothing);
        expect(cancelResult, isNull);

        // Modo Edição em 320x640/200% com teclado: toque em Salvar Alterações preserva dados e composição
        final equipeEdicao = Equipe(
          id: 'eq-edit-1',
          nome: 'Equipe Linha 230kV',
          descricao: 'Operação de campo',
          tipo: 'FLEXIVEL',
          ativo: true,
          executores: [
            EquipeExecutor(
              executorId: 'exec-1',
              executorNome: 'Ana Paula Souza',
              papel: 'ENCARREGADO',
            ),
          ],
        );
        Equipe? savedResult;

        await _pumpEquipeDialogHost(
          tester,
          viewportSize: viewport,
          textScale: 2.0,
          keyboardHeight: keyboardHeight,
          equipe: equipeEdicao,
          onResult: (value) => savedResult = value,
        );

        expect(tester.takeException(), isNull);
        final saveFinder = find.widgetWithText(TFButton, 'Salvar Alterações');
        expect(saveFinder, findsOneWidget);
        _expectCompleteButtonLabel(
          tester,
          saveFinder,
          'Salvar Alterações',
          expectMultiline: true,
        );

        final saveRect = tester.getRect(saveFinder);
        expect(saveRect.bottom, lessThanOrEqualTo(visibleBottom));
        expect(saveRect.height, greaterThanOrEqualTo(44.0));

        await tester.tap(saveFinder);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(savedResult, isNotNull);
        expect(savedResult!.id, 'eq-edit-1');
        expect(savedResult!.nome, 'Equipe Linha 230kV');
        expect(savedResult!.descricao, 'Operação de campo');
        expect(savedResult!.tipo, 'FLEXIVEL');
        expect(savedResult!.ativo, isTrue);
        expect(savedResult!.executores.length, 1);
        expect(savedResult!.executores.first.executorId, 'exec-1');
        expect(savedResult!.executores.first.papel, 'ENCARREGADO');
      },
    );

    testWidgets(
      '390x844/160%: rótulos completos, foco e toque em Cancelar e Salvar sem overflow',
      (tester) async {
        const viewport = Size(390, 844);
        final equipeEdicao = Equipe(
          id: 'eq-390',
          nome: 'Equipe Manutenção',
          tipo: 'FIXA',
          ativo: true,
          executores: [
            EquipeExecutor(
              executorId: 'exec-1',
              executorNome: 'Ana Paula Souza',
              papel: 'FISCAL',
            ),
          ],
        );
        Equipe? savedResult;

        await _pumpEquipeDialogHost(
          tester,
          viewportSize: viewport,
          textScale: 1.6,
          equipe: equipeEdicao,
          onResult: (value) => savedResult = value,
        );

        expect(tester.takeException(), isNull);

        final composicaoFinder = find.text('Composição da Equipe (1)');
        expect(composicaoFinder, findsOneWidget);
        expect(tester.widget<Text>(composicaoFinder).overflow, isNull);

        final cancelFinder = find.widgetWithText(TFButton, 'Cancelar');
        final saveFinder = find.widgetWithText(TFButton, 'Salvar Alterações');
        expect(cancelFinder, findsOneWidget);
        expect(saveFinder, findsOneWidget);

        _expectCompleteButtonLabel(
          tester,
          cancelFinder,
          'Cancelar',
          expectMultiline: true,
        );
        _expectCompleteButtonLabel(
          tester,
          saveFinder,
          'Salvar Alterações',
          expectMultiline: true,
        );

        final cancelRect = tester.getRect(cancelFinder);
        final saveRect = tester.getRect(saveFinder);
        expect(cancelRect.left, greaterThanOrEqualTo(0.0));
        expect(cancelRect.right, lessThanOrEqualTo(viewport.width));
        expect(saveRect.left, greaterThanOrEqualTo(0.0));
        expect(saveRect.right, lessThanOrEqualTo(viewport.width));
        expect(saveRect.bottom, lessThanOrEqualTo(viewport.height));
        expect(cancelRect.height, greaterThanOrEqualTo(44.0));
        expect(saveRect.height, greaterThanOrEqualTo(44.0));

        final cancelFocus = _focusNodeForTFButton(tester, cancelFinder);
        final saveFocus = _focusNodeForTFButton(tester, saveFinder);
        cancelFocus.requestFocus();
        await tester.pump();
        expect(cancelFocus.hasFocus, isTrue);

        saveFocus.requestFocus();
        await tester.pump();
        expect(saveFocus.hasFocus, isTrue);

        await tester.tap(saveFinder);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(savedResult, isNotNull);
        expect(savedResult!.id, 'eq-390');
        expect(savedResult!.executores.first.papel, 'FISCAL');
      },
    );

    testWidgets(
      'Desktop 1440x900/100%: rodapé em linha única, rótulos completos, foco e toque em Cancelar e Salvar',
      (tester) async {
        const viewport = Size(1440, 900);
        Equipe? cancelResult = Equipe(
          id: 'sentinel',
          nome: 'Sentinel',
          tipo: 'FIXA',
        );

        await _pumpEquipeDialogHost(
          tester,
          viewportSize: viewport,
          textScale: 1.0,
          onResult: (value) => cancelResult = value,
        );

        expect(tester.takeException(), isNull);

        final cancelFinder = find.widgetWithText(TFButton, 'Cancelar');
        final createFinder = find.widgetWithText(TFButton, 'Criar Equipe');
        expect(cancelFinder, findsOneWidget);
        expect(createFinder, findsOneWidget);

        _expectCompleteButtonLabel(
          tester,
          cancelFinder,
          'Cancelar',
          expectMultiline: false,
        );
        _expectCompleteButtonLabel(
          tester,
          createFinder,
          'Criar Equipe',
          expectMultiline: false,
        );

        final cancelRect = tester.getRect(cancelFinder);
        final createRect = tester.getRect(createFinder);
        expect((cancelRect.center.dy - createRect.center.dy).abs(), lessThan(2.0));
        expect(cancelRect.right, lessThanOrEqualTo(createRect.left));
        expect(cancelRect.height, greaterThanOrEqualTo(44.0));
        expect(createRect.height, greaterThanOrEqualTo(44.0));

        final cancelFocus = _focusNodeForTFButton(tester, cancelFinder);
        final createFocus = _focusNodeForTFButton(tester, createFinder);
        createFocus.requestFocus();
        await tester.pump();
        expect(createFocus.hasFocus, isTrue);

        cancelFocus.requestFocus();
        await tester.pump();
        expect(cancelFocus.hasFocus, isTrue);

        await tester.tap(cancelFinder);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(cancelResult, isNull);
      },
    );

    testWidgets(
      'Preserva validação obrigatória, edição de composição (papel e remoção), tipo e ativo em 390x844/160%',
      (tester) async {
        final equipeInicial = Equipe(
          id: 'eq-comp-1',
          nome: 'Equipe Original',
          descricao: 'Descrição inicial',
          tipo: 'FIXA',
          ativo: true,
          executores: [
            EquipeExecutor(
              executorId: 'exec-1',
              executorNome: 'Ana Paula Souza',
              papel: 'EXECUTOR',
            ),
            EquipeExecutor(
              executorId: 'exec-2',
              executorNome: 'Bruno Henrique Lima',
              papel: 'TST',
            ),
          ],
        );
        Equipe? savedResult;

        await _pumpEquipeDialogHost(
          tester,
          viewportSize: const Size(390, 844),
          textScale: 1.6,
          equipe: equipeInicial,
          onResult: (value) => savedResult = value,
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Composição da Equipe (2)'), findsOneWidget);

        // Validação de campo obrigatório impede fechamento sem nome
        final textFields = find.byType(TextFormField);
        await tester.ensureVisible(textFields.at(0));
        await tester.enterText(textFields.at(0), '   ');
        await tester.tap(find.widgetWithText(TFButton, 'Salvar Alterações'));
        await tester.pumpAndSettle();

        expect(find.text('Campo obrigatório'), findsOneWidget);
        expect(find.text('Editar Equipe'), findsOneWidget);
        expect(savedResult, isNull);

        // Preencher nome e descrição válidos
        await tester.enterText(textFields.at(0), 'Equipe Linha Viva');
        await tester.ensureVisible(textFields.at(1));
        await tester.enterText(textFields.at(1), 'Manutenção em 230kV');

        // Alterar Tipo para Flexível
        final tipoDropdown = find.text('Fixa');
        await tester.ensureVisible(tipoDropdown);
        await tester.tap(tipoDropdown);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Flexível').last);
        await tester.pumpAndSettle();

        // Remover segundo executor
        final removeButtons = find.byTooltip('Remover da equipe');
        expect(removeButtons, findsNWidgets(2));
        await tester.ensureVisible(removeButtons.last);
        await tester.tap(removeButtons.last);
        await tester.pumpAndSettle();

        expect(find.text('Composição da Equipe (1)'), findsOneWidget);

        // Alterar papel do executor restante para Encarregado
        final papelDropdown = find.text('Executor');
        await tester.ensureVisible(papelDropdown);
        await tester.tap(papelDropdown);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Encarregado').last);
        await tester.pumpAndSettle();

        // Desativar equipe no TFSwitch
        final ativoSwitch = find.text('Ativo');
        await tester.ensureVisible(ativoSwitch);
        await tester.tap(ativoSwitch);
        await tester.pumpAndSettle();

        await tester.tap(find.widgetWithText(TFButton, 'Salvar Alterações'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(savedResult, isNotNull);
        expect(savedResult!.id, 'eq-comp-1');
        expect(savedResult!.nome, 'Equipe Linha Viva');
        expect(savedResult!.descricao, 'Manutenção em 230kV');
        expect(savedResult!.tipo, 'FLEXIVEL');
        expect(savedResult!.ativo, isFalse);
        expect(savedResult!.executores.length, 1);
        expect(savedResult!.executores.first.executorId, 'exec-1');
        expect(savedResult!.executores.first.papel, 'ENCARREGADO');
      },
    );

    testWidgets(
      'Seletor Adicionar Executor em 320x640/200% responde sem overflow no Tema Claro',
      (tester) async {
        await _pumpEquipeDialogHost(
          tester,
          viewportSize: const Size(320, 640),
          textScale: 2.0,
          onResult: (_) {},
        );

        expect(tester.takeException(), isNull);

        final addExecButton = find.widgetWithText(TFButton, 'Adicionar Executor');
        await tester.ensureVisible(addExecButton);
        await tester.pumpAndSettle();
        _expectCompleteButtonLabel(
          tester,
          addExecButton,
          'Adicionar Executor',
          expectMultiline: true,
        );

        await tester.tap(addExecButton);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        final modalTitleFinder = find.text('Adicionar Executores');
        if (modalTitleFinder.evaluate().isNotEmpty) {
          final addDialogFinder = find.ancestor(
            of: modalTitleFinder,
            matching: find.byType(Dialog),
          );
          expect(addDialogFinder, findsOneWidget);
          final modalCancelFinder = find.descendant(
            of: addDialogFinder,
            matching: find.widgetWithText(TFButton, 'Cancelar'),
          );
          expect(modalCancelFinder, findsOneWidget);
          _expectCompleteButtonLabel(
            tester,
            modalCancelFinder,
            'Cancelar',
            expectMultiline: true,
          );
          await tester.tap(modalCancelFinder);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        } else {
          expect(
            find.text('Nenhum executor disponível no escopo selecionado'),
            findsOneWidget,
          );
        }
      },
    );
  });
}
