import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/task.dart';
import '../services/task_service.dart';
import '../utils/responsive.dart';
import 'task_view_dialog.dart';

class MaintenanceHistoryView extends StatefulWidget {
  final TaskService taskService;
  final List<Task>? filteredTasks; // Tarefas já filtradas (opcional)

  const MaintenanceHistoryView({
    super.key,
    required this.taskService,
    this.filteredTasks,
  });

  @override
  State<MaintenanceHistoryView> createState() => _MaintenanceHistoryViewState();
}

class _MaintenanceHistoryViewState extends State<MaintenanceHistoryView> {
  String _selectedFilter = 'Todas';
  String _selectedPeriod = 'Últimos 6 meses';
  Future<List<Task>>? _tasksFuture;

  @override
  void initState() {
    super.initState();
    _syncFuture();
  }

  @override
  void didUpdateWidget(covariant MaintenanceHistoryView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filteredTasks != widget.filteredTasks ||
        oldWidget.taskService != widget.taskService) {
      _syncFuture();
    }
  }

  void _syncFuture() {
    _tasksFuture =
        widget.filteredTasks == null ? widget.taskService.getAllTasks() : null;
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);

    // Se filteredTasks foi fornecido, usar diretamente
    if (widget.filteredTasks != null) {
      final allTasks = widget.filteredTasks!;
      final history = _getFilteredHistory(allTasks);
      return Column(
        children: [
          _buildHeader(isMobile, allTasks),
          _buildFilters(isMobile),
          Expanded(
            child: _buildHistoryList(history, isMobile),
          ),
        ],
      );
    }

    return FutureBuilder<List<Task>>(
      future: _tasksFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: TFLoading(message: 'Carregando histórico...'));
        }
        if (snapshot.hasError) {
          return Center(
            child: TFEmptyState(
              icon: Icons.error_outline,
              title: 'Erro ao carregar histórico',
              description: 'Não foi possível carregar o histórico de manutenções.',
              action: TFButton(
                label: 'Tentar novamente',
                variant: TFButtonVariant.primary,
                onPressed: () => setState(_syncFuture),
              ),
            ),
          );
        }
        final allTasks = snapshot.data ?? [];
        final history = _getFilteredHistory(allTasks);

        return Column(
          children: [
            _buildHeader(isMobile, allTasks),
            _buildFilters(isMobile),
            Expanded(
              child: _buildHistoryList(history, isMobile),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHeader(bool isMobile, List<Task> allTasks) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    return Container(
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(bottom: BorderSide(color: colors.borderSubtle)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.primary,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.history, color: colors.primaryForeground, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              'Histórico de Manutenções',
              style: (isMobile ? typography.sectionTitle : typography.pageTitle)
                  .copyWith(color: colors.textPrimary),
            ),
          ),
          Text(
            '${_getFilteredHistory(allTasks).length} registros',
            style: TextStyle(
              fontSize: isMobile ? 14 : 16,
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters(bool isMobile) {
    final colors = context.tfColors;
    final filterField = DropdownButtonFormField<String>(
      initialValue: _selectedFilter,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Filtro',
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        fillColor: colors.surface,
      ),
      items: ['Todas', 'Concluídas', 'Canceladas', 'Preventivas', 'Corretivas'].map((item) {
        return DropdownMenuItem(
          value: item,
          child: Text(item, overflow: TextOverflow.ellipsis),
        );
      }).toList(),
      onChanged: (value) {
        if (value == null) return;
        setState(() {
          _selectedFilter = value;
        });
      },
    );
    final periodField = DropdownButtonFormField<String>(
      initialValue: _selectedPeriod,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Período',
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        fillColor: colors.surface,
      ),
      items: ['Últimos 3 meses', 'Últimos 6 meses', 'Último ano', 'Todo período'].map((item) {
        return DropdownMenuItem(
          value: item,
          child: Text(item, overflow: TextOverflow.ellipsis),
        );
      }).toList(),
      onChanged: (value) {
        if (value == null) return;
        setState(() {
          _selectedPeriod = value;
        });
      },
    );

    return Container(
      padding: EdgeInsets.all(isMobile ? 12 : 16),
      color: colors.surfaceSecondary,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 460) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                filterField,
                const SizedBox(height: 10),
                periodField,
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: filterField),
              const SizedBox(width: 12),
              Expanded(child: periodField),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHistoryList(List<Task> history, bool isMobile) {
    if (history.isEmpty) {
      return const Center(
        child: TFEmptyState(
          icon: Icons.history,
          title: 'Nenhum histórico encontrado',
          description: 'Não há registros de manutenção para os filtros selecionados.',
        ),
      );
    }

    // Agrupar por mês
    final grouped = <String, List<Task>>{};
    for (var task in history) {
      final monthKey = '${task.dataFim.month}/${task.dataFim.year}';
      grouped.putIfAbsent(monthKey, () => []).add(task);
    }

    return ListView.builder(
      padding: EdgeInsets.all(isMobile ? 12 : 16),
      itemCount: grouped.length,
      itemBuilder: (context, index) {
        final monthKey = grouped.keys.toList()[index];
        final tasks = grouped[monthKey]!;
        return _buildMonthGroup(monthKey, tasks, isMobile);
      },
    );
  }

  Widget _buildMonthGroup(String monthKey, List<Task> tasks, bool isMobile) {
    final colors = context.tfColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            _formatMonth(monthKey),
            style: TextStyle(
              fontSize: isMobile ? 16 : 18,
              fontWeight: FontWeight.bold,
              color: colors.primary,
            ),
          ),
        ),
        ...tasks.map((task) => _buildHistoryCard(task, isMobile)),
      ],
    );
  }

  Widget _buildHistoryCard(Task task, bool isMobile) {
    final colors = context.tfColors;
    return Card(
      elevation: 0,
      color: colors.surfaceElevated,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.borderSubtle),
      ),
      child: InkWell(
        onTap: () {
          _showTaskDetails(context, task);
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: EdgeInsets.all(isMobile ? 12 : 16),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 60,
                decoration: BoxDecoration(
                  color: _getStatusColor(task.status),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: _getStatusColor(task.status).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            task.status,
                            style: TextStyle(
                              fontSize: isMobile ? 10 : 11,
                              color: _getStatusColor(task.status),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: colors.info.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            task.tipo,
                            style: TextStyle(
                              fontSize: isMobile ? 10 : 11,
                              color: colors.info,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      task.tarefa,
                      style: TextStyle(
                        fontSize: isMobile ? 14 : 16,
                        fontWeight: FontWeight.bold,
                        color: colors.textPrimary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.calendar_today, size: 14, color: colors.textSecondary),
                            const SizedBox(width: 4),
                            Text(
                              '${task.dataInicio.day}/${task.dataInicio.month}/${task.dataInicio.year} - ${task.dataFim.day}/${task.dataFim.month}/${task.dataFim.year}',
                              style: TextStyle(
                                fontSize: isMobile ? 11 : 12,
                                color: colors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.person, size: 14, color: colors.textSecondary),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                task.executor,
                                style: TextStyle(
                                  fontSize: isMobile ? 11 : 12,
                                  color: colors.textSecondary,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: colors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }

  void _showTaskDetails(BuildContext context, Task task) {
    showDialog(
      context: context,
      builder: (context) => TaskViewDialog(task: task),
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

  String _formatMonth(String monthKey) {
    final parts = monthKey.split('/');
    final month = int.parse(parts[0]);
    final year = parts[1];
    final months = [
      'Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho',
      'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro'
    ];
    return '${months[month - 1]} $year';
  }

  List<Task> _getFilteredHistory(List<Task> allTasks) {
    var tasks = List<Task>.from(allTasks); // Criar cópia mutável
    final now = DateTime.now();

    // Filtrar por período
    switch (_selectedPeriod) {
      case 'Últimos 3 meses':
        final cutoff = now.subtract(const Duration(days: 90));
        tasks = tasks.where((t) => t.dataFim.isAfter(cutoff)).toList();
        break;
      case 'Últimos 6 meses':
        final cutoff = now.subtract(const Duration(days: 180));
        tasks = tasks.where((t) => t.dataFim.isAfter(cutoff)).toList();
        break;
      case 'Último ano':
        final cutoff = now.subtract(const Duration(days: 365));
        tasks = tasks.where((t) => t.dataFim.isAfter(cutoff)).toList();
        break;
    }

    // Filtrar por tipo
    switch (_selectedFilter) {
      case 'Concluídas':
        tasks = tasks.where((t) => t.status == 'CONC').toList();
        break;
      case 'Canceladas':
        tasks = tasks.where((t) => t.status == 'CANC').toList();
        break;
      case 'Preventivas':
        tasks = tasks.where((t) => t.tipo == 'PMP').toList();
        break;
      case 'Corretivas':
        tasks = tasks.where((t) => t.tipo == 'CORRECAO').toList();
        break;
    }

    // Criar lista mutável para ordenação
    final sortedTasks = List<Task>.from(tasks);
    // Ordenar por data (mais recente primeiro)
    sortedTasks.sort((a, b) => b.dataFim.compareTo(a.dataFim));

    return sortedTasks;
  }
}

