import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/task.dart';
import '../utils/task_date_shift.dart';

/// Barra contextual compacta para seleção múltipla e deslocamento de datas
/// na Tabela e no Gantt de Atividades, com suporte a desfazer em 1 clique.
class TaskBatchSelectionBar extends StatelessWidget {
  final bool selectionMode;
  final int selectedCount;
  final int totalSelectableCount;
  final int undoCount;
  final bool isUndoing;
  final VoidCallback onSelectAllToggle;
  final VoidCallback onOpenShiftDialog;
  final VoidCallback onExitSelectionMode;
  final VoidCallback onUndoLastShift;
  final VoidCallback onDismissUndo;

  const TaskBatchSelectionBar({
    super.key,
    required this.selectionMode,
    required this.selectedCount,
    required this.totalSelectableCount,
    required this.undoCount,
    this.isUndoing = false,
    required this.onSelectAllToggle,
    required this.onOpenShiftDialog,
    required this.onExitSelectionMode,
    required this.onUndoLastShift,
    required this.onDismissUndo,
  });

  @override
  Widget build(BuildContext context) {
    if (!selectionMode && undoCount == 0) {
      return const SizedBox.shrink();
    }

    final colors = context.tfColors;
    final allSelected =
        totalSelectableCount > 0 && selectedCount >= totalSelectableCount;

    return Container(
      key: const ValueKey('task-batch-selection-bar'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        border: Border(
          bottom: BorderSide(color: colors.borderDefault, width: 1),
        ),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          if (selectionMode)
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton.icon(
                  key: const ValueKey('batch-select-all-btn'),
                  onPressed:
                      totalSelectableCount == 0 ? null : onSelectAllToggle,
                  style: TextButton.styleFrom(
                    foregroundColor: colors.primary,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                  ),
                  icon: Icon(
                    allSelected
                        ? Icons.check_box
                        : Icons.check_box_outline_blank,
                    size: 16,
                  ),
                  label: Text(
                    allSelected
                        ? 'Limpar seleção'
                        : 'Selecionar todas ($totalSelectableCount)',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$selectedCount selecionada${selectedCount == 1 ? '' : 's'}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: colors.primary,
                    ),
                  ),
                ),
                FilledButton.icon(
                  key: const ValueKey('batch-open-shift-dialog-btn'),
                  onPressed: selectedCount > 0 ? onOpenShiftDialog : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                  ),
                  icon: const Icon(Icons.date_range_outlined, size: 16),
                  label: const Text(
                    'Deslocar datas',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
                OutlinedButton(
                  key: const ValueKey('batch-exit-selection-btn'),
                  onPressed: onExitSelectionMode,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.textSecondary,
                    side: BorderSide(color: colors.borderDefault),
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                  ),
                  child: const Text(
                    'Sair',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          if (undoCount > 0)
            Wrap(
              spacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  key: const ValueKey('batch-undo-shift-btn'),
                  onPressed: isUndoing ? null : onUndoLastShift,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.primary,
                    side: BorderSide(color: colors.primary.withValues(alpha: 0.5)),
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                  ),
                  icon: isUndoing
                      ? SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.primary,
                          ),
                        )
                      : const Icon(Icons.undo_rounded, size: 16),
                  label: Text(
                    'Desfazer último deslocamento ($undoCount)',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (!selectionMode && !isUndoing)
                  IconButton(
                    key: const ValueKey('batch-dismiss-undo-btn'),
                    tooltip: 'Ocultar desfazer',
                    onPressed: onDismissUndo,
                    icon: Icon(
                      Icons.close,
                      size: 16,
                      color: colors.textSecondary,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Modal para deslocamento em lote de datas de atividades com escolha em dias
/// corridos ou por nova data inicial, opção de ajuste de fim de semana e prévia
/// Antes × Depois.
class TaskBatchDateShiftDialog extends StatefulWidget {
  final List<Task> tasks;
  final Map<String, DateTime> menorToleranciaPorTarefa;
  final Future<TaskBatchShiftOutcome> Function(
    List<Task> tarefas,
    int deltaDias,
    bool ajustarFimDeSemana,
    void Function(int processadas, int total) onProgress,
  )
  onApply;

  const TaskBatchDateShiftDialog({
    super.key,
    required this.tasks,
    this.menorToleranciaPorTarefa = const {},
    required this.onApply,
  });

  static Future<TaskBatchShiftOutcome?> show(
    BuildContext context, {
    required List<Task> tasks,
    Map<String, DateTime> menorToleranciaPorTarefa = const {},
    required Future<TaskBatchShiftOutcome> Function(
      List<Task> tarefas,
      int deltaDias,
      bool ajustarFimDeSemana,
      void Function(int processadas, int total) onProgress,
    )
    onApply,
  }) {
    return showDialog<TaskBatchShiftOutcome>(
      context: context,
      barrierDismissible: false,
      builder: (_) => TaskBatchDateShiftDialog(
        tasks: tasks,
        menorToleranciaPorTarefa: menorToleranciaPorTarefa,
        onApply: onApply,
      ),
    );
  }

  @override
  State<TaskBatchDateShiftDialog> createState() =>
      _TaskBatchDateShiftDialogState();
}

class _TaskBatchDateShiftDialogState extends State<TaskBatchDateShiftDialog> {
  static const List<int> _atalhosDias = [-30, -14, -7, -1, 1, 7, 14, 30];

  bool _modoPorNovaData = false;
  int _deltaDias = 7;
  bool _ajustarFimDeSemana = false;
  DateTime? _novaDataBaseEscolhida;
  late final Set<String> _selectedIds;
  late final TextEditingController _daysController;

  bool _isApplying = false;
  int _progressDone = 0;
  int _progressTotal = 0;
  String? _erroAplicacao;

  @override
  void initState() {
    super.initState();
    _selectedIds = widget.tasks.map((t) => t.id).toSet();
    _daysController = TextEditingController(text: '$_deltaDias');
  }

  @override
  void dispose() {
    _daysController.dispose();
    super.dispose();
  }

  List<Task> get _tarefasMarcadas =>
      widget.tasks.where((t) => _selectedIds.contains(t.id)).toList();

  Task? get _tarefaReferencia {
    final alvo = _tarefasMarcadas.isNotEmpty ? _tarefasMarcadas : widget.tasks;
    if (alvo.isEmpty) return null;
    var primeira = alvo.first;
    for (final t in alvo.skip(1)) {
      if (t.dataInicio.isBefore(primeira.dataInicio)) {
        primeira = t;
      }
    }
    return primeira;
  }

  void _setDeltaDias(int value, {bool syncText = true}) {
    final clamped = value.clamp(-365, 365);
    setState(() {
      _deltaDias = clamped;
      if (syncText) {
        _daysController.text = '$clamped';
        _daysController.selection = TextSelection.fromPosition(
          TextPosition(offset: _daysController.text.length),
        );
      }
    });
  }

  Future<void> _selecionarNovaDataInicio() async {
    final ref = _tarefaReferencia;
    if (ref == null) return;
    final inicial = _novaDataBaseEscolhida ??
        TaskDateShiftPlanner.deslocarDataCivil(
          ref.dataInicio,
          _deltaDias == 0 ? 7 : _deltaDias,
        );
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(inicial.year, inicial.month, inicial.day),
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(2035, 12, 31),
    );
    if (picked == null || !mounted) return;
    final delta = TaskDateShiftPlanner.calcularDeltaPorNovaDataInicio(
      _tarefasMarcadas.isNotEmpty ? _tarefasMarcadas : widget.tasks,
      picked,
    );
    setState(() {
      _novaDataBaseEscolhida = picked;
      _deltaDias = delta.clamp(-365, 365);
      _daysController.text = '$_deltaDias';
    });
  }

  Future<void> _confirmarAplicacao() async {
    final alvo = _tarefasMarcadas;
    if (alvo.isEmpty || _deltaDias == 0 || _isApplying) return;

    setState(() {
      _isApplying = true;
      _progressDone = 0;
      _progressTotal = alvo.length;
      _erroAplicacao = null;
    });

    try {
      final outcome = await widget.onApply(
        alvo,
        _deltaDias,
        _ajustarFimDeSemana,
        (done, total) {
          if (!mounted) return;
          setState(() {
            _progressDone = done;
            _progressTotal = total;
          });
        },
      );
      if (!mounted) return;
      Navigator.of(context).pop(outcome);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isApplying = false;
        _erroAplicacao =
            'Não foi possível concluir o deslocamento das datas. Tente novamente.';
      });
    }
  }

  String _fmtData(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m/${dt.year}';
  }

  String _fmtDeltaLabel(int delta) {
    if (delta == 0) return '0 dia';
    final sinal = delta > 0 ? '+' : '';
    final abs = delta.abs();
    return '$sinal$delta dia${abs == 1 ? '' : 's'}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.tfColors;
    final isDark = theme.brightness == Brightness.dark;
    final size = MediaQuery.of(context).size;

    final headerBg = isDark ? colors.surfaceElevated : TFPrimitiveColors.navy800;
    final headerFg = isDark ? colors.textPrimary : Colors.white;
    final headerSubFg = isDark
        ? colors.textSecondary
        : Colors.white.withValues(alpha: 0.85);

    final previews = TaskDateShiftPlanner.planejarLote(
      widget.tasks,
      _deltaDias,
      ajustarFimDeSemana: _ajustarFimDeSemana,
    );
    final selecionadasCount = _tarefasMarcadas.length;
    final podeAplicar =
        !_isApplying && selecionadasCount > 0 && _deltaDias != 0;

    return PopScope(
      canPop: !_isApplying,
      child: Dialog(
        key: const ValueKey('task-batch-date-shift-dialog'),
        backgroundColor: colors.surface,
        elevation: 10,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colors.borderDefault),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 780,
            maxHeight: size.height * 0.9,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Cabeçalho navy TFDS
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
                decoration: BoxDecoration(
                  color: headerBg,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(13),
                  ),
                  border: isDark
                      ? Border(
                          bottom: BorderSide(color: colors.borderDefault),
                        )
                      : null,
                ),
                child: Row(
                  children: [
                    Icon(Icons.date_range_rounded, color: headerFg, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'Deslocar Atividades no Tempo',
                                style: TextStyle(
                                  color: headerFg,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? colors.primary.withValues(alpha: 0.22)
                                      : Colors.white.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '$selecionadasCount selecionada${selecionadasCount == 1 ? '' : 's'}',
                                  style: TextStyle(
                                    color: headerFg,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Desloca início, fim, segmentos do Gantt, períodos de executores e frotas preservando vínculos.',
                            style: TextStyle(
                              color: headerSubFg,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Fechar',
                      onPressed: _isApplying
                          ? null
                          : () => Navigator.of(context).pop(),
                      icon: Icon(Icons.close, color: headerFg),
                    ),
                  ],
                ),
              ),

              // Controles + Prévia Antes × Depois em área rolável única (evita overflow em mobile/zoom)
              Flexible(
                child: CustomScrollView(
                  shrinkWrap: true,
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ChoiceChip(
                          key: const ValueKey('shift-mode-days-chip'),
                          label: const Text('Por dias corridos'),
                          selected: !_modoPorNovaData,
                          onSelected: _isApplying
                              ? null
                              : (_) => setState(() => _modoPorNovaData = false),
                        ),
                        ChoiceChip(
                          key: const ValueKey('shift-mode-date-chip'),
                          label: const Text('Por nova data inicial'),
                          selected: _modoPorNovaData,
                          onSelected: _isApplying
                              ? null
                              : (_) => setState(() => _modoPorNovaData = true),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (!_modoPorNovaData) ...[
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          IconButton.outlined(
                            key: const ValueKey('shift-days-dec-btn'),
                            tooltip: 'Diminuir 1 dia',
                            onPressed: _isApplying
                                ? null
                                : () => _setDeltaDias(_deltaDias - 1),
                            icon: const Icon(Icons.remove, size: 18),
                          ),
                          SizedBox(
                            width: 110,
                            child: TextField(
                              key: const ValueKey('shift-days-input'),
                              controller: _daysController,
                              enabled: !_isApplying,
                              keyboardType: const TextInputType.numberWithOptions(
                                signed: true,
                              ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'^-?\d*$'),
                                ),
                              ],
                              textAlign: TextAlign.center,
                              decoration: const InputDecoration(
                                isDense: true,
                                labelText: 'Dias (Δ)',
                                border: OutlineInputBorder(),
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 10,
                                ),
                              ),
                              onChanged: (raw) {
                                final parsed = int.tryParse(raw.trim());
                                if (parsed != null) {
                                  _setDeltaDias(parsed, syncText: false);
                                }
                              },
                            ),
                          ),
                          IconButton.outlined(
                            key: const ValueKey('shift-days-inc-btn'),
                            tooltip: 'Somar 1 dia',
                            onPressed: _isApplying
                                ? null
                                : () => _setDeltaDias(_deltaDias + 1),
                            icon: const Icon(Icons.add, size: 18),
                          ),
                          ..._atalhosDias.map(
                            (d) => ActionChip(
                              key: ValueKey('shift-shortcut-$d'),
                              label: Text('${d > 0 ? '+' : ''}${d}d'),
                              backgroundColor: _deltaDias == d
                                  ? colors.primary.withValues(alpha: 0.16)
                                  : null,
                              side: _deltaDias == d
                                  ? BorderSide(color: colors.primary)
                                  : null,
                              onPressed:
                                  _isApplying ? null : () => _setDeltaDias(d),
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      Builder(
                        builder: (_) {
                          final ref = _tarefaReferencia;
                          return Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: colors.surfaceSecondary,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: colors.borderSubtle),
                            ),
                            child: Wrap(
                              spacing: 12,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      ref != null
                                          ? '1ª atividade: ${ref.tarefa} (início atual: ${_fmtData(ref.dataInicio)})'
                                          : 'Nenhuma atividade selecionada',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: colors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      'Deslocamento calculado: ${_fmtDeltaLabel(_deltaDias)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: colors.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                                OutlinedButton.icon(
                                  key: const ValueKey('shift-pick-date-btn'),
                                  onPressed: _isApplying
                                      ? null
                                      : _selecionarNovaDataInicio,
                                  icon: const Icon(
                                    Icons.calendar_today_outlined,
                                    size: 16,
                                  ),
                                  label: Text(
                                    _novaDataBaseEscolhida != null
                                        ? 'Nova data: ${_fmtData(_novaDataBaseEscolhida!)}'
                                        : 'Escolher nova data',
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                    const SizedBox(height: 6),
                    SwitchListTile.adaptive(
                      key: const ValueKey('shift-weekend-switch'),
                      value: _ajustarFimDeSemana,
                      onChanged: _isApplying
                          ? null
                          : (val) => setState(() => _ajustarFimDeSemana = val),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'Ajustar sábados e domingos para dia útil',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        _ajustarFimDeSemana
                            ? 'Datas que caírem em sábado/domingo serão ajustadas para segunda (ou sexta ao antecipar).'
                            : 'Contagem em dias corridos mantendo o deslocamento exato de cada data.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Divider(height: 1, color: colors.borderDefault),
            ),

            // Prévia Antes × Depois
            if (previews.isEmpty)
              SliverToBoxAdapter(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Nenhuma atividade selecionada.',
                      style: TextStyle(color: colors.textSecondary),
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.all(14),
                sliver: SliverList.separated(
                  itemCount: previews.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                          final item = previews[index];
                          final orig = item.original;
                          final shifted = item.shifted;
                          final checked = _selectedIds.contains(orig.id);
                          final menorTol =
                              widget.menorToleranciaPorTarefa[orig.id];
                          final passaTolerancia =
                              TaskDateShiftPlanner.excedeToleranciaSap(
                                shifted.dataFim,
                                menorTol,
                              );

                          return Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: checked
                                  ? colors.surfaceSecondary
                                  : colors.surface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: passaTolerancia
                                    ? colors.warning
                                    : colors.borderSubtle,
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Checkbox(
                                  value: checked,
                                  onChanged: _isApplying
                                      ? null
                                      : (val) {
                                          setState(() {
                                            if (val == true) {
                                              _selectedIds.add(orig.id);
                                            } else {
                                              _selectedIds.remove(orig.id);
                                            }
                                          });
                                        },
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 4,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            orig.tarefa,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: colors.textPrimary,
                                            ),
                                          ),
                                          if (orig.status.isNotEmpty)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 1,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: colors.primary
                                                    .withValues(alpha: 0.12),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                orig.status,
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: colors.primary,
                                                ),
                                              ),
                                            ),
                                          if (item.ajustouFimDeSemana)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 1,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: colors.info.withValues(
                                                  alpha: 0.14,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                'Fim de semana ajustado',
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: colors.info,
                                                ),
                                              ),
                                            ),
                                          if (passaTolerancia &&
                                              menorTol != null)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 1,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: colors.warning
                                                    .withValues(alpha: 0.16),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                'Passa tolerância SAP (${_fmtData(menorTol)})',
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: isDark
                                                      ? const Color(0xFFFDE68A)
                                                      : const Color(0xFF92400E),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${_fmtData(orig.dataInicio)} – ${_fmtData(orig.dataFim)}  →  ${_fmtData(shifted.dataInicio)} – ${_fmtData(shifted.dataFim)}',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: colors.primary,
                                        ),
                                      ),
                                      if (item.totalSegmentos > 0 ||
                                          item.totalExecutorPeriods > 0 ||
                                          item.totalFrotaPeriods > 0) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          'Segmentos: ${item.totalSegmentos} • Períodos de executor: ${item.totalExecutorPeriods} • Períodos de frota: ${item.totalFrotaPeriods}',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: colors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),

              if (_isApplying) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LinearProgressIndicator(
                        value: _progressTotal > 0
                            ? _progressDone / _progressTotal
                            : null,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Deslocando $_progressDone de $_progressTotal atividades...',
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              if (_erroAplicacao != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: Text(
                    _erroAplicacao!,
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.danger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),

              Divider(height: 1, color: colors.borderDefault),

              // Rodapé
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    TextButton(
                      key: const ValueKey('shift-dialog-cancel-btn'),
                      onPressed: _isApplying
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const Text('Cancelar'),
                    ),
                    FilledButton.icon(
                      key: const ValueKey('shift-dialog-confirm-btn'),
                      onPressed: podeAplicar ? _confirmarAplicacao : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.primary,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.check, size: 18),
                      label: Text(
                        _deltaDias == 0
                            ? 'Informe o deslocamento'
                            : 'Deslocar $selecionadasCount atividade${selecionadasCount == 1 ? '' : 's'} (${_fmtDeltaLabel(_deltaDias)})',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Largura fixa da coluna temporária de seleção múltipla na Tabela e Gantt.
const double kTaskBatchSelectionColumnWidth = 36.0;

/// Filtra linhas reais (exclui sublinhas virtuais de executor/frota) mantendo
/// a mesma ordem exibida na lista hierárquica.
List<Task> filtrarTarefasSelecionaveisLote(List<Task> hierarchicalTasks) {
  return hierarchicalTasks
      .where(
        (t) => !t.id.contains('_executor_') && !t.id.contains('_frota_'),
      )
      .toList();
}

/// Combina os mapas de menor tolerância de Notas SAP e Ordens SAP por tarefa.
Map<String, DateTime> combinarMenoresToleranciasPorTarefa(
  Map<String, DateTime> notas,
  Map<String, DateTime> ordens,
) {
  final combined = Map<String, DateTime>.from(notas);
  for (final entry in ordens.entries) {
    final existente = combined[entry.key];
    if (existente == null || entry.value.isBefore(existente)) {
      combined[entry.key] = entry.value;
    }
  }
  return combined;
}

/// Executa o fluxo completo do modal de deslocamento em lote com callback
/// de recarga e mensagem de resultado padronizada.
Future<List<TaskDateSnapshot>?> executarFluxoDeslocamentoEmLote(
  BuildContext context, {
  required List<Task> tarefasSelecionadas,
  required Map<String, DateTime> menorToleranciaPorTarefa,
  required Future<TaskBatchShiftOutcome> Function(
    List<Task> tarefas,
    int deltaDias,
    bool ajustarFimDeSemana,
    void Function(int processadas, int total) onProgress,
  )
  onApply,
  Future<void> Function()? onAfterApply,
}) async {
  if (tarefasSelecionadas.isEmpty) return null;

  final outcome = await TaskBatchDateShiftDialog.show(
    context,
    tasks: tarefasSelecionadas,
    menorToleranciaPorTarefa: menorToleranciaPorTarefa,
    onApply: onApply,
  );
  if (outcome == null) return null;

  if (outcome.totalAplicadas > 0 && onAfterApply != null) {
    await onAfterApply();
  }

  if (context.mounted) {
    final colors = context.tfColors;
    final msg = outcome.teveFalha
        ? '${outcome.totalAplicadas} atividade(s) deslocada(s), ${outcome.totalFalhas} falha(s).'
        : '${outcome.totalAplicadas} atividade(s) deslocada(s) com sucesso.';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: outcome.teveFalha ? colors.warning : colors.success,
      ),
    );
  }

  return outcome.snapshotsAplicados;
}

/// Executa a reversão do último deslocamento em lote e exibe feedback.
Future<bool> executarDesfazerDeslocamentoLote(
  BuildContext context, {
  required List<TaskDateSnapshot> snapshots,
  required Future<({int restauradas, List<({String taskId, String tarefa})> falhas})>
  Function(
    List<TaskDateSnapshot> snapshots,
    void Function(int processadas, int total) onProgress,
  )
  onUndo,
  Future<void> Function()? onAfterUndo,
}) async {
  if (snapshots.isEmpty) return false;
  final result = await onUndo(snapshots, (_, __) {});
  if (result.restauradas > 0 && onAfterUndo != null) {
    await onAfterUndo();
  }
  if (context.mounted) {
    final colors = context.tfColors;
    final teveFalha = result.falhas.isNotEmpty;
    final msg = teveFalha
        ? '${result.restauradas} atividade(s) restaurada(s), ${result.falhas.length} falha(s).'
        : '${result.restauradas} atividade(s) restaurada(s) às datas anteriores.';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: teveFalha ? colors.warning : colors.success,
      ),
    );
  }
  return !result.falhas.isNotEmpty;
}

/// Botão compacto "Selecionar" exibido na faixa superior fixa `ATIVIDADES` (25 px).
class TaskBatchSelectHeaderButton extends StatelessWidget {
  final bool isMobile;
  final bool selectionMode;
  final VoidCallback onTap;

  const TaskBatchSelectHeaderButton({
    super.key,
    required this.isMobile,
    required this.selectionMode,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final fg = selectionMode ? Colors.white : colors.primaryHover;
    final bg = selectionMode ? colors.primary : Colors.transparent;

    return Tooltip(
      message: selectionMode
          ? 'Sair do modo de seleção'
          : 'Selecionar atividades para deslocar datas em lote',
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: const ValueKey('task-batch-toggle-select-btn'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(4),
          child: Container(
            constraints: const BoxConstraints(minHeight: 20),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  selectionMode
                      ? Icons.check_box_rounded
                      : Icons.check_box_outline_blank_rounded,
                  size: isMobile ? 12 : 14,
                  color: fg,
                ),
                const SizedBox(width: 4),
                Text(
                  'Selecionar',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontSize: isMobile ? 9 : 11,
                    fontWeight: FontWeight.bold,
                    color: fg,
                    height: 1.15,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Célula de cabeçalho da coluna de checkboxes (36 px) no modo seleção.
class TaskBatchCheckboxHeaderCell extends StatelessWidget {
  final bool? tristateValue;
  final ValueChanged<bool?>? onChanged;

  const TaskBatchCheckboxHeaderCell({
    super.key,
    required this.tristateValue,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    return Container(
      width: kTaskBatchSelectionColumnWidth,
      height: double.infinity,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(color: colors.borderSubtle, width: 0.5),
        ),
      ),
      child: Transform.scale(
        scale: 0.85,
        child: Checkbox(
          key: const ValueKey('task-batch-header-checkbox'),
          tristate: true,
          value: tristateValue,
          onChanged: onChanged,
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }
}

/// Célula de linha da coluna de checkboxes (36 px) no modo seleção.
class TaskBatchCheckboxRowCell extends StatelessWidget {
  final String taskId;
  final bool visible;
  final bool selected;
  final ValueChanged<bool?>? onChanged;

  const TaskBatchCheckboxRowCell({
    super.key,
    required this.taskId,
    required this.visible,
    required this.selected,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    return Container(
      width: kTaskBatchSelectionColumnWidth,
      height: 50,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(color: colors.borderSubtle, width: 0.5),
        ),
      ),
      child: visible
          ? Transform.scale(
              scale: 0.85,
              child: Checkbox(
                key: ValueKey('task-batch-row-checkbox-$taskId'),
                value: selected,
                onChanged: onChanged,
                visualDensity: VisualDensity.compact,
              ),
            )
          : const SizedBox.shrink(),
    );
  }
}

