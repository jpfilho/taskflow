import 'package:flutter/material.dart';
import '../../foundations/tf_colors.dart';
import '../../theme/taskflow_theme_extension.dart';

/// Seletor de período do header com três modos (abre por padrão em **Dias**):
/// - **Dias**: calendário embutido para escolher data inicial e final.
/// - **Meses**: escolhe um mês ou um intervalo de meses (pode cruzar anos).
/// - **Anos**: escolhe um ano ou um intervalo de anos.
///
/// Retorna um [DateTimeRange] com início no 1º dia e fim no último dia do
/// período escolhido (horário 00:00, mesmo padrão do calendário de dias).
Future<DateTimeRange?> showTFPeriodoPicker({
  required BuildContext context,
  required DateTimeRange initialDateRange,
  DateTime? firstDate,
  DateTime? lastDate,
  DateTime Function()? clock,
}) {
  return showDialog<DateTimeRange>(
    context: context,
    builder: (_) => _TFPeriodoPickerDialog(
      initialDateRange: initialDateRange,
      firstDate: firstDate ?? DateTime(2020),
      lastDate: lastDate ?? DateTime(2030),
      clock: clock,
    ),
  );
}

/// Seletor de múltiplos períodos para os formulários (Criar/Editar > Datas),
/// reutilizando o mesmo seletor de **Dias**, **Meses** e **Anos** da HeaderBar.
Future<List<DateTimeRange>?> showTFMultiPeriodoPicker({
  required BuildContext context,
  DateTimeRange? initialDateRange,
  DateTime? firstDate,
  DateTime? lastDate,
  String? helpText,
  DateTime Function()? clock,
}) {
  return showDialog<List<DateTimeRange>>(
    context: context,
    builder: (_) => _TFPeriodoPickerDialog(
      initialDateRange: initialDateRange,
      firstDate: firstDate ?? DateTime(2020),
      lastDate: lastDate ?? DateTime(2030),
      helpText: helpText ?? 'Selecione os períodos',
      allowMultiple: true,
      clock: clock,
    ),
  );
}

/// Seletor de data única para campos de data isolada nos formulários
/// (ex.: Data de Ida / Data de Volta), reutilizando **Dias**, **Meses** e **Anos**.
Future<DateTime?> showTFDataUnicaPicker({
  required BuildContext context,
  required DateTime initialDate,
  DateTime? firstDate,
  DateTime? lastDate,
  String? helpText,
  DateTime Function()? clock,
}) async {
  final day = DateTime(initialDate.year, initialDate.month, initialDate.day);
  final range = await showDialog<DateTimeRange>(
    context: context,
    builder: (_) => _TFPeriodoPickerDialog(
      initialDateRange: DateTimeRange(start: day, end: day),
      firstDate: firstDate ?? DateTime(2020),
      lastDate: lastDate ?? DateTime(2030),
      helpText: helpText ?? 'Selecione a data',
      singleDateMode: true,
      clock: clock,
    ),
  );
  return range?.start;
}

enum _ModoPeriodo { meses, anos, dias }

class _TFPeriodoPickerDialog extends StatefulWidget {
  final DateTimeRange? initialDateRange;
  final DateTime firstDate;
  final DateTime lastDate;
  final String helpText;
  final bool allowMultiple;
  final bool singleDateMode;
  final DateTime Function()? clock;

  const _TFPeriodoPickerDialog({
    this.initialDateRange,
    required this.firstDate,
    required this.lastDate,
    this.helpText = 'Selecione o período',
    this.allowMultiple = false,
    this.singleDateMode = false,
    this.clock,
  });

  @override
  State<_TFPeriodoPickerDialog> createState() => _TFPeriodoPickerDialogState();
}

class _TFPeriodoPickerDialogState extends State<_TFPeriodoPickerDialog> {
  static const _headerColor = TFPrimitiveColors.navy800;
  static const _mesesCurtos = [
    'Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun',
    'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez',
  ];
  static const _mesesCurtosLower = [
    'jan.', 'fev.', 'mar.', 'abr.', 'mai.', 'jun.',
    'jul.', 'ago.', 'set.', 'out.', 'nov.', 'dez.',
  ];
  static const _mesesCompletos = [
    'janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho',
    'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro',
  ];

  late _ModoPeriodo _modo;

  // Dias (calendário embutido)
  late DateTime _mesDiasExibido;
  DateTime? _diaInicio;
  DateTime? _diaFim;

  // Meses: representados como DateTime(ano, mes) (dia 1)
  late int _anoExibido;
  DateTime? _mesInicio;
  DateTime? _mesFim;

  // Anos
  int? _anoInicio;
  int? _anoFim;

  // Múltiplos períodos (habilitado apenas quando allowMultiple == true)
  final List<DateTimeRange> _addedRanges = [];
  final ScrollController _scrollController = ScrollController();
  late final FocusTraversalPolicy _focusTraversalPolicy =
      ReadingOrderTraversalPolicy(
    requestFocusCallback: _requestFocusAndEnsureVisible,
  );

  bool get _isFormMode => widget.allowMultiple || widget.singleDateMode;
  DateTime get _minData => _dateOnly(widget.firstDate);
  DateTime get _maxData => _dateOnly(widget.lastDate);
  DateTime get _agora => widget.clock?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _modo = _ModoPeriodo.dias;
    final initial = widget.initialDateRange;
    if (initial != null) {
      final ini = _dateOnly(initial.start);
      final fim = widget.singleDateMode ? ini : _dateOnly(initial.end);
      _anoExibido = ini.year;
      _diaInicio = ini;
      _diaFim = fim;
      _mesDiasExibido = DateTime(ini.year, ini.month);

      if (!widget.singleDateMode) {
        final comecaNoDia1 = ini.day == 1;
        final terminaNoFimDoMes =
            fim.day == DateTime(fim.year, fim.month + 1, 0).day;
        final anoCheio =
            comecaNoDia1 && ini.month == 1 && fim.month == 12 && fim.day == 31;

        if (anoCheio) {
          _anoInicio = ini.year;
          _anoFim = fim.year;
        }
        if (comecaNoDia1 && terminaNoFimDoMes) {
          _mesInicio = DateTime(ini.year, ini.month);
          _mesFim = DateTime(fim.year, fim.month);
        }
      }
    } else {
      final base = _clampDate(_dateOnly(_agora));
      _anoExibido = base.year;
      _mesDiasExibido = DateTime(base.year, base.month);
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

  DateTime _clampDate(DateTime d) {
    if (d.isBefore(_minData)) return _minData;
    if (d.isAfter(_maxData)) return _maxData;
    return d;
  }

  DateTime _clampMonth(DateTime m) {
    final minM = DateTime(_minData.year, _minData.month);
    final maxM = DateTime(_maxData.year, _maxData.month);
    if (m.isBefore(minM)) return minM;
    if (m.isAfter(maxM)) return maxM;
    return m;
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _isInRange(DateTime day, DateTime start, DateTime end) {
    final d = _dateOnly(day);
    final s = _dateOnly(start);
    final e = _dateOnly(end);
    return !d.isBefore(s) && !d.isAfter(e);
  }

  void _trocarModo(_ModoPeriodo novoModo) {
    setState(() {
      _modo = novoModo;
      if (novoModo == _ModoPeriodo.meses) {
        _anoExibido = _mesDiasExibido.year;
      } else if (novoModo == _ModoPeriodo.dias) {
        _mesDiasExibido = _clampMonth(DateTime(_anoExibido, _mesDiasExibido.month));
      }
    });
  }

  // ───────────────────────── Regras de seleção ─────────────────────────

  void _tocarDia(DateTime dia) {
    final picked = _dateOnly(dia);
    setState(() {
      if (widget.singleDateMode) {
        _diaInicio = picked;
        _diaFim = picked;
      } else if (_diaInicio == null || _diaFim != null) {
        _diaInicio = picked;
        _diaFim = null;
      } else if (picked.isBefore(_diaInicio!)) {
        _diaFim = _diaInicio;
        _diaInicio = picked;
      } else {
        _diaFim = picked;
      }
    });
  }

  void _tocarMes(DateTime mes) {
    if (_mesDesabilitado(mes)) return;
    setState(() {
      _mesDiasExibido = mes;
      _anoExibido = mes.year;
      if (widget.singleDateMode) {
        _modo = _ModoPeriodo.dias;
        return;
      }
      if (_mesInicio == null || _mesFim != null) {
        _mesInicio = mes;
        _mesFim = null;
      } else if (mes.isBefore(_mesInicio!)) {
        _mesFim = _mesInicio;
        _mesInicio = mes;
      } else {
        _mesFim = mes;
      }
      if (widget.allowMultiple) {
        final fim = _mesFim ?? _mesInicio!;
        _diaInicio = _clampDate(DateTime(_mesInicio!.year, _mesInicio!.month, 1));
        _diaFim = _clampDate(DateTime(fim.year, fim.month + 1, 0));
      }
    });
  }

  void _tocarAno(int ano) {
    if (ano < _minData.year || ano > _maxData.year) return;
    setState(() {
      _anoExibido = ano;
      _mesDiasExibido = _clampMonth(DateTime(ano, _mesDiasExibido.month));
      if (widget.singleDateMode) {
        _modo = _ModoPeriodo.meses;
        return;
      }
      if (_anoInicio == null || _anoFim != null) {
        _anoInicio = ano;
        _anoFim = null;
      } else if (ano < _anoInicio!) {
        _anoFim = _anoInicio;
        _anoInicio = ano;
      } else {
        _anoFim = ano;
      }
      if (widget.allowMultiple) {
        final fim = _anoFim ?? _anoInicio!;
        _diaInicio = _clampDate(DateTime(_anoInicio!, 1, 1));
        _diaFim = _clampDate(DateTime(fim, 12, 31));
      }
    });
  }

  DateTimeRange? get _resultado {
    switch (_modo) {
      case _ModoPeriodo.meses:
        if (widget.singleDateMode) {
          return _diaInicio == null
              ? null
              : DateTimeRange(start: _diaInicio!, end: _diaInicio!);
        }
        if (_mesInicio == null) {
          return widget.allowMultiple && _diaInicio != null
              ? DateTimeRange(start: _diaInicio!, end: _diaFim ?? _diaInicio!)
              : null;
        }
        final fim = _mesFim ?? _mesInicio!;
        final iniDate = DateTime(_mesInicio!.year, _mesInicio!.month, 1);
        final fimDate = DateTime(fim.year, fim.month + 1, 0);
        return DateTimeRange(
          start: widget.allowMultiple ? _clampDate(iniDate) : iniDate,
          end: widget.allowMultiple ? _clampDate(fimDate) : fimDate,
        );
      case _ModoPeriodo.anos:
        if (widget.singleDateMode) {
          return _diaInicio == null
              ? null
              : DateTimeRange(start: _diaInicio!, end: _diaInicio!);
        }
        if (_anoInicio == null) {
          return widget.allowMultiple && _diaInicio != null
              ? DateTimeRange(start: _diaInicio!, end: _diaFim ?? _diaInicio!)
              : null;
        }
        final fim = _anoFim ?? _anoInicio!;
        final iniDate = DateTime(_anoInicio!, 1, 1);
        final fimDate = DateTime(fim, 12, 31);
        return DateTimeRange(
          start: widget.allowMultiple ? _clampDate(iniDate) : iniDate,
          end: widget.allowMultiple ? _clampDate(fimDate) : fimDate,
        );
      case _ModoPeriodo.dias:
        if (_diaInicio == null) return null;
        return DateTimeRange(start: _diaInicio!, end: _diaFim ?? _diaInicio!);
    }
  }

  void _adicionarRascunhoEContinuar() {
    final draft = _resultado;
    if (draft == null) return;
    setState(() {
      final exists = _addedRanges.any(
        (r) => _isSameDay(r.start, draft.start) && _isSameDay(r.end, draft.end),
      );
      if (!exists) {
        _addedRanges.add(draft);
      }
      _diaInicio = null;
      _diaFim = null;
      _mesInicio = null;
      _mesFim = null;
      _anoInicio = null;
      _anoFim = null;
    });
  }

  int get _totalParaSalvar {
    if (!widget.allowMultiple) return _resultado != null ? 1 : 0;
    final draft = _resultado;
    final hasNewDraft = draft != null &&
        !_addedRanges.any(
          (r) => _isSameDay(r.start, draft.start) && _isSameDay(r.end, draft.end),
        );
    return _addedRanges.length + (hasNewDraft ? 1 : 0);
  }

  void _confirmarESair() {
    if (!widget.allowMultiple) {
      Navigator.of(context).pop(_resultado);
      return;
    }
    final result = List<DateTimeRange>.from(_addedRanges);
    final draft = _resultado;
    if (draft != null) {
      final exists = result.any(
        (r) => _isSameDay(r.start, draft.start) && _isSameDay(r.end, draft.end),
      );
      if (!exists) {
        result.add(draft);
      }
    }
    if (result.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pop(result);
  }

  String _formatarIntervaloCurto(DateTimeRange range) {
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

  String get _textoSelecao {
    if (widget.singleDateMode) {
      if (_diaInicio == null) return 'Selecione uma data';
      final d = _diaInicio!;
      return '${d.day} de ${_mesesCurtosLower[d.month - 1]} ${d.year}';
    }
    if (widget.allowMultiple) {
      final draft = _resultado;
      if (draft == null) {
        return _addedRanges.isEmpty
            ? 'Clique na data inicial e final'
            : '${_addedRanges.length} período(s) adicionado(s)';
      }
      final s = draft.start;
      final e = draft.end;
      if (s.year != e.year) {
        return '${s.day} de ${_mesesCurtosLower[s.month - 1]} ${s.year} – ${e.day} de ${_mesesCurtosLower[e.month - 1]} ${e.year}';
      }
      return '${s.day} de ${_mesesCurtosLower[s.month - 1]} – ${e.day} de ${_mesesCurtosLower[e.month - 1]}';
    }
    switch (_modo) {
      case _ModoPeriodo.meses:
        if (_mesInicio == null) return 'Clique no mês inicial e final';
        final ini = _mesInicio!;
        final fim = _mesFim ?? ini;
        final iniTxt = '${_mesesCompletos[ini.month - 1]} de ${ini.year}';
        if (ini == fim) return _capitalizar(iniTxt);
        final fimTxt = '${_mesesCompletos[fim.month - 1]} de ${fim.year}';
        return '${_capitalizar(iniTxt)} – $fimTxt';
      case _ModoPeriodo.anos:
        if (_anoInicio == null) return 'Clique no ano inicial e final';
        final fim = _anoFim ?? _anoInicio!;
        return fim == _anoInicio ? '$_anoInicio' : '$_anoInicio – $fim';
      case _ModoPeriodo.dias:
        if (_diaInicio == null) return 'Clique na data inicial e final';
        final ini = _diaInicio!;
        final fim = _diaFim ?? ini;
        final iniTxt = '${ini.day} de ${_mesesCurtos[ini.month - 1].toLowerCase()}.';
        if (ini == fim) return '$iniTxt ${ini.year}';
        final fimTxt = '${fim.day} de ${_mesesCurtos[fim.month - 1].toLowerCase()}.';
        return ini.year == fim.year
            ? '$iniTxt – $fimTxt'
            : '$iniTxt ${ini.year} – $fimTxt ${fim.year}';
    }
  }

  String _capitalizar(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  bool _mesDesabilitado(DateTime mes) {
    final min = DateTime(widget.firstDate.year, widget.firstDate.month);
    final max = DateTime(widget.lastDate.year, widget.lastDate.month);
    return mes.isBefore(min) || mes.isAfter(max);
  }

  bool _intervaloDentroDosLimites(DateTimeRange range) {
    return !range.start.isBefore(_minData) && !range.end.isAfter(_maxData);
  }

  void _aplicarAtalho(DateTimeRange range) {
    if (!widget.allowMultiple) {
      Navigator.of(context).pop(range);
      return;
    }
    if (!_intervaloDentroDosLimites(range)) return;
    final s = _dateOnly(range.start);
    final e = _dateOnly(range.end);
    setState(() {
      _diaInicio = s;
      _diaFim = e;
      _mesDiasExibido = DateTime(s.year, s.month);
      _anoExibido = s.year;
      _mesInicio = DateTime(s.year, s.month);
      _mesFim = DateTime(e.year, e.month);
      _anoInicio = (s.month == 1 && s.day == 1 && e.month == 12 && e.day == 31)
          ? s.year
          : null;
      _anoFim = _anoInicio != null ? e.year : null;
    });
  }

  // ───────────────────────────── UI ─────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tfColors = theme.extension<TaskFlowThemeExtension>()?.colors ??
        (theme.brightness == Brightness.dark
            ? TFSemanticColors.dark()
            : TFSemanticColors.light());
    final mediaSize = MediaQuery.sizeOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final isCompactWidth = mediaSize.width < 360;
    final isCompactHeight = mediaSize.height < 700;
    final horizontalPadding = isCompactWidth ? 12.0 : 16.0;
    final totalSalvar = _totalParaSalvar;
    final podeSalvar = totalSalvar > 0;
    final saveLabel = (widget.allowMultiple && totalSalvar > 1)
        ? 'Salvar ($totalSalvar)'
        : 'Salvar';

    final bodyChildren = <Widget>[
      _buildSeletorModo(
        tfColors: tfColors,
        isCompactWidth: isCompactWidth,
        textScale: textScale,
        horizontalPadding: horizontalPadding,
      ),
      Padding(
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPadding,
          vertical: widget.allowMultiple ? 4 : 8,
        ),
        child: switch (_modo) {
          _ModoPeriodo.meses => _buildGradeMeses(
              tfColors: tfColors,
              isCompactWidth: isCompactWidth,
              textScale: textScale,
            ),
          _ModoPeriodo.anos => _buildGradeAnos(
              tfColors: tfColors,
              isCompactWidth: isCompactWidth,
              textScale: textScale,
            ),
          _ModoPeriodo.dias => _buildModoDias(
              tfColors: tfColors,
              isCompactWidth: isCompactWidth,
              textScale: textScale,
            ),
        },
      ),
      if (!widget.singleDateMode)
        _buildAtalhos(
          tfColors: tfColors,
          horizontalPadding: horizontalPadding,
        ),
      if (widget.allowMultiple) ...[
        Divider(
          height: 16,
          color: theme.brightness == Brightness.dark
              ? tfColors.borderDefault
              : tfColors.borderSubtle,
        ),
        _buildMultiPeriodosArea(
          tfColors: tfColors,
          horizontalPadding: horizontalPadding,
        ),
      ],
    ];

    if (widget.allowMultiple) {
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
          constraints: const BoxConstraints(maxWidth: 460, maxHeight: 700),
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
                      _buildCabecalho(
                        podeSalvar: podeSalvar,
                        saveLabel: saveLabel,
                        tfColors: tfColors,
                        isCompactWidth: isCompactWidth,
                        horizontalPadding: horizontalPadding,
                      ),
                      ...bodyChildren,
                      _buildRodape(
                        podeSalvar: podeSalvar,
                        saveLabel: saveLabel,
                        tfColors: tfColors,
                        horizontalPadding: horizontalPadding,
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

    return Dialog(
      backgroundColor: _isFormMode ? tfColors.surfaceElevated : null,
      surfaceTintColor: _isFormMode ? Colors.transparent : null,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildCabecalho(
              podeSalvar: podeSalvar,
              saveLabel: saveLabel,
              tfColors: tfColors,
              isCompactWidth: isCompactWidth,
              horizontalPadding: horizontalPadding,
            ),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: bodyChildren,
                ),
              ),
            ),
            _buildRodape(
              podeSalvar: podeSalvar,
              saveLabel: saveLabel,
              tfColors: tfColors,
              horizontalPadding: horizontalPadding,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSeletorModo({
    required TFSemanticColors tfColors,
    required bool isCompactWidth,
    required double textScale,
    required double horizontalPadding,
  }) {
    final showIcons = !isCompactWidth && textScale <= 1.3;
    Widget label(String text) => FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text, maxLines: 1, softWrap: false),
        );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        12,
        horizontalPadding,
        4,
      ),
      child: SegmentedButton<_ModoPeriodo>(
        segments: [
          ButtonSegment(
            value: _ModoPeriodo.dias,
            label: label('Dias'),
            icon: showIcons ? const Icon(Icons.today, size: 18) : null,
          ),
          ButtonSegment(
            value: _ModoPeriodo.meses,
            label: label('Meses'),
            icon: showIcons
                ? const Icon(Icons.calendar_view_month, size: 18)
                : null,
          ),
          ButtonSegment(
            value: _ModoPeriodo.anos,
            label: label('Anos'),
            icon: showIcons ? const Icon(Icons.date_range, size: 18) : null,
          ),
        ],
        selected: {_modo},
        showSelectedIcon: false,
        style: SegmentedButton.styleFrom(
          visualDensity: isCompactWidth
              ? VisualDensity.compact
              : VisualDensity.standard,
          padding: EdgeInsets.symmetric(
            horizontal: isCompactWidth ? 4 : 10,
            vertical: 6,
          ),
          selectedBackgroundColor: _isFormMode ? tfColors.selected : null,
          selectedForegroundColor: _isFormMode ? tfColors.primary : null,
          foregroundColor: _isFormMode ? tfColors.textPrimary : null,
          side: _isFormMode ? BorderSide(color: tfColors.borderDefault) : null,
        ),
        onSelectionChanged: (s) => _trocarModo(s.first),
      ),
    );
  }

  Widget _buildCabecalho({
    required bool podeSalvar,
    required String saveLabel,
    required TFSemanticColors tfColors,
    required bool isCompactWidth,
    required double horizontalPadding,
  }) {
    final headerFg =
        _isFormMode ? tfColors.primaryForeground : Colors.white;
    return Container(
      width: double.infinity,
      color: _headerColor,
      padding: EdgeInsets.fromLTRB(
        _isFormMode ? horizontalPadding : 12,
        _isFormMode ? 10 : 8,
        _isFormMode ? horizontalPadding : 12,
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
                  icon: Icon(Icons.close, color: headerFg),
                  tooltip: 'Fechar',
                  visualDensity: isCompactWidth
                      ? VisualDensity.compact
                      : VisualDensity.standard,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                TextButton(
                  onPressed: podeSalvar ? _confirmarESair : null,
                  style: TextButton.styleFrom(
                    foregroundColor: headerFg,
                    disabledForegroundColor: headerFg.withValues(alpha: 0.54),
                  ),
                  child: Text(
                    saveLabel,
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
            padding: EdgeInsets.symmetric(horizontal: _isFormMode ? 8 : 12),
            child: Text(
              widget.helpText,
              style: TextStyle(
                color: headerFg.withValues(alpha: 0.80),
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: _isFormMode ? 8 : 12),
            child: Text(
              _textoSelecao,
              style: TextStyle(
                color: headerFg,
                fontSize: _isFormMode ? 20 : 18,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGradeMeses({
    required TFSemanticColors tfColors,
    required bool isCompactWidth,
    required double textScale,
  }) {
    final primary =
        _isFormMode ? tfColors.primary : Theme.of(context).colorScheme.primary;
    final podeVoltar = _anoExibido > widget.firstDate.year;
    final podeAvancar = _anoExibido < widget.lastDate.year;
    final hoje = _agora;
    final cols = (isCompactWidth || textScale > 1.5) ? 3 : 4;
    final rows = (12 / cols).ceil();

    return Column(
      children: [
        Row(
          children: [
            IconButton(
              icon: Icon(
                Icons.chevron_left,
                color: _isFormMode ? tfColors.textPrimary : null,
              ),
              tooltip: 'Ano anterior',
              onPressed: podeVoltar ? () => setState(() => _anoExibido--) : null,
            ),
            Expanded(
              child: Center(
                child: InkWell(
                  key: const ValueKey('tf_periodo_year_label_btn'),
                  onTap: () => _trocarModo(_ModoPeriodo.anos),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$_anoExibido',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: _isFormMode ? tfColors.textPrimary : null,
                          ),
                        ),
                        const SizedBox(width: 2),
                        ExcludeSemantics(
                          child: Icon(
                            Icons.arrow_drop_down,
                            size: 18,
                            color: _isFormMode
                                ? tfColors.textSecondary
                                : Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              icon: Icon(
                Icons.chevron_right,
                color: _isFormMode ? tfColors.textPrimary : null,
              ),
              tooltip: 'Próximo ano',
              onPressed: podeAvancar ? () => setState(() => _anoExibido++) : null,
            ),
          ],
        ),
        const SizedBox(height: 4),
        ...List.generate(rows, (row) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: List.generate(cols, (col) {
                final i = row * cols + col;
                if (i >= 12) {
                  return const Expanded(child: SizedBox(height: 40));
                }
                final mes = DateTime(_anoExibido, i + 1);
                final desabilitado = _mesDesabilitado(mes);
                final ehInicio = _mesInicio == mes;
                final ehFim = _mesFim == mes;
                final noIntervalo = _mesInicio != null &&
                    _mesFim != null &&
                    !mes.isBefore(_mesInicio!) &&
                    !mes.isAfter(_mesFim!);
                final ehMesAtual =
                    hoje.year == mes.year && hoje.month == mes.month;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: _buildCelula(
                      texto: _mesesCurtos[i],
                      extremo: ehInicio ||
                          ehFim ||
                          (widget.singleDateMode &&
                              _mesDiasExibido.year == mes.year &&
                              _mesDiasExibido.month == mes.month),
                      noIntervalo: noIntervalo,
                      destaqueAtual: ehMesAtual,
                      desabilitado: desabilitado,
                      primary: primary,
                      tfColors: tfColors,
                      onTap: () => _tocarMes(mes),
                    ),
                  ),
                );
              }),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildGradeAnos({
    required TFSemanticColors tfColors,
    required bool isCompactWidth,
    required double textScale,
  }) {
    final primary =
        _isFormMode ? tfColors.primary : Theme.of(context).colorScheme.primary;
    final anos = [
      for (var a = widget.firstDate.year; a <= widget.lastDate.year; a++) a,
    ];
    final anoAtual = _agora.year;
    final cols = (isCompactWidth || textScale > 1.5) ? 3 : 4;
    final rows = (anos.length / cols).ceil();

    return Column(
      children: List.generate(rows, (row) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: List.generate(cols, (col) {
              final i = row * cols + col;
              if (i >= anos.length) {
                return const Expanded(child: SizedBox(height: 40));
              }
              final ano = anos[i];
              final ehInicio = _anoInicio == ano;
              final ehFim = _anoFim == ano;
              final noIntervalo = _anoInicio != null &&
                  _anoFim != null &&
                  ano >= _anoInicio! &&
                  ano <= _anoFim!;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: _buildCelula(
                    texto: '$ano',
                    extremo: ehInicio ||
                        ehFim ||
                        (widget.singleDateMode && _anoExibido == ano),
                    noIntervalo: noIntervalo,
                    destaqueAtual: ano == anoAtual,
                    desabilitado: false,
                    primary: primary,
                    tfColors: tfColors,
                    onTap: () => _tocarAno(ano),
                  ),
                ),
              );
            }),
          ),
        );
      }),
    );
  }

  Widget _buildModoDias({
    required TFSemanticColors tfColors,
    required bool isCompactWidth,
    required double textScale,
  }) {
    final primary =
        _isFormMode ? tfColors.primary : Theme.of(context).colorScheme.primary;
    final hojeData = _dateOnly(_agora);
    final minMes = DateTime(_minData.year, _minData.month);
    final maxMes = DateTime(_maxData.year, _maxData.month);

    final primeiroDia = _mesDiasExibido;
    final diasNoMes =
        DateTime(primeiroDia.year, primeiroDia.month + 1, 0).day;
    final vaziosIniciais = primeiroDia.weekday % 7; // Domingo = 0
    final linhas = ((vaziosIniciais + diasNoMes) / 7).ceil();

    final mesAnterior = DateTime(primeiroDia.year, primeiroDia.month - 1);
    final proximoMes = DateTime(primeiroDia.year, primeiroDia.month + 1);

    final cellHeight = widget.allowMultiple
        ? (textScale > 1.3 ? 44.0 : 40.0)
        : 38.0;
    final circleSize = widget.allowMultiple
        ? (isCompactWidth ? 36.0 : (textScale > 1.3 ? 38.0 : 34.0))
        : 32.0;

    final estiloSemana = TextStyle(
      fontWeight: FontWeight.w600,
      fontSize: 12,
      color: _isFormMode ? tfColors.textSecondary : Colors.black54,
    );

    final fullMonthLower =
        '${_mesesCompletos[primeiroDia.month - 1]} de ${primeiroDia.year}';
    final compactMonthLower =
        '${_mesesCurtosLower[primeiroDia.month - 1]} ${primeiroDia.year}';

    final Widget monthHeaderRow = widget.allowMultiple
        ? Row(
            children: [
              Expanded(
                child: InkWell(
                  key: const ValueKey('tf_periodo_month_label_btn'),
                  onTap: () => _trocarModo(_ModoPeriodo.meses),
                  borderRadius: BorderRadius.circular(8),
                  focusColor: tfColors.focus,
                  hoverColor: tfColors.hover,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 6,
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final monthStyle = TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: tfColors.textPrimary,
                        );
                        final available = (constraints.maxWidth - 22)
                            .clamp(0.0, double.infinity);
                        final painter = TextPainter(
                          text: TextSpan(
                            text: fullMonthLower,
                            style: monthStyle,
                          ),
                          maxLines: 1,
                          textDirection: Directionality.of(context),
                          textScaler: MediaQuery.textScalerOf(context),
                        )..layout();
                        final fits = painter.width <= available;
                        painter.dispose();

                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Semantics(
                                button: true,
                                label: fullMonthLower,
                                excludeSemantics: true,
                                child: Text(
                                  fits ? fullMonthLower : compactMonthLower,
                                  style: monthStyle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            ExcludeSemantics(
                              child: Icon(
                                Icons.arrow_drop_down,
                                size: 18,
                                color: tfColors.textSecondary,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                icon: Icon(Icons.chevron_left, color: tfColors.textPrimary),
                tooltip: 'Mês anterior',
                visualDensity: isCompactWidth
                    ? VisualDensity.compact
                    : VisualDensity.standard,
                onPressed: mesAnterior.isBefore(minMes)
                    ? null
                    : () => setState(() {
                          _mesDiasExibido = mesAnterior;
                          _anoExibido = mesAnterior.year;
                        }),
              ),
              IconButton(
                icon: Icon(Icons.chevron_right, color: tfColors.textPrimary),
                tooltip: 'Próximo mês',
                visualDensity: isCompactWidth
                    ? VisualDensity.compact
                    : VisualDensity.standard,
                onPressed: proximoMes.isAfter(maxMes)
                    ? null
                    : () => setState(() {
                          _mesDiasExibido = proximoMes;
                          _anoExibido = proximoMes.year;
                        }),
              ),
            ],
          )
        : Row(
            children: [
              IconButton(
                icon: Icon(
                  Icons.chevron_left,
                  color: _isFormMode ? tfColors.textPrimary : null,
                ),
                tooltip: 'Mês anterior',
                onPressed: mesAnterior.isBefore(minMes)
                    ? null
                    : () => setState(() {
                          _mesDiasExibido = mesAnterior;
                          _anoExibido = mesAnterior.year;
                        }),
              ),
              Expanded(
                child: Center(
                  child: InkWell(
                    key: const ValueKey('tf_periodo_month_label_btn'),
                    onTap: () => _trocarModo(_ModoPeriodo.meses),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              _capitalizar(fullMonthLower),
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: _isFormMode ? tfColors.textPrimary : null,
                              ),
                            ),
                          ),
                          const SizedBox(width: 2),
                          ExcludeSemantics(
                            child: Icon(
                              Icons.arrow_drop_down,
                              size: 18,
                              color: _isFormMode
                                  ? tfColors.textSecondary
                                  : Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: Icon(
                  Icons.chevron_right,
                  color: _isFormMode ? tfColors.textPrimary : null,
                ),
                tooltip: 'Próximo mês',
                onPressed: proximoMes.isAfter(maxMes)
                    ? null
                    : () => setState(() {
                          _mesDiasExibido = proximoMes;
                          _anoExibido = proximoMes.year;
                        }),
              ),
            ],
          );

    return Column(
      children: [
        monthHeaderRow,
        Row(
          children: [
            Expanded(child: Center(child: Text('D', style: estiloSemana))),
            Expanded(child: Center(child: Text('S', style: estiloSemana))),
            Expanded(child: Center(child: Text('T', style: estiloSemana))),
            Expanded(child: Center(child: Text('Q', style: estiloSemana))),
            Expanded(child: Center(child: Text('Q', style: estiloSemana))),
            Expanded(child: Center(child: Text('S', style: estiloSemana))),
            Expanded(child: Center(child: Text('S', style: estiloSemana))),
          ],
        ),
        const SizedBox(height: 4),
        ...List.generate(linhas, (linha) {
          return Row(
            children: List.generate(7, (col) {
              final numero = linha * 7 + col - vaziosIniciais + 1;
              if (numero < 1 || numero > diasNoMes) {
                return Expanded(child: SizedBox(height: cellHeight));
              }
              final dia = DateTime(primeiroDia.year, primeiroDia.month, numero);
              final desabilitado = dia.isBefore(_minData) || dia.isAfter(_maxData);
              final ehInicio = _diaInicio != null && _isSameDay(dia, _diaInicio!);
              final ehFim = _diaFim != null && _isSameDay(dia, _diaFim!);
              final extremo = ehInicio || ehFim;
              final noIntervalo = _diaInicio != null &&
                  _diaFim != null &&
                  _isInRange(dia, _diaInicio!, _diaFim!);
              final noAdicionado = widget.allowMultiple &&
                  _addedRanges.any((r) => _isInRange(dia, r.start, r.end));
              final ehHoje = _isSameDay(dia, hojeData);

              Color? rangeBg;
              if (noIntervalo && !extremo) {
                rangeBg = _isFormMode
                    ? tfColors.selected
                    : primary.withValues(alpha: 0.14);
              } else if (noAdicionado && !extremo) {
                rangeBg = tfColors.successBackground;
              }

              return Expanded(
                child: InkWell(
                  onTap: desabilitado ? null : () => _tocarDia(dia),
                  borderRadius: BorderRadius.circular(20),
                  focusColor: _isFormMode ? tfColors.focus : null,
                  hoverColor: _isFormMode ? tfColors.hover : null,
                  child: Container(
                    height: cellHeight,
                    color: rangeBg,
                    alignment: Alignment.center,
                    child: Container(
                      width: circleSize,
                      height: circleSize,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: extremo ? primary : null,
                        border: (ehHoje && !extremo)
                            ? Border.all(color: primary, width: 1.5)
                            : (noAdicionado && !extremo)
                                ? Border.all(color: tfColors.success, width: 1.2)
                                : null,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '$numero',
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: (extremo || noIntervalo || noAdicionado)
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                              color: desabilitado
                                  ? (_isFormMode
                                      ? tfColors.textDisabled
                                      : Colors.grey.shade400)
                                  : extremo
                                      ? (_isFormMode
                                          ? tfColors.primaryForeground
                                          : Colors.white)
                                      : (_isFormMode
                                          ? tfColors.textPrimary
                                          : Colors.black87),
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
      ],
    );
  }

  Widget _buildCelula({
    required String texto,
    required bool extremo,
    required bool noIntervalo,
    required bool destaqueAtual,
    required bool desabilitado,
    required Color primary,
    required TFSemanticColors tfColors,
    required VoidCallback onTap,
  }) {
    final Color? fundo = extremo
        ? primary
        : noIntervalo
            ? (_isFormMode ? tfColors.selected : primary.withValues(alpha: 0.14))
            : null;
    return InkWell(
      onTap: desabilitado ? null : onTap,
      borderRadius: BorderRadius.circular(20),
      focusColor: _isFormMode ? tfColors.focus : null,
      hoverColor: _isFormMode ? tfColors.hover : null,
      child: Container(
        height: 40,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: fundo,
          borderRadius: BorderRadius.circular(20),
          border: (destaqueAtual && !extremo)
              ? Border.all(color: primary, width: 1.2)
              : null,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            texto,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              fontSize: 13,
              fontWeight: (extremo || noIntervalo)
                  ? FontWeight.w600
                  : FontWeight.normal,
              color: desabilitado
                  ? (_isFormMode ? tfColors.textDisabled : Colors.grey.shade400)
                  : extremo
                      ? (_isFormMode ? tfColors.primaryForeground : Colors.white)
                      : (_isFormMode ? tfColors.textPrimary : Colors.black87),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAtalhos({
    required TFSemanticColors tfColors,
    required double horizontalPadding,
  }) {
    final hoje = _agora;
    final trimestreInicio = ((hoje.month - 1) ~/ 3) * 3 + 1;
    final mesAnteriorRange = DateTimeRange(
      start: DateTime(hoje.year, hoje.month - 1, 1),
      end: DateTime(hoje.year, hoje.month, 0),
    );
    final esteMesRange = DateTimeRange(
      start: DateTime(hoje.year, hoje.month, 1),
      end: DateTime(hoje.year, hoje.month + 1, 0),
    );
    final proximoMesRange = DateTimeRange(
      start: DateTime(hoje.year, hoje.month + 1, 1),
      end: DateTime(hoje.year, hoje.month + 2, 0),
    );
    final esteTrimestreRange = DateTimeRange(
      start: DateTime(hoje.year, trimestreInicio, 1),
      end: DateTime(hoje.year, trimestreInicio + 3, 0),
    );
    final esteAnoRange = DateTimeRange(
      start: DateTime(hoje.year, 1, 1),
      end: DateTime(hoje.year, 12, 31),
    );

    final mesAnteriorDisponivel = _intervaloDentroDosLimites(mesAnteriorRange);
    var atalhos = <({String label, DateTimeRange range, bool habilitado})>[
      (
        label: 'Mês anterior',
        range: mesAnteriorRange,
        habilitado: mesAnteriorDisponivel,
      ),
      (
        label: 'Este mês',
        range: esteMesRange,
        habilitado: widget.allowMultiple
            ? _intervaloDentroDosLimites(esteMesRange)
            : true,
      ),
      (
        label: 'Próximo mês',
        range: proximoMesRange,
        habilitado: widget.allowMultiple
            ? _intervaloDentroDosLimites(proximoMesRange)
            : true,
      ),
      (
        label: 'Este trimestre',
        range: esteTrimestreRange,
        habilitado: widget.allowMultiple
            ? _intervaloDentroDosLimites(esteTrimestreRange)
            : true,
      ),
      (
        label: 'Este ano',
        range: esteAnoRange,
        habilitado: widget.allowMultiple
            ? _intervaloDentroDosLimites(esteAnoRange)
            : true,
      ),
    ];

    if (widget.allowMultiple) {
      atalhos = atalhos.where((a) => a.habilitado).toList();
      if (atalhos.isEmpty) return const SizedBox.shrink();
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(horizontalPadding, 4, horizontalPadding, 4),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: atalhos
            .map(
              (a) => ActionChip(
                label: Text(
                  a.label,
                  style: TextStyle(
                    fontSize: 12,
                    color: _isFormMode ? tfColors.textPrimary : null,
                  ),
                ),
                backgroundColor:
                    _isFormMode ? tfColors.surfaceSecondary : null,
                side: _isFormMode
                    ? BorderSide(color: tfColors.borderDefault)
                    : null,
                visualDensity: VisualDensity.compact,
                onPressed: a.habilitado ? () => _aplicarAtalho(a.range) : null,
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildMultiPeriodosArea({
    required TFSemanticColors tfColors,
    required double horizontalPadding,
  }) {
    final primaryColor = tfColors.primary;
    final hasDraft = _resultado != null;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            onPressed: hasDraft ? _adicionarRascunhoEContinuar : null,
            style: OutlinedButton.styleFrom(
              foregroundColor: primaryColor,
              disabledForegroundColor: tfColors.textDisabled,
              side: BorderSide(
                color: hasDraft ? primaryColor : tfColors.borderDefault,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                final rangeLabel = _formatarIntervaloCurto(range);
                return Container(
                  decoration: BoxDecoration(
                    color: tfColors.successBackground,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: tfColors.success.withValues(alpha: 0.45),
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
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
    );
  }

  Widget _buildRodape({
    required bool podeSalvar,
    required String saveLabel,
    required TFSemanticColors tfColors,
    required double horizontalPadding,
  }) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        _isFormMode ? 8 : 4,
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
              style: _isFormMode
                  ? TextButton.styleFrom(foregroundColor: tfColors.textSecondary)
                  : null,
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: podeSalvar ? _confirmarESair : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: _headerColor,
                foregroundColor:
                    _isFormMode ? tfColors.primaryForeground : Colors.white,
                disabledBackgroundColor: _isFormMode ? tfColors.disabled : null,
                disabledForegroundColor:
                    _isFormMode ? tfColors.textDisabled : null,
              ),
              child: Text(saveLabel),
            ),
          ],
        ),
      ),
    );
  }
}
