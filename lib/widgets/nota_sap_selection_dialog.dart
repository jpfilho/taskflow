import 'package:flutter/material.dart';
import '../design_system/foundations/tf_colors.dart';
import '../models/nota_sap.dart';
import '../utils/responsive.dart';
import '../utils/clipboard_helper.dart';
import 'multi_select_filter_dialog.dart';
import 'common/sap_selector_dialog_shell.dart';

class NotaSAPSelectionDialog extends StatefulWidget {
  final List<NotaSAP> notas;
  final String title;
  final String? taskTarefa; // Nome da tarefa para contexto

  const NotaSAPSelectionDialog({
    super.key,
    required this.notas,
    this.title = 'Selecionar Nota SAP',
    this.taskTarefa,
  });

  @override
  State<NotaSAPSelectionDialog> createState() => _NotaSAPSelectionDialogState();
}

class _NotaSAPSelectionDialogState extends State<NotaSAPSelectionDialog> {
  List<NotaSAP> _filteredNotas = [];
  List<NotaSAP> _displayedNotas = [];
  final Set<String> _selectedNotaIds = {}; // IDs das notas selecionadas
  String _searchQuery = '';
  String _viewMode = 'cards'; // 'cards', 'list', 'table'
  Set<String> _filterStatus = {};
  Set<String> _filterTipo = {};
  Set<String> _filterPrioridade = {};
  Set<String> _filterNota = {};
  Set<String> _filterSala = {};
  Set<String> _filterLocal = {};
  Set<String> _filterOrdem = {};
  final int _itemsPerPage = 50;
  int _currentPage = 0;
  final ScrollController _scrollController = ScrollController();
  final ScrollController _horizontalScrollController = ScrollController();
  final ScrollController _filtersScrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  bool _filtersExpandedMobile = false;
  bool _filtersExpandedDesktop = false;
  int? _sortColumnIndex;
  bool _sortAscending = true;

  bool _isLightTheme(BuildContext context) {
    final theme = Theme.of(context);
    return theme.brightness == Brightness.light &&
        theme.colorScheme.primary.toARGB32() !=
            TFPrimitiveColors.axiaBlue.toARGB32();
  }

  @override
  void initState() {
    super.initState();
    final tipos = _getUniqueTipos();
    if (tipos.contains('NM')) {
      _filterTipo = {'NM'};
    }
    _filteredNotas = widget.notas;
    _loadMoreItems();
    _scrollController.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // No desktop, usar visualização de tabela por padrão
    if (_viewMode == 'cards') {
      final isDesktop = Responsive.isDesktop(context);
      if (isDesktop) {
        _viewMode = 'table';
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    _horizontalScrollController.dispose();
    _filtersScrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent * 0.8) {
      _loadMoreItems();
    }
  }

  void _loadMoreItems() {
    final startIndex = _currentPage * _itemsPerPage;
    final endIndex = (startIndex + _itemsPerPage).clamp(0, _filteredNotas.length);
    
    if (startIndex < _filteredNotas.length) {
      setState(() {
        _displayedNotas = _filteredNotas.sublist(0, endIndex);
        _currentPage++;
      });
    }
  }

  void _applyFilters() {
    setState(() {
      _filteredNotas = widget.notas.where((nota) {
        // Filtro de pesquisa
        if (_searchQuery.isNotEmpty) {
          final query = _searchQuery.toLowerCase();
          final matchesSearch = 
              nota.nota.toLowerCase().contains(query) ||
              (nota.ordem != null && nota.ordem!.toLowerCase().contains(query)) ||
              (nota.descricao != null && nota.descricao!.toLowerCase().contains(query)) ||
              (nota.local != null && nota.local!.toLowerCase().contains(query)) ||
              (nota.localInstalacao != null && nota.localInstalacao!.toLowerCase().contains(query)) ||
              (nota.equipamento != null && nota.equipamento!.toLowerCase().contains(query)) ||
              (nota.denominacaoExecutor != null && nota.denominacaoExecutor!.toLowerCase().contains(query));
          
          if (!matchesSearch) return false;
        }

        if (_filterTipo.isNotEmpty && (nota.tipo == null || !_filterTipo.contains(nota.tipo!))) return false;
        if (_filterPrioridade.isNotEmpty &&
            (nota.textPrioridade == null || !_filterPrioridade.contains(nota.textPrioridade!))) {
          return false;
        }
        if (_filterNota.isNotEmpty && !_filterNota.contains(nota.nota)) return false;
        if (_filterSala.isNotEmpty && (nota.sala == null || !_filterSala.contains(nota.sala!))) return false;
        if (_filterLocal.isNotEmpty && (nota.local == null || !_filterLocal.contains(nota.local!))) return false;
        if (_filterStatus.isNotEmpty &&
            (nota.statusUsuario == null || !_filterStatus.contains(nota.statusUsuario!))) {
          return false;
        }
        if (_filterOrdem.isNotEmpty && (nota.ordem == null || !_filterOrdem.contains(nota.ordem!))) return false;

        return true;
      }).toList();
      _sortFilteredNotas();
      // Resetar paginação quando filtrar
      _currentPage = 0;
      _displayedNotas = [];
      _loadMoreItems();
    });
  }

  void _onSort(int columnIndex, bool ascending) {
    setState(() {
      _sortColumnIndex = columnIndex;
      _sortAscending = ascending;
      _sortFilteredNotas();
      _currentPage = 0;
      _displayedNotas = [];
      _loadMoreItems();
    });
  }

  int _priorityWeight(String? p) {
    final norm = (p ?? '').trim().toLowerCase();
    if (norm.contains('muito alta') || norm.contains('urg')) return 5;
    if (norm.contains('alta')) return 4;
    if (norm.contains('média') || norm.contains('media')) return 3;
    if (norm.contains('baixa')) return 2;
    if (norm.contains('oportunidade')) return 1;
    return 0;
  }

  int _compareNullableStrings(String? a, String? b) {
    final sa = (a ?? '').trim().toLowerCase();
    final sb = (b ?? '').trim().toLowerCase();
    if (sa.isEmpty && sb.isEmpty) return 0;
    if (sa.isEmpty) return 1;
    if (sb.isEmpty) return -1;
    return sa.compareTo(sb);
  }

  int _compareNumericOrString(String? a, String? b) {
    final sa = (a ?? '').trim();
    final sb = (b ?? '').trim();
    if (sa.isEmpty && sb.isEmpty) return 0;
    if (sa.isEmpty) return 1;
    if (sb.isEmpty) return -1;
    final na = int.tryParse(sa);
    final nb = int.tryParse(sb);
    if (na != null && nb != null) return na.compareTo(nb);
    return sa.toLowerCase().compareTo(sb.toLowerCase());
  }

  void _sortFilteredNotas() {
    if (_sortColumnIndex == null) return;
    final col = _sortColumnIndex!;
    final asc = _sortAscending;

    _filteredNotas.sort((a, b) {
      int cmp;
      switch (col) {
        case 0: // Local
          cmp = _compareNullableStrings(a.local, b.local);
          break;
        case 1: // Tipo
          cmp = _compareNullableStrings(a.tipo, b.tipo);
          break;
        case 2: // Prioridade
          cmp = _priorityWeight(a.textPrioridade).compareTo(_priorityWeight(b.textPrioridade));
          if (cmp == 0) cmp = _compareNullableStrings(a.textPrioridade, b.textPrioridade);
          break;
        case 3: // Nota
          cmp = _compareNumericOrString(a.nota, b.nota);
          break;
        case 4: // Sala
          cmp = _compareNullableStrings(a.sala, b.sala);
          break;
        case 5: // Descrição
          cmp = _compareNullableStrings(a.descricao, b.descricao);
          break;
        case 6: // Status
          cmp = _compareNullableStrings(a.statusUsuario, b.statusUsuario);
          break;
        case 7: // Prazo
          final da = a.dataVencimento;
          final db = b.dataVencimento;
          if (da == null && db == null) {
            cmp = 0;
          } else if (da == null) {
            cmp = 1;
          } else if (db == null) {
            cmp = -1;
          } else {
            cmp = da.compareTo(db);
          }
          break;
        case 8: // Ordem
          cmp = _compareNumericOrString(a.ordem, b.ordem);
          break;
        default:
          cmp = 0;
      }
      return asc ? cmp : -cmp;
    });
  }

  List<String> _getUniqueStatuses() => widget.notas
      .where((n) => n.statusUsuario != null)
      .map((n) => n.statusUsuario!)
        .toSet()
        .toList()
      ..sort();

  List<String> _getUniqueTipos() => widget.notas
        .where((n) => n.tipo != null)
        .map((n) => n.tipo!)
        .toSet()
        .toList()
      ..sort();

  List<String> _getUniquePrioridades() => widget.notas
      .where((n) => n.textPrioridade != null)
      .map((n) => n.textPrioridade!)
      .toSet()
      .toList()
    ..sort();

  List<String> _getUniqueNotas() =>
      widget.notas.map((n) => n.nota).toSet().toList()..sort();

  List<String> _getUniqueSalas() => widget.notas
      .where((n) => n.sala != null)
      .map((n) => n.sala!)
      .toSet()
      .toList()
    ..sort();

  List<String> _getUniqueLocais() => widget.notas
        .where((n) => n.local != null)
        .map((n) => n.local!)
        .toSet()
        .toList()
      ..sort();

  List<String> _getUniqueOrdens() => widget.notas
      .where((n) => n.ordem != null)
      .map((n) => n.ordem!)
      .toSet()
      .toList()
    ..sort();

  Color _getStatusColor(String? status) {
    if (status == null) return Colors.grey;
    if (status.contains('MSPR')) return Colors.orange;
    if (status.contains('MSPN')) return Colors.blue;
    return Colors.grey;
  }

  Color _statusBg(String? status, TFSemanticColors colors, bool isLight) {
    if (!isLight) return _getStatusColor(status);
    if (status != null && status.contains('MSPR')) return colors.warning;
    if (status != null && status.contains('MSPN')) return colors.info;
    return colors.textSecondary;
  }

  Color _statusFg(String? status, TFSemanticColors colors, bool isLight) {
    if (!isLight) return Colors.white;
    if (status != null && status.contains('MSPR')) return colors.warningForeground;
    if (status != null && status.contains('MSPN')) return colors.infoForeground;
    return colors.textInverse;
  }

  void _clearSearch({required bool isLight}) {
    if (isLight) {
      _searchController.clear();
    }
    setState(() {
      _searchQuery = '';
      _applyFilters();
    });
  }

  void _clearAllFilters({required bool isLight}) {
    if (isLight) {
      _searchController.clear();
    }
    setState(() {
      _searchQuery = '';
      _filterStatus.clear();
      _filterPrioridade.clear();
      _filterNota.clear();
      _filterSala.clear();
      _filterLocal.clear();
      _filterOrdem.clear();
      final tipos = _getUniqueTipos();
      _filterTipo = tipos.contains('NM') ? {'NM'} : {};
      _applyFilters();
    });
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = EntitySelectorDialogShell.resolveColors(context);
    final isMobile = Responsive.isMobile(context);
    final isLight = _isLightTheme(context);
    final mq = MediaQuery.of(context);
    final textScale = mq.textScaler.scale(1.0);
    final availableHeight = mq.size.height - mq.viewInsets.bottom;
    final isTightHeight = isLight && isMobile && availableHeight < 460;
    final isLargeTextNarrow =
        isLight && isMobile && textScale >= 1.5 && mq.size.width <= 360;
    final useCompactChrome = isTightHeight || isLargeTextNarrow;
    final isCompactLightMobile =
        isTightHeight || (isLargeTextNarrow && mq.size.height <= 680);

    final hasFilters = _filterStatus.isNotEmpty ||
        _filterTipo.isNotEmpty ||
        _filterPrioridade.isNotEmpty ||
        _filterNota.isNotEmpty ||
        _filterSala.isNotEmpty ||
        _filterLocal.isNotEmpty ||
        _filterOrdem.isNotEmpty ||
        _searchQuery.isNotEmpty;

    final baseSearchDecoration = EntitySelectorDialogShell.searchDecoration(
      context,
      hintText:
          'Pesquisar nota, ordem, descrição, local, equipamento, executor...',
      suffixIcon: _searchQuery.isNotEmpty
          ? IconButton(
              tooltip: isLight ? 'Limpar busca' : null,
              icon: Icon(
                Icons.clear,
                color: colors.textSecondary,
                size: useCompactChrome ? 18 : null,
              ),
              padding: useCompactChrome ? EdgeInsets.zero : null,
              constraints: useCompactChrome
                  ? const BoxConstraints(minWidth: 36, minHeight: 36)
                  : null,
              visualDensity: useCompactChrome ? VisualDensity.compact : null,
              onPressed: () => _clearSearch(isLight: isLight),
            )
          : null,
    );

    final searchField = TextField(
      controller: isLight ? _searchController : null,
      autofocus: true,
      style: TextStyle(color: colors.textPrimary, fontSize: 14),
      decoration: isLight
          ? baseSearchDecoration.copyWith(
              hintStyle: TextStyle(color: colors.textSecondary, fontSize: 13.5),
              contentPadding: useCompactChrome
                  ? const EdgeInsets.symmetric(horizontal: 10, vertical: 6)
                  : null,
              prefixIconConstraints: useCompactChrome
                  ? const BoxConstraints(minWidth: 36, minHeight: 36)
                  : null,
              suffixIconConstraints: useCompactChrome
                  ? const BoxConstraints(minWidth: 36, minHeight: 36)
                  : null,
            )
          : baseSearchDecoration,
      onChanged: (value) {
        setState(() {
          _searchQuery = value;
          _applyFilters();
        });
      },
    );

    final mobileFilterToggleButton = TextButton.icon(
      style: TextButton.styleFrom(
        foregroundColor: isLight ? colors.primaryPressed : colors.primary,
        padding: useCompactChrome
            ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4)
            : null,
        minimumSize: useCompactChrome ? const Size(0, 36) : null,
        tapTargetSize:
            useCompactChrome ? MaterialTapTargetSize.shrinkWrap : null,
        visualDensity: useCompactChrome ? VisualDensity.compact : null,
      ),
      onPressed: () {
        setState(() {
          _filtersExpandedMobile = !_filtersExpandedMobile;
        });
      },
      icon: Icon(
        isLight
            ? (_filtersExpandedMobile ? Icons.expand_less : Icons.filter_list)
            : (_filtersExpandedMobile ? Icons.close : Icons.filter_list),
        size: useCompactChrome ? 18 : null,
      ),
      label: Text(
        isLight
            ? (_filtersExpandedMobile ? 'Ocultar filtros' : 'Mostrar filtros')
            : (_filtersExpandedMobile ? 'Ocultar' : 'Filtros'),
      ),
    );

    final countLabel = Text(
      '${_displayedNotas.length}${_displayedNotas.length < _filteredNotas.length ? '+' : ''} de ${_filteredNotas.length} notas (${widget.notas.length} total)',
      style: TextStyle(
        fontSize: 12,
        color: colors.textSecondary,
        fontWeight: FontWeight.w500,
      ),
    );

    final clearFiltersButton = TextButton.icon(
      onPressed: () => _clearAllFilters(isLight: isLight),
      icon: const Icon(Icons.clear, size: 16),
      label: const Text('Limpar filtros'),
      style: TextButton.styleFrom(
        foregroundColor: isLight ? colors.primaryPressed : null,
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 4,
        ),
      ),
    );

    final filtersColumn = Column(
      crossAxisAlignment:
          isLight && isMobile ? CrossAxisAlignment.stretch : CrossAxisAlignment.center,
      children: [
        if (!isMobile)
          Row(
            children: [
              Expanded(child: searchField),
              const SizedBox(width: 8),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: isLight ? colors.primaryPressed : colors.primary,
                ),
                onPressed: () {
                  setState(() {
                    _filtersExpandedDesktop = !_filtersExpandedDesktop;
                  });
                },
                icon: Icon(
                  _filtersExpandedDesktop ? Icons.close : Icons.filter_list,
                ),
                label: Text(
                  _filtersExpandedDesktop ? 'Ocultar filtros' : 'Filtros',
                ),
              ),
              const SizedBox(width: 8),
              _buildViewChips(),
            ],
          )
        else
          searchField,
        if (isMobile && isLight) ...[
          SizedBox(height: useCompactChrome ? 4 : 8),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: useCompactChrome ? 4 : 8,
            children: [
              mobileFilterToggleButton,
              _buildViewChips(),
            ],
          ),
          SizedBox(height: useCompactChrome ? 4 : 8),
          AnimatedCrossFade(
            crossFadeState: _filtersExpandedMobile
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            duration: const Duration(milliseconds: 200),
            firstChild: _buildFilterDropdowns(isMobile: true),
            secondChild: const SizedBox.shrink(),
          ),
        ] else if (isMobile) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Filtros',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                  ),
                ),
              ),
              mobileFilterToggleButton,
            ],
          ),
          AnimatedCrossFade(
            crossFadeState: _filtersExpandedMobile
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            duration: const Duration(milliseconds: 200),
            firstChild: Column(
              children: [
                _buildFilterDropdowns(isMobile: true),
                const SizedBox(height: 8),
                _buildViewChips(),
              ],
            ),
            secondChild: Align(
              alignment: Alignment.centerLeft,
              child: _buildViewChips(),
            ),
          ),
        ] else ...[
          if (_filtersExpandedDesktop) const SizedBox(height: 10),
          AnimatedCrossFade(
            crossFadeState: _filtersExpandedDesktop
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            duration: const Duration(milliseconds: 200),
            firstChild: _buildFilterDropdowns(isMobile: false),
            secondChild: const SizedBox.shrink(),
          ),
        ],
        const SizedBox(height: 8),
        if (isLight && isMobile)
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              countLabel,
              if (isCompactLightMobile)
                Text(
                  '${_selectedNotaIds.length} nota(s) selecionada(s)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.primaryPressed,
                  ),
                ),
              if (hasFilters) clearFiltersButton,
            ],
          )
        else
          Row(
            children: [
              countLabel,
              const Spacer(),
              if (hasFilters) clearFiltersButton,
            ],
          ),
        if (isCompactLightMobile &&
            widget.taskTarefa != null &&
            widget.taskTarefa!.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            'Tarefa: ${widget.taskTarefa}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: colors.textSecondary,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ],
    );

    final emptyState = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: isLight ? MainAxisSize.min : MainAxisSize.max,
      children: [
        Icon(
          Icons.search_off,
          size: 56,
          color: isLight ? colors.textSecondary : colors.textMuted,
        ),
        const SizedBox(height: 12),
        Text(
          'Nenhuma nota encontrada',
          textAlign: isLight ? TextAlign.center : null,
          style: TextStyle(
            fontSize: 15,
            color: colors.textSecondary,
          ),
        ),
        if (hasFilters)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: TextButton(
              style: isLight
                  ? TextButton.styleFrom(foregroundColor: colors.primaryPressed)
                  : null,
              onPressed: () => _clearAllFilters(isLight: isLight),
              child: const Text('Limpar filtros'),
            ),
          ),
      ],
    );

    final footerCount = Text(
      '${_selectedNotaIds.length} nota(s) selecionada(s)',
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
        color: colors.textSecondary,
      ),
      overflow: isLight && isMobile ? TextOverflow.visible : TextOverflow.ellipsis,
    );

    final cancelButton = OutlinedButton(
      style: OutlinedButton.styleFrom(
        backgroundColor: colors.surfaceSecondary,
        foregroundColor: colors.textPrimary,
        side: BorderSide(color: colors.borderStrong, width: 1.2),
        padding: EdgeInsets.symmetric(
          horizontal: isCompactLightMobile ? 12 : (isLight && isMobile ? 14 : 16),
          vertical: isCompactLightMobile ? 8 : 10,
        ),
        minimumSize: isCompactLightMobile ? const Size(0, 40) : null,
        tapTargetSize:
            isCompactLightMobile ? MaterialTapTargetSize.shrinkWrap : null,
        textStyle: (Theme.of(context).textTheme.labelLarge ??
                const TextStyle())
            .copyWith(
              fontWeight: FontWeight.w600,
              height: isCompactLightMobile ? 1.15 : null,
            ),
      ),
      onPressed: () => Navigator.of(context).pop<List<NotaSAP>>(null),
      child: const Text('Cancelar'),
    );

    final addButton = ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? TFPrimitiveColors.blue600
            : colors.primary,
        foregroundColor: colors.primaryForeground,
        disabledBackgroundColor: isLight ? colors.disabled : null,
        disabledForegroundColor: isLight ? colors.textSecondary : null,
        padding: isLight
            ? EdgeInsets.symmetric(
                horizontal: isCompactLightMobile ? 12 : (isMobile ? 14 : 16),
                vertical: isCompactLightMobile ? 8 : 10,
              )
            : null,
        minimumSize: isCompactLightMobile ? const Size(0, 40) : null,
        tapTargetSize:
            isCompactLightMobile ? MaterialTapTargetSize.shrinkWrap : null,
        textStyle: isLight
            ? (Theme.of(context).textTheme.labelLarge ?? const TextStyle())
                .copyWith(
                  fontWeight: FontWeight.w600,
                  height: isCompactLightMobile ? 1.15 : null,
                )
            : null,
      ),
      onPressed: _selectedNotaIds.isEmpty
          ? null
          : () {
              final selectedNotas = widget.notas
                  .where((n) => _selectedNotaIds.contains(n.id))
                  .toList();
              Navigator.of(context).pop<List<NotaSAP>>(selectedNotas);
            },
      child: Text(
        isLight
            ? (_selectedNotaIds.isEmpty
                ? 'Adicionar'
                : 'Adicionar (${_selectedNotaIds.length})')
            : 'Adicionar ${_selectedNotaIds.isEmpty ? '' : '(${_selectedNotaIds.length})'}',
        textAlign: isLight ? TextAlign.center : null,
      ),
    );

    final footerActions = Wrap(
      alignment: WrapAlignment.end,
      spacing: 8,
      runSpacing: isCompactLightMobile ? 6 : 8,
      children: [cancelButton, addButton],
    );

    final bodyContent = _filteredNotas.isEmpty
        ? Center(
            child: isLight
                ? SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: emptyState,
                  )
                : emptyState,
          )
        : _buildNotasView();

    if (isLight && isMobile) {
      final headerBg = EntitySelectorDialogShell.headerNavyColor(context);
      final hideDecorativeHeaderIcon = isCompactLightMobile && textScale >= 1.6;
      return Dialog(
        backgroundColor: colors.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        insetPadding: EdgeInsets.symmetric(
          horizontal: 8,
          vertical: isCompactLightMobile ? 6 : 12,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.borderDefault),
        ),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: EntitySelectorDialogShell.preferredWidth(context),
            maxHeight: EntitySelectorDialogShell.preferredHeight(context),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.max,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isCompactLightMobile ? 10 : 12,
                  vertical: isCompactLightMobile ? 4 : 10,
                ),
                decoration: BoxDecoration(
                  color: headerBg,
                  border: Border(
                    bottom: BorderSide(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (!hideDecorativeHeaderIcon) ...[
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.description_outlined,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.title,
                            style: TextStyle(
                              fontSize: isCompactLightMobile ? 14 : 15,
                              height: 1.15,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                            maxLines: 3,
                            softWrap: true,
                          ),
                          if (!isCompactLightMobile &&
                              widget.taskTarefa != null &&
                              widget.taskTarefa!.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Tarefa: ${widget.taskTarefa}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white.withValues(alpha: 0.82),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: 'Fechar',
                      icon: const Icon(Icons.close, color: Colors.white, size: 20),
                      padding: isCompactLightMobile
                          ? EdgeInsets.zero
                          : const EdgeInsets.all(8),
                      constraints: isCompactLightMobile
                          ? const BoxConstraints(minWidth: 36, minHeight: 36)
                          : null,
                      visualDensity: isCompactLightMobile
                          ? VisualDensity.compact
                          : null,
                      onPressed: () =>
                          Navigator.of(context).pop<List<NotaSAP>>(null),
                    ),
                  ],
                ),
              ),
              Flexible(
                flex: _filtersExpandedMobile
                    ? 12
                    : (isCompactLightMobile ? 11 : 2),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompactLightMobile ? 10 : 12,
                    vertical: isCompactLightMobile ? 4 : 10,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceSecondary,
                    border: Border(
                      bottom: BorderSide(color: colors.borderSubtle),
                    ),
                  ),
                  child: SingleChildScrollView(
                    controller: _filtersScrollController,
                    primary: false,
                    child: filtersColumn,
                  ),
                ),
              ),
              Expanded(
                flex: _filtersExpandedMobile
                    ? 8
                    : (isCompactLightMobile ? 9 : 3),
                child: bodyContent,
              ),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isCompactLightMobile ? 10 : 12,
                  vertical: isCompactLightMobile ? 6 : 10,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceSecondary,
                  border: Border(
                    top: BorderSide(color: colors.borderSubtle),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!isCompactLightMobile) ...[
                      footerCount,
                      const SizedBox(height: 8),
                    ],
                    footerActions,
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return EntitySelectorDialogShell(
      title: widget.title,
      subtitle: widget.taskTarefa != null ? 'Tarefa: ${widget.taskTarefa}' : null,
      icon: Icons.description_outlined,
      maxWidth: EntitySelectorDialogShell.preferredWidth(context),
      maxHeight: EntitySelectorDialogShell.preferredHeight(context),
      searchAndFilters: filtersColumn,
      body: bodyContent,
      footer: Row(
        children: [
          Expanded(child: footerCount),
          const SizedBox(width: 8),
          cancelButton,
          const SizedBox(width: 8),
          addButton,
        ],
      ),
    );
  }

  void _toggleNotaSelection(String notaId) {
    setState(() {
      if (_selectedNotaIds.contains(notaId)) {
        _selectedNotaIds.remove(notaId);
      } else {
        _selectedNotaIds.add(notaId);
      }
    });
  }

  Widget _buildFilterDropdowns({required bool isMobile}) {
    final tipos = _getUniqueTipos();
    final prioridades = _getUniquePrioridades();
    final notas = _getUniqueNotas();
    final salas = _getUniqueSalas();
    final locais = _getUniqueLocais();
    final statuses = _getUniqueStatuses();
    final ordens = _getUniqueOrdens();

    final dropdowns = [
      _buildMultiSelect(
        label: 'Tipo',
        selected: _filterTipo,
        items: tipos,
        onChanged: (values) {
          setState(() {
            _filterTipo = values;
            _applyFilters();
          });
        },
      ),
      _buildMultiSelect(
        label: 'Prioridade',
        selected: _filterPrioridade,
        items: prioridades,
        onChanged: (values) {
          setState(() {
            _filterPrioridade = values;
            _applyFilters();
          });
        },
      ),
      _buildMultiSelect(
        label: 'Nota',
        selected: _filterNota,
        items: notas,
        onChanged: (values) {
          setState(() {
            _filterNota = values;
            _applyFilters();
          });
        },
      ),
      _buildMultiSelect(
        label: 'Sala',
        selected: _filterSala,
        items: salas,
        onChanged: (values) {
          setState(() {
            _filterSala = values;
            _applyFilters();
          });
        },
      ),
      _buildMultiSelect(
        label: 'Local',
        selected: _filterLocal,
        items: locais,
        onChanged: (values) {
          setState(() {
            _filterLocal = values;
            _applyFilters();
          });
        },
      ),
      _buildMultiSelect(
        label: 'Status',
        selected: _filterStatus,
        items: statuses,
        onChanged: (values) {
          setState(() {
            _filterStatus = values;
            _applyFilters();
          });
        },
      ),
      _buildMultiSelect(
        label: 'Ordem',
        selected: _filterOrdem,
        items: ordens,
        onChanged: (values) {
          setState(() {
            _filterOrdem = values;
            _applyFilters();
          });
        },
      ),
    ];

    if (isMobile) {
      final isLight = _isLightTheme(context);
      return Column(
        crossAxisAlignment:
            isLight ? CrossAxisAlignment.stretch : CrossAxisAlignment.center,
        children: [
          for (int i = 0; i < dropdowns.length; i++) ...[
            dropdowns[i],
            if (i < dropdowns.length - 1) const SizedBox(height: 8),
          ]
        ],
      );
    }

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: dropdowns
          .map(
            (d) => SizedBox(
              width: 120,
              child: d,
            ),
          )
          .toList(),
    );
  }

  Widget _buildMultiSelect({
    required String label,
    required Set<String> selected,
    required List<String> items,
    required ValueChanged<Set<String>> onChanged,
  }) {
    final isLight = _isLightTheme(context);
    final colors = EntitySelectorDialogShell.resolveColors(context);
    final isMobile = Responsive.isMobile(context);
    final mq = MediaQuery.of(context);
    final isCompactFilter = isLight &&
        isMobile &&
        ((mq.size.height - mq.viewInsets.bottom) < 460 ||
            (mq.textScaler.scale(1.0) >= 1.5 && mq.size.width <= 360));
    final isActive = selected.isNotEmpty;
    final displayText = selected.isEmpty ? 'Todos' : selected.join(', ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 4),
          child: Text(
            label,
            maxLines: isLight ? 1 : null,
            overflow: isLight ? TextOverflow.ellipsis : null,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isLight
                  ? (isActive ? colors.primaryPressed : colors.textSecondary)
                  : null,
            ),
          ),
        ),
        InkWell(
          focusColor: isLight ? colors.focus : null,
          onTap: () async {
            final result = await _showMultiSelectDialog(label, items, selected);
            if (result != null) {
              onChanged(result);
            }
          },
          borderRadius: BorderRadius.circular(8),
          child: InputDecorator(
            decoration: InputDecoration(
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: isLight
                    ? BorderSide(
                        color: isActive ? colors.primary : colors.borderDefault,
                        width: isActive ? 1.4 : 1.0,
                      )
                    : const BorderSide(),
              ),
              enabledBorder: isLight
                  ? OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(
                        color: isActive ? colors.primary : colors.borderDefault,
                        width: isActive ? 1.4 : 1.0,
                      ),
                    )
                  : null,
              filled: true,
              fillColor: isLight && isActive
                  ? Color.alphaBlend(colors.selected, colors.surface)
                  : colors.surface,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 10,
                vertical: isCompactFilter ? 6 : 10,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              mainAxisSize: MainAxisSize.max,
              children: [
                Expanded(
                  child: Text(
                    displayText,
                    style: TextStyle(
                      fontSize: 14,
                      color: isLight ? colors.textPrimary : null,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
                Icon(
                  Icons.arrow_drop_down,
                  color: isLight
                      ? (isActive ? colors.primaryPressed : colors.textSecondary)
                      : null,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<Set<String>?> _showMultiSelectDialog(
    String title,
    List<String> options,
    Set<String> current,
  ) async {
    return showDialog<Set<String>>(
      context: context,
      builder: (context) {
        return MultiSelectFilterDialog(
          title: title.toUpperCase(),
          options: options,
          selectedValues: current,
          searchHint: 'Pesquisar...',
          responsiveActions: _isLightTheme(context),
          onSelectionChanged: (selected) {},
        );
      },
    );
  }

  Widget _buildViewChips() {
    return Container(
      decoration: BoxDecoration(
        color: EntitySelectorDialogShell.resolveColors(context).surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: EntitySelectorDialogShell.resolveColors(context).borderDefault,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildViewButton(Icons.view_module, 'cards', tooltip: 'Cartões'),
          _buildViewButton(Icons.view_list, 'list', tooltip: 'Lista'),
          _buildViewButton(Icons.table_chart, 'table', tooltip: 'Tabela'),
        ],
      ),
    );
  }

  Future<void> _copiarNota(String texto) async {
    await ClipboardHelper.copyAndNotify(
      context,
      texto,
      successMessage: 'Nota copiada!',
      errorMessage: 'Não foi possível copiar a nota.',
      duration: const Duration(seconds: 1),
    );
  }

  Widget _buildViewButton(IconData icon, String mode, {String? tooltip}) {
    final isLight = _isLightTheme(context);
    final colors = EntitySelectorDialogShell.resolveColors(context);
    final isSelected = _viewMode == mode;
    final button = InkWell(
      focusColor: isLight ? colors.focus : null,
      borderRadius: isLight ? BorderRadius.circular(4) : null,
      onTap: () {
        if (_viewMode == mode) return;
        setState(() {
          _viewMode = mode;
        });
      },
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isSelected ? colors.selected : Colors.transparent,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Icon(
          icon,
          size: 20,
          color: isSelected ? colors.primary : colors.textSecondary,
        ),
      ),
    );
    if (isLight && tooltip != null) {
      return Tooltip(message: tooltip, child: button);
    }
    return button;
  }

  Widget _buildNotasView() {
    if (_viewMode == 'list') {
      return _buildListView();
    } else if (_viewMode == 'table') {
      return _buildTableView();
    } else {
      return _buildCardsView();
    }
  }

  Widget _buildCardsView() {
    final isLight = _isLightTheme(context);
    final colors = EntitySelectorDialogShell.resolveColors(context);
    final isMobile = Responsive.isMobile(context);

    return ListView.builder(
      controller: _scrollController,
      padding: EdgeInsets.all(isLight && isMobile ? 8 : 16),
      itemCount: _displayedNotas.length + (_displayedNotas.length < _filteredNotas.length ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= _displayedNotas.length) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(16.0),
              child: CircularProgressIndicator(),
            ),
          );
        }
        final nota = _displayedNotas[index];
        final isSelected = _selectedNotaIds.contains(nota.id);
        final statusBadge = Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 4,
          ),
          decoration: BoxDecoration(
            color: _statusBg(nota.statusSistema, colors, isLight),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            nota.statusSistema ?? '-',
            maxLines: isLight ? 1 : null,
            overflow: isLight ? TextOverflow.ellipsis : null,
            style: TextStyle(
              color: _statusFg(nota.statusSistema, colors, isLight),
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
        final localBadge = nota.localInstalacao != null
            ? Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceSecondary,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.location_on,
                      size: 14,
                      color: isLight ? colors.textSecondary : Colors.grey[700],
                    ),
                    const SizedBox(width: 4),
                    if (isLight)
                      Flexible(
                        child: Text(
                          nota.localInstalacao!,
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: 12,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      )
                    else
                      Text(
                        nota.localInstalacao!,
                        style: TextStyle(
                          color: Colors.grey[700],
                          fontSize: 12,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              )
            : null;
        final selectionCheckbox = isLight
            ? Checkbox(
                value: isSelected,
                onChanged: (_) => _toggleNotaSelection(nota.id),
                activeColor: colors.primary,
                checkColor: colors.primaryForeground,
                side: BorderSide(color: colors.borderStrong, width: 1.5),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              )
            : null;

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: isLight ? 0 : 2,
          color: isSelected
              ? (isLight ? Color.alphaBlend(colors.selected, colors.surface) : colors.selected)
              : colors.surface,
          shape: isLight
              ? RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(
                    color: isSelected ? colors.primary : colors.borderDefault,
                    width: isSelected ? 1.5 : 1.0,
                  ),
                )
              : null,
          child: InkWell(
            focusColor: isLight ? colors.focus : null,
            onTap: () => _toggleNotaSelection(nota.id),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: EdgeInsets.all(isLight && isMobile ? 10 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isLight && isMobile) ...[
                    Row(
                      children: [
                        selectionCheckbox!,
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Nota: ${nota.nota}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: colors.textPrimary,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.copy, size: 18, color: colors.primary),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () => _copiarNota(nota.nota),
                          tooltip: 'Copiar nota',
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        statusBadge,
                        if (localBadge != null) localBadge,
                      ],
                    ),
                  ] else
                    Row(
                      children: [
                        if (selectionCheckbox != null) ...[
                          selectionCheckbox,
                          const SizedBox(width: 6),
                        ],
                        statusBadge,
                        if (localBadge != null) ...[
                          const SizedBox(width: 8),
                          if (isLight) Flexible(child: localBadge) else localBadge,
                        ],
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Nota: ${nota.nota}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: isLight ? colors.textPrimary : null,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.copy,
                            size: 18,
                            color: isLight ? colors.primary : Colors.blue,
                          ),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () => _copiarNota(nota.nota),
                          tooltip: 'Copiar nota',
                        ),
                      ],
                    ),
                  const SizedBox(height: 8),
                  if (nota.descricao != null)
                    Text(
                      nota.descricao!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        color: isLight ? colors.textSecondary : Colors.grey[700],
                      ),
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    children: [
                      if (nota.tipo != null)
                        _buildInfoChip(Icons.category, nota.tipo!),
                      if (nota.ordem != null)
                        _buildInfoChip(Icons.tag, nota.ordem!),
                      if (nota.equipamento != null)
                        _buildInfoChip(Icons.build, nota.equipamento!),
                      if (nota.textPrioridade != null)
                        _buildInfoChip(Icons.priority_high, nota.textPrioridade!),
                    ],
                  ),
                  if (nota.inicioDesejado != null || nota.conclusaoDesejada != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.calendar_today,
                          size: 16,
                          color: isLight ? colors.textSecondary : Colors.grey[600],
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          fit: isLight ? FlexFit.tight : FlexFit.loose,
                          child: Text(
                            nota.inicioDesejado != null && nota.conclusaoDesejada != null
                                ? '${_formatDate(nota.inicioDesejado!)} - ${_formatDate(nota.conclusaoDesejada!)}'
                                : nota.inicioDesejado != null
                                    ? 'Início: ${_formatDate(nota.inicioDesejado!)}'
                                    : 'Fim: ${_formatDate(nota.conclusaoDesejada!)}',
                            style: TextStyle(
                              fontSize: 12,
                              color: isLight ? colors.textSecondary : Colors.grey[600],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildListView() {
    final isLight = _isLightTheme(context);
    final colors = EntitySelectorDialogShell.resolveColors(context);
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(8),
      itemCount: _displayedNotas.length + (_displayedNotas.length < _filteredNotas.length ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= _displayedNotas.length) {
          // Mostrar indicador de carregamento no final
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(16.0),
              child: CircularProgressIndicator(),
            ),
          );
        }
        final nota = _displayedNotas[index];
        final isSelected = _selectedNotaIds.contains(nota.id);
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: _statusBg(nota.statusSistema, colors, isLight),
            child: Text(
              nota.tipo ?? '?',
              maxLines: isLight ? 1 : null,
              overflow: isLight ? TextOverflow.ellipsis : null,
              style: TextStyle(
                color: _statusFg(nota.statusSistema, colors, isLight),
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          title: Text(
            'Nota: ${nota.nota}',
            style: TextStyle(
              fontWeight: FontWeight.w500,
              color: isLight ? colors.textPrimary : null,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (nota.localInstalacao != null)
                Text(
                  'Local: ${nota.localInstalacao}',
                  style: TextStyle(
                    fontSize: 11,
                    color: isLight ? colors.textSecondary : Colors.grey[700],
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              if (nota.descricao != null)
                Text(
                  nota.descricao!,
                  style: isLight ? TextStyle(color: colors.textSecondary) : null,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              if (nota.inicioDesejado != null || nota.conclusaoDesejada != null)
                Text(
                  nota.inicioDesejado != null && nota.conclusaoDesejada != null
                      ? '${_formatDate(nota.inicioDesejado!)} - ${_formatDate(nota.conclusaoDesejada!)}'
                      : nota.inicioDesejado != null
                          ? 'Início: ${_formatDate(nota.inicioDesejado!)}'
                          : 'Fim: ${_formatDate(nota.conclusaoDesejada!)}',
                  maxLines: isLight ? 1 : null,
                  overflow: isLight ? TextOverflow.ellipsis : null,
                  style: TextStyle(
                    fontSize: 11,
                    color: isLight ? colors.textSecondary : Colors.grey[600],
                  ),
                ),
            ],
          ),
          trailing: isLight
              ? Checkbox(
                  value: isSelected,
                  onChanged: (_) => _toggleNotaSelection(nota.id),
                  activeColor: colors.primary,
                  checkColor: colors.primaryForeground,
                  side: BorderSide(color: colors.borderStrong, width: 1.5),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                )
              : (isSelected
                  ? const Icon(Icons.check_circle, color: Colors.blue)
                  : const Icon(Icons.chevron_right)),
          selected: isSelected,
          selectedTileColor: isLight
              ? Color.alphaBlend(colors.selected, colors.surface)
              : colors.selected,
          onTap: () => _toggleNotaSelection(nota.id),
        );
      },
    );
  }

  Widget _buildTableView() {
    final isLight = _isLightTheme(context);
    final colors = EntitySelectorDialogShell.resolveColors(context);
    final headerStyle = EntitySelectorDialogShell.tableHeaderTextStyle(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    return Scrollbar(
      controller: _scrollController,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _scrollController,
        child: SingleChildScrollView(
          controller: isLight ? _horizontalScrollController : null,
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: MediaQuery.of(context).size.width * 0.80,
            ),
            child: EntitySelectorDialogShell.wrapSelectorTable(
              context,
              child: DataTable(
                sortColumnIndex: _sortColumnIndex,
                sortAscending: _sortAscending,
                border: EntitySelectorDialogShell.tableBorder(context),
                columnSpacing: 18,
                horizontalMargin: 12,
                headingRowHeight: 38,
                dataRowMinHeight: 34,
                dataRowMaxHeight: isLight && textScale > 1.2 ? double.infinity : 44,
                columns: [
                  DataColumn(
                    label: Text('Local', style: headerStyle),
                    onSort: _onSort,
                  ),
                  DataColumn(
                    label: Text('Tipo', style: headerStyle),
                    onSort: _onSort,
                  ),
                  DataColumn(
                    label: Text('Prioridade', style: headerStyle),
                    onSort: _onSort,
                  ),
                  DataColumn(
                    label: Text('Nota', style: headerStyle),
                    onSort: _onSort,
                  ),
                  DataColumn(
                    label: Text('Sala', style: headerStyle),
                    onSort: _onSort,
                  ),
                  DataColumn(
                    label: Text('Descrição', style: headerStyle),
                    onSort: _onSort,
                  ),
                  DataColumn(
                    label: Text('Status', style: headerStyle),
                    onSort: _onSort,
                  ),
                  DataColumn(
                    label: Text('Prazo', style: headerStyle),
                    onSort: _onSort,
                  ),
                  DataColumn(
                    label: Text(
                      'Ordem',
                      style: isLight
                          ? headerStyle
                          : const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    onSort: _onSort,
                  ),
                ],
                rows: [
                  ..._displayedNotas.map((nota) {
                  final isSelected = _selectedNotaIds.contains(nota.id);
                  return DataRow(
                    selected: isSelected,
                    color: isLight
                        ? EntitySelectorDialogShell.rowColor(
                            context,
                            isSelected: isSelected,
                          )
                        : null,
                    onSelectChanged: (_) => _toggleNotaSelection(nota.id),
                    cells: [
                    // 1. Local
                  DataCell(
                    SizedBox(
                        width: 40,
                      child: Text(
                        nota.local ?? '-',
                          style: const TextStyle(fontSize: 11),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                    // 2. Tipo
                  DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
                        decoration: BoxDecoration(
                          color: colors.surfaceSecondary,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          nota.tipo ?? '-',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    ),
                    // 3. Prioridade
                    DataCell(
                      Text(
                        nota.textPrioridade ?? '-',
                        style: const TextStyle(fontSize: 11),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    // 4. Nota
                    DataCell(
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 95),
                        child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                            Flexible(
                              child: Text(
                          nota.nota,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                        ),
                            ),
                            const SizedBox(width: 6),
                        InkWell(
                          focusColor: isLight ? colors.focus : null,
                          onTap: () => _copiarNota(nota.nota),
                              child: Icon(
                                Icons.copy,
                                size: 14,
                                color: isLight ? colors.primary : Colors.blue,
                              ),
                        ),
                      ],
                    ),
                  ),
                    ),
                    // 5. Sala
                  DataCell(
                    SizedBox(
                        width: 55,
                      child: Text(
                        nota.sala ?? '-',
                          style: const TextStyle(fontSize: 11),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                    // 6. Descrição
                  DataCell(
                    SizedBox(
                        width: 150,
                      child: Text(
                        nota.descricao ?? '-',
                          style: const TextStyle(fontSize: 11),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                    // 7. Status
                  DataCell(
                      Container(
                        width: 55,
                        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
                        decoration: BoxDecoration(
                          color: colors.surfaceSecondary,
                          borderRadius: BorderRadius.circular(4),
                  ),
                      child: Text(
                          nota.statusUsuario ?? '-',
                          style: const TextStyle(fontSize: 11),
                          maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                    // 8. Prazo
                    DataCell(
                      _buildPrazoBadge(nota),
                    ),
                    // 9. Ordem
                    DataCell(Text(nota.ordem ?? '-', style: const TextStyle(fontSize: 11))),
                ],
              );
              }),
              if (_displayedNotas.length < _filteredNotas.length)
                DataRow(
                  cells: List.generate(
                    9,
                    (_) => const DataCell(
                    Center(
                      child: Padding(
                        padding: EdgeInsets.all(16.0),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      ),
      ),
      );
    }

  Widget _buildPrazoBadge(NotaSAP nota) {
    final isLight = _isLightTheme(context);
    final colors = EntitySelectorDialogShell.resolveColors(context);
    final dias = nota.diasRestantes;
    final venc = nota.dataVencimento;

    String label = '-';
    Color bg = colors.surfaceSecondary;
    Color fg = colors.textSecondary;
    Color? borderColor;

    if (dias != null) {
      if (dias < 0) {
        bg = colors.dangerBackground;
        fg = isLight ? TFPrimitiveColors.red700 : colors.danger;
        label = venc != null ? '${_formatDate(venc)} • Vencido' : 'Vencido';
      } else if (dias <= 2) {
        bg = colors.warningBackground;
        fg = isLight ? colors.warningForeground : colors.warning;
        borderColor = isLight ? colors.warning : null;
        label = venc != null ? '${_formatDate(venc)} • ${dias}d' : '${dias}d';
      } else {
        bg = colors.successBackground;
        fg = isLight ? TFPrimitiveColors.green700 : colors.success;
        label = venc != null ? '${_formatDate(venc)} • ${dias}d' : '${dias}d';
      }
    } else if (venc != null) {
      label = _formatDate(venc);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
        border: borderColor != null ? Border.all(color: borderColor) : null,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: fg,
          fontSize: 11,
        ),
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label) {
    final isLight = _isLightTheme(context);
    final colors = EntitySelectorDialogShell.resolveColors(context);
    final text = Text(
      label,
      style: TextStyle(
        fontSize: 12,
        color: colors.textSecondary,
      ),
      maxLines: isLight ? 1 : null,
      overflow: isLight ? TextOverflow.ellipsis : null,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: colors.textSecondary),
        const SizedBox(width: 4),
        if (isLight) Flexible(child: text) else text,
      ],
    );
  }
}
