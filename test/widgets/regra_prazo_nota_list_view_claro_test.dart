import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/regra_prazo_nota.dart';
import 'package:task2026/models/segmento.dart';
import 'package:task2026/widgets/regra_prazo_nota_list_view.dart';

Map<String, Segmento> _buildFictionalSegmentos() {
  return {
    'seg-lt': Segmento(
      id: 'seg-lt',
      segmento: 'Linhas de Transmissão Extra Alta Tensão',
    ),
    'seg-sub': Segmento(
      id: 'seg-sub',
      segmento: 'Subestações Regionais Integradas',
    ),
    'seg-prot': Segmento(
      id: 'seg-prot',
      segmento: 'Proteção, Controle e Automação',
    ),
    'seg-faixa': Segmento(
      id: 'seg-faixa',
      segmento: 'Faixa de Servidão e Meio Ambiente',
    ),
  };
}

List<RegraPrazoNota> _buildFictionalRegras() {
  final timestamp = DateTime(2026, 1, 10, 9, 0);
  return [
    RegraPrazoNota(
      id: 'regra-01',
      prioridade: 'Emergência',
      diasPrazo: 2,
      dataReferencia: 'inicio_desejado',
      segmentoIds: const ['seg-lt', 'seg-sub'],
      ativo: true,
      descricao:
          'Atendimento emergencial prioritário para restabelecimento operacional em linhas e subestações críticas',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    RegraPrazoNota(
      id: 'regra-02',
      prioridade: 'Por Oportunidade',
      diasPrazo: 180,
      dataReferencia: 'criacao',
      segmentoIds: const ['seg-lt', 'seg-sub', 'seg-prot'],
      ativo: true,
      descricao:
          'Execução programada aproveitando janela de desligamento coordenado de longa duração',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    RegraPrazoNota(
      id: 'regra-03',
      prioridade: 'Urgência',
      diasPrazo: 5,
      dataReferencia: 'inicio_desejado',
      segmentoIds: const ['seg-prot'],
      ativo: true,
      descricao: 'Correção de anomalias em relés e teleproteção',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    RegraPrazoNota(
      id: 'regra-04',
      prioridade: 'Alta',
      diasPrazo: 15,
      dataReferencia: 'criacao',
      segmentoIds: const [],
      ativo: true,
      descricao: 'Regra ampla para notas de prioridade alta',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    RegraPrazoNota(
      id: 'regra-05',
      prioridade: 'Média',
      diasPrazo: 30,
      dataReferencia: 'criacao',
      segmentoIds: const ['seg-faixa'],
      ativo: true,
      descricao: 'Manutenção preventiva da faixa de servidão',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    RegraPrazoNota(
      id: 'regra-06',
      prioridade: 'Baixa',
      diasPrazo: 60,
      dataReferencia: 'criacao',
      segmentoIds: const [],
      ativo: false,
      descricao: 'Regra desativada para revisão normativa',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    RegraPrazoNota(
      id: 'regra-07',
      prioridade: 'Monitoramento',
      diasPrazo: 90,
      dataReferencia: 'criacao',
      segmentoIds: const ['seg-sub'],
      ativo: true,
      descricao: 'Acompanhamento termográfico periódico',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    RegraPrazoNota(
      id: 'regra-08',
      prioridade: 'Alta',
      diasPrazo: 10,
      dataReferencia: 'inicio_desejado',
      segmentoIds: const ['seg-lt'],
      ativo: true,
      descricao: 'Inspeção estrutural de torre',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    RegraPrazoNota(
      id: 'regra-09',
      prioridade: 'Média',
      diasPrazo: 45,
      dataReferencia: 'inicio_desejado',
      segmentoIds: const ['seg-prot'],
      ativo: true,
      descricao: 'Calibração de medidores de painel',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    RegraPrazoNota(
      id: 'regra-10',
      prioridade: 'Baixa',
      diasPrazo: 120,
      dataReferencia: 'criacao',
      segmentoIds: const ['seg-faixa'],
      ativo: true,
      descricao: null,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    RegraPrazoNota(
      id: 'regra-11',
      prioridade: 'Monitoramento',
      diasPrazo: 150,
      dataReferencia: 'inicio_desejado',
      segmentoIds: const ['seg-desconhecido'],
      ativo: true,
      descricao: 'Regra da página 2 com segmento não mapeado',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    RegraPrazoNota(
      id: 'regra-12',
      prioridade: 'Emergência',
      diasPrazo: 1,
      dataReferencia: 'criacao',
      segmentoIds: const [],
      ativo: false,
      descricao: 'Regra de contingência da página 2',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
  ];
}

class _RegraPrazoListClaroHarness extends StatefulWidget {
  final List<RegraPrazoNota> initialRegras;
  final Map<String, Segmento> segmentosMap;
  final bool isLoading;
  final VoidCallback? onBack;
  final VoidCallback? onCreate;
  final VoidCallback? onRefresh;
  final ValueChanged<RegraPrazoNota>? onEdit;
  final ValueChanged<RegraPrazoNota>? onDelete;

  const _RegraPrazoListClaroHarness({
    super.key,
    required this.initialRegras,
    required this.segmentosMap,
    this.isLoading = false,
    this.onBack,
    this.onCreate,
    this.onRefresh,
    this.onEdit,
    this.onDelete,
  });

  @override
  State<_RegraPrazoListClaroHarness> createState() =>
      _RegraPrazoListClaroHarnessState();
}

class _RegraPrazoListClaroHarnessState
    extends State<_RegraPrazoListClaroHarness> {
  static const int _itemsPerPage = 10;

  late final TextEditingController _searchController;
  late List<RegraPrazoNota> _filteredRegras;
  int _currentPage = 1;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _filteredRegras = _filterRegras(widget.initialRegras);
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void didUpdateWidget(covariant _RegraPrazoListClaroHarness oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialRegras != widget.initialRegras ||
        oldWidget.segmentosMap != widget.segmentosMap) {
      _filteredRegras = _filterRegras(widget.initialRegras);
      _currentPage = 1;
    }
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  List<RegraPrazoNota> _filterRegras(List<RegraPrazoNota> source) {
    return RegraPrazoNotaListContent.filterRegras(
      source,
      widget.segmentosMap,
      _searchController.text,
    );
  }

  void _onSearchChanged() {
    setState(() {
      _filteredRegras = _filterRegras(widget.initialRegras);
      _currentPage = 1;
    });
  }

  int get _totalPages =>
      (_filteredRegras.length / _itemsPerPage).ceil().clamp(1, 9999);

  List<RegraPrazoNota> get _paginatedRegras {
    final startIndex = (_currentPage - 1) * _itemsPerPage;
    if (startIndex >= _filteredRegras.length) return const [];
    final endIndex = (startIndex + _itemsPerPage < _filteredRegras.length)
        ? startIndex + _itemsPerPage
        : _filteredRegras.length;
    return _filteredRegras.sublist(startIndex, endIndex);
  }

  @override
  Widget build(BuildContext context) {
    return RegraPrazoNotaListContent(
      hasAnyRegras: widget.initialRegras.isNotEmpty,
      filteredRegras: _filteredRegras,
      paginatedRegras: _paginatedRegras,
      segmentosMap: widget.segmentosMap,
      isLoading: widget.isLoading,
      searchController: _searchController,
      currentPage: _currentPage,
      totalPages: _totalPages,
      onBack: widget.onBack ?? () {},
      onCreate: widget.onCreate ?? () {},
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

Future<void> _pumpRegraPrazoViewport(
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
  int maxScrolls = 80,
  bool settle = true,
}) async {
  await tester.scrollUntilVisible(
    finder,
    delta,
    maxScrolls: maxScrolls,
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
  group('UI-CONF-002.10L — Lista de Regras de Prazo para Notas (Tema Claro)',
      () {
    testWidgets(
      '320x640 / 200%: cabeçalho, ações, busca sem compressão, legibilidade de prioridade/prazo/segmentos e paginação sem overflow',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        var backTapped = false;
        var createTapped = false;
        var refreshTapped = false;
        RegraPrazoNota? editedRegra;
        RegraPrazoNota? deletedRegra;

        final segmentos = _buildFictionalSegmentos();
        final regras = _buildFictionalRegras();

        await _pumpRegraPrazoViewport(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          child: _RegraPrazoListClaroHarness(
            initialRegras: regras,
            segmentosMap: segmentos,
            onBack: () => backTapped = true,
            onCreate: () => createTapped = true,
            onRefresh: () => refreshTapped = true,
            onEdit: (r) => editedRegra = r,
            onDelete: (r) => deletedRegra = r,
          ),
        );

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);

        // Valida Tema Claro ativo
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, TFSemanticColors.light().background);

        // Cabeçalho com título, subtítulo e botão principal multilinhas dentro de 320px
        expect(find.text('Regras de Prazo para Notas'), findsOneWidget);
        expect(
          find.text(
            'Parametrização administrativa dos prazos de atendimento por prioridade',
          ),
          findsOneWidget,
        );
        final createFinder = find.widgetWithText(TFButton, 'Nova Regra');
        expect(createFinder, findsOneWidget);
        expect(tester.widget<TFButton>(createFinder).allowMultiline, isTrue);
        _expectWithinHorizontalViewport(
          tester,
          find.text('Regras de Prazo para Notas'),
          320.0,
        );
        _expectWithinHorizontalViewport(tester, createFinder, 320.0);

        final backFinder = find.byTooltip('Voltar');
        final refreshFinder = find.byTooltip('Atualizar');
        expect(tester.getSize(backFinder), const Size(40.0, 40.0));
        expect(tester.getSize(refreshFinder), const Size(40.0, 40.0));
        _expectWithinHorizontalViewport(tester, refreshFinder, 320.0);

        // Aciona comandos do cabeçalho
        await tester.ensureVisible(backFinder);
        await tester.pumpAndSettle();
        await tester.tap(backFinder);
        await tester.pumpAndSettle();
        await tester.ensureVisible(createFinder);
        await tester.pumpAndSettle();
        await tester.tap(createFinder);
        await tester.pumpAndSettle();
        await tester.ensureVisible(refreshFinder);
        await tester.pumpAndSettle();
        await tester.tap(refreshFinder);
        await tester.pumpAndSettle();

        expect(backTapped, isTrue);
        expect(createTapped, isTrue);
        expect(refreshTapped, isTrue);

        // Campo de busca preserva largura útil antes e após digitação
        final searchFieldFinder = find.byType(TextFormField);
        await _revealInVerticalPage(tester, searchFieldFinder);
        final editableFinder = find.byType(EditableText);
        final editableWidthBefore = tester.getSize(editableFinder).width;
        expect(editableWidthBefore, greaterThanOrEqualTo(220.0));

        await tester.enterText(searchFieldFinder, 'Oportunidade');
        await tester.pumpAndSettle();

        final editableWidthAfter = tester.getSize(editableFinder).width;
        expect(
          editableWidthAfter,
          greaterThanOrEqualTo(editableWidthBefore - 1.0),
        );
        expect(editableWidthAfter, greaterThanOrEqualTo(220.0));
        expect(find.text('1 regra encontrada'), findsOneWidget);

        final clearSearchFinder = find.widgetWithText(TFButton, 'Limpar busca');
        await _revealInVerticalPage(tester, clearSearchFinder);
        expect(
          tester.widget<TFButton>(clearSearchFinder).allowMultiline,
          isTrue,
        );
        _expectWithinHorizontalViewport(tester, clearSearchFinder, 320.0);

        // Card filtrado exibe prioridade, status, prazo, data de referência, segmentos e descrição sem truncamento
        await _revealInVerticalPage(tester, find.byType(TFCard));
        expect(find.byType(TFCard), findsOneWidget);
        expect(find.text('Por Oportunidade'), findsOneWidget);
        expect(find.text('Ativa'), findsOneWidget);
        expect(find.text('Prazo: 180 dias'), findsOneWidget);
        expect(
          find.text('Data de Referência: Data de Criação'),
          findsOneWidget,
        );
        const expectedSegmentos =
            'Segmentos: Linhas de Transmissão Extra Alta Tensão, Subestações Regionais Integradas, Proteção, Controle e Automação';
        expect(find.text(expectedSegmentos), findsOneWidget);
        expect(find.text(regras[1].descricao!), findsOneWidget);

        final segmentosText = tester.widget<Text>(find.text(expectedSegmentos));
        expect(segmentosText.softWrap, isNot(false));
        expect(segmentosText.maxLines, isNull);
        expect(segmentosText.overflow, isNull);

        _expectWithinHorizontalViewport(
          tester,
          find.text('Por Oportunidade'),
          320.0,
        );
        _expectWithinHorizontalViewport(
          tester,
          find.text('Prazo: 180 dias'),
          320.0,
        );
        _expectWithinHorizontalViewport(
          tester,
          find.text(expectedSegmentos),
          320.0,
        );

        // Botões de ação do card: 40x40 na mesma linha sem sobreposição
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
        expect(editedRegra?.id, 'regra-02');

        await tester.tap(deleteCardFinder);
        await tester.pumpAndSettle();
        expect(deletedRegra?.id, 'regra-02');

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
        await _revealInVerticalPage(
          tester,
          find.text('Regra de contingência da página 2'),
          delta: -240.0,
        );
        expect(find.text('Regra de contingência da página 2'), findsOneWidget);
        expect(find.text('Prazo: 1 dias'), findsOneWidget);

        await _revealInVerticalPage(tester, prevPageFinder, delta: 240.0);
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
      '390x844 / 160%: mantém busca ampla após filtro, ações 40x40 na mesma linha, cards legíveis e paginação acessível',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        final segmentos = _buildFictionalSegmentos();
        final regras = _buildFictionalRegras();

        await _pumpRegraPrazoViewport(
          tester,
          size: const Size(390, 844),
          textScale: 1.6,
          child: _RegraPrazoListClaroHarness(
            initialRegras: regras,
            segmentosMap: segmentos,
          ),
        );

        expect(errors, isEmpty);
        expect(find.text('Regras de Prazo para Notas'), findsOneWidget);
        final refreshFinder = find.byTooltip('Atualizar');
        final createFinder = find.widgetWithText(TFButton, 'Nova Regra');
        expect(tester.getSize(refreshFinder), const Size(40.0, 40.0));
        _expectWithinHorizontalViewport(tester, createFinder, 390.0);

        final refreshRect = tester.getRect(refreshFinder);
        final createRect = tester.getRect(createFinder);
        expect(createRect.center.dy, closeTo(refreshRect.center.dy, 2.0));
        expect(createRect.left, greaterThan(refreshRect.right));

        // Busca mantém largura ampla antes e depois do filtro
        final searchFieldFinder = find.byType(TextFormField);
        await _revealInVerticalPage(tester, searchFieldFinder);
        final editableFinder = find.byType(EditableText);
        final widthBefore = tester.getSize(editableFinder).width;
        expect(widthBefore, greaterThanOrEqualTo(280.0));

        await tester.enterText(searchFieldFinder, 'Subestações');
        await tester.pumpAndSettle();

        final widthAfter = tester.getSize(editableFinder).width;
        expect(widthAfter, greaterThanOrEqualTo(widthBefore - 1.0));
        expect(find.text('3 regras encontradas'), findsOneWidget);

        await _revealInVerticalPage(tester, find.text('Prazo: 2 dias'));
        expect(find.text('Prazo: 2 dias'), findsOneWidget);
        await _revealInVerticalPage(tester, find.text('Prazo: 180 dias'));
        expect(find.text('Prazo: 180 dias'), findsOneWidget);
        await _revealInVerticalPage(tester, find.text('Prazo: 90 dias'));
        expect(find.text('Prazo: 90 dias'), findsOneWidget);

        // Ações do card ficam 40x40 na mesma linha
        final firstCard = find.byType(TFCard).first;
        final firstEdit = find.descendant(
          of: firstCard,
          matching: find.byTooltip('Editar'),
        );
        final firstDelete = find.descendant(
          of: firstCard,
          matching: find.byTooltip('Excluir'),
        );
        await _revealInVerticalPage(tester, firstEdit, delta: -240.0);
        _expectSameLineIconButtons40x40(
          tester,
          firstEdit,
          firstDelete,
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
        expect(find.text('Página 2 de 2 (12 itens)'), findsOneWidget);

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '768x900 / 160%: evita tabela cortada lateralmente usando cards legíveis, cabeçalho empilhado, busca ampla com limpeza e paginação',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        RegraPrazoNota? editedRegra;
        RegraPrazoNota? deletedRegra;
        final segmentos = _buildFictionalSegmentos();
        final regras = _buildFictionalRegras();

        await _pumpRegraPrazoViewport(
          tester,
          size: const Size(768, 900),
          textScale: 1.6,
          child: _RegraPrazoListClaroHarness(
            initialRegras: regras,
            segmentosMap: segmentos,
            onEdit: (r) => editedRegra = r,
            onDelete: (r) => deletedRegra = r,
          ),
        );

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
        expect(find.text('Regras de Prazo para Notas'), findsOneWidget);

        // Em 768px com 7 colunas, exibe cards para manter todas as informações e ações dentro da viewport
        expect(find.byType(TFDataTable<RegraPrazoNota>), findsNothing);
        expect(find.byType(TFCard), findsWidgets);

        // Cabeçalho empilhado: botão Atualizar 40x40 e ação principal na mesma linha
        final refreshFinder = find.byTooltip('Atualizar');
        final createFinder = find.widgetWithText(TFButton, 'Nova Regra');
        expect(tester.getSize(refreshFinder), const Size(40.0, 40.0));
        final refreshRect = tester.getRect(refreshFinder);
        final createRect = tester.getRect(createFinder);
        expect(createRect.center.dy, closeTo(refreshRect.center.dy, 2.0));
        expect(createRect.left, greaterThan(refreshRect.right));
        expect(createRect.right, lessThanOrEqualTo(768.0));

        // Primeiro card totalmente legível dentro de 768px e ações alcançáveis
        expect(find.text('Emergência'), findsOneWidget);
        expect(find.text('Prazo: 2 dias'), findsOneWidget);
        expect(
          find.text('Data de Referência: Início da Avaria'),
          findsWidgets,
        );
        _expectWithinHorizontalViewport(
          tester,
          find.text(regras.first.descricao!),
          768.0,
        );

        final firstEdit = find.byTooltip('Editar').first;
        final firstDelete = find.byTooltip('Excluir').first;
        await _revealInVerticalPage(tester, firstEdit);
        _expectSameLineIconButtons40x40(
          tester,
          firstEdit,
          firstDelete,
          768.0,
        );

        await tester.tap(firstEdit);
        await tester.pumpAndSettle();
        expect(editedRegra?.id, 'regra-01');

        await tester.tap(firstDelete);
        await tester.pumpAndSettle();
        expect(deletedRegra?.id, 'regra-01');

        // Busca ampla com botão de limpar via tooltip
        final searchFieldFinder = find.byType(TextFormField);
        await _revealInVerticalPage(tester, searchFieldFinder, delta: -240.0);
        await tester.enterText(searchFieldFinder, 'Início da Avaria');
        await tester.pumpAndSettle();
        expect(
          tester.getSize(find.byType(EditableText)).width,
          greaterThanOrEqualTo(500.0),
        );
        expect(find.text('5 regras encontradas'), findsOneWidget);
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

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Desktop 1280x800 / 100%: reutiliza TFPageHeader, exibe tabela de 7 colunas sem truncamento, busca, ações e paginação',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        var backTapped = false;
        var createTapped = false;
        var refreshTapped = false;
        RegraPrazoNota? editedRegra;
        RegraPrazoNota? deletedRegra;
        final segmentos = _buildFictionalSegmentos();
        final regras = _buildFictionalRegras();

        await _pumpRegraPrazoViewport(
          tester,
          size: const Size(1280, 800),
          textScale: 1.0,
          child: _RegraPrazoListClaroHarness(
            initialRegras: regras,
            segmentosMap: segmentos,
            onBack: () => backTapped = true,
            onCreate: () => createTapped = true,
            onRefresh: () => refreshTapped = true,
            onEdit: (r) => editedRegra = r,
            onDelete: (r) => deletedRegra = r,
          ),
        );

        expect(errors, isEmpty);
        expect(find.byType(TFPageHeader), findsOneWidget);
        expect(find.byType(TFDataTable<RegraPrazoNota>), findsOneWidget);
        expect(find.text('Página 1 de 2 (12 itens)'), findsOneWidget);

        // Todas as 7 colunas visíveis dentro de 1280px sem corte lateral
        for (final header in const [
          'Prioridade',
          'Prazo',
          'Data de Referência',
          'Segmentos',
          'Status',
          'Descrição',
          'Ações',
        ]) {
          final headerFinder = find.descendant(
            of: find.byType(TFDataTable<RegraPrazoNota>),
            matching: find.text(header),
          );
          expect(headerFinder, findsOneWidget);
          _expectWithinHorizontalViewport(tester, headerFinder, 1280.0);
        }

        // Ordem original das regras preservada
        final row0Dy = tester.getTopLeft(find.text(regras[0].descricao!)).dy;
        final row1Dy = tester.getTopLeft(find.text(regras[1].descricao!)).dy;
        final row2Dy = tester.getTopLeft(find.text(regras[2].descricao!)).dy;
        expect(row0Dy, lessThan(row1Dy));
        expect(row1Dy, lessThan(row2Dy));

        // Células longas de segmentos e descrição sem truncamento por ellipsis
        const longSegmentos =
            'Linhas de Transmissão Extra Alta Tensão, Subestações Regionais Integradas, Proteção, Controle e Automação';
        final longSegmentosWidget =
            tester.widget<Text>(find.text(longSegmentos));
        expect(longSegmentosWidget.softWrap, isNot(false));
        expect(longSegmentosWidget.maxLines, isNull);
        expect(longSegmentosWidget.overflow, isNull);

        final longDescWidget =
            tester.widget<Text>(find.text(regras[0].descricao!));
        expect(longDescWidget.softWrap, isNot(false));
        expect(longDescWidget.maxLines, isNull);
        expect(longDescWidget.overflow, isNull);

        // Valores de prazo, segmentos amplos e descrição nula preservados
        expect(find.text('2 dias'), findsOneWidget);
        expect(find.text('180 dias'), findsOneWidget);
        expect(find.text('Todos os Segmentos'), findsWidgets);
        expect(find.text('-'), findsOneWidget);

        // Callbacks de cabeçalho e linha preservados
        await tester.tap(find.byTooltip('Voltar'));
        await tester.tap(find.byTooltip('Atualizar'));
        await tester.tap(find.widgetWithText(TFButton, 'Nova Regra'));
        await tester.tap(find.byTooltip('Editar').first);
        await tester.tap(find.byTooltip('Excluir').first);
        await tester.pumpAndSettle();

        expect(backTapped, isTrue);
        expect(refreshTapped, isTrue);
        expect(createTapped, isTrue);
        expect(editedRegra?.id, 'regra-01');
        expect(deletedRegra?.id, 'regra-01');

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
        expect(find.text('Não identificado'), findsOneWidget);
        expect(find.text('150 dias'), findsOneWidget);
        expect(find.text('1 dias'), findsOneWidget);

        // Busca funcional com área ampla e limpeza via tooltip
        await tester.enterText(find.byType(TextFormField), 'termográfico');
        await tester.pumpAndSettle();
        expect(
          tester.getSize(find.byType(EditableText)).width,
          greaterThanOrEqualTo(900.0),
        );
        expect(find.text('1 regra encontrada'), findsOneWidget);
        expect(find.text('Monitoramento'), findsOneWidget);
        expect(find.text('90 dias'), findsOneWidget);
        expect(find.text('Página 1 de 2 (12 itens)'), findsNothing);

        await tester.tap(find.byTooltip('Limpar busca'));
        await tester.pumpAndSettle();
        expect(find.text('Página 1 de 2 (12 itens)'), findsOneWidget);

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'RegraPrazoNotaListContent.filterRegras preserva busca por prioridade, data base, segmento e descrição sem alterar regras de prazo',
      () {
        final segmentos = _buildFictionalSegmentos();
        final regras = _buildFictionalRegras();

        expect(
          RegraPrazoNotaListContent.filterRegras(regras, segmentos, '   ').length,
          12,
        );
        expect(
          RegraPrazoNotaListContent.filterRegras(
            regras,
            segmentos,
            'todos os segmentos',
          ).map((r) => r.id),
          ['regra-04', 'regra-06', 'regra-12'],
        );
        expect(
          RegraPrazoNotaListContent.filterRegras(
            regras,
            segmentos,
            'não identificado',
          ).map((r) => r.id),
          ['regra-11'],
        );
        expect(
          RegraPrazoNotaListContent.filterRegras(
            regras,
            segmentos,
            'início da avaria',
          ).map((r) => r.id),
          ['regra-01', 'regra-03', 'regra-08', 'regra-09', 'regra-11'],
        );
        expect(
          RegraPrazoNotaListContent.filterRegras(
            regras,
            segmentos,
            'teleproteção',
          ).map((r) => r.id),
          ['regra-03'],
        );
      },
    );

    testWidgets(
      '320x640 / 200%: estados de carregamento, catálogo vazio e busca sem resultados sem overflow',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        final segmentos = _buildFictionalSegmentos();

        // Carregamento
        await _pumpRegraPrazoViewport(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          settle: false,
          child: _RegraPrazoListClaroHarness(
            key: const ValueKey('loading'),
            initialRegras: const [],
            segmentosMap: segmentos,
            isLoading: true,
          ),
        );
        await _revealInVerticalPage(
          tester,
          find.text('Carregando regras de prazo...'),
          settle: false,
        );
        expect(find.text('Carregando regras de prazo...'), findsOneWidget);
        expect(errors, isEmpty);

        // Catálogo vazio
        var createdFirst = false;
        await _pumpRegraPrazoViewport(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          child: _RegraPrazoListClaroHarness(
            key: const ValueKey('empty-catalog'),
            initialRegras: const [],
            segmentosMap: segmentos,
            onCreate: () => createdFirst = true,
          ),
        );
        await _revealInVerticalPage(
          tester,
          find.text('Nenhuma regra de prazo cadastrada'),
        );
        expect(find.text('Nenhuma regra de prazo cadastrada'), findsOneWidget);
        final createFirstFinder =
            find.widgetWithText(TFButton, 'Criar Primeira Regra');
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
        await _pumpRegraPrazoViewport(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          child: _RegraPrazoListClaroHarness(
            key: const ValueKey('empty-search'),
            initialRegras: _buildFictionalRegras(),
            segmentosMap: segmentos,
          ),
        );
        await _revealInVerticalPage(tester, find.byType(TextFormField));
        await tester.enterText(
          find.byType(TextFormField),
          'RegraInexistenteXYZ',
        );
        await tester.pumpAndSettle();
        expect(find.text('0 regras encontradas'), findsOneWidget);

        final clearEmptyFinder = find.widgetWithText(TFButton, 'Limpar Busca');
        await _revealInVerticalPage(tester, clearEmptyFinder);
        expect(find.text('Nenhuma regra encontrada'), findsOneWidget);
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
      'Temas Escuro e AXIA preservam árvore visual anterior em desktop e mobile',
      (tester) async {
        final segmentos = _buildFictionalSegmentos();
        final regras = _buildFictionalRegras();
        final themes = <String, ThemeData>{
          'dark': TaskFlowTheme.dark(),
          'axia': TaskFlowTheme.axia(),
        };

        for (final entry in themes.entries) {
          var createCount = 0;
          var refreshCount = 0;
          RegraPrazoNota? edited;
          RegraPrazoNota? deleted;

          // Desktop legado: preserva TFPageHeader, TFDataTable sem zebra e paginação original
          await _pumpRegraPrazoViewport(
            tester,
            size: const Size(1280, 800),
            textScale: 1.0,
            theme: entry.value,
            child: _RegraPrazoListClaroHarness(
              key: ValueKey('legacy-desktop-${entry.key}'),
              initialRegras: regras,
              segmentosMap: segmentos,
              onCreate: () => createCount++,
              onRefresh: () => refreshCount++,
              onEdit: (r) => edited = r,
              onDelete: (r) => deleted = r,
            ),
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(CustomScrollView), findsNothing);
          expect(find.byType(TFPageHeader), findsOneWidget);
          final table = tester.widget<TFDataTable<RegraPrazoNota>>(
            find.byType(TFDataTable<RegraPrazoNota>),
          );
          expect(table.zebra, isFalse);
          expect(find.byType(TFStatusBadge), findsNWidgets(10));
          expect(find.text('Página 1 de 2 (12 itens)'), findsOneWidget);

          await tester.tap(find.widgetWithText(TFButton, 'Nova Regra'));
          await tester.tap(find.byTooltip('Atualizar'));
          await tester.tap(find.byTooltip('Editar').first);
          await tester.tap(find.byTooltip('Excluir').first);
          await tester.tap(find.byTooltip('Próxima página'));
          await tester.pumpAndSettle();

          expect(createCount, 1);
          expect(refreshCount, 1);
          expect(edited?.id, 'regra-01');
          expect(deleted?.id, 'regra-01');
          expect(find.text('Página 2 de 2 (12 itens)'), findsOneWidget);

          await tester.enterText(find.byType(TextFormField), 'termográfico');
          await tester.pumpAndSettle();
          expect(find.text('Monitoramento'), findsOneWidget);
          expect(find.byTooltip('Limpar busca'), findsNothing);

          // Mobile legado em 390x844 / 100%: preserva exatamente o comportamento anterior
          // (incluindo apenas o overflow legado de 14px na paginação, sem qualquer outra exceção)
          final previousOnError = FlutterError.onError;
          final legacyMobileErrors = <FlutterErrorDetails>[];
          FlutterError.onError = legacyMobileErrors.add;
          try {
            await _pumpRegraPrazoViewport(
              tester,
              size: const Size(390, 844),
              textScale: 1.0,
              theme: entry.value,
              child: _RegraPrazoListClaroHarness(
                key: ValueKey('legacy-mobile-390-${entry.key}'),
                initialRegras: regras,
                segmentosMap: segmentos,
              ),
            );
          } finally {
            FlutterError.onError = previousOnError;
          }

          expect(tester.takeException(), isNull);
          expect(legacyMobileErrors, isNotEmpty);
          for (final error in legacyMobileErrors) {
            expect(
              error.exceptionAsString(),
              matches(RegExp(r'RenderFlex overflowed by 14(?:\.0)? pixels')),
            );
          }
          expect(find.byType(CustomScrollView), findsNothing);
          expect(
            find.text('Prazo: 2 dias • Base: Início da Avaria'),
            findsOneWidget,
          );

          // Mobile legado em largura que comporta a barra de paginação (480x844 / 100%):
          // valida cards legados e paginação sem qualquer exceção
          final legacyFitErrors = <FlutterErrorDetails>[];
          FlutterError.onError = legacyFitErrors.add;
          try {
            await _pumpRegraPrazoViewport(
              tester,
              size: const Size(480, 844),
              textScale: 1.0,
              theme: entry.value,
              child: _RegraPrazoListClaroHarness(
                key: ValueKey('legacy-mobile-480-${entry.key}'),
                initialRegras: regras,
                segmentosMap: segmentos,
              ),
            );
            expect(find.byType(CustomScrollView), findsNothing);
            expect(
              find.text('Prazo: 2 dias • Base: Início da Avaria'),
              findsOneWidget,
            );
            expect(find.text('Página 1 de 2 (12 itens)'), findsOneWidget);

            await tester.tap(find.byTooltip('Próxima página'));
            await tester.pumpAndSettle();
            expect(find.text('Página 2 de 2 (12 itens)'), findsOneWidget);
          } finally {
            FlutterError.onError = previousOnError;
          }

          expect(legacyFitErrors, isEmpty);
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'Badges de status no Tema Claro garantem contraste >= 4.5:1 no estado Ativa na tabela e nos cards sem alterar Inativa nem Escuro/AXIA',
      (tester) async {
        final timestamp = DateTime(2026, 1, 10, 9, 0);
        final segmentos = _buildFictionalSegmentos();
        final statusFixtures = [
          RegraPrazoNota(
            id: 'status-ativa',
            prioridade: 'Emergência',
            diasPrazo: 2,
            dataReferencia: 'inicio_desejado',
            segmentoIds: const ['seg-lt'],
            ativo: true,
            descricao: 'Regra ativa para validação de contraste',
            createdAt: timestamp,
            updatedAt: timestamp,
          ),
          RegraPrazoNota(
            id: 'status-inativa',
            prioridade: 'Baixa',
            diasPrazo: 60,
            dataReferencia: 'criacao',
            segmentoIds: const [],
            ativo: false,
            descricao: 'Regra inativa para validação de preservação',
            createdAt: timestamp,
            updatedAt: timestamp,
          ),
        ];

        final lightColors = TFSemanticColors.light();

        // Tema Claro — Tabela (desktop 1280x800 / 100%)
        await _pumpRegraPrazoViewport(
          tester,
          size: const Size(1280, 800),
          textScale: 1.0,
          child: _RegraPrazoListClaroHarness(
            key: const ValueKey('claro-status-badges-table'),
            initialRegras: statusFixtures,
            segmentosMap: segmentos,
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(TFDataTable<RegraPrazoNota>), findsOneWidget);

        _expectBadgeColorPair(
          tester,
          label: 'Ativa',
          expectedSeverity: TFStatusSeverity.success,
          expectedForeground: TFPrimitiveColors.green700,
          expectedBackground: lightColors.successBackground,
        );
        _expectBadgeColorPair(
          tester,
          label: 'Inativa',
          expectedSeverity: TFStatusSeverity.neutral,
          expectedForeground: lightColors.textSecondary,
          expectedBackground: lightColors.surfaceSecondary,
        );

        // Tema Claro — Cards (320x640 / 200%)
        await _pumpRegraPrazoViewport(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          child: _RegraPrazoListClaroHarness(
            key: const ValueKey('claro-status-badges-cards'),
            initialRegras: statusFixtures,
            segmentosMap: segmentos,
          ),
        );
        expect(tester.takeException(), isNull);

        await _revealInVerticalPage(
          tester,
          find.widgetWithText(TFStatusBadge, 'Ativa'),
        );
        _expectBadgeColorPair(
          tester,
          label: 'Ativa',
          expectedSeverity: TFStatusSeverity.success,
          expectedForeground: TFPrimitiveColors.green700,
          expectedBackground: lightColors.successBackground,
        );

        await _revealInVerticalPage(
          tester,
          find.widgetWithText(TFStatusBadge, 'Inativa'),
        );
        _expectBadgeColorPair(
          tester,
          label: 'Inativa',
          expectedSeverity: TFStatusSeverity.neutral,
          expectedForeground: lightColors.textSecondary,
          expectedBackground: lightColors.surfaceSecondary,
        );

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
          await _pumpRegraPrazoViewport(
            tester,
            size: const Size(1280, 800),
            textScale: 1.0,
            theme: entry.theme,
            child: _RegraPrazoListClaroHarness(
              key: ValueKey('legacy-status-badges-${entry.name}'),
              initialRegras: statusFixtures,
              segmentosMap: segmentos,
            ),
          );
          expect(tester.takeException(), isNull);

          _expectBadgeColorPair(
            tester,
            label: 'Ativa',
            expectedSeverity: TFStatusSeverity.success,
            expectedForeground: entry.colors.success,
            expectedBackground: entry.colors.successBackground,
            requireWcagAA: false,
          );
          _expectBadgeColorPair(
            tester,
            label: 'Inativa',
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
