import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/at.dart';
import '../utils/responsive.dart';
import 'common/sap_table_style.dart';

class AtsDashboardView extends StatelessWidget {
  final List<AT> ats;
  final Set<String> atsProgramadasIds;

  const AtsDashboardView({
    super.key,
    required this.ats,
    this.atsProgramadasIds = const {},
  });

  /// Normaliza chaves textuais (remove espaços nas extremidades, NBSP/caracteres invisíveis e colapsa espaços internos)
  /// apenas para agrupamento visual no Dashboard, sem alterar registros no banco.
  static String normalizarChaveAgrupamento(
    String? valor, {
    required String fallback,
    bool uppercase = true,
  }) {
    if (valor == null) return fallback;
    final cleaned = valor
        .replaceAll(RegExp(r'[\u00A0\u200B-\u200D\uFEFF]'), ' ')
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ');
    if (cleaned.isEmpty) return fallback;
    return uppercase ? cleaned.toUpperCase() : cleaned;
  }

  bool _isAtConcluida(AT at) {
    final statusUsr = normalizarChaveAgrupamento(at.statusUsuario, fallback: '');
    final statusSis = normalizarChaveAgrupamento(at.statusSistema, fallback: '');
    return statusUsr.contains('CONC') ||
        statusSis.contains('ENCE') ||
        statusSis.contains('ENTE');
  }

  bool _isAtCancelada(AT at) {
    final statusUsr = normalizarChaveAgrupamento(at.statusUsuario, fallback: '');
    final statusSis = normalizarChaveAgrupamento(at.statusSistema, fallback: '');
    return statusUsr.contains('CANC') || statusSis.contains('CANC');
  }

  Map<String, dynamic> _calculateStats(List<AT> listaAts) {
    int total = listaAts.length;
    int abertas = 0;
    int concluidas = 0;
    int canceladas = 0;
    int programadas = 0;
    int naoProgramadas = 0;
    int vencidas = 0;
    int emRisco = 0;
    int noPrazo = 0;
    int semPrazo = 0;

    final porStatusUsr = <String, int>{};
    final porStatusSis = <String, int>{};
    final porLocal = <String, int>{};
    final porCntrTrab = <String, int>{};

    final atsVencidas = <AT>[];
    final atsEmRisco = <AT>[];

    final now = DateTime.now();
    final hojeSemHora = DateTime(now.year, now.month, now.day);

    for (var at in listaAts) {
      final statusUsr = normalizarChaveAgrupamento(
        at.statusUsuario,
        fallback: 'SEM STATUS',
      );
      porStatusUsr[statusUsr] = (porStatusUsr[statusUsr] ?? 0) + 1;

      final statusSis = normalizarChaveAgrupamento(
        at.statusSistema,
        fallback: 'SEM STATUS',
      );
      porStatusSis[statusSis] = (porStatusSis[statusSis] ?? 0) + 1;

      final isCanc = _isAtCancelada(at);
      final isConc = _isAtConcluida(at);

      if (isCanc) {
        canceladas++;
      } else if (isConc) {
        concluidas++;
      } else {
        abertas++;
      }

      final isProg = atsProgramadasIds.contains(at.id);
      if (isProg) {
        programadas++;
      } else {
        naoProgramadas++;
      }

      final local = normalizarChaveAgrupamento(
        at.local ?? at.edificacao,
        fallback: 'Sem Local',
        uppercase: false,
      );
      porLocal[local] = (porLocal[local] ?? 0) + 1;

      final cntr = normalizarChaveAgrupamento(
        at.cntrTrab,
        fallback: 'Sem CntrTrab',
        uppercase: false,
      );
      porCntrTrab[cntr] = (porCntrTrab[cntr] ?? 0) + 1;

      final fim = at.dataFim;
      if (fim == null) {
        semPrazo++;
      } else {
        final fimSemHora = DateTime(fim.year, fim.month, fim.day);
        final diffDias = fimSemHora.difference(hojeSemHora).inDays;

        if (!isConc && !isCanc) {
          if (diffDias < 0) {
            vencidas++;
            atsVencidas.add(at);
          } else if (diffDias <= 7) {
            emRisco++;
            atsEmRisco.add(at);
          } else {
            noPrazo++;
          }
        }
      }
    }

    // Ordenar vencidas pelas mais antigas em atraso primeiro
    atsVencidas.sort((a, b) {
      final da = a.dataFim ?? DateTime.now();
      final db = b.dataFim ?? DateTime.now();
      return da.compareTo(db);
    });

    return {
      'total': total,
      'abertas': abertas,
      'concluidas': concluidas,
      'canceladas': canceladas,
      'programadas': programadas,
      'naoProgramadas': naoProgramadas,
      'vencidas': vencidas,
      'emRisco': emRisco,
      'noPrazo': noPrazo,
      'semPrazo': semPrazo,
      'porStatusUsr': porStatusUsr,
      'porStatusSis': porStatusSis,
      'porLocal': porLocal,
      'porCntrTrab': porCntrTrab,
      'atsVencidas': atsVencidas,
      'atsEmRisco': atsEmRisco,
    };
  }

  bool _isLightClaroTheme(BuildContext context) {
    if (Theme.of(context).brightness != Brightness.light) return false;
    return context.tfColors.background != TFPrimitiveColors.axiaOffWhite;
  }

  double _effectiveTextScale(BuildContext context) {
    return MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 3.0);
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final isClaro = _isLightClaroTheme(context);
    final textScale = _effectiveTextScale(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final useSingleColumnSections = isClaro
        ? (isMobile || (screenWidth < 900 && textScale > 1.25))
        : isMobile;
    final stats = _calculateStats(ats);

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? TFSpacing.s8 : TFSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildContextBanner(context, stats),
          const SizedBox(height: TFSpacing.s12),
          _buildOverviewCards(context, stats, isMobile),
          const SizedBox(height: TFSpacing.s16),
          if (!useSingleColumnSections)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildAtsPorFimBaseMesChart(context, ats, isMobile),
                ),
                const SizedBox(width: TFSpacing.s12),
                Expanded(
                  child: _buildAtsAbertasPorLocalChart(context, ats, isMobile),
                ),
              ],
            )
          else ...[
            _buildAtsPorFimBaseMesChart(context, ats, isMobile),
            const SizedBox(height: TFSpacing.s16),
            _buildAtsAbertasPorLocalChart(context, ats, isMobile),
          ],
          const SizedBox(height: TFSpacing.s16),
          if (!useSingleColumnSections)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildAtsPorStatusChart(context, stats, isMobile),
                ),
                const SizedBox(width: TFSpacing.s12),
                Expanded(
                  child: _buildAtsCriticasList(context, stats, isMobile),
                ),
              ],
            )
          else ...[
            _buildAtsPorStatusChart(context, stats, isMobile),
            const SizedBox(height: TFSpacing.s16),
            _buildAtsCriticasList(context, stats, isMobile),
          ],
          const SizedBox(height: TFSpacing.s16),
          _buildRankingsSection(context, stats, useSingleColumnSections),
        ],
      ),
    );
  }

  Widget _buildContextBanner(
    BuildContext context,
    Map<String, dynamic> stats,
  ) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final total = stats['total'] as int;
    final abertas = stats['abertas'] as int;
    final concluidas = stats['concluidas'] as int;
    final canceladas = stats['canceladas'] as int;
    final accent = SapTableStyle.toolbarAccent(context);
    final isClaro = _isLightClaroTheme(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(TFRadius.r8),
        border: Border.all(color: SapTableStyle.enabledBorderColor(context)),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (isClaro)
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(Icons.insights_outlined, size: 16, color: accent),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Universo carregado: $total ATs',
                    style: typography.labelMedium.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.insights_outlined, size: 16, color: accent),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Universo carregado: $total ATs',
                    style: typography.labelMedium.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          Text(
            '($abertas abertas · $concluidas concluídas · $canceladas canceladas)',
            style: typography.caption.copyWith(
              fontSize: 12,
              color: colors.textSecondary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewCards(
    BuildContext context,
    Map<String, dynamic> stats,
    bool isMobile,
  ) {
    final colors = context.tfColors;
    final total = stats['total'] as int;
    final abertas = stats['abertas'] as int;
    final canceladas = stats['canceladas'] as int;
    final vencidas = stats['vencidas'] as int;

    double calcPerc(int val) => total > 0 ? (val / total) * 100 : 0.0;
    final String? vencidasSub = (abertas > 0 && vencidas > 0)
        ? '${((vencidas / abertas) * 100).toStringAsFixed(0)}% das abertas'
        : null;
    final String? totalSub = canceladas > 0 ? '$canceladas canceladas' : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final cards = [
          _buildKpiCard(
            context,
            'Total de ATs',
            total,
            null,
            colors.primary,
            Icons.assignment,
            subtitle: totalSub,
          ),
          _buildKpiCard(
            context,
            'Abertas (CRSI)',
            abertas,
            calcPerc(abertas),
            (Theme.of(context).brightness == Brightness.light &&
                    !_isLightClaroTheme(context))
                ? TFPrimitiveColors.amber700
                : colors.warning,
            Icons.pending_actions,
          ),
          _buildKpiCard(
            context,
            'Concluídas',
            stats['concluidas'] as int,
            calcPerc(stats['concluidas'] as int),
            colors.success,
            Icons.check_circle_outline,
          ),
          _buildKpiCard(
            context,
            'Programadas',
            stats['programadas'] as int,
            calcPerc(stats['programadas'] as int),
            colors.info,
            Icons.event_available,
          ),
          _buildKpiCard(
            context,
            'Não Programadas',
            stats['naoProgramadas'] as int,
            calcPerc(stats['naoProgramadas'] as int),
            const Color(0xFF8B5CF6),
            Icons.event_busy,
          ),
          _buildKpiCard(
            context,
            'Em Atraso',
            vencidas,
            calcPerc(vencidas),
            colors.danger,
            Icons.warning_amber_rounded,
            subtitle: vencidasSub,
          ),
        ];

        final isClaro = _isLightClaroTheme(context);

        if (!isClaro) {
          if (!isMobile && constraints.maxWidth >= 1020) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (int i = 0; i < cards.length; i++) ...[
                  Expanded(child: cards[i]),
                  if (i < cards.length - 1) const SizedBox(width: TFSpacing.s12),
                ],
              ],
            );
          }

          final int cols = isMobile ? 2 : 3;
          final double spacing = isMobile ? TFSpacing.s8 : TFSpacing.s12;
          final double itemWidth =
              ((constraints.maxWidth - (spacing * (cols - 1))) / cols)
                  .clamp(130.0, 420.0);

          return Wrap(
            spacing: spacing,
            runSpacing: spacing,
            alignment: WrapAlignment.start,
            children: cards
                .map((card) => SizedBox(width: itemWidth, child: card))
                .toList(),
          );
        }

        final textScale = _effectiveTextScale(context);

        if (!isMobile && constraints.maxWidth >= 1020 && textScale <= 1.25) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (int i = 0; i < cards.length; i++) ...[
                Expanded(child: cards[i]),
                if (i < cards.length - 1) const SizedBox(width: TFSpacing.s12),
              ],
            ],
          );
        }

        final double spacing = isMobile ? TFSpacing.s8 : TFSpacing.s12;
        final int cols;
        if (isMobile) {
          final double minTwoColWidth = 148.0 * textScale.clamp(1.0, 1.8);
          final double twoColItemWidth = (constraints.maxWidth - spacing) / 2;
          cols = twoColItemWidth < minTwoColWidth ? 1 : 2;
        } else {
          cols = (constraints.maxWidth < 680 || textScale > 1.35) ? 2 : 3;
        }

        final double itemWidth = cols == 1
            ? constraints.maxWidth
            : ((constraints.maxWidth - (spacing * (cols - 1))) / cols)
                .floorToDouble()
                .clamp(0.0, constraints.maxWidth);

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          alignment: WrapAlignment.start,
          children: cards
              .map((card) => SizedBox(width: itemWidth, child: card))
              .toList(),
        );
      },
    );
  }

  Widget _buildKpiCard(
    BuildContext context,
    String title,
    int valor,
    double? percentual,
    Color corTema,
    IconData icon, {
    String? subtitle,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isClaro = _isLightClaroTheme(context);

    if (!isClaro) {
      return TFCard(
        padding: const EdgeInsets.all(TFSpacing.s12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: typography.caption.copyWith(
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(icon, size: 18, color: corTema),
              ],
            ),
            const SizedBox(height: TFSpacing.s8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  valor.toString(),
                  style: typography.sectionTitle.copyWith(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: corTema,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (percentual != null) ...[
                  const SizedBox(width: 6),
                  Text(
                    '${percentual.toStringAsFixed(0)}%',
                    style: typography.caption.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: typography.micro.copyWith(
                  fontSize: 11,
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      );
    }

    return TFCard(
      padding: const EdgeInsets.all(TFSpacing.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: typography.caption.copyWith(
                    color: colors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: TFSpacing.s4),
              Icon(icon, size: 18, color: corTema),
            ],
          ),
          const SizedBox(height: TFSpacing.s8),
          Wrap(
            spacing: 6,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                valor.toString(),
                style: typography.sectionTitle.copyWith(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: corTema,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (percentual != null)
                Text(
                  '${percentual.toStringAsFixed(0)}%',
                  style: typography.caption.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: typography.micro.copyWith(
                fontSize: 11,
                color: colors.textSecondary,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAtsPorFimBaseMesChart(BuildContext context, List<AT> listaAts, bool isMobile) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final anoAtual = DateTime.now().year;

    final mesLabels = ['Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun', 'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez'];
    final totaisPorMes = List<int>.filled(12, 0);
    final concPorMes = List<int>.filled(12, 0);

    for (var at in listaAts) {
      final fim = at.dataFim;
      if (fim == null || fim.year != anoAtual) continue;
      if (_isAtCancelada(at)) continue;

      final mIdx = fim.month - 1;
      if (mIdx >= 0 && mIdx < 12) {
        totaisPorMes[mIdx]++;
        if (_isAtConcluida(at)) {
          concPorMes[mIdx]++;
        }
      }
    }

    int maxVal = 0;
    for (int i = 0; i < 12; i++) {
      if (totaisPorMes[i] > maxVal) maxVal = totaisPorMes[i];
    }
    if (maxVal == 0) maxVal = 10;

    final barGroups = List.generate(12, (i) {
      return BarChartGroupData(
        x: i,
        barRods: [
          BarChartRodData(
            toY: totaisPorMes[i].toDouble(),
            color: colors.primary,
            width: isMobile ? 8 : 12,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
          ),
          BarChartRodData(
            toY: concPorMes[i].toDouble(),
            color: colors.success,
            width: isMobile ? 8 : 12,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
          ),
        ],
      );
    });

    final isClaro = _isLightClaroTheme(context);

    if (!isClaro) {
      return TFCard(
        padding: const EdgeInsets.all(TFSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.calendar_month, color: colors.primary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'ATs por Fim Base em $anoAtual',
                    style: typography.cardTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildLegendIndicatorOriginal(colors.primary, 'Total'),
                    const SizedBox(width: 8),
                    _buildLegendIndicatorOriginal(colors.success, 'Concluídas'),
                  ],
                ),
              ],
            ),
            const SizedBox(height: TFSpacing.s16),
            SizedBox(
              height: isMobile ? 220 : 260,
              child: BarChart(
                BarChartData(
                  maxY: (maxVal * 1.2).ceilToDouble(),
                  barGroups: barGroups,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (value) => FlLine(
                      color: colors.borderSubtle,
                      strokeWidth: 1,
                    ),
                  ),
                  titlesData: FlTitlesData(
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 32,
                        getTitlesWidget: (value, meta) => Text(
                          value.toInt().toString(),
                          style: typography.micro.copyWith(color: colors.textSecondary),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          final idx = value.toInt();
                          if (idx >= 0 && idx < 12) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 4.0),
                              child: Text(
                                mesLabels[idx],
                                style: typography.micro.copyWith(color: colors.textSecondary),
                              ),
                            );
                          }
                          return const SizedBox.shrink();
                        },
                      ),
                    ),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  borderData: FlBorderData(show: false),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final textScale = _effectiveTextScale(context);
    final maxY = (maxVal * 1.2).ceilToDouble();
    final leftDigits = maxY.toInt().toString().length.clamp(2, 5);
    final leftReservedSize =
        (leftDigits * 9.0 * textScale + 14.0).clamp(32.0, 84.0);
    final bottomReservedSize = (18.0 * textScale + 10.0).clamp(26.0, 56.0);
    final double chartHeight =
        (isMobile ? 220.0 : 260.0) + (bottomReservedSize - 26.0).clamp(0.0, 36.0);
    final double monthSlotWidth = (34.0 * textScale).clamp(34.0, 72.0);
    final double minChartWidth = leftReservedSize + (12 * monthSlotWidth);

    return TFCard(
      padding: const EdgeInsets.all(TFSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(
                        Icons.calendar_month,
                        color: colors.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'ATs por Fim Base em $anoAtual',
                        style: typography.cardTitle.copyWith(
                          color: colors.textPrimary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    _buildLegendIndicator(context, colors.primary, 'Total'),
                    _buildLegendIndicator(context, colors.success, 'Concluídas'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: TFSpacing.s16),
          LayoutBuilder(
            builder: (context, constraints) {
              final chartWidth = math.max(constraints.maxWidth, minChartWidth);
              final chart = SizedBox(
                width: chartWidth,
                height: chartHeight,
                child: BarChart(
                  BarChartData(
                    maxY: maxY,
                    barGroups: barGroups,
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      getDrawingHorizontalLine: (value) => FlLine(
                        color: colors.borderSubtle,
                        strokeWidth: 1,
                      ),
                    ),
                    titlesData: FlTitlesData(
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: leftReservedSize,
                          getTitlesWidget: (value, meta) => Padding(
                            padding: const EdgeInsets.only(right: 4.0),
                            child: Text(
                              value.toInt().toString(),
                              style: typography.micro.copyWith(
                                color: colors.textSecondary,
                              ),
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.visible,
                            ),
                          ),
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: bottomReservedSize,
                          getTitlesWidget: (value, meta) {
                            final idx = value.toInt();
                            if (idx >= 0 && idx < 12) {
                              return Padding(
                                padding: const EdgeInsets.only(top: 4.0),
                                child: Text(
                                  mesLabels[idx],
                                  style: typography.micro.copyWith(
                                    color: colors.textSecondary,
                                  ),
                                  maxLines: 1,
                                  softWrap: false,
                                ),
                              );
                            }
                            return const SizedBox.shrink();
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
                    borderData: FlBorderData(show: false),
                  ),
                ),
              );

              if (chartWidth > constraints.maxWidth) {
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: chart,
                );
              }
              return chart;
            },
          ),
        ],
      ),
    );
  }

  Widget _buildAtsAbertasPorLocalChart(BuildContext context, List<AT> listaAts, bool isMobile) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    final abertasPorLocal = <String, int>{};
    for (var at in listaAts) {
      if (!_isAtConcluida(at) && !_isAtCancelada(at)) {
        final local = normalizarChaveAgrupamento(
          at.local ?? at.edificacao,
          fallback: 'Sem Local',
          uppercase: false,
        );
        abertasPorLocal[local] = (abertasPorLocal[local] ?? 0) + 1;
      }
    }

    final sortedLocais = abertasPorLocal.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final top7 = sortedLocais.take(7).toList();
    int maxQtd = top7.isNotEmpty ? top7.first.value : 10;
    if (maxQtd == 0) maxQtd = 10;

    final isClaro = _isLightClaroTheme(context);

    if (!isClaro) {
      return TFCard(
        padding: const EdgeInsets.all(TFSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.location_on, color: colors.warning, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'ATs Abertas por Localidade (Top 7)',
                    style: typography.cardTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: TFSpacing.s16),
            if (top7.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32.0),
                  child: Text('Nenhuma AT aberta registrada.'),
                ),
              )
            else
              Column(
                children: top7.map((item) {
                  final progresso = item.value / maxQtd;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                item.key,
                                style: typography.caption.copyWith(fontWeight: FontWeight.w600),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '${item.value} ATs',
                              style: typography.caption.copyWith(
                                fontWeight: FontWeight.bold,
                                color: colors.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        LinearProgressIndicator(
                          value: progresso.clamp(0.0, 1.0),
                          backgroundColor: colors.surfaceSecondary,
                          color: colors.primary,
                          minHeight: 6,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
          ],
        ),
      );
    }

    return TFCard(
      padding: const EdgeInsets.all(TFSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(Icons.location_on, color: colors.warning, size: 20),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'ATs Abertas por Localidade (Top 7)',
                  style: typography.cardTitle.copyWith(
                    color: colors.textPrimary,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: TFSpacing.s16),
          if (top7.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(32.0),
                child: Text(
                  'Nenhuma AT aberta registrada.',
                  textAlign: TextAlign.center,
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final textScale = _effectiveTextScale(context);
                final stackLabelAndCount =
                    constraints.maxWidth < 300 && textScale >= 1.8;

                return Column(
                  children: top7.map((item) {
                    final progresso = item.value / maxQtd;
                    final labelText = Text(
                      item.key,
                      style: typography.caption.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                      maxLines: textScale >= 1.6 ? 3 : 2,
                      overflow: TextOverflow.ellipsis,
                    );
                    final countText = Text(
                      '${item.value} ATs',
                      style: typography.caption.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colors.primary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    );

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (stackLabelAndCount) ...[
                            labelText,
                            const SizedBox(height: 2),
                            countText,
                          ] else
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: labelText),
                                const SizedBox(width: TFSpacing.s8),
                                countText,
                              ],
                            ),
                          const SizedBox(height: 4),
                          LinearProgressIndicator(
                            value: progresso.clamp(0.0, 1.0),
                            backgroundColor: colors.surfaceSecondary,
                            color: colors.primary,
                            minHeight: 6,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildAtsPorStatusChart(BuildContext context, Map<String, dynamic> stats, bool isMobile) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final porStatus = stats['porStatusUsr'] as Map<String, int>;

    final sorted = porStatus.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final topStatus = sorted.take(5).toList();

    final palette = [
      colors.primary,
      colors.success,
      colors.warning,
      colors.info,
      colors.danger,
    ];

    int totalVal = stats['total'] as int;
    final isClaro = _isLightClaroTheme(context);

    if (!isClaro) {
      return TFCard(
        padding: const EdgeInsets.all(TFSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.pie_chart, color: colors.primary, size: 20),
                const SizedBox(width: 8),
                Text(
                  'Distribuição por Status do Usuário',
                  style: typography.cardTitle,
                ),
              ],
            ),
            const SizedBox(height: TFSpacing.s16),
            if (topStatus.isEmpty || totalVal == 0)
              const Center(child: Text('Sem dados de status.'))
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    height: 156,
                    width: 156,
                    child: PieChart(
                      PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 38,
                        sections: List.generate(topStatus.length, (i) {
                          final st = topStatus[i];
                          final cor = palette[i % palette.length];
                          return PieChartSectionData(
                            value: st.value.toDouble(),
                            color: cor,
                            title: '',
                            radius: 28,
                          );
                        }),
                      ),
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: List.generate(topStatus.length, (i) {
                        final item = topStatus[i];
                        final cor = palette[i % palette.length];
                        final pct =
                            totalVal > 0 ? (item.value / totalVal) * 100 : 0.0;

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 9,
                                    height: 9,
                                    decoration: BoxDecoration(
                                      color: cor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      item.key,
                                      style: typography.caption.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: colors.textPrimary,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(
                                    '${item.value} (${pct.toStringAsFixed(0)}%)',
                                    style: typography.micro.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: colors.textSecondary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              LinearProgressIndicator(
                                value: (pct / 100).clamp(0.0, 1.0),
                                backgroundColor: colors.surfaceSecondary,
                                color: cor,
                                minHeight: 4,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ],
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
          ],
        ),
      );
    }

    return TFCard(
      padding: const EdgeInsets.all(TFSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(Icons.pie_chart, color: colors.primary, size: 20),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Distribuição por Status do Usuário',
                  style: typography.cardTitle.copyWith(
                    color: colors.textPrimary,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: TFSpacing.s16),
          if (topStatus.isEmpty || totalVal == 0)
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Center(
                child: Text(
                  'Sem dados de status.',
                  textAlign: TextAlign.center,
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final textScale = _effectiveTextScale(context);
                final stackChartVertically =
                    constraints.maxWidth < 360 ||
                    (constraints.maxWidth < 460 && textScale > 1.2);
                final stackLegendMetric =
                    constraints.maxWidth < 360 && textScale >= 1.5;
                final double chartDiameter =
                    constraints.maxWidth < 260 ? 132.0 : 156.0;

                final pieChart = SizedBox(
                  height: chartDiameter,
                  width: chartDiameter,
                  child: PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: chartDiameter * 0.24,
                      sections: List.generate(topStatus.length, (i) {
                        final st = topStatus[i];
                        final cor = palette[i % palette.length];
                        return PieChartSectionData(
                          value: st.value.toDouble(),
                          color: cor,
                          title: '',
                          radius: chartDiameter * 0.18,
                        );
                      }),
                    ),
                  ),
                );

                final legendColumn = Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: List.generate(topStatus.length, (i) {
                    final item = topStatus[i];
                    final cor = palette[i % palette.length];
                    final pct =
                        totalVal > 0 ? (item.value / totalVal) * 100 : 0.0;
                    final metricText = Text(
                      '${item.value} (${pct.toStringAsFixed(0)}%)',
                      style: typography.micro.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    );

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Container(
                                  width: 9,
                                  height: 9,
                                  decoration: BoxDecoration(
                                    color: cor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  item.key,
                                  style: typography.caption.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: colors.textPrimary,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (!stackLegendMetric) ...[
                                const SizedBox(width: TFSpacing.s8),
                                metricText,
                              ],
                            ],
                          ),
                          if (stackLegendMetric) ...[
                            const SizedBox(height: 2),
                            Padding(
                              padding: const EdgeInsets.only(left: 17),
                              child: metricText,
                            ),
                          ],
                          const SizedBox(height: 3),
                          LinearProgressIndicator(
                            value: (pct / 100).clamp(0.0, 1.0),
                            backgroundColor: colors.surfaceSecondary,
                            color: cor,
                            minHeight: 4,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ],
                      ),
                    );
                  }),
                );

                if (stackChartVertically) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(child: pieChart),
                      const SizedBox(height: TFSpacing.s16),
                      legendColumn,
                    ],
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    pieChart,
                    const SizedBox(width: 18),
                    Expanded(child: legendColumn),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildAtsCriticasList(BuildContext context, Map<String, dynamic> stats, bool isMobile) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final vencidas = stats['atsVencidas'] as List<AT>;
    final now = DateTime.now();
    final hojeSemHora = DateTime(now.year, now.month, now.day);

    final isClaro = _isLightClaroTheme(context);

    if (!isClaro) {
      return TFCard(
        padding: const EdgeInsets.all(TFSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.report_problem, color: colors.danger, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'ATs Críticas em Atraso (${vencidas.length})',
                    style: typography.cardTitle.copyWith(color: colors.danger),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: TFSpacing.s12),
            if (vencidas.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24.0),
                child: Center(
                  child: Text(
                    'Parabéns! Nenhuma AT em atraso no momento.',
                    style: TextStyle(color: Colors.green),
                  ),
                ),
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...vencidas.take(6).map((at) {
                    final fim = at.dataFim!;
                    final fimSemHora = DateTime(fim.year, fim.month, fim.day);
                    final diasAtraso = hojeSemHora.difference(fimSemHora).inDays;

                    return Column(
                      children: [
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: colors.danger.withValues(alpha: 0.14),
                            child: Text(
                              '${diasAtraso}d',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: colors.danger,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          title: Text(
                            'AT ${at.autorzTrab} - ${at.textoBreve ?? 'Sem Descrição'}',
                            style: typography.caption.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colors.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            'Local: ${at.local ?? at.edificacao ?? 'N/A'} • Fim: ${fim.day.toString().padLeft(2, '0')}/${fim.month.toString().padLeft(2, '0')}/${fim.year}',
                            style: typography.micro.copyWith(
                              color: colors.textSecondary,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: colors.danger.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              at.statusUsuario ?? 'CRSI',
                              style: typography.micro.copyWith(
                                color: colors.danger,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const Divider(height: 1),
                      ],
                    );
                  }),
                  if (vencidas.length > 6)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Mostrando as 6 mais antigas de ${vencidas.length} ATs em atraso.',
                        style: typography.micro.copyWith(
                          color: colors.textSecondary,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      );
    }

    const emptySuccessColor = TFPrimitiveColors.green700;
    const dangerBadgeFg = TFPrimitiveColors.red700;
    final dangerBadgeBg = colors.danger.withValues(alpha: 0.14);

    return TFCard(
      padding: const EdgeInsets.all(TFSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(Icons.report_problem, color: colors.danger, size: 20),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'ATs Críticas em Atraso (${vencidas.length})',
                  style: typography.cardTitle.copyWith(color: colors.danger),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: TFSpacing.s12),
          if (vencidas.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Center(
                child: Text(
                  'Parabéns! Nenhuma AT em atraso no momento.',
                  textAlign: TextAlign.center,
                  style: typography.bodySmall.copyWith(
                    color: emptySuccessColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final textScale = _effectiveTextScale(context);
                final useStackedItem =
                    constraints.maxWidth < 360 || textScale > 1.35;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ...vencidas.take(6).map((at) {
                      final fim = at.dataFim!;
                      final fimSemHora = DateTime(fim.year, fim.month, fim.day);
                      final diasAtraso =
                          hojeSemHora.difference(fimSemHora).inDays;
                      final statusLabel = normalizarChaveAgrupamento(
                        at.statusUsuario,
                        fallback: 'CRSI',
                      );

                      final delayBadge = Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: dangerBadgeBg,
                          borderRadius: BorderRadius.circular(TFRadius.rFull),
                        ),
                        child: Text(
                          '${diasAtraso}d',
                          textAlign: TextAlign.center,
                          style: typography.micro.copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: dangerBadgeFg,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      );

                      final statusBadge = Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: colors.danger.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(TFRadius.r4),
                        ),
                        child: Text(
                          statusLabel,
                          style: typography.micro.copyWith(
                            color: dangerBadgeFg,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );

                      final titleWidget = Text(
                        'AT ${at.autorzTrab} - ${at.textoBreve ?? 'Sem Descrição'}',
                        style: typography.caption.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colors.textPrimary,
                        ),
                        maxLines: textScale >= 1.6 ? 3 : 2,
                        overflow: TextOverflow.ellipsis,
                      );

                      final subtitleWidget = Text(
                        'Local: ${at.local ?? at.edificacao ?? 'N/A'} • Fim: ${fim.day.toString().padLeft(2, '0')}/${fim.month.toString().padLeft(2, '0')}/${fim.year}',
                        style: typography.micro.copyWith(
                          color: colors.textSecondary,
                          fontWeight: FontWeight.w500,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        maxLines: textScale >= 1.6 ? 3 : 2,
                        overflow: TextOverflow.ellipsis,
                      );

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: useStackedItem
                                ? Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 4,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          delayBadge,
                                          ConstrainedBox(
                                            constraints: BoxConstraints(
                                              maxWidth: constraints.maxWidth,
                                            ),
                                            child: statusBadge,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      titleWidget,
                                      const SizedBox(height: 3),
                                      subtitleWidget,
                                    ],
                                  )
                                : Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      delayBadge,
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            titleWidget,
                                            const SizedBox(height: 2),
                                            subtitleWidget,
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      ConstrainedBox(
                                        constraints: BoxConstraints(
                                          maxWidth: constraints.maxWidth * 0.30,
                                        ),
                                        child: statusBadge,
                                      ),
                                    ],
                                  ),
                          ),
                          const Divider(height: 1),
                        ],
                      );
                    }),
                    if (vencidas.length > 6)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'Mostrando as 6 mais antigas de ${vencidas.length} ATs em atraso.',
                          style: typography.micro.copyWith(
                            color: colors.textSecondary,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildRankingsSection(
    BuildContext context,
    Map<String, dynamic> stats,
    bool useSingleColumn,
  ) {
    final porLocal = stats['porLocal'] as Map<String, int>;
    final porCntr = stats['porCntrTrab'] as Map<String, int>;

    final topLocais = (porLocal.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value)))
        .take(5)
        .toList();
    final topCntrs = (porCntr.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value)))
        .take(5)
        .toList();

    final isClaro = _isLightClaroTheme(context);

    if (!isClaro) {
      final colors = context.tfColors;
      final typography = context.tfTypography;

      final locaisCard = TFCard(
        padding: const EdgeInsets.all(TFSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Top 5 Subestações / Locais', style: typography.cardTitle),
            const SizedBox(height: TFSpacing.s8),
            ...topLocais.map((e) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          e.key,
                          style: typography.caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        '${e.value} ATs',
                        style: typography.caption.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colors.primary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                )),
          ],
        ),
      );

      final cntrsCard = TFCard(
        padding: const EdgeInsets.all(TFSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Top 5 Centros de Trabalho', style: typography.cardTitle),
            const SizedBox(height: TFSpacing.s8),
            ...topCntrs.map((e) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          e.key,
                          style: typography.caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        '${e.value} ATs',
                        style: typography.caption.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colors.primary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                )),
          ],
        ),
      );

      if (useSingleColumn) {
        return Column(
          children: [
            locaisCard,
            const SizedBox(height: TFSpacing.s12),
            cntrsCard,
          ],
        );
      }

      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: locaisCard),
          const SizedBox(width: TFSpacing.s12),
          Expanded(child: cntrsCard),
        ],
      );
    }

    final locaisCard = _buildRankingCard(
      context,
      title: 'Top 5 Subestações / Locais',
      entries: topLocais,
      emptyMessage: 'Nenhum local registrado.',
    );

    final cntrsCard = _buildRankingCard(
      context,
      title: 'Top 5 Centros de Trabalho',
      entries: topCntrs,
      emptyMessage: 'Nenhum centro de trabalho registrado.',
    );

    if (useSingleColumn) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          locaisCard,
          const SizedBox(height: TFSpacing.s12),
          cntrsCard,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: locaisCard),
        const SizedBox(width: TFSpacing.s12),
        Expanded(child: cntrsCard),
      ],
    );
  }

  Widget _buildRankingCard(
    BuildContext context, {
    required String title,
    required List<MapEntry<String, int>> entries,
    required String emptyMessage,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final textScale = _effectiveTextScale(context);

    return TFCard(
      padding: const EdgeInsets.all(TFSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: typography.cardTitle.copyWith(color: colors.textPrimary),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: TFSpacing.s8),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12.0),
              child: Text(
                emptyMessage,
                style: typography.bodySmall.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final stackLabelAndCount =
                    constraints.maxWidth < 300 && textScale >= 1.8;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: entries.map((e) {
                    final labelText = Text(
                      e.key,
                      style: typography.caption.copyWith(
                        color: colors.textPrimary,
                      ),
                      maxLines: textScale >= 1.6 ? 3 : 2,
                      overflow: TextOverflow.ellipsis,
                    );
                    final countText = Text(
                      '${e.value} ATs',
                      style: typography.caption.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colors.primary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    );

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4.0),
                      child: stackLabelAndCount
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                labelText,
                                const SizedBox(height: 2),
                                countText,
                              ],
                            )
                          : Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: labelText),
                                const SizedBox(width: TFSpacing.s8),
                                countText,
                              ],
                            ),
                    );
                  }).toList(),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildLegendIndicatorOriginal(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _buildLegendIndicator(
    BuildContext context,
    Color color,
    String label,
  ) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: typography.caption.copyWith(
            fontWeight: FontWeight.w600,
            color: colors.textPrimary,
          ),
        ),
      ],
    );
  }
}
