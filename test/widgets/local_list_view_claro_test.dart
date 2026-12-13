import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/local.dart';
import 'package:task2026/widgets/local_list_view.dart';

const _longRegional =
    'Regional Metropolitana Sudeste — Operação Integrada de Alta Tensão';
const _longDivisao = 'Divisão de Engenharia e Manutenção de Subestações';
const _longSegmento = 'Manutenção Preventiva e Corretiva 500kV';

List<Local> _buildFictionalLocais() {
  return [
    Local(
      id: 'loc-1',
      local:
          'Subestação Integrada Metropolitana de Extra Alta Tensão 500kV — Pátio Principal de Manobra',
      descricao:
          'Instalação operacional estratégica para seccionamento, proteção digital e manutenção de transformadores de potência em regime contínuo',
      localInstalacaoSap:
          'BR-SE-500KV-SUBESTACAO-INTEGRADA-PATIO-PRINCIPAL-001',
      paraTodaRegional: true,
      paraTodaDivisao: false,
      regional: _longRegional,
      divisao: _longDivisao,
      segmento: _longSegmento,
    ),
    Local(
      id: 'loc-2',
      local: 'Subestação Norte Amazônia',
      descricao: 'Unidade de transmissão interligada em 230kV',
      localInstalacaoSap: 'BR-NO-230KV-002',
      paraTodaRegional: false,
      paraTodaDivisao: true,
      regional: 'Regional Norte',
      divisao: 'Divisão Transmissão Norte',
      segmento: 'Linhas de Transmissão',
    ),
    Local(
      id: 'loc-3',
      local: 'Posto Operacional Sul',
      descricao: null,
      localInstalacaoSap: null,
      regional: 'Regional Sul',
      divisao: '',
      segmento: '',
    ),
    Local(
      id: 'loc-4',
      local: 'Depósito Auxiliar Sem Vínculo',
      descricao: '',
      localInstalacaoSap: '',
      regional: '',
      divisao: '',
      segmento: '',
    ),
    Local(
      id: 'loc-5',
      local: 'Estação Conversora Centro-Oeste',
      descricao: 'Conversão e compensação reativa de longa distância',
      localInstalacaoSap: 'BR-CO-500KV-005',
      regional: 'Regional Centro-Oeste',
      divisao: 'Divisão Planalto',
      segmento: 'Automação e Proteção',
    ),
    Local(
      id: 'loc-6',
      local: 'Base de Manutenção Litoral Nordeste',
      descricao: 'Apoio logístico para equipes de linha viva',
      localInstalacaoSap: 'BR-NE-138KV-006',
      regional: 'Regional Nordeste',
      divisao: 'Divisão Litoral',
      segmento: 'Operação em Tempo Real',
    ),
  ];
}

class _LocalListClaroHarness extends StatefulWidget {
  final List<Local> initialLocais;
  final bool initialLoading;
  final Set<String> initialSelectedRegionais;
  final Set<String> initialSelectedDivisoes;
  final Set<String> initialSelectedSegmentos;
  final String initialSearch;
  final VoidCallback? onBack;
  final VoidCallback? onCreate;
  final VoidCallback? onRefresh;
  final ValueChanged<Local>? onEdit;
  final ValueChanged<Local>? onDuplicate;
  final ValueChanged<Local>? onDelete;

  const _LocalListClaroHarness({
    super.key,
    required this.initialLocais,
    this.initialLoading = false,
    this.initialSelectedRegionais = const {},
    this.initialSelectedDivisoes = const {},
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
  State<_LocalListClaroHarness> createState() => _LocalListClaroHarnessState();
}

class _LocalListClaroHarnessState extends State<_LocalListClaroHarness> {
  late final TextEditingController _searchController;
  late List<Local> _locais;
  late List<Local> _filteredLocais;
  late bool _isLoading;
  bool _isTableView = true;
  late Set<String> _selectedRegionais;
  late Set<String> _selectedDivisoes;
  late Set<String> _selectedSegmentos;

  @override
  void initState() {
    super.initState();
    _locais = List<Local>.from(widget.initialLocais);
    _isLoading = widget.initialLoading;
    _selectedRegionais = Set<String>.from(widget.initialSelectedRegionais);
    _selectedDivisoes = Set<String>.from(widget.initialSelectedDivisoes);
    _selectedSegmentos = Set<String>.from(widget.initialSelectedSegmentos);
    _searchController = TextEditingController(text: widget.initialSearch);
    _filteredLocais = _applyFilter(_locais);
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  bool get _hasActiveFilters =>
      _selectedRegionais.isNotEmpty ||
      _selectedDivisoes.isNotEmpty ||
      _selectedSegmentos.isNotEmpty ||
      _searchController.text.trim().isNotEmpty;

  List<Local> _applyFilter(List<Local> source) {
    final query = _searchController.text;
    return source
        .where(
          (l) => LocalListViewPresentation.matchesLocal(
            local: l,
            rawQuery: query,
            selectedRegionais: _selectedRegionais,
            selectedDivisoes: _selectedDivisoes,
            selectedSegmentos: _selectedSegmentos,
          ),
        )
        .toList();
  }

  void _onSearchChanged() {
    setState(() {
      _filteredLocais = _applyFilter(_locais);
    });
  }

  void _clearAllFilters() {
    _selectedRegionais.clear();
    _selectedDivisoes.clear();
    _selectedSegmentos.clear();
    if (_searchController.text.isNotEmpty) {
      _searchController.clear();
    }
    setState(() {
      _filteredLocais = _applyFilter(_locais);
    });
  }

  @override
  Widget build(BuildContext context) {
    return LocalListViewPresentation(
      searchController: _searchController,
      isLoading: _isLoading,
      isTableView: _isTableView,
      hasAnyLocais: _locais.isNotEmpty,
      filteredLocais: _filteredLocais,
      hasActiveFilters: _hasActiveFilters,
      selectedRegionais: _selectedRegionais,
      selectedDivisoes: _selectedDivisoes,
      selectedSegmentos: _selectedSegmentos,
      availableRegionais: LocalListViewPresentation.uniqueRegionais(_locais),
      availableDivisoes: LocalListViewPresentation.uniqueDivisoes(_locais),
      availableSegmentos: LocalListViewPresentation.uniqueSegmentos(_locais),
      onBack: widget.onBack ?? () {},
      onCreate: widget.onCreate ?? () {},
      onToggleView: () => setState(() => _isTableView = !_isTableView),
      onRefresh: widget.onRefresh ?? () {},
      onClearAllFilters: _clearAllFilters,
      onClearSearch: () => _searchController.clear(),
      onRegionaisChanged: (values) {
        setState(() {
          _selectedRegionais = values;
          _filteredLocais = _applyFilter(_locais);
        });
      },
      onDivisoesChanged: (values) {
        setState(() {
          _selectedDivisoes = values;
          _filteredLocais = _applyFilter(_locais);
        });
      },
      onSegmentosChanged: (values) {
        setState(() {
          _selectedSegmentos = values;
          _filteredLocais = _applyFilter(_locais);
        });
      },
      onEdit: widget.onEdit ?? (_) {},
      onDuplicate: widget.onDuplicate ?? (_) {},
      onDelete: widget.onDelete ?? (_) {},
    );
  }
}

Future<void> _pumpLocalList(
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

Finder _verticalPageScrollable() {
  return find
      .descendant(
        of: find.byType(CustomScrollView),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              (widget.axisDirection == AxisDirection.down ||
                  widget.axisDirection == AxisDirection.up),
        ),
      )
      .first;
}

Future<void> _scrollPageToTop(WidgetTester tester) async {
  final scrollableState =
      tester.state<ScrollableState>(_verticalPageScrollable());
  if (scrollableState.position.pixels != 0.0) {
    scrollableState.position.jumpTo(0.0);
    await tester.pumpAndSettle();
  }
}

Future<void> _revealInVerticalPage(
  WidgetTester tester,
  Finder finder, {
  double delta = 200.0,
  bool settle = true,
}) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      delta,
      scrollable: _verticalPageScrollable(),
    );
  }
  await Scrollable.ensureVisible(
    tester.element(finder),
    alignment: 0.55,
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

Future<void> _tapInVerticalPage(
  WidgetTester tester,
  Finder finder, {
  double delta = 200.0,
}) async {
  await _revealInVerticalPage(
    tester,
    finder,
    delta: delta,
  );
  expect(finder.hitTestable(), findsOneWidget);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void _expectWithinHorizontalViewport(
  WidgetTester tester,
  Finder finder,
  double viewportWidth,
) {
  final rect = tester.getRect(finder);
  expect(rect.left, greaterThanOrEqualTo(0.0));
  expect(rect.right, lessThanOrEqualTo(viewportWidth + 0.5));
}

void main() {
  group('UI-CONF-002.03L — Lista de Locais (Tema Claro)', () {
    testWidgets(
      '320x640 / 200%: busca não comprime na filtragem, destrava conteúdo, preserva textos longos e ações',
      (tester) async {
        final locais = _buildFictionalLocais();
        var createCount = 0;
        var backCount = 0;
        var refreshCount = 0;
        Local? edited;
        Local? duplicated;
        Local? deleted;

        await _pumpLocalList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          child: _LocalListClaroHarness(
            initialLocais: locais,
            onBack: () => backCount++,
            onCreate: () => createCount++,
            onRefresh: () => refreshCount++,
            onEdit: (l) => edited = l,
            onDuplicate: (l) => duplicated = l,
            onDelete: (l) => deleted = l,
          ),
        );

        expect(tester.takeException(), isNull);

        // Valida Tema Claro ativo
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, TFSemanticColors.light().background);

        // Cabeçalho e ações principais sem corte horizontal
        expect(find.text('Cadastro de Locais'), findsOneWidget);
        expect(
          find.text(
            'Locais físicos, subestações e instalações operacionais integradas',
          ),
          findsOneWidget,
        );
        _expectWithinHorizontalViewport(
          tester,
          find.text('Cadastro de Locais'),
          320.0,
        );

        final toggleViewFinder = find.byTooltip('Visualizar em Lista');
        final refreshFinder = find.byTooltip('Recarregar locais');
        final toggleRect = tester.getRect(toggleViewFinder);
        final refreshRect = tester.getRect(refreshFinder);
        expect(toggleRect.size, const Size(40.0, 40.0));
        expect(refreshRect.size, const Size(40.0, 40.0));
        expect((toggleRect.top - refreshRect.top).abs(), lessThanOrEqualTo(1.0));
        expect(refreshRect.left, greaterThanOrEqualTo(toggleRect.right));
        _expectWithinHorizontalViewport(tester, toggleViewFinder, 320.0);
        _expectWithinHorizontalViewport(tester, refreshFinder, 320.0);

        final createFinder = find.widgetWithText(TFButton, 'Novo Local');
        expect(tester.widget<TFButton>(createFinder).allowMultiline, isTrue);
        _expectWithinHorizontalViewport(tester, createFinder, 320.0);

        await _tapInVerticalPage(tester, find.byTooltip('Voltar'));
        await _tapInVerticalPage(tester, refreshFinder);
        await _tapInVerticalPage(tester, createFinder);
        expect(backCount, 1);
        expect(refreshCount, 1);
        expect(createCount, 1);

        // Mede largura da busca antes da filtragem
        final searchFieldFinder = find.byType(TextFormField);
        await _revealInVerticalPage(tester, searchFieldFinder);
        expect(searchFieldFinder.hitTestable(), findsOneWidget);
        final searchWidthBefore = tester.getRect(searchFieldFinder).width;
        final editableWidthBefore =
            tester.getSize(find.byType(EditableText)).width;
        expect(searchWidthBefore, greaterThanOrEqualTo(260.0));
        expect(editableWidthBefore, greaterThanOrEqualTo(200.0));

        // Filtra por termo normalizado e confirma que a busca não comprime
        await tester.enterText(searchFieldFinder, 'Subestacao 500kv');
        await tester.pumpAndSettle();

        final searchRectAfter = tester.getRect(searchFieldFinder);
        final editableWidthAfter =
            tester.getSize(find.byType(EditableText)).width;
        expect(
          searchRectAfter.width,
          greaterThanOrEqualTo(searchWidthBefore - 1.0),
        );
        expect(
          editableWidthAfter,
          greaterThanOrEqualTo(editableWidthBefore - 1.0),
        );
        _expectWithinHorizontalViewport(tester, searchFieldFinder, 320.0);

        final clearFiltersFinder =
            find.widgetWithText(TFButton, 'Limpar Filtros');
        expect(clearFiltersFinder, findsOneWidget);
        expect(
          tester.widget<TFButton>(clearFiltersFinder).allowMultiline,
          isTrue,
        );
        final clearRect = tester.getRect(clearFiltersFinder);
        expect(clearRect.top, greaterThanOrEqualTo(searchRectAfter.bottom));
        _expectWithinHorizontalViewport(tester, clearFiltersFinder, 320.0);

        // Todos os 3 filtros dentro da largura de 320px sem corte horizontal
        for (final label in ['Regional', 'Divisão', 'Segmento']) {
          final filterFinder = find.text(label);
          await _revealInVerticalPage(tester, filterFinder);
          _expectWithinHorizontalViewport(tester, filterFinder, 320.0);
        }

        // Acesso destravado ao conteúdo: card com textos longos e código SAP longo
        final longTitleFinder = find.text(locais.first.local);
        await _revealInVerticalPage(tester, longTitleFinder);
        expect(longTitleFinder, findsOneWidget);
        _expectWithinHorizontalViewport(tester, longTitleFinder, 320.0);

        final longSapFinder = find.text(locais.first.localInstalacaoSap!);
        await _revealInVerticalPage(tester, longSapFinder);
        _expectWithinHorizontalViewport(tester, longSapFinder, 320.0);

        final longDescFinder = find.text(locais.first.descricao!);
        await _revealInVerticalPage(tester, longDescFinder);
        _expectWithinHorizontalViewport(tester, longDescFinder, 320.0);

        final longAssocFinder = find.text(locais.first.associacoesDescricao);
        await _revealInVerticalPage(tester, longAssocFinder);
        _expectWithinHorizontalViewport(tester, longAssocFinder, 320.0);

        // Ações do card alcançáveis e funcionais dentro de 320px
        final editCardFinder = find.widgetWithText(TFButton, 'Editar').first;
        await _revealInVerticalPage(tester, editCardFinder);
        _expectWithinHorizontalViewport(tester, editCardFinder, 320.0);
        expect(editCardFinder.hitTestable(), findsOneWidget);
        await tester.tap(editCardFinder);
        await tester.pumpAndSettle();
        expect(edited?.id, 'loc-1');

        final duplicateFinder = find.byTooltip('Duplicar').first;
        await _revealInVerticalPage(tester, duplicateFinder);
        _expectWithinHorizontalViewport(tester, duplicateFinder, 320.0);
        expect(duplicateFinder.hitTestable(), findsOneWidget);
        await tester.tap(duplicateFinder);
        await tester.pumpAndSettle();
        expect(duplicated?.id, 'loc-1');

        final deleteFinder = find.byTooltip('Excluir').first;
        await _revealInVerticalPage(tester, deleteFinder);
        _expectWithinHorizontalViewport(tester, deleteFinder, 320.0);
        expect(deleteFinder.hitTestable(), findsOneWidget);
        await tester.tap(deleteFinder);
        await tester.pumpAndSettle();
        expect(deleted?.id, 'loc-1');

        // Retorna ao topo com scroll reverso determinístico e limpa filtros
        await _tapInVerticalPage(
          tester,
          clearFiltersFinder,
          delta: -240.0,
        );
        expect(clearFiltersFinder, findsNothing);

        final restoredItemFinder = find.text('Subestação Norte Amazônia');
        await _revealInVerticalPage(tester, restoredItemFinder, delta: 240.0);
        expect(restoredItemFinder, findsOneWidget);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '390x844 / 160%: busca mantém largura total com filtros ativos, 3 filtros visíveis e cards legíveis',
      (tester) async {
        final locais = _buildFictionalLocais();
        Local? edited;

        await _pumpLocalList(
          tester,
          viewport: const Size(390, 844),
          textScale: 1.6,
          child: _LocalListClaroHarness(
            initialLocais: locais,
            initialSelectedRegionais: const {_longRegional, 'Regional Norte'},
            initialSelectedDivisoes: const {
              _longDivisao,
              'Divisão Transmissão Norte',
            },
            initialSelectedSegmentos: const {
              _longSegmento,
              'Linhas de Transmissão',
            },
            onEdit: (l) => edited = l,
          ),
        );

        expect(tester.takeException(), isNull);

        // Busca mantém largura útil cheia e Limpar Filtros empilha abaixo
        final searchFieldFinder = find.byType(TextFormField);
        final clearFiltersFinder =
            find.widgetWithText(TFButton, 'Limpar Filtros');
        final searchRect = tester.getRect(searchFieldFinder);
        final clearRect = tester.getRect(clearFiltersFinder);
        expect(searchRect.width, greaterThanOrEqualTo(340.0));
        expect(clearRect.top, greaterThanOrEqualTo(searchRect.bottom));
        _expectWithinHorizontalViewport(tester, searchFieldFinder, 390.0);
        _expectWithinHorizontalViewport(tester, clearFiltersFinder, 390.0);

        // Os 3 filtros multiescolha ficam dentro da largura de 390px
        for (final label in ['Regional', 'Divisão', 'Segmento']) {
          final filterFinder = find.text(label);
          await _revealInVerticalPage(tester, filterFinder);
          _expectWithinHorizontalViewport(tester, filterFinder, 390.0);
        }
        expect(find.text('2 selecionados'), findsNWidgets(3));

        // Digitar busca mantém largura inalterada e filtra sem pontuações do código SAP
        await _revealInVerticalPage(tester, searchFieldFinder, delta: -200.0);
        expect(searchFieldFinder.hitTestable(), findsOneWidget);
        await tester.enterText(searchFieldFinder, 'BRNO230KV002');
        await tester.pumpAndSettle();
        expect(
          tester.getRect(searchFieldFinder).width,
          greaterThanOrEqualTo(searchRect.width - 1.0),
        );

        final norteFinder = find.text('Subestação Norte Amazônia');
        await _revealInVerticalPage(tester, norteFinder);
        expect(norteFinder, findsOneWidget);

        final editBtn = find.widgetWithText(TFButton, 'Editar').first;
        await _tapInVerticalPage(tester, editBtn);
        expect(edited?.id, 'loc-2');

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '768x1024 / 160%: tabela preserva 5 colunas, busca não comprime na filtragem, ações acessíveis e alternância lista/tabela',
      (tester) async {
        final locais = _buildFictionalLocais();
        Local? edited;
        Local? duplicated;
        Local? deleted;

        await _pumpLocalList(
          tester,
          viewport: const Size(768, 1024),
          textScale: 1.6,
          child: _LocalListClaroHarness(
            initialLocais: locais,
            initialSelectedRegionais: const {_longRegional, 'Regional Norte'},
            onEdit: (l) => edited = l,
            onDuplicate: (l) => duplicated = l,
            onDelete: (l) => deleted = l,
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(TFDataTable<Local>), findsOneWidget);

        // Busca mantém largura cheia sem ser comprimida por Limpar Filtros em 768/160%
        final searchFieldFinder = find.byType(TextFormField);
        final clearFiltersFinder =
            find.widgetWithText(TFButton, 'Limpar Filtros');
        final searchRect = tester.getRect(searchFieldFinder);
        final clearRect = tester.getRect(clearFiltersFinder);
        expect(searchRect.width, greaterThanOrEqualTo(680.0));
        expect(clearRect.top, greaterThanOrEqualTo(searchRect.bottom));

        // 3 filtros dentro de 768px sem corte lateral
        for (final label in ['Regional', 'Divisão', 'Segmento']) {
          final filterFinder = find.text(label);
          await _revealInVerticalPage(tester, filterFinder);
          _expectWithinHorizontalViewport(tester, filterFinder, 768.0);
        }

        // Todos os 5 cabeçalhos de coluna preservados e dentro de 768px
        for (final header in [
          'Local',
          'Descrição',
          'Instalação SAP',
          'Associações',
          'Ações',
        ]) {
          final headerFinder = find.text(header);
          await _revealInVerticalPage(tester, headerFinder);
          expect(headerFinder, findsOneWidget);
          _expectWithinHorizontalViewport(tester, headerFinder, 768.0);
        }

        // Ações da tabela dentro de 768px e acionáveis
        final editAction = find.byTooltip('Editar local').first;
        await _revealInVerticalPage(tester, editAction);
        _expectWithinHorizontalViewport(tester, editAction, 768.0);
        expect(editAction.hitTestable(), findsOneWidget);
        await tester.tap(editAction);
        await tester.pumpAndSettle();
        expect(edited?.id, 'loc-1');

        final dupAction = find.byTooltip('Duplicar local').first;
        await _revealInVerticalPage(tester, dupAction);
        _expectWithinHorizontalViewport(tester, dupAction, 768.0);
        expect(dupAction.hitTestable(), findsOneWidget);
        await tester.tap(dupAction);
        await tester.pumpAndSettle();
        expect(duplicated?.id, 'loc-1');

        final delAction = find.byTooltip('Excluir local').first;
        await _revealInVerticalPage(tester, delAction);
        _expectWithinHorizontalViewport(tester, delAction, 768.0);
        expect(delAction.hitTestable(), findsOneWidget);
        await tester.tap(delAction);
        await tester.pumpAndSettle();
        expect(deleted?.id, 'loc-1');

        // Alternância de Tabela para Lista (cards) e retorno para Tabela
        final toggleToList = find.byTooltip('Visualizar em Lista');
        await _tapInVerticalPage(tester, toggleToList, delta: -240.0);
        expect(find.byType(TFDataTable<Local>), findsNothing);
        expect(find.byType(TFCard), findsWidgets);

        final toggleToTable = find.byTooltip('Visualizar em Tabela');
        await _tapInVerticalPage(tester, toggleToTable, delta: -240.0);
        expect(find.byType(TFDataTable<Local>), findsOneWidget);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Desktop 1440x900 / 100%: preserva TFPageHeader, tabela, 5 colunas, filtros ordenados, dados e ações',
      (tester) async {
        final locais = _buildFictionalLocais();
        var backTapped = false;
        var refreshTapped = false;
        var createTapped = false;
        Local? deleted;

        await _pumpLocalList(
          tester,
          viewport: const Size(1440, 900),
          textScale: 1.0,
          child: _LocalListClaroHarness(
            initialLocais: locais,
            initialSearch: 'Subestação',
            onBack: () => backTapped = true,
            onRefresh: () => refreshTapped = true,
            onCreate: () => createTapped = true,
            onDelete: (l) => deleted = l,
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(TFPageHeader), findsOneWidget);
        expect(find.byType(TFDataTable<Local>), findsOneWidget);

        // Busca e Limpar Filtros lado a lado com ampla área de digitação
        final searchRect = tester.getRect(find.byType(TextFormField));
        final clearButtonFinder =
            find.widgetWithText(TFButton, 'Limpar Filtros');
        final clearRect = tester.getRect(clearButtonFinder);
        expect(searchRect.width, greaterThanOrEqualTo(900.0));
        expect(clearRect.left, greaterThan(searchRect.right));

        // 3 filtros na mesma linha horizontal
        final regionalTop = tester.getRect(find.text('Regional')).top;
        final divisaoTop = tester.getRect(find.text('Divisão')).top;
        final segmentoTop = tester.getRect(find.text('Segmento')).top;
        expect((regionalTop - divisaoTop).abs(), lessThanOrEqualTo(1.0));
        expect((divisaoTop - segmentoTop).abs(), lessThanOrEqualTo(1.0));

        // Colunas preservadas
        for (final header in [
          'Local',
          'Descrição',
          'Instalação SAP',
          'Associações',
          'Ações',
        ]) {
          expect(find.text(header), findsOneWidget);
        }

        // Callbacks preservados
        final backFinder = find.byTooltip('Voltar');
        final refreshFinder = find.byTooltip('Recarregar locais');
        final createFinder = find.widgetWithText(TFButton, 'Novo Local');
        final deleteFirstFinder = find.byTooltip('Excluir local').first;
        expect(backFinder.hitTestable(), findsOneWidget);
        expect(refreshFinder.hitTestable(), findsOneWidget);
        expect(createFinder.hitTestable(), findsOneWidget);
        expect(deleteFirstFinder.hitTestable(), findsOneWidget);

        await tester.tap(backFinder);
        await tester.tap(refreshFinder);
        await tester.tap(createFinder);
        await tester.tap(deleteFirstFinder);
        await tester.pumpAndSettle();
        expect(backTapped, isTrue);
        expect(refreshTapped, isTrue);
        expect(createTapped, isTrue);
        expect(deleted?.id, 'loc-1');

        // Limpa filtros e confirma dados completos, fallbacks '-' e 'Sem associação'
        expect(clearButtonFinder.hitTestable(), findsOneWidget);
        await tester.tap(clearButtonFinder);
        await tester.pumpAndSettle();
        expect(find.text('Posto Operacional Sul'), findsOneWidget);
        expect(find.text('Depósito Auxiliar Sem Vínculo'), findsOneWidget);
        expect(find.text('Sem associação'), findsOneWidget);
        expect(find.text('-'), findsWidgets);

        // Verifica ordenação alfabética preservada das opções de filtro e busca por flags de associação
        expect(
          LocalListViewPresentation.uniqueRegionais(locais),
          [
            'Regional Centro-Oeste',
            _longRegional,
            'Regional Nordeste',
            'Regional Norte',
            'Regional Sul',
          ],
        );
        expect(
          LocalListViewPresentation.matchesLocal(
            local: locais.first,
            rawQuery: 'toda regional',
          ),
          isTrue,
        );
        expect(
          LocalListViewPresentation.matchesLocal(
            local: locais[1],
            rawQuery: 'toda divisao',
          ),
          isTrue,
        );

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '320x640 / 200%: estados de carregamento, catálogo vazio e busca sem resultados sem overflow',
      (tester) async {
        // Estado de carregamento
        await _pumpLocalList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          settle: false,
          child: const _LocalListClaroHarness(
            key: ValueKey('loading'),
            initialLocais: [],
            initialLoading: true,
          ),
        );
        await _revealInVerticalPage(
          tester,
          find.text('Carregando locais...'),
          settle: false,
        );
        expect(find.text('Carregando locais...'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Estado vazio inicial
        var createdFirst = false;
        await _pumpLocalList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          child: _LocalListClaroHarness(
            key: const ValueKey('empty-catalog'),
            initialLocais: const [],
            onCreate: () => createdFirst = true,
          ),
        );
        final createFirstFinder =
            find.widgetWithText(TFButton, 'Cadastrar Primeiro Local');
        await _revealInVerticalPage(tester, createFirstFinder);
        expect(find.text('Nenhum local cadastrado'), findsOneWidget);
        expect(
          tester.widget<TFButton>(createFirstFinder).allowMultiline,
          isTrue,
        );
        _expectWithinHorizontalViewport(tester, createFirstFinder, 320.0);
        expect(createFirstFinder.hitTestable(), findsOneWidget);
        await tester.tap(createFirstFinder);
        await tester.pumpAndSettle();
        expect(createdFirst, isTrue);

        // Estado vazio após busca sem resultados + limpeza funcional
        final locais = _buildFictionalLocais();
        await _pumpLocalList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          child: _LocalListClaroHarness(
            key: const ValueKey('empty-search'),
            initialLocais: locais,
            initialSearch: 'termo-inexistente-xyz',
          ),
        );
        final clearSearchFinder = find.widgetWithText(TFButton, 'Limpar Busca');
        await _revealInVerticalPage(tester, clearSearchFinder);
        expect(find.text('Nenhum local encontrado'), findsOneWidget);
        expect(
          tester.widget<TFButton>(clearSearchFinder).allowMultiline,
          isTrue,
        );
        _expectWithinHorizontalViewport(tester, clearSearchFinder, 320.0);
        expect(clearSearchFinder.hitTestable(), findsOneWidget);

        await tester.tap(clearSearchFinder);
        await tester.pumpAndSettle();
        expect(find.text('Nenhum local encontrado'), findsNothing);

        await _scrollPageToTop(tester);
        final firstRestoredTitle = find.text(locais.first.local);
        await _revealInVerticalPage(tester, firstRestoredTitle);
        expect(find.byType(TFCard), findsWidgets);
        expect(firstRestoredTitle, findsOneWidget);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Temas Dark e AXIA preservam apresentação legada sem alterações',
      (tester) async {
        final simpleLocais = [
          Local(
            id: 'loc-a',
            local: 'Local Alpha',
            descricao: 'Descrição Alpha',
            localInstalacaoSap: 'BR-AL-001',
            regional: 'Regional A',
            divisao: 'Divisão A',
            segmento: 'Segmento A',
          ),
        ];

        final themes = <String, ThemeData>{
          'dark': TaskFlowTheme.dark(),
          'axia': TaskFlowTheme.axia(),
        };

        for (final entry in themes.entries) {
          await _pumpLocalList(
            tester,
            viewport: const Size(390, 844),
            textScale: 1.0,
            theme: entry.value,
            child: _LocalListClaroHarness(
              key: ValueKey('legacy-mobile-${entry.key}'),
              initialLocais: simpleLocais,
            ),
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(TFStatusBadge), findsOneWidget);

          await _pumpLocalList(
            tester,
            viewport: const Size(1440, 900),
            textScale: 1.0,
            theme: entry.value,
            child: _LocalListClaroHarness(
              key: ValueKey('legacy-desktop-${entry.key}'),
              initialLocais: simpleLocais,
            ),
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(TFPageHeader), findsOneWidget);
          expect(find.byType(TFDataTable<Local>), findsOneWidget);
        }
      },
    );
  });
}
