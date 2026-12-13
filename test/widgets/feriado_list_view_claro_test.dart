import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/feriado.dart';
import 'package:task2026/widgets/feriado_list_view.dart';

List<Feriado> _buildFictionalFeriados() {
  final timestamp = DateTime(2026, 1, 1, 8, 0);
  return [
    Feriado(
      id: 'fer-01',
      data: DateTime(2026, 1, 1),
      descricao:
          'Confraternização Universal — Recesso Corporativo Integrado de Virada de Ano',
      tipo: 'NACIONAL',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    Feriado(
      id: 'fer-02',
      data: DateTime(2026, 2, 17),
      descricao: 'Aniversário Municipal de Emancipação Histórico-Administrativa',
      tipo: 'MUNICIPAL',
      pais: 'Brasil',
      estado: 'Minas Gerais',
      cidade: 'São Sebastião do Paraíso',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    Feriado(
      id: 'fer-03',
      data: DateTime(2026, 4, 21),
      descricao: 'Tiradentes',
      tipo: 'NACIONAL',
      pais: 'Brasil',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    Feriado(
      id: 'fer-04',
      data: DateTime(2026, 5, 1),
      descricao: 'Dia Mundial do Trabalho',
      tipo: 'NACIONAL',
      pais: 'Brasil',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    Feriado(
      id: 'fer-05',
      data: DateTime(2026, 6, 4),
      descricao: 'Corpus Christi',
      tipo: 'MUNICIPAL',
      pais: 'Brasil',
      estado: 'São Paulo',
      cidade: 'Campinas',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    Feriado(
      id: 'fer-06',
      data: DateTime(2026, 7, 9),
      descricao: 'Revolução Constitucionalista',
      tipo: 'ESTADUAL',
      pais: 'Brasil',
      estado: 'São Paulo',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    Feriado(
      id: 'fer-07',
      data: DateTime(2026, 8, 15),
      descricao: 'Adesão do Pará à Independência',
      tipo: 'ESTADUAL',
      pais: 'Brasil',
      estado: 'Pará',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    Feriado(
      id: 'fer-08',
      data: DateTime(2026, 9, 7),
      descricao: 'Independência do Brasil',
      tipo: 'NACIONAL',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    Feriado(
      id: 'fer-09',
      data: DateTime(2026, 9, 20),
      descricao: 'Dia do Gaúcho',
      tipo: 'ESTADUAL',
      pais: 'Brasil',
      estado: 'Rio Grande do Sul',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    Feriado(
      id: 'fer-10',
      data: DateTime(2026, 10, 12),
      descricao: 'Nossa Senhora Aparecida',
      tipo: 'NACIONAL',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    Feriado(
      id: 'fer-11',
      data: DateTime(2026, 11, 2),
      descricao: 'Finados',
      tipo: 'NACIONAL',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    Feriado(
      id: 'fer-12',
      data: DateTime(2026, 12, 25),
      descricao: 'Natal',
      tipo: 'NACIONAL',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
  ];
}

class _FeriadoListClaroHarness extends StatefulWidget {
  final List<Feriado> initialFeriados;
  final bool isLoading;
  final VoidCallback? onBack;
  final VoidCallback? onCreate;
  final VoidCallback? onRefresh;
  final ValueChanged<Feriado>? onEdit;
  final ValueChanged<Feriado>? onDelete;

  const _FeriadoListClaroHarness({
    super.key,
    required this.initialFeriados,
    this.isLoading = false,
    this.onBack,
    this.onCreate,
    this.onRefresh,
    this.onEdit,
    this.onDelete,
  });

  @override
  State<_FeriadoListClaroHarness> createState() =>
      _FeriadoListClaroHarnessState();
}

class _FeriadoListClaroHarnessState extends State<_FeriadoListClaroHarness> {
  static const int _itemsPerPage = 10;

  final TextEditingController _searchController = TextEditingController();
  late List<Feriado> _filteredFeriados;
  bool _isTableView = true;
  int _currentPage = 1;

  @override
  void initState() {
    super.initState();
    _filteredFeriados = _filterFeriados(widget.initialFeriados);
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void didUpdateWidget(covariant _FeriadoListClaroHarness oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialFeriados != widget.initialFeriados) {
      _filteredFeriados = _filterFeriados(widget.initialFeriados);
      _currentPage = 1;
    }
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  List<Feriado> _filterFeriados(List<Feriado> source) {
    final query = _searchController.text;
    if (query.trim().isEmpty) {
      return List<Feriado>.of(source);
    }
    return source
        .where((f) => FeriadoListContent.matchesSearch(f, query))
        .toList();
  }

  void _onSearchChanged() {
    setState(() {
      _filteredFeriados = _filterFeriados(widget.initialFeriados);
      _currentPage = 1;
    });
  }

  int get _totalPages =>
      (_filteredFeriados.length / _itemsPerPage).ceil().clamp(1, 9999);

  List<Feriado> get _paginatedFeriados {
    final startIndex = (_currentPage - 1) * _itemsPerPage;
    final endIndex =
        (startIndex + _itemsPerPage).clamp(0, _filteredFeriados.length);
    if (startIndex >= _filteredFeriados.length) return const [];
    return _filteredFeriados.sublist(startIndex, endIndex);
  }

  @override
  Widget build(BuildContext context) {
    return FeriadoListContent(
      hasAnyFeriados: widget.initialFeriados.isNotEmpty,
      filteredFeriados: _filteredFeriados,
      paginatedFeriados: _paginatedFeriados,
      isLoading: widget.isLoading,
      isTableView: _isTableView,
      searchController: _searchController,
      currentPage: _currentPage,
      totalPages: _totalPages,
      onBack: widget.onBack ?? () {},
      onCreate: widget.onCreate ?? () {},
      onToggleView: () => setState(() => _isTableView = !_isTableView),
      onRefresh: widget.onRefresh ?? () {},
      onClearSearch: () => _searchController.clear(),
      onEdit: widget.onEdit ?? (_) {},
      onDelete: widget.onDelete ?? (_) {},
      onPreviousPage:
          _currentPage > 1 ? () => setState(() => _currentPage--) : null,
      onNextPage: _currentPage < _totalPages
          ? () => setState(() => _currentPage++)
          : null,
    );
  }
}

Future<void> _pumpFeriadoViewport(
  WidgetTester tester, {
  required Size size,
  required double textScale,
  required Widget child,
  ThemeData? theme,
  bool settle = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? TaskFlowTheme.light(),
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
  double delta = 240.0,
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

void _expectSameLineIconButtons40x40(
  WidgetTester tester,
  Finder leftFinder,
  Finder rightFinder,
  double viewportWidth,
) {
  final leftRect = tester.getRect(leftFinder);
  final rightRect = tester.getRect(rightFinder);
  expect(leftRect.size, const Size(40.0, 40.0));
  expect(rightRect.size, const Size(40.0, 40.0));
  expect(rightRect.top, closeTo(leftRect.top, 0.5));
  expect(rightRect.left, greaterThan(leftRect.right));
  expect(leftRect.overlaps(rightRect), isFalse);
  expect(leftRect.left, greaterThanOrEqualTo(0.0));
  expect(rightRect.right, lessThanOrEqualTo(viewportWidth + 0.5));
}

double _contrastRatio(Color foreground, Color background) {
  final l1 = foreground.computeLuminance();
  final l2 = background.computeLuminance();
  final lighter = l1 > l2 ? l1 : l2;
  final darker = l1 > l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}

void _expectBadgeColorPair(
  WidgetTester tester, {
  required String label,
  required TFStatusSeverity expectedSeverity,
  required Color expectedForeground,
  required Color expectedBackground,
  bool requireWcagAA = true,
}) {
  final badgeFinder = find.widgetWithText(TFStatusBadge, label);
  expect(badgeFinder, findsOneWidget);

  final badge = tester.widget<TFStatusBadge>(badgeFinder);
  expect(badge.severity, expectedSeverity);
  expect(badge.customColor, isNull);

  final container = tester.widget<Container>(
    find.descendant(
      of: badgeFinder,
      matching: find.byType(Container),
    ),
  );
  final decoration = container.decoration as BoxDecoration;
  final actualBackground = decoration.color!;

  final text = tester.widget<Text>(
    find.descendant(
      of: badgeFinder,
      matching: find.text(label),
    ),
  );
  final actualForeground = text.style!.color!;

  expect(actualBackground, expectedBackground);
  expect(actualForeground, expectedForeground);
  if (requireWcagAA) {
    expect(
      _contrastRatio(actualForeground, actualBackground),
      greaterThanOrEqualTo(4.5),
    );
  }
}

void main() {
  group('UI-CONF-002.07L — Lista de Feriados (Tema Claro)', () {
    testWidgets(
      '320x640 / 200%: cabeçalho, botões 40x40 em Wrap na mesma linha, busca sem compressão, cards longos e paginação sem overflow',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        var backTapped = false;
        var createTapped = false;
        var refreshTapped = false;
        Feriado? editedFeriado;
        Feriado? deletedFeriado;

        final feriados = _buildFictionalFeriados();

        await _pumpFeriadoViewport(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          child: _FeriadoListClaroHarness(
            initialFeriados: feriados,
            onBack: () => backTapped = true,
            onCreate: () => createTapped = true,
            onRefresh: () => refreshTapped = true,
            onEdit: (f) => editedFeriado = f,
            onDelete: (f) => deletedFeriado = f,
          ),
        );

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);

        // Valida Tema Claro ativo
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, TFSemanticColors.light().background);

        // Cabeçalho com rótulos familiares e botão principal multilinhas dentro de 320px
        expect(find.text('Cadastro de Feriados'), findsOneWidget);
        expect(
          find.text(
            'Gerencie o calendário de feriados nacionais, estaduais e municipais',
          ),
          findsOneWidget,
        );
        final createFinder = find.widgetWithText(TFButton, 'Novo Feriado');
        expect(createFinder, findsOneWidget);
        expect(tester.widget<TFButton>(createFinder).allowMultiline, isTrue);
        _expectWithinHorizontalViewport(
          tester,
          find.text('Cadastro de Feriados'),
          320.0,
        );
        _expectWithinHorizontalViewport(tester, createFinder, 320.0);

        // Botões de ícone secundários do cabeçalho: 40x40 reais na mesma linha dentro do Wrap
        final toggleFinder = find.byTooltip('Visualização em Cards');
        final refreshFinder = find.byTooltip('Recarregar');
        _expectSameLineIconButtons40x40(
          tester,
          toggleFinder,
          refreshFinder,
          320.0,
        );

        // Aciona comandos do cabeçalho
        await tester.ensureVisible(find.byTooltip('Voltar'));
        await tester.tap(find.byTooltip('Voltar'));
        await tester.ensureVisible(createFinder);
        await tester.tap(createFinder);
        await tester.ensureVisible(refreshFinder);
        await tester.tap(refreshFinder);
        await tester.ensureVisible(toggleFinder);
        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();

        expect(backTapped, isTrue);
        expect(createTapped, isTrue);
        expect(refreshTapped, isTrue);
        expect(find.byTooltip('Visualização em Tabela'), findsOneWidget);

        // Campo de busca preserva largura útil após digitação
        final searchFieldFinder = find.byType(TextFormField);
        await _revealInVerticalPage(tester, searchFieldFinder);
        final editableFinder = find.byType(EditableText);
        final editableWidthBefore = tester.getSize(editableFinder).width;
        expect(editableWidthBefore, greaterThanOrEqualTo(220.0));

        await tester.enterText(searchFieldFinder, 'Paraíso');
        await tester.pumpAndSettle();

        final editableWidthAfter = tester.getSize(editableFinder).width;
        expect(
          editableWidthAfter,
          greaterThanOrEqualTo(editableWidthBefore - 1.0),
        );
        expect(editableWidthAfter, greaterThanOrEqualTo(220.0));
        expect(find.text('1 feriado encontrado'), findsOneWidget);

        final clearSearchFinder = find.widgetWithText(TFButton, 'Limpar busca');
        await _revealInVerticalPage(tester, clearSearchFinder);
        expect(tester.widget<TFButton>(clearSearchFinder).allowMultiline, isTrue);
        _expectWithinHorizontalViewport(tester, clearSearchFinder, 320.0);

        // Card filtrado com textos longos e badge sem overflow
        await _revealInVerticalPage(tester, find.byType(TFCard));
        expect(find.byType(TFCard), findsOneWidget);
        expect(find.text('17/02/2026'), findsOneWidget);
        expect(find.text('MUNICIPAL'), findsOneWidget);
        expect(find.text(feriados[1].descricao), findsOneWidget);
        expect(
          find.text('Brasil / Minas Gerais / São Sebastião do Paraíso'),
          findsOneWidget,
        );
        _expectWithinHorizontalViewport(
          tester,
          find.text(feriados[1].descricao),
          320.0,
        );
        _expectWithinHorizontalViewport(
          tester,
          find.text('Brasil / Minas Gerais / São Sebastião do Paraíso'),
          320.0,
        );

        // Botões de ação do card: 40x40 reais na mesma linha dentro do Wrap
        final editCardFinder = find.byTooltip('Editar');
        final deleteCardFinder = find.byTooltip('Excluir');
        await _revealInVerticalPage(tester, editCardFinder);
        _expectSameLineIconButtons40x40(
          tester,
          editCardFinder,
          deleteCardFinder,
          320.0,
        );

        await tester.tap(editCardFinder);
        await tester.pumpAndSettle();
        expect(editedFeriado?.id, 'fer-02');

        await tester.tap(deleteCardFinder);
        await tester.pumpAndSettle();
        expect(deletedFeriado?.id, 'fer-02');

        // Limpa busca para validar paginação completa
        await _revealInVerticalPage(tester, clearSearchFinder, delta: -240.0);
        await tester.tap(clearSearchFinder);
        await tester.pumpAndSettle();

        final nextPageFinder = find.byTooltip('Próxima página');
        await _revealInVerticalPage(tester, nextPageFinder, delta: 300.0);

        expect(find.text('Página 1 de 2 (12 itens)'), findsOneWidget);
        final prevPageFinder = find.byTooltip('Página anterior');
        _expectSameLineIconButtons40x40(
          tester,
          prevPageFinder,
          nextPageFinder,
          320.0,
        );

        await tester.tap(nextPageFinder);
        await tester.pumpAndSettle();
        await _revealInVerticalPage(
          tester,
          find.text('Página 2 de 2 (12 itens)'),
        );
        expect(find.text('Página 2 de 2 (12 itens)'), findsOneWidget);
        expect(find.text('Natal'), findsOneWidget);

        await tester.ensureVisible(prevPageFinder);
        await tester.tap(prevPageFinder);
        await tester.pumpAndSettle();
        await _revealInVerticalPage(
          tester,
          find.text('Página 1 de 2 (12 itens)'),
          delta: 300.0,
        );
        expect(find.text('Página 1 de 2 (12 itens)'), findsOneWidget);

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '390x844 / 160%: mantém busca ampla após filtro, botões 40x40 na mesma linha, cards legíveis e paginação acessível',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        final feriados = _buildFictionalFeriados();

        await _pumpFeriadoViewport(
          tester,
          size: const Size(390, 844),
          textScale: 1.6,
          child: _FeriadoListClaroHarness(initialFeriados: feriados),
        );

        expect(errors, isEmpty);
        expect(find.text('Cadastro de Feriados'), findsOneWidget);
        expect(find.widgetWithText(TFButton, 'Novo Feriado'), findsOneWidget);
        _expectWithinHorizontalViewport(
          tester,
          find.widgetWithText(TFButton, 'Novo Feriado'),
          390.0,
        );

        // Controles de ícone do cabeçalho: 40x40 reais na mesma linha
        _expectSameLineIconButtons40x40(
          tester,
          find.byTooltip('Visualização em Cards'),
          find.byTooltip('Recarregar'),
          390.0,
        );

        // Busca mantém largura ampla antes e depois do filtro
        final searchFieldFinder = find.byType(TextFormField);
        await _revealInVerticalPage(tester, searchFieldFinder);
        final editableFinder = find.byType(EditableText);
        final widthBefore = tester.getSize(editableFinder).width;
        expect(widthBefore, greaterThanOrEqualTo(280.0));

        await tester.enterText(searchFieldFinder, 'São Paulo');
        await tester.pumpAndSettle();

        final widthAfter = tester.getSize(editableFinder).width;
        expect(widthAfter, greaterThanOrEqualTo(widthBefore - 1.0));
        expect(find.text('2 feriados encontrados'), findsOneWidget);

        await _revealInVerticalPage(tester, find.text('Corpus Christi'));
        expect(find.text('Corpus Christi'), findsOneWidget);
        await _revealInVerticalPage(
          tester,
          find.text('Revolução Constitucionalista'),
        );
        expect(find.text('Revolução Constitucionalista'), findsOneWidget);

        // Ações do card ficam 40x40 na mesma linha
        _expectSameLineIconButtons40x40(
          tester,
          find.byTooltip('Editar').first,
          find.byTooltip('Excluir').first,
          390.0,
        );

        // Limpa busca e navega na paginação
        final clearSearchFinder = find.widgetWithText(TFButton, 'Limpar busca');
        await _revealInVerticalPage(tester, clearSearchFinder, delta: -240.0);
        await tester.tap(clearSearchFinder);
        await tester.pumpAndSettle();

        final nextPageFinder = find.byTooltip('Próxima página');
        await _revealInVerticalPage(tester, nextPageFinder, delta: 300.0);
        expect(find.text('Página 1 de 2 (12 itens)'), findsOneWidget);
        _expectSameLineIconButtons40x40(
          tester,
          find.byTooltip('Página anterior'),
          nextPageFinder,
          390.0,
        );

        await tester.tap(nextPageFinder);
        await tester.pumpAndSettle();
        await _revealInVerticalPage(
          tester,
          find.text('Página 2 de 2 (12 itens)'),
        );
        expect(find.text('Finados'), findsOneWidget);

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '768x900 / 160%: tabela com 5 colunas e ações alcançáveis sem corte, busca ampla, paginação e alternância para cards',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        Feriado? editedFeriado;
        Feriado? deletedFeriado;
        final feriados = _buildFictionalFeriados();

        await _pumpFeriadoViewport(
          tester,
          size: const Size(768, 900),
          textScale: 1.6,
          child: _FeriadoListClaroHarness(
            initialFeriados: feriados,
            onEdit: (f) => editedFeriado = f,
            onDelete: (f) => deletedFeriado = f,
          ),
        );

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
        expect(find.text('Cadastro de Feriados'), findsOneWidget);
        expect(find.byType(TFDataTable<Feriado>), findsOneWidget);

        // Cabeçalho empilhado: ícones 40x40 e ação principal na mesma linha
        final toggleFinder = find.byTooltip('Visualização em Cards');
        final refreshFinder = find.byTooltip('Recarregar');
        final createFinder = find.widgetWithText(TFButton, 'Novo Feriado');
        _expectSameLineIconButtons40x40(
          tester,
          toggleFinder,
          refreshFinder,
          768.0,
        );
        final refreshRect = tester.getRect(refreshFinder);
        final createRect = tester.getRect(createFinder);
        expect(createRect.center.dy, closeTo(refreshRect.center.dy, 2.0));
        expect(createRect.left, greaterThan(refreshRect.right));
        expect(createRect.right, lessThanOrEqualTo(768.0));

        // Todas as 5 colunas familiares dentro de 768px sem corte lateral
        for (final header in [
          'Data',
          'Descrição',
          'Tipo',
          'Abrangência / Local',
          'Ações',
        ]) {
          final headerFinder = find.descendant(
            of: find.byType(TFDataTable<Feriado>),
            matching: find.text(header),
          );
          expect(headerFinder, findsOneWidget);
          _expectWithinHorizontalViewport(tester, headerFinder, 768.0);
        }

        // Badges de status e dados visíveis na tabela sem overflow
        expect(find.byType(TFStatusBadge), findsWidgets);
        expect(find.text(feriados.first.descricao), findsOneWidget);
        expect(find.text('MUNICIPAL'), findsWidgets);

        // Ações da primeira linha dentro de 768px e acionáveis
        final editActionFinder = find.byTooltip('Editar feriado').first;
        final deleteActionFinder = find.byTooltip('Excluir feriado').first;
        _expectWithinHorizontalViewport(tester, editActionFinder, 768.0);
        _expectWithinHorizontalViewport(tester, deleteActionFinder, 768.0);

        await tester.ensureVisible(editActionFinder);
        await tester.tap(editActionFinder);
        await tester.pumpAndSettle();
        expect(editedFeriado?.id, 'fer-01');

        await tester.ensureVisible(deleteActionFinder);
        await tester.tap(deleteActionFinder);
        await tester.pumpAndSettle();
        expect(deletedFeriado?.id, 'fer-01');

        // Busca com espaço confortável e limpeza via tooltip
        final searchFieldFinder = find.byType(TextFormField);
        await _revealInVerticalPage(tester, searchFieldFinder, delta: -240.0);
        await tester.enterText(searchFieldFinder, 'MUNICIPAL');
        await tester.pumpAndSettle();
        expect(
          tester.getSize(find.byType(EditableText)).width,
          greaterThanOrEqualTo(500.0),
        );
        expect(find.text('2 feriados encontrados'), findsOneWidget);
        expect(find.byTooltip('Limpar busca'), findsOneWidget);

        await tester.tap(find.byTooltip('Limpar busca'));
        await tester.pumpAndSettle();

        // Paginação alcançável dentro de 768px com controles 40x40 na mesma linha
        final nextPageFinder = find.byTooltip('Próxima página');
        await _revealInVerticalPage(tester, nextPageFinder, delta: 300.0);
        expect(find.text('Página 1 de 2 (12 itens)'), findsOneWidget);
        _expectSameLineIconButtons40x40(
          tester,
          find.byTooltip('Página anterior'),
          nextPageFinder,
          768.0,
        );

        await tester.tap(nextPageFinder);
        await tester.pumpAndSettle();
        await _revealInVerticalPage(
          tester,
          find.text('Página 2 de 2 (12 itens)'),
        );
        expect(find.text('Página 2 de 2 (12 itens)'), findsOneWidget);

        // Alternância de Tabela para Cards e retorno para Tabela
        await _revealInVerticalPage(tester, toggleFinder, delta: -300.0);
        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();
        expect(find.byType(TFDataTable<Feriado>), findsNothing);
        expect(find.byType(TFCard), findsWidgets);
        _expectSameLineIconButtons40x40(
          tester,
          find.byTooltip('Editar').first,
          find.byTooltip('Excluir').first,
          768.0,
        );

        final backToTableFinder = find.byTooltip('Visualização em Tabela');
        await _revealInVerticalPage(tester, backToTableFinder, delta: -300.0);
        await tester.tap(backToTableFinder);
        await tester.pumpAndSettle();
        expect(find.byType(TFDataTable<Feriado>), findsOneWidget);

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Desktop 1280x800 / 100%: reutiliza TFPageHeader, preserva ordem dos dados, tabela, busca, ações e paginação',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        var backTapped = false;
        var createTapped = false;
        var refreshTapped = false;
        Feriado? editedFeriado;
        Feriado? deletedFeriado;
        final feriados = _buildFictionalFeriados();

        await _pumpFeriadoViewport(
          tester,
          size: const Size(1280, 800),
          textScale: 1.0,
          child: _FeriadoListClaroHarness(
            initialFeriados: feriados,
            onBack: () => backTapped = true,
            onCreate: () => createTapped = true,
            onRefresh: () => refreshTapped = true,
            onEdit: (f) => editedFeriado = f,
            onDelete: (f) => deletedFeriado = f,
          ),
        );

        expect(errors, isEmpty);
        expect(find.byType(TFPageHeader), findsOneWidget);
        expect(find.byType(TFDataTable<Feriado>), findsOneWidget);
        expect(find.text('Página 1 de 2 (12 itens)'), findsOneWidget);
        expect(find.text('Nacional'), findsWidgets);

        // Ordem original dos feriados preservada
        final row0Dy = tester.getTopLeft(find.text(feriados[0].descricao)).dy;
        final row1Dy = tester.getTopLeft(find.text(feriados[1].descricao)).dy;
        final row2Dy = tester.getTopLeft(find.text(feriados[2].descricao)).dy;
        expect(row0Dy, lessThan(row1Dy));
        expect(row1Dy, lessThan(row2Dy));

        // Callbacks de cabeçalho e linha preservados
        await tester.tap(find.byTooltip('Voltar'));
        await tester.tap(find.byTooltip('Recarregar'));
        await tester.tap(find.widgetWithText(TFButton, 'Novo Feriado'));
        await tester.tap(find.byTooltip('Editar feriado').first);
        await tester.tap(find.byTooltip('Excluir feriado').first);
        await tester.pumpAndSettle();

        expect(backTapped, isTrue);
        expect(refreshTapped, isTrue);
        expect(createTapped, isTrue);
        expect(editedFeriado?.id, 'fer-01');
        expect(deletedFeriado?.id, 'fer-01');

        // Paginação funcional em desktop
        _expectSameLineIconButtons40x40(
          tester,
          find.byTooltip('Página anterior'),
          find.byTooltip('Próxima página'),
          1280.0,
        );
        await tester.tap(find.byTooltip('Próxima página'));
        await tester.pumpAndSettle();
        expect(find.text('Página 2 de 2 (12 itens)'), findsOneWidget);
        expect(find.text('Natal'), findsOneWidget);

        // Busca funcional com área ampla
        await tester.enterText(find.byType(TextFormField), 'Tiradentes');
        await tester.pumpAndSettle();
        expect(
          tester.getSize(find.byType(EditableText)).width,
          greaterThanOrEqualTo(900.0),
        );
        expect(find.text('1 feriado encontrado'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(TFDataTable<Feriado>),
            matching: find.text('Tiradentes'),
          ),
          findsOneWidget,
        );
        expect(find.text('Página 1 de 2 (12 itens)'), findsNothing);

        await tester.tap(find.byTooltip('Limpar busca'));
        await tester.pumpAndSettle();
        expect(find.text('Página 1 de 2 (12 itens)'), findsOneWidget);

        // Alternância tabela <-> cards em desktop
        await tester.tap(find.byTooltip('Visualização em Cards'));
        await tester.pumpAndSettle();
        expect(find.byType(TFCard), findsWidgets);
        await tester.tap(find.byTooltip('Visualização em Tabela'));
        await tester.pumpAndSettle();
        expect(find.byType(TFDataTable<Feriado>), findsOneWidget);

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '320x640 / 200%: estados de carregamento, catálogo vazio e busca sem resultados sem overflow',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        // Carregamento
        await _pumpFeriadoViewport(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          settle: false,
          child: const _FeriadoListClaroHarness(
            key: ValueKey('loading'),
            initialFeriados: [],
            isLoading: true,
          ),
        );
        await _revealInVerticalPage(
          tester,
          find.text('Carregando feriados...'),
          settle: false,
        );
        expect(find.text('Carregando feriados...'), findsOneWidget);
        expect(errors, isEmpty);

        // Catálogo vazio
        var createdFirst = false;
        await _pumpFeriadoViewport(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          child: _FeriadoListClaroHarness(
            key: const ValueKey('empty-catalog'),
            initialFeriados: const [],
            onCreate: () => createdFirst = true,
          ),
        );
        await _revealInVerticalPage(
          tester,
          find.text('Nenhum feriado cadastrado'),
        );
        expect(find.text('Nenhum feriado cadastrado'), findsOneWidget);
        final createFirstFinder =
            find.widgetWithText(TFButton, 'Cadastrar Primeiro Feriado');
        await _revealInVerticalPage(tester, createFirstFinder);
        expect(
          tester.widget<TFButton>(createFirstFinder).allowMultiline,
          isTrue,
        );
        _expectWithinHorizontalViewport(tester, createFirstFinder, 320.0);

        await tester.tap(createFirstFinder);
        await tester.pumpAndSettle();
        expect(createdFirst, isTrue);
        expect(errors, isEmpty);

        // Busca sem resultados e limpeza funcional
        await _pumpFeriadoViewport(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          child: _FeriadoListClaroHarness(
            key: const ValueKey('empty-search'),
            initialFeriados: _buildFictionalFeriados(),
          ),
        );
        await _revealInVerticalPage(tester, find.byType(TextFormField));
        await tester.enterText(
          find.byType(TextFormField),
          'FeriadoInexistenteXYZ',
        );
        await tester.pumpAndSettle();
        expect(find.text('0 feriados encontrados'), findsOneWidget);

        final clearEmptyFinder = find.widgetWithText(TFButton, 'Limpar Busca');
        await _revealInVerticalPage(tester, clearEmptyFinder);
        expect(find.text('Nenhum feriado encontrado'), findsOneWidget);
        expect(
          tester.widget<TFButton>(clearEmptyFinder).allowMultiline,
          isTrue,
        );
        _expectWithinHorizontalViewport(tester, clearEmptyFinder, 320.0);

        await tester.tap(clearEmptyFinder);
        await tester.pumpAndSettle();
        await _revealInVerticalPage(tester, find.byType(TFCard).first);
        expect(find.byType(TFCard), findsWidgets);

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Temas Escuro e AXIA preservam árvore visual anterior e workflows completos',
      (tester) async {
        final feriados = _buildFictionalFeriados();
        final themes = <String, ThemeData>{
          'dark': TaskFlowTheme.dark(),
          'axia': TaskFlowTheme.axia(),
        };

        for (final entry in themes.entries) {
          var createCount = 0;
          var refreshCount = 0;
          Feriado? edited;
          Feriado? deleted;

          await _pumpFeriadoViewport(
            tester,
            size: const Size(1280, 800),
            textScale: 1.0,
            theme: entry.value,
            child: _FeriadoListClaroHarness(
              key: ValueKey('legacy-${entry.key}'),
              initialFeriados: feriados,
              onCreate: () => createCount++,
              onRefresh: () => refreshCount++,
              onEdit: (f) => edited = f,
              onDelete: (f) => deleted = f,
            ),
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(CustomScrollView), findsNothing);
          expect(find.byType(TFPageHeader), findsOneWidget);
          expect(find.byType(TFDataTable<Feriado>), findsOneWidget);
          expect(find.byType(TFStatusBadge), findsNWidgets(10));
          expect(find.text('Página 1 de 2 (12 itens)'), findsOneWidget);

          await tester.tap(find.widgetWithText(TFButton, 'Novo Feriado'));
          await tester.tap(find.byTooltip('Recarregar'));
          await tester.tap(find.byTooltip('Editar feriado').first);
          await tester.tap(find.byTooltip('Excluir feriado').first);
          await tester.tap(find.byTooltip('Próxima página'));
          await tester.pumpAndSettle();

          expect(createCount, 1);
          expect(refreshCount, 1);
          expect(edited?.id, 'fer-01');
          expect(deleted?.id, 'fer-01');
          expect(find.text('Página 2 de 2 (12 itens)'), findsOneWidget);

          await tester.tap(find.byTooltip('Visualização em Cards'));
          await tester.pumpAndSettle();
          expect(find.byType(TFCard), findsWidgets);

          await tester.enterText(find.byType(TextFormField), 'Natal');
          await tester.pumpAndSettle();
          expect(
            find.descendant(
              of: find.byType(TFCard),
              matching: find.text('Natal'),
            ),
            findsOneWidget,
          );
          expect(find.byTooltip('Limpar busca'), findsOneWidget);
        }
      },
    );

    testWidgets(
      'Badges de tipo no Tema Claro mantêm TFStatusBadge, fundos semânticos e contraste >= 4.5:1 na tabela e nos cards sem afetar Escuro/AXIA',
      (tester) async {
        final timestamp = DateTime(2026, 1, 1, 8, 0);
        final allTypesFixtures = [
          Feriado(
            id: 'tipo-nacional',
            data: DateTime(2026, 1, 1),
            descricao: 'Feriado Nacional Teste',
            tipo: 'NACIONAL',
            createdAt: timestamp,
            updatedAt: timestamp,
          ),
          Feriado(
            id: 'tipo-estadual',
            data: DateTime(2026, 7, 9),
            descricao: 'Feriado Estadual Teste',
            tipo: 'ESTADUAL',
            pais: 'Brasil',
            estado: 'São Paulo',
            createdAt: timestamp,
            updatedAt: timestamp,
          ),
          Feriado(
            id: 'tipo-municipal',
            data: DateTime(2026, 2, 17),
            descricao: 'Feriado Municipal Teste',
            tipo: 'MUNICIPAL',
            pais: 'Brasil',
            estado: 'Minas Gerais',
            cidade: 'Campinas',
            createdAt: timestamp,
            updatedAt: timestamp,
          ),
          Feriado(
            id: 'tipo-outro',
            data: DateTime(2026, 10, 28),
            descricao: 'Feriado Neutro Teste',
            tipo: 'OUTRO',
            createdAt: timestamp,
            updatedAt: timestamp,
          ),
        ];

        final lightColors = TFSemanticColors.light();
        final expectedLightSpecs = <({
          String label,
          TFStatusSeverity severity,
          Color fg,
          Color bg,
        })>[
          (
            label: 'NACIONAL',
            severity: TFStatusSeverity.info,
            fg: TFPrimitiveColors.blue700,
            bg: lightColors.infoBackground,
          ),
          (
            label: 'ESTADUAL',
            severity: TFStatusSeverity.warning,
            fg: TFPrimitiveColors.amber700,
            bg: lightColors.warningBackground,
          ),
          (
            label: 'MUNICIPAL',
            severity: TFStatusSeverity.success,
            fg: TFPrimitiveColors.green700,
            bg: lightColors.successBackground,
          ),
          (
            label: 'OUTRO',
            severity: TFStatusSeverity.neutral,
            fg: lightColors.textSecondary,
            bg: lightColors.surfaceSecondary,
          ),
        ];

        // Classificação pura de todos os tipos
        for (final spec in expectedLightSpecs) {
          expect(
            FeriadoListContent.severityForTipo(spec.label),
            spec.severity,
          );
        }

        // Tema Claro — Tabela (desktop 1280x800 / 100%)
        await _pumpFeriadoViewport(
          tester,
          size: const Size(1280, 800),
          textScale: 1.0,
          child: _FeriadoListClaroHarness(
            key: const ValueKey('claro-badges-table'),
            initialFeriados: allTypesFixtures,
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(TFDataTable<Feriado>), findsOneWidget);

        for (final spec in expectedLightSpecs) {
          _expectBadgeColorPair(
            tester,
            label: spec.label,
            expectedSeverity: spec.severity,
            expectedForeground: spec.fg,
            expectedBackground: spec.bg,
          );
        }

        // Tema Claro — Cards no desktop (alternância de visualização)
        await tester.tap(find.byTooltip('Visualização em Cards'));
        await tester.pumpAndSettle();
        expect(find.byType(TFCard), findsNWidgets(4));

        for (final spec in expectedLightSpecs) {
          _expectBadgeColorPair(
            tester,
            label: spec.label,
            expectedSeverity: spec.severity,
            expectedForeground: spec.fg,
            expectedBackground: spec.bg,
          );
        }

        // Tema Claro — Cards mobile (320x640 / 200%)
        await _pumpFeriadoViewport(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          child: _FeriadoListClaroHarness(
            key: const ValueKey('claro-badges-mobile'),
            initialFeriados: allTypesFixtures,
          ),
        );
        expect(tester.takeException(), isNull);

        for (final spec in expectedLightSpecs) {
          await _revealInVerticalPage(
            tester,
            find.widgetWithText(TFStatusBadge, spec.label),
          );
          _expectBadgeColorPair(
            tester,
            label: spec.label,
            expectedSeverity: spec.severity,
            expectedForeground: spec.fg,
            expectedBackground: spec.bg,
          );
        }

        // Temas Escuro e AXIA preservam tokens semânticos originais sem override do Claro
        final legacyThemes = <({
          String name,
          ThemeData theme,
          TFSemanticColors colors,
        })>[
          (
            name: 'dark',
            theme: TaskFlowTheme.dark(),
            colors: TFSemanticColors.dark(),
          ),
          (
            name: 'axia',
            theme: TaskFlowTheme.axia(),
            colors: TFSemanticColors.axia(),
          ),
        ];

        for (final entry in legacyThemes) {
          await _pumpFeriadoViewport(
            tester,
            size: const Size(1280, 800),
            textScale: 1.0,
            theme: entry.theme,
            child: _FeriadoListClaroHarness(
              key: ValueKey('legacy-badges-${entry.name}'),
              initialFeriados: allTypesFixtures,
            ),
          );
          expect(tester.takeException(), isNull);

          _expectBadgeColorPair(
            tester,
            label: 'NACIONAL',
            expectedSeverity: TFStatusSeverity.info,
            expectedForeground: entry.colors.info,
            expectedBackground: entry.colors.infoBackground,
            requireWcagAA: false,
          );
          _expectBadgeColorPair(
            tester,
            label: 'ESTADUAL',
            expectedSeverity: TFStatusSeverity.warning,
            expectedForeground: entry.colors.warning,
            expectedBackground: entry.colors.warningBackground,
            requireWcagAA: false,
          );
          _expectBadgeColorPair(
            tester,
            label: 'MUNICIPAL',
            expectedSeverity: TFStatusSeverity.success,
            expectedForeground: entry.colors.success,
            expectedBackground: entry.colors.successBackground,
            requireWcagAA: false,
          );
          _expectBadgeColorPair(
            tester,
            label: 'OUTRO',
            expectedSeverity: TFStatusSeverity.neutral,
            expectedForeground: entry.colors.textSecondary,
            expectedBackground: entry.colors.surfaceSecondary,
            requireWcagAA: false,
          );
        }
      },
    );
  });
}
