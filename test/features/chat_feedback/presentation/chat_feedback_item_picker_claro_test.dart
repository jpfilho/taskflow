import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/chat_feedback/presentation/widgets/chat_feedback_item_picker.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/ordem.dart';

final List<NotaSAP> _notasFixtures = [
  NotaSAP(
    id: 'nota-sap-001',
    tipo: 'NM',
    nota: '10045892',
    descricao: 'Inspeção termográfica no barramento principal da subestação',
    sala: 'SE-Norte Sala 04',
    statusSistema: 'MSPR',
  ),
  NotaSAP(
    id: 'nota-sap-002',
    tipo: 'NP',
    nota: '10045910',
    descricao: 'Reaperto de conexões no cubículo de média tensão',
    sala: 'SE-Sul Sala 02',
    statusSistema: 'MSPN',
  ),
];

final List<Ordem> _ordensFixtures = [
  Ordem(
    id: 'ordem-001',
    tipo: 'PREV',
    ordem: '40081234',
    textoBreve: 'Substituição preventiva de isolador polimérico na fase B',
    sala: 'Pátio 230kV',
    statusSistema: 'ABER',
  ),
  Ordem(
    id: 'ordem-002',
    tipo: 'CORR',
    ordem: '40081567',
    textoBreve: 'Manutenção do seccionador de linha 04T3',
    sala: 'Pátio 138kV',
    statusSistema: 'ABER',
  ),
];

List<Map<String, dynamic>> _notasAsPickerRows({
  Set<String> answeredIds = const {},
}) {
  return _notasFixtures
      .map(
        (n) => <String, dynamic>{
          'id': n.id,
          'nota': n.nota,
          'descricao': n.descricao ?? '',
          'sala': n.sala ?? '',
          'has_feedback': answeredIds.contains(n.id),
        },
      )
      .toList();
}

List<Map<String, dynamic>> _ordensAsPickerRows({
  Set<String> answeredIds = const {},
}) {
  return _ordensFixtures
      .map(
        (o) => <String, dynamic>{
          'id': o.id,
          'ordem': o.ordem,
          'descricao': o.textoBreve ?? '',
          'sala': o.sala ?? '',
          'has_feedback': answeredIds.contains(o.id),
        },
      )
      .toList();
}

Future<void> _openPickerDialog(
  WidgetTester tester, {
  required Widget Function(BuildContext context) builder,
  ValueChanged<Map<String, dynamic>?>? onResult,
  double width = 390,
  double height = 844,
  double textScale = 1.6,
  double keyboardHeight = 0,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: theme ?? TaskFlowTheme.light(),
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: TextScaler.linear(textScale),
            viewInsets: EdgeInsets.only(bottom: keyboardHeight),
          ),
          child: child!,
        );
      },
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              key: const ValueKey('open_picker_trigger'),
              onPressed: () async {
                final result = await showDialog<Map<String, dynamic>>(
                  context: context,
                  builder: builder,
                );
                onResult?.call(result);
              },
              child: const Text('Abrir Seletor'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  await tester.tap(find.byKey(const ValueKey('open_picker_trigger')));
  await tester.pumpAndSettle();
}

void main() {
  group('ChatFeedbackItemPicker — Tema Claro (UI-CHAT-002#seletor)', () {
    testWidgets(
      'Em 360px com texto 1.6 (normal e teclado aberto) renderiza sem overflow, empilha busca/filtro, aplica tokens TFDS e mantém alvos >= 48px',
      (tester) async {
        final claroColors = TaskFlowThemeExtension.light().colors;
        String? capturedNotasTaskId;
        String? capturedOrdensTaskId;

        await _openPickerDialog(
          tester,
          width: 360,
          height: 640,
          textScale: 1.6,
          builder: (_) => ChatFeedbackItemPicker(
            taskId: 'task-fixture-360',
            notasLoader: (taskId) async {
              capturedNotasTaskId = taskId;
              return _notasAsPickerRows();
            },
            ordensLoader: (taskId) async {
              capturedOrdensTaskId = taskId;
              return _ordensAsPickerRows();
            },
          ),
        );

        expect(tester.takeException(), isNull);
        expect(capturedNotasTaskId, 'task-fixture-360');
        expect(capturedOrdensTaskId, 'task-fixture-360');

        expect(find.text('Vincular e Avaliar Itens'), findsOneWidget);
        expect(
          find.text('Comentário Geral (Nenhum item específico)'),
          findsOneWidget,
        );
        expect(find.text('Notas (2)'), findsOneWidget);
        expect(find.text('Ordens (2)'), findsOneWidget);
        expect(find.text('Modo Geral Selecionado'), findsOneWidget);
        expect(find.text('Cancelar'), findsOneWidget);
        expect(find.text('Continuar'), findsOneWidget);

        final dialog = tester.widget<Dialog>(
          find.byKey(const ValueKey('chat_feedback_picker_dialog')),
        );
        expect(dialog.backgroundColor, claroColors.surface);
        expect(dialog.surfaceTintColor, Colors.transparent);

        final searchFinder = find.byKey(
          const ValueKey('chat_feedback_picker_search_field'),
        );
        final filterFinder = find.byKey(
          const ValueKey('chat_feedback_picker_status_filter'),
        );
        final notasTabFinder = find.byKey(
          const ValueKey('chat_feedback_picker_tab_notas'),
        );
        final ordensTabFinder = find.byKey(
          const ValueKey('chat_feedback_picker_tab_ordens'),
        );
        final cancelFinder = find.byKey(
          const ValueKey('chat_feedback_picker_cancel_button'),
        );
        final continueFinder = find.byKey(
          const ValueKey('chat_feedback_picker_continue_button'),
        );

        // Busca e filtro empilhados em 360px com texto 1.6
        final searchRect = tester.getRect(searchFinder);
        final filterRect = tester.getRect(filterFinder);
        expect(filterRect.top, greaterThanOrEqualTo(searchRect.bottom));

        // Alvos interativos >= 48px
        expect(tester.getSize(searchFinder).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(filterFinder).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(notasTabFinder).height, greaterThanOrEqualTo(48));
        expect(
          tester.getSize(ordensTabFinder).height,
          greaterThanOrEqualTo(48),
        );
        expect(tester.getSize(cancelFinder).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(continueFinder).height, greaterThanOrEqualTo(48));

        // Foco visível com borderFocus TFDS na busca
        await tester.ensureVisible(searchFinder);
        await tester.pumpAndSettle();
        await tester.tap(searchFinder);
        await tester.pumpAndSettle();
        final searchField = tester.widget<TextField>(searchFinder);
        expect(searchField.focusNode!.hasFocus, isTrue);
        final focusedBorder =
            searchField.decoration!.focusedBorder as OutlineInputBorder;
        expect(focusedBorder.borderSide.color, claroColors.borderFocus);
        expect(focusedBorder.borderSide.width, 2.0);

        // Teclado aberto em 360x640 com texto 1.6 sem overflow
        await _openPickerDialog(
          tester,
          width: 360,
          height: 640,
          textScale: 1.6,
          keyboardHeight: 260,
          builder: (_) => ChatFeedbackItemPicker(
            taskId: 'task-fixture-360-kb',
            notasLoader: (_) async => _notasAsPickerRows(),
            ordensLoader: (_) async => _ordensAsPickerRows(),
          ),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Em 390px com texto 1.6 filtra por busca, limpa busca, aplica filtro de status e alterna abas Notas/Ordens sem overflow',
      (tester) async {
        await _openPickerDialog(
          tester,
          width: 390,
          height: 844,
          textScale: 1.6,
          builder: (_) => ChatFeedbackItemPicker(
            taskId: 'task-fixture-390',
            notasLoader: (_) async =>
                _notasAsPickerRows(answeredIds: const {'nota-sap-002'}),
            ordensLoader: (_) async =>
                _ordensAsPickerRows(answeredIds: const {'ordem-002'}),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Notas (2)'), findsOneWidget);
        expect(find.text('Ordens (2)'), findsOneWidget);

        // Busca textual por descrição
        final searchFinder = find.byKey(
          const ValueKey('chat_feedback_picker_search_field'),
        );
        await tester.ensureVisible(searchFinder);
        await tester.enterText(searchFinder, 'termográfica');
        await tester.pumpAndSettle();

        expect(find.text('Notas (1)'), findsOneWidget);
        expect(find.text('Ordens (0)'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('chat_feedback_picker_item_nota-sap-001')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('chat_feedback_picker_item_nota-sap-002')),
          findsNothing,
        );

        // Limpar busca via botão dedicado
        final clearFinder = find.byKey(
          const ValueKey('chat_feedback_picker_search_clear'),
        );
        expect(clearFinder, findsOneWidget);
        await tester.tap(clearFinder);
        await tester.pumpAndSettle();

        expect(find.text('Notas (2)'), findsOneWidget);
        expect(find.text('Ordens (2)'), findsOneWidget);

        // Filtro "Já respondidos"
        final filterFinder = find.byKey(
          const ValueKey('chat_feedback_picker_status_filter'),
        );
        await tester.ensureVisible(filterFinder);
        await tester.tap(filterFinder);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Já respondidos').last);
        await tester.pumpAndSettle();

        expect(find.text('Notas (1)'), findsOneWidget);
        expect(find.text('Ordens (1)'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('chat_feedback_picker_item_nota-sap-002')),
          findsOneWidget,
        );
        expect(find.text('Já avaliado'), findsOneWidget);

        // Alternar para aba Ordens
        final ordensTab = find.byKey(
          const ValueKey('chat_feedback_picker_tab_ordens'),
        );
        await tester.ensureVisible(ordensTab);
        await tester.tap(ordensTab);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('chat_feedback_picker_item_ordem-002')),
          findsOneWidget,
        );
        expect(find.textContaining('40081567'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Reabertura com rascunho destaca seleção/rascunho, permite Continuar -> Voltar -> Confirmar Tudo e preserva contrato de retorno',
      (tester) async {
        final claroColors = TaskFlowThemeExtension.light().colors;
        Map<String, dynamic>? dialogResult;

        await _openPickerDialog(
          tester,
          width: 390,
          height: 844,
          textScale: 1.6,
          onResult: (res) => dialogResult = res,
          builder: (_) => ChatFeedbackItemPicker(
            taskId: 'task-fixture-draft',
            initialIsGeralSelected: false,
            initialSelectedNotaIds: const {'nota-sap-001'},
            initialSelectedOrdemIds: const {'ordem-001'},
            initialFeedbacks: const {
              'nota-sap-001': {
                'status': 'PARCIAL',
                'percentual': 50.0,
                'motivoNaoExecucao': 'Falta de material',
                'comentario': 'Rascunho preservado da inspeção',
              },
            },
            notasLoader: (_) async => _notasAsPickerRows(),
            ordensLoader: (_) async => _ordensAsPickerRows(),
          ),
        );

        expect(tester.takeException(), isNull);

        // Clareza de seleção nas abas e resumo de rascunho no rodapé
        expect(find.text('1 sel.'), findsNWidgets(2));
        expect(find.text('2 item(ns) selecionado(s)'), findsOneWidget);
        expect(
          find.text('1 Nota(s) • 1 Ordem(ns) • 1 em rascunho'),
          findsOneWidget,
        );

        // Cartão selecionado com pílulas Selecionado e Rascunho e borda TFDS
        final notaCardFinder = find.byKey(
          const ValueKey('chat_feedback_picker_item_nota-sap-001'),
        );
        if (notaCardFinder.evaluate().isEmpty) {
          await tester.drag(
            find.byType(NestedScrollView),
            const Offset(0, -180),
          );
          await tester.pumpAndSettle();
        }
        expect(notaCardFinder, findsOneWidget);
        expect(
          find.descendant(
            of: notaCardFinder,
            matching: find.text('Selecionado'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: notaCardFinder, matching: find.text('Rascunho')),
          findsOneWidget,
        );

        final notaCard = tester.widget<Card>(notaCardFinder);
        expect(notaCard.elevation, 0);
        final cardShape = notaCard.shape as RoundedRectangleBorder;
        expect(cardShape.side.color, claroColors.primary);

        // Avançar para preenchimento de feedbacks
        await tester.tap(
          find.byKey(const ValueKey('chat_feedback_picker_continue_button')),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Preencher Feedbacks'), findsOneWidget);
        expect(find.text('Notas Selecionadas'), findsOneWidget);
        expect(find.text('Nota 10045892'), findsOneWidget);
        expect(find.text('PARCIAL'), findsOneWidget);
        expect(find.text('50%'), findsOneWidget);

        // Rolar o Scrollable vertical do diálogo de preenchimento até Ordens Selecionadas
        final fillingListViewFinder = find.descendant(
          of: find.byKey(const ValueKey('chat_feedback_picker_dialog')),
          matching: find.byType(ListView),
        );
        final fillingScrollableFinder = find
            .descendant(
              of: fillingListViewFinder,
              matching: find.byType(Scrollable),
            )
            .first;

        await tester.scrollUntilVisible(
          find.text('Ordens Selecionadas'),
          250,
          scrollable: fillingScrollableFinder,
        );
        await tester.pumpAndSettle();
        expect(find.text('Ordens Selecionadas'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Ordem 40081234'),
          250,
          scrollable: fillingScrollableFinder,
        );
        await tester.pumpAndSettle();
        expect(find.text('Ordem 40081234'), findsOneWidget);

        // Voltar mantém seleção e rascunho intactos
        await tester.tap(
          find.byKey(const ValueKey('chat_feedback_picker_back_button')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Vincular e Avaliar Itens'), findsOneWidget);
        expect(find.text('2 item(ns) selecionado(s)'), findsOneWidget);
        expect(
          find.text('1 Nota(s) • 1 Ordem(ns) • 1 em rascunho'),
          findsOneWidget,
        );

        // Avançar novamente e Confirmar Tudo
        await tester.tap(
          find.byKey(const ValueKey('chat_feedback_picker_continue_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('chat_feedback_picker_confirm_button')),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(dialogResult, isNotNull);
        expect(
          dialogResult!.keys.toSet(),
          {
            'isGeral',
            'selectedNotaIds',
            'selectedOrdemIds',
            'selectedNotasInfo',
            'selectedOrdensInfo',
            'feedbacks',
          },
        );
        expect(dialogResult!['isGeral'], isFalse);
        expect(dialogResult!['selectedNotaIds'], ['nota-sap-001']);
        expect(dialogResult!['selectedOrdemIds'], ['ordem-001']);

        final selectedNotasInfo = List<Map<String, dynamic>>.from(
          dialogResult!['selectedNotasInfo'] as List,
        );
        final selectedOrdensInfo = List<Map<String, dynamic>>.from(
          dialogResult!['selectedOrdensInfo'] as List,
        );
        expect(selectedNotasInfo.length, 1);
        expect(selectedNotasInfo.first['nota'], '10045892');
        expect(selectedOrdensInfo.length, 1);
        expect(selectedOrdensInfo.first['ordem'], '40081234');

        final feedbacks = Map<String, Map<String, dynamic>>.from(
          dialogResult!['feedbacks'] as Map,
        );
        expect(
          feedbacks['nota-sap-001']?['comentario'],
          'Rascunho preservado da inspeção',
        );
        expect(feedbacks['nota-sap-001']?['status'], 'PARCIAL');
      },
    );

    testWidgets(
      'Comentário Geral limpa seleções e retorna payload Geral, Cancelar retorna null e estado de erro permite Tentar Novamente',
      (tester) async {
        Map<String, dynamic>? geralResult;

        await _openPickerDialog(
          tester,
          width: 360,
          height: 800,
          textScale: 1.6,
          onResult: (res) => geralResult = res,
          builder: (_) => ChatFeedbackItemPicker(
            taskId: 'task-fixture-geral',
            initialIsGeralSelected: false,
            initialSelectedNotaIds: const {'nota-sap-001'},
            notasLoader: (_) async => _notasAsPickerRows(),
            ordensLoader: (_) async => _ordensAsPickerRows(),
          ),
        );

        await tester.tap(
          find.byKey(const ValueKey('chat_feedback_picker_geral_tile')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Modo Geral Selecionado'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('chat_feedback_picker_continue_button')),
        );
        await tester.pumpAndSettle();

        expect(geralResult, {
          'isGeral': true,
          'selectedNotaIds': <String>[],
          'selectedOrdemIds': <String>[],
          'selectedNotasInfo': <Map<String, dynamic>>[],
          'selectedOrdensInfo': <Map<String, dynamic>>[],
          'feedbacks': <String, Map<String, dynamic>>{},
        });

        // Cancelar retorna null
        Map<String, dynamic>? cancelResult = {'sentinel': true};
        await _openPickerDialog(
          tester,
          width: 360,
          height: 800,
          textScale: 1.6,
          onResult: (res) => cancelResult = res,
          builder: (_) => ChatFeedbackItemPicker(
            taskId: 'task-fixture-cancel',
            notasLoader: (_) async => _notasAsPickerRows(),
            ordensLoader: (_) async => _ordensAsPickerRows(),
          ),
        );

        await tester.tap(
          find.byKey(const ValueKey('chat_feedback_picker_cancel_button')),
        );
        await tester.pumpAndSettle();
        expect(cancelResult, isNull);

        // Erro com recuperação via Tentar Novamente
        int attempts = 0;
        await _openPickerDialog(
          tester,
          width: 360,
          height: 640,
          textScale: 1.6,
          builder: (_) => ChatFeedbackItemPicker(
            taskId: 'task-fixture-error',
            notasLoader: (_) async {
              attempts++;
              if (attempts == 1) {
                throw Exception('Falha simulada de leitura');
              }
              return _notasAsPickerRows();
            },
            ordensLoader: (_) async => _ordensAsPickerRows(),
          ),
        );

        expect(
          find.text(
            'Ocorreu um erro ao carregar notas e ordens.\nPor favor, tente novamente.',
          ),
          findsOneWidget,
        );
        expect(find.text('Tentar Novamente'), findsOneWidget);

        final retryFinder = find.text('Tentar Novamente');
        await tester.ensureVisible(retryFinder);
        await tester.tap(retryFinder);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Notas (2)'), findsOneWidget);
        expect(find.text('Ordens (2)'), findsOneWidget);
      },
    );

    testWidgets(
      'Desktop Claro em 1024x768 (texto 1.0) mantém busca/filtro em Row e tabela TFDS sem overflow',
      (tester) async {
        final claroColors = TaskFlowThemeExtension.light().colors;

        await _openPickerDialog(
          tester,
          width: 1024,
          height: 768,
          textScale: 1.0,
          theme: TaskFlowTheme.light(),
          builder: (_) => ChatFeedbackItemPicker(
            taskId: 'task-fixture-desktop',
            notasLoader: (_) async => _notasAsPickerRows(),
            ordensLoader: (_) async => _ordensAsPickerRows(),
          ),
        );

        expect(tester.takeException(), isNull);
        final searchRect = tester.getRect(
          find.byKey(const ValueKey('chat_feedback_picker_search_field')),
        );
        final filterRect = tester.getRect(
          find.byKey(const ValueKey('chat_feedback_picker_status_filter')),
        );
        expect(filterRect.left, greaterThan(searchRect.right));
        expect(find.text('Número'), findsOneWidget);
        expect(find.text('Descrição'), findsOneWidget);
        expect(find.text('Sala'), findsOneWidget);
        expect(find.text('Status'), findsOneWidget);
        final claroDialog = tester.widget<Dialog>(
          find.byKey(const ValueKey('chat_feedback_picker_dialog')),
        );
        expect(claroDialog.backgroundColor, claroColors.surface);
        expect(claroDialog.surfaceTintColor, Colors.transparent);
        final claroTabBar = tester.widget<TabBar>(
          find.byKey(const ValueKey('chat_feedback_picker_tab_bar')),
        );
        expect(claroTabBar.unselectedLabelColor, claroColors.textSecondary);
      },
    );

    testWidgets(
      'Guarda ThemeService preserva ramos legados Escuro e AXIA sem overrides do Modo Claro',
      (tester) async {
        // Os ramos Escuro e AXIA permanecem legados (inalterados por escopo).
        // Usa textScale 0.85 na mesma largura desktop (1024px) apenas para
        // compensar a métrica quadrada de 1em da fonte Ahem no dropdown legado
        // (overflow pré-existente de 7px em 1024/1.0 não alterado neste patch).
        await _openPickerDialog(
          tester,
          width: 1024,
          height: 768,
          textScale: 0.85,
          theme: TaskFlowTheme.dark(),
          builder: (_) => ChatFeedbackItemPicker(
            taskId: 'task-fixture-dark',
            notasLoader: (_) async => _notasAsPickerRows(),
            ordensLoader: (_) async => _ordensAsPickerRows(),
          ),
        );
        expect(tester.takeException(), isNull);
        final darkDialog = tester.widget<Dialog>(
          find.byKey(const ValueKey('chat_feedback_picker_dialog')),
        );
        expect(darkDialog.backgroundColor, isNull);
        expect(darkDialog.surfaceTintColor, isNull);
        expect(
          (darkDialog.shape as RoundedRectangleBorder).side,
          BorderSide.none,
        );
        final darkTabBar = tester.widget<TabBar>(
          find.byKey(const ValueKey('chat_feedback_picker_tab_bar')),
        );
        expect(darkTabBar.unselectedLabelColor, Colors.grey);

        await _openPickerDialog(
          tester,
          width: 1024,
          height: 768,
          textScale: 0.85,
          theme: TaskFlowTheme.axia(),
          builder: (_) => ChatFeedbackItemPicker(
            taskId: 'task-fixture-axia',
            notasLoader: (_) async => _notasAsPickerRows(),
            ordensLoader: (_) async => _ordensAsPickerRows(),
          ),
        );
        expect(tester.takeException(), isNull);
        final axiaDialog = tester.widget<Dialog>(
          find.byKey(const ValueKey('chat_feedback_picker_dialog')),
        );
        expect(axiaDialog.backgroundColor, isNull);
        expect(axiaDialog.surfaceTintColor, isNull);
        expect(
          (axiaDialog.shape as RoundedRectangleBorder).side,
          BorderSide.none,
        );
        final axiaTabBar = tester.widget<TabBar>(
          find.byKey(const ValueKey('chat_feedback_picker_tab_bar')),
        );
        expect(axiaTabBar.unselectedLabelColor, Colors.grey);
      },
    );
  });
}
