import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/task.dart';
import '../services/task_service.dart';
import '../utils/responsive.dart';

class AdvancedListView extends StatefulWidget {
  final TaskService? taskService;
  final List<Task>? filteredTasks; // Tarefas já filtradas (opcional)
  final ValueChanged<Task>? onTaskSelected;

  const AdvancedListView({
    super.key,
    this.taskService,
    this.filteredTasks,
    this.onTaskSelected,
  }) : assert(
         taskService != null || filteredTasks != null,
         'Informe taskService ou filteredTasks.',
       );

  @override
  State<AdvancedListView> createState() => _AdvancedListViewState();
}

class _AdvancedListViewState extends State<AdvancedListView> {
  static const List<String> _sortOptions = [
    'Data',
    'Status',
    'Prioridade',
    'Tarefa',
    'Executor',
  ];

  static const List<String> _statusOptions = [
    'Todos',
    'ANDA',
    'CONC',
    'PROG',
  ];

  final GlobalKey<FormFieldState<String>> _sortFieldKey =
      GlobalKey<FormFieldState<String>>();
  final GlobalKey<FormFieldState<String>> _statusFieldKey =
      GlobalKey<FormFieldState<String>>();

  String _sortBy = 'Data';
  bool _sortAscending = true;
  String _filterStatus = 'Todos';
  String? _selectedTaskId;
  List<Task> _allTasks = [];

  @override
  void initState() {
    super.initState();
    if (widget.filteredTasks != null) {
      _allTasks = List<Task>.from(widget.filteredTasks!);
    } else {
      _loadTasks();
    }
  }

  Future<void> _loadTasks() async {
    // Usar tarefas filtradas se fornecidas, caso contrário buscar do TaskService
    final tasks = widget.filteredTasks ??
        (widget.taskService != null
            ? await widget.taskService!.getAllTasks()
            : const <Task>[]);
    if (!mounted) return;
    setState(() {
      _allTasks = List<Task>.from(tasks);
    });
  }

  @override
  void didUpdateWidget(AdvancedListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Recarregar se filteredTasks mudou
    if (oldWidget.filteredTasks != widget.filteredTasks) {
      if (widget.filteredTasks != null) {
        _allTasks = List<Task>.from(widget.filteredTasks!);
      } else {
        _loadTasks();
      }
    }
  }

  bool _isClaroTheme(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) {
      return false;
    }
    final tfExt = theme.extension<TaskFlowThemeExtension>();
    if (tfExt != null) {
      final colors = tfExt.colors;
      final isAxia = colors.primary == TFPrimitiveColors.axiaBlue ||
          colors.background == TFPrimitiveColors.axiaOffWhite ||
          colors.textPrimary == TFPrimitiveColors.axiaNavy;
      return !isAxia;
    }
    final isAxiaFallback =
        theme.colorScheme.primary == TFPrimitiveColors.axiaBlue ||
        theme.scaffoldBackgroundColor == TFPrimitiveColors.axiaOffWhite;
    return !isAxiaFallback;
  }

  void _selectTask(Task task) {
    setState(() {
      _selectedTaskId = task.id;
    });
    widget.onTaskSelected?.call(task);
  }

  void _resetStatusFilter() {
    if (_filterStatus == 'Todos') return;
    setState(() {
      _filterStatus = 'Todos';
    });
    _statusFieldKey.currentState?.didChange('Todos');
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final isClaro = _isClaroTheme(context);
    final colors = context.tfColors;
    final tasks = _getFilteredAndSortedTasks();
    final rawTextScale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
    final textScale = rawTextScale < 1.0 ? 1.0 : rawTextScale;

    return Container(
      key: const Key('advanced_list_root'),
      color: isClaro ? colors.background : null,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : MediaQuery.sizeOf(context).width;
          final maxHeight = constraints.maxHeight;
          final effectiveWidth = maxWidth / textScale;
          final isNarrowHeader = effectiveWidth < 460 || maxWidth < 520;
          final isStackedFilters = effectiveWidth < 460 || maxWidth < 560;
          final useScrollableLayout =
              isStackedFilters || (maxHeight.isFinite && maxHeight < 520);

          final header = _buildHeader(
            context,
            isMobile: isMobile,
            isClaro: isClaro,
            isCompact: isNarrowHeader,
            taskCount: tasks.length,
          );
          final filters = _buildFilters(
            context,
            isMobile: isMobile,
            isClaro: isClaro,
            isStacked: isStackedFilters,
          );

          if (useScrollableLayout) {
            final horizontalPad = isMobile ? 12.0 : 16.0;
            return ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: tasks.isEmpty ? 3 : tasks.length + 2,
              itemBuilder: (context, index) {
                if (index == 0) return header;
                if (index == 1) return filters;
                if (tasks.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 32,
                    ),
                    child: _buildEmptyState(context, isClaro: isClaro),
                  );
                }
                final task = tasks[index - 2];
                return Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPad,
                    index == 2 ? 12 : 0,
                    horizontalPad,
                    index == tasks.length + 1 ? 16 : 0,
                  ),
                  child: _buildTaskCard(
                    context,
                    task,
                    isMobile: isMobile,
                    isClaro: isClaro,
                    isCompact: isNarrowHeader,
                  ),
                );
              },
            );
          }

          return Column(
            children: [
              header,
              filters,
              Expanded(
                child: _buildTasksList(
                  context,
                  tasks,
                  isMobile: isMobile,
                  isClaro: isClaro,
                  isCompact: isNarrowHeader,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context, {
    required bool isMobile,
    required bool isClaro,
    required bool isCompact,
    required int taskCount,
  }) {
    if (!isClaro) {
      return _buildLegacyHeader(
        isMobile: isMobile,
        isCompact: isCompact,
        taskCount: taskCount,
      );
    }

    final colors = context.tfColors;
    final iconBadge = Container(
      padding: EdgeInsets.all(isCompact ? 8 : 10),
      decoration: BoxDecoration(
        color: TFPrimitiveColors.navy800,
        borderRadius: BorderRadius.circular(isCompact ? 10 : 12),
      ),
      child: Icon(
        Icons.list_alt,
        color: Colors.white,
        size: isCompact ? 20 : 24,
      ),
    );

    final titleWidget = Semantics(
      header: true,
      child: Text(
        'Lista Avançada de Atividades',
        softWrap: true,
        style: TextStyle(
          fontSize: isCompact ? 17 : 22,
          fontWeight: FontWeight.w700,
          color: TFPrimitiveColors.navy800,
          height: 1.2,
        ),
      ),
    );

    final countBadge = Container(
      key: const Key('advanced_list_count_badge'),
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 10 : 12,
        vertical: isCompact ? 5 : 6,
      ),
      decoration: BoxDecoration(
        color: TFPrimitiveColors.navy50,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: TFPrimitiveColors.navy100),
      ),
      child: Text(
        '$taskCount atividades',
        style: TextStyle(
          fontSize: isCompact ? 12 : 13,
          fontWeight: FontWeight.w600,
          color: TFPrimitiveColors.navy800,
        ),
      ),
    );

    final clearFilterButton = _filterStatus != 'Todos'
        ? TextButton.icon(
            key: const Key('advanced_list_clear_filter_button'),
            onPressed: _resetStatusFilter,
            icon: const Icon(Icons.filter_alt_off, size: 16),
            label: const Text('Limpar filtro'),
            style: TextButton.styleFrom(
              foregroundColor: TFPrimitiveColors.navy800,
              backgroundColor: colors.surfaceSecondary,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              minimumSize: const Size(44, 40),
              tapTargetSize: MaterialTapTargetSize.padded,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
                side: BorderSide(color: colors.borderDefault),
              ),
              textStyle: TextStyle(
                fontSize: isCompact ? 12 : 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          )
        : null;

    return Container(
      key: const Key('advanced_list_header'),
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 12 : 20,
        vertical: isCompact ? 12 : 16,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          top: const BorderSide(color: TFPrimitiveColors.navy800, width: 3),
          bottom: BorderSide(color: colors.borderSubtle),
        ),
      ),
      child: isCompact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    iconBadge,
                    const SizedBox(width: 10),
                    Expanded(child: titleWidget),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    countBadge,
                    if (clearFilterButton != null) clearFilterButton,
                  ],
                ),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                iconBadge,
                const SizedBox(width: 14),
                Expanded(child: titleWidget),
                const SizedBox(width: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (clearFilterButton != null) clearFilterButton,
                    countBadge,
                  ],
                ),
              ],
            ),
    );
  }

  Widget _buildLegacyHeader({
    required bool isMobile,
    required bool isCompact,
    required int taskCount,
  }) {
    final iconBox = Container(
      padding: EdgeInsets.all(isCompact ? 10 : 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E3A5F),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        Icons.list_alt,
        color: Colors.white,
        size: isCompact ? 22 : 28,
      ),
    );

    final title = Semantics(
      header: true,
      child: Text(
        'Lista Avançada de Atividades',
        style: TextStyle(
          fontSize: isMobile ? 20 : 24,
          fontWeight: FontWeight.bold,
          color: const Color(0xFF1E3A5F),
        ),
      ),
    );

    final countText = Text(
      '$taskCount atividades',
      style: TextStyle(
        fontSize: isMobile ? 14 : 16,
        color: Colors.grey[600],
      ),
    );

    return Container(
      key: const Key('advanced_list_header'),
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withValues(alpha: 0.1),
            spreadRadius: 1,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: isCompact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    iconBox,
                    const SizedBox(width: 12),
                    Expanded(child: title),
                  ],
                ),
                const SizedBox(height: 8),
                countText,
              ],
            )
          : Row(
              children: [
                iconBox,
                const SizedBox(width: 16),
                Expanded(child: title),
                countText,
              ],
            ),
    );
  }

  Widget _buildFilters(
    BuildContext context, {
    required bool isMobile,
    required bool isClaro,
    required bool isStacked,
  }) {
    final colors = context.tfColors;

    final sortDropdown = KeyedSubtree(
      key: const Key('advanced_list_sort_dropdown'),
      child: DropdownButtonFormField<String>(
        key: _sortFieldKey,
        initialValue: _sortBy,
        isExpanded: true,
        decoration: _buildDropdownDecoration(
          labelText: 'Ordenar por',
          isClaro: isClaro,
          isStacked: isStacked,
          colors: colors,
        ),
        dropdownColor: isClaro ? colors.surface : null,
        iconEnabledColor: isClaro ? TFPrimitiveColors.navy800 : null,
        items: _sortOptions.map((item) {
          return DropdownMenuItem<String>(
            key: ValueKey<String>('advanced_list_sort_option_$item'),
            value: item,
            child: Text(
              item,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: isClaro
                  ? TextStyle(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w500,
                    )
                  : null,
            ),
          );
        }).toList(),
        onChanged: (value) {
          if (value == null) return;
          setState(() {
            _sortBy = value;
          });
        },
      ),
    );

    final statusDropdown = KeyedSubtree(
      key: const Key('advanced_list_status_dropdown'),
      child: DropdownButtonFormField<String>(
        key: _statusFieldKey,
        initialValue: _filterStatus,
        isExpanded: true,
        decoration: _buildDropdownDecoration(
          labelText: 'Status',
          isClaro: isClaro,
          isStacked: isStacked,
          colors: colors,
        ),
        dropdownColor: isClaro ? colors.surface : null,
        iconEnabledColor: isClaro ? TFPrimitiveColors.navy800 : null,
        items: _statusOptions.map((item) {
          return DropdownMenuItem<String>(
            key: ValueKey<String>('advanced_list_status_option_$item'),
            value: item,
            child: Text(
              item,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: isClaro
                  ? TextStyle(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w500,
                    )
                  : null,
            ),
          );
        }).toList(),
        onChanged: (value) {
          if (value == null) return;
          setState(() {
            _filterStatus = value;
          });
        },
      ),
    );

    final sortDirectionControl = _buildSortDirectionControl(
      isClaro: isClaro,
      isStacked: isStacked,
      colors: colors,
    );

    return Container(
      key: const Key('advanced_list_filters'),
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 16,
        vertical: isStacked ? 10 : (isClaro ? 12 : 16),
      ),
      decoration: isClaro
          ? BoxDecoration(
              color: colors.surfaceSecondary,
              border: Border(bottom: BorderSide(color: colors.borderSubtle)),
            )
          : BoxDecoration(color: Colors.grey[50]),
      child: isStacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                sortDropdown,
                const SizedBox(height: 10),
                statusDropdown,
                const SizedBox(height: 10),
                isClaro
                    ? sortDirectionControl
                    : Align(
                        alignment: Alignment.centerRight,
                        child: sortDirectionControl,
                      ),
              ],
            )
          : Row(
              children: [
                Expanded(child: sortDropdown),
                const SizedBox(width: 12),
                Expanded(child: statusDropdown),
                const SizedBox(width: 12),
                sortDirectionControl,
              ],
            ),
    );
  }

  InputDecoration _buildDropdownDecoration({
    required String labelText,
    required bool isClaro,
    required bool isStacked,
    required TFSemanticColors colors,
  }) {
    if (!isClaro) {
      return InputDecoration(
        labelText: labelText,
        isDense: isStacked,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        fillColor: Colors.white,
      );
    }

    return InputDecoration(
      labelText: labelText,
      isDense: isStacked,
      filled: true,
      fillColor: colors.surface,
      contentPadding: EdgeInsets.symmetric(
        horizontal: 12,
        vertical: isStacked ? 10 : 12,
      ),
      labelStyle: const TextStyle(
        color: TFPrimitiveColors.navy800,
        fontWeight: FontWeight.w600,
      ),
      floatingLabelStyle: const TextStyle(
        color: TFPrimitiveColors.navy800,
        fontWeight: FontWeight.w700,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: colors.borderDefault),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: colors.borderDefault),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(
          color: TFPrimitiveColors.navy800,
          width: 1.8,
        ),
      ),
    );
  }

  Widget _buildSortDirectionControl({
    required bool isClaro,
    required bool isStacked,
    required TFSemanticColors colors,
  }) {
    final directionLabel = _sortAscending ? 'Crescente' : 'Decrescente';
    final directionTooltip = _sortAscending
        ? 'Ordem crescente (toque para decrescente)'
        : 'Ordem decrescente (toque para crescente)';

    void toggleDirection() {
      setState(() {
        _sortAscending = !_sortAscending;
      });
    }

    if (!isClaro) {
      return IconButton(
        key: const Key('advanced_list_sort_direction_button'),
        tooltip: directionTooltip,
        icon: Icon(_sortAscending ? Icons.arrow_upward : Icons.arrow_downward),
        onPressed: toggleDirection,
        style: IconButton.styleFrom(
          backgroundColor: Colors.white,
          padding: const EdgeInsets.all(12),
        ),
      );
    }

    final labelText = Text(
      directionLabel,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontWeight: FontWeight.w600,
        color: TFPrimitiveColors.navy800,
      ),
    );

    return Tooltip(
      message: directionTooltip,
      child: Semantics(
        button: true,
        label: 'Direção da ordenação: $directionLabel',
        child: OutlinedButton(
          key: const Key('advanced_list_sort_direction_button'),
          onPressed: toggleDirection,
          style: OutlinedButton.styleFrom(
            foregroundColor: TFPrimitiveColors.navy800,
            backgroundColor: TFPrimitiveColors.navy50,
            side: BorderSide(color: colors.borderDefault),
            minimumSize: const Size(48, 48),
            padding: EdgeInsets.symmetric(
              horizontal: isStacked ? 14 : 12,
              vertical: 10,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Row(
            mainAxisSize: isStacked ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                _sortAscending ? Icons.arrow_upward : Icons.arrow_downward,
                size: 18,
                color: TFPrimitiveColors.navy800,
              ),
              const SizedBox(width: 6),
              if (isStacked) Flexible(child: labelText) else labelText,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTasksList(
    BuildContext context,
    List<Task> tasks, {
    required bool isMobile,
    required bool isClaro,
    required bool isCompact,
  }) {
    if (tasks.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: _buildEmptyState(context, isClaro: isClaro),
        ),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.all(isMobile ? 12 : 16),
      itemCount: tasks.length,
      itemBuilder: (context, index) {
        return _buildTaskCard(
          context,
          tasks[index],
          isMobile: isMobile,
          isClaro: isClaro,
          isCompact: isCompact,
        );
      },
    );
  }

  Widget _buildEmptyState(BuildContext context, {required bool isClaro}) {
    if (!isClaro) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.inbox, size: 64, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            'Nenhuma atividade encontrada',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: Colors.grey[600]),
          ),
        ],
      );
    }

    final colors = context.tfColors;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(
              color: TFPrimitiveColors.navy50,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.inbox,
              size: 40,
              color: TFPrimitiveColors.navy800,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Nenhuma atividade encontrada',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
          if (_filterStatus != 'Todos') ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('advanced_list_empty_clear_filter_button'),
              onPressed: _resetStatusFilter,
              icon: const Icon(Icons.filter_alt_off, size: 18),
              label: const Text('Limpar filtro'),
              style: OutlinedButton.styleFrom(
                foregroundColor: TFPrimitiveColors.navy800,
                side: const BorderSide(color: TFPrimitiveColors.navy800),
                minimumSize: const Size(48, 44),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTaskCard(
    BuildContext context,
    Task task, {
    required bool isMobile,
    required bool isClaro,
    required bool isCompact,
  }) {
    final isSelected = _selectedTaskId == task.id;
    final colors = context.tfColors;

    final statusBadge = isClaro
        ? _buildClaroStatusBadge(task.status, colors, isCompact)
        : Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _getStatusColor(task.status).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              task.status,
              style: TextStyle(
                color: _getStatusColor(task.status),
                fontWeight: FontWeight.w600,
                fontSize: isMobile ? 11 : 12,
              ),
            ),
          );

    final priorityBadge = task.prioridade == null
        ? null
        : isClaro
        ? _buildClaroPriorityBadge(task.prioridade!, colors, isCompact)
        : Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _getPriorityColor(
                task.prioridade!,
              ).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.flag,
                  size: 14,
                  color: _getPriorityColor(task.prioridade!),
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    task.prioridade!,
                    softWrap: true,
                    style: TextStyle(
                      color: _getPriorityColor(task.prioridade!),
                      fontWeight: FontWeight.w600,
                      fontSize: isMobile ? 11 : 12,
                    ),
                  ),
                ),
              ],
            ),
          );

    final cardBody = Padding(
      padding: EdgeInsets.all(isMobile || isCompact ? 12 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                statusBadge,
                if (priorityBadge != null) priorityBadge,
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            task.tarefa,
            softWrap: true,
            style: isClaro
                ? TextStyle(
                    fontSize: isCompact ? 15 : 16.5,
                    fontWeight: FontWeight.w700,
                    color: isSelected
                        ? TFPrimitiveColors.navy800
                        : colors.textPrimary,
                    height: 1.25,
                  )
                : TextStyle(
                    fontSize: isMobile ? 15 : 17,
                    fontWeight: FontWeight.bold,
                  ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              _buildInfoChip(
                Icons.location_on,
                task.locais.isNotEmpty ? task.locais.join(', ') : '',
                isMobile: isMobile,
                isClaro: isClaro,
                colors: colors,
              ),
              _buildInfoChip(
                Icons.person,
                task.executor,
                isMobile: isMobile,
                isClaro: isClaro,
                colors: colors,
              ),
              _buildInfoChip(
                Icons.directions_car,
                task.frota,
                isMobile: isMobile,
                isClaro: isClaro,
                colors: colors,
              ),
              _buildInfoChip(
                Icons.calendar_today,
                '${task.dataInicio.day}/${task.dataInicio.month} - ${task.dataFim.day}/${task.dataFim.month}',
                isMobile: isMobile,
                isClaro: isClaro,
                colors: colors,
              ),
            ],
          ),
        ],
      ),
    );

    if (!isClaro) {
      return Semantics(
        button: true,
        selected: isSelected,
        child: Card(
          key: ValueKey<String>('advanced_list_task_card_${task.id}'),
          elevation: 2,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: InkWell(
            onTap: () => _selectTask(task),
            borderRadius: BorderRadius.circular(12),
            child: cardBody,
          ),
        ),
      );
    }

    final statusAccent = _getClaroStatusAccent(task.status, colors);
    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Atividade ${task.tarefa}, status ${task.status}',
      child: Card(
        key: ValueKey<String>('advanced_list_task_card_${task.id}'),
        elevation: isSelected ? 2 : 0.5,
        shadowColor: TFPrimitiveColors.navy900.withValues(alpha: 0.08),
        color: isSelected
            ? Color.alphaBlend(colors.selected, colors.surface)
            : colors.surface,
        margin: const EdgeInsets.only(bottom: 12),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: isSelected
                ? TFPrimitiveColors.navy800
                : colors.borderSubtle,
            width: isSelected ? 1.8 : 1.0,
          ),
        ),
        child: InkWell(
          onTap: () => _selectTask(task),
          hoverColor: colors.hover,
          focusColor: colors.focus,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: isSelected ? TFPrimitiveColors.navy800 : statusAccent,
                  width: 4,
                ),
              ),
            ),
            child: cardBody,
          ),
        ),
      ),
    );
  }

  Widget _buildClaroStatusBadge(
    String status,
    TFSemanticColors colors,
    bool isCompact,
  ) {
    final Color background;
    final Color foreground;
    switch (status) {
      case 'ANDA':
        background = colors.warningBackground;
        foreground = TFPrimitiveColors.amber700;
        break;
      case 'CONC':
        background = colors.successBackground;
        foreground = TFPrimitiveColors.green700;
        break;
      case 'PROG':
        background = colors.infoBackground;
        foreground = TFPrimitiveColors.navy800;
        break;
      default:
        background = colors.surfaceSecondary;
        foreground = colors.textSecondary;
        break;
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 10 : 12,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: foreground,
          fontWeight: FontWeight.w700,
          fontSize: isCompact ? 11 : 12,
        ),
      ),
    );
  }

  Widget _buildClaroPriorityBadge(
    String priority,
    TFSemanticColors colors,
    bool isCompact,
  ) {
    final Color background;
    final Color foreground;
    switch (priority.toUpperCase()) {
      case 'ALTA':
        background = colors.dangerBackground;
        foreground = TFPrimitiveColors.red700;
        break;
      case 'MEDIA':
      case 'MÉDIA':
        background = colors.warningBackground;
        foreground = TFPrimitiveColors.amber700;
        break;
      case 'BAIXA':
        background = colors.successBackground;
        foreground = TFPrimitiveColors.green700;
        break;
      default:
        background = colors.surfaceSecondary;
        foreground = colors.textSecondary;
        break;
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 10 : 12,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.flag, size: 14, color: foreground),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              priority,
              softWrap: true,
              style: TextStyle(
                color: foreground,
                fontWeight: FontWeight.w700,
                fontSize: isCompact ? 11 : 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getClaroStatusAccent(String status, TFSemanticColors colors) {
    switch (status) {
      case 'ANDA':
        return colors.warning;
      case 'CONC':
        return colors.success;
      case 'PROG':
        return TFPrimitiveColors.navy800;
      default:
        return colors.borderStrong;
    }
  }

  Widget _buildInfoChip(
    IconData icon,
    String label, {
    required bool isMobile,
    required bool isClaro,
    required TFSemanticColors colors,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(
            icon,
            size: 14,
            color: isClaro
                ? TFPrimitiveColors.navy800.withValues(alpha: 0.78)
                : Colors.grey[600],
          ),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            softWrap: true,
            style: TextStyle(
              fontSize: isMobile ? 11 : 12,
              color: isClaro ? colors.textSecondary : Colors.grey[700],
              fontWeight: isClaro ? FontWeight.w500 : FontWeight.normal,
            ),
          ),
        ),
      ],
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'ANDA':
        return Colors.orange;
      case 'CONC':
        return Colors.green;
      case 'PROG':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  Color _getPriorityColor(String priority) {
    switch (priority.toUpperCase()) {
      case 'ALTA':
        return Colors.red;
      case 'MEDIA':
        return Colors.orange;
      case 'BAIXA':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  List<Task> _getFilteredAndSortedTasks() {
    // Usar tarefas já carregadas
    var tasks = <Task>[];

    // Filtrar por status
    if (_filterStatus != 'Todos') {
      tasks = _allTasks.where((task) => task.status == _filterStatus).toList();
    } else {
      tasks = List<Task>.from(_allTasks);
    }

    // Criar uma nova lista modificável para ordenação
    final sortedTasks = List<Task>.from(tasks);

    // Ordenar
    sortedTasks.sort((a, b) {
      int comparison = 0;
      switch (_sortBy) {
        case 'Data':
          comparison = a.dataInicio.compareTo(b.dataInicio);
          break;
        case 'Status':
          comparison = a.status.compareTo(b.status);
          break;
        case 'Prioridade':
          comparison = (a.prioridade ?? '').compareTo(b.prioridade ?? '');
          break;
        case 'Tarefa':
          comparison = a.tarefa.compareTo(b.tarefa);
          break;
        case 'Executor':
          comparison = a.executor.compareTo(b.executor);
          break;
      }
      return _sortAscending ? comparison : -comparison;
    });

    return sortedTasks;
  }
}
