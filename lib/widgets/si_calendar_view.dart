import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/si.dart';
import '../utils/responsive.dart';
import '../design_system/taskflow_design_system.dart';

class SiCalendarView extends StatefulWidget {
  final List<SI> sis;
  final Function(SI)? onSITap;

  const SiCalendarView({super.key, required this.sis, this.onSITap});

  @override
  State<SiCalendarView> createState() => _SiCalendarViewState();
}

class _SiCalendarViewState extends State<SiCalendarView> {
  static const List<String> _monthNames = [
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

  static const List<String> _weekdays = [
    'Dom',
    'Seg',
    'Ter',
    'Qua',
    'Qui',
    'Sex',
    'Sáb',
  ];

  static const String _fullSubtitle =
      'SIs posicionadas pela Data Fim (ou Data Início quando sem Data Fim)';
  static const String _compactSubtitle =
      'Data Fim ou, se ausente, Data Início';

  DateTime _currentMonth = DateTime.now();
  SupabaseClient? get _supabaseOrNull {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }
  final Map<String, Map<String, String>> _siTarefaCache = {};
  bool _isOpeningDialog = false;

  @override
  void didUpdateWidget(covariant SiCalendarView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sis != widget.sis) {
      final newIds = widget.sis.map((s) => s.id).toSet();
      _siTarefaCache.removeWhere((id, _) => !newIds.contains(id));
    }
  }

  bool _isClaroTheme(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness != Brightness.light) return false;
    final colors = context.tfColors;
    final isAxia = colors.primary == TFPrimitiveColors.axiaBlue ||
        colors.background == TFPrimitiveColors.axiaOffWhite ||
        colors.textPrimary == TFPrimitiveColors.axiaNavy;
    return !isAxia;
  }

  void _goToPreviousMonth() {
    setState(() {
      _currentMonth = DateTime(
        _currentMonth.year,
        _currentMonth.month - 1,
      );
    });
  }

  void _goToNextMonth() {
    setState(() {
      _currentMonth = DateTime(
        _currentMonth.year,
        _currentMonth.month + 1,
      );
    });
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

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final isClaro = _isClaroTheme(context);
    final sisPorDia = _getSIsForMonth(widget.sis);
    _prefetchTarefasParaSIs(sisPorDia.values.expand((e) => e).toList());

    final content = Column(
      children: [
        _buildMonthNavigator(isMobile, isClaro: isClaro),
        Expanded(child: _buildCalendar(sisPorDia, isMobile, isClaro: isClaro)),
      ],
    );

    if (isClaro) {
      return ColoredBox(
        color: context.tfColors.background,
        child: content,
      );
    }

    return content;
  }

  Widget _buildMonthNavigator(bool isMobile, {required bool isClaro}) {
    final colors = context.tfColors;
    final monthTitle =
        '${_monthNames[_currentMonth.month - 1]} ${_currentMonth.year}';

    if (!isClaro) {
      return Container(
        padding: EdgeInsets.all(isMobile ? 12 : 16),
        color: colors.surface,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              onPressed: _goToPreviousMonth,
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  monthTitle,
                  style: TextStyle(
                    fontSize: isMobile ? 16 : 20,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _fullSubtitle,
                  style: TextStyle(
                    fontSize: isMobile ? 10 : 11,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              onPressed: _goToNextMonth,
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final isCompact = isMobile || width < Responsive.mobileBreakpoint;
        final subtitleText = isCompact ? _compactSubtitle : _fullSubtitle;
        final horizontalPad = width < 400 ? 8.0 : 16.0;
        final verticalPad = isCompact ? 8.0 : 12.0;
        final titleFontSize = width < 400 ? 15.0 : (isCompact ? 16.0 : 20.0);
        final subtitleFontSize = isCompact ? 10.0 : 11.0;

        final titleWidget = Text(
          monthTitle,
          key: const ValueKey('si_calendar_month_title'),
          textAlign: TextAlign.center,
          softWrap: true,
          style: TextStyle(
            fontSize: titleFontSize,
            fontWeight: FontWeight.bold,
            height: 1.15,
            color: colors.textPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        );

        final subtitleWidget = Tooltip(
          message: _fullSubtitle,
          child: Text(
            subtitleText,
            key: const ValueKey('si_calendar_subtitle'),
            textAlign: TextAlign.center,
            softWrap: true,
            style: TextStyle(
              fontSize: subtitleFontSize,
              height: 1.2,
              color: colors.textSecondary,
            ),
          ),
        );

        return Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPad,
            vertical: verticalPad,
          ),
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border(
              bottom: BorderSide(color: colors.borderSubtle),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
                    tooltip: 'Mês anterior',
                    color: colors.textPrimary,
                    constraints: const BoxConstraints(
                      minWidth: 40,
                      minHeight: 40,
                    ),
                    padding: EdgeInsets.zero,
                    onPressed: _goToPreviousMonth,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: isCompact
                        ? titleWidget
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              titleWidget,
                              const SizedBox(height: 2),
                              subtitleWidget,
                            ],
                          ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    tooltip: 'Próximo mês',
                    color: colors.textPrimary,
                    constraints: const BoxConstraints(
                      minWidth: 40,
                      minHeight: 40,
                    ),
                    padding: EdgeInsets.zero,
                    onPressed: _goToNextMonth,
                  ),
                ],
              ),
              if (isCompact) ...[
                const SizedBox(height: 2),
                subtitleWidget,
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildCalendar(
    Map<int, List<SI>> sisMap,
    bool isMobile, {
    required bool isClaro,
  }) {
    final firstDay = DateTime(_currentMonth.year, _currentMonth.month, 1);
    final lastDay = DateTime(_currentMonth.year, _currentMonth.month + 1, 0);
    final daysInMonth = lastDay.day;
    final startWeekday = firstDay.weekday;

    if (!isClaro) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final headerHeight = isMobile ? 40.0 : 50.0;
          const padding = 16.0;
          const spacing = 8.0;
          final availableHeight =
              constraints.maxHeight - headerHeight - padding - spacing;

          final startWeekdayAdjusted = startWeekday % 7;
          final totalCells = daysInMonth + startWeekdayAdjusted;
          final weeksNeeded = (totalCells / 7).ceil();

          const cellSpacing = 4.0;
          final totalSpacing = (weeksNeeded - 1) * cellSpacing;
          final cellHeight = (availableHeight - totalSpacing) / weeksNeeded;

          final availableWidth = constraints.maxWidth - padding;
          const totalCellSpacing = 6 * cellSpacing;
          final cellWidth = (availableWidth - totalCellSpacing) / 7;

          return Padding(
            padding: EdgeInsets.all(isMobile ? 8 : 12),
            child: Column(
              children: [
                _buildWeekdayHeaders(isMobile, isClaro: false),
                const SizedBox(height: spacing),
                Expanded(
                  child: _buildCalendarGrid(
                    sisMap,
                    daysInMonth,
                    startWeekday,
                    isMobile,
                    isClaro: false,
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

    final textScaler = MediaQuery.textScalerOf(context);
    final textScale = (textScaler.scale(10.0) / 10.0).clamp(1.0, 3.0);
    const cellSpacing = 4.0;

    return Padding(
      padding: EdgeInsets.all(isMobile ? 8 : 12),
      child: Column(
        children: [
          _buildWeekdayHeaders(isMobile, isClaro: true),
          SizedBox(height: isMobile ? 6 : 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final startWeekdayAdjusted = startWeekday % 7;
                final totalCells = daysInMonth + startWeekdayAdjusted;
                final weeksNeeded = (totalCells / 7).ceil();

                final gridWidth = constraints.maxWidth;
                final gridHeight = constraints.maxHeight;
                final cellWidth = math.max(
                  24.0,
                  (gridWidth - 6 * cellSpacing) / 7,
                );
                final isCompactCell = cellWidth < 80.0;

                final totalVerticalSpacing = (weeksNeeded - 1) * cellSpacing;
                final idealRowHeight = gridHeight.isFinite && gridHeight > 0
                    ? ((gridHeight - totalVerticalSpacing) / weeksNeeded)
                        .floorToDouble()
                    : 100.0;
                final minRowHeight = isCompactCell
                    ? (28.0 + 22.0 * textScale).ceilToDouble()
                    : (44.0 + 34.0 * textScale).ceilToDouble();
                final rowHeight = math.max(idealRowHeight, minRowHeight);

                return _buildCalendarGrid(
                  sisMap,
                  daysInMonth,
                  startWeekday,
                  isMobile,
                  isClaro: true,
                  cellWidth: cellWidth,
                  cellHeight: rowHeight,
                  isCompactCell: isCompactCell,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeekdayHeaders(bool isMobile, {required bool isClaro}) {
    final colors = context.tfColors;

    if (!isClaro) {
      return Row(
        children: _weekdays.map((day) {
          return Expanded(
            child: Center(
              child: Text(
                day,
                style: TextStyle(
                  fontSize: isMobile ? 11 : 12,
                  fontWeight: FontWeight.bold,
                  color: colors.textSecondary,
                ),
              ),
            ),
          );
        }).toList(),
      );
    }

    return Row(
      children: List.generate(_weekdays.length, (index) {
        final isWeekend = index == 0 || index == 6;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: index < 6 ? 4 : 0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
              decoration: BoxDecoration(
                color: colors.surfaceSecondary,
                borderRadius: BorderRadius.circular(TFRadius.r4),
              ),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _weekdays[index],
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: isMobile ? 11 : 12,
                      fontWeight: FontWeight.bold,
                      height: 1.15,
                      color: isWeekend
                          ? colors.textSecondary
                          : colors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Future<void> _prefetchTarefasParaSIs(List<SI> sisList) async {
    final supabase = _supabaseOrNull;
    if (supabase == null) return;
    final missingIds = sisList
        .where((s) => !_siTarefaCache.containsKey(s.id))
        .map((s) => s.id)
        .toList();
    if (missingIds.isEmpty) return;

    try {
      final res = await supabase
          .from('task_sis')
          .select('si_id, task:tarefas(nome, status, divisao)')
          .inFilter('si_id', missingIds);

      final Map<String, Map<String, String>> newEntries = {};
      for (final row in (res as List)) {
        final sid = row['si_id'] as String;
        final task = row['task'] as Map<String, dynamic>?;
        if (task != null) {
          newEntries[sid] = {
            'nome': task['nome'] as String? ?? 'Sem nome',
            'status': task['status'] as String? ?? 'N/A',
            'divisao': task['divisao'] as String? ?? '',
          };
        }
      }

      for (final id in missingIds) {
        if (!newEntries.containsKey(id)) {
          newEntries[id] = {'nome': '', 'status': '', 'divisao': ''};
        }
      }

      if (mounted) {
        setState(() {
          _siTarefaCache.addAll(newEntries);
        });
      }
    } catch (_) {}
  }

  Map<int, List<SI>> _getSIsForMonth(List<SI> allSis) {
    final map = <int, List<SI>>{};
    for (final si in allSis) {
      final date = si.dataFim ?? si.dataInicio;
      if (date != null &&
          date.year == _currentMonth.year &&
          date.month == _currentMonth.month) {
        map.putIfAbsent(date.day, () => []).add(si);
      }
    }
    return map;
  }

  Widget _buildCalendarGrid(
    Map<int, List<SI>> sisMap,
    int daysInMonth,
    int startWeekday,
    bool isMobile, {
    required bool isClaro,
    required double cellWidth,
    required double cellHeight,
    bool isCompactCell = false,
  }) {
    final startWeekdayAdjusted = startWeekday % 7;
    final totalCells = daysInMonth + startWeekdayAdjusted;
    final weeksNeeded = (totalCells / 7).ceil();

    if (!isClaro) {
      return GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 7,
          childAspectRatio: cellWidth / cellHeight,
          crossAxisSpacing: 4,
          mainAxisSpacing: 4,
        ),
        itemCount: weeksNeeded * 7,
        itemBuilder: (context, index) {
          final dayNumber = index - startWeekdayAdjusted + 1;
          if (dayNumber < 1 || dayNumber > daysInMonth) {
            return const SizedBox.shrink();
          }

          final sisDoDia = sisMap[dayNumber] ?? [];
          return _buildDayCell(dayNumber, sisDoDia, isMobile, isClaro: false);
        },
      );
    }

    final totalGridHeight = weeksNeeded * cellHeight + (weeksNeeded - 1) * 4.0;
    return GridView.builder(
      padding: EdgeInsets.zero,
      physics: const ClampingScrollPhysics(),
      cacheExtent: totalGridHeight,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisExtent: cellHeight,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
      ),
      itemCount: weeksNeeded * 7,
      itemBuilder: (context, index) {
        final dayNumber = index - startWeekdayAdjusted + 1;
        if (dayNumber < 1 || dayNumber > daysInMonth) {
          return _buildClaroEmptyCell(context);
        }

        final sisDoDia = sisMap[dayNumber] ?? const [];
        return _buildDayCell(
          dayNumber,
          sisDoDia,
          isMobile,
          isClaro: true,
          cellWidth: cellWidth,
          isCompactCell: isCompactCell,
        );
      },
    );
  }

  Widget _buildClaroEmptyCell(BuildContext context) {
    final colors = context.tfColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceSecondary.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(TFRadius.r8),
        border: Border.all(
          color: colors.borderSubtle.withValues(alpha: 0.55),
        ),
      ),
      child: const SizedBox.expand(),
    );
  }

  Widget _buildDayCell(
    int day,
    List<SI> sisList,
    bool isMobile, {
    required bool isClaro,
    double cellWidth = 120.0,
    bool isCompactCell = false,
  }) {
    final colors = context.tfColors;
    final today = DateTime.now();
    final cellDate = DateTime(_currentMonth.year, _currentMonth.month, day);
    final isWeekend = cellDate.weekday == DateTime.saturday ||
        cellDate.weekday == DateTime.sunday;
    final isToday = today.year == _currentMonth.year &&
        today.month == _currentMonth.month &&
        today.day == day;

    final dayBadge = Container(
      padding: isToday
          ? EdgeInsets.symmetric(
              horizontal: (isClaro && isCompactCell) ? 4 : 6,
              vertical: 1,
            )
          : EdgeInsets.zero,
      decoration: isToday
          ? BoxDecoration(
              color: colors.primary,
              borderRadius: BorderRadius.circular(10),
            )
          : null,
      child: Text(
        '$day',
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          fontSize: (isClaro && isCompactCell) ? 11 : (isMobile ? 11 : 12.5),
          height: isClaro ? 1.15 : null,
          fontWeight: isToday ? FontWeight.w700 : FontWeight.w600,
          color: isToday
              ? Colors.white
              : (isWeekend ? colors.textSecondary : colors.textPrimary),
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );

    final countBadge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: colors.primary,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '${sisList.length}',
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          fontSize: 10,
          height: isClaro ? 1.15 : null,
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontFeatures: isClaro ? const [FontFeature.tabularFigures()] : null,
        ),
      ),
    );

    if (!isClaro) {
      return InkWell(
        onTap: sisList.isNotEmpty
            ? () => _showDayDetailsDialog(day, sisList, isClaro: false)
            : null,
        borderRadius: BorderRadius.circular(TFRadius.r8),
        child: Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: isToday
                ? colors.primary.withValues(alpha: 0.10)
                : isWeekend
                    ? colors.surfaceSecondary.withValues(alpha: 0.55)
                    : colors.surface,
            border: Border.all(
              color: isToday ? colors.primary : colors.borderSubtle,
              width: isToday ? 1.8 : 1,
            ),
            borderRadius: BorderRadius.circular(TFRadius.r8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  dayBadge,
                  if (sisList.isNotEmpty) countBadge,
                ],
              ),
              const SizedBox(height: 4),
              Expanded(
                child: ListView(
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    ...sisList.take(isMobile ? 2 : 3).map(
                          (si) => _buildSiChip(si, isMobile, colors),
                        ),
                    if (sisList.length > (isMobile ? 2 : 3))
                      Text(
                        '+${sisList.length - (isMobile ? 2 : 3)} mais',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: colors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final borderColor = isToday
        ? colors.primary
        : (sisList.isNotEmpty ? colors.borderDefault : colors.borderSubtle);
    final cellBackground = isToday
        ? colors.primary.withValues(alpha: 0.10)
        : isWeekend
            ? colors.surfaceSecondary.withValues(alpha: 0.65)
            : colors.surface;
    final monthName = _monthNames[_currentMonth.month - 1];
    final semanticsLabel = sisList.isEmpty
        ? 'Dia $day de $monthName, nenhuma SI'
        : 'Dia $day de $monthName, ${sisList.length} ${sisList.length == 1 ? 'SI' : 'SIs'}. Toque para ver detalhes';

    return Semantics(
      button: sisList.isNotEmpty,
      label: semanticsLabel,
      child: Material(
        key: ValueKey('si_calendar_day_$day'),
        color: cellBackground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TFRadius.r8),
          side: BorderSide(
            color: borderColor,
            width: isToday ? 1.8 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: sisList.isNotEmpty
              ? () => _showDayDetailsDialog(day, sisList, isClaro: true)
              : null,
          hoverColor: colors.hover,
          borderRadius: BorderRadius.circular(TFRadius.r8),
          child: Padding(
            padding: EdgeInsets.all(isCompactCell ? 3 : 5),
            child: isCompactCell
                ? _buildClaroCompactDayContent(
                    sisList: sisList,
                    dayBadge: dayBadge,
                    countBadge: countBadge,
                    colors: colors,
                  )
                : _buildClaroExpandedDayContent(
                    sisList: sisList,
                    dayBadge: dayBadge,
                    countBadge: countBadge,
                    isMobile: isMobile,
                    cellWidth: cellWidth,
                    colors: colors,
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildClaroCompactDayContent({
    required List<SI> sisList,
    required Widget dayBadge,
    required Widget countBadge,
    required TFSemanticColors colors,
  }) {
    final statusColors = <Color>[];
    for (final si in sisList) {
      final statusTarefa = _siTarefaCache[si.id]?['status'];
      final color = statusTarefa != null && statusTarefa.isNotEmpty
          ? _getTaskStatusColor(statusTarefa)
          : colors.primary;
      if (!statusColors.contains(color)) {
        statusColors.add(color);
      }
      if (statusColors.length == 3) break;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: dayBadge,
        ),
        if (sisList.isNotEmpty)
          Expanded(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (statusColors.isNotEmpty) ...[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: statusColors
                            .map(
                              (color) => Container(
                                width: 5,
                                height: 5,
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 1),
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 2),
                    ],
                    countBadge,
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildClaroExpandedDayContent({
    required List<SI> sisList,
    required Widget dayBadge,
    required Widget countBadge,
    required bool isMobile,
    required double cellWidth,
    required TFSemanticColors colors,
  }) {
    final textScaler = MediaQuery.textScalerOf(context);
    final isWideCell = cellWidth >= 140.0;
    final chipFontSize = isWideCell ? 10.5 : 10.0;
    final moreFontSize = isWideCell ? 10.0 : 9.5;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: dayBadge,
              ),
            ),
            if (sisList.isNotEmpty) ...[
              const SizedBox(width: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: countBadge,
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Expanded(
          child: sisList.isEmpty
              ? const SizedBox.shrink()
              : LayoutBuilder(
                  builder: (context, bodyConstraints) {
                    final availableHeight = bodyConstraints.maxHeight;
                    if (availableHeight <= 0) {
                      return const SizedBox.shrink();
                    }

                    final chipHeight =
                        (textScaler.scale(chipFontSize) * 1.25).ceilToDouble() +
                            8.0;
                    final moreHeight =
                        (textScaler.scale(moreFontSize) * 1.25).ceilToDouble() +
                            2.0;

                    final int maxVisibleChips;
                    if (sisList.length * chipHeight <= availableHeight) {
                      maxVisibleChips = sisList.length;
                    } else {
                      final chipsBudget = availableHeight - moreHeight;
                      maxVisibleChips = chipsBudget > 0
                          ? (chipsBudget / chipHeight)
                              .floor()
                              .clamp(0, sisList.length - 1)
                          : 0;
                    }

                    if (maxVisibleChips == 0) {
                      return Align(
                        alignment: Alignment.topLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${sisList.length} ${sisList.length == 1 ? 'SI' : 'SIs'}',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: moreFontSize,
                              height: 1.2,
                              fontWeight: FontWeight.w600,
                              color: colors.primary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      );
                    }

                    final visibleSis = sisList.take(maxVisibleChips).toList();
                    final hiddenCount = sisList.length - visibleSis.length;

                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ...visibleSis.map(
                          (si) => _buildSiChip(
                            si,
                            isMobile,
                            colors,
                            fontSize: chipFontSize,
                            lineHeight: 1.2,
                          ),
                        ),
                        if (hiddenCount > 0)
                          Text(
                            '+$hiddenCount mais',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: moreFontSize,
                              height: 1.2,
                              fontWeight: FontWeight.w600,
                              color: colors.textSecondary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildSiChip(
    SI si,
    bool isMobile,
    TFSemanticColors colors, {
    double? fontSize,
    double? lineHeight,
  }) {
    final tarefa = _siTarefaCache[si.id];
    final statusTarefa = tarefa?['status'];
    final statusColor = statusTarefa != null && statusTarefa.isNotEmpty
        ? _getTaskStatusColor(statusTarefa)
        : colors.primary;
    final localTag =
        (si.local != null && si.local!.isNotEmpty) ? ' · ${si.local}' : '';

    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Tooltip(
        message:
            'SI ${si.solicitacao}$localTag\n'
            '${si.textoBreve ?? "Sem descrição"}'
            '${statusTarefa != null && statusTarefa.isNotEmpty ? "\nTarefa: $statusTarefa" : ""}',
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.14),
              border: Border(left: BorderSide(color: statusColor, width: 2.5)),
            ),
            child: Text(
              '${si.solicitacao}$localTag',
              style: TextStyle(
                fontSize: fontSize ?? (isMobile ? 9.5 : 10.5),
                height: lineHeight,
                color: colors.textPrimary,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showDayDetailsDialog(
    int day,
    List<SI> sisList, {
    required bool isClaro,
  }) async {
    if (_isOpeningDialog) return;
    _isOpeningDialog = true;
    final colors = context.tfColors;

    try {
      if (!isClaro) {
        await showDialog(
          context: context,
          builder: (dialogContext) {
            return AlertDialog(
              title: Text(
                'SIs para o dia $day/${_currentMonth.month}/${_currentMonth.year}',
              ),
              content: SizedBox(
                width: 450,
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: sisList.length,
                  separatorBuilder: (context, index) =>
                      const Divider(height: 1),
                  itemBuilder: (context, index) => _buildDayDetailsItem(
                    dialogContext,
                    sisList[index],
                    colors,
                    isClaro: false,
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Fechar'),
                ),
              ],
            );
          },
        );
        return;
      }

      await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final dialogColors = dialogContext.tfColors;
        final mediaSize = MediaQuery.sizeOf(dialogContext);
        final isNarrow = mediaSize.width < 480;
        final horizontalInset = isNarrow ? 12.0 : 24.0;
        final verticalInset = isNarrow ? 16.0 : 24.0;
        final maxDialogWidth = math.min(
          480.0,
          math.max(240.0, mediaSize.width - horizontalInset * 2),
        );
        final maxDialogHeight = math.max(220.0, mediaSize.height * 0.84);

        return Dialog(
          key: const ValueKey('si_calendar_day_dialog'),
          backgroundColor: dialogColors.surface,
          surfaceTintColor: Colors.transparent,
          insetPadding: EdgeInsets.symmetric(
            horizontal: horizontalInset,
            vertical: verticalInset,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TFRadius.r12),
            side: BorderSide(color: dialogColors.borderSubtle),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: maxDialogWidth,
              maxHeight: maxDialogHeight,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    isNarrow ? 12 : 16,
                    12,
                    8,
                    10,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          'SIs para o dia $day/${_currentMonth.month}/${_currentMonth.year}',
                          style: TextStyle(
                            fontSize: isNarrow ? 14.5 : 16.0,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                            color: dialogColors.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Fechar',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 36,
                        ),
                        icon: Icon(
                          Icons.close,
                          size: 20,
                          color: dialogColors.textSecondary,
                        ),
                        onPressed: () => Navigator.pop(dialogContext),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: dialogColors.borderSubtle),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: EdgeInsets.all(isNarrow ? 10 : 14),
                    itemCount: sisList.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 8),
                    itemBuilder: (itemContext, index) => _buildDayDetailsItem(
                      dialogContext,
                      sisList[index],
                      dialogColors,
                      isClaro: true,
                      isNarrow: isNarrow,
                    ),
                  ),
                ),
                Divider(height: 1, color: dialogColors.borderSubtle),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('Fechar'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    } finally {
      _isOpeningDialog = false;
    }
  }

  Widget _buildDayDetailsItem(
    BuildContext dialogContext,
    SI si,
    TFSemanticColors colors, {
    required bool isClaro,
    bool isNarrow = false,
  }) {
    final tarefa = _siTarefaCache[si.id];
    final statusTarefa = tarefa?['status'];
    final statusColor = statusTarefa != null && statusTarefa.isNotEmpty
        ? _getTaskStatusColor(statusTarefa)
        : colors.primary;

    final tile = ListTile(
      dense: true,
      contentPadding: isClaro
          ? EdgeInsets.symmetric(
              horizontal: isNarrow ? 10 : 14,
              vertical: 4,
            )
          : null,
      title: Text(
        'SI ${si.solicitacao} - ${si.textoBreve ?? 'Sem descrição'}',
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: isClaro ? colors.textPrimary : null,
        ),
      ),
      subtitle: Text(
        'Tipo: ${si.tipo ?? 'N/A'} • Local: ${si.local ?? si.localInstalacao ?? 'N/A'}'
        '${statusTarefa != null && statusTarefa.isNotEmpty ? ' • Tarefa: $statusTarefa' : ''}',
        style: isClaro ? TextStyle(color: colors.textSecondary) : null,
      ),
      trailing: Icon(Icons.chevron_right, color: colors.textSecondary),
      onTap: () {
        Navigator.pop(dialogContext);
        widget.onSITap?.call(si);
      },
    );

    if (!isClaro) return tile;

    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TFRadius.r8),
        side: BorderSide(color: colors.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: statusColor, width: 3.5),
          ),
        ),
        child: tile,
      ),
    );
  }
}
