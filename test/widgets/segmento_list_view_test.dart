import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/segmento.dart';
import 'package:task2026/widgets/segmento_list_view.dart';

const String _longSegmentoName =
    'Automação e Proteção Digital de Subestações 500kV Integrada';
const String _longSegmentoDescription =
    'Atuação especializada em proteção digital, teleproteção, automação de pátios e supervisão de sistemas elétricos de extra alta tensão';

List<Segmento> _buildFictionalSegmentos() {
  return [
    Segmento(
      id: 'seg-1',
      segmento: _longSegmentoName,
      descricao: _longSegmentoDescription,
      cor: '#1E40AF',
      corTexto: '#FFFFFF',
    ),
    Segmento(
      id: 'seg-2',
      segmento: 'Linhas de Transmissão Alta Tensão',
      descricao:
          'Inspeção, manutenção preventiva e linha viva em corredores estratégicos',
      cor: '#047857',
      corTexto: '#FFFFFF',
    ),
    Segmento(
      id: 'seg-3',
      segmento: 'Telecomunicações Operacionais',
      descricao: null,
      cor: null,
      corTexto: null,
    ),
  ];
}

class _SegmentoListTestHarness extends StatefulWidget {
  final List<Segmento> initialSegmentos;
  final bool initialLoading;
  final String initialSearch;
  final VoidCallback? onBack;
  final VoidCallback? onCreate;
  final VoidCallback? onRefresh;
  final ValueChanged<Segmento>? onEdit;
  final ValueChanged<Segmento>? onDuplicate;
  final ValueChanged<Segmento>? onDelete;

  const _SegmentoListTestHarness({
    super.key,
    required this.initialSegmentos,
    this.initialLoading = false,
    this.initialSearch = '',
    this.onBack,
    this.onCreate,
    this.onRefresh,
    this.onEdit,
    this.onDuplicate,
    this.onDelete,
  });

  @override
  State<_SegmentoListTestHarness> createState() =>
      _SegmentoListTestHarnessState();
}

class _SegmentoListTestHarnessState extends State<_SegmentoListTestHarness> {
  late final TextEditingController _searchController;
  late List<Segmento> _segmentos;
  late List<Segmento> _filteredSegmentos;
  late bool _isLoading;
  bool _isTableView = true;
  bool _hasExplicitViewMode = false;

  @override
  void initState() {
    super.initState();
    _segmentos = List<Segmento>.of(widget.initialSegmentos);
    _isLoading = widget.initialLoading;
    _searchController = TextEditingController(text: widget.initialSearch);
    _filteredSegmentos = _applySearch(_segmentos);
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  List<Segmento> _applySearch(List<Segmento> source) {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) {
      return List<Segmento>.of(source);
    }
    return source.where((item) {
      final matchName = item.segmento.toLowerCase().contains(query);
      final matchDesc =
          item.descricao?.toLowerCase().contains(query) ?? false;
      return matchName || matchDesc;
    }).toList();
  }

  void _onSearchChanged() {
    setState(() {
      _filteredSegmentos = _applySearch(_segmentos);
    });
  }

  @override
  Widget build(BuildContext context) {
    return SegmentoListViewPresentation(
      searchController: _searchController,
      isLoading: _isLoading,
      isTableView: _isTableView,
      hasExplicitViewMode: _hasExplicitViewMode,
      hasAnySegmentos: _segmentos.isNotEmpty,
      filteredSegmentos: _filteredSegmentos,
      onBack: widget.onBack ?? () {},
      onCreate: widget.onCreate ?? () {},
      onRefresh: widget.onRefresh ?? () {},
      onToggleView: (nextIsTableView) {
        setState(() {
          _isTableView = nextIsTableView;
          _hasExplicitViewMode = true;
        });
      },
      onClearSearch: () => _searchController.clear(),
      onEdit: widget.onEdit ?? (_) {},
      onDuplicate: widget.onDuplicate ?? (_) {},
      onDelete: widget.onDelete ?? (_) {},
    );
  }
}

Future<void> _pumpSegmentoList(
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
  group('SegmentoListView — Contrato de Produção', () {
    test('preserva construtor const original sem fixtures de produção', () {
      const widget = SegmentoListView();
      expect(widget, isA<StatefulWidget>());
    });
  });

  group('UI-CONF-002.05L — Lista de Segmentos (Tema Claro)', () {
    testWidgets(
      '320x640 / 200%: cabeçalho compacto, secundárias 40x40 na mesma linha, busca sem compressão, cards e alternância Tabela/Cards sem overflow',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        final segmentos = _buildFictionalSegmentos();
        var backCount = 0;
        var createCount = 0;
        var refreshCount = 0;
        Segmento? edited;
        Segmento? duplicated;
        Segmento? deleted;

        await _pumpSegmentoList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          child: _SegmentoListTestHarness(
            initialSegmentos: segmentos,
            onBack: () => backCount++,
            onCreate: () => createCount++,
            onRefresh: () => refreshCount++,
            onEdit: (s) => edited = s,
            onDuplicate: (s) => duplicated = s,
            onDelete: (s) => deleted = s,
          ),
        );

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);

        // Valida Tema Claro ativo e página rolável
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, TFSemanticColors.light().background);
        expect(find.byType(CustomScrollView), findsOneWidget);

        // Cabeçalho e ação principal dentro de 320px sem corte
        expect(find.text('Cadastro de Segmentos'), findsOneWidget);
        expect(
          find.text('Categorias e especialidades de atuação operacional'),
          findsOneWidget,
        );
        _expectWithinHorizontalViewport(
          tester,
          find.text('Cadastro de Segmentos'),
          320,
        );

        final backFinder = find.byTooltip('Voltar');
        expect(tester.getSize(backFinder), const Size(40, 40));
        await tester.tap(backFinder);
        await tester.pumpAndSettle();
        expect(backCount, 1);

        final createFinder = find.widgetWithText(TFButton, 'Novo Segmento');
        expect(createFinder, findsOneWidget);
        expect(tester.widget<TFButton>(createFinder).allowMultiline, isTrue);
        expect(tester.widget<TFButton>(createFinder).fullWidth, isTrue);
        _expectWithinHorizontalViewport(tester, createFinder, 320);

        await tester.ensureVisible(createFinder);
        await tester.tap(createFinder);
        await tester.pumpAndSettle();
        expect(createCount, 1);

        // Ações secundárias (Alternar Tabela/Cards e Atualizar) na mesma linha com 40x40
        final toggleFinder = find.byTooltip('Visualizar em Tabela');
        final refreshFinder = find.byTooltip('Atualizar');
        expect(toggleFinder, findsOneWidget);
        expect(refreshFinder, findsOneWidget);
        final toggleRect = tester.getRect(toggleFinder);
        final refreshRect = tester.getRect(refreshFinder);
        expect(toggleRect.size, const Size(40, 40));
        expect(refreshRect.size, const Size(40, 40));
        expect(refreshRect.top, closeTo(toggleRect.top, 0.5));
        expect(refreshRect.left, greaterThan(toggleRect.right));
        _expectWithinHorizontalViewport(tester, toggleFinder, 320);
        _expectWithinHorizontalViewport(tester, refreshFinder, 320);

        await tester.tap(refreshFinder);
        await tester.pumpAndSettle();
        expect(refreshCount, 1);

        // Campo de busca mantém largura útil antes e após digitar
        final searchFieldFinder = find.byType(TextFormField);
        await _revealInVerticalPage(tester, searchFieldFinder);
        final editableFinder = find.byType(EditableText);
        final editableWidthBefore = tester.getSize(editableFinder).width;
        expect(editableWidthBefore, greaterThanOrEqualTo(220.0));

        await tester.enterText(searchFieldFinder, 'Automação');
        await tester.pumpAndSettle();

        final editableWidthAfter = tester.getSize(editableFinder).width;
        expect(
          editableWidthAfter,
          greaterThanOrEqualTo(editableWidthBefore - 1.0),
        );
        expect(find.text('1 segmento encontrado'), findsOneWidget);

        final clearSearchFinder = find.widgetWithText(TFButton, 'Limpar busca');
        await _revealInVerticalPage(tester, clearSearchFinder);
        expect(tester.widget<TFButton>(clearSearchFinder).allowMultiline, isTrue);
        _expectWithinHorizontalViewport(tester, clearSearchFinder, 320);

        // Card exibido por padrão no mobile com texto longo e 3 ações 40x40 na mesma linha
        final card1Finder = find.byKey(const ValueKey('claro-segmento-card-seg-1'));
        await _revealInVerticalPage(tester, card1Finder);
        expect(find.byType(TFCard), findsOneWidget);
        _expectWithinHorizontalViewport(
          tester,
          find.text(_longSegmentoName),
          320,
        );
        expect(find.text('#1E40AF'), findsOneWidget);

        final editCardFinder = find.byTooltip('Editar "$_longSegmentoName"');
        final dupCardFinder = find.byTooltip('Duplicar "$_longSegmentoName"');
        final delCardFinder = find.byTooltip('Excluir "$_longSegmentoName"');
        await _revealInVerticalPage(tester, editCardFinder);

        final editRect = tester.getRect(editCardFinder);
        final dupRect = tester.getRect(dupCardFinder);
        final delRect = tester.getRect(delCardFinder);
        expect(editRect.size, const Size(40, 40));
        expect(dupRect.size, const Size(40, 40));
        expect(delRect.size, const Size(40, 40));
        expect(dupRect.top, closeTo(editRect.top, 0.5));
        expect(delRect.top, closeTo(editRect.top, 0.5));
        _expectWithinHorizontalViewport(tester, editCardFinder, 320);
        _expectWithinHorizontalViewport(tester, delCardFinder, 320);

        await tester.tap(editCardFinder);
        await tester.pumpAndSettle();
        expect(edited?.id, 'seg-1');

        await tester.tap(dupCardFinder);
        await tester.pumpAndSettle();
        expect(duplicated?.id, 'seg-1');

        await tester.tap(delCardFinder);
        await tester.pumpAndSettle();
        expect(deleted?.id, 'seg-1');

        // Limpar busca restaura todos os segmentos
        await _revealInVerticalPage(tester, clearSearchFinder, delta: -220.0);
        await tester.tap(clearSearchFinder);
        await tester.pumpAndSettle();
        expect(clearSearchFinder, findsNothing);

        // Alternância real para Tabela e retorno para Cards também no mobile
        await _revealInVerticalPage(tester, toggleFinder, delta: -220.0);
        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();

        final tableFinder = find.byType(TFDataTable<Segmento>);
        await _revealInVerticalPage(tester, tableFinder);
        expect(tableFinder, findsOneWidget);

        final backToCardsFinder = find.byTooltip('Visualizar em Cards');
        await _revealInVerticalPage(tester, backToCardsFinder, delta: -220.0);
        await tester.tap(backToCardsFinder);
        await tester.pumpAndSettle();
        expect(
          find.byType(TFDataTable<Segmento>, skipOffstage: false),
          findsNothing,
        );

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '390x844 / 160%: ações secundárias 40x40 em linha, busca ampla por descrição, cards legíveis e alternância funcional',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        final segmentos = _buildFictionalSegmentos();
        Segmento? edited;

        await _pumpSegmentoList(
          tester,
          viewport: const Size(390, 844),
          textScale: 1.6,
          child: _SegmentoListTestHarness(
            initialSegmentos: segmentos,
            onEdit: (s) => edited = s,
          ),
        );

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);

        // Ações secundárias 40x40 lado a lado na mesma linha
        final toggleRect = tester.getRect(find.byTooltip('Visualizar em Tabela'));
        final refreshRect = tester.getRect(find.byTooltip('Atualizar'));
        expect(toggleRect.size, const Size(40, 40));
        expect(refreshRect.size, const Size(40, 40));
        expect(refreshRect.top, closeTo(toggleRect.top, 0.5));
        expect(refreshRect.left, greaterThan(toggleRect.right));
        _expectWithinHorizontalViewport(
          tester,
          find.widgetWithText(TFButton, 'Novo Segmento'),
          390,
        );

        // Busca mantém área ampla antes e após filtrar por descrição
        final searchFieldFinder = find.byType(TextFormField);
        final editableFinder = find.byType(EditableText);
        final editableWidthBefore = tester.getSize(editableFinder).width;
        expect(editableWidthBefore, greaterThanOrEqualTo(280.0));

        await tester.enterText(searchFieldFinder, 'corredores');
        await tester.pumpAndSettle();

        final editableWidthAfter = tester.getSize(editableFinder).width;
        expect(
          editableWidthAfter,
          greaterThanOrEqualTo(editableWidthBefore - 1.0),
        );
        expect(find.text('1 segmento encontrado'), findsOneWidget);

        // Card filtrado legível e ações 40x40 na mesma linha
        final targetTitle = find.text('Linhas de Transmissão Alta Tensão');
        await _revealInVerticalPage(tester, targetTitle);
        _expectWithinHorizontalViewport(tester, targetTitle, 390);
        expect(find.text('#047857'), findsOneWidget);

        final editAction = find.byTooltip(
          'Editar "Linhas de Transmissão Alta Tensão"',
        );
        final dupAction = find.byTooltip(
          'Duplicar "Linhas de Transmissão Alta Tensão"',
        );
        final delAction = find.byTooltip(
          'Excluir "Linhas de Transmissão Alta Tensão"',
        );
        await _revealInVerticalPage(tester, editAction);
        expect(tester.getSize(editAction), const Size(40, 40));
        expect(tester.getSize(dupAction), const Size(40, 40));
        expect(tester.getSize(delAction), const Size(40, 40));
        expect(
          tester.getRect(dupAction).top,
          closeTo(tester.getRect(editAction).top, 0.5),
        );
        expect(
          tester.getRect(delAction).top,
          closeTo(tester.getRect(editAction).top, 0.5),
        );
        _expectWithinHorizontalViewport(tester, delAction, 390);

        await tester.tap(editAction);
        await tester.pumpAndSettle();
        expect(edited?.id, 'seg-2');

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '768x900 / 160%: tabela com 4 colunas e ações dentro da viewport, busca inline e alternância Tabela/Cards',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        final segmentos = _buildFictionalSegmentos();
        Segmento? edited;
        Segmento? duplicated;
        Segmento? deleted;

        await _pumpSegmentoList(
          tester,
          viewport: const Size(768, 900),
          textScale: 1.6,
          child: _SegmentoListTestHarness(
            initialSegmentos: segmentos,
            onEdit: (s) => edited = s,
            onDuplicate: (s) => duplicated = s,
            onDelete: (s) => deleted = s,
          ),
        );

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
        expect(find.byType(TFDataTable<Segmento>), findsOneWidget);

        // Cabeçalho com ações secundárias 40x40 e Novo Segmento na mesma linha
        final toggleRect = tester.getRect(find.byTooltip('Visualizar em Cards'));
        final refreshRect = tester.getRect(find.byTooltip('Atualizar'));
        final createRect = tester.getRect(
          find.widgetWithText(TFButton, 'Novo Segmento'),
        );
        expect(toggleRect.size, const Size(40, 40));
        expect(refreshRect.size, const Size(40, 40));
        expect(refreshRect.top, closeTo(toggleRect.top, 0.5));
        expect(refreshRect.left, greaterThan(toggleRect.right));
        expect(createRect.center.dy, closeTo(refreshRect.center.dy, 4.0));
        expect(createRect.left, greaterThan(refreshRect.right));
        expect(createRect.right, lessThanOrEqualTo(768.0));

        // Busca ampla com limpeza inline
        final searchFieldFinder = find.byType(TextFormField);
        expect(tester.getSize(searchFieldFinder).width, greaterThanOrEqualTo(700.0));
        await tester.enterText(searchFieldFinder, 'Telecom');
        await tester.pumpAndSettle();
        expect(find.byTooltip('Limpar busca'), findsOneWidget);
        expect(find.text('1 segmento encontrado'), findsOneWidget);
        await tester.tap(find.byTooltip('Limpar busca'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Limpar busca'), findsNothing);

        // Todas as 4 colunas da tabela dentro de 768px sem corte lateral
        for (final header in [
          'Segmento',
          'Descrição',
          'Identificador Visual',
          'Ações',
        ]) {
          final headerFinder = find.descendant(
            of: find.byType(TFDataTable<Segmento>),
            matching: find.text(header),
          );
          expect(headerFinder, findsOneWidget);
          _expectWithinHorizontalViewport(tester, headerFinder, 768);
        }

        // Dados e fallbacks visíveis na tabela
        expect(find.text(_longSegmentoName), findsOneWidget);
        expect(find.text('Sem descrição'), findsOneWidget);
        expect(find.text('#1E40AF'), findsOneWidget);
        expect(find.text('#PADRÃO'), findsOneWidget);

        // Todas as 3 ações do registro dentro de 768px e acionáveis
        final editAction = find.byTooltip('Editar "$_longSegmentoName"');
        final dupAction = find.byTooltip('Duplicar "$_longSegmentoName"');
        final delAction = find.byTooltip('Excluir "$_longSegmentoName"');
        _expectWithinHorizontalViewport(tester, editAction, 768);
        _expectWithinHorizontalViewport(tester, dupAction, 768);
        _expectWithinHorizontalViewport(tester, delAction, 768);

        await tester.ensureVisible(editAction);
        await tester.tap(editAction);
        await tester.ensureVisible(dupAction);
        await tester.tap(dupAction);
        await tester.ensureVisible(delAction);
        await tester.tap(delAction);
        await tester.pumpAndSettle();
        expect(edited?.id, 'seg-1');
        expect(duplicated?.id, 'seg-1');
        expect(deleted?.id, 'seg-1');

        // Alternância Tabela -> Cards -> Tabela
        final toCards = find.byTooltip('Visualizar em Cards');
        await _revealInVerticalPage(tester, toCards, delta: -220.0);
        await tester.tap(toCards);
        await tester.pumpAndSettle();
        expect(find.byType(TFDataTable<Segmento>), findsNothing);
        expect(find.byType(TFCard), findsWidgets);

        final toTable = find.byTooltip('Visualizar em Tabela');
        await tester.tap(toTable);
        await tester.pumpAndSettle();
        expect(find.byType(TFDataTable<Segmento>), findsOneWidget);

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '1440x900 / 100%: reutiliza TFPageHeader, preserva colunas, ordenação, busca, callbacks e alternância real Tabela/Cards',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        final segmentos = _buildFictionalSegmentos();
        var backTapped = false;
        var refreshTapped = false;
        var createTapped = false;
        Segmento? edited;
        Segmento? duplicated;
        Segmento? deleted;

        await _pumpSegmentoList(
          tester,
          viewport: const Size(1440, 900),
          textScale: 1.0,
          child: _SegmentoListTestHarness(
            initialSegmentos: segmentos,
            onBack: () => backTapped = true,
            onRefresh: () => refreshTapped = true,
            onCreate: () => createTapped = true,
            onEdit: (s) => edited = s,
            onDuplicate: (s) => duplicated = s,
            onDelete: (s) => deleted = s,
          ),
        );

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
        expect(find.byType(TFPageHeader), findsOneWidget);
        expect(find.byType(TFDataTable<Segmento>), findsOneWidget);

        // Colunas e ordenação preservadas
        for (final header in [
          'Segmento',
          'Descrição',
          'Identificador Visual',
          'Ações',
        ]) {
          expect(
            find.descendant(
              of: find.byType(TFDataTable<Segmento>),
              matching: find.text(header),
            ),
            findsOneWidget,
          );
        }

        final row0Dy = tester.getTopLeft(find.text(segmentos[0].segmento)).dy;
        final row1Dy = tester.getTopLeft(find.text(segmentos[1].segmento)).dy;
        final row2Dy = tester.getTopLeft(find.text(segmentos[2].segmento)).dy;
        expect(row0Dy, lessThan(row1Dy));
        expect(row1Dy, lessThan(row2Dy));

        // Busca por descrição e limpeza inline
        await tester.enterText(find.byType(TextFormField), 'supervisão');
        await tester.pumpAndSettle();
        expect(find.text(_longSegmentoName), findsOneWidget);
        expect(find.text(segmentos[1].segmento), findsNothing);
        expect(find.text('1 segmento encontrado'), findsOneWidget);

        await tester.tap(find.byTooltip('Limpar busca'));
        await tester.pumpAndSettle();
        expect(find.text(segmentos[1].segmento), findsOneWidget);

        // Callbacks de cabeçalho e linha preservados
        await tester.tap(find.byTooltip('Voltar'));
        await tester.tap(find.byTooltip('Atualizar'));
        await tester.tap(find.widgetWithText(TFButton, 'Novo Segmento'));
        await tester.tap(find.byTooltip('Editar "$_longSegmentoName"'));
        await tester.tap(find.byTooltip('Duplicar "$_longSegmentoName"'));
        await tester.tap(find.byTooltip('Excluir "$_longSegmentoName"'));
        await tester.pumpAndSettle();

        expect(backTapped, isTrue);
        expect(refreshTapped, isTrue);
        expect(createTapped, isTrue);
        expect(edited?.id, 'seg-1');
        expect(duplicated?.id, 'seg-1');
        expect(deleted?.id, 'seg-1');

        // Alternância real Tabela -> Cards -> Tabela no desktop (corrige bloqueio || isDesktop)
        await tester.tap(find.byTooltip('Visualizar em Cards'));
        await tester.pumpAndSettle();
        expect(find.byType(TFDataTable<Segmento>), findsNothing);
        expect(find.byType(TFCard), findsNWidgets(3));

        await tester.tap(find.byTooltip('Visualizar em Tabela'));
        await tester.pumpAndSettle();
        expect(find.byType(TFDataTable<Segmento>), findsOneWidget);

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '320x640 / 200%: estados de carregamento, vazio inicial e vazio por busca sem overflow',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        // Carregamento
        await _pumpSegmentoList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          settle: false,
          child: const _SegmentoListTestHarness(
            key: ValueKey('loading'),
            initialSegmentos: [],
            initialLoading: true,
          ),
        );
        await _revealInVerticalPage(
          tester,
          find.text('Carregando segmentos...'),
          settle: false,
        );
        expect(find.text('Carregando segmentos...'), findsOneWidget);
        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);

        // Catálogo vazio
        var createdFromEmpty = false;
        await _pumpSegmentoList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          child: _SegmentoListTestHarness(
            key: const ValueKey('empty-catalog'),
            initialSegmentos: const [],
            onCreate: () => createdFromEmpty = true,
          ),
        );
        final createFirstFinder = find.widgetWithText(
          TFButton,
          'Cadastrar Primeiro Segmento',
        );
        await _revealInVerticalPage(tester, createFirstFinder);
        expect(find.text('Nenhum segmento cadastrado'), findsOneWidget);
        expect(
          tester.widget<TFButton>(createFirstFinder).allowMultiline,
          isTrue,
        );
        _expectWithinHorizontalViewport(tester, createFirstFinder, 320);

        await tester.tap(createFirstFinder);
        await tester.pumpAndSettle();
        expect(createdFromEmpty, isTrue);

        // Busca sem resultados
        final segmentos = _buildFictionalSegmentos();
        await _pumpSegmentoList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          child: _SegmentoListTestHarness(
            key: const ValueKey('empty-search'),
            initialSegmentos: segmentos,
            initialSearch: 'inexistente-xyz',
          ),
        );
        final clearEmptyFinder = find.widgetWithText(TFButton, 'Limpar Busca');
        await _revealInVerticalPage(tester, clearEmptyFinder);
        expect(find.text('Nenhum segmento encontrado'), findsOneWidget);
        expect(
          tester.widget<TFButton>(clearEmptyFinder).allowMultiline,
          isTrue,
        );
        _expectWithinHorizontalViewport(tester, clearEmptyFinder, 320);

        await tester.tap(clearEmptyFinder);
        await tester.pumpAndSettle();
        await _revealInVerticalPage(tester, find.byType(TFCard).first);
        expect(find.byType(TFCard), findsWidgets);

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Escopo estrito ao Claro: temas Escuro e AXIA preservam árvore e fluxos anteriores',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        final legacySegmentos = [
          Segmento(
            id: 'seg-legacy-1',
            segmento: 'Elétrica',
            descricao: 'Manutenção elétrica operacional',
            cor: '#1E40AF',
            corTexto: '#FFFFFF',
          ),
        ];

        for (final entry in <(String, ThemeData, Color)>[
          ('Escuro', TaskFlowTheme.dark(), TFSemanticColors.dark().background),
          ('AXIA', TaskFlowTheme.axia(), TFSemanticColors.axia().background),
        ]) {
          var refreshCount = 0;
          Segmento? edited;

          await _pumpSegmentoList(
            tester,
            viewport: const Size(1440, 900),
            textScale: 1.0,
            theme: entry.$2,
            child: _SegmentoListTestHarness(
              key: ValueKey('legacy-${entry.$1}'),
              initialSegmentos: legacySegmentos,
              onRefresh: () => refreshCount++,
              onEdit: (s) => edited = s,
            ),
          );

          expect(errors, isEmpty);
          expect(tester.takeException(), isNull);

          final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
          expect(scaffold.backgroundColor, entry.$3);

          // Árvore legada preservada: TFPageHeader com TFButton('Atualizar') e Novo Segmento sem allowMultiline
          expect(find.byType(TFPageHeader), findsOneWidget);
          final legacyRefreshButton = find.widgetWithText(TFButton, 'Atualizar');
          expect(legacyRefreshButton, findsOneWidget);
          expect(find.byTooltip('Atualizar'), findsNothing);

          final legacyCreateButton = find.widgetWithText(
            TFButton,
            'Novo Segmento',
          );
          expect(
            tester.widget<TFButton>(legacyCreateButton).allowMultiline,
            isFalse,
          );

          await tester.tap(legacyRefreshButton);
          await tester.tap(find.byTooltip('Editar "Elétrica"'));
          await tester.pumpAndSettle();
          expect(refreshCount, 1);
          expect(edited?.id, 'seg-legacy-1');
        }
      },
    );
  });
}
