import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../lib/design_system/taskflow_design_system.dart';
import '../../lib/modules/gtd/data/models/gtd_models.dart';
import '../../lib/modules/gtd/presentation/screens/gtd_home_page.dart';
import '../../lib/modules/gtd/presentation/tabs/gtd_agora_tab.dart';
import '../../lib/modules/gtd/presentation/tabs/gtd_projects_tab.dart';
import '../../lib/modules/gtd/presentation/tabs/gtd_someday_tab.dart';
import '../../lib/modules/gtd/presentation/widgets/gtd_empty_state.dart';
import '../../lib/services/usuario_service.dart';

class _ViewportSpec {
  const _ViewportSpec({
    required this.label,
    required this.size,
    required this.textScale,
  });

  final String label;
  final Size size;
  final double textScale;
}

const List<_ViewportSpec> _kViewports = [
  _ViewportSpec(label: '320x640/200%', size: Size(320, 640), textScale: 2.0),
  _ViewportSpec(label: '390x844/160%', size: Size(390, 844), textScale: 1.6),
  _ViewportSpec(label: '768x900/160%', size: Size(768, 900), textScale: 1.6),
  _ViewportSpec(label: '1440x900/100%', size: Size(1440, 900), textScale: 1.0),
];

GtdActionStatus _openActionStatus() {
  for (final status in GtdActionStatus.values) {
    if (status != GtdActionStatus.done) return status;
  }
  return GtdActionStatus.done;
}

class _FakeGtdContext implements GtdContext {
  const _FakeGtdContext({required this.id, required this.name});

  @override
  final String id;

  @override
  final String name;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeUsuario implements Usuario {
  const _FakeUsuario({
    required this.id,
    this.nome,
    required this.email,
  });

  @override
  final String? id;

  @override
  final String? nome;

  @override
  final String email;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeGtdAction implements GtdAction {
  _FakeGtdAction({
    required this.id,
    required this.title,
    this.dueAt,
    this.priority,
    this.energy,
    this.timeMin,
    this.sourceInboxId,
    this.delegatedToUserId,
    this.waitingFor,
    this.isRoutine = false,
    this.recurrenceRule,
    this.alarmAt,
    this.notes,
    GtdActionStatus? status,
  }) : status = status ?? _openActionStatus();

  @override
  final String id;

  @override
  final String title;

  @override
  final DateTime? dueAt;

  @override
  final String? priority;

  @override
  final String? energy;

  @override
  final int? timeMin;

  @override
  final String? sourceInboxId;

  @override
  final String? delegatedToUserId;

  @override
  final String? waitingFor;

  @override
  final bool isRoutine;

  @override
  final String? recurrenceRule;

  @override
  final DateTime? alarmAt;

  @override
  final String? notes;

  @override
  final GtdActionStatus status;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #copyWith) {
      final named = invocation.namedArguments;
      return _FakeGtdAction(
        id: named[#id] as String? ?? id,
        title: named[#title] as String? ?? title,
        dueAt: named.containsKey(#dueAt)
            ? named[#dueAt] as DateTime?
            : dueAt,
        priority: named.containsKey(#priority)
            ? named[#priority] as String?
            : priority,
        energy: named.containsKey(#energy)
            ? named[#energy] as String?
            : energy,
        timeMin: named.containsKey(#timeMin)
            ? named[#timeMin] as int?
            : timeMin,
        sourceInboxId: named.containsKey(#sourceInboxId)
            ? named[#sourceInboxId] as String?
            : sourceInboxId,
        delegatedToUserId: named.containsKey(#delegatedToUserId)
            ? named[#delegatedToUserId] as String?
            : delegatedToUserId,
        waitingFor: named.containsKey(#waitingFor)
            ? named[#waitingFor] as String?
            : waitingFor,
        isRoutine: named[#isRoutine] as bool? ?? isRoutine,
        recurrenceRule: named.containsKey(#recurrenceRule)
            ? named[#recurrenceRule] as String?
            : recurrenceRule,
        alarmAt: named.containsKey(#alarmAt)
            ? named[#alarmAt] as DateTime?
            : alarmAt,
        notes: named.containsKey(#notes) ? named[#notes] as String? : notes,
        status: named[#status] as GtdActionStatus? ?? status,
      );
    }
    return super.noSuchMethod(invocation);
  }
}

List<GtdContext> _sampleContexts() => const [
  _FakeGtdContext(id: 'ctx-office', name: '@Escritório'),
  _FakeGtdContext(id: 'ctx-calls', name: '@Ligações'),
];

List<Usuario> _sampleUsers() => const [
  _FakeUsuario(id: 'user-owner', nome: 'Mariana Costa', email: 'mariana@tf.local'),
  _FakeUsuario(id: 'user-ops', nome: 'Carlos Mendes', email: 'carlos@tf.local'),
];

List<GtdAction> _sampleAgoraActions() => [
  _FakeGtdAction(
    id: 'act-agora-1',
    title: 'Revisar cronograma operacional da semana',
    dueAt: DateTime.utc(2026, 4, 20, 14, 30),
    priority: 'high',
    energy: 'high',
    timeMin: 30,
    delegatedToUserId: 'user-ops',
    waitingFor: 'Confirmação da equipe de campo',
    isRoutine: true,
    recurrenceRule: 'weekly',
    alarmAt: DateTime.utc(2026, 4, 20, 13, 0),
    notes: 'Alinhado com a diretoria.',
  ),
  _FakeGtdAction(
    id: 'act-agora-2',
    title: 'Validar checklist de entrega do lote B',
    priority: 'med',
    energy: 'low',
    timeMin: 15,
  ),
];

List<GtdAction> _sampleSomedayActions() => [
  _FakeGtdAction(
    id: 'act-someday-1',
    title: 'Estruturar catálogo de fornecedores regionais',
    dueAt: DateTime.utc(2026, 5, 10, 10, 0),
    priority: 'med',
    energy: 'med',
    notes: 'Avaliar critérios de prazo e SLA.',
    delegatedToUserId: 'user-ops',
    waitingFor: 'Planilha consolidada',
  ),
];

List<GtdProject> _sampleProjects() => [
  GtdProject(
    id: 'proj-1',
    userId: 'user-owner',
    name: 'Modernização da malha operacional Q2',
    notes: 'Fase 1 concluída. Próximo: orçamento.',
    createdAt: DateTime.utc(2026, 4, 1, 9, 0),
    updatedAt: DateTime.utc(2026, 4, 12, 14, 30),
  ),
];

List<GtdAction> _sampleProjectActions() => [
  _FakeGtdAction(
    id: 'proj-act-1',
    title: 'Aprovar escopo de sensores na unidade Norte',
    priority: 'high',
    notes: 'Aguardando revisão do anexo técnico para fechar etapa.',
    delegatedToUserId: 'user-ops',
    waitingFor: 'Validação de engenharia',
    status: _openActionStatus(),
  ),
  _FakeGtdAction(
    id: 'proj-act-2',
    title: 'Publicar ata de kickoff do projeto',
    priority: 'low',
    status: GtdActionStatus.done,
  ),
];

void _configureViewport(WidgetTester tester, _ViewportSpec spec) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = spec.size;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Widget _wrapWithTheme({
  required ThemeData theme,
  required double textScale,
  required Widget child,
}) {
  return MaterialApp(
    theme: theme,
    builder: (context, appChild) {
      final media = MediaQuery.of(context);
      return MediaQuery(
        data: media.copyWith(textScaler: TextScaler.linear(textScale)),
        child: appChild!,
      );
    },
    home: Scaffold(body: child),
  );
}

Widget _wrapHomeWithTheme({
  Key? homeKey,
  required ThemeData theme,
  required double textScale,
  required Widget agoraTab,
  required Widget somedayTab,
  required Widget projectsTab,
}) {
  return MaterialApp(
    theme: theme,
    builder: (context, appChild) {
      final media = MediaQuery.of(context);
      return MediaQuery(
        data: media.copyWith(textScaler: TextScaler.linear(textScale)),
        child: appChild!,
      );
    },
    home: GtdHomePage(
      key: homeKey,
      canAccessOverride: true,
      currentUserIdOverride: 'user-owner',
      initializeSyncOverride: (_) async {},
      tabBuildersOverride: (_) => [
        const SizedBox.shrink(),
        const SizedBox.shrink(),
        const SizedBox.shrink(),
        agoraTab,
        somedayTab,
        const SizedBox.shrink(),
        projectsTab,
        const SizedBox.shrink(),
      ],
    ),
  );
}

Future<List<FlutterErrorDetails>> _captureFlutterErrors(
  Future<void> Function() body,
) async {
  final captured = <FlutterErrorDetails>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    captured.add(details);
  };
  try {
    await body();
  } finally {
    FlutterError.onError = previous;
  }
  return captured;
}

void _expectHorizontallyInsideViewport(
  WidgetTester tester,
  Finder finder,
  double viewportWidth, {
  required String description,
}) {
  expect(finder, findsOneWidget, reason: '$description deve existir');
  final rect = tester.getRect(finder);
  expect(
    rect.left,
    greaterThanOrEqualTo(-0.5),
    reason: '$description left=${rect.left} fora do viewport',
  );
  expect(
    rect.right,
    lessThanOrEqualTo(viewportWidth + 0.5),
    reason: '$description right=${rect.right} excede $viewportWidth',
  );
}

void main() {
  group('Detecção exclusiva do tema Claro (paridade Escuro e AXIA)', () {
    testWidgets('ativa evolução apenas em TaskFlowTheme.light()', (
      tester,
    ) async {
      Future<({bool agora, bool someday, bool projects})> checkTheme(
        ThemeData theme,
      ) async {
        late bool agora;
        late bool someday;
        late bool projects;
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            themeAnimationDuration: Duration.zero,
            home: Builder(
              builder: (context) {
                agora = isClaroGtdAgoraTheme(context);
                someday = isClaroGtdSomedayTheme(context);
                projects = isClaroGtdProjectsTheme(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        return (agora: agora, someday: someday, projects: projects);
      }

      final light = await checkTheme(TaskFlowTheme.light());
      expect(light.agora, isTrue);
      expect(light.someday, isTrue);
      expect(light.projects, isTrue);

      final dark = await checkTheme(TaskFlowTheme.dark());
      expect(dark.agora, isFalse);
      expect(dark.someday, isFalse);
      expect(dark.projects, isFalse);

      final axia = await checkTheme(TaskFlowTheme.axia());
      expect(axia.agora, isFalse);
      expect(axia.someday, isFalse);
      expect(axia.projects, isFalse);
    });

    for (final entry in <String, ThemeData>{
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    }.entries) {
      testWidgets(
        'mantém layout legado e sem marcadores Claro em ${entry.key}',
        (tester) async {
          _configureViewport(tester, _kViewports.last);

          // Agora vazio em Escuro/AXIA
          await tester.pumpWidget(
            _wrapWithTheme(
              theme: entry.value,
              textScale: 1.0,
              child: GtdAgoraTab(
                getContextsOverride: () async => _sampleContexts(),
                listarUsuariosOverride: ({bool apenasAtivos = true}) async =>
                    _sampleUsers(),
                getNextActionsOverride: ({
                  String? contextId,
                  String? energy,
                  String? priority,
                  bool withDueOnly = false,
                  bool withoutDueOnly = false,
                  String? search,
                }) async => const [],
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('gtd_agora_claro_surface')), findsNothing);
          expect(find.byKey(const ValueKey('gtd_agora_claro_empty_panel')), findsNothing);
          expect(find.byKey(const ValueKey('gtd_empty_state_claro_icon_badge')), findsNothing);
          expect(find.text('Nenhuma próxima ação'), findsOneWidget);

          // Algum dia em Escuro/AXIA
          await tester.pumpWidget(
            _wrapWithTheme(
              theme: entry.value,
              textScale: 1.0,
              child: GtdSomedayTab(
                listarUsuariosOverride: ({bool apenasAtivos = true}) async =>
                    _sampleUsers(),
                getSomedayActionsOverride: ({String? search}) async =>
                    _sampleSomedayActions(),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('gtd_someday_claro_surface')), findsNothing);
          expect(find.text('Colocar no calendário'), findsOneWidget);
          expect(find.text('Voltar para Agora'), findsOneWidget);

          // Projetos em Escuro/AXIA (detalhe com AppBar legado)
          await tester.pumpWidget(
            _wrapWithTheme(
              theme: entry.value,
              textScale: 1.0,
              child: GtdProjectsTab(
                getProjectsOverride: () async => _sampleProjects(),
                getProjectProgressOverride: () async => {
                  'proj-1': (done: 1, total: 2),
                },
                listarUsuariosOverride: ({bool apenasAtivos = true}) async =>
                    _sampleUsers(),
                getActionsByProjectOverride: (_) async => _sampleProjectActions(),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('gtd_projects_claro_surface')), findsNothing);
          await tester.tap(find.text('Modernização da malha operacional Q2'));
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('gtd_projects_claro_detail_header')), findsNothing);
          expect(find.byType(AppBar), findsOneWidget);
          expect(find.text('Adicionar ação'), findsOneWidget);
        },
      );
    }
  });

  group('Antes x Depois com os mesmos fixtures no tema Claro', () {
    testWidgets(
      'Algum dia 320x640/200%: Antes estoura Row e oculta ações; Depois mantém todas alcançáveis sem overflow',
      (tester) async {
        const spec = _ViewportSpec(
          label: '320x640/200%',
          size: Size(320, 640),
          textScale: 2.0,
        );
        _configureViewport(tester, spec);

        final movedToNext = <String>[];

        Widget buildSomeday({required bool legacy}) {
          return _wrapWithTheme(
            theme: TaskFlowTheme.light(),
            textScale: spec.textScale,
            child: GtdSomedayTab(
              key: ValueKey('someday_before_after_$legacy'),
              forceLegacyLayout: legacy,
              listarUsuariosOverride: ({bool apenasAtivos = true}) async =>
                  _sampleUsers(),
              getSomedayActionsOverride: ({String? search}) async =>
                  _sampleSomedayActions(),
              moveToNextOverride: (a, {DateTime? dueAt}) async {
                movedToNext.add(a.id);
              },
            ),
          );
        }

        // ANTES (legado 9d5af11)
        final beforeErrors = await _captureFlutterErrors(() async {
          await tester.pumpWidget(buildSomeday(legacy: true));
          await tester.pumpAndSettle();
        });
        expect(
          beforeErrors.any(
            (e) => e.exceptionAsString().contains('overflowed'),
          ),
          isTrue,
          reason: 'Baseline 9d5af11 em Algum dia estoura o Row em 320x640/200%',
        );

        // DEPOIS (Claro evoluído)
        final afterErrors = await _captureFlutterErrors(() async {
          await tester.pumpWidget(buildSomeday(legacy: false));
          await tester.pumpAndSettle();
        });
        expect(afterErrors, isEmpty);
        expect(
          find.byKey(const ValueKey('gtd_someday_claro_actions_act-someday-1')),
          findsOneWidget,
        );

        final calendarBtn = find.text('Colocar no calendário');
        final moveBtn = find.text('Voltar para Agora');
        final moreBtn = find.byIcon(Icons.more_vert);

        await tester.ensureVisible(calendarBtn);
        await tester.pumpAndSettle();
        _expectHorizontallyInsideViewport(
          tester,
          calendarBtn,
          spec.size.width,
          description: 'Colocar no calendário',
        );

        await tester.ensureVisible(moveBtn);
        await tester.pumpAndSettle();
        _expectHorizontallyInsideViewport(
          tester,
          moveBtn,
          spec.size.width,
          description: 'Voltar para Agora',
        );

        await tester.ensureVisible(moreBtn);
        await tester.pumpAndSettle();
        _expectHorizontallyInsideViewport(
          tester,
          moreBtn,
          spec.size.width,
          description: 'Menu mais ações',
        );

        await tester.ensureVisible(moveBtn);
        await tester.pumpAndSettle();
        await tester.tap(moveBtn);
        await tester.pumpAndSettle();
        expect(movedToNext, ['act-someday-1']);
      },
    );

    testWidgets(
      'Agora vazio em 320x640/200% dentro da GtdHomePage: Antes comprime área vazia; Depois apresenta GtdEmptyState íntegro e rolável',
      (tester) async {
        const spec = _ViewportSpec(
          label: '320x640/200%',
          size: Size(320, 640),
          textScale: 2.0,
        );
        _configureViewport(tester, spec);

        Widget buildHome({required bool legacy}) {
          return _wrapHomeWithTheme(
            homeKey: ValueKey('home_agora_empty_$legacy'),
            theme: TaskFlowTheme.light(),
            textScale: spec.textScale,
            agoraTab: GtdAgoraTab(
              key: ValueKey('agora_empty_$legacy'),
              forceLegacyLayout: legacy,
              getContextsOverride: () async => _sampleContexts(),
              listarUsuariosOverride: ({bool apenasAtivos = true}) async =>
                  _sampleUsers(),
              getNextActionsOverride: ({
                String? contextId,
                String? energy,
                String? priority,
                bool withDueOnly = false,
                bool withoutDueOnly = false,
                String? search,
              }) async => const [],
            ),
            somedayTab: const SizedBox.shrink(),
            projectsTab: const SizedBox.shrink(),
          );
        }

        // ANTES (legado 9d5af11)
        await _captureFlutterErrors(() async {
          await tester.pumpWidget(buildHome(legacy: true));
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('Agora'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Agora'));
          await tester.pumpAndSettle();
        });
        expect(
          find.byKey(const ValueKey('gtd_agora_claro_empty_panel')),
          findsNothing,
        );

        // DEPOIS (Claro evoluído)
        final afterErrors = await _captureFlutterErrors(() async {
          await tester.pumpWidget(buildHome(legacy: false));
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('Agora'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Agora'));
          await tester.pumpAndSettle();
        });
        expect(afterErrors, isEmpty);
        expect(
          find.byKey(const ValueKey('gtd_agora_claro_empty_panel')),
          findsOneWidget,
        );
        expect(find.byType(GtdEmptyState), findsOneWidget);
        expect(
          find.byKey(const ValueKey('gtd_empty_state_claro_icon_badge')),
          findsOneWidget,
        );

        await tester.ensureVisible(find.text('Nenhuma próxima ação'));
        await tester.pumpAndSettle();
        _expectHorizontallyInsideViewport(
          tester,
          find.text('Nenhuma próxima ação'),
          spec.size.width,
          description: 'Título estado vazio Agora',
        );
      },
    );

    testWidgets(
      'Projetos detalhe 320x640/200% vs 1440x900/100%: Antes aperta linha de ações; Depois empilha no compacto e preserva linha única no desktop',
      (tester) async {
        const compactSpec = _ViewportSpec(
          label: '320x640/200%',
          size: Size(320, 640),
          textScale: 2.0,
        );
        _configureViewport(tester, compactSpec);

        Widget buildProjects({required bool legacy, required double scale}) {
          return _wrapWithTheme(
            theme: TaskFlowTheme.light(),
            textScale: scale,
            child: GtdProjectsTab(
              key: ValueKey('projects_before_after_${legacy}_$scale'),
              forceLegacyLayout: legacy,
              getProjectsOverride: () async => _sampleProjects(),
              getProjectProgressOverride: () async => {
                'proj-1': (done: 1, total: 2),
              },
              listarUsuariosOverride: ({bool apenasAtivos = true}) async =>
                  _sampleUsers(),
              getActionsByProjectOverride: (_) async => _sampleProjectActions(),
            ),
          );
        }

        // ANTES (320x640/200%)
        final beforeErrors = await _captureFlutterErrors(() async {
          await tester.pumpWidget(
            buildProjects(legacy: true, scale: compactSpec.textScale),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Modernização da malha operacional Q2'));
          await tester.pumpAndSettle();
        });
        expect(
          beforeErrors.any(
            (e) => e.exceptionAsString().contains('overflowed'),
          ),
          isTrue,
          reason:
              'Baseline 9d5af11 em Projetos sofre aperto/overflow na linha de ações em 320x640/200%',
        );

        // DEPOIS (320x640/200%)
        final afterCompactErrors = await _captureFlutterErrors(() async {
          await tester.pumpWidget(
            buildProjects(legacy: false, scale: compactSpec.textScale),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Modernização da malha operacional Q2'));
          await tester.pumpAndSettle();
        });
        expect(afterCompactErrors, isEmpty);

        final actionBar = find.byKey(
          const ValueKey('gtd_projects_claro_detail_actions'),
        );
        final addBtn = find.descendant(
          of: actionBar,
          matching: find.text('Adicionar ação'),
        );
        final andamentoBtn = find.descendant(
          of: actionBar,
          matching: find.text('Andamento'),
        );
        final addRectCompact = tester.getRect(addBtn);
        final andamentoRectCompact = tester.getRect(andamentoBtn);
        expect(
          andamentoRectCompact.top,
          greaterThanOrEqualTo(addRectCompact.bottom),
          reason: 'No viewport compacto 320x640/200% os botões devem empilhar',
        );
        _expectHorizontallyInsideViewport(
          tester,
          addBtn,
          compactSpec.size.width,
          description: 'Adicionar ação compacto',
        );
        _expectHorizontallyInsideViewport(
          tester,
          andamentoBtn,
          compactSpec.size.width,
          description: 'Andamento projeto compacto',
        );

        // DEPOIS (1440x900/100% — preserva densidade de desktop em linha única)
        const desktopSpec = _ViewportSpec(
          label: '1440x900/100%',
          size: Size(1440, 900),
          textScale: 1.0,
        );
        tester.view.physicalSize = desktopSpec.size;
        final afterDesktopErrors = await _captureFlutterErrors(() async {
          await tester.pumpWidget(
            buildProjects(legacy: false, scale: desktopSpec.textScale),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Modernização da malha operacional Q2'));
          await tester.pumpAndSettle();
        });
        expect(afterDesktopErrors, isEmpty);

        final addRectDesktop = tester.getRect(addBtn);
        final andamentoRectDesktop = tester.getRect(andamentoBtn);
        expect(
          (addRectDesktop.center.dy - andamentoRectDesktop.center.dy).abs(),
          lessThan(4.0),
          reason:
              'No desktop 1440x900/100% Adicionar ação e Andamento permanecem na mesma linha',
        );
      },
    );
  });

  group('Matriz responsiva nas 4 dimensões no Claro (sucesso e vazio)', () {
    for (final spec in _kViewports) {
      testWidgets('Agora sucesso e vazio sem overflow em ${spec.label}', (
        tester,
      ) async {
        _configureViewport(tester, spec);

        var actions = _sampleAgoraActions();
        final errors = await _captureFlutterErrors(() async {
          await tester.pumpWidget(
            _wrapWithTheme(
              theme: TaskFlowTheme.light(),
              textScale: spec.textScale,
              child: GtdAgoraTab(
                getContextsOverride: () async => _sampleContexts(),
                listarUsuariosOverride: ({bool apenasAtivos = true}) async =>
                    _sampleUsers(),
                getNextActionsOverride: ({
                  String? contextId,
                  String? energy,
                  String? priority,
                  bool withDueOnly = false,
                  bool withoutDueOnly = false,
                  String? search,
                }) async {
                  if (search != null && search.isNotEmpty) {
                    return actions
                        .where(
                          (a) => a.title
                              .toLowerCase()
                              .contains(search.toLowerCase()),
                        )
                        .toList();
                  }
                  return actions;
                },
              ),
            ),
          );
          await tester.pumpAndSettle();
        });
        expect(errors, isEmpty, reason: 'Agora sucesso em ${spec.label}');
        expect(find.text('Revisar cronograma operacional da semana'), findsOneWidget);
        expect(find.text('Contexto'), findsOneWidget);
        expect(find.text('Energia'), findsOneWidget);
        expect(find.text('Prioridade'), findsOneWidget);
        expect(find.text('Com data'), findsOneWidget);
        expect(find.text('Sem data'), findsOneWidget);

        final actionWrap = find.byKey(
          const ValueKey('gtd_agora_claro_actions_act-agora-1'),
        );
        final concluirBtn = find.descendant(
          of: actionWrap,
          matching: find.text('Concluir'),
        );
        await tester.ensureVisible(concluirBtn);
        await tester.pumpAndSettle();
        _expectHorizontallyInsideViewport(
          tester,
          concluirBtn,
          spec.size.width,
          description: 'Concluir em Agora (${spec.label})',
        );

        // Filtra busca sem resultado -> estado vazio com ação "Limpar filtros"
        final searchField = find.byWidgetPredicate(
          (widget) =>
              widget is TextField &&
              widget.decoration?.hintText == 'Buscar ações',
        );
        final verticalScrollable = find.descendant(
          of: find.byType(CustomScrollView),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          ),
        );
        expect(verticalScrollable, findsOneWidget);
        await tester.scrollUntilVisible(
          searchField.hitTestable(),
          -200,
          scrollable: verticalScrollable,
        );
        await tester.pumpAndSettle();
        expect(searchField.hitTestable(), findsOneWidget);
        await tester.enterText(searchField.hitTestable(), 'inexistente-xyz');
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('gtd_agora_claro_empty_panel')),
          findsOneWidget,
        );
        final clearBtn = find.byKey(
          const ValueKey('gtd_agora_claro_clear_filters'),
        );
        await tester.ensureVisible(clearBtn);
        await tester.pumpAndSettle();
        _expectHorizontallyInsideViewport(
          tester,
          clearBtn,
          spec.size.width,
          description: 'Limpar filtros em Agora (${spec.label})',
        );
        await tester.tap(clearBtn);
        await tester.pumpAndSettle();
        expect(find.text('Revisar cronograma operacional da semana'), findsOneWidget);
      });

      testWidgets('Algum dia ações alcançáveis sem overflow em ${spec.label}', (
        tester,
      ) async {
        _configureViewport(tester, spec);

        final errors = await _captureFlutterErrors(() async {
          await tester.pumpWidget(
            _wrapWithTheme(
              theme: TaskFlowTheme.light(),
              textScale: spec.textScale,
              child: GtdSomedayTab(
                listarUsuariosOverride: ({bool apenasAtivos = true}) async =>
                    _sampleUsers(),
                getSomedayActionsOverride: ({String? search}) async =>
                    _sampleSomedayActions(),
              ),
            ),
          );
          await tester.pumpAndSettle();
        });
        expect(errors, isEmpty, reason: 'Algum dia em ${spec.label}');

        for (final label in ['Colocar no calendário', 'Voltar para Agora']) {
          final finder = find.text(label);
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
          _expectHorizontallyInsideViewport(
            tester,
            finder,
            spec.size.width,
            description: '$label (${spec.label})',
          );
        }

        final moreFinder = find.byIcon(Icons.more_vert);
        await tester.ensureVisible(moreFinder);
        await tester.pumpAndSettle();
        _expectHorizontallyInsideViewport(
          tester,
          moreFinder,
          spec.size.width,
          description: 'Menu Algum dia (${spec.label})',
        );
      });

      testWidgets('Projetos lista e detalhe sem overflow em ${spec.label}', (
        tester,
      ) async {
        _configureViewport(tester, spec);

        final errors = await _captureFlutterErrors(() async {
          await tester.pumpWidget(
            _wrapWithTheme(
              theme: TaskFlowTheme.light(),
              textScale: spec.textScale,
              child: GtdProjectsTab(
                getProjectsOverride: () async => _sampleProjects(),
                getProjectProgressOverride: () async => {
                  'proj-1': (done: 1, total: 2),
                },
                listarUsuariosOverride: ({bool apenasAtivos = true}) async =>
                    _sampleUsers(),
                getActionsByProjectOverride: (_) async => _sampleProjectActions(),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('1 / 2 ações'), findsOneWidget);
          await tester.tap(find.text('Modernização da malha operacional Q2'));
          await tester.pumpAndSettle();
        });
        expect(errors, isEmpty, reason: 'Projetos detalhe em ${spec.label}');

        final detailActions = find.byKey(
          const ValueKey('gtd_projects_claro_detail_actions'),
        );
        _expectHorizontallyInsideViewport(
          tester,
          find.descendant(
            of: detailActions,
            matching: find.text('Adicionar ação'),
          ),
          spec.size.width,
          description: 'Adicionar ação (${spec.label})',
        );
        _expectHorizontallyInsideViewport(
          tester,
          find.descendant(
            of: detailActions,
            matching: find.text('Andamento'),
          ),
          spec.size.width,
          description: 'Andamento projeto (${spec.label})',
        );

        final itemRow = find.byKey(
          const ValueKey('gtd_projects_claro_action_row_proj-act-1'),
        );
        await tester.ensureVisible(itemRow);
        await tester.pumpAndSettle();
        _expectHorizontallyInsideViewport(
          tester,
          find.descendant(of: itemRow, matching: find.text('Andamento')),
          spec.size.width,
          description: 'Andamento item (${spec.label})',
        );
        _expectHorizontallyInsideViewport(
          tester,
          find.descendant(of: itemRow, matching: find.byIcon(Icons.more_vert)),
          spec.size.width,
          description: 'Menu item (${spec.label})',
        );
      });
    }
  });

  group('Estados de carregamento, erro, recuperação e comandos no Claro', () {
    testWidgets('Agora cobre carregamento, erro com retry, filtros e comandos', (
      tester,
    ) async {
      _configureViewport(tester, _kViewports.last);

      // Carregamento
      final completer = Completer<List<GtdAction>>();
      await tester.pumpWidget(
        _wrapWithTheme(
          theme: TaskFlowTheme.light(),
          textScale: 1.0,
          child: GtdAgoraTab(
            key: const ValueKey('agora_loading_case'),
            getContextsOverride: () async => _sampleContexts(),
            listarUsuariosOverride: ({bool apenasAtivos = true}) async =>
                _sampleUsers(),
            getNextActionsOverride: ({
              String? contextId,
              String? energy,
              String? priority,
              bool withDueOnly = false,
              bool withoutDueOnly = false,
              String? search,
            }) => completer.future,
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      completer.complete(_sampleAgoraActions());
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);

      // Erro -> Tentar novamente -> Sucesso + Concluir + Algum dia
      var shouldFail = true;
      var items = List<GtdAction>.from(_sampleAgoraActions());
      final completed = <String>[];
      final movedToSomeday = <String>[];
      String? lastPriorityFilter;
      bool lastWithDueFilter = false;

      await tester.pumpWidget(
        _wrapWithTheme(
          theme: TaskFlowTheme.light(),
          textScale: 1.0,
          child: GtdAgoraTab(
            key: const ValueKey('agora_error_and_commands_case'),
            getContextsOverride: () async => _sampleContexts(),
            listarUsuariosOverride: ({bool apenasAtivos = true}) async =>
                _sampleUsers(),
            getNextActionsOverride: ({
              String? contextId,
              String? energy,
              String? priority,
              bool withDueOnly = false,
              bool withoutDueOnly = false,
              String? search,
            }) async {
              lastPriorityFilter = priority;
              lastWithDueFilter = withDueOnly;
              if (shouldFail) throw Exception('Falha simulada em Agora');
              return items.where((a) {
                if (priority != null && a.priority != priority) return false;
                if (withDueOnly && a.dueAt == null) return false;
                return true;
              }).toList();
            },
            completeActionOverride: (a) async {
              completed.add(a.id);
              items.removeWhere((item) => item.id == a.id);
            },
            moveToSomedayOverride: (a) async {
              movedToSomeday.add(a.id);
              items.removeWhere((item) => item.id == a.id);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('gtd_agora_claro_error_panel')),
        findsOneWidget,
      );

      shouldFail = false;
      await tester.tap(find.text('Tentar novamente'));
      await tester.pumpAndSettle();
      expect(find.text('Revisar cronograma operacional da semana'), findsOneWidget);

      // Filtro Prioridade + Com data
      await tester.tap(find.text('Prioridade'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(SimpleDialog),
          matching: find.text('Alta'),
        ),
      );
      await tester.pumpAndSettle();
      expect(lastPriorityFilter, 'high');

      await tester.tap(find.text('Com data'));
      await tester.pumpAndSettle();
      expect(lastWithDueFilter, isTrue);

      // Comando Concluir
      await tester.tap(find.text('Concluir').first);
      await tester.pumpAndSettle();
      expect(completed, ['act-agora-1']);

      // Limpa filtros e move o restante para Algum dia
      await tester.tap(
        find.byKey(const ValueKey('gtd_agora_claro_clear_filters')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Algum dia').first);
      await tester.pumpAndSettle();
      expect(movedToSomeday, ['act-agora-2']);
      expect(
        find.byKey(const ValueKey('gtd_agora_claro_empty_panel')),
        findsOneWidget,
      );
    });

    testWidgets(
      'Algum dia cobre carregamento, erro com retry, vazio e edição via menu',
      (tester) async {
        _configureViewport(tester, _kViewports.last);

        // Carregamento
        final completer = Completer<List<GtdAction>>();
        await tester.pumpWidget(
          _wrapWithTheme(
            theme: TaskFlowTheme.light(),
            textScale: 1.0,
            child: GtdSomedayTab(
              key: const ValueKey('someday_loading_case'),
              listarUsuariosOverride: ({bool apenasAtivos = true}) async =>
                  _sampleUsers(),
              getSomedayActionsOverride: ({String? search}) => completer.future,
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        completer.complete(const []);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('gtd_someday_claro_empty_panel')),
          findsOneWidget,
        );

        // Erro -> retry -> editar via PopupMenuButton
        var shouldFail = true;
        var items = List<GtdAction>.from(_sampleSomedayActions());
        String? updatedTitle;

        await tester.pumpWidget(
          _wrapWithTheme(
            theme: TaskFlowTheme.light(),
            textScale: 1.0,
            child: GtdSomedayTab(
              key: const ValueKey('someday_error_and_edit_case'),
              listarUsuariosOverride: ({bool apenasAtivos = true}) async =>
                  _sampleUsers(),
              getSomedayActionsOverride: ({String? search}) async {
                if (shouldFail) throw Exception('Falha simulada em Algum dia');
                return items;
              },
              updateActionOverride: (updated) async {
                updatedTitle = updated.title;
                items = items
                    .map((a) => a.id == updated.id ? updated : a)
                    .toList();
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('gtd_someday_claro_error_panel')),
          findsOneWidget,
        );

        shouldFail = false;
        await tester.tap(find.text('Tentar novamente'));
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Editar'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextField),
          ),
          'Catálogo regional revisado',
        );
        await tester.tap(find.text('Salvar'));
        await tester.pumpAndSettle();

        expect(updatedTitle, 'Catálogo regional revisado');
        expect(find.text('Catálogo regional revisado'), findsOneWidget);
      },
    );

    testWidgets(
      'Projetos cobre carregamento, erro na lista e detalhe, vazio, criação de ação e andamento',
      (tester) async {
        _configureViewport(tester, _kViewports.last);

        // Carregamento + vazio da lista
        final projectsCompleter = Completer<List<GtdProject>>();
        await tester.pumpWidget(
          _wrapWithTheme(
            theme: TaskFlowTheme.light(),
            textScale: 1.0,
            child: GtdProjectsTab(
              key: const ValueKey('projects_loading_case'),
              getProjectsOverride: () => projectsCompleter.future,
              getProjectProgressOverride: () async => const {},
              listarUsuariosOverride: ({bool apenasAtivos = true}) async =>
                  _sampleUsers(),
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        projectsCompleter.complete(const []);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('gtd_projects_claro_empty_panel')),
          findsOneWidget,
        );
        expect(find.text('Novo projeto'), findsOneWidget);

        // Erro na lista -> retry -> abrir projeto -> erro no detalhe -> retry -> vazio -> adicionar ação -> andamento
        var failProjects = true;
        var failActions = true;
        final projectActions = <GtdAction>[];
        String? savedProjectNotes;

        await tester.pumpWidget(
          _wrapWithTheme(
            theme: TaskFlowTheme.light(),
            textScale: 1.0,
            child: GtdProjectsTab(
              key: const ValueKey('projects_error_and_commands_case'),
              getProjectsOverride: () async {
                if (failProjects) throw Exception('Falha simulada Projetos');
                return _sampleProjects();
              },
              getProjectProgressOverride: () async => {
                'proj-1': (done: 0, total: projectActions.length),
              },
              listarUsuariosOverride: ({bool apenasAtivos = true}) async =>
                  _sampleUsers(),
              getActionsByProjectOverride: (_) async {
                if (failActions) throw Exception('Falha simulada Ações');
                return List<GtdAction>.from(projectActions);
              },
              createActionOverride: ({
                required String title,
                required String projectId,
              }) async {
                projectActions.add(
                  _FakeGtdAction(id: 'created-1', title: title),
                );
              },
              updateProjectOverride: (updated) async {
                savedProjectNotes = updated.notes;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('gtd_projects_claro_error_panel')),
          findsOneWidget,
        );

        failProjects = false;
        await tester.tap(find.text('Tentar novamente'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Modernização da malha operacional Q2'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('gtd_projects_claro_detail_error_panel')),
          findsOneWidget,
        );

        failActions = false;
        await tester.tap(find.text('Tentar novamente'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('gtd_projects_claro_detail_empty_panel')),
          findsOneWidget,
        );

        // Adicionar ação
        await tester.tap(find.text('Adicionar ação'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextField),
          ),
          'Mapear fornecedores',
        );
        await tester.tap(find.text('Adicionar'));
        await tester.pumpAndSettle();
        expect(find.text('Mapear fornecedores'), findsOneWidget);

        // Andamento do projeto
        final detailActions = find.byKey(
          const ValueKey('gtd_projects_claro_detail_actions'),
        );
        await tester.tap(
          find.descendant(of: detailActions, matching: find.text('Andamento')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextField),
          ),
          'Fase 2 iniciada com sucesso.',
        );
        await tester.tap(find.text('Salvar'));
        await tester.pumpAndSettle();
        expect(savedProjectNotes, 'Fase 2 iniciada com sucesso.');

        // Voltar para lista de projetos
        await tester.tap(find.byIcon(Icons.arrow_back));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('gtd_projects_claro_card_proj-1')),
          findsOneWidget,
        );
      },
    );
  });
}
