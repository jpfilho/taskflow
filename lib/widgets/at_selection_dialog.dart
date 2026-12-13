import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../design_system/foundations/tf_colors.dart';
import 'package:flutter/services.dart';
import '../models/at.dart';
import '../utils/responsive.dart';
import '../utils/clipboard_helper.dart';
import 'common/sap_selector_dialog_shell.dart';

class ATSelectionDialog extends StatefulWidget {
  final List<AT> ats;
  final String title;
  final String? taskTarefa; // Nome da tarefa para contexto
  final String? taskLocal; // Local da tarefa para pré-filtrar

  const ATSelectionDialog({
    super.key,
    required this.ats,
    this.title = 'Selecionar AT',
    this.taskTarefa,
    this.taskLocal,
  });

  @override
  State<ATSelectionDialog> createState() => _ATSelectionDialogState();
}

class _ATSelectionDialogState extends State<ATSelectionDialog> {
  List<AT> _filteredATs = [];
  List<AT> _displayedATs = [];
  final Set<String> _selectedATIds = {}; // IDs das ats selecionadas
  String _searchQuery = '';
  String _viewMode = 'cards'; // 'cards', 'list', 'table'
  Set<String> _filterStatus = {};
  Set<String> _filterTipo = {};
  Set<String> _filterLocal = {};
  final int _itemsPerPage = 50;
  int _currentPage = 0;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.taskLocal != null && widget.taskLocal!.trim().isNotEmpty) {
      _filterLocal = {widget.taskLocal!.trim()};
    }
    _filteredATs = widget.ats;
    _applyFilters();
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
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent * 0.8) {
      _loadMoreItems();
    }
  }

  void _loadMoreItems() {
    final startIndex = _currentPage * _itemsPerPage;
    final endIndex = (startIndex + _itemsPerPage).clamp(0, _filteredATs.length);
    
    if (startIndex < _filteredATs.length) {
      setState(() {
        _displayedATs = _filteredATs.sublist(0, endIndex);
        _currentPage++;
      });
    }
  }

  void _applyFilters() {
    setState(() {
      _filteredATs = widget.ats.where((at) {
        // Filtro de pesquisa
        if (_searchQuery.isNotEmpty) {
          final query = _searchQuery.toLowerCase();
          final matchesSearch = 
              at.autorzTrab.toLowerCase().contains(query) ||
              (at.textoBreve != null && at.textoBreve!.toLowerCase().contains(query)) ||
              (at.localInstalacao != null && at.localInstalacao!.toLowerCase().contains(query)) ||
              (at.edificacao != null && at.edificacao!.toLowerCase().contains(query)) ||
              (at.cntrTrab != null && at.cntrTrab!.toLowerCase().contains(query)) ||
              (at.cen != null && at.cen!.toLowerCase().contains(query)) ||
              (at.si != null && at.si!.toLowerCase().contains(query));
          
          if (!matchesSearch) return false;
        }

        // Filtro de status (multiseleção)
        if (_filterStatus.isNotEmpty && (at.statusSistema == null || !_filterStatus.contains(at.statusSistema!))) {
          return false;
        }

        // Filtro de local (multiseleção; aceita contain ou match exato)
        if (_filterLocal.isNotEmpty) {
          final loc = (at.local != null && at.local!.isNotEmpty)
              ? at.local!
              : (at.localInstalacao ?? '');
          if (loc.isEmpty) return false;
          final locLower = loc.toLowerCase();
          final match = _filterLocal.any((f) => locLower.contains(f.toLowerCase()) || f.toLowerCase().contains(locLower));
          if (!match) return false;
        }

        return true;
      }).toList();
      _currentPage = 0;
      _displayedATs = [];
      _loadMoreItems();
    });
  }

  List<String> _getUniqueStatuses() {
    return widget.ats
        .where((o) => o.statusSistema != null)
        .map((o) => o.statusSistema!)
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _getUniqueTipos() {
    return []; // AT não tem tipo
  }

  List<String> _getUniqueLocais() {
    return widget.ats
        .where((o) =>
            (o.local != null && o.local!.isNotEmpty) ||
            (o.localInstalacao != null && o.localInstalacao!.isNotEmpty))
        .map((o) => (o.local != null && o.local!.isNotEmpty)
            ? o.local!
            : (o.localInstalacao ?? ''))
        .where((local) => local.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  bool _isClaroTheme(BuildContext context) {
    final theme = Theme.of(context);
    final colors = EntitySelectorDialogShell.resolveColors(context);
    return theme.brightness == Brightness.light &&
        theme.colorScheme.primary.toARGB32() !=
            TFPrimitiveColors.axiaBlue.toARGB32() &&
        colors.primary.toARGB32() != TFPrimitiveColors.axiaBlue.toARGB32() &&
        colors.background.toARGB32() != TFPrimitiveColors.axiaOffWhite.toARGB32();
  }

  ({Color background, Color foreground, Color? border}) _claroStatusStyle(
    String? status,
    TFSemanticColors colors,
  ) {
    if (status != null && status.contains('ABER')) {
      return (
        background: colors.warningBackground,
        foreground: colors.warningForeground,
        border: colors.warning,
      );
    }
    if (status != null && status.contains('CAPC')) {
      return (
        background: colors.info,
        foreground: colors.infoForeground,
        border: null,
      );
    }
    return (
      background: colors.textSecondary,
      foreground: colors.textInverse,
      border: null,
    );
  }

  Widget _buildMultiSelect({
    required String label,
    required Set<String> selected,
    required List<String> items,
  }) {
    final isClaro = _isClaroTheme(context);
    final colors = EntitySelectorDialogShell.resolveColors(context);
    final isActive = selected.isNotEmpty;
    final displayText = selected.isEmpty ? 'Todos' : selected.length == 1 ? selected.first : '${selected.length} selecionado(s)';
    return InkWell(
      onTap: () async {
        final result = await _showMultiSelectDialog(label, items, selected);
        if (result != null) {
          setState(() {
            selected
              ..clear()
              ..addAll(result);
            _applyFilters();
          });
        }
      },
      borderRadius: BorderRadius.circular(8),
      child: InputDecorator(
        decoration: isClaro
            ? InputDecoration(
                labelText: label,
                labelStyle: TextStyle(
                  color: isActive ? colors.primary : colors.textSecondary,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(
                    color: isActive ? colors.primary : colors.borderDefault,
                    width: isActive ? 1.4 : 1.0,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(
                    color: isActive ? colors.primary : colors.borderDefault,
                    width: isActive ? 1.4 : 1.0,
                  ),
                ),
                filled: true,
                fillColor: isActive
                    ? Color.alphaBlend(colors.selected, colors.surface)
                    : colors.surface,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
              )
            : InputDecoration(
                labelText: label,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                filled: true,
                fillColor: colors.surface,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          mainAxisSize: MainAxisSize.max,
          children: [
            Expanded(
              child: Text(
                displayText,
                style: isClaro
                    ? TextStyle(
                        fontSize: 14,
                        color: colors.textPrimary,
                        fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                      )
                    : const TextStyle(fontSize: 14),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
            Icon(
              Icons.arrow_drop_down,
              color: isClaro
                  ? (isActive ? colors.primary : colors.textSecondary)
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(BuildContext context, String? status) {
    final isClaro = _isClaroTheme(context);
    final colors = EntitySelectorDialogShell.resolveColors(context);
    final claroStatus = isClaro ? _claroStatusStyle(status, colors) : null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isClaro ? claroStatus!.background : _getStatusColor(status),
        borderRadius: BorderRadius.circular(4),
        border: isClaro && claroStatus!.border != null
            ? Border.all(color: claroStatus.border!)
            : null,
      ),
      child: Text(
        status ?? '-',
        style: TextStyle(
          color: isClaro ? claroStatus!.foreground : Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  String _formatDateRange(AT at) {
    if (at.dataInicio != null && at.dataFim != null) {
      return '${_formatDate(at.dataInicio!)} - ${_formatDate(at.dataFim!)}';
    }
    if (at.dataInicio != null) {
      return 'Início: ${_formatDate(at.dataInicio!)}';
    }
    if (at.dataFim != null) {
      return 'Fim: ${_formatDate(at.dataFim!)}';
    }
    return '-';
  }

  Future<Set<String>?> _showMultiSelectDialog(
    String title,
    List<String> options,
    Set<String> current,
  ) async {
    final isClaro = _isClaroTheme(context);
    final temp = {...current};
    String searchQuery = '';
    return showDialog<Set<String>>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            final filtered = searchQuery.isEmpty
                ? options
                : options
                    .where((o) => o.toLowerCase().contains(searchQuery.toLowerCase()))
                    .toList();
            final colors = EntitySelectorDialogShell.resolveColors(context);
            final mq = MediaQuery.of(context);
            final dialogWidth = isClaro
                ? math.min(360.0, math.max(220.0, mq.size.width - 64.0))
                : 320.0;
            final availableHeight = math.max(
              0.0,
              mq.size.height - mq.viewInsets.bottom,
            );
            final contentMaxHeight = math.max(120.0, availableHeight - 210.0);

            final Widget dialogBody = SizedBox(
              width: dialogWidth,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    autofocus: true,
                    style: isClaro
                        ? TextStyle(color: colors.textPrimary, fontSize: 14)
                        : null,
                    decoration: isClaro
                        ? EntitySelectorDialogShell.searchDecoration(
                            context,
                            hintText: 'Pesquisar...',
                          ).copyWith(
                            hintStyle: TextStyle(
                              color: colors.textSecondary,
                              fontSize: 13.5,
                            ),
                          )
                        : const InputDecoration(
                            hintText: 'Pesquisar...',
                            prefixIcon: Icon(Icons.search),
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                    onChanged: (v) => setStateDialog(() => searchQuery = v),
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: filtered
                          .map(
                            (opt) => CheckboxListTile(
                              dense: true,
                              activeColor: isClaro ? colors.primary : null,
                              checkColor:
                                  isClaro ? colors.primaryForeground : null,
                              side: isClaro
                                  ? BorderSide(
                                      color: colors.textSecondary,
                                      width: 1.5,
                                    )
                                  : null,
                              value: temp.contains(opt),
                              title: Text(
                                opt,
                                style: isClaro
                                    ? TextStyle(color: colors.textPrimary)
                                    : null,
                              ),
                              onChanged: (checked) {
                                setStateDialog(() {
                                  if (checked == true) {
                                    temp.add(opt);
                                  } else {
                                    temp.remove(opt);
                                  }
                                });
                              },
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ],
              ),
            );

            return AlertDialog(
              backgroundColor: isClaro ? colors.surfaceElevated : null,
              surfaceTintColor: isClaro ? Colors.transparent : null,
              insetPadding: isClaro
                  ? const EdgeInsets.symmetric(horizontal: 16, vertical: 16)
                  : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
              shape: isClaro
                  ? RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: colors.borderDefault),
                    )
                  : null,
              title: Text(
                'Selecionar $title',
                style: isClaro
                    ? TextStyle(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w700,
                      )
                    : null,
              ),
              content: isClaro
                  ? ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: dialogWidth,
                        maxHeight: contentMaxHeight,
                      ),
                      child: dialogBody,
                    )
                  : dialogBody,
              actions: [
                TextButton(
                  style: isClaro
                      ? TextButton.styleFrom(
                          foregroundColor: colors.textPrimary,
                        )
                      : null,
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancelar'),
                ),
                TextButton(
                  style: isClaro
                      ? TextButton.styleFrom(foregroundColor: colors.primary)
                      : null,
                  onPressed: () => Navigator.of(context).pop(temp),
                  child: const Text('Aplicar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Color _getStatusColor(String? status) {
    if (status == null) return Colors.grey;
    if (status.contains('ABER')) return Colors.orange;
    if (status.contains('CAPC')) return Colors.blue;
    return Colors.grey;
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = EntitySelectorDialogShell.resolveColors(context);
    final isMobile = Responsive.isMobile(context);
    final isClaro = _isClaroTheme(context);
    final mediaQuery = MediaQuery.of(context);
    final textScale = mediaQuery.textScaler.scale(1.0);
    final isKeyboardOpen = mediaQuery.viewInsets.bottom > 0;
    final useCompactClaroLayout =
        isClaro && (isMobile || textScale > 1.15 || isKeyboardOpen);
    final hasActiveFilters = _filterStatus.isNotEmpty ||
        _filterTipo.isNotEmpty ||
        _filterLocal.isNotEmpty ||
        _searchQuery.isNotEmpty;

    void clearAllFilters() {
      setState(() {
        _searchQuery = '';
        if (isClaro) {
          _searchController.clear();
        }
        _filterStatus = {};
        _filterTipo = {};
        _filterLocal = {};
        _applyFilters();
      });
    }

    final searchDecoration = EntitySelectorDialogShell.searchDecoration(
      context,
      hintText: 'Pesquisar at, texto breve, local, objeto...',
      suffixIcon: _searchQuery.isNotEmpty
          ? IconButton(
              icon: Icon(Icons.clear, color: colors.textSecondary),
              onPressed: () {
                setState(() {
                  _searchQuery = '';
                  if (isClaro) {
                    _searchController.clear();
                  }
                  _applyFilters();
                });
              },
            )
          : null,
    );

    final viewModeSwitcher = Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.borderDefault),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildViewButton(Icons.view_module, 'cards'),
          _buildViewButton(Icons.view_list, 'list'),
          _buildViewButton(Icons.table_chart, 'table'),
        ],
      ),
    );

    final progressText = Text(
      '${_displayedATs.length}${_displayedATs.length < _filteredATs.length ? '+' : ''} de ${_filteredATs.length} ats (${widget.ats.length} total)',
      style: TextStyle(
        fontSize: 12,
        color: colors.textSecondary,
        fontWeight: FontWeight.w500,
      ),
    );

    final clearFiltersButton = TextButton.icon(
      onPressed: clearAllFilters,
      icon: const Icon(Icons.clear, size: 16),
      label: const Text('Limpar filtros'),
      style: TextButton.styleFrom(
        foregroundColor: isClaro ? colors.primary : null,
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 4,
        ),
        tapTargetSize:
            useCompactClaroLayout ? MaterialTapTargetSize.shrinkWrap : null,
        visualDensity: useCompactClaroLayout ? VisualDensity.compact : null,
      ),
    );

    Widget searchAndFiltersContent = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: isClaro ? _searchController : null,
          autofocus: true,
          style: TextStyle(color: colors.textPrimary, fontSize: 14),
          decoration: isClaro
              ? searchDecoration.copyWith(
                  hintStyle: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 13.5,
                  ),
                )
              : searchDecoration,
          onChanged: (value) {
            setState(() {
              _searchQuery = value;
              _applyFilters();
            });
          },
        ),
        const SizedBox(height: 10),
        isMobile
            ? (isClaro
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _buildMultiSelect(
                              label: 'Status',
                              selected: _filterStatus,
                              items: _getUniqueStatuses(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildMultiSelect(
                              label: 'Tipo',
                              selected: _filterTipo,
                              items: _getUniqueTipos(),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _buildMultiSelect(
                              label: 'Local',
                              selected: _filterLocal,
                              items: _getUniqueLocais(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          viewModeSwitcher,
                        ],
                      ),
                    ],
                  )
                : Column(
                    children: [
                      _buildMultiSelect(label: 'Status', selected: _filterStatus, items: _getUniqueStatuses()),
                      const SizedBox(height: 8),
                      _buildMultiSelect(label: 'Tipo', selected: _filterTipo, items: _getUniqueTipos()),
                      const SizedBox(height: 8),
                      _buildMultiSelect(label: 'Local', selected: _filterLocal, items: _getUniqueLocais()),
                      const SizedBox(height: 8),
                      viewModeSwitcher,
                    ],
                  ))
            : Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: _buildMultiSelect(label: 'Status', selected: _filterStatus, items: _getUniqueStatuses()),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: _buildMultiSelect(label: 'Tipo', selected: _filterTipo, items: _getUniqueTipos()),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 3,
                    child: _buildMultiSelect(label: 'Local', selected: _filterLocal, items: _getUniqueLocais()),
                  ),
                  const SizedBox(width: 8),
                  viewModeSwitcher,
                ],
              ),
        const SizedBox(height: 8),
        if (useCompactClaroLayout)
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                progressText,
                if (hasActiveFilters) clearFiltersButton,
              ],
            ),
          )
        else
          Row(
            children: [
              progressText,
              const Spacer(),
              if (hasActiveFilters) clearFiltersButton,
            ],
          ),
      ],
    );

    if (useCompactClaroLayout) {
      final availableHeight = math.max(
        0.0,
        mediaQuery.size.height - mediaQuery.viewInsets.bottom,
      );
      final dialogInsetVertical = isMobile ? 24.0 : 48.0;
      final effectiveDialogHeight = math.min(
        EntitySelectorDialogShell.preferredHeight(context),
        math.max(0.0, availableHeight - dialogInsetVertical),
      );
      final estimatedHeaderHeight =
          (isMobile ? 24.0 : 28.0) +
          ((isMobile ? 15.0 : 17.0) + (widget.taskTarefa != null ? 14.0 : 0.0)) *
              math.max(1.0, textScale) *
              1.35 +
          8.0;
      final estimatedFooterHeight =
          20.0 + (textScale > 1.15 ? 168.0 : 104.0);
      final minBodyHeight = isKeyboardOpen ? 96.0 : 180.0;
      final maxFiltersHeight = math.max(
        56.0,
        effectiveDialogHeight -
            estimatedHeaderHeight -
            estimatedFooterHeight -
            minBodyHeight -
            20.0,
      );
      searchAndFiltersContent = ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxFiltersHeight),
        child: SingleChildScrollView(
          child: searchAndFiltersContent,
        ),
      );
    }

    final cancelButton = OutlinedButton(
      style: OutlinedButton.styleFrom(
        backgroundColor: isClaro ? colors.surface : colors.surfaceSecondary,
        foregroundColor: colors.textPrimary,
        side: BorderSide(color: colors.borderStrong, width: 1.2),
        padding: EdgeInsets.symmetric(
          horizontal: useCompactClaroLayout ? 14 : 16,
          vertical: useCompactClaroLayout && isKeyboardOpen ? 8 : 10,
        ),
        textStyle: (Theme.of(context).textTheme.labelLarge ??
                const TextStyle())
            .copyWith(fontWeight: FontWeight.w600),
      ),
      onPressed: () => Navigator.of(context).pop<List<AT>>(null),
      child: const Text('Cancelar'),
    );

    final addButton = ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? TFPrimitiveColors.blue600
            : colors.primary,
        foregroundColor: colors.primaryForeground,
        disabledBackgroundColor: isClaro ? colors.disabled : null,
        disabledForegroundColor: isClaro ? colors.textSecondary : null,
        padding: useCompactClaroLayout
            ? EdgeInsets.symmetric(
                horizontal: 14,
                vertical: isKeyboardOpen ? 8 : 10,
              )
            : null,
      ),
      onPressed: _selectedATIds.isEmpty
          ? null
          : () {
              final selectedATs = widget.ats
                  .where((o) => _selectedATIds.contains(o.id))
                  .toList();
              Navigator.of(context).pop<List<AT>>(selectedATs);
            },
      child: Text(
        'Adicionar ${_selectedATIds.isEmpty ? '' : '(${_selectedATIds.length})'}',
      ),
    );

    final Widget emptyColumn = Column(
      mainAxisSize: isClaro ? MainAxisSize.min : MainAxisSize.max,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.search_off,
          size: isClaro && isKeyboardOpen ? 36 : 56,
          color: isClaro ? colors.textSecondary : colors.textMuted,
        ),
        const SizedBox(height: 12),
        Text(
          'Nenhuma at encontrada',
          textAlign: isClaro ? TextAlign.center : null,
          style: TextStyle(
            fontSize: 15,
            color: colors.textSecondary,
          ),
        ),
        if (hasActiveFilters)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: TextButton(
              style: isClaro
                  ? TextButton.styleFrom(foregroundColor: colors.primary)
                  : null,
              onPressed: clearAllFilters,
              child: const Text('Limpar filtros'),
            ),
          ),
      ],
    );

    final Widget emptyState = isClaro
        ? LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: math.max(0.0, constraints.maxHeight - 24),
                  ),
                  child: Center(child: emptyColumn),
                ),
              );
            },
          )
        : Center(child: emptyColumn);

    final Widget footerContent = useCompactClaroLayout
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${_selectedATIds.length} at(ns) selecionada(s)',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              SizedBox(height: isKeyboardOpen ? 6 : 8),
              Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  cancelButton,
                  addButton,
                ],
              ),
            ],
          )
        : Row(
            children: [
              Expanded(
                child: Text(
                  '${_selectedATIds.length} at(ns) selecionada(s)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: colors.textSecondary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              cancelButton,
              const SizedBox(width: 8),
              addButton,
            ],
          );

    return EntitySelectorDialogShell(
      title: widget.title,
      subtitle: widget.taskTarefa != null ? 'Tarefa: ${widget.taskTarefa}' : null,
      icon: Icons.verified_user_outlined,
      maxWidth: EntitySelectorDialogShell.preferredWidth(context),
      maxHeight: EntitySelectorDialogShell.preferredHeight(context),
      searchAndFilters: searchAndFiltersContent,
      body: _filteredATs.isEmpty ? emptyState : _buildATsView(),
      footer: footerContent,
    );
  }

  void _toggleATSelection(String atId) {
    setState(() {
      if (_selectedATIds.contains(atId)) {
        _selectedATIds.remove(atId);
      } else {
        _selectedATIds.add(atId);
      }
    });
  }

  Future<void> _copiarAT(String texto) async {
    await ClipboardHelper.copyAndNotify(
      context,
      texto,
      successMessage: 'AT copiada!',
      errorMessage: 'Não foi possível copiar a AT.',
      duration: const Duration(seconds: 1),
    );
  }

  Widget _buildViewButton(IconData icon, String mode) {
    final colors = EntitySelectorDialogShell.resolveColors(context);
    final isSelected = _viewMode == mode;
    return InkWell(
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
  }

  Widget _buildATsView() {
    if (_viewMode == 'list') {
      return _buildListView();
    } else if (_viewMode == 'table') {
      return _buildTableView();
    } else {
      return _buildCardsView();
    }
  }

  Widget _buildCardsView() {
    final isClaro = _isClaroTheme(context);
    final colors = EntitySelectorDialogShell.resolveColors(context);
    final isMobile = Responsive.isMobile(context);
    final textScale = MediaQuery.of(context).textScaler.scale(1.0);
    final stackCardHeader = isClaro && (isMobile || textScale > 1.15);
    final selectedCardSurface =
        Color.alphaBlend(colors.selected, colors.surface);

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: _displayedATs.length + (_displayedATs.length < _filteredATs.length ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= _displayedATs.length) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(16.0),
              child: CircularProgressIndicator(),
            ),
          );
        }
        final at = _displayedATs[index];
        final isSelected = _selectedATIds.contains(at.id);
        final statusBadge = _buildStatusBadge(context, at.statusSistema);

        final Widget? localText = at.localInstalacao != null
            ? Text(
                at.localInstalacao!,
                style: TextStyle(
                  color: isClaro ? colors.textSecondary : Colors.grey[700],
                  fontSize: 12,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              )
            : null;

        final Widget? localBadge = localText != null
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
                      color: isClaro ? colors.textSecondary : Colors.grey[700],
                    ),
                    const SizedBox(width: 4),
                    if (isClaro) Flexible(child: localText) else localText,
                  ],
                ),
              )
            : null;

        final copyButton = IconButton(
          icon: Icon(
            Icons.copy,
            size: 18,
            color: isClaro ? colors.primary : Colors.blue,
          ),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          onPressed: () => _copiarAT(at.autorzTrab),
          tooltip: 'Copiar AT',
        );

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: isClaro ? (isSelected ? 2 : 1) : 2,
          color: isSelected
              ? (isClaro ? selectedCardSurface : colors.selected)
              : colors.surface,
          shape: isClaro
              ? RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(
                    color: isSelected ? colors.primary : colors.borderSubtle,
                    width: isSelected ? 1.5 : 1.0,
                  ),
                )
              : null,
          child: InkWell(
            onTap: () => _toggleATSelection(at.id),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (stackCardHeader) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              statusBadge,
                              if (localBadge != null) localBadge,
                            ],
                          ),
                        ),
                        if (isSelected)
                          Padding(
                            padding: const EdgeInsets.only(left: 6, top: 2),
                            child: Icon(
                              Icons.check_circle,
                              size: 18,
                              color: colors.primary,
                            ),
                          ),
                        const SizedBox(width: 4),
                        copyButton,
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'AT: ${at.autorzTrab}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: colors.textPrimary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ] else
                    Row(
                      children: [
                        statusBadge,
                        if (localBadge != null) ...[
                          const SizedBox(width: 8),
                          if (isClaro)
                            Flexible(child: localBadge)
                          else
                            localBadge,
                        ],
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'AT: ${at.autorzTrab}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: isClaro ? colors.textPrimary : null,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isClaro && isSelected) ...[
                          const SizedBox(width: 4),
                          Icon(
                            Icons.check_circle,
                            size: 18,
                            color: colors.primary,
                          ),
                        ],
                        copyButton,
                      ],
                    ),
                  const SizedBox(height: 8),
                  if (at.textoBreve != null)
                    Text(
                      at.textoBreve!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        color: isClaro ? colors.textSecondary : Colors.grey[700],
                      ),
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    children: [
                      if (at.statusSistema != null)
                        _buildInfoChip(Icons.category, at.statusSistema!),
                      if (at.edificacao != null)
                        _buildInfoChip(Icons.location_city, at.edificacao!),
                      if (at.cntrTrab != null)
                        _buildInfoChip(Icons.work, 'CT: ${at.cntrTrab}'),
                      if (at.cen != null)
                        _buildInfoChip(Icons.category, 'CEN: ${at.cen}'),
                      if (at.statusUsuario != null)
                        _buildInfoChip(Icons.person, at.statusUsuario!),
                    ],
                  ),
                  if (at.dataInicio != null || at.dataFim != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.calendar_today,
                          size: 16,
                          color: isClaro ? colors.textSecondary : Colors.grey[600],
                        ),
                        const SizedBox(width: 4),
                        if (isClaro)
                          Expanded(
                            child: Text(
                              _formatDateRange(at),
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.textSecondary,
                              ),
                            ),
                          )
                        else
                          Text(
                            _formatDateRange(at),
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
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
    final isClaro = _isClaroTheme(context);
    final colors = EntitySelectorDialogShell.resolveColors(context);
    final selectedTileSurface =
        Color.alphaBlend(colors.selected, colors.surface);

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(8),
      itemCount: _displayedATs.length + (_displayedATs.length < _filteredATs.length ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= _displayedATs.length) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(16.0),
              child: CircularProgressIndicator(),
            ),
          );
        }
        final at = _displayedATs[index];
        final isSelected = _selectedATIds.contains(at.id);
        final claroStatus = isClaro
            ? _claroStatusStyle(at.statusSistema, colors)
            : null;
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: isClaro
                ? claroStatus!.background
                : _getStatusColor(at.statusSistema),
            child: isClaro
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        at.statusSistema ?? '?',
                        maxLines: 1,
                        style: TextStyle(
                          color: claroStatus!.foreground,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  )
                : Text(
                    at.statusSistema ?? '?',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
          title: Text(
            'AT: ${at.autorzTrab}',
            style: TextStyle(
              fontWeight: FontWeight.w500,
              color: isClaro ? colors.textPrimary : null,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (at.localInstalacao != null)
                Text(
                  'Local: ${at.localInstalacao}',
                  style: TextStyle(
                    fontSize: 11,
                    color: isClaro ? colors.textSecondary : Colors.grey[700],
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              if (at.textoBreve != null)
                Text(
                  at.textoBreve!,
                  style: isClaro ? TextStyle(color: colors.textPrimary) : null,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              if (at.dataInicio != null || at.dataFim != null)
                Text(
                  _formatDateRange(at),
                  style: TextStyle(
                    fontSize: 11,
                    color: isClaro ? colors.textSecondary : Colors.grey[600],
                  ),
                  maxLines: isClaro ? 1 : null,
                  overflow: isClaro ? TextOverflow.ellipsis : null,
                ),
            ],
          ),
          trailing: isSelected
              ? Icon(
                  Icons.check_circle,
                  color: isClaro ? colors.primary : Colors.blue,
                )
              : Icon(
                  Icons.chevron_right,
                  color: isClaro ? colors.textSecondary : null,
                ),
          selected: isSelected,
          selectedTileColor: isClaro ? selectedTileSurface : colors.selected,
          onTap: () => _toggleATSelection(at.id),
        );
      },
    );
  }

  Widget _buildTableView() {
    final isClaro = _isClaroTheme(context);
    final colors = EntitySelectorDialogShell.resolveColors(context);
    final textScale = MediaQuery.of(context).textScaler.scale(1.0);
    final scaleTableRows = isClaro && textScale > 1.15;
    final headerStyle = EntitySelectorDialogShell.tableHeaderTextStyle(context);
    return Scrollbar(
      controller: _scrollController,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _scrollController,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: MediaQuery.of(context).size.width * 0.80,
            ),
            child: EntitySelectorDialogShell.wrapSelectorTable(
              context,
              child: DataTable(
                border: EntitySelectorDialogShell.tableBorder(context),
                columnSpacing: 18,
                horizontalMargin: 12,
                headingRowHeight:
                    scaleTableRows ? (38.0 * textScale).clamp(38.0, 56.0) : 38,
                dataRowMinHeight:
                    scaleTableRows ? (34.0 * textScale).clamp(34.0, 56.0) : 34,
                dataRowMaxHeight:
                    scaleTableRows ? (44.0 * textScale).clamp(44.0, 80.0) : 44,
                columns: [
                  DataColumn(label: Text('Status', style: headerStyle)),
                  DataColumn(label: Text('Local', style: headerStyle)),
                  DataColumn(label: Text('AT', style: headerStyle)),
                  DataColumn(label: Text('Tipo', style: headerStyle)),
                  DataColumn(label: Text('Texto Breve', style: headerStyle)),
                  DataColumn(label: Text('Edificação', style: headerStyle)),
                  DataColumn(label: Text('Data Início', style: headerStyle)),
                  DataColumn(label: Text('Data Fim', style: headerStyle)),
                  DataColumn(label: Text('Status Usuário', style: headerStyle)),
                  DataColumn(label: Text('Centro Trabalho', style: headerStyle)),
                ],
                rows: [
                  ..._displayedATs.map((at) {
                  final isSelected = _selectedATIds.contains(at.id);
                  return DataRow(
                    selected: isSelected,
                    color: EntitySelectorDialogShell.rowColor(
                      context,
                      isSelected: isSelected,
                    ),
                  onSelectChanged: (_) => _toggleATSelection(at.id),
                  cells: [
                DataCell(_buildStatusBadge(context, at.statusSistema)),
                DataCell(
                  SizedBox(
                    width: 150,
                    child: Text(
                      at.localInstalacao ?? '-',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                DataCell(
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        at.autorzTrab,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: isClaro ? colors.textPrimary : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () => _copiarAT(at.autorzTrab),
                        child: Icon(
                          Icons.copy,
                          size: 16,
                          color: isClaro ? colors.primary : Colors.blue,
                        ),
                      ),
                    ],
                  ),
                ),
                DataCell(
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: colors.surfaceSecondary,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      at.statusSistema ?? '-',
                      style: isClaro
                          ? TextStyle(color: colors.textPrimary)
                          : null,
                    ),
                  ),
                ),
                DataCell(
                  SizedBox(
                    width: 200,
                    child: Text(
                      at.textoBreve ?? '-',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                DataCell(
                  SizedBox(
                    width: 150,
                    child: Text(
                      at.edificacao ?? '-',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                DataCell(
                  Text(at.dataInicio != null ? _formatDate(at.dataInicio!) : '-'),
                ),
                DataCell(
                  Text(at.dataFim != null ? _formatDate(at.dataFim!) : '-'),
                ),
                DataCell(Text(at.statusUsuario ?? '-')),
                DataCell(Text(at.cntrTrab ?? '-')),
              ],
            );
            }),
            if (_displayedATs.length < _filteredATs.length)
              DataRow(
                cells: isClaro
                    ? [
                        DataCell(
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colors.primary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        ...List.generate(
                          9,
                          (_) => const DataCell(SizedBox.shrink()),
                        ),
                      ]
                    : List.generate(10, (_) => const DataCell(
                        Center(
                          child: Padding(
                            padding: EdgeInsets.all(16.0),
                            child: CircularProgressIndicator(),
                          ),
                        ),
                      )),
              ),
          ],
        ),
      ),
    ),
    ),
    ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label) {
    final isClaro = _isClaroTheme(context);
    final colors = EntitySelectorDialogShell.resolveColors(context);
    final labelText = Text(
      label,
      style: TextStyle(
        fontSize: 12,
        color: colors.textSecondary,
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: colors.textSecondary),
        const SizedBox(width: 4),
        if (isClaro) Flexible(child: labelText) else labelText,
      ],
    );
  }
}
