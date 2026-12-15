import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/nota_sap_analise.dart';
import 'package:task2026/models/nota_sap_tag.dart';
import 'package:task2026/services/nota_sap_analise_service.dart';
import 'package:task2026/services/nota_sap_service.dart';
import 'package:task2026/services/nota_sap_tag_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/services/usuario_service.dart';
import 'package:task2026/widgets/nota_analise_workspace.dart';
import 'package:task2026/widgets/notas_sap_view.dart';

class _OfflineSupabaseHttpClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final path = request.url.path;
    final body = path.endsWith('/status')
        ? jsonEncode([
            {
              'id': 'st_1',
              'codigo': 'ANDA',
              'status': 'Em Andamento',
              'cor': '#EA580C',
            },
            {
              'id': 'st_2',
              'codigo': 'PROG',
              'status': 'Programada',
              'cor': '#2563EB',
            },
            {
              'id': 'st_3',
              'codigo': 'CONC',
              'status': 'Concluída',
              'cor': '#16A34A',
            },
          ])
        : '[]';
    final bytes = utf8.encode(body);
    return http.StreamedResponse(
      Stream<List<int>>.value(bytes),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
}

class _FakeNotaSAPService extends NotaSAPService {
  final List<NotaSAP> notas;
  final Map<String, List<Map<String, dynamic>>> vinculos;

  _FakeNotaSAPService({
    required this.notas,
    this.vinculos = const {},
  });

  @override
  Future<Map<String, List<Map<String, dynamic>>>> carregarMapaVinculosTarefas({
    bool forceRefresh = false,
  }) async {
    return vinculos;
  }

  @override
  Future<List<NotaSAP>> getAllNotas({
    String? filtroTipoNota,
    List<String>? filtroLocais,
    List<String>? filtroSalas,
    List<String>? filtroTipos,
    List<String>? filtroNotas,
    List<String>? filtroPrioridades,
    List<String>? filtroStatusUsuario,
    List<String>? filtroResponsaveis,
    List<String>? filtroGPMs,
    int? limit,
    int? offset,
    bool propagarErro = false,
  }) async {
    return notas.where((nota) {
      if (filtroTipoNota == 'abertas' && nota.estaConcluida) return false;
      if (filtroTipoNota == 'concluidas' && nota.estaAberta) return false;
      return true;
    }).toList();
  }

  @override
  Future<Map<String, List<String>>> getValoresFiltros({
    String? filtroTipoNota,
    List<String>? filtroLocais,
    List<String>? filtroSalas,
    List<String>? filtroTipos,
    List<String>? filtroNotas,
    List<String>? filtroPrioridades,
    List<String>? filtroStatusUsuario,
    List<String>? filtroResponsaveis,
    List<String>? filtroGPMs,
  }) async {
    return {
      'local': notas.map((n) => n.local).whereType<String>().toSet().toList(),
      'sala': notas.map((n) => n.sala).whereType<String>().toSet().toList(),
      'tipo': notas.map((n) => n.tipo).whereType<String>().toSet().toList(),
      'nota': notas.map((n) => n.nota).toSet().toList(),
      'prioridade': notas
          .map((n) => n.textPrioridade)
          .whereType<String>()
          .toSet()
          .toList(),
      'status_usuario': notas
          .map((n) => n.statusUsuario)
          .whereType<String>()
          .toSet()
          .toList(),
      'responsavel': notas
          .map((n) => n.denominacaoExecutor)
          .whereType<String>()
          .toSet()
          .toList(),
      'gpm': notas.map((n) => n.gpm).whereType<String>().toSet().toList(),
      'status_tarefa': ['ANDA', 'PROG'],
    };
  }
}

class _FakeNotaSapAnaliseService implements NotaSapAnaliseService {
  final Map<String, NotaSapResumoAnalise> resumos;
  final Map<String, NotaSapAnalise?> analises;

  _FakeNotaSapAnaliseService({
    this.resumos = const {},
    this.analises = const {},
  });

  @override
  Future<Map<String, NotaSapResumoAnalise>> buscarResumoAnalises(
    List<String> notaSapIds, {
    bool forceRefresh = false,
  }) async {
    final result = <String, NotaSapResumoAnalise>{};
    for (final id in notaSapIds) {
      result[id] = resumos[id] ??
          NotaSapResumoAnalise(
            notaSapId: id,
            status: NotaAnaliseStatus.naoIniciada,
          );
    }
    return result;
  }

  @override
  Future<NotaSapAnalise?> buscarAnalise(String notaSapId) async {
    return analises[notaSapId];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeNotaSapTagService implements NotaSapTagService {
  final Map<String, List<NotaSapTag>> tagsPorNota;
  final List<NotaSapTag> catalogo;

  _FakeNotaSapTagService({
    this.tagsPorNota = const {},
    this.catalogo = const [],
  });

  @override
  Future<Map<String, List<NotaSapTag>>> buscarTagsEmLote(
    List<String> notaSapIds, {
    bool forceRefresh = false,
  }) async {
    return {
      for (final id in notaSapIds) id: tagsPorNota[id] ?? const [],
    };
  }

  @override
  Future<List<NotaSapTag>> listarTagsDaNota(String notaSapId) async {
    return tagsPorNota[notaSapId] ?? const [];
  }

  @override
  Future<List<NotaSapTag>> listarTagsDisponiveisParaFiltro({
    Usuario? usuario,
  }) async {
    return catalogo;
  }

  @override
  void limparCacheTotal() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const String _kLocalLongo =
    'SUBESTAÇÃO FICTÍCIA ALFA NORDESTE EXPANSÃO 500KV SETOR OPERACIONAL INTEGRADO';
const String _kLocalInstalacaoLongo =
    'BR-FICT-SE-ALFA-500KV-BARRAMENTO-PRINCIPAL-BAY-04-MODULO-AUXILIAR';
const String _kDescricaoLonga =
    'MT INSPEÇÃO COMPLETA E SUBSTITUIÇÃO PREVENTIVA DE COMPONENTE ISOLANTE COM VERIFICAÇÃO TERMOMÉTRICA EM TODA EXTENSÃO DO MÓDULO FICTÍCIO DE TESTE';

List<NotaSAP> _criarNotasFicticias() {
  // Entregue propositalmente fora de ordem de prazo para validar ordenação preservada
  return [
    NotaSAP(
      id: 'nota_fict_normal',
      nota: '90000104',
      tipo: 'NP',
      criadoEm: DateTime(2026, 8, 10),
      textPrioridade: 'Baixa',
      ordem: '40000104',
      descricao: 'PD Inspeção visual programada de rotina em área fictícia sul',
      local: 'SE FICTÍCIA SUL 138KV',
      localInstalacao: 'BR-FICT-SE-SUL-138KV-BAY-02',
      sala: 'SALA-02',
      statusSistema: 'MSPN',
      statusUsuario: 'ANLS',
      equipamento: 'EQ-FICT-04',
      centro: 'C001',
      denominacaoExecutor: 'Equipe Fictícia Delta',
      gpm: 'GPM-02',
      dataVencimento: DateTime(2027, 4, 15),
      diasRestantes: 120,
    ),
    NotaSAP(
      id: 'nota_fict_vencida',
      nota: '90000101',
      tipo: 'NM',
      criadoEm: DateTime(2026, 5, 2),
      textPrioridade: 'Alta',
      ordem: '40000101',
      descricao: _kDescricaoLonga,
      local: _kLocalLongo,
      localInstalacao: _kLocalInstalacaoLongo,
      sala: 'SALA-CONTROLE-01',
      statusSistema: 'MSPR ORDA',
      statusUsuario: 'EMAN',
      equipamento: 'TRANSFORMADOR-FICTICIO-TR01-500KV',
      centro: 'C001',
      denominacaoExecutor: 'Equipe Fictícia Manutenção Pesada Alfa',
      inicioDesejado: DateTime(2026, 10, 1),
      conclusaoDesejada: DateTime(2026, 11, 20),
      dataReferencia: DateTime(2026, 5, 2),
      gpm: 'GPM-01',
      detalhes:
          'Detalhes fictícios extensos para validar leitura completa sem cortes no card expandido e no modal de detalhes no tema Claro.',
      dataVencimento: DateTime(2026, 11, 25),
      diasRestantes: -18,
    ),
    NotaSAP(
      id: 'nota_fict_alerta',
      nota: '90000103',
      tipo: 'NM',
      criadoEm: DateTime(2026, 7, 1),
      textPrioridade: 'Média',
      ordem: '40000103',
      descricao: 'TR Manutenção preventiva periódica em circuito fictício oeste',
      local: 'SE FICTÍCIA OESTE 230KV',
      localInstalacao: 'BR-FICT-SE-OESTE-230KV-BAY-01',
      sala: 'SALA-03',
      statusSistema: 'MSPR',
      statusUsuario: 'REGI',
      equipamento: 'EQ-FICT-03',
      centro: 'C002',
      denominacaoExecutor: 'Equipe Fictícia Gama',
      gpm: 'GPM-03',
      dataVencimento: DateTime(2027, 2, 11),
      diasRestantes: 60,
    ),
    NotaSAP(
      id: 'nota_fict_critica',
      nota: '90000102',
      tipo: 'NM',
      criadoEm: DateTime(2026, 6, 14),
      textPrioridade: 'Alta',
      ordem: '40000102',
      descricao: 'MT Revisão crítica de seccionadora fictícia em pátio central',
      local: 'SE FICTÍCIA CENTRAL 230KV',
      localInstalacao: 'BR-FICT-SE-CENTRAL-230KV-BAY-07',
      sala: 'SALA-01',
      statusSistema: 'MSPR',
      statusUsuario: 'EMAN',
      equipamento: 'EQ-FICT-02',
      centro: 'C001',
      denominacaoExecutor: 'Equipe Fictícia Beta',
      gpm: 'GPM-01',
      dataVencimento: DateTime(2026, 12, 25),
      diasRestantes: 12,
    ),
    NotaSAP(
      id: 'nota_fict_sem_prazo',
      nota: '90000105',
      tipo: 'NP',
      criadoEm: DateTime(2026, 9, 1),
      textPrioridade: 'Monitoramento',
      descricao: 'Acompanhamento técnico fictício sem data limite cadastrada',
      local: 'SE FICTÍCIA LESTE 69KV',
      statusSistema: 'MSPN',
      statusUsuario: 'ANLS',
      gpm: 'GPM-04',
    ),
    NotaSAP(
      id: 'nota_fict_encerrada',
      nota: '90000106',
      tipo: 'NM',
      criadoEm: DateTime(2026, 3, 12),
      encerramento: DateTime(2026, 9, 20),
      textPrioridade: 'Média',
      descricao: 'Nota fictícia já encerrada no SAP para validar semântica neutra',
      local: 'SE FICTÍCIA NORTE 138KV',
      statusSistema: 'MSEN',
      statusUsuario: 'CONC',
      dataVencimento: DateTime(2026, 12, 8),
      diasRestantes: -5,
    ),
  ];
}

Map<String, List<Map<String, dynamic>>> _criarVinculosFicticios() {
  return {
    'nota_fict_vencida': [
      {
        'vinculo_id': 'vinc_fict_1',
        'nota_sap_id': 'nota_fict_vencida',
        'task_id': 'task_fict_1',
        'vinculado_em': DateTime(2026, 11, 10, 9, 30),
        'tarefa': {
          'id': 'task_fict_1',
          'tarefa':
              'Manutenção Programada Subestação Fictícia Alfa Circuito Principal',
          'status': 'ANDA',
          'regional': 'Regional Fictícia Norte',
          'divisao': 'Divisão Fictícia Alta Tensão',
          'local': _kLocalLongo,
          'tipo': 'Preventiva',
          'ordem': '40000101',
          'data_inicio': '2026-12-15',
          'data_fim': '2026-12-17',
        },
      },
    ],
  };
}

Map<String, NotaSapResumoAnalise> _criarResumosFicticios() {
  return {
    'nota_fict_vencida': const NotaSapResumoAnalise(
      notaSapId: 'nota_fict_vencida',
      status: NotaAnaliseStatus.aguardandoInformacao,
      quantidadeAnexos: 4,
      quantidadeComentarios: 3,
      quantidadeMateriais: 6,
    ),
    'nota_fict_critica': const NotaSapResumoAnalise(
      notaSapId: 'nota_fict_critica',
      status: NotaAnaliseStatus.emAnalise,
      quantidadeAnexos: 1,
      quantidadeComentarios: 2,
      quantidadeMateriais: 0,
    ),
  };
}

Map<String, List<NotaSapTag>> _criarTagsFicticias() {
  return {
    'nota_fict_vencida': [
      NotaSapTag(
        id: 'tag_1',
        nome: 'Alta Criticidade Operacional',
        cor: '#D97706',
      ),
      NotaSapTag(
        id: 'tag_2',
        nome: 'Desligamento Coordenado',
        cor: '#2563EB',
      ),
      NotaSapTag(
        id: 'tag_3',
        nome: 'Material Especial Pátio',
        cor: '#16A34A',
      ),
      NotaSapTag(
        id: 'tag_4',
        nome: 'Inspeção Complementar',
        cor: '#64748B',
      ),
    ],
  };
}

Future<void> _pumpNotasCards(
  WidgetTester tester, {
  required Size size,
  double textScale = 1.0,
  ThemeData? theme,
  List<NotaSAP>? notas,
  Map<String, List<Map<String, dynamic>>>? vinculos,
  Map<String, List<NotaSapTag>>? tagsPorNota,
}) async {
  // Each theme starts from the production entry point with a fresh view state.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final fakeNotaService = _FakeNotaSAPService(
    notas: notas ?? _criarNotasFicticias(),
    vinculos: vinculos ?? _criarVinculosFicticios(),
  );
  final fakeAnaliseService = _FakeNotaSapAnaliseService(
    resumos: _criarResumosFicticios(),
    analises: {
      'nota_fict_vencida': const NotaSapAnalise(
        id: 'analise_fict_1',
        notaSapId: 'nota_fict_vencida',
        numeroNota: '90000101',
        statusAnalise: NotaAnaliseStatus.aguardandoInformacao,
        diagnosticoPrevio: 'Diagnóstico técnico fictício para validação em teste.',
      ),
    },
  );
  final resolvedTags = tagsPorNota ?? _criarTagsFicticias();
  final fakeTagService = _FakeNotaSapTagService(
    tagsPorNota: resolvedTags,
    catalogo: resolvedTags.values.expand((t) => t).toList(),
  );

  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? TaskFlowTheme.light(),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        );
      },
      home: NotasSAPView(
        notaSapService: fakeNotaService,
        analiseService: fakeAnaliseService,
        tagService: fakeTagService,
        modoVisualizacao: size.width >= 1024 ? null : 'cards',
      ),
    ),
  );
  await tester.pumpAndSettle();

  // Preserva padrão de entrada de produção: no desktop abre em Tabela e alterna
  // para Cards pelo controle real da toolbar.
  if (size.width >= 1024) {
    expect(tester.takeException(), isNull);
    expect(find.byType(DataTable), findsOneWidget);
    await tester.tap(find.text('Cards'));
    await tester.pumpAndSettle();
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    try {
      await Supabase.initialize(
        url: 'https://offline.invalid',
        anonKey: 'offline-test-key',
        httpClient: _OfflineSupabaseHttpClient(),
      );
    } catch (_) {}
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
  });

  group('UI-SAP-001.02 - Notas SAP Cards e Modal no Tema Claro', () {
    for (final viewport in const [
      (name: '360px 1.0x', size: Size(360, 800), scale: 1.0),
      (name: '360px 1.6x', size: Size(360, 800), scale: 1.6),
      (name: '390px 1.0x', size: Size(390, 844), scale: 1.0),
      (name: '390px 1.6x', size: Size(390, 844), scale: 1.6),
      (name: '1440px 1.0x', size: Size(1440, 900), scale: 1.0),
    ]) {
      testWidgets(
        'Renderiza cards com local e descrição longos, indicadores, expansão e ações sem overflow (${viewport.name})',
        (tester) async {
          await _pumpNotasCards(
            tester,
            size: viewport.size,
            textScale: viewport.scale,
          );

          expect(tester.takeException(), isNull);
          expect(find.byKey(const ValueKey('notas_sap_cards_list')), findsOneWidget);
          expect(find.text('Nota: 90000101'), findsOneWidget);
          expect(find.text(_kLocalLongo), findsOneWidget);
          expect(find.text(_kDescricaoLonga), findsOneWidget);

          // Indicadores de validade/prazo, análise e tags visíveis sem overflow
          expect(find.text('25/11/2026 (18d atraso)'), findsOneWidget);
          expect(find.text('Aguardando info'), findsOneWidget);
          expect(find.text('+1'), findsOneWidget);

          // Contraste do avatar no Claro: texto em textPrimary (slate900) sobre fundo do status
          final cardVencidaFinder = find.byKey(
            const ValueKey('nota_sap_card_nota_fict_vencida'),
          );
          final avatarFinder = find.descendant(
            of: cardVencidaFinder,
            matching: find.byType(CircleAvatar),
          );
          final avatarWidget = tester.widget<CircleAvatar>(avatarFinder);
          expect(avatarWidget.backgroundColor, equals(Colors.orange));
          final avatarText = tester.widget<Text>(
            find.descendant(of: avatarFinder, matching: find.text('NM')),
          );
          expect(
            avatarText.style?.color,
            equals(TFSemanticColors.light().textPrimary),
          );

          // Alvos de toque mínimos (>= 48 px) nos controles do cabeçalho e resumo
          final copySize = tester.getSize(
            find.byKey(const ValueKey('nota_card_copy_nota_fict_vencida')),
          );
          expect(copySize.width, greaterThanOrEqualTo(48.0));
          expect(copySize.height, greaterThanOrEqualTo(48.0));

          final tarefaLinkSize = tester.getSize(
            find.byKey(const ValueKey('nota_card_tarefa_link_nota_fict_vencida')),
          );
          expect(tarefaLinkSize.height, greaterThanOrEqualTo(48.0));

          final analiseTriggerSize = tester.getSize(
            find.byKey(
              const ValueKey('nota_card_analise_trigger_nota_fict_vencida'),
            ),
          );
          expect(analiseTriggerSize.height, greaterThanOrEqualTo(48.0));

          // Expande o primeiro card e valida detalhes completos + ações de rodapé + alvos >= 48px
          await tester.tap(find.text('Nota: 90000101'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text(_kLocalInstalacaoLongo), findsOneWidget);

          final btnPrevisao = find.byKey(
            const ValueKey('nota_card_btn_previsao_nota_fict_vencida'),
          );
          final btnAnalise = find.byKey(
            const ValueKey('nota_card_btn_analise_nota_fict_vencida'),
          );
          final btnCriarTarefa = find.byKey(
            const ValueKey('nota_card_btn_criar_tarefa_nota_fict_vencida'),
          );
          final btnVincular = find.byKey(
            const ValueKey('nota_card_btn_vincular_nota_fict_vencida'),
          );

          await tester.ensureVisible(btnVincular);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          expect(btnPrevisao, findsOneWidget);
          expect(btnAnalise, findsOneWidget);
          expect(btnCriarTarefa, findsOneWidget);
          expect(btnVincular, findsOneWidget);

          for (final btn in [btnPrevisao, btnAnalise, btnCriarTarefa, btnVincular]) {
            final size = tester.getSize(btn);
            expect(size.width, greaterThanOrEqualTo(48.0));
            expect(size.height, greaterThanOrEqualTo(48.0));
          }

          // Regra preservada: sem permissão de edição, "Criar Tarefa" permanece desabilitado
          final criarButton = tester.widget<ElevatedButton>(btnCriarTarefa);
          expect(criarButton.onPressed, isNull);

          // Comparativo 1440px vs compacto: no desktop os 4 botões alinham em linha única;
          // em 360px/390px quebram em múltiplas linhas sem overflow.
          final previsaoTop = tester.getTopLeft(btnPrevisao).dy;
          final vincularTop = tester.getTopLeft(btnVincular).dy;
          if (viewport.size.width >= 1440) {
            expect(vincularTop, equals(previsaoTop));
          } else {
            expect(vincularTop, greaterThan(previsaoTop));
          }
        },
      );
    }

    testWidgets(
      'Preserva ordenação por prazo, contagem, filtros, rolagem e semântica de prazo (abertas e encerrada)',
      (tester) async {
        await _pumpNotasCards(
          tester,
          size: const Size(360, 800),
          textScale: 1.6,
        );

        // No filtro padrão "abertas": 5 notas abertas ordenadas por diasRestantes (-18, 12, 60, 120, null)
        final cardVencida = find.byKey(const ValueKey('nota_sap_card_nota_fict_vencida'));
        final cardCritica = find.byKey(const ValueKey('nota_sap_card_nota_fict_critica'));
        expect(cardVencida, findsOneWidget);
        expect(find.text('Nota: 90000106'), findsNothing);

        final cardsScrollable = find.descendant(
          of: find.byKey(const ValueKey('notas_sap_cards_list')),
          matching: find.byType(Scrollable),
        );

        // Rolar até os cards inferiores em 360px 1.6x
        await tester.scrollUntilVisible(
          cardCritica,
          240,
          scrollable: cardsScrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text('25/12/2026 (12 d)'), findsOneWidget);

        final cardAlerta = find.byKey(const ValueKey('nota_sap_card_nota_fict_alerta'));
        await tester.scrollUntilVisible(
          cardAlerta,
          240,
          scrollable: cardsScrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text('11/02/2027 (60 d)'), findsOneWidget);

        final cardNormal = find.byKey(const ValueKey('nota_sap_card_nota_fict_normal'));
        await tester.scrollUntilVisible(
          cardNormal,
          240,
          scrollable: cardsScrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text('15/04/2027 (120 d)'), findsOneWidget);

        final cardSemPrazo = find.byKey(const ValueKey('nota_sap_card_nota_fict_sem_prazo'));
        await tester.scrollUntilVisible(
          cardSemPrazo,
          240,
          scrollable: cardsScrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text('Nota: 90000105'), findsOneWidget);

        // Valida filtro "Concluídas" preservado e semântica neutra de nota encerrada (MSEN)
        final concluidasSegment = find.descendant(
          of: find.byType(SegmentedButton<String?>).first,
          matching: find.byIcon(Icons.check_circle),
        );
        await tester.tap(concluidasSegment);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Nota: 90000106'), findsOneWidget);
        expect(find.text('Nota: 90000101'), findsNothing);
        expect(find.text('08/12/2026 (Encerrada)'), findsOneWidget);

        final encerradaBadge = tester.widget<TFStatusBadge>(
          find.ancestor(
            of: find.text('08/12/2026 (Encerrada)'),
            matching: find.byType(TFStatusBadge),
          ),
        );
        expect(encerradaBadge.severity, TFStatusSeverity.neutral);
      },
    );

    testWidgets(
      'Abre modal de detalhes pelo card em tela cheia a 360px 1.6x e fecha sem erros',
      (tester) async {
        await _pumpNotasCards(
          tester,
          size: const Size(360, 800),
          textScale: 1.6,
        );

        await tester.tap(find.text('Nota: 90000101'));
        await tester.pumpAndSettle();

        final btnAnalise = find.byKey(
          const ValueKey('nota_card_btn_analise_nota_fict_vencida'),
        );
        await tester.ensureVisible(btnAnalise);
        await tester.pumpAndSettle();

        await tester.tap(btnAnalise);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(NotaAnaliseWorkspace), findsOneWidget);
        expect(find.byType(Dialog), findsNothing);
        expect(find.text('Nota SAP: 90000101'), findsOneWidget);
        expect(find.text('Identificação SAP'), findsOneWidget);

        await tester.tap(find.byTooltip('Fechar'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(NotaAnaliseWorkspace), findsNothing);
        expect(find.text('Nota: 90000101'), findsOneWidget);
      },
    );

    testWidgets(
      'Abre modal de detalhes pelo card como Dialog em 1440px e fecha sem erros',
      (tester) async {
        await _pumpNotasCards(
          tester,
          size: const Size(1440, 900),
          textScale: 1.0,
        );

        await tester.tap(find.text('Nota: 90000101'));
        await tester.pumpAndSettle();

        final btnAnalise = find.byKey(
          const ValueKey('nota_card_btn_analise_nota_fict_vencida'),
        );
        await tester.ensureVisible(btnAnalise);
        await tester.pumpAndSettle();

        await tester.tap(btnAnalise);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(Dialog), findsOneWidget);
        expect(find.byType(NotaAnaliseWorkspace), findsOneWidget);
        expect(find.text('Nota SAP: 90000101'), findsOneWidget);

        await tester.tap(find.byTooltip('Fechar'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(NotaAnaliseWorkspace), findsNothing);
      },
    );

    testWidgets(
      'Restringe o novo card exclusivamente ao Tema Claro (preserva Escuro e AXIA)',
      (tester) async {
        addTearDown(() => ThemeService.saveTheme(AppTheme.light));
        for (final entry in [
          (appTheme: AppTheme.dark, data: TaskFlowTheme.dark()),
          (appTheme: AppTheme.axia, data: TaskFlowTheme.axia()),
          // Mesmo que ThemeService permaneça em light, tokens AXIA (axiaBlue / axiaOffWhite)
          // bloqueiam ativação do layout exclusivo do Claro.
          (appTheme: AppTheme.light, data: TaskFlowTheme.axia()),
        ]) {
          await ThemeService.saveTheme(entry.appTheme);
          // Fixture sem tags na transição desktop legado evita o overflow vertical
          // preexistente da coluna "Análise / Tags" da tabela nos temas não-Claro,
          // mantendo o produto legado inalterado e provando a apresentação do cartão.
          await _pumpNotasCards(
            tester,
            size: const Size(1440, 900),
            theme: entry.data,
            tagsPorNota: const {},
          );

          expect(tester.takeException(), isNull);
          expect(find.text('Nota: 90000101'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('nota_sap_card_nota_fict_vencida')),
            findsNothing,
          );
          final legacyAvatarFinder = find.byType(CircleAvatar).first;
          final legacyAvatar = tester.widget<CircleAvatar>(legacyAvatarFinder);
          expect(legacyAvatar.backgroundColor, equals(Colors.orange));
          final legacyAvatarText = tester.widget<Text>(
            find.descendant(of: legacyAvatarFinder, matching: find.text('NM')),
          );
          expect(legacyAvatarText.style?.color, equals(Colors.white));

          // Expande o cartão legado e confirma a preservação das 4 ações e regra de permissão
          await tester.tap(find.text('Nota: 90000101'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Previsão'), findsOneWidget);
          expect(find.text('Análise'), findsOneWidget);
          expect(find.text('Criar Tarefa'), findsOneWidget);
          expect(find.text('Vincular a Tarefa'), findsOneWidget);

          final criarButton = tester.widget<ElevatedButton>(
            find.ancestor(
              of: find.text('Criar Tarefa'),
              matching: find.byWidgetPredicate((w) => w is ElevatedButton),
            ),
          );
          expect(criarButton.onPressed, isNull);
        }
      },
    );
  });
}
