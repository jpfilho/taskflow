import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/mobile/core/navigation/mobile_routes.dart';
import 'package:task2026/mobile/core/navigation/tf_mobile_navigator.dart';
import 'package:task2026/mobile/core/theme/tf_mobile_status_colors.dart';
import 'package:task2026/mobile/core/widgets/tf_mobile_card.dart';
import 'package:task2026/mobile/core/widgets/tf_mobile_status_chip.dart';
import 'package:task2026/mobile/modules/feed/widgets/tf_feed_models.dart';
import 'package:task2026/mobile/modules/home/adapters/mobile_today_adapter.dart';
import 'package:task2026/mobile/modules/home/mobile_today_screen.dart';
import 'package:task2026/mobile/modules/home/models/mobile_today_view_model.dart';

class _FakeTodayAdapter implements MobileTodayAdapter {
  final MobileTodayViewModel data;

  const _FakeTodayAdapter(this.data);

  @override
  Future<MobileTodayViewModel> loadTodayData() async => data;
}

class _RecordingMobileNavigator extends TFMobileNavigator {
  final List<TFMobileTab> switchedTabs = [];
  final List<String> openedTaskIds = [];
  final List<String?> openedTaskTitles = [];

  _RecordingMobileNavigator(BuildContext context) : super(context: context);

  @override
  void goToTab(TFMobileTab tab) {
    switchedTabs.add(tab);
  }

  @override
  Future<dynamic> openTaskDetail(
    String taskId, {
    String? taskTitle,
    dynamic initialTask,
  }) async {
    openedTaskIds.add(taskId);
    openedTaskTitles.add(taskTitle);
    return null;
  }
}

class _ViewportCase {
  final String label;
  final Size size;
  final double textScale;
  final bool expectsCompactLight;

  const _ViewportCase({
    required this.label,
    required this.size,
    required this.textScale,
    required this.expectsCompactLight,
  });
}

const _lightMatrixCases = <_ViewportCase>[
  _ViewportCase(
    label: '320x640 @ 125%',
    size: Size(320, 640),
    textScale: 1.25,
    expectsCompactLight: true,
  ),
  _ViewportCase(
    label: '320x640 @ 160%',
    size: Size(320, 640),
    textScale: 1.60,
    expectsCompactLight: true,
  ),
  _ViewportCase(
    label: '320x640 @ 200%',
    size: Size(320, 640),
    textScale: 2.00,
    expectsCompactLight: true,
  ),
  _ViewportCase(
    label: '360x800 @ 125%',
    size: Size(360, 800),
    textScale: 1.25,
    expectsCompactLight: true,
  ),
  _ViewportCase(
    label: '360x800 @ 160%',
    size: Size(360, 800),
    textScale: 1.60,
    expectsCompactLight: true,
  ),
  _ViewportCase(
    label: '360x800 @ 200%',
    size: Size(360, 800),
    textScale: 2.00,
    expectsCompactLight: true,
  ),
  _ViewportCase(
    label: '390x844 @ 100%',
    size: Size(390, 844),
    textScale: 1.00,
    expectsCompactLight: false,
  ),
];

const _longNextTaskTitle =
    'Verificar dispositivos de proteção da subestação principal';

MobileTodayViewModel _emptyViewModel() {
  return const MobileTodayViewModel(
    userName: 'Operador',
    userRole: 'Operação e Manutenção',
    formattedDate: 'Quarta-feira, 13 de Dezembro',
    totalTasksToday: 0,
    pendingTasks: 0,
    inProgressTasks: 0,
    completedTasks: 0,
    nextTask: null,
    vehicle: null,
    team: null,
    happeningNowEvents: [],
  );
}

MobileTodayViewModel _filledViewModel({bool includeLinkedFeedEntity = false}) {
  return MobileTodayViewModel(
    userName: 'Operador',
    userRole: 'Operação e Manutenção',
    formattedDate: 'Quarta-feira, 13 de Dezembro',
    totalTasksToday: 4,
    pendingTasks: 1,
    inProgressTasks: 1,
    completedTasks: 2,
    vehicle: const TodayVehicleResource(
      model: 'Toyota Hilux 4x4',
      plate: 'ABC-1234',
    ),
    team: const TodayTeamResource(
      teamName: 'Equipe Linha Viva Sul',
      membersCount: 4,
    ),
    nextTask: const NextTaskSummary(
      id: 'task-next-1',
      title: _longNextTaskTitle,
      location: 'Subestação Norte • Bay 03',
      timeRange: '08:00',
      status: TFOperationalStatus.emExecucao,
      sapOrderOrNote: 'SI: 2026-0412',
    ),
    happeningNowEvents: [
      TFFeedItem(
        id: 'event-1',
        sourceType: TFFeedSourceType.activityEvent,
        authorName: 'Carlos Silva',
        communityOrTeam: 'Equipe Linha Viva Sul',
        timestamp: 'agora',
        content: 'Atividade em andamento',
        linkedEntityId: includeLinkedFeedEntity ? 'task-feed-2' : null,
        linkedEntityTitle: includeLinkedFeedEntity
            ? 'Inspeção termográfica no barramento principal'
            : null,
      ),
    ],
  );
}

Future<_RecordingMobileNavigator> _pumpTodayScreen(
  WidgetTester tester, {
  required Size surfaceSize,
  required double textScale,
  required ThemeData theme,
  required MobileTodayViewModel data,
}) async {
  tester.view.physicalSize = surfaceSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  late _RecordingMobileNavigator navigator;

  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: MediaQuery(
        data: MediaQueryData(
          size: surfaceSize,
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(
          body: Builder(
            builder: (context) {
              navigator = _RecordingMobileNavigator(context);
              return MobileTodayScreen(
                navigator: navigator,
                adapter: _FakeTodayAdapter(data),
              );
            },
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  return navigator;
}

Future<void> _scrollUntilFound(WidgetTester tester, Finder target) async {
  final scrollable = find.byType(Scrollable).first;
  await tester.scrollUntilVisible(
    target,
    120.0,
    scrollable: scrollable,
    maxScrolls: 30,
  );
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

void main() {
  group('MobileTodayScreen — Tema Claro (estado vazio)', () {
    for (final testCase in _lightMatrixCases) {
      testWidgets(
        'sem overflow e ações clicáveis em ${testCase.label}',
        (tester) async {
          final navigator = await _pumpTodayScreen(
            tester,
            surfaceSize: testCase.size,
            textScale: testCase.textScale,
            theme: TaskFlowTheme.light(),
            data: _emptyViewModel(),
          );

          expect(tester.takeException(), isNull);
          expect(find.text('Bom dia, Operador'), findsOneWidget);

          final tasksHeader = find.text('MINHAS ATIVIDADES DE HOJE (0)');
          await _scrollUntilFound(tester, tasksHeader);
          expect(tasksHeader, findsOneWidget);

          final emptyActivityTitle = find.text('Nenhuma atividade agendada');
          await _scrollUntilFound(tester, emptyActivityTitle);
          expect(emptyActivityTitle, findsOneWidget);

          final allTasksBtn = find.text('Ver Todas as Atividades');
          await _scrollUntilFound(tester, allTasksBtn);
          expect(allTasksBtn, findsOneWidget);
          await tester.tap(allTasksBtn);
          await tester.pumpAndSettle();
          expect(navigator.switchedTabs, [TFMobileTab.tasks]);
          expect(tester.takeException(), isNull);

          final happeningHeader = find.text('ACONTECENDO AGORA');
          await _scrollUntilFound(tester, happeningHeader);
          expect(happeningHeader, findsOneWidget);

          final verFeedBtn = find.text('Ver Feed');
          await _scrollUntilFound(tester, verFeedBtn);
          expect(verFeedBtn, findsOneWidget);
          final verFeedRect = tester.getRect(verFeedBtn);
          expect(verFeedRect.right, lessThanOrEqualTo(testCase.size.width));
          await tester.tap(verFeedBtn);
          await tester.pumpAndSettle();
          expect(navigator.switchedTabs, [TFMobileTab.tasks, TFMobileTab.feed]);
          expect(tester.takeException(), isNull);

          final goToFeedBtn = find.text('Ir para o Feed');
          await _scrollUntilFound(tester, goToFeedBtn);
          expect(goToFeedBtn, findsOneWidget);
          final emptyMsgFinder = find.text('Nenhuma atualização recente no momento.');
          expect(emptyMsgFinder, findsOneWidget);
          final emptyMsgRect = tester.getRect(emptyMsgFinder);
          final goToFeedRect = tester.getRect(goToFeedBtn);
          expect(goToFeedRect.right, lessThanOrEqualTo(testCase.size.width));

          if (testCase.expectsCompactLight) {
            expect(goToFeedRect.top, greaterThanOrEqualTo(emptyMsgRect.bottom - 1.0));
            expect(emptyMsgRect.width, greaterThan(testCase.size.width * 0.55));
          } else {
            expect(goToFeedRect.top, lessThan(emptyMsgRect.bottom));
          }

          await tester.tap(goToFeedBtn);
          await tester.pumpAndSettle();
          expect(
            navigator.switchedTabs,
            [TFMobileTab.tasks, TFMobileTab.feed, TFMobileTab.feed],
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('MobileTodayScreen — Tema Claro (estado preenchido e próxima atividade)', () {
    for (final testCase in _lightMatrixCases) {
      testWidgets(
        'próxima atividade legível, sem overflow e ações ativas em ${testCase.label}',
        (tester) async {
          final navigator = await _pumpTodayScreen(
            tester,
            surfaceSize: testCase.size,
            textScale: testCase.textScale,
            theme: TaskFlowTheme.light(),
            data: _filledViewModel(
              includeLinkedFeedEntity: !testCase.expectsCompactLight,
            ),
          );

          expect(tester.takeException(), isNull);

          final tasksHeader = find.text('MINHAS ATIVIDADES DE HOJE (4)');
          await _scrollUntilFound(tester, tasksHeader);
          expect(tasksHeader, findsOneWidget);

          final cardFinder = find.byType(TFMobileCard);
          await _scrollUntilFound(tester, cardFinder);
          expect(cardFinder, findsOneWidget);

          final card = tester.widget<TFMobileCard>(cardFinder);
          expect(card.stackStatusAboveTitle, testCase.expectsCompactLight);

          final titleFinder = find.descendant(
            of: cardFinder,
            matching: find.text(_longNextTaskTitle),
          );
          final statusFinder = find.descendant(
            of: cardFinder,
            matching: find.byType(TFMobileStatusChip),
          );
          await _scrollUntilFound(tester, titleFinder);
          expect(titleFinder, findsOneWidget);
          expect(statusFinder, findsOneWidget);

          final titleWidget = tester.widget<Text>(titleFinder);
          final titleRect = tester.getRect(titleFinder);
          final statusRect = tester.getRect(statusFinder);

          if (testCase.expectsCompactLight) {
            expect(titleRect.top, greaterThanOrEqualTo(statusRect.bottom));
            expect(titleWidget.maxLines, isNull);
            expect(titleWidget.overflow, isNull);
          } else {
            expect(statusRect.left, greaterThanOrEqualTo(titleRect.right));
            expect(titleWidget.maxLines, 2);
            expect(titleWidget.overflow, TextOverflow.ellipsis);
          }

          final continueBtn = find.text('Continuar Execução');
          await _scrollUntilFound(tester, continueBtn);
          expect(continueBtn, findsOneWidget);
          await tester.tap(continueBtn);
          await tester.pumpAndSettle();
          expect(navigator.openedTaskIds, ['task-next-1']);
          expect(navigator.openedTaskTitles, [_longNextTaskTitle]);
          expect(tester.takeException(), isNull);

          final verFeedBtn = find.text('Ver Feed');
          await _scrollUntilFound(tester, verFeedBtn);
          expect(verFeedBtn, findsOneWidget);
          expect(
            tester.getRect(verFeedBtn).right,
            lessThanOrEqualTo(testCase.size.width),
          );
          await tester.tap(verFeedBtn);
          await tester.pumpAndSettle();
          expect(navigator.switchedTabs, [TFMobileTab.feed]);
          expect(tester.takeException(), isNull);

          if (!testCase.expectsCompactLight) {
            final viewActivityBtn = find.text('Ver atividade');
            await _scrollUntilFound(tester, viewActivityBtn);
            expect(viewActivityBtn, findsOneWidget);
            await tester.tap(viewActivityBtn);
            await tester.pumpAndSettle();
            expect(navigator.openedTaskIds, ['task-next-1', 'task-feed-2']);
          }

          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('MobileTodayScreen — Preservação de Escuro e AXIA', () {
    for (final entry in <String, ThemeData>{
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    }.entries) {
      testWidgets(
        'mantém layout padrão sem opt-in no tema ${entry.key} (preenchido)',
        (tester) async {
          await _pumpTodayScreen(
            tester,
            surfaceSize: const Size(600, 800),
            textScale: 1.25,
            theme: entry.value,
            data: _filledViewModel(),
          );

          expect(tester.takeException(), isNull);
          final cardFinder = find.byType(TFMobileCard);
          await _scrollUntilFound(tester, cardFinder);
          final card = tester.widget<TFMobileCard>(cardFinder);
          expect(card.stackStatusAboveTitle, isFalse);
        },
      );

      testWidgets(
        'mantém layout horizontal da mensagem vazia do feed no tema ${entry.key}',
        (tester) async {
          await _pumpTodayScreen(
            tester,
            surfaceSize: const Size(680, 800),
            textScale: 1.25,
            theme: entry.value,
            data: _emptyViewModel(),
          );

          expect(tester.takeException(), isNull);
          final actionFinder = find.text('Ir para o Feed');
          await _scrollUntilFound(tester, actionFinder);
          final msgRect = tester.getRect(
            find.text('Nenhuma atualização recente no momento.'),
          );
          final actionRect = tester.getRect(actionFinder);
          expect(actionRect.top, lessThan(msgRect.bottom));
        },
      );
    }
  });

  group('TFMobileCard — Chamador existente vs opt-in de Hoje', () {
    testWidgets(
      'preserva layout horizontal com elipse por padrão e empilha somente com opt-in',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            home: Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(16.0),
                children: const [
                  TFMobileCard(
                    key: ValueKey('default-card'),
                    title: _longNextTaskTitle,
                    subtitle: 'Subestação Norte',
                    status: TFOperationalStatus.emExecucao,
                  ),
                  TFMobileCard(
                    key: ValueKey('optin-card'),
                    title: _longNextTaskTitle,
                    subtitle: 'Subestação Norte',
                    status: TFOperationalStatus.emExecucao,
                    stackStatusAboveTitle: true,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        final defaultCardFinder = find.byKey(const ValueKey('default-card'));
        final defaultCard = tester.widget<TFMobileCard>(defaultCardFinder);
        expect(defaultCard.stackStatusAboveTitle, isFalse);

        final defaultTitleFinder = find.descendant(
          of: defaultCardFinder,
          matching: find.text(_longNextTaskTitle),
        );
        final defaultStatusFinder = find.descendant(
          of: defaultCardFinder,
          matching: find.byType(TFMobileStatusChip),
        );
        final defaultTitleWidget = tester.widget<Text>(defaultTitleFinder);
        final defaultTitleRect = tester.getRect(defaultTitleFinder);
        final defaultStatusRect = tester.getRect(defaultStatusFinder);

        expect(defaultStatusRect.left, greaterThanOrEqualTo(defaultTitleRect.right));
        expect(defaultTitleWidget.maxLines, 2);
        expect(defaultTitleWidget.overflow, TextOverflow.ellipsis);

        final optInCardFinder = find.byKey(const ValueKey('optin-card'));
        final optInTitleFinder = find.descendant(
          of: optInCardFinder,
          matching: find.text(_longNextTaskTitle),
        );
        final optInStatusFinder = find.descendant(
          of: optInCardFinder,
          matching: find.byType(TFMobileStatusChip),
        );
        final optInTitleWidget = tester.widget<Text>(optInTitleFinder);
        final optInTitleRect = tester.getRect(optInTitleFinder);
        final optInStatusRect = tester.getRect(optInStatusFinder);

        expect(optInTitleRect.top, greaterThanOrEqualTo(optInStatusRect.bottom));
        expect(optInTitleRect.width, greaterThan(defaultTitleRect.width));
        expect(optInTitleWidget.maxLines, isNull);
        expect(optInTitleWidget.overflow, isNull);
      },
    );
  });
}
