import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/centro_trabalho.dart';
import 'package:task2026/widgets/centro_trabalho_list_view.dart';
import 'package:task2026/widgets/multi_select_filter_dialog.dart';

const _longRegional =
    'Regional Metropolitana Sudeste — Operação Integrada de Alta Tensão';
const _longDivisao = 'Divisão de Engenharia e Manutenção de Subestações';
const _longSegmento = 'Manutenção Preventiva e Corretiva 500kV';

List<CentroTrabalho> _buildFictionalCentros() {
  return [
    CentroTrabalho(
      id: 'ct-1',
      centroTrabalho:
          'BASE-SE-500KV-OPERACAO-METROPOLITANA-PRINCIPAL-DE-ALTA-TENSAO',
      descricao:
          'Base operacional avançada para atendimento emergencial, manobras em extra alta tensão e suporte técnico contínuo às equipes de campo',
      regionalId: 'reg-1',
      regional: _longRegional,
      divisaoId: 'div-1',
      divisao: _longDivisao,
      segmentoId: 'seg-1',
      segmento: _longSegmento,
      gpm: 4012,
    ),
    CentroTrabalho(
      id: 'ct-2',
      centroTrabalho: 'BASE-NO-02',
      descricao: 'Centro de apoio operacional na malha norte em 230kV',
      regionalId: 'reg-2',
      regional: 'Regional Norte',
      divisaoId: 'div-2',
      divisao: 'Divisão Transmissão Norte',
      segmentoId: 'seg-2',
      segmento: 'Linhas de Transmissão',
      gpm: 2050,
    ),
    CentroTrabalho(
      id: 'ct-3',
      centroTrabalho: 'BASE-SU-03',
      descricao: null,
      regionalId: 'reg-3',
      regional: 'Regional Sul',
      divisaoId: 'div-3',
      divisao: '',
      segmentoId: 'seg-3',
      segmento: '',
      gpm: null,
    ),
    CentroTrabalho(
      id: 'ct-4',
      centroTrabalho: 'BASE-AUX-04',
      descricao: '',
      regionalId: 'reg-4',
      regional: null,
      divisaoId: 'div-4',
      divisao: null,
      segmentoId: 'seg-4',
      segmento: null,
      gpm: null,
    ),
  ];
}

class _CentroTrabalhoListHarness extends StatefulWidget {
  final List<CentroTrabalho> initialCentros;
  final bool initialLoading;
  final bool initialTableView;
  final Set<String> initialSelectedRegionais;
  final Set<String> initialSelectedDivisoes;
  final Set<String> initialSelectedSegmentos;
  final String initialSearch;
  final VoidCallback? onBack;
  final VoidCallback? onCreate;
  final VoidCallback? onRefresh;
  final ValueChanged<CentroTrabalho>? onEdit;
  final ValueChanged<CentroTrabalho>? onDuplicate;
  final ValueChanged<CentroTrabalho>? onDelete;

  const _CentroTrabalhoListHarness({
    super.key,
    required this.initialCentros,
    this.initialLoading = false,
    this.initialTableView = false,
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
  State<_CentroTrabalhoListHarness> createState() =>
      _CentroTrabalhoListHarnessState();
}

class _CentroTrabalhoListHarnessState
    extends State<_CentroTrabalhoListHarness> {
  late final TextEditingController _searchController;
  late List<CentroTrabalho> _centros;
  late List<CentroTrabalho> _filteredCentros;
  late bool _isLoading;
  late bool _isTableView;
  late Set<String> _selectedRegionais;
  late Set<String> _selectedDivisoes;
  late Set<String> _selectedSegmentos;

  @override
  void initState() {
    super.initState();
    _centros = List<CentroTrabalho>.from(widget.initialCentros);
    _isLoading = widget.initialLoading;
    _isTableView = widget.initialTableView;
    _selectedRegionais = Set<String>.from(widget.initialSelectedRegionais);
    _selectedDivisoes = Set<String>.from(widget.initialSelectedDivisoes);
    _selectedSegmentos = Set<String>.from(widget.initialSelectedSegmentos);
    _searchController = TextEditingController(text: widget.initialSearch);
    _filteredCentros = _applyFilter(_centros);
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

  List<CentroTrabalho> _applyFilter(List<CentroTrabalho> source) {
    return CentroTrabalhoListViewPresentation.applyFilter(
      source: source,
      rawQuery: _searchController.text,
      selectedRegionais: _selectedRegionais,
      selectedDivisoes: _selectedDivisoes,
      selectedSegmentos: _selectedSegmentos,
    );
  }

  void _onSearchChanged() {
    setState(() {
      _filteredCentros = _applyFilter(_centros);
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
      _filteredCentros = _applyFilter(_centros);
    });
  }

  @override
  Widget build(BuildContext context) {
    return CentroTrabalhoListViewPresentation(
      searchController: _searchController,
      isLoading: _isLoading,
      isTableView: _isTableView,
      hasAnyCentrosTrabalho: _centros.isNotEmpty,
      filteredCentrosTrabalho: _filteredCentros,
      hasActiveFilters: _hasActiveFilters,
      selectedRegionais: _selectedRegionais,
      selectedDivisoes: _selectedDivisoes,
      selectedSegmentos: _selectedSegmentos,
      availableRegionais:
          CentroTrabalhoListViewPresentation.uniqueRegionais(_centros),
      availableDivisoes:
          CentroTrabalhoListViewPresentation.uniqueDivisoes(_centros),
      availableSegmentos:
          CentroTrabalhoListViewPresentation.uniqueSegmentos(_centros),
      onBack: widget.onBack ?? () {},
      onCreate: widget.onCreate ?? () {},
      onRefresh: widget.onRefresh ?? () {},
      onToggleView: () => setState(() => _isTableView = !_isTableView),
      onClearAllFilters: _clearAllFilters,
      onClearSearch: () => _searchController.clear(),
      onRegionaisChanged: (values) {
        setState(() {
          _selectedRegionais = values;
          _filteredCentros = _applyFilter(_centros);
        });
      },
      onDivisoesChanged: (values) {
        setState(() {
          _selectedDivisoes = values;
          _filteredCentros = _applyFilter(_centros);
        });
      },
      onSegmentosChanged: (values) {
        setState(() {
          _selectedSegmentos = values;
          _filteredCentros = _applyFilter(_centros);
        });
      },
      onEdit: widget.onEdit ?? (_) {},
      onDuplicate: widget.onDuplicate ?? (_) {},
      onDelete: widget.onDelete ?? (_) {},
    );
  }
}

Future<void> _pumpCentroTrabalhoList(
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

Future<void> _ensureCenteredHitTestable(
  WidgetTester tester,
  Finder finder, {
  bool settle = true,
}) async {
  await Scrollable.ensureVisible(
    tester.element(finder),
    alignment: 0.5,
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  expect(finder.hitTestable(), findsOneWidget);
}

Future<void> _revealInVerticalPage(
  WidgetTester tester,
  Finder finder, {
  double delta = 220,
  bool settle = true,
  bool requireHitTestable = false,
}) async {
  await tester.scrollUntilVisible(
    finder,
    delta,
    scrollable: _verticalPageScrollable(),
  );
  await Scrollable.ensureVisible(
    tester.element(finder),
    alignment: 0.5,
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  if (requireHitTestable) {
    expect(finder.hitTestable(), findsOneWidget);
  }
}

Finder _cardText(String text) {
  return find.descendant(
    of: find.byType(TFCard),
    matching: find.text(text),
  );
}

Finder _filterField(String label) {
  return find.ancestor(
    of: find.descendant(
      of: find.byType(TFMultiSelectFilterField),
      matching: find.text(label),
    ),
    matching: find.byType(TFMultiSelectFilterField),
  );
}

Finder _tableText(String text) {
  return find.descendant(
    of: find.byType(TFDataTable<CentroTrabalho>),
    matching: find.text(text),
  );
}

void _expectWithinHorizontalViewport(
  WidgetTester tester,
  Finder finder,
  double viewportWidth,
) {
  final rect = tester.getRect(finder);
  expect(rect.left, greaterThanOrEqualTo(-0.01));
  expect(rect.right, lessThanOrEqualTo(viewportWidth + 0.5));
}

void _expectSize40x40(Size size) {
  expect(size.width, closeTo(40.0, 0.01));
  expect(size.height, closeTo(40.0, 0.01));
}

void _expectThreeIconButtonsSameRow40x40(
  WidgetTester tester,
  CentroTrabalho centro,
  double viewportWidth,
) {
  final editFinder = find.byTooltip('Editar "${centro.centroTrabalho}"');
  final dupFinder = find.byTooltip('Duplicar "${centro.centroTrabalho}"');
  final delFinder = find.byTooltip('Excluir "${centro.centroTrabalho}"');

  final editRect = tester.getRect(editFinder);
  final dupRect = tester.getRect(dupFinder);
  final delRect = tester.getRect(delFinder);

  _expectSize40x40(editRect.size);
  _expectSize40x40(dupRect.size);
  _expectSize40x40(delRect.size);

  expect(dupRect.top, closeTo(editRect.top, 0.5));
  expect(delRect.top, closeTo(editRect.top, 0.5));
  expect(dupRect.left, greaterThanOrEqualTo(editRect.right - 0.5));
  expect(delRect.left, greaterThanOrEqualTo(dupRect.right - 0.5));

  _expectWithinHorizontalViewport(tester, editFinder, viewportWidth);
  _expectWithinHorizontalViewport(tester, dupFinder, viewportWidth);
  _expectWithinHorizontalViewport(tester, delFinder, viewportWidth);
}

void main() {
  group('UI-CONF-002.06L — Lista de Centros de Trabalho (Tema Claro)', () {
    testWidgets(
      '320x640 / 200%: cabeçalho, busca sem compressão, filtros, chips longos e botões 40x40 na mesma linha sem overflow',
      (tester) async {
        final centros = _buildFictionalCentros();
        var backCount = 0;
        var refreshCount = 0;
        var createCount = 0;
        CentroTrabalho? edited;
        CentroTrabalho? duplicated;
        CentroTrabalho? deleted;

        await _pumpCentroTrabalhoList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          child: _CentroTrabalhoListHarness(
            initialCentros: centros,
            onBack: () => backCount++,
            onRefresh: () => refreshCount++,
            onCreate: () => createCount++,
            onEdit: (c) => edited = c,
            onDuplicate: (c) => duplicated = c,
            onDelete: (c) => deleted = c,
          ),
        );

        expect(tester.takeException(), isNull);

        // Valida Tema Claro ativo
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, TFSemanticColors.light().background);

        // Cabeçalho com botão Voltar 40x40 e ações multilinhas dentro de 320px
        expect(find.text('Cadastro de Centros de Trabalho'), findsOneWidget);
        expect(
          find.text(
            'Gestão de bases operacionais, regionais e divisões vinculadas',
          ),
          findsOneWidget,
        );
        _expectSize40x40(tester.getRect(find.byTooltip('Voltar')).size);
        _expectWithinHorizontalViewport(
          tester,
          find.text('Cadastro de Centros de Trabalho'),
          320.0,
        );

        final refreshFinder = find.widgetWithText(TFButton, 'Atualizar');
        final createFinder =
            find.widgetWithText(TFButton, 'Novo Centro de Trabalho');
        expect(tester.widget<TFButton>(refreshFinder).allowMultiline, isTrue);
        expect(tester.widget<TFButton>(createFinder).allowMultiline, isTrue);
        _expectWithinHorizontalViewport(tester, refreshFinder, 320.0);
        _expectWithinHorizontalViewport(tester, createFinder, 320.0);

        final backFinder = find.byTooltip('Voltar');
        await _ensureCenteredHitTestable(tester, backFinder);
        await tester.tap(backFinder);
        await tester.pumpAndSettle();
        await _ensureCenteredHitTestable(tester, refreshFinder);
        await tester.tap(refreshFinder);
        await tester.pumpAndSettle();
        await _ensureCenteredHitTestable(tester, createFinder);
        await tester.tap(createFinder);
        await tester.pumpAndSettle();
        expect(backCount, 1);
        expect(refreshCount, 1);
        expect(createCount, 1);

        // Busca mantém largura e área editável antes e após ativar filtro
        final searchFieldFinder = find.byType(TextFormField);
        await _revealInVerticalPage(
          tester,
          searchFieldFinder,
          requireHitTestable: true,
        );
        final searchWidthBefore = tester.getRect(searchFieldFinder).width;
        final editableWidthBefore =
            tester.getSize(find.byType(EditableText)).width;
        expect(searchWidthBefore, greaterThanOrEqualTo(240.0));
        expect(editableWidthBefore, greaterThanOrEqualTo(170.0));
        _expectSize40x40(
          tester.getRect(find.byTooltip('Visualizar em Tabela')).size,
        );

        await tester.enterText(searchFieldFinder, '4012');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final searchRectAfter = tester.getRect(searchFieldFinder);
        final editableWidthAfter =
            tester.getSize(find.byType(EditableText)).width;
        expect(searchRectAfter.width, closeTo(searchWidthBefore, 0.5));
        expect(editableWidthAfter, closeTo(editableWidthBefore, 0.5));
        _expectWithinHorizontalViewport(tester, searchFieldFinder, 320.0);

        final clearFiltersFinder =
            find.widgetWithText(TFButton, 'Limpar Filtros');
        await _revealInVerticalPage(
          tester,
          clearFiltersFinder,
          requireHitTestable: true,
        );
        final searchRectWithClear = tester.getRect(searchFieldFinder);
        expect(
          tester.widget<TFButton>(clearFiltersFinder).allowMultiline,
          isTrue,
        );
        expect(
          tester.getRect(clearFiltersFinder).top,
          greaterThanOrEqualTo(searchRectWithClear.bottom - 0.5),
        );
        _expectWithinHorizontalViewport(tester, clearFiltersFinder, 320.0);

        // 3 filtros multiescolha dentro de 320px sem corte lateral
        for (final label in ['Regional', 'Divisão', 'Segmento']) {
          final filter = _filterField(label);
          await _revealInVerticalPage(
            tester,
            filter,
            requireHitTestable: true,
          );
          _expectWithinHorizontalViewport(tester, filter, 320.0);
        }

        // Card com textos e chips longos dentro de 320px sem overflow
        final first = centros.first;
        final firstTitleFinder = _cardText(first.centroTrabalho);
        await _revealInVerticalPage(tester, firstTitleFinder);
        _expectWithinHorizontalViewport(tester, firstTitleFinder, 320.0);
        final firstDescFinder = _cardText(first.descricao!);
        await _revealInVerticalPage(tester, firstDescFinder);
        _expectWithinHorizontalViewport(tester, firstDescFinder, 320.0);
        final gpmChipFinder = _cardText('GPM 4012');
        await _revealInVerticalPage(tester, gpmChipFinder);
        _expectWithinHorizontalViewport(tester, gpmChipFinder, 320.0);
        final regionalChipFinder = _cardText(_longRegional);
        await _revealInVerticalPage(tester, regionalChipFinder);
        _expectWithinHorizontalViewport(tester, regionalChipFinder, 320.0);

        // 3 botões de ícone no Wrap com 40x40 reais e na mesma linha
        final editAction = find.byTooltip('Editar "${first.centroTrabalho}"');
        final dupAction = find.byTooltip('Duplicar "${first.centroTrabalho}"');
        final delAction = find.byTooltip('Excluir "${first.centroTrabalho}"');
        await _revealInVerticalPage(
          tester,
          editAction,
          requireHitTestable: true,
        );
        expect(dupAction.hitTestable(), findsOneWidget);
        expect(delAction.hitTestable(), findsOneWidget);
        _expectThreeIconButtonsSameRow40x40(tester, first, 320.0);

        await tester.tap(editAction);
        await tester.pumpAndSettle();
        expect(edited?.id, 'ct-1');

        await tester.tap(dupAction);
        await tester.pumpAndSettle();
        expect(duplicated?.id, 'ct-1');

        await tester.tap(delAction);
        await tester.pumpAndSettle();
        expect(deleted?.id, 'ct-1');

        // Limpar filtros restaura todos os centros
        await _revealInVerticalPage(
          tester,
          clearFiltersFinder,
          delta: -240,
          requireHitTestable: true,
        );
        await tester.tap(clearFiltersFinder);
        await tester.pumpAndSettle();
        expect(clearFiltersFinder, findsNothing);

        final secondCardTitle = _cardText('BASE-NO-02');
        await _revealInVerticalPage(tester, secondCardTitle);
        expect(secondCardTitle, findsOneWidget);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '390x844 / 160%: busca não comprime com filtros ativos, 3 filtros visíveis e ações 40x40 na mesma linha',
      (tester) async {
        final centros = _buildFictionalCentros();
        CentroTrabalho? edited;

        await _pumpCentroTrabalhoList(
          tester,
          viewport: const Size(390, 844),
          textScale: 1.6,
          child: _CentroTrabalhoListHarness(
            initialCentros: centros,
            initialSelectedRegionais: const {_longRegional, 'Regional Norte'},
            initialSelectedDivisoes: const {
              _longDivisao,
              'Divisão Transmissão Norte',
            },
            initialSelectedSegmentos: const {
              _longSegmento,
              'Linhas de Transmissão',
            },
            onEdit: (c) => edited = c,
          ),
        );

        expect(tester.takeException(), isNull);

        final searchFieldFinder = find.byType(TextFormField);
        final clearFiltersFinder =
            find.widgetWithText(TFButton, 'Limpar Filtros');
        await _revealInVerticalPage(
          tester,
          clearFiltersFinder,
          requireHitTestable: true,
        );
        final searchRect = tester.getRect(searchFieldFinder);
        final clearRect = tester.getRect(clearFiltersFinder);

        expect(searchRect.width, greaterThanOrEqualTo(310.0));
        expect(clearRect.top, greaterThanOrEqualTo(searchRect.bottom - 0.5));
        _expectWithinHorizontalViewport(tester, searchFieldFinder, 390.0);
        _expectWithinHorizontalViewport(tester, clearFiltersFinder, 390.0);

        for (final label in ['Regional', 'Divisão', 'Segmento']) {
          final filter = _filterField(label);
          await _revealInVerticalPage(
            tester,
            filter,
            requireHitTestable: true,
          );
          _expectWithinHorizontalViewport(tester, filter, 390.0);
        }
        expect(find.text('2 selecionados'), findsNWidgets(3));

        await _revealInVerticalPage(
          tester,
          searchFieldFinder,
          delta: -220,
          requireHitTestable: true,
        );
        await tester.enterText(searchFieldFinder, 'BASE-NO-02');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          tester.getRect(searchFieldFinder).width,
          closeTo(searchRect.width, 0.5),
        );

        final secondCardTitle = _cardText('BASE-NO-02');
        await _revealInVerticalPage(tester, secondCardTitle);
        expect(secondCardTitle, findsOneWidget);

        final second = centros[1];
        final editSecond = find.byTooltip('Editar "${second.centroTrabalho}"');
        await _revealInVerticalPage(
          tester,
          editSecond,
          requireHitTestable: true,
        );
        _expectThreeIconButtonsSameRow40x40(tester, second, 390.0);

        await tester.tap(editSecond);
        await tester.pumpAndSettle();
        expect(edited?.id, 'ct-2');

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '768x900 / 160%: ações do cabeçalho e 3 filtros na mesma linha, busca ampla e alternância Cards/Tabela',
      (tester) async {
        final centros = _buildFictionalCentros();
        CentroTrabalho? edited;
        CentroTrabalho? duplicated;
        CentroTrabalho? deleted;

        await _pumpCentroTrabalhoList(
          tester,
          viewport: const Size(768, 900),
          textScale: 1.6,
          child: _CentroTrabalhoListHarness(
            initialCentros: centros,
            initialSelectedRegionais: const {_longRegional, 'Regional Norte'},
            onEdit: (c) => edited = c,
            onDuplicate: (c) => duplicated = c,
            onDelete: (c) => deleted = c,
          ),
        );

        expect(tester.takeException(), isNull);

        // Ações do cabeçalho na mesma linha em 768px
        final refreshRect =
            tester.getRect(find.widgetWithText(TFButton, 'Atualizar'));
        final createRect = tester.getRect(
          find.widgetWithText(TFButton, 'Novo Centro de Trabalho'),
        );
        expect((refreshRect.top - createRect.top).abs(), lessThanOrEqualTo(2.0));
        expect(createRect.left, greaterThan(refreshRect.right - 0.5));

        // Busca mantém largura cheia e Limpar Filtros empilha abaixo
        final searchFieldFinder = find.byType(TextFormField);
        final clearFiltersFinder =
            find.widgetWithText(TFButton, 'Limpar Filtros');
        await _revealInVerticalPage(
          tester,
          clearFiltersFinder,
          requireHitTestable: true,
        );
        final searchRect = tester.getRect(searchFieldFinder);
        final clearRect = tester.getRect(clearFiltersFinder);
        expect(searchRect.width, greaterThanOrEqualTo(660.0));
        expect(clearRect.top, greaterThanOrEqualTo(searchRect.bottom - 0.5));

        // 3 filtros na mesma linha horizontal sem área vazia de meia linha
        final regionalRect = tester.getRect(_filterField('Regional'));
        final divisaoRect = tester.getRect(_filterField('Divisão'));
        final segmentoRect = tester.getRect(_filterField('Segmento'));
        expect((regionalRect.top - divisaoRect.top).abs(), lessThanOrEqualTo(1.0));
        expect((divisaoRect.top - segmentoRect.top).abs(), lessThanOrEqualTo(1.0));
        expect(segmentoRect.right, lessThanOrEqualTo(768.0 + 0.5));

        // Cards iniciais com botões 40x40 na mesma linha
        expect(find.byType(TFCard), findsWidgets);
        final first = centros.first;
        final editCard = find.byTooltip('Editar "${first.centroTrabalho}"');
        await _revealInVerticalPage(
          tester,
          editCard,
          requireHitTestable: true,
        );
        _expectThreeIconButtonsSameRow40x40(tester, first, 768.0);

        // Alterna para Tabela em 768x900 / 160% sem overflow
        final toggleToTable = find.byTooltip('Visualizar em Tabela');
        await _revealInVerticalPage(
          tester,
          toggleToTable,
          delta: -240,
          requireHitTestable: true,
        );
        await tester.tap(toggleToTable);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(TFDataTable<CentroTrabalho>), findsOneWidget);

        for (final header in [
          'Centro de Trabalho',
          'Descrição',
          'GPM',
          'Regional',
          'Divisão',
          'Segmento',
          'Ações',
        ]) {
          expect(_tableText(header), findsOneWidget);
        }

        // Ações da tabela alcançáveis e 40x40 na mesma linha
        final editTable = find.byTooltip('Editar "${first.centroTrabalho}"');
        final dupTable = find.byTooltip('Duplicar "${first.centroTrabalho}"');
        final delTable = find.byTooltip('Excluir "${first.centroTrabalho}"');
        await _ensureCenteredHitTestable(tester, delTable);
        expect(editTable.hitTestable(), findsOneWidget);
        expect(dupTable.hitTestable(), findsOneWidget);
        _expectThreeIconButtonsSameRow40x40(tester, first, 768.0);

        await tester.tap(editTable);
        await tester.pumpAndSettle();
        expect(edited?.id, 'ct-1');

        await tester.tap(dupTable);
        await tester.pumpAndSettle();
        expect(duplicated?.id, 'ct-1');

        await tester.tap(delTable);
        await tester.pumpAndSettle();
        expect(deleted?.id, 'ct-1');

        // Volta para Cards
        final toggleToCards = find.byTooltip('Visualizar em Cards');
        await _revealInVerticalPage(
          tester,
          toggleToCards,
          delta: -240,
          requireHitTestable: true,
        );
        await tester.tap(toggleToCards);
        await tester.pumpAndSettle();
        expect(find.byType(TFDataTable<CentroTrabalho>), findsNothing);
        expect(find.byType(TFCard), findsWidgets);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Desktop 1280x800 / 100%: preserva TFPageHeader, tabela, filtros multiescolha, ações 40x40 e alternância para Cards',
      (tester) async {
        final centros = _buildFictionalCentros();
        var backTapped = false;
        var refreshTapped = false;
        var createTapped = false;
        CentroTrabalho? deleted;

        await _pumpCentroTrabalhoList(
          tester,
          viewport: const Size(1280, 800),
          textScale: 1.0,
          child: _CentroTrabalhoListHarness(
            initialCentros: centros,
            initialTableView: true,
            onBack: () => backTapped = true,
            onRefresh: () => refreshTapped = true,
            onCreate: () => createTapped = true,
            onDelete: (c) => deleted = c,
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(TFPageHeader), findsOneWidget);
        expect(find.byType(TFDataTable<CentroTrabalho>), findsOneWidget);

        // 3 filtros na mesma linha horizontal
        final regTop = tester.getRect(_filterField('Regional')).top;
        final divTop = tester.getRect(_filterField('Divisão')).top;
        final segTop = tester.getRect(_filterField('Segmento')).top;
        expect((regTop - divTop).abs(), lessThanOrEqualTo(1.0));
        expect((divTop - segTop).abs(), lessThanOrEqualTo(1.0));

        // 7 colunas preservadas e fallbacks '-'
        for (final header in [
          'Centro de Trabalho',
          'Descrição',
          'GPM',
          'Regional',
          'Divisão',
          'Segmento',
          'Ações',
        ]) {
          expect(_tableText(header), findsOneWidget);
        }
        expect(_tableText('-'), findsWidgets);

        // Botões 40x40 na coluna de ações na mesma linha
        _expectThreeIconButtonsSameRow40x40(tester, centros.first, 1280.0);

        // Callbacks do cabeçalho e exclusão
        final backFinder = find.byTooltip('Voltar');
        final refreshFinder = find.widgetWithText(TFButton, 'Atualizar');
        final createFinder =
            find.widgetWithText(TFButton, 'Novo Centro de Trabalho');
        final delFirstFinder =
            find.byTooltip('Excluir "${centros.first.centroTrabalho}"');
        expect(backFinder.hitTestable(), findsOneWidget);
        expect(refreshFinder.hitTestable(), findsOneWidget);
        expect(createFinder.hitTestable(), findsOneWidget);
        expect(delFirstFinder.hitTestable(), findsOneWidget);

        await tester.tap(backFinder);
        await tester.tap(refreshFinder);
        await tester.tap(createFinder);
        await tester.tap(delFirstFinder);
        await tester.pumpAndSettle();
        expect(backTapped, isTrue);
        expect(refreshTapped, isTrue);
        expect(createTapped, isTrue);
        expect(deleted?.id, 'ct-1');

        // Fluxo de seleção no filtro multiescolha Regional
        final regionalFilter = _filterField('Regional');
        expect(regionalFilter.hitTestable(), findsOneWidget);
        await tester.tap(regionalFilter);
        await tester.pumpAndSettle();
        expect(find.byType(MultiSelectFilterDialog), findsOneWidget);
        await tester.tap(
          find.descendant(
            of: find.byType(MultiSelectFilterDialog),
            matching: find.text('Regional Norte'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Aplicar'));
        await tester.pumpAndSettle();

        expect(_tableText('BASE-NO-02'), findsOneWidget);
        expect(_tableText('BASE-SU-03'), findsNothing);

        // Busca e Limpar Filtros lado a lado na mesma linha no desktop
        final searchRect = tester.getRect(find.byType(TextFormField));
        final clearFiltersFinder =
            find.widgetWithText(TFButton, 'Limpar Filtros');
        final clearRect = tester.getRect(clearFiltersFinder);
        expect(searchRect.width, greaterThanOrEqualTo(850.0));
        expect(clearRect.left, greaterThan(searchRect.right - 0.5));

        expect(clearFiltersFinder.hitTestable(), findsOneWidget);
        await tester.tap(clearFiltersFinder);
        await tester.pumpAndSettle();
        expect(_tableText('BASE-SU-03'), findsOneWidget);
        expect(_tableText('BASE-AUX-04'), findsOneWidget);

        // Alternância Tabela -> Cards funciona no desktop no Tema Claro
        final toCardsFinder = find.byTooltip('Visualizar em Cards');
        expect(toCardsFinder.hitTestable(), findsOneWidget);
        await tester.tap(toCardsFinder);
        await tester.pumpAndSettle();
        expect(find.byType(TFDataTable<CentroTrabalho>), findsNothing);
        expect(find.byType(TFCard), findsNWidgets(4));
        _expectThreeIconButtonsSameRow40x40(tester, centros.first, 1280.0);

        final toTableFinder = find.byTooltip('Visualizar em Tabela');
        expect(toTableFinder.hitTestable(), findsOneWidget);
        await tester.tap(toTableFinder);
        await tester.pumpAndSettle();
        expect(find.byType(TFDataTable<CentroTrabalho>), findsOneWidget);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '320x640 / 200%: estados de carregamento, catálogo vazio, busca sem resultado e preservação de filtros no Limpar Busca',
      (tester) async {
        // Carregamento
        await _pumpCentroTrabalhoList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          settle: false,
          child: const _CentroTrabalhoListHarness(
            key: ValueKey('loading'),
            initialCentros: [],
            initialLoading: true,
          ),
        );
        expect(tester.takeException(), isNull);
        await _revealInVerticalPage(
          tester,
          find.text('Carregando centros de trabalho...'),
          settle: false,
        );
        expect(
          find.text('Carregando centros de trabalho...'),
          findsOneWidget,
        );

        // Catálogo vazio
        var createdFirst = false;
        await _pumpCentroTrabalhoList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          child: _CentroTrabalhoListHarness(
            key: const ValueKey('empty-catalog'),
            initialCentros: const [],
            onCreate: () => createdFirst = true,
          ),
        );
        expect(tester.takeException(), isNull);
        final createFirstFinder =
            find.widgetWithText(TFButton, 'Cadastrar Primeiro Centro');
        await _revealInVerticalPage(
          tester,
          createFirstFinder,
          requireHitTestable: true,
        );
        expect(
          find.text('Nenhum centro de trabalho cadastrado'),
          findsOneWidget,
        );
        expect(
          tester.widget<TFButton>(createFirstFinder).allowMultiline,
          isTrue,
        );
        _expectWithinHorizontalViewport(tester, createFirstFinder, 320.0);
        await tester.tap(createFirstFinder);
        await tester.pumpAndSettle();
        expect(createdFirst, isTrue);

        // Busca textual sem resultados + Limpar Busca limpa controller
        await _pumpCentroTrabalhoList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          child: _CentroTrabalhoListHarness(
            key: const ValueKey('empty-search'),
            initialCentros: _buildFictionalCentros(),
            initialSearch: 'inexistente-xyz',
          ),
        );
        expect(tester.takeException(), isNull);
        final clearSearchFinder = find.widgetWithText(TFButton, 'Limpar Busca');
        await _revealInVerticalPage(
          tester,
          clearSearchFinder,
          requireHitTestable: true,
        );
        expect(
          find.text('Nenhum centro de trabalho encontrado'),
          findsOneWidget,
        );
        expect(
          tester.widget<TFButton>(clearSearchFinder).allowMultiline,
          isTrue,
        );
        _expectWithinHorizontalViewport(tester, clearSearchFinder, 320.0);
        await tester.tap(clearSearchFinder);
        await tester.pumpAndSettle();
        expect(find.text('Nenhum centro de trabalho encontrado'), findsNothing);
        await _revealInVerticalPage(tester, find.byType(TFCard).first);
        expect(find.byType(TFCard), findsWidgets);

        // Filtro multiescolha sem resultado (busca já vazia):
        // Limpar Busca NÃO limpa filtros Regional/Divisão/Segmento;
        // Limpar Filtros limpa tudo e restaura os cards.
        await _pumpCentroTrabalhoList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          child: _CentroTrabalhoListHarness(
            key: const ValueKey('empty-filter'),
            initialCentros: _buildFictionalCentros(),
            initialSelectedRegionais: const {'Regional Norte'},
            initialSelectedDivisoes: const {_longDivisao},
          ),
        );
        expect(tester.takeException(), isNull);
        await _revealInVerticalPage(
          tester,
          clearSearchFinder,
          requireHitTestable: true,
        );
        await tester.tap(clearSearchFinder);
        await tester.pumpAndSettle();
        expect(
          find.text('Nenhum centro de trabalho encontrado'),
          findsOneWidget,
        );
        expect(find.byType(TFCard), findsNothing);

        final clearFiltersFinder =
            find.widgetWithText(TFButton, 'Limpar Filtros');
        await _revealInVerticalPage(
          tester,
          clearFiltersFinder,
          delta: -240,
          requireHitTestable: true,
        );
        await tester.tap(clearFiltersFinder);
        await tester.pumpAndSettle();
        expect(find.text('Nenhum centro de trabalho encontrado'), findsNothing);
        await _revealInVerticalPage(tester, find.byType(TFCard).first);
        expect(find.byType(TFCard), findsWidgets);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Temas Escuro e AXIA preservam árvore visual anterior e workflows intactos',
      (tester) async {
        final simpleCentros = [
          CentroTrabalho(
            id: 'ct-a',
            centroTrabalho: 'BASE-ALPHA',
            descricao: 'Base Alpha Operacional',
            regionalId: 'reg-a',
            regional: 'Regional A',
            divisaoId: 'div-a',
            divisao: 'Divisão A',
            segmentoId: 'seg-a',
            segmento: 'Segmento A',
            gpm: 101,
          ),
        ];

        final themes = <String, (ThemeData, Color)>{
          'dark': (TaskFlowTheme.dark(), TFSemanticColors.dark().background),
          'axia': (TaskFlowTheme.axia(), TFSemanticColors.axia().background),
        };

        for (final entry in themes.entries) {
          final (theme, expectedBg) = entry.value;
          var createTapped = false;
          var refreshTapped = false;
          CentroTrabalho? edited;

          // Mobile: preserva TFPageHeader + SingleChildScrollView horizontal de filtros + ListView.builder
          await _pumpCentroTrabalhoList(
            tester,
            viewport: const Size(390, 844),
            textScale: 1.0,
            theme: theme,
            child: _CentroTrabalhoListHarness(
              key: ValueKey('legacy-mobile-${entry.key}'),
              initialCentros: simpleCentros,
              onCreate: () => createTapped = true,
              onRefresh: () => refreshTapped = true,
              onEdit: (c) => edited = c,
            ),
          );

          expect(tester.takeException(), isNull);
          expect(
            tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
            expectedBg,
          );
          expect(find.byType(TFPageHeader), findsOneWidget);
          expect(find.byType(CustomScrollView), findsNothing);
          expect(find.byType(SingleChildScrollView), findsOneWidget);
          expect(find.byType(TFCard), findsOneWidget);

          await tester.tap(find.widgetWithText(TFButton, 'Atualizar'));
          await tester.tap(
            find.widgetWithText(TFButton, 'Novo Centro de Trabalho'),
          );
          await tester.tap(find.byTooltip('Editar "BASE-ALPHA"'));
          await tester.pumpAndSettle();
          expect(refreshTapped, isTrue);
          expect(createTapped, isTrue);
          expect(edited?.id, 'ct-a');

          // Desktop: preserva TFPageHeader + TFDataTable
          await _pumpCentroTrabalhoList(
            tester,
            viewport: const Size(1280, 800),
            textScale: 1.0,
            theme: theme,
            child: _CentroTrabalhoListHarness(
              key: ValueKey('legacy-desktop-${entry.key}'),
              initialCentros: simpleCentros,
              initialTableView: true,
            ),
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(TFPageHeader), findsOneWidget);
          expect(find.byType(TFDataTable<CentroTrabalho>), findsOneWidget);
        }
      },
    );

    test('helpers puros preservam ordenação de opções, escopo de filtro e vínculos', () {
      final centros = _buildFictionalCentros();

      expect(
        CentroTrabalhoListViewPresentation.uniqueRegionais(centros),
        [
          _longRegional,
          'Regional Norte',
          'Regional Sul',
        ],
      );
      expect(
        CentroTrabalhoListViewPresentation.uniqueDivisoes(centros),
        [
          'Divisão Transmissão Norte',
          _longDivisao,
        ],
      );
      expect(
        CentroTrabalhoListViewPresentation.uniqueSegmentos(centros),
        [
          'Linhas de Transmissão',
          _longSegmento,
        ],
      );

      // Preserva ordem original dos dados
      final allFiltered = CentroTrabalhoListViewPresentation.applyFilter(
        source: centros,
        rawQuery: '',
      );
      expect(allFiltered.map((c) => c.id).toList(), ['ct-1', 'ct-2', 'ct-3', 'ct-4']);

      // Busca por GPM e descrição
      expect(
        CentroTrabalhoListViewPresentation.applyFilter(
          source: centros,
          rawQuery: '2050',
        ).map((c) => c.id).toList(),
        ['ct-2'],
      );

      // Vínculos formatados e fallback 'Nenhum'
      expect(
        CentroTrabalhoListViewPresentation.vinculosDescricao(centros[1]),
        'Regional: Regional Norte, Divisão: Divisão Transmissão Norte, Segmento: Linhas de Transmissão',
      );
      expect(
        CentroTrabalhoListViewPresentation.vinculosDescricao(centros[3]),
        'Nenhum',
      );
    });
  });
}
