import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/equipe.dart';
import 'package:task2026/models/equipe_executor.dart';
import 'package:task2026/services/equipe_service.dart';
import 'package:task2026/services/usuario_service.dart';
import 'package:task2026/widgets/equipe_list_view.dart';

const String _longTeamName =
    'Equipe Alfa de Manutenção Preventiva em Linhas de Transmissão 500kV - Corredor Norte Especial';
const String _longRegionalName = 'Regional Nordeste Operações Integradas';
const String _longDivisaoName = 'NEPTRFMT - Manutenção de Linhas';
const String _longSegmentoName = 'Transmissão de Extra Alta Tensão';
const String _longExecutorName =
    'Francisco Wellington Cavalcante de Albuquerque';

List<Equipe> _buildFixtureEquipes() => [
  Equipe(
    id: 'eq-1',
    nome: _longTeamName,
    descricao: 'Atuação programada em linha energizada de alta complexidade',
    tipo: 'FIXA',
    regionalId: 'reg-ne',
    regional: _longRegionalName,
    divisaoId: 'div-ne',
    divisao: _longDivisaoName,
    segmentoId: 'seg-lt',
    segmento: _longSegmentoName,
    ativo: true,
    executores: [
      EquipeExecutor(
        executorId: 'exec-1',
        executorNome: _longExecutorName,
        papel: 'ENCARREGADO',
      ),
      EquipeExecutor(
        executorId: 'exec-2',
        executorNome: 'Ana Paula Rodrigues',
        papel: 'FISCAL',
      ),
    ],
  ),
  Equipe(
    id: 'eq-2',
    nome: 'Equipe Bravo Subestação',
    descricao: 'Apoio operacional em subestações',
    tipo: 'FLEXIVEL',
    regionalId: 'reg-su',
    regional: 'Regional Sul',
    divisaoId: 'div-su',
    divisao: 'SUPTRFMT',
    segmentoId: 'seg-se',
    segmento: 'Subestação',
    ativo: false,
    executores: const [],
  ),
  Equipe(
    id: 'eq-3',
    nome: 'Equipe Charlie Proteção e Automação',
    descricao: 'Comissionamento e testes de relés',
    tipo: 'FIXA',
    regionalId: 'reg-ne',
    regional: _longRegionalName,
    divisaoId: 'div-ne',
    divisao: _longDivisaoName,
    segmentoId: 'seg-se',
    segmento: 'Subestação',
    ativo: true,
    executores: [
      EquipeExecutor(
        executorId: 'exec-3',
        executorNome: 'Carlos Eduardo',
        papel: 'TST',
      ),
    ],
  ),
];

class _ScopeCall {
  final List<String> regionalIds;
  final List<String> divisaoIds;
  final List<String> segmentoIds;
  final bool includeInativas;

  const _ScopeCall({
    required this.regionalIds,
    required this.divisaoIds,
    required this.segmentoIds,
    required this.includeInativas,
  });
}

/// Serviço fake isolado nos testes (fora do produto), implementando os mesmos
/// métodos públicos de [EquipeService] estritamente em memória.
class _FakeEquipeService implements EquipeService {
  final List<Equipe> _items;
  int getAllEquipesCalls = 0;
  final List<_ScopeCall> scopeCalls = [];
  final List<String> getByIdCalls = [];
  final List<Equipe> createdItems = [];
  final List<(String, Equipe)> updatedItems = [];
  final List<String> deletedIds = [];

  _FakeEquipeService(List<Equipe> initialItems)
    : _items = List<Equipe>.from(initialItems);

  List<Equipe> _sorted(Iterable<Equipe> source) {
    final list = List<Equipe>.from(source);
    list.sort((a, b) => a.nome.compareTo(b.nome));
    return list;
  }

  @override
  Future<List<Equipe>> getAllEquipes() async {
    getAllEquipesCalls++;
    return _sorted(_items);
  }

  @override
  Future<List<Equipe>> getEquipesAtivas() async {
    return _sorted(_items.where((e) => e.ativo));
  }

  @override
  Future<Equipe?> getEquipeById(String id) async {
    getByIdCalls.add(id);
    for (final item in _items) {
      if (item.id == id) return item;
    }
    return null;
  }

  @override
  Future<Equipe?> createEquipe(Equipe equipe) async {
    final created = equipe.id.isEmpty
        ? equipe.copyWith(id: 'eq-new-${_items.length + 1}')
        : equipe;
    createdItems.add(created);
    _items.add(created);
    return created;
  }

  @override
  Future<Equipe?> updateEquipe(String id, Equipe equipe) async {
    final updated = equipe.copyWith(id: id);
    updatedItems.add((id, updated));
    final idx = _items.indexWhere((e) => e.id == id);
    if (idx >= 0) {
      _items[idx] = updated;
      return updated;
    }
    return null;
  }

  @override
  Future<bool> deleteEquipe(String id) async {
    deletedIds.add(id);
    final before = _items.length;
    _items.removeWhere((e) => e.id == id);
    return _items.length < before;
  }

  @override
  Future<List<Equipe>> filterEquipes({String? tipo, bool? ativo}) async {
    return _sorted(
      _items.where((e) {
        if (tipo != null && tipo.isNotEmpty && e.tipo != tipo) return false;
        if (ativo != null && e.ativo != ativo) return false;
        return true;
      }),
    );
  }

  @override
  Future<List<Equipe>> searchEquipes(String query) async {
    if (query.isEmpty) return getAllEquipes();
    final q = query.toLowerCase();
    return _sorted(
      _items.where(
        (e) =>
            e.nome.toLowerCase().contains(q) ||
            (e.descricao?.toLowerCase().contains(q) ?? false),
      ),
    );
  }

  @override
  Future<List<Equipe>> getEquipesFiltradas({
    String? regionalId,
    String? divisaoId,
    String? segmentoId,
    bool includeInativas = false,
  }) async {
    return _sorted(
      _items.where((e) {
        if (!includeInativas && !e.ativo) return false;
        if (regionalId != null &&
            regionalId.isNotEmpty &&
            e.regionalId != regionalId) {
          return false;
        }
        if (divisaoId != null &&
            divisaoId.isNotEmpty &&
            e.divisaoId != divisaoId) {
          return false;
        }
        if (segmentoId != null &&
            segmentoId.isNotEmpty &&
            e.segmentoId != segmentoId) {
          return false;
        }
        return true;
      }),
    );
  }

  @override
  Future<List<Equipe>> getEquipesPorPerfilUsuario({
    required List<String> regionalIds,
    required List<String> divisaoIds,
    required List<String> segmentoIds,
    String? formRegionalId,
    String? formDivisaoId,
    String? formSegmentoId,
    bool includeInativas = false,
  }) async {
    scopeCalls.add(
      _ScopeCall(
        regionalIds: List<String>.from(regionalIds),
        divisaoIds: List<String>.from(divisaoIds),
        segmentoIds: List<String>.from(segmentoIds),
        includeInativas: includeInativas,
      ),
    );
    return _sorted(
      _items.where((e) {
        if (!includeInativas && !e.ativo) return false;
        if (regionalIds.isNotEmpty &&
            (e.regionalId == null || !regionalIds.contains(e.regionalId))) {
          return false;
        }
        if (divisaoIds.isNotEmpty &&
            e.divisaoId != null &&
            !divisaoIds.contains(e.divisaoId)) {
          return false;
        }
        if (segmentoIds.isNotEmpty &&
            e.segmentoId != null &&
            !segmentoIds.contains(e.segmentoId)) {
          return false;
        }
        return true;
      }),
    );
  }
}

/// Harness exclusivo de teste que conecta [EquipeListContent] ao
/// [_FakeEquipeService] e a um [Usuario] fictício, sem alterar o produto.
class _EquipeListFixtureHost extends StatefulWidget {
  final _FakeEquipeService service;
  final Usuario? currentUser;
  final bool canDelete;
  final Widget Function(BuildContext context, Equipe? equipe)? formDialogBuilder;

  const _EquipeListFixtureHost({
    super.key,
    required this.service,
    this.currentUser,
    this.canDelete = true,
    this.formDialogBuilder,
  });

  @override
  State<_EquipeListFixtureHost> createState() => _EquipeListFixtureHostState();
}

class _EquipeListFixtureHostState extends State<_EquipeListFixtureHost> {
  List<Equipe> _equipes = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadEquipes();
  }

  @override
  void didUpdateWidget(covariant _EquipeListFixtureHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.service != widget.service ||
        oldWidget.currentUser != widget.currentUser) {
      _loadEquipes();
    }
  }

  Future<void> _loadEquipes() async {
    setState(() => _isLoading = true);
    final currentUser = widget.currentUser;
    final List<Equipe> equipes;
    if (currentUser != null &&
        !currentUser.isRoot &&
        (currentUser.regionalIds.isNotEmpty ||
            currentUser.divisaoIds.isNotEmpty ||
            currentUser.segmentoIds.isNotEmpty)) {
      equipes = await widget.service.getEquipesPorPerfilUsuario(
        regionalIds: currentUser.regionalIds,
        divisaoIds: currentUser.divisaoIds,
        segmentoIds: currentUser.segmentoIds,
        includeInativas: true,
      );
    } else {
      equipes = await widget.service.getAllEquipes();
    }
    if (!mounted) return;
    setState(() {
      _equipes = equipes;
      _isLoading = false;
    });
  }

  Future<void> _createEquipe() async {
    if (widget.formDialogBuilder == null) return;
    final result = await showDialog<Equipe>(
      context: context,
      builder: (context) => widget.formDialogBuilder!(context, null),
    );
    if (result != null) {
      final created = await widget.service.createEquipe(result);
      if (created != null) {
        await _loadEquipes();
      }
    }
  }

  Future<void> _duplicateEquipe(Equipe equipe) async {
    final atualizada = await widget.service.getEquipeById(equipe.id);
    if (atualizada == null || !mounted || widget.formDialogBuilder == null) {
      return;
    }
    final duplicated = atualizada.copyWith(
      id: '',
      nome: '${atualizada.nome} (Cópia)',
      executores: [],
    );
    final result = await showDialog<Equipe>(
      context: context,
      builder: (context) => widget.formDialogBuilder!(context, duplicated),
    );
    if (result != null) {
      final created = await widget.service.createEquipe(result);
      if (created != null) {
        await _loadEquipes();
      }
    }
  }

  Future<void> _editEquipe(Equipe equipe) async {
    final atualizada = await widget.service.getEquipeById(equipe.id);
    if (atualizada == null || !mounted || widget.formDialogBuilder == null) {
      return;
    }
    final result = await showDialog<Equipe>(
      context: context,
      builder: (context) => widget.formDialogBuilder!(context, atualizada),
    );
    if (result != null) {
      final updated = await widget.service.updateEquipe(equipe.id, result);
      if (updated != null) {
        await _loadEquipes();
      }
    }
  }

  Future<void> _deleteEquipe(Equipe equipe) async {
    final confirm = await TFModalDialog.confirm(
      context: context,
      title: 'Confirmar Exclusão',
      message:
          'Deseja realmente excluir a equipe "${equipe.nome}"?\nEsta ação não poderá ser desfeita.',
      confirmLabel: 'Excluir',
      cancelLabel: 'Cancelar',
      isDestructive: true,
    );
    if (confirm == true) {
      final deleted = await widget.service.deleteEquipe(equipe.id);
      if (deleted) {
        await _loadEquipes();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return EquipeListContent(
      equipes: _equipes,
      isLoading: _isLoading,
      onBack: () => Navigator.of(context).maybePop(),
      onRefresh: _loadEquipes,
      onCreate: _createEquipe,
      onDuplicate: _duplicateEquipe,
      onEdit: _editEquipe,
      onDelete: widget.canDelete ? _deleteEquipe : null,
    );
  }
}

Future<void> _pumpEquipeListFixture(
  WidgetTester tester, {
  required _FakeEquipeService service,
  Size viewportSize = const Size(1280, 800),
  double textScale = 1.0,
  ThemeData? theme,
  Usuario? currentUser,
  bool canDelete = true,
  Widget Function(BuildContext context, Equipe? equipe)? formDialogBuilder,
}) async {
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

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
      home: _EquipeListFixtureHost(
        key: ValueKey(service),
        service: service,
        currentUser: currentUser,
        canDelete: canDelete,
        formDialogBuilder: formDialogBuilder,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _pageVerticalScrollable() {
  return find.descendant(
    of: find.byType(CustomScrollView),
    matching: find.byType(Scrollable),
  ).first;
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

void main() {
  group('EquipeListView / EquipeListContent — Contrato e Temas TFDS', () {
    test('EquipeListView preserva construtor const original sem modo fixture', () {
      const widget = EquipeListView();
      expect(widget, isA<StatefulWidget>());
    });

    testWidgets('renderiza TFPageHeader, TFTextField e estado vazio inicial', (
      tester,
    ) async {
      final service = _FakeEquipeService(const []);
      await _pumpEquipeListFixture(tester, service: service);

      expect(tester.takeException(), isNull);
      expect(find.byType(TFPageHeader), findsOneWidget);
      expect(find.text('Cadastro de Equipes'), findsOneWidget);
      expect(find.text('Nova Equipe'), findsOneWidget);
      expect(find.byType(TFTextField), findsOneWidget);
      expect(find.byType(TFEmptyState), findsOneWidget);
      expect(find.text('Nenhuma equipe cadastrada'), findsOneWidget);
      expect(find.text('Cadastrar Primeira Equipe'), findsOneWidget);
    });

    testWidgets('renderiza nos 3 temas do TFDS (Light, Dark, AXIA)', (
      tester,
    ) async {
      for (final theme in [
        TaskFlowTheme.light(),
        TaskFlowTheme.dark(),
        TaskFlowTheme.axia(),
      ]) {
        final service = _FakeEquipeService(_buildFixtureEquipes());
        await _pumpEquipeListFixture(tester, service: service, theme: theme);

        expect(tester.takeException(), isNull);
        expect(find.text('Cadastro de Equipes'), findsOneWidget);
        expect(find.text('Nova Equipe'), findsOneWidget);
        expect(find.text(_longTeamName), findsOneWidget);
      }
    });

    testWidgets('suporta digitação no campo de busca com debounce', (
      tester,
    ) async {
      final service = _FakeEquipeService(_buildFixtureEquipes());
      await _pumpEquipeListFixture(tester, service: service);

      await tester.enterText(find.byType(TextFormField), 'Bravo');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Equipe Bravo Subestação'), findsOneWidget);
      expect(find.text(_longTeamName), findsNothing);
      expect(find.text('Limpar Filtros'), findsOneWidget);
    });
  });

  group('UI-EQUIPE-002.01 — Lista de Equipes (Tema Claro, fixtures QA)', () {
    testWidgets(
      '320x640/200%: estado vazio sem overflow, Nova Equipe e Atualizar sem abreviação',
      (tester) async {
        final service = _FakeEquipeService(const []);
        await _pumpEquipeListFixture(
          tester,
          service: service,
          viewportSize: const Size(320, 640),
          textScale: 2.0,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(CustomScrollView), findsOneWidget);
        expect(find.text('Cadastro de Equipes'), findsOneWidget);

        _expectMultilineButtonLabel(
          tester,
          find.widgetWithText(TFButton, 'Nova Equipe'),
          'Nova Equipe',
        );
        _expectMultilineButtonLabel(
          tester,
          find.widgetWithText(TFButton, 'Atualizar'),
          'Atualizar',
        );

        final emptyCta = find.widgetWithText(
          TFButton,
          'Cadastrar Primeira Equipe',
        );
        await tester.scrollUntilVisible(
          emptyCta,
          150,
          scrollable: _pageVerticalScrollable(),
        );
        await tester.ensureVisible(emptyCta);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Nenhuma equipe cadastrada'), findsOneWidget);
        _expectMultilineButtonLabel(
          tester,
          emptyCta,
          'Cadastrar Primeira Equipe',
        );
      },
    );

    testWidgets(
      '320x640/200%: busca ativa preserva área de texto (não só lupa), cards com texto longo e ações acessíveis',
      (tester) async {
        final service = _FakeEquipeService(_buildFixtureEquipes());
        await _pumpEquipeListFixture(
          tester,
          service: service,
          viewportSize: const Size(320, 640),
          textScale: 2.0,
        );

        expect(tester.takeException(), isNull);

        // Nova Equipe e Atualizar completos no topo (não abreviados)
        _expectMultilineButtonLabel(
          tester,
          find.widgetWithText(TFButton, 'Nova Equipe'),
          'Nova Equipe',
        );
        _expectMultilineButtonLabel(
          tester,
          find.widgetWithText(TFButton, 'Atualizar'),
          'Atualizar',
        );

        // Em 320x640/200%, a tabela fica abaixo do cabeçalho/filtros; rolar até ela
        final tableFinder = find.byType(TFDataTable<Equipe>);
        await tester.scrollUntilVisible(
          tableFinder,
          150,
          scrollable: _pageVerticalScrollable(),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(tableFinder, findsOneWidget);

        // Voltar ao alternador e trocar para visão de Cards
        final toCardsToggle = find.byTooltip('Visualizar em Cards');
        await tester.scrollUntilVisible(
          toCardsToggle,
          -150,
          scrollable: _pageVerticalScrollable(),
        );
        await tester.ensureVisible(toCardsToggle);
        await tester.pumpAndSettle();
        await tester.tap(toCardsToggle);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.byType(TFDataTable<Equipe>, skipOffstage: false),
          findsNothing,
        );

        // Rolar até o primeiro card e verificar que o título longo não fica comprimido
        final card1Finder = find.byKey(const ValueKey('claro-equipe-card-eq-1'));
        final longTitleFinder = find.text(_longTeamName);
        await tester.scrollUntilVisible(
          longTitleFinder,
          150,
          scrollable: _pageVerticalScrollable(),
        );
        await tester.ensureVisible(longTitleFinder);
        await tester.pumpAndSettle();

        final titleWidth = tester.getSize(longTitleFinder).width;
        expect(titleWidth, greaterThanOrEqualTo(220.0));

        // Expandir o card e verificar acesso às 3 ações e ao executor com nome longo
        await tester.tap(longTitleFinder);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final cardEditFinder = find.descendant(
          of: card1Finder,
          matching: find.byTooltip('Editar "$_longTeamName"'),
        );
        await tester.scrollUntilVisible(
          cardEditFinder,
          150,
          scrollable: _pageVerticalScrollable(),
        );
        await tester.ensureVisible(cardEditFinder);
        await tester.pumpAndSettle();
        expect(cardEditFinder, findsOneWidget);
        expect(
          find.descendant(
            of: card1Finder,
            matching: find.byTooltip('Duplicar "$_longTeamName"'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: card1Finder,
            matching: find.byTooltip('Excluir "$_longTeamName"'),
          ),
          findsOneWidget,
        );

        final longExecutorFinder = find.text(_longExecutorName);
        await tester.scrollUntilVisible(
          longExecutorFinder,
          150,
          scrollable: _pageVerticalScrollable(),
        );
        await tester.ensureVisible(longExecutorFinder);
        await tester.pumpAndSettle();
        expect(longExecutorFinder, findsOneWidget);
        expect(find.text('Encarregado'), findsOneWidget);

        // Digitar busca ativa: campo mantém largura útil para o texto + Limpar Filtros em linha própria
        final searchField = find.byType(TextFormField);
        await tester.scrollUntilVisible(
          searchField,
          -150,
          scrollable: _pageVerticalScrollable(),
        );
        await tester.ensureVisible(searchField);
        await tester.pumpAndSettle();

        await tester.enterText(searchField, 'Bravo');
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(tester.getSize(searchField).width, greaterThanOrEqualTo(200.0));
        expect(find.text('Bravo'), findsOneWidget);

        final clearFiltersFinder = find.widgetWithText(
          TFButton,
          'Limpar Filtros',
        );
        await tester.scrollUntilVisible(
          clearFiltersFinder,
          150,
          scrollable: _pageVerticalScrollable(),
        );
        await tester.ensureVisible(clearFiltersFinder);
        await tester.pumpAndSettle();
        expect(clearFiltersFinder, findsOneWidget);
        _expectMultilineButtonLabel(
          tester,
          clearFiltersFinder,
          'Limpar Filtros',
        );

        await tester.tap(clearFiltersFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '390x844/160%: busca mantém largura útil com filtro ativo e cards exibem título e ações sem overflow',
      (tester) async {
        final service = _FakeEquipeService(_buildFixtureEquipes());
        await _pumpEquipeListFixture(
          tester,
          service: service,
          viewportSize: const Size(390, 844),
          textScale: 1.6,
        );

        expect(tester.takeException(), isNull);

        // Ativar filtro de busca e conferir largura do campo de texto
        final searchField = find.byType(TextFormField);
        await tester.ensureVisible(searchField);
        await tester.enterText(searchField, 'Alfa');
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(tester.getSize(searchField).width, greaterThanOrEqualTo(200.0));
        expect(find.widgetWithText(TFButton, 'Limpar Filtros'), findsOneWidget);

        // Alternar para Cards
        final toCardsToggle = find.byTooltip('Visualizar em Cards');
        await tester.ensureVisible(toCardsToggle);
        await tester.pumpAndSettle();
        await tester.tap(toCardsToggle);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final longTitleFinder = find.text(_longTeamName);
        await tester.scrollUntilVisible(
          longTitleFinder,
          150,
          scrollable: _pageVerticalScrollable(),
        );
        await tester.ensureVisible(longTitleFinder);
        await tester.pumpAndSettle();

        expect(
          tester.getSize(longTitleFinder).width,
          greaterThanOrEqualTo(280.0),
        );
        for (final tooltip in [
          'Editar "$_longTeamName"',
          'Duplicar "$_longTeamName"',
          'Excluir "$_longTeamName"',
        ]) {
          final actionFinder = find.byTooltip(tooltip);
          expect(actionFinder, findsOneWidget);
          final size = tester.getSize(actionFinder);
          expect(size.width, greaterThanOrEqualTo(40.0));
          expect(size.height, greaterThanOrEqualTo(40.0));
        }
      },
    );

    testWidgets(
      '768x1024/160%: título sem compressão, ações do cabeçalho em linha, tabela e cards sem overflow',
      (tester) async {
        final service = _FakeEquipeService(_buildFixtureEquipes());
        await _pumpEquipeListFixture(
          tester,
          service: service,
          viewportSize: const Size(768, 1024),
          textScale: 1.6,
        );

        expect(tester.takeException(), isNull);
        final titleRect = tester.getRect(find.text('Cadastro de Equipes'));
        expect(titleRect.width, greaterThanOrEqualTo(480.0));

        final atualizarRect = tester.getRect(
          find.widgetWithText(TFButton, 'Atualizar'),
        );
        final novaEquipeRect = tester.getRect(
          find.widgetWithText(TFButton, 'Nova Equipe'),
        );
        expect((atualizarRect.top - novaEquipeRect.top).abs(), lessThan(4.0));
        expect(atualizarRect.right, lessThanOrEqualTo(novaEquipeRect.left));

        final tableFinder = find.byType(TFDataTable<Equipe>);
        expect(tableFinder, findsOneWidget);
        expect(
          find.descendant(of: tableFinder, matching: find.text('Executores')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: tableFinder, matching: find.text('Status')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: tableFinder, matching: find.text('Ações')),
          findsOneWidget,
        );

        // Alternar para Cards em 768/160%
        final toCardsToggle = find.byTooltip('Visualizar em Cards');
        await tester.ensureVisible(toCardsToggle);
        await tester.pumpAndSettle();
        await tester.tap(toCardsToggle);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(TFDataTable<Equipe>), findsNothing);
        expect(find.text(_longTeamName), findsOneWidget);
      },
    );

    testWidgets(
      'Desktop (1280x800): tabela completa com tooltip de texto longo, ações legíveis e alternância entre Tabela e Cards',
      (tester) async {
        final service = _FakeEquipeService(_buildFixtureEquipes());
        await _pumpEquipeListFixture(
          tester,
          service: service,
          viewportSize: const Size(1280, 800),
          textScale: 1.0,
        );

        expect(tester.takeException(), isNull);
        final tableFinder = find.byType(TFDataTable<Equipe>);
        expect(tableFinder, findsOneWidget);

        for (final header in [
          'Equipe',
          'Tipo',
          'Regional',
          'Divisão',
          'Segmento',
          'Executores',
          'Status',
          'Ações',
        ]) {
          expect(
            find.descendant(of: tableFinder, matching: find.text(header)),
            findsOneWidget,
          );
        }

        final editAction = find.descendant(
          of: tableFinder,
          matching: find.byTooltip('Editar "$_longTeamName"'),
        );
        final duplicateAction = find.descendant(
          of: tableFinder,
          matching: find.byTooltip('Duplicar "$_longTeamName"'),
        );
        final deleteAction = find.descendant(
          of: tableFinder,
          matching: find.byTooltip('Excluir "$_longTeamName"'),
        );
        expect(editAction, findsOneWidget);
        expect(duplicateAction, findsOneWidget);
        expect(deleteAction, findsOneWidget);
        expect(tester.getRect(deleteAction).right, lessThanOrEqualTo(1280.0));

        // Texto longo na tabela possui Tooltip com o valor integral
        final longNameTooltip = find.ancestor(
          of: find.descendant(
            of: tableFinder,
            matching: find.text(_longTeamName),
          ),
          matching: find.byType(Tooltip),
        );
        expect(longNameTooltip, findsWidgets);
        expect(
          tester.widget<Tooltip>(longNameTooltip.first).message,
          _longTeamName,
        );

        // Alternância para Cards funciona também no desktop
        await tester.tap(find.byTooltip('Visualizar em Cards'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.byType(TFDataTable<Equipe>, skipOffstage: false),
          findsNothing,
        );
        expect(find.text(_longTeamName), findsOneWidget);

        // Voltar para Tabela
        await tester.tap(find.byTooltip('Visualizar em Tabela'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(TFDataTable<Equipe>), findsOneWidget);
      },
    );

    testWidgets(
      'preserva filtro por escopo de usuário fictício (não-root vs root), ordenação e limpeza de filtros no estado vazio',
      (tester) async {
        final scopedService = _FakeEquipeService(_buildFixtureEquipes());
        final scopedUser = Usuario(
          id: 'user-scoped',
          email: 'operador@empresa.com',
          nome: 'Operador Escopo',
          isRoot: false,
          regionalIds: const ['reg-ne'],
          divisaoIds: const ['div-ne'],
          segmentoIds: const ['seg-lt'],
        );

        await _pumpEquipeListFixture(
          tester,
          service: scopedService,
          currentUser: scopedUser,
        );

        expect(tester.takeException(), isNull);
        expect(scopedService.scopeCalls, hasLength(1));
        expect(scopedService.getAllEquipesCalls, 0);
        expect(scopedService.scopeCalls.first.regionalIds, ['reg-ne']);
        expect(scopedService.scopeCalls.first.divisaoIds, ['div-ne']);
        expect(scopedService.scopeCalls.first.segmentoIds, ['seg-lt']);
        expect(scopedService.scopeCalls.first.includeInativas, isTrue);
        expect(find.text(_longTeamName), findsOneWidget);
        expect(find.text('Equipe Bravo Subestação'), findsNothing);

        // Acionar botão Atualizar valida callback real onRefresh com escopo mantido
        await tester.tap(find.widgetWithText(TFButton, 'Atualizar'));
        await tester.pumpAndSettle();
        expect(scopedService.scopeCalls, hasLength(2));
        expect(scopedService.getAllEquipesCalls, 0);

        // Usuário root ignora restrição de escopo e mantém lista ordenada
        final rootService = _FakeEquipeService(_buildFixtureEquipes());
        final rootUser = Usuario(
          id: 'user-root',
          email: 'root@empresa.com',
          nome: 'Admin Root',
          isRoot: true,
          regionalIds: const ['reg-ne'],
        );

        await _pumpEquipeListFixture(
          tester,
          service: rootService,
          currentUser: rootUser,
        );

        expect(rootService.getAllEquipesCalls, 1);
        expect(rootService.scopeCalls, isEmpty);
        final rootTable = find.byType(TFDataTable<Equipe>);
        final yAlfa = tester
            .getTopLeft(
              find.descendant(of: rootTable, matching: find.text(_longTeamName)),
            )
            .dy;
        final yBravo = tester
            .getTopLeft(
              find.descendant(
                of: rootTable,
                matching: find.text('Equipe Bravo Subestação'),
              ),
            )
            .dy;
        final yCharlie = tester
            .getTopLeft(
              find.descendant(
                of: rootTable,
                matching: find.text('Equipe Charlie Proteção e Automação'),
              ),
            )
            .dy;
        expect(yAlfa, lessThan(yBravo));
        expect(yBravo, lessThan(yCharlie));

        // Filtro por coluna + busca com clock de debounce -> botão no estado vazio limpa tudo
        await tester.tap(find.text('Tipo de Equipe'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text('Flexível'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text('Aplicar'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Equipe Bravo Subestação'), findsOneWidget);
        expect(find.text(_longTeamName), findsNothing);

        await tester.enterText(find.byType(TextFormField), 'Inexistente');
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.text('Equipe Bravo Subestação'), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();

        expect(find.text('Nenhuma equipe encontrada'), findsOneWidget);
        final emptyClearButton = find.descendant(
          of: find.byType(TFEmptyState),
          matching: find.widgetWithText(TFButton, 'Limpar Filtros'),
        );
        expect(emptyClearButton, findsOneWidget);

        await tester.tap(emptyClearButton);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text(_longTeamName), findsOneWidget);
        expect(find.text('Equipe Bravo Subestação'), findsOneWidget);
      },
    );

    testWidgets(
      'preserva callbacks de criação, edição, duplicação, exclusão e respeito a permissões (Tabela e Cards)',
      (tester) async {
        final service = _FakeEquipeService(_buildFixtureEquipes());
        final openedWith = <Equipe?>[];

        await _pumpEquipeListFixture(
          tester,
          service: service,
          viewportSize: const Size(1280, 800),
          formDialogBuilder: (context, equipe) {
            openedWith.add(equipe);
            return AlertDialog(
              title: Text(equipe == null ? 'Dialog Criar' : 'Dialog Form'),
              actions: [
                TextButton(
                  onPressed: () {
                    final result = equipe == null
                        ? Equipe(
                            id: '',
                            nome: 'Equipe Delta Nova',
                            tipo: 'FIXA',
                            ativo: true,
                          )
                        : equipe.copyWith(nome: '${equipe.nome} Editada');
                    Navigator.of(context).pop(result);
                  },
                  child: const Text('Confirmar Fixture'),
                ),
              ],
            );
          },
        );

        // 1. Criar nova equipe
        await tester.tap(find.widgetWithText(TFButton, 'Nova Equipe'));
        await tester.pumpAndSettle();
        expect(openedWith.last, isNull);
        await tester.tap(find.text('Confirmar Fixture'));
        await tester.pumpAndSettle();
        expect(service.createdItems, hasLength(1));
        expect(service.createdItems.last.nome, 'Equipe Delta Nova');

        // 2. Editar equipe a partir da Tabela (escopado à tabela/fixture eq-2)
        final editBravoFinder = find.descendant(
          of: find.byType(TFDataTable<Equipe>),
          matching: find.byTooltip('Editar "Equipe Bravo Subestação"'),
        );
        await tester.ensureVisible(editBravoFinder);
        await tester.pumpAndSettle();
        await tester.tap(editBravoFinder);
        await tester.pumpAndSettle();
        expect(service.getByIdCalls.last, 'eq-2');
        expect(openedWith.last?.id, 'eq-2');
        await tester.tap(find.text('Confirmar Fixture'));
        await tester.pumpAndSettle();
        expect(service.updatedItems, hasLength(1));
        expect(service.updatedItems.last.$1, 'eq-2');
        expect(
          service.updatedItems.last.$2.nome,
          'Equipe Bravo Subestação Editada',
        );

        // 3. Alternar para Cards e Duplicar equipe escopada ao card eq-3
        await tester.tap(find.byTooltip('Visualizar em Cards'));
        await tester.pumpAndSettle();

        Finder cardsScrollable() => find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ).first;

        final charlieCard = find.byKey(
          const ValueKey('claro-equipe-card-eq-3'),
        );
        await tester.scrollUntilVisible(
          charlieCard,
          150,
          scrollable: cardsScrollable(),
        );
        await tester.pumpAndSettle();

        final dupFinder = find.descendant(
          of: charlieCard,
          matching: find.byTooltip(
            'Duplicar "Equipe Charlie Proteção e Automação"',
          ),
        );
        await tester.ensureVisible(dupFinder);
        await tester.pumpAndSettle();
        await tester.tap(dupFinder);
        await tester.pumpAndSettle();
        expect(service.getByIdCalls.last, 'eq-3');
        expect(openedWith.last?.id, isEmpty);
        expect(
          openedWith.last?.nome,
          'Equipe Charlie Proteção e Automação (Cópia)',
        );
        expect(openedWith.last?.executores, isEmpty);
        await tester.tap(find.text('Confirmar Fixture'));
        await tester.pumpAndSettle();
        expect(service.createdItems, hasLength(2));

        // 4. Excluir equipe a partir de Cards escopada ao card eq-3 (confirmação TFModalDialog)
        await tester.scrollUntilVisible(
          charlieCard,
          150,
          scrollable: cardsScrollable(),
        );
        await tester.pumpAndSettle();

        final delFinder = find.descendant(
          of: charlieCard,
          matching: find.byTooltip(
            'Excluir "Equipe Charlie Proteção e Automação"',
          ),
        );
        await tester.ensureVisible(delFinder);
        await tester.pumpAndSettle();
        await tester.tap(delFinder);
        await tester.pumpAndSettle();
        expect(find.text('Confirmar Exclusão'), findsOneWidget);
        await tester.tap(find.widgetWithText(TFButton, 'Excluir'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(service.deletedIds, ['eq-3']);
        expect(charlieCard, findsNothing);
        expect(
          find.text('Equipe Charlie Proteção e Automação'),
          findsNothing,
        );

        // 5. Quando sem permissão de exclusão (onDelete == null), botão permanece desabilitado
        final restrictedService = _FakeEquipeService(_buildFixtureEquipes());
        await _pumpEquipeListFixture(
          tester,
          service: restrictedService,
          viewportSize: const Size(1280, 800),
          canDelete: false,
        );
        final disabledDeleteFinder = find.byTooltip(
          'Excluir "$_longTeamName"',
        );
        expect(disabledDeleteFinder, findsOneWidget);
        final iconButton = tester.widget<TFIconButton>(
          find.ancestor(
            of: disabledDeleteFinder,
            matching: find.byType(TFIconButton),
          ).first,
        );
        expect(iconButton.onPressed, isNull);
      },
    );
  });
}
