import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task2026/design_system/taskflow_design_system.dart';
import 'package:task2026/models/confirmacao_sap.dart';
import 'package:task2026/services/confirmacao_sap_service.dart';
import 'package:task2026/widgets/confirmacao_sap_view.dart';

class _FakeConfirmacaoSapService implements ConfirmacaoSapService {
  final List<ConfirmacaoSap> items;
  final int? totalCountOverride;

  String? lastSearch;
  Map<String, Set<String>> lastFilters = {};
  int lastPage = 0;

  _FakeConfirmacaoSapService({
    required this.items,
    this.totalCountOverride,
  });

  List<ConfirmacaoSap> _applyQuery({
    String? search,
    Map<String, dynamic>? filters,
  }) {
    final normalizedSearch = (search ?? '').trim().toLowerCase();

    return items.where((item) {
      if (normalizedSearch.isNotEmpty) {
        final fields = <String?>[
          item.confirmacao,
          item.ordem,
          item.textoBreve,
          item.textoBreveOperacao,
          item.criadoPor,
          item.tipo,
          item.operacao,
          item.centroTrabalho,
        ];
        final matchesSearch = fields.any(
          (value) => value != null && value.toLowerCase().contains(normalizedSearch),
        );
        if (!matchesSearch) return false;
      }

      if (filters != null && filters.isNotEmpty) {
        for (final entry in filters.entries) {
          final rawValues = entry.value;
          if (rawValues is Iterable && rawValues.isNotEmpty) {
            final allowed = rawValues.map((e) => e.toString()).toSet();
            final itemValue = _valueForColumn(item, entry.key);
            if (itemValue == null || !allowed.contains(itemValue)) {
              return false;
            }
          }
        }
      }

      return true;
    }).toList();
  }

  String? _valueForColumn(ConfirmacaoSap item, String column) {
    switch (column) {
      case 'tipo':
        return item.tipo;
      case 'ordem':
        return item.ordem;
      case 'operacao':
        return item.operacao;
      case 'status_usuario':
        return item.statusUsuario;
      case 'centro_trabalho':
        return item.centroTrabalho;
      default:
        return null;
    }
  }

  @override
  Future<({List<ConfirmacaoSap> itens, int total})> getPagina({
    String? search,
    Map<String, dynamic>? filters,
    int page = 0,
    int pageSize = 50,
  }) async {
    final itens = await list(
      search: search,
      filters: filters,
      page: page,
      pageSize: pageSize,
    );
    final total = await count(search: search, filters: filters);
    return (itens: itens, total: total);
  }

  @override
  Future<List<ConfirmacaoSap>> list({
    String? search,
    Map<String, dynamic>? filters,
    int page = 0,
    int pageSize = 50,
  }) async {
    lastSearch = search;
    lastPage = page;
    lastFilters = {
      if (filters != null)
        for (final entry in filters.entries)
          entry.key: entry.value is Iterable
              ? (entry.value as Iterable).map((e) => e.toString()).toSet()
              : <String>{},
    };

    final filtered = _applyQuery(search: search, filters: filters);
    final start = page * pageSize;
    if (start >= filtered.length) return const [];
    final end =
        start + pageSize > filtered.length ? filtered.length : start + pageSize;
    return filtered.sublist(start, end);
  }

  @override
  Future<int> count({
    String? search,
    Map<String, dynamic>? filters,
  }) async {
    if (totalCountOverride != null) return totalCountOverride!;
    return _applyQuery(search: search, filters: filters).length;
  }

  @override
  Future<List<String>> getDistinctValues(String column) async {
    final values = items
        .map((item) => _valueForColumn(item, column))
        .whereType<String>()
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return values;
  }
}

List<ConfirmacaoSap> _buildFakeConfirmacoes() {
  return [
    ConfirmacaoSap(
      confirmacao: '90000101',
      tipo: 'PM01',
      ordem: '40001234',
      operacao: '0010',
      textoBreve: 'Inspeção preventiva bomba principal de recalque',
      textoBreveOperacao:
          'Substituir selo mecânico, alinhar acoplamento e validar vibração nominal',
      statusUsuario: 'ABER',
      statusSistema: 'LIB IMPR',
      restricaoInicio: DateTime(2026, 3, 10),
      resHorIn: '08:00',
      fimRestricao: DateTime(2026, 3, 12),
      resHoraF: '17:00',
      centroTrabalho: 'MEC-01',
      criadoPor: 'OPERADOR.FICT',
      trabalhoReal: 4.5,
      dataConfirmacao: DateTime(2026, 3, 11),
    ),
    ConfirmacaoSap(
      confirmacao: '90000102',
      tipo: 'PM02',
      ordem: '40005678',
      operacao: '0020',
      textoBreve: 'Revisão elétrica painel auxiliar',
      textoBreveOperacao: 'Reapertar bornes de potência e medir isolação',
      statusUsuario: 'EXEC',
      statusSistema: 'LIB',
      restricaoInicio: DateTime(2026, 3, 15),
      resHorIn: '09:30',
      fimRestricao: DateTime(2026, 3, 16),
      resHoraF: '16:30',
      centroTrabalho: 'ELE-02',
      criadoPor: 'TECNICO.FICT',
      trabalhoReal: 2.25,
      dataConfirmacao: DateTime(2026, 3, 15),
    ),
  ];
}

Future<void> _pumpSapView(
  WidgetTester tester, {
  required ConfirmacaoSapService service,
  required Size size,
  double textScale = 1.0,
  ThemeData? theme,
  Function(ConfirmacaoSap?)? onSelect,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? TaskFlowTheme.light(),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        );
      },
      home: Scaffold(
        body: ConfirmacaoSapView(
          key: ValueKey(
            '${theme.hashCode}-${size.width}x${size.height}@$textScale',
          ),
          service: service,
          onSelect: onSelect,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  const expectedColumns = <String>[
    'Confirmação',
    'Tipo',
    'Ordem',
    'Operação',
    'Texto Breve',
    'Texto Breve Op.',
    'Status Usuário',
    'Status Sistema',
    'Restri. Iníc.',
    'Hora In.',
    'Fim Restri.',
    'Hora F.',
    'Centro Trab.',
    'Criado Por',
    'Trab. Real',
    'Data Conf.',
  ];

  group('ConfirmacaoSapView - Tema Claro (UI-HORAS-003.02)', () {
    testWidgets(
      'desktop mantém densidade operacional, tokens TFDS, ordem das colunas e valores fictícios',
      (tester) async {
        final colors = TFSemanticColors.light();
        final service = _FakeConfirmacaoSapService(
          items: _buildFakeConfirmacoes(),
        );

        await _pumpSapView(
          tester,
          service: service,
          size: const Size(1280, 800),
        );

        final dataTable = tester.widget<DataTable>(find.byType(DataTable));
        expect(dataTable.headingRowHeight, 40.0);
        expect(dataTable.dataRowMinHeight, 40.0);
        expect(dataTable.dataRowMaxHeight, double.infinity);
        expect(dataTable.columnSpacing, 24.0);
        expect(
          dataTable.headingRowColor?.resolve(<WidgetState>{}),
          colors.surfaceSecondary,
        );
        expect(
          dataTable.dataRowColor?.resolve(<WidgetState>{WidgetState.selected}),
          colors.selected,
        );
        expect(
          dataTable.dataRowColor?.resolve(<WidgetState>{WidgetState.focused}),
          colors.focus,
        );
        expect(
          dataTable.dataRowColor?.resolve(<WidgetState>{WidgetState.hovered}),
          colors.hover,
        );

        final columnLabels = dataTable.columns
            .map((column) => (column.label as Text).data)
            .toList();
        expect(columnLabels, expectedColumns);

        final rowConfirmacoes = dataTable.rows
            .map((row) => (row.cells.first.child as Text).data)
            .toList();
        expect(rowConfirmacoes, const ['90000101', '90000102']);

        expect(find.text('90000101'), findsOneWidget);
        expect(find.text('40001234'), findsOneWidget);
        expect(find.text('10/03/2026'), findsOneWidget);
        expect(find.text('12/03/2026'), findsOneWidget);
        expect(find.text('11/03/2026'), findsOneWidget);
        expect(find.text('4.50'), findsOneWidget);
        expect(
          find.text(
            'Substituir selo mecânico, alinhar acoplamento e validar vibração nominal',
          ),
          findsOneWidget,
        );

        final scrollbars =
            tester.widgetList<Scrollbar>(find.byType(Scrollbar)).toList();
        expect(scrollbars.length, greaterThanOrEqualTo(2));
        expect(
          scrollbars.every((scrollbar) => scrollbar.thumbVisibility == true),
          isTrue,
        );

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'preserva ação de selecionar, troca de seleção e retorno nulo em onSelect',
      (tester) async {
        final service = _FakeConfirmacaoSapService(
          items: _buildFakeConfirmacoes(),
        );
        final selectedHistory = <ConfirmacaoSap?>[];

        await _pumpSapView(
          tester,
          service: service,
          size: const Size(1280, 800),
          onSelect: selectedHistory.add,
        );

        await tester.tap(find.text('90000101'));
        await tester.pumpAndSettle();

        expect(selectedHistory, hasLength(1));
        expect(selectedHistory.last?.confirmacao, '90000101');
        expect(selectedHistory.last?.ordem, '40001234');
        expect(selectedHistory.last?.trabalhoReal, 4.5);

        var dataTable = tester.widget<DataTable>(find.byType(DataTable));
        expect(dataTable.rows[0].selected, isTrue);
        expect(dataTable.rows[1].selected, isFalse);

        await tester.tap(find.text('90000102'));
        await tester.pumpAndSettle();

        expect(selectedHistory, hasLength(2));
        expect(selectedHistory.last?.confirmacao, '90000102');

        dataTable = tester.widget<DataTable>(find.byType(DataTable));
        expect(dataTable.rows[0].selected, isFalse);
        expect(dataTable.rows[1].selected, isTrue);

        await tester.tap(find.text('90000102'));
        await tester.pumpAndSettle();

        expect(selectedHistory, hasLength(3));
        expect(selectedHistory.last, isNull);

        dataTable = tester.widget<DataTable>(find.byType(DataTable));
        expect(dataTable.rows[0].selected, isFalse);
        expect(dataTable.rows[1].selected, isFalse);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'exibe estado vazio no Tema Claro sem overflow em desktop e 360px a 1,6x',
      (tester) async {
        final emptyService = _FakeConfirmacaoSapService(items: const []);

        await _pumpSapView(
          tester,
          service: emptyService,
          size: const Size(1280, 800),
        );

        expect(find.byType(TFEmptyState), findsOneWidget);
        expect(find.text('Nenhum dado SAP encontrado'), findsOneWidget);
        expect(
          find.text(
            'Não foram encontrados registros para os filtros selecionados.',
          ),
          findsOneWidget,
        );
        expect(find.byType(DataTable), findsNothing);
        expect(tester.takeException(), isNull);

        await _pumpSapView(
          tester,
          service: emptyService,
          size: const Size(360, 800),
          textScale: 1.6,
        );

        expect(find.byType(TFEmptyState), findsOneWidget);
        expect(find.text('Nenhum dado SAP encontrado'), findsOneWidget);
        expect(find.byType(DataTable), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '360px a 1,6x preserva colunas, deslocamento horizontal, foco, texto de operação, paginação e seleção',
      (tester) async {
        final colors = TFSemanticColors.light();
        const longOperationText =
            'Substituir selo mecânico, alinhar acoplamento e validar vibração nominal';
        final service = _FakeConfirmacaoSapService(
          items: _buildFakeConfirmacoes(),
          totalCountOverride: 120,
        );
        final selectedHistory = <ConfirmacaoSap?>[];

        await _pumpSapView(
          tester,
          service: service,
          size: const Size(360, 800),
          textScale: 1.6,
          onSelect: selectedHistory.add,
        );

        final dataTable = tester.widget<DataTable>(find.byType(DataTable));
        expect(dataTable.columnSpacing, 16.0);
        expect(dataTable.dataRowMinHeight, greaterThanOrEqualTo(48.0));
        expect(dataTable.dataRowMaxHeight, double.infinity);

        final columnLabels = dataTable.columns
            .map((column) => (column.label as Text).data)
            .toList();
        expect(columnLabels, expectedColumns);

        expect(find.text('Página 1 de 3 (120 itens)'), findsOneWidget);

        // Verifica foco via teclado e token TFDS de foco nos filtros
        final filterBarFinder = find.ancestor(
          of: find.text('Centro Trabalho'),
          matching: find.byType(SingleChildScrollView),
        );
        final tipoFilterInkWell = tester.widget<InkWell>(
          find.ancestor(
            of: find.descendant(
              of: filterBarFinder,
              matching: find.text('Tipo'),
            ),
            matching: find.byType(InkWell),
          ),
        );
        expect(tipoFilterInkWell.focusColor, colors.focus);
        expect(tipoFilterInkWell.hoverColor, colors.hover);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(FocusManager.instance.primaryFocus, isNotNull);

        // Verifica deslocamento horizontal e leitura do texto de operação dentro de 360px
        final horizontalScrollFinder = find.ancestor(
          of: find.byType(DataTable),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is SingleChildScrollView &&
                widget.scrollDirection == Axis.horizontal,
          ),
        );
        final horizontalScroll =
            tester.widget<SingleChildScrollView>(horizontalScrollFinder);
        expect(horizontalScroll.controller, isNotNull);
        expect(
          horizontalScroll.controller!.position.maxScrollExtent,
          greaterThan(0),
        );

        final operationTextFinder = find.text(longOperationText);
        await tester.ensureVisible(operationTextFinder);
        await tester.pumpAndSettle();

        expect(horizontalScroll.controller!.offset, greaterThan(0));
        final opRect = tester.getRect(operationTextFinder);
        expect(opRect.width, lessThanOrEqualTo(240.0));
        expect(opRect.left, greaterThanOrEqualTo(0));
        expect(opRect.right, lessThanOrEqualTo(360.0));

        // Seleciona e desmarca tocando na linha já deslocada horizontalmente
        await tester.tap(operationTextFinder);
        await tester.pumpAndSettle();
        expect(selectedHistory, hasLength(1));
        expect(selectedHistory.last?.confirmacao, '90000101');

        await tester.tap(operationTextFinder);
        await tester.pumpAndSettle();
        expect(selectedHistory, hasLength(2));
        expect(selectedHistory.last, isNull);

        // Abre e aplica filtro real em 360px a 1,6x sem overflow (OverflowBar responsivo)
        await tester.tap(
          find.descendant(of: filterBarFinder, matching: find.text('Tipo')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Filtrar Tipo'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.byType(OverflowBar),
          ),
          findsOneWidget,
        );

        await tester.tap(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text('PM02'),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text('Aplicar'),
          ),
        );
        await tester.pumpAndSettle();

        expect(service.lastFilters['tipo'], const {'PM02'});
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '390px a 1,6x preserva filtros, busca, ordem e retorno onSelect',
      (tester) async {
        final service = _FakeConfirmacaoSapService(
          items: _buildFakeConfirmacoes(),
        );
        final selectedHistory = <ConfirmacaoSap?>[];

        await _pumpSapView(
          tester,
          service: service,
          size: const Size(390, 844),
          textScale: 1.6,
          onSelect: selectedHistory.add,
        );

        final filterBarFinder = find.ancestor(
          of: find.text('Centro Trabalho'),
          matching: find.byType(SingleChildScrollView),
        );
        final tableFinder = find.byType(DataTable);

        expect(
          find.descendant(of: filterBarFinder, matching: find.text('Tipo')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: filterBarFinder, matching: find.text('Ordem')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: filterBarFinder, matching: find.text('Operação')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: filterBarFinder,
            matching: find.text('Status Usuário'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: filterBarFinder,
            matching: find.text('Centro Trabalho'),
          ),
          findsOneWidget,
        );

        // Busca e limpeza preservando ordem
        await tester.enterText(find.byType(TextField), '90000102');
        await tester.pumpAndSettle();
        expect(service.lastSearch, '90000102');
        expect(
          find.descendant(of: tableFinder, matching: find.text('90000102')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: tableFinder, matching: find.text('90000101')),
          findsNothing,
        );

        await tester.tap(find.byTooltip('Limpar busca'));
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: tableFinder, matching: find.text('90000101')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: tableFinder, matching: find.text('90000102')),
          findsOneWidget,
        );

        // Filtro multi-select por Tipo -> PM02
        await tester.tap(
          find.descendant(of: filterBarFinder, matching: find.text('Tipo')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Filtrar Tipo'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text('Pesquisar tipo...'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.byType(OverflowBar),
          ),
          findsOneWidget,
        );

        await tester.tap(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text('PM02'),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text('Aplicar'),
          ),
        );
        await tester.pumpAndSettle();

        expect(service.lastFilters['tipo'], const {'PM02'});
        expect(
          find.descendant(of: filterBarFinder, matching: find.text('PM02')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: tableFinder, matching: find.text('90000102')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: tableFinder, matching: find.text('90000101')),
          findsNothing,
        );

        await tester.tap(
          find.descendant(of: tableFinder, matching: find.text('90000102')),
        );
        await tester.pumpAndSettle();
        expect(selectedHistory, hasLength(1));
        expect(selectedHistory.last?.confirmacao, '90000102');

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '360px a 2,0x abre filtro no Claro sem reduzir fonte, empilha ações via OverflowBar e aplica seleção',
      (tester) async {
        final service = _FakeConfirmacaoSapService(
          items: _buildFakeConfirmacoes(),
        );

        await _pumpSapView(
          tester,
          service: service,
          size: const Size(360, 800),
          textScale: 2.0,
        );

        final filterBarFinder = find.ancestor(
          of: find.text('Centro Trabalho'),
          matching: find.byType(SingleChildScrollView),
        );

        await tester.tap(
          find.descendant(of: filterBarFinder, matching: find.text('Tipo')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Filtrar Tipo'), findsOneWidget);

        final dialogFinder = find.byType(Dialog);
        expect(
          find.descendant(of: dialogFinder, matching: find.byType(OverflowBar)),
          findsOneWidget,
        );

        final cancelarFinder = find.descendant(
          of: dialogFinder,
          matching: find.text('Cancelar'),
        );
        final aplicarFinder = find.descendant(
          of: dialogFinder,
          matching: find.text('Aplicar'),
        );

        // OverflowBar empilha verticalmente preservando o tamanho de texto pedido pelo usuário
        expect(
          tester.getTopLeft(aplicarFinder).dy,
          greaterThan(tester.getTopLeft(cancelarFinder).dy),
        );
        final dialogContext = tester.element(aplicarFinder);
        expect(MediaQuery.textScalerOf(dialogContext).scale(1.0), 2.0);
        expect(
          Theme.of(dialogContext).textTheme.labelLarge?.fontSize,
          TFTypography.regular().labelLarge.fontSize,
        );

        await tester.tap(
          find.descendant(of: dialogFinder, matching: find.text('PM02')),
        );
        await tester.pumpAndSettle();

        await tester.tap(aplicarFinder);
        await tester.pumpAndSettle();

        expect(service.lastFilters['tipo'], const {'PM02'});
        expect(
          find.descendant(
            of: find.byType(DataTable),
            matching: find.text('90000102'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(DataTable),
            matching: find.text('90000101'),
          ),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'tema Escuro preserva desenho e interações anteriores sem alterações do Claro',
      (tester) async {
        final darkColors = TFSemanticColors.dark();
        final service = _FakeConfirmacaoSapService(
          items: _buildFakeConfirmacoes(),
          totalCountOverride: 120,
        );
        final selectedHistory = <ConfirmacaoSap?>[];

        await _pumpSapView(
          tester,
          service: service,
          theme: TaskFlowTheme.dark(),
          size: const Size(1280, 800),
          onSelect: selectedHistory.add,
        );

        final dataTable = tester.widget<DataTable>(find.byType(DataTable));
        expect(dataTable.headingRowHeight, isNull);
        expect(dataTable.dataRowMinHeight, isNull);
        expect(dataTable.dataRowMaxHeight, isNull);
        expect(dataTable.columnSpacing, 24.0);
        expect(dataTable.dataRowColor, isNull);
        expect(
          dataTable.headingRowColor?.resolve(<WidgetState>{}),
          darkColors.surfaceSecondary,
        );
        expect(dataTable.rows.first.cells[5].child, isA<Text>());
        expect(find.byType(Scrollbar), findsNothing);

        final columnLabels = dataTable.columns
            .map((column) => (column.label as Text).data)
            .toList();
        expect(columnLabels, expectedColumns);

        final filterBarFinder = find.ancestor(
          of: find.text('Centro Trabalho'),
          matching: find.byType(SingleChildScrollView),
        );
        expect(
          find.descendant(of: filterBarFinder, matching: find.byType(InkWell)),
          findsNothing,
        );

        final searchField = tester.widget<TextField>(find.byType(TextField));
        expect(searchField.decoration?.hintStyle?.color, darkColors.textMuted);
        final focusedBorder =
            searchField.decoration?.focusedBorder as OutlineInputBorder?;
        expect(focusedBorder?.borderSide.width, 1.5);

        expect(find.text('Página 1 de 3 (120 itens)'), findsOneWidget);

        await tester.tap(find.text('90000101'));
        await tester.pumpAndSettle();
        expect(selectedHistory.last?.confirmacao, '90000101');

        await tester.tap(find.text('90000101'));
        await tester.pumpAndSettle();
        expect(selectedHistory.last, isNull);

        await tester.tap(
          find.descendant(of: filterBarFinder, matching: find.text('Tipo')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Filtrar Tipo'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text('Pesquisar empregado...'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.byType(OverflowBar),
          ),
          findsNothing,
        );
        await tester.tap(
          find.descendant(of: find.byType(Dialog), matching: find.text('PM02')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text('Aplicar'),
          ),
        );
        await tester.pumpAndSettle();
        expect(service.lastFilters['tipo'], const {'PM02'});
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'tema AXIA preserva desenho e interações anteriores mesmo com Brightness.light',
      (tester) async {
        final axiaColors = TFSemanticColors.axia();
        final service = _FakeConfirmacaoSapService(
          items: _buildFakeConfirmacoes(),
          totalCountOverride: 120,
        );
        final selectedHistory = <ConfirmacaoSap?>[];

        await _pumpSapView(
          tester,
          service: service,
          theme: TaskFlowTheme.axia(),
          size: const Size(1280, 800),
          onSelect: selectedHistory.add,
        );

        final dataTable = tester.widget<DataTable>(find.byType(DataTable));
        expect(dataTable.headingRowHeight, isNull);
        expect(dataTable.dataRowMinHeight, isNull);
        expect(dataTable.dataRowMaxHeight, isNull);
        expect(dataTable.columnSpacing, 24.0);
        expect(dataTable.dataRowColor, isNull);
        expect(
          dataTable.headingRowColor?.resolve(<WidgetState>{}),
          axiaColors.surfaceSecondary,
        );
        expect(dataTable.rows.first.cells[5].child, isA<Text>());
        expect(find.byType(Scrollbar), findsNothing);

        final columnLabels = dataTable.columns
            .map((column) => (column.label as Text).data)
            .toList();
        expect(columnLabels, expectedColumns);

        final filterBarFinder = find.ancestor(
          of: find.text('Centro Trabalho'),
          matching: find.byType(SingleChildScrollView),
        );
        expect(
          find.descendant(of: filterBarFinder, matching: find.byType(InkWell)),
          findsNothing,
        );

        final searchField = tester.widget<TextField>(find.byType(TextField));
        expect(searchField.decoration?.hintStyle?.color, axiaColors.textMuted);
        final focusedBorder =
            searchField.decoration?.focusedBorder as OutlineInputBorder?;
        expect(focusedBorder?.borderSide.width, 1.5);

        expect(find.text('Página 1 de 3 (120 itens)'), findsOneWidget);

        await tester.tap(find.text('90000102'));
        await tester.pumpAndSettle();
        expect(selectedHistory.last?.confirmacao, '90000102');

        await tester.tap(
          find.descendant(of: filterBarFinder, matching: find.text('Tipo')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Filtrar Tipo'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text('Pesquisar empregado...'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.byType(OverflowBar),
          ),
          findsNothing,
        );
        await tester.tap(
          find.descendant(of: find.byType(Dialog), matching: find.text('PM01')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text('Aplicar'),
          ),
        );
        await tester.pumpAndSettle();
        expect(service.lastFilters['tipo'], const {'PM01'});
        expect(tester.takeException(), isNull);
      },
    );
  });
}
