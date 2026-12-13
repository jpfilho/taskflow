import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/conflict_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/conflict_acceptance_dialog.dart';

void main() {
  final sampleDay = DateTime(2026, 5, 14);

  const longCurrentTitle =
      'Manutenção preventiva completa no barramento principal 230kV da Subestação Regional Norte com desligamento coordenado';

  List<ConflictAcceptanceCandidate> buildSampleCandidates() => const [
        ConflictAcceptanceCandidate(
          resourceType: 'EXECUTOR',
          resourceId: 'exec-01',
          resourceNome:
              'João Carlos Pereira da Silva — Especialista de Alta Tensão',
          taskIdA: 'task-a',
          taskIdB: 'task-b',
          otherTaskDescription:
              'SE Leste 138kV — Inspeção termográfica emergencial em transformador de potência T2',
        ),
        ConflictAcceptanceCandidate(
          resourceType: 'FROTA',
          resourceId: 'frota-01',
          resourceNome:
              'Caminhão Guindauto Munck 18T Operacional — Placa ABC-1D23',
          taskIdA: 'task-a',
          taskIdB: 'task-c',
          otherTaskDescription:
              'SE Sul 69kV — Substituição de isoladores poliméricos no alimentador principal 04',
        ),
      ];

  List<Task> buildSampleTasks() => [
        Task(
          id: 'task-a',
          status: 'PROG',
          regional: 'Norte',
          divisao: 'Manutenção',
          locais: const ['SE Regional Norte 230kV'],
          tipo: 'MAN',
          tarefa: longCurrentTitle,
          coordenador: 'Coord. Operacional',
          dataInicio: DateTime(2026, 5, 14),
          dataFim: DateTime(2026, 5, 14),
        ),
        Task(
          id: 'task-b',
          status: 'ANDA',
          regional: 'Leste',
          divisao: 'Subestações',
          locais: const ['SE Leste 138kV'],
          tipo: 'INS',
          tarefa:
              'Inspeção termográfica emergencial em transformador de potência T2 com equipe reduzida',
          coordenador: 'Coord. Leste',
          dataInicio: DateTime(2026, 5, 14),
          dataFim: DateTime(2026, 5, 14),
        ),
        Task(
          id: 'task-c',
          status: 'PROG',
          regional: 'Sul',
          divisao: 'Linhas',
          locais: const ['SE Sul 69kV'],
          tipo: 'MAN',
          tarefa:
              'Substituição de isoladores poliméricos no alimentador principal 04',
          coordenador: 'Coord. Sul',
          dataInicio: DateTime(2026, 5, 14),
          dataFim: DateTime(2026, 5, 14),
        ),
      ];

  List<ConflictAcceptance> buildSampleAcceptances() => [
        ConflictAcceptance(
          id: 'acc-1',
          resourceType: 'EXECUTOR',
          resourceId: 'exec-01',
          resourceNome:
              'João Carlos Pereira da Silva — Especialista de Alta Tensão',
          taskIdA: 'task-a',
          taskIdB: 'task-b',
          reason:
              'Atendimento simultâneo autorizado pela coordenação regional na mesma janela operacional',
          acceptedBy: 'user-coord-1',
          acceptedByName: 'Maria Fernanda Coordenadora',
          acceptedAt: DateTime(2026, 5, 14, 9, 30),
        ),
        ConflictAcceptance(
          id: 'acc-2',
          resourceType: 'FROTA',
          resourceId: 'frota-01',
          resourceNome:
              'Caminhão Guindauto Munck 18T Operacional — Placa ABC-1D23',
          taskIdA: 'task-a',
          taskIdB: 'task-missing-999999',
          reason: null,
          acceptedBy: 'user-coord-2',
          acceptedByName: null,
          acceptedAt: DateTime(2026, 5, 15, 14, 0),
        ),
      ];

  Widget buildHarness({
    required Widget child,
    AppTheme appTheme = AppTheme.light,
    double textScale = 1.0,
  }) {
    return MaterialApp(
      theme: ThemeService.getThemeData(appTheme),
      builder: (context, appChild) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: appChild!,
      ),
      home: child,
    );
  }

  void configureViewport(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  group('ConflictAcceptanceDialog (Claro / responsivo / comportamento)', () {
    testWidgets(
      '360px com TextScaler 1.6 exibe títulos longos, seleção mista/parcial, motivo aparado e ação principal acessível sem overflow ou assert de Material',
      (tester) async {
        configureViewport(tester, const Size(360, 640));
        ConflictAcceptanceResult? dialogResult;
        final candidates = buildSampleCandidates();

        await tester.pumpWidget(
          buildHarness(
            textScale: 1.6,
            child: Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    dialogResult = await ConflictAcceptanceDialog.show(
                      tester.element(find.byType(Scaffold)),
                      currentTaskTitle: longCurrentTitle,
                      day: sampleDay,
                      candidates: candidates,
                    );
                  },
                  child: const Text('Abrir Aceite'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir Aceite'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Aceitar Conflito de Agenda'), findsOneWidget);
        expect(find.textContaining(longCurrentTitle), findsOneWidget);
        expect(find.textContaining('Dia referência: 14/05/2026'), findsOneWidget);
        expect(find.text('EXECUTOR'), findsOneWidget);
        expect(find.text('FROTA'), findsOneWidget);
        expect(find.text(candidates[0].resourceNome), findsOneWidget);
        expect(find.text(candidates[1].resourceNome), findsOneWidget);

        // Todos os candidatos iniciam selecionados e envolvidos em Material próprio.
        final initialTiles = tester
            .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
            .toList();
        expect(initialTiles, hasLength(2));
        expect(initialTiles[0].value, isTrue);
        expect(initialTiles[1].value, isTrue);

        // Ações do rodapé permanecem alcançáveis dentro do viewport 360x640.
        final confirmRect = tester.getRect(find.text('Confirmar Aceite'));
        final cancelRect = tester.getRect(find.text('Cancelar'));
        expect(confirmRect.left, greaterThanOrEqualTo(0));
        expect(confirmRect.right, lessThanOrEqualTo(360));
        expect(confirmRect.bottom, lessThanOrEqualTo(640));
        expect(cancelRect.left, greaterThanOrEqualTo(0));
        expect(cancelRect.right, lessThanOrEqualTo(360));
        expect(cancelRect.bottom, lessThanOrEqualTo(640));

        // Seleção parcial: desmarca EXECUTOR e mantém FROTA.
        final firstCheckbox = find.byType(CheckboxListTile).first;
        await tester.ensureVisible(firstCheckbox);
        await tester.pumpAndSettle();
        await tester.tap(firstCheckbox);
        await tester.pumpAndSettle();

        final updatedTiles = tester
            .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
            .toList();
        expect(updatedTiles[0].value, isFalse);
        expect(updatedTiles[1].value, isTrue);

        // Preenche justificativa com espaços nas extremidades.
        final reasonField = find.byType(TextField);
        await tester.ensureVisible(reasonField);
        await tester.pumpAndSettle();
        await tester.enterText(
          reasonField,
          '  Atendimento simultâneo autorizado na mesma subestação  ',
        );
        await tester.pumpAndSettle();

        // Confirma o aceite e valida navegação de fechamento + payload retornado.
        await tester.tap(find.text('Confirmar Aceite'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Aceitar Conflito de Agenda'), findsNothing);
        expect(dialogResult, isNotNull);
        expect(dialogResult!.selected, hasLength(1));
        expect(dialogResult!.selected.single.resourceType, 'FROTA');
        expect(dialogResult!.selected.single.resourceId, 'frota-01');
        expect(
          dialogResult!.reason,
          'Atendimento simultâneo autorizado na mesma subestação',
        );
      },
    );

    testWidgets(
      '390px com TextScaler 1.6 desabilita confirmação sem seleção, trata motivo vazio como null e cancela retornando null',
      (tester) async {
        configureViewport(tester, const Size(390, 844));
        ConflictAcceptanceResult? result = const ConflictAcceptanceResult(
          selected: [],
          reason: 'sentinel',
        );
        final candidates = buildSampleCandidates();

        await tester.pumpWidget(
          buildHarness(
            textScale: 1.6,
            child: Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    result = await ConflictAcceptanceDialog.show(
                      tester.element(find.byType(Scaffold)),
                      currentTaskTitle: longCurrentTitle,
                      day: sampleDay,
                      candidates: candidates,
                    );
                  },
                  child: const Text('Abrir Aceite'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir Aceite'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Desmarca ambos os candidatos -> Confirmar Aceite deve ficar desabilitado.
        for (var i = 0; i < 2; i++) {
          final tile = find.byType(CheckboxListTile).at(i);
          await tester.ensureVisible(tile);
          await tester.pumpAndSettle();
          await tester.tap(tile);
          await tester.pumpAndSettle();
        }

        final confirmButtonFinder = find.ancestor(
          of: find.text('Confirmar Aceite'),
          matching: find.byType(ElevatedButton),
        );
        expect(
          tester.widget<ElevatedButton>(confirmButtonFinder).onPressed,
          isNull,
        );

        // Cancelar fecha o modal retornando null.
        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(find.text('Aceitar Conflito de Agenda'), findsNothing);
        expect(result, isNull);

        // Reabre, informa apenas espaços no motivo e confirma -> reason == null e ambos selecionados.
        await tester.tap(find.text('Abrir Aceite'));
        await tester.pumpAndSettle();

        final reasonField = find.byType(TextField);
        await tester.ensureVisible(reasonField);
        await tester.pumpAndSettle();
        await tester.enterText(reasonField, '   ');
        await tester.pumpAndSettle();

        await tester.tap(find.text('Confirmar Aceite'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Aceitar Conflito de Agenda'), findsNothing);
        expect(result, isNotNull);
        expect(result!.selected, hasLength(2));
        expect(result!.reason, isNull);
      },
    );

    testWidgets(
      'desktop 1366px e zoom simulado por largura local estreita renderizam sem overflow',
      (tester) async {
        configureViewport(tester, const Size(1366, 768));
        final candidates = buildSampleCandidates();

        // Desktop padrão 1366px @ 1.0x
        await tester.pumpWidget(
          buildHarness(
            textScale: 1.0,
            child: Scaffold(
              body: ConflictAcceptanceDialog(
                currentTaskTitle: longCurrentTitle,
                day: sampleDay,
                candidates: candidates,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Confirmar Aceite'), findsOneWidget);

        // Zoom simulado pela largura local do diálogo em viewport desktop 1366px
        await tester.pumpWidget(
          buildHarness(
            textScale: 1.6,
            child: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 360,
                  height: 640,
                  child: ConflictAcceptanceDialog(
                    currentTaskTitle: longCurrentTitle,
                    day: sampleDay,
                    candidates: candidates,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Confirmar Aceite'), findsOneWidget);
        expect(find.text('Cancelar'), findsOneWidget);
      },
    );
  });

  group('ConflictAcceptancesListDialog (Claro / responsivo / revogação)', () {
    testWidgets(
      '360px com TextScaler 1.6 lista aceites legíveis, preserva callback/erro de revogação e mantém Fechar alcançável',
      (tester) async {
        configureViewport(tester, const Size(360, 640));
        final acceptances = buildSampleAcceptances();
        final tasks = buildSampleTasks();
        final revokedIds = <String>[];
        final firstRevokeCompleter = Completer<void>();
        var failSecondRevoke = true;

        await tester.pumpWidget(
          buildHarness(
            textScale: 1.6,
            child: Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () {
                    ConflictAcceptancesListDialog.show(
                      tester.element(find.byType(Scaffold)),
                      acceptances: acceptances,
                      allTasks: tasks,
                      onRevoke: (acceptance) async {
                        revokedIds.add(acceptance.id);
                        if (acceptance.id == 'acc-1') {
                          await firstRevokeCompleter.future;
                          return;
                        }
                        if (failSecondRevoke) {
                          failSecondRevoke = false;
                          throw StateError('Sem permissão para revogar');
                        }
                      },
                    );
                  },
                  child: const Text('Abrir Aceitos'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir Aceitos'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Conflitos Aceitos (2)'), findsOneWidget);
        expect(find.text('EXECUTOR'), findsOneWidget);
        expect(find.text(acceptances[0].resourceNome), findsOneWidget);
        expect(
          find.textContaining('Motivo: ${acceptances[0].reason}'),
          findsOneWidget,
        );
        expect(
          find.textContaining(
            'Aceito em 14/05/2026 por Maria Fernanda Coordenadora',
          ),
          findsOneWidget,
        );

        // Rodapé Fechar sempre alcançável no viewport 360x640.
        final closeRect = tester.getRect(find.text('Fechar'));
        expect(closeRect.left, greaterThanOrEqualTo(0));
        expect(closeRect.right, lessThanOrEqualTo(360));
        expect(closeRect.bottom, lessThanOrEqualTo(640));

        // Dispara revogação do primeiro item e valida carregamento + bloqueio de duplo clique.
        final listScrollable = find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        );
        final firstRevokeFinder = find.text('Revogar').first;
        await tester.scrollUntilVisible(
          firstRevokeFinder,
          100,
          scrollable: listScrollable,
        );
        await tester.pumpAndSettle();

        await tester.tap(firstRevokeFinder);
        await tester.pump();
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(revokedIds, ['acc-1']);

        // Segundo toque enquanto revoga não deve disparar novamente.
        await tester.tap(firstRevokeFinder, warnIfMissed: false);
        await tester.pump();
        expect(revokedIds, ['acc-1']);

        // Conclui revogação -> remove item e atualiza contador.
        firstRevokeCompleter.complete();
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Conflitos Aceitos (1)'), findsOneWidget);
        expect(find.text('FROTA'), findsOneWidget);
        expect(find.textContaining('Tarefa task-mis'), findsOneWidget);

        // Falha/permissão negada no callback preserva item na lista.
        final secondRevokeFinder = find.text('Revogar').first;
        await tester.scrollUntilVisible(
          secondRevokeFinder,
          100,
          scrollable: listScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(secondRevokeFinder);
        await tester.pumpAndSettle();

        expect(revokedIds, ['acc-1', 'acc-2']);
        expect(find.text('Conflitos Aceitos (1)'), findsOneWidget);

        // Segunda tentativa com sucesso esvazia a lista e exibe estado vazio.
        await tester.tap(find.text('Revogar').first);
        await tester.pumpAndSettle();

        expect(revokedIds, ['acc-1', 'acc-2', 'acc-2']);
        expect(find.text('Conflitos Aceitos (0)'), findsOneWidget);
        expect(find.text('Nenhum conflito aceito no momento.'), findsOneWidget);

        // Fecha o modal pelo rodapé e valida navegação.
        await tester.tap(find.text('Fechar'));
        await tester.pumpAndSettle();
        expect(find.text('Conflitos Aceitos (0)'), findsNothing);
      },
    );

    testWidgets(
      '390px @ 1.6x, desktop 1366px @ 1.0x e zoom local estreito renderizam sem overflow',
      (tester) async {
        final acceptances = buildSampleAcceptances();
        final tasks = buildSampleTasks();

        // 390x844 @ 1.6x
        configureViewport(tester, const Size(390, 844));
        await tester.pumpWidget(
          buildHarness(
            textScale: 1.6,
            child: Scaffold(
              body: ConflictAcceptancesListDialog(
                acceptances: acceptances,
                allTasks: tasks,
                onRevoke: (_) async {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Conflitos Aceitos (2)'), findsOneWidget);

        // Desktop 1366x768 @ 1.0x
        tester.view.physicalSize = const Size(1366, 768);
        await tester.pumpWidget(
          buildHarness(
            textScale: 1.0,
            child: Scaffold(
              body: ConflictAcceptancesListDialog(
                acceptances: acceptances,
                allTasks: tasks,
                onRevoke: (_) async {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Conflitos Aceitos (2)'), findsOneWidget);

        // Zoom simulado por largura local estreita em desktop 1366x768
        await tester.pumpWidget(
          buildHarness(
            textScale: 1.6,
            child: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 360,
                  height: 640,
                  child: ConflictAcceptancesListDialog(
                    acceptances: acceptances,
                    allTasks: tasks,
                    onRevoke: (_) async {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Fechar'), findsOneWidget);
      },
    );
  });

  group('Preservação de outros temas (Escuro e Axia)', () {
    testWidgets(
      'mantém renderização legada para AppTheme.dark e AppTheme.axia sem alterar comportamento',
      (tester) async {
        configureViewport(tester, const Size(1366, 768));
        final candidates = buildSampleCandidates();
        final acceptances = buildSampleAcceptances();
        final tasks = buildSampleTasks();

        for (final theme in [AppTheme.dark, AppTheme.axia]) {
          await tester.pumpWidget(
            buildHarness(
              appTheme: theme,
              child: Scaffold(
                body: ConflictAcceptanceDialog(
                  currentTaskTitle: longCurrentTitle,
                  day: sampleDay,
                  candidates: candidates,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Confirmar Aceite'), findsOneWidget);

          await tester.pumpWidget(
            buildHarness(
              appTheme: theme,
              child: Scaffold(
                body: ConflictAcceptancesListDialog(
                  acceptances: acceptances,
                  allTasks: tasks,
                  onRevoke: (_) async {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(ListTile), findsWidgets);
        }
      },
    );
  });
}
