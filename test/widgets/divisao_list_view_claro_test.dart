import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/divisao.dart';
import 'package:task2026/widgets/divisao_list_view.dart';

List<Divisao> _buildDummyDivisoes() {
  return [
    Divisao(
      id: 'div-1',
      divisao:
          'Divisão de Engenharia de Manutenção Integrada e Operação de Subestações de Extra Alta Tensão',
      regionais: const [
        'Regional Metropolitana Sudeste - Operação Integrada de Alta Tensão',
        'Regional Centro-Oeste Expansão Energética',
      ],
      segmentos: const [
        'Manutenção Preventiva e Corretiva de Subestações 500kV',
        'Automação e Proteção Digital de Sistemas Elétricos',
      ],
    ),
    Divisao(
      id: 'div-2',
      divisao: 'Divisão de Transmissão Norte',
      regionais: const ['Regional Norte'],
      segmentos: const ['Linhas de Transmissão', 'Telecomunicações'],
    ),
    for (int i = 3; i <= 12; i++)
      Divisao(
        id: 'div-$i',
        divisao: 'Divisão Operacional $i',
        regionais: i.isEven
            ? const ['Regional Sul']
            : const [
                'Regional Metropolitana Sudeste - Operação Integrada de Alta Tensão',
              ],
        segmentos: const ['Operação em Tempo Real'],
      ),
  ];
}

class _DivisaoListTestHarness extends StatefulWidget {
  final List<Divisao> initialDivisoes;
  final bool initialLoading;
  final Set<String> initialSelectedRegionais;
  final Set<String> initialSelectedSegmentos;
  final String initialSearch;
  final VoidCallback? onBack;
  final VoidCallback? onCreate;
  final VoidCallback? onRefresh;
  final ValueChanged<Divisao>? onEdit;
  final ValueChanged<Divisao>? onDuplicate;
  final ValueChanged<Divisao>? onDelete;

  const _DivisaoListTestHarness({
    super.key,
    required this.initialDivisoes,
    this.initialLoading = false,
    this.initialSelectedRegionais = const {},
    this.initialSelectedSegmentos = const {},
    this.initialSearch = '',
    this.onBack,
    this.onCreate,
    this.onRefresh,
    this.onEdit,
    this.onDuplicate,
    this.onDelete,
  });

  @override
  State<_DivisaoListTestHarness> createState() =>
      _DivisaoListTestHarnessState();
}

class _DivisaoListTestHarnessState extends State<_DivisaoListTestHarness> {
  static const int _itemsPerPage = 10;

  late final TextEditingController _searchController;
  late List<Divisao> _divisoes;
  late List<Divisao> _filteredDivisoes;
  late bool _isLoading;
  bool _isTableView = true;
  late Set<String> _selectedRegionais;
  late Set<String> _selectedSegmentos;
  int _currentPage = 1;

  @override
  void initState() {
    super.initState();
    _divisoes = List<Divisao>.from(widget.initialDivisoes);
    _isLoading = widget.initialLoading;
    _selectedRegionais = Set<String>.from(widget.initialSelectedRegionais);
    _selectedSegmentos = Set<String>.from(widget.initialSelectedSegmentos);
    _searchController = TextEditingController(text: widget.initialSearch);
    _filteredDivisoes = _applyFilter(_divisoes);
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _hasActiveFilters =>
      _selectedRegionais.isNotEmpty ||
      _selectedSegmentos.isNotEmpty ||
      _searchController.text.trim().isNotEmpty;

  List<String> _getUniqueRegionais() {
    final regs = <String>{};
    for (final d in _divisoes) {
      if (d.regional.trim().isNotEmpty) regs.add(d.regional.trim());
      for (final r in d.regionais) {
        if (r.trim().isNotEmpty) regs.add(r.trim());
      }
    }
    return regs.toList()..sort();
  }

  List<String> _getUniqueSegmentos() {
    final segs = <String>{};
    for (final d in _divisoes) {
      for (final s in d.segmentos) {
        if (s.trim().isNotEmpty) segs.add(s.trim());
      }
    }
    return segs.toList()..sort();
  }

  List<Divisao> _applyFilter(List<Divisao> list) {
    final query = _searchController.text.trim().toLowerCase();

    return list.where((d) {
      if (_selectedRegionais.isNotEmpty) {
        final matchesReg = _selectedRegionais.contains(d.regional.trim()) ||
            d.regionais.any((r) => _selectedRegionais.contains(r.trim()));
        if (!matchesReg) return false;
      }

      if (_selectedSegmentos.isNotEmpty) {
        final matchesSeg =
            d.segmentos.any((s) => _selectedSegmentos.contains(s.trim()));
        if (!matchesSeg) return false;
      }

      if (query.isNotEmpty) {
        final matchDiv = d.divisao.toLowerCase().contains(query);
        final matchReg = d.regional.toLowerCase().contains(query) ||
            d.regionais.any((r) => r.toLowerCase().contains(query));
        final matchSeg = d.segmentos.any((s) => s.toLowerCase().contains(query));
        if (!matchDiv && !matchReg && !matchSeg) return false;
      }

      return true;
    }).toList();
  }

  void _onSearchChanged() {
    setState(() {
      _currentPage = 1;
      _filteredDivisoes = _applyFilter(_divisoes);
    });
  }

  void _clearAllFilters() {
    setState(() {
      _selectedRegionais.clear();
      _selectedSegmentos.clear();
      _searchController.clear();
      _currentPage = 1;
      _filteredDivisoes = _applyFilter(_divisoes);
    });
  }

  List<Divisao> get _paginatedDivisoes {
    final startIndex = (_currentPage - 1) * _itemsPerPage;
    final endIndex = startIndex + _itemsPerPage;
    return _filteredDivisoes.length > startIndex
        ? _filteredDivisoes.sublist(
            startIndex,
            endIndex > _filteredDivisoes.length
                ? _filteredDivisoes.length
                : endIndex,
          )
        : [];
  }

  int get _totalPages => (_filteredDivisoes.length / _itemsPerPage).ceil();

  @override
  Widget build(BuildContext context) {
    return DivisaoListViewPresentation(
      searchController: _searchController,
      isLoading: _isLoading,
      isTableView: _isTableView,
      hasAnyDivisoes: _divisoes.isNotEmpty,
      paginatedDivisoes: _paginatedDivisoes,
      totalFilteredCount: _filteredDivisoes.length,
      currentPage: _currentPage,
      totalPages: _totalPages,
      hasActiveFilters: _hasActiveFilters,
      selectedRegionais: _selectedRegionais,
      selectedSegmentos: _selectedSegmentos,
      availableRegionais: _getUniqueRegionais(),
      availableSegmentos: _getUniqueSegmentos(),
      onBack: widget.onBack ?? () {},
      onCreate: widget.onCreate ?? () {},
      onToggleView: () {
        setState(() {
          _isTableView = !_isTableView;
        });
      },
      onRefresh: widget.onRefresh ?? () {},
      onClearAllFilters: _clearAllFilters,
      onClearSearch: () => _searchController.clear(),
      onRegionaisChanged: (values) {
        setState(() {
          _selectedRegionais = values;
          _currentPage = 1;
          _filteredDivisoes = _applyFilter(_divisoes);
        });
      },
      onSegmentosChanged: (values) {
        setState(() {
          _selectedSegmentos = values;
          _currentPage = 1;
          _filteredDivisoes = _applyFilter(_divisoes);
        });
      },
      onEdit: widget.onEdit ?? (_) {},
      onDuplicate: widget.onDuplicate ?? (_) {},
      onDelete: widget.onDelete ?? (_) {},
      onPreviousPage:
          _currentPage > 1 ? () => setState(() => _currentPage--) : null,
      onNextPage: _currentPage < _totalPages
          ? () => setState(() => _currentPage++)
          : null,
    );
  }
}

Future<void> _pumpDivisaoList(
  WidgetTester tester, {
  required Size viewport,
  required double textScale,
  required Widget child,
  ThemeData? theme,
  bool settle = true,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? TaskFlowTheme.light(),
      builder: (context, innerChild) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: innerChild!,
      ),
      home: child,
    ),
  );

  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

Finder _verticalScrollableFinder() {
  return find
      .byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      )
      .first;
}

void main() {
  group('UI-CONF-002.02L — Lista de Divisões (Tema Claro)', () {
    testWidgets(
      '320x640 / 200%: preserva espaço da busca após filtros, sem rótulos cortados, overflow ou ações inacessíveis',
      (tester) async {
        final divisoes = _buildDummyDivisoes();
        var createCount = 0;
        var refreshCount = 0;
        Divisao? edited;
        Divisao? duplicated;
        Divisao? deleted;

        await _pumpDivisaoList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          child: _DivisaoListTestHarness(
            initialDivisoes: divisoes,
            initialSelectedRegionais: const {
              'Regional Metropolitana Sudeste - Operação Integrada de Alta Tensão',
            },
            onCreate: () => createCount++,
            onRefresh: () => refreshCount++,
            onEdit: (d) => edited = d,
            onDuplicate: (d) => duplicated = d,
            onDelete: (d) => deleted = d,
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Cadastro de Divisões'), findsOneWidget);
        expect(
          find.text(
            'Gerenciamento operacional de divisões, regionais e segmentos',
          ),
          findsOneWidget,
        );

        // Ações secundárias do cabeçalho compacto ficam lado a lado com alvos 40x40 independentes
        final toggleViewFinder = find.byTooltip('Visualizar em Lista');
        final refreshFinder = find.byTooltip('Recarregar divisões');
        final toggleRect = tester.getRect(toggleViewFinder);
        final refreshRect = tester.getRect(refreshFinder);
        expect(toggleRect.width, greaterThanOrEqualTo(40.0));
        expect(toggleRect.height, greaterThanOrEqualTo(40.0));
        expect(refreshRect.width, greaterThanOrEqualTo(40.0));
        expect(refreshRect.height, greaterThanOrEqualTo(40.0));
        expect(toggleRect.center.dy, closeTo(refreshRect.center.dy, 0.5));
        expect(toggleRect.right, lessThanOrEqualTo(refreshRect.left));
        expect(refreshRect.right, lessThanOrEqualTo(320.0));
        expect(toggleRect.overlaps(refreshRect), isFalse);

        await tester.ensureVisible(refreshFinder);
        await tester.pumpAndSettle();
        await tester.tap(refreshFinder);
        await tester.pumpAndSettle();
        expect(refreshCount, 1);

        await tester.ensureVisible(toggleViewFinder);
        await tester.pumpAndSettle();
        await tester.tap(toggleViewFinder);
        await tester.pumpAndSettle();
        expect(find.byTooltip('Visualizar em Tabela'), findsOneWidget);
        expect(refreshCount, 1);

        // Botões principais no tema Claro aceitam quebra de linha sem reticências
        final createButton = tester.widget<TFButton>(
          find.widgetWithText(TFButton, 'Nova Divisão'),
        );
        expect(createButton.allowMultiline, isTrue);

        final clearFiltersFinder =
            find.widgetWithText(TFButton, 'Limpar Filtros');
        expect(clearFiltersFinder, findsOneWidget);
        expect(tester.widget<TFButton>(clearFiltersFinder).allowMultiline, isTrue);

        // Campo de busca mantém largura cheia mesmo com filtro aplicado
        final searchFieldFinder = find.byType(TextFormField);
        final searchRect = tester.getRect(searchFieldFinder);
        final clearRect = tester.getRect(clearFiltersFinder);
        expect(searchRect.width, greaterThanOrEqualTo(260.0));
        expect(searchRect.right, lessThanOrEqualTo(320.0));
        expect(clearRect.top, greaterThanOrEqualTo(searchRect.bottom));
        expect(clearRect.right, lessThanOrEqualTo(320.0));

        // Filtros permanecem dentro da viewport sem corte horizontal
        final regionalRect = tester.getRect(find.text('Regional'));
        final segmentoRect = tester.getRect(find.text('Segmento'));
        expect(regionalRect.left, greaterThanOrEqualTo(0.0));
        expect(regionalRect.right, lessThanOrEqualTo(320.0));
        expect(segmentoRect.left, greaterThanOrEqualTo(0.0));
        expect(segmentoRect.right, lessThanOrEqualTo(320.0));

        // Ação Nova Divisão acessível no topo
        final novaDivisaoFinder = find.widgetWithText(TFButton, 'Nova Divisão');
        await tester.ensureVisible(novaDivisaoFinder);
        await tester.pumpAndSettle();
        await tester.tap(novaDivisaoFinder);
        await tester.pumpAndSettle();
        expect(createCount, 1);

        // Digitar na busca funciona normalmente após filtros ativos
        await tester.ensureVisible(searchFieldFinder);
        await tester.pumpAndSettle();
        await tester.enterText(searchFieldFinder, 'Subestações');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Limpar Filtros restaura todos os 12 itens e habilita paginação
        await tester.ensureVisible(clearFiltersFinder);
        await tester.pumpAndSettle();
        await tester.tap(clearFiltersFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(clearFiltersFinder, findsNothing);

        // Dados longos e ações do primeiro card dentro da largura de 320px
        final longTitleFinder = find.textContaining('Extra Alta Tensão');
        await tester.scrollUntilVisible(
          longTitleFinder,
          200.0,
          scrollable: _verticalScrollableFinder(),
        );
        await tester.pumpAndSettle();
        expect(tester.getRect(longTitleFinder).right, lessThanOrEqualTo(320.0));

        final longBadgeFinder = find.textContaining(
          'Manutenção Preventiva e Corretiva de Subestações 500kV',
        );
        await tester.scrollUntilVisible(
          longBadgeFinder,
          200.0,
          scrollable: _verticalScrollableFinder(),
        );
        await tester.pumpAndSettle();
        expect(tester.getRect(longBadgeFinder).right, lessThanOrEqualTo(320.0));

        final editCardFinder = find.widgetWithText(TFButton, 'Editar').first;
        await tester.scrollUntilVisible(
          editCardFinder,
          200.0,
          scrollable: _verticalScrollableFinder(),
        );
        await tester.ensureVisible(editCardFinder);
        await tester.pumpAndSettle();
        expect(tester.getRect(editCardFinder).right, lessThanOrEqualTo(320.0));
        await tester.tap(editCardFinder);
        await tester.pumpAndSettle();
        expect(edited?.id, 'div-1');

        final duplicateFinder = find.byTooltip('Duplicar').first;
        await tester.ensureVisible(duplicateFinder);
        await tester.tap(duplicateFinder);
        await tester.pumpAndSettle();
        expect(duplicated?.id, 'div-1');

        final deleteFinder = find.byTooltip('Excluir').first;
        await tester.ensureVisible(deleteFinder);
        await tester.tap(deleteFinder);
        await tester.pumpAndSettle();
        expect(deleted?.id, 'div-1');

        // Paginação acessível via rolagem sem overflow
        final nextPageFinder = find.widgetWithText(TFButton, 'Próximo');
        await tester.scrollUntilVisible(
          nextPageFinder,
          300.0,
          scrollable: _verticalScrollableFinder(),
        );
        await tester.ensureVisible(nextPageFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Mostrando 10 de 12 divisões'), findsOneWidget);
        expect(tester.getRect(nextPageFinder).right, lessThanOrEqualTo(320.0));

        await tester.tap(nextPageFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Mostrando 2 de 12 divisões'), findsOneWidget);
      },
    );

    testWidgets(
      '390x844 / 160%: busca com largura ampla após filtros, filtros visíveis, cards longos e paginação',
      (tester) async {
        final divisoes = _buildDummyDivisoes();

        await _pumpDivisaoList(
          tester,
          viewport: const Size(390, 844),
          textScale: 1.6,
          child: _DivisaoListTestHarness(
            initialDivisoes: divisoes,
            initialSelectedRegionais: const {
              'Regional Metropolitana Sudeste - Operação Integrada de Alta Tensão',
              'Regional Sul',
            },
            initialSelectedSegmentos: const {
              'Manutenção Preventiva e Corretiva de Subestações 500kV',
              'Operação em Tempo Real',
            },
          ),
        );

        expect(tester.takeException(), isNull);

        final searchRect = tester.getRect(find.byType(TextFormField));
        final clearRect =
            tester.getRect(find.widgetWithText(TFButton, 'Limpar Filtros'));
        expect(searchRect.width, greaterThanOrEqualTo(340.0));
        expect(clearRect.top, greaterThanOrEqualTo(searchRect.bottom));

        // Filtros empilhados ocupam largura útil completa sem corte horizontal
        final regionalRect = tester.getRect(find.text('Regional'));
        final segmentoRect = tester.getRect(find.text('Segmento'));
        expect(regionalRect.right, lessThanOrEqualTo(390.0));
        expect(segmentoRect.right, lessThanOrEqualTo(390.0));
        expect(find.text('2 selecionados'), findsNWidgets(2));

        // Paginação funciona e cabe dentro de 390px
        final nextPageFinder = find.widgetWithText(TFButton, 'Próximo');
        await tester.scrollUntilVisible(
          nextPageFinder,
          300.0,
          scrollable: _verticalScrollableFinder(),
        );
        await tester.ensureVisible(nextPageFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(tester.getRect(nextPageFinder).right, lessThanOrEqualTo(390.0));

        await tester.tap(nextPageFinder);
        await tester.pumpAndSettle();
        expect(find.text('2'), findsWidgets);

        final prevPageFinder = find.widgetWithText(TFButton, 'Anterior');
        await tester.ensureVisible(prevPageFinder);
        await tester.tap(prevPageFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '768x1024 / 160%: tabela com 4 colunas visíveis, busca após filtros, dados longos e alternância para cards',
      (tester) async {
        final divisoes = _buildDummyDivisoes();
        Divisao? edited;

        await _pumpDivisaoList(
          tester,
          viewport: const Size(768, 1024),
          textScale: 1.6,
          child: _DivisaoListTestHarness(
            initialDivisoes: divisoes,
            initialSelectedRegionais: const {
              'Regional Metropolitana Sudeste - Operação Integrada de Alta Tensão',
              'Regional Sul',
            },
            onEdit: (d) => edited = d,
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(TFDataTable<Divisao>), findsOneWidget);

        // Busca mantém espaço confortável mesmo com Limpar Filtros ativo
        final searchRect = tester.getRect(find.byType(TextFormField));
        expect(searchRect.width, greaterThanOrEqualTo(350.0));

        // Cabeçalhos da tabela cabem dentro dos 768px sem corte lateral
        for (final header in ['Divisão', 'Regionais', 'Segmentos', 'Ações']) {
          final rect = tester.getRect(find.text(header));
          expect(rect.left, greaterThanOrEqualTo(0.0));
          expect(rect.right, lessThanOrEqualTo(768.0));
        }

        // Ações da linha da tabela estão acessíveis dentro da largura
        final editActionFinder = find.byTooltip('Editar divisão').first;
        expect(
          tester.getRect(editActionFinder).right,
          lessThanOrEqualTo(768.0),
        );
        await tester.ensureVisible(editActionFinder);
        await tester.tap(editActionFinder);
        await tester.pumpAndSettle();
        expect(edited?.id, 'div-1');

        // Alternância para cards e retorno para tabela preservados
        final listToggleFinder = find.byTooltip('Visualizar em Lista');
        await tester.scrollUntilVisible(
          listToggleFinder,
          -300.0,
          scrollable: _verticalScrollableFinder(),
        );
        await tester.ensureVisible(listToggleFinder);
        await tester.pumpAndSettle();
        final listToggleRect = tester.getRect(listToggleFinder);
        expect(listToggleRect.left, greaterThanOrEqualTo(0.0));
        expect(listToggleRect.right, lessThanOrEqualTo(768.0));
        expect(listToggleRect.top, greaterThanOrEqualTo(0.0));
        expect(listToggleRect.bottom, lessThanOrEqualTo(1024.0));
        await tester.tap(listToggleFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(TFDataTable<Divisao>), findsNothing);
        expect(find.byType(TFCard), findsWidgets);

        final tableToggleFinder = find.byTooltip('Visualizar em Tabela');
        await tester.scrollUntilVisible(
          tableToggleFinder,
          -300.0,
          scrollable: _verticalScrollableFinder(),
        );
        await tester.ensureVisible(tableToggleFinder);
        await tester.pumpAndSettle();
        final tableToggleRect = tester.getRect(tableToggleFinder);
        expect(tableToggleRect.left, greaterThanOrEqualTo(0.0));
        expect(tableToggleRect.right, lessThanOrEqualTo(768.0));
        expect(tableToggleRect.top, greaterThanOrEqualTo(0.0));
        expect(tableToggleRect.bottom, lessThanOrEqualTo(1024.0));
        await tester.tap(tableToggleFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(TFDataTable<Divisao>), findsOneWidget);
      },
    );

    testWidgets(
      'Desktop 1280x800 / 100%: preserva TFPageHeader, tabela, filtros, ações e paginação',
      (tester) async {
        final divisoes = _buildDummyDivisoes();
        var backTapped = false;
        var refreshTapped = false;
        Divisao? deleted;

        await _pumpDivisaoList(
          tester,
          viewport: const Size(1280, 800),
          textScale: 1.0,
          child: _DivisaoListTestHarness(
            initialDivisoes: divisoes,
            initialSearch: 'Divisão',
            onBack: () => backTapped = true,
            onRefresh: () => refreshTapped = true,
            onDelete: (d) => deleted = d,
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(TFPageHeader), findsOneWidget);
        expect(find.byType(TFDataTable<Divisao>), findsOneWidget);

        // Busca e Limpar Filtros na mesma linha com ampla área de digitação
        final searchRect = tester.getRect(find.byType(TextFormField));
        final clearRect =
            tester.getRect(find.widgetWithText(TFButton, 'Limpar Filtros'));
        expect(searchRect.width, greaterThanOrEqualTo(800.0));
        expect(clearRect.left, greaterThan(searchRect.right));

        // Callbacks de cabeçalho e linha preservados
        await tester.tap(find.byTooltip('Voltar'));
        await tester.tap(find.byTooltip('Recarregar divisões'));
        await tester.tap(find.byTooltip('Excluir divisão').first);
        await tester.pumpAndSettle();
        expect(backTapped, isTrue);
        expect(refreshTapped, isTrue);
        expect(deleted?.id, 'div-1');

        // Paginação visível e funcional
        expect(find.text('Mostrando 10 de 12 divisões'), findsOneWidget);
        await tester.tap(find.widgetWithText(TFButton, 'Próximo'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Mostrando 2 de 12 divisões'), findsOneWidget);
      },
    );

    testWidgets(
      'Estados de carregamento e vazio no Tema Claro em 320x640 / 200%',
      (tester) async {
        await _pumpDivisaoList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          settle: false,
          child: const _DivisaoListTestHarness(
            key: ValueKey('loading'),
            initialDivisoes: [],
            initialLoading: true,
          ),
        );

        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(
          find.text('Carregando divisões...'),
          200.0,
          scrollable: _verticalScrollableFinder(),
        );
        expect(find.text('Carregando divisões...'), findsOneWidget);

        var createdFirst = false;
        await _pumpDivisaoList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          child: _DivisaoListTestHarness(
            key: const ValueKey('empty-catalog'),
            initialDivisoes: const [],
            onCreate: () => createdFirst = true,
          ),
        );

        expect(tester.takeException(), isNull);
        final createFirstFinder =
            find.widgetWithText(TFButton, 'Cadastrar Primeira Divisão');
        await tester.scrollUntilVisible(
          createFirstFinder,
          200.0,
          scrollable: _verticalScrollableFinder(),
        );
        await tester.ensureVisible(createFirstFinder);
        await tester.pumpAndSettle();
        expect(
          tester.widget<TFButton>(createFirstFinder).allowMultiline,
          isTrue,
        );
        expect(tester.getRect(createFirstFinder).right, lessThanOrEqualTo(320.0));
        await tester.tap(createFirstFinder);
        await tester.pumpAndSettle();
        expect(createdFirst, isTrue);

        await _pumpDivisaoList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          child: _DivisaoListTestHarness(
            key: const ValueKey('empty-filtered'),
            initialDivisoes: _buildDummyDivisoes(),
            initialSearch: 'termo-inexistente-xyz',
          ),
        );

        expect(tester.takeException(), isNull);
        final clearSearchFinder = find.widgetWithText(TFButton, 'Limpar Busca');
        await tester.scrollUntilVisible(
          clearSearchFinder,
          200.0,
          scrollable: _verticalScrollableFinder(),
        );
        await tester.ensureVisible(clearSearchFinder);
        await tester.pumpAndSettle();
        await tester.tap(clearSearchFinder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Nenhuma divisão encontrada'), findsNothing);
        expect(find.textContaining('Extra Alta Tensão'), findsOneWidget);
      },
    );

    testWidgets(
      'Temas Dark e AXIA mantêm apresentação legada inalterada',
      (tester) async {
        final simpleDivisoes = [
          Divisao(
            id: 'div-a',
            divisao: 'Divisão Alpha',
            regionais: const ['Regional A'],
            segmentos: const ['Segmento A'],
          ),
        ];

        final themes = <String, ThemeData>{
          'dark': TaskFlowTheme.dark(),
          'axia': TaskFlowTheme.axia(),
        };

        for (final entry in themes.entries) {
          await _pumpDivisaoList(
            tester,
            viewport: const Size(1280, 800),
            textScale: 1.0,
            theme: entry.value,
            child: _DivisaoListTestHarness(
              key: ValueKey('legacy-${entry.key}'),
              initialDivisoes: simpleDivisoes,
            ),
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(TFStatusBadge), findsNWidgets(2));
        }
      },
    );
  });
}
