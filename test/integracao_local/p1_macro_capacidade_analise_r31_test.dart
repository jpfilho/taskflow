import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/models/backlog_macro_models.dart';
import 'package:task2026/models/capacidade_operacional_models.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/nota_sap_analise.dart';
import 'package:task2026/models/nota_sap_analise_evidencia.dart';
import 'package:task2026/models/nota_sap_grupo.dart';
import 'package:task2026/services/nota_sap_analise_service.dart';
import 'package:task2026/services/nota_sap_backlog_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/nota_workspace/nota_workspace_analysis_tab.dart';
import 'package:task2026/widgets/planejamento_macro/capacidade_balanceamento_panel.dart';
import 'package:task2026/widgets/planejamento_macro/planejamento_macro_view.dart';

import 'captura_r3.dart';

class _SpyBacklogServiceR31 extends NotaSapBacklogService {
  bool falharCarregamento = false;
  bool falharHistorico = false;
  late BacklogMacroResult resultado;
  List<NotaSapGrupoPrevisaoHist> historico = const [];

  @override
  Future<BacklogMacroResult> buscarBacklogMacro({
    BacklogFiltro? filtro,
    bool forcarAtualizacao = false,
    DateTime? dataReferencia,
  }) async {
    if (falharCarregamento) {
      throw Exception('internal_macro_secret_stacktrace_42');
    }
    return resultado;
  }

  @override
  Future<List<NotaSapGrupoPrevisaoHist>> buscarHistoricoGrupo(
    String grupoId,
  ) async {
    if (falharHistorico) {
      throw Exception('internal_history_secret_error_99');
    }
    return historico;
  }
}

class _FakeAnaliseServiceR31 extends Fake implements NotaSapAnaliseService {
  final Map<String, Future<List<NotaSapAnaliseEvidencia>> Function()> handlers =
      {};
  bool falharAtualizacaoVersao = false;
  bool falharDesvincular = false;
  int chamadasAtualizarVersao = 0;

  @override
  Future<List<NotaSapAnaliseEvidencia>> listarEvidenciasDaNota(
    String notaSapId,
  ) {
    final handler = handlers[notaSapId];
    if (handler != null) {
      return handler();
    }
    return Future.value(const []);
  }

  @override
  Future<void> atualizarVersaoVinculada({
    required String evidenciaId,
    required String anexoId,
    required int? novaVersao,
  }) async {
    chamadasAtualizarVersao++;
    if (falharAtualizacaoVersao) {
      throw Exception('secret_update_version_error');
    }
  }

  @override
  Future<void> desvincularEvidencia({
    required String notaSapId,
    NotaEvidenciaTipoFonte tipoFonte = NotaEvidenciaTipoFonte.anexoNota,
    String? anexoId,
    String? mediaImageId,
    required NotaTipoVinculoEvidencia tipoVinculo,
  }) async {
    if (falharDesvincular) {
      throw Exception('secret_unlink_evidence_error');
    }
  }
}

BalanceamentoCapacidadeMes _balanceamentoMes({
  required int ano,
  required int mes,
  double horasDemanda = 16.0,
}) {
  return BalanceamentoCapacidadeMes(
    ano: ano,
    mes: mes,
    calendario: CalendarioMesInfo(
      ano: ano,
      mes: mes,
      diasNoMes: 30,
      diasFimDeSemana: 8,
      feriadosEmDiasUteis: 1,
      diasUteis: 21,
      feriadosNomes: const ['Feriado Teste'],
    ),
    totalExecutores: 2,
    totalExecutoresEmEquipes: 2,
    totalExecutoresSemEquipe: 0,
    horasBrutas: 336.0,
    horasIndisponiveis: 16.0,
    horasAjustadas: 272.0,
    horasComprometidasProgramadas: 80.0,
    capacidadeDisponivel: 192.0,
    demanda: DemandaCarteiraMes(
      ano: ano,
      mes: mes,
      totalNotasPrevistas: 1,
      notasComEstimativa: 1,
      notasSemEstimativa: 0,
      horasEstimadasConfirmadas: horasDemanda,
      horasEstimadasNaoProgramadas: horasDemanda,
      percentualCoberturaEstimativa: 100.0,
      itens: [
        ItemEstimativaNota(
          notaSapId: 'nota-1',
          numeroNota: '900001',
          descricao: 'Manutenção Preventiva DJ',
          horasEstimadas: horasDemanda,
          origem: OrigemEstimativaNota.confirmadaMaiorZero,
          jaPossuiTarefaProgramada: false,
        ),
      ],
    ),
    saldoHorasCalculado: 192.0 - horasDemanda,
    taxaComprometimentoTotal: 35.0,
    status: StatusBalanceamentoMensal.equilibrado,
    nivelConfiabilidade: NivelConfiabilidadeCapacidade.alta,
    isSaldoConfiavel: true,
    motivoConfiabilidade: 'Cobertura completa.',
    memoriaCalculo: MemoriaCalculoBalanceamento(
      passo1Calendario: 'Mês ${mes.toString().padLeft(2, '0')}/$ano: 21 dias úteis.',
      passo2CapacidadeBruta: '2 executores × 21 dias × 8.0h = 336.0h.',
      passo3Indisponibilidades: '16.0h deduzidas.',
      passo4CapacidadeAjustada: '272.0h com 85% de eficiência.',
      passo5HorasComprometidas: '80.0h comprometidas.',
      passo6DemandaEstimada: '${horasDemanda.toStringAsFixed(1)}h pendentes.',
      passo7SaldoEConfiabilidade: 'Saldo confiável positivo.',
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.dark);
  });

  group('UI-SAP-002 — PlanejamentoMacroView resiliência e responsividade', () {
    testWidgets(
      'Erro amigável sem vazar exceção bruta + modal Parâmetros de Capacidade e Histórico com retry em 390x844 Escuro (1.6x)',
      (tester) async {
        await prepararCapturaR3(tester);
        await ThemeService.saveTheme(AppTheme.dark);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final n1 = const BacklogNotaItem(
          id: 'n1',
          nota: '11599101',
          descricao: 'Inspeção de disjuntor 230kV',
          estimativaHoras: 12.0,
        );
        final grupo = BacklogGrupoItem(
          id: 'g1',
          nome: 'Grupo Subestação Alfa',
          motivo: 'Preventiva anual',
          mesProgramacaoPrevisto: 11,
          anoProgramacaoPrevisto: 2026,
          statusGrupo: 'ativo',
          notas: [n1],
        );

        final backlogService = _SpyBacklogServiceR31()
          ..falharCarregamento = true
          ..falharHistorico = true
          ..resultado = BacklogMacroResult(
            global: const BacklogGlobalResumo(
              gruposAtivos: 1,
              gruposComPrevisao: 1,
              gruposSemPrevisao: 0,
              gruposUltrapassados: 0,
              notasEmGrupos: 1,
              notasProgramadas: 0,
              notasPendentes: 1,
              notasUnicas: 1,
              temAnomaliaIntegridade: false,
            ),
            meses: [
              BacklogMensalResumo(mes: 11, ano: 2026, grupos: [grupo]),
            ],
            semPrevisao: null,
            geradoEm: DateTime(2026, 12, 10),
            filtrosAplicados: const BacklogFiltro(),
            todosGrupos: [grupo],
          );

        final theme = ThemeService.getThemeData(AppTheme.dark);
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: theme.copyWith(
              textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.6),
              ),
              child: child!,
            ),
            home: PlanejamentoMacroView(backlogService: backlogService),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Não foi possível carregar o Planejamento Macro. Tente novamente.'),
          findsOneWidget,
        );
        expect(find.textContaining('internal_macro_secret'), findsNothing);

        // Recupera carregando normalmente
        backlogService.falharCarregamento = false;
        await tester.tap(find.text('Tentar novamente'));
        await tester.pumpAndSettle();

        expect(find.text('Grupo Subestação Alfa'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Abre Parâmetros de Capacidade e captura em 390x844 (1.6x) Escuro
        await tester.tap(find.byKey(PlanejamentoMacroHeader.capacityConfigButtonKey));
        await tester.pumpAndSettle();

        expect(find.text('Parâmetros de Capacidade'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await capturarR3(tester, 'macro-parametros-escuro', pasta: 'r31');

        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();

        // Expande o grupo g1 para acessar o botão Histórico
        final grupoTituloFinder = find.text('Grupo Subestação Alfa');
        await tester.scrollUntilVisible(
          grupoTituloFinder,
          120,
          scrollable: find.descendant(
            of: find.byKey(const Key('planejamento_macro_scroll')),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.ensureVisible(grupoTituloFinder);
        await tester.pumpAndSettle();
        await tester.tap(grupoTituloFinder);
        await tester.pumpAndSettle();

        // Abre Histórico do grupo com erro e aciona retry
        final historicoBtn = find.text('Histórico').first;
        await tester.ensureVisible(historicoBtn);
        await tester.tap(historicoBtn);
        await tester.pumpAndSettle();

        expect(
          find.text('Não foi possível carregar o histórico de previsões. Tente novamente.'),
          findsOneWidget,
        );
        expect(find.textContaining('internal_history_secret'), findsNothing);

        backlogService.falharHistorico = false;
        backlogService.historico = [
          NotaSapGrupoPrevisaoHist(
            id: 'h1',
            grupoId: 'g1',
            mesNovo: 11,
            anoNovo: 2026,
            motivo: 'Ajuste de disponibilidade',
            alteradoEm: DateTime(2026, 12, 10, 14, 0),
          ),
        ];

        await tester.tap(find.text('Tentar novamente'));
        await tester.pumpAndSettle();

        expect(find.textContaining('Ajuste de disponibilidade'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('UI-SAP-003 — CapacidadeBalanceamentoPanel lifecycle e Memória Escuro', () {
    testWidgets(
      'didUpdateWidget sincroniza eficiência, recalcula em simulação ativa, reseta ao trocar mês/ano e exibe Memória em Dark sem overflow',
      (tester) async {
        await prepararCapturaR3(tester);
        await ThemeService.saveTheme(AppTheme.dark);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.binding.setSurfaceSize(const Size(1280, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final baseNov = _balanceamentoMes(ano: 2026, mes: 11, horasDemanda: 16.0);
        final atualizadoNov =
            _balanceamentoMes(ano: 2026, mes: 11, horasDemanda: 32.0);
        final baseDez = _balanceamentoMes(ano: 2026, mes: 12, horasDemanda: 24.0);

        Widget buildPanel({
          required BalanceamentoCapacidadeMes balanco,
          ConfiguracaoCapacidade config = const ConfiguracaoCapacidade(),
        }) {
          final darkTheme = ThemeService.getThemeData(AppTheme.dark);
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: darkTheme.copyWith(
              textTheme: darkTheme.textTheme.apply(fontFamily: 'Roboto'),
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.6),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                child: CapacidadeBalanceamentoPanel(
                  balanceamento: balanco,
                  configuracao: config,
                ),
              ),
            ),
          );
        }

        // 1. Monta com 85% fora de simulação
        await tester.pumpWidget(
          buildPanel(
            balanco: baseNov,
            config: const ConfiguracaoCapacidade(fatorEficiencia: 0.85),
          ),
        );
        await tester.pumpAndSettle();

        // Abre aba Simulação (What-If)
        await tester.tap(find.text('Simulação (What-If)'));
        await tester.pumpAndSettle();
        expect(find.text('Fator de Eficiência: 85%'), findsOneWidget);

        // 2. Atualiza configuracao para 75% sem simulação ativa -> deve acompanhar
        await tester.pumpWidget(
          buildPanel(
            balanco: baseNov,
            config: const ConfiguracaoCapacidade(fatorEficiencia: 0.75),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Fator de Eficiência: 75%'), findsOneWidget);

        // 3. Ativa simulação adicionando 1 executor -> MODO SIMULAÇÃO ATIVO
        await tester.tap(find.byKey(CapacidadeBalanceamentoPanel.aumentarExecutoresButtonKey));
        await tester.pumpAndSettle();
        expect(find.text('MODO SIMULAÇÃO ATIVO'), findsOneWidget);

        // Atualiza dados do MESMO mês -> mantém simulação ativa e recalcula com +1 executor
        await tester.pumpWidget(
          buildPanel(
            balanco: atualizadoNov,
            config: const ConfiguracaoCapacidade(fatorEficiencia: 0.75),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('MODO SIMULAÇÃO ATIVO'), findsOneWidget);

        // 4. Troca de mês/ano (11/2026 -> 12/2026) -> deve resetar modo de simulação
        await tester.pumpWidget(
          buildPanel(
            balanco: baseDez,
            config: const ConfiguracaoCapacidade(fatorEficiencia: 0.80),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('MODO SIMULAÇÃO ATIVO'), findsNothing);
        expect(find.text('Fator de Eficiência: 80%'), findsOneWidget);

        // 5. Abre Memória de Cálculo em Tema Escuro 390x844 (1.6x)
        await tester.tap(find.byKey(CapacidadeBalanceamentoPanel.memoriaCalculoButtonKey));
        await tester.pumpAndSettle();

        expect(find.text('Memória de Cálculo — 12/2026'), findsOneWidget);
        final passoText = tester.widget<Text>(
          find.text('Mês 12/2026: 21 dias úteis.'),
        );
        expect(passoText.style?.color, isNot(Colors.black87));
        expect(tester.takeException(), isNull);

        await capturarR3(tester, 'capacidade-memoria-escuro', pasta: 'r31');
      },
    );
  });

  group('UI-SAP-006.02 — NotaWorkspaceAnalysisTab didUpdateWidget, corrida e erro', () {
    testWidgets(
      'didUpdateWidget preserva controller sem sujar dirty, descarta resposta obsoleta em corrida e exibe retry amigável',
      (tester) async {
        await prepararCapturaR3(tester);
        await ThemeService.saveTheme(AppTheme.dark);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.binding.setSurfaceSize(const Size(1280, 820));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final completerNota1 = Completer<List<NotaSapAnaliseEvidencia>>();
        final service = _FakeAnaliseServiceR31()
          ..falharAtualizacaoVersao = true;

        var devolverErroNota2 = false;
        service.handlers['nota-1'] = () => completerNota1.future;
        service.handlers['nota-2'] = () async {
          if (devolverErroNota2) {
            throw Exception('secret_evidences_db_failure');
          }
          return const [
            NotaSapAnaliseEvidencia(
              id: 'ev-n2',
              notaSapId: 'nota-2',
              tipoVinculo: NotaTipoVinculoEvidencia.escopo,
              anexoId: 'anx-2',
              anotacaoVersao: 1,
              versaoMaisRecenteAnexo: 2,
              anexo: NotaSapAnexo(
                id: 'anx-2',
                notaSapId: 'nota-2',
                nomeArquivo: 'Croqui_Subestacao.pdf',
                tipoArquivo: NotaAnexoTipo.pdf,
                caminhoArquivo: 'nota-2/Croqui_Subestacao.pdf',
                tamanhoBytes: 1024,
                versaoAnotacao: 2,
              ),
            ),
          ];
        };

        final analise1 = NotaSapAnalise(
          id: 'a-1',
          notaSapId: 'nota-1',
          numeroNota: '000111',
          statusAnalise: NotaAnaliseStatus.emAnalise,
          diagnosticoPrevio: 'Diagnóstico Nota 1',
        );
        final analise2 = NotaSapAnalise(
          id: 'a-2',
          notaSapId: 'nota-2',
          numeroNota: '000222',
          statusAnalise: NotaAnaliseStatus.emAnalise,
          diagnosticoPrevio: 'Diagnóstico Nota 2',
        );

        final dirtyNotifications = <bool>[];
        final tabKey = GlobalKey<NotaWorkspaceAnalysisTabState>();

        Widget wrapTab(NotaSapAnalise analise) {
          final theme = ThemeService.getThemeData(AppTheme.dark);
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: theme.copyWith(
              textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
            ),
            home: Scaffold(
              body: NotaWorkspaceAnalysisTab(
                key: tabKey,
                analiseInicial: analise,
                notaSapId: analise.notaSapId,
                nota: NotaSAP(
                  id: analise.notaSapId,
                  nota: analise.numeroNota ?? '',
                ),
                service: service,
                onDirtyChanged: dirtyNotifications.add,
              ),
            ),
          );
        }

        // Monta com Nota 1 (request nota-1 fica pendente no completer)
        await tester.pumpWidget(wrapTab(analise1));
        await tester.pump();
        expect(find.text('Diagnóstico Nota 1'), findsOneWidget);

        // Troca para Nota 2 antes da resposta da Nota 1
        await tester.pumpWidget(wrapTab(analise2));
        await tester.pumpAndSettle();

        expect(find.text('Diagnóstico Nota 2'), findsOneWidget);
        expect(tabKey.currentState?.isDirty, isFalse);
        expect(dirtyNotifications, isEmpty);
        expect(find.textContaining('Croqui_Subestacao.pdf'), findsAtLeastNWidgets(1));

        // Resposta atrasada da Nota 1 chega com erro -> deve ser descartada pela sequência
        completerNota1.completeError(Exception('late_nota1_error'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Croqui_Subestacao.pdf'), findsAtLeastNWidgets(1));
        expect(find.byKey(const Key('analysis_evidencias_retry_btn')), findsNothing);

        // Aciona erro ao atualizar versão -> exibe SnackBar amigável sem expor exceção bruta
        await tester.tap(find.text('Usar v2').first);
        await tester.pumpAndSettle();
        expect(
          find.text('Não foi possível atualizar a versão da evidência. Tente novamente.'),
          findsOneWidget,
        );
        expect(find.textContaining('secret_update_version_error'), findsNothing);

        // Força erro na recarga de evidências da Nota 3 e testa Retry + captura
        devolverErroNota2 = true;
        final analise2Atualizada = NotaSapAnalise(
          id: 'a-2b',
          notaSapId: 'nota-2',
          numeroNota: '000222',
          statusAnalise: NotaAnaliseStatus.concluida,
          diagnosticoPrevio: 'Diagnóstico Nota 2 Revisto',
        );
        await tester.pumpWidget(wrapTab(analise2Atualizada));
        await tester.pumpAndSettle();

        expect(
          find.text('Não foi possível carregar as evidências desta nota.'),
          findsOneWidget,
        );
        final retryBtn = find.byKey(const Key('analysis_evidencias_retry_btn'));
        expect(retryBtn, findsOneWidget);
        await capturarR3(tester, 'analise-evidencias-erro-retry-escuro', pasta: 'r31');

        // Agora recupera via botão Tentar novamente
        devolverErroNota2 = false;
        await tester.tap(retryBtn);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('analysis_evidencias_retry_btn')), findsNothing);
        expect(find.textContaining('Croqui_Subestacao.pdf'), findsAtLeastNWidgets(1));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
