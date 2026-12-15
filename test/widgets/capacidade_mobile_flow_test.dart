import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/backlog_macro_models.dart';
import 'package:task2026/models/capacidade_operacional_models.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/planejamento_macro/capacidade_balanceamento_panel.dart';

import '../helpers/real_font_loader.dart';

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
      jaPossuiTarefaProgramada: true,
    ),
  ];
}

BalanceamentoCapacidadeMes _criarBalanceamentoFicticio({
  StatusBalanceamentoMensal status = StatusBalanceamentoMensal.equilibrado,
  NivelConfiabilidadeCapacidade confiabilidade = NivelConfiabilidadeCapacidade.baixa,
  bool isSaldoConfiavel = false,
  List<ItemEstimativaNota> itensDemanda = const [],
  int totalExecutores = 2,
}) {
  final totalNotas = itensDemanda.length;
  final comEstimativa = itensDemanda
      .where((i) => i.origem == OrigemEstimativaNota.confirmadaMaiorZero)
      .length;
  final semEstimativa = totalNotas - comEstimativa;
  final horasNaoProg = itensDemanda
      .where((i) => i.origem == OrigemEstimativaNota.confirmadaMaiorZero && !i.jaPossuiTarefaProgramada)
      .fold<double>(0.0, (acc, i) => acc + i.horasEstimadas);

  return BalanceamentoCapacidadeMes(
    ano: 2026,
    mes: 8,
    calendario: _criarCalendarioFicticio(),
    totalExecutores: totalExecutores,
    totalExecutoresEmEquipes: totalExecutores,
    totalExecutoresSemEquipe: 0,
    horasBrutas: totalExecutores * 160.0,
    horasIndisponiveis: totalExecutores * 8.0,
    horasAjustadas: totalExecutores * 129.2,
    horasComprometidasProgramadas: totalExecutores * 40.0,
    capacidadeDisponivel: totalExecutores * 89.2,
    demanda: DemandaCarteiraMes(
      ano: 2026,
      mes: 8,
      totalNotasPrevistas: totalNotas,
      notasComEstimativa: comEstimativa,
      notasSemEstimativa: semEstimativa,
      horasEstimadasConfirmadas: horasNaoProg,
      horasEstimadasNaoProgramadas: horasNaoProg,
      percentualCoberturaEstimativa: totalNotas == 0
          ? 100.0
          : (isSaldoConfiavel ? 100.0 : (comEstimativa / totalNotas) * 100.0),
      itens: itensDemanda,
    ),
    saldoHorasCalculado: (totalExecutores * 89.2) - horasNaoProg,
    taxaComprometimentoTotal: totalExecutores > 0 ? 37.2 : 0.0,
    status: status,
    nivelConfiabilidade: confiabilidade,
    isSaldoConfiavel: isSaldoConfiavel,
    motivoConfiabilidade: isSaldoConfiavel
        ? 'Cobertura fictícia completa.'
        : 'Cobertura fictícia abaixo do mínimo configurado.',
    memoriaCalculo: _criarMemoriaFicticia(),
  );
}

List<BacklogNotaItem> _criarNotasFicticias() {
  return [
    BacklogNotaItem(
      id: 'nota-fic-1',
      nota: '900001',
      descricao: 'Atividade fictícia de manutenção #1',
      estimativaHoras: 16.0,
      prioridade: 'Alta',
      grupoId: 'grp-fic-1',
      mesPrevisto: 8,
      anoPrevisto: 2026,
      dataFimDesejada: DateTime(2026, 8, 25),
    ),
    const BacklogNotaItem(
      id: 'nota-fic-2',
      nota: '900002',
      descricao: 'Atividade fictícia de manutenção #2',
      estimativaHoras: null,
      prioridade: 'Média',
      mesPrevisto: 8,
      anoPrevisto: 2026,
    ),
  ];
}

List<BacklogGrupoItem> _criarGruposFicticios(List<BacklogNotaItem> notas) {
  return [
    BacklogGrupoItem(
      id: 'grp-fic-1',
      nome: 'Subestação Norte',
      mesProgramacaoPrevisto: 8,
      anoProgramacaoPrevisto: 2026,
      statusGrupo: 'ATIVO',
      notas: [notas.first],
    ),
    BacklogGrupoItem(
      id: 'virtual_avulsas',
      nome: 'Avulsas Virtuais',
      mesProgramacaoPrevisto: 8,
      anoProgramacaoPrevisto: 2026,
      statusGrupo: 'ATIVO',
      notas: [notas.last],
    ),
  ];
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

Widget _montarPainelTeste({
  required ThemeData theme,
  required double textScale,
  required CapacidadeBalanceamentoPanel panel,
}) {
  return MaterialApp(
    theme: theme.copyWith(textTheme: theme.textTheme.apply(fontFamily: 'Roboto')),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(8),
        child: SingleChildScrollView(
          child: panel,
        ),
      ),
    ),
  );
}

Future<void> _tocar(WidgetTester tester, Finder target) async {
  expect(target, findsOneWidget);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  expect(target.hitTestable(), findsOneWidget);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void _expectPeriodoExibido(WidgetTester tester, Key key, String expected) {
  final finder = find.byKey(key);
  expect(finder, findsOneWidget);
  final widget = tester.widget(finder);
  if (widget is Text) {
    expect(widget.data, expected);
  } else {
    expect(find.descendant(of: finder, matching: find.text(expected)), findsOneWidget);
  }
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

  group('UI-SAP-003 — CapacidadeBalanceamentoPanel fluxo móvel e matriz Claro', () {
    for (final (width, height, scale, expectCompactLight) in [
      (320.0, 640.0, 2.0, true),
      (390.0, 844.0, 1.6, true),
      (768.0, 1024.0, 1.6, true),
      (1440.0, 900.0, 1.0, false),
    ]) {
      testWidgets(
        'Matriz Claro ${width.toInt()}x${height.toInt()} (${(scale * 100).toInt()}%): 4 abas preenchidas, simulação completa, persistência entre abas e Memória de Cálculo sem overflow',
        (tester) async {
          await tester.runAsync(loadRealTestFonts);
          tester.view.devicePixelRatio = 1.0;
          tester.view.physicalSize = Size(width, height);
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final errors = <String>[];
          final originalOnError = FlutterError.onError;
          FlutterError.onError = (details) {
            errors.add(details.exceptionAsString());
          };

          final notas = _criarNotasFicticias();
          final grupos = _criarGruposFicticios(notas);
          final executores = _criarExecutoresFicticios();
          final balanceamento = _criarBalanceamentoFicticio(
            itensDemanda: _criarItensDemandaFicticios(),
          );

          try {
            await tester.pumpWidget(
              _montarPainelTeste(
                theme: TaskFlowTheme.light(),
                textScale: scale,
                panel: CapacidadeBalanceamentoPanel(
                  balanceamento: balanceamento,
                  notasDoMes: notas,
                  gruposDoMes: grupos,
                  capacidadesExecutores: executores,
                ),
              ),
            );
            await tester.pumpAndSettle();

            // Cabeçalho e barra de abas conforme escala/largura local
            expect(
              find.byKey(
                expectCompactLight
                    ? CapacidadeBalanceamentoPanel.cabecalhoNarrowLightKey
                    : CapacidadeBalanceamentoPanel.cabecalhoDesktopKey,
              ),
              findsOneWidget,
            );
            expect(
              find.byKey(
                expectCompactLight
                    ? CapacidadeBalanceamentoPanel.abasNarrowLightKey
                    : CapacidadeBalanceamentoPanel.abasDesktopKey,
              ),
              findsOneWidget,
            );

            // 1. Aba Demandas do Mês
            expect(
              find.byKey(CapacidadeBalanceamentoPanel.demandasCompactLightKey),
              expectCompactLight ? findsOneWidget : findsNothing,
            );
            expect(find.text('Detalhamento de Estimativas da Carteira'), findsOneWidget);
            expect(find.text('Nota 900001'), findsOneWidget);
            expect(find.text('16.0h confirmadas'), findsOneWidget);
            expect(find.text('Nota 900002'), findsOneWidget);
            expect(find.text('Já em Tarefa'), findsOneWidget);
            expect(find.text('Sem análise técnica'), findsOneWidget);
            expect(tester.getTopRight(find.text('16.0h confirmadas')).dx, lessThanOrEqualTo(width));
            expect(tester.getTopRight(find.text('Sem análise técnica')).dx, lessThanOrEqualTo(width));

            // 2. Aba Priorização Explicável
            await _tocar(tester, find.text('Priorização Explicável'));
            expect(
              find.byKey(CapacidadeBalanceamentoPanel.priorizacaoCompactLightKey),
              expectCompactLight ? findsOneWidget : findsNothing,
            );
            expect(
              find.text('Classificação Consultiva de Prioridade (Score Explicável 0-100)'),
              findsOneWidget,
            );
            expect(find.text('Recurso consultivo • Não altera dados no banco'), findsOneWidget);
            expect(find.text('Nota 900001'), findsOneWidget);
            expect(find.text('Nota 900002'), findsOneWidget);
            expect(find.textContaining('pts •'), findsNWidgets(2));
            expect(
              tester.getTopRight(find.text('Recurso consultivo • Não altera dados no banco')).dx,
              lessThanOrEqualTo(width),
            );

            // 3. Aba Simulação (What-If)
            await _tocar(tester, find.text('Simulação (What-If)'));
            expect(
              find.byKey(CapacidadeBalanceamentoPanel.simulacaoCompactLightKey),
              expectCompactLight ? findsOneWidget : findsNothing,
            );
            expect(find.text('Grupo: Subestação Norte'), findsOneWidget);
            expect(find.text('Grupo: Avulsas Virtuais'), findsNothing);

            // Aumentar executores (hit-testable em 320 e 390 px)
            final plusIcon = find.byIcon(Icons.add_circle_outline);
            await _tocar(tester, plusIcon);
            expect(find.text('3 técnicos'), findsOneWidget);
            expect(find.text('MODO SIMULAÇÃO ATIVO'), findsOneWidget);
            expect(find.text('Comparativo de Impacto (Original vs. Simulado)'), findsOneWidget);
            expect(find.text('Capacidade'), findsOneWidget);
            expect(find.text('Demanda Líquida'), findsOneWidget);
            expect(find.text('Saldo Projetado'), findsOneWidget);

            // Reduzir executores (duas vezes: 3 -> 2 -> 1)
            final minusIcon = find.byIcon(Icons.remove_circle_outline);
            await _tocar(tester, minusIcon);
            expect(find.text('2 técnicos'), findsOneWidget);
            await _tocar(tester, minusIcon);
            expect(find.text('1 técnicos'), findsOneWidget);

            // Mover Slider de Fator de Eficiência
            final sliderFinder = find.byKey(CapacidadeBalanceamentoPanel.eficienciaSliderKey);
            expect(sliderFinder, findsOneWidget);
            await tester.ensureVisible(sliderFinder);
            await tester.pumpAndSettle();
            final sliderRect = tester.getRect(sliderFinder);
            await tester.drag(sliderFinder, Offset(-sliderRect.width * 0.4, 0));
            await tester.pumpAndSettle();
            final eficienciaSimulada = tester.widget<Slider>(sliderFinder).value;
            expect(eficienciaSimulada, lessThan(0.85));
            final labelEficiencia = 'Fator de Eficiência: ${(eficienciaSimulada * 100).toStringAsFixed(0)}%';
            expect(find.text(labelEficiencia), findsOneWidget);

            // Trocar para Equipe & Horas mantendo o cenário ativo
            await _tocar(tester, find.text('Equipe & Horas (2)'));
            expect(find.text('MODO SIMULAÇÃO ATIVO'), findsOneWidget);
            expect(
              find.byKey(CapacidadeBalanceamentoPanel.executoresCompactLightKey),
              expectCompactLight ? findsOneWidget : findsNothing,
            );
            expect(find.text('Técnico Fictício 1'), findsOneWidget);
            expect(find.text('Técnico Fictício 2'), findsOneWidget);
            expect(find.text('Prog: 40h / Ajust: 129h'), findsNWidgets(2));
            expect(find.text('Saldo: 89h (31%)'), findsNWidgets(2));
            expect(
              tester.getTopRight(find.text('Prog: 40h / Ajust: 129h').first).dx,
              lessThanOrEqualTo(width),
            );

            // Voltar para Demandas mantendo cenário ativo e retornar à Simulação
            await _tocar(tester, find.text('Demandas do Mês (2)'));
            expect(find.text('MODO SIMULAÇÃO ATIVO'), findsOneWidget);

            await _tocar(tester, find.text('Simulação (What-If)'));
            expect(find.text('1 técnicos'), findsOneWidget);
            expect(find.text(labelEficiencia), findsOneWidget);
            expect(find.text('Comparativo de Impacto (Original vs. Simulado)'), findsOneWidget);

            // Resetar Cenário
            await _tocar(tester, find.byKey(CapacidadeBalanceamentoPanel.resetarCenarioButtonKey));
            expect(find.text('2 técnicos'), findsOneWidget);
            expect(find.text('Fator de Eficiência: 85%'), findsOneWidget);
            expect(find.text('MODO SIMULAÇÃO ATIVO'), findsNothing);
            expect(find.text('Comparativo de Impacto (Original vs. Simulado)'), findsNothing);

            // Consultar e fechar Memória de Cálculo
            await _tocar(tester, find.byKey(CapacidadeBalanceamentoPanel.memoriaCalculoButtonKey));
            expect(find.text('Memória de Cálculo — 08/2026'), findsOneWidget);
            final passoFinal = find.text('7. Saldo Final e Grau de Confiabilidade');
            expect(passoFinal, findsOneWidget);
            await tester.ensureVisible(passoFinal);
            await tester.pumpAndSettle();
            await _tocar(tester, find.text('Fechar'));
            expect(find.byType(AlertDialog), findsNothing);
          } finally {
            FlutterError.onError = originalOnError;
          }

          expect(errors, isEmpty, reason: errors.join('\n'));
        },
      );
    }

    testWidgets(
      'Abertura direta de cada uma das 4 abas em largura móvel (320px 200% e 390px 160%) sem erro',
      (tester) async {
        await tester.runAsync(loadRealTestFonts);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final (width, height, scale) in [
          (320.0, 640.0, 2.0),
          (390.0, 844.0, 1.6),
        ]) {
          tester.view.physicalSize = Size(width, height);
          final errors = <String>[];
          final originalOnError = FlutterError.onError;
          FlutterError.onError = (details) => errors.add(details.exceptionAsString());

          final notas = _criarNotasFicticias();
          final grupos = _criarGruposFicticios(notas);
          final executores = _criarExecutoresFicticios();
          final balanceamento = _criarBalanceamentoFicticio(
            itensDemanda: _criarItensDemandaFicticios(),
          );

          try {
            // 1. Direto em Demandas
            await tester.pumpWidget(
              _montarPainelTeste(
                theme: TaskFlowTheme.light(),
                textScale: scale,
                panel: CapacidadeBalanceamentoPanel(
                  key: UniqueKey(),
                  balanceamento: balanceamento,
                  notasDoMes: notas,
                  gruposDoMes: grupos,
                  capacidadesExecutores: executores,
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(find.byKey(CapacidadeBalanceamentoPanel.demandasCompactLightKey), findsOneWidget);
            expect(find.text('Nota 900001'), findsOneWidget);

            // 2. Direto em Priorização
            await tester.pumpWidget(
              _montarPainelTeste(
                theme: TaskFlowTheme.light(),
                textScale: scale,
                panel: CapacidadeBalanceamentoPanel(
                  key: UniqueKey(),
                  balanceamento: balanceamento,
                  notasDoMes: notas,
                  gruposDoMes: grupos,
                  capacidadesExecutores: executores,
                ),
              ),
            );
            await tester.pumpAndSettle();
            await _tocar(tester, find.text('Priorização Explicável'));
            expect(find.byKey(CapacidadeBalanceamentoPanel.priorizacaoCompactLightKey), findsOneWidget);

            // 3. Direto em Simulação
            await tester.pumpWidget(
              _montarPainelTeste(
                theme: TaskFlowTheme.light(),
                textScale: scale,
                panel: CapacidadeBalanceamentoPanel(
                  key: UniqueKey(),
                  balanceamento: balanceamento,
                  notasDoMes: notas,
                  gruposDoMes: grupos,
                  capacidadesExecutores: executores,
                ),
              ),
            );
            await tester.pumpAndSettle();
            await _tocar(tester, find.text('Simulação (What-If)'));
            expect(find.byKey(CapacidadeBalanceamentoPanel.simulacaoCompactLightKey), findsOneWidget);
            final plusBtn = find.byKey(CapacidadeBalanceamentoPanel.aumentarExecutoresButtonKey);
            await tester.ensureVisible(plusBtn);
            await tester.pumpAndSettle();
            expect(plusBtn.hitTestable(), findsOneWidget);

            // 4. Direto em Equipe & Horas
            await tester.pumpWidget(
              _montarPainelTeste(
                theme: TaskFlowTheme.light(),
                textScale: scale,
                panel: CapacidadeBalanceamentoPanel(
                  key: UniqueKey(),
                  balanceamento: balanceamento,
                  notasDoMes: notas,
                  gruposDoMes: grupos,
                  capacidadesExecutores: executores,
                ),
              ),
            );
            await tester.pumpAndSettle();
            await _tocar(tester, find.text('Equipe & Horas (2)'));
            expect(find.byKey(CapacidadeBalanceamentoPanel.executoresCompactLightKey), findsOneWidget);
            expect(find.text('Técnico Fictício 2'), findsOneWidget);
          } finally {
            FlutterError.onError = originalOnError;
          }

          expect(errors, isEmpty, reason: 'Erros em ${width.toInt()}px: ${errors.join('\n')}');
        }
      },
    );

    testWidgets(
      'Reprogramação em memória de grupo e nota exibe id/mês/ano atualizados, alerta de prazo e preserva dados originais sem escrita',
      (tester) async {
        await tester.runAsync(loadRealTestFonts);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final (width, height, scale) in [
          (320.0, 640.0, 2.0),
          (390.0, 844.0, 1.6),
        ]) {
          tester.view.physicalSize = Size(width, height);
          final errors = <String>[];
          final originalOnError = FlutterError.onError;
          FlutterError.onError = (details) => errors.add(details.exceptionAsString());

          final notas = _criarNotasFicticias();
          final grupos = _criarGruposFicticios(notas);
          final executores = _criarExecutoresFicticios();
          final balanceamento = _criarBalanceamentoFicticio(
            itensDemanda: _criarItensDemandaFicticios(),
          );

          try {
            await tester.pumpWidget(
              _montarPainelTeste(
                theme: TaskFlowTheme.light(),
                textScale: scale,
                panel: CapacidadeBalanceamentoPanel(
                  key: UniqueKey(),
                  balanceamento: balanceamento,
                  notasDoMes: notas,
                  gruposDoMes: grupos,
                  capacidadesExecutores: executores,
                ),
              ),
            );
            await tester.pumpAndSettle();

            await _tocar(tester, find.text('Simulação (What-If)'));

            // Grupo virtual filtrado, grupo real exibido com mês/ano base
            expect(find.text('Grupo: Subestação Norte'), findsOneWidget);
            expect(find.text('Grupo: Avulsas Virtuais'), findsNothing);
            const keyPeriodoGrupo = Key('capacidade_sim_grupo_periodo_grp-fic-1');
            const keyPostergarGrupo = Key('capacidade_sim_grupo_postergar_grp-fic-1');
            const keyAnteciparGrupo = Key('capacidade_sim_grupo_antecipar_grp-fic-1');
            _expectPeriodoExibido(tester, keyPeriodoGrupo, '8/2026');

            // Postergar grupo para 9/2026 (ultrapassa meta 25/08/2026 da nota-fic-1)
            await _tocar(tester, find.byKey(keyPostergarGrupo));
            _expectPeriodoExibido(tester, keyPeriodoGrupo, '9/2026');
            expect(find.text('MODO SIMULAÇÃO ATIVO'), findsOneWidget);
            expect(find.text('Comparativo de Impacto (Original vs. Simulado)'), findsOneWidget);
            expect(find.text('-16 h'), findsOneWidget);
            expect(
              find.text('ALERTA: 1 nota(s) ultrapassarão a meta SAP neste cenário!'),
              findsOneWidget,
            );

            // Trocar para Demandas confirma cenário mantido e demanda simulada sem Nota 900001
            await _tocar(tester, find.text('Demandas do Mês (2)'));
            expect(find.text('MODO SIMULAÇÃO ATIVO'), findsOneWidget);
            expect(find.text('Nota 900001'), findsNothing);
            expect(find.text('Nota 900002'), findsOneWidget);

            // Voltar à Simulação mantém 9/2026 no grupo
            await _tocar(tester, find.text('Simulação (What-If)'));
            _expectPeriodoExibido(tester, keyPeriodoGrupo, '9/2026');

            // Antecipar grupo duas vezes: 9/2026 -> 8/2026 -> 7/2026 (elimina risco de atraso)
            await _tocar(tester, find.byKey(keyAnteciparGrupo));
            _expectPeriodoExibido(tester, keyPeriodoGrupo, '8/2026');
            await _tocar(tester, find.byKey(keyAnteciparGrupo));
            _expectPeriodoExibido(tester, keyPeriodoGrupo, '7/2026');
            expect(
              find.text('Prazos SAP preservados: nenhum novo atraso regulatório provocado.'),
              findsOneWidget,
            );

            // Reprogramar nota individual (nota-fic-2 / Nota 900002)
            expect(find.text('Nota 900002'), findsOneWidget);
            const keyPeriodoNota = Key('capacidade_sim_nota_periodo_nota-fic-2');
            const keyPostergarNota = Key('capacidade_sim_nota_postergar_nota-fic-2');
            const keyAnteciparNota = Key('capacidade_sim_nota_antecipar_nota-fic-2');
            _expectPeriodoExibido(tester, keyPeriodoNota, '8/2026');

            await _tocar(tester, find.byKey(keyPostergarNota));
            _expectPeriodoExibido(tester, keyPeriodoNota, '9/2026');

            await _tocar(tester, find.byKey(keyAnteciparNota));
            await _tocar(tester, find.byKey(keyAnteciparNota));
            _expectPeriodoExibido(tester, keyPeriodoNota, '7/2026');

            // Garantir que nenhuma escrita/mutação ocorreu nos dados originais
            expect(balanceamento.mes, 8);
            expect(balanceamento.ano, 2026);
            expect(balanceamento.demanda.horasEstimadasNaoProgramadas, 16.0);
            expect(balanceamento.demanda.itens.length, 2);
            expect(grupos.first.mesProgramacaoPrevisto, 8);
            expect(grupos.first.anoProgramacaoPrevisto, 2026);
            expect(notas.first.mesPrevisto, 8);
            expect(notas.first.anoPrevisto, 2026);
            expect(notas.last.mesPrevisto, 8);
            expect(notas.last.anoPrevisto, 2026);

            // Reset restaura mês/ano exibidos e demanda original
            await _tocar(tester, find.byKey(CapacidadeBalanceamentoPanel.resetarCenarioButtonKey));
            _expectPeriodoExibido(tester, keyPeriodoGrupo, '8/2026');
            _expectPeriodoExibido(tester, keyPeriodoNota, '8/2026');
            expect(find.text('MODO SIMULAÇÃO ATIVO'), findsNothing);

            await _tocar(tester, find.text('Demandas do Mês (2)'));
            expect(find.text('Nota 900001'), findsOneWidget);
            expect(find.text('Nota 900002'), findsOneWidget);
          } finally {
            FlutterError.onError = originalOnError;
          }

          expect(errors, isEmpty, reason: 'Erros em ${width.toInt()}px: ${errors.join('\n')}');
        }
      },
    );

    testWidgets(
      'Estados vazios no tema Claro móvel (320px 200% e 390px 160%) renderizam sem overflow e permitem simulação e Memória',
      (tester) async {
        await tester.runAsync(loadRealTestFonts);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final (width, height, scale) in [
          (320.0, 640.0, 2.0),
          (390.0, 844.0, 1.6),
        ]) {
          tester.view.physicalSize = Size(width, height);
          final errors = <String>[];
          final originalOnError = FlutterError.onError;
          FlutterError.onError = (details) => errors.add(details.exceptionAsString());

          try {
            await tester.pumpWidget(
              _montarPainelTeste(
                theme: TaskFlowTheme.light(),
                textScale: scale,
                panel: CapacidadeBalanceamentoPanel(
                  key: UniqueKey(),
                  balanceamento: _criarBalanceamentoFicticio(
                    status: StatusBalanceamentoMensal.ocioso,
                    confiabilidade: NivelConfiabilidadeCapacidade.alta,
                    isSaldoConfiavel: true,
                    itensDemanda: const [],
                    totalExecutores: 0,
                  ),
                  notasDoMes: const [],
                  gruposDoMes: const [],
                  capacidadesExecutores: const [],
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(find.text('Nenhuma nota prevista para este mês.'), findsOneWidget);

            await _tocar(tester, find.text('Priorização Explicável'));
            expect(find.text('Nenhuma demanda para priorizar neste mês.'), findsOneWidget);

            await _tocar(tester, find.text('Simulação (What-If)'));
            expect(find.text('0 técnicos'), findsOneWidget);
            await _tocar(tester, find.byKey(CapacidadeBalanceamentoPanel.aumentarExecutoresButtonKey));
            expect(find.text('1 técnicos'), findsOneWidget);
            expect(find.text('Comparativo de Impacto (Original vs. Simulado)'), findsOneWidget);
            await _tocar(tester, find.byKey(CapacidadeBalanceamentoPanel.resetarCenarioButtonKey));
            expect(find.text('0 técnicos'), findsOneWidget);

            await _tocar(tester, find.text('Equipe & Horas (0)'));
            expect(find.text('Nenhum executor vinculado no período.'), findsOneWidget);

            await _tocar(tester, find.byKey(CapacidadeBalanceamentoPanel.memoriaCalculoButtonKey));
            expect(find.text('Memória de Cálculo — 08/2026'), findsOneWidget);
            await _tocar(tester, find.text('Fechar'));
            expect(find.byType(AlertDialog), findsNothing);
          } finally {
            FlutterError.onError = originalOnError;
          }

          expect(errors, isEmpty, reason: 'Erros vazio em ${width.toInt()}px: ${errors.join('\n')}');
        }
      },
    );

    testWidgets(
      'Temas Escuro e AXIA preservam apresentação desktop nas 4 abas sem ativar layouts compactos do Claro',
      (tester) async {
        await tester.runAsync(loadRealTestFonts);
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final entry in [
          (mode: AppTheme.dark, theme: TaskFlowTheme.dark()),
          (mode: AppTheme.axia, theme: TaskFlowTheme.axia()),
        ]) {
          await ThemeService.saveTheme(entry.mode);
          final errors = <String>[];
          final originalOnError = FlutterError.onError;
          FlutterError.onError = (details) => errors.add(details.exceptionAsString());

          final notas = _criarNotasFicticias();
          final grupos = _criarGruposFicticios(notas);
          final executores = _criarExecutoresFicticios();
          final balanceamento = _criarBalanceamentoFicticio(
            status: StatusBalanceamentoMensal.equilibrado,
            confiabilidade: NivelConfiabilidadeCapacidade.alta,
            isSaldoConfiavel: true,
            itensDemanda: _criarItensDemandaFicticios(),
          );

          try {
            await tester.pumpWidget(
              _montarPainelTeste(
                theme: entry.theme,
                textScale: 1.0,
                panel: CapacidadeBalanceamentoPanel(
                  key: UniqueKey(),
                  balanceamento: balanceamento,
                  notasDoMes: notas,
                  gruposDoMes: grupos,
                  capacidadesExecutores: executores,
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(find.byKey(CapacidadeBalanceamentoPanel.cabecalhoDesktopKey), findsOneWidget);
            expect(find.byKey(CapacidadeBalanceamentoPanel.abasDesktopKey), findsOneWidget);
            expect(find.byKey(CapacidadeBalanceamentoPanel.demandasCompactLightKey), findsNothing);
            expect(find.byType(ListTile), findsNWidgets(2));

            await _tocar(tester, find.text('Priorização Explicável'));
            expect(find.byKey(CapacidadeBalanceamentoPanel.priorizacaoCompactLightKey), findsNothing);

            await _tocar(tester, find.text('Simulação (What-If)'));
            expect(find.byKey(CapacidadeBalanceamentoPanel.simulacaoCompactLightKey), findsNothing);
            expect(find.byType(IconButton), findsWidgets);

            await _tocar(tester, find.text('Equipe & Horas (2)'));
            expect(find.byKey(CapacidadeBalanceamentoPanel.executoresCompactLightKey), findsNothing);
            expect(find.byType(ListTile), findsNWidgets(2));

            await _tocar(tester, find.byKey(CapacidadeBalanceamentoPanel.memoriaCalculoButtonKey));
            expect(find.text('Memória de Cálculo — 08/2026'), findsOneWidget);
            await _tocar(tester, find.text('Fechar'));
            expect(find.byType(AlertDialog), findsNothing);
          } finally {
            FlutterError.onError = originalOnError;
          }

          expect(errors, isEmpty, reason: 'Erros no tema ${entry.mode}: ${errors.join('\n')}');
        }
      },
    );

    testWidgets(
      'Temas Escuro e AXIA em largura reduzida (640px) não ativam layout compacto exclusivo do tema Claro',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(640, 900);
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final entry in [
          (mode: AppTheme.dark, theme: TaskFlowTheme.dark()),
          (mode: AppTheme.axia, theme: TaskFlowTheme.axia()),
        ]) {
          await ThemeService.saveTheme(entry.mode);
          final notas = _criarNotasFicticias();
          final grupos = _criarGruposFicticios(notas);
          final executores = _criarExecutoresFicticios();
          final balanceamento = _criarBalanceamentoFicticio(
            status: StatusBalanceamentoMensal.equilibrado,
            confiabilidade: NivelConfiabilidadeCapacidade.alta,
            isSaldoConfiavel: true,
            itensDemanda: _criarItensDemandaFicticios(),
          );

          await tester.pumpWidget(
            _montarPainelTeste(
              theme: entry.theme,
              textScale: 0.25,
              panel: CapacidadeBalanceamentoPanel(
                key: UniqueKey(),
                balanceamento: balanceamento,
                notasDoMes: notas,
                gruposDoMes: grupos,
                capacidadesExecutores: executores,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byKey(CapacidadeBalanceamentoPanel.cabecalhoDesktopKey), findsOneWidget);
          expect(find.byKey(CapacidadeBalanceamentoPanel.abasDesktopKey), findsOneWidget);
          expect(find.byKey(CapacidadeBalanceamentoPanel.demandasCompactLightKey), findsNothing);

          await _tocar(tester, find.text('Priorização Explicável'));
          expect(find.byKey(CapacidadeBalanceamentoPanel.priorizacaoCompactLightKey), findsNothing);

          await _tocar(tester, find.text('Simulação (What-If)'));
          expect(find.byKey(CapacidadeBalanceamentoPanel.simulacaoCompactLightKey), findsNothing);

          await _tocar(tester, find.text('Equipe & Horas (2)'));
          expect(find.byKey(CapacidadeBalanceamentoPanel.executoresCompactLightKey), findsNothing);
        }
      },
    );
  });
}
