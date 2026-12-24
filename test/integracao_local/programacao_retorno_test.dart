import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/main.dart' show MainScreen;
import 'package:task2026/models/task.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/widgets/activity_gantt_view.dart';
import 'package:task2026/widgets/filter_bar.dart';
import 'package:task2026/widgets/header_bar.dart';
import 'package:task2026/widgets/multi_select_filter_dialog.dart';
import 'package:task2026/widgets/maintenance_calendar_view.dart';
import 'package:task2026/widgets/sidebar.dart';

import 'captura_r3.dart';

final inicioJunho = DateTime(2026, 6);
final fimJunho = DateTime(2026, 6, 30);
final inicioJulho = DateTime(2026, 7);
final fimJulho = DateTime(2026, 7, 31);

List<Task> tarefas(DateTime inicio, int quantidade) => List.generate(quantidade, (i) => Task(
  id: 'programacao-ficticia-${inicio.month}-$i',
  status: 'PROG', statusNome: 'Programado',
  regional: 'Regional fictícia', divisao: 'Divisão fictícia',
  locais: const ['Unidade fictícia'], tipo: 'MAN',
  tarefa: i == 0 ? 'Painel de inspeção' : 'Atividade fictícia $i',
  executores: const ['Executor fictício'],
  executor: 'Executor fictício', coordenador: 'Coordenação fictícia',
  dataInicio: inicio.add(const Duration(days: 2)),
  dataFim: inicio.add(const Duration(days: 3)),
));

class _TaskServiceDeNavegacao implements TaskService {
  _TaskServiceDeNavegacao(this.responder);
  final Future<List<Task>> Function(DateTime?, DateTime?, bool) responder;
  final consultas = <({DateTime? inicio, DateTime? fim, bool forcar})>[];

  @override
  Future<List<Task>> filterTasks({
    List<String>? status, List<String>? regional, List<String>? divisao,
    List<String>? local, List<String>? tipo, List<String>? executor,
    List<String>? coordenador, List<String>? frota,
    DateTime? dataInicioMin, DateTime? dataFimMax, bool forceRefresh = false,
  }) {
    consultas.add((inicio: dataInicioMin, fim: dataFimMax, forcar: forceRefresh));
    return responder(dataInicioMin, dataFimMax, forceRefresh);
  }

  @override
  Future<List<Task>> getSubtasks(String parentId) async => [];

  @override
  Future<Map<String, List<Task>>> getConcorrentesMesmoLocalPeriodo({
    required List<Task> minhasTarefas,
    required DateTime dataInicioMin,
    required DateTime dataFimMax,
  }) async => {};

  @override
  Future<({Map<String, int> notasNaoEncerradas, Map<String, int> ordensNaoEncerradas,
    Map<String, int> atsNaoEncerradas})> getEncerramentoSapPorTarefas(List<String> taskIds) async => (
      notasNaoEncerradas: <String, int>{},
      ordensNaoEncerradas: <String, int>{},
      atsNaoEncerradas: <String, int>{},
    );

  @override
  RealtimeChannel subscribeToTasks({
    required void Function(Task task) onUpsert,
    required void Function(String taskId) onDelete,
  }) => Supabase.instance.client.channel('tarefas-fixture-sem-inscricao');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

HeaderBar cabecalho(WidgetTester tester) => tester.widget(find.byType(HeaderBar));

List<String> idsVisiveis(WidgetTester tester) => tester
    .widget<ActivityGanttView>(find.byType(ActivityGanttView))
    .tasks.map((task) => task.id).toList();

Finder busca() => find.descendant(
  of: find.byType(HeaderBar).first,
  matching: find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.hintText == 'Buscar...',
  ),
);

Future<void> navegar(WidgetTester tester, int indice) async {
  tester.widget<Sidebar>(find.byType(Sidebar).first).onItemSelected!(indice);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> montar(
  WidgetTester tester,
  TaskService service, {
  Size viewport = const Size(1440, 900),
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: TaskFlowTheme.light(),
    home: MainScreen(taskService: service),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> desmontar(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  // O indicador de sincronização agenda uma última verificação de 5 s.
  await tester.pump(const Duration(seconds: 6));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      anonKey: 'programacao-navegacao-teste',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false, detectSessionInUri: false,
        localStorage: EmptyLocalStorage(),
      ),
      httpClient: MockClient((request) async {
        if (request.method == 'GET' || request.method == 'HEAD') {
          return http.Response(
            '[]', 200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }
        return http.Response('{"message":"A operação não está disponível no teste"}', 403);
      }),
    );
  });

  testWidgets('voltar de GTD, Frota e Equipe preserva o período e a lista carregada', (tester) async {
    final junho = tarefas(inicioJunho, 54);
    var consultouJunho = false;
    final service = _TaskServiceDeNavegacao((inicio, fim, forcar) async {
      if (inicio == inicioJunho && !consultouJunho) {
        consultouJunho = true;
        return junho;
      }
      return [];
    });
    await montar(tester, service);
    try {
      cabecalho(tester).onDateRangeChanged(inicioJunho, fimJunho);
      await tester.pumpAndSettle();
      final antes = idsVisiveis(tester);
      expect(antes, hasLength(junho.length));

      for (final rota in [25, 2, 1]) {
        await navegar(tester, rota);
        await navegar(tester, 0);
        expect(cabecalho(tester).startDate, inicioJunho);
        expect(cabecalho(tester).endDate, fimJunho);
        expect(idsVisiveis(tester), antes, reason: 'Volta da tela $rota');
      }
      expect(service.consultas.where((consulta) => consulta.inicio == inicioJunho), hasLength(1));
    } finally {
      await desmontar(tester);
    }
  });

  testWidgets('Filtro Tipo da Programação compara códigos completos', (
    tester,
  ) async {
    final base = tarefas(inicioJunho, 5);
    final junho = [
      base[0].copyWith(tipo: 'MP'),
      base[1].copyWith(tipo: 'COMPENSACAO'),
      base[2].copyWith(tipo: 'PMP'),
      base[3].copyWith(tipo: ' mP, INSPECAO '),
      base[4].copyWith(tipo: 'INSPECAO'),
    ];
    final service = _TaskServiceDeNavegacao((inicio, _, _) async {
      return inicio == inicioJunho ? junho : [];
    });

    final campoTipo = find.descendant(
      of: find.byType(FilterBar),
      matching: find.text('TIPO'),
    );
    final dialogo = find.byType(MultiSelectFilterDialog);
    Finder botao(String texto) => find.descendant(
      of: dialogo,
      matching: find.text(texto),
    );
    Future<void> abrirFiltro() async {
      await tester.ensureVisible(campoTipo);
      await tester.tap(campoTipo);
      await tester.pumpAndSettle();
    }

    Future<void> aplicar() async {
      await tester.tap(botao('Aplicar'));
      await tester.pumpAndSettle();
    }

    await montar(tester, service);
    try {
      cabecalho(tester).onDateRangeChanged(inicioJunho, fimJunho);
      await tester.pumpAndSettle();
      expect(idsVisiveis(tester), unorderedEquals(junho.map((t) => t.id)));

      await abrirFiltro();
      await tester.tap(botao('MP'));
      await aplicar();
      expect(idsVisiveis(tester), unorderedEquals([base[0].id, base[3].id]));

      await abrirFiltro();
      await tester.tap(botao('COMPENSACAO'));
      await aplicar();
      expect(
        idsVisiveis(tester),
        unorderedEquals([base[0].id, base[1].id, base[3].id]),
      );

      await abrirFiltro();
      await tester.tap(botao('Desmarcar Todos'));
      await aplicar();
      expect(idsVisiveis(tester), unorderedEquals(junho.map((t) => t.id)));
    } finally {
      await desmontar(tester);
    }
  });

  testWidgets('uma busca de Equipe não encobre a busca da Programação', (tester) async {
    final junho = tarefas(inicioJunho, 54);
    final service = _TaskServiceDeNavegacao((inicio, _, _) async =>
      inicio == inicioJunho ? junho : []);
    await montar(tester, service);
    try {
      cabecalho(tester).onDateRangeChanged(inicioJunho, fimJunho);
      await tester.pumpAndSettle();
      await tester.enterText(busca(), 'Painel');
      await tester.pumpAndSettle();
      final filtradas = idsVisiveis(tester);
      expect(filtradas, hasLength(1));

      await navegar(tester, 1);
      await tester.enterText(busca(), 'compensação');
      await tester.pump();
      await navegar(tester, 0);
      expect(tester.widget<TextField>(busca()).controller?.text, 'Painel');
      expect(idsVisiveis(tester), filtradas);
    } finally {
      await desmontar(tester);
    }
  });

  testWidgets('resultado tardio de outro período não substitui o vazio válido da consulta atual', (tester) async {
    final respostaJunho = Completer<List<Task>>();
    final respostaJulho = Completer<List<Task>>();
    final service = _TaskServiceDeNavegacao((inicio, _, _) {
      if (inicio == inicioJunho) return respostaJunho.future;
      if (inicio == inicioJulho) return respostaJulho.future;
      return Future.value([]);
    });
    await montar(tester, service);
    try {
      cabecalho(tester).onDateRangeChanged(inicioJunho, fimJunho);
      await tester.pump();
      cabecalho(tester).onDateRangeChanged(inicioJulho, fimJulho);
      respostaJulho.complete([]);
      await tester.pumpAndSettle();
      expect(idsVisiveis(tester), isEmpty);

      respostaJunho.complete(tarefas(inicioJunho, 3));
      await tester.pumpAndSettle();
      expect(cabecalho(tester).startDate, inicioJulho);
      expect(idsVisiveis(tester), isEmpty);
    } finally {
      await desmontar(tester);
    }
  });

  for (final size in [const Size(1440, 900), const Size(390, 844)]) {
    testWidgets('Calendário abre no período e navega sem alterar a Programação em ${size.width}', (tester) async {
      final service = _TaskServiceDeNavegacao((inicio, _, _) async =>
          inicio == inicioJunho ? tarefas(inicioJunho, 1) : []);
      await prepararCapturaR3(tester, mesmoSemCaptura: size.width == 390);
      await montar(tester, service, viewport: size);
      try {
        cabecalho(tester).onViewModeChanged!('calendar');
        await tester.pumpAndSettle();
        cabecalho(tester).onDateRangeChanged(inicioJunho, fimJunho);
        await tester.pumpAndSettle();
        expect(find.byType(MaintenanceCalendarView), findsOneWidget);
        expect(find.text('Junho 2026'), findsOneWidget);
        await capturarR3(tester, 'atividades-calendario-junho', pasta: 'r18');

        await tester.tap(find.byTooltip('Próximo mês'));
        await tester.pumpAndSettle();
        expect(find.text('Julho 2026'), findsOneWidget);
        expect(find.text('Este mês está fora do período da Programação.'), findsOneWidget);
        expect(cabecalho(tester).startDate, inicioJunho);
        expect(service.consultas.where((consulta) => consulta.inicio == inicioJulho), isEmpty);
        await capturarR3(tester, 'atividades-calendario-fora-do-periodo', pasta: 'r18');

        await cabecalho(tester).onRefreshAtividades!();
        await tester.pumpAndSettle();
        expect(find.text('Julho 2026'), findsOneWidget);
        expect(service.consultas.last.inicio, inicioJunho);
        expect(service.consultas.last.forcar, isTrue);

        await tester.tap(find.text('Voltar ao período'));
        await tester.pumpAndSettle();
        expect(find.text('Junho 2026'), findsOneWidget);

        cabecalho(tester).onDateRangeChanged(DateTime(2026, 6, 10), DateTime(2026, 7, 16));
        await tester.pumpAndSettle();
        expect(find.text('O período da Programação cobre parte deste mês.'), findsOneWidget);
      } finally {
        await desmontar(tester);
      }
    });
  }

  testWidgets('Calendário mostra carga e recupera falha ao trocar o período', (tester) async {
    await prepararCapturaR3(tester);
    final respostaJulho = Completer<List<Task>>();
    var consultasJulho = 0;
    final service = _TaskServiceDeNavegacao((inicio, _, _) async {
      if (inicio == inicioJunho) return tarefas(inicioJunho, 1);
      if (inicio == inicioJulho) {
        if (++consultasJulho == 1) return respostaJulho.future;
        return tarefas(inicioJulho, 1);
      }
      return [];
    });
    await montar(tester, service);
    try {
      cabecalho(tester).onViewModeChanged!('calendar');
      cabecalho(tester).onDateRangeChanged(inicioJunho, fimJunho);
      await tester.pumpAndSettle();
      expect(find.text('Junho 2026'), findsOneWidget);

      cabecalho(tester).onDateRangeChanged(inicioJulho, fimJulho);
      await tester.pump();
      expect(find.text('Julho 2026'), findsOneWidget);
      final calendario = find.byType(MaintenanceCalendarView);
      expect(tester.widget<MaintenanceCalendarView>(calendario).filteredTasks, isEmpty);
      expect(find.descendant(
        of: calendario,
        matching: find.byType(CircularProgressIndicator),
      ), findsOneWidget);

      respostaJulho.completeError(StateError('Falha fictícia do período'));
      await tester.pumpAndSettle();
      expect(find.text('Não foi possível carregar as atividades do período.'), findsOneWidget);
      await capturarR3(tester, 'atividades-calendario-falha-na-consulta', pasta: 'r18');
      await tester.tap(find.text('Tentar novamente'));
      await tester.pumpAndSettle();
      expect(consultasJulho, 2);
      expect(
        tester.widget<MaintenanceCalendarView>(calendario).filteredTasks!.single.dataInicio.month,
        7,
      );
      expect(find.text('Julho 2026'), findsOneWidget);
    } finally {
      await desmontar(tester);
    }
  });
}
