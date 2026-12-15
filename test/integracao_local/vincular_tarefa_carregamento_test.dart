import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/widgets/task_selection_dialog.dart';

import 'captura_r3.dart';

final _data = DateTime(2026, 6, 15);

Task _atividade(String id, String titulo, String local) => Task(
  id: id,
  tarefa: titulo,
  status: 'PROG',
  regional: 'Regional de teste',
  divisao: 'Engenharia',
  locais: [local],
  coordenador: 'Equipe de teste',
  tipo: 'PMP',
  dataInicio: _data,
  dataFim: _data,
);

Future<void> _abrir(
  WidgetTester tester,
  Future<List<Task>> Function() buscar, {
  ValueChanged<Task?>? resultado,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: TaskFlowTheme.light(),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              final task = await TaskSelectionDialog.openWithLoading(
                context,
                title: 'Vincular tarefa à SI',
                siSolicitacao: 'SI-FICT-001',
                localPadrao: 'Subestação de teste',
                loadTasks: buscar,
              );
              resultado?.call(task);
            },
            child: const Text('Vincular a Tarefa'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Vincular a Tarefa'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

void main() {
  const carregando = 'Buscando tarefas disponíveis para vincular…';

  for (final size in [const Size(1440, 900), const Size(390, 844)]) {
    testWidgets(
      'mostra o contexto antes da consulta e preserva local em ${size.width}',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        await prepararCapturaR3(tester);
        final resposta = Completer<List<Task>>();
        final perto = _atividade(
          'perto',
          'Inspeção preventiva',
          'Subestação de teste',
        );
        final longe = _atividade(
          'longe',
          'Serviço em outro local',
          'Pátio de teste',
        );
        Task? selecionada;
        await _abrir(
          tester,
          () => resposta.future,
          resultado: (task) => selecionada = task,
        );

        expect(find.text(carregando), findsOneWidget);
        expect(find.textContaining('SI-FICT-001'), findsOneWidget);
        expect(find.text('Vincular Selecionados'), findsNothing);
        await capturarR3(tester, 'si-buscando-tarefas', pasta: 'r16');

        resposta.complete([perto, longe]);
        await tester.pumpAndSettle();
        expect(find.text(carregando), findsNothing);
        expect(find.text('Serviço em outro local'), findsNothing);
        expect(find.text('Inspeção preventiva'), findsOneWidget);
        final radio = find.byType(Radio<Task>).first;
        await tester.ensureVisible(radio);
        await tester.tap(radio.hitTestable());
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();
        await capturarR3(tester, 'si-tarefa-selecionada', pasta: 'r16');
        final vincular = find.widgetWithText(ElevatedButton, 'Vincular Selecionados');
        expect(tester.widget<ElevatedButton>(vincular).onPressed, isNotNull);
        await tester.ensureVisible(vincular);
        await tester.tap(vincular.hitTestable());
        await tester.pumpAndSettle();
        expect(selecionada, same(perto));
      },
    );
  }

  testWidgets('tempo limite mantém o contexto e permite recuperar a consulta', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await prepararCapturaR3(tester);
    var consultas = 0;
    await _abrir(tester, () async {
      if (++consultas == 1) throw TimeoutException('Tempo limite simulado');
      return [_atividade('perto', 'Inspeção preventiva', 'Subestação de teste')];
    });

    expect(find.text('A busca de tarefas demorou mais do que o permitido.'), findsOneWidget);
    expect(find.textContaining('SI-FICT-001'), findsOneWidget);
    await capturarR3(tester, 'si-busca-de-tarefas-tempo-limite', pasta: 'r16');
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(consultas, 2);
    expect(find.text('Inspeção preventiva'), findsOneWidget);
  });

  testWidgets(
    'falha oferece nova tentativa e vazio legítimo permanece distinto',
    (tester) async {
      var consultas = 0;
      await _abrir(tester, () async {
        if (++consultas == 1) throw StateError('Indisponível no teste');
        return [];
      });

      expect(find.text('Não foi possível buscar as tarefas.'), findsOneWidget);
      await tester.tap(find.text('Tentar novamente'));
      await tester.pumpAndSettle();
      expect(consultas, 2);
      expect(
        find.text('Não há tarefas disponíveis para vincular.'),
        findsOneWidget,
      );
      expect(find.text('Tentar novamente'), findsNothing);
    },
  );

  testWidgets('cancelamento impede abrir um seletor com resposta tardia', (
    tester,
  ) async {
    final resposta = Completer<List<Task>>();
    final retornos = <Task?>[];
    await _abrir(tester, () => resposta.future, resultado: retornos.add);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    resposta.complete([
      _atividade('velha', 'Resposta tardia', 'Subestação de teste'),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('Resposta tardia'), findsNothing);
    expect(retornos, [null]);
    expect(tester.takeException(), isNull);
  });
}
