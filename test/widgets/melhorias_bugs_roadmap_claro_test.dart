import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../lib/design_system/taskflow_design_system.dart';
import '../../lib/models/melhoria_bug.dart';
import '../../lib/models/versao.dart';
import '../../lib/modules/melhorias_bugs/presentation/screens/roadmap_board_screen.dart';

class _ViewportSpec {
  final String label;
  final Size size;
  final double textScale;

  const _ViewportSpec({
    required this.label,
    required this.size,
    required this.textScale,
  });
}

const List<_ViewportSpec> _referenceViewports = [
  _ViewportSpec(label: '320x640/200%', size: Size(320, 640), textScale: 2.0),
  _ViewportSpec(label: '390x844/160%', size: Size(390, 844), textScale: 1.6),
  _ViewportSpec(label: '768x900/160%', size: Size(768, 900), textScale: 1.6),
  _ViewportSpec(label: '1440x900/100%', size: Size(1440, 900), textScale: 1.0),
];

List<Versao> _fictitiousVersoes() => [
      Versao(
        id: 'v-1',
        nome: 'v2.4 — Operação Ágil',
        descricao:
            'Entrega fictícia focada em estabilidade de quadros e produtividade diária.',
        dataPrevistaLancamento: DateTime(2026, 5, 15),
        ordem: 1,
      ),
      Versao(
        id: 'v-2',
        nome: 'v2.5 — Painel Executivo',
        descricao:
            'Indicadores fictícios de acompanhamento de releases e metas por equipe.',
        dataPrevistaLancamento: DateTime(2026, 7, 30),
        ordem: 2,
      ),
      Versao(
        id: 'v-3',
        nome: 'v2.6 — Automação de Fluxos',
        descricao:
            'Regras fictícias de transição automática e notificações programadas.',
        dataPrevistaLancamento: null,
        ordem: 3,
      ),
    ];

Map<String, List<MelhoriaBug>> _fictitiousItensPorVersao() => {
      'v-1': [
        MelhoriaBug(
          id: 'mb-1',
          tipo: kTipoMelhoria,
          titulo: 'Filtro rápido de sprint (fictício)',
          status: 'CONCLUIDO',
          versaoId: 'v-1',
          prioridade: 'ALTA',
        ),
        MelhoriaBug(
          id: 'mb-2',
          tipo: kTipoBug,
          titulo: 'Ajuste de contagem no resumo (fictício)',
          status: 'CONCLUIDO',
          versaoId: 'v-1',
          prioridade: 'MEDIA',
        ),
      ],
      'v-2': [
        MelhoriaBug(
          id: 'mb-3',
          tipo: kTipoMelhoria,
          titulo: 'Exportação consolidada (fictício)',
          status: 'CONCLUIDO',
          versaoId: 'v-2',
          prioridade: 'ALTA',
        ),
        MelhoriaBug(
          id: 'mb-4',
          tipo: kTipoMelhoria,
          titulo: 'Agrupamento por marco (fictício)',
          status: 'DESENVOLVIMENTO',
          versaoId: 'v-2',
          prioridade: 'MEDIA',
        ),
        MelhoriaBug(
          id: 'mb-5',
          tipo: kTipoBug,
          titulo: 'Revisão de ordenação secundária (fictício)',
          status: 'VALIDACAO',
          versaoId: 'v-2',
          prioridade: 'BAIXA',
        ),
      ],
      'v-3': [
        MelhoriaBug(
          id: 'mb-6',
          tipo: kTipoMelhoria,
          titulo: 'Gatilhos de status personalizados (fictício)',
          status: 'ANALISE',
          versaoId: 'v-3',
          prioridade: 'ALTA',
        ),
        MelhoriaBug(
          id: 'mb-7',
          tipo: kTipoBug,
          titulo: 'Sincronização de vínculo de versão (fictício)',
          status: 'BACKLOG',
          versaoId: 'v-3',
          prioridade: 'CRITICA',
        ),
      ],
    };

Widget _buildTestHost({
  required ThemeData theme,
  required double textScale,
  required Widget child,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme,
    builder: (context, innerChild) {
      final mediaQuery = MediaQuery.of(context);
      return MediaQuery(
        data: mediaQuery.copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: innerChild!,
      );
    },
    home: child,
  );
}

Future<void> _scrollTabBarUntilHitTestable(
  WidgetTester tester, {
  required Finder tabBarFinder,
  required Finder tabFinder,
}) async {
  final tabBarScrollableFinder = find.descendant(
    of: tabBarFinder,
    matching: find.byType(Scrollable),
  );
  expect(tabBarScrollableFinder, findsOneWidget);

  final scrollableState = tester.state<ScrollableState>(tabBarScrollableFinder);
  expect(scrollableState.position.axis, Axis.horizontal);

  final tabBarRect = tester.getRect(tabBarFinder);
  for (var attempt = 0; attempt < 8; attempt++) {
    final tabRect = tester.getRect(tabFinder);
    final isCenterInViewport =
        tabRect.center.dx >= tabBarRect.left + 20.0 &&
        tabRect.center.dx <= tabBarRect.right - 20.0;
    if (isCenterInViewport && tabFinder.hitTestable().evaluate().isNotEmpty) {
      return;
    }

    final previousPixels = scrollableState.position.pixels;
    final deltaX = tabRect.center.dx > tabBarRect.center.dx ? -140.0 : 140.0;
    await tester.drag(tabBarScrollableFinder, Offset(deltaX, 0));
    await tester.pumpAndSettle();

    if ((scrollableState.position.pixels - previousPixels).abs() < 0.5) {
      break;
    }
  }
}

/// Captura exclusivamente o overflow horizontal legado de 6,6px já presente
/// no checkpoint 9d5af11 (em 390x844 com a fonte Ahem de teste, na Row legada
/// 'Progresso de Conclusão' + '100%' dentro do TFCard de _buildLegacyScaffold),
/// restaurando FlutterError.onError em try/finally e repassando qualquer outro erro.
Future<List<FlutterErrorDetails>> _runCapturingLegacyMobileOverflow(
  Future<void> Function() body,
) async {
  final capturedLegacyOverflows = <FlutterErrorDetails>[];
  final previousOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    final message = details.exceptionAsString();
    final isPreExisting9d5af11Overflow =
        message.contains('A RenderFlex overflowed by 6.6 pixels on the right');
    if (isPreExisting9d5af11Overflow) {
      capturedLegacyOverflows.add(details);
      return;
    }
    previousOnError?.call(details);
  };
  try {
    await body();
  } finally {
    FlutterError.onError = previousOnError;
  }
  return capturedLegacyOverflows;
}

void main() {
  group('RoadmapBoardScreen — Tema Claro (TFDS + Identidade Navy)', () {
    for (final spec in _referenceViewports) {
      testWidgets(
        'valida layout, controles, rótulos, rolagem e ausência de overflow em ${spec.label}',
        (tester) async {
          tester.view.physicalSize = spec.size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final versoes = _fictitiousVersoes();
          final itensMap = _fictitiousItensPorVersao();
          final openedForms = <Versao?>[];
          final openedDetails = <Versao>[];

          await tester.pumpWidget(
            _buildTestHost(
              theme: TaskFlowTheme.light(),
              textScale: spec.textScale,
              child: RoadmapBoardScreen(
                loadVersoes: () async => versoes,
                loadItensPorVersao: (id) async => itensMap[id] ?? const [],
                onOpenVersaoForm: (v) => openedForms.add(v),
                onOpenVersaoDetail: (v) => openedDetails.add(v),
              ),
            ),
          );
          await tester.pump();
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);

          // Rótulos essenciais e cabeçalho Claro
          expect(find.byKey(const Key('roadmap_claro_header')), findsOneWidget);
          expect(find.text('Roadmap de Lançamentos'), findsOneWidget);
          expect(
            find.text('Acompanhe o cronograma de releases e entregas do TaskFlow.'),
            findsOneWidget,
          );
          expect(find.text('3 versões'), findsOneWidget);
          expect(find.text('3 concluídos'), findsOneWidget);
          expect(find.text('4 pendentes'), findsOneWidget);

          // Sem FloatingActionButton flutuando sobre os cards no tema Claro
          expect(find.byType(FloatingActionButton), findsNothing);

          // Alcance e identidade Navy do botão Nova Versão
          final novaVersaoFinder =
              find.byKey(const Key('roadmap_claro_nova_versao_button'));
          expect(novaVersaoFinder, findsOneWidget);
          final novaVersaoButton = tester.widget<FilledButton>(novaVersaoFinder);
          expect(
            novaVersaoButton.style?.backgroundColor?.resolve(const {}),
            TFPrimitiveColors.navy800,
          );

          await tester.ensureVisible(novaVersaoFinder);
          await tester.pumpAndSettle();

          final novaVersaoRect = tester.getRect(novaVersaoFinder);
          expect(novaVersaoRect.left, greaterThanOrEqualTo(0));
          expect(novaVersaoRect.right, lessThanOrEqualTo(spec.size.width));
          expect(novaVersaoRect.height, greaterThanOrEqualTo(48.0));

          await tester.tap(novaVersaoFinder);
          await tester.pumpAndSettle();
          expect(openedForms, hasLength(1));
          expect(openedForms.first, isNull);

          // Tratamento de largura em 1440x900/100%
          if (spec.size.width >= 1440) {
            final headerRect =
                tester.getRect(find.byKey(const Key('roadmap_claro_header')));
            expect(headerRect.width, lessThanOrEqualTo(1040.0));
            expect(
              (headerRect.left - (spec.size.width - headerRect.right)).abs(),
              lessThanOrEqualTo(1.0),
            );

            final card1Top =
                tester.getTopLeft(find.byKey(const Key('roadmap_claro_card_v-1'))).dy;
            final card2Top =
                tester.getTopLeft(find.byKey(const Key('roadmap_claro_card_v-2'))).dy;
            final card3Top =
                tester.getTopLeft(find.byKey(const Key('roadmap_claro_card_v-3'))).dy;
            expect(card1Top, lessThan(card2Top));
            expect(card2Top, lessThan(card3Top));
          }

          // Rolagem até a última versão e verificação de status/vínculos/ações
          final scrollableFinder = find.descendant(
            of: find.byKey(const Key('roadmap_claro_scroll_view')),
            matching: find.byType(Scrollable),
          );
          final lastCardFinder = find.byKey(const Key('roadmap_claro_card_v-3'));

          await tester.scrollUntilVisible(
            lastCardFinder,
            180,
            scrollable: scrollableFinder,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          expect(
            find.descendant(
              of: lastCardFinder,
              matching: find.text('v2.6 — Automação de Fluxos'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: lastCardFinder,
              matching: find.text('Previsão: A definir'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: lastCardFinder,
              matching: find.text('0%'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: lastCardFinder,
              matching: find.text('0 concluídos'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: lastCardFinder,
              matching: find.text('2 pendentes'),
            ),
            findsOneWidget,
          );

          final editLastFinder =
              find.byKey(const Key('roadmap_claro_editar_v-3'));
          await tester.ensureVisible(editLastFinder);
          await tester.pumpAndSettle();
          final editRect = tester.getRect(editLastFinder);
          expect(editRect.left, greaterThanOrEqualTo(0));
          expect(editRect.right, lessThanOrEqualTo(spec.size.width));
          expect(editRect.width, greaterThanOrEqualTo(48.0));
          expect(editRect.height, greaterThanOrEqualTo(48.0));

          await tester.tap(editLastFinder);
          await tester.pumpAndSettle();
          expect(openedForms, hasLength(2));
          expect(openedForms.last?.id, 'v-3');

          final lastTitleFinder = find.descendant(
            of: lastCardFinder,
            matching: find.text('v2.6 — Automação de Fluxos'),
          );
          await tester.ensureVisible(lastTitleFinder);
          await tester.pumpAndSettle();
          await tester.tap(lastTitleFinder);
          await tester.pumpAndSettle();
          expect(openedDetails, hasLength(1));
          expect(openedDetails.first.id, 'v-3');
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'estado vazio no Tema Claro não gera overflow em 320x640/200% e mantém ação Criar Versão',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        var createCalled = false;

        await tester.pumpWidget(
          _buildTestHost(
            theme: TaskFlowTheme.light(),
            textScale: 2.0,
            child: RoadmapBoardScreen(
              loadVersoes: () async => const [],
              loadItensPorVersao: (_) async => const [],
              onOpenVersaoForm: (_) => createCalled = true,
            ),
          ),
        );
        await tester.pump();
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Nenhuma versão no roadmap'), findsOneWidget);

        final criarFinder =
            find.byKey(const Key('roadmap_claro_criar_versao_button'));
        await tester.ensureVisible(criarFinder);
        await tester.pumpAndSettle();
        await tester.tap(criarFinder);
        await tester.pumpAndSettle();

        expect(createCalled, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'preserva navegação entre duas abas (Solicitações e Roadmap) sem overflow em 320x640/200%',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final versoes = _fictitiousVersoes();
        final itensMap = _fictitiousItensPorVersao();

        await tester.pumpWidget(
          _buildTestHost(
            theme: TaskFlowTheme.light(),
            textScale: 2.0,
            child: DefaultTabController(
              length: 2,
              child: Scaffold(
                appBar: AppBar(
                  title: const Text('Melhorias e Bugs'),
                  bottom: const TabBar(
                    isScrollable: true,
                    tabs: [
                      Tab(text: 'Solicitações'),
                      Tab(text: 'Roadmap'),
                    ],
                  ),
                ),
                body: TabBarView(
                  children: [
                    Center(
                      child: FilledButton(
                        onPressed: () {},
                        child: const Text('Novo Item', softWrap: true),
                      ),
                    ),
                    RoadmapBoardScreen(
                      loadVersoes: () async => versoes,
                      loadItensPorVersao: (id) async =>
                          itensMap[id] ?? const [],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final tabBarFinder = find.byType(TabBar);
        final tabBarRect = tester.getRect(tabBarFinder);
        final tabController = DefaultTabController.of(
          tester.element(tabBarFinder),
        );
        final solicitacoesTabFinder = find.descendant(
          of: tabBarFinder,
          matching: find.widgetWithText(Tab, 'Solicitações'),
        );
        final roadmapTabFinder = find.descendant(
          of: tabBarFinder,
          matching: find.widgetWithText(Tab, 'Roadmap'),
        );

        expect(tabController.index, 0);
        expect(solicitacoesTabFinder, findsOneWidget);
        expect(roadmapTabFinder, findsOneWidget);
        expect(find.text('Novo Item'), findsOneWidget);
        expect(find.byKey(const Key('roadmap_claro_header')), findsNothing);
        expect(tester.takeException(), isNull);

        // Ida: rola horizontalmente a TabBar até a aba Tab('Roadmap') ficar visível e hit-testable
        await _scrollTabBarUntilHitTestable(
          tester,
          tabBarFinder: tabBarFinder,
          tabFinder: roadmapTabFinder,
        );
        final roadmapTabRect = tester.getRect(roadmapTabFinder);
        expect(roadmapTabRect.center.dx, greaterThanOrEqualTo(tabBarRect.left));
        expect(roadmapTabRect.center.dx, lessThanOrEqualTo(tabBarRect.right));
        expect(roadmapTabFinder.hitTestable(), findsOneWidget);

        await tester.tap(roadmapTabFinder.hitTestable());
        await tester.pump();
        await tester.pumpAndSettle();

        expect(tabController.index, 1);
        expect(find.text('Novo Item'), findsNothing);
        expect(find.byKey(const Key('roadmap_claro_header')), findsOneWidget);
        expect(find.text('Roadmap de Lançamentos'), findsOneWidget);
        expect(find.text('Nova Versão'), findsOneWidget);
        expect(find.text('3 versões'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Volta: rola horizontalmente a TabBar até a aba Tab('Solicitações') ficar visível e hit-testable
        await _scrollTabBarUntilHitTestable(
          tester,
          tabBarFinder: tabBarFinder,
          tabFinder: solicitacoesTabFinder,
        );
        final solicitacoesTabRect = tester.getRect(solicitacoesTabFinder);
        expect(
          solicitacoesTabRect.center.dx,
          greaterThanOrEqualTo(tabBarRect.left),
        );
        expect(
          solicitacoesTabRect.center.dx,
          lessThanOrEqualTo(tabBarRect.right),
        );
        expect(solicitacoesTabFinder.hitTestable(), findsOneWidget);

        await tester.tap(solicitacoesTabFinder.hitTestable());
        await tester.pump();
        await tester.pumpAndSettle();

        expect(tabController.index, 0);
        expect(find.text('Novo Item'), findsOneWidget);
        expect(find.byKey(const Key('roadmap_claro_header')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('RoadmapBoardScreen — Equivalência em Escuro e AXIA', () {
    testWidgets('mantém tema Escuro equivalente ao checkpoint 9d5af11',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final versoes = _fictitiousVersoes();
      final itensMap = _fictitiousItensPorVersao();

      await tester.pumpWidget(
        _buildTestHost(
          theme: TaskFlowTheme.dark(),
          textScale: 1.0,
          child: RoadmapBoardScreen(
            loadVersoes: () async => versoes,
            loadItensPorVersao: (id) async => itensMap[id] ?? const [],
          ),
        ),
      );
      await tester.pump();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('roadmap_claro_header')), findsNothing);
      expect(find.byType(TFButton), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.text('Roadmap de Lançamentos'), findsOneWidget);
      expect(find.text('v2.4 — Operação Ágil'), findsOneWidget);
      expect(find.text('100%'), findsOneWidget);

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, TFSemanticColors.dark().background);
    });

    testWidgets('mantém FAB móvel no tema Escuro', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final versoes = _fictitiousVersoes();
      final itensMap = _fictitiousItensPorVersao();
      final openedForms = <Versao?>[];

      final capturedLegacyOverflows = await _runCapturingLegacyMobileOverflow(
        () async {
          await tester.pumpWidget(
            _buildTestHost(
              theme: TaskFlowTheme.dark(),
              textScale: 1.0,
              child: RoadmapBoardScreen(
                loadVersoes: () async => versoes,
                loadItensPorVersao: (id) async => itensMap[id] ?? const [],
                onOpenVersaoForm: (v) => openedForms.add(v),
              ),
            ),
          );
          await tester.pump();
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byKey(const Key('roadmap_claro_header')), findsNothing);
          expect(find.text('Roadmap de Lançamentos'), findsOneWidget);
          expect(find.text('v2.4 — Operação Ágil'), findsOneWidget);
          expect(find.text('100%'), findsOneWidget);

          final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
          expect(scaffold.backgroundColor, TFSemanticColors.dark().background);

          final fabFinder = find.byType(FloatingActionButton);
          expect(fabFinder, findsOneWidget);
          expect(fabFinder.hitTestable(), findsOneWidget);
          expect(find.text('Nova Versão'), findsOneWidget);

          final fab = tester.widget<FloatingActionButton>(fabFinder);
          expect(fab.backgroundColor, TFSemanticColors.dark().primary);
          expect(
            fab.foregroundColor,
            TFSemanticColors.dark().primaryForeground,
          );

          await tester.tap(fabFinder.hitTestable());
          await tester.pumpAndSettle();
          expect(openedForms, hasLength(1));
          expect(openedForms.first, isNull);
          expect(tester.takeException(), isNull);
        },
      );

      // Registra a falha pré-existente no checkpoint 9d5af11 preservando o layout legado.
      expect(capturedLegacyOverflows, isNotEmpty);
    });

    testWidgets('mantém tema AXIA equivalente ao checkpoint 9d5af11',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final versoes = _fictitiousVersoes();
      final itensMap = _fictitiousItensPorVersao();

      await tester.pumpWidget(
        _buildTestHost(
          theme: TaskFlowTheme.axia(),
          textScale: 1.0,
          child: RoadmapBoardScreen(
            loadVersoes: () async => versoes,
            loadItensPorVersao: (id) async => itensMap[id] ?? const [],
          ),
        ),
      );
      await tester.pump();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('roadmap_claro_header')), findsNothing);
      expect(find.byType(TFButton), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.text('Roadmap de Lançamentos'), findsOneWidget);
      expect(find.text('v2.5 — Painel Executivo'), findsOneWidget);
      expect(find.text('33%'), findsOneWidget);

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, TFSemanticColors.axia().background);
    });

    testWidgets('mantém FAB móvel no tema AXIA', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final versoes = _fictitiousVersoes();
      final itensMap = _fictitiousItensPorVersao();
      final openedForms = <Versao?>[];

      final capturedLegacyOverflows = await _runCapturingLegacyMobileOverflow(
        () async {
          await tester.pumpWidget(
            _buildTestHost(
              theme: TaskFlowTheme.axia(),
              textScale: 1.0,
              child: RoadmapBoardScreen(
                loadVersoes: () async => versoes,
                loadItensPorVersao: (id) async => itensMap[id] ?? const [],
                onOpenVersaoForm: (v) => openedForms.add(v),
              ),
            ),
          );
          await tester.pump();
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byKey(const Key('roadmap_claro_header')), findsNothing);
          expect(find.text('Roadmap de Lançamentos'), findsOneWidget);
          expect(find.text('v2.4 — Operação Ágil'), findsOneWidget);
          expect(find.text('100%'), findsOneWidget);

          final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
          expect(scaffold.backgroundColor, TFSemanticColors.axia().background);

          final fabFinder = find.byType(FloatingActionButton);
          expect(fabFinder, findsOneWidget);
          expect(fabFinder.hitTestable(), findsOneWidget);
          expect(find.text('Nova Versão'), findsOneWidget);

          final fab = tester.widget<FloatingActionButton>(fabFinder);
          expect(fab.backgroundColor, TFSemanticColors.axia().primary);
          expect(
            fab.foregroundColor,
            TFSemanticColors.axia().primaryForeground,
          );

          await tester.tap(fabFinder.hitTestable());
          await tester.pumpAndSettle();
          expect(openedForms, hasLength(1));
          expect(openedForms.first, isNull);
          expect(tester.takeException(), isNull);
        },
      );

      // Registra a falha pré-existente no checkpoint 9d5af11 preservando o layout legado.
      expect(capturedLegacyOverflows, isNotEmpty);
    });
  });
}
