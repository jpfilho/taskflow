import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import 'common/sap_table_style.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../utils/clipboard_helper.dart';
import '../models/task.dart';
import '../models/grupo_chat.dart';
import '../services/task_service.dart';
import '../services/anexo_service.dart';
import '../services/chat_service.dart';
import '../services/divisao_service.dart';
import '../services/nota_sap_service.dart';
import '../services/ordem_service.dart';
import '../services/at_service.dart';
import '../services/si_service.dart';
import '../models/nota_sap.dart';
import '../models/ordem.dart';
import '../models/at.dart';
import '../models/si.dart';
import 'chat_view.dart';
import '../utils/responsive.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'notas_sap_vinculadas_dialog.dart';

late final ThemeData _claroReferenceTheme = TaskFlowTheme.light();
late final ThemeData _axiaReferenceTheme = TaskFlowTheme.axia();

double _effectiveTextScale(BuildContext context) {
  final scale = MediaQuery.textScalerOf(context).scale(1.0);
  return scale > 0 ? scale : 1.0;
}

bool _isClaroTheme(BuildContext context) {
  final theme = Theme.of(context);
  if (theme.brightness != Brightness.light) return false;
  final claroDiffersFromAxia =
      _claroReferenceTheme.colorScheme != _axiaReferenceTheme.colorScheme ||
      _claroReferenceTheme.scaffoldBackgroundColor !=
          _axiaReferenceTheme.scaffoldBackgroundColor;
  if (claroDiffersFromAxia &&
      theme.colorScheme == _axiaReferenceTheme.colorScheme &&
      theme.scaffoldBackgroundColor ==
          _axiaReferenceTheme.scaffoldBackgroundColor) {
    return false;
  }
  return true;
}

bool _isClaroCompactLayout(BuildContext context, {double? maxWidth}) {
  if (!_isClaroTheme(context)) return false;
  final width = maxWidth ?? MediaQuery.of(context).size.width;
  final textScale = _effectiveTextScale(context);
  return width < 600 || (width / textScale) < 460;
}

class MaintenanceCalendarView extends StatefulWidget {
  final TaskService taskService;
  final List<Task>? filteredTasks; // Tarefas já filtradas (opcional)
  final DateTimeRange? periodoProgramacao;
  final bool isLoading;
  final VoidCallback? onRetryPeriod;
  final Function(Task)? onEdit;
  final Function(Task)? onDelete;
  final Function(Task)? onDuplicate;
  final Function(Task)? onCreateSubtask;
  final AnexoService? anexoService;
  final Widget? Function(BuildContext context, String imageUrl)? imageBuilder;
  final ImageProvider? Function(String imageUrl)? imageProviderBuilder;

  const MaintenanceCalendarView({
    super.key,
    required this.taskService,
    this.filteredTasks,
    this.periodoProgramacao,
    this.isLoading = false,
    this.onRetryPeriod,
    this.onEdit,
    this.onDelete,
    this.onDuplicate,
    this.onCreateSubtask,
    this.anexoService,
    this.imageBuilder,
    this.imageProviderBuilder,
  });

  @override
  State<MaintenanceCalendarView> createState() => _MaintenanceCalendarViewState();
}

class _MaintenanceCalendarViewState extends State<MaintenanceCalendarView> {
  static const List<String> _monthNames = [
    'Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho',
    'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro',
  ];

  late DateTime _currentMonth = _mesInicial;

  DateTime get _mesInicial => DateUtils.addMonthsToMonthDate(
    widget.periodoProgramacao?.start ?? DateTime.now(),
    0,
  );

  @override
  void didUpdateWidget(covariant MaintenanceCalendarView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.periodoProgramacao != widget.periodoProgramacao) {
      _currentMonth = _mesInicial;
    }
  }
  
  // Serviços do SAP (inicialização sob demanda preserva produção e evita dependência de backend em testes)
  late final NotaSAPService _notaSAPService = NotaSAPService();
  late final OrdemService _ordemService = OrdemService();
  late final ATService _atService = ATService();
  late final SIService _siService = SIService();

  // Mapas para armazenar contagens do SAP por tarefa
  final Map<String, int> _notasSAPCount = {};
  final Map<String, int> _ordensCount = {};
  final Map<String, int> _atsCount = {};
  final Map<String, int> _sisCount = {};

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);

    // Se filteredTasks foi fornecido, usar diretamente; caso contrário, buscar do TaskService
    final filteredTasks = widget.filteredTasks;
    if (filteredTasks != null) {
      final Widget content;
      if (widget.isLoading) {
        content = const Center(
          child: CircularProgressIndicator(semanticsLabel: 'Carregando atividades do período'),
        );
      } else if (widget.onRetryPeriod != null) {
        content = Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Não foi possível carregar as atividades do período.',
                  textAlign: TextAlign.center,
                ),
                TextButton(
                  onPressed: widget.onRetryPeriod,
                  child: const Text('Tentar novamente'),
                ),
              ],
            ),
          ),
        );
      } else {
        content = _buildCalendar(_getTasksForMonth(filteredTasks), isMobile);
      }
      return _buildLayout(isMobile, content);
    }

    return FutureBuilder<List<Task>>(
      future: widget.taskService.getAllTasks(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Erro: ${snapshot.error}'));
        }
        final allTasks = snapshot.data ?? [];
        final tasks = _getTasksForMonth(allTasks);

        return _buildLayout(isMobile, _buildCalendar(tasks, isMobile));
      },
    );
  }

  Widget _buildLayout(bool isMobile, Widget content) {
    final aviso = _buildAvisoDoPeriodo();
    return ColoredBox(
      color: context.tfColors.background,
      child: Column(
        children: [
          _buildMonthNavigator(isMobile),
          if (aviso != null) aviso,
          Expanded(child: content),
        ],
      ),
    );
  }

  Widget? _buildAvisoDoPeriodo() {
    final periodo = widget.periodoProgramacao;
    if (periodo == null) return null;
    final inicio = DateUtils.dateOnly(periodo.start);
    final fim = DateUtils.dateOnly(periodo.end);
    final ultimoDia = DateTime(_currentMonth.year, _currentMonth.month + 1, 0);
    final fora = _currentMonth.isAfter(fim) || ultimoDia.isBefore(inicio);
    if (!fora && !inicio.isAfter(_currentMonth) && !fim.isBefore(ultimoDia)) {
      return null;
    }

    final colors = context.tfColors;
    return ColoredBox(
      color: colors.surfaceSecondary,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                fora
                    ? 'Este mês está fora do período da Programação.'
                    : 'O período da Programação cobre parte deste mês.',
                style: context.tfTypography.bodySmall.copyWith(color: colors.textSecondary),
              ),
            ),
            if (fora)
              TextButton(
                onPressed: () => setState(() => _currentMonth = _mesInicial),
                child: const Text('Voltar ao período'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthNavigator(bool isMobile) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    const monthNames = _monthNames;

    if (_isClaroCompactLayout(context)) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border(
            bottom: BorderSide(color: SapTableStyle.enabledBorderColor(context)),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Mês anterior',
                  padding: const EdgeInsets.all(6),
                  constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: Icon(Icons.chevron_left, color: colors.textPrimary),
                  onPressed: () {
                    setState(() {
                      _currentMonth =
                          DateTime(_currentMonth.year, _currentMonth.month - 1);
                    });
                  },
                ),
                Expanded(
                  child: Text(
                    '${monthNames[_currentMonth.month - 1]} ${_currentMonth.year}',
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: typography.sectionTitle.copyWith(
                      fontSize: 15,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Próximo mês',
                  padding: const EdgeInsets.all(6),
                  constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: Icon(Icons.chevron_right, color: colors.textPrimary),
                  onPressed: () {
                    setState(() {
                      _currentMonth =
                          DateTime(_currentMonth.year, _currentMonth.month + 1);
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                'Atividades posicionadas pelos períodos programados',
                textAlign: TextAlign.center,
                softWrap: true,
                style: typography.micro.copyWith(
                  fontSize: 10.5,
                  height: 1.15,
                  color: colors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 10 : 14,
        vertical: isMobile ? 8 : 10,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          bottom: BorderSide(color: SapTableStyle.enabledBorderColor(context)),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            tooltip: 'Mês anterior',
            icon: Icon(Icons.chevron_left, color: colors.textPrimary),
            onPressed: () {
              setState(() {
                _currentMonth =
                    DateTime(_currentMonth.year, _currentMonth.month - 1);
              });
            },
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${monthNames[_currentMonth.month - 1]} ${_currentMonth.year}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: typography.sectionTitle.copyWith(
                    fontSize: isMobile ? 15 : 18,
                    fontWeight: FontWeight.w800,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Atividades posicionadas pelos períodos programados',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: typography.micro.copyWith(
                    fontSize: 11,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Próximo mês',
            icon: Icon(Icons.chevron_right, color: colors.textPrimary),
            onPressed: () {
              setState(() {
                _currentMonth =
                    DateTime(_currentMonth.year, _currentMonth.month + 1);
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCalendar(Map<int, List<Task>> tasks, bool isMobile) {
    final firstDay = DateTime(_currentMonth.year, _currentMonth.month, 1);
    final lastDay = DateTime(_currentMonth.year, _currentMonth.month + 1, 0);
    final daysInMonth = lastDay.day;
    final startWeekday = firstDay.weekday;
    final isClaroCompact = _isClaroCompactLayout(context);
    final spacing = isClaroCompact ? 4.0 : 6.0;

    return Padding(
      padding: isClaroCompact
          ? const EdgeInsets.all(6)
          : EdgeInsets.all(isMobile ? 8 : 12),
      child: Column(
        children: [
          _buildWeekdayHeaders(isMobile, isClaroCompact: isClaroCompact),
          SizedBox(height: spacing),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final startWeekdayAdjusted = startWeekday % 7;
                final totalCells = daysInMonth + startWeekdayAdjusted;
                final weeksNeeded = (totalCells / 7).ceil();
                final cellSpacing = isMobile ? 3.0 : 4.0;
                final totalVSpacing = (weeksNeeded - 1) * cellSpacing;
                final totalHSpacing = 6 * cellSpacing;
                final cellHeight =
                    ((constraints.maxHeight - totalVSpacing) / weeksNeeded)
                        .clamp(1.0, double.infinity);
                final cellWidth =
                    ((constraints.maxWidth - totalHSpacing) / 7)
                        .clamp(1.0, double.infinity);

                return _buildCalendarGrid(
                  tasks,
                  daysInMonth,
                  startWeekday,
                  isMobile,
                  cellWidth: cellWidth,
                  cellHeight: cellHeight,
                  cellSpacing: cellSpacing,
                  isClaroCompact: isClaroCompact,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeekdayHeaders(bool isMobile, {bool isClaroCompact = false}) {
    final colors = context.tfColors;
    const weekdays = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];
    if (isClaroCompact) {
      return Row(
        children: weekdays.map((day) {
          return Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    day,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      );
    }
    return Row(
      children: weekdays.map((day) {
        return Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                day,
                style: TextStyle(
                  fontSize: isMobile ? 11 : 12,
                  fontWeight: FontWeight.w700,
                  color: colors.textSecondary,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCalendarGrid(
    Map<int, List<Task>> tasks,
    int daysInMonth,
    int startWeekday,
    bool isMobile, {
    required double cellWidth,
    required double cellHeight,
    required double cellSpacing,
    bool isClaroCompact = false,
  }) {
    final startWeekdayAdjusted = startWeekday % 7;
    final totalCells = daysInMonth + startWeekdayAdjusted;
    final weeksNeeded = (totalCells / 7).ceil();
    final itemCount = weeksNeeded * 7;
    final now = DateTime.now();

    return GridView.builder(
      shrinkWrap: false,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisSpacing: cellSpacing,
        crossAxisSpacing: cellSpacing,
        childAspectRatio: cellWidth / cellHeight,
      ),
      itemCount: itemCount,
      itemBuilder: (context, index) {
        if (index < startWeekdayAdjusted) {
          return const SizedBox.shrink();
        }
        final day = index - startWeekdayAdjusted + 1;
        if (day > daysInMonth) {
          return const SizedBox.shrink();
        }

        final dayTasks = tasks[day] ?? [];
        final isToday = day == now.day &&
            _currentMonth.month == now.month &&
            _currentMonth.year == now.year;

        return _buildDayCell(
          day,
          dayTasks,
          isToday,
          isMobile,
          cellWidth: cellWidth,
          cellHeight: cellHeight,
          isClaroCompact: isClaroCompact,
        );
      },
    );
  }

  String _buildDayCellSemanticsLabel(
    int day,
    List<Task> tasks, {
    required bool isToday,
  }) {
    final monthName = _monthNames[_currentMonth.month - 1];
    final dateLabel = '$day de $monthName de ${_currentMonth.year}';
    final prefix = isToday ? 'Hoje, $dateLabel' : dateLabel;

    if (tasks.isEmpty) {
      return '$prefix, sem atividades';
    }

    final totalLabel = tasks.length == 1
        ? '1 atividade'
        : '${tasks.length} atividades';
    final visibleNames = tasks
        .take(3)
        .map((t) => t.tarefa.trim())
        .where((name) => name.isNotEmpty)
        .toList();
    final hiddenCount = tasks.length - 3;

    if (visibleNames.isEmpty) {
      return '$prefix, $totalLabel';
    }

    final namesText = visibleNames.join(', ');
    if (hiddenCount > 0) {
      final moreLabel = hiddenCount == 1
          ? 'mais 1 atividade'
          : 'mais $hiddenCount atividades';
      return '$prefix, $totalLabel: $namesText e $moreLabel';
    }
    return '$prefix, $totalLabel: $namesText';
  }

  Widget _buildDayCell(
    int day,
    List<Task> tasks,
    bool isToday,
    bool isMobile, {
    required double cellWidth,
    required double cellHeight,
    bool isClaroCompact = false,
  }) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final todayAccent = isDark ? colors.info : colors.primary;
    final cellBg = isToday
        ? todayAccent.withValues(alpha: isDark ? 0.14 : 0.08)
        : colors.surface;
    final borderColor =
        isToday ? todayAccent : SapTableStyle.enabledBorderColor(context);
    final textScale = _effectiveTextScale(context);
    final useCompactDayBars = isClaroCompact &&
        (cellWidth / textScale < 46 || cellHeight / textScale < 75);
    final cellSemanticLabel = _buildDayCellSemanticsLabel(
      day,
      tasks,
      isToday: isToday,
    );

    return Material(
      color: cellBg,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: tasks.isEmpty
            ? null
            : () {
                final selectedDate =
                    DateTime(_currentMonth.year, _currentMonth.month, day);
                _showDayTasks(day, tasks, selectedDate: selectedDate);
              },
        child: Semantics(
          button: tasks.isNotEmpty,
          label: cellSemanticLabel,
          excludeSemantics: true,
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(
                color: borderColor,
                width: isToday ? 1.8 : 1.0,
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            padding: useCompactDayBars
                ? const EdgeInsets.symmetric(horizontal: 2, vertical: 2)
                : const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                if (useCompactDayBars)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isToday ? 4 : 0,
                        vertical: isToday ? 1 : 0,
                      ),
                      decoration: isToday
                          ? BoxDecoration(
                              color: colors.primary,
                              borderRadius: BorderRadius.circular(999),
                            )
                          : null,
                      child: Text(
                        day.toString(),
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.05,
                          fontWeight: isToday ? FontWeight.w700 : FontWeight.w600,
                          color: isToday
                              ? colors.primaryForeground
                              : colors.textPrimary,
                        ),
                      ),
                    ),
                  )
                else
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: isToday ? 6 : 0,
                      vertical: isToday ? 1 : 0,
                    ),
                    decoration: isToday
                        ? BoxDecoration(
                            color: isDark
                                ? TFPrimitiveColors.blue600
                                : colors.primary,
                            borderRadius: BorderRadius.circular(999),
                          )
                        : null,
                    child: Text(
                      day.toString(),
                      style: TextStyle(
                        fontSize: isMobile ? 11.5 : 13,
                        fontWeight: isToday ? FontWeight.w700 : FontWeight.w600,
                        color: isToday
                            ? colors.primaryForeground
                            : colors.textPrimary,
                      ),
                    ),
                  ),
                const SizedBox(height: 2),
                if (tasks.isNotEmpty)
                  useCompactDayBars
                      ? Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: tasks.take(3).map((task) {
                              final statusCol = _getStatusColor(task.status);
                              return Flexible(
                                child: Semantics(
                                  label: task.tarefa,
                                  child: Container(
                                    height: 5,
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 1,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: statusCol.withValues(alpha: 0.8),
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        )
                      : Expanded(
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: tasks.take(3).map((task) {
                                final statusCol = _getStatusColor(task.status);
                                return Container(
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 1,
                                    vertical: 1.5,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: statusCol.withValues(
                                      alpha: isDark ? 0.22 : 0.14,
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                      color: statusCol.withValues(
                                        alpha: isDark ? 0.6 : 0.45,
                                      ),
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Text(
                                    task.tarefa,
                                    style: TextStyle(
                                      fontSize: isMobile ? 8 : 9.5,
                                      color: colors.textPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                if (tasks.length > 3)
                  useCompactDayBars
                      ? Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 0.5,
                              ),
                              decoration: BoxDecoration(
                                color: todayAccent.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '+${tasks.length - 3}',
                                maxLines: 1,
                                softWrap: false,
                                style: TextStyle(
                                  fontSize: 8.5,
                                  height: 1.05,
                                  color: todayAccent,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Text(
                            '+${tasks.length - 3}',
                            style: TextStyle(
                              fontSize: isMobile ? 8.5 : 9.5,
                              color: todayAccent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showDayTasks(int day, List<Task> tasks, {DateTime? selectedDate}) {
    final date = selectedDate ?? DateTime(_currentMonth.year, _currentMonth.month, day);
    final isMobile = MediaQuery.of(context).size.width < 600;
    final isClaroCompact = _isClaroCompactLayout(context);

    showDialog(
      context: context,
      builder: (dialogContext) {
        final colors = dialogContext.tfColors;
        final isDark = Theme.of(dialogContext).brightness == Brightness.dark;
        return Dialog(
          backgroundColor: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: isDark
                ? BorderSide(color: SapTableStyle.enabledBorderColor(dialogContext))
                : BorderSide.none,
          ),
          insetPadding: EdgeInsets.symmetric(
            horizontal: isClaroCompact ? 10 : (isMobile ? 12 : 24),
            vertical: isClaroCompact ? 12 : (isMobile ? 16 : 24),
          ),
          clipBehavior: Clip.antiAlias,
          child: Container(
            width: isMobile ? double.infinity : 780,
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(dialogContext).size.height *
                  (isClaroCompact ? 0.90 : 0.85),
            ),
            child: _DayTasksModal(
            day: day,
            selectedDate: date,
            tasks: tasks,
            buildTaskCard: (task, {imagens, onEdit, onDelete, onDuplicate, onCreateSubtask, imagePageControllers, currentImageIndex}) {
              return _buildTaskCard(
                task,
                selectedDate: date,
                imagens: imagens,
                onEdit: onEdit,
                onDelete: onDelete,
                onDuplicate: onDuplicate,
                onCreateSubtask: onCreateSubtask,
                imagePageControllers: imagePageControllers,
                currentImageIndex: currentImageIndex,
              );
            },
            getStatusColor: _getStatusColor,
            onEdit: widget.onEdit,
            onDelete: widget.onDelete,
            onDuplicate: widget.onDuplicate,
            onCreateSubtask: widget.onCreateSubtask,
            anexoService: widget.anexoService,
          ),
        ),
      );
      },
    );
  }

  Widget _buildTaskCard(
    Task task, {
    DateTime? selectedDate,
    List<String>? imagens,
    Function(Task)? onEdit,
    Function(Task)? onDelete,
    Function(Task)? onDuplicate,
    Function(Task)? onCreateSubtask,
    Map<String, PageController>? imagePageControllers,
    Map<String, int>? currentImageIndex,
  }) {
    final statusColor = _getStatusColor(task.status);
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = SapTableStyle.enabledBorderColor(context);
    final cardSurface = isDark ? colors.surfaceElevated : colors.surface;
    final statusBadgeText = _getStatusBadgeTextColor(task.status, isDark: isDark);
    final subtaskColor =
        isDark ? const Color(0xFFC084FC) : const Color(0xFF7E22CE);
    final obsBg = isDark ? const Color(0xFF2D2208) : const Color(0xFFFFFBEB);
    final obsBorder =
        isDark ? const Color(0xFF92400E) : const Color(0xFFFDE68A);
    final obsAccent =
        isDark ? const Color(0xFFFCD34D) : const Color(0xFFD97706);
    final obsLabelColor =
        isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E);
    final obsBodyColor = isDark ? colors.textPrimary : const Color(0xFF451A03);

    return LayoutBuilder(
      builder: (cardContext, cardConstraints) {
        final isClaroCompact = _isClaroCompactLayout(
          cardContext,
          maxWidth: cardConstraints.maxWidth,
        );
        final textScale = _effectiveTextScale(cardContext);
        final moveActionsToBadges =
            isClaroCompact && (cardConstraints.maxWidth / textScale) < 260;
        final hasTaskActions = onEdit != null ||
            onDelete != null ||
            onDuplicate != null ||
            onCreateSubtask != null;

        final chatButton = IconButton(
          icon: Icon(
            Icons.chat_bubble_outline_rounded,
            size: 20,
            color: isDark ? const Color(0xFF60A5FA) : colors.primary,
          ),
          padding: const EdgeInsets.all(6),
          constraints: const BoxConstraints(),
          style: moveActionsToBadges
              ? IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                )
              : null,
          onPressed: () => _abrirChatTarefa(task),
          tooltip: 'Abrir chat da tarefa',
        );

        final actionsMenu = hasTaskActions
            ? PopupMenuButton<String>(
                icon: Icon(Icons.more_vert_rounded, size: 20, color: colors.textSecondary),
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints(),
                onSelected: (value) {
                  switch (value) {
                    case 'edit':
                      onEdit?.call(task);
                      break;
                    case 'delete':
                      onDelete?.call(task);
                      break;
                    case 'duplicate':
                      onDuplicate?.call(task);
                      break;
                    case 'subtask':
                      onCreateSubtask?.call(task);
                      break;
                  }
                },
                itemBuilder: (context) => [
                  if (onEdit != null)
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit, size: 18, color: Colors.blue),
                          SizedBox(width: 8),
                          Text('Editar'),
                        ],
                      ),
                    ),
                  if (onDuplicate != null)
                    const PopupMenuItem(
                      value: 'duplicate',
                      child: Row(
                        children: [
                          Icon(Icons.copy, size: 18, color: Colors.orange),
                          SizedBox(width: 8),
                          Text('Duplicar'),
                        ],
                      ),
                    ),
                  if (onCreateSubtask != null && task.isMainTask)
                    const PopupMenuItem(
                      value: 'subtask',
                      child: Row(
                        children: [
                          Icon(Icons.add_task, size: 18, color: Colors.green),
                          SizedBox(width: 8),
                          Text('Inserir Subtarefa'),
                        ],
                      ),
                    ),
                  if (onDelete != null)
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete, size: 18, color: Colors.red),
                          SizedBox(width: 8),
                          Text('Excluir'),
                        ],
                      ),
                    ),
                ],
              )
            : null;

        return Container(
          padding: EdgeInsets.all(isClaroCompact ? 12 : 16),
          decoration: BoxDecoration(
            color: cardSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: borderColor,
              width: 1,
            ),
            boxShadow: isDark
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header: Barra de status lateral, título, badges e ações
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 4,
                    height: 48,
                    decoration: BoxDecoration(
                      color: statusColor,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  SizedBox(width: isClaroCompact ? 10 : 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.tarefa,
                          style: typography.cardTitle.copyWith(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: colors.textPrimary,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (task.tipo.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: colors.surfaceSecondary,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: borderColor),
                                ),
                                child: Text(
                                  task.tipo,
                                  style: typography.labelSmall.copyWith(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: statusColor.withOpacity(isDark ? 0.20 : 0.12),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: statusBadgeText.withOpacity(isDark ? 0.55 : 0.45),
                                ),
                              ),
                              child: Text(
                                task.status,
                                style: typography.labelSmall.copyWith(
                                  color: statusBadgeText,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                            if (!task.isMainTask)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: subtaskColor.withOpacity(isDark ? 0.18 : 0.10),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: subtaskColor.withOpacity(0.40)),
                                ),
                                child: Text(
                                  'Subtarefa',
                                  style: typography.labelSmall.copyWith(
                                    color: subtaskColor,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                            if (moveActionsToBadges) chatButton,
                            if (moveActionsToBadges && actionsMenu != null)
                              actionsMenu,
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (!moveActionsToBadges) ...[
                    const SizedBox(width: 8),
                    // Botão de chat
                    chatButton,
                    if (actionsMenu != null) actionsMenu,
                  ],
                ],
              ),

              // Mini Gantt / Linha do Tempo da Programação
              _buildMiniGanttTimeline(
                task,
                selectedDate,
                isClaroCompact: isClaroCompact,
              ),

              const SizedBox(height: 14),

              // Seção de Recursos e Localização em Chips
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (task.locais.isNotEmpty)
                    _buildResourceChip(
                      icon: Icons.location_on_outlined,
                      label: 'Local',
                      value: task.locais.join(', '),
                      color: isDark ? const Color(0xFF94A3B8) : Colors.blueGrey,
                    ),
                  if (task.equipes.isNotEmpty)
                    _buildResourceChip(
                      icon: Icons.groups_outlined,
                      label: 'Equipe',
                      value: task.equipes.join(', '),
                      color: isDark ? const Color(0xFF818CF8) : Colors.indigo,
                    ),
                  if (task.executores.isNotEmpty)
                    _buildResourceChip(
                      icon: Icons.person_outline,
                      label: 'Executores',
                      value: task.executores.join(', '),
                      color: isDark ? const Color(0xFF2DD4BF) : Colors.teal,
                    )
                  else if (task.executor.isNotEmpty)
                    _buildResourceChip(
                      icon: Icons.person_outline,
                      label: 'Executor',
                      value: task.executor,
                      color: isDark ? const Color(0xFF2DD4BF) : Colors.teal,
                    ),
                  if (task.frota.isNotEmpty)
                    _buildResourceChip(
                      icon: Icons.directions_car_outlined,
                      label: 'Frota',
                      value: task.frota,
                      color: isDark ? const Color(0xFFFBBF24) : Colors.amber[900],
                    ),
                  if (task.coordenador.isNotEmpty)
                    _buildResourceChip(
                      icon: Icons.badge_outlined,
                      label: 'Coord.',
                      value: task.coordenador,
                      color: isDark ? const Color(0xFFC084FC) : Colors.purple,
                    ),
                  if (task.regional.isNotEmpty || task.divisao.isNotEmpty)
                    _buildResourceChip(
                      icon: Icons.domain_outlined,
                      label: 'Regional/Divisão',
                      value: [task.regional, task.divisao].where((s) => s.isNotEmpty).join(' • '),
                      color: isDark ? colors.textSecondary : Colors.grey[700],
                    ),
                ],
              ),

              // Carrossel de anexos (imagens)
              if (imagens != null && imagens.isNotEmpty) ...[
                const SizedBox(height: 12),
                StatefulBuilder(
                  builder: (context, setCarouselState) {
                    final controller = imagePageControllers?[task.id];
                    final currentIdx = currentImageIndex?[task.id] ?? 0;
                    return _buildImageCarousel(
                      task,
                      imagens,
                      controller: controller,
                      currentIndex: currentIdx,
                      onPageChanged: (index) {
                        if (currentImageIndex != null) {
                          currentImageIndex[task.id] = index;
                        }
                        setCarouselState(() {});
                      },
                    );
                  },
                ),
              ],

              // Observações
              if (task.observacoes != null && task.observacoes!.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: obsBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: obsBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.sticky_note_2_outlined, size: 14, color: obsAccent),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Observações:',
                              style: typography.labelSmall.copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: obsLabelColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        task.observacoes!.trim(),
                        style: typography.bodySmall.copyWith(
                          fontSize: 12,
                          color: obsBodyColor,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Informações SAP
              const SizedBox(height: 12),
              _buildSAPActionButton(task),
            ],
          ),
        );
      },
    );
  }

  Widget _buildResourceChip({
    required IconData icon,
    required String label,
    required String value,
    Color? color,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final chipColor = color ?? (isDark ? colors.textSecondary : Colors.grey[700]!);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: chipColor.withOpacity(isDark ? 0.14 : 0.06),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: chipColor.withOpacity(isDark ? 0.35 : 0.25),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: chipColor),
          const SizedBox(width: 6),
          Flexible(
            child: Text.rich(
              TextSpan(
                style: typography.bodySmall.copyWith(
                  fontSize: 12,
                  color: colors.textPrimary,
                ),
                children: [
                  TextSpan(
                    text: '$label: ',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextSpan(text: value),
                ],
              ),
              softWrap: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniGanttTimeline(
    Task task,
    DateTime? selectedDate, {
    bool isClaroCompact = false,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = SapTableStyle.enabledBorderColor(context);
    final selectedAccent = isDark ? const Color(0xFF60A5FA) : const Color(0xFF1976D2);
    final selectedText = isDark ? const Color(0xFF93C5FD) : const Color(0xFF1565C0);
    final selectedBg = isDark ? const Color(0xFF172554) : const Color(0xFFE3F2FD);
    final selectedBorder = isDark ? const Color(0xFF3B82F6) : const Color(0xFF90CAF9);

    final startNorm = DateTime(task.dataInicio.year, task.dataInicio.month, task.dataInicio.day);
    var endNorm = DateTime(task.dataFim.year, task.dataFim.month, task.dataFim.day);
    if (endNorm.isBefore(startNorm)) {
      endNorm = startNorm;
    }
    final totalDays = endNorm.difference(startNorm).inDays + 1;

    final selNorm = selectedDate != null
        ? DateTime(selectedDate.year, selectedDate.month, selectedDate.day)
        : null;

    final isSelectedWithin = selNorm != null &&
        (selNorm.isAtSameMomentAs(startNorm) || selNorm.isAfter(startNorm)) &&
        (selNorm.isAtSameMomentAs(endNorm) || selNorm.isBefore(endNorm));

    final selectedDayIndex = isSelectedWithin
        ? selNorm.difference(startNorm).inDays + 1
        : null;

    final days = List.generate(totalDays, (index) => startNorm.add(Duration(days: index)));
    const diasSemana = ['SEG', 'TER', 'QUA', 'QUI', 'SEX', 'SÁB', 'DOM'];

    final tiposPresentes = <String>{};
    for (final d in days) {
      final tipo = _getSegmentTypeForDate(task, d);
      if (tipo.startsWith('DESLOCAMENTO')) {
        tiposPresentes.add('DESLOCAMENTO');
      } else if (tipo == 'PLANEJAMENTO') {
        tiposPresentes.add('PLANEJAMENTO');
      } else {
        tiposPresentes.add('EXECUCAO');
      }
    }

    final totalDaysBadge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? colors.surfaceSecondary : colors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: borderColor),
      ),
      child: Text(
        '$totalDays ${totalDays == 1 ? 'dia' : 'dias'}',
        style: typography.labelSmall.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: colors.textPrimary,
        ),
      ),
    );

    final selectedDayBadge = selectedDayIndex != null
        ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: selectedBg,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: selectedBorder),
            ),
            child: Text(
              'Dia $selectedDayIndex de $totalDays',
              style: typography.labelSmall.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: selectedText,
              ),
            ),
          )
        : null;

    final textScale = _effectiveTextScale(context);
    final dayTileWidth = isClaroCompact && textScale > 1.25
        ? (50 * (textScale > 1.5 ? 1.5 : textScale)).roundToDouble()
        : 50.0;

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header da Programação
          if (isClaroCompact)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: selectedAccent.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.calendar_month_outlined,
                        size: 16,
                        color: selectedAccent,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Período da Programação',
                            style: typography.labelSmall.copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: colors.textSecondary,
                              letterSpacing: 0.2,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            '${_formatDate(task.dataInicio)} até ${_formatDate(task.dataFim)}',
                            style: typography.cardTitle.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: colors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    totalDaysBadge,
                    if (selectedDayBadge != null) selectedDayBadge,
                  ],
                ),
              ],
            )
          else
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: selectedAccent.withOpacity(isDark ? 0.18 : 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(Icons.calendar_month_outlined, size: 16, color: selectedAccent),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Período da Programação',
                        style: typography.labelSmall.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: colors.textSecondary,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        '${_formatDate(task.dataInicio)} até ${_formatDate(task.dataFim)}',
                        style: typography.cardTitle.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                totalDaysBadge,
                if (selectedDayBadge != null) ...[
                  const SizedBox(width: 6),
                  selectedDayBadge,
                ],
              ],
            ),
          const SizedBox(height: 12),
          // Régua horizontal de dias (Mini Gantt)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: days.map((d) {
                final isSelected = selNorm != null &&
                    d.year == selNorm.year &&
                    d.month == selNorm.month &&
                    d.day == selNorm.day;
                final isWeekend = d.weekday == DateTime.saturday || d.weekday == DateTime.sunday;
                final tipo = _getSegmentTypeForDate(task, d);
                final segColor = _getSegmentColor(tipo, _getStatusColor(task.status));
                final segLabel = _getSegmentLabel(tipo);
                final semStr = diasSemana[d.weekday - 1];

                return Tooltip(
                  message: '${_formatDate(d)} • $segLabel${isSelected ? ' (Dia Selecionado)' : ''}',
                  child: Container(
                    width: dayTileWidth,
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? (isDark ? const Color(0xFF172554) : const Color(0xFFF0F7FF))
                          : (isWeekend ? colors.surfaceSecondary : colors.surface),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected ? selectedAccent : borderColor,
                        width: isSelected ? 2 : 1,
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: selectedAccent.withOpacity(0.25),
                                blurRadius: 4,
                                offset: const Offset(0, 1),
                              ),
                            ]
                          : null,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isSelected)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF2563EB) : const Color(0xFF1976D2),
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(6),
                                topRight: Radius.circular(6),
                              ),
                            ),
                            child: const Text(
                              'FOCO',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                letterSpacing: 0.5,
                              ),
                            ),
                          )
                        else
                          const SizedBox(height: 6),
                        Text(
                          semStr,
                          style: typography.labelSmall.copyWith(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: isSelected ? selectedText : colors.textSecondary,
                          ),
                        ),
                        Text(
                          '${d.day}',
                          style: typography.cardTitle.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: isSelected
                                ? (isDark ? Colors.white : const Color(0xFF0D47A1))
                                : colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          height: 5,
                          width: 32,
                          margin: const EdgeInsets.only(bottom: 5),
                          decoration: BoxDecoration(
                            color: segColor,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          // Legenda
          if (isClaroCompact)
            Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (tiposPresentes.contains('EXECUCAO'))
                  _buildMiniGanttLegendItem(
                    const Color(0xFF2E7D32),
                    'Execução',
                    compactWrap: true,
                  ),
                if (tiposPresentes.contains('DESLOCAMENTO'))
                  _buildMiniGanttLegendItem(
                    const Color(0xFF1976D2),
                    'Deslocamento',
                    compactWrap: true,
                  ),
                if (tiposPresentes.contains('PLANEJAMENTO'))
                  _buildMiniGanttLegendItem(
                    const Color(0xFF0097A7),
                    'Planejamento',
                    compactWrap: true,
                  ),
                if (isSelectedWithin)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: selectedAccent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Dia Selecionado (${selectedDate!.day})',
                          style: typography.labelSmall.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: selectedText,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            )
          else
            Row(
              children: [
                if (tiposPresentes.contains('EXECUCAO'))
                  _buildMiniGanttLegendItem(const Color(0xFF2E7D32), 'Execução'),
                if (tiposPresentes.contains('DESLOCAMENTO'))
                  _buildMiniGanttLegendItem(const Color(0xFF1976D2), 'Deslocamento'),
                if (tiposPresentes.contains('PLANEJAMENTO'))
                  _buildMiniGanttLegendItem(const Color(0xFF0097A7), 'Planejamento'),
                const Spacer(),
                if (isSelectedWithin)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: selectedAccent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Dia Selecionado (${selectedDate!.day})',
                        style: typography.labelSmall.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: selectedText,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildMiniGanttLegendItem(
    Color color,
    String label, {
    bool compactWrap = false,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        if (compactWrap)
          Flexible(
            child: Text(
              label,
              style: typography.labelSmall.copyWith(
                fontSize: 10,
                color: colors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          )
        else
          Text(
            label,
            style: typography.labelSmall.copyWith(
              fontSize: 10,
              color: colors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
      ],
    );
    if (compactWrap) return row;
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: row,
    );
  }

  String _getSegmentTypeForDate(Task task, DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    for (final seg in task.ganttSegments) {
      final sStart = DateTime(seg.dataInicio.year, seg.dataInicio.month, seg.dataInicio.day);
      final sEnd = DateTime(seg.dataFim.year, seg.dataFim.month, seg.dataFim.day);
      final tipoPer = (seg.tipoPeriodo ?? '').toUpperCase();
      
      if (tipoPer == 'DESLOCAMENTO') {
        if (d.isAtSameMomentAs(sStart)) return 'DESLOCAMENTO_IDA';
        if (d.isAtSameMomentAs(sEnd)) return 'DESLOCAMENTO_VOLTA';
      } else {
        if ((d.isAtSameMomentAs(sStart) || d.isAfter(sStart)) &&
            (d.isAtSameMomentAs(sEnd) || d.isBefore(sEnd))) {
          return tipoPer.isNotEmpty ? tipoPer : 'EXECUCAO';
        }
      }
    }
    final tStart = DateTime(task.dataInicio.year, task.dataInicio.month, task.dataInicio.day);
    final tEnd = DateTime(task.dataFim.year, task.dataFim.month, task.dataFim.day);
    if ((d.isAtSameMomentAs(tStart) || d.isAfter(tStart)) &&
        (d.isAtSameMomentAs(tEnd) || d.isBefore(tEnd))) {
      return 'EXECUCAO';
    }
    return 'LIVRE';
  }

  Color _getSegmentColor(String tipoPeriodo, Color fallbackColor) {
    switch (tipoPeriodo) {
      case 'DESLOCAMENTO_IDA':
      case 'DESLOCAMENTO_VOLTA':
      case 'DESLOCAMENTO':
        return const Color(0xFF1976D2);
      case 'PLANEJAMENTO':
        return const Color(0xFF0097A7);
      case 'EXECUCAO':
        return const Color(0xFF2E7D32);
      default:
        return fallbackColor;
    }
  }

  String _getSegmentLabel(String tipoPeriodo) {
    switch (tipoPeriodo) {
      case 'DESLOCAMENTO_IDA':
        return 'Deslocamento (Ida)';
      case 'DESLOCAMENTO_VOLTA':
        return 'Deslocamento (Volta)';
      case 'DESLOCAMENTO':
        return 'Deslocamento';
      case 'PLANEJAMENTO':
        return 'Planejamento';
      case 'EXECUCAO':
        return 'Execução';
      default:
        return 'Programado';
    }
  }

  Future<void> _abrirChatTarefa(Task task) async {
    try {
      final chatService = ChatService();
      
      // Buscar ou criar grupo de chat para a tarefa
      GrupoChat? grupoChat = await chatService.obterGrupoPorTarefaId(task.id);
      
      // Se não existir, criar um novo grupo
      if (grupoChat == null) {
        // Obter ou criar comunidade baseada na divisão e segmento da tarefa
        if (task.divisaoId != null && task.segmentoId != null) {
          final divisaoService = DivisaoService();
          final divisao = await divisaoService.getDivisaoById(task.divisaoId!);
          
          if (divisao == null) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Não é possível criar chat: divisão não encontrada'),
                  backgroundColor: Colors.orange,
                ),
              );
            }
            return;
          }
          
          // Verificar se o segmento está na lista de segmentos da divisão
          if (!divisao.segmentoIds.contains(task.segmentoId)) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Não é possível criar chat: segmento não encontrado na divisão'),
                  backgroundColor: Colors.orange,
                ),
              );
            }
            return;
          }
          
          // Obter nome do segmento
          final segmentoIndex = divisao.segmentoIds.indexOf(task.segmentoId!);
          final segmentoNome = segmentoIndex >= 0 && segmentoIndex < divisao.segmentos.length
              ? divisao.segmentos[segmentoIndex]
              : 'Segmento';
          
          final comunidade = await chatService.criarOuObterComunidade(
            task.regionalId ?? '',
            task.regional,
            task.divisaoId!,
            divisao.divisao,
            task.segmentoId!,
            segmentoNome,
          );
          
          grupoChat = await chatService.criarOuObterGrupo(
            task.id,
            task.tarefa,
            comunidade.id!,
          );
        } else {
          // Se não tiver divisão/segmento, mostrar mensagem
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Não é possível criar chat: tarefa precisa ter divisão e segmento configurados.'),
                backgroundColor: Colors.orange,
              ),
            );
          }
          return;
        }
      }
      
      // Abrir tela de chat em uma nova rota
      if (mounted) {
        final grupoId = grupoChat.id;
        if (grupoId != null && grupoId.isNotEmpty) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => ChatView(
                initialGrupoId: grupoId,
                initialComunidadeId: grupoChat!.comunidadeId,
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao abrir chat: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Widget _buildImageLoadingWidget({bool darkOverlay = false}) {
    final colors = context.tfColors;
    final loadingBg = darkOverlay ? const Color(0xFF0F172A) : colors.background;
    final spinnerColor = darkOverlay ? const Color(0xFF93C5FD) : colors.primary;

    return Container(
      color: loadingBg,
      child: Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: spinnerColor,
          ),
        ),
      ),
    );
  }

  Widget _buildImageViewer(String imageUrl, {bool darkOverlay = false}) {
    final overrideWidget = widget.imageBuilder?.call(context, imageUrl);
    if (overrideWidget != null) return overrideWidget;

    final customProvider = widget.imageProviderBuilder?.call(imageUrl);
    if (customProvider != null) {
      return Image(
        image: customProvider,
        fit: BoxFit.contain,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded || frame != null) return child;
          return _buildImageLoadingWidget(darkOverlay: darkOverlay);
        },
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return _buildImageLoadingWidget(darkOverlay: darkOverlay);
        },
        errorBuilder: (context, error, stackTrace) {
          return _buildImageErrorWidget(darkOverlay: darkOverlay);
        },
      );
    }

    if (kIsWeb) {
      return Image.network(
        imageUrl,
        fit: BoxFit.contain,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return _buildImageLoadingWidget(darkOverlay: darkOverlay);
        },
        errorBuilder: (context, error, stackTrace) {
          return _buildImageErrorWidget(darkOverlay: darkOverlay);
        },
      );
    }

    return CachedNetworkImage(
      imageUrl: imageUrl,
      fit: BoxFit.contain,
      placeholder: (context, url) =>
          _buildImageLoadingWidget(darkOverlay: darkOverlay),
      errorWidget: (context, url, error) =>
          _buildImageErrorWidget(darkOverlay: darkOverlay),
    );
  }

  Widget _buildImageErrorWidget({bool darkOverlay = false}) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final bg = darkOverlay ? const Color(0xFF0F172A) : colors.background;
    final iconColor = darkOverlay ? const Color(0xFF94A3B8) : colors.textMuted;
    final titleColor = darkOverlay ? const Color(0xFFF1F5F9) : colors.textPrimary;
    final subtitleColor =
        darkOverlay ? const Color(0xFFCBD5E1) : colors.textSecondary;

    return Container(
      color: bg,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.broken_image_outlined, size: 38, color: iconColor),
            const SizedBox(height: 8),
            Text(
              'Imagem indisponível no servidor',
              style: typography.labelSmall.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: titleColor,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              'Arquivo não encontrado no armazenamento',
              style: typography.labelSmall.copyWith(
                fontSize: 10,
                color: subtitleColor,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  void _showFullscreenImages(
    List<String> imagens,
    int initialIndex, {
    VoidCallback? onCloseRestoreFocus,
  }) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.90),
      builder: (dialogContext) {
        return _FullscreenImageViewer(
          imagens: imagens,
          initialIndex: initialIndex,
          buildImageViewer: (imageUrl) =>
              _buildImageViewer(imageUrl, darkOverlay: true),
        );
      },
    ).whenComplete(() {
      if (onCloseRestoreFocus == null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          onCloseRestoreFocus();
        }
      });
    });
  }

  Widget _buildImageCarousel(
    Task task,
    List<String> imagens, {
    PageController? controller,
    ValueChanged<int>? onPageChanged,
    int? currentIndex,
  }) {
    return _TaskImageCarousel(
      key: ValueKey('task-image-carousel-${task.id}'),
      imagens: imagens,
      controller: controller,
      currentIndex: currentIndex ?? 0,
      onPageChanged: onPageChanged,
      buildImageViewer: (imageUrl) => _buildImageViewer(imageUrl),
      onOpenFullscreen: (index, onCloseRestoreFocus) => _showFullscreenImages(
        imagens,
        index,
        onCloseRestoreFocus: onCloseRestoreFocus,
      ),
    );
  }

  Widget _buildSAPActionButton(Task task) {
    final totalSAPItems = (_notasSAPCount[task.id] ?? 0) +
        (_ordensCount[task.id] ?? 0) +
        (_atsCount[task.id] ?? 0) +
        (_sisCount[task.id] ?? 0);

    if (totalSAPItems == 0) {
      return const SizedBox.shrink();
    }

    return PopupMenuButton<String>(
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(Icons.business, size: 24, color: Colors.blue[600]),
          Positioned(
            right: -4,
            top: -4,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1),
              ),
              constraints: const BoxConstraints(
                minWidth: 18,
                minHeight: 18,
              ),
              child: Text(
                totalSAPItems.toString(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
      tooltip: 'Itens SAP Vinculados',
      onSelected: (value) {
        switch (value) {
          case 'notas':
            _mostrarNotasSAP(task);
            break;
          case 'ordens':
            _mostrarOrdens(task);
            break;
          case 'ats':
            _mostrarATs(task);
            break;
          case 'sis':
            _mostrarSIs(task);
            break;
        }
      },
      itemBuilder: (context) => [
        if ((_notasSAPCount[task.id] ?? 0) > 0)
          PopupMenuItem(
            value: 'notas',
            child: Row(
              children: [
                const Icon(Icons.description, color: Colors.blue, size: 18),
                const SizedBox(width: 8),
                Text('Notas SAP (${_notasSAPCount[task.id]})'),
              ],
            ),
          ),
        if ((_ordensCount[task.id] ?? 0) > 0)
          PopupMenuItem(
            value: 'ordens',
            child: Row(
              children: [
                const Icon(Icons.receipt_long, color: Colors.orange, size: 18),
                const SizedBox(width: 8),
                Text('Ordens (${_ordensCount[task.id]})'),
              ],
            ),
          ),
        if ((_atsCount[task.id] ?? 0) > 0)
          PopupMenuItem(
            value: 'ats',
            child: Row(
              children: [
                const Icon(Icons.assignment, color: Colors.purple, size: 18),
                const SizedBox(width: 8),
                Text('ATs (${_atsCount[task.id]})'),
              ],
            ),
          ),
        if ((_sisCount[task.id] ?? 0) > 0)
          PopupMenuItem(
            value: 'sis',
            child: Row(
              children: [
                const Icon(Icons.info, color: Colors.teal, size: 18),
                const SizedBox(width: 8),
                Text('SIs (${_sisCount[task.id]})'),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _mostrarNotasSAP(Task task) async {
    try {
      final notas = await _notaSAPService.getNotasPorTarefa(task.id);
      if (!mounted) return;
      
      if (notas.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nenhuma nota SAP vinculada')),
        );
        return;
      }
      
      _mostrarDialogNotasSAP(notas, task);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao carregar notas: $e')),
        );
      }
    }
  }

  Future<void> _mostrarOrdens(Task task) async {
    try {
      final ordens = await _ordemService.getOrdensPorTarefa(task.id);
      if (!mounted) return;
      
      if (ordens.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nenhuma ordem vinculada')),
        );
        return;
      }
      
      _mostrarDialogOrdens(ordens, task);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao carregar ordens: $e')),
        );
      }
    }
  }

  Future<void> _mostrarATs(Task task) async {
    try {
      final ats = await _atService.getATsPorTarefa(task.id);
      if (!mounted) return;
      
      if (ats.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nenhuma AT vinculada')),
        );
        return;
      }
      
      _mostrarDialogATs(ats, task);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao carregar ATs: $e')),
        );
      }
    }
  }

  Future<void> _mostrarSIs(Task task) async {
    try {
      final sis = await _siService.getSIsPorTarefa(task.id);
      if (!mounted) return;
      
      if (sis.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nenhuma SI vinculada')),
        );
        return;
      }
      
      _mostrarDialogSIs(sis, task);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao carregar SIs: $e')),
        );
      }
    }
  }

  void _mostrarDialogNotasSAP(List<NotaSAP> notas, Task task) {
    showDialog(
      context: context,
      builder: (context) {
        var filtro = FiltroStatusVinculadas.todas;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final notasFiltradas = filtrarVinculadasPorStatus(
              notas,
              filtro,
              (n) => n.estaAberta,
            );
            return Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Container(
                width: MediaQuery.of(context).size.width * 0.9,
                constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.blue[600]!, Colors.blue[400]!],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(16),
                          topRight: Radius.circular(16),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.description, color: Colors.white, size: 24),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    const Text(
                                      'Notas SAP Vinculadas',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    VinculadasStatusBadges(
                                      total: notas.length,
                                      emAberto: notas.where((n) => n.estaAberta).length,
                                      concluidas: notas.where((n) => n.estaConcluida).length,
                                      filtroAtivo: filtro,
                                      onFiltroChanged: (f) => setDialogState(() => filtro = f),
                                    ),
                                  ],
                                ),
                                Text(
                                  'Tarefa: ${task.tarefa}',
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.9),
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.white),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: notas.isNotEmpty && notasFiltradas.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: VinculadasFiltroVazioState(
                                  mensagem: filtro == FiltroStatusVinculadas.abertas
                                      ? 'Nenhuma nota em aberto vinculada.'
                                      : 'Nenhuma nota concluída vinculada.',
                                  onMostrarTodas: () => setDialogState(
                                    () => filtro = FiltroStatusVinculadas.todas,
                                  ),
                                ),
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: notasFiltradas.length,
                              itemBuilder: (context, index) {
                                final nota = notasFiltradas[index];
                                return _buildNotaSAPCard(nota, index);
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _copiarParaAreaTransferencia(String texto, String mensagemSucesso) async {
    await ClipboardHelper.copyAndNotify(
      context,
      texto,
      successMessage: mensagemSucesso,
      errorMessage: 'Não foi possível copiar o texto.',
      duration: const Duration(seconds: 1),
    );
  }

  Color _getStatusUsuarioColor(String? statusUsuario) {
    if (statusUsuario == null || statusUsuario.isEmpty) return Colors.grey;
    final status = statusUsuario.toUpperCase();
    if (status.contains('CONC')) return Colors.green;
    if (status.contains('CADU') || status.contains('CAIM')) return Colors.grey;
    if (status.contains('REGI')) return Colors.orange;
    if (status.contains('EMAM')) return Colors.yellow[700] ?? Colors.amber;
    if (status.contains('ANLS')) return Colors.blue;
    return Colors.grey;
  }

  Color _getStatusUsuarioTextColor(String? statusUsuario) {
    if (statusUsuario == null || statusUsuario.isEmpty) return Colors.white;
    final status = statusUsuario.toUpperCase();
    if (status.contains('EMAM')) return Colors.black;
    return Colors.white;
  }

  Color _getStatusSistemaColor(String? statusSistema) {
    if (statusSistema == null || statusSistema.isEmpty) return Colors.grey;
    final status = statusSistema.toUpperCase();
    if (status.contains('MSPR')) return Colors.orange;
    if (status.contains('MSPN')) return Colors.blue;
    if (status.contains('MECE') || status.contains('CONC')) return Colors.green;
    return const Color(0xFF1E3A5F);
  }

  Widget _buildNotaSAPCard(NotaSAP nota, int index) {
    final statusSis = nota.statusSistema?.trim();
    final statusUsu = nota.statusUsuario?.trim();
    final sala = nota.sala?.trim();
    final descricao = nota.descricao?.trim();
    final local = nota.localInstalacao?.trim();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: Colors.blue.withOpacity(0.2)),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        childrenPadding: EdgeInsets.zero,
        leading: Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFF1E3A5F).withOpacity(0.08),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.description_outlined, color: Color(0xFF1E3A5F), size: 20),
        ),
        title: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Nota: ${nota.nota}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Color(0xFF1E3A5F),
                      ),
                    ),
                    if (nota.tipo != null && nota.tipo!.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.grey[200],
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          nota.tipo!,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey[800],
                          ),
                        ),
                      ),
                    if (statusSis != null && statusSis.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: _getStatusSistemaColor(statusSis).withOpacity(0.12),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: _getStatusSistemaColor(statusSis).withOpacity(0.4),
                          ),
                        ),
                        child: Text(
                          statusSis,
                          style: TextStyle(
                            color: _getStatusSistemaColor(statusSis),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (statusUsu != null && statusUsu.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: _getStatusUsuarioColor(statusUsu),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          statusUsu,
                          style: TextStyle(
                            color: _getStatusUsuarioTextColor(statusUsu),
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    if (sala != null && sala.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.indigo.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.indigo.withOpacity(0.25)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.meeting_room_outlined, size: 13, color: Colors.indigo),
                            const SizedBox(width: 4),
                            Text(
                              'Sala: $sala',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.indigo,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (descricao != null && descricao.isNotEmpty)
                      Text(
                        descricao,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[850],
                        ),
                      ),
                    if (local != null && local.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.grey[100],
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.grey[300]!),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.location_on_outlined, size: 13, color: Colors.grey[700]),
                            const SizedBox(width: 4),
                            Text(
                              local,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: Colors.grey[700],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.copy_rounded, size: 18, color: Colors.blue),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => _copiarParaAreaTransferencia(nota.nota, 'Nota copiada!'),
                tooltip: 'Copiar nota',
              ),
            ],
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Divider(height: 1),
                const SizedBox(height: 12),
                _buildInfoRowModern('Tipo', nota.tipo),
                _buildInfoRowModern('Status Sistema', nota.statusSistema),
                _buildInfoRowModern('Status Usuário', nota.statusUsuario),
                _buildInfoRowModern('Descrição', nota.descricao),
                _buildInfoRowModern('Local Instalação', nota.localInstalacao),
                _buildInfoRowModern('Sala', nota.sala),
                _buildInfoRowModern('Ordem', nota.ordem),
                _buildInfoRowModern('GPM', nota.gpm),
                _buildInfoRowModern('Centro Trabalho', nota.centroTrabalhoResponsavel),
                if (nota.inicioDesejado != null)
                  _buildInfoRowModern('Início Desejado', _formatDate(nota.inicioDesejado!)),
                if (nota.conclusaoDesejada != null)
                  _buildInfoRowModern('Conclusão Desejada', _formatDate(nota.conclusaoDesejada!)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _mostrarDialogOrdens(List<Ordem> ordens, Task task) {
    showDialog(
      context: context,
      builder: (context) {
        var filtro = FiltroStatusVinculadas.todas;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final ordensFiltradas = filtrarVinculadasPorStatus(
              ordens,
              filtro,
              (o) => o.estaAberta,
            );
            return Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Container(
                width: MediaQuery.of(context).size.width * 0.9,
                constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.orange[600]!, Colors.orange[400]!],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(16),
                          topRight: Radius.circular(16),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.receipt_long, color: Colors.white, size: 24),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    const Text(
                                      'Ordens Vinculadas',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    VinculadasStatusBadges(
                                      total: ordens.length,
                                      emAberto: ordens.where((o) => o.estaAberta).length,
                                      concluidas: ordens.where((o) => o.estaConcluida).length,
                                      filtroAtivo: filtro,
                                      onFiltroChanged: (f) => setDialogState(() => filtro = f),
                                    ),
                                  ],
                                ),
                                Text(
                                  'Tarefa: ${task.tarefa}',
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.9),
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.white),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ordens.isNotEmpty && ordensFiltradas.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: VinculadasFiltroVazioState(
                                  mensagem: filtro == FiltroStatusVinculadas.abertas
                                      ? 'Nenhuma ordem em aberto vinculada.'
                                      : 'Nenhuma ordem concluída vinculada.',
                                  onMostrarTodas: () => setDialogState(
                                    () => filtro = FiltroStatusVinculadas.todas,
                                  ),
                                ),
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: ordensFiltradas.length,
                              itemBuilder: (context, index) {
                                final ordem = ordensFiltradas[index];
                                return _buildOrdemCard(ordem, index);
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildOrdemCard(Ordem ordem, int index) {
    final statusSis = ordem.statusSistema?.trim();
    final statusUsu = ordem.statusUsuario?.trim();
    final sala = ordem.sala?.trim();
    final descricao = (ordem.textoBreve?.trim().isNotEmpty == true)
        ? ordem.textoBreve!.trim()
        : ordem.denominacaoObjeto?.trim();
    final local = (ordem.localInstalacao?.trim().isNotEmpty == true)
        ? ordem.localInstalacao!.trim()
        : (ordem.denominacaoLocalInstalacao?.trim().isNotEmpty == true
            ? ordem.denominacaoLocalInstalacao!.trim()
            : ordem.local?.trim());

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: Colors.orange.withOpacity(0.25)),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        childrenPadding: EdgeInsets.zero,
        leading: Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.orange.withOpacity(0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.receipt_long_outlined, color: Colors.orange, size: 20),
        ),
        title: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Ordem: ${ordem.ordem}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Color(0xFFE65100),
                      ),
                    ),
                    if (ordem.tipo != null && ordem.tipo!.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.grey[200],
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          ordem.tipo!,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey[800],
                          ),
                        ),
                      ),
                    if (statusSis != null && statusSis.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: _getStatusSistemaColor(statusSis).withOpacity(0.12),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: _getStatusSistemaColor(statusSis).withOpacity(0.4),
                          ),
                        ),
                        child: Text(
                          statusSis,
                          style: TextStyle(
                            color: _getStatusSistemaColor(statusSis),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (statusUsu != null && statusUsu.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: _getStatusUsuarioColor(statusUsu),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          statusUsu,
                          style: TextStyle(
                            color: _getStatusUsuarioTextColor(statusUsu),
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    if (sala != null && sala.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.indigo.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.indigo.withOpacity(0.25)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.meeting_room_outlined, size: 13, color: Colors.indigo),
                            const SizedBox(width: 4),
                            Text(
                              'Sala: $sala',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.indigo,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (descricao != null && descricao.isNotEmpty)
                      Text(
                        descricao,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[850],
                        ),
                      ),
                    if (local != null && local.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.grey[100],
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.grey[300]!),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.location_on_outlined, size: 13, color: Colors.grey[700]),
                            const SizedBox(width: 4),
                            Text(
                              local,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: Colors.grey[700],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.copy_rounded, size: 18, color: Colors.blue),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => _copiarParaAreaTransferencia(ordem.ordem, 'Ordem copiada!'),
                tooltip: 'Copiar ordem',
              ),
            ],
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Divider(height: 1),
                const SizedBox(height: 12),
                _buildInfoRowModern('Tipo', ordem.tipo),
                _buildInfoRowModern('Status Sistema', ordem.statusSistema),
                _buildInfoRowModern('Status Usuário', ordem.statusUsuario),
                _buildInfoRowModern('Texto Breve', ordem.textoBreve),
                _buildInfoRowModern('Denominação Local', ordem.denominacaoLocalInstalacao),
                _buildInfoRowModern('Denominação Objeto', ordem.denominacaoObjeto),
                _buildInfoRowModern('Local Instalação', ordem.localInstalacao),
                _buildInfoRowModern('Sala', ordem.sala),
                _buildInfoRowModern('Local', ordem.local),
                if (ordem.tolerancia != null)
                  _buildInfoRowModern('Tolerância', _formatDate(ordem.tolerancia!)),
                _buildInfoRowModern('Código SI', ordem.codigoSI),
                _buildInfoRowModern('GPM', ordem.gpm),
                if (ordem.inicioBase != null)
                  _buildInfoRowModern('Início Base', _formatDate(ordem.inicioBase!)),
                if (ordem.fimBase != null)
                  _buildInfoRowModern('Fim Base', _formatDate(ordem.fimBase!)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _mostrarDialogATs(List<AT> ats, Task task) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          width: MediaQuery.of(context).size.width * 0.9,
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.purple[600]!, Colors.purple[400]!],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.assignment, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ATs Vinculadas',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Tarefa: ${task.tarefa}',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.9),
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: ats.length,
                  itemBuilder: (context, index) {
                    final at = ats[index];
                    return _buildATCard(at, index);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildATCard(AT at, int index) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: Colors.purple.withOpacity(0.2)),
      ),
      child: ExpansionTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.purple.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.assignment, color: Colors.purple, size: 20),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                'AT: ${at.autorzTrab}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.copy, size: 18, color: Colors.blue),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () => _copiarParaAreaTransferencia(at.autorzTrab, 'AT copiada!'),
              tooltip: 'Copiar AT',
            ),
          ],
        ),
        subtitle: at.statusSistema != null ? Text('Status: ${at.statusSistema}') : null,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoRowModern('Edificação', at.edificacao),
                _buildInfoRowModern('Status Sistema', at.statusSistema),
                _buildInfoRowModern('Status Usuário', at.statusUsuario),
                _buildInfoRowModern('Texto Breve', at.textoBreve),
                _buildInfoRowModern('Local Instalação', at.localInstalacao),
                _buildInfoRowModern('Centro Trabalho', at.cntrTrab),
                _buildInfoRowModern('Cen', at.cen),
                _buildInfoRowModern('SI', at.si),
                if (at.dataInicio != null)
                  _buildInfoRowModern('Data Início', _formatDate(at.dataInicio!)),
                if (at.dataFim != null)
                  _buildInfoRowModern('Data Fim', _formatDate(at.dataFim!)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _mostrarDialogSIs(List<SI> sis, Task task) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          width: MediaQuery.of(context).size.width * 0.9,
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.teal[600]!, Colors.teal[400]!],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.info, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'SIs Vinculadas',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Tarefa: ${task.tarefa}',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.9),
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: sis.length,
                  itemBuilder: (context, index) {
                    final si = sis[index];
                    return _buildSICard(si, index);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSICard(SI si, int index) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: Colors.teal.withOpacity(0.2)),
      ),
      child: ExpansionTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.teal.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.info, color: Colors.teal, size: 20),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                'SI: ${si.solicitacao}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.copy, size: 18, color: Colors.blue),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () => _copiarParaAreaTransferencia(si.solicitacao, 'SI copiada!'),
              tooltip: 'Copiar SI',
            ),
          ],
        ),
        subtitle: (si.tipo != null || si.resumoPeriodo != null)
            ? Text(
                [
                  if (si.tipo != null) 'Tipo: ${si.tipo}',
                  if (si.resumoPeriodo != null) si.resumoPeriodo!,
                ].join(' · '),
              )
            : null,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoRowModern('Tipo', si.tipo),
                _buildInfoRowModern('Status Sistema', si.statusSistema),
                _buildInfoRowModern('Status Usuário', si.statusUsuario),
                _buildInfoRowModern('Texto Breve', si.textoBreve),
                _buildInfoRowModern('Local Instalação', si.localInstalacao),
                _buildInfoRowModern('Criado Por', si.criadoPor),
                _buildInfoRowModern('Centro Trabalho', si.cntrTrab),
                _buildInfoRowModern('Cen', si.cen),
                _buildInfoRowModern('Atrib AT', si.atribAT),
                if (si.dataInicio != null)
                  _buildInfoRowModern('Data Início', _formatDate(si.dataInicio!)),
                if (si.horaInicioFormatada != null)
                  _buildInfoRowModern('Hora Início', si.horaInicioFormatada),
                if (si.dataFim != null)
                  _buildInfoRowModern('Data Fim', _formatDate(si.dataFim!)),
                if (si.horaFimFormatada != null)
                  _buildInfoRowModern('Hora Fim', si.horaFimFormatada),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRowModern(String label, String? value) {
    if (value == null || value.isEmpty) return const SizedBox.shrink();
    
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.grey[700],
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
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

  /// Cor acessível de texto (>= 4,5:1) para os badges de status em Claro/AXIA/Escuro,
  /// preservando a cor semântica da barra lateral e do fundo do badge.
  Color _getStatusBadgeTextColor(String status, {required bool isDark}) {
    if (isDark) {
      switch (status) {
        case 'ANDA':
          return const Color(0xFFFDBA74); // 6,07:1 sobre fundo ANDA escuro
        case 'CONC':
          return const Color(0xFF86EFAC); // 7,53:1 sobre fundo CONC escuro
        case 'PROG':
          return const Color(0xFF93C5FD); // 6,01:1 sobre fundo PROG escuro
        default:
          return const Color(0xFFCBD5E1); // 7,02:1 sobre fundo neutro escuro
      }
    }
    switch (status) {
      case 'ANDA':
        return const Color(0xFF9A3412); // 6,66:1 sobre #FFF3E0
      case 'CONC':
        return const Color(0xFF166534); // 6,37:1 sobre #EAF5EA
      case 'PROG':
        return const Color(0xFF1D4ED8); // 5,88:1 sobre #E4F2FE
      default:
        return const Color(0xFF475569); // 6,83:1 sobre #F3F3F3
    }
  }

  void _addTaskForCivilPeriod(
    Map<int, List<Task>> tasksByDay,
    Task task,
    DateTime rawStart,
    DateTime rawEnd,
    DateTime monthStart,
    DateTime monthEnd,
  ) {
    // Rejeitar intervalos invertidos (inclusive no mesmo dia por horário) antes de normalizar
    if (rawEnd.isBefore(rawStart)) return;

    final startDay = DateTime(rawStart.year, rawStart.month, rawStart.day);
    final endDay = DateTime(rawEnd.year, rawEnd.month, rawEnd.day);

    // Verificar sobreposição por dia civil com o mês exibido (inclui início e fim)
    if (endDay.isBefore(monthStart) || startDay.isAfter(monthEnd)) return;

    final clippedStart = startDay.isBefore(monthStart) ? monthStart : startDay;
    final clippedEnd = endDay.isAfter(monthEnd) ? monthEnd : endDay;

    var currentDay = clippedStart;
    while (!currentDay.isAfter(clippedEnd)) {
      final dayTasks = tasksByDay.putIfAbsent(currentDay.day, () => <Task>[]);
      if (!dayTasks.any((t) => t.id == task.id)) {
        dayTasks.add(task);
      }
      currentDay = DateTime(currentDay.year, currentDay.month, currentDay.day + 1);
    }
  }

  Map<int, List<Task>> _getTasksForMonth(List<Task> allTasks) {
    final tasksByDay = <int, List<Task>>{};
    final monthStart = DateTime(_currentMonth.year, _currentMonth.month, 1);
    final monthEnd = DateTime(_currentMonth.year, _currentMonth.month + 1, 0);

    for (final task in allTasks) {
      if (task.ganttSegments.isNotEmpty) {
        for (final segment in task.ganttSegments) {
          _addTaskForCivilPeriod(
            tasksByDay,
            task,
            segment.dataInicio,
            segment.dataFim,
            monthStart,
            monthEnd,
          );
        }
      } else {
        _addTaskForCivilPeriod(
          tasksByDay,
          task,
          task.dataInicio,
          task.dataFim,
          monthStart,
          monthEnd,
        );
      }
    }

    return tasksByDay;
  }
}

// Widget modal para exibir tarefas do dia com navegação
class _DayTasksModal extends StatefulWidget {
  final int day;
  final DateTime selectedDate;
  final List<Task> tasks;
  final Widget Function(
    Task, {
    List<String>? imagens,
    Function(Task)? onEdit,
    Function(Task)? onDelete,
    Function(Task)? onDuplicate,
    Function(Task)? onCreateSubtask,
    Map<String, PageController>? imagePageControllers,
    Map<String, int>? currentImageIndex,
  }) buildTaskCard;
  final Color Function(String) getStatusColor;
  final Function(Task)? onEdit;
  final Function(Task)? onDelete;
  final Function(Task)? onDuplicate;
  final Function(Task)? onCreateSubtask;
  final AnexoService? anexoService;

  const _DayTasksModal({
    required this.day,
    required this.selectedDate,
    required this.tasks,
    required this.buildTaskCard,
    required this.getStatusColor,
    this.onEdit,
    this.onDelete,
    this.onDuplicate,
    this.onCreateSubtask,
    this.anexoService,
  });

  @override
  State<_DayTasksModal> createState() => _DayTasksModalState();
}

class _DayTasksModalState extends State<_DayTasksModal> {
  late PageController _pageController;
  int _currentIndex = 0;
  late final AnexoService _anexoService = widget.anexoService ?? AnexoService();
  final Map<String, List<String>> _imagensPorTarefa = {};
  final Map<String, PageController> _imagePageControllers = {};
  final Map<String, int> _currentImageIndex = {};

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);
    _loadAnexos();
  }

  @override
  void dispose() {
    _pageController.dispose();
    for (var controller in _imagePageControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadAnexos() async {
    try {
      for (final task in widget.tasks) {
        if (!mounted) return;
        try {
          final anexos = await _anexoService.getAnexosByTaskId(task.id);
          if (!mounted) return;
          final imagens = anexos
              .where((anexo) => anexo.tipoArquivo == 'imagem')
              .map((img) => _anexoService.getPublicUrl(img))
              .toList();

          setState(() {
            _imagensPorTarefa[task.id] = imagens;
            if (imagens.length > 1) {
              _currentImageIndex[task.id] = 0;
              _imagePageControllers[task.id] = PageController();
            }
          });
        } catch (e) {
          print('Erro ao carregar anexos da tarefa ${task.id}: $e');
          if (!mounted) return;
          setState(() {
            _imagensPorTarefa[task.id] = [];
          });
        }
      }
    } catch (e) {
      print('Erro ao carregar anexos: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? colors.info : colors.primary;
    const monthNames = [
      'Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho',
      'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro',
    ];
    final dateStr =
        '${widget.selectedDate.day} de ${monthNames[widget.selectedDate.month - 1]} de ${widget.selectedDate.year}';

    return LayoutBuilder(
      builder: (context, constraints) {
        final isClaro = _isClaroTheme(context);
        final isClaroCompact = _isClaroCompactLayout(
          context,
          maxWidth: constraints.maxWidth,
        );
        final titleNamesRoute =
            isClaro && Theme.of(context).platform != TargetPlatform.iOS;

        Widget wrapClaroTitle(Widget child) {
          if (!isClaro) return child;
          return Semantics(
            container: true,
            header: true,
            namesRoute: titleNamesRoute,
            child: child,
          );
        }

        Widget wrapClaroText(Widget child) {
          if (!isClaro) return child;
          return Semantics(
            container: true,
            child: child,
          );
        }

        Widget wrapClaroDecorative(Widget child) {
          if (!isClaro) return child;
          return ExcludeSemantics(child: child);
        }

        final rawCounterBadge = Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 4,
          ),
          decoration: BoxDecoration(
            color: colors.surfaceSecondary,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: SapTableStyle.enabledBorderColor(context),
            ),
          ),
          child: Text(
            '${_currentIndex + 1} de ${widget.tasks.length}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
        );
        final counterBadge = isClaro
            ? Semantics(
                container: true,
                liveRegion: true,
                child: rawCounterBadge,
              )
            : rawCounterBadge;

        final rawPageIndicator = widget.tasks.length <= 10
            ? SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(
                    widget.tasks.length,
                    (index) => Container(
                      width: _currentIndex == index ? 18 : 7,
                      height: 7,
                      margin: const EdgeInsets.symmetric(
                        horizontal: 3,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        color: _currentIndex == index
                            ? accent
                            : colors.borderStrong,
                      ),
                    ),
                  ),
                ),
              )
            : Text(
                'Página ${_currentIndex + 1} / ${widget.tasks.length}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              );
        final pageIndicator = widget.tasks.length <= 10
            ? wrapClaroDecorative(rawPageIndicator)
            : wrapClaroText(rawPageIndicator);

        return ColoredBox(
          color: colors.surface,
          child: Padding(
            padding: EdgeInsets.all(isClaroCompact ? 14 : 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header TFDS: título, data completa, contador e botão fechar
                if (isClaroCompact)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          wrapClaroDecorative(
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Icons.calendar_today_rounded,
                                color: accent,
                                size: 18,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: wrapClaroTitle(
                              Text(
                                'Atividades do dia ${widget.day}',
                                style: typography.sectionTitle.copyWith(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: colors.textPrimary,
                                  height: 1.2,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            icon: Icon(
                              Icons.close_rounded,
                              size: 22,
                              color: colors.textPrimary,
                            ),
                            padding: const EdgeInsets.all(6),
                            constraints: const BoxConstraints(
                              minWidth: 36,
                              minHeight: 36,
                            ),
                            style: IconButton.styleFrom(
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: () => Navigator.of(context).pop(),
                            tooltip: 'Fechar',
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            wrapClaroText(
                              Text(
                                dateStr,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: colors.textSecondary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            if (widget.tasks.length > 1) counterBadge,
                          ],
                        ),
                      ),
                    ],
                  )
                else
                  Row(
                    children: [
                      wrapClaroDecorative(
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: isDark ? 0.18 : 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.calendar_today_rounded,
                            color: accent,
                            size: 20,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            wrapClaroTitle(
                              Text(
                                'Atividades do dia ${widget.day}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: typography.sectionTitle.copyWith(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            wrapClaroText(
                              Text(
                                dateStr,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: colors.textSecondary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (widget.tasks.length > 1) counterBadge,
                      const SizedBox(width: 8),
                      IconButton(
                        icon: Icon(
                          Icons.close_rounded,
                          size: 22,
                          color: colors.textPrimary,
                        ),
                        padding: const EdgeInsets.all(6),
                        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                        onPressed: () => Navigator.of(context).pop(),
                        tooltip: 'Fechar',
                      ),
                    ],
                  ),
                SizedBox(height: isClaroCompact ? 8 : 12),
                Divider(
                  height: 1,
                  color: SapTableStyle.enabledBorderColor(context),
                ),
                SizedBox(height: isClaroCompact ? 8 : 12),
                // Conteúdo: PageView se houver múltiplas tarefas, ou card simples
                if (widget.tasks.length > 1)
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: widget.tasks.length,
                      onPageChanged: (index) {
                        setState(() {
                          _currentIndex = index;
                        });
                      },
                      itemBuilder: (context, index) {
                        final task = widget.tasks[index];
                        final imagens = _imagensPorTarefa[task.id] ?? [];
                        return SingleChildScrollView(
                          child: widget.buildTaskCard(
                            task,
                            imagens: imagens,
                            onEdit: widget.onEdit,
                            onDelete: widget.onDelete,
                            onDuplicate: widget.onDuplicate,
                            onCreateSubtask: widget.onCreateSubtask,
                            imagePageControllers: _imagePageControllers,
                            currentImageIndex: _currentImageIndex,
                          ),
                        );
                      },
                    ),
                  )
                else
                  Expanded(
                    child: SingleChildScrollView(
                      child: widget.buildTaskCard(
                        widget.tasks.first,
                        imagens: _imagensPorTarefa[widget.tasks.first.id] ?? [],
                        onEdit: widget.onEdit,
                        onDelete: widget.onDelete,
                        onDuplicate: widget.onDuplicate,
                        onCreateSubtask: widget.onCreateSubtask,
                        imagePageControllers: _imagePageControllers,
                        currentImageIndex: _currentImageIndex,
                      ),
                    ),
                  ),
                // Indicadores e navegação (apenas se houver múltiplas tarefas)
                if (widget.tasks.length > 1) ...[
                  SizedBox(height: isClaroCompact ? 8 : 10),
                  Divider(
                    height: 1,
                    color: SapTableStyle.enabledBorderColor(context),
                  ),
                  SizedBox(height: isClaroCompact ? 6 : 8),
                  if (isClaroCompact)
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Center(child: pageIndicator),
                        const SizedBox(height: 6),
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: accent,
                                  disabledForegroundColor: colors.textMuted,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 6,
                                  ),
                                  minimumSize: const Size(0, 36),
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  visualDensity: VisualDensity.compact,
                                  textStyle: const TextStyle(fontSize: 13),
                                ),
                                icon: const Icon(Icons.chevron_left, size: 18),
                                label: const Text('Anterior'),
                                onPressed: _currentIndex > 0
                                    ? () {
                                        _pageController.previousPage(
                                          duration: const Duration(milliseconds: 300),
                                          curve: Curves.easeInOut,
                                        );
                                      }
                                    : null,
                              ),
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: accent,
                                  disabledForegroundColor: colors.textMuted,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 6,
                                  ),
                                  minimumSize: const Size(0, 36),
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  visualDensity: VisualDensity.compact,
                                  textStyle: const TextStyle(fontSize: 13),
                                ),
                                label: const Text('Próxima'),
                                icon: const Icon(Icons.chevron_right, size: 18),
                                onPressed: _currentIndex < widget.tasks.length - 1
                                    ? () {
                                        _pageController.nextPage(
                                          duration: const Duration(milliseconds: 300),
                                          curve: Curves.easeInOut,
                                        );
                                      }
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  else
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: accent,
                            disabledForegroundColor: colors.textMuted,
                          ),
                          icon: const Icon(Icons.chevron_left, size: 18),
                          label: const Text('Anterior'),
                          onPressed: _currentIndex > 0
                              ? () {
                                  _pageController.previousPage(
                                    duration: const Duration(milliseconds: 300),
                                    curve: Curves.easeInOut,
                                  );
                                }
                              : null,
                        ),
                        // Indicador adaptativo: pontos até 10 itens, badge compacto acima de 10
                        Expanded(
                          child: Center(child: pageIndicator),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: accent,
                            disabledForegroundColor: colors.textMuted,
                          ),
                          label: const Text('Próxima'),
                          icon: const Icon(Icons.chevron_right, size: 18),
                          onPressed: _currentIndex < widget.tasks.length - 1
                              ? () {
                                  _pageController.nextPage(
                                    duration: const Duration(milliseconds: 300),
                                    curve: Curves.easeInOut,
                                  );
                                }
                              : null,
                        ),
                      ],
                    ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TaskImageCarousel extends StatefulWidget {
  final List<String> imagens;
  final PageController? controller;
  final int currentIndex;
  final ValueChanged<int>? onPageChanged;
  final Widget Function(String imageUrl) buildImageViewer;
  final void Function(int index, VoidCallback onCloseRestoreFocus)
      onOpenFullscreen;

  const _TaskImageCarousel({
    super.key,
    required this.imagens,
    required this.controller,
    required this.currentIndex,
    required this.onPageChanged,
    required this.buildImageViewer,
    required this.onOpenFullscreen,
  });

  @override
  State<_TaskImageCarousel> createState() => _TaskImageCarouselState();
}

class _TaskImageCarouselState extends State<_TaskImageCarousel> {
  final FocusNode _photoFocusNode = FocusNode(
    debugLabel: 'Foto do carrossel',
  );
  final FocusNode _prevFocusNode = FocusNode(
    debugLabel: 'Imagem anterior',
  );
  final FocusNode _nextFocusNode = FocusNode(
    debugLabel: 'Próxima imagem',
  );
  final FocusNode _expandFocusNode = FocusNode(
    debugLabel: 'Ampliar imagem',
  );
  bool _photoHasFocus = false;

  @override
  void initState() {
    super.initState();
    _photoHasFocus = _photoFocusNode.hasFocus;
    _photoFocusNode.addListener(_handlePhotoFocusNodeChanged);
  }

  @override
  void didUpdateWidget(covariant _TaskImageCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final activeIndex = widget.currentIndex;
    final prevDisappearing = activeIndex <= 0 && _prevFocusNode.hasFocus;
    final nextDisappearing =
        activeIndex >= widget.imagens.length - 1 && _nextFocusNode.hasFocus;
    if (prevDisappearing || nextDisappearing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_photoFocusNode.hasFocus) {
          _restoreFocusToPhoto();
        }
      });
    }
  }

  @override
  void dispose() {
    _photoFocusNode.removeListener(_handlePhotoFocusNodeChanged);
    _photoFocusNode.dispose();
    _prevFocusNode.dispose();
    _nextFocusNode.dispose();
    _expandFocusNode.dispose();
    super.dispose();
  }

  void _handlePhotoFocusNodeChanged() {
    final focused = _photoFocusNode.hasFocus;
    if (_photoHasFocus != focused && mounted) {
      setState(() => _photoHasFocus = focused);
    }
  }

  void _restoreFocusToPhoto() {
    if (!mounted || !_photoFocusNode.canRequestFocus) return;
    _photoFocusNode.requestFocus();
  }

  void _openFullscreen(int index) {
    widget.onOpenFullscreen(index, _restoreFocusToPhoto);
  }

  void _handlePageChanged(int index) {
    final reachedStartWithPrevFocused =
        index <= 0 && _prevFocusNode.hasFocus;
    final reachedEndWithNextFocused =
        index >= widget.imagens.length - 1 && _nextFocusNode.hasFocus;
    if (reachedStartWithPrevFocused || reachedEndWithNextFocused) {
      _restoreFocusToPhoto();
    }
    widget.onPageChanged?.call(index);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final borderColor = SapTableStyle.enabledBorderColor(context);
    final hasMultipleImages = widget.imagens.length > 1;
    final activeIndex = widget.currentIndex;
    final hasPhotoFocus = _photoFocusNode.hasFocus;
    final controller = widget.controller;

    final photoLayer = Positioned.fill(
      key: const ValueKey('carousel-photo-surface'),
      child: FocusTraversalOrder(
        order: const NumericFocusOrder(1),
        child: Semantics(
          button: true,
          label: hasMultipleImages
              ? 'Foto ${activeIndex + 1} de ${widget.imagens.length}, abrir em tela cheia'
              : 'Abrir imagem em tela cheia',
          focused: hasPhotoFocus,
          child: FocusableActionDetector(
            focusNode: _photoFocusNode,
            mouseCursor: SystemMouseCursors.click,
            onFocusChange: (focused) {
              if (_photoHasFocus != focused && mounted) {
                setState(() => _photoHasFocus = focused);
              }
            },
            actions: <Type, Action<Intent>>{
              ActivateIntent: CallbackAction<ActivateIntent>(
                onInvoke: (intent) {
                  _openFullscreen(hasMultipleImages ? activeIndex : 0);
                  return null;
                },
              ),
              ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
                onInvoke: (intent) {
                  _openFullscreen(hasMultipleImages ? activeIndex : 0);
                  return null;
                },
              ),
            },
            child: hasMultipleImages
                ? PageView.builder(
                    controller: controller,
                    itemCount: widget.imagens.length,
                    onPageChanged: _handlePageChanged,
                    itemBuilder: (context, index) {
                      return GestureDetector(
                        onTap: () => _openFullscreen(index),
                        child: Center(
                          child: widget.buildImageViewer(widget.imagens[index]),
                        ),
                      );
                    },
                  )
                : GestureDetector(
                    onTap: () => _openFullscreen(0),
                    child: Center(
                      child: widget.buildImageViewer(widget.imagens.first),
                    ),
                  ),
          ),
        ),
      ),
    );

    final expandButton = Positioned(
      key: const ValueKey('carousel-expand-button'),
      top: 8,
      right: 8,
      child: FocusTraversalOrder(
        order: const NumericFocusOrder(4),
        child: _CarouselOverlayButton(
          key: const ValueKey('carousel-expand-overlay-button'),
          focusNode: _expandFocusNode,
          semanticsLabel: 'Ampliar imagem',
          tooltip: 'Ampliar imagem',
          isCircle: false,
          backgroundColor: const Color(0xB30F172A),
          onPressed: () => _openFullscreen(hasMultipleImages ? activeIndex : 0),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.fullscreen, color: Colors.white, size: 16),
                SizedBox(width: 4),
                Text(
                  'Ampliar',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return FocusTraversalGroup(
      policy: OrderedTraversalPolicy(),
      child: DecoratedBox(
        key: const ValueKey('carousel-photo-focus-ring'),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          boxShadow: hasPhotoFocus
              ? const [
                  BoxShadow(
                    color: Color(0xCC93C5FD),
                    blurRadius: 0,
                    spreadRadius: 2,
                  ),
                ]
              : null,
        ),
        child: DecoratedBox(
          key: const ValueKey('carousel-photo-focus-border'),
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: hasPhotoFocus
                ? Border.all(
                    color: const Color(0xFF93C5FD),
                    width: 2.5,
                  )
                : null,
          ),
          child: Container(
            height: 230,
            width: double.infinity,
            decoration: BoxDecoration(
              color: colors.background,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borderColor),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
            children: [
              photoLayer,
              if (hasMultipleImages && activeIndex > 0 && controller != null)
                Positioned(
                  key: const ValueKey('carousel-prev-button'),
                  left: 8,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: FocusTraversalOrder(
                      order: const NumericFocusOrder(2),
                      child: _CarouselOverlayButton(
                        key: const ValueKey('carousel-prev-overlay-button'),
                        focusNode: _prevFocusNode,
                        semanticsLabel: 'Imagem anterior',
                        tooltip: 'Imagem anterior',
                        backgroundColor: const Color(0xB30F172A),
                        onPressed: () {
                          controller.previousPage(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeInOut,
                          );
                        },
                        child: const Padding(
                          padding: EdgeInsets.all(6),
                          child: Icon(
                            Icons.chevron_left,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (hasMultipleImages &&
                  activeIndex < widget.imagens.length - 1 &&
                  controller != null)
                Positioned(
                  key: const ValueKey('carousel-next-button'),
                  right: 8,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: FocusTraversalOrder(
                      order: const NumericFocusOrder(3),
                      child: _CarouselOverlayButton(
                        key: const ValueKey('carousel-next-overlay-button'),
                        focusNode: _nextFocusNode,
                        semanticsLabel: 'Próxima imagem',
                        tooltip: 'Próxima imagem',
                        backgroundColor: const Color(0xB30F172A),
                        onPressed: () {
                          controller.nextPage(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeInOut,
                          );
                        },
                        child: const Padding(
                          padding: EdgeInsets.all(6),
                          child: Icon(
                            Icons.chevron_right,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              expandButton,
              if (hasMultipleImages)
                Positioned(
                  key: const ValueKey('carousel-indicator'),
                  bottom: 8,
                  left: 8,
                  right: 8,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xCC0F172A),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.imagens.length > 10
                                ? '${activeIndex + 1} / ${widget.imagens.length}'
                                : '${activeIndex + 1}/${widget.imagens.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (widget.imagens.length <= 10) ...[
                            const SizedBox(width: 6),
                            ...List.generate(
                              widget.imagens.length,
                              (index) => Container(
                                width: 6,
                                height: 6,
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: activeIndex == index
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.4),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        ),
      ),
    );
  }
}

class _FullscreenImageViewer extends StatefulWidget {
  final List<String> imagens;
  final int initialIndex;
  final Widget Function(String imageUrl) buildImageViewer;

  const _FullscreenImageViewer({
    required this.imagens,
    required this.initialIndex,
    required this.buildImageViewer,
  });

  @override
  State<_FullscreenImageViewer> createState() => _FullscreenImageViewerState();
}

class _FullscreenImageViewerState extends State<_FullscreenImageViewer> {
  late final PageController _fullController = PageController(
    initialPage: widget.initialIndex,
  );
  late int _currentFullIdx = widget.initialIndex;
  final FocusNode _closeFocusNode = FocusNode(
    debugLabel: 'Fechar visualizador',
  );
  final FocusNode _prevFocusNode = FocusNode(
    debugLabel: 'Imagem anterior (visualizador)',
  );
  final FocusNode _nextFocusNode = FocusNode(
    debugLabel: 'Próxima imagem (visualizador)',
  );

  @override
  void dispose() {
    _fullController.dispose();
    _closeFocusNode.dispose();
    _prevFocusNode.dispose();
    _nextFocusNode.dispose();
    super.dispose();
  }

  void _handlePageChanged(int idx) {
    final prevDisappearing = idx <= 0 && _prevFocusNode.hasFocus;
    final nextDisappearing =
        idx >= widget.imagens.length - 1 && _nextFocusNode.hasFocus;
    if (prevDisappearing || nextDisappearing) {
      _closeFocusNode.requestFocus();
    }
    setState(() {
      _currentFullIdx = idx;
    });
  }

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(
      policy: OrderedTraversalPolicy(),
      child: Stack(
        children: [
          PageView.builder(
            controller: _fullController,
            itemCount: widget.imagens.length,
            onPageChanged: _handlePageChanged,
            itemBuilder: (context, index) {
              return InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Center(
                  child: widget.buildImageViewer(widget.imagens[index]),
                ),
              );
            },
          ),
          // Botão de fechar superior
          Positioned(
            key: const ValueKey('viewer-close-button'),
            top: 24,
            right: 24,
            child: FocusTraversalOrder(
              order: const NumericFocusOrder(3),
              child: _CarouselOverlayButton(
                key: const ValueKey('viewer-close-overlay-button'),
                focusNode: _closeFocusNode,
                semanticsLabel: 'Fechar visualizador',
                tooltip: 'Fechar visualizador',
                onPressed: () => Navigator.of(context).pop(),
                child: const Padding(
                  padding: EdgeInsets.all(10),
                  child: Icon(Icons.close, color: Colors.white, size: 24),
                ),
              ),
            ),
          ),
          // Contador e controles se houver múltiplas fotos
          if (widget.imagens.length > 1) ...[
            if (_currentFullIdx > 0)
              Positioned(
                key: const ValueKey('viewer-prev-button'),
                left: 16,
                top: 0,
                bottom: 0,
                child: Center(
                  child: FocusTraversalOrder(
                    order: const NumericFocusOrder(1),
                    child: _CarouselOverlayButton(
                      key: const ValueKey('viewer-prev-overlay-button'),
                      focusNode: _prevFocusNode,
                      semanticsLabel: 'Imagem anterior',
                      tooltip: 'Imagem anterior',
                      onPressed: () => _fullController.previousPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                      ),
                      child: const Padding(
                        padding: EdgeInsets.all(12),
                        child: Icon(
                          Icons.chevron_left,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (_currentFullIdx < widget.imagens.length - 1)
              Positioned(
                key: const ValueKey('viewer-next-button'),
                right: 16,
                top: 0,
                bottom: 0,
                child: Center(
                  child: FocusTraversalOrder(
                    order: const NumericFocusOrder(2),
                    child: _CarouselOverlayButton(
                      key: const ValueKey('viewer-next-overlay-button'),
                      focusNode: _nextFocusNode,
                      semanticsLabel: 'Próxima imagem',
                      tooltip: 'Próxima imagem',
                      onPressed: () => _fullController.nextPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                      ),
                      child: const Padding(
                        padding: EdgeInsets.all(12),
                        child: Icon(
                          Icons.chevron_right,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              key: const ValueKey('viewer-counter'),
              bottom: 24,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xCC0F172A),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Text(
                    '${_currentFullIdx + 1} de ${widget.imagens.length}',
                    style: context.tfTypography.labelSmall.copyWith(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CarouselOverlayButton extends StatefulWidget {
  final String semanticsLabel;
  final String tooltip;
  final VoidCallback onPressed;
  final Widget child;
  final bool isCircle;
  final Color backgroundColor;
  final FocusNode? focusNode;

  const _CarouselOverlayButton({
    super.key,
    required this.semanticsLabel,
    required this.tooltip,
    required this.onPressed,
    required this.child,
    this.isCircle = true,
    this.backgroundColor = const Color(0xCC0F172A),
    this.focusNode,
  });

  @override
  State<_CarouselOverlayButton> createState() => _CarouselOverlayButtonState();
}

class _CarouselOverlayButtonState extends State<_CarouselOverlayButton> {
  FocusNode? _internalFocusNode;
  bool _hasFocus = false;

  FocusNode get _effectiveFocusNode =>
      widget.focusNode ??
      (_internalFocusNode ??= FocusNode(debugLabel: widget.semanticsLabel));

  @override
  void initState() {
    super.initState();
    final node = _effectiveFocusNode;
    _hasFocus = node.hasFocus;
    node.addListener(_handleFocusNodeChanged);
  }

  @override
  void didUpdateWidget(covariant _CarouselOverlayButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      final oldNode = oldWidget.focusNode ?? _internalFocusNode;
      oldNode?.removeListener(_handleFocusNodeChanged);
      if (oldWidget.focusNode == null && widget.focusNode != null) {
        _internalFocusNode?.dispose();
        _internalFocusNode = null;
      }
      final newNode = _effectiveFocusNode;
      _hasFocus = newNode.hasFocus;
      newNode.addListener(_handleFocusNodeChanged);
    }
  }

  void _handleFocusNodeChanged() {
    final focused = _effectiveFocusNode.hasFocus;
    if (_hasFocus != focused && mounted) {
      setState(() => _hasFocus = focused);
    }
  }

  @override
  void dispose() {
    final node = widget.focusNode ?? _internalFocusNode;
    node?.removeListener(_handleFocusNodeChanged);
    _internalFocusNode?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isFocused = _effectiveFocusNode.hasFocus;
    final borderSide = isFocused
        ? const BorderSide(color: Color(0xFF93C5FD), width: 2.5)
        : const BorderSide(color: Colors.white24, width: 1);
    final shape = widget.isCircle
        ? CircleBorder(side: borderSide)
        : RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: borderSide,
          );

    return Semantics(
      button: true,
      label: widget.semanticsLabel,
      focused: isFocused,
      child: Tooltip(
        message: widget.tooltip,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: widget.isCircle ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: widget.isCircle ? null : BorderRadius.circular(20),
            boxShadow: isFocused
                ? const [
                    BoxShadow(
                      color: Color(0xCC93C5FD),
                      blurRadius: 0,
                      spreadRadius: 2,
                    ),
                  ]
                : null,
          ),
          child: Material(
            color: widget.backgroundColor,
            shape: shape,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              focusNode: _effectiveFocusNode,
              customBorder: widget.isCircle
                  ? const CircleBorder()
                  : RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
              focusColor: Colors.white30,
              hoverColor: Colors.white24,
              onFocusChange: (focused) {
                if (_hasFocus != focused && mounted) {
                  setState(() => _hasFocus = focused);
                }
              },
              onTap: widget.onPressed,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}




