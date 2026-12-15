import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/centro_trabalho.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/nota_sap_analise.dart';
import 'package:task2026/models/nota_sap_tag.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/auth_cache_service.dart';
import 'package:task2026/services/auth_service_simples.dart';
import 'package:task2026/services/centro_trabalho_service.dart';
import 'package:task2026/services/nota_sap_analise_service.dart';
import 'package:task2026/services/nota_sap_service.dart';
import 'package:task2026/services/nota_sap_tag_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/services/usuario_service.dart';
import 'package:task2026/widgets/activity_gantt_view.dart';
import 'package:task2026/widgets/notas_sap_view.dart';
import 'package:task2026/widgets/notas_sap_vinculadas_dialog.dart';
import 'package:task2026/widgets/task_form_dialog.dart';

class _FakeAnaliseSpyService implements NotaSapAnaliseService {
  int chamadasAnexos = 0;

  @override
  Future<Map<String, NotaSapResumoAnalise>> buscarResumoAnalises(
    List<String> notaSapIds, {
    bool forceRefresh = false,
  }) async {
    return {
      for (final id in notaSapIds)
        id: NotaSapResumoAnalise(
          notaSapId: id,
          status: NotaAnaliseStatus.emAnalise,
        ),
    };
  }

  @override
  Future<Map<String, List<NotaSapAnexo>>> listarAnexosPorNotas(
    List<String> notaSapIds,
  ) async {
    chamadasAnexos++;
    return {for (final id in notaSapIds) id: const []};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeNotasViewService extends NotaSAPService {
  final List<NotaSAP> notas;
  int getAllNotasCalls = 0;

  _FakeNotasViewService(this.notas);

  @override
  Future<Map<String, List<Map<String, dynamic>>>> carregarMapaVinculosTarefas({
    bool forceRefresh = false,
  }) async =>
      {};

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
    getAllNotasCalls++;
    return notas.where((n) {
      if (filtroTipoNota == 'abertas' && n.estaConcluida) return false;
      if (filtroTipoNota == 'concluidas' && n.estaAberta) return false;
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
  }) async =>
      {
        'local': ['SJIBEA W1'],
        'sala': ['001/1'],
        'tipo': ['NM'],
        'nota': notas.map((n) => n.nota).toList(),
        'prioridade': ['Alta'],
        'status_usuario': ['EMAN'],
        'responsavel': ['JOÃO'],
        'gpm': ['239'],
        'status_tarefa': ['PROG'],
      };
}

class _FakeCentroTrabalhoService implements CentroTrabalhoService {
  bool falhar = true;
  int chamadas = 0;
  final List<CentroTrabalho> resultadoSucesso;

  _FakeCentroTrabalhoService(this.resultadoSucesso);

  @override
  Future<List<CentroTrabalho>> getAllCentrosTrabalho({
    bool propagarErro = false,
  }) async {
    chamadas++;
    if (falhar) {
      if (propagarErro) {
        throw Exception('Falha simulada de rede ao consultar centros_trabalho');
      }
      return [];
    }
    return resultadoSucesso;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SilentTagService implements NotaSapTagService {
  @override
  Future<List<NotaSapTag>> listarTagsDisponiveisParaFiltro({
    Usuario? usuario,
  }) async =>
      const [];

  @override
  Future<List<NotaSapTag>> listarTodasTagsAtivas({
    bool forceRefresh = false,
  }) async =>
      const [];

  @override
  Future<Map<String, List<NotaSapTag>>> buscarTagsEmLote(
    List<String> notaSapIds, {
    bool forceRefresh = false,
  }) async =>
      const {};

  @override
  void limparCacheTotal() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Task _buildTask() => Task(
      id: 'task-r41-1',
      status: 'PROG',
      statusId: 'st-prog',
      regional: 'Teresina',
      regionalId: 'reg-1',
      divisao: 'NEPTRFMT',
      divisaoId: 'div-1',
      segmentoId: 'seg-1',
      locais: const ['SJIBEA W1'],
      localIds: const ['loc-1'],
      tipo: 'PATRULHAMENTO',
      tarefa: 'Inspeção LT SJI BEA 05C6',
      coordenador: 'TALLES',
      dataInicio: DateTime(2026, 12, 10, 8),
      dataFim: DateTime(2026, 12, 12, 17),
    );

List<NotaSAP> _buildNotasMistas() => [
      NotaSAP(
        id: 'nota-aberta-1',
        nota: '11513212',
        tipo: 'NM',
        descricao: 'MT INSPECAO ABERTA 01',
        local: 'SJIBEA W1',
        statusSistema: 'MSPN ORDA',
        statusUsuario: 'EMAN',
        dataVencimento: DateTime(2027, 1, 10),
        diasRestantes: 26,
      ),
      NotaSAP(
        id: 'nota-concluida-1',
        nota: '11513210',
        tipo: 'NM',
        descricao: 'PD CONCLUIDA 02',
        local: 'SJIBEA W1',
        statusSistema: 'MSEN ORDA',
        statusUsuario: 'CONC',
        dataVencimento: DateTime(2026, 7, 14),
        diasRestantes: -154,
      ),
    ];

List<Ordem> _buildOrdensMistas() => [
      Ordem(
        id: 'ord-aberta-1',
        ordem: '43002399001',
        tipo: 'INSP',
        textoBreve: 'ORDEM ABERTA LIB',
        local: 'SJIBEA W1',
        statusSistema: 'LIB CAPC',
        tolerancia: DateTime(2027, 3, 12),
      ),
      Ordem(
        id: 'ord-concluida-1',
        ordem: '43002399002',
        tipo: 'INSP',
        textoBreve: 'ORDEM CONCLUIDA ENCE',
        local: 'SJIBEA W1',
        statusSistema: 'ENCE LIB',
        tolerancia: DateTime(2026, 5, 10),
      ),
    ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  var incluirNotasNaResposta = true;
  var incluirOrdensNaResposta = true;
  final notasVinculadasIds = <String>{'nota-aberta-1', 'nota-concluida-1'};
  final ordensVinculadasIds = <String>{'ord-aberta-1', 'ord-concluida-1'};

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);

    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      anonKey: 'r41-test-key',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        localStorage: EmptyLocalStorage(),
      ),
      httpClient: MockClient((request) async {
        final tabela = request.url.pathSegments.isNotEmpty
            ? request.url.pathSegments.last
            : '';

        Object payload = [];
        switch (tabela) {
          case 'status':
            payload = [
              {'id': 'st-prog', 'codigo': 'PROG', 'status': 'Programada'},
            ];
            break;
          case 'regionais':
            payload = [
              {'id': 'reg-1', 'regional': 'Teresina', 'divisao': 'NEPTRFMT'},
            ];
            break;
          case 'divisoes':
            payload = [
              {'id': 'div-1', 'divisao': 'NEPTRFMT', 'regional_id': 'reg-1'},
            ];
            break;
          case 'segmentos':
            payload = [
              {'id': 'seg-1', 'segmento': 'Linhas de Transmissão'},
            ];
            break;
          case 'divisoes_segmentos':
            payload = [
              {
                'segmentos': {
                  'id': 'seg-1',
                  'segmento': 'Linhas de Transmissão',
                },
              },
            ];
            break;
          case 'locais':
            payload = [
              {
                'id': 'loc-1',
                'local': 'SJIBEA W1',
                'local_instalacao_sap': 'SJIBEA',
                'regional_id': 'reg-1',
                'divisao_id': 'div-1',
                'segmento_id': 'seg-1',
              },
            ];
            break;
          case 'tipos_atividade':
            payload = [
              {
                'id': 'tipo-1',
                'codigo': 'PATRULHAMENTO',
                'descricao': 'Patrulhamento',
              },
            ];
            break;
          case 'tasks_notas_sap':
            if (request.method == 'DELETE') {
              final notaParam = request.url.queryParameters['nota_sap_id'];
              if (notaParam != null && notaParam.startsWith('eq.')) {
                notasVinculadasIds.remove(notaParam.substring(3));
              } else {
                notasVinculadasIds.clear();
              }
              payload = [];
              break;
            }
            if (!incluirNotasNaResposta) {
              payload = [];
              break;
            }
            final filtroNotaId = request.url.queryParameters['nota_sap_id'];
            if (filtroNotaId != null && filtroNotaId.startsWith('eq.')) {
              final idBuscado = filtroNotaId.substring(3);
              payload = notasVinculadasIds.contains(idBuscado)
                  ? [
                      {'id': 'link-$idBuscado'},
                    ]
                  : [];
              break;
            }
            final allNotasRows = [
              {
                'notas_sap_com_prazo': {
                  'id': 'nota-aberta-1',
                  'nota': '11513212',
                  'tipo': 'NM',
                  'descricao': 'MT INSPECAO ABERTA 01',
                  'local': 'SJIBEA W1',
                  'status_sistema': 'MSPN ORDA',
                  'status_usuario': 'EMAN',
                },
              },
              {
                'notas_sap_com_prazo': {
                  'id': 'nota-concluida-1',
                  'nota': '11513210',
                  'tipo': 'NM',
                  'descricao': 'PD CONCLUIDA 02',
                  'local': 'SJIBEA W1',
                  'status_sistema': 'MSEN ORDA',
                  'status_usuario': 'CONC',
                },
              },
            ];
            payload = allNotasRows
                .where(
                  (row) => notasVinculadasIds.contains(
                    (row['notas_sap_com_prazo'] as Map<String, dynamic>)['id'],
                  ),
                )
                .toList();
            break;
          case 'tasks_ordens':
            if (request.method == 'DELETE') {
              final ordemParam = request.url.queryParameters['ordem_id'];
              if (ordemParam != null && ordemParam.startsWith('eq.')) {
                ordensVinculadasIds.remove(ordemParam.substring(3));
              } else {
                ordensVinculadasIds.clear();
              }
              payload = [];
              break;
            }
            if (!incluirOrdensNaResposta) {
              payload = [];
              break;
            }
            final filtroOrdemId = request.url.queryParameters['ordem_id'];
            if (filtroOrdemId != null && filtroOrdemId.startsWith('eq.')) {
              final idBuscado = filtroOrdemId.substring(3);
              payload = ordensVinculadasIds.contains(idBuscado)
                  ? [
                      {'id': 'link-$idBuscado', 'ordem_id': idBuscado},
                    ]
                  : [];
              break;
            }
            payload = [
              for (final id in ordensVinculadasIds) {'ordem_id': id},
            ];
            break;
          case 'ordens_com_local':
            final todasOrdensLocal = [
              {
                'id': 'ord-aberta-1',
                'ordem': '43002399001',
                'tipo': 'INSP',
                'texto_breve': 'ORDEM ABERTA LIB',
                'local': 'SJIBEA W1',
                'status_sistema': 'LIB CAPC',
              },
              {
                'id': 'ord-concluida-1',
                'ordem': '43002399002',
                'tipo': 'INSP',
                'texto_breve': 'ORDEM CONCLUIDA ENCE',
                'local': 'SJIBEA W1',
                'status_sistema': 'ENCE LIB',
              },
            ];
            final idFiltro = request.url.queryParameters['id'];
            if (idFiltro != null && idFiltro.startsWith('eq.')) {
              final esperado = idFiltro.substring(3);
              payload = todasOrdensLocal
                  .where((o) => o['id'] == esperado)
                  .toList();
            } else {
              payload = todasOrdensLocal;
            }
            break;
          case 'notas_sap':
            payload = [
              {
                'id': 'nota-ct-1',
                'nota': '11599999',
                'tipo': 'NM',
                'descricao': 'MT TESTE CT',
                'centro_trabalho_responsavel': 'PROD.TIA',
                'status_sistema': 'MSPN',
                'criado_em': '2026-06-01T10:00:00Z',
              },
            ];
            break;
          case 'centros_trabalho':
            payload = [
              {
                'id': 'ct-1',
                'centro_trabalho': 'PROD.TIA',
                'regional_id': 'reg-1',
                'divisao_id': 'div-1',
                'segmento_id': 'seg-1',
                'gpm': 239,
                'ativo': true,
              },
            ];
            break;
          default:
            payload = [];
        }

        return http.Response(
          jsonEncode(payload),
          200,
          request: request,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    incluirNotasNaResposta = true;
    incluirOrdensNaResposta = true;
    notasVinculadasIds
      ..clear()
      ..addAll({'nota-aberta-1', 'nota-concluida-1'});
    ordensVinculadasIds
      ..clear()
      ..addAll({'ord-aberta-1', 'ord-concluida-1'});
    await ThemeService.saveTheme(AppTheme.light);
    await AuthCacheService().clear();
    await AuthServiceSimples().signOut();
  });

  group('R41 — Filtro Abertas/Concluídas em vínculos + resiliência Notas SAP', () {
    testWidgets(
      'VinculadasStatusBadges alterna Todas/Em aberto/Concluídas preservando percentuais e alternância',
      (tester) async {
        FiltroStatusVinculadas filtroAtual = FiltroStatusVinculadas.todas;
        final historico = <FiltroStatusVinculadas>[];

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) => VinculadasStatusBadges(
                  total: 14,
                  emAberto: 9,
                  concluidas: 5,
                  darkBackground: false,
                  filtroAtivo: filtroAtual,
                  onFiltroChanged: (novo) {
                    setState(() {
                      filtroAtual = novo;
                      historico.add(novo);
                    });
                  },
                ),
              ),
            ),
          ),
        );

        expect(find.text('14'), findsOneWidget);
        expect(find.text('Em aberto: 9 (64,3%)'), findsOneWidget);
        expect(find.text('Concluídas: 5 (35,7%)'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('vinculadas_filtro_abertas')));
        await tester.pump();
        expect(filtroAtual, FiltroStatusVinculadas.abertas);
        expect(find.text('9 de 14'), findsOneWidget);

        // Tocar novamente na pílula já selecionada volta para Todas
        await tester.tap(find.byKey(const ValueKey('vinculadas_filtro_abertas')));
        await tester.pump();
        expect(filtroAtual, FiltroStatusVinculadas.todas);
        expect(find.text('14'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('vinculadas_filtro_concluidas')),
        );
        await tester.pump();
        expect(filtroAtual, FiltroStatusVinculadas.concluidas);
        expect(find.text('5 de 14'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('vinculadas_filtro_todas')));
        await tester.pump();
        expect(filtroAtual, FiltroStatusVinculadas.todas);
        expect(find.text('14'), findsOneWidget);
        expect(historico, [
          FiltroStatusVinculadas.abertas,
          FiltroStatusVinculadas.todas,
          FiltroStatusVinculadas.concluidas,
          FiltroStatusVinculadas.todas,
        ]);
      },
    );

    testWidgets(
      'NotasSapVinculadasDialog filtra Em aberto e Concluídas sem refazer busca de anexos e exibe estado vazio com Mostrar todas',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final analiseSpy = _FakeAnaliseSpyService();
        final task = _buildTask();
        final notasMistas = _buildNotasMistas();

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: NotasSapVinculadasDialog(
                notas: notasMistas,
                task: task,
                analiseService: analiseSpy,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(analiseSpy.chamadasAnexos, 1);
        expect(find.textContaining('11513212'), findsOneWidget);
        expect(find.textContaining('11513210'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('vinculadas_filtro_abertas')));
        await tester.pumpAndSettle();
        expect(find.textContaining('11513212'), findsOneWidget);
        expect(find.textContaining('11513210'), findsNothing);
        expect(analiseSpy.chamadasAnexos, 1);

        await tester.tap(
          find.byKey(const ValueKey('vinculadas_filtro_concluidas')),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('11513212'), findsNothing);
        expect(find.textContaining('11513210'), findsOneWidget);
        expect(analiseSpy.chamadasAnexos, 1);

        // Cenário com 0 concluídas: exibe estado vazio específico e botão Mostrar todas
        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: NotasSapVinculadasDialog(
                key: const ValueKey('dialog_so_aberta'),
                notas: [notasMistas.first],
                task: task,
                analiseService: analiseSpy,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('vinculadas_filtro_concluidas')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Nenhuma nota concluída vinculada.'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey('vinculadas_filtro_mostrar_todas')),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('11513212'), findsOneWidget);
      },
    );

    testWidgets(
      'ActivityGanttOrdensDialog filtra Em aberto e Concluídas no Claro e no Escuro mantendo totalizadores',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final task = _buildTask();
        final ordens = _buildOrdensMistas();

        for (final entry in {
          'Claro': TaskFlowTheme.light(),
          'Escuro': TaskFlowTheme.dark(),
        }.entries) {
          final errosInesperados = <String>[];
          final originalOnError = FlutterError.onError;
          FlutterError.onError = (details) {
            final msg = details.exceptionAsString();
            if (entry.key != 'Claro' &&
                msg.contains('ListTile background color or ink splashes')) {
              return;
            }
            errosInesperados.add(msg);
          };
          try {
            await tester.pumpWidget(
              MaterialApp(
                theme: entry.value,
                home: Scaffold(
                  body: ActivityGanttOrdensDialog(
                    ordens: ordens,
                    task: task,
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(find.text('ORDEM ABERTA LIB'), findsOneWidget);
            expect(find.text('ORDEM CONCLUIDA ENCE'), findsOneWidget);

            await tester.tap(
              find.byKey(const ValueKey('vinculadas_filtro_abertas')),
            );
            await tester.pumpAndSettle();
            expect(find.text('ORDEM ABERTA LIB'), findsOneWidget);
            expect(find.text('ORDEM CONCLUIDA ENCE'), findsNothing);
            expect(find.text('1 de 2'), findsOneWidget);
            expect(find.text('Em aberto: 1 (50%)'), findsOneWidget);
            expect(find.text('Concluídas: 1 (50%)'), findsOneWidget);

            await tester.tap(
              find.byKey(const ValueKey('vinculadas_filtro_concluidas')),
            );
            await tester.pumpAndSettle();
            expect(find.text('ORDEM ABERTA LIB'), findsNothing);
            expect(find.text('ORDEM CONCLUIDA ENCE'), findsOneWidget);
            expect(find.text('1 de 2'), findsOneWidget);

            await tester.tap(
              find.byKey(const ValueKey('vinculadas_filtro_todas')),
            );
            await tester.pumpAndSettle();
            expect(find.text('ORDEM ABERTA LIB'), findsOneWidget);
            expect(find.text('ORDEM CONCLUIDA ENCE'), findsOneWidget);
            expect(find.text('2'), findsOneWidget);
            expect(errosInesperados, isEmpty);
          } finally {
            FlutterError.onError = originalOnError;
          }
        }
      },
    );

    testWidgets(
      'TaskFormDialog filtra Notas SAP Vinculadas e Ordens Vinculadas por Em aberto / Concluídas / Todas',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 860);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final task = _buildTask();
        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: TaskFormDialog(
                startDate: task.dataInicio,
                endDate: task.dataFim,
                task: task,
                initialTabIndex: 6,
              ),
            ),
          ),
        );
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 80)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();

        final listaNotasFinder = find.byType(NotasSapVinculadasList);
        Finder notaNaLista(String numero) => find.descendant(
              of: listaNotasFinder,
              matching: find.textContaining(numero),
            );

        expect(find.text('Notas SAP Vinculadas'), findsOneWidget);
        expect(notaNaLista('11513212'), findsOneWidget);
        expect(notaNaLista('11513210'), findsOneWidget);
        expect(find.text('Em aberto: 1 (50%)'), findsOneWidget);
        expect(find.text('Concluídas: 1 (50%)'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('vinculadas_filtro_abertas')));
        await tester.pumpAndSettle();
        expect(notaNaLista('11513212'), findsOneWidget);
        expect(notaNaLista('11513210'), findsNothing);

        await tester.tap(
          find.byKey(const ValueKey('vinculadas_filtro_concluidas')),
        );
        await tester.pumpAndSettle();
        expect(notaNaLista('11513212'), findsNothing);
        expect(notaNaLista('11513210'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('vinculadas_filtro_todas')));
        await tester.pumpAndSettle();
        expect(notaNaLista('11513212'), findsOneWidget);
        expect(notaNaLista('11513210'), findsOneWidget);

        // Alternar para subaba Ordens no menu SAP
        final sapTab = find.descendant(
          of: find.byType(TabBar).first,
          matching: find.text('SAP'),
        );
        await tester.ensureVisible(sapTab);
        await tester.tap(sapTab);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Ordens').last);
        await tester.pumpAndSettle();

        expect(find.text('Ordens Vinculadas'), findsOneWidget);
        expect(find.text('Ordem: 43002399001'), findsOneWidget);
        expect(find.text('Ordem: 43002399002'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('vinculadas_filtro_abertas')));
        await tester.pumpAndSettle();
        expect(find.text('Ordem: 43002399001'), findsOneWidget);
        expect(find.text('Ordem: 43002399002'), findsNothing);

        await tester.tap(
          find.byKey(const ValueKey('vinculadas_filtro_concluidas')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Ordem: 43002399001'), findsNothing);
        expect(find.text('Ordem: 43002399002'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('vinculadas_filtro_todas')));
        await tester.pumpAndSettle();
        expect(find.text('Ordem: 43002399001'), findsOneWidget);
        expect(find.text('Ordem: 43002399002'), findsOneWidget);
      },
    );

    testWidgets(
      'TaskFormDialog remove somente as notas ou ordens do filtro ativo sem apagar o restante dos vínculos',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 860);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final task = _buildTask();
        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: TaskFormDialog(
                startDate: task.dataInicio,
                endDate: task.dataFim,
                task: task,
                initialTabIndex: 6,
              ),
            ),
          ),
        );
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 80)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();

        final listaNotasFinder = find.byType(NotasSapVinculadasList);
        Finder notaNaLista(String numero) => find.descendant(
              of: listaNotasFinder,
              matching: find.textContaining(numero),
            );

        expect(find.text('2'), findsOneWidget);
        expect(find.text('Remover Todas'), findsOneWidget);

        // Filtra apenas Em aberto: contador vira "1 de 2" e botão mostra "Remover Em aberto (1)"
        await tester.tap(find.byKey(const ValueKey('vinculadas_filtro_abertas')));
        await tester.pumpAndSettle();
        expect(find.text('1 de 2'), findsOneWidget);
        expect(find.text('Remover Em aberto (1)'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('task_form_remover_notas_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining('exibidas no filtro atual'),
          findsOneWidget,
        );
        await tester.tap(find.text('Remover Em aberto'));
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 80)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();

        expect(notasVinculadasIds, equals({'nota-concluida-1'}));
        expect(find.text('0 de 1'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('task_form_remover_notas_btn')),
          findsNothing,
        );

        await tester.tap(find.byKey(const ValueKey('vinculadas_filtro_todas')));
        await tester.pumpAndSettle();
        expect(find.text('1'), findsOneWidget);
        expect(notaNaLista('11513212'), findsNothing);
        expect(notaNaLista('11513210'), findsOneWidget);

        // Alternar para Ordens, filtrar Concluídas e remover apenas a concluída
        final sapTab = find.descendant(
          of: find.byType(TabBar).first,
          matching: find.text('SAP'),
        );
        await tester.ensureVisible(sapTab);
        await tester.tap(sapTab);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ordens').last);
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('vinculadas_filtro_concluidas')),
        );
        await tester.pumpAndSettle();
        expect(find.text('1 de 2'), findsOneWidget);
        expect(find.text('Remover Concluídas (1)'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('task_form_remover_ordens_btn')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Remover Concluídas'));
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 80)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();

        expect(ordensVinculadasIds, equals({'ord-aberta-1'}));
        expect(find.text('0 de 1'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('vinculadas_filtro_todas')));
        await tester.pumpAndSettle();
        expect(find.text('1'), findsOneWidget);
        expect(find.text('Ordem: 43002399001'), findsOneWidget);
        expect(find.text('Ordem: 43002399002'), findsNothing);
      },
    );

    testWidgets(
      'NotasSAPView exibe chip removível quando tipoFiltro está salvo no modo compacto e limpa via Limpar Filtros',
      (tester) async {
        tester.view.physicalSize = const Size(900, 760);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        SharedPreferences.setMockInitialValues({
          'taskflow_screen_filters_default_notas_sap': jsonEncode({
            'filtroTipoNota': 'abertas',
            'tipoFiltro': 'vegetacao',
          }),
        });

        final fakeService = _FakeNotasViewService(_buildNotasMistas());
        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: NotasSAPView(
                modoVisualizacao: 'tabela',
                notaSapService: fakeService,
                analiseService: _FakeAnaliseSpyService(),
                tagService: _SilentTagService(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // A única nota aberta é MT..., então filtro salvo 'vegetacao' (PD) resulta em 0 e mostra chip + Limpar Filtros
        expect(find.text('Nenhuma nota encontrada'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('notas_filtro_tipo_ativo_chip')),
          findsOneWidget,
        );
        expect(find.text('Tipo: Vegetação (PD)'), findsOneWidget);
        expect(find.text('1'), findsWidgets);

        await tester.tap(find.text('Limpar Filtros'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('notas_filtro_tipo_ativo_chip')),
          findsNothing,
        );
        expect(find.text('11513212'), findsOneWidget);
      },
    );

    test(
      'NotaSAPService não envenena cache de centros após falha de rede, propaga erro e recupera na próxima tentativa',
      () async {
        await AuthCacheService().saveUser(
          Usuario(
            id: 'user-r41',
            email: 'pereira@example.invalid',
            regionalIds: ['reg-1'],
            divisaoIds: ['div-1'],
            segmentoIds: ['seg-1'],
          ),
        );
        expect(await AuthServiceSimples().restoreSession(), isTrue);

        final ctService = _FakeCentroTrabalhoService([
          CentroTrabalho(
            id: 'ct-1',
            centroTrabalho: 'PROD.TIA',
            regionalId: 'reg-1',
            divisaoId: 'div-1',
            segmentoId: 'seg-1',
            gpm: 239,
            ativo: true,
          ),
        ]);

        final notaService = NotaSAPService(
          centroTrabalhoService: ctService,
        );

        await expectLater(
          () => notaService.getAllNotas(propagarErro: true),
          throwsException,
        );
        expect(ctService.chamadas, 1);

        // Recupera imediatamente quando o serviço volta, sem esperar TTL de 5 min
        ctService.falhar = false;
        final notas = await notaService.getAllNotas(propagarErro: true);
        expect(ctService.chamadas, 2);
        expect(notas.map((n) => n.nota), contains('11599999'));
      },
    );

    test(
      'NotaSAP.fromMap converte campos numéricos de forma defensiva sem lançar TypeError',
      () {
        final nota = NotaSAP.fromMap({
          'id': 123,
          'nota': 11513212,
          'ordem': 11759212,
          'gpm': 239,
          'status_sistema': 'MSPN',
          'dias_restantes': '12',
        });
        expect(nota.id, '123');
        expect(nota.nota, '11513212');
        expect(nota.ordem, '11759212');
        expect(nota.gpm, '239');
        expect(nota.diasRestantes, 12);
      },
    );
  });
}
