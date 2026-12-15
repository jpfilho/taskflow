import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../lib/design_system/foundations/tf_colors.dart';
import '../../lib/design_system/theme/taskflow_theme.dart';
import '../../lib/features/documents/data/models/document.dart';
import '../../lib/features/documents/data/models/document_status.dart';
import '../../lib/features/documents/data/repositories/supabase_documents_repository.dart';
import '../../lib/features/documents/presentation/pages/documents_page.dart';
import '../../lib/features/documents/presentation/widgets/document_card.dart';
import '../../lib/features/documents/presentation/widgets/document_status_badge.dart';

class _DocumentsQueryCall {
  final int page;
  final int pageSize;
  final String? searchQuery;
  final String? statusDocumentId;

  const _DocumentsQueryCall({
    required this.page,
    required this.pageSize,
    required this.searchQuery,
    required this.statusDocumentId,
  });
}

class _InMemoryDocumentsRepository extends Fake
    implements SupabaseDocumentsRepository {
  final List<Document> _documents;
  final List<DocumentStatus> _statuses;
  final List<_DocumentsQueryCall> calls = [];
  int listStatusesCalls = 0;

  _InMemoryDocumentsRepository({
    required List<Document> documents,
    required List<DocumentStatus> statuses,
  })  : _documents = documents,
        _statuses = statuses;

  @override
  Future<List<DocumentStatus>> listStatuses() async {
    listStatusesCalls += 1;
    return List<DocumentStatus>.unmodifiable(_statuses);
  }

  @override
  Future<Map<String, dynamic>> getDocuments({
    int page = 0,
    int pageSize = 20,
    String? searchQuery,
    String? segmentId,
    String? equipmentId,
    List<String>? equipmentIds,
    String? roomId,
    String? statusDocumentId,
    String? regionalId,
    String? divisaoId,
    String? localId,
    String? orderBy = 'created_at',
    bool descending = true,
    List<String>? userRegionalIds,
    List<String>? userDivisaoIds,
    List<String>? userSegmentoIds,
  }) async {
    calls.add(
      _DocumentsQueryCall(
        page: page,
        pageSize: pageSize,
        searchQuery: searchQuery,
        statusDocumentId: statusDocumentId,
      ),
    );

    final normalizedSearch = searchQuery?.trim().toLowerCase();
    final filtered = _documents.where((doc) {
      if (statusDocumentId != null &&
          doc.statusDocumentId != statusDocumentId) {
        return false;
      }
      if (normalizedSearch != null && normalizedSearch.isNotEmpty) {
        final inTitle = doc.title.toLowerCase().contains(normalizedSearch);
        final inDesc =
            (doc.description ?? '').toLowerCase().contains(normalizedSearch);
        final inTags =
            doc.tags.any((t) => t.toLowerCase().contains(normalizedSearch));
        final inCreator =
            (doc.creatorName ?? '').toLowerCase().contains(normalizedSearch);
        if (!inTitle && !inDesc && !inTags && !inCreator) {
          return false;
        }
      }
      return true;
    }).toList();

    final start = (page * pageSize).clamp(0, filtered.length);
    final end = (start + pageSize).clamp(0, filtered.length);
    final pageDocs = start < end ? filtered.sublist(start, end) : <Document>[];

    return {
      'documents': pageDocs,
      'total': filtered.length,
      'page': page,
      'pageSize': pageSize,
    };
  }
}

const _statusApproved = DocumentStatus(
  id: 'st-aprovado',
  nome: 'Aprovado',
  descricao: 'Documento validado para uso operacional.',
  ordem: 1,
);

const _statusReview = DocumentStatus(
  id: 'st-revisao',
  nome: 'Em Revisão',
  descricao: 'Documento aguardando revisão técnica.',
  ordem: 2,
);

const _defaultStatuses = [_statusApproved, _statusReview];

Document _buildFakeDocument({
  required int index,
  String titlePrefix = 'Documento Técnico',
  DocumentStatus status = _statusApproved,
  String extension = 'pdf',
  String mimeType = 'application/pdf',
  bool compactForLegacyGrid = false,
}) {
  final number = index.toString().padLeft(2, '0');
  final createdAt = DateTime(2026, 1, 1).add(Duration(days: index));
  return Document(
    id: 'doc-$number',
    title: '$titlePrefix $number',
    description: compactForLegacyGrid
        ? null
        : 'Procedimento técnico fictício $number para auditoria visual.',
    tags: compactForLegacyGrid ? const [] : ['operacao', 'doc$number'],
    file: DocumentFile(
      path: 'documents/doc-$number.$extension',
      url: null,
      mimeType: mimeType,
      size: 1024 * index,
      extension: extension,
    ),
    statusDocumentId: status.id,
    statusDocument: status,
    createdBy: 'user-1',
    createdAt: createdAt,
    updatedAt: createdAt,
    regionalName: compactForLegacyGrid ? null : 'Regional Norte',
    segmentName: compactForLegacyGrid ? null : 'Subestação',
    creatorName: compactForLegacyGrid ? null : 'Equipe Técnica',
  );
}

List<Document> _buildFakeDocuments(int count) {
  return List<Document>.generate(
    count,
    (i) => _buildFakeDocument(
      index: i + 1,
      status: i.isEven ? _statusApproved : _statusReview,
    ),
  );
}

Finder _findVerticalScrollable() => find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    );

ScrollPosition _verticalScrollPosition(WidgetTester tester) =>
    tester.state<ScrollableState>(_findVerticalScrollable()).position;

Finder _findStatusMenuItem(String label) => find.descendant(
      of: find.byWidgetPredicate((widget) => widget is PopupMenuItem),
      matching: find.text(label),
    );

Future<void> _pumpDocumentsPage(
  WidgetTester tester, {
  required _InMemoryDocumentsRepository repository,
  required ThemeData theme,
  required Size viewport,
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        );
      },
      home: DocumentsPage(repository: repository),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _scrollToVisibleTarget(
  WidgetTester tester,
  Finder target, {
  double delta = 250,
  int maxScrolls = 80,
}) async {
  final scrollable = _findVerticalScrollable();
  await tester.scrollUntilVisible(
    target,
    delta,
    scrollable: scrollable,
    maxScrolls: maxScrolls,
  );
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

void _expectInsideViewport(
  WidgetTester tester,
  Finder finder,
  Size viewport,
) {
  final rect = tester.getRect(finder);
  expect(rect.left, greaterThanOrEqualTo(-0.5));
  expect(rect.top, greaterThanOrEqualTo(-0.5));
  expect(rect.right, lessThanOrEqualTo(viewport.width + 0.5));
  expect(rect.bottom, lessThanOrEqualTo(viewport.height + 0.5));
}

double _wcagContrastRatio(Color a, Color b) {
  final lumA = a.computeLuminance();
  final lumB = b.computeLuminance();
  final lighter = lumA > lumB ? lumA : lumB;
  final darker = lumA > lumB ? lumB : lumA;
  return (lighter + 0.05) / (darker + 0.05);
}

Finder _findLightStatusBadgeSemantics(String statusName) =>
    find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          widget.properties.label == 'Status: $statusName',
    );

({
  Color background,
  Color foreground,
  Border? border,
  Text textWidget,
  Finder semanticsFinder,
}) _readLightStatusBadgeStyle(WidgetTester tester, String statusName) {
  final semanticsFinder = _findLightStatusBadgeSemantics(statusName);
  expect(semanticsFinder, findsOneWidget);

  final containerFinder = find.descendant(
    of: semanticsFinder,
    matching: find.byType(Container),
  );
  expect(containerFinder, findsOneWidget);

  final textFinder = find.descendant(
    of: semanticsFinder,
    matching: find.text(statusName),
  );
  expect(textFinder, findsOneWidget);

  final container = tester.widget<Container>(containerFinder);
  final decoration = container.decoration as BoxDecoration;
  final textWidget = tester.widget<Text>(textFinder);

  return (
    background: decoration.color!,
    foreground: textWidget.style!.color!,
    border: decoration.border as Border?,
    textWidget: textWidget,
    semanticsFinder: semanticsFinder,
  );
}

Future<void> _pumpDocumentCard(
  WidgetTester tester, {
  required Document document,
  required ThemeData theme,
  required Size viewport,
  required double cardWidth,
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        );
      },
      home: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: cardWidth,
                child: DocumentCard(
                  document: document,
                  onTap: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _verifyMobilePaginationFlow(
  WidgetTester tester, {
  required Size viewport,
  required double textScale,
}) async {
  final repo = _InMemoryDocumentsRepository(
    documents: _buildFakeDocuments(22),
    statuses: _defaultStatuses,
  );

  await _pumpDocumentsPage(
    tester,
    repository: repo,
    theme: TaskFlowTheme.light(),
    viewport: viewport,
    textScale: textScale,
  );

  expect(tester.takeException(), isNull);
  expect(find.byType(CustomScrollView), findsOneWidget);
  expect(repo.listStatusesCalls, 1);
  expect(repo.calls.length, 1);
  expect(repo.calls.last.page, 0);
  expect(repo.calls.last.statusDocumentId, isNull);
  expect(_verticalScrollPosition(tester).pixels, 0.0);

  final nextButton = find.byTooltip('Próxima Página');
  final prevButton = find.byTooltip('Página Anterior');

  await _scrollToVisibleTarget(tester, nextButton);
  expect(tester.takeException(), isNull);
  expect(_verticalScrollPosition(tester).pixels, greaterThan(0));
  expect(find.text('Total: 22 documentos'), findsOneWidget);
  expect(find.text('Página 1'), findsOneWidget);
  _expectInsideViewport(tester, prevButton, viewport);
  _expectInsideViewport(tester, nextButton, viewport);

  final callsBeforeDisabledPrev = repo.calls.length;
  await tester.tap(prevButton);
  await tester.pumpAndSettle();
  expect(repo.calls.length, callsBeforeDisabledPrev);

  await tester.tap(nextButton);
  await tester.pumpAndSettle();

  expect(tester.takeException(), isNull);
  expect(repo.calls.last.page, 1);
  expect(repo.calls.last.pageSize, 20);
  expect(repo.calls.last.statusDocumentId, isNull);
  expect(_verticalScrollPosition(tester).pixels, 0.0);
  expect(find.text('Documento Técnico 01'), findsNothing);

  await _scrollToVisibleTarget(tester, find.text('Documento Técnico 21'));
  _expectInsideViewport(tester, find.text('Documento Técnico 21'), viewport);

  await _scrollToVisibleTarget(tester, find.text('Documento Técnico 22'));
  _expectInsideViewport(tester, find.text('Documento Técnico 22'), viewport);

  await _scrollToVisibleTarget(tester, prevButton);
  expect(tester.takeException(), isNull);
  expect(find.text('Total: 22 documentos'), findsOneWidget);
  expect(find.text('Página 2'), findsOneWidget);
  _expectInsideViewport(tester, prevButton, viewport);
  _expectInsideViewport(tester, nextButton, viewport);

  final callsBeforeDisabledNext = repo.calls.length;
  await tester.tap(nextButton);
  await tester.pumpAndSettle();
  expect(repo.calls.length, callsBeforeDisabledNext);

  await tester.tap(prevButton);
  await tester.pumpAndSettle();

  expect(tester.takeException(), isNull);
  expect(repo.calls.last.page, 0);
  expect(repo.calls.last.pageSize, 20);
  expect(_verticalScrollPosition(tester).pixels, 0.0);
  expect(find.text('Documento Técnico 21'), findsNothing);

  await _scrollToVisibleTarget(tester, find.text('Documento Técnico 01'));
  _expectInsideViewport(tester, find.text('Documento Técnico 01'), viewport);

  await _scrollToVisibleTarget(tester, nextButton);
  expect(find.text('Página 1'), findsOneWidget);
  _expectInsideViewport(tester, nextButton, viewport);
}

Future<void> _verifyLegacyStatusFilterFlow(
  WidgetTester tester, {
  required ThemeData theme,
}) async {
  final docs = [
    ...List<Document>.generate(
      3,
      (i) => _buildFakeDocument(
        index: i + 1,
        titlePrefix: 'Norma Aprovada',
        status: _statusApproved,
        compactForLegacyGrid: true,
      ),
    ),
    ...List<Document>.generate(
      2,
      (i) => _buildFakeDocument(
        index: i + 4,
        titlePrefix: 'Norma Revisão',
        status: _statusReview,
        compactForLegacyGrid: true,
      ),
    ),
  ];

  final repo = _InMemoryDocumentsRepository(
    documents: docs,
    statuses: _defaultStatuses,
  );

  await _pumpDocumentsPage(
    tester,
    repository: repo,
    theme: theme,
    viewport: const Size(1440, 900),
  );

  expect(tester.takeException(), isNull);
  expect(find.byType(GridView), findsOneWidget);
  expect(find.text('Total: 5 documentos'), findsOneWidget);

  final statusButton = find.byTooltip('Filtrar por Status');

  await tester.tap(statusButton);
  await tester.pumpAndSettle();
  await tester.tap(_findStatusMenuItem('Aprovado'));
  await tester.pumpAndSettle();

  expect(repo.calls.last.statusDocumentId, _statusApproved.id);
  expect(repo.calls.last.page, 0);
  expect(find.text('Total: 3 documentos'), findsOneWidget);
  expect(find.text('Norma Revisão 04'), findsNothing);

  final callsBeforeCancel = repo.calls.length;
  await tester.tap(statusButton);
  await tester.pumpAndSettle();
  expect(_findStatusMenuItem('Todos os Status'), findsOneWidget);

  await tester.tapAt(const Offset(5, 5));
  await tester.pumpAndSettle();

  expect(_findStatusMenuItem('Todos os Status'), findsNothing);
  expect(repo.calls.length, callsBeforeCancel);
  expect(find.text('Total: 3 documentos'), findsOneWidget);

  await tester.tap(statusButton);
  await tester.pumpAndSettle();
  await tester.tap(_findStatusMenuItem('Todos os Status'));
  await tester.pumpAndSettle();

  expect(repo.calls.length, callsBeforeCancel + 1);
  expect(repo.calls.last.statusDocumentId, isNull);
  expect(repo.calls.last.page, 0);
  expect(find.text('Total: 5 documentos'), findsOneWidget);
  expect(find.text('Norma Revisão 04'), findsOneWidget);
}

void main() {
  group('DocumentsPage - Filtro de status (ativo, cancelar e limpar)', () {
    testWidgets(
      'Claro: seleciona status, cancela mantendo filtro/página e limpa para Todos os Status voltando à página 1',
      (tester) async {
        final docs = [
          ...List<Document>.generate(
            22,
            (i) => _buildFakeDocument(
              index: i + 1,
              titlePrefix: 'Procedimento Aprovado',
              status: _statusApproved,
            ),
          ),
          ...List<Document>.generate(
            3,
            (i) => _buildFakeDocument(
              index: i + 23,
              titlePrefix: 'Procedimento Revisão',
              status: _statusReview,
            ),
          ),
        ];

        final repo = _InMemoryDocumentsRepository(
          documents: docs,
          statuses: _defaultStatuses,
        );

        await _pumpDocumentsPage(
          tester,
          repository: repo,
          theme: TaskFlowTheme.light(),
          viewport: const Size(1280, 800),
        );

        expect(tester.takeException(), isNull);
        expect(repo.calls.length, 1);
        expect(repo.calls.last.page, 0);
        expect(repo.calls.last.statusDocumentId, isNull);
        expect(find.text('Total: 25 documentos'), findsOneWidget);

        final statusButton = find.byTooltip('Filtrar por Status');

        await tester.tap(statusButton);
        await tester.pumpAndSettle();
        await tester.tap(_findStatusMenuItem('Aprovado'));
        await tester.pumpAndSettle();

        expect(repo.calls.last.statusDocumentId, _statusApproved.id);
        expect(repo.calls.last.page, 0);
        expect(find.text('Total: 22 documentos'), findsOneWidget);
        expect(find.text('Página 1'), findsOneWidget);
        expect(
          tester.widget<Icon>(find.byIcon(Icons.filter_list_rounded)).color,
          TFPrimitiveColors.navy800,
        );

        await tester.tap(find.byTooltip('Próxima Página'));
        await tester.pumpAndSettle();
        expect(repo.calls.last.page, 1);
        expect(repo.calls.last.statusDocumentId, _statusApproved.id);
        expect(find.text('Página 2'), findsOneWidget);
        expect(find.text('Procedimento Aprovado 21'), findsOneWidget);

        final callsBeforeCancel = repo.calls.length;
        await tester.tap(statusButton);
        await tester.pumpAndSettle();
        expect(_findStatusMenuItem('Todos os Status'), findsOneWidget);

        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();

        expect(_findStatusMenuItem('Todos os Status'), findsNothing);
        expect(repo.calls.length, callsBeforeCancel);
        expect(find.text('Página 2'), findsOneWidget);
        expect(find.text('Total: 22 documentos'), findsOneWidget);
        expect(
          tester.widget<Icon>(find.byIcon(Icons.filter_list_rounded)).color,
          TFPrimitiveColors.navy800,
        );

        await tester.tap(statusButton);
        await tester.pumpAndSettle();
        await tester.tap(_findStatusMenuItem('Todos os Status'));
        await tester.pumpAndSettle();

        expect(repo.calls.length, callsBeforeCancel + 1);
        expect(repo.calls.last.statusDocumentId, isNull);
        expect(repo.calls.last.page, 0);
        expect(find.text('Página 1'), findsOneWidget);
        expect(find.text('Total: 25 documentos'), findsOneWidget);
        expect(
          tester.widget<Icon>(find.byIcon(Icons.filter_list_rounded)).color,
          isNot(TFPrimitiveColors.navy800),
        );
      },
    );

    testWidgets(
      'Escuro: preserva construção legada e limpa status com Todos os Status sem confundir com cancelamento',
      (tester) async {
        await _verifyLegacyStatusFilterFlow(
          tester,
          theme: TaskFlowTheme.dark(),
        );
      },
    );

    testWidgets(
      'AXIA: preserva construção legada e limpa status com Todos os Status sem confundir com cancelamento',
      (tester) async {
        await _verifyLegacyStatusFilterFlow(
          tester,
          theme: TaskFlowTheme.axia(),
        );
      },
    );
  });

  group('DocumentsPage - Paginação no Claro móvel (22 documentos)', () {
    testWidgets(
      '320x640 com texto 200%: rola até o rodapé, navega para página 2 e retorna à página 1 com posição resetada',
      (tester) async {
        await _verifyMobilePaginationFlow(
          tester,
          viewport: const Size(320, 640),
          textScale: 2.0,
        );
      },
    );

    testWidgets(
      '390x844 com texto 160%: rola até o rodapé, navega para página 2 e retorna à página 1 com posição resetada',
      (tester) async {
        await _verifyMobilePaginationFlow(
          tester,
          viewport: const Size(390, 844),
          textScale: 1.6,
        );
      },
    );
  });

  group('DocumentsPage - Paginação mantendo busca e filtro de status', () {
    testWidgets(
      'Claro móvel 390x844 com texto 160%: mantém busca e status ao trocar de página e reseta página ao limpar status',
      (tester) async {
        final docs = [
          ...List<Document>.generate(
            22,
            (i) => _buildFakeDocument(
              index: i + 1,
              titlePrefix: 'Relatório Operacional',
              status: _statusApproved,
            ),
          ),
          ...List<Document>.generate(
            2,
            (i) => _buildFakeDocument(
              index: i + 23,
              titlePrefix: 'Relatório Operacional',
              status: _statusReview,
            ),
          ),
          ...List<Document>.generate(
            2,
            (i) => _buildFakeDocument(
              index: i + 25,
              titlePrefix: 'Manual Técnico',
              status: _statusApproved,
            ),
          ),
        ];

        final repo = _InMemoryDocumentsRepository(
          documents: docs,
          statuses: _defaultStatuses,
        );
        const viewport = Size(390, 844);

        await _pumpDocumentsPage(
          tester,
          repository: repo,
          theme: TaskFlowTheme.light(),
          viewport: viewport,
          textScale: 1.6,
        );

        final searchField = find.byType(EditableText).first;
        await tester.ensureVisible(searchField);
        await tester.pumpAndSettle();
        await tester.enterText(searchField, 'Relatório');
        await tester.pumpAndSettle();

        expect(repo.calls.last.page, 0);
        expect(repo.calls.last.searchQuery, 'Relatório');
        expect(repo.calls.last.statusDocumentId, isNull);

        final statusButton = find.byTooltip('Filtrar por Status');
        await tester.ensureVisible(statusButton);
        await tester.pumpAndSettle();
        await tester.tap(statusButton);
        await tester.pumpAndSettle();
        await tester.tap(_findStatusMenuItem('Aprovado'));
        await tester.pumpAndSettle();

        expect(repo.calls.last.page, 0);
        expect(repo.calls.last.searchQuery, 'Relatório');
        expect(repo.calls.last.statusDocumentId, _statusApproved.id);

        final nextButton = find.byTooltip('Próxima Página');
        final prevButton = find.byTooltip('Página Anterior');

        await _scrollToVisibleTarget(tester, nextButton);
        expect(find.text('Total: 22 documentos'), findsOneWidget);
        expect(find.text('Página 1'), findsOneWidget);

        await tester.tap(nextButton);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(repo.calls.last.page, 1);
        expect(repo.calls.last.searchQuery, 'Relatório');
        expect(repo.calls.last.statusDocumentId, _statusApproved.id);
        expect(_verticalScrollPosition(tester).pixels, 0.0);

        await _scrollToVisibleTarget(
          tester,
          find.text('Relatório Operacional 21'),
        );
        _expectInsideViewport(
          tester,
          find.text('Relatório Operacional 21'),
          viewport,
        );
        await _scrollToVisibleTarget(
          tester,
          find.text('Relatório Operacional 22'),
        );
        _expectInsideViewport(
          tester,
          find.text('Relatório Operacional 22'),
          viewport,
        );

        await _scrollToVisibleTarget(tester, prevButton);
        expect(find.text('Página 2'), findsOneWidget);
        expect(find.text('Total: 22 documentos'), findsOneWidget);

        await tester.tap(prevButton);
        await tester.pumpAndSettle();

        expect(repo.calls.last.page, 0);
        expect(repo.calls.last.searchQuery, 'Relatório');
        expect(repo.calls.last.statusDocumentId, _statusApproved.id);
        expect(_verticalScrollPosition(tester).pixels, 0.0);

        await _scrollToVisibleTarget(tester, nextButton);
        await tester.tap(nextButton);
        await tester.pumpAndSettle();
        expect(repo.calls.last.page, 1);
        expect(_verticalScrollPosition(tester).pixels, 0.0);

        await tester.ensureVisible(statusButton);
        await tester.pumpAndSettle();
        await tester.tap(statusButton);
        await tester.pumpAndSettle();
        await tester.tap(_findStatusMenuItem('Todos os Status'));
        await tester.pumpAndSettle();

        expect(repo.calls.last.page, 0);
        expect(repo.calls.last.searchQuery, 'Relatório');
        expect(repo.calls.last.statusDocumentId, isNull);

        await _scrollToVisibleTarget(tester, nextButton);
        expect(find.text('Página 1'), findsOneWidget);
        expect(find.text('Total: 24 documentos'), findsOneWidget);
      },
    );
  });

  group('DocumentCard - Contraste e layout do badge de status no Claro', () {
    testWidgets(
      'Claro: todas as severidades sem personalização atingem >= 4,5:1 preservando fundo e acento de borda nos dois layouts do cartão',
      (tester) async {
        final lightColors = TFSemanticColors.light();
        final severityCases = [
          (
            status: const DocumentStatus(
              id: 'st-vigente',
              nome: 'Vigente',
              ordem: 1,
            ),
            expectedBg: lightColors.successBackground,
            expectedFg: TFPrimitiveColors.green700,
            expectedBorderAccent: lightColors.success,
          ),
          (
            status: const DocumentStatus(
              id: 'st-revisao-card',
              nome: 'Em Revisão',
              ordem: 2,
            ),
            expectedBg: lightColors.warningBackground,
            expectedFg: TFPrimitiveColors.amber700,
            expectedBorderAccent: lightColors.warning,
          ),
          (
            status: const DocumentStatus(
              id: 'st-vencido',
              nome: 'Vencido',
              ordem: 3,
            ),
            expectedBg: lightColors.dangerBackground,
            expectedFg: TFPrimitiveColors.red700,
            expectedBorderAccent: lightColors.danger,
          ),
          (
            status: const DocumentStatus(
              id: 'st-rascunho',
              nome: 'Rascunho',
              ordem: 4,
            ),
            expectedBg: lightColors.infoBackground,
            expectedFg: TFPrimitiveColors.blue700,
            expectedBorderAccent: lightColors.info,
          ),
          (
            status: const DocumentStatus(
              id: 'st-arquivado',
              nome: 'Arquivado',
              ordem: 5,
            ),
            expectedBg: lightColors.surfaceSecondary,
            expectedFg: lightColors.textSecondary,
            expectedBorderAccent: lightColors.borderDefault,
          ),
        ];

        final layouts = [
          (
            viewport: const Size(520, 640),
            cardWidth: 480.0,
            expectInWrap: true,
          ),
          (
            viewport: const Size(320, 640),
            cardWidth: 288.0,
            expectInWrap: false,
          ),
        ];

        for (final layout in layouts) {
          for (var i = 0; i < severityCases.length; i++) {
            final item = severityCases[i];
            await _pumpDocumentCard(
              tester,
              document: _buildFakeDocument(
                index: i + 1,
                status: item.status,
              ),
              theme: TaskFlowTheme.light(),
              viewport: layout.viewport,
              cardWidth: layout.cardWidth,
            );

            expect(tester.takeException(), isNull);
            final badge =
                _readLightStatusBadgeStyle(tester, item.status.nome);

            expect(badge.background, item.expectedBg);
            expect(badge.foreground, item.expectedFg);
            expect(
              _wcagContrastRatio(badge.foreground, badge.background),
              greaterThanOrEqualTo(4.5),
            );
            expect(badge.border, isNotNull);
            expect(
              badge.border!.top.color,
              item.expectedBorderAccent.withValues(alpha: 0.35),
            );
            expect(badge.border!.top.width, 1.0);
            expect(badge.textWidget.softWrap, isTrue);
            expect(
              find.ancestor(
                of: badge.semanticsFinder,
                matching: find.byType(Wrap),
              ),
              layout.expectInWrap ? findsOneWidget : findsNothing,
            );

            final cardRect = tester.getRect(find.byType(DocumentCard));
            final badgeRect = tester.getRect(badge.semanticsFinder);
            expect(badgeRect.left, greaterThanOrEqualTo(cardRect.left - 0.5));
            expect(badgeRect.right, lessThanOrEqualTo(cardRect.right + 0.5));
          }
        }
      },
    );

    testWidgets(
      'Claro: status configuráveis corrigem texto quando contraste < 4,5:1 preservando fundo e mantêm pares válidos nos dois layouts',
      (tester) async {
        final lightColors = TFSemanticColors.light();
        final customCases = [
          (
            status: const DocumentStatus(
              id: 'st-custom-green-fail',
              nome: 'Vigente Personalizado',
              corFundo: '#DCFCE7',
              corTexto: '#16A34A',
              ordem: 1,
            ),
            expectedBg: const Color(0xFFDCFCE7),
            expectedFg: lightColors.textPrimary,
          ),
          (
            status: const DocumentStatus(
              id: 'st-custom-amber-null',
              nome: 'Alerta Sem Texto',
              corFundo: '#FEF3C7',
              ordem: 2,
            ),
            expectedBg: const Color(0xFFFEF3C7),
            expectedFg: lightColors.textPrimary,
          ),
          (
            status: const DocumentStatus(
              id: 'st-custom-dark-fail',
              nome: 'Restrito Escuro',
              corFundo: '#1E3A5F',
              corTexto: '#0F172A',
              ordem: 3,
            ),
            expectedBg: const Color(0xFF1E3A5F),
            expectedFg: lightColors.textInverse,
          ),
          (
            status: const DocumentStatus(
              id: 'st-custom-midgray-fail',
              nome: 'Neutro Intermediário',
              corFundo: '#7A7A7A',
              corTexto: '#FFFFFF',
              ordem: 4,
            ),
            expectedBg: const Color(0xFF7A7A7A),
            expectedFg: TFPrimitiveColors.slate950,
          ),
          (
            status: const DocumentStatus(
              id: 'st-custom-green-pass',
              nome: 'Vigente Válido',
              corFundo: '#DCFCE7',
              corTexto: '#15803D',
              ordem: 5,
            ),
            expectedBg: const Color(0xFFDCFCE7),
            expectedFg: const Color(0xFF15803D),
          ),
          (
            status: const DocumentStatus(
              id: 'st-custom-dark-pass',
              nome: 'Oficial Válido',
              corFundo: '#1E3A5F',
              corTexto: '#FFFFFF',
              ordem: 6,
            ),
            expectedBg: const Color(0xFF1E3A5F),
            expectedFg: const Color(0xFFFFFFFF),
          ),
        ];

        final layouts = [
          (
            viewport: const Size(520, 640),
            cardWidth: 480.0,
            expectInWrap: true,
          ),
          (
            viewport: const Size(320, 640),
            cardWidth: 288.0,
            expectInWrap: false,
          ),
        ];

        for (final layout in layouts) {
          for (var i = 0; i < customCases.length; i++) {
            final item = customCases[i];
            await _pumpDocumentCard(
              tester,
              document: _buildFakeDocument(
                index: i + 1,
                status: item.status,
              ),
              theme: TaskFlowTheme.light(),
              viewport: layout.viewport,
              cardWidth: layout.cardWidth,
            );

            expect(tester.takeException(), isNull);
            final badge =
                _readLightStatusBadgeStyle(tester, item.status.nome);

            expect(badge.background, item.expectedBg);
            expect(badge.foreground, item.expectedFg);
            expect(
              _wcagContrastRatio(badge.foreground, badge.background),
              greaterThanOrEqualTo(4.5),
            );
            expect(badge.textWidget.softWrap, isTrue);
            expect(
              find.ancestor(
                of: badge.semanticsFinder,
                matching: find.byType(Wrap),
              ),
              layout.expectInWrap ? findsOneWidget : findsNothing,
            );

            final cardRect = tester.getRect(find.byType(DocumentCard));
            final badgeRect = tester.getRect(badge.semanticsFinder);
            expect(badgeRect.left, greaterThanOrEqualTo(cardRect.left - 0.5));
            expect(badgeRect.right, lessThanOrEqualTo(cardRect.right + 0.5));
          }
        }
      },
    );

    testWidgets(
      'Claro 320x640 com texto 200%: badge Vigente e status longo mantêm contraste >= 4,5:1 e quebra sem overflow no layout compacto',
      (tester) async {
        final lightColors = TFSemanticColors.light();
        const statusVigente = DocumentStatus(
          id: 'st-vigente-200',
          nome: 'Vigente',
          ordem: 1,
        );
        const statusLongSemantic = DocumentStatus(
          id: 'st-longo-200',
          nome: 'Aprovado para Operação em Subestação Crítica de Alta Tensão',
          ordem: 2,
        );
        const statusLongCustom = DocumentStatus(
          id: 'st-custom-longo-200',
          nome: 'Vigente com Revisão Extraordinária Programada',
          corFundo: '#DCFCE7',
          corTexto: '#16A34A',
          ordem: 3,
        );

        final repo = _InMemoryDocumentsRepository(
          documents: [
            _buildFakeDocument(index: 1, status: statusVigente),
            _buildFakeDocument(index: 2, status: statusLongSemantic),
            _buildFakeDocument(index: 3, status: statusLongCustom),
          ],
          statuses: const [statusVigente, statusLongSemantic, statusLongCustom],
        );
        const viewport = Size(320, 640);

        await _pumpDocumentsPage(
          tester,
          repository: repo,
          theme: TaskFlowTheme.light(),
          viewport: viewport,
          textScale: 2.0,
        );
        expect(tester.takeException(), isNull);

        await _scrollToVisibleTarget(
          tester,
          _findLightStatusBadgeSemantics(statusVigente.nome),
        );
        expect(tester.takeException(), isNull);
        final vigenteBadge =
            _readLightStatusBadgeStyle(tester, statusVigente.nome);
        expect(vigenteBadge.background, lightColors.successBackground);
        expect(vigenteBadge.foreground, TFPrimitiveColors.green700);
        expect(vigenteBadge.border, isNotNull);
        expect(
          vigenteBadge.border!.top.color,
          lightColors.success.withValues(alpha: 0.35),
        );
        expect(
          _wcagContrastRatio(vigenteBadge.foreground, vigenteBadge.background),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          find.ancestor(
            of: vigenteBadge.semanticsFinder,
            matching: find.byType(Wrap),
          ),
          findsNothing,
        );
        _expectInsideViewport(tester, vigenteBadge.semanticsFinder, viewport);
        final vigenteHeight =
            tester.getSize(vigenteBadge.semanticsFinder).height;

        await _scrollToVisibleTarget(
          tester,
          _findLightStatusBadgeSemantics(statusLongSemantic.nome),
        );
        expect(tester.takeException(), isNull);
        final longSemanticBadge =
            _readLightStatusBadgeStyle(tester, statusLongSemantic.nome);
        expect(longSemanticBadge.background, lightColors.successBackground);
        expect(longSemanticBadge.foreground, TFPrimitiveColors.green700);
        expect(longSemanticBadge.border, isNotNull);
        expect(
          longSemanticBadge.border!.top.color,
          lightColors.success.withValues(alpha: 0.35),
        );
        expect(
          _wcagContrastRatio(
            longSemanticBadge.foreground,
            longSemanticBadge.background,
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(longSemanticBadge.textWidget.softWrap, isTrue);
        expect(
          find.ancestor(
            of: longSemanticBadge.semanticsFinder,
            matching: find.byType(Wrap),
          ),
          findsNothing,
        );
        _expectInsideViewport(
          tester,
          longSemanticBadge.semanticsFinder,
          viewport,
        );
        expect(
          tester.getSize(longSemanticBadge.semanticsFinder).height,
          greaterThan(vigenteHeight),
        );

        await _scrollToVisibleTarget(
          tester,
          _findLightStatusBadgeSemantics(statusLongCustom.nome),
        );
        expect(tester.takeException(), isNull);
        final longCustomBadge =
            _readLightStatusBadgeStyle(tester, statusLongCustom.nome);
        expect(longCustomBadge.background, const Color(0xFFDCFCE7));
        expect(longCustomBadge.foreground, lightColors.textPrimary);
        expect(
          _wcagContrastRatio(
            longCustomBadge.foreground,
            longCustomBadge.background,
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(longCustomBadge.textWidget.softWrap, isTrue);
        expect(
          find.ancestor(
            of: longCustomBadge.semanticsFinder,
            matching: find.byType(Wrap),
          ),
          findsNothing,
        );
        _expectInsideViewport(
          tester,
          longCustomBadge.semanticsFinder,
          viewport,
        );
      },
    );

    testWidgets(
      'Claro desktop 1280x800: badge Vigente e status longo mantêm contraste >= 4,5:1 e layout não compacto sem overflow',
      (tester) async {
        final lightColors = TFSemanticColors.light();
        const statusVigente = DocumentStatus(
          id: 'st-vigente-desktop',
          nome: 'Vigente',
          ordem: 1,
        );
        const statusLongSemantic = DocumentStatus(
          id: 'st-longo-desktop',
          nome: 'Aprovado para Operação em Subestação Crítica de Alta Tensão',
          ordem: 2,
        );
        const statusLongCustom = DocumentStatus(
          id: 'st-custom-longo-desktop',
          nome: 'Vigente com Revisão Extraordinária Programada',
          corFundo: '#DCFCE7',
          corTexto: '#16A34A',
          ordem: 3,
        );

        final repo = _InMemoryDocumentsRepository(
          documents: [
            _buildFakeDocument(index: 1, status: statusVigente),
            _buildFakeDocument(index: 2, status: statusLongSemantic),
            _buildFakeDocument(index: 3, status: statusLongCustom),
          ],
          statuses: const [statusVigente, statusLongSemantic, statusLongCustom],
        );
        const viewport = Size(1280, 800);

        await _pumpDocumentsPage(
          tester,
          repository: repo,
          theme: TaskFlowTheme.light(),
          viewport: viewport,
        );
        expect(tester.takeException(), isNull);

        final checks = <({
          String name,
          Color expectedBg,
          Color expectedFg,
          Color? expectedBorderAccent,
        })>[
          (
            name: statusVigente.nome,
            expectedBg: lightColors.successBackground,
            expectedFg: TFPrimitiveColors.green700,
            expectedBorderAccent: lightColors.success,
          ),
          (
            name: statusLongSemantic.nome,
            expectedBg: lightColors.successBackground,
            expectedFg: TFPrimitiveColors.green700,
            expectedBorderAccent: lightColors.success,
          ),
          (
            name: statusLongCustom.nome,
            expectedBg: const Color(0xFFDCFCE7),
            expectedFg: lightColors.textPrimary,
            expectedBorderAccent: null,
          ),
        ];

        for (final check in checks) {
          final badge = _readLightStatusBadgeStyle(tester, check.name);
          expect(badge.background, check.expectedBg);
          expect(badge.foreground, check.expectedFg);
          expect(
            _wcagContrastRatio(badge.foreground, badge.background),
            greaterThanOrEqualTo(4.5),
          );
          final expectedBorderAccent = check.expectedBorderAccent;
          if (expectedBorderAccent != null) {
            expect(badge.border, isNotNull);
            expect(
              badge.border!.top.color,
              expectedBorderAccent.withValues(alpha: 0.35),
            );
          }
          expect(badge.textWidget.softWrap, isTrue);
          expect(
            find.ancestor(
              of: badge.semanticsFinder,
              matching: find.byType(Wrap),
            ),
            findsOneWidget,
          );
          _expectInsideViewport(tester, badge.semanticsFinder, viewport);
        }
      },
    );

    testWidgets(
      'Escuro e AXIA: preservam DocumentStatusBadge legado sem aplicar o badge exclusivo do Claro',
      (tester) async {
        const statusVigente = DocumentStatus(
          id: 'st-vigente-legado',
          nome: 'Vigente',
          ordem: 1,
        );

        for (final theme in [TaskFlowTheme.dark(), TaskFlowTheme.axia()]) {
          await _pumpDocumentCard(
            tester,
            document: _buildFakeDocument(
              index: 1,
              status: statusVigente,
              compactForLegacyGrid: true,
            ),
            theme: theme,
            viewport: const Size(520, 640),
            cardWidth: 480.0,
          );

          expect(tester.takeException(), isNull);
          final legacyBadge = find.byType(DocumentStatusBadge);
          final statusSemantics = _findLightStatusBadgeSemantics(
            statusVigente.nome,
          );
          expect(legacyBadge, findsOneWidget);
          expect(statusSemantics, findsOneWidget);
          expect(
            find.descendant(
              of: legacyBadge,
              matching: statusSemantics,
            ),
            findsOneWidget,
          );
        }
      },
    );
  });
}
