import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/anexo.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/anexo_service.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/widgets/maintenance_calendar_view.dart';
import '../helpers/real_font_loader.dart';

ThemeData _withRealFonts(ThemeData base) => base.copyWith(
  textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
  primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'Roboto'),
);

Finder _dayCell(String day) {
  return find
      .ancestor(of: find.text(day), matching: find.byType(InkWell))
      .first;
}

class _TarefasDoCalendario implements TaskService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _AgendaSemAnexos implements AnexoService {
  @override
  Future<List<Anexo>> getAnexosByTaskId(
    String taskId, {
    bool propagarFalha = false,
  }) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Future<void> pumpAugust2026(WidgetTester tester, List<Task> tasks) async {
    await tester.runAsync(() async => loadRealTestFonts());
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final period = DateTimeRange(
      start: DateTime(2026, 8, 1),
      end: DateTime(2026, 8, 31),
    );

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _withRealFonts(TaskFlowTheme.light()),
        home: Scaffold(
          body: MaintenanceCalendarView(
            taskService: _TarefasDoCalendario(),
            filteredTasks: tasks,
            periodoProgramacao: period,
            anexoService: _AgendaSemAnexos(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.pumpAndSettle();
  }

  testWidgets(
    'Frente 3A (_getTasksForMonth): inclui último dia com horários distintos (10 18h → 11 12h) e início após meia-noite no dia 31',
    (tester) async {
      final segCrossHour = Task(
        id: 't-seg-hour',
        status: 'PROG',
        regional: 'PI',
        divisao: 'NEPTRFMT',
        coordenador: 'COORD',
        locais: const ['TSD'],
        tipo: 'MP',
        tarefa: 'SEG-10-11',
        dataInicio: DateTime(2026, 8, 10, 18, 0),
        dataFim: DateTime(2026, 8, 11, 12, 0),
        ganttSegments: [
          GanttSegment(
            dataInicio: DateTime(2026, 8, 10, 18, 0),
            dataFim: DateTime(2026, 8, 11, 12, 0),
            label: 'Exec',
            tipo: 'OUT',
            tipoPeriodo: 'EXECUCAO',
          ),
        ],
      );
      final fbCrossHour = Task(
        id: 't-fb-hour',
        status: 'ANDA',
        regional: 'PI',
        divisao: 'NEPTRFMT',
        coordenador: 'COORD',
        locais: const ['BPE'],
        tipo: 'MC',
        tarefa: 'FB-10-11',
        dataInicio: DateTime(2026, 8, 10, 18, 0),
        dataFim: DateTime(2026, 8, 11, 12, 0),
      );
      final lastDaySeg = Task(
        id: 't-last-seg',
        status: 'PROG',
        regional: 'PI',
        divisao: 'NEPTRFMT',
        coordenador: 'COORD',
        locais: const ['TSD'],
        tipo: 'MP',
        tarefa: 'SEG-31-NOITE',
        dataInicio: DateTime(2026, 8, 31, 8, 0),
        dataFim: DateTime(2026, 8, 31, 17, 0),
        ganttSegments: [
          GanttSegment(
            dataInicio: DateTime(2026, 8, 31, 8, 0),
            dataFim: DateTime(2026, 8, 31, 17, 0),
            label: 'Exec',
            tipo: 'OUT',
            tipoPeriodo: 'EXECUCAO',
          ),
        ],
      );
      final lastDayFb = Task(
        id: 't-last-fb',
        status: 'CONC',
        regional: 'PI',
        divisao: 'NEPTRFMT',
        coordenador: 'COORD',
        locais: const ['TSD'],
        tipo: 'INS',
        tarefa: 'FB-31-TARDE',
        dataInicio: DateTime(2026, 8, 31, 14, 0),
        dataFim: DateTime(2026, 8, 31, 19, 0),
      );

      await pumpAugust2026(tester, [
        segCrossHour,
        fbCrossHour,
        lastDaySeg,
        lastDayFb,
      ]);

      // Original hours remain untouched
      expect(segCrossHour.dataInicio.hour, 18);
      expect(segCrossHour.dataFim.hour, 12);
      expect(segCrossHour.ganttSegments.first.dataInicio.hour, 18);
      expect(segCrossHour.ganttSegments.first.dataFim.hour, 12);

      // Day 10 and Day 11 must both contain SEG-10-11 and FB-10-11
      expect(
        find.descendant(of: _dayCell('10'), matching: find.text('SEG-10-11')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _dayCell('10'), matching: find.text('FB-10-11')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _dayCell('11'), matching: find.text('SEG-10-11')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _dayCell('11'), matching: find.text('FB-10-11')),
        findsOneWidget,
      );

      // Day 31 must contain both activities starting after midnight
      expect(
        find.descendant(
          of: _dayCell('31'),
          matching: find.text('SEG-31-NOITE'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _dayCell('31'), matching: find.text('FB-31-TARDE')),
        findsOneWidget,
      );

      // Opening Day 11 modal shows both activities
      await tester.tap(find.text('11'));
      await tester.pumpAndSettle();
      final modal11 = find.byType(Dialog);
      expect(
        find.descendant(
          of: modal11,
          matching: find.text('Atividades do dia 11'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: modal11, matching: find.text('1 de 2')),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Fechar'));
      await tester.pumpAndSettle();

      // Opening Day 31 modal shows both activities
      await tester.tap(find.text('31'));
      await tester.pumpAndSettle();
      final modal31 = find.byType(Dialog);
      expect(
        find.descendant(
          of: modal31,
          matching: find.text('Atividades do dia 31'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: modal31, matching: find.text('1 de 2')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Frente 3A (_getTasksForMonth): virada de mês, segmentos sobrepostos deduplicados e intervalo invertido ignorado',
    (tester) async {
      final rollover = Task(
        id: 't-roll',
        status: 'PROG',
        regional: 'PI',
        divisao: 'NEPTRFMT',
        coordenador: 'COORD',
        locais: const ['TSD'],
        tipo: 'MP',
        tarefa: 'VIRADA-MES',
        dataInicio: DateTime(2026, 7, 30, 20, 0),
        dataFim: DateTime(2026, 8, 2, 9, 0),
      );
      final overlap = Task(
        id: 't-overlap',
        status: 'ANDA',
        regional: 'PI',
        divisao: 'NEPTRFMT',
        coordenador: 'COORD',
        locais: const ['TSD'],
        tipo: 'MP',
        tarefa: 'SOBREPOSTA',
        dataInicio: DateTime(2026, 8, 14, 18, 0),
        dataFim: DateTime(2026, 8, 16, 10, 0),
        ganttSegments: [
          GanttSegment(
            dataInicio: DateTime(2026, 8, 14, 18, 0),
            dataFim: DateTime(2026, 8, 15, 12, 0),
            label: 'Seg 1',
            tipo: 'OUT',
            tipoPeriodo: 'DESLOCAMENTO',
          ),
          GanttSegment(
            dataInicio: DateTime(2026, 8, 15, 8, 0),
            dataFim: DateTime(2026, 8, 16, 10, 0),
            label: 'Seg 2',
            tipo: 'OUT',
            tipoPeriodo: 'EXECUCAO',
          ),
        ],
      );
      final inverted = Task(
        id: 't-inverted',
        status: 'PROG',
        regional: 'PI',
        divisao: 'NEPTRFMT',
        coordenador: 'COORD',
        locais: const ['TSD'],
        tipo: 'MP',
        tarefa: 'INVERTIDA',
        dataInicio: DateTime(2026, 8, 20, 10, 0),
        dataFim: DateTime(2026, 8, 18, 10, 0),
      );
      final invertedSameDayFb = Task(
        id: 't-inv-same-fb',
        status: 'PROG',
        regional: 'PI',
        divisao: 'NEPTRFMT',
        coordenador: 'COORD',
        locais: const ['TSD'],
        tipo: 'MP',
        tarefa: 'INVERTIDA-MESMO-DIA-FB',
        dataInicio: DateTime(2026, 8, 20, 18, 0),
        dataFim: DateTime(2026, 8, 20, 12, 0),
      );
      final invertedSameDaySeg = Task(
        id: 't-inv-same-seg',
        status: 'PROG',
        regional: 'PI',
        divisao: 'NEPTRFMT',
        coordenador: 'COORD',
        locais: const ['TSD'],
        tipo: 'MP',
        tarefa: 'INVERTIDA-MESMO-DIA-SEG',
        dataInicio: DateTime(2026, 8, 20, 18, 0),
        dataFim: DateTime(2026, 8, 20, 12, 0),
        ganttSegments: [
          GanttSegment(
            dataInicio: DateTime(2026, 8, 20, 18, 0),
            dataFim: DateTime(2026, 8, 20, 12, 0),
            label: 'Inv',
            tipo: 'OUT',
            tipoPeriodo: 'EXECUCAO',
          ),
        ],
      );

      await pumpAugust2026(tester, [
        rollover,
        overlap,
        inverted,
        invertedSameDayFb,
        invertedSameDaySeg,
      ]);

      // Rollover: Jul 30 20:00 -> Aug 02 09:00 must show on Aug 1 and Aug 2 (not Aug 3)
      expect(
        find.descendant(of: _dayCell('1'), matching: find.text('VIRADA-MES')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _dayCell('2'), matching: find.text('VIRADA-MES')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _dayCell('3'), matching: find.text('VIRADA-MES')),
        findsNothing,
      );

      // Overlapping segments: appears once on 14, 15, 16
      expect(
        find.descendant(of: _dayCell('14'), matching: find.text('SOBREPOSTA')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _dayCell('15'), matching: find.text('SOBREPOSTA')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _dayCell('16'), matching: find.text('SOBREPOSTA')),
        findsOneWidget,
      );

      // Inverted intervals (cross-day and same-day by time) never shown
      expect(find.text('INVERTIDA'), findsNothing);
      expect(find.text('INVERTIDA-MESMO-DIA-FB'), findsNothing);
      expect(find.text('INVERTIDA-MESMO-DIA-SEG'), findsNothing);

      // Open Day 15 modal -> deduplicated (no "1 de 2" counter)
      await tester.tap(find.text('15'));
      await tester.pumpAndSettle();
      final modal15 = find.byType(Dialog);
      expect(
        find.descendant(
          of: modal15,
          matching: find.text('Atividades do dia 15'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: modal15, matching: find.text('SOBREPOSTA')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: modal15, matching: find.text('Anterior')),
        findsNothing,
      );
    },
  );
}
