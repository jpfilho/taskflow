import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/nota_sap.dart';
import 'package:task2026/models/ordem.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/cluster_service.dart';
import 'package:task2026/models/task_sort_rule.dart';
import 'package:task2026/models/task_table_column.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/cluster_ativos_view.dart';
import 'package:task2026/widgets/common/task_sort_rules_dialog.dart';
import 'package:task2026/widgets/common/task_table_column_picker_dialog.dart';
import 'package:task2026/widgets/hourly_calendar_view.dart';
import 'package:task2026/widgets/linhas_transmissao_view.dart';

class _R48TileProvider extends TileProvider {
  _R48TileProvider();

  static final _tileBytes = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAIAAACQkWg2AAAAI0lEQVR4nGN89vYLAymAiSTVDKMaiANMRKqDg1ENxACSNQAAsFwC51v7riEAAAAASUVORK5CYII=',
  );

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(_tileBytes);
}

Widget _wrapTheme({
  required Widget child,
  ThemeData? theme,
  Size size = const Size(1280, 800),
  double textScale = 1.0,
}) {
  return MaterialApp(
    theme: theme ?? TaskFlowTheme.light(),
    home: MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: TextScaler.linear(textScale),
      ),
      child: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'R48 HourlyCalendarView Escuro em viewport estreita não estoura bloco curto',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final day = DateTime(2026, 8, 10);
      final task = Task(
        id: 't-hourly-1',
        status: 'PROGRAMADA',
        regional: 'R1',
        divisao: 'D1',
        locais: const ['SE-NORTE'],
        tipo: 'MANUTENCAO',
        tarefa: 'Inspeção muito extensa em barramento 500kV com descrição longa',
        coordenador: 'Coord R48',
        dataInicio: DateTime(2026, 8, 10, 9, 0),
        dataFim: DateTime(2026, 8, 10, 9, 20),
        ganttSegments: [
          GanttSegment(
            dataInicio: DateTime(2026, 8, 10, 9, 0),
            dataFim: DateTime(2026, 8, 10, 9, 20),
            label: 'Seg 1',
            tipo: 'EXECUCAO',
          ),
        ],
      );

      await tester.pumpWidget(
        _wrapTheme(
          theme: TaskFlowTheme.dark(),
          size: const Size(360, 640),
          child: Scaffold(
            body: HourlyCalendarView(
              tasks: [task],
              startDate: day,
              endDate: day,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.textContaining('Inspeção muito extensa em barramento'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'R48 TaskTableColumnPickerDialog salva preset sem dispose prematuro e aplica em Escuro',
    (tester) async {
      SharedPreferences.setMockInitialValues({'app_theme': AppTheme.dark.index});
      await ThemeService.loadTheme();
      tester.view.physicalSize = const Size(390, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await TaskTableColumnService.instance.loadColumns();

      await tester.pumpWidget(
        _wrapTheme(
          theme: TaskFlowTheme.dark(),
          size: const Size(390, 720),
          child: const Scaffold(
            body: TaskTableColumnPickerDialog(isMobile: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Salvar Seleção'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).last, 'Preset Escuro R48');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Salvar'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Preset Escuro R48'), findsOneWidget);
    },
  );

  testWidgets(
    'R48 TaskSortRulesDialog suporta viewport estreita com escala 2.0 sem overflow',
    (tester) async {
      SharedPreferences.setMockInitialValues({'app_theme': AppTheme.light.index});
      await ThemeService.loadTheme();
      await TaskSortService.instance.saveRules(const [
        TaskSortRule(column: 'LOCAL', ascending: true),
      ]);

      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _wrapTheme(
          theme: TaskFlowTheme.light(),
          size: const Size(320, 640),
          textScale: 2.0,
          child: const Scaffold(
            body: TaskSortRulesDialog(isMobile: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.widgetWithText(TFButton, 'Restaurar Padrão'), findsOneWidget);
      expect(find.widgetWithText(TFButton, 'Aplicar'), findsOneWidget);
    },
  );

  testWidgets(
    'R48 ClusterAtivosView executa _programarCluster exatamente 1x mesmo com rebuild do diálogo',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var createCalls = 0;
      var notaLinkCalls = 0;
      var ordemLinkCalls = 0;

      final cluster = AtivoCluster(
        localKey: 'SE-ALFA::SALA-01',
        local: 'SE-ALFA',
        sala: 'SALA-01',
        prioridadeCritica: 'Alta',
        estaProgramado: false,
        tarefasNotas: const {},
        tarefasOrdens: const {},
        notas: [
          NotaSAP(
            id: 'nota-1',
            nota: '10001',
            descricao: 'Nota R48',
            local: 'SE-ALFA',
            sala: 'SALA-01',
            textPrioridade: 'Alta',
            statusSistema: 'MSPN',
            statusUsuario: 'REGI',
            dataVencimento: DateTime(2026, 8, 20),
            diasRestantes: 5,
          ),
        ],
        ordens: [
          Ordem(
            id: 'ordem-1',
            ordem: '20001',
            textoBreve: 'Ordem R48',
            tipo: 'PREV',
            local: 'SE-ALFA',
            sala: 'SALA-01',
            statusSistema: 'LIB',
            statusUsuario: 'PRAP',
            inicioBase: DateTime(2026, 8, 12),
            fimBase: DateTime(2026, 8, 13),
          ),
        ],
      );

      final fakeTask = Task(
        id: 'task-r48-created',
        status: 'PROGRAMADA',
        regional: 'R1',
        divisao: 'D1',
        locais: const ['SE-ALFA'],
        tipo: 'MANUTENCAO',
        tarefa: 'Cluster ALFA',
        coordenador: 'Coord R48',
        dataInicio: DateTime(2026, 8, 12),
        dataFim: DateTime(2026, 8, 13),
      );

      await tester.pumpWidget(
        _wrapTheme(
          theme: TaskFlowTheme.light(),
          size: const Size(1280, 860),
          child: Scaffold(
            body: ClusterAtivosView(
              clustersLoader: ({required bool apenasNaoProgramados}) async =>
                  [cluster],
              canEditTasksLoader: () async => true,
              taskDialogBuilder: (
                context, {
                required DateTime startDate,
                required DateTime endDate,
                NotaSAP? notaSAP,
                Ordem? ordem,
              }) async =>
                  fakeTask,
              createTaskCallback: (task) async {
                createCalls++;
                await Future<void>.delayed(const Duration(milliseconds: 20));
                return task;
              },
              vincularNotaCallback: (taskId, notaId) async {
                notaLinkCalls++;
              },
              vincularOrdemCallback: (taskId, ordemId) async {
                ordemLinkCalls++;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final programarBtn = find.byKey(
        const ValueKey('cluster_programar_SE-ALFA::SALA-01'),
      );
      await tester.ensureVisible(programarBtn);
      await tester.tap(programarBtn);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(createCalls, 1);
      expect(notaLinkCalls, 1);
      expect(ordemLinkCalls, 1);
    },
  );

  testWidgets(
    'R48 LinhasTransmissaoView Escuro em 400px não estoura e descarta resposta atrasada ao trocar regional',
    (tester) async {
      tester.view.physicalSize = const Size(400, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final firstDivCompleter = Completer<List<Map<String, dynamic>>>();
      var divCalls = 0;

      await tester.pumpWidget(
        _wrapTheme(
          theme: TaskFlowTheme.dark(),
          size: const Size(400, 760),
          child: LinhasTransmissaoView(
            tileProvider: _R48TileProvider(),
            regionaisLoader: () async => const [
              {'id': 'r1', 'nome': 'Regional 1'},
              {'id': 'r2', 'nome': 'Regional 2'},
            ],
            divisoesLoader: (regionalId) async {
              divCalls++;
              if (divCalls == 1 && regionalId == 'r1') {
                return firstDivCompleter.future;
              }
              return [
                {'id': '$regionalId-div', 'nome': 'Divisão $regionalId'},
              ];
            },
            arquivosLoader: (_, _) async => const [],
            featuresLoader: (_) async => const [],
            eventosLoader: (_) async => const [],
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      // Abre dropdown Regional e seleciona Regional 2 antes da 1a chamada terminar
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Regional 2').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Completa chamada antiga de r1; não deve sobrescrever Divisão de r2
      firstDivCompleter.complete(const [
        {'id': 'r1-stale', 'nome': 'Divisão Antiga R1'},
      ]);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Divisão r2'), findsOneWidget);
      expect(find.text('Divisão Antiga R1'), findsNothing);
    },
  );
}
