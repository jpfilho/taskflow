import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/empresa.dart';
import 'package:task2026/widgets/empresa_list_view.dart';

List<Empresa> _buildDummyEmpresas() {
  return [
    Empresa(
      id: 'emp-1',
      empresa:
          'Companhia Energética Meridional de Infraestrutura, Manutenção Integrada e Operações de Alta Tensão S.A.',
      regionalId: 'reg-1',
      regional:
          'Regional Metropolitana Sudeste - Operação Integrada de Alta Tensão',
      divisaoId: 'div-1',
      divisao:
          'Divisão de Engenharia de Manutenção Integrada e Operação de Subestações de Extra Alta Tensão',
      tipo: 'TERCEIRA',
    ),
    Empresa(
      id: 'emp-2',
      empresa: 'Energia Norte Transmissão Própria S.A.',
      regionalId: 'reg-2',
      regional: 'Regional Norte',
      divisaoId: 'div-2',
      divisao: 'Divisão de Transmissão Norte',
      tipo: 'PROPRIA',
    ),
    Empresa(
      id: 'emp-3',
      empresa: 'Sul Linhas e Serviços Especializados Ltda.',
      regionalId: 'reg-3',
      regional: 'Regional Sul',
      divisaoId: 'div-3',
      divisao: 'Divisão Operacional Sul',
      tipo: 'TERCEIRA',
    ),
    Empresa(
      id: 'emp-4',
      empresa: 'Planalto Operações Elétricas Integradas S.A.',
      regionalId: 'reg-4',
      regional: 'Regional Centro-Oeste',
      divisaoId: 'div-4',
      divisao: 'Divisão Planalto',
      tipo: 'PROPRIA',
    ),
  ];
}

class _EmpresaListTestHarness extends StatefulWidget {
  final List<Empresa> initialEmpresas;
  final bool initialLoading;
  final Set<String> initialSelectedRegionais;
  final Set<String> initialSelectedDivisoes;
  final Set<String> initialSelectedTipos;
  final String initialSearch;
  final VoidCallback? onBack;
  final VoidCallback? onCreate;
  final VoidCallback? onRefresh;
  final ValueChanged<Empresa>? onEdit;
  final ValueChanged<Empresa>? onDuplicate;
  final ValueChanged<Empresa>? onDelete;

  const _EmpresaListTestHarness({
    super.key,
    required this.initialEmpresas,
    this.initialLoading = false,
    this.initialSelectedRegionais = const {},
    this.initialSelectedDivisoes = const {},
    this.initialSelectedTipos = const {},
    this.initialSearch = '',
    this.onBack,
    this.onCreate,
    this.onRefresh,
    this.onEdit,
    this.onDuplicate,
    this.onDelete,
  });

  @override
  State<_EmpresaListTestHarness> createState() =>
      _EmpresaListTestHarnessState();
}

class _EmpresaListTestHarnessState extends State<_EmpresaListTestHarness> {
  late final TextEditingController _searchController;
  late List<Empresa> _empresas;
  late List<Empresa> _filteredEmpresas;
  late bool _isLoading;
  bool _isTableView = true;
  late Set<String> _selectedRegionais;
  late Set<String> _selectedDivisoes;
  late Set<String> _selectedTipos;

  @override
  void initState() {
    super.initState();
    _empresas = List<Empresa>.from(widget.initialEmpresas);
    _isLoading = widget.initialLoading;
    _selectedRegionais = Set<String>.from(widget.initialSelectedRegionais);
    _selectedDivisoes = Set<String>.from(widget.initialSelectedDivisoes);
    _selectedTipos = Set<String>.from(widget.initialSelectedTipos);
    _searchController = TextEditingController(text: widget.initialSearch);
    _filteredEmpresas = _applyFilter(_empresas);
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
      _selectedTipos.isNotEmpty ||
      _searchController.text.trim().isNotEmpty;

  List<String> _getUniqueRegionais() {
    return _empresas
        .map((e) => e.regional.trim())
        .where((r) => r.isNotEmpty && r != '-')
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _getUniqueDivisoes() {
    return _empresas
        .map((e) => e.divisao.trim())
        .where((d) => d.isNotEmpty && d != '-')
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _getUniqueTipos() {
    return _empresas
        .map((e) => e.tipo.trim())
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  List<Empresa> _applyFilter(List<Empresa> list) {
    final query = _searchController.text.trim().toLowerCase();

    return list.where((e) {
      final regStr = e.regional.trim();
      final divStr = e.divisao.trim();
      final tipoStr = e.tipo.trim();

      if (_selectedRegionais.isNotEmpty &&
          !_selectedRegionais.contains(regStr)) {
        return false;
      }
      if (_selectedDivisoes.isNotEmpty && !_selectedDivisoes.contains(divStr)) {
        return false;
      }
      if (_selectedTipos.isNotEmpty && !_selectedTipos.contains(tipoStr)) {
        return false;
      }

      if (query.isNotEmpty) {
        final matchEmp = e.empresa.toLowerCase().contains(query);
        final matchReg = regStr.toLowerCase().contains(query);
        final matchDiv = divStr.toLowerCase().contains(query);
        final matchTipo = tipoStr.toLowerCase().contains(query);
        if (!matchEmp && !matchReg && !matchDiv && !matchTipo) return false;
      }

      return true;
    }).toList();
  }

  void _onSearchChanged() {
    setState(() {
      _filteredEmpresas = _applyFilter(_empresas);
    });
  }

  void _clearAllFilters() {
    setState(() {
      _selectedRegionais.clear();
      _selectedDivisoes.clear();
      _selectedTipos.clear();
      _searchController.clear();
      _filteredEmpresas = _applyFilter(_empresas);
    });
  }

  @override
  Widget build(BuildContext context) {
    return EmpresaListViewPresentation(
      searchController: _searchController,
      isLoading: _isLoading,
      isTableView: _isTableView,
      hasAnyEmpresas: _empresas.isNotEmpty,
      filteredEmpresas: _filteredEmpresas,
      hasActiveFilters: _hasActiveFilters,
      selectedRegionais: _selectedRegionais,
      selectedDivisoes: _selectedDivisoes,
      selectedTipos: _selectedTipos,
      availableRegionais: _getUniqueRegionais(),
      availableDivisoes: _getUniqueDivisoes(),
      availableTipos: _getUniqueTipos(),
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
          _filteredEmpresas = _applyFilter(_empresas);
        });
      },
      onDivisoesChanged: (values) {
        setState(() {
          _selectedDivisoes = values;
          _filteredEmpresas = _applyFilter(_empresas);
        });
      },
      onTiposChanged: (values) {
        setState(() {
          _selectedTipos = values;
          _filteredEmpresas = _applyFilter(_empresas);
        });
      },
      onEdit: widget.onEdit ?? (_) {},
      onDuplicate: widget.onDuplicate ?? (_) {},
      onDelete: widget.onDelete ?? (_) {},
    );
  }
}

Future<void> _pumpEmpresaList(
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
  double delta = 220.0,
  bool settle = true,
}) async {
  await tester.scrollUntilVisible(
    finder,
    delta,
    scrollable: _verticalScrollableFinder(),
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
  group('UI-CONF-002.04L — Lista de Empresas (Tema Claro)', () {
    testWidgets(
      '320x640 / 200%: preserva espaço da busca após filtragem, filtros visíveis, texto longo e ações alcançáveis sem overflow',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        final empresas = _buildDummyEmpresas();
        var createCount = 0;
        var refreshCount = 0;
        Empresa? edited;
        Empresa? duplicated;
        Empresa? deleted;

        await _pumpEmpresaList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          child: _EmpresaListTestHarness(
            initialEmpresas: empresas,
            onCreate: () => createCount++,
            onRefresh: () => refreshCount++,
            onEdit: (e) => edited = e,
            onDuplicate: (e) => duplicated = e,
            onDelete: (e) => deleted = e,
          ),
        );

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);

        // Valida Tema Claro ativo
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, TFSemanticColors.light().background);

        // Cabeçalho e ação principal dentro de 320px sem corte
        expect(find.text('Cadastro de Empresas'), findsOneWidget);
        expect(
          find.text(
            'Gerenciamento de empresas prestadoras e parceiras operacionais',
          ),
          findsOneWidget,
        );
        final createButtonFinder =
            find.widgetWithText(TFButton, 'Nova Empresa');
        expect(createButtonFinder, findsOneWidget);
        expect(tester.widget<TFButton>(createButtonFinder).allowMultiline, isTrue);
        _expectWithinHorizontalViewport(
          tester,
          find.text('Cadastro de Empresas'),
          320,
        );
        _expectWithinHorizontalViewport(tester, createButtonFinder, 320);

        await tester.ensureVisible(createButtonFinder);
        await tester.pumpAndSettle();
        await tester.tap(createButtonFinder);
        await tester.pumpAndSettle();
        expect(createCount, 1);

        // Botões secundários do cabeçalho ficam lado a lado em 40x40
        final toggleViewFinder = find.byTooltip('Visualizar em Lista');
        final refreshFinder = find.byTooltip('Recarregar empresas');
        expect(toggleViewFinder, findsOneWidget);
        expect(refreshFinder, findsOneWidget);
        final toggleRect = tester.getRect(toggleViewFinder);
        final refreshRect = tester.getRect(refreshFinder);
        expect(toggleRect.width, 40.0);
        expect(toggleRect.height, 40.0);
        expect(refreshRect.width, 40.0);
        expect(refreshRect.height, 40.0);
        expect((refreshRect.top - toggleRect.top).abs(), lessThanOrEqualTo(1.0));
        expect(refreshRect.left, greaterThanOrEqualTo(toggleRect.right));
        _expectWithinHorizontalViewport(tester, toggleViewFinder, 320);
        _expectWithinHorizontalViewport(tester, refreshFinder, 320);

        await tester.ensureVisible(refreshFinder);
        await tester.pumpAndSettle();
        await tester.tap(refreshFinder);
        await tester.pumpAndSettle();
        expect(refreshCount, 1);

        // Campo de busca não é comprimido após ativar filtragem
        final searchFieldFinder = find.byType(TextFormField);
        await _revealInVerticalPage(tester, searchFieldFinder);
        final editableFinder = find.byType(EditableText);
        final fieldWidthBefore = tester.getSize(searchFieldFinder).width;
        final editableWidthBefore = tester.getSize(editableFinder).width;
        expect(fieldWidthBefore, greaterThanOrEqualTo(280.0));
        expect(editableWidthBefore, greaterThanOrEqualTo(200.0));

        await tester.enterText(searchFieldFinder, 'Meridional');
        await tester.pumpAndSettle();

        final fieldWidthAfter = tester.getSize(searchFieldFinder).width;
        final editableWidthAfter = tester.getSize(editableFinder).width;
        expect(fieldWidthAfter, greaterThanOrEqualTo(fieldWidthBefore - 1.0));
        expect(
          editableWidthAfter,
          greaterThanOrEqualTo(editableWidthBefore - 1.0),
        );

        final clearFiltersFinder =
            find.widgetWithText(TFButton, 'Limpar Filtros');
        expect(clearFiltersFinder, findsOneWidget);
        expect(tester.widget<TFButton>(clearFiltersFinder).allowMultiline, isTrue);

        final searchRect = tester.getRect(searchFieldFinder);
        final clearRect = tester.getRect(clearFiltersFinder);
        expect(clearRect.top, greaterThanOrEqualTo(searchRect.bottom));
        _expectWithinHorizontalViewport(tester, clearFiltersFinder, 320);

        // Todos os 3 filtros permanecem dentro de 320px sem corte lateral
        for (final label in ['Regional', 'Divisão', 'Tipo']) {
          final filterLabelFinder = find.descendant(
            of: find.byType(TFMultiSelectFilterField),
            matching: find.text(label),
          );
          expect(filterLabelFinder, findsOneWidget);
          _expectWithinHorizontalViewport(tester, filterLabelFinder, 320);
        }

        // Conteúdo filtrado continua acessível abaixo da barra com texto longo e ações
        final longCompanyFinder = find.text(empresas.first.empresa);
        await _revealInVerticalPage(tester, longCompanyFinder);
        _expectWithinHorizontalViewport(tester, longCompanyFinder, 320);

        final longRegionalFinder =
            find.text('Regional: ${empresas.first.regional}');
        await _revealInVerticalPage(tester, longRegionalFinder);
        _expectWithinHorizontalViewport(tester, longRegionalFinder, 320);

        final longDivisaoFinder =
            find.text('Divisão: ${empresas.first.divisao}');
        await _revealInVerticalPage(tester, longDivisaoFinder);
        _expectWithinHorizontalViewport(tester, longDivisaoFinder, 320);

        final editCardFinder = find.widgetWithText(TFButton, 'Editar').first;
        await _revealInVerticalPage(tester, editCardFinder);
        expect(tester.widget<TFButton>(editCardFinder).allowMultiline, isTrue);
        _expectWithinHorizontalViewport(tester, editCardFinder, 320);
        await tester.tap(editCardFinder);
        await tester.pumpAndSettle();
        expect(edited?.id, 'emp-1');
        expect(edited?.regionalId, 'reg-1');
        expect(edited?.divisaoId, 'div-1');

        final duplicateFinder = find.byTooltip('Duplicar').first;
        await _revealInVerticalPage(tester, duplicateFinder);
        _expectWithinHorizontalViewport(tester, duplicateFinder, 320);
        await tester.tap(duplicateFinder);
        await tester.pumpAndSettle();
        expect(duplicated?.id, 'emp-1');

        final deleteFinder = find.byTooltip('Excluir').first;
        await _revealInVerticalPage(tester, deleteFinder);
        _expectWithinHorizontalViewport(tester, deleteFinder, 320);
        await tester.tap(deleteFinder);
        await tester.pumpAndSettle();
        expect(deleted?.id, 'emp-1');

        // Limpar Filtros restaura toda a lista
        await _revealInVerticalPage(tester, clearFiltersFinder, delta: -220.0);
        await tester.tap(clearFiltersFinder);
        await tester.pumpAndSettle();
        expect(clearFiltersFinder, findsNothing);
        await _revealInVerticalPage(tester, find.text(empresas[1].empresa));
        expect(find.text(empresas[1].empresa), findsOneWidget);

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '390x844 / 160%: busca sem compressão com filtros ativos, 3 filtros visíveis e cards legíveis',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        final empresas = _buildDummyEmpresas();
        Empresa? edited;

        await _pumpEmpresaList(
          tester,
          viewport: const Size(390, 844),
          textScale: 1.6,
          child: _EmpresaListTestHarness(
            initialEmpresas: empresas,
            initialSelectedRegionais: const {
              'Regional Metropolitana Sudeste - Operação Integrada de Alta Tensão',
              'Regional Sul',
            },
            initialSelectedDivisoes: const {
              'Divisão de Engenharia de Manutenção Integrada e Operação de Subestações de Extra Alta Tensão',
              'Divisão Operacional Sul',
            },
            initialSelectedTipos: const {'TERCEIRA'},
            onEdit: (e) => edited = e,
          ),
        );

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);

        // Busca mantém largura ampla mesmo com múltiplos filtros ativos
        final searchFieldFinder = find.byType(TextFormField);
        final clearFiltersFinder =
            find.widgetWithText(TFButton, 'Limpar Filtros');
        final searchRect = tester.getRect(searchFieldFinder);
        final clearRect = tester.getRect(clearFiltersFinder);
        expect(searchRect.width, greaterThanOrEqualTo(340.0));
        expect(clearRect.top, greaterThanOrEqualTo(searchRect.bottom));
        _expectWithinHorizontalViewport(tester, clearFiltersFinder, 390);

        // Os 3 filtros multiescolha cabem dentro de 390px sem corte horizontal
        for (final label in ['Regional', 'Divisão', 'Tipo']) {
          final filterLabelFinder = find.descendant(
            of: find.byType(TFMultiSelectFilterField),
            matching: find.text(label),
          );
          expect(filterLabelFinder, findsOneWidget);
          _expectWithinHorizontalViewport(tester, filterLabelFinder, 390);
        }
        expect(find.text('2 selecionados'), findsNWidgets(2));
        expect(find.text('TERCEIRA'), findsOneWidget);

        // Cards filtrados exibem dados longos e permitem editar
        await _revealInVerticalPage(tester, find.text(empresas.first.empresa));
        expect(find.byType(TFCard), findsWidgets);
        _expectWithinHorizontalViewport(
          tester,
          find.text(empresas.first.empresa),
          390,
        );

        final editFinder = find.widgetWithText(TFButton, 'Editar').first;
        await _revealInVerticalPage(tester, editFinder);
        _expectWithinHorizontalViewport(tester, editFinder, 390);
        await tester.tap(editFinder);
        await tester.pumpAndSettle();
        expect(edited?.id, 'emp-1');

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '768x1024 / 160%: tabela com 5 colunas e ações alcançáveis sem corte lateral, busca ampla e alternância lista/tabela',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        final empresas = _buildDummyEmpresas();
        Empresa? edited;
        Empresa? duplicated;
        Empresa? deleted;

        await _pumpEmpresaList(
          tester,
          viewport: const Size(768, 1024),
          textScale: 1.6,
          child: _EmpresaListTestHarness(
            initialEmpresas: empresas,
            initialSelectedRegionais: const {
              'Regional Metropolitana Sudeste - Operação Integrada de Alta Tensão',
              'Regional Norte',
            },
            onEdit: (e) => edited = e,
            onDuplicate: (e) => duplicated = e,
            onDelete: (e) => deleted = e,
          ),
        );

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
        expect(find.byType(TFDataTable<Empresa>), findsOneWidget);

        // Busca mantém área confortável mesmo com Limpar Filtros ativo
        final searchRect = tester.getRect(find.byType(TextFormField));
        expect(searchRect.width, greaterThanOrEqualTo(350.0));

        // Todos os 3 filtros dentro de 768px
        for (final label in ['Regional', 'Divisão', 'Tipo']) {
          final filterFinder = find.descendant(
            of: find.byType(TFMultiSelectFilterField),
            matching: find.text(label),
          );
          expect(filterFinder, findsOneWidget);
          _expectWithinHorizontalViewport(tester, filterFinder, 768);
        }

        // Cabeçalhos preservados da tabela cabem dentro dos 768px
        for (final header in ['Empresa', 'Regional', 'Divisão', 'Tipo', 'Ações']) {
          final headerFinder = find.descendant(
            of: find.byType(TFDataTable<Empresa>),
            matching: find.text(header),
          );
          expect(headerFinder, findsOneWidget);
          _expectWithinHorizontalViewport(tester, headerFinder, 768);
        }

        // Dados e badges visíveis na tabela
        expect(find.text(empresas[0].empresa), findsOneWidget);
        expect(find.text('Terceira'), findsOneWidget);
        expect(find.text('Própria'), findsOneWidget);

        // Todas as 3 ações da linha estão dentro de 768px e acionáveis
        final editAction = find.byTooltip('Editar empresa').first;
        final duplicateAction = find.byTooltip('Duplicar empresa').first;
        final deleteAction = find.byTooltip('Excluir empresa').first;
        _expectWithinHorizontalViewport(tester, editAction, 768);
        _expectWithinHorizontalViewport(tester, duplicateAction, 768);
        _expectWithinHorizontalViewport(tester, deleteAction, 768);

        await tester.ensureVisible(editAction);
        await tester.tap(editAction);
        await tester.pumpAndSettle();
        expect(edited?.id, 'emp-1');

        await tester.ensureVisible(duplicateAction);
        await tester.tap(duplicateAction);
        await tester.pumpAndSettle();
        expect(duplicated?.id, 'emp-1');

        await tester.ensureVisible(deleteAction);
        await tester.tap(deleteAction);
        await tester.pumpAndSettle();
        expect(deleted?.id, 'emp-1');

        // Alternância para lista (cards) e retorno para tabela
        final toListButton = find.byTooltip('Visualizar em Lista');
        await _revealInVerticalPage(tester, toListButton, delta: -220.0);
        await tester.tap(toListButton);
        await tester.pumpAndSettle();
        expect(find.byType(TFDataTable<Empresa>), findsNothing);
        expect(find.byType(TFCard), findsWidgets);

        final toTableButton = find.byTooltip('Visualizar em Tabela');
        await tester.ensureVisible(toTableButton);
        await tester.tap(toTableButton);
        await tester.pumpAndSettle();
        expect(find.byType(TFDataTable<Empresa>), findsOneWidget);

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '1440x900 / 100%: reutiliza TFPageHeader, preserva colunas, ordenação, filtros em linha, busca ampla e ações',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        final empresas = _buildDummyEmpresas();
        var backTapped = false;
        var refreshTapped = false;
        var createTapped = false;
        Empresa? edited;
        Empresa? duplicated;
        Empresa? deleted;

        await _pumpEmpresaList(
          tester,
          viewport: const Size(1440, 900),
          textScale: 1.0,
          child: _EmpresaListTestHarness(
            initialEmpresas: empresas,
            initialSearch: 'a',
            onBack: () => backTapped = true,
            onRefresh: () => refreshTapped = true,
            onCreate: () => createTapped = true,
            onEdit: (e) => edited = e,
            onDuplicate: (e) => duplicated = e,
            onDelete: (e) => deleted = e,
          ),
        );

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
        expect(find.byType(TFPageHeader), findsOneWidget);
        expect(find.byType(TFDataTable<Empresa>), findsOneWidget);

        // Busca e Limpar Filtros na mesma linha com ampla largura de digitação
        final searchRect = tester.getRect(find.byType(TextFormField));
        final clearRect =
            tester.getRect(find.widgetWithText(TFButton, 'Limpar Filtros'));
        expect(searchRect.width, greaterThanOrEqualTo(900.0));
        expect(clearRect.left, greaterThan(searchRect.right));

        // 3 filtros na mesma linha dentro de 1440px
        final regRect = tester.getRect(
          find.descendant(
            of: find.byType(TFMultiSelectFilterField),
            matching: find.text('Regional'),
          ),
        );
        final divRect = tester.getRect(
          find.descendant(
            of: find.byType(TFMultiSelectFilterField),
            matching: find.text('Divisão'),
          ),
        );
        final tipoRect = tester.getRect(
          find.descendant(
            of: find.byType(TFMultiSelectFilterField),
            matching: find.text('Tipo'),
          ),
        );
        expect(divRect.left, greaterThan(regRect.right));
        expect(tipoRect.left, greaterThan(divRect.right));
        expect(tipoRect.right, lessThanOrEqualTo(1440.0));

        // Nomes de colunas e ordenação dos dados preservados
        for (final header in ['Empresa', 'Regional', 'Divisão', 'Tipo', 'Ações']) {
          expect(
            find.descendant(
              of: find.byType(TFDataTable<Empresa>),
              matching: find.text(header),
            ),
            findsOneWidget,
          );
        }
        final row0Dy = tester.getTopLeft(find.text(empresas[0].empresa)).dy;
        final row1Dy = tester.getTopLeft(find.text(empresas[1].empresa)).dy;
        final row2Dy = tester.getTopLeft(find.text(empresas[2].empresa)).dy;
        expect(row0Dy, lessThan(row1Dy));
        expect(row1Dy, lessThan(row2Dy));

        // Ações de cabeçalho e linha preservadas
        await tester.tap(find.byTooltip('Voltar'));
        await tester.tap(find.byTooltip('Recarregar empresas'));
        await tester.tap(find.widgetWithText(TFButton, 'Nova Empresa'));
        await tester.tap(find.byTooltip('Editar empresa').first);
        await tester.tap(find.byTooltip('Duplicar empresa').first);
        await tester.tap(find.byTooltip('Excluir empresa').first);
        await tester.pumpAndSettle();

        expect(backTapped, isTrue);
        expect(refreshTapped, isTrue);
        expect(createTapped, isTrue);
        expect(edited?.id, 'emp-1');
        expect(duplicated?.id, 'emp-1');
        expect(deleted?.id, 'emp-1');

        // Alternância tabela/lista em 1440/100%
        await tester.tap(find.byTooltip('Visualizar em Lista'));
        await tester.pumpAndSettle();
        expect(find.byType(TFCard), findsWidgets);
        await tester.tap(find.byTooltip('Visualizar em Tabela'));
        await tester.pumpAndSettle();
        expect(find.byType(TFDataTable<Empresa>), findsOneWidget);

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Estados de carregamento, vazio inicial e vazio por busca ou filtro em 320x640 / 200%',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        // Carregamento
        await _pumpEmpresaList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          settle: false,
          child: const _EmpresaListTestHarness(
            key: ValueKey('loading'),
            initialEmpresas: [],
            initialLoading: true,
          ),
        );
        await _revealInVerticalPage(
          tester,
          find.text('Carregando empresas cadastradas...'),
          settle: false,
        );
        expect(
          find.text('Carregando empresas cadastradas...'),
          findsOneWidget,
        );
        expect(errors, isEmpty);

        // Estado vazio inicial (sem empresas cadastradas)
        var createdFirst = false;
        await _pumpEmpresaList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          child: _EmpresaListTestHarness(
            key: const ValueKey('empty-catalog'),
            initialEmpresas: const [],
            onCreate: () => createdFirst = true,
          ),
        );
        await _revealInVerticalPage(
          tester,
          find.text('Nenhuma empresa cadastrada'),
        );
        expect(find.text('Nenhuma empresa cadastrada'), findsOneWidget);
        final createFirstFinder =
            find.widgetWithText(TFButton, 'Cadastrar Primeira Empresa');
        await _revealInVerticalPage(tester, createFirstFinder);
        expect(
          tester.widget<TFButton>(createFirstFinder).allowMultiline,
          isTrue,
        );
        _expectWithinHorizontalViewport(tester, createFirstFinder, 320);
        await tester.tap(createFirstFinder);
        await tester.pumpAndSettle();
        expect(createdFirst, isTrue);

        // Estado vazio por busca textual e recuperação via Limpar Busca
        await _pumpEmpresaList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          child: _EmpresaListTestHarness(
            key: const ValueKey('empty-search'),
            initialEmpresas: _buildDummyEmpresas(),
            initialSearch: 'termo-inexistente-xyz',
          ),
        );
        await _revealInVerticalPage(
          tester,
          find.text('Nenhuma empresa encontrada'),
        );
        final clearSearchFinder = find.widgetWithText(TFButton, 'Limpar Busca');
        await _revealInVerticalPage(tester, clearSearchFinder);
        expect(
          tester.widget<TFButton>(clearSearchFinder).allowMultiline,
          isTrue,
        );
        _expectWithinHorizontalViewport(tester, clearSearchFinder, 320);
        await tester.tap(clearSearchFinder);
        await tester.pumpAndSettle();
        expect(find.text('Nenhuma empresa encontrada'), findsNothing);
        await _revealInVerticalPage(tester, find.byType(TFCard).first);
        expect(find.byType(TFCard), findsWidgets);

        // Estado vazio causado apenas por combinação de filtros multiescolha
        await _pumpEmpresaList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          child: _EmpresaListTestHarness(
            key: const ValueKey('empty-multiselect'),
            initialEmpresas: _buildDummyEmpresas(),
            initialSelectedRegionais: const {'Regional Norte'},
            initialSelectedTipos: const {'TERCEIRA'},
          ),
        );
        await _revealInVerticalPage(
          tester,
          find.text('Nenhuma empresa encontrada'),
        );
        final clearFromEmptyFinder =
            find.widgetWithText(TFButton, 'Limpar Busca');
        await _revealInVerticalPage(tester, clearFromEmptyFinder);
        await tester.tap(clearFromEmptyFinder);
        await tester.pumpAndSettle();
        expect(find.text('Nenhuma empresa encontrada'), findsNothing);
        await _revealInVerticalPage(tester, find.byType(TFCard).first);
        expect(find.byType(TFCard), findsWidgets);

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Temas Dark e AXIA mantêm apresentação legada inalterada',
      (tester) async {
        final simpleEmpresas = [
          Empresa(
            id: 'emp-a',
            empresa: 'Empresa Alpha',
            regionalId: 'reg-a',
            regional: 'Regional A',
            divisaoId: 'div-a',
            divisao: 'Divisão A',
            tipo: 'PROPRIA',
          ),
          Empresa(
            id: 'emp-b',
            empresa: 'Empresa Beta',
            regionalId: 'reg-b',
            regional: 'Regional B',
            divisaoId: 'div-b',
            divisao: 'Divisão B',
            tipo: 'TERCEIRA',
          ),
        ];

        final themes = <String, ThemeData>{
          'dark': TaskFlowTheme.dark(),
          'axia': TaskFlowTheme.axia(),
        };

        for (final entry in themes.entries) {
          await _pumpEmpresaList(
            tester,
            viewport: const Size(1440, 900),
            textScale: 1.0,
            theme: entry.value,
            child: _EmpresaListTestHarness(
              key: ValueKey('legacy-${entry.key}'),
              initialEmpresas: simpleEmpresas,
            ),
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(TFStatusBadge), findsNWidgets(2));
        }
      },
    );
  });
}
