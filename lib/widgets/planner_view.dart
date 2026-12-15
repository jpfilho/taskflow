import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/status.dart';
import '../models/task.dart';
import '../services/status_service.dart';
import '../services/task_service.dart';
import '../utils/responsive.dart';

class PlannerView extends StatefulWidget {
  final List<Task> tasks;
  final TaskService taskService;
  final Function() onTasksUpdated;
  final Function(Task) onTaskSelected;
  final Function(Task) onEdit;
  final Function(Task) onDelete;
  final Function(Task) onDuplicate;
  final Function(Task) onCreateSubtask;

  /// Fluxo dedicado de criação a partir de um rascunho pré-preenchido com o status
  /// da coluna. Quando omitido, mantém fallback para [onEdit].
  final Function(Task)? onCreateTask;

  /// Controla se o usuário atual pode criar, editar, excluir ou mover tarefas
  /// no quadro (alinhado às permissões vigentes e ao modo somente leitura de
  /// outra divisão). Em modo consulta (`false`), mantém abertura de detalhes.
  final bool canEditTasks;

  /// Verificação assíncrona opcional de permissão antes de operações mutáveis
  /// no quadro (ex.: `_ensureCanEditTasks` em Atividades).
  final Future<bool> Function()? ensureCanEdit;

  /// Ação opcional para abrir um fluxo real de filtros compartilhado.
  /// Quando nulo, o cabeçalho não exibe controle inativo de filtros.
  final VoidCallback? onOpenFilters;

  /// Loader opcional de status para injeção determinística em testes.
  /// Quando omitido, usa [StatusService.getAllStatus].
  final Future<List<Status>> Function()? loadStatuses;

  const PlannerView({
    super.key,
    required this.tasks,
    required this.taskService,
    required this.onTasksUpdated,
    required this.onTaskSelected,
    required this.onEdit,
    required this.onDelete,
    required this.onDuplicate,
    required this.onCreateSubtask,
    this.onCreateTask,
    this.canEditTasks = true,
    this.ensureCanEdit,
    this.onOpenFilters,
    this.loadStatuses,
  });

  @override
  State<PlannerView> createState() => _PlannerViewState();
}

class _PlannerViewState extends State<PlannerView> {
  final ScrollController _horizontalScrollController = ScrollController();
  List<Map<String, dynamic>> _statusList = [];
  bool _isLoadingStatus = true;
  String? _statusLoadError;
  final Set<String> _movingTaskIds = {};

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  @override
  void dispose() {
    _horizontalScrollController.dispose();
    super.dispose();
  }

  Future<List<Status>> _fetchStatuses() {
    final customLoader = widget.loadStatuses;
    if (customLoader != null) {
      return customLoader();
    }
    return StatusService().getAllStatus();
  }

  Future<void> _loadStatus() async {
    if (mounted) {
      setState(() {
        _isLoadingStatus = true;
        _statusLoadError = null;
      });
    }
    try {
      final statuses = await _fetchStatuses();
      if (!mounted) return;
      setState(() {
        _statusList = statuses
            .map<Map<String, dynamic>>(
              (s) => <String, dynamic>{
                'id': s.id,
                'codigo': s.codigo,
                'descricao': s.status, // Status.status é o nome/descrição
                'cor': s.cor,
              },
            )
            .toList();
        _isLoadingStatus = false;
        _statusLoadError = null;
      });
    } catch (e) {
      debugPrint('❌ Erro ao carregar status: $e');
      if (!mounted) return;
      setState(() {
        _isLoadingStatus = false;
        _statusLoadError = 'Não foi possível carregar as colunas de status.';
      });
    }
  }

  // Agrupar tarefas por status preservando ordem das colunas e fallback na 1ª coluna
  Map<String, List<Task>> _groupTasksByStatus() {
    final Map<String, List<Task>> grouped = {};

    // Inicializar todas as colunas na ordem recebida
    for (final status in _statusList) {
      grouped[status['codigo'] as String] = [];
    }

    // Agrupar tarefas
    for (final task in widget.tasks) {
      final statusCode = task.status;
      if (grouped.containsKey(statusCode)) {
        grouped[statusCode]!.add(task);
      } else if (grouped.isNotEmpty) {
        // Se o status não estiver na lista, adicionar à primeira coluna
        grouped[grouped.keys.first]!.add(task);
      }
    }

    return grouped;
  }

  Task _buildDraftTaskForStatus(Map<String, dynamic> status) {
    return Task(
      id: '',
      statusId: status['id'] as String,
      status: status['codigo'] as String,
      statusNome: status['descricao'] as String,
      regionalId: null,
      divisaoId: null,
      segmentoId: null,
      localIds: [],
      executorIds: [],
      equipeIds: [],
      localId: null,
      equipeId: null,
      regional: '',
      divisao: '',
      locais: [],
      segmento: '',
      equipes: [],
      equipeExecutores: null,
      tipo: '',
      ordem: null,
      tarefa: '',
      executores: [],
      executor: '',
      frota: '',
      coordenador: '',
      si: '',
      dataInicio: DateTime.now(),
      dataFim: DateTime.now().add(const Duration(days: 1)),
      ganttSegments: [],
      observacoes: null,
      horasPrevistas: null,
      horasExecutadas: null,
      prioridade: null,
      dataCriacao: null,
      parentId: null,
    );
  }

  void _triggerCreateTaskForStatus(Map<String, dynamic> status) {
    if (!widget.canEditTasks) return;
    final draft = _buildDraftTaskForStatus(status);
    final createHandler = widget.onCreateTask;
    if (createHandler != null) {
      createHandler(draft);
    } else {
      widget.onEdit(draft);
    }
  }

  void _showMoveErrorSnackBar(String message) {
    if (!mounted) return;
    final colors = context.tfColors;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: context.tfTypography.bodyMedium.copyWith(
              color: colors.dangerForeground,
              fontWeight: FontWeight.w500,
            ),
          ),
          backgroundColor: colors.danger,
        ),
      );
  }

  Future<void> _moveTaskToStatus(Task task, String newStatus) async {
    if (!widget.canEditTasks) return;
    if (_statusList.isEmpty || task.id.isEmpty) return;
    if (_movingTaskIds.contains(task.id)) return;
    _movingTaskIds.add(task.id);

    try {
      final ensureCanEdit = widget.ensureCanEdit;
      if (ensureCanEdit != null) {
        final allowed = await ensureCanEdit();
        if (!allowed || !mounted) return;
      }

      debugPrint(
        '🔄 Movendo tarefa ${task.tarefa} de ${task.status} para $newStatus',
      );

      // Buscar o ID do novo status
      final newStatusObj = _statusList.firstWhere(
        (s) => s['codigo'] == newStatus,
        orElse: () => _statusList.first,
      );

      debugPrint(
        '📋 Novo status: ${newStatusObj['codigo']} (${newStatusObj['descricao']})',
      );
      debugPrint('📋 Status ID: ${newStatusObj['id']}');

      // Atualizar a tarefa usando copyWith
      final updatedTask = task.copyWith(
        statusId: newStatusObj['id'] as String,
        status: newStatusObj['codigo'] as String,
        statusNome: newStatusObj['descricao'] as String,
      );

      debugPrint('✅ Tarefa atualizada localmente. Chamando updateTask...');
      final result = await widget.taskService.updateTask(task.id, updatedTask);
      debugPrint(
        '✅ updateTask retornou: ${result != null ? "sucesso" : "null"}',
      );

      if (result == null) {
        _showMoveErrorSnackBar(
          'Erro ao mover tarefa: não foi possível salvar a alteração.',
        );
        return;
      }

      // Recarregar tarefas somente após confirmação da atualização
      widget.onTasksUpdated();

      if (mounted) {
        final colors = context.tfColors;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                'Tarefa movida para ${newStatusObj['descricao']}',
                style: context.tfTypography.bodyMedium.copyWith(
                  color: colors.successForeground,
                  fontWeight: FontWeight.w500,
                ),
              ),
              duration: const Duration(seconds: 2),
              backgroundColor: colors.success,
            ),
          );
      }
    } catch (e) {
      debugPrint('❌ Erro ao mover tarefa: $e');
      _showMoveErrorSnackBar('Erro ao mover tarefa. Tente novamente.');
    } finally {
      _movingTaskIds.remove(task.id);
    }
  }

  Color _resolveBrandHeadingColor(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.tfColors;
    if (theme.brightness == Brightness.dark) {
      return colors.textPrimary;
    }
    return theme.colorScheme.secondary;
  }

  Color _resolveColumnSurface(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.tfColors;
    return theme.brightness == Brightness.dark
        ? colors.surface
        : colors.surfaceSecondary;
  }

  Color _resolveCardSurface(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.tfColors;
    return theme.brightness == Brightness.dark
        ? colors.surfaceElevated
        : colors.surface;
  }

  double _resolveColumnWidth(BuildContext context, bool isMobile) {
    if (isMobile) return 280.0;
    final density = context.tfDensity;
    return switch (density.mode) {
      TFDensityMode.dense => 296.0,
      TFDensityMode.compact => 308.0,
      TFDensityMode.comfortable => 320.0,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;

    if (_isLoadingStatus) {
      return Container(
        color: colors.background,
        child: const TFLoading(
          mode: TFLoadingMode.page,
          message: 'Carregando colunas do Planner...',
        ),
      );
    }

    final groupedTasks = _groupTasksByStatus();
    final isMobile = Responsive.isMobile(context);

    return Container(
      color: colors.background,
      child: Column(
        children: [
          _buildHeader(context, isMobile),
          Expanded(
            child: _statusList.isEmpty
                ? (_statusLoadError != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.error_outline,
                                size: 42,
                                color: colors.danger,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _statusLoadError!,
                                textAlign: TextAlign.center,
                                style: context.tfTypography.bodyLarge.copyWith(
                                  color: colors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton.icon(
                                key: const Key('planner_retry_status_btn'),
                                onPressed: _loadStatus,
                                icon: const Icon(Icons.refresh, size: 18),
                                label: const Text('Tentar novamente'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : const TFEmptyState(
                        icon: Icons.view_kanban_outlined,
                        title: 'Nenhum status disponível',
                        description:
                            'Não há colunas de status configuradas para exibir o Planner.',
                        fullPage: true,
                      ))
                : _buildKanbanColumns(context, groupedTasks, isMobile),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool isMobile) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final density = context.tfDensity;
    final brandColor = _resolveBrandHeadingColor(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final verticalPad = switch (density.mode) {
      TFDensityMode.dense => spacing.sm,
      TFDensityMode.compact => spacing.sm + 2,
      TFDensityMode.comfortable => spacing.md,
    };
    final horizontalPad = isMobile ? spacing.md : spacing.lg;
    final canCreateTask = widget.canEditTasks && _statusList.isNotEmpty;
    final onOpenFilters = widget.onOpenFilters;

    void onNewTask() {
      if (!widget.canEditTasks || _statusList.isEmpty) return;
      _triggerCreateTaskForStatus(_statusList.first);
    }

    final totalTasksLabel =
        '${widget.tasks.length} ${widget.tasks.length == 1 ? 'tarefa' : 'tarefas'}';

    return Container(
      key: const ValueKey('planner_header'),
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPad,
        vertical: verticalPad,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          bottom: BorderSide(color: colors.borderSubtle, width: 1.0),
        ),
        boxShadow: context.tfElevation.raised,
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: isDark
                  ? colors.primary.withValues(alpha: 0.16)
                  : brandColor.withValues(alpha: 0.10),
              borderRadius: radius.borderSm,
              border: Border.all(
                color: isDark
                    ? colors.primary.withValues(alpha: 0.30)
                    : brandColor.withValues(alpha: 0.18),
              ),
            ),
            child: Icon(
              Icons.view_kanban_rounded,
              size: 18,
              color: isDark ? colors.primary : brandColor,
            ),
          ),
          SizedBox(width: spacing.sm),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    'Planner',
                    style: typography.sectionTitle.copyWith(
                      fontSize: isMobile ? 16 : 18,
                      fontWeight: FontWeight.w700,
                      color: brandColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (!isMobile) ...[
                  SizedBox(width: spacing.sm),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: spacing.sm,
                      vertical: spacing.xxs + 1,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surfaceSecondary,
                      borderRadius: radius.borderFull,
                      border: Border.all(color: colors.borderSubtle),
                    ),
                    child: Text(
                      totalTasksLabel,
                      style: typography.labelSmall.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (widget.canEditTasks) ...[
            SizedBox(width: spacing.sm),
            if (isMobile)
              _KeyboardActivatable(
                onActivate: canCreateTask ? onNewTask : null,
                child: TFIconButton(
                  key: const ValueKey('planner_new_task_action'),
                  icon: TFIcons.add,
                  tooltip: 'Nova Tarefa',
                  variant: TFIconButtonVariant.subtle,
                  onPressed: canCreateTask ? onNewTask : null,
                ),
              )
            else
              Tooltip(
                message: 'Nova Tarefa',
                waitDuration: const Duration(milliseconds: 400),
                child: _KeyboardActivatable(
                  onActivate: canCreateTask ? onNewTask : null,
                  child: TFButton(
                    key: const ValueKey('planner_new_task_action'),
                    label: 'Nova Tarefa',
                    leadingIcon: TFIcons.add,
                    variant: TFButtonVariant.primary,
                    size: TFButtonSize.small,
                    semanticLabel: 'Nova Tarefa',
                    onPressed: canCreateTask ? onNewTask : null,
                  ),
                ),
              ),
          ],
          if (onOpenFilters != null) ...[
            SizedBox(width: spacing.xs),
            _KeyboardActivatable(
              onActivate: onOpenFilters,
              child: TFIconButton(
                key: const ValueKey('planner_filters_action'),
                icon: Icons.filter_list_rounded,
                tooltip: 'Filtros',
                variant: TFIconButtonVariant.subtle,
                onPressed: onOpenFilters,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildKanbanColumns(
    BuildContext context,
    Map<String, List<Task>> groupedTasks,
    bool isMobile,
  ) {
    final spacing = context.tfSpacing;
    final density = context.tfDensity;
    final boardPadding = switch (density.mode) {
      TFDensityMode.dense => spacing.md,
      TFDensityMode.compact => spacing.md + 2,
      TFDensityMode.comfortable => spacing.lg,
    };
    final columnGap = switch (density.mode) {
      TFDensityMode.dense => spacing.sm + 2,
      TFDensityMode.compact => spacing.md,
      TFDensityMode.comfortable => spacing.md + 2,
    };

    return Scrollbar(
      controller: _horizontalScrollController,
      thumbVisibility: !isMobile,
      interactive: true,
      child: ListView.builder(
        key: const ValueKey('planner_columns_list'),
        controller: _horizontalScrollController,
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.all(boardPadding),
        itemCount: _statusList.length,
        itemBuilder: (context, index) {
          final status = _statusList[index];
          final statusCode = status['codigo'] as String;
          final tasks = groupedTasks[statusCode] ?? [];
          final color = _parseColor(status['cor'] as String?);
          final isLast = index == _statusList.length - 1;

          return Padding(
            padding: EdgeInsets.only(right: isLast ? 0 : columnGap),
            child: _buildStatusColumn(
              context: context,
              status: status,
              tasks: tasks,
              color: color,
              isMobile: isMobile,
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatusColumn({
    required BuildContext context,
    required Map<String, dynamic> status,
    required List<Task> tasks,
    required Color color,
    required bool isMobile,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final borders = context.tfBorders;
    final motion = context.tfMotion;
    final density = context.tfDensity;
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;

    final statusCode = status['codigo'] as String;
    final statusDesc = status['descricao'] as String;
    final columnSurface = _resolveColumnSurface(context);
    final brandHeadingColor = _resolveBrandHeadingColor(context);
    final columnWidth = _resolveColumnWidth(context, isMobile);

    final headerPadding = switch (density.mode) {
      TFDensityMode.dense => EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.sm,
      ),
      TFDensityMode.compact => EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.sm + 2,
      ),
      TFDensityMode.comfortable => EdgeInsets.all(spacing.md),
    };

    return DragTarget<Task>(
      onWillAcceptWithDetails: (details) {
        if (!widget.canEditTasks) return false;
        final task = details.data;
        final canAccept = task.status != statusCode;
        debugPrint(
          '🔍 Verificando se pode aceitar tarefa ${task.tarefa} (status: ${task.status}) na coluna $statusCode: $canAccept',
        );
        return canAccept;
      },
      onAcceptWithDetails: (details) {
        if (!widget.canEditTasks) return;
        final task = details.data;
        debugPrint('📦 Tarefa ${task.tarefa} aceita na coluna $statusCode');
        if (task.status != statusCode) {
          _moveTaskToStatus(task, statusCode);
        }
      },
      onLeave: (task) {
        debugPrint('👋 Tarefa ${task?.tarefa} saiu da área da coluna $statusCode');
      },
      builder: (context, candidateData, rejectedData) {
        final isDraggingOver = widget.canEditTasks && candidateData.isNotEmpty;
        final isRejectedOver =
            widget.canEditTasks && !isDraggingOver && rejectedData.isNotEmpty;

        final columnBg = isDraggingOver
            ? Color.alphaBlend(
                color.withValues(alpha: isDark ? 0.16 : 0.08),
                columnSurface,
              )
            : columnSurface;

        final headerBg = Color.alphaBlend(
          color.withValues(
            alpha: isDraggingOver
                ? (isDark ? 0.24 : 0.16)
                : (isDark ? 0.14 : 0.08),
          ),
          columnSurface,
        );

        final countBadgeBg = Color.alphaBlend(
          color.withValues(alpha: isDark ? 0.24 : 0.16),
          headerBg,
        );
        final countBadgeFg = _accessibleAccentOnSurface(
          color,
          countBadgeBg,
          brightness,
        );
        final dropHintFg = _accessibleAccentOnSurface(
          color,
          columnBg,
          brightness,
        );

        final borderColor = isDraggingOver
            ? color
            : (isRejectedOver
                  ? colors.borderStrong
                  : (isDark ? colors.borderDefault : colors.borderSubtle));
        final borderWidth = isDraggingOver
            ? borders.widthStrong
            : borders.widthSubtle;

        return Semantics(
          container: true,
          label:
              'Coluna $statusDesc, ${tasks.length} ${tasks.length == 1 ? 'tarefa' : 'tarefas'}',
          child: AnimatedContainer(
            key: ValueKey('planner_column_$statusCode'),
            duration: motion.fast,
            curve: motion.standardCurve,
            width: columnWidth,
            decoration: BoxDecoration(
              color: columnBg,
              borderRadius: radius.borderMd,
              border: Border.all(color: borderColor, width: borderWidth),
              boxShadow: isDraggingOver
                  ? [
                      BoxShadow(
                        color: color.withValues(alpha: isDark ? 0.28 : 0.20),
                        blurRadius: 12,
                        spreadRadius: 1,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : context.tfElevation.flat,
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Faixa semântica superior da coluna
                Container(
                  height: isDraggingOver ? 4.0 : 3.0,
                  color: color,
                ),
                // Header da coluna
                Container(
                  padding: headerPadding,
                  decoration: BoxDecoration(
                    color: headerBg,
                    border: Border(
                      bottom: BorderSide(
                        color: isDraggingOver
                            ? color.withValues(alpha: 0.45)
                            : colors.borderSubtle,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.25)
                                : Colors.black.withValues(alpha: 0.12),
                            width: 1,
                          ),
                        ),
                      ),
                      SizedBox(width: spacing.sm),
                      Expanded(
                        child: Text(
                          statusDesc,
                          style: typography.cardTitle.copyWith(
                            fontWeight: FontWeight.w700,
                            color: brandHeadingColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      SizedBox(width: spacing.xs),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: spacing.sm,
                          vertical: spacing.xxs + 1,
                        ),
                        decoration: BoxDecoration(
                          color: countBadgeBg,
                          borderRadius: radius.borderFull,
                          border: Border.all(
                            color: color.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          '${tasks.length}',
                          style: typography.labelSmall.copyWith(
                            fontWeight: FontWeight.w700,
                            color: countBadgeFg,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                if (isDraggingOver && tasks.isNotEmpty)
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: spacing.md,
                      vertical: spacing.xs + 2,
                    ),
                    decoration: BoxDecoration(
                      color: Color.alphaBlend(
                        color.withValues(alpha: isDark ? 0.22 : 0.12),
                        columnBg,
                      ),
                      border: Border(
                        bottom: BorderSide(
                          color: color.withValues(alpha: 0.35),
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.arrow_downward_rounded,
                          size: 14,
                          color: dropHintFg,
                        ),
                        SizedBox(width: spacing.xs),
                        Flexible(
                          child: Text(
                            'Solte aqui para mover',
                            style: typography.labelSmall.copyWith(
                              color: dropHintFg,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),

                // Lista de tarefas ou estado vazio
                Expanded(
                  child: tasks.isEmpty
                      ? _buildColumnEmptyState(
                          context: context,
                          isDraggingOver: isDraggingOver,
                          accentColor: color,
                          dropHintFg: dropHintFg,
                        )
                      : ListView.builder(
                          padding: EdgeInsets.all(
                            density.mode == TFDensityMode.dense
                                ? spacing.xs + 2
                                : spacing.sm,
                          ),
                          itemCount: tasks.length,
                          itemBuilder: (context, index) {
                            final task = tasks[index];
                            return _buildTaskCard(
                              context: context,
                              task: task,
                              statusCode: statusCode,
                              color: color,
                            );
                          },
                        ),
                ),

                // Rodapé: Botão para adicionar tarefa nesta coluna (somente quando permitido editar)
                if (widget.canEditTasks)
                  Container(
                    padding: EdgeInsets.all(spacing.sm),
                    decoration: BoxDecoration(
                      color: columnBg,
                      border: Border(
                        top: BorderSide(color: colors.borderSubtle),
                      ),
                    ),
                    child: _KeyboardActivatable(
                      onActivate: () => _triggerCreateTaskForStatus(status),
                      child: TFButton(
                        key: ValueKey('planner_add_task_$statusCode'),
                        label: 'Adicionar tarefa',
                        leadingIcon: TFIcons.add,
                        variant: TFButtonVariant.secondary,
                        size: TFButtonSize.small,
                        fullWidth: true,
                        semanticLabel: 'Adicionar tarefa em $statusDesc',
                        onPressed: () => _triggerCreateTaskForStatus(status),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildColumnEmptyState({
    required BuildContext context,
    required bool isDraggingOver,
    required Color accentColor,
    required Color dropHintFg,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final iconBg = isDraggingOver
        ? accentColor.withValues(alpha: isDark ? 0.24 : 0.14)
        : (isDark ? colors.surfaceSecondary : colors.surface);

    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(spacing.lg),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: spacing.md,
            vertical: spacing.lg,
          ),
          decoration: BoxDecoration(
            color: isDraggingOver
                ? accentColor.withValues(alpha: isDark ? 0.12 : 0.06)
                : Colors.transparent,
            borderRadius: radius.borderSm,
            border: Border.all(
              color: isDraggingOver
                  ? accentColor.withValues(alpha: 0.65)
                  : colors.borderSubtle,
              width: isDraggingOver ? 1.5 : 1.0,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isDraggingOver
                      ? Icons.arrow_downward_rounded
                      : Icons.inbox_outlined,
                  color: isDraggingOver ? dropHintFg : colors.textSecondary,
                  size: 20,
                ),
              ),
              SizedBox(height: spacing.sm),
              Text(
                isDraggingOver ? 'Solte aqui para mover' : 'Nenhuma tarefa',
                style: typography.bodySmall.copyWith(
                  color: isDraggingOver ? dropHintFg : colors.textSecondary,
                  fontWeight: isDraggingOver
                      ? FontWeight.w600
                      : FontWeight.w500,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTaskCard({
    required BuildContext context,
    required Task task,
    required String statusCode,
    required Color color,
  }) {
    final colors = context.tfColors;
    final radius = context.tfRadius;
    final elevation = context.tfElevation;
    final density = context.tfDensity;
    final cardSurface = _resolveCardSurface(context);
    final cardPadding = density.mode == TFDensityMode.dense ? 10.0 : 12.0;

    return _PlannerTaskCard(
      key: ValueKey('${task.id}_$statusCode'),
      task: task,
      statusColor: color,
      cardSurface: cardSurface,
      cardPadding: cardPadding,
      canDrag: widget.canEditTasks,
      onTap: () => widget.onTaskSelected(task),
      onOpenMenu: () => _showTaskMenu(task),
      contentBuilder: (ctx, showMenuAction) => _buildTaskCardContent(
        ctx,
        task,
        color,
        cardSurface: cardSurface,
        showMenuAction: showMenuAction,
      ),
      feedbackBuilder: (ctx) => Material(
        color: Colors.transparent,
        borderRadius: radius.borderSm,
        child: Container(
          width: 280,
          padding: EdgeInsets.all(cardPadding),
          decoration: BoxDecoration(
            color: colors.surfaceElevated,
            borderRadius: radius.borderSm,
            border: Border.all(color: color, width: 2.0),
            boxShadow: elevation.overlay,
          ),
          child: _buildTaskCardContent(
            ctx,
            task,
            color,
            cardSurface: colors.surfaceElevated,
            showMenuAction: false,
          ),
        ),
      ),
    );
  }

  Widget _buildTaskCardContent(
    BuildContext context,
    Task task,
    Color color, {
    required Color cardSurface,
    required bool showMenuAction,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final density = context.tfDensity;
    final brightness = Theme.of(context).brightness;
    final brandHeadingColor = _resolveBrandHeadingColor(context);

    final dateFormat = DateFormat('dd/MM/yyyy');
    final isOverdue =
        task.dataFim.isBefore(DateTime.now()) && task.status != 'CONC';
    final overdueColor = _accessibleAccentOnSurface(
      colors.danger,
      cardSurface,
      brightness,
    );
    final metadataGap = density.mode == TFDensityMode.dense
        ? spacing.xxs + 1
        : spacing.xs;

    final hasPriority = task.prioridade != null && task.prioridade!.isNotEmpty;
    final hasSubtask = task.parentId != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Cabeçalho do card: título + botão acessível de ações
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                task.tarefa,
                style: typography.cardTitle.copyWith(
                  fontWeight: FontWeight.w600,
                  color: brandHeadingColor,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (showMenuAction) ...[
              SizedBox(width: spacing.xs),
              _CompactCardMenuButton(
                key: ValueKey('planner_card_menu_${task.id}'),
                tooltip: 'Ações da tarefa',
                onPressed: () => _showTaskMenu(task),
              ),
            ],
          ],
        ),
        SizedBox(height: spacing.xs + 2),

        // Local
        if (task.locais.isNotEmpty) ...[
          Row(
            children: [
              Icon(
                Icons.location_on_outlined,
                size: 14,
                color: colors.textSecondary,
              ),
              SizedBox(width: spacing.xs),
              Expanded(
                child: Text(
                  task.locais.first,
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          SizedBox(height: metadataGap),
        ],

        // Datas adaptadas à largura local sem truncamento nem redução de escala
        LayoutBuilder(
          builder: (context, constraints) {
            final dateText =
                '${dateFormat.format(task.dataInicio)} - ${dateFormat.format(task.dataFim)}';
            final dateStyle = typography.bodySmall.copyWith(
              color: isOverdue ? overdueColor : colors.textSecondary,
              fontWeight: isOverdue ? FontWeight.w600 : FontWeight.w400,
            );
            const iconSize = 14.0;
            final gap = spacing.xs;
            final availableTextWidth = (constraints.maxWidth - iconSize - gap)
                .clamp(0.0, double.infinity);

            final painter = TextPainter(
              text: TextSpan(text: dateText, style: dateStyle),
              maxLines: 1,
              textDirection: Directionality.of(context),
              textScaler: MediaQuery.textScalerOf(context),
            )..layout(maxWidth: availableTextWidth);

            final wrapsToMultipleLines = painter.didExceedMaxLines;
            final singleLineHeight = painter.height;
            painter.dispose();

            final iconTopOffset = wrapsToMultipleLines
                ? ((singleLineHeight - iconSize) / 2).clamp(0.0, 12.0)
                : 0.0;

            return MergeSemantics(
              child: Row(
                crossAxisAlignment: wrapsToMultipleLines
                    ? CrossAxisAlignment.start
                    : CrossAxisAlignment.center,
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: iconTopOffset),
                    child: Icon(
                      isOverdue ? TFIcons.warning : TFIcons.calendar,
                      size: iconSize,
                      color: isOverdue ? overdueColor : colors.textSecondary,
                    ),
                  ),
                  SizedBox(width: gap),
                  Expanded(
                    child: Text(
                      dateText,
                      style: dateStyle,
                      softWrap: true,
                    ),
                  ),
                ],
              ),
            );
          },
        ),

        // Executores
        if (task.executores.isNotEmpty) ...[
          SizedBox(height: metadataGap),
          Row(
            children: [
              Icon(
                Icons.person_outline_rounded,
                size: 14,
                color: colors.textSecondary,
              ),
              SizedBox(width: spacing.xs),
              Expanded(
                child: Text(
                  task.executores.first,
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],

        // Badges semânticos (Prioridade, Subtarefa)
        if (hasPriority || hasSubtask) ...[
          SizedBox(height: spacing.sm),
          Wrap(
            spacing: spacing.xs,
            runSpacing: spacing.xs,
            children: [
              if (hasPriority)
                TFStatusBadge(
                  label: task.prioridade!,
                  compact: true,
                  icon: Icons.flag_rounded,
                  customColor: _accessibleBadgeColor(
                    _getPriorityColor(task.prioridade!, colors),
                    cardSurface,
                    brightness,
                  ),
                ),
              if (hasSubtask)
                TFStatusBadge(
                  label: 'Subtarefa',
                  compact: true,
                  icon: Icons.subdirectory_arrow_right_rounded,
                  customColor: _accessibleBadgeColor(
                    colors.info,
                    cardSurface,
                    brightness,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  void _showTaskMenu(Task task) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final brightness = Theme.of(context).brightness;
    final dangerColor = _accessibleAccentOnSurface(
      colors.danger,
      colors.surface,
      brightness,
    );

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(radius.lg)),
      ),
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: spacing.md,
            vertical: spacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: EdgeInsets.only(bottom: spacing.sm),
                  decoration: BoxDecoration(
                    color: colors.borderDefault,
                    borderRadius: radius.borderFull,
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.sm,
                  vertical: spacing.xs,
                ),
                child: Text(
                  task.tarefa,
                  style: typography.cardTitle.copyWith(
                    color: _resolveBrandHeadingColor(sheetContext),
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Divider(color: colors.borderSubtle),
              ListTile(
                leading: Icon(Icons.visibility_outlined, color: colors.textSecondary),
                title: Text(
                  'Visualizar',
                  style: typography.bodyLarge.copyWith(color: colors.textPrimary),
                ),
                shape: RoundedRectangleBorder(borderRadius: radius.borderSm),
                onTap: () {
                  Navigator.pop(sheetContext);
                  widget.onTaskSelected(task);
                },
              ),
              if (widget.canEditTasks) ...[
                ListTile(
                  leading: Icon(TFIcons.edit, color: colors.textSecondary),
                  title: Text(
                    'Editar',
                    style: typography.bodyLarge.copyWith(color: colors.textPrimary),
                  ),
                  shape: RoundedRectangleBorder(borderRadius: radius.borderSm),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    widget.onEdit(task);
                  },
                ),
                ListTile(
                  leading: Icon(Icons.copy_outlined, color: colors.textSecondary),
                  title: Text(
                    'Duplicar',
                    style: typography.bodyLarge.copyWith(color: colors.textPrimary),
                  ),
                  shape: RoundedRectangleBorder(borderRadius: radius.borderSm),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    widget.onDuplicate(task);
                  },
                ),
                if (task.isMainTask)
                  ListTile(
                    leading: Icon(Icons.add_task_rounded, color: colors.textSecondary),
                    title: Text(
                      'Criar Subtarefa',
                      style: typography.bodyLarge.copyWith(color: colors.textPrimary),
                    ),
                    shape: RoundedRectangleBorder(borderRadius: radius.borderSm),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      widget.onCreateSubtask(task);
                    },
                  ),
                Divider(color: colors.borderSubtle),
                ListTile(
                  leading: Icon(TFIcons.delete, color: dangerColor),
                  title: Text(
                    'Excluir',
                    style: typography.bodyLarge.copyWith(
                      color: dangerColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  shape: RoundedRectangleBorder(borderRadius: radius.borderSm),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _confirmDelete(task);
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _confirmDelete(Task task) {
    if (!widget.canEditTasks) return;
    TFModalDialog.show<void>(
      context: context,
      title: 'Confirmar Exclusão',
      icon: TFIcons.delete,
      severity: TFDialogSeverity.danger,
      size: TFDialogSize.small,
      content: Text(
        'Tem certeza que deseja excluir a tarefa "${task.tarefa}"?',
      ),
      secondaryAction: Builder(
        builder: (dialogContext) => _KeyboardActivatable(
          onActivate: () => Navigator.of(dialogContext).pop(),
          child: TFButton(
            label: 'Cancelar',
            variant: TFButtonVariant.ghost,
            size: TFButtonSize.small,
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
        ),
      ),
      primaryAction: Builder(
        builder: (dialogContext) => _KeyboardActivatable(
          onActivate: () {
            Navigator.of(dialogContext).pop();
            widget.onDelete(task);
          },
          child: TFButton(
            label: 'Excluir',
            variant: TFButtonVariant.danger,
            size: TFButtonSize.small,
            onPressed: () {
              Navigator.of(dialogContext).pop();
              widget.onDelete(task);
            },
          ),
        ),
      ),
    );
  }

  Color _parseColor(String? colorString) {
    if (colorString == null || colorString.isEmpty) {
      return Colors.grey;
    }

    try {
      // Formato: "#RRGGBB" ou "RRGGBB"
      final hex = colorString.replaceAll('#', '');
      if (hex.length == 6) {
        return Color(int.parse('FF$hex', radix: 16));
      }
    } catch (e) {
      debugPrint('⚠️ Erro ao parsear cor: $colorString - $e');
    }

    return Colors.grey;
  }

  Color _getPriorityColor(String prioridade, TFSemanticColors colors) {
    switch (prioridade.toUpperCase()) {
      case 'ALTA':
        return colors.danger;
      case 'MEDIA':
      case 'MÉDIA':
        return colors.warning;
      case 'BAIXA':
        return colors.success;
      default:
        return colors.textSecondary;
    }
  }
}

/// Wrapper interno para ativação por teclado (Enter / Space) em botões TFDS
/// que usam [FocusableActionDetector] sem mapa explícito de [ActivateIntent].
class _KeyboardActivatable extends StatelessWidget {
  final VoidCallback? onActivate;
  final Widget child;

  const _KeyboardActivatable({
    required this.onActivate,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (onActivate == null) return child;
    return Actions(
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            onActivate!();
            return null;
          },
        ),
        ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
          onInvoke: (_) {
            onActivate!();
            return null;
          },
        ),
      },
      child: child,
    );
  }
}

/// Botão compacto de menu no card com foco visível e suporte a teclado.
class _CompactCardMenuButton extends StatefulWidget {
  final String tooltip;
  final VoidCallback onPressed;

  const _CompactCardMenuButton({
    super.key,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  State<_CompactCardMenuButton> createState() => _CompactCardMenuButtonState();
}

class _CompactCardMenuButtonState extends State<_CompactCardMenuButton> {
  bool _isHovered = false;
  bool _isFocused = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final radius = context.tfRadius;

    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: Semantics(
        button: true,
        label: widget.tooltip,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onPressed,
            onHover: (hovered) => setState(() => _isHovered = hovered),
            onFocusChange: (focused) => setState(() => _isFocused = focused),
            borderRadius: radius.borderXs,
            child: AnimatedContainer(
              duration: context.tfMotion.fast,
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: _isHovered ? colors.hover : Colors.transparent,
                borderRadius: radius.borderXs,
                border: _isFocused
                    ? Border.all(color: colors.borderFocus, width: 1.5)
                    : null,
                boxShadow: _isFocused
                    ? [
                        BoxShadow(
                          color: colors.focus,
                          blurRadius: 0,
                          spreadRadius: 1.5,
                        ),
                      ]
                    : null,
              ),
              child: Icon(
                TFIcons.moreHorizontal,
                size: 16,
                color: _isHovered || _isFocused
                    ? colors.textPrimary
                    : colors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Card interativo do Kanban com suporte a drag-and-drop (quando permitido),
/// hover e foco visível por teclado.
class _PlannerTaskCard extends StatefulWidget {
  final Task task;
  final Color statusColor;
  final Color cardSurface;
  final double cardPadding;
  final bool canDrag;
  final VoidCallback onTap;
  final VoidCallback onOpenMenu;
  final Widget Function(BuildContext context, bool showMenuAction) contentBuilder;
  final Widget Function(BuildContext context) feedbackBuilder;

  const _PlannerTaskCard({
    super.key,
    required this.task,
    required this.statusColor,
    required this.cardSurface,
    required this.cardPadding,
    required this.canDrag,
    required this.onTap,
    required this.onOpenMenu,
    required this.contentBuilder,
    required this.feedbackBuilder,
  });

  @override
  State<_PlannerTaskCard> createState() => _PlannerTaskCardState();
}

class _PlannerTaskCardState extends State<_PlannerTaskCard> {
  bool _isHovered = false;
  bool _isFocused = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final radius = context.tfRadius;
    final borders = context.tfBorders;
    final elevation = context.tfElevation;
    final motion = context.tfMotion;
    final isOverdue =
        widget.task.dataFim.isBefore(DateTime.now()) &&
        widget.task.status != 'CONC';

    final Color borderColor;
    final double borderWidth;
    if (_isFocused) {
      borderColor = colors.borderFocus;
      borderWidth = borders.widthFocus;
    } else if (isOverdue) {
      borderColor = colors.danger;
      borderWidth = borders.widthDefault;
    } else if (_isHovered) {
      borderColor = colors.borderStrong;
      borderWidth = borders.widthSubtle;
    } else {
      borderColor = colors.borderSubtle;
      borderWidth = borders.widthSubtle;
    }

    final List<BoxShadow> boxShadow = _isFocused
        ? [
            BoxShadow(
              color: colors.focus,
              blurRadius: 0,
              spreadRadius: 2,
            ),
          ]
        : (_isHovered ? elevation.raised : elevation.flat);

    final cardContainer = AnimatedContainer(
      duration: motion.fast,
      curve: motion.standardCurve,
      margin: EdgeInsets.only(bottom: spacing.sm),
      decoration: BoxDecoration(
        color: widget.cardSurface,
        borderRadius: radius.borderSm,
        border: Border.all(color: borderColor, width: borderWidth),
        boxShadow: boxShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 3),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.onTap,
                onLongPress: widget.onOpenMenu,
                onHover: (hovered) => setState(() => _isHovered = hovered),
                onFocusChange: (focused) =>
                    setState(() => _isFocused = focused),
                hoverColor: colors.hover,
                focusColor: colors.focus.withValues(alpha: 0.14),
                child: Padding(
                  padding: EdgeInsets.all(widget.cardPadding),
                  child: widget.contentBuilder(context, true),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 3,
            child: IgnorePointer(
              child: Container(
                color: isOverdue ? colors.danger : widget.statusColor,
              ),
            ),
          ),
        ],
      ),
    );

    if (!widget.canDrag) {
      return cardContainer;
    }

    return Draggable<Task>(
      data: widget.task,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: widget.feedbackBuilder(context),
      childWhenDragging: Opacity(
        opacity: 0.35,
        child: Container(
          margin: EdgeInsets.only(bottom: spacing.sm),
          padding: EdgeInsets.all(widget.cardPadding),
          decoration: BoxDecoration(
            color: widget.cardSurface,
            borderRadius: radius.borderSm,
            border: Border.all(
              color: widget.statusColor.withValues(alpha: 0.55),
              width: borders.widthDefault,
            ),
          ),
          child: widget.contentBuilder(context, false),
        ),
      ),
      onDragStarted: () {
        debugPrint('🚀 Iniciando drag da tarefa: ${widget.task.tarefa}');
      },
      onDragEnd: (details) {
        debugPrint('🏁 Drag finalizado: ${widget.task.tarefa}');
        if (details.wasAccepted) {
          debugPrint('✅ Tarefa foi aceita em uma nova coluna');
        } else {
          debugPrint('❌ Tarefa não foi aceita');
        }
      },
      child: cardContainer,
    );
  }
}

double _contrastRatio(Color foreground, Color background) {
  final l1 = foreground.computeLuminance();
  final l2 = background.computeLuminance();
  final lighter = l1 > l2 ? l1 : l2;
  final darker = l1 > l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}

Color _accessibleAccentOnSurface(
  Color accent,
  Color background,
  Brightness brightness, {
  double minContrast = 4.5,
}) {
  if (_contrastRatio(accent, background) >= minContrast) {
    return accent;
  }
  final hsl = HSLColor.fromColor(accent);
  final darken = brightness == Brightness.light;
  for (int step = 1; step <= 18; step++) {
    final nextLightness = darken
        ? (hsl.lightness - step * 0.045).clamp(0.08, 0.92)
        : (hsl.lightness + step * 0.045).clamp(0.08, 0.92);
    final candidate = hsl.withLightness(nextLightness).toColor();
    if (_contrastRatio(candidate, background) >= minContrast) {
      return candidate;
    }
  }
  return darken ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
}

Color _accessibleBadgeColor(
  Color baseColor,
  Color cardSurface,
  Brightness brightness, {
  double minContrast = 4.5,
}) {
  Color blendedBg(Color fg) =>
      Color.alphaBlend(fg.withValues(alpha: 0.15), cardSurface);

  if (_contrastRatio(baseColor, blendedBg(baseColor)) >= minContrast) {
    return baseColor;
  }
  final hsl = HSLColor.fromColor(baseColor);
  final darken = brightness == Brightness.light;
  for (int step = 1; step <= 18; step++) {
    final nextLightness = darken
        ? (hsl.lightness - step * 0.045).clamp(0.08, 0.92)
        : (hsl.lightness + step * 0.045).clamp(0.08, 0.92);
    final candidate = hsl.withLightness(nextLightness).toColor();
    if (_contrastRatio(candidate, blendedBg(candidate)) >= minContrast) {
      return candidate;
    }
  }
  return darken ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
}
