import 'dart:math';
import 'package:flutter/material.dart';
import '../design_system/foundations/tf_colors.dart';
import 'package:flutter/services.dart';
import '../models/si.dart';
import '../utils/responsive.dart';
import '../utils/clipboard_helper.dart';
import 'multi_select_filter_dialog.dart';
import 'common/sap_selector_dialog_shell.dart';
import '../services/si_service.dart';

class SISelectionDialog extends StatefulWidget {
  final List<SI> sis;
  final String title;
  final String? taskTarefa; // Nome da tarefa para contexto
  final String? taskLocal; // Local da tarefa para pré-filtrar
  final List<String>? taskLocais; // Lista de locais da tarefa para pré-filtrar

  const SISelectionDialog({
    super.key,
    required this.sis,
    this.title = 'Selecionar SI',
    this.taskTarefa,
    this.taskLocal,
    this.taskLocais,
  });

  @override
  State<SISelectionDialog> createState() => _SISelectionDialogState();
}

class _SISelectionDialogState extends State<SISelectionDialog> {
  List<SI> _filteredSIs = [];
  List<SI> _displayedSIs = [];
  final Set<String> _selectedSIIds = {}; // IDs das sis selecionadas
  String _searchQuery = '';
  String _viewMode = 'cards'; // 'cards', 'list', 'table'
  Set<String> _filterStatus = {};
  Set<String> _filterTipo = {};
  Set<String> _filterLocal = {};
  final int _itemsPerPage = 50;
  int _currentPage = 0;
  final ScrollController _scrollController = ScrollController();
  final ScrollController _horizontalScrollController = ScrollController();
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
    final locaisAlvo = <String>{};
    if (widget.taskLocais != null && widget.taskLocais!.isNotEmpty) {
      for (final l in widget.taskLocais!) {
        if (l.trim().isNotEmpty) locaisAlvo.add(l.trim());
      }
    } else if (widget.taskLocal != null && widget.taskLocal!.trim().isNotEmpty) {
      for (final part in widget.taskLocal!.split(',')) {
        final p = part.trim();
        if (p.isNotEmpty) locaisAlvo.add(p);
      }
    }

    if (locaisAlvo.isNotEmpty) {
      final uniqueLocais = _getUniqueLocais();
      for (final alvo in locaisAlvo) {
        final alvoLower = alvo.toLowerCase();
        final matches = uniqueLocais.where((ul) {
          final ulLower = ul.toLowerCase();
          return ulLower == alvoLower || ulLower.contains(alvoLower) || alvoLower.contains(ulLower);
        }).toList();

        if (matches.isNotEmpty) {
          _filterLocal.addAll(matches);
        } else {
          _filterLocal.add(alvo);
        }
      }
    }

    _filteredSIs = widget.sis;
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
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent * 0.8) {
      _loadMoreItems();
    }
  }

  void _loadMoreItems() {
    final startIndex = _currentPage * _itemsPerPage;
    final endIndex = (startIndex + _itemsPerPage).clamp(0, _filteredSIs.length);
    
    if (startIndex < _filteredSIs.length) {
      setState(() {
        _displayedSIs = _filteredSIs.sublist(0, endIndex);
        _currentPage++;
      });
    }
  }

  void _applyFilters() {
    setState(() {
      _filteredSIs = widget.sis.where((si) {
        // Filtro de pesquisa
        if (_searchQuery.isNotEmpty) {
          final query = _searchQuery.toLowerCase();
          final matchesSearch = 
              si.solicitacao.toLowerCase().contains(query) ||
              (si.textoBreve != null && si.textoBreve!.toLowerCase().contains(query)) ||
              ((si.local != null && si.local!.toLowerCase().contains(query)) ||
                  (si.localInstalacao != null && si.localInstalacao!.toLowerCase().contains(query))) ||
              (si.cntrTrab != null && si.cntrTrab!.toLowerCase().contains(query)) ||
              (si.cen != null && si.cen!.toLowerCase().contains(query)) ||
              (si.atribAT != null && si.atribAT!.toLowerCase().contains(query)) ||
              (si.criadoPor != null && si.criadoPor!.toLowerCase().contains(query));
          
          if (!matchesSearch) return false;
        }

        // Filtro de status (Status Usuário) - multiseleção
        if (_filterStatus.isNotEmpty && (si.statusUsuario == null || !_filterStatus.contains(si.statusUsuario!))) {
          return false;
        }

        // Filtro de tipo - multiseleção
        if (_filterTipo.isNotEmpty && (si.tipo == null || !_filterTipo.contains(si.tipo!))) {
          return false;
        }

        // Filtro de local - multiseleção (contains ou match exato)
        if (_filterLocal.isNotEmpty) {
          final loc = (si.local != null && si.local!.isNotEmpty)
              ? si.local!
              : (si.localInstalacao ?? '');
          if (loc.isEmpty) return false;
          final locLower = loc.toLowerCase();
          final match = _filterLocal.any((f) => locLower.contains(f.toLowerCase()) || f.toLowerCase().contains(locLower));
          if (!match) return false;
        }

        return true;
      }).toList();
      _filteredSIs.sort((a, b) {
        final aInicio = a.dataInicio ?? a.dataFim;
        final bInicio = b.dataInicio ?? b.dataFim;
        if (aInicio == null && bInicio == null) return 0;
        if (aInicio == null) return 1;
        if (bInicio == null) return -1;
        return bInicio.compareTo(aInicio);
      });
      _currentPage = 0;
      _displayedSIs = [];
      _loadMoreItems();
    });
  }

  List<String> _getUniqueStatuses() {
    return widget.sis
        .where((o) => o.statusUsuario != null)
        .map((o) => o.statusUsuario!)
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _getUniqueTipos() {
    return widget.sis
        .where((o) => o.tipo != null)
        .map((o) => o.tipo!)
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _getUniqueLocais() {
    return widget.sis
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
    final s = (status ?? '-').toUpperCase();
    return s.substring(0, min(4, s.length));
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = EntitySelectorDialogShell.resolveColors(context);
    final isMobile = Responsive.isMobile(context);
    final isLight = _isLightTheme(context);

    final searchField = TextField(
      controller: isLight ? _searchController : null,
      autofocus: isLight,
      style: TextStyle(color: colors.textPrimary, fontSize: 14),
      decoration: EntitySelectorDialogShell.searchDecoration(
        context,
        hintText: '00000000/00H ou texto breve, local...',
        suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(
                tooltip: isLight ? 'Limpar busca' : null,
                icon: Icon(Icons.clear, color: colors.textSecondary),
                onPressed: () {
                  if (isLight) _searchController.clear();
                  setState(() {
                    _searchQuery = '';
                    _applyFilters();
                  });
                },
              )
            : null,
      ).copyWith(
        hintStyle: isLight
            ? TextStyle(color: colors.textSecondary, fontSize: 13.5)
            : null,
      ),
      onChanged: (value) {
        setState(() {
          _searchQuery = value;
          _applyFilters();
        });
      },
    );

    final manualButton = Tooltip(
      message: 'Inserir SI Manual',
      child: ElevatedButton.icon(
        onPressed: _abrirDialogCadastroManual,
        icon: const Icon(Icons.add_box_rounded, size: 18),
        label: const Text(
          'Inserir SI Manual',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: colors.infoBackground,
          foregroundColor: isLight ? colors.primaryPressed : colors.info,
          elevation: 0,
          padding: EdgeInsets.symmetric(
            horizontal: 14,
            vertical: isLight && isMobile ? 10 : 14,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: (isLight ? colors.primary : colors.info).withValues(alpha: 0.35),
            ),
          ),
        ),
      ),
    );

    final clearFiltersButton = TextButton.icon(
      onPressed: () {
        if (isLight) _searchController.clear();
        setState(() {
          _searchQuery = '';
          _filterStatus = {};
          _filterTipo = {};
          _filterLocal = {};
          _applyFilters();
        });
      },
      icon: const Icon(Icons.clear, size: 16),
      label: const Text('Limpar filtros'),
      style: TextButton.styleFrom(
        foregroundColor: isLight ? colors.primaryPressed : null,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      ),
    );

    final countLabel = Text(
      '${_displayedSIs.length}${_displayedSIs.length < _filteredSIs.length ? '+' : ''} de ${_filteredSIs.length} sis (${widget.sis.length} total)',
      style: TextStyle(
        fontSize: 12,
        color: colors.textSecondary,
        fontWeight: FontWeight.w500,
      ),
    );

    final hasFilters = _filterStatus.isNotEmpty ||
        _filterTipo.isNotEmpty ||
        _filterLocal.isNotEmpty ||
        _searchQuery.isNotEmpty;

    final footerCount = Text(
      '${_selectedSIIds.length} si(ns) selecionada(s)',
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
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        textStyle: (Theme.of(context).textTheme.labelLarge ??
                const TextStyle())
            .copyWith(fontWeight: FontWeight.w600),
      ),
      onPressed: () => Navigator.of(context).pop<List<SI>>(null),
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
            ? const EdgeInsets.symmetric(horizontal: 16, vertical: 10)
            : null,
        textStyle: isLight
            ? (Theme.of(context).textTheme.labelLarge ?? const TextStyle())
                .copyWith(fontWeight: FontWeight.w600)
            : null,
      ),
      onPressed: _selectedSIIds.isEmpty
          ? null
          : () {
              final selectedSIs = widget.sis
                  .where((o) => _selectedSIIds.contains(o.id))
                  .toList();
              Navigator.of(context).pop<List<SI>>(selectedSIs);
            },
      child: Text(
        isLight
            ? (_selectedSIIds.isEmpty ? 'Adicionar' : 'Adicionar (${_selectedSIIds.length})')
            : 'Adicionar ${_selectedSIIds.isEmpty ? '' : '(${_selectedSIIds.length})'}',
      ),
    );

    final filtersColumn = Column(
      crossAxisAlignment:
          isLight && isMobile ? CrossAxisAlignment.stretch : CrossAxisAlignment.center,
      children: [
        if (isLight && isMobile) ...[
          searchField,
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              manualButton,
              Container(
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: colors.borderDefault),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildViewButton(Icons.view_module, 'cards'),
                    _buildViewButton(Icons.view_list, 'list'),
                    _buildViewButton(Icons.table_chart, 'table'),
                  ],
                ),
              ),
            ],
          ),
        ] else
          Row(
            children: [
              Expanded(child: searchField),
              const SizedBox(width: 12),
              manualButton,
            ],
          ),
        const SizedBox(height: 10),
        if (isLight && isMobile) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _buildMultiSelect(label: 'Status', selected: _filterStatus, items: _getUniqueStatuses())),
              const SizedBox(width: 8),
              Expanded(child: _buildMultiSelect(label: 'Tipo', selected: _filterTipo, items: _getUniqueTipos())),
            ],
          ),
          const SizedBox(height: 8),
          _buildMultiSelect(label: 'Local', selected: _filterLocal, items: _getUniqueLocais()),
        ] else if (isMobile)
          Column(
            children: [
              _buildMultiSelect(label: 'Status', selected: _filterStatus, items: _getUniqueStatuses()),
              const SizedBox(height: 8),
              _buildMultiSelect(label: 'Tipo', selected: _filterTipo, items: _getUniqueTipos()),
              const SizedBox(height: 8),
              _buildMultiSelect(label: 'Local', selected: _filterLocal, items: _getUniqueLocais()),
              const SizedBox(height: 8),
              Container(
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
              ),
            ],
          )
        else
          Row(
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
              Container(
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: colors.borderDefault),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildViewButton(Icons.view_module, 'cards'),
                    _buildViewButton(Icons.view_list, 'list'),
                    _buildViewButton(Icons.table_chart, 'table'),
                  ],
                ),
              ),
            ],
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
          'Nenhuma si encontrada',
          style: TextStyle(
            fontSize: 15,
            color: colors.textSecondary,
          ),
        ),
        if (hasFilters)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: TextButton(
              style: isLight ? TextButton.styleFrom(foregroundColor: colors.primaryPressed) : null,
              onPressed: () {
                if (isLight) _searchController.clear();
                setState(() {
                  _searchQuery = '';
                  _filterStatus = {};
                  _filterTipo = {};
                  _filterLocal = {};
                  _applyFilters();
                });
              },
              child: const Text('Limpar filtros'),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: ElevatedButton.icon(
            onPressed: () {
              if (RegExp(r'^\d{8}/\d{2}[A-Z]$').hasMatch(_searchQuery.trim().toUpperCase())) {
                _adicionarSIManualmente(_searchQuery.trim().toUpperCase());
              } else {
                _abrirDialogCadastroManual();
              }
            },
            icon: const Icon(Icons.add_box_rounded),
            label: const Text(
              'Inserir SI Manualmente',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.infoBackground,
              foregroundColor: isLight ? colors.primaryPressed : colors.infoForeground,
              elevation: 0,
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 14,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(
                  color: (isLight ? colors.primary : colors.info).withValues(alpha: 0.35),
                ),
              ),
            ),
          ),
        ),
      ],
    );

    return EntitySelectorDialogShell(
      constrainFiltersWhenHeightReduced: isLight && isMobile,
      title: widget.title,
      subtitle: widget.taskTarefa != null ? 'Tarefa: ${widget.taskTarefa}' : null,
      icon: Icons.assignment_outlined,
      maxWidth: EntitySelectorDialogShell.preferredWidth(context),
      maxHeight: EntitySelectorDialogShell.preferredHeight(context),
      searchAndFilters: isLight && isMobile
          ? SingleChildScrollView(primary: false, child: filtersColumn)
          : filtersColumn,
      body: _filteredSIs.isEmpty
          ? Center(
              child: isLight
                  ? SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: emptyState,
                    )
                  : emptyState,
            )
          : _buildSIsView(),
      footer: isLight && isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                footerCount,
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: [cancelButton, addButton],
                ),
              ],
            )
          : Row(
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

  void _abrirDialogCadastroManual() {
    final TextEditingController siController = TextEditingController();
    
    // Se a busca atual já tem alguns números, podemos pré-preencher
    final numsOnly = _searchQuery.replaceAll(RegExp(r'[^0-9A-Za-z]'), '').toUpperCase();
    if (numsOnly.isNotEmpty) {
       // Aproveita a máscara do formatador para o texto inicial
       final formatador = _SIMaskTextInputFormatter();
       final newVal = formatador.formatEditUpdate(
         const TextEditingValue(text: ''), 
         TextEditingValue(text: numsOnly)
       );
       siController.text = newVal.text;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.edit_document, color: Colors.blue[700]),
            const SizedBox(width: 8),
            const Text('Inserir SI Manual', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Insira o número da SI seguindo o padrão oficial.',
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: siController,
              inputFormatters: [_SIMaskTextInputFormatter()],
              decoration: InputDecoration(
                labelText: 'Número da SI',
                hintText: '00000000/00H',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                filled: true,
                fillColor: EntitySelectorDialogShell.resolveColors(context).surfaceSecondary,
                prefixIcon: const Icon(Icons.numbers),
              ),
              autofocus: true,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 1.2),
            ),
          ],
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor:
                  EntitySelectorDialogShell.resolveColors(context).textPrimary,
            ),
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              final numero = siController.text.trim().toUpperCase();
              if (RegExp(r'^\d{8}/\d{2}[A-Z]$').hasMatch(numero)) {
                Navigator.pop(context);
                _adicionarSIManualmente(numero);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Formato inválido. Use: 00000000/00H')),
                );
              }
            },
            icon: const Icon(Icons.check),
            label: const Text('Salvar e Selecionar'),
            style: ElevatedButton.styleFrom(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _adicionarSIManualmente(String numero) async {
    if (!RegExp(r'^\d{8}/\d{2}[A-Z]$').hasMatch(numero)) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final existingSI = await SIService().getSIPorSolicitacao(numero);
      if (mounted) Navigator.pop(context); // close loading

      if (existingSI != null) {
        if (mounted) Navigator.of(context).pop<List<SI>>([existingSI]);
      } else {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => const Center(child: CircularProgressIndicator()),
        );
        final newSI = await SIService().criarSIManual(numero);
        if (mounted) Navigator.pop(context); // close loading
        if (mounted) Navigator.of(context).pop<List<SI>>([newSI]);
      }
    } catch (e) {
      if (mounted) Navigator.pop(context); // close loading
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao criar SI manualmente: $e')),
        );
      }
    }
  }

  void _toggleSISelection(String siId) {
    setState(() {
      if (_selectedSIIds.contains(siId)) {
        _selectedSIIds.remove(siId);
      } else {
        _selectedSIIds.add(siId);
      }
    });
  }

  Future<void> _copiarSI(String texto) async {
    await ClipboardHelper.copyAndNotify(
      context,
      texto,
      successMessage: 'SI copiada!',
      errorMessage: 'Não foi possível copiar a SI.',
      duration: const Duration(seconds: 1),
    );
  }

  Widget _buildMultiSelect({
    required String label,
    required Set<String> selected,
    required List<String> items,
  }) {
    final isLight = _isLightTheme(context);
    final colors = EntitySelectorDialogShell.resolveColors(context);
    final displayText = selected.isEmpty ? 'Todos' : selected.length == 1 ? selected.first : '${selected.length} selecionado(s)';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 4),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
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
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              filled: true,
              fillColor: colors.surface,
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              mainAxisSize: MainAxisSize.max,
              children: [
                Expanded(
                  child: Text(
                    displayText,
                    style: const TextStyle(fontSize: 14),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
                const Icon(Icons.arrow_drop_down),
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
    final colors = EntitySelectorDialogShell.resolveColors(context);
    final isSelected = _viewMode == mode;
    return InkWell(
      focusColor: _isLightTheme(context) ? colors.focus : null,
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

  Widget _buildSIsView() {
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
      padding: const EdgeInsets.all(16),
      itemCount: _displayedSIs.length + (_displayedSIs.length < _filteredSIs.length ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= _displayedSIs.length) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(16.0),
              child: CircularProgressIndicator(),
            ),
          );
        }
        final si = _displayedSIs[index];
        final isSelected = _selectedSIIds.contains(si.id);
        final statusBadge = Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 4,
          ),
          decoration: BoxDecoration(
            color: _statusBg(si.statusUsuario, colors, isLight),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            _statusUsuarioShort(si.statusUsuario),
            style: TextStyle(
              color: _statusFg(si.statusUsuario, colors, isLight),
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
        final hasLocal = (si.local != null && si.local!.isNotEmpty) || si.localInstalacao != null;
        final localText = si.local != null && si.local!.isNotEmpty ? si.local! : (si.localInstalacao ?? '');
        final localBadge = Container(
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
              Icon(Icons.location_on, size: 14, color: isLight ? colors.textSecondary : Colors.grey[700]),
              const SizedBox(width: 4),
              if (isLight)
                Flexible(
                  child: Text(
                    localText,
                    style: TextStyle(color: colors.textSecondary, fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                )
              else
                Text(
                  localText,
                  style: TextStyle(color: Colors.grey[700], fontSize: 12),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        );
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
            onTap: () => _toggleSISelection(si.id),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isLight && isMobile) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'SI: ${si.solicitacao}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: colors.textPrimary,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isSelected)
                          Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: Icon(Icons.check_circle, size: 18, color: colors.primary),
                          ),
                        IconButton(
                          icon: Icon(Icons.copy, size: 18, color: colors.primary),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () => _copiarSI(si.solicitacao),
                          tooltip: 'Copiar SI',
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
                        if (hasLocal) localBadge,
                      ],
                    ),
                  ] else
                    Row(
                      children: [
                        statusBadge,
                        if (hasLocal) ...[
                          const SizedBox(width: 8),
                          localBadge,
                        ],
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'SI: ${si.solicitacao}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.copy, size: 18, color: isLight ? colors.primary : Colors.blue),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () => _copiarSI(si.solicitacao),
                          tooltip: 'Copiar SI',
                        ),
                      ],
                    ),
                  const SizedBox(height: 8),
                  if (si.textoBreve != null)
                    Text(
                      si.textoBreve!,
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
                      if (si.tipo != null)
                        _buildInfoChip(Icons.category, si.tipo!),
                      if (si.cntrTrab != null)
                        _buildInfoChip(Icons.work, 'CT: ${si.cntrTrab}'),
                      if (si.cen != null)
                        _buildInfoChip(Icons.category, 'CEN: ${si.cen}'),
                      if (si.atribAT != null)
                        _buildInfoChip(Icons.link, 'AT: ${si.atribAT}'),
                      if (si.statusUsuario != null)
                        _buildInfoChip(Icons.person, si.statusUsuario!),
                    ],
                  ),
                  if (si.dataInicio != null || si.dataFim != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.calendar_today, size: 16, color: isLight ? colors.textSecondary : Colors.grey[600]),
                        const SizedBox(width: 4),
                        Flexible(
                          fit: isLight ? FlexFit.tight : FlexFit.loose,
                          child: Text(
                            si.dataInicio != null && si.dataFim != null
                                ? '${_formatDate(si.dataInicio!)} - ${_formatDate(si.dataFim!)}'
                                : si.dataInicio != null
                                    ? 'Início: ${_formatDate(si.dataInicio!)}'
                                    : si.dataFim != null
                                        ? 'Fim: ${_formatDate(si.dataFim!)}'
                                        : '-',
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
      itemCount: _displayedSIs.length + (_displayedSIs.length < _filteredSIs.length ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= _displayedSIs.length) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(16.0),
              child: CircularProgressIndicator(),
            ),
          );
        }
        final si = _displayedSIs[index];
        final isSelected = _selectedSIIds.contains(si.id);
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: _statusBg(si.statusUsuario, colors, isLight),
            child: Text(
              si.tipo ?? '?',
              style: TextStyle(
                color: _statusFg(si.statusUsuario, colors, isLight),
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          title: Text(
            'SI: ${si.solicitacao}',
            style: const TextStyle(fontWeight: FontWeight.w500),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (si.local != null && si.local!.isNotEmpty)
                Text(
                  'Local: ${si.local}',
                  style: TextStyle(fontSize: 11, color: isLight ? colors.textSecondary : Colors.grey[700], fontWeight: FontWeight.w500),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                )
              else if (si.localInstalacao != null)
                Text(
                  'Local Instalação: ${si.localInstalacao}',
                  style: TextStyle(fontSize: 11, color: isLight ? colors.textSecondary : Colors.grey[700], fontWeight: FontWeight.w500),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              if (si.textoBreve != null)
                Text(
                  si.textoBreve!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              if (si.dataInicio != null || si.dataFim != null)
                Text(
                  si.dataInicio != null && si.dataFim != null
                      ? '${_formatDate(si.dataInicio!)} - ${_formatDate(si.dataFim!)}'
                      : si.dataInicio != null
                          ? 'Início: ${_formatDate(si.dataInicio!)}'
                          : si.dataFim != null
                              ? 'Fim: ${_formatDate(si.dataFim!)}'
                              : '-',
                  style: TextStyle(fontSize: 11, color: isLight ? colors.textSecondary : Colors.grey[600]),
                ),
            ],
          ),
          trailing: isSelected
              ? Icon(Icons.check_circle, color: isLight ? colors.primary : Colors.blue)
              : const Icon(Icons.chevron_right),
          selected: isSelected,
          selectedTileColor: isLight ? Color.alphaBlend(colors.selected, colors.surface) : colors.selected,
          onTap: () => _toggleSISelection(si.id),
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
          controller: _horizontalScrollController,
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: MediaQuery.of(context).size.width * 0.80,
            ),
            child: EntitySelectorDialogShell.wrapSelectorTable(
              context,
              child: DataTable(
                border: EntitySelectorDialogShell.tableBorder(context),
                columnSpacing: 16,
                horizontalMargin: 12,
                headingRowHeight: 38,
                dataRowMinHeight: 34,
                dataRowMaxHeight: isLight && textScale > 1.2 ? double.infinity : 44,
                columns: [
                  DataColumn(label: Text('Status', style: headerStyle)),
                  DataColumn(label: Text('Local', style: headerStyle)),
                  DataColumn(label: Text('SI', style: headerStyle)),
                  DataColumn(label: Text('Tipo', style: headerStyle)),
                  DataColumn(label: Text('Texto Breve', style: headerStyle)),
                  DataColumn(label: Text('Centro Trabalho', style: headerStyle)),
                  DataColumn(label: Text('Data Início', style: headerStyle)),
                  DataColumn(label: Text('Data Fim', style: headerStyle)),
                  DataColumn(label: Text('Status Usuário', style: headerStyle)),
                  DataColumn(label: Text('CEN', style: headerStyle)),
                  DataColumn(label: Text('AT', style: headerStyle)),
                ],
                rows: [
                  for (var si in _displayedSIs)
                    DataRow(
                      selected: _selectedSIIds.contains(si.id),
                      color: EntitySelectorDialogShell.rowColor(
                        context,
                        isSelected: _selectedSIIds.contains(si.id),
                      ),
                    onSelectChanged: (_) => _toggleSISelection(si.id),
                    cells: [
                      // 1. Status
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: _statusBg(si.statusUsuario, colors, isLight),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            _statusUsuarioShort(si.statusUsuario),
                            style: TextStyle(
                              color: _statusFg(si.statusUsuario, colors, isLight),
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      // 2. Local
                      DataCell(Text(
                        (si.local != null && si.local!.isNotEmpty)
                            ? si.local!
                            : (si.localInstalacao ?? ''),
                        style: const TextStyle(fontSize: 11),
                      )),
                      // 3. SI
                      DataCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              si.solicitacao,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                            ),
                            const SizedBox(width: 4),
                            InkWell(
                              onTap: () => _copiarSI(si.solicitacao),
                              child: Icon(Icons.copy, size: 13, color: isLight ? colors.primary : Colors.blue),
                            ),
                          ],
                        ),
                      ),
                      // 4. Tipo
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                            color: colors.surfaceSecondary,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            si.tipo ?? '-',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ),
                      // 5. Texto Breve
                      DataCell(
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 220),
                          child: Text(
                            si.textoBreve ?? '-',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ),
                      // 6. Centro Trabalho
                      DataCell(Text(si.cntrTrab ?? '-', style: const TextStyle(fontSize: 11))),
                      // 7. Data Início
                      DataCell(Text(si.dataInicio != null ? _formatDate(si.dataInicio!) : '-', style: const TextStyle(fontSize: 11))),
                      // 8. Data Fim
                      DataCell(Text(si.dataFim != null ? _formatDate(si.dataFim!) : '-', style: const TextStyle(fontSize: 11))),
                      // 9. Status Usuário
                      DataCell(Text(si.statusUsuario ?? '-', style: const TextStyle(fontSize: 11))),
                      // 10. CEN
                      DataCell(Text(si.cen ?? '-', style: const TextStyle(fontSize: 11))),
                      // 11. AT
                      DataCell(Text(si.atribAT ?? '-', style: const TextStyle(fontSize: 11))),
                    ],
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

class _SIMaskTextInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    if (newValue.text.length < oldValue.text.length) {
      return newValue;
    }
    String text = newValue.text.toUpperCase().replaceAll(RegExp(r'[^0-9A-Z]'), '');
    String newText = '';
    int index = 0;
    for (int i = 0; i < text.length; i++) {
      if (index < 8) {
        if (RegExp(r'[0-9]').hasMatch(text[i])) {
          newText += text[i];
          index++;
        }
      } else if (index == 8) {
        newText += '/';
        if (RegExp(r'[0-9]').hasMatch(text[i])) {
          newText += text[i];
          index++;
        }
      } else if (index == 9) {
        if (RegExp(r'[0-9]').hasMatch(text[i])) {
          newText += text[i];
          index++;
        }
      } else if (index == 10) {
        if (RegExp(r'[A-Z]').hasMatch(text[i])) {
          newText += text[i];
          index++;
        }
      }
    }
    if (newText.length > 12) newText = newText.substring(0, 12);
    return TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: newText.length),
    );
  }
}
