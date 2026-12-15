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
import 'package:task2026/models/equipe.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/task_form_dialog.dart';

import 'captura_r3.dart';

final inicio = DateTime(2026, 6, 15, 8);
final fim = DateTime(2026, 6, 16, 18);
const segmento = {'id': 'seg-ficticio', 'segmento': 'Proteção fictícia'};
const executorId = 'executor-ficticio';

Task tarefa({
  required String titulo,
  String id = 'edicao-ficticia',
  List<String> executorIds = const [executorId],
  List<String> equipeIds = const [],
  List<ExecutorPeriod>? executorPeriods,
}) => Task(
  id: id,
  tarefa: titulo,
  status: 'PROG',
  statusId: 'status-ficticio',
  regional: 'Regional fictícia',
  regionalId: 'reg-ficticia',
  divisao: 'Divisão fictícia',
  divisaoId: 'div-ficticia',
  segmentoId: 'seg-ficticio',
  tipo: 'PMP',
  coordenador: '',
  locais: const ['Base fictícia'],
  localIds: const ['local-ficticio'],
  executorIds: executorIds,
  equipeIds: equipeIds,
  dataInicio: inicio,
  dataFim: fim,
  observacoes: 'Observação original',
  executorPeriods: executorPeriods ?? [
    ExecutorPeriod(
      executorId: executorId,
      executorNome: 'Executor fictício',
      periods: [
        GanttSegment(
          dataInicio: inicio,
          dataFim: fim,
          label: 'Período de apoio fictício',
          tipo: 'OUT',
          tipoPeriodo: 'EXECUCAO',
        ),
      ],
    ),
  ],
);

Future<void> abrir(
  WidgetTester tester,
  List<Task?> resultados, {
  required int aba,
  Task? existente,
  Task? pai,
  Size viewport = const Size(1440, 900),
  double escala = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = viewport;
  addTearDown(tester.view.reset);
  await prepararCapturaR3(tester, mesmoSemCaptura: true);
  TaskService().initializeWithMockData([if (pai != null) pai]);
  final tema = TaskFlowTheme.light();
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: tema.copyWith(textTheme: tema.textTheme.apply(fontFamily: 'Roboto')),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(escala)),
      child: child!,
    ),
    home: Scaffold(body: Builder(builder: (context) => TextButton(
      onPressed: () async => resultados.add(await showDialog<Task>(
        context: context,
        builder: (_) => TaskFormDialog(
          startDate: inicio,
          endDate: fim,
          initialTabIndex: aba,
          task: existente,
          parentTaskId: pai?.id,
        ),
      )),
      child: const Text('Abrir teste'),
    ))),
  ));
  await tester.tap(find.text('Abrir teste'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> aguardarCarga(WidgetTester tester) async {
  // O fallback offline (ex.: frota local em SQLite) faz E/S real, que não avança
  // no relógio simulado do teste. Liberamos alguns ciclos reais antes de estabilizar.
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

Finder campo(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);

int abaVisivel(WidgetTester tester) => tester.widget<TabBar>(find.byType(TabBar).first).controller!.index;

Future<void> preencher(WidgetTester tester, String label, String valor) async {
  final controle = campo(label);
  await tester.ensureVisible(controle);
  await tester.enterText(controle, valor);
  await tester.pumpAndSettle();
}

Future<void> acionar(WidgetTester tester, String label) async {
  final controle = find.widgetWithText(ElevatedButton, label);
  await tester.tap(controle);
  await tester.pumpAndSettle();
}

Future<void> irPara(WidgetTester tester, String aba) async {
  final destino = find.descendant(
    of: find.byType(TabBar).first,
    matching: find.text(aba),
  );
  await tester.ensureVisible(destino);
  await tester.tap(destino);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Completer<void>? esperaCatalogo;
  var semRegional = false;
  var incluirEquipes = false;
  final chamadasDeEscrita = <http.Request>[];

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await ThemeService.saveTheme(AppTheme.light);
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      anonKey: 'formulario-validacao-fixture',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        localStorage: EmptyLocalStorage(),
      ),
      httpClient: MockClient((request) async {
        if (request.method != 'GET' && request.method != 'HEAD') {
          chamadasDeEscrita.add(request);
          return http.Response('{"message":"Gravação desativada no teste"}', 400, request: request);
        }
        final tabela = request.url.pathSegments.last;
        if (tabela == 'regionais') await esperaCatalogo?.future;
        final Object fixture = switch (tabela) {
          'status' => [{'id': 'status-ficticio', 'status': 'Programada', 'codigo': 'PROG'}],
          'regionais' when !semRegional => [
            {'id': 'reg-ficticia', 'regional': 'Regional fictícia', 'divisao': 'Divisão fictícia', 'empresa': 'Empresa fictícia'},
          ],
          'divisoes' => [{'id': 'div-ficticia', 'divisao': 'Divisão fictícia', 'regional_id': 'reg-ficticia'}],
          'segmentos' => [segmento],
          'divisoes_segmentos' => [{'segmentos': segmento}],
          'locais' => [{'id': 'local-ficticio', 'local': 'Base fictícia'}],
          'tipos_atividade' => [{'id': 'tipo-ficticio', 'codigo': 'PMP', 'descricao': 'Inspeção periódica'}],
          'equipes' when incluirEquipes => [
            {
              'id': 'equipe-ficticia',
              'nome': 'Equipe fictícia',
              'tipo': 'FIXA',
              'regional_id': 'reg-ficticia',
              'divisao_id': 'div-ficticia',
              'segmento_id': 'seg-ficticio',
              'ativo': true,
              'equipes_executores': [
                {
                  'executor_id': executorId,
                  'papel': 'EXECUTOR',
                  'executores': {'id': executorId, 'nome': 'Executor fictício'},
                },
              ],
            },
          ],
          'executores' when incluirEquipes => [
            {
              'id': executorId,
              'nome': 'Executor fictício',
              'divisao_id': 'div-ficticia',
              'executores_segmentos': [
                {'segmentos': segmento},
              ],
              'ativo': true,
            },
          ],
          _ => [],
        };
        return http.Response(
          jsonEncode(fixture),
          200,
          request: request,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
  });

  setUp(() {
    esperaCatalogo = null;
    semRegional = false;
    incluirEquipes = false;
    chamadasDeEscrita.clear();
  });
  tearDown(() => expect(chamadasDeEscrita, isEmpty));

  testWidgets('edição aberta em Observações bloqueia tarefa vazia e conserva o texto digitado', (tester) async {
    final resultados = <Task?>[];
    await abrir(tester, resultados, aba: 4, existente: tarefa(titulo: ''));
    await aguardarCarga(tester);
    expect(abaVisivel(tester), 4);
    expect(campo('Tarefa'), findsNothing);
    await preencher(tester, 'Observações', 'Observação fictícia revisada');
    await acionar(tester, 'Salvar');

    expect(resultados, isEmpty);
    expect(abaVisivel(tester), 0);
    expect(find.text('Campo obrigatório'), findsOneWidget);
    await capturarR3(tester, 'formulario-edicao-tarefa-obrigatoria', pasta: 'r22');

    await preencher(tester, 'Tarefa', 'Inspeção fictícia de equipamento');
    await irPara(tester, 'Obs.');
    expect(tester.widget<TextField>(campo('Observações')).controller!.text, 'Observação fictícia revisada');
    await acionar(tester, 'Salvar');
    final salvo = resultados.single!;
    expect(salvo.tarefa, 'Inspeção fictícia de equipamento');
    expect(salvo.observacoes, 'Observação fictícia revisada');
    expect(salvo.localIds, ['local-ficticio']);
    expect(salvo.executorIds, [executorId]);
    expect(salvo.executorPeriods.single.executorId, executorId);
  });

  testWidgets('edição iniciada em Datas impede devolver uma Regional indisponível', (tester) async {
    final resultados = <Task?>[];
    semRegional = true;
    await abrir(tester, resultados, aba: 3, existente: tarefa(titulo: 'Inspeção fictícia'));
    await aguardarCarga(tester);
    await acionar(tester, 'Salvar');
    expect(resultados, isEmpty);
    expect(abaVisivel(tester), 0);
    expect(find.text('Selecione uma regional'), findsOneWidget);
  });

  testWidgets('criar em Datas leva ao Local obrigatório no celular', (tester) async {
    final resultados = <Task?>[];
    await abrir(tester, resultados, aba: 3, viewport: const Size(390, 844), escala: 1.6);
    await aguardarCarga(tester);
    await acionar(tester, 'Criar');

    expect(resultados, isEmpty);
    expect(abaVisivel(tester), 0);
    expect(find.text('Selecione pelo menos um local'), findsOneWidget);
    await capturarR3(tester, 'formulario-criacao-local-obrigatorio', pasta: 'r22');

    final local = find.text('Local 1');
    await tester.ensureVisible(local);
    await tester.tap(local);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Base fictícia').last);
    await tester.pumpAndSettle();
    await preencher(tester, 'Tarefa', 'Inspeção fictícia');
    await irPara(tester, 'Datas');
    await acionar(tester, 'Criar');
    expect(resultados.single!.localIds, ['local-ficticio']);
    expect(resultados.single!.dataInicio, inicio);
  });

  testWidgets('subtarefa aguarda os catálogos e preserva os dados herdados', (tester) async {
    final resultados = <Task?>[];
    final pai = tarefa(id: 'pai-ficticio', titulo: 'Tarefa pai de teste');
    esperaCatalogo = Completer<void>();
    await abrir(tester, resultados, aba: 3, pai: pai);
    final botao = find.widgetWithText(ElevatedButton, 'Criar');
    expect(tester.widget<ElevatedButton>(botao).onPressed, isNull);
    expect(resultados, isEmpty);
    esperaCatalogo!.complete();
    await aguardarCarga(tester);
    await acionar(tester, 'Criar');
    expect(resultados, isEmpty);
    expect(abaVisivel(tester), 0);
    expect(find.text('Campo obrigatório'), findsOneWidget);

    await preencher(tester, 'Tarefa', 'Subtarefa de teste');
    await irPara(tester, 'Datas');
    await acionar(tester, 'Criar');
    final subtarefa = resultados.single!;
    expect(subtarefa.parentId, pai.id);
    expect(subtarefa.localIds, pai.localIds);
    expect(subtarefa.dataInicio, pai.dataInicio);
    expect(subtarefa.dataFim, pai.dataFim);
  });

  testWidgets('edição aberta em SAP exige Equipe em Responsáveis e salva após seleção', (tester) async {
    incluirEquipes = true;
    final resultados = <Task?>[];
    await abrir(
      tester,
      resultados,
      aba: 6,
      existente: tarefa(
        titulo: 'Inspeção fictícia',
        executorIds: const [],
        equipeIds: const ['equipe-indisponivel'],
        executorPeriods: const [],
      ),
    );
    await aguardarCarga(tester);
    expect(abaVisivel(tester), 6);

    await acionar(tester, 'Salvar');
    expect(resultados, isEmpty);
    expect(abaVisivel(tester), 1);
    expect(find.text('Confira a seleção de equipe em Responsáveis.'), findsOneWidget);
    expect(find.text('Selecione uma equipe'), findsWidgets);

    await tester.tap(find.byType(DropdownButtonFormField<Equipe>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Equipe fictícia').last);
    await tester.pumpAndSettle();

    tester.widget<TabBar>(find.byType(TabBar).first).controller!.animateTo(6);
    await tester.pumpAndSettle();
    await acionar(tester, 'Salvar');

    final salvo = resultados.single!;
    expect(salvo.tarefa, 'Inspeção fictícia');
    expect(salvo.executorIds, contains(executorId));
  });
}
