import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/modules/gtd/data/models/gtd_models.dart';
import 'package:task2026/modules/gtd/domain/usecases/gtd_inbox_usecase.dart';
import 'package:task2026/modules/gtd/presentation/screens/gtd_home_page.dart';
import 'package:task2026/modules/gtd/presentation/tabs/gtd_capture_tab.dart';
import 'package:task2026/modules/gtd/presentation/widgets/gtd_card.dart';
import 'package:task2026/modules/gtd/presentation/widgets/gtd_empty_state.dart';

class _FakeGtdInboxUseCase implements GtdInboxUseCase {
  _FakeGtdInboxUseCase({List<GtdInboxItem>? initialItems})
    : _items = List<GtdInboxItem>.from(initialItems ?? const []);

  final List<GtdInboxItem> _items;
  int _sequence = 0;

  List<GtdInboxItem> get currentItems => List.unmodifiable(_items);

  @override
  bool get canAccess => true;

  @override
  Future<List<GtdInboxItem>> getInboxItems({
    bool unprocessedOnly = false,
  }) async {
    if (!unprocessedOnly) {
      return List<GtdInboxItem>.from(_items);
    }
    return _items.where((item) => item.processedAt == null).toList();
  }

  @override
  Future<GtdInboxItem?> getInboxItem(String id) async {
    for (final item in _items) {
      if (item.id == id) return item;
    }
    return null;
  }

  @override
  Future<GtdInboxItem> capture(String content) async {
    final now = DateTime.utc(2026, 12, 13, 9, _sequence);
    final item = GtdInboxItem(
      id: 'inbox-${++_sequence}',
      userId: 'user-fake-1',
      content: content.trim(),
      processedAt: null,
      createdAt: now,
      updatedAt: now,
    );
    _items.insert(0, item);
    return item;
  }

  @override
  Future<void> updateItem(GtdInboxItem item, String newContent) async {
    final index = _items.indexWhere((existing) => existing.id == item.id);
    if (index == -1) return;
    _items[index] = GtdInboxItem(
      id: item.id,
      userId: item.userId,
      content: newContent.trim(),
      processedAt: item.processedAt,
      createdAt: item.createdAt,
      updatedAt: DateTime.utc(2026, 12, 13, 10, 0),
    );
  }

  @override
  Future<void> deleteItem(GtdInboxItem item) async {
    _items.removeWhere((existing) => existing.id == item.id);
  }

  @override
  Future<void> markProcessed(GtdInboxItem item) async {
    final index = _items.indexWhere((existing) => existing.id == item.id);
    if (index == -1) return;
    _items[index] = GtdInboxItem(
      id: item.id,
      userId: item.userId,
      content: item.content,
      processedAt: DateTime.utc(2026, 12, 13, 10, 30),
      createdAt: item.createdAt,
      updatedAt: DateTime.utc(2026, 12, 13, 10, 30),
    );
  }
}

/// Espelha a estrutura de filtro e estado vazio da aba Agora usando somente dados artificiais.
class _FakeAgoraFilterTab extends StatefulWidget {
  const _FakeAgoraFilterTab({
    required this.actions,
    this.initialSearch = '',
    this.initialWithDueOnly = false,
  });

  final List<GtdAction> actions;
  final String initialSearch;
  final bool initialWithDueOnly;

  @override
  State<_FakeAgoraFilterTab> createState() => _FakeAgoraFilterTabState();
}

class _FakeAgoraFilterTabState extends State<_FakeAgoraFilterTab> {
  late final TextEditingController _searchController;
  late String _search;
  late bool _filterWithDue;
  bool _filterWithoutDue = false;

  @override
  void initState() {
    super.initState();
    _search = widget.initialSearch;
    _filterWithDue = widget.initialWithDueOnly;
    _searchController = TextEditingController(text: _search);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<GtdAction> get _filteredActions {
    final query = _search.trim().toLowerCase();
    return widget.actions.where((action) {
      if (_filterWithDue && action.dueAt == null) return false;
      if (_filterWithoutDue && action.dueAt != null) return false;
      if (query.isNotEmpty && !action.title.toLowerCase().contains(query)) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredActions;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const ValueKey('fake_agora_search'),
                controller: _searchController,
                decoration: const InputDecoration(
                  hintText: 'Buscar ações',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
                onChanged: (value) => setState(() => _search = value),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilterChip(
                    label: const Text('Contexto'),
                    selected: false,
                    onSelected: (_) {},
                  ),
                  FilterChip(
                    label: const Text('Energia'),
                    selected: false,
                    onSelected: (_) {},
                  ),
                  FilterChip(
                    label: const Text('Prioridade'),
                    selected: false,
                    onSelected: (_) {},
                  ),
                  FilterChip(
                    label: const Text('Com data'),
                    selected: _filterWithDue,
                    onSelected: (selected) {
                      setState(() {
                        _filterWithDue = selected;
                        if (selected) _filterWithoutDue = false;
                      });
                    },
                  ),
                  FilterChip(
                    label: const Text('Sem data'),
                    selected: _filterWithoutDue,
                    onSelected: (selected) {
                      setState(() {
                        _filterWithoutDue = selected;
                        if (selected) _filterWithDue = false;
                      });
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? const GtdEmptyState(
                  icon: Icons.play_circle_outline,
                  title: 'Nenhuma próxima ação',
                  subtitle: 'Processe o inbox ou adicione ações em Projetos.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: items.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    return GtdCard(
                      padding: const EdgeInsets.all(12),
                      child: Text(items[index].title),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _ClaroViewportSpec {
  const _ClaroViewportSpec({
    required this.label,
    required this.size,
    required this.textScale,
  });

  final String label;
  final Size size;
  final double textScale;
}

const List<_ClaroViewportSpec> _claroViewports = [
  _ClaroViewportSpec(label: '320x640 / 200%', size: Size(320, 640), textScale: 2.0),
  _ClaroViewportSpec(label: '390x844 / 160%', size: Size(390, 844), textScale: 1.6),
  _ClaroViewportSpec(label: '768x900 / 160%', size: Size(768, 900), textScale: 1.6),
  _ClaroViewportSpec(label: '1440x900 / 100%', size: Size(1440, 900), textScale: 1.0),
];

List<GtdAction> _artificialAgoraActions() {
  final now = DateTime.utc(2026, 12, 13, 8, 0);
  return [
    GtdAction(
      id: 'action-1',
      userId: 'user-fake-1',
      title: 'Conferir checklist operacional',
      status: GtdActionStatus.next,
      createdAt: now,
      updatedAt: now,
    ),
  ];
}

Future<void> _pumpGtdHomeHarness(
  WidgetTester tester, {
  required Size size,
  required double textScale,
  required ThemeData theme,
  required _FakeGtdInboxUseCase inboxUseCase,
  double keyboardHeight = 0,
  List<GtdAction> agoraActions = const [],
  String initialAgoraSearch = '',
  bool initialAgoraWithDueOnly = false,
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);

  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: TextScaler.linear(textScale),
            viewInsets: EdgeInsets.only(bottom: keyboardHeight),
          ),
          child: child!,
        );
      },
      home: GtdHomePage(
        canAccessOverride: true,
        currentUserIdOverride: 'user-fake-1',
        initializeSyncOverride: (_) async {},
        tabBuildersOverride: (controller) => [
          const Center(child: Text('Painel artificial')),
          GtdCaptureTab(
            tabController: controller,
            inboxUseCase: inboxUseCase,
            currentUserIdOverride: 'user-fake-1',
          ),
          const Center(child: Text('Processar artificial')),
          _FakeAgoraFilterTab(
            actions: agoraActions,
            initialSearch: initialAgoraSearch,
            initialWithDueOnly: initialAgoraWithDueOnly,
          ),
          const Center(child: Text('Algum dia artificial')),
          const Center(child: Text('Em andamento artificial')),
          const Center(child: Text('Projetos artificial')),
          const Center(child: Text('Revisão artificial')),
        ],
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _selectClaroTab(WidgetTester tester, int tabIndex) async {
  final tabFinder = find.byKey(ValueKey('gtd_home_claro_tab_content_$tabIndex'));
  await tester.ensureVisible(tabFinder);
  await tester.pumpAndSettle();
  await tester.tap(tabFinder);
  await tester.pumpAndSettle();
}

void main() {
  group('GTD Capturar e Estado Vazio — Tema Claro', () {
    testWidgets(
      '320x640 / 200% com teclado de 260 px: sem overflow, Salvar alcançável, salva texto e abre item na caixa de entrada',
      (tester) async {
        final fakeInbox = _FakeGtdInboxUseCase();

        await _pumpGtdHomeHarness(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          keyboardHeight: 260.0,
          theme: TaskFlowTheme.light(),
          inboxUseCase: fakeInbox,
        );

        await _selectClaroTab(tester, 1);
        expect(tester.takeException(), isNull);

        const visibleBottomAboveKeyboard = 640.0 - 260.0;
        final inputFinder = find.byKey(const ValueKey('gtd_capture_claro_input'));
        final saveFinder = find.byKey(
          const ValueKey('gtd_capture_claro_save_button'),
        );

        expect(inputFinder, findsOneWidget);
        expect(saveFinder, findsOneWidget);

        final initialInputRect = tester.getRect(inputFinder);
        final initialSaveRect = tester.getRect(saveFinder);
        expect(initialInputRect.top, greaterThanOrEqualTo(0));
        expect(initialInputRect.bottom, lessThanOrEqualTo(visibleBottomAboveKeyboard));
        expect(initialSaveRect.top, greaterThanOrEqualTo(0));
        expect(initialSaveRect.bottom, lessThanOrEqualTo(visibleBottomAboveKeyboard));

        const capturedText = 'Revisar pauta semanal';
        await tester.enterText(inputFinder, capturedText);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final saveRectWithText = tester.getRect(saveFinder);
        expect(saveRectWithText.top, greaterThanOrEqualTo(0));
        expect(
          saveRectWithText.bottom,
          lessThanOrEqualTo(visibleBottomAboveKeyboard),
        );

        await tester.tap(saveFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(fakeInbox.currentItems.length, 1);
        expect(fakeInbox.currentItems.first.content, capturedText);
        expect(find.text('Salvo na caixa de entrada.'), findsOneWidget);

        ScaffoldMessenger.of(
          tester.element(find.byType(GtdCaptureTab)),
        ).hideCurrentSnackBar();
        await tester.pumpAndSettle();

        final itemFinder = find.byKey(
          const ValueKey('gtd_capture_claro_item_inbox-1'),
        );
        final scrollableFinder = find
            .descendant(
              of: find.byKey(const ValueKey('gtd_capture_claro_scroll')),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          itemFinder,
          120,
          scrollable: scrollableFinder,
        );
        await tester.ensureVisible(itemFinder);
        await tester.pumpAndSettle();

        expect(find.text(capturedText), findsOneWidget);

        await tester.tap(itemFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(find.text('Editar captura'), findsOneWidget);
        expect(find.widgetWithText(TextField, capturedText), findsOneWidget);

        final cancelFinder = find.text('Cancelar');
        await tester.ensureVisible(cancelFinder);
        await tester.pumpAndSettle();
        await tester.tap(cancelFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Agora a 320x640 / 200% no Claro: preserva filtro sem resultados e estado vazio sem overflow',
      (tester) async {
        final fakeInbox = _FakeGtdInboxUseCase();

        await _pumpGtdHomeHarness(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          theme: TaskFlowTheme.light(),
          inboxUseCase: fakeInbox,
          agoraActions: _artificialAgoraActions(),
        );

        await _selectClaroTab(tester, 3);
        expect(tester.takeException(), isNull);
        expect(find.text('Conferir checklist operacional'), findsOneWidget);

        final searchFinder = find.byKey(const ValueKey('fake_agora_search'));
        await tester.enterText(searchFinder, 'sem-resultado');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(
          find.widgetWithText(TextField, 'sem-resultado'),
          findsOneWidget,
        );
        expect(find.text('Nenhuma próxima ação'), findsOneWidget);
        expect(
          find.text('Processe o inbox ou adicione ações em Projetos.'),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('gtd_empty_state_claro_scroll')),
          findsOneWidget,
        );

        final emptySubtitleFinder = find.text(
          'Processe o inbox ou adicione ações em Projetos.',
        );
        await tester.ensureVisible(emptySubtitleFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    for (final viewport in _claroViewports) {
      testWidgets(
        'Claro em ${viewport.label}: Capturar e Agora sem overflow, escala preservada e tokens TFDS',
        (tester) async {
          final fakeInbox = _FakeGtdInboxUseCase();

          await _pumpGtdHomeHarness(
            tester,
            size: viewport.size,
            textScale: viewport.textScale,
            theme: TaskFlowTheme.light(),
            inboxUseCase: fakeInbox,
            agoraActions: _artificialAgoraActions(),
            initialAgoraSearch: 'inexistente',
          );

          await _selectClaroTab(tester, 1);
          expect(tester.takeException(), isNull);

          final captureContext = tester.element(find.byType(GtdCaptureTab));
          expect(
            MediaQuery.textScalerOf(captureContext).scale(1.0),
            closeTo(viewport.textScale, 0.001),
          );

          final colors = TFSemanticColors.light();
          final typography = TFTypography.regular();

          final surfaceBox = tester.widget<ColoredBox>(
            find.byKey(const ValueKey('gtd_capture_claro_surface')),
          );
          expect(surfaceBox.color, colors.background);

          final saveButton = tester.widget<FilledButton>(
            find.byKey(const ValueKey('gtd_capture_claro_save_button')),
          );
          expect(
            saveButton.style?.backgroundColor?.resolve(const <WidgetState>{}),
            colors.primary,
          );

          final enterHint = tester.widget<Text>(find.text('Enter para salvar'));
          expect(enterHint.style?.color, colors.textSecondary);
          expect(enterHint.style?.fontSize, typography.bodySmall.fontSize);

          if (viewport.size.width >= 1440) {
            final cardRect = tester.getRect(
              find.byKey(const ValueKey('gtd_capture_claro_card')),
            );
            expect(cardRect.width, lessThanOrEqualTo(880.0));
            expect(cardRect.width, greaterThanOrEqualTo(700.0));
            expect(
              (cardRect.left - (viewport.size.width - cardRect.right)).abs(),
              lessThanOrEqualTo(1.0),
            );
          }

          await _selectClaroTab(tester, 3);
          expect(tester.takeException(), isNull);

          final emptyTitle = tester.widget<Text>(
            find.text('Nenhuma próxima ação'),
          );
          expect(emptyTitle.style?.color, colors.textPrimary);
          expect(emptyTitle.style?.fontSize, typography.sectionTitle.fontSize);

          final emptySubtitle = tester.widget<Text>(
            find.text('Processe o inbox ou adicione ações em Projetos.'),
          );
          expect(emptySubtitle.style?.color, colors.textSecondary);
          expect(emptySubtitle.style?.fontSize, typography.bodyMedium.fontSize);
        },
      );
    }

    testWidgets(
      'Preserva busca em Capturar e edição de item pelo menu no Claro',
      (tester) async {
        final now = DateTime.utc(2026, 12, 13, 8, 30);
        final fakeInbox = _FakeGtdInboxUseCase(
          initialItems: [
            GtdInboxItem(
              id: 'inbox-seed-1',
              userId: 'user-fake-1',
              content: 'Alinhar manutenção preventiva',
              createdAt: now,
              updatedAt: now,
            ),
          ],
        );

        await _pumpGtdHomeHarness(
          tester,
          size: const Size(768, 900),
          textScale: 1.6,
          theme: TaskFlowTheme.light(),
          inboxUseCase: fakeInbox,
        );

        await _selectClaroTab(tester, 1);
        expect(find.text('Alinhar manutenção preventiva'), findsOneWidget);

        await tester.enterText(
          find.byKey(const ValueKey('gtd_capture_claro_search')),
          'termo-ausente',
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Nenhum resultado'), findsOneWidget);
        expect(
          find.text('Nada encontrado para "termo-ausente".'),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const ValueKey('gtd_capture_claro_search')),
          '',
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Editar'));
        await tester.pumpAndSettle();

        expect(find.text('Editar captura'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextField, 'Alinhar manutenção preventiva'),
          'Alinhar manutenção corretiva',
        );
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Salvar'),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Alinhar manutenção corretiva'), findsOneWidget);
        expect(
          fakeInbox.currentItems.first.content,
          'Alinhar manutenção corretiva',
        );
      },
    );

    testWidgets(
      'Preserva aparência original nos temas Escuro e AXIA',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        for (final theme in [TaskFlowTheme.dark(), TaskFlowTheme.axia()]) {
          final fakeInbox = _FakeGtdInboxUseCase();
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: GtdCaptureTab(
                  inboxUseCase: fakeInbox,
                  currentUserIdOverride: 'user-fake-1',
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          expect(
            find.byKey(const ValueKey('gtd_capture_claro_surface')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('gtd_capture_claro_save_button')),
            findsNothing,
          );
          expect(find.byType(GtdCard), findsOneWidget);
          expect(
            find.byKey(const ValueKey('gtd_empty_state_claro_icon_badge')),
            findsNothing,
          );
          expect(
            tester.widget<Icon>(find.byIcon(Icons.inbox)).size,
            64.0,
          );
        }
      },
    );
  });
}
