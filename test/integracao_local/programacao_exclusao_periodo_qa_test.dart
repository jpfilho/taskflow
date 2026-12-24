import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import '../support/laboratorio_programacao.dart'
    show criarTarefasLaboratorio;
import 'package:task2026/main.dart' show MainScreen;
import 'package:task2026/services/auth_service_simples.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/services/usuario_service.dart';
import 'package:task2026/widgets/activity_gantt_view.dart';
import 'package:task2026/widgets/gantt_segment_widget.dart';

const _tarefaA = 'laboratorio-tarefa-a';

Finder _segmento(String rotulo) => find.byWidgetPredicate(
  (widget) =>
      widget is GanttSegmentWidget &&
      widget.task.id == _tarefaA &&
      widget.segment.label == rotulo,
);

Future<void> _aguardarQuadros(WidgetTester tester) async {
  for (var frame = 0; frame < 10; frame++) {
    await tester.pump(const Duration(milliseconds: 90));
  }
}

Future<void> _montar(WidgetTester tester, TaskService tarefas) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: TaskFlowTheme.light(),
      home: MainScreen(taskService: tarefas),
    ),
  );
  await _aguardarQuadros(tester);
}

Future<void> _pedirExclusao(WidgetTester tester, Finder segmento) async {
  await tester.longPress(segmento);
  await _aguardarQuadros(tester);
  await tester.tap(find.text('Excluir Período'));
  await _aguardarQuadros(tester);
}

Future<void> _desmontar(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await Supabase.instance.client.removeAllChannels();
  await tester.pump(const Duration(seconds: 6));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      anonKey: 'laboratorio-ficticio',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        localStorage: EmptyLocalStorage(),
      ),
      httpClient: MockClient(
        (request) async => http.Response(
          '[]',
          200,
          headers: {'content-type': 'application/json', 'content-range': '*/0'},
          request: request,
        ),
      ),
      debug: false,
    );
    await AuthServiceSimples().atualizarUsuarioAtual(
      Usuario(
        id: '00000000-0000-4000-8000-000000000087',
        email: 'laboratorio@taskflow.invalid',
        nome: 'Operador fictício',
        isRoot: true,
      ),
    );
  });

  testWidgets(
    'Excluir no Gantt unificado retira apenas A1 sem Atualizar dados',
    (tester) async {
      final tarefas = criarTarefasLaboratorio();
      await _montar(tester, tarefas);
      try {
        await _pedirExclusao(tester, _segmento('A1'));
        expect(find.textContaining('excluir o período "A1"'), findsOneWidget);
        await tester.tap(find.widgetWithText(ElevatedButton, 'Excluir'));
        await _aguardarQuadros(tester);
        final persistida = await tarefas.getTaskById(_tarefaA);
        expect(persistida!.ganttSegments.map((segmento) => segmento.label), [
          'A2',
          'A3',
        ]);
        expect(_segmento('A1'), findsNothing);
        expect(_segmento('A2'), findsOneWidget);
        expect(_segmento('A3'), findsOneWidget);
      } finally {
        await _desmontar(tester);
      }
    },
  );

  testWidgets(
    'Excluir o último período permanece bloqueado no Gantt unificado',
    (tester) async {
      final tarefas = criarTarefasLaboratorio();
      final original = (await tarefas.getTaskById(_tarefaA))!;
      await tarefas.updateTask(
        _tarefaA,
        original.copyWith(ganttSegments: [original.ganttSegments.last]),
      );
      await _montar(tester, tarefas);
      try {
        await _pedirExclusao(tester, _segmento('A3'));
        expect(
          find.text('Não é possível excluir o último período da tarefa!'),
          findsOneWidget,
        );
        expect(_segmento('A3'), findsOneWidget);
        expect(
          (await tarefas.getTaskById(_tarefaA))!.ganttSegments.single.label,
          'A3',
        );
      } finally {
        await _desmontar(tester);
      }
    },
  );

  testWidgets(
    'Duplicação na Programação grava a cópia sem as observações da original',
    (tester) async {
      final tarefas = criarTarefasLaboratorio();
      final original = (await tarefas.getTaskById(_tarefaA))!;
      await _montar(tester, tarefas);
      try {
        tester
            .widget<ActivityGanttView>(find.byType(ActivityGanttView))
            .onDuplicate!(original);
        await _aguardarQuadros(tester);
        final copia = (await tarefas.getAllTasks()).singleWhere(
          (tarefa) =>
              tarefa.id != original.id && tarefa.tarefa == original.tarefa,
        );
        expect(
          (await tarefas.getTaskById(_tarefaA))!.observacoes,
          'Observação exclusiva da tarefa original A.',
        );
        expect(copia.observacoes?.trim() ?? '', isEmpty);
      } finally {
        await _desmontar(tester);
      }
    },
  );

  testWidgets('Duplicação transfere a marcação em Selecionar pelo ID', (
    tester,
  ) async {
    final tarefas = criarTarefasLaboratorio();
    final original = (await tarefas.getTaskById(_tarefaA))!;
    final outra = (await tarefas.getTaskById('laboratorio-tarefa-b'))!;
    await _montar(tester, tarefas);
    Finder caixa(String id) =>
        find.byKey(ValueKey('task-batch-row-checkbox-$id'));
    bool? marcada(String id) => tester.widget<Checkbox>(caixa(id)).value;
    try {
      await tester.tap(find.byKey(const ValueKey('task-batch-toggle-select-btn')));
      await _aguardarQuadros(tester);
      await tester.tap(caixa(original.id));
      await tester.tap(caixa(outra.id));
      await _aguardarQuadros(tester);
      expect(marcada(original.id), isTrue);
      expect(marcada(outra.id), isTrue);
      tester
          .widget<ActivityGanttView>(find.byType(ActivityGanttView))
          .onDuplicate!(original);
      await _aguardarQuadros(tester);
      final copia = (await tarefas.getAllTasks()).singleWhere(
        (tarefa) => tarefa.tarefa == original.tarefa && tarefa.id != original.id,
      );
      expect(marcada(copia.id), isTrue, reason: 'Marcar o ID novo do serviço.');
      expect(marcada(original.id), isFalse);
      expect(marcada(outra.id), isTrue);
      expect(find.text('2 selecionadas'), findsOneWidget);
    } finally {
      await _desmontar(tester);
    }
  });

  testWidgets('Mover A2 pelo centro e redimensionar pela borda preserva A1 e A3', (
    tester,
  ) async {
    final tarefas = criarTarefasLaboratorio();
    final original = (await tarefas.getTaskById(_tarefaA))!;
    final periodo = original.ganttSegments[1];
    await _montar(tester, tarefas);
    try {
      Future<void> arrastarA2({required bool pelaBorda, required int dias}) async {
        final barra = _segmento('A2');
        final widget = tester.widget<GanttSegmentWidget>(barra);
        final gesto = tester.widget<GestureDetector>(
          find.descendant(
            of: barra,
            matching: find.byWidgetPredicate((w) => w is GestureDetector &&
                w.onPanStart != null && w.onPanEnd != null),
          ).first,
        );
        final inicio = Offset(
          pelaBorda ? widget.barWidth - 2 : widget.barWidth / 2,
          12,
        );
        final movimento = Offset(widget.dayWidth * dias, 0);
        gesto.onPanStart!(DragStartDetails(localPosition: inicio));
        gesto.onPanUpdate!(DragUpdateDetails(
          delta: movimento,
          globalPosition: inicio + movimento,
          localPosition: inicio + movimento,
        ));
        gesto.onPanEnd!(DragEndDetails());
        await _aguardarQuadros(tester);
        await tester.tap(find.widgetWithText(ElevatedButton, 'Salvar'));
        await _aguardarQuadros(tester);
      }

      await arrastarA2(pelaBorda: false, dias: -1);
      final movida = (await tarefas.getTaskById(_tarefaA))!;
      expect(movida.ganttSegments[1].dataInicio,
          periodo.dataInicio.subtract(const Duration(days: 1)));
      expect(movida.ganttSegments[1].dataFim,
          periodo.dataFim.subtract(const Duration(days: 1)));

      await arrastarA2(pelaBorda: true, dias: 1);
      final redimensionada = (await tarefas.getTaskById(_tarefaA))!;
      expect(redimensionada.ganttSegments[1].dataInicio,
          movida.ganttSegments[1].dataInicio);
      expect(redimensionada.ganttSegments[1].dataFim, periodo.dataFim);
      for (final index in [0, 2]) {
        expect(redimensionada.ganttSegments[index].dataInicio,
            original.ganttSegments[index].dataInicio);
        expect(redimensionada.ganttSegments[index].dataFim,
            original.ganttSegments[index].dataFim);
      }
      expect(redimensionada.observacoes, original.observacoes);
    } finally {
      await _desmontar(tester);
    }
  });

  testWidgets('Exclusão identifica a cópia pelo ID com dois títulos iguais', (
    tester,
  ) async {
    final tarefas = criarTarefasLaboratorio();
    final original = (await tarefas.getTaskById(_tarefaA))!;
    final copia = await tarefas.createTask(original);
    await _montar(tester, tarefas);
    try {
      Finder periodoDaCopia(String rotulo) => find.byWidgetPredicate(
        (widget) =>
            widget is GanttSegmentWidget &&
            widget.task.id == copia.id &&
            widget.segment.label == rotulo,
      );
      await _pedirExclusao(tester, periodoDaCopia('A1'));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Excluir'));
      await _aguardarQuadros(tester);
      expect(
        (await tarefas.getTaskById(
          _tarefaA,
        ))!.ganttSegments.map((seg) => seg.label),
        ['A1', 'A2', 'A3'],
      );
      expect(
        (await tarefas.getTaskById(
          copia.id,
        ))!.ganttSegments.map((seg) => seg.label),
        ['A2', 'A3'],
      );
      expect(_segmento('A1'), findsOneWidget);
      expect(periodoDaCopia('A1'), findsNothing);
    } finally {
      await _desmontar(tester);
    }
  });
}
