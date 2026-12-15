import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../models/confirmacao_sap.dart';
import '../services/confirmacao_sap_service.dart';
import '../services/sap_robo_sync_service.dart';
import '../design_system/taskflow_design_system.dart';
import 'package:intl/intl.dart';
import 'common/sap_robo_sync_badge.dart';
import 'multi_select_filter_dialog.dart';

class ConfirmacaoSapView extends StatefulWidget {
  final Function(ConfirmacaoSap?)? onSelect;
  final ConfirmacaoSapService? service;
  final bool showRoboSyncBadge;

  const ConfirmacaoSapView({
    super.key,
    this.onSelect,
    this.service,
    this.showRoboSyncBadge = true,
  });

  @override
  State<ConfirmacaoSapView> createState() => _ConfirmacaoSapViewState();
}

class _ConfirmacaoSapViewState extends State<ConfirmacaoSapView> {
  static const List<String> _columnLabels = <String>[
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

  static const int _textoBreveColumnIndex = 4;
  static const int _textoBreveOperacaoColumnIndex = 5;

  ConfirmacaoSapService? _defaultService;
  ConfirmacaoSapService get _service =>
      widget.service ?? (_defaultService ??= ConfirmacaoSapService());

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _verticalScrollController = ScrollController();
  final ScrollController _horizontalScrollController = ScrollController();

  List<ConfirmacaoSap> _confirmacoes = [];
  bool _isLoading = true;
  String? _erroConsulta;
  int _currentPage = 0;
  int _totalCount = 0;
  final int _pageSize = 50;
  String? _selectedId;
  int _loadRequestId = 0;
  Timer? _esperaBusca;

  // Filtros (Multi-select)
  final Map<String, Set<String>> _filters = {
    'tipo': {},
    'ordem': {},
    'operacao': {},
    'status_usuario': {},
    'centro_trabalho': {},
  };

  final _opcoesPorFiltro = <String, Future<List<String>>>{};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _loadRequestId++;
    _esperaBusca?.cancel();
    _searchController.dispose();
    _verticalScrollController.dispose();
    _horizontalScrollController.dispose();
    super.dispose();
  }

  bool _isClaroTheme(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) return false;
    final colors = context.tfColors;
    return colors.primary != TFPrimitiveColors.axiaBlue &&
        colors.background != TFPrimitiveColors.axiaOffWhite;
  }

  Future<List<String>> _opcoesDoFiltro(String key) =>
      _opcoesPorFiltro.putIfAbsent(key, () => _service.getDistinctValues(key));

  bool _isCurrentRequest(int requestId) =>
      mounted && requestId == _loadRequestId;

  Map<String, Set<String>> _snapshotFilters() {
    return Map<String, Set<String>>.unmodifiable({
      for (final entry in _filters.entries)
        entry.key: Set<String>.unmodifiable(entry.value),
    });
  }

  Future<void> _loadData({bool manterPaginacao = false}) async {
    _esperaBusca?.cancel();
    _esperaBusca = null;
    final requestId = ++_loadRequestId;
    final search = _searchController.text;
    final page = _currentPage;
    final filters = _snapshotFilters();

    if (mounted) {
      setState(() {
        _isLoading = true;
        _erroConsulta = null;
        if (!manterPaginacao) _totalCount = 0;
      });
    }
    try {
      final pagina = await _service.getPagina(
        search: search,
        filters: filters,
        page: page,
        pageSize: _pageSize,
      );

      if (!_isCurrentRequest(requestId)) return;

      setState(() {
        _confirmacoes = pagina.itens;
        _totalCount = pagina.total;
        _currentPage = page;
        _isLoading = false;
      });
    } catch (e, stack) {
      if (!_isCurrentRequest(requestId)) return;
      if (kDebugMode) {
        debugPrint('❌ [SAP DEBUG] Erro ao carregar dados SAP: $e');
        debugPrint(stack.toString());
      }
      setState(() {
        _isLoading = false;
        _confirmacoes = [];
        _totalCount = 0;
        _selectedId = null;
        _erroConsulta = e is PostgrestException && e.code == '57014'
            ? 'A consulta demorou mais do que o permitido. Tente novamente ou refine os filtros.'
            : 'O SAP não retornou os dados desta consulta.';
      });
    }
  }

  void _clearSearch() {
    _searchController.clear();
    _currentPage = 0;
    _loadData();
  }

  void _refreshData() {
    _opcoesPorFiltro.clear();
    _currentPage = 0;
    _loadData();
  }

  void _onSearchChanged(String _) {
    _esperaBusca?.cancel();
    _loadRequestId++;
    setState(() {
      _currentPage = 0;
      _totalCount = 0;
      _isLoading = true;
      _erroConsulta = null;
    });
    _esperaBusca = Timer(const Duration(milliseconds: 300), _loadData);
  }

  void _onSearchSubmitted(String _) {
    _currentPage = 0;
    _loadData();
  }

  void _goToPreviousPage() {
    if (_currentPage <= 0) return;
    setState(() => _currentPage--);
    _loadData(manterPaginacao: true);
  }

  void _goToNextPage() {
    final totalPages = (_totalCount / _pageSize).ceil();
    if (_currentPage >= totalPages - 1) return;
    setState(() => _currentPage++);
    _loadData(manterPaginacao: true);
  }

  void _handleRowSelection(ConfirmacaoSap item, bool? selected) {
    setState(() {
      if (selected == true) {
        _selectedId = item.confirmacao;
        widget.onSelect?.call(item);
      } else {
        _selectedId = null;
        widget.onSelect?.call(null);
      }
    });
  }

  List<String> _formatRowValues(ConfirmacaoSap item) {
    final dateFormat = DateFormat('dd/MM/yyyy');
    return <String>[
      item.confirmacao,
      item.tipo ?? '',
      item.ordem ?? '',
      item.operacao ?? '',
      item.textoBreve ?? '',
      item.textoBreveOperacao ?? '',
      item.statusUsuario ?? '',
      item.statusSistema ?? '',
      item.restricaoInicio != null ? dateFormat.format(item.restricaoInicio!) : '',
      item.resHorIn ?? '',
      item.fimRestricao != null ? dateFormat.format(item.fimRestricao!) : '',
      item.resHoraF ?? '',
      item.centroTrabalho ?? '',
      item.criadoPor ?? '',
      item.trabalhoReal?.toStringAsFixed(2) ?? '0.00',
      item.dataConfirmacao != null ? dateFormat.format(item.dataConfirmacao!) : '',
    ];
  }

  List<DataColumn> _buildDataColumns(TextStyle headingStyle) {
    return _columnLabels
        .map((label) => DataColumn(label: Text(label, style: headingStyle)))
        .toList();
  }

  List<DataRow> _buildDataRows({
    required bool isClaro,
    required TextStyle cellStyle,
    required TFSemanticColors colors,
    double? textColumnMaxWidth,
    double? textVerticalPadding,
  }) {
    return _confirmacoes.map((item) {
      final isSelected = _selectedId == item.confirmacao;
      final values = _formatRowValues(item);

      return DataRow(
        selected: isSelected,
        onSelectChanged: (selected) => _handleRowSelection(item, selected),
        cells: List<DataCell>.generate(values.length, (index) {
          final value = values[index];
          if (isClaro && index == 0 && isSelected) {
            return DataCell(
              Text(
                value,
                style: cellStyle.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            );
          }
          if (isClaro &&
              (index == _textoBreveColumnIndex ||
                  index == _textoBreveOperacaoColumnIndex)) {
            return DataCell(
              _buildOperationTextCell(
                value,
                cellStyle,
                maxWidth: textColumnMaxWidth!,
                verticalPadding: textVerticalPadding!,
              ),
            );
          }
          return DataCell(Text(value, style: cellStyle));
        }),
      );
    }).toList();
  }

  Widget _buildOperationTextCell(
    String value,
    TextStyle style, {
    required double maxWidth,
    required double verticalPadding,
  }) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: verticalPadding),
        child: Text(
          value,
          style: style,
          softWrap: true,
        ),
      ),
    );
  }

  String _filterDisplayValue(String key) {
    final selectedCount = _filters[key]?.length ?? 0;
    if (selectedCount == 0) return 'Todos';
    if (selectedCount == 1) return _filters[key]!.first;
    return '$selectedCount selecionados';
  }

  String _claroFilterSearchHint(String key, String label) {
    switch (key) {
      case 'tipo':
        return 'Pesquisar tipo...';
      case 'ordem':
        return 'Pesquisar ordem...';
      case 'operacao':
        return 'Pesquisar operação...';
      case 'status_usuario':
        return 'Pesquisar status usuário...';
      case 'centro_trabalho':
        return 'Pesquisar centro trabalho...';
      default:
        return 'Pesquisar ${label.toLowerCase()}...';
    }
  }

  Future<void> _openFilterDialog(
    String label,
    String key, {
    required bool isClaro,
  }) async {
    var opcoes = _opcoesDoFiltro(key);
    final selecionados = Set<String>.from(_filters[key]!);
    final result = await showDialog<Set<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, atualizar) => FutureBuilder<List<String>>(
          future: opcoes,
          builder: (context, snapshot) {
            final carregando = snapshot.connectionState != ConnectionState.done;
            if (carregando || snapshot.hasError) {
              return AlertDialog(
                scrollable: true,
                title: Text('Filtrar $label'),
                content: carregando
                    ? const TFLoading(message: 'Carregando opções...')
                    : const Text('Não foi possível carregar as opções do filtro.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancelar'),
                  ),
                  if (!carregando)
                    OutlinedButton(
                      onPressed: () => atualizar(() {
                        _opcoesPorFiltro.remove(key);
                        opcoes = _opcoesDoFiltro(key);
                      }),
                      child: const Text('Tentar novamente'),
                    ),
                ],
              );
            }

            final valores = {...snapshot.requireData, ...selecionados}.toList()
              ..sort();
            return MultiSelectFilterDialog(
              title: 'Filtrar $label',
              options: valores,
              selectedValues: selecionados,
              onSelectionChanged: (_) {},
              searchHint: isClaro ? _claroFilterSearchHint(key, label) : null,
              responsiveActions: isClaro,
            );
          },
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _filters[key] = Set<String>.from(result);
        _currentPage = 0;
      });
      _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final isClaro = _isClaroTheme(context);
    final erroConsulta = _erroConsulta;

    return Container(
      color: colors.background,
      child: Column(
        children: [
          _buildFilterBar(isClaro: isClaro),
          _buildSearchBar(isClaro: isClaro),
          if (widget.showRoboSyncBadge)
            Align(
              alignment: Alignment.centerLeft,
              child: SapRoboSyncBadge(
                tabela: SapRoboTabela.confirmacoes,
                refreshTrigger: _loadRequestId,
                outerPadding: EdgeInsets.symmetric(
                  horizontal: isClaro ? 16 : 16,
                  vertical: 2,
                ),
              ),
            ),
          Expanded(
            child: _isLoading
                ? const Center(child: TFLoading(message: 'Carregando dados SAP...'))
                : erroConsulta != null
                    ? Center(
                        child: TFEmptyState(
                          icon: Icons.error_outline,
                          title: 'Não foi possível carregar os dados SAP',
                          description: erroConsulta,
                          action: OutlinedButton(
                            onPressed: _loadData,
                            child: const Text('Tentar novamente'),
                          ),
                        ),
                      )
                    : _confirmacoes.isEmpty
                    ? const Center(
                        child: TFEmptyState(
                          icon: Icons.table_rows_outlined,
                          title: 'Nenhum dado SAP encontrado',
                          description: 'Não foram encontrados registros para os filtros selecionados.',
                        ),
                      )
                    : isClaro
                        ? _buildClaroTable()
                        : _buildLegacyTable(),
          ),
          if (erroConsulta == null)
            _buildPagination(isClaro: isClaro),
        ],
      ),
    );
  }

  Widget _buildSearchBar({required bool isClaro}) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final borders = context.tfBorders;

    if (!isClaro) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                style: typography.bodyMedium.copyWith(color: colors.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Buscar por confirmação, ordem, tipo, texto, operador...',
                  hintStyle: typography.bodyMedium.copyWith(color: colors.textMuted),
                  prefixIcon: Icon(Icons.search, color: colors.textSecondary),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.clear, color: colors.textSecondary),
                          onPressed: _clearSearch,
                        )
                      : null,
                  filled: true,
                  fillColor: colors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: colors.borderSubtle),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: colors.borderSubtle),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: colors.borderFocus, width: 1.5),
                  ),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                ),
                onChanged: _onSearchChanged,
                onSubmitted: _onSearchSubmitted,
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: Icon(Icons.refresh, color: colors.textSecondary),
              onPressed: _refreshData,
              tooltip: 'Atualizar',
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.lg,
        vertical: spacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              style: typography.bodyMedium.copyWith(color: colors.textPrimary),
              decoration: InputDecoration(
                hintText: 'Buscar por confirmação, ordem, tipo, texto, operador...',
                hintStyle: typography.bodyMedium.copyWith(color: colors.textSecondary),
                prefixIcon: Icon(Icons.search, color: colors.textSecondary),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        focusColor: colors.focus,
                        hoverColor: colors.hover,
                        tooltip: 'Limpar busca',
                        icon: Icon(Icons.clear, color: colors.textSecondary),
                        onPressed: _clearSearch,
                      )
                    : null,
                filled: true,
                fillColor: colors.surface,
                border: OutlineInputBorder(
                  borderRadius: radius.borderSm,
                  borderSide: borders.sideSubtle(colors.borderDefault),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: radius.borderSm,
                  borderSide: borders.sideSubtle(colors.borderDefault),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: radius.borderSm,
                  borderSide: borders.sideFocus(colors.borderFocus),
                ),
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  vertical: spacing.sm + spacing.xxs,
                  horizontal: spacing.md,
                ),
              ),
              onChanged: _onSearchChanged,
              onSubmitted: _onSearchSubmitted,
            ),
          ),
          SizedBox(width: spacing.sm),
          IconButton(
            focusColor: colors.focus,
            hoverColor: colors.hover,
            icon: Icon(Icons.refresh, color: colors.textSecondary),
            onPressed: _refreshData,
            tooltip: 'Atualizar',
          ),
        ],
      ),
    );
  }

  Widget _buildLegacyTable() {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final headingStyle = typography.labelMedium.copyWith(
      fontWeight: FontWeight.bold,
      color: colors.textPrimary,
    );
    final cellStyle = typography.bodySmall.copyWith(
      color: colors.textPrimary,
    );

    return Container(
      color: colors.surface,
      child: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            horizontalMargin: 12,
            columnSpacing: 24,
            headingRowColor: WidgetStateProperty.all(colors.surfaceSecondary),
            columns: _buildDataColumns(headingStyle),
            rows: _buildDataRows(
              isClaro: false,
              cellStyle: cellStyle,
              colors: colors,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildClaroTable() {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final borders = context.tfBorders;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompactViewport = constraints.maxWidth < TFBreakpoints.sm;
        final headingRowHeight = math.max(
          isCompactViewport ? 44.0 : 40.0,
          36.0 * textScale,
        );
        final dataRowMinHeight = math.max(
          isCompactViewport ? 48.0 : 40.0,
          (isCompactViewport ? 36.0 : 34.0) * textScale,
        );
        final textColumnMaxWidth = isCompactViewport
            ? (constraints.maxWidth - 120.0).clamp(180.0, 240.0).toDouble()
            : 280.0;
        final columnSpacing = isCompactViewport ? spacing.lg : spacing.xxl;
        final checkboxMargin = isCompactViewport ? spacing.sm : spacing.md;

        final headingStyle = typography.labelMedium.copyWith(
          fontWeight: FontWeight.w700,
          color: colors.textPrimary,
        );
        final cellStyle = typography.bodySmall.copyWith(
          color: colors.textPrimary,
        );

        return DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              top: borders.sideSubtle(colors.borderSubtle),
              bottom: borders.sideSubtle(colors.borderSubtle),
            ),
          ),
          child: Material(
            color: colors.surface,
            child: Theme(
              data: Theme.of(context).copyWith(
                focusColor: colors.focus,
                hoverColor: colors.hover,
                checkboxTheme: CheckboxThemeData(
                  fillColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.selected)) {
                      return colors.primary;
                    }
                    return Colors.transparent;
                  }),
                  checkColor: WidgetStateProperty.all(
                    colors.primaryForeground,
                  ),
                  side: borders.sideDefault(colors.borderStrong),
                  overlayColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.focused)) {
                      return colors.focus;
                    }
                    if (states.contains(WidgetState.hovered)) {
                      return colors.hover;
                    }
                    return null;
                  }),
                ),
              ),
              child: Scrollbar(
                controller: _horizontalScrollController,
                thumbVisibility: true,
                interactive: true,
                notificationPredicate: (notification) =>
                    notification.metrics.axis == Axis.horizontal,
                child: Scrollbar(
                  controller: _verticalScrollController,
                  thumbVisibility: true,
                  interactive: true,
                  notificationPredicate: (notification) =>
                      notification.metrics.axis == Axis.vertical,
                  child: SingleChildScrollView(
                    controller: _verticalScrollController,
                    scrollDirection: Axis.vertical,
                    padding: EdgeInsets.only(bottom: spacing.md),
                    child: SingleChildScrollView(
                      controller: _horizontalScrollController,
                      scrollDirection: Axis.horizontal,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: constraints.maxWidth,
                        ),
                        child: DataTable(
                          horizontalMargin: spacing.md,
                          columnSpacing: columnSpacing,
                          checkboxHorizontalMargin: checkboxMargin,
                          headingRowHeight: headingRowHeight,
                          dataRowMinHeight: dataRowMinHeight,
                          dataRowMaxHeight: double.infinity,
                          dividerThickness: borders.widthSubtle,
                          border: TableBorder(
                            horizontalInside: borders.sideSubtle(
                              colors.borderSubtle,
                            ),
                          ),
                          headingRowColor: WidgetStateProperty.all(
                            colors.surfaceSecondary,
                          ),
                          dataRowColor: WidgetStateProperty.resolveWith((states) {
                            if (states.contains(WidgetState.selected)) {
                              return colors.selected;
                            }
                            if (states.contains(WidgetState.focused)) {
                              return colors.focus;
                            }
                            if (states.contains(WidgetState.hovered)) {
                              return colors.hover;
                            }
                            return Colors.transparent;
                          }),
                          columns: _buildDataColumns(headingStyle),
                          rows: _buildDataRows(
                            isClaro: true,
                            cellStyle: cellStyle,
                            colors: colors,
                            textColumnMaxWidth: textColumnMaxWidth,
                            textVerticalPadding: spacing.xs,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPagination({required bool isClaro}) {
    final totalPages = (_totalCount / _pageSize).ceil();
    if (totalPages <= 1) return const SizedBox.shrink();
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final paginationText =
        'Página ${_currentPage + 1} de $totalPages ($_totalCount itens)';

    if (!isClaro) {
      return Container(
        color: colors.surface,
        padding: const EdgeInsets.symmetric(vertical: 8.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              icon: Icon(
                Icons.chevron_left,
                color: _currentPage > 0 ? colors.textPrimary : colors.textDisabled,
              ),
              onPressed: _currentPage > 0 ? _goToPreviousPage : null,
            ),
            Text(
              paginationText,
              style: typography.bodyMedium.copyWith(color: colors.textSecondary),
            ),
            IconButton(
              icon: Icon(
                Icons.chevron_right,
                color: _currentPage < totalPages - 1
                    ? colors.textPrimary
                    : colors.textDisabled,
              ),
              onPressed: _currentPage < totalPages - 1 ? _goToNextPage : null,
            ),
          ],
        ),
      );
    }

    final spacing = context.tfSpacing;
    final borders = context.tfBorders;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          top: borders.sideSubtle(colors.borderSubtle),
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: spacing.sm,
        vertical: spacing.sm,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            focusColor: colors.focus,
            hoverColor: colors.hover,
            tooltip: 'Página anterior',
            icon: Icon(
              Icons.chevron_left,
              color: _currentPage > 0 ? colors.textPrimary : colors.textDisabled,
            ),
            onPressed: _currentPage > 0 ? _goToPreviousPage : null,
          ),
          Flexible(
            child: Text(
              paginationText,
              style: typography.bodyMedium.copyWith(color: colors.textSecondary),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            focusColor: colors.focus,
            hoverColor: colors.hover,
            tooltip: 'Próxima página',
            icon: Icon(
              Icons.chevron_right,
              color: _currentPage < totalPages - 1
                  ? colors.textPrimary
                  : colors.textDisabled,
            ),
            onPressed: _currentPage < totalPages - 1 ? _goToNextPage : null,
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar({required bool isClaro}) {
    final spacing = context.tfSpacing;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(
        horizontal: spacing.lg,
        vertical: spacing.sm,
      ),
      child: Row(
        children: [
          _buildMultiSelectFilter('Tipo', 'tipo', isClaro: isClaro),
          SizedBox(width: spacing.sm),
          _buildMultiSelectFilter('Ordem', 'ordem', isClaro: isClaro),
          SizedBox(width: spacing.sm),
          _buildMultiSelectFilter('Operação', 'operacao', isClaro: isClaro),
          SizedBox(width: spacing.sm),
          _buildMultiSelectFilter('Status Usuário', 'status_usuario', isClaro: isClaro),
          SizedBox(width: spacing.sm),
          _buildMultiSelectFilter('Centro Trabalho', 'centro_trabalho', isClaro: isClaro),
        ],
      ),
    );
  }

  Widget _buildMultiSelectFilter(
    String label,
    String key, {
    required bool isClaro,
  }) {
    final selectedCount = _filters[key]?.length ?? 0;
    final isSelected = selectedCount > 0;
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final displayValue = _filterDisplayValue(key);

    if (!isClaro) {
      return GestureDetector(
        onTap: () => _openFilterDialog(label, key, isClaro: false),
        child: Container(
          width: 155,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? colors.primary.withValues(alpha: 0.08)
                : colors.surface,
            border: Border.all(
              color: isSelected ? colors.primary : colors.borderSubtle,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: typography.labelSmall.copyWith(
                  fontSize: 10,
                  color: isSelected ? colors.primary : colors.textSecondary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      displayValue,
                      style: typography.bodySmall.copyWith(
                        fontSize: 13,
                        color: isSelected ? colors.primary : colors.textPrimary,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.normal,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(
                    Icons.arrow_drop_down,
                    size: 18,
                    color: isSelected ? colors.primary : colors.textSecondary,
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final borders = context.tfBorders;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final filterWidth =
        (155.0 * textScale.clamp(1.0, 1.35)).clamp(155.0, 210.0).toDouble();

    return Material(
      color: isSelected ? colors.selected : colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius.borderSm,
        side: BorderSide(
          color: isSelected ? colors.primary : colors.borderDefault,
          width: isSelected ? borders.widthDefault : borders.widthSubtle,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: radius.borderSm,
        focusColor: colors.focus,
        hoverColor: colors.hover,
        onTap: () => _openFilterDialog(label, key, isClaro: true),
        child: SizedBox(
          width: filterWidth,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: spacing.md,
              vertical: spacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: typography.labelSmall.copyWith(
                    color: isSelected ? colors.primary : colors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: spacing.xxs),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        displayValue,
                        style: typography.bodyMedium.copyWith(
                          color: isSelected ? colors.primary : colors.textPrimary,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w400,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Icon(
                      Icons.arrow_drop_down,
                      size: 18,
                      color: isSelected ? colors.primary : colors.textSecondary,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
