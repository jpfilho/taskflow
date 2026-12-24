import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/anexo.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/anexo_service.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/widgets/maintenance_calendar_view.dart';

import 'captura_r3.dart';

class _CalendarioTaskService implements TaskService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _AnexosVazios implements AnexoService {
  @override
  Future<List<Anexo>> getAnexosByTaskId(
    String taskId, {
    bool propagarFalha = false,
  }) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

bool _focoDentroDe(Element alvo) {
  final contexto = FocusManager.instance.primaryFocus?.context;
  if (contexto == alvo) return true;
  var contemFoco = false;
  contexto?.visitAncestorElements((ancestor) {
    contemFoco = ancestor == alvo;
    return !contemFoco;
  });
  return contemFoco;
}

Task _criarTarefa(String id, DateTime inicio, DateTime fim) => Task(
  id: id,
  status: 'PROG',
  regional: 'Regional fictícia',
  divisao: 'Divisão fictícia',
  tipo: 'INSP',
  tarefa: 'Atividade fictícia $id',
  coordenador: 'Coordenação fictícia',
  dataInicio: inicio,
  dataFim: fim,
);

void main() {
  for (final (size, scale) in [
    (const Size(1440, 900), 1.0),
    (const Size(1366, 768), 1.25),
    (const Size(390, 844), 1.6),
  ]) {
    testWidgets(
      'Dia denso na grade de seis semanas em ${size.width.toInt()} px',
      (tester) async {
        await prepararCapturaR3(tester, mesmoSemCaptura: true);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.reset);
        final period = DateTimeRange(
          start: DateTime(2026, 8, 1),
          end: DateTime(2026, 8, 31),
        );
        final tasks = [
          for (var index = 1; index <= 5; index++)
            _criarTarefa(
              '$index',
              DateTime(2026, 8, 15, 8),
              DateTime(2026, 8, 15, 17),
            ),
          _criarTarefa(
            'virada',
            DateTime(2026, 7, 31, 16),
            DateTime(2026, 8, 1, 7),
          ),
          _criarTarefa(
            'último dia',
            DateTime(2026, 8, 31, 8),
            DateTime(2026, 8, 31, 16),
          ),
        ];
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: TaskFlowTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: MaintenanceCalendarView(
                taskService: _CalendarioTaskService(),
                filteredTasks: tasks,
                anexoService: _AnexosVazios(),
                periodoProgramacao: period,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Agosto 2026'), findsOneWidget);
        expect(find.text('+2'), findsOneWidget);
        final day15 = find.ancestor(
          of: find.text('15'),
          matching: find.byType(InkWell),
        );
        final day31 = find.ancestor(
          of: find.text('31'),
          matching: find.byType(InkWell),
        );
        expect(day15, findsOneWidget);
        expect(day31, findsOneWidget);
        final grid = find.byType(GridView);
        expect(
          tester.getRect(day31).bottom,
          lessThanOrEqualTo(tester.getRect(grid).bottom + 0.5),
        );
        final day15Semantics = tester.getSemantics(day15).label;
        print(
          'Conteúdo semântico do dia 15: ${day15Semantics.replaceAll('\n', ' | ')}',
        );
        await capturarR3(
          tester,
          'calendario-dia-denso',
          pasta: 'calendario-qa',
        );

        final elementoDia = tester.element(day15);
        for (
          var passo = 0;
          passo < 12 && !_focoDentroDe(elementoDia);
          passo++
        ) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
        }
        expect(_focoDentroDe(elementoDia), isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.text('Atividades do dia 15'), findsOneWidget);
        expect(find.text('1 de 5'), findsOneWidget);
        await capturarR3(tester, 'atividades-do-dia', pasta: 'calendario-qa');

        for (var pagina = 2; pagina <= 5; pagina++) {
          await tester.tap(find.text('Próxima').hitTestable());
          await tester.pumpAndSettle();
          expect(find.text('$pagina de 5'), findsOneWidget);
        }
        expect(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text('Atividade fictícia 5'),
          ),
          findsOneWidget,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Atividades do dia 15'), findsNothing);
        expect(_focoDentroDe(elementoDia), isTrue);

        final semanticaDia15 = tester.getSemantics(day15).getSemanticsData();
        expect(semanticaDia15.hasAction(SemanticsAction.tap), isTrue);
        final rotuloDia15 = semanticaDia15.label.toLowerCase();
        expect(rotuloDia15, contains('15 de agosto de 2026'));
        expect(rotuloDia15, contains('5 atividades'));
        expect(rotuloDia15, contains('atividade fictícia 1'));
        expect(rotuloDia15, contains('mais 2 atividades'));

        final rotuloDia31 = tester.getSemantics(day31).label.toLowerCase();
        expect(rotuloDia31, contains('31 de agosto de 2026'));
        expect(rotuloDia31, contains('1 atividade'));

        final dia14 = find.ancestor(
          of: find.text('14'),
          matching: find.byType(InkWell),
        );
        final semanticaDia14 = tester.getSemantics(dia14).getSemanticsData();
        expect(semanticaDia14.hasAction(SemanticsAction.tap), isFalse);
        final rotuloDia14 = semanticaDia14.label.toLowerCase();
        expect(rotuloDia14, contains('14 de agosto de 2026'));
        expect(
          rotuloDia14,
          matches(RegExp(r'(sem atividades|nenhuma atividade|0 atividades)')),
        );
        expect(tester.widget<InkWell>(dia14).onTap, isNull);
      },
    );
  }
}
