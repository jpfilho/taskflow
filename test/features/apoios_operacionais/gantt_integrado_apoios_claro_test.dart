import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/apoios_operacionais/data/repositories/task_apoio_offline_store.dart';
import 'package:task2026/features/apoios_operacionais/presentation/task_apoio_ui_controller.dart';
import 'package:task2026/features/apoios_operacionais/presentation/widgets/gantt_integrado_apoios_widget.dart';

Future<TaskApoioUiController> _criarControllerDemo() async {
  final controller = TaskApoioUiController(
    offlineStore: TaskApoioOfflineStore(
      persistence: InMemoryApoioPersistence(),
    ),
  );
  await controller.ativarModoDemonstracaoDev();
  return controller;
}

Widget _buildAppClaro({
  required Widget home,
  double textScale = 1.0,
}) {
  return MaterialApp(
    theme: TaskFlowTheme.light(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: child!,
    ),
    home: home,
  );
}

void main() {
  group('GanttIntegradoApoiosWidget · Tema Claro (UI-APOIO-002)', () {
    testWidgets(
      'Diálogo estreito 360px com texto 1.6x preserva identificação, filtros, legenda, rolagem até o cronograma e filtro sem escrita',
      (tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final controller = await _criarControllerDemo();
        addTearDown(controller.dispose);
        final taskD = controller.tasksConhecidas['demo-task-d']!;

        await tester.pumpWidget(
          _buildAppClaro(
            textScale: 1.6,
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: ElevatedButton(
                    onPressed: () => GanttIntegradoDialog.abrir(
                      ctx,
                      controller: controller,
                      atividadePrincipal: taskD,
                      usuarioAtualId: 'demo-user-1',
                      usuarioAtualNome: 'Usuário Demo',
                    ),
                    child: const Text('Abrir Gantt'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir Gantt'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        // Superfície e identificação da atividade no cabeçalho do diálogo (Claro)
        final lightColors = TFSemanticColors.light();
        final dialog = tester.widget<Dialog>(find.byType(Dialog));
        expect(dialog.backgroundColor, lightColors.surface);
        expect(dialog.surfaceTintColor, Colors.transparent);

        final tituloFinder = find.text('Gantt Integrado — ${taskD.tarefa}');
        expect(tituloFinder, findsOneWidget);
        final tituloWidget = tester.widget<Text>(tituloFinder);
        expect(tituloWidget.maxLines, greaterThanOrEqualTo(2));

        // Barra de filtros na ordem e significado atuais
        expect(find.widgetWithText(ChoiceChip, 'Diário'), findsOneWidget);
        expect(find.widgetWithText(ChoiceChip, 'Semanal'), findsOneWidget);
        expect(find.widgetWithText(ChoiceChip, 'Mensal'), findsOneWidget);
        expect(find.widgetWithText(FilterChip, 'Essenciais'), findsOneWidget);
        expect(
          find.widgetWithText(FilterChip, 'Em risco / pendência'),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(FilterChip, 'Compartilhados'),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(FilterChip, 'Calendário oficial'),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.refresh), findsOneWidget);

        final essenciaisChip = tester.widget<FilterChip>(
          find.widgetWithText(FilterChip, 'Essenciais'),
        );
        expect(essenciaisChip.backgroundColor, lightColors.surface);
        expect(essenciaisChip.selectedColor, lightColors.infoBackground);

        // Legenda preservada
        expect(find.text('Atividade principal'), findsOneWidget);
        expect(find.text('Necessidade solicitada'), findsOneWidget);
        expect(find.text('Apoio programado'), findsOneWidget);
        expect(find.text('Parcial / Recurso pendente'), findsOneWidget);
        expect(find.text('Lacuna / Incompatível'), findsOneWidget);

        // Acesso ao cronograma por rolagem vertical
        final ganttScrollable = find
            .descendant(
              of: find.byType(GanttIntegradoApoiosWidget),
              matching: find.byType(Scrollable),
            )
            .first;

        final scrollableState = tester.state<ScrollableState>(ganttScrollable);
        expect(scrollableState.position.maxScrollExtent, greaterThan(0));

        await tester.ensureVisible(
          find.text('[DEMONSTRAÇÃO] Apoio técnico especializado'),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(scrollableState.position.pixels, greaterThan(0));
        expect(find.text(taskD.tarefa), findsOneWidget);
        expect(find.text('[DEMONSTRAÇÃO] Prancha transporte'), findsOneWidget);
        expect(find.text('[DEMONSTRAÇÃO] Manobra de linha'), findsOneWidget);
        expect(
          find.text('[DEMONSTRAÇÃO] Apoio técnico especializado'),
          findsOneWidget,
        );

        // Filtro somente leitura ("Essenciais" oculta solicitação complementar sem escrita)
        final essenciaisFinder = find.widgetWithText(FilterChip, 'Essenciais');
        await tester.ensureVisible(essenciaisFinder);
        await tester.pumpAndSettle();
        await tester.tap(essenciaisFinder);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        await tester.ensureVisible(
          find.text('[DEMONSTRAÇÃO] Manobra de linha'),
        );
        await tester.pumpAndSettle();

        expect(find.text('[DEMONSTRAÇÃO] Prancha transporte'), findsOneWidget);
        expect(find.text('[DEMONSTRAÇÃO] Manobra de linha'), findsOneWidget);
        expect(
          find.text('[DEMONSTRAÇÃO] Apoio técnico especializado'),
          findsNothing,
        );

        // Confirma ausência de escrita no repositório demo
        final solsPersistidas =
            await controller.service.buscarSolicitacoesPorAtividade(taskD.id);
        expect(solsPersistidas.length, 3);
      },
    );

    testWidgets(
      'Diálogo estreito 390px com texto 1.6x abre resumo da barra rolável e reage à largura local estreita em viewport desktop',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final controller = await _criarControllerDemo();
        addTearDown(controller.dispose);
        final taskB = controller.tasksConhecidas['demo-task-b']!;

        await tester.pumpWidget(
          _buildAppClaro(
            textScale: 1.6,
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: ElevatedButton(
                    onPressed: () => GanttIntegradoDialog.abrir(
                      ctx,
                      controller: controller,
                      atividadePrincipal: taskB,
                      usuarioAtualId: 'demo-user-1',
                      usuarioAtualNome: 'Usuário Demo',
                    ),
                    child: const Text('Abrir Gantt B'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir Gantt B'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final apoioFinder = find.text('[DEMONSTRAÇÃO] Trator para roço de faixa');
        await tester.ensureVisible(apoioFinder);
        await tester.pumpAndSettle();

        expect(find.text(taskB.tarefa), findsOneWidget);
        expect(apoioFinder, findsOneWidget);

        // Abre diálogo de resumo sem escrita e fecha
        await tester.tap(apoioFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final resumoDialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
        expect(resumoDialog.scrollable, isTrue);
        expect(resumoDialog.backgroundColor, TFSemanticColors.light().surface);
        expect(find.textContaining('Cobertura temporal:'), findsOneWidget);

        await tester.tap(find.text('Fechar'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        await tester.tap(find.byTooltip('Fechar'));
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);

        // Também valida largura LOCAL estreita (360px) dentro de viewport desktop 1366px
        tester.view.physicalSize = const Size(1366, 768);
        await tester.pumpWidget(
          _buildAppClaro(
            textScale: 1.6,
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 360,
                  height: 640,
                  child: GanttIntegradoApoiosWidget(
                    key: const ValueKey('gantt-local-estreito'),
                    controller: controller,
                    atividadesPrincipais: [taskB],
                    usuarioAtualId: 'demo-user-1',
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        // Em largura local estreita, usa layout móvel rolável em vez da coluna fixa de 320px
        expect(find.text('Atividade / Apoio vinculado'), findsNothing);
        await tester.ensureVisible(apoioFinder);
        await tester.pumpAndSettle();
        expect(apoioFinder, findsOneWidget);
      },
    );

    testWidgets(
      'Desktop 1366 no tema Claro renderiza cronograma, escalas Diário/Semanal/Mensal e rolagem sem overflow',
      (tester) async {
        tester.view.physicalSize = const Size(1366, 768);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final controller = await _criarControllerDemo();
        addTearDown(controller.dispose);
        final taskB = controller.tasksConhecidas['demo-task-b']!;

        await tester.pumpWidget(
          _buildAppClaro(
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: ElevatedButton(
                    onPressed: () => GanttIntegradoDialog.abrir(
                      ctx,
                      controller: controller,
                      atividadePrincipal: taskB,
                      usuarioAtualId: 'demo-user-1',
                    ),
                    child: const Text('Abrir Desktop'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir Desktop'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Gantt Integrado — ${taskB.tarefa}'), findsOneWidget);
        expect(find.text('Atividade / Apoio vinculado'), findsOneWidget);
        expect(
          find.textContaining('[DEMONSTRAÇÃO] Trator para roço de faixa'),
          findsOneWidget,
        );
        // Barras de rolagem vertical e horizontal presentes no cronograma desktop Claro
        expect(
          find.descendant(
            of: find.byType(GanttIntegradoApoiosWidget),
            matching: find.byType(Scrollbar),
          ),
          findsNWidgets(2),
        );

        // Alternância de escalas sem overflow ou erro de clamp
        await tester.tap(find.widgetWithText(ChoiceChip, 'Semanal'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.widgetWithText(ChoiceChip, 'Mensal'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Filtro Em risco / pendência mantém Cenário B (parcialmente programado)
        await tester.tap(
          find.widgetWithText(FilterChip, 'Em risco / pendência'),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.textContaining('[DEMONSTRAÇÃO] Trator para roço de faixa'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Cenário de apoio compartilhado (fixtures A, D, E1, E2) funciona no Claro em desktop 1366 e largura estreita 390px sem escrita',
      (tester) async {
        tester.view.physicalSize = const Size(1366, 768);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final controller = await _criarControllerDemo();
        addTearDown(controller.dispose);
        final taskA = controller.tasksConhecidas['demo-task-a']!;
        final taskD = controller.tasksConhecidas['demo-task-d']!;
        final taskE1 = controller.tasksConhecidas['demo-task-e1']!;
        final taskE2 = controller.tasksConhecidas['demo-task-e2']!;

        await tester.pumpWidget(
          _buildAppClaro(
            home: Scaffold(
              body: GanttIntegradoApoiosWidget(
                key: const ValueKey('gantt-compartilhado-desktop'),
                controller: controller,
                atividadesPrincipais: [taskA, taskD, taskE1, taskE2],
                usuarioAtualId: 'demo-user-1',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        // Munck compartilhado entre A, E1 e E2 -> 3 ícones de compartilhamento
        expect(find.byIcon(Icons.share_outlined), findsNWidgets(3));
        expect(
          find.textContaining('[DEMONSTRAÇÃO] Prancha transporte'),
          findsOneWidget,
        );

        // Alterna para Mensal (exercita barras no fim da janela em E1/E2 sem ArgumentError)
        await tester.tap(find.widgetWithText(ChoiceChip, 'Mensal'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Ativa filtro Compartilhados (somente leitura)
        await tester.tap(find.widgetWithText(FilterChip, 'Compartilhados'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(
          find.textContaining('[DEMONSTRAÇÃO] Caminhão Munck com operador'),
          findsOneWidget,
        );
        expect(
          find.textContaining('[DEMONSTRAÇÃO] Munck compartilhado Norte'),
          findsOneWidget,
        );
        expect(
          find.textContaining('[DEMONSTRAÇÃO] Munck compartilhado Oeste'),
          findsOneWidget,
        );
        expect(
          find.textContaining('[DEMONSTRAÇÃO] Prancha transporte'),
          findsNothing,
        );

        // Mesmo cenário em largura estreita 390px com texto 1.6x
        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpWidget(
          _buildAppClaro(
            textScale: 1.6,
            home: Scaffold(
              body: GanttIntegradoApoiosWidget(
                key: const ValueKey('gantt-compartilhado-narrow'),
                controller: controller,
                atividadesPrincipais: [taskA, taskD, taskE1, taskE2],
                usuarioAtualId: 'demo-user-1',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final compartilhadosChip =
            find.widgetWithText(FilterChip, 'Compartilhados');
        await tester.ensureVisible(compartilhadosChip);
        await tester.pumpAndSettle();
        await tester.tap(compartilhadosChip);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(
          find.text('[DEMONSTRAÇÃO] Munck compartilhado Oeste'),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Apoio compartilhado'), findsWidgets);
        expect(find.byIcon(Icons.share_outlined), findsWidgets);
        expect(find.text('[DEMONSTRAÇÃO] Prancha transporte'), findsNothing);

        // Garante que nenhuma solicitação foi alterada/removida
        final todasSols = await controller.service.buscarSolicitacoes();
        expect(
          todasSols.where((s) => s.taskSolicitanteId == taskD.id).length,
          3,
        );
      },
    );
  });
}
