import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/tipo_atividade.dart';
import 'package:task2026/widgets/tipo_atividade_list_view.dart';

List<TipoAtividade> _buildFictionalTiposAtividade() {
  return [
    TipoAtividade(
      id: 'ta-01',
      codigo: 'MAN-PREV-SUB-500KV-EXTRA-LONGO-2026',
      descricao:
          'Manutenção preventiva e corretiva integrada de transformadores de potência, disjuntores e barramentos de subestações em extra alta tensão 500kV',
      ativo: true,
      cor: '#2563EB',
    ),
    TipoAtividade(
      id: 'ta-02',
      codigo: 'INS-LIN-230',
      descricao:
          'Inspeção termográfica e visual em linhas de transmissão 230kV',
      ativo: false,
      cor: '#16A34A',
    ),
    TipoAtividade(
      id: 'ta-03',
      codigo: 'AUT-PRO-DIG',
      descricao:
          'Configuração e ensaio de relés digitais e proteção de alimentadores',
      ativo: true,
      cor: '#F59E0B',
    ),
    TipoAtividade(
      id: 'ta-04',
      codigo: 'EMG-DES-001',
      descricao:
          'Atendimento emergencial com cor padrão sem hexadecimal definido',
      ativo: true,
    ),
  ];
}

class _TipoAtividadeListClaroHarness extends StatefulWidget {
  final List<TipoAtividade> initialTipos;
  final bool initialLoading;
  final String initialSearch;
  final VoidCallback? onBack;
  final VoidCallback? onCreate;
  final VoidCallback? onRefresh;
  final ValueChanged<TipoAtividade>? onEdit;
  final ValueChanged<TipoAtividade>? onDuplicate;
  final ValueChanged<TipoAtividade>? onDelete;

  const _TipoAtividadeListClaroHarness({
    super.key,
    required this.initialTipos,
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
  State<_TipoAtividadeListClaroHarness> createState() =>
      _TipoAtividadeListClaroHarnessState();
}

class _TipoAtividadeListClaroHarnessState
    extends State<_TipoAtividadeListClaroHarness> {
  late final TextEditingController _searchController;
  late List<TipoAtividade> _tipos;
  late List<TipoAtividade> _filteredTipos;
  late bool _isLoading;
  bool _isTableView = true;

  @override
  void initState() {
    super.initState();
    _tipos = List<TipoAtividade>.of(widget.initialTipos);
    _isLoading = widget.initialLoading;
    _searchController = TextEditingController(text: widget.initialSearch);
    _filteredTipos = _applySearch(_tipos);
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void didUpdateWidget(covariant _TipoAtividadeListClaroHarness oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTipos != widget.initialTipos ||
        oldWidget.initialLoading != widget.initialLoading) {
      _tipos = List<TipoAtividade>.of(widget.initialTipos);
      _isLoading = widget.initialLoading;
      _filteredTipos = _applySearch(_tipos);
    }
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  List<TipoAtividade> _applySearch(List<TipoAtividade> source) {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) {
      return List<TipoAtividade>.of(source);
    }
    return source.where((tipo) {
      return tipo.codigo.toLowerCase().contains(query) ||
          tipo.descricao.toLowerCase().contains(query);
    }).toList();
  }

  void _onSearchChanged() {
    setState(() {
      _filteredTipos = _applySearch(_tipos);
    });
  }

  @override
  Widget build(BuildContext context) {
    return TipoAtividadeListViewPresentation(
      hasAnyTiposAtividade: _tipos.isNotEmpty,
      filteredTiposAtividade: _filteredTipos,
      isLoading: _isLoading,
      isTableView: _isTableView,
      searchController: _searchController,
      onBack: widget.onBack ?? () {},
      onCreate: widget.onCreate ?? () {},
      onToggleView: () => setState(() => _isTableView = !_isTableView),
      onRefresh: widget.onRefresh ?? () {},
      onClearSearch: () => _searchController.clear(),
      onEdit: widget.onEdit ?? (_) {},
      onDuplicate: widget.onDuplicate ?? (_) {},
      onDelete: widget.onDelete ?? (_) {},
    );
  }
}

Future<void> _pumpTipoAtividadeList(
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
    alignment: 0.5,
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
  await _revealInVerticalPage(tester, finder, delta: delta);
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

void _expectClaroAtivoBadgeColors(WidgetTester tester, Finder scope) {
  final ativoTextFinder = find
      .descendant(
        of: find.descendant(
          of: scope,
          matching: find.byType(TFStatusBadge),
        ),
        matching: find.text('Ativo'),
      )
      .first;
  final ativoText = tester.widget<Text>(ativoTextFinder);
  expect(ativoText.style?.color, TFPrimitiveColors.green700);

  final containerFinder = find
      .ancestor(
        of: ativoTextFinder,
        matching: find.byType(Container),
      )
      .first;
  final container = tester.widget<Container>(containerFinder);
  final decoration = container.decoration as BoxDecoration?;
  expect(decoration?.color, TFSemanticColors.light().successBackground);
}

void main() {
  group('UI-CONF-002.09L — Lista de Tipos de Atividade (Tema Claro)', () {
    testWidgets(
      '320x640 / 200%: preserva título, ações 40x40 em Wrap, busca sem compressão, texto longo e ações de card sem overflow',
      (tester) async {
        final tipos = _buildFictionalTiposAtividade();
        var backCount = 0;
        var createCount = 0;
        var refreshCount = 0;
        TipoAtividade? edited;
        TipoAtividade? duplicated;
        TipoAtividade? deleted;

        await _pumpTipoAtividadeList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          child: _TipoAtividadeListClaroHarness(
            initialTipos: tipos,
            onBack: () => backCount++,
            onCreate: () => createCount++,
            onRefresh: () => refreshCount++,
            onEdit: (t) => edited = t,
            onDuplicate: (t) => duplicated = t,
            onDelete: (t) => deleted = t,
          ),
        );

        expect(tester.takeException(), isNull);

        // Valida Tema Claro ativo
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, TFSemanticColors.light().background);

        // Título, subtítulo e ação principal dentro de 320px
        expect(find.text('Tipos de Atividade'), findsOneWidget);
        expect(
          find.text(
            'Configuração de categorias, cores do Gantt e segmentos operacionais',
          ),
          findsOneWidget,
        );
        _expectWithinHorizontalViewport(
          tester,
          find.text('Tipos de Atividade'),
          320.0,
        );

        final createButtonFinder = find.widgetWithText(TFButton, 'Novo Tipo');
        expect(createButtonFinder, findsOneWidget);
        expect(
          tester.widget<TFButton>(createButtonFinder).allowMultiline,
          isTrue,
        );
        _expectWithinHorizontalViewport(tester, createButtonFinder, 320.0);

        // Botões secundários do cabeçalho ficam em 40x40 lado a lado (não em linhas inteiras)
        final toggleFinder = find.byTooltip('Visualizar em Lista');
        final refreshFinder = find.byTooltip('Recarregar tipos');
        expect(toggleFinder, findsOneWidget);
        expect(refreshFinder, findsOneWidget);

        final toggleRect = tester.getRect(toggleFinder);
        final refreshRect = tester.getRect(refreshFinder);
        expect(toggleRect.size, const Size(40.0, 40.0));
        expect(refreshRect.size, const Size(40.0, 40.0));
        expect((refreshRect.top - toggleRect.top).abs(), lessThanOrEqualTo(1.0));
        expect(refreshRect.left, greaterThanOrEqualTo(toggleRect.right));
        _expectWithinHorizontalViewport(tester, toggleFinder, 320.0);
        _expectWithinHorizontalViewport(tester, refreshFinder, 320.0);

        // Aciona Voltar, Novo Tipo e Recarregar
        await _tapInVerticalPage(tester, find.byTooltip('Voltar'));
        expect(backCount, 1);

        await _tapInVerticalPage(tester, createButtonFinder);
        expect(createCount, 1);

        await _tapInVerticalPage(tester, refreshFinder);
        expect(refreshCount, 1);

        // Busca compacta: rótulo legível e campo amplo que não reduz após digitação
        final searchLabelFinder = find.text('Buscar por código ou descrição');
        await _revealInVerticalPage(tester, searchLabelFinder);
        expect(searchLabelFinder, findsOneWidget);
        _expectWithinHorizontalViewport(tester, searchLabelFinder, 320.0);

        final searchFieldFinder = find.byType(TextFormField);
        await _revealInVerticalPage(tester, searchFieldFinder);
        expect(searchFieldFinder.hitTestable(), findsOneWidget);
        final editableFinder = find.byType(EditableText);
        final editableWidthBefore = tester.getSize(editableFinder).width;
        expect(editableWidthBefore, greaterThanOrEqualTo(220.0));

        await tester.enterText(searchFieldFinder, 'MAN-PREV');
        await tester.pumpAndSettle();

        final editableWidthAfter = tester.getSize(editableFinder).width;
        expect(
          editableWidthAfter,
          greaterThanOrEqualTo(editableWidthBefore - 1.0),
        );
        expect(editableWidthAfter, greaterThanOrEqualTo(220.0));
        expect(find.text('1 tipo de atividade encontrado'), findsOneWidget);

        final clearSearchBtnFinder =
            find.widgetWithText(TFButton, 'Limpar busca');
        await _revealInVerticalPage(tester, clearSearchBtnFinder);
        expect(
          tester.widget<TFButton>(clearSearchBtnFinder).allowMultiline,
          isTrue,
        );
        _expectWithinHorizontalViewport(tester, clearSearchBtnFinder, 320.0);

        // Card filtrado com código longo, status e descrição completa sem truncamento
        final cardFinder = find.byType(TFCard);
        final longCodeFinder = find.descendant(
          of: cardFinder,
          matching: find.text(tipos.first.codigo),
        );
        await _revealInVerticalPage(tester, longCodeFinder);
        expect(cardFinder, findsOneWidget);
        _expectWithinHorizontalViewport(tester, longCodeFinder, 320.0);

        final longDescFinder = find.descendant(
          of: cardFinder,
          matching: find.text(tipos.first.descricao),
        );
        await _revealInVerticalPage(tester, longDescFinder);
        final descText = tester.widget<Text>(longDescFinder);
        expect(descText.softWrap, isTrue);
        expect(descText.maxLines, isNull);
        expect(descText.overflow, isNull);
        _expectWithinHorizontalViewport(tester, longDescFinder, 320.0);

        expect(
          find.descendant(of: cardFinder, matching: find.text('Ativo')),
          findsOneWidget,
        );
        _expectClaroAtivoBadgeColors(tester, cardFinder);

        // Ações do card: Editar multilinha + ícones 40x40 em Wrap, sem sobreposição
        final editFinder = find.descendant(
          of: cardFinder,
          matching: find.widgetWithText(TFButton, 'Editar'),
        );
        final duplicateFinder = find.descendant(
          of: cardFinder,
          matching: find.byTooltip('Duplicar'),
        );
        final deleteFinder = find.descendant(
          of: cardFinder,
          matching: find.byTooltip('Excluir'),
        );

        await _revealInVerticalPage(tester, editFinder);
        expect(tester.widget<TFButton>(editFinder).allowMultiline, isTrue);
        _expectWithinHorizontalViewport(tester, editFinder, 320.0);

        await _revealInVerticalPage(tester, duplicateFinder);
        await _revealInVerticalPage(tester, deleteFinder);

        final editRect = tester.getRect(editFinder);
        final dupRect = tester.getRect(duplicateFinder);
        final delRect = tester.getRect(deleteFinder);
        expect(dupRect.size, const Size(40.0, 40.0));
        expect(delRect.size, const Size(40.0, 40.0));
        expect(editRect.overlaps(dupRect), isFalse);
        expect(editRect.overlaps(delRect), isFalse);
        expect(dupRect.overlaps(delRect), isFalse);
        _expectWithinHorizontalViewport(tester, duplicateFinder, 320.0);
        _expectWithinHorizontalViewport(tester, deleteFinder, 320.0);

        await _tapInVerticalPage(tester, editFinder);
        expect(edited?.id, 'ta-01');

        await _tapInVerticalPage(tester, duplicateFinder);
        expect(duplicated?.id, 'ta-01');

        await _tapInVerticalPage(tester, deleteFinder);
        expect(deleted?.id, 'ta-01');

        // Limpa busca e confirma restauração dos demais registros
        await _tapInVerticalPage(
          tester,
          clearSearchBtnFinder,
          delta: -200.0,
        );

        final inactiveCodeFinder = find.descendant(
          of: find.byType(TFCard),
          matching: find.text('INS-LIN-230'),
        );
        await _revealInVerticalPage(tester, inactiveCodeFinder);
        expect(inactiveCodeFinder, findsOneWidget);
        expect(
          find.descendant(
            of: find.ancestor(
              of: inactiveCodeFinder,
              matching: find.byType(TFCard),
            ),
            matching: find.text('Inativo'),
          ),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '390x844 / 160%: mantém busca ampla após filtro, botões 40x40 em Wrap, cards legíveis e ações funcionais',
      (tester) async {
        final tipos = _buildFictionalTiposAtividade();
        TipoAtividade? edited;
        TipoAtividade? duplicated;
        TipoAtividade? deleted;

        await _pumpTipoAtividadeList(
          tester,
          viewport: const Size(390, 844),
          textScale: 1.6,
          child: _TipoAtividadeListClaroHarness(
            initialTipos: tipos,
            onEdit: (t) => edited = t,
            onDuplicate: (t) => duplicated = t,
            onDelete: (t) => deleted = t,
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Tipos de Atividade'), findsOneWidget);
        expect(find.byType(TFCard), findsWidgets);

        // Ações do cabeçalho dentro de 390px com 40x40 explícito
        final toggleRect = tester.getRect(find.byTooltip('Visualizar em Lista'));
        final refreshRect = tester.getRect(find.byTooltip('Recarregar tipos'));
        expect(toggleRect.size, const Size(40.0, 40.0));
        expect(refreshRect.size, const Size(40.0, 40.0));
        expect((refreshRect.top - toggleRect.top).abs(), lessThanOrEqualTo(1.0));
        expect(refreshRect.left, greaterThanOrEqualTo(toggleRect.right));
        _expectWithinHorizontalViewport(
          tester,
          find.widgetWithText(TFButton, 'Novo Tipo'),
          390.0,
        );

        // Busca mantém largura ampla antes e depois de filtrar
        final searchFieldFinder = find.byType(TextFormField);
        await _revealInVerticalPage(tester, searchFieldFinder);
        expect(searchFieldFinder.hitTestable(), findsOneWidget);
        final editableFinder = find.byType(EditableText);
        final widthBefore = tester.getSize(editableFinder).width;
        expect(widthBefore, greaterThanOrEqualTo(280.0));

        await tester.enterText(searchFieldFinder, 'Inspeção');
        await tester.pumpAndSettle();

        final widthAfter = tester.getSize(editableFinder).width;
        expect(widthAfter, greaterThanOrEqualTo(widthBefore - 1.0));
        expect(find.text('1 tipo de atividade encontrado'), findsOneWidget);

        // Registro filtrado com status Inativo e ações 40x40 na mesma linha
        final cardFinder = find.byType(TFCard);
        final codeFinder = find.descendant(
          of: cardFinder,
          matching: find.text('INS-LIN-230'),
        );
        await _revealInVerticalPage(tester, codeFinder);
        expect(codeFinder, findsOneWidget);
        expect(
          find.descendant(of: cardFinder, matching: find.text('Inativo')),
          findsOneWidget,
        );
        _expectWithinHorizontalViewport(tester, codeFinder, 390.0);

        final editFinder = find.descendant(
          of: cardFinder,
          matching: find.widgetWithText(TFButton, 'Editar'),
        );
        final duplicateFinder = find.descendant(
          of: cardFinder,
          matching: find.byTooltip('Duplicar'),
        );
        final deleteFinder = find.descendant(
          of: cardFinder,
          matching: find.byTooltip('Excluir'),
        );
        await _revealInVerticalPage(tester, editFinder);

        final dupRect = tester.getRect(duplicateFinder);
        final delRect = tester.getRect(deleteFinder);
        expect(dupRect.size, const Size(40.0, 40.0));
        expect(delRect.size, const Size(40.0, 40.0));
        expect((delRect.top - dupRect.top).abs(), lessThanOrEqualTo(1.0));
        expect(delRect.left, greaterThanOrEqualTo(dupRect.right));
        _expectWithinHorizontalViewport(tester, deleteFinder, 390.0);

        await _tapInVerticalPage(tester, editFinder);
        expect(edited?.id, 'ta-02');

        await _tapInVerticalPage(tester, duplicateFinder);
        expect(duplicated?.id, 'ta-02');

        await _tapInVerticalPage(tester, deleteFinder);
        expect(deleted?.id, 'ta-02');

        // Limpar busca restaura a lista completa
        final clearSearchBtnFinder =
            find.widgetWithText(TFButton, 'Limpar busca');
        await _tapInVerticalPage(
          tester,
          clearSearchBtnFinder,
          delta: -200.0,
        );

        final restoredCodeFinder = find.descendant(
          of: find.byType(TFCard),
          matching: find.text('AUT-PRO-DIG'),
        );
        await _revealInVerticalPage(tester, restoredCodeFinder);
        expect(restoredCodeFinder, findsOneWidget);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '768x900 / 160%: preserva tabela com 5 colunas, badges e ações dentro da viewport, busca e alternância tabela/lista',
      (tester) async {
        final tipos = _buildFictionalTiposAtividade();
        TipoAtividade? edited;
        TipoAtividade? duplicated;
        TipoAtividade? deleted;

        await _pumpTipoAtividadeList(
          tester,
          viewport: const Size(768, 900),
          textScale: 1.6,
          child: _TipoAtividadeListClaroHarness(
            initialTipos: tipos,
            onEdit: (t) => edited = t,
            onDuplicate: (t) => duplicated = t,
            onDelete: (t) => deleted = t,
          ),
        );

        expect(tester.takeException(), isNull);
        final tableFinder = find.byType(TFDataTable<TipoAtividade>);
        expect(tableFinder, findsOneWidget);

        // Todas as 5 colunas da tabela cabem dentro de 768px sem corte lateral
        for (final header in ['Código', 'Descrição', 'Cor', 'Status', 'Ações']) {
          final headerFinder = find.descendant(
            of: tableFinder,
            matching: find.text(header),
          );
          await _revealInVerticalPage(tester, headerFinder);
          expect(headerFinder, findsOneWidget);
          _expectWithinHorizontalViewport(tester, headerFinder, 768.0);
        }

        // Dados e badges Ativo/Inativo legíveis na tabela
        expect(
          find.descendant(
            of: tableFinder,
            matching: find.text(tipos.first.codigo),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: tableFinder,
            matching: find.text(tipos.first.descricao),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: tableFinder, matching: find.text('Ativo')),
          findsWidgets,
        );
        _expectClaroAtivoBadgeColors(tester, tableFinder);
        expect(
          find.descendant(of: tableFinder, matching: find.text('Inativo')),
          findsOneWidget,
        );

        // Todas as 3 ações da linha estão dentro de 768px e acionáveis
        final editAction = find
            .descendant(
              of: tableFinder,
              matching: find.byTooltip('Editar tipo'),
            )
            .first;
        final duplicateAction = find
            .descendant(
              of: tableFinder,
              matching: find.byTooltip('Duplicar tipo'),
            )
            .first;
        final deleteAction = find
            .descendant(
              of: tableFinder,
              matching: find.byTooltip('Excluir tipo'),
            )
            .first;

        await _revealInVerticalPage(tester, editAction);
        _expectWithinHorizontalViewport(tester, editAction, 768.0);
        _expectWithinHorizontalViewport(tester, duplicateAction, 768.0);
        _expectWithinHorizontalViewport(tester, deleteAction, 768.0);

        await _tapInVerticalPage(tester, editAction);
        expect(edited?.id, 'ta-01');

        await _tapInVerticalPage(tester, duplicateAction);
        expect(duplicated?.id, 'ta-01');

        await _tapInVerticalPage(tester, deleteAction);
        expect(deleted?.id, 'ta-01');

        // Busca confortável e limpeza inline
        final searchFieldFinder = find.byType(TextFormField);
        await _revealInVerticalPage(tester, searchFieldFinder, delta: -200.0);
        expect(searchFieldFinder.hitTestable(), findsOneWidget);
        await tester.enterText(searchFieldFinder, 'AUT-PRO-DIG');
        await tester.pumpAndSettle();
        expect(
          tester.getSize(find.byType(EditableText)).width,
          greaterThanOrEqualTo(500.0),
        );
        expect(find.text('1 tipo de atividade encontrado'), findsOneWidget);
        expect(
          find.descendant(
            of: tableFinder,
            matching: find.text('AUT-PRO-DIG'),
          ),
          findsOneWidget,
        );

        final clearInlineFinder = find.descendant(
          of: find.byType(TFTextField),
          matching: find.byTooltip('Limpar busca'),
        );
        expect(clearInlineFinder, findsOneWidget);
        await _tapInVerticalPage(tester, clearInlineFinder, delta: -200.0);
        expect(
          find.descendant(
            of: tableFinder,
            matching: find.text(tipos.first.codigo),
          ),
          findsOneWidget,
        );

        // Alternância Tabela -> Lista (cards) -> Tabela
        final toListFinder = find.byTooltip('Visualizar em Lista');
        await _tapInVerticalPage(tester, toListFinder, delta: -200.0);
        expect(tableFinder, findsNothing);
        expect(find.byType(TFCard), findsWidgets);

        final toTableFinder = find.byTooltip('Visualizar em Tabela');
        await _tapInVerticalPage(tester, toTableFinder, delta: -200.0);
        expect(tableFinder, findsOneWidget);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '1440x900 / 100%: reutiliza TFPageHeader, preserva tabela, colunas, busca ampla, ações e alternância',
      (tester) async {
        final tipos = _buildFictionalTiposAtividade();
        var backTapped = false;
        var refreshTapped = false;
        var createTapped = false;
        TipoAtividade? edited;
        TipoAtividade? duplicated;
        TipoAtividade? deleted;

        await _pumpTipoAtividadeList(
          tester,
          viewport: const Size(1440, 900),
          textScale: 1.0,
          child: _TipoAtividadeListClaroHarness(
            initialTipos: tipos,
            onBack: () => backTapped = true,
            onRefresh: () => refreshTapped = true,
            onCreate: () => createTapped = true,
            onEdit: (t) => edited = t,
            onDuplicate: (t) => duplicated = t,
            onDelete: (t) => deleted = t,
          ),
        );

        expect(tester.takeException(), isNull);
        final tableFinder = find.byType(TFDataTable<TipoAtividade>);
        expect(find.byType(TFPageHeader), findsOneWidget);
        expect(tableFinder, findsOneWidget);
        _expectClaroAtivoBadgeColors(tester, tableFinder);

        for (final header in ['Código', 'Descrição', 'Cor', 'Status', 'Ações']) {
          expect(
            find.descendant(of: tableFinder, matching: find.text(header)),
            findsOneWidget,
          );
        }

        // Ordem vertical preservada dos registros
        final row0Dy = tester
            .getTopLeft(
              find.descendant(
                of: tableFinder,
                matching: find.text(tipos[0].codigo),
              ),
            )
            .dy;
        final row1Dy = tester
            .getTopLeft(
              find.descendant(
                of: tableFinder,
                matching: find.text(tipos[1].codigo),
              ),
            )
            .dy;
        final row2Dy = tester
            .getTopLeft(
              find.descendant(
                of: tableFinder,
                matching: find.text(tipos[2].codigo),
              ),
            )
            .dy;
        expect(row0Dy, lessThan(row1Dy));
        expect(row1Dy, lessThan(row2Dy));

        // Ações de cabeçalho e linha preservadas
        final backFinder = find.byTooltip('Voltar');
        final refreshFinder = find.byTooltip('Recarregar tipos');
        final createFinder = find.widgetWithText(TFButton, 'Novo Tipo');
        final editFirstFinder = find
            .descendant(of: tableFinder, matching: find.byTooltip('Editar tipo'))
            .first;
        final duplicateFirstFinder = find
            .descendant(
              of: tableFinder,
              matching: find.byTooltip('Duplicar tipo'),
            )
            .first;
        final deleteFirstFinder = find
            .descendant(
              of: tableFinder,
              matching: find.byTooltip('Excluir tipo'),
            )
            .first;

        expect(backFinder.hitTestable(), findsOneWidget);
        expect(refreshFinder.hitTestable(), findsOneWidget);
        expect(createFinder.hitTestable(), findsOneWidget);
        expect(editFirstFinder.hitTestable(), findsOneWidget);
        expect(duplicateFirstFinder.hitTestable(), findsOneWidget);
        expect(deleteFirstFinder.hitTestable(), findsOneWidget);

        await tester.tap(backFinder);
        await tester.tap(refreshFinder);
        await tester.tap(createFinder);
        await tester.tap(editFirstFinder);
        await tester.tap(duplicateFirstFinder);
        await tester.tap(deleteFirstFinder);
        await tester.pumpAndSettle();

        expect(backTapped, isTrue);
        expect(refreshTapped, isTrue);
        expect(createTapped, isTrue);
        expect(edited?.id, 'ta-01');
        expect(duplicated?.id, 'ta-01');
        expect(deleted?.id, 'ta-01');

        // Busca ampla por descrição e limpeza
        await tester.enterText(find.byType(TextFormField), 'relés digitais');
        await tester.pumpAndSettle();
        expect(
          tester.getSize(find.byType(EditableText)).width,
          greaterThanOrEqualTo(1000.0),
        );
        expect(find.text('1 tipo de atividade encontrado'), findsOneWidget);
        expect(
          find.descendant(of: tableFinder, matching: find.text('AUT-PRO-DIG')),
          findsOneWidget,
        );

        final clearInlineFinder = find.descendant(
          of: find.byType(TFTextField),
          matching: find.byTooltip('Limpar busca'),
        );
        expect(clearInlineFinder.hitTestable(), findsOneWidget);
        await tester.tap(clearInlineFinder);
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: tableFinder, matching: find.text('EMG-DES-001')),
          findsOneWidget,
        );

        // Alternância tabela/lista em 1440/100%
        await tester.tap(find.byTooltip('Visualizar em Lista'));
        await tester.pumpAndSettle();
        expect(find.byType(TFCard), findsNWidgets(4));

        await tester.tap(find.byTooltip('Visualizar em Tabela'));
        await tester.pumpAndSettle();
        expect(tableFinder, findsOneWidget);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '320x640 / 200%: renderiza estados de carregamento, catálogo vazio e busca sem resultados sem overflow',
      (tester) async {
        // Estado de carregamento
        await _pumpTipoAtividadeList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          settle: false,
          child: const _TipoAtividadeListClaroHarness(
            key: ValueKey('loading'),
            initialTipos: [],
            initialLoading: true,
          ),
        );
        await _revealInVerticalPage(
          tester,
          find.text('Carregando tipos de atividade...'),
          settle: false,
        );
        expect(find.byType(TFLoading), findsOneWidget);
        expect(find.text('Carregando tipos de atividade...'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Estado de catálogo vazio
        var createdFirst = false;
        await _pumpTipoAtividadeList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          child: _TipoAtividadeListClaroHarness(
            key: const ValueKey('empty-catalog'),
            initialTipos: const [],
            onCreate: () => createdFirst = true,
          ),
        );
        await _revealInVerticalPage(
          tester,
          find.text('Nenhum tipo cadastrado'),
        );
        expect(find.text('Nenhum tipo cadastrado'), findsOneWidget);

        final createFirstFinder = find.descendant(
          of: find.byType(TFEmptyState),
          matching: find.widgetWithText(TFButton, 'Cadastrar Primeiro Tipo'),
        );
        await _revealInVerticalPage(tester, createFirstFinder);
        expect(
          tester.widget<TFButton>(createFirstFinder).allowMultiline,
          isTrue,
        );
        _expectWithinHorizontalViewport(tester, createFirstFinder, 320.0);
        await _tapInVerticalPage(tester, createFirstFinder);
        expect(createdFirst, isTrue);

        // Estado de busca sem resultados e recuperação via Limpar Busca
        await _pumpTipoAtividadeList(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
          child: _TipoAtividadeListClaroHarness(
            key: const ValueKey('empty-search'),
            initialTipos: _buildFictionalTiposAtividade(),
            initialSearch: 'termo-inexistente-xyz',
          ),
        );
        final emptyCountFinder = find.text('0 tipos de atividade encontrados');
        await _revealInVerticalPage(tester, emptyCountFinder);
        expect(emptyCountFinder, findsOneWidget);

        await _revealInVerticalPage(
          tester,
          find.text('Nenhum tipo de atividade encontrado'),
        );
        expect(find.text('Nenhum tipo de atividade encontrado'), findsOneWidget);

        final clearEmptyFinder = find.descendant(
          of: find.byType(TFEmptyState),
          matching: find.widgetWithText(TFButton, 'Limpar Busca'),
        );
        await _revealInVerticalPage(tester, clearEmptyFinder);
        expect(
          tester.widget<TFButton>(clearEmptyFinder).allowMultiline,
          isTrue,
        );
        _expectWithinHorizontalViewport(tester, clearEmptyFinder, 320.0);
        await _tapInVerticalPage(tester, clearEmptyFinder);

        expect(find.text('Nenhum tipo de atividade encontrado'), findsNothing);
        await _revealInVerticalPage(tester, find.byType(TFCard).first);
        expect(find.byType(TFCard), findsWidgets);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Temas Escuro e AXIA preservam árvore visual e comportamento legados inalterados',
      (tester) async {
        final simpleTipos = [
          TipoAtividade(
            id: 'ta-a',
            codigo: 'TA-01',
            descricao: 'Atividade Alpha',
            ativo: true,
            cor: '#2563EB',
          ),
          TipoAtividade(
            id: 'ta-b',
            codigo: 'TA-02',
            descricao: 'Atividade Beta',
            ativo: false,
            cor: '#16A34A',
          ),
        ];

        final themes = <String, ThemeData>{
          'dark': TaskFlowTheme.dark(),
          'axia': TaskFlowTheme.axia(),
        };

        for (final entry in themes.entries) {
          // Desktop 1440x900
          await _pumpTipoAtividadeList(
            tester,
            viewport: const Size(1440, 900),
            textScale: 1.0,
            theme: entry.value,
            child: _TipoAtividadeListClaroHarness(
              key: ValueKey('legacy-desktop-${entry.key}'),
              initialTipos: simpleTipos,
            ),
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(TFPageHeader), findsOneWidget);
          expect(find.byType(CustomScrollView), findsNothing);
          expect(find.byType(TFDataTable<TipoAtividade>), findsOneWidget);
          expect(find.byType(TFStatusBadge), findsNWidgets(2));
          final legacyColors =
              entry.value.extension<TaskFlowThemeExtension>()!.colors;
          final legacyAtivoText = tester.widget<Text>(
            find.descendant(
              of: find.byType(TFStatusBadge),
              matching: find.text('Ativo'),
            ),
          );
          expect(legacyAtivoText.style?.color, legacyColors.success);
          expect(
            tester
                .widget<TFButton>(find.widgetWithText(TFButton, 'Novo Tipo'))
                .allowMultiline,
            isFalse,
          );

          // Mobile 390x844 também preserva árvore legada (sem CustomScrollView nem rótulo compacto do Claro)
          await _pumpTipoAtividadeList(
            tester,
            viewport: const Size(390, 844),
            textScale: 1.0,
            theme: entry.value,
            child: _TipoAtividadeListClaroHarness(
              key: ValueKey('legacy-mobile-${entry.key}'),
              initialTipos: simpleTipos,
            ),
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(TFPageHeader), findsOneWidget);
          expect(find.byType(CustomScrollView), findsNothing);
          expect(find.text('Buscar por código ou descrição'), findsNothing);
          expect(find.byType(TFCard), findsNWidgets(2));
        }
      },
    );
  });
}
