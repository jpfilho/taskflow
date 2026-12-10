import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task2026/config/supabase_config.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/frota_service.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/widgets/fleet_schedule_view.dart';

Widget _buildTestApp(
  Widget child, {
  ThemeData? theme,
  Size viewport = const Size(1440, 900),
}) {
  return MaterialApp(
    theme: theme ?? TaskFlowTheme.light(),
    home: Scaffold(
      body: SizedBox(
        width: viewport.width,
        height: viewport.height,
        child: child,
      ),
    ),
  );
}

Task _sampleFleetTask(DateTime start, DateTime end) {
  return Task(
    id: 'fleet-task-1',
    tarefa: 'Manutenção Preventiva LT 230kV',
    status: 'PROG',
    regional: 'Teresina',
    divisao: 'NEPTRFMT',
    tipo: 'MP',
    coordenador: 'Pereira',
    executor: 'João Pedro',
    frota: 'L200 Mark',
    dataInicio: start,
    dataFim: end,
    ganttSegments: [
      GanttSegment(
        tipo: 'TSD',
        tipoPeriodo: 'DESLOCAMENTO',
        label: 'Deslocamento',
        dataInicio: start,
        dataFim: start,
      ),
      GanttSegment(
        tipo: 'TSD',
        tipoPeriodo: 'EXECUCAO',
        label: 'Execução',
        dataInicio: start.add(const Duration(days: 1)),
        dataFim: end,
      ),
    ],
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    try {
      await SupabaseConfig.initialize();
    } catch (_) {}
  });

  group('FleetScheduleView — Renderização, Temas, Densidades e Escalas', () {
    testWidgets('renderiza sem erro ou overflow nos temas Claro, Escuro e AXIA (1440x900)', (tester) async {
      final start = DateTime(2026, 9, 1);
      final end = DateTime(2026, 9, 30); // 30 dias
      final task = _sampleFleetTask(DateTime(2026, 9, 5), DateTime(2026, 9, 10));

      for (final theme in [
        TaskFlowTheme.light(),
        TaskFlowTheme.dark(),
        TaskFlowTheme.axia(),
      ]) {
        await tester.pumpWidget(
          _buildTestApp(
            FleetScheduleView(
              taskService: TaskService(),
              frotaService: FrotaService(),
              startDate: start,
              endDate: end,
              filteredTasks: [task],
            ),
            theme: theme,
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('renderiza em 1366x768 com preferências salvas de split e escala temporal', (tester) async {
      SharedPreferences.setMockInitialValues({
        'fleet_split_table_width_v1': 560.0,
        'fleet_gantt_fit_mode_v1': 'fit',
      });
      final start = DateTime(2028, 2, 1);
      final end = DateTime(2028, 2, 29); // ano bissexto: 29 dias
      final task = _sampleFleetTask(DateTime(2028, 2, 10), DateTime(2028, 2, 14));

      await tester.pumpWidget(
        _buildTestApp(
          FleetScheduleView(
            taskService: TaskService(),
            frotaService: FrotaService(),
            startDate: start,
            endDate: end,
            filteredTasks: [task],
          ),
          viewport: const Size(1366, 768),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
    });

    testWidgets('respeita densidades do TFDS e períodos de 28 e 31 dias', (tester) async {
      SharedPreferences.setMockInitialValues({
        'fleet_gantt_fit_mode_v1': 'compact',
      });
      for (final pair in [
        (DateTime(2026, 2, 1), DateTime(2026, 2, 28), TFDensity.dense()),
        (DateTime(2026, 12, 1), DateTime(2026, 12, 31), TFDensity.comfortable()),
      ]) {
        await tester.pumpWidget(
          _buildTestApp(
            FleetScheduleView(
              taskService: TaskService(),
              frotaService: FrotaService(),
              startDate: pair.$1,
              endDate: pair.$2,
              filteredTasks: [_sampleFleetTask(pair.$1, pair.$1.add(const Duration(days: 3)))],
            ),
            theme: TaskFlowTheme.light(
              customExtension: TaskFlowThemeExtension.light(customDensity: pair.$3),
            ),
            viewport: const Size(1920, 1080),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      }
    });
  });
}
