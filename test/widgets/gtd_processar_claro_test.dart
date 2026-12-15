import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/modules/gtd/data/models/gtd_models.dart';
import 'package:task2026/modules/gtd/domain/usecases/gtd_actions_usecase.dart';
import 'package:task2026/modules/gtd/domain/usecases/gtd_inbox_usecase.dart';
import 'package:task2026/modules/gtd/domain/usecases/gtd_projects_usecase.dart';
import 'package:task2026/modules/gtd/domain/usecases/gtd_reference_usecase.dart';
import 'package:task2026/modules/gtd/presentation/screens/gtd_home_page.dart';
import 'package:task2026/modules/gtd/presentation/tabs/gtd_process_tab.dart';
import 'package:task2026/services/usuario_service.dart';

const List<({String label, Size size, double textScale})> _kClaroViewports = [
  (label: '320x640 @ 200%', size: Size(320, 640), textScale: 2.0),
  (label: '390x844 @ 160%', size: Size(390, 844), textScale: 1.6),
  (label: '768x900 @ 160%', size: Size(768, 900), textScale: 1.6),
  (label: '1440x900 @ 100%', size: Size(1440, 900), textScale: 1.0),
];

final DateTime _kBaseTime = DateTime.utc(2026, 12, 13, 9, 0);

class _FakeGtdStore {
  _FakeGtdStore({
    List<GtdInboxItem>? inboxItems,
    List<GtdProject>? projects,
    List<GtdContext>? contexts,
    List<Usuario>? usuarios,
    List<GtdAction>? actions,
  }) : inboxItems = inboxItems ?? _defaultInboxItems(),
       projects = projects ?? _defaultProjects(),
       contexts = contexts ?? _defaultContexts(),
       usuarios = usuarios ?? _defaultUsuarios(),
       actions = actions ?? [];

  final List<GtdInboxItem> inboxItems;
  final List<GtdProject> projects;
  final List<GtdContext> contexts;
  final List<Usuario> usuarios;
  final List<GtdAction> actions;
  final List<GtdReferenceItem> references = [];
  final List<({GtdAction action, String waitingFor, String? delegatedToUserId})>
  waitingCalls = [];

  int _idCounter = 100;

  String nextId(String prefix) {
    _idCounter += 1;
    return '$prefix-$_idCounter';
  }

  /// Espelha a ordenação preexistente de `GtdLocalStorage.getActions`:
  /// `due_at ASC NULLS LAST, created_at ASC`.
  List<GtdAction> sortedNextActions() {
    final next = actions
        .where((a) => a.status == GtdActionStatus.next)
        .toList();
    next.sort((a, b) {
      if (a.dueAt != null && b.dueAt != null) {
        final cmp = a.dueAt!.compareTo(b.dueAt!);
        if (cmp != 0) return cmp;
      } else if (a.dueAt != null) {
        return -1;
      } else if (b.dueAt != null) {
        return 1;
      }
      return a.createdAt.compareTo(b.createdAt);
    });
    return next;
  }

  static List<GtdInboxItem> _defaultInboxItems() => [
    GtdInboxItem(
      id: 'inbox-1',
      userId: 'user-artificial-1',
      content: 'Consolidar roteiro artificial de testes de campo',
      createdAt: _kBaseTime,
      updatedAt: _kBaseTime,
    ),
    GtdInboxItem(
      id: 'inbox-2',
      userId: 'user-artificial-1',
      content: 'Validar documento artificial de checklist',
      createdAt: _kBaseTime.add(const Duration(minutes: 5)),
      updatedAt: _kBaseTime.add(const Duration(minutes: 5)),
    ),
  ];

  static List<GtdProject> _defaultProjects() => [
    GtdProject(
      id: 'proj-long-1',
      userId: 'user-artificial-1',
      name:
          'Projeto Artificial de Modernização Integrada de Subestações e Operações Regionais 2026',
      createdAt: _kBaseTime,
      updatedAt: _kBaseTime,
    ),
  ];

  static List<GtdContext> _defaultContexts() => [
    GtdContext(
      id: 'ctx-long-1',
      userId: 'user-artificial-1',
      name: '@Escritório Central — Estação de Trabalho Operacional Principal',
      createdAt: _kBaseTime,
      updatedAt: _kBaseTime,
    ),
  ];

  static List<Usuario> _defaultUsuarios() => [
    Usuario(
      id: 'user-delegate-1',
      email: 'responsavel.artificial@exemplo.invalid',
      nome: 'Coordenação Artificial de Operações Integradas',
      ativo: true,
    ),
  ];
}

class _FakeGtdInboxUseCase implements GtdInboxUseCase {
  _FakeGtdInboxUseCase(this._store);

  final _FakeGtdStore _store;

  @override
  Future<List<GtdInboxItem>> getInboxItems({
    bool unprocessedOnly = false,
  }) async {
    if (!unprocessedOnly) {
      return List<GtdInboxItem>.from(_store.inboxItems);
    }
    return _store.inboxItems.where((item) => item.processedAt == null).toList();
  }

  @override
  Future<void> markProcessed(GtdInboxItem item) async {
    final index = _store.inboxItems.indexWhere((i) => i.id == item.id);
    if (index == -1) return;
    final processedAt = _kBaseTime.add(const Duration(hours: 1));
    _store.inboxItems[index] = GtdInboxItem(
      id: item.id,
      userId: item.userId,
      content: item.content,
      processedAt: processedAt,
      createdAt: item.createdAt,
      updatedAt: processedAt,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeGtdActionsUseCase implements GtdActionsUseCase {
  _FakeGtdActionsUseCase(this._store);

  final _FakeGtdStore _store;

  @override
  Future<GtdAction> createAction({
    required String title,
    String? projectId,
    String? contextId,
    String? energy,
    String? priority,
    int? timeMin,
    DateTime? dueAt,
    String? waitingFor,
    String? notes,
    String? linkedTaskId,
    bool isRoutine = false,
    String? recurrenceRule,
    String? recurrenceWeekdays,
    DateTime? alarmAt,
    String? sourceInboxId,
    String? delegatedToUserId,
  }) async {
    final timestamp = _kBaseTime.add(
      Duration(minutes: 30 + _store.actions.length),
    );
    final action = GtdAction(
      id: _store.nextId('action'),
      userId: 'user-artificial-1',
      projectId: projectId,
      contextId: contextId,
      title: title,
      status: GtdActionStatus.next,
      energy: energy,
      priority: priority,
      timeMin: timeMin,
      dueAt: dueAt,
      waitingFor: waitingFor,
      notes: notes,
      linkedTaskId: linkedTaskId,
      isRoutine: isRoutine,
      recurrenceRule: recurrenceRule,
      recurrenceWeekdays: recurrenceWeekdays,
      alarmAt: alarmAt,
      sourceInboxId: sourceInboxId,
      delegatedToUserId: delegatedToUserId,
      createdAt: timestamp,
      updatedAt: timestamp,
    );
    _store.actions.add(action);
    return action;
  }

  @override
  Future<void> moveToWaiting(
    GtdAction action,
    String waitingFor, {
    String? delegatedToUserId,
  }) async {
    _store.waitingCalls.add((
      action: action,
      waitingFor: waitingFor,
      delegatedToUserId: delegatedToUserId,
    ));
    final index = _store.actions.indexWhere((a) => a.id == action.id);
    if (index != -1) {
      _store.actions[index] = _store.actions[index].copyWith(
        status: GtdActionStatus.waiting,
        waitingFor: waitingFor,
        delegatedToUserId: delegatedToUserId,
      );
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeGtdProjectsUseCase implements GtdProjectsUseCase {
  _FakeGtdProjectsUseCase(this._store);

  final _FakeGtdStore _store;

  @override
  Future<List<GtdContext>> getContexts() async =>
      List<GtdContext>.from(_store.contexts);

  @override
  Future<List<GtdProject>> getProjects() async =>
      List<GtdProject>.from(_store.projects);

  @override
  Future<GtdProject> createProject(String name, {String? notes}) async {
    final project = GtdProject(
      id: _store.nextId('proj'),
      userId: 'user-artificial-1',
      name: name.trim(),
      notes: notes?.trim(),
      createdAt: _kBaseTime,
      updatedAt: _kBaseTime,
    );
    _store.projects.add(project);
    return project;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeGtdReferenceUseCase implements GtdReferenceUseCase {
  _FakeGtdReferenceUseCase(this._store);

  final _FakeGtdStore _store;

  @override
  Future<GtdReferenceItem> createReference(
    String title, {
    String? content,
  }) async {
    final ref = GtdReferenceItem(
      id: _store.nextId('ref'),
      userId: 'user-artificial-1',
      title: title.trim(),
      content: content?.trim(),
      createdAt: _kBaseTime,
      updatedAt: _kBaseTime,
    );
    _store.references.add(ref);
    return ref;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeUsuarioService implements UsuarioService {
  _FakeUsuarioService(this._store);

  final _FakeGtdStore _store;

  @override
  Future<List<Usuario>> listarUsuarios({bool? apenasAtivos}) async {
    if (apenasAtivos == true) {
      return _store.usuarios.where((u) => u.ativo).toList();
    }
    return List<Usuario>.from(_store.usuarios);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Stub artificial da aba Agora com a mesma estrutura estrutural (cabeçalho fixo
/// de busca + filtros acima de `Expanded(ListView.separated)` e ordenação por
/// `dueAt ASC NULLS LAST, createdAt ASC`), sem tocar em `GtdAgoraTab`.
class _ArtificialAgoraMirrorTab extends StatelessWidget {
  const _ArtificialAgoraMirrorTab({required this.store});

  final _FakeGtdStore store;

  @override
  Widget build(BuildContext context) {
    final items = store.sortedNextActions();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const TextField(
                decoration: InputDecoration(
                  hintText: 'Buscar ações',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: const [
                  FilterChip(
                    label: Text('Contexto'),
                    selected: false,
                    onSelected: null,
                  ),
                  FilterChip(
                    label: Text('Energia'),
                    selected: false,
                    onSelected: null,
                  ),
                  FilterChip(
                    label: Text('Prioridade'),
                    selected: false,
                    onSelected: null,
                  ),
                  FilterChip(
                    label: Text('Com data'),
                    selected: false,
                    onSelected: null,
                  ),
                  FilterChip(
                    label: Text('Sem data'),
                    selected: false,
                    onSelected: null,
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            key: const ValueKey('fake_agora_list'),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final action = items[index];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(action.title),
                      const SizedBox(height: 56),
                      const Text('Ação artificial em Agora'),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

Finder _findButtonByLabel(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
);

Finder _findDropdownByLabel(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byType(DropdownButtonFormField<String?>),
);

List<FlutterErrorDetails> _captureFlutterErrors(WidgetTester tester) {
  final errors = <FlutterErrorDetails>[];
  final previousOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    errors.add(details);
    previousOnError?.call(details);
  };
  addTearDown(() {
    FlutterError.onError = previousOnError;
  });
  return errors;
}

Future<void> _pumpProcessTab(
  WidgetTester tester, {
  required _FakeGtdStore store,
  required ThemeData theme,
  required Size size,
  required double textScale,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: GtdProcessTab(
          inboxUseCase: _FakeGtdInboxUseCase(store),
          actionsUseCase: _FakeGtdActionsUseCase(store),
          projectsUseCase: _FakeGtdProjectsUseCase(store),
          referenceUseCase: _FakeGtdReferenceUseCase(store),
          usuarioService: _FakeUsuarioService(store),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _expectControlWithinViewport(
  WidgetTester tester,
  Finder finder, {
  required double viewportWidth,
  required String reason,
}) async {
  expect(finder, findsOneWidget, reason: reason);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  final rect = tester.getRect(finder);
  expect(rect.width, greaterThan(0), reason: reason);
  expect(rect.height, greaterThanOrEqualTo(32), reason: reason);
  expect(rect.left, greaterThanOrEqualTo(-0.01), reason: reason);
  expect(rect.right, lessThanOrEqualTo(viewportWidth + 0.01), reason: reason);
}

void main() {
  group('GtdProcessTab — Tema Claro responsivo sem overflow nem corte', () {
    for (final viewport in _kClaroViewports) {
      testWidgets(
        'mantém linhas e grupos de controles clicáveis sem corte em ${viewport.label}',
        (tester) async {
          final errors = _captureFlutterErrors(tester);
          final store = _FakeGtdStore();

          await _pumpProcessTab(
            tester,
            store: store,
            theme: TaskFlowTheme.light(),
            size: viewport.size,
            textScale: viewport.textScale,
          );

          expect(
            find.byKey(const ValueKey('gtd_process_claro_decision_group')),
            findsOneWidget,
          );
          await _expectControlWithinViewport(
            tester,
            _findButtonByLabel('Sim'),
            viewportWidth: viewport.size.width,
            reason: 'Botão Sim em ${viewport.label}',
          );
          await _expectControlWithinViewport(
            tester,
            _findButtonByLabel('Não'),
            viewportWidth: viewport.size.width,
            reason: 'Botão Não em ${viewport.label}',
          );
          expect(errors, isEmpty);

          await tester.tap(_findButtonByLabel('Sim'));
          await tester.pumpAndSettle();
          expect(errors, isEmpty);

          final projectDropdown = _findDropdownByLabel('Projeto');
          final createProjectButton = _findButtonByLabel('Criar');
          await _expectControlWithinViewport(
            tester,
            projectDropdown,
            viewportWidth: viewport.size.width,
            reason: 'Dropdown Projeto em ${viewport.label}',
          );
          await _expectControlWithinViewport(
            tester,
            createProjectButton,
            viewportWidth: viewport.size.width,
            reason: 'Botão Criar projeto em ${viewport.label}',
          );

          final projectRect = tester.getRect(projectDropdown);
          final createRect = tester.getRect(createProjectButton);
          if (viewport.size.width < 420) {
            expect(
              createRect.top,
              greaterThanOrEqualTo(projectRect.bottom - 0.01),
              reason:
                  'Em ${viewport.label}, Criar deve empilhar abaixo de Projeto',
            );
          } else {
            expect(
              createRect.left,
              greaterThanOrEqualTo(projectRect.right - 0.01),
              reason:
                  'Em ${viewport.label}, Criar deve permanecer ao lado de Projeto',
            );
          }

          await _expectControlWithinViewport(
            tester,
            _findDropdownByLabel('Contexto'),
            viewportWidth: viewport.size.width,
            reason: 'Dropdown Contexto em ${viewport.label}',
          );
          await _expectControlWithinViewport(
            tester,
            _findDropdownByLabel('Energia'),
            viewportWidth: viewport.size.width,
            reason: 'Dropdown Energia em ${viewport.label}',
          );
          await _expectControlWithinViewport(
            tester,
            _findDropdownByLabel('Prioridade'),
            viewportWidth: viewport.size.width,
            reason: 'Dropdown Prioridade em ${viewport.label}',
          );
          await _expectControlWithinViewport(
            tester,
            _findDropdownByLabel('Delegar para usuário (opcional)'),
            viewportWidth: viewport.size.width,
            reason: 'Dropdown Delegar em ${viewport.label}',
          );

          final routineTile = find.widgetWithText(
            CheckboxListTile,
            'Tarefa de rotina (recorrente)',
          );
          await _expectControlWithinViewport(
            tester,
            routineTile,
            viewportWidth: viewport.size.width,
            reason: 'Checkbox rotina em ${viewport.label}',
          );
          await tester.tap(routineTile);
          await tester.pumpAndSettle();

          await _expectControlWithinViewport(
            tester,
            _findDropdownByLabel('Repetir'),
            viewportWidth: viewport.size.width,
            reason: 'Dropdown Repetir em ${viewport.label}',
          );

          await _expectControlWithinViewport(
            tester,
            _findButtonByLabel('Definir alarme'),
            viewportWidth: viewport.size.width,
            reason: 'Botão Definir alarme em ${viewport.label}',
          );
          await _expectControlWithinViewport(
            tester,
            _findButtonByLabel('Colocar no calendário'),
            viewportWidth: viewport.size.width,
            reason: 'Botão Colocar no calendário em ${viewport.label}',
          );
          await _expectControlWithinViewport(
            tester,
            _findButtonByLabel('Criar ação e processar'),
            viewportWidth: viewport.size.width,
            reason: 'Botão Criar ação e processar em ${viewport.label}',
          );

          // Verifica abertura do menu suspenso com item longo sem overflow.
          final contextDropdown = _findDropdownByLabel('Contexto');
          await tester.ensureVisible(contextDropdown);
          await tester.pumpAndSettle();
          await tester.tap(contextDropdown);
          await tester.pumpAndSettle();
          await tester.tap(find.text(store.contexts.first.name).last);
          await tester.pumpAndSettle();

          expect(errors, isEmpty);
        },
      );
    }

    testWidgets(
      'mantém chips do caminho sem ação sem corte em 320x640 @ 200%',
      (tester) async {
        final errors = _captureFlutterErrors(tester);
        final store = _FakeGtdStore();

        await _pumpProcessTab(
          tester,
          store: store,
          theme: TaskFlowTheme.light(),
          size: const Size(320, 640),
          textScale: 2.0,
        );

        await tester.ensureVisible(_findButtonByLabel('Não'));
        await tester.pumpAndSettle();
        await tester.tap(_findButtonByLabel('Não'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('gtd_process_claro_no_action_group')),
          findsOneWidget,
        );
        await _expectControlWithinViewport(
          tester,
          find.widgetWithText(ChoiceChip, 'Lixo'),
          viewportWidth: 320,
          reason: 'Chip Lixo em 320x640 @ 200%',
        );
        await _expectControlWithinViewport(
          tester,
          find.widgetWithText(ChoiceChip, 'Referência'),
          viewportWidth: 320,
          reason: 'Chip Referência em 320x640 @ 200%',
        );
        await _expectControlWithinViewport(
          tester,
          find.widgetWithText(ChoiceChip, 'Algum dia / Talvez'),
          viewportWidth: 320,
          reason: 'Chip Algum dia / Talvez em 320x640 @ 200%',
        );
        expect(errors, isEmpty);
      },
    );
  });

  group('GtdProcessTab — Fluxos funcionais e semântica preexistente', () {
    testWidgets(
      'cria ação, conclui item do Inbox e avança para o próximo em 320x640 @ 200%',
      (tester) async {
        final errors = _captureFlutterErrors(tester);
        final store = _FakeGtdStore();

        await _pumpProcessTab(
          tester,
          store: store,
          theme: TaskFlowTheme.light(),
          size: const Size(320, 640),
          textScale: 2.0,
        );

        await tester.tap(_findButtonByLabel('Sim'));
        await tester.pumpAndSettle();

        // Sem título: deve avisar e não criar ação nem concluir Inbox.
        final submitButton = _findButtonByLabel('Criar ação e processar');
        await tester.ensureVisible(submitButton);
        await tester.pumpAndSettle();
        await tester.tap(submitButton);
        await tester.pumpAndSettle();

        expect(find.text('Informe a próxima ação.'), findsOneWidget);
        expect(store.actions, isEmpty);
        expect(store.inboxItems.first.processedAt, isNull);

        // Preenche ação válida e submete.
        final actionField = find.widgetWithText(TextField, 'Próxima ação');
        await tester.ensureVisible(actionField);
        await tester.pumpAndSettle();
        await tester.enterText(
          actionField,
          'Executar chamada artificial de alinhamento',
        );

        final timeField = find.widgetWithText(TextField, 'Tempo (min)');
        await tester.ensureVisible(timeField);
        await tester.pumpAndSettle();
        await tester.enterText(timeField, '20');

        await tester.ensureVisible(submitButton);
        await tester.pumpAndSettle();
        await tester.tap(submitButton);
        await tester.pumpAndSettle();

        expect(store.actions, hasLength(1));
        expect(
          store.actions.first.title,
          'Executar chamada artificial de alinhamento',
        );
        expect(store.actions.first.status, GtdActionStatus.next);
        expect(store.actions.first.timeMin, 20);
        expect(store.actions.first.sourceInboxId, 'inbox-1');
        expect(store.waitingCalls, isEmpty);
        expect(store.inboxItems.first.processedAt, isNotNull);
        expect(
          find.text('Validar documento artificial de checklist'),
          findsOneWidget,
        );
        expect(errors, isEmpty);
      },
    );

    testWidgets(
      'preserva delegação/aguardando ao criar ação com campo Aguardando preenchido',
      (tester) async {
        final errors = _captureFlutterErrors(tester);
        final store = _FakeGtdStore(
          inboxItems: [_FakeGtdStore._defaultInboxItems().first],
        );

        await _pumpProcessTab(
          tester,
          store: store,
          theme: TaskFlowTheme.light(),
          size: const Size(390, 844),
          textScale: 1.6,
        );

        await tester.tap(_findButtonByLabel('Sim'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextField, 'Próxima ação'),
          'Acompanhar retorno artificial',
        );
        final waitingField = find.widgetWithText(
          TextField,
          'Aguardando (opcional)',
        );
        await tester.ensureVisible(waitingField);
        await tester.pumpAndSettle();
        await tester.enterText(waitingField, 'Confirmação do fornecedor');

        final submitButton = _findButtonByLabel('Criar ação e processar');
        await tester.ensureVisible(submitButton);
        await tester.pumpAndSettle();
        await tester.tap(submitButton);
        await tester.pumpAndSettle();

        expect(store.actions, hasLength(1));
        expect(store.waitingCalls, hasLength(1));
        expect(store.actions.first.status, GtdActionStatus.waiting);
        expect(store.actions.first.waitingFor, 'Confirmação do fornecedor');
        expect(store.inboxItems.first.processedAt, isNotNull);
        expect(find.text('Inbox zerado'), findsOneWidget);
        expect(errors, isEmpty);
      },
    );

    testWidgets(
      'preserva semântica preexistente de Lixo, Referência e Algum dia / Talvez',
      (tester) async {
        final errors = _captureFlutterErrors(tester);
        final store = _FakeGtdStore(
          inboxItems: [
            GtdInboxItem(
              id: 'inbox-trash',
              userId: 'user-artificial-1',
              content: 'Item descartável artificial',
              createdAt: _kBaseTime,
              updatedAt: _kBaseTime,
            ),
            GtdInboxItem(
              id: 'inbox-ref',
              userId: 'user-artificial-1',
              content: 'Manual artificial de referência',
              createdAt: _kBaseTime.add(const Duration(minutes: 1)),
              updatedAt: _kBaseTime.add(const Duration(minutes: 1)),
            ),
            GtdInboxItem(
              id: 'inbox-someday',
              userId: 'user-artificial-1',
              content: 'Ideia artificial para algum dia',
              createdAt: _kBaseTime.add(const Duration(minutes: 2)),
              updatedAt: _kBaseTime.add(const Duration(minutes: 2)),
            ),
          ],
        );

        await _pumpProcessTab(
          tester,
          store: store,
          theme: TaskFlowTheme.light(),
          size: const Size(390, 844),
          textScale: 1.6,
        );

        // 1) Lixo: apenas conclui Inbox, sem criar referência nem ação.
        await tester.tap(_findButtonByLabel('Não'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ChoiceChip, 'Lixo'));
        await tester.pumpAndSettle();

        expect(store.inboxItems[0].processedAt, isNotNull);
        expect(store.references, isEmpty);
        expect(store.actions, isEmpty);

        // 2) Referência: cria referência e conclui Inbox.
        await tester.tap(_findButtonByLabel('Não'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ChoiceChip, 'Referência'));
        await tester.pumpAndSettle();

        expect(store.inboxItems[1].processedAt, isNotNull);
        expect(store.references, hasLength(1));
        expect(store.references.first.title, 'Manual artificial de referência');
        expect(store.actions, isEmpty);

        // 3) Algum dia / Talvez: preserva semântica preexistente (createReference + markProcessed).
        await tester.tap(_findButtonByLabel('Não'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ChoiceChip, 'Algum dia / Talvez'));
        await tester.pumpAndSettle();

        expect(store.inboxItems[2].processedAt, isNotNull);
        expect(store.references, hasLength(2));
        expect(store.references.last.title, 'Ideia artificial para algum dia');
        expect(store.actions, isEmpty);
        expect(find.text('Inbox zerado'), findsOneWidget);
        expect(errors, isEmpty);
      },
    );

    testWidgets(
      'cria projeto via botão Criar sem overflow em 320x640 @ 200%',
      (tester) async {
        final errors = _captureFlutterErrors(tester);
        final store = _FakeGtdStore();

        await _pumpProcessTab(
          tester,
          store: store,
          theme: TaskFlowTheme.light(),
          size: const Size(320, 640),
          textScale: 2.0,
        );

        await tester.tap(_findButtonByLabel('Sim'));
        await tester.pumpAndSettle();

        final createBtn = _findButtonByLabel('Criar');
        await tester.ensureVisible(createBtn);
        await tester.pumpAndSettle();
        await tester.tap(createBtn);
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextField, 'Nome do projeto'),
          'Projeto Artificial Novo',
        );
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Criar'),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          store.projects.any((p) => p.name == 'Projeto Artificial Novo'),
          isTrue,
        );
        expect(errors, isEmpty);
      },
    );
  });

  group('Separação entre Processar e rolagem de Agora em 390x844 @ 160%', () {
    testWidgets(
      'ação criada em Processar exige rolagem da lista de Agora (causa de scroll, não layout de Processar)',
      (tester) async {
        final errors = _captureFlutterErrors(tester);
        const size = Size(390, 844);
        const newActionTitle = 'Nova ação artificial recém-criada';

        final preExistingActions = List.generate(
          8,
          (i) => GtdAction(
            id: 'pre-$i',
            userId: 'user-artificial-1',
            title: 'Ação anterior artificial #${i + 1}',
            status: GtdActionStatus.next,
            dueAt: _kBaseTime.add(Duration(hours: i + 1)),
            createdAt: _kBaseTime.add(Duration(minutes: i)),
            updatedAt: _kBaseTime.add(Duration(minutes: i)),
          ),
        );
        final store = _FakeGtdStore(
          inboxItems: [_FakeGtdStore._defaultInboxItems().first],
          actions: preExistingActions,
        );

        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: TaskFlowTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.6)),
              child: child!,
            ),
            home: GtdHomePage(
              canAccessOverride: true,
              currentUserIdOverride: 'user-artificial-1',
              initializeSyncOverride: (_) async {},
              tabBuildersOverride: (_) => [
                const SizedBox.shrink(),
                const SizedBox.shrink(),
                GtdProcessTab(
                  inboxUseCase: _FakeGtdInboxUseCase(store),
                  actionsUseCase: _FakeGtdActionsUseCase(store),
                  projectsUseCase: _FakeGtdProjectsUseCase(store),
                  referenceUseCase: _FakeGtdReferenceUseCase(store),
                  usuarioService: _FakeUsuarioService(store),
                ),
                _ArtificialAgoraMirrorTab(store: store),
                const SizedBox.shrink(),
                const SizedBox.shrink(),
                const SizedBox.shrink(),
                const SizedBox.shrink(),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Abre aba Processar (índice 2) e cria nova ação sem data.
        final processTab = find.byKey(
          const ValueKey('gtd_home_claro_tab_content_2'),
        );
        await tester.ensureVisible(processTab);
        await tester.pumpAndSettle();
        await tester.tap(processTab);
        await tester.pumpAndSettle();

        await tester.tap(_findButtonByLabel('Sim'));
        await tester.pumpAndSettle();

        final actionField = find.widgetWithText(TextField, 'Próxima ação');
        await tester.ensureVisible(actionField);
        await tester.pumpAndSettle();
        await tester.enterText(actionField, newActionTitle);

        final submitButton = _findButtonByLabel('Criar ação e processar');
        await tester.ensureVisible(submitButton);
        await tester.pumpAndSettle();
        await tester.tap(submitButton);
        await tester.pumpAndSettle();

        // Processar criou a ação e concluiu o Inbox corretamente, sem erros de layout.
        expect(store.inboxItems.first.processedAt, isNotNull);
        expect(store.actions.any((a) => a.title == newActionTitle), isTrue);
        expect(errors, isEmpty);

        // Abre aba Agora (índice 3): como a lista ordena por `due_at ASC NULLS LAST,
        // created_at ASC` abaixo de busca + filtros fixos, a nova ação começa fora do alcance.
        final agoraTab = find.byKey(
          const ValueKey('gtd_home_claro_tab_content_3'),
        );
        await tester.ensureVisible(agoraTab);
        await tester.pumpAndSettle();
        await tester.tap(agoraTab);
        await tester.pumpAndSettle();

        expect(find.text(newActionTitle), findsNothing);

        // Ao rolar o ListView de Agora, a nova ação entra no alcance normalmente.
        await tester.scrollUntilVisible(
          find.text(newActionTitle),
          160,
          maxScrolls: 30,
          scrollable: find.descendant(
            of: find.byKey(const ValueKey('fake_agora_list')),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(newActionTitle), findsOneWidget);
        expect(errors, isEmpty);
      },
    );
  });

  group('GtdProcessTab — Preservação dos temas Escuro e AXIA', () {
    testWidgets('identifica exclusivamente o tema Claro', (tester) async {
      Future<bool> checkTheme(ThemeData theme) async {
        late bool detected;
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Builder(
              builder: (context) {
                detected = isClaroGtdProcessTheme(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        return detected;
      }

      expect(await checkTheme(TaskFlowTheme.light()), isTrue);
      expect(await checkTheme(TaskFlowTheme.dark()), isFalse);
      expect(await checkTheme(TaskFlowTheme.axia()), isFalse);
    });

    for (final entry in <String, ThemeData>{
      'Escuro': TaskFlowTheme.dark(),
      'AXIA': TaskFlowTheme.axia(),
    }.entries) {
      testWidgets(
        'mantém árvore legada intacta no tema ${entry.key}',
        (tester) async {
          final store = _FakeGtdStore(
            projects: [
              GtdProject(
                id: 'proj-short',
                userId: 'user-artificial-1',
                name: 'Projeto curto',
                createdAt: _kBaseTime,
                updatedAt: _kBaseTime,
              ),
            ],
            contexts: [
              GtdContext(
                id: 'ctx-short',
                userId: 'user-artificial-1',
                name: '@Escritório',
                createdAt: _kBaseTime,
                updatedAt: _kBaseTime,
              ),
            ],
            usuarios: [
              Usuario(
                id: 'u-1',
                email: 'u@exemplo.invalid',
                nome: 'Usuário',
                ativo: true,
              ),
            ],
          );

          await _pumpProcessTab(
            tester,
            store: store,
            theme: entry.value,
            size: const Size(1440, 900),
            textScale: 1.0,
          );

          expect(
            find.byKey(const ValueKey('gtd_process_claro_decision_group')),
            findsNothing,
          );

          await tester.tap(find.text('Sim'));
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('gtd_process_claro_project_group')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('gtd_process_claro_alarm_row')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('gtd_process_claro_due_row')),
            findsNothing,
          );
        },
      );
    }
  });
}
