import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/widgets/comprehensive_dashboard.dart';

class _FakeTaskService implements TaskService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FictionalDashboardFixture {
  final List<Task> tasks;
  final List<DashboardNotaItem> notas;
  final List<DashboardOrdemItem> ordens;
  final List<DashboardATItem> ats;
  final List<DashboardSIItem> sis;
  int loadCount = 0;

  _FictionalDashboardFixture({
    required this.tasks,
    required this.notas,
    required this.ordens,
    required this.ats,
    required this.sis,
  });

  factory _FictionalDashboardFixture.sample() {
    final now = DateTime.now();
    return _FictionalDashboardFixture(
      tasks: [
        Task(
          id: 'fict-task-1',
          status: 'EM ANDAMENTO',
          regional: 'REGIONAL FICTICIA',
          divisao: 'DIVISAO A',
          tipo: 'MAN',
          tarefa: 'Inspeção fictícia de subestação',
          coordenador: 'Coord. Fictício 1',
          dataInicio: now.subtract(const Duration(days: 3)),
          dataFim: now.add(const Duration(days: 3)),
        ),
        Task(
          id: 'fict-task-2',
          status: 'CONCLUIDA',
          regional: 'REGIONAL FICTICIA',
          divisao: 'DIVISAO A',
          tipo: 'PRV',
          tarefa: 'Manutenção preventiva fictícia',
          coordenador: 'Coord. Fictício 2',
          dataInicio: now.subtract(const Duration(days: 10)),
          dataFim: now.subtract(const Duration(days: 5)),
        ),
        Task(
          id: 'fict-task-3',
          status: 'PROGRAMADA',
          regional: 'REGIONAL FICTICIA',
          divisao: 'DIVISAO B',
          tipo: 'PRG',
          tarefa: 'Operação programada fictícia',
          coordenador: 'Coord. Fictício 3',
          dataInicio: now.add(const Duration(days: 5)),
          dataFim: now.add(const Duration(days: 10)),
        ),
        Task(
          id: 'fict-task-4',
          status: 'ATRASADA',
          regional: 'REGIONAL FICTICIA',
          divisao: 'DIVISAO B',
          tipo: 'COR',
          tarefa: 'Correção pendente fictícia',
          coordenador: 'Coord. Fictício 4',
          dataInicio: now.subtract(const Duration(days: 8)),
          dataFim: now.subtract(const Duration(days: 2)),
        ),
        Task(
          id: 'fict-task-5',
          status: 'EXECUCAO',
          regional: 'REGIONAL FICTICIA',
          divisao: 'DIVISAO C',
          tipo: 'MAN',
          tarefa: 'Execução emergencial fictícia',
          coordenador: 'Coord. Fictício 5',
          dataInicio: now.subtract(const Duration(days: 4)),
          dataFim: now.subtract(const Duration(days: 1)),
        ),
      ],
      notas: [
        const DashboardNotaItem(
          statusSistema: 'MSPN',
          textPrioridade: 'Alta',
          tipo: 'M2',
          diasRestantes: -3,
        ),
        const DashboardNotaItem(
          statusSistema: 'MSPN',
          textPrioridade: 'Muito Alta',
          tipo: 'M1',
          diasRestantes: 15,
        ),
        const DashboardNotaItem(
          statusSistema: 'MSEN',
          textPrioridade: 'Média',
          tipo: 'M2',
          diasRestantes: 45,
        ),
        const DashboardNotaItem(
          statusSistema: 'MSPN',
          textPrioridade: 'Baixa',
          tipo: 'M3',
          diasRestantes: null,
        ),
      ],
      ordens: [
        const DashboardOrdemItem(statusSistema: 'LIB', tipo: 'PM01'),
        const DashboardOrdemItem(statusSistema: 'ABER', tipo: 'PM02'),
        const DashboardOrdemItem(statusSistema: 'ENTE', tipo: 'PM01'),
      ],
      ats: [
        const DashboardATItem(statusSistema: 'ATIVA'),
        const DashboardATItem(statusSistema: 'CONCLUIDA'),
      ],
      sis: [
        const DashboardSIItem(statusSistema: 'APROVADA', tipo: 'PROG'),
      ],
    );
  }

  ComprehensiveDashboard buildWidget({Key? key}) {
    return ComprehensiveDashboard(
      key: key,
      taskService: _FakeTaskService(),
      filteredTasks: List<Task>.of(tasks),
      notasLoader: () async {
        loadCount++;
        return List<DashboardNotaItem>.of(notas);
      },
      ordensLoader: () async => List<DashboardOrdemItem>.of(ordens),
      atsLoader: () async => List<DashboardATItem>.of(ats),
      sisLoader: () async => List<DashboardSIItem>.of(sis),
    );
  }
}

class _FictionalAuthorizedRoleGate extends StatelessWidget {
  final String fictionalRole;
  final Widget child;

  const _FictionalAuthorizedRoleGate({
    required this.fictionalRole,
    required this.child,
  });

  bool get _isAuthorized => fictionalRole == 'ROOT_FICTICIO';

  @override
  Widget build(BuildContext context) {
    if (!_isAuthorized) {
      return const Scaffold(
        body: Center(
          child: Text('Acesso restrito ao papel autorizado'),
        ),
      );
    }
    return child;
  }
}

Future<List<FlutterErrorDetails>> _pumpDashboard(
  WidgetTester tester, {
  required ThemeData theme,
  required Size viewportSize,
  required double textScale,
  required Widget child,
}) async {
  final errors = <FlutterErrorDetails>[];
  final previousOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    errors.add(details);
  };
  addTearDown(() {
    FlutterError.onError = previousOnError;
  });

  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      builder: (context, widget) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: widget!,
        );
      },
      home: child,
    ),
  );
  await tester.pumpAndSettle();

  return errors;
}

void _expectNoFlutterErrors(List<FlutterErrorDetails> errors) {
  expect(
    errors,
    isEmpty,
    reason: errors.map((e) => e.exceptionAsString()).join('\n'),
  );
}

Future<void> _expectReachableByScroll(
  WidgetTester tester,
  Finder finder,
  Size viewportSize,
) async {
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  final rect = tester.getRect(finder);
  expect(rect.left, greaterThanOrEqualTo(-0.5));
  expect(rect.right, lessThanOrEqualTo(viewportSize.width + 0.5));
  expect(rect.top, greaterThanOrEqualTo(-0.5));
  expect(rect.bottom, lessThanOrEqualTo(viewportSize.height + 0.5));
}

void main() {
  group('ComprehensiveDashboard - Tema Claro (TFDS Navy & Responsividade)', () {
    testWidgets(
      '320x640 a 200%: adapta cartões em coluna única, sem overflow, com refresh e rolagem completa',
      (tester) async {
        const viewportSize = Size(320, 640);
        final fixture = _FictionalDashboardFixture.sample();
        final errors = await _pumpDashboard(
          tester,
          theme: TaskFlowTheme.light(),
          viewportSize: viewportSize,
          textScale: 2.0,
          child: _FictionalAuthorizedRoleGate(
            fictionalRole: 'ROOT_FICTICIO',
            child: fixture.buildWidget(),
          ),
        );

        _expectNoFlutterErrors(errors);

        // Identidade visual exclusiva do tema Claro (TFDS + Navy)
        expect(find.byKey(const Key('dashboard_light_header')), findsOneWidget);
        expect(find.byType(TFPageHeader), findsNothing);

        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, TFPrimitiveColors.slate50);

        final titleText = tester.widget<Text>(find.text('Dashboard Geral'));
        expect(titleText.style?.color, TFPrimitiveColors.navy800);

        // Controle de refresh alcançável e funcional no topo
        final refreshFinder = find.byTooltip('Atualizar Dados');
        expect(refreshFinder, findsOneWidget);
        final refreshRect = tester.getRect(refreshFinder);
        expect(refreshRect.left, greaterThanOrEqualTo(0));
        expect(refreshRect.right, lessThanOrEqualTo(viewportSize.width + 0.5));
        expect(refreshRect.top, greaterThanOrEqualTo(0));
        expect(refreshRect.bottom, lessThanOrEqualTo(viewportSize.height + 0.5));

        expect(fixture.loadCount, 1);
        await tester.tap(refreshFinder);
        await tester.pumpAndSettle();
        expect(fixture.loadCount, 2);

        // Cartões de indicadores adaptados para 320 px a 200% (1 coluna)
        final totalCardRect =
            tester.getRect(find.byKey(const Key('dashboard_kpi_total_geral')));
        final tarefasCardRect =
            tester.getRect(find.byKey(const Key('dashboard_kpi_tarefas')));
        expect(totalCardRect.left, greaterThanOrEqualTo(0));
        expect(totalCardRect.right, lessThanOrEqualTo(viewportSize.width + 0.5));
        expect(totalCardRect.width, greaterThanOrEqualTo(260));
        expect(totalCardRect.height, greaterThanOrEqualTo(80));
        expect(tarefasCardRect.top, greaterThanOrEqualTo(totalCardRect.bottom));

        // Validação dos totais calculados em memória
        expect(
          find.descendant(
            of: find.byKey(const Key('dashboard_kpi_total_geral')),
            matching: find.text('15'),
          ),
          findsOneWidget,
        );

        // Rolagem até todas as seções e mini-cartões SAP sem overflow
        for (final label in [
          'Tarefas Operacionais',
          'Notas SAP',
          'Ordens SAP',
          'Autorizações de Trabalho (ATs)',
          'Solicitações de Intervenção (SIs)',
        ]) {
          await _expectReachableByScroll(tester, find.text(label), viewportSize);
        }

        _expectNoFlutterErrors(errors);
      },
    );

    testWidgets(
      '390x844 a 160%: organiza cartões em 2 colunas, sem overflow e com rolagem completa',
      (tester) async {
        const viewportSize = Size(390, 844);
        final fixture = _FictionalDashboardFixture.sample();
        final errors = await _pumpDashboard(
          tester,
          theme: TaskFlowTheme.light(),
          viewportSize: viewportSize,
          textScale: 1.6,
          child: fixture.buildWidget(),
        );

        _expectNoFlutterErrors(errors);

        final totalRect =
            tester.getRect(find.byKey(const Key('dashboard_kpi_total_geral')));
        final tarefasRect =
            tester.getRect(find.byKey(const Key('dashboard_kpi_tarefas')));
        final notasRect =
            tester.getRect(find.byKey(const Key('dashboard_kpi_notas_sap')));

        // 2 colunas: Total Geral e Tarefas lado a lado; Notas SAP na linha abaixo
        expect((totalRect.top - tarefasRect.top).abs(), lessThanOrEqualTo(1.0));
        expect(totalRect.right, lessThanOrEqualTo(tarefasRect.left));
        expect(tarefasRect.right, lessThanOrEqualTo(viewportSize.width + 0.5));
        expect(notasRect.top, greaterThanOrEqualTo(totalRect.bottom));

        final refreshRect = tester.getRect(find.byTooltip('Atualizar Dados'));
        expect(refreshRect.right, lessThanOrEqualTo(viewportSize.width + 0.5));

        await _expectReachableByScroll(
          tester,
          find.text('Solicitações de Intervenção (SIs)'),
          viewportSize,
        );

        _expectNoFlutterErrors(errors);
      },
    );

    testWidgets(
      '768x900 a 160%: adapta grade para tablet, sem overflow e rótulos legíveis',
      (tester) async {
        const viewportSize = Size(768, 900);
        final fixture = _FictionalDashboardFixture.sample();
        final errors = await _pumpDashboard(
          tester,
          theme: TaskFlowTheme.light(),
          viewportSize: viewportSize,
          textScale: 1.6,
          child: fixture.buildWidget(),
        );

        _expectNoFlutterErrors(errors);

        final totalRect =
            tester.getRect(find.byKey(const Key('dashboard_kpi_total_geral')));
        final tarefasRect =
            tester.getRect(find.byKey(const Key('dashboard_kpi_tarefas')));
        final notasRect =
            tester.getRect(find.byKey(const Key('dashboard_kpi_notas_sap')));
        final ordensRect =
            tester.getRect(find.byKey(const Key('dashboard_kpi_ordens')));

        final contentWidth = viewportSize.width - 32;
        if (contentWidth >= TFBreakpoints.sm) {
          // 3 colunas na primeira linha
          expect((totalRect.top - tarefasRect.top).abs(), lessThanOrEqualTo(1.0));
          expect((tarefasRect.top - notasRect.top).abs(), lessThanOrEqualTo(1.0));
          expect(notasRect.right, lessThanOrEqualTo(viewportSize.width + 0.5));
          expect(ordensRect.top, greaterThanOrEqualTo(totalRect.bottom));
        } else {
          // 2 colunas caso TFBreakpoints.sm seja maior que a largura útil
          expect((totalRect.top - tarefasRect.top).abs(), lessThanOrEqualTo(1.0));
          expect(tarefasRect.right, lessThanOrEqualTo(viewportSize.width + 0.5));
          expect(notasRect.top, greaterThanOrEqualTo(totalRect.bottom));
        }

        await _expectReachableByScroll(
          tester,
          find.text('Solicitações de Intervenção (SIs)'),
          viewportSize,
        );

        final ordensMiniRect =
            tester.getRect(find.byKey(const Key('dashboard_mini_card_ordens')));
        final sisMiniRect =
            tester.getRect(find.byKey(const Key('dashboard_mini_card_sis')));
        expect(sisMiniRect.right, lessThanOrEqualTo(viewportSize.width + 0.5));
        if (contentWidth >= TFBreakpoints.sm) {
          expect(
            (ordensMiniRect.top - sisMiniRect.top).abs(),
            lessThanOrEqualTo(1.0),
          );
        }

        _expectNoFlutterErrors(errors);
      },
    );

    testWidgets(
      '1440x900 a 100%: exibe os 5 cartões em linha única, todas as categorias e refresh',
      (tester) async {
        const viewportSize = Size(1440, 900);
        final fixture = _FictionalDashboardFixture.sample();
        final errors = await _pumpDashboard(
          tester,
          theme: TaskFlowTheme.light(),
          viewportSize: viewportSize,
          textScale: 1.0,
          child: fixture.buildWidget(),
        );

        _expectNoFlutterErrors(errors);

        final kpiKeys = [
          const Key('dashboard_kpi_total_geral'),
          const Key('dashboard_kpi_tarefas'),
          const Key('dashboard_kpi_notas_sap'),
          const Key('dashboard_kpi_ordens'),
          const Key('dashboard_kpi_ats_sis'),
        ];
        final firstRect = tester.getRect(find.byKey(kpiKeys.first));
        for (final key in kpiKeys) {
          final rect = tester.getRect(find.byKey(key));
          expect((rect.top - firstRect.top).abs(), lessThanOrEqualTo(1.0));
          expect(
            (rect.height - firstRect.height).abs(),
            lessThanOrEqualTo(1.0),
          );
          expect(rect.right, lessThanOrEqualTo(viewportSize.width + 0.5));
        }

        // Atualiza dados fictícios em memória e valida recálculo via botão de refresh
        fixture.notas.add(
          const DashboardNotaItem(
            statusSistema: 'MSPN',
            textPrioridade: 'Alta',
            tipo: 'M2',
            diasRestantes: 10,
          ),
        );
        fixture.ordens.add(
          const DashboardOrdemItem(statusSistema: 'LIB', tipo: 'PM03'),
        );

        await tester.tap(find.byTooltip('Atualizar Dados'));
        await tester.pumpAndSettle();

        expect(fixture.loadCount, 2);
        expect(
          find.descendant(
            of: find.byKey(const Key('dashboard_kpi_total_geral')),
            matching: find.text('17'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('dashboard_kpi_notas_sap')),
            matching: find.text('5'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('dashboard_kpi_ordens')),
            matching: find.text('4'),
          ),
          findsOneWidget,
        );

        _expectNoFlutterErrors(errors);
      },
    );

    testWidgets(
      'Preserva isolamento de papel fictício sem concessão indevida de acesso',
      (tester) async {
        final fixture = _FictionalDashboardFixture.sample();
        final errors = await _pumpDashboard(
          tester,
          theme: TaskFlowTheme.light(),
          viewportSize: const Size(390, 844),
          textScale: 1.0,
          child: _FictionalAuthorizedRoleGate(
            fictionalRole: 'OPERADOR_FICTICIO',
            child: fixture.buildWidget(),
          ),
        );

        _expectNoFlutterErrors(errors);
        expect(find.byType(ComprehensiveDashboard), findsNothing);
        expect(find.text('Acesso restrito ao papel autorizado'), findsOneWidget);
      },
    );
  });

  group('ComprehensiveDashboard - Paridade Escuro e AXIA', () {
    testWidgets(
      'Tema Escuro (1440x900/100%): preserva TFPageHeader, superfície dark e cálculos',
      (tester) async {
        final fixture = _FictionalDashboardFixture.sample();
        final errors = await _pumpDashboard(
          tester,
          theme: TaskFlowTheme.dark(),
          viewportSize: const Size(1440, 900),
          textScale: 1.0,
          child: fixture.buildWidget(),
        );

        _expectNoFlutterErrors(errors);
        expect(find.byType(TFPageHeader), findsOneWidget);
        expect(find.byKey(const Key('dashboard_light_header')), findsNothing);

        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, TFPrimitiveColors.slate950);

        expect(
          find.descendant(
            of: find.byKey(const Key('dashboard_kpi_total_geral')),
            matching: find.text('15'),
          ),
          findsOneWidget,
        );

        await tester.tap(find.byTooltip('Atualizar Dados'));
        await tester.pumpAndSettle();
        expect(fixture.loadCount, 2);
      },
    );

    testWidgets(
      'Tema Escuro (320x640/200%): sem overflow e com refresh funcional',
      (tester) async {
        final fixture = _FictionalDashboardFixture.sample();
        final errors = await _pumpDashboard(
          tester,
          theme: TaskFlowTheme.dark(),
          viewportSize: const Size(320, 640),
          textScale: 2.0,
          child: fixture.buildWidget(),
        );

        _expectNoFlutterErrors(errors);
        expect(find.byType(TFPageHeader), findsOneWidget);
        expect(find.byKey(const Key('dashboard_light_header')), findsNothing);

        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, TFPrimitiveColors.slate950);

        await tester.tap(find.byTooltip('Atualizar Dados'));
        await tester.pumpAndSettle();
        expect(fixture.loadCount, 2);
      },
    );

    testWidgets(
      'Tema AXIA (1440x900/100%): preserva TFPageHeader, superfície off-white e cálculos',
      (tester) async {
        final fixture = _FictionalDashboardFixture.sample();
        final errors = await _pumpDashboard(
          tester,
          theme: TaskFlowTheme.axia(),
          viewportSize: const Size(1440, 900),
          textScale: 1.0,
          child: fixture.buildWidget(),
        );

        _expectNoFlutterErrors(errors);
        expect(find.byType(TFPageHeader), findsOneWidget);
        expect(find.byKey(const Key('dashboard_light_header')), findsNothing);

        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, TFPrimitiveColors.axiaOffWhite);

        expect(
          find.descendant(
            of: find.byKey(const Key('dashboard_kpi_total_geral')),
            matching: find.text('15'),
          ),
          findsOneWidget,
        );

        await tester.tap(find.byTooltip('Atualizar Dados'));
        await tester.pumpAndSettle();
        expect(fixture.loadCount, 2);
      },
    );

    testWidgets(
      'Tema AXIA (320x640/200%): sem overflow e com refresh funcional',
      (tester) async {
        final fixture = _FictionalDashboardFixture.sample();
        final errors = await _pumpDashboard(
          tester,
          theme: TaskFlowTheme.axia(),
          viewportSize: const Size(320, 640),
          textScale: 2.0,
          child: fixture.buildWidget(),
        );

        _expectNoFlutterErrors(errors);
        expect(find.byType(TFPageHeader), findsOneWidget);
        expect(find.byKey(const Key('dashboard_light_header')), findsNothing);

        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, TFPrimitiveColors.axiaOffWhite);

        await tester.tap(find.byTooltip('Atualizar Dados'));
        await tester.pumpAndSettle();
        expect(fixture.loadCount, 2);
      },
    );
  });
}
