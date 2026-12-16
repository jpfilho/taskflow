import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/task.dart';
import '../services/task_service.dart';

class AnalyticsView extends StatelessWidget {
  final TaskService? taskService;
  final List<Task>? filteredTasks;
  final Future<Map<String, dynamic>> Function()? statisticsLoader;

  const AnalyticsView({
    super.key,
    this.taskService,
    this.filteredTasks,
    this.statisticsLoader,
  }) : assert(
         taskService != null ||
             filteredTasks != null ||
             statisticsLoader != null,
         'Informe taskService, filteredTasks ou statisticsLoader.',
       );

  bool _isTaskFlowLightTheme(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final colors = context.tfColors;
    return brightness == Brightness.light &&
        colors.background == TFPrimitiveColors.slate50 &&
        colors.primary != TFPrimitiveColors.axiaBlue;
  }

  Future<Map<String, dynamic>> _loadStatistics() {
    if (statisticsLoader != null) {
      return statisticsLoader!();
    }
    return taskService!.getStatistics();
  }

  Map<String, dynamic> _calculateStatsFromTasks(List<Task> tasks) {
    final now = DateTime.now();
    int total = tasks.length;
    int emAndamento = 0;
    int concluidas = 0;
    int programadas = 0;

    final porStatus = <String, int>{};
    final porTipo = <String, int>{};
    final porRegional = <String, int>{};

    for (var task in tasks) {
      final status = task.status.toLowerCase();
      final statusKey = task.status.isEmpty ? 'Sem Status' : task.status;
      porStatus[statusKey] = (porStatus[statusKey] ?? 0) + 1;

      final tipoKey = task.tipo.isEmpty ? 'Sem Tipo' : task.tipo;
      porTipo[tipoKey] = (porTipo[tipoKey] ?? 0) + 1;

      final regKey = task.regional.isEmpty ? 'Sem Regional' : task.regional;
      porRegional[regKey] = (porRegional[regKey] ?? 0) + 1;

      if (status.contains('conclu') || status.contains('finaliz')) {
        concluidas++;
      } else if (status.contains('andamento') || status.contains('exec')) {
        emAndamento++;
      } else if (task.dataInicio.isAfter(now)) {
        programadas++;
      }
    }

    return {
      'total': total,
      'emAndamento': emAndamento,
      'concluidas': concluidas,
      'programadas': programadas,
      'porStatus': porStatus,
      'porTipo': porTipo,
      'porRegional': porRegional,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (_isTaskFlowLightTheme(context)) {
      return _buildClaroScaffold(context);
    }

    final colors = context.tfColors;
    final spacing = context.tfSpacing;

    if (filteredTasks != null) {
      final stats = _calculateStatsFromTasks(filteredTasks!);
      return Scaffold(
        backgroundColor: colors.background,
        body: SafeArea(
          child: Column(
            children: [
              const TFPageHeader(
                title: 'Análises e Gráficos',
                subtitle: 'Distribuição analítica de atividades por status, tipo e regional.',
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(spacing.md),
                  child: _buildBody(context, stats),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Column(
          children: [
            const TFPageHeader(
              title: 'Análises e Gráficos',
              subtitle: 'Distribuição analítica de atividades por status, tipo e regional.',
            ),
            Expanded(
              child: FutureBuilder<Map<String, dynamic>>(
                future: _loadStatistics(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: TFLoading(message: 'Carregando análises estatísticas...'));
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: TFEmptyState(
                        icon: Icons.error_outline_rounded,
                        title: 'Erro ao carregar estatísticas',
                        description: '${snapshot.error}',
                      ),
                    );
                  }

                  if (!snapshot.hasData || snapshot.data!.isEmpty) {
                    return const Center(
                      child: TFEmptyState(
                        icon: Icons.inbox_outlined,
                        title: 'Nenhum dado disponível',
                        description: 'Não há dados para exibir as estatísticas no momento.',
                      ),
                    );
                  }

                  final stats = snapshot.data ?? {};

                  return SingleChildScrollView(
                    padding: EdgeInsets.all(spacing.md),
                    child: _buildBody(context, stats),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClaroScaffold(BuildContext context) {
    final colors = context.tfColors;

    if (filteredTasks != null) {
      final stats = _calculateStatsFromTasks(filteredTasks!);
      return Scaffold(
        backgroundColor: colors.background,
        body: SafeArea(
          child: _buildClaroScrollableStats(context, stats),
        ),
      );
    }

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: FutureBuilder<Map<String, dynamic>>(
          future: _loadStatistics(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return _buildClaroFeedbackState(
                context,
                const TFLoading(message: 'Carregando análises estatísticas...'),
              );
            }
            if (snapshot.hasError) {
              return _buildClaroFeedbackState(
                context,
                TFEmptyState(
                  icon: Icons.error_outline_rounded,
                  title: 'Erro ao carregar estatísticas',
                  description: '${snapshot.error}',
                ),
              );
            }

            if (!snapshot.hasData || snapshot.data!.isEmpty) {
              return _buildClaroFeedbackState(
                context,
                const TFEmptyState(
                  icon: Icons.inbox_outlined,
                  title: 'Nenhum dado disponível',
                  description: 'Não há dados para exibir as estatísticas no momento.',
                ),
              );
            }

            final stats = snapshot.data ?? {};
            return _buildClaroScrollableStats(context, stats);
          },
        ),
      ),
    );
  }

  Widget _buildClaroFeedbackState(BuildContext context, Widget feedback) {
    final spacing = context.tfSpacing;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 3.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveWidth = constraints.maxWidth / textScale;
        final isCompactViewport =
            constraints.maxWidth <= 360 || effectiveWidth < 195;

        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildClaroHeader(
                  context,
                  isCompactViewport: isCompactViewport,
                  textScale: textScale,
                ),
                Padding(
                  padding: EdgeInsets.all(isCompactViewport ? spacing.sm : spacing.md),
                  child: Center(child: feedback),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildClaroScrollableStats(
    BuildContext context,
    Map<String, dynamic> stats,
  ) {
    final spacing = context.tfSpacing;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 3.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveWidth = constraints.maxWidth / textScale;
        final isCompactViewport =
            constraints.maxWidth <= 360 || effectiveWidth < 195;
        final outerPadding = isCompactViewport ? spacing.sm : spacing.md;
        final contentWidth =
            (constraints.maxWidth - (outerPadding * 2)).clamp(0.0, double.infinity);

        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildClaroHeader(
                context,
                isCompactViewport: isCompactViewport,
                textScale: textScale,
              ),
              Padding(
                padding: EdgeInsets.all(outerPadding),
                child: _buildClaroBody(
                  context,
                  stats,
                  maxWidth: contentWidth,
                  textScale: textScale,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildClaroHeader(
    BuildContext context, {
    required bool isCompactViewport,
    required double textScale,
  }) {
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final showLeadingIcon = !isCompactViewport && textScale < 1.85;

    return Container(
      key: const ValueKey('analytics_claro_header'),
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: isCompactViewport ? spacing.sm : spacing.md,
        vertical: isCompactViewport ? spacing.sm : spacing.md,
      ),
      decoration: BoxDecoration(
        color: TFPrimitiveColors.navy800,
        border: Border(
          bottom: BorderSide(
            color: TFPrimitiveColors.blue500.withValues(alpha: 0.45),
            width: 2,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (showLeadingIcon) ...[
            Container(
              padding: EdgeInsets.all(spacing.sm),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: TFRadius.borderRadiusMd,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.22),
                ),
              ),
              child: const Icon(
                Icons.analytics_outlined,
                color: Colors.white,
                size: 22,
              ),
            ),
            SizedBox(width: spacing.md),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Análises e Gráficos',
                  style: typography.sectionTitle.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                  softWrap: true,
                ),
                SizedBox(height: spacing.xxs),
                Text(
                  'Distribuição analítica de atividades por status, tipo e regional.',
                  style: typography.bodySmall.copyWith(
                    color: TFPrimitiveColors.navy100,
                  ),
                  softWrap: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClaroBody(
    BuildContext context,
    Map<String, dynamic> stats, {
    required double maxWidth,
    required double textScale,
  }) {
    final spacing = context.tfSpacing;
    final effectiveWidth = maxWidth / textScale;
    final isCompactCard = effectiveWidth < 240;
    final useTwoColumnCharts =
        maxWidth >= TFBreakpoints.md && effectiveWidth >= 700;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildClaroPerformanceMetrics(
          context,
          stats,
          maxWidth: maxWidth,
          textScale: textScale,
        ),
        SizedBox(height: spacing.md),
        if (useTwoColumnCharts)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildClaroChartCard(
                  context,
                  title: 'Distribuição por Status',
                  icon: Icons.pie_chart_outline_rounded,
                  chart: _buildClaroStatusChart(
                    context,
                    stats,
                    textScale: textScale,
                  ),
                  isCompactCard: isCompactCard,
                ),
              ),
              SizedBox(width: spacing.md),
              Expanded(
                child: _buildClaroChartCard(
                  context,
                  title: 'Atividades por Tipo',
                  icon: Icons.bar_chart_rounded,
                  chart: _buildClaroTypeChart(
                    context,
                    stats,
                    textScale: textScale,
                  ),
                  isCompactCard: isCompactCard,
                ),
              ),
            ],
          )
        else ...[
          _buildClaroChartCard(
            context,
            title: 'Distribuição por Status',
            icon: Icons.pie_chart_outline_rounded,
            chart: _buildClaroStatusChart(
              context,
              stats,
              textScale: textScale,
            ),
            isCompactCard: isCompactCard,
          ),
          SizedBox(height: spacing.md),
          _buildClaroChartCard(
            context,
            title: 'Atividades por Tipo',
            icon: Icons.bar_chart_rounded,
            chart: _buildClaroTypeChart(
              context,
              stats,
              textScale: textScale,
            ),
            isCompactCard: isCompactCard,
          ),
        ],
        SizedBox(height: spacing.md),
        _buildClaroChartCard(
          context,
          title: 'Atividades por Regional',
          icon: Icons.map_outlined,
          chart: _buildClaroRegionalChart(
            context,
            stats,
            textScale: textScale,
          ),
          isCompactCard: isCompactCard,
        ),
      ],
    );
  }

  Widget _buildClaroPerformanceMetrics(
    BuildContext context,
    Map<String, dynamic> stats, {
    required double maxWidth,
    required double textScale,
  }) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;

    final total = stats['total'] as int? ?? 0;
    final concluidas = stats['concluidas'] as int? ?? 0;
    final emAndamento = stats['emAndamento'] as int? ?? 0;
    final programadas = stats['programadas'] as int? ?? 0;
    final taxaConclusao = total > 0 ? (concluidas / total * 100) : 0.0;

    final effectiveWidth = maxWidth / textScale;
    final int columns;
    if (effectiveWidth >= 820) {
      columns = 4;
    } else if (effectiveWidth >= 195) {
      columns = 2;
    } else {
      columns = 1;
    }

    final totalGap = spacing.sm * (columns - 1);
    final cardWidth =
        columns > 0 ? ((maxWidth - totalGap) / columns).clamp(0.0, maxWidth) : maxWidth;
    final isCompactCard = (cardWidth / textScale) < 210;

    final cards = <Widget>[
      _buildClaroMetricCard(
        context,
        title: 'Total de Atividades',
        value: total.toString(),
        icon: Icons.assignment_rounded,
        color: TFPrimitiveColors.navy800,
        isCompactCard: isCompactCard,
      ),
      _buildClaroMetricCard(
        context,
        title: 'Taxa de Conclusão',
        value: '${taxaConclusao.toStringAsFixed(1)}%',
        icon: Icons.check_circle_rounded,
        color: colors.success,
        isCompactCard: isCompactCard,
      ),
      _buildClaroMetricCard(
        context,
        title: 'Em Andamento',
        value: emAndamento.toString(),
        icon: Icons.schedule_rounded,
        color: colors.warning,
        isCompactCard: isCompactCard,
      ),
      _buildClaroMetricCard(
        context,
        title: 'Programadas',
        value: programadas.toString(),
        icon: Icons.event_rounded,
        color: colors.info,
        isCompactCard: isCompactCard,
      ),
    ];

    if (columns == 1) {
      return Column(
        key: const ValueKey('analytics_claro_metrics_grid'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < cards.length; i++) ...[
            if (i > 0) SizedBox(height: spacing.sm),
            cards[i],
          ],
        ],
      );
    }

    final rows = <Widget>[];
    for (int i = 0; i < cards.length; i += columns) {
      final end = (i + columns < cards.length) ? i + columns : cards.length;
      final rowCards = cards.sublist(i, end);
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int j = 0; j < columns; j++) ...[
                if (j > 0) SizedBox(width: spacing.sm),
                Expanded(
                  child: j < rowCards.length
                      ? rowCards[j]
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return Column(
      key: const ValueKey('analytics_claro_metrics_grid'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < rows.length; i++) ...[
          if (i > 0) SizedBox(height: spacing.sm),
          rows[i],
        ],
      ],
    );
  }

  Widget _buildClaroMetricCard(
    BuildContext context, {
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required bool isCompactCard,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    final accentBar = Container(
      height: 3,
      decoration: BoxDecoration(
        color: color,
        borderRadius: TFRadius.borderRadiusSm,
      ),
    );

    final iconBadge = Container(
      padding: EdgeInsets.all(isCompactCard ? spacing.xs : spacing.sm),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: TFRadius.borderRadiusMd,
        border: Border.all(
          color: color.withValues(alpha: 0.24),
        ),
      ),
      child: Icon(icon, color: color, size: isCompactCard ? 18 : 22),
    );

    final valueWidget = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        value,
        maxLines: 1,
        softWrap: false,
        style: typography.sectionTitle.copyWith(
          fontWeight: FontWeight.w800,
          color: TFPrimitiveColors.navy900,
        ),
      ),
    );

    final titleWidget = Text(
      title,
      style: typography.caption.copyWith(
        color: colors.textSecondary,
        fontWeight: FontWeight.w600,
      ),
      softWrap: true,
    );

    if (isCompactCard) {
      return TFCard(
        padding: EdgeInsets.all(spacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            accentBar,
            SizedBox(height: spacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                iconBadge,
                SizedBox(width: spacing.sm),
                Expanded(child: valueWidget),
              ],
            ),
            SizedBox(height: spacing.xs),
            titleWidget,
          ],
        ),
      );
    }

    return TFCard(
      padding: EdgeInsets.all(spacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          accentBar,
          SizedBox(height: spacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              iconBadge,
              SizedBox(width: spacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    valueWidget,
                    SizedBox(height: spacing.xxs),
                    titleWidget,
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildClaroChartCard(
    BuildContext context, {
    required String title,
    required IconData icon,
    required Widget chart,
    required bool isCompactCard,
  }) {
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return TFCard(
      padding: EdgeInsets.all(isCompactCard ? spacing.sm : spacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: EdgeInsets.all(spacing.xs),
                decoration: BoxDecoration(
                  color: TFPrimitiveColors.navy50,
                  borderRadius: TFRadius.borderRadiusSm,
                  border: Border.all(color: TFPrimitiveColors.navy100),
                ),
                child: Icon(icon, color: TFPrimitiveColors.navy800, size: 18),
              ),
              SizedBox(width: spacing.sm),
              Expanded(
                child: Text(
                  title,
                  style: typography.sectionTitle.copyWith(
                    color: TFPrimitiveColors.navy900,
                    fontWeight: FontWeight.w700,
                  ),
                  softWrap: true,
                ),
              ),
            ],
          ),
          Container(
            height: 1.5,
            margin: EdgeInsets.only(top: spacing.sm, bottom: spacing.md),
            color: TFPrimitiveColors.navy800.withValues(alpha: 0.14),
          ),
          chart,
        ],
      ),
    );
  }

  Widget _buildClaroValuePill(BuildContext context, String text) {
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.sm,
        vertical: spacing.xxs,
      ),
      decoration: BoxDecoration(
        color: TFPrimitiveColors.navy50,
        borderRadius: TFRadius.borderRadiusSm,
        border: Border.all(color: TFPrimitiveColors.navy100),
      ),
      child: Text(
        text,
        maxLines: 1,
        softWrap: false,
        style: typography.caption.copyWith(
          fontWeight: FontWeight.w700,
          color: TFPrimitiveColors.navy800,
        ),
      ),
    );
  }

  Widget _buildClaroStatusChart(
    BuildContext context,
    Map<String, dynamic> stats, {
    required double textScale,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    final porStatus =
        (stats['porStatus'] as Map<String, dynamic>?)?.map(
          (k, v) => MapEntry(k, (v as num).toInt()),
        ) ??
        <String, int>{};
    final total = stats['total'] as int? ?? 0;

    if (porStatus.isEmpty) {
      return Center(
        child: Text(
          'Sem dados de status',
          style: typography.caption.copyWith(color: colors.textSecondary),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveWidth = constraints.maxWidth / textScale;
        final stackLabelAndValue = effectiveWidth < 180;
        final maxPillWidth =
            (constraints.maxWidth * 0.48).clamp(0.0, constraints.maxWidth);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: porStatus.entries.map((entry) {
            final percentage = total > 0 ? (entry.value / total * 100) : 0.0;
            final barColor = _getStatusColor(context, entry.key);
            final valueText =
                '${entry.value} (${percentage.toStringAsFixed(1)}%)';

            final dot = Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: barColor,
                shape: BoxShape.circle,
              ),
            );

            final labelWidget = Text(
              entry.key,
              style: typography.bodySmall.copyWith(
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
              softWrap: true,
            );

            final valuePill = _buildClaroValuePill(context, valueText);

            return Padding(
              padding: EdgeInsets.symmetric(vertical: spacing.xs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (stackLabelAndValue) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        dot,
                        SizedBox(width: spacing.xs),
                        Expanded(child: labelWidget),
                      ],
                    ),
                    SizedBox(height: spacing.xxs),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: valuePill,
                      ),
                    ),
                  ] else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        dot,
                        SizedBox(width: spacing.xs),
                        Expanded(child: labelWidget),
                        SizedBox(width: spacing.sm),
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: maxPillWidth),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: valuePill,
                          ),
                        ),
                      ],
                    ),
                  SizedBox(height: spacing.xs),
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: TFRadius.borderRadiusSm,
                      border: Border.all(color: colors.borderSubtle),
                    ),
                    child: ClipRRect(
                      borderRadius: TFRadius.borderRadiusSm,
                      child: LinearProgressIndicator(
                        value: (percentage / 100).clamp(0.0, 1.0),
                        minHeight: 12,
                        backgroundColor: colors.surfaceSecondary,
                        valueColor: AlwaysStoppedAnimation<Color>(barColor),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildClaroTypeChart(
    BuildContext context,
    Map<String, dynamic> stats, {
    required double textScale,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    final porTipo =
        (stats['porTipo'] as Map<String, dynamic>?)?.map(
          (k, v) => MapEntry(k, (v as num).toInt()),
        ) ??
        <String, int>{};
    final maxValue = porTipo.values.isEmpty
        ? 1
        : porTipo.values.reduce((a, b) => a > b ? a : b);

    if (porTipo.isEmpty) {
      return Center(
        child: Text(
          'Sem dados de tipo',
          style: typography.caption.copyWith(color: colors.textSecondary),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveWidth = constraints.maxWidth / textScale;
        final stackLabelAndValue = effectiveWidth < 165;
        final maxPillWidth =
            (constraints.maxWidth * 0.35).clamp(0.0, constraints.maxWidth);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: porTipo.entries.map((entry) {
            final percentage = maxValue > 0 ? (entry.value / maxValue) : 0.0;
            final barColor = _getTypeColor(context, entry.key);

            final dot = Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: barColor,
                shape: BoxShape.circle,
              ),
            );

            final labelWidget = Text(
              entry.key,
              style: typography.bodySmall.copyWith(
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
              softWrap: true,
            );

            final valuePill =
                _buildClaroValuePill(context, entry.value.toString());

            return Padding(
              padding: EdgeInsets.symmetric(vertical: spacing.xs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (stackLabelAndValue) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        dot,
                        SizedBox(width: spacing.xs),
                        Expanded(child: labelWidget),
                      ],
                    ),
                    SizedBox(height: spacing.xxs),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: valuePill,
                      ),
                    ),
                  ] else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        dot,
                        SizedBox(width: spacing.xs),
                        Expanded(child: labelWidget),
                        SizedBox(width: spacing.sm),
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: maxPillWidth),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: valuePill,
                          ),
                        ),
                      ],
                    ),
                  SizedBox(height: spacing.xs),
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: TFRadius.borderRadiusSm,
                      border: Border.all(color: colors.borderSubtle),
                    ),
                    child: ClipRRect(
                      borderRadius: TFRadius.borderRadiusSm,
                      child: LinearProgressIndicator(
                        value: percentage.clamp(0.0, 1.0),
                        minHeight: 10,
                        backgroundColor: colors.surfaceSecondary,
                        valueColor: AlwaysStoppedAnimation<Color>(barColor),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildClaroRegionalChart(
    BuildContext context,
    Map<String, dynamic> stats, {
    required double textScale,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    final porRegional =
        (stats['porRegional'] as Map<String, dynamic>?)?.map(
          (k, v) => MapEntry(k, (v as num).toInt()),
        ) ??
        <String, int>{};

    if (porRegional.isEmpty) {
      return Center(
        child: Text(
          'Sem dados de regional',
          style: typography.caption.copyWith(color: colors.textSecondary),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveWidth = constraints.maxWidth / textScale;
        final useListRows = effectiveWidth < 180;

        if (useListRows) {
          final maxPillWidth =
              (constraints.maxWidth * 0.35).clamp(0.0, constraints.maxWidth);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: porRegional.entries.map((entry) {
              final itemColor = _getTypeColor(context, entry.key);
              return Padding(
                padding: EdgeInsets.only(bottom: spacing.xs),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: spacing.sm,
                    vertical: spacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: TFRadius.borderRadiusMd,
                    border: Border.all(color: colors.borderSubtle),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 4,
                        height: 24,
                        decoration: BoxDecoration(
                          color: itemColor,
                          borderRadius: TFRadius.borderRadiusSm,
                        ),
                      ),
                      SizedBox(width: spacing.sm),
                      Expanded(
                        child: Text(
                          entry.key,
                          style: typography.bodySmall.copyWith(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                          softWrap: true,
                        ),
                      ),
                      SizedBox(width: spacing.sm),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: maxPillWidth),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: _buildClaroValuePill(
                            context,
                            entry.value.toString(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          );
        }

        final int targetCols;
        if (effectiveWidth >= 960) {
          targetCols = 5;
        } else if (effectiveWidth >= 640) {
          targetCols = 4;
        } else if (effectiveWidth >= 360) {
          targetCols = 3;
        } else {
          targetCols = 2;
        }

        final maxAllowed =
            constraints.maxWidth > 0 ? constraints.maxWidth : 0.0;
        final rawTileWidth =
            (constraints.maxWidth - (spacing.sm * (targetCols - 1))) /
            targetCols;
        final tileWidth = rawTileWidth.floorToDouble().clamp(0.0, maxAllowed);

        return Wrap(
          spacing: spacing.sm,
          runSpacing: spacing.sm,
          children: porRegional.entries.map((entry) {
            final itemColor = _getTypeColor(context, entry.key);

            return Container(
              width: tileWidth,
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: TFRadius.borderRadiusMd,
                border: Border.all(color: colors.borderSubtle),
              ),
              child: ClipRRect(
                borderRadius: TFRadius.borderRadiusMd,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(height: 3, color: itemColor),
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: spacing.sm,
                        vertical: spacing.sm,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              entry.value.toString(),
                              maxLines: 1,
                              style: typography.sectionTitle.copyWith(
                                fontWeight: FontWeight.w800,
                                color: TFPrimitiveColors.navy800,
                              ),
                            ),
                          ),
                          SizedBox(height: spacing.xxs),
                          Text(
                            entry.key,
                            style: typography.caption.copyWith(
                              color: colors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                            textAlign: TextAlign.center,
                            softWrap: true,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, Map<String, dynamic> stats) {
    final spacing = context.tfSpacing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildPerformanceMetrics(context, stats),
        SizedBox(height: spacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop = constraints.maxWidth >= TFBreakpoints.md;

            if (isDesktop) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _buildChartCard(
                      context,
                      'Distribuição por Status',
                      Icons.pie_chart_outline_rounded,
                      _buildStatusChart(context, stats),
                    ),
                  ),
                  SizedBox(width: spacing.md),
                  Expanded(
                    child: _buildChartCard(
                      context,
                      'Atividades por Tipo',
                      Icons.bar_chart_rounded,
                      _buildTypeChart(context, stats),
                    ),
                  ),
                ],
              );
            }

            return Column(
              children: [
                _buildChartCard(
                  context,
                  'Distribuição por Status',
                  Icons.pie_chart_outline_rounded,
                  _buildStatusChart(context, stats),
                ),
                SizedBox(height: spacing.md),
                _buildChartCard(
                  context,
                  'Atividades por Tipo',
                  Icons.bar_chart_rounded,
                  _buildTypeChart(context, stats),
                ),
              ],
            );
          },
        ),
        SizedBox(height: spacing.md),
        _buildChartCard(
          context,
          'Atividades por Regional',
          Icons.map_outlined,
          _buildRegionalChart(context, stats),
        ),
      ],
    );
  }

  Widget _buildChartCard(
    BuildContext context,
    String title,
    IconData icon,
    Widget chart,
  ) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return TFCard(
      padding: EdgeInsets.all(spacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: colors.primary, size: 20),
              SizedBox(width: spacing.sm),
              Text(
                title,
                style: typography.sectionTitle.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.md),
          chart,
        ],
      ),
    );
  }

  Widget _buildStatusChart(BuildContext context, Map<String, dynamic> stats) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    final porStatus = (stats['porStatus'] as Map<String, dynamic>?)?.map((k, v) => MapEntry(k, v as int)) ?? <String, int>{};
    final total = stats['total'] as int? ?? 0;

    if (porStatus.isEmpty) {
      return Center(
        child: Text('Sem dados de status', style: typography.caption.copyWith(color: colors.textSecondary)),
      );
    }

    return Column(
      children: porStatus.entries.map((entry) {
        final percentage = total > 0 ? (entry.value / total * 100) : 0.0;
        final barColor = _getStatusColor(context, entry.key);

        return Padding(
          padding: EdgeInsets.symmetric(vertical: spacing.xs),
          child: Row(
            children: [
              SizedBox(
                width: 90,
                child: Text(
                  entry.key,
                  style: typography.bodySmall.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Expanded(
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: TFRadius.borderRadiusSm,
                      child: LinearProgressIndicator(
                        value: percentage / 100,
                        minHeight: 24,
                        backgroundColor: colors.surfaceSecondary,
                        valueColor: AlwaysStoppedAnimation<Color>(barColor),
                      ),
                    ),
                    Positioned.fill(
                      child: Center(
                        child: Text(
                          '${entry.value} (${percentage.toStringAsFixed(1)}%)',
                          style: typography.caption.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildTypeChart(BuildContext context, Map<String, dynamic> stats) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    final porTipo = (stats['porTipo'] as Map<String, dynamic>?)?.map((k, v) => MapEntry(k, v as int)) ?? <String, int>{};
    final maxValue = porTipo.values.isEmpty ? 1 : porTipo.values.reduce((a, b) => a > b ? a : b);

    if (porTipo.isEmpty) {
      return Center(
        child: Text('Sem dados de tipo', style: typography.caption.copyWith(color: colors.textSecondary)),
      );
    }

    return Column(
      children: porTipo.entries.map((entry) {
        final percentage = maxValue > 0 ? (entry.value / maxValue) : 0.0;
        final barColor = _getTypeColor(context, entry.key);

        return Padding(
          padding: EdgeInsets.symmetric(vertical: spacing.xs),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: Text(
                  entry.key,
                  style: typography.bodySmall.copyWith(color: colors.textPrimary),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Expanded(
                flex: 3,
                child: ClipRRect(
                  borderRadius: TFRadius.borderRadiusSm,
                  child: LinearProgressIndicator(
                    value: percentage,
                    minHeight: 18,
                    backgroundColor: colors.surfaceSecondary,
                    valueColor: AlwaysStoppedAnimation<Color>(barColor),
                  ),
                ),
              ),
              SizedBox(width: spacing.sm),
              SizedBox(
                width: 45,
                child: Text(
                  entry.value.toString(),
                  style: typography.bodySmall.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildRegionalChart(BuildContext context, Map<String, dynamic> stats) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    final porRegional = (stats['porRegional'] as Map<String, dynamic>?)?.map((k, v) => MapEntry(k, v as int)) ?? <String, int>{};

    if (porRegional.isEmpty) {
      return Center(
        child: Text('Sem dados de regional', style: typography.caption.copyWith(color: colors.textSecondary)),
      );
    }

    return Wrap(
      spacing: spacing.sm,
      runSpacing: spacing.sm,
      children: porRegional.entries.map((entry) {
        final itemColor = _getTypeColor(context, entry.key);

        return Container(
          padding: EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.sm),
          decoration: BoxDecoration(
            color: itemColor.withValues(alpha: 0.1),
            borderRadius: TFRadius.borderRadiusMd,
            border: Border.all(
              color: itemColor.withValues(alpha: 0.25),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                entry.value.toString(),
                style: typography.sectionTitle.copyWith(
                  fontWeight: FontWeight.bold,
                  color: itemColor,
                ),
              ),
              SizedBox(height: spacing.xxs),
              Text(
                entry.key,
                style: typography.caption.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPerformanceMetrics(BuildContext context, Map<String, dynamic> stats) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;

    final total = stats['total'] as int? ?? 0;
    final concluidas = stats['concluidas'] as int? ?? 0;
    final emAndamento = stats['emAndamento'] as int? ?? 0;
    final programadas = stats['programadas'] as int? ?? 0;
    final taxaConclusao = total > 0 ? (concluidas / total * 100) : 0.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(1.0);
        final isDesktop = constraints.maxWidth >= TFBreakpoints.md;
        final isNarrowStack = constraints.maxWidth < 340 ||
            (constraints.maxWidth < 430 && textScale >= 1.5);
        final crossAxisCount = isNarrowStack ? 1 : (isDesktop ? 4 : 2);
        final aspectRatio = isNarrowStack
            ? 2.2
            : (isDesktop ? 1.8 : (textScale >= 1.3 ? 1.15 : 1.4));

        return GridView.count(
          crossAxisCount: crossAxisCount,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: spacing.sm,
          crossAxisSpacing: spacing.sm,
          childAspectRatio: aspectRatio,
          children: [
            _buildMetricCard(
              context,
              'Total de Atividades',
              total.toString(),
              Icons.assignment_rounded,
              colors.primary,
            ),
            _buildMetricCard(
              context,
              'Taxa de Conclusão',
              '${taxaConclusao.toStringAsFixed(1)}%',
              Icons.check_circle_rounded,
              colors.success,
            ),
            _buildMetricCard(
              context,
              'Em Andamento',
              emAndamento.toString(),
              Icons.schedule_rounded,
              colors.warning,
            ),
            _buildMetricCard(
              context,
              'Programadas',
              programadas.toString(),
              Icons.event_rounded,
              colors.info,
            ),
          ],
        );
      },
    );
  }

  Widget _buildMetricCard(
    BuildContext context,
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return TFCard(
      padding: EdgeInsets.all(spacing.md),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(spacing.sm),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: TFRadius.borderRadiusMd,
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          SizedBox(width: spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  style: typography.sectionTitle.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  title,
                  style: typography.caption.copyWith(color: colors.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(BuildContext context, String status) {
    final colors = context.tfColors;
    final upper = status.toUpperCase();

    if (upper.contains('CONC') || upper.contains('FINALIZ')) return colors.success;
    if (upper.contains('ANDA') || upper.contains('EXEC')) return colors.warning;
    if (upper.contains('PROG') || upper.contains('PLAN')) return colors.primary;
    if (upper.contains('CANC') || upper.contains('ATRAS')) return colors.danger;
    return colors.info;
  }

  Color _getTypeColor(BuildContext context, String type) {
    final colors = context.tfColors;
    final palette = [
      colors.primary,
      colors.success,
      colors.warning,
      colors.info,
      colors.danger,
    ];
    return palette[type.hashCode.abs() % palette.length];
  }
}





