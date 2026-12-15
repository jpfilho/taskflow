import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../design_system/taskflow_design_system.dart';

/// Identifica exclusivamente o tema Claro do TaskFlow, preservando Escuro e AXIA.
bool _isClaroGtdEmptyStateTheme(BuildContext context) {
  final theme = Theme.of(context);
  if (theme.brightness != Brightness.light) return false;
  final ext = theme.extension<TaskFlowThemeExtension>();
  final colors = ext?.colors ?? TFSemanticColors.light();
  if (colors.primary == TFPrimitiveColors.axiaBlue ||
      colors.background == TFPrimitiveColors.axiaOffWhite ||
      theme.colorScheme.primary == TFPrimitiveColors.axiaBlue ||
      theme.colorScheme.secondary == TFPrimitiveColors.axiaNavy ||
      theme.appBarTheme.backgroundColor == TFPrimitiveColors.axiaNavy ||
      theme.scaffoldBackgroundColor == TFPrimitiveColors.axiaOffWhite) {
    return false;
  }
  return true;
}

/// Estado vazio com ícone e mensagem (sem assets externos).
class GtdEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;

  const GtdEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!_isClaroGtdEmptyStateTheme(context)) {
      return _buildLegacy(theme);
    }
    return _buildClaro(context, theme);
  }

  Widget _buildLegacy(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.5,
                ),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(
                icon,
                size: 64,
                color: theme.colorScheme.primary.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 8),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildClaro(BuildContext context, ThemeData theme) {
    final ext =
        theme.extension<TaskFlowThemeExtension>() ??
        TaskFlowThemeExtension.light();
    final colors = ext.colors;
    final typography = ext.typography;
    final spacing = ext.spacing;
    final radius = ext.radius;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final isLargeText = textScale >= 1.5;

    return LayoutBuilder(
      builder: (context, constraints) {
        final hasBoundedHeight = constraints.hasBoundedHeight;
        final hasBoundedWidth = constraints.hasBoundedWidth;
        final availableWidth = hasBoundedWidth
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final availableHeight = hasBoundedHeight
            ? constraints.maxHeight
            : MediaQuery.sizeOf(context).height;

        final isCompactWidth = availableWidth < 420;
        final isTightHeight = hasBoundedHeight && availableHeight < 220;

        final horizontalPadding = isCompactWidth ? spacing.lg : spacing.xxl;
        final verticalPadding = isTightHeight
            ? spacing.md
            : (isCompactWidth && isLargeText ? spacing.lg : spacing.xxl);

        final iconSize = isTightHeight
            ? 28.0
            : (isCompactWidth || isLargeText ? 36.0 : 44.0);
        final badgePadding = isTightHeight
            ? spacing.sm
            : (isCompactWidth || isLargeText ? spacing.md : spacing.lg);
        final titleGap = isTightHeight ? spacing.sm : spacing.lg;
        final subtitleGap = isTightHeight ? spacing.xs : spacing.sm;

        final content = ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ExcludeSemantics(
                child: Container(
                  key: const ValueKey('gtd_empty_state_claro_icon_badge'),
                  padding: EdgeInsets.all(badgePadding),
                  decoration: BoxDecoration(
                    color: TFPrimitiveColors.navy50,
                    borderRadius: BorderRadius.circular(radius.lg),
                    border: Border.all(color: colors.borderSubtle),
                  ),
                  child: Icon(
                    icon,
                    size: iconSize,
                    color: colors.primary,
                  ),
                ),
              ),
              SizedBox(height: titleGap),
              Text(
                title,
                textAlign: TextAlign.center,
                style: typography.sectionTitle.copyWith(
                  color: colors.textPrimary,
                ),
              ),
              if (subtitle != null) ...[
                SizedBox(height: subtitleGap),
                Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  style: typography.bodyMedium.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        );

        if (!hasBoundedHeight) {
          return Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: verticalPadding,
            ),
            child: Center(child: content),
          );
        }

        final minInnerHeight = math.max(
          0.0,
          constraints.maxHeight - (verticalPadding * 2),
        );
        final minInnerWidth = hasBoundedWidth
            ? math.max(0.0, constraints.maxWidth - (horizontalPadding * 2))
            : 0.0;

        return SingleChildScrollView(
          key: const ValueKey('gtd_empty_state_claro_scroll'),
          primary: false,
          physics: const ClampingScrollPhysics(),
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: verticalPadding,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: minInnerWidth,
              minHeight: minInnerHeight,
            ),
            child: Center(child: content),
          ),
        );
      },
    );
  }
}
