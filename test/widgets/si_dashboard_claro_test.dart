import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/si.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/si_dashboard_view.dart';

void main() {
  const longLocalAlfa =
      'SE Fictícia Alfa — Subestação Regional Norte Setor 500kV';
  const longLocalBeta =
      'SE Fictícia Beta — Pátio de Transformadores Auxiliares Leste 230kV';
  const longLocalGama =
      'SE Fictícia Gama — Barramento Principal Interligação Sul';

  const longTipoPreventiva =
      'TIPO FICTÍCIO PREVENTIVA PROGRAMADA DE SUBESTAÇÃO ALTA TENSÃO';
  const longTipoCorretiva =
      'TIPO FICTÍCIO CORRETIVA EMERGENCIAL DE LINHA DE TRANSMISSÃO';
  const longTipoInspecao = 'TIPO FICTÍCIO INSPEÇÃO TERMOGRÁFICA COMPLEMENTAR';

  const longSolicitanteAlfa = 'OPERADOR FICTÍCIO ALFA DE MANUTENÇÃO REGIONAL';
  const longSolicitanteBeta = 'ENGENHEIRO FICTÍCIO BETA DE PLANEJAMENTO';
  const longSolicitanteGama = 'TÉCNICO FICTÍCIO GAMA DE PROTEÇÃO';

  const longTextoBreve =
      'Intervenção fictícia programada em disjuntor de interligação principal com bloqueio temporário';

  /// Fixture exclusivamente fictícia com datas relativas ao dia corrente para
  /// validar contadores, agrupamentos, atrasos e meses sem dependências externas.
  List<SI> buildFictitiousSis({bool useLongLabels = true}) {
    final now = DateTime.now();
    final mesAtual = DateTime(now.year, now.month, 15);

    final localA = useLongLabels ? longLocalAlfa : 'SE-FICT-01';
    final localB = useLongLabels ? longLocalBeta : 'SE-FICT-02';
    final localC = useLongLabels ? longLocalGama : 'SE-FICT-03';

    final tipoA = useLongLabels ? longTipoPreventiva : 'T1';
    final tipoB = useLongLabels ? longTipoCorretiva : 'T5';
    final tipoC = useLongLabels ? longTipoInspecao : 'T7';

    final solA = useLongLabels ? longSolicitanteAlfa : 'FICT_OP_A';
    final solB = useLongLabels ? longSolicitanteBeta : 'FICT_OP_B';
    final solC = useLongLabels ? longSolicitanteGama : 'FICT_OP_C';

    return [
      // 3 abertas em atraso (mais antiga para mais recente: -20d, -10d, -3d)
      SI(
        id: 'si-fict-01',
        solicitacao: '00000001/26F',
        tipo: tipoA,
        textoBreve: longTextoBreve,
        local: localA,
        criadoPor: solA,
        dataFim: DateTime(now.year, now.month, now.day - 20),
        statusUsuario: 'CRSI',
        statusSistema: 'LIB.',
      ),
      SI(
        id: 'si-fict-02',
        solicitacao: '00000002/26F',
        tipo: tipoA,
        textoBreve: 'Inspeção fictícia de seccionadora auxiliar',
        local: localA,
        criadoPor: solA,
        dataFim: DateTime(now.year, now.month, now.day - 10),
        statusUsuario: 'CRSI',
        statusSistema: 'PREP',
      ),
      SI(
        id: 'si-fict-03',
        solicitacao: '00000003/26F',
        tipo: tipoB,
        textoBreve: 'Manutenção fictícia em relé de proteção diferencial',
        local: localB,
        criadoPor: solB,
        dataFim: DateTime(now.year, now.month, now.day - 3),
        statusUsuario: 'CRSI',
        statusSistema: 'CRI.',
      ),
      // 3 abertas dentro do prazo / em risco / sem prazo
      SI(
        id: 'si-fict-04',
        solicitacao: '00000004/26F',
        tipo: tipoA,
        textoBreve: 'Teste fictício de telecomando e supervisão',
        local: localA,
        criadoPor: solA,
        dataFim: DateTime(now.year, now.month, now.day + 4),
        statusUsuario: 'CRSI',
        statusSistema: 'LIB.',
      ),
      SI(
        id: 'si-fict-05',
        solicitacao: '00000005/26F',
        tipo: tipoB,
        textoBreve: 'Verificação fictícia de banco de baterias',
        local: localB,
        criadoPor: solB,
        dataFim: DateTime(now.year, now.month, now.day + 15),
        statusUsuario: 'CRSI',
        statusSistema: 'LIB.',
      ),
      SI(
        id: 'si-fict-06',
        solicitacao: '00000006/26F',
        tipo: tipoC,
        textoBreve: 'Inspeção termográfica fictícia de buchas',
        local: localC,
        criadoPor: solC,
        dataFim: null,
        statusUsuario: 'CRSI',
        statusSistema: 'CRI.',
      ),
      // 2 concluídas (1 por statusUsuario CONC, 1 por statusSistema ENCE)
      SI(
        id: 'si-fict-07',
        solicitacao: '00000007/26F',
        tipo: tipoA,
        textoBreve: 'Ensaio fictício concluído em transformador',
        local: localA,
        criadoPor: solA,
        dataFim: mesAtual,
        statusUsuario: 'CONC',
        statusSistema: 'LIB.',
      ),
      SI(
        id: 'si-fict-08',
        solicitacao: '00000008/26F',
        tipo: tipoC,
        textoBreve: 'Calibração fictícia encerrada em sistema',
        local: localC,
        criadoPor: solB,
        dataFim: mesAtual,
        statusUsuario: 'CRSI',
        statusSistema: 'ENCE',
      ),
      // 2 canceladas (1 por statusUsuario CANC, 1 por statusSistema CANC)
      SI(
        id: 'si-fict-09',
        solicitacao: '00000009/26F',
        tipo: tipoB,
        textoBreve: 'Solicitação fictícia cancelada pelo solicitante',
        local: localB,
        criadoPor: solC,
        dataFim: mesAtual,
        statusUsuario: 'CANC',
        statusSistema: 'LIB.',
      ),
      SI(
        id: 'si-fict-10',
        solicitacao: '00000010/26F',
        tipo: tipoC,
        textoBreve: 'Solicitação fictícia cancelada no sistema',
        local: localC,
        criadoPor: solC,
        dataFim: mesAtual,
        statusUsuario: 'CRSI',
        statusSistema: 'CANC',
      ),
    ];
  }

  const Set<String> fictitiousProgramadasIds = {
    'si-fict-01',
    'si-fict-04',
    'si-fict-07',
    'si-fict-08',
  };

  Future<void> pumpDashboard(
    WidgetTester tester, {
    required Size viewportSize,
    double textScale = 1.0,
    required ThemeData theme,
    AppTheme? appTheme,
    required List<SI> sis,
    Set<String> sisProgramadasIds = const {},
  }) async {
    tester.view.physicalSize = viewportSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        builder: (context, child) {
          return MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          );
        },
        home: Scaffold(
          body: SiDashboardView(
            sis: sis,
            sisProgramadasIds: sisProgramadasIds,
            appTheme: appTheme,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  void expectTextNotTruncated(WidgetTester tester, Finder finder) {
    expect(finder, findsWidgets);
    final textWidget = tester.widget<Text>(finder.first);
    expect(textWidget.softWrap, isTrue);
    expect(textWidget.maxLines, isNull);
    expect(textWidget.overflow, isNot(TextOverflow.ellipsis));
  }

  group('UI-SI-002.02 — Helpers puros de responsividade (somente Claro)', () {
    test('ativa layout adaptativo exclusivamente no tema Claro', () {
      expect(
        SiDashboardView.shouldUseClaroAdaptiveLayout(appTheme: AppTheme.light),
        isTrue,
      );
      expect(
        SiDashboardView.shouldUseClaroAdaptiveLayout(appTheme: AppTheme.dark),
        isFalse,
      );
      expect(
        SiDashboardView.shouldUseClaroAdaptiveLayout(appTheme: AppTheme.axia),
        isFalse,
      );
    });

    test(
      'resolve colunas de KPI nos viewports 320/200%, 390/160%, 768/160% e desktop',
      () {
        expect(
          SiDashboardView.resolveClaroKpiColumns(
            availableWidth: 304,
            textScale: 2.0,
          ),
          1,
        );
        expect(
          SiDashboardView.resolveClaroKpiColumns(
            availableWidth: 374,
            textScale: 1.6,
          ),
          1,
        );
        expect(
          SiDashboardView.resolveClaroKpiColumns(
            availableWidth: 736,
            textScale: 1.6,
          ),
          2,
        );
        expect(
          SiDashboardView.resolveClaroKpiColumns(
            availableWidth: 1248,
            textScale: 1.0,
          ),
          6,
        );
      },
    );

    test(
      'decide empilhamento de seções e gráfico de tipos por largura e escala',
      () {
        expect(
          SiDashboardView.shouldStackSectionsInClaro(
            viewportWidth: 320,
            textScale: 2.0,
          ),
          isTrue,
        );
        expect(
          SiDashboardView.shouldStackSectionsInClaro(
            viewportWidth: 390,
            textScale: 1.6,
          ),
          isTrue,
        );
        expect(
          SiDashboardView.shouldStackSectionsInClaro(
            viewportWidth: 768,
            textScale: 1.6,
          ),
          isTrue,
        );
        expect(
          SiDashboardView.shouldStackSectionsInClaro(
            viewportWidth: 1280,
            textScale: 1.0,
          ),
          isFalse,
        );

        expect(
          SiDashboardView.shouldStackTipoChartInClaro(
            availableWidth: 272,
            textScale: 2.0,
          ),
          isTrue,
        );
        expect(
          SiDashboardView.shouldStackTipoChartInClaro(
            availableWidth: 342,
            textScale: 1.6,
          ),
          isTrue,
        );
        expect(
          SiDashboardView.shouldStackTipoChartInClaro(
            availableWidth: 702,
            textScale: 1.6,
          ),
          isTrue,
        );
        expect(
          SiDashboardView.shouldStackTipoChartInClaro(
            availableWidth: 584,
            textScale: 1.0,
          ),
          isFalse,
        );
      },
    );
  });

  group('UI-SI-002.02 — Regressão Claro em viewports críticos e desktop', () {
    testWidgets(
      '320x640 @ 200% VAZIO: elimina overflow (antes 82px), preserva estados vazios e títulos sem corte',
      (tester) async {
        await pumpDashboard(
          tester,
          viewportSize: const Size(320, 640),
          textScale: 2.0,
          theme: TaskFlowTheme.light(),
          appTheme: AppTheme.light,
          sis: const [],
        );

        expect(tester.takeException(), isNull);
        expect(
          find.text(
            'Universo carregado: 0 SIs (0 abertas · 0 concluídas por status usuário/sistema · 0 canceladas)',
          ),
          findsOneWidget,
        );
        expect(find.text('Nenhuma SI aberta registrada.'), findsOneWidget);
        expect(find.text('Sem dados de tipos.'), findsOneWidget);
        expect(
          find.text('Parabéns! Nenhuma SI em atraso no momento.'),
          findsOneWidget,
        );

        // Títulos de locais e tipos quebram naturalmente sem reticências
        expectTextNotTruncated(
          tester,
          find.text('Top 7 Locais com Mais SIs Abertas'),
        );
        expectTextNotTruncated(
          tester,
          find.text('Distribuição por Tipo de SI'),
        );
        expectTextNotTruncated(
          tester,
          find.text('Top 5 Subestações / Locais'),
        );
      },
    );

    testWidgets(
      '320x640 @ 200% POVOADO: elimina overflows (82px + 42px), exibe nomes longos completos e legenda com toque >= 48dp',
      (tester) async {
        final sis = buildFictitiousSis(useLongLabels: true);

        await pumpDashboard(
          tester,
          viewportSize: const Size(320, 640),
          textScale: 2.0,
          theme: TaskFlowTheme.light(),
          appTheme: AppTheme.light,
          sis: sis,
          sisProgramadasIds: fictitiousProgramadasIds,
        );

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(SiDashboardView.overviewKpiGridClaroKey),
          findsOneWidget,
        );
        expect(
          find.byKey(SiDashboardView.monthlyChartClaroScrollKey),
          findsOneWidget,
        );
        expect(
          find.byKey(SiDashboardView.topLocaisAbertasClaroListKey),
          findsOneWidget,
        );
        expect(
          find.byKey(SiDashboardView.tipoChartClaroStackedKey),
          findsOneWidget,
        );
        expect(
          find.byKey(SiDashboardView.criticasClaroListKey),
          findsOneWidget,
        );
        expect(
          find.byKey(SiDashboardView.rankingsClaroColumnKey),
          findsOneWidget,
        );

        // Título de locais e rótulos longos completos sem corte
        expectTextNotTruncated(
          tester,
          find.text('Top 7 Locais com Mais SIs Abertas'),
        );
        expectTextNotTruncated(tester, find.text(longLocalAlfa));
        expectTextNotTruncated(tester, find.text(longTipoPreventiva));
        expectTextNotTruncated(tester, find.text(longSolicitanteAlfa));

        // Legenda acessível: área de toque >= 48dp e seleção com resumo completo
        final firstLegendFinder = find.byKey(
          SiDashboardView.tipoLegendItemKey(0),
        );
        expect(firstLegendFinder, findsOneWidget);
        expect(
          tester.getSize(firstLegendFinder).height,
          greaterThanOrEqualTo(SiDashboardView.claroMinTouchTargetHeight),
        );

        await tester.ensureVisible(firstLegendFinder);
        await tester.pumpAndSettle();
        await tester.tap(firstLegendFinder);
        await tester.pumpAndSettle();

        expect(
          find.byKey(SiDashboardView.tipoSelectedSummaryKey),
          findsOneWidget,
        );
        expect(
          find.text('$longTipoPreventiva: 4 SIs (40%)'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '390x844 @ 160%: sem overflow, título de locais sem corte, seções empilhadas e toque >= 48dp',
      (tester) async {
        final sis = buildFictitiousSis(useLongLabels: true);

        await pumpDashboard(
          tester,
          viewportSize: const Size(390, 844),
          textScale: 1.6,
          theme: TaskFlowTheme.light(),
          appTheme: AppTheme.light,
          sis: sis,
          sisProgramadasIds: fictitiousProgramadasIds,
        );

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(SiDashboardView.overviewKpiGridClaroKey),
          findsOneWidget,
        );
        expect(
          find.byKey(SiDashboardView.monthlyChartClaroScrollKey),
          findsOneWidget,
        );
        expect(
          find.byKey(SiDashboardView.tipoChartClaroStackedKey),
          findsOneWidget,
        );
        expect(
          find.byKey(SiDashboardView.rankingsClaroColumnKey),
          findsOneWidget,
        );

        expectTextNotTruncated(
          tester,
          find.text('Top 7 Locais com Mais SIs Abertas'),
        );
        expectTextNotTruncated(tester, find.text(longLocalAlfa));
        expectTextNotTruncated(tester, find.text(longTipoPreventiva));
        expectTextNotTruncated(tester, find.text(longSolicitanteAlfa));

        expect(
          tester
              .getSize(find.byKey(SiDashboardView.tipoLegendItemKey(0)))
              .height,
          greaterThanOrEqualTo(SiDashboardView.claroMinTouchTargetHeight),
        );
      },
    );

    testWidgets(
      '768x1024 @ 160%: sem overflow, título de locais sem corte, 2 colunas de KPI e seções empilhadas',
      (tester) async {
        final sis = buildFictitiousSis(useLongLabels: true);

        await pumpDashboard(
          tester,
          viewportSize: const Size(768, 1024),
          textScale: 1.6,
          theme: TaskFlowTheme.light(),
          appTheme: AppTheme.light,
          sis: sis,
          sisProgramadasIds: fictitiousProgramadasIds,
        );

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(SiDashboardView.overviewKpiGridClaroKey),
          findsOneWidget,
        );
        expect(
          find.byKey(SiDashboardView.monthlyChartClaroScrollKey),
          findsNothing,
        );
        expect(
          find.byKey(SiDashboardView.tipoChartClaroStackedKey),
          findsOneWidget,
        );
        expect(
          find.byKey(SiDashboardView.rankingsClaroColumnKey),
          findsOneWidget,
        );

        expectTextNotTruncated(
          tester,
          find.text('Top 7 Locais com Mais SIs Abertas'),
        );
        expectTextNotTruncated(tester, find.text(longLocalAlfa));

        final totalTop = tester.getTopLeft(
          find.byKey(SiDashboardView.kpiCardKey('total')),
        );
        final abertasTop = tester.getTopLeft(
          find.byKey(SiDashboardView.kpiCardKey('abertas')),
        );
        final concluidasTop = tester.getTopLeft(
          find.byKey(SiDashboardView.kpiCardKey('concluidas')),
        );
        expect(totalTop.dy, equals(abertasTop.dy));
        expect(concluidasTop.dy, greaterThan(totalTop.dy));
      },
    );

    testWidgets(
      'Desktop 1280x800 @ 100%: preserva densidade operacional (6 KPIs em linha, pares lado a lado) sem overflow',
      (tester) async {
        final sis = buildFictitiousSis(useLongLabels: true);

        await pumpDashboard(
          tester,
          viewportSize: const Size(1280, 800),
          textScale: 1.0,
          theme: TaskFlowTheme.light(),
          appTheme: AppTheme.light,
          sis: sis,
          sisProgramadasIds: fictitiousProgramadasIds,
        );

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(SiDashboardView.overviewKpiGridClaroKey),
          findsOneWidget,
        );
        expect(
          find.byKey(SiDashboardView.monthlyChartClaroScrollKey),
          findsNothing,
        );
        expect(
          find.byKey(SiDashboardView.tipoChartClaroSideBySideKey),
          findsOneWidget,
        );
        expect(
          find.byKey(SiDashboardView.rankingsClaroRowKey),
          findsOneWidget,
        );

        final totalY = tester
            .getTopLeft(find.byKey(SiDashboardView.kpiCardKey('total')))
            .dy;
        final emAtrasoY = tester
            .getTopLeft(find.byKey(SiDashboardView.kpiCardKey('em_atraso')))
            .dy;
        expect(totalY, equals(emAtrasoY));

        expect(
          tester
              .getSize(find.byKey(SiDashboardView.tipoLegendItemKey(0)))
              .height,
          greaterThanOrEqualTo(SiDashboardView.claroMinTouchTargetHeight),
        );
      },
    );
  });

  group(
    'UI-SI-002.02 — Preservação de números, agrupamentos, ordenação e classificação',
    () {
      testWidgets(
        'mantém estatísticas exatas, programação e ordenação das críticas (mais antigas primeiro) e top locais',
        (tester) async {
          final sis = buildFictitiousSis(useLongLabels: true);

          await pumpDashboard(
            tester,
            viewportSize: const Size(1280, 800),
            textScale: 1.0,
            theme: TaskFlowTheme.light(),
            appTheme: AppTheme.light,
            sis: sis,
            sisProgramadasIds: fictitiousProgramadasIds,
          );

          expect(
            find.text(
              'Universo carregado: 10 SIs (6 abertas · 2 concluídas por status usuário/sistema · 2 canceladas)',
            ),
            findsOneWidget,
          );

          expect(
            find.descendant(
              of: find.byKey(SiDashboardView.kpiCardKey('total')),
              matching: find.text('10'),
            ),
            findsOneWidget,
          );
          expect(find.text('2 canceladas'), findsOneWidget);
          expect(
            find.descendant(
              of: find.byKey(SiDashboardView.kpiCardKey('abertas')),
              matching: find.text('6'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(SiDashboardView.kpiCardKey('concluidas')),
              matching: find.text('2'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(SiDashboardView.kpiCardKey('programadas')),
              matching: find.text('4'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(SiDashboardView.kpiCardKey('nao_programadas')),
              matching: find.text('6'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(SiDashboardView.kpiCardKey('em_atraso')),
              matching: find.text('3'),
            ),
            findsOneWidget,
          );
          expect(find.text('50% das abertas'), findsOneWidget);

          // Ordenação mais antigas primeiro nas SIs críticas em atraso
          final yOldest = tester
              .getTopLeft(find.textContaining('00000001/26F'))
              .dy;
          final yMiddle = tester
              .getTopLeft(find.textContaining('00000002/26F'))
              .dy;
          final yNewest = tester
              .getTopLeft(find.textContaining('00000003/26F'))
              .dy;
          expect(yOldest, lessThan(yMiddle));
          expect(yMiddle, lessThan(yNewest));

          // Ordenação decrescente nos Top 7 Locais com mais SIs abertas
          final row0Y = tester
              .getTopLeft(find.byKey(SiDashboardView.topLocalAbertaRowKey(0)))
              .dy;
          final row1Y = tester
              .getTopLeft(find.byKey(SiDashboardView.topLocalAbertaRowKey(1)))
              .dy;
          final row2Y = tester
              .getTopLeft(find.byKey(SiDashboardView.topLocalAbertaRowKey(2)))
              .dy;
          expect(row0Y, lessThan(row1Y));
          expect(row1Y, lessThan(row2Y));
          expect(
            find.descendant(
              of: find.byKey(SiDashboardView.topLocalAbertaRowKey(0)),
              matching: find.text('3 SIs'),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'exibe nota de rodapé para mais de 6 SIs críticas em atraso em 320x640 @ 200%',
        (tester) async {
          final now = DateTime.now();
          final seteVencidas = List.generate(
            7,
            (i) => SI(
              id: 'si-fict-atr-$i',
              solicitacao: '0000010$i/26F',
              tipo: longTipoCorretiva,
              textoBreve: 'Pendência fictícia $i',
              local: longLocalAlfa,
              criadoPor: longSolicitanteAlfa,
              dataFim: DateTime(now.year, now.month, now.day - (i + 2)),
              statusUsuario: 'CRSI',
              statusSistema: 'LIB.',
            ),
          );

          await pumpDashboard(
            tester,
            viewportSize: const Size(320, 640),
            textScale: 2.0,
            theme: TaskFlowTheme.light(),
            appTheme: AppTheme.light,
            sis: seteVencidas,
          );

          expect(tester.takeException(), isNull);
          expect(find.text('SIs Críticas em Atraso (7)'), findsOneWidget);
          expect(
            find.text(
              'Exibindo as 6 mais antigas de 7 em atraso. Para consultar todas, utilize a aba Tabela ordenada por Data Fim.',
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    'Regressão de temas — Escuro e AXIA preservam integralmente a trilha legada',
    () {
      testWidgets(
        'Tema Escuro preserva o layout legado sem ativar chaves do Claro',
        (tester) async {
          final sis = buildFictitiousSis(useLongLabels: false);

          await pumpDashboard(
            tester,
            viewportSize: const Size(1280, 800),
            textScale: 1.0,
            theme: TaskFlowTheme.dark(),
            appTheme: AppTheme.dark,
            sis: sis,
            sisProgramadasIds: fictitiousProgramadasIds,
          );

          expect(tester.takeException(), isNull);
          expect(
            find.byKey(SiDashboardView.overviewKpiGridLegacyKey),
            findsOneWidget,
          );
          expect(
            find.byKey(SiDashboardView.topLocaisAbertasLegacyListKey),
            findsOneWidget,
          );
          expect(
            find.byKey(SiDashboardView.tipoChartLegacyRowKey),
            findsOneWidget,
          );
          expect(
            find.byKey(SiDashboardView.criticasLegacyListKey),
            findsOneWidget,
          );
          expect(
            find.byKey(SiDashboardView.rankingsLegacyRowKey),
            findsOneWidget,
          );

          expect(
            find.byKey(SiDashboardView.overviewKpiGridClaroKey),
            findsNothing,
          );
          expect(
            find.byKey(SiDashboardView.tipoChartClaroStackedKey),
            findsNothing,
          );
          expect(
            find.byKey(SiDashboardView.tipoChartClaroSideBySideKey),
            findsNothing,
          );
          expect(
            find.byKey(SiDashboardView.rankingsClaroColumnKey),
            findsNothing,
          );
        },
      );

      testWidgets(
        'Tema AXIA preserva o layout legado sem ativar chaves do Claro',
        (tester) async {
          final sis = buildFictitiousSis(useLongLabels: false);

          await pumpDashboard(
            tester,
            viewportSize: const Size(1280, 800),
            textScale: 1.0,
            theme: TaskFlowTheme.axia(),
            appTheme: AppTheme.axia,
            sis: sis,
            sisProgramadasIds: fictitiousProgramadasIds,
          );

          expect(tester.takeException(), isNull);
          expect(
            find.byKey(SiDashboardView.overviewKpiGridLegacyKey),
            findsOneWidget,
          );
          expect(
            find.byKey(SiDashboardView.topLocaisAbertasLegacyListKey),
            findsOneWidget,
          );
          expect(
            find.byKey(SiDashboardView.tipoChartLegacyRowKey),
            findsOneWidget,
          );
          expect(
            find.byKey(SiDashboardView.criticasLegacyListKey),
            findsOneWidget,
          );
          expect(
            find.byKey(SiDashboardView.rankingsLegacyRowKey),
            findsOneWidget,
          );

          expect(
            find.byKey(SiDashboardView.overviewKpiGridClaroKey),
            findsNothing,
          );
          expect(
            find.byKey(SiDashboardView.tipoChartClaroStackedKey),
            findsNothing,
          );
          expect(
            find.byKey(SiDashboardView.tipoChartClaroSideBySideKey),
            findsNothing,
          );
          expect(
            find.byKey(SiDashboardView.rankingsClaroColumnKey),
            findsNothing,
          );
        },
      );

      testWidgets(
        'Detecção automática via ThemeData (sem appTheme explícito, como em SIView) distingue Claro, Escuro e AXIA',
        (tester) async {
          final sis = buildFictitiousSis(useLongLabels: false);

          await pumpDashboard(
            tester,
            viewportSize: const Size(1280, 800),
            theme: TaskFlowTheme.dark(),
            sis: sis,
          );
          expect(
            find.byKey(SiDashboardView.overviewKpiGridLegacyKey),
            findsOneWidget,
          );

          await pumpDashboard(
            tester,
            viewportSize: const Size(1280, 800),
            theme: TaskFlowTheme.axia(),
            sis: sis,
          );
          expect(
            find.byKey(SiDashboardView.overviewKpiGridLegacyKey),
            findsOneWidget,
          );

          await pumpDashboard(
            tester,
            viewportSize: const Size(1280, 800),
            theme: TaskFlowTheme.light(),
            sis: sis,
          );
          expect(
            find.byKey(SiDashboardView.overviewKpiGridClaroKey),
            findsOneWidget,
          );
        },
      );
    },
  );
}
