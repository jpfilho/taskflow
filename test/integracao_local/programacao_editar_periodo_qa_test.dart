import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import '../support/laboratorio_programacao.dart';
import 'package:task2026/main.dart' show MainScreen;
import 'package:task2026/services/task_service.dart';
import 'package:task2026/widgets/activity_gantt_view.dart';
import 'package:task2026/widgets/task_form_dialog.dart';

class _SemBancoLocal extends PathProviderPlatform {
  @override
  Future<String?> getApplicationDocumentsPath() async =>
      throw UnsupportedError('O laboratório usa somente dados em memória.');
}

Future<void> _aguardar(WidgetTester tester) async {
  for (var frame = 0; frame < 12; frame++) {
    await tester.pump(const Duration(milliseconds: 90));
  }
}

Future<void> _acionar(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await _aguardar(tester);
}

Future<void> _montar(WidgetTester tester, TaskService tarefas) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('pt', 'BR')],
      locale: const Locale('pt', 'BR'),
      theme: TaskFlowTheme.light(),
      home: MainScreen(taskService: tarefas),
    ),
  );
  await _aguardar(tester);
}

Future<void> _aguardarFormulario(WidgetTester tester, Finder botao) async {
  for (var frame = 0; frame < 80; frame++) {
    if (tester.widget<ElevatedButton>(botao).onPressed != null) return;
    await tester.pump(const Duration(milliseconds: 250));
  }
  fail('Os catálogos fictícios não terminaram de carregar.');
}

Future<void> _selecionarViradaDeAno(WidgetTester tester) async {
  final seletor = find.byType(Dialog).last;
  Finder noSeletor(Finder alvo) => find.descendant(of: seletor, matching: alvo);
  await _acionar(tester, noSeletor(find.text('30')));
  await _acionar(tester, noSeletor(find.byTooltip('Próximo mês')));
  await _acionar(tester, noSeletor(find.text('3')));
  await _acionar(
    tester,
    noSeletor(find.widgetWithText(ElevatedButton, 'Salvar')).last,
  );
}

Future<void> _desmontar(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await Supabase.instance.client.removeAllChannels();
  await tester.pump(const Duration(seconds: 6));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final pathProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _SemBancoLocal();
    addTearDown(() => PathProviderPlatform.instance = pathProvider);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await initializeDateFormatting('pt_BR');
    await prepararBackendLaboratorio(Uri.parse('http://127.0.0.1:9'));
  });

  testWidgets('Editar A salva a virada de ano e mantém A2 e A3', (
    tester,
  ) async {
    final tarefas = criarTarefasLaboratorio();
    final original = (await tarefas.getTaskById('laboratorio-tarefa-a'))!;

    // Mantenha a entrada da referência em dezembro, independentemente do mês
    // em que a suíte for executada.
    DateTime emDezembro(DateTime data, String rotulo, {required bool fim}) {
      if (rotulo != 'A1') return DateTime(2026, 12, data.day);
      return DateTime(2026, 12, data.day, fim ? 17 : 8, 31, 27, 15, 9);
    }
    final periodosOriginais = original.ganttSegments
        .map(
          (periodo) => periodo.copyWith(
            dataInicio: emDezembro(periodo.dataInicio, periodo.label, fim: false),
            dataFim: emDezembro(periodo.dataFim, periodo.label, fim: true),
          ),
        )
        .toList();
    await tarefas.updateTask(
      original.id,
      original.copyWith(
        dataInicio: periodosOriginais.first.dataInicio,
        dataFim: periodosOriginais.last.dataFim,
        ganttSegments: periodosOriginais,
      ),
    );

    await _montar(tester, tarefas);

    try {
      Future<void> abrirDatas() async {
        final tarefa = (await tarefas.getTaskById(original.id))!;
        tester
            .widget<ActivityGanttView>(find.byType(ActivityGanttView))
            .onEdit!(tarefa);
        await _aguardar(tester);
        expect(find.byType(TaskFormDialog), findsOneWidget);
        await _acionar(tester, find.text('Datas').hitTestable());
      }

      await abrirDatas();
      await _acionar(tester, find.text('2/12/2026 - 3/12/2026'));
      await _selecionarViradaDeAno(tester);
      expect(find.text('30/12/2026 - 3/1/2027'), findsOneWidget);
      expect(
        (await tarefas.getTaskById(original.id))!.ganttSegments.first.dataFim,
        periodosOriginais.first.dataFim,
      );

      final salvarFormulario = find.widgetWithText(ElevatedButton, 'Salvar');
      await _aguardarFormulario(tester, salvarFormulario);
      await _acionar(tester, salvarFormulario);
      expect(find.text('Confira os campos destacados em Básicas.'), findsNothing);
      expect(find.byType(TaskFormDialog), findsNothing);
      final gravada = (await tarefas.getTaskById(original.id))!;
      expect(gravada.ganttSegments.map((periodo) => periodo.label), [
        'A1',
        'A2',
        'A3',
      ]);
      expect(
        gravada.ganttSegments.first.dataInicio,
        DateTime(2026, 12, 30, 8, 31, 27, 15, 9),
      );
      expect(
        gravada.ganttSegments.first.dataFim,
        DateTime(2027, 1, 3, 17, 31, 27, 15, 9),
      );
      for (final index in [1, 2]) {
        expect(
          gravada.ganttSegments[index].dataInicio,
          periodosOriginais[index].dataInicio,
        );
        expect(
          gravada.ganttSegments[index].dataFim,
          periodosOriginais[index].dataFim,
        );
      }

      await abrirDatas();
      expect(find.text('30/12/2026 - 3/1/2027'), findsOneWidget);
      expect(find.text('5/12/2026 - 6/12/2026'), findsOneWidget);
      expect(find.text('9/12/2026 - 10/12/2026'), findsOneWidget);
    } finally {
      await _desmontar(tester);
    }
  });

  testWidgets('Criar salva e reabre um período atravessando a virada de ano', (
    tester,
  ) async {
    const titulo = 'Teste fictício de virada de ano';
    final tarefas = criarTarefasLaboratorio();
    await _montar(tester, tarefas);
    try {
      await _acionar(tester, find.byTooltip('Criar'));
      expect(find.byType(TaskFormDialog), findsOneWidget);
      final criarFormulario = find.widgetWithText(ElevatedButton, 'Criar');
      await _aguardarFormulario(tester, criarFormulario);

      await _acionar(tester, find.text('Local 1'));
      await _acionar(tester, find.text('Unidade de teste').hitTestable());
      final campo = find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            (widget.decoration?.labelText?.startsWith('Tarefa') ?? false),
      );
      await tester.ensureVisible(campo);
      await tester.enterText(campo, titulo);
      await _aguardar(tester);
      await _acionar(tester, find.text('Datas').hitTestable());
      final card = find.ancestor(
        of: find.text('Período 1'),
        matching: find.byType(Card),
      );
      await _acionar(
        tester,
        find.descendant(
          of: card,
          matching: find.textContaining(RegExp(r'\d+/\d+/\d+ - \d+/\d+/\d+')),
        ),
      );

      // A Programação abre no mês atual. Navegue até dezembro da referência.
      final agora = DateTime.now();
      final mesesAteDezembro = (2026 - agora.year) * 12 + 12 - agora.month;
      for (var mes = 0; mes < mesesAteDezembro.abs(); mes++) {
        await _acionar(
          tester,
          find.byTooltip(mesesAteDezembro > 0 ? 'Próximo mês' : 'Mês anterior'),
        );
      }
      await _selecionarViradaDeAno(tester);
      await _acionar(tester, criarFormulario);
      expect(find.byType(TaskFormDialog), findsNothing);

      final criada = (await tarefas.getAllTasks()).singleWhere(
        (tarefa) => tarefa.tarefa == titulo,
      );
      expect(criada.locais, ['Unidade de teste']);
      expect(criada.dataInicio, DateTime(2026, 12, 30));
      expect(criada.dataFim, DateTime(2027, 1, 3));
      expect(criada.ganttSegments.single.dataInicio, criada.dataInicio);
      expect(criada.ganttSegments.single.dataFim, criada.dataFim);

      tester.widget<ActivityGanttView>(find.byType(ActivityGanttView)).onEdit!(
        criada,
      );
      await _aguardar(tester);
      await _acionar(tester, find.text('Datas').hitTestable());
      expect(find.text('30/12/2026 - 3/1/2027'), findsOneWidget);
    } finally {
      await _desmontar(tester);
    }
  });
}
