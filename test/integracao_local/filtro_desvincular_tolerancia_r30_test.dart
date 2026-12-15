import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/services/nota_sap_service.dart';
import 'package:task2026/services/ordem_service.dart';
import 'package:task2026/widgets/notas_sap_view.dart';
import 'package:task2026/widgets/ordem_view.dart';

import 'captura_r3.dart';

class _SpyNotaSAPService implements NotaSAPService {
  final List<({String taskId, String notaId})> desvinculacoes = [];
  bool falhar = false;

  @override
  Future<void> desvincularNotaDeTarefa(String taskId, String notaSapId) async {
    if (falhar) {
      throw Exception('secret_nota_unlink_error');
    }
    desvinculacoes.add((taskId: taskId, notaId: notaSapId));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SpyOrdemService implements OrdemService {
  final List<({String taskId, String ordemId})> desvinculacoes = [];
  bool falhar = false;

  @override
  Future<void> desvincularOrdemDeTarefa(String taskId, String ordemId) async {
    if (falhar) {
      throw Exception('secret_ordem_unlink_error');
    }
    desvinculacoes.add((taskId: taskId, ordemId: ordemId));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrapApp({
  required Widget child,
  ThemeData? theme,
  double textScale = 1.0,
}) {
  final base = theme ?? TaskFlowTheme.light();
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: base.copyWith(textTheme: base.textTheme.apply(fontFamily: 'Roboto')),
    builder: (context, innerChild) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: innerChild!,
    ),
    home: Scaffold(body: child),
  );
}

NotaSAP _nota({
  required String id,
  required String numero,
  required DateTime vencimento,
  String statusSistema = 'MSPR',
}) =>
    NotaSAP(
      id: id,
      nota: numero,
      tipo: 'NM',
      descricao: 'MT Revisão disjuntor $numero',
      local: 'SE ALFA',
      localInstalacao: 'H-S-ALFA-DJ01',
      statusSistema: statusSistema,
      dataVencimento: vencimento,
      diasRestantes: vencimento.difference(DateTime(2026, 12, 10)).inDays,
    );

Ordem _ordem({
  required String id,
  required String numero,
  required DateTime tolerancia,
  String statusSistema = 'LIB',
}) =>
    Ordem(
      id: id,
      ordem: numero,
      tipo: 'PREV',
      textoBreve: 'PREV_SE_ALFA_$numero',
      local: 'SE ALFA',
      localInstalacao: 'H-S-ALFA-TR01',
      statusSistema: statusSistema,
      tolerancia: tolerancia,
      inicioBase: DateTime(2026, 12, 10),
      fimBase: tolerancia,
    );

Map<String, dynamic> _vinculo({
  required String taskId,
  required String nome,
  required String dataFimIso,
}) =>
    {
      'vinculado_em': DateTime(2026, 12, 10, 9, 0),
      'tarefa': {
        'id': taskId,
        'tarefa': nome,
        'status': 'PROG',
        'data_inicio': '2026-12-15T08:00:00',
        'data_fim': dataFimIso,
        'local': 'SE ALFA',
      },
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    try {
      await Supabase.initialize(
        url: 'http://127.0.0.1:9',
        anonKey: 'r30-filtro-desvincular-fixture',
        authOptions: const FlutterAuthClientOptions(
          autoRefreshToken: false,
          detectSessionInUri: false,
          localStorage: EmptyLocalStorage(),
        ),
      );
    } catch (_) {}
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('NotasSAPView — filtro Após tolerância e desvinculação', () {
    List<NotaSAP> criarNotas() => [
          _nota(id: 'n-atr-1', numero: '30001', vencimento: DateTime(2026, 12, 14)),
          _nota(id: 'n-atr-2', numero: '30002', vencimento: DateTime(2026, 12, 15)),
          _nota(id: 'n-prazo', numero: '30003', vencimento: DateTime(2026, 12, 25)),
        ];

    Map<String, List<Map<String, dynamic>>> criarProgramadas() => {
          'n-atr-1': [
            _vinculo(
              taskId: 't-1',
              nome: 'Troca de relé fora tolerância',
              dataFimIso: '2026-12-18T17:00:00',
            ),
          ],
          'n-atr-2': [
            _vinculo(
              taskId: 't-2',
              nome: 'Ajuste de seccionadora fora tolerância',
              dataFimIso: '2026-12-19T17:00:00',
            ),
          ],
          'n-prazo': [
            _vinculo(
              taskId: 't-3',
              nome: 'Inspeção dentro da tolerância',
              dataFimIso: '2026-12-18T17:00:00',
            ),
          ],
        };

    testWidgets(
      'filtra Após tolerância (2), seleciona todas e desvincula em lote com atualização imediata (1440x900)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await prepararCapturaR3(tester, mesmoSemCaptura: true);
        final spy = _SpyNotaSAPService();

        await tester.pumpWidget(
          _wrapApp(
            child: NotasSAPView(
              modoVisualizacao: 'tabela',
              notasIniciais: criarNotas(),
              notasProgramadasIniciais: criarProgramadas(),
              notaSapService: spy,
              clock: () => DateTime(2026, 12, 10),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Após tolerância (2)'), findsOneWidget);
        expect(find.text('30001'), findsOneWidget);
        expect(find.text('30002'), findsOneWidget);
        expect(find.text('30003'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('notas_filtro_apos_tolerancia')));
        await tester.pumpAndSettle();

        expect(find.text('30001'), findsOneWidget);
        expect(find.text('30002'), findsOneWidget);
        expect(find.text('30003'), findsNothing);

        // Seleciona todas as filtradas pelo checkbox do cabeçalho da DataTable
        await tester.tap(find.byType(Checkbox).first);
        await tester.pumpAndSettle();

        final btnLote = find.byKey(const ValueKey('notas_lote_desvincular_btn'));
        expect(btnLote, findsOneWidget);
        expect(find.text('Desvincular (2)'), findsOneWidget);

        await capturarR3(
          tester,
          'notas-filtro-lote-desvincular',
          pasta: 'r30',
        );

        await tester.tap(btnLote);
        await tester.pumpAndSettle();
        expect(find.text('Desvincular notas selecionadas?'), findsOneWidget);

        await tester.tap(find.text('Desvincular (2)').last);
        await tester.pumpAndSettle();

        expect(spy.desvinculacoes, hasLength(2));
        expect(
          spy.desvinculacoes.map((d) => (d.notaId, d.taskId)).toSet(),
          {('n-atr-1', 't-1'), ('n-atr-2', 't-2')},
        );
        expect(find.text('2 vínculo(s) removido(s) com sucesso!'), findsOneWidget);
        expect(find.text('30001'), findsNothing);
        expect(find.text('30002'), findsNothing);
        expect(find.text('Nenhuma nota encontrada'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'desvincula uma nota individualmente pela coluna Ações',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await prepararCapturaR3(tester, mesmoSemCaptura: true);
        final spy = _SpyNotaSAPService();

        await tester.pumpWidget(
          _wrapApp(
            child: NotasSAPView(
              modoVisualizacao: 'tabela',
              notasIniciais: criarNotas(),
              notasProgramadasIniciais: criarProgramadas(),
              notaSapService: spy,
              clock: () => DateTime(2026, 12, 10),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('nota_tabela_desvincular_n-atr-1')));
        await tester.pumpAndSettle();

        expect(find.text('Desvincular Nota 30001?'), findsOneWidget);
        await tester.tap(find.text('Desvincular'));
        await tester.pumpAndSettle();

        expect(spy.desvinculacoes, [(taskId: 't-1', notaId: 'n-atr-1')]);
        expect(find.text('Após tolerância (1)'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('OrdemView — filtro Após tolerância e desvinculação', () {
    List<Ordem> criarOrdens() => [
          _ordem(id: 'o-atr-1', numero: '510001', tolerancia: DateTime(2026, 12, 14)),
          _ordem(id: 'o-atr-2', numero: '510002', tolerancia: DateTime(2026, 12, 15)),
          _ordem(id: 'o-prazo', numero: '510003', tolerancia: DateTime(2026, 12, 25)),
        ];

    Map<String, List<Map<String, dynamic>>> criarProgramadas() => {
          'o-atr-1': [
            _vinculo(
              taskId: 'to-1',
              nome: 'Manutenção trafo fora tolerância',
              dataFimIso: '2026-12-18T17:00:00',
            ),
          ],
          'o-atr-2': [
            _vinculo(
              taskId: 'to-2',
              nome: 'Ensaio disjuntor fora tolerância',
              dataFimIso: '2026-12-19T17:00:00',
            ),
          ],
          'o-prazo': [
            _vinculo(
              taskId: 'to-3',
              nome: 'Ensaio relé no prazo',
              dataFimIso: '2026-12-18T17:00:00',
            ),
          ],
        };

    testWidgets(
      'filtra Após tolerância (2), seleciona todas e desvincula em lote com atualização imediata (1440x900)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await prepararCapturaR3(tester, mesmoSemCaptura: true);
        final spy = _SpyOrdemService();

        await tester.pumpWidget(
          _wrapApp(
            child: OrdemView(
              modoVisualizacao: 'tabela',
              ordensIniciais: criarOrdens(),
              ordensProgramadasIniciais: criarProgramadas(),
              ordemService: spy,
              clock: () => DateTime(2026, 12, 10),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Após tolerância (2)'), findsOneWidget);
        expect(find.text('510001'), findsOneWidget);
        expect(find.text('510002'), findsOneWidget);
        expect(find.text('510003'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('ordens_filtro_apos_tolerancia')));
        await tester.pumpAndSettle();

        expect(find.text('510001'), findsOneWidget);
        expect(find.text('510002'), findsOneWidget);
        expect(find.text('510003'), findsNothing);

        await tester.tap(find.byType(Checkbox).first);
        await tester.pumpAndSettle();

        final btnLote = find.byKey(const ValueKey('ordens_lote_desvincular_btn'));
        expect(btnLote, findsOneWidget);
        expect(find.text('Desvincular (2)'), findsOneWidget);

        await capturarR3(
          tester,
          'ordens-filtro-lote-desvincular',
          pasta: 'r30',
        );

        await tester.tap(btnLote);
        await tester.pumpAndSettle();
        expect(find.text('Desvincular ordens selecionadas?'), findsOneWidget);

        await tester.tap(find.text('Desvincular (2)').last);
        await tester.pumpAndSettle();

        expect(spy.desvinculacoes, hasLength(2));
        expect(
          spy.desvinculacoes.map((d) => (d.ordemId, d.taskId)).toSet(),
          {('o-atr-1', 'to-1'), ('o-atr-2', 'to-2')},
        );
        expect(find.text('2 vínculo(s) removido(s) com sucesso!'), findsOneWidget);
        expect(find.text('510001'), findsNothing);
        expect(find.text('510002'), findsNothing);
        expect(find.text('Nenhuma ordem encontrada'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'desvincula uma ordem individualmente pela coluna Ações',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await prepararCapturaR3(tester, mesmoSemCaptura: true);
        final spy = _SpyOrdemService();

        await tester.pumpWidget(
          _wrapApp(
            child: OrdemView(
              modoVisualizacao: 'tabela',
              ordensIniciais: criarOrdens(),
              ordensProgramadasIniciais: criarProgramadas(),
              ordemService: spy,
              clock: () => DateTime(2026, 12, 10),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('ordem_tabela_desvincular_o-atr-1')));
        await tester.pumpAndSettle();

        expect(find.text('Desvincular Ordem 510001?'), findsOneWidget);
        await tester.tap(find.text('Desvincular'));
        await tester.pumpAndSettle();

        expect(spy.desvinculacoes, [(taskId: 'to-1', ordemId: 'o-atr-1')]);
        expect(find.text('Após tolerância (1)'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'mobile 390x844 (escala 1.6x) renderiza chip Após tolerância e desvinculação em Cards Escuro sem overflow',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await prepararCapturaR3(tester, mesmoSemCaptura: true);

        await tester.pumpWidget(
          _wrapApp(
            theme: TaskFlowTheme.dark(),
            textScale: 1.6,
            child: NotasSAPView(
              modoVisualizacao: 'cards',
              notasIniciais: [
                _nota(id: 'n-mob', numero: '39001', vencimento: DateTime(2026, 12, 14)),
              ],
              notasProgramadasIniciais: {
                'n-mob': [
                  _vinculo(
                    taskId: 't-mob',
                    nome: 'Troca isolador fora tolerância',
                    dataFimIso: '2026-12-18T17:00:00',
                  ),
                ],
              },
              clock: () => DateTime(2026, 12, 10),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('notas_filtro_apos_tolerancia')));
        await tester.pumpAndSettle();
        expect(find.text('Nota: 39001'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await capturarR3(
          tester,
          'notas-filtro-tolerancia-mobile',
          pasta: 'r30',
        );
      },
    );

    testWidgets(
      'contador Após tolerância respeita demais filtros (exclude-self) e erro na desvinculação não remove item',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final spyNotas = _SpyNotaSAPService()..falhar = true;
        final notas = [
          _nota(id: 'n-atr-1', numero: '30001', vencimento: DateTime(2026, 12, 14)),
          _nota(id: 'n-atr-2', numero: '30002', vencimento: DateTime(2026, 12, 15)),
        ];
        final progNotas = {
          'n-atr-1': [
            {
              'vinculo_id': 'v-1',
              'nota_sap_id': 'n-atr-1',
              'task_id': 't-1',
              'vinculado_em': DateTime(2026, 12, 1),
              'tarefa': {
                'id': 't-1',
                'tarefa': 'Troca de relé fora tolerância',
                'status': 'PROG',
                'data_inicio': '2026-12-16T08:00:00',
                'data_fim': '2026-12-18T17:00:00',
              },
            },
          ],
          'n-atr-2': [
            {
              'vinculo_id': 'v-2',
              'nota_sap_id': 'n-atr-2',
              'task_id': 't-2',
              'vinculado_em': DateTime(2026, 12, 1),
              'tarefa': {
                'id': 't-2',
                'tarefa': 'Ajuste de seccionadora fora tolerância',
                'status': 'PROG',
                'data_inicio': '2026-12-16T08:00:00',
                'data_fim': '2026-12-19T17:00:00',
              },
            },
          ],
        };

        await tester.pumpWidget(
          _wrapApp(
            child: NotasSAPView(
              modoVisualizacao: 'tabela',
              searchQuery: '30001',
              notasIniciais: notas,
              notasProgramadasIniciais: progNotas,
              notaSapService: spyNotas,
              clock: () => DateTime(2026, 12, 10),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Exclude-self: somente n-atr-1 casa com searchQuery '30001'
        expect(find.text('Após tolerância (1)'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('notas_filtro_apos_tolerancia')));
        await tester.pumpAndSettle();

        // Falha no serviço: exibe erro e preserva n-atr-1 + contador (1)
        await tester.tap(find.byKey(const ValueKey('nota_tabela_desvincular_n-atr-1')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Desvincular'));
        await tester.pumpAndSettle();

        expect(
          find.text('Não foi possível desvincular os itens selecionados. Tente novamente.'),
          findsOneWidget,
        );
        expect(find.text('30001'), findsOneWidget);
        expect(find.text('Após tolerância (1)'), findsOneWidget);

        // Recuperando o serviço: desvincula e zera o contador do recorte ativo
        spyNotas.falhar = false;
        await tester.tap(find.byKey(const ValueKey('nota_tabela_desvincular_n-atr-1')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Desvincular'));
        await tester.pumpAndSettle();

        expect(find.text('30001'), findsNothing);
        expect(find.text('Após tolerância'), findsOneWidget);
        expect(find.textContaining('Após tolerância ('), findsNothing);

        // Mesmo comportamento em OrdemView (exclude-self + falha + sucesso)
        final spyOrdens = _SpyOrdemService()..falhar = true;
        final ordens = [
          _ordem(id: 'o-atr-1', numero: '510001', tolerancia: DateTime(2026, 12, 14)),
          _ordem(id: 'o-atr-2', numero: '510002', tolerancia: DateTime(2026, 12, 15)),
        ];
        final progOrdens = {
          'o-atr-1': [
            {
              'vinculo_id': 'vo-1',
              'task_id': 'to-1',
              'vinculado_em': DateTime(2026, 12, 1),
              'ordem': ordens[0],
              'tarefa': {
                'id': 'to-1',
                'tarefa': 'Manutenção disjuntor fora tolerância',
                'status': 'PROG',
                'data_inicio': '2026-12-16T08:00:00',
                'data_fim': '2026-12-18T17:00:00',
              },
            },
          ],
          'o-atr-2': [
            {
              'vinculo_id': 'vo-2',
              'task_id': 'to-2',
              'vinculado_em': DateTime(2026, 12, 1),
              'ordem': ordens[1],
              'tarefa': {
                'id': 'to-2',
                'tarefa': 'Manutenção transformador fora tolerância',
                'status': 'PROG',
                'data_inicio': '2026-12-16T08:00:00',
                'data_fim': '2026-12-19T17:00:00',
              },
            },
          ],
        };

        await tester.pumpWidget(
          _wrapApp(
            child: OrdemView(
              modoVisualizacao: 'tabela',
              searchQuery: '510001',
              ordensIniciais: ordens,
              ordensProgramadasIniciais: progOrdens,
              ordemService: spyOrdens,
              clock: () => DateTime(2026, 12, 10),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Após tolerância (1)'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('ordens_filtro_apos_tolerancia')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('ordem_tabela_desvincular_o-atr-1')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Desvincular'));
        await tester.pumpAndSettle();

        expect(find.text('510001'), findsOneWidget);
        expect(find.text('Após tolerância (1)'), findsOneWidget);

        spyOrdens.falhar = false;
        await tester.tap(find.byKey(const ValueKey('ordem_tabela_desvincular_o-atr-1')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Desvincular'));
        await tester.pumpAndSettle();

        expect(find.text('510001'), findsNothing);
        expect(find.text('Após tolerância'), findsOneWidget);
        expect(find.textContaining('Após tolerância ('), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
