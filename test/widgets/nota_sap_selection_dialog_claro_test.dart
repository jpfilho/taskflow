import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/widgets/multi_select_filter_dialog.dart';
import 'package:task2026/widgets/nota_sap_selection_dialog.dart';

List<NotaSAP> _buildFakeNotas() {
  return [
    NotaSAP(
      id: 'nota-1',
      nota: '10002001',
      tipo: 'NM',
      textPrioridade: 'Muito Alta',
      ordem: '40001001',
      descricao:
          'Substituição preventiva completa de para-raios 230kV com inspeção de conexões e reaperto no bay principal',
      local: 'SE Teresina Norte Principal 230kV',
      localInstalacao: 'H-S-STSD-RB1K01-4TR1-PR01-SUBESTACAO-NORTE-230KV',
      sala: 'SALA-REL-01-NORTE',
      statusSistema: 'MSPR',
      statusUsuario: 'REGI',
      equipamento: 'PARA-RAIOS-230KV-FASE-A-PRINCIPAL',
      denominacaoExecutor: 'Equipe Manutenção Alta Tensão Norte',
      inicioDesejado: DateTime(2026, 3, 10),
      conclusaoDesejada: DateTime(2026, 3, 15),
      dataVencimento: DateTime(2026, 3, 1),
      diasRestantes: -3,
    ),
    NotaSAP(
      id: 'nota-2',
      nota: '10002002',
      tipo: 'NM',
      textPrioridade: 'Alta',
      ordem: '40001002',
      descricao:
          'Inspeção termográfica detalhada no barramento principal e seccionadoras de linha de transmissão 230kV',
      local: 'SE Sul Integrada',
      localInstalacao: 'H-S-SUL-BAR01-SEC02-SETOR-ALTA-TENSAO',
      sala: 'SALA-COM-02-SUL',
      statusSistema: 'MSPN',
      statusUsuario: 'ANLS',
      equipamento: 'SECCIONADORA-TRIPOLAR-230KV-SUL',
      denominacaoExecutor: 'Equipe Termografia Sul',
      inicioDesejado: DateTime(2026, 3, 18),
      conclusaoDesejada: DateTime(2026, 3, 20),
      dataVencimento: DateTime(2026, 3, 14),
      diasRestantes: 1,
    ),
    NotaSAP(
      id: 'nota-3',
      nota: '10002003',
      tipo: 'NM',
      textPrioridade: 'Média',
      ordem: '40001003',
      descricao:
          'Substituição de relé de proteção diferencial digital e testes funcionais de disparo no alimentador principal',
      local: 'SE Leste Expansão',
      localInstalacao: 'H-S-LES-REL07-PAINEL-PROTECAO-PRINCIPAL',
      sala: 'SALA-PROT-03-LESTE',
      statusSistema: 'MSPR ORDA',
      statusUsuario: 'PLAN',
      equipamento: 'RELE-PROTECAO-DIFERENCIAL-DIGITAL-07',
      denominacaoExecutor: 'Equipe Proteção Leste',
      inicioDesejado: DateTime(2026, 3, 22),
      conclusaoDesejada: DateTime(2026, 3, 25),
      dataVencimento: DateTime(2026, 3, 28),
      diasRestantes: 12,
    ),
    NotaSAP(
      id: 'nota-4',
      nota: '10002004',
      tipo: 'NP',
      textPrioridade: 'Por oportunidade',
      ordem: '40001004',
      descricao:
          'Ensaio dielétrico periódico no banco de capacitores auxiliar e reaperto de conexões de média tensão',
      local: 'SE Teresina Norte Principal 230kV',
      localInstalacao: 'H-S-STSD-BC02-BANCO-CAPACITORES-AUXILIAR',
      sala: 'SALA-REL-01-NORTE',
      statusSistema: 'ENCE',
      statusUsuario: 'EXEC',
      equipamento: 'BANCO-CAPACITORES-SHUNT-69KV',
      denominacaoExecutor: 'Equipe Manutenção Alta Tensão Norte',
      inicioDesejado: DateTime(2026, 4, 1),
      conclusaoDesejada: null,
      dataVencimento: null,
      diasRestantes: null,
    ),
  ];
}

double _contrastRatio(Color foreground, Color background) {
  final effectiveFg = foreground.a < 1.0
      ? Color.alphaBlend(foreground, background)
      : foreground;
  final l1 = effectiveFg.computeLuminance();
  final l2 = background.computeLuminance();
  final lighter = l1 > l2 ? l1 : l2;
  final darker = l1 > l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}

Finder _filterLabelFinder(String label) {
  return find.descendant(
    of: find.byType(AnimatedCrossFade),
    matching: find.text(label),
  );
}

Finder _filterInkWellFinder(String label) {
  final columnFinder = find
      .ancestor(
        of: _filterLabelFinder(label),
        matching: find.byType(Column),
      )
      .first;
  return find.descendant(
    of: columnFinder,
    matching: find.byType(InkWell),
  );
}

Finder _checkboxForNotaCard(String notaNumero) {
  final cardFinder = find.ancestor(
    of: find.text('Nota: $notaNumero'),
    matching: find.byType(Card),
  );
  return find.descendant(
    of: cardFinder,
    matching: find.byType(Checkbox),
  );
}

Rect _dialogSurfaceRect(WidgetTester tester) {
  return tester.getRect(
    find
        .descendant(
          of: find.byType(Dialog),
          matching: find.byType(Material),
        )
        .first,
  );
}

void _expectTitleFullyVisibleWithoutTruncation(
  WidgetTester tester, {
  required Rect dialogSurfaceRect,
  String expectedTitle = 'Selecionar Nota SAP',
}) {
  final titleFinder = find.text(expectedTitle);
  expect(titleFinder, findsOneWidget);

  final titleWidget = tester.widget<Text>(titleFinder);
  expect(titleWidget.overflow, isNot(TextOverflow.ellipsis));

  final titleRender = tester.renderObject<RenderParagraph>(titleFinder);
  final titlePainter = TextPainter(
    text: titleRender.text,
    textDirection: titleRender.textDirection,
    textScaler: titleRender.textScaler,
    maxLines: titleRender.maxLines,
  )..layout(maxWidth: titleRender.constraints.maxWidth);
  addTearDown(titlePainter.dispose);

  expect(
    titlePainter.didExceedMaxLines,
    isFalse,
    reason: 'Título "$expectedTitle" não deve truncar com reticências',
  );

  final titleRect = tester.getRect(titleFinder);
  expect(titleRect.height, greaterThanOrEqualTo(titlePainter.height - 0.5));
  expect(titleRect.width, greaterThanOrEqualTo(titlePainter.width - 0.5));
  expect(titleRect.left, greaterThanOrEqualTo(dialogSurfaceRect.left - 0.01));
  expect(titleRect.right, lessThanOrEqualTo(dialogSurfaceRect.right + 0.01));
  expect(titleRect.top, greaterThanOrEqualTo(dialogSurfaceRect.top - 0.01));
  expect(titleRect.bottom, lessThanOrEqualTo(dialogSurfaceRect.bottom + 0.01));
}

void _expectFooterActionsWholeAndSimultaneouslyAccessible(
  WidgetTester tester, {
  required Size viewportSize,
  required double viewInsetsBottom,
  required Rect dialogSurfaceRect,
  required String addLabel,
  required bool expectAddHitTestable,
}) {
  final cancelFinder = find.widgetWithText(OutlinedButton, 'Cancelar');
  final addFinder = find.widgetWithText(ElevatedButton, addLabel);

  expect(cancelFinder, findsOneWidget);
  expect(addFinder, findsOneWidget);

  // Nenhum botão de ação fica preso em scroller interno do rodapé
  expect(
    find.ancestor(of: cancelFinder, matching: find.byType(Scrollable)),
    findsNothing,
  );
  expect(
    find.ancestor(of: addFinder, matching: find.byType(Scrollable)),
    findsNothing,
  );

  // Ambos visíveis e clicáveis no mesmo estado, sem rolagem intermediária
  expect(cancelFinder.hitTestable(), findsOneWidget);
  if (expectAddHitTestable) {
    expect(addFinder.hitTestable(), findsOneWidget);
  }

  final cancelRect = tester.getRect(cancelFinder);
  final addRect = tester.getRect(addFinder);
  final maxVisibleBottom = viewportSize.height - viewInsetsBottom + 0.01;

  for (final rect in [cancelRect, addRect]) {
    expect(rect.width, greaterThan(0));
    expect(rect.height, greaterThanOrEqualTo(40.0));
    expect(rect.left, greaterThanOrEqualTo(dialogSurfaceRect.left - 0.01));
    expect(rect.right, lessThanOrEqualTo(dialogSurfaceRect.right + 0.01));
    expect(rect.top, greaterThanOrEqualTo(dialogSurfaceRect.top - 0.01));
    expect(rect.bottom, lessThanOrEqualTo(dialogSurfaceRect.bottom + 0.01));
    expect(rect.bottom, lessThanOrEqualTo(maxVisibleBottom));
  }

  expect(cancelRect.overlaps(addRect), isFalse);

  final cancelLabelRect = tester.getRect(
    find.descendant(of: cancelFinder, matching: find.text('Cancelar')),
  );
  final addLabelRect = tester.getRect(
    find.descendant(of: addFinder, matching: find.text(addLabel)),
  );
  expect(cancelLabelRect.top, greaterThanOrEqualTo(cancelRect.top - 0.01));
  expect(cancelLabelRect.bottom, lessThanOrEqualTo(cancelRect.bottom + 0.01));
  expect(addLabelRect.top, greaterThanOrEqualTo(addRect.top - 0.01));
  expect(addLabelRect.bottom, lessThanOrEqualTo(addRect.bottom + 0.01));
}

Future<void> _openSelectorDialog(
  WidgetTester tester, {
  required Size viewportSize,
  required ThemeData theme,
  required List<NotaSAP> notas,
  required void Function(List<NotaSAP>? result) onResult,
  double textScale = 1.0,
  double viewInsetsBottom = 0.0,
  String? taskTarefa = 'Manutenção Subestação Teresina Norte',
}) async {
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  tester.view.viewInsets = FakeViewPadding(bottom: viewInsetsBottom);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetViewInsets);

  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        );
      },
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () async {
                final result = await showDialog<List<NotaSAP>>(
                  context: context,
                  builder: (_) => NotaSAPSelectionDialog(
                    notas: notas,
                    taskTarefa: taskTarefa,
                  ),
                );
                onResult(result);
              },
              child: const Text('Abrir Seletor'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  await tester.tap(find.text('Abrir Seletor'));
  await tester.pumpAndSettle();
}

void main() {
  const allFilterLabels = [
    'Tipo',
    'Prioridade',
    'Nota',
    'Sala',
    'Local',
    'Status',
    'Ordem',
  ];

  group('NotaSAPSelectionDialog — UI-SHARED-006.02 (Tema Claro)', () {
    testWidgets(
      'Desktop 1440px normal: preserva tabela/9 colunas/ordenação/densidade, valida contraste WCAG AA dos badges e botões, 7 filtros, seleção por ID antes/depois da busca e retorno exato',
      (tester) async {
        final notas = _buildFakeNotas();
        List<NotaSAP>? result;

        await _openSelectorDialog(
          tester,
          viewportSize: const Size(1440, 900),
          theme: TaskFlowTheme.light(),
          notas: notas,
          onResult: (value) => result = value,
        );

        expect(tester.takeException(), isNull);

        // Tabela padrão no desktop com 9 colunas, ordem, ordenação e densidade preservadas
        final dataTable = tester.widget<DataTable>(find.byType(DataTable));
        expect(
          dataTable.columns.map((c) => (c.label as Text).data).toList(),
          equals([
            'Local',
            'Tipo',
            'Prioridade',
            'Nota',
            'Sala',
            'Descrição',
            'Status',
            'Prazo',
            'Ordem',
          ]),
        );
        expect(dataTable.columns.every((c) => c.onSort != null), isTrue);
        expect(
          (dataTable.columns.last.label as Text).style?.color,
          equals(Colors.white),
        );
        expect(dataTable.columnSpacing, equals(18));
        expect(dataTable.horizontalMargin, equals(12));
        expect(dataTable.headingRowHeight, equals(38));
        expect(dataTable.dataRowMinHeight, equals(34));
        expect(dataTable.dataRowMaxHeight, equals(44));

        // Ordenação por coluna (Nota: asc -> desc -> asc)
        final notaHeader = find.descendant(
          of: find.byType(DataTable),
          matching: find.text('Nota'),
        );
        await tester.tap(notaHeader);
        await tester.pumpAndSettle();
        expect(
          tester.widget<DataTable>(find.byType(DataTable)).sortColumnIndex,
          equals(3),
        );
        expect(
          tester.widget<DataTable>(find.byType(DataTable)).sortAscending,
          isTrue,
        );
        await tester.tap(notaHeader);
        await tester.pumpAndSettle();
        expect(
          tester.widget<DataTable>(find.byType(DataTable)).sortAscending,
          isFalse,
        );
        await tester.tap(notaHeader);
        await tester.pumpAndSettle();
        expect(
          tester.widget<DataTable>(find.byType(DataTable)).sortAscending,
          isTrue,
        );

        // Botão Adicionar desabilitado: rótulo limpo e contraste WCAG AA no Claro
        final disabledAddFinder = find.widgetWithText(ElevatedButton, 'Adicionar');
        expect(disabledAddFinder, findsOneWidget);
        final disabledAddBtn = tester.widget<ElevatedButton>(disabledAddFinder);
        expect(disabledAddBtn.onPressed, isNull);
        final disabledBg = disabledAddBtn.style!.backgroundColor!
            .resolve({WidgetState.disabled})!;
        final disabledFg = disabledAddBtn.style!.foregroundColor!
            .resolve({WidgetState.disabled})!;
        expect(_contrastRatio(disabledFg, disabledBg), greaterThanOrEqualTo(4.5));

        // Badges de prazo (Vencido, <=2d, >2d): contraste WCAG AA no Claro
        for (final prazoText in const [
          '01/03/2026 • Vencido',
          '14/03/2026 • 1d',
          '28/03/2026 • 12d',
        ]) {
          final prazoFinder = find.text(prazoText);
          expect(prazoFinder, findsOneWidget);
          final textWidget = tester.widget<Text>(prazoFinder);
          final container = tester.widget<Container>(
            find
                .ancestor(
                  of: prazoFinder,
                  matching: find.byType(Container),
                )
                .first,
          );
          final bgColor = (container.decoration as BoxDecoration).color!;
          final fgColor = textWidget.style!.color!;
          expect(
            _contrastRatio(fgColor, bgColor),
            greaterThanOrEqualTo(4.5),
            reason: 'Badge de prazo ($prazoText) deve atender WCAG AA no tema Claro',
          );
        }

        // Alterna para Cartões para validar contraste WCAG AA dos badges de statusSistema (MSPR, MSPN, ENCE)
        await tester.tap(find.byIcon(Icons.view_module));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final cardsScrollable = find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        );
        for (final statusLabel in const ['MSPR', 'MSPN', 'ENCE']) {
          final badgeFinder = find.text(statusLabel);
          await tester.scrollUntilVisible(
            badgeFinder,
            150,
            scrollable: cardsScrollable,
          );
          await tester.pumpAndSettle();
          final textWidget = tester.widget<Text>(badgeFinder.first);
          final container = tester.widget<Container>(
            find
                .ancestor(
                  of: badgeFinder.first,
                  matching: find.byType(Container),
                )
                .first,
          );
          final bgColor = (container.decoration as BoxDecoration).color!;
          final fgColor = textWidget.style!.color!;
          expect(
            _contrastRatio(fgColor, bgColor),
            greaterThanOrEqualTo(4.5),
            reason: 'Badge de status ($statusLabel) deve atender WCAG AA no tema Claro',
          );
        }

        // Volta para Tabela
        await tester.tap(find.byIcon(Icons.table_chart));
        await tester.pumpAndSettle();
        expect(find.byType(DataTable), findsOneWidget);

        // Expande os 7 filtros operacionais no desktop
        await tester.tap(find.text('Filtros'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Ocultar filtros'), findsOneWidget);
        for (final filterLabel in allFilterLabels) {
          expect(_filterInkWellFinder(filterLabel).hitTestable(), findsOneWidget);
        }

        // Filtro multiseleção por Status (REGI) via MultiSelectFilterDialog e limpeza
        await tester.tap(_filterInkWellFinder('Status'));
        await tester.pumpAndSettle();
        expect(find.byType(MultiSelectFilterDialog), findsOneWidget);
        await tester.tap(
          find.descendant(
            of: find.byType(MultiSelectFilterDialog),
            matching: find.widgetWithText(CheckboxListTile, 'REGI'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(MultiSelectFilterDialog),
            matching: find.text('Aplicar'),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('1 de 1 notas (4 total)'), findsOneWidget);

        // Limpar filtros restaura filtro padrão Tipo=NM (3 notas NM)
        await tester.tap(find.text('Limpar filtros'));
        await tester.pumpAndSettle();
        expect(find.text('3 de 3 notas (4 total)'), findsOneWidget);

        // Inclui Tipo=NP pelo filtro multiseleção e confirma retorno das 4 notas
        await tester.tap(_filterInkWellFinder('Tipo'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(MultiSelectFilterDialog),
            matching: find.widgetWithText(CheckboxListTile, 'NP'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(MultiSelectFilterDialog),
            matching: find.text('Aplicar'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('4 de 4 notas (4 total)'), findsOneWidget);

        // Busca sem resultado -> estado vazio + Limpar filtros limpa o TextField
        await tester.enterText(find.byType(TextField), 'NAO-EXISTE-999');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Nenhuma nota encontrada'), findsOneWidget);

        await tester.tap(find.text('Limpar filtros').first);
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller?.text,
          isEmpty,
        );
        expect(find.text('3 de 3 notas (4 total)'), findsOneWidget);

        // Preserva seleção por ID antes e depois da busca e retorna conjunto exato
        await tester.tap(
          find.descendant(
            of: find.byType(DataTable),
            matching: find.text('10002001'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('1 nota(s) selecionada(s)'), findsOneWidget);
        expect(find.text('Adicionar (1)'), findsOneWidget);

        // Busca oculta nota-1 mas mantém sua seleção; marca nota-3 durante a busca
        await tester.enterText(find.byType(TextField), '10002003');
        await tester.pumpAndSettle();
        expect(find.text('1 de 1 notas (4 total)'), findsOneWidget);
        expect(find.text('1 nota(s) selecionada(s)'), findsOneWidget);

        await tester.tap(
          find.descendant(
            of: find.byType(DataTable),
            matching: find.text('10002003'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('2 nota(s) selecionada(s)'), findsOneWidget);
        expect(find.text('Adicionar (2)'), findsOneWidget);

        // Limpa busca pelo ícone clear e confirma seleção preservada na tabela (nota-1 e nota-3)
        await tester.tap(find.byTooltip('Limpar busca'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller?.text,
          isEmpty,
        );
        final updatedTable = tester.widget<DataTable>(find.byType(DataTable));
        expect(updatedTable.rows[0].selected, isTrue);
        expect(updatedTable.rows[1].selected, isFalse);
        expect(updatedTable.rows[2].selected, isTrue);

        final enabledAddFinder = find.widgetWithText(ElevatedButton, 'Adicionar (2)');
        final enabledAddBtn = tester.widget<ElevatedButton>(enabledAddFinder);
        expect(enabledAddBtn.onPressed, isNotNull);
        final enabledBg = enabledAddBtn.style!.backgroundColor!.resolve({})!;
        final enabledFg = enabledAddBtn.style!.foregroundColor!.resolve({})!;
        expect(_contrastRatio(enabledFg, enabledBg), greaterThanOrEqualTo(4.5));

        await tester.tap(enabledAddFinder);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(result, isNotNull);
        expect(result!.map((n) => n.id).toList(), equals(['nota-1', 'nota-3']));
        expect(
          result!.map((n) => n.nota).toList(),
          equals(['10002001', '10002003']),
        );
      },
    );

    testWidgets(
      'Teclado desktop (autofocus, Tab, Escape) fecha o modal retornando null sem exceções',
      (tester) async {
        final notas = _buildFakeNotas();
        List<NotaSAP>? result = const [];

        await _openSelectorDialog(
          tester,
          viewportSize: const Size(1440, 900),
          theme: TaskFlowTheme.light(),
          notas: notas,
          onResult: (value) => result = value,
        );

        expect(tester.takeException(), isNull);

        final editable = tester.widget<EditableText>(find.byType(EditableText));
        expect(editable.focusNode.hasFocus, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(editable.focusNode.hasFocus, isFalse);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(NotaSAPSelectionDialog), findsNothing);
        expect(result, isNull);
      },
    );

    for (final scenario in const [
      (size: Size(360, 800), scale: 1.6, label: '360x800/160%'),
      (size: Size(320, 640), scale: 2.0, label: '320x640/200%'),
    ]) {
      testWidgets(
        '${scenario.label}: dados longos sem overflow, 7 filtros acessíveis, seleção por ID antes/depois da busca, alternância de modos e retorno exato',
        (tester) async {
          final notas = _buildFakeNotas();
          List<NotaSAP>? result;

          await _openSelectorDialog(
            tester,
            viewportSize: scenario.size,
            textScale: scenario.scale,
            theme: TaskFlowTheme.light(),
            notas: notas,
            onResult: (value) => result = value,
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(Card), findsWidgets);
          expect(find.byType(Checkbox), findsWidgets);
          expect(find.text('Adicionar'), findsOneWidget);

          // Garante que a escala de texto não foi suprimida
          final dialogCtx = tester.element(find.byType(NotaSAPSelectionDialog));
          expect(
            MediaQuery.textScalerOf(dialogCtx).scale(1.0),
            closeTo(scenario.scale, 0.01),
          );

          // Acesso aos 7 filtros + MultiSelectFilterDialog responsivo
          await tester.ensureVisible(find.text('Mostrar filtros'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Mostrar filtros'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final filterLabel in allFilterLabels) {
            final filterFinder = _filterInkWellFinder(filterLabel);
            await tester.ensureVisible(filterFinder);
            await tester.pumpAndSettle();
            expect(filterFinder.hitTestable(), findsOneWidget);
          }

          final statusFilterFinder = _filterInkWellFinder('Status');
          await tester.ensureVisible(statusFilterFinder);
          await tester.pumpAndSettle();
          await tester.tap(statusFilterFinder);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(MultiSelectFilterDialog), findsOneWidget);

          final filterDialogScrollable = find
              .descendant(
                of: find.byType(MultiSelectFilterDialog),
                matching: find.byWidgetPredicate(
                  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
                ),
              )
              .first;
          final regiOption = find.descendant(
            of: find.byType(MultiSelectFilterDialog),
            matching: find.widgetWithText(CheckboxListTile, 'REGI'),
          );
          await tester.scrollUntilVisible(
            regiOption,
            80,
            scrollable: filterDialogScrollable,
          );
          await tester.ensureVisible(regiOption);
          await tester.pumpAndSettle();
          await tester.tap(regiOption);
          await tester.pumpAndSettle();

          final aplicarFinder = find.descendant(
            of: find.byType(MultiSelectFilterDialog),
            matching: find.text('Aplicar'),
          );
          await tester.ensureVisible(aplicarFinder);
          await tester.pumpAndSettle();
          await tester.tap(aplicarFinder);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('1 de 1 notas (4 total)'), findsOneWidget);

          await tester.ensureVisible(find.text('Limpar filtros'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Limpar filtros'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('3 de 3 notas (4 total)'), findsOneWidget);

          await tester.ensureVisible(find.text('Ocultar filtros'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Ocultar filtros'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Marca nota-1 via Checkbox ANTES da busca
          final cb1 = _checkboxForNotaCard('10002001');
          await tester.ensureVisible(cb1);
          await tester.pumpAndSettle();
          await tester.tap(cb1.hitTestable());
          await tester.pumpAndSettle();
          expect(find.text('1 nota(s) selecionada(s)'), findsOneWidget);
          expect(find.text('Adicionar (1)'), findsOneWidget);

          // Busca por nota-3 sem overflow e mantém seleção prévia (nota-1)
          await tester.ensureVisible(find.byType(TextField));
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField), '10002003');
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('1 de 1 notas (4 total)'), findsOneWidget);
          expect(find.text('1 nota(s) selecionada(s)'), findsOneWidget);

          // Marca nota-3 durante a busca
          final cb3 = _checkboxForNotaCard('10002003');
          await tester.ensureVisible(cb3);
          await tester.pumpAndSettle();
          await tester.tap(cb3.hitTestable());
          await tester.pumpAndSettle();
          expect(find.text('2 nota(s) selecionada(s)'), findsOneWidget);
          expect(find.text('Adicionar (2)'), findsOneWidget);

          // Limpa busca pelo ícone clear e alterna modos (Lista -> Tabela) sem overflow
          await tester.ensureVisible(find.byTooltip('Limpar busca'));
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Limpar busca'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            tester.widget<TextField>(find.byType(TextField)).controller?.text,
            isEmpty,
          );
          expect(find.text('3 de 3 notas (4 total)'), findsOneWidget);

          await tester.ensureVisible(find.byIcon(Icons.view_list));
          await tester.pumpAndSettle();
          await tester.tap(find.byIcon(Icons.view_list));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(ListTile), findsWidgets);
          expect(find.byType(Checkbox), findsWidgets);
          expect(find.text('2 nota(s) selecionada(s)'), findsOneWidget);

          await tester.ensureVisible(find.byIcon(Icons.table_chart));
          await tester.pumpAndSettle();
          await tester.tap(find.byIcon(Icons.table_chart));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final mobileTable = tester.widget<DataTable>(find.byType(DataTable));
          expect(mobileTable.dataRowMaxHeight, equals(double.infinity));
          expect(find.text('2 nota(s) selecionada(s)'), findsOneWidget);

          // Título inteiro e dois botões completos simultaneamente acessíveis (>= 40px)
          final dialogRect = _dialogSurfaceRect(tester);
          _expectTitleFullyVisibleWithoutTruncation(
            tester,
            dialogSurfaceRect: dialogRect,
          );
          _expectFooterActionsWholeAndSimultaneouslyAccessible(
            tester,
            viewportSize: scenario.size,
            viewInsetsBottom: 0.0,
            dialogSurfaceRect: dialogRect,
            addLabel: 'Adicionar (2)',
            expectAddHitTestable: true,
          );

          final addFinder = find.widgetWithText(ElevatedButton, 'Adicionar (2)');
          await tester.tap(addFinder.hitTestable());
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(NotaSAPSelectionDialog), findsNothing);
          expect(result, isNotNull);
          expect(result!.map((n) => n.id).toList(), equals(['nota-1', 'nota-3']));
        },
      );

      testWidgets(
        '${scenario.label} com teclado simulado de 260px: zero overflow, filtro realmente acessível, seleção antes/depois da busca, título inteiro e ambos os botões simultaneamente acessíveis sem recolher teclado',
        (tester) async {
          final notas = _buildFakeNotas();
          List<NotaSAP>? result;

          await _openSelectorDialog(
            tester,
            viewportSize: scenario.size,
            textScale: scenario.scale,
            viewInsetsBottom: 260.0,
            theme: TaskFlowTheme.light(),
            notas: notas,
            onResult: (value) => result = value,
          );

          expect(tester.takeException(), isNull);

          // Busca em foco sem encolher a fonte
          final editable = tester.widget<EditableText>(find.byType(EditableText));
          expect(editable.focusNode.hasFocus, isTrue);
          expect(
            tester.widget<TextField>(find.byType(TextField)).style?.fontSize,
            equals(14),
          );

          // Controle Mostrar filtros legível e acionável mesmo em layout curto com teclado de 260px
          final showFiltersFinder = find.text('Mostrar filtros');
          await tester.ensureVisible(showFiltersFinder);
          await tester.pumpAndSettle();
          expect(showFiltersFinder.hitTestable(), findsOneWidget);
          await tester.tap(showFiltersFinder.hitTestable());
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Ocultar filtros'), findsOneWidget);

          for (final filterLabel in allFilterLabels) {
            final filterFinder = _filterInkWellFinder(filterLabel);
            await tester.ensureVisible(filterFinder);
            await tester.pumpAndSettle();
            expect(filterFinder.hitTestable(), findsOneWidget);
          }

          // Abre e aplica realmente o filtro Status com teclado de 260px ativo
          final statusFilterFinder = _filterInkWellFinder('Status');
          await tester.ensureVisible(statusFilterFinder);
          await tester.pumpAndSettle();
          await tester.tap(statusFilterFinder.hitTestable());
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(MultiSelectFilterDialog), findsOneWidget);

          final filterDialogScrollable = find
              .descendant(
                of: find.byType(MultiSelectFilterDialog),
                matching: find.byWidgetPredicate(
                  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
                ),
              )
              .first;
          final regiOption = find.descendant(
            of: find.byType(MultiSelectFilterDialog),
            matching: find.widgetWithText(CheckboxListTile, 'REGI'),
          );
          await tester.scrollUntilVisible(
            regiOption,
            80,
            scrollable: filterDialogScrollable,
          );
          await tester.ensureVisible(regiOption);
          await tester.pumpAndSettle();
          await tester.tap(regiOption);
          await tester.pumpAndSettle();

          final aplicarFinder = find.descendant(
            of: find.byType(MultiSelectFilterDialog),
            matching: find.text('Aplicar'),
          );
          await tester.ensureVisible(aplicarFinder);
          await tester.pumpAndSettle();
          await tester.tap(aplicarFinder);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('1 de 1 notas (4 total)'), findsOneWidget);

          await tester.ensureVisible(find.text('Limpar filtros'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Limpar filtros'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('3 de 3 notas (4 total)'), findsOneWidget);

          await tester.ensureVisible(find.text('Ocultar filtros'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Ocultar filtros'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Marca nota-1 antes da busca com teclado aberto
          final cb1 = _checkboxForNotaCard('10002001');
          await tester.ensureVisible(cb1);
          await tester.pumpAndSettle();
          await tester.tap(cb1.hitTestable());
          await tester.pumpAndSettle();
          expect(find.text('Adicionar (1)'), findsOneWidget);

          // Busca pelo número da nota-3 com teclado aberto sem overflow e marca nota-3 mantendo nota-1
          await tester.ensureVisible(find.byType(TextField));
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField), '10002003');
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('1 de 1 notas (4 total)'), findsOneWidget);

          final cb3 = _checkboxForNotaCard('10002003');
          await tester.ensureVisible(cb3);
          await tester.pumpAndSettle();
          await tester.tap(cb3.hitTestable());
          await tester.pumpAndSettle();

          // Preserva contador e contexto da tarefa no mesmo estado (conteúdo rolável em layout compacto)
          expect(find.text('2 nota(s) selecionada(s)'), findsOneWidget);
          expect(
            find.text('Tarefa: Manutenção Subestação Teresina Norte'),
            findsOneWidget,
          );

          // Verifica título inteiro sem truncamento e os dois botões completos + hitTestable
          // simultaneamente no mesmo estado (2 notas marcadas após busca + viewInsets.bottom 260)
          final dialogRect = _dialogSurfaceRect(tester);
          _expectTitleFullyVisibleWithoutTruncation(
            tester,
            dialogSurfaceRect: dialogRect,
          );
          _expectFooterActionsWholeAndSimultaneouslyAccessible(
            tester,
            viewportSize: scenario.size,
            viewInsetsBottom: 260.0,
            dialogSurfaceRect: dialogRect,
            addLabel: 'Adicionar (2)',
            expectAddHitTestable: true,
          );

          final addFinder = find.widgetWithText(ElevatedButton, 'Adicionar (2)');
          await tester.tap(addFinder.hitTestable());
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(NotaSAPSelectionDialog), findsNothing);
          expect(result, isNotNull);
          expect(result!.map((n) => n.id).toList(), equals(['nota-1', 'nota-3']));
        },
      );

      testWidgets(
        '${scenario.label} com transição viewInsets (0 -> 260): busca estável sem perder foco, estado vazio sem overflow, título inteiro e ambos os botões acessíveis acima do teclado',
        (tester) async {
          final notas = _buildFakeNotas();
          List<NotaSAP>? result = const [];

          await _openSelectorDialog(
            tester,
            viewportSize: scenario.size,
            textScale: scenario.scale,
            viewInsetsBottom: 0.0,
            theme: TaskFlowTheme.light(),
            notas: notas,
            onResult: (value) => result = value,
          );

          expect(tester.takeException(), isNull);
          expect(
            tester
                .widget<EditableText>(find.byType(EditableText))
                .focusNode
                .hasFocus,
            isTrue,
          );

          // Abre teclado (0 -> 260) na mesma rota sem remontar o diálogo e preserva foco
          tester.view.viewInsets = FakeViewPadding(bottom: 260.0);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(NotaSAPSelectionDialog), findsOneWidget);
          expect(
            tester
                .widget<EditableText>(find.byType(EditableText))
                .focusNode
                .hasFocus,
            isTrue,
          );

          // Estado vazio com teclado aberto não causa overflow
          await tester.enterText(find.byType(TextField), 'NAO-EXISTE-999');
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Nenhuma nota encontrada'), findsOneWidget);

          // Título inteiro e rodapé com ambos os botões completos acima do teclado sem scroller interno
          final dialogRect = _dialogSurfaceRect(tester);
          _expectTitleFullyVisibleWithoutTruncation(
            tester,
            dialogSurfaceRect: dialogRect,
          );
          _expectFooterActionsWholeAndSimultaneouslyAccessible(
            tester,
            viewportSize: scenario.size,
            viewInsetsBottom: 260.0,
            dialogSurfaceRect: dialogRect,
            addLabel: 'Adicionar',
            expectAddHitTestable: false,
          );

          final cancelFinder = find.widgetWithText(OutlinedButton, 'Cancelar');
          await tester.tap(cancelFinder.hitTestable());
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(NotaSAPSelectionDialog), findsNothing);
          expect(result, isNull);
        },
      );
    }
  });

  group('NotaSAPSelectionDialog — Preservação visual e funcional em Escuro e AXIA', () {
    for (final entry in <String, ThemeData>{
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    }.entries) {
      testWidgets(
        '${entry.key}: preserva estilo legado, tabela desktop, badges, seleção por ID antes/depois da busca e retorno exato em 1440px',
        (tester) async {
          final notas = _buildFakeNotas();
          List<NotaSAP>? result;

          await _openSelectorDialog(
            tester,
            viewportSize: const Size(1440, 900),
            theme: entry.value,
            notas: notas,
            onResult: (value) => result = value,
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(DataTable), findsOneWidget);
          expect(find.text('Adicionar '), findsOneWidget);

          final copyIcon = tester.widget<Icon>(find.byIcon(Icons.copy).first);
          expect(copyIcon.color, equals(Colors.blue));

          // Preserva cores legadas dos badges em Cartões
          await tester.tap(find.byIcon(Icons.view_module));
          await tester.pumpAndSettle();
          final msprContainer = tester.widget<Container>(
            find
                .ancestor(
                  of: find.text('MSPR').first,
                  matching: find.byType(Container),
                )
                .first,
          );
          expect(
            (msprContainer.decoration as BoxDecoration).color,
            equals(Colors.orange),
          );
          expect(
            tester.widget<Text>(find.text('MSPR').first).style?.color,
            equals(Colors.white),
          );

          // Volta para Tabela e valida seleção por ID antes/depois da busca e retorno exato
          await tester.tap(find.byIcon(Icons.table_chart));
          await tester.pumpAndSettle();

          await tester.tap(
            find.descendant(
              of: find.byType(DataTable),
              matching: find.text('10002001'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField), '10002003');
          await tester.pumpAndSettle();
          await tester.tap(
            find.descendant(
              of: find.byType(DataTable),
              matching: find.text('10002003'),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Adicionar (2)'), findsOneWidget);

          await tester.tap(find.text('Adicionar (2)'));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(result, isNotNull);
          expect(result!.map((n) => n.id).toList(), equals(['nota-1', 'nota-3']));
        },
      );
    }
  });
}
