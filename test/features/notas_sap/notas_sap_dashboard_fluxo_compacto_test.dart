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
import 'package:task2026/services/screen_filter_cache_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/services/usuario_service.dart';
import 'package:task2026/widgets/dashboard/notas_sap_analise_dashboard_section.dart';
import 'package:task2026/widgets/notas_sap_dashboard_view.dart';
import 'package:task2026/widgets/notas_sap_view.dart';
import '../../helpers/real_font_loader.dart';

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
      if (filtroLocais != null &&
          filtroLocais.isNotEmpty &&
          !filtroLocais.contains(nota.local)) {
        return false;
      }
      if (filtroResponsaveis != null &&
          filtroResponsaveis.isNotEmpty &&
          !filtroResponsaveis.contains(nota.denominacaoExecutor)) {
        return false;
      }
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
      centroTrabalhoResponsavel: 'CT-PATIO-BETA',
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
      centroTrabalhoResponsavel: 'CT-SUBESTACAO-ALFA',
      denominacaoExecutor: 'Equipe Fictícia Manutenção Pesada Alfa',
      inicioDesejado: DateTime(2026, 10, 1),
      conclusaoDesejada: DateTime(2026, 11, 20),
      dataReferencia: DateTime(2026, 5, 2),
      gpm: 'GPM-01',
      detalhes:
          'Detalhes fictícios extensos para validar leitura completa sem cortes no fluxo dashboard para tabela.',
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
      centroTrabalhoResponsavel: 'CT-SUBESTACAO-ALFA',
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
      centroTrabalhoResponsavel: 'CT-PATIO-BETA',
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
      descricao: 'Nota fictícia já encerrada no SAP para validar filtro abertas',
      local: 'SE FICTÍCIA NORTE 138KV',
      statusSistema: 'MSEN',
      statusUsuario: 'CONC',
      centroTrabalhoResponsavel: 'CT-ENCERRADA',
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
    ],
  };
}

ThemeData _realFontTheme([AppTheme appTheme = AppTheme.light]) {
  final base = TaskFlowTheme.getThemeData(appTheme);
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
  );
}

Future<void> _pumpNotasView(
  WidgetTester tester, {
  required Size size,
  double textScale = 1.0,
  AppTheme appTheme = AppTheme.light,
  String? modoVisualizacao = 'dashboard',
  String? searchQuery,
  ValueChanged<String>? onModoChange,
  List<NotaSAP>? notas,
  Map<String, NotaSapResumoAnalise>? resumos,
}) async {
  await ThemeService.saveTheme(appTheme);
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
    vinculos: _criarVinculosFicticios(),
  );
  final fakeAnaliseService = _FakeNotaSapAnaliseService(
    resumos: resumos ?? _criarResumosFicticios(),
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
  final resolvedTags = _criarTagsFicticias();
  final fakeTagService = _FakeNotaSapTagService(
    tagsPorNota: resolvedTags,
    catalogo: resolvedTags.values.expand((t) => t).toList(),
  );

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: _realFontTheme(appTheme),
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
        modoVisualizacao: modoVisualizacao,
        searchQuery: searchQuery,
        onModoChange: onModoChange,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

List<String> _notasExibidasNaTabela(WidgetTester tester, List<NotaSAP> universo) {
  final table = find.byType(DataTable);
  return universo
      .where(
        (n) => find
            .descendant(of: table, matching: find.text(n.nota))
            .evaluate()
            .isNotEmpty,
      )
      .map((n) => n.nota)
      .toList();
}

Future<void> _voltarParaDashboard(WidgetTester tester) async {
  final dropdown = find.descendant(
    of: find.byType(NotasSAPView),
    matching: find.byType(DropdownButton<String>),
  );
  if (dropdown.evaluate().isNotEmpty) {
    await tester.tap(dropdown.first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dashboard').last);
    await tester.pumpAndSettle();
  } else {
    final segmentedItem = find.descendant(
      of: find.byType(NotasSAPView),
      matching: find.text('Dashboard'),
    );
    await tester.tap(segmentedItem.first);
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
    ScreenFilterCacheService.instance.saveFilters('notas_sap', {});
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await ThemeService.saveTheme(AppTheme.light);
  });

  const viewports = [
    (320.0, 640.0, 2.0),
    (390.0, 844.0, 1.6),
    (768.0, 1024.0, 1.6),
    (1440.0, 900.0, 1.0),
  ];

  group('NotasSAPView → Dashboard → Tabela (4 tamanhos com fonte real)', () {
    for (final (width, height, scale) in viewports) {
      testWidgets(
        'em ${width.toInt()}px/${(scale * 100).round()}% Com Materiais abre 1 linha exata, '
        'retorna ao dashboard, limpa filtro e renderiza sem overflow',
        (tester) async {
          await tester.runAsync(loadRealTestFonts);
          final issues = <String>[];
          final priorOnError = FlutterError.onError;
          FlutterError.onError = (details) {
            final msg = details.exceptionAsString();
            if (msg.contains('RenderFlex overflowed') ||
                msg.contains('LayoutBuilder does not support')) {
              issues.add(msg.split('\n').first);
              return;
            }
            priorOnError?.call(details);
          };

          final modosNotificados = <String>[];
          try {
            await _pumpNotasView(
              tester,
              size: Size(width, height),
              textScale: scale,
              onModoChange: modosNotificados.add,
            );

            final dashboardFinder = find.byType(NotasSAPDashboardView);
            final sectionFinder = find.byType(NotasSapAnaliseDashboardSection);
            expect(dashboardFinder, findsOneWidget);
            expect(sectionFinder, findsOneWidget);

            final dashboardWidget =
                tester.widget<NotasSAPDashboardView>(dashboardFinder);
            final universoAbertas = dashboardWidget.notas;
            expect(universoAbertas.length, 5);
            expect(
              dashboardWidget.resumosAnalise?.values
                  .where((r) => r.quantidadeMateriais > 0)
                  .length,
              1,
            );

            // Valida hierarquia preservada no desktop 1440/100%
            if (width >= 1440 && scale == 1.0) {
              final overviewTotal = tester.getRect(
                find.descendant(of: dashboardFinder, matching: find.text('Total')),
              );
              final overviewSemPrazo = tester.getRect(
                find.descendant(
                  of: dashboardFinder,
                  matching: find.text('Sem Prazo'),
                ),
              );
              expect(
                (overviewTotal.top - overviewSemPrazo.top).abs(),
                lessThanOrEqualTo(2.0),
              );

              final cobertura = tester.getRect(
                find.descendant(
                  of: sectionFinder,
                  matching: find.text('Cobertura Técnica'),
                ),
              );
              final programacao = tester.getRect(
                find.descendant(
                  of: sectionFinder,
                  matching: find.text('Na Programação'),
                ),
              );
              expect(
                (cobertura.top - programacao.top).abs(),
                lessThanOrEqualTo(2.0),
              );
            }

            // Valida cabeçalho da análise técnica + badge Informativo dentro da largura real
            final heading = find.text('ANÁLISE TÉCNICA DAS NOTAS SAP');
            final informativo = find.text('Informativo');
            await tester.ensureVisible(heading);
            await tester.pumpAndSettle();
            expect(heading, findsOneWidget);
            expect(informativo, findsOneWidget);
            final headingRect = tester.getRect(heading);
            final infoRect = tester.getRect(informativo);
            expect(headingRect.left, greaterThanOrEqualTo(-0.5));
            expect(headingRect.right, lessThanOrEqualTo(width + 0.5));
            expect(infoRect.left, greaterThanOrEqualTo(-0.5));
            expect(infoRect.right, lessThanOrEqualTo(width + 0.5));
            expect(headingRect.overlaps(infoRect), isFalse);

            // Valida seção de prazo (Notas Vencidas e Em Risco) sem cortes ou sobreposição
            final prazoVencida = find.text('18d atrasada');
            await tester.ensureVisible(prazoVencida);
            await tester.pumpAndSettle();
            final prazoRect = tester.getRect(prazoVencida);
            expect(prazoRect.left, greaterThanOrEqualTo(-0.5));
            expect(prazoRect.right, lessThanOrEqualTo(width + 0.5));
            final notaVencidaNumero = find.descendant(
              of: dashboardFinder,
              matching: find.text('90000101'),
            );
            expect(notaVencidaNumero, findsOneWidget);
            expect(
              tester.getRect(notaVencidaNumero).overlaps(prazoRect),
              isFalse,
            );

            final prazoRisco = find.text('12 dias');
            await tester.ensureVisible(prazoRisco);
            await tester.pumpAndSettle();
            final riscoRect = tester.getRect(prazoRisco);
            expect(riscoRect.left, greaterThanOrEqualTo(-0.5));
            expect(riscoRect.right, lessThanOrEqualTo(width + 0.5));

            // Drill-down: tocar "Com Materiais" abre tabela com exatamente 1 linha (90000101)
            final ctaMateriais = find.descendant(
              of: sectionFinder,
              matching: find.text('Com Materiais'),
            );
            await tester.ensureVisible(ctaMateriais);
            await tester.pumpAndSettle();
            expect(ctaMateriais.hitTestable(), findsOneWidget);

            await tester.tap(ctaMateriais);
            await tester.pumpAndSettle();

            expect(dashboardFinder, findsNothing);
            expect(modosNotificados, contains('tabela'));

            final tableFinder = find.byType(DataTable);
            expect(tableFinder, findsOneWidget);
            final dataTable = tester.widget<DataTable>(tableFinder);
            expect(dataTable.rows.length, 1);

            final exibidas = _notasExibidasNaTabela(tester, _criarNotasFicticias());
            expect(exibidas, equals(['90000101']));
            expect(find.text('1 notas'), findsOneWidget);
            expect(find.text('• Exibindo 1–1 de 1'), findsOneWidget);

            // Retornar ao dashboard e verificar que o filtro permanece refletido
            await _voltarParaDashboard(tester);
            expect(dashboardFinder, findsOneWidget);
            expect(
              tester.widget<NotasSAPDashboardView>(dashboardFinder).notas.map((n) => n.nota).toList(),
              equals(['90000101']),
            );

            // Abrir painel de filtros, confirmar FilterChip selecionado e limpar filtros
            final filtrosBtn = find.byKey(const ValueKey('notas_filtros_button'));
            await tester.tap(filtrosBtn);
            await tester.pumpAndSettle();

            final chipMateriaisFinder = find.widgetWithText(FilterChip, 'Com materiais');
            await tester.ensureVisible(chipMateriaisFinder);
            await tester.pumpAndSettle();
            expect(tester.widget<FilterChip>(chipMateriaisFinder).selected, isTrue);

            final limparBtn = find.byKey(const ValueKey('notas_limpar_filtros_button'));
            await tester.ensureVisible(limparBtn);
            await tester.pumpAndSettle();
            await tester.tap(limparBtn);
            await tester.pumpAndSettle();

            // Após limpar filtro, dashboard volta a exibir as 5 notas abertas
            expect(dashboardFinder, findsOneWidget);
            expect(
              tester.widget<NotasSAPDashboardView>(dashboardFinder).notas.length,
              5,
            );
          } finally {
            FlutterError.onError = priorOnError;
          }

          expect(issues, isEmpty, reason: issues.join('\n'));
        },
      );
    }
  });

  group('Ações do callback de análise técnica (materiais, anexos, comentários, status e CT)', () {
    testWidgets('Com Anexos filtra exatamente as 2 notas com anexos', (tester) async {
      await tester.runAsync(loadRealTestFonts);
      await _pumpNotasView(tester, size: const Size(1440, 900));

      final cta = find.descendant(
        of: find.byType(NotasSapAnaliseDashboardSection),
        matching: find.text('Com Anexos'),
      );
      await tester.ensureVisible(cta);
      await tester.tap(cta);
      await tester.pumpAndSettle();

      final table = tester.widget<DataTable>(find.byType(DataTable));
      expect(table.rows.length, 2);
      expect(
        _notasExibidasNaTabela(tester, _criarNotasFicticias()),
        unorderedEquals(['90000101', '90000102']),
      );
    });

    testWidgets('Em Análise filtra exatamente a nota com status emAnalise', (tester) async {
      await tester.runAsync(loadRealTestFonts);
      await _pumpNotasView(tester, size: const Size(1440, 900));

      final cta = find.descendant(
        of: find.byType(NotasSapAnaliseDashboardSection),
        matching: find.text('Em Análise'),
      );
      await tester.ensureVisible(cta);
      await tester.tap(cta);
      await tester.pumpAndSettle();

      final table = tester.widget<DataTable>(find.byType(DataTable));
      expect(table.rows.length, 1);
      expect(
        _notasExibidasNaTabela(tester, _criarNotasFicticias()),
        equals(['90000102']),
      );
    });

    testWidgets(
      'Aguardando info e Sem análise da legenda filtram corretamente sem erro no dropdown de filtros',
      (tester) async {
        await tester.runAsync(loadRealTestFonts);
        await _pumpNotasView(tester, size: const Size(1440, 900));

        // Legenda "Aguardando info" -> 90000101
        final aguardando = find.descendant(
          of: find.byType(NotasSapAnaliseDashboardSection),
          matching: find.text('Aguardando info'),
        );
        await tester.ensureVisible(aguardando);
        await tester.tap(aguardando);
        await tester.pumpAndSettle();

        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 1);
        expect(
          _notasExibidasNaTabela(tester, _criarNotasFicticias()),
          equals(['90000101']),
        );

        // Limpa filtros, volta ao dashboard e testa "Sem análise" (nao_iniciada -> sem_analise)
        await tester.tap(find.byKey(const ValueKey('notas_filtros_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('notas_limpar_filtros_button')));
        await tester.pumpAndSettle();
        await _voltarParaDashboard(tester);

        final semAnalise = find.descendant(
          of: find.byType(NotasSapAnaliseDashboardSection),
          matching: find.text('Sem análise'),
        );
        await tester.ensureVisible(semAnalise);
        await tester.tap(semAnalise);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 3);
        expect(
          _notasExibidasNaTabela(tester, _criarNotasFicticias()),
          unorderedEquals(['90000103', '90000104', '90000105']),
        );
      },
    );

    testWidgets(
      'Centro de Trabalho filtra por centroTrabalhoResponsavel (independente de Responsável) e permite limpar',
      (tester) async {
        await tester.runAsync(loadRealTestFonts);
        await _pumpNotasView(tester, size: const Size(1440, 900));

        final ctItem = find.descendant(
          of: find.byType(NotasSapAnaliseDashboardSection),
          matching: find.text('CT-SUBESTACAO-ALFA'),
        );
        await tester.ensureVisible(ctItem);
        await tester.tap(ctItem);
        await tester.pumpAndSettle();

        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 2);
        expect(
          _notasExibidasNaTabela(tester, _criarNotasFicticias()),
          unorderedEquals(['90000101', '90000103']),
        );

        // Abre filtros, confirma chip de CT ativo e limpa clicando nele
        await tester.tap(find.byKey(const ValueKey('notas_filtros_button')));
        await tester.pumpAndSettle();
        final ctChip = find.byKey(const ValueKey('notas_filtro_centro_trabalho_chip'));
        expect(ctChip, findsOneWidget);
        await tester.ensureVisible(ctChip);
        await tester.tap(ctChip);
        await tester.pumpAndSettle();

        expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 5);
      },
    );

    testWidgets('Callback comComentarios filtra exatamente as notas com comentários', (tester) async {
      await tester.runAsync(loadRealTestFonts);
      await _pumpNotasView(tester, size: const Size(1440, 900));

      final dashboard = tester.widget<NotasSAPDashboardView>(
        find.byType(NotasSAPDashboardView),
      );
      dashboard.onDrillDown!(comComentarios: true);
      await tester.pumpAndSettle();

      expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 2);
      expect(
        _notasExibidasNaTabela(tester, _criarNotasFicticias()),
        unorderedEquals(['90000101', '90000102']),
      );
    });

    testWidgets('Zero resultados ao tocar Concluídas exibe estado vazio e permite limpar filtro', (tester) async {
      await tester.runAsync(loadRealTestFonts);
      await _pumpNotasView(tester, size: const Size(390, 844), textScale: 1.6);

      final ctaConcluidas = find.descendant(
        of: find.byType(NotasSapAnaliseDashboardSection),
        matching: find.text('Concluídas'),
      );
      await tester.ensureVisible(ctaConcluidas.first);
      await tester.pumpAndSettle();
      await tester.tap(ctaConcluidas.first);
      await tester.pumpAndSettle();

      expect(find.byType(DataTable), findsNothing);
      expect(find.byType(TFEmptyState), findsOneWidget);
      expect(find.text('Nenhuma nota encontrada'), findsOneWidget);
      expect(find.text('0 notas'), findsOneWidget);

      // Limpa via painel de filtros (mantém recorte Abertas com 5 linhas)
      await tester.tap(find.byKey(const ValueKey('notas_filtros_button')));
      await tester.pumpAndSettle();
      final limparBtn = find.byKey(const ValueKey('notas_limpar_filtros_button'));
      await tester.ensureVisible(limparBtn);
      await tester.tap(limparBtn);
      await tester.pumpAndSettle();

      expect(find.byType(DataTable), findsOneWidget);
      expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 5);
    });
  });

  group('Combinação com busca e período previamente aplicados', () {
    testWidgets('Combina busca prévia com Com Materiais (1 linha e 0 resultados)', (tester) async {
      await tester.runAsync(loadRealTestFonts);

      // Busca que inclui nota com materiais (90000101)
      await _pumpNotasView(
        tester,
        size: const Size(1440, 900),
        searchQuery: '90000101',
      );
      expect(
        tester.widget<NotasSAPDashboardView>(find.byType(NotasSAPDashboardView)).notas.length,
        1,
      );

      final cta1 = find.descendant(
        of: find.byType(NotasSapAnaliseDashboardSection),
        matching: find.text('Com Materiais'),
      );
      await tester.ensureVisible(cta1);
      await tester.tap(cta1);
      await tester.pumpAndSettle();

      expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 1);
      expect(
        _notasExibidasNaTabela(tester, _criarNotasFicticias()),
        equals(['90000101']),
      );

      // Busca que inclui apenas nota sem materiais (90000102) -> 0 resultados
      await tester.runAsync(() async {
        ScreenFilterCacheService.instance.saveFilters('notas_sap', {});
        await Future<void>.delayed(const Duration(milliseconds: 10));
      });
      await _pumpNotasView(
        tester,
        size: const Size(1440, 900),
        searchQuery: '90000102',
      );

      final cta2 = find.descendant(
        of: find.byType(NotasSapAnaliseDashboardSection),
        matching: find.text('Com Materiais'),
      );
      await tester.ensureVisible(cta2);
      await tester.tap(cta2);
      await tester.pumpAndSettle();

      expect(find.byType(DataTable), findsNothing);
      expect(find.byType(TFEmptyState), findsOneWidget);
      expect(find.text('Nenhuma nota encontrada'), findsOneWidget);
    });

    testWidgets('Combina período de vencimento prévio com Com Materiais (1 linha e 0 resultados)', (tester) async {
      await tester.runAsync(loadRealTestFonts);

      // Período 01/11/2026 a 31/12/2026 contém 90000101 (com materiais) e 90000102 (sem materiais)
      await tester.runAsync(() async {
        ScreenFilterCacheService.instance.saveFilters('notas_sap', {
          'filtroPeriodoVencimentoInicio': '2026-11-01',
          'filtroPeriodoVencimentoFim': '2026-12-31',
        });
        await Future<void>.delayed(const Duration(milliseconds: 10));
      });
      await _pumpNotasView(tester, size: const Size(1440, 900));

      expect(
        tester.widget<NotasSAPDashboardView>(find.byType(NotasSAPDashboardView)).notas.map((n) => n.nota).toList(),
        unorderedEquals(['90000101', '90000102']),
      );

      final cta = find.descendant(
        of: find.byType(NotasSapAnaliseDashboardSection),
        matching: find.text('Com Materiais'),
      );
      await tester.ensureVisible(cta);
      await tester.tap(cta);
      await tester.pumpAndSettle();

      expect(tester.widget<DataTable>(find.byType(DataTable)).rows.length, 1);
      expect(
        _notasExibidasNaTabela(tester, _criarNotasFicticias()),
        equals(['90000101']),
      );
      expect(
        find.byKey(const ValueKey('notas_periodo_vencimento_badge')),
        findsOneWidget,
      );

      // Período 01/12/2026 a 31/12/2026 contém apenas 90000102 (sem materiais) -> 0 resultados
      await tester.runAsync(() async {
        ScreenFilterCacheService.instance.saveFilters('notas_sap', {
          'filtroPeriodoVencimentoInicio': '2026-12-01',
          'filtroPeriodoVencimentoFim': '2026-12-31',
        });
        await Future<void>.delayed(const Duration(milliseconds: 10));
      });
      await _pumpNotasView(tester, size: const Size(1440, 900));

      final ctaZero = find.descendant(
        of: find.byType(NotasSapAnaliseDashboardSection),
        matching: find.text('Com Materiais'),
      );
      await tester.ensureVisible(ctaZero);
      await tester.tap(ctaZero);
      await tester.pumpAndSettle();

      expect(find.byType(DataTable), findsNothing);
      expect(find.byType(TFEmptyState), findsOneWidget);
    });
  });

  group('Preferência de visualização, paginação e preservação de temas', () {
    testWidgets('Mantém preferência padrão (tabela em desktop e mobile) e paginação', (tester) async {
      await tester.runAsync(loadRealTestFonts);

      await _pumpNotasView(
        tester,
        size: const Size(1440, 900),
        modoVisualizacao: null,
      );
      expect(find.byType(DataTable), findsOneWidget);
      expect(
        find.byKey(const ValueKey('notas_rows_per_page_dropdown')),
        findsOneWidget,
      );

      await _pumpNotasView(
        tester,
        size: const Size(390, 844),
        modoVisualizacao: null,
      );
      expect(find.byType(DataTable), findsOneWidget);
      expect(
        find.byKey(const ValueKey('notas_sap_cards_list')),
        findsNothing,
      );
    });

    testWidgets('Preserva temas Claro, Axia e Escuro sem exceções no dashboard', (tester) async {
      await tester.runAsync(loadRealTestFonts);

      for (final theme in AppTheme.values) {
        await _pumpNotasView(
          tester,
          size: const Size(390, 844),
          textScale: 1.6,
          appTheme: theme,
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(NotasSAPDashboardView), findsOneWidget);
        expect(find.byType(NotasSapAnaliseDashboardSection), findsOneWidget);
      }
    });
  });
}
