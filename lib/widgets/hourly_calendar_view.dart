import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/task.dart';
import '../services/theme_service.dart';

class HourlyCalendarView extends StatefulWidget {
  final List<Task> tasks;
  final DateTime startDate;
  final DateTime endDate;

  const HourlyCalendarView({
    super.key,
    required this.tasks,
    required this.startDate,
    required this.endDate,
  });

  @override
  State<HourlyCalendarView> createState() => _HourlyCalendarViewState();
}

class _HourlyCalendarViewState extends State<HourlyCalendarView> {
  static const double _hourHeight = 44.0;
  static const double _dayWidth = 220.0;
  static const double _headerHeight = 36.0;
  static const double _timeColWidth = 56.0;

  late List<DateTime> _days;
  final ScrollController _scrollController = ScrollController();
  final ScrollController _verticalScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _days = _getDaysInRange(widget.startDate, widget.endDate);
  }

  @override
  void didUpdateWidget(covariant HourlyCalendarView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isSameDay(oldWidget.startDate, widget.startDate) ||
        !_isSameDay(oldWidget.endDate, widget.endDate)) {
      _days = _getDaysInRange(widget.startDate, widget.endDate);
    }
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _verticalScrollController.dispose();
    super.dispose();
  }

  List<DateTime> _getDaysInRange(DateTime start, DateTime end) {
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);
    final out = <DateTime>[];
    var cur = s;
    while (!cur.isAfter(e)) {
      out.add(cur);
      cur = DateTime(cur.year, cur.month, cur.day + 1);
    }
    return out;
  }

  String _weekdayShort(DateTime d) {
    const names = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];
    // Dart weekday: 1=Mon..7=Sun
    return names[(d.weekday - 1) % 7];
  }

  List<GanttSegment> _segmentsForDay(Task t, DateTime day) {
    final startDay = DateTime(day.year, day.month, day.day);
    final endDay = DateTime(day.year, day.month, day.day + 1);
    final segs = <GanttSegment>[];
    // Prefer executorPeriods if exist, else ganttSegments, else fallback to task range
    if (t.executorPeriods.isNotEmpty) {
      for (final ep in t.executorPeriods) {
        for (final sg in ep.periods) {
          if (sg.dataFim.isAfter(startDay) && sg.dataInicio.isBefore(endDay)) {
            segs.add(sg);
          }
        }
      }
    } else if (t.ganttSegments.isNotEmpty) {
      for (final sg in t.ganttSegments) {
        if (sg.dataFim.isAfter(startDay) && sg.dataInicio.isBefore(endDay)) {
          segs.add(sg);
        }
      }
    } else {
      if (t.dataFim.isAfter(startDay) && t.dataInicio.isBefore(endDay)) {
        segs.add(GanttSegment(
          dataInicio: t.dataInicio,
          dataFim: t.dataFim,
          label: t.tarefa,
          tipo: t.tipo,
        ));
      }
    }
    return segs;
  }

  bool _isClaroTheme(BuildContext context) {
    return ThemeService.getCurrentTheme() == AppTheme.light &&
        Theme.of(context).brightness == Brightness.light;
  }

  ({double top, double height}) _computeSegmentVerticalBounds(
    GanttSegment sg,
    DateTime day,
  ) {
    final dayStart = DateTime(day.year, day.month, day.day);
    final dayEnd = DateTime(day.year, day.month, day.day + 1);
    final start = sg.dataInicio.isBefore(dayStart) ? dayStart : sg.dataInicio;
    final end = sg.dataFim.isAfter(dayEnd) ? dayEnd : sg.dataFim;
    final startHour = start.hour + (start.minute / 60.0);
    final endHour = !end.isBefore(dayEnd)
        ? 24.0
        : end.hour + (end.minute / 60.0);
    final top = startHour * _hourHeight;
    final height = ((endHour - startHour).clamp(0.25, 24.0)) * _hourHeight;
    return (top: top, height: height);
  }

  List<_HourlyTaskPlacement> _computeClaroPlacements(
    List<Task> dayTasks,
    DateTime day,
  ) {
    final raw = <_HourlyTaskPlacement>[];

    for (final t in dayTasks) {
      final segs = _segmentsForDay(t, day);
      for (final sg in segs) {
        final bounds = _computeSegmentVerticalBounds(sg, day);
        raw.add(
          _HourlyTaskPlacement(
            task: t,
            segment: sg,
            top: bounds.top,
            height: bounds.height,
            laneIndex: 0,
            laneCount: 1,
          ),
        );
      }
    }

    if (raw.length <= 1) return raw;

    bool overlaps(_HourlyTaskPlacement a, _HourlyTaskPlacement b) {
      return a.top < b.bottom && b.top < a.bottom;
    }

    final visited = List<bool>.filled(raw.length, false);
    final laneIndices = List<int>.filled(raw.length, 0);
    final laneCounts = List<int>.filled(raw.length, 1);

    for (var i = 0; i < raw.length; i++) {
      if (visited[i]) continue;
      final cluster = <int>[];
      final queue = <int>[i];
      visited[i] = true;

      while (queue.isNotEmpty) {
        final cur = queue.removeAt(0);
        cluster.add(cur);
        for (var j = 0; j < raw.length; j++) {
          if (!visited[j] && overlaps(raw[cur], raw[j])) {
            visited[j] = true;
            queue.add(j);
          }
        }
      }

      if (cluster.length == 1) continue;

      cluster.sort();
      final lanes = <List<int>>[];
      for (final idx in cluster) {
        var assigned = -1;
        for (var l = 0; l < lanes.length; l++) {
          final hasConflict =
              lanes[l].any((other) => overlaps(raw[idx], raw[other]));
          if (!hasConflict) {
            assigned = l;
            break;
          }
        }
        if (assigned == -1) {
          assigned = lanes.length;
          lanes.add([idx]);
        } else {
          lanes[assigned].add(idx);
        }
        laneIndices[idx] = assigned;
      }

      final totalLanes = lanes.length;
      for (final idx in cluster) {
        laneCounts[idx] = totalLanes;
      }
    }

    return List.generate(raw.length, (i) {
      final item = raw[i];
      return _HourlyTaskPlacement(
        task: item.task,
        segment: item.segment,
        top: item.top,
        height: item.height,
        laneIndex: laneIndices[i],
        laneCount: laneCounts[i],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isClaroTheme(context)) {
      return _buildClaroView(context);
    }
    return _buildLegacyView(context);
  }

  Widget _buildClaroView(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final borders = context.tfBorders;
    final totalHeight = _headerHeight + (_hourHeight * 24);
    final totalWidth = _timeColWidth + (_days.length * _dayWidth);

    final headerRow = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: _timeColWidth,
          height: _headerHeight,
          decoration: BoxDecoration(
            color: colors.surfaceSecondary,
            border: Border(
              right: borders.sideSubtle(colors.borderDefault),
              bottom: borders.sideSubtle(colors.borderDefault),
            ),
          ),
        ),
        ..._days.map((day) {
          return Container(
            width: _dayWidth,
            height: _headerHeight,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: TFSpacing.s8),
            decoration: BoxDecoration(
              color: colors.surfaceSecondary,
              border: Border(
                right: borders.sideSubtle(colors.borderDefault),
                bottom: borders.sideSubtle(colors.borderDefault),
              ),
            ),
            child: Text(
              '${day.day.toString().padLeft(2, '0')}/${day.month.toString().padLeft(2, '0')} • ${_weekdayShort(day)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: typography.labelMedium.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          );
        }),
      ],
    );

    final bodyRow = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Coluna de horas
        Container(
          width: _timeColWidth,
          height: _hourHeight * 24,
          decoration: BoxDecoration(
            color: colors.background,
            border: Border(
              right: borders.sideSubtle(colors.borderDefault),
            ),
          ),
          child: Column(
            children: List.generate(24, (h) {
              return SizedBox(
                height: _hourHeight,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(
                      top: h == 0
                          ? BorderSide.none
                          : borders.sideSubtle(colors.borderSubtle),
                    ),
                  ),
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 6.0, top: 4.0),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          '${h.toString().padLeft(2, '0')}:00',
                          maxLines: 1,
                          softWrap: false,
                          style: typography.labelSmall.copyWith(
                            color: colors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
        // Colunas de dias
        ..._days.map((day) {
          final dayTasks = widget.tasks
              .where((t) => _segmentsForDay(t, day).isNotEmpty)
              .toList();
          final placements = _computeClaroPlacements(dayTasks, day);

          return Container(
            width: _dayWidth,
            height: _hourHeight * 24,
            color: colors.surface,
            child: Stack(
              children: [
                // Grade de horas
                Column(
                  children: List.generate(24, (h) {
                    return Container(
                      height: _hourHeight,
                      decoration: BoxDecoration(
                        border: Border(
                          top: h == 0
                              ? BorderSide.none
                              : borders.sideSubtle(colors.borderSubtle),
                          right: borders.sideSubtle(colors.borderDefault),
                        ),
                      ),
                    );
                  }),
                ),
                // Blocos das tarefas
                ...placements.map((placement) {
                  const horizontalInset = 6.0;
                  final usableWidth = _dayWidth - (horizontalInset * 2);
                  final double gap;
                  if (placement.laneCount <= 1) {
                    gap = 0.0;
                  } else if (placement.laneCount <= 3) {
                    gap = 4.0;
                  } else if (placement.laneCount <= 7) {
                    gap = 2.0;
                  } else if (placement.laneCount <= 16) {
                    gap = 1.0;
                  } else {
                    gap = 0.0;
                  }
                  final laneWidth = placement.laneCount <= 1
                      ? usableWidth
                      : (usableWidth - ((placement.laneCount - 1) * gap)) /
                          placement.laneCount;
                  final left = horizontalInset +
                      (placement.laneIndex * (laneWidth + gap));

                  return Positioned(
                    left: left,
                    width: laneWidth,
                    top: placement.top,
                    height: placement.height,
                    child: _TaskBlock(
                      task: placement.task,
                      segment: placement.segment,
                      isClaro: true,
                      laneIndex: placement.laneIndex,
                      laneCount: placement.laneCount,
                    ),
                  );
                }),
              ],
            ),
          );
        }),
      ],
    );

    return ColoredBox(
      color: colors.surface,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final needsVerticalScroll =
              constraints.hasBoundedHeight && constraints.maxHeight < totalHeight;

          final Widget content;
          if (!needsVerticalScroll) {
            content = SizedBox(
              width: totalWidth,
              height: totalHeight,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  headerRow,
                  bodyRow,
                ],
              ),
            );
          } else if (constraints.maxHeight > _headerHeight) {
            content = SizedBox(
              width: totalWidth,
              height: constraints.maxHeight,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  headerRow,
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _verticalScrollController,
                      child: bodyRow,
                    ),
                  ),
                ],
              ),
            );
          } else {
            content = SizedBox(
              width: totalWidth,
              height: constraints.maxHeight,
              child: SingleChildScrollView(
                controller: _verticalScrollController,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    headerRow,
                    bodyRow,
                  ],
                ),
              ),
            );
          }

          return Scrollbar(
            controller: _scrollController,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: _scrollController,
              scrollDirection: Axis.horizontal,
              child: content,
            ),
          );
        },
      ),
    );
  }

  Widget _buildLegacyView(BuildContext context) {
    return Scrollbar(
      controller: _scrollController,
      thumbVisibility: true,
      child: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        child: SingleChildScrollView(
          controller: _scrollController,
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Coluna de horas
              Column(
                children: [
                  const SizedBox(height: _headerHeight, width: _timeColWidth),
                  Container(
                    width: _timeColWidth,
                    height: _hourHeight * 24,
                    color: Colors.white,
                    child: Column(
                      children: List.generate(24, (h) {
                        return SizedBox(
                          height: _hourHeight,
                          child: Align(
                            alignment: Alignment.topRight,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 6.0, top: 2),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  '${h.toString().padLeft(2, '0')}:00',
                                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
            // Colunas de dias
            ..._days.map((day) {
              final dayTasks = widget.tasks.where((t) => _segmentsForDay(t, day).isNotEmpty).toList();
              return Column(
                children: [
                  Container(
                    width: _dayWidth,
                    height: _headerHeight,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.blue[50],
                      border: const Border(
                        right: BorderSide(color: Color(0xFFE0E0E0)),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${day.day.toString().padLeft(2, '0')}/${day.month.toString().padLeft(2, '0')} • ${_weekdayShort(day)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: _dayWidth,
                    height: _hourHeight * 24,
                    child: Stack(
                      children: [
                        // Grade de horas
                        Column(
                          children: List.generate(24, (h) {
                            return Container(
                              height: _hourHeight,
                              decoration: const BoxDecoration(
                                border: Border(
                                  top: BorderSide(color: Color(0xFFF0F0F0)),
                                  right: BorderSide(color: Color(0xFFE0E0E0)),
                                ),
                              ),
                            );
                          }),
                        ),
                        // Blocos das tarefas
                        ...dayTasks.expand((t) {
                          final segs = _segmentsForDay(t, day);
                          return segs.map((sg) {
                            final bounds = _computeSegmentVerticalBounds(sg, day);
                            return Positioned(
                              left: 6,
                              right: 6,
                              top: bounds.top,
                              height: bounds.height,
                              child: _TaskBlock(task: t, segment: sg),
                            );
                          });
                        }),
                      ],
                    ),
                  ),
                ],
              );
            }),
          ],
          ),
        ),
      ),
    );
  }
}

class _HourlyTaskPlacement {
  final Task task;
  final GanttSegment segment;
  final double top;
  final double height;
  final int laneIndex;
  final int laneCount;

  const _HourlyTaskPlacement({
    required this.task,
    required this.segment,
    required this.top,
    required this.height,
    required this.laneIndex,
    required this.laneCount,
  });

  double get bottom => top + height;
}

class _TaskBlock extends StatelessWidget {
  final Task task;
  final GanttSegment segment;
  final bool isClaro;
  final int laneIndex;
  final int laneCount;

  const _TaskBlock({
    required this.task,
    required this.segment,
    this.isClaro = false,
    this.laneIndex = 0,
    this.laneCount = 1,
  });

  @override
  Widget build(BuildContext context) {
    if (isClaro) {
      return _buildClaroBlock(context);
    }
    return _buildLegacyBlock(context);
  }

  Widget _buildClaroBlock(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final radius = context.tfRadius;
    final borders = context.tfBorders;
    final textScaler = MediaQuery.textScalerOf(context);

    final isAlternateLane = laneCount > 1 && laneIndex.isOdd;
    final accentColor = isAlternateLane ? colors.primaryHover : colors.primary;
    final bg = Color.alphaBlend(
      accentColor.withValues(alpha: isAlternateLane ? 0.16 : 0.10),
      colors.surface,
    );
    final borderColor =
        accentColor.withValues(alpha: isAlternateLane ? 0.55 : 0.42);
    final timeLabel = '${_fmt(segment.dataInicio)} - ${_fmt(segment.dataFim)}';
    final tooltipMessage = '${task.tarefa}\n$timeLabel';
    final semanticLabel = '${task.tarefa}, $timeLabel';
    final stripeWidth = laneCount >= 8 ? 2.0 : 3.0;

    final titleStyle = typography.labelMedium.copyWith(
      color: colors.textPrimary,
      fontWeight: FontWeight.w600,
      height: 1.2,
    );
    final timeStyle = typography.labelSmall.copyWith(
      color: colors.textSecondary,
      fontWeight: FontWeight.w500,
      height: 1.15,
    );

    final scaledSingleLineH = textScaler.scale(11.0) * 1.15;
    final minSingleLineH = scaledSingleLineH + 4.0;
    final scaledTitleLineH = textScaler.scale(12.0) * 1.2;
    final scaledTimeLineH = textScaler.scale(11.0) * 1.15;
    final minTwoLineH = scaledTitleLineH + 2.0 + scaledTimeLineH + 8.0;
    final minInlineTimeW = (textScaler.scale(10.0) * 13.0) + 48.0;

    return Tooltip(
      message: tooltipMessage,
      triggerMode: TooltipTriggerMode.tap,
      excludeFromSemantics: true,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(radius.xs),
          border: borders.allSubtle(borderColor),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: stripeWidth,
              child: ColoredBox(color: accentColor),
            ),
            Padding(
              padding: EdgeInsets.only(left: stripeWidth),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final maxH = constraints.maxHeight;
                  final maxW = constraints.maxWidth;
                  final isCompactMarker =
                      maxH < minSingleLineH || maxW < 36.0;

                  if (isCompactMarker) {
                    final Widget marker;
                    if (maxW >= 36.0) {
                      marker = Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6.0),
                          child: Container(
                            width: math.min(maxW - 12.0, 28.0),
                            height: 3.0,
                            decoration: BoxDecoration(
                              color: accentColor.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(radius.full),
                            ),
                          ),
                        ),
                      );
                    } else {
                      final dotWidth =
                          math.min(maxW - 4.0, 4.0).clamp(2.0, 4.0);
                      final dotHeight =
                          math.min(maxH - 4.0, 4.0).clamp(2.0, 4.0);
                      marker = Center(
                        child: Container(
                          width: dotWidth,
                          height: dotHeight,
                          decoration: BoxDecoration(
                            color: accentColor.withValues(alpha: 0.78),
                            shape: BoxShape.circle,
                          ),
                        ),
                      );
                    }

                    return Semantics(
                      container: true,
                      label: semanticLabel,
                      child: SizedBox.expand(
                        child: ColoredBox(
                          color: Colors.transparent,
                          child: marker,
                        ),
                      ),
                    );
                  }

                  final horizontalPad = maxW < 90 ? 4.0 : 8.0;

                  if (maxH < minTwoLineH) {
                    final showInlineTime = maxW >= minInlineTimeW;
                    return ClipRect(
                      child: ColoredBox(
                        color: Colors.transparent,
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontalPad,
                            vertical: 2.0,
                          ),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: showInlineTime
                                ? Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          task.tarefa,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: titleStyle.copyWith(
                                            fontSize: 11,
                                            height: 1.1,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        timeLabel,
                                        maxLines: 1,
                                        softWrap: false,
                                        style: timeStyle.copyWith(
                                          fontSize: 10,
                                          height: 1.1,
                                        ),
                                      ),
                                    ],
                                  )
                                : Text(
                                    task.tarefa,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: titleStyle.copyWith(
                                      fontSize: 11,
                                      height: 1.1,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    );
                  }

                  final hasExtraHeight =
                      maxH >= (minTwoLineH + scaledTitleLineH + 5.0);
                  final verticalPad = hasExtraHeight ? 6.0 : 4.0;
                  final gap = hasExtraHeight ? 3.0 : 2.0;
                  final availableTitleH =
                      maxH - (verticalPad * 2) - gap - scaledTimeLineH;
                  final titleMaxLines =
                      (availableTitleH / scaledTitleLineH).floor().clamp(1, 3);

                  return ClipRect(
                    child: ColoredBox(
                      color: Colors.transparent,
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: horizontalPad,
                          vertical: verticalPad,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                task.tarefa,
                                maxLines: titleMaxLines,
                                overflow: TextOverflow.ellipsis,
                                style: titleStyle,
                              ),
                            ),
                            SizedBox(height: gap),
                            Text(
                              timeLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: timeStyle,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegacyBlock(BuildContext context) {
    final bg = Colors.deepPurple.withAlpha(38);
    final border = Colors.deepPurple.withAlpha(115);
    return Material(
      elevation: 0,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: border, width: 1),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final showTime = constraints.maxHeight >= 36;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Flexible(
                  child: Text(
                    task.tarefa,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
                if (showTime) ...[
                  const SizedBox(height: 2),
                  Flexible(
                    child: Text(
                      '${_fmt(segment.dataInicio)} - ${_fmt(segment.dataFim)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: Colors.black54),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  String _fmt(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}
