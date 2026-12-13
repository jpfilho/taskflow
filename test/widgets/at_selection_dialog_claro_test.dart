import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/at.dart';
import 'package:task2026/widgets/at_selection_dialog.dart';

double _wcagContrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final brightest = math.max(l1, l2);
  final darkest = math.min(l1, l2);
  return (brightest + 0.05) / (darkest + 0.05);
}

List<AT> _buildFixtureATs({int count = 60}) {
  const statuses = <String>['ABER LIB.', 'CAPC', 'PREP ENCE', 'CRI.'];
  const statusUsuarios = <String>['CONC', 'CRSI', 'PLAN', 'LIBR'];
  final items = <AT>[
    AT(
      id: 'at-001',
      autorzTrab: 'AT-2026-0001-LONGA-MANUTENCAO-230KV',
      edificacao: 'H-S-STSD — EDIFICAÇÃO PRINCIPAL SUBESTAÇÃO TERESINA NORTE',
      local: 'SUBESTAÇÃO TERESINA NORTE 230/69KV',
      localInstalacao: 'H-S-STSD-RB5T01-BARRAMENTO-PRINCIPAL-230KV-SETOR-A',
      textoBreve:
          'Autorização de trabalho para manutenção preventiva completa no '
          'transformador de potência 05T2 com bloqueio elétrico e ensaios',
      dataInicio: DateTime(2026, 12, 10),
      dataFim: DateTime(2026, 12, 18),
      statusUsuario: 'LIBR — LIBERADA OPERAÇÃO REGIONAL',
      statusSistema: 'ABER LIB.',
      cntrTrab: 'MNSE.FTZ-EQUIPE-PESADA-230KV',
      cen: 'HL8C-REGIONAL-NORTE',
      si: 'SI-2026-0098745',
    ),
    AT(
      id: 'at-002',
      autorzTrab: 'AT-2026-0002-CAPC-PROTECAO',
      edificacao: 'H-S-STSD — CASA DE COMANDO E RELÉS',
      local: 'SUBESTAÇÃO TERESINA NORTE 230/69KV',
      localInstalacao: 'H-S-STSD-PAINEL-PROTECAO-LINHA-02',
      textoBreve:
          'Inspeção e calibração de relés diferenciais e ensaio de disparo',
      dataInicio: DateTime(2026, 12, 11),
      dataFim: DateTime(2026, 12, 14),
      statusUsuario: 'CRSI',
      statusSistema: 'CAPC',
      cntrTrab: 'MNSE.PROT',
      cen: 'HL8C',
      si: 'SI-2026-0098746',
    ),
    AT(
      id: 'at-003',
      autorzTrab: 'AT-2026-0003-PREP-BARRAMENTO-PIRIPIRI',
      edificacao: 'H-S-SPIRI — PÁTIO DE MANOBRAS 230KV SETOR SUL',
      local: 'SUBESTAÇÃO PIRIPIRI II',
      localInstalacao: 'H-S-SPIRI-SECCIONADORA-29T1-LONGO-IDENTIFICADOR',
      textoBreve:
          'Substituição de isoladores de pedestal e revisão de comando motorizado',
      dataInicio: DateTime(2026, 12, 12),
      dataFim: DateTime(2026, 12, 20),
      statusUsuario: 'PLAN',
      statusSistema: 'PREP ENCE',
      cntrTrab: 'MNSE.LT230',
      cen: 'HL9D',
      si: 'SI-2026-0098747',
    ),
    AT(
      id: 'at-004',
      autorzTrab: 'AT-2026-0004-CRI-DISJUNTOR',
      edificacao: 'H-S-SBES — PÁTIO 69KV',
      local: 'SUBESTAÇÃO BOA ESPERANÇA',
      localInstalacao: 'H-S-SBES-DJ04-ALIMENTADOR',
      textoBreve: 'Ensaio de resistência de contato e tempo de abertura',
      dataInicio: DateTime(2026, 12, 13),
      dataFim: null,
      statusUsuario: 'CONC',
      statusSistema: 'CRI.',
      cntrTrab: 'MNSE.FTZ',
      cen: 'HL8C',
      si: null,
    ),
  ];

  for (var i = 5; i <= count; i++) {
    final code = i.toString().padLeft(4, '0');
    items.add(
      AT(
        id: 'at-$code',
        autorzTrab: 'AT-2026-$code',
        edificacao: 'H-S-SE$code',
        local: i.isEven
            ? 'SUBESTAÇÃO TERESINA NORTE 230/69KV'
            : 'SUBESTAÇÃO PIRIPIRI II',
        localInstalacao: 'H-S-SE$code-EQUIPAMENTO-$code',
        textoBreve: 'Atividade fictícia de manutenção programada item $code',
        dataInicio: DateTime(2026, 12, (i % 20) + 1),
        dataFim: DateTime(2026, 12, (i % 20) + 5),
        statusUsuario: statusUsuarios[i % statusUsuarios.length],
        statusSistema: statuses[i % statuses.length],
        cntrTrab: 'MNSE.FTZ',
        cen: 'HL8C',
      ),
    );
  }
  return items.take(count).toList();
}

Finder _modalFinder() => find.byType(ATSelectionDialog);

Finder _inModal(Finder matching) =>
    find.descendant(of: _modalFinder(), matching: matching);

Finder _modalCancelButtonFinder() =>
    _inModal(find.widgetWithText(OutlinedButton, 'Cancelar'));

Finder _modalAddButtonFinder() => _inModal(
  find.byWidgetPredicate(
    (w) =>
        w is ElevatedButton &&
        w.child is Text &&
        ((w.child! as Text).data ?? '').startsWith('Adicionar'),
  ),
);

Finder _modalFilterInkWellFinder(String label) {
  final decoratorFinder = _inModal(
    find.byWidgetPredicate(
      (w) => w is InputDecorator && w.decoration.labelText == label,
    ),
  );
  return find.ancestor(
    of: decoratorFinder,
    matching: find.byType(InkWell),
  );
}

Finder _modalViewButtonInkWellFinder(IconData icon) {
  return find.ancestor(
    of: _inModal(find.byIcon(icon)),
    matching: find.byType(InkWell),
  );
}

Future<List<List<AT>?>> _openATSelectionDialog(
  WidgetTester tester, {
  required Size viewportSize,
  required List<AT> ats,
  ThemeData? theme,
  double textScale = 1.0,
  EdgeInsets viewInsets = EdgeInsets.zero,
  String title = 'Selecionar AT',
  String? taskTarefa =
      'TSD: Manutenção preventiva completa no transformador 05T2 230/69kV',
  String? taskLocal,
}) async {
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final results = <List<AT>?>[];

  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? TaskFlowTheme.light(),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: TextScaler.linear(textScale),
            viewInsets: viewInsets,
          ),
          child: child!,
        );
      },
      home: Scaffold(
        body: Builder(
          builder: (ctx) => Center(
            child: ElevatedButton(
              onPressed: () async {
                final selected = await showDialog<List<AT>>(
                  context: ctx,
                  builder: (_) => ATSelectionDialog(
                    ats: ats,
                    title: title,
                    taskTarefa: taskTarefa,
                    taskLocal: taskLocal,
                  ),
                );
                results.add(selected);
              },
              child: const Text('Adicionar AT'),
            ),
          ),
        ),
      ),
    ),
  );

  await tester.tap(find.text('Adicionar AT'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  return results;
}

Future<void> _tapScrollableModalControl(
  WidgetTester tester,
  Finder finder, {
  bool settle = true,
}) async {
  expect(finder, findsOneWidget);
  await Scrollable.ensureVisible(
    tester.element(finder),
    alignment: 0.25,
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 150));
  }
  final hitTarget = finder.hitTestable();
  expect(hitTarget, findsOneWidget);
  await tester.tap(hitTarget);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Future<void> _selectATCard(
  WidgetTester tester,
  String autorzTrab,
) async {
  final listViewFinder = _inModal(find.byType(ListView));
  expect(listViewFinder, findsOneWidget);
  final cardsScrollable = find.descendant(
    of: listViewFinder,
    matching: find.byType(Scrollable),
  );
  final titleFinder = find.descendant(
    of: listViewFinder,
    matching: find.text('AT: $autorzTrab'),
  );

  if (titleFinder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      titleFinder,
      180.0,
      scrollable: cardsScrollable,
    );
    await tester.pumpAndSettle();
  }

  expect(titleFinder, findsOneWidget);
  await Scrollable.ensureVisible(
    tester.element(titleFinder),
    alignment: 0.25,
  );
  await tester.pumpAndSettle();

  // Confirma que o alvo clicável pertence ao Card/InkWell da AT correta
  final cardFinder = find.ancestor(
    of: titleFinder,
    matching: find.byType(Card),
  );
  expect(cardFinder, findsOneWidget);
  final cardInkWell = find.ancestor(
    of: titleFinder,
    matching: find.byType(InkWell),
  );
  expect(cardInkWell, findsWidgets);

  final hitTarget = titleFinder.hitTestable();
  expect(
    hitTarget,
    findsOneWidget,
    reason:
        'Cartão da AT "$autorzTrab" deve estar visível e hit-testável na lista do modal',
  );
  await tester.tap(hitTarget);
  await tester.pumpAndSettle();
}

Finder _statusBadgeTextFinder(String status) {
  return _inModal(
    find.byWidgetPredicate(
      (widget) =>
          widget is Text &&
          widget.data == status &&
          widget.style?.fontWeight == FontWeight.bold,
    ),
  );
}

void _expectStatusBadgeContrastAtLeast(
  WidgetTester tester,
  String status,
  double minRatio,
) {
  final textFinder = _statusBadgeTextFinder(status);
  expect(
    textFinder,
    findsWidgets,
    reason: 'Badge de status "$status" deve estar renderizado',
  );
  final textWidget = tester.widget<Text>(textFinder.first);
  final fg = textWidget.style?.color;
  expect(fg, isNotNull, reason: 'Cor do texto do badge "$status" ausente');

  final containerFinder = find.ancestor(
    of: textFinder.first,
    matching: find.byWidgetPredicate((widget) {
      if (widget is! Container) return false;
      final decoration = widget.decoration;
      return decoration is BoxDecoration && decoration.color != null;
    }),
  );
  expect(containerFinder, findsWidgets);
  final bg =
      (tester.widget<Container>(containerFinder.first).decoration!
              as BoxDecoration)
          .color!;
  final ctx = tester.element(textFinder.first);
  final surface = ctx.tfColors.surface;
  final renderedBg = Color.alphaBlend(bg, surface);
  final renderedFg = Color.alphaBlend(fg!, renderedBg);
  final ratio = _wcagContrastRatio(renderedFg, renderedBg);

  expect(
    ratio,
    greaterThanOrEqualTo(minRatio),
    reason:
        'Contraste insuficiente no badge "$status" (fg=$renderedFg, bg=$renderedBg, ratio=$ratio)',
  );
}

void main() {
  group('UI-SHARED-006.05 — ATSelectionDialog (Tema Claro)', () {
    testWidgets(
      'Desktop 1440x900 (1,0x): preserva 10 colunas/ordem, densidade, contraste Claro, progresso da lista (50+ -> 60), estado misto com 2 marcados e retorno exato',
      (tester) async {
        final ats = _buildFixtureATs(count: 60);
        final results = await _openATSelectionDialog(
          tester,
          viewportSize: const Size(1440, 900),
          textScale: 1.0,
          ats: ats,
          taskLocal: 'TERESINA NORTE',
        );

        expect(tester.takeException(), isNull);
        expect(_inModal(find.text('Selecionar AT')), findsOneWidget);
        expect(_inModal(find.byType(DataTable)), findsOneWidget);

        // Pré-filtro por taskLocal aplicado na abertura real
        expect(_inModal(find.text('Limpar filtros')), findsOneWidget);

        // Preserva todas as 10 colunas na ordem exata e densidade desktop
        final table = tester.widget<DataTable>(_inModal(find.byType(DataTable)));
        final columnLabels = table.columns
            .map((c) => (c.label as Text).data)
            .toList();
        expect(
          columnLabels,
          equals(const <String>[
            'Status',
            'Local',
            'AT',
            'Tipo',
            'Texto Breve',
            'Edificação',
            'Data Início',
            'Data Fim',
            'Status Usuário',
            'Centro Trabalho',
          ]),
        );
        expect(table.headingRowHeight, equals(38));
        expect(table.dataRowMinHeight, equals(34));
        expect(table.dataRowMaxHeight, equals(44));
        expect(table.columnSpacing, equals(18));
        expect(table.horizontalMargin, equals(12));

        // Rodapé em linha única no desktop 1440px normal (restrito ao modal)
        final cancelFinder = _modalCancelButtonFinder();
        final addFinder = _modalAddButtonFinder();
        expect(cancelFinder, findsOneWidget);
        expect(addFinder, findsOneWidget);
        final cancelRect = tester.getRect(cancelFinder);
        final addRect = tester.getRect(addFinder);
        expect(
          (cancelRect.center.dy - addRect.center.dy).abs(),
          lessThan(2.0),
        );
        expect(cancelRect.right, lessThan(addRect.left));

        // Limpar filtros expõe paginação/progresso da lista (50+ de 60) sem overflow na tabela
        await tester.tap(_inModal(find.text('Limpar filtros')).hitTestable());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        expect(tester.takeException(), isNull);
        expect(_inModal(find.text('50+ de 60 ats (60 total)')), findsOneWidget);
        expect(_inModal(find.byType(CircularProgressIndicator)), findsOneWidget);

        // Contraste WCAG AA (>= 4,5:1) nos badges ABER, CAPC e neutro + ícone de cópia no Claro
        _expectStatusBadgeContrastAtLeast(tester, 'ABER LIB.', 4.5);
        _expectStatusBadgeContrastAtLeast(tester, 'CAPC', 4.5);
        _expectStatusBadgeContrastAtLeast(tester, 'PREP ENCE', 4.5);

        final copyIcon =
            tester.widget<Icon>(_inModal(find.byIcon(Icons.copy)).first);
        final ctx = tester.element(_modalFinder());
        expect(copyIcon.color, equals(ctx.tfColors.primary));
        expect(
          _wcagContrastRatio(copyIcon.color!, ctx.tfColors.surface),
          greaterThanOrEqualTo(4.5),
        );

        // Rolagem real dispara carregamento da próxima página (progresso da lista 50+ -> 60)
        final verticalScrollFinder = _inModal(
          find.byWidgetPredicate(
            (w) =>
                w is SingleChildScrollView &&
                w.scrollDirection == Axis.vertical &&
                w.controller != null,
          ),
        );
        expect(verticalScrollFinder, findsOneWidget);
        final scrollController =
            tester.widget<SingleChildScrollView>(verticalScrollFinder).controller!;
        await tester.drag(verticalScrollFinder, const Offset(0, -900));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.drag(verticalScrollFinder, const Offset(0, -900));
        await tester.pump(const Duration(milliseconds: 150));
        if (_inModal(find.text('60 de 60 ats (60 total)')).evaluate().isEmpty) {
          scrollController.jumpTo(scrollController.position.maxScrollExtent);
          await tester.pump(const Duration(milliseconds: 150));
        }
        expect(tester.takeException(), isNull);
        expect(_inModal(find.text('60 de 60 ats (60 total)')), findsOneWidget);
        expect(_inModal(find.byType(CircularProgressIndicator)), findsNothing);

        // Volta ao topo para selecionar estado misto com 2 ATs marcadas
        scrollController.jumpTo(0);
        await tester.pumpAndSettle();

        await tester.tap(_inModal(find.text(ats[0].autorzTrab)).hitTestable());
        await tester.pumpAndSettle();
        await tester.tap(_inModal(find.text(ats[2].autorzTrab)).hitTestable());
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(_inModal(find.text('2 at(ns) selecionada(s)')), findsOneWidget);
        expect(_inModal(find.text('Adicionar (2)')), findsOneWidget);

        // Confirmação retorna exatamente as 2 ATs selecionadas
        await tester.tap(_modalAddButtonFinder().hitTestable());
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(_modalFinder(), findsNothing);
        expect(results, hasLength(1));
        expect(results.single, isNotNull);
        expect(
          results.single!.map((a) => a.id).toList(),
          equals(<String>[ats[0].id, ats[2].id]),
        );
        expect(
          results.single!.map((a) => a.autorzTrab).toList(),
          equals(<String>[ats[0].autorzTrab, ats[2].autorzTrab]),
        );
      },
    );

    testWidgets(
      'Mobile 360x800 com escala 1,6x: dados longos, contraste WCAG AA, filtros, estado misto com 2 marcados, modos cards/list/table e retorno exato sem overflow',
      (tester) async {
        final ats = _buildFixtureATs(count: 8);
        final results = await _openATSelectionDialog(
          tester,
          viewportSize: const Size(360, 800),
          textScale: 1.6,
          ats: ats,
        );

        expect(tester.takeException(), isNull);
        expect(_inModal(find.text('Selecionar AT')), findsOneWidget);
        expect(_inModal(find.text('8 de 8 ats (8 total)')), findsOneWidget);

        // Garante que a escala 1,6x não foi suprimida
        final dialogCtx = tester.element(_modalFinder());
        expect(
          MediaQuery.textScalerOf(dialogCtx).scale(1.0),
          closeTo(1.6, 0.01),
        );

        // Contraste WCAG AA nos badges de status visíveis em Cards no Tema Claro
        _expectStatusBadgeContrastAtLeast(tester, 'ABER LIB.', 4.5);

        // Filtro por texto + limpeza limpa o campo e restaura contagem
        final searchField = _inModal(find.byType(TextField));
        await tester.enterText(searchField, 'PIRIPIRI');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          _inModal(find.textContaining('AT: AT-2026-0003-PREP-BARRAMENTO-PIRIPIRI')),
          findsOneWidget,
        );
        expect(
          _inModal(find.textContaining('AT: AT-2026-0001-LONGA-MANUTENCAO-230KV')),
          findsNothing,
        );

        // Limpa busca pelo botão clear
        await tester.tap(
          find.descendant(of: searchField, matching: find.byIcon(Icons.clear)).hitTestable(),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(_inModal(find.text('8 de 8 ats (8 total)')), findsOneWidget);
        final searchWidget = tester.widget<TextField>(searchField);
        expect(searchWidget.controller?.text, isEmpty);

        // Filtro multi-seleção Status via diálogo real (alvo InkWell do InputDecorator, não o labelText sob IgnorePointer)
        await _tapScrollableModalControl(
          tester,
          _modalFilterInkWellFinder('Status'),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Selecionar Status'), findsOneWidget);

        final alertDialogFinder = find.byType(AlertDialog);
        final capcOption = find.descendant(
          of: alertDialogFinder,
          matching: find.widgetWithText(CheckboxListTile, 'CAPC'),
        );
        expect(capcOption, findsOneWidget);
        await Scrollable.ensureVisible(
          tester.element(capcOption),
          alignment: 0.25,
        );
        await tester.pumpAndSettle();
        await tester.tap(capcOption.hitTestable());
        await tester.pumpAndSettle();

        final aplicarBtn = find.descendant(
          of: alertDialogFinder,
          matching: find.widgetWithText(TextButton, 'Aplicar'),
        );
        expect(aplicarBtn.hitTestable(), findsOneWidget);
        await tester.tap(aplicarBtn.hitTestable());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          _inModal(find.textContaining('AT: AT-2026-0002-CAPC-PROTECAO')),
          findsOneWidget,
        );
        expect(
          _inModal(find.textContaining('AT: AT-2026-0001-LONGA-MANUTENCAO-230KV')),
          findsNothing,
        );

        // Limpar filtros restaura lista completa
        await _tapScrollableModalControl(
          tester,
          _inModal(find.widgetWithText(TextButton, 'Limpar filtros')),
        );
        expect(tester.takeException(), isNull);
        expect(_inModal(find.text('8 de 8 ats (8 total)')), findsOneWidget);

        // Estado misto com 2 ATs marcadas em Cards (Scrollable.ensureVisible alignment 0.25)
        await _selectATCard(tester, ats[0].autorzTrab);
        expect(_inModal(find.text('1 at(ns) selecionada(s)')), findsOneWidget);

        await _selectATCard(tester, ats[1].autorzTrab);

        expect(tester.takeException(), isNull);
        expect(_inModal(find.text('2 at(ns) selecionada(s)')), findsOneWidget);
        expect(_inModal(find.text('Adicionar (2)')), findsOneWidget);
        expect(_inModal(find.byIcon(Icons.check_circle)), findsWidgets);

        // Verifica que rodapé permanece dentro da largura 360px
        final cancelRect = tester.getRect(_modalCancelButtonFinder());
        final addRect = tester.getRect(_modalAddButtonFinder());
        expect(cancelRect.right, lessThanOrEqualTo(360.0));
        expect(addRect.right, lessThanOrEqualTo(360.0));

        // Alterna para Lista e Tabela com 1,6x preservando seleção sem overflow
        await _tapScrollableModalControl(
          tester,
          _modalViewButtonInkWellFinder(Icons.view_list),
        );
        expect(tester.takeException(), isNull);
        expect(_inModal(find.byType(ListTile)), findsWidgets);
        expect(_inModal(find.text('2 at(ns) selecionada(s)')), findsOneWidget);

        await _tapScrollableModalControl(
          tester,
          _modalViewButtonInkWellFinder(Icons.table_chart),
        );
        expect(tester.takeException(), isNull);
        expect(_inModal(find.byType(DataTable)), findsOneWidget);
        expect(_inModal(find.text('2 at(ns) selecionada(s)')), findsOneWidget);

        // Confirmação retorna exatamente as 2 ATs
        final addBtnFinder = _modalAddButtonFinder().hitTestable();
        expect(addBtnFinder, findsOneWidget);
        await tester.tap(addBtnFinder);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(_modalFinder(), findsNothing);
        expect(results, hasLength(1));
        expect(
          results.single!.map((a) => a.id).toList(),
          equals(<String>[ats[0].id, ats[1].id]),
        );
      },
    );

    testWidgets(
      'Mobile 390x844 com escala 1,6x e teclado ativo: estado vazio, progresso 50+, seleção mista e Cancelar retornando null sem overflow',
      (tester) async {
        final ats = _buildFixtureATs(count: 55);
        final results = await _openATSelectionDialog(
          tester,
          viewportSize: const Size(390, 844),
          textScale: 1.6,
          viewInsets: const EdgeInsets.only(bottom: 300),
          ats: ats,
        );

        expect(tester.takeException(), isNull);
        expect(_inModal(find.text('Selecionar AT')), findsOneWidget);

        // Rodapé permanece visível acima do teclado (844 - 300 = 544px)
        final cancelFinder = _modalCancelButtonFinder();
        expect(cancelFinder.hitTestable(), findsOneWidget);
        final cancelRect = tester.getRect(cancelFinder);
        expect(cancelRect.bottom, lessThanOrEqualTo(544.0));
        expect(cancelRect.right, lessThanOrEqualTo(390.0));

        // Busca sem resultados com teclado ativo não causa overflow no estado vazio
        final searchField = _inModal(find.byType(TextField));
        await tester.enterText(searchField, 'INEXISTENTE-XYZ-999');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(_inModal(find.text('Nenhuma at encontrada')), findsOneWidget);

        // Limpa filtros pelo estado vazio e restaura progresso 50+ de 55
        final clearFromEmpty =
            _inModal(find.widgetWithText(TextButton, 'Limpar filtros')).last;
        await _tapScrollableModalControl(
          tester,
          clearFromEmpty,
          settle: false,
        );
        expect(tester.takeException(), isNull);
        expect(_inModal(find.text('50+ de 55 ats (55 total)')), findsOneWidget);

        // Marca 2 ATs usando filtro de busca enquanto o teclado segue aberto
        await tester.enterText(searchField, 'AT-2026-0001');
        await tester.pumpAndSettle();
        await _selectATCard(tester, ats[0].autorzTrab);
        expect(_inModal(find.text('1 at(ns) selecionada(s)')), findsOneWidget);

        await tester.enterText(searchField, 'AT-2026-0003');
        await tester.pumpAndSettle();
        await _selectATCard(tester, ats[2].autorzTrab);

        expect(tester.takeException(), isNull);
        expect(_inModal(find.text('2 at(ns) selecionada(s)')), findsOneWidget);
        expect(_inModal(find.text('Adicionar (2)')), findsOneWidget);

        // Cancelar fecha o modal e retorna null
        expect(cancelFinder.hitTestable(), findsOneWidget);
        await tester.tap(cancelFinder.hitTestable());
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(_modalFinder(), findsNothing);
        expect(results, hasLength(1));
        expect(results.single, isNull);
      },
    );

    testWidgets(
      'Mobile 360x800 com escala 1,6x e teclado ativo: seleção mista de 2 ATs e retorno exato sem overflow',
      (tester) async {
        final ats = _buildFixtureATs(count: 6);
        final results = await _openATSelectionDialog(
          tester,
          viewportSize: const Size(360, 800),
          textScale: 1.6,
          viewInsets: const EdgeInsets.only(bottom: 300),
          ats: ats,
        );

        expect(tester.takeException(), isNull);

        final searchField = _inModal(find.byType(TextField));
        await tester.enterText(searchField, 'AT-2026-0002');
        await tester.pumpAndSettle();
        await _selectATCard(tester, ats[1].autorzTrab);
        expect(_inModal(find.text('1 at(ns) selecionada(s)')), findsOneWidget);

        await tester.enterText(searchField, 'AT-2026-0004');
        await tester.pumpAndSettle();
        await _selectATCard(tester, ats[3].autorzTrab);

        expect(tester.takeException(), isNull);
        expect(_inModal(find.text('2 at(ns) selecionada(s)')), findsOneWidget);

        final addFinder = _modalAddButtonFinder();
        expect(addFinder.hitTestable(), findsOneWidget);
        final addRect = tester.getRect(addFinder);
        expect(addRect.bottom, lessThanOrEqualTo(500.0));
        expect(addRect.right, lessThanOrEqualTo(360.0));

        await tester.tap(addFinder.hitTestable());
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(_modalFinder(), findsNothing);
        expect(results, hasLength(1));
        expect(
          results.single!.map((a) => a.id).toList(),
          equals(<String>[ats[1].id, ats[3].id]),
        );
      },
    );

    for (final entry in <String, ThemeData>{
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    }.entries) {
      testWidgets(
        'Tema ${entry.key} permanece visual e funcionalmente inalterado no desktop 1440x900',
        (tester) async {
          final ats = _buildFixtureATs(count: 6);
          final results = await _openATSelectionDialog(
            tester,
            viewportSize: const Size(1440, 900),
            textScale: 1.0,
            theme: entry.value,
            ats: ats,
          );

          expect(tester.takeException(), isNull);
          expect(_inModal(find.byType(DataTable)), findsOneWidget);

          // Preserva exatamente o comportamento visual original (sem override do tema Claro)
          final aberBadgeText =
              tester.widget<Text>(_statusBadgeTextFinder('ABER LIB.').first);
          expect(aberBadgeText.style?.color, equals(Colors.white));
          final aberContainer = tester.widget<Container>(
            find
                .ancestor(
                  of: _statusBadgeTextFinder('ABER LIB.').first,
                  matching: find.byWidgetPredicate(
                    (w) =>
                        w is Container &&
                        w.decoration is BoxDecoration &&
                        (w.decoration! as BoxDecoration).color != null,
                  ),
                )
                .first,
          );
          expect(
            (aberContainer.decoration! as BoxDecoration).color,
            equals(Colors.orange),
          );

          final copyIcon =
              tester.widget<Icon>(_inModal(find.byIcon(Icons.copy)).first);
          expect(copyIcon.color, equals(Colors.blue));

          // Fluxo funcional idêntico: marca 2 ATs e confirma retorno exato
          await tester.tap(_inModal(find.text(ats[0].autorzTrab)).hitTestable());
          await tester.pumpAndSettle();
          await tester.tap(_inModal(find.text(ats[1].autorzTrab)).hitTestable());
          await tester.pumpAndSettle();
          expect(_inModal(find.text('2 at(ns) selecionada(s)')), findsOneWidget);

          await tester.tap(_modalAddButtonFinder().hitTestable());
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(_modalFinder(), findsNothing);
          expect(results, hasLength(1));
          expect(
            results.single!.map((a) => a.id).toList(),
            equals(<String>[ats[0].id, ats[1].id]),
          );
        },
      );
    }
  });
}
