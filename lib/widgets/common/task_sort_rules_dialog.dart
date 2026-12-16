import 'package:flutter/material.dart';
import '../../design_system/taskflow_design_system.dart';
import '../../models/task_sort_rule.dart';
import '../../services/theme_service.dart';

/// Diálogo modal para configuração de ordenação em múltiplos níveis (sub-ordenações).
class TaskSortRulesDialog extends StatefulWidget {
  final bool isMobile;

  const TaskSortRulesDialog({
    super.key,
    this.isMobile = false,
  });

  /// Exibe o diálogo de configuração de sub-ordenações.
  static Future<bool?> show(BuildContext context, {bool isMobile = false}) {
    return showDialog<bool>(
      context: context,
      builder: (context) => TaskSortRulesDialog(isMobile: isMobile),
    );
  }

  @override
  State<TaskSortRulesDialog> createState() => _TaskSortRulesDialogState();
}

class _TaskSortRulesDialogState extends State<TaskSortRulesDialog> {
  static const String _subtitleText =
      'Defina a ordem principal e critérios secundários para desempate';

  final TaskSortService _service = TaskSortService.instance;
  late List<TaskSortRule> _rules;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _rules = List<TaskSortRule>.from(_service.rules);
    if (_rules.isEmpty) {
      _rules.add(const TaskSortRule(column: 'LOCAL', ascending: true));
    }
  }

  void _addRule() {
    final usedColumns = _rules.map((r) => r.column).toSet();
    final remainingColumns = TaskSortService.availableColumns
        .where((col) => !usedColumns.contains(col))
        .toList();

    if (remainingColumns.isNotEmpty) {
      setState(() {
        _rules.add(TaskSortRule(column: remainingColumns.first, ascending: true));
      });
    }
  }

  void _removeRule(int index) {
    if (index == 0) return; // Não permite remover o critério principal
    setState(() {
      _rules.removeAt(index);
    });
  }

  void _updateRuleColumn(int index, String newColumn) {
    setState(() {
      _rules[index] = _rules[index].copyWith(column: newColumn);
    });
  }

  void _toggleRuleDirection(int index) {
    setState(() {
      _rules[index] =
          _rules[index].copyWith(ascending: !_rules[index].ascending);
    });
  }

  void _resetToDefault() {
    setState(() {
      _rules = [const TaskSortRule(column: 'LOCAL', ascending: true)];
    });
  }

  Future<void> _applyRules() async {
    if (_isSaving) return;
    final colors = context.tfColors;
    final nav = Navigator.of(context);
    setState(() => _isSaving = true);
    try {
      await _service.saveRules(_rules);
      if (mounted) nav.pop(true);
    } catch (e) {
      debugPrint('[TaskSortRulesDialog] Erro ao salvar regras: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Não foi possível salvar a ordenação.'),
            backgroundColor: colors.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  bool _isClaroTheme(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.tfColors;
    return ThemeService.getCurrentTheme() == AppTheme.light &&
        theme.brightness == Brightness.light &&
        colors.primary != ThemeService.axiaBlue &&
        colors.background != ThemeService.axiaOffWhite;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final canAddMore = _rules.length < TaskSortService.availableColumns.length;

    final isClaro = _isClaroTheme(context);
    final mediaQuery = MediaQuery.of(context);
    final textScale = mediaQuery.textScaler.scale(1.0);
    final availableHeight =
        mediaQuery.size.height - mediaQuery.viewInsets.bottom;
    final useCompactClaro = isClaro &&
        (widget.isMobile || mediaQuery.size.width < 520 || textScale > 1.2);
    final moveSubtitleToBody = useCompactClaro &&
        (availableHeight < 560 ||
            (availableHeight < 700 && textScale >= 1.35));

    return TFModalDialog(
      title: 'Ordenação em Múltiplos Níveis',
      subtitle: moveSubtitleToBody ? null : _subtitleText,
      icon: Icons.low_priority_rounded,
      size: TFDialogSize.medium,
      content: LayoutBuilder(
        builder: (context, constraints) {
          final stackRuleControls = useCompactClaro &&
              (constraints.maxWidth < 420 || textScale > 1.2);

          return FocusTraversalGroup(
            policy: ReadingOrderTraversalPolicy(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (moveSubtitleToBody) ...[
                  Text(
                    _subtitleText,
                    style: typography.bodySmall.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // ── Banner Explicativo ──
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: colors.primary.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, size: 20, color: colors.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'O 1º critério define o agrupamento e a ordenação principal na tela. Os critérios seguintes são aplicados sucessivamente quando houver empate no critério anterior.',
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.textPrimary,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // ── Lista de Regras (Níveis) ──
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _rules.length,
                  separatorBuilder: (context, index) => _buildTieBreakerSeparator(
                    context,
                    isCompact: useCompactClaro,
                  ),
                  itemBuilder: (context, index) => _buildRuleCard(
                    context,
                    index,
                    stackRuleControls: stackRuleControls,
                  ),
                ),
                const SizedBox(height: 12),

                // ── Botão Adicionar Sub-ordenação ──
                if (canAddMore)
                  useCompactClaro
                      ? SizedBox(
                          width: double.infinity,
                          child: TextButton(
                            onPressed: _addRule,
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.symmetric(
                                horizontal: spacing.sm,
                                vertical: spacing.sm,
                              ),
                              alignment: Alignment.centerLeft,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Icon(
                                    Icons.add,
                                    size: 18,
                                    color: colors.primary,
                                  ),
                                ),
                                SizedBox(width: spacing.xs),
                                Expanded(
                                  child: Text(
                                    'Adicionar Sub-ordenação (Critério de Desempate)',
                                    softWrap: true,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: colors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : Center(
                          child: TextButton(
                            onPressed: _addRule,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.add, size: 16),
                                const SizedBox(width: 6),
                                const Flexible(
                                  child: Text(
                                    'Adicionar Sub-ordenação (Critério de Desempate)',
                                    softWrap: true,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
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
        },
      ),
      primaryAction: useCompactClaro
          ? _buildCompactClaroFooter(context)
          : _buildApplyButton(),
      secondaryAction: useCompactClaro ? null : _buildResetButton(),
    );
  }

  Widget _buildTieBreakerSeparator(
    BuildContext context, {
    required bool isCompact,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    if (!isCompact) {
      return Padding(
        padding: const EdgeInsets.only(left: 32, top: 4, bottom: 4),
        child: Row(
          children: [
            Icon(Icons.arrow_downward, size: 14, color: colors.textSecondary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'em caso de empate, depois ordenar por:',
                softWrap: true,
                style: TextStyle(
                  fontSize: 10,
                  color: colors.textSecondary,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(
        left: spacing.xs,
        top: spacing.xs,
        bottom: spacing.xs,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              Icons.arrow_downward,
              size: 14,
              color: colors.textSecondary,
            ),
          ),
          SizedBox(width: spacing.xs),
          Expanded(
            child: Text(
              'em caso de empate, depois ordenar por:',
              softWrap: true,
              style: typography.bodySmall.copyWith(
                fontSize: 11,
                color: colors.textSecondary,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRuleCard(
    BuildContext context,
    int index, {
    required bool stackRuleControls,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;
    final isPrimary = index == 0;

    if (!stackRuleControls) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isPrimary
              ? colors.primary.withValues(alpha: 0.04)
              : colors.surfaceSecondary,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isPrimary
                ? colors.primary.withValues(alpha: 0.3)
                : colors.borderSubtle,
          ),
        ),
        child: Row(
          children: [
            // Badge do Nível
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isPrimary ? colors.primary : colors.surfaceSecondary,
                shape: BoxShape.circle,
              ),
              child: Text(
                '${index + 1}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: isPrimary
                      ? colors.primaryForeground
                      : colors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 12),

            // Dropdown de Coluna
            Expanded(
              child: _buildColumnDropdown(context, index, isCompact: false),
            ),
            const SizedBox(width: 8),

            // Botão Toggle Direção (Crescente / Decrescente)
            _buildDirectionToggle(context, index, isCompact: false),

            // Botão Excluir (apenas para sub-níveis)
            if (!isPrimary) ...[
              const SizedBox(width: 8),
              _buildRemoveRuleButton(context, index, isCompact: false),
            ],
          ],
        ),
      );
    }

    return Container(
      padding: EdgeInsets.all(spacing.sm),
      decoration: BoxDecoration(
        color: isPrimary
            ? colors.primary.withValues(alpha: 0.04)
            : colors.surfaceSecondary,
        borderRadius: TFRadius.borderRadiusMd,
        border: Border.all(
          color: isPrimary
              ? colors.primary.withValues(alpha: 0.3)
              : colors.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: spacing.xs,
                    vertical: spacing.xxs,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isPrimary ? colors.primary : colors.borderSubtle,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${index + 1}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isPrimary ? Colors.white : colors.textPrimary,
                    ),
                  ),
                ),
              ),
              SizedBox(width: spacing.xs),
              Expanded(
                child: Text(
                  isPrimary
                      ? '1º critério (principal)'
                      : '${index + 1}º critério (desempate)',
                  softWrap: true,
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                    fontWeight: isPrimary ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.xs),
          _buildColumnDropdown(context, index, isCompact: true),
          SizedBox(height: spacing.xs),
          Wrap(
            spacing: spacing.sm,
            runSpacing: spacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _buildDirectionToggle(context, index, isCompact: true),
              if (!isPrimary)
                _buildRemoveRuleButton(context, index, isCompact: true),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildColumnDropdown(
    BuildContext context,
    int index, {
    required bool isCompact,
  }) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final rule = _rules[index];
    final isPrimary = index == 0;

    final itemTextStyle = TextStyle(
      fontSize: 13,
      fontWeight: isPrimary ? FontWeight.bold : FontWeight.w500,
      color: colors.textPrimary,
    );

    final dropdown = DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: rule.column,
        isExpanded: isCompact,
        isDense: !isCompact,
        itemHeight: isCompact ? null : kMinInteractiveDimension,
        selectedItemBuilder: isCompact
            ? (context) => TaskSortService.availableColumns
                .map(
                  (col) => Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      col,
                      softWrap: true,
                      style: itemTextStyle,
                    ),
                  ),
                )
                .toList()
            : null,
        items: TaskSortService.availableColumns.map((col) {
          return DropdownMenuItem<String>(
            value: col,
            child: Text(
              col,
              softWrap: isCompact,
              style: itemTextStyle,
            ),
          );
        }).toList(),
        onChanged: (val) {
          if (val != null) _updateRuleColumn(index, val);
        },
      ),
    );

    if (!isCompact) {
      return dropdown;
    }

    return Semantics(
      container: true,
      label: 'Coluna do ${index + 1}º critério de ordenação',
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: EdgeInsets.symmetric(
          horizontal: spacing.sm,
          vertical: spacing.xs,
        ),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: TFRadius.borderRadiusMd,
          border: Border.all(color: colors.borderSubtle),
        ),
        child: dropdown,
      ),
    );
  }

  Widget _buildDirectionToggle(
    BuildContext context,
    int index, {
    required bool isCompact,
  }) {
    final colors = context.tfColors;
    final spacing = context.tfSpacing;
    final rule = _rules[index];
    final directionLabel = rule.ascending ? 'Crescente' : 'Decrescente';

    final button = InkWell(
      onTap: () => _toggleRuleDirection(index),
      borderRadius:
          isCompact ? TFRadius.borderRadiusMd : BorderRadius.circular(6),
      child: Container(
        constraints: isCompact ? const BoxConstraints(minHeight: 40) : null,
        padding: isCompact
            ? EdgeInsets.symmetric(
                horizontal: spacing.sm,
                vertical: spacing.xs,
              )
            : const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius:
              isCompact ? TFRadius.borderRadiusMd : BorderRadius.circular(6),
          border: Border.all(color: colors.borderSubtle),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              rule.ascending ? Icons.arrow_upward : Icons.arrow_downward,
              size: isCompact ? 16 : 14,
              color: colors.primary,
            ),
            SizedBox(width: isCompact ? spacing.xs : 4),
            if (isCompact)
              Flexible(
                child: Text(
                  directionLabel,
                  softWrap: true,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.primary,
                  ),
                ),
              )
            else
              Text(
                directionLabel,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: colors.primary,
                ),
              ),
          ],
        ),
      ),
    );

    if (!isCompact) {
      return button;
    }

    return Semantics(
      button: true,
      hint: 'Alternar direção do ${index + 1}º critério (${rule.column})',
      child: Tooltip(
        message: 'Alternar direção de ${rule.column} ($directionLabel)',
        child: Material(
          color: Colors.transparent,
          child: button,
        ),
      ),
    );
  }

  Widget _buildRemoveRuleButton(
    BuildContext context,
    int index, {
    required bool isCompact,
  }) {
    final colors = context.tfColors;
    return IconButton(
      icon: Icon(Icons.delete_outline, size: isCompact ? 20 : 18),
      color: isCompact ? colors.danger : Colors.red[400],
      tooltip: 'Remover este critério de desempate',
      padding: isCompact ? const EdgeInsets.all(8) : EdgeInsets.zero,
      constraints: isCompact
          ? const BoxConstraints(minWidth: 40, minHeight: 40)
          : const BoxConstraints(minWidth: 28, minHeight: 28),
      onPressed: () => _removeRule(index),
    );
  }

  Widget _buildApplyButton() {
    return TFButton(
      label: 'Aplicar',
      variant: TFButtonVariant.primary,
      leadingIcon: Icons.check,
      loading: _isSaving,
      onPressed: _isSaving ? null : _applyRules,
    );
  }

  Widget _buildResetButton() {
    return TFButton(
      label: 'Restaurar Padrão',
      variant: TFButtonVariant.ghost,
      onPressed: _isSaving ? null : _resetToDefault,
    );
  }

  Widget _buildCompactClaroFooter(BuildContext context) {
    final spacing = context.tfSpacing;

    return Expanded(
      child: FocusTraversalGroup(
        policy: ReadingOrderTraversalPolicy(),
        child: Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: spacing.sm,
          runSpacing: spacing.xs,
          children: [
            TFButton(
              label: 'Restaurar Padrão',
              variant: TFButtonVariant.ghost,
              size: TFButtonSize.small,
              onPressed: _isSaving ? null : _resetToDefault,
            ),
            _buildApplyButton(),
          ],
        ),
      ),
    );
  }
}
