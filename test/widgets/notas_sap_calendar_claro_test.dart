import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/widgets/notas_sap_calendar_view.dart';
import '../helpers/real_font_loader.dart';

ThemeData _withRealFonts(ThemeData base) => base.copyWith(
      textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
      primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'Roboto'),
    );

List<NotaSAP> _fixtureNotas(DateTime month) {
  final y = month.year;
  final m = month.month;
  return [
    // Dia 15: 5 notas únicas + 1 duplicada pelo ID 'n-1'
    NotaSAP(
      id: 'n-1',
      nota: '100023456',
      tipo: 'NM',
      sala: 'S1',
      local: 'TSD',
      textPrioridade: 'Alta',
      descricao:
          'Substituição completa de para-raios fase A 74T2 com ensaio dielétrico e inspeção termográfica pós-intervenção',
      dataVencimento: DateTime(y, m, 15),
    ),
    NotaSAP(
      id: 'n-1', // Duplicada pelo ID: deve ser deduplicada!
      nota: '100023456',
      tipo: 'NM',
      sala: 'S1',
      local: 'TSD',
      descricao: 'DUPLICADA',
      dataVencimento: DateTime(y, m, 15),
    ),
    NotaSAP(
      id: 'n-2',
      nota: '100023457',
      tipo: 'M2',
      sala: 'S2',
      local: 'TSD',
      descricao: 'Vazamento de óleo isolante no radiador 05T2',
      dataVencimento: DateTime(y, m, 15),
      diasRestantes: 15,
    ),
    NotaSAP(
      id: 'n-3',
      nota: '100023458',
      tipo: 'M1',
      local: 'THE',
      descricao: 'Ponto quente em seccionadora 29E1',
      dataVencimento: DateTime(y, m, 15),
      diasRestantes: 60,
    ),
    NotaSAP(
      id: 'n-4',
      nota: '100023459',
      tipo: 'NM',
      local: 'TSA',
      descricao: 'Inspeção de relé Buchholz 01T1',
      dataVencimento: DateTime(y, m, 15),
      diasRestantes: 120,
    ),
    NotaSAP(
      id: 'n-5',
      nota: '100023460',
      tipo: 'M2',
      local: 'IMP',
      descricao: 'Troca de sílica gel conservador',
      dataVencimento: DateTime(y, m, 15),
    ),
    // 6ª semana em agosto/2026 (dia 31 cai na segunda-feira da 6ª linha)
    NotaSAP(
      id: 'n-31',
      nota: '100023431',
      tipo: 'NM',
      sala: 'S3',
      local: 'TSD',
      descricao: 'Nota na última semana do mês de seis semanas (dia 31)',
      dataVencimento: DateTime(y, m, 31),
    ),
    // Sem data de vencimento: nunca deve aparecer na grade nem na lista do dia
    NotaSAP(
      id: 'n-sem-venc',
      nota: '100099999',
      tipo: 'NM',
      local: 'THE',
      descricao: 'Nota sem vencimento',
      dataVencimento: null,
    ),
  ];
}

Future<Map<String, Map<String, String>>> _defaultFakeLinksLoader(
  List<String> ids,
) async {
  return {
    if (ids.contains('n-1'))
      'n-1': {
        'tarefa_id': 't-100',
        'tarefa_nome':
            'TSD: PMM trafo 05T2 — substituição de para-raios e verificação de aterramento',
        'tarefa_status': 'AGUARDANDO PROGRAMAÇÃO',
        'tarefa_coordenador': 'LEONARDO SILVA',
        'tarefa_executores': 'JOÃO PEDRO, MARCOS ANTÔNIO, CARLOS EDUARDO',
        'tarefa_data_inicio': '2026-08-15',
        'tarefa_data_fim': '2026-08-16',
      },
  };
}

Future<void> _navigateToMonth(WidgetTester tester, DateTime targetMonth) async {
  final now = DateTime.now();
  final diffMonths =
      (targetMonth.year - now.year) * 12 + (targetMonth.month - now.month);
  final navIcon = diffMonths >= 0 ? Icons.chevron_right : Icons.chevron_left;
  for (var i = 0; i < diffMonths.abs(); i++) {
    await tester.tap(find.byIcon(navIcon));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  final targetMonth = DateTime(2026, 8, 1); // Agosto 2026: mês de 6 semanas

  testWidgets(
    'Claro estreito 360/390 px com texto 160%: estado compacto legível, 6 semanas, foco, lista completa de 5 e zero overflow',
    (tester) async {
      await tester.runAsync(loadRealTestFonts);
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

      final notas = _fixtureNotas(targetMonth);
      NotaSAP? tappedNota;

      Future<void> mountClaro({
        required Size size,
        required double textScale,
        required String keyId,
      }) async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(keyId),
            debugShowCheckedModeBanner: false,
            theme: _withRealFonts(TaskFlowTheme.light()),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: NotasSAPCalendarView(
                notas: notas,
                taskLinksLoader: _defaultFakeLinksLoader,
                onNotaTap: (nota) => tappedNota = nota,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await _navigateToMonth(tester, targetMonth);
      }

      // 1) 390x844 com texto 160%: contagem legível sem "100...", 6ª semana inteira, foco e lista completa
      await mountClaro(
        size: const Size(390, 844),
        textScale: 1.6,
        keyId: 'claro-390-160',
      );

      expect(find.text('Agosto 2026'), findsOneWidget);
      expect(find.text('Por data de vencimento'), findsOneWidget);
      expect(
        find.text('Notas posicionadas pela Data de Vencimento'),
        findsNothing,
      );
      expect(find.textContaining('100099999'), findsNothing);
      // Não exibe distintivos truncados de código na grade estreita do Claro
      expect(find.textContaining('100023456'), findsNothing);
      expect(find.textContaining('100023431'), findsNothing);

      // Contagem compacta e legível no dia 15 (5 notas deduplicadas) e dia 31 (1 nota)
      final day15CountFinder =
          find.byKey(const ValueKey('notas-cal-compact-count-15'));
      final day31CountFinder =
          find.byKey(const ValueKey('notas-cal-compact-count-31'));
      expect(day15CountFinder, findsOneWidget);
      expect(day31CountFinder, findsOneWidget);
      expect(
        find.descendant(of: day15CountFinder, matching: find.text('5')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: day31CountFinder, matching: find.text('1')),
        findsOneWidget,
      );
      // Indicador visual de tarefa vinculada no dia 15
      expect(
        find.byKey(const ValueKey('notas-cal-compact-link-dot-15-0')),
        findsOneWidget,
      );

      // Fonte ampliada preservada (sem reduzir fonte nem anular textScaler)
      final day15CountText = tester.widget<Text>(
        find.descendant(of: day15CountFinder, matching: find.byType(Text)),
      );
      expect(day15CountText.style?.fontSize, greaterThanOrEqualTo(11.0));
      final countElement = tester.element(day15CountFinder);
      expect(MediaQuery.textScalerOf(countElement).scale(10.0), closeTo(16.0, 0.01));

      // Semântica descritiva completa para leitura assistiva
      expect(
        find.bySemanticsLabel(
          RegExp(
            r'Dia 15, 5 notas, 1 com tarefa vinculada\. Toque para abrir a lista completa\.',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          RegExp(r'Dia 31, 1 nota\. Toque para abrir a lista completa\.'),
        ),
        findsOneWidget,
      );

      // 6ª semana (dia 31) totalmente dentro dos limites da GridView e da viewport
      final gridRect = tester.getRect(find.byType(GridView));
      final day31CellRect = tester.getRect(
        find.byKey(const ValueKey('notas-cal-day-31')),
      );
      expect(day31CellRect.bottom, lessThanOrEqualTo(gridRect.bottom + 0.5));
      expect(day31CellRect.bottom, lessThanOrEqualTo(844.0));

      // Foco de teclado na célula do dia 15 com token TFDS e abertura da lista via Enter
      final day15InkWell = tester.widget<InkWell>(
        find.byKey(const ValueKey('notas-cal-day-15')),
      );
      expect(day15InkWell.focusColor, TFSemanticColors.light().focus);
      final day15FocusNode = Focus.of(tester.element(day15CountFinder));
      day15FocusNode.requestFocus();
      await tester.pumpAndSettle();
      expect(day15FocusNode.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Notas do dia 15/08/2026'), findsOneWidget);
      await tester.tap(find.byTooltip('Fechar lista do dia'));
      await tester.pumpAndSettle();

      // 2) 360x780 com texto 160%: abertura por toque, lista completa de 5 notas, texto longo, status longo e onNotaTap
      await mountClaro(
        size: const Size(360, 780),
        textScale: 1.6,
        keyId: 'claro-360-160',
      );

      expect(find.text('Por data de vencimento'), findsOneWidget);
      final grid360Rect = tester.getRect(find.byType(GridView));
      final day31Cell360Rect = tester.getRect(
        find.byKey(const ValueKey('notas-cal-day-31')),
      );
      expect(
        day31Cell360Rect.bottom,
        lessThanOrEqualTo(grid360Rect.bottom + 0.5),
      );
      expect(day31Cell360Rect.bottom, lessThanOrEqualTo(780.0));

      // Abre lista completa do dia 15 por toque
      await tester.tap(find.byKey(const ValueKey('notas-cal-day-15')));
      await tester.pumpAndSettle();

      expect(find.text('Notas do dia 15/08/2026'), findsOneWidget);
      expect(find.text('Nota: 100023456'), findsOneWidget);
      expect(find.text('AGUARDANDO PROGRAMAÇÃO'), findsOneWidget);
      expect(
        find.textContaining('TSD: PMM trafo 05T2'),
        findsOneWidget,
      );
      expect(find.textContaining('JOÃO PEDRO'), findsOneWidget);
      expect(find.textContaining('LEONARDO SILVA'), findsOneWidget);
      expect(find.textContaining('DUPLICADA'), findsNothing);
      expect(find.textContaining('100099999'), findsNothing);

      final sheetScrollable = find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      );
      for (final numero in [
        '100023457',
        '100023458',
        '100023459',
        '100023460',
      ]) {
        await tester.scrollUntilVisible(
          find.text('Nota: $numero'),
          180,
          scrollable: sheetScrollable,
        );
        expect(find.text('Nota: $numero'), findsOneWidget);
      }

      // Aciona onNotaTap a partir da lista completa
      await tester.tap(find.text('Nota: 100023460'));
      await tester.pumpAndSettle();
      expect(tappedNota?.id, 'n-5');

      // 3) 390x844 com texto 100%: subtítulo completo preservado onde cabe
      await mountClaro(
        size: const Size(390, 844),
        textScale: 1.0,
        keyId: 'claro-390-100',
      );
      expect(
        find.text('Notas posicionadas pela Data de Vencimento'),
        findsOneWidget,
      );

      expect(capturedErrors, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Preserva desktop Claro (1440 px), Escuro e AXIA sem ativar modo compacto estreito',
    (tester) async {
      await tester.runAsync(loadRealTestFonts);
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

      final notas = _fixtureNotas(targetMonth);

      Future<void> verifyOriginalPath({
        required String id,
        required ThemeData theme,
        required Size size,
        double textScale = 1.0,
      }) async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(id),
            debugShowCheckedModeBanner: false,
            theme: _withRealFonts(theme),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: NotasSAPCalendarView(
                notas: notas,
                taskLinksLoader: _defaultFakeLinksLoader,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await _navigateToMonth(tester, targetMonth);

        expect(
          find.text('Notas posicionadas pela Data de Vencimento'),
          findsOneWidget,
        );
        expect(find.text('Por data de vencimento'), findsNothing);
        expect(
          find.byKey(const ValueKey('notas-cal-compact-count-15')),
          findsNothing,
        );
        expect(find.textContaining('100023456'), findsOneWidget);
        expect(find.textContaining('100023431'), findsOneWidget);
        expect(find.text('+2'), findsOneWidget);
        expect(find.textContaining('100099999'), findsNothing);
      }

      // Claro desktop 1440 px
      await verifyOriginalPath(
        id: 'claro-desktop-1440',
        theme: TaskFlowTheme.light(),
        size: const Size(1440, 900),
      );

      // Escuro estreito 390 px 160% e desktop 1440 px
      await verifyOriginalPath(
        id: 'escuro-390-160',
        theme: TaskFlowTheme.dark(),
        size: const Size(390, 844),
        textScale: 1.6,
      );
      await verifyOriginalPath(
        id: 'escuro-1440',
        theme: TaskFlowTheme.dark(),
        size: const Size(1440, 900),
      );

      // AXIA estreito 390 px 160% e desktop 1440 px
      await verifyOriginalPath(
        id: 'axia-390-160',
        theme: TaskFlowTheme.axia(),
        size: const Size(390, 844),
        textScale: 1.6,
      );
      await verifyOriginalPath(
        id: 'axia-1440',
        theme: TaskFlowTheme.axia(),
        size: const Size(1440, 900),
      );

      expect(capturedErrors, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Claro estreito preserva regras de prefetch (vazio, retry após erro assíncrono/síncrono, reuso in-flight e troca de filtro)',
    (tester) async {
      await tester.runAsync(loadRealTestFonts);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 844);

      final singleNota = [
        NotaSAP(
          id: 'n-async',
          nota: '100055555',
          tipo: 'NM',
          local: 'TSD',
          descricao: 'Nota de teste de ciclo de carregamento no Claro',
          dataVencimento: DateTime(2026, 8, 15),
          diasRestantes: 15,
        ),
      ];

      Widget buildApp({
        required Key key,
        required Widget homeBody,
      }) {
        return MaterialApp(
          key: key,
          debugShowCheckedModeBanner: false,
          theme: _withRealFonts(TaskFlowTheme.light()),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.6),
            ),
            child: child!,
          ),
          home: Scaffold(body: homeBody),
        );
      }

      // 1) Resposta vazia estabiliza em chamada única (sem loop)
      var emptyCalls = 0;
      await tester.pumpWidget(
        buildApp(
          key: const ValueKey('claro-empty'),
          homeBody: NotasSAPCalendarView(
            notas: singleNota,
            taskLinksLoader: (ids) async {
              emptyCalls++;
              return {};
            },
          ),
        ),
      );
      await _navigateToMonth(tester, targetMonth);
      expect(emptyCalls, 1);

      // 2) Falha assíncrona não entra em loop; abrir dia 15 refaz tentativa e recupera vínculo
      var retryCalls = 0;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pumpWidget(
        buildApp(
          key: const ValueKey('claro-retry-async'),
          homeBody: NotasSAPCalendarView(
            notas: singleNota,
            taskLinksLoader: (ids) async {
              retryCalls++;
              if (retryCalls == 1) {
                throw Exception('Falha transitória simulada');
              }
              return {
                'n-async': {
                  'tarefa_id': 't-rec',
                  'tarefa_nome': 'Tarefa recuperada no Claro',
                  'tarefa_status': 'PROG',
                },
              };
            },
          ),
        ),
      );
      await _navigateToMonth(tester, targetMonth);
      expect(retryCalls, 1);
      await tester.tap(find.byKey(const ValueKey('notas-cal-day-15')));
      await tester.pumpAndSettle();
      expect(retryCalls, 2);
      expect(find.textContaining('Tarefa recuperada no Claro'), findsOneWidget);

      // 3) Reuso de consulta in-flight ao abrir o dia antes da conclusão
      final completer = Completer<Map<String, Map<String, String>>>();
      var pendingCalls = 0;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pumpWidget(
        buildApp(
          key: const ValueKey('claro-inflight'),
          homeBody: NotasSAPCalendarView(
            notas: singleNota,
            taskLinksLoader: (ids) {
              pendingCalls++;
              return completer.future;
            },
          ),
        ),
      );
      final now = DateTime.now();
      final diffMonths =
          (targetMonth.year - now.year) * 12 + (targetMonth.month - now.month);
      final navIcon = diffMonths >= 0 ? Icons.chevron_right : Icons.chevron_left;
      for (var i = 0; i < diffMonths.abs(); i++) {
        await tester.tap(find.byIcon(navIcon));
        await tester.pump();
      }
      expect(pendingCalls, 1);
      await tester.tap(find.byKey(const ValueKey('notas-cal-day-15')));
      await tester.pump();
      completer.complete({
        'n-async': {
          'tarefa_id': 't-inflight',
          'tarefa_nome': 'Tarefa in-flight reaproveitada',
          'tarefa_status': 'CONC',
        },
      });
      await tester.pumpAndSettle();
      expect(pendingCalls, 1);
      expect(
        find.textContaining('Tarefa in-flight reaproveitada'),
        findsOneWidget,
      );

      // 4) Falha síncrona antes do primeiro await não bloqueia nova tentativa
      var syncFailCalls = 0;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pumpWidget(
        buildApp(
          key: const ValueKey('claro-sync-fail'),
          homeBody: NotasSAPCalendarView(
            notas: singleNota,
            taskLinksLoader: (ids) {
              syncFailCalls++;
              if (syncFailCalls == 1) {
                throw StateError('Falha síncrona simulada');
              }
              return Future.value({
                'n-async': {
                  'tarefa_id': 't-sync',
                  'tarefa_nome': 'Tarefa recuperada após erro síncrono',
                  'tarefa_status': 'PROG',
                },
              });
            },
          ),
        ),
      );
      await _navigateToMonth(tester, targetMonth);
      expect(syncFailCalls, 1);
      await tester.tap(find.byKey(const ValueKey('notas-cal-day-15')));
      await tester.pumpAndSettle();
      expect(syncFailCalls, 2);
      expect(
        find.textContaining('Tarefa recuperada após erro síncrono'),
        findsOneWidget,
      );

      // 5) Troca de filtro do pai após prefetch atualiza contagem e lista preservando vínculo
      final allNotas = _fixtureNotas(targetMonth);
      final notasNotifier = ValueNotifier<List<NotaSAP>>(allNotas);
      addTearDown(notasNotifier.dispose);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pumpWidget(
        buildApp(
          key: const ValueKey('claro-filter'),
          homeBody: ValueListenableBuilder<List<NotaSAP>>(
            valueListenable: notasNotifier,
            builder: (_, list, __) => NotasSAPCalendarView(
              notas: list,
              taskLinksLoader: _defaultFakeLinksLoader,
            ),
          ),
        ),
      );
      await _navigateToMonth(tester, targetMonth);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('notas-cal-compact-count-15')),
          matching: find.text('5'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('notas-cal-compact-count-31')),
        findsOneWidget,
      );

      // Remove n-31 (dia 31) e n-2 (dia 15)
      notasNotifier.value =
          allNotas.where((n) => n.id != 'n-31' && n.id != 'n-2').toList();
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('notas-cal-compact-count-31')),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('notas-cal-compact-count-15')),
          matching: find.text('4'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('notas-cal-day-15')));
      await tester.pumpAndSettle();
      expect(find.text('Nota: 100023457'), findsNothing);
      expect(find.text('Nota: 100023456'), findsOneWidget);
      expect(find.textContaining('TSD: PMM trafo 05T2'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
