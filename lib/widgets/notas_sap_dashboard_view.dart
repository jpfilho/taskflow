import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/nota_sap.dart';
import '../models/nota_sap_analise.dart';
import '../models/nota_sap_indicadores.dart';
import '../services/theme_service.dart';
import '../utils/responsive.dart';
import 'dashboard/notas_sap_analise_dashboard_section.dart';

class NotasSAPDashboardView extends StatelessWidget {
  static const Key vencimentoPorMesCardKey = Key('notas_vencimento_por_mes_card');
  static const Key vencimentoPeriodoSelectorKey = Key('notas_vencimento_periodo_selector');

  final List<NotaSAP> notas;
  final Map<String, NotaSapResumoAnalise>? resumosAnalise;
  final Set<String>? notasProgramadasIds;
  final OnDrillDownAnalise? onDrillDown;
  final VoidCallback? onRefresh;
  final AppTheme? appTheme;
  final DateTime Function()? clock;
  final ValueChanged<DateTimeRange>? onFilterMonth;
  final ValueChanged<String>? onFilterLocal;
  final ValueChanged<String>? onFilterPrioridade;
  final ValueChanged<String>? onFilterTipo;
  final ValueChanged<String>? onFilterStatusSistema;
  final ValueChanged<String>? onFilterGpm;
  final DateTimeRange? activeMonthFilter;

  const NotasSAPDashboardView({
    super.key,
    required this.notas,
    this.resumosAnalise,
    this.notasProgramadasIds,
    this.onDrillDown,
    this.onRefresh,
    this.appTheme,
    this.clock,
    this.onFilterMonth,
    this.onFilterLocal,
    this.onFilterPrioridade,
    this.onFilterTipo,
    this.onFilterStatusSistema,
    this.onFilterGpm,
    this.activeMonthFilter,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final stats = _calculateStats(notas);
    final indicadores = NotaSapIndicadores.calcular(
      notas: notas,
      resumos: resumosAnalise ?? const {},
      notasProgramadasIds: notasProgramadasIds ?? const {},
    );

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? TFSpacing.s8 : TFSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildOverviewCards(context, stats, isMobile),
          const SizedBox(height: TFSpacing.s24),
          NotasSapAnaliseDashboardSection(
            indicadores: indicadores,
            onDrillDown: onDrillDown,
            onRefresh: onRefresh,
          ),
          const SizedBox(height: TFSpacing.s24),
          if (!isMobile)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _buildNotasVencimentoPorMesChart(context, notas, isMobile),
                  ),
                  const SizedBox(width: TFSpacing.s12),
                  Expanded(
                    child: _buildNotasAbertasPorLocalChart(context, notas, isMobile),
                  ),
                ],
              ),
            )
          else
            Column(
              children: [
                _buildNotasVencimentoPorMesChart(context, notas, isMobile),
                const SizedBox(height: TFSpacing.s12),
                _buildNotasAbertasPorLocalChart(context, notas, isMobile),
              ],
            ),
          const SizedBox(height: TFSpacing.s16),
          if (!isMobile)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildStatusChart(context, stats, isMobile),
                ),
                const SizedBox(width: TFSpacing.s12),
                Expanded(
                  child: _buildPrioridadeChart(context, stats, isMobile),
                ),
              ],
            )
          else
            Column(
              children: [
                _buildStatusChart(context, stats, isMobile),
                const SizedBox(height: TFSpacing.s12),
                _buildPrioridadeChart(context, stats, isMobile),
              ],
            ),
          const SizedBox(height: TFSpacing.s24),
          _buildPrazoSection(context, stats, isMobile),
          const SizedBox(height: TFSpacing.s24),
          if (!isMobile)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildTipoChart(context, stats, isMobile),
                ),
                const SizedBox(width: TFSpacing.s12),
                Expanded(
                  child: _buildTopLocaisGPMs(context, stats, isMobile),
                ),
              ],
            )
          else
            Column(
              children: [
                _buildTipoChart(context, stats, isMobile),
                const SizedBox(height: TFSpacing.s12),
                _buildTopLocaisGPMs(context, stats, isMobile),
              ],
            ),
        ],
      ),
    );
  }

  Map<String, dynamic> _calculateStats(List<NotaSAP> notas) {
    int total = notas.length;
    int abertas = 0;
    int concluidas = 0;
    int vencidas = 0;
    int emRisco = 0;
    int semPrazo = 0;
    int noPrazo = 0;

    final porStatus = <String, int>{};
    final porPrioridade = <String, int>{};
    final porTipo = <String, int>{};
    final porLocal = <String, int>{};
    final porGPM = <String, int>{};

    final notasVencidas = <NotaSAP>[];
    final notasEmRisco = <NotaSAP>[];

    for (var nota in notas) {
      final status = nota.statusSistema?.toUpperCase() ?? 'SEM STATUS';
      porStatus[status] = (porStatus[status] ?? 0) + 1;

      final isConcluida = nota.estaConcluida;
      if (isConcluida) {
        concluidas++;
      } else {
        abertas++;
      }

      final prioridade = nota.textPrioridade ?? 'Sem Prioridade';
      porPrioridade[prioridade] = (porPrioridade[prioridade] ?? 0) + 1;

      final tipo = nota.tipo ?? 'Sem Tipo';
      porTipo[tipo] = (porTipo[tipo] ?? 0) + 1;

      final local = nota.local ?? 'Sem Local';
      porLocal[local] = (porLocal[local] ?? 0) + 1;

      final gpm = nota.gpm ?? 'Sem GPM';
      porGPM[gpm] = (porGPM[gpm] ?? 0) + 1;

      final diasRestantes = nota.diasRestantes;
      // Excluir notas concluídas do cálculo de vencidas e em risco
      if (diasRestantes == null) {
        semPrazo++;
      } else if (diasRestantes <= 0 && !isConcluida) {
        // Só contar como vencida se não estiver concluída
        vencidas++;
        notasVencidas.add(nota);
      } else if (diasRestantes <= 30 && !isConcluida) {
        // Só contar como em risco se não estiver concluída
        emRisco++;
        notasEmRisco.add(nota);
      } else if (!isConcluida) {
        // Só contar como no prazo se não estiver concluída
        noPrazo++;
      }
    }

    return {
      'total': total,
      'abertas': abertas,
      'concluidas': concluidas,
      'vencidas': vencidas,
      'emRisco': emRisco,
      'semPrazo': semPrazo,
      'noPrazo': noPrazo,
      'porStatus': porStatus,
      'porPrioridade': porPrioridade,
      'porTipo': porTipo,
      'porLocal': porLocal,
      'porGPM': porGPM,
      'notasVencidas': notasVencidas,
      'notasEmRisco': notasEmRisco,
    };
  }

  double _effectiveTextScale(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
    return scale < 1.0 ? 1.0 : scale;
  }

  Widget _buildOverviewCards(BuildContext context, Map<String, dynamic> stats, bool isMobile) {
    final colors = context.tfColors;

    final cards = [
      _buildModernStatCard(
        context,
        'Total',
        (stats['total'] as int).toString(),
        Icons.description,
        colors.primary,
        isMobile,
      ),
      _buildModernStatCard(
        context,
        'Abertas',
        (stats['abertas'] as int).toString(),
        Icons.folder_open,
        colors.warning,
        isMobile,
      ),
      _buildModernStatCard(
        context,
        'Concluídas',
        (stats['concluidas'] as int).toString(),
        Icons.check_circle,
        colors.success,
        isMobile,
      ),
      _buildModernStatCard(
        context,
        'Vencidas',
        (stats['vencidas'] as int).toString(),
        Icons.warning,
        colors.danger,
        isMobile,
      ),
      _buildModernStatCard(
        context,
        'Em Risco',
        (stats['emRisco'] as int).toString(),
        Icons.error_outline,
        colors.warning,
        isMobile,
      ),
      _buildModernStatCard(
        context,
        'No Prazo',
        (stats['noPrazo'] as int).toString(),
        Icons.schedule,
        colors.info,
        isMobile,
      ),
      _buildModernStatCard(
        context,
        'Sem Prazo',
        (stats['semPrazo'] as int).toString(),
        Icons.help_outline,
        colors.textSecondary,
        isMobile,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveWidth = constraints.maxWidth / _effectiveTextScale(context);
        final crossAxisCount = effectiveWidth < 190
            ? 1
            : (effectiveWidth < 420
                ? 2
                : (effectiveWidth < TFBreakpoints.lg ? 4 : 7));
        return _buildResponsiveOverviewGrid(
          cards: cards,
          crossAxisCount: crossAxisCount,
        );
      },
    );
  }

  Widget _buildResponsiveOverviewGrid({
    required List<Widget> cards,
    required int crossAxisCount,
  }) {
    final rows = <Widget>[];
    for (var i = 0; i < cards.length; i += crossAxisCount) {
      final end = (i + crossAxisCount) > cards.length
          ? cards.length
          : (i + crossAxisCount);
      final rowCards = cards.sublist(i, end);
      if (rows.isNotEmpty) {
        rows.add(const SizedBox(height: TFSpacing.s8));
      }
      if (crossAxisCount == 1) {
        rows.add(rowCards.first);
      } else {
        final rowChildren = <Widget>[];
        for (var j = 0; j < crossAxisCount; j++) {
          if (j > 0) {
            rowChildren.add(const SizedBox(width: TFSpacing.s8));
          }
          rowChildren.add(
            Expanded(
              child: j < rowCards.length ? rowCards[j] : const SizedBox.shrink(),
            ),
          );
        }
        rows.add(
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: rowChildren,
            ),
          ),
        );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: rows,
    );
  }

  Widget _buildModernStatCard(
    BuildContext context,
    String title,
    String value,
    IconData icon,
    Color color,
    bool isMobile,
  ) {
    final typography = context.tfTypography;
    final colors = context.tfColors;

    return TFCard(
      padding: const EdgeInsets.all(TFSpacing.s8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(TFSpacing.s4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(TFRadius.r4),
            ),
            child: Icon(icon, color: color, size: isMobile ? 16 : 18),
          ),
          const SizedBox(width: TFSpacing.s8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  style: typography.cardTitle.copyWith(
                    fontSize: isMobile ? 16 : 18,
                    fontWeight: FontWeight.bold,
                    color: color,
                    height: 1.1,
                  ),
                  softWrap: true,
                ),
                const SizedBox(height: 2),
                Text(
                  title,
                  style: typography.caption.copyWith(
                    fontSize: isMobile ? 10 : 11,
                    color: colors.textSecondary,
                    height: 1.15,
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

  Widget _buildNotasAbertasPorLocalChart(BuildContext context, List<NotaSAP> notas, bool isMobile) {
    return NotasAbertasPorLocalCard(
      notas: notas,
      appTheme: appTheme ?? ThemeService.getCurrentTheme(),
      isMobile: isMobile,
      onSelectLocal: onFilterLocal,
    );
  }

  Widget _buildNotasVencimentoPorMesChart(BuildContext context, List<NotaSAP> notas, bool isMobile) {
    return _NotasVencimentoPorMesCard(
      notas: notas,
      isMobile: isMobile,
      clock: clock,
      onFilterMonth: onFilterMonth,
      activeMonthFilter: activeMonthFilter,
    );
  }

  Widget _buildStatusChart(BuildContext context, Map<String, dynamic> stats, bool isMobile) {
    final colors = context.tfColors;
    final porStatus = stats['porStatus'] as Map<String, int>;
    if (porStatus.isEmpty) {
      return _buildEmptyChart(context, 'Status', isMobile);
    }

    final sortedEntries = porStatus.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topEntries = sortedEntries.take(6).toList();

    return _buildChartCard(
      context,
      'Distribuição por Status',
      Icons.assessment,
      colors.primary,
      PieChart(
        PieChartData(
          pieTouchData: PieTouchData(
            enabled: true,
            touchCallback: (FlTouchEvent event, PieTouchResponse? response) {
              if (onFilterStatusSistema == null) return;
              if (event is FlTapUpEvent) {
                final idx = response?.touchedSection?.touchedSectionIndex;
                if (idx != null && idx >= 0 && idx < topEntries.length) {
                  onFilterStatusSistema!(topEntries[idx].key);
                }
              }
            },
          ),
          sectionsSpace: 2,
          centerSpaceRadius: isMobile ? 40 : 60,
          sections: topEntries.asMap().entries.map((entry) {
            final index = entry.key;
            final item = entry.value;
            final sectionColors = [
              colors.primary,
              colors.success,
              colors.warning,
              colors.danger,
              colors.info,
              Colors.teal,
            ];
            return PieChartSectionData(
              value: item.value.toDouble(),
              title: '${item.value}',
              color: sectionColors[index % sectionColors.length],
              radius: isMobile ? 50 : 70,
              titleStyle: TextStyle(
                fontSize: isMobile ? 12 : 14,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            );
          }).toList(),
        ),
      ),
      _buildLegend(context, topEntries, isMobile, onItemTap: onFilterStatusSistema),
      isMobile,
    );
  }

  Widget _buildPrioridadeChart(BuildContext context, Map<String, dynamic> stats, bool isMobile) {
    final colors = context.tfColors;
    final porPrioridade = stats['porPrioridade'] as Map<String, int>;
    if (porPrioridade.isEmpty) {
      return _buildEmptyChart(context, 'Prioridade', isMobile);
    }

    final sortedEntries = porPrioridade.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topEntries = sortedEntries.take(5).toList();
    final axisScale = _effectiveTextScale(context).clamp(1.0, 1.5);

    return _buildChartCard(
      context,
      'Distribuição por Prioridade',
      Icons.priority_high,
      colors.warning,
      BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: topEntries.isEmpty
              ? 1
              : topEntries.map((e) => e.value).reduce((a, b) => a > b ? a : b).toDouble() * 1.2,
          barTouchData: BarTouchData(
            enabled: true,
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (group) => colors.surfaceSecondary,
            ),
            touchCallback: (FlTouchEvent event, BarTouchResponse? response) {
              if (onFilterPrioridade == null) return;
              if (event is FlTapUpEvent) {
                final idx = response?.spot?.touchedBarGroupIndex;
                if (idx != null && idx >= 0 && idx < topEntries.length) {
                  onFilterPrioridade!(topEntries[idx].key);
                }
              }
            },
          ),
          titlesData: FlTitlesData(
            show: true,
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  if (value.toInt() >= topEntries.length) {
                    return const SizedBox.shrink();
                  }
                  final item = topEntries[value.toInt()];
                  final labelWidget = Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      item.key.length > 8 ? '${item.key.substring(0, 8)}...' : item.key,
                      style: TextStyle(
                        fontSize: isMobile ? 10 : 12,
                        color: colors.textSecondary,
                      ),
                    ),
                  );
                  if (onFilterPrioridade == null) return labelWidget;
                  return MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onFilterPrioridade!(item.key),
                      child: labelWidget,
                    ),
                  );
                },
                reservedSize: (40 * axisScale).ceilToDouble(),
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: ((isMobile ? 40 : 50) * axisScale).ceilToDouble(),
                getTitlesWidget: (value, meta) {
                  return Text(
                    value.toInt().toString(),
                    style: TextStyle(
                      fontSize: isMobile ? 10 : 12,
                      color: colors.textSecondary,
                    ),
                  );
                },
              ),
            ),
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
          ),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: 1,
            getDrawingHorizontalLine: (value) {
              return FlLine(
                color: colors.borderSubtle,
                strokeWidth: 1,
              );
            },
          ),
          borderData: FlBorderData(show: false),
          barGroups: topEntries.asMap().entries.map((entry) {
            final index = entry.key;
            final item = entry.value;
            final barColors = [
              colors.primary,
              colors.info,
              colors.success,
              colors.warning,
              colors.danger,
              Colors.teal,
            ];
            return BarChartGroupData(
              x: index,
              barRods: [
                BarChartRodData(
                  toY: item.value.toDouble(),
                  color: barColors[index % barColors.length],
                  width: isMobile ? 16 : 24,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(8),
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
      null,
      isMobile,
    );
  }

  Widget _buildTipoChart(BuildContext context, Map<String, dynamic> stats, bool isMobile) {
    final colors = context.tfColors;
    final porTipo = stats['porTipo'] as Map<String, int>;
    if (porTipo.isEmpty) {
      return _buildEmptyChart(context, 'Tipo', isMobile);
    }

    final sortedEntries = porTipo.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topEntries = sortedEntries.take(6).toList();
    final axisScale = _effectiveTextScale(context).clamp(1.0, 1.5);

    return _buildChartCard(
      context,
      'Distribuição por Tipo',
      Icons.category,
      colors.info,
      BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: topEntries.isEmpty
              ? 1
              : topEntries.map((e) => e.value).reduce((a, b) => a > b ? a : b).toDouble() * 1.2,
          barTouchData: BarTouchData(
            enabled: true,
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (group) => colors.surfaceSecondary,
            ),
            touchCallback: (FlTouchEvent event, BarTouchResponse? response) {
              if (onFilterTipo == null) return;
              if (event is FlTapUpEvent) {
                final idx = response?.spot?.touchedBarGroupIndex;
                if (idx != null && idx >= 0 && idx < topEntries.length) {
                  onFilterTipo!(topEntries[idx].key);
                }
              }
            },
          ),
          titlesData: FlTitlesData(
            show: true,
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  if (value.toInt() >= topEntries.length) {
                    return const SizedBox.shrink();
                  }
                  final item = topEntries[value.toInt()];
                  final labelWidget = Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      item.key.length > 6 ? '${item.key.substring(0, 6)}...' : item.key,
                      style: TextStyle(
                        fontSize: isMobile ? 10 : 12,
                        color: colors.textSecondary,
                      ),
                    ),
                  );
                  if (onFilterTipo == null) return labelWidget;
                  return MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onFilterTipo!(item.key),
                      child: labelWidget,
                    ),
                  );
                },
                reservedSize: (40 * axisScale).ceilToDouble(),
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: ((isMobile ? 40 : 50) * axisScale).ceilToDouble(),
                getTitlesWidget: (value, meta) {
                  return Text(
                    value.toInt().toString(),
                    style: TextStyle(
                      fontSize: isMobile ? 10 : 12,
                      color: colors.textSecondary,
                    ),
                  );
                },
              ),
            ),
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
          ),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: 1,
            getDrawingHorizontalLine: (value) {
              return FlLine(
                color: colors.borderSubtle,
                strokeWidth: 1,
              );
            },
          ),
          borderData: FlBorderData(show: false),
          barGroups: topEntries.asMap().entries.map((entry) {
            final index = entry.key;
            final item = entry.value;
            final barColors = [
              colors.primary,
              colors.info,
              colors.success,
              colors.warning,
              colors.danger,
              Colors.teal,
            ];
            return BarChartGroupData(
              x: index,
              barRods: [
                BarChartRodData(
                  toY: item.value.toDouble(),
                  color: barColors[index % barColors.length],
                  width: isMobile ? 16 : 24,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(8),
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
      null,
      isMobile,
    );
  }

  Widget _buildPrazoSection(BuildContext context, Map<String, dynamic> stats, bool isMobile) {
    final colors = context.tfColors;
    final notasVencidas = stats['notasVencidas'] as List<NotaSAP>;
    final notasEmRisco = stats['notasEmRisco'] as List<NotaSAP>;

    if (notasVencidas.isEmpty && notasEmRisco.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (notasVencidas.isNotEmpty)
          _buildAlertSection(
            context,
            'Notas Vencidas',
            Icons.error_outline,
            colors.danger,
            notasVencidas,
            isMobile,
          ),
        if (notasVencidas.isNotEmpty && notasEmRisco.isNotEmpty)
          const SizedBox(height: TFSpacing.s12),
        if (notasEmRisco.isNotEmpty)
          _buildAlertSection(
            context,
            'Notas em Risco (0-30 dias)',
            Icons.error_outline,
            colors.warning,
            notasEmRisco,
            isMobile,
          ),
      ],
    );
  }

  Widget _buildAlertSection(
    BuildContext context,
    String title,
    IconData icon,
    Color color,
    List<NotaSAP> notas,
    bool isMobile,
  ) {
    final typography = context.tfTypography;

    return TFCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(TFSpacing.s12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(TFRadius.r8),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(icon, color: color, size: 24),
                const SizedBox(width: TFSpacing.s8),
                Expanded(
                  child: Text(
                    title,
                    style: typography.cardTitle.copyWith(
                      fontSize: isMobile ? 16 : 18,
                    ),
                    softWrap: true,
                  ),
                ),
                const SizedBox(width: TFSpacing.s8),
                TFStatusBadge(
                  label: '${notas.length}',
                  severity: color == context.tfColors.danger ? TFStatusSeverity.danger : TFStatusSeverity.warning,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(TFSpacing.s12),
            child: Column(
              children: notas.take(10).map((nota) {
                final diasRestantes = nota.diasRestantes ?? 0;
                return _buildNotaTile(context, nota, diasRestantes, isMobile);
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotaTile(BuildContext context, NotaSAP nota, int diasRestantes, bool isMobile) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final accentColor = diasRestantes <= 0 ? colors.danger : colors.warning;
    final prazoBadge = TFStatusBadge(
      label: diasRestantes < 0
          ? '${diasRestantes.abs()}d atrasada'
          : diasRestantes == 0
              ? 'Vence hoje'
              : '$diasRestantes dias',
      severity: diasRestantes <= 0 ? TFStatusSeverity.danger : TFStatusSeverity.warning,
    );
    final notaHeader = Wrap(
      spacing: TFSpacing.s8,
      runSpacing: TFSpacing.s4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          nota.nota,
          style: typography.bodyMedium.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        if (nota.tipo != null && nota.tipo!.isNotEmpty)
          TFStatusBadge(
            label: nota.tipo!,
            severity: TFStatusSeverity.neutral,
          ),
      ],
    );

    return Container(
      margin: const EdgeInsets.only(bottom: TFSpacing.s4),
      padding: const EdgeInsets.all(TFSpacing.s8),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        borderRadius: BorderRadius.circular(TFRadius.r4),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stackVertically =
              (constraints.maxWidth / _effectiveTextScale(context)) < 360;

          if (stackVertically) {
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 4,
                    decoration: BoxDecoration(
                      color: accentColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: TFSpacing.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        notaHeader,
                        const SizedBox(height: TFSpacing.s4),
                        Wrap(
                          spacing: TFSpacing.s8,
                          runSpacing: TFSpacing.s4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            prazoBadge,
                            if (nota.dataVencimento != null)
                              Text(
                                _formatDate(nota.dataVencimento!),
                                style: typography.caption.copyWith(
                                  color: colors.textSecondary,
                                ),
                              ),
                          ],
                        ),
                        if ((nota.descricao ?? '').isNotEmpty) ...[
                          const SizedBox(height: TFSpacing.s4),
                          Text(
                            nota.descricao!,
                            style: typography.bodySmall,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            softWrap: true,
                          ),
                        ],
                        if (nota.localInstalacao != null &&
                            nota.localInstalacao!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Local: ${nota.localInstalacao}',
                            style: typography.caption.copyWith(
                              color: colors.textSecondary,
                            ),
                            softWrap: true,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          }

          return Row(
            children: [
              Container(
                width: 4,
                height: 50,
                decoration: BoxDecoration(
                  color: accentColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    notaHeader,
                    const SizedBox(height: 4),
                    Text(
                      nota.descricao ?? '',
                      style: typography.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (nota.localInstalacao != null && nota.localInstalacao!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Local: ${nota.localInstalacao}',
                        style: typography.caption.copyWith(
                          color: colors.textSecondary,
                        ),
                        softWrap: true,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: TFSpacing.s8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  prazoBadge,
                  if (nota.dataVencimento != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      _formatDate(nota.dataVencimento!),
                      style: typography.caption.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTopLocaisGPMs(BuildContext context, Map<String, dynamic> stats, bool isMobile) {
    final colors = context.tfColors;
    final porLocal = stats['porLocal'] as Map<String, int>;
    final porGPM = stats['porGPM'] as Map<String, int>;

    return Column(
      children: [
        _buildTopList(
          context,
          'Top Locais',
          Icons.location_on,
          colors.primary,
          porLocal,
          isMobile,
          onItemTap: onFilterLocal,
        ),
        const SizedBox(height: TFSpacing.s12),
        _buildTopList(
          context,
          'Top GPMs',
          Icons.business,
          colors.info,
          porGPM,
          isMobile,
          onItemTap: onFilterGpm,
        ),
      ],
    );
  }

  Widget _buildTopList(
    BuildContext context,
    String title,
    IconData icon,
    Color color,
    Map<String, int> items,
    bool isMobile, {
    ValueChanged<String>? onItemTap,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    if (items.isEmpty) {
      return _buildEmptyChart(context, title, isMobile);
    }

    final sortedItems = items.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return TFCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(TFSpacing.s12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(TFRadius.r8),
              ),
            ),
            child: Row(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: TFSpacing.s4),
                Expanded(
                  child: Text(
                    title,
                    style: typography.cardTitle.copyWith(
                      fontSize: isMobile ? 16 : 18,
                    ),
                    softWrap: true,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(TFSpacing.s12),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final allowWrap =
                    (constraints.maxWidth / _effectiveTextScale(context)) < 360;
                return Column(
                  children: sortedItems.take(5).toList().asMap().entries.map((entry) {
                    final index = entry.key;
                    final item = entry.value;
                    final itemCard = Container(
                      margin: const EdgeInsets.only(bottom: TFSpacing.s4),
                      padding: const EdgeInsets.all(TFSpacing.s8),
                      decoration: BoxDecoration(
                        color: colors.surfaceSecondary,
                        borderRadius: BorderRadius.circular(TFRadius.r4),
                        border: Border.all(color: colors.borderSubtle),
                      ),
                      child: Row(
                        crossAxisAlignment: allowWrap
                            ? CrossAxisAlignment.start
                            : CrossAxisAlignment.center,
                        children: [
                          Container(
                            constraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 32,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 4,
                            ),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(TFRadius.r4),
                            ),
                            child: Text(
                              '${index + 1}',
                              style: TextStyle(
                                color: color,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              item.key,
                              style: typography.bodySmall.copyWith(
                                fontWeight: FontWeight.w500,
                              ),
                              softWrap: true,
                              overflow: allowWrap ? null : TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: TFSpacing.s8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(TFRadius.r4),
                            ),
                            child: Text(
                              '${item.value}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                    if (onItemTap == null) return itemCard;
                    return MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onItemTap(item.key),
                        child: itemCard,
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChartCard(
    BuildContext context,
    String title,
    IconData icon,
    Color color,
    Widget chart,
    Widget? legend,
    bool isMobile, {
    bool expandHeight = false,
  }) {
    final typography = context.tfTypography;

    return TFCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(TFSpacing.s12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(TFRadius.r8),
              ),
            ),
            child: Row(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: TFSpacing.s4),
                Expanded(
                  child: Text(
                    title,
                    style: typography.cardTitle.copyWith(
                      fontSize: isMobile ? 16 : 18,
                    ),
                    softWrap: true,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(TFSpacing.s12),
            child: expandHeight
                ? chart
                : SizedBox(
                    height: isMobile ? 320 : 400,
                    child: chart,
                  ),
          ),
          if (legend != null) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(TFSpacing.s8),
              child: legend,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyChart(BuildContext context, String title, bool isMobile) {
    return TFCard(
      child: Padding(
        padding: const EdgeInsets.all(TFSpacing.s16),
        child: TFEmptyState(
          icon: Icons.bar_chart,
          title: 'Sem dados de $title',
          description: 'Nenhum dado encontrado para exibição no momento.',
        ),
      ),
    );
  }

  Widget _buildLegend(
    BuildContext context,
    List<MapEntry<String, int>> entries,
    bool isMobile, {
    ValueChanged<String>? onItemTap,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    final legendColors = [
      colors.primary,
      colors.success,
      colors.warning,
      colors.danger,
      colors.info,
      Colors.teal,
    ];

    return Wrap(
      spacing: TFSpacing.s8,
      runSpacing: TFSpacing.s4,
      children: entries.asMap().entries.map((entry) {
        final index = entry.key;
        final item = entry.value;
        final legendItem = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: legendColors[index % legendColors.length],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                item.key,
                style: typography.caption,
                softWrap: true,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              '(${item.value})',
              style: typography.caption.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        );
        if (onItemTap == null) return legendItem;
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onItemTap(item.key),
            child: legendItem,
          ),
        );
      }).toList(),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}

/// Card puro de "Notas Abertas por Local" utilizado por [NotasSAPDashboardView].
///
/// No tema Claro ([AppTheme.light]) com largura local estreita
/// (`availableWidth < narrowLayoutMaxWidth`), apresenta cada local por extenso
/// com quebra natural, a quantidade uma única vez alinhada à direita e a barra
/// proporcional embaixo, crescendo em altura sem rolagem interna.
/// No desktop e nos demais temas ([AppTheme.axia], [AppTheme.dark]), preserva
/// o gráfico horizontal original.
class NotasAbertasPorLocalCard extends StatelessWidget {
  static const double narrowLayoutMaxWidth = TFBreakpoints.xs;

  static const Key claroNarrowListKey = Key(
    'notas_abertas_locais_claro_narrow_list',
  );
  static const Key legacyChartListKey = Key(
    'notas_abertas_locais_legacy_list',
  );

  static Key rowKey(int index) =>
      ValueKey<String>('notas_abertas_local_row_$index');
  static Key trackKey(int index) =>
      ValueKey<String>('notas_abertas_local_track_$index');
  static Key barKey(int index) =>
      ValueKey<String>('notas_abertas_local_bar_$index');

  final List<NotaSAP> notas;
  final AppTheme appTheme;
  final bool? isMobile;
  final ValueChanged<String>? onSelectLocal;

  const NotasAbertasPorLocalCard({
    super.key,
    required this.notas,
    required this.appTheme,
    this.isMobile,
    this.onSelectLocal,
  });

  static bool shouldUseClaroNarrowLayout({
    required AppTheme appTheme,
    required double availableWidth,
  }) {
    return appTheme == AppTheme.light && availableWidth < narrowLayoutMaxWidth;
  }

  static List<MapEntry<String, int>> calcularTopLocaisAbertos(
    List<NotaSAP> notas,
  ) {
    final abertasPorLocal = <String, int>{};
    for (final nota in notas) {
      final status = nota.statusSistema?.toUpperCase() ?? '';
      if (!status.contains('MSEN')) {
        final local = nota.local ?? 'Sem Local';
        abertasPorLocal[local] = (abertasPorLocal[local] ?? 0) + 1;
      }
    }

    final sortedEntries = abertasPorLocal.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sortedEntries.take(10).toList();
  }

  static List<Color> resolveBarColors(TFSemanticColors colors) {
    return [
      colors.primary,
      colors.info,
      colors.success,
      colors.warning,
      colors.danger,
      Colors.teal,
      Colors.cyan,
      Colors.indigo,
      Colors.deepPurple,
      Colors.blueGrey,
    ];
  }

  static double calculateBarFactor(int value, double maxValue) {
    if (maxValue <= 0 || value <= 0) {
      return 0.0;
    }
    return (value / maxValue).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final effectiveIsMobile = isMobile ?? Responsive.isMobile(context);
    final topEntries = calcularTopLocaisAbertos(notas);

    if (topEntries.isEmpty) {
      return const TFCard(
        child: Padding(
          padding: EdgeInsets.all(TFSpacing.s16),
          child: TFEmptyState(
            icon: Icons.bar_chart,
            title: 'Sem dados de Notas Abertas por Local',
            description: 'Nenhum dado encontrado para exibição no momento.',
          ),
        ),
      );
    }

    final maxValue = topEntries
        .map((e) => e.value)
        .reduce((a, b) => a > b ? a : b)
        .toDouble();

    if (appTheme == AppTheme.light && effectiveIsMobile) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final useClaroNarrow = shouldUseClaroNarrowLayout(
            appTheme: appTheme,
            availableWidth: constraints.maxWidth,
          );
          return _buildCard(
            context,
            colors: colors,
            typography: typography,
            topEntries: topEntries,
            maxValue: maxValue,
            effectiveIsMobile: effectiveIsMobile,
            useClaroNarrow: useClaroNarrow,
          );
        },
      );
    }

    return _buildCard(
      context,
      colors: colors,
      typography: typography,
      topEntries: topEntries,
      maxValue: maxValue,
      effectiveIsMobile: effectiveIsMobile,
      useClaroNarrow: false,
    );
  }

  Widget _buildCard(
    BuildContext context, {
    required TFSemanticColors colors,
    required TFTypography typography,
    required List<MapEntry<String, int>> topEntries,
    required double maxValue,
    required bool effectiveIsMobile,
    required bool useClaroNarrow,
  }) {
    return TFCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(TFSpacing.s12),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.08),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(TFRadius.r8),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.location_on, color: colors.primary, size: 20),
                const SizedBox(width: TFSpacing.s4),
                Expanded(
                  child: Text(
                    'Notas Abertas por Local',
                    style: typography.cardTitle.copyWith(
                      fontSize: (effectiveIsMobile || useClaroNarrow) ? 16 : 18,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(TFSpacing.s12),
            child: useClaroNarrow
                ? _buildClaroNarrowList(
                    context,
                    topEntries,
                    maxValue,
                  )
                : SizedBox(
                    height: effectiveIsMobile ? 320 : 400,
                    child: _buildLegacyHorizontalBarChart(
                      context,
                      topEntries,
                      maxValue,
                      effectiveIsMobile,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildClaroNarrowList(
    BuildContext context,
    List<MapEntry<String, int>> entries,
    double maxValue,
  ) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final barColors = resolveBarColors(colors);

    return Column(
      key: claroNarrowListKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: entries.asMap().entries.map((entry) {
        final index = entry.key;
        final item = entry.value;
        final percentage = calculateBarFactor(item.value, maxValue);
        final color = barColors[index % barColors.length];
        final isLast = index == entries.length - 1;

        return Padding(
          key: rowKey(index),
          padding: EdgeInsets.only(bottom: isLast ? 0 : TFSpacing.s12),
          child: MouseRegion(
            cursor: onSelectLocal != null
                ? SystemMouseCursors.click
                : MouseCursor.defer,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onSelectLocal != null ? () => onSelectLocal!(item.key) : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          item.key,
                          style: typography.bodySmall.copyWith(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                          softWrap: true,
                        ),
                      ),
                      const SizedBox(width: TFSpacing.s8),
                      Text(
                        item.value.toString(),
                        style: typography.bodySmall.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                        textAlign: TextAlign.right,
                      ),
                    ],
                  ),
                  const SizedBox(height: TFSpacing.s4),
                  Container(
                    key: trackKey(index),
                    height: 10,
                    alignment: Alignment.centerLeft,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: colors.surfaceSecondary,
                      borderRadius: BorderRadius.circular(TFRadius.r4),
                    ),
                    child: percentage > 0
                        ? FractionallySizedBox(
                            widthFactor: percentage,
                            alignment: Alignment.centerLeft,
                            child: Container(
                              key: barKey(index),
                              height: 10,
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(TFRadius.r4),
                              ),
                            ),
                          )
                        : null,
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildLegacyHorizontalBarChart(
    BuildContext context,
    List<MapEntry<String, int>> entries,
    double maxValue,
    bool isMobile,
  ) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final barColors = resolveBarColors(colors);

    return SizedBox(
      height: isMobile ? 380 : 460,
      child: ListView(
        key: legacyChartListKey,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: entries.asMap().entries.map((entry) {
          final index = entry.key;
          final item = entry.value;
          final valor = item.value.toDouble();
          final percentage = calculateBarFactor(item.value, maxValue);
          final color = barColors[index % barColors.length];

          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: MouseRegion(
              cursor: onSelectLocal != null
                  ? SystemMouseCursors.click
                  : MouseCursor.defer,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onSelectLocal != null ? () => onSelectLocal!(item.key) : null,
                child: Row(
                  children: [
                    SizedBox(
                      width: isMobile ? 60 : 70,
                      child: Text(
                        item.key.length > (isMobile ? 8 : 12)
                            ? '${item.key.substring(0, isMobile ? 8 : 12)}...'
                            : item.key,
                        style: typography.caption.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: isMobile ? 24 : 28,
                        child: Stack(
                          clipBehavior: Clip.hardEdge,
                          children: [
                            Container(
                              height: isMobile ? 24 : 28,
                              decoration: BoxDecoration(
                                color: colors.surfaceSecondary,
                                borderRadius: BorderRadius.circular(TFRadius.r4),
                              ),
                            ),
                            if (percentage > 0)
                              FractionallySizedBox(
                                widthFactor: percentage,
                                alignment: Alignment.centerLeft,
                                child: Container(
                                  height: isMobile ? 24 : 28,
                                  decoration: BoxDecoration(
                                    color: color,
                                    borderRadius: BorderRadius.circular(
                                      TFRadius.r4,
                                    ),
                                  ),
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  child: valor > 0
                                      ? Text(
                                          valor.toInt().toString(),
                                          style: typography.caption.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        )
                                      : const SizedBox.shrink(),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: isMobile ? 30 : 35,
                      child: Text(
                        valor.toInt().toString(),
                        style: typography.caption.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.right,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _NotasVencimentoPorMesCard extends StatefulWidget {
  final List<NotaSAP> notas;
  final bool isMobile;
  final DateTime Function()? clock;
  final ValueChanged<DateTimeRange>? onFilterMonth;
  final DateTimeRange? activeMonthFilter;

  const _NotasVencimentoPorMesCard({
    required this.notas,
    required this.isMobile,
    this.clock,
    this.onFilterMonth,
    this.activeMonthFilter,
  });

  @override
  State<_NotasVencimentoPorMesCard> createState() =>
      _NotasVencimentoPorMesCardState();
}

class _NotasVencimentoPorMesCardState extends State<_NotasVencimentoPorMesCard> {
  static const int _rolling12MonthsValue = -1;
  static const List<String> _nomesMeses = [
    'Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun',
    'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez',
  ];

  int? _anoSelecionado;

  bool _isMonthSelected(int year, int month) {
    final active = widget.activeMonthFilter;
    if (active == null) return false;
    final inicioMes = DateTime(year, month, 1);
    final fimMes = DateTime(year, month + 1, 0);
    final activeInicio = DateTime(active.start.year, active.start.month, active.start.day);
    final activeFim = DateTime(active.end.year, active.end.month, active.end.day);
    return activeInicio == inicioMes && activeFim == fimMes;
  }

  double _effectiveTextScale(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
    return scale < 1.0 ? 1.0 : scale;
  }

  Color _getColorForMonth(int mes, {required bool isDark}) {
    final colors = isDark
        ? const [
            TFPrimitiveColors.blue300,
            TFPrimitiveColors.blue400,
            TFPrimitiveColors.blue500,
            TFPrimitiveColors.blue600,
          ]
        : const [
            TFPrimitiveColors.blue600,
            TFPrimitiveColors.blue700,
            TFPrimitiveColors.blue800,
            TFPrimitiveColors.navy800,
          ];
    return colors[(mes - 1) % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textScale = _effectiveTextScale(context);
    final clampedScale = textScale.clamp(1.0, 2.0);
    final hideInlineBarLabel = widget.isMobile || textScale > 1.15;

    final now = widget.clock?.call() ?? DateTime.now();
    final anosDisponiveis = <int>{
      now.year,
      now.year + 1,
      for (final nota in widget.notas)
        if (nota.dataVencimento != null) nota.dataVencimento!.year,
    }.toList()
      ..sort();

    final anoSelecionado =
        (_anoSelecionado != null && anosDisponiveis.contains(_anoSelecionado))
            ? _anoSelecionado
            : null;
    final isRollingMode = anoSelecionado == null;

    final buckets = <({String label, int year, int monthNumber, int count})>[];
    var anteriores = 0;
    var posteriores = 0;

    if (isRollingMode) {
      final counts = List<int>.filled(12, 0);
      final inicioJanela = DateTime(now.year, now.month, 1);
      final fimJanelaExclusivo = DateTime(now.year, now.month + 12, 1);

      for (final nota in widget.notas) {
        final vencimento = nota.dataVencimento;
        if (vencimento == null) continue;
        final mesVencimento = DateTime(vencimento.year, vencimento.month, 1);
        if (mesVencimento.isBefore(inicioJanela)) {
          anteriores++;
        } else if (!mesVencimento.isBefore(fimJanelaExclusivo)) {
          posteriores++;
        } else {
          final index =
              (vencimento.year - now.year) * 12 + (vencimento.month - now.month);
          if (index >= 0 && index < 12) {
            counts[index]++;
          }
        }
      }

      for (var i = 0; i < 12; i++) {
        final mesRef = DateTime(now.year, now.month + i, 1);
        final anoCurto = (mesRef.year % 100).toString().padLeft(2, '0');
        buckets.add((
          label: '${_nomesMeses[mesRef.month - 1]}/$anoCurto',
          year: mesRef.year,
          monthNumber: mesRef.month,
          count: counts[i],
        ));
      }
    } else {
      final counts = List<int>.filled(12, 0);
      for (final nota in widget.notas) {
        final vencimento = nota.dataVencimento;
        if (vencimento == null) continue;
        if (vencimento.year < anoSelecionado) {
          anteriores++;
        } else if (vencimento.year > anoSelecionado) {
          posteriores++;
        } else {
          counts[vencimento.month - 1]++;
        }
      }

      for (var mes = 1; mes <= 12; mes++) {
        buckets.add((
          label: _nomesMeses[mes - 1],
          year: anoSelecionado,
          monthNumber: mes,
          count: counts[mes - 1],
        ));
      }
    }

    final hasPositive = buckets.any((b) => b.count > 0);
    final maxValue = hasPositive
        ? buckets.map((b) => b.count).reduce((a, b) => a > b ? a : b) * 1.2
        : 10.0;

    final title = isRollingMode
        ? 'Notas por Vencimento (Próx. 12m)'
        : 'Notas que Vencem em $anoSelecionado';
    final selectorLabel = isRollingMode ? 'Próx. 12m' : '$anoSelecionado';

    final labelWidth = ((isRollingMode
                ? (widget.isMobile ? 48.0 : 54.0)
                : (widget.isMobile ? 36.0 : 40.0)) *
            clampedScale)
        .ceilToDouble();
    final countWidth =
        ((widget.isMobile ? 30.0 : 35.0) * clampedScale).ceilToDouble();
    final barHeight =
        ((widget.isMobile ? 22.0 : 24.0) * clampedScale).ceilToDouble();

    final rows = buckets.map((bucket) {
      final percentage = maxValue > 0 ? (bucket.count / maxValue) : 0.0;
      final barColor = _getColorForMonth(bucket.monthNumber, isDark: isDark);
      final isSelected = _isMonthSelected(bucket.year, bucket.monthNumber);
      final canTap =
          widget.onFilterMonth != null && (bucket.count > 0 || isSelected);

      final rowContent = Container(
        padding: const EdgeInsets.symmetric(vertical: 3),
        decoration: isSelected
            ? BoxDecoration(
                color: colors.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(TFRadius.r4),
              )
            : null,
        child: Row(
          children: [
            SizedBox(
              width: labelWidth,
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    bucket.label,
                    style: typography.caption.copyWith(
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                      color: isSelected ? colors.primary : colors.textPrimary,
                    ),
                    maxLines: 1,
                    softWrap: false,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SizedBox(
                height: barHeight,
                child: Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    Container(
                      height: barHeight,
                      decoration: BoxDecoration(
                        color: colors.surfaceSecondary,
                        borderRadius: BorderRadius.circular(TFRadius.r4),
                      ),
                    ),
                    if (percentage > 0)
                      FractionallySizedBox(
                        widthFactor: percentage,
                        alignment: Alignment.centerLeft,
                        child: Container(
                          height: barHeight,
                          decoration: BoxDecoration(
                            color: barColor,
                            borderRadius: BorderRadius.circular(TFRadius.r4),
                          ),
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: (!hideInlineBarLabel && bucket.count > 0)
                              ? Text(
                                  bucket.count.toString(),
                                  style: typography.caption.copyWith(
                                    color: barColor.computeLuminance() > 0.45
                                        ? TFPrimitiveColors.slate900
                                        : TFPrimitiveColors.slate50,
                                    fontWeight: FontWeight.bold,
                                  ),
                                )
                              : null,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: countWidth,
              child: Text(
                bucket.count.toString(),
                style: typography.caption.copyWith(
                  fontWeight: FontWeight.bold,
                  color: isSelected ? colors.primary : colors.textPrimary,
                ),
                textAlign: TextAlign.right,
                maxLines: 1,
                softWrap: false,
              ),
            ),
          ],
        ),
      );

      if (!canTap) return rowContent;
      return MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            widget.onFilterMonth!(
              DateTimeRange(
                start: DateTime(bucket.year, bucket.monthNumber, 1),
                end: DateTime(bucket.year, bucket.monthNumber + 1, 0),
              ),
            );
          },
          child: rowContent,
        ),
      );
    }).toList();

    final hasResumoForaJanela = anteriores > 0 || posteriores > 0;
    final posteriorLabel =
        isRollingMode ? 'Após 12m: $posteriores' : 'Posteriores a $anoSelecionado: $posteriores';
    final anteriorLabel =
        isRollingMode ? 'Anteriores: $anteriores' : 'Anteriores a $anoSelecionado: $anteriores';

    final viewportWidth = MediaQuery.sizeOf(context).width;
    final stackHeaderSelector =
        (viewportWidth / textScale) < 360 || (widget.isMobile && textScale >= 1.5);

    final selectorButton = PopupMenuButton<int>(
      key: NotasSAPDashboardView.vencimentoPeriodoSelectorKey,
      tooltip: 'Selecionar horizonte de vencimento',
      initialValue: anoSelecionado ?? _rolling12MonthsValue,
      onSelected: (value) {
        setState(() {
          _anoSelecionado = value == _rolling12MonthsValue ? null : value;
        });
      },
      itemBuilder: (context) => [
        PopupMenuItem<int>(
          value: _rolling12MonthsValue,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isRollingMode ? Icons.check : Icons.calendar_view_month,
                size: 16,
                color: isRollingMode ? colors.primary : colors.textSecondary,
              ),
              const SizedBox(width: 8),
              const Text('Próx. 12 meses'),
            ],
          ),
        ),
        const PopupMenuDivider(height: 8),
        for (final ano in anosDisponiveis)
          PopupMenuItem<int>(
            value: ano,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  anoSelecionado == ano ? Icons.check : Icons.calendar_today,
                  size: 16,
                  color: anoSelecionado == ano
                      ? colors.primary
                      : colors.textSecondary,
                ),
                const SizedBox(width: 8),
                Text('$ano'),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(TFRadius.r4),
          border: Border.all(color: colors.borderSubtle),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              selectorLabel,
              style: typography.caption.copyWith(
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
              maxLines: 1,
              softWrap: false,
            ),
            const SizedBox(width: 2),
            Icon(
              Icons.arrow_drop_down,
              size: 16,
              color: colors.textSecondary,
            ),
          ],
        ),
      ),
    );

    final titleRow = Row(
      children: [
        Icon(Icons.calendar_today, color: colors.primary, size: 20),
        const SizedBox(width: TFSpacing.s4),
        Expanded(
          child: Text(
            title,
            style: typography.cardTitle.copyWith(
              fontSize: widget.isMobile ? 16 : 18,
            ),
            softWrap: true,
          ),
        ),
      ],
    );

    return TFCard(
      key: NotasSAPDashboardView.vencimentoPorMesCardKey,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(TFSpacing.s12),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.08),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(TFRadius.r8),
              ),
            ),
            child: stackHeaderSelector
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      titleRow,
                      const SizedBox(height: TFSpacing.s8),
                      selectorButton,
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: titleRow),
                      const SizedBox(width: TFSpacing.s8),
                      selectorButton,
                    ],
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(TFSpacing.s12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: rows,
            ),
          ),
          if (hasResumoForaJanela) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: TFSpacing.s12,
                vertical: TFSpacing.s8,
              ),
              child: Wrap(
                spacing: TFSpacing.s12,
                runSpacing: TFSpacing.s4,
                children: [
                  if (anteriores > 0)
                    Text(
                      anteriorLabel,
                      style: typography.caption.copyWith(
                        color: colors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  if (posteriores > 0)
                    Text(
                      posteriorLabel,
                      style: typography.caption.copyWith(
                        color: colors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
