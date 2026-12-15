// ignore_for_file: avoid_relative_lib_imports

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../lib/design_system/taskflow_design_system.dart';
import '../../lib/models/nota_sap.dart';
import '../../lib/models/ordem.dart';
import '../../lib/services/cluster_service.dart';
import '../../lib/widgets/cluster_ativos_view.dart';
import '../../lib/widgets/cluster_visualizador_grafico.dart';
import '../../lib/widgets/multi_select_filter_dialog.dart';

class _ViewportCase {
  final String label;
  final Size size;
  final double textScale;

  const _ViewportCase({
    required this.label,
    required this.size,
    required this.textScale,
  });
}

const List<_ViewportCase> _requiredViewports = [
  _ViewportCase(
    label: '320x640/200%',
    size: Size(320, 640),
    textScale: 2.0,
  ),
  _ViewportCase(
    label: '390x844/160%',
    size: Size(390, 844),
    textScale: 1.6,
  ),
  _ViewportCase(
    label: '768x900/160%',
    size: Size(768, 900),
    textScale: 1.6,
  ),
  _ViewportCase(
    label: '1440x900/100%',
    size: Size(1440, 900),
    textScale: 1.0,
  ),
];

/// Fixtures locais estritamente fictícias com notas e ordens em prazos distintos
/// (vencida, crítica <= 7d, em dia > 7d e sem prazo / já programada).
List<AtivoCluster> _buildFictitiousClusters({
  required bool apenasNaoProgramados,
}) {
  final now = DateTime.now();

  final clusterAtrasado = AtivoCluster(
    localKey: 'SE-AURORA::SALA-REL-01',
    local: 'SE-AURORA',
    sala: 'SALA-REL-01',
    notas: [
      NotaSAP(
        id: 'nota-fict-01',
        nota: '9000101',
        descricao: 'Inspeção fictícia de relé diferencial principal',
        local: 'SE-AURORA',
        sala: 'SALA-REL-01',
        textPrioridade: 'Alta',
        statusSistema: 'MSPN',
        statusUsuario: 'REGI',
        dataVencimento: now.subtract(const Duration(days: 4)),
        diasRestantes: -4,
      ),
    ],
    ordens: [
      Ordem(
        id: 'ordem-fict-01',
        ordem: '8000101',
        textoBreve: 'PREV_FICT_PAINEL_AURORA_01',
        tipo: 'PREV',
        local: 'SE-AURORA',
        sala: 'SALA-REL-01',
        statusSistema: 'ABER',
        statusUsuario: 'REGI',
        tolerancia: now.subtract(const Duration(days: 2)),
      ),
    ],
    prazoCritico: now.subtract(const Duration(days: 4)),
    diasRestantes: -4,
    prioridadeCritica: 'Alta',
    estaProgramado: false,
    tarefasNotas: const {},
    tarefasOrdens: const {},
  );

  final clusterCriticoMaiorVolume = AtivoCluster(
    localKey: 'SE-HORIZONTE::SALA-CMD-02',
    local: 'SE-HORIZONTE',
    sala: 'SALA-CMD-02',
    notas: [
      NotaSAP(
        id: 'nota-fict-02',
        nota: '9000202',
        descricao: 'Ajuste fictício de supervisório de comando',
        local: 'SE-HORIZONTE',
        sala: 'SALA-CMD-02',
        textPrioridade: 'Média',
        statusSistema: 'MSPR',
        statusUsuario: 'ANLS',
        dataVencimento: now.add(const Duration(days: 3)),
        diasRestantes: 3,
      ),
      NotaSAP(
        id: 'nota-fict-03',
        nota: '9000203',
        descricao: 'Revisão fictícia de painel já agendada',
        local: 'SE-HORIZONTE',
        sala: 'SALA-CMD-02',
        textPrioridade: 'Baixa',
        statusSistema: 'MSPR',
        statusUsuario: 'PROG',
        dataVencimento: now.add(const Duration(days: 5)),
        diasRestantes: 5,
      ),
    ],
    ordens: [
      Ordem(
        id: 'ordem-fict-02',
        ordem: '8000202',
        textoBreve: 'CORR_FICT_HORIZONTE_02',
        tipo: 'CORR',
        local: 'SE-HORIZONTE',
        sala: 'SALA-CMD-02',
        statusSistema: 'ABER',
        statusUsuario: 'REGI',
        tolerancia: now.add(const Duration(days: 4)),
      ),
      Ordem(
        id: 'ordem-fict-03',
        ordem: '8000203',
        textoBreve: 'PREV_FICT_HORIZONTE_03',
        tipo: 'PREV',
        local: 'SE-HORIZONTE',
        sala: 'SALA-CMD-02',
        statusSistema: 'ABER',
        statusUsuario: 'REGI',
        tolerancia: now.add(const Duration(days: 6)),
      ),
    ],
    prazoCritico: now.add(const Duration(days: 3)),
    diasRestantes: 3,
    prioridadeCritica: 'Média',
    estaProgramado: false,
    tarefasNotas: const {
      'nota-fict-03': {
        'tarefa': 'TF-FICT-09',
        'status': 'Programada',
      },
    },
    tarefasOrdens: const {},
  );

  final clusterNormal = AtivoCluster(
    localKey: 'USINA-MIRANTE::SALA-AUX-03',
    local: 'USINA-MIRANTE',
    sala: 'SALA-AUX-03',
    notas: [
      NotaSAP(
        id: 'nota-fict-04',
        nota: '9000304',
        descricao: 'Verificação fictícia de iluminação auxiliar',
        local: 'USINA-MIRANTE',
        sala: 'SALA-AUX-03',
        textPrioridade: 'Baixa',
        statusSistema: 'MSPN',
        statusUsuario: 'REGI',
        dataVencimento: now.add(const Duration(days: 18)),
        diasRestantes: 18,
      ),
    ],
    ordens: const [],
    prazoCritico: now.add(const Duration(days: 18)),
    diasRestantes: 18,
    prioridadeCritica: 'Baixa',
    estaProgramado: false,
    tarefasNotas: const {},
    tarefasOrdens: const {},
  );

  final clusterProgramadoSemPrazo = AtivoCluster(
    localKey: 'SE-HORIZONTE::SALA-BAT-04',
    local: 'SE-HORIZONTE',
    sala: 'SALA-BAT-04',
    notas: [
      NotaSAP(
        id: 'nota-fict-05',
        nota: '9000405',
        descricao: 'Manutenção fictícia de banco de baterias já programada',
        local: 'SE-HORIZONTE',
        sala: 'SALA-BAT-04',
        textPrioridade: 'Monitoramento',
        statusSistema: 'MSPR',
        statusUsuario: 'PROG',
      ),
    ],
    ordens: const [],
    prazoCritico: null,
    diasRestantes: null,
    prioridadeCritica: 'Monitoramento',
    estaProgramado: true,
    tarefasNotas: const {
      'nota-fict-05': {
        'tarefa': 'TF-FICT-12',
        'status': 'Agendada',
      },
    },
    tarefasOrdens: const {},
  );

  if (apenasNaoProgramados) {
    return [clusterCriticoMaiorVolume, clusterNormal, clusterAtrasado];
  }
  return [
    clusterCriticoMaiorVolume,
    clusterNormal,
    clusterAtrasado,
    clusterProgramadoSemPrazo,
  ];
}

Widget _wrapApp({
  required ThemeData theme,
  required double textScale,
  required Widget child,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme,
    builder: (context, innerChild) {
      final mq = MediaQuery.of(context);
      return MediaQuery(
        data: mq.copyWith(textScaler: TextScaler.linear(textScale)),
        child: innerChild!,
      );
    },
    home: child,
  );
}

void _configureViewport(WidgetTester tester, _ViewportCase viewport) {
  tester.view.physicalSize = viewport.size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Finder _findPrimaryVerticalScrollable() {
  return find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable &&
        (widget.axisDirection == AxisDirection.down ||
            widget.axisDirection == AxisDirection.up),
  );
}

Finder _findAnyClusterCard() {
  return find.byWidgetPredicate(
    (widget) =>
        widget is Card &&
        widget.key is ValueKey<String> &&
        (widget.key! as ValueKey<String>).value.startsWith('cluster_card_'),
  );
}

Finder _findClusterCardByLocalKey(String localKey) {
  return find.byKey(ValueKey('cluster_card_$localKey'));
}

Finder _findProgramarButtonByLocalKey(String localKey) {
  return find.byKey(ValueKey('cluster_programar_$localKey'));
}

Future<void> _dragUntilFound(
  WidgetTester tester, {
  required Finder target,
  required Finder scrollable,
  required double delta,
  int maxDrags = 35,
}) async {
  final scrollableState = tester.state<ScrollableState>(scrollable);
  final moveStep = Offset(0, -delta);
  for (var i = 0; i < maxDrags && target.evaluate().isEmpty; i++) {
    final before = scrollableState.position.pixels;
    await tester.drag(scrollable, moveStep);
    await tester.pumpAndSettle();
    final after = scrollableState.position.pixels;
    if ((after - before).abs() < 0.5) {
      break;
    }
  }
}

Future<void> _scrollToTop(WidgetTester tester) async {
  final verticalScrollables = _findPrimaryVerticalScrollable();
  if (verticalScrollables.evaluate().isEmpty) return;
  final scrollable = verticalScrollables.first;
  final scrollableState = tester.state<ScrollableState>(scrollable);
  for (var i = 0; i < 30 && scrollableState.position.pixels > 0.5; i++) {
    final before = scrollableState.position.pixels;
    await tester.drag(scrollable, const Offset(0, 260));
    await tester.pumpAndSettle();
    if ((scrollableState.position.pixels - before).abs() < 0.5) {
      break;
    }
  }
}

Future<void> _scrollToFinder(
  WidgetTester tester,
  Finder target, {
  double delta = 180,
}) async {
  final verticalScrollables = _findPrimaryVerticalScrollable();
  if (target.evaluate().isEmpty && verticalScrollables.evaluate().isNotEmpty) {
    final scrollable = verticalScrollables.first;
    final scrollableState = tester.state<ScrollableState>(scrollable);
    final pos = scrollableState.position;

    await _dragUntilFound(
      tester,
      target: target,
      scrollable: scrollable,
      delta: delta,
      maxDrags: 35,
    );

    if (target.evaluate().isEmpty) {
      if (delta > 0 && pos.pixels > pos.minScrollExtent) {
        await _dragUntilFound(
          tester,
          target: target,
          scrollable: scrollable,
          delta: -delta.abs(),
          maxDrags: 35,
        );
      } else if (delta < 0 && pos.pixels < pos.maxScrollExtent) {
        await _dragUntilFound(
          tester,
          target: target,
          scrollable: scrollable,
          delta: delta.abs(),
          maxDrags: 35,
        );
      }
    }
  }

  expect(
    target,
    findsWidgets,
    reason: 'Elemento alvo não encontrado após rolagem: $target',
  );
  await tester.ensureVisible(target.first);
  await tester.pumpAndSettle();
}

Future<void> _expectFirstClusterCard(
  WidgetTester tester, {
  required String expectedLocalKey,
  required String expectedTitle,
  required String secondLocalKey,
  required String reason,
}) async {
  await _scrollToTop(tester);

  final anyClusterCard = _findAnyClusterCard();
  final verticalScrollables = _findPrimaryVerticalScrollable();
  if (anyClusterCard.evaluate().isEmpty &&
      verticalScrollables.evaluate().isNotEmpty) {
    await _dragUntilFound(
      tester,
      target: anyClusterCard,
      scrollable: verticalScrollables.first,
      delta: 160,
      maxDrags: 25,
    );
  }

  final visibleCards = anyClusterCard.evaluate().toList();
  expect(visibleCards, isNotEmpty, reason: reason);

  visibleCards.sort((a, b) {
    final topLeftA = (a.renderObject! as RenderBox).localToGlobal(Offset.zero);
    final topLeftB = (b.renderObject! as RenderBox).localToGlobal(Offset.zero);
    final dy = topLeftA.dy.compareTo(topLeftB.dy);
    if (dy != 0) return dy;
    return topLeftA.dx.compareTo(topLeftB.dx);
  });

  final firstCardWidget = visibleCards.first.widget as Card;
  expect(
    firstCardWidget.key,
    ValueKey('cluster_card_$expectedLocalKey'),
    reason: reason,
  );

  final expectedCardFinder = _findClusterCardByLocalKey(expectedLocalKey);
  await _scrollToFinder(tester, expectedCardFinder);
  expect(
    find.descendant(
      of: expectedCardFinder,
      matching: find.text(expectedTitle),
    ),
    findsOneWidget,
    reason: reason,
  );

  final scrollableState = tester.state<ScrollableState>(
    verticalScrollables.first,
  );
  final firstDocTop =
      scrollableState.position.pixels + tester.getTopLeft(expectedCardFinder).dy;
  final firstDocLeft = tester.getTopLeft(expectedCardFinder).dx;

  final secondCardFinder = _findClusterCardByLocalKey(secondLocalKey);
  await _scrollToFinder(tester, secondCardFinder);
  final secondDocTop =
      scrollableState.position.pixels + tester.getTopLeft(secondCardFinder).dy;
  final secondDocLeft = tester.getTopLeft(secondCardFinder).dx;

  final precedesInDocument = firstDocTop < secondDocTop - 1.0 ||
      ((firstDocTop - secondDocTop).abs() <= 1.0 &&
          firstDocLeft < secondDocLeft);
  expect(
    precedesInDocument,
    isTrue,
    reason:
        '$reason (posição primeiro=($firstDocTop, $firstDocLeft), segundo=($secondDocTop, $secondDocLeft))',
  );
}

void main() {
  group('ClusterAtivosView - Tema Claro TFDS + Navy nas 4 dimensões', () {
    for (final viewport in _requiredViewports) {
      testWidgets(
        '${viewport.label}: sem overflow, controles acionáveis, rótulos legíveis e lista/grafo',
        (tester) async {
          _configureViewport(tester, viewport);
          final capturedErrors = <FlutterErrorDetails>[];
          final originalOnError = FlutterError.onError;
          FlutterError.onError = capturedErrors.add;

          final loaderCalls = <bool>[];

          try {
            await tester.pumpWidget(
              _wrapApp(
                theme: TaskFlowTheme.light(),
                textScale: viewport.textScale,
                child: ClusterAtivosView(
                  clustersLoader: ({required bool apenasNaoProgramados}) async {
                    loaderCalls.add(apenasNaoProgramados);
                    return _buildFictitiousClusters(
                      apenasNaoProgramados: apenasNaoProgramados,
                    );
                  },
                  canEditTasksLoader: () async => false,
                ),
              ),
            );
            await tester.pumpAndSettle();

            // 1. Identidade Navy + TFDS exclusivos do tema Claro
            final appBar = tester.widget<AppBar>(find.byType(AppBar));
            expect(appBar.backgroundColor, TFPrimitiveColors.navy800);
            final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
            expect(scaffold.backgroundColor, TFSemanticColors.light().background);

            // 2. Alcance e acionabilidade de Volume de Demandas e Apenas Não Programados
            final volumeChipFinder =
                find.widgetWithText(ChoiceChip, 'Volume de Demandas');
            await _scrollToFinder(tester, volumeChipFinder, delta: -220);
            expect(volumeChipFinder, findsOneWidget);
            final volumeRect = tester.getRect(volumeChipFinder);
            expect(volumeRect.left, greaterThanOrEqualTo(0));
            expect(volumeRect.right, lessThanOrEqualTo(viewport.size.width));
            expect(volumeRect.width, greaterThan(0));
            expect(volumeRect.height, greaterThan(0));

            // Ordenação padrão por prazo: SE-AURORA (-4d) é o primeiro card de cluster
            await _expectFirstClusterCard(
              tester,
              expectedLocalKey: 'SE-AURORA::SALA-REL-01',
              expectedTitle: 'SE-AURORA',
              secondLocalKey: 'SE-HORIZONTE::SALA-CMD-02',
              reason:
                  'Na ordenação padrão por Prazo Crítico, SE-AURORA deve ocupar a primeira posição.',
            );

            // Acionar Volume de Demandas e validar reordenação (SE-HORIZONTE tem 4 demandas > 2)
            await _scrollToFinder(tester, volumeChipFinder, delta: -180);
            await tester.tap(volumeChipFinder);
            await tester.pumpAndSettle();

            await _expectFirstClusterCard(
              tester,
              expectedLocalKey: 'SE-HORIZONTE::SALA-CMD-02',
              expectedTitle: 'SE-HORIZONTE',
              secondLocalKey: 'SE-AURORA::SALA-REL-01',
              reason:
                  'Após ordenar por Volume de Demandas, SE-HORIZONTE deve assumir a primeira posição.',
            );

            // Validar rótulos legíveis: prazo, contagem e títulos dentro da largura útil
            final horizonteCard =
                _findClusterCardByLocalKey('SE-HORIZONTE::SALA-CMD-02');
            await _scrollToFinder(tester, horizonteCard, delta: -180);
            for (final expectedText in [
              'SE-HORIZONTE',
              'Sala: SALA-CMD-02',
              'Vence em 3 dias',
              '4 Demanda(s)',
            ]) {
              final finder = find.descendant(
                of: horizonteCard,
                matching: find.text(expectedText),
              );
              await _scrollToFinder(tester, finder);
              expect(finder, findsOneWidget);
              final rect = tester.getRect(finder);
              expect(rect.left, greaterThanOrEqualTo(0));
              expect(rect.right, lessThanOrEqualTo(viewport.size.width));
              expect(rect.width, greaterThan(0));
              expect(rect.height, greaterThan(0));
            }

            // Acionar Apenas Não Programados e validar recarga com false
            final switchFinder = find.byType(Switch);
            await _scrollToFinder(tester, switchFinder, delta: -220);
            expect(switchFinder, findsOneWidget);
            final switchRect = tester.getRect(switchFinder);
            expect(switchRect.left, greaterThanOrEqualTo(0));
            expect(switchRect.right, lessThanOrEqualTo(viewport.size.width));

            await tester.tap(switchFinder);
            await tester.pumpAndSettle();
            expect(loaderCalls, containsAllInOrder([true, false]));

            final semPrazoFinder = find.text('Sem prazo definido');
            await _scrollToFinder(tester, semPrazoFinder);
            expect(semPrazoFinder, findsOneWidget);

            // Alternar para Grafo e validar ausência de overflow e controles do grafo
            final graphToggle = find.byTooltip('Visualizar Grafo/Relações');
            expect(graphToggle, findsOneWidget);
            await tester.tap(graphToggle);
            await tester.pumpAndSettle();

            expect(find.byType(ClusterVisualizadorGrafico), findsOneWidget);
            expect(find.text('Todas Demandas'), findsOneWidget);
            expect(find.text('Todos os Prazos'), findsOneWidget);

            // Alternar orientação do grafo
            final verticalBtn = find.byTooltip('Layout Vertical');
            await _scrollToFinder(tester, verticalBtn);
            await tester.tap(verticalBtn);
            await tester.pumpAndSettle();

            // Expandir primeiro nó de local no grafo (SE-HORIZONTE) e abrir painel de detalhes
            final localNodeFinder = find.text('SE-HORIZONTE');
            await _scrollToFinder(tester, localNodeFinder);
            await tester.tap(localNodeFinder.first);
            await tester.pumpAndSettle();

            final progGraphBtn = find.text('Programar Selecionados');
            await _scrollToFinder(tester, progGraphBtn);
            expect(progGraphBtn, findsOneWidget);

            // Regra de permissão no grafo: botão desabilitado quando canEditTasks == false
            final progGraphButtonWidget = tester.widget<ElevatedButton>(
              find.ancestor(
                of: progGraphBtn,
                matching: find.byType(ElevatedButton),
              ),
            );
            expect(progGraphButtonWidget.onPressed, isNull);

            // Retornar para modo Lista
            final listToggle = find.byTooltip('Visualizar Lista');
            await tester.tap(listToggle);
            await tester.pumpAndSettle();
            expect(find.byType(ClusterVisualizadorGrafico), findsNothing);

            expect(
              capturedErrors,
              isEmpty,
              reason:
                  'Nenhum erro de layout/overflow esperado em ${viewport.label}: $capturedErrors',
            );
          } finally {
            FlutterError.onError = originalOnError;
          }
        },
      );
    }
  });

  group('ClusterAtivosView - Estados (carregamento, vazio, sucesso, erro) e regras',
      () {
    testWidgets(
      'Estado de carregamento exibe indicador sem overflow em 320x640/200%',
      (tester) async {
        _configureViewport(tester, _requiredViewports.first);
        final completer = Completer<List<AtivoCluster>>();
        final capturedErrors = <FlutterErrorDetails>[];
        final originalOnError = FlutterError.onError;
        FlutterError.onError = capturedErrors.add;

        try {
          await tester.pumpWidget(
            _wrapApp(
              theme: TaskFlowTheme.light(),
              textScale: 2.0,
              child: ClusterAtivosView(
                clustersLoader: ({required bool apenasNaoProgramados}) =>
                    completer.future,
                canEditTasksLoader: () async => true,
              ),
            ),
          );
          // Primeira reconstrução após resolução da checagem de permissão,
          // mantendo o Completer de clusters pendente.
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));

          expect(completer.isCompleted, isFalse);
          expect(
            find.byKey(const ValueKey('cluster_ativos_loading_state')),
            findsOneWidget,
          );
          final indicatorFinder = find.byType(CircularProgressIndicator);
          expect(indicatorFinder, findsOneWidget);
          final indicatorRect = tester.getRect(indicatorFinder);
          expect(indicatorRect.top, greaterThanOrEqualTo(0));
          expect(indicatorRect.bottom, lessThanOrEqualTo(640));
          expect(capturedErrors, isEmpty);

          completer.complete(
            _buildFictitiousClusters(apenasNaoProgramados: true),
          );
          await tester.pumpAndSettle();

          expect(find.byType(CircularProgressIndicator), findsNothing);
          final auroraCard =
              _findClusterCardByLocalKey('SE-AURORA::SALA-REL-01');
          await _scrollToFinder(tester, auroraCard);
          expect(
            find.descendant(
              of: auroraCard,
              matching: find.text('SE-AURORA'),
            ),
            findsOneWidget,
          );
          expect(capturedErrors, isEmpty);
        } finally {
          FlutterError.onError = originalOnError;
        }
      },
    );

    testWidgets('Estado vazio exibe mensagem padrão sem overflow',
        (tester) async {
      _configureViewport(tester, _requiredViewports[1]);
      final capturedErrors = <FlutterErrorDetails>[];
      final originalOnError = FlutterError.onError;
      FlutterError.onError = capturedErrors.add;

      try {
        await tester.pumpWidget(
          _wrapApp(
            theme: TaskFlowTheme.light(),
            textScale: 1.6,
            child: ClusterAtivosView(
              clustersLoader: ({required bool apenasNaoProgramados}) async =>
                  const [],
              canEditTasksLoader: () async => true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Nenhum ativo com demandas pendentes encontrado.'),
          findsOneWidget,
        );
        expect(capturedErrors, isEmpty);
      } finally {
        FlutterError.onError = originalOnError;
      }
    });

    testWidgets(
      'Estado de erro exibe SnackBar e permite tentar novamente com sucesso',
      (tester) async {
        _configureViewport(tester, _requiredViewports.first);
        var shouldFail = true;
        final capturedErrors = <FlutterErrorDetails>[];
        final originalOnError = FlutterError.onError;
        FlutterError.onError = capturedErrors.add;

        try {
          await tester.pumpWidget(
            _wrapApp(
              theme: TaskFlowTheme.light(),
              textScale: 2.0,
              child: ClusterAtivosView(
                clustersLoader: ({required bool apenasNaoProgramados}) async {
                  if (shouldFail) {
                    throw Exception('Falha simulada de carregamento');
                  }
                  return _buildFictitiousClusters(
                    apenasNaoProgramados: apenasNaoProgramados,
                  );
                },
                canEditTasksLoader: () async => true,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.textContaining('Erro ao carregar clusters'),
            findsOneWidget,
          );
          final retryBtn = find.text('Tentar novamente');
          await _scrollToFinder(tester, retryBtn);
          expect(retryBtn, findsOneWidget);

          shouldFail = false;
          await tester.tap(retryBtn);
          await tester.pumpAndSettle();

          await _scrollToFinder(tester, find.text('SE-AURORA'));
          expect(find.text('SE-AURORA'), findsOneWidget);
          expect(capturedErrors, isEmpty);
        } finally {
          FlutterError.onError = originalOnError;
        }
      },
    );

    testWidgets(
      'Preserva busca, filtro de local, seleção automática e rejeição sem permissão',
      (tester) async {
        _configureViewport(tester, _requiredViewports.last);
        var dialogOpened = false;

        await tester.pumpWidget(
          _wrapApp(
            theme: TaskFlowTheme.light(),
            textScale: 1.0,
            child: ClusterAtivosView(
              clustersLoader: ({required bool apenasNaoProgramados}) async =>
                  _buildFictitiousClusters(
                apenasNaoProgramados: apenasNaoProgramados,
              ),
              canEditTasksLoader: () async => false,
              taskDialogBuilder: (
                context, {
                required DateTime startDate,
                required DateTime endDate,
                NotaSAP? notaSAP,
                Ordem? ordem,
              }) async {
                dialogOpened = true;
                return null;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Seleção automática: nota já programada (9000203) não vem marcada,
        // enquanto demandas não programadas vêm marcadas
        final cardHorizonte = find.ancestor(
          of: find.text('SE-HORIZONTE'),
          matching: find.byType(Card),
        );
        final checkboxes = tester
            .widgetList<Checkbox>(
              find.descendant(
                of: cardHorizonte,
                matching: find.byType(Checkbox),
              ),
            )
            .toList();
        // 2 notas + 2 ordens + 1 checkbox "Todas" = 5 checkboxes
        expect(checkboxes.length, 5);
        expect(checkboxes[0].value, isTrue); // 9000202 não programada
        expect(checkboxes[1].value, isFalse); // 9000203 já programada
        expect(checkboxes[2].value, isTrue); // 8000202 não programada
        expect(checkboxes[3].value, isTrue); // 8000203 não programada
        expect(checkboxes[4].value, isFalse); // Todas (nem todas marcadas)

        // Regra que rejeita programação sem permissão
        final programarBtn = find.descendant(
          of: cardHorizonte,
          matching: find.text('Programar'),
        );
        await tester.tap(programarBtn);
        await tester.pumpAndSettle();

        expect(dialogOpened, isFalse);
        expect(
          find.text(
            'Permissão negada. Apenas coordenadores ou gerentes podem programar tarefas.',
          ),
          findsOneWidget,
        );

        // Filtro de busca por texto
        await tester.enterText(
          find.byType(TextField).first,
          'MIRANTE',
        );
        await tester.pumpAndSettle();
        expect(find.text('USINA-MIRANTE'), findsOneWidget);
        expect(find.text('SE-AURORA'), findsNothing);

        // Limpar busca e abrir seletor de Local
        await tester.enterText(find.byType(TextField).first, '');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Local'));
        await tester.pumpAndSettle();
        expect(find.byType(MultiSelectFilterDialog), findsOneWidget);
      },
    );

    testWidgets('Com permissão, aciona fluxo de diálogo de programação',
        (tester) async {
      _configureViewport(tester, _requiredViewports.last);
      NotaSAP? capturedNota;

      await tester.pumpWidget(
        _wrapApp(
          theme: TaskFlowTheme.light(),
          textScale: 1.0,
          child: ClusterAtivosView(
            clustersLoader: ({required bool apenasNaoProgramados}) async =>
                _buildFictitiousClusters(
              apenasNaoProgramados: apenasNaoProgramados,
            ),
            canEditTasksLoader: () async => true,
            taskDialogBuilder: (
              context, {
              required DateTime startDate,
              required DateTime endDate,
              NotaSAP? notaSAP,
              Ordem? ordem,
            }) async {
              capturedNota = notaSAP;
              return null;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final cardAurora = find.ancestor(
        of: find.text('SE-AURORA'),
        matching: find.byType(Card),
      );
      await tester.tap(
        find.descendant(of: cardAurora, matching: find.text('Programar')),
      );
      await tester.pumpAndSettle();

      expect(capturedNota, isNotNull);
      expect(capturedNota!.nota, '9000101');
    });
  });

  group(
    'Paridade nos temas Escuro e AXIA (sem vazamento da evolução do Claro)',
    () {
      final themes = <String, ({ThemeData theme, Color expectedBg})>{
        'Escuro': (
          theme: TaskFlowTheme.dark(),
          expectedBg: TFSemanticColors.dark().background,
        ),
        'AXIA': (
          theme: TaskFlowTheme.axia(),
          expectedBg: TFSemanticColors.axia().background,
        ),
      };

      for (final entry in themes.entries) {
        for (final viewport in [
          _requiredViewports.last, // 1440x900/100%
          _requiredViewports.first, // 320x640/200%
        ]) {
          testWidgets(
            '${entry.key} (${viewport.label}): preserva tema original e paridade operacional',
            (tester) async {
              _configureViewport(tester, viewport);
              final capturedErrors = <FlutterErrorDetails>[];
              final originalOnError = FlutterError.onError;
              FlutterError.onError = capturedErrors.add;

              try {
                await tester.pumpWidget(
                  _wrapApp(
                    theme: entry.value.theme,
                    textScale: viewport.textScale,
                    child: ClusterAtivosView(
                      clustersLoader: ({
                        required bool apenasNaoProgramados,
                      }) async =>
                          _buildFictitiousClusters(
                        apenasNaoProgramados: apenasNaoProgramados,
                      ),
                      canEditTasksLoader: () async => false,
                    ),
                  ),
                );
                await tester.pumpAndSettle();

                // Confirma tema assentado e que o estilo exclusivo Navy do Claro não vazou para Escuro/AXIA
                final scaffoldElement = tester.element(find.byType(Scaffold));
                final settledTheme = Theme.of(scaffoldElement);
                final settledColors =
                    settledTheme.extension<TaskFlowThemeExtension>()?.colors;
                expect(settledTheme.brightness, entry.value.theme.brightness);
                expect(settledColors?.background, entry.value.expectedBg);

                final appBar = tester.widget<AppBar>(find.byType(AppBar));
                expect(appBar.backgroundColor, isNot(TFPrimitiveColors.navy800));

                final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
                expect(scaffold.backgroundColor, entry.value.expectedBg);

                // Confirma paridade funcional: ordenação, grafo e rejeição sem permissão
                final volumeChip =
                    find.widgetWithText(ChoiceChip, 'Volume de Demandas');
                await _scrollToFinder(tester, volumeChip, delta: -180);
                await tester.tap(volumeChip);
                await tester.pumpAndSettle();

                final horizonteCard =
                    _findClusterCardByLocalKey('SE-HORIZONTE::SALA-CMD-02');
                await _scrollToFinder(tester, horizonteCard);
                expect(
                  find.descendant(
                    of: horizonteCard,
                    matching: find.text('SE-HORIZONTE'),
                  ),
                  findsOneWidget,
                );

                final graphToggle = find.byTooltip('Visualizar Grafo/Relações');
                expect(graphToggle, findsOneWidget);
                await tester.tap(graphToggle);
                await tester.pumpAndSettle();
                expect(
                  find.byType(ClusterVisualizadorGrafico),
                  findsOneWidget,
                );

                final listToggle = find.byTooltip('Visualizar Lista');
                expect(listToggle, findsOneWidget);
                await tester.tap(listToggle);
                await tester.pumpAndSettle();
                expect(
                  find.byType(ClusterVisualizadorGrafico),
                  findsNothing,
                );

                final auroraCard =
                    _findClusterCardByLocalKey('SE-AURORA::SALA-REL-01');
                await _scrollToFinder(tester, auroraCard);
                expect(
                  find.descendant(
                    of: auroraCard,
                    matching: find.text('SE-AURORA'),
                  ),
                  findsOneWidget,
                );

                final programarBtn =
                    _findProgramarButtonByLocalKey('SE-AURORA::SALA-REL-01');
                await _scrollToFinder(tester, programarBtn);
                expect(programarBtn, findsOneWidget);
                await tester.tap(programarBtn);
                await tester.pumpAndSettle();

                expect(
                  find.text(
                    'Permissão negada. Apenas coordenadores ou gerentes podem programar tarefas.',
                  ),
                  findsOneWidget,
                );

                expect(
                  capturedErrors,
                  isEmpty,
                  reason:
                      'Nenhum overflow esperado em ${entry.key} (${viewport.label}): $capturedErrors',
                );
              } finally {
                FlutterError.onError = originalOnError;
              }
            },
          );
        }
      }
    },
  );
}
