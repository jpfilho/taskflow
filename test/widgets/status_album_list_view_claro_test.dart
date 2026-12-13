import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/features/media_albums/data/models/status_album.dart';
import 'package:task2026/features/media_albums/presentation/pages/status_album_list_view.dart';

const String _longStatusAlbumName =
    'Aguardando Conferência Fotográfica Detalhada de Subestação 500kV';
const String _longStatusAlbumDescription =
    'Álbum fotográfico com registro completo de inspeção em campo aguardando validação técnica e conferência visual antes da liberação final.';
const String _lastStatusAlbumName =
    'Publicado no Dossiê Final Integrado de Inspeção Operacional';

List<StatusAlbum> _buildFictionalStatusAlbums() {
  final timestamp = DateTime(2026, 2, 10, 9, 30);
  return [
    StatusAlbum(
      id: 'sa-01',
      nome: _longStatusAlbumName,
      descricao: _longStatusAlbumDescription,
      corFundo: '#FEF08A',
      corTexto: '#FFFFFF',
      ativo: true,
      ordem: 1,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    StatusAlbum(
      id: 'sa-02',
      nome: 'Aprovado para Relatório',
      descricao: 'Registro fotográfico conferido e liberado para publicação.',
      corFundo: '#16A34A',
      corTexto: '#FFFFFF',
      ativo: true,
      ordem: 2,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    StatusAlbum(
      id: 'sa-03',
      nome: 'Revisão Suspensa',
      descricao: 'Status temporariamente inativo para revisão de critério.',
      corFundo: '#DC2626',
      corTexto: '#FEF2F2',
      ativo: false,
      ordem: 3,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    StatusAlbum(
      id: 'sa-04',
      nome: 'Rascunho Inicial',
      descricao: null,
      corFundo: null,
      corTexto: null,
      ativo: true,
      ordem: 4,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    StatusAlbum(
      id: 'sa-05',
      nome: 'Coleta em Campo',
      descricao: 'Imagens enviadas pela equipe em campo.',
      corFundo: '#2563EB',
      corTexto: '#EFF6FF',
      ativo: true,
      ordem: 5,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    StatusAlbum(
      id: 'sa-06',
      nome: 'Triagem Técnica',
      descricao: 'Separação inicial das evidências por equipamento.',
      corFundo: '#0891B2',
      corTexto: '#ECFEFF',
      ativo: true,
      ordem: 6,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    StatusAlbum(
      id: 'sa-07',
      nome: 'Conferência de Enquadramento',
      descricao: 'Verificação de nitidez e ângulo dos registros.',
      corFundo: '#7C3AED',
      corTexto: '#F5F3FF',
      ativo: true,
      ordem: 7,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    StatusAlbum(
      id: 'sa-08',
      nome: 'Pendente de Complemento',
      descricao: 'Faltam registros complementares da torre.',
      corFundo: '#EA580C',
      corTexto: '#FFF7ED',
      ativo: true,
      ordem: 8,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    StatusAlbum(
      id: 'sa-09',
      nome: 'Em Auditoria Regional',
      descricao: 'Avaliação de conformidade pela coordenação.',
      corFundo: '#4F46E5',
      corTexto: '#EEF2FF',
      ativo: true,
      ordem: 9,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    StatusAlbum(
      id: 'sa-10',
      nome: 'Reprovado por Iluminação',
      descricao: 'Fotos com baixa visibilidade para registro oficial.',
      corFundo: '#B91C1C',
      corTexto: '#FEE2E2',
      ativo: false,
      ordem: 10,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    StatusAlbum(
      id: 'sa-11',
      nome: 'Reenvio Solicitado',
      descricao: 'Aguardando nova remessa de imagens da inspeção.',
      corFundo: '#D97706',
      corTexto: '#FFFBEB',
      ativo: true,
      ordem: 11,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    StatusAlbum(
      id: 'sa-12',
      nome: 'Validado pelo Supervisor',
      descricao: 'Conferência intermediária concluída sem ressalvas.',
      corFundo: '#059669',
      corTexto: '#ECFDF5',
      ativo: true,
      ordem: 12,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    StatusAlbum(
      id: 'sa-13',
      nome: 'Arquivado Histórico',
      descricao: 'Álbum encerrado e mantido apenas para consulta.',
      corFundo: '#475569',
      corTexto: '#F8FAFC',
      ativo: false,
      ordem: 13,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    StatusAlbum(
      id: 'sa-14',
      nome: _lastStatusAlbumName,
      descricao:
          'Dossiê fotográfico consolidado e disponível para consulta técnica.',
      corFundo: '#0F766E',
      corTexto: '#F0FDFA',
      ativo: true,
      ordem: 14,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
  ];
}

class _StatusAlbumListClaroHarness extends StatefulWidget {
  final List<StatusAlbum> initialItems;
  final bool isLoading;
  final String initialSearch;
  final VoidCallback? onBack;
  final VoidCallback? onCreate;
  final VoidCallback? onRefresh;
  final ValueChanged<StatusAlbum>? onEdit;
  final ValueChanged<StatusAlbum>? onDelete;

  const _StatusAlbumListClaroHarness({
    super.key,
    required this.initialItems,
    this.isLoading = false,
    this.initialSearch = '',
    this.onBack,
    this.onCreate,
    this.onRefresh,
    this.onEdit,
    this.onDelete,
  });

  @override
  State<_StatusAlbumListClaroHarness> createState() =>
      _StatusAlbumListClaroHarnessState();
}

class _StatusAlbumListClaroHarnessState
    extends State<_StatusAlbumListClaroHarness> {
  late final TextEditingController _searchController;
  late List<StatusAlbum> _items;
  late List<StatusAlbum> _filteredItems;

  @override
  void initState() {
    super.initState();
    _items = List<StatusAlbum>.of(widget.initialItems);
    _searchController = TextEditingController(text: widget.initialSearch);
    _filteredItems = StatusAlbumListContent.filterStatusAlbums(
      _items,
      _searchController.text,
    );
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void didUpdateWidget(covariant _StatusAlbumListClaroHarness oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialItems != widget.initialItems) {
      _items = List<StatusAlbum>.of(widget.initialItems);
      _filteredItems = StatusAlbumListContent.filterStatusAlbums(
        _items,
        _searchController.text,
      );
    }
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    setState(() {
      _filteredItems = StatusAlbumListContent.filterStatusAlbums(
        _items,
        _searchController.text,
      );
    });
  }

  void _handleRefresh() {
    setState(() {
      _filteredItems = List<StatusAlbum>.of(_items);
    });
    widget.onRefresh?.call();
  }

  @override
  Widget build(BuildContext context) {
    return StatusAlbumListContent(
      hasAnyStatusAlbums: _items.isNotEmpty,
      filteredStatusAlbums: _filteredItems,
      isLoading: widget.isLoading,
      searchController: _searchController,
      onBack: widget.onBack ?? () {},
      onCreate: widget.onCreate ?? () {},
      onRefresh: _handleRefresh,
      onClearSearch: () => _searchController.clear(),
      onEdit: widget.onEdit ?? (_) {},
      onDelete: widget.onDelete ?? (_) {},
    );
  }
}

Future<void> _pumpStatusAlbumViewport(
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
  double delta = 300.0,
  bool settle = true,
}) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      delta,
      scrollable: _verticalPageScrollable(),
    );
  }
  await tester.ensureVisible(finder);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

Future<void> _tapInVerticalPage(
  WidgetTester tester,
  Finder finder, {
  double delta = 300.0,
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

Finder _colorSwatchFinder(Color color) {
  return find.byWidgetPredicate((widget) {
    if (widget is! Container) return false;
    final decoration = widget.decoration;
    return decoration is BoxDecoration &&
        decoration.shape == BoxShape.circle &&
        decoration.color == color &&
        decoration.border != null;
  });
}

void main() {
  group('UI-CONF-002.11L — Lista de Status de Álbuns (Tema Claro)', () {
    test(
      'StatusAlbumListView preserva construtor const sem fixture e filterStatusAlbums preserva ordem e busca',
      () {
        const widget = StatusAlbumListView();
        expect(widget, isA<StatefulWidget>());

        final items = _buildFictionalStatusAlbums();
        expect(items.length, 14);
        expect(
          StatusAlbumListContent.filterStatusAlbums(items, '   ')
              .map((s) => s.id)
              .toList(),
          items.map((s) => s.id).toList(),
        );
        expect(
          StatusAlbumListContent.filterStatusAlbums(items, 'subestação')
              .map((s) => s.id)
              .toList(),
          ['sa-01'],
        );
        expect(
          StatusAlbumListContent.filterStatusAlbums(items, 'publicação')
              .map((s) => s.id)
              .toList(),
          ['sa-02'],
        );
        expect(
          StatusAlbumListContent.filterStatusAlbums(items, 'critério')
              .map((s) => s.id)
              .toList(),
          ['sa-03'],
        );
        expect(
          StatusAlbumListContent.filterStatusAlbums(items, 'dossiê')
              .map((s) => s.id)
              .toList(),
          ['sa-14'],
        );
      },
    );

    testWidgets(
      '320x640 / 200%: 14 itens sem overflow, nomes longos legíveis, cores separadas do texto e ações 40x40 alcançáveis',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        var backCount = 0;
        var createCount = 0;
        var refreshCount = 0;
        StatusAlbum? edited;
        StatusAlbum? deleted;
        final items = _buildFictionalStatusAlbums();

        await _pumpStatusAlbumViewport(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          child: _StatusAlbumListClaroHarness(
            initialItems: items,
            onBack: () => backCount++,
            onCreate: () => createCount++,
            onRefresh: () => refreshCount++,
            onEdit: (s) => edited = s,
            onDelete: (s) => deleted = s,
          ),
        );

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
        expect(find.byType(CustomScrollView), findsOneWidget);

        // Valida Tema Claro ativo
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, TFSemanticColors.light().background);

        // Cabeçalho com título, subtítulo, botões 40x40 e CTA multilinha dentro de 320px
        expect(find.text('Status de Álbuns de Mídia'), findsOneWidget);
        expect(
          find.text(
            'Classificação, badges e regras de conferência para álbuns fotográficos.',
          ),
          findsOneWidget,
        );
        _expectWithinHorizontalViewport(
          tester,
          find.text('Status de Álbuns de Mídia'),
          320.0,
        );

        final backFinder = find.byTooltip('Voltar');
        final refreshFinder = find.byTooltip('Atualizar');
        final createFinder = find.widgetWithText(TFButton, 'Novo Status');
        expect(tester.getSize(backFinder), const Size(40.0, 40.0));
        expect(tester.getSize(refreshFinder), const Size(40.0, 40.0));
        expect(tester.widget<TFButton>(createFinder).allowMultiline, isTrue);
        _expectWithinHorizontalViewport(tester, createFinder, 320.0);
        _expectWithinHorizontalViewport(tester, refreshFinder, 320.0);

        await _tapInVerticalPage(tester, backFinder);
        await _tapInVerticalPage(tester, createFinder);
        await _tapInVerticalPage(tester, refreshFinder);
        expect(backCount, 1);
        expect(createCount, 1);
        expect(refreshCount, 1);

        // Lista completa de 14 itens: último card alcançável com Editar e Excluir 40x40 lado a lado
        final lastCardFinder = find.byKey(
          const ValueKey('claro-status-album-card-sa-14'),
        );
        await _revealInVerticalPage(tester, lastCardFinder, delta: 300.0);
        expect(
          find.descendant(
            of: lastCardFinder,
            matching: find.text(_lastStatusAlbumName),
          ),
          findsOneWidget,
        );
        final lastEditFinder = find.descendant(
          of: lastCardFinder,
          matching: find.byTooltip('Editar'),
        );
        final lastDeleteFinder = find.descendant(
          of: lastCardFinder,
          matching: find.byTooltip('Excluir'),
        );
        await _revealInVerticalPage(tester, lastEditFinder, delta: 300.0);
        _expectSameLineIconButtons40x40(
          tester,
          lastEditFinder,
          lastDeleteFinder,
          320.0,
        );
        await _tapInVerticalPage(tester, lastEditFinder, delta: 300.0);
        expect(edited?.id, 'sa-14');
        await _tapInVerticalPage(tester, lastDeleteFinder, delta: 300.0);
        expect(deleted?.id, 'sa-14');

        // Retorna ao topo: busca compacta preserva largura útil antes e após digitação
        final searchLabelFinder =
            find.text('Buscar status por nome ou descrição');
        await _revealInVerticalPage(tester, searchLabelFinder, delta: -300.0);
        expect(searchLabelFinder, findsOneWidget);
        _expectWithinHorizontalViewport(tester, searchLabelFinder, 320.0);

        final searchFieldFinder = find.byType(TextFormField);
        await _revealInVerticalPage(tester, searchFieldFinder, delta: -300.0);
        expect(searchFieldFinder.hitTestable(), findsOneWidget);
        final editableFinder = find.byType(EditableText);
        final editableWidthBefore = tester.getSize(editableFinder).width;
        expect(editableWidthBefore, greaterThanOrEqualTo(220.0));

        await tester.enterText(searchFieldFinder, 'Subestação');
        await tester.pumpAndSettle();

        final editableWidthAfter = tester.getSize(editableFinder).width;
        expect(
          editableWidthAfter,
          greaterThanOrEqualTo(editableWidthBefore - 1.0),
        );
        expect(editableWidthAfter, greaterThanOrEqualTo(220.0));
        expect(find.text('1 status encontrado'), findsOneWidget);

        final clearSearchBtn = find.widgetWithText(TFButton, 'Limpar busca');
        await _revealInVerticalPage(tester, clearSearchBtn);
        expect(tester.widget<TFButton>(clearSearchBtn).allowMultiline, isTrue);
        _expectWithinHorizontalViewport(tester, clearSearchBtn, 320.0);

        // Card filtrado com nome longo legível e cores indicativas separadas do texto
        final cardFinder = find.byKey(
          const ValueKey('claro-status-album-card-sa-01'),
        );
        final longNameFinder = find.descendant(
          of: cardFinder,
          matching: find.text(_longStatusAlbumName),
        );
        await _revealInVerticalPage(tester, longNameFinder);
        expect(cardFinder, findsOneWidget);
        expect(longNameFinder, findsOneWidget);
        _expectWithinHorizontalViewport(tester, longNameFinder, 320.0);

        final nameText = tester.widget<Text>(longNameFinder);
        expect(nameText.softWrap, isTrue);
        expect(nameText.maxLines, isNull);
        expect(nameText.overflow, isNull);
        expect(nameText.style?.color, TFSemanticColors.light().textPrimary);

        // Nome NÃO está pintado dentro de container com a cor de fundo do status
        expect(
          find.ancestor(
            of: longNameFinder,
            matching: find.byWidgetPredicate((widget) {
              if (widget is! Container) return false;
              final decoration = widget.decoration;
              return decoration is BoxDecoration &&
                  decoration.color == items.first.backgroundColor;
            }),
          ),
          findsNothing,
        );

        // Cores do status preservadas como dado (swatches + hex) separadas do texto
        expect(
          find.descendant(
            of: cardFinder,
            matching: _colorSwatchFinder(items.first.backgroundColor),
          ),
          findsWidgets,
        );
        expect(
          find.descendant(
            of: cardFinder,
            matching: _colorSwatchFinder(items.first.textColor),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: cardFinder, matching: find.text('Fundo: #FEF08A')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: cardFinder, matching: find.text('Texto: #FFFFFF')),
          findsOneWidget,
        );

        // Descrição longa sem truncamento e badge de estado Ativo
        final longDescFinder = find.descendant(
          of: cardFinder,
          matching: find.text(_longStatusAlbumDescription),
        );
        await _revealInVerticalPage(tester, longDescFinder);
        final descText = tester.widget<Text>(longDescFinder);
        expect(descText.softWrap, isTrue);
        expect(descText.maxLines, isNull);
        expect(descText.overflow, isNull);
        _expectWithinHorizontalViewport(tester, longDescFinder, 320.0);
        expect(
          find.descendant(
            of: find.byType(TFStatusBadge),
            matching: find.text('Ativo'),
          ),
          findsOneWidget,
        );

        // Botões 40x40 lado a lado no Wrap do card sem sobreposição e alcançáveis
        final editCardFinder = find.descendant(
          of: cardFinder,
          matching: find.byTooltip('Editar'),
        );
        final deleteCardFinder = find.descendant(
          of: cardFinder,
          matching: find.byTooltip('Excluir'),
        );
        await _revealInVerticalPage(tester, editCardFinder);
        expect(
          find.ancestor(of: editCardFinder, matching: find.byType(Wrap)),
          findsWidgets,
        );
        _expectSameLineIconButtons40x40(
          tester,
          editCardFinder,
          deleteCardFinder,
          320.0,
        );

        await _tapInVerticalPage(tester, editCardFinder);
        expect(edited?.id, 'sa-01');
        await _tapInVerticalPage(tester, deleteCardFinder);
        expect(deleted?.id, 'sa-01');

        // Limpar busca restaura todos os 14 registros inclusive item sem cor definida
        await _tapInVerticalPage(tester, clearSearchBtn, delta: -300.0);
        final fallbackCardFinder = find.byKey(
          const ValueKey('claro-status-album-card-sa-04'),
        );
        await _revealInVerticalPage(tester, fallbackCardFinder, delta: 300.0);
        expect(
          find.descendant(
            of: fallbackCardFinder,
            matching: find.text('Rascunho Inicial'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: fallbackCardFinder,
            matching: find.text('Cor padrão'),
          ),
          findsOneWidget,
        );

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '390x844 / 160%: 14 itens sem overflow, cabeçalho alinhado, busca ampla e ações 40x40 alcançáveis',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        StatusAlbum? edited;
        StatusAlbum? deleted;
        final items = _buildFictionalStatusAlbums();

        await _pumpStatusAlbumViewport(
          tester,
          size: const Size(390, 844),
          textScale: 1.6,
          child: _StatusAlbumListClaroHarness(
            initialItems: items,
            onEdit: (s) => edited = s,
            onDelete: (s) => deleted = s,
          ),
        );

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
        expect(find.byType(CustomScrollView), findsOneWidget);

        // Cabeçalho: Atualizar 40x40 e Novo Status na mesma linha dentro de 390px
        final refreshFinder = find.byTooltip('Atualizar');
        final createFinder = find.widgetWithText(TFButton, 'Novo Status');
        expect(tester.getSize(refreshFinder), const Size(40.0, 40.0));
        final refreshRect = tester.getRect(refreshFinder);
        final createRect = tester.getRect(createFinder);
        expect(createRect.center.dy, closeTo(refreshRect.center.dy, 2.0));
        expect(createRect.left, greaterThan(refreshRect.right));
        _expectWithinHorizontalViewport(tester, createFinder, 390.0);

        // Primeiro card longo já renderiza sem overflow e com Editar/Excluir 40x40 alcançáveis
        final firstCardFinder = find.byKey(
          const ValueKey('claro-status-album-card-sa-01'),
        );
        await _revealInVerticalPage(tester, firstCardFinder);
        final firstEdit = find.descendant(
          of: firstCardFinder,
          matching: find.byTooltip('Editar'),
        );
        final firstDelete = find.descendant(
          of: firstCardFinder,
          matching: find.byTooltip('Excluir'),
        );
        await _revealInVerticalPage(tester, firstEdit);
        _expectSameLineIconButtons40x40(tester, firstEdit, firstDelete, 390.0);
        await _tapInVerticalPage(tester, firstEdit);
        expect(edited?.id, 'sa-01');
        await _tapInVerticalPage(tester, firstDelete);
        expect(deleted?.id, 'sa-01');

        // Busca mantém largura ampla antes e após digitar
        final searchFieldFinder = find.byType(TextFormField);
        await _revealInVerticalPage(tester, searchFieldFinder, delta: -300.0);
        final editableFinder = find.byType(EditableText);
        final widthBefore = tester.getSize(editableFinder).width;
        expect(widthBefore, greaterThanOrEqualTo(280.0));

        await tester.enterText(searchFieldFinder, 'critério');
        await tester.pumpAndSettle();

        final widthAfter = tester.getSize(editableFinder).width;
        expect(widthAfter, greaterThanOrEqualTo(widthBefore - 1.0));
        expect(find.text('1 status encontrado'), findsOneWidget);

        // Registro filtrado Inativo com cores separadas e ações 40x40 lado a lado
        final cardFinder = find.byKey(
          const ValueKey('claro-status-album-card-sa-03'),
        );
        await _revealInVerticalPage(tester, cardFinder);
        expect(
          find.descendant(
            of: cardFinder,
            matching: find.text('Revisão Suspensa'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(TFStatusBadge),
            matching: find.text('Inativo'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: cardFinder, matching: find.text('Fundo: #DC2626')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: cardFinder, matching: find.text('Texto: #FEF2F2')),
          findsOneWidget,
        );

        final editFinder = find.descendant(
          of: cardFinder,
          matching: find.byTooltip('Editar'),
        );
        final deleteFinder = find.descendant(
          of: cardFinder,
          matching: find.byTooltip('Excluir'),
        );
        await _revealInVerticalPage(tester, editFinder);
        _expectSameLineIconButtons40x40(tester, editFinder, deleteFinder, 390.0);

        await _tapInVerticalPage(tester, editFinder);
        expect(edited?.id, 'sa-03');
        await _tapInVerticalPage(tester, deleteFinder);
        expect(deleted?.id, 'sa-03');

        // Limpar busca restaura a lista completa de 14 itens
        final clearSearchBtn = find.widgetWithText(TFButton, 'Limpar busca');
        await _tapInVerticalPage(tester, clearSearchBtn, delta: -300.0);
        await _revealInVerticalPage(
          tester,
          find.byKey(const ValueKey('claro-status-album-card-sa-02')),
        );
        expect(find.text('Aprovado para Relatório'), findsOneWidget);

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '768x900 / 160%: preserva tabela de 5 colunas dentro da viewport, cores separadas, badges, ações 40x40 e busca inline',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        StatusAlbum? edited;
        StatusAlbum? deleted;
        final items = _buildFictionalStatusAlbums();

        await _pumpStatusAlbumViewport(
          tester,
          size: const Size(768, 900),
          textScale: 1.6,
          child: _StatusAlbumListClaroHarness(
            initialItems: items,
            onEdit: (s) => edited = s,
            onDelete: (s) => deleted = s,
          ),
        );

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);

        // Cabeçalho empilhado com Atualizar 40x40 e Novo Status na mesma linha
        final refreshFinder = find.byTooltip('Atualizar');
        final createFinder = find.widgetWithText(TFButton, 'Novo Status');
        expect(tester.getSize(refreshFinder), const Size(40.0, 40.0));
        final refreshRect = tester.getRect(refreshFinder);
        final createRect = tester.getRect(createFinder);
        expect(createRect.center.dy, closeTo(refreshRect.center.dy, 2.0));
        expect(createRect.left, greaterThan(refreshRect.right));
        _expectWithinHorizontalViewport(tester, createFinder, 768.0);

        // Tabela com 5 colunas totalmente dentro de 768px
        final tableFinder = find.byType(TFDataTable<StatusAlbum>);
        expect(tableFinder, findsOneWidget);

        for (final header in const [
          'Cor',
          'Nome do Status',
          'Descrição',
          'Ativo',
          'Ações',
        ]) {
          final headerFinder = find
              .descendant(of: tableFinder, matching: find.text(header))
              .first;
          await _revealInVerticalPage(tester, headerFinder);
          final currentTableTop = tester.getTopLeft(tableFinder).dy;
          expect(
            tester.getTopLeft(headerFinder).dy,
            lessThan(currentTableTop + 48.0),
          );
          _expectWithinHorizontalViewport(tester, headerFinder, 768.0);
        }

        // Nome longo e descrição longa legíveis sem truncamento
        final longNameFinder = find.descendant(
          of: tableFinder,
          matching: find.text(_longStatusAlbumName),
        );
        expect(longNameFinder, findsOneWidget);
        final longNameWidget = tester.widget<Text>(longNameFinder);
        expect(longNameWidget.softWrap, isTrue);
        expect(longNameWidget.maxLines, isNull);
        expect(longNameWidget.overflow, isNull);
        expect(
          longNameWidget.style?.color,
          TFSemanticColors.light().textPrimary,
        );

        final longDescFinder = find.descendant(
          of: tableFinder,
          matching: find.text(_longStatusAlbumDescription),
        );
        expect(longDescFinder, findsOneWidget);
        final longDescWidget = tester.widget<Text>(longDescFinder);
        expect(longDescWidget.softWrap, isTrue);
        expect(longDescWidget.maxLines, isNull);
        expect(longDescWidget.overflow, isNull);

        // Cores preservadas como dado (swatches + hex) e fallback Padrão
        expect(
          find.descendant(of: tableFinder, matching: find.text('#FEF08A')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: tableFinder, matching: find.text('#FFFFFF')),
          findsNWidgets(2),
        );
        expect(
          find.descendant(of: tableFinder, matching: find.text('Padrão')),
          findsOneWidget,
        );

        // Badges Ativo (11) e Inativo (3)
        expect(
          find.descendant(
            of: find.byType(TFStatusBadge),
            matching: find.text('Ativo'),
          ),
          findsNWidgets(11),
        );
        expect(
          find.descendant(
            of: find.byType(TFStatusBadge),
            matching: find.text('Inativo'),
          ),
          findsNWidgets(3),
        );

        // Ações 40x40 lado a lado dentro de 768px
        final firstEdit = find
            .descendant(
              of: tableFinder,
              matching: find.byTooltip('Editar Status'),
            )
            .first;
        final firstDelete = find
            .descendant(
              of: tableFinder,
              matching: find.byTooltip('Excluir Status'),
            )
            .first;
        await _revealInVerticalPage(tester, firstEdit);
        _expectSameLineIconButtons40x40(tester, firstEdit, firstDelete, 768.0);

        await _tapInVerticalPage(tester, firstEdit);
        expect(edited?.id, 'sa-01');
        await _tapInVerticalPage(tester, firstDelete);
        expect(deleted?.id, 'sa-01');

        // 14o registro alcançável via scroll vertical da página
        final lastRowName = find.descendant(
          of: tableFinder,
          matching: find.text(_lastStatusAlbumName),
        );
        await _revealInVerticalPage(tester, lastRowName, delta: 300.0);
        expect(lastRowName, findsOneWidget);
        _expectWithinHorizontalViewport(tester, lastRowName, 768.0);

        // Busca confortável com botão inline Limpar busca 40x40
        final searchFieldFinder = find.byType(TextFormField);
        await _revealInVerticalPage(tester, searchFieldFinder, delta: -300.0);
        await tester.enterText(searchFieldFinder, 'Aprovado');
        await tester.pumpAndSettle();

        expect(
          tester.getSize(find.byType(EditableText)).width,
          greaterThanOrEqualTo(500.0),
        );
        expect(find.text('1 status encontrado'), findsOneWidget);
        expect(
          find.descendant(
            of: tableFinder,
            matching: find.text('Aprovado para Relatório'),
          ),
          findsOneWidget,
        );

        final clearInlineFinder = find.descendant(
          of: find.byType(TFTextField),
          matching: find.byTooltip('Limpar busca'),
        );
        expect(clearInlineFinder, findsOneWidget);
        expect(tester.getSize(clearInlineFinder), const Size(40.0, 40.0));
        await _tapInVerticalPage(tester, clearInlineFinder, delta: -300.0);
        expect(
          find.descendant(
            of: tableFinder,
            matching: find.text(_longStatusAlbumName),
          ),
          findsOneWidget,
        );

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Desktop 1280x800 / 100%: reutiliza TFPageHeader, preserva ordem dos 14 itens, tabela com cores separadas, busca e ações',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        var backTapped = false;
        var createTapped = false;
        var refreshTapped = false;
        StatusAlbum? edited;
        StatusAlbum? deleted;
        final items = _buildFictionalStatusAlbums();

        await _pumpStatusAlbumViewport(
          tester,
          size: const Size(1280, 800),
          textScale: 1.0,
          child: _StatusAlbumListClaroHarness(
            initialItems: items,
            onBack: () => backTapped = true,
            onCreate: () => createTapped = true,
            onRefresh: () => refreshTapped = true,
            onEdit: (s) => edited = s,
            onDelete: (s) => deleted = s,
          ),
        );

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
        expect(find.byType(CustomScrollView), findsNothing);
        expect(find.byType(TFPageHeader), findsOneWidget);

        final tableFinder = find.byType(TFDataTable<StatusAlbum>);
        expect(tableFinder, findsOneWidget);
        expect(
          tester.widget<TFDataTable<StatusAlbum>>(tableFinder).zebra,
          isTrue,
        );

        // Todas as 5 colunas dentro de 1280px
        for (final header in const [
          'Cor',
          'Nome do Status',
          'Descrição',
          'Ativo',
          'Ações',
        ]) {
          final headerFinder = find
              .descendant(of: tableFinder, matching: find.text(header))
              .first;
          _expectWithinHorizontalViewport(tester, headerFinder, 1280.0);
        }

        // Ordem vertical preservada dos registros conforme ordem original
        final row0Dy = tester.getTopLeft(find.text(items[0].nome)).dy;
        final row1Dy = tester.getTopLeft(find.text(items[1].nome)).dy;
        final row2Dy = tester.getTopLeft(find.text(items[2].nome)).dy;
        final row3Dy = tester.getTopLeft(find.text(items[3].nome)).dy;
        expect(row0Dy, lessThan(row1Dy));
        expect(row1Dy, lessThan(row2Dy));
        expect(row2Dy, lessThan(row3Dy));

        // Cores preservadas como dado (rótulos + swatches) e fallback de descrição nula
        expect(find.text('Fundo: #FEF08A'), findsOneWidget);
        expect(find.text('Texto: #FFFFFF'), findsNWidgets(2));
        expect(find.text('Fundo: #16A34A'), findsOneWidget);
        expect(find.text('Fundo: #DC2626'), findsOneWidget);
        expect(find.text('Texto: #FEF2F2'), findsOneWidget);
        expect(find.text('Cor padrão'), findsOneWidget);
        expect(find.text('—'), findsOneWidget);

        // Botões 40x40 nas ações da tabela e callbacks do cabeçalho e linha
        final firstEdit = find.byTooltip('Editar Status').first;
        final firstDelete = find.byTooltip('Excluir Status').first;
        _expectSameLineIconButtons40x40(tester, firstEdit, firstDelete, 1280.0);

        await tester.tap(find.byTooltip('Voltar'));
        await tester.tap(find.byTooltip('Atualizar'));
        await tester.tap(find.widgetWithText(TFButton, 'Novo Status'));
        await tester.tap(firstEdit);
        await tester.tap(firstDelete);
        await tester.pumpAndSettle();

        expect(backTapped, isTrue);
        expect(refreshTapped, isTrue);
        expect(createTapped, isTrue);
        expect(edited?.id, 'sa-01');
        expect(deleted?.id, 'sa-01');

        // Busca ampla por descrição e limpeza inline alcançando o 14o registro
        await tester.enterText(find.byType(TextFormField), 'dossiê');
        await tester.pumpAndSettle();
        expect(
          tester.getSize(find.byType(EditableText)).width,
          greaterThanOrEqualTo(900.0),
        );
        expect(find.text('1 status encontrado'), findsOneWidget);
        expect(find.text(_lastStatusAlbumName), findsOneWidget);
        expect(find.text(_longStatusAlbumName), findsNothing);

        await tester.tap(find.byTooltip('Limpar busca'));
        await tester.pumpAndSettle();
        expect(find.text(_longStatusAlbumName), findsOneWidget);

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
        await _pumpStatusAlbumViewport(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          settle: false,
          child: const _StatusAlbumListClaroHarness(
            key: ValueKey('loading'),
            initialItems: [],
            isLoading: true,
          ),
        );
        await _revealInVerticalPage(
          tester,
          find.text('Carregando status de álbuns...'),
          settle: false,
        );
        expect(find.byType(TFLoading), findsOneWidget);
        expect(find.text('Carregando status de álbuns...'), findsOneWidget);
        expect(errors, isEmpty);

        // Catálogo vazio
        var createdFirst = false;
        await _pumpStatusAlbumViewport(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          child: _StatusAlbumListClaroHarness(
            key: const ValueKey('empty-catalog'),
            initialItems: const [],
            onCreate: () => createdFirst = true,
          ),
        );
        await _revealInVerticalPage(
          tester,
          find.text('Nenhum status cadastrado'),
        );
        expect(find.text('Nenhum status cadastrado'), findsOneWidget);

        final createEmptyFinder = find.descendant(
          of: find.byType(TFEmptyState),
          matching: find.widgetWithText(TFButton, 'Novo Status'),
        );
        await _revealInVerticalPage(tester, createEmptyFinder);
        expect(
          tester.widget<TFButton>(createEmptyFinder).allowMultiline,
          isTrue,
        );
        _expectWithinHorizontalViewport(tester, createEmptyFinder, 320.0);
        await _tapInVerticalPage(tester, createEmptyFinder);
        expect(createdFirst, isTrue);
        expect(errors, isEmpty);

        // Busca sem resultados e recuperação via Limpar Busca
        await _pumpStatusAlbumViewport(
          tester,
          size: const Size(320, 640),
          textScale: 2.0,
          child: _StatusAlbumListClaroHarness(
            key: const ValueKey('empty-search'),
            initialItems: _buildFictionalStatusAlbums(),
            initialSearch: 'status-inexistente-xyz',
          ),
        );
        await _revealInVerticalPage(tester, find.text('0 status encontrados'));
        expect(find.text('0 status encontrados'), findsOneWidget);

        await _revealInVerticalPage(
          tester,
          find.text('Nenhum status encontrado'),
        );
        expect(find.text('Nenhum status encontrado'), findsOneWidget);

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

        expect(find.text('Nenhum status encontrado'), findsNothing);
        await _revealInVerticalPage(tester, find.byType(TFCard).first);
        expect(find.byType(TFCard), findsWidgets);

        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Temas Escuro e AXIA preservam árvore visual legada em desktop e mobile',
      (tester) async {
        final legacyItems = [
          StatusAlbum(
            id: 'leg-1',
            nome: 'Aprovado',
            descricao: 'Álbum conferido',
            corFundo: '#16A34A',
            corTexto: '#FFFFFF',
            ativo: true,
            ordem: 1,
          ),
          StatusAlbum(
            id: 'leg-2',
            nome: 'Pendente',
            descricao: 'Aguardando conferência',
            corFundo: '#F59E0B',
            corTexto: '#0F172A',
            ativo: false,
            ordem: 2,
          ),
        ];

        final themes = <String, ThemeData>{
          'dark': TaskFlowTheme.dark(),
          'axia': TaskFlowTheme.axia(),
        };

        for (final entry in themes.entries) {
          var createCount = 0;
          var refreshCount = 0;
          StatusAlbum? edited;
          StatusAlbum? deleted;

          // Desktop legado: preserva TFPageHeader, TFDataTable sem zebra, ícones de ativo e preview legado
          await _pumpStatusAlbumViewport(
            tester,
            size: const Size(1280, 800),
            textScale: 1.0,
            theme: entry.value,
            child: _StatusAlbumListClaroHarness(
              key: ValueKey('legacy-desktop-${entry.key}'),
              initialItems: legacyItems,
              onCreate: () => createCount++,
              onRefresh: () => refreshCount++,
              onEdit: (s) => edited = s,
              onDelete: (s) => deleted = s,
            ),
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(CustomScrollView), findsNothing);
          expect(find.byType(TFPageHeader), findsOneWidget);
          expect(find.byType(TFStatusBadge), findsNothing);

          final table = tester.widget<TFDataTable<StatusAlbum>>(
            find.byType(TFDataTable<StatusAlbum>),
          );
          expect(table.zebra, isFalse);
          expect(
            tester
                .widget<TFButton>(find.widgetWithText(TFButton, 'Novo Status'))
                .allowMultiline,
            isFalse,
          );
          // Preview legado mantém nome dentro da pílula + coluna Nome do Status
          expect(find.text('Aprovado'), findsNWidgets(2));
          expect(find.byIcon(TFIcons.success), findsOneWidget);
          expect(find.byIcon(Icons.cancel_outlined), findsOneWidget);

          final legacyDescText = tester.widget<Text>(
            find.text('Álbum conferido'),
          );
          expect(legacyDescText.maxLines, 1);
          expect(legacyDescText.overflow, TextOverflow.ellipsis);

          await tester.tap(find.widgetWithText(TFButton, 'Novo Status'));
          await tester.tap(find.byTooltip('Atualizar'));
          await tester.tap(find.byTooltip('Editar Status').first);
          await tester.tap(find.byTooltip('Excluir Status').first);
          await tester.pumpAndSettle();

          expect(createCount, 1);
          expect(refreshCount, 1);
          expect(edited?.id, 'leg-1');
          expect(deleted?.id, 'leg-1');

          await tester.enterText(find.byType(TextFormField), 'Pendente');
          await tester.pumpAndSettle();
          expect(
            find.descendant(
              of: find.byType(TFDataTable<StatusAlbum>),
              matching: find.text('Pendente'),
            ),
            findsNWidgets(2),
          );
          expect(
            find.descendant(
              of: find.byType(TFDataTable<StatusAlbum>),
              matching: find.text('Aprovado'),
            ),
            findsNothing,
          );
          expect(find.byTooltip('Limpar busca'), findsNothing);

          // Mobile legado: preserva lista sem CustomScrollView nem cards do Claro
          await _pumpStatusAlbumViewport(
            tester,
            size: const Size(390, 844),
            textScale: 1.0,
            theme: entry.value,
            child: _StatusAlbumListClaroHarness(
              key: ValueKey('legacy-mobile-${entry.key}'),
              initialItems: legacyItems,
            ),
          );

          expect(tester.takeException(), isNull);
          expect(find.byType(CustomScrollView), findsNothing);
          expect(
            find.byKey(const ValueKey('claro-status-album-card-leg-1')),
            findsNothing,
          );
          expect(find.byType(TFCard), findsNWidgets(2));
          expect(find.text('Aprovado'), findsNWidgets(2));
        }
      },
    );
  });
}
