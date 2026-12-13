import 'package:flutter/material.dart';
import '../../data/models/task_warning.dart';
import '../../../../services/theme_service.dart';
import '../../../../utils/clipboard_helper.dart';
import 'warning_severity_theme.dart';
import '../../../../utils/conflict_detection.dart';
import '../../../../models/task.dart';

/// Painel lateral de alertas da tarefa (layout referência: Task Alert Side Panel).
/// Header com ícone + título + subtítulo (tarefa), lista de cards por warning,
/// mensagem "Não há outros alertas pendentes" e rodapé com ações.
/// [debugTaskId], [debugTaskStatus], [debugTaskStatusId]: opcionais para exibir bloco Debug.
class WarningsDetailPanel extends StatelessWidget {
  final String taskTarefaLabel;
  final List<TaskWarning> warnings;
  final Task? task; // tarefa atual para enriquecer conflitos
  final List<Task>? allTasks; // lista completa para resolução pai/filhos
  final VoidCallback? onClose;
  final VoidCallback? onUpdateStatus;
  final VoidCallback? onAdjustDates;
  final VoidCallback? onSnooze;
  final String? debugTaskId;
  final String? debugTaskStatus;
  final String? debugTaskStatusId;

  const WarningsDetailPanel({
    super.key,
    required this.taskTarefaLabel,
    required this.warnings,
    this.task,
    this.allTasks,
    this.onClose,
    this.onUpdateStatus,
    this.onAdjustDates,
    this.onSnooze,
    this.debugTaskId,
    this.debugTaskStatus,
    this.debugTaskStatusId,
  });

  static const double _panelMaxWidth = 448;
  static const double _claroMobileMaxWidth = 480;

  static bool _isClaroMobile(BuildContext context) {
    return ThemeService.getCurrentTheme() == AppTheme.light &&
        MediaQuery.sizeOf(context).width <= _claroMobileMaxWidth;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isClaroMobile = _isClaroMobile(context);
    final bg = isDark ? const Color(0xFF111827) : const Color(0xFFF9FAFB);
    final surface = isDark ? const Color(0xFF1F2937) : Colors.white;
    final borderColor = isDark
        ? const Color(0xFF374151)
        : const Color(0xFFE5E7EB);
    final primaryColor = const Color(0xFF1A56DB);

    return Container(
      constraints: const BoxConstraints(maxWidth: _panelMaxWidth),
      decoration: BoxDecoration(color: bg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(context, borderColor, isClaroMobile: isClaroMobile),
          Flexible(
            child: SingleChildScrollView(
              padding: isClaroMobile
                  ? const EdgeInsets.symmetric(horizontal: 16, vertical: 16)
                  : const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 0),
                  ...warnings.map(
                    (w) => _WarningCard(
                      warning: w,
                      isClaroMobile: isClaroMobile,
                    ),
                  ),
                  SizedBox(height: isClaroMobile ? 12 : 24),
                  if (debugTaskId != null ||
                      debugTaskStatus != null ||
                      debugTaskStatusId != null)
                    _buildDebugSection(context),
                  _buildNoOtherAlerts(theme, isClaroMobile: isClaroMobile),
                ],
              ),
            ),
          ),
          _buildFooter(
            context,
            borderColor,
            bg,
            primaryColor,
            surface,
            isClaroMobile: isClaroMobile,
          ),
        ],
      ),
    );
  }

  /// Monta um bloco adicional quando for conflito de executores (W3),
  /// usando a mesma lógica do Gantt para listar TODOS os executores em conflito,
  /// agrupados por dia do período de execução da tarefa.
  Widget? _buildConflictEnrichment(BuildContext context) {
    if (warnings.isEmpty) return null;
    // Encontrar primeiro warning W3 (conflito de executor)
    final w = warnings.firstWhere(
      (x) =>
          x.warningCode.toUpperCase().startsWith('W3') ||
          x.message.toLowerCase().contains('conflito de executor'),
      orElse: () => const TaskWarning(
        taskId: '',
        warningCode: '',
        severity: 'LOW',
        message: '',
        fixHint: '',
      ),
    );
    if (w.taskId.isEmpty) return null;
    if (task == null || allTasks == null || allTasks!.isEmpty) return null;
    final execIds = ConflictDetection.getExecutorIdsForTask(task!);
    if (execIds.isEmpty) return null;

    // Mapa id->nome para exibição
    final idToName = <String, String>{};
    for (final t in allTasks!) {
      for (final ep in t.executorPeriods) {
        if (ep.executorId.trim().isNotEmpty &&
            ep.executorNome.trim().isNotEmpty) {
          idToName[ep.executorId.trim()] = ep.executorNome.trim();
          idToName[ep.executorNome.trim()] = ep.executorNome.trim();
        }
      }
      for (final name in t.executores) {
        if (name.trim().isNotEmpty) idToName[name.trim()] = name.trim();
      }
      if (t.executor.isNotEmpty) {
        for (final name in t.executor.split(',')) {
          if (name.trim().isNotEmpty) idToName[name.trim()] = name.trim();
        }
      }
    }

    // Descobrir o range de execução (somente EXECUCAO)
    DateTime? minStart;
    DateTime? maxEnd;
    for (final ep in task!.executorPeriods) {
      for (final p in ep.periods) {
        if (p.tipoPeriodo.toUpperCase() != 'EXECUCAO') continue;
        minStart = (minStart == null || p.dataInicio.isBefore(minStart))
            ? p.dataInicio
            : minStart;
        maxEnd = (maxEnd == null || p.dataFim.isAfter(maxEnd))
            ? p.dataFim
            : maxEnd;
      }
    }
    if (minStart == null || maxEnd == null) {
      for (final s in task!.ganttSegments) {
        if (s.tipoPeriodo.toUpperCase() != 'EXECUCAO') continue;
        minStart = (minStart == null || s.dataInicio.isBefore(minStart))
            ? s.dataInicio
            : minStart;
        maxEnd = (maxEnd == null || s.dataFim.isAfter(maxEnd))
            ? s.dataFim
            : maxEnd;
      }
    }
    if (minStart == null || maxEnd == null) return null;

    // Coletar conflitos por dia → nome → descrições
    final dayToNameToDescs = <DateTime, Map<String, List<String>>>{};
    var current = DateTime(minStart.year, minStart.month, minStart.day);
    final endDay = DateTime(maxEnd.year, maxEnd.month, maxEnd.day);
    while (!current.isAfter(endDay)) {
      final namesToDescs = <String, List<String>>{};
      for (final id in execIds) {
        if (!ConflictDetection.hasConflictOnDayForExecutor(
          allTasks!,
          current,
          id,
        )) {
          continue;
        }
        final descs = ConflictDetection.getConflictDescriptionsForDay(
          allTasks!,
          current,
          id,
          allTasks: allTasks!,
        )..sort();
        if (descs.isEmpty) continue;
        final display = _displayName(idToName, id);
        if (display.isEmpty) continue;
        namesToDescs[display] = descs;
      }
      if (namesToDescs.isNotEmpty) {
        dayToNameToDescs[current] = namesToDescs;
      }
      current = current.add(const Duration(days: 1));
    }
    if (dayToNameToDescs.isEmpty) return null;

    // Renderização: título + blocos por dia + bullets por executor
    final theme = Theme.of(context);
    final daysSorted = dayToNameToDescs.keys.toList()..sort();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'EXECUTORES EM CONFLITO',
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.onSurfaceVariant,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          // Resumo: total de dias e chips com contagem de executores por dia
          Text(
            '${daysSorted.length} dia(s) com conflito',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final d in daysSorted)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: theme.colorScheme.outline.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    '${_formatDate(d)} · ${dayToNameToDescs[d]!.length} exec',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          ...daysSorted.map((d) {
            final entries = dayToNameToDescs[d]!.entries.toList()
              ..sort((a, b) => a.key.compareTo(b.key));
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _formatDate(d),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  ...entries.map(
                    (e) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 1),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('• '),
                          Expanded(
                            child: Text(
                              '${e.key}: ${e.value.join(' ; ')}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurface,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  String _displayName(Map<String, String> idToName, String idOrName) {
    final t = idOrName.trim();
    if (t.isEmpty) return '';
    // Se for UUID e existir mapeamento, usa nome; caso contrário, usa o próprio valor
    final uuidRegex = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    );
    if (uuidRegex.hasMatch(t)) return idToName[t] ?? '';
    return idToName[t] ?? t;
  }

  String _formatDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Widget _buildHeader(
    BuildContext context,
    Color borderColor, {
    required bool isClaroMobile,
  }) {
    final theme = Theme.of(context);
    return Container(
      padding: isClaroMobile
          ? const EdgeInsets.fromLTRB(16, 16, 12, 16)
          : const EdgeInsets.fromLTRB(24, 20, 24, 20),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 32,
            height: 32,
            child: Icon(
              Icons.warning_amber_rounded,
              color: isClaroMobile ? Colors.amber.shade700 : Colors.amber,
              size: 28,
            ),
          ),
          SizedBox(width: isClaroMobile ? 12 : 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Alertas da tarefa',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                if (taskTarefaLabel.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  SelectableText(
                    taskTarefaLabel,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                      height: 1.3,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onClose != null) ...[
            if (isClaroMobile) const SizedBox(width: 4),
            IconButton(
              onPressed: onClose,
              icon: const Icon(Icons.close),
              style: isClaroMobile
                  ? IconButton.styleFrom(
                      foregroundColor: theme.colorScheme.onSurface,
                      backgroundColor: Colors.white,
                      side: BorderSide(color: borderColor),
                      minimumSize: const Size(48, 48),
                      tapTargetSize: MaterialTapTargetSize.padded,
                    )
                  : IconButton.styleFrom(
                      foregroundColor: theme.colorScheme.onSurfaceVariant,
                    ),
              tooltip: 'Fechar',
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDebugSection(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: false,
          tilePadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          childrenPadding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
          leading: Icon(
            Icons.bug_report_outlined,
            size: 20,
            color: theme.colorScheme.outline,
          ),
          title: Text(
            'Debug (tarefa na lista do app)',
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.outline,
              fontWeight: FontWeight.w600,
            ),
          ),
          children: [
            _DebugRow(label: 'task.id', value: debugTaskId ?? '—'),
            _DebugRow(
              label: 'task.status (código)',
              value: debugTaskStatus ?? '—',
            ),
            _DebugRow(
              label: 'task.statusId (UUID)',
              value: debugTaskStatusId ?? '—',
            ),
            const SizedBox(height: 8),
            Text(
              'W5 só deve aparecer se status = PROG. Se status = RPGR aqui mas o alerta mostra PROG, o banco ainda tem PROG (salve de novo). Se statusId aponta para RPGR mas status = PROG, ao salvar o app envia status=RPGR.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.outline,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoOtherAlerts(
    ThemeData theme, {
    required bool isClaroMobile,
  }) {
    final mutedColor = isClaroMobile
        ? theme.colorScheme.onSurfaceVariant
        : theme.colorScheme.outline;
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: isClaroMobile ? 20 : 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.check_circle_outline,
              size: 40,
              color: mutedColor.withValues(alpha: 0.7),
            ),
            const SizedBox(height: 8),
            Text(
              'Não há outros alertas pendentes para esta tarefa.',
              style: theme.textTheme.bodySmall?.copyWith(color: mutedColor),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFooter(
    BuildContext context,
    Color borderColor,
    Color bg,
    Color primaryColor,
    Color surface, {
    required bool isClaroMobile,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final footerBg = isDark
        ? const Color(0xFF1F2937).withValues(alpha: 0.5)
        : const Color(0xFFF9FAFB);

    final buttonsColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: () {
            onUpdateStatus?.call();
            if (onUpdateStatus == null) onClose?.call();
          },
          icon: const Icon(Icons.edit_outlined, size: 20),
          label: Text(
            'Atualizar Status',
            textAlign: isClaroMobile ? TextAlign.center : null,
          ),
          style: FilledButton.styleFrom(
            backgroundColor: primaryColor,
            foregroundColor: Colors.white,
            minimumSize: isClaroMobile ? const Size(0, 48) : null,
            tapTargetSize: isClaroMobile ? MaterialTapTargetSize.padded : null,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
        SizedBox(height: isClaroMobile ? 8 : 12),
        OutlinedButton.icon(
          onPressed: () {
            onAdjustDates?.call();
            if (onAdjustDates == null) onClose?.call();
          },
          icon: const Icon(Icons.calendar_today_outlined, size: 20),
          label: Text(
            'Ajustar Datas',
            textAlign: isClaroMobile ? TextAlign.center : null,
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: isClaroMobile ? theme.colorScheme.onSurface : null,
            backgroundColor: isClaroMobile ? surface : null,
            side: isClaroMobile ? BorderSide(color: borderColor) : null,
            minimumSize: isClaroMobile ? const Size(0, 48) : null,
            tapTargetSize: isClaroMobile ? MaterialTapTargetSize.padded : null,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
        SizedBox(height: isClaroMobile ? 8 : 12),
        TextButton(
          onPressed: () {
            onSnooze?.call();
            onClose?.call();
          },
          style: isClaroMobile
              ? TextButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  tapTargetSize: MaterialTapTargetSize.padded,
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 16,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                )
              : null,
          child: Text(
            'Ignorar este alerta (Snooze)',
            textAlign: isClaroMobile ? TextAlign.center : null,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );

    return Container(
      padding: isClaroMobile
          ? const EdgeInsets.fromLTRB(16, 12, 16, 12)
          : const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: footerBg,
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: isClaroMobile
          ? SafeArea(top: false, child: buttonsColumn)
          : buttonsColumn,
    );
  }
}

class _WarningCard extends StatefulWidget {
  final TaskWarning warning;
  final bool isClaroMobile;

  const _WarningCard({required this.warning, this.isClaroMobile = false});

  @override
  State<_WarningCard> createState() => _WarningCardState();
}

class _WarningCardState extends State<_WarningCard> {
  bool _expanded = true;

  static Color _claroBadgeTextColor(String severity, Color fallbackColor) {
    switch (severity) {
      case 'HIGH':
        return Colors.red.shade800;
      case 'MEDIUM':
        return const Color(0xFF9A3412);
      case 'LOW':
        return const Color(0xFF92400E);
      default:
        return fallbackColor;
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.warning;
    final severity = w.severity.toUpperCase();
    final isExecConflict =
        w.warningCode.toUpperCase().startsWith('W3') ||
        w.message.toLowerCase().contains('conflito de executor');
    final isFleetConflict =
        w.message.toLowerCase().contains('conflito de frota') ||
        w.warningCode.toUpperCase().contains('FROTA');
    final color = WarningSeverityTheme.colorForSeverity(w.severity);
    final bgColor = WarningSeverityTheme.backgroundColorForSeverity(w.severity);
    final severityLabel = WarningSeverityTheme.labelForSeverity(w.severity);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isClaroMobile = widget.isClaroMobile;

    Color borderColor;
    Color cardBg;
    if (severity == 'HIGH') {
      borderColor = isDark ? Colors.red.shade900 : Colors.red.shade200;
      cardBg = isDark
          ? Colors.red.shade900.withValues(alpha: 0.2)
          : Colors.red.shade50.withValues(alpha: 0.5);
    } else {
      borderColor = color.withValues(alpha: 0.5);
      cardBg = bgColor;
    }

    return Padding(
      padding: EdgeInsets.only(bottom: isClaroMobile ? 16 : 24),
      child: Container(
        padding: EdgeInsets.all(isClaroMobile ? 16 : 20),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildCardHeader(
              context,
              warning: w,
              severity: severity,
              severityLabel: severityLabel,
              color: color,
              isDark: isDark,
              isClaroMobile: isClaroMobile,
            ),
            const SizedBox(height: 8),
            Text(
              w.message,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            if (_expanded) ...[
              SizedBox(height: isClaroMobile ? 16 : 24),
              Text(
                'COMO RESOLVER',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                w.fixHint,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              // Para conflitos de executores (W3) e de frota, não repetir "Dados relevantes";
              // os detalhes ricos ficam apenas no tooltip do Gantt.
              if (!isExecConflict &&
                  !isFleetConflict &&
                  w.detailsJson != null &&
                  w.detailsJson!.isNotEmpty) ...[
                SizedBox(height: isClaroMobile ? 16 : 24),
                Divider(height: 1, color: borderColor.withValues(alpha: 0.5)),
                SizedBox(height: isClaroMobile ? 12 : 16),
                Text(
                  'DADOS RELEVANTES',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    letterSpacing: 1.2,
                  ),
                ),
                SizedBox(height: isClaroMobile ? 10 : 8),
                ...w.detailsJson!.entries.map(
                  (e) => _DetailRow(
                    label: _formatKey(e.key),
                    value: e.value?.toString() ?? '',
                    isClaroMobile: isClaroMobile,
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCardHeader(
    BuildContext context, {
    required TaskWarning warning,
    required String severity,
    required String severityLabel,
    required Color color,
    required bool isDark,
    required bool isClaroMobile,
  }) {
    if (isClaroMobile) {
      final claroTextColor = _claroBadgeTextColor(severity, color);
      return InkWell(
        onTap: () => setState(() => _expanded = !_expanded),
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: severity == 'HIGH'
                              ? Colors.red.shade100
                              : color.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          warning.warningCode,
                          softWrap: true,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: claroTextColor,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: severity == 'HIGH'
                              ? Colors.red.shade700
                              : color.withValues(alpha: 0.24),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          severityLabel,
                          softWrap: true,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: severity == 'HIGH'
                                ? Colors.white
                                : claroTextColor,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 40,
                  height: 40,
                  child: Center(
                    child: Icon(
                      _expanded ? Icons.expand_less : Icons.expand_more,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return InkWell(
      onTap: () => setState(() => _expanded = !_expanded),
      borderRadius: BorderRadius.circular(8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: severity == 'HIGH'
                  ? (isDark ? Colors.red.shade900 : Colors.red.shade100)
                  : color.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              warning.warningCode,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: severity == 'HIGH'
                    ? (isDark ? Colors.red.shade200 : Colors.red.shade700)
                    : color,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: severity == 'HIGH'
                  ? Colors.red.shade500
                  : color.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              severityLabel,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: severity == 'HIGH' ? Colors.white : color,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const Spacer(),
          Icon(
            _expanded ? Icons.expand_less : Icons.expand_more,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }

  static String _formatKey(String key) {
    return key
        .replaceAllMapped(
          RegExp(r'_([a-z])'),
          (Match m) => ' ${m.group(1)!.toUpperCase()}',
        )
        .replaceFirstMapped(
          RegExp(r'^.'),
          (Match m) => m.group(0)!.toUpperCase(),
        );
  }
}

class _DebugRow extends StatelessWidget {
  final String label;
  final String value;

  const _DebugRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.outline,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: theme.textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatefulWidget {
  final String label;
  final String value;
  final bool isClaroMobile;

  const _DetailRow({
    required this.label,
    required this.value,
    this.isClaroMobile = false,
  });

  @override
  State<_DetailRow> createState() => _DetailRowState();
}

class _DetailRowState extends State<_DetailRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = const Color(0xFF1A56DB);

    if (widget.isClaroMobile) {
      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.label,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    widget.value,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              onPressed: () {
                ClipboardHelper.copyAndNotify(
                  context,
                  widget.value,
                  successMessage: 'Copiado',
                  duration: const Duration(seconds: 1),
                );
              },
              icon: Icon(Icons.copy_outlined, size: 20, color: primaryColor),
              style: IconButton.styleFrom(
                padding: const EdgeInsets.all(12),
                minimumSize: const Size(48, 48),
                tapTargetSize: MaterialTapTargetSize.padded,
                backgroundColor: primaryColor.withValues(alpha: 0.08),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              tooltip: 'Copiar',
            ),
          ],
        ),
      );
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                widget.label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Flexible(
                    child: SelectableText(
                      widget.value,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w500,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  AnimatedOpacity(
                    opacity: _hover ? 1 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: IconButton(
                      onPressed: () {
                        ClipboardHelper.copyAndNotify(
                          context,
                          widget.value,
                          successMessage: 'Copiado',
                          duration: const Duration(seconds: 1),
                        );
                      },
                      icon: Icon(
                        Icons.copy_outlined,
                        size: 18,
                        color: primaryColor,
                      ),
                      style: IconButton.styleFrom(
                        padding: const EdgeInsets.all(4),
                        minimumSize: const Size(32, 32),
                        backgroundColor: _hover
                            ? primaryColor.withValues(alpha: 0.1)
                            : null,
                      ),
                      tooltip: 'Copiar',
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
