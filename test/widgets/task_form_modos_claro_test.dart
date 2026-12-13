import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/apoios_operacionais/presentation/widgets/task_apoio_form_section.dart';
import 'package:task2026/models/task.dart';
import 'package:task2026/services/task_service.dart';
import 'package:task2026/services/theme_service.dart';
import 'package:task2026/widgets/task_form_dialog.dart';

import '../helpers/real_font_loader.dart';

void main() {
  const fakeOrigin = 'http://127.0.0.1:9';
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.llfbandit.app_links/events'),
          (_) async => null,
        );
    await Supabase.initialize(
      url: fakeOrigin,
      anonKey: 'taskflow-test-placeholder',
      debug: false,
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        detectSessionInUri: false,
        localStorage: EmptyLocalStorage(),
      ),
      httpClient: MockClient((request) async {
        expect(request.url.origin, fakeOrigin);
        expect(request.url.path, startsWith('/rest/v1/'));
        expect(request.method, anyOf('GET', 'HEAD'));
        return http.Response(
          '[]',
          200,
          request: request,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    await ThemeService.saveTheme(AppTheme.light);
  });

  const executor = 'Pessoa demonstrativa da equipe de inspeção de proteção';
  const vehicle = 'Veículo de apoio operacional da unidade demonstrativa';
  final parent = Task(
    id: 'tarefa-pai-ficticia',
    status: 'PROG',
    regional: 'Regional demonstrativa',
    divisao: 'Operação demonstrativa',
    tipo: 'INS',
    tarefa: 'Inspeção da sinalização e revisão dos circuitos auxiliares',
    coordenador: 'Coordenação demonstrativa',
    dataInicio: DateTime(2026, 12, 17, 9),
    dataFim: DateTime(2026, 12, 18, 16),
    executorPeriods: [
      ExecutorPeriod(
        executorId: 'executor-ficticio',
        executorNome: executor,
        periods: [
          GanttSegment(
            dataInicio: DateTime(2026, 12, 17, 10),
            dataFim: DateTime(2026, 12, 17, 15),
            label: 'Período específico por executor',
            tipo: 'OUT',
            tipoPeriodo: 'EXECUCAO',
          ),
        ],
      ),
    ],
    frotaPeriods: [
      FrotaPeriod(
        frotaId: 'veiculo-ficticio',
        frotaNome: vehicle,
        periods: [
          GanttSegment(
            dataInicio: DateTime(2026, 12, 18, 10),
            dataFim: DateTime(2026, 12, 18, 15),
            label: 'Período específico por frota',
            tipo: 'OUT',
            tipoPeriodo: 'EXECUCAO',
          ),
        ],
      ),
    ],
    ganttSegments: [
      GanttSegment(
        dataInicio: DateTime(2026, 12, 17, 9),
        dataFim: DateTime(2026, 12, 18, 16),
        label: 'Período fictício da tarefa pai',
        tipo: 'OUT',
        tipoPeriodo: 'EXECUCAO',
      ),
    ],
  );

  final inheritedStart = find.textContaining('17/12/2026');

  Future<void> waitUntilVisible(WidgetTester tester, Finder ready) async {
    for (var attempt = 0; attempt < 30; attempt++) {
      if (ready.evaluate().isNotEmpty) {
        return;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump(
        attempt == 15
            ? const Duration(seconds: 31)
            : const Duration(milliseconds: 50),
      );
    }
    expect(ready, findsWidgets);
  }

  for (final viewport in [
    (size: const Size(390, 844), scale: 1.6, compact: true),
    (size: const Size(1366, 768), scale: 1.0, compact: false),
  ]) {
    for (final mode in [
      (title: 'Criar Tarefa', action: 'Criar', edit: false, subtask: false),
      (title: 'Editar Tarefa', action: 'Salvar', edit: true, subtask: false),
      (title: 'Criar Subtarefa', action: 'Criar', edit: false, subtask: true),
    ]) {
      testWidgets(
        '${mode.title} em ${viewport.size.width.toInt()} px mantém abas e ações',
        (tester) async {
          await tester.runAsync(loadRealTestFonts);
          final light = TaskFlowTheme.light();
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = viewport.size;
          addTearDown(tester.view.reset);
          TaskService().initializeWithMockData([parent]);
          final results = <Task?>[];

          await tester.pumpWidget(
            MaterialApp(
              theme: light.copyWith(
                textTheme: light.textTheme.apply(fontFamily: 'Roboto'),
              ),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(viewport.scale)),
                child: child!,
              ),
              home: Scaffold(
                body: Builder(
                  builder: (context) {
                    return TextButton(
                      onPressed: () async {
                        final result = await showDialog<Task>(
                          context: context,
                          builder: (_) => TaskFormDialog(
                            startDate: DateTime(2026, 12, 14, 9),
                            endDate: DateTime(2026, 12, 14, 17),
                            task: mode.edit ? parent : null,
                            parentTaskId: mode.subtask ? parent.id : null,
                            initialTabIndex: mode.subtask ? 3 : 0,
                          ),
                        );
                        results.add(result);
                      },
                      child: const Text('Abrir formulário fictício'),
                    );
                  },
                ),
              ),
            ),
          );
          await tester.tap(find.text('Abrir formulário fictício'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          await waitUntilVisible(
            tester,
            mode.subtask ? inheritedStart : find.byType(TaskApoioFormSection),
          );
          expect(tester.takeException(), isNull);
          expect(find.text(mode.title), findsOneWidget);

          final tabBarFinder = find.byType(TabBar).first;
          final tabs = tester.widget<TabBar>(tabBarFinder);
          expect(tabs.tabs.length, 7);
          expect(tabs.tabs.take(6).cast<Tab>().map((tab) => tab.text), [
            'Básicas',
            'Respons.',
            'Frota',
            'Datas',
            'Obs.',
            'Anexos',
          ]);
          expect(find.text('SAP'), findsWidgets);
          expect(find.text('PEX/APR'), findsNothing);
          expect(tabs.isScrollable, viewport.compact);
          final rect = tester.getRect(tabBarFinder);
          if (!viewport.compact) {
            expect(rect.width, closeTo(1000.0, .5));
          }
          final cancel = find.widgetWithText(TextButton, 'Cancelar');
          final action = find.widgetWithText(ElevatedButton, mode.action);
          for (final button in [cancel, action]) {
            final bounds = tester.getRect(button);
            expect(bounds.left, greaterThanOrEqualTo(rect.left - 1));
            expect(bounds.right, lessThanOrEqualTo(rect.right + 1));
            expect(bounds.bottom, lessThanOrEqualTo(viewport.size.height));
          }
          if (mode.edit) {
            expect(
              find.byWidgetPredicate(
                (widget) =>
                    widget is EditableText &&
                    widget.controller.text == parent.tarefa,
              ),
              findsOneWidget,
            );
            final dates = find.descendant(
              of: tabBarFinder,
              matching: find.text('Datas'),
            );
            await Scrollable.ensureVisible(
              tester.element(dates),
              alignment: .5,
            );
            await tester.pumpAndSettle();
            await tester.tap(dates.hitTestable());
            await tester.pumpAndSettle();
            expect(find.text('Períodos de Execução'), findsOneWidget);

            final executorChip = find.widgetWithText(ChoiceChip, executor);
            expect(executorChip, findsOneWidget);
            await Scrollable.ensureVisible(
              tester.element(executorChip),
              alignment: .3,
            );
            await tester.pumpAndSettle();
            await tester.tap(executorChip.hitTestable());
            await tester.pumpAndSettle();
            expect(find.text('Períodos deste executor:'), findsOneWidget);

            final vehicleCardTitle = find.text(vehicle);
            expect(vehicleCardTitle, findsOneWidget);
            await Scrollable.ensureVisible(
              tester.element(vehicleCardTitle),
              alignment: .2,
            );
            await tester.pumpAndSettle();
            expect(find.text('Períodos desta frota:'), findsOneWidget);
            expect(tester.takeException(), isNull);
          }
          if (mode.subtask) {
            expect(find.text('Períodos de Execução'), findsOneWidget);
            expect(inheritedStart, findsWidgets);
            expect(find.textContaining('18/12/2026'), findsWidgets);
          }
          expect(cancel.hitTestable(), findsOneWidget);
          await tester.tap(cancel);
          await tester.pumpAndSettle();
          expect(find.byType(TaskFormDialog), findsNothing);
          expect(results, [null]);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
