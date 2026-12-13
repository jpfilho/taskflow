import 'package:flutter/material.dart';
import '../design_system/foundations/tf_colors.dart';
import '../models/ordem.dart';
import '../utils/responsive.dart';
import '../utils/clipboard_helper.dart';
import 'multi_select_filter_dialog.dart';
import 'common/sap_selector_dialog_shell.dart';

class OrdemSelectionDialog extends StatefulWidget {
  final List<Ordem> ordens;
  final String title;
  final String? taskTarefa; // Nome da tarefa para contexto
  final String? taskLocal; // Local da tarefa para pré-filtrar

  const OrdemSelectionDialog({
    super.key,
    required this.ordens,
    this.title = 'Selecionar Ordem',
    this.taskTarefa,
    this.taskLocal,
  });

  @override
  State<OrdemSelectionDialog> createState() => _OrdemSelectionDialogState();
}

class _OrdemSelectionDialogState extends State<OrdemSelectionDialog> {
  List<Ordem> _filteredOrdens = [];
  List<Ordem> _displayedOrdens = [];
  final Set<String> _selectedOrdemIds = {}; // IDs das ordens selecionadas
  String _searchQuery = '';
  String _viewMode = 'cards'; // 'cards', 'list', 'table'
  final Set<String> _filterStatusUsuario = {};
  final Set<String> _filterTipo = {};
  final Set<String> _filterLocal = {};
  final Set<String> _filterSala = {};
  final Set<String> _filterOrdem = {};
  bool _filtersExpanded = false;
  final int _itemsPerPage = 50;
  int _currentPage = 0;
  final ScrollController _scrollController = ScrollController();
  final ScrollController _horizontalScrollController = ScrollController();
  final ScrollController _filtersScrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  bool _isLightTheme(BuildContext context) {
    final theme = Theme.of(context);
    return theme.brightness == Brightness.light &&
        theme.colorScheme.primary.toARGB32() !=
            TFPrimitiveColors.axiaBlue.toARGB32();
  }

  @override
  void initState() {
    super.initState();
    if (widget.taskLocal != null && widget.taskLocal!.trim().isNotEmpty) {
      // Segue a mesma estratégia do formulário de notas: filtra usando a busca,
      // em vez de depender apenas do dropdown de local.
      _searchQuery = widget.taskLocal!.trim();
    }
    _searchController.text = _searchQuery;
    _filteredOrdens = widget.ordens;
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
    final endIndex = (startIndex + _itemsPerPage).clamp(0, _filteredOrdens.length);
    
    if (startIndex < _filteredOrdens.length) {
      setState(() {
        _displayedOrdens = _filteredOrdens.sublist(0, endIndex);
        _currentPage++;
      });
    }
  }

  void _applyFilters() {
    setState(() {
      _filteredOrdens = widget.ordens.where((ordem) {
        // Filtro de pesquisa
        if (_searchQuery.isNotEmpty) {
          final query = _searchQuery.toLowerCase();
          final matchesSearch = 
              ordem.ordem.toLowerCase().contains(query) ||
              (ordem.textoBreve != null && ordem.textoBreve!.toLowerCase().contains(query)) ||
              ((ordem.local != null && ordem.local!.toLowerCase().contains(query)) ||
              (ordem.localInstalacao != null && ordem.localInstalacao!.toLowerCase().contains(query))) ||
              (ordem.denominacaoLocalInstalacao != null && ordem.denominacaoLocalInstalacao!.toLowerCase().contains(query)) ||
              (ordem.denominacaoObjeto != null && ordem.denominacaoObjeto!.toLowerCase().contains(query)) ||
              (ordem.codigoSI != null && ordem.codigoSI!.toLowerCase().contains(query));
          
          if (!matchesSearch) return false;
        }

        // Filtro de status
        if (_filterStatusUsuario.isNotEmpty &&
            (ordem.statusUsuario == null ||
                !_filterStatusUsuario.contains(
                    ordem.statusUsuario!.substring(0, ordem.statusUsuario!.length >= 4 ? 4 : ordem.statusUsuario!.length)))) {
          return false;
        }

        // Filtro de tipo
        if (_filterTipo.isNotEmpty && (ordem.tipo == null || !_filterTipo.contains(ordem.tipo!))) {
          return false;
        }

        // Filtro de sala
        if (_filterSala.isNotEmpty && (ordem.sala == null || !_filterSala.contains(ordem.sala!))) {
          return false;
        }

        // Filtro de ordem
        if (_filterOrdem.isNotEmpty && !_filterOrdem.contains(ordem.ordem)) {
          return false;
        }

        // Filtro de local (usar campo 'local' mapeado se disponível)
        if (_filterLocal.isNotEmpty) {
          final localParaFiltro = (ordem.local != null && ordem.local!.isNotEmpty) 
              ? ordem.local 
              : ordem.localInstalacao;
          if (localParaFiltro == null || !_filterLocal.contains(localParaFiltro)) {
            return false;
          }
        }

        return true;
      }).toList();

      // Ordenar pela data de tolerância (mais antigas primeiro; nulos por último)
      _filteredOrdens.sort((a, b) {
        if (a.tolerancia == null && b.tolerancia == null) return 0;
        if (a.tolerancia == null) return 1;
        if (b.tolerancia == null) return -1;
        return a.tolerancia!.compareTo(b.tolerancia!);
      });
      // Resetar paginação quando filtrar
      _currentPage = 0;
      _displayedOrdens = [];
      _loadMoreItems();
    });
  }

  List<String> _getUniqueStatusesUsuario() {
    final base = _filteredOrdens.isNotEmpty ? _filteredOrdens : widget.ordens;
    return base
        .where((o) => o.statusUsuario != null && o.statusUsuario!.isNotEmpty)
        .map((o) => o.statusUsuario!.substring(0, o.statusUsuario!.length >= 4 ? 4 : o.statusUsuario!.length))
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _getUniqueTipos() {
    final base = _filteredOrdens.isNotEmpty ? _filteredOrdens : widget.ordens;
    return base
        .where((o) => o.tipo != null)
        .map((o) => o.tipo!)
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _getUniqueLocais() {
    // Usar o campo 'local' (mapeado) se disponível, senão usar 'localInstalacao'
    final base = _filteredOrdens.isNotEmpty ? _filteredOrdens : widget.ordens;
    return base
        .where((o) => (o.local != null && o.local!.isNotEmpty) || (o.localInstalacao != null && o.localInstalacao!.isNotEmpty))
        .map((o) => (o.local != null && o.local!.isNotEmpty) ? o.local! : (o.localInstalacao ?? ''))
        .where((local) => local.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _getUniqueSalas() {
    final base = _filteredOrdens.isNotEmpty ? _filteredOrdens : widget.ordens;
    return base
        .where((o) => o.sala != null && o.sala!.isNotEmpty)
        .map((o) => o.sala!)
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _getUniqueOrdens() {
    final base = _filteredOrdens.isNotEmpty ? _filteredOrdens : widget.ordens;
    return base.map((o) => o.ordem).toSet().toList()..sort();
  }

  Color _getStatusColor(String? status) {
    if (status == null) return Colors.grey;
    if (status.contains('ABER')) return Colors.orange;
    if (status.contains('CAPC')) return Colors.blue;
    return Colors.grey;
  }

  Color _statusBg(String? status, TFSemanticColors colors, bool isLight) {
    if (!isLight) return _getStatusColor(status);
    if (status != null && status.contains('ABER')) return colors.warning;
    if (status != null && status.contains('CAPC')) return colors.info;
    return colors.textSecondary;
  }

  Color _statusFg(String? status, TFSemanticColors colors, bool isLight) {
    if (!isLight) return Colors.white;
    if (status != null && status.contains('ABER')) return colors.warningForeground;
    if (status != null && status.contains('CAPC')) return colors.infoForeground;
    return colors.textInverse;
  }

  String _statusUsuarioShort(String? status) {
    if (status == null) return '-';
    return status.substring(0, status.length >= 4 ? 4 : status.length);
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
      _filterStatusUsuario.clear();
      _filterTipo.clear();
      _filterLocal.clear();
      _filterSala.clear();
      _filterOrdem.clear();
      _applyFilters();
    });
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Future<void> _copiarOrdem(String texto) async {
    await ClipboardHelper.copyAndNotify(
      context,
      texto,
      successMessage: 'Ordem copiada!',
      errorMessage: 'Não foi possível copiar a ordem.',
      duration: const Duration(seconds: 1),
    );
  }

  Widget _buildPrazoWithDateBadge(Ordem ordem) {
    final isLight = _isLightTheme(context);
    final colors = EntitySelectorDialogShell.resolveColors(context);
    if (ordem.tolerancia == null) {
      return Text(
        '-',
        style: TextStyle(
          color: isLight ? colors.textSecondary : Colors.grey,
          fontSize: 11,
        ),
      );
    }

    final data = _formatDate(ordem.tolerancia!);
    final hoje = DateTime.now();
    final hojeSemHora = DateTime(hoje.year, hoje.month, hoje.day);
    final prazoSemHora = DateTime(ordem.tolerancia!.year, ordem.tolerancia!.month, ordem.tolerancia!.day);
    final diasRestantes = prazoSemHora.difference(hojeSemHora).inDays;

    Color badgeColor;
    Color textColor;

    if (diasRestantes <= 0) {
      badgeColor = isLight ? colors.textPrimary : Colors.black;
      textColor = isLight ? colors.textInverse : Colors.white;
    } else if (diasRestantes <= 30) {
      badgeColor = isLight ? colors.danger : Colors.red;
      textColor = isLight ? colors.dangerForeground : Colors.white;
    } else if (diasRestantes <= 90) {
      badgeColor = isLight ? colors.warning : (Colors.yellow[700] ?? Colors.amber);
      textColor = isLight ? colors.warningForeground : Colors.black;
    } else {
      badgeColor = isLight ? colors.info : Colors.blue;
      textColor = isLight ? colors.infoForeground : Colors.white;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: badgeColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // data
          Text(
            data,
            style: TextStyle(
              color: textColor,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 8),
          // dias
          Text(
            diasRestantes < 0
                ? '$diasRestantes dias'
                : diasRestantes == 0
                    ? 'Vence hoje'
                    : diasRestantes == 1
                        ? '1 dia'
                        : '$diasRestantes dias',
            style: TextStyle(
              color: textColor,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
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
    final statusesUsuario = _getUniqueStatusesUsuario();
    final tipos = _getUniqueTipos();
    final locais = _getUniqueLocais();
    final salas = _getUniqueSalas();
    final ordensUnicas = _getUniqueOrdens();

    _filterStatusUsuario.removeWhere((s) => !statusesUsuario.contains(s));
    _filterTipo.removeWhere((t) => !tipos.contains(t));
    _filterLocal.removeWhere((l) => !locais.contains(l));
    _filterSala.removeWhere((s) => !salas.contains(s));
    _filterOrdem.removeWhere((o) => !ordensUnicas.contains(o));

    final hasFilters = _filterStatusUsuario.isNotEmpty ||
        _filterTipo.isNotEmpty ||
        _filterLocal.isNotEmpty ||
        _filterSala.isNotEmpty ||
        _filterOrdem.isNotEmpty ||
        _searchQuery.isNotEmpty;

    final baseSearchDecoration = EntitySelectorDialogShell.searchDecoration(
      context,
      hintText: 'Pesquisar ordem, texto breve, local, objeto...',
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

    final filterToggleButton = TextButton.icon(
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
          _filtersExpanded = !_filtersExpanded;
        });
      },
      icon: Icon(
        _filtersExpanded ? Icons.expand_less : Icons.filter_list,
        size: useCompactChrome ? 18 : null,
      ),
      label: Text(
        _filtersExpanded ? 'Ocultar filtros' : 'Mostrar filtros',
      ),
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

    final countLabel = Text(
      '${_displayedOrdens.length}${_displayedOrdens.length < _filteredOrdens.length ? '+' : ''} de ${_filteredOrdens.length} ordens (${widget.ordens.length} total)',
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
        if (isLight && isMobile) ...[
          searchField,
          SizedBox(height: useCompactChrome ? 4 : 8),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: useCompactChrome ? 4 : 8,
            children: [
              filterToggleButton,
              viewModeSwitcher,
            ],
          ),
        ] else
          Row(
            children: [
              Expanded(
                flex: 3,
                child: searchField,
              ),
              const SizedBox(width: 8),
              filterToggleButton,
              if (!isMobile) ...[
                const SizedBox(width: 8),
                viewModeSwitcher,
              ],
            ],
          ),
        SizedBox(height: useCompactChrome ? 4 : 8),
        AnimatedCrossFade(
          crossFadeState: _filtersExpanded
              ? CrossFadeState.showFirst
              : CrossFadeState.showSecond,
          duration: const Duration(milliseconds: 200),
          firstChild: isMobile
              ? Column(
                  crossAxisAlignment: isLight
                      ? CrossAxisAlignment.stretch
                      : CrossAxisAlignment.center,
                  children: [
                    _buildMultiSelect(label: 'Local', selected: _filterLocal, items: locais),
                    const SizedBox(height: 8),
                    _buildMultiSelect(label: 'Tipo', selected: _filterTipo, items: tipos),
                    const SizedBox(height: 8),
                    _buildMultiSelect(label: 'Ordem', selected: _filterOrdem, items: ordensUnicas),
                    const SizedBox(height: 8),
                    _buildMultiSelect(label: 'Sala', selected: _filterSala, items: salas),
                    const SizedBox(height: 8),
                    _buildMultiSelect(label: 'Status Usuário', selected: _filterStatusUsuario, items: statusesUsuario),
                    if (!isLight) ...[
                      const SizedBox(height: 8),
                      viewModeSwitcher,
                    ],
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: _buildMultiSelect(label: 'Local', selected: _filterLocal, items: locais),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: _buildMultiSelect(label: 'Tipo', selected: _filterTipo, items: tipos),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: _buildMultiSelect(label: 'Ordem', selected: _filterOrdem, items: ordensUnicas),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: _buildMultiSelect(label: 'Sala', selected: _filterSala, items: salas),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: _buildMultiSelect(label: 'Status Usuário', selected: _filterStatusUsuario, items: statusesUsuario),
                    ),
                  ],
                ),
          secondChild: const SizedBox.shrink(),
        ),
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
                  '${_selectedOrdemIds.length} ordem(ns) selecionada(s)',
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
        if (isCompactLightMobile && widget.taskTarefa != null) ...[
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
          'Nenhuma ordem encontrada',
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
      '${_selectedOrdemIds.length} ordem(ns) selecionada(s)',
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
      onPressed: () => Navigator.of(context).pop<List<Ordem>>(null),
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
      onPressed: _selectedOrdemIds.isEmpty
          ? null
          : () {
              final selectedOrdens = widget.ordens
                  .where((o) => _selectedOrdemIds.contains(o.id))
                  .toList();
              Navigator.of(context).pop<List<Ordem>>(selectedOrdens);
            },
      child: Text(
        isLight
            ? (_selectedOrdemIds.isEmpty
                ? 'Adicionar'
                : 'Adicionar (${_selectedOrdemIds.length})')
            : 'Adicionar ${_selectedOrdemIds.isEmpty ? '' : '(${_selectedOrdemIds.length})'}',
      ),
    );

    final footerActions = Wrap(
      alignment: WrapAlignment.end,
      spacing: 8,
      runSpacing: isCompactLightMobile ? 6 : 8,
      children: [cancelButton, addButton],
    );

    final bodyContent = _filteredOrdens.isEmpty
        ? Center(
            child: isLight
                ? SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: emptyState,
                  )
                : emptyState,
          )
        : _buildOrdensView();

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
                          Icons.build_outlined,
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
                          Navigator.of(context).pop<List<Ordem>>(null),
                    ),
                  ],
                ),
              ),
              Flexible(
                flex: _filtersExpanded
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
                flex: _filtersExpanded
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
      icon: Icons.build_outlined,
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

  void _toggleOrdemSelection(String ordemId) {
    setState(() {
      if (_selectedOrdemIds.contains(ordemId)) {
        _selectedOrdemIds.remove(ordemId);
      } else {
        _selectedOrdemIds.add(ordemId);
      }
    });
  }

  Widget _buildMultiSelect({
    required String label,
    required Set<String> selected,
    required List<String> items,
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

  Widget _buildViewButton(IconData icon, String mode) {
    final isLight = _isLightTheme(context);
    final colors = EntitySelectorDialogShell.resolveColors(context);
    final isSelected = _viewMode == mode;
    return InkWell(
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
  }

  Widget _buildOrdensView() {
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
      itemCount: _displayedOrdens.length + (_displayedOrdens.length < _filteredOrdens.length ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= _displayedOrdens.length) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(16.0),
              child: CircularProgressIndicator(),
            ),
          );
        }
        final ordem = _displayedOrdens[index];
        final isSelected = _selectedOrdemIds.contains(ordem.id);
        final statusBadge = Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 4,
          ),
          decoration: BoxDecoration(
            color: _statusBg(ordem.statusUsuario, colors, isLight),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            _statusUsuarioShort(ordem.statusUsuario),
            style: TextStyle(
              color: _statusFg(ordem.statusUsuario, colors, isLight),
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
        final localBadge = ordem.localInstalacao != null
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
                          ordem.localInstalacao!,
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
                        ordem.localInstalacao!,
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
                onChanged: (_) => _toggleOrdemSelection(ordem.id),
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
            onTap: () => _toggleOrdemSelection(ordem.id),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: EdgeInsets.all(isLight && isMobile ? 10 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isLight && isMobile) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        selectionCheckbox!,
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Ordem: ${ordem.ordem}',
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
                          onPressed: () => _copiarOrdem(ordem.ordem),
                          tooltip: 'Copiar ordem',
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
                            'Ordem: ${ordem.ordem}',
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
                          onPressed: () => _copiarOrdem(ordem.ordem),
                          tooltip: 'Copiar ordem',
                        ),
                      ],
                    ),
                  const SizedBox(height: 8),
                  if (ordem.textoBreve != null)
                    Text(
                      ordem.textoBreve!,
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
                      if (ordem.tipo != null)
                        _buildInfoChip(Icons.category, ordem.tipo!),
                      if (ordem.denominacaoLocalInstalacao != null)
                        _buildInfoChip(Icons.location_city, ordem.denominacaoLocalInstalacao!),
                      if (ordem.gpm != null)
                        _buildInfoChip(Icons.numbers, 'GPM: ${ordem.gpm}'),
                      if (ordem.statusUsuario != null)
                        _buildInfoChip(Icons.person, ordem.statusUsuario!),
                    ],
                  ),
                  if (ordem.inicioBase != null || ordem.fimBase != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.calendar_today,
                          size: 16,
                          color: isLight ? colors.textSecondary : Colors.grey[600],
                        ),
                        const SizedBox(width: 4),
                        if (isLight)
                          Flexible(
                            fit: FlexFit.tight,
                            child: Text(
                              ordem.inicioBase != null && ordem.fimBase != null
                                  ? '${_formatDate(ordem.inicioBase!)} - ${_formatDate(ordem.fimBase!)}'
                                  : ordem.inicioBase != null
                                      ? 'Início: ${_formatDate(ordem.inicioBase!)}'
                                      : 'Fim: ${_formatDate(ordem.fimBase!)}',
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.textSecondary,
                              ),
                            ),
                          )
                        else
                          Text(
                            ordem.inicioBase != null && ordem.fimBase != null
                                ? '${_formatDate(ordem.inicioBase!)} - ${_formatDate(ordem.fimBase!)}'
                                : ordem.inicioBase != null
                                    ? 'Início: ${_formatDate(ordem.inicioBase!)}'
                                    : 'Fim: ${_formatDate(ordem.fimBase!)}',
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
    final isLight = _isLightTheme(context);
    final colors = EntitySelectorDialogShell.resolveColors(context);
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(8),
      itemCount: _displayedOrdens.length + (_displayedOrdens.length < _filteredOrdens.length ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= _displayedOrdens.length) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(16.0),
              child: CircularProgressIndicator(),
            ),
          );
        }
        final ordem = _displayedOrdens[index];
        final isSelected = _selectedOrdemIds.contains(ordem.id);
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: _statusBg(ordem.statusUsuario, colors, isLight),
            child: Text(
              ordem.tipo ?? '?',
              maxLines: isLight ? 1 : null,
              overflow: isLight ? TextOverflow.ellipsis : null,
              style: TextStyle(
                color: _statusFg(ordem.statusUsuario, colors, isLight),
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          title: Text(
            'Ordem: ${ordem.ordem}',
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
              if ((ordem.local != null && ordem.local!.isNotEmpty) || (ordem.localInstalacao != null && ordem.localInstalacao!.isNotEmpty))
                Text(
                  'Local: ${(ordem.local != null && ordem.local!.isNotEmpty) ? ordem.local! : ordem.localInstalacao ?? ''}',
                  style: TextStyle(
                    fontSize: 11,
                    color: isLight ? colors.textSecondary : Colors.grey[700],
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              if (ordem.textoBreve != null)
                Text(
                  ordem.textoBreve!,
                  style: isLight ? TextStyle(color: colors.textSecondary) : null,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              if (ordem.inicioBase != null || ordem.fimBase != null)
                Text(
                  ordem.inicioBase != null && ordem.fimBase != null
                      ? '${_formatDate(ordem.inicioBase!)} - ${_formatDate(ordem.fimBase!)}'
                      : ordem.inicioBase != null
                          ? 'Início: ${_formatDate(ordem.inicioBase!)}'
                          : 'Fim: ${_formatDate(ordem.fimBase!)}',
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
                  onChanged: (_) => _toggleOrdemSelection(ordem.id),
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
          onTap: () => _toggleOrdemSelection(ordem.id),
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
                border: EntitySelectorDialogShell.tableBorder(context),
                columnSpacing: 18,
                horizontalMargin: 12,
                headingRowHeight: 38,
                dataRowMinHeight: 34,
                dataRowMaxHeight: isLight && textScale > 1.2 ? double.infinity : 44,
                columns: [
                  DataColumn(label: Text('Local', style: headerStyle)),
                  DataColumn(label: Text('Tipo', style: headerStyle)),
                  DataColumn(label: Text('Ordem', style: headerStyle)),
                  DataColumn(label: Text('Sala', style: headerStyle)),
                  DataColumn(label: Text('Texto Breve', style: headerStyle)),
                  DataColumn(label: Text('Status', style: headerStyle)),
                  DataColumn(label: Text('Tolerância', style: headerStyle)),
                  DataColumn(label: Text('Início Base', style: headerStyle)),
                  DataColumn(label: Text('Fim Base', style: headerStyle)),
                  DataColumn(label: Text('GPM', style: headerStyle)),
                ],
                rows: [
                  ..._displayedOrdens.map((ordem) {
                  final isSelected = _selectedOrdemIds.contains(ordem.id);
                  return DataRow(
                    selected: isSelected,
                    color: EntitySelectorDialogShell.rowColor(
                      context,
                      isSelected: isSelected,
                    ),
                  onSelectChanged: (_) => _toggleOrdemSelection(ordem.id),
                  cells: [
                // 1. Local
                DataCell(
                  SizedBox(
                    width: 40,
                    child: Text(
                      (ordem.local != null && ordem.local!.isNotEmpty) 
                          ? ordem.local! 
                          : (ordem.localInstalacao ?? '-'),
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
                      ordem.tipo ?? '-',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                ),
                // 3. Ordem
                DataCell(
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        ordem.ordem,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        focusColor: isLight ? colors.focus : null,
                        onTap: () => _copiarOrdem(ordem.ordem),
                        child: Icon(
                          Icons.copy,
                          size: 16,
                          color: isLight ? colors.primary : Colors.blue,
                        ),
                      ),
                    ],
                  ),
                ),
                // 4. Sala
                DataCell(
                  Text(
                    ordem.sala ?? '-',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
                // 5. Texto Breve
                DataCell(
                  SizedBox(
                    width: 150,
                    child: Text(
                      ordem.textoBreve ?? '-',
                      style: const TextStyle(fontSize: 11),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                // 6. Status (badge)
                DataCell(
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _statusBg(ordem.statusUsuario, colors, isLight),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      _statusUsuarioShort(ordem.statusUsuario),
                      style: TextStyle(
                        color: _statusFg(ordem.statusUsuario, colors, isLight),
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                // 7. Tolerância (data + dias, como na tela de ordens)
                DataCell(_buildPrazoWithDateBadge(ordem)),
                // 8. Início Base
                DataCell(
                  Text(
                    ordem.inicioBase != null ? _formatDate(ordem.inicioBase!) : '-',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
                // 9. Fim Base
                DataCell(
                  Text(
                    ordem.fimBase != null ? _formatDate(ordem.fimBase!) : '-',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
                // 10. GPM
                DataCell(
                  Text(
                    ordem.gpm?.toString() ?? '-',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ],
            );
            }),
            if (_displayedOrdens.length < _filteredOrdens.length)
              DataRow(
                cells: List.generate(10, (_) => const DataCell(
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
