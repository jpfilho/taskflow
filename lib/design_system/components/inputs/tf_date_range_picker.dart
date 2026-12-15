import 'package:flutter/material.dart';
import '../../foundations/tf_colors.dart';
import '../../theme/taskflow_theme_extension.dart';

/// Modal seletor de período de datas padronizado para o TaskFlow Design System.
/// Renderiza o DateRangePicker em uma janela modal compacta, centralizada
/// e com proporções elegantes tanto para Web/Desktop quanto para Mobile.
Future<DateTimeRange?> showTFDateRangePicker({
  required BuildContext context,
  DateTimeRange? initialDateRange,
  DateTime? firstDate,
  DateTime? lastDate,
  DateTime? currentDate,
  String? helpText,
  String? cancelText,
  String? confirmText,
  String? saveText,
  Locale? locale,
}) {
  return showDateRangePicker(
    context: context,
    initialDateRange: initialDateRange,
    firstDate: firstDate ?? DateTime(2020),
    lastDate: lastDate ?? DateTime(2030),
    currentDate: currentDate,
    helpText: helpText ?? 'Selecione o período',
    cancelText: cancelText ?? 'Cancelar',
    confirmText: confirmText ?? saveText ?? 'Confirmar',
    saveText: saveText ?? 'Salvar',
    locale: locale ?? const Locale('pt', 'BR'),
    builder: (context, child) {
      final media = MediaQuery.of(context);
      final isSmallScreen = media.size.width < 600;

      if (isSmallScreen) {
        return child!;
      }

      return Center(
        child: Container(
          constraints: const BoxConstraints(
            maxWidth: 460,
            maxHeight: 580,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 24,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: child,
          ),
        ),
      );
    },
  );
}

/// Modal seletor de múltiplos períodos de datas.
/// Permite selecionar um período, clicar em "+ Adicionar período" para
/// continuar marcando outros períodos sem fechar o calendário, e salvar todos juntos.
Future<List<DateTimeRange>?> showTFMultiDateRangePicker({
  required BuildContext context,
  DateTimeRange? initialDateRange,
  DateTime? firstDate,
  DateTime? lastDate,
  String? helpText,
}) {
  return showDialog<List<DateTimeRange>>(
    context: context,
    builder: (dialogContext) => _TFMultiDateRangePickerDialog(
      initialDateRange: initialDateRange,
      firstDate: firstDate ?? DateTime(2020),
      lastDate: lastDate ?? DateTime(2030),
      helpText: helpText ?? 'Selecione os períodos',
    ),
  );
}

class _TFMultiDateRangePickerDialog extends StatefulWidget {
  final DateTimeRange? initialDateRange;
  final DateTime firstDate;
  final DateTime lastDate;
  final String helpText;

  const _TFMultiDateRangePickerDialog({
    this.initialDateRange,
    required this.firstDate,
    required this.lastDate,
    required this.helpText,
  });

  @override
  State<_TFMultiDateRangePickerDialog> createState() =>
      _TFMultiDateRangePickerDialogState();
}

class _TFMultiDateRangePickerDialogState
    extends State<_TFMultiDateRangePickerDialog> {
  static const List<String> _mesesCompletos = [
    'janeiro',
    'fevereiro',
    'março',
    'abril',
    'maio',
    'junho',
    'julho',
    'agosto',
    'setembro',
    'outubro',
    'novembro',
    'dezembro',
  ];

  static const List<String> _mesesCurtos = [
    'jan.',
    'fev.',
    'mar.',
    'abr.',
    'mai.',
    'jun.',
    'jul.',
    'ago.',
    'set.',
    'out.',
    'nov.',
    'dez.',
  ];

  late DateTime _displayedMonth;
  DateTime? _draftStart;
  DateTime? _draftEnd;
  final List<DateTimeRange> _addedRanges = [];
  final ScrollController _scrollController = ScrollController();
  late final FocusTraversalPolicy _focusTraversalPolicy =
      ReadingOrderTraversalPolicy(
    requestFocusCallback: _requestFocusAndEnsureVisible,
  );

  @override
  void initState() {
    super.initState();
    final initial = widget.initialDateRange;
    if (initial != null) {
      _draftStart = _dateOnly(initial.start);
      _draftEnd = _dateOnly(initial.end);
      _displayedMonth = DateTime(initial.start.year, initial.start.month);
    } else {
      final now = DateTime.now();
      _displayedMonth = DateTime(now.year, now.month);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _requestFocusAndEnsureVisible(
    FocusNode node, {
    ScrollPositionAlignmentPolicy? alignmentPolicy,
    double? alignment,
    Duration? duration,
    Curve? curve,
  }) {
    node.requestFocus();
    final nodeContext = node.context;
    if (nodeContext == null || !nodeContext.mounted) return;
    if (nodeContext.findRenderObject() == null) return;
    if (Scrollable.maybeOf(nodeContext) == null) return;
    Scrollable.ensureVisible(
      nodeContext,
      alignment: 0.5,
      duration: duration ?? Duration.zero,
      curve: curve ?? Curves.ease,
      alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
    );
  }

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _isInRange(DateTime day, DateTime start, DateTime end) {
    final d = _dateOnly(day);
    final s = _dateOnly(start);
    final e = _dateOnly(end);
    return !d.isBefore(s) && !d.isAfter(e);
  }

  void _onDayTap(DateTime day) {
    final picked = _dateOnly(day);
    setState(() {
      if (_draftStart == null || _draftEnd != null) {
        _draftStart = picked;
        _draftEnd = null;
      } else {
        if (picked.isBefore(_draftStart!)) {
          _draftEnd = _draftStart;
          _draftStart = picked;
        } else {
          _draftEnd = picked;
        }
      }
    });
  }

  DateTimeRange? get _currentDraftRange {
    if (_draftStart == null) return null;
    return DateTimeRange(
      start: _draftStart!,
      end: _draftEnd ?? _draftStart!,
    );
  }

  void _addCurrentDraftAndContinue() {
    final draft = _currentDraftRange;
    if (draft == null) return;
    setState(() {
      final alreadyExists = _addedRanges.any(
        (r) => _isSameDay(r.start, draft.start) && _isSameDay(r.end, draft.end),
      );
      if (!alreadyExists) {
        _addedRanges.add(draft);
      }
      _draftStart = null;
      _draftEnd = null;
    });
  }

  void _saveAndClose() {
    final result = List<DateTimeRange>.from(_addedRanges);
    final draft = _currentDraftRange;
    if (draft != null) {
      final alreadyExists = result.any(
        (r) => _isSameDay(r.start, draft.start) && _isSameDay(r.end, draft.end),
      );
      if (!alreadyExists) {
        result.add(draft);
      }
    }
    if (result.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pop(result);
  }

  void _changeMonth(int delta) {
    final next = DateTime(_displayedMonth.year, _displayedMonth.month + delta);
    final minMonth = DateTime(widget.firstDate.year, widget.firstDate.month);
    final maxMonth = DateTime(widget.lastDate.year, widget.lastDate.month);
    if (next.isBefore(minMonth) || next.isAfter(maxMonth)) return;
    setState(() => _displayedMonth = next);
  }

  String _formatShortRange(DateTimeRange range) {
    final s = range.start;
    final e = range.end;
    if (_isSameDay(s, e)) {
      return '${s.day}/${s.month}/${s.year}';
    }
    if (s.year == e.year) {
      return '${s.day}/${s.month} - ${e.day}/${e.month}/${e.year}';
    }
    return '${s.day}/${s.month}/${s.year} - ${e.day}/${e.month}/${e.year}';
  }

  String _formatHeaderSelection() {
    final draft = _currentDraftRange;
    if (draft == null) {
      return _addedRanges.isEmpty
          ? 'Clique na data inicial e final'
          : '${_addedRanges.length} período(s) adicionado(s)';
    }
    final s = draft.start;
    final e = draft.end;
    return '${s.day} de ${_mesesCurtos[s.month - 1]} – ${e.day} de ${_mesesCurtos[e.month - 1]}';
  }

  String _formatFullMonthLabel() =>
      '${_mesesCompletos[_displayedMonth.month - 1]} de ${_displayedMonth.year}';

  String _formatCompactMonthLabel() =>
      '${_mesesCurtos[_displayedMonth.month - 1]} ${_displayedMonth.year}';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tfColors = theme.extension<TaskFlowThemeExtension>()?.colors ??
        (theme.brightness == Brightness.dark
            ? TFSemanticColors.dark()
            : TFSemanticColors.light());
    final primaryColor = tfColors.primary;
    final headerColor = TFPrimitiveColors.navy800;
    final headerForeground = tfColors.primaryForeground;
    final isDark = theme.brightness == Brightness.dark;
    final dividerColor =
        isDark ? tfColors.borderDefault : tfColors.borderSubtle;
    final today = _dateOnly(DateTime.now());

    final mediaSize = MediaQuery.sizeOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final isCompactWidth = mediaSize.width < 360;
    final isCompactHeight = mediaSize.height < 700;
    final horizontalPadding = isCompactWidth ? 12.0 : 16.0;
    final cellHeight = textScale > 1.3 ? 44.0 : 40.0;
    final circleSize = isCompactWidth
        ? 36.0
        : (textScale > 1.3 ? 38.0 : 34.0);

    final firstDayOfMonth =
        DateTime(_displayedMonth.year, _displayedMonth.month, 1);
    final daysInMonth =
        DateTime(_displayedMonth.year, _displayedMonth.month + 1, 0).day;
    // Sunday = 0, Monday = 1, ..., Saturday = 6
    final leadingEmptyCells = firstDayOfMonth.weekday % 7;
    final totalCells = leadingEmptyCells + daysInMonth;
    final rowCount = (totalCells / 7).ceil();

    final totalCountToSave = _addedRanges.length +
        (_currentDraftRange != null &&
                !_addedRanges.any(
                  (r) =>
                      _isSameDay(r.start, _currentDraftRange!.start) &&
                      _isSameDay(r.end, _currentDraftRange!.end),
                )
            ? 1
            : 0);

    return Dialog(
      backgroundColor: tfColors.surfaceElevated,
      surfaceTintColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: isCompactWidth ? 8 : 16,
        vertical: isCompactHeight ? 12 : 24,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 680),
        child: FocusTraversalGroup(
          policy: _focusTraversalPolicy,
          child: FocusScope(
            autofocus: true,
            child: Scrollbar(
              controller: _scrollController,
              child: SingleChildScrollView(
                controller: _scrollController,
                child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Cabeçalho
                Container(
                  color: headerColor,
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    10,
                    horizontalPadding,
                    14,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            IconButton(
                              icon: Icon(Icons.close, color: headerForeground),
                              onPressed: () => Navigator.of(context).pop(),
                              tooltip: 'Fechar',
                              visualDensity: isCompactWidth
                                  ? VisualDensity.compact
                                  : VisualDensity.standard,
                            ),
                            TextButton(
                              onPressed:
                                  totalCountToSave > 0 ? _saveAndClose : null,
                              style: TextButton.styleFrom(
                                foregroundColor: headerForeground,
                                disabledForegroundColor:
                                    headerForeground.withValues(alpha: 0.54),
                              ),
                              child: Text(
                                totalCountToSave > 1
                                    ? 'Salvar ($totalCountToSave)'
                                    : 'Salvar',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          widget.helpText,
                          style: TextStyle(
                            color: headerForeground.withValues(alpha: 0.80),
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          _formatHeaderSelection(),
                          style: TextStyle(
                            color: headerForeground,
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Navegação de mês + dias da semana
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    12,
                    horizontalPadding,
                    4,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final monthStyle = TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: tfColors.textPrimary,
                            );
                            final fullLabel = _formatFullMonthLabel();
                            final compactLabel = _formatCompactMonthLabel();
                            final textPainter = TextPainter(
                              text: TextSpan(
                                text: fullLabel,
                                style: monthStyle,
                              ),
                              maxLines: 1,
                              textDirection: Directionality.of(context),
                              textScaler: MediaQuery.textScalerOf(context),
                            )..layout();
                            final fitsFullLabel =
                                textPainter.width <= constraints.maxWidth;
                            textPainter.dispose();

                            return Semantics(
                              label: fullLabel,
                              excludeSemantics: true,
                              child: Text(
                                fitsFullLabel ? fullLabel : compactLabel,
                                style: monthStyle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        icon: Icon(
                          Icons.chevron_left,
                          color: tfColors.textPrimary,
                        ),
                        onPressed: () => _changeMonth(-1),
                        tooltip: 'Mês anterior',
                        visualDensity: isCompactWidth
                            ? VisualDensity.compact
                            : VisualDensity.standard,
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.chevron_right,
                          color: tfColors.textPrimary,
                        ),
                        onPressed: () => _changeMonth(1),
                        tooltip: 'Próximo mês',
                        visualDensity: isCompactWidth
                            ? VisualDensity.compact
                            : VisualDensity.standard,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPadding,
                    vertical: 4,
                  ),
                  child: Row(
                    children: const ['D', 'S', 'T', 'Q', 'Q', 'S', 'S']
                        .map(
                          (weekday) => Expanded(
                            child: Center(
                              child: Text(
                                weekday,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                  color: tfColors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),

                // Grade do calendário
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                  child: Column(
                    children: List.generate(rowCount, (row) {
                      return Row(
                        children: List.generate(7, (col) {
                          final cellIndex = row * 7 + col;
                          final dayNumber = cellIndex - leadingEmptyCells + 1;
                          if (dayNumber < 1 || dayNumber > daysInMonth) {
                            return Expanded(child: SizedBox(height: cellHeight));
                          }
                          final dayDate = DateTime(
                            _displayedMonth.year,
                            _displayedMonth.month,
                            dayNumber,
                          );
                          final isDisabled =
                              dayDate.isBefore(_dateOnly(widget.firstDate)) ||
                              dayDate.isAfter(_dateOnly(widget.lastDate));

                          final isDraftStart = _draftStart != null &&
                              _isSameDay(dayDate, _draftStart!);
                          final isDraftEnd = _draftEnd != null &&
                              _isSameDay(dayDate, _draftEnd!);
                          final isSelectedEdge = isDraftStart || isDraftEnd;
                          final isInDraft = _draftStart != null &&
                              _draftEnd != null &&
                              _isInRange(dayDate, _draftStart!, _draftEnd!);
                          final isInAdded = _addedRanges.any(
                            (r) => _isInRange(dayDate, r.start, r.end),
                          );
                          final isToday = _isSameDay(dayDate, today);

                          Color? rangeBg;
                          if (isInDraft && !isSelectedEdge) {
                            rangeBg = tfColors.selected;
                          } else if (isInAdded && !isSelectedEdge) {
                            rangeBg = tfColors.successBackground;
                          }

                          return Expanded(
                            child: InkWell(
                              onTap:
                                  isDisabled ? null : () => _onDayTap(dayDate),
                              borderRadius: BorderRadius.circular(20),
                              focusColor: tfColors.focus,
                              hoverColor: tfColors.hover,
                              child: Ink(
                                height: cellHeight,
                                decoration: BoxDecoration(
                                  color: rangeBg,
                                  borderRadius: isSelectedEdge
                                      ? BorderRadius.circular(20)
                                      : null,
                                ),
                                child: Center(
                                  child: Container(
                                    width: circleSize,
                                    height: circleSize,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color:
                                          isSelectedEdge ? primaryColor : null,
                                      border: (isToday && !isSelectedEdge)
                                          ? Border.all(
                                              color: primaryColor,
                                              width: 1.5,
                                            )
                                          : (isInAdded && !isSelectedEdge)
                                              ? Border.all(
                                                  color: tfColors.success,
                                                  width: 1.2,
                                                )
                                              : null,
                                    ),
                                    child: Center(
                                      child: Padding(
                                        padding: const EdgeInsets.all(2),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            '$dayNumber',
                                            maxLines: 1,
                                            softWrap: false,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight:
                                                  (isSelectedEdge || isInAdded)
                                                      ? FontWeight.w600
                                                      : FontWeight.normal,
                                              color: isDisabled
                                                  ? tfColors.textDisabled
                                                  : isSelectedEdge
                                                      ? tfColors
                                                          .primaryForeground
                                                      : tfColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      );
                    }),
                  ),
                ),

                Divider(height: 16, color: dividerColor),

                // Botão "+ Adicionar período" + lista de períodos já adicionados
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _currentDraftRange != null
                            ? _addCurrentDraftAndContinue
                            : null,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: primaryColor,
                          disabledForegroundColor: tfColors.textDisabled,
                          side: BorderSide(
                            color: _currentDraftRange != null
                                ? primaryColor
                                : tfColors.borderDefault,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          minimumSize: const Size(0, 44),
                        ),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text(
                          'Adicionar período e marcar outro',
                          textAlign: TextAlign.center,
                        ),
                      ),
                      if (_addedRanges.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: List.generate(_addedRanges.length, (i) {
                            final range = _addedRanges[i];
                            final rangeLabel = _formatShortRange(range);
                            return Container(
                              decoration: BoxDecoration(
                                color: tfColors.successBackground,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: tfColors.success.withValues(
                                    alpha: 0.45,
                                  ),
                                ),
                              ),
                              padding: const EdgeInsets.fromLTRB(10, 2, 2, 2),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      rangeLabel,
                                      softWrap: true,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: tfColors.textPrimary,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      Icons.close,
                                      size: 16,
                                      color: tfColors.textSecondary,
                                    ),
                                    tooltip: 'Remover período $rangeLabel',
                                    onPressed: () {
                                      setState(() => _addedRanges.removeAt(i));
                                    },
                                    style: IconButton.styleFrom(
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      minimumSize: const Size(32, 32),
                                      padding: const EdgeInsets.all(4),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ),
                      ],
                    ],
                  ),
                ),

                // Rodapé Cancelar / Salvar
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    8,
                    horizontalPadding,
                    12,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: TextButton.styleFrom(
                            foregroundColor: tfColors.textSecondary,
                          ),
                          child: const Text('Cancelar'),
                        ),
                        ElevatedButton(
                          onPressed:
                              totalCountToSave > 0 ? _saveAndClose : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: headerColor,
                            foregroundColor: headerForeground,
                            disabledBackgroundColor: tfColors.disabled,
                            disabledForegroundColor: tfColors.textDisabled,
                          ),
                          child: Text(
                            totalCountToSave > 1
                                ? 'Salvar ($totalCountToSave)'
                                : 'Salvar',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
