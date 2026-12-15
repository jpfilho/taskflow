import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/models/nota_historico_tecnico.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/nota_sap_analise.dart';
import 'package:task2026/models/nota_sap_analise_evidencia.dart';
import 'package:task2026/models/nota_sap_grupo.dart';
import 'package:task2026/models/nota_sap_similaridade.dart';
import 'package:task2026/services/nota_historico_tecnico_service.dart';
import 'package:task2026/services/nota_sap_analise_service.dart';
import 'package:task2026/services/nota_sap_grupo_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/nota_analise_workspace.dart';
import 'package:task2026/widgets/nota_workspace/nota_similaridade_panel.dart';
import 'package:task2026/widgets/nota_workspace/nota_workspace_analysis_tab.dart';
import 'package:task2026/widgets/nota_workspace/nota_workspace_attachments_tab.dart';
import 'package:task2026/widgets/nota_workspace/nota_workspace_discussion_tab.dart';
import 'package:task2026/widgets/nota_workspace/nota_workspace_grupos_tab.dart';
import 'package:task2026/widgets/nota_workspace/nota_workspace_materials_tab.dart';
import 'package:task2026/widgets/nota_workspace/nota_workspace_overview_tab.dart';
import '../helpers/real_font_loader.dart';

/// Nota metodológica dos ensaios offline:
/// - `FakeViewPadding(bottom: 280)` simula exclusivamente a redução de altura útil
///   por `viewInsets` no Flutter Test; não substitui a validação de um teclado virtual
///   real do SO (IME, barra de sugestões e animações nativas de viewport).
/// - `TextScaler.linear(2.0)` e `TextScaler.linear(1.6)` exercitam escala tipográfica
///   mantendo a largura lógica da viewport; diferem do zoom de navegador, que altera
///   simultaneamente DPR/largura CSS e breakpoints de mídia.

class _OfflineRealtimeChannel extends Fake implements RealtimeChannel {}

class _EnvioComentarioFicticio {
  final String notaSapId;
  final String mensagem;
  final String? replyToId;

  const _EnvioComentarioFicticio({
    required this.notaSapId,
    required this.mensagem,
    this.replyToId,
  });
}

class _FakeAnaliseWorkspaceService extends Fake
    implements NotaSapAnaliseService {
  _FakeAnaliseWorkspaceService({
    this.iniciarSemComentarios = false,
    this.onComentarioRegistrado,
  });

  final bool iniciarSemComentarios;
  final void Function(NotaSapComentario comentario)? onComentarioRegistrado;

  final List<String> reads = [];
  final List<String> salvarAnaliseCalls = [];
  final List<_EnvioComentarioFicticio> envios = [];
  final Map<String, List<NotaSapComentario>> _comentariosPorNota = {};
  int _sequenciaComentario = 1;

  List<NotaSapComentario> _obterOuInicializarComentarios(String notaSapId) {
    return _comentariosPorNota.putIfAbsent(notaSapId, () {
      if (iniciarSemComentarios) return <NotaSapComentario>[];
      return <NotaSapComentario>[
        NotaSapComentario(
          id: 'comentario-$notaSapId',
          notaSapId: notaSapId,
          usuarioId: 'pessoa-ficticia',
          usuarioNome: 'Técnica fictícia',
          mensagem: 'Verificar antes de liberar a inspeção fictícia.',
          createdAt: DateTime(2026, 12, 12, 9, 0),
        ),
      ];
    });
  }

  @override
  Future<NotaSapAnalise?> buscarAnalise(String notaSapId) async {
    reads.add(notaSapId);
    return NotaSapAnalise(
      id: 'analise-$notaSapId',
      notaSapId: notaSapId,
      statusAnalise: NotaAnaliseStatus.emAnalise,
      diagnosticoPrevio: 'Inspeção fictícia de comando local',
      escopoDetalhado: 'Verificar seletividade e aperto no conjunto fictício.',
      observacoesPlanejamento: 'Programar inspeção fictícia com duas pessoas.',
      analistaNome: 'Pessoa analista fictícia',
      estimativaHoras: 5.5,
      updatedAt: DateTime(2026, 12, 12, 10, 30),
    );
  }

  @override
  Future<NotaSapAnalise> salvarAnalise(NotaSapAnalise analise) async {
    salvarAnaliseCalls.add(analise.notaSapId);
    throw StateError('O fluxo de consulta/fechamento não deve gravar análise.');
  }

  @override
  Future<List<NotaSapAnaliseEvidencia>> listarEvidenciasDaNota(
    String notaSapId,
  ) async =>
      const [];

  @override
  Future<List<NotaSapMaterial>> listarMateriais(String notaSapId) async => [
        NotaSapMaterial(
          id: 'material-$notaSapId',
          notaSapId: notaSapId,
          codigoSap: '0999901',
          descricao: 'Kit de inspeção fictício',
          quantidade: 5,
        ),
      ];

  @override
  Future<List<NotaSapAnexo>> listarAnexos(String notaSapId) async => [
        NotaSapAnexo(
          id: 'anexo-$notaSapId',
          notaSapId: notaSapId,
          nomeArquivo: 'protocolo-ficticio.pdf',
          caminhoArquivo: 'fixtures/protocolo-ficticio.pdf',
          tipoArquivo: NotaAnexoTipo.pdf,
          tamanhoBytes: 1024,
          legenda: 'Protocolo de vistoria fictício',
        ),
      ];

  @override
  Future<Map<String, List<NotaTipoVinculoEvidencia>>> buscarUsoDosAnexos(
    String notaSapId,
  ) async =>
      const {};

  @override
  Future<Map<String, List<NotaTipoVinculoEvidencia>>>
      buscarUsoDosAnexosHistoricos(String notaSapId) async => const {};

  @override
  Future<List<NotaSapComentario>> listarComentarios(String notaSapId) async {
    return List<NotaSapComentario>.from(
      _obterOuInicializarComentarios(notaSapId),
    );
  }

  @override
  Future<NotaSapComentario> adicionarComentario({
    required String notaSapId,
    required String usuarioId,
    String? usuarioNome,
    required String mensagem,
    NotaComentarioTipo tipo = NotaComentarioTipo.texto,
    String? replyToId,
  }) async {
    envios.add(
      _EnvioComentarioFicticio(
        notaSapId: notaSapId,
        mensagem: mensagem,
        replyToId: replyToId,
      ),
    );
    final novo = NotaSapComentario(
      id: 'comentario-enviado-${_sequenciaComentario++}',
      notaSapId: notaSapId,
      usuarioId: usuarioId,
      usuarioNome: usuarioNome ?? 'Analista fictícia',
      mensagem: mensagem,
      tipoMensagem: tipo,
      replyToId: replyToId,
      createdAt: DateTime(2026, 12, 12, 11, 15),
    );
    _obterOuInicializarComentarios(notaSapId).add(novo);
    onComentarioRegistrado?.call(novo);
    return novo;
  }

  @override
  RealtimeChannel assinarComentarios({
    required String notaSapId,
    required void Function(NotaSapComentario) onNovoComentario,
    void Function(NotaSapComentario)? onAtualizacao,
    void Function(String id)? onExclusao,
  }) =>
      _OfflineRealtimeChannel();

  @override
  void cancelarAssinaturaComentarios(String notaSapId) {}
}

class _FakeGrupoService extends Fake implements NotaSapGrupoService {
  @override
  Future<NotaSapGrupo?> buscarGrupoAtivoDaNota(String notaSapId) async => null;
}

class _FakeHistoricoItem extends Fake implements NotaHistoricoTecnicoItem {
  _FakeHistoricoItem(this._nota);

  final NotaSAP _nota;

  @override
  NotaSAP get notaSap => _nota;

  @override
  bool get detalhesCarregados => true;

  @override
  bool get ehSimilar => false;

  @override
  bool get ehMesmoEquipamento => true;

  @override
  double? get scoreSimilaridade => null;

  @override
  String get dataFormatada => '10/10/2026';

  @override
  bool get estaAberta => false;

  @override
  List<String> get motivosFisicos => const ['Mesmo equipamento'];

  @override
  int get totalAnexos => 0;

  @override
  bool get temAnalise => false;

  @override
  int get totalTasks => 0;

  @override
  NotaHistoricoCriterioFisico get criterioFisicoPrincipal =>
      NotaHistoricoCriterioFisico.mesmoEquipamento;

  @override
  NotaSapAnalise? get analise => null;

  @override
  List<NotaSapAnexo> get anexos => const [];

  @override
  List<TarefaHistoricaResumo> get tasks => const [];
}

class _FakeHistoricoResultado extends Fake
    implements NotaHistoricoTecnicoResultado {
  _FakeHistoricoResultado(this._itens);

  final List<NotaHistoricoTecnicoItem> _itens;

  @override
  bool get carregandoSimilares => false;

  @override
  bool get carregandoLocalAmplo => false;

  @override
  bool get estaVazio => _itens.isEmpty;

  @override
  List<NotaHistoricoTecnicoItem> get todosItensDeduplicados => _itens;

  @override
  List<NotaHistoricoTecnicoItem> get itensEquipamento => _itens;

  @override
  List<NotaHistoricoTecnicoItem> get itensEstrutura => const [];

  @override
  List<NotaHistoricoTecnicoItem> get itensLocal => const [];

  @override
  int get totalItens => _itens.length;

  @override
  int get totalEquipamento => _itens.length;

  @override
  int get totalEstrutura => 0;

  @override
  int get totalApenasSimilaridade => 0;

  @override
  int get totalLocal => 0;
}

class _FakeHistoricoService extends Fake
    implements NotaHistoricoTecnicoService {
  _FakeHistoricoService(this.itens);

  final List<NotaHistoricoTecnicoItem> itens;
  int carregarCalls = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #carregarHistoricoAtivoUtil) {
      carregarCalls++;
      return Future<NotaHistoricoTecnicoResultado>.value(
        _FakeHistoricoResultado(itens),
      );
    }
    return super.noSuchMethod(invocation);
  }
}

const List<(String, String, Type)> _kSeteAbas = [
  ('Visão Geral', 'visao-geral', NotaWorkspaceOverviewTab),
  ('Análise Técnica', 'analise', NotaWorkspaceAnalysisTab),
  ('Materiais', 'materiais', NotaWorkspaceMaterialsTab),
  ('Anexos', 'anexos', NotaWorkspaceAttachmentsTab),
  ('Discussão Técnica', 'discussao', NotaWorkspaceDiscussionTab),
  ('Similaridade & Histórico', 'historico', NotaSapSimilaridadePanel),
  ('Vínculo & Previsão', 'vinculo', NotaWorkspaceGruposTab),
];

List<NotaSAP> _criarDuasNotasFicticias() {
  return [
    NotaSAP(
      id: 'nota-ficticia-1',
      nota: '9000123456',
      tipo: 'NM',
      textPrioridade: 'Alta',
      statusSistema: 'MSPR ORDA',
      statusUsuario: 'ANLS',
      local: 'Subestação Fictícia Norte',
      sala: 'Sala de Relés 02',
      localInstalacao: 'BR-FICT-SE01-230KV-PATIO-DJ04',
      equipamento: 'EQP-FICT-230-004',
      criadoEm: DateTime(2026, 12, 1, 9, 30),
      descricao:
          'Inspeção preventiva de disjuntor fictício com verificação de comando local',
      detalhes: 'Observação fictícia da primeira nota para consulta offline.',
    ),
    NotaSAP(
      id: 'nota-ficticia-2',
      nota: '9000123457',
      tipo: 'NP',
      textPrioridade: 'Média',
      statusSistema: 'MSPN',
      statusUsuario: 'REGI',
      local: 'Subestação Fictícia Sul',
      sala: 'Sala de Controle 01',
      descricao: 'Verificação fictícia de chave seccionadora',
    ),
  ];
}

ResultadoSimilaridadeNotaSap _resultadoSimilaridadeVazio(NotaSAP referencia) {
  return ResultadoSimilaridadeNotaSap(
    notaReferencia: referencia,
    ocorrenciasSemelhantes: const [],
    todasOcorrencias: const [],
    historicoMesmoAtivo: const [],
    demandasAbertasRelacionadas: const [],
    calculadoEm: DateTime(2026, 12, 12, 18, 0),
  );
}

ResultadoSimilaridadeNotaSap _resultadoSimilaridadePreenchido(
  NotaSAP referencia,
) {
  final concluida = NotaSapSimilar(
    nota: NotaSAP(
      id: 'nota-concluida-compacto-1',
      nota: '10089950',
      tipo: 'NM',
      descricao:
          'Troca preventiva de vedação da bucha de alta tensão no conjunto fictício',
      equipamento: referencia.equipamento,
      localInstalacao: referencia.localInstalacao,
      statusSistema: 'MSEN',
      statusUsuario: 'CONC',
      criadoEm: DateTime(2026, 10, 5),
      encerramento: DateTime(2026, 10, 9),
    ),
    scoreTotal: 88,
    classificacao: TipoClassificacaoSimilaridade.ocorrenciaSemelhante,
    faixa: FaixaSimilaridade.alta,
    evidencias: const EvidenciaScore(
      pontosEquipamento: 40,
      pontosDescricao: 48,
      explicacoes: [
        'Mesmo equipamento (+40)',
        'Descrição técnica similar (+48)',
      ],
    ),
    horasSapConfirmadas: 6.5,
    totalAnexos: 2,
    analise: const NotaSapAnalise(
      notaSapId: 'nota-concluida-compacto-1',
      numeroNota: '10089950',
      diagnosticoPrevio: 'Vedação ressecada identificada em inspeção prévia.',
    ),
  );

  final demandaAberta = DemandaAbertaRelacionada(
    nota: NotaSAP(
      id: 'nota-demanda-compacto-1',
      nota: '10090004',
      tipo: 'NM',
      descricao:
          'Substituição preventiva de isolador com trinca no barramento fictício',
      equipamento: referencia.equipamento,
      localInstalacao: referencia.localInstalacao,
      statusSistema: 'MSPR ORDA',
      criadoEm: DateTime(2026, 12, 12),
    ),
    motivo: 'Mesmo equipamento com programação recomendada em janela conjunta',
    criteriosCoincidentes: const ['Mesmo equipamento', 'Mesmo vão operativo'],
  );

  return ResultadoSimilaridadeNotaSap(
    notaReferencia: referencia,
    ocorrenciasSemelhantes: [concluida],
    todasOcorrencias: [concluida],
    historicoMesmoAtivo: const [],
    demandasAbertasRelacionadas: [demandaAberta],
    calculadoEm: DateTime(2026, 12, 12, 18, 0),
  );
}

Future<void> _rolarOuterParaTopo(WidgetTester tester) async {
  final nested = find.byType(NestedScrollView);
  if (nested.evaluate().isNotEmpty) {
    final outer = tester.state<NestedScrollViewState>(nested).outerController;
    if (outer.hasClients && outer.offset != 0) {
      outer.jumpTo(0);
      await tester.pumpAndSettle();
    }
  }
}

Future<void> _rolarOuterParaFim(WidgetTester tester) async {
  final nested = find.byType(NestedScrollView);
  if (nested.evaluate().isNotEmpty) {
    final outer = tester.state<NestedScrollViewState>(nested).outerController;
    if (outer.hasClients &&
        outer.position.maxScrollExtent > 0 &&
        (outer.position.maxScrollExtent - outer.offset).abs() > 0.5) {
      outer.jumpTo(outer.position.maxScrollExtent);
      await tester.pumpAndSettle();
    }
  }
}

bool _temAncestral<T extends Widget>(Element element) {
  var found = false;
  element.visitAncestorElements((ancestor) {
    if (ancestor.widget is T) {
      found = true;
      return false;
    }
    return true;
  });
  return found;
}

Finder _textoNoCabecalhoPersistente(String texto) {
  return find.byElementPredicate(
    (element) {
      final widget = element.widget;
      return widget is Text &&
          widget.data == texto &&
          _temAncestral<SliverToBoxAdapter>(element) &&
          _temAncestral<NestedScrollView>(element) &&
          !_temAncestral<TabBarView>(element);
    },
  );
}

bool _ehScrollableDoTabBarView(ScrollableState scrollable) {
  if (scrollable.axisDirection != AxisDirection.left &&
      scrollable.axisDirection != AxisDirection.right) {
    return false;
  }
  var pertenceAoTabBarView = false;
  scrollable.context.visitAncestorElements((ancestor) {
    if (ancestor.widget is TabBarView) {
      pertenceAoTabBarView = true;
      return false;
    }
    if (ancestor.widget is Scrollable) {
      return false;
    }
    return true;
  });
  return pertenceAoTabBarView;
}

Future<void> _garantirVisivelSemTrocarAba(
  WidgetTester tester,
  Finder finder,
) async {
  expect(finder, findsOneWidget);
  if (finder.hitTestable().evaluate().length == 1) return;

  final targetElement = tester.element(finder);
  if (_temAncestral<TabBarView>(targetElement)) {
    await _rolarOuterParaFim(tester);
    if (finder.hitTestable().evaluate().length == 1) return;
    if (finder.evaluate().length != 1) return;
  }

  BuildContext currentContext = tester.element(finder);
  ScrollableState? scrollable = Scrollable.maybeOf(currentContext);
  while (scrollable != null) {
    if (!scrollable.mounted || !currentContext.mounted) break;
    final renderObject = currentContext.findRenderObject();
    if (renderObject != null &&
        renderObject.attached &&
        scrollable.position.hasViewportDimension &&
        !_ehScrollableDoTabBarView(scrollable)) {
      await scrollable.position.ensureVisible(
        renderObject,
        alignment: 0.5,
        duration: Duration.zero,
      );
      await tester.pumpAndSettle();
      if (finder.hitTestable().evaluate().length == 1) return;
    }
    if (!scrollable.mounted) break;
    currentContext = scrollable.context;
    scrollable = Scrollable.maybeOf(currentContext);
  }
}

Future<void> _tocarSeguro(WidgetTester tester, Finder finder) async {
  await _garantirVisivelSemTrocarAba(tester, finder);
  expect(finder.hitTestable(), findsOneWidget);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _selecionarAba(WidgetTester tester, String label) async {
  await _rolarOuterParaTopo(tester);
  final target = find.descendant(
    of: find.byType(TabBar),
    matching: find.text(label),
  );
  if (target.evaluate().isEmpty) {
    final tabBar = find.byType(TabBar);
    for (var i = 0; i < 4 && target.evaluate().isEmpty; i++) {
      await tester.drag(tabBar, const Offset(-220, 0));
      await tester.pumpAndSettle();
    }
  }
  expect(target, findsOneWidget);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  expect(target.hitTestable(), findsOneWidget);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _montarRotaRealWorkspace(
  WidgetTester tester, {
  required Size viewportSize,
  required double textScale,
  required List<NotaSAP> notas,
  required _FakeAnaliseWorkspaceService analiseService,
  List<String>? notasNavegadas,
  NotaSapGrupoService? grupoService,
  NotaHistoricoTecnicoService? historicoService,
  ResultadoSimilaridadeNotaSap? dadosSimilaridadeIniciais,
  int initialTab = 0,
}) async {
  await tester.runAsync(loadRealTestFonts);
  SharedPreferences.setMockInitialValues({});
  await ThemeService.saveTheme(AppTheme.light);

  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() async {
    tester.view.resetViewInsets();
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
  });

  final theme = ThemeService.getThemeData(AppTheme.light);

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => NotaAnaliseWorkspace.abrir(
              context,
              nota: notas.first,
              listaNotas: notas,
              service: analiseService,
              grupoService: grupoService,
              historicoService: historicoService,
              dadosSimilaridadeIniciais: dadosSimilaridadeIniciais,
              initialTab: initialTab,
              onNotaMudou: (nota) => notasNavegadas?.add(nota.id),
            ),
            child: const Text('Abrir detalhes da nota fictícia'),
          ),
        ),
      ),
    ),
  );

  await _tocarSeguro(tester, find.text('Abrir detalhes da nota fictícia'));
  expect(find.byType(NotaAnaliseWorkspace), findsOneWidget);
  expect(
    find.byType(Dialog),
    viewportSize.width >= 800 ? findsOneWidget : findsNothing,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Workspace Nota SAP — Altura compacta e fluxo real offline', () {
    testWidgets(
      '320×640 com TextScaler 2,0x (escala de texto, não zoom): 7 abas, comentário visível, envio/resposta com insets simulados de 280 px, contexto expansível, Similaridade → Vínculo sem overflow, navegação e fechar sem gravar',
      (tester) async {
        final notas = _criarDuasNotasFicticias();
        final selecionadas = <String>[];
        final callbacksRegistrados = <NotaSapComentario>[];
        final analiseService = _FakeAnaliseWorkspaceService(
          onComentarioRegistrado: callbacksRegistrados.add,
        );
        final layoutErrors = <String>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          final msg = details.exceptionAsString();
          if (msg.contains('RenderFlex overflowed')) {
            layoutErrors.add(msg.split('\n').first);
          } else {
            previousOnError?.call(details);
          }
        };

        try {
          await _montarRotaRealWorkspace(
            tester,
            viewportSize: const Size(320, 640),
            textScale: 2.0,
            notas: notas,
            analiseService: analiseService,
            notasNavegadas: selecionadas,
          );

          expect(analiseService.reads, ['nota-ficticia-1']);

          // Contexto da nota acessível por expansão em altura compacta
          final detalhesToggle = find.text('Detalhes da nota');
          expect(detalhesToggle, findsOneWidget);
          await _tocarSeguro(tester, detalhesToggle);
          expect(find.text('Sis: MSPR ORDA'), findsOneWidget);
          expect(find.text('Usu: ANLS'), findsOneWidget);
          final obsTexto = find.text(
            'Observação fictícia da primeira nota para consulta offline.',
          );
          final nestedState = tester.state<NestedScrollViewState>(
            find.byType(NestedScrollView),
          );
          final outerCtrl = nestedState.outerController;
          for (var i = 0; i < 8 && obsTexto.evaluate().isEmpty; i++) {
            final next = (outerCtrl.offset + 140).clamp(
              0.0,
              outerCtrl.position.maxScrollExtent,
            );
            outerCtrl.jumpTo(next);
            await tester.pumpAndSettle();
          }
          expect(obsTexto, findsOneWidget);
          final adicionarTag = _textoNoCabecalhoPersistente('Adicionar Tag');
          for (var i = 0; i < 8 && adicionarTag.evaluate().isEmpty; i++) {
            final next = (outerCtrl.offset + 140).clamp(
              0.0,
              outerCtrl.position.maxScrollExtent,
            );
            outerCtrl.jumpTo(next);
            await tester.pumpAndSettle();
          }
          expect(adicionarTag, findsOneWidget);
          await _rolarOuterParaTopo(tester);
          await _tocarSeguro(tester, find.text('Ocultar detalhes da nota'));
          expect(layoutErrors, isEmpty);

          // Percorre todas as sete abas na sequência oficial
          for (final (label, slug, pageType) in _kSeteAbas) {
            await _selecionarAba(tester, label);
            final page = find.byType(pageType);
            expect(page, findsOneWidget);

            if (slug == 'materiais') {
              expect(find.text('Kit de inspeção fictício'), findsOneWidget);
            } else if (slug == 'anexos') {
              expect(find.text('protocolo-ficticio.pdf'), findsOneWidget);
            } else if (slug == 'discussao') {
              // Comentário carregado já montado na área útil sem overflow
              final comentarioInicial = find.text(
                'Verificar antes de liberar a inspeção fictícia.',
              );
              expect(comentarioInicial, findsOneWidget);
              expect(layoutErrors, isEmpty);

              final composer = find.descendant(
                of: page,
                matching: find.byType(TextField),
              );
              final send = find.descendant(
                of: page,
                matching: find.byTooltip('Enviar'),
              );
              expect(composer, findsOneWidget);
              expect(composer.hitTestable(), findsOneWidget);

              // Simula 280 px de viewInsets (insets simulados != teclado real do SO)
              await tester.tap(composer);
              await tester.pumpAndSettle();
              await tester.enterText(
                composer,
                'Orientação fictícia com insets 280',
              );
              tester.view.viewInsets = const FakeViewPadding(bottom: 280);
              await tester.pumpAndSettle();

              expect(layoutErrors, isEmpty);
              expect(send.hitTestable(), findsOneWidget);
              final composerRect = tester.getRect(composer);
              final sendRect = tester.getRect(send);
              expect(composerRect.bottom, lessThanOrEqualTo(640 - 280 + 0.5));
              expect(sendRect.bottom, lessThanOrEqualTo(640 - 280 + 0.5));
              expect(sendRect.top, greaterThanOrEqualTo(0));

              // Envio por serviço/callback fictício com insets ativos
              await tester.tap(send);
              await tester.pumpAndSettle();
              expect(analiseService.envios.length, 1);
              expect(
                analiseService.envios.last.mensagem,
                'Orientação fictícia com insets 280',
              );
              expect(analiseService.envios.last.replyToId, isNull);
              expect(callbacksRegistrados.length, 1);
              expect(
                find.text('Orientação fictícia com insets 280'),
                findsOneWidget,
              );

              // Restaura insets e exercita resposta (reply) via serviço fictício
              tester.view.resetViewInsets();
              FocusManager.instance.primaryFocus?.unfocus();
              await tester.pumpAndSettle();

              final discussaoScrollable = find.descendant(
                of: page,
                matching: find.byType(Scrollable),
              );
              if (discussaoScrollable.evaluate().isNotEmpty) {
                final pos = tester
                    .state<ScrollableState>(discussaoScrollable.first)
                    .position;
                pos.jumpTo(0);
                await tester.pumpAndSettle();
              }

              final responderBtn = find.descendant(
                of: page,
                matching: find.byTooltip('Responder'),
              );
              await _tocarSeguro(tester, responderBtn.first);
              expect(find.text('Respondendo a Técnica fictícia'), findsOneWidget);
              await _garantirVisivelSemTrocarAba(tester, composer);
              expect(composer.hitTestable(), findsOneWidget);
              await tester.enterText(composer, 'Resposta técnica fictícia');
              await tester.pumpAndSettle();
              await _tocarSeguro(tester, send);

              expect(analiseService.envios.length, 2);
              expect(
                analiseService.envios.last.replyToId,
                'comentario-nota-ficticia-1',
              );
              expect(
                find.text('Resposta técnica fictícia'),
                findsOneWidget,
              );
            } else if (slug == 'historico') {
              expect(
                find.text('Histórico do Ativo (Notas Anteriores)'),
                findsOneWidget,
              );
              expect(
                find.text('Similaridade & Demandas Abertas'),
                findsOneWidget,
              );
            }
          }

          // Garante zero overflow especificamente na transição Similaridade → Vínculo
          expect(layoutErrors, isEmpty, reason: layoutErrors.join('\n'));

          // Navegação Próxima / Anterior
          await _rolarOuterParaTopo(tester);
          await _tocarSeguro(tester, find.byTooltip('Próxima Nota (Alt+→)'));
          expect(selecionadas, ['nota-ficticia-2']);
          expect(analiseService.reads.last, 'nota-ficticia-2');

          await _tocarSeguro(tester, find.byTooltip('Nota Anterior (Alt+←)'));
          expect(selecionadas, ['nota-ficticia-2', 'nota-ficticia-1']);
          expect(analiseService.reads.last, 'nota-ficticia-1');

          // Fechar sem gravar análise
          await _tocarSeguro(tester, find.byTooltip('Fechar'));
          expect(find.byType(NotaAnaliseWorkspace), findsNothing);
          expect(
            find.text('Abrir detalhes da nota fictícia').hitTestable(),
            findsOneWidget,
          );
          expect(analiseService.salvarAnaliseCalls, isEmpty);
          expect(layoutErrors, isEmpty, reason: layoutErrors.join('\n'));
        } finally {
          FlutterError.onError = previousOnError;
        }
      },
    );

    testWidgets(
      '390×844 com TextScaler 1,6x e insets simulados de 280 px preserva layout padrão, 7 abas, Discussão e transição Similaridade → Vínculo',
      (tester) async {
        final notas = _criarDuasNotasFicticias();
        final selecionadas = <String>[];
        final analiseService = _FakeAnaliseWorkspaceService();
        final layoutErrors = <String>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          final msg = details.exceptionAsString();
          if (msg.contains('RenderFlex overflowed')) {
            layoutErrors.add(msg.split('\n').first);
          } else {
            previousOnError?.call(details);
          }
        };

        try {
          await _montarRotaRealWorkspace(
            tester,
            viewportSize: const Size(390, 844),
            textScale: 1.6,
            notas: notas,
            analiseService: analiseService,
            notasNavegadas: selecionadas,
          );

          // Em 390×844 sem teclado, bloco persistente de observações permanece expandido
          final tituloObservacoesPersistente = _textoNoCabecalhoPersistente(
            'Descrição Detalhada / Observações SAP',
          );
          expect(tituloObservacoesPersistente, findsOneWidget);

          for (final (label, slug, pageType) in _kSeteAbas) {
            await _selecionarAba(tester, label);
            final page = find.byType(pageType);
            expect(page, findsOneWidget);

            if (slug == 'discussao') {
              expect(
                find.text('Verificar antes de liberar a inspeção fictícia.'),
                findsOneWidget,
              );
              final composer = find.descendant(
                of: page,
                matching: find.byType(TextField),
              );
              final send = find.descendant(
                of: page,
                matching: find.byTooltip('Enviar'),
              );
              await _garantirVisivelSemTrocarAba(tester, composer);
              expect(composer.hitTestable(), findsOneWidget);
              await tester.tap(composer);
              await tester.pumpAndSettle();
              await tester.enterText(composer, 'Rascunho 390 com insets 280');
              tester.view.viewInsets = const FakeViewPadding(bottom: 280);
              await tester.pumpAndSettle();

              expect(send.hitTestable(), findsOneWidget);
              expect(
                tester.getRect(send).bottom,
                lessThanOrEqualTo(844 - 280 + 0.5),
              );

              tester.view.resetViewInsets();
              FocusManager.instance.primaryFocus?.unfocus();
              await tester.pumpAndSettle();
            }
          }

          await _rolarOuterParaTopo(tester);
          await _tocarSeguro(tester, find.byTooltip('Próxima Nota (Alt+→)'));
          expect(selecionadas, ['nota-ficticia-2']);
          await _tocarSeguro(tester, find.byTooltip('Nota Anterior (Alt+←)'));
          expect(selecionadas, ['nota-ficticia-2', 'nota-ficticia-1']);

          await _tocarSeguro(tester, find.byTooltip('Fechar'));
          expect(find.byType(NotaAnaliseWorkspace), findsNothing);
          expect(analiseService.salvarAnaliseCalls, isEmpty);
          expect(layoutErrors, isEmpty, reason: layoutErrors.join('\n'));
        } finally {
          FlutterError.onError = previousOnError;
        }
      },
    );

    testWidgets(
      'Desktop 1440×900 com TextScaler 1,0x abre em Dialog, percorre 7 abas com histórico e resultados preenchidos, envia comentário fictício e fecha sem gravar',
      (tester) async {
        final notas = _criarDuasNotasFicticias();
        final selecionadas = <String>[];
        final analiseService = _FakeAnaliseWorkspaceService();
        final historicoPreenchido = _FakeHistoricoService([
          _FakeHistoricoItem(
            NotaSAP(
              id: 'nota-hist-desktop-1',
              nota: '8000991122',
              tipo: 'NM',
              descricao: 'Manutenção histórica fictícia no mesmo disjuntor',
              equipamento: notas.first.equipamento,
              statusSistema: 'MSEN',
              statusUsuario: 'CONC',
            ),
          ),
        ]);
        final grupoService = _FakeGrupoService();
        final dadosSim = _resultadoSimilaridadePreenchido(notas.first);
        final layoutErrors = <String>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          final msg = details.exceptionAsString();
          if (msg.contains('RenderFlex overflowed')) {
            layoutErrors.add(msg.split('\n').first);
          } else {
            previousOnError?.call(details);
          }
        };

        try {
          await _montarRotaRealWorkspace(
            tester,
            viewportSize: const Size(1440, 900),
            textScale: 1.0,
            notas: notas,
            analiseService: analiseService,
            notasNavegadas: selecionadas,
            grupoService: grupoService,
            historicoService: historicoPreenchido,
            dadosSimilaridadeIniciais: dadosSim,
          );

          expect(find.byType(Dialog), findsOneWidget);

          for (final (label, slug, pageType) in _kSeteAbas) {
            await _selecionarAba(tester, label);
            final page = find.byType(pageType);
            expect(page, findsOneWidget);

            if (slug == 'discussao') {
              expect(
                find.text('Verificar antes de liberar a inspeção fictícia.'),
                findsOneWidget,
              );
              final composer = find.descendant(
                of: page,
                matching: find.byType(TextField),
              );
              final send = find.descendant(
                of: page,
                matching: find.byTooltip('Enviar'),
              );
              await _garantirVisivelSemTrocarAba(tester, composer);
              expect(composer.hitTestable(), findsOneWidget);
              await tester.enterText(composer, 'Comentário desktop fictício');
              await tester.pumpAndSettle();
              await _tocarSeguro(tester, send);
              expect(find.text('Comentário desktop fictício'), findsOneWidget);
            } else if (slug == 'historico') {
              // Resultados preenchidos de similaridade
              expect(find.text('Nota 10090004'), findsOneWidget);
              // Alterna para Histórico do Ativo preenchido
              await _tocarSeguro(
                tester,
                find.text('Histórico do Ativo (Notas Anteriores)'),
              );
              expect(find.text('Nota SAP 8000991122'), findsOneWidget);
              expect(historicoPreenchido.carregarCalls, 1);
            }
          }

          await _tocarSeguro(tester, find.byTooltip('Próxima Nota (Alt+→)'));
          expect(selecionadas, ['nota-ficticia-2']);
          await _tocarSeguro(tester, find.byTooltip('Nota Anterior (Alt+←)'));
          expect(selecionadas, ['nota-ficticia-2', 'nota-ficticia-1']);

          await _tocarSeguro(tester, find.byTooltip('Fechar'));
          expect(find.byType(NotaAnaliseWorkspace), findsNothing);
          expect(analiseService.salvarAnaliseCalls, isEmpty);
          expect(layoutErrors, isEmpty, reason: layoutErrors.join('\n'));
        } finally {
          FlutterError.onError = previousOnError;
        }
      },
    );
  });

  group('Workspace Nota SAP — Estados vazio e preenchido em 320×640 / 2,0x', () {
    testWidgets(
      'Estado vazio de comentários, histórico e similaridade em 320×640/2,0x sem overflow e com envio do primeiro comentário',
      (tester) async {
        final notas = _criarDuasNotasFicticias();
        final analiseService = _FakeAnaliseWorkspaceService(
          iniciarSemComentarios: true,
        );
        final historicoVazio = _FakeHistoricoService(const []);
        final grupoService = _FakeGrupoService();
        final simVazia = _resultadoSimilaridadeVazio(notas.first);
        final layoutErrors = <String>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          final msg = details.exceptionAsString();
          if (msg.contains('RenderFlex overflowed')) {
            layoutErrors.add(msg.split('\n').first);
          } else {
            previousOnError?.call(details);
          }
        };

        try {
          await _montarRotaRealWorkspace(
            tester,
            viewportSize: const Size(320, 640),
            textScale: 2.0,
            notas: notas,
            analiseService: analiseService,
            grupoService: grupoService,
            historicoService: historicoVazio,
            dadosSimilaridadeIniciais: simVazia,
          );

          // Discussão vazia + envio do primeiro comentário com insets simulados de 280 px
          await _selecionarAba(tester, 'Discussão Técnica');
          expect(
            find.text('Nenhum comentário registrado ainda'),
            findsOneWidget,
          );
          final pageDiscussao = find.byType(NotaWorkspaceDiscussionTab);
          final composer = find.descendant(
            of: pageDiscussao,
            matching: find.byType(TextField),
          );
          final send = find.descendant(
            of: pageDiscussao,
            matching: find.byTooltip('Enviar'),
          );
          await _garantirVisivelSemTrocarAba(tester, composer);
          expect(composer.hitTestable(), findsOneWidget);
          await tester.tap(composer);
          await tester.pumpAndSettle();
          await tester.enterText(composer, 'Primeiro registro fictício');
          tester.view.viewInsets = const FakeViewPadding(bottom: 280);
          await tester.pumpAndSettle();
          expect(send.hitTestable(), findsOneWidget);
          expect(
            tester.getRect(send).bottom,
            lessThanOrEqualTo(640 - 280 + 0.5),
          );
          await tester.tap(send);
          await tester.pumpAndSettle();
          expect(find.text('Primeiro registro fictício'), findsOneWidget);

          tester.view.resetViewInsets();
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pumpAndSettle();

          // Similaridade vazia + Histórico vazio em 320×640/2,0x
          await _selecionarAba(tester, 'Similaridade & Histórico');
          expect(
            find.text('Similaridade & Demandas Abertas'),
            findsOneWidget,
          );
          expect(
            find.text('Histórico do Ativo (Notas Anteriores)'),
            findsOneWidget,
          );

          await _rolarOuterParaFim(tester);
          expect(
            find.text('Nenhuma ocorrência semelhante encontrada'),
            findsOneWidget,
          );

          // Alterna para o modo Histórico do Ativo (vazio)
          await _tocarSeguro(
            tester,
            find.text('Histórico do Ativo (Notas Anteriores)'),
          );
          expect(historicoVazio.carregarCalls, 1);
          expect(
            find.textContaining('Nenhum histórico de notas anteriores'),
            findsOneWidget,
          );

          // Transição Similaridade & Histórico → Vínculo & Previsão sem overflow
          await _selecionarAba(tester, 'Vínculo & Previsão');
          expect(find.byType(NotaWorkspaceGruposTab), findsOneWidget);
          expect(analiseService.salvarAnaliseCalls, isEmpty);
          expect(layoutErrors, isEmpty, reason: layoutErrors.join('\n'));
        } finally {
          FlutterError.onError = previousOnError;
        }
      },
    );

    testWidgets(
      'Resultados preenchidos de Similaridade em 320×640/2,0x permitem alcançar os dois modos, filtros e resultados e transitar para Vínculo & Previsão sem overflow',
      (tester) async {
        final notas = _criarDuasNotasFicticias();
        final analiseService = _FakeAnaliseWorkspaceService();
        final historicoVazio = _FakeHistoricoService(const []);
        final grupoService = _FakeGrupoService();
        final simPreenchida = _resultadoSimilaridadePreenchido(notas.first);
        final layoutErrors = <String>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          final msg = details.exceptionAsString();
          if (msg.contains('RenderFlex overflowed')) {
            layoutErrors.add(msg.split('\n').first);
          } else {
            previousOnError?.call(details);
          }
        };

        try {
          await _montarRotaRealWorkspace(
            tester,
            viewportSize: const Size(320, 640),
            textScale: 2.0,
            notas: notas,
            analiseService: analiseService,
            grupoService: grupoService,
            historicoService: historicoVazio,
            dadosSimilaridadeIniciais: simPreenchida,
          );

          await _selecionarAba(tester, 'Similaridade & Histórico');
          final panelFinder = find.byType(NotaSapSimilaridadePanel);
          expect(panelFinder, findsOneWidget);

          final modoHistorico = find.descendant(
            of: panelFinder,
            matching: find.text('Histórico do Ativo (Notas Anteriores)'),
          );
          final modoSimilaridade = find.descendant(
            of: panelFinder,
            matching: find.text('Similaridade & Demandas Abertas'),
          );
          final filtroNotasAbertas = find.descendant(
            of: panelFinder,
            matching: find.text('Notas Abertas'),
          );
          final filtroTodas = find.descendant(
            of: panelFinder,
            matching: find.text('Todas'),
          );
          final notaDemandaAberta = find.descendant(
            of: panelFinder,
            matching: find.text('Nota 10090004'),
          );
          final notaConcluidaSimilar = find.descendant(
            of: panelFinder,
            matching: find.text('Nota SAP 10089950'),
          );

          // Ambos os modos alcançáveis com texto 2,0x
          expect(modoHistorico, findsOneWidget);
          expect(modoSimilaridade, findsOneWidget);

          ScrollableState? obterScrollableVerticalDoPainel() {
            final scrollables = find.descendant(
              of: panelFinder,
              matching: find.byType(Scrollable),
            );
            for (final element in scrollables.evaluate()) {
              if (element is StatefulElement) {
                final state = element.state;
                if (state is ScrollableState &&
                    state.mounted &&
                    (state.axisDirection == AxisDirection.down ||
                        state.axisDirection == AxisDirection.up)) {
                  return state;
                }
              }
            }
            return null;
          }

          Future<void> rolarPainelParaTopo() async {
            await _rolarOuterParaFim(tester);
            final scrollable = obterScrollableVerticalDoPainel();
            if (scrollable != null && scrollable.mounted) {
              final pos = scrollable.position;
              if (pos.hasPixels &&
                  (pos.pixels - pos.minScrollExtent).abs() > 0.5) {
                pos.jumpTo(pos.minScrollExtent);
                await tester.pumpAndSettle();
              }
            }
            await _rolarOuterParaFim(tester);
          }

          Future<void> rolarAteEncontrarNoPainel(
            Finder alvo, {
            bool reiniciarDoTopo = false,
            bool garantirHitTestable = false,
          }) async {
            await _rolarOuterParaFim(tester);

            bool satisfeito() => garantirHitTestable
                ? alvo.hitTestable().evaluate().length == 1
                : alvo.evaluate().length == 1;

            Future<void> varrerParaBaixo() async {
              for (var i = 0; i < 50 && !satisfeito(); i++) {
                final scrollable = obterScrollableVerticalDoPainel();
                if (scrollable == null || !scrollable.mounted) break;
                final pos = scrollable.position;
                if (!pos.hasPixels || !pos.hasContentDimensions) break;
                final next = (pos.pixels + 120.0).clamp(
                  pos.minScrollExtent,
                  pos.maxScrollExtent,
                );
                if ((next - pos.pixels).abs() < 0.5) break;
                pos.jumpTo(next);
                await tester.pumpAndSettle();
              }
            }

            if (reiniciarDoTopo) {
              await rolarPainelParaTopo();
            }

            if (!satisfeito()) {
              await varrerParaBaixo();
            }

            if (!satisfeito() && !reiniciarDoTopo) {
              await rolarPainelParaTopo();
              await varrerParaBaixo();
            }

            expect(alvo, findsOneWidget);
            if (garantirHitTestable) {
              expect(alvo.hitTestable(), findsOneWidget);
            }
          }

          // Libera a área total da aba e rola até alcançar filtros e resultados
          await rolarAteEncontrarNoPainel(
            filtroNotasAbertas,
            garantirHitTestable: true,
          );
          await _tocarSeguro(tester, filtroNotasAbertas);
          await rolarAteEncontrarNoPainel(notaDemandaAberta);
          expect(find.text('Ocorrências Históricas Semelhantes'), findsNothing);

          await rolarAteEncontrarNoPainel(
            filtroTodas,
            reiniciarDoTopo: true,
            garantirHitTestable: true,
          );
          await _tocarSeguro(tester, filtroTodas);
          await rolarAteEncontrarNoPainel(notaConcluidaSimilar);

          // Retorna ao topo do painel, alterna para Histórico e volta para Similaridade
          await rolarAteEncontrarNoPainel(
            modoHistorico,
            reiniciarDoTopo: true,
            garantirHitTestable: true,
          );
          await _tocarSeguro(tester, modoHistorico);
          expect(
            find.descendant(
              of: panelFinder,
              matching: find.textContaining(
                'Nenhum histórico de notas anteriores',
              ),
            ),
            findsOneWidget,
          );
          await rolarAteEncontrarNoPainel(
            modoSimilaridade,
            reiniciarDoTopo: true,
            garantirHitTestable: true,
          );
          await _tocarSeguro(tester, modoSimilaridade);

          // Volta o NestedScrollView ao topo e transita Similaridade → Vínculo sem overflow
          await _selecionarAba(tester, 'Vínculo & Previsão');
          expect(find.byType(NotaWorkspaceGruposTab), findsOneWidget);
          expect(analiseService.salvarAnaliseCalls, isEmpty);
          expect(layoutErrors, isEmpty, reason: layoutErrors.join('\n'));
        } finally {
          FlutterError.onError = previousOnError;
        }
      },
    );
  });
}
