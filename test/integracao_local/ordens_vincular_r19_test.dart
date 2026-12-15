import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/auth_cache_service.dart';
import 'package:task2026/services/auth_service_simples.dart';
import 'package:task2026/services/ordem_service.dart';
import 'package:task2026/services/usuario_service.dart';
import 'package:task2026/widgets/ordem_view.dart';
import 'package:task2026/widgets/ordem_visao_mensal_view.dart';
import 'package:task2026/widgets/task_selection_dialog.dart';

import 'captura_r3.dart';

final ordens = [
  Ordem(
    id: 'ordem-a',
    ordem: '400000001',
    local: 'Subestação A',
    statusSistema: 'ABER',
  ),
  Ordem(
    id: 'ordem-b',
    ordem: '400000002',
    local: 'Subestação A',
    statusSistema: 'ABER',
  ),
  Ordem(id: 'ordem-c', ordem: '400000003', statusSistema: 'ABER'),
];

Map<String, dynamic> tarefa(
  String id,
  String local, {
  String regional = 'regional-ficticia',
}) => {
  'id': id,
  'tarefa': id,
  'tipo': 'PMP',
  'coordenador': 'Equipe fictícia',
  'regional_id': regional,
  'divisao_id': 'divisao-ficticia',
  'segmento_id': 'segmento-ficticio',
  'status': {'codigo': 'PROG', 'status': 'Programada'},
  'tasks_locais': [
    {
      'locais': {'id': 'local-ficticio', 'local': local},
    },
  ],
  'data_inicio': '2026-06-15T08:00:00',
  'data_fim': '2026-06-16T18:00:00',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final chamadas = <http.Request>[];
  Completer<void>? espera;
  var falhaVinculos = false;
  var vinculosComPaginacao = false;
  var tarefasVazias = false;
  var confirmarVinculo = false;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      anonKey: 'ordens-ficticias',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        localStorage: EmptyLocalStorage(),
      ),
      httpClient: MockClient((request) async {
        chamadas.add(request);
        http.Response resposta(Object body, [int status = 200]) =>
            http.Response(
              jsonEncode(body),
              status,
              request: request,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
        if (request.method == 'POST' && confirmarVinculo) {
          expect(request.url.pathSegments.last, 'tasks_ordens');
          expect(jsonDecode(request.body), {
            'task_id': 'Inspeção disponível',
            'ordem_id': 'ordem-a',
          });
          return resposta([
            {'id': 'vinculo-ficticio'},
          ], 201);
        }
        expect(request.method, 'GET');
        final params = request.url.queryParameters;
        switch (request.url.pathSegments.last) {
          case 'ordens':
            return resposta(
              params['select'] == 'id'
                  ? [
                      {'id': 'ordem-a'},
                    ]
                  : [],
            );
          case 'tasks':
            if (params['select'] == 'id') {
              return resposta([
                {'id': 'Inspeção disponível'},
              ]);
            }
            await espera?.future;
            return resposta(
              tarefasVazias
                  ? []
                  : [
                      tarefa('Inspeção disponível', 'Subestação A'),
                      tarefa('Inspeção vinculada A', 'Subestação A'),
                      tarefa('Inspeção vinculada B', 'Subestação A'),
                      tarefa('Inspeção de outro local', 'Subestação B'),
                      tarefa(
                        'Inspeção fora do perfil',
                        'Subestação A',
                        regional: 'outra-regional',
                      ),
                    ],
            );
          case 'tasks_ordens':
            if (params.containsKey('task_id')) return resposta([]);
            if (falhaVinculos) {
              return resposta({
                'message': 'Falha fictícia de vínculos',
                'code': '57014',
              }, 400);
            }
            if (vinculosComPaginacao) {
              return resposta(
                params['offset'] == '100'
                    ? [
                        {'task_id': 'tarefa-tardia'},
                      ]
                    : [
                        for (var i = 0; i < 100; i++) {'task_id': 'tarefa-$i'},
                      ],
              );
            }
            final filtro = params['ordem_id'] ?? '';
            return resposta([
              if (filtro.contains('ordem-a'))
                {'task_id': 'Inspeção vinculada A'},
              if (filtro.contains('ordem-b'))
                {'task_id': 'Inspeção vinculada B'},
            ]);
          default:
            return resposta([]);
        }
      }),
    );
    await AuthCacheService().saveUser(
      Usuario(
        id: 'ficticio',
        email: 'auditoria@example.invalid',
        regionalIds: ['regional-ficticia'],
        divisaoIds: ['divisao-ficticia'],
        segmentoIds: ['segmento-ficticio'],
      ),
    );
    expect(await AuthServiceSimples().restoreSession(), isTrue);
  });

  setUp(() {
    chamadas.clear();
    espera = null;
    falhaVinculos = false;
    vinculosComPaginacao = false;
    tarefasVazias = false;
    confirmarVinculo = false;
  });

  Future<void> montar(
    WidgetTester tester, {
    String modo = 'cards',
    Size size = const Size(1440, 900),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await prepararCapturaR3(tester, mesmoSemCaptura: true);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: TaskFlowTheme.light(),
        home: Scaffold(
          body: OrdemView(modoVisualizacao: modo, ordensIniciais: ordens),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> concluirConsulta(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 250));
    final buscando = find.text('Buscando tarefas disponíveis para vincular…');
    for (
      var tentativa = 0;
      tentativa < 100 && buscando.evaluate().isNotEmpty;
      tentativa++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(
      buscando,
      findsNothing,
      reason: chamadas.map((r) => r.url.pathSegments.last).join(', '),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  Finder vincularCard(String id) =>
      find.byKey(ValueKey('ordem_card_btn_vincular_$id'));
  TaskSelectionDialog seletor(WidgetTester tester) =>
      tester.widget(find.byType(TaskSelectionDialog));

  Future<void> abrirCard(WidgetTester tester, String id) async {
    final ordem = ordens.singleWhere((ordem) => ordem.id == id);
    final card = find.text('Ordem: ${ordem.ordem}');
    await tester.ensureVisible(card);
    final acionador = vincularCard(id);
    if (acionador.evaluate().isEmpty) {
      await tester.tap(card);
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(acionador);
    await tester.tap(acionador);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
  }

  testWidgets(
    'Cards abre durante espera e conserva o local e os vínculos da ordem',
    (tester) async {
      await montar(tester);
      espera = Completer<void>();
      await abrirCard(tester, 'ordem-a');

      expect(
        find.text('Buscando tarefas disponíveis para vincular…'),
        findsOneWidget,
      );
      expect(find.text('Cancelar'), findsOneWidget);
      await capturarR3(tester, 'ordens-vinculo-carregando', pasta: 'r19');
      espera!.complete();
      await tester.pump();
      await concluirConsulta(tester);
      expect(
        seletor(tester).tasks.map((task) => task.tarefa),
        unorderedEquals(['Inspeção disponível', 'Inspeção vinculada B']),
      );
      expect(
        chamadas.map((r) => r.url.pathSegments.last),
        unorderedEquals(['tasks', 'tasks_ordens']),
      );
      await capturarR3(
        tester,
        'ordens-vinculo-tarefas-elegiveis',
        pasta: 'r19',
      );
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.byType(TaskSelectionDialog), findsNothing);
    },
  );

  testWidgets(
    'falha dos vínculos bloqueia a seleção e nova tentativa recupera em celular',
    (tester) async {
      await montar(tester, size: const Size(390, 844));
      falhaVinculos = true;
      await abrirCard(tester, 'ordem-a');
      await tester.pump();
      await concluirConsulta(tester);

      expect(find.text('Não foi possível buscar as tarefas.'), findsOneWidget);
      expect(find.byType(TaskSelectionDialog), findsNothing);
      await capturarR3(tester, 'ordens-vinculo-tentar-novamente', pasta: 'r19');
      falhaVinculos = false;
      await tester.tap(find.text('Tentar novamente'));
      await tester.pump();
      await concluirConsulta(tester);
      expect(
        seletor(tester).tasks.map((task) => task.tarefa),
        unorderedEquals(['Inspeção disponível', 'Inspeção vinculada B']),
      );
      expect(
        chamadas.where((r) => r.url.pathSegments.last == 'tasks_ordens'),
        hasLength(2),
      );
    },
  );

  testWidgets('Tabela filtra os vínculos de todo o lote em uma consulta', (
    tester,
  ) async {
    await montar(tester, modo: 'tabela', size: const Size(1920, 1000));
    final caixas = find.descendant(
      of: find.byType(DataTable),
      matching: find.byType(Checkbox),
    );
    for (final caixa in [caixas.at(1), caixas.at(2)]) {
      await tester.ensureVisible(caixa);
      await tester.tap(caixa);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    final acionador = find.byTooltip('Vincular a Tarefa').first;
    await tester.ensureVisible(acionador);
    await tester.tap(acionador);
    await tester.pump();
    await concluirConsulta(tester);

    expect(seletor(tester).tasks.map((task) => task.tarefa), [
      'Inspeção disponível',
    ]);
    final consulta = chamadas.singleWhere(
      (r) => r.url.pathSegments.last == 'tasks_ordens',
    );
    final filtro = consulta.url.queryParameters['ordem_id'];
    expect(filtro, contains('ordem-a'));
    expect(filtro, contains('ordem-b'));
    expect(filtro, isNot(contains('ordem-c')));
  });

  testWidgets('sem local admite todos os locais e vazio real oferece Fechar', (
    tester,
  ) async {
    await montar(tester);
    await abrirCard(tester, 'ordem-c');
    await tester.pump();
    await concluirConsulta(tester);
    expect(seletor(tester).tasks, hasLength(4));
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    tarefasVazias = true;
    await abrirCard(tester, 'ordem-c');
    await tester.pump();
    await concluirConsulta(tester);
    expect(
      find.text('Não há tarefas disponíveis para vincular.'),
      findsOneWidget,
    );
    expect(find.text('Tentar novamente'), findsNothing);
    expect(find.text('Fechar'), findsOneWidget);
  });

  testWidgets(
    'Mês a Mês encaminha a ação para o seletor e cancela antes de gravar',
    (tester) async {
      await montar(tester, modo: 'mensal');
      final mensal = tester.widget<OrdemVisaoMensalView>(
        find.byType(OrdemVisaoMensalView),
      );
      mensal.onVincularTarefa!(ordens.first);
      await concluirConsulta(tester);
      expect(
        seletor(tester).tasks.map((tarefa) => tarefa.tarefa),
        contains('Inspeção disponível'),
      );
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(chamadas.every((r) => r.method == 'GET'), isTrue);
    },
  );

  testWidgets('Cards só grava o vínculo após a confirmação no seletor', (
    tester,
  ) async {
    await montar(tester);
    await abrirCard(tester, 'ordem-a');
    await concluirConsulta(tester);
    final tarefa = seletor(
      tester,
    ).tasks.firstWhere((t) => t.tarefa == 'Inspeção disponível');
    final radio = find.byWidgetPredicate(
      (widget) => widget is Radio<Task> && widget.value == tarefa,
    );
    await tester.ensureVisible(radio);
    await tester.tap(radio);
    await tester.pump();
    expect(chamadas.where((r) => r.method == 'POST'), isEmpty);

    confirmarVinculo = true;
    await tester.tap(find.text('Vincular Selecionados'));
    await tester.pumpAndSettle();
    expect(chamadas.where((r) => r.method == 'POST'), hasLength(1));
    expect(
      find.text(
        'Ordem 400000001 vinculada à tarefa "Inspeção disponível" com sucesso!',
      ),
      findsOneWidget,
    );
  });

  test(
    'repo continua a leitura de vínculos além da primeira página e separa lotes',
    () async {
      vinculosComPaginacao = true;
      final ordemIds = [for (var i = 0; i < 51; i++) 'ordem-$i'];
      final tarefas = await OrdemService().getTarefasPorOrdens(ordemIds);
      expect(tarefas, hasLength(101));
      expect(tarefas, contains('tarefa-tardia'));

      final filtros = chamadas.map((r) => r.url.queryParameters).toList();
      expect(filtros.map((filtro) => filtro['offset']), [
        '0',
        '100',
        '0',
        '100',
      ]);
      expect(filtros.first['ordem_id'], isNot(contains('ordem-50')));
      expect(filtros.last['ordem_id'], contains('ordem-50'));
      expect(filtros.last['ordem_id'], isNot(contains('ordem-49')));
    },
  );
}
