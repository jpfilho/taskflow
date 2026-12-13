import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/at.dart';
import 'package:task2026/widgets/ats_dashboard_view.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
  });

  const localNorte =
      'Subestação Norte 230kV — Setor Transformadores Principais';
  const localSul = 'Subestação Sul Interligada 500kV — Pátio de Reatores';
  const localLeste = 'Subestação Leste Compacta';
  const localOeste = 'Subestação Oeste Derivação';

  const cntrNorte = 'MANUT.LINHAS.REGIONAL.NORTE.ALTA.TENSAO';
  const cntrSul = 'EQUIPE.SUBESTACOES.SUL.PROTECAO';
  const cntrLeste = 'EQUIPE.LESTE.CAMPO';

  List<AT> buildFictionalAts() {
    final now = DateTime.now();
    final hoje = DateTime(now.year, now.month, now.day);

    return [
      AT(
        id: 'at-01',
        autorzTrab: '9001',
        statusUsuario: 'CRSI',
        statusSistema: 'LIB',
        dataFim: hoje.subtract(const Duration(days: 30)),
        local: '  Subestação   Norte  230kV — Setor Transformadores Principais  ',
        cntrTrab: '  $cntrNorte\u00A0 ',
        textoBreve:
            'Inspeção termográfica detalhada em barramentos e chaves seccionadoras do setor norte',
      ),
      AT(
        id: 'at-02',
        autorzTrab: '9002',
        statusUsuario: ' crsi ',
        statusSistema: 'LIB',
        dataFim: hoje.subtract(const Duration(days: 25)),
        local: 'Subestação\u00A0Norte 230kV — Setor Transformadores Principais',
        cntrTrab: cntrNorte,
        textoBreve:
            'Substituição de isoladores poliméricos danificados no vão principal de saída',
      ),
      AT(
        id: 'at-03',
        autorzTrab: '9003',
        statusUsuario: 'CRSI\u00A0\u200B',
        statusSistema: 'LIB',
        dataFim: hoje.subtract(const Duration(days: 20)),
        local: localNorte,
        cntrTrab: cntrNorte,
        textoBreve: 'Manutenção preventiva do disjuntor principal de 230kV',
      ),
      AT(
        id: 'at-04',
        autorzTrab: '9004',
        statusUsuario: '  CRSI  ',
        statusSistema: 'LIB',
        dataFim: hoje.subtract(const Duration(days: 15)),
        local: localNorte,
        cntrTrab: cntrNorte,
        textoBreve: 'Revisão de comando motorizado da chave seccionadora',
      ),
      AT(
        id: 'at-05',
        autorzTrab: '9005',
        statusUsuario: 'CRSI',
        statusSistema: 'LIB',
        dataFim: hoje.subtract(const Duration(days: 10)),
        local: localSul,
        cntrTrab: cntrSul,
        textoBreve: 'Calibração de relés de proteção diferencial de linha',
      ),
      AT(
        id: 'at-06',
        autorzTrab: '9006',
        statusUsuario: 'EM_ANALISE_CAMPO_EXTENSO',
        statusSistema: 'LIB',
        dataFim: hoje.subtract(const Duration(days: 5)),
        local: localSul,
        cntrTrab: cntrSul,
        textoBreve: 'Ensaio de resistência ôhmica em contatos de chave',
      ),
      AT(
        id: 'at-07',
        autorzTrab: '9007',
        statusUsuario: 'APROV',
        statusSistema: 'LIB',
        dataFim: hoje.subtract(const Duration(days: 2)),
        local: localSul,
        cntrTrab: cntrSul,
        textoBreve: 'Troca de conector bimetálico na derivação sul',
      ),
      AT(
        id: 'at-08',
        autorzTrab: '9008',
        statusUsuario: 'CRSI',
        statusSistema: 'LIB',
        dataFim: hoje.add(const Duration(days: 20)),
        local: localLeste,
        cntrTrab: cntrLeste,
        textoBreve: 'Inspeção programada no pátio leste',
      ),
      AT(
        id: 'at-09',
        autorzTrab: '9009',
        statusUsuario: 'APROV',
        statusSistema: 'LIB',
        dataFim: hoje.add(const Duration(days: 3)),
        local: localLeste,
        cntrTrab: cntrLeste,
        textoBreve: 'Ajuste de proteção no alimentador leste',
      ),
      AT(
        id: 'at-10',
        autorzTrab: '9010',
        statusUsuario: 'EM_ANALISE_CAMPO_EXTENSO',
        statusSistema: 'LIB',
        dataFim: null,
        local: localOeste,
        cntrTrab: cntrLeste,
        textoBreve: 'AT aberta sem prazo definido',
      ),
      AT(
        id: 'at-11',
        autorzTrab: '9011',
        statusUsuario: 'CONC',
        statusSistema: 'LIB',
        dataFim: DateTime(hoje.year, 3, 10),
        local: localLeste,
        cntrTrab: cntrNorte,
        textoBreve: 'Concluída via status usuário CONC',
      ),
      AT(
        id: 'at-12',
        autorzTrab: '9012',
        statusUsuario: 'APROV',
        statusSistema: 'PREP ENCE',
        dataFim: DateTime(hoje.year, 3, 12),
        local: localOeste,
        cntrTrab: cntrSul,
        textoBreve: 'Concluída via status sistema ENCE',
      ),
      AT(
        id: 'at-13',
        autorzTrab: '9013',
        statusUsuario: 'CONC',
        statusSistema: 'ENTE',
        dataFim: DateTime(hoje.year, 6, 15),
        local: localNorte,
        cntrTrab: cntrNorte,
        textoBreve: 'Concluída via ENTE',
      ),
      AT(
        id: 'at-14',
        autorzTrab: '9014',
        statusUsuario: 'CANC',
        statusSistema: 'LIB',
        dataFim: DateTime(hoje.year, 6, 20),
        local: localNorte,
        cntrTrab: cntrSul,
        textoBreve: 'Cancelada via status usuário',
      ),
      AT(
        id: 'at-15',
        autorzTrab: '9015',
        statusUsuario: 'PEND',
        statusSistema: 'CANC',
        dataFim: null,
        local: localOeste,
        cntrTrab: null,
        textoBreve: 'Cancelada via status sistema',
      ),
    ];
  }

  const programadasIds = {
    'at-01',
    'at-02',
    'at-05',
    'at-08',
    'at-11',
    'at-13',
  };

  Future<void> pumpDashboard(
    WidgetTester tester, {
    required List<AT> ats,
    Set<String> atsProgramadasIds = const {},
    required Size size,
    double textScale = 1.0,
    ThemeData? theme,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? TaskFlowTheme.light(),
        builder: (context, child) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              size: size,
              textScaler: TextScaler.linear(textScale),
            ),
            child: child!,
          );
        },
        home: Scaffold(
          body: AtsDashboardView(
            ats: ats,
            atsProgramadasIds: atsProgramadasIds,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Finder kpiSection() {
    return find
        .ancestor(
          of: find.text('Total de ATs'),
          matching: find.byType(LayoutBuilder),
        )
        .first;
  }

  Finder kpiCardWithTitle(String title) {
    return find.ancestor(
      of: find.descendant(
        of: kpiSection(),
        matching: find.text(title),
      ),
      matching: find.byType(TFCard),
    );
  }

  Finder cardWithTitle(String title) {
    return find.ancestor(
      of: find.text(title),
      matching: find.byType(TFCard),
    );
  }

  void expectCardsWithinViewport(WidgetTester tester, double viewportWidth) {
    final cards = find.byType(TFCard);
    expect(cards, findsWidgets);
    for (final element in cards.evaluate()) {
      final renderBox = element.renderObject as RenderBox;
      expect(renderBox.hasSize, isTrue);
      expect(renderBox.size.width, greaterThan(0));
      expect(renderBox.size.height, greaterThan(0));
      final topLeft = renderBox.localToGlobal(Offset.zero);
      expect(topLeft.dx, greaterThanOrEqualTo(-0.5));
      expect(topLeft.dx + renderBox.size.width, lessThanOrEqualTo(viewportWidth + 0.5));
    }
  }

  group('UI-AT-002.02 — Normalização, CRSI unificado, cálculos e estados', () {
    test('normalizarChaveAgrupamento remove espaços, NBSP e invisíveis', () {
      expect(
        AtsDashboardView.normalizarChaveAgrupamento(
          '  crsi\u00A0\u200B  ',
          fallback: 'SEM STATUS',
        ),
        'CRSI',
      );
      expect(
        AtsDashboardView.normalizarChaveAgrupamento(
          '  Subestação\u00A0  Norte\uFEFF   230kV ',
          fallback: 'Sem Local',
          uppercase: false,
        ),
        'Subestação Norte 230kV',
      );
      expect(
        AtsDashboardView.normalizarChaveAgrupamento(
          ' \u00A0\u200B\u200C\u200D\uFEFF ',
          fallback: 'Sem Local',
          uppercase: false,
        ),
        'Sem Local',
      );
      expect(
        AtsDashboardView.normalizarChaveAgrupamento(
          null,
          fallback: 'SEM STATUS',
        ),
        'SEM STATUS',
      );
    });

    testWidgets(
      'estado povoado preserva contexto, KPIs, CRSI unificado, agrupamentos e ordenação',
      (tester) async {
        final ats = buildFictionalAts();

        await pumpDashboard(
          tester,
          ats: ats,
          atsProgramadasIds: programadasIds,
          size: const Size(1280, 900),
          textScale: 1.0,
        );

        expect(tester.takeException(), isNull);

        // Contexto do universo carregado
        expect(find.text('Universo carregado: 15 ATs'), findsOneWidget);
        expect(
          find.text('(10 abertas · 3 concluídas · 2 canceladas)'),
          findsOneWidget,
        );

        // KPIs e percentuais (escopo estrito na seção de indicadores)
        expect(
          find.descendant(of: kpiSection(), matching: find.byType(TFCard)),
          findsNWidgets(6),
        );

        final totalCard = kpiCardWithTitle('Total de ATs');
        expect(totalCard, findsOneWidget);
        expect(find.descendant(of: totalCard, matching: find.text('15')), findsOneWidget);
        expect(find.descendant(of: totalCard, matching: find.text('2 canceladas')), findsOneWidget);

        final abertasCard = kpiCardWithTitle('Abertas (CRSI)');
        expect(abertasCard, findsOneWidget);
        expect(find.descendant(of: abertasCard, matching: find.text('10')), findsOneWidget);
        expect(find.descendant(of: abertasCard, matching: find.text('67%')), findsOneWidget);

        final concluidasCard = kpiCardWithTitle('Concluídas');
        expect(concluidasCard, findsOneWidget);
        expect(find.descendant(of: concluidasCard, matching: find.text('3')), findsOneWidget);
        expect(find.descendant(of: concluidasCard, matching: find.text('20%')), findsOneWidget);

        final programadasCard = kpiCardWithTitle('Programadas');
        expect(programadasCard, findsOneWidget);
        expect(find.descendant(of: programadasCard, matching: find.text('6')), findsOneWidget);
        expect(find.descendant(of: programadasCard, matching: find.text('40%')), findsOneWidget);

        final naoProgramadasCard = kpiCardWithTitle('Não Programadas');
        expect(naoProgramadasCard, findsOneWidget);
        expect(find.descendant(of: naoProgramadasCard, matching: find.text('9')), findsOneWidget);
        expect(find.descendant(of: naoProgramadasCard, matching: find.text('60%')), findsOneWidget);

        final atrasoCard = kpiCardWithTitle('Em Atraso');
        expect(atrasoCard, findsOneWidget);
        expect(find.descendant(of: atrasoCard, matching: find.text('7')), findsOneWidget);
        expect(find.descendant(of: atrasoCard, matching: find.text('47%')), findsOneWidget);
        expect(find.descendant(of: atrasoCard, matching: find.text('70% das abertas')), findsOneWidget);

        // CRSI unificado na Distribuição por Status do Usuário
        final statusCard = cardWithTitle('Distribuição por Status do Usuário');
        expect(find.descendant(of: statusCard, matching: find.text('CRSI')), findsOneWidget);
        expect(find.descendant(of: statusCard, matching: find.text('6 (40%)')), findsOneWidget);
        expect(find.descendant(of: statusCard, matching: find.text('APROV')), findsOneWidget);
        expect(find.descendant(of: statusCard, matching: find.text('3 (20%)')), findsOneWidget);
        expect(
          find.descendant(of: statusCard, matching: find.text('EM_ANALISE_CAMPO_EXTENSO')),
          findsOneWidget,
        );

        // Agrupamento normalizado e ordenação decrescente de ATs Abertas por Localidade
        final abertasLocalCard =
            cardWithTitle('ATs Abertas por Localidade (Top 7)');
        expect(
          find.descendant(of: abertasLocalCard, matching: find.text(localNorte)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: abertasLocalCard, matching: find.text('4 ATs')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: abertasLocalCard, matching: find.text('3 ATs')),
          findsOneWidget,
        );
        final norteY = tester
            .getTopLeft(find.descendant(of: abertasLocalCard, matching: find.text(localNorte)))
            .dy;
        final sulY = tester
            .getTopLeft(find.descendant(of: abertasLocalCard, matching: find.text(localSul)))
            .dy;
        final lesteY = tester
            .getTopLeft(find.descendant(of: abertasLocalCard, matching: find.text(localLeste)))
            .dy;
        expect(norteY, lessThan(sulY));
        expect(sulY, lessThan(lesteY));

        // Ordenação das ATs Críticas em Atraso (mais antigas primeiro, limite 6 + rodapé)
        final criticasCard = cardWithTitle('ATs Críticas em Atraso (7)');
        expect(
          find.descendant(of: criticasCard, matching: find.text('30d')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: criticasCard, matching: find.text('25d')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: criticasCard, matching: find.text('5d')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: criticasCard, matching: find.text('2d')),
          findsNothing,
        );
        expect(
          find.descendant(
            of: criticasCard,
            matching: find.text('Mostrando as 6 mais antigas de 7 ATs em atraso.'),
          ),
          findsOneWidget,
        );

        final delay30Y = tester
            .getTopLeft(find.descendant(of: criticasCard, matching: find.text('30d')))
            .dy;
        final delay25Y = tester
            .getTopLeft(find.descendant(of: criticasCard, matching: find.text('25d')))
            .dy;
        final delay5Y = tester
            .getTopLeft(find.descendant(of: criticasCard, matching: find.text('5d')))
            .dy;
        expect(delay30Y, lessThan(delay25Y));
        expect(delay25Y, lessThan(delay5Y));

        // Contraste reforçado dos badges de atraso no tema Claro
        final delayBadgeText = tester.widget<Text>(
          find.descendant(of: criticasCard, matching: find.text('30d')),
        );
        expect(delayBadgeText.style?.color, TFPrimitiveColors.red700);

        // Rankings Top 5 normalizados e ordenados
        final topLocaisCard = cardWithTitle('Top 5 Subestações / Locais');
        expect(
          find.descendant(of: topLocaisCard, matching: find.text(localNorte)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: topLocaisCard, matching: find.text('6 ATs')),
          findsOneWidget,
        );

        final topCntrsCard = cardWithTitle('Top 5 Centros de Trabalho');
        expect(
          find.descendant(of: topCntrsCard, matching: find.text(cntrNorte)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: topCntrsCard, matching: find.text('6 ATs')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: topCntrsCard, matching: find.text('5 ATs')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: topCntrsCard, matching: find.text('Sem CntrTrab')),
          findsOneWidget,
        );
      },
    );

    testWidgets('estado vazio no tema Claro renderiza zerado e com contraste legível', (
      tester,
    ) async {
      await pumpDashboard(
        tester,
        ats: const [],
        size: const Size(1280, 800),
        textScale: 1.0,
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Universo carregado: 0 ATs'), findsOneWidget);
      expect(
        find.text('(0 abertas · 0 concluídas · 0 canceladas)'),
        findsOneWidget,
      );
      expect(find.text('Nenhuma AT aberta registrada.'), findsOneWidget);
      expect(find.text('Sem dados de status.'), findsOneWidget);
      expect(
        find.text('Parabéns! Nenhuma AT em atraso no momento.'),
        findsOneWidget,
      );
      expect(find.text('Nenhum local registrado.'), findsOneWidget);
      expect(find.text('Nenhum centro de trabalho registrado.'), findsOneWidget);

      final successMessage = tester.widget<Text>(
        find.text('Parabéns! Nenhuma AT em atraso no momento.'),
      );
      expect(successMessage.style?.color, TFPrimitiveColors.green700);
    });
  });

  group('UI-AT-002.02 — Dimensão, legibilidade e ausência de overflow no Tema Claro', () {
    testWidgets('320×640 @ 200% mantém leitura sem overflow e empilha blocos estreitos', (
      tester,
    ) async {
      await pumpDashboard(
        tester,
        ats: buildFictionalAts(),
        atsProgramadasIds: programadasIds,
        size: const Size(320, 640),
        textScale: 2.0,
      );

      expect(tester.takeException(), isNull);
      expectCardsWithinViewport(tester, 320);

      // KPIs passam a 1 coluna larga para preservar leitura de rótulos e valores a 200%
      final totalCardRect = tester.getRect(kpiCardWithTitle('Total de ATs'));
      final abertasCardRect = tester.getRect(kpiCardWithTitle('Abertas (CRSI)'));
      expect(totalCardRect.width, greaterThanOrEqualTo(280));
      expect(abertasCardRect.top, greaterThanOrEqualTo(totalCardRect.bottom));

      // Gráfico de barras possui largura horizontal suficiente para evitar colisão entre meses
      final barChartRect = tester.getRect(find.byType(BarChart));
      expect(barChartRect.width, greaterThan(320));
      expect(barChartRect.height, greaterThanOrEqualTo(220));

      // Gráfico de pizza empilha acima da legenda no viewport estreito
      final pieRect = tester.getRect(find.byType(PieChart));
      final statusCard = cardWithTitle('Distribuição por Status do Usuário');
      final crsiLegendRect = tester.getRect(
        find.descendant(of: statusCard, matching: find.text('CRSI')),
      );
      expect(crsiLegendRect.top, greaterThanOrEqualTo(pieRect.bottom));
    });

    testWidgets('390×844 @ 160% mantém leitura de indicadores, gráficos e rótulos longos', (
      tester,
    ) async {
      await pumpDashboard(
        tester,
        ats: buildFictionalAts(),
        atsProgramadasIds: programadasIds,
        size: const Size(390, 844),
        textScale: 1.6,
      );

      expect(tester.takeException(), isNull);
      expectCardsWithinViewport(tester, 390);

      final naoProgCardRect = tester.getRect(kpiCardWithTitle('Não Programadas'));
      expect(naoProgCardRect.width, greaterThanOrEqualTo(340));

      final barChartRect = tester.getRect(find.byType(BarChart));
      expect(barChartRect.width, greaterThan(390));

      final pieRect = tester.getRect(find.byType(PieChart));
      final statusCard = cardWithTitle('Distribuição por Status do Usuário');
      final crsiLegendRect = tester.getRect(
        find.descendant(of: statusCard, matching: find.text('CRSI')),
      );
      expect(crsiLegendRect.top, greaterThanOrEqualTo(pieRect.bottom));
    });

    testWidgets('Tablet 768×1024 @ 100% usa 3 colunas nos KPIs e mantém gráficos legíveis', (
      tester,
    ) async {
      await pumpDashboard(
        tester,
        ats: buildFictionalAts(),
        atsProgramadasIds: programadasIds,
        size: const Size(768, 1024),
        textScale: 1.0,
      );

      expect(tester.takeException(), isNull);
      expectCardsWithinViewport(tester, 768);

      // 3 KPIs na primeira linha (Total, Abertas, Concluídas) e 3 na segunda
      final totalCard = kpiCardWithTitle('Total de ATs');
      final abertasCard = kpiCardWithTitle('Abertas (CRSI)');
      final concluidasCard = kpiCardWithTitle('Concluídas');
      final programadasCard = kpiCardWithTitle('Programadas');

      expect(totalCard, findsOneWidget);
      expect(abertasCard, findsOneWidget);
      expect(concluidasCard, findsOneWidget);
      expect(programadasCard, findsOneWidget);

      final totalRect = tester.getRect(totalCard);
      final abertasRect = tester.getRect(abertasCard);
      final concluidasRect = tester.getRect(concluidasCard);
      final programadasRect = tester.getRect(programadasCard);

      expect((totalRect.top - abertasRect.top).abs(), lessThanOrEqualTo(1.0));
      expect((totalRect.top - concluidasRect.top).abs(), lessThanOrEqualTo(1.0));
      expect((totalRect.width - concluidasRect.width).abs(), lessThanOrEqualTo(1.0));
      expect(programadasRect.top, greaterThan(totalRect.bottom));

      // Em card de ~328px internos, pizza empilha acima da legenda para não espremer rótulos
      final pieRect = tester.getRect(find.byType(PieChart));
      final statusCard = cardWithTitle('Distribuição por Status do Usuário');
      final crsiLegendRect = tester.getRect(
        find.descendant(of: statusCard, matching: find.text('CRSI')),
      );
      expect(crsiLegendRect.top, greaterThanOrEqualTo(pieRect.bottom));
    });

    testWidgets('Desktop 1280×800 @ 100% mantém 6 KPIs em linha e gráficos lado a lado', (
      tester,
    ) async {
      await pumpDashboard(
        tester,
        ats: buildFictionalAts(),
        atsProgramadasIds: programadasIds,
        size: const Size(1280, 800),
        textScale: 1.0,
      );

      expect(tester.takeException(), isNull);
      expectCardsWithinViewport(tester, 1280);

      // Todos os 6 KPIs alinhados na mesma linha
      final totalRect = tester.getRect(kpiCardWithTitle('Total de ATs'));
      final atrasoRect = tester.getRect(kpiCardWithTitle('Em Atraso'));
      expect((totalRect.top - atrasoRect.top).abs(), lessThanOrEqualTo(1.0));
      expect(atrasoRect.left, greaterThan(totalRect.right));

      // BarChart cabe integralmente dentro do card sem precisar rolar horizontalmente
      final barCardRect = tester.getRect(
        find.ancestor(of: find.byType(BarChart), matching: find.byType(TFCard)),
      );
      final barChartRect = tester.getRect(find.byType(BarChart));
      expect(barChartRect.right, lessThanOrEqualTo(barCardRect.right + 0.5));

      // PieChart e legenda permanecem lado a lado no desktop
      final pieRect = tester.getRect(find.byType(PieChart));
      final statusCard = cardWithTitle('Distribuição por Status do Usuário');
      final crsiLegendRect = tester.getRect(
        find.descendant(of: statusCard, matching: find.text('CRSI')),
      );
      expect(crsiLegendRect.left, greaterThanOrEqualTo(pieRect.right));
    });
  });

  group('UI-AT-002.02 — Preservação de Tema Escuro e AXIA', () {
    testWidgets('Tema Escuro preserva renderização e tokens próprios', (
      tester,
    ) async {
      await pumpDashboard(
        tester,
        ats: buildFictionalAts(),
        atsProgramadasIds: programadasIds,
        size: const Size(1280, 800),
        textScale: 1.0,
        theme: TaskFlowTheme.dark(),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Universo carregado: 15 ATs'), findsOneWidget);

      final criticasCard = cardWithTitle('ATs Críticas em Atraso (7)');
      expect(
        find.descendant(of: criticasCard, matching: find.byType(ListTile)),
        findsNWidgets(6),
      );
      expect(
        find.descendant(of: criticasCard, matching: find.byType(CircleAvatar)),
        findsNWidgets(6),
      );
      final delayBadgeText = tester.widget<Text>(
        find.descendant(of: criticasCard, matching: find.text('30d')),
      );
      expect(delayBadgeText.style?.color, TFSemanticColors.dark().danger);
    });

    testWidgets('Tema AXIA preserva renderização e estado vazio sem regressão', (
      tester,
    ) async {
      await pumpDashboard(
        tester,
        ats: const [],
        size: const Size(1280, 800),
        textScale: 1.0,
        theme: TaskFlowTheme.axia(),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Universo carregado: 0 ATs'), findsOneWidget);
      expect(find.text('Nenhum local registrado.'), findsNothing);
      expect(find.text('Nenhum centro de trabalho registrado.'), findsNothing);

      final successMessage = tester.widget<Text>(
        find.text('Parabéns! Nenhuma AT em atraso no momento.'),
      );
      expect(successMessage.style?.color, Colors.green);
    });
  });
}
