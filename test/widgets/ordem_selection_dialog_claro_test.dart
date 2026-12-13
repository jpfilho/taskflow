import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/widgets/multi_select_filter_dialog.dart';
import 'package:task2026/widgets/ordem_selection_dialog.dart';

List<Ordem> _buildFakeOrdens() {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);

  return [
    Ordem(
      id: 'ord-1',
      ordem: '40001001',
      tipo: 'YPM1',
      textoBreve:
          'Manutenção preventiva completa no transformador de potência 04T3 com ensaio de isolamento e revisão de buchas 230kV',
      local: 'SE Teresina Norte Principal 230kV',
      localInstalacao: 'H-S-STSD-RB1K01-4TR1-TR01-SUBESTACAO-NORTE-230KV',
      denominacaoLocalInstalacao:
          '04T3.A - Transformador de Potência Principal Setor Norte 230/69kV',
      denominacaoObjeto: 'TRAFO POTENCIA UNIAO S/A ELUN 230KV',
      sala: 'SALA-REL-01-NORTE',
      statusUsuario: 'ABER PEND',
      statusSistema: 'LIB',
      codigoSI: '00001001/26H',
      gpm: '210',
      tolerancia: today.subtract(const Duration(days: 2)),
      inicioBase: DateTime(2026, 3, 10),
      fimBase: DateTime(2026, 3, 15),
    ),
    Ordem(
      id: 'ord-2',
      ordem: '40001002',
      tipo: 'YPM2',
      textoBreve:
          'Inspeção termográfica detalhada no barramento principal e seccionadoras de linha de transmissão 230kV',
      local: 'SE Sul Integrada',
      localInstalacao: 'H-S-SUL-BAR01-SEC02-SETOR-ALTA-TENSAO',
      denominacaoLocalInstalacao:
          '02B1 - Barramento Principal de Alta Tensão Setor Sul',
      denominacaoObjeto: 'SECCIONADORA TRIPOLAR 230KV',
      sala: 'SALA-COM-02-SUL',
      statusUsuario: 'CAPC LIBR',
      statusSistema: 'LIB',
      codigoSI: '00001002/26H',
      gpm: '220',
      tolerancia: today.add(const Duration(days: 15)),
      inicioBase: DateTime(2026, 3, 18),
      fimBase: DateTime(2026, 3, 20),
    ),
    Ordem(
      id: 'ord-3',
      ordem: '40001003',
      tipo: 'PREV',
      textoBreve:
          'Substituição de relé de proteção diferencial digital e testes funcionais de disparo no alimentador principal',
      local: 'SE Leste Expansão',
      localInstalacao: 'H-S-LES-REL07-PAINEL-PROTECAO-PRINCIPAL',
      denominacaoLocalInstalacao:
          '07P1 - Painel de Proteção Diferencial Alimentador Leste',
      denominacaoObjeto: 'RELE PROTECAO DIFERENCIAL DIGITAL',
      sala: 'SALA-PROT-03-LESTE',
      statusUsuario: 'REGI CRIA',
      statusSistema: 'ABER',
      codigoSI: '00001003/26H',
      gpm: '230',
      tolerancia: today.add(const Duration(days: 60)),
      inicioBase: DateTime(2026, 3, 22),
      fimBase: DateTime(2026, 3, 25),
    ),
    Ordem(
      id: 'ord-4',
      ordem: '40001004',
      tipo: 'YPM1',
      textoBreve:
          'Ensaio dielétrico periódico no banco de capacitores auxiliar e reaperto de conexões de média tensão',
      local: 'SE Teresina Norte Principal 230kV',
      localInstalacao: 'H-S-STSD-BC02-BANCO-CAPACITORES-AUXILIAR',
      denominacaoLocalInstalacao:
          '04BC2 - Banco de Capacitores Auxiliar Setor Norte',
      denominacaoObjeto: 'BANCO CAPACITORES SHUNT 69KV',
      sala: 'SALA-REL-01-NORTE',
      statusUsuario: 'ABER PLAN',
      statusSistema: 'LIB',
      codigoSI: '00001004/26H',
      gpm: '210',
      tolerancia: today.add(const Duration(days: 120)),
      inicioBase: DateTime(2026, 4, 1),
      fimBase: DateTime(2026, 4, 5),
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

Finder _checkboxForOrdemCard(String ordemNumero) {
  final cardFinder = find.ancestor(
    of: find.text('Ordem: $ordemNumero'),
    matching: find.byType(Card),
  );
  return find.descendant(
    of: cardFinder,
    matching: find.byType(Checkbox),
  );
}

Future<Finder> _scrollToFilterAndExpectHitTestable(
  WidgetTester tester,
  String filterLabel,
) async {
  final filterFinder = _filterInkWellFinder(filterLabel);
  expect(filterFinder, findsOneWidget);

  final filterScrollable = find
      .ancestor(
        of: filterFinder,
        matching: find.byType(Scrollable),
      )
      .first;
  expect(filterScrollable, findsOneWidget);

  await Scrollable.ensureVisible(
    tester.element(filterFinder),
    alignment: 0.5,
  );
  await tester.pumpAndSettle();

  final viewportRect = tester.getRect(filterScrollable);
  final filterRect = tester.getRect(filterFinder);
  expect(filterRect.top, greaterThanOrEqualTo(viewportRect.top - 0.01));
  expect(filterRect.bottom, lessThanOrEqualTo(viewportRect.bottom + 0.01));
  expect(filterFinder.hitTestable(), findsOneWidget);

  return filterFinder;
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
  String expectedTitle = 'Selecionar Ordem',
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
  required List<Ordem> ordens,
  required void Function(List<Ordem>? result) onResult,
  double textScale = 1.0,
  double viewInsetsBottom = 0.0,
  String? taskTarefa = 'Manutenção Subestação Teresina Norte',
  String? taskLocal,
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
                final result = await showDialog<List<Ordem>>(
                  context: context,
                  builder: (_) => OrdemSelectionDialog(
                    ordens: ordens,
                    taskTarefa: taskTarefa,
                    taskLocal: taskLocal,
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
  group('OrdemSelectionDialog — UI-SHARED-006.03 (Tema Claro)', () {
    testWidgets(
      'Desktop 1440px normal: preserva tabela/colunas/densidade, valida contraste WCAG AA, 5 filtros, opções marcadas antes da busca e retorno exato',
      (tester) async {
        final ordens = _buildFakeOrdens();
        List<Ordem>? result;

        await _openSelectorDialog(
          tester,
          viewportSize: const Size(1440, 900),
          theme: TaskFlowTheme.light(),
          ordens: ordens,
          onResult: (value) => result = value,
        );

        expect(tester.takeException(), isNull);

        // Tabela padrão no desktop com 10 colunas, ordem e densidade preservadas
        final dataTable = tester.widget<DataTable>(find.byType(DataTable));
        expect(
          dataTable.columns.map((c) => (c.label as Text).data).toList(),
          equals([
            'Local',
            'Tipo',
            'Ordem',
            'Sala',
            'Texto Breve',
            'Status',
            'Tolerância',
            'Início Base',
            'Fim Base',
            'GPM',
          ]),
        );
        expect(dataTable.columnSpacing, equals(18));
        expect(dataTable.horizontalMargin, equals(12));
        expect(dataTable.headingRowHeight, equals(38));
        expect(dataTable.dataRowMinHeight, equals(34));
        expect(dataTable.dataRowMaxHeight, equals(44));

        // Botão Adicionar desabilitado: texto limpo e contraste WCAG AA no Claro
        final disabledAddFinder = find.ancestor(
          of: find.text('Adicionar'),
          matching: find.bySubtype<ElevatedButton>(),
        );
        expect(disabledAddFinder, findsOneWidget);
        final disabledAddBtn = tester.widget<ElevatedButton>(disabledAddFinder);
        expect(disabledAddBtn.onPressed, isNull);
        final disabledBg = disabledAddBtn.style!.backgroundColor!
            .resolve({WidgetState.disabled})!;
        final disabledFg = disabledAddBtn.style!.foregroundColor!
            .resolve({WidgetState.disabled})!;
        expect(_contrastRatio(disabledFg, disabledBg), greaterThanOrEqualTo(4.5));

        // Badges de status (ABER, CAPC, REGI): contraste WCAG AA no Claro
        for (final label in ['ABER', 'CAPC', 'REGI']) {
          final textWidget = tester.widget<Text>(find.text(label).first);
          final container = tester.widget<Container>(
            find
                .ancestor(
                  of: find.text(label).first,
                  matching: find.byType(Container),
                )
                .first,
          );
          final bgColor = (container.decoration as BoxDecoration).color!;
          final fgColor = textWidget.style!.color!;
          expect(
            _contrastRatio(fgColor, bgColor),
            greaterThanOrEqualTo(4.5),
            reason: 'Badge de status $label deve atender WCAG AA no tema Claro',
          );
        }

        // Badges de tolerância/prazo (vencida, <=30d, <=90d, >90d): contraste WCAG AA no Claro
        for (final prazoText in ['-2 dias', '15 dias', '60 dias', '120 dias']) {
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

        // Expande filtros e confirma presença dos 5 filtros operacionais
        await tester.tap(find.text('Mostrar filtros'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Ocultar filtros'), findsOneWidget);
        for (final filterLabel in const [
          'Local',
          'Tipo',
          'Ordem',
          'Sala',
          'Status Usuário',
        ]) {
          expect(_filterInkWellFinder(filterLabel).hitTestable(), findsOneWidget);
        }

        // Filtro multiseleção por Status Usuário (ABER) via MultiSelectFilterDialog e limpeza
        await tester.tap(_filterInkWellFinder('Status Usuário'));
        await tester.pumpAndSettle();
        expect(find.byType(MultiSelectFilterDialog), findsOneWidget);
        await tester.tap(
          find.descendant(
            of: find.byType(MultiSelectFilterDialog),
            matching: find.widgetWithText(CheckboxListTile, 'ABER'),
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
        expect(find.text('2 de 2 ordens (4 total)'), findsOneWidget);

        await tester.tap(find.text('Limpar filtros'));
        await tester.pumpAndSettle();
        expect(find.text('4 de 4 ordens (4 total)'), findsOneWidget);

        // Busca sem resultado -> estado vazio + Limpar filtros limpa o TextField
        await tester.enterText(find.byType(TextField), 'NAO-EXISTE-999');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Nenhuma ordem encontrada'), findsOneWidget);

        await tester.tap(find.text('Limpar filtros').first);
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller?.text,
          isEmpty,
        );
        expect(find.text('4 de 4 ordens (4 total)'), findsOneWidget);

        // Preserva opções marcadas antes da busca e retorna conjunto exato de IDs
        await tester.tap(
          find.descendant(
            of: find.byType(DataTable),
            matching: find.text('40001001'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('1 ordem(ns) selecionada(s)'), findsOneWidget);
        expect(find.text('Adicionar (1)'), findsOneWidget);

        // Busca oculta ord-1 mas mantém sua seleção; marca ord-3 durante a busca
        await tester.enterText(find.byType(TextField), '40001003');
        await tester.pumpAndSettle();
        expect(find.text('1 de 1 ordens (4 total)'), findsOneWidget);
        expect(find.text('1 ordem(ns) selecionada(s)'), findsOneWidget);

        await tester.tap(
          find.descendant(
            of: find.byType(DataTable),
            matching: find.text('40001003'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('2 ordem(ns) selecionada(s)'), findsOneWidget);
        expect(find.text('Adicionar (2)'), findsOneWidget);

        // Limpa busca e confirma estado selecionado na tabela (ord-1 e ord-3)
        await tester.tap(find.byTooltip('Limpar busca'));
        await tester.pumpAndSettle();
        final updatedTable = tester.widget<DataTable>(find.byType(DataTable));
        expect(updatedTable.rows[0].selected, isTrue);
        expect(updatedTable.rows[1].selected, isFalse);
        expect(updatedTable.rows[2].selected, isTrue);
        expect(updatedTable.rows[3].selected, isFalse);

        final enabledAddFinder = find.ancestor(
          of: find.text('Adicionar (2)'),
          matching: find.bySubtype<ElevatedButton>(),
        );
        final enabledAddBtn = tester.widget<ElevatedButton>(enabledAddFinder);
        expect(enabledAddBtn.onPressed, isNotNull);
        final enabledBg = enabledAddBtn.style!.backgroundColor!.resolve({})!;
        final enabledFg = enabledAddBtn.style!.foregroundColor!.resolve({})!;
        expect(_contrastRatio(enabledFg, enabledBg), greaterThanOrEqualTo(4.5));

        await tester.tap(find.text('Adicionar (2)'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(result, isNotNull);
        expect(result!.map((o) => o.id).toList(), equals(['ord-1', 'ord-3']));
        expect(
          result!.map((o) => o.ordem).toList(),
          equals(['40001001', '40001003']),
        );
      },
    );

    testWidgets(
      'Teclado desktop (autofocus, Tab, Escape) fecha o modal retornando null sem exceções',
      (tester) async {
        final ordens = _buildFakeOrdens();
        List<Ordem>? result = const [];

        await _openSelectorDialog(
          tester,
          viewportSize: const Size(1440, 900),
          theme: TaskFlowTheme.light(),
          ordens: ordens,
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
        expect(find.byType(OrdemSelectionDialog), findsNothing);
        expect(result, isNull);
      },
    );

    for (final scenario in const [
      (size: Size(360, 800), scale: 1.6, label: '360x800/160%'),
      (size: Size(320, 640), scale: 2.0, label: '320x640/200%'),
    ]) {
      testWidgets(
        '${scenario.label}: dados longos, busca sem overflow, 5 filtros, checkbox, seleção preservada antes da busca, alternância de modo e retorno exato',
        (tester) async {
          final ordens = _buildFakeOrdens();
          List<Ordem>? result;

          await _openSelectorDialog(
            tester,
            viewportSize: scenario.size,
            textScale: scenario.scale,
            theme: TaskFlowTheme.light(),
            ordens: ordens,
            onResult: (value) => result = value,
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(Card), findsWidgets);
          expect(find.byType(Checkbox), findsWidgets);
          expect(find.text('Adicionar'), findsOneWidget);

          // Garante que a escala de texto não foi suprimida
          final dialogCtx = tester.element(find.byType(OrdemSelectionDialog));
          expect(
            MediaQuery.textScalerOf(dialogCtx).scale(1.0),
            closeTo(scenario.scale, 0.01),
          );

          // Acesso aos 5 filtros (Local, Tipo, Ordem, Sala, Status Usuário) + MultiSelectFilterDialog responsivo
          await tester.ensureVisible(find.text('Mostrar filtros'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Mostrar filtros'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final filterLabel in const [
            'Local',
            'Tipo',
            'Ordem',
            'Sala',
            'Status Usuário',
          ]) {
            await _scrollToFilterAndExpectHitTestable(tester, filterLabel);
          }

          // Abre filtro Local com rolagem real no viewport superior e aplica no seletor global
          final localFilterFinder = await _scrollToFilterAndExpectHitTestable(
            tester,
            'Local',
          );
          await tester.tap(localFilterFinder.hitTestable());
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(MultiSelectFilterDialog), findsOneWidget);

          final lesteOption = find.descendant(
            of: find.byType(MultiSelectFilterDialog),
            matching: find.widgetWithText(CheckboxListTile, 'SE Leste Expansão'),
          );
          await Scrollable.ensureVisible(
            tester.element(lesteOption),
            alignment: 0.5,
          );
          await tester.pumpAndSettle();
          await tester.tap(lesteOption.hitTestable());
          await tester.pumpAndSettle();

          final aplicarLocalFinder = find.descendant(
            of: find.byType(MultiSelectFilterDialog),
            matching: find.text('Aplicar'),
          );
          await tester.ensureVisible(aplicarLocalFinder);
          await tester.pumpAndSettle();
          await tester.tap(aplicarLocalFinder.hitTestable());
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('1 de 1 ordens (4 total)'), findsOneWidget);
          expect(find.text('Ordem: 40001003'), findsOneWidget);
          expect(find.text('Ordem: 40001001'), findsNothing);

          await Scrollable.ensureVisible(
            tester.element(find.text('Limpar filtros')),
            alignment: 0.5,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Limpar filtros').hitTestable());
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('4 de 4 ordens (4 total)'), findsOneWidget);

          // Também valida abertura e aplicação de Status Usuário via rolagem real
          final statusFilterFinder = await _scrollToFilterAndExpectHitTestable(
            tester,
            'Status Usuário',
          );
          await tester.tap(statusFilterFinder.hitTestable());
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(MultiSelectFilterDialog), findsOneWidget);

          final aberOption = find.descendant(
            of: find.byType(MultiSelectFilterDialog),
            matching: find.widgetWithText(CheckboxListTile, 'ABER'),
          );
          await Scrollable.ensureVisible(
            tester.element(aberOption),
            alignment: 0.5,
          );
          await tester.pumpAndSettle();
          await tester.tap(aberOption.hitTestable());
          await tester.pumpAndSettle();

          final aplicarFinder = find.descendant(
            of: find.byType(MultiSelectFilterDialog),
            matching: find.text('Aplicar'),
          );
          await tester.ensureVisible(aplicarFinder);
          await tester.pumpAndSettle();
          await tester.tap(aplicarFinder.hitTestable());
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('2 de 2 ordens (4 total)'), findsOneWidget);

          await Scrollable.ensureVisible(
            tester.element(find.text('Limpar filtros')),
            alignment: 0.5,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Limpar filtros').hitTestable());
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('4 de 4 ordens (4 total)'), findsOneWidget);

          await Scrollable.ensureVisible(
            tester.element(find.text('Ocultar filtros')),
            alignment: 0.5,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Ocultar filtros').hitTestable());
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Marca ord-1 via Checkbox ANTES da busca
          final cb1 = _checkboxForOrdemCard('40001001');
          await tester.ensureVisible(cb1);
          await tester.pumpAndSettle();
          await tester.tap(cb1.hitTestable());
          await tester.pumpAndSettle();
          expect(find.text('1 ordem(ns) selecionada(s)'), findsOneWidget);
          expect(find.text('Adicionar (1)'), findsOneWidget);

          // Busca por outra ordem sem overflow e mantém seleção prévia (ord-1)
          await tester.ensureVisible(find.byType(TextField));
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField), '40001003');
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('1 de 1 ordens (4 total)'), findsOneWidget);
          expect(find.text('1 ordem(ns) selecionada(s)'), findsOneWidget);

          // Marca ord-3 durante a busca
          final cb3 = _checkboxForOrdemCard('40001003');
          await tester.ensureVisible(cb3);
          await tester.pumpAndSettle();
          await tester.tap(cb3.hitTestable());
          await tester.pumpAndSettle();
          expect(find.text('2 ordem(ns) selecionada(s)'), findsOneWidget);
          expect(find.text('Adicionar (2)'), findsOneWidget);

          // Limpa busca pelo ícone clear e verifica alternância de modo (Lista -> Tabela -> Cards)
          await tester.ensureVisible(find.byTooltip('Limpar busca'));
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Limpar busca'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            tester.widget<TextField>(find.byType(TextField)).controller?.text,
            isEmpty,
          );
          expect(find.text('4 de 4 ordens (4 total)'), findsOneWidget);

          await tester.ensureVisible(find.byIcon(Icons.view_list));
          await tester.pumpAndSettle();
          await tester.tap(find.byIcon(Icons.view_list));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(ListTile), findsWidgets);
          expect(find.byType(Checkbox), findsWidgets);
          expect(find.text('2 ordem(ns) selecionada(s)'), findsOneWidget);

          await tester.ensureVisible(find.byIcon(Icons.table_chart));
          await tester.pumpAndSettle();
          await tester.tap(find.byIcon(Icons.table_chart));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(DataTable), findsOneWidget);
          expect(find.text('2 ordem(ns) selecionada(s)'), findsOneWidget);

          // Confirma retorno exato em Adicionar (2)
          final addFinder = find.widgetWithText(ElevatedButton, 'Adicionar (2)');
          await tester.ensureVisible(addFinder);
          await tester.pumpAndSettle();
          await tester.tap(addFinder.hitTestable());
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(OrdemSelectionDialog), findsNothing);
          expect(result, isNotNull);
          expect(result!.map((o) => o.id).toList(), equals(['ord-1', 'ord-3']));
        },
      );

      testWidgets(
        '${scenario.label} com viewInsets.bottom 260: busca sem overflow, acesso aos 5 filtros, seleção antes/depois da busca e alcance + toque em Adicionar (2)',
        (tester) async {
          final ordens = _buildFakeOrdens();
          List<Ordem>? result;

          await _openSelectorDialog(
            tester,
            viewportSize: scenario.size,
            textScale: scenario.scale,
            viewInsetsBottom: 260.0,
            theme: TaskFlowTheme.light(),
            ordens: ordens,
            onResult: (value) => result = value,
          );

          expect(tester.takeException(), isNull);

          // Busca em foco sem encolher fonte
          final editable = tester.widget<EditableText>(find.byType(EditableText));
          expect(editable.focusNode.hasFocus, isTrue);
          expect(
            tester.widget<TextField>(find.byType(TextField)).style?.fontSize,
            equals(14),
          );

          // Acesso aos 5 filtros dentro da área rolável mesmo com viewInsets.bottom 260
          await Scrollable.ensureVisible(
            tester.element(find.text('Mostrar filtros')),
            alignment: 0.5,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Mostrar filtros').hitTestable());
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final filterLabel in const [
            'Local',
            'Tipo',
            'Ordem',
            'Sala',
            'Status Usuário',
          ]) {
            await _scrollToFilterAndExpectHitTestable(tester, filterLabel);
          }

          await Scrollable.ensureVisible(
            tester.element(find.text('Ocultar filtros')),
            alignment: 0.5,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Ocultar filtros').hitTestable());
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Marca ord-1 antes da busca com teclado aberto
          final cb1 = _checkboxForOrdemCard('40001001');
          await tester.ensureVisible(cb1);
          await tester.pumpAndSettle();
          await tester.tap(cb1.hitTestable());
          await tester.pumpAndSettle();
          expect(find.text('Adicionar (1)'), findsOneWidget);

          // Busca por ord-3 com teclado aberto sem overflow e marca ord-3 mantendo ord-1
          await tester.ensureVisible(find.byType(TextField));
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField), '40001003');
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('1 de 1 ordens (4 total)'), findsOneWidget);

          final cb3 = _checkboxForOrdemCard('40001003');
          await tester.ensureVisible(cb3);
          await tester.pumpAndSettle();
          await tester.tap(cb3.hitTestable());
          await tester.pumpAndSettle();

          // Preserva contador, contexto da tarefa e controle 'Mostrar filtros' após busca com teclado
          expect(find.text('2 ordem(ns) selecionada(s)'), findsOneWidget);
          expect(
            find.text('Tarefa: Manutenção Subestação Teresina Norte'),
            findsOneWidget,
          );

          final mostrarFiltrosFinder = find.text('Mostrar filtros');
          final filtersViewportFinder = find
              .ancestor(
                of: mostrarFiltrosFinder,
                matching: find.byType(Scrollable),
              )
              .first;
          final filtersViewportRect = tester.getRect(filtersViewportFinder);
          final mostrarRect = tester.getRect(mostrarFiltrosFinder);
          if (mostrarRect.height <= 48.0) {
            expect(
              mostrarRect.top,
              greaterThanOrEqualTo(filtersViewportRect.top - 0.01),
            );
            expect(
              mostrarRect.bottom,
              lessThanOrEqualTo(filtersViewportRect.bottom + 0.01),
            );
            expect(mostrarFiltrosFinder.hitTestable(), findsOneWidget);
          }

          // Verifica título inteiro sem truncamento e os dois botões completos + hitTestable
          // simultaneamente no mesmo estado (2 itens marcados + viewInsets.bottom 260)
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
          expect(find.byType(OrdemSelectionDialog), findsNothing);
          expect(result, isNotNull);
          expect(result!.map((o) => o.id).toList(), equals(['ord-1', 'ord-3']));
        },
      );

      testWidgets(
        '${scenario.label} com transição viewInsets (0 -> 260): busca sem resultado sem overflow e alcance + toque em Cancelar retornando null',
        (tester) async {
          final ordens = _buildFakeOrdens();
          List<Ordem>? result = const [];

          await _openSelectorDialog(
            tester,
            viewportSize: scenario.size,
            textScale: scenario.scale,
            viewInsetsBottom: 0.0,
            theme: TaskFlowTheme.light(),
            ordens: ordens,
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
          expect(find.byType(OrdemSelectionDialog), findsOneWidget);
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
          expect(find.text('Nenhuma ordem encontrada'), findsOneWidget);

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
          expect(find.byType(OrdemSelectionDialog), findsNothing);
          expect(result, isNull);
        },
      );
    }
  });

  group('OrdemSelectionDialog — Preservação visual e funcional em Escuro e AXIA', () {
    for (final entry in <String, ThemeData>{
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    }.entries) {
      testWidgets(
        '${entry.key}: preserva estilo legado, tabela desktop, seleção antes da busca e retorno exato em 1440px',
        (tester) async {
          final ordens = _buildFakeOrdens();
          List<Ordem>? result;

          await _openSelectorDialog(
            tester,
            viewportSize: const Size(1440, 900),
            theme: entry.value,
            ordens: ordens,
            onResult: (value) => result = value,
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(DataTable), findsOneWidget);
          expect(find.text('Adicionar '), findsOneWidget);

          final aberContainer = tester.widget<Container>(
            find
                .ancestor(
                  of: find.text('ABER').first,
                  matching: find.byType(Container),
                )
                .first,
          );
          expect(
            (aberContainer.decoration as BoxDecoration).color,
            equals(Colors.orange),
          );

          final copyIcon = tester.widget<Icon>(find.byIcon(Icons.copy).first);
          expect(copyIcon.color, equals(Colors.blue));

          // Preserva seleção antes da busca e retorno exato
          await tester.tap(
            find.descendant(
              of: find.byType(DataTable),
              matching: find.text('40001001'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField), '40001003');
          await tester.pumpAndSettle();
          await tester.tap(
            find.descendant(
              of: find.byType(DataTable),
              matching: find.text('40001003'),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Adicionar (2)'), findsOneWidget);

          await tester.tap(find.text('Adicionar (2)'));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(result, isNotNull);
          expect(result!.map((o) => o.id).toList(), equals(['ord-1', 'ord-3']));
        },
      );
    }
  });
}
