import 'package:flutter/material.dart';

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;
    final headerColor = const Color(0xFF1E3A5F);
    final today = _dateOnly(DateTime.now());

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
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 680),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Cabeçalho
            Container(
              color: headerColor,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => Navigator.of(context).pop(),
                        tooltip: 'Fechar',
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: totalCountToSave > 0 ? _saveAndClose : null,
                        child: Text(
                          totalCountToSave > 1
                              ? 'Salvar ($totalCountToSave)'
                              : 'Salvar',
                          style: TextStyle(
                            color: totalCountToSave > 0
                                ? Colors.white
                                : Colors.white54,
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      widget.helpText,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      _formatHeaderSelection(),
                      style: const TextStyle(
                        color: Colors.white,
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
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: [
                  Text(
                    '${_mesesCompletos[_displayedMonth.month - 1]} de ${_displayedMonth.year}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => _changeMonth(-1),
                    tooltip: 'Mês anterior',
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () => _changeMonth(1),
                    tooltip: 'Próximo mês',
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  Expanded(child: Center(child: Text('D', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.black54)))),
                  Expanded(child: Center(child: Text('S', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.black54)))),
                  Expanded(child: Center(child: Text('T', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.black54)))),
                  Expanded(child: Center(child: Text('Q', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.black54)))),
                  Expanded(child: Center(child: Text('Q', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.black54)))),
                  Expanded(child: Center(child: Text('S', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.black54)))),
                  Expanded(child: Center(child: Text('S', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.black54)))),
                ],
              ),
            ),

            // Grade do calendário
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: List.generate(rowCount, (row) {
                  return Row(
                    children: List.generate(7, (col) {
                      final cellIndex = row * 7 + col;
                      final dayNumber = cellIndex - leadingEmptyCells + 1;
                      if (dayNumber < 1 || dayNumber > daysInMonth) {
                        return const Expanded(child: SizedBox(height: 40));
                      }
                      final dayDate = DateTime(
                        _displayedMonth.year,
                        _displayedMonth.month,
                        dayNumber,
                      );
                      final isDisabled =
                          dayDate.isBefore(_dateOnly(widget.firstDate)) ||
                          dayDate.isAfter(_dateOnly(widget.lastDate));

                      final isDraftStart =
                          _draftStart != null && _isSameDay(dayDate, _draftStart!);
                      final isDraftEnd =
                          _draftEnd != null && _isSameDay(dayDate, _draftEnd!);
                      final isInDraft = _draftStart != null &&
                          _draftEnd != null &&
                          _isInRange(dayDate, _draftStart!, _draftEnd!);
                      final isInAdded = _addedRanges.any(
                        (r) => _isInRange(dayDate, r.start, r.end),
                      );
                      final isToday = _isSameDay(dayDate, today);

                      Color? rangeBg;
                      if (isInDraft && !isDraftStart && !isDraftEnd) {
                        rangeBg = primaryColor.withValues(alpha: 0.14);
                      } else if (isInAdded) {
                        rangeBg = Colors.teal.withValues(alpha: 0.14);
                      }

                      return Expanded(
                        child: InkWell(
                          onTap: isDisabled ? null : () => _onDayTap(dayDate),
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            height: 40,
                            decoration: BoxDecoration(
                              color: rangeBg,
                              borderRadius: (isDraftStart || isDraftEnd)
                                  ? BorderRadius.circular(20)
                                  : null,
                            ),
                            child: Center(
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: (isDraftStart || isDraftEnd)
                                      ? primaryColor
                                      : null,
                                  border: (isToday && !isDraftStart && !isDraftEnd)
                                      ? Border.all(color: primaryColor, width: 1.2)
                                      : (isInAdded && !isDraftStart && !isDraftEnd)
                                          ? Border.all(
                                              color: Colors.teal.shade400,
                                              width: 1,
                                            )
                                          : null,
                                ),
                                child: Center(
                                  child: Text(
                                    '$dayNumber',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: (isDraftStart ||
                                              isDraftEnd ||
                                              isInAdded)
                                          ? FontWeight.w600
                                          : FontWeight.normal,
                                      color: isDisabled
                                          ? Colors.grey.shade400
                                          : (isDraftStart || isDraftEnd)
                                              ? Colors.white
                                              : isInAdded
                                                  ? Colors.teal.shade800
                                                  : Colors.black87,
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

            const Divider(height: 16),

            // Botão "+ Adicionar período" + lista de períodos já adicionados
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    onPressed: _currentDraftRange != null
                        ? _addCurrentDraftAndContinue
                        : null,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Adicionar período e marcar outro'),
                  ),
                  if (_addedRanges.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 88),
                      child: SingleChildScrollView(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: List.generate(_addedRanges.length, (i) {
                            final range = _addedRanges[i];
                            return Chip(
                              label: Text(
                                _formatShortRange(range),
                                style: const TextStyle(fontSize: 12),
                              ),
                              backgroundColor:
                                  Colors.teal.withValues(alpha: 0.12),
                              deleteIcon: const Icon(Icons.close, size: 16),
                              onDeleted: () {
                                setState(() => _addedRanges.removeAt(i));
                              },
                              visualDensity: VisualDensity.compact,
                            );
                          }),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Rodapé Cancelar / Salvar
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: totalCountToSave > 0 ? _saveAndClose : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: headerColor,
                      foregroundColor: Colors.white,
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
          ],
        ),
      ),
    );
  }
}
