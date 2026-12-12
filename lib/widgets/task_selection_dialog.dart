import 'package:flutter/material.dart';
import '../design_system/foundations/tf_colors.dart';
import '../models/task.dart';
import '../utils/responsive.dart';
import 'common/sap_selector_dialog_shell.dart';

class TaskSelectionDialog extends StatefulWidget {
  final List<Task> tasks;
  final String title;
  final String? notaSapNumero; // Número da nota SAP para contexto
  final String? siSolicitacao; // Número da solicitação da SI para contexto
  final String? localPadrao; // Local pré-definido para filtro
  final List<String>? locaisPadrao; // Lista de locais pré-definidos para filtro

  const TaskSelectionDialog({
    super.key,
    required this.tasks,
    this.title = 'Selecionar Tarefa',
    this.notaSapNumero,
    this.siSolicitacao,
    this.localPadrao,
    this.locaisPadrao,
  });

  @override
  State<TaskSelectionDialog> createState() => _TaskSelectionDialogState();
}

class _TaskSelectionDialogState extends State<TaskSelectionDialog> {
  List<Task> _filteredTasks = [];
  List<Task> _displayedTasks = [];
  String _searchQuery = '';
  String _viewMode = 'cards'; // 'cards', 'list', 'table'
  Set<String> _filterStatus = {};
  Set<String> _filterLocal = {};
  Set<String> _filterTipo = {};
  Task? _selectedTask; // Tarefa selecionada
  final int _itemsPerPage = 50;
  int _currentPage = 0;
  final ScrollController _scrollController = ScrollController();

  int? _sortColumnIndex = 7; // Coluna INÍCIO
  bool _sortAscending = false; // Decrescente por padrão: das mais recentes para as passadas

  @override
  void initState() {
    super.initState();
    // Pré-filtrar locais se fornecido
    final locaisAlvo = <String>{};
    if (widget.locaisPadrao != null && widget.locaisPadrao!.isNotEmpty) {
      for (final l in widget.locaisPadrao!) {
        if (l.trim().isNotEmpty) locaisAlvo.add(l.trim());
      }
    } else if (widget.localPadrao != null && widget.localPadrao!.trim().isNotEmpty) {
      for (final part in widget.localPadrao!.split(',')) {
        final p = part.trim();
        if (p.isNotEmpty) locaisAlvo.add(p);
      }
    }

    if (locaisAlvo.isNotEmpty) {
      final uniqueLocais = _getUniqueLocais();
      for (final alvo in locaisAlvo) {
        final alvoLower = alvo.toLowerCase();
        // 1. Match exato ou substring direta
        final matches = uniqueLocais.where((ul) {
          final ulLower = ul.toLowerCase();
          return ulLower == alvoLower || ulLower.contains(alvoLower) || alvoLower.contains(ulLower);
        }).toList();

        if (matches.isNotEmpty) {
          _filterLocal.addAll(matches);
        } else {
          // 2. Se o alvo for um código técnico SAP (ex: H-S-STSD-RB5T01...), verificar se algum local existente nas tarefas
          // é substring ou tem prefixo 'S' (ex: STSD x TSD)
          final partialMatches = uniqueLocais.where((ul) {
            final ulLower = ul.toLowerCase();
            if (ulLower.length >= 2 && alvoLower.contains(ulLower)) {
              return true;
            }
            if (ulLower.length >= 2 && alvoLower.contains('s$ulLower')) {
              return true;
            }
            return false;
          }).toList();

          if (partialMatches.isNotEmpty) {
            _filterLocal.addAll(partialMatches);
          } else {
            _filterLocal.add(alvo);
          }
        }
      }
    }

    _applyFiltersWithoutSetState();
    _scrollController.addListener(_onScroll);
    // No desktop, tabela é o padrão
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && Responsive.isDesktop(context)) {
        setState(() {
          _viewMode = 'table';
        });
      }
    });
  }

  void _sortTasks() {
    _filteredTasks.sort((a, b) {
      int cmp = 0;
      switch (_sortColumnIndex) {
        case 1: // STATUS
          cmp = a.status.compareTo(b.status);
          break;
        case 2: // LOCAL
          final locA = a.locais.join(', ');
          final locB = b.locais.join(', ');
          cmp = locA.compareTo(locB);
          break;
        case 3: // TAREFA
          cmp = a.tarefa.toLowerCase().compareTo(b.tarefa.toLowerCase());
          break;
        case 4: // REGIONAL
          cmp = a.regional.compareTo(b.regional);
          break;
        case 5: // DIVISÃO
          cmp = a.divisao.compareTo(b.divisao);
          break;
        case 6: // TIPO
          cmp = a.tipo.compareTo(b.tipo);
          break;
        case 7: // INÍCIO
          cmp = a.dataInicio.compareTo(b.dataInicio);
          break;
        case 8: // FIM
          cmp = a.dataFim.compareTo(b.dataFim);
          break;
        case 9: // EXECUTORES
          final exA = a.executores.join(', ');
          final exB = b.executores.join(', ');
          cmp = exA.compareTo(exB);
          break;
        default:
          cmp = a.dataInicio.compareTo(b.dataInicio);
          break;
      }
      if (cmp == 0) {
        // Desempate padrão por data de início decrescente (mais recente primeiro)
        cmp = b.dataInicio.compareTo(a.dataInicio);
      }
      return _sortAscending ? cmp : -cmp;
    });
  }

  void _onSort(int columnIndex, bool ascending) {
    setState(() {
      _sortColumnIndex = columnIndex;
      _sortAscending = ascending;
      _sortTasks();
      _currentPage = 0;
      _displayedTasks = [];
      _loadMoreItems();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent * 0.8) {
      _loadMoreItems();
    }
  }

  void _loadMoreItemsWithoutSetState() {
    final startIndex = _currentPage * _itemsPerPage;
    final endIndex = (startIndex + _itemsPerPage).clamp(0, _filteredTasks.length);
    
    if (startIndex < _filteredTasks.length) {
      _displayedTasks = _filteredTasks.sublist(0, endIndex);
      _currentPage++;
    }
  }

  void _loadMoreItems() {
    setState(() {
      _loadMoreItemsWithoutSetState();
    });
  }

  void _applyFiltersWithoutSetState() {
    _filteredTasks = widget.tasks.where((task) {
      // Filtro de pesquisa
      if (_searchQuery.isNotEmpty) {
        final query = _searchQuery.toLowerCase();
        final matchesSearch = 
            task.tarefa.toLowerCase().contains(query) ||
            (task.ordem != null && task.ordem!.toLowerCase().contains(query)) ||
            task.regional.toLowerCase().contains(query) ||
            task.divisao.toLowerCase().contains(query) ||
            task.tipo.toLowerCase().contains(query) ||
            task.executores.any((e) => e.toLowerCase().contains(query)) ||
            task.locais.any((l) => l.toLowerCase().contains(query));
        
        if (!matchesSearch) return false;
      }

      // Filtro de status (multiseleção)
      if (_filterStatus.isNotEmpty && !_filterStatus.contains(task.status)) {
        return false;
      }

      // Filtro de local (multiseleção)
      if (_filterLocal.isNotEmpty && !task.locais.any((l) => _filterLocal.contains(l))) {
        return false;
      }

      // Filtro de tipo (multiseleção)
      if (_filterTipo.isNotEmpty && !_filterTipo.contains(task.tipo)) {
        return false;
      }

      return true;
    }).toList();
    _sortTasks();
    _currentPage = 0;
    _displayedTasks = [];
    _loadMoreItemsWithoutSetState();
  }

  void _applyFilters() {
    setState(() {
      _applyFiltersWithoutSetState();
    });
  }

  List<String> _getUniqueStatuses() {
    return widget.tasks.map((t) => t.status).toSet().toList()..sort();
  }

  List<String> _getUniqueLocais() {
    final allLocais = <String>{};
    for (final task in widget.tasks) {
      allLocais.addAll(task.locais);
    }
    return allLocais.toList()..sort();
  }

  List<String> _getUniqueTipos() {
    return widget.tasks.map((t) => t.tipo).toSet().toList()..sort();
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'CONC':
        return Colors.green;
      case 'PROG':
        return Colors.blue;
      case 'ANDA':
        return Colors.orange;
      case 'CANC':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Widget _buildMultiSelect({
    required String label,
    required Set<String> selected,
    required List<String> items,
  }) {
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
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: EntitySelectorDialogShell.resolveColors(context).textSecondary,
            letterSpacing: 0.5,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(
              color: EntitySelectorDialogShell.resolveColors(context).borderDefault,
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(
              color: EntitySelectorDialogShell.resolveColors(context).borderDefault,
            ),
          ),
          filled: true,
          fillColor: EntitySelectorDialogShell.resolveColors(context).surface,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          mainAxisSize: MainAxisSize.max,
          children: [
            Expanded(
              child: Text(
                displayText,
                style: TextStyle(
                  fontSize: 13,
                  color: EntitySelectorDialogShell.resolveColors(context).textPrimary,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
            Icon(
              Icons.arrow_drop_down,
              color: EntitySelectorDialogShell.resolveColors(context).textSecondary,
            ),
          ],
        ),
      ),
    );
  }

  Future<Set<String>?> _showMultiSelectDialog(
    String title,
    List<String> options,
    Set<String> current,
  ) async {
    final temp = {...current};
    String searchQuery = '';
    return showDialog<Set<String>>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            final filtered = searchQuery.isEmpty
                ? options
                : options.where((o) => o.toLowerCase().contains(searchQuery.toLowerCase())).toList();
            return AlertDialog(
              title: Text('Selecionar $title'),
              content: SizedBox(
                width: 320,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      autofocus: true,
                      decoration: const InputDecoration(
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
                                value: temp.contains(opt),
                                title: Text(opt, style: const TextStyle(fontSize: 13)),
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
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancelar'),
                ),
                TextButton(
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

  @override
  Widget build(BuildContext context) {
    final colors = EntitySelectorDialogShell.resolveColors(context);

    String? subtitle;
    if (widget.notaSapNumero != null) {
      subtitle = 'Nota SAP: ${widget.notaSapNumero}';
    } else if (widget.siSolicitacao != null) {
      subtitle =
          'SI: ${widget.siSolicitacao}${widget.localPadrao != null && widget.localPadrao!.isNotEmpty ? ' • Local: ${widget.localPadrao}' : ''}';
    }

    return EntitySelectorDialogShell(
      title: widget.title.toUpperCase(),
      subtitle: subtitle,
      icon: Icons.link,
      maxWidth: EntitySelectorDialogShell.preferredWidth(context),
      maxHeight: EntitySelectorDialogShell.preferredHeight(context),
      searchAndFilters: Column(
        children: [
          TextField(
            autofocus: true,
            style: TextStyle(color: colors.textPrimary, fontSize: 14),
            decoration: EntitySelectorDialogShell.searchDecoration(
              context,
              hintText: 'Pesquisar tarefa, ordem, local, tipo, executor...',
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: Icon(Icons.clear, color: colors.textSecondary),
                      onPressed: () {
                        setState(() {
                          _searchQuery = '';
                          _applyFilters();
                        });
                      },
                    )
                  : null,
            ),
            onChanged: (value) {
              setState(() {
                _searchQuery = value;
                _applyFilters();
              });
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildMultiSelect(
                  label: 'STATUS',
                  selected: _filterStatus,
                  items: _getUniqueStatuses(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMultiSelect(
                  label: 'LOCAL',
                  selected: _filterLocal,
                  items: _getUniqueLocais(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMultiSelect(
                  label: 'TIPO',
                  selected: _filterTipo,
                  items: _getUniqueTipos(),
                ),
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
                    _buildViewButton(Icons.table_chart, 'table'),
                    _buildViewButton(Icons.view_module, 'cards'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: colors.success,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'SINCRONIZADO',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: colors.textSecondary,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                'EXIBINDO ${_displayedTasks.length}${_displayedTasks.length < _filteredTasks.length ? '+' : ''} DE ${_filteredTasks.length} TAREFAS ENCONTRADAS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: colors.textSecondary,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
        ],
      ),
      body: _filteredTasks.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.search_off,
                    size: 56,
                    color: colors.textMuted,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Nenhuma tarefa encontrada',
                    style: TextStyle(
                      fontSize: 15,
                      color: colors.textSecondary,
                    ),
                  ),
                  if (_searchQuery.isNotEmpty ||
                      _filterStatus.isNotEmpty ||
                      _filterLocal.isNotEmpty ||
                      _filterTipo.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: TextButton(
                        onPressed: () {
                          setState(() {
                            _searchQuery = '';
                            _filterStatus = {};
                            _filterLocal = {};
                            _filterTipo = {};
                            _applyFilters();
                          });
                        },
                        child: const Text('Limpar filtros'),
                      ),
                    ),
                ],
              ),
            )
          : _buildTasksView(),
      footer: Row(
        children: [
          Expanded(
            child: Text(
              '${_selectedTask != null ? '1' : '0'} tarefa${_selectedTask != null ? '' : 's'} selecionada${_selectedTask != null ? '' : 's'} para vinculação',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: colors.textSecondary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 12),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            style: OutlinedButton.styleFrom(
              backgroundColor: colors.surfaceSecondary,
              foregroundColor: colors.textPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              side: BorderSide(color: colors.borderStrong, width: 1.4),
            ),
            child: Text(
              'Cancelar',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton(
            onPressed: _selectedTask != null
                ? () {
                    Navigator.of(context).pop(_selectedTask);
                  }
                : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).brightness == Brightness.dark
                  ? TFPrimitiveColors.blue600
                  : colors.primary,
              foregroundColor: colors.primaryForeground,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
            child: const Text(
              'Vincular Selecionados',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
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

  Widget _buildTasksView() {
    if (_viewMode == 'list') {
      return _buildListView();
    } else if (_viewMode == 'table') {
      return _buildTableView();
    } else {
      return _buildCardsView();
    }
  }

  Widget _buildCardsView() {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: _displayedTasks.length + (_displayedTasks.length < _filteredTasks.length ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= _displayedTasks.length) {
          // Mostrar indicador de carregamento no final
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(16.0),
              child: CircularProgressIndicator(),
            ),
          );
        }
        final task = _displayedTasks[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 2,
          child: InkWell(
            onTap: () => Navigator.of(context).pop(task),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _getStatusColor(task.status),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          task.status,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (task.locais.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: EntitySelectorDialogShell.resolveColors(context).surfaceSecondary,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: EntitySelectorDialogShell.resolveColors(context).borderSubtle,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.location_on,
                                size: 14,
                                color: EntitySelectorDialogShell.resolveColors(context).textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                task.locais.join(', '),
                                style: TextStyle(
                                  color: EntitySelectorDialogShell.resolveColors(context).textPrimary,
                                  fontSize: 12,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          task.tarefa,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    children: [
                      _buildInfoChip(Icons.location_on, task.regional),
                      _buildInfoChip(Icons.business, task.divisao),
                      if (task.tipo.isNotEmpty)
                        _buildInfoChip(Icons.category, task.tipo),
                      if (task.ordem != null && task.ordem!.isNotEmpty)
                        _buildInfoChip(Icons.tag, task.ordem!),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_today,
                        size: 16,
                        color: EntitySelectorDialogShell.resolveColors(context).textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${_formatDate(task.dataInicio)} - ${_formatDate(task.dataFim)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: EntitySelectorDialogShell.resolveColors(context).textSecondary,
                        ),
                      ),
                      if (task.executores.isNotEmpty) ...[
                        const SizedBox(width: 16),
                        Icon(
                          Icons.person,
                          size: 16,
                          color: EntitySelectorDialogShell.resolveColors(context).textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            task.executores.join(', '),
                            style: TextStyle(
                              fontSize: 12,
                              color: EntitySelectorDialogShell.resolveColors(context).textSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildListView() {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(8),
      itemCount: _displayedTasks.length + (_displayedTasks.length < _filteredTasks.length ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= _displayedTasks.length) {
          // Mostrar indicador de carregamento no final
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(16.0),
              child: CircularProgressIndicator(),
            ),
          );
        }
        final task = _displayedTasks[index];
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: _getStatusColor(task.status),
            child: Text(
              task.status.substring(0, 1),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          title: Text(
            task.tarefa,
            style: const TextStyle(fontWeight: FontWeight.w500),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (task.locais.isNotEmpty)
                Text(
                  'Local: ${task.locais.join(', ')}',
                  style: TextStyle(fontSize: 11, color: Colors.grey[700], fontWeight: FontWeight.w500),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              Text(
                '${task.regional} - ${task.divisao} | ${task.tipo}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                '${_formatDate(task.dataInicio)} - ${_formatDate(task.dataFim)}',
                style: TextStyle(fontSize: 11, color: Colors.grey[600]),
              ),
            ],
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).pop(task),
        );
      },
    );
  }

  Widget _buildTableView() {
    final headerStyle = EntitySelectorDialogShell.tableHeaderTextStyle(context);
    return SingleChildScrollView(
      controller: _scrollController,
      child: EntitySelectorDialogShell.wrapSelectorTable(
        context,
        child: DataTable(
          sortColumnIndex: _sortColumnIndex,
          sortAscending: _sortAscending,
          border: EntitySelectorDialogShell.tableBorder(context),
          columnSpacing: 14,
          horizontalMargin: 12,
          headingRowHeight: 38,
          dataRowMinHeight: 34,
          dataRowMaxHeight: 44,
          columns: [
            const DataColumn(
              label: SizedBox(width: 24),
            ),
            DataColumn(
              label: Text('STATUS', style: headerStyle),
              onSort: (col, asc) => _onSort(col, asc),
            ),
            DataColumn(
              label: Text('LOCAL', style: headerStyle),
              onSort: (col, asc) => _onSort(col, asc),
            ),
            DataColumn(
              label: Text('TAREFA', style: headerStyle),
              onSort: (col, asc) => _onSort(col, asc),
            ),
            DataColumn(
              label: Text('REGIONAL', style: headerStyle),
              onSort: (col, asc) => _onSort(col, asc),
            ),
            DataColumn(
              label: Text('DIVISÃO', style: headerStyle),
              onSort: (col, asc) => _onSort(col, asc),
            ),
            DataColumn(
              label: Text('TIPO', style: headerStyle),
              onSort: (col, asc) => _onSort(col, asc),
            ),
            DataColumn(
              label: Text('INÍCIO', style: headerStyle),
              onSort: (col, asc) => _onSort(col, asc),
            ),
            DataColumn(
              label: Text('FIM', style: headerStyle),
              onSort: (col, asc) => _onSort(col, asc),
            ),
            DataColumn(
              label: Text('EXECUTORES', style: headerStyle),
              onSort: (col, asc) => _onSort(col, asc),
            ),
          ],
          rows: [
            ..._displayedTasks.map((task) {
              final isSelected = _selectedTask == task;
              return DataRow(
                selected: isSelected,
                color: EntitySelectorDialogShell.rowColor(
                  context,
                  isSelected: isSelected,
                ),
              cells: [
                DataCell(
                  Radio<Task>(
                    value: task,
                    groupValue: _selectedTask,
                    onChanged: (value) {
                      setState(() {
                        _selectedTask = value;
                      });
                    },
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                DataCell(
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _getStatusColor(task.status),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      task.status,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  onTap: () => setState(() => _selectedTask = task),
                  onDoubleTap: () => Navigator.of(context).pop(task),
                ),
                DataCell(
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 95),
                    child: Tooltip(
                      message: task.locais.isNotEmpty ? task.locais.join(', ') : '-',
                      child: Text(
                        task.locais.isNotEmpty ? task.locais.join(', ') : '-',
                        style: const TextStyle(fontSize: 12),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  onTap: () => setState(() => _selectedTask = task),
                  onDoubleTap: () => Navigator.of(context).pop(task),
                ),
                DataCell(
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 240),
                    child: Tooltip(
                      message: task.tarefa,
                      child: Text(
                        task.tarefa,
                        style: const TextStyle(fontSize: 12),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  onTap: () => setState(() => _selectedTask = task),
                  onDoubleTap: () => Navigator.of(context).pop(task),
                ),
                DataCell(
                  Text(
                    task.regional,
                    style: const TextStyle(fontSize: 12),
                  ),
                  onTap: () => setState(() => _selectedTask = task),
                  onDoubleTap: () => Navigator.of(context).pop(task),
                ),
                DataCell(
                  Text(
                    task.divisao,
                    style: const TextStyle(fontSize: 12),
                  ),
                  onTap: () => setState(() => _selectedTask = task),
                  onDoubleTap: () => Navigator.of(context).pop(task),
                ),
                DataCell(
                  Text(
                    task.tipo,
                    style: const TextStyle(fontSize: 12),
                  ),
                  onTap: () => setState(() => _selectedTask = task),
                  onDoubleTap: () => Navigator.of(context).pop(task),
                ),
                DataCell(
                  Text(
                    _formatDate(task.dataInicio),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  onTap: () => setState(() => _selectedTask = task),
                  onDoubleTap: () => Navigator.of(context).pop(task),
                ),
                DataCell(
                  Text(
                    _formatDate(task.dataFim),
                    style: const TextStyle(fontSize: 12),
                  ),
                  onTap: () => setState(() => _selectedTask = task),
                  onDoubleTap: () => Navigator.of(context).pop(task),
                ),
                DataCell(
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 130),
                    child: Tooltip(
                      message: task.executores.join(', '),
                      child: Text(
                        task.executores.isNotEmpty ? task.executores.join(', ') : '-',
                        style: const TextStyle(fontSize: 12),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  onTap: () => setState(() => _selectedTask = task),
                  onDoubleTap: () => Navigator.of(context).pop(task),
                ),
              ],
            );
          }),
          if (_displayedTasks.length < _filteredTasks.length)
            DataRow(
              cells: List.generate(10, (_) => const DataCell(
                Center(
                  child: Padding(
                    padding: EdgeInsets.all(12.0),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ),
              )),
            ),
        ],
        ),
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label) {
    final colors = EntitySelectorDialogShell.resolveColors(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: colors.textSecondary),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: colors.textSecondary,
          ),
        ),
      ],
    );
  }
}
