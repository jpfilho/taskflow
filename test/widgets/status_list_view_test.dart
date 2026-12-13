import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/status.dart';
import 'package:task2026/services/status_service.dart';
import 'package:task2026/widgets/status_list_view.dart';

const String _longStatusName =
    'Aguardando Liberação Operacional Completa de Subestação 500kV';

List<Status> _buildFixtureStatusList() => [
  Status(
    id: 'st-3',
    codigo: 'CONC',
    status: 'Concluído Operacional',
    cor: '#16A34A',
  ),
  Status(
    id: 'st-1',
    codigo: 'ABER',
    status: _longStatusName,
    cor: '#2563EB',
  ),
  Status(
    id: 'st-2',
    codigo: 'ANDA',
    status: 'Em Andamento em Campo',
    cor: '#FACC15',
  ),
];

/// Serviço fake estritamente em memória para testes de widget sem Supabase real.
class _FakeStatusService implements StatusService {
  final List<Status> _items;
  final StreamController<String> _changeController =
      StreamController<String>.broadcast();

  int getAllStatusCalls = 0;
  final List<String> searchCalls = [];
  final List<Status> createdItems = [];
  final List<(String, Status)> updatedItems = [];
  final List<String> deletedIds = [];

  _FakeStatusService(List<Status> initialItems)
    : _items = List<Status>.from(initialItems);

  List<Status> _sorted(Iterable<Status> source) {
    final list = List<Status>.from(source);
    list.sort((a, b) => a.codigo.compareTo(b.codigo));
    return list;
  }

  @override
  Stream<String> get statusChangeStream => _changeController.stream;

  @override
  void notifyStatusChanged(String statusId) {
    if (!_changeController.isClosed) {
      _changeController.add(statusId);
    }
  }

  @override
  void notifyAllStatusChanged() {
    if (!_changeController.isClosed) {
      _changeController.add('all');
    }
  }

  @override
  void dispose() {
    if (!_changeController.isClosed) {
      _changeController.close();
    }
  }

  @override
  Future<List<Status>> getAllStatus() async {
    getAllStatusCalls++;
    return _sorted(_items);
  }

  @override
  Future<Status?> getStatusById(String id) async {
    for (final item in _items) {
      if (item.id == id) return item;
    }
    return null;
  }

  @override
  Future<Status?> getStatusByCodigo(String codigo) async {
    for (final item in _items) {
      if (item.codigo == codigo) return item;
    }
    return null;
  }

  @override
  Future<Status?> createStatus(Status status) async {
    final created = status.id.isEmpty
        ? status.copyWith(id: 'st-new-${_items.length + 1}')
        : status;
    createdItems.add(created);
    _items.add(created);
    return created;
  }

  @override
  Future<Status?> updateStatus(String id, Status status) async {
    final updated = status.copyWith(id: id);
    updatedItems.add((id, updated));
    final idx = _items.indexWhere((s) => s.id == id);
    if (idx >= 0) {
      _items[idx] = updated;
      return updated;
    }
    return null;
  }

  @override
  Future<bool> deleteStatus(String id) async {
    deletedIds.add(id);
    final before = _items.length;
    _items.removeWhere((s) => s.id == id);
    return _items.length < before;
  }

  @override
  Future<List<Status>> filterStatus({String? codigo, String? status}) async {
    return _sorted(
      _items.where((s) {
        if (codigo != null &&
            codigo.isNotEmpty &&
            !s.codigo.toLowerCase().contains(codigo.toLowerCase())) {
          return false;
        }
        if (status != null &&
            status.isNotEmpty &&
            !s.status.toLowerCase().contains(status.toLowerCase())) {
          return false;
        }
        return true;
      }),
    );
  }

  @override
  Future<List<Status>> searchStatus(String query) async {
    searchCalls.add(query);
    if (query.isEmpty) return getAllStatus();
    final q = query.toLowerCase();
    return _sorted(
      _items.where(
        (s) =>
            s.codigo.toLowerCase().contains(q) ||
            s.status.toLowerCase().contains(q),
      ),
    );
  }
}

/// Harness exclusivo de teste conectando [StatusListContent] ao
/// [_FakeStatusService], espelhando o ciclo de estado de [StatusListView]
/// sem injeção na tela de produção.
class _StatusListFixtureHost extends StatefulWidget {
  final _FakeStatusService service;
  final Widget Function(BuildContext context, Status? status)?
  formDialogBuilder;

  const _StatusListFixtureHost({
    super.key,
    required this.service,
    this.formDialogBuilder,
  });

  @override
  State<_StatusListFixtureHost> createState() => _StatusListFixtureHostState();
}

class _StatusListFixtureHostState extends State<_StatusListFixtureHost> {
  final TextEditingController _searchController = TextEditingController();
  List<Status> _statusList = [];
  List<Status> _filteredStatusList = [];
  bool _isLoading = true;
  bool _isTableView = false;
  StreamSubscription<String>? _statusChangeSubscription;

  @override
  void initState() {
    super.initState();
    _loadStatus();
    _searchController.addListener(_onSearchChanged);
    _statusChangeSubscription = widget.service.statusChangeStream.listen((_) {
      _loadStatus();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && TFBreakpoints.isDesktop(context)) {
        setState(() {
          _isTableView = true;
        });
      }
    });
  }

  @override
  void dispose() {
    _statusChangeSubscription?.cancel();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    setState(() {
      _isLoading = true;
    });
    final statusList = await widget.service.getAllStatus();
    if (!mounted) return;
    setState(() {
      _statusList = statusList;
      _filteredStatusList = statusList;
      _isLoading = false;
    });
  }

  void _onSearchChanged() {
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      setState(() {
        _filteredStatusList = _statusList;
      });
    } else {
      _searchStatus(query);
    }
  }

  Future<void> _searchStatus(String query) async {
    final results = await widget.service.searchStatus(query);
    if (!mounted) return;
    setState(() {
      _filteredStatusList = results;
    });
  }

  Future<void> _createStatus() async {
    if (widget.formDialogBuilder == null) return;
    final result = await showDialog<Status>(
      context: context,
      builder: (context) => widget.formDialogBuilder!(context, null),
    );
    if (result != null) {
      final created = await widget.service.createStatus(result);
      if (created != null) {
        await _loadStatus();
      }
    }
  }

  Future<void> _editStatus(Status status) async {
    if (widget.formDialogBuilder == null) return;
    final result = await showDialog<Status>(
      context: context,
      builder: (context) => widget.formDialogBuilder!(context, status),
    );
    if (result != null) {
      final updated = await widget.service.updateStatus(status.id, result);
      if (updated != null) {
        await _loadStatus();
      }
    }
  }

  Future<void> _duplicateStatus(Status status) async {
    if (widget.formDialogBuilder == null) return;
    final duplicated = status.copyWith(
      id: '',
      codigo: '${status.codigo}CP',
      status: '${status.status} (Cópia)',
    );
    final result = await showDialog<Status>(
      context: context,
      builder: (context) => widget.formDialogBuilder!(context, duplicated),
    );
    if (result != null) {
      final created = await widget.service.createStatus(result);
      if (created != null) {
        await _loadStatus();
      }
    }
  }

  Future<void> _deleteStatus(Status status) async {
    final confirm = await TFModalDialog.confirm(
      context: context,
      title: 'Confirmar Exclusão',
      message:
          'Deseja realmente excluir o status "${status.status}" (${status.codigo})?',
      confirmLabel: 'Excluir',
      cancelLabel: 'Cancelar',
      isDestructive: true,
    );
    if (confirm == true) {
      final deleted = await widget.service.deleteStatus(status.id);
      if (deleted) {
        await _loadStatus();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StatusListContent(
      hasAnyStatus: _statusList.isNotEmpty,
      filteredStatusList: _filteredStatusList,
      isLoading: _isLoading,
      isTableView: _isTableView,
      searchController: _searchController,
      onBack: () => Navigator.of(context).maybePop(),
      onCreate: _createStatus,
      onRefresh: _loadStatus,
      onToggleView: () {
        setState(() {
          _isTableView = !_isTableView;
        });
      },
      onClearSearch: () => _searchController.clear(),
      onEdit: _editStatus,
      onDuplicate: _duplicateStatus,
      onDelete: _deleteStatus,
    );
  }
}

Future<void> _pumpStatusListFixture(
  WidgetTester tester, {
  required _FakeStatusService service,
  Size viewportSize = const Size(1280, 800),
  double textScale = 1.0,
  ThemeData? theme,
  Widget Function(BuildContext context, Status? status)? formDialogBuilder,
}) async {
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(service.dispose);

  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? TaskFlowTheme.light(),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        );
      },
      home: _StatusListFixtureHost(
        key: ValueKey(service),
        service: service,
        formDialogBuilder: formDialogBuilder,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _pageVerticalScrollable() {
  return find
      .descendant(
        of: find.byType(CustomScrollView),
        matching: find.byType(Scrollable),
      )
      .first;
}

void _expectMultilineButtonLabel(
  WidgetTester tester,
  Finder buttonFinder,
  String expectedLabel,
) {
  final button = tester.widget<TFButton>(buttonFinder);
  expect(button.label, expectedLabel);
  expect(button.allowMultiline, isTrue);
  final textWidget = tester.widget<Text>(
    find.descendant(of: buttonFinder, matching: find.text(expectedLabel)),
  );
  expect(textWidget.softWrap, isTrue);
  expect(textWidget.overflow, isNull);
}

void _expectReal40x40IconButtonsInWrapSameLine(
  WidgetTester tester,
  List<Finder> actionFinders, {
  required double maxRight,
}) {
  final rects = <Rect>[];
  for (final finder in actionFinders) {
    expect(finder, findsOneWidget);
    expect(
      find.ancestor(of: finder, matching: find.byType(Wrap)),
      findsWidgets,
    );
    final size = tester.getSize(finder);
    expect(size, const Size(40.0, 40.0));
    final rect = tester.getRect(finder);
    expect(rect.right, lessThanOrEqualTo(maxRight));
    rects.add(rect);
  }
  for (int i = 0; i < rects.length - 1; i++) {
    expect((rects[i].top - rects[i + 1].top).abs(), lessThan(1.0));
    expect(rects[i].right, lessThanOrEqualTo(rects[i + 1].left));
  }
}

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final lighter = l1 > l2 ? l1 : l2;
  final darker = l1 > l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('StatusListView / StatusListContent — Contrato e Temas TFDS', () {
    test('StatusListView preserva construtor const original sem injeção', () {
      const widget = StatusListView();
      expect(widget, isA<StatefulWidget>());
    });

    testWidgets(
      'renderiza TFPageHeader, TFTextField e TFEmptyState no estado vazio inicial',
      (tester) async {
        final service = _FakeStatusService(const []);
        await _pumpStatusListFixture(tester, service: service);

        expect(tester.takeException(), isNull);
        expect(find.byType(TFPageHeader), findsOneWidget);
        expect(find.text('Cadastro de Status'), findsOneWidget);
        expect(find.text('Novo Status'), findsOneWidget);
        expect(find.text('Atualizar'), findsOneWidget);
        expect(find.byType(TFTextField), findsOneWidget);
        expect(find.byType(TFEmptyState), findsOneWidget);
        expect(find.text('Nenhum status cadastrado'), findsOneWidget);
        expect(find.text('Cadastrar Primeiro Status'), findsOneWidget);
      },
    );

    testWidgets(
      'renderiza nos 3 temas do TFDS preservando árvore anterior em Escuro e AXIA',
      (tester) async {
        for (final entry in <String, ThemeData>{
          'Claro': TaskFlowTheme.light(),
          'Escuro': TaskFlowTheme.dark(),
          'AXIA': TaskFlowTheme.axia(),
        }.entries) {
          final service = _FakeStatusService(_buildFixtureStatusList());
          await _pumpStatusListFixture(
            tester,
            service: service,
            theme: entry.value,
            viewportSize: const Size(1280, 800),
          );

          expect(tester.takeException(), isNull);
          expect(find.text('Cadastro de Status'), findsOneWidget);
          expect(find.text('Novo Status'), findsOneWidget);
          expect(find.text('Atualizar'), findsOneWidget);
          expect(find.text(_longStatusName), findsOneWidget);
          expect(find.byType(TFDataTable<Status>), findsOneWidget);

          if (entry.key != 'Claro') {
            expect(find.byType(CustomScrollView), findsNothing);
            // Em Escuro e AXIA preserva árvore anterior (isTableView || isDesktop)
            await tester.tap(find.byTooltip('Visualizar em Cards'));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(find.byType(TFDataTable<Status>), findsOneWidget);
          }
        }

        // Em mobile 100%, Escuro e AXIA preservam lista legada sem CustomScrollView
        for (final theme in [TaskFlowTheme.dark(), TaskFlowTheme.axia()]) {
          final service = _FakeStatusService([
            Status(
              id: 'st-short',
              codigo: 'ABER',
              status: 'Aberto',
              cor: '#2563EB',
            ),
          ]);
          await _pumpStatusListFixture(
            tester,
            service: service,
            theme: theme,
            viewportSize: const Size(390, 844),
            textScale: 1.0,
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(CustomScrollView), findsNothing);
          expect(
            find.byKey(const ValueKey('claro-status-card-st-short')),
            findsNothing,
          );
          expect(find.text('Aberto'), findsOneWidget);
        }
      },
    );

    testWidgets(
      'suporta digitação no campo de busca e limpeza preservando chamadas',
      (tester) async {
        final service = _FakeStatusService(_buildFixtureStatusList());
        await _pumpStatusListFixture(tester, service: service);

        await tester.enterText(find.byType(TextFormField), 'CONC');
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(service.searchCalls, contains('CONC'));
        expect(find.text('Concluído Operacional'), findsOneWidget);
        expect(find.text(_longStatusName), findsNothing);

        final clearButton = find.byTooltip('Limpar busca');
        expect(clearButton, findsOneWidget);
        await tester.tap(clearButton);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text(_longStatusName), findsOneWidget);
        expect(find.text('Concluído Operacional'), findsOneWidget);
      },
    );
  });

  group('UI-CONF-002.08L#lista-claro — Lista de Status (Tema Claro)', () {
    testWidgets(
      '320x640/200%: estado vazio sem overflow, botões sem truncamento e CTA acessível',
      (tester) async {
        final service = _FakeStatusService(const []);
        await _pumpStatusListFixture(
          tester,
          service: service,
          viewportSize: const Size(320, 640),
          textScale: 2.0,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(CustomScrollView), findsOneWidget);
        expect(find.byType(TFPageHeader), findsOneWidget);
        expect(find.text('Cadastro de Status'), findsOneWidget);

        _expectMultilineButtonLabel(
          tester,
          find.widgetWithText(TFButton, 'Novo Status'),
          'Novo Status',
        );
        _expectMultilineButtonLabel(
          tester,
          find.widgetWithText(TFButton, 'Atualizar'),
          'Atualizar',
        );

        final emptyCta = find.widgetWithText(
          TFButton,
          'Cadastrar Primeiro Status',
        );
        await tester.scrollUntilVisible(
          emptyCta,
          150,
          scrollable: _pageVerticalScrollable(),
        );
        await tester.ensureVisible(emptyCta);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Nenhum status cadastrado'), findsOneWidget);
        _expectMultilineButtonLabel(
          tester,
          emptyCta,
          'Cadastrar Primeiro Status',
        );
      },
    );

    testWidgets(
      '320x640/200%: cards com 40x40 reais no Wrap na mesma linha, busca ativa e alternância para tabela',
      (tester) async {
        final service = _FakeStatusService(_buildFixtureStatusList());
        await _pumpStatusListFixture(
          tester,
          service: service,
          viewportSize: const Size(320, 640),
          textScale: 2.0,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(CustomScrollView), findsOneWidget);
        expect(find.byType(TFDataTable<Status>), findsNothing);

        final toTableToggle = find.byTooltip('Visualizar em Tabela');
        await tester.scrollUntilVisible(
          toTableToggle,
          150,
          scrollable: _pageVerticalScrollable(),
        );
        await tester.ensureVisible(toTableToggle);
        await tester.pumpAndSettle();
        expect(tester.getSize(toTableToggle), const Size(40.0, 40.0));

        // Card 1: título longo sem compressão e 3 ações 40x40 reais no Wrap na mesma linha
        final card1 = find.byKey(const ValueKey('claro-status-card-st-1'));
        final longTitle = find.text(_longStatusName);
        await tester.scrollUntilVisible(
          longTitle,
          150,
          scrollable: _pageVerticalScrollable(),
        );
        await tester.ensureVisible(longTitle);
        await tester.pumpAndSettle();
        expect(tester.getSize(longTitle).width, greaterThanOrEqualTo(220.0));

        final editAction = find.descendant(
          of: card1,
          matching: find.byTooltip('Editar status "$_longStatusName"'),
        );
        final dupAction = find.descendant(
          of: card1,
          matching: find.byTooltip('Duplicar status "$_longStatusName"'),
        );
        final delAction = find.descendant(
          of: card1,
          matching: find.byTooltip('Excluir status "$_longStatusName"'),
        );
        await tester.scrollUntilVisible(
          editAction,
          150,
          scrollable: _pageVerticalScrollable(),
        );
        await tester.ensureVisible(editAction);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        _expectReal40x40IconButtonsInWrapSameLine(
          tester,
          [editAction, dupAction, delAction],
          maxRight: 320.0,
        );

        // Busca ativa com resultado: largura útil preservada + botão Limpar Busca completo
        final searchField = find.byType(TextFormField);
        await tester.scrollUntilVisible(
          searchField,
          -150,
          scrollable: _pageVerticalScrollable(),
        );
        await tester.ensureVisible(searchField);
        await tester.pumpAndSettle();

        await tester.enterText(searchField, 'CONC');
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(tester.getSize(searchField).width, greaterThanOrEqualTo(200.0));

        final clearSearchBtn = find.widgetWithText(TFButton, 'Limpar Busca');
        await tester.scrollUntilVisible(
          clearSearchBtn,
          150,
          scrollable: _pageVerticalScrollable(),
        );
        await tester.ensureVisible(clearSearchBtn);
        await tester.pumpAndSettle();
        _expectMultilineButtonLabel(tester, clearSearchBtn, 'Limpar Busca');

        await tester.tap(clearSearchBtn);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Busca sem resultados: estado vazio com CTA Limpar Busca sem truncamento
        await tester.scrollUntilVisible(
          searchField,
          -150,
          scrollable: _pageVerticalScrollable(),
        );
        await tester.ensureVisible(searchField);
        await tester.pumpAndSettle();

        await tester.enterText(searchField, 'ZZZ_INEXISTENTE');
        await tester.pumpAndSettle();

        final emptyClearBtn = find.descendant(
          of: find.byType(TFEmptyState),
          matching: find.widgetWithText(TFButton, 'Limpar Busca'),
        );
        await tester.scrollUntilVisible(
          emptyClearBtn,
          150,
          scrollable: _pageVerticalScrollable(),
        );
        await tester.ensureVisible(emptyClearBtn);
        await tester.pumpAndSettle();
        expect(find.text('Nenhum status encontrado'), findsOneWidget);
        _expectMultilineButtonLabel(tester, emptyClearBtn, 'Limpar Busca');

        await tester.tap(emptyClearBtn);
        await tester.pumpAndSettle();

        // Alternância para Tabela em 320x640/200% sem overflow
        await tester.scrollUntilVisible(
          toTableToggle,
          -150,
          scrollable: _pageVerticalScrollable(),
        );
        await tester.ensureVisible(toTableToggle);
        await tester.pumpAndSettle();
        await tester.tap(toTableToggle);
        await tester.pumpAndSettle();

        final tableFinder = find.byType(TFDataTable<Status>);
        await tester.scrollUntilVisible(
          tableFinder,
          150,
          scrollable: _pageVerticalScrollable(),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(tableFinder, findsOneWidget);
      },
    );

    testWidgets(
      '390x844/160%: busca com Limpar busca inline, cards 40x40 reais na mesma linha e alternância Tabela/Cards',
      (tester) async {
        final service = _FakeStatusService(_buildFixtureStatusList());
        await _pumpStatusListFixture(
          tester,
          service: service,
          viewportSize: const Size(390, 844),
          textScale: 1.6,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(CustomScrollView), findsOneWidget);

        // Verificar card com título longo e ações 40x40 reais na mesma linha
        final card1 = find.byKey(const ValueKey('claro-status-card-st-1'));
        final longTitle = find.text(_longStatusName);
        await tester.scrollUntilVisible(
          longTitle,
          150,
          scrollable: _pageVerticalScrollable(),
        );
        await tester.ensureVisible(longTitle);
        await tester.pumpAndSettle();
        expect(tester.getSize(longTitle).width, greaterThanOrEqualTo(280.0));

        final editAction = find.descendant(
          of: card1,
          matching: find.byTooltip('Editar status "$_longStatusName"'),
        );
        final dupAction = find.descendant(
          of: card1,
          matching: find.byTooltip('Duplicar status "$_longStatusName"'),
        );
        final delAction = find.descendant(
          of: card1,
          matching: find.byTooltip('Excluir status "$_longStatusName"'),
        );
        await tester.ensureVisible(editAction);
        await tester.pumpAndSettle();

        _expectReal40x40IconButtonsInWrapSameLine(
          tester,
          [editAction, dupAction, delAction],
          maxRight: 390.0,
        );

        // Busca com botão Limpar busca inline 40x40
        final searchField = find.byType(TextFormField);
        await tester.scrollUntilVisible(
          searchField,
          -150,
          scrollable: _pageVerticalScrollable(),
        );
        await tester.ensureVisible(searchField);
        await tester.pumpAndSettle();

        await tester.enterText(searchField, 'CONC');
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(tester.getSize(searchField).width, greaterThanOrEqualTo(200.0));
        final clearIcon = find.byTooltip('Limpar busca');
        expect(clearIcon, findsOneWidget);
        expect(tester.getSize(clearIcon), const Size(40.0, 40.0));

        await tester.tap(clearIcon);
        await tester.pumpAndSettle();
        expect(find.text(_longStatusName), findsOneWidget);

        // Alternar para Tabela e voltar para Cards
        final toTableToggle = find.byTooltip('Visualizar em Tabela');
        await tester.ensureVisible(toTableToggle);
        await tester.pumpAndSettle();
        await tester.tap(toTableToggle);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(TFDataTable<Status>), findsOneWidget);

        final toCardsToggle = find.byTooltip('Visualizar em Cards');
        await tester.ensureVisible(toCardsToggle);
        await tester.pumpAndSettle();
        await tester.tap(toCardsToggle);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(TFDataTable<Status>), findsNothing);
      },
    );

    testWidgets(
      '768x900/160%: título sem compressão, ações do cabeçalho na mesma linha, cards e tabela sem overflow',
      (tester) async {
        final service = _FakeStatusService(_buildFixtureStatusList());
        await _pumpStatusListFixture(
          tester,
          service: service,
          viewportSize: const Size(768, 900),
          textScale: 1.6,
        );

        expect(tester.takeException(), isNull);
        final titleRect = tester.getRect(find.text('Cadastro de Status'));
        expect(titleRect.width, greaterThanOrEqualTo(480.0));
        expect(titleRect.height, lessThanOrEqualTo(60.0));

        final atualizarRect = tester.getRect(
          find.widgetWithText(TFButton, 'Atualizar'),
        );
        final novoStatusRect = tester.getRect(
          find.widgetWithText(TFButton, 'Novo Status'),
        );
        expect((atualizarRect.top - novoStatusRect.top).abs(), lessThan(4.0));
        expect(atualizarRect.right, lessThanOrEqualTo(novoStatusRect.left));
        expect(novoStatusRect.right, lessThanOrEqualTo(768.0));

        final card1 = find.byKey(const ValueKey('claro-status-card-st-1'));
        final editAction = find.descendant(
          of: card1,
          matching: find.byTooltip('Editar status "$_longStatusName"'),
        );
        final dupAction = find.descendant(
          of: card1,
          matching: find.byTooltip('Duplicar status "$_longStatusName"'),
        );
        final delAction = find.descendant(
          of: card1,
          matching: find.byTooltip('Excluir status "$_longStatusName"'),
        );
        await tester.scrollUntilVisible(
          editAction,
          150,
          scrollable: _pageVerticalScrollable(),
        );
        await tester.ensureVisible(editAction);
        await tester.pumpAndSettle();

        _expectReal40x40IconButtonsInWrapSameLine(
          tester,
          [editAction, dupAction, delAction],
          maxRight: 768.0,
        );

        // Alternar para Tabela em 768x900/160%
        final toTableToggle = find.byTooltip('Visualizar em Tabela');
        await tester.scrollUntilVisible(
          toTableToggle,
          -150,
          scrollable: _pageVerticalScrollable(),
        );
        await tester.ensureVisible(toTableToggle);
        await tester.pumpAndSettle();
        await tester.tap(toTableToggle);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final tableFinder = find.byType(TFDataTable<Status>);
        expect(tableFinder, findsOneWidget);
        for (final header in ['Código', 'Status', 'Cor Indicativa', 'Ações']) {
          expect(
            find.descendant(of: tableFinder, matching: find.text(header)),
            findsOneWidget,
          );
        }
      },
    );

    testWidgets(
      'Desktop (1280x800): tabela inicial com cabeçalho inline, alternância real para Cards e volta para Tabela',
      (tester) async {
        final service = _FakeStatusService(_buildFixtureStatusList());
        await _pumpStatusListFixture(
          tester,
          service: service,
          viewportSize: const Size(1280, 800),
          textScale: 1.0,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(CustomScrollView), findsNothing);
        final tableFinder = find.byType(TFDataTable<Status>);
        expect(tableFinder, findsOneWidget);

        // Cabeçalho inline no desktop
        final titleRect = tester.getRect(find.text('Cadastro de Status'));
        final atualizarRect = tester.getRect(
          find.widgetWithText(TFButton, 'Atualizar'),
        );
        final novoStatusRect = tester.getRect(
          find.widgetWithText(TFButton, 'Novo Status'),
        );
        expect((atualizarRect.top - novoStatusRect.top).abs(), lessThan(4.0));
        expect(titleRect.right, lessThanOrEqualTo(atualizarRect.left));
        expect(atualizarRect.right, lessThanOrEqualTo(novoStatusRect.left));

        for (final header in ['Código', 'Status', 'Cor Indicativa', 'Ações']) {
          expect(
            find.descendant(of: tableFinder, matching: find.text(header)),
            findsOneWidget,
          );
        }

        final editAction = find.descendant(
          of: tableFinder,
          matching: find.byTooltip('Editar status "$_longStatusName"'),
        );
        final dupAction = find.descendant(
          of: tableFinder,
          matching: find.byTooltip('Duplicar status "$_longStatusName"'),
        );
        final delAction = find.descendant(
          of: tableFinder,
          matching: find.byTooltip('Excluir status "$_longStatusName"'),
        );
        expect(tester.getSize(editAction), const Size(40.0, 40.0));
        expect(tester.getSize(dupAction), const Size(40.0, 40.0));
        expect(tester.getSize(delAction), const Size(40.0, 40.0));
        expect(tester.getRect(delAction).right, lessThanOrEqualTo(1280.0));

        // Texto longo na tabela possui Tooltip integral
        final longNameTooltip = find.ancestor(
          of: find.descendant(
            of: tableFinder,
            matching: find.text(_longStatusName),
          ),
          matching: find.byType(Tooltip),
        );
        expect(longNameTooltip, findsWidgets);
        expect(
          tester.widget<Tooltip>(longNameTooltip.first).message,
          _longStatusName,
        );

        // Alternância para Cards funciona efetivamente no desktop (Tema Claro)
        await tester.tap(find.byTooltip('Visualizar em Cards'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.byType(TFDataTable<Status>, skipOffstage: false),
          findsNothing,
        );
        final card1 = find.byKey(const ValueKey('claro-status-card-st-1'));
        expect(card1, findsOneWidget);
        _expectReal40x40IconButtonsInWrapSameLine(
          tester,
          [
            find.descendant(
              of: card1,
              matching: find.byTooltip('Editar status "$_longStatusName"'),
            ),
            find.descendant(
              of: card1,
              matching: find.byTooltip('Duplicar status "$_longStatusName"'),
            ),
            find.descendant(
              of: card1,
              matching: find.byTooltip('Excluir status "$_longStatusName"'),
            ),
          ],
          maxRight: 1280.0,
        );

        // Voltar para Tabela
        await tester.tap(find.byTooltip('Visualizar em Tabela'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(TFDataTable<Status>), findsOneWidget);
      },
    );

    testWidgets(
      'preserva ordenação por código, recarga por stream e workflows de criar, editar, duplicar e excluir',
      (tester) async {
        final service = _FakeStatusService(_buildFixtureStatusList());
        final openedWith = <Status?>[];

        await _pumpStatusListFixture(
          tester,
          service: service,
          viewportSize: const Size(1280, 800),
          formDialogBuilder: (context, status) {
            openedWith.add(status);
            return AlertDialog(
              title: Text(status == null ? 'Dialog Criar' : 'Dialog Status'),
              actions: [
                TextButton(
                  onPressed: () {
                    final result = status == null
                        ? Status(
                            id: '',
                            codigo: 'PLAN',
                            status: 'Planejado',
                            cor: '#0EA5E9',
                          )
                        : status.copyWith(status: '${status.status} Editado');
                    Navigator.of(context).pop(result);
                  },
                  child: const Text('Confirmar Fixture'),
                ),
              ],
            );
          },
        );

        // Ordem por código preservada: ABER < ANDA < CONC
        final tableFinder = find.byType(TFDataTable<Status>);
        final yAber = tester
            .getTopLeft(
              find.descendant(of: tableFinder, matching: find.text('ABER')),
            )
            .dy;
        final yAnda = tester
            .getTopLeft(
              find.descendant(of: tableFinder, matching: find.text('ANDA')),
            )
            .dy;
        final yConc = tester
            .getTopLeft(
              find.descendant(of: tableFinder, matching: find.text('CONC')),
            )
            .dy;
        expect(yAber, lessThan(yAnda));
        expect(yAnda, lessThan(yConc));

        // Atualizar chama getAllStatus
        expect(service.getAllStatusCalls, 1);
        await tester.tap(find.widgetWithText(TFButton, 'Atualizar'));
        await tester.pumpAndSettle();
        expect(service.getAllStatusCalls, 2);

        // Stream de alteração dispara recarga
        service.notifyAllStatusChanged();
        await tester.pumpAndSettle();
        expect(service.getAllStatusCalls, 3);

        // 1. Criar novo status
        await tester.tap(find.widgetWithText(TFButton, 'Novo Status'));
        await tester.pumpAndSettle();
        expect(openedWith.last, isNull);
        await tester.tap(find.text('Confirmar Fixture'));
        await tester.pumpAndSettle();
        expect(service.createdItems, hasLength(1));
        expect(service.createdItems.last.codigo, 'PLAN');
        expect(find.text('Planejado'), findsOneWidget);

        // 2. Editar status na Tabela
        final editAnda = find.descendant(
          of: tableFinder,
          matching: find.byTooltip('Editar status "Em Andamento em Campo"'),
        );
        await tester.tap(editAnda);
        await tester.pumpAndSettle();
        expect(openedWith.last?.id, 'st-2');
        await tester.tap(find.text('Confirmar Fixture'));
        await tester.pumpAndSettle();
        expect(service.updatedItems, hasLength(1));
        expect(service.updatedItems.last.$1, 'st-2');
        expect(find.text('Em Andamento em Campo Editado'), findsOneWidget);

        // 3. Alternar para Cards e Duplicar status
        await tester.tap(find.byTooltip('Visualizar em Cards'));
        await tester.pumpAndSettle();

        final concCard = find.byKey(const ValueKey('claro-status-card-st-3'));
        final dupConc = find.descendant(
          of: concCard,
          matching: find.byTooltip('Duplicar status "Concluído Operacional"'),
        );
        await tester.ensureVisible(dupConc);
        await tester.pumpAndSettle();
        await tester.tap(dupConc);
        await tester.pumpAndSettle();

        expect(openedWith.last?.id, isEmpty);
        expect(openedWith.last?.codigo, 'CONCCP');
        expect(openedWith.last?.status, 'Concluído Operacional (Cópia)');
        await tester.tap(find.text('Confirmar Fixture'));
        await tester.pumpAndSettle();
        expect(service.createdItems, hasLength(2));

        // 4. Excluir status via Cards (confirmação TFModalDialog)
        final delConc = find.descendant(
          of: concCard,
          matching: find.byTooltip('Excluir status "Concluído Operacional"'),
        );
        await tester.ensureVisible(delConc);
        await tester.pumpAndSettle();
        await tester.tap(delConc);
        await tester.pumpAndSettle();

        expect(find.byType(TFModalDialog), findsOneWidget);
        expect(find.text('Confirmar Exclusão'), findsOneWidget);
        await tester.tap(find.widgetWithText(TFButton, 'Excluir'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(service.deletedIds, ['st-3']);
        expect(concCard, findsNothing);
      },
    );

    testWidgets(
      'contraste >= 4.5:1 no texto do código do badge para cores #888888, limiar, clara e escura em Tabela e Cards',
      (tester) async {
        final contrastStatuses = [
          Status(
            id: 'st-escuro',
            codigo: 'ESCU',
            status: 'Status Fundo Escuro',
            cor: '#1E3A5F',
          ),
          Status(
            id: 'st-medio',
            codigo: 'MEDI',
            status: 'Status Fundo Cinza Médio',
            cor: '#888888',
          ),
          Status(
            id: 'st-borda',
            codigo: 'BORD',
            status: 'Status Fundo Limiar',
            cor: '#7A7A7A',
          ),
          Status(
            id: 'st-claro',
            codigo: 'CLAR',
            status: 'Status Fundo Claro',
            cor: '#FACC15',
          ),
        ];
        final service = _FakeStatusService(contrastStatuses);
        await _pumpStatusListFixture(
          tester,
          service: service,
          viewportSize: const Size(1280, 800),
          textScale: 1.0,
        );

        final lightColors = TaskFlowTheme.light()
            .extension<TaskFlowThemeExtension>()!
            .colors;

        void expectBadgeContrasts(Finder scope) {
          for (final item in contrastStatuses) {
            final codeText = tester.widget<Text>(
              find.descendant(of: scope, matching: find.text(item.codigo)),
            );
            final fg = codeText.style?.color;
            expect(fg, isNotNull);
            expect(
              _contrastRatio(item.color, fg!),
              greaterThanOrEqualTo(4.5),
              reason:
                  'Código ${item.codigo} sobre ${item.cor} deve ter contraste >= 4.5',
            );
          }

          final escuroFg = tester
              .widget<Text>(
                find.descendant(of: scope, matching: find.text('ESCU')),
              )
              .style
              ?.color;
          final medioFg = tester
              .widget<Text>(
                find.descendant(of: scope, matching: find.text('MEDI')),
              )
              .style
              ?.color;
          final bordaFg = tester
              .widget<Text>(
                find.descendant(of: scope, matching: find.text('BORD')),
              )
              .style
              ?.color;
          final claroFg = tester
              .widget<Text>(
                find.descendant(of: scope, matching: find.text('CLAR')),
              )
              .style
              ?.color;

          expect(escuroFg, Colors.white);
          expect(medioFg, lightColors.textPrimary);
          expect(bordaFg, Colors.black);
          expect(claroFg, lightColors.textPrimary);
        }

        // 1. Verificar contraste na Tabela (Tema Claro)
        final tableFinder = find.byType(TFDataTable<Status>);
        expect(tableFinder, findsOneWidget);
        expectBadgeContrasts(tableFinder);

        // 2. Alternar para Cards e verificar contraste nos Cards (Tema Claro)
        await tester.tap(find.byTooltip('Visualizar em Cards'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expectBadgeContrasts(find.byType(ListView));
      },
    );
  });
}
