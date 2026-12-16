import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/at.dart';
import '../utils/responsive.dart';
import 'common/sap_table_style.dart';

class AtsCalendarView extends StatefulWidget {
  final List<AT> ats;
  final Function(AT)? onATTap;
  final Future<List<Map<String, dynamic>>> Function(List<String> atIds)?
      tarefasPorAtLoader;

  const AtsCalendarView({
    super.key,
    required this.ats,
    this.onATTap,
    this.tarefasPorAtLoader,
  });

  @override
  State<AtsCalendarView> createState() => _AtsCalendarViewState();
}

class _AtsCalendarViewState extends State<AtsCalendarView> {
  DateTime _currentMonth = DateTime.now();
  SupabaseClient? get _supabaseOrNull {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }
  // Cache de tarefas vinculadas por at
  final Map<String, Map<String, String>> _atTarefaCache = {};
  final Set<String> _inFlightAtIds = {};
  bool _isOpeningDaySheet = false;
  // Lista enriquecida com dados de tarefa
  final List<AT> _atsEnriquecidas = [];

  @override
  void didUpdateWidget(covariant AtsCalendarView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ats != widget.ats) {
      _atsEnriquecidas.clear();
    }
  }

  Color _getTaskStatusColor(String? status) {
    if (status == null) return Colors.grey;
    final up = status.toUpperCase();
    if (up.contains('ANDA')) return Colors.orange;
    if (up.contains('CONC')) return Colors.green;
    if (up.contains('PROG')) return Colors.blue;
    if (up.contains('CANC')) return Colors.red;
    return Colors.blueGrey;
  }

  bool _isClaroTheme(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) return false;
    final colors = context.tfColors;
    final isAxia = colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        colors.textPrimary == TFPrimitiveColors.axiaNavy ||
        theme.colorScheme.secondary == TFPrimitiveColors.axiaNavy;
    return !isAxia;
  }

  Color _resolveAtSystemStatusColor(
    String? statusSistema,
    TFSemanticColors colors, {
    bool highContrastFill = false,
  }) {
    final sysStatus = statusSistema ?? '';
    Color color = highContrastFill ? colors.info : colors.textSecondary;
    if (sysStatus.contains('ABER')) {
      color = highContrastFill ? TFPrimitiveColors.amber700 : colors.warning;
    }
    if (!highContrastFill && sysStatus.contains('CAPC')) {
      color = colors.info;
    }
    if (sysStatus.contains('DMNV') || sysStatus.contains('ERRD')) {
      color = colors.danger;
    }
    if (sysStatus.contains('SCDM')) {
      color = highContrastFill ? TFPrimitiveColors.green700 : colors.success;
    }
    return color;
  }

  String _compactDaySemanticsLabel(int day, List<AT> atsList) {
    if (atsList.isEmpty) return 'Dia $day';
    final countLabel = atsList.length == 1 ? '1 AT' : '${atsList.length} ATs';
    return 'Dia $day, $countLabel. Toque para abrir a lista completa.';
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final sourceATs = _atsEnriquecidas.isNotEmpty
        ? _atsEnriquecidas
        : widget.ats;
    final ats = _getATsForMonth(sourceATs);
    // Prefetch tarefas vinculadas para as ats do mês
    _prefetchTarefasParaATs(ats.values.expand((e) => e).toList());

    if (_isClaroTheme(context)) {
      return ColoredBox(
        color: context.tfColors.background,
        child: Column(
          children: [
            _buildMonthNavigatorClaro(isMobile),
            Expanded(child: _buildCalendarClaro(ats, isMobile)),
          ],
        ),
      );
    }

    return Column(
      children: [
        _buildMonthNavigator(isMobile),
        Expanded(child: _buildCalendar(ats, isMobile)),
      ],
    );
  }

  Widget _buildMonthNavigatorClaro(bool isMobile) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final accent = SapTableStyle.toolbarAccent(context);
    const monthNames = [
      'Janeiro',
      'Fevereiro',
      'Março',
      'Abril',
      'Maio',
      'Junho',
      'Julho',
      'Agosto',
      'Setembro',
      'Outubro',
      'Novembro',
      'Dezembro',
    ];

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 6 : 14,
        vertical: isMobile ? 6 : 10,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          bottom: BorderSide(color: SapTableStyle.enabledBorderColor(context)),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Mês anterior',
            padding: isMobile ? EdgeInsets.zero : null,
            constraints: isMobile
                ? const BoxConstraints(minWidth: 44, minHeight: 44)
                : null,
            icon: Icon(Icons.chevron_left, color: accent),
            onPressed: () {
              setState(() {
                _currentMonth = DateTime(
                  _currentMonth.year,
                  _currentMonth.month - 1,
                );
              });
            },
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${monthNames[_currentMonth.month - 1]} ${_currentMonth.year}',
                  textAlign: TextAlign.center,
                  maxLines: isMobile ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: typography.sectionTitle.copyWith(
                    fontSize: isMobile ? 15 : 18,
                    fontWeight: FontWeight.w800,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'ATs posicionadas pela Data Fim',
                  textAlign: TextAlign.center,
                  maxLines: isMobile ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: typography.caption.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    height: 1.2,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Próximo mês',
            padding: isMobile ? EdgeInsets.zero : null,
            constraints: isMobile
                ? const BoxConstraints(minWidth: 44, minHeight: 44)
                : null,
            icon: Icon(Icons.chevron_right, color: accent),
            onPressed: () {
              setState(() {
                _currentMonth = DateTime(
                  _currentMonth.year,
                  _currentMonth.month + 1,
                );
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCalendarClaro(Map<int, List<AT>> ats, bool isMobile) {
    final firstDay = DateTime(_currentMonth.year, _currentMonth.month, 1);
    final lastDay = DateTime(_currentMonth.year, _currentMonth.month + 1, 0);
    final daysInMonth = lastDay.day;
    final startWeekday = firstDay.weekday;
    final spacing = isMobile ? 6.0 : 8.0;

    return Padding(
      padding: EdgeInsets.all(isMobile ? 8 : 12),
      child: Column(
        children: [
          _buildWeekdayHeadersClaro(isMobile),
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

                return _buildCalendarGridClaro(
                  ats,
                  daysInMonth,
                  startWeekday,
                  isMobile,
                  cellWidth: cellWidth,
                  cellHeight: cellHeight,
                  cellSpacing: cellSpacing,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeekdayHeadersClaro(bool isMobile) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    const weekdays = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];
    return Row(
      children: weekdays.asMap().entries.map((entry) {
        final isWeekend = entry.key == 0 || entry.key == 6;
        return Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  entry.value,
                  maxLines: 1,
                  softWrap: false,
                  style: typography.labelMedium.copyWith(
                    fontSize: isMobile ? 11 : 12,
                    fontWeight: FontWeight.w700,
                    color: isWeekend
                        ? TFPrimitiveColors.amber700
                        : colors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCalendarGridClaro(
    Map<int, List<AT>> atsDict,
    int daysInMonth,
    int startWeekday,
    bool isMobile, {
    required double cellWidth,
    required double cellHeight,
    required double cellSpacing,
  }) {
    final startWeekdayAdjusted = startWeekday % 7;
    final totalCells = daysInMonth + startWeekdayAdjusted;
    final weeksNeeded = (totalCells / 7).ceil();
    final itemCount = weeksNeeded * 7;
    final now = DateTime.now();

    return GridView.builder(
      padding: EdgeInsets.zero,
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

        final dayATs = atsDict[day] ?? [];
        final isToday = day == now.day &&
            _currentMonth.month == now.month &&
            _currentMonth.year == now.year;
        final colIndex = index % 7;
        final isWeekend = colIndex == 0 || colIndex == 6;

        return isMobile
            ? _buildCompactClaroDayCell(day, dayATs, isToday, isWeekend)
            : _buildDesktopClaroDayCell(day, dayATs, isToday, isWeekend);
      },
    );
  }

  Widget _buildCompactClaroDayCell(
    int day,
    List<AT> atsList,
    bool isToday,
    bool isWeekend,
  ) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final accent = SapTableStyle.toolbarAccent(context);
    final hasATs = atsList.isNotEmpty;

    final Color bgColor = isToday
        ? accent.withValues(alpha: 0.10)
        : isWeekend
            ? colors.surfaceSecondary.withValues(alpha: 0.75)
            : colors.surface;
    final Color borderColor = isToday
        ? accent
        : (hasATs
            ? colors.borderStrong
            : SapTableStyle.enabledBorderColor(context));

    final statusColors = <Color>[];
    for (final at in atsList) {
      final col = _resolveAtSystemStatusColor(at.statusSistema, colors);
      if (!statusColors.contains(col)) {
        statusColors.add(col);
      }
      if (statusColors.length == 3) break;
    }

    return Semantics(
      container: hasATs,
      button: hasATs ? true : null,
      label: hasATs ? _compactDaySemanticsLabel(day, atsList) : null,
      child: Material(
        color: bgColor,
        borderRadius: BorderRadius.circular(TFRadius.r8),
        child: InkWell(
          key: ValueKey('ats-cal-day-$day'),
          onTap: hasATs
              ? () async {
                  await _showDayATs(day, atsList);
                }
              : null,
          focusColor: colors.focus,
          hoverColor: colors.hover,
          borderRadius: BorderRadius.circular(TFRadius.r8),
          child: ExcludeSemantics(
            excluding: hasATs,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
              decoration: BoxDecoration(
                border: Border.all(
                  color: borderColor,
                  width: isToday ? 1.6 : 1.0,
                ),
                borderRadius: BorderRadius.circular(TFRadius.r8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isToday ? 5 : 2,
                        vertical: isToday ? 1 : 0,
                      ),
                      decoration: isToday
                          ? BoxDecoration(
                              color: accent,
                              borderRadius:
                                  BorderRadius.circular(TFRadius.rFull),
                            )
                          : null,
                      child: Text(
                        day.toString(),
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight:
                              isToday ? FontWeight.w800 : FontWeight.w600,
                          color: isToday
                              ? Colors.white
                              : (isWeekend
                                  ? colors.textSecondary
                                  : colors.textPrimary),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                  if (hasATs) ...[
                    const SizedBox(height: 2),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final showDots = statusColors.isNotEmpty &&
                              constraints.maxHeight >= 30;
                          return Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    key: ValueKey('ats-cal-compact-count-$day'),
                                    constraints:
                                        const BoxConstraints(minWidth: 22),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: accent,
                                      borderRadius: BorderRadius.circular(
                                        TFRadius.rFull,
                                      ),
                                    ),
                                    child: Text(
                                      '${atsList.length}',
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      softWrap: false,
                                      style: typography.labelSmall.copyWith(
                                        fontSize: 11,
                                        height: 1.1,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (showDots) ...[
                                    const SizedBox(height: 3),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        for (var i = 0;
                                            i < statusColors.length;
                                            i++) ...[
                                          if (i > 0) const SizedBox(width: 2),
                                          Container(
                                            key: ValueKey(
                                              'ats-cal-compact-status-dot-$day-$i',
                                            ),
                                            width: 6,
                                            height: 6,
                                            decoration: BoxDecoration(
                                              color: statusColors[i],
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopClaroDayCell(
    int day,
    List<AT> atsList,
    bool isToday,
    bool isWeekend,
  ) {
    final colors = context.tfColors;
    final accent = SapTableStyle.toolbarAccent(context);
    final hasATs = atsList.isNotEmpty;

    final Color bgColor = isToday
        ? accent.withValues(alpha: 0.10)
        : isWeekend
            ? colors.surfaceSecondary.withValues(alpha: 0.75)
            : colors.surface;

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(TFRadius.r8),
      child: InkWell(
        key: ValueKey('ats-cal-day-$day'),
        onTap: hasATs
            ? () async {
                await _showDayATs(day, atsList);
              }
            : null,
        focusColor: colors.focus,
        hoverColor: colors.hover,
        borderRadius: BorderRadius.circular(TFRadius.r8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          decoration: BoxDecoration(
            border: Border.all(
              color: isToday
                  ? accent
                  : SapTableStyle.enabledBorderColor(context),
              width: isToday ? 1.6 : 1,
            ),
            borderRadius: BorderRadius.circular(TFRadius.r8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: isToday ? 6 : 2,
                          vertical: isToday ? 1 : 0,
                        ),
                        decoration: isToday
                            ? BoxDecoration(
                                color: accent,
                                borderRadius: BorderRadius.circular(10),
                              )
                            : null,
                        child: Text(
                          day.toString(),
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight:
                                isToday ? FontWeight.w800 : FontWeight.w600,
                            color: isToday
                                ? Colors.white
                                : (isWeekend
                                    ? colors.textSecondary
                                    : colors.textPrimary),
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (hasATs) ...[
                    const SizedBox(width: 4),
                    Text(
                      '${atsList.length}',
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: colors.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ],
              ),
              if (hasATs)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: LayoutBuilder(
                      builder: (context, bodyConstraints) {
                        final availableHeight = bodyConstraints.maxHeight;
                        if (availableHeight <= 0) {
                          return const SizedBox.shrink();
                        }

                        final textScaler = MediaQuery.textScalerOf(context);
                        final chipHeight =
                            (textScaler.scale(10.5) * 1.18).ceilToDouble() +
                                6.5;
                        final moreHeight =
                            (textScaler.scale(10.0) * 1.18).ceilToDouble() +
                                2.0;

                        final int maxVisible;
                        if (atsList.length <= 3 &&
                            atsList.length * chipHeight <= availableHeight) {
                          maxVisible = atsList.length;
                        } else {
                          final chipsBudget = availableHeight - moreHeight;
                          if (chipsBudget <= 0) {
                            maxVisible = 0;
                          } else {
                            final fitting = (chipsBudget / chipHeight).floor();
                            final maxAllow = atsList.length > 3
                                ? 3
                                : atsList.length - 1;
                            maxVisible = fitting.clamp(0, maxAllow);
                          }
                        }

                        if (maxVisible == 0) {
                          return Align(
                            alignment: Alignment.centerLeft,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                atsList.length == 1
                                    ? '1 AT'
                                    : '${atsList.length} ATs',
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: SapTableStyle.linkColor(context),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          );
                        }

                        final visibleATs = atsList.take(maxVisible).toList();
                        final hiddenCount = atsList.length - visibleATs.length;

                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ...visibleATs.map(_buildDesktopClaroATChip),
                            if (hiddenCount > 0)
                              Padding(
                                padding: const EdgeInsets.only(top: 1),
                                child: Text(
                                  '+$hiddenCount mais',
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10,
                                    height: 1.15,
                                    color: SapTableStyle.linkColor(context),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopClaroATChip(AT at) {
    final colors = context.tfColors;
    final cacheTarefa = _atTarefaCache[at.id];
    final String? statusTarefa = cacheTarefa?['tarefa_status'];
    final String? nomeTarefa = cacheTarefa?['tarefa_nome'];
    final taskColor = _getTaskStatusColor(statusTarefa);
    final bgSystColor = _resolveAtSystemStatusColor(at.statusSistema, colors);

    final localCurto = at.local ?? at.edificacao ?? '';
    final labelSegmento =
        localCurto.isNotEmpty ? '${at.autorzTrab} · $localCurto' : at.autorzTrab;
    final tooltipMsg = [
      'AT ${at.autorzTrab}',
      if (localCurto.isNotEmpty) 'Local: $localCurto',
      if (at.statusSistema != null) 'Sistema: ${at.statusSistema}',
      if (at.statusUsuario != null) 'Usuário: ${at.statusUsuario}',
      if (at.textoBreve != null && at.textoBreve!.isNotEmpty) at.textoBreve!,
      if (nomeTarefa != null && nomeTarefa.isNotEmpty)
        'Tarefa: $nomeTarefa (${statusTarefa ?? '-'})',
    ].join('\n');

    return Tooltip(
      message: tooltipMsg,
      child: Container(
        margin: const EdgeInsets.only(bottom: 2),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: bgSystColor.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(3),
          border: Border(
            left: BorderSide(color: bgSystColor, width: 2.5),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                labelSegmento,
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.15,
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
              ),
            ),
            if (statusTarefa != null && statusTarefa.isNotEmpty) ...[
              const SizedBox(width: 3),
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: taskColor,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMonthNavigator(bool isMobile) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final monthNames = [
      'Janeiro',
      'Fevereiro',
      'Março',
      'Abril',
      'Maio',
      'Junho',
      'Julho',
      'Agosto',
      'Setembro',
      'Outubro',
      'Novembro',
      'Dezembro',
    ];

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
                _currentMonth = DateTime(
                  _currentMonth.year,
                  _currentMonth.month - 1,
                );
              });
            },
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${monthNames[_currentMonth.month - 1]} ${_currentMonth.year}',
                style: typography.sectionTitle.copyWith(
                  fontSize: isMobile ? 15 : 18,
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'ATs posicionadas pela Data Fim',
                style: typography.micro.copyWith(
                  fontSize: 11,
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
          IconButton(
            tooltip: 'Próximo mês',
            icon: Icon(Icons.chevron_right, color: colors.textPrimary),
            onPressed: () {
              setState(() {
                _currentMonth = DateTime(
                  _currentMonth.year,
                  _currentMonth.month + 1,
                );
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCalendar(Map<int, List<AT>> ats, bool isMobile) {
    final firstDay = DateTime(_currentMonth.year, _currentMonth.month, 1);
    final lastDay = DateTime(_currentMonth.year, _currentMonth.month + 1, 0);
    final daysInMonth = lastDay.day;
    final startWeekday = firstDay.weekday;

    return LayoutBuilder(
      builder: (context, constraints) {
        final headerHeight = isMobile ? 40.0 : 50.0;
        final padding = isMobile ? 16.0 : 24.0;
        final spacing = 8.0;
        final availableHeight =
            constraints.maxHeight - headerHeight - padding - spacing;

        final startWeekdayAdjusted = startWeekday % 7;
        final totalCells = daysInMonth + startWeekdayAdjusted;
        final weeksNeeded = (totalCells / 7).ceil();

        final cellSpacing = 4.0;
        final totalSpacing = (weeksNeeded - 1) * cellSpacing;
        final cellHeight = (availableHeight - totalSpacing) / weeksNeeded;

        final availableWidth = constraints.maxWidth - padding;
        final totalCellSpacing = 6 * cellSpacing;
        final cellWidth = (availableWidth - totalCellSpacing) / 7;

        return Padding(
          padding: EdgeInsets.all(isMobile ? 8 : 12),
          child: Column(
            children: [
              _buildWeekdayHeaders(isMobile),
              SizedBox(height: spacing),
              Expanded(
                child: _buildCalendarGrid(
                  ats,
                  daysInMonth,
                  startWeekday,
                  isMobile,
                  cellWidth: cellWidth,
                  cellHeight: cellHeight,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildWeekdayHeaders(bool isMobile) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final weekdays = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];
    return Row(
      children: weekdays.asMap().entries.map((entry) {
        final isWeekend = entry.key == 0 || entry.key == 6;
        return Expanded(
          child: Center(
            child: Text(
              entry.value,
              style: typography.labelMedium.copyWith(
                fontSize: isMobile ? 11 : 12,
                fontWeight: FontWeight.w700,
                color: isWeekend ? colors.warning : colors.textSecondary,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Future<void> _prefetchTarefasParaATs(List<AT> atsList) async {
    final supabase = widget.tarefasPorAtLoader == null ? _supabaseOrNull : null;
    if (widget.tarefasPorAtLoader == null && supabase == null) return;

    // Pegar IDs que ainda não temos em cache e não estão em voo
    final missingIds = atsList
        .map((a) => a.id)
        .where(
          (id) =>
              id.isNotEmpty &&
              !_atTarefaCache.containsKey(id) &&
              !_inFlightAtIds.contains(id),
        )
        .toSet()
        .toList();

    if (missingIds.isEmpty) return;

    _inFlightAtIds.addAll(missingIds);
    try {
      final List<dynamic> response;
      if (widget.tarefasPorAtLoader != null) {
        response = await widget.tarefasPorAtLoader!(missingIds);
      } else {
        dynamic query = supabase!
            .from('tasks_ats')
            .select(
              'at_id, tasks(id, tarefa, status, coordenador, data_inicio, data_fim, tasks_executores(executores(nome)))',
            )
            .inFilter('at_id', missingIds);
        response = await query as List;
      }

      final seenAtIds = <String>{};
      var anyUpdated = false;
      for (var item in response) {
        final atId = item['at_id'] as String?;
        final task = item['tasks'] as Map<String, dynamic>?;
        if (atId == null || task == null) continue;

        final tarefaId = task['id'] as String?;
        final tarefaNome = task['tarefa'] as String?;
        final tarefaStatus = task['status'] as String?;
        final tarefaCoordenador = task['coordenador'] as String?;
        final tarefaInicio = task['data_inicio']?.toString();
        final tarefaFim = task['data_fim']?.toString();

        // Montar executores
        String executoresStr = '';
        final tasksExecutores = task['tasks_executores'] as List<dynamic>?;
        if (tasksExecutores != null && tasksExecutores.isNotEmpty) {
          final nomes = <String>[];
          for (var te in tasksExecutores) {
            final exec = te['executores'] as Map<String, dynamic>?;
            final nome = exec != null ? exec['nome'] as String? : null;
            if (nome != null && nome.trim().isNotEmpty) {
              nomes.add(nome.trim());
            }
          }
          executoresStr = nomes.join(', ');
        }

        if (tarefaId != null) {
          _atTarefaCache[atId] = {
            'tarefa_id': tarefaId,
            'tarefa_nome': tarefaNome ?? '',
            'tarefa_status': tarefaStatus ?? '',
            'tarefa_coordenador': tarefaCoordenador ?? '',
            'tarefa_data_inicio': tarefaInicio ?? '',
            'tarefa_data_fim': tarefaFim ?? '',
            'tarefa_executores': executoresStr,
          };
          seenAtIds.add(atId);
          anyUpdated = true;
        }
      }

      // Grava sentinela vazia para evitar loop infinito em builds futuros quando AT não possui tarefa
      for (final id in missingIds) {
        if (!seenAtIds.contains(id) && !_atTarefaCache.containsKey(id)) {
          _atTarefaCache[id] = const {};
        }
      }

      if (anyUpdated && mounted) {
        setState(() {});
      }
    } catch (e) {
      debugPrint('Erro ao fazer prefetch de tarefas para ATs: $e');
    } finally {
      _inFlightAtIds.removeAll(missingIds);
    }
  }

  Widget _buildCalendarGrid(
    Map<int, List<AT>> atsDict,
    int daysInMonth,
    int startWeekday,
    bool isMobile, {
    required double cellWidth,
    required double cellHeight,
  }) {
    final startWeekdayAdjusted = startWeekday % 7;
    final totalCells = daysInMonth + startWeekdayAdjusted;
    final weeksNeeded = (totalCells / 7).ceil();
    final itemCount = weeksNeeded * 7;

    return GridView.builder(
      shrinkWrap: false,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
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

        final dayATs = atsDict[day] ?? [];
        final isToday =
            day == DateTime.now().day &&
            _currentMonth.month == DateTime.now().month &&
            _currentMonth.year == DateTime.now().year;
        final colIndex = index % 7;
        final isWeekend = colIndex == 0 || colIndex == 6;

        return _buildDayCell(day, dayATs, isToday, isWeekend, isMobile);
      },
    );
  }

  Widget _buildDayCell(
    int day,
    List<AT> atsList,
    bool isToday,
    bool isWeekend,
    bool isMobile,
  ) {
    final colors = context.tfColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = SapTableStyle.toolbarAccent(context);

    final Color bgColor = isToday
        ? accent.withValues(alpha: isDark ? 0.22 : 0.10)
        : isWeekend
            ? colors.surfaceSecondary.withValues(alpha: isDark ? 0.65 : 0.75)
            : colors.surface;

    return InkWell(
      onTap: () async {
        if (atsList.isNotEmpty) {
          await _showDayATs(day, atsList);
        }
      },
      borderRadius: BorderRadius.circular(TFRadius.r8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        decoration: BoxDecoration(
          color: bgColor,
          border: Border.all(
            color: isToday
                ? accent
                : SapTableStyle.enabledBorderColor(context),
            width: isToday ? 1.6 : 1,
          ),
          borderRadius: BorderRadius.circular(TFRadius.r8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isToday ? 6 : 2,
                    vertical: isToday ? 1 : 0,
                  ),
                  decoration: isToday
                      ? BoxDecoration(
                          color: accent,
                          borderRadius: BorderRadius.circular(10),
                        )
                      : null,
                  child: Text(
                    day.toString(),
                    style: TextStyle(
                      fontSize: isMobile ? 11.5 : 12.5,
                      fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
                      color: isToday
                          ? Colors.white
                          : (isWeekend ? colors.textSecondary : colors.textPrimary),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (atsList.isNotEmpty)
                  Text(
                    '${atsList.length}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: colors.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
            if (atsList.isNotEmpty)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: atsList.take(3).map((at) {
                      final cacheTarefa = _atTarefaCache[at.id];
                      final String? statusTarefa = cacheTarefa?['tarefa_status'];
                      final String? nomeTarefa = cacheTarefa?['tarefa_nome'];
                      final taskColor = _getTaskStatusColor(statusTarefa);

                      final bgSystColor = _resolveAtSystemStatusColor(
                        at.statusSistema,
                        colors,
                        highContrastFill:
                            Theme.of(context).brightness == Brightness.light,
                      );

                      final localCurto = at.local ?? at.edificacao ?? '';
                      final labelSegmento = localCurto.isNotEmpty
                          ? '${at.autorzTrab} · $localCurto'
                          : at.autorzTrab;
                      final tooltipMsg = [
                        'AT ${at.autorzTrab}',
                        if (localCurto.isNotEmpty) 'Local: $localCurto',
                        if (at.statusSistema != null) 'Sistema: ${at.statusSistema}',
                        if (at.statusUsuario != null) 'Usuário: ${at.statusUsuario}',
                        if (at.textoBreve != null && at.textoBreve!.isNotEmpty)
                          at.textoBreve!,
                        if (nomeTarefa != null && nomeTarefa.isNotEmpty)
                          'Tarefa: $nomeTarefa (${statusTarefa ?? '-'})',
                      ].join('\n');

                      return Tooltip(
                        message: tooltipMsg,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 2),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: bgSystColor.withValues(
                              alpha: isDark ? 0.24 : 0.14,
                            ),
                            borderRadius: BorderRadius.circular(3),
                            border: Border(
                              left: BorderSide(color: bgSystColor, width: 2.5),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  labelSegmento,
                                  style: TextStyle(
                                    fontSize: isMobile ? 9.5 : 10.5,
                                    color: colors.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  softWrap: false,
                                ),
                              ),
                              if (statusTarefa != null &&
                                  statusTarefa.isNotEmpty) ...[
                                const SizedBox(width: 3),
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: taskColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            if (atsList.length > 3)
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Text(
                  '+${atsList.length - 3} mais',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: isMobile ? 9 : 10,
                    color: SapTableStyle.linkColor(context),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showDayATs(int day, List<AT> atsList) async {
    if (_isOpeningDaySheet) return;
    _isOpeningDaySheet = true;
    try {
      await _prefetchTarefasParaATs(atsList);
      if (!mounted) return;

      if (!_isClaroTheme(context)) {
        await showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          builder: (context) => Container(
            padding: const EdgeInsets.all(20),
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.7,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'ATs do dia $day',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView.builder(
                    itemCount: atsList.length,
                    itemBuilder: (context, index) {
                      final at = atsList[index];
                      return _buildATCard(at);
                    },
                  ),
                ),
              ],
            ),
          ),
        );
        return;
      }

      final dayStr = day.toString().padLeft(2, '0');
      final monthStr = _currentMonth.month.toString().padLeft(2, '0');
      final dateSubtitle =
          '${atsList.length} ${atsList.length == 1 ? 'AT' : 'ATs'} · $dayStr/$monthStr/${_currentMonth.year}';

      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: context.tfColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (sheetContext) {
          final colors = sheetContext.tfColors;
          final typography = sheetContext.tfTypography;
          final isMobileSheet = Responsive.isMobile(sheetContext);

          return SafeArea(
            top: false,
            child: Container(
              padding: isMobileSheet
                  ? const EdgeInsets.fromLTRB(14, 14, 14, 12)
                  : const EdgeInsets.all(20),
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.78,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'ATs do dia $day',
                            style: typography.sectionTitle.copyWith(
                              fontSize: isMobileSheet ? 16.5 : 18,
                              fontWeight: FontWeight.w800,
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            dateSubtitle,
                            style: typography.caption.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: colors.textSecondary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Fechar lista do dia',
                      icon: Icon(Icons.close, color: colors.textPrimary),
                      onPressed: () => Navigator.of(sheetContext).pop(),
                    ),
                  ],
                ),
                SizedBox(height: isMobileSheet ? 10 : 14),
                Expanded(
                  child: ListView.builder(
                    key: const ValueKey('ats-cal-day-sheet-list'),
                    padding: const EdgeInsets.only(bottom: 12),
                    itemCount: atsList.length,
                    itemBuilder: (itemContext, index) {
                      final at = atsList[index];
                      return _buildATCardClaro(
                        sheetContext,
                        at,
                        isMobile: isMobileSheet,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    } finally {
      _isOpeningDaySheet = false;
    }
  }

  Widget _buildATCardClaro(
    BuildContext sheetContext,
    AT at, {
    required bool isMobile,
  }) {
    final colors = sheetContext.tfColors;
    final typography = sheetContext.tfTypography;
    final badgeColor = _resolveAtSystemStatusColor(
      at.statusSistema,
      colors,
      highContrastFill: true,
    );
    final cacheTarefa = _atTarefaCache[at.id];
    final statusBadge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: badgeColor,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        at.statusSistema ?? 'S/S',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );

    return Card(
      key: ValueKey('ats-cal-sheet-item-${at.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      color: colors.surface,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TFRadius.r8),
        side: BorderSide(color: SapTableStyle.enabledBorderColor(sheetContext)),
      ),
      child: InkWell(
        onTap: () {
          Navigator.of(sheetContext).pop();
          widget.onATTap?.call(at);
        },
        focusColor: colors.focus,
        hoverColor: colors.hover,
        borderRadius: BorderRadius.circular(TFRadius.r8),
        child: Padding(
          padding: EdgeInsets.all(isMobile ? 12 : 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isMobile)
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'AT: ${at.autorzTrab}',
                      style: typography.labelMedium.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: colors.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    statusBadge,
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'AT: ${at.autorzTrab}',
                        style: typography.labelMedium.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: colors.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    statusBadge,
                  ],
                ),
              if (at.localInstalacao != null &&
                  at.localInstalacao!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Local: ${at.localInstalacao}',
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
              if (at.textoBreve != null) ...[
                const SizedBox(height: 6),
                Text(
                  at.textoBreve!,
                  maxLines: isMobile ? 3 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: typography.bodySmall.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ],
              if (cacheTarefa != null) ...[
                const SizedBox(height: 8),
                if (isMobile)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: _getTaskStatusColor(
                            cacheTarefa['tarefa_status'],
                          ).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: _getTaskStatusColor(
                              cacheTarefa['tarefa_status'],
                            ),
                            width: 1,
                          ),
                        ),
                        child: Text(
                          cacheTarefa['tarefa_status'] ?? '-',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        cacheTarefa['tarefa_nome'] ?? '-',
                        style: typography.bodySmall.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  )
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: _getTaskStatusColor(
                            cacheTarefa['tarefa_status'],
                          ).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: _getTaskStatusColor(
                              cacheTarefa['tarefa_status'],
                            ),
                            width: 1,
                          ),
                        ),
                        child: Text(
                          cacheTarefa['tarefa_status'] ?? '-',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          cacheTarefa['tarefa_nome'] ?? '-',
                          style: typography.bodySmall.copyWith(
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildATCard(AT at) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final badgeColor = _resolveAtSystemStatusColor(
      at.statusSistema,
      colors,
      highContrastFill: Theme.of(context).brightness == Brightness.light,
    );

    final cacheTarefa = _atTarefaCache[at.id];

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: colors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TFRadius.r8),
        side: BorderSide(color: SapTableStyle.enabledBorderColor(context)),
      ),
      child: InkWell(
        onTap: () {
          Navigator.of(context).pop();
          widget.onATTap?.call(at);
        },
        borderRadius: BorderRadius.circular(TFRadius.r8),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'AT: ${at.autorzTrab}',
                      style: typography.labelMedium.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: colors.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: badgeColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      at.statusSistema ?? 'S/S',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              if (at.localInstalacao != null &&
                  at.localInstalacao!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Local: ${at.localInstalacao}',
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
              if (at.textoBreve != null) ...[
                const SizedBox(height: 6),
                Text(
                  at.textoBreve!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: typography.bodySmall.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ],
              if (cacheTarefa != null) ...[
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: _getTaskStatusColor(
                          cacheTarefa['tarefa_status'],
                        ).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: _getTaskStatusColor(
                            cacheTarefa['tarefa_status'],
                          ),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        cacheTarefa['tarefa_status'] ?? '-',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: _getTaskStatusColor(
                            cacheTarefa['tarefa_status'],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        cacheTarefa['tarefa_nome'] ?? '-',
                        style: typography.bodySmall.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Map<int, List<AT>> _getATsForMonth(List<AT> allAts) {
    final atsByDay = <int, List<AT>>{};

    for (var at in allAts) {
      if (at.dataFim != null) {
        final vencimento = at.dataFim!;

        if (vencimento.year == _currentMonth.year &&
            vencimento.month == _currentMonth.month) {
          final day = vencimento.day;
          final dayATs = atsByDay.putIfAbsent(day, () => <AT>[]);
          if (!dayATs.any((a) => a.id == at.id)) {
            dayATs.add(at);
          }
        }
      }
    }

    return atsByDay;
  }
}
