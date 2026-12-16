import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/services/screen_filter_cache_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/notas_sap_dashboard_view.dart';
import 'package:task2026/widgets/notas_sap_view.dart';
import 'package:task2026/widgets/ordem_dashboard_view.dart';
import 'package:task2026/widgets/ordem_view.dart';

import '../helpers/real_font_loader.dart';

class _OfflineSupabaseHttpClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final body = request.url.path.endsWith('/status')
        ? jsonEncode([
            {
              'id': 'st_1',
              'codigo': 'PROG',
              'status': 'Programada',
              'cor': '#2563EB',
            },
          ])
        : '[]';
    final bytes = utf8.encode(body);
    return http.StreamedResponse(
      Stream<List<int>>.value(bytes),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
}

ThemeData _realFontTheme(AppTheme appTheme) {
  final base = TaskFlowTheme.getThemeData(appTheme);
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
  );
}

List<NotaSAP> _criarNotasTeste() {
  return [
    // Programada via notasProgramadasIds (vence em Dez/2026)
    NotaSAP(
      id: 'n-dez-prog',
      nota: '10000001',
      tipo: 'PM',
      textPrioridade: 'Alta',
      gpm: 'GPM-A',
      descricao: 'PD Inspeção programada dezembro',
      local: 'SE NORTE',
      statusSistema: 'MSPR',
      dataVencimento: DateTime(2026, 12, 20),
      diasRestantes: 4,
    ),
    // Não programada (vence em Jan/2027)
    NotaSAP(
      id: 'n-jan27-naoprog-1',
      nota: '10000002',
      tipo: 'PM',
      textPrioridade: 'Alta',
      gpm: 'GPM-A',
      descricao: 'MT Inspeção janeiro 2027 - A',
      local: 'SE NORTE',
      statusSistema: 'MSPN',
      dataVencimento: DateTime(2027, 1, 10),
      diasRestantes: 25,
    ),
    // Não programada (vence em Jan/2027)
    NotaSAP(
      id: 'n-jan27-naoprog-2',
      nota: '10000003',
      tipo: 'PM',
      textPrioridade: 'Média',
      gpm: 'GPM-B',
      descricao: 'MT Inspeção janeiro 2027 - B',
      local: 'SE SUL',
      statusSistema: 'MSPN',
      dataVencimento: DateTime(2027, 1, 22),
      diasRestantes: 37,
    ),
    // Programada via tarefaId (vence em Mar/2027)
    NotaSAP(
      id: 'n-mar27-prog-tarefaid',
      nota: '10000004',
      tipo: 'NP',
      textPrioridade: 'Baixa',
      gpm: 'GPM-B',
      descricao: 'TR Roçagem março 2027',
      local: 'SE LESTE',
      statusSistema: 'MSPR',
      tarefaId: 'task-4',
      dataVencimento: DateTime(2027, 3, 5),
      diasRestantes: 79,
    ),
    // Não programada anterior ao mês atual (Nov/2026)
    NotaSAP(
      id: 'n-nov26-naoprog',
      nota: '10000005',
      tipo: 'PM',
      textPrioridade: 'Média',
      gpm: 'GPM-A',
      descricao: 'PD Nota vencida novembro 2026',
      local: 'SE OESTE',
      statusSistema: 'MSPN',
      dataVencimento: DateTime(2026, 11, 15),
      diasRestantes: -31,
    ),
    // Não programada após a janela de 12 meses (Jan/2028)
    NotaSAP(
      id: 'n-jan28-naoprog',
      nota: '10000006',
      tipo: 'PM',
      textPrioridade: 'Baixa',
      gpm: 'GPM-C',
      descricao: 'MT Nota futura janeiro 2028',
      local: 'SE SUL',
      statusSistema: 'MSPN',
      dataVencimento: DateTime(2028, 1, 12),
      diasRestantes: 392,
    ),
  ];
}

List<Ordem> _criarOrdensTeste(DateTime hoje) {
  return [
    Ordem(
      id: 'ord-prog-1',
      ordem: '41000001',
      inicioBase: DateTime(2026, 12, 10),
      fimBase: DateTime(2026, 12, 18),
      tolerancia: DateTime(2026, 12, 28),
      tipo: 'PREV',
      statusSistema: 'LIB',
      textoBreve: 'Ordem programada 1',
      local: 'SE NORTE',
      gpm: 'GPM-1',
      dataImportacao: hoje,
    ),
    Ordem(
      id: 'ord-nao-prog-1',
      ordem: '41000002',
      inicioBase: DateTime(2026, 12, 12),
      fimBase: DateTime(2026, 12, 20),
      tolerancia: DateTime(2027, 1, 15),
      tipo: 'PREV',
      statusSistema: 'ABER',
      textoBreve: 'Ordem não programada 1',
      local: 'SE NORTE',
      gpm: 'GPM-1',
      dataImportacao: hoje,
    ),
    Ordem(
      id: 'ord-nao-prog-2',
      ordem: '41000003',
      inicioBase: DateTime(2026, 12, 14),
      fimBase: DateTime(2026, 12, 22),
      tolerancia: DateTime(2027, 1, 25),
      tipo: 'CORR',
      statusSistema: 'ABER',
      textoBreve: 'Ordem não programada 2',
      local: 'SE SUL',
      gpm: 'GPM-2',
      dataImportacao: hoje,
    ),
  ];
}

Finder _ordemKpiCard(Finder dashboard, String title) {
  return find
      .ancestor(
        of: find.descendant(of: dashboard, matching: find.text(title)),
        matching: find.byType(Tooltip),
      )
      .first;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    try {
      await Supabase.initialize(
        url: 'https://offline.invalid',
        anonKey: 'offline-test-key',
        authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
        httpClient: _OfflineSupabaseHttpClient(),
      );
    } catch (_) {}
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    ScreenFilterCacheService.instance.saveFilters('notas_sap', {});
    ScreenFilterCacheService.instance.saveFilters('ordens', {});
    await ThemeService.saveTheme(AppTheme.light);
  });

  group('R53 — Filtros de Programação e Virada de Ano nos Dashboards SAP', () {
    testWidgets(
      'NotasSAPView em Dashboard exibe filtros rápidos Todas / Programadas / Não Programadas e filtra notas entregues',
      (tester) async {
        await tester.runAsync(loadRealTestFonts);
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final notas = _criarNotasTeste();
        final programadasIniciais = <String, List<Map<String, dynamic>>>{
          'n-dez-prog': [
            {'tarefa': {'id': 'task-1', 'status': 'PROG'}},
          ],
        };

        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: _realFontTheme(AppTheme.light),
            home: NotasSAPView(
              notasIniciais: notas,
              notasProgramadasIniciais: programadasIniciais,
              modoVisualizacao: 'dashboard',
              clock: () => DateTime(2026, 12, 16),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final dashboardFinder = find.byType(NotasSAPDashboardView);
        expect(dashboardFinder, findsOneWidget);
        expect(find.text('Não Programadas'), findsOneWidget);
        expect(find.text('Programadas'), findsOneWidget);

        // Inicialmente mostra todas as 6 notas
        expect(
          tester.widget<NotasSAPDashboardView>(dashboardFinder).notas.length,
          6,
        );

        // Filtrar apenas Não Programadas (exclui n-dez-prog e n-mar27-prog-tarefaid)
        await tester.tap(find.text('Não Programadas'));
        await tester.pumpAndSettle();

        final idsNaoProg = tester
            .widget<NotasSAPDashboardView>(dashboardFinder)
            .notas
            .map((n) => n.id)
            .toList();
        expect(
          idsNaoProg,
          unorderedEquals([
            'n-jan27-naoprog-1',
            'n-jan27-naoprog-2',
            'n-nov26-naoprog',
            'n-jan28-naoprog',
          ]),
        );

        // Filtrar apenas Programadas (inclui id em notasProgramadasIds e nota com tarefaId)
        await tester.tap(find.text('Programadas'));
        await tester.pumpAndSettle();

        final idsProg = tester
            .widget<NotasSAPDashboardView>(dashboardFinder)
            .notas
            .map((n) => n.id)
            .toList();
        expect(
          idsProg,
          unorderedEquals(['n-dez-prog', 'n-mar27-prog-tarefaid']),
        );

        // Voltar para Todas (segundo grupo 'Todas', referente a programacaoSegments)
        await tester.tap(find.text('Todas').at(1));
        await tester.pumpAndSettle();

        expect(
          tester.widget<NotasSAPDashboardView>(dashboardFinder).notas.length,
          6,
        );
      },
    );

    testWidgets(
      'NotasSAPView em largura compacta expõe tooltips nos botões de programação no Dashboard',
      (tester) async {
        await tester.runAsync(loadRealTestFonts);
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: _realFontTheme(AppTheme.light),
            home: NotasSAPView(
              notasIniciais: _criarNotasTeste(),
              notasProgramadasIniciais: const {
                'n-dez-prog': [
                  {'tarefa': {'id': 'task-1', 'status': 'PROG'}},
                ],
              },
              modoVisualizacao: 'dashboard',
              clock: () => DateTime(2026, 12, 16),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byTooltip('Programadas'), findsOneWidget);
        expect(find.byTooltip('Não Programadas'), findsOneWidget);

        await tester.tap(find.byTooltip('Não Programadas'));
        await tester.pumpAndSettle();

        final dashboard =
            tester.widget<NotasSAPDashboardView>(find.byType(NotasSAPDashboardView));
        expect(dashboard.notas.length, 4);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'OrdemView em Dashboard atualiza KPIs imediatamente ao filtrar Não Programadas e Programadas',
      (tester) async {
        await tester.runAsync(loadRealTestFonts);
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final hoje = DateTime(2026, 12, 16);
        final ordens = _criarOrdensTeste(hoje);

        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: _realFontTheme(AppTheme.light),
            home: OrdemView(
              ordensIniciais: ordens,
              ordensProgramadasIniciais: const {
                'ord-prog-1': [
                  {'tarefa': {'id': 't1', 'status': 'PROG'}},
                ],
              },
              dataInicioInicial: DateTime(2026, 12, 1),
              dataFimInicial: DateTime(2027, 2, 1),
              modoVisualizacao: 'dashboard',
              clock: () => hoje,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final dashboardFinder = find.byType(OrdemDashboardView);
        expect(dashboardFinder, findsOneWidget);

        expect(
          find.descendant(
            of: _ordemKpiCard(dashboardFinder, 'Total'),
            matching: find.text('3'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _ordemKpiCard(dashboardFinder, 'Programadas'),
            matching: find.text('1'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _ordemKpiCard(dashboardFinder, 'Não Prog.'),
            matching: find.text('2'),
          ),
          findsOneWidget,
        );

        // Filtrar Não Programadas
        await tester.tap(
          find.descendant(
            of: find.byType(SegmentedButton<String?>).at(1),
            matching: find.text('Não Programadas'),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          tester.widget<OrdemDashboardView>(dashboardFinder).ordens.map((o) => o.id).toList(),
          unorderedEquals(['ord-nao-prog-1', 'ord-nao-prog-2']),
        );
        expect(
          find.descendant(
            of: _ordemKpiCard(dashboardFinder, 'Total'),
            matching: find.text('2'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _ordemKpiCard(dashboardFinder, 'Programadas'),
            matching: find.text('0'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _ordemKpiCard(dashboardFinder, 'Não Prog.'),
            matching: find.text('2'),
          ),
          findsOneWidget,
        );

        // Filtrar Programadas
        await tester.tap(
          find.descendant(
            of: find.byType(SegmentedButton<String?>).at(1),
            matching: find.text('Programadas'),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          tester.widget<OrdemDashboardView>(dashboardFinder).ordens.map((o) => o.id).toList(),
          equals(['ord-prog-1']),
        );
        expect(
          find.descendant(
            of: _ordemKpiCard(dashboardFinder, 'Total'),
            matching: find.text('1'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _ordemKpiCard(dashboardFinder, 'Programadas'),
            matching: find.text('1'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _ordemKpiCard(dashboardFinder, 'Não Prog.'),
            matching: find.text('0'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'NotasSAPDashboardView em Dez/2026 exibe Próx. 12m (Dez/26..Nov/27) e alterna para 2027 e 2026 pelo seletor',
      (tester) async {
        await tester.runAsync(loadRealTestFonts);
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final notas = _criarNotasTeste();

        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: _realFontTheme(AppTheme.light),
            home: Scaffold(
              body: NotasSAPDashboardView(
                notas: notas,
                clock: () => DateTime(2026, 12, 16),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final cardFinder = find.byKey(NotasSAPDashboardView.vencimentoPorMesCardKey);
        await tester.ensureVisible(cardFinder);
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: cardFinder,
            matching: find.text('Notas por Vencimento (Próx. 12m)'),
          ),
          findsOneWidget,
        );

        const expectedBuckets = [
          ('Dez/26', '1'),
          ('Jan/27', '2'),
          ('Fev/27', '0'),
          ('Mar/27', '1'),
          ('Abr/27', '0'),
          ('Mai/27', '0'),
          ('Jun/27', '0'),
          ('Jul/27', '0'),
          ('Ago/27', '0'),
          ('Set/27', '0'),
          ('Out/27', '0'),
          ('Nov/27', '0'),
        ];

        for (final (label, countStr) in expectedBuckets) {
          final labelFinder = find.descendant(of: cardFinder, matching: find.text(label));
          expect(labelFinder, findsOneWidget, reason: 'Mês $label deve aparecer');
          final rowFinder = find.ancestor(of: labelFinder, matching: find.byType(Row)).first;
          expect(
            find.descendant(of: rowFinder, matching: find.text(countStr)),
            findsAtLeastNWidgets(1),
            reason: 'Contagem de $label deve ser $countStr',
          );
        }

        // Resumo discreto de notas fora da janela de 12 meses
        expect(
          find.descendant(of: cardFinder, matching: find.text('Anteriores: 1')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: cardFinder, matching: find.text('Após 12m: 1')),
          findsOneWidget,
        );

        // Alternar para 2027 pelo seletor
        await tester.tap(find.byKey(NotasSAPDashboardView.vencimentoPeriodoSelectorKey));
        await tester.pumpAndSettle();
        await tester.tap(find.text('2027').last);
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: cardFinder,
            matching: find.text('Notas que Vencem em 2027'),
          ),
          findsOneWidget,
        );
        final janRow2027 = find
            .ancestor(
              of: find.descendant(of: cardFinder, matching: find.text('Jan')),
              matching: find.byType(Row),
            )
            .first;
        expect(
          find.descendant(of: janRow2027, matching: find.text('2')),
          findsAtLeastNWidgets(1),
        );

        // Alternar para 2026 pelo seletor
        await tester.tap(find.byKey(NotasSAPDashboardView.vencimentoPeriodoSelectorKey));
        await tester.pumpAndSettle();
        await tester.tap(find.text('2026').last);
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: cardFinder,
            matching: find.text('Notas que Vencem em 2026'),
          ),
          findsOneWidget,
        );
        final novRow2026 = find
            .ancestor(
              of: find.descendant(of: cardFinder, matching: find.text('Nov')),
              matching: find.byType(Row),
            )
            .first;
        expect(
          find.descendant(of: novRow2026, matching: find.text('1')),
          findsAtLeastNWidgets(1),
        );

        // Voltar para Próx. 12 meses
        await tester.tap(find.byKey(NotasSAPDashboardView.vencimentoPeriodoSelectorKey));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Próx. 12 meses').last);
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: cardFinder,
            matching: find.text('Notas por Vencimento (Próx. 12m)'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'NotasSAPDashboardView com gráfico de virada de ano renderiza sem overflow nos 3 temas e 4 viewports',
      (tester) async {
        await tester.runAsync(loadRealTestFonts);
        final notas = _criarNotasTeste();

        const viewports = [
          (320.0, 640.0, 2.0),
          (390.0, 844.0, 1.6),
          (768.0, 1024.0, 1.6),
          (1440.0, 900.0, 1.0),
        ];

        for (final appTheme in AppTheme.values) {
          await ThemeService.saveTheme(appTheme);
          for (final (width, height, scale) in viewports) {
            tester.view.physicalSize = Size(width, height);
            tester.view.devicePixelRatio = 1.0;

            final issues = <String>[];
            final priorOnError = FlutterError.onError;
            FlutterError.onError = (details) {
              final msg = details.exceptionAsString();
              if (msg.contains('RenderFlex overflowed') ||
                  msg.contains('LayoutBuilder does not support')) {
                issues.add(msg.split('\n').first);
                return;
              }
              priorOnError?.call(details);
            };

            try {
              await tester.pumpWidget(
                MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: _realFontTheme(appTheme),
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: TextScaler.linear(scale),
                    ),
                    child: child!,
                  ),
                  home: Scaffold(
                    body: NotasSAPDashboardView(
                      notas: notas,
                      appTheme: appTheme,
                      clock: () => DateTime(2026, 12, 16),
                    ),
                  ),
                ),
              );
              await tester.pumpAndSettle();

              expect(
                find.byKey(NotasSAPDashboardView.vencimentoPorMesCardKey),
                findsOneWidget,
              );
              expect(
                find.text('Jan/27'),
                findsOneWidget,
              );
            } finally {
              FlutterError.onError = priorOnError;
            }

            expect(
              issues,
              isEmpty,
              reason:
                  'Overflow/erro em ${appTheme.name} ${width.toInt()}x${height.toInt()}@${(scale * 100).round()}%: ${issues.join(' | ')}',
            );
            expect(tester.takeException(), isNull);
          }
        }
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );

    testWidgets(
      'NotasSAPView completo em Dashboard (com filtros rápidos visíveis) renderiza sem overflow nos 4 viewports',
      (tester) async {
        await tester.runAsync(loadRealTestFonts);
        final notas = _criarNotasTeste();

        const viewports = [
          (320.0, 640.0, 2.0),
          (390.0, 844.0, 1.6),
          (768.0, 1024.0, 1.6),
          (1440.0, 900.0, 1.0),
        ];

        for (final (width, height, scale) in viewports) {
          tester.view.physicalSize = Size(width, height);
          tester.view.devicePixelRatio = 1.0;

          final issues = <String>[];
          final priorOnError = FlutterError.onError;
          FlutterError.onError = (details) {
            final msg = details.exceptionAsString();
            if (msg.contains('RenderFlex overflowed') ||
                msg.contains('LayoutBuilder does not support')) {
              issues.add(msg.split('\n').first);
              return;
            }
            priorOnError?.call(details);
          };

          try {
            await tester.pumpWidget(
              MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: _realFontTheme(AppTheme.light),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(scale),
                  ),
                  child: child!,
                ),
                home: NotasSAPView(
                  notasIniciais: notas,
                  notasProgramadasIniciais: const {
                    'n-dez-prog': [
                      {'tarefa': {'id': 'task-1', 'status': 'PROG'}},
                    ],
                  },
                  modoVisualizacao: 'dashboard',
                  clock: () => DateTime(2026, 12, 16),
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(find.byType(NotasSAPDashboardView), findsOneWidget);
            expect(find.byType(SegmentedButton<String?>), findsNWidgets(2));
          } finally {
            FlutterError.onError = priorOnError;
          }

          expect(
            issues,
            isEmpty,
            reason:
                'Overflow/erro em NotasSAPView(dashboard) ${width.toInt()}x${height.toInt()}@${(scale * 100).round()}%: ${issues.join(' | ')}',
          );
          expect(tester.takeException(), isNull);
        }
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );

    testWidgets(
      'NotasSAPView Dashboard: clicar nas barras (mês, local, prioridade, tipo, status e GPM) filtra mantendo no Dashboard e faz toggle',
      (tester) async {
        await tester.runAsync(loadRealTestFonts);
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final notas = _criarNotasTeste();
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: _realFontTheme(AppTheme.light),
            home: NotasSAPView(
              notasIniciais: notas,
              notasProgramadasIniciais: const {
                'n-dez-prog': [
                  {'tarefa': {'id': 'task-1', 'status': 'PROG'}},
                ],
              },
              modoVisualizacao: 'dashboard',
              clock: () => DateTime(2026, 12, 16),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final dashboardFinder = find.byType(NotasSAPDashboardView);
        expect(dashboardFinder, findsOneWidget);
        expect(
          tester.widget<NotasSAPDashboardView>(dashboardFinder).notas.length,
          6,
        );

        // 1. Clique na barra do mês Jan/27 -> filtra permanecendo no Dashboard
        final jan27Finder = find.descendant(
          of: find.byKey(NotasSAPDashboardView.vencimentoPorMesCardKey),
          matching: find.text('Jan/27'),
        );
        await tester.ensureVisible(jan27Finder);
        await tester.pumpAndSettle();
        await tester.tap(jan27Finder);
        await tester.pumpAndSettle();

        expect(dashboardFinder, findsOneWidget);
        expect(
          tester.widget<NotasSAPDashboardView>(dashboardFinder).notas.map((n) => n.id).toList(),
          unorderedEquals(['n-jan27-naoprog-1', 'n-jan27-naoprog-2']),
        );
        expect(find.byKey(const ValueKey('notas_periodo_vencimento_badge')), findsOneWidget);

        // Clique repetido na mesma barra limpa o filtro
        final jan27Again = find.descendant(
          of: find.byKey(NotasSAPDashboardView.vencimentoPorMesCardKey),
          matching: find.text('Jan/27'),
        );
        await tester.ensureVisible(jan27Again);
        await tester.pumpAndSettle();
        await tester.tap(jan27Again);
        await tester.pumpAndSettle();

        expect(
          tester.widget<NotasSAPDashboardView>(dashboardFinder).notas.length,
          6,
        );
        expect(find.byKey(const ValueKey('notas_periodo_vencimento_badge')), findsNothing);

        // 2. Clique na barra de local em Notas Abertas por Local -> filtra, tabela respeita e volta para limpar
        final seNorteFinder = find.descendant(
          of: find.byType(NotasAbertasPorLocalCard),
          matching: find.text('SE NORTE'),
        );
        await tester.ensureVisible(seNorteFinder);
        await tester.pumpAndSettle();
        await tester.tap(seNorteFinder);
        await tester.pumpAndSettle();

        expect(dashboardFinder, findsOneWidget);
        expect(
          tester.widget<NotasSAPDashboardView>(dashboardFinder).notas.map((n) => n.id).toList(),
          unorderedEquals(['n-dez-prog', 'n-jan27-naoprog-1']),
        );
        expect(find.byKey(const ValueKey('notas_dashboard_chip_local')), findsOneWidget);

        // Alternar para Tabela mantém o filtro
        await tester.tap(find.text('Tabela'));
        await tester.pumpAndSettle();
        expect(dashboardFinder, findsNothing);
        expect(find.byType(DataTable), findsOneWidget);
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 2);
        expect(find.text('10000001'), findsOneWidget);
        expect(find.text('10000002'), findsOneWidget);

        // Voltar ao Dashboard e clicar novamente na barra limpa o filtro de local
        await tester.tap(find.text('Dashboard'));
        await tester.pumpAndSettle();
        final seNorteAgain = find.descendant(
          of: find.byType(NotasAbertasPorLocalCard),
          matching: find.text('SE NORTE'),
        );
        await tester.ensureVisible(seNorteAgain);
        await tester.pumpAndSettle();
        await tester.tap(seNorteAgain);
        await tester.pumpAndSettle();
        expect(
          tester.widget<NotasSAPDashboardView>(dashboardFinder).notas.length,
          6,
        );
        expect(find.byKey(const ValueKey('notas_dashboard_chip_local')), findsNothing);

        // 3. Clique em Status (legenda MSPR), Prioridade (Alta), Tipo (NP) e Top GPM (GPM-B)
        final msprFinder = find.descendant(
          of: dashboardFinder,
          matching: find.text('MSPR'),
        );
        await tester.ensureVisible(msprFinder);
        await tester.pumpAndSettle();
        await tester.tap(msprFinder);
        await tester.pumpAndSettle();
        expect(
          tester.widget<NotasSAPDashboardView>(dashboardFinder).notas.map((n) => n.id).toList(),
          unorderedEquals(['n-dez-prog', 'n-mar27-prog-tarefaid']),
        );
        expect(find.byKey(const ValueKey('notas_dashboard_chip_status')), findsOneWidget);

        // Limpar pelo chip de status
        await tester.tap(
          find.descendant(
            of: find.byKey(const ValueKey('notas_dashboard_chip_status')),
            matching: find.byIcon(Icons.close),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.widget<NotasSAPDashboardView>(dashboardFinder).notas.length,
          6,
        );

        // Prioridade 'Alta'
        final altaFinder = find.descendant(
          of: dashboardFinder,
          matching: find.text('Alta'),
        );
        await tester.ensureVisible(altaFinder);
        await tester.pumpAndSettle();
        await tester.tap(altaFinder);
        await tester.pumpAndSettle();
        expect(
          tester.widget<NotasSAPDashboardView>(dashboardFinder).notas.map((n) => n.id).toList(),
          unorderedEquals(['n-dez-prog', 'n-jan27-naoprog-1']),
        );
        final altaAgain = find.descendant(
          of: dashboardFinder,
          matching: find.text('Alta'),
        );
        await tester.ensureVisible(altaAgain);
        await tester.pumpAndSettle();
        await tester.tap(altaAgain);
        await tester.pumpAndSettle();
        expect(
          tester.widget<NotasSAPDashboardView>(dashboardFinder).notas.length,
          6,
        );

        // Tipo 'NP'
        final tipoNpFinder = find.descendant(
          of: dashboardFinder,
          matching: find.text('NP'),
        );
        await tester.ensureVisible(tipoNpFinder);
        await tester.pumpAndSettle();
        await tester.tap(tipoNpFinder);
        await tester.pumpAndSettle();
        expect(
          tester.widget<NotasSAPDashboardView>(dashboardFinder).notas.map((n) => n.id).toList(),
          equals(['n-mar27-prog-tarefaid']),
        );
        final tipoNpAgain = find.descendant(
          of: dashboardFinder,
          matching: find.text('NP'),
        );
        await tester.ensureVisible(tipoNpAgain);
        await tester.pumpAndSettle();
        await tester.tap(tipoNpAgain);
        await tester.pumpAndSettle();
        expect(
          tester.widget<NotasSAPDashboardView>(dashboardFinder).notas.length,
          6,
        );

        // Top GPM 'GPM-B'
        final gpmBFinder = find.descendant(
          of: dashboardFinder,
          matching: find.text('GPM-B'),
        );
        await tester.ensureVisible(gpmBFinder);
        await tester.pumpAndSettle();
        await tester.tap(gpmBFinder);
        await tester.pumpAndSettle();
        expect(
          tester.widget<NotasSAPDashboardView>(dashboardFinder).notas.map((n) => n.id).toList(),
          unorderedEquals(['n-jan27-naoprog-2', 'n-mar27-prog-tarefaid']),
        );
        expect(find.byKey(const ValueKey('notas_dashboard_chip_gpm')), findsOneWidget);
      },
    );

    testWidgets(
      'OrdemView Dashboard: clicar nas barras (mês, local, tipo, status e GPM) filtra mantendo no Dashboard e faz toggle',
      (tester) async {
        await tester.runAsync(loadRealTestFonts);
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final hoje = DateTime(2026, 12, 16);
        final ordens = _criarOrdensTeste(hoje);

        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: _realFontTheme(AppTheme.light),
            home: OrdemView(
              ordensIniciais: ordens,
              ordensProgramadasIniciais: const {
                'ord-prog-1': [
                  {'tarefa': {'id': 't1', 'status': 'PROG'}},
                ],
              },
              dataInicioInicial: DateTime(2026, 12, 1),
              dataFimInicial: DateTime(2027, 2, 1),
              modoVisualizacao: 'dashboard',
              clock: () => hoje,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final dashboardFinder = find.byType(OrdemDashboardView);
        expect(dashboardFinder, findsOneWidget);
        expect(
          tester.widget<OrdemDashboardView>(dashboardFinder).ordens.length,
          3,
        );

        // 1. Clique na barra de mês 'Dez' em Tolerância de Ordens em 2026 -> filtra mantendo no Dashboard
        final dezFinder = find.descendant(
          of: dashboardFinder,
          matching: find.text('Dez'),
        );
        await tester.ensureVisible(dezFinder);
        await tester.pumpAndSettle();
        await tester.tap(dezFinder);
        await tester.pumpAndSettle();

        expect(dashboardFinder, findsOneWidget);
        expect(
          tester.widget<OrdemDashboardView>(dashboardFinder).ordens.map((o) => o.id).toList(),
          equals(['ord-prog-1']),
        );
        expect(
          find.descendant(
            of: _ordemKpiCard(dashboardFinder, 'Total'),
            matching: find.text('1'),
          ),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('ordem_periodo_tolerancia_badge')), findsOneWidget);

        // Clique repetido limpa o filtro mensal
        final dezAgain = find.descendant(
          of: dashboardFinder,
          matching: find.text('Dez'),
        );
        await tester.ensureVisible(dezAgain);
        await tester.pumpAndSettle();
        await tester.tap(dezAgain);
        await tester.pumpAndSettle();

        expect(
          tester.widget<OrdemDashboardView>(dashboardFinder).ordens.length,
          3,
        );
        expect(find.byKey(const ValueKey('ordem_periodo_tolerancia_badge')), findsNothing);

        // 2. Clique na barra 'SE SUL' em Ordens Abertas por Local
        final seSulFinder = find.descendant(
          of: find.byKey(OrdemDashboardView.ordensAbertasLocalCardKey),
          matching: find.text('SE SUL'),
        );
        await tester.ensureVisible(seSulFinder);
        await tester.pumpAndSettle();
        await tester.tap(seSulFinder);
        await tester.pumpAndSettle();

        expect(
          tester.widget<OrdemDashboardView>(dashboardFinder).ordens.map((o) => o.id).toList(),
          equals(['ord-nao-prog-2']),
        );
        expect(find.byKey(const ValueKey('ordens_dashboard_chip_local')), findsOneWidget);

        // Toggle novamente em SE SUL restaura 3 ordens
        final seSulAgain = find.descendant(
          of: find.byKey(OrdemDashboardView.ordensAbertasLocalCardKey),
          matching: find.text('SE SUL'),
        );
        await tester.ensureVisible(seSulAgain);
        await tester.pumpAndSettle();
        await tester.tap(seSulAgain);
        await tester.pumpAndSettle();
        expect(
          tester.widget<OrdemDashboardView>(dashboardFinder).ordens.length,
          3,
        );

        // 3. Clique em 'CORR' (Ordens por Tipo) e troca para Tabela mantém o filtro
        final corrFinder = find.descendant(
          of: dashboardFinder,
          matching: find.text('CORR'),
        );
        await tester.ensureVisible(corrFinder);
        await tester.pumpAndSettle();
        await tester.tap(corrFinder);
        await tester.pumpAndSettle();

        expect(
          tester.widget<OrdemDashboardView>(dashboardFinder).ordens.map((o) => o.id).toList(),
          equals(['ord-nao-prog-2']),
        );
        expect(find.byKey(const ValueKey('ordens_dashboard_chip_tipo')), findsOneWidget);

        await tester.tap(find.text('Tabela'));
        await tester.pumpAndSettle();
        expect(dashboardFinder, findsNothing);
        expect(find.text('41000003'), findsOneWidget);
        expect(find.text('41000001'), findsNothing);
      },
    );
  });
}
