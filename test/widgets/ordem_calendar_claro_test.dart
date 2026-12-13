import 'package:flutter/material.dart';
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
}
