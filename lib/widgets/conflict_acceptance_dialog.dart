import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../design_system/taskflow_design_system.dart';
import '../models/task.dart';
import '../services/conflict_service.dart';
import '../services/theme_service.dart';

bool _isLightThemeActive(BuildContext context) {
  if (ThemeService.getCurrentTheme() != AppTheme.light) return false;
  final theme = Theme.of(context);
  if (theme.brightness != Brightness.light) return false;
  if (theme.colorScheme.primary == ThemeService.axiaBlue) return false;
  return true;
}

Widget _buildLightResourceHeader({
  required String badgeLabel,
  required bool isFrota,
  required String resourceName,
  required TFSemanticColors colors,
  required TFTypography typography,
  required bool wrapHeader,
}) {
  final badge = Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: isFrota ? TFPrimitiveColors.slate900 : TFPrimitiveColors.red700,
      borderRadius: TFRadius.borderRadiusXs,
    ),
    child: Text(
      badgeLabel,
      style: typography.micro.copyWith(
        color: Colors.white,
        fontWeight: FontWeight.bold,
      ),
    ),
  );

  final nameText = Text(
    resourceName,
    softWrap: true,
    style: typography.bodyMedium.copyWith(
      fontWeight: FontWeight.bold,
      color: colors.textPrimary,
    ),
  );

  if (wrapHeader) {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [badge, nameText],
    );
  }

  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 1),
        child: badge,
      ),
      const SizedBox(width: 8),
      Expanded(child: nameText),
    ],
  );
}

/// Candidato a aceite de conflito (um recurso específico em colisão entre duas tarefas).
class ConflictAcceptanceCandidate {
  final String resourceType; // 'EXECUTOR' | 'FROTA'
  final String resourceId;
  final String resourceNome;
  final String taskIdA;
  final String taskIdB;
  final String otherTaskDescription;

  const ConflictAcceptanceCandidate({
    required this.resourceType,
    required this.resourceId,
    required this.resourceNome,
    required this.taskIdA,
    required this.taskIdB,
    required this.otherTaskDescription,
  });

  ConflictAcceptanceDraft toDraft() => ConflictAcceptanceDraft(
        resourceType: resourceType,
        resourceId: resourceId,
        resourceNome: resourceNome,
        taskIdA: taskIdA,
        taskIdB: taskIdB,
      );
}

class ConflictAcceptanceResult {
  final List<ConflictAcceptanceCandidate> selected;
  final String? reason;

  const ConflictAcceptanceResult({
    required this.selected,
    this.reason,
  });
}

/// Modal para confirmar aceite de conflito(s) de executor e/ou frota entre pares de tarefas.
class ConflictAcceptanceDialog extends StatefulWidget {
  final String currentTaskTitle;
  final DateTime day;
  final List<ConflictAcceptanceCandidate> candidates;

  const ConflictAcceptanceDialog({
    super.key,
    required this.currentTaskTitle,
    required this.day,
    required this.candidates,
  });

  static Future<ConflictAcceptanceResult?> show(
    BuildContext context, {
    required String currentTaskTitle,
    required DateTime day,
    required List<ConflictAcceptanceCandidate> candidates,
  }) {
    return showDialog<ConflictAcceptanceResult>(
      context: context,
      builder: (_) => ConflictAcceptanceDialog(
        currentTaskTitle: currentTaskTitle,
        day: day,
        candidates: candidates,
      ),
    );
  }

  @override
  State<ConflictAcceptanceDialog> createState() => _ConflictAcceptanceDialogState();
}

class _ConflictAcceptanceDialogState extends State<ConflictAcceptanceDialog> {
  late final List<bool> _selected;
  final _reasonController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selected = List<bool>.filled(widget.candidates.length, true);
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  void _confirmSelection() {
    final chosen = <ConflictAcceptanceCandidate>[];
    for (var i = 0; i < widget.candidates.length; i++) {
      if (_selected[i]) chosen.add(widget.candidates[i]);
    }
    Navigator.of(context).pop(
      ConflictAcceptanceResult(
        selected: chosen,
        reason: _reasonController.text.trim().isEmpty
            ? null
            : _reasonController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dayStr =
        '${widget.day.day.toString().padLeft(2, '0')}/${widget.day.month.toString().padLeft(2, '0')}/${widget.day.year}';
    final anySelected = _selected.any((v) => v);

    if (!_isLightThemeActive(context)) {
      return _buildLegacyDialog(context, dayStr, anySelected);
    }

    return _buildLightDialog(context, dayStr, anySelected);
  }

  Widget _buildLightDialog(
    BuildContext context,
    String dayStr,
    bool anySelected,
  ) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return LayoutBuilder(
      builder: (context, constraints) {
        final mediaSize = MediaQuery.sizeOf(context);
        final availableWidth =
            constraints.hasBoundedWidth ? constraints.maxWidth : mediaSize.width;
        final textScale = MediaQuery.textScalerOf(context).scale(1.0);
        final isCompact = availableWidth < 520;
        final isConstrainedText = isCompact || textScale >= 1.3;

        final insetHorizontal = availableWidth < 340
            ? spacing.sm
            : (isCompact ? spacing.md : spacing.xxl);
        final insetVertical = isCompact ? spacing.md : spacing.xxl;
        final horizontalPadding = isCompact ? spacing.lg : spacing.xxl;
        final maxInnerWidth = math.max(
          0.0,
          availableWidth - (insetHorizontal * 2) - (horizontalPadding * 2),
        );
        final contentWidth =
            isCompact ? maxInnerWidth : math.min(540.0, maxInnerWidth);
        final confirmButtonInnerMaxWidth =
            math.max(120.0, maxInnerWidth - (spacing.lg * 2));

        return AlertDialog(
          backgroundColor: colors.surface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: TFRadius.borderRadiusLg,
            side: BorderSide(color: colors.borderDefault),
          ),
          insetPadding: EdgeInsets.symmetric(
            horizontal: insetHorizontal,
            vertical: insetVertical,
          ),
          titlePadding: EdgeInsets.fromLTRB(
            horizontalPadding,
            isCompact ? spacing.lg : spacing.xl,
            horizontalPadding,
            spacing.sm,
          ),
          contentPadding: EdgeInsets.fromLTRB(
            horizontalPadding,
            spacing.sm,
            horizontalPadding,
            spacing.md,
          ),
          actionsPadding: EdgeInsets.fromLTRB(
            horizontalPadding,
            spacing.xs,
            horizontalPadding,
            isCompact ? spacing.md : spacing.lg,
          ),
          actionsOverflowButtonSpacing: spacing.sm,
          title: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Icon(
                  Icons.check_circle_outline,
                  color: TFPrimitiveColors.green700,
                ),
              ),
              SizedBox(width: spacing.sm),
              Expanded(
                child: Text(
                  'Aceitar Conflito de Agenda',
                  softWrap: true,
                  style: typography.sectionTitle.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: contentWidth,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ao aceitar, o conflito deixará de aparecer para os recursos selecionados apenas entre as tarefas abaixo (novos conflitos com outras tarefas continuarão sendo alertados).',
                    style: typography.bodyMedium.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                  SizedBox(height: spacing.sm + spacing.xxs),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(spacing.sm + spacing.xxs),
                    decoration: BoxDecoration(
                      color: colors.surfaceSecondary,
                      borderRadius: TFRadius.borderRadiusSm,
                      border: Border.all(color: colors.borderSubtle),
                    ),
                    child: Text(
                      'Tarefa: ${widget.currentTaskTitle}\nDia referência: $dayStr',
                      softWrap: true,
                      style: typography.labelMedium.copyWith(
                        color: colors.textPrimary,
                        height: 1.35,
                      ),
                    ),
                  ),
                  SizedBox(height: spacing.md),
                  Text(
                    'Conflitos a aceitar:',
                    style: typography.bodyMedium.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colors.textPrimary,
                    ),
                  ),
                  SizedBox(height: spacing.xs + spacing.xxs),
                  ListTileTheme(
                    data: ListTileThemeData(
                      horizontalTitleGap: isCompact ? spacing.sm : spacing.md,
                      minLeadingWidth: 0,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(widget.candidates.length, (i) {
                        final c = widget.candidates[i];
                        final isFrota = c.resourceType == 'FROTA';
                        final isSelected = _selected[i];
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: i == widget.candidates.length - 1
                                ? 0
                                : spacing.sm,
                          ),
                          child: Material(
                            color: isSelected
                                ? Color.alphaBlend(
                                    colors.successBackground
                                        .withValues(alpha: 0.35),
                                    colors.surface,
                                  )
                                : colors.surface,
                            shape: RoundedRectangleBorder(
                              borderRadius: TFRadius.borderRadiusSm,
                              side: BorderSide(
                                color: isSelected
                                    ? TFPrimitiveColors.green700
                                        .withValues(alpha: 0.4)
                                    : colors.borderSubtle,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: CheckboxListTile(
                              value: isSelected,
                              onChanged: (v) =>
                                  setState(() => _selected[i] = v ?? false),
                              activeColor: TFPrimitiveColors.green700,
                              checkColor: Colors.white,
                              dense: true,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: isCompact ? spacing.xs : spacing.sm,
                                vertical: spacing.xs,
                              ),
                              controlAffinity: ListTileControlAffinity.leading,
                              title: _buildLightResourceHeader(
                                badgeLabel: isFrota ? 'FROTA' : 'EXECUTOR',
                                isFrota: isFrota,
                                resourceName: c.resourceNome,
                                colors: colors,
                                typography: typography,
                                wrapHeader: isConstrainedText,
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  'Entre esta tarefa ↔ ${c.otherTaskDescription}\n(O conflito será suprimido em ambas as tarefas)',
                                  softWrap: true,
                                  style: typography.bodySmall.copyWith(
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                  SizedBox(height: spacing.md),
                  TextField(
                    controller: _reasonController,
                    minLines: 2,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: 'Justificativa (opcional)',
                      hintText:
                          'Ex.: Atendimento simultâneo autorizado na mesma subestação',
                      hintMaxLines: 3,
                      border: const OutlineInputBorder(),
                      isDense: true,
                      filled: true,
                      fillColor: colors.surface,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(
                foregroundColor: colors.textSecondary,
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.md,
                  vertical: spacing.sm + spacing.xxs,
                ),
              ),
              child: const Text(
                'Cancelar',
                softWrap: true,
                textAlign: TextAlign.center,
              ),
            ),
            ElevatedButton(
              onPressed: anySelected ? _confirmSelection : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: TFPrimitiveColors.green700,
                foregroundColor: Colors.white,
                disabledBackgroundColor: colors.disabled,
                disabledForegroundColor: colors.textDisabled,
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.lg,
                  vertical: spacing.sm + spacing.xxs,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: TFRadius.borderRadiusSm,
                ),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: confirmButtonInnerMaxWidth,
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.check, size: 18),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Confirmar Aceite',
                        softWrap: true,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildLegacyDialog(
    BuildContext context,
    String dayStr,
    bool anySelected,
  ) {
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.check_circle_outline, color: Colors.green[700]),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Aceitar Conflito de Agenda',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 540,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ao aceitar, o conflito deixará de aparecer para os recursos selecionados apenas entre as tarefas abaixo (novos conflitos com outras tarefas continuarão sendo alertados).',
                style: TextStyle(fontSize: 13, color: Colors.grey[700]),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey[300]!),
                ),
                child: Text(
                  'Tarefa: ${widget.currentTaskTitle}\nDia referência: $dayStr',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Conflitos a aceitar:',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              ...List.generate(widget.candidates.length, (i) {
                final c = widget.candidates[i];
                final isFrota = c.resourceType == 'FROTA';
                return CheckboxListTile(
                  value: _selected[i],
                  onChanged: (v) => setState(() => _selected[i] = v ?? false),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: isFrota
                              ? (Theme.of(context).brightness == Brightness.dark
                                  ? const Color(0xFF334155)
                                  : Colors.black87)
                              : Colors.red[700],
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          isFrota ? 'FROTA' : 'EXECUTOR',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          c.resourceNome,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      'Entre esta tarefa ↔ ${c.otherTaskDescription}\n(O conflito será suprimido em ambas as tarefas)',
                      style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 12),
              TextField(
                controller: _reasonController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Justificativa (opcional)',
                  hintText: 'Ex.: Atendimento simultâneo autorizado na mesma subestação',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        ElevatedButton.icon(
          onPressed: anySelected ? _confirmSelection : null,
          icon: const Icon(Icons.check, size: 18),
          label: const Text('Confirmar Aceite'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green[700],
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}

/// Modal para visualizar e revogar aceites de conflito ativos.
class ConflictAcceptancesListDialog extends StatefulWidget {
  final List<ConflictAcceptance> acceptances;
  final List<Task> allTasks;
  final Future<void> Function(ConflictAcceptance acceptance) onRevoke;

  const ConflictAcceptancesListDialog({
    super.key,
    required this.acceptances,
    required this.allTasks,
    required this.onRevoke,
  });

  static Future<void> show(
    BuildContext context, {
    required List<ConflictAcceptance> acceptances,
    required List<Task> allTasks,
    required Future<void> Function(ConflictAcceptance acceptance) onRevoke,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => ConflictAcceptancesListDialog(
        acceptances: acceptances,
        allTasks: allTasks,
        onRevoke: onRevoke,
      ),
    );
  }

  @override
  State<ConflictAcceptancesListDialog> createState() => _ConflictAcceptancesListDialogState();
}

class _ConflictAcceptancesListDialogState extends State<ConflictAcceptancesListDialog> {
  late List<ConflictAcceptance> _items;
  String? _revokingId;
  String? _revokeError;

  @override
  void initState() {
    super.initState();
    _items = List<ConflictAcceptance>.from(widget.acceptances);
  }

  @override
  void didUpdateWidget(covariant ConflictAcceptancesListDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.acceptances != widget.acceptances) {
      _items = List<ConflictAcceptance>.from(widget.acceptances);
      _revokeError = null;
    }
  }

  String _taskLabel(String taskId) {
    for (final t in widget.allTasks) {
      if (t.id == taskId) {
        final local = t.locais.isNotEmpty ? '${t.locais.join(', ')} — ' : '';
        return '$local${t.tarefa}';
      }
    }
    return 'Tarefa ${taskId.length > 8 ? taskId.substring(0, 8) : taskId}';
  }

  Future<void> _handleRevoke(ConflictAcceptance acceptance) async {
    if (_revokingId != null) return;
    setState(() {
      _revokingId = acceptance.id;
      _revokeError = null;
    });
    try {
      await widget.onRevoke(acceptance);
      if (mounted) {
        setState(() {
          _items.removeWhere((item) => item.id == acceptance.id);
          _revokingId = null;
        });
      }
    } catch (e) {
      debugPrint('Erro ao revogar aceite de conflito ${acceptance.id}: $e');
      if (mounted) {
        setState(() {
          _revokingId = null;
          _revokeError = 'Não foi possível revogar o aceite. Tente novamente.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isLightThemeActive(context)) {
      return _buildLegacyDialog(context);
    }

    return _buildLightDialog(context);
  }

  Widget _buildLightDialog(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    return LayoutBuilder(
      builder: (context, constraints) {
        final mediaSize = MediaQuery.sizeOf(context);
        final availableWidth =
            constraints.hasBoundedWidth ? constraints.maxWidth : mediaSize.width;
        final availableHeight = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : mediaSize.height;
        final textScale = MediaQuery.textScalerOf(context).scale(1.0);
        final isCompact = availableWidth < 560;
        final isConstrainedText = isCompact || textScale >= 1.3;

        final insetHorizontal = availableWidth < 340
            ? spacing.sm
            : (isCompact ? spacing.md : spacing.xxl);
        final insetVertical = isCompact ? spacing.md : spacing.xxl;
        final horizontalPadding = isCompact ? spacing.lg : spacing.xxl;
        final maxInnerWidth = math.max(
          0.0,
          availableWidth - (insetHorizontal * 2) - (horizontalPadding * 2),
        );
        final contentWidth =
            isCompact ? maxInnerWidth : math.min(620.0, maxInnerWidth);
        final maxListHeight = math.min(
          400.0,
          math.max(160.0, availableHeight * (isCompact ? 0.50 : 0.55)),
        );
        final contentHeight = _items.isEmpty
            ? math.min(180.0, maxListHeight)
            : maxListHeight;
        final revokeButtonInnerMaxWidth = isConstrainedText
            ? math.max(
                100.0,
                contentWidth -
                    (spacing.md * 2) -
                    ((spacing.sm + spacing.xs) * 2),
              )
            : math.max(100.0, contentWidth * 0.35);

        return AlertDialog(
          backgroundColor: colors.surface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: TFRadius.borderRadiusLg,
            side: BorderSide(color: colors.borderDefault),
          ),
          insetPadding: EdgeInsets.symmetric(
            horizontal: insetHorizontal,
            vertical: insetVertical,
          ),
          titlePadding: EdgeInsets.fromLTRB(
            horizontalPadding,
            isCompact ? spacing.lg : spacing.xl,
            horizontalPadding,
            spacing.sm,
          ),
          contentPadding: EdgeInsets.fromLTRB(
            horizontalPadding,
            spacing.sm,
            horizontalPadding,
            spacing.md,
          ),
          actionsPadding: EdgeInsets.fromLTRB(
            horizontalPadding,
            spacing.xs,
            horizontalPadding,
            isCompact ? spacing.md : spacing.lg,
          ),
          title: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Icon(
                  Icons.fact_check_outlined,
                  color: TFPrimitiveColors.green700,
                ),
              ),
              SizedBox(width: spacing.sm),
              Expanded(
                child: Text(
                  'Conflitos Aceitos (${_items.length})',
                  softWrap: true,
                  style: typography.sectionTitle.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: contentWidth,
            height: contentHeight,
            child: _items.isEmpty
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_revokeError != null)
                        Container(
                          key: const Key('conflict_revoke_error_banner'),
                          margin: EdgeInsets.only(bottom: spacing.sm),
                          padding: EdgeInsets.symmetric(
                            horizontal: spacing.md,
                            vertical: spacing.sm,
                          ),
                          decoration: BoxDecoration(
                            color: colors.dangerBackground,
                            borderRadius: TFRadius.borderRadiusSm,
                            border: Border.all(color: colors.danger),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.error_outline, size: 18, color: colors.danger),
                              SizedBox(width: spacing.xs),
                              Expanded(
                                child: Text(
                                  _revokeError!,
                                  style: typography.caption.copyWith(
                                    color: colors.danger,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      Padding(
                        padding: EdgeInsets.all(spacing.md),
                        child: Text(
                          'Nenhum conflito aceito no momento.',
                          textAlign: TextAlign.center,
                          style: typography.bodyMedium.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  )
                : ListView.separated(
                    itemCount: _items.length + (_revokeError != null ? 1 : 0),
                    separatorBuilder: (_, _) => SizedBox(height: spacing.sm),
                    itemBuilder: (ctx, i) {
                      if (_revokeError != null && i == _items.length) {
                        return Container(
                          key: const Key('conflict_revoke_error_banner'),
                          padding: EdgeInsets.symmetric(
                            horizontal: spacing.md,
                            vertical: spacing.sm,
                          ),
                          decoration: BoxDecoration(
                            color: colors.dangerBackground,
                            borderRadius: TFRadius.borderRadiusSm,
                            border: Border.all(color: colors.danger),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.error_outline, size: 18, color: colors.danger),
                              SizedBox(width: spacing.xs),
                              Expanded(
                                child: Text(
                                  _revokeError!,
                                  style: typography.caption.copyWith(
                                    color: colors.danger,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                      final a = _items[i];
                      final isFrota = a.resourceType == 'FROTA';
                      final dateStr =
                          '${a.acceptedAt.day.toString().padLeft(2, '0')}/${a.acceptedAt.month.toString().padLeft(2, '0')}/${a.acceptedAt.year}';
                      final isRevoking = _revokingId == a.id;

                      final resourceHeader = _buildLightResourceHeader(
                        badgeLabel: a.resourceType,
                        isFrota: isFrota,
                        resourceName: a.resourceNome.isNotEmpty
                            ? a.resourceNome
                            : a.resourceId,
                        colors: colors,
                        typography: typography,
                        wrapHeader: isConstrainedText,
                      );

                      final detailsColumn = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '• ${_taskLabel(a.taskIdA)}',
                            softWrap: true,
                            style: typography.bodySmall.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                          SizedBox(height: spacing.xxs),
                          Text(
                            '• ${_taskLabel(a.taskIdB)}',
                            softWrap: true,
                            style: typography.bodySmall.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                          if (a.reason != null && a.reason!.trim().isNotEmpty)
                            Padding(
                              padding: EdgeInsets.only(top: spacing.xs),
                              child: Text(
                                'Motivo: ${a.reason}',
                                softWrap: true,
                                style: typography.caption.copyWith(
                                  color: colors.textSecondary,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                          Padding(
                            padding: EdgeInsets.only(top: spacing.xs),
                            child: Text(
                              'Aceito em $dateStr${a.acceptedByName != null && a.acceptedByName!.isNotEmpty ? ' por ${a.acceptedByName}' : ''}',
                              softWrap: true,
                              style: typography.caption.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      );

                      final revokeButton = TextButton(
                        onPressed:
                            isRevoking ? null : () => _handleRevoke(a),
                        style: TextButton.styleFrom(
                          foregroundColor: TFPrimitiveColors.amber700,
                          disabledForegroundColor: colors.textDisabled,
                          padding: EdgeInsets.symmetric(
                            horizontal: spacing.sm + spacing.xs,
                            vertical: spacing.sm,
                          ),
                          minimumSize: const Size(0, 40),
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: revokeButtonInnerMaxWidth,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isRevoking)
                                const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              else
                                const Icon(Icons.undo, size: 16),
                              const SizedBox(width: 6),
                              const Flexible(
                                child: Text(
                                  'Revogar',
                                  softWrap: true,
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );

                      return Material(
                        color: Color.alphaBlend(
                          colors.surfaceSecondary.withValues(alpha: 0.45),
                          colors.surface,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: TFRadius.borderRadiusSm,
                          side: BorderSide(color: colors.borderSubtle),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Padding(
                          padding: EdgeInsets.all(spacing.md),
                          child: isConstrainedText
                              ? Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    resourceHeader,
                                    SizedBox(height: spacing.xs + spacing.xxs),
                                    detailsColumn,
                                    SizedBox(height: spacing.sm),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: revokeButton,
                                    ),
                                  ],
                                )
                              : Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          resourceHeader,
                                          SizedBox(height: spacing.xs),
                                          detailsColumn,
                                        ],
                                      ),
                                    ),
                                    SizedBox(width: spacing.sm),
                                    revokeButton,
                                  ],
                                ),
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(
                foregroundColor: colors.primary,
                padding: EdgeInsets.symmetric(
                  horizontal: spacing.md,
                  vertical: spacing.sm + spacing.xxs,
                ),
              ),
              child: const Text(
                'Fechar',
                softWrap: true,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildLegacyDialog(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.fact_check_outlined, color: Colors.green[700]),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Conflitos Aceitos (${_items.length})',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 620,
        height: 400,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_revokeError != null)
              Container(
                key: const Key('conflict_revoke_error_banner'),
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade400),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, size: 18, color: Colors.red.shade400),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _revokeError!,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.red.shade300,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: _items.isEmpty
                  ? const Center(child: Text('Nenhum conflito aceito no momento.'))
                  : ListView.separated(
                      itemCount: _items.length,
                      separatorBuilder: (_, _) => const Divider(height: 12),
                      itemBuilder: (ctx, i) {
                        final a = _items[i];
                        final isFrota = a.resourceType == 'FROTA';
                        final dateStr =
                            '${a.acceptedAt.day.toString().padLeft(2, '0')}/${a.acceptedAt.month.toString().padLeft(2, '0')}/${a.acceptedAt.year}';
                        final isRevoking = _revokingId == a.id;

                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: isFrota
                                      ? (Theme.of(context).brightness == Brightness.dark
                                          ? const Color(0xFF334155)
                                          : Colors.black87)
                                      : Colors.red[700],
                                  borderRadius: BorderRadius.circular(4),
                                ),
                          child: Text(
                            a.resourceType,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            a.resourceNome.isNotEmpty ? a.resourceNome : a.resourceId,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('• ${_taskLabel(a.taskIdA)}', style: const TextStyle(fontSize: 12)),
                          Text('• ${_taskLabel(a.taskIdB)}', style: const TextStyle(fontSize: 12)),
                          if (a.reason != null && a.reason!.trim().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                'Motivo: ${a.reason}',
                                style: TextStyle(fontSize: 11, color: Colors.grey[700], fontStyle: FontStyle.italic),
                              ),
                            ),
                          Text(
                            'Aceito em $dateStr${a.acceptedByName != null && a.acceptedByName!.isNotEmpty ? ' por ${a.acceptedByName}' : ''}',
                            style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    ),
                    trailing: TextButton.icon(
                      onPressed: isRevoking ? null : () => _handleRevoke(a),
                      icon: isRevoking
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.undo, size: 16, color: Colors.orange),
                      label: const Text('Revogar', style: TextStyle(color: Colors.orange)),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Fechar'),
        ),
      ],
    );
  }
}

