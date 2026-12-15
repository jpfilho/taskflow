import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/widgets/analytics_view.dart';

const String _fictitiousAuthorizedRole = 'ROOT_FICTICIO_MEMORIA';

List<Task> _buildFictitiousTasks() {
  final now = DateTime.now();
  final pastStart = now.subtract(const Duration(days: 5));
  final pastEnd = now.subtract(const Duration(days: 2));
  final ongoingStart = now.subtract(const Duration(days: 1));
  final ongoingEnd = now.add(const Duration(days: 2));
  final futureStart = now.add(const Duration(days: 5));
  final futureEnd = now.add(const Duration(days: 8));

  return [
    Task(
      id: 'fict-001',
      status: 'Concluída',
      regional: 'Regional Norte',
      divisao: 'Divisão Alta Tensão',
      tipo: 'Manutenção Preventiva de Subestação',
      tarefa: 'Revisão programada de disjuntores fictícios',
      coordenador: 'Coord. Fictício A ($_fictitiousAuthorizedRole)',
      dataInicio: pastStart,
      dataFim: pastEnd,
    ),
    Task(
      id: 'fict-002',
      status: 'Concluída',
      regional: 'Regional Centro-Oeste',
      divisao: 'Divisão Linhas',
      tipo: 'Inspeção Termográfica de Linha',
      tarefa: 'Levantamento termográfico em circuito fictício',
      coordenador: 'Coord. Fictício B',
      dataInicio: pastStart,
      dataFim: pastEnd,
    ),
    Task(
      id: 'fict-003',
      status: 'Em Andamento',
      regional: 'Regional Norte',
      divisao: 'Divisão Alta Tensão',
      tipo: 'Manutenção Preventiva de Subestação',
      tarefa: 'Ensaios dielétricos em barramento fictício',
      coordenador: 'Coord. Fictício C',
      dataInicio: ongoingStart,
      dataFim: ongoingEnd,
    ),
    Task(
      id: 'fict-004',
      status: 'Em Andamento',
      regional: 'Regional Sudeste Metropolitana',
      divisao: 'Divisão Operação',
      tipo: 'Substituição de Transformador',
      tarefa: 'Troca de equipamento auxiliar fictício',
      coordenador: 'Coord. Fictício D',
      dataInicio: ongoingStart,
      dataFim: ongoingEnd,
    ),
    Task(
      id: 'fict-005',
      status: 'Programada',
      regional: 'Regional Centro-Oeste',
      divisao: 'Divisão Linhas',
      tipo: 'Inspeção Termográfica de Linha',
      tarefa: 'Inspeção preventiva de seccionadoras fictícias',
      coordenador: 'Coord. Fictício E',
      dataInicio: futureStart,
      dataFim: futureEnd,
    ),
    Task(
      id: 'fict-006',
      status: 'Atrasada',
      regional: 'Regional Sul',
      divisao: 'Divisão Emergência',
      tipo: 'Atendimento Operacional Emergencial',
      tarefa: 'Recomposição de circuito fictício',
      coordenador: 'Coord. Fictício F',
      dataInicio: pastStart,
      dataFim: pastEnd,
    ),
  ];
}

Future<List<FlutterErrorDetails>> _pumpAnalyticsView(
  WidgetTester tester, {
  required ThemeData theme,
  required Size size,
  required double textScale,
  required Widget child,
  bool settle = true,
}) async {
  final capturedErrors = <FlutterErrorDetails>[];
  final previousOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    capturedErrors.add(details);
  };
  addTearDown(() {
    FlutterError.onError = previousOnError;
  });

  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: TextScaler.linear(textScale),
        ),
        child: child,
      ),
    ),
  );

  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }

  return capturedErrors;
}

void main() {
  group('AnalyticsView - Tema Claro (TFDS + Navy) matriz de viewports', () {
    final viewports = <({String label, Size size, double textScale})>[
      (label: '320x640 / 200%', size: const Size(320, 640), textScale: 2.0),
      (label: '390x844 / 160%', size: const Size(390, 844), textScale: 1.6),
      (label: '768x900 / 160%', size: const Size(768, 900), textScale: 1.6),
      (label: '1440x900 / 100%', size: const Size(1440, 900), textScale: 1.0),
    ];

    for (final vp in viewports) {
      testWidgets(
        'renderiza sem overflow, com identidade navy, cores semânticas e rolagem em ${vp.label}',
        (tester) async {
          final tasks = _buildFictitiousTasks();
          final errors = await _pumpAnalyticsView(
            tester,
            theme: TaskFlowTheme.light(),
            size: vp.size,
            textScale: vp.textScale,
            child: AnalyticsView(filteredTasks: tasks),
          );

          expect(
            errors,
            isEmpty,
            reason: 'Não deve haver overflow ou erro de layout em ${vp.label}',
          );
          expect(tester.takeException(), isNull);

          // Identidade navy exclusiva do tema Claro
          final headerFinder = find.byKey(
            const ValueKey('analytics_claro_header'),
          );
          expect(headerFinder, findsOneWidget);
          final headerContainer = tester.widget<Container>(headerFinder);
          final headerDecoration = headerContainer.decoration as BoxDecoration;
          expect(headerDecoration.color, TFPrimitiveColors.navy800);

          expect(find.text('Análises e Gráficos'), findsOneWidget);
          expect(
            find.text(
              'Distribuição analítica de atividades por status, tipo e regional.',
            ),
            findsOneWidget,
          );

          // Métricas preservadas
          final metricsFinder = find.byKey(
            const ValueKey('analytics_claro_metrics_grid'),
          );
          expect(metricsFinder, findsOneWidget);
          expect(
            find.descendant(
              of: metricsFinder,
              matching: find.text('Total de Atividades'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(of: metricsFinder, matching: find.text('6')),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: metricsFinder,
              matching: find.text('Taxa de Conclusão'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(of: metricsFinder, matching: find.text('33.3%')),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: metricsFinder,
              matching: find.text('Em Andamento'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: metricsFinder,
              matching: find.text('Programadas'),
            ),
            findsOneWidget,
          );

          // Séries e rótulos preservados
          expect(find.text('Distribuição por Status'), findsOneWidget);
          expect(find.text('Atividades por Tipo'), findsOneWidget);
          expect(find.text('Atividades por Regional'), findsOneWidget);
          expect(find.text('Concluída'), findsOneWidget);
          expect(find.text('2 (33.3%)'), findsNWidgets(2));
          expect(find.text('1 (16.7%)'), findsNWidgets(2));
          expect(
            find.text('Manutenção Preventiva de Subestação'),
            findsOneWidget,
          );
          expect(find.text('Inspeção Termográfica de Linha'), findsOneWidget);
          expect(find.text('Regional Sudeste Metropolitana'), findsOneWidget);

          // Cores semânticas preservadas nas barras de status
          final lightColors = TFSemanticColors.light();
          final barColors = tester
              .widgetList<LinearProgressIndicator>(
                find.byType(LinearProgressIndicator),
              )
              .map((indicator) => indicator.valueColor?.value)
              .whereType<Color>()
              .toSet();
          expect(barColors, contains(lightColors.success));
          expect(barColors, contains(lightColors.warning));
          expect(barColors, contains(lightColors.primary));
          expect(barColors, contains(lightColors.danger));

          // Rolagem e alcance até o último bloco (Atividades por Regional)
          expect(find.byType(SingleChildScrollView), findsOneWidget);
          await tester.ensureVisible(find.text('Atividades por Regional'));
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('Regional Sul'));
          await tester.pumpAndSettle();

          final regionalTitleRect = tester.getRect(
            find.text('Atividades por Regional'),
          );
          final regionalLastRect = tester.getRect(find.text('Regional Sul'));
          expect(regionalTitleRect.left, greaterThanOrEqualTo(0));
          expect(
            regionalTitleRect.right,
            lessThanOrEqualTo(vp.size.width + 0.5),
          );
          expect(regionalLastRect.left, greaterThanOrEqualTo(0));
          expect(
            regionalLastRect.right,
            lessThanOrEqualTo(vp.size.width + 0.5),
          );
          expect(regionalLastRect.top, greaterThanOrEqualTo(-0.5));
          expect(
            regionalLastRect.bottom,
            lessThanOrEqualTo(vp.size.height + 0.5),
          );

          expect(
            errors,
            isEmpty,
            reason: 'Não deve haver overflow após rolagem em ${vp.label}',
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('AnalyticsView - Adaptação progressiva de rótulos antes de reorganizar', () {
    testWidgets(
      'mantém 4 KPIs e gráficos lado a lado em 1440x900/100%',
      (tester) async {
        final errors = await _pumpAnalyticsView(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(1440, 900),
          textScale: 1.0,
          child: AnalyticsView(filteredTasks: _buildFictitiousTasks()),
        );
        expect(errors, isEmpty);

        final metricsFinder = find.byKey(
          const ValueKey('analytics_claro_metrics_grid'),
        );
        final totalRect = tester.getRect(
          find.descendant(
            of: metricsFinder,
            matching: find.text('Total de Atividades'),
          ),
        );
        final programadasRect = tester.getRect(
          find.descendant(
            of: metricsFinder,
            matching: find.text('Programadas'),
          ),
        );
        expect(programadasRect.left, greaterThan(totalRect.right));
        expect((programadasRect.top - totalRect.top).abs(), lessThan(8));

        final statusRect = tester.getRect(find.text('Distribuição por Status'));
        final tipoRect = tester.getRect(find.text('Atividades por Tipo'));
        expect(tipoRect.left, greaterThan(statusRect.right));
        expect((tipoRect.top - statusRect.top).abs(), lessThan(8));
      },
    );

    testWidgets(
      'adapta rótulos em 2 colunas em 390x844/160% antes de colapsar para 1 coluna',
      (tester) async {
        final errors = await _pumpAnalyticsView(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(390, 844),
          textScale: 1.6,
          child: AnalyticsView(filteredTasks: _buildFictitiousTasks()),
        );
        expect(errors, isEmpty);

        final metricsFinder = find.byKey(
          const ValueKey('analytics_claro_metrics_grid'),
        );
        final totalRect = tester.getRect(
          find.descendant(
            of: metricsFinder,
            matching: find.text('Total de Atividades'),
          ),
        );
        final taxaRect = tester.getRect(
          find.descendant(
            of: metricsFinder,
            matching: find.text('Taxa de Conclusão'),
          ),
        );
        final andamentoRect = tester.getRect(
          find.descendant(
            of: metricsFinder,
            matching: find.text('Em Andamento'),
          ),
        );

        // 2 colunas preservadas enquanto rótulos e valores se adaptam internamente
        expect(taxaRect.left, greaterThan(totalRect.right));
        expect(andamentoRect.top, greaterThan(totalRect.bottom));
      },
    );

    testWidgets(
      'reorganiza para 1 coluna apenas em 320x640/200% preservando legibilidade',
      (tester) async {
        final errors = await _pumpAnalyticsView(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(320, 640),
          textScale: 2.0,
          child: AnalyticsView(filteredTasks: _buildFictitiousTasks()),
        );
        expect(errors, isEmpty);

        final metricsFinder = find.byKey(
          const ValueKey('analytics_claro_metrics_grid'),
        );
        final totalRect = tester.getRect(
          find.descendant(
            of: metricsFinder,
            matching: find.text('Total de Atividades'),
          ),
        );
        final taxaRect = tester.getRect(
          find.descendant(
            of: metricsFinder,
            matching: find.text('Taxa de Conclusão'),
          ),
        );

        expect(taxaRect.top, greaterThan(totalRect.bottom));
        expect(totalRect.right, lessThanOrEqualTo(320.5));
        expect(taxaRect.right, lessThanOrEqualTo(320.5));
      },
    );
  });

  group('AnalyticsView - Estados assíncronos em memória no Claro (320x640/200%)', () {
    testWidgets(
      'exibe carregamento e dados via statisticsLoader sem overflow',
      (tester) async {
        final completer = Completer<Map<String, dynamic>>();
        final errors = await _pumpAnalyticsView(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(320, 640),
          textScale: 2.0,
          settle: false,
          child: AnalyticsView(statisticsLoader: () => completer.future),
        );

        expect(errors, isEmpty);
        expect(find.byType(TFLoading), findsOneWidget);
        expect(
          find.text('Carregando análises estatísticas...'),
          findsOneWidget,
        );

        completer.complete({
          'total': 4,
          'concluidas': 2,
          'emAndamento': 1,
          'programadas': 1,
          'porStatus': {'Concluída': 2, 'Em Andamento': 1, 'Programada': 1},
          'porTipo': {'Inspeção Fictícia': 3, 'Manutenção Fictícia': 1},
          'porRegional': {'Regional Norte': 2, 'Regional Sul': 2},
        });
        await tester.pumpAndSettle();

        expect(errors, isEmpty);
        expect(find.text('50.0%'), findsOneWidget);
        expect(find.text('Inspeção Fictícia'), findsOneWidget);
      },
    );

    testWidgets(
      'exibe estado vazio em 320x640/200% sem overflow',
      (tester) async {
        final emptyErrors = await _pumpAnalyticsView(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(320, 640),
          textScale: 2.0,
          child: AnalyticsView(
            statisticsLoader: () async => <String, dynamic>{},
          ),
        );
        expect(emptyErrors, isEmpty);
        expect(find.byType(TFEmptyState), findsOneWidget);
        expect(find.text('Nenhum dado disponível'), findsOneWidget);
      },
    );

    testWidgets(
      'exibe estado de erro em 320x640/200% sem overflow',
      (tester) async {
        final errorCompleter = Completer<Map<String, dynamic>>();
        final errorErrors = await _pumpAnalyticsView(
          tester,
          theme: TaskFlowTheme.light(),
          size: const Size(320, 640),
          textScale: 2.0,
          settle: false,
          child: AnalyticsView(statisticsLoader: () => errorCompleter.future),
        );
        errorCompleter.completeError('Falha simulada em memória');
        await tester.pumpAndSettle();

        expect(errorErrors, isEmpty);
        expect(find.text('Erro ao carregar estatísticas'), findsOneWidget);
        expect(find.text('Falha simulada em memória'), findsOneWidget);
      },
    );
  });

  group('AnalyticsView - Paridade inalterada nos temas Escuro e AXIA', () {
    testWidgets(
      'mantém renderização original no tema Escuro (1440x900/100%)',
      (tester) async {
        final errors = await _pumpAnalyticsView(
          tester,
          theme: TaskFlowTheme.dark(),
          size: const Size(1440, 900),
          textScale: 1.0,
          child: AnalyticsView(filteredTasks: _buildFictitiousTasks()),
        );

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);

        // Não aplica o cabeçalho nem o grid exclusivos do tema Claro
        expect(
          find.byKey(const ValueKey('analytics_claro_header')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('analytics_claro_metrics_grid')),
          findsNothing,
        );

        // Mantém estrutura original do checkpoint 9d5af11
        expect(find.byType(TFPageHeader), findsOneWidget);
        expect(find.byType(GridView), findsOneWidget);
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, TFPrimitiveColors.slate950);

        expect(find.text('Total de Atividades'), findsOneWidget);
        expect(find.text('Taxa de Conclusão'), findsOneWidget);
        expect(find.text('33.3%'), findsOneWidget);
        expect(find.text('Distribuição por Status'), findsOneWidget);
        expect(find.text('Atividades por Tipo'), findsOneWidget);
        expect(find.text('Atividades por Regional'), findsOneWidget);
      },
    );

    testWidgets(
      'mantém renderização original no tema AXIA (1440x900/100%)',
      (tester) async {
        final errors = await _pumpAnalyticsView(
          tester,
          theme: TaskFlowTheme.axia(),
          size: const Size(1440, 900),
          textScale: 1.0,
          child: AnalyticsView(filteredTasks: _buildFictitiousTasks()),
        );

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);

        // Não aplica o cabeçalho nem o grid exclusivos do tema Claro
        expect(
          find.byKey(const ValueKey('analytics_claro_header')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('analytics_claro_metrics_grid')),
          findsNothing,
        );

        // Mantém estrutura original do checkpoint 9d5af11
        expect(find.byType(TFPageHeader), findsOneWidget);
        expect(find.byType(GridView), findsOneWidget);
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, TFPrimitiveColors.axiaOffWhite);

        expect(find.text('Total de Atividades'), findsOneWidget);
        expect(find.text('Taxa de Conclusão'), findsOneWidget);
        expect(find.text('33.3%'), findsOneWidget);
        expect(find.text('Distribuição por Status'), findsOneWidget);
        expect(find.text('Atividades por Tipo'), findsOneWidget);
        expect(find.text('Atividades por Regional'), findsOneWidget);
      },
    );
  });
}
