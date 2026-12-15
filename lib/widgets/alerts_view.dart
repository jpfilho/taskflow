import 'package:flutter/material.dart';
import '../models/task.dart';
import '../services/task_service.dart';
import '../utils/responsive.dart';
import '../design_system/taskflow_design_system.dart';

class AlertsView extends StatelessWidget {
  final TaskService? taskService;
  final List<Task>? filteredTasks;
  final DateTime? referenceNow;

  const AlertsView({
    super.key,
    this.taskService,
    this.filteredTasks,
    this.referenceNow,
  }) : assert(
         taskService != null || filteredTasks != null,
         'Informe taskService ou filteredTasks.',
       );

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);

    if (filteredTasks != null) {
      final tasks = filteredTasks!;
      final alerts = _generateAlerts(tasks);
      return _buildContent(context, alerts, isMobile);
    }

    final service = taskService;
    if (service == null) {
      final alerts = _generateAlerts(const []);
      return _buildContent(context, alerts, isMobile);
    }

    return FutureBuilder<List<Task>>(
      future: service.getAllTasks(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: TFLoading(message: 'Carregando alertas...'),
          );
        }
        if (snapshot.hasError) {
          return Center(
            child: TFEmptyState(
              icon: Icons.error_outline,
              title: 'Erro ao carregar alertas',
              description: '${snapshot.error}',
            ),
          );
        }
        final tasks = snapshot.data ?? [];
        final alerts = _generateAlerts(tasks);
        return _buildContent(context, alerts, isMobile);
      },
    );
  }

  bool _isTaskFlowLightTheme(BuildContext context) {
    final isBrightnessLight = Theme.of(context).brightness == Brightness.light;
    final colors = context.tfColors;
    final isAxia =
        colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        colors.textPrimary == TFPrimitiveColors.axiaNavy;
    return isBrightnessLight && !isAxia;
  }

  int _summaryColumns(double maxWidth, double textScale) {
    if (maxWidth < 360 && textScale >= 1.75) {
      return 1;
    }
    if (maxWidth < 260) {
      return 1;
    }
    if (maxWidth >= 900 || (maxWidth >= 760 && textScale <= 1.2)) {
      return 4;
    }
    return 2;
  }

  bool _isCompactHeader(double maxWidth, double textScale) {
    return maxWidth < 560 || (maxWidth < 720 && textScale >= 1.4);
  }

  bool _isCompactCard(double maxWidth, double textScale) {
    return maxWidth < 400 || (maxWidth < 520 && textScale >= 1.5);
  }

  Widget _buildContent(
    BuildContext context,
    Map<String, dynamic> alerts,
    bool isMobile,
  ) {
    final colors = context.tfColors;
    final isLight = _isTaskFlowLightTheme(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    final critical = alerts['critical'] as List<Alert>;
    final warnings = alerts['warnings'] as List<Alert>;
    final info = alerts['info'] as List<Alert>;

    final dangerColor = isLight ? TFPrimitiveColors.red600 : colors.danger;
    final warningColor = isLight ? TFPrimitiveColors.amber700 : colors.warning;
    final infoColor = isLight ? TFPrimitiveColors.blue600 : colors.info;

    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontalPadding = isMobile ? 12.0 : 20.0;
        final rawContentWidth = constraints.maxWidth - (horizontalPadding * 2);
        final contentWidth = rawContentWidth < 160.0 ? 160.0 : rawContentWidth;
        final isCompactHeader = _isCompactHeader(contentWidth, textScale);
        final isCompactCard = _isCompactCard(contentWidth, textScale);
        final summaryColumns = _summaryColumns(contentWidth, textScale);

        return SingleChildScrollView(
          key: const ValueKey('alerts_scroll_view'),
          padding: EdgeInsets.all(horizontalPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(
                context,
                'Alertas e Notificações',
                isMobile,
                critical.length,
                isLight: isLight,
                isCompactHeader: isCompactHeader,
              ),
              const SizedBox(height: 20),
              _buildAlertSummary(
                context,
                criticalCount: critical.length,
                warningsCount: warnings.length,
                infoCount: info.length,
                isMobile: isMobile,
                isLight: isLight,
                columns: summaryColumns,
                dangerColor: dangerColor,
                warningColor: warningColor,
                infoColor: infoColor,
              ),
              const SizedBox(height: 24),
              _buildSectionTitle(
                context,
                'Alertas Críticos',
                isMobile,
                dangerColor,
                Icons.error_outline,
                count: critical.length,
                isLight: isLight,
                sectionKey: const ValueKey('alerts_section_critical'),
              ),
              const SizedBox(height: 12),
              _buildAlertsList(
                context,
                critical,
                isMobile,
                dangerColor,
                isLight: isLight,
                isCompactCard: isCompactCard,
                listKey: const ValueKey('alerts_list_critical'),
              ),
              const SizedBox(height: 24),
              _buildSectionTitle(
                context,
                'Avisos Importantes',
                isMobile,
                warningColor,
                Icons.warning_amber_rounded,
                count: warnings.length,
                isLight: isLight,
                sectionKey: const ValueKey('alerts_section_warnings'),
              ),
              const SizedBox(height: 12),
              _buildAlertsList(
                context,
                warnings,
                isMobile,
                warningColor,
                isLight: isLight,
                isCompactCard: isCompactCard,
                listKey: const ValueKey('alerts_list_warnings'),
              ),
              const SizedBox(height: 24),
              _buildSectionTitle(
                context,
                'Informações',
                isMobile,
                infoColor,
                Icons.info_outline,
                count: info.length,
                isLight: isLight,
                sectionKey: const ValueKey('alerts_section_info'),
              ),
              const SizedBox(height: 12),
              _buildAlertsList(
                context,
                info,
                isMobile,
                infoColor,
                isLight: isLight,
                isCompactCard: isCompactCard,
                listKey: const ValueKey('alerts_list_info'),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(
    BuildContext context,
    String title,
    bool isMobile,
    int criticalCount, {
    required bool isLight,
    required bool isCompactHeader,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    final badge = criticalCount > 0
        ? FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: TFStatusBadge(
              label: '$criticalCount crítico(s)',
              severity: TFStatusSeverity.danger,
            ),
          )
        : null;

    if (isLight) {
      final iconContainer = Container(
        padding: EdgeInsets.all(isCompactHeader ? 10 : 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(TFRadius.r8),
          border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
        ),
        child: Icon(
          Icons.notifications_active,
          color: colors.textInverse,
          size: isCompactHeader ? 22 : 26,
        ),
      );

      final titleText = Text(
        title,
        style: (isMobile ? typography.sectionTitle : typography.pageTitle)
            .copyWith(color: colors.textInverse, fontWeight: FontWeight.w700),
      );

      final subtitleText = Text(
        'Monitoramento operacional de criticidade, prazos e pendências',
        style: typography.caption.copyWith(color: TFPrimitiveColors.navy100),
      );

      return Container(
        key: const ValueKey('alerts_header'),
        padding: EdgeInsets.all(isCompactHeader ? 14 : 18),
        decoration: BoxDecoration(
          color: TFPrimitiveColors.navy800,
          borderRadius: BorderRadius.circular(TFRadius.r12),
          border: Border.all(
            color: TFPrimitiveColors.navy900.withValues(alpha: 0.18),
          ),
          boxShadow: [
            BoxShadow(
              color: TFPrimitiveColors.navy900.withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: isCompactHeader
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      iconContainer,
                      const SizedBox(width: 12),
                      Expanded(child: titleText),
                    ],
                  ),
                  const SizedBox(height: 8),
                  subtitleText,
                  if (badge != null) ...[
                    const SizedBox(height: 10),
                    badge,
                  ],
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  iconContainer,
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        titleText,
                        const SizedBox(height: 4),
                        subtitleText,
                      ],
                    ),
                  ),
                  if (badge != null) ...[
                    const SizedBox(width: 12),
                    badge,
                  ],
                ],
              ),
      );
    }

    final iconContainer = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.primary,
        borderRadius: BorderRadius.circular(TFRadius.r12),
      ),
      child: const Icon(
        Icons.notifications_active,
        color: Colors.white,
        size: 28,
      ),
    );

    final titleText = Text(
      title,
      style: isMobile ? typography.sectionTitle : typography.pageTitle,
    );

    return Container(
      key: const ValueKey('alerts_header'),
      child: isCompactHeader
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    iconContainer,
                    const SizedBox(width: 12),
                    Expanded(child: titleText),
                  ],
                ),
                if (badge != null) ...[
                  const SizedBox(height: 10),
                  badge,
                ],
              ],
            )
          : Row(
              children: [
                iconContainer,
                const SizedBox(width: 16),
                Expanded(child: titleText),
                if (badge != null) ...[
                  const SizedBox(width: 12),
                  badge,
                ],
              ],
            ),
    );
  }

  Widget _buildAlertSummary(
    BuildContext context, {
    required int criticalCount,
    required int warningsCount,
    required int infoCount,
    required bool isMobile,
    required bool isLight,
    required int columns,
    required Color dangerColor,
    required Color warningColor,
    required Color infoColor,
  }) {
    final colors = context.tfColors;
    final totalCount = criticalCount + warningsCount + infoCount;
    final totalColor = isLight ? TFPrimitiveColors.navy800 : colors.primary;
    final isHorizontalLayout = columns == 1;

    final cards = <Widget>[
      _buildSummaryCard(
        context,
        'Críticos',
        criticalCount.toString(),
        Icons.error,
        dangerColor,
        isMobile,
        isLight: isLight,
        isHorizontalLayout: isHorizontalLayout,
        cardKey: const ValueKey('alerts_summary_card_critical'),
      ),
      _buildSummaryCard(
        context,
        'Avisos',
        warningsCount.toString(),
        Icons.warning,
        warningColor,
        isMobile,
        isLight: isLight,
        isHorizontalLayout: isHorizontalLayout,
        cardKey: const ValueKey('alerts_summary_card_warnings'),
      ),
      _buildSummaryCard(
        context,
        'Informações',
        infoCount.toString(),
        Icons.info,
        infoColor,
        isMobile,
        isLight: isLight,
        isHorizontalLayout: isHorizontalLayout,
        cardKey: const ValueKey('alerts_summary_card_info'),
      ),
      _buildSummaryCard(
        context,
        'Total',
        totalCount.toString(),
        Icons.notifications,
        totalColor,
        isMobile,
        isLight: isLight,
        isHorizontalLayout: isHorizontalLayout,
        cardKey: const ValueKey('alerts_summary_card_total'),
      ),
    ];

    final rows = <Widget>[];
    for (var i = 0; i < cards.length; i += columns) {
      final end = (i + columns) > cards.length ? cards.length : i + columns;
      final rowItems = cards.sublist(i, end);
      if (i > 0) {
        rows.add(const SizedBox(height: 12));
      }
      if (columns == 1) {
        rows.add(rowItems.first);
      } else {
        rows.add(
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var j = 0; j < rowItems.length; j++) ...[
                  if (j > 0) const SizedBox(width: 12),
                  Expanded(child: rowItems[j]),
                ],
              ],
            ),
          ),
        );
      }
    }

    return Column(
      key: const ValueKey('alerts_summary_grid'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }

  Widget _buildSummaryCard(
    BuildContext context,
    String title,
    String value,
    IconData icon,
    Color color,
    bool isMobile, {
    required bool isLight,
    required bool isHorizontalLayout,
    required Key cardKey,
  }) {
    final typography = context.tfTypography;
    final colors = context.tfColors;

    final valueStyle = (isMobile ? typography.sectionTitle : typography.display)
        .copyWith(color: color, fontWeight: FontWeight.bold);

    final titleStyle = typography.caption.copyWith(
      color: colors.textSecondary,
      fontWeight: isLight ? FontWeight.w600 : null,
    );

    if (isLight) {
      final iconBadge = Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(TFRadius.r8),
          border: Border.all(color: color.withValues(alpha: 0.22)),
        ),
        child: Icon(icon, color: color, size: isMobile ? 20 : 24),
      );

      final innerContent = isHorizontalLayout
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                iconBadge,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(title, style: titleStyle, softWrap: true),
                      const SizedBox(height: 2),
                      Text(value, style: valueStyle),
                    ],
                  ),
                ),
              ],
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                iconBadge,
                const SizedBox(height: 8),
                Text(value, style: valueStyle),
                const SizedBox(height: 4),
                Text(
                  title,
                  style: titleStyle,
                  textAlign: TextAlign.center,
                  softWrap: true,
                ),
              ],
            );

      return Container(
        key: cardKey,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(TFRadius.r12),
          border: Border.all(color: colors.borderSubtle),
          boxShadow: [
            BoxShadow(
              color: TFPrimitiveColors.navy900.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(TFRadius.r12 - 1),
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: color, width: 3.5)),
            ),
            child: Padding(
              padding: EdgeInsets.all(isMobile ? 12 : 16),
              child: innerContent,
            ),
          ),
        ),
      );
    }

    final legacyContent = isHorizontalLayout
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: isMobile ? 24 : 32),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title, style: titleStyle, softWrap: true),
                    const SizedBox(height: 2),
                    Text(value, style: valueStyle),
                  ],
                ),
              ),
            ],
          )
        : Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: isMobile ? 24 : 32),
              const SizedBox(height: 6),
              Text(value, style: valueStyle),
              const SizedBox(height: 2),
              Text(
                title,
                style: titleStyle,
                textAlign: TextAlign.center,
                softWrap: true,
              ),
            ],
          );

    return KeyedSubtree(
      key: cardKey,
      child: TFCard(
        child: Padding(
          padding: EdgeInsets.all(isMobile ? 12 : 16),
          child: legacyContent,
        ),
      ),
    );
  }

  Widget _buildSectionTitle(
    BuildContext context,
    String title,
    bool isMobile,
    Color color,
    IconData icon, {
    required int count,
    required bool isLight,
    required Key sectionKey,
  }) {
    final typography = context.tfTypography;

    if (isLight) {
      return Container(
        key: sectionKey,
        padding: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: TFPrimitiveColors.navy800.withValues(alpha: 0.14),
            ),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(TFRadius.r8),
              ),
              child: Icon(icon, color: color, size: isMobile ? 18 : 20),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style:
                    (isMobile ? typography.cardTitle : typography.sectionTitle)
                        .copyWith(
                          color: TFPrimitiveColors.navy900,
                          fontWeight: FontWeight.w700,
                        ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(TFRadius.r12),
                border: Border.all(color: color.withValues(alpha: 0.25)),
              ),
              child: Text(
                '$count',
                style: typography.caption.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Row(
      key: sectionKey,
      children: [
        Icon(icon, color: color, size: isMobile ? 20 : 24),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: isMobile ? typography.cardTitle : typography.sectionTitle,
          ),
        ),
      ],
    );
  }

  Widget _buildAlertsList(
    BuildContext context,
    List<Alert> alerts,
    bool isMobile,
    Color color, {
    required bool isLight,
    required bool isCompactCard,
    required Key listKey,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    if (alerts.isEmpty) {
      if (isLight) {
        return Container(
          key: listKey,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(TFRadius.r12),
            border: Border.all(color: colors.borderSubtle),
          ),
          child: Center(
            child: Text(
              'Nenhum alerta nesta categoria',
              style: typography.bodyMedium.copyWith(
                color: colors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        );
      }

      return KeyedSubtree(
        key: listKey,
        child: const TFCard(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Center(
              child: Text(
                'Nenhum alerta nesta categoria',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      key: listKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: alerts.map((alert) {
        return _buildAlertCard(
          context,
          alert,
          isMobile,
          color,
          isLight: isLight,
          isCompactCard: isCompactCard,
        );
      }).toList(),
    );
  }

  Widget _buildAlertCard(
    BuildContext context,
    Alert alert,
    bool isMobile,
    Color color, {
    required bool isLight,
    required bool isCompactCard,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    final iconBadge = Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isLight ? 0.10 : 0.12),
        borderRadius: BorderRadius.circular(TFRadius.r8),
        border: isLight
            ? Border.all(color: color.withValues(alpha: 0.24))
            : null,
      ),
      child: Icon(alert.icon, color: color, size: isMobile ? 20 : 24),
    );

    final titleWidget = Text(
      alert.title,
      style: typography.cardTitle.copyWith(
        fontWeight: FontWeight.bold,
        color: isLight ? TFPrimitiveColors.navy900 : null,
      ),
    );

    final taskBgColor = isLight
        ? TFPrimitiveColors.navy50
        : colors.surfaceSecondary;
    final taskBorderColor = isLight
        ? TFPrimitiveColors.navy100
        : colors.borderSubtle;
    final taskTextColor = isLight
        ? TFPrimitiveColors.navy800
        : colors.textSecondary;

    final details = <Widget>[
      Text(
        alert.message,
        style: typography.bodyMedium.copyWith(color: colors.textSecondary),
      ),
      if (alert.task != null) ...[
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: taskBgColor,
            borderRadius: BorderRadius.circular(
              isLight ? TFRadius.r8 : TFRadius.r4,
            ),
            border: Border.all(color: taskBorderColor),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  Icons.assignment_outlined,
                  size: 14,
                  color: taskTextColor,
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  alert.task!.tarefa,
                  style: typography.caption.copyWith(
                    color: taskTextColor,
                    fontWeight: isLight ? FontWeight.w500 : null,
                  ),
                  softWrap: true,
                ),
              ),
            ],
          ),
        ),
      ],
      if (alert.date != null) ...[
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                Icons.calendar_today_outlined,
                size: 12,
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                alert.date!,
                style: typography.caption.copyWith(color: colors.textSecondary),
                softWrap: true,
              ),
            ),
          ],
        ),
      ],
    ];

    final cardBody = isCompactCard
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
              ...details,
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              iconBadge,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    titleWidget,
                    const SizedBox(height: 4),
                    ...details,
                  ],
                ),
              ),
            ],
          );

    if (isLight) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(TFRadius.r12),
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
            borderRadius: BorderRadius.circular(TFRadius.r12 - 1),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: color, width: 3.5)),
              ),
              child: Padding(
                padding: EdgeInsets.all(isMobile ? 12 : 16),
                child: cardBody,
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TFCard(
        child: Padding(
          padding: EdgeInsets.all(isMobile ? 12 : 16),
          child: cardBody,
        ),
      ),
    );
  }

  Map<String, dynamic> _generateAlerts(List<Task> tasks) {
    final now = referenceNow ?? DateTime.now();
    final critical = <Alert>[];
    final warnings = <Alert>[];
    final info = <Alert>[];

    for (var task in tasks) {
      if (task.dataFim.isBefore(now) && task.status != 'CONC') {
        final daysLate = now.difference(task.dataFim).inDays;
        critical.add(Alert(
          title: 'Atividade Atrasada',
          message: 'A atividade está $daysLate dia(s) atrasada',
          icon: Icons.error,
          task: task,
          date: 'Vencimento: ${task.dataFim.day}/${task.dataFim.month}/${task.dataFim.year}',
        ));
      }

      if (task.tipo == 'PMP' && task.status == 'PROG') {
        final daysUntil = task.dataInicio.difference(now).inDays;
        if (daysUntil <= 7 && daysUntil >= 0) {
          warnings.add(Alert(
            title: 'Manutenção Preventiva Próxima',
            message: 'Manutenção preventiva em $daysUntil dia(s)',
            icon: Icons.warning,
            task: task,
            date: 'Data: ${task.dataInicio.day}/${task.dataInicio.month}/${task.dataInicio.year}',
          ));
        }
      }

      if (task.executor.isEmpty || task.executor == '-N/A-') {
        warnings.add(Alert(
          title: 'Atividade sem Executor',
          message: 'Atribua um executor para esta atividade',
          icon: Icons.person_off,
          task: task,
        ));
      }

      if (task.tipo == 'PMP' && (task.frota.isEmpty || task.frota == '-N/A-')) {
        info.add(Alert(
          title: 'Frota não especificada',
          message: 'Considere especificar a frota para esta manutenção',
          icon: Icons.info,
          task: task,
        ));
      }
    }

    final totalAtrasadas = tasks.where((t) => t.dataFim.isBefore(now) && t.status != 'CONC').length;
    if (totalAtrasadas > 0) {
      critical.insert(0, Alert(
        title: 'Resumo de Atrasos',
        message: '$totalAtrasadas atividade(s) atrasada(s) requerem atenção imediata',
        icon: Icons.error_outline,
      ));
    }

    return {
      'critical': critical,
      'warnings': warnings,
      'info': info,
    };
  }
}

class Alert {
  final String title;
  final String message;
  final IconData icon;
  final Task? task;
  final String? date;

  Alert({
    required this.title,
    required this.message,
    required this.icon,
    this.task,
    this.date,
  });
}
