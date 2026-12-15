import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/at.dart';
import 'package:task2026/widgets/ats_calendar_view.dart';
import '../helpers/real_font_loader.dart';

ThemeData _withRealFonts(ThemeData base) {
  final tf = base.extension<TaskFlowThemeExtension>()!;
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
    primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'Roboto'),
    extensions: [
      tf.copyWith(
        typography: tf.typography.copyWith(
          labelMedium: tf.typography.labelMedium.copyWith(fontFamily: 'Roboto'),
        ),
      ),
    ],
  );
}

/// Fixture fictícia ancorada em agosto de 2026 (mês de 6 semanas:
/// sábado 01/08/2026 a segunda-feira 31/08/2026), sem acesso a serviços reais.
List<AT> _fixtureATs() {
  AT buildAT({
    required String id,
    int year = 2026,
    int month = 8,
    int? dayFim,
    int? dayInicio,
    String statusUsuario = 'CRSI',
    String statusSistema = 'PREP',
    String textoBreve = 'Atividade fictícia para inspeção do calendário',
    String local = 'Unidade de teste · setor técnico',
    String? localInstalacao = 'SE-FICT-230-01T1',
  }) {
    return AT(
      id: id,
      autorzTrab: 'AT-FICT-$id',
      textoBreve: textoBreve,
      local: local,
      localInstalacao: localInstalacao,
      dataInicio: DateTime(year, month, dayInicio ?? dayFim ?? 16, 7),
      dataFim: dayFim == null ? null : DateTime(year, month, dayFim, 16),
      statusUsuario: statusUsuario,
      statusSistema: statusSistema,
    );
  }

  return [
    buildAT(id: 'prim', dayFim: 1, statusUsuario: 'CONC', statusSistema: 'SCDM'),
    // Dia 15 denso: 5 ATs únicas + 1 duplicada pelo ID 'denso-5' (deve deduplicar)
    buildAT(
      id: 'denso-1',
      dayFim: 15,
      statusUsuario: 'CRSI',
      statusSistema: 'ABER',
      textoBreve:
          'Bloqueio e aterramento temporário para manutenção preventiva em transformador fictício',
    ),
    buildAT(
      id: 'denso-2',
      dayFim: 15,
      statusUsuario: 'CONC',
      statusSistema: 'CAPC',
    ),
    buildAT(
      id: 'denso-3',
      dayFim: 15,
      statusUsuario: 'CANC',
      statusSistema: 'DMNV',
    ),
    buildAT(
      id: 'denso-4',
      dayFim: 15,
      statusUsuario: 'CRSI',
      statusSistema: 'SCDM',
    ),
    buildAT(
      id: 'denso-5',
      dayFim: 15,
      statusUsuario: 'CONC',
      statusSistema: 'ERRD',
    ),
    buildAT(
      id: 'denso-5',
      dayFim: 15,
      statusUsuario: 'CONC',
      statusSistema: 'ERRD',
      textoBreve: 'DUPLICADA',
    ),
    // Último dia na 6ª semana (31/08/2026)
    buildAT(id: 'fim', dayFim: 31, statusUsuario: 'CRSI', statusSistema: 'CAPC'),
    // Sem Data Fim: nunca deve aparecer na grade nem na lista do dia
    buildAT(
      id: 'sem-fim',
      dayInicio: 12,
      dayFim: null,
      statusUsuario: 'CRSI',
      statusSistema: 'ABER',
    ),
    // Data Início em agosto (12/08), mas Data Fim em setembro (10/09)
    AT(
      id: 'prox-mes',
      autorzTrab: 'AT-FICT-prox-mes',
      textoBreve: 'Atividade fictícia com Data Fim em setembro',
      local: 'Unidade de teste · setor técnico',
      localInstalacao: 'SE-FICT-230-04L2',
      dataInicio: DateTime(2026, 8, 12, 7),
      dataFim: DateTime(2026, 9, 10, 16),
      statusUsuario: 'CRSI',
      statusSistema: 'SCDM',
    ),
    // Data Fim no mês anterior (20/07/2026)
    buildAT(
      id: 'mes-ant',
      month: 7,
      dayFim: 20,
      statusUsuario: 'CRSI',
      statusSistema: 'ABER',
      textoBreve: 'Atividade fictícia com Data Fim em julho',
    ),
  ];
}

Future<void> _navigateToMonth(WidgetTester tester, DateTime targetMonth) async {
  final now = DateTime.now();
  final diffMonths =
      (targetMonth.year - now.year) * 12 + (targetMonth.month - now.month);
  final tooltip = diffMonths >= 0 ? 'Próximo mês' : 'Mês anterior';
  for (var i = 0; i < diffMonths.abs(); i++) {
    await tester.tap(find.byTooltip(tooltip));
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
    find.byKey(const ValueKey('ats-cal-day-31')),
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
  final targetMonth = DateTime(2026, 8, 1);

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await loadRealTestFonts();
  });

  for (final viewport in const [
    (name: '320x640/200%', size: Size(320, 640), scale: 2.0),
    (name: '390x844/160%', size: Size(390, 844), scale: 1.6),
    (name: '768x900/160%', size: Size(768, 900), scale: 1.6),
    (name: '1440x900/100%', size: Size(1440, 900), scale: 1.0),
  ]) {
    testWidgets(
      'Calendário AT Tema Claro ${viewport.name}: navegação mensal, 6 semanas, dia denso sem overflow e retorno de onATTap',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = viewport.size;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final capturedErrors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          capturedErrors.add(details);
          previousOnError?.call(details);
        };
        addTearDown(() {
          FlutterError.onError = previousOnError;
        });

        AT? lastTapped;
        final isNarrow = viewport.size.width < 600;

        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: _withRealFonts(TaskFlowTheme.light()),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(viewport.scale),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: AtsCalendarView(
                ats: _fixtureATs(),
                onATTap: (selected) => lastTapped = selected,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await _navigateToMonth(tester, targetMonth);

        expect(find.text('Agosto 2026'), findsOneWidget);
        expect(find.text('ATs posicionadas pela Data Fim'), findsOneWidget);

        // Ambos os botões de mês dentro da viewport e acionáveis
        final previous = find.byTooltip('Mês anterior').hitTestable();
        final next = find.byTooltip('Próximo mês').hitTestable();
        expect(previous, findsOneWidget);
        expect(next, findsOneWidget);

        final prevRect = tester.getRect(previous);
        final nextRect = tester.getRect(next);
        expect(prevRect.left, greaterThanOrEqualTo(0.0));
        expect(prevRect.right, lessThan(nextRect.left));
        expect(nextRect.right, lessThanOrEqualTo(viewport.size.width + 0.5));

        // Navegação para mês anterior (Julho 2026), retorno (Agosto 2026),
        // mês seguinte (Setembro 2026) e retorno (Agosto 2026)
        await tester.tap(previous);
        await tester.pumpAndSettle();
        expect(find.text('Julho 2026'), findsOneWidget);

        await tester.tap(next);
        await tester.pumpAndSettle();
        expect(find.text('Agosto 2026'), findsOneWidget);

        await tester.tap(next);
        await tester.pumpAndSettle();
        expect(find.text('Setembro 2026'), findsOneWidget);

        await tester.tap(previous);
        await tester.pumpAndSettle();
        expect(find.text('Agosto 2026'), findsOneWidget);

        // Visibilidade integral do último dia (31) na 6ª semana
        expect(find.text('31').hitTestable(), findsWidgets);
        _assertDay31WholeCellInsideGrid(
          tester,
          viewportWidth: viewport.size.width,
          viewportHeight: viewport.size.height,
        );

        // AT sem Data Fim e duplicata não aparecem; dia 12 (apenas Data Início) inativo
        expect(find.textContaining('AT-FICT-sem-fim'), findsNothing);
        expect(find.textContaining('DUPLICADA'), findsNothing);
        final day12InkWell = tester.widget<InkWell>(
          find.byKey(const ValueKey('ats-cal-day-12')),
        );
        expect(day12InkWell.onTap, isNull);

        if (isNarrow) {
          final day15Count =
              find.byKey(const ValueKey('ats-cal-compact-count-15'));
          expect(day15Count, findsOneWidget);
          expect(
            find.descendant(of: day15Count, matching: find.text('5')),
            findsOneWidget,
          );
        } else {
          expect(
            find.byKey(const ValueKey('ats-cal-compact-count-15')),
            findsNothing,
          );
          expect(find.textContaining('AT-FICT-denso-1'), findsOneWidget);
          expect(find.textContaining('mais'), findsOneWidget);
        }

        // Abertura da lista do dia 15 (várias ATs)
        final day15Cell = find.byKey(const ValueKey('ats-cal-day-15'));
        expect(day15Cell.hitTestable(), findsOneWidget);
        await tester.tap(day15Cell);
        await tester.pumpAndSettle();

        final sheet = find.byType(BottomSheet);
        final sheetTitle = find.text('ATs do dia 15');
        expect(sheet, findsOneWidget);
        expect(sheetTitle, findsOneWidget);
        expect(find.text('5 ATs · 15/08/2026'), findsOneWidget);
        expect(find.textContaining('DUPLICADA'), findsNothing);
        expect(find.textContaining('AT-FICT-sem-fim'), findsNothing);
        _assertSheetHasNoHorizontalScrollOrOverflow(
          tester,
          viewportWidth: viewport.size.width,
        );

        // Rolagem até a 5ª opção (denso-5) e acionamento de onATTap
        final list = find
            .descendant(of: sheet, matching: find.byType(Scrollable))
            .first;
        final target = find.descendant(
          of: sheet,
          matching: find.text('AT: AT-FICT-denso-5'),
        );
        await tester.scrollUntilVisible(
          target,
          80,
          scrollable: list,
          maxScrolls: 40,
        );
        expect(target, findsOneWidget);
        await Scrollable.ensureVisible(
          tester.element(target),
          alignment: 0.5,
        );
        await tester.pumpAndSettle();

        expect(target.hitTestable(), findsOneWidget);
        await tester.tap(target.first);
        await tester.pumpAndSettle();

        expect(lastTapped?.id, 'denso-5');
        expect(lastTapped?.autorzTrab, 'AT-FICT-denso-5');
        expect(sheetTitle, findsNothing);

        expect(capturedErrors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Tema Claro estreito: posicionamento estrito pela Data Fim entre meses, semântica e foco por teclado',
    (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      AT? lastTapped;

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
            body: AtsCalendarView(
              ats: _fixtureATs(),
              onATTap: (selected) => lastTapped = selected,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _navigateToMonth(tester, targetMonth);

      // Semântica descritiva e foco por teclado com abertura via Enter
      expect(
        find.bySemanticsLabel(
          RegExp(r'Dia 15, 5 ATs\. Toque para abrir a lista completa\.'),
        ),
        findsOneWidget,
      );
      final day15InkWell = tester.widget<InkWell>(
        find.byKey(const ValueKey('ats-cal-day-15')),
      );
      expect(day15InkWell.focusColor, TFSemanticColors.light().focus);
      final day15Count = find.byKey(const ValueKey('ats-cal-compact-count-15'));
      final day15FocusNode = Focus.of(tester.element(day15Count));
      day15FocusNode.requestFocus();
      await tester.pumpAndSettle();
      expect(day15FocusNode.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('ATs do dia 15'), findsOneWidget);
      await tester.tap(find.byTooltip('Fechar lista do dia'));
      await tester.pumpAndSettle();

      // Setembro 2026: AT com Data Início em agosto e Data Fim em 10/09
      await tester.tap(find.byTooltip('Próximo mês'));
      await tester.pumpAndSettle();
      expect(find.text('Setembro 2026'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('ats-cal-day-10')));
      await tester.pumpAndSettle();
      expect(find.text('ATs do dia 10'), findsOneWidget);
      expect(find.text('AT: AT-FICT-prox-mes'), findsOneWidget);
      await tester.tap(find.text('AT: AT-FICT-prox-mes'));
      await tester.pumpAndSettle();
      expect(lastTapped?.id, 'prox-mes');

      // Julho 2026: AT posicionada em 20/07
      await tester.tap(find.byTooltip('Mês anterior'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Mês anterior'));
      await tester.pumpAndSettle();
      expect(find.text('Julho 2026'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('ats-cal-day-20')));
      await tester.pumpAndSettle();
      expect(find.text('ATs do dia 20'), findsOneWidget);
      expect(find.text('AT: AT-FICT-mes-ant'), findsOneWidget);
      await tester.tap(find.byTooltip('Fechar lista do dia'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Preservação de Tema Escuro e Tema AXIA em 1440x900/100% sem ativar o recorte Claro',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final capturedErrors = <FlutterErrorDetails>[];
      final previousOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        capturedErrors.add(details);
        previousOnError?.call(details);
      };
      addTearDown(() {
        FlutterError.onError = previousOnError;
      });

      for (final entry in <String, ThemeData>{
        'escuro': TaskFlowTheme.dark(),
        'axia': TaskFlowTheme.axia(),
      }.entries) {
        AT? lastTapped;

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1440, 900);

        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('preserved-${entry.key}'),
            debugShowCheckedModeBanner: false,
            theme: _withRealFonts(entry.value),
            home: Scaffold(
              body: AtsCalendarView(
                ats: _fixtureATs(),
                onATTap: (selected) => lastTapped = selected,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await _navigateToMonth(tester, targetMonth);

        expect(find.text('Agosto 2026'), findsOneWidget);
        expect(find.text('ATs posicionadas pela Data Fim'), findsOneWidget);
        expect(find.byKey(const ValueKey('ats-cal-day-15')), findsNothing);
        expect(
          find.byKey(const ValueKey('ats-cal-compact-count-15')),
          findsNothing,
        );
        expect(find.textContaining('AT-FICT-denso-1'), findsOneWidget);
        expect(find.textContaining('AT-FICT-fim'), findsOneWidget);
        expect(find.text('+2 mais'), findsOneWidget);
        expect(find.textContaining('AT-FICT-sem-fim'), findsNothing);

        await tester.tap(find.textContaining('AT-FICT-denso-1').first);
        await tester.pumpAndSettle();
        expect(find.text('ATs do dia 15'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('ats-cal-day-sheet-list')),
          findsNothing,
        );

        final sheet = find.byType(BottomSheet);
        final list = find
            .descendant(of: sheet, matching: find.byType(Scrollable))
            .first;
        final target = find.descendant(
          of: sheet,
          matching: find.text('AT: AT-FICT-denso-5'),
        );
        await tester.scrollUntilVisible(
          target,
          80,
          scrollable: list,
          maxScrolls: 40,
        );
        await Scrollable.ensureVisible(
          tester.element(target),
          alignment: 0.5,
        );
        await tester.pumpAndSettle();
        await tester.tap(target.first);
        await tester.pumpAndSettle();

        expect(lastTapped?.id, 'denso-5');
      }

      expect(capturedErrors, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
}
