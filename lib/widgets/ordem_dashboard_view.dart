import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/ordem.dart';
import '../services/theme_service.dart';
import '../utils/responsive.dart';

class OrdemDashboardView extends StatelessWidget {
  static const double claroNarrowMaxWidth = TFBreakpoints.xs;

  static const Key ordensAbertasLocalCardKey = Key(
    'ordens_abertas_por_local_card',
  );
  static const Key ordensAbertasLocalClaroListKey = Key(
    'ordens_abertas_locais_claro_narrow_list',
  );
  static const Key ordensAbertasLocalLegacyListKey = Key(
    'ordens_abertas_locais_legacy_list',
  );
  static const Key prazoSectionCardKey = Key('ordens_criticas_atrasadas_card');
  static const Key topLocaisCardKey = Key('top_5_locais_card');
  static const Key topGpmsCardKey = Key('top_5_gpms_card');

  static Key ordensAbertasLocalRowKey(int index) =>
      ValueKey<String>('ordens_abertas_local_row_$index');
  static Key ordensAbertasLocalTrackKey(int index) =>
      ValueKey<String>('ordens_abertas_local_track_$index');
  static Key ordensAbertasLocalBarKey(int index) =>
      ValueKey<String>('ordens_abertas_local_bar_$index');

  static bool shouldUseClaroNarrowLayout({
    required AppTheme appTheme,
    required double viewportWidth,
  }) {
    return appTheme == AppTheme.light && viewportWidth <= claroNarrowMaxWidth;
  }

  static List<Color> resolveLocalBarColors(TFSemanticColors colors) {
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

  final List<Ordem> ordens;
  final Set<String> ordensProgramadasIds;
  final AppTheme? appTheme;
  final ValueChanged<DateTimeRange>? onFilterMonth;
  final ValueChanged<String>? onFilterLocal;
  final ValueChanged<String>? onFilterTipo;
  final ValueChanged<String>? onFilterStatusSistema;
  final ValueChanged<String>? onFilterGpm;
  final DateTimeRange? activeMonthFilter;
  final DateTime Function()? clock;

  const OrdemDashboardView({
    super.key,
    required this.ordens,
    this.ordensProgramadasIds = const {},
    this.appTheme,
    this.onFilterMonth,
    this.onFilterLocal,
    this.onFilterTipo,
    this.onFilterStatusSistema,
    this.onFilterGpm,
    this.activeMonthFilter,
    this.clock,
  });

  double _effectiveTextScale(BuildContext context) {
    return MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
  }

  bool _isClaroNarrow(BuildContext context, bool isMobile) {
    final effectiveTheme = appTheme ?? ThemeService.getCurrentTheme();
    return isMobile &&
        shouldUseClaroNarrowLayout(
          appTheme: effectiveTheme,
          viewportWidth: MediaQuery.sizeOf(context).width,
        );
  }

  bool _shouldUseStackedLocalsInClaro(BuildContext context, bool isMobile) {
    if (_isClaroNarrow(context, isMobile)) return true;
    final effectiveTheme = appTheme ?? ThemeService.getCurrentTheme();
    if (effectiveTheme != AppTheme.light) return false;
    final viewportWidth = MediaQuery.sizeOf(context).width;
    return viewportWidth < TFBreakpoints.lg &&
        _effectiveTextScale(context) >= 1.3;
  }

  Map<String, dynamic> _calculateStats(List<Ordem> ordens) {
    int total = ordens.length;
    int abertas = 0;
    int concluidas = 0;
    int programadas = 0;
    int naoProgramadas = 0;
    int vencidas = 0;
    int emRisco = 0;
    int noPrazo = 0;
    int semPrazo = 0;

    final porStatus = <String, int>{};
    final porTipo = <String, int>{};
    final porLocal = <String, int>{};
    final porGPM = <String, int>{};

    final ordensVencidas = <Ordem>[];
    final ordensEmRisco = <Ordem>[];

    final now = DateTime.now();
    final hojeCivil = DateTime(now.year, now.month, now.day);

    for (var ordem in ordens) {
      final status = ordem.statusSistema?.toUpperCase() ?? 'SEM STATUS';
      porStatus[status] = (porStatus[status] ?? 0) + 1;

      final isConcluida = ordem.estaConcluida;
      if (isConcluida) {
        concluidas++;
      } else {
        abertas++;
      }

      final isProg = ordensProgramadasIds.contains(ordem.id);
      if (isProg) {
        programadas++;
      } else {
        naoProgramadas++;
      }

      final tipo = ordem.tipo ?? 'Sem Tipo';
      porTipo[tipo] = (porTipo[tipo] ?? 0) + 1;

      final local = ordem.local ?? 'Sem Local';
      porLocal[local] = (porLocal[local] ?? 0) + 1;

      final gpm = ordem.gpm ?? 'Sem GPM';
      porGPM[gpm] = (porGPM[gpm] ?? 0) + 1;

      final prazoRef = ordem.tolerancia ?? ordem.fimBase;
      if (prazoRef == null) {
        semPrazo++;
      } else {
        final prazoCivil = DateTime(prazoRef.year, prazoRef.month, prazoRef.day);
        final diffDias = prazoCivil.difference(hojeCivil).inDays;
        if (diffDias < 0 && !isConcluida) {
          vencidas++;
          ordensVencidas.add(ordem);
        } else if (diffDias <= 30 && !isConcluida) {
          emRisco++;
          ordensEmRisco.add(ordem);
        } else if (!isConcluida) {
          noPrazo++;
        }
      }
    }

    return {
      'total': total,
      'abertas': abertas,
      'concluidas': concluidas,
      'programadas': programadas,
      'naoProgramadas': naoProgramadas,
      'vencidas': vencidas,
      'emRisco': emRisco,
      'noPrazo': noPrazo,
      'semPrazo': semPrazo,
      'porStatus': porStatus,
      'porTipo': porTipo,
      'porLocal': porLocal,
      'porGPM': porGPM,
      'ordensVencidas': ordensVencidas,
      'ordensEmRisco': ordensEmRisco,
    };
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final stats = _calculateStats(ordens);

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? TFSpacing.s8 : TFSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildOverviewCards(context, stats, isMobile),
          const SizedBox(height: TFSpacing.s16),
          if (!isMobile)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _buildOrdensVencimentoPorMesChart(context, ordens, isMobile),
                  ),
                  const SizedBox(width: TFSpacing.s12),
                  Expanded(
                    child: _buildOrdensAbertasPorLocalChart(context, ordens, isMobile),
                  ),
                ],
              ),
            )
          else
            Column(
              children: [
                _buildOrdensVencimentoPorMesChart(context, ordens, isMobile),
                const SizedBox(height: TFSpacing.s12),
                _buildOrdensAbertasPorLocalChart(context, ordens, isMobile),
              ],
            ),
          const SizedBox(height: TFSpacing.s16),
          if (!isMobile)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildTipoChart(context, stats, isMobile),
                ),
                const SizedBox(width: TFSpacing.s12),
                Expanded(
                  child: _buildStatusChart(context, stats, isMobile),
                ),
              ],
            )
          else
            Column(
              children: [
                _buildTipoChart(context, stats, isMobile),
                const SizedBox(height: TFSpacing.s12),
                _buildStatusChart(context, stats, isMobile),
              ],
            ),
          const SizedBox(height: TFSpacing.s24),
          _buildPrazoSection(context, stats, isMobile),
          const SizedBox(height: TFSpacing.s24),
          _buildTopLocaisGPMs(context, stats, isMobile),
        ],
      ),
    );
  }

  Widget _buildOverviewCards(BuildContext context, Map<String, dynamic> stats, bool isMobile) {
    final colors = context.tfColors;

    final cards = [
      _buildModernStatCard(
        context,
        'Total',
        (stats['total'] as int).toString(),
        Icons.assignment,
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
        'Programadas',
        (stats['programadas'] as int).toString(),
        Icons.event_available,
        colors.info,
        isMobile,
      ),
      _buildModernStatCard(
        context,
        'Não Prog.',
        (stats['naoProgramadas'] as int).toString(),
        Icons.event_busy,
        colors.textSecondary,
        isMobile,
      ),
      _buildModernStatCard(
        context,
        'Atrasadas',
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
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = _effectiveTextScale(context);
        final crossAxisCount = constraints.maxWidth < TFBreakpoints.sm
            ? 2
            : (constraints.maxWidth < TFBreakpoints.lg ? 4 : 7);
        final childAspectRatio = isMobile && textScale >= 1.8
            ? 1.4
            : (isMobile ? 1.6 : 1.9);
        return GridView.count(
          crossAxisCount: crossAxisCount,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: TFSpacing.s8,
          crossAxisSpacing: TFSpacing.s8,
          childAspectRatio: childAspectRatio,
          children: cards,
        );
      },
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
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final textScale = _effectiveTextScale(context);
    final useStackedHeader = textScale >= 1.6;

    final iconBadge = Container(
      padding: EdgeInsets.all(useStackedHeader ? 4 : (isMobile ? 6 : 8)),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(TFRadius.r8),
      ),
      child: Icon(
        icon,
        color: color,
        size: useStackedHeader ? 16 : (isMobile ? 18 : 20),
      ),
    );

    final valueText = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        value,
        maxLines: 1,
        style: typography.sectionTitle.copyWith(
          fontWeight: FontWeight.bold,
          color: colors.textPrimary,
          fontSize: isMobile ? 16 : 18,
          height: 1.1,
        ),
      ),
    );

    final titleText = Text(
      title,
      style: typography.caption.copyWith(
        fontSize: isMobile ? 10 : 11,
        color: colors.textSecondary,
        height: 1.1,
      ),
      maxLines: 2,
      softWrap: true,
      overflow: TextOverflow.ellipsis,
    );

    return Tooltip(
      message: title,
      excludeFromSemantics: true,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isMobile
              ? (textScale >= 1.8 ? 6 : TFSpacing.s8)
              : TFSpacing.s12,
          vertical: TFSpacing.s8,
        ),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(TFRadius.r8),
          border: Border.all(color: colors.borderSubtle),
        ),
        child: useStackedHeader
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      iconBadge,
                      const SizedBox(width: 6),
                      Expanded(child: valueText),
                    ],
                  ),
                  const SizedBox(height: TFSpacing.s4),
                  titleText,
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  iconBadge,
                  SizedBox(width: isMobile ? TFSpacing.s4 : TFSpacing.s8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        valueText,
                        titleText,
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildOrdensAbertasPorLocalChart(BuildContext context, List<Ordem> ordens, bool isMobile) {
    final colors = context.tfColors;

    final abertasPorLocal = <String, int>{};
    for (var ordem in ordens) {
      if (!ordem.estaConcluida) {
        final local = ordem.local ?? 'Sem Local';
        abertasPorLocal[local] = (abertasPorLocal[local] ?? 0) + 1;
      }
    }

    if (abertasPorLocal.isEmpty) {
      return _buildEmptyChart(
        context,
        'Ordens Abertas por Local',
        isMobile,
        cardKey: ordensAbertasLocalCardKey,
      );
    }

    final sortedEntries = abertasPorLocal.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topEntries = sortedEntries.take(10).toList();
    final maxValue = topEntries.isNotEmpty
        ? topEntries.map((e) => e.value).reduce((a, b) => a > b ? a : b).toDouble()
        : 1.0;

    final useClaroStacked = _shouldUseStackedLocalsInClaro(context, isMobile);

    return _buildChartCard(
      context,
      'Ordens Abertas por Local',
      Icons.location_on,
      colors.primary,
      _buildHorizontalBarChartForLocals(
        context,
        topEntries,
        maxValue,
        isMobile,
        useStackedLayout: useClaroStacked,
        listKey: useClaroStacked
            ? ordensAbertasLocalClaroListKey
            : ordensAbertasLocalLegacyListKey,
        attachLocalTestKeys: true,
        onItemTap: onFilterLocal,
      ),
      null,
      isMobile,
      cardKey: ordensAbertasLocalCardKey,
    );
  }

  bool _isMonthSelected(int year, int month) {
    final active = activeMonthFilter;
    if (active == null) return false;
    final inicioMes = DateTime(year, month, 1);
    final fimMes = DateTime(year, month + 1, 0);
    final activeInicio = DateTime(active.start.year, active.start.month, active.start.day);
    final activeFim = DateTime(active.end.year, active.end.month, active.end.day);
    return activeInicio == inicioMes && activeFim == fimMes;
  }

  Widget _buildOrdensVencimentoPorMesChart(BuildContext context, List<Ordem> ordens, bool isMobile) {
    final colors = context.tfColors;

    final anoAtual = (clock?.call() ?? DateTime.now()).year;
    final vencimentoPorMes = <int, int>{};

    for (int mes = 1; mes <= 12; mes++) {
      vencimentoPorMes[mes] = 0;
    }

    for (var ordem in ordens) {
      final prazo = ordem.tolerancia ?? ordem.fimBase;
      if (prazo != null && prazo.year == anoAtual) {
        final mes = prazo.month;
        vencimentoPorMes[mes] = (vencimentoPorMes[mes] ?? 0) + 1;
      }
    }

    final meses = List.generate(12, (index) => index + 1);
    final valores = meses.map((mes) => vencimentoPorMes[mes]!.toDouble()).toList();
    final maxValue = valores.isNotEmpty && valores.any((v) => v > 0)
        ? valores.reduce((a, b) => a > b ? a : b) * 1.2
        : 10.0;

    final nomesMeses = [
      'Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun',
      'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez'
    ];

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return _buildChartCard(
      context,
      'Tolerância de Ordens em $anoAtual',
      Icons.calendar_today,
      colors.primary,
      _buildHorizontalBarChart(
        context,
        meses,
        valores,
        nomesMeses,
        maxValue,
        (mes) => _getColorForMonth(mes, isDark: isDark),
        isMobile,
        yearForSelection: anoAtual,
        onBarTap: onFilterMonth != null
            ? (mes) {
                onFilterMonth!(
                  DateTimeRange(
                    start: DateTime(anoAtual, mes, 1),
                    end: DateTime(anoAtual, mes + 1, 0),
                  ),
                );
              }
            : null,
      ),
      null,
      isMobile,
    );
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

  Widget _buildProportionalBar({
    required TFSemanticColors colors,
    required Color barColor,
    required double widthFactor,
    required double height,
    Key? trackKey,
    Key? barKey,
  }) {
    return Stack(
      children: [
        Container(
          key: trackKey,
          width: double.infinity,
          height: height,
          decoration: BoxDecoration(
            color: colors.surfaceSecondary,
            borderRadius: BorderRadius.circular(TFRadius.r4),
          ),
        ),
        FractionallySizedBox(
          widthFactor: widthFactor,
          child: Container(
            key: barKey,
            height: height,
            decoration: BoxDecoration(
              color: barColor,
              borderRadius: BorderRadius.circular(TFRadius.r4),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHorizontalBarChartForLocals(
    BuildContext context,
    List<MapEntry<String, int>> entries,
    double maxValue,
    bool isMobile, {
    bool useStackedLayout = false,
    Key? listKey,
    bool attachLocalTestKeys = false,
    ValueChanged<String>? onItemTap,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final barColors = resolveLocalBarColors(colors);

    return Column(
      key: listKey,
      crossAxisAlignment: useStackedLayout
          ? CrossAxisAlignment.stretch
          : CrossAxisAlignment.center,
      children: entries.asMap().entries.map((entry) {
        final index = entry.key;
        final item = entry.value;
        final local = item.key;
        final count = item.value;
        final percentage = maxValue > 0 ? count / maxValue : 0.0;
        final widthFactor = percentage.clamp(0.02, 1.0);
        final barColor = barColors[index % barColors.length];
        final rowKey = attachLocalTestKeys ? ordensAbertasLocalRowKey(index) : null;
        final trackKey =
            attachLocalTestKeys ? ordensAbertasLocalTrackKey(index) : null;
        final barKey = attachLocalTestKeys ? ordensAbertasLocalBarKey(index) : null;

        if (useStackedLayout) {
          final isLast = index == entries.length - 1;
          final stackedContent = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      local,
                      style: typography.bodySmall.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                      softWrap: true,
                    ),
                  ),
                  const SizedBox(width: TFSpacing.s8),
                  Text(
                    count.toString(),
                    style: typography.bodySmall.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colors.textPrimary,
                    ),
                    textAlign: TextAlign.end,
                  ),
                ],
              ),
              const SizedBox(height: TFSpacing.s4),
              _buildProportionalBar(
                colors: colors,
                barColor: barColor,
                widthFactor: widthFactor,
                height: 10,
                trackKey: trackKey,
                barKey: barKey,
              ),
            ],
          );
          return Padding(
            key: rowKey,
            padding: EdgeInsets.only(bottom: isLast ? 0 : TFSpacing.s12),
            child: onItemTap == null
                ? stackedContent
                : MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onItemTap(local),
                      child: stackedContent,
                    ),
                  ),
          );
        }

        final rowContent = Row(
          children: [
            Tooltip(
              message: local,
              excludeFromSemantics: true,
              child: SizedBox(
                width: isMobile ? 65 : 85,
                child: Text(
                  local,
                  style: typography.caption.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: isMobile ? 10 : 12,
                    color: colors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildProportionalBar(
                colors: colors,
                barColor: barColor,
                widthFactor: widthFactor,
                height: 18,
                trackKey: trackKey,
                barKey: barKey,
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 35),
              child: Text(
                count.toString(),
                style: typography.caption.copyWith(
                  fontWeight: FontWeight.bold,
                  fontSize: isMobile ? 10 : 12,
                  color: colors.textPrimary,
                ),
                textAlign: TextAlign.end,
              ),
            ),
          ],
        );

        return Padding(
          key: rowKey,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: onItemTap == null
              ? rowContent
              : MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onItemTap(local),
                    child: rowContent,
                  ),
                ),
        );
      }).toList(),
    );
  }

  Widget _buildHorizontalBarChart(
    BuildContext context,
    List<int> labels,
    List<double> values,
    List<String> labelTexts,
    double maxValue,
    Color Function(int) colorFunction,
    bool isMobile, {
    int? yearForSelection,
    ValueChanged<int>? onBarTap,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return Column(
      children: labels.asMap().entries.map((entry) {
        final index = entry.key;
        final label = entry.value;
        final value = values[index];
        final labelText = labelTexts[index];
        final percentage = maxValue > 0 ? value / maxValue : 0.0;
        final barColor = colorFunction(label);
        final isSelected =
            yearForSelection != null && _isMonthSelected(yearForSelection, label);
        final canTap = onBarTap != null && (value > 0 || isSelected);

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
              ConstrainedBox(
                constraints: BoxConstraints(minWidth: isMobile ? 32 : 40),
                child: Text(
                  labelText,
                  style: typography.caption.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: isMobile ? 10 : 11,
                    color: isSelected ? colors.primary : colors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Stack(
                  children: [
                    Container(
                      height: 16,
                      decoration: BoxDecoration(
                        color: colors.surfaceSecondary,
                        borderRadius: BorderRadius.circular(TFRadius.r4),
                      ),
                    ),
                    FractionallySizedBox(
                      widthFactor: percentage.clamp(0.01, 1.0),
                      child: Container(
                        height: 16,
                        decoration: BoxDecoration(
                          color: barColor,
                          borderRadius: BorderRadius.circular(TFRadius.r4),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 35),
                child: Text(
                  value.toInt().toString(),
                  style: typography.caption.copyWith(
                    fontWeight: FontWeight.bold,
                    fontSize: isMobile ? 10 : 11,
                    color: isSelected ? colors.primary : colors.textPrimary,
                  ),
                  textAlign: TextAlign.end,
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
            onTap: () => onBarTap(label),
            child: rowContent,
          ),
        );
      }).toList(),
    );
  }

  Widget _buildTipoChart(BuildContext context, Map<String, dynamic> stats, bool isMobile) {
    final colors = context.tfColors;
    final porTipo = stats['porTipo'] as Map<String, int>;

    if (porTipo.isEmpty) {
      return _buildEmptyChart(context, 'Ordens por Tipo', isMobile);
    }

    final sorted = porTipo.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final maxValue = sorted.isNotEmpty ? sorted.first.value.toDouble() : 1.0;

    return _buildChartCard(
      context,
      'Ordens por Tipo',
      Icons.category,
      colors.info,
      _buildHorizontalBarChartForLocals(
        context,
        sorted.take(8).toList(),
        maxValue,
        isMobile,
        onItemTap: onFilterTipo,
      ),
      null,
      isMobile,
    );
  }

  Widget _buildStatusChart(BuildContext context, Map<String, dynamic> stats, bool isMobile) {
    final colors = context.tfColors;
    final porStatus = stats['porStatus'] as Map<String, int>;

    if (porStatus.isEmpty) {
      return _buildEmptyChart(context, 'Ordens por Status', isMobile);
    }

    final sorted = porStatus.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final maxValue = sorted.isNotEmpty ? sorted.first.value.toDouble() : 1.0;

    return _buildChartCard(
      context,
      'Ordens por Status Sistema',
      Icons.pie_chart,
      colors.warning,
      _buildHorizontalBarChartForLocals(
        context,
        sorted.take(8).toList(),
        maxValue,
        isMobile,
        onItemTap: onFilterStatusSistema,
      ),
      null,
      isMobile,
    );
  }

  Widget _buildPrazoSection(BuildContext context, Map<String, dynamic> stats, bool isMobile) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final textScale = _effectiveTextScale(context);
    final ordensVencidas = stats['ordensVencidas'] as List<Ordem>;
    final ordensEmRisco = stats['ordensEmRisco'] as List<Ordem>;

    return Container(
      key: prazoSectionCardKey,
      padding: const EdgeInsets.all(TFSpacing.s16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(TFRadius.r8),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stackHeader = constraints.maxWidth < 460 * textScale;
          final stackRows = constraints.maxWidth < 680 * textScale;

          final titleRow = Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(Icons.warning_amber, color: colors.danger, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Ordens Críticas / Atrasadas (${ordensVencidas.length})',
                  style: typography.sectionTitle.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                  softWrap: true,
                ),
              ),
            ],
          );

          final riskBadge = ordensEmRisco.isNotEmpty
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: colors.warning.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(TFRadius.r4),
                  ),
                  child: Text(
                    '${ordensEmRisco.length} em risco (<30d)',
                    style: typography.caption.copyWith(
                      color: colors.warning,
                      fontWeight: FontWeight.bold,
                    ),
                    softWrap: true,
                  ),
                )
              : null;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (riskBadge == null)
                titleRow
              else if (stackHeader)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    titleRow,
                    const SizedBox(height: TFSpacing.s8),
                    riskBadge,
                  ],
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: titleRow),
                    const SizedBox(width: TFSpacing.s8),
                    riskBadge,
                  ],
                ),
              const SizedBox(height: TFSpacing.s12),
              if (ordensVencidas.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: Text(
                      'Nenhuma ordem aberta atrasada no momento! 🎉',
                      textAlign: TextAlign.center,
                      style: typography.bodyMedium.copyWith(color: colors.success),
                    ),
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: ordensVencidas.take(5).length,
                  separatorBuilder: (_, __) => const Divider(height: 16),
                  itemBuilder: (context, index) {
                    final o = ordensVencidas[index];
                    final prazo = o.tolerancia ?? o.fimBase;
                    final diasAtraso = prazo != null ? DateTime.now().difference(prazo).inDays : 0;

                    final ordemBadge = Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: colors.danger.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(TFRadius.r4),
                      ),
                      child: Text(
                        o.ordem,
                        style: typography.caption.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colors.danger,
                        ),
                        softWrap: true,
                      ),
                    );

                    final diasAtrasoText = Text(
                      '${diasAtraso}d atrasada',
                      style: typography.caption.copyWith(
                        color: colors.danger,
                        fontWeight: FontWeight.bold,
                      ),
                    );

                    if (stackRows) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: TFSpacing.s8,
                            runSpacing: TFSpacing.s4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              ordemBadge,
                              diasAtrasoText,
                            ],
                          ),
                          if (o.local != null) ...[
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: colors.surfaceSecondary,
                                borderRadius: BorderRadius.circular(TFRadius.r4),
                              ),
                              child: Text(
                                o.local!,
                                style: typography.caption.copyWith(fontWeight: FontWeight.bold),
                                softWrap: true,
                              ),
                            ),
                          ],
                          const SizedBox(height: 4),
                          Text(
                            o.textoBreve ?? o.denominacaoObjeto ?? '-',
                            style: typography.bodySmall,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      );
                    }

                    return Row(
                      children: [
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: constraints.maxWidth * 0.28,
                          ),
                          child: Tooltip(
                            message: o.ordem,
                            excludeFromSemantics: true,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: colors.danger.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(TFRadius.r4),
                              ),
                              child: Text(
                                o.ordem,
                                style: typography.caption.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: colors.danger,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        if (o.local != null) ...[
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: constraints.maxWidth * 0.30,
                            ),
                            child: Tooltip(
                              message: o.local!,
                              excludeFromSemantics: true,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: colors.surfaceSecondary,
                                  borderRadius: BorderRadius.circular(TFRadius.r4),
                                ),
                                child: Text(
                                  o.local!,
                                  style: typography.caption.copyWith(fontWeight: FontWeight.bold),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Text(
                            o.textoBreve ?? o.denominacaoObjeto ?? '-',
                            style: typography.bodySmall,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        diasAtrasoText,
                      ],
                    );
                  },
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTopRankingCard({
    required BuildContext context,
    required Key cardKey,
    required String title,
    required List<MapEntry<String, int>> entries,
    required Color valueColor,
    ValueChanged<String>? onItemTap,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return Container(
      key: cardKey,
      padding: const EdgeInsets.all(TFSpacing.s16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(TFRadius.r8),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: typography.sectionTitle.copyWith(fontWeight: FontWeight.bold),
            softWrap: true,
          ),
          const SizedBox(height: 12),
          ...entries.map(
            (e) {
              final row = Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        e.key,
                        style: typography.bodyMedium,
                        softWrap: true,
                      ),
                    ),
                    const SizedBox(width: TFSpacing.s12),
                    Text(
                      '${e.value}',
                      style: typography.bodyMedium.copyWith(
                        fontWeight: FontWeight.bold,
                        color: valueColor,
                      ),
                      textAlign: TextAlign.end,
                    ),
                  ],
                ),
              );
              if (onItemTap == null) return row;
              return MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onItemTap(e.key),
                  child: row,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTopLocaisGPMs(BuildContext context, Map<String, dynamic> stats, bool isMobile) {
    final colors = context.tfColors;
    final textScale = _effectiveTextScale(context);
    final porLocal = stats['porLocal'] as Map<String, int>;
    final porGPM = stats['porGPM'] as Map<String, int>;

    final topLocais = (porLocal.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(5).toList();
    final topGPMs = (porGPM.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(5).toList();

    final locaisCard = _buildTopRankingCard(
      context: context,
      cardKey: topLocaisCardKey,
      title: 'Top 5 Locais com Mais Ordens',
      entries: topLocais,
      valueColor: colors.primary,
      onItemTap: onFilterLocal,
    );

    final gpmsCard = _buildTopRankingCard(
      context: context,
      cardKey: topGpmsCardKey,
      title: 'Top 5 GPMs com Mais Ordens',
      entries: topGPMs,
      valueColor: colors.info,
      onItemTap: onFilterGpm,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final shouldStack = isMobile || constraints.maxWidth < 560 * textScale;
        if (shouldStack) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              locaisCard,
              const SizedBox(height: TFSpacing.s12),
              gpmsCard,
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: locaisCard),
            const SizedBox(width: TFSpacing.s12),
            Expanded(child: gpmsCard),
          ],
        );
      },
    );
  }

  Widget _buildChartCard(
    BuildContext context,
    String title,
    IconData icon,
    Color iconColor,
    Widget chart,
    Widget? legend,
    bool isMobile, {
    Key? cardKey,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return Container(
      key: cardKey,
      padding: EdgeInsets.all(isMobile ? TFSpacing.s12 : TFSpacing.s16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(TFRadius.r8),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(icon, color: iconColor, size: isMobile ? 18 : 20),
              SizedBox(width: isMobile ? TFSpacing.s8 : TFSpacing.s8),
              Expanded(
                child: Text(
                  title,
                  style: typography.sectionTitle.copyWith(
                    fontWeight: FontWeight.bold,
                    fontSize: isMobile ? 14 : 16,
                    color: colors.textPrimary,
                  ),
                  softWrap: true,
                ),
              ),
            ],
          ),
          SizedBox(height: isMobile ? TFSpacing.s12 : TFSpacing.s16),
          chart,
          if (legend != null) ...[
            SizedBox(height: isMobile ? TFSpacing.s12 : TFSpacing.s16),
            legend,
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyChart(
    BuildContext context,
    String title,
    bool isMobile, {
    Key? cardKey,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;

    return Container(
      key: cardKey,
      padding: EdgeInsets.all(isMobile ? TFSpacing.s12 : TFSpacing.s16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(TFRadius.r8),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Center(
        child: Text(
          'Sem dados para exibir em $title',
          textAlign: TextAlign.center,
          softWrap: true,
          style: typography.caption.copyWith(color: colors.textSecondary),
        ),
      ),
    );
  }
}
