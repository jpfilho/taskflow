import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../design_system/taskflow_design_system.dart';
import '../../../../models/melhoria_bug.dart';

class MelhoriaBugCard extends StatelessWidget {
  final MelhoriaBug item;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;

  const MelhoriaBugCard({
    super.key,
    required this.item,
    this.onTap,
    this.onEdit,
  });

  TFStatusSeverity _getStatusSeverity(String status) {
    switch (status) {
      case 'BACKLOG':
        return TFStatusSeverity.neutral;
      case 'ANALISE':
        return TFStatusSeverity.info;
      case 'DESENVOLVIMENTO':
      case 'VALIDACAO':
        return TFStatusSeverity.warning;
      case 'CONCLUIDO':
        return TFStatusSeverity.success;
      case 'REABERTO':
      case 'REJEITADO':
        return TFStatusSeverity.danger;
      case 'DUPLICADO':
        return TFStatusSeverity.neutral;
      default:
        return TFStatusSeverity.neutral;
    }
  }

  TFStatusSeverity _getPrioritySeverity(String? priority) {
    switch (priority) {
      case 'CRITICA':
        return TFStatusSeverity.danger;
      case 'ALTA':
        return TFStatusSeverity.warning;
      case 'MEDIA':
        return TFStatusSeverity.info;
      case 'BAIXA':
        return TFStatusSeverity.neutral;
      default:
        return TFStatusSeverity.neutral;
    }
  }

  String _getPriorityLabel(String? priority) {
    switch (priority) {
      case 'CRITICA':
        return 'Crítica';
      case 'ALTA':
        return 'Alta';
      case 'MEDIA':
        return 'Média';
      case 'BAIXA':
        return 'Baixa';
      default:
        return priority ?? '';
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

  double _effectiveTextScale(BuildContext context) {
    return MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
  }

  ({String label, TFStatusSeverity severity, IconData icon})? _getPrazoSpec() {
    if (item.prazo == null) {
      if (item.isAberta) {
        return (
          label: 'Sem prazo',
          severity: TFStatusSeverity.neutral,
          icon: Icons.calendar_today_outlined,
        );
      }
      return null;
    }

    if (item.isPrazoVencido) {
      final dias = item.diasRestantesPrazo?.abs() ?? 0;
      return (
        label: dias == 0 ? 'Venceu hoje' : 'Vencido há ${dias}d',
        severity: TFStatusSeverity.danger,
        icon: Icons.error_outline_rounded,
      );
    }

    if (item.isPrazoProximo) {
      final dias = item.diasRestantesPrazo ?? 0;
      final text = dias == 0
          ? 'Vence hoje'
          : dias == 1
              ? 'Vence amanhã'
              : 'Vence em ${dias}d';
      return (
        label: text,
        severity: TFStatusSeverity.warning,
        icon: Icons.access_time_rounded,
      );
    }

    return (
      label: DateFormat('dd/MM/yyyy').format(item.prazo!),
      severity: TFStatusSeverity.info,
      icon: Icons.event_outlined,
    );
  }

  Widget? _buildPrazoBadge(BuildContext context) {
    final spec = _getPrazoSpec();
    if (spec == null) return null;

    return TFStatusBadge(
      label: spec.label,
      severity: spec.severity,
      icon: spec.icon,
      compact: true,
    );
  }

  Widget _buildClaroBadge(
    BuildContext context, {
    required String label,
    required TFStatusSeverity severity,
    IconData? icon,
    double? maxWidth,
  }) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final spacing = context.tfSpacing;

    final (Color bg, Color fg, Color border) = switch (severity) {
      TFStatusSeverity.neutral => (
          TFPrimitiveColors.navy50,
          TFPrimitiveColors.navy800,
          TFPrimitiveColors.navy800,
        ),
      TFStatusSeverity.info => (
          colors.infoBackground,
          TFPrimitiveColors.blue700,
          colors.info,
        ),
      TFStatusSeverity.success => (
          colors.successBackground,
          TFPrimitiveColors.green700,
          colors.success,
        ),
      TFStatusSeverity.warning => (
          colors.warningBackground,
          TFPrimitiveColors.amber700,
          colors.warning,
        ),
      TFStatusSeverity.danger => (
          colors.dangerBackground,
          TFPrimitiveColors.red700,
          colors.danger,
        ),
    };

    final double? boundedMaxWidth =
        (maxWidth != null && maxWidth.isFinite) ? maxWidth : null;
    final labelText = Text(
      label,
      style: typography.micro.copyWith(
        color: fg,
        fontWeight: FontWeight.w600,
      ),
      softWrap: true,
    );

    Widget badge = Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.xs,
        vertical: spacing.xxs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: TFRadius.borderRadiusXs,
        border: Border.all(
          color: border.withValues(alpha: 0.35),
          width: 1.0,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12.0, color: fg),
            SizedBox(width: spacing.xs),
          ],
          if (boundedMaxWidth != null)
            Flexible(child: labelText)
          else
            labelText,
        ],
      ),
    );

    if (boundedMaxWidth != null) {
      badge = ConstrainedBox(
        constraints: BoxConstraints(maxWidth: boundedMaxWidth),
        child: badge,
      );
    }

    return Semantics(
      label: 'Status: $label',
      child: badge,
    );
  }

  Widget _buildClaroHeaderBadges(
    BuildContext context, {
    required bool isBug,
    required TFStatusSeverity prioritySeverity,
    required TFStatusSeverity statusSeverity,
    required ({String label, TFStatusSeverity severity, IconData icon})?
        prazoSpec,
  }) {
    final textScale = _effectiveTextScale(context);

    return LayoutBuilder(
      builder: (ctx, constraints) {
        final boundedWidth =
            constraints.hasBoundedWidth ? constraints.maxWidth : null;
        final isConstrained =
            (boundedWidth != null && boundedWidth < 460) || textScale >= 1.35;

        if (isConstrained) {
          return Wrap(
            key: const Key('melhoria_bug_card_claro_constrained_badges'),
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _buildClaroBadge(
                ctx,
                label: isBug ? 'BUG' : 'MELHORIA',
                severity:
                    isBug ? TFStatusSeverity.danger : TFStatusSeverity.info,
                icon: isBug
                    ? Icons.bug_report_outlined
                    : Icons.lightbulb_outline,
                maxWidth: boundedWidth,
              ),
              if (item.prioridade != null && item.prioridade!.isNotEmpty)
                _buildClaroBadge(
                  ctx,
                  label: _getPriorityLabel(item.prioridade),
                  severity: prioritySeverity,
                  maxWidth: boundedWidth,
                ),
              if (prazoSpec != null)
                _buildClaroBadge(
                  ctx,
                  label: prazoSpec.label,
                  severity: prazoSpec.severity,
                  icon: prazoSpec.icon,
                  maxWidth: boundedWidth,
                ),
              _buildClaroBadge(
                ctx,
                label: item.statusLabel,
                severity: statusSeverity,
                maxWidth: boundedWidth,
              ),
            ],
          );
        }

        final leftMaxWidth =
            boundedWidth != null ? boundedWidth * 0.65 : null;
        final statusMaxWidth =
            boundedWidth != null ? boundedWidth * 0.35 : null;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _buildClaroBadge(
                    ctx,
                    label: isBug ? 'BUG' : 'MELHORIA',
                    severity: isBug
                        ? TFStatusSeverity.danger
                        : TFStatusSeverity.info,
                    icon: isBug
                        ? Icons.bug_report_outlined
                        : Icons.lightbulb_outline,
                    maxWidth: leftMaxWidth,
                  ),
                  if (item.prioridade != null && item.prioridade!.isNotEmpty)
                    _buildClaroBadge(
                      ctx,
                      label: _getPriorityLabel(item.prioridade),
                      severity: prioritySeverity,
                      maxWidth: leftMaxWidth,
                    ),
                  if (prazoSpec != null)
                    _buildClaroBadge(
                      ctx,
                      label: prazoSpec.label,
                      severity: prazoSpec.severity,
                      icon: prazoSpec.icon,
                      maxWidth: leftMaxWidth,
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _buildClaroBadge(
              ctx,
              label: item.statusLabel,
              severity: statusSeverity,
              maxWidth: statusMaxWidth,
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tfColors;
    final typography = context.tfTypography;
    final isClaro = _isClaroTheme(context);
    final isBug = item.tipo == kTipoBug;
    final statusSeverity = _getStatusSeverity(item.status);
    final prioritySeverity = _getPrioritySeverity(item.prioridade);

    if (isClaro) {
      final prazoSpec = _getPrazoSpec();
      final feedbackAccent = TFPrimitiveColors.navy800;

      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TFCard(
          variant: TFCardVariant.interactive,
          onTap: onTap,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildClaroHeaderBadges(
                context,
                isBug: isBug,
                prioritySeverity: prioritySeverity,
                statusSeverity: statusSeverity,
                prazoSpec: prazoSpec,
              ),
              const SizedBox(height: 8),
              Text(
                item.titulo,
                style: typography.cardTitle.copyWith(
                  color: TFPrimitiveColors.navy900,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (item.descricao != null && item.descricao!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  item.descricao!,
                  style: typography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              if (item.feedback != null && item.feedback!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: feedbackAccent.withValues(alpha: 0.06),
                    borderRadius: TFRadius.borderRadiusSm,
                    border: Border.all(
                      color: feedbackAccent.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 14,
                          color: feedbackAccent,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Feedback da equipe:',
                              style: typography.caption.copyWith(
                                color: feedbackAccent,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.feedback!,
                              style: typography.bodySmall.copyWith(
                                color: colors.textPrimary,
                              ),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (item.createdBy != null &&
                            item.createdBy!.isNotEmpty)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.person_outline_rounded,
                                size: 14,
                                color: colors.textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  item.createdBy!,
                                  style: typography.caption.copyWith(
                                    color: colors.textSecondary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        if (item.versaoCorrigida != null &&
                            item.versaoCorrigida!.isNotEmpty) ...[
                          if (item.createdBy != null &&
                              item.createdBy!.isNotEmpty)
                            Text(
                              '•',
                              style: typography.caption.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          Text(
                            'Corrigido em: ${item.versaoCorrigida}',
                            style: typography.caption.copyWith(
                              color: colors.textSecondary,
                              fontStyle: FontStyle.italic,
                            ),
                            softWrap: true,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                    color: TFPrimitiveColors.navy800.withValues(alpha: 0.7),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final prazoBadge = _buildPrazoBadge(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TFCard(
        variant: TFCardVariant.interactive,
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TFStatusBadge(
                        label: isBug ? 'BUG' : 'MELHORIA',
                        severity: isBug ? TFStatusSeverity.danger : TFStatusSeverity.info,
                        icon: isBug ? Icons.bug_report_outlined : Icons.lightbulb_outline,
                        compact: true,
                      ),
                      if (item.prioridade != null && item.prioridade!.isNotEmpty)
                        TFStatusBadge(
                          label: _getPriorityLabel(item.prioridade),
                          severity: prioritySeverity,
                          compact: true,
                        ),
                      if (prazoBadge != null)
                        prazoBadge,
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                TFStatusBadge(
                  label: item.statusLabel,
                  severity: statusSeverity,
                  compact: true,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              item.titulo,
              style: typography.cardTitle.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (item.descricao != null && item.descricao!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                item.descricao!,
                style: typography.bodySmall.copyWith(
                  color: colors.textSecondary,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            if (item.feedback != null && item.feedback!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.08),
                  borderRadius: TFRadius.borderRadiusSm,
                  border: Border.all(color: colors.primary.withValues(alpha: 0.2)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 14,
                        color: colors.primary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Feedback da equipe:',
                            style: typography.caption.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.feedback!,
                            style: typography.bodySmall.copyWith(
                              color: colors.textPrimary,
                            ),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      if (item.createdBy != null && item.createdBy!.isNotEmpty) ...[
                        Icon(
                          Icons.person_outline_rounded,
                          size: 14,
                          color: colors.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            item.createdBy!,
                            style: typography.caption.copyWith(
                              color: colors.textMuted,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      if (item.versaoCorrigida != null && item.versaoCorrigida!.isNotEmpty) ...[
                        if (item.createdBy != null && item.createdBy!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text('•', style: typography.caption.copyWith(color: colors.textMuted)),
                          ),
                        Text(
                          'Corrigido em: ${item.versaoCorrigida}',
                          style: typography.caption.copyWith(
                            color: colors.textMuted,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: colors.textMuted,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
