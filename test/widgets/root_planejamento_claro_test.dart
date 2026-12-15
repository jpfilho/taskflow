import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/widgets/planning_view.dart';

/// Harness isolado com papel fictício para exercitar o widget real sem login,
/// credenciais, sessão ou privilégios de produção.
class _FictitiousPlanningRoleHarness extends StatelessWidget {
  final String fictitiousRole;
  final ThemeData theme;
  final double textScale;
  final Widget child;

  const _FictitiousPlanningRoleHarness({
    required this.fictitiousRole,
    required this.theme,
    required this.textScale,
    required this.child,
  });

  bool get _isAuthorizedRole => fictitiousRole == 'root_ficticio';

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      builder: (context, widget) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: widget!,
        );
      },
      home: Scaffold(
        body: _isAuthorizedRole
            ? child
            : const Center(child: Text('Acesso restrito ao papel autorizado')),
      ),
    );
  }
}

void main() {
  final fixedNow = DateTime(2026, 6, 10, 9, 0);

  List<Task> buildFictitiousTasks() {
    return [
      // Atrasadas (fora de ordem propositalmente para validar ordenação por dataFim)
      Task(
        id: 'overdue_2',
        status: 'ANDA',
        regional: 'Regional Norte',
        divisao: 'Divisão Linhas',
        tipo: 'MAN',
        tarefa:
            'Inspeção termográfica emergencial na subestação elevadora de alta tensão',
        executor: 'Carlos Eduardo Mendonça da Silva',
        coordenador: 'Coordenação Fictícia A',
        dataInicio: DateTime(2026, 6, 4, 8, 0),
        dataFim: DateTime(2026, 6, 8, 17, 0),
      ),
      Task(
        id: 'overdue_1',
        status: 'PROG',
        regional: 'Regional Sul',
        divisao: 'Divisão Subestações',
        tipo: 'MAN',
        tarefa: 'Substituição de seccionadora crítica no barramento principal',
        executor: 'Ana Paula Ferreira',
        coordenador: 'Coordenação Fictícia A',
        dataInicio: DateTime(2026, 6, 1, 8, 0),
        dataFim: DateTime(2026, 6, 5, 17, 0),
      ),
      // Concluída no passado: NÃO deve entrar em Atrasadas
      Task(
        id: 'done_past',
        status: 'CONC',
        regional: 'Regional Sul',
        divisao: 'Divisão Subestações',
        tipo: 'MAN',
        tarefa: 'Atividade concluída que não deve aparecer em atrasadas',
        executor: 'Equipe Concluída',
        coordenador: 'Coordenação Fictícia A',
        dataInicio: DateTime(2026, 5, 25, 8, 0),
        dataFim: DateTime(2026, 5, 28, 17, 0),
      ),
      // Próximas (6 tarefas fora de ordem para validar ordenação por dataInicio e take(5))
      // Semana (entre 10/06 09:00 e 17/06 09:00): upcoming_1, upcoming_2 (2 tarefas)
      // Mês (entre 10/06 09:00 e 01/07 00:00): upcoming_1..upcoming_4 (4 tarefas)
      // Próximos 30 dias (entre 10/06 09:00 e 10/07 09:00): upcoming_1..upcoming_6 (6 tarefas, exibe 5)
      Task(
        id: 'upcoming_4',
        status: 'PROG',
        regional: 'Regional Leste',
        divisao: 'Divisão Proteção',
        tipo: 'INSP',
        tarefa: 'Aferição de relés digitais no painel de controle central',
        executor: 'Marcos Vinícius Oliveira',
        coordenador: 'Coordenação Fictícia B',
        dataInicio: DateTime(2026, 6, 24, 8, 0),
        dataFim: DateTime(2026, 6, 25, 17, 0),
      ),
      Task(
        id: 'upcoming_1',
        status: 'PROG',
        regional: 'Regional Norte',
        divisao: 'Divisão Linhas',
        tipo: 'INSP',
        tarefa: 'Manutenção preventiva no transformador auxiliar T2',
        executor: 'Juliana Ribeiro Santos',
        coordenador: 'Coordenação Fictícia B',
        dataInicio: DateTime(2026, 6, 12, 8, 0),
        dataFim: DateTime(2026, 6, 13, 17, 0),
      ),
      Task(
        id: 'upcoming_6',
        status: 'PROG',
        regional: 'Regional Oeste',
        divisao: 'Divisão Telecom',
        tipo: 'INSP',
        tarefa: 'Sexta próxima atividade além do limite de cinco cartões',
        executor: 'Equipe Sexta',
        coordenador: 'Coordenação Fictícia B',
        dataInicio: DateTime(2026, 7, 8, 8, 0),
        dataFim: DateTime(2026, 7, 9, 17, 0),
      ),
      Task(
        id: 'upcoming_2',
        status: 'ANDA',
        regional: 'Regional Sul',
        divisao: 'Divisão Automação',
        tipo: 'MAN',
        tarefa: 'Revisão de banco de baterias e retificadores de emergência',
        executor: 'Roberto Almeida Costa',
        coordenador: 'Coordenação Fictícia B',
        dataInicio: DateTime(2026, 6, 15, 8, 0),
        dataFim: DateTime(2026, 6, 16, 17, 0),
      ),
      Task(
        id: 'upcoming_5',
        status: 'PROG',
        regional: 'Regional Leste',
        divisao: 'Divisão Linhas',
        tipo: 'MAN',
        tarefa: 'Limpeza de faixa de servidão trecho KM 42 ao KM 58',
        executor: 'Patrícia Lima Nogueira',
        coordenador: 'Coordenação Fictícia B',
        dataInicio: DateTime(2026, 7, 4, 8, 0),
        dataFim: DateTime(2026, 7, 5, 17, 0),
      ),
      Task(
        id: 'upcoming_3',
        status: 'PROG',
        regional: 'Regional Norte',
        divisao: 'Divisão Subestações',
        tipo: 'INSP',
        tarefa: 'Ensaio dielétrico do óleo isolante do reator de linha',
        executor: 'Fernando Henrique Duarte',
        coordenador: 'Coordenação Fictícia B',
        dataInicio: DateTime(2026, 6, 20, 8, 0),
        dataFim: DateTime(2026, 6, 21, 17, 0),
      ),
      // Concluída futura: NÃO deve entrar em Próximas (mas entra na contagem de mês/semana? Mantém regra original)
      Task(
        id: 'done_future',
        status: 'CONC',
        regional: 'Regional Oeste',
        divisao: 'Divisão Telecom',
        tipo: 'MAN',
        tarefa: 'Tarefa futura já concluída fora da lista de próximas',
        executor: 'Equipe Concluída Futura',
        coordenador: 'Coordenação Fictícia B',
        dataInicio: DateTime(2026, 7, 6, 8, 0),
        dataFim: DateTime(2026, 7, 7, 17, 0),
      ),
      // Fora da janela de 30 dias: NÃO deve entrar em Próximas nem no mês
      Task(
        id: 'far_future',
        status: 'PROG',
        regional: 'Regional Oeste',
        divisao: 'Divisão Telecom',
        tipo: 'MAN',
        tarefa: 'Atividade distante fora dos próximos trinta dias',
        executor: 'Equipe Distante',
        coordenador: 'Coordenação Fictícia B',
        dataInicio: DateTime(2026, 8, 15, 8, 0),
        dataFim: DateTime(2026, 8, 16, 17, 0),
      ),
    ];
  }

  Future<void> pumpViewport(
    WidgetTester tester, {
    required Size size,
    required double textScale,
    required ThemeData theme,
    required Widget planningView,
    String role = 'root_ficticio',
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _FictitiousPlanningRoleHarness(
        fictitiousRole: role,
        theme: theme,
        textScale: textScale,
        child: planningView,
      ),
    );
    await tester.pumpAndSettle();
  }

  void expectWithinHorizontalBounds(
    WidgetTester tester,
    Finder finder,
    double viewportWidth,
  ) {
    final rect = tester.getRect(finder);
    expect(rect.left, greaterThanOrEqualTo(-0.5));
    expect(rect.right, lessThanOrEqualTo(viewportWidth + 0.5));
  }

  group('PlanningView - Controle de acesso isolado com papel fictício', () {
    testWidgets('não renderiza tela para papel fictício não autorizado', (
      tester,
    ) async {
      await pumpViewport(
        tester,
        size: const Size(1440, 900),
        textScale: 1.0,
        theme: TaskFlowTheme.light(),
        role: 'convidado_ficticio',
        planningView: PlanningView(
          filteredTasks: buildFictitiousTasks(),
          nowProvider: () => fixedNow,
        ),
      );

      expect(find.byType(PlanningView), findsNothing);
      expect(find.text('Acesso restrito ao papel autorizado'), findsOneWidget);
    });
  });

  group('PlanningView - Evolução exclusiva no Tema Claro (TFDS + Navy)', () {
    final viewports = <({String name, Size size, double scale, bool expectStacked})>[
      (
        name: '320x640 a 200%',
        size: const Size(320, 640),
        scale: 2.0,
        expectStacked: true,
      ),
      (
        name: '390x844 a 160%',
        size: const Size(390, 844),
        scale: 1.6,
        expectStacked: true,
      ),
      (
        name: '768x900 a 160%',
        size: const Size(768, 900),
        scale: 1.6,
        expectStacked: false,
      ),
      (
        name: '1440x900 a 100%',
        size: const Size(1440, 900),
        scale: 1.0,
        expectStacked: false,
      ),
    ];

    for (final vp in viewports) {
      testWidgets(
        'renderiza sem overflow, com resumo reorganizado e rolagem em ${vp.name}',
        (tester) async {
          await pumpViewport(
            tester,
            size: vp.size,
            textScale: vp.scale,
            theme: TaskFlowTheme.light(),
            planningView: PlanningView(
              filteredTasks: buildFictitiousTasks(),
              nowProvider: () => fixedNow,
            ),
          );

          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey('planning_light_surface')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('planning_light_header')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('planning_light_summary')),
            findsOneWidget,
          );

          // Rótulos essenciais presentes
          expect(
            find.text('Planejamento e Próximas Atividades'),
            findsOneWidget,
          );
          expect(find.text('Resumo do Planejamento'), findsOneWidget);
          expect(find.text('Esta Semana'), findsOneWidget);
          expect(find.text('Este Mês'), findsOneWidget);
          expect(find.text('Atrasadas'), findsOneWidget);
          expect(find.text('Próximas Atividades'), findsOneWidget);

          // Limites horizontais respeitados no cabeçalho e resumo
          expectWithinHorizontalBounds(
            tester,
            find.byKey(const ValueKey('planning_light_header')),
            vp.size.width,
          );
          expectWithinHorizontalBounds(
            tester,
            find.byKey(const ValueKey('planning_light_summary')),
            vp.size.width,
          );

          // Resumo posicionado antes das listas (reorganização do resumo)
          final summaryRect = tester.getRect(
            find.byKey(const ValueKey('planning_light_summary')),
          );
          final overdueSectionRect = tester.getRect(
            find.byKey(const ValueKey('planning_light_section_overdue')),
          );
          expect(summaryRect.top, lessThan(overdueSectionRect.top));

          // Disposição responsiva dos KPIs do resumo
          final weekRect = tester.getRect(
            find.byKey(const ValueKey('planning_light_summary_week')),
          );
          final monthRect = tester.getRect(
            find.byKey(const ValueKey('planning_light_summary_month')),
          );
          expectWithinHorizontalBounds(
            tester,
            find.byKey(const ValueKey('planning_light_summary_week')),
            vp.size.width,
          );
          expectWithinHorizontalBounds(
            tester,
            find.byKey(const ValueKey('planning_light_summary_month')),
            vp.size.width,
          );
          if (vp.expectStacked) {
            expect(monthRect.top, greaterThanOrEqualTo(weekRect.bottom - 1));
          } else {
            expect((weekRect.top - monthRect.top).abs(), lessThan(2.0));
            expect(monthRect.left, greaterThan(weekRect.right));
          }

          // Verifica tokens TFDS + identidade navy aplicados no Claro
          final surfaceWidget = tester.widget<DecoratedBox>(
            find.byKey(const ValueKey('planning_light_surface')),
          );
          final surfaceDecoration = surfaceWidget.decoration as BoxDecoration;
          expect(surfaceDecoration.color, TFSemanticColors.light().background);

          final headerTitle = tester.widget<Text>(
            find.text('Planejamento e Próximas Atividades'),
          );
          expect(headerTitle.style?.color, TFPrimitiveColors.navy800);

          // Verifica rolagem real alcançando a última próxima atividade exibida
          final lastVisibleUpcomingCard = find.byKey(
            const ValueKey('planning_light_task_card_upcoming_5'),
          );
          await tester.ensureVisible(lastVisibleUpcomingCard);
          await tester.pumpAndSettle();

          expect(lastVisibleUpcomingCard, findsOneWidget);
          expectWithinHorizontalBounds(
            tester,
            lastVisibleUpcomingCard,
            vp.size.width,
          );
          final visibleCardRect = tester.getRect(lastVisibleUpcomingCard);
          expect(visibleCardRect.top, greaterThanOrEqualTo(-0.5));
          expect(visibleCardRect.bottom, lessThanOrEqualTo(vp.size.height + 0.5));
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'preserva classificações de atrasadas e próximas, datas, contagens e ordem',
      (tester) async {
        await pumpViewport(
          tester,
          size: const Size(1440, 900),
          textScale: 1.0,
          theme: TaskFlowTheme.light(),
          planningView: PlanningView(
            filteredTasks: buildFictitiousTasks(),
            nowProvider: () => fixedNow,
          ),
        );

        // Contagens do resumo: Esta Semana = 2, Este Mês = 4
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('planning_light_summary_week')),
            matching: find.text('2'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('planning_light_summary_month')),
            matching: find.text('4'),
          ),
          findsOneWidget,
        );

        // Concluídas e distantes excluídas das listas
        expect(
          find.byKey(const ValueKey('planning_light_task_card_done_past')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('planning_light_task_card_done_future')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('planning_light_task_card_far_future')),
          findsNothing,
        );
        // Limite de 5 cartões por lista preservado (upcoming_6 é a 6ª)
        expect(
          find.byKey(const ValueKey('planning_light_task_card_upcoming_6')),
          findsNothing,
        );

        // Ordenação de Atrasadas por dataFim ascendente: overdue_1 (05/06) antes de overdue_2 (08/06)
        final overdue1Top = tester
            .getTopLeft(
              find.byKey(const ValueKey('planning_light_task_card_overdue_1')),
            )
            .dy;
        final overdue2Top = tester
            .getTopLeft(
              find.byKey(const ValueKey('planning_light_task_card_overdue_2')),
            )
            .dy;
        expect(overdue1Top, lessThan(overdue2Top));

        // Ordenação de Próximas por dataInicio ascendente: upcoming_1 < upcoming_2 < upcoming_3 < upcoming_4 < upcoming_5
        final upcomingIds = [
          'upcoming_1',
          'upcoming_2',
          'upcoming_3',
          'upcoming_4',
          'upcoming_5',
        ];
        double previousTop = -1;
        for (final id in upcomingIds) {
          final top = tester
              .getTopLeft(
                find.byKey(ValueKey('planning_light_task_card_$id')),
              )
              .dy;
          expect(top, greaterThan(previousTop));
          previousTop = top;
        }

        // Datas preservadas no formato d/M/yyyy
        expect(find.text('1/6/2026'), findsOneWidget);
        expect(find.text('4/6/2026'), findsOneWidget);
        expect(find.text('12/6/2026'), findsOneWidget);
        expect(find.text('15/6/2026'), findsOneWidget);
      },
    );

    testWidgets(
      'exercita carregamento assíncrono em memória e estado vazio em 320x640/200%',
      (tester) async {
        await pumpViewport(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          theme: TaskFlowTheme.light(),
          planningView: PlanningView(
            tasksLoader: () async => const <Task>[],
            nowProvider: () => fixedNow,
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Nenhuma atividade encontrada'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('planning_light_section_overdue')),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('planning_light_summary_week')),
            matching: find.text('0'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('planning_light_summary_month')),
            matching: find.text('0'),
          ),
          findsOneWidget,
        );
      },
    );
  });

  group('PlanningView - Paridade preservada nos temas Escuro e AXIA', () {
    testWidgets('preserva visual e estrutura originais no tema Escuro', (
      tester,
    ) async {
      await pumpViewport(
        tester,
        size: const Size(1440, 900),
        textScale: 1.0,
        theme: TaskFlowTheme.dark(),
        planningView: PlanningView(
          filteredTasks: buildFictitiousTasks(),
          nowProvider: () => fixedNow,
        ),
      );

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('planning_light_surface')),
        findsNothing,
      );
      expect(find.text('⚠️ Atrasadas'), findsOneWidget);
      expect(find.text('📅 Próximas Atividades'), findsOneWidget);
      expect(find.text('Resumo do Planejamento'), findsOneWidget);

      // Ordem legada preservada: Próximas antes do Resumo
      final upcomingTop = tester.getTopLeft(find.text('📅 Próximas Atividades')).dy;
      final summaryTop = tester.getTopLeft(find.text('Resumo do Planejamento')).dy;
      expect(summaryTop, greaterThan(upcomingTop));
    });

    testWidgets(
      'preserva visual e estrutura originais no tema AXIA (mesmo com Brightness.light)',
      (tester) async {
        await pumpViewport(
          tester,
          size: const Size(1440, 900),
          textScale: 1.0,
          theme: TaskFlowTheme.axia(),
          planningView: PlanningView(
            filteredTasks: buildFictitiousTasks(),
            nowProvider: () => fixedNow,
          ),
        );

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey('planning_light_surface')),
          findsNothing,
        );
        expect(find.text('⚠️ Atrasadas'), findsOneWidget);
        expect(find.text('📅 Próximas Atividades'), findsOneWidget);
        expect(find.text('Resumo do Planejamento'), findsOneWidget);

        // Ordem legada preservada: Próximas antes do Resumo
        final upcomingTop =
            tester.getTopLeft(find.text('📅 Próximas Atividades')).dy;
        final summaryTop =
            tester.getTopLeft(find.text('Resumo do Planejamento')).dy;
        expect(summaryTop, greaterThan(upcomingTop));
      },
    );
  });
}
