import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/status.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/models/tipo_atividade.dart';
import 'package:task2026/services/status_service.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/services/tipo_atividade_service.dart';
import 'package:task2026/widgets/dashboard.dart';

import 'captura_r3.dart';

class _NaoConsultaTarefas implements TaskService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MetadadosStatus implements StatusService {
  _MetadadosStatus([this.resultado]);

  final Future<List<Status>>? resultado;

  @override
  Future<List<Status>> getAllStatus() async => await resultado ?? [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MetadadosTipos implements TipoAtividadeService {
  _MetadadosTipos(this.resultado);

  final Future<List<TipoAtividade>> resultado;

  @override
  Future<List<TipoAtividade>> getTiposAtividadeAtivos() => resultado;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<TipoAtividade> _tipos(String nome) => [
  TipoAtividade(id: 'inspecao', codigo: 'INSP', descricao: nome),
];

Task _task(String id, String status, String title) => Task(
  id: id,
  status: status,
  regional: 'Regional fictícia',
  divisao: 'Divisão fictícia',
  tipo: 'INSP',
  tarefa: title,
  coordenador: 'Coordenação fictícia',
  locais: ['Local fictício'],
  dataInicio: DateTime(2026, 8, 15),
  dataFim: DateTime(2026, 8, 16),
);

Future<void> _prepararDesktop(WidgetTester tester, Size size) async {
  await prepararCapturaR3(tester, mesmoSemCaptura: true);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets(
    'Mantém a legenda atual quando metadados antigos terminam depois',
    (tester) async {
      await _prepararDesktop(tester, const Size(1440, 900));
      final oldRequest = Completer<List<TipoAtividade>>();
      final newRequest = Completer<List<TipoAtividade>>();
      final statusAntigo = Completer<List<Status>>();
      final statusAtual = Completer<List<Status>>();
      final service = _NaoConsultaTarefas();
      final tasks = [_task('qa-1', 'PROG', 'Atividade fictícia')];

      Color? corIndicadorProgramadas() {
        final card = find.ancestor(
          of: find.text('Programadas'),
          matching: find.byType(InkWell),
        );
        final total = find.descendant(of: card, matching: find.text('1'));
        return tester.widget<Text>(total).style?.color;
      }

      Future<void> montar(
        _MetadadosTipos tipos,
        _MetadadosStatus status,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: Dashboard(
                taskService: service,
                statusService: status,
                tipoAtividadeService: tipos,
                filteredTasks: tasks,
              ),
            ),
          ),
        );
        await tester.pump();
      }

      await montar(
        _MetadadosTipos(oldRequest.future),
        _MetadadosStatus(statusAntigo.future),
      );
      await montar(
        _MetadadosTipos(newRequest.future),
        _MetadadosStatus(statusAtual.future),
      );
      newRequest.complete(_tipos('Tipo da consulta atual'));
      statusAtual.complete([
        Status(
          id: 'programado',
          codigo: 'PROG',
          status: 'Programado',
          cor: '#284C7A',
        ),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Tipo da consulta atual'), findsOneWidget);
      expect(corIndicadorProgramadas(), const Color(0xFF284C7A));
      oldRequest.complete(_tipos('Tipo da consulta anterior'));
      statusAntigo.complete([
        Status(
          id: 'programado',
          codigo: 'PROG',
          status: 'Programado',
          cor: '#A5312A',
        ),
      ]);
      await tester.pumpAndSettle();
      await capturarR3(
        tester,
        'metadados-apos-resposta-antiga',
        pasta: 'dashboard-desktop',
      );
      expect(find.text('Tipo da consulta atual'), findsOneWidget);
      expect(find.text('Tipo da consulta anterior'), findsNothing);
      expect(corIndicadorProgramadas(), const Color(0xFF284C7A));
    },
  );

  testWidgets('Permanece operacional quando os metadados de tipo falham', (
    tester,
  ) async {
    await _prepararDesktop(tester, const Size(1366, 768));
    final request = Completer<List<TipoAtividade>>();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: TaskFlowTheme.light(),
        home: Scaffold(
          body: Dashboard(
            taskService: _NaoConsultaTarefas(),
            statusService: _MetadadosStatus(),
            tipoAtividadeService: _MetadadosTipos(request.future),
            filteredTasks: [
              _task('qa-falha', 'PROG', 'Tarefa fictícia operacional'),
            ],
          ),
        ),
      ),
    );
    request.completeError(StateError('Falha fictícia de metadados'));
    await tester.pumpAndSettle();
    expect(find.text('INSP'), findsOneWidget);
    expect(find.text('Total'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (size, scale) in [
    (const Size(1440, 900), 1.25),
    (const Size(1366, 768), 1.25),
    (const Size(390, 844), 1.6),
  ]) {
    testWidgets(
      'Total mantém o recorte filtrado em ${size.width.toInt()} px a ${(scale * 100).round()}%',
      (tester) async {
        await _prepararDesktop(tester, size);
        final status = _MetadadosStatus();
        final types = _MetadadosTipos(
          Future.value(_tipos('Inspeção planejada')),
        );
        final tasks = [
          _task('qa-1', 'PROG', 'Tarefa fictícia programada'),
          _task('qa-2', 'CONC', 'Tarefa fictícia concluída'),
          _task('qa-3', 'ANDA', 'Tarefa fictícia em andamento'),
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
              body: Dashboard(
                taskService: _NaoConsultaTarefas(),
                statusService: status,
                tipoAtividadeService: types,
                filteredTasks: tasks,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await capturarR3(
          tester,
          'dashboard-atividades',
          pasta: 'dashboard-desktop',
        );
        final total = find.ancestor(
          of: find.text('Total'),
          matching: find.byType(InkWell),
        );
        expect(total, findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        final focus = FocusManager.instance.primaryFocus?.context;
        var totalFocused = false;
        focus?.visitAncestorElements((ancestor) {
          if (ancestor != tester.element(total)) return true;
          totalFocused = true;
          return false;
        });
        expect(totalFocused, isTrue);
        await capturarR3(
          tester,
          'dashboard-foco-total',
          pasta: 'dashboard-desktop',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        final dialog = find.byType(AlertDialog);
        expect(find.text('Todas as tarefas'), findsOneWidget);
        for (final task in tasks) {
          expect(
            find.descendant(of: dialog, matching: find.text(task.tarefa)),
            findsOneWidget,
          );
        }
        await capturarR3(
          tester,
          'dashboard-detalhe-total',
          pasta: 'dashboard-desktop',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(dialog, findsNothing);
      },
    );
  }
}
