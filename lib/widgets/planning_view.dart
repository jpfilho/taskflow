import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/task.dart';
import '../services/task_service.dart';
import '../utils/responsive.dart';

class PlanningView extends StatelessWidget {
  final TaskService? taskService;
  final List<Task>? filteredTasks; // Tarefas já filtradas (opcional)
  final Future<List<Task>> Function()? tasksLoader;
  final DateTime Function()? nowProvider;

  const PlanningView({
    super.key,
    this.taskService,
    this.filteredTasks,
    this.tasksLoader,
    this.nowProvider,
  }) : assert(
         taskService != null || filteredTasks != null || tasksLoader != null,
         'PlanningView requer taskService, filteredTasks ou tasksLoader.',
       );

  DateTime _now() => nowProvider?.call() ?? DateTime.now();

  /// Identifica exclusivamente o tema Claro (excluindo Escuro e AXIA).
  bool _isLightThemeOnly(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) {
      return false;
    }
    final tfExt = theme.extension<TaskFlowThemeExtension>();
    if (tfExt == null) {
      return true;
    }
    final colors = tfExt.colors;
    final isAxia = colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        colors.textPrimary == TFPrimitiveColors.axiaNavy;
    return !isAxia;
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);

    // Se filteredTasks foi fornecido, usar diretamente
    if (filteredTasks != null) {
      return _buildContent(context, filteredTasks!, isMobile);
    }

    final Future<List<Task>> future = tasksLoader != null
        ? tasksLoader!()
        : (taskService != null
            ? taskService!.getAllTasks()
            : Future<List<Task>>.value(const <Task>[]));

    return FutureBuilder<List<Task>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Erro: ${snapshot.error}'),
            ),
          );
        }
        final tasks = snapshot.data ?? [];
        return _buildContent(context, tasks, isMobile);
      },
    );
  }

  Widget _buildContent(BuildContext context, List<Task> tasks, bool isMobile) {
    if (_isLightThemeOnly(context)) {
      return _buildLightContent(context, tasks, isMobile);
    }
    return _buildLegacyContent(context, tasks, isMobile);
  }

  // ---------------------------------------------------------------------------
  // Tema Claro evoluído (TFDS + identidade navy + leitura em telas estreitas)
  // ---------------------------------------------------------------------------

  Widget _buildLightContent(
    BuildContext context,
    List<Task> tasks,
    bool isMobile,
  ) {
    final colors = context.tfColors;
    final upcomingTasks = _getUpcomingTasks(tasks);
    final overdueTasks = _getOverdueTasks(tasks);

    return DecoratedBox(
      key: const ValueKey('planning_light_surface'),
      decoration: BoxDecoration(color: colors.background),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : MediaQuery.sizeOf(context).width;
          final textScale =
              MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 3.0);
          final effectiveWidth = maxWidth / textScale;

          final isCompact = isMobile || maxWidth < 600 || effectiveWidth < 400;
          final isVeryCompact = maxWidth < 360 || effectiveWidth < 220;
          final stackSummary = maxWidth < 480 || effectiveWidth < 340;
          final isNarrowCard = maxWidth < 560 || effectiveWidth < 400;

          final horizontalPadding =
              isVeryCompact ? 12.0 : (isCompact ? 14.0 : 24.0);
          final verticalPadding =
              isVeryCompact ? 12.0 : (isCompact ? 16.0 : 24.0);

          return SingleChildScrollView(
            key: const ValueKey('planning_view_scroll'),
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: verticalPadding,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildLightHeader(
                  context,
                  'Planejamento e Próximas Atividades',
                  isCompact: isCompact,
                  isVeryCompact: isVeryCompact,
                ),
                SizedBox(height: isVeryCompact ? 14 : 20),
                _buildLightPlanningSummary(
                  context,
                  tasks,
                  overdueCount: overdueTasks.length,
                  upcomingCount: upcomingTasks.length,
                  stackSummary: stackSummary,
                  isCompact: isCompact,
                  isVeryCompact: isVeryCompact,
                ),
                SizedBox(height: isVeryCompact ? 18 : 24),
                if (overdueTasks.isNotEmpty) ...[
                  _buildLightSectionTitle(
                    context,
                    key: const ValueKey('planning_light_section_overdue'),
                    title: 'Atrasadas',
                    count: overdueTasks.length,
                    icon: Icons.warning_amber_rounded,
                    accentColor: colors.danger,
                    badgeBg: TFPrimitiveColors.red50,
                    badgeBorder: TFPrimitiveColors.red100,
                    badgeTextColor: TFPrimitiveColors.red700,
                    isCompact: isCompact,
                    isVeryCompact: isVeryCompact,
                  ),
                  const SizedBox(height: 12),
                  _buildLightTasksList(
                    context,
                    overdueTasks,
                    isOverdue: true,
                    isNarrowCard: isNarrowCard,
                    isVeryCompact: isVeryCompact,
                  ),
                  SizedBox(height: isVeryCompact ? 18 : 24),
                ],
                _buildLightSectionTitle(
                  context,
                  key: const ValueKey('planning_light_section_upcoming'),
                  title: 'Próximas Atividades',
                  count: upcomingTasks.length,
                  icon: Icons.event_note_rounded,
                  accentColor: TFPrimitiveColors.navy800,
                  badgeBg: TFPrimitiveColors.navy50,
                  badgeBorder: TFPrimitiveColors.navy100,
                  badgeTextColor: TFPrimitiveColors.navy800,
                  isCompact: isCompact,
                  isVeryCompact: isVeryCompact,
                ),
                const SizedBox(height: 12),
                _buildLightTasksList(
                  context,
                  upcomingTasks,
                  isOverdue: false,
                  isNarrowCard: isNarrowCard,
                  isVeryCompact: isVeryCompact,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildLightHeader(
    BuildContext context,
    String title, {
    required bool isCompact,
    required bool isVeryCompact,
  }) {
    final colors = context.tfColors;

    final iconBadge = Container(
      padding: EdgeInsets.all(isVeryCompact ? 8 : (isCompact ? 10 : 12)),
      decoration: BoxDecoration(
        color: TFPrimitiveColors.navy800,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        Icons.calendar_today_rounded,
        color: colors.primaryForeground,
        size: isVeryCompact ? 18 : (isCompact ? 22 : 24),
      ),
    );

    final titleWidget = Text(
      title,
      style: TextStyle(
        fontSize: isVeryCompact ? 16 : (isCompact ? 18 : 22),
        fontWeight: FontWeight.w700,
        color: TFPrimitiveColors.navy800,
        height: 1.25,
      ),
    );

    return Container(
      key: const ValueKey('planning_light_header'),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: TFPrimitiveColors.navy900.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Stack(
          children: [
            const Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 4,
              child: ColoredBox(color: TFPrimitiveColors.navy800),
            ),
            SizedBox(
              width: double.infinity,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  isVeryCompact ? 16 : (isCompact ? 18 : 22),
                  isVeryCompact ? 12 : 16,
                  isVeryCompact ? 12 : (isCompact ? 16 : 20),
                  isVeryCompact ? 12 : 16,
                ),
                child: isVeryCompact
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          iconBadge,
                          const SizedBox(height: 10),
                          titleWidget,
                        ],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          iconBadge,
                          SizedBox(width: isCompact ? 12 : 16),
                          Expanded(child: titleWidget),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLightPlanningSummary(
    BuildContext context,
    List<Task> tasks, {
    required int overdueCount,
    required int upcomingCount,
    required bool stackSummary,
    required bool isCompact,
    required bool isVeryCompact,
  }) {
    final colors = context.tfColors;
    final thisWeek = _getTasksThisWeek(tasks);
    final thisMonth = _getTasksThisMonth(tasks);

    final weekCard = _buildLightSummaryCard(
      key: const ValueKey('planning_light_summary_week'),
      title: 'Esta Semana',
      value: thisWeek.length.toString(),
      icon: Icons.today_rounded,
      accentColor: TFPrimitiveColors.navy800,
      backgroundColor: TFPrimitiveColors.navy50,
      borderColor: TFPrimitiveColors.navy100,
      textSecondary: colors.textSecondary,
      horizontalLayout: stackSummary,
      isVeryCompact: isVeryCompact,
    );

    final monthCard = _buildLightSummaryCard(
      key: const ValueKey('planning_light_summary_month'),
      title: 'Este Mês',
      value: thisMonth.length.toString(),
      icon: Icons.calendar_month_rounded,
      accentColor: TFPrimitiveColors.green700,
      backgroundColor: TFPrimitiveColors.green50,
      borderColor: TFPrimitiveColors.green100,
      textSecondary: colors.textSecondary,
      horizontalLayout: stackSummary,
      isVeryCompact: isVeryCompact,
    );

    return Container(
      key: const ValueKey('planning_light_summary'),
      padding: EdgeInsets.all(isVeryCompact ? 12 : (isCompact ? 16 : 20)),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: TFPrimitiveColors.navy900.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(
                Icons.insights_rounded,
                color: TFPrimitiveColors.navy800,
                size: isVeryCompact ? 18 : 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Resumo do Planejamento',
                  style: TextStyle(
                    fontSize: isVeryCompact ? 15 : (isCompact ? 16 : 17),
                    fontWeight: FontWeight.w700,
                    color: TFPrimitiveColors.navy800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (overdueCount > 0)
                _buildLightPill(
                  label: '$overdueCount em atraso',
                  backgroundColor: TFPrimitiveColors.red50,
                  borderColor: TFPrimitiveColors.red100,
                  textColor: TFPrimitiveColors.red700,
                  fontSize: isVeryCompact ? 11 : 11.5,
                ),
              _buildLightPill(
                label: '$upcomingCount nos próximos 30 dias',
                backgroundColor: TFPrimitiveColors.navy50,
                borderColor: TFPrimitiveColors.navy100,
                textColor: TFPrimitiveColors.navy800,
                fontSize: isVeryCompact ? 11 : 11.5,
              ),
            ],
          ),
          SizedBox(height: isVeryCompact ? 12 : 16),
          if (stackSummary)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                weekCard,
                const SizedBox(height: 10),
                monthCard,
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: weekCard),
                const SizedBox(width: 12),
                Expanded(child: monthCard),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildLightPill({
    required String label,
    required Color backgroundColor,
    required Color borderColor,
    required Color textColor,
    required double fontSize,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
      ),
    );
  }

  Widget _buildLightSummaryCard({
    required Key key,
    required String title,
    required String value,
    required IconData icon,
    required Color accentColor,
    required Color backgroundColor,
    required Color borderColor,
    required Color textSecondary,
    required bool horizontalLayout,
    required bool isVeryCompact,
  }) {
    final iconBox = Container(
      padding: EdgeInsets.all(horizontalLayout ? 8 : 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Icon(
        icon,
        color: accentColor,
        size: isVeryCompact ? 20 : (horizontalLayout ? 22 : 24),
      ),
    );

    return Container(
      key: key,
      padding: EdgeInsets.symmetric(
        horizontal: isVeryCompact ? 12 : 16,
        vertical: isVeryCompact ? 12 : 14,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          iconBox,
          SizedBox(width: isVeryCompact ? 10 : 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: horizontalLayout
                  ? [
                      Text(
                        value,
                        style: TextStyle(
                          fontSize: isVeryCompact ? 20 : 22,
                          fontWeight: FontWeight.w800,
                          color: accentColor,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: isVeryCompact ? 12 : 13,
                          fontWeight: FontWeight.w600,
                          color: textSecondary,
                        ),
                      ),
                    ]
                  : [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: textSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        value,
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: accentColor,
                          height: 1.1,
                        ),
                      ),
                    ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLightSectionTitle(
    BuildContext context, {
    required Key key,
    required String title,
    required int count,
    required IconData icon,
    required Color accentColor,
    required Color badgeBg,
    required Color badgeBorder,
    required Color badgeTextColor,
    required bool isCompact,
    required bool isVeryCompact,
  }) {
    return Row(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 4,
          height: isVeryCompact ? 20 : 24,
          decoration: BoxDecoration(
            color: accentColor,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 10),
        Icon(icon, color: accentColor, size: isVeryCompact ? 18 : 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: isVeryCompact ? 15 : (isCompact ? 17 : 19),
              fontWeight: FontWeight.w700,
              color: accentColor,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: badgeBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: badgeBorder),
          ),
          child: Text(
            count.toString(),
            style: TextStyle(
              fontSize: isVeryCompact ? 11.5 : 12,
              fontWeight: FontWeight.w700,
              color: badgeTextColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLightTasksList(
    BuildContext context,
    List<Task> tasks, {
    required bool isOverdue,
    required bool isNarrowCard,
    required bool isVeryCompact,
  }) {
    final colors = context.tfColors;

    if (tasks.isEmpty) {
      return Container(
        padding: EdgeInsets.all(isVeryCompact ? 16 : 24),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.borderSubtle),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: TFPrimitiveColors.navy50,
                shape: BoxShape.circle,
                border: Border.all(color: TFPrimitiveColors.navy100),
              ),
              child: const Icon(
                Icons.event_available_outlined,
                color: TFPrimitiveColors.navy800,
                size: 22,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Nenhuma atividade encontrada',
              style: TextStyle(
                fontSize: isVeryCompact ? 13 : 14,
                fontWeight: FontWeight.w500,
                color: colors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: tasks.take(5).map((task) {
        return _buildLightTaskCard(
          context,
          task,
          isOverdue: isOverdue,
          isNarrowCard: isNarrowCard,
          isVeryCompact: isVeryCompact,
        );
      }).toList(),
    );
  }

  Widget _buildLightTaskCard(
    BuildContext context,
    Task task, {
    required bool isOverdue,
    required bool isNarrowCard,
    required bool isVeryCompact,
  }) {
    final colors = context.tfColors;
    final daysUntil = task.dataInicio.difference(_now()).inDays;
    final deadlineLabel = daysUntil < 0
        ? '${daysUntil.abs()}d atrasado'
        : daysUntil == 0
            ? 'Hoje'
            : '$daysUntil dias';

    final barColor = isOverdue ? colors.danger : TFPrimitiveColors.navy800;
    final badgeBg =
        isOverdue ? TFPrimitiveColors.red50 : TFPrimitiveColors.navy50;
    final badgeBorder =
        isOverdue ? TFPrimitiveColors.red100 : TFPrimitiveColors.navy100;
    final badgeTextColor =
        isOverdue ? TFPrimitiveColors.red700 : TFPrimitiveColors.navy800;

    final badge = Container(
      padding: EdgeInsets.symmetric(
        horizontal: isVeryCompact ? 10 : 12,
        vertical: isVeryCompact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: badgeBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: badgeBorder),
      ),
      child: Text(
        deadlineLabel,
        style: TextStyle(
          fontSize: isVeryCompact ? 11 : 12,
          color: badgeTextColor,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    final dateText =
        '${task.dataInicio.day}/${task.dataInicio.month}/${task.dataInicio.year}';
    final hasExecutor = task.executor.trim().isNotEmpty;

    final metaRow = Wrap(
      spacing: isNarrowCard ? 12 : 16,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.calendar_today_outlined,
              size: 14,
              color: colors.textSecondary,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                dateText,
                style: TextStyle(
                  fontSize: isVeryCompact ? 11.5 : 12.5,
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        if (hasExecutor)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.person_outline,
                size: 14,
                color: colors.textSecondary,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  task.executor,
                  style: TextStyle(
                    fontSize: isVeryCompact ? 11.5 : 12.5,
                    color: colors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: isNarrowCard ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
      ],
    );

    final Widget cardContent = isNarrowCard
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              badge,
              const SizedBox(height: 8),
              Text(
                task.tarefa,
                style: TextStyle(
                  fontSize: isVeryCompact ? 13.5 : 14.5,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                  height: 1.3,
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 10),
              metaRow,
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.tarefa,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                        height: 1.3,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    metaRow,
                  ],
                ),
              ),
              const SizedBox(width: 16),
              badge,
            ],
          );

    return Container(
      key: ValueKey('planning_light_task_card_${task.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: TFPrimitiveColors.navy900.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 4,
              child: ColoredBox(color: barColor),
            ),
            SizedBox(
              width: double.infinity,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  isNarrowCard ? 16 : 20,
                  isNarrowCard ? 12 : 16,
                  isNarrowCard ? 12 : 16,
                  isNarrowCard ? 12 : 16,
                ),
                child: cardContent,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Temas Escuro e AXIA preservados (paridade com checkpoint 9d5af11)
  // ---------------------------------------------------------------------------

  Widget _buildLegacyContent(BuildContext context, List<Task> tasks, bool isMobile) {
    final upcomingTasks = _getUpcomingTasks(tasks);
    final overdueTasks = _getOverdueTasks(tasks);

    return SingleChildScrollView(
      key: const ValueKey('planning_view_scroll'),
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(context, 'Planejamento e Próximas Atividades', isMobile),
          const SizedBox(height: 20),
          if (overdueTasks.isNotEmpty) ...[
            _buildSectionTitle('⚠️ Atrasadas', isMobile, Colors.red),
            const SizedBox(height: 12),
            _buildTasksList(context, overdueTasks, isMobile, Colors.red),
            const SizedBox(height: 24),
          ],
          _buildSectionTitle(
            '📅 Próximas Atividades',
            isMobile,
            Theme.of(context).brightness == Brightness.dark
                ? context.tfColors.primary
                : const Color(0xFF1E3A5F),
          ),
          const SizedBox(height: 12),
          _buildTasksList(context, upcomingTasks, isMobile, Colors.blue),
          const SizedBox(height: 24),
          _buildPlanningSummary(context, tasks, isMobile),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, String title, bool isMobile) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark ? colors.primary : const Color(0xFF1E3A5F),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.calendar_today, color: Colors.white, size: 28),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: isMobile ? 20 : 24,
              fontWeight: FontWeight.bold,
              color: isDark ? colors.textPrimary : const Color(0xFF1E3A5F),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionTitle(String title, bool isMobile, Color color) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 24,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: isMobile ? 18 : 22,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTasksList(BuildContext context, List<Task> tasks, bool isMobile, Color accentColor) {
    final colors = context.tfColors;
    if (tasks.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: Text(
              'Nenhuma atividade encontrada',
              style: TextStyle(color: colors.textSecondary),
            ),
          ),
        ),
      );
    }

    return Column(
      children: tasks.take(5).map((task) {
        return _buildTaskCard(context, task, isMobile, accentColor);
      }).toList(),
    );
  }

  Widget _buildTaskCard(BuildContext context, Task task, bool isMobile, Color accentColor) {
    final daysUntil = task.dataInicio.difference(_now()).inDays;
    final colors = context.tfColors;

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 12 : 16),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 60,
              decoration: BoxDecoration(
                color: accentColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                            '${task.dataInicio.day}/${task.dataInicio.month}/${task.dataInicio.year}',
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
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                daysUntil < 0
                    ? '${daysUntil.abs()}d atrasado'
                    : daysUntil == 0
                        ? 'Hoje'
                        : '$daysUntil dias',
                style: TextStyle(
                  fontSize: isMobile ? 11 : 12,
                  color: accentColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlanningSummary(BuildContext context, List<Task> tasks, bool isMobile) {
    final thisWeek = _getTasksThisWeek(tasks);
    final thisMonth = _getTasksThisMonth(tasks);
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 16 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Resumo do Planejamento',
              style: TextStyle(
                fontSize: isMobile ? 16 : 18,
                fontWeight: FontWeight.bold,
                color: isDark ? colors.textPrimary : const Color(0xFF1E3A5F),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _buildSummaryCard(
                    context,
                    'Esta Semana',
                    thisWeek.length.toString(),
                    Icons.today,
                    Colors.blue,
                    isMobile,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildSummaryCard(
                    context,
                    'Este Mês',
                    thisMonth.length.toString(),
                    Icons.calendar_month,
                    Colors.green,
                    isMobile,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard(
    BuildContext context,
    String title,
    String value,
    IconData icon,
    Color color,
    bool isMobile,
  ) {
    return Container(
      padding: EdgeInsets.all(isMobile ? 12 : 16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: isMobile ? 28 : 32),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: isMobile ? 24 : 28,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              fontSize: isMobile ? 11 : 12,
              color: context.tfColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Regras operacionais de classificação e ordenação (preservadas)
  // ---------------------------------------------------------------------------

  List<Task> _getUpcomingTasks(List<Task> tasks) {
    final now = _now();
    final filtered = tasks.where((task) {
      return task.dataInicio.isAfter(now) &&
          task.dataInicio.isBefore(now.add(const Duration(days: 30))) &&
          task.status != 'CONC';
    }).toList();
    // Criar lista mutável para ordenação
    final sorted = List<Task>.from(filtered);
    sorted.sort((a, b) => a.dataInicio.compareTo(b.dataInicio));
    return sorted;
  }

  List<Task> _getOverdueTasks(List<Task> tasks) {
    final now = _now();
    final filtered = tasks.where((task) {
      return task.dataFim.isBefore(now) && task.status != 'CONC';
    }).toList();
    // Criar lista mutável para ordenação
    final sorted = List<Task>.from(filtered);
    sorted.sort((a, b) => a.dataFim.compareTo(b.dataFim));
    return sorted;
  }

  List<Task> _getTasksThisWeek(List<Task> tasks) {
    final now = _now();
    final weekEnd = now.add(const Duration(days: 7));
    return tasks.where((task) {
      return task.dataInicio.isAfter(now) && task.dataInicio.isBefore(weekEnd);
    }).toList();
  }

  List<Task> _getTasksThisMonth(List<Task> tasks) {
    final now = _now();
    final monthEnd = DateTime(now.year, now.month + 1, 1);
    return tasks.where((task) {
      return task.dataInicio.isAfter(now) && task.dataInicio.isBefore(monthEnd);
    }).toList();
  }
}

