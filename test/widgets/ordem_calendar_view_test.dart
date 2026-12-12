import 'dart:io';
import 'dart:ui' as ui;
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

Future<void> _savePng(WidgetTester tester, GlobalKey key, String path) async {
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final f = File(path);
    f.parent.createSync(recursive: true);
    await f.writeAsBytes(bytes!.buffer.asUint8List());
  });
}

List<Ordem> _fixtureOrdens(DateTime month) {
  final y = month.year;
  final m = month.month;
  return [
    // Dia 15: 5 ordens (>3) para validar "+2 ordens" e lista completa do dia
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
    // Última semana (dia 31 em agosto/2026 — 6ª linha!)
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
  ];
}

void main() {
  final phase = const String.fromEnvironment('PHASE', defaultValue: 'depois');
  final outDir =
      'docs/design/taskflow-design-2.0/live_audit/frente3a_ordem_calendar/$phase';

  testWidgets('Renderizar OrdemCalendarView ($phase) — 3 temas, resoluções e mês de 6 semanas (Ago/2026)', (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final targetMonth = DateTime(2026, 8, 1); // Sábado dia 1, 31 dias = 6 semanas!
    final ordens = _fixtureOrdens(targetMonth);

    // Calcular quantos cliques avançam/voltam de DateTime.now() até Ago/2026
    final now = DateTime.now();
    final diffMonths =
        (targetMonth.year - now.year) * 12 + (targetMonth.month - now.month);

    Future<GlobalKey> mount({
      required String id,
      required ThemeData theme,
      required Size size,
      double textScale = 1.0,
    }) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = size;
      final key = GlobalKey(debugLabel: 'rb-$id');
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            key: ValueKey('app-$id'),
            debugShowCheckedModeBanner: false,
            theme: _withRealFonts(theme),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: OrdemCalendarView(ordens: ordens),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Navega até Agosto de 2026 (mês de 6 semanas)
      final navIcon =
          diffMonths >= 0 ? Icons.chevron_right : Icons.chevron_left;
      for (var i = 0; i < diffMonths.abs(); i++) {
        await tester.tap(find.byIcon(navIcon));
        await tester.pumpAndSettle();
      }
      return key;
    }

    // 3 temas em 1440x900
    for (final entry in <String, ThemeData>{
      'claro': TaskFlowTheme.light(),
      'escuro': TaskFlowTheme.dark(),
      'axia': TaskFlowTheme.axia(),
    }.entries) {
      final key = await mount(
        id: '$phase-${entry.key}-1440',
        theme: entry.value,
        size: const Size(1440, 900),
      );
      // Ordem sem tolerância não pode aparecer na grade
      expect(find.text('400999999'), findsNothing);
      await _savePng(tester, key, '$outDir/ordem_cal_${entry.key}_1440.png');
    }

    // Resoluções 1920x1080 e 1366x768 (+ escala 1.25) no tema Escuro e Claro
    for (final sz in <String, (Size, double)>{
      '1920': (const Size(1920, 1080), 1.0),
      '1366': (const Size(1366, 768), 1.0),
      '1366_escala125': (const Size(1366, 768), 1.25),
    }.entries) {
      final key = await mount(
        id: '$phase-escuro-${sz.key}',
        theme: TaskFlowTheme.dark(),
        size: sz.value.$1,
        textScale: sz.value.$2,
      );
      await _savePng(tester, key, '$outDir/ordem_cal_escuro_${sz.key}.png');
    }

    // Abrir bottom sheet do dia 15 (lista completa com 5 ordens)
    final listKey = await mount(
      id: '$phase-dia15',
      theme: TaskFlowTheme.dark(),
      size: const Size(1440, 900),
    );
    await tester.tap(find.text('400100001'));
    await tester.pumpAndSettle();
    expect(find.textContaining('400100005'), findsOneWidget);
    await _savePng(tester, listKey, '$outDir/ordem_cal_dia15_sheet_escuro_1440.png');
  });

  testWidgets('Frente 3A: tooltips, subtítulo, 6ª semana inteira (célula), clipboard e onOrdemTap', (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1366, 768);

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
    final now = DateTime.now();
    final diffMonths =
        (targetMonth.year - now.year) * 12 + (targetMonth.month - now.month);
    Ordem? tappedOrdem;

    await tester.pumpWidget(
      MaterialApp(
        theme: _withRealFonts(TaskFlowTheme.dark()),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.25),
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

    expect(find.byTooltip('Mês anterior'), findsOneWidget);
    expect(find.byTooltip('Próximo mês'), findsOneWidget);
    expect(
      find.text('Ordens posicionadas pela Data de Tolerância'),
      findsOneWidget,
    );

    final navIcon = diffMonths >= 0 ? Icons.chevron_right : Icons.chevron_left;
    for (var i = 0; i < diffMonths.abs(); i++) {
      await tester.tap(find.byIcon(navIcon));
      await tester.pumpAndSettle();
    }

    // Asserção geométrica: a CÉLULA INTEIRA do dia 31 (6ª semana) cabe dentro da GridView
    // mesmo em 1366x768 com escala de texto 1.25!
    final gridRect = tester.getRect(find.byType(GridView));
    final day31CellRect = tester.getRect(
      find.ancestor(of: find.text('31'), matching: find.byType(InkWell)).first,
    );
    expect(
      day31CellRect.bottom,
      lessThanOrEqualTo(gridRect.bottom + 0.5),
      reason: 'Célula do dia 31 extrapolou a GridView: cell=${day31CellRect.bottom} grid=${gridRect.bottom}',
    );
    expect(day31CellRect.bottom, lessThanOrEqualTo(768.0));
    expect(find.text('400100031'), findsOneWidget);
    expect(find.text('+2 ordens'), findsOneWidget);
    expect(find.text('400999999'), findsNothing);

    // Abrir dia 15, validar acesso às 5 ordens (rolando a lista), acionar cópia (clipboard real) e onOrdemTap
    await tester.tap(find.text('400100001'));
    await tester.pumpAndSettle();
    expect(find.text('Ordens em 15/08/2026'), findsOneWidget);
    expect(find.byTooltip('Copiar número da ordem'), findsWidgets);

    await tester.tap(find.byTooltip('Copiar número da ordem').first);
    await tester.pumpAndSettle();
    expect(copiedText, '400100001');

    // Garante acesso à 5ª ordem via rolagem do ListView no bottom sheet
    await tester.scrollUntilVisible(
      find.textContaining('400100005'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.textContaining('400100005'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.textContaining('400100003').last,
      -120,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.textContaining('400100003').last);
    await tester.pumpAndSettle();
    expect(tappedOrdem?.ordem, '400100003');
  });
}

// Teste funcional adicional para Frente 3A (UI-SAP-010)
void _dummyKeep() {}
