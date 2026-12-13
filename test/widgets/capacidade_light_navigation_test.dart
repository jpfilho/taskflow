import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/backlog_macro_models.dart';
import 'package:task2026/models/capacidade_operacional_models.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/planejamento_macro/capacidade_balanceamento_panel.dart';

CalendarioMesInfo _criarCalendarioFicticio() {
  return const CalendarioMesInfo(
    ano: 2026,
    mes: 8,
    diasNoMes: 31,
    diasFimDeSemana: 10,
    feriadosEmDiasUteis: 1,
    diasUteis: 20,
    feriadosNomes: ['Feriado Fictício'],
  );
}

MemoriaCalculoBalanceamento _criarMemoriaFicticia() {
  return const MemoriaCalculoBalanceamento(
    passo1Calendario: 'Mês 08/2026: 20 dias úteis fictícios.',
    passo2CapacidadeBruta: '2 executores × 20 dias × 8.0h = 320.0h brutas.',
    passo3Indisponibilidades: '16.0h de ausências fictícias deduzidas.',
    passo4CapacidadeAjustada: '258.4h ajustadas com 85% de eficiência.',
    passo5HorasComprometidas: '80.0h comprometidas em tarefas fictícias.',
    passo6DemandaEstimada: '16.0h líquidas pendentes na carteira fictícia.',
    passo7SaldoEConfiabilidade: 'Saldo fictício +162.4h para validação de interface.',
  );
}

BalanceamentoCapacidadeMes _criarBalanceamentoFicticio({
  StatusBalanceamentoMensal status = StatusBalanceamentoMensal.equilibrado,
  NivelConfiabilidadeCapacidade confiabilidade = NivelConfiabilidadeCapacidade.baixa,
  bool isSaldoConfiavel = false,
  List<ItemEstimativaNota> itensDemanda = const [],
}) {
  final totalNotas = itensDemanda.isNotEmpty ? itensDemanda.length : 3;
  final comEstimativa = itensDemanda.isNotEmpty
      ? itensDemanda.where((i) => i.origem == OrigemEstimativaNota.confirmadaMaiorZero).length
      : 1;
  final semEstimativa = totalNotas - comEstimativa;

  return BalanceamentoCapacidadeMes(
    ano: 2026,
    mes: 8,
    calendario: _criarCalendarioFicticio(),
    totalExecutores: 2,
    totalExecutoresEmEquipes: 2,
    totalExecutoresSemEquipe: 0,
    horasBrutas: 320.0,
    horasIndisponiveis: 16.0,
    horasAjustadas: 258.4,
    horasComprometidasProgramadas: 80.0,
    capacidadeDisponivel: 178.4,
    demanda: DemandaCarteiraMes(
      ano: 2026,
      mes: 8,
      totalNotasPrevistas: totalNotas,
      notasComEstimativa: comEstimativa,
      notasSemEstimativa: semEstimativa,
      horasEstimadasConfirmadas: 16.0,
      horasEstimadasNaoProgramadas: 16.0,
      percentualCoberturaEstimativa: isSaldoConfiavel ? 100.0 : 33.3,
      itens: itensDemanda,
    ),
    saldoHorasCalculado: 162.4,
    taxaComprometimentoTotal: 37.2,
    status: status,
    nivelConfiabilidade: confiabilidade,
    isSaldoConfiavel: isSaldoConfiavel,
    motivoConfiabilidade: isSaldoConfiavel
        ? 'Cobertura fictícia completa.'
        : 'Cobertura fictícia abaixo do mínimo configurado.',
    memoriaCalculo: _criarMemoriaFicticia(),
  );
}

List<BacklogNotaItem> _criarNotasFicticias({int quantidade = 3}) {
  return List.generate(
    quantidade,
    (index) => BacklogNotaItem(
      id: 'nota-fic-${index + 1}',
      nota: '90000${index + 1}',
      descricao: 'Atividade fictícia de manutenção #${index + 1}',
      estimativaHoras: index == 0 ? 16.0 : null,
      prioridade: index == 0 ? 'Alta' : 'Média',
    ),
  );
}

List<CapacidadeExecutorMes> _criarExecutoresFicticios({int quantidade = 2}) {
  return List.generate(
    quantidade,
    (index) => CapacidadeExecutorMes(
      executorId: 'exec-fic-${index + 1}',
      executorNome: 'Técnico Fictício ${index + 1}',
      equipeId: 'eq-fic-1',
      equipeNome: 'Equipe Alpha',
      funcao: 'Técnico de Manutenção',
      ano: 2026,
      mes: 8,
      diasUteis: 20,
      jornadaDiaria: 8.0,
      horasBrutas: 160.0,
      horasIndisponiveis: 8.0,
      fatorEficiencia: 0.85,
      horasAjustadas: 129.2,
      horasComprometidas: 40.0,
      saldoHoras: 89.2,
    ),
  );
}

List<ItemEstimativaNota> _criarItensDemandaFicticios() {
  return const [
    ItemEstimativaNota(
      notaSapId: 'nota-fic-1',
      numeroNota: '900001',
      descricao: 'Atividade fictícia de manutenção #1',
      horasEstimadas: 16.0,
      origem: OrigemEstimativaNota.confirmadaMaiorZero,
      jaPossuiTarefaProgramada: false,
    ),
    ItemEstimativaNota(
      notaSapId: 'nota-fic-2',
      numeroNota: '900002',
      descricao: 'Atividade fictícia de manutenção #2',
      horasEstimadas: 0.0,
      origem: OrigemEstimativaNota.ausente,
      jaPossuiTarefaProgramada: false,
    ),
  ];
}

Widget _envolverApp({
  required ThemeData theme,
  required Widget child,
  double textScale = 1.0,
}) {
  return MaterialApp(
    theme: theme,
    home: Builder(
      builder: (context) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(
            body: SingleChildScrollView(
              child: child,
            ),
          ),
        );
      },
    ),
  );
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
  });

  tearDown(() async {
    await ThemeService.saveTheme(AppTheme.light);
  });

  group('UI-SAP-003 — CapacidadeBalanceamentoPanel (Tema Claro)', () {
    testWidgets(
      '1. Claro estreito (390px, texto 1.6x): cabeçalho e 4 abas em Wrap, textos completos, alternância e Memória acionável',
      (tester) async {
        tester.view.physicalSize = const Size(390, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          _envolverApp(
            theme: TaskFlowTheme.light(),
            textScale: 1.6,
            child: CapacidadeBalanceamentoPanel(
              balanceamento: _criarBalanceamentoFicticio(),
              notasDoMes: const [],
              capacidadesExecutores: const [],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        // Cabeçalho em Wrap exclusivo do tema Claro estreito com textos completos
        expect(find.byKey(CapacidadeBalanceamentoPanel.cabecalhoNarrowLightKey), findsOneWidget);
        expect(find.byKey(CapacidadeBalanceamentoPanel.cabecalhoDesktopKey), findsNothing);
        expect(find.text('Capacidade aparentemente equilibrada'), findsOneWidget);
        expect(find.text('Baixa Confiabilidade'), findsOneWidget);
        expect(find.text('Memória de Cálculo'), findsOneWidget);

        expect(tester.getTopRight(find.text('Capacidade aparentemente equilibrada')).dx, lessThanOrEqualTo(390.0));
        expect(tester.getTopRight(find.text('Baixa Confiabilidade')).dx, lessThanOrEqualTo(390.0));
        expect(tester.getTopRight(find.byKey(CapacidadeBalanceamentoPanel.memoriaCalculoButtonKey)).dx, lessThanOrEqualTo(390.0));

        // 4 abas visíveis em múltiplas linhas mantendo ordem original
        expect(find.byKey(CapacidadeBalanceamentoPanel.abasNarrowLightKey), findsOneWidget);
        expect(find.byKey(CapacidadeBalanceamentoPanel.abasDesktopKey), findsNothing);

        final abaResumo = find.text('Demandas do Mês (0)');
        final abaPriorizacao = find.text('Priorização Explicável');
        final abaSimulacao = find.text('Simulação (What-If)');
        final abaExecutores = find.text('Equipe & Horas (0)');

        expect(abaResumo, findsOneWidget);
        expect(abaPriorizacao, findsOneWidget);
        expect(abaSimulacao, findsOneWidget);
        expect(abaExecutores, findsOneWidget);

        final posResumo = tester.getTopLeft(abaResumo);
        final posPriorizacao = tester.getTopLeft(abaPriorizacao);
        final posSimulacao = tester.getTopLeft(abaSimulacao);
        final posExecutores = tester.getTopLeft(abaExecutores);

        expect(posExecutores.dy, greaterThan(posResumo.dy));
        expect(posPriorizacao.dy, greaterThanOrEqualTo(posResumo.dy));
        expect(posSimulacao.dy, greaterThanOrEqualTo(posPriorizacao.dy));
        expect(posExecutores.dy, greaterThanOrEqualTo(posSimulacao.dy));
        expect(tester.getTopRight(abaResumo).dx, lessThanOrEqualTo(390.0));
        expect(tester.getTopRight(abaPriorizacao).dx, lessThanOrEqualTo(390.0));
        expect(tester.getTopRight(abaSimulacao).dx, lessThanOrEqualTo(390.0));
        expect(tester.getTopRight(abaExecutores).dx, lessThanOrEqualTo(390.0));

        // Estado ativo inicial e alternância por clique
        expect(tester.widget<Text>(abaResumo).style?.fontWeight, FontWeight.bold);
        expect(tester.widget<Text>(abaPriorizacao).style?.fontWeight, FontWeight.w500);
        expect(find.text('Nenhuma nota prevista para este mês.'), findsOneWidget);

        await tester.ensureVisible(abaPriorizacao);
        await tester.pumpAndSettle();
        await tester.tap(abaPriorizacao);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(tester.widget<Text>(abaPriorizacao).style?.fontWeight, FontWeight.bold);
        expect(tester.widget<Text>(abaResumo).style?.fontWeight, FontWeight.w500);
        expect(find.text('Nenhuma demanda para priorizar neste mês.'), findsOneWidget);

        await tester.ensureVisible(abaExecutores);
        await tester.pumpAndSettle();
        await tester.tap(abaExecutores);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(tester.widget<Text>(abaExecutores).style?.fontWeight, FontWeight.bold);
        expect(find.text('Nenhum executor vinculado no período.'), findsOneWidget);

        // Ação Memória de Cálculo acionável em 390px + texto 1.6x
        final botaoMemoria = find.byKey(CapacidadeBalanceamentoPanel.memoriaCalculoButtonKey);
        await tester.ensureVisible(botaoMemoria);
        await tester.pumpAndSettle();
        await tester.tap(botaoMemoria);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Memória de Cálculo — 08/2026'), findsOneWidget);
        expect(find.text('Mês 08/2026: 20 dias úteis fictícios.'), findsOneWidget);

        await tester.tap(find.text('Fechar'));
        await tester.pumpAndSettle();
        expect(find.text('Memória de Cálculo — 08/2026'), findsNothing);
      },
    );

    testWidgets(
      '2. Claro estreito (390px, texto 1.6x): exibe MODO SIMULAÇÃO ATIVO no cabeçalho e contagem dinâmica nas abas',
      (tester) async {
        tester.view.physicalSize = const Size(1400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final larguraLocal = ValueNotifier<double>(1400.0);
        final escalaTexto = ValueNotifier<double>(1.0);
        addTearDown(() {
          larguraLocal.dispose();
          escalaTexto.dispose();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: ValueListenableBuilder<double>(
              valueListenable: escalaTexto,
              builder: (context, scale, _) {
                return MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(scale),
                  ),
                  child: Scaffold(
                    body: SingleChildScrollView(
                      child: ValueListenableBuilder<double>(
                        valueListenable: larguraLocal,
                        builder: (context, width, _) {
                          return Align(
                            alignment: Alignment.topLeft,
                            child: SizedBox(
                              width: width,
                              child: CapacidadeBalanceamentoPanel(
                                balanceamento: _criarBalanceamentoFicticio(),
                                notasDoMes: _criarNotasFicticias(quantidade: 3),
                                capacidadesExecutores: _criarExecutoresFicticios(quantidade: 2),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Simulação (What-If)'));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.add_circle_outline));
        await tester.pumpAndSettle();
        expect(find.text('MODO SIMULAÇÃO ATIVO'), findsOneWidget);

        await tester.tap(find.text('Demandas do Mês (3)'));
        await tester.pumpAndSettle();

        larguraLocal.value = 390.0;
        escalaTexto.value = 1.6;
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(CapacidadeBalanceamentoPanel.cabecalhoNarrowLightKey), findsOneWidget);
        expect(find.byKey(CapacidadeBalanceamentoPanel.abasNarrowLightKey), findsOneWidget);
        expect(find.text('MODO SIMULAÇÃO ATIVO'), findsOneWidget);
        expect(find.text('Memória de Cálculo'), findsOneWidget);
        expect(find.text('Demandas do Mês (3)'), findsOneWidget);
        expect(find.text('Equipe & Horas (2)'), findsOneWidget);

        expect(tester.getTopRight(find.text('MODO SIMULAÇÃO ATIVO')).dx, lessThanOrEqualTo(390.0));
        expect(tester.getTopRight(find.text('Demandas do Mês (3)')).dx, lessThanOrEqualTo(390.0));
        expect(tester.getTopRight(find.text('Equipe & Horas (2)')).dx, lessThanOrEqualTo(390.0));
      },
    );

    testWidgets(
      '3. Claro respeita largura local do LayoutBuilder mesmo em viewport desktop (1400px)',
      (tester) async {
        tester.view.physicalSize = const Size(1400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          _envolverApp(
            theme: TaskFlowTheme.light(),
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 390,
                child: CapacidadeBalanceamentoPanel(
                  balanceamento: _criarBalanceamentoFicticio(),
                  notasDoMes: _criarNotasFicticias(quantidade: 2),
                  capacidadesExecutores: _criarExecutoresFicticios(quantidade: 1),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(CapacidadeBalanceamentoPanel.cabecalhoNarrowLightKey), findsOneWidget);
        expect(find.byKey(CapacidadeBalanceamentoPanel.abasNarrowLightKey), findsOneWidget);
        expect(find.byKey(CapacidadeBalanceamentoPanel.cabecalhoDesktopKey), findsNothing);
        expect(find.byKey(CapacidadeBalanceamentoPanel.abasDesktopKey), findsNothing);
        expect(find.text('Demandas do Mês (2)'), findsOneWidget);
        expect(find.text('Equipe & Horas (1)'), findsOneWidget);
      },
    );

    testWidgets(
      '4. Claro desktop (1400px): preserva Row horizontal, Memória de Cálculo e alternância nas 4 abas',
      (tester) async {
        tester.view.physicalSize = const Size(1400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          _envolverApp(
            theme: TaskFlowTheme.light(),
            child: CapacidadeBalanceamentoPanel(
              balanceamento: _criarBalanceamentoFicticio(
                status: StatusBalanceamentoMensal.equilibrado,
                confiabilidade: NivelConfiabilidadeCapacidade.alta,
                isSaldoConfiavel: true,
                itensDemanda: _criarItensDemandaFicticios(),
              ),
              notasDoMes: _criarNotasFicticias(quantidade: 2),
              capacidadesExecutores: _criarExecutoresFicticios(quantidade: 2),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(CapacidadeBalanceamentoPanel.cabecalhoDesktopKey), findsOneWidget);
        expect(find.byKey(CapacidadeBalanceamentoPanel.abasDesktopKey), findsOneWidget);
        expect(find.byKey(CapacidadeBalanceamentoPanel.cabecalhoNarrowLightKey), findsNothing);
        expect(find.byKey(CapacidadeBalanceamentoPanel.abasNarrowLightKey), findsNothing);

        final yResumo = tester.getTopLeft(find.text('Demandas do Mês (2)')).dy;
        expect(tester.getTopLeft(find.text('Priorização Explicável')).dy, equals(yResumo));
        expect(tester.getTopLeft(find.text('Simulação (What-If)')).dy, equals(yResumo));
        expect(tester.getTopLeft(find.text('Equipe & Horas (2)')).dy, equals(yResumo));

        expect(find.text('Detalhamento de Estimativas da Carteira'), findsOneWidget);

        await tester.tap(find.text('Priorização Explicável'));
        await tester.pumpAndSettle();
        expect(find.text('Classificação Consultiva de Prioridade (Score Explicável 0-100)'), findsOneWidget);

        await tester.tap(find.text('Simulação (What-If)'));
        await tester.pumpAndSettle();
        expect(find.text('Simulador What-If Não-Destrutivo (Em Memória)'), findsOneWidget);

        await tester.tap(find.text('Equipe & Horas (2)'));
        await tester.pumpAndSettle();
        expect(find.text('Alocação Individual de Horas (2 executores)'), findsOneWidget);

        await tester.tap(find.byKey(CapacidadeBalanceamentoPanel.memoriaCalculoButtonKey));
        await tester.pumpAndSettle();
        expect(find.text('Memória de Cálculo — 08/2026'), findsOneWidget);
        await tester.tap(find.text('Fechar'));
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      '5. Temas Escuro e Axia (ThemeService) mantêm apresentação atual em Row sem depender de Provider',
      (tester) async {
        tester.view.physicalSize = const Size(640, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final entry in [
          (mode: AppTheme.dark, themeData: TaskFlowTheme.dark()),
          (mode: AppTheme.axia, themeData: TaskFlowTheme.axia()),
        ]) {
          await ThemeService.saveTheme(entry.mode);

          await tester.pumpWidget(
            _envolverApp(
              theme: entry.themeData,
              textScale: 0.25,
              child: CapacidadeBalanceamentoPanel(
                balanceamento: _criarBalanceamentoFicticio(
                  status: StatusBalanceamentoMensal.equilibrado,
                  confiabilidade: NivelConfiabilidadeCapacidade.alta,
                  isSaldoConfiavel: true,
                ),
                notasDoMes: const [],
                capacidadesExecutores: const [],
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byKey(CapacidadeBalanceamentoPanel.cabecalhoDesktopKey), findsOneWidget);
          expect(find.byKey(CapacidadeBalanceamentoPanel.abasDesktopKey), findsOneWidget);
          expect(find.byKey(CapacidadeBalanceamentoPanel.cabecalhoNarrowLightKey), findsNothing);
          expect(find.byKey(CapacidadeBalanceamentoPanel.abasNarrowLightKey), findsNothing);
        }

        // No mesmo recorte de 640px, o tema Claro ativa o layout em Wrap
        await ThemeService.saveTheme(AppTheme.light);

        await tester.pumpWidget(
          _envolverApp(
            theme: TaskFlowTheme.light(),
            textScale: 0.25,
            child: CapacidadeBalanceamentoPanel(
              balanceamento: _criarBalanceamentoFicticio(
                status: StatusBalanceamentoMensal.equilibrado,
                confiabilidade: NivelConfiabilidadeCapacidade.alta,
                isSaldoConfiavel: true,
              ),
              notasDoMes: const [],
              capacidadesExecutores: const [],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(CapacidadeBalanceamentoPanel.cabecalhoNarrowLightKey), findsOneWidget);
        expect(find.byKey(CapacidadeBalanceamentoPanel.abasNarrowLightKey), findsOneWidget);
        expect(find.byKey(CapacidadeBalanceamentoPanel.cabecalhoDesktopKey), findsNothing);
        expect(find.byKey(CapacidadeBalanceamentoPanel.abasDesktopKey), findsNothing);
      },
    );
  });
}
