import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/config/supabase_config.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/widgets/notas_sap_calendar_view.dart';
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

List<NotaSAP> _fixtureNotas(DateTime month) {
  final y = month.year;
  final m = month.month;
  return [
    // Dia 15: dia denso (5 notas > 3) + 1 duplicada pelo ID 'n-1'
    NotaSAP(
      id: 'n-1',
      nota: '100023456',
      tipo: 'NM',
      sala: 'S1',
      local: 'TSD',
      textPrioridade: 'Alta',
      descricao: 'Substituição de para-raios fase A 74T2 com ensaio dielétrico',
      dataVencimento: DateTime(y, m, 15),
    ),
    NotaSAP(
      id: 'n-1', // ID repetido — deve ser deduplicado!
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
    // Última semana (dia 31 em agosto/2026 — 6ª linha!)
    NotaSAP(
      id: 'n-31',
      nota: '100023431',
      tipo: 'NM',
      sala: 'S3',
      local: 'TSD',
      descricao: 'Nota na última semana (dia 31)',
      dataVencimento: DateTime(y, m, 31),
    ),
    // Sem data de vencimento — não deve aparecer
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

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.llfbandit.app_links/events'),
      (call) async => null,
    );
    try {
      await SupabaseConfig.initialize();
    } catch (_) {}
  });

  final phase = const String.fromEnvironment('PHASE', defaultValue: 'depois');
  final outDir =
      'docs/design/taskflow-design-2.0/live_audit/frente3a_notas_calendar/$phase';

  testWidgets('Renderizar NotasSAPCalendarView ($phase) — 3 temas, 6 semanas e modal dia 15', (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final targetMonth = DateTime(2026, 8, 1); // 6 semanas
    final notas = _fixtureNotas(targetMonth);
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
              body: NotasSAPCalendarView(
                notas: notas,
                taskLinksLoader: (ids) async => {
                  if (ids.contains('n-1'))
                    'n-1': {
                      'tarefa_id': 't-100',
                      'tarefa_nome': 'TSD: PMM trafo 05T2',
                      'tarefa_status': 'PROG',
                      'tarefa_coordenador': 'LEONARDO',
                      'tarefa_executores': 'JOÃO PEDRO, MARCOS',
                      'tarefa_data_inicio': '2026-08-15',
                      'tarefa_data_fim': '2026-08-16',
                    },
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      final navIcon =
          diffMonths >= 0 ? Icons.chevron_right : Icons.chevron_left;
      for (var i = 0; i < diffMonths.abs(); i++) {
        await tester.tap(find.byIcon(navIcon));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
      }
      await tester.pumpAndSettle();
      return key;
    }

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
      expect(find.textContaining('100099999'), findsNothing);
      await _savePng(tester, key, '$outDir/notas_cal_${entry.key}_1440.png');
    }

    final k1366 = await mount(
      id: '$phase-escuro-1366-125',
      theme: TaskFlowTheme.dark(),
      size: const Size(1366, 768),
      textScale: 1.25,
    );
    await _savePng(tester, k1366, '$outDir/notas_cal_escuro_1366_escala125.png');

    // Modal do dia 15 (capturado via RepaintBoundary externo)
    final modalKey = await mount(
      id: '$phase-modal-dia15',
      theme: TaskFlowTheme.dark(),
      size: const Size(1440, 900),
    );
    await tester.tap(find.textContaining('100023456').first);
    await tester.pumpAndSettle();
    expect(find.text('Notas do dia 15/08/2026'), findsOneWidget);
    expect(find.textContaining('TSD: PMM trafo 05T2'), findsOneWidget);
    await _savePng(tester, modalKey, '$outDir/notas_cal_dia15_sheet_escuro_1440.png');
  });

  testWidgets('Frente 3A: filtro pai após prefetch, deduplicação, 6ª semana (célula inteira) e onNotaTap', (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1366, 768);

    final targetMonth = DateTime(2026, 8, 1);
    final now = DateTime.now();
    final diffMonths =
        (targetMonth.year - now.year) * 12 + (targetMonth.month - now.month);
    final allNotas = _fixtureNotas(targetMonth);
    final notasNotifier = ValueNotifier<List<NotaSAP>>(allNotas);
    NotaSAP? tappedNota;

    Future<Map<String, Map<String, String>>> fakeLoader(List<String> ids) async {
      return {
        for (final id in ids)
          if (id == 'n-1' || id == 'n-31')
            id: {
              'tarefa_id': 't-$id',
              'tarefa_nome': 'Tarefa vinculada $id',
              'tarefa_status': 'PROG',
            },
      };
    }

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
          body: ValueListenableBuilder<List<NotaSAP>>(
            valueListenable: notasNotifier,
            builder: (_, list, __) => NotasSAPCalendarView(
              notas: list,
              taskLinksLoader: fakeLoader,
              onNotaTap: (n) => tappedNota = n,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Mês anterior'), findsOneWidget);
    expect(find.byTooltip('Próximo mês'), findsOneWidget);
    expect(
      find.text('Notas posicionadas pela Data de Vencimento'),
      findsOneWidget,
    );

    final navIcon = diffMonths >= 0 ? Icons.chevron_right : Icons.chevron_left;
    for (var i = 0; i < diffMonths.abs(); i++) {
      await tester.tap(find.byIcon(navIcon));
      await tester.pumpAndSettle();
    }

    // Deduplicação por ID: 5 únicas no dia 15 -> "+2" (e não "+3"!)
    expect(find.text('+2'), findsOneWidget);
    // Nota sem vencimento não aparece
    expect(find.textContaining('100099999'), findsNothing);
    // Nota da 6ª semana (dia 31) presente e CÉLULA INTEIRA dentro da GridView
    expect(find.textContaining('100023431'), findsOneWidget);
    final gridRect = tester.getRect(find.byType(GridView));
    final day31CellRect = tester.getRect(
      find.ancestor(of: find.text('31'), matching: find.byType(InkWell)).first,
    );
    expect(day31CellRect.bottom, lessThanOrEqualTo(gridRect.bottom + 0.5));
    expect(day31CellRect.bottom, lessThanOrEqualTo(768.0));

    // Simula mudança de filtro da tela pai DEPOIS do carregamento dos vínculos:
    // remove n-31 (dia 31) e n-2 (dia 15).
    notasNotifier.value =
        allNotas.where((n) => n.id != 'n-31' && n.id != 'n-2').toList();
    await tester.pumpAndSettle();

    expect(find.textContaining('100023431'), findsNothing);
    expect(find.textContaining('100023457'), findsNothing);
    expect(find.text('+1'), findsOneWidget); // agora só 4 únicas no dia 15!

    // Abre dia 15 e verifica lista filtrada + vínculo preservado + onNotaTap
    await tester.tap(find.textContaining('100023456').first);
    await tester.pumpAndSettle();
    expect(find.text('Nota: 100023457'), findsNothing);
    expect(find.textContaining('Tarefa vinculada n-1'), findsOneWidget);
    await tester.tap(find.text('Nota: 100023456'));
    await tester.pumpAndSettle();
    expect(tappedNota?.id, 'n-1');
  });

  testWidgets('Frente 3A delta: resposta vazia sem loop, falha->sucesso ao reabrir e consulta pendente no modal', (tester) async {
    await tester.runAsync(() async => loadRealTestFonts());
    final targetMonth = DateTime(2026, 8, 1);
    final now = DateTime.now();
    final diffMonths =
        (targetMonth.year - now.year) * 12 + (targetMonth.month - now.month);
    final singleNota = [
      NotaSAP(
        id: 'n-async',
        nota: '100055555',
        tipo: 'NM',
        local: 'TSD',
        descricao: 'Nota teste async',
        dataVencimento: DateTime(2026, 8, 15),
        diasRestantes: 15,
      ),
    ];

    Future<void> goToAug2026() async {
      final navIcon = diffMonths >= 0 ? Icons.chevron_right : Icons.chevron_left;
      for (var i = 0; i < diffMonths.abs(); i++) {
        await tester.tap(find.byIcon(navIcon));
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    // 1) Resposta vazia estabiliza sem loop (chamada única!)
    var emptyCalls = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: _withRealFonts(TaskFlowTheme.dark()),
        home: Scaffold(
          body: NotasSAPCalendarView(
            notas: singleNota,
            taskLinksLoader: (ids) async {
              emptyCalls++;
              return {};
            },
          ),
        ),
      ),
    );
    await goToAug2026();
    expect(emptyCalls, 1);

    // 2) Falha transitória não dispara em loop, mas reabrir o dia tenta novamente e recupera
    var retryCalls = 0;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('retry-test'),
        theme: _withRealFonts(TaskFlowTheme.dark()),
        home: Scaffold(
          body: NotasSAPCalendarView(
            notas: singleNota,
            taskLinksLoader: (ids) async {
              retryCalls++;
              if (retryCalls == 1) {
                throw Exception('Falha transitória simulada');
              }
              return {
                'n-async': {
                  'tarefa_id': 't-rec',
                  'tarefa_nome': 'Tarefa recuperada após falha',
                  'tarefa_status': 'PROG',
                },
              };
            },
          ),
        ),
      ),
    );
    await goToAug2026();
    expect(retryCalls, 1); // não ficou em loop!
    await tester.tap(find.textContaining('100055555').first);
    await tester.pumpAndSettle();
    expect(retryCalls, 2);
    expect(find.textContaining('Tarefa recuperada após falha'), findsOneWidget);

    // 3) Abertura do dia durante consulta pendente aguarda a requisição em andamento
    final completer = Completer<Map<String, Map<String, String>>>();
    var pendingCalls = 0;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('pending-test'),
        theme: _withRealFonts(TaskFlowTheme.dark()),
        home: Scaffold(
          body: NotasSAPCalendarView(
            notas: singleNota,
            taskLinksLoader: (ids) {
              pendingCalls++;
              return completer.future;
            },
          ),
        ),
      ),
    );
    final navIcon = diffMonths >= 0 ? Icons.chevron_right : Icons.chevron_left;
    for (var i = 0; i < diffMonths.abs(); i++) {
      await tester.tap(find.byIcon(navIcon));
      await tester.pump();
    }
    expect(pendingCalls, 1);
    await tester.tap(find.textContaining('100055555').first);
    await tester.pump();
    // Completa a consulta pendente — não dispara uma segunda chamada!
    completer.complete({
      'n-async': {
        'tarefa_id': 't-pend',
        'tarefa_nome': 'Tarefa da requisição pendente',
        'tarefa_status': 'CONC',
      },
    });
    await tester.pumpAndSettle();
    expect(pendingCalls, 1);
    expect(find.textContaining('Tarefa da requisição pendente'), findsOneWidget);

    // 4) Falha SÍNCRONA antes do primeiro await não deixa _inFlightLoads preso
    var syncFailCalls = 0;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('sync-fail-test'),
        theme: _withRealFonts(TaskFlowTheme.dark()),
        home: Scaffold(
          body: NotasSAPCalendarView(
            notas: singleNota,
            taskLinksLoader: (ids) {
              syncFailCalls++;
              if (syncFailCalls == 1) {
                throw StateError('Falha síncrona antes do primeiro await');
              }
              return Future.value({
                'n-async': {
                  'tarefa_id': 't-sync-rec',
                  'tarefa_nome': 'Tarefa recuperada após falha síncrona',
                  'tarefa_status': 'PROG',
                },
              });
            },
          ),
        ),
      ),
    );
    await goToAug2026();
    expect(syncFailCalls, 1); // não ficou em loop!
    await tester.tap(find.textContaining('100055555').first);
    await tester.pumpAndSettle();
    expect(syncFailCalls, 2);
    expect(
      find.textContaining('Tarefa recuperada após falha síncrona'),
      findsOneWidget,
    );
  });
}
