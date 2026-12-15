import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/widgets/ordem_calendar_view.dart';
import '../helpers/real_font_loader.dart';

ThemeData _withRealFonts(ThemeData base) => base.copyWith(
      textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
      primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'Roboto'),
    );

List<Ordem> _fixtureOrdens(DateTime month) {
  final y = month.year;
  final m = month.month;
  return [
    // Dia 15: 5 ordens (>3) para validar contagem legível, sinais de status e acesso às 5 ordens
    Ordem(
      id: 'o-1',
      ordem: '400100001',
      tipo: 'YPM1',
      textoBreve:
          'Manutenção preventiva completa com ensaio dielétrico e inspeção termográfica do transformador 05T2 em pátio 230kV',
      local: 'TSD',
      localInstalacao: 'SE-TSD-230-05T2',
      tolerancia: DateTime(y, m, 15),
      statusSistema: 'ABER',
    ),
    Ordem(
      id: 'o-2',
      ordem: '400100002',
      tipo: 'YPM2',
      textoBreve: 'Substituição de buchas 230kV bay T2',
      local: 'TSD',
      tolerancia: DateTime(y, m, 15),
      statusSistema: 'CAPC',
    ),
    Ordem(
      id: 'o-3',
      ordem: '400100003',
      tipo: 'YPM1',
      textoBreve: 'Reaperto de conexões seccionadora 29E1',
      local: 'THE',
      tolerancia: DateTime(y, m, 15),
      statusSistema: 'DMNV',
    ),
    Ordem(
      id: 'o-4',
      ordem: '400100004',
      tipo: 'YPM3',
      textoBreve: 'Calibração proteção diferencial 87T',
      local: 'TSA',
      tolerancia: DateTime(y, m, 15),
      statusSistema: 'SCDM',
    ),
    Ordem(
      id: 'o-5',
      ordem: '400100005',
      tipo: 'YPM1',
      textoBreve: 'Inspeção de relé Buchholz',
      local: 'IMP',
      tolerancia: DateTime(y, m, 15),
      statusSistema: 'ERRD',
    ),
    // Última semana (dia 31 em agosto/2026 — 6ª linha)
    Ordem(
      id: 'o-6',
      ordem: '400100031',
      tipo: 'YPM2',
      textoBreve: 'Ordem na última semana (dia 31)',
      local: 'TSD',
      tolerancia: DateTime(y, m, 31),
      statusSistema: 'CAPC',
    ),
    // Ordem SEM tolerância — não deve aparecer no calendário
    Ordem(
      id: 'o-sem-tol',
      ordem: '400999999',
      tipo: 'YPM1',
      textoBreve: 'Ordem sem data de tolerância',
      local: 'THE',
      tolerancia: null,
      statusSistema: 'ABER',
    ),
    // Ordem com inicioBase/fimBase em 12/08, mas tolerância em 10/09 (agrupamento estrito por tolerância)
    Ordem(
      id: 'o-prox-mes',
      ordem: '400200010',
      tipo: 'YPM2',
      textoBreve: 'Inspeção mensal programada para setembro',
      local: 'TSA',
      inicioBase: DateTime(y, m, 12),
      fimBase: DateTime(y, m, 12),
      tolerancia: DateTime(y, m + 1, 10),
      statusSistema: 'SCDM',
    ),
    // Ordem no mês anterior (20/07) para validar navegação regressiva
    Ordem(
      id: 'o-mes-ant',
      ordem: '400070020',
      tipo: 'YPM1',
      textoBreve: 'Inspeção pendente de julho',
      local: 'IMP',
      tolerancia: DateTime(y, m - 1, 20),
      statusSistema: 'ABER',
    ),
  ];
}

Future<void> _navigateToMonth(WidgetTester tester, DateTime targetMonth) async {
  final now = DateTime.now();
  final diffMonths =
      (targetMonth.year - now.year) * 12 + (targetMonth.month - now.month);
  final navIcon = diffMonths >= 0 ? Icons.chevron_right : Icons.chevron_left;
  for (var i = 0; i < diffMonths.abs(); i++) {
    await tester.tap(find.byIcon(navIcon));
    await tester.pumpAndSettle();
  }
}

void _assertDay31WholeCellInsideGrid(
  WidgetTester tester, {
  required double viewportWidth,
  required double viewportHeight,
}) {
  final gridRect = tester.getRect(find.byType(GridView));
  final day31CellRect = tester.getRect(
    find.ancestor(of: find.text('31'), matching: find.byType(InkWell)).first,
  );
  expect(
    day31CellRect.top,
    greaterThanOrEqualTo(gridRect.top - 0.5),
    reason:
        'Topo da célula do dia 31 fora da GridView: cell=${day31CellRect.top} grid=${gridRect.top}',
  );
  expect(
    day31CellRect.bottom,
    lessThanOrEqualTo(gridRect.bottom + 0.5),
    reason:
        'Base da célula do dia 31 extrapolou a GridView: cell=${day31CellRect.bottom} grid=${gridRect.bottom}',
  );
  expect(day31CellRect.bottom, lessThanOrEqualTo(viewportHeight + 0.5));
  expect(day31CellRect.right, lessThanOrEqualTo(viewportWidth + 0.5));
}

void _assertSheetHasNoHorizontalScrollOrOverflow(
  WidgetTester tester, {
  required double viewportWidth,
}) {
  final sheetFinder = find.byType(BottomSheet);
  expect(sheetFinder, findsOneWidget);

  final scrollables = tester.widgetList<Scrollable>(
    find.descendant(of: sheetFinder, matching: find.byType(Scrollable)),
  );
  for (final scrollable in scrollables) {
    expect(
      scrollable.axisDirection,
      isNot(anyOf(AxisDirection.left, AxisDirection.right)),
      reason: 'Bottom sheet não deve introduzir scroll horizontal.',
    );
  }

  final cards = find.descendant(of: sheetFinder, matching: find.byType(Card));
  expect(cards, findsWidgets);
  for (final element in cards.evaluate()) {
    final renderBox = element.renderObject as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) continue;
    final topLeft = renderBox.localToGlobal(Offset.zero);
    final right = topLeft.dx + renderBox.size.width;
    expect(topLeft.dx, greaterThanOrEqualTo(-0.5));
    expect(right, lessThanOrEqualTo(viewportWidth + 0.5));
  }
}

void _assertTextNotTruncated(
  WidgetTester tester,
  Finder finder, {
  required String label,
  double? maxRight,
}) {
  expect(finder, findsOneWidget, reason: '$label deve estar visível.');
  final paragraph = tester.renderObject<RenderParagraph>(finder);
  expect(
    paragraph.didExceedMaxLines,
    isFalse,
    reason: '$label não deve truncar com reticências.',
  );
  final layoutSize = tester.getSize(finder);
  final paintedRect = tester.getRect(finder);
  expect(paintedRect.width, greaterThan(0), reason: '$label sem largura pintada.');
  expect(paintedRect.height, greaterThan(0), reason: '$label sem altura pintada.');
  expect(
    (layoutSize.height - paintedRect.height).abs(),
    lessThanOrEqualTo(0.5),
    reason:
        '$label foi comprimido verticalmente: layout=${layoutSize.height} pintado=${paintedRect.height}',
  );
  if (maxRight != null) {
    expect(paintedRect.left, greaterThanOrEqualTo(-0.5));
    expect(paintedRect.right, lessThanOrEqualTo(maxRight + 0.5));
  }
}

void _assertCompactCellPaintedGeometry(
  WidgetTester tester, {
  required int day,
  required int count,
  required double minDayHeight,
  required double minCountHeight,
}) {
  final cellFinder = find
      .ancestor(of: find.text('$day'), matching: find.byType(InkWell))
      .first;
  final dayFinder = find.descendant(of: cellFinder, matching: find.text('$day'));
  final countFinder =
      find.descendant(of: cellFinder, matching: find.text('$count'));

  expect(dayFinder, findsOneWidget);
  expect(countFinder, findsOneWidget);

  final cellRect = tester.getRect(cellFinder);
  final daySize = tester.getSize(dayFinder);
  final dayRect = tester.getRect(dayFinder);
  final countSize = tester.getSize(countFinder);
  final countRect = tester.getRect(countFinder);

  final dayParagraph = tester.renderObject<RenderParagraph>(dayFinder);
  final countParagraph = tester.renderObject<RenderParagraph>(countFinder);
  expect(dayParagraph.didExceedMaxLines, isFalse);
  expect(countParagraph.didExceedMaxLines, isFalse);

  expect(
    dayRect.height,
    greaterThanOrEqualTo(minDayHeight),
    reason:
        'Dia $day com altura pintada insuficiente: ${dayRect.height.toStringAsFixed(1)} px',
  );
  expect(
    (daySize.height - dayRect.height).abs(),
    lessThanOrEqualTo(0.5),
    reason:
        'Dia $day reduzido na pintura: layout=${daySize.height} pintado=${dayRect.height}',
  );

  expect(
    countRect.height,
    greaterThanOrEqualTo(minCountHeight),
    reason:
        'Contador do dia $day com altura pintada insuficiente: ${countRect.height.toStringAsFixed(1)} px',
  );
  expect(
    (countSize.height - countRect.height).abs(),
    lessThanOrEqualTo(0.5),
    reason:
        'Contador do dia $day comprimido verticalmente: layout=${countSize.height} pintado=${countRect.height}',
  );
  expect(
    (countSize.width - countRect.width).abs(),
    lessThanOrEqualTo(0.5),
    reason:
        'Contador do dia $day comprimido horizontalmente: layout=${countSize.width} pintado=${countRect.width}',
  );

  expect(dayRect.left, greaterThanOrEqualTo(cellRect.left - 0.5));
  expect(dayRect.right, lessThanOrEqualTo(cellRect.right + 0.5));
  expect(dayRect.top, greaterThanOrEqualTo(cellRect.top - 0.5));
  expect(dayRect.bottom, lessThanOrEqualTo(cellRect.bottom + 0.5));

  expect(countRect.left, greaterThanOrEqualTo(cellRect.left - 0.5));
  expect(countRect.right, lessThanOrEqualTo(cellRect.right + 0.5));
  expect(countRect.top, greaterThanOrEqualTo(cellRect.top - 0.5));
  expect(countRect.bottom, lessThanOrEqualTo(cellRect.bottom + 0.5));

  expect(
    dayRect.bottom,
    lessThanOrEqualTo(countRect.top + 0.5),
    reason:
        'Dia $day (${dayRect.bottom}) sobreposto ao contador (${countRect.top}).',
  );
}

void main() {
  testWidgets(
    'UI-SAP-010 Tema Claro estreito (360x800 e 390x844 @ 1.6x): contagem legível, dia 31 inteiro, 5 ordens por toque real, sheet sem h-scroll, seleção e cópia em mock',
    (tester) async {
      await tester.runAsync(() async => loadRealTestFonts());
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      String? copiedText;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          final args = call.arguments as Map<dynamic, dynamic>;
          copiedText = args['text'] as String?;
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final targetMonth = DateTime(2026, 8, 1); // Sábado dia 1, 31 dias = 6 semanas

      for (final size in const [Size(360, 800), Size(390, 844)]) {
        copiedText = null;
        Ordem? tappedOrdem;

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = size;

        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('light-narrow-${size.width.toInt()}'),
            debugShowCheckedModeBanner: false,
            theme: _withRealFonts(TaskFlowTheme.light()),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.6),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: OrdemCalendarView(
                ordens: _fixtureOrdens(targetMonth),
                onOrdemTap: (o) => tappedOrdem = o,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await _navigateToMonth(tester, targetMonth);

        expect(tester.takeException(), isNull);
        expect(find.text('Agosto 2026'), findsOneWidget);

        // Cabeçalho centralizado e subtítulo com 2 linhas no Claro estreito
        final titleWidget = tester.widget<Text>(find.text('Agosto 2026'));
        expect(titleWidget.textAlign, TextAlign.center);
        final subtitleWidget = tester.widget<Text>(
          find.text('Ordens posicionadas pela Data de Tolerância'),
        );
        expect(subtitleWidget.textAlign, TextAlign.center);
        expect(subtitleWidget.maxLines, 2);

        // Célula inteira do dia 31 (6ª semana) dentro da GridView e da viewport
        _assertDay31WholeCellInsideGrid(
          tester,
          viewportWidth: size.width,
          viewportHeight: size.height,
        );

        // Célula do dia 15 (5 ordens): comunica contagem total "5" legível + pontos de status,
        // sem card truncado ("4..."/"M...") nem "+2 ordens" espremido
        final day15Cell = find
            .ancestor(of: find.text('15'), matching: find.byType(InkWell))
            .first;
        expect(
          find.descendant(of: day15Cell, matching: find.text('5')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: day15Cell, matching: find.text('400100001')),
          findsNothing,
        );
        expect(find.text('+2 ordens'), findsNothing);

        final day15DotColors = tester
            .widgetList<Container>(
              find.descendant(of: day15Cell, matching: find.byType(Container)),
            )
            .map((c) => c.decoration)
            .whereType<BoxDecoration>()
            .where((d) => d.shape == BoxShape.circle)
            .map((d) => d.color)
            .toSet();
        expect(
          day15DotColors,
          containsAll(<Color>[Colors.orange, Colors.blue, Colors.red]),
        );

        // Célula do dia 31 (1 ordem): comunica contagem "1" legível + ponto de status CAPC (azul)
        final day31Cell = find
            .ancestor(of: find.text('31'), matching: find.byType(InkWell))
            .first;
        expect(
          find.descendant(of: day31Cell, matching: find.text('1')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: day31Cell, matching: find.text('400100031')),
          findsNothing,
        );
        final day31DotColors = tester
            .widgetList<Container>(
              find.descendant(of: day31Cell, matching: find.byType(Container)),
            )
            .map((c) => c.decoration)
            .whereType<BoxDecoration>()
            .where((d) => d.shape == BoxShape.circle)
            .map((d) => d.color)
            .toSet();
        expect(day31DotColors, contains(Colors.blue));

        // Ordem sem tolerância (400999999) não aparece; dia 12 (apenas inicioBase) permanece inativo
        expect(find.text('400999999'), findsNothing);
        final day12InkWell = tester.widget<InkWell>(
          find
              .ancestor(of: find.text('12'), matching: find.byType(InkWell))
              .first,
        );
        expect(day12InkWell.onTap, isNull);

        // Toque real no dia 31 abre sheet com ordem da 6ª semana e sem scroll horizontal
        await tester.tap(day31Cell);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Ordens em 31/08/2026'), findsOneWidget);
        expect(find.text('1 ordem'), findsOneWidget);
        expect(find.text('400100031'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(BottomSheet),
            matching: find.text('YPM2'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(BottomSheet),
            matching: find.text('YP'),
          ),
          findsNothing,
        );
        _assertSheetHasNoHorizontalScrollOrOverflow(
          tester,
          viewportWidth: size.width,
        );
        await tester.tap(find.byTooltip('Fechar lista do dia'));
        await tester.pumpAndSettle();

        // Toque real no dia 15 abre lista completa das 5 ordens
        await tester.tap(day15Cell);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Ordens em 15/08/2026'), findsOneWidget);
        expect(find.text('5 ordens'), findsOneWidget);
        expect(find.text('400999999'), findsNothing);
        _assertSheetHasNoHorizontalScrollOrOverflow(
          tester,
          viewportWidth: size.width,
        );

        // Cópia em mock (Clipboard.setData) + feedback visual
        await tester.tap(
          find
              .descendant(
                of: find.byType(BottomSheet),
                matching: find.byTooltip('Copiar número da ordem'),
              )
              .first,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(copiedText, '400100001');
        expect(find.text('Ordem copiada!'), findsOneWidget);
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();

        // Acesso às 5 ordens via rolagem vertical no sheet
        final sheetScrollable = find
            .descendant(
              of: find.byType(BottomSheet),
              matching: find.byType(Scrollable),
            )
            .first;
        for (final entry in const [
          ('400100001', 'YPM1'),
          ('400100002', 'YPM2'),
          ('400100003', 'YPM1'),
          ('400100004', 'YPM3'),
          ('400100005', 'YPM1'),
        ]) {
          final itemFinder = find.descendant(
            of: find.byType(BottomSheet),
            matching: find.text(entry.$1),
          );
          await tester.scrollUntilVisible(
            itemFinder,
            120,
            scrollable: sheetScrollable,
          );
          await tester.ensureVisible(itemFinder);
          await tester.pumpAndSettle();
          expect(itemFinder, findsOneWidget);
          expect(
            find.descendant(
              of: find.byType(BottomSheet),
              matching: find.text(entry.$2),
            ),
            findsWidgets,
          );
        }
        expect(
          find.descendant(
            of: find.byType(BottomSheet),
            matching: find.text('YP'),
          ),
          findsNothing,
        );

        // Seleção em mock (callback onOrdemTap)
        final ordem3Finder = find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('400100003'),
        );
        await tester.scrollUntilVisible(
          ordem3Finder,
          -120,
          scrollable: sheetScrollable,
        );
        await tester.ensureVisible(ordem3Finder);
        await tester.pumpAndSettle();
        await tester.tap(ordem3Finder);
        await tester.pumpAndSettle();
        expect(tappedOrdem?.ordem, '400100003');
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'UI-SAP-010 Tema Claro: agrupamento estrito por tolerância e troca de mês (Julho ↔ Agosto ↔ Setembro 2026)',
    (tester) async {
      await tester.runAsync(() async => loadRealTestFonts());
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 844);

      final targetMonth = DateTime(2026, 8, 1);

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _withRealFonts(TaskFlowTheme.light()),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.6),
            ),
            child: child!,
          ),
          home: Scaffold(
            body: OrdemCalendarView(ordens: _fixtureOrdens(targetMonth)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _navigateToMonth(tester, targetMonth);

      expect(find.text('Agosto 2026'), findsOneWidget);
      final augDay12 = tester.widget<InkWell>(
        find
            .ancestor(of: find.text('12'), matching: find.byType(InkWell))
            .first,
      );
      expect(augDay12.onTap, isNull);

      // Próximo mês -> Setembro 2026: ordem 400200010 posicionada em 10/09 pela tolerância
      await tester.tap(find.byTooltip('Próximo mês'));
      await tester.pumpAndSettle();
      expect(find.text('Setembro 2026'), findsOneWidget);
      final sepDay10 = find
          .ancestor(of: find.text('10'), matching: find.byType(InkWell))
          .first;
      expect(
        find.descendant(of: sepDay10, matching: find.text('1')),
        findsOneWidget,
      );
      await tester.tap(sepDay10);
      await tester.pumpAndSettle();
      expect(find.text('Ordens em 10/09/2026'), findsOneWidget);
      expect(find.text('400200010'), findsOneWidget);
      expect(find.text('400100001'), findsNothing);
      await tester.tap(find.byTooltip('Fechar lista do dia'));
      await tester.pumpAndSettle();

      // Volta 2 meses -> Julho 2026: ordem 400070020 posicionada em 20/07
      await tester.tap(find.byTooltip('Mês anterior'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Mês anterior'));
      await tester.pumpAndSettle();
      expect(find.text('Julho 2026'), findsOneWidget);
      final julDay20 = find
          .ancestor(of: find.text('20'), matching: find.byType(InkWell))
          .first;
      expect(
        find.descendant(of: julDay20, matching: find.text('1')),
        findsOneWidget,
      );
      await tester.tap(julDay20);
      await tester.pumpAndSettle();
      expect(find.text('Ordens em 20/07/2026'), findsOneWidget);
      expect(find.text('400070020'), findsOneWidget);
      await tester.tap(find.byTooltip('Fechar lista do dia'));
      await tester.pumpAndSettle();

      // Retorna para Agosto 2026 e valida célula inteira do dia 31
      await tester.tap(find.byTooltip('Próximo mês'));
      await tester.pumpAndSettle();
      expect(find.text('Agosto 2026'), findsOneWidget);
      _assertDay31WholeCellInsideGrid(
        tester,
        viewportWidth: 390,
        viewportHeight: 844,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'UI-SAP-010: preservação de Desktop Claro (1366x768 e 1440x900) e dos temas Escuro e AXIA',
    (tester) async {
      await tester.runAsync(() async => loadRealTestFonts());
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      String? copiedText;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          final args = call.arguments as Map<dynamic, dynamic>;
          copiedText = args['text'] as String?;
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final targetMonth = DateTime(2026, 8, 1);

      Future<void> verifyPreservedLayout({
        required String id,
        required ThemeData theme,
        required Size size,
        bool checkCallbacks = false,
      }) async {
        copiedText = null;
        Ordem? tappedOrdem;

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = size;

        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('preserved-$id'),
            debugShowCheckedModeBanner: false,
            theme: _withRealFonts(theme),
            home: Scaffold(
              body: OrdemCalendarView(
                ordens: _fixtureOrdens(targetMonth),
                onOrdemTap: (o) => tappedOrdem = o,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await _navigateToMonth(tester, targetMonth);

        expect(tester.takeException(), isNull);
        final titleWidget = tester.widget<Text>(find.text('Agosto 2026'));
        expect(titleWidget.textAlign, isNull);
        final subtitleWidget = tester.widget<Text>(
          find.text('Ordens posicionadas pela Data de Tolerância'),
        );
        expect(subtitleWidget.textAlign, isNull);
        expect(subtitleWidget.maxLines, 1);
        expect(find.text('400100001'), findsOneWidget);
        expect(find.text('400100031'), findsOneWidget);
        expect(find.text('+2 ordens'), findsOneWidget);
        expect(find.text('400999999'), findsNothing);
        _assertDay31WholeCellInsideGrid(
          tester,
          viewportWidth: size.width,
          viewportHeight: size.height,
        );

        await tester.tap(find.text('400100001'));
        await tester.pumpAndSettle();
        expect(find.text('Ordens em 15/08/2026'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(ListTile),
          ),
          findsWidgets,
        );
        _assertSheetHasNoHorizontalScrollOrOverflow(
          tester,
          viewportWidth: size.width,
        );

        if (checkCallbacks) {
          await tester.tap(
            find
                .descendant(
                  of: find.byType(BottomSheet),
                  matching: find.byTooltip('Copiar número da ordem'),
                )
                .first,
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          expect(copiedText, '400100001');
          await tester.pump(const Duration(seconds: 2));
          await tester.pumpAndSettle();

          final sheetScrollable = find
              .descendant(
                of: find.byType(BottomSheet),
                matching: find.byType(Scrollable),
              )
              .first;
          final ordem5Finder = find.descendant(
            of: find.byType(BottomSheet),
            matching: find.textContaining('400100005'),
          );
          await tester.scrollUntilVisible(
            ordem5Finder,
            120,
            scrollable: sheetScrollable,
          );
          await tester.ensureVisible(ordem5Finder);
          await tester.pumpAndSettle();
          expect(ordem5Finder, findsOneWidget);

          final ordem3Finder = find.descendant(
            of: find.byType(BottomSheet),
            matching: find.textContaining('400100003'),
          );
          await tester.scrollUntilVisible(
            ordem3Finder,
            -120,
            scrollable: sheetScrollable,
          );
          await tester.ensureVisible(ordem3Finder);
          await tester.pumpAndSettle();
          await tester.tap(ordem3Finder);
          await tester.pumpAndSettle();
          expect(tappedOrdem?.ordem, '400100003');
        }

        expect(tester.takeException(), isNull);
      }

      // Desktop Claro familiar preservado (1366x768 e 1440x900)
      await verifyPreservedLayout(
        id: 'claro-1366',
        theme: TaskFlowTheme.light(),
        size: const Size(1366, 768),
        checkCallbacks: true,
      );
      await verifyPreservedLayout(
        id: 'claro-1440',
        theme: TaskFlowTheme.light(),
        size: const Size(1440, 900),
      );

      // Tema Escuro e Tema AXIA preservados integralmente (desktop 1440x900 e estreito 360x800)
      await verifyPreservedLayout(
        id: 'escuro-1440',
        theme: TaskFlowTheme.dark(),
        size: const Size(1440, 900),
      );
      await verifyPreservedLayout(
        id: 'escuro-360',
        theme: TaskFlowTheme.dark(),
        size: const Size(360, 800),
      );
      await verifyPreservedLayout(
        id: 'axia-1440',
        theme: TaskFlowTheme.axia(),
        size: const Size(1440, 900),
      );
      await verifyPreservedLayout(
        id: 'axia-360',
        theme: TaskFlowTheme.axia(),
        size: const Size(360, 800),
      );
    },
  );

  testWidgets(
    'UI-SAP-010 Tema Claro com moldura 112 px (320x640 @ 200% e 390x844 @ 160%): subtítulo legível, geometria pintada do contador, status no detalhe, dia 31, 5 registros, permanência pós-seleção, cópia e troca de mês',
    (tester) async {
      await tester.runAsync(() async => loadRealTestFonts());
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      String? copiedText;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          final args = call.arguments as Map<dynamic, dynamic>;
          copiedText = args['text'] as String?;
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final targetMonth = DateTime(2026, 8, 1); // 6 semanas

      final scenarios = <({
        Size size,
        double scale,
        bool expectCompactSubtitle,
        bool expectStatusDots,
        double minDayHeight,
        double minCountHeight,
      })>[
        (
          size: const Size(320, 640),
          scale: 2.0,
          expectCompactSubtitle: true,
          expectStatusDots: false,
          minDayHeight: 22.0,
          minCountHeight: 20.0,
        ),
        (
          size: const Size(390, 844),
          scale: 1.6,
          expectCompactSubtitle: false,
          expectStatusDots: true,
          minDayHeight: 18.0,
          minCountHeight: 16.0,
        ),
      ];

      for (final scenario in scenarios) {
        copiedText = null;
        final selected = <String>[];
        final overflows = <String>[];
        final originalOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          final msg = details.exceptionAsString();
          if (msg.contains('RenderFlex overflowed')) {
            overflows.add(msg.split('\n').first);
            return;
          }
          originalOnError?.call(details);
        };

        try {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          tester.view.devicePixelRatio = 1.0;
          tester.view.physicalSize = scenario.size;

          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey(
                'claro-frame-${scenario.size.width.toInt()}-${scenario.scale}',
              ),
              debugShowCheckedModeBanner: false,
              theme: _withRealFonts(TaskFlowTheme.light()),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(scenario.scale),
                ),
                child: child!,
              ),
              home: Scaffold(
                body: Column(
                  children: [
                    Container(
                      height: 112,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(8),
                      child: const Text(
                        'Ordens SAP · Calendário',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    Expanded(
                      child: OrdemCalendarView(
                        ordens: _fixtureOrdens(targetMonth),
                        onOrdemTap: (o) => selected.add(o.ordem),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await _navigateToMonth(tester, targetMonth);

          _assertTextNotTruncated(
            tester,
            find.text('Agosto 2026'),
            label: 'Título do mês (${scenario.size.width.toInt()} px)',
            maxRight: scenario.size.width,
          );

          if (scenario.expectCompactSubtitle) {
            _assertTextNotTruncated(
              tester,
              find.text('Data de Tolerância'),
              label: 'Subtítulo compacto (${scenario.size.width.toInt()} px)',
              maxRight: scenario.size.width,
            );
            expect(
              find.byTooltip('Ordens posicionadas pela Data de Tolerância'),
              findsOneWidget,
            );
          } else {
            _assertTextNotTruncated(
              tester,
              find.text('Ordens posicionadas pela Data de Tolerância'),
              label: 'Subtítulo completo (${scenario.size.width.toInt()} px)',
              maxRight: scenario.size.width,
            );
          }

          // Geometria do conteúdo pintado nas células cheias (dia 15 e dia 31)
          _assertCompactCellPaintedGeometry(
            tester,
            day: 15,
            count: 5,
            minDayHeight: scenario.minDayHeight,
            minCountHeight: scenario.minCountHeight,
          );
          _assertCompactCellPaintedGeometry(
            tester,
            day: 31,
            count: 1,
            minDayHeight: scenario.minDayHeight,
            minCountHeight: scenario.minCountHeight,
          );

          if (scenario.expectStatusDots) {
            final day15Cell = find
                .ancestor(of: find.text('15'), matching: find.byType(InkWell))
                .first;
            final dotColors = tester
                .widgetList<Container>(
                  find.descendant(of: day15Cell, matching: find.byType(Container)),
                )
                .map((c) => c.decoration)
                .whereType<BoxDecoration>()
                .where((d) => d.shape == BoxShape.circle)
                .map((d) => d.color)
                .toSet();
            expect(
              dotColors,
              containsAll(<Color>[Colors.orange, Colors.blue, Colors.red]),
            );
          }

          // 6ª semana inteira dentro da GridView e da viewport
          _assertDay31WholeCellInsideGrid(
            tester,
            viewportWidth: scenario.size.width,
            viewportHeight: scenario.size.height,
          );

          // Agrupamento estrito por tolerância (dia 12 inativo; ordem sem tolerância ausente)
          expect(find.text('400999999'), findsNothing);
          final day12InkWell = tester.widget<InkWell>(
            find
                .ancestor(of: find.text('12'), matching: find.byType(InkWell))
                .first,
          );
          expect(day12InkWell.onTap, isNull);

          // Abertura do dia 31 (6ª semana)
          final day31Cell = find
              .ancestor(of: find.text('31'), matching: find.byType(InkWell))
              .first;
          expect(day31Cell.hitTestable(), findsOneWidget);
          await tester.tap(day31Cell);
          await tester.pumpAndSettle();
          expect(find.text('Ordens em 31/08/2026'), findsOneWidget);
          _assertTextNotTruncated(
            tester,
            find.descendant(
              of: find.byType(BottomSheet),
              matching: find.text('400100031'),
            ),
            label: 'Número da ordem do dia 31',
            maxRight: scenario.size.width,
          );
          expect(
            find.descendant(
              of: find.byType(BottomSheet),
              matching: find.text('Status: CAPC'),
            ),
            findsOneWidget,
          );
          _assertSheetHasNoHorizontalScrollOrOverflow(
            tester,
            viewportWidth: scenario.size.width,
          );
          await tester.tap(find.byTooltip('Fechar lista do dia'));
          await tester.pumpAndSettle();
          expect(find.byType(BottomSheet), findsNothing);

          // Abertura do dia 15 (5 registros + status reforçado no detalhe)
          final day15Cell = find
              .ancestor(of: find.text('15'), matching: find.byType(InkWell))
              .first;
          await tester.tap(day15Cell);
          await tester.pumpAndSettle();
          final sheet = find.byType(BottomSheet);
          expect(sheet, findsOneWidget);
          expect(find.text('Ordens em 15/08/2026'), findsOneWidget);
          expect(find.text('5 ordens'), findsOneWidget);
          for (final statusChip in const [
            'ABER',
            'CAPC',
            'DMNV',
            'SCDM',
            'ERRD',
          ]) {
            expect(
              find.descendant(of: sheet, matching: find.text(statusChip)),
              findsOneWidget,
              reason: 'Resumo de status no detalhe deve destacar $statusChip.',
            );
          }
          _assertSheetHasNoHorizontalScrollOrOverflow(
            tester,
            viewportWidth: scenario.size.width,
          );

          // Cópia da primeira ordem
          final copyFirstFinder = find
              .descendant(
                of: sheet,
                matching: find.byTooltip('Copiar número da ordem'),
              )
              .first;
          await tester.ensureVisible(copyFirstFinder);
          await tester.pumpAndSettle();
          await tester.tap(copyFirstFinder);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          expect(copiedText, '400100001');
          expect(find.text('Ordem copiada!'), findsOneWidget);
          await tester.pump(const Duration(seconds: 2));
          await tester.pumpAndSettle();

          // Acesso aos 5 registros e verificação de texto não truncado + status
          final sheetScrollable = find
              .descendant(of: sheet, matching: find.byType(Scrollable))
              .first;
          for (final entry in const [
            ('400100001', 'ABER'),
            ('400100002', 'CAPC'),
            ('400100003', 'DMNV'),
            ('400100004', 'SCDM'),
            ('400100005', 'ERRD'),
          ]) {
            final itemFinder =
                find.descendant(of: sheet, matching: find.text(entry.$1));
            if (itemFinder.evaluate().isEmpty) {
              await tester.scrollUntilVisible(
                itemFinder,
                140,
                scrollable: sheetScrollable,
              );
            }
            await tester.ensureVisible(itemFinder);
            await tester.pumpAndSettle();
            expect(itemFinder.hitTestable(), findsOneWidget);
            _assertTextNotTruncated(
              tester,
              itemFinder,
              label: 'Número da ordem ${entry.$1}',
              maxRight: scenario.size.width,
            );
            final statusFinder = find.descendant(
              of: sheet,
              matching: find.text('Status: ${entry.$2}'),
            );
            if (statusFinder.evaluate().isEmpty) {
              await tester.scrollUntilVisible(
                statusFinder,
                80,
                scrollable: sheetScrollable,
              );
              await tester.pumpAndSettle();
            }
            expect(statusFinder, findsOneWidget);
          }

          // Seleção da última ordem preserva retorno e mantém a lista aberta
          final lastOrdemFinder =
              find.descendant(of: sheet, matching: find.text('400100005'));
          if (lastOrdemFinder.evaluate().isEmpty) {
            await tester.scrollUntilVisible(
              lastOrdemFinder,
              -80,
              scrollable: sheetScrollable,
            );
          }
          await tester.ensureVisible(lastOrdemFinder);
          await tester.pumpAndSettle();
          await tester.tap(lastOrdemFinder);
          await tester.pumpAndSettle();
          expect(selected, ['400100005']);
          expect(
            sheet,
            findsOneWidget,
            reason: 'Lista do dia deve permanecer aberta após seleção.',
          );

          await tester.tap(find.byTooltip('Fechar lista do dia'));
          await tester.pumpAndSettle();
          expect(sheet, findsNothing);

          // Navegação mês anterior / próximo (Julho ↔ Agosto ↔ Setembro)
          await tester.tap(find.byTooltip('Mês anterior'));
          await tester.pumpAndSettle();
          expect(find.text('Julho 2026'), findsOneWidget);
          final julDay20 = find
              .ancestor(of: find.text('20'), matching: find.byType(InkWell))
              .first;
          expect(
            find.descendant(of: julDay20, matching: find.text('1')),
            findsOneWidget,
          );

          await tester.tap(find.byTooltip('Próximo mês'));
          await tester.pumpAndSettle();
          expect(find.text('Agosto 2026'), findsOneWidget);

          await tester.tap(find.byTooltip('Próximo mês'));
          await tester.pumpAndSettle();
          expect(find.text('Setembro 2026'), findsOneWidget);
          final sepDay10 = find
              .ancestor(of: find.text('10'), matching: find.byType(InkWell))
              .first;
          expect(
            find.descendant(of: sepDay10, matching: find.text('1')),
            findsOneWidget,
          );

          await tester.tap(find.byTooltip('Mês anterior'));
          await tester.pumpAndSettle();
          expect(find.text('Agosto 2026'), findsOneWidget);

          expect(overflows, isEmpty, reason: overflows.join('\n'));
          expect(tester.takeException(), isNull);
        } finally {
          FlutterError.onError = originalOnError;
        }
      }
    },
  );

  testWidgets(
    'UI-SAP-010 Tema Claro em 768x1024 @ 160% e Desktop 1440x900 @ 100% com moldura 112 px: subtítulo completo, geometria pintada, dia 31, 5 registros, seleção e navegação',
    (tester) async {
      await tester.runAsync(() async => loadRealTestFonts());
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      String? copiedText;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          final args = call.arguments as Map<dynamic, dynamic>;
          copiedText = args['text'] as String?;
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final targetMonth = DateTime(2026, 8, 1);

      for (final scenario in const [
        (size: Size(768, 1024), scale: 1.6),
        (size: Size(1440, 900), scale: 1.0),
      ]) {
        copiedText = null;
        final selected = <String>[];
        final overflows = <String>[];
        final originalOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          final msg = details.exceptionAsString();
          if (msg.contains('RenderFlex overflowed')) {
            overflows.add(msg.split('\n').first);
            return;
          }
          originalOnError?.call(details);
        };

        try {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          tester.view.devicePixelRatio = 1.0;
          tester.view.physicalSize = scenario.size;

          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey('claro-wide-${scenario.size.width.toInt()}'),
              debugShowCheckedModeBanner: false,
              theme: _withRealFonts(TaskFlowTheme.light()),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(scenario.scale),
                ),
                child: child!,
              ),
              home: Scaffold(
                body: Column(
                  children: [
                    Container(
                      height: 112,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(8),
                      child: const Text(
                        'Ordens SAP · Calendário',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    Expanded(
                      child: OrdemCalendarView(
                        ordens: _fixtureOrdens(targetMonth),
                        onOrdemTap: (o) => selected.add(o.ordem),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await _navigateToMonth(tester, targetMonth);

          _assertTextNotTruncated(
            tester,
            find.text('Agosto 2026'),
            label: 'Título (${scenario.size.width.toInt()} px)',
            maxRight: scenario.size.width,
          );
          _assertTextNotTruncated(
            tester,
            find.text('Ordens posicionadas pela Data de Tolerância'),
            label: 'Subtítulo (${scenario.size.width.toInt()} px)',
            maxRight: scenario.size.width,
          );
          _assertDay31WholeCellInsideGrid(
            tester,
            viewportWidth: scenario.size.width,
            viewportHeight: scenario.size.height,
          );

          // Comprova geometria pintada do conteúdo da célula do dia 15
          final day15Cell = find
              .ancestor(of: find.text('15'), matching: find.byType(InkWell))
              .first;
          final day15CellRect = tester.getRect(day15Cell);
          final compactCount =
              find.descendant(of: day15Cell, matching: find.text('5'));
          if (compactCount.evaluate().isNotEmpty) {
            _assertCompactCellPaintedGeometry(
              tester,
              day: 15,
              count: 5,
              minDayHeight: 16.0,
              minCountHeight: 15.0,
            );
          } else {
            final pillFinder = find.descendant(
              of: day15Cell,
              matching: find.text('400100001'),
            );
            expect(pillFinder, findsOneWidget);
            final pillRect = tester.getRect(pillFinder);
            final pillSize = tester.getSize(pillFinder);
            expect(
              (pillSize.height - pillRect.height).abs(),
              lessThanOrEqualTo(0.5),
            );
            expect(pillRect.top, greaterThanOrEqualTo(day15CellRect.top - 0.5));
            expect(
              pillRect.bottom,
              lessThanOrEqualTo(day15CellRect.bottom + 0.5),
            );
            expect(
              find.descendant(
                of: day15Cell,
                matching: find.text('+2 ordens'),
              ),
              findsOneWidget,
            );
          }

          // Abertura do dia 31
          final day31Cell = find
              .ancestor(of: find.text('31'), matching: find.byType(InkWell))
              .first;
          await tester.tap(day31Cell);
          await tester.pumpAndSettle();
          final sheet = find.byType(BottomSheet);
          expect(sheet, findsOneWidget);
          expect(find.text('Ordens em 31/08/2026'), findsOneWidget);
          expect(
            find.descendant(
              of: sheet,
              matching: find.textContaining(RegExp(r'^400100031(?: • |$)')),
            ),
            findsOneWidget,
          );
          await tester.tap(find.byTooltip('Fechar lista do dia'));
          await tester.pumpAndSettle();
          expect(sheet, findsNothing);

          // Abertura do dia 15, 5 registros, cópia e seleção mantendo lista aberta
          await tester.tap(day15Cell);
          await tester.pumpAndSettle();
          expect(sheet, findsOneWidget);
          expect(find.text('Ordens em 15/08/2026'), findsOneWidget);

          await tester.tap(
            find
                .descendant(
                  of: sheet,
                  matching: find.byTooltip('Copiar número da ordem'),
                )
                .first,
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          expect(copiedText, '400100001');
          await tester.pump(const Duration(seconds: 2));
          await tester.pumpAndSettle();

          final sheetScrollable = find
              .descendant(of: sheet, matching: find.byType(Scrollable))
              .first;
          Finder? lastEntry;
          for (final number in const [
            '400100001',
            '400100002',
            '400100003',
            '400100004',
            '400100005',
          ]) {
            final entry = find.descendant(
              of: sheet,
              matching: find.textContaining(RegExp('^$number(?: • |\$)')),
            );
            if (entry.evaluate().isEmpty) {
              await tester.scrollUntilVisible(
                entry,
                140,
                scrollable: sheetScrollable,
              );
            }
            await tester.ensureVisible(entry);
            await tester.pumpAndSettle();
            expect(entry.hitTestable(), findsOneWidget);
            lastEntry = entry;
          }

          await tester.tap(lastEntry!);
          await tester.pumpAndSettle();
          expect(selected, ['400100005']);
          expect(sheet, findsOneWidget);

          await tester.tap(find.byTooltip('Fechar lista do dia'));
          await tester.pumpAndSettle();
          expect(sheet, findsNothing);

          // Mês anterior / próximo
          await tester.tap(find.byTooltip('Mês anterior'));
          await tester.pumpAndSettle();
          expect(find.text('Julho 2026'), findsOneWidget);
          await tester.tap(find.byTooltip('Próximo mês'));
          await tester.pumpAndSettle();
          expect(find.text('Agosto 2026'), findsOneWidget);

          expect(overflows, isEmpty, reason: overflows.join('\n'));
          expect(tester.takeException(), isNull);
        } finally {
          FlutterError.onError = originalOnError;
        }
      }
    },
  );

  testWidgets(
    'UI-SAP-010 Tema Claro em altura útil extrema (320x640 @ 200% com moldura 180 px): rolagem explícita alcança 6ª semana sem comprimir contador nem ocultar comandos',
    (tester) async {
      await tester.runAsync(() async => loadRealTestFonts());
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(320, 640);

      final targetMonth = DateTime(2026, 8, 1);
      final overflows = <String>[];
      final originalOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        final msg = details.exceptionAsString();
        if (msg.contains('RenderFlex overflowed')) {
          overflows.add(msg.split('\n').first);
          return;
        }
        originalOnError?.call(details);
      };

      try {
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: _withRealFonts(TaskFlowTheme.light()),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(2.0),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: Column(
                children: [
                  const SizedBox(height: 180),
                  Expanded(
                    child: OrdemCalendarView(
                      ordens: _fixtureOrdens(targetMonth),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await _navigateToMonth(tester, targetMonth);

        expect(find.byTooltip('Mês anterior').hitTestable(), findsOneWidget);
        expect(find.byTooltip('Próximo mês').hitTestable(), findsOneWidget);
        _assertTextNotTruncated(
          tester,
          find.text('Data de Tolerância'),
          label: 'Subtítulo compacto sob restrição extrema',
          maxRight: 320,
        );

        // Rolagem explícita ativa com Scrollbar e sem compressão do contador
        expect(find.byType(Scrollbar), findsOneWidget);
        final gridWidget = tester.widget<GridView>(find.byType(GridView));
        expect(gridWidget.physics, isNot(isA<NeverScrollableScrollPhysics>()));

        _assertCompactCellPaintedGeometry(
          tester,
          day: 15,
          count: 5,
          minDayHeight: 22.0,
          minCountHeight: 20.0,
        );

        // Alcança a 6ª semana (dia 31) via rolagem explícita da grade
        final gridScrollable = find
            .descendant(
              of: find.byType(GridView),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.text('31'),
          80,
          scrollable: gridScrollable,
        );
        final day31Cell = find
            .ancestor(of: find.text('31'), matching: find.byType(InkWell))
            .first;
        await tester.ensureVisible(day31Cell);
        await tester.pumpAndSettle();

        _assertDay31WholeCellInsideGrid(
          tester,
          viewportWidth: 320,
          viewportHeight: 640,
        );
        _assertCompactCellPaintedGeometry(
          tester,
          day: 31,
          count: 1,
          minDayHeight: 22.0,
          minCountHeight: 20.0,
        );

        await tester.tap(day31Cell);
        await tester.pumpAndSettle();
        expect(find.text('Ordens em 31/08/2026'), findsOneWidget);
        expect(find.text('400100031'), findsOneWidget);
        await tester.tap(find.byTooltip('Fechar lista do dia'));
        await tester.pumpAndSettle();

        expect(overflows, isEmpty, reason: overflows.join('\n'));
        expect(tester.takeException(), isNull);
      } finally {
        FlutterError.onError = originalOnError;
      }
    },
  );
}
