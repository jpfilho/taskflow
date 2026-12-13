import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/regional.dart';
import 'package:task2026/widgets/regional_list_view.dart';

List<Regional> _buildFictionalRegionais() {
  return [
    Regional(
      id: 'reg-01',
      regional:
          'Regional Operacional Sudeste Integrada de Transmissão e Manutenção Extra Longa',
      divisao: 'DIV-SUDESTE-OPERACAO-CONTINUA-2026-ALTA-TENSAO',
      empresa:
          'Companhia Energética Meridional de Infraestrutura e Operações Integradas S.A.',
    ),
    Regional(
      id: 'reg-02',
      regional: 'Regional Sul Metropolitano',
      divisao: 'RSUL',
      empresa: 'Energia Sul Transmissão Ltda.',
    ),
    Regional(
      id: 'reg-03',
      regional: 'Regional Norte Amazônia',
      divisao: 'RNOR',
      empresa: 'Amazônia Linhas e Subestações S.A.',
    ),
    Regional(
      id: 'reg-04',
      regional: 'Regional Centro-Oeste Planalto',
      divisao: 'RCO',
      empresa: 'Planalto Operações Elétricas S.A.',
    ),
    Regional(
      id: 'reg-05',
      regional: 'Regional Nordeste Litoral',
      divisao: 'RNEL',
      empresa: 'Litoral Energia Corporativa S.A.',
    ),
    Regional(
      id: 'reg-06',
      regional: 'Regional Vale do Paraíba',
      divisao: 'RVP',
      empresa: 'Vale Transmissão Integrada S.A.',
    ),
    Regional(
      id: 'reg-07',
      regional: 'Regional Serra Gaúcha',
      divisao: 'RSG',
      empresa: 'Serra Energia e Serviços Ltda.',
    ),
    Regional(
      id: 'reg-08',
      regional: 'Regional Triângulo Mineiro',
      divisao: 'RTM',
      empresa: 'Minas Operação Regional S.A.',
    ),
    Regional(
      id: 'reg-09',
      regional: 'Regional Oeste Paulista',
      divisao: 'ROP',
      empresa: 'Paulista Redes de Alta Tensão S.A.',
    ),
    Regional(
      id: 'reg-10',
      regional: 'Regional Costa Verde',
      divisao: 'RCV',
      empresa: 'Atlântica Operações Regionais S.A.',
    ),
    Regional(
      id: 'reg-11',
      regional: 'Regional Fronteira Sul',
      divisao: 'RFS',
      empresa: 'Fronteira Energia Integrada S.A.',
    ),
    Regional(
      id: 'reg-12',
      regional: 'Regional Cerrado Central',
      divisao: 'RCC',
      empresa: 'Cerrado Transmissão Nacional S.A.',
    ),
  ];
}

class _RegionalListClaroHarness extends StatefulWidget {
  final List<Regional> initialRegionais;
  final bool isLoading;
  final VoidCallback? onBack;
  final VoidCallback? onCreateRegional;
  final VoidCallback? onRefresh;
  final ValueChanged<Regional>? onEditRegional;
  final ValueChanged<Regional>? onDuplicateRegional;
  final ValueChanged<Regional>? onDeleteRegional;

  const _RegionalListClaroHarness({
    super.key,
    required this.initialRegionais,
    this.isLoading = false,
    this.onBack,
    this.onCreateRegional,
    this.onRefresh,
    this.onEditRegional,
    this.onDuplicateRegional,
    this.onDeleteRegional,
  });

  @override
  State<_RegionalListClaroHarness> createState() =>
      _RegionalListClaroHarnessState();
}

class _RegionalListClaroHarnessState extends State<_RegionalListClaroHarness> {
  static const int _itemsPerPage = 10;

  late final TextEditingController _searchController;
  late List<Regional> _filteredRegionais;
  bool _isTableView = true;
  int _currentPage = 1;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _filteredRegionais = List<Regional>.of(widget.initialRegionais);
    _searchController.addListener(_applySearch);
  }

  @override
  void didUpdateWidget(covariant _RegionalListClaroHarness oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialRegionais != widget.initialRegionais) {
      _applySearch();
    }
  }

  @override
  void dispose() {
    _searchController.removeListener(_applySearch);
    _searchController.dispose();
    super.dispose();
  }

  void _applySearch() {
    final query = _searchController.text.trim().toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredRegionais = List<Regional>.of(widget.initialRegionais);
      } else {
        _filteredRegionais = widget.initialRegionais.where((item) {
          return item.regional.toLowerCase().contains(query) ||
              item.divisao.toLowerCase().contains(query) ||
              item.empresa.toLowerCase().contains(query);
        }).toList();
      }
      _currentPage = 1;
    });
  }

  int get _totalPages => (_filteredRegionais.length / _itemsPerPage).ceil();

  List<Regional> get _paginatedRegionais {
    final start = (_currentPage - 1) * _itemsPerPage;
    if (start >= _filteredRegionais.length) return const [];
    final end = start + _itemsPerPage;
    return _filteredRegionais.sublist(
      start,
      end > _filteredRegionais.length ? _filteredRegionais.length : end,
    );
  }

  @override
  Widget build(BuildContext context) {
    return RegionalListContent(
      hasAnyRegionais: widget.initialRegionais.isNotEmpty,
      filteredRegionais: _filteredRegionais,
      paginatedRegionais: _paginatedRegionais,
      isLoading: widget.isLoading,
      isTableView: _isTableView,
      searchController: _searchController,
      currentPage: _currentPage,
      totalPages: _totalPages,
      onBack: widget.onBack ?? () {},
      onCreateRegional: widget.onCreateRegional ?? () {},
      onToggleView: () => setState(() => _isTableView = !_isTableView),
      onRefresh: widget.onRefresh ?? () {},
      onClearSearch: () => _searchController.clear(),
      onEditRegional: widget.onEditRegional ?? (_) {},
      onDuplicateRegional: widget.onDuplicateRegional ?? (_) {},
      onDeleteRegional: widget.onDeleteRegional ?? (_) {},
      onPreviousPage:
          _currentPage > 1 ? () => setState(() => _currentPage--) : null,
      onNextPage: _currentPage < _totalPages
          ? () => setState(() => _currentPage++)
          : null,
    );
  }
}

Future<void> _pumpClaroViewport(
  WidgetTester tester, {
  required Size size,
  required double textScale,
  required Widget child,
  bool settle = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: TaskFlowTheme.light(),
      builder: (context, appChild) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: appChild!,
        );
      },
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

Future<void> _revealInVerticalPage(
  WidgetTester tester,
  Finder finder, {
  double delta = 240,
  bool settle = true,
}) async {
  await tester.scrollUntilVisible(
    finder,
    delta,
    scrollable: _verticalPageScrollable(),
  );
  await tester.ensureVisible(finder);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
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
  group('UI-CONF-002.01L - Lista de Regionais (Tema Claro)', () {
    testWidgets(
      '320x640 em 200% preserva título, busca utilizável após filtro, dados longos, ações e paginação sem overflow',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        var createdTapped = false;
        Regional? editedRegional;
        Regional? duplicatedRegional;
        Regional? deletedRegional;

        final regionais = _buildFictionalRegionais();

        await _pumpClaroViewport(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          child: _RegionalListClaroHarness(
            initialRegionais: regionais,
            onCreateRegional: () => createdTapped = true,
            onEditRegional: (r) => editedRegional = r,
            onDuplicateRegional: (r) => duplicatedRegional = r,
            onDeleteRegional: (r) => deletedRegional = r,
          ),
        );

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);

        // Valida tema claro ativo
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, TFSemanticColors.light().background);

        // Título, subtítulo e ações do cabeçalho dentro da viewport
        expect(find.text('Cadastro de Regionais'), findsOneWidget);
        expect(
          find.text('Gerenciamento operacional de regionais e divisões'),
          findsOneWidget,
        );
        expect(find.text('Nova Regional'), findsOneWidget);
        _expectWithinHorizontalViewport(
          tester,
          find.text('Cadastro de Regionais'),
          320,
        );
        _expectWithinHorizontalViewport(
          tester,
          find.text('Nova Regional'),
          320,
        );

        await tester.ensureVisible(find.text('Nova Regional'));
        await tester.tap(find.text('Nova Regional'));
        await tester.pumpAndSettle();
        expect(createdTapped, isTrue);

        // Controles secundários do cabeçalho compacto ficam na mesma linha (40x40)
        final toggleRect = tester.getRect(
          find.byTooltip('Visualizar em Lista'),
        );
        final refreshRect = tester.getRect(
          find.byTooltip('Recarregar regionais'),
        );
        expect(toggleRect.size, const Size(40, 40));
        expect(refreshRect.size, const Size(40, 40));
        expect(refreshRect.top, closeTo(toggleRect.top, 0.5));
        expect(refreshRect.left, greaterThan(toggleRect.right));

        // Espaço para digitar/ler a busca não reduz após aplicar filtro
        await _revealInVerticalPage(tester, find.byType(TextFormField));
        final editableFinder = find.byType(EditableText);
        final editableWidthBefore = tester.getSize(editableFinder).width;
        expect(editableWidthBefore, greaterThanOrEqualTo(220.0));

        await tester.enterText(find.byType(TextFormField), 'Sudeste');
        await tester.pumpAndSettle();

        final editableWidthAfter = tester.getSize(editableFinder).width;
        expect(editableWidthAfter, greaterThanOrEqualTo(editableWidthBefore - 1.0));
        expect(editableWidthAfter, greaterThanOrEqualTo(220.0));
        expect(find.text('1 regional encontrada'), findsOneWidget);
        await _revealInVerticalPage(tester, find.text('Limpar busca'));
        expect(find.text('Limpar busca'), findsOneWidget);
        _expectWithinHorizontalViewport(
          tester,
          find.text('Limpar busca'),
          320,
        );

        // Dados longos visíveis em card sem overflow e ações acessíveis
        await _revealInVerticalPage(tester, find.byType(TFCard));
        expect(find.byType(TFCard), findsOneWidget);
        expect(find.text(regionais.first.regional), findsOneWidget);
        expect(find.text(regionais.first.divisao), findsOneWidget);
        expect(find.text('Empresa: ${regionais.first.empresa}'), findsOneWidget);

        await _revealInVerticalPage(tester, find.text('Editar'));
        _expectWithinHorizontalViewport(tester, find.text('Editar'), 320);

        await tester.tap(find.text('Editar'));
        await tester.pumpAndSettle();
        expect(editedRegional?.id, 'reg-01');

        await _revealInVerticalPage(
          tester,
          find.byTooltip('Duplicar regional'),
        );
        await tester.tap(find.byTooltip('Duplicar regional'));
        await tester.pumpAndSettle();
        expect(duplicatedRegional?.id, 'reg-01');

        await _revealInVerticalPage(
          tester,
          find.byTooltip('Excluir regional'),
        );
        await tester.tap(find.byTooltip('Excluir regional'));
        await tester.pumpAndSettle();
        expect(deletedRegional?.id, 'reg-01');

        // Limpa busca para validar paginação completa
        await _revealInVerticalPage(
          tester,
          find.text('Limpar busca'),
          delta: -240,
        );
        await tester.tap(find.text('Limpar busca'));
        await tester.pumpAndSettle();

        await _revealInVerticalPage(tester, find.text('Próximo'), delta: 300);

        expect(find.text('Mostrando 10 de 12 regionais'), findsOneWidget);
        expect(find.text('1 / 2'), findsOneWidget);
        _expectWithinHorizontalViewport(tester, find.text('Anterior'), 320);
        _expectWithinHorizontalViewport(tester, find.text('Próximo'), 320);

        await tester.tap(find.text('Próximo'));
        await tester.pumpAndSettle();
        await _revealInVerticalPage(tester, find.text('2 / 2'));
        expect(find.text('2 / 2'), findsOneWidget);
        expect(find.text('Mostrando 2 de 12 regionais'), findsOneWidget);

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '390x844 em 160% mantém busca ampla após filtro, cards legíveis e paginação acessível',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        final regionais = _buildFictionalRegionais();

        await _pumpClaroViewport(
          tester,
          size: const Size(390, 844),
          textScale: 1.6,
          child: _RegionalListClaroHarness(initialRegionais: regionais),
        );

        expect(errors, isEmpty);
        expect(find.text('Cadastro de Regionais'), findsOneWidget);
        expect(find.text('Nova Regional'), findsOneWidget);
        expect(find.byType(TFCard), findsWidgets);

        await _revealInVerticalPage(tester, find.byType(TextFormField));
        final editableFinder = find.byType(EditableText);
        final widthBefore = tester.getSize(editableFinder).width;
        expect(widthBefore, greaterThanOrEqualTo(280.0));

        await tester.enterText(find.byType(TextFormField), 'Sul');
        await tester.pumpAndSettle();

        final widthAfter = tester.getSize(editableFinder).width;
        expect(widthAfter, greaterThanOrEqualTo(widthBefore - 1.0));
        await _revealInVerticalPage(tester, find.text('Limpar busca'));
        expect(find.text('Limpar busca'), findsOneWidget);
        await _revealInVerticalPage(
          tester,
          find.text('Regional Sul Metropolitano'),
        );
        expect(find.text('Regional Sul Metropolitano'), findsOneWidget);
        await _revealInVerticalPage(
          tester,
          find.text('Regional Fronteira Sul'),
        );
        expect(find.text('Regional Fronteira Sul'), findsOneWidget);

        await _revealInVerticalPage(
          tester,
          find.text('Limpar busca'),
          delta: -240,
        );
        await tester.tap(find.text('Limpar busca'));
        await tester.pumpAndSettle();

        await _revealInVerticalPage(tester, find.text('Próximo'), delta: 300);
        _expectWithinHorizontalViewport(tester, find.text('Próximo'), 390);
        expect(find.text('1 / 2'), findsOneWidget);

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '768x1024 em 160% preserva tabela, alternância para cards, busca e paginação sem overflow',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        Regional? editedRegional;
        final regionais = _buildFictionalRegionais();

        await _pumpClaroViewport(
          tester,
          size: const Size(768, 1024),
          textScale: 1.6,
          child: _RegionalListClaroHarness(
            initialRegionais: regionais,
            onEditRegional: (r) => editedRegional = r,
          ),
        );

        expect(errors, isEmpty);
        expect(find.text('Cadastro de Regionais'), findsOneWidget);
        expect(find.byType(TFDataTable<Regional>), findsOneWidget);
        expect(find.text('Regional'), findsOneWidget);
        expect(find.text('Sigla'), findsOneWidget);
        expect(find.text('Empresa'), findsOneWidget);
        expect(find.text('Ações'), findsOneWidget);
        expect(find.text(regionais.first.regional), findsOneWidget);

        // Busca com espaço confortável após aplicar filtro
        await tester.enterText(find.byType(TextFormField), 'Sudeste');
        await tester.pumpAndSettle();
        expect(
          tester.getSize(find.byType(EditableText)).width,
          greaterThanOrEqualTo(550.0),
        );
        expect(find.byTooltip('Limpar busca'), findsOneWidget);

        await tester.tap(find.byTooltip('Editar regional').first);
        await tester.pumpAndSettle();
        expect(editedRegional?.id, 'reg-01');

        await tester.tap(find.byTooltip('Limpar busca'));
        await tester.pumpAndSettle();

        // Paginação acessível em 768/160%
        expect(find.text('1 / 2'), findsOneWidget);
        _expectWithinHorizontalViewport(tester, find.text('Próximo'), 768);
        await tester.tap(find.text('Próximo'));
        await tester.pumpAndSettle();
        expect(find.text('2 / 2'), findsOneWidget);

        // Alterna de tabela para cards e volta para tabela
        await tester.tap(find.byTooltip('Visualizar em Lista'));
        await tester.pumpAndSettle();
        expect(find.byType(TFCard), findsWidgets);
        expect(find.byTooltip('Visualizar em Tabela'), findsOneWidget);

        await tester.tap(find.byTooltip('Visualizar em Tabela'));
        await tester.pumpAndSettle();
        expect(find.byType(TFDataTable<Regional>), findsOneWidget);

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Desktop 1280x800 em 100% preserva cabeçalho em linha, tabela, busca, ações e paginação',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        var backTapped = false;
        var refreshTapped = false;
        final regionais = _buildFictionalRegionais();

        await _pumpClaroViewport(
          tester,
          size: const Size(1280, 800),
          textScale: 1.0,
          child: _RegionalListClaroHarness(
            initialRegionais: regionais,
            onBack: () => backTapped = true,
            onRefresh: () => refreshTapped = true,
          ),
        );

        expect(errors, isEmpty);
        expect(find.byType(TFPageHeader), findsOneWidget);
        expect(find.byType(TFDataTable<Regional>), findsOneWidget);
        expect(find.text('Mostrando 10 de 12 regionais'), findsOneWidget);
        expect(find.text('1 / 2'), findsOneWidget);

        await tester.tap(find.byTooltip('Voltar'));
        await tester.pumpAndSettle();
        expect(backTapped, isTrue);

        await tester.tap(find.byTooltip('Recarregar regionais'));
        await tester.pumpAndSettle();
        expect(refreshTapped, isTrue);

        await tester.enterText(find.byType(TextFormField), 'RSUL');
        await tester.pumpAndSettle();
        expect(
          tester.getSize(find.byType(EditableText)).width,
          greaterThanOrEqualTo(900.0),
        );
        expect(find.text('1 regional encontrada'), findsOneWidget);
        expect(find.text('Regional Sul Metropolitano'), findsOneWidget);

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '320x640 em 200% renderiza estados de carregamento, lista vazia e busca sem resultados sem overflow',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        // Estado de carregamento
        await _pumpClaroViewport(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          settle: false,
          child: const _RegionalListClaroHarness(
            key: ValueKey('loading'),
            initialRegionais: [],
            isLoading: true,
          ),
        );
        await _revealInVerticalPage(
          tester,
          find.text('Carregando regionais...'),
          settle: false,
        );
        expect(find.text('Carregando regionais...'), findsOneWidget);
        expect(errors, isEmpty);

        // Estado vazio inicial
        await _pumpClaroViewport(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          child: const _RegionalListClaroHarness(
            key: ValueKey('empty'),
            initialRegionais: [],
          ),
        );
        await _revealInVerticalPage(
          tester,
          find.text('Nenhuma regional cadastrada'),
        );
        expect(find.text('Nenhuma regional cadastrada'), findsOneWidget);
        await _revealInVerticalPage(
          tester,
          find.text('Cadastrar Primeira Regional'),
        );
        _expectWithinHorizontalViewport(
          tester,
          find.text('Cadastrar Primeira Regional'),
          320,
        );
        expect(errors, isEmpty);

        // Estado de busca sem resultados e limpeza funcional
        await _pumpClaroViewport(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          child: _RegionalListClaroHarness(
            key: const ValueKey('empty-search'),
            initialRegionais: _buildFictionalRegionais(),
          ),
        );
        await _revealInVerticalPage(tester, find.byType(TextFormField));
        await tester.enterText(find.byType(TextFormField), 'TermoInexistente');
        await tester.pumpAndSettle();
        expect(find.text('0 regionais encontradas'), findsOneWidget);

        await _revealInVerticalPage(tester, find.text('Limpar Busca'));
        expect(find.text('Nenhuma regional encontrada'), findsOneWidget);
        _expectWithinHorizontalViewport(tester, find.text('Limpar Busca'), 320);

        await tester.tap(find.text('Limpar Busca'));
        await tester.pumpAndSettle();
        await _revealInVerticalPage(tester, find.byType(TFCard).first);
        expect(find.byType(TFCard), findsWidgets);

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
